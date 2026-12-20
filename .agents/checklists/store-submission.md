# Checklist soumission store

**Version :** 1
**Dernière mise à jour :** 2026-12-20

Ne rien cocher sans preuve (console, capture, run). Les étapes console ne
sont pas automatisées ici.

## Google Play

- [ ] Type de compte vérifié (Personnel / Organisation) : si personnel,
      **test fermé 12 testeurs / 14 jours** (durée incompressible,
      `À CONFIRMER (2026-12-20)`).
- [ ] Vérification du développeur et Play App Signing activés.
- [ ] App créée : `Dudo — Perudo de taverne`, jeu, gratuit, FR par défaut.
- [ ] **AAB à jour** importé : la bêta 51 ne contient pas les correctifs
      postérieurs visibles sur les captures (pacos wild, « You », nom de
      pirate) ; décider le tag bêta 52 avant (`À CONFIRMER`).
- [ ] Fiche : textes de `business/docs/fiche-store.md`, catégorie Jeux,
      e-mail `hello@supercloud.fr`, URL politique.
- [ ] Assets : `business/store/screenshots/play/icon-512.png`,
      `feature-graphic-1024x500.png`, `phone/fr` et `phone/en` (8 captures).
- [ ] App content : accès sans restriction, publicités non, public cible 13+,
      actualités/COVID non, suppression par e-mail.
- [ ] Data Safety : `business/docs/declarations-donnees.md` (collecte sans
      partage, chiffrement en transit, 12 mois pour l'audit).
- [ ] Classement IARC : jeux d'argent simulés oui (pas d'argent réel),
      interactions entre utilisateurs oui, Teen attendu.
- [ ] Test fermé lancé et 14 jours complets ; feedback traité.
- [ ] Production : notes de version, déploiement progressif.

## App Store

**Bloqué** tant qu'aucun compte Apple Developer n'existe (issue `dudo-ios#3`).

- [ ] Compte Apple Developer Program créé.
- [ ] Certificat Apple Distribution (openssl) et profil App Store créés ;
      Associated Domains actif sur `com.dudo.dudo`.
- [ ] 7 secrets GitHub posés (`dudo-ios/docs/APPSTORE.md`).
- [ ] Archive signée exportée et envoyée (TestFlight).
- [ ] Fiche FR/EN (`fiche-store.md`), captures 6,9″
      (`business/store/screenshots/app-store/`).
- [ ] App Privacy (`declarations-donnees.md`), âge 13+ avec UGC et gambling
      simulé, statut trader DSA.
- [ ] Notes de review : pas de compte, solo/découverte, multi avec bots,
      chemin Signaler/Bloquer, URLs.

## Après soumission

- [ ] Consigner la date, la version et le résultat dans
      `business/docs/conformite-store.md` et `.agents/context.md`.
- [ ] Répondre aux avis et suivre le digest quotidien des signalements.
