# Dudo 0.2.0 — bêta 51 : anglais plus naturel et build Play

- **Anglais** : les annonces se lisent « 6 dice showing 3 » (au lieu de « 6 dice of 3 »).
- **Play** : la CI produit un App Bundle signé (AAB) en plus de l'APK.

# Dudo 0.2.0 — bêta 50 : signalement enrichi

- **Signalement** : le serveur conserve le texte visé, le pseudo de son auteur et l'IP de l'auteur (12 mois, journal d'audit), pour permettre une vraie modération. L'IP du signaleur n'est plus conservée.
- **Modération** : un résumé quotidien des signalements part par e-mail à l'équipe.

# Dudo 0.2.0 — bêta 49 : signaler et bloquer

- **Chat plus sûr** : un appui long sur un message propose **Signaler** (spam, insulte, harcèlement, autre) et **Bloquer** son auteur. Les messages et réactions d’un joueur bloqué sont masqués, la liste survit aux relances, et un bandeau permet de gérer les déblocages.
- **Côté serveur** : la commande `report` journalise l’identifiant du message et la raison (jamais le contenu), et la page publique `/regles-de-conduite` décrit les règles, le signalement, le blocage et le contact.
- **Réglages** : lien « Règles de conduite » dans le chat et les réglages.
- Disponible sur Android et iOS.

# Dudo 0.2.0 — bêta 48 : le WebSocket dit le bon nom

- **Correctif bêta 47** : la création de salon échouait avec « réseau indisponible ». `WebSocket.connect` ajoutait l'en-tête `User-Agent` au nom par défaut de Dart au lieu de le remplacer ; le pare-feu voyait `Dart/… , Dudo/1 (Android)` et refusait le handshake.
- **Client dédié** : le WebSocket utilise désormais un `HttpClient` qui porte `Dudo/1 (Android)`, sans concaténation. Création et join refonctionnent avec la règle WAF active.

# Dudo 0.2.0 — bêta 47 : l'app dit qui elle est

- **User-Agent signé Dudo** : l'app s'annonce désormais `Dudo/1 (Android)` sur la création de salon, les sondes de code, la sonde réseau et le WebSocket. Même identité côté iOS (`Dudo/1 (iOS)`).
- **Aucun changement visible** : c'est une porte d'entrée pour le pare-feu Cloudflare, qui pourra écarter les scanners et les navigateurs sans toucher aux joueurs.
- **À déployer avant la règle WAF** : les versions antérieures ne portent pas encore ce nom ; la règle ne sera activée qu'une fois cette bêta installée.

# Dudo 0.2.0 — bêta 46 : le Vieux Mousse montre le jeu

- **Mode découverte** : depuis l’accueil, une partie solo contre un seul bot, le Vieux Mousse, qui explique les règles une par une. Cartes contextuelles (bienvenue, tes dés, ouvrir les annonces, palifico, les trois choix) qui mettent la table en pause jusqu’à « Compris ».
- **Au premier appui** sur ANNONCER, DU DO ou CALZA, la carte des trois choix explique ce que fait chaque action, puis exécute celle que tu as touchée.
- Même contenu et même rythme que sur iPhone.

# Dudo 0.2.0 — bêta 45 : les liens ouvrent la table

- **Partage avec lien** : SMS, mail, WhatsApp et le partage système envoient désormais `https://dudo.supercloud.fr/join/CODE` en plus du code. Le destinataire clique, la table s’ouvre.
- **App Links Android** : une fois le domaine vérifié, un lien `https://dudo.supercloud.fr/join/CODE` ouvre Dudo directement, sans page intermédiaire — dans Chrome, depuis un SMS ou une app qui respecte les liens vérifiés. Firefox, lui, ne sait pas ouvrir les applications : il garde la page avec le code.
- **Vérification** : la vérification Android se fait en réseau après installation (quelques minutes). La page `/join/CODE` reste le repli pour les téléphones sans l’app.

# Dudo 0.2.0 — bêta 44 : une clé de signature stable

- **Mises à jour sans désinstallation** : l'APK est désormais signé par la même clé à chaque publication. Jusqu'ici la CI générait une clé debug neuve à chaque build : Android refusait d'installer une bêta par-dessus la précédente et le téléphone restait silencieusement sur l'ancienne version — celle d'avant le schéma `dudo://`.
- **Une dernière désinstallation** : la clé change, il faut désinstaller l'ancienne Dudo une fois avant d'installer cette bêta. Les suivantes s'installeront par-dessus.
- **Vérification** : la fiche de l'app (Paramètres Android → Applications → Dudo) affiche maintenant `0.2.0-beta.44`.

# Dudo 0.2.0 — bêta 43 : le lien qui ouvre la table

- **Invitation par lien** : le partage d'un salon envoie désormais `https://dudo.supercloud.fr/join/CODE`. La page tente d'ouvrir l'app via `dudo://join/CODE` ; si elle n'est pas installée, elle affiche le code à saisir.
- **Android reconnaît le lien** : le schéma `dudo` est déclaré ; le code est prérempli et le salon rejoint en un geste, que l'app soit fermée ou déjà ouverte.
- **Pas de salon empilé** : un lien reçu en pleine partie ramène d'abord à l'accueil puis ouvre « Rejoindre », au lieu d'ajouter une seconde table par-dessus la première.

# Dudo 0.2.0 — bêta 42 : le gobelet mystère

- **Un gobelet de plus** : nouvelle règle facultative (désactivée par défaut). Le gobelet mystère contient autant de dés que le joueur le mieux fourni. Ses dés comptent dans tous les paris et toutes les calzas, mais il ne parie jamais — impossible de le dudo.
- **Il ne perd que sur le sommet** : quand le dernier marin au plus haut compte descend, le gobelet perd un dé au deal suivant. Il n'en gagne jamais, même après une calza réussie.
- **Visible partout** : compte affiché sous « dés en jeu », détail de ses dés dans la révélation, réglage dans le setup solo et le lobby du salon (côté hôte, suivi par les invités et après une reprise).
- **Règles à jour** : le gobelet mystère a sa section dans l'écran des règles.

# Dudo 0.2.0 — bêta 41 : la salsa, hors tour

- **Salsa** : nouvelle règle facultative (désactivée par défaut). N'importe quel pirate encore à flot peut surenchérir sans attendre son tour ; si personne ne se décide, le joueur suivant dans l'ordre doit parler. Le dudo et la calza restent réservés au pirate qui a la parole.
- **Un seul interrupteur par règle** : l'écran de partie solo et le lobby du salon (côté hôte) proposent le réglage ; les invités suivent automatiquement les règles de l'hôte, y compris après une reprise en cours de partie.
- **La table le dit** : quand tu peux surenchérir hors tour, le bandeau affiche « Salsa : tu peux surenchérir hors tour » et les boutons dudo/calza disparaissent — ils appartiennent au pirate qui a la parole.
- **Règles à jour** : la salsa a sa section dans l'écran des règles.

# Dudo 0.2.0 — bêta 40 : un code inconnu le dit clairement

- **« Ce salon n'existe pas » au lieu de « injoignable »** : rejoindre un code jamais ouvert (faute de frappe, code périmé) affichait une erreur réseau et laissait croire à une panne. Le serveur expose désormais l'état public du salon ; quand aucun salon ne répond à ce code, l'app répond net : « Aucun salon n'existe avec ce code. Vérifie-le. » Réseau réellement coupé ou réponse illisible : le message d'avant reste, aucune fausse accusation.

# Dudo 0.2.0 — bêta 39 : la table qui ne regarde pas en arrière

- **Plus de retour en tour 12 à la revanche** : chaque partie porte désormais un numéro (epoch). Un téléphone qui s'était endormi à la fin d'une manche gardait le vieux cliché de la table et, en reprenant le statut d'hôte à la revanche, resuscitait la partie d'avant en plein tour 12. Un changement d'epoch jette le cliché : la nouvelle partie démarre à la manche 1.
- **Arrivée en pleine partie : la table s'ouvre toute seule** — l'attente d'une notification qui ne venait jamais (d'où l'astuce du message dans le chat pour forcer l'affichage) est morte : l'écran évalue l'ouverture dès son montage.
- **Codes de salon sans C ni G** : dans la police du titre, C et G se confondent. Les nouveaux codes n'utilisent plus ces lettres (les codes en circulation restent valables).

## Bêta 38 : ton siège est inviolable

- **Le siège d'un téléphone connecté ne peut plus être volé** : le serveur refuse désormais la reprise d'un siège quand son propriétaire a répondu au dernier battement de cœur (« Ce nom est déjà pris : le siège est encore tenu par un téléphone connecté. Réessaie dans un instant ou change de nom. »). La preuve de vie, c'est le pong au ping serveur — un téléphone endormi (fantôme muet) reste lui, balaieable en moins de 20 s : la reprise après veille ne ralentit pas. L'app, de son côté, retente gentiment tant que le siège est « encore tenu » au lieu d'abandonner.
- **Boutons épurés** : CALZA ? → CALZA, Dudo ! → Dudo.

## Bêta 37 : un siège, un nom, un chat bien placé

- **Deux parties en parallèle, c'est fini** : quand le serveur transfère un siège à un autre appareil (« Siège repris sur un autre téléphone »), le téléphone évincé marque la taverne comme terminée pour lui et ne repart plus en quête de revanche — auparavant les deux téléphones se volaient le fauteuil d'hôte en boucle, chacun avec son propre moteur de jeu (salon 9VP2FY : pluie de 50 reconnexions à la seconde près).
- **Un nom par siège vivant** : le serveur refuse désormais une jointure au lobby avec un nom déjà occupé (« Ce nom est déjà pris dans ce salon. Un autre nom ? ») — la genèse du doublon disparaît ; la reprise après veille reste instantanée.
- **L'icône de discussion tient une seule place** : ancrée en bas à droite, juste au-dessus de la barre d'action, bord droit aligné, y compris pendant les voiles de levée de coupe et de révélation — elle ne chevauche plus CALZA / DUDO / SURENCHE.

## Bêta 36 : le retour de l'hôte et le chat ancré

- **L'hôte qui quitte une partie en cours peut revenir** : la fermeture repliait les écrans du salon sur une session déjà détruite — chaque nouvelle tentative de jointure répondait « salon injoignable pour l'instant » sans même appeler le serveur. La sortie replie désormais tout jusqu'à l'accueil ; une nouvelle jointure reprend le fauteuil de l'hôte sur la table vivante.
- **L'icône de discussion tient un seul endroit** : ancrée en bas à droite au-dessus de tout (contenu et voiles), elle ne flotte plus au centre ni ne se déplace avec l'écran ; le compteur de messages non lus reste en place.

## Bêta 35 : le tueur de salons en retard

- **Les salons ne meurent plus quelques secondes après leur création** : un timer de reprise armé par un échec précédent pouvait frapper en pleine connexion, couper la socket saine du nouveau salon — le serveur voyait l'hôte partir et fermait la taverne. Les timings observés (salon mort 6 à 9 secondes après « le salon est prêt ») correspondent exactement au backoff de reprise ; corrigé par trois verrous (annulation des timers en attente à chaque nouvelle table, reprise retirée si une prise vit déjà, fermeture « patrouillée » pour qu'un handshake supplanté ne coupe jamais la socket d'un autre).
- **Le verrouillage/déverrouillage après la fermeture d'une taverne ne boucle plus** : un salon fermé par le serveur est un état terminal, le réveil ne relance plus rien.
- **Plus aucune trace technique dans le fil** (« WebSocketChannelException… », détails OS) : les erreurs brutes restent dans les journaux, le fil lit des phrases humaines.
- Les lignes d'échec de reprise restent dédupliquées par motif (60 s), et un close jamais acquitté ne bloque plus la machine de reprise (corrections bêta 34, embarquées ici).

## Bêta 34 : la reprise après bascule d'application

- **Basculer sur une autre application puis revenir ne boucle plus sur les messages d'échec** : deux défauts réels corrigés dans la machine de reconnexion. Une prise qui ne répond jamais (radio morte en pleine négociation) pouvait enfouir la machine à reprendre — plus aucune reconnexion n'était tentée ; les sockets sont désormais coupées avec un garde-fou de 2 s, jamais attendues au point de bloquer.
- Le fil du salon ne répète plus la même histoire minute après minute : les lignes d'échec de reprise sont dédupliquées par motif (« injoignable », « refusé »), plus par texte exact — l'erreur brute qui varie (DNS, refus, délai) ne duplique plus la ligne.

## Bêta 33 : la fable et le paco

- La feuille « Choisis ta fable » s'ouvre désormais **au-dessus du clavier** (avant, elle démarrait dessous et ne remontait qu'après un premier appui).
- La fable des pacos retrouve sa langue : « j'ai un paco » / « j'ai deux pacos » au lieu de « j'ai un dé de paco » (idem en anglais).

## Bêta 32 : sous la barre Android

- **Le bouton « Larguer la phrase » ne se fait plus manger** par la barre de navigation Android (téléphones à 3 boutons) : la feuille « Choisis ta fable », la feuille d'enchère et la barre de réactions prennent désormais leur espace bas depuis l'insert brut du système, que le mode plein écran et les réécritures de marges ne peuvent pas avaler.
- Même soin pour le fil de discussion en pleine partie et le lobby (défilement qui passe sous la barre).

## Bêta 31 : migration d'hôte

- **La table survit au départ du capitaine** : un hôte qui quitte le salon en pleine manche passe la barre au premier joueur connecté — son téléphone reconstruit le moteur depuis le dernier instantané (dés, mise courante, journal, tour en cours) et la partie continue sans coupure.
- **L'ancien siège de l'hôte reste « à l'eau »** : couvert par un PNJ jusqu'à la reprise par nom (bêta 29).
- **Le dialogue de départ prévient** : « Tu quittes définitivement le salon : le premier joueur connecté prend la barre… » — la navigation ramène à l'accueil.
- Les invités voient passer « X a quitté la table. Y prend la barre. » dans le fil.
- **Côté serveur (déjà déployé, hors APK)** : siège d'hôte dynamique — `start`, PNJ +/-, instantanés et `gameOver` suivent le porteur de la barre ; audit `host` à chaque passation.

## Bêta 30 : spectateurs

- **Un nouveau venu en pleine partie n'est plus refusé** : il devient spectateur. Table en lecture seule (aucune main « à soi », aucun envoi de jeu), il peut discuter dans le fil du salon.
- **Il joue la manche suivante** : au `gameOver`, le Worker l'assoit au premier siège libre (jamais le siège de l'hôte ; salon plein → il reste spectateur et réessaiera à la fin d'partie suivante).
- **Le retour d'un parti garde la priorité** : un pirate dont le nom correspond à un siège « à l'eau » reprend toujours son siège, même en pleine manche (bêta 29).
- Le lobby affiche « Tu regardes la partie — tu joueras la prochaine » ; le dialogue de fin reste accessible, la barre de réactions est masquée pour un spectateur.
- **Côté serveur (déjà déployé, hors APK)** : sièges `-1` pour les spectateurs, événement d'audit `spectate`, commandes de jeu ignorées (sauf la resynchronisation).

## Bêta 29 : la table tient sans les absents

- **Un invité qui quitte en pleine manche ne coule plus la table** : un pirate (bot) joue sa place jusqu'à la fin de la manche. Depuis le salon, « Reprendre ta place à la table » rend le siège. Le dialogue d'abandon explique désormais la différence : invité → la partie continue, hôte → la partie s'arrête.
- **Un pirate dont le téléphone meurt (« à l'eau ») est aussi couvert** par un bot jusqu'à son retour ; la reprise par nom redonne le siège en pleine manche.
- **Côté serveur (déjà déployé, hors APK)** : au `gameOver`, le marqueur « à l'eau » est essuyé des sièges — plus de joueur nommé « X (à l'eau) » dans la partie suivante.
- **Suite prévue** : spectateurs (nouveaux arrivants en pleine partie) puis migration d'hôte.

## Bêta 28 : plus de boucle sans issue

- **Un refus du serveur arrête la reconnexion** : salon fermé, « La partie a déjà commencé », nom refusé — l'app affichait en boucle « Connexion interrompue » sans jamais lâcher. Désormais le message annonce clairement que le salon est inaccessible et qu'il faut quitter puis rejoindre ou recréer. Les vraies pannes réseau déclenchent toujours une reconnexion automatique.
- **Côté serveur (déjà déployé, hors APK)** : le garde-fou anti-flood passait de 4 Ko à 64 Ko — le journal de bord faisait grossir les snapshots au point d'expulser l'hôte en pleine manche et de geler la table.

## Bêta 27 : chacun sa place

- **Le chat descend en bas de l'écran** : le bouton du salon quitte la barre du haut pour un emplacement réservé sous les actions de jeu, à portée de pouce, avec son badge de messages non lus. Il reste proposé en bas des écrans d'ouverture et de révélation.
- **Les places autour de la table sont tirées au sort à chaque partie** : en solo comme en salon, l'ordre d'assise — et donc l'ordre des tours — change à chaque manche inaugurale. En réseau, l'hôte peut ouvrir depuis n'importe quelle place : chaque téléphone garde son siège salon, les enchères, les dés et les révélations sont re-traduits automatiquement.

## Bêta 26 : le chat rejoint la table

- **Le chat et les réactions restent disponibles pendant une manche en réseau** : une icône ouvre le journal de bord en feuille redimensionnable, avec messages en direct, réactions rapides et saisie libre. Un badge signale les nouveaux messages ; les joueurs peuvent aussi choisir quantité et face dans une réaction pour bluffer.
- **Les textes de l'application ont été relus** : 325 chaînes françaises passées en QCM, traduction anglaise harmonisée, faute « tu reines » corrigée et règles/pacos clarifiés.
- Le Worker n'a pas changé : il relayait déjà chat et réactions pendant les parties.

## Bêta 25 : l'hôte revient, la table reprend

- **L'hôte disparaît en pleine manche ?** Les invités voient une alerte après 3 s ; 12 s plus tard, si l'hôte n'est toujours pas revenu, la table figée se replie vers le lobby. S'il récupère son siège avant, la partie reprend sans repli.
- **L'hôte peut relancer après une partie** : le retour au lobby dépile maintenant la table et réarme le bouton « Lancer la manche », au lieu de le laisser grisé sur « La manche se prépare ».
- **APK arm64 seul** : environ 19,5 Mo au lieu des ~50 Mo du paquet multi-architectures.

## Bêta 24 : spectateur tranquille

- **Éliminé, tu ne secoues plus un gobelet vide** : l'écran d'ouverture de manche devient un écran spectateur « Tu es à l'eau » — plus d'invite de secouage, plus de dé fantôme d'avant la défaite.
- **Quand il ne reste que des PNJ, la table se joue toute seule** : les manches s'enchaînent en automatique (révélation lisible, mais zéro clic) jusqu'au dernier survivant.
- **Verrouiller puis déverrouiller le téléphone retrouve le salon** : le verrouillage pouvait bloquer la reconnexion à jamais (« connexion perdue » sans fin) — réparé, avec un cas supplémentaire de socket mort silencieux pendant la veille.

## Bêta 23 : la table joue jusqu'au dernier pirate

- **La partie continue jusqu'au dernier survivant** : être à l'eau ne coupe plus la table. L'éliminé regarde la manche se jouer, et le vainqueur est le dernier debout.
- **Ouvrir sur les pacos en palifico fonctionne** : le message « ce montant n'est pas une surenchère valable » ne s'affiche plus ; la quantité se cale d'elle-même sur le minimum légal (2).
- **Un seul « Toi » sur la liste de l'hôte** : les invités retrouvent leur nom partout (liste, révélation, journal).
- **« Mousse réfléchit » n'est plus suivi de « à toi de jouer »** : les invités ne sont plus traités comme des sièges locaux par les minuteurs ; la garde anti-AFK couvre aussi les invités silencieux.
- **Le salon ne reste plus bloqué sur « la manche se prépare »** : si l'hôte quitte la table pendant que son téléphone dormait, l'annonce de fin est rejouée à la reconnexion et le salon rouvre.
- **L'hôte retrouve son rôle** s'il reprend le siège 0 après une coupure.

## Bêta 22 : la révélation parle aux invités

- **« Voir la suite » fonctionne enfin chez l'invité** : le tap d'un invité fait avancer la révélation côté hôte (commande `apply`), la conséquence revient en image partagée. Avant, le bouton ne faisait rien du tout.
- **Plus personne ne s'appelle « Toi » chez l'invité** : sur la révélation, le classement et le journal, les voisins retrouvent leurs vrais noms — seul ton siège reste « Toi ».

## Bêta 21 : le salon respire encore

- **Quitter une manche ouvre à nouveau le salon** : l'abandon dit « gameOver » au Worker — plus jamais l'« la manche se prépare » éternel, et les boutons +/− des bots revivent immédiatement.
- Sommeil de l'hôte en pleine manche : le Worker garde la table ouverte et l'hôte **reprend son siège** à la reconnexion (il était la seule personne refusée — « La partie a déjà commencé » en boucle, invités chassés).

## Bêta 20 : pas de paco en ouverture

- **La manche ne s'ouvre jamais sur les paco** : règle standard Perudo (les paco sont jokers, ouvrir dessus donnerait un avantage injuste). Appliquée au moteur, aux bots, à la feuille d'enchères et décrite dans l'écran Règles. Le palifico reste l'exception.

## Bêta 19 : les bots ont leur tempérament

- **L'hôte choisit la difficulté des pirates IA directement dans le lobby** : Mousse, Flibustier ou Capitaine. Le choix règle les bots côté hôte et est transmis aux miroirs pour l'écran de résultat.

## Bêta 18 : qui lance les enchères ?

- **Avant les enchères, un guest voit clairement que seul l’hôte peut les lancer.** Après avoir regardé ses dés, il voit « Seul le maître de la partie peut lancer les enchères. Tu peux déjà regarder tes dés. » au lieu du bouton identique à celui de l’hôte qui ne faisait rien.

## Bêta 17 : une bulle par message

- **Un message envoyé ne s'affiche plus deux fois** : chaque bulle porte maintenant un identifiant de client, repris dans l'écho du Worker. L'écho optimiste, la réponse serveur et toute retransmission du même message sont réconciliés sur cet identifiant (plutôt que seulement sur le texte et la bulle précédente).
- Vérifié par test de régression avec une autre bulle intercalée et un écho serveur retransmis, et par répétition live à deux téléphones sur le vrai Worker.

## Bêta 16 : la main fantôme des pacos

- **La vraie cause des « 5 pacos » du téléphone invité est morte** : chaque snapshot reconstruisait la liste des joueurs de son miroir — et **effaçait les dés dérivés** que la précédente had computed ; les images suivantes ne re-dérivaient que si la graine changeait, ce qui n'arrivait qu'éliminé Souris. Désormais la dérivation est **idempotente** (la même graine redonne exactement les mêmes dés à chaque image) ; les dés survivent à chaque mise à jour du miroir.
- Prouvé répétition-live contre le vrai serveur : la main du miroir est dérivée à chaque image (peek et enchères) sur 23 manches, y compris à la reprise de siège.

## Bêta 15 : les bulles une fois, point

- **Les messages de chat qui apparaissaient en double** (en reprise après un verrouillage) sont réparés : l'ancienne connexion gardait encore un auditeur actif ; désormais toute socket abandonnée est désabonnée puis fermée proprement — plus de doublon possible, et le garde-fou de silence ferme réellement son canal (c'est ce qui lui manquait).
- Test de couverture : le canal fantôme ne peut plus espionner le fil après le transfert.

## Bêta 14 : le sommeil ne verrouille plus personne dehors

- **La cause racine du « Salon injoignable — not upgraded » trouvée** : les sockets fantômes d'un téléphone en veille bloquaient le seuil de 12 connexions, le serveur refusait l'entrée par un 429, et le siège restait invaincu. Désormais le rejoin du même nom **envahit le siège à force** (la socket fantôme est balayée par le serveur), le seuil est porté à 24 et le ping du téléphone est répondu automatiquement même pendant le sommeil du serveur.
- **Diagnostic dans le fil** : si un upgrade est refusé, l'app sonde le serveur immédiatement — « réseau: 200 {"ok":true} » (= le réseau va, le refus vient du serveur) ou « la sonde a échoué » (= un portail/VPN capte le flux).
- **Le client se fait signe de lui-même** : ping sortant toutes les 15 s, répondu sans réveil côté serveur — les mains gelées « 5 pacos » ne devraient plus exister : le miroir reçoit une image fraîche en rejoin (resync).
- Lien « Politique de confidentialité » dans les Réglages (requis Play Store).

## Bêta 13 : toute la table parle sa langue

- **Les libellés de dés du journal et de l'historique** (`4 dés de 5`, `3×P`) sont traduits — plus un seul « dés » français sur un téléphone anglais.
- **Les tempéraments des bots** suivent la langue : Mousse/Flibustier/Capitaine deviennent Cabin Hand/Freebooter/Captain, descriptions comprises (les noms des pirates, eux, restent des noms propres).
- **Les messages système du salon** (reconnexion, débit atteint, création…) sont composés dans la langue du téléphone — la session réseau reçoit un instantané de traduction à chaque frame.
- Reste : rien. L'issue #8 passe la main.

## Bêta 12 : les règles parlent deux langues

- **L'écran Règles est bilingue** (FR/EN) : les huit sections, les conversions, le manuel palifico — tout suit la langue du téléphone.
- Les sémantiques du plateau, du dé caché et de la manche palifico sont traduites aussi (lecteurs d'écran).
- Reste au programme i18n : les libellés de dés du journal (brigade modèle), les portraits des bots, et les messages système du salon — suivi dans l'issue #8.

## Bêta 11 : le salon parle la langue du téléphone

- **Zone salon traduite en entier** : accueil multijoueur, création, rejointe, lobby (partage, fil, barre de réactions) suivent la langue du téléphone, FR/EN. L'esprit des réactions prêtes à l'emploi est conservé entre les deux langues.

## Bêta 10 : le va-et-vient des pirates

- **Reprendre son siège devient instantané** : un téléphone qui rejoint une table en marche (rejoin après avoir quitté, reconnexion) demande la table complète dès son écran de jeu — plus d'attente du prochain coup du voisin pour voir quelque chose.
- Partie testée en conditions réelles contre le serveur : hôte + invité + 3 bots, 23 manches, 28 s de silence radio absorbées, dés identiques des deux côtés à chaque coup d'œil, invité qui PART en pleine manche puis RÉCUPÈRE son siège (deux fois), salon fini rejoint par un troisième téléphone.

## Bêta 9 : les fantômes sont chassés

- **La main « 5 pacos » fantôme est morte** : un invité qui ratait la toute première image de la manche (frame perdue, reprise en cours, petit retard) gardait un plateau vide, et le plateau vide se dessine en pacos par défaut. Les dés se recalculent maintenant dès la première image reçue, quelle que soit la phase.
- **La fin de partie rouvre le salon** : quand le dernier pari est réglé et le podium affiché, la taverne redevient un lobby — un nouveau téléphone peut rejoindre (avant : « La partie a déjà commencée » à jamais). Et tout le monde est ramené du plateau au salon automatiquement.

## Bêta 8 : les boutons respirent

- **« Calza » et « Surenchérir » ne sont plus tronqués** : les libellés des boutons de taverne rétrécissent proprement quand la place manque, au lieu d'être coupés net. L'espacement des lettres se relâche aussi en mode compact.

## Bêta 7 : la table a un battement de cœur

- **Les parties ne meurent plus en silence** : le serveur et l'app se font signe toutes les 20 secondes. Laisser un téléphone réfléchir, lire ses dés ou prendre l'air n'assomme plus la connexion — donc plus de « paris parti dans le vide », de joueurs décrétés AFK alors qu'ils jouaient, de mains figées ou d'écrans qui se regardent mutuellement réfléchir.
- **Les « salons injoignables » ne bouclent plus** : la reconnexion respire (délai doublé à chaque échec, jusqu'à 15 s) et le fil ne répète plus la même phrase à chaque tentative. Un vrai refus du serveur (partie déjà commencée…) est maintenant affiché tel quel.
- Un écran qui ne reçoit plus RIEN pendant 75 s coupe lui-même sa connexion desséchée et revient proprement (au lieu de miroiter un état périmé).
- Règle palifico réécrite dans l'écran Règles (ouverture à 2 dés, une seule manche).
- Le bouton **Calza** est désormais un vrai bouton à côté de « Dudo ! » quand l'option est activée.

Rappel bêta 4 : l'app parle au serveur **`https://dudo.supercloud.fr`**.

## bêta 3

- **Anglais** : l'app suit la langue du téléphone (français par défaut) — accueil, règles, partie et salon traduits avec l'esprit du jeu conservé ; c'est le début de la chaîne de traduction.
- **Icône de l'app redessinée** : le dé « paco » au perroquet, écran de démarrage aligné.
- **Typographie de marque** : les titres passent en **Alkatra** (gravé à la main, brief d'identité visuelle) ; le corps reste Alegreya Sans.
- **Salons plus solides** : l'app parle désormais l'**API v1** du serveur (`/api/v1/salons`), affiche clairement le délai si la création est bridée (429), et limite elle-même le débit du chat et des réactions (rafale de 3, puis 1 par seconde) pour ne jamais risquer l'expulsion.

Cette bêta couvre le **multijoueur en ligne** : jusqu'à 6 pirates, chacun sur son téléphone, avec un code de salon à six caractères.

## Nouveau dans cette bêta 2

- **Les IA jouent dans les salons en ligne** : plus de table gelée qui attend le premier bot — les IA du salon jouent sur le téléphone de l'hôte, leurs coups sont relayés à tous.
- **Timeout de tour à 60 secondes** : un pirate trop lent à parler (hôte, invité, ou solo) laisse la table avancer — plus de partie bloquée derrière un joueur silencieux.
- **Fil de salon propre** : quitter un salon puis en créer un autre ne réaffiche plus l'ancien fil de discussion.
- **Nouvelle ambiance « Pavillon Debout »** : marine & or, à choisir dans la page Réglages (le choix est conservé au redémarrage ; la taverne reste disponible).
- **Perroquet du dé « paco » redessiné** : tête ronde, bec crochu or, anneau d'œil — lisible même en tout petit.
- **Palifico recentré** : le tour verrouillé ne dure que la manche qui suit la chute à un dé ; le joueur qui remonte puis rechute le redéclenche.

## En plus depuis la bêta 1

- **Salons en ligne** : « Créer un salon » génère un code à partager par SMS, WhatsApp, Signal ou mail ; « Rejoindre un salon » demande seulement le code et le nom.
- **L'hôte mène la table** : il ajuste le nombre d'IA, lance la manche, et son téléphone arbitre les règles ; les autres téléphones rejouent ses décisions en direct.
- **Manche entièrement à plusieurs** : enchères, dudo, calza, palifico, éliminations — chaque joueur ne voit que ses propres dés, les dés ne transitent jamais sur le réseau (chaque table tire les mêmes dés à partir d'une graine partagée).
- **Fil du salon** : chat libre, phrases de pirate prêtes à l'emploi et réactions emoji, en direct.
- **Retour à la taverne** : reconnexion automatique si la connexion tombe, et reprise de son siège en cours de partie.
- **Solo inchangé** : 1 à 5 pirates IA, 3 difficultés (Mousse, Flibustier, Capitaine).

## Installation (Android 7.0+)

1. Télécharge **`dudo-v0.2.0-beta.9.apk`** ci-dessous (ou l'artefact du run CI).
2. Ouvre le fichier sur le téléphone.
3. Si Android le demande, autorise l'installation depuis cette source, puis installe.
4. Lance **Dudo**.

Désinstalle l'ancienne bêta si Android refuse l'installation (« signature différente »).

## Tester à plusieurs

1. L'hôte : **Salons multijoueurs → Créer un salon**, choisit son nom et le nombre d'IA, partage le code.
2. Les amis : **Rejoindre un salon**, entrent le code et leur nom.
3. Tout le monde apparaît à table ; l'hôte lance la manche.
4. En cas de coupure réseau, le jeu tente de reconnecter et de reprendre le siège.

## Ce qu'on aimerait savoir

- La connexion au salon est-elle simple et rapide ? Le code se partage-t-il bien ?
- Les tours sont-ils compréhensibles quand ce n'est pas le tien ? Sens-tu les hésitations des autres ?
- Le chat et les réactions tombent-ils au bon moment ?
- Une coupure réseau, un retour en arrière, un écran bloqué ? Envoie le modèle du téléphone, la version d'Android et une capture.

## Limites connues

- **APK signé avec la clé debug** : build de test, pas encore une build Play Store. Play Protect peut afficher un avertissement.
- Multijoueur en **ligne uniquement** via `api.dudo.supercloud.fr` ; pas de jeu en réseau local.
- **Français uniquement**, portrait uniquement.
- Pas encore de statistiques persistantes ni de sons.

## Confidentialité

Dudo ne demande aucun compte et ne collecte rien. En solo, le jeu fonctionne entièrement hors ligne. En salon, seuls les messages nécessaires à la partie (pseudos, paris, chat) transitent par le Worker ; aucune publicité, aucun analytics.

## Retours

Réponds dans le fil de test prévu, ou ouvre une issue sur le dépôt avec le label `beta`. Les retours les plus utiles : parties complètes à plusieurs, moments d'hésitation, et écrans qui ont semblé faux.

Bon jeu, et mentez bien.
