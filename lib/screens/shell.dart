import 'package:flutter/material.dart';

import '../core/app_state.dart';
import '../core/theme.dart';
import '../core/updater.dart';
import '../widgets/common.dart';
import 'catalog_screen.dart';
import 'home_screen.dart';
import 'live_screen.dart';
import 'search_screen.dart';
import 'settings_screen.dart';

class _NavItem {
  final IconData icon;
  final String label;
  const _NavItem(this.icon, this.label);
}

const _items = [
  _NavItem(Icons.home_rounded, 'Accueil'),
  _NavItem(Icons.live_tv_rounded, 'Direct'),
  _NavItem(Icons.movie_rounded, 'Films'),
  _NavItem(Icons.video_library_rounded, 'Séries'),
  _NavItem(Icons.search_rounded, 'Recherche'),
  _NavItem(Icons.settings_rounded, 'Réglages'),
];

class Shell extends StatefulWidget {
  const Shell({super.key});

  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  int tab = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!AppState.I.hasCatalog) AppState.I.loadCatalog();
    });
    // Vérifie s'il existe une nouvelle version (Android uniquement)
    Future.delayed(const Duration(seconds: 3), () {
      if (mounted) Updater.checkOnLaunch(context);
    });
  }

  Widget _page() {
    switch (tab) {
      case 1:
        return const LiveScreen();
      case 2:
        return const CatalogScreen(kind: CatalogKind.movies);
      case 3:
        return const CatalogScreen(kind: CatalogKind.series);
      case 4:
        return const SearchScreen();
      case 5:
        return const SettingsScreen();
      default:
        return HomeScreen(onNavigate: (i) => setState(() => tab = i));
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: AppState.I,
      builder: (context, _) {
        final s = AppState.I;
        Widget body;
        if (s.loading && !s.hasCatalog) {
          body = const _Loading();
        } else if (!s.hasCatalog && s.loadError != null) {
          body = _LoadError(error: s.loadError!);
        } else {
          body = KeyedSubtree(key: ValueKey(tab), child: _page());
        }

        final wrapped = isWide(context)
            ? Scaffold(
                body: Row(
                  children: [
                    _SideNav(selected: tab, onSelect: (i) => setState(() => tab = i)),
                    Expanded(child: body),
                  ],
                ),
              )
            : null;
        if (wrapped != null) {
          return PopScope(
            canPop: tab == 0,
            onPopInvokedWithResult: (didPop, _) {
              if (!didPop) setState(() => tab = 0);
            },
            child: wrapped,
          );
        }
        return PopScope(
          canPop: tab == 0,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop) setState(() => tab = 0);
          },
          child: Scaffold(
          body: body,
          bottomNavigationBar: NavigationBar(
            backgroundColor: C.surface,
            indicatorColor: C.accent.withValues(alpha: 0.25),
            selectedIndex: tab,
            height: 64,
            labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
            onDestinationSelected: (i) => setState(() => tab = i),
            destinations: [for (final it in _items) NavigationDestination(icon: Icon(it.icon), label: it.label)],
          ),
        ),
        );
      },
    );
  }
}

/// Menu latéral pour la TV (télécommande).
class _SideNav extends StatelessWidget {
  final int selected;
  final ValueChanged<int> onSelect;
  const _SideNav({required this.selected, required this.onSelect});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 180,
      color: C.surface,
      child: SafeArea(
        right: false,
        child: FocusTraversalGroup(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(22, 24, 16, 20),
                child: ShaderMask(
                  shaderCallback: (r) => const LinearGradient(colors: [C.accent2, C.accent, C.pink]).createShader(r),
                  child: const Text('UTOPIA',
                      style: TextStyle(fontSize: 30, fontWeight: FontWeight.w900, letterSpacing: 3, color: Colors.white)),
                ),
              ),
              for (var i = 0; i < _items.length; i++)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
                  child: Focusable(
                    autofocus: i == selected,
                    radius: 10,
                    focusScale: 1.03,
                    onTap: () => onSelect(i),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                      color: i == selected ? C.accent.withValues(alpha: 0.22) : Colors.transparent,
                      child: Row(
                        children: [
                          Icon(_items[i].icon, color: i == selected ? Colors.white : C.muted),
                          const SizedBox(width: 14),
                          Text(
                            _items[i].label,
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              color: i == selected ? Colors.white : C.muted,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Loading extends StatelessWidget {
  const _Loading();

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(width: 48, height: 48, child: CircularProgressIndicator(strokeWidth: 3)),
          SizedBox(height: 18),
          Text('Chargement des chaînes, films et séries…', style: TextStyle(color: C.muted)),
          SizedBox(height: 4),
          Text('La première fois, ça peut prendre quelques secondes.', style: TextStyle(color: C.muted, fontSize: 12)),
        ],
      ),
    );
  }
}

class _LoadError extends StatelessWidget {
  final String error;
  const _LoadError({required this.error});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.cloud_off_rounded, size: 52, color: C.muted),
            const SizedBox(height: 12),
            Text(error, textAlign: TextAlign.center, style: const TextStyle(color: C.muted)),
            const SizedBox(height: 18),
            Wrap(
              spacing: 10,
              children: [
                PillButton(label: 'Réessayer', primary: true, autofocus: true, onTap: AppState.I.loadCatalog),
                PillButton(label: 'Changer de compte', onTap: AppState.I.logout),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
