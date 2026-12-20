# Glossaire Dudo

**Version :** 1
**Dernière mise à jour :** 2026-12-20

## Jeu

| Terme | Sens |
|---|---|
| **Dudo** | Nom de l'app (et du Perudo de taverne). Aussi le coup « je doute » |
| **Paco** | Dé de valeur 1, joker pour toutes les faces sauf les paris sur les pacos |
| **Palifico** | Manche spéciale quand un joueur n'a plus qu'un dé : la face du premier pari est verrouillée |
| **Calza** | Pari optionnel sur le compte exact, fait gagner un dé (max 5) |
| **Salsa** | Règle optionnelle : n'importe quel joueur peut surenchérir hors tour |
| **Gobelet mystère** | Règle optionnelle : un gobelet supplémentaire, avec autant de dés que le mieux fourni ; compte dans les paris, ne parie jamais |
| **Manche** | Une donne, du peek à la révélation |
| **Peek** | Moment où chaque joueur lève son gobelet en privé |
| **Révélation** | Écran qui montre tous les dés et tranche le Dudo ou la Calza |
| **Salon** | Table multijoueur identifiée par un code à 6 caractères |
| **Hôte** | Téléphone qui arbitre le salon (moteur et snapshots) |
| **Invité** | Miroir d'un salon, envoie des commandes |
| **Siège** | Place à la table (0 à 5), siège 0 = hôte |
| **Pirate / flibustier** | Joueur (humain ou bot) ; « nom de pirate » = pseudo du joueur |

## Technique

| Terme | Sens |
|---|---|
| **DudoKit** | Sous-package SwiftPM de `dudo-ios` : règles, PRNG, protocole, snapshots, testable sur Linux |
| **HostEngine** (iOS) / **GameController** (Android) | Moteur autoritaire d'une table |
| **HostGameRelay** | Relais hôte côté Android (et Swift équivalent) qui diffuse les snapshots |
| **GuestTable** | Vue miroir d'une table côté invité (iOS) |
| **Snapshot** | État de table envoyé par l'hôte (phase, joueurs, pari, journal, issue) |
| **Seed** | Graine de manche ; les dés sont dérivés localement, jamais transmis |
| **SalonFeed** | Fil du lobby (messages, réactions, système) |
| **Worker** | Cloudflare Worker `dudo-worker`, route `https://dudo.supercloud.fr` |
| **Durable Object** | `SalonDurableObject`, un par code de salon |
| **D1** | Base Cloudflare `dudo-audit`, table `audit_events` |
| **Digest** | Résumé quotidien des signalements envoyé par Resend à 07:00 UTC |
| **Resend** | Sous-traitant d'envoi d'e-mail du digest |
| **UGC** | Contenu généré par les utilisateurs (chat de salon) |
| **AAB** | Android App Bundle, format exigé par Play |
| **TestFlight** | Distribution bêta iOS (bloquée sans compte Apple Developer) |
| **Data Safety** | Formulaire Google Play des données collectées |
| **App Privacy** | Formulaire App Store Connect des données collectées |
| **Trader / DSA** | Statut de professionnel (UE/UK) à déclarer dans App Store Connect |
| **Feature graphic** | Bannière Play 1024×500 |
| **Studio de captures** | Écran DEBUG qui rend les vrais écrans en PNG + ZIP |
| **Junction** | Lien de dossier Windows (`mklink /J`) vers un chemin ASCII pour les builds locaux |
