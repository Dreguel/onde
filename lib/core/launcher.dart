import 'package:flutter/material.dart';

import '../player/player_screen.dart';
import 'app_state.dart';
import 'models.dart';
import 'theme.dart';

/// Fabrique les éléments de lecture et ouvre le lecteur.
class Launcher {
  static AppState get _s => AppState.I;

  static PlayItem liveItem(LiveChannel c) => PlayItem(
        kind: MediaKind.live,
        key: 'live:${c.id}',
        title: c.name,
        image: c.logo,
        urls: _s.api!.liveUrls(c.id, preferHls: _s.preferHls),
        streamId: c.id,
      );

  static PlayItem movieItem(Movie m) => PlayItem(
        kind: MediaKind.movie,
        key: 'movie:${m.id}',
        title: m.name,
        image: m.poster,
        urls: _s.api!.movieUrls(m.id, m.extension),
        meta: {'type': 'movie', 'id': m.id, 'ext': m.extension, 'title': m.name, 'image': m.poster},
      );

  static String episodeLabel(Episode e) {
    final t = e.title.isEmpty ? 'Épisode ${e.number}' : e.title;
    return 'S${e.season} · É${e.number}  ${t.replaceAll(RegExp(r'^.*?S\d+\s*E\d+\s*[-–:]?\s*', caseSensitive: false), '')}'.trim();
  }

  static PlayItem episodeItem(Series s, Episode e) => PlayItem(
        kind: MediaKind.episode,
        key: 'ep:${e.id}',
        title: s.name,
        subtitle: episodeLabel(e),
        image: e.image.isNotEmpty ? e.image : s.poster,
        urls: _s.api!.episodeUrls(e.id, e.extension),
        meta: {
          'type': 'episode',
          'seriesId': s.id,
          'title': s.name,
          'image': s.backdrop.isNotEmpty ? s.backdrop : s.poster,
          'poster': s.poster,
          'sub': episodeLabel(e),
          'epId': e.id,
        },
      );

  static List<Episode> flatEpisodes(SeriesInfo info) {
    final seasons = info.seasons.keys.toList()..sort();
    return [for (final k in seasons) ...info.seasons[k]!];
  }

  static Future<void> playChannels(BuildContext context, List<LiveChannel> list, int i) {
    return PlayerScreen.open(context, list.map(liveItem).toList(), i);
  }

  static Future<void> playMovie(BuildContext context, Movie m, {bool fromStart = false}) async {
    if (fromStart) await _s.removeProgress('movie:${m.id}');
    if (!context.mounted) return;
    return PlayerScreen.open(context, [movieItem(m)], 0);
  }

  static Future<void> playEpisode(BuildContext context, Series s, SeriesInfo info, Episode e,
      {bool fromStart = false}) async {
    if (fromStart) await _s.removeProgress('ep:${e.id}');
    if (!context.mounted) return;
    final all = flatEpisodes(info);
    final i = all.indexWhere((x) => x.id == e.id);
    return PlayerScreen.open(context, all.map((x) => episodeItem(s, x)).toList(), i < 0 ? 0 : i);
  }

  static Movie? findMovie(int id) {
    for (final m in _s.movies) {
      if (m.id == id) return m;
    }
    return null;
  }

  static Series? findSeries(int id) {
    for (final s in _s.series) {
      if (s.id == id) return s;
    }
    return null;
  }

  /// Reprend une entrée de "Continuer à regarder".
  static Future<void> resume(BuildContext context, String key, Map<String, dynamic> meta) async {
    if (meta['type'] == 'movie') {
      final m = findMovie(asInt(meta['id'])) ??
          Movie(
            id: asInt(meta['id']),
            name: asStr(meta['title']),
            poster: asStr(meta['image']),
            categoryId: '',
            rating: 0,
            extension: asStr(meta['ext']).isEmpty ? 'mp4' : asStr(meta['ext']),
            added: 0,
          );
      return playMovie(context, m);
    }
    if (meta['type'] == 'episode') {
      final s = findSeries(asInt(meta['seriesId']));
      if (s == null) return;
      final info = await withLoading(context, _s.api!.seriesInfo(s.id));
      if (info == null || !context.mounted) return;
      final ep = flatEpisodes(info).where((e) => e.id == asStr(meta['epId'])).firstOrNull;
      if (ep == null) return;
      return playEpisode(context, s, info, ep);
    }
  }
}

/// Affiche un chargement pendant une requête ; renvoie null en cas d'erreur.
Future<T?> withLoading<T>(BuildContext context, Future<T> future) async {
  showDialog(
    context: context,
    barrierDismissible: false,
    builder: (_) => const Center(child: CircularProgressIndicator(color: Colors.white)),
  );
  try {
    final r = await future;
    if (context.mounted) Navigator.of(context, rootNavigator: true).pop();
    return r;
  } catch (e) {
    if (context.mounted) {
      Navigator.of(context, rootNavigator: true).pop();
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Erreur : $e')));
    }
    return null;
  }
}

void showToast(BuildContext context, String text) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text), duration: const Duration(seconds: 2), backgroundColor: C.surface2));
}
