# Contexte du dépôt `dudo-android`

App Android Flutter de Dudo, le Perudo de taverne : solo contre des pirates
IA, salons multijoueurs (hôte arbitre, dés dérivés d'une graine), FR/EN.
Android est la **référence visuelle** du projet.

## Règles de travail

- Vérifier avant d'agir (`git status`, bonne branche, pas de secret dans le
  diff). Commits directs sur `main`, en français, puis push.
- Ne jamais taguer ni lancer la CI sans demande explicite : les tags `v*`
  déclenchent build + release et consomment le quota de minutes.
- Doc mise à jour dans le même changement ; `.agents/` local synchronisé
  avec la racine du workspace.
- Ranger les fichiers non suivis plutôt que les supprimer. Les locaux
  (cache Pub, brouillons) vont dans `temp/`, ignoré par git.
- Voir la mémoire complète du workspace : `AGENTS.md` et `.agents/` de ce
  dépôt (`../AGENTS.md` à la racine, non versionné).

## Invariants produit

- Langue = langue du téléphone (FR/EN), pas de sélecteur.
- Pas de compte, pas de pub, pas d'analytics, pas de tracking.
- UGC : filtre serveur, **Signaler** et **Bloquer** local sur appui long,
  page `/regles-de-conduite`.
- Nom de pirate dans Réglages (`lib/core/player_name.dart`, clé
  `dudo.pirateName`, 14 caractères, vide = « Toi »/« You »), utilisé en solo
  et prérempli pour les salons.
- Les dés ne transitent jamais sur le réseau.

## Avant de dire « c'est bon »

Chemin accentué obligatoire : jonction ASCII + cache Pub dans `temp/`
(détail : `.agents/workflows/android.md`).

```powershell
cd "C:\Users\Clément Vuillermoz\Documents\GitHub\dudo\android"
$env:PUB_CACHE = "C:\dudo-android\temp\pub-cache"
$env:Path = "C:\tools\flutter\bin;C:\tools\flutter\bin\cache\dart-sdk\bin;" + $env:Path
dart analyze
flutter test
```

Le build release passe par la jonction `C:\dudo-android`, mais `dart analyze`
et `flutter test` se lancent depuis le chemin réel (sinon fausses erreurs de
résolution).

Attendu : analyse sans remarque, tous les tests verts (140 au 2026-12-19,
dont la passe de captures qui écrit dans `build/store-captures/`). Un test
non exécuté n'est jamais « vert ».

## Où vit la vérité

| Sujet | Fichier |
|---|---|
| Build, tests, CI, pièges Windows | `README.md`, `docs/RELEASE_ANDROID.md` |
| Notes de version | `RELEASE_NOTES.md` |
| Parité visuelle et tokens | `docs/visual-parity.md`, `DESIGN.md`, `PRODUCT.md` |
| Studio de captures | `docs/screenshot-studio.md`, `lib/debug/` |
| Workflow build local et APK | `.agents/workflows/android.md` |
| CI et budget de minutes | `.agents/workflows/ci.md` |
| Conformité et fiches store | `../business/docs/` (dépôt `dudo-business`) |

## Pièges connus

- Le chemin utilisateur est accentué : sans jonction `C:\dudo-android` et
  `PUB_CACHE` ASCII, Gradle/ninja/`gen_snapshot` échouent.
- Un APK local est signé avec la clé **debug** : désinstaller la bêta release
  (`adb uninstall com.dudo.dudo`) avant de l'installer.
- La CI ne tourne que sur tag `v*` ou `workflow_dispatch` (`debug_apk=true`
  produit l'APK debug avec le studio).
- Les libellés générés `lib/l10n/generated/` suivent `flutter gen-l10n` après
  édition des `.arb`.
- L'émulateur local WHPX/SwiftShader est instable : la passe de captures
  Android se fait par `flutter test test/screenshot_capture_test.dart`.
