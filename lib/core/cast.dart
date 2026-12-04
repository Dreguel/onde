import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:bonsoir/bonsoir.dart';
import 'package:cast/cast.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import 'app_state.dart';
import 'errors.dart';
import 'native.dart';

enum CastStatus { idle, connecting, playing, error }

enum TargetKind { chromecast, dlna }

/// Un appareil sur lequel on peut diffuser : Chromecast ou TV DLNA.
class CastTarget {
  final String id;
  final String name;
  final String model;
  final TargetKind kind;
  final CastDevice? chromecast;
  final String? dlnaControlUrl;

  const CastTarget({
    required this.id,
    required this.name,
    required this.kind,
    this.model = '',
    this.chromecast,
    this.dlnaControlUrl,
  });
}

// ===================================================================
// Découverte
// ===================================================================

class CastDiscovery {
  /// Cherche les appareils et renvoie la liste au fur et à mesure.
  static Stream<List<CastTarget>> search({Duration duration = const Duration(seconds: 10)}) {
    final found = <String, CastTarget>{};
    late StreamController<List<CastTarget>> ctrl;
    void add(CastTarget t) {
      if (found.containsKey(t.id) || ctrl.isClosed) return;
      found[t.id] = t;
      final list = found.values.toList()..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
      ctrl.add(list);
    }

    Future<void> Function()? stopChromecast;
    ctrl = StreamController<List<CastTarget>>(
      onListen: () async {
        ctrl.add(const []);
        stopChromecast = await _chromecast(add);
        unawaited(_dlna(add, duration));
        await Future.delayed(duration);
        await stopChromecast?.call();
        if (!ctrl.isClosed) await ctrl.close();
      },
      onCancel: () async {
        await stopChromecast?.call();
      },
    );
    return ctrl.stream;
  }

  /// Chromecast via mDNS. Les appareils sont « résolus » un par un : Android ne sait pas
  /// en résoudre plusieurs à la fois, c'est ce qui faisait disparaître des appareils.
  static Future<Future<void> Function()> _chromecast(void Function(CastTarget) add) async {
    BonsoirDiscovery? discovery;
    var stopped = false;
    try {
      discovery = BonsoirDiscovery(type: '_googlecast._tcp');
      await discovery.ready;
      final queue = <BonsoirService>[];
      final seen = <String>{};
      var busy = false;
      var token = 0;

      void next() {
        if (busy || queue.isEmpty || stopped) return;
        busy = true;
        final mine = ++token;
        final s = queue.removeAt(0);
        try {
          s.resolve(discovery!.serviceResolver);
        } catch (_) {
          busy = false;
        }
        // Si la résolution ne répond pas, on passe au suivant
        Timer(const Duration(seconds: 3), () {
          if (busy && token == mine) {
            busy = false;
            next();
          }
        });
      }

      discovery.eventStream!.listen((event) {
        final type = event.type.toString();
        final service = event.service;
        if (event.type == BonsoirDiscoveryEventType.discoveryServiceFound && service != null) {
          if (seen.add(service.name)) {
            queue.add(service);
            next();
          }
        } else if (event.type == BonsoirDiscoveryEventType.discoveryServiceResolved && service != null) {
          busy = false;
          final json = service.toJson();
          final host = json['service.ip'] ?? json['service.host'];
          // ignore: dead_null_aware_expression, unnecessary_null_comparison
          final Map<String, String> attrs = Map<String, String>.from(service.attributes ?? const <String, String>{});
          if (host is String && host.isNotEmpty) {
            final fn = (attrs['fn'] ?? '').trim();
            final name = fn.isNotEmpty ? fn : service.name;
            add(CastTarget(
              id: 'cc:${service.name}',
              name: name,
              model: attrs['md'] ?? 'Chromecast',
              kind: TargetKind.chromecast,
              chromecast: CastDevice(
                serviceName: service.name,
                name: name,
                host: host,
                port: service.port,
                extras: attrs,
              ),
            ));
          }
          next();
        } else if (type.toLowerCase().contains('resolvefailed')) {
          busy = false;
          next();
        }
      }, onError: (e) => ErrorLog.add(e, null, where: 'cast/mdns'));
      await discovery.start();
    } catch (e, st) {
      ErrorLog.add(e, st, where: 'cast/découverte');
    }
    return () async {
      if (stopped) return;
      stopped = true;
      try {
        await discovery?.stop();
      } catch (_) {}
    };
  }

  /// TV DLNA / UPnP (Samsung, LG, Philips, Sony…) via SSDP.
  static Future<void> _dlna(void Function(CastTarget) add, Duration duration) async {
    RawDatagramSocket? socket;
    try {
      await Native.multicast(true);
      socket = await RawDatagramSocket.bind(InternetAddress.anyIPv4, 0);
      final seen = <String>{};
      var responses = 0;
      var tvs = 0;
      final locRe = RegExp(r'^location:\s*(\S+)', caseSensitive: false, multiLine: true);
      socket.listen((ev) {
        if (ev != RawSocketEvent.read) return;
        final d = socket?.receive();
        if (d == null) return;
        responses++;
        final text = utf8.decode(d.data, allowMalformed: true);
        final loc = locRe.firstMatch(text)?.group(1);
        if (loc != null && seen.add(loc)) {
          _describe(loc).then((t) {
            if (t != null) {
              tvs++;
              add(t);
            }
          });
        }
      });
      final group = InternetAddress('239.255.255.250');
      // MediaRenderer = TV DLNA ; ssdp:all pour les TV (Samsung notamment) qui ne répondent qu'à la recherche générale
      for (final st in [
        'urn:schemas-upnp-org:device:MediaRenderer:1',
        'urn:schemas-upnp-org:service:AVTransport:1',
        'ssdp:all',
      ]) {
        final msg = utf8.encode('M-SEARCH * HTTP/1.1\r\n'
            'HOST: 239.255.255.250:1900\r\n'
            'MAN: "ssdp:discover"\r\n'
            'MX: 3\r\n'
            'ST: $st\r\n\r\n');
        for (var i = 0; i < 2; i++) {
          socket.send(msg, group, 1900);
          await Future.delayed(const Duration(milliseconds: 400));
        }
      }
      await Future.delayed(duration - const Duration(seconds: 3));
      ErrorLog.add('ℹ︎ Cast DLNA : $responses réponse(s) réseau, ${seen.length} appareil(s) UPnP, $tvs TV compatible(s)',
          null, where: 'cast');
    } catch (e, st) {
      ErrorLog.add(e, st, where: 'cast/dlna');
    } finally {
      socket?.close();
      await Native.multicast(false);
    }
  }

  static String? tag(String xml, String name) {
    final m = RegExp('<(?:\\w+:)?$name[^>]*>([\\s\\S]*?)</(?:\\w+:)?$name>', caseSensitive: false).firstMatch(xml);
    return m?.group(1)?.trim();
  }

  static Future<CastTarget?> _describe(String location) async {
    try {
      final res = await http.get(Uri.parse(location)).timeout(const Duration(seconds: 5));
      if (res.statusCode != 200) return null;
      final xml = utf8.decode(res.bodyBytes, allowMalformed: true);
      String? control;
      for (final m in RegExp(r'<(?:\w+:)?service>([\s\S]*?)</(?:\w+:)?service>', caseSensitive: false).allMatches(xml)) {
        final block = m.group(1)!;
        if ((tag(block, 'serviceType') ?? '').contains('AVTransport')) {
          control = tag(block, 'controlURL');
          break;
        }
      }
      if (control == null) return null;
      final base = tag(xml, 'URLBase');
      final controlUrl = Uri.parse((base != null && base.isNotEmpty) ? base : location).resolve(control).toString();
      final host = Uri.parse(location).host;
      final name = _unescape(tag(xml, 'friendlyName') ?? host);
      final model = _unescape(tag(xml, 'modelName') ?? 'TV');
      return CastTarget(id: 'dlna:$controlUrl', name: name, model: model, kind: TargetKind.dlna, dlnaControlUrl: controlUrl);
    } catch (_) {
      return null;
    }
  }

  static String _unescape(String s) => s
      .replaceAll('&amp;', '&')
      .replaceAll('&lt;', '<')
      .replaceAll('&gt;', '>')
      .replaceAll('&quot;', '"')
      .replaceAll('&apos;', "'");
}

// ===================================================================
// Contrôle (Chromecast ou DLNA)
// ===================================================================

class CastController extends ChangeNotifier {
  CastController._();
  static final CastController I = CastController._();

  static const _appId = 'CC1AD845'; // Default Media Receiver de Google

  CastTarget? target;
  CastStatus status = CastStatus.idle;
  String deviceName = '';
  String? error;
  String playerState = '';
  double currentTime = 0;
  double duration = 0;
  DateTime _timeAt = DateTime.now();
  Timer? _poll;

  // Chromecast
  CastSession? _session;
  StreamSubscription? _stateSub, _msgSub;
  Timer? _loadFallback;
  int _reqId = 1;
  int? _mediaSessionId;
  bool _launched = false, _loaded = false;
  Map<String, dynamic>? _pendingLoad;

  bool get active => status == CastStatus.connecting || status == CastStatus.playing;
  bool get isPlaying => playerState == 'PLAYING' || playerState == 'BUFFERING';

  /// Position estimée (l'appareil n'envoie l'heure que de temps en temps).
  double get position {
    if (playerState != 'PLAYING') return currentTime;
    final p = currentTime + DateTime.now().difference(_timeAt).inMilliseconds / 1000;
    return duration > 0 ? p.clamp(0, duration).toDouble() : p;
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
    CastTarget t, {
    required String url,
    required String title,
    String subtitle = '',
    String image = '',
    bool live = false,
    double startAt = 0,
  }) async {
    await stop(notify: false);
    target = t;
    status = CastStatus.connecting;
    deviceName = t.name;
    error = null;
    playerState = '';
    currentTime = startAt;
    duration = 0;
    notifyListeners();
    if (t.kind == TargetKind.chromecast) {
      await _startChromecast(t.chromecast!, url, title, subtitle, image, live, startAt);
    } else {
      await _startDlna(url, title, live, startAt);
    }
  }

  void _fail(String msg) {
    status = CastStatus.error;
    error = msg;
    notifyListeners();
  }

  // ---------------- Chromecast ----------------
  Future<void> _startChromecast(
      CastDevice device, String url, String title, String subtitle, String image, bool live, double startAt) async {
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
    try {
      final session = await CastSessionManager().startSession(device);
      _session = session;
      _stateSub = session.stateStream.listen((s) {
        if (s == CastSessionState.connected && !_launched) {
          _launched = true;
          _ccSend(CastSession.kNamespaceReceiver, {'type': 'LAUNCH', 'appId': _appId});
          _loadFallback = Timer(const Duration(seconds: 8), _ccLoad);
        } else if (s.toString().toLowerCase().contains('closed')) {
          if (status != CastStatus.idle && status != CastStatus.error) {
            status = CastStatus.idle;
            notifyListeners();
          }
        }
      });
      _msgSub = session.messageStream.listen((m) {
        try {
          _ccMessage(Map<String, dynamic>.from(m as Map));
        } catch (_) {}
      });
    } catch (e, st) {
      ErrorLog.add(e, st, where: 'cast/connexion');
      _fail('Connexion impossible à ${device.name}');
    }
  }

  void _ccMessage(Map<String, dynamic> msg) {
    final type = msg['type'];
    if (type == 'RECEIVER_STATUS') {
      final apps = (msg['status'] is Map ? msg['status']['applications'] : null);
      final running = apps is List && apps.any((a) => a is Map && a['appId'] == _appId);
      if (running && !_loaded) Timer(const Duration(milliseconds: 1500), _ccLoad);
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
          _fail("Le Chromecast n'arrive pas à lire ce flux (format non pris en charge).");
          return;
        } else if (status != CastStatus.error) {
          status = CastStatus.playing;
        }
        notifyListeners();
      }
    } else if (type == 'LOAD_FAILED' || type == 'LOAD_CANCELLED' || type == 'INVALID_REQUEST') {
      _fail("Le Chromecast n'arrive pas à lire ce flux (format non pris en charge).");
    }
  }

  void _ccLoad() {
    if (_loaded || _pendingLoad == null || _session == null) return;
    _loaded = true;
    _loadFallback?.cancel();
    _ccSend(CastSession.kNamespaceMedia, _pendingLoad!);
    _poll?.cancel();
    _poll = Timer.periodic(const Duration(seconds: 5), (_) {
      _ccSend(CastSession.kNamespaceMedia, {'type': 'GET_STATUS'});
    });
  }

  void _ccSend(String ns, Map<String, dynamic> payload) {
    try {
      _session?.sendMessage(ns, {...payload, 'requestId': _reqId++});
    } catch (e, st) {
      ErrorLog.add(e, st, where: 'cast/envoi');
    }
  }

  void _ccMedia(String type, [Map<String, dynamic> extra = const {}]) {
    if (_mediaSessionId == null) return;
    _ccSend(CastSession.kNamespaceMedia, {'type': type, 'mediaSessionId': _mediaSessionId, ...extra});
  }

  // ---------------- DLNA ----------------
  static String _xml(String s) =>
      s.replaceAll('&', '&amp;').replaceAll('<', '&lt;').replaceAll('>', '&gt;').replaceAll('"', '&quot;');

  Future<String> _soap(String action, String args) async {
    final url = target?.dlnaControlUrl;
    if (url == null) throw 'pas de TV';
    final body = '<?xml version="1.0" encoding="utf-8"?>'
        '<s:Envelope xmlns:s="http://schemas.xmlsoap.org/soap/envelope/" '
        's:encodingStyle="http://schemas.xmlsoap.org/soap/encoding/"><s:Body>'
        '<u:$action xmlns:u="urn:schemas-upnp-org:service:AVTransport:1"><InstanceID>0</InstanceID>$args</u:$action>'
        '</s:Body></s:Envelope>';
    final res = await http
        .post(Uri.parse(url),
            headers: {
              'Content-Type': 'text/xml; charset="utf-8"',
              'SOAPAction': '"urn:schemas-upnp-org:service:AVTransport:1#$action"',
            },
            body: utf8.encode(body))
        .timeout(const Duration(seconds: 8));
    if (res.statusCode >= 300) {
      final b = utf8.decode(res.bodyBytes, allowMalformed: true);
      final code = CastDiscovery.tag(b, 'errorCode') ?? '${res.statusCode}';
      final desc = CastDiscovery.tag(b, 'errorDescription') ?? '';
      throw 'la TV a refusé $action (erreur $code${desc.isEmpty ? '' : ' : $desc'})';
    }
    return utf8.decode(res.bodyBytes, allowMalformed: true);
  }

  Future<void> _soapQuiet(String action, String args) async {
    try {
      await _soap(action, args);
    } catch (_) {}
  }

  static String _hms(double secs) {
    final d = Duration(milliseconds: (secs * 1000).round());
    return '${d.inHours}:${(d.inMinutes % 60).toString().padLeft(2, '0')}:${(d.inSeconds % 60).toString().padLeft(2, '0')}';
  }

  static double _parseHms(String? s) {
    if (s == null || !s.contains(':')) return 0;
    final p = s.split(':').map((e) => double.tryParse(e) ?? 0).toList();
    if (p.length < 3) return 0;
    return p[0] * 3600 + p[1] * 60 + p[2];
  }

  /// Les serveurs IPTV redirigent souvent vers un autre serveur : beaucoup de TV (Samsung)
  /// ne suivent pas la redirection, on leur donne directement l'adresse finale.
  static Future<String> _finalUrl(String url) async {
    var current = url;
    final client = http.Client();
    try {
      for (var i = 0; i < 4; i++) {
        final req = http.Request('GET', Uri.parse(current))
          ..followRedirects = false
          ..headers['User-Agent'] = AppState.I.userAgent;
        final res = await client.send(req).timeout(const Duration(seconds: 6));
        final loc = res.headers['location'];
        // On ferme tout de suite : on ne veut pas occuper la connexion de l'abonnement
        unawaited(res.stream.listen(null).cancel());
        if (res.statusCode >= 300 && res.statusCode < 400 && loc != null && loc.isNotEmpty) {
          current = Uri.parse(current).resolve(loc).toString();
          continue;
        }
        break;
      }
    } catch (_) {
    } finally {
      client.close();
    }
    return current;
  }

  Future<void> _startDlna(String url, String title, bool live, double startAt) async {
    try {
      // Laisse le temps au serveur de libérer la connexion du téléphone (abonnements « 1 écran »)
      await Future.delayed(const Duration(milliseconds: 800));
      final target = await _finalUrl(url);
      final mime = contentTypeFor(url);
      final flags = live
          ? 'DLNA.ORG_OP=00;DLNA.ORG_CI=0;DLNA.ORG_FLAGS=01700000000000000000000000000000'
          : 'DLNA.ORG_OP=01;DLNA.ORG_CI=0;DLNA.ORG_FLAGS=01700000000000000000000000000000';
      String meta(String m) => '<DIDL-Lite xmlns="urn:schemas-upnp-org:metadata-1-0/DIDL-Lite/" '
          'xmlns:dc="http://purl.org/dc/elements/1.1/" xmlns:upnp="urn:schemas-upnp-org:metadata-1-0/upnp/" '
          'xmlns:sec="http://www.sec.co.kr/">'
          '<item id="0" parentID="-1" restricted="1"><dc:title>${_xml(title)}</dc:title>'
          '<upnp:class>object.item.videoItem</upnp:class>'
          '<res protocolInfo="http-get:*:$m:$flags">${_xml(target)}</res></item></DIDL-Lite>';
      await _soapQuiet('Stop', '');
      // Plusieurs essais : chaque marque de TV a ses exigences
      Object? lastError;
      var ok = false;
      for (final m in [meta(mime), meta(mime == 'video/mp2t' ? 'video/mpeg' : mime), '']) {
        try {
          await _soap('SetAVTransportURI',
              '<CurrentURI>${_xml(target)}</CurrentURI><CurrentURIMetaData>${_xml(m)}</CurrentURIMetaData>');
          ok = true;
          break;
        } catch (e) {
          lastError = e;
        }
      }
      if (!ok) throw lastError ?? 'la TV a refusé le flux';
      await _soap('Play', '<Speed>1</Speed>');
      status = CastStatus.playing;
      playerState = 'PLAYING';
      _timeAt = DateTime.now();
      notifyListeners();
      if (!live && startAt > 5) {
        Timer(const Duration(seconds: 4),
            () => _soapQuiet('Seek', '<Unit>REL_TIME</Unit><Target>${_hms(startAt)}</Target>'));
      }
      _poll?.cancel();
      _poll = Timer.periodic(const Duration(seconds: 3), (_) => _dlnaPoll());
    } catch (e, st) {
      ErrorLog.add(e, st, where: 'cast/dlna');
      _fail("La TV n'accepte pas ce flux ($e).");
    }
  }

  Future<void> _dlnaPoll() async {
    try {
      final pos = await _soap('GetPositionInfo', '');
      final rel = _parseHms(CastDiscovery.tag(pos, 'RelTime'));
      final dur = _parseHms(CastDiscovery.tag(pos, 'TrackDuration'));
      final tr = await _soap('GetTransportInfo', '');
      final state = CastDiscovery.tag(tr, 'CurrentTransportState') ?? '';
      currentTime = rel;
      if (dur > 0) duration = dur;
      _timeAt = DateTime.now();
      playerState = switch (state) {
        'PLAYING' => 'PLAYING',
        'PAUSED_PLAYBACK' => 'PAUSED',
        'TRANSITIONING' => 'BUFFERING',
        _ => 'IDLE',
      };
      notifyListeners();
    } catch (_) {}
  }

  // ---------------- Commandes communes ----------------
  void playPause() {
    final dlna = target?.kind == TargetKind.dlna;
    if (isPlaying) {
      if (dlna) {
        _soapQuiet('Pause', '');
      } else {
        _ccMedia('PAUSE');
      }
      currentTime = position;
      playerState = 'PAUSED';
    } else {
      if (dlna) {
        _soapQuiet('Play', '<Speed>1</Speed>');
      } else {
        _ccMedia('PLAY');
      }
      _timeAt = DateTime.now();
      playerState = 'PLAYING';
    }
    notifyListeners();
  }

  void seekBy(double seconds) {
    final t = (position + seconds).clamp(0, duration > 0 ? duration : double.infinity).toDouble();
    if (target?.kind == TargetKind.dlna) {
      _soapQuiet('Seek', '<Unit>REL_TIME</Unit><Target>${_hms(t)}</Target>');
    } else {
      _ccMedia('SEEK', {'currentTime': t});
    }
    currentTime = t;
    _timeAt = DateTime.now();
    notifyListeners();
  }

  /// Arrête la diffusion et renvoie la dernière position connue (secondes).
  Future<double> stop({bool notify = true}) async {
    final pos = position;
    _poll?.cancel();
    _loadFallback?.cancel();
    if (target?.kind == TargetKind.dlna && status != CastStatus.idle) {
      await _soapQuiet('Stop', '');
    }
    if (_session != null) {
      try {
        _ccMedia('STOP');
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
