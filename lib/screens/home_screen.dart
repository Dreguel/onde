import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/app_state.dart';
import '../core/launcher.dart';
import '../core/models.dart';
import '../core/theme.dart';
import '../widgets/common.dart';
import 'details_screens.dart';

class HomeScreen extends StatefulWidget {
  final ValueChanged<int> onNavigate;
  const HomeScreen({super.key, required this.onNavigate});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  List<Movie> recentMovies = [];
  List<Series> recentSeries = [];
  List<MapEntry<XCategory, List<Movie>>> movieRows = [];
  Object? hero;

  @override
  void initState() {
    super.initState();
    _compute();
  }

  void _compute() {
    final s = AppState.I;
    recentMovies = [...s.movies]..sort((a, b) => b.added.compareTo(a.added));
    recentMovies = recentMovies.take(30).toList();
    recentSeries = [...s.series]..sort((a, b) => b.lastModified.compareTo(a.lastModified));
    recentSeries = recentSeries.take(30).toList();

    final byCat = <String, List<Movie>>{};
    for (final m in s.movies) {
      byCat.putIfAbsent(m.categoryId, () => []).add(m);
    }
    movieRows = [];
    for (final c in s.vodCats) {
      final list = byCat[c.id];
      if (list != null && list.length >= 4) movieRows.add(MapEntry(c, list.take(30).toList()));
      if (movieRows.length >= 8) break;
    }

    final candidates = <Object>[
      ...recentSeries.where((x) => x.backdrop.isNotEmpty || x.poster.isNotEmpty).take(10),
      ...recentMovies.where((x) => x.poster.isNotEmpty).take(10),
    ];
    hero = candidates.isEmpty ? null : candidates[math.Random().nextInt(candidates.length)];
  }

  void _openMovie(Movie m) =>
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => MovieDetailScreen(movie: m)));
  void _openSeries(Series s) =>
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => SeriesDetailScreen(series: s)));

  @override
  Widget build(BuildContext context) {
    final s = AppState.I;
    final pw = posterWidth(context);
    final posterH = pw * 1.5 + 64;
    final wideW = isWide(context) ? 300.0 : 220.0;
    final wideH = wideW * 9 / 16 + 64;

    return ListenableBuilder(
      listenable: s,
      builder: (context, _) {
        final cont = s.continueWatching;
        final favMovies = s.movies.where((m) => s.isFav('movie:${m.id}')).toList();
        final favSeries = s.series.where((x) => s.isFav('series:${x.id}')).toList();
        final favChannels = s.channels.where((c) => s.isFav('live:${c.id}')).toList();
        final recentCh = s.recentChannels.map((id) => s.channelById[id]).whereType<LiveChannel>().toList();
        final channelRow = favChannels.isNotEmpty ? favChannels : recentCh;

        return ListView(
          padding: EdgeInsets.zero,
          children: [
            if (hero != null) _Hero(item: hero!, onInfo: () {
              final h = hero!;
              if (h is Movie) _openMovie(h);
              if (h is Series) _openSeries(h);
            }),
            if (hero == null) const SizedBox(height: 40),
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
                      : 'Reste ${fmtDuration(Duration(seconds: dur - pos))}',
                  image: asStr(e.value['image']),
                  progress: pos / dur,
                  onTap: () => Launcher.resume(context, e.key, e.value),
                );
              },
            ),
            if (channelRow.isNotEmpty)
              Rail(
                title: favChannels.isNotEmpty ? 'Mes chaînes' : 'Chaînes récentes',
                count: channelRow.length,
                itemWidth: 170,
                height: 170 * 9 / 16 + 60,
                builder: (_, i) => WideCard(
                  width: 170,
                  title: channelRow[i].name,
                  image: channelRow[i].logo,
                  fit: BoxFit.contain,
                  onTap: () => Launcher.playChannels(context, channelRow, i),
                ),
              ),
            Rail(
              title: 'Films ajoutés récemment',
              count: recentMovies.length,
              itemWidth: pw,
              height: posterH,
              builder: (_, i) => PosterCard(
                width: pw,
                title: recentMovies[i].name,
                image: recentMovies[i].poster,
                badge: recentMovies[i].rating > 0 ? '★ ${recentMovies[i].rating.toStringAsFixed(1)}' : '',
                onTap: () => _openMovie(recentMovies[i]),
              ),
            ),
            Rail(
              title: 'Séries mises à jour',
              count: recentSeries.length,
              itemWidth: pw,
              height: posterH,
              builder: (_, i) => PosterCard(
                width: pw,
                title: recentSeries[i].name,
                image: recentSeries[i].poster,
                onTap: () => _openSeries(recentSeries[i]),
              ),
            ),
            Rail(
              title: 'Mes films',
              count: favMovies.length,
              itemWidth: pw,
              height: posterH,
              builder: (_, i) => PosterCard(
                width: pw,
                title: favMovies[i].name,
                image: favMovies[i].poster,
                onTap: () => _openMovie(favMovies[i]),
              ),
            ),
            Rail(
              title: 'Mes séries',
              count: favSeries.length,
              itemWidth: pw,
              height: posterH,
              builder: (_, i) => PosterCard(
                width: pw,
                title: favSeries[i].name,
                image: favSeries[i].poster,
                onTap: () => _openSeries(favSeries[i]),
              ),
            ),
            for (final row in movieRows)
              Rail(
                title: row.key.name,
                count: row.value.length,
                itemWidth: pw,
                height: posterH,
                builder: (_, i) => PosterCard(
                  width: pw,
                  title: row.value[i].name,
                  image: row.value[i].poster,
                  onTap: () => _openMovie(row.value[i]),
                ),
              ),
            const SizedBox(height: 40),
          ],
        );
      },
    );
  }
}

class _Hero extends StatelessWidget {
  final Object item;
  final VoidCallback onInfo;
  const _Hero({required this.item, required this.onInfo});

  @override
  Widget build(BuildContext context) {
    final wide = isWide(context);
    String title = '', image = '', poster = '', meta = '';
    if (item is Movie) {
      final m = item as Movie;
      title = m.name;
      poster = m.poster;
      image = m.poster;
      meta = 'Film${m.rating > 0 ? '  ·  ★ ${m.rating.toStringAsFixed(1)}' : ''}';
    } else if (item is Series) {
      final s = item as Series;
      title = s.name;
      poster = s.poster;
      image = s.backdrop.isNotEmpty ? s.backdrop : s.poster;
      meta = ['Série', if (s.year.isNotEmpty) s.year, if (s.genre.isNotEmpty) s.genre].join('  ·  ');
    }
    final h = wide ? math.min(420.0, MediaQuery.sizeOf(context).height * 0.72) : 420.0;
    return SizedBox(
      height: h,
      child: Stack(
        fit: StackFit.expand,
        children: [
          NetImage(image, label: title, cacheWidth: 1280),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0x66000000), Color(0x00000000), Color(0xCC0A0A0E), C.bg],
                stops: [0, 0.3, 0.8, 1],
              ),
            ),
          ),
          if (wide)
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [Color(0xE60A0A0E), Color(0x000A0A0E)],
                  stops: [0, 0.6],
                ),
              ),
            ),
          Positioned(
            left: wide ? 40 : 20,
            right: 20,
            bottom: 24,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                if (!wide && poster.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(right: 16),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: SizedBox(width: 96, height: 144, child: NetImage(poster, label: title, cacheWidth: 300)),
                    ),
                  ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: wide ? 40 : 26, fontWeight: FontWeight.w900, height: 1.05),
                      ),
                      const SizedBox(height: 8),
                      Text(meta, style: const TextStyle(color: Colors.white70)),
                      const SizedBox(height: 16),
                      PillButton(label: 'Voir', icon: Icons.play_arrow_rounded, primary: true, onTap: onInfo),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
