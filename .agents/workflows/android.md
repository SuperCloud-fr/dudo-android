# Workflow Android : build local, tests, APK

**Version :** 1
**Dernière mise à jour :** 2026-12-20
**Dépôt :** `dudo-android` (`android/`)

## Préconditions

- Flutter 3.47.9 dans `C:\tools\flutter`, SDK Android dans `C:\Android\Sdk`,
  JDK 17. Vérifier : `flutter --version`.
- Le dépôt vit sous un chemin accentué (`C:\Users\Clément ...`) : Gradle,
  ninja et `gen_snapshot` échouent dessus. On passe par une jonction ASCII
  `C:\dudo-android` et un cache Pub ASCII dans `temp/` (non suivi).
- `temp/` existe à la racine du dépôt Android (créé le 2026-12-20, ignoré
  par git). Recréer si besoin : `New-Item -ItemType Directory temp`.

## Construire un APK release local (sans CI)

Vérifié le 2026-12-19 sur `main` (version `0.2.0-beta.51+56`, 20,0 Mo).

```powershell
# 1. Jonction ASCII (une fois, recréer si supprimée)
cmd /c mklink /J C:\dudo-android "C:\Users\Clément Vuillermoz\Documents\GitHub\dudo\android"

# 2. Environnement
cd C:\dudo-android
$env:PUB_CACHE = "C:\dudo-android\temp\pub-cache"
$env:Path = "C:\tools\flutter\bin;C:\tools\flutter\bin\cache\dart-sdk\bin;" + $env:Path

# 3. Dépendances et build (arm64 seul, même format que la CI)
flutter pub get
flutter build apk --release --target-platform android-arm64

# 4. Copier l'APK hors du dépôt pour le test
Copy-Item build\app\outputs\flutter-apk\app-release.apk `
  "$env:USERPROFILE\Downloads\dudo-local-$(Get-Date -Format 'yyyy-MM-dd').apk" -Force
```

Résultat attendu : `Built build\app\outputs\flutter-apk\app-release.apk`
(environ 20 Mo) et le fichier dans `Downloads\dudo-local-AAAA-MM-JJ.apk`.

**Signature** : sans variables `DUDO_KEYSTORE*`, `build.gradle.kts` signe
avec la clé debug (`CN=Android Debug`). Une version release bêta installée
sur le téléphone a une autre signature : la désinstaller avant.

```powershell
adb uninstall com.dudo.dudo          # si une bêta release est installée
adb install "$env:USERPROFILE\Downloads\dudo-local-2026-12-19.apk"
```

**Ne pas taguer pour un build local** : les tags `v*` déclenchent la CI,
publient une release et consomment le quota (voir `ci.md`).

Variante historique : `tool\build_release.ps1` (mappe le dépôt sur un
lecteur `X:`). Le script existe et est documenté dans le README ; la
procédure jonction + `temp/` est celle utilisée et vérifiée le 2026-12-19.

## Tests et analyse

À lancer depuis le **chemin réel** du dépôt (pas depuis la jonction : l'analyse
voit alors de faux erreurs de résolution de `package_config.json`), avec le
cache Pub de la jonction :

```powershell
cd "C:\Users\Clément Vuillermoz\Documents\GitHub\dudo\android"
$env:PUB_CACHE = "C:\dudo-android\temp\pub-cache"
$env:Path = "C:\tools\flutter\bin;C:\tools\flutter\bin\cache\dart-sdk\bin;" + $env:Path
dart analyze
flutter test
```

- `flutter test` exécute aussi `test/screenshot_capture_test.dart` (environ
  10 s) qui écrit `build/store-captures/` ; c'est normal, `build/` est ignoré.
- Dernier résultat connu : 140 tests verts, `dart analyze` sans remarque
  (2026-12-19). Vérifié à nouveau le 2026-12-20 avec le cache Pub dans
  `android/temp/pub-cache` : build release 20,0 Mo et tests du nom verts.
- Le libellé généré `lib/l10n/generated/` est produit par
  `flutter gen-l10n` après modification de `app_fr.arb` / `app_en.arb`.

## En cas d'échec

| Symptôme | Cause | Action |
|---|---|---|
| `ninja: chdir ... No such file` ou erreur CMake dans un chemin accentué | Build lancé depuis le vrai chemin au lieu de la jonction, ou `PUB_CACHE` non ASCII | Revenir dans `C:\dudo-android`, `PUB_CACHE=C:\dudo-android\temp\pub-cache` |
| `INSTALL_FAILED_UPDATE_INCOMPATIBLE` | APK debug/local par-dessus une release signée | `adb uninstall com.dudo.dudo` puis installer |
| `npx.ps1 ne peut pas être chargé` | Politique d'exécution PowerShell | Ne pas utiliser `npx`/`npm` ; appeler `node` directement (voir `worker.md`) |
| `flutter` introuvable | `PATH` non chargé dans la session | Recharger `C:\tools\flutter\bin` |

## Mettre à jour la doc ensuite

- Pas de doc à modifier pour un simple APK local ; noter version et date
  dans le résumé à l'utilisateur.
- Si la procédure change : ce fichier, puis recopier `.agents/` dans les
  quatre dépôts et commiter.
