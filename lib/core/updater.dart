import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;

import 'theme.dart';

/// Numéro de build injecté par GitHub Actions (--dart-define=BUILD_NUMBER=...).
const int kBuild = int.fromEnvironment('BUILD_NUMBER', defaultValue: 0);
const String kVersionUrl = 'https://github.com/Dreguel/onde/releases/latest/download/version.json';

class UpdateInfo {
  final int build;
  final String apkUrl;
  final String notes;
  UpdateInfo(this.build, this.apkUrl, this.notes);
}

class Updater {
  static const _ch = MethodChannel('onde/update');
  static bool _checkedThisLaunch = false;

  static bool get supported => !kIsWeb && Platform.isAndroid;

  /// Renvoie la mise à jour disponible, ou null si on est à jour.
  static Future<UpdateInfo?> check() async {
    if (!supported) return null;
    try {
      final url = '$kVersionUrl?t=${DateTime.now().millisecondsSinceEpoch}';
      final res = await http.get(Uri.parse(url)).timeout(const Duration(seconds: 15));
      if (res.statusCode != 200) return null;
      final j = jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
      final build = (j['build'] as num?)?.toInt() ?? 0;
      final apk = (j['apk'] as String?) ?? '';
      if (build > kBuild && apk.isNotEmpty) {
        return UpdateInfo(build, apk, (j['notes'] as String?) ?? '');
      }
    } catch (e) {
      debugPrint('[UTOPIA] vérification de mise à jour impossible : $e');
    }
    return null;
  }

  /// Vérifie une fois par lancement et propose la mise à jour.
  static Future<void> checkOnLaunch(BuildContext context) async {
    if (_checkedThisLaunch || !supported) return;
    _checkedThisLaunch = true;
    final info = await check();
    if (info != null && context.mounted) await offer(context, info);
  }

  static Future<void> offer(BuildContext context, UpdateInfo info) async {
    final go = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Nouvelle version disponible'),
        content: Text(
          'Version 1.0.${info.build} (tu as la 1.0.$kBuild).'
          '${info.notes.isNotEmpty ? '\n\n${info.notes}' : ''}',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Plus tard')),
          FilledButton(
            autofocus: true,
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Mettre à jour'),
          ),
        ],
      ),
    );
    if (go == true && context.mounted) {
      await showDialog(
        context: context,
        barrierDismissible: false,
        builder: (_) => _DownloadDialog(info: info),
      );
    }
  }

  static Future<void> install(String path) => _ch.invokeMethod('install', {'path': path});
  static Future<String> cacheDir() async => (await _ch.invokeMethod<String>('cacheDir')) ?? '';
}

class _DownloadDialog extends StatefulWidget {
  final UpdateInfo info;
  const _DownloadDialog({required this.info});

  @override
  State<_DownloadDialog> createState() => _DownloadDialogState();
}

class _DownloadDialogState extends State<_DownloadDialog> {
  double? progress;
  String status = 'Téléchargement…';
  String? error;
  http.Client? _client;

  @override
  void initState() {
    super.initState();
    _run();
  }

  @override
  void dispose() {
    _client?.close();
    super.dispose();
  }

  Future<void> _run() async {
    setState(() {
      error = null;
      progress = null;
      status = 'Téléchargement…';
    });
    try {
      final dir = await Updater.cacheDir();
      final file = File('$dir/utopia-update.apk');
      if (await file.exists()) await file.delete();
      _client = http.Client();
      final res = await _client!.send(http.Request('GET', Uri.parse(widget.info.apkUrl)));
      if (res.statusCode != 200) throw 'erreur ${res.statusCode}';
      final total = res.contentLength ?? 0;
      var received = 0;
      final sink = file.openWrite();
      await for (final chunk in res.stream) {
        sink.add(chunk);
        received += chunk.length;
        if (total > 0 && mounted) setState(() => progress = received / total);
      }
      await sink.close();
      if (!mounted) return;
      setState(() {
        progress = 1;
        status = "Installation… Confirme sur l'écran d'Android.";
      });
      await Updater.install(file.path);
    } catch (e) {
      if (mounted) setState(() => error = '$e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Mise à jour'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (error == null) ...[
            Text(status),
            const SizedBox(height: 14),
            LinearProgressIndicator(value: progress, color: C.accent),
            if (progress != null && progress! < 1)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text('${(progress! * 100).round()} %', style: const TextStyle(color: C.muted)),
              ),
            if (progress == 1)
              const Padding(
                padding: EdgeInsets.only(top: 12),
                child: Text(
                  "Si Android bloque l'installation, autorise UTOPIA à installer des applis inconnues "
                  "(Fire TV : Paramètres › Ma Fire TV › Options pour les développeurs › Installer des applis inconnues).",
                  style: TextStyle(color: C.muted, fontSize: 12),
                ),
              ),
          ] else
            Text('Échec : $error', style: const TextStyle(color: C.danger)),
        ],
      ),
      actions: [
        if (error != null) TextButton(onPressed: _run, child: const Text('Réessayer')),
        TextButton(
          autofocus: true,
          onPressed: () => Navigator.of(context).pop(),
          child: Text(progress == 1 || error != null ? 'Fermer' : 'Annuler'),
        ),
      ],
    );
  }
}
