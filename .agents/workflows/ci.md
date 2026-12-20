# Workflow CI : déclencheurs, jobs, budget de minutes

**Version :** 1
**Dernière mise à jour :** 2026-12-20

## Règle

**La CI ne sert qu'aux releases et aux vérifications explicites.** Le quota
de minutes GitHub Actions de l'organisation est un budget à protéger (macOS
est facturé 10× la durée). Ne jamais pousser de tag, ni lancer un
`workflow_dispatch`, sans demande explicite. Un `push` sur `main` ne
déclenche rien.

## Déclencheurs actuels (vérifiés dans les workflows)

| Dépôt | Workflow | Déclencheurs | Jobs |
|---|---|---|---|
| `dudo-android` | `.github/workflows/android.yml` | push tag `v*` ; `workflow_dispatch` (entrée `debug_apk`, booléen) | `security` (tags), `debug-apk` (dispatch + `debug_apk=true`), `build-apk` (tags) |
| `dudo-ios` | `.github/workflows/ci.yml` | push tag `ios-v*` ; `workflow_dispatch` | `logic` (DudoKit Linux : `swift build` + `swift test --build-system native`) |
| `dudo-ios` | `.github/workflows/ios-build.yml` | push tag `ios-v*` ; `workflow_dispatch` | `unsigned-build` (macos-15, `xcodebuild` sans signature, artefact `dudo-ios-unsigned`) |
| `dudo-worker` | `.github/workflows/ci.yml` | push tag `worker-v*` ; `workflow_dispatch` | `security`, `test` (typecheck + vitest), `deploy` (uniquement sur `main` + `vars.CLOUDFLARE_DEPLOY_ENABLED == 'true'`) |
| `dudo-worker` | `.github/workflows/lockfile.yml` | `workflow_dispatch` | rafraîchissement du lockfile |

## Ce que produit un tag Android (`v*`)

1. `security` : gitleaks, osv-scanner, semgrep.
2. `build-apk` : `dart analyze`, `flutter test` (dont la passe de captures),
   build APK release arm64 + **AAB signé** (secrets keystore), attache
   `dudo-<tag>.apk` et `dudo-<tag>.aab` à la GitHub Release avec
   `RELEASE_NOTES.md`. Artefacts : `dudo-android-apk`, `dudo-android-aab`.
3. Créer la release depuis le tag publié (le workflow s'en charge sur tag
   `v*`). Vérifié sur `v0.2.0-beta.51` (run 48979687376, 2026-12-12).

## `workflow_dispatch` Android : APK debug

- Lancer Actions → Android CI → Run workflow → cocher `debug_apk=true`.
- Seul le job `debug-apk` s'exécute (les autres ont un `if` sur le tag) ;
  il produit l'artefact **`dudo-android-debug`** (`app-debug.apk`, arm64,
  debug, studio de captures accessible).
- Les jobs `security` et `build-apk` sont ignorés sur dispatch.
- Coût : un run Linux, à réserver aux besoins réels (test du studio).

## Ce que produit un tag iOS (`ios-v*`)

- `ci.yml` : tests DudoKit sur Ubuntu.
- `ios-build.yml` : compilation Xcode non signée sur macOS (pas d'archive,
  pas d'upload TestFlight). Validé le 2026-12-12 (run 49007706607).

## Ce que produit un tag Worker (`worker-v*`)

- `security`, `test` ; le déploiement n'est pas automatique sur tag (le job
  `deploy` exige `refs/heads/main` et la variable de dépôt activée).

## Vérifier sans consommer de minutes

- Après un push sur `main`, vérifier via l'API GitHub qu'aucun run ne s'est
  créé (les dépôts sont publics : `GET /repos/SuperCloud-fr/<repo>/actions/runs`).
- Pour annuler un run en cours : `POST .../actions/runs/<id>/cancel`.
- Ne pas utiliser de token GitHub dans un fichier ou un log.

## Mettre à jour la doc ensuite

- Déclencheur, job, artefact ou secret modifié : ce fichier, puis recopie
  de `.agents/` dans les quatre dépôts ; mettre à jour le README du dépôt
  concerné s'il décrit encore l'ancien comportement.
