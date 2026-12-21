# Contexte Dudo

**Version :** 1
**Dernière mise à jour :** 2026-12-20
**Sources vérifiées :** README des quatre dépôts, workflows `.github/`,
`business/docs/*`, `android/docs/*`, `dudo-ios/docs/*`, historique git.

## Produit

Dudo est un jeu de dés de Perudo de taverne (« le jeu du mensonge ») :
- **Solo** contre 1 à 5 pirates IA, trois difficultés (Mousse, Flibustier,
  Capitaine), mode Découverte avec le Vieux Mousse.
- **Salons multijoueurs** jusqu'à 6, code à 6 caractères, hôte arbitre,
  dés dérivés d'une graine partagée (jamais envoyés sur le réseau).
- Règles : pacos jokers, palifico, calza, salsa, gobelet mystère.
- **FR et EN**, langue système, pas de sélecteur.
- **Sans compte, sans publicité, sans analytics, sans tracking.**
- UGC : chat de salon avec filtre serveur, **Signaler** et **Bloquer**
  (appui long sur un message), page publique `/regles-de-conduite`.

URLs publiques : `https://dudo.supercloud.fr` (site et API `/api/v1`),
`/politique-de-confidentialite`, `/regles-de-conduite`, `/join/CODE`.
Contact : `hello@supercloud.fr`.

## Dépôts et rôles

| Dossier | Dépôt | Contenu |
|---|---|---|
| `android/` | `dudo-android` | Flutter, référence visuelle. `lib/game/` (moteur), `lib/salon/`, `lib/screens/`, `lib/debug/` (studio de captures) |
| `dudo-ios/` | `dudo-ios` | SwiftUI natif + `DudoKit` (règles, PRNG, protocole, testable Linux). `ci/` : projet Xcode généré pour macOS |
| `worker/` | `dudo-worker` | Worker Cloudflare, Durable Object `SalonDurableObject`, D1 `dudo-audit`, site |
| `business/` | `dudo-business` | Conformité, fiches store FR/EN, déclarations, captures et assets |

La racine `dudo/` n'est pas un dépôt git : `AGENTS.md` et `.agents/` y sont
copiés depuis/vers les quatre dépôts.

## Architecture en bref

- **Worker** : un Durable Object par code de salon, WebSocket, snapshots,
  audit D1 (12 mois), digest quotidien des signalements par Resend (cron
  `0 7 * * *`). Le salon est persisté dans le DO (survit aux déploiements).
- **Android** : `GameController` (moteur local et miroir salon),
  `HostGameRelay`, `GuestGameController`, `NetworkSalonSession`.
  `lib/core/player_name.dart` gère le nom de pirate.
- **iOS** : `HostEngine`, `GuestTable`, `LocalGameStore`, `SalonGuestSession`,
  `HostSalonStore`, `SalonStore`. Même protocole et mêmes règles qu'Android.
- **IA** : `BotBrain` (Android) / équivalent Swift, sans triche (dés propres
  et pari courant uniquement).

## Tests et vérifications

| Dépôt | Commande vérifiée | Dernier résultat connu |
|---|---|---|
| Android | `dart analyze` puis `flutter test` | 140 tests verts, 2026-12-19 |
| iOS logique | `cd ~/dudo-ios/DudoKit && swift test` (WSL) | 93 tests verts, 2026-12-12 |
| iOS build | `xtool dev build` (WSL) | build vert et installation iPhone OK, 2026-12-21 (beta.5) |
| Worker | `node node_modules/typescript/bin/tsc --noEmit` puis `node node_modules/vitest/vitest.mjs run` | 8 fichiers, 97 tests verts, 2026-12-12 |
| CI iOS macOS | `ios-build.yml` (build non signé) | run 49007706607 vert, 2026-12-12 |

Les commandes complètes (chemins, contournements Windows) sont dans
`.agents/workflows/`.

## État des releases (2026-12-20)

- **Android** : dernière release `v0.2.0-beta.51` (APK + AAB signés), seule
  release conservée. `main` contient des changements postérieurs non publiés
  (libellé « pacos wild », nom « You » dans la révélation, studio de
  captures, nom de pirate dans Réglages). Un tag `v0.2.0-beta.52` est à
  décider avant l'envoi Play pour que l'AAB corresponde aux captures.
- **iOS** : nom de pirate dans Réglages validé sur l'iPhone le 2026-12-21
  (solo, salons, défaut Toi/You). Pas de tag `ios-v*` à ce jour.
- **Worker** : déployé (`dudo.supercloud.fr`), dernier déploiement manuel
  validé le 2026-12-12. D1 `audit_events` vidée le 2026-12-12 (0 ligne).

## Blocages

| Blocage | Impact | Reprise |
|---|---|---|
| **Aucun compte Apple Developer** (issue `dudo-ios#3`) | Signature App Store, TestFlight, App Store Connect impossibles. Build macOS non signé seulement | À la création du compte : certificat Apple Distribution, profil, 7 secrets, archive |
| **Serveur Anisette xtool indisponible** (2026-12-19, `mac-ani.jkcoxson.com` 502/timeout) | Installation sur l'iPhone impossible avec xtool 2.0.0-beta.4 | **Résolu le 2026-12-21** : xtool 2.0.0-beta.5 (défaut `ani.sidestore.io`) et toolchain Swift dans le `PATH` ; app réinstallée sur l'iPhone |
| **Type de compte Play inconnu** | Test fermé 12 testeurs / 14 jours peut-être obligatoire | Vérifier dans Play Console |
| **AAB bêta 51 antérieur aux captures Play** | Décalage possible fiche/AAB | Décider le tag bêta 52 avant import Play |

## Dossiers racine

`dudo/` ne contient que les quatre dépôts, `AGENTS.md` et `.agents/`.
Les anciens dossiers `dudo-build/` (clone obsolète de `dudo-android`) et
`_archive/` (scaffolding Flutter iOS généré) ont été supprimés le
2026-12-20 après vérification qu'ils ne contenaient aucune information
unique.
