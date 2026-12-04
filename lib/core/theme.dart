import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class C {
  static const bg = Color(0xFF08080E);
  static const surface = Color(0xFF15151C);
  static const surface2 = Color(0xFF1F1F29);
  static const accent = Color(0xFF8B5CF6); // violet
  static const accent2 = Color(0xFF2DD4BF); // turquoise
  static const pink = Color(0xFFEC4899);
  static const text = Color(0xFFF5F5F7);
  static const muted = Color(0xFF9A9AA8);
  static const danger = Color(0xFFEF4444);
}

ThemeData buildTheme() {
  final base = ThemeData(brightness: Brightness.dark, useMaterial3: true, fontFamily: 'Inter');
  return base.copyWith(
    pageTransitionsTheme: const PageTransitionsTheme(builders: {
      TargetPlatform.android: ZoomPageTransitionsBuilder(),
      TargetPlatform.linux: ZoomPageTransitionsBuilder(),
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
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: C.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      dragHandleColor: Colors.white24,
    ),
    scaffoldBackgroundColor: C.bg,
    colorScheme: const ColorScheme.dark(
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
        borderSide: const BorderSide(color: C.accent, width: 2),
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
