import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show FontFeature;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';


import '../core/app_state.dart';
import '../core/cast.dart';
import '../core/native.dart';
import '../core/models.dart';
import '../core/theme.dart';
import '../widgets/common.dart';
import 'tracks.dart';

class PlayerScreen extends StatefulWidget {
  final List<PlayItem> playlist;
  final int index;

  const PlayerScreen({super.key, required this.playlist, this.index = 0});

  static Future<void> open(BuildContext context, List<PlayItem> playlist, int index) {
    return Navigator.of(context).push(PageRouteBuilder(
      pageBuilder: (_, __, ___) => PlayerScreen(playlist: playlist, index: index),
      transitionsBuilder: (_, a, __, child) => FadeTransition(opacity: a, child: child),
      transitionDuration: const Duration(milliseconds: 250),
    ));
  }

  @override
  State<PlayerScreen> createState() => _PlayerScreenState();
}

class _FitMode {
  final String name;
  final String hint;
  final IconData icon;
  const _FitMode(this.name, this.hint, this.icon);
}

const _fitModes = [
  _FitMode('Original', "Image entière, bandes noires si besoin", Icons.fit_screen_rounded),
  _FitMode('Remplir l\'écran', 'Zoome pour supprimer les bandes noires (coupe un peu les bords)', Icons.zoom_out_map_rounded),
  _FitMode('Étirer', "Déforme l'image pour remplir tout l'écran", Icons.open_in_full_rounded),
  _FitMode('Forcer 16:9', 'Pour les chaînes affichées trop étroites', Icons.crop_16_9_rounded),
  _FitMode('Forcer 4:3', 'Pour les vieux programmes', Icons.crop_din_rounded),
];

class _PlayerScreenState extends State<PlayerScreen> {
  late final Player player;
  late final VideoController controller;
  late Future<void> _configured;
  final _subs = <StreamSubscription>[];

  late int index;
  PlayItem get item => widget.playlist[index];
  bool get isLive => item.kind == MediaKind.live;
  bool get hasNext => !isLive && index < widget.playlist.length - 1;

  // Robustesse
  int urlIndex = 0;
  int retries = 0;
  bool _retrying = false;
  bool reconnecting = false;
  String? fatalError;
  DateTime _lastProgressAt = DateTime.now();
  DateTime _openedAt = DateTime.now();
  Duration _lastPos = Duration.zero;
  Duration? _pendingSeek;
  int _gen = 0; // change à chaque nouveau contenu : annule les reconnexions en cours
  ScrollController? _channelScroll;
  Timer? _watchdog;
  Timer? _saveTimer;

  // UI
  bool controlsVisible = true;
  Timer? _hideTimer;
  int fitIndex = AppState.I.fitMode.clamp(0, 4);
  bool casting = false;
  bool showChannels = false;
  bool _nearEnd = false;
  bool _nextDismissed = false;
  bool _tracksApplied = false;
  List<EpgEntry> epg = [];
  String? _toast;
  Timer? _toastTimer;
  int _tapSide = 0; // -1 gauche, 1 droite (double tap)
  Timer? _tapTimer;
  double _tapDownX = 0;
  Duration? _seekTarget;
  Timer? _seekTimer;

  final rootFocus = FocusNode(debugLabel: 'player-root');
  final playFocus = FocusNode(debugLabel: 'player-play');
  final seekFocus = FocusNode(debugLabel: 'player-seek');

  @override
  void initState() {
    super.initState();
    index = widget.index;
    player = Player(
      configuration: PlayerConfiguration(
        title: 'UTOPIA',
        bufferSize: AppState.I.bufferMb * 1024 * 1024,
      ),
    );
    controller = VideoController(
      player,
      configuration: VideoControllerConfiguration(enableHardwareAcceleration: AppState.I.hwDecode),
    );
    _configured = _configureNative();

    _subs.add(player.stream.position.listen(_onPosition));
    _subs.add(player.stream.duration.listen((d) {
      if (_pendingSeek != null && d > Duration.zero) {
        final target = _pendingSeek!;
        _pendingSeek = null;
        if (target < d - const Duration(seconds: 10)) player.seek(target);
      }
    }));
    _subs.add(player.stream.buffering.listen((b) {
      if (mounted) setState(() {});
    }));
    _subs.add(player.stream.playing.listen((p) {
      if (!mounted) return;
      if (p) {
        _lastProgressAt = DateTime.now();
        _scheduleHide();
      } else {
        _hideTimer?.cancel();
      }
      setState(() {});
    }));
    _subs.add(player.stream.tracks.listen(_applyPreferredTracks));
    _subs.add(player.stream.error.listen((e) {
      debugPrint('[UTOPIA] erreur lecteur: $e');
      // Échec d'ouverture = on relance tout de suite ; sinon seulement si rien n'avance
      final openFailed = e.toLowerCase().contains('failed to open') || e.toLowerCase().contains('http error');
      if (openFailed || DateTime.now().difference(_lastProgressAt) > const Duration(seconds: 3)) {
        _recover(e);
      }
    }));
    _subs.add(player.stream.completed.listen((done) {
      if (!done) return;
      if (isLive) {
        _recover('Le flux s\'est arrêté');
        return;
      }
      final dur = player.state.duration;
      final pos = player.state.position;
      final reallyEnded = dur > Duration.zero && pos >= dur - const Duration(seconds: 15);
      if (!reallyEnded) {
        _recover('Lecture interrompue');
      } else if (hasNext) {
        _playNext();
      } else {
        _saveProgress(notify: true);
        if (mounted) Navigator.of(context).maybePop();
      }
    }));

    _watchdog = Timer.periodic(const Duration(seconds: 2), (_) => _checkStall());
    _saveTimer = Timer.periodic(const Duration(seconds: 10), (_) => _saveProgress());

    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    SystemChrome.setPreferredOrientations([DeviceOrientation.landscapeLeft, DeviceOrientation.landscapeRight]);

    _openCurrent();
    _scheduleHide();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) playFocus.requestFocus();
    });
  }

  Future<void> _configureNative() async {
    final props = <String, String>{
      'user-agent': AppState.I.userAgent,
      'network-timeout': '20',
      // Reconnexion automatique côté réseau (coupures, serveurs Xtream instables)
      'stream-lavf-o': 'reconnect=1,reconnect_streamed=1,reconnect_delay_max=4',
      'cache': 'yes',
      'demuxer-readahead-secs': '30',
      // Démarrage plus rapide des chaînes
      'demuxer-lavf-analyzeduration': '2',
      'cache-pause-initial': 'no',
      'cache-pause-wait': '1.5',
      'demuxer-max-back-bytes': '${32 * 1024 * 1024}',
    };
    for (final e in props.entries) {
      try {
        await (player.platform as dynamic).setProperty(e.key, e.value);
      } catch (err) {
        debugPrint('[UTOPIA] propriété ${e.key} ignorée: $err');
      }
    }
  }

  Media _media() => Media(
        item.urls[urlIndex % item.urls.length],
        httpHeaders: {'User-Agent': AppState.I.userAgent},
      );

  Future<void> _openCurrent() async {
    await _configured;
    if (!mounted) return;
    _gen++;
    _retrying = false;
    urlIndex = 0;
    retries = 0;
    _tracksApplied = false;
    _nextDismissed = false;
    _nearEnd = false;
    fatalError = null;
    reconnecting = false;
    epg = [];
    _pendingSeek = null;
    if (!isLive) {
      final p = AppState.I.progressFor(item.key);
      if (p != null && p['done'] != true && asInt(p['pos']) > 20) {
        _pendingSeek = Duration(seconds: asInt(p['pos']));
      }
    }
    _lastPos = Duration.zero;
    _lastProgressAt = DateTime.now();
    _openedAt = DateTime.now();
    setState(() {});
    await player.open(_media(), play: true);
    if (isLive && item.streamId != null) {
      AppState.I.pushRecentChannel(item.streamId!);
      _loadEpg();
    }
  }

  Future<void> _loadEpg() async {
    final id = item.streamId;
    final api = AppState.I.api;
    if (id == null || api == null) return;
    final list = await api.shortEpg(id);
    if (mounted && item.streamId == id) setState(() => epg = list);
  }

  void _onPosition(Duration pos) {
    if (pos != _lastPos) {
      _lastPos = pos;
      _lastProgressAt = DateTime.now();
      if (reconnecting && mounted) setState(() => reconnecting = false);
      if (retries > 0 && DateTime.now().difference(_openedAt) > const Duration(seconds: 25)) retries = 0;
    }
    if (!isLive) {
      final dur = player.state.duration;
      final near = hasNext && dur > const Duration(minutes: 2) && dur - pos <= const Duration(seconds: 35);
      if (near != _nearEnd && mounted) setState(() => _nearEnd = near);
    }
  }

  void _checkStall() {
    if (!mounted || fatalError != null || _retrying || casting) return;
    if (!player.state.playing) return;
    final limit = isLive ? const Duration(seconds: 12) : const Duration(seconds: 25);
    if (DateTime.now().difference(_lastProgressAt) > limit) {
      _recover('Le flux ne répond plus');
    }
  }

  /// Reconnexion automatique : on relance, puis on alterne les formats (TS / HLS).
  Future<void> _recover(String reason) async {
    if (!mounted || _retrying || fatalError != null) return;
    final gen = _gen;
    _retrying = true;
    retries++;
    debugPrint('[UTOPIA] reconnexion #$retries : $reason');
    if (retries > 6) {
      setState(() {
        fatalError = reason;
        reconnecting = false;
      });
      _retrying = false;
      return;
    }
    if (item.urls.length > 1 && retries.isEven) urlIndex++;
    final resumeAt = isLive ? null : (player.state.position > Duration.zero ? player.state.position : _lastPos);
    setState(() => reconnecting = true);
    try {
      await player.stop();
    } catch (_) {}
    await Future.delayed(Duration(milliseconds: 700 * math.min(retries, 4)));
    if (!mounted) return;
    if (gen != _gen) return; // l'utilisateur a changé de chaîne entre-temps
    _tracksApplied = false;
    if (resumeAt != null && resumeAt > Duration.zero) _pendingSeek = resumeAt;
    _lastProgressAt = DateTime.now();
    _openedAt = DateTime.now();
    try {
      await player.open(_media(), play: true);
    } catch (_) {}
    if (gen == _gen) _retrying = false;
  }

  void _retryManually() {
    setState(() {
      fatalError = null;
      retries = 0;
    });
    _recover('Nouvel essai');
  }

  void _applyPreferredTracks(Tracks t) {
    if (_tracksApplied) return;
    final audios = realAudio(t);
    if (audios.isEmpty) return;
    _tracksApplied = true;
    final s = AppState.I;
    AudioTrack? pick;
    if (s.audioTitle.isNotEmpty) {
      for (final a in audios) {
        if ((a.title ?? '') == s.audioTitle && (a.language ?? '') == s.audioLang) pick = a;
      }
      pick ??= audios.where((a) => (a.title ?? '') == s.audioTitle).firstOrNull;
    }
    if (pick == null && s.audioLang.isNotEmpty) {
      pick = audios.where((a) => (a.language ?? '') == s.audioLang).firstOrNull;
    }
    if (pick != null && pick.id != player.state.track.audio.id) player.setAudioTrack(pick);
    if (s.subtitleLang.isNotEmpty) {
      final sub = realSubs(t).where((x) => (x.language ?? '') == s.subtitleLang).firstOrNull;
      if (sub != null) player.setSubtitleTrack(sub);
    }
  }

  void _saveProgress({bool notify = false}) {
    if (isLive) return;
    final dur = player.state.duration;
    final pos = player.state.position;
    if (dur <= Duration.zero || pos <= Duration.zero) return;
    final key = item.key, meta = item.meta;
    // Différé : on ne doit pas rafraîchir d'autres écrans pendant la fermeture du lecteur
    Future.microtask(() => AppState.I.saveProgress(key, pos, dur, meta, notify: notify));
  }

  // ---------- Navigation dans la playlist ----------
  void _playNext() {
    if (!hasNext) return;
    _saveProgress();
    setState(() => index++);
    _openCurrent();
    _showControls();
  }

  void _zap(int delta) {
    if (!isLive || widget.playlist.length < 2) return;
    final n = widget.playlist.length;
    setState(() => index = (index + delta) % n);
    _openCurrent();
    _showControls();
  }

  void _openChannels() {
    _channelScroll?.dispose();
    _channelScroll = ScrollController(initialScrollOffset: math.max(0.0, (index - 3) * 64.0));
    setState(() => showChannels = true);
  }

  void _jumpTo(int i) {
    if (i == index) {
      setState(() => showChannels = false);
      _showControls();
      return;
    }
    _saveProgress();
    setState(() {
      index = i;
      showChannels = false;
    });
    _openCurrent();
    _showControls();
  }

  // ---------- Contrôles ----------
  void _scheduleHide() {
    _hideTimer?.cancel();
    _hideTimer = Timer(const Duration(seconds: 4), () {
      if (!mounted || !player.state.playing || showChannels) return;
      _hideControls();
    });
  }

  void _showControls({FocusNode? focus}) {
    if (!controlsVisible) setState(() => controlsVisible = true);
    _scheduleHide();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final target = focus ?? playFocus;
      if (!(FocusManager.instance.primaryFocus?.ancestors.contains(rootFocus) ?? false) ||
          FocusManager.instance.primaryFocus == rootFocus ||
          focus != null) {
        target.requestFocus();
      }
    });
  }

  void _hideControls() {
    if (!mounted) return;
    setState(() => controlsVisible = false);
    rootFocus.requestFocus();
  }

  void _toggleControls() => controlsVisible ? _hideControls() : _showControls();

  void _flash(String text) {
    _toastTimer?.cancel();
    setState(() => _toast = text);
    _toastTimer = Timer(const Duration(milliseconds: 1400), () {
      if (mounted) setState(() => _toast = null);
    });
  }

  void _seekBy(Duration delta) {
    if (isLive) return;
    final dur = player.state.duration;
    var target = (_seekTarget ?? player.state.position) + delta;
    if (target < Duration.zero) target = Duration.zero;
    if (dur > Duration.zero && target > dur - const Duration(seconds: 2)) target = dur - const Duration(seconds: 2);
    _seekTarget = target;
    player.seek(target);
    _seekTimer?.cancel();
    _seekTimer = Timer(const Duration(milliseconds: 900), () => _seekTarget = null);
  }

  void _togglePlay() {
    player.playOrPause();
    _showControls();
  }

  void _setFit(int i) {
    setState(() => fitIndex = i);
    AppState.I.setFitMode(i);
    _flash(_fitModes[i].name);
  }

  Future<void> _openFit() async {
    _hideTimer?.cancel();
    await showModalBottomSheet(
      context: context,
      backgroundColor: C.surface,
      constraints: const BoxConstraints(maxWidth: 560),
      builder: (ctx) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.symmetric(vertical: 12),
          children: [
            const _SheetTitle("Format de l'image"),
            for (var i = 0; i < _fitModes.length; i++)
              ListTile(
                autofocus: i == fitIndex,
                leading: Icon(_fitModes[i].icon, color: i == fitIndex ? C.accent : Colors.white),
                title: Text(_fitModes[i].name,
                    style: TextStyle(fontWeight: i == fitIndex ? FontWeight.w700 : FontWeight.w400)),
                subtitle: Text(_fitModes[i].hint, style: const TextStyle(color: C.muted, fontSize: 12)),
                trailing: i == fitIndex ? const Icon(Icons.check_rounded, color: C.accent) : null,
                onTap: () {
                  Navigator.pop(ctx);
                  _setFit(i);
                },
              ),
          ],
        ),
      ),
    );
    if (mounted) _showControls();
  }

  void _cycleFit() {
    _setFit(fitIndex == 0 ? 1 : 0);
    _scheduleHide();
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent e) {
    if (e is! KeyDownEvent && e is! KeyRepeatEvent) return KeyEventResult.ignored;
    final k = e.logicalKey;

    // Touches média : toujours actives
    if (k == LogicalKeyboardKey.mediaPlayPause || k == LogicalKeyboardKey.space) {
      _togglePlay();
      return KeyEventResult.handled;
    }
    if (k == LogicalKeyboardKey.mediaPlay) {
      player.play();
      return KeyEventResult.handled;
    }
    if (k == LogicalKeyboardKey.mediaPause) {
      player.pause();
      _showControls();
      return KeyEventResult.handled;
    }
    if (k == LogicalKeyboardKey.mediaFastForward) {
      _seekBy(const Duration(seconds: 30));
      _showControls(focus: seekFocus);
      return KeyEventResult.handled;
    }
    if (k == LogicalKeyboardKey.mediaRewind) {
      _seekBy(const Duration(seconds: -30));
      _showControls(focus: seekFocus);
      return KeyEventResult.handled;
    }
    if (k == LogicalKeyboardKey.channelUp || k == LogicalKeyboardKey.pageUp) {
      _zap(-1);
      return KeyEventResult.handled;
    }
    if (k == LogicalKeyboardKey.channelDown || k == LogicalKeyboardKey.pageDown) {
      _zap(1);
      return KeyEventResult.handled;
    }
    if (k == LogicalKeyboardKey.mediaTrackNext && hasNext) {
      _playNext();
      return KeyEventResult.handled;
    }

    if (showChannels || casting) return KeyEventResult.ignored;

    final isOk = k == LogicalKeyboardKey.select ||
        k == LogicalKeyboardKey.enter ||
        k == LogicalKeyboardKey.numpadEnter ||
        k == LogicalKeyboardKey.gameButtonA;

    if (!controlsVisible) {
      if (isOk) {
        if (_nearEnd && !_nextDismissed) {
          _playNext();
        } else if (isLive) {
          _showControls();
        } else {
          _togglePlay();
        }
        return KeyEventResult.handled;
      }
      if (k == LogicalKeyboardKey.arrowLeft) {
        if (isLive) {
          _openChannels();
        } else {
          _seekBy(const Duration(seconds: -10));
          _showControls(focus: seekFocus);
        }
        return KeyEventResult.handled;
      }
      if (k == LogicalKeyboardKey.arrowRight) {
        if (isLive) {
          _showControls();
        } else {
          _seekBy(const Duration(seconds: 10));
          _showControls(focus: seekFocus);
        }
        return KeyEventResult.handled;
      }
      if (k == LogicalKeyboardKey.arrowUp) {
        if (isLive) {
          _zap(-1);
        } else {
          _showControls();
        }
        return KeyEventResult.handled;
      }
      if (k == LogicalKeyboardKey.arrowDown) {
        if (isLive) {
          _zap(1);
        } else {
          _showControls();
        }
        return KeyEventResult.handled;
      }
      return KeyEventResult.ignored;
    }

    // Contrôles visibles : la navigation se fait entre les boutons
    _scheduleHide();
    return KeyEventResult.ignored;
  }

  void _onBack() {
    if (showChannels) {
      setState(() => showChannels = false);
      _showControls();
      return;
    }
    if (controlsVisible && isWide(context) && player.state.playing) {
      _hideControls();
      return;
    }
    Navigator.of(context).pop();
  }

  // ---------- Feuilles (pistes, vitesse) ----------
  Future<void> _openTracks() async {
    _hideTimer?.cancel();
    final t = player.state.tracks;
    final cur = player.state.track;
    final audios = realAudio(t);
    final subs = realSubs(t);
    await showModalBottomSheet(
      context: context,
      backgroundColor: C.surface,
      isScrollControlled: true,
      constraints: const BoxConstraints(maxWidth: 720),
      builder: (ctx) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(ctx).height * 0.8),
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.symmetric(vertical: 12),
            children: [
              const _SheetTitle('Audio'),
              if (audios.isEmpty) const ListTile(title: Text('Piste unique', style: TextStyle(color: C.muted))),
              for (var i = 0; i < audios.length; i++)
                ListTile(
                  autofocus: audios[i].id == cur.audio.id,
                  leading: Icon(audios[i].id == cur.audio.id ? Icons.check_circle : Icons.circle_outlined,
                      color: audios[i].id == cur.audio.id ? C.accent : C.muted),
                  title: Text(audioLabel(audios[i], i)),
                  onTap: () {
                    player.setAudioTrack(audios[i]);
                    AppState.I.setAudioPref(audios[i].language ?? '', audios[i].title ?? '');
                    Navigator.pop(ctx);
                  },
                ),
              const _SheetTitle('Sous-titres'),
              ListTile(
                autofocus: audios.isEmpty && (cur.subtitle.id == 'no' || cur.subtitle.id == 'auto'),
                leading: Icon(cur.subtitle.id == 'no' ? Icons.check_circle : Icons.circle_outlined,
                    color: cur.subtitle.id == 'no' ? C.accent : C.muted),
                title: const Text('Désactivés'),
                onTap: () {
                  player.setSubtitleTrack(SubtitleTrack.no());
                  AppState.I.setSubtitlePref('');
                  Navigator.pop(ctx);
                },
              ),
              for (var i = 0; i < subs.length; i++)
                ListTile(
                  leading: Icon(subs[i].id == cur.subtitle.id ? Icons.check_circle : Icons.circle_outlined,
                      color: subs[i].id == cur.subtitle.id ? C.accent : C.muted),
                  title: Text(subtitleLabel(subs[i], i)),
                  onTap: () {
                    player.setSubtitleTrack(subs[i]);
                    AppState.I.setSubtitlePref(subs[i].language ?? '');
                    Navigator.pop(ctx);
                  },
                ),
            ],
          ),
        ),
      ),
    );
    if (mounted) _showControls();
  }

  Future<void> _openSpeed() async {
    _hideTimer?.cancel();
    const speeds = [0.5, 0.75, 1.0, 1.25, 1.5, 2.0];
    final cur = player.state.rate;
    await showModalBottomSheet(
      context: context,
      backgroundColor: C.surface,
      constraints: const BoxConstraints(maxWidth: 520),
      builder: (ctx) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.symmetric(vertical: 12),
          children: [
            const _SheetTitle('Vitesse de lecture'),
            for (final s in speeds)
              ListTile(
                autofocus: (s - cur).abs() < 0.01,
                leading: Icon((s - cur).abs() < 0.01 ? Icons.check_circle : Icons.circle_outlined,
                    color: (s - cur).abs() < 0.01 ? C.accent : C.muted),
                title: Text(s == 1.0 ? 'Normale' : '${s}x'),
                onTap: () {
                  player.setRate(s);
                  Navigator.pop(ctx);
                },
              ),
          ],
        ),
      ),
    );
    if (mounted) _showControls();
  }

  @override
  void dispose() {
    if (casting) CastController.I.stop();
    _saveProgress(notify: true);
    _channelScroll?.dispose();
    for (final s in _subs) {
      s.cancel();
    }
    _watchdog?.cancel();
    _saveTimer?.cancel();
    _hideTimer?.cancel();
    _toastTimer?.cancel();
    _tapTimer?.cancel();
    _seekTimer?.cancel();
    player.dispose();
    rootFocus.dispose();
    playFocus.dispose();
    seekFocus.dispose();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    SystemChrome.setPreferredOrientations(DeviceOrientation.values);
    super.dispose();
  }

  // ---------- Construction de l'écran ----------
  @override
  Widget build(BuildContext context) {
    final nowEpg = epg.where((e) => e.isNow).firstOrNull;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _onBack();
      },
      child: Scaffold(
        backgroundColor: Colors.black,
        body: Focus(
          focusNode: rootFocus,
          onKeyEvent: _onKey,
          child: Stack(
            fit: StackFit.expand,
            children: [
              _buildVideo(),
              // Gestes tactiles : tap = contrôles, double-tap = ±10 s, pincer = zoom
              GestureDetector(
                behavior: HitTestBehavior.translucent,
                onTap: _toggleControls,
                onDoubleTapDown: (d) => _tapDownX = d.localPosition.dx,
                onDoubleTap: _onDoubleTap,
                onScaleUpdate: (d) {
                  if (d.pointerCount < 2) return;
                  if (d.scale > 1.15 && fitIndex != 1) {
                    _setFit(1);
                  } else if (d.scale < 0.87 && fitIndex != 0) {
                    _setFit(0);
                  }
                },
              ),
              if (_tapSide != 0) _DoubleTapRipple(side: _tapSide),
              // Chargement / reconnexion
              StreamBuilder<bool>(
                stream: player.stream.buffering,
                initialData: player.state.buffering,
                builder: (_, snap) {
                  final show = fatalError == null && ((snap.data ?? false) || reconnecting);
                  if (!show) return const SizedBox.shrink();
                  return IgnorePointer(
                    child: Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const SizedBox(
                            width: 56,
                            height: 56,
                            child: CircularProgressIndicator(strokeWidth: 3.5, color: Colors.white),
                          ),
                          if (reconnecting) ...[
                            const SizedBox(height: 14),
                            Text('Reconnexion… ($retries)', style: const TextStyle(color: Colors.white70)),
                          ],
                        ],
                      ),
                    ),
                  );
                },
              ),
              // Contrôles
              IgnorePointer(
                ignoring: !controlsVisible || showChannels,
                child: ExcludeFocus(
                  excluding: !controlsVisible || showChannels,
                  child: AnimatedOpacity(
                    opacity: controlsVisible && !showChannels ? 1 : 0,
                    duration: const Duration(milliseconds: 220),
                    child: _buildControls(nowEpg),
                  ),
                ),
              ),
              if (_nearEnd && !_nextDismissed && hasNext && !showChannels) _buildNextCard(),
              if (showChannels) _buildChannelPanel(),
              if (_toast != null)
                IgnorePointer(
                  child: Align(
                    alignment: const Alignment(0, -0.55),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                      decoration: BoxDecoration(color: Colors.black87, borderRadius: BorderRadius.circular(24)),
                      child: Text(_toast!, style: const TextStyle(fontWeight: FontWeight.w700)),
                    ),
                  ),
                ),
              if (fatalError != null) _buildError(),
              if (casting) _buildCastOverlay(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildVideo() {
    final mode = fitIndex;
    final video = Video(
      controller: controller,
      controls: NoVideoControls,
      fit: mode == 0 ? BoxFit.contain : (mode == 1 ? BoxFit.cover : BoxFit.fill),
      fill: Colors.black,
    );
    if (mode < 3) return video;
    return ColoredBox(
      color: Colors.black,
      child: Center(child: AspectRatio(aspectRatio: mode == 3 ? 16 / 9 : 4 / 3, child: video)),
    );
  }

  /// URL la plus compatible : HLS pour Chromecast / AirPlay, MPEG-TS pour les TV DLNA.
  String _shareUrl({bool dlna = false}) {
    if (isLive) {
      final ext = dlna ? '.ts' : '.m3u8';
      return item.urls.firstWhere((u) => u.endsWith(ext), orElse: () => item.urls.first);
    }
    return item.urls[urlIndex % item.urls.length];
  }

  Future<void> _openCast() async {
    _hideTimer?.cancel();
    final device = await showModalBottomSheet<CastTarget>(
      context: context,
      backgroundColor: C.surface,
      isScrollControlled: true,
      constraints: const BoxConstraints(maxWidth: 560),
      builder: (_) => const _CastPicker(),
    );
    if (device == null || !mounted) {
      if (mounted) _showControls();
      return;
    }
    final startAt = isLive ? 0.0 : player.state.position.inMilliseconds / 1000;
    await player.pause();
    setState(() {
      casting = true;
      controlsVisible = false;
    });
    await CastController.I.start(
      device,
      url: _shareUrl(dlna: device.kind == TargetKind.dlna),
      title: item.title,
      subtitle: item.subtitle,
      image: item.image,
      live: isLive,
      startAt: startAt,
    );
  }

  Future<void> _stopCast() async {
    final pos = await CastController.I.stop();
    if (!mounted) return;
    setState(() => casting = false);
    if (!isLive && pos > 1) await player.seek(Duration(milliseconds: (pos * 1000).round()));
    _lastProgressAt = DateTime.now();
    await player.play();
    _showControls();
  }

  Future<void> _airPlay() async {
    _hideTimer?.cancel();
    final pos = player.state.position;
    await player.pause();
    try {
      final t = await Native.playNative(
        _shareUrl(),
        userAgent: AppState.I.userAgent,
        start: isLive ? 0 : pos.inMilliseconds / 1000,
      );
      if (!mounted) return;
      if (!isLive && t > 1) await player.seek(Duration(milliseconds: (t * 1000).round()));
    } catch (e) {
      if (mounted) _flash('AirPlay indisponible pour ce flux');
    }
    if (!mounted) return;
    _lastProgressAt = DateTime.now();
    await player.play();
    _showControls();
  }

  Widget _buildCastOverlay() {
    return ListenableBuilder(
      listenable: CastController.I,
      builder: (context, _) {
        final c = CastController.I;
        final connecting = c.status == CastStatus.connecting || (c.status == CastStatus.playing && c.playerState.isEmpty);
        return Container(
          color: const Color(0xF208080E),
          alignment: Alignment.center,
          padding: const EdgeInsets.all(24),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.cast_connected_rounded, size: 56, color: C.accent),
                const SizedBox(height: 12),
                Text('Lecture sur ${c.deviceName}',
                    textAlign: TextAlign.center, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
                const SizedBox(height: 4),
                Text(item.subtitle.isNotEmpty ? '${item.title} · ${item.subtitle}' : item.title,
                    textAlign: TextAlign.center, style: const TextStyle(color: C.muted)),
                const SizedBox(height: 18),
                if (c.status == CastStatus.error)
                  Text(c.error ?? 'Erreur de diffusion',
                      textAlign: TextAlign.center, style: const TextStyle(color: C.danger))
                else if (connecting)
                  const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)),
                      SizedBox(width: 10),
                      Text('Connexion…', style: TextStyle(color: C.muted)),
                    ],
                  )
                else ...[
                  if (!isLive && c.duration > 0)
                    StreamBuilder(
                      stream: Stream.periodic(const Duration(seconds: 1)),
                      builder: (_, __) => Text(
                        '${fmtDuration(Duration(seconds: c.position.round()))} / ${fmtDuration(Duration(seconds: c.duration.round()))}',
                        style: const TextStyle(color: C.muted, fontFeatures: [FontFeature.tabularFigures()]),
                      ),
                    ),
                  const SizedBox(height: 12),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (!isLive)
                        _CtrlButton(icon: Icons.replay_30_rounded, size: 36, tooltip: '-30 s', onTap: () => c.seekBy(-30)),
                      const SizedBox(width: 18),
                      _CtrlButton(
                        icon: c.isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                        size: 52,
                        big: true,
                        tooltip: 'Lecture / pause',
                        onTap: c.playPause,
                      ),
                      const SizedBox(width: 18),
                      if (!isLive)
                        _CtrlButton(icon: Icons.forward_30_rounded, size: 36, tooltip: '+30 s', onTap: () => c.seekBy(30)),
                    ],
                  ),
                ],
                const SizedBox(height: 22),
                PillButton(
                  label: 'Arrêter la diffusion',
                  icon: Icons.cast_rounded,
                  autofocus: true,
                  onTap: _stopCast,
                ),
                const SizedBox(height: 10),
                const Text(
                  "Si l'image ne vient pas, ce format n'est pas lisible par le Chromecast (MKV, son AC3…).",
                  textAlign: TextAlign.center,
                  style: TextStyle(color: C.muted, fontSize: 12),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _onDoubleTap() {
    final w = MediaQuery.sizeOf(context).width;
    if (isLive) {
      _cycleFit();
      return;
    }
    if (_tapDownX < w * 0.38) {
      _seekBy(const Duration(seconds: -10));
      _setTapSide(-1);
    } else if (_tapDownX > w * 0.62) {
      _seekBy(const Duration(seconds: 10));
      _setTapSide(1);
    } else {
      player.playOrPause();
    }
  }

  void _setTapSide(int side) {
    _tapTimer?.cancel();
    setState(() => _tapSide = side);
    _tapTimer = Timer(const Duration(milliseconds: 650), () {
      if (mounted) setState(() => _tapSide = 0);
    });
  }

  Widget _buildControls(EpgEntry? nowEpg) {
    final wide = isWide(context);
    final subtitle = isLive
        ? (nowEpg != null ? '${fmtHour(nowEpg.start)} – ${fmtHour(nowEpg.end)}  ·  ${nowEpg.title}' : item.subtitle)
        : item.subtitle;
    final nextEpg = isLive ? epg.where((e) => e.start.isAfter(DateTime.now())).firstOrNull : null;

    return Stack(
      fit: StackFit.expand,
      children: [
        const IgnorePointer(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0xCC000000), Color(0x00000000), Color(0x00000000), Color(0xE6000000)],
                stops: [0, 0.28, 0.55, 1],
              ),
            ),
          ),
        ),
        // Haut : retour + titre
        Positioned(
          left: 0,
          right: 0,
          top: 0,
          child: SafeArea(
            bottom: false,
            child: Padding(
              padding: EdgeInsets.fromLTRB(wide ? 32 : 8, 8, wide ? 32 : 16, 0),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _CtrlButton(icon: Icons.arrow_back_rounded, tooltip: 'Retour', onTap: () => Navigator.of(context).pop()),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              if (isLive) ...[
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                  decoration: BoxDecoration(color: C.danger, borderRadius: BorderRadius.circular(4)),
                                  child: const Text('DIRECT',
                                      style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 0.5)),
                                ),
                                const SizedBox(width: 10),
                              ],
                              Flexible(
                                child: Text(
                                  item.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(fontSize: wide ? 24 : 18, fontWeight: FontWeight.w800),
                                ),
                              ),
                            ],
                          ),
                          if (subtitle.isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.only(top: 4),
                              child: Text(subtitle,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(color: Colors.white70, fontSize: 14)),
                            ),
                          if (nextEpg != null)
                            Padding(
                              padding: const EdgeInsets.only(top: 2),
                              child: Text('Ensuite ${fmtHour(nextEpg.start)}  ·  ${nextEpg.title}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(color: Colors.white54, fontSize: 13)),
                            ),
                        ],
                      ),
                    ),
                  ),
                  if (item.image.isNotEmpty && isLive)
                    SizedBox(width: 64, height: 40, child: NetImage(item.image, fit: BoxFit.contain, label: item.title)),
                ],
              ),
            ),
          ),
        ),
        // Centre : lecture / pause (+ ±10 s)
        Center(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (isLive && widget.playlist.length > 1)
                _CtrlButton(icon: Icons.keyboard_arrow_up_rounded, size: 40, tooltip: 'Chaîne précédente', onTap: () => _zap(-1)),
              if (!isLive)
                _CtrlButton(
                  icon: Icons.replay_10_rounded,
                  size: 40,
                  tooltip: '-10 s',
                  onTap: () {
                    _seekBy(const Duration(seconds: -10));
                    _scheduleHide();
                  },
                ),
              SizedBox(width: wide ? 40 : 28),
              StreamBuilder<bool>(
                stream: player.stream.playing,
                initialData: player.state.playing,
                builder: (_, snap) => _CtrlButton(
                  focusNode: playFocus,
                  icon: (snap.data ?? false) ? Icons.pause_rounded : Icons.play_arrow_rounded,
                  size: 64,
                  big: true,
                  tooltip: 'Lecture / pause',
                  onTap: _togglePlay,
                ),
              ),
              SizedBox(width: wide ? 40 : 28),
              if (!isLive)
                _CtrlButton(
                  icon: Icons.forward_10_rounded,
                  size: 40,
                  tooltip: '+10 s',
                  onTap: () {
                    _seekBy(const Duration(seconds: 10));
                    _scheduleHide();
                  },
                ),
              if (isLive && widget.playlist.length > 1)
                _CtrlButton(icon: Icons.keyboard_arrow_down_rounded, size: 40, tooltip: 'Chaîne suivante', onTap: () => _zap(1)),
            ],
          ),
        ),
        // Bas : barre de progression + options
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          child: SafeArea(
            top: false,
            child: Padding(
              padding: EdgeInsets.fromLTRB(wide ? 40 : 16, 0, wide ? 40 : 16, wide ? 24 : 8),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (!isLive) _SeekBar(player: player, focusNode: seekFocus, onSeek: _seekBy, onInteract: _scheduleHide),
                  if (isLive && nowEpg != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(2),
                        child: LinearProgressIndicator(
                          value: nowEpg.progress,
                          minHeight: 3,
                          color: C.danger,
                          backgroundColor: Colors.white24,
                        ),
                      ),
                    ),
                  const SizedBox(height: 4),
                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 6,
                    runSpacing: 4,
                    children: [
                      if (isLive && widget.playlist.length > 1)
                        _CtrlChip(
                          icon: Icons.list_rounded,
                          label: 'Chaînes',
                          onTap: () => _openChannels(),
                        ),
                      if (isLive)
                        _CtrlChip(
                          icon: AppState.I.isFav(item.key) ? Icons.star_rounded : Icons.star_outline_rounded,
                          label: AppState.I.isFav(item.key) ? 'Dans mes favoris' : 'Favori',
                          onTap: () async {
                            await AppState.I.toggleFav(item.key);
                            if (mounted) setState(() {});
                            _scheduleHide();
                          },
                        ),
                      _CtrlChip(icon: Icons.subtitles_outlined, label: 'Audio & sous-titres', onTap: _openTracks),
                      _CtrlChip(icon: Icons.aspect_ratio_rounded, label: _fitModes[fitIndex].name, onTap: _openFit),
                      if (!Native.isTv) _CtrlChip(icon: Icons.cast_rounded, label: 'Caster', onTap: _openCast),
                      if (Native.airPlaySupported)
                        _CtrlChip(icon: Icons.airplay_rounded, label: 'AirPlay', onTap: _airPlay),
                      if (!isLive) _CtrlChip(icon: Icons.speed_rounded, label: 'Vitesse', onTap: _openSpeed),
                      if (hasNext) _CtrlChip(icon: Icons.skip_next_rounded, label: 'Épisode suivant', onTap: _playNext),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildNextCard() {
    final next = widget.playlist[index + 1];
    return Positioned(
      right: 32,
      bottom: controlsVisible ? 150 : 40,
      child: Material(
        color: Colors.transparent,
        child: Container(
          width: 300,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: const Color(0xEE15151C),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.white12),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              StreamBuilder<Duration>(
                stream: player.stream.position,
                initialData: player.state.position,
                builder: (_, snap) {
                  final left = player.state.duration - (snap.data ?? Duration.zero);
                  return Text('Épisode suivant dans ${math.max(0, left.inSeconds)} s',
                      style: const TextStyle(color: C.muted, fontSize: 12));
                },
              ),
              const SizedBox(height: 4),
              Text(next.subtitle.isNotEmpty ? next.subtitle : next.title,
                  maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 10),
              Row(
                children: [
                  PillButton(label: 'Lire', icon: Icons.play_arrow_rounded, primary: true, onTap: _playNext),
                  const SizedBox(width: 8),
                  PillButton(label: 'Masquer', onTap: () => setState(() => _nextDismissed = true)),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildChannelPanel() {
    const itemH = 64.0;
    return Stack(
      children: [
        Positioned.fill(
          child: GestureDetector(
            onTap: () => setState(() => showChannels = false),
            child: Container(color: Colors.black38),
          ),
        ),
        Positioned(
          left: 0,
          top: 0,
          bottom: 0,
          width: math.min(400, MediaQuery.sizeOf(context).width * 0.8),
          child: Container(
            color: const Color(0xF20A0A0E),
            child: SafeArea(
              right: false,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Padding(
                    padding: EdgeInsets.fromLTRB(20, 16, 20, 8),
                    child: Text('Chaînes', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
                  ),
                  Expanded(
                    child: ListView.builder(
                      controller: _channelScroll,
                      itemExtent: itemH,
                      itemCount: widget.playlist.length,
                      itemBuilder: (_, i) {
                        final ch = widget.playlist[i];
                        final sel = i == index;
                        return ListTile(
                          autofocus: sel,
                          selected: sel,
                          selectedTileColor: Colors.white10,
                          leading: SizedBox(
                            width: 56,
                            height: 36,
                            child: NetImage(ch.image, fit: BoxFit.contain, label: ch.title, cacheWidth: 120),
                          ),
                          title: Text(ch.title, maxLines: 1, overflow: TextOverflow.ellipsis),
                          trailing: sel ? const Icon(Icons.graphic_eq_rounded, color: C.accent) : null,
                          onTap: () => _jumpTo(i),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildError() {
    return Container(
      color: Colors.black87,
      alignment: Alignment.center,
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.wifi_off_rounded, size: 52, color: C.muted),
          const SizedBox(height: 14),
          const Text('Lecture impossible', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          Text(
            '$fatalError\n\nLe serveur ne répond pas ou refuse la connexion. '
            'Si ça arrive souvent, essaie un autre format live ou un autre User-Agent dans les Réglages.',
            textAlign: TextAlign.center,
            style: const TextStyle(color: C.muted),
          ),
          const SizedBox(height: 20),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              PillButton(label: 'Réessayer', icon: Icons.refresh_rounded, primary: true, autofocus: true, onTap: _retryManually),
              const SizedBox(width: 10),
              PillButton(label: 'Retour', onTap: () => Navigator.of(context).pop()),
            ],
          ),
        ],
      ),
    );
  }
}

// ---------- Petits widgets du lecteur ----------

class _SheetTitle extends StatelessWidget {
  final String text;
  const _SheetTitle(this.text);

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 6),
        child: Text(text, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: C.muted, letterSpacing: 1)),
      );
}

class _CtrlButton extends StatefulWidget {
  final IconData icon;
  final VoidCallback onTap;
  final double size;
  final bool big;
  final String tooltip;
  final FocusNode? focusNode;

  const _CtrlButton({
    required this.icon,
    required this.onTap,
    required this.tooltip,
    this.size = 28,
    this.big = false,
    this.focusNode,
  });

  @override
  State<_CtrlButton> createState() => _CtrlButtonState();
}

class _CtrlButtonState extends State<_CtrlButton> {
  bool focused = false;

  @override
  Widget build(BuildContext context) {
    return FocusableActionDetector(
      focusNode: widget.focusNode,
      onFocusChange: (f) => setState(() => focused = f),
      actions: {
        ActivateIntent: CallbackAction<ActivateIntent>(onInvoke: (_) {
          widget.onTap();
          return null;
        }),
      },
      child: Semantics(
        button: true,
        label: widget.tooltip,
        child: GestureDetector(
          onTap: widget.onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 140),
            padding: EdgeInsets.all(widget.big ? 14 : 10),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: focused ? Colors.white : (widget.big ? Colors.white.withValues(alpha: 0.16) : Colors.transparent),
            ),
            child: Icon(widget.icon, size: widget.size, color: focused ? Colors.black : Colors.white),
          ),
        ),
      ),
    );
  }
}

class _CtrlChip extends StatefulWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  const _CtrlChip({required this.icon, required this.label, required this.onTap});

  @override
  State<_CtrlChip> createState() => _CtrlChipState();
}

class _CtrlChipState extends State<_CtrlChip> {
  bool focused = false;

  @override
  Widget build(BuildContext context) {
    return FocusableActionDetector(
      onFocusChange: (f) => setState(() => focused = f),
      actions: {
        ActivateIntent: CallbackAction<ActivateIntent>(onInvoke: (_) {
          widget.onTap();
          return null;
        }),
      },
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
          decoration: BoxDecoration(
            color: focused ? Colors.white : Colors.white.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(widget.icon, size: 18, color: focused ? Colors.black : Colors.white),
              const SizedBox(width: 6),
              Text(widget.label,
                  style: TextStyle(
                    color: focused ? Colors.black : Colors.white,
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                  )),
            ],
          ),
        ),
      ),
    );
  }
}

class _DoubleTapRipple extends StatelessWidget {
  final int side;
  const _DoubleTapRipple({required this.side});

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Align(
        alignment: side < 0 ? Alignment.centerLeft : Alignment.centerRight,
        child: FractionallySizedBox(
          widthFactor: 0.35,
          heightFactor: 1,
          child: Container(
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.08),
              borderRadius: side < 0
                  ? const BorderRadius.horizontal(right: Radius.circular(400))
                  : const BorderRadius.horizontal(left: Radius.circular(400)),
            ),
            alignment: Alignment.center,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(side < 0 ? Icons.fast_rewind_rounded : Icons.fast_forward_rounded, size: 36),
                const SizedBox(height: 4),
                Text(side < 0 ? '-10 s' : '+10 s', style: const TextStyle(fontWeight: FontWeight.w700)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Barre de progression : glisser au doigt, ou ←/→ à la télécommande.
class _SeekBar extends StatefulWidget {
  final Player player;
  final FocusNode focusNode;
  final void Function(Duration) onSeek;
  final VoidCallback onInteract;

  const _SeekBar({required this.player, required this.focusNode, required this.onSeek, required this.onInteract});

  @override
  State<_SeekBar> createState() => _SeekBarState();
}

class _SeekBarState extends State<_SeekBar> {
  final _subs = <StreamSubscription>[];
  Duration pos = Duration.zero, dur = Duration.zero, buf = Duration.zero;
  double? dragFraction;
  bool focused = false;
  int _repeat = 0;

  @override
  void initState() {
    super.initState();
    final p = widget.player;
    pos = p.state.position;
    dur = p.state.duration;
    buf = p.state.buffer;
    _subs.add(p.stream.position.listen((v) {
      if (mounted && dragFraction == null) setState(() => pos = v);
    }));
    _subs.add(p.stream.duration.listen((v) {
      if (mounted) setState(() => dur = v);
    }));
    _subs.add(p.stream.buffer.listen((v) {
      if (mounted) setState(() => buf = v);
    }));
  }

  @override
  void dispose() {
    for (final s in _subs) {
      s.cancel();
    }
    super.dispose();
  }

  double get _fraction {
    if (dragFraction != null) return dragFraction!;
    if (dur.inMilliseconds <= 0) return 0;
    return (pos.inMilliseconds / dur.inMilliseconds).clamp(0.0, 1.0);
  }

  void _dragTo(double dx, double width) {
    setState(() => dragFraction = (dx / width).clamp(0.0, 1.0));
    widget.onInteract();
  }

  void _commit() {
    if (dragFraction != null && dur > Duration.zero) {
      final target = Duration(milliseconds: (dur.inMilliseconds * dragFraction!).round());
      widget.player.seek(target);
      pos = target;
    }
    setState(() => dragFraction = null);
  }

  KeyEventResult _onKey(FocusNode n, KeyEvent e) {
    if (e is KeyUpEvent) {
      _repeat = 0;
      return KeyEventResult.ignored;
    }
    final k = e.logicalKey;
    if (e is KeyDownEvent &&
        (k == LogicalKeyboardKey.select || k == LogicalKeyboardKey.enter || k == LogicalKeyboardKey.gameButtonA)) {
      widget.player.playOrPause();
      widget.onInteract();
      return KeyEventResult.handled;
    }
    if (k == LogicalKeyboardKey.arrowLeft || k == LogicalKeyboardKey.arrowRight) {
      _repeat = e is KeyRepeatEvent ? _repeat + 1 : 0;
      // Maintenir la touche accélère : 10 s, puis 30 s, puis 60 s
      final step = _repeat > 12 ? 60 : (_repeat > 4 ? 30 : 10);
      widget.onSeek(Duration(seconds: k == LogicalKeyboardKey.arrowLeft ? -step : step));
      widget.onInteract();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final shownPos = dragFraction != null ? Duration(milliseconds: (dur.inMilliseconds * dragFraction!).round()) : pos;
    final bufFrac = dur.inMilliseconds > 0 ? (buf.inMilliseconds / dur.inMilliseconds).clamp(0.0, 1.0) : 0.0;
    return Focus(
      focusNode: widget.focusNode,
      onKeyEvent: _onKey,
      onFocusChange: (f) => setState(() => focused = f),
      child: Row(
        children: [
          SizedBox(
            width: 64,
            child: Text(fmtDuration(shownPos), style: const TextStyle(fontFeatures: [FontFeature.tabularFigures()])),
          ),
          Expanded(
            child: LayoutBuilder(builder: (context, c) {
              final w = c.maxWidth;
              final thumb = focused || dragFraction != null ? 18.0 : 12.0;
              return GestureDetector(
                behavior: HitTestBehavior.opaque,
                onHorizontalDragStart: (d) => _dragTo(d.localPosition.dx, w),
                onHorizontalDragUpdate: (d) => _dragTo(d.localPosition.dx, w),
                onHorizontalDragEnd: (_) => _commit(),
                onTapDown: (d) => _dragTo(d.localPosition.dx, w),
                onTapUp: (_) => _commit(),
                child: SizedBox(
                  height: 36,
                  child: Stack(
                    alignment: Alignment.centerLeft,
                    clipBehavior: Clip.none,
                    children: [
                      Container(
                        height: focused ? 6 : 4,
                        decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(3)),
                      ),
                      Container(
                        width: w * bufFrac,
                        height: focused ? 6 : 4,
                        decoration: BoxDecoration(color: Colors.white38, borderRadius: BorderRadius.circular(3)),
                      ),
                      Container(
                        width: w * _fraction,
                        height: focused ? 6 : 4,
                        decoration: BoxDecoration(color: C.accent, borderRadius: BorderRadius.circular(3)),
                      ),
                      Positioned(
                        left: (w * _fraction) - thumb / 2,
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 120),
                          width: thumb,
                          height: thumb,
                          decoration: BoxDecoration(
                            color: focused ? Colors.white : C.accent,
                            shape: BoxShape.circle,
                            boxShadow: const [BoxShadow(color: Colors.black54, blurRadius: 6)],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }),
          ),
          SizedBox(
            width: 72,
            child: Text(
              dur > Duration.zero ? '-${fmtDuration(dur - shownPos)}' : '--:--',
              textAlign: TextAlign.right,
              style: const TextStyle(color: Colors.white70, fontFeatures: [FontFeature.tabularFigures()]),
            ),
          ),
        ],
      ),
    );
  }
}


/// Appareils trouvés sur le réseau (Chromecast + TV DLNA), affichés au fur et à mesure.
class _CastPicker extends StatefulWidget {
  const _CastPicker();

  @override
  State<_CastPicker> createState() => _CastPickerState();
}

class _CastPickerState extends State<_CastPicker> {
  List<CastTarget> devices = [];
  bool searching = true;
  StreamSubscription<List<CastTarget>>? _sub;

  @override
  void initState() {
    super.initState();
    _search();
  }

  void _search() {
    _sub?.cancel();
    setState(() {
      devices = [];
      searching = true;
    });
    _sub = CastDiscovery.search().listen(
      (list) {
        if (mounted) setState(() => devices = list);
      },
      onDone: () {
        if (mounted) setState(() => searching = false);
      },
    );
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.7),
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.symmetric(vertical: 12),
          children: [
            const _SheetTitle('Diffuser sur'),
            for (var i = 0; i < devices.length; i++)
              ListTile(
                autofocus: i == 0,
                leading: Icon(devices[i].kind == TargetKind.chromecast ? Icons.cast_rounded : Icons.tv_rounded),
                title: Text(devices[i].name),
                subtitle: Text(
                  devices[i].kind == TargetKind.chromecast ? 'Chromecast · ${devices[i].model}' : 'TV (DLNA) · ${devices[i].model}',
                  style: const TextStyle(color: C.muted, fontSize: 12),
                ),
                onTap: () => Navigator.pop(context, devices[i]),
              ),
            if (searching)
              const ListTile(
                leading: SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2)),
                title: Text('Recherche sur le Wi-Fi…'),
                subtitle: Text('Chromecast, Google TV et TV compatibles DLNA', style: TextStyle(color: C.muted, fontSize: 12)),
              )
            else ...[
              if (devices.isEmpty)
                const ListTile(
                  leading: Icon(Icons.portable_wifi_off_rounded, color: C.muted),
                  title: Text('Aucun appareil trouvé'),
                  subtitle: Text("Vérifie que l'appareil et la TV sont sur le même Wi-Fi, et que la TV est allumée."),
                ),
              ListTile(
                autofocus: devices.isEmpty,
                leading: const Icon(Icons.refresh_rounded),
                title: const Text('Chercher à nouveau'),
                onTap: _search,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
