import 'package:flutter/material.dart';

import 'package:flutter/services.dart';

import '../core/app_state.dart';
import '../core/launcher.dart';
import '../core/theme.dart';
import '../core/errors.dart';
import '../core/native.dart';
import '../core/updater.dart';
import 'profiles_screen.dart';
import '../widgets/common.dart';
import '../widgets/panels.dart';

class SettingsScreen extends StatelessWidget {
  final bool showHeader;
  const SettingsScreen({super.key, this.showHeader = true});

  String _date(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';

  Future<void> _pick<T>(
    BuildContext context,
    String title,
    List<MapEntry<T, String>> options,
    T current,
    ValueChanged<T> onPick,
  ) {
    return showPanel(context, title: title, sections: [
      PanelSection('', [
        for (final o in options) PanelOption(label: o.value, selected: o.key == current, onTap: () => onPick(o.key)),
      ]),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: AppState.I,
      builder: (context, _) {
        final s = AppState.I;
        final a = s.current;
        final st = s.status;
        final uaName = userAgentPresets.entries
            .firstWhere((e) => e.value == s.userAgent, orElse: () => const MapEntry('Personnalisé', ''))
            .key;
        return SafeArea(
          bottom: false,
          child: ListView(
            padding: EdgeInsets.symmetric(horizontal: isWide(context) ? 40 : 12, vertical: 16),
            children: [
              if (showHeader)
                const Padding(
                  padding: EdgeInsets.fromLTRB(8, 0, 8, 12),
                  child: Text('Réglages', style: TextStyle(fontSize: 28, fontWeight: FontWeight.w900)),
                ),
              _Section('Profil', [
                ListTile(
                  leading: ProfileAvatar(profile: s.profile, size: 36),
                  title: Text(s.profile.name),
                  subtitle: Text(s.profile.kids ? 'Profil enfant' : '${s.profiles.length} profil(s) sur cet appareil'),
                  trailing: const Icon(Icons.swap_horiz_rounded),
                  onTap: () {
                    Navigator.of(context).popUntil((r) => r.isFirst);
                    s.askProfile();
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.manage_accounts_outlined),
                  title: const Text('Ajouter ou gérer les profils'),
                  onTap: () => Navigator.of(context)
                      .push(MaterialPageRoute(builder: (_) => const ProfilesScreen(startInEdit: true))),
                ),
              ]),
              _Section('Compte', [
                ListTile(
                  leading: const Icon(Icons.account_circle_outlined),
                  title: Text(a?.name ?? ''),
                  subtitle: Text('${a?.username ?? ''}  ·  ${a?.server ?? ''}'),
                ),
                if (st != null)
                  ListTile(
                    leading: const Icon(Icons.event_available_outlined),
                    title: Text(st.expires != null ? 'Expire le ${_date(st.expires!)}' : "Pas de date d'expiration"),
                    subtitle: Text(
                        'Statut : ${st.status.isEmpty ? '?' : st.status}  ·  Connexions : ${st.activeConnections}/${st.maxConnections}'),
                  ),
                ListTile(
                  leading: const Icon(Icons.refresh_rounded),
                  title: const Text('Recharger les chaînes, films et séries'),
                  subtitle: Text(
                    '${s.lastRefresh == null ? 'Mis à jour à chaque ouverture' : 'Dernière mise à jour à ${s.lastRefresh!.hour.toString().padLeft(2, '0')}:${s.lastRefresh!.minute.toString().padLeft(2, '0')}'}'
                    ' · automatique chaque nuit à 1 h',
                    style: const TextStyle(color: C.muted, fontSize: 12.5),
                  ),
                  onTap: () {
                    s.status = null;
                    s.loadCatalog();
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.swap_horiz_rounded),
                  title: const Text('Changer de compte / se déconnecter'),
                  onTap: s.logout,
                ),
              ]),
              _Section('Lecture', [
                ListTile(
                  leading: const Icon(Icons.stream_rounded),
                  title: const Text('Format des chaînes en direct'),
                  subtitle: Text(s.preferHls
                      ? 'HLS (.m3u8) — plus stable sur certains serveurs'
                      : 'MPEG-TS (.ts) — zapping plus rapide'),
                  onTap: () => _pick<bool>(
                    context,
                    'Format live',
                    const [MapEntry(false, 'MPEG-TS (.ts)'), MapEntry(true, 'HLS (.m3u8)')],
                    s.preferHls,
                    s.setPreferHls,
                  ),
                ),
                ListTile(
                  leading: const Icon(Icons.badge_outlined),
                  title: const Text('Identité du lecteur (User-Agent)'),
                  subtitle: Text("$uaName — à changer si ton serveur bloque l'appli"),
                  onTap: () => _pick<String>(
                    context,
                    'User-Agent',
                    [for (final e in userAgentPresets.entries) MapEntry(e.value, e.key)],
                    s.userAgent,
                    s.setUserAgent,
                  ),
                ),
                SwitchListTile(
                  secondary: const Icon(Icons.developer_board_rounded),
                  title: const Text('Décodage matériel'),
                  subtitle: const Text("Plus fluide. Désactive-le si l'image est verte, noire ou saccadée"),
                  value: s.hwDecode,
                  onChanged: s.setHwDecode,
                ),
                ListTile(
                  leading: const Icon(Icons.memory_rounded),
                  title: const Text('Mémoire tampon'),
                  subtitle: Text('${s.bufferMb} Mo — plus = moins de coupures, mais plus de RAM'),
                  onTap: () => _pick<int>(
                    context,
                    'Mémoire tampon',
                    const [
                      MapEntry(32, '32 Mo (Fire TV Stick ancien)'),
                      MapEntry(64, '64 Mo (recommandé)'),
                      MapEntry(128, '128 Mo'),
                      MapEntry(256, '256 Mo (box puissante)'),
                    ],
                    s.bufferMb,
                    s.setBufferMb,
                  ),
                ),
                ListTile(
                  leading: const Icon(Icons.record_voice_over_outlined),
                  title: const Text('Langue audio préférée'),
                  subtitle: Text(s.audioLang.isEmpty && s.audioTitle.isEmpty
                      ? 'Automatique — choisis une piste pendant un film, elle sera retenue'
                      : '${s.audioTitle.isNotEmpty ? s.audioTitle : s.audioLang} (appuie pour réinitialiser)'),
                  onTap: () => s.setAudioPref('', ''),
                ),
              ]),
              _Section('Apparence et contenu', [
                if (Native.canSwitchIcon) const _IconChooser(),
                SwitchListTile(
                  secondary: const Icon(Icons.shield_outlined),
                  title: const Text('Masquer les catégories adultes'),
                  subtitle: Text(s.profile.kids
                      ? 'Toujours actif sur un profil enfant'
                      : 'Cache les catégories « XXX », « Adultes », « +18 »…'),
                  value: s.hideAdult || s.profile.kids,
                  onChanged: s.profile.kids ? null : s.setHideAdult,
                ),
              ]),
              _Section('À propos', [
                const ListTile(
                  leading: Icon(Icons.info_outline_rounded),
                  title: Text('UTOPIA 1.0.$kBuild'),
                  subtitle: Text('Lecteur IPTV Xtream Codes. Aucun contenu fourni : tu utilises ton propre abonnement.'),
                ),
                ListTile(
                  leading: const Icon(Icons.bug_report_outlined),
                  title: const Text('Journal des erreurs'),
                  subtitle: Text(ErrorLog.entries.isEmpty
                      ? 'Aucune erreur enregistrée'
                      : '${ErrorLog.entries.length} erreur(s) — à m\'envoyer si quelque chose plante'),
                  onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const _ErrorLogPage())),
                ),
                if (Updater.supported)
                  ListTile(
                    leading: const Icon(Icons.system_update_rounded),
                    title: const Text('Rechercher une mise à jour'),
                    onTap: () async {
                      final info = await withLoading(context, Updater.check());
                      if (!context.mounted) return;
                      if (info == null) {
                        showToast(context, "Tu as déjà la dernière version");
                      } else {
                        await Updater.offer(context, info);
                      }
                    },
                  ),
              ]),
              const SizedBox(height: 40),
            ],
          ),
        );
      },
    );
  }
}

class _Section extends StatelessWidget {
  final String title;
  final List<Widget> children;
  const _Section(this.title, this.children);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SectionTitle(title.toUpperCase(), padding: const EdgeInsets.fromLTRB(8, 4, 8, 8)),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 820),
            child: Material(
              color: C.surface,
              borderRadius: BorderRadius.circular(12),
              clipBehavior: Clip.antiAlias,
              child: Column(children: children),
            ),
          ),
        ],
      ),
    );
  }
}

/// Choix de l'icône de l'appli (UTOPIA ou l'image perso).
class _IconChooser extends StatefulWidget {
  const _IconChooser();

  @override
  State<_IconChooser> createState() => _IconChooserState();
}

class _IconChooserState extends State<_IconChooser> {
  bool? alt;
  bool busy = false;

  @override
  void initState() {
    super.initState();
    Native.isAltIcon().then((v) {
      if (mounted) setState(() => alt = v);
    });
  }

  Future<void> _set(bool v) async {
    if (busy || v == alt) return;
    setState(() => busy = true);
    try {
      await Native.setAltIcon(v);
      if (mounted) {
        setState(() => alt = v);
        showToast(context, "Icône changée. Elle peut mettre quelques secondes à s'afficher sur l'écran d'accueil.");
      }
    } catch (e) {
      if (mounted) showToast(context, "Impossible de changer l'icône : $e");
    }
    if (mounted) setState(() => busy = false);
  }

  Widget _option(String asset, String label, bool value) {
    final sel = alt == value;
    return Focusable(
      onTap: () => _set(value),
      radius: 14,
      focusScale: 1.05,
      child: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: sel ? C.accent.withValues(alpha: 0.22) : Colors.transparent,
          border: Border.all(color: sel ? C.accent : Colors.white12, width: 2),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: Image.asset(asset, width: 64, height: 64, cacheWidth: 192),
            ),
            const SizedBox(height: 6),
            Text(label, style: TextStyle(fontSize: 12, fontWeight: sel ? FontWeight.w700 : FontWeight.w400)),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.apps_rounded),
              SizedBox(width: 16),
              Text("Icône de l'appli", style: TextStyle(fontSize: 16)),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              _option('assets/icon.png', 'UTOPIA', false),
              const SizedBox(width: 14),
              _option('assets/alt_icon.png', 'Perso', true),
              if (busy) ...[
                const SizedBox(width: 16),
                const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class _ErrorLogPage extends StatefulWidget {
  const _ErrorLogPage();

  @override
  State<_ErrorLogPage> createState() => _ErrorLogPageState();
}

class _ErrorLogPageState extends State<_ErrorLogPage> {
  @override
  Widget build(BuildContext context) {
    final entries = ErrorLog.entries;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Journal des erreurs'),
        backgroundColor: C.bg,
        actions: [
          IconButton(
            tooltip: 'Copier',
            icon: const Icon(Icons.copy_rounded),
            onPressed: entries.isEmpty
                ? null
                : () {
                    Clipboard.setData(ClipboardData(text: entries.join('\n\n')));
                    showToast(context, 'Copié : tu peux le coller dans un message');
                  },
          ),
          IconButton(
            tooltip: 'Effacer',
            icon: const Icon(Icons.delete_outline_rounded),
            onPressed: entries.isEmpty
                ? null
                : () async {
                    await ErrorLog.clear();
                    if (mounted) setState(() {});
                  },
          ),
        ],
      ),
      body: entries.isEmpty
          ? const EmptyState(Icons.check_circle_outline_rounded, 'Aucune erreur. Tout va bien !')
          : ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: entries.length,
              separatorBuilder: (_, __) => const Divider(color: Colors.white12),
              itemBuilder: (_, i) => Focusable(
                onTap: () {},
                showBorder: true,
                focusScale: 1.0,
                child: SelectableText(entries[i], style: const TextStyle(fontSize: 12.5, fontFamily: 'monospace')),
              ),
            ),
    );
  }
}
