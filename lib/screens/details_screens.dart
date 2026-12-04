import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/app_state.dart';
import '../core/launcher.dart';
import '../core/models.dart';
import '../core/theme.dart';
import '../widgets/common.dart';

/// En-tête commun. TV/tablette : image à droite, texte à gauche.
/// Téléphone : grande image 16:9 en haut, contenu en dessous.
class _Header extends StatelessWidget {
  final String image;
  final String poster;
  final String title;
  final List<Widget> children;

  const _Header({required this.image, required this.poster, required this.title, required this.children});

  @override
  Widget build(BuildContext context) {
    final wide = isWide(context);
    final size = MediaQuery.sizeOf(context);
    if (!wide) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AspectRatio(
            aspectRatio: 16 / 10,
            child: ShaderMask(
              // L'image se fond dans le fond d'ambiance
              shaderCallback: (r) => const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Colors.white, Colors.white, Color(0x00FFFFFF)],
                stops: [0, 0.55, 1],
              ).createShader(r),
              blendMode: BlendMode.dstIn,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  NetImage(image.isNotEmpty ? image : poster, label: title, cacheWidth: 900),
                  const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Color(0x99000000), Color(0x00000000)],
                        stops: [0, 0.35],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 0, 18, 8),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: children),
          ),
        ],
      );
    }
    return Stack(
      children: [
        Positioned(
          right: 0,
          top: 0,
          width: size.width * 0.7,
          height: math.min(480, size.height * 0.85),
          // L'image se fond à gauche et en bas dans le fond d'ambiance (pas de bord visible)
          child: RepaintBoundary(child: ShaderMask(
            shaderCallback: (r) => const LinearGradient(
              colors: [Color(0x00FFFFFF), Colors.white],
              stops: [0.0, 0.5],
            ).createShader(r),
            blendMode: BlendMode.dstIn,
            child: ShaderMask(
              shaderCallback: (r) => const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Colors.white, Colors.white, Color(0x00FFFFFF)],
                stops: [0, 0.5, 1],
              ).createShader(r),
              blendMode: BlendMode.dstIn,
              child: NetImage(image.isNotEmpty ? image : poster, label: title, cacheWidth: 1280),
            ),
          )),
        ),
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(40, 70, 40, 16),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (poster.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(right: 28),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: SizedBox(width: 170, height: 255, child: NetImage(poster, label: title, cacheWidth: 400)),
                    ),
                  ),
                Expanded(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 640),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: children),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// Fond aux couleurs de l'affiche (image minuscule étirée = flou sans coût).
class _Ambient extends StatelessWidget {
  final String image;
  const _Ambient({required this.image});

  @override
  Widget build(BuildContext context) {
    return Positioned.fill(
      child: IgnorePointer(
        child: Stack(
          fit: StackFit.expand,
          children: [
            AmbientBackground(image: image, opacity: 0.42),
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0x6608080E), Color(0xD908080E), C.bg],
                  stops: [0, 0.45, 0.85],
                ),
              ),
            ),
          ],
        ),
      ),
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

/// Bouton principal : pleine largeur sur téléphone.
Widget _mainButton(BuildContext context, String label, VoidCallback onTap) {
  final wide = isWide(context);
  final b = PillButton(
    label: label,
    icon: Icons.play_arrow_rounded,
    primary: true,
    autofocus: true,
    expand: !wide,
    onTap: onTap,
  );
  return wide ? b : SizedBox(width: double.infinity, child: b);
}

/// Rangée de petits boutons : alignés à gauche sur TV, répartis sur toute la largeur au téléphone.
class _Actions extends StatelessWidget {
  final List<Widget> children;
  const _Actions({required this.children});

  @override
  Widget build(BuildContext context) {
    if (isWide(context)) return Wrap(spacing: 4, children: children);
    return Row(
      mainAxisAlignment: children.length > 2 ? MainAxisAlignment.spaceEvenly : MainAxisAlignment.start,
      children: [for (final c in children) Flexible(child: c)],
    );
  }
}

/// Petits boutons icône + texte (Ma liste, etc.), façon appli de streaming.
class _ActionIcon extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  const _ActionIcon({required this.icon, required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Focusable(
      onTap: onTap,
      radius: 10,
      focusScale: 1.05,
      child: SizedBox(
        width: 96,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 26),
              const SizedBox(height: 4),
              Text(label,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  style: const TextStyle(fontSize: 11.5, color: Colors.white70)),
            ],
          ),
        ),
      ),
    );
  }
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
    _load();
  }

  Future<void> _load() async {
    try {
      final i = await AppState.I.api!.movieInfo(widget.movie.id);
      if (mounted) setState(() => info = i);
    } catch (_) {}
    if (mounted) setState(() => loading = false);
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
          final s = AppState.I;
          final p = s.progressFor(key);
          final watched = s.isWatched(key);
          final pos = p == null || watched ? 0 : asInt(p['pos']);
          final dur = p == null ? 0 : asInt(p['dur']);
          final fav = s.isFav(key);
          final rating = (i?.rating ?? 0) > 0 ? i!.rating : m.rating;
          return Stack(
            children: [
              _Ambient(image: (i?.poster.isNotEmpty ?? false) ? i!.poster : m.poster),
              SingleChildScrollView(
                child: _Header(
                  image: i?.backdrop ?? '',
                  poster: (i?.poster.isNotEmpty ?? false) ? i!.poster : m.poster,
                  title: m.name,
                  children: [
                    Text(m.name,
                        maxLines: 4,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            fontSize: isWide(context) ? (m.name.length > 40 ? 30 : 36) : (m.name.length > 40 ? 21 : 26),
                            fontWeight: FontWeight.w900,
                            height: 1.1,
                            letterSpacing: -0.5)),
                    const SizedBox(height: 8),
                    _metaLine([
                      _year(i?.releaseDate ?? ''),
                      i?.duration ?? '',
                      if (rating > 0) '★ ${rating.toStringAsFixed(1)}',
                      if (watched) '✓ Vu',
                    ]),
                    if ((i?.genre ?? '').isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(i!.genre, style: const TextStyle(color: C.muted, fontSize: 13)),
                    ],
                    const SizedBox(height: 16),
                    _mainButton(context, pos > 0 ? 'Reprendre' : 'Lecture', () => Launcher.playMovie(context, m)),
                    if (pos > 0 && dur > 0) ...[
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(2),
                              child: LinearProgressIndicator(
                                value: pos / dur,
                                minHeight: 4,
                                color: C.accent,
                                backgroundColor: Colors.white24,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Text('Reste ${fmtDuration(Duration(seconds: math.max(0, dur - pos)))}',
                              style: const TextStyle(color: C.muted, fontSize: 12)),
                        ],
                      ),
                    ],
                    const SizedBox(height: 12),
                    _Actions(
                      children: [
                        _ActionIcon(
                          icon: fav ? Icons.check_rounded : Icons.add_rounded,
                          label: 'Ma liste',
                          onTap: () => s.toggleFav(key),
                        ),
                        if (pos > 0)
                          _ActionIcon(
                            icon: Icons.replay_rounded,
                            label: 'Depuis le début',
                            onTap: () => Launcher.playMovie(context, m, fromStart: true),
                          ),
                        _ActionIcon(
                          icon: watched ? Icons.visibility_off_outlined : Icons.check_circle_outline_rounded,
                          label: watched ? 'Non vu' : 'Marquer vu',
                          onTap: () => s.markWatched(key, Launcher.movieItem(m).meta, !watched),
                        ),
                        if (pos > 0)
                          _ActionIcon(
                            icon: Icons.remove_circle_outline_rounded,
                            label: 'Retirer de Continuer',
                            onTap: () => s.removeProgress(key),
                          ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    if (loading) const LinearProgressIndicator(minHeight: 2),
                    if ((i?.plot ?? '').isNotEmpty) Text(i!.plot, style: const TextStyle(fontSize: 15, height: 1.45)),
                    if ((i?.cast ?? '').isNotEmpty) ...[
                      const SizedBox(height: 12),
                      Text('Avec : ${i!.cast}',
                          maxLines: 3, overflow: TextOverflow.ellipsis, style: const TextStyle(color: C.muted)),
                    ],
                    if ((i?.director ?? '').isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text('Réalisation : ${i!.director}', style: const TextStyle(color: C.muted)),
                    ],
                    const SizedBox(height: 30),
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
        final next = _nextToWatch(i);
        season = next?.season ?? (i.seasons.keys.isEmpty ? null : (i.seasons.keys.toList()..sort()).first);
      });
    } catch (e) {
      if (mounted) setState(() => error = e.toString());
    }
  }

  /// Épisode à reprendre (ou le suivant si le dernier vu est terminé).
  Episode? _nextToWatch(SeriesInfo i) {
    final all = Launcher.flatEpisodes(i);
    Episode? best;
    int bestAt = 0;
    for (final e in all) {
      final p = AppState.I.progressFor('ep:${e.id}');
      if (p == null) continue;
      final at = asInt(p['at']);
      if (at > bestAt) {
        bestAt = at;
        best = e;
      }
    }
    if (best == null) return null;
    if (AppState.I.isWatched('ep:${best.id}')) {
      final idx = all.indexWhere((e) => e.id == best!.id);
      if (idx >= 0 && idx < all.length - 1) return all[idx + 1];
    }
    return best;
  }

  Future<void> _pickSeason(List<int> seasons) async {
    final i = info;
    if (i == null) return;
    final pick = await pickFromList(
      context,
      title: 'Saisons',
      items: [for (final n in seasons) MapEntry('$n', n == 0 ? 'Bonus' : 'Saison $n')],
      selected: '$season',
      counts: {for (final n in seasons) '$n': i.seasons[n]?.length ?? 0},
    );
    if (pick != null) setState(() => season = int.tryParse(pick));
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
          final st = AppState.I;
          final fav = st.isFav(key);
          final next = i == null ? null : _nextToWatch(i);
          final firstEp = i == null ? null : Launcher.flatEpisodes(i).firstOrNull;
          final target = next ?? firstEp;
          final started = next != null && !st.isWatched('ep:${next.id}');
          final seasons = i == null ? <int>[] : (i.seasons.keys.toList()..sort());
          final episodes = (i != null && season != null) ? (i.seasons[season] ?? <Episode>[]) : <Episode>[];
          final inProgress = st.progress.values.any((v) => v['seriesId'] == s.id && v['done'] != true);

          return Stack(
            children: [
              _Ambient(image: (i?.backdrop.isNotEmpty ?? false) ? i!.backdrop : (s.backdrop.isNotEmpty ? s.backdrop : s.poster)),
              CustomScrollView(
                slivers: [
                  SliverToBoxAdapter(
                    child: _Header(
                      image: (i?.backdrop.isNotEmpty ?? false) ? i!.backdrop : s.backdrop,
                      poster: s.poster,
                      title: s.name,
                      children: [
                        Text(s.name,
                            maxLines: 4,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                                fontSize: wide ? (s.name.length > 40 ? 30 : 36) : (s.name.length > 40 ? 21 : 26),
                                fontWeight: FontWeight.w900,
                                height: 1.1,
                                letterSpacing: -0.5)),
                        const SizedBox(height: 8),
                        _metaLine([
                          _year(s.year.isNotEmpty ? s.year : (i?.releaseDate ?? '')),
                          if (seasons.isNotEmpty) '${seasons.length} saison${seasons.length > 1 ? 's' : ''}',
                          if (s.rating > 0) '★ ${s.rating.toStringAsFixed(1)}',
                        ]),
                        if (((i?.genre.isNotEmpty ?? false) ? i!.genre : s.genre).isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text((i?.genre.isNotEmpty ?? false) ? i!.genre : s.genre,
                              style: const TextStyle(color: C.muted, fontSize: 13)),
                        ],
                        const SizedBox(height: 16),
                        if (i != null && target != null)
                          _mainButton(
                            context,
                            '${started ? 'Reprendre' : 'Lecture'}  S${target.season} É${target.number}',
                            () => Launcher.playEpisode(context, s, i, target),
                          ),
                        const SizedBox(height: 10),
                        _Actions(
                          children: [
                            _ActionIcon(
                              icon: fav ? Icons.check_rounded : Icons.add_rounded,
                              label: 'Ma liste',
                              onTap: () => st.toggleFav(key),
                            ),
                            if (inProgress)
                              _ActionIcon(
                                icon: Icons.remove_circle_outline_rounded,
                                label: 'Retirer de Continuer',
                                onTap: () => st.removeFromContinue('', {'seriesId': s.id}),
                              ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        if ((i?.plot.isNotEmpty ?? false) || s.plot.isNotEmpty)
                          Text(
                            (i?.plot.isNotEmpty ?? false) ? i!.plot : s.plot,
                            maxLines: wide ? 5 : 6,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 15, height: 1.45),
                          ),
                        if ((i?.cast ?? '').isNotEmpty) ...[
                          const SizedBox(height: 10),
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
                  // Sélecteur de saison : un bouton « Saison 2 ▾ » qui ouvre la liste
                  if (seasons.isNotEmpty)
                    SliverToBoxAdapter(
                      child: Padding(
                        // TV : aligné sous la colonne de texte (sous « Ma liste ») pour que ↓ arrive dessus
                        padding: EdgeInsets.fromLTRB(wide ? (s.poster.isNotEmpty ? 238 : 40) : 18, 14, wide ? 40 : 18, 4),
                        child: Row(
                          children: [
                            if (seasons.length > 1)
                              CategoryButton(
                                label: season == 0 ? 'Bonus' : 'Saison $season',
                                onTap: () => _pickSeason(seasons),
                              )
                            else
                              Text(season == 0 ? 'Bonus' : 'Saison $season',
                                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                            const SizedBox(width: 12),
                            Text('${episodes.length} épisode${episodes.length > 1 ? 's' : ''}',
                                style: const TextStyle(color: C.muted)),
                          ],
                        ),
                      ),
                    ),
                  SliverPadding(
                    padding: EdgeInsets.fromLTRB(wide ? 40 : 12, 6, wide ? 40 : 12, 40),
                    sliver: SliverList.builder(
                      itemCount: episodes.length,
                      itemBuilder: (_, k) => _EpisodeRow(
                        episode: episodes[k],
                        fallbackImage: s.backdrop.isNotEmpty ? s.backdrop : s.poster,
                        onTap: () => Launcher.playEpisode(context, s, i!, episodes[k]),
                        onMenu: () => Menus.episode(context, s, i!, episodes[k]),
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
  final VoidCallback onMenu;

  const _EpisodeRow({required this.episode, required this.fallbackImage, required this.onTap, required this.onMenu});

  @override
  Widget build(BuildContext context) {
    final e = episode;
    final p = AppState.I.progressFor('ep:${e.id}');
    final done = p != null && p['done'] == true;
    final pos = p == null ? 0 : asInt(p['pos']);
    final dur = p == null ? 0 : asInt(p['dur']);
    final wide = isWide(context);
    final raw = e.title.isEmpty ? 'Épisode ${e.number}' : e.title;
    final title = raw.replaceAll(RegExp(r'^.*?S\d+\s*E\d+\s*[-–:]?\s*', caseSensitive: false), '').trim();

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Focusable(
        onTap: onTap,
        onLongPress: onMenu,
        focusScale: 1.02,
        child: Container(
          color: Colors.white.withValues(alpha: 0.05),
          padding: const EdgeInsets.all(10),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: wide ? 210 : 128,
                child: AspectRatio(
                  aspectRatio: 16 / 9,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        NetImage(e.image.isNotEmpty ? e.image : fallbackImage, label: title, cacheWidth: 440),
                        const Center(child: Icon(Icons.play_circle_outline_rounded, size: 32, color: Colors.white70)),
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
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text('${e.number}. ${title.isEmpty ? 'Épisode ${e.number}' : title}',
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontWeight: FontWeight.w700)),
                        ),
                        if (done) const Icon(Icons.check_circle_rounded, color: C.accent2, size: 18),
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
