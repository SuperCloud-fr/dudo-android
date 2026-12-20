# Workflow iOS : build, tests, installation sur l'iPhone

**Version :** 1
**Dernière mise à jour :** 2026-12-20
**Dépôt :** `dudo-ios/`

## Préconditions

1. **Vérifier l'appareil avant de demander quoi que ce soit** (WSL ne voit
   pas usbmuxd directement, le relais est `172.31.0.1:27016`) :

   ```bash
   wsl -e bash -lc "export USBMUXD_SOCKET_ADDRESS=172.31.0.1:27016; idevice_id -l"
   ```

   Attendu : `00008130-000E75261AE0001C`. Si la sortie est vide, l'iPhone
   n'est pas branché/déverrouillé/autorisé : s'arrêter là et le signaler.
2. `xtool` 2.0.0-beta.4 installé dans WSL (`/usr/local/bin/xtool`), projet
   synchronisé dans `~/dudo-ios`.
3. Un build iOS ne demande pas de compte Apple Developer pour compiler, mais
   l'installation sur l'iPhone passe par les services Apple (provisionnement).

## Compiler et installer (procédure vérifiée)

```bash
# Synchronisation Windows -> WSL (le dossier xtool/ local n'est pas touché)
wsl -e bash -lc "rsync -a --delete --exclude .build/ --exclude .git/ --exclude xtool/ \
  '/mnt/c/Users/Clément Vuillermoz/Documents/GitHub/dudo/dudo-ios/' ~/dudo-ios/"

# Build
wsl -e bash -lc "cd ~/dudo-ios && xtool dev build"

# Installation sur l'iPhone
wsl -e bash -lc "export USBMUXD_SOCKET_ADDRESS=172.31.0.1:27016; \
  cd ~/dudo-ios && xtool dev run --usb --udid 00008130-000E75261AE0001C"
```

Attendu : `Build completed` puis `[Installing] 100%` et `[Verifying] 100%`.
`DebugserverClient.Error.unknown` après le lancement est bénin (voir README).

Tests de logique (DudoKit, Linux/WSL) :

```bash
wsl -e bash -lc "cd ~/dudo-ios/DudoKit && swift test"
```

Dernier résultat connu : 93 tests verts (2026-12-12). La CI Linux utilise
`swift build/test --build-system native`.

## Diagnostic si xtool échoue

| Symptôme | Cause | Action |
|---|---|---|
| `POST https://mac-ani.jkcoxson.com/v3/get_headers failed: HTTP 502` ou timeout, sur `devices`, `profiles`, `bundleIds` ou `certificates` | Le serveur Anisette externe utilisé par xtool (OmnisetteADIProvider, URL par défaut dans `~/xtool-src/Sources/XKit/GrandSlam/Anisette/OmnisetteADIProvider.swift`) est indisponible | **Attendre la prochaine release de xtool** (décision D-016). Ce n'est pas un problème de projet ni d'iPhone. Ne pas réinstaller xtool ni modifier son cache |
| `There are no current IOS devices on this team matching the provided device IDs` | L'API Apple ne voit pas l'appareil dans l'équipe, ou la session Apple est dégradée par l'Anisette | Vérifier `xtool auth status` (Team `8W3G93NM3B`), réessayer quand l'Anisette répond |
| `idevice_id -l` vide | Relais usbmuxd ou câble/verrouillage | Vérifier l'export `USBMUXD_SOCKET_ADDRESS`, débrancher/rebrancher, déverrouiller et « faire confiance » |
| Message demandant `Xcode.xip` | Utilisation d'un ancien binaire de `~/xtool-backup` | Ne pas utiliser ces versions ; rester sur `xtool` 2.0.0-beta.4 |

Constat du 2026-12-19 : l'appareil est bien détecté par `idevice_id`, le
build passe, seule l'étape de provisionnement échoue à cause du 502. Aucun
contournement retenu.

## CI et App Store

- Build macOS non signé validé le 2026-12-12 (run 49007706607) via
  `.github/workflows/ios-build.yml` (tags `ios-v*` ou manuel).
- Signature, TestFlight et App Store Connect sont **bloqués par l'absence de
  compte Apple Developer** (issue `dudo-ios#3`). Procédure de reprise :
  `dudo-ios/docs/APPSTORE.md`.
- Régénérer le projet Xcode de CI après un changement de structure :
  `./ci/regenerate.sh`.

## Mettre à jour la doc ensuite

- Procédure ou blocage modifié : ce fichier, `dudo-ios/README.md` ou
  `dudo-ios/docs/APPSTORE.md`, puis recopier `.agents/` dans les quatre
  dépôts.
