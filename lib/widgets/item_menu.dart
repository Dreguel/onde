import 'package:flutter/material.dart';

import 'panels.dart';

class MenuEntry {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool danger;
  const MenuEntry(this.icon, this.label, this.onTap, {this.danger = false});
}

/// Menu d'options (appui long au doigt, OK maintenu ou ☰ à la télécommande).
Future<void> showItemMenu(
  BuildContext context, {
  required String title,
  String subtitle = '',
  required List<MenuEntry> entries,
}) {
  return showPanel(
    context,
    title: title,
    subtitle: subtitle,
    sections: [
      PanelSection('', [
        for (final e in entries) PanelOption(label: e.label, icon: e.icon, danger: e.danger, onTap: e.onTap),
      ]),
    ],
  );
}
