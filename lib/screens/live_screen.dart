import 'dart:async';

import 'package:flutter/material.dart';

import '../core/app_state.dart';
import '../core/launcher.dart';
import '../core/models.dart';
import '../core/theme.dart';
import '../widgets/common.dart';

class LiveScreen extends StatefulWidget {
  const LiveScreen({super.key});

  @override
  State<LiveScreen> createState() => _LiveScreenState();
}

class _LiveScreenState extends State<LiveScreen> {
  String selected = '__all';
  LiveChannel? focused;
  List<EpgEntry> epg = [];
  bool epgLoading = false;
  Timer? _epgDebounce;
  final _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    final s = AppState.I;
    if (s.favorites.any((f) => f.startsWith('live:'))) {
      selected = '__fav';
    }
  }

  @override
  void dispose() {
    _epgDebounce?.cancel();
    _scroll.dispose();
    super.dispose();
  }

  List<MapEntry<String, String>> _categories() {
    final s = AppState.I;
    final used = s.channels.map((c) => c.categoryId).toSet();
    return [
      const MapEntry('__all', 'Toutes les chaînes'),
      const MapEntry('__fav', 'Favoris'),
      const MapEntry('__recent', 'Récentes'),
      for (final c in s.liveCats)
        if (used.contains(c.id)) MapEntry(c.id, c.name),
    ];
  }

  String filter = '';

  List<LiveChannel> _channels() {
    final all = _channelsFor();
    if (filter.isEmpty) return all;
    final f = filter.toLowerCase();
    return all.where((c) => c.name.toLowerCase().contains(f)).toList();
  }

  List<LiveChannel> _channelsFor() {
    final s = AppState.I;
    switch (selected) {
      case '__all':
        return s.channels;
      case '__fav':
        return s.channels.where((c) => s.isFav('live:${c.id}')).toList();
      case '__recent':
        return s.recentChannels.map((id) => s.channelById[id]).whereType<LiveChannel>().toList();
      default:
        return s.channels.where((c) => c.categoryId == selected).toList();
    }
  }

  void _onFocusChannel(LiveChannel c) {
    if (focused?.id == c.id) return;
    setState(() {
      focused = c;
      epg = [];
      epgLoading = true;
    });
    _epgDebounce?.cancel();
    _epgDebounce = Timer(const Duration(milliseconds: 450), () async {
      final list = await AppState.I.api!.shortEpg(c.id, limit: 6);
      if (mounted && focused?.id == c.id) {
        setState(() {
          epg = list;
          epgLoading = false;
        });
      }
    });
  }

  void _select(String id) {
    setState(() => selected = id);
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: AppState.I,
      builder: (context, _) {
        final cats = _categories();
        final list = _channels();
        final wide = isWide(context);

        final channelList = list.isEmpty
            ? EmptyState(
                Icons.live_tv_outlined,
                selected == '__fav'
                    ? "Pas encore de favoris.\nPendant une chaîne, appuie sur « Favori » pour l'ajouter ici."
                    : 'Aucune chaîne ici.',
              )
            : ListView.builder(
                controller: _scroll,
                keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                padding: EdgeInsets.fromLTRB(wide ? 16 : 12, 8, wide ? 16 : 12, 40),
                itemExtent: 74,
                itemCount: list.length,
                itemBuilder: (_, i) {
                  final c = list[i];
                  final fav = AppState.I.isFav('live:${c.id}');
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Focusable(
                      focusScale: 1.02,
                      radius: 8,
                      autofocus: wide && i == 0 && selected != '__all',
                      onFocus: (f) {
                        if (f) _onFocusChannel(c);
                      },
                      onTap: () => Launcher.playChannels(context, list, i),
                      onLongPress: () => Menus.channel(context, list, i),
                      child: Container(
                        color: C.surface,
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        child: Row(
                          children: [
                            SizedBox(
                              width: 40,
                              child: Text(
                                c.num > 0 ? '${c.num}' : '',
                                style: const TextStyle(color: C.muted, fontWeight: FontWeight.w600),
                              ),
                            ),
                            Container(
                              width: 72,
                              height: 44,
                              padding: const EdgeInsets.all(4),
                              decoration: BoxDecoration(color: C.surface2, borderRadius: BorderRadius.circular(6)),
                              child: NetImage(c.logo, fit: BoxFit.contain, label: c.name, cacheWidth: 160),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Text(c.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontWeight: FontWeight.w600)),
                            ),
                            if (fav) const Icon(Icons.star_rounded, color: Colors.amber, size: 20),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              );

        if (wide) {
          return Row(
            children: [
              SizedBox(
                width: 200,
                child: Container(
                  color: const Color(0xFF101016),
                  child: FocusTraversalGroup(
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
                            onTap: () => _select(c.key),
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                              color: sel ? C.accent.withValues(alpha: 0.22) : Colors.transparent,
                              child: Text(c.value,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(color: sel ? Colors.white : C.muted, fontWeight: FontWeight.w600)),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
              ),
              Expanded(child: SafeArea(left: false, right: false, child: FocusTraversalGroup(child: channelList))),
              if (MediaQuery.sizeOf(context).width >= 940)
                SizedBox(width: 260, child: _InfoPanel(channel: focused, epg: epg, loading: epgLoading)),
            ],
          );
        }

        final current = cats.firstWhere((c) => c.key == selected, orElse: () => cats.first);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 6),
              child: Row(
                children: [
                  Flexible(
                    flex: 3,
                    child: CategoryButton(
                      label: current.value,
                      onTap: () async {
                        final counts = <String, int>{};
                        for (final c in AppState.I.channels) {
                          counts[c.categoryId] = (counts[c.categoryId] ?? 0) + 1;
                        }
                        final pick = await pickFromList(
                          context,
                          title: 'Catégories de chaînes',
                          items: cats,
                          selected: selected,
                          counts: counts,
                        );
                        if (pick != null) _select(pick);
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    flex: 2,
                    child: SizedBox(
                      height: 42,
                      child: TextField(
                        onChanged: (v) => setState(() => filter = v.trim()),
                        textInputAction: TextInputAction.search,
                        decoration: const InputDecoration(
                          hintText: 'Filtrer',
                          prefixIcon: Icon(Icons.search_rounded, size: 20),
                          isDense: true,
                          contentPadding: EdgeInsets.symmetric(vertical: 10),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 2),
              child: Text('${list.length} chaîne${list.length > 1 ? 's' : ''}  ·  appui long = favori',
                  style: const TextStyle(color: C.muted, fontSize: 12)),
            ),
            Expanded(child: channelList),
          ],
        );
      },
    );
  }
}

class _InfoPanel extends StatelessWidget {
  final LiveChannel? channel;
  final List<EpgEntry> epg;
  final bool loading;

  const _InfoPanel({required this.channel, required this.epg, required this.loading});

  @override
  Widget build(BuildContext context) {
    final c = channel;
    return Container(
      color: const Color(0xFF101016),
      padding: const EdgeInsets.fromLTRB(16, 24, 16, 16),
      child: c == null
          ? const EmptyState(Icons.tv_rounded, 'Sélectionne une chaîne pour voir le programme.')
          : ListenableBuilder(
              listenable: AppState.I,
              builder: (context, _) {
                final fav = AppState.I.isFav('live:${c.id}');
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      height: 80,
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(color: C.surface2, borderRadius: BorderRadius.circular(10)),
                      child: NetImage(c.logo, fit: BoxFit.contain, label: c.name, cacheWidth: 300),
                    ),
                    const SizedBox(height: 14),
                    Text(c.name, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
                    const SizedBox(height: 12),
                    PillButton(
                      label: fav ? 'Retirer des favoris' : 'Ajouter aux favoris',
                      icon: fav ? Icons.star_rounded : Icons.star_outline_rounded,
                      onTap: () => AppState.I.toggleFav('live:${c.id}'),
                    ),
                    const SizedBox(height: 18),
                    const Text('Programme', style: TextStyle(color: C.muted, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 8),
                    if (loading) const LinearProgressIndicator(minHeight: 2),
                    if (!loading && epg.isEmpty)
                      const Text('Pas de guide des programmes pour cette chaîne.', style: TextStyle(color: C.muted)),
                    Expanded(
                      child: ListView(
                        children: [
                          for (final e in epg)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 12),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '${fmtHour(e.start)} – ${fmtHour(e.end)}${e.isNow ? '  ·  EN COURS' : ''}',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      color: e.isNow ? C.accent2 : C.muted,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(e.title, style: const TextStyle(fontWeight: FontWeight.w600)),
                                  if (e.isNow) ...[
                                    const SizedBox(height: 6),
                                    LinearProgressIndicator(
                                      value: e.progress,
                                      minHeight: 3,
                                      color: C.accent2,
                                      backgroundColor: Colors.white12,
                                    ),
                                    if (e.description.isNotEmpty) ...[
                                      const SizedBox(height: 6),
                                      Text(e.description,
                                          maxLines: 4,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(color: C.muted, fontSize: 13)),
                                    ],
                                  ],
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                );
              },
            ),
    );
  }
}
