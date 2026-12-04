// Vérification ponctuelle (réseau) : YouTube donne-t-il des flux lisibles ? Ne fait jamais échouer.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:youtube_explode_dart/youtube_explode_dart.dart';

void main() {
  test('flux bande-annonce (diagnostic)', () async {
    final clients = {
      'androidVr': YoutubeApiClient.androidVr,
      'ios': YoutubeApiClient.ios,
      'androidSdkless': YoutubeApiClient.androidSdkless,
      'tv': YoutubeApiClient.tv,
      'safari': YoutubeApiClient.safari,
    };
    for (final id in ['dQw4w9WgXcQ', 'YoHD9XEInc0']) {
      for (final e in clients.entries) {
        final yt = YoutubeExplode();
        try {
          final m = await yt.videos.streams.getManifest(id, ytClients: [e.value]).timeout(const Duration(seconds: 20));
          final v = m.videoOnly.where((s) => s.container == StreamContainer.mp4 && s.videoCodec.startsWith('avc')).toList()
            ..sort((a, b) => b.videoResolution.height.compareTo(a.videoResolution.height));
          var code = -1;
          if (v.isNotEmpty) {
            final c = HttpClient();
            final r = await (await c.getUrl(v.first.url)).close();
            code = r.statusCode;
            c.close(force: true);
          }
          // ignore: avoid_print
          print('DIAG $id ${e.key}: video ${m.videoOnly.length} avc ${v.isEmpty ? '-' : v.first.videoResolution.height} audio ${m.audioOnly.length} hls ${m.hls.length} muxed ${m.muxed.length} GET $code');
        } catch (err) {
          // ignore: avoid_print
          print('DIAG $id ${e.key}: erreur ${err.toString().split('\n').first}');
        } finally {
          yt.close();
        }
      }
    }
  }, timeout: const Timeout(Duration(seconds: 240)));
}
