import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/app_state.dart';
import '../core/launcher.dart';
import '../core/look.dart';
import '../core/theme.dart';
import '../widgets/common.dart';
import '../widgets/tv_text_field.dart';

// =====================================================================================
// Centre de personnalisation : thèmes, couleurs, arrière-plans, interface, navigation,
// cartes, typographie, animations, accueil, avancé.
//
// Chaque changement s'affiche tout de suite partout (aperçu), sans être enregistré :
// « Appliquer » l'enregistre pour le profil, « Annuler » revient à l'apparence d'avant.
// =====================================================================================

class _Cat {
  final String id, title, subtitle;
  final IconData icon;
  const _Cat(this.id, this.title, this.subtitle, this.icon);
}

const _cats = [
  _Cat('themes', 'Thèmes', 'UTOPIA ORIGINAL, thèmes prêts et thèmes personnels', Icons.auto_awesome_rounded),
  _Cat('colors', 'Couleurs', 'Toutes les couleurs, une par une', Icons.palette_rounded),
  _Cat('backgrounds', 'Arrière-plans', 'Fond uni ou dégradé, panneaux, menus', Icons.gradient_rounded),
  _Cat('interface', 'Interface', 'Arrondis, bordures, ombres, densité, taille', Icons.dashboard_customize_rounded),
  _Cat('navigation', 'Navigation', 'Menu de gauche : style, icônes, largeur', Icons.view_sidebar_rounded),
  _Cat('cards', 'Cartes et affiches', 'Taille, espacement, coins, effets, infos', Icons.view_carousel_rounded),
  _Cat('typography', 'Typographie', 'Taille du texte, police, titres', Icons.text_fields_rounded),
  _Cat('effects', 'Animations et effets', 'Transitions, effets lumineux, performances', Icons.animation_rounded),
  _Cat('home', 'Accueil', 'Bannière, ordre et affichage des rubriques', Icons.home_rounded),
  _Cat('advanced', 'Personnalisation avancée', 'Partager, importer, réinitialiser', Icons.tune_rounded),
];

/// Ouvre le centre de personnalisation (ou directement une catégorie).
Future<void> openLookCenter(BuildContext context, {String? category}) async {
  await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const LookCenterPage()));
}

Future<void> openLookCategory(BuildContext context, String category) {
  return Navigator.of(context).push(MaterialPageRoute(builder: (_) => _CategoryPage(category)));
}

Look get _l => AppState.I.shownLook;

/// Modifie l'aperçu en cours.
void _edit(Look Function(Look l) f) => AppState.I.previewLook(f(_l));

class LookCenterPage extends StatelessWidget {
  const LookCenterPage({super.key});

  @override
  Widget build(BuildContext context) {
    return _DraftGuard(
      child: ListenableBuilder(
        listenable: AppState.I,
        builder: (context, _) {
          final s = AppState.I;
          final wide = isWide(context);
          return Scaffold(
            appBar: AppBar(title: const Text('Apparence'), backgroundColor: C.scaffold),
            body: FocusTraversalGroup(
              child: ListView(
                padding: EdgeInsets.fromLTRB(wide ? 40 : 16, 4, wide ? 40 : 16, 40),
                children: [
                  const _DraftBar(),
                  _Header(
                    title: s.hasLookDraft ? 'Aperçu en cours' : s.lookName,
                    subtitle: 'Apparence de ${s.profile.name} · chaque choix s\'applique tout de suite',
                  ),
                  const _SimpleBody(),
                  const _Group('Réglages détaillés (pour aller plus loin)'),
                  Wrap(
                    spacing: 12,
                    runSpacing: 12,
                    children: [
                      for (var i = 0; i < _cats.length; i++)
                        SizedBox(width: wide ? 300 : double.infinity, child: _Tile(cat: _cats[i])),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Le mode simple : quelques grands choix, appliqués et enregistrés tout de suite.
class _SimpleBody extends StatelessWidget {
  const _SimpleBody();

  @override
  Widget build(BuildContext context) {
    final s = AppState.I;
    final l = s.shownLook;
    final themes = [...builtInThemes, ...s.userThemes];
    // Chaque choix simple enregistre directement (pas d'étape « Appliquer »)
    void set(Look Function(Look) f) => s.applyLook(f(s.shownLook));
    const accents = [
      0xFF8B5CF6, 0xFF38CFFF, 0xFF3B82F6, 0xFF06B6D4, 0xFF10B981, 0xFF84CC16,
      0xFFEAB308, 0xFFF97316, 0xFFEF4444, 0xFFEC4899, 0xFFD4AF37, 0xFFE5E5E5,
    ];
    final shape = l.cardRadius >= 16 ? 0 : (l.cardRadius <= 4 ? 2 : 1);
    final posters = l.posterScale < 0.95 ? 0 : (l.posterScale > 1.07 ? 2 : 1);
    final effects = l.focusZoom <= 1 && !l.glow ? 0 : (l.focusZoom >= 3 ? 2 : 1);
    final menu = switch (l.navStyle) { 2 => 1, 3 => 2, _ => 0 };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _Group('1. Thème'),
        SizedBox(
          height: 214,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            clipBehavior: Clip.none,
            padding: const EdgeInsets.symmetric(vertical: 6),
            itemCount: themes.length,
            separatorBuilder: (_, __) => const SizedBox(width: 12),
            itemBuilder: (_, i) => _ThemeCard(
              theme: themes[i],
              selected: themes[i].look.sameAs(l),
              autofocus: isWide(context) && i == 0,
              compact: true,
              direct: true,
            ),
          ),
        ),
        const _Group('2. Couleur principale'),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (final v in accents)
              Focusable(
                radius: 22,
                focusScale: 1.15,
                onTap: () => set((x) => x.withColor('primary', Color(v))),
                child: _Swatch(color: Color(v), size: 40, selected: l.c('primary').toARGB32() == v),
              ),
            Focusable(
              radius: 22,
              focusScale: 1.15,
              onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const _ColorPage('primary'))),
              child: Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: Colors.white38)),
                child: const Icon(Icons.add_rounded),
              ),
            ),
          ],
        ),
        _ChoiceRow(
          title: '3. Formes',
          options: const ['Arrondies', 'Normales', 'Carrées'],
          value: shape,
          onChanged: (v) => set((x) => x.copyWith(
              cardRadius: const [18.0, 12.0, 2.0][v], radius: const [1.5, 1.0, 0.3][v])),
        ),
        _ChoiceRow(
          title: '4. Affiches',
          options: const ['Petites', 'Normales', 'Grandes'],
          value: posters,
          onChanged: (v) => set((x) => x.copyWith(posterScale: const [0.88, 1.0, 1.15][v], cardGap: const [12.0, 14.0, 18.0][v])),
        ),
        _ChoiceRow(
          title: '5. Menu de gauche (TV)',
          options: const ['Classique', 'Icônes seules', 'Toujours ouvert'],
          value: menu,
          onChanged: (v) => set((x) => x.copyWith(navStyle: const [0, 2, 3][v])),
        ),
        _ChoiceRow(
          title: '6. Effets',
          options: const ['Sobres', 'Normaux', 'Intenses'],
          value: effects,
          onChanged: (v) => set((x) => x.copyWith(
                focusZoom: const [1, 2, 3][v],
                glow: v > 0,
                shadows: const [0.4, 1.0, 1.5][v],
                focusGlow: v == 2,
                glowIntensity: const [0.45, 0.45, 0.65][v],
              )),
        ),
        _ChoiceRow(
          title: "7. Taille de l'interface",
          options: const ['Petite', 'Normale', 'Grande'],
          value: const {1: 0, 0: 1, 2: 2, 3: 0, 4: 2}[l.uiSize]!,
          onChanged: (v) => set((x) => x.copyWith(uiSize: const [1, 0, 2][v])),
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            _Chip(
              label: 'Enregistrer comme mon thème',
              icon: Icons.bookmark_add_rounded,
              onTap: () => saveAsTheme(context),
            ),
            _Chip(
              label: 'Revenir à UTOPIA ORIGINAL',
              icon: Icons.restart_alt_rounded,
              onTap: () => s.applyLook(const Look(), 'UTOPIA ORIGINAL'),
            ),
          ],
        ),
      ],
    );
  }
}

/// En quittant le centre avec un aperçu non enregistré : on demande quoi en faire.
class _DraftGuard extends StatelessWidget {
  final Widget child;
  const _DraftGuard({required this.child});

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final s = AppState.I;
        if (!s.hasLookDraft) {
          s.cancelLookDraft();
          Navigator.of(context).pop();
          return;
        }
        final r = await showDialog<int>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Garder ces changements ?'),
            content: const Text("L'aperçu n'est pas encore enregistré."),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx, 2), child: const Text('Continuer')),
              TextButton(onPressed: () => Navigator.pop(ctx, 0), child: const Text('Annuler les changements')),
              FilledButton(autofocus: true, onPressed: () => Navigator.pop(ctx, 1), child: const Text('Appliquer')),
            ],
          ),
        );
        if (!context.mounted || r == null || r == 2) return;
        if (r == 1) {
          await s.applyLook();
        } else {
          s.cancelLookDraft();
        }
        if (context.mounted) Navigator.of(context).pop();
      },
      child: child,
    );
  }
}

class _Header extends StatelessWidget {
  final String title, subtitle;
  const _Header({required this.title, required this.subtitle});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 8, 4, 4),
      child: Row(
        children: [
          LookPreview(look: _l, width: 120),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900)),
                const SizedBox(height: 4),
                Text(subtitle, style: TextStyle(color: C.muted)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Tile extends StatelessWidget {
  final _Cat cat;
  final bool autofocus;
  const _Tile({required this.cat, this.autofocus = false});

  @override
  Widget build(BuildContext context) {
    return Focusable(
      autofocus: autofocus,
      radius: 14,
      focusScale: 1.03,
      onTap: () => openLookCategory(context, cat.id),
      child: Container(
        padding: const EdgeInsets.all(16),
        color: Colors.white.withValues(alpha: 0.06),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: C.accent.withValues(alpha: 0.18),
                borderRadius: BorderRadius.circular(12 * Look.cur.radius),
              ),
              child: Icon(cat.icon, color: C.accent),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(cat.title, style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 2),
                  Text(cat.subtitle, maxLines: 2, style: TextStyle(fontSize: 12, color: C.muted)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Barre d'aperçu : visible quand l'apparence affichée n'est pas encore enregistrée.
class _DraftBar extends StatelessWidget {
  const _DraftBar();

  @override
  Widget build(BuildContext context) {
    final s = AppState.I;
    if (!s.hasLookDraft) return const SizedBox.shrink();
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
      decoration: BoxDecoration(
        color: C.accent.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(14 * Look.cur.radius),
        border: Border.all(color: C.accent.withValues(alpha: 0.5)),
      ),
      child: Wrap(
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 8,
        runSpacing: 8,
        children: [
          const Padding(
            padding: EdgeInsets.only(right: 8),
            child: Text('Aperçu : pas encore enregistré', style: TextStyle(fontWeight: FontWeight.w700)),
          ),
          _Chip(label: 'Appliquer', icon: Icons.check_rounded, primary: true, onTap: () async {
            await s.applyLook();
            if (context.mounted) showToast(context, 'Apparence enregistrée pour ${s.profile.name}');
          }),
          _Chip(label: 'Annuler', icon: Icons.undo_rounded, onTap: s.cancelLookDraft),
          _Chip(label: 'Enregistrer comme thème', icon: Icons.bookmark_add_rounded, onTap: () => saveAsTheme(context)),
        ],
      ),
    );
  }
}

/// Demande un nom et enregistre l'apparence affichée comme thème personnel (et l'applique).
Future<void> saveAsTheme(BuildContext context, {Look? look, String initial = ''}) async {
  final name = await askName(context, 'Nom du thème', initial: initial);
  if (name == null || name.isEmpty || !context.mounted) return;
  final s = AppState.I;
  final l = look ?? s.shownLook;
  if (name.toUpperCase() == 'UTOPIA ORIGINAL') {
    showToast(context, 'Ce nom est réservé au thème d\'origine', icon: Icons.info_rounded);
    return;
  }
  await s.saveUserTheme(name, l);
  await s.applyLook(l, name);
  if (context.mounted) showToast(context, 'Thème « $name » enregistré');
}

Future<String?> askName(BuildContext context, String title, {String initial = ''}) {
  final ctrl = TextEditingController(text: initial);
  return showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: SizedBox(
        width: 380,
        child: TvTextField(
          child: TextField(
            controller: ctrl,
            autofocus: true,
            maxLength: 28,
            textCapitalization: TextCapitalization.sentences,
            onSubmitted: (v) => Navigator.pop(ctx, v.trim()),
            decoration: const InputDecoration(hintText: 'Ex. : Mon thème bleu', counterText: ''),
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Annuler')),
        FilledButton(onPressed: () => Navigator.pop(ctx, ctrl.text.trim()), child: const Text('Enregistrer')),
      ],
    ),
  );
}

// =====================================================================================
// Pages de catégorie
// =====================================================================================

class _CategoryPage extends StatelessWidget {
  final String id;
  const _CategoryPage(this.id);

  @override
  Widget build(BuildContext context) {
    final cat = _cats.firstWhere((c) => c.id == id);
    return ListenableBuilder(
      listenable: AppState.I,
      builder: (context, _) {
        final wide = isWide(context);
        return Scaffold(
          appBar: AppBar(title: Text(cat.title), backgroundColor: C.scaffold),
          body: FocusTraversalGroup(
            child: ListView(
              padding: EdgeInsets.fromLTRB(wide ? 40 : 12, 0, wide ? 40 : 12, 48),
              children: [
                const _DraftBar(),
                ..._content(context, id),
              ],
            ),
          ),
        );
      },
    );
  }
}

List<Widget> _content(BuildContext context, String id) {
  final l = _l;
  switch (id) {
    case 'themes':
      return const [_ThemesBody()];
    case 'colors':
      final groups = <String, List<String>>{};
      for (final e in colorTokens.entries) {
        if (e.value.group == 'Dégradé') continue; // dans Arrière-plans
        groups.putIfAbsent(e.value.group, () => []).add(e.key);
      }
      return [
        const _Note('Choisis une ligne pour changer sa couleur. « Auto » = suit une autre couleur.'),
        for (final g in groups.entries) ...[
          _Group(g.key),
          for (final k in g.value) _ColorRow(tokenKey: k),
        ],
      ];
    case 'backgrounds':
      return [
        const _Group('Fond principal'),
        _ChoiceRow(
          title: 'Type de fond',
          options: const ['Uni', 'Dégradé 2 couleurs', 'Dégradé 3 couleurs'],
          value: l.bgType,
          onChanged: (v) => _edit((x) => x.copyWith(bgType: v)),
        ),
        const _ColorRow(tokenKey: 'bg'),
        if (l.bgType > 0) ...[
          const _ColorRow(tokenKey: 'bgGrad1'),
          const _ColorRow(tokenKey: 'bgGrad2'),
          if (l.bgType == 2) const _ColorRow(tokenKey: 'bgGrad3'),
          _ChoiceRow(
            title: 'Direction',
            options: const ['↓', '↘', '→', '↗', '↑', '↖', '←', '↙'],
            value: l.bgDirection,
            onChanged: (v) => _edit((x) => x.copyWith(bgDirection: v)),
          ),
          _StepRow(
            title: 'Intensité du dégradé',
            value: l.bgIntensity,
            min: 0.2,
            max: 1,
            step: 0.1,
            format: (v) => '${(v * 100).round()} %',
            onChanged: (v) => _edit((x) => x.copyWith(bgIntensity: v)),
          ),
        ],
        const _Group('Panneaux et menus'),
        for (final k in ['surface', 'surface2', 'nav', 'navOpen', 'panel', 'sheet', 'card', 'card2', 'tile', 'tile2'])
          _ColorRow(tokenKey: k),
        const _Note("Image d'arrière-plan : pas proposée. Il faudrait ajouter un module pour choisir une "
            'photo sur l\'appareil, et une image derrière les affiches gêne la lecture. Les dégradés '
            'donnent le même effet sans ces défauts.'),
      ];
    case 'interface':
      return [
        _ChoiceRow(
          title: "Taille de l'interface",
          subtitle: 'Textes, affiches et menus, tout ensemble',
          options: const ['Très petite', 'Petite', 'Normale', 'Grande', 'Très grande'],
          value: const [3, 1, 0, 2, 4].indexOf(l.uiSize),
          onChanged: (v) => _edit((x) => x.copyWith(uiSize: const [3, 1, 0, 2, 4][v])),
        ),
        _StepRow(
          title: 'Arrondis des composants',
          subtitle: 'Boutons, menus, cadres',
          value: l.radius,
          min: 0,
          max: 2,
          step: 0.25,
          format: (v) => v == 0 ? 'Carrés' : '${(v * 100).round()} %',
          onChanged: (v) => _edit((x) => x.copyWith(radius: v)),
        ),
        _StepRow(
          title: 'Épaisseur du contour de sélection',
          value: l.borderWidth,
          min: 1,
          max: 5,
          step: 0.5,
          format: (v) => '${v.toStringAsFixed(1)} px',
          onChanged: (v) => _edit((x) => x.copyWith(borderWidth: v)),
        ),
        _StepRow(
          title: 'Intensité des ombres',
          value: l.shadows,
          min: 0,
          max: 2,
          step: 0.25,
          format: (v) => v == 0 ? 'Aucune' : '${(v * 100).round()} %',
          onChanged: (v) => _edit((x) => x.copyWith(shadows: v)),
        ),
        _StepRow(
          title: 'Opacité des menus contextuels',
          subtitle: 'En dessous de 100 %, on devine ce qu\'il y a derrière',
          value: l.panelOpacity,
          min: 0.6,
          max: 1,
          step: 0.05,
          format: (v) => '${(v * 100).round()} %',
          onChanged: (v) => _edit((x) => x.copyWith(panelOpacity: v)),
        ),
        _StepRow(
          title: 'Espacement général',
          subtitle: 'Marges des rubriques',
          value: l.density,
          min: 0.7,
          max: 1.4,
          step: 0.1,
          format: (v) => '${(v * 100).round()} %',
          onChanged: (v) => _edit((x) => x.copyWith(density: v)),
        ),
        _StepRow(
          title: 'Contraste des textes secondaires',
          subtitle: 'Rapproche les textes gris du blanc',
          value: l.contrast,
          min: 0,
          max: 1,
          step: 0.1,
          format: (v) => v == 0 ? 'Origine' : '+${(v * 100).round()} %',
          onChanged: (v) => _edit((x) => x.copyWith(contrast: v)),
        ),
      ];
    case 'navigation':
      return [
        if (!isWide(context))
          const _Note('Ces réglages concernent le menu de gauche de la TV et des tablettes. '
              'Sur téléphone, la barre du bas ne change pas.'),
        _ChoiceRow(
          title: 'Style du menu',
          options: const ['Classique', 'Compact', 'Icônes seules', 'Toujours ouvert'],
          value: l.navStyle,
          onChanged: (v) => _edit((x) => x.copyWith(navStyle: v)),
        ),
        _StepRow(
          title: 'Taille des icônes',
          value: l.navIcon,
          min: 18,
          max: 32,
          step: 2,
          format: (v) => '${v.round()} px',
          onChanged: (v) => _edit((x) => x.copyWith(navIcon: v)),
        ),
        _StepRow(
          title: 'Espacement des éléments',
          value: l.navGap,
          min: 0,
          max: 8,
          step: 1,
          format: (v) => '${v.round()} px',
          onChanged: (v) => _edit((x) => x.copyWith(navGap: v)),
        ),
        _StepRow(
          title: 'Largeur du menu ouvert',
          value: l.navWidth,
          min: 190,
          max: 300,
          step: 10,
          format: (v) => '${v.round()} px',
          onChanged: (v) => _edit((x) => x.copyWith(navWidth: v)),
        ),
        _ChoiceRow(
          title: 'Indicateur de sélection',
          options: const ['Barre', 'Fond', 'Aucun', 'Barre + fond'],
          value: l.navIndicator,
          onChanged: (v) => _edit((x) => x.copyWith(navIndicator: v)),
        ),
        const _Group('Couleurs du menu'),
        const _ColorRow(tokenKey: 'nav'),
        const _ColorRow(tokenKey: 'navOpen'),
        const _ColorRow(tokenKey: 'navSelected'),
      ];
    case 'cards':
      return [
        _StepRow(
          title: 'Taille des affiches',
          value: l.posterScale,
          min: 0.75,
          max: 1.35,
          step: 0.05,
          format: (v) => '${(v * 100).round()} %',
          onChanged: (v) => _edit((x) => x.copyWith(posterScale: v)),
        ),
        _StepRow(
          title: 'Espacement entre les cartes',
          value: l.cardGap,
          min: 6,
          max: 28,
          step: 2,
          format: (v) => '${v.round()} px',
          onChanged: (v) => _edit((x) => x.copyWith(cardGap: v)),
        ),
        _StepRow(
          title: 'Rayon des coins',
          value: l.cardRadius,
          min: 0,
          max: 24,
          step: 2,
          format: (v) => v == 0 ? 'Carrés' : '${v.round()} px',
          onChanged: (v) => _edit((x) => x.copyWith(cardRadius: v)),
        ),
        _ChoiceRow(
          title: 'Agrandissement à la sélection',
          options: const ['Aucun', 'Léger', 'Normal', 'Fort'],
          value: l.focusZoom,
          onChanged: (v) => _edit((x) => x.copyWith(focusZoom: v)),
        ),
        _ToggleRow(
          title: 'Fond éclairci à la sélection',
          subtitle: "L'élément sélectionné devient légèrement plus lumineux",
          value: l.focusGlow,
          onChanged: (v) => _edit((x) => x.copyWith(focusGlow: v)),
        ),
        _ToggleRow(
          title: 'Contour à la sélection',
          value: l.cardBorder,
          onChanged: (v) => _edit((x) => x.copyWith(cardBorder: v)),
        ),
        _ToggleRow(
          title: 'Ombre à la sélection',
          value: l.cardShadow,
          onChanged: (v) => _edit((x) => x.copyWith(cardShadow: v)),
        ),
        const _Group('Informations'),
        _ToggleRow(
          title: 'Titres sous les affiches',
          value: l.showTitles,
          onChanged: (v) => _edit((x) => x.copyWith(showTitles: v)),
        ),
        _ToggleRow(
          title: 'Notes (★)',
          value: l.showRatings,
          onChanged: (v) => _edit((x) => x.copyWith(showRatings: v)),
        ),
        _ToggleRow(
          title: 'Badges',
          subtitle: '« Nouveau », « Nouvel épisode », 4K, HDR',
          value: l.showBadges,
          onChanged: (v) => _edit((x) => x.copyWith(showBadges: v)),
        ),
        const _Group('Couleurs des cartes'),
        for (final k in ['border', 'progress', 'badgeNew', 'badgeEpisode', 'badgeQuality', 'rating', 'watched'])
          _ColorRow(tokenKey: k),
      ];
    case 'typography':
      return [
        _StepRow(
          title: 'Taille du texte',
          subtitle: 'En plus de la taille de l\'interface',
          value: l.textScale,
          min: 0.85,
          max: 1.3,
          step: 0.05,
          format: (v) => '${(v * 100).round()} %',
          onChanged: (v) => _edit((x) => x.copyWith(textScale: v)),
        ),
        _ChoiceRow(
          title: 'Police',
          options: const ['Inter (UTOPIA)', 'Police du système'],
          value: l.font,
          onChanged: (v) => _edit((x) => x.copyWith(font: v)),
        ),
        _ChoiceRow(
          title: 'Titres des rubriques',
          options: const ['Normal', 'Gras', 'Très gras'],
          value: l.titleWeight,
          onChanged: (v) => _edit((x) => x.copyWith(titleWeight: v)),
        ),
        _ToggleRow(
          title: 'Titres des rubriques en majuscules',
          value: l.titleCaps,
          onChanged: (v) => _edit((x) => x.copyWith(titleCaps: v)),
        ),
        const _Group('Couleurs des textes'),
        for (final k in ['text', 'muted', 'disabled']) _ColorRow(tokenKey: k),
      ];
    case 'effects':
      final s = AppState.I;
      return [
        _ToggleRow(
          title: 'Animations',
          subtitle: 'Coupées : tout change instantanément',
          value: l.animations,
          onChanged: (v) => _edit((x) => x.copyWith(animations: v)),
        ),
        _ChoiceRow(
          title: 'Vitesse des transitions',
          options: const ['Rapides', 'Normales', 'Lentes'],
          value: l.speed,
          onChanged: (v) => _edit((x) => x.copyWith(speed: v)),
        ),
        _ToggleRow(
          title: 'Effets lumineux',
          subtitle: "Halo de couleurs de l'image derrière les pages",
          value: l.glow,
          onChanged: (v) => _edit((x) => x.copyWith(glow: v)),
        ),
        if (l.glow)
          _StepRow(
            title: 'Intensité des effets lumineux',
            value: l.glowIntensity,
            min: 0.1,
            max: 0.8,
            step: 0.05,
            format: (v) => '${(v * 100 / 0.45).round()} %',
            onChanged: (v) => _edit((x) => x.copyWith(glowIntensity: v)),
          ),
        _ChoiceRow(
          title: 'Agrandissement des éléments sélectionnés',
          options: const ['Aucun', 'Léger', 'Normal', 'Fort'],
          value: l.focusZoom,
          onChanged: (v) => _edit((x) => x.copyWith(focusZoom: v)),
        ),
        _StepRow(
          title: 'Ombres',
          value: l.shadows,
          min: 0,
          max: 2,
          step: 0.25,
          format: (v) => v == 0 ? 'Aucune' : '${(v * 100).round()} %',
          onChanged: (v) => _edit((x) => x.copyWith(shadows: v)),
        ),
        const _Group('Performances (réglages de l\'appareil)'),
        _ChoiceRow(
          title: 'Mode performances',
          subtitle: 'Léger : coupe ombres, halos et fondus pour une fluidité maximale',
          options: const ['Automatique', 'Léger', 'Qualité max'],
          value: s.perfMode,
          onChanged: (v) => s.setOpt('perf', v),
        ),
        _ToggleRow(
          title: "Image animée en haut de l'accueil",
          subtitle: s.lite ? 'Désactivée en mode léger' : 'Léger zoom lent sur l\'image du titre sélectionné',
          value: s.animations,
          onChanged: s.lite ? null : (v) => s.setOpt('animations', v),
        ),
        const _Note('Sons de navigation : UTOPIA n\'en a pas, donc pas de réglage.'),
      ];
    case 'home':
      return const [_HomeBody()];
    case 'advanced':
      return const [_AdvancedBody()];
  }
  return const [];
}

// =====================================================================================
// Thèmes
// =====================================================================================

class _ThemesBody extends StatelessWidget {
  const _ThemesBody();

  @override
  Widget build(BuildContext context) {
    final s = AppState.I;
    final shown = s.shownLook;
    final user = s.userThemes;
    Widget grid(List<LookTheme> list, {bool first = false}) => Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            for (var i = 0; i < list.length; i++)
              _ThemeCard(theme: list[i], selected: list[i].look.sameAs(shown), autofocus: first && i == 0),
          ],
        );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _Note('OK : aperçu du thème partout dans l\'appli. Appui long : options (dupliquer, renommer…).'),
        const _Group('Thèmes UTOPIA'),
        grid(builtInThemes, first: true),
        const _Group('Mes thèmes'),
        if (user.isEmpty)
          const _Note('Aucun pour le moment. Personnalise l\'apparence puis « Enregistrer comme thème ».')
        else
          grid(user),
        const SizedBox(height: 14),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            _Chip(
              label: 'Enregistrer l\'apparence actuelle comme thème',
              icon: Icons.bookmark_add_rounded,
              onTap: () => saveAsTheme(context),
            ),
            _Chip(
              label: 'Revenir à UTOPIA ORIGINAL',
              icon: Icons.restart_alt_rounded,
              onTap: () => s.previewLook(const Look()),
            ),
          ],
        ),
      ],
    );
  }
}

class _ThemeCard extends StatelessWidget {
  final LookTheme theme;
  final bool selected;
  final bool autofocus;
  final bool compact; // sans bouton « Options » (mode simple)
  final bool direct; // appliqué tout de suite (mode simple) au lieu d'un aperçu
  const _ThemeCard(
      {required this.theme, required this.selected, this.autofocus = false, this.compact = false, this.direct = false});

  Future<void> _menu(BuildContext context) async {
    final s = AppState.I;
    final r = await showModalBottomSheet<int>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(title: Text(theme.name, style: const TextStyle(fontWeight: FontWeight.w800))),
            ListTile(
                autofocus: true,
                leading: const Icon(Icons.check_rounded),
                title: const Text('Appliquer'),
                onTap: () => Navigator.pop(ctx, 0)),
            ListTile(
                leading: const Icon(Icons.copy_rounded),
                title: const Text('Dupliquer (créer une variante)'),
                onTap: () => Navigator.pop(ctx, 1)),
            if (!theme.builtIn) ...[
              ListTile(
                  leading: const Icon(Icons.edit_rounded), title: const Text('Renommer'), onTap: () => Navigator.pop(ctx, 2)),
              ListTile(
                  leading: const Icon(Icons.save_rounded),
                  title: const Text("Remplacer par l'apparence actuelle"),
                  onTap: () => Navigator.pop(ctx, 4)),
              ListTile(
                  leading: Icon(Icons.delete_rounded, color: C.danger),
                  title: Text('Supprimer', style: TextStyle(color: C.danger)),
                  onTap: () => Navigator.pop(ctx, 3)),
            ],
          ],
        ),
      ),
    );
    if (!context.mounted || r == null) return;
    switch (r) {
      case 0:
        await s.applyLook(theme.look, theme.name);
        if (context.mounted) showToast(context, '${theme.name} appliqué');
      case 1:
        await saveAsTheme(context, look: theme.look, initial: 'Copie de ${theme.name}');
      case 2:
        final n = await askName(context, 'Renommer le thème', initial: theme.name);
        if (n != null && n.isNotEmpty) await s.renameUserTheme(theme.id, n);
      case 3:
        final ok = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: Text('Supprimer « ${theme.name} » ?'),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Annuler')),
              FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Supprimer')),
            ],
          ),
        );
        if (ok == true) await s.deleteUserTheme(theme.id);
      case 4:
        await s.saveUserTheme(theme.name, s.shownLook);
        await s.applyLook(s.shownLook, theme.name);
        if (context.mounted) showToast(context, '« ${theme.name} » mis à jour');
    }
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 196,
      child: Focusable(
        autofocus: autofocus,
        radius: 14,
        focusScale: 1.05,
        onTap: () => direct ? AppState.I.applyLook(theme.look, theme.name) : AppState.I.previewLook(theme.look),
        onLongPress: () => _menu(context),
        child: Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: selected ? 0.12 : 0.05),
            border: Border.all(color: selected ? C.accent : Colors.transparent, width: 2),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              LookPreview(look: theme.look, width: 172),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: Text(theme.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5)),
                  ),
                  if (selected) Icon(Icons.check_circle_rounded, size: 18, color: C.accent),
                ],
              ),
              if (theme.description.isNotEmpty)
                Text(theme.description,
                    maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11, color: C.muted)),
              if (!compact) const SizedBox(height: 6),
              // Bouton d'options visible (au doigt comme à la télécommande)
              if (!compact)
              Align(
                alignment: Alignment.centerRight,
                child: Focusable(
                  radius: 8,
                  onTap: () => _menu(context),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    child: Text('Options', style: TextStyle(fontSize: 12, color: C.muted, fontWeight: FontWeight.w700)),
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

/// Mini-aperçu d'une apparence : fond, menu (selon son style), cartes (taille, coins,
/// espacement), titres (majuscules), couleurs.
class LookPreview extends StatelessWidget {
  final Look look;
  final double width;
  const LookPreview({super.key, required this.look, this.width = 160});

  @override
  Widget build(BuildContext context) {
    final h = width * 9 / 16;
    final g = look.backgroundGradient;
    final navW = width * switch (look.navStyle) { 1 => 0.09, 2 => 0.09, 3 => 0.26, _ => 0.12 };
    final cw = width * 0.15 * look.posterScale;
    final r = look.cardRadius / 3;
    Widget card(Color a, Color b) => Container(
          width: cw,
          height: cw * 1.45,
          decoration: BoxDecoration(
            gradient: LinearGradient(colors: [a, b], begin: Alignment.topLeft, end: Alignment.bottomRight),
            borderRadius: BorderRadius.circular(r),
            border: Border.all(color: look.c('border')),
          ),
        );
    return Container(
      width: width,
      height: h,
      decoration: BoxDecoration(
        color: look.c('bg'),
        gradient: g,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.white24),
      ),
      clipBehavior: Clip.antiAlias,
      child: Row(
        children: [
          Container(
            width: navW,
            color: look.c('nav'),
            padding: EdgeInsets.symmetric(horizontal: width * 0.02),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var i = 0; i < 4; i++)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 2),
                    child: Row(
                      children: [
                        Container(
                          width: width * 0.04,
                          height: width * 0.04,
                          decoration: BoxDecoration(
                            color: i == 1 ? look.c('navSelected') : look.c('muted').withValues(alpha: 0.6),
                            shape: BoxShape.circle,
                          ),
                        ),
                        if (look.navStyle == 3) ...[
                          SizedBox(width: width * 0.02),
                          Expanded(child: Container(height: width * 0.015, color: look.c('muted').withValues(alpha: 0.6))),
                        ],
                      ],
                    ),
                  ),
              ],
            ),
          ),
          Expanded(
            child: Padding(
              padding: EdgeInsets.all(width * 0.045),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (look.showBanner) ...[
                    Container(
                        width: width * (look.titleCaps ? 0.45 : 0.36),
                        height: h * (look.titleWeight == 2 ? 0.08 : look.titleWeight == 0 ? 0.045 : 0.065),
                        color: look.c('text')),
                    SizedBox(height: h * 0.04),
                    Container(width: width * 0.26, height: h * 0.04, color: look.c('muted')),
                  ],
                  const Spacer(),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.bottomLeft,
                    child: Row(
                    children: [
                      card(look.c('primary'), look.c('tertiary')),
                      SizedBox(width: look.cardGap / 5),
                      card(look.c('secondary'), look.c('primary')),
                      SizedBox(width: look.cardGap / 5),
                      card(look.c('card'), look.c('card2')),
                    ],
                  ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// =====================================================================================
// Accueil : bannière, ordre et affichage des rubriques
// =====================================================================================

const _railNames = {
  'continue': 'Continuer à regarder',
  'top10': 'Top 10 de la semaine',
  'newepisodes': 'Nouveaux épisodes',
  'mychannels': 'Mes chaînes (favoris)',
  'recents': 'Chaînes récentes',
  'mylist': 'Ma liste',
  'newmovies': 'Films ajoutés récemment',
  'newseries': 'Séries mises à jour',
  'categories': 'Lignes par catégorie',
};

class _HomeBody extends StatelessWidget {
  const _HomeBody();

  @override
  Widget build(BuildContext context) {
    final s = AppState.I;
    final l = _l;
    final order = l.railOrder;
    void move(int i, int d) {
      final j = i + d;
      if (j < 0 || j >= order.length) return;
      final o = [...order];
      final t = o[i];
      o[i] = o[j];
      o[j] = t;
      _edit((x) => x.copyWith(railOrder: o));
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _ToggleRow(
          title: 'Grande bannière en haut (TV)',
          subtitle: "Image et résumé du titre sélectionné. Masquée : les rubriques commencent tout en haut.",
          value: l.showBanner,
          onChanged: (v) => _edit((x) => x.copyWith(showBanner: v)),
        ),
        if (l.showBanner)
          _StepRow(
            title: 'Dégradé sombre derrière les textes',
            subtitle: 'Plus de contraste pour le titre et le résumé de la bannière',
            value: l.bannerShade,
            min: 0,
            max: 1,
            step: 0.1,
            format: (v) => v == 0 ? 'Origine' : '${(v * 100).round()} %',
            onChanged: (v) => _edit((x) => x.copyWith(bannerShade: v)),
          ),
        const _Group('Rubriques : ordre et affichage'),
        const _Note('▲ / ▼ pour déplacer une rubrique, l\'interrupteur pour l\'afficher ou la masquer.'),
        for (var i = 0; i < order.length; i++)
          _RailRow(
            name: _railNames[order[i]] ?? order[i],
            shown: !s.hiddenRails.contains(order[i]),
            onToggle: () => s.setRailHidden(order[i], !s.hiddenRails.contains(order[i])),
            onUp: i > 0 ? () => move(i, -1) : null,
            onDown: i < order.length - 1 ? () => move(i, 1) : null,
          ),
        const SizedBox(height: 10),
        _Chip(
          label: "Ordre d'origine",
          icon: Icons.restart_alt_rounded,
          onTap: () => _edit((x) => x.copyWith(railOrder: Look.defaultRailOrder)),
        ),
        const _Note('Taille des affiches et espacement : dans « Cartes et affiches ». '
            'Afficher / masquer une rubrique s\'applique tout de suite (sans « Appliquer »).'),
      ],
    );
  }
}

class _RailRow extends StatelessWidget {
  final String name;
  final bool shown;
  final VoidCallback onToggle;
  final VoidCallback? onUp, onDown;
  const _RailRow({required this.name, required this.shown, required this.onToggle, this.onUp, this.onDown});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Expanded(
            child: Text(name,
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: shown ? Colors.white : C.muted)),
          ),
          _IconBtn(icon: Icons.keyboard_arrow_up_rounded, onTap: onUp),
          _IconBtn(icon: Icons.keyboard_arrow_down_rounded, onTap: onDown),
          const SizedBox(width: 6),
          _SwitchBtn(value: shown, onTap: onToggle),
        ],
      ),
    );
  }
}

// =====================================================================================
// Avancé : partager, importer, réinitialiser
// =====================================================================================

class _AdvancedBody extends StatelessWidget {
  const _AdvancedBody();

  @override
  Widget build(BuildContext context) {
    final s = AppState.I;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _Group('Partager'),
        _ActionRow(
          icon: Icons.ios_share_rounded,
          title: 'Code de mon apparence',
          subtitle: 'À copier et donner à quelqu\'un (ou garder de côté)',
          onTap: () async {
            final code = s.shownLook.shareCode();
            await Clipboard.setData(ClipboardData(text: code));
            if (!context.mounted) return;
            await showDialog<void>(
              context: context,
              builder: (ctx) => AlertDialog(
                title: const Text('Code de l\'apparence'),
                content: SizedBox(
                  width: 460,
                  child: SelectableText(code, style: TextStyle(fontSize: 11, color: C.muted)),
                ),
                actions: [FilledButton(onPressed: () => Navigator.pop(ctx), child: const Text('OK (copié)'))],
              ),
            );
          },
        ),
        _ActionRow(
          icon: Icons.download_rounded,
          title: 'Importer un code',
          subtitle: 'Colle un code « UTOPIA1:… » pour voir l\'apparence en aperçu',
          onTap: () async {
            final clip = await Clipboard.getData('text/plain');
            if (!context.mounted) return;
            final code = await askName(context, 'Code à importer',
                initial: (clip?.text ?? '').startsWith('UTOPIA1:') ? clip!.text! : '');
            if (code == null || !context.mounted) return;
            final l = Look.fromShareCode(code);
            if (l == null) {
              showToast(context, 'Code invalide', icon: Icons.error_rounded);
              return;
            }
            s.previewLook(l);
            showToast(context, 'Aperçu chargé : Appliquer pour le garder');
          },
        ),
        const _Group('Réinitialiser'),
        _ActionRow(
          icon: Icons.restart_alt_rounded,
          title: 'Revenir à UTOPIA ORIGINAL',
          subtitle: "Toutes les couleurs, formes et réglages d'origine (en aperçu, à appliquer)",
          onTap: () => s.previewLook(const Look()),
        ),
        _ActionRow(
          icon: Icons.format_color_reset_rounded,
          title: 'Réinitialiser seulement les couleurs',
          subtitle: 'Garde la forme, la navigation, les cartes…',
          onTap: () => _edit((x) => x.copyWith(colors: const {})),
        ),
        const _Note('Chaque profil a sa propre apparence et ses propres thèmes. Les autres profils ne sont jamais touchés.'),
      ],
    );
  }
}

// =====================================================================================
// Sélecteur de couleur
// =====================================================================================

class _ColorRow extends StatelessWidget {
  final String tokenKey;
  const _ColorRow({required this.tokenKey});

  @override
  Widget build(BuildContext context) {
    final t = colorTokens[tokenKey]!;
    final l = _l;
    final c = l.c(tokenKey);
    final auto = !l.isSet(tokenKey) && t.follows != null;
    return _RowShell(
      onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => _ColorPage(tokenKey))),
      builder: (f) => Row(
        children: [
          _Swatch(color: c, size: 30),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(t.label, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: f ? Colors.black : Colors.white)),
                if (t.hint.isNotEmpty)
                  Text(t.hint, style: TextStyle(fontSize: 12, color: f ? Colors.black54 : C.muted)),
              ],
            ),
          ),
          Text(
            auto ? 'Auto' : (l.isSet(tokenKey) ? _hex(c) : 'Origine'),
            style: TextStyle(fontSize: 13, color: f ? Colors.black54 : C.muted, fontWeight: FontWeight.w600),
          ),
          const SizedBox(width: 6),
          Icon(Icons.chevron_right_rounded, color: f ? Colors.black54 : C.muted),
        ],
      ),
    );
  }
}

String _hex(Color c) {
  final v = c.toARGB32();
  final a = (v >> 24) & 0xFF;
  final rgb = (v & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase();
  return a == 0xFF ? '#$rgb' : '#$rgb · ${(a * 100 / 255).round()} %';
}

class _ColorPage extends StatelessWidget {
  final String tokenKey;
  const _ColorPage(this.tokenKey);

  @override
  Widget build(BuildContext context) {
    final t = colorTokens[tokenKey]!;
    return ListenableBuilder(
      listenable: AppState.I,
      builder: (context, _) {
        final l = _l;
        final c = l.c(tokenKey);
        final wide = isWide(context);
        void set(Color? v) => _edit((x) => x.withColor(tokenKey, v));
        int ch(int shift) => (c.toARGB32() >> shift) & 0xFF;
        Color withCh(int shift, int v) {
          final x = c.toARGB32() & ~(0xFF << shift) | (v.clamp(0, 255) << shift);
          return Color(x);
        }

        return Scaffold(
          appBar: AppBar(title: Text(t.label), backgroundColor: C.scaffold),
          body: FocusTraversalGroup(
            child: ListView(
              padding: EdgeInsets.fromLTRB(wide ? 40 : 14, 0, wide ? 40 : 14, 48),
              children: [
                const _DraftBar(),
                Row(
                  children: [
                    _Swatch(color: c, size: 64),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(_hex(c), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
                          Text(
                            !l.isSet(tokenKey)
                                ? (t.follows != null ? 'Auto : suit « ${colorTokens[t.follows]!.label} »' : "Valeur d'origine")
                                : 'Personnalisée',
                            style: TextStyle(color: C.muted),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    _Chip(
                      label: t.follows != null ? 'Remettre en Auto' : 'Réinitialiser',
                      icon: Icons.restart_alt_rounded,
                      autofocus: true,
                      onTap: () => set(null),
                    ),
                    _Chip(
                      label: 'Saisir un code HEX',
                      icon: Icons.tag_rounded,
                      onTap: () async {
                        final v = await askName(context, 'Couleur HEX (ex. #8B5CF6)', initial: _hex(c).split(' ').first);
                        if (v == null) return;
                        final p = _parseHex(v);
                        if (p == null) {
                          if (context.mounted) showToast(context, 'Code HEX invalide', icon: Icons.error_rounded);
                          return;
                        }
                        set(p);
                      },
                    ),
                  ],
                ),
                for (final f in colorFamilies.entries) ...[
                  _Group(f.key),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      for (final v in f.value)
                        Focusable(
                          radius: 22,
                          focusScale: 1.15,
                          onTap: () => set(Color(v)),
                          child: _Swatch(color: Color(v), size: 40, selected: (c.toARGB32() | 0xFF000000) == v),
                        ),
                    ],
                  ),
                ],
                const _Group('Rouge · Vert · Bleu'),
                for (final (label, shift) in [('Rouge', 16), ('Vert', 8), ('Bleu', 0)])
                  _StepRow(
                    title: label,
                    value: ch(shift).toDouble(),
                    min: 0,
                    max: 255,
                    step: 5,
                    format: (v) => '${v.round()}',
                    onChanged: (v) => set(withCh(shift, v.round())),
                  ),
                _StepRow(
                  title: 'Opacité',
                  value: ch(24).toDouble(),
                  min: 20,
                  max: 255,
                  step: 10,
                  format: (v) => '${(v * 100 / 255).round()} %',
                  onChanged: (v) => set(withCh(24, v.round())),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

Color? _parseHex(String s) {
  var h = s.trim().replaceAll('#', '').replaceAll(' ', '');
  if (h.length == 3) h = h.split('').map((x) => '$x$x').join();
  if (h.length == 6) h = 'FF$h';
  if (h.length != 8) return null;
  final v = int.tryParse(h, radix: 16);
  return v == null ? null : Color(v);
}

class _Swatch extends StatelessWidget {
  final Color color;
  final double size;
  final bool selected;
  const _Swatch({required this.color, this.size = 32, this.selected = false});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        border: Border.all(color: selected ? Colors.white : Colors.white30, width: selected ? 3 : 1),
      ),
      child: selected ? Icon(Icons.check_rounded, size: size * 0.5, color: C.on(color)) : null,
    );
  }
}

// =====================================================================================
// Briques communes (lisibles à distance, faciles à la télécommande)
// =====================================================================================

class _Group extends StatelessWidget {
  final String text;
  const _Group(this.text);

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 22, 4, 8),
        child: Text(text.toUpperCase(),
            style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, letterSpacing: 1.5, color: C.muted)),
      );
}

class _Note extends StatelessWidget {
  final String text;
  const _Note(this.text);

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 8, 4, 4),
        child: Text(text, style: TextStyle(fontSize: 12.5, color: C.muted, height: 1.35)),
      );
}

/// Ligne focusable : surlignée en blanc à la télécommande (comme les réglages).
class _RowShell extends StatefulWidget {
  final Widget Function(bool focused) builder;
  final VoidCallback? onTap;
  const _RowShell({required this.builder, this.onTap});

  @override
  State<_RowShell> createState() => _RowShellState();
}

class _RowShellState extends State<_RowShell> {
  bool focused = false;

  @override
  Widget build(BuildContext context) {
    final visible = focused && FocusManager.instance.highlightMode == FocusHighlightMode.traditional;
    return FocusableActionDetector(
      enabled: widget.onTap != null,
      onFocusChange: (f) {
        setState(() => focused = f);
        if (f) Scrollable.ensureVisible(context, alignment: 0.5, duration: Look.cur.dur(160));
      },
      actions: {
        ActivateIntent: CallbackAction<ActivateIntent>(onInvoke: (_) {
          widget.onTap?.call();
          return null;
        }),
      },
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: Look.cur.dur(140),
          margin: const EdgeInsets.symmetric(vertical: 2),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: visible ? Colors.white : Colors.transparent,
            borderRadius: BorderRadius.circular(12),
          ),
          child: widget.builder(visible),
        ),
      ),
    );
  }
}

class _ActionRow extends StatelessWidget {
  final IconData icon;
  final String title, subtitle;
  final VoidCallback onTap;
  const _ActionRow({required this.icon, required this.title, this.subtitle = '', required this.onTap});

  @override
  Widget build(BuildContext context) {
    return _RowShell(
      onTap: onTap,
      builder: (f) => Row(
        children: [
          Icon(icon, color: f ? Colors.black87 : Colors.white70),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: f ? Colors.black : Colors.white)),
                if (subtitle.isNotEmpty)
                  Text(subtitle, style: TextStyle(fontSize: 12.5, color: f ? Colors.black54 : C.muted)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ToggleRow extends StatelessWidget {
  final String title, subtitle;
  final bool value;
  final ValueChanged<bool>? onChanged;
  const _ToggleRow({required this.title, this.subtitle = '', required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: onChanged == null ? 0.45 : 1,
      child: _RowShell(
        onTap: onChanged == null ? null : () => onChanged!(!value),
        builder: (f) => Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title,
                      style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: f ? Colors.black : Colors.white)),
                  if (subtitle.isNotEmpty)
                    Text(subtitle, style: TextStyle(fontSize: 12.5, color: f ? Colors.black54 : C.muted)),
                ],
              ),
            ),
            IgnorePointer(
              child: ExcludeFocus(child: Switch(value: value, onChanged: (_) {})),
            ),
          ],
        ),
      ),
    );
  }
}

/// Titre + choix sous forme de pastilles (←/→ pour passer de l'une à l'autre).
class _ChoiceRow extends StatelessWidget {
  final String title, subtitle;
  final List<String> options;
  final int value;
  final ValueChanged<int> onChanged;
  const _ChoiceRow(
      {required this.title, this.subtitle = '', required this.options, required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 10, 4, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
          if (subtitle.isNotEmpty) Text(subtitle, style: TextStyle(fontSize: 12.5, color: C.muted)),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (var i = 0; i < options.length; i++)
                _Chip(label: options[i], selected: i == value, onTap: () => onChanged(i)),
            ],
          ),
        ],
      ),
    );
  }
}

/// Réglage numérique : − valeur + (OK maintenu ou appuis répétés).
class _StepRow extends StatelessWidget {
  final String title, subtitle;
  final double value, min, max, step;
  final String Function(double) format;
  final ValueChanged<double> onChanged;
  const _StepRow({
    required this.title,
    this.subtitle = '',
    required this.value,
    required this.min,
    required this.max,
    required this.step,
    required this.format,
    required this.onChanged,
  });

  double _snap(double v) => double.parse((((v - min) / step).round() * step + min).clamp(min, max).toStringAsFixed(3));

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 8, 4, 8),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                if (subtitle.isNotEmpty) Text(subtitle, style: TextStyle(fontSize: 12.5, color: C.muted)),
              ],
            ),
          ),
          _IconBtn(icon: Icons.remove_rounded, onTap: value > min + 1e-9 ? () => onChanged(_snap(value - step)) : null),
          SizedBox(
            width: 92,
            child: Text(format(value),
                textAlign: TextAlign.center, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
          ),
          _IconBtn(icon: Icons.add_rounded, onTap: value < max - 1e-9 ? () => onChanged(_snap(value + step)) : null),
        ],
      ),
    );
  }
}

class _IconBtn extends StatelessWidget {
  final IconData icon;
  final VoidCallback? onTap;
  const _IconBtn({required this.icon, this.onTap});

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    return Opacity(
      opacity: enabled ? 1 : 0.3,
      child: ExcludeFocus(
        excluding: !enabled,
        child: Focusable(
          radius: 22,
          focusScale: 1.1,
          onTap: onTap,
          child: Container(
            width: 44,
            height: 44,
            color: Colors.white.withValues(alpha: 0.08),
            child: Icon(icon, size: 24),
          ),
        ),
      ),
    );
  }
}

class _SwitchBtn extends StatelessWidget {
  final bool value;
  final VoidCallback onTap;
  const _SwitchBtn({required this.value, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Focusable(
      radius: 18,
      focusScale: 1.06,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 2),
        child: IgnorePointer(child: ExcludeFocus(child: Switch(value: value, onChanged: (_) {}))),
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  final String label;
  final IconData? icon;
  final bool selected, primary, autofocus;
  final VoidCallback onTap;
  const _Chip({
    required this.label,
    required this.onTap,
    this.icon,
    this.selected = false,
    this.primary = false,
    this.autofocus = false,
  });

  @override
  Widget build(BuildContext context) {
    final on = selected || primary;
    final bg = primary ? C.button : (selected ? Colors.white : Colors.white.withValues(alpha: 0.08));
    final fg = primary ? C.buttonText : (selected ? Colors.black : Colors.white);
    return Focusable(
      radius: 20,
      focusScale: 1.05,
      autofocus: autofocus,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        color: bg,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[Icon(icon, size: 18, color: fg), const SizedBox(width: 6)],
            Text(label, style: TextStyle(fontWeight: on ? FontWeight.w800 : FontWeight.w600, color: fg)),
          ],
        ),
      ),
    );
  }
}
