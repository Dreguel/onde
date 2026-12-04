// Vérification ponctuelle (réseau) : YouTube donne-t-il des flux lisibles ? Ne fait jamais échouer.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:youtube_explode_dart/youtube_explode_dart.dart';

void main() {
  test('flux bande-annonce (diagnostic)', () async {
    final yt = YoutubeExplode();
    try {
      final m = await yt.videos.streams
          .getManifest('YoHD9XEInc0', ytClients: [YoutubeApiClient.androidVr, YoutubeApiClient.ios])
          .timeout(const Duration(seconds: 20));
      // ignore: avoid_print
      print('DIAG videoOnly: ${m.videoOnly.map((s) => '${s.videoResolution.height}/${s.videoCodec}/${s.container}').join(', ')}');
      // ignore: avoid_print
      print('DIAG audio: ${m.audioOnly.length} hls: ${m.hls.length} muxed: ${m.muxed.length}');
      final v = m.videoOnly.where((s) => s.container == StreamContainer.mp4 && s.videoCodec.startsWith('avc')).toList()
        ..sort((a, b) => b.videoResolution.height.compareTo(a.videoResolution.height));
      if (v.isNotEmpty) {
        final c = HttpClient();
        final r = await (await c.getUrl(v.first.url)).close();
        // ignore: avoid_print
        print('DIAG GET ${v.first.videoResolution.height}p → ${r.statusCode}');
        c.close(force: true);
      }
    } catch (e) {
      // ignore: avoid_print
      print('DIAG erreur: $e');
    } finally {
      yt.close();
    }
  }, timeout: const Timeout(Duration(seconds: 60)));
}
