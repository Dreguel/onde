import 'dart:async';

import 'package:cast/cast.dart';
import 'package:flutter/foundation.dart';

import 'errors.dart';

enum CastStatus { idle, connecting, playing, error }

/// Chromecast : découverte, envoi d'une vidéo et télécommande.
class CastController extends ChangeNotifier {
  CastController._();
  static final CastController I = CastController._();

  static const _appId = 'CC1AD845'; // Default Media Receiver de Google

  CastSession? _session;
  StreamSubscription? _stateSub, _msgSub;
  Timer? _poll, _loadFallback;
  int _reqId = 1;

  CastStatus status = CastStatus.idle;
  String deviceName = '';
  String? error;
  String playerState = '';
  int? _mediaSessionId;
  double currentTime = 0;
  double duration = 0;
  DateTime _timeAt = DateTime.now();
  bool _launched = false, _loaded = false;
  Map<String, dynamic>? _pendingLoad;

  bool get active => status == CastStatus.connecting || status == CastStatus.playing;
  bool get isPlaying => playerState == 'PLAYING' || playerState == 'BUFFERING';

  /// Position estimée (le Chromecast n'envoie l'heure que de temps en temps).
  double get position {
    if (playerState != 'PLAYING') return currentTime;
    final p = currentTime + DateTime.now().difference(_timeAt).inMilliseconds / 1000;
    return duration > 0 ? p.clamp(0, duration).toDouble() : p;
  }

  static Future<List<CastDevice>> discover() async {
    try {
      return await CastDiscoveryService().search();
    } catch (e, st) {
      ErrorLog.add(e, st, where: 'cast/découverte');
      return [];
    }
  }

  static String contentTypeFor(String url) {
    final u = url.toLowerCase().split('?').first;
    if (u.endsWith('.m3u8')) return 'application/x-mpegURL';
    if (u.endsWith('.mkv')) return 'video/x-matroska';
    if (u.endsWith('.webm')) return 'video/webm';
    if (u.endsWith('.ts')) return 'video/mp2t';
    if (u.endsWith('.avi')) return 'video/x-msvideo';
    return 'video/mp4';
  }

  Future<void> start(
    CastDevice device, {
    required String url,
    required String title,
    String subtitle = '',
    String image = '',
    bool live = false,
    double startAt = 0,
  }) async {
    await stop(notify: false);
    status = CastStatus.connecting;
    deviceName = device.name;
    error = null;
    playerState = '';
    currentTime = startAt;
    duration = 0;
    _launched = false;
    _loaded = false;
    _mediaSessionId = null;
    _pendingLoad = {
      'type': 'LOAD',
      'autoplay': true,
      'currentTime': live ? 0 : startAt,
      'media': {
        'contentId': url,
        'contentUrl': url,
        'contentType': contentTypeFor(url),
        'streamType': live ? 'LIVE' : 'BUFFERED',
        'metadata': {
          'type': 0,
          'metadataType': 0,
          'title': title,
          if (subtitle.isNotEmpty) 'subtitle': subtitle,
          if (image.isNotEmpty)
            'images': [
              {'url': image}
            ],
        },
      },
    };
    notifyListeners();
    try {
      final session = await CastSessionManager().startSession(device);
      _session = session;
      _stateSub = session.stateStream.listen((s) {
        if (s == CastSessionState.connected && !_launched) {
          _launched = true;
          _send(CastSession.kNamespaceReceiver, {'type': 'LAUNCH', 'appId': _appId});
          // Si on ne reçoit pas le statut attendu, on envoie quand même la vidéo
          _loadFallback = Timer(const Duration(seconds: 8), _sendLoad);
        } else if (s.toString().toLowerCase().contains('closed')) {
          if (status != CastStatus.idle) {
            status = CastStatus.idle;
            notifyListeners();
          }
        }
      });
      _msgSub = session.messageStream.listen((m) {
        try {
          _onMessage(Map<String, dynamic>.from(m as Map));
        } catch (_) {}
      });
    } catch (e, st) {
      ErrorLog.add(e, st, where: 'cast/connexion');
      status = CastStatus.error;
      error = 'Connexion impossible à ${device.name}';
      notifyListeners();
    }
  }

  void _onMessage(Map<String, dynamic> msg) {
    final type = msg['type'];
    if (type == 'RECEIVER_STATUS') {
      final apps = (msg['status'] is Map ? msg['status']['applications'] : null);
      final running = apps is List && apps.any((a) => a is Map && a['appId'] == _appId);
      if (running && !_loaded) {
        Timer(const Duration(milliseconds: 1500), _sendLoad);
      }
    } else if (type == 'MEDIA_STATUS') {
      final list = msg['status'];
      if (list is List && list.isNotEmpty && list.first is Map) {
        final s = Map<String, dynamic>.from(list.first as Map);
        _mediaSessionId = (s['mediaSessionId'] as num?)?.toInt() ?? _mediaSessionId;
        playerState = (s['playerState'] as String?) ?? playerState;
        currentTime = (s['currentTime'] as num?)?.toDouble() ?? currentTime;
        _timeAt = DateTime.now();
        final media = s['media'];
        if (media is Map && media['duration'] is num) duration = (media['duration'] as num).toDouble();
        if (playerState == 'IDLE' && s['idleReason'] == 'ERROR') {
          status = CastStatus.error;
          error = "Le Chromecast n'arrive pas à lire ce flux (format non pris en charge).";
        } else if (status != CastStatus.error) {
          status = CastStatus.playing;
        }
        notifyListeners();
      }
    } else if (type == 'LOAD_FAILED' || type == 'LOAD_CANCELLED' || type == 'INVALID_REQUEST') {
      status = CastStatus.error;
      error = "Le Chromecast n'arrive pas à lire ce flux (format non pris en charge).";
      notifyListeners();
    }
  }

  void _sendLoad() {
    if (_loaded || _pendingLoad == null || _session == null) return;
    _loaded = true;
    _loadFallback?.cancel();
    _send(CastSession.kNamespaceMedia, _pendingLoad!);
    _poll?.cancel();
    _poll = Timer.periodic(const Duration(seconds: 5), (_) {
      _send(CastSession.kNamespaceMedia, {'type': 'GET_STATUS'});
    });
  }

  void _send(String ns, Map<String, dynamic> payload) {
    try {
      _session?.sendMessage(ns, {...payload, 'requestId': _reqId++});
    } catch (e, st) {
      ErrorLog.add(e, st, where: 'cast/envoi');
    }
  }

  void _media(String type, [Map<String, dynamic> extra = const {}]) {
    if (_mediaSessionId == null) return;
    _send(CastSession.kNamespaceMedia, {'type': type, 'mediaSessionId': _mediaSessionId, ...extra});
  }

  void playPause() {
    if (isPlaying) {
      _media('PAUSE');
      currentTime = position;
      playerState = 'PAUSED';
    } else {
      _media('PLAY');
      _timeAt = DateTime.now();
      playerState = 'PLAYING';
    }
    notifyListeners();
  }

  void seekBy(double seconds) {
    final t = (position + seconds).clamp(0, duration > 0 ? duration : double.infinity).toDouble();
    _media('SEEK', {'currentTime': t});
    currentTime = t;
    _timeAt = DateTime.now();
    notifyListeners();
  }

  /// Arrête la diffusion et renvoie la dernière position connue (secondes).
  Future<double> stop({bool notify = true}) async {
    final pos = position;
    _poll?.cancel();
    _loadFallback?.cancel();
    if (_session != null) {
      try {
        _media('STOP');
      } catch (_) {}
      try {
        await (_session as dynamic).close();
      } catch (_) {}
    }
    await _stateSub?.cancel();
    await _msgSub?.cancel();
    _session = null;
    _stateSub = null;
    _msgSub = null;
    status = CastStatus.idle;
    playerState = '';
    if (notify) notifyListeners();
    return pos;
  }
}
