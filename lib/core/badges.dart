import 'package:flutter/material.dart';

import 'app_state.dart';
import 'models.dart';
import 'theme.dart';

/// Badge d'une affiche (texte + couleurs).
class Tag {
  final String text;
  final Color bg;
  final Color fg;
  const Tag(this.text, this.bg, this.fg);
}

final _q4k = RegExp(r'(\b4k\b|\buhd\b|2160p?)', caseSensitive: false);
final _hdr = RegExp(r'(\bhdr(10)?\b|dolby ?vision|\bdv\b)', caseSensitive: false);

int get _now => DateTime.now().millisecondsSinceEpoch ~/ 1000;
const _week = 7 * 24 * 3600;

Tag? _quality(String name) {
  if (_q4k.hasMatch(name)) return Tag('4K', C.badgeQuality, C.on(C.badgeQuality));
  if (_hdr.hasMatch(name)) return Tag('HDR', C.badgeQuality, C.on(C.badgeQuality));
  return null;
}

Tag? movieTag(Movie m) {
  if (!AppState.I.badges) return null;
  if (m.added > 0 && _now - m.added < _week) return Tag('NOUVEAU', C.badgeNew, C.on(C.badgeNew));
  return _quality(m.name);
}

Tag? seriesTag(Series x) {
  final s = AppState.I;
  if (!s.badges) return null;
  if (s.hasNewEpisodes(x)) return Tag('NOUVEL ÉPISODE', C.badgeEpisode, C.on(C.badgeEpisode));
  return _quality(x.name);
}
