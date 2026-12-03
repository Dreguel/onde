import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/app_state.dart';
import '../core/launcher.dart';
import '../core/models.dart';
import '../core/theme.dart';
import '../widgets/common.dart';

/// Haut de page commun : grande image de fond + dégradé.
class _Backdrop extends StatelessWidget {
  final String image;
  final String poster;
  final String title;
  final List<Widget> children;

  const _Backdrop({required this.image, required this.poster, required this.title, required this.children});

  @override
  Widget build(BuildContext context) {
    final wide = isWide(context);
    return Stack(
      children: [
        Positioned(
          left: 0,
          right: 0,
          top: 0,
          height: wide ? 520 : 360,
          child: Stack(
            fit: StackFit.expand,
            children: [
              NetImage(image.isNotEmpty ? image : poster, label: title, cacheWidth: 1280),
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0x880A0A0E), Color(0x330A0A0E), C.bg],
                    stops: [0, 0.4, 1],
                  ),
                ),
              ),
              if (wide)
                const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(colors: [C.bg, Color(0x000A0A0E)], stops: [0.05, 0.7]),
                  ),
                ),
            ],
          ),
        ),
        SafeArea(
          child: Padding(
            padding: EdgeInsets.fromLTRB(wide ? 48 : 20, wide ? 120 : 150, wide ? 48 : 20, 32),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (poster.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(right: 24),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: SizedBox(
                        width: wide ? 200 : 110,
                        height: wide ? 300 : 165,
                        child: NetImage(poster, label: title, cacheWidth: 400),
                      ),
                    ),
                  ),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: children),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _BackButton extends StatelessWidget {
  const _BackButton();

  @override
  Widget build(BuildContext context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: IconButton(
            style: IconButton.styleFrom(backgroundColor: Colors.black45),
            icon: const Icon(Icons.arrow_back_rounded),
            onPressed: () => Navigator.of(context).pop(),
          ),
        ),
      );
}

Widget _metaLine(List<String> parts) => Wrap(
      spacing: 14,
      runSpacing: 4,
      children: [
        for (final p in parts.where((e) => e.trim().isNotEmpty))
          Text(p, style: const TextStyle(color: Colors.white70, fontWeight: FontWeight.w600)),
      ],
    );

String _year(String date) {
  final m = RegExp(r'(19|20)\d{2}').firstMatch(date);
  return m?.group(0) ?? '';
}

// ====================== FILM ======================

class MovieDetailScreen extends StatefulWidget {
  final Movie movie;
  const MovieDetailScreen({super.key, required this.movie});

  @override
  State<MovieDetailScreen> createState() => _MovieDetailScreenState();
}

class _MovieDetailScreenState extends State<MovieDetailScreen> {
  MovieInfo? info;
  bool loading = true;

  @override
  void initState() {
    super.initState();
    AppState.I.api!.movieInfo(widget.movie.id).then((i) {
      if (mounted) setState(() => info = i);
    }).catchError((_) {}).whenComplete(() {
      if (mounted) setState(() => loading = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    final m = widget.movie;
    final i = info;
    final key = 'movie:${m.id}';
    return Scaffold(
      body: ListenableBuilder(
        listenable: AppState.I,
        builder: (context, _) {
          final p = AppState.I.progressFor(key);
          final pos = p == null || p['done'] == true ? 0 : asInt(p['pos']);
          final dur = p == null ? 0 : asInt(p['dur']);
          final fav = AppState.I.isFav(key);
          final rating = (i?.rating ?? 0) > 0 ? i!.rating : m.rating;
          return Stack(
            children: [
              SingleChildScrollView(
                child: _Backdrop(
                  image: i?.backdrop ?? '',
                  poster: (i?.poster.isNotEmpty ?? false) ? i!.poster : m.poster,
                  title: m.name,
                  children: [
                    Text(m.name, style: TextStyle(fontSize: isWide(context) ? 38 : 26, fontWeight: FontWeight.w900)),
                    const SizedBox(height: 10),
                    _metaLine([
                      _year(i?.releaseDate ?? ''),
                      i?.duration ?? '',
                      if (rating > 0) '★ ${rating.toStringAsFixed(1)}',
                      i?.genre ?? '',
                    ]),
                    const SizedBox(height: 18),
                    if (pos > 0 && dur > 0) ...[
                      SizedBox(
                        width: 320,
                        child: LinearProgressIndicator(
                          value: pos / dur,
                          minHeight: 4,
                          color: C.accent,
                          backgroundColor: Colors.white24,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text('Reste ${fmtDuration(Duration(seconds: math.max(0, dur - pos)))}',
                          style: const TextStyle(color: C.muted, fontSize: 12)),
                      const SizedBox(height: 12),
                    ],
                    Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: [
                        PillButton(
                          label: pos > 0 ? 'Reprendre' : 'Lecture',
                          icon: Icons.play_arrow_rounded,
                          primary: true,
                          autofocus: true,
                          onTap: () => Launcher.playMovie(context, m),
                        ),
                        if (pos > 0)
                          PillButton(
                            label: 'Depuis le début',
                            icon: Icons.replay_rounded,
                            onTap: () => Launcher.playMovie(context, m, fromStart: true),
                          ),
                        PillButton(
                          label: fav ? 'Dans ma liste' : 'Ma liste',
                          icon: fav ? Icons.check_rounded : Icons.add_rounded,
                          onTap: () => AppState.I.toggleFav(key),
                        ),
                      ],
                    ),
                    const SizedBox(height: 22),
                    if (loading) const LinearProgressIndicator(minHeight: 2),
                    if ((i?.plot ?? '').isNotEmpty)
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 760),
                        child: Text(i!.plot, style: const TextStyle(fontSize: 15, height: 1.45)),
                      ),
                    if ((i?.cast ?? '').isNotEmpty) ...[
                      const SizedBox(height: 14),
                      Text('Avec : ${i!.cast}',
                          maxLines: 3, overflow: TextOverflow.ellipsis, style: const TextStyle(color: C.muted)),
                    ],
                    if ((i?.director ?? '').isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text('Réalisation : ${i!.director}', style: const TextStyle(color: C.muted)),
                    ],
                  ],
                ),
              ),
              const _BackButton(),
            ],
          );
        },
      ),
    );
  }
}

// ====================== SÉRIE ======================

class SeriesDetailScreen extends StatefulWidget {
  final Series series;
  const SeriesDetailScreen({super.key, required this.series});

  @override
  State<SeriesDetailScreen> createState() => _SeriesDetailScreenState();
}

class _SeriesDetailScreenState extends State<SeriesDetailScreen> {
  SeriesInfo? info;
  String? error;
  int? season;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => error = null);
    try {
      final i = await AppState.I.api!.seriesInfo(widget.series.id);
      if (!mounted) return;
      setState(() {
        info = i;
        final last = _lastWatched(i);
        season = last?.season ?? (i.seasons.keys.isEmpty ? null : (i.seasons.keys.toList()..sort()).first);
      });
    } catch (e) {
      if (mounted) setState(() => error = e.toString());
    }
  }

  /// Dernier épisode commencé (pour "Reprendre").
  Episode? _lastWatched(SeriesInfo i) {
    Episode? best;
    int bestAt = 0;
    for (final e in Launcher.flatEpisodes(i)) {
      final p = AppState.I.progressFor('ep:${e.id}');
      if (p == null) continue;
      final at = asInt(p['at']);
      if (at > bestAt) {
        bestAt = at;
        best = e;
      }
    }
    if (best == null) return null;
    // Si l'épisode est fini, on propose le suivant
    final p = AppState.I.progressFor('ep:${best.id}');
    if (p != null && p['done'] == true) {
      final all = Launcher.flatEpisodes(i);
      final idx = all.indexWhere((e) => e.id == best!.id);
      if (idx >= 0 && idx < all.length - 1) return all[idx + 1];
    }
    return best;
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.series;
    final i = info;
    final key = 'series:${s.id}';
    final wide = isWide(context);

    return Scaffold(
      body: ListenableBuilder(
        listenable: AppState.I,
        builder: (context, _) {
          final fav = AppState.I.isFav(key);
          final resumeEp = i == null ? null : _lastWatched(i);
          final firstEp = i == null ? null : Launcher.flatEpisodes(i).firstOrNull;
          final seasons = i == null ? <int>[] : (i.seasons.keys.toList()..sort());
          final episodes = (i != null && season != null) ? (i.seasons[season] ?? <Episode>[]) : <Episode>[];

          return Stack(
            children: [
              CustomScrollView(
                slivers: [
                  SliverToBoxAdapter(
                    child: _Backdrop(
                      image: (i?.backdrop.isNotEmpty ?? false) ? i!.backdrop : s.backdrop,
                      poster: s.poster,
                      title: s.name,
                      children: [
                        Text(s.name, style: TextStyle(fontSize: wide ? 38 : 26, fontWeight: FontWeight.w900)),
                        const SizedBox(height: 10),
                        _metaLine([
                          _year(s.year.isNotEmpty ? s.year : (i?.releaseDate ?? '')),
                          if (seasons.isNotEmpty) '${seasons.length} saison${seasons.length > 1 ? 's' : ''}',
                          if (s.rating > 0) '★ ${s.rating.toStringAsFixed(1)}',
                          (i?.genre.isNotEmpty ?? false) ? i!.genre : s.genre,
                        ]),
                        const SizedBox(height: 18),
                        Wrap(
                          spacing: 10,
                          runSpacing: 10,
                          children: [
                            if (i != null && (resumeEp ?? firstEp) != null)
                              PillButton(
                                label: resumeEp != null
                                    ? 'Reprendre S${resumeEp.season} É${resumeEp.number}'
                                    : 'Lecture S${firstEp!.season} É${firstEp.number}',
                                icon: Icons.play_arrow_rounded,
                                primary: true,
                                autofocus: true,
                                onTap: () => Launcher.playEpisode(context, s, i, (resumeEp ?? firstEp)!),
                              ),
                            PillButton(
                              label: fav ? 'Dans ma liste' : 'Ma liste',
                              icon: fav ? Icons.check_rounded : Icons.add_rounded,
                              autofocus: i == null,
                              onTap: () => AppState.I.toggleFav(key),
                            ),
                          ],
                        ),
                        const SizedBox(height: 22),
                        if ((i?.plot.isNotEmpty ?? false) || s.plot.isNotEmpty)
                          ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 760),
                            child: Text(
                              (i?.plot.isNotEmpty ?? false) ? i!.plot : s.plot,
                              style: const TextStyle(fontSize: 15, height: 1.45),
                            ),
                          ),
                        if ((i?.cast ?? '').isNotEmpty) ...[
                          const SizedBox(height: 12),
                          Text('Avec : ${i!.cast}',
                              maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: C.muted)),
                        ],
                      ],
                    ),
                  ),
                  if (i == null && error == null)
                    const SliverToBoxAdapter(
                      child: Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator())),
                    ),
                  if (error != null)
                    SliverToBoxAdapter(
                      child: Column(
                        children: [
                          EmptyState(Icons.error_outline, error!),
                          PillButton(label: 'Réessayer', onTap: _load),
                        ],
                      ),
                    ),
                  if (seasons.length > 1)
                    SliverToBoxAdapter(
                      child: CategoryChips(
                        items: [for (final n in seasons) MapEntry('$n', 'Saison $n')],
                        selected: '$season',
                        onSelect: (v) => setState(() => season = int.tryParse(v)),
                      ),
                    ),
                  SliverPadding(
                    padding: EdgeInsets.fromLTRB(wide ? 48 : 16, 8, wide ? 48 : 16, 40),
                    sliver: SliverList.builder(
                      itemCount: episodes.length,
                      itemBuilder: (_, k) => _EpisodeRow(
                        episode: episodes[k],
                        fallbackImage: s.backdrop.isNotEmpty ? s.backdrop : s.poster,
                        onTap: () => Launcher.playEpisode(context, s, i!, episodes[k]),
                      ),
                    ),
                  ),
                ],
              ),
              const _BackButton(),
            ],
          );
        },
      ),
    );
  }
}

class _EpisodeRow extends StatelessWidget {
  final Episode episode;
  final String fallbackImage;
  final VoidCallback onTap;

  const _EpisodeRow({required this.episode, required this.fallbackImage, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final e = episode;
    final p = AppState.I.progressFor('ep:${e.id}');
    final done = p != null && p['done'] == true;
    final pos = p == null ? 0 : asInt(p['pos']);
    final dur = p == null ? 0 : asInt(p['dur']);
    final wide = isWide(context);
    final title = e.title.isEmpty ? 'Épisode ${e.number}' : e.title;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Focusable(
        onTap: onTap,
        focusScale: 1.02,
        child: Container(
          color: C.surface,
          padding: const EdgeInsets.all(10),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: wide ? 220 : 136,
                child: AspectRatio(
                  aspectRatio: 16 / 9,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        NetImage(e.image.isNotEmpty ? e.image : fallbackImage, label: title, cacheWidth: 440),
                        const Center(child: Icon(Icons.play_circle_outline_rounded, size: 34, color: Colors.white70)),
                        if (!done && pos > 0 && dur > 0)
                          Positioned(
                            left: 0,
                            right: 0,
                            bottom: 0,
                            child: LinearProgressIndicator(
                              value: pos / dur,
                              minHeight: 4,
                              color: C.accent,
                              backgroundColor: Colors.black54,
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text('${e.number}. $title',
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontWeight: FontWeight.w700)),
                        ),
                        if (done) const Icon(Icons.check_circle_rounded, color: C.accent, size: 18),
                      ],
                    ),
                    if (e.durationSecs > 0)
                      Text('${(e.durationSecs / 60).round()} min', style: const TextStyle(color: C.muted, fontSize: 12)),
                    if (e.plot.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(e.plot,
                          maxLines: wide ? 3 : 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: C.muted, fontSize: 13)),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
