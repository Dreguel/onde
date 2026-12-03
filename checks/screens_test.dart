// ignore_for_file: invalid_use_of_visible_for_testing_member, invalid_use_of_protected_member
// Tests automatiques : chaque écran est affiché à plusieurs tailles d'appareil
// (petit iPhone, grand téléphone, paysage, tablette, Fire TV, TV 4K).
// Un texte qui déborde, une erreur d'affichage ou un plantage = test en échec.
//
// Lancer : flutter test checks/

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:onde/core/app_state.dart';
import 'package:onde/core/models.dart';
import 'package:onde/core/theme.dart';
import 'package:onde/core/xtream_api.dart';
import 'package:onde/main.dart';
import 'package:onde/screens/catalog_screen.dart';
import 'package:onde/screens/details_screens.dart';
import 'package:onde/screens/home_screen.dart';
import 'package:onde/screens/live_screen.dart';
import 'package:onde/screens/login_screen.dart';
import 'package:onde/screens/profiles_screen.dart';
import 'package:onde/screens/search_screen.dart';
import 'package:onde/screens/settings_screen.dart';
import 'package:onde/widgets/common.dart';
import 'package:shared_preferences/shared_preferences.dart';

class Device {
  final String name;
  final double w, h, dpr;
  const Device(this.name, this.w, this.h, this.dpr);
  bool get tv => w >= 900;
}

const devices = [
  Device('iPhone SE', 320, 568, 2),
  Device('iPhone 15', 393, 852, 3),
  Device('Android paysage', 852, 393, 2.75),
  Device('iPad', 820, 1180, 2),
  Device('iPad paysage', 1180, 820, 2),
  Device('Fire TV 1080p', 960, 540, 2),
  Device('TV 4K', 1920, 1080, 2),
];

const longTitle = 'Le Seigneur des Anneaux : La Communauté de l\'Anneau (Version Longue Intégrale) 4K HDR MULTI';

class FakeApi extends XtreamApi {
  FakeApi(Account a) : super(a, userAgent: 'test');

  @override
  Future<AccountStatus> authenticate() async => AccountStatus('Active', DateTime(2027, 6, 1), 1, 2);

  @override
  Future<MovieInfo> movieInfo(int id) async => MovieInfo(
        plot: 'Un résumé assez long pour tester le retour à la ligne. ' * 6,
        genre: 'Aventure, Fantastique, Action, Drame',
        cast: 'Acteur Numéro Un, Actrice Numéro Deux, Acteur Trois, Actrice Quatre, Acteur Cinq',
        director: 'Une Réalisatrice',
        releaseDate: '2001-12-19',
        duration: '03:48:00',
        backdrop: '',
        poster: '',
        rating: 8.8,
        trailer: '',
      );

  @override
  Future<SeriesInfo> seriesInfo(int id) async => SeriesInfo(
        plot: 'Une série avec un résumé plutôt long pour vérifier la mise en page. ' * 4,
        cast: 'Plein de monde, vraiment beaucoup de monde dans cette série',
        genre: 'Drame, Thriller',
        backdrop: '',
        releaseDate: '2019',
        seasons: {
          for (var s = 1; s <= 3; s++)
            s: [
              for (var e = 1; e <= 8; e++)
                Episode(
                  id: '$id$s$e',
                  season: s,
                  number: e,
                  title: e == 2 ? 'Ma Série - S0${s}E0$e - $longTitle' : 'Épisode $e',
                  extension: 'mkv',
                  plot: 'Résumé de l\'épisode $e. ' * 5,
                  image: '',
                  durationSecs: 2700,
                ),
            ],
        },
      );

  @override
  Future<List<EpgEntry>> shortEpg(int streamId, {int limit = 4}) async {
    final now = DateTime.now();
    return [
      EpgEntry('Journal de 20 heures avec un titre vraiment très long', 'Description du programme ' * 5,
          now.subtract(const Duration(minutes: 20)), now.add(const Duration(minutes: 25))),
      EpgEntry('Film du soir', '', now.add(const Duration(minutes: 25)), now.add(const Duration(hours: 2))),
    ];
  }
}

/// Vraie police de l'appli (Inter) : les mesures de texte sont celles des appareils.
Future<void> loadFonts() async {
  Future<ByteData> f(String p) async => ByteData.sublistView(File(p).readAsBytesSync());
  for (final family in ['Inter', 'Roboto']) {
    final loader = FontLoader(family);
    for (final w in ['Regular', 'Medium', 'SemiBold', 'Bold', 'ExtraBold', 'Black']) {
      loader.addFont(f('assets/fonts/Inter-$w.ttf'));
    }
    await loader.load();
  }
}

void setupCatalog() {
  final account = Account(name: 'Mon IPTV', server: 'http://exemple.com:8080', username: 'user', password: 'pass');
  final liveCats = [
    XCategory('1', 'FRANCE | Généralistes'),
    XCategory('2', 'SPORTS | beIN, Canal+, RMC Sport et autres'),
    XCategory('3', 'XXX Adultes'),
  ];
  final live = [
    for (var i = 1; i <= 60; i++)
      LiveChannel(
        id: i,
        name: i == 3 ? 'FR | $longTitle' : 'FR | Chaîne $i HD',
        logo: '',
        categoryId: '${(i % 3) + 1}',
        epgId: '',
        num: i,
        hasArchive: false,
      ),
  ];
  final vodCats = [for (var i = 1; i <= 25; i++) XCategory('v$i', i == 2 ? 'FILMS | $longTitle' : 'Films catégorie $i')];
  final movies = [
    for (var i = 1; i <= 160; i++)
      Movie(
        id: 1000 + i,
        name: i % 7 == 0 ? longTitle : 'Film numéro $i',
        poster: '',
        categoryId: 'v${(i % 25) + 1}',
        rating: (i % 10).toDouble(),
        extension: 'mkv',
        added: i,
      ),
  ];
  final seriesCats = [for (var i = 1; i <= 8; i++) XCategory('s$i', 'Séries $i')];
  final series = [
    for (var i = 1; i <= 50; i++)
      Series(
        id: 5000 + i,
        name: i % 5 == 0 ? longTitle : 'Série $i',
        poster: '',
        categoryId: 's${(i % 8) + 1}',
        rating: 7.5,
        plot: 'Résumé',
        genre: 'Drame',
        year: '2020',
        backdrop: i % 2 == 0 ? 'http://exemple.com/b.jpg' : '',
        lastModified: i,
      ),
  ];
  AppState.I.profiles = [Profile(id: 'p0', name: 'Moi')];
  AppState.I.profile = AppState.I.profiles.first;
  AppState.I.profileChosen = true;
  AppState.I.debugSetup(
    account: account,
    fakeApi: FakeApi(account),
    liveCats: liveCats,
    live: live,
    vodCats: vodCats,
    movies: movies,
    seriesCats: seriesCats,
    series: series,
  );
  // Un peu de « Continuer à regarder », de favoris et de vus
  final s = AppState.I;
  s.progress['movie:1007'] = {
    'type': 'movie', 'id': 1007, 'ext': 'mkv', 'title': longTitle, 'image': '', 'pos': 1200, 'dur': 7000,
    'done': false, 'at': 2,
  };
  s.progress['ep:500212'] = {
    'type': 'episode', 'seriesId': 5001, 'title': 'Série 1', 'image': '', 'sub': 'S1 · É2  $longTitle',
    'epId': '500212', 'pos': 600, 'dur': 2700, 'done': false, 'at': 3,
  };
  s.progress['movie:1003'] = {'pos': 0, 'dur': 5000, 'done': true, 'at': 1};
  s.favorites.addAll({'movie:1001', 'series:5002', 'live:1', 'live:4'});
}

Future<void> setDevice(WidgetTester tester, Device d) async {
  tester.view.physicalSize = Size(d.w * d.dpr, d.h * d.dpr);
  tester.view.devicePixelRatio = d.dpr;
  addTearDown(tester.view.reset);
}

Future<void> settle(WidgetTester tester, [int steps = 6]) async {
  for (var i = 0; i < steps; i++) {
    await tester.pump(const Duration(milliseconds: 300));
  }
}

Future<void> pumpScreen(WidgetTester tester, Widget screen) async {
  await tester.pumpWidget(MaterialApp(
    theme: buildTheme(),
    shortcuts: tvShortcuts,
    home: Scaffold(body: screen),
  ));
  await settle(tester);
}

void main() {
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    NetImage.offline = true;
    await loadFonts();
    await AppState.I.init();
  });

  // Chaque test repart du même catalogue (les tests peuvent modifier favoris / progression)
  setUp(setupCatalog);

  test('le filtre adulte masque la catégorie XXX', () {
    expect(AppState.I.liveCats.any((c) => c.name.contains('XXX')), isFalse);
    expect(AppState.I.channels.any((c) => c.categoryId == '3'), isFalse);
  });

  for (final d in devices) {
    group(d.name, () {
      testWidgets('connexion', (tester) async {
        await setDevice(tester, d);
        await pumpScreen(tester, const LoginScreen());
        // Aucun compte enregistré => formulaire de connexion
        expect(find.text('Se connecter'), findsOneWidget);
        expect(find.byType(TextField), findsNWidgets(4));
      });

      testWidgets('accueil', (tester) async {
        await setDevice(tester, d);
        await pumpScreen(tester, const HomeScreen());
        expect(find.text('Continuer à regarder'), findsOneWidget);
      });

      testWidgets('direct', (tester) async {
        await setDevice(tester, d);
        await pumpScreen(tester, const LiveScreen());
        expect(find.textContaining('Chaîne'), findsWidgets);
      });

      testWidgets('films + choix de catégorie', (tester) async {
        await setDevice(tester, d);
        await pumpScreen(tester, const CatalogScreen(kind: CatalogKind.movies));
        if (!d.tv) {
          await tester.tap(find.byType(CategoryButton).first);
          await settle(tester);
          // Le filtre de la liste des catégories
          await tester.enterText(find.descendant(of: find.byType(BottomSheet), matching: find.byType(TextField)), 'gorie 5');
          await settle(tester, 2);
          await tester.tap(find.text('Films catégorie 5').last);
          await settle(tester);
          expect(find.text('Films catégorie 5'), findsOneWidget);
        }
      });

      testWidgets('séries', (tester) async {
        await setDevice(tester, d);
        await pumpScreen(tester, const CatalogScreen(kind: CatalogKind.series));
      });

      testWidgets('recherche', (tester) async {
        await setDevice(tester, d);
        await pumpScreen(tester, const SearchScreen());
        await tester.enterText(find.byType(TextField), 'film');
        await tester.testTextInput.receiveAction(TextInputAction.search);
        await settle(tester);
        expect(find.textContaining('Films ('), findsOneWidget);
      });

      testWidgets('réglages', (tester) async {
        await setDevice(tester, d);
        await pumpScreen(tester, const SettingsScreen());
      });

      testWidgets('fiche film', (tester) async {
        await setDevice(tester, d);
        await pumpScreen(tester, MovieDetailScreen(movie: AppState.I.movies.firstWhere((m) => m.id == 1007)));
        expect(find.text('Reprendre'), findsOneWidget);
      });

      testWidgets('fiche série + choix de saison', (tester) async {
        await setDevice(tester, d);
        await pumpScreen(tester, SeriesDetailScreen(series: AppState.I.series.firstWhere((x) => x.id == 5001)));
        await tester.scrollUntilVisible(find.byType(CategoryButton), 250,
            scrollable: find.byType(Scrollable).first);
        await settle(tester, 2);
        expect(find.text('Saison 1'), findsWidgets);
        await tester.tap(find.byType(CategoryButton).first);
        await settle(tester);
        await tester.ensureVisible(find.text('Saison 3').last);
        await settle(tester, 2);
        await tester.tap(find.text('Saison 3').last);
        await settle(tester);
        expect(find.text('Saison 3', skipOffstage: false), findsOneWidget);
      });

      testWidgets('profils : création + « Qui regarde ? »', (tester) async {
        await setDevice(tester, d);
        await pumpScreen(tester, const ProfilesScreen());
        expect(find.text('Qui regarde ?'), findsOneWidget);
        await tester.tap(find.text('Ajouter'));
        await settle(tester);
        await tester.enterText(find.byType(TextField), 'Léa');
        await tester.tap(find.text('Profil enfant'));
        await settle(tester, 2);
        await tester.tap(find.text('Enregistrer'));
        await settle(tester);
        expect(find.text('Léa'), findsOneWidget);
        expect(AppState.I.profiles.length, 2);
        await tester.tap(find.text('Léa'));
        await settle(tester);
        expect(AppState.I.profile.name, 'Léa');
        expect(AppState.I.continueWatching, isEmpty); // nouveau profil = historique vide
      });

      testWidgets('« Gérer » Continuer à regarder', (tester) async {
        await setDevice(tester, d);
        await pumpScreen(tester, const HomeScreen());
        final manage = find.text('Gérer');
        await tester.ensureVisible(manage);
        await settle(tester, 2);
        await tester.tap(manage);
        await settle(tester);
        await tester.tap(find.text(longTitle).last);
        await settle(tester);
        final remove = find.textContaining('Retirer de « Continuer', skipOffstage: false);
        await tester.ensureVisible(remove);
        await settle(tester, 2);
        await tester.tap(remove);
        await settle(tester);
        expect(AppState.I.progressFor('movie:1007'), isNull);
      });

      if (d.tv) {
        testWidgets('télécommande : OK maintenu = menu', (tester) async {
          await setDevice(tester, d);
          await pumpScreen(tester, const CatalogScreen(kind: CatalogKind.movies));
          // Va sur la grille et maintient OK sur une affiche
          await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
          await tester.pump(const Duration(milliseconds: 300));
          await tester.sendKeyDownEvent(LogicalKeyboardKey.select);
          await tester.pump(const Duration(milliseconds: 800));
          await tester.sendKeyUpEvent(LogicalKeyboardKey.select);
          await settle(tester);
          expect(find.text('Infos', skipOffstage: false), findsOneWidget);
        });
      }

      testWidgets('appli complète + navigation', (tester) async {
        await setDevice(tester, d);
        await tester.pumpWidget(const UtopiaApp());
        await settle(tester);
        if (d.tv) {
          // Navigation à la télécommande : flèches + OK + retour
          for (final k in [
            LogicalKeyboardKey.arrowDown,
            LogicalKeyboardKey.arrowDown,
            LogicalKeyboardKey.arrowRight,
            LogicalKeyboardKey.arrowRight,
            LogicalKeyboardKey.arrowDown,
            LogicalKeyboardKey.arrowRight,
          ]) {
            await tester.sendKeyEvent(k);
            await tester.pump(const Duration(milliseconds: 250));
          }
          for (final label in ['Direct', 'Films', 'Séries', 'Recherche', 'Réglages', 'Accueil']) {
            await tester.tap(find.text(label).first);
            await settle(tester, 4);
          }
        } else {
          for (final label in ['Direct', 'Films', 'Séries', 'Accueil']) {
            await tester.tap(find.text(label).last);
            await settle(tester, 4);
          }
          // Menu d'options par appui long sur une vignette « Continuer à regarder »
          final card = find.text('S1 · É2  $longTitle');
          await tester.ensureVisible(card);
          // La barre du haut est transparente sur l'accueil : on redescend un peu
          await tester.drag(find.byType(Scrollable).first, const Offset(0, 220));
          await settle(tester, 2);
          await tester.longPress(card);
          await settle(tester);
          expect(find.textContaining('Retirer de « Continuer', skipOffstage: false), findsOneWidget);
          final seen = find.text('Marquer comme vu', skipOffstage: false);
          await tester.ensureVisible(seen);
          await settle(tester, 2);
          await tester.tap(seen);
          await settle(tester);
          // Recherche et réglages depuis la barre du haut
          await tester.tap(find.byTooltip('Recherche'));
          await settle(tester);
          await tester.binding.handlePopRoute();
          await settle(tester);
          await tester.tap(find.byTooltip('Réglages'));
          await settle(tester);
          await tester.binding.handlePopRoute();
          await settle(tester);
        }
      });
    });
  }
}
