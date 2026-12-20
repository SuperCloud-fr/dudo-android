# Workflow Worker : tests, secrets, déploiement, D1, digest

**Version :** 1
**Dernière mise à jour :** 2026-12-20
**Dépôt :** `dudo-worker` (`worker/`)

## Préconditions

- Node.js dans `C:\Program Files\nodejs\node.exe` (v26.13.0 constaté).
- PowerShell bloque `npx.ps1` / `npm.ps1` (politique d'exécution) : **appeler
  `node` directement** sur les scripts installés dans `node_modules`.
- `wrangler` 4.x est une dépendance locale ; les commandes se lancent depuis
  `worker/`.
- Toute commande qui écrit (`deploy`, `secret put`, `d1 execute ... DELETE`,
  `__scheduled`) est une **action d'état** : l'annoncer.

## Tests et typecheck

```powershell
cd "C:\Users\Clément Vuillermoz\Documents\GitHub\dudo\worker"
& "C:\Program Files\nodejs\node.exe" node_modules\typescript\bin\tsc --noEmit
& "C:\Program Files\nodejs\node.exe" node_modules\vitest\vitest.mjs run
```

Attendu : aucune erreur TypeScript ; `Test Files 8 passed (8)`,
`Tests 97 passed (97)` (dernier résultat : 2026-12-12).

## Déploiement

```powershell
& "C:\Program Files\nodejs\node.exe" node_modules\wrangler\bin\wrangler.js deploy
```

Attendu : `Uploaded dudo-worker`, `Deployed dudo-worker triggers`,
`dudo.supercloud.fr (custom domain)`, `schedule: 0 7 * * *`, `Version ID`.
Le sous-domaine `workers.dev` est fermé (`workers_dev: false`) : seul le
domaine custom sert l'API et le site.

En CI, le job `deploy` de `worker/.github/workflows/ci.yml` ne tourne que si
le workflow est lancé sur `main` **et** `vars.CLOUDFLARE_DEPLOY_ENABLED` vaut
`true` ; en pratique le déploiement est manuel (commande ci-dessus).

## Secrets et variables

| Nom | Type | Où | Rôle |
|---|---|---|---|
| `HEALTH_TOKEN` | secret | `wrangler secret list` | Protège `/health` |
| `RESEND_API_KEY` | secret | posé le 2026-12-12 | Envoi du digest quotidien par Resend |
| `DIGEST_TO` | var (`wrangler.jsonc`) | `hello@supercloud.fr` | Destinataire(s) du digest, séparés par des virgules |
| `MAIL_FROM` | var (`wrangler.jsonc`) | `Dudo <hello@supercloud.fr>` | Expéditeur Resend |

- Lister les secrets : `node node_modules/wrangler/bin/wrangler.js secret list`
  (n'affiche que les noms).
- Poser la clé Resend (interactif, ne jamais l'écrire dans un fichier ni un
  log) : `node node_modules/wrangler/bin/wrangler.js secret put RESEND_API_KEY`.
- Sans `RESEND_API_KEY`, le cron tourne mais n'envoie rien, sans erreur.

## Cron et digest quotidien

- `wrangler.jsonc` : `triggers.crons = ["0 7 * * *"]` (07:00 UTC, 08:00
  Paris en hiver).
- Handler `scheduled` dans `src/index.ts` → `sendDailyDigest` (`src/digest.ts`) :
  lit les lignes `event = 'report'` des dernières 24 h dans D1, construit un
  texte et un HTML échappé, envoie par Resend, journalise
  `{"event":"digest","count":N,"id":"..."}`. Aucun e-mail s'il n'y a aucun
  signalement.
- Tester le cron à la main (consomme un envoi réel et des minutes, annoncer) :

  ```powershell
  # Terminal 1 : serveur local relié au vrai Worker
  & "C:\Program Files\nodejs\node.exe" node_modules\wrangler\bin\wrangler.js dev --remote --test-scheduled --port 8799
  # Terminal 2 : déclenche le cron
  Invoke-WebRequest -Uri "http://127.0.0.1:8799/__scheduled?cron=0+7+*+*+*" -UseBasicParsing
  # puis arrêter le processus dev
  ```

  Vérifié le 2026-12-12 : `GET /__scheduled 200 OK`, mail reçu.

## Base D1 `dudo-audit` (binding `AUDIT`)

Table `audit_events` : `ts`, `event`, `code`, `seat`, `name`, `ip`, `chars`,
`text`. Rétention 365 jours, purge `DELETE ... WHERE ts < ?` à chaque
écriture. Le chat conforme n'est jamais conservé ; seuls les messages
refusés par la modération et les messages **signalés** le sont.

Ligne `report` : `name` = signaleur, `seat` = siège du signaleur, `ip` =
IP de l'auteur du message signalé si encore connecté (`unknown` sinon),
`text` = JSON compact :

```json
{"clientId":"...","author":"Mousse","reason":"Autre","message":"texte visé"}
```

L'IP du signaleur n'est pas conservée. `audit_events` a été vidée le
2026-12-12 (0 ligne) ; toute nouvelle ligne est réelle.

Lire / nettoyer :

```powershell
# Derniers signalements
& "C:\Program Files\nodejs\node.exe" node_modules\wrangler\bin\wrangler.js d1 execute dudo-audit --remote --json `
  --command "SELECT ts, code, seat, name, ip, text FROM audit_events WHERE event = 'report' ORDER BY ts DESC LIMIT 5"

# Supprimer une entrée précise (action d'état, annoncer)
& "C:\Program Files\nodejs\node.exe" node_modules\wrangler\bin\wrangler.js d1 execute dudo-audit --remote --json `
  --command "DELETE FROM audit_events WHERE event = 'report' AND ts = <ts>"
```

`VACUUM` n'est pas supporté par D1 (échec constaté). Les lignes supprimées
disparaissent immédiatement des requêtes.

## Site servi par le Worker

`/`, `/politique-de-confidentialite`, `/regles-de-conduite`,
`/.well-known/assetlinks.json`, `/.well-known/apple-app-site-association`.
Sous-traitants déclarés : Cloudflare et Resend, transferts hors UE encadrés
par les clauses contractuelles types.

## Pièges connus

- Un `POST /api/v1/salons` sans en-tête `User-Agent` Dudo depuis un script
  de test peut recevoir un `403` du WAF Cloudflare (page HTML) : utiliser
  `User-Agent: Dudo/1 (Android)`.
- Le rate limiting edge peut renvoyer `429` avec `retry-after` si un script
  enchaîne les créations de salon.
- Ne jamais commiter de clé Resend ni la sortie d'un `secret` dans un log.

## Mettre à jour la doc ensuite

- Comportement, secret, route ou cron modifié : `worker/README.md` et, si
  c'est une règle de travail, ce fichier puis recopie de `.agents/` dans
  les quatre dépôts.
