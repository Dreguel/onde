// Captures d'écran (téléphone + TV) générées pendant la compilation, pour vérifier le design.
// Lancer : flutter test shots/shots_test.dart --update-goldens  → images dans shots/out/
// ignore_for_file: invalid_use_of_visible_for_testing_member

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:onde/core/app_state.dart';
import 'package:onde/core/theme.dart';
import 'package:onde/main.dart';
import 'package:onde/screens/catalog_screen.dart';
import 'package:onde/screens/details_screens.dart';
import 'package:onde/screens/live_screen.dart';
import 'package:onde/screens/profiles_screen.dart';
import 'package:onde/screens/settings_screen.dart';
import 'package:onde/widgets/common.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../checks/fake_data.dart';

final _images = <String>[
  for (var i = 0; i < 8; i++) 'shots/img/poster_$i.jpg',
  for (var i = 0; i < 6; i++) 'shots/img/backdrop_$i.jpg',
  for (var i = 0; i < 8; i++) 'shots/img/logo_$i.png',
];

/// Images décodées une fois (hors du temps simulé des tests), puis servies instantanément.
final _decoded = <String, ui.Image>{};

class _Preloaded extends ImageProvider<_Preloaded> {
  final String path;
  const _Preloaded(this.path);

  @override
  Future<_Preloaded> obtainKey(ImageConfiguration configuration) => SynchronousFuture(this);

  @override
  ImageStreamCompleter loadImage(_Preloaded key, ImageDecoderCallback decode) {
    final img = _decoded[path];
    if (img == null) throw StateError('image manquante : $path');
    return OneFrameImageStreamCompleter(SynchronousFuture(ImageInfo(image: img.clone())));
  }

  @override
  bool operator ==(Object other) => other is _Preloaded && other.path == path;

  @override
  int get hashCode => path.hashCode;
}

ImageProvider _resolve(String url) {
  final u = Uri.parse(url);
  final kind = u.host; // poster / backdrop / logo
  final n = u.pathSegments.isEmpty ? '0' : u.pathSegments.first;
  final ext = kind == 'logo' ? 'png' : 'jpg';
  return _Preloaded('shots/img/${kind}_$n.$ext');
}

Future<void> _precache(WidgetTester tester) async {
  for (var i = 0; i < 4; i++) {
    await tester.pump(const Duration(milliseconds: 250));
  }
}

const phone = Device('phone', 393, 852, 2);
const tv = Device('tv', 960, 540, 2);

Future<void> _shot(WidgetTester tester, Device d, String name, Widget? screen,
    {Future<void> Function()? before}) async {
  tester.view.physicalSize = Size(d.w * d.dpr, d.h * d.dpr);
  tester.view.devicePixelRatio = d.dpr;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(screen == null
      ? const UtopiaApp()
      : MaterialApp(theme: buildTheme(), debugShowCheckedModeBanner: false, shortcuts: tvShortcuts, home: Scaffold(body: screen)));
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 300));
  }
  await _precache(tester);
  if (before != null) await before();
  await _precache(tester);
  await expectLater(find.byType(MaterialApp).first, matchesGoldenFile('out/${d.name}_$name.png'));
}

void main() {
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    for (final p in _images) {
      final codec = await ui.instantiateImageCodec(File(p).readAsBytesSync());
      _decoded[p] = (await codec.getNextFrame()).image;
    }
    NetImage.resolver = _resolve;
    await loadFonts();
    await AppState.I.init();
  });
  setUp(setupCatalog);

  Future<void> keys(WidgetTester t, List<LogicalKeyboardKey> ks) async {
    for (final k in ks) {
      await t.sendKeyEvent(k);
      await t.pump(const Duration(milliseconds: 350));
    }
  }

  testWidgets(timeout: const Timeout(Duration(seconds: 90)), 'TV accueil', (t) => _shot(t, tv, '1_accueil', null,
      before: () => keys(t, [LogicalKeyboardKey.arrowDown, LogicalKeyboardKey.arrowRight])));
  testWidgets(timeout: const Timeout(Duration(seconds: 90)), 'TV menu ouvert', (t) => _shot(t, tv, '2_menu', null,
      before: () => keys(t, [LogicalKeyboardKey.arrowLeft, LogicalKeyboardKey.arrowLeft, LogicalKeyboardKey.arrowLeft])));
  testWidgets(timeout: const Timeout(Duration(seconds: 90)), 'TV direct', (t) => _shot(t, tv, '3_direct', const LiveScreen()));
  testWidgets(timeout: const Timeout(Duration(seconds: 90)), 'TV films', (t) => _shot(t, tv, '4_films', const CatalogScreen(kind: CatalogKind.movies)));
  testWidgets(timeout: const Timeout(Duration(seconds: 90)), 'TV série', (t) => _shot(t, tv, '5_serie',
      SeriesDetailScreen(series: AppState.I.series.firstWhere((x) => x.id == 5002))));
  testWidgets(timeout: const Timeout(Duration(seconds: 90)), 'TV film', (t) => _shot(t, tv, '6_film',
      MovieDetailScreen(movie: AppState.I.movies.firstWhere((m) => m.id == 1007))));
  testWidgets(timeout: const Timeout(Duration(seconds: 90)), 'TV profils', (t) async {
    await AppState.I.addProfile('Léa', 1, true);
    await AppState.I.addProfile('Papa', 3, false);
    await _shot(t, tv, '7_profils', const ProfilesScreen());
  });

  testWidgets(timeout: const Timeout(Duration(seconds: 90)), 'Téléphone accueil', (t) => _shot(t, phone, '1_accueil', null));
  testWidgets(timeout: const Timeout(Duration(seconds: 90)), 'Téléphone accueil (bas)', (t) => _shot(t, phone, '2_accueil_bas', null, before: () async {
        await t.drag(find.byType(Scrollable).first, const Offset(0, -600));
        await t.pump(const Duration(milliseconds: 500));
      }));
  testWidgets(timeout: const Timeout(Duration(seconds: 90)), 'Téléphone direct', (t) => _shot(t, phone, '3_direct', null, before: () async {
        await t.tap(find.text('Direct').last);
        await t.pump(const Duration(milliseconds: 500));
      }));
  testWidgets(timeout: const Timeout(Duration(seconds: 90)), 'Téléphone films', (t) => _shot(t, phone, '4_films', null, before: () async {
        await t.tap(find.text('Films').last);
        await t.pump(const Duration(milliseconds: 500));
      }));
  testWidgets(timeout: const Timeout(Duration(seconds: 90)), 'Téléphone série', (t) => _shot(t, phone, '5_serie',
      SeriesDetailScreen(series: AppState.I.series.firstWhere((x) => x.id == 5002))));
  testWidgets(timeout: const Timeout(Duration(seconds: 90)), 'Téléphone film', (t) => _shot(t, phone, '6_film',
      MovieDetailScreen(movie: AppState.I.movies.firstWhere((m) => m.id == 1007))));
  testWidgets(timeout: const Timeout(Duration(seconds: 90)), 'Téléphone réglages', (t) => _shot(t, phone, '7_reglages', const SettingsScreen()));
}
