import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_android/webview_flutter_android.dart';
import 'package:webview_flutter_wkwebview/webview_flutter_wkwebview.dart';

import '../core/app_state.dart';
import '../core/tmdb.dart';
import '../core/models.dart';

final _ytId = RegExp(r'(?:v=|youtu\.be/|embed/|shorts/)([A-Za-z0-9_-]{11})');

/// Identifiant YouTube à partir de ce que donne le serveur (identifiant seul ou lien complet).
String? youtubeId(String raw) {
  final s = raw.trim();
  if (s.isEmpty) return null;
  if (RegExp(r'^[A-Za-z0-9_-]{11}$').hasMatch(s)) return s;
  return _ytId.firstMatch(s)?.group(1);
}

/// Bande-annonce d'un film : celle du serveur, sinon celle de TMDB.
Future<String?> movieTrailer(Movie m, MovieInfo? info) async {
  final own = youtubeId(info?.trailer ?? '');
  if (own != null) return own;
  if (!Tmdb.available) return null;
  final date = info?.releaseDate ?? '';
  final id = (info?.tmdb ?? 0) > 0 ? info!.tmdb : await Tmdb.findMovie(m.name, date.length >= 4 ? date.substring(0, 4) : '');
  return id == null ? null : Tmdb.trailer('movie', id);
}

Future<String?> seriesTrailer(int tmdb, String serverTrailer) async {
  final own = youtubeId(serverTrailer);
  if (own != null) return own;
  if (!Tmdb.available || tmdb <= 0) return null;
  return Tmdb.trailer('tv', tmdb);
}

/// Faut-il lancer les bandes-annonces automatiquement ?
bool get trailersWanted => AppState.I.trailers && !AppState.I.lite && (Platform.isAndroid || Platform.isIOS);

/// Lecteur YouTube muet, sans commandes, posé à la place de l'image.
/// Il n'apparaît qu'une fois la vidéo réellement lancée, et disparaît dès qu'on quitte la page
/// (lecture d'un film, retour) ou que l'appli passe en arrière-plan.
class TrailerBackdrop extends StatefulWidget {
  final String videoId;
  final bool sound;
  const TrailerBackdrop({super.key, required this.videoId, required this.sound});

  @override
  State<TrailerBackdrop> createState() => _TrailerBackdropState();
}

class _TrailerBackdropState extends State<TrailerBackdrop> with WidgetsBindingObserver {
  WebViewController? _c;
  bool playing = false;
  bool stopped = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _create();
  }

  String _html(String id) => '''
<!DOCTYPE html><html><head><meta name="viewport" content="width=device-width,initial-scale=1">
<style>html,body{margin:0;padding:0;background:#000;overflow:hidden;height:100%}#p{position:absolute;top:0;left:0;width:100%;height:100%}</style>
</head><body><div id="p"></div>
<script src="https://www.youtube.com/iframe_api"></script>
<script>
var player;
function onYouTubeIframeAPIReady(){
  player=new YT.Player('p',{videoId:'$id',host:'https://www.youtube-nocookie.com',
    playerVars:{autoplay:1,mute:1,controls:0,disablekb:1,fs:0,iv_load_policy:3,modestbranding:1,playsinline:1,rel:0,cc_load_policy:0,origin:'https://dreguel.github.io'},
    events:{
      onReady:function(e){e.target.mute();e.target.playVideo();},
      onStateChange:function(e){if(e.data==1){try{document.activeElement&&document.activeElement.blur();}catch(x){}Bridge.postMessage('playing');}if(e.data==0)Bridge.postMessage('ended');},
      onError:function(e){Bridge.postMessage('error');}
    }});
}
function setMuted(m){if(!player||!player.mute)return;if(m){player.mute();}else{player.unMute();player.setVolume(80);}}
function stopVideo(){if(player&&player.stopVideo)player.stopVideo();}
</script></body></html>''';

  void _create() {
    PlatformWebViewControllerCreationParams params = const PlatformWebViewControllerCreationParams();
    if (WebViewPlatform.instance is WebKitWebViewPlatform) {
      params = WebKitWebViewControllerCreationParams(
        allowsInlineMediaPlayback: true,
        mediaTypesRequiringUserAction: const <PlaybackMediaTypes>{},
      );
    }
    final c = WebViewController.fromPlatformCreationParams(params)
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(Colors.black)
      ..addJavaScriptChannel('Bridge', onMessageReceived: (m) {
        if (!mounted) return;
        if (m.message == 'playing') {
          setState(() => playing = true);
          if (widget.sound) _c?.runJavaScript('setMuted(false)');
        } else {
          setState(() => stopped = true); // fin ou erreur : on revient à l'image
        }
      });
    if (c.platform is AndroidWebViewController) {
      (c.platform as AndroidWebViewController).setMediaPlaybackRequiresUserGesture(false);
    }
    c.loadHtmlString(_html(widget.videoId), baseUrl: 'https://dreguel.github.io/');
    _c = c;
  }

  @override
  void didUpdateWidget(TrailerBackdrop old) {
    super.didUpdateWidget(old);
    if (old.sound != widget.sound && playing) _c?.runJavaScript('setMuted(${!widget.sound})');
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s != AppLifecycleState.resumed && !stopped) {
      _c?.runJavaScript('stopVideo()');
      setState(() => stopped = true);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _c?.runJavaScript('stopVideo()');
    _c?.loadRequest(Uri.parse('about:blank'));
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Une autre page passe par-dessus (lecteur…) : on arrête pour de bon
    final current = ModalRoute.of(context)?.isCurrent ?? true;
    if (!current && !stopped) {
      stopped = true;
      _c?.runJavaScript('stopVideo()');
    }
    if (stopped || _c == null) return const SizedBox.shrink();
    return IgnorePointer(
      child: ExcludeFocus(
        child: AnimatedOpacity(
          opacity: playing ? 1 : 0,
          duration: const Duration(milliseconds: 700),
          child: ClipRect(
            child: FittedBox(
              fit: BoxFit.cover,
              child: SizedBox(
                width: 1280,
                height: 720,
                // Léger zoom : cache les bords et le titre YouTube
                child: Transform.scale(scale: 1.12, child: WebViewWidget(controller: _c!)),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
