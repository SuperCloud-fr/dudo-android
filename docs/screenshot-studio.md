# Studio de captures Android (DEBUG)

Même principe que le studio iOS : rend les **vraies vues Flutter** dans un
canvas téléphone, en français et en anglais, puis exporte un ZIP. Aucun
émulateur, aucun outil externe.

## Accès

Build **debug** uniquement : Réglages → **Studio de captures (DEBUG)**.
L'entrée n'existe pas en release (`kDebugMode`).

## Réglages

- Langues : FR / EN (les deux par défaut).
- Écrans : accueil, salons, nouvelle partie, règles, table (gobelet fermé),
  dés révélés, annonces, révélation.
- Rendu : 360 × 720 logiques en **3×** → **1080 × 2160 px**, ratio 2:1
  accepté par Play (limite 2:1).
- Barre d'état factice 9:41.
- La table est **figée** : graine fixe `20261212`, bots à une heure,
  humain au siège 0. Les annonces (`3×2`, `4×2`, `5×3`, `6×3`) puis le
  Dudo sont joués par le studio pour produire la révélation.

Sortie : `dudo-captures-<date>.zip`, arborescence `<langue>/<écran>.png`,
partagée via la feuille Android.

## Sans téléphone : capture par test

L'émulateur Android local est instable (WHPX/SwiftShader). La passe peut
être produite directement par le moteur Flutter, avec les vraies polices :

```
flutter test test/screenshot_capture_test.dart
```

Écrit 16 PNG **1080 × 2160** dans `build/store-captures/<langue>/` et le
ZIP `build/store-captures/dudo-android-captures.zip`. C'est cette passe
qui alimente `business/store/screenshots/play/phone/`.

## Construire un APK debug

En local sous Windows, le build debug peut échouer sur `:jni:buildCMakeDebug`
si le chemin du projet contient un accent (ninja ne sait pas changer de
répertoire). Passer par la CI :

```
gh workflow run android.yml -f debug_apk=true
```

ou Actions → Android CI → Run workflow → cocher « Construire un APK debug ».
L'artefact **dudo-android-debug** contient `app-debug.apk`.

## Play

- Captures téléphone : au moins 2, 320–3840 px, ratio max 2:1.
- Feature graphic : `business/store/screenshots/play/feature-graphic-1024x500.png`,
  regénérable avec `make-feature-graphic.ps1` (mêmes polices et icône que
  l'app).
