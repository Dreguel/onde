import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class C {
  // Fond choisi dans les réglages (« Nuit » par défaut)
  static Color bg = const Color(0xFF08080E);
  static Color surface = const Color(0xFF15151C);
  static Color surface2 = const Color(0xFF1F1F29);
  // Couleurs du thème choisi dans les réglages (violet par défaut)
  static Color accent = const Color(0xFF8B5CF6);
  static Color accent2 = const Color(0xFF2DD4BF);
  static Color pink = const Color(0xFFEC4899);

  static int _bgStyle = 0;

  // Nuances dérivées du fond choisi (panneaux, lignes de chaînes…)
  static Color get panel => Color.lerp(bg, surface, 0.55)!;
  static Color get navBg => Color.lerp(bg, surface, 0.25)!;
  static Color get rowA => Color.lerp(surface, surface2, 0.4)!;
  static Color get rowB => Color.lerp(bg, surface, 0.6)!;
  static Color get tileA => Color.lerp(surface2, Colors.white, 0.07)!;
  static Color get tileB => Color.lerp(surface, surface2, 0.6)!;

  static void applyTheme(int i) {
    final t = appThemes[i.clamp(0, appThemes.length - 1)];
    accent = t.a;
    accent2 = t.b;
    pink = t.c;
    _applyBackground();
  }

  static void applyBackground(int i) {
    _bgStyle = i;
    _applyBackground();
  }

  static void _applyBackground() {
    final b = appBackgrounds[_bgStyle.clamp(0, appBackgrounds.length - 1)];
    if (b.tinted) {
      // Fond légèrement teinté de la couleur du thème
      bg = Color.alphaBlend(accent.withValues(alpha: 0.07), b.bg);
      surface = Color.alphaBlend(accent.withValues(alpha: 0.09), b.surface);
      surface2 = Color.alphaBlend(accent.withValues(alpha: 0.11), b.surface2);
    } else {
      bg = b.bg;
      surface = b.surface;
      surface2 = b.surface2;
    }
  }
  static const text = Color(0xFFF5F5F7);
  static const muted = Color(0xFF9A9AA8);
  static const danger = Color(0xFFEF4444);
}

class AppTheme {
  final String name;
  final Color a, b, c;
  const AppTheme(this.name, this.a, this.b, this.c);
}

class AppBackground {
  final String name;
  final Color bg, surface, surface2;
  final bool tinted;
  const AppBackground(this.name, this.bg, this.surface, this.surface2, {this.tinted = false});
}

const appBackgrounds = [
  AppBackground('Nuit', Color(0xFF08080E), Color(0xFF15151C), Color(0xFF1F1F29)),
  AppBackground('Noir total', Color(0xFF000000), Color(0xFF0F0F13), Color(0xFF1A1A20)),
  AppBackground('Bleu nuit', Color(0xFF060B18), Color(0xFF111A2C), Color(0xFF1A2439)),
  AppBackground('Ardoise', Color(0xFF0D0F13), Color(0xFF1A1D23), Color(0xFF252931)),
  AppBackground('Teinté', Color(0xFF08080E), Color(0xFF15151C), Color(0xFF1F1F29), tinted: true),
  AppBackground('Graphite', Color(0xFF121212), Color(0xFF1E1E1E), Color(0xFF2A2A2A)),
  AppBackground('Minuit violet', Color(0xFF0B0718), Color(0xFF17112B), Color(0xFF21183A)),
  AppBackground('Prune', Color(0xFF110813), Color(0xFF1F1222), Color(0xFF2B1A2F)),
  AppBackground('Bordeaux', Color(0xFF10060A), Color(0xFF1F1015), Color(0xFF2B171E)),
  AppBackground('Forêt', Color(0xFF060E0A), Color(0xFF111D17), Color(0xFF1A2921)),
  AppBackground('Océan', Color(0xFF041015), Color(0xFF0E1E25), Color(0xFF162A33)),
  AppBackground('Café', Color(0xFF0F0B08), Color(0xFF1E1713), Color(0xFF2A211B)),
];

const appThemes = [
  AppTheme('Violet', Color(0xFF8B5CF6), Color(0xFF2DD4BF), Color(0xFFEC4899)),
  AppTheme('Rouge ciné', Color(0xFFE50914), Color(0xFFF97316), Color(0xFFF43F5E)),
  AppTheme('Bleu', Color(0xFF3B82F6), Color(0xFF22D3EE), Color(0xFF818CF8)),
  AppTheme('Vert', Color(0xFF10B981), Color(0xFFA3E635), Color(0xFF14B8A6)),
  AppTheme('Orange', Color(0xFFF97316), Color(0xFFFACC15), Color(0xFFEF4444)),
  AppTheme('Rose', Color(0xFFEC4899), Color(0xFFF9A8D4), Color(0xFFA855F7)),
  AppTheme('Or', Color(0xFFEAB308), Color(0xFFFDE68A), Color(0xFFF59E0B)),
  AppTheme('Glacier', Color(0xFF94A3B8), Color(0xFFE2E8F0), Color(0xFF64748B)),
  AppTheme('Cyan', Color(0xFF06B6D4), Color(0xFF67E8F9), Color(0xFF3B82F6)),
  AppTheme('Indigo', Color(0xFF6366F1), Color(0xFFA5B4FC), Color(0xFFEC4899)),
  AppTheme('Corail', Color(0xFFFB7185), Color(0xFFFDBA74), Color(0xFFF43F5E)),
  AppTheme('Menthe', Color(0xFF34D399), Color(0xFF99F6E4), Color(0xFF22D3EE)),
  AppTheme('Lavande', Color(0xFFA78BFA), Color(0xFFF0ABFC), Color(0xFF818CF8)),
  AppTheme('Océan', Color(0xFF0EA5E9), Color(0xFF2DD4BF), Color(0xFF6366F1)),
  AppTheme('Crépuscule', Color(0xFFF43F5E), Color(0xFFFB923C), Color(0xFFA855F7)),
  AppTheme('Citron', Color(0xFF84CC16), Color(0xFFFDE047), Color(0xFF22C55E)),
];

/// Reconstruit tout l'écran (après un changement de couleur), sans perdre l'état.
void rebuildEverything() {
  void visit(Element e) {
    e.markNeedsBuild();
    e.visitChildren(visit);
  }

  WidgetsBinding.instance.rootElement?.visitChildren(visit);
}

/// Transition d'écran : zoom habituel, mais en mode léger l'écran apparaît / disparaît d'un coup
/// (le zoom oblige les petites box à recopier tout l'écran à chaque image → à-coup à l'ouverture).
class FastPageTransitions extends PageTransitionsBuilder {
  const FastPageTransitions();

  static bool Function() isLite = () => false;
  static const _zoom = ZoomPageTransitionsBuilder();
  static const _in = Threshold(0.0);
  static const _out = Threshold(0.999);

  @override
  Widget buildTransitions<T>(PageRoute<T> route, BuildContext context, Animation<double> animation,
      Animation<double> secondaryAnimation, Widget child) {
    if (!isLite()) return _zoom.buildTransitions(route, context, animation, secondaryAnimation, child);
    return FadeTransition(
      opacity: CurvedAnimation(parent: animation, curve: _in, reverseCurve: _out),
      child: child,
    );
  }
}

ThemeData buildTheme() {
  final base = ThemeData(brightness: Brightness.dark, useMaterial3: true, fontFamily: 'Inter');
  return base.copyWith(
    pageTransitionsTheme: const PageTransitionsTheme(builders: {
      TargetPlatform.android: FastPageTransitions(),
      TargetPlatform.linux: FastPageTransitions(),
    }),
    listTileTheme: const ListTileThemeData(
      iconColor: Colors.white,
      selectedColor: Colors.white,
      contentPadding: EdgeInsets.symmetric(horizontal: 20),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? Colors.white : C.muted),
      trackColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? C.accent : C.surface2),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: Colors.white,
        foregroundColor: Colors.black,
        textStyle: const TextStyle(fontFamily: 'Inter', fontWeight: FontWeight.w700),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: Colors.white,
        textStyle: const TextStyle(fontFamily: 'Inter', fontWeight: FontWeight.w600),
      ),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: C.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      dragHandleColor: Colors.white24,
    ),
    scaffoldBackgroundColor: C.bg,
    colorScheme: ColorScheme.dark(
      primary: C.accent,
      secondary: C.accent2,
      surface: C.surface,
      error: C.danger,
    ),
    focusColor: Colors.white24,
    splashFactory: InkRipple.splashFactory,
    textTheme: base.textTheme.apply(bodyColor: C.text, displayColor: C.text, fontFamily: 'Inter'),
    appBarTheme: const AppBarTheme(backgroundColor: Colors.transparent, elevation: 0),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: C.surface2,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: C.accent, width: 2),
      ),
      labelStyle: const TextStyle(color: C.muted),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: C.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      titleTextStyle: const TextStyle(fontFamily: 'Inter', fontSize: 20, fontWeight: FontWeight.w800, color: C.text),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: const Color(0xF2202030),
      elevation: 0,
      insetPadding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: const BorderSide(color: Color(0x1FFFFFFF))),
      contentTextStyle: const TextStyle(fontFamily: 'Inter', color: C.text, fontWeight: FontWeight.w600),
    ),
  );
}

/// Raccourcis télécommande : OK / Entrée / bouton A = activer.
final Map<ShortcutActivator, Intent> tvShortcuts = {
  ...WidgetsApp.defaultShortcuts,
  // includeRepeats: false => garder OK appuyé n'ouvre pas 10 fois la même page
  const SingleActivator(LogicalKeyboardKey.select, includeRepeats: false): const ActivateIntent(),
  const SingleActivator(LogicalKeyboardKey.enter, includeRepeats: false): const ActivateIntent(),
  const SingleActivator(LogicalKeyboardKey.numpadEnter, includeRepeats: false): const ActivateIntent(),
  const SingleActivator(LogicalKeyboardKey.gameButtonA, includeRepeats: false): const ActivateIntent(),
  const SingleActivator(LogicalKeyboardKey.space, includeRepeats: false): const ActivateIntent(),
};

bool isWide(BuildContext context) => MediaQuery.sizeOf(context).width >= 900;

String fmtDuration(Duration d) {
  final h = d.inHours;
  final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
  final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
  return h > 0 ? '$h:$m:$s' : '$m:$s';
}

String fmtHour(DateTime t) => '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
