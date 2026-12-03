import 'dart:async';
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
  List<Object> heroes = [];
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

    final candidates = <Object>[
      ...recentSeries.where((x) => x.backdrop.isNotEmpty).take(8),
      ...recentMovies.where((x) => x.poster.isNotEmpty).take(8),
    ];
    if (candidates.isEmpty) candidates.addAll(recentSeries.where((x) => x.poster.isNotEmpty).take(8));
    candidates.shuffle(math.Random());
    heroes = candidates.take(6).toList();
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
            if (heroes.isNotEmpty) _HeroCarousel(items: heroes),
            if (heroes.isEmpty) SizedBox(height: wide ? 30 : MediaQuery.paddingOf(context).top + 64),
            Rail(
              title: 'Continuer à regarder',
              actionLabel: 'Gérer',
              onAction: () => _manageContinue(context),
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

/// Liste « Continuer à regarder » avec retrait (accessible avec n'importe quelle télécommande).
Future<void> _manageContinue(BuildContext context) {
  return showModalBottomSheet(
    context: context,
    backgroundColor: C.surface,
    isScrollControlled: true,
    showDragHandle: true,
    constraints: const BoxConstraints(maxWidth: 640),
    builder: (ctx) => SizedBox(
      height: MediaQuery.sizeOf(ctx).height * 0.75,
      child: ListenableBuilder(
        listenable: AppState.I,
        builder: (ctx, _) {
          final list = AppState.I.continueWatching;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Padding(
                padding: EdgeInsets.fromLTRB(20, 0, 20, 4),
                child: Text('Continuer à regarder', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
              ),
              const Padding(
                padding: EdgeInsets.fromLTRB(20, 0, 20, 8),
                child: Text('Choisis un titre pour le retirer ou le marquer comme vu.',
                    style: TextStyle(color: C.muted, fontSize: 13)),
              ),
              Expanded(
                child: list.isEmpty
                    ? const EmptyState(Icons.check_circle_outline_rounded, 'Plus rien en cours.')
                    : ListView.builder(
                        itemCount: list.length,
                        itemBuilder: (_, i) {
                          final e = list[i];
                          final pos = asInt(e.value['pos']);
                          final dur = math.max(1, asInt(e.value['dur']));
                          return ListTile(
                            autofocus: i == 0,
                            leading: SizedBox(
                              width: 72,
                              height: 42,
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(6),
                                child: NetImage(asStr(e.value['image']), label: asStr(e.value['title']), cacheWidth: 160),
                              ),
                            ),
                            title: Text(asStr(e.value['title']), maxLines: 1, overflow: TextOverflow.ellipsis),
                            subtitle: Text(
                              asStr(e.value['sub']).isNotEmpty ? asStr(e.value['sub']) : '${(pos * 100 / dur).round()} % vu',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(color: C.muted),
                            ),
                            trailing: const Icon(Icons.more_horiz_rounded),
                            onTap: () => Menus.continueEntry(ctx, e.key, e.value),
                          );
                        },
                      ),
              ),
            ],
          );
        },
      ),
    ),
  );
}

/// Grande affiche qui change toute seule (pause dès qu'on navigue dessus).
class _HeroCarousel extends StatefulWidget {
  final List<Object> items;
  const _HeroCarousel({required this.items});

  @override
  State<_HeroCarousel> createState() => _HeroCarouselState();
}

class _HeroCarouselState extends State<_HeroCarousel> {
  int index = 0;
  bool paused = false;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 8), (_) {
      if (!mounted || paused || widget.items.length < 2) return;
      setState(() => index = (index + 1) % widget.items.length);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final items = widget.items;
    if (index >= items.length) index = 0;
    final item = items[index];
    return Focus(
      canRequestFocus: false,
      skipTraversal: true,
      onFocusChange: (f) => paused = f,
      child: Stack(
        children: [
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 700),
            switchInCurve: Curves.easeOut,
            switchOutCurve: Curves.easeIn,
            child: _Hero(
              key: ValueKey(item),
              item: item,
              onOpen: () {
                if (item is Movie) Menus.openMovie(context, item);
                if (item is Series) Menus.openSeries(context, item);
              },
              onPlay: () {
                if (item is Movie) Launcher.playMovie(context, item);
                if (item is Series) Menus.openSeries(context, item);
              },
            ),
          ),
          if (items.length > 1)
            Positioned(
              right: 20,
              bottom: 10,
              child: Row(
                children: [
                  for (var i = 0; i < items.length; i++)
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 300),
                      margin: const EdgeInsets.only(left: 5),
                      width: i == index ? 18 : 6,
                      height: 6,
                      decoration: BoxDecoration(
                        color: i == index ? Colors.white : Colors.white38,
                        borderRadius: BorderRadius.circular(3),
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

class _Hero extends StatelessWidget {
  final Object item;
  final VoidCallback onOpen;
  final VoidCallback onPlay;
  const _Hero({super.key, required this.item, required this.onOpen, required this.onPlay});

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
