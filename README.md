# UTOPIA

Lecteur IPTV (Xtream Codes) pour **Android TV, Fire TV, téléphones Android et iPhone/iPad**.
Aucun contenu fourni : tu te connectes avec ton propre abonnement (URL du serveur, identifiant, mot de passe).

## Télécharger

- **Fire TV / Android TV** : dans l'appli *Downloader*, tape
  `https://github.com/Dreguel/utopia/releases/latest/download/UTOPIA.apk`
- **Téléphone Android** : ouvre ce même lien dans le navigateur.
- **iPhone / iPad** : télécharge `UTOPIA.ipa` dans la [dernière release](https://github.com/Dreguel/utopia/releases/latest) et installe-le avec Sideloadly ou AltStore.

Une fois installée, l'appli Android se met à jour toute seule (elle propose la nouvelle version au démarrage).

## Ce qu'il y a dedans

- Lecteur basé sur mpv : TS, HLS, MKV, HEVC/H.265, AC3/EAC3, sous-titres intégrés.
- Reconnexion automatique quand un flux coupe, bascule TS ↔ HLS si un format bloque.
- Contrôles façon Netflix/YouTube : double-tap ±10 s, barre de progression, pincer pour zoomer,
  pistes audio et sous-titres mémorisées, format d'image (original, remplir, étirer, 16:9, 4:3), vitesse,
  épisode suivant automatique.
- **Chromecast** (Android, iPhone) et **AirPlay** (iPhone/iPad).
- Télécommande : ←/→ avancer/reculer (maintenir = plus vite), ↑/↓ zapper, ← liste des chaînes,
  OK maintenu ou ☰ = menu d'options.
- Reprise de lecture, « Continuer à regarder » (avec retrait), favoris, « Marquer comme vu »,
  guide des programmes, recherche globale avec historique, plusieurs comptes.
- Catalogue gardé en cache : ouverture instantanée, mise à jour en arrière-plan.
- Filtre des catégories adultes, choix de l'icône de l'appli, journal des erreurs.

## Vérifications automatiques

À chaque modification, GitHub Actions :
1. affiche tous les écrans à 7 tailles d'appareil (petit iPhone → TV 4K) et simule la navigation
   à la télécommande (`checks/screens_test.dart`) : un débordement ou une erreur bloque la publication ;
2. compile l'APK (Android/Fire TV) et l'IPA (iPhone/iPad) et les publie dans la release `latest`.

## Structure

- `lib/core` : API Xtream, état de l'appli, cache, Chromecast, mises à jour
- `lib/screens` : écrans (accueil, direct, films, séries, recherche, réglages, fiches)
- `lib/player` : le lecteur
- `packages/onde_native` : code natif iOS (AirPlay, icône alternative)
- `tool/patch_platforms.py` : configure Android TV / iOS après `flutter create`
