# Workflow iOS : build, tests, installation sur l'iPhone

**Version :** 2
**Dernière mise à jour :** 2026-12-21
**Dépôt :** `dudo-ios/`
**Source du RETEX xtool :** `khloris/ios/docs/audits/2026-12-21-xtool-anisette-provisioning.md`
et `khloris/ios/docs/install-iphone.md`.

## Prérequis xtool (RETEX du 2026-12-21)

- **xtool 2.0.0-beta.5 minimum** : le défaut Anisette est `ani.sidestore.io`,
  surchargeable par `XTL_OMNISETTE_URL`. La beta.4 avait l'ancienne URL en
  dur (`mac-ani.jkcoxson.com`, tombée en 502 le 2026-12-19).
- **Toolchain Swift complet dans le `PATH`** (pas les shims swiftly), sinon
  `no such module 'PackageDescription'` pendant `xtool dev build` :

  ```bash
  export PATH=/home/clem/.local/share/swiftly/toolchains/6.4.1/usr/bin:$PATH
  ```

- Le relais usbmuxd WSL : `export USBMUXD_SOCKET_ADDRESS=172.31.0.1:27016`.
- Compte Apple gratuit : certificat et profil de développement valables
  **7 jours** (profil `XTL profile ...` expiré constaté le 2026-12-30 après
  création le 2026-12-21) ; relancer `xtool dev run` pour re-signer et
  réinstaller. L'app reste installable par ce biais sans compte payant.
- Ne pas utiliser les anciens binaires de `~/xtool-backup` (ils réclament
  `Xcode.xip`).

## Ordre : build d'abord, téléphone ensuite

1. **Synchroniser et compiler sans mobiliser le téléphone** :

   ```bash
   wsl -e bash -lc "export PATH=/home/clem/.local/share/swiftly/toolchains/6.4.1/usr/bin:/usr/local/bin:/usr/bin:/bin; \
     rsync -a --delete --exclude .build/ --exclude .git/ --exclude xtool/ \
     '/mnt/c/Users/Clément Vuillermoz/Documents/GitHub/dudo/dudo-ios/' ~/dudo-ios/; \
     cd ~/dudo-ios && xtool dev build"
   ```

   Attendu : `Build completed`, `Wrote to /home/clem/dudo-ios/xtool/dudo.app`.

2. **Vérifier l'appareil seulement ensuite** (le demander s'il est absent) :

   ```bash
   wsl -e bash -lc "export USBMUXD_SOCKET_ADDRESS=172.31.0.1:27016; idevice_id -l; idevicepair validate"
   ```

   Attendu : `00008130-000E75261AE0001C` et `SUCCESS: Validated pairing`.
   Si `No device found` alors que Windows voit l'iPhone, relancer le relais
   usbmuxd (voir `khloris/ios/docs/install-iphone.md`, section « Avant de
   lancer »).

3. **Installer et lancer** :

   ```bash
   wsl -e bash -lc "export PATH=/home/clem/.local/share/swiftly/toolchains/6.4.1/usr/bin:/usr/local/bin:/usr/bin:/bin; \
     export USBMUXD_SOCKET_ADDRESS=172.31.0.1:27016; cd ~/dudo-ios; \
     xtool dev run --usb --udid 00008130-000E75261AE0001C"
   ```

   Attendu : `Build completed`, `Provisioning`, `Signing`, `[Installing] 100%`,
   `[Verifying] 100%`. Vérifié le 2026-12-21 avec beta.5.
   Ne pas lancer `xtool dev` sans `run --usb --udid` : attente indéfinie
   possible (`--all` par défaut).

## Tests de logique (DudoKit)

```bash
wsl -e bash -lc "cd ~/dudo-ios/DudoKit && swift test"
```

Dernier résultat connu : 93 tests verts (2026-12-12). La CI Linux utilise
`swift build/test --build-system native`.

## Diagnostic si xtool échoue

| Symptôme | Cause | Action |
|---|---|---|
| `POST https://mac-ani.jkcoxson.com/v3/get_headers failed: HTTP 502/503` | Ancienne URL Anisette en dur (beta.4 ou antérieure) | Passer en **beta.5+** (défaut `ani.sidestore.io`) ; sur beta.5, surcharger avec `XTL_OMNISETTE_URL` si besoin |
| `DecodingError keyNotFound "X-Apple-I-MD-M"` | Serveur Anisette renvoie des en-têtes incomplets | Idem : beta.5+ / autre serveur via `XTL_OMNISETTE_URL` |
| `no such module 'PackageDescription'` | Shims swiftly au lieu du toolchain complet | Exporter `PATH=/home/clem/.local/share/swiftly/toolchains/6.4.1/usr/bin:$PATH` |
| `409 Multiple profiles found with the name 'XTL profile …'` | Profils en double laissés par des tentatives échouées (compte gratuit) | `xtool ds certificates list`, puis `xtool ds certificates revoke <id> --yes`, puis relancer `xtool dev run` (xtool recrée certificat et profil) |
| `409 There are no current IOS devices on this team matching the provided device IDs` | L'API Apple ne voit pas encore l'appareil au moment de créer le profil (ou session dégradée) | Vérifier `idevice_id -l`, puis **relancer la même commande** : le 2e passage suffit (constaté le 2026-12-30, comme dans Khloris). Vérifier `xtool auth status` si cela persiste |
| Message demandant `Xcode.xip` | Ancien binaire (`~/xtool-backup` ou build `main` 1.x) | Rester sur la release 2.0.0-beta.5 dans `/usr/local/bin/xtool` |
| `Waiting for device to be connected…` | `xtool dev` sans `--usb --udid` | Utiliser la commande complète de l'étape 3 |

`DebugserverClient.Error.unknown` après le lancement est bénin (voir README).

## CI et App Store

- Build macOS non signé validé le 2026-12-12 (run 49007706607) via
  `.github/workflows/ios-build.yml` (tags `ios-v*` ou manuel).
- Signature, TestFlight et App Store Connect sont **bloqués par l'absence de
  compte Apple Developer** (issue `dudo-ios#3`, toujours d'actualité). La
  procédure de reprise est dans `dudo-ios/docs/APPSTORE.md`.
- Régénérer le projet Xcode de CI après un changement de structure :
  `./ci/regenerate.sh`.

## Mettre à jour la doc ensuite

- Procédure, version xtool ou blocage modifié : ce fichier,
  `dudo-ios/README.md`, puis recopie de `.agents/` dans les quatre dépôts.
