import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'models.dart';
import 'xtream_api.dart';

/// User-Agents proposés dans les réglages. Certains serveurs refusent
/// les requêtes qui ne ressemblent pas à un lecteur IPTV connu.
const userAgentPresets = <String, String>{
  'VLC (recommandé)': 'VLC/3.0.20 LibVLC/3.0.20',
  'Lecteur IPTV': 'IPTVSmartersPlayer',
  'Navigateur': 'Mozilla/5.0 (Linux; Android 11) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0 Safari/537.36',
  'ExoPlayer': 'ExoPlayerLib/2.19.1',
};

class AppState extends ChangeNotifier {
  AppState._();
  static final AppState I = AppState._();

  late SharedPreferences _prefs;

  // Comptes
  List<Account> accounts = [];
  Account? current;
  AccountStatus? status;
  XtreamApi? api;

  // Réglages
  bool preferHls = false;
  String userAgent = userAgentPresets.values.first;
  String audioLang = ''; // langue audio préférée (ex: "fre", "fra", "fr")
  String audioTitle = ''; // titre de piste préféré (ex: "Français", "VFQ")
  String subtitleLang = ''; // '' = désactivés
  int bufferMb = 64;
  bool hwDecode = true; // décodage matériel (désactiver si image verte/noire)

  // Données perso (par compte)
  Set<String> favorites = {};
  Map<String, Map<String, dynamic>> progress = {};
  List<int> recentChannels = [];

  // Catalogue
  bool loading = false;
  String? loadError;
  List<XCategory> liveCats = [], vodCats = [], seriesCats = [];
  List<LiveChannel> channels = [];
  List<Movie> movies = [];
  List<Series> series = [];
  Map<int, LiveChannel> channelById = {};

  Future<void> init() async {
    _prefs = await SharedPreferences.getInstance();
    final raw = _prefs.getString('accounts');
    if (raw != null) {
      try {
        accounts = (jsonDecode(raw) as List).map((e) => Account.fromJson(Map<String, dynamic>.from(e))).toList();
      } catch (_) {}
    }
    preferHls = _prefs.getBool('preferHls') ?? false;
    userAgent = _prefs.getString('userAgent') ?? userAgent;
    audioLang = _prefs.getString('audioLang') ?? '';
    audioTitle = _prefs.getString('audioTitle') ?? '';
    subtitleLang = _prefs.getString('subtitleLang') ?? '';
    bufferMb = _prefs.getInt('bufferMb') ?? 64;
    hwDecode = _prefs.getBool('hwDecode') ?? true;
    final lastId = _prefs.getString('currentAccount');
    if (lastId != null) {
      for (final a in accounts) {
        if (a.id == lastId) current = a;
      }
    }
    if (current != null) _attach(current!);
  }

  String get _scope => current?.id ?? 'none';

  void _attach(Account a) {
    current = a;
    api = XtreamApi(a, userAgent: userAgent);
    favorites = (_prefs.getStringList('fav|$_scope') ?? []).toSet();
    recentChannels =
        (_prefs.getStringList('recent|$_scope') ?? []).map(int.tryParse).whereType<int>().toList();
    try {
      final p = _prefs.getString('progress|$_scope');
      progress = p == null
          ? {}
          : Map<String, dynamic>.from(jsonDecode(p)).map((k, v) => MapEntry(k, Map<String, dynamic>.from(v)));
    } catch (_) {
      progress = {};
    }
  }

  /// Vérifie les identifiants, enregistre le compte et le sélectionne.
  Future<void> login(Account a) async {
    final testApi = XtreamApi(a, userAgent: userAgent);
    status = await testApi.authenticate();
    accounts.removeWhere((x) => x.id == a.id);
    accounts.insert(0, a);
    await _prefs.setString('accounts', jsonEncode(accounts.map((e) => e.toJson()).toList()));
    await _prefs.setString('currentAccount', a.id);
    _attach(a);
    _clearCatalog();
    notifyListeners();
  }

  Future<void> removeAccount(Account a) async {
    accounts.removeWhere((x) => x.id == a.id);
    await _prefs.setString('accounts', jsonEncode(accounts.map((e) => e.toJson()).toList()));
    if (current?.id == a.id) await logout();
    notifyListeners();
  }

  Future<void> logout() async {
    current = null;
    api = null;
    status = null;
    await _prefs.remove('currentAccount');
    _clearCatalog();
    notifyListeners();
  }

  void _clearCatalog() {
    liveCats = [];
    vodCats = [];
    seriesCats = [];
    channels = [];
    movies = [];
    series = [];
    channelById = {};
    loadError = null;
  }

  bool get hasCatalog => channels.isNotEmpty || movies.isNotEmpty || series.isNotEmpty;

  Future<void> loadCatalog() async {
    final a = api;
    if (a == null || loading) return;
    loading = true;
    loadError = null;
    notifyListeners();
    try {
      status ??= await a.authenticate();
      // Tout en parallèle ; une section qui plante n'empêche pas les autres
      final results = await Future.wait([
        a.liveCategories().catchError((_) => <XCategory>[]),
        a.liveStreams().catchError((_) => <LiveChannel>[]),
        a.vodCategories().catchError((_) => <XCategory>[]),
        a.vodStreams().catchError((_) => <Movie>[]),
        a.seriesCategories().catchError((_) => <XCategory>[]),
        a.seriesList().catchError((_) => <Series>[]),
      ]);
      liveCats = results[0] as List<XCategory>;
      channels = results[1] as List<LiveChannel>;
      vodCats = results[2] as List<XCategory>;
      movies = results[3] as List<Movie>;
      seriesCats = results[4] as List<XCategory>;
      series = results[5] as List<Series>;
      channels.sort((x, y) => (x.num == 0 ? 1 << 30 : x.num).compareTo(y.num == 0 ? 1 << 30 : y.num));
      channelById = {for (final c in channels) c.id: c};
      if (!hasCatalog) loadError = "Le serveur n'a renvoyé aucun contenu.";
    } catch (e) {
      loadError = e.toString();
    }
    loading = false;
    notifyListeners();
  }

  // ---- Réglages ----
  Future<void> setPreferHls(bool v) async {
    preferHls = v;
    await _prefs.setBool('preferHls', v);
    notifyListeners();
  }

  Future<void> setUserAgent(String v) async {
    userAgent = v;
    api?.userAgent = v;
    await _prefs.setString('userAgent', v);
    notifyListeners();
  }

  Future<void> setAudioPref(String lang, String title) async {
    audioLang = lang;
    audioTitle = title;
    await _prefs.setString('audioLang', lang);
    await _prefs.setString('audioTitle', title);
    notifyListeners();
  }

  Future<void> setSubtitlePref(String lang) async {
    subtitleLang = lang;
    await _prefs.setString('subtitleLang', lang);
    notifyListeners();
  }

  Future<void> setHwDecode(bool v) async {
    hwDecode = v;
    await _prefs.setBool('hwDecode', v);
    notifyListeners();
  }

  Future<void> setBufferMb(int v) async {
    bufferMb = v;
    await _prefs.setInt('bufferMb', v);
    notifyListeners();
  }

  // ---- Favoris ----
  bool isFav(String key) => favorites.contains(key);

  Future<void> toggleFav(String key) async {
    if (!favorites.remove(key)) favorites.add(key);
    await _prefs.setStringList('fav|$_scope', favorites.toList());
    notifyListeners();
  }

  // ---- Chaînes récentes ----
  Future<void> pushRecentChannel(int id) async {
    recentChannels.remove(id);
    recentChannels.insert(0, id);
    if (recentChannels.length > 20) recentChannels = recentChannels.sublist(0, 20);
    await _prefs.setStringList('recent|$_scope', recentChannels.map((e) => '$e').toList());
  }

  // ---- Reprise de lecture ----
  Map<String, dynamic>? progressFor(String key) => progress[key];

  /// [notify] = false pendant la lecture (évite de reconstruire les écrans
  /// cachés derrière le lecteur toutes les 10 s).
  Future<void> saveProgress(String key, Duration pos, Duration dur, Map<String, dynamic> meta,
      {bool notify = true}) async {
    if (dur.inSeconds < 60) return;
    final ratio = pos.inMilliseconds / dur.inMilliseconds;
    if (ratio > 0.95) {
      // Terminé : on garde une trace "vu" mais plus dans "continuer"
      progress[key] = {...meta, 'pos': 0, 'dur': dur.inSeconds, 'done': true, 'at': DateTime.now().millisecondsSinceEpoch};
    } else if (pos.inSeconds > 20) {
      progress[key] = {
        ...meta,
        'pos': pos.inSeconds,
        'dur': dur.inSeconds,
        'done': false,
        'at': DateTime.now().millisecondsSinceEpoch,
      };
    } else {
      return;
    }
    // On limite la taille
    if (progress.length > 400) {
      final sorted = progress.entries.toList()..sort((a, b) => asInt(a.value['at']).compareTo(asInt(b.value['at'])));
      for (final e in sorted.take(progress.length - 400)) {
        progress.remove(e.key);
      }
    }
    await _prefs.setString('progress|$_scope', jsonEncode(progress));
    if (notify) notifyListeners();
  }

  Future<void> removeProgress(String key) async {
    progress.remove(key);
    await _prefs.setString('progress|$_scope', jsonEncode(progress));
    notifyListeners();
  }

  List<MapEntry<String, Map<String, dynamic>>> get continueWatching {
    final list = progress.entries.where((e) => e.value['done'] != true && asInt(e.value['pos']) > 0).toList()
      ..sort((a, b) => asInt(b.value['at']).compareTo(asInt(a.value['at'])));
    // Une seule entrée par série (le dernier épisode vu)
    final seen = <String>{};
    final out = <MapEntry<String, Map<String, dynamic>>>[];
    for (final e in list) {
      final group = e.value['seriesId'] != null ? 'series:${e.value['seriesId']}' : e.key;
      if (seen.add(group)) out.add(e);
    }
    return out.take(20).toList();
  }
}
