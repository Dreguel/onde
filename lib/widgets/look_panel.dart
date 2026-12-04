import 'package:flutter/material.dart';

import '../core/app_state.dart';
import '../core/theme.dart';
import 'common.dart';

/// Apparence rapide (couleur, fond, taille, contour) : s'ouvre depuis le menu ou la barre du haut,
/// sans passer par les réglages. Les choix s'appliquent tout de suite et seulement au profil actuel.
Future<void> showLookPanel(BuildContext context) {
  final wide = isWide(context);
  final body = _LookBody(wide: wide);
  if (wide) {
    return showDialog(
      context: context,
      builder: (_) => Dialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 60, vertical: 30),
        child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 980), child: body),
      ),
    );
  }
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => SizedBox(height: MediaQuery.sizeOf(context).height * 0.85, child: body),
  );
}

class _LookBody extends StatelessWidget {
  final bool wide;
  const _LookBody({required this.wide});

  @override
  Widget build(BuildContext context) {
    final s = AppState.I;
    Widget title(String t) => Padding(
          padding: const EdgeInsets.fromLTRB(10, 18, 10, 8),
          child: Text(t.toUpperCase(),
              style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, letterSpacing: 1.5, color: C.muted)),
        );
    Widget chips(List<String> labels, int cur, ValueChanged<int> pick, {List<int>? values}) => Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              for (var i = 0; i < labels.length; i++)
                Focusable(
                  radius: 22,
                  focusScale: 1.05,
                  onTap: () => pick(values?[i] ?? i),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                    decoration: BoxDecoration(
                      color: (values?[i] ?? i) == cur ? Colors.white : Colors.white.withValues(alpha: 0.06),
                      borderRadius: BorderRadius.circular(22),
                    ),
                    child: Text(labels[i],
                        style: TextStyle(
                            fontWeight: FontWeight.w700, color: (values?[i] ?? i) == cur ? Colors.black : Colors.white)),
                  ),
                ),
            ],
          ),
        );
    return ListView(
      padding: EdgeInsets.fromLTRB(wide ? 26 : 12, wide ? 22 : 0, wide ? 26 : 12, 28),
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: Text('Apparence · ${s.profile.name}',
              style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900)),
        ),
        const Padding(
          padding: EdgeInsets.fromLTRB(10, 4, 10, 0),
          child: Text('Seulement pour ce profil. Ça change tout de suite.', style: TextStyle(color: C.muted)),
        ),
        title('Couleur'),
        const ThemePicker(compact: true),
        title('Fond'),
        const BackgroundPicker(compact: true),
        title("Taille de l'interface"),
        chips(const ['Petite', 'Normale', 'Grande'], s.uiSize, s.setUiSize, values: const [1, 0, 2]),
        title('Contour de sélection'),
        chips(const ['Blanc', 'Couleur du thème'], s.focusAccent ? 1 : 0, s.setFocusColor),
      ],
    );
  }
}

class ThemePicker extends StatelessWidget {
  final bool compact;
  const ThemePicker({super.key, this.compact = false});

  @override
  Widget build(BuildContext context) {
    final cur = AppState.I.themeIndex;
    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 4, 10, 4),
      child: Wrap(
        spacing: 10,
        runSpacing: 10,
        children: [
          for (var i = 0; i < appThemes.length; i++)
            Focusable(
              radius: 16,
              focusScale: 1.06,
              onTap: () => AppState.I.setTheme(i),
              child: Container(
                width: compact ? 100 : 104,
                padding: compact ? const EdgeInsets.fromLTRB(6, 9, 6, 8) : const EdgeInsets.fromLTRB(10, 12, 10, 10),
                decoration: BoxDecoration(
                  color: i == cur ? Colors.white.withValues(alpha: 0.1) : Colors.white.withValues(alpha: 0.03),
                  border: Border.all(color: i == cur ? appThemes[i].a : Colors.white10, width: 2),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Column(
                  children: [
                    Container(
                      width: compact ? 32 : 40,
                      height: compact ? 32 : 40,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: LinearGradient(colors: [appThemes[i].b, appThemes[i].a, appThemes[i].c]),
                      ),
                      child: i == cur ? const Icon(Icons.check_rounded, color: Colors.white) : null,
                    ),
                    const SizedBox(height: 8),
                    Text(appThemes[i].name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 12.5, fontWeight: i == cur ? FontWeight.w800 : FontWeight.w500)),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class BackgroundPicker extends StatelessWidget {
  final bool compact;
  const BackgroundPicker({super.key, this.compact = false});

  @override
  Widget build(BuildContext context) {
    final cur = AppState.I.bgStyle;
    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 4, 10, 4),
      child: Wrap(
        spacing: 10,
        runSpacing: 10,
        children: [
          for (var i = 0; i < appBackgrounds.length; i++)
            Focusable(
              radius: 16,
              focusScale: 1.06,
              onTap: () => AppState.I.setBackground(i),
              child: Builder(builder: (context) {
                final b = appBackgrounds[i];
                Color tint(Color c, double a) => b.tinted ? Color.alphaBlend(C.accent.withValues(alpha: a), c) : c;
                return Container(
                  width: compact ? 100 : 104,
                  padding: compact ? const EdgeInsets.fromLTRB(6, 9, 6, 8) : const EdgeInsets.fromLTRB(10, 12, 10, 10),
                  decoration: BoxDecoration(
                    color: i == cur ? Colors.white.withValues(alpha: 0.1) : Colors.white.withValues(alpha: 0.03),
                    border: Border.all(color: i == cur ? C.accent : Colors.white10, width: 2),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Column(
                    children: [
                      // Aperçu : le fond avec deux « cartes »
                      Container(
                        width: compact ? 56 : 64,
                        height: compact ? 34 : 40,
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(
                          color: tint(b.bg, 0.07),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: Colors.white24),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                                child: Container(
                                    decoration: BoxDecoration(
                                        color: tint(b.surface, 0.09), borderRadius: BorderRadius.circular(4)))),
                            const SizedBox(width: 4),
                            Expanded(
                                child: Container(
                                    decoration: BoxDecoration(
                                        color: tint(b.surface2, 0.11), borderRadius: BorderRadius.circular(4)))),
                          ],
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(b.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 12.5, fontWeight: i == cur ? FontWeight.w800 : FontWeight.w500)),
                    ],
                  ),
                );
              }),
            ),
        ],
      ),
    );
  }
}

