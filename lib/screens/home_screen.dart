import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/app_state.dart';
import '../core/launcher.dart';
import '../core/models.dart';
import '../core/theme.dart';
import '../widgets/common.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  List<Movie> recentMovies = [];
  List<Series> recentSeries = [];
  List<MapEntry<XCategory, List<Movie>>> movieRows = [];
  List<MapEntry<XCategory, List<Series>>> seriesRows = [];
  Object? hero;
  int _version = -1;

  void _compute() {
    final s = AppState.I;
    if (_version == s.catalogVersion) return;
    _version = s.catalogVersion;
    recentMovies = ([...s.movies]..sort((a, b) => b.added.compareTo(a.added))).take(30).toList();
    recentSeries = ([...s.series]..sort((a, b) => b.lastModified.compareTo(a.lastModified))).take(30).toList();

    final byCat = <String, List<Movie>>{};
    for (final m in s.movies) {
      byCat.putIfAbsent(m.categoryId, () => []).add(m);
    }
    movieRows = [];
    for (final c in s.vodCats) {
      final list = byCat[c.id];
      if (list != null && list.length >= 4) movieRows.add(MapEntry(c, list.take(30).toList()));
      if (movieRows.length >= 6) break;
    }
    final byCatS = <String, List<Series>>{};
    for (final x in s.series) {
      byCatS.putIfAbsent(x.categoryId, () => []).add(x);
    }
    seriesRows = [];
    for (final c in s.seriesCats) {
      final list = byCatS[c.id];
      if (list != null && list.length >= 4) seriesRows.add(MapEntry(c, list.take(30).toList()));
      if (seriesRows.length >= 4) break;
    }

    if (hero == null || (hero is Movie && !s.movies.contains(hero)) || (hero is Series && !s.series.contains(hero))) {
      final candidates = <Object>[
        ...recentSeries.where((x) => x.backdrop.isNotEmpty).take(10),
        ...recentMovies.where((x) => x.poster.isNotEmpty).take(10),
      ];
      if (candidates.isEmpty) candidates.addAll(recentSeries.where((x) => x.poster.isNotEmpty).take(10));
      hero = candidates.isEmpty ? null : candidates[math.Random().nextInt(candidates.length)];
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = AppState.I;
    final pw = posterWidth(context);
    final posterH = pw * 1.5 + 64;
    final wide = isWide(context);
    final wideW = wide ? 290.0 : 230.0;
    final wideH = wideW * 9 / 16 + 64;

    return ListenableBuilder(
      listenable: s,
      builder: (context, _) {
        _compute();
        final cont = s.continueWatching;
        final favMovies = s.movies.where((m) => s.isFav('movie:${m.id}')).toList();
        final favSeries = s.series.where((x) => s.isFav('series:${x.id}')).toList();
        final favChannels = s.channels.where((c) => s.isFav('live:${c.id}')).toList();
        final recentCh = s.recentChannels.map((id) => s.channelById[id]).whereType<LiveChannel>().toList();
        final channelRow = favChannels.isNotEmpty ? favChannels : recentCh;

        Widget moviePoster(Movie m) => PosterCard(
              width: pw,
              title: m.name,
              image: m.poster,
              badge: m.rating > 0 ? '★ ${m.rating.toStringAsFixed(1)}' : '',
              watched: s.isWatched('movie:${m.id}'),
              onTap: () => Menus.openMovie(context, m),
              onLongPress: () => Menus.movie(context, m),
            );
        Widget seriesPoster(Series x) => PosterCard(
              width: pw,
              title: x.name,
              image: x.poster,
              onTap: () => Menus.openSeries(context, x),
              onLongPress: () => Menus.series(context, x),
            );

        return ListView(
          padding: EdgeInsets.only(bottom: wide ? 40 : 24),
          children: [
            if (hero != null)
              _Hero(item: hero!, onOpen: () {
                final h = hero!;
                if (h is Movie) Menus.openMovie(context, h);
                if (h is Series) Menus.openSeries(context, h);
              }, onPlay: () {
                final h = hero!;
                if (h is Movie) Launcher.playMovie(context, h);
                if (h is Series) Menus.openSeries(context, h);
              }),
            if (hero == null) SizedBox(height: wide ? 30 : MediaQuery.paddingOf(context).top + 64),
            Rail(
              title: 'Continuer à regarder',
              count: cont.length,
              itemWidth: wideW,
              height: wideH,
              builder: (_, i) {
                final e = cont[i];
                final pos = asInt(e.value['pos']);
                final dur = math.max(1, asInt(e.value['dur']));
                return WideCard(
                  width: wideW,
                  title: asStr(e.value['title']),
                  subtitle: asStr(e.value['sub']).isNotEmpty
                      ? asStr(e.value['sub'])
                      : 'Reste ${fmtDuration(Duration(seconds: math.max(0, dur - pos)))}',
                  image: asStr(e.value['image']),
                  progress: pos / dur,
                  onTap: () => Launcher.resume(context, e.key, e.value),
                  onLongPress: () => Menus.continueEntry(context, e.key, e.value),
                );
              },
            ),
            if (cont.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 0),
                child: Text(
                  wide ? 'Astuce : maintiens OK (ou ☰) sur une vignette pour la retirer' : 'Astuce : appui long pour retirer',
                  style: const TextStyle(color: C.muted, fontSize: 11.5),
                ),
              ),
            if (channelRow.isNotEmpty)
              Rail(
                title: favChannels.isNotEmpty ? 'Mes chaînes' : 'Chaînes récentes',
                count: channelRow.length,
                itemWidth: 160,
                height: 160 * 9 / 16 + 60,
                builder: (_, i) => WideCard(
                  width: 160,
                  title: channelRow[i].name,
                  image: channelRow[i].logo,
                  fit: BoxFit.contain,
                  onTap: () => Launcher.playChannels(context, channelRow, i),
                  onLongPress: () => Menus.channel(context, channelRow, i),
                ),
              ),
            Rail(
              title: 'Ma liste',
              count: favMovies.length + favSeries.length,
              itemWidth: pw,
              height: posterH,
              builder: (_, i) => i < favMovies.length
                  ? moviePoster(favMovies[i])
                  : seriesPoster(favSeries[i - favMovies.length]),
            ),
            Rail(
              title: 'Films ajoutés récemment',
              count: recentMovies.length,
              itemWidth: pw,
              height: posterH,
              builder: (_, i) => moviePoster(recentMovies[i]),
            ),
            Rail(
              title: 'Séries mises à jour',
              count: recentSeries.length,
              itemWidth: pw,
              height: posterH,
              builder: (_, i) => seriesPoster(recentSeries[i]),
            ),
            for (final row in movieRows)
              Rail(
                title: row.key.name,
                count: row.value.length,
                itemWidth: pw,
                height: posterH,
                builder: (_, i) => moviePoster(row.value[i]),
              ),
            for (final row in seriesRows)
              Rail(
                title: row.key.name,
                count: row.value.length,
                itemWidth: pw,
                height: posterH,
                builder: (_, i) => seriesPoster(row.value[i]),
              ),
          ],
        );
      },
    );
  }
}

class _Hero extends StatelessWidget {
  final Object item;
  final VoidCallback onOpen;
  final VoidCallback onPlay;
  const _Hero({required this.item, required this.onOpen, required this.onPlay});

  @override
  Widget build(BuildContext context) {
    final wide = isWide(context);
    final size = MediaQuery.sizeOf(context);
    String title = '', image = '', poster = '', meta = '';
    var isMovie = false;
    if (item is Movie) {
      final m = item as Movie;
      isMovie = true;
      title = m.name;
      poster = m.poster;
      image = m.poster;
      meta = ['Film', if (m.rating > 0) '★ ${m.rating.toStringAsFixed(1)}'].join('  ·  ');
    } else if (item is Series) {
      final s = item as Series;
      title = s.name;
      poster = s.poster;
      image = s.backdrop.isNotEmpty ? s.backdrop : s.poster;
      meta = ['Série', if (s.year.isNotEmpty) s.year, if (s.genre.isNotEmpty) s.genre].join('  ·  ');
    }

    final buttons = Wrap(
      spacing: 10,
      runSpacing: 10,
      alignment: wide ? WrapAlignment.start : WrapAlignment.center,
      children: [
        PillButton(
          label: isMovie ? 'Lecture' : 'Voir',
          icon: Icons.play_arrow_rounded,
          primary: true,
          onTap: onPlay,
        ),
        PillButton(label: 'Infos', icon: Icons.info_outline_rounded, onTap: onOpen),
      ],
    );

    if (!wide) {
      // Téléphone : grande affiche centrée façon appli de streaming
      final h = math.min(size.height * 0.68, size.width * 1.45);
      return SizedBox(
        height: h,
        child: Stack(
          fit: StackFit.expand,
          children: [
            NetImage(image, label: title, cacheWidth: 900),
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0x00000000), Color(0x00000000), Color(0xD908080E), C.bg],
                  stops: [0, 0.45, 0.82, 1],
                ),
              ),
            ),
            Positioned(
              left: 20,
              right: 20,
              bottom: 18,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    title,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w900, height: 1.05),
                  ),
                  const SizedBox(height: 6),
                  Text(meta, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white70, fontSize: 13)),
                  const SizedBox(height: 14),
                  buttons,
                ],
              ),
            ),
          ],
        ),
      );
    }

    final h = math.min(420.0, size.height * 0.7);
    return SizedBox(
      height: h,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Align(
            alignment: Alignment.centerRight,
            child: FractionallySizedBox(
              widthFactor: 0.72,
              heightFactor: 1,
              child: NetImage(image, label: title, cacheWidth: 1280),
            ),
          ),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [C.bg, Color(0xE608080E), Color(0x0008080E)],
                stops: [0.2, 0.42, 0.75],
              ),
            ),
          ),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0x0008080E), C.bg],
                stops: [0.7, 1],
              ),
            ),
          ),
          Positioned(
            left: 36,
            bottom: 28,
            width: math.min(520, size.width * 0.5),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (poster.isNotEmpty && !isMovie)
                  const SizedBox.shrink(),
                Text(
                  title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 36, fontWeight: FontWeight.w900, height: 1.05),
                ),
                const SizedBox(height: 8),
                Text(meta, style: const TextStyle(color: Colors.white70)),
                const SizedBox(height: 16),
                buttons,
              ],
            ),
          ),
        ],
      ),
    );
  }
}
