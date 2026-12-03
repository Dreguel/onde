import 'package:media_kit/media_kit.dart';

const _langNames = <String, String>{
  'fr': 'Français', 'fre': 'Français', 'fra': 'Français', 'fr-ca': 'Français (Canada)', 'fr-fr': 'Français (France)',
  'en': 'Anglais', 'eng': 'Anglais',
  'es': 'Espagnol', 'spa': 'Espagnol',
  'pt': 'Portugais', 'por': 'Portugais',
  'de': 'Allemand', 'ger': 'Allemand', 'deu': 'Allemand',
  'it': 'Italien', 'ita': 'Italien',
  'ar': 'Arabe', 'ara': 'Arabe',
  'ja': 'Japonais', 'jpn': 'Japonais',
  'ko': 'Coréen', 'kor': 'Coréen',
  'zh': 'Chinois', 'chi': 'Chinois', 'zho': 'Chinois',
  'nl': 'Néerlandais', 'dut': 'Néerlandais', 'nld': 'Néerlandais',
  'tr': 'Turc', 'tur': 'Turc',
  'ru': 'Russe', 'rus': 'Russe',
  'pl': 'Polonais', 'pol': 'Polonais',
};

String langName(String? code) {
  if (code == null || code.isEmpty || code == 'und') return '';
  return _langNames[code.toLowerCase()] ?? code.toUpperCase();
}

String audioLabel(AudioTrack t, int i) {
  final lang = langName(t.language);
  final title = (t.title ?? '').trim();
  if (lang.isNotEmpty && title.isNotEmpty && title.toLowerCase() != lang.toLowerCase()) return '$lang · $title';
  if (lang.isNotEmpty) return lang;
  if (title.isNotEmpty) return title;
  return 'Piste ${i + 1}';
}

String subtitleLabel(SubtitleTrack t, int i) {
  final lang = langName(t.language);
  final title = (t.title ?? '').trim();
  if (lang.isNotEmpty && title.isNotEmpty && title.toLowerCase() != lang.toLowerCase()) return '$lang · $title';
  if (lang.isNotEmpty) return lang;
  if (title.isNotEmpty) return title;
  return 'Sous-titres ${i + 1}';
}

List<AudioTrack> realAudio(Tracks t) => t.audio.where((a) => a.id != 'auto' && a.id != 'no').toList();
List<SubtitleTrack> realSubs(Tracks t) => t.subtitle.where((s) => s.id != 'auto' && s.id != 'no').toList();
