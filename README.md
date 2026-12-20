# Dudo — le Perudo de taverne

[![Android CI](https://github.com/SuperCloud-fr/dudo-android/actions/workflows/android.yml/badge.svg)](https://github.com/SuperCloud-fr/dudo-android/actions/workflows/android.yml)
[![Dernière APK](https://img.shields.io/badge/APK-derni%C3%A8re%20release-E8A33B)](https://github.com/SuperCloud-fr/dudo-android/releases/latest)

Dudo est un jeu de dés de **Perudo pour Android**, écrit en Flutter : on y joue **solo contre une équipe de pirates IA**, ou **en salon multijoueur en ligne** (jusqu'à 6 téléphones). Cinq dés, un gobelet, une table de taverne, et un équipage qui ment très bien. L'app iOS est un portage natif Swift/SwiftUI dans le dépôt `dudo-ios`, interopérable avec Android sur le même Worker.

| Accueil | La table |
|---|---|
| <img src="docs/archive/screenshots-2026-12/home.png" width="260" alt="Écran d'accueil de Dudo" /> | <img src="docs/archive/screenshots-2026-12/table.png" width="260" alt="Table de jeu avec les paris" /> |
| **Ta main** | **La révélation** |
| <img src="docs/archive/screenshots-2026-12/peek-dice.png" width="260" alt="Révélation des dés du joueur" /> | <img src="docs/archive/screenshots-2026-12/reveal.png" width="260" alt="Révélation d'un dudo" /> |

> Captures d'avant l'UGC, gardées en archive. Les captures Play à jour sont
> dans `business/store/screenshots/play/` et se régénèrent avec le studio
> (`docs/screenshot-studio.md`).

## Contexte agent

Mémoire de travail, décisions et procédures vérifiées : [`AGENTS.md`](AGENTS.md)
et [`.agents/`](.agents/) (copie de la mémoire du workspace, versionnée ici).

## Ce qui est jouable

- **1 joueur + 1 à 5 pirates IA**, 5 dés par joueur, dernière personne avec un dé gagne.
- **Mode découverte** : une partie contre un seul bot, le Vieux Mousse, avec des cartes qui expliquent les règles une par une (gobelet, annonce, dudo, calza, palifico) et mettent la table en pause.
- **Règles Perudo complètes** : as joker (paco), surenchères légales, aucune ouverture aux paco, dudo, calza optionnelle, palifico quand un pirate reste à un seul dé, perte de dé, élimination, manche suivante ouverte par le perdant.
- **Salons multijoueurs en ligne** : jusqu'à 6 pirates, chacun sur son téléphone, code à six caractères partagé par SMS/WhatsApp/mail. L'hôte choisit le nombre **et la difficulté** des bots, puis arbitre les règles (relais `HostGameRelay`) ; les invités rejouent ses décisions en miroir. Les dés ne transitent jamais sur le réseau (chaque table en tire les mêmes depuis une graine partagée). Serveur : `https://dudo.supercloud.fr` (Worker API v1, voir `../worker`). Le partage envoie un lien `https://dudo.supercloud.fr/join/CODE` qui rouvre l'app via `dudo://join/CODE` (même schéma que sur iOS).
- **Solidité du salon** : battement de cœur (ping/pong toutes les 20 s), reprise de siège à la reconnexion (rejoin en pleine partie), timeout de tour 60 s, fil de salon (chat libre, phrases prêtes à l'emploi, réactions), messages système qui expliquent les coupures.
- **Trois difficultés** : Mousse (prudent), Flibustier (équilibré), Capitaine (probabiliste et féroce).
- **IA sans triche** : chaque bot ne connaît que ses propres dés, le nombre de dés en jeu et le pari courant. Il estime les probabilités par loi binomiale, avec du bluff et du caractère.
- **Une vraie table** : gobelet privé, pari courant, historique des trois derniers coups, journal complet, confirmation avant un dudo ou une calza, résultats expliqués dé par dé.
- **Interface française et anglaise** (suit la langue du téléphone), portrait, une main : cibles de 48 dp, respect de la taille de police (testée à 1,3×), animations réduites si le système le demande, retour Android fonctionnel.
- **Pas de compte, pas de pub, pas d'analytics.** Seuls les messages du salon (pseudos, paris, chat) transitent par le Worker ; la [politique de confidentialité](https://dudo.supercloud.fr/politique-de-confidentialite) est liée depuis les Réglages.

## Lancer le projet

Prérequis utilisés pour cette version :

- Flutter **3.47.9** (Dart 3.13.7)
- Android SDK **36**, build-tools 36.0.0
- JDK **17**

```powershell
flutter pub get
flutter run
```

Builds :

```powershell
# Chemin accentué : jonction ASCII + cache Pub dans temp/ (non suivi)
cmd /c mklink /J C:\dudo-android "C:\Users\Clément Vuillermoz\Documents\GitHub\dudo\android"
cd C:\dudo-android
$env:PUB_CACHE = "C:\dudo-android\temp\pub-cache"
$env:Path = "C:\tools\flutter\bin;C:\tools\flutter\bin\cache\dart-sdk\bin;" + $env:Path
flutter pub get
flutter build apk --release --target-platform android-arm64
```

Procédure complète, copie de l'APK vers `Downloads` et dépannage :
[`.agents/workflows/android.md`](.agents/workflows/android.md). Le script
historique `tool\build_release.ps1` (mappage sur un lecteur `X:`) existe
toujours ; la jonction + `temp/` est la procédure vérifiée le 2026-12-19.

L'APK est écrit dans `build/app/outputs/flutter-apk/`. La release officielle
est un **APK arm64 unique** d'environ 20 Mo : le build universel pèse ~46 Mo
et les APK `--split-per-abi` ne sont pas distribués. Détail du processus :
[`docs/RELEASE_ANDROID.md`](docs/RELEASE_ANDROID.md).

Tests et analyse :

```powershell
flutter test
dart analyze lib test
```

La suite couvre les règles, les probabilités et la légalité des décisions des bots, des parties complètes simulées (1 à 5 adversaires, toutes difficultés, calza), le parcours widget principal, et les overlays à 1,3× de taille de police.

### Note sur ce poste Windows

Le dépôt vit sous un chemin utilisateur contenant un caractère accentué, que Gradle refuse par défaut. `android/gradle.properties` contient donc :

```properties
android.overridePathCheck=true
```

La toolchain de développement a été installée hors du profil utilisateur pour éviter le même problème :

- Flutter : `C:\tools\flutter`
- Android SDK : `C:\Android\Sdk`
- JDK : `C:\Program Files\Java\jdk-17.0.1`
- Cache Pub : `temp/pub-cache` du dépôt via la jonction `C:\dudo-android` (ignoré par git)

Ajoute `C:\tools\flutter\bin`, `C:\Android\Sdk\platform-tools` et `C:\Android\Sdk\emulator` au `PATH` pour retrouver `flutter` et `adb`.

### CI et releases

Le workflow [`.github/workflows/android.yml`](.github/workflows/android.yml) ne tourne
**que sur tag `v*` ou à la main** (`workflow_dispatch`) : les minutes GitHub Actions
sont un budget protégé, ne pousser un tag que sur demande explicite.

- **tag `v*`** : `security` (gitleaks, osv, semgrep), puis `build-apk` :
  `dart analyze`, `flutter test`, build de l'APK release arm64 et de l'**AAB
  signé** (Play), attachés à la GitHub Release avec `RELEASE_NOTES.md`.
  Artefacts : `dudo-android-apk`, `dudo-android-aab`.
- **`workflow_dispatch` avec `debug_apk=true`** : seul le job `debug-apk`
  s'exécute et produit l'artefact `dudo-android-debug` (`app-debug.apk`, debug,
  studio de captures accessible en Réglages).
- Un push sur `main` ne déclenche rien.

```powershell
# Sur demande explicite uniquement : un tag = un run CI + une release
git tag v0.2.0-beta.N
git push origin v0.2.0-beta.N
```

L'APK de la CI est signé par la clé de release (secrets GitHub) ; en local,
sans keystore, il retombe sur la clé debug et ne peut pas remplacer une
release. Détail des déclencheurs, jobs et budget :
[`.agents/workflows/ci.md`](.agents/workflows/ci.md). Process complet, arm64
et rétention : [`docs/RELEASE_ANDROID.md`](docs/RELEASE_ANDROID.md).

**Cloudflare** : Workers Builds ne fournit ni Android SDK ni Gradle, donc il ne peut pas compiler l'APK. GitHub Actions s'en charge. Cloudflare pourra en revanche héberger le fichier (R2) ou servir la future API temps réel via un Worker.

### Checks cyber en CI

Un job **security** tourne avant le build et **bloque** la release en cas d'alerte :

| Vérification | Outil | Portée |
|---|---|---|
| Secrets et clés dans le code **et l'historique git** | gitleaks | bloquant |
| Dépendances Dart avec CVE connues (via `pubspec.lock`) | osv-scanner | bloquant |
| SAST statique : `p/security-audit`, `p/owasp-top-ten`, `p/secrets` | semgrep | bloquant sur sévérité ERROR ; WARNING/INFO signalés |
| Lint Android version release (permissions, trafic en clair…) | gradle `lintRelease` | non bloquant, rapport publié |

Rapports envoyés en artefacts **`dudo-security-reports`** et **`dudo-android-lint`**. Le gate SAST ne punit que la sévérité ERROR pour éviter les faux positifs qui casserait les releases bêta ; les WARNING sont visibles dans la synthèse du job. L'application étant 100 % hors ligne, la plupart des catégories OWASP ne s'y prêtent pas : ces checks servent de garde-fous défensifs. Suivis possibles : scan de l'APK avec MobSF (OWASP MASVS / Mobile Top 10) et keystore de release signé.

## Architecture

```
lib/
  app.dart, main.dart          MaterialApp + système de palettes ambiantes
  core/
    theme/        couleurs, palettes interchangeables, typographie, ThemeData
    widgets/      fond de taverne, dés, gobelet, boutons, ornements
    deep_links.dart, navigation.dart   liens `dudo://join/CODE` → flux Rejoindre
  l10n/           sources ARB (fr = référence) ; généré dans l10n/generated/
  game/
    models/       Bid, Player, GameConfig, événements, résultat
    logic/        PerudoRules (pur), BotBrain + probabilités (pur)
    state/        GameController (ChangeNotifier, timers des bots)
  salon/          salon réseau : session WS, relais hôte, miroir invité,
                  battement de cœur, fil de chat, écrans de lobby
  screens/
    home/         signe suspendu, CTA, bord de table
    settings/     choix d'ambiance, politique de confidentialité
    setup/        équipage, difficulté, calza
    game/         table, sièges, feuille de pari, peek, révélation, fin, journal
    rules/        règles illustrées
test/
  perudo_rules_test.dart     règles (pur)
  bot_brain_test.dart        décisions et probabilités des bots
  game_flow_test.dart        parties complètes simulées
  network_salon_session_test.dart   session WS : join, reprise, seau de chat,
                             watchdog, ping/pong
  network_game_test.dart     relais/miroir des deux téléphones (fake Worker)
  salon_/widgets_/overlays/… tests widget des écrans
  two_phones_rehearsal_test.dart    répétition LIVE contre le vrai Worker
                             (aucun réseau en CI ; $env:LIVE='1' pour lancer)
```

Principes :

- `PerudoRules` et `BotBrain` ne dépendent pas de l'UI et sont testables en isolation.
- `GameController` est la seule source de vérité : phases `peek → bidding → reveal → roundOver → gameOver`, validation des coups, timers des bots, pause des bots quand un modal est ouvert.
- Les écrans écoutent le contrôleur et ne décident jamais de la légalité d'un coup.
- En salon, l'**hôte arbitre** : `HostGameRelay` diffuse des instantanés ; les invités (`GuestGameController`) sont des miroirs qui envoient des commandes — jamais la légalité.
- Interface entièrement instrumentée par `AppLocalizations` (fr référence, en idiome) ; les messages système du salon passent par un instantané ambient (`SalonSystem`).
- Les polices sont embarquées (OFL) : Alkatra (titres), Alegreya Sans (corps), Cinzel gardé pour l'inscription.

## Direction artistique

Taverne sombre et chaleureuse : bois, cuir, feutre vert, laiton, ivoire. **Alkatra** pour les titres (gravé à la main, brief d'identité), Alegreya Sans pour tout ce qui doit se lire pendant qu'un pirate vous ment ; Cinzel reste en réserve pour l'inscription. Le fait de main sur les palettes interchangeables (Taverne, Pavillon Debout — et demain corporate, voir #6) est dans [`lib/core/theme/app_palette.dart`](lib/core/theme/app_palette.dart). Le détail complet (palette, rôles, composants, motion, accessibilité) est dans [DESIGN.md](DESIGN.md) ; le cadre produit est dans [PRODUCT.md](PRODUCT.md), et les tokens sont aussi dans `.impeccable/design.json`.

## Suite possible

- **Troisième palette « corporate »** (#6) : la machine à ambiances est prête, la couleur cible est là.
- **Pass-and-play** sur un seul téléphone.
- statistiques persistantes, sons de dés, `privacyVersion` (#13, bonus).

## Crédits

- Code et direction visuelle : projet Dudo.
- Polices : [Cinzel](https://fonts.google.com/specimen/Cinzel) et [Alegreya Sans](https://fonts.google.com/specimen/Alegreya+Sans), SIL Open Font License (fichiers de licence dans `assets/fonts/`).
- Dés, gobelet, table, icône et splash sont dessinés dans le projet (aucune image tierce).
- Perudo / Dudo est un jeu traditionnel ; ce projet n'est affilié à aucun éditeur.
