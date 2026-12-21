# Décisions actées

**Version :** 1
**Dernière mise à jour :** 2026-12-20

Une décision = une ligne datée. Ne pas contredire une décision sans en
ajouter une nouvelle qui la remplace explicitement.

| Id | Date | Décision | Raison / conséquence |
|---|---|---|---|
| D-001 | 2026-11 | **Android est la référence visuelle** ; iOS s'aligne | App d'origine et D.A. la plus mûre. Les captures store gardent ce ton |
| D-002 | 2026-12 | **Langue = langue du téléphone**, FR et EN, pas de sélecteur | Même comportement Android et iOS |
| D-003 | 2026-11 | **Protocole unique** WS/HTTP entre Android, iOS et Worker ; **les dés ne transitent jamais**, ils sont dérivés de la graine | Interop totale et anti-triche |
| D-004 | 2026-11 | **Pas de compte, pas de pub, pas d'analytics, pas de tracking** | Argument produit et conformité (Data Safety, App Privacy) |
| D-005 | 2026-12-11 | **UGC** : filtre serveur, Signaler (raison) et Bloquer local sur appui long, page publique `/regles-de-conduite`, contact `hello@supercloud.fr` | Exigences Apple 1.2 et Play UGC |
| D-006 | 2026-12-12 | **Signalement enrichi** : texte visé, auteur, IP de l'auteur, 12 mois en D1 ; IP du signaleur non conservée ; **digest quotidien** Resend à 07:00 UTC | Permettre une vraie modération sans stocker le chat conforme |
| D-007 | 2026-12-12 | **Base d'audit vidée** avant lancement (1 193 lignes de test supprimées) | Repartir propre ; le cron reste silencieux les jours sans signalement |
| D-008 | 2026-12-12 | **CI tags-only** : `v*` (Android), `ios-v*` (iOS), `worker-v*` (worker), plus `workflow_dispatch` | Quota de minutes GitHub Actions presque épuisé ; macOS facturé 10× |
| D-009 | 2026-12-12 | **Ne jamais pousser de tag/release sans demande explicite** | Chaque tag déclenche un run CI et publie un artefact |
| D-010 | 2026-12-12 | Releases Android nettoyées : **seule `v0.2.0-beta.51` conservée** | Demande explicite ; allège la page Releases |
| D-011 | 2026-12-12 | **Captures** : studio iOS en DEBUG ; côté Android, **passe par `flutter test`** (émulateur WHPX/SwiftShader instable), 1080×2160, 2:1 | Reproductible sans appareil ; polices et icônes chargées dans le test |
| D-012 | 2026-12-12 | **Assets Play** : feature graphic 1024×500 générée par script, icône 512 dérivée de l'AppIcon, 8 captures FR/EN | Pas de génération d'image IA (crédit indisponible) ; rendu fidèle aux polices de l'app |
| D-013 | 2026-12-12 | **AAB signé en CI** en plus de l'APK, attaché à la release | Play n'accepte que les App Bundles |
| D-014 | 2026-12-13 | **iOS bloqué** tant qu'aucun compte Apple Developer n'existe (issue `dudo-ios#3`) | Pas de certificat, ni profil, ni TestFlight, ni App Store Connect |
| D-015 | 2026-12-19 | **Nom de pirate dans Réglages** (clé `dudo.pirateName`, 14 caractères max, vide = « Toi »/« You ») | Utilisé en solo et prérempli pour créer/rejoindre un salon ; Android persiste désormais le nom |
| D-016 | 2026-12-19 | **Anisette** : ne pas chercher de contournement, attendre la prochaine release de xtool (remplacée par D-020) | Le serveur externe `mac-ani.jkcoxson.com` est hors service (502/timeout) |
| D-017 | 2026-12-20 | **Mémoire opérationnelle** : `AGENTS.md` + `.agents/` à la racine et **copiés dans chaque dépôt** | La racine n'est pas un dépôt git ; chaque dépôt reste autoportant |
| D-018 | 2026-12-20 | **Nettoyage local** : caches `C:\pub-cache` et `C:\tools\pub-cache` supprimés ; `android/temp/` non suivi pour le cache Pub et les brouillons ; `dudo-build/` et `_archive/` supprimés | Vérifié sans information unique avant suppression |
| D-019 | 2026-12-20 | **Bêta 52 avant envoi Play** : `À CONFIRMER (2026-12-20)` | `main` contient des correctifs post-bêta 51 absents de l'AAB ; les captures les montrent |
| D-020 | 2026-12-21 | **xtool 2.0.0-beta.5 minimum** (défaut Anisette `ani.sidestore.io`, surcharge `XTL_OMNISETTE_URL`), toolchain Swift complet dans le `PATH`, build avant de demander l'iPhone, révocation du certificat en cas de 409 profils | RETEX Khloris `ios/docs/audits/2026-12-21-xtool-anisette-provisioning.md` ; installation Dudo vérifiée sur l'iPhone le 2026-12-21 |
