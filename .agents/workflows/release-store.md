# Workflow release et conformité store

**Version :** 1
**Dernière mise à jour :** 2026-12-20

## Règle

Une release (tag, publication, déploiement) se fait **uniquement sur demande
explicite**, et après avoir vérifié les tests et la doc. La CI part sur tag
(voir `ci.md`) ; un tag = un run + une release.

## Android : publier une bêta

1. Vérifier `main` propre et les tests (`dart analyze`, `flutter test`).
2. Mettre à jour la version dans `android/pubspec.yaml`
   (`0.2.0-beta.N+code`, le code build doit croître) et le haut de
   `android/RELEASE_NOTES.md`.
3. Commiter, puis taguer et pousser le tag (demande explicite) :

   ```powershell
   cd "C:\Users\Clément Vuillermoz\Documents\GitHub\dudo\android"
   git tag v0.2.0-beta.N
   git push origin main
   git push origin v0.2.0-beta.N
   ```

4. La CI attache l'APK arm64 et l'**AAB** `dudo-v0.2.0-beta.N.aab` à la
   release GitHub (secrets keystore). Attendu : run vert, deux assets.
5. Mettre à jour `.agents/context.md` (dernière release) et le résumé.

**État au 2026-12-20** : dernière release `v0.2.0-beta.51`, seule conservée.
`main` contient des correctifs post-bêta 51 (pacos wild, « You », studio,
nom de pirate) absents de l'AAB. Décider d'un tag **bêta 52** avant l'import
Play pour que l'AAB corresponde aux captures (`À CONFIRMER (2026-12-20)`).

## iOS

- Pas de tag `ios-v*` à ce jour. La CI macOS ne produit qu'un build non
  signé.
- **Blocage dur** : aucun compte Apple Developer. L'issue `dudo-ios#3` porte
  l'état et la reprise. À la création du compte : suivre
  `dudo-ios/docs/APPSTORE.md` (certificat Apple Distribution via openssl,
  profil App Store, 7 secrets GitHub, archivage, envoi, TestFlight).
- Installation sur l'iPhone : voir `ios.md` (blocage Anisette transitoire,
  attendre la prochaine release de xtool).

## Worker

Déploiement manuel documenté dans `worker.md`. Un tag `worker-v*` ne
déploie pas automatiquement ; ne pas en pousser sans demande.

## Conformité et fiches store (source de vérité dans `business/`)

| Sujet | Fichier |
|---|---|
| Audit conformité, verdict, blocages | `business/docs/conformite-store.md` |
| Réponses Data Safety (Play) et App Privacy (Store), âge, notes de review, trader | `business/docs/declarations-donnees.md` |
| Fiche FR/EN App Store et Play, mots-clés, descriptions, notes de review | `business/docs/fiche-store.md` |
| Pas-à-pas console Play, IARC, test fermé, production | `business/docs/play-submission.md` |
| Captures, icône 512, feature graphic | `business/store/screenshots/` |
| Audit UI/parité, tokens | `android/docs/visual-parity.md` |

### Ce qui reste manuel (console uniquement)

- **Play Console** : type de compte (personnel = test fermé 12 testeurs /
  14 jours à confirmer), vérification développeur, création de l'app, App
  content, Data Safety, IARC (jeux d'argent simulés oui, UGC oui, Teen),
  public cible 13+, accès sans restriction, import de l'AAB, test fermé,
  production.
- **App Store Connect** (quand le compte existera) : App Privacy, âge 13+,
  statut trader DSA, captures 6,9″, notes de review.

Ne jamais annoncer « soumis » ou « publié » sans preuve de console ; si une
étape n'est pas faite, l'écrire.

## Mettre à jour la doc ensuite

- Après une release : `context.md` (dernière release), `RELEASE_NOTES.md`
  du dépôt, `business/docs/conformite-store.md` si l'état de conformité
  change, puis recopie de `.agents/` dans les quatre dépôts.
