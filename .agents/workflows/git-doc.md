# Workflow git et documentation

**Version :** 1
**Dernière mise à jour :** 2026-12-20

## Dépôts et branche

- Quatre dépôts : `dudo-android`, `dudo-ios`, `dudo-worker`, `dudo-business`
  (organisation GitHub `SuperCloud-fr`), tous sur `main`.
- **Convention Dudo** : commits directs sur `main`, en français, puis
  `git push origin main`. C'est différent du workflow PR/squash de Khloris ;
  ne pas l'imposer ici sans décision explicite.
- Un changement qui touche plusieurs dépôts = un commit par dépôt concerné,
  dans le même enchaînement. Exemple : une fonctionnalité Android + doc store
  → commit `android` puis commit `business`.
- La CI étant tags-only, un push sur `main` ne déclenche rien. Vérifier
  malgré tout qu'aucun run inattendu n'est parti.

## Messages de commit

- En français, à l'impératif ou nominal, sans tiret cadratin, une ligne
  courte qui dit le quoi. Exemples réels : `Réglages : nom de pirate
  personnalisable (solo, salons)`, `CI : ne lancer que sur tag de release
  ou à la main`, `Menage : doc vide supprimee, captures archivees`.
- Pas de secret, pas de donnée personnelle dans un message.

## Documentation

- **Une seule source de vérité par sujet** : conformité/fiches/captures dans
  `business/`, code et procédures de build dans chaque dépôt, règles de
  travail dans `.agents/`.
- Toute tâche met à jour la doc **dans le même changement** : README,
  `RELEASE_NOTES.md`, `docs/` du dépôt, puis `context.md`/`decisions.md` si
  l'état ou une décision change.
- `.agents/` vit à la racine du workspace (non versionnée) et est **copié
  dans les quatre dépôts**. Après toute modification d'un fichier de
  `.agents/` :

  ```powershell
  $src = "C:\Users\Clément Vuillermoz\Documents\GitHub\dudo\.agents"
  foreach ($repo in @("android","dudo-ios","worker","business")) {
      $dst = "C:\Users\Clément Vuillermoz\Documents\GitHub\dudo\$repo\.agents"
      Copy-Item "$src\*" $dst -Recurse -Force
  }
  ```

  Puis commiter chaque dépôt.

## Fichiers non suivis et nettoyage

- **Ranger plutôt que supprimer** : un fichier non suivi utile va dans un
  dossier d'archive ou `docs/archive/` du dépôt concerné.
- Exception : un script jetable obsolète ou un doublon vide peut être
  supprimé, en le disant dans le commit et le résumé.
- Avant de supprimer un dossier (clone, archive), vérifier qu'il ne contient
  aucune information unique (git log, fichiers non suivis, docs). Le
  consigner dans `.agents/context.md` si c'est notable.
- Les caches et temporaires locaux (cache Pub, brouillons) vont dans
  `android/temp/` (ignoré) et n'entrent jamais dans un commit.

## Blocages

- Un blocage externe se consigne dans **l'issue du dépôt concerné** et dans
  la doc (`context.md`, `docs/APPSTORE.md`, etc.) : cause, impact, reprise.
- Exemples : issue `dudo-ios#3` (compte Apple Developer), blocage Anisette
  du 2026-12-19 (attendre la prochaine release xtool).

## Avant de pousser

Voir `.agents/checklists/pre-commit.md`. En résumé : `git status` propre,
pas de secret, tests/analyse pertinents, doc à jour, chemins vérifiés.
