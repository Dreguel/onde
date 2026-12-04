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
  bool _scrolled = false; // la barre du haut devient opaque quand on fait défiler l'accueil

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
            // TV : menu compact (icônes) posé par-dessus le contenu, qui s'ouvre au focus
            return Scaffold(
              body: Stack(
                children: [
                  Padding(padding: const EdgeInsets.only(left: _SideNav.collapsed), child: body),
                  Positioned(
                    left: 0,
                    top: 0,
                    bottom: 0,
                    child: _SideNav(selected: tab, onSelect: (i) => setState(() => tab = i)),
                  ),
                ],
              ),
            );
          }
          final isHome = tab == 0;
          final clear = isHome && !_scrolled;
          return Scaffold(
            extendBodyBehindAppBar: isHome,
            appBar: AppBar(
              backgroundColor: clear ? Colors.transparent : const Color(0xF508080E),
              surfaceTintColor: Colors.transparent,
              elevation: 0,
              scrolledUnderElevation: 0,
              flexibleSpace: clear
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
            body: NotificationListener<ScrollUpdateNotification>(
              onNotification: (n) {
                if (n.depth == 0 && n.metrics.axis == Axis.vertical) {
                  final v = n.metrics.pixels > 80;
                  if (v != _scrolled) setState(() => _scrolled = v);
                }
                return false;
              },
              child: body,
            ),
            bottomNavigationBar: NavigationBar(
              backgroundColor: const Color(0xF20E0E16),
              indicatorColor: C.accent.withValues(alpha: 0.28),
              selectedIndex: tab,
              height: 64,
              labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
              onDestinationSelected: (i) => setState(() {
                tab = i;
                _scrolled = false;
              }),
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

/// Menu latéral pour la TV : colonne d'icônes qui s'élargit quand on y navigue.
class _SideNav extends StatefulWidget {
  static const double collapsed = 76;
  static const double expanded = 230;

  final int selected;
  final ValueChanged<int> onSelect;
  const _SideNav({required this.selected, required this.onSelect});

  @override
  State<_SideNav> createState() => _SideNavState();
}

class _SideNavState extends State<_SideNav> {
  bool open = false;

  Widget _row({required Widget leading, required Widget label, bool selected = false}) {
    return SizedBox(
      height: 46,
      child: Row(
        children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 220),
            width: 3,
            height: selected ? 22 : 0,
            decoration: BoxDecoration(color: C.accent, borderRadius: BorderRadius.circular(2)),
          ),
          SizedBox(width: _SideNav.collapsed - 3, child: Center(child: leading)),
          Expanded(
            child: AnimatedOpacity(
              opacity: open ? 1 : 0,
              duration: const Duration(milliseconds: 180),
              child: label,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = AppState.I;
    return Focus(
      canRequestFocus: false,
      skipTraversal: true,
      onFocusChange: (f) => setState(() => open = f),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOutCubic,
        width: open ? _SideNav.expanded : _SideNav.collapsed,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: open
                ? const [Color(0xF708080E), Color(0xE608080E)]
                : const [Color(0xFF0B0B13), Color(0xFF0B0B13)],
          ),
          boxShadow: open ? const [BoxShadow(color: Color(0xCC000000), blurRadius: 60, spreadRadius: 20)] : const [],
        ),
        child: ClipRect(
          child: OverflowBox(
            alignment: Alignment.centerLeft,
            minWidth: _SideNav.expanded,
            maxWidth: _SideNav.expanded,
            child: SafeArea(
              right: false,
              child: FocusTraversalGroup(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: 22),
                    _row(
                      leading: const BrandLogo(size: 30, withText: false),
                      label: ShaderMask(
                        shaderCallback: (r) =>
                            const LinearGradient(colors: [C.accent2, C.accent, C.pink]).createShader(r),
                        child: const Text('UTOPIA',
                            style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900, letterSpacing: 2.5, color: Colors.white)),
                      ),
                    ),
                    const SizedBox(height: 18),
                    Focusable(
                      key: const ValueKey('nav-profile'),
                      onTap: s.askProfile,
                      radius: 12,
                      focusScale: 1.0,
                      showBorder: false,
                      child: _row(
                        leading: ProfileAvatar(profile: s.profile, size: 30),
                        label: Text(s.profile.name,
                            maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700)),
                      ),
                    ),
                    const SizedBox(height: 18),
                    for (var i = 0; i < _items.length; i++)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 2),
                        child: _NavButton(
                          key: ValueKey('nav-$i'),
                          onTap: () => widget.onSelect(i),
                          child: _row(
                            selected: i == widget.selected,
                            leading: Icon(i == widget.selected ? _items[i].iconOn : _items[i].icon,
                                size: 25, color: i == widget.selected ? Colors.white : C.muted),
                            label: Text(
                              _items[i].label,
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: i == widget.selected ? FontWeight.w800 : FontWeight.w500,
                                color: i == widget.selected ? Colors.white : const Color(0xFFC9C9D6),
                              ),
                            ),
                          ),
                        ),
                      ),
                    const Spacer(),
                    if (s.refreshing)
                      _row(
                        leading: const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)),
                        label: const Text('Mise à jour…', style: TextStyle(color: C.muted, fontSize: 12)),
                      ),
                    const SizedBox(height: 16),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Élément du menu : surlignage doux au focus (pas de zoom dans une liste verticale).
class _NavButton extends StatefulWidget {
  final Widget child;
  final VoidCallback onTap;
  final bool autofocus;
  const _NavButton({super.key, required this.child, required this.onTap, this.autofocus = false});

  @override
  State<_NavButton> createState() => _NavButtonState();
}

class _NavButtonState extends State<_NavButton> {
  bool focused = false;

  @override
  Widget build(BuildContext context) {
    return FocusableActionDetector(
      autofocus: widget.autofocus,
      onFocusChange: (f) => setState(() => focused = f),
      actions: {
        ActivateIntent: CallbackAction<ActivateIntent>(onInvoke: (_) {
          widget.onTap();
          return null;
        }),
      },
      child: GestureDetector(
        onTap: widget.onTap,
        behavior: HitTestBehavior.opaque,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          margin: const EdgeInsets.only(right: 14),
          decoration: BoxDecoration(
            color: focused ? Colors.white.withValues(alpha: 0.14) : Colors.transparent,
            borderRadius: const BorderRadius.horizontal(right: Radius.circular(12)),
          ),
          child: widget.child,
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
