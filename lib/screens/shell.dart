import 'package:flutter/material.dart';

import '../core/app_state.dart';
import '../core/theme.dart';
import '../core/updater.dart';
import '../widgets/common.dart';
import 'catalog_screen.dart';
import 'home_screen.dart';
import 'live_screen.dart';
import 'profiles_screen.dart';
import 'search_screen.dart';
import 'settings_screen.dart';

class _NavItem {
  final IconData icon;
  final IconData iconOn;
  final String label;
  const _NavItem(this.icon, this.iconOn, this.label);
}

// TV / tablette : menu latéral avec tout. Téléphone : 4 onglets + icônes en haut.
const _items = [
  _NavItem(Icons.home_outlined, Icons.home_rounded, 'Accueil'),
  _NavItem(Icons.live_tv_outlined, Icons.live_tv_rounded, 'Direct'),
  _NavItem(Icons.movie_outlined, Icons.movie_rounded, 'Films'),
  _NavItem(Icons.video_library_outlined, Icons.video_library_rounded, 'Séries'),
  _NavItem(Icons.search_rounded, Icons.search_rounded, 'Recherche'),
  _NavItem(Icons.settings_outlined, Icons.settings_rounded, 'Réglages'),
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
    if (Updater.supported) {
      Future.delayed(const Duration(seconds: 4), () {
        if (mounted) Updater.checkOnLaunch(context);
      });
    }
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
        return const HomeScreen();
    }
  }

  void _push(Widget page, String title) {
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => Scaffold(
        appBar: AppBar(title: Text(title), backgroundColor: C.bg),
        body: page,
      ),
    ));
  }

  Widget _body(AppState s) {
    if (s.loading && !s.hasCatalog) return const _Loading();
    if (!s.hasCatalog && s.loadError != null) return _LoadError(error: s.loadError!);
    return KeyedSubtree(key: ValueKey(tab), child: _page());
  }

  @override
  Widget build(BuildContext context) {
    final wide = isWide(context);
    // Le téléphone n'a que 4 onglets : Recherche et Réglages passent en haut
    if (!wide && tab > 3) tab = 0;
    return PopScope(
      canPop: tab == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) setState(() => tab = 0);
      },
      child: ListenableBuilder(
        listenable: AppState.I,
        builder: (context, _) {
          final s = AppState.I;
          final body = _body(s);
          if (wide) {
            return Scaffold(
              body: Row(
                children: [
                  _SideNav(selected: tab, onSelect: (i) => setState(() => tab = i)),
                  Expanded(child: body),
                ],
              ),
            );
          }
          final isHome = tab == 0;
          return Scaffold(
            extendBodyBehindAppBar: isHome,
            appBar: AppBar(
              backgroundColor: isHome ? Colors.transparent : C.bg,
              surfaceTintColor: Colors.transparent,
              elevation: 0,
              scrolledUnderElevation: 0,
              flexibleSpace: isHome
                  ? const DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [Color(0xCC000000), Color(0x00000000)],
                        ),
                      ),
                    )
                  : null,
              titleSpacing: 16,
              title: isHome
                  ? const BrandLogo(size: 28)
                  : Text(_items[tab].label, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900)),
              actions: [
                if (s.refreshing)
                  const Padding(
                    padding: EdgeInsets.only(right: 4),
                    child: SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)),
                  ),
                IconButton(
                  tooltip: 'Recherche',
                  icon: const Icon(Icons.search_rounded, size: 26),
                  onPressed: () => _push(const SearchScreen(), 'Recherche'),
                ),
                IconButton(
                  tooltip: 'Changer de profil',
                  onPressed: s.askProfile,
                  icon: ProfileAvatar(profile: s.profile, size: 28),
                ),
                IconButton(
                  tooltip: 'Réglages',
                  icon: const Icon(Icons.settings_outlined),
                  onPressed: () => _push(const SettingsScreen(showHeader: false), 'Réglages'),
                ),
                const SizedBox(width: 4),
              ],
            ),
            body: body,
            bottomNavigationBar: NavigationBar(
              backgroundColor: const Color(0xF20E0E16),
              indicatorColor: C.accent.withValues(alpha: 0.28),
              selectedIndex: tab,
              height: 64,
              labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
              onDestinationSelected: (i) => setState(() => tab = i),
              destinations: [
                for (final it in _items.take(4))
                  NavigationDestination(icon: Icon(it.icon), selectedIcon: Icon(it.iconOn), label: it.label),
              ],
            ),
          );
        },
      ),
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
              const Padding(
                padding: EdgeInsets.fromLTRB(18, 22, 12, 14),
                child: BrandLogo(size: 26),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(10, 0, 10, 12),
                child: Focusable(
                  onTap: AppState.I.askProfile,
                  radius: 10,
                  focusScale: 1.03,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                    child: Row(
                      children: [
                        ProfileAvatar(profile: AppState.I.profile, size: 30),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(AppState.I.profile.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontWeight: FontWeight.w600)),
                        ),
                        const Icon(Icons.swap_horiz_rounded, size: 18, color: C.muted),
                      ],
                    ),
                  ),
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
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 250),
                      curve: Curves.easeOut,
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                      decoration: BoxDecoration(
                        gradient: i == selected
                            ? LinearGradient(colors: [C.accent.withValues(alpha: 0.35), C.accent.withValues(alpha: 0.08)])
                            : null,
                      ),
                      child: Row(
                        children: [
                          Icon(i == selected ? _items[i].iconOn : _items[i].icon,
                              color: i == selected ? Colors.white : C.muted),
                          const SizedBox(width: 14),
                          Flexible(
                            child: Text(
                              _items[i].label,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontWeight: FontWeight.w600,
                                color: i == selected ? Colors.white : C.muted,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              const Spacer(),
              if (AppState.I.refreshing)
                const Padding(
                  padding: EdgeInsets.all(18),
                  child: Row(
                    children: [
                      SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2)),
                      SizedBox(width: 10),
                      Text('Mise à jour…', style: TextStyle(color: C.muted, fontSize: 12)),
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

class _Loading extends StatelessWidget {
  const _Loading();

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          BrandLogo(size: 56, withText: false),
          SizedBox(height: 22),
          SizedBox(width: 36, height: 36, child: CircularProgressIndicator(strokeWidth: 3)),
          SizedBox(height: 18),
          Text('Chargement des chaînes, films et séries…', style: TextStyle(color: C.muted)),
          SizedBox(height: 4),
          Text('Seulement la première fois : ensuite, ouverture instantanée.',
              textAlign: TextAlign.center, style: TextStyle(color: C.muted, fontSize: 12)),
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
              runSpacing: 10,
              alignment: WrapAlignment.center,
              children: [
                PillButton(label: 'Réessayer', primary: true, autofocus: true, onTap: () => AppState.I.loadCatalog()),
                PillButton(label: 'Changer de compte', onTap: AppState.I.logout),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
