import 'package:flutter/material.dart';

import '../core/theme.dart';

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
  return showModalBottomSheet(
    context: context,
    backgroundColor: C.surface,
    showDragHandle: true,
    constraints: const BoxConstraints(maxWidth: 560),
    builder: (ctx) => SafeArea(
      child: ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.only(bottom: 12),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                if (subtitle.isNotEmpty)
                  Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: C.muted)),
              ],
            ),
          ),
          for (var i = 0; i < entries.length; i++)
            ListTile(
              autofocus: i == 0,
              leading: Icon(entries[i].icon, color: entries[i].danger ? C.danger : Colors.white),
              title: Text(entries[i].label, style: TextStyle(color: entries[i].danger ? C.danger : null)),
              onTap: () {
                Navigator.pop(ctx);
                entries[i].onTap();
              },
            ),
        ],
      ),
    ),
  );
}
