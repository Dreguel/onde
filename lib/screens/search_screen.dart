import 'dart:async';

import 'package:flutter/material.dart';

import '../core/app_state.dart';
import '../core/launcher.dart';
import '../core/models.dart';
import '../core/theme.dart';
import '../widgets/common.dart';
import '../widgets/tv_text_field.dart';
import 'details_screens.dart';

const _accents = {
  'à': 'a', 'â': 'a', 'ä': 'a', 'á': 'a', 'ã': 'a',
  'é': 'e', 'è': 'e', 'ê': 'e', 'ë': 'e',
  'î': 'i', 'ï': 'i', 'í': 'i',
  'ô': 'o', 'ö': 'o', 'ó': 'o', 'õ': 'o',
  'ù': 'u', 'û': 'u', 'ü': 'u', 'ú': 'u',
  'ç': 'c', 'ñ': 'n',
};

String norm(String s) {
  final b = StringBuffer();
  for (final ch in s.toLowerCase().split('')) {
    b.write(_accents[ch] ?? ch);
  }
  return b.toString();
}

class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final _ctrl = TextEditingController();
  Timer? _debounce;
  List<LiveChannel> ch = [];
  List<Movie> mv = [];
  List<Series> sr = [];
  String query = '';

  @override
  void dispose() {
    _debounce?.cancel();
    _ctrl.dispose();
    super.dispose();
  }

  void _onChanged(String v) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), () => _run(v));
  }

  void _run(String v) {
    final q = norm(v.trim());
    final s = AppState.I;
    if (q.length < 2) {
      setState(() {
        query = '';
        ch = [];
        mv = [];
        sr = [];
      });
      return;
    }
    final words = q.split(RegExp(r'\s+'));
    bool match(String name) {
      final n = norm(name);
      return words.every(n.contains);
    }

    setState(() {
      query = q;
      ch = s.channels.where((c) => match(c.name)).take(40).toList();
      mv = s.movies.where((m) => match(m.name)).take(60).toList();
      sr = s.series.where((x) => match(x.name)).take(60).toList();
    });
  }

  @override
  Widget build(BuildContext context) {
    final pw = posterWidth(context);
    final posterH = pw * 1.5 + 64;
    final wide = isWide(context);
    return SafeArea(
      bottom: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(wide ? 28 : 20, 20, wide ? 28 : 20, 8),
            child: TvTextField(
              child: TextField(
              controller: _ctrl,
              autofocus: !wide,
              onChanged: _onChanged,
              onSubmitted: _run,
              textInputAction: TextInputAction.search,
              style: const TextStyle(fontSize: 18),
              decoration: InputDecoration(
                hintText: 'Chaîne, film, série…',
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: _ctrl.text.isEmpty
                    ? null
                    : IconButton(
                        icon: const Icon(Icons.close_rounded),
                        onPressed: () {
                          _ctrl.clear();
                          _run('');
                        },
                      ),
              )),
            ),
          ),
          Expanded(
            child: query.isEmpty
                ? const EmptyState(Icons.search_rounded, 'Tape au moins 2 lettres.')
                : (ch.isEmpty && mv.isEmpty && sr.isEmpty)
                    ? const EmptyState(Icons.search_off_rounded, 'Aucun résultat.')
                    : ListView(
                        children: [
                          Rail(
                            title: 'Chaînes (${ch.length})',
                            count: ch.length,
                            itemWidth: 170,
                            height: 170 * 9 / 16 + 60,
                            builder: (_, i) => WideCard(
                              width: 170,
                              title: ch[i].name,
                              image: ch[i].logo,
                              fit: BoxFit.contain,
                              onTap: () => Launcher.playChannels(context, ch, i),
                            ),
                          ),
                          Rail(
                            title: 'Films (${mv.length})',
                            count: mv.length,
                            itemWidth: pw,
                            height: posterH,
                            builder: (_, i) => PosterCard(
                              width: pw,
                              title: mv[i].name,
                              image: mv[i].poster,
                              onTap: () => Navigator.of(context)
                                  .push(MaterialPageRoute(builder: (_) => MovieDetailScreen(movie: mv[i]))),
                            ),
                          ),
                          Rail(
                            title: 'Séries (${sr.length})',
                            count: sr.length,
                            itemWidth: pw,
                            height: posterH,
                            builder: (_, i) => PosterCard(
                              width: pw,
                              title: sr[i].name,
                              image: sr[i].poster,
                              onTap: () => Navigator.of(context)
                                  .push(MaterialPageRoute(builder: (_) => SeriesDetailScreen(series: sr[i]))),
                            ),
                          ),
                          const SizedBox(height: 40),
                        ],
                      ),
          ),
        ],
      ),
    );
  }
}
