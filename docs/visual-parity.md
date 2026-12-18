# Parité visuelle Android ↔ iOS

> Chantier d'alignement visuel. **Android est la référence** (app d'origine,
> D.A. la plus mûre) ; iOS s'aligne, sauf décision explicite contraire.
> Un écran est « aligné » quand, sur un même téléphone, la hiérarchie, les
> tokens (couleurs, typo, espacements, rayons) et les composants sont
> identiques — pas seulement « dans le même esprit ».

## 1. Méthode

1. Un écran = une PR. Avant/après en captures, Android et iOS côte à côte.
2. On ne touche pas à la logique : uniquement présentation et tokens.
3. Ordre : tokens partagés → Accueil → Table → Révélation/Fin → Setup →
   Règles → Salon → Réglages → Peek → Chat/Journal → Découverte.
4. Critère de recette : mêmes marges, mêmes tailles de titre, mêmes
   boutons, même ordre de lecture, même comportement à 1,3× de police.

## 2. Tokens

### Couleurs — déjà alignées

Les palettes `tavern` et `pavillon` ont **les mêmes valeurs hex** des deux
côtés (`app_palette.dart` / `AppPalette.swift`) : bois, cuir, laiton, feutre,
parchemin, sang, ivoire, accents d'équipage. Aucun travail de couleur, sauf
écarts ponctuels introduits dans une vue.

### Typographie — alignée

Android centralise les rôles dans `AppTypography.textTheme()`. iOS utilise
désormais la même échelle via `AppType` (`Sources/dudo/Theme/AppTypography.swift`) :
`displayXL 62`, `displayL 54`, `displayM 38`, `displayS 28`,
`screenTitle 25`, `cardTitle 21`, `subtitle 18`, `bodyLarge 17`, `body 15`,
`bodySmall 13`, `labelLarge 13`, `label 11`, `labelSmall 10`, `caption 8`.

Les tailles hors échelle restantes sont des cas locaux assumés (7-9 pt des
sièges, chiffres de révélation, pastilles) : à traiter écran par écran si
un écart visuel se voit.

Échelle cible (à appliquer aux deux apps) :

| Rôle | Police | Taille | Interligne | Tracking |
|---|---|---|---|---|
| Display XL (enseigne) | Alkatra | 62 | 1.0 | 10 |
| Display L | Alkatra | 54 | 1.05 | 8 |
| Display M | Alkatra | 38 | 1.05 | 5 |
| Titre d'écran | Alkatra | 25-28 | 1.05 | 2-3 |
| Titre de carte | Alkatra | 18-21 | 1.1 | 1.2-1.6 |
| Titre de section (label) | Alkatra | 10-13 | 1.0 | 1.8-2.6 |
| Body large | Alegreya Sans | 17 | 1.45 | 0 |
| Body | Alegreya Sans | 15 | 1.45 | 0 |
| Body small | Alegreya Sans | 13 | 1.4 | 0 |
| Label | Alegreya Sans | 10-11 | 1.0 | 0.8-1.2 |

Actions concrètes :
- remplacer les tailles iOS ad hoc par cette échelle (constantes nommées) ;
- vérifier les tailles Flutter hors `textTheme` (ex. `inscription(size: 21)`
  sur l'accueil, `size: 22` du journal) ;
- même graisse pour les mêmes rôles (w700 pour l'inscription, w400 body).

### Espacements, rayons, largeurs

`AppSpace` est **déjà identique** : 4/8/12/16/24/32/48, rayons 10/16/24/999.

| Constante | Android | iOS | Action |
|---|---|---|---|
| Largeur accueil | 430 | 430 | — |
| Largeur contenu | 600 (Réglages) | 560 | unifier 560 |
| Largeur table | 760 | 760 | — |
| Touche min. | 48 | 42 (boutons ronds) | iOS → 44 min. Apple, 48 pour les actions de table |

### Mouvement

Durées observées : 200-280 ms (transitions de cartes), 650 ms (levée du
gobelet), 6,4 s (balancement de l'enseigne). À figer dans un tableau partagé
et à réutiliser tel quel.

## 3. Écrans

### Accueil

| Android (référence) | iOS (état) | Écart |
|---|---|---|
| Label « TAVERNE », enseigne 360 max, **tagline 21 + sous-titre**, boutons `JOUER` (or) puis `SALONS` (fantôme), `MODE DÉCOUVERTE`, liens Règles/Réglages, **rangée de dés + « 2 à 6 joueurs »**, bord de table | Label, enseigne 320, une seule tagline 17, boutons `CRÉER` + `REJOINDRE` (or), `SOLO`, découverte, Règles/Réglages compacts, bord de table | **IA différente** : pas de hub Salons, pas de sous-titre ni de badge joueurs, deux CTA or au lieu d'un |

Décision requise : garder le hub « Salons » Android (alors iOS ajoute un
écran hub) **ou** adopter les deux CTA directs iOS (alors Android les remonte
et le hub disparaît). Recommandation : hub Android (moins de choix sur
l'accueil, une seule entrée réseau).

### Setup solo

| Android | iOS | Écart |
|---|---|---|
| Stepper d'équipage + **roster 6 sièges** avec « au repos », résumé « À bord : toi et N pirates », 3 interrupteurs (calza/salsa/mystère), lien règles | Médaillons des seuls bots choisis, pas de résumé ni de sièges au repos, mêmes 3 interrupteurs, lien règles | iOS : roster complet + résumé + sémantique des sièges à ajouter |

### Règles

Aligné : hero + showcase des dés, sections **numérotées** avec disques laiton,
exemple d'annonce en citation, puces de conversion, **cartes d'appel** (pacos,
calza) et **verdicts Dudo** en deux cartes, citation finale et CTA « Compris ».

### Réglages

Aligné sur Android : grand titre « L'ambiance » + accroche, **cartes d'ambiance
avec aperçu miniature** (bois, feutre, cuir, dé ivoire), état « Sélectionnée /
Choisir cette ambiance », confidentialité. La langue suit la langue du
téléphone sur les deux apps (plus de sélecteur iOS). Le bloc version a été
retiré : les deux apps n'affichent plus de version (elle vit dans les releases).

### Table de jeu

| Android | iOS | Écart |
|---|---|---|
| Barre haute compacte + table fixe, barre d'action basse, chat ancré bas-droite, bouton journal, sièges `PlayerSeat` avec pips/points de réflexion | `SalonTopBar` (titre + connexion + fermer), colonne scrollable (adversaires, feutre, plateau, actions), chat/journal en haut | **Structure différente** : iOS scrolle là où Android tient une table fixe ; barres et ancrage du chat diffèrent |

C'est l'écran le plus structurant : décider d'abord si iOS adopte la table
fixe Android (recommandé pour la parité) ou si Android adopte le scroll iOS.

### Peek

Les deux sont plein écran (gobelet, feutre, main). Écarts de tailles et
d'ornements (lueur, coutures, position du bouton). À aligner une fois la
table choisie.

### Révélation / Fin de partie

| Android | iOS | Écart |
|---|---|---|
| Voile plein écran, sceau de cire, cartes verdict, rôles + compte par joueur, conséquence personnalisée, fin avec médaillon + stats | Même intention depuis le dernier alignement (sceau, rôles, comptes, stats) mais composition en carte dans un scroll | À aligner visuellement : tailles, cartes verdict, place du sceau, footer |

### Salon (créer / rejoindre / lobby)

Hub aligné (iOS passe par « Salons multijoueurs », comme Android), fil complet
dans le lobby (plus de limite à 10), ordre guests aligné : joueurs → « la table
arrive » → feed. Carte de code partagée : code 34 pt tracké, carte cuir, quatre
actions rondes de 44 pt (partage, SMS, mail, WhatsApp) + copie.

### Chat / Journal / Découverte

- Chat : même contenu (phrases, réactions, fable), présentation différente
  (feuille iOS vs feuille Android) ; aligner en-tête, ordre et tailles.
- Journal : même contenu, libellés proches ; aligner les lignes par manche.
- Découverte : carte iOS (médaillon personne) vs Android (même principe) ;
  aligner couleurs de scrim, tailles de titre et bouton.

## 4. Priorisation

1. **Tokens typo** (une PR par app, aucun écran touché).
2. **Accueil** (IA + badge + sous-titre).
3. **Table** (structure fixe/scroll, barres, ancrage du chat).
4. **Révélation / Fin**.
5. **Setup** (roster complet, résumé).
6. **Règles** (numérotation, showcase, CTA).
7. **Salon** (hub et fil).
8. **Réglages** (langue Android, version).
9. **Peek, Chat/Journal, Découverte** (finitions).

## 5. État de référence

- Icône : **alignée** (même perroquet, mêmes couleurs, foreground adaptatif
  et splash Android ; générateurs `android/tool/generate_icon.ps1` et
  `dudo-ios/tool/generate_app_icon.ps1`).
- Palettes : **alignées**.
- Espacements/rayons : **alignés**.
- Typographie : **échelle commune en place** (`AppType` iOS, `textTheme`
  Android) ; quelques tailles locales restent à traiter écran par écran.
- Écrans : accueil, table, setup, règles, réglages, hub et lobby invité
  alignés, y compris les finitions (cartes d'appel, partage, version).

## 6. Recette d'un écran aligné

- [ ] Mêmes tokens (couleurs, typo, espacements, rayons).
- [ ] Même ordre de lecture et mêmes composants.
- [ ] Même comportement à 1,3× de police et en mode « réduire les animations ».
- [ ] Captures Android/iOS ajoutées (studio de captures, `docs/screenshot-studio.md` ;
  les anciennes captures d'avant l'UGC sont dans `docs/archive/screenshots-2026-12/`).
- [ ] Aucun texte tronqué sur un petit téléphone (360×640 Android, SE iOS).
