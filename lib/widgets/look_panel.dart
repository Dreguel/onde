import 'package:flutter/material.dart';

import '../core/app_state.dart';
import '../core/launcher.dart';
import '../core/look.dart';
import '../core/theme.dart';
import '../screens/look_center.dart';
import 'common.dart';

/// Apparence rapide (bouton palette du menu / de la barre du haut) : changer de thème en un
/// clic, ou ouvrir le centre de personnalisation complet.
Future<void> showLookPanel(BuildContext context) {
  final wide = isWide(context);
  final body = _QuickBody(wide: wide, parent: context);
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
    builder: (_) => SizedBox(height: MediaQuery.sizeOf(context).height * 0.8, child: body),
  );
}

class _QuickBody extends StatelessWidget {
  final bool wide;
  final BuildContext parent;
  const _QuickBody({required this.wide, required this.parent});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: AppState.I,
      builder: (context, _) {
        final s = AppState.I;
        final themes = [...builtInThemes, ...s.userThemes];
        return ListView(
          padding: EdgeInsets.fromLTRB(wide ? 26 : 14, wide ? 22 : 0, wide ? 26 : 14, 28),
          children: [
            Text('Apparence · ${s.profile.name}', style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900)),
            Padding(
              padding: const EdgeInsets.fromLTRB(0, 4, 0, 14),
              child: Text('Thème actuel : ${s.lookName}. Seulement pour ce profil.', style: TextStyle(color: C.muted)),
            ),
            Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                for (var i = 0; i < themes.length; i++)
                  SizedBox(
                    width: 150,
                    child: Focusable(
                      autofocus: i == 0,
                      radius: 12,
                      focusScale: 1.05,
                      onTap: () async {
                        await s.applyLook(themes[i].look, themes[i].name);
                        if (parent.mounted) showToast(parent, '${themes[i].name} appliqué');
                      },
                      child: Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.05),
                          border: Border.all(
                              color: themes[i].look.sameAs(s.look) ? C.accent : Colors.transparent, width: 2),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            LookPreview(look: themes[i].look, width: 130),
                            const SizedBox(height: 6),
                            Text(themes[i].name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800)),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 18),
            Align(
              alignment: Alignment.centerLeft,
              child: PillButton(
                label: 'Tout personnaliser…',
                icon: Icons.tune_rounded,
                primary: true,
                onTap: () {
                  Navigator.of(context).pop();
                  openLookCenter(parent);
                },
              ),
            ),
          ],
        );
      },
    );
  }
}
