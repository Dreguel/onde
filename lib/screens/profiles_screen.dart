import 'package:flutter/material.dart';

import '../core/app_state.dart';
import '../core/models.dart';
import '../core/theme.dart';
import '../widgets/common.dart';
import '../widgets/pin_pad.dart';
import '../widgets/tv_text_field.dart';

const avatarGradients = <List<Color>>[
  [Color(0xFF8B5CF6), Color(0xFF2DD4BF)],
  [Color(0xFFEC4899), Color(0xFFF59E0B)],
  [Color(0xFF3B82F6), Color(0xFF06B6D4)],
  [Color(0xFF22C55E), Color(0xFF14B8A6)],
  [Color(0xFFF97316), Color(0xFFEF4444)],
  [Color(0xFF6366F1), Color(0xFFA855F7)],
  [Color(0xFFEAB308), Color(0xFF84CC16)],
  [Color(0xFF64748B), Color(0xFF0EA5E9)],
];

class ProfileAvatar extends StatelessWidget {
  final Profile profile;
  final double size;
  const ProfileAvatar({super.key, required this.profile, this.size = 40});

  @override
  Widget build(BuildContext context) {
    final g = avatarGradients[profile.color % avatarGradients.length];
    final initial = profile.name.trim().isEmpty ? '?' : profile.name.trim().characters.first.toUpperCase();
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(size * 0.24),
        gradient: LinearGradient(colors: g, begin: Alignment.topLeft, end: Alignment.bottomRight),
      ),
      alignment: Alignment.center,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Text(initial,
              style: TextStyle(fontSize: size * 0.46, fontWeight: FontWeight.w800, color: Colors.white, height: 1)),
          if (profile.kids)
            Positioned(
              right: size * 0.06,
              bottom: size * 0.06,
              child: Container(
                padding: EdgeInsets.symmetric(horizontal: size * 0.06, vertical: size * 0.02),
                decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(size * 0.08)),
                child: Text('ENFANT',
                    style: TextStyle(fontSize: size * 0.1, fontWeight: FontWeight.w800, letterSpacing: 0.5)),
              ),
            ),
        ],
      ),
    );
  }
}

/// « Qui regarde ? »
class ProfilesScreen extends StatefulWidget {
  final bool startInEdit;
  const ProfilesScreen({super.key, this.startInEdit = false});

  @override
  State<ProfilesScreen> createState() => _ProfilesScreenState();
}

class _ProfilesScreenState extends State<ProfilesScreen> {
  late bool editing = widget.startInEdit;

  Future<void> _edit(Profile? p) async {
    final result = await showDialog<_ProfileEdit>(
      context: context,
      builder: (_) => _ProfileDialog(profile: p),
    );
    if (result == null) return;
    final s = AppState.I;
    if (result.delete && p != null) {
      await s.deleteProfile(p);
    } else if (p == null) {
      await s.addProfile(result.name, result.color, result.kids);
    } else {
      await s.updateProfile(p, name: result.name, color: result.color, kids: result.kids);
    }
    if (mounted) setState(() {});
  }

  Future<void> _choose(Profile p) async {
    if (editing) {
      if (AppState.I.profile.kids && !await checkPin(context, reason: 'Pour modifier les profils')) return;
      return _edit(p);
    }
    // Quitter un profil enfant pour un profil adulte : code parental
    final cur = AppState.I.profile;
    if (cur.kids && !p.kids && cur.id != p.id && !await checkPin(context, reason: 'Pour quitter le profil enfant')) return;
    await AppState.I.selectProfile(p);
    if (mounted && Navigator.of(context).canPop()) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final s = AppState.I;
    final wide = isWide(context);
    final size = wide ? 120.0 : 96.0;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const BrandLogo(size: 34),
                const SizedBox(height: 28),
                Text(editing ? 'Gérer les profils' : 'Qui regarde ?',
                    style: TextStyle(fontSize: wide ? 34 : 26, fontWeight: FontWeight.w800, letterSpacing: -0.5)),
                const SizedBox(height: 28),
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: wide ? 28 : 18,
                  runSpacing: 22,
                  children: [
                    for (var i = 0; i < s.profiles.length; i++)
                      _ProfileTile(
                        size: size,
                        autofocus: s.profiles[i].id == s.profile.id,
                        onTap: () => _choose(s.profiles[i]),
                        label: s.profiles[i].name,
                        child: Stack(
                          children: [
                            ProfileAvatar(profile: s.profiles[i], size: size),
                            if (editing)
                              Positioned.fill(
                                child: Container(
                                  decoration: BoxDecoration(
                                    color: Colors.black54,
                                    borderRadius: BorderRadius.circular(size * 0.24),
                                  ),
                                  child: const Icon(Icons.edit_rounded, size: 34),
                                ),
                              ),
                          ],
                        ),
                      ),
                    if (s.profiles.length < 8)
                      _ProfileTile(
                        size: size,
                        onTap: () => _edit(null),
                        label: 'Ajouter',
                        child: Container(
                          width: size,
                          height: size,
                          decoration: BoxDecoration(
                            color: C.surface2,
                            borderRadius: BorderRadius.circular(size * 0.24),
                            border: Border.all(color: Colors.white24),
                          ),
                          child: Icon(Icons.add_rounded, size: size * 0.42, color: C.muted),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 34),
                PillButton(
                  label: editing ? 'Terminé' : 'Gérer les profils',
                  icon: editing ? Icons.check_rounded : Icons.edit_outlined,
                  onTap: () => setState(() => editing = !editing),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ProfileTile extends StatelessWidget {
  final double size;
  final Widget child;
  final String label;
  final VoidCallback onTap;
  final bool autofocus;

  const _ProfileTile({
    required this.size,
    required this.child,
    required this.label,
    required this.onTap,
    this.autofocus = false,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: SizedBox(
        width: size + 16,
        child: Column(
          children: [
            Focusable(
              onTap: onTap,
              autofocus: autofocus,
              radius: size * 0.24,
              focusScale: 1.1,
              child: child,
            ),
            const SizedBox(height: 10),
            Text(label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white70, fontSize: 15, fontWeight: FontWeight.w500)),
          ],
        ),
      ),
    );
  }
}

class _ProfileEdit {
  final String name;
  final int color;
  final bool kids;
  final bool delete;
  _ProfileEdit(this.name, this.color, this.kids, {this.delete = false});
}

class _ProfileDialog extends StatefulWidget {
  final Profile? profile;
  const _ProfileDialog({this.profile});

  @override
  State<_ProfileDialog> createState() => _ProfileDialogState();
}

class _ProfileDialogState extends State<_ProfileDialog> {
  late final _name = TextEditingController(text: widget.profile?.name ?? '');
  late int color = widget.profile?.color ?? (AppState.I.profiles.length % avatarGradients.length);
  late bool kids = widget.profile?.kids ?? false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _save() {
    final n = _name.text.trim();
    if (n.isEmpty) return;
    Navigator.pop(context, _ProfileEdit(n, color, kids));
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.profile;
    final preview = Profile(id: 'x', name: _name.text.isEmpty ? '?' : _name.text, color: color, kids: kids);
    return AlertDialog(
      title: Text(p == null ? 'Nouveau profil' : 'Modifier le profil'),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(child: ProfileAvatar(profile: preview, size: 72)),
              const SizedBox(height: 16),
              TvTextField(
                child: TextField(
                  controller: _name,
                  autofocus: p == null,
                  maxLength: 20,
                  textCapitalization: TextCapitalization.words,
                  textInputAction: TextInputAction.done,
                  onChanged: (_) => setState(() {}),
                  onSubmitted: (_) => _save(),
                  decoration: const InputDecoration(labelText: 'Prénom', counterText: ''),
                ),
              ),
              const SizedBox(height: 14),
              const Text('Couleur', style: TextStyle(color: C.muted)),
              const SizedBox(height: 8),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  for (var i = 0; i < avatarGradients.length; i++)
                    Focusable(
                      onTap: () => setState(() => color = i),
                      radius: 20,
                      focusScale: 1.12,
                      child: Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          gradient: LinearGradient(colors: avatarGradients[i]),
                          border: Border.all(color: i == color ? Colors.white : Colors.transparent, width: 3),
                          borderRadius: BorderRadius.circular(20),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Profil enfant'),
                subtitle: const Text('Les catégories adultes sont toujours masquées',
                    style: TextStyle(fontSize: 12, color: C.muted)),
                value: kids,
                onChanged: (v) => setState(() => kids = v),
              ),
            ],
          ),
        ),
      ),
      actions: [
        if (p != null && AppState.I.profiles.length > 1)
          TextButton(
            onPressed: () => Navigator.pop(context, _ProfileEdit('', 0, false, delete: true)),
            child: const Text('Supprimer', style: TextStyle(color: C.danger)),
          ),
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Annuler')),
        FilledButton(onPressed: _save, child: const Text('Enregistrer')),
      ],
    );
  }
}
