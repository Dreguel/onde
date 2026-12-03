import 'package:flutter/material.dart';

import '../core/app_state.dart';
import '../core/launcher.dart';
import '../core/theme.dart';
import '../core/updater.dart';
import '../widgets/common.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  String _date(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';

  Future<void> _pick<T>(
    BuildContext context,
    String title,
    List<MapEntry<T, String>> options,
    T current,
    ValueChanged<T> onPick,
  ) async {
    await showDialog(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: Text(title),
        children: [
          for (final o in options)
            ListTile(
              autofocus: o.key == current,
              leading: Icon(o.key == current ? Icons.check_circle : Icons.circle_outlined,
                  color: o.key == current ? C.accent : C.muted),
              title: Text(o.value),
              onTap: () {
                onPick(o.key);
                Navigator.pop(ctx);
              },
            ),
        ],
      ),
    );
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
              const Padding(
                padding: EdgeInsets.fromLTRB(8, 0, 8, 12),
                child: Text('Réglages', style: TextStyle(fontSize: 28, fontWeight: FontWeight.w900)),
              ),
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
              _Section('À propos', [
                const ListTile(
                  leading: Icon(Icons.info_outline_rounded),
                  title: Text('UTOPIA 1.0.$kBuild'),
                  subtitle: Text('Lecteur IPTV Xtream Codes. Aucun contenu fourni : tu utilises ton propre abonnement.'),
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
