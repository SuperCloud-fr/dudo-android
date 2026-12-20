# Workflow captures et assets store

**Version :** 1
**Dernière mise à jour :** 2026-12-20

## iOS : studio de captures (DEBUG)

- Code : `dudo-ios/Sources/dudo/Debug/ScreenshotStudioView.swift`
  (vues, scènes et rendu), `ScreenshotZip.swift`, `ScreenshotShareSheet.swift`.
- Accès sur l'iPhone (build **debug** uniquement) : Réglages → section
  **DEBUG** → **Studio de captures**. Absent des builds release.
- Réglages : langues FR/EN, 8 écrans (accueil, salons, nouvelle partie,
  règles, table gobelet fermé, dés révélés, annonces, révélation), appareils
  iPhone 16 Pro Max 6,9″ (1320×2868) et iPhone 11 Pro Max 6,5″ (1242×2688).
- Table figée : graine `20261212`, bots gelés, humain « Toi » en FR et
  « You » en EN.
- Sortie : ZIP `dudo-captures-AAAA-MM-JJ-HHmm.zip` partagé par la feuille
  système, arborescence `<langue>/<appareil>/<écran>.png`.
- Sélection App Store (6 écrans, ordre) rangée dans
  `business/store/screenshots/app-store/<fr|en>/<iphone69|iphone65>/` :
  `01-home`, `02-table-annonces`, `03-revelation`, `04-des-secrets`,
  `05-equipage`, `06-multijoueur`.

## Android : passe par test Flutter (sans émulateur)

L'émulateur local (WHPX/SwiftShader) s'est montré instable ; la passe validée
passe par le moteur Flutter du test, avec les vraies polices.

```powershell
cd C:\dudo-android
$env:PUB_CACHE = "C:\dudo-android\temp\pub-cache"
$env:Path = "C:\tools\flutter\bin;C:\tools\flutter\bin\cache\dart-sdk\bin;" + $env:Path
flutter test test\screenshot_capture_test.dart
```

- Code des scènes : `android/lib/debug/screenshot_scenes.dart` (canvas
  360×720 en 3× = **1080×2160**, barre factice 9:41, seed `20261212`,
  `humanName` Toi/You). Le test charge Cinzel, Alkatra, AlegreyaSans,
  **MaterialIcons** et neutralise les capteurs (`sensors`).
- Sortie : `android/build/store-captures/<fr|en>/<écran>.png` (16 PNG) et
  `android/build/store-captures/dudo-android-captures.zip`.
- Recopie dans `business/store/screenshots/play/phone/<fr|en>/` :
  `01-home` (recadré à 1080×2070 pour couper la ligne « Paramètres »),
  `02-table-annonces`, `03-revelation`, `04-des-secrets`, `05-gobelet`,
  `06-equipage`, `07-regles`, `08-multijoueur`.
- `DUDO_CAPTURE=true` (`--dart-define`) est un mode debug qui ouvre
  directement le studio et écrit le ZIP dans le cache sans partage ; prévu
  pour un émulateur ou la CI. Non utilisé pour la passe finale.

## Feature graphic et icône Play

```powershell
cd "C:\Users\Clément Vuillermoz\Documents\GitHub\dudo\business\store\screenshots\play"
powershell -ExecutionPolicy Bypass -File .\make-feature-graphic.ps1
```

- Génère `feature-graphic-1024x500.png` avec l'icône réelle
  (`dudo-ios/Resources/AppIcon.png`), les polices Cinzel et AlegreyaSans de
  l'app, des dés dessinés et le décor taverne. La génération d'image IA n'a
  pas été utilisée (crédit indisponible) ; le rendu script est reproductible.
- Icône Play 512 : `icon-512.png`, dérivée de `AppIcon.png` (1024) par
  redimensionnement.

## Contrôles avant de ranger

- Dimensions exactes : Play accepte 320 à 3840 px et un ratio max 2:1 ;
  App Store exige le 6,9″.
- Texte : pas de troncature (ex. « pacos wild »), pas de « Toi » dans les
  captures EN, icônes Material visibles (pas de carrés vides).
- Chemins de sortie et ordre : `business/store/screenshots/README.md`.
- Les anciennes captures Android pré-UGC sont dans
  `android/docs/archive/screenshots-2026-12/` ; ne pas s'en servir pour Play.

## Mettre à jour la doc ensuite

- Scène, taille ou nom de fichier modifié : ce fichier,
  `android/docs/screenshot-studio.md`, `business/store/screenshots/README.md`,
  puis recopie de `.agents/` et commits.
