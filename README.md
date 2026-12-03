# ONDE

Lecteur IPTV (Xtream Codes) pour **Android TV, Fire TV, téléphones Android et iPhone/iPad**.
Pas de contenu fourni : tu te connectes avec ton propre abonnement (URL du serveur, identifiant, mot de passe).

## Télécharger

- **Fire TV / Android TV** : installe l'appli *Downloader*, puis tape
  `https://github.com/Dreguel/onde/releases/latest/download/ONDE.apk`
- **Téléphone Android** : ouvre ce même lien dans le navigateur.
- **iPhone / iPad** : télécharge `ONDE.ipa` dans la [dernière release](https://github.com/Dreguel/onde/releases/latest) et installe-le avec Sideloadly ou AltStore.

Chaque modification poussée sur `main` recompile automatiquement l'appli (onglet *Actions*).

## Ce qu'il y a dedans

- Lecteur basé sur mpv (media_kit) : lit le TS, HLS, MKV, HEVC/H.265, AC3/EAC3, sous-titres intégrés.
- Reconnexion automatique quand un flux coupe, bascule TS ↔ HLS si un format bloque.
- Contrôles façon Netflix/YouTube : double-tap ±10 s, glisser sur la barre, pincer pour zoomer,
  choix de piste audio et sous-titres (mémorisé), format d'image, vitesse, épisode suivant automatique.
- Télécommande : ←/→ pour avancer/reculer (maintenir = plus vite), ↑/↓ pour zapper en direct, ← pour la liste des chaînes.
- Reprise là où tu t'étais arrêté, « Continuer à regarder », favoris, chaînes récentes, guide des programmes, recherche globale.
- Plusieurs comptes Xtream.

## Structure

- `lib/core` : API Xtream, état de l'appli, modèles
- `lib/screens` : écrans (accueil, direct, films, séries, recherche, réglages)
- `lib/player` : le lecteur
- `tool/patch_platforms.py` : configure Android TV / iOS après `flutter create`
