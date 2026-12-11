# Release Android — un seul APK, arm64

Ce document décrit comment une version de Dudo est numérotée, construite,
signée, publiée et conservée. Le point central : **on ne distribue qu'un APK
`arm64-v8a`** (`android-arm64`). Aucun APK 32 bits ni x86 n'est produit ni
conservé.

Dernier chiffre connu : **19,9 Mo** par APK arm64 (bêta 42) ; compter une
vingtaine de Mo selon les versions.

## 1. Ce qui est publié

| | |
|---|---|
| Fichier | `dudo-v0.2.0-beta.N.apk` |
| ABI | `arm64-v8a` uniquement |
| Application ID | `com.dudo.dudo` |
| Version name | celle de `pubspec.yaml` : `0.2.0-beta.N` (visible dans la fiche de l'app) |
| Version code | l'entier après `+` dans `pubspec.yaml` |
| Signature | clé de release stable fournie par la CI (secrets GitHub) |
| Où | GitHub Releases du dépôt `SuperCloud-fr/dudo-android` |

Le tag git reste `v0.2.0-beta.N` : c'est lui qui déclenche la release.
`pubspec.yaml` porte la même version, par exemple `0.2.0-beta.45+50` :
Flutter en tire un `versionName` `0.2.0-beta.45` et un `versionCode` `50`.

## 2. Pourquoi arm64 seulement

Un build Flutter embarque une copie du moteur (`libflutter.so`) et du code AOT
par ABI. Le build universel (arm64 + armeabi-v7a + x86_64) pèse environ 46 à
50 Mo ; en ne gardant qu'arm64, l'APK tombe à ~19,9 Mo, soit moins de la moitié.

Le public visé est constitué de téléphones Android physiques récents, tous
arm64 depuis des années. Les appareils 32 bits et les émulateurs x86 ne sont
pas des cibles : garder leurs bibliothèques ne servirait qu'à alourdir chaque
téléchargement.

Conséquences pratiques :

- un émulateur x86_64 (`flutter emulators`) **refuse** cet APK — installer un
  système arm64 ou tester sur un vrai téléphone ;
- un très vieux téléphone 32 bits ne peut pas l'installer ;
- le jour où l'on voudra le Play Store, il faudra soit un AAB multi-ABI, soit
  accepter la même restriction arm64 côté Play Console.

## 3. Comment la CI construit l'APK

Workflow : [`.github/workflows/android.yml`](../.github/workflows/android.yml).

Deux jobs, dans cet ordre :

1. **`security`** (bloquant) : gitleaks sur le code et l'historique, osv-scanner
   sur `pubspec.lock`, semgrep (`security-audit`, `owasp-top-ten`, `secrets`)
   avec échec sur sévérité ERROR. Un seul job vert ne suffit pas : si
   `security` échoue, aucun APK n'est produit.
2. **`build-apk`** :
   - JDK 17, Android SDK 36 / build-tools 36.0.0, Flutter **3.47.9** ;
   - `flutter pub get`, `dart analyze lib test`, `flutter test` ;
   - décodage du keystore depuis `DUDO_KEYSTORE_BASE64` vers un fichier
     temporaire ;
   - **`flutter build apk --release --target-platform android-arm64`** — c'est
     cette option qui limite le paquet à une seule ABI ;
   - `gradle :app:lintRelease` (rapport non bloquant) ;
   - l'APK est téléversé comme artefact **`dudo-android-apk`**, conservé
     **14 jours** dans l'onglet Actions.

Aucun `--split-per-abi` en CI : un seul fichier, nommé d'après le tag.

## 4. Signature

`android/app/build.gradle.kts` lit quatre variables d'environnement :

| Variable | Rôle |
|---|---|
| `DUDO_KEYSTORE` | chemin du `.jks` décodé |
| `DUDO_KEYSTORE_PASSWORD` | mot de passe du keystore |
| `DUDO_KEY_ALIAS` | alias de la clé |
| `DUDO_KEY_PASSWORD` | mot de passe de la clé |

En CI, ces valeurs viennent des secrets GitHub (`DUDO_KEYSTORE_BASE64` puis les
trois autres). Depuis la bêta 44, la clé est **stable** : les bêtas s'installent
les unes par-dessus les autres sans désinstallation. En local, sans
`DUDO_KEYSTORE`, Gradle retombe **sur la clé debug** : l'APK s'installe, mais il
ne peut pas remplacer une version signée par la clé de release (Android refuse
la mise à jour d'une signature différente). Une APK locale debug n'est donc pas
un candidat de release.

Le keystore n'est jamais committé.

## 5. Versionnement

Dans `pubspec.yaml`, la version porte le tag et le code d'installation :

```yaml
version: 0.2.0-beta.45+50
#        ^          ^  ^
#        |          |  versionCode Android (entier, doit strictement augmenter)
#        |          numéro de bêta, aligné sur le tag git
#        versionName affiché dans la fiche de l'app
```

Règles :

- **incrémenter le `versionCode` à chaque envoi** (bêta comprise), sinon
  Android refuse l'installation par-dessus la précédente ;
- garder `versionName` et tag cohérents (`0.2.0-beta.45` ↔ `v0.2.0-beta.45`) :
  c'est ce que le joueur lit dans les paramètres Android ;
- ne jamais réutiliser un tag ni déplacer un tag existant.

## 6. Processus de release (pas à pas)

1. **Ouvrir ou retrouver l'issue** GitHub qui décrit le changement.
2. **Valider le code** : `dart analyze lib test`, `flutter test` (et la suite du
   worker si l'API a bougé).
3. **Bumper `pubspec.yaml`** : `0.2.0-beta.N+<versionCode + 1>`.
4. **Préfixer `RELEASE_NOTES.md`** avec le titre de la nouvelle version et les
   points visibles pour le joueur (français, accents corrects).
5. **Committer** avec `fixes #N` dans le message (ASCII, pas d'accent) pour
   fermer l'issue automatiquement.
6. **Pousser `main`** : la CI construit et teste, mais ne publie rien.
7. **Créer et pousser le tag** :

   ```powershell
   git tag v0.2.0-beta.42
   git push origin v0.2.0-beta.42
   ```

8. **Attendre la CI du tag** (le run est rattaché au tag, pas à `main`).
9. La CI attache l'APK à une GitHub Release :
   - titre `Dudo <tag>` ;
   - corps = `RELEASE_NOTES.md` ;
   - `prerelease: true` automatiquement car le tag contient `-`.

## 7. Après la CI : lien APK et rétention

La release créée par la CI ne contient pas encore de lien direct. Un script
local (hors dépôt, dans `%TEMP%\opencode\watch_betaN.ps1`) :

1. attend la fin verte du run du tag ;
2. retrouve la release et l'asset `dudo-<tag>.apk` ;
3. remplace le pied de corps par
   `[Download arm64 APK](<url>) (<taille> MB)` ;
4. **supprime les anciennes releases** pour ne garder que **la plus récente et
   la précédente** ;
5. **ne touche jamais aux tags git** : seules les releases (et leurs assets)
   disparaissent.

Politique de conservation :

- releases conservées : `v0.2.0-beta.N` et `v0.2.0-beta.N-1` ;
- toutes les releases plus anciennes sont supprimées (APK compris) ;
- les tags restent tous présents dans le dépôt ;
- l'artefact Actions du run reste 14 jours, indépendamment de la release.

Retrouver la dernière version : page
[Releases](https://github.com/SuperCloud-fr/dudo-android/releases/latest).

## 8. Vérifications après publication

- Le run du tag est **vert** (les deux jobs).
- La release contient bien un asset `dudo-vX.Y.Z-beta.N.apk` d'environ 19–20 Mo.
- Le lien `Download arm64 APK` figure dans le corps.
- Il ne reste que deux releases.
- Sur téléphone : `adb install -r dudo-vX.Y.Z-beta.N.apk`, puis vérifier le
  numéro de version dans les Réglages.
- En cas de régression : ne pas supprimer le tag ; corriger, bumper le
  `versionCode`, publier une bêta suivante.

## 9. Dépannage

| Symptôme | Cause probable |
|---|---|
| `INSTALL_FAILED_UPDATE_INCOMPATIBLE` | APK signé avec une autre clé (build local debug par-dessus une release CI) → désinstaller avant d'installer |
| `INSTALL_FAILED_VERSION_DOWNGRADE` | `versionCode` non incrémenté |
| `INSTALL_FAILED_NO_MATCHING_ABIS` | appareil/émulateur non arm64 |
| Release vide, pas d'APK | job `security` ou `build-apk` rouge, ou tag poussé sans le commit |
| Ancienne release encore là | script de nettoyage non exécuté : le supprimer à la main, sans toucher au tag |

## 10. Build local (Windows accentué)

Le dépôt vit sous un chemin utilisateur accentué ; `gen_snapshot` échoue sur
`app.dill` dans ce cas. Le script `tool/build_release.ps1` mappe le dépôt sur
un lecteur ASCII (`X:`) le temps du build :

```powershell
powershell -ExecutionPolicy Bypass -File tool\build_release.ps1
```

Pour un build local strictement identique à la CI :

```powershell
powershell -ExecutionPolicy Bypass -File tool\build_release.ps1 --target-platform android-arm64
```

`--split-per-abi` reste possible en local pour inspecter les tailles, mais
**ces APK ne sont pas distribués** : la release officielle est l'APK arm64
unique produit par la CI.
