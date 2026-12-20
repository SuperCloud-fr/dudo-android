# Checklist avant commit

**Version :** 1
**Dernière mise à jour :** 2026-12-20

## État du dépôt

- [ ] `git status` lu dans chaque dépôt touché : seuls les fichiers voulus
      sont suivis (pas de `build/`, `temp/`, `.pub-cache/`, `.env`, log,
      binaire ou secret).
- [ ] Aucun `.agents/` local désynchronisé : si un fichier de `.agents/` a
      changé, il est recopié dans les quatre dépôts.
- [ ] Aucun secret dans le diff (clé Resend, mot de passe, token Apple,
      keystore). En cas de doute : `git diff --cached | Select-String -Pattern
      "re_|secret|password|token"`.

## Vérifications techniques (selon le dépôt touché)

- [ ] **Android** : `dart analyze` puis `flutter test` (avec `PUB_CACHE`
      ASCII et jonction, voir `workflows/android.md`). Si l10n changée :
      `flutter gen-l10n` exécuté et fichiers générés à jour.
- [ ] **iOS** : `swift test` dans `DudoKit` (WSL) et `xtool dev build`
      si l'app a changé. Projet Xcode de CI régénéré si structure modifiée
      (`./ci/regenerate.sh`).
- [ ] **Worker** : `tsc --noEmit` puis `vitest run` (appels `node` directs).
- [ ] **Business** : liens et chemins vérifiés, comptes de caractères des
      fiches store inchangés si les textes bougent.

## Documentation

- [ ] README, `RELEASE_NOTES.md`, `docs/` du dépôt mis à jour dans le même
      changement que le code.
- [ ] `.agents/context.md` / `.agents/decisions.md` mis à jour si l'état,
      une release, un blocage ou une décision change.
- [ ] Chaque chemin/commande cité existe ou a été exécuté ; sinon marqué
      `À CONFIRMER (date)`.
- [ ] Issue ouverte ou commentée pour tout blocage externe (cause, impact,
      reprise).

## Commit et push

- [ ] Message en français, clair, sans secret.
- [ ] Un commit par dépôt concerné.
- [ ] `git push origin main` puis vérifier qu'aucun run CI n'est parti
      (tags-only).
- [ ] Résumé à l'utilisateur : fichiers modifiés, commandes vérifiées,
      points `À CONFIRMER`, actions d'état effectuées ou non.
