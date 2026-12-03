import 'package:flutter/material.dart';

import '../core/app_state.dart';
import '../core/models.dart';
import '../core/theme.dart';
import '../widgets/common.dart';
import 'details_screens.dart';

enum CatalogKind { movies, series }

class CatalogScreen extends StatefulWidget {
  final CatalogKind kind;
  const CatalogScreen({super.key, required this.kind});

  @override
  State<CatalogScreen> createState() => _CatalogScreenState();
}

class _CatalogScreenState extends State<CatalogScreen> {
  String selected = '__recent';
  final _scroll = ScrollController();

  bool get isMovies => widget.kind == CatalogKind.movies;

  List<MapEntry<String, String>> _categories() {
    final s = AppState.I;
    final cats = isMovies ? s.vodCats : s.seriesCats;
    final items = isMovies ? s.movies.map((m) => m.categoryId) : s.series.map((x) => x.categoryId);
    final used = items.toSet();
    return [
      const MapEntry('__recent', 'Récents'),
      const MapEntry('__fav', 'Ma liste'),
      for (final c in cats)
        if (used.contains(c.id)) MapEntry(c.id, c.name),
    ];
  }

  List<_Entry> _items() {
    final s = AppState.I;
    if (isMovies) {
      Iterable<Movie> list = s.movies;
      if (selected == '__fav') {
        list = list.where((m) => s.isFav('movie:${m.id}'));
      } else if (selected == '__recent') {
        list = ([...s.movies]..sort((a, b) => b.added.compareTo(a.added))).take(300);
      } else {
        list = list.where((m) => m.categoryId == selected);
      }
      return list
          .map((m) => _Entry(m.name, m.poster, m.rating, () {
                Navigator.of(context).push(MaterialPageRoute(builder: (_) => MovieDetailScreen(movie: m)));
              }))
          .toList();
    }
    Iterable<Series> list = s.series;
    if (selected == '__fav') {
      list = list.where((x) => s.isFav('series:${x.id}'));
    } else if (selected == '__recent') {
      list = ([...s.series]..sort((a, b) => b.lastModified.compareTo(a.lastModified))).take(300);
    } else {
      list = list.where((x) => x.categoryId == selected);
    }
    return list
        .map((x) => _Entry(x.name, x.poster, x.rating, () {
              Navigator.of(context).push(MaterialPageRoute(builder: (_) => SeriesDetailScreen(series: x)));
            }))
        .toList();
  }

  void _select(String id) {
    setState(() => selected = id);
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: AppState.I,
      builder: (context, _) {
        final cats = _categories();
        final items = _items();
        final wide = isWide(context);
        final pw = posterWidth(context);

        final grid = items.isEmpty
            ? EmptyState(
                isMovies ? Icons.movie_outlined : Icons.video_library_outlined,
                selected == '__fav' ? 'Rien dans ta liste pour le moment.' : 'Aucun contenu dans cette catégorie.',
              )
            : GridView.builder(
                controller: _scroll,
                clipBehavior: Clip.none,
                padding: EdgeInsets.fromLTRB(wide ? 28 : 16, 12, wide ? 28 : 16, 40),
                gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
                  maxCrossAxisExtent: pw + 16,
                  mainAxisSpacing: 14,
                  crossAxisSpacing: 14,
                  childAspectRatio: pw / (pw * 1.5 + 44),
                ),
                itemCount: items.length,
                itemBuilder: (_, i) => PosterCard(
                  width: pw,
                  title: items[i].title,
                  image: items[i].image,
                  badge: items[i].rating > 0 ? '★ ${items[i].rating.toStringAsFixed(1)}' : '',
                  onTap: items[i].onTap,
                ),
              );

        if (wide) {
          return Row(
            children: [
              SizedBox(
                width: 250,
                child: FocusTraversalGroup(
                  child: _CategoryList(cats: cats, selected: selected, onSelect: _select),
                ),
              ),
              Expanded(
                child: SafeArea(
                  left: false,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(28, 24, 28, 4),
                        child: Text(
                          cats.firstWhere((c) => c.key == selected, orElse: () => cats.first).value,
                          style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800),
                        ),
                      ),
                      Expanded(child: FocusTraversalGroup(child: grid)),
                    ],
                  ),
                ),
              ),
            ],
          );
        }
        return SafeArea(
          bottom: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
                child: Text(isMovies ? 'Films' : 'Séries',
                    style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w900)),
              ),
              CategoryChips(items: cats, selected: selected, onSelect: _select),
              Expanded(child: grid),
            ],
          ),
        );
      },
    );
  }
}

class _Entry {
  final String title;
  final String image;
  final double rating;
  final VoidCallback onTap;
  _Entry(this.title, this.image, this.rating, this.onTap);
}

class _CategoryList extends StatelessWidget {
  final List<MapEntry<String, String>> cats;
  final String selected;
  final ValueChanged<String> onSelect;

  const _CategoryList({required this.cats, required this.selected, required this.onSelect});

  @override
  Widget build(BuildContext context) {
    return Container(
      color: const Color(0xFF101016),
      child: ListView.builder(
        padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 10),
        itemCount: cats.length,
        itemBuilder: (_, i) {
          final c = cats[i];
          final sel = c.key == selected;
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 2),
            child: Focusable(
              radius: 8,
              focusScale: 1.02,
              autofocus: sel,
              onTap: () => onSelect(c.key),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                color: sel ? C.accent.withValues(alpha: 0.22) : Colors.transparent,
                child: Text(
                  c.value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: sel ? Colors.white : C.muted, fontWeight: FontWeight.w600),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
