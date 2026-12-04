import 'app_state.dart';
import 'models.dart';

/// Catégorie « Sport » du Direct : toutes les chaînes de sport du serveur, quelle que soit
/// leur catégorie d'origine, rangées françaises → portugaises → anglaises → espagnoles → autres.
/// Canal+ (la chaîne principale) est ajoutée en tête des françaises.
class Sports {
  static int _version = -1;
  static List<LiveChannel> _list = const [];

  static List<LiveChannel> of(AppState s) {
    if (_version == s.catalogVersion) return _list;
    _version = s.catalogVersion;
    final names = {for (final c in s.liveCats) c.id: c.name};
    return _list = sortSports(s.channels, names);
  }
}

const _accents = {
  'à': 'a', 'â': 'a', 'ä': 'a', 'á': 'a', 'ã': 'a',
  'ç': 'c', 'é': 'e', 'è': 'e', 'ê': 'e', 'ë': 'e',
  'î': 'i', 'ï': 'i', 'í': 'i',
  'ô': 'o', 'ö': 'o', 'ó': 'o', 'õ': 'o',
  'û': 'u', 'ü': 'u', 'ú': 'u', 'ñ': 'n', '’': "'",
};

String _fold(String raw) {
  final s = raw.toLowerCase();
  final b = StringBuffer();
  for (final r in s.runes) {
    final ch = String.fromCharCode(r);
    b.write(_accents[ch] ?? ch);
  }
  return b.toString();
}

final _sep = RegExp(r'[^a-z0-9]+');

final _sportRe = RegExp(
  r"sport|deporte|desporto|futbol|football|soccer|\bfoot\b|foot ?\+|golf ?\+|\bgolf\b|\bbein\b|\bdazn\b|"
  r"l ?' ?equipe|\blequipe\b|infosport|automoto|ligue ?1|premier league|laliga|la liga|teledeporte|"
  r"\bespn\b|\beleven\b|\bbenfica\b|\bbtv\b|porto canal|canal 11|a bola|\bgol\b|\bvamos\b|"
  r"\bnba\b|\bnfl\b|\bnhl\b|\bmlb\b|\bufc\b|\bwwe\b|\bf1\b|formula ?1|motogp|tennis|rugby|\bboxe\b|boxing|"
  r"\bfight|racing|\bmutv\b|lfc tv|arena sport|supersport|setanta|cyclisme",
);

// Codes de pays / langue écrits par les serveurs IPTV (« FR | », « |PT| », « UK: »…)
const _groups = <int, Set<String>>{
  0: {'fr', 'fra', 'france', 'french', 'francais', 'francaise', 'vf'},
  1: {'pt', 'por', 'prt', 'portugal', 'portuguese', 'portugues', 'portuguesa'},
  2: {'uk', 'gb', 'gbr', 'en', 'eng', 'england', 'english', 'us', 'usa', 'ie', 'irl', 'ireland', 'scotland'},
  3: {'es', 'esp', 'spain', 'espana', 'spanish', 'espanol', 'espanola'},
  4: {
    'ar', 'arab', 'arabic', 'de', 'ger', 'germany', 'deutsch', 'deutschland', 'it', 'ita', 'italy', 'italia',
    'nl', 'netherlands', 'pl', 'poland', 'polska', 'tr', 'turk', 'turkey', 'turkiye', 'br', 'brasil', 'brazil',
    'latino', 'latam', 'latin', 'mx', 'mexico', 'ru', 'russia', 'ro', 'romania', 'gr', 'greece', 'al', 'albania',
    'exyu', 'yu', 'se', 'sweden', 'dk', 'denmark', 'norway', 'fi', 'finland', 'belgium', 'belgique', 'ch',
    'swiss', 'ca', 'canada', 'afrique', 'africa', 'af', 'india', 'pk', 'hu', 'cz', 'sk', 'bg', 'hr',
    'rs', 'kurd', 'ir', 'persian', 'il', 'asia', 'cn', 'jp', 'kr', 'au', 'nz',
  },
};

const _flags = <String, int>{
  '🇫🇷': 0, '🇵🇹': 1, '🇬🇧': 2, '🇺🇸': 2, '🇮🇪': 2, '🇪🇸': 3,
};

final _rawSep = RegExp(r'[^A-Za-z0-9\u00C0-\u00FF]+');

int? _langFromText(String raw) {
  for (final t in raw.split(_rawSep)) {
    if (t.isEmpty) continue;
    // Codes courts (FR, PT, UK, IT…) : seulement écrits en majuscules, pour ne pas confondre
    // avec des mots ordinaires ; les noms de pays complets, eux, dans n'importe quelle casse.
    if (t.length <= 3 && t != t.toUpperCase()) continue;
    final key = _fold(t);
    for (final g in _groups.entries) {
      if (g.value.contains(key)) return g.key;
    }
  }
  for (final f in _flags.entries) {
    if (raw.contains(f.key)) return f.value;
  }
  return null;
}

// Chaînes reconnaissables même sans code pays
final _hints = <int, RegExp>{
  1: RegExp(r'sport ?tv|benfica|\bbtv\b|sporting tv|porto canal|canal 11|a bola|desporto'),
  2: RegExp(r'sky sports|tnt sports|bt sport|premier sports|\bespn\b|fox sports|nbc sports|cbs sports|racing tv|lfc tv|\bmutv\b|chelsea tv'),
  3: RegExp(r'movistar|\bm\+|laliga|la liga|teledeporte|deportes|\bgol\b|\bvamos\b|real madrid tv|barca tv'),
  0: RegExp(r"canal ?(\+|plus)|rmc sport|l ?' ?equipe|\blequipe\b|infosport|foot ?\+|golf ?\+|automoto|ligue ?1|\bbein\b|eurosport"),
};

/// Groupe de langue : 0 français, 1 portugais, 2 anglais, 3 espagnol, 4 autres.
int sportLang(String name, String category) {
  final n = _fold(name);
  final byName = _langFromText(name);
  if (byName != null) return byName;
  final byCat = _langFromText(category);
  if (byCat != null) return byCat;
  for (final h in _hints.entries) {
    if (h.value.hasMatch(n)) return h.key;
  }
  return 4;
}

bool isSportChannel(String name, String category) =>
    _sportRe.hasMatch(_fold(category)) || _sportRe.hasMatch(_fold(name));

final _canal = RegExp(r'canal ?(\+|plus)');
const _junk = {
  'hd', 'fhd', 'uhd', 'sd', 'hq', '4k', '8k', 'hevc', 'h265', 'h264', 'raw', 'backup', 'bk', 'vip', '1080p', '720p',
  '2160p', '1080', '720', '50fps', '60fps', 'fps', 'hdr', 'fr', 'fra', 'france', 'french', 'live', 'direct', 'tv',
};

bool _onlyJunk(String s) => s.split(_sep).where((t) => t.isNotEmpty).every(_junk.contains);

/// La chaîne Canal+ « normale » (pas Canal+ Cinéma, Séries, Kids, Afrique…), quelles que soient
/// les mentions de qualité ou de pays autour : « FR | CANAL+ FHD », « Canal Plus HD »…
bool isCanalPlus(String name) {
  final f = _fold(name);
  final m = _canal.firstMatch(f);
  if (m == null) return false;
  return _onlyJunk(f.substring(0, m.start)) && _onlyJunk(f.substring(m.end));
}

List<LiveChannel> sortSports(List<LiveChannel> channels, Map<String, String> categoryNames) {
  final catSport = <String, bool>{};
  final picked = <(int, int, int, LiveChannel)>[];
  for (var i = 0; i < channels.length; i++) {
    final c = channels[i];
    final cat = categoryNames[c.categoryId] ?? '';
    final inSportCat = catSport[c.categoryId] ??= _sportRe.hasMatch(_fold(cat));
    final canal = isCanalPlus(c.name);
    if (!inSportCat && !canal && !_sportRe.hasMatch(_fold(c.name))) continue;
    final lang = sportLang(c.name, cat);
    if (canal && lang != 0) continue; // Canal+ d'un autre pays : pas celle qu'on veut
    picked.add((lang, canal ? 0 : 1, i, c));
  }
  picked.sort((a, b) {
    final l = a.$1.compareTo(b.$1);
    if (l != 0) return l;
    final k = a.$2.compareTo(b.$2);
    return k != 0 ? k : a.$3.compareTo(b.$3);
  });
  return [for (final p in picked) p.$4];
}
