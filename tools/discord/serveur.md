# Serveur Discord FORGEVER

Serveur créé le 12/12/2026, identifiant `1581237784826486886`. Mis en place le même jour.
Invitation permanente (sans date de fin, sans limite) : https://discord.gg/K9qnddkSk6
Les joueurs viennent du monde entier : tout est en anglais, avec un coin à part pour les francophones
et un forum où chaque autre langue a son sujet.
Les messages longs sont écrits en anglais d'abord, puis en français, comme sur CurseForge.

**Ce qu'on n'écrit jamais** (sur le serveur comme ailleurs pour les joueurs) : l'ancien nom de l'addon, et le nom
des autres addons dont on s'est inspiré. FORGEVER se présente seul.

**Profil du serveur** : bannière bleue ; jeu « World of Warcraft: Forever » ; traits ⚔️ WoW Forever, 🛠️ Addon,
🛡️ Guilds, 🌍 International, 🇫🇷 Français ; description : *Help, ideas and new versions of FORGEVER, the character and
guild addon for World of Warcraft: Forever. Players from all over the world, every language welcome.*

Fichiers : `icone_serveur.png` (icône 512 × 512, le logo définitif), `annonce.py` (annonce de chaque version),
`compteur.py` (compteur de téléchargements, lancé par `.github/workflows/compteur-discord.yml`).

---

**En ligne depuis le 23/12/2026** : forum `#✨・features` dans START HERE, un sujet par partie de l'addon (11, le premier épinglé).
Textes : `features.md`. Seule l'équipe ouvre un sujet, tout le monde répond ; les mêmes thèmes en étiquettes dans #ideas.
Tri par date de création : pour garder l'ordre, un nouveau sujet arrive en haut.

## 1. Plan du serveur

| Catégorie | Salon | Type | Qui écrit |
| --- | --- | --- | --- |
| START HERE | #👋・welcome | Texte | Équipe |
| | #✨・features | Forum : un sujet par partie de l'addon | Équipe ; tout le monde répond |
| | #📢・announcements | Annonces (les guildes peuvent le suivre) | Équipe |
| | #📜・rules | Texte (salon des règles de Community) | Équipe |
| | 📥 Downloads: 231 | Vocal fermé : le compteur de téléchargements | Bot FORGEVER |
| COMMUNITY | #💬・general | Texte | Tout le monde |
| | #📸・screenshots | Texte | Tout le monde |
| | #🌍・international | Forum : un sujet par langue | Tout le monde |
| | #🎲・off-topic | Texte | Tout le monde |
| HELP & IDEAS | #❓・help | Forum | Tout le monde |
| | #💡・ideas | Forum | Tout le monde |
| FRANÇAIS (rôle Français) | #🇫🇷・discussion | Texte | Francophones |
| VOICE | Tavern | Vocal | Tout le monde |
| STAFF (privée) | #mod-log | Texte : nouvelles de Discord, alertes AutoMod et de sécurité | Developer, Moderator |
| | #testers | Texte | + Tester |

Identifiants utiles : #features `1585352334324793534`, #help `1581274218639659088`, #ideas `1581275003050131598`, #screenshots `1581274080802246796`,
#announcements `1581277469913124894`, #rules `1581273178825822289`, #welcome `1581237785711480974`,
#general `1581273419490664510`, #international `1581283484805243061`, #discussion `1581275914862596187`,
#mod-log `1581276128767778907`, #testers `1581276161663701023`, compteur `1581298160221814854`.

Renommer un salon ne casse pas les liens `<#…>` des messages.
#off-topic existe parce que l'accueil de Discord demande au moins 5 salons par défaut où l'on peut écrire.

## 2. Langues

- **Langue principale** du serveur : English (Community Overview).
- **À l'arrivée**, une question obligatoire : *Which language do you speak? · Quelle langue parles-tu ?*
  - 🌐 English → rôle English ;
  - 🇫🇷 Français → rôle Français, qui ouvre la catégorie FRANÇAIS ;
  - 🇩🇪 Deutsch, 🇪🇸 Español, 🇧🇷 Português, 🇷🇺 Русский, 🇮🇹 Italiano, 🇵🇱 Polski → le rôle de la langue et le
    forum #🌍・international ;
  - 💬 Other language · Autre langue (*Open a post for your language · Ouvre un sujet pour ta langue*) → #🌍・international.
  - Plusieurs réponses possibles. Chacun peut changer plus tard dans « Channels & Roles ».
- **#🌍・international** n'est pas un salon par défaut : seuls ceux qui choisissent une autre langue le voient
  dans leur liste (tout le monde peut l'ouvrir). Un sujet par langue, écrit dans la langue (textes plus bas).
- **Ajouter une langue** (par exemple Nederlands) :
  1. créer le rôle (sans couleur, sans droit) ;
  2. ouvrir son sujet dans #🌍・international ;
  3. ajouter la réponse dans Onboarding › Questions (rôle + #🌍・international + drapeau).
  Une catégorie privée comme FRANÇAIS ne vaut la peine que si la langue devient très active.

## 3. Rôles

| Rôle | Couleur | Affiché à part | Droits en plus |
| --- | --- | --- | --- |
| Developer | `#E6912B` (l'or du logo) | oui | aucun : tu es propriétaire, tu as déjà tout |
| Moderator | `#3B9AD9` | oui | Voir les logs, Expulser, Exclure temporairement, Gérer les messages, Gérer les fils et sujets |
| Tester | `#7FB77E` | non | seulement l'accès à #testers |
| English, Français, Deutsch, Español, Português, Русский, Italiano, Polski | sans couleur | non | aucun : donnés par la question de langue |

`@everyone` ne peut pas mentionner @everyone, @here et tous les rôles. Il ne peut pas non plus créer d'émojis
ni d'événements. Bannir reste à toi seul.

## 4. Permissions

| Où | @everyone | Rôles en plus |
| --- | --- | --- |
| START HERE | Envoyer des messages ✗, Écrire dans les fils ✗, Créer des fils ✗ | Moderator : Envoyer ✓ |
| #features | comme START HERE, mais Écrire dans les sujets ✓ | |
| COMMUNITY, HELP & IDEAS, VOICE | par défaut | |
| FRANÇAIS | Voir ✗ | Français, Moderator : Voir ✓ |
| STAFF | Voir ✗ | Developer, Moderator : Voir ✓ ; #testers : + Tester |

Pour une catégorie, les salons suivent ses permissions (« Synchroniser » si Discord dit le contraire).

Étiquettes des forums marquées 🔒 : seuls les modérateurs peuvent les mettre.
- **#help** : Question · Bug · Français · Gear · Auction House · Professions · Dungeons & Raids · Guild ·
  Solved 🔒 · Fix coming 🔒. Une étiquette est obligatoire pour publier.
- **#ideas** : Français · Planned 🔒 · Done 🔒 · Declined 🔒 · Gear · Équipement, Talents, Bags · Sacs, Dungeons · Donjons, PvP · JcJ,
  Crafting · Métiers, Pets · Familiers, Quests · Quêtes, Helpers · Aides, Guild · Guilde. Réaction par défaut : 👍.

## 5. Sécurité

- **Vérification** : Medium (e-mail vérifié, compte Discord de plus de 5 minutes).
- **Images sensibles** : filtrées pour tous les membres.
- **Alertes d'activité** (arrivées ou messages privés en masse) : dans #mod-log.
- **AutoMod**, alertes dans #mod-log :
  - plus de 5 mentions dans un message : bloqué ;
  - contenu suspecté d'être du spam : bloqué ;
  - insultes et contenu sexuel : bloqués ;
  - règle « Gold selling » : `cheap gold`, `gold for sale`, `buy wow gold`, `*wowgold*`, `gold shop`, `*goldshop*`,
    `vente d'or`, `achat d'or`, `or pas cher` ;
  - règle « Other server invites » : `*discord.gg/*`, `*discord.com/invite/*`, `*discordapp.com/invite/*`, `*dsc.gg/*`,
    sauf `discord.gg/K9qnddkSk6` (notre lien). Message au membre : *Links to other servers aren't allowed here. ·
    Les liens vers d'autres serveurs ne sont pas autorisés ici.* Moderator et Developer n'y sont pas soumis.
    Si l'invitation change, change aussi le mot autorisé.
- **Nettoyage des membres inactifs** : réservé aux administrateurs.
- **Double authentification pour les actions de modération** : à activer une fois la double authentification
  en place sur ton compte Discord (Paramètres utilisateur › Mon compte).
- **Un seul bot**, « FORGEVER », sans aucun droit sur le serveur : seulement « Voir », « Gérer le salon » et « Se connecter » sur le salon compteur.
  Il tourne sur GitHub (section 9), il n'y a rien à héberger.

## 6. Accueil (Onboarding)

- **Salons par défaut** : START HERE, HELP & IDEAS, VOICE en entier, et dans COMMUNITY #general, #screenshots,
  #off-topic (pas #international : il vient avec la réponse de langue).
- **Engagement** : message de bienvenue à chaque arrivée et réponse en autocollant activés, messages de boost
  activés, astuces de Discord coupées ; ces messages vont dans #general. Notifications par défaut : mentions
  seulement. Si les arrivées noient #general, coupe le message de bienvenue (Paramètres › Engagement).
- **Mot d'accueil**, signé par toi :

~~~text
Hi [@username]! Welcome to FORGEVER. Questions and bugs go in #help, ideas in #ideas. Have fun!

Salut [@username] ! Bienvenue sur FORGEVER. Les questions et les bugs vont dans #help, les idées dans #ideas. Bon jeu !
~~~

- **Tâches** : Read the rules · Vote for the ideas you want (#ideas) · Share your best screenshot (#screenshots).

## 7. Textes en place

Dans les messages, `<#…>` est un lien vers un salon et `<id:customize>` ouvre « Channels & Roles ».

### Sujets des salons

| Salon | Sujet |
| --- | --- |
| #welcome | Start here · Commence ici |
| #rules | Read before posting · À lire avant d'écrire |
| #announcements | New versions of FORGEVER · Les nouvelles versions de FORGEVER |
| #general | Anything about FORGEVER and WoW Forever · Tout sur FORGEVER et WoW Forever |
| #screenshots | Your screenshots with FORGEVER. Hide other players' names unless they agree. · Tes captures avec FORGEVER. Masque les noms des autres joueurs, sauf s'ils sont d'accord. |
| #off-topic | Anything that isn't about the addon. The rules still apply. · Tout ce qui ne parle pas de l'addon. Les règles comptent aussi ici. |
| #discussion | Le coin des francophones : FORGEVER, WoW Forever, tout ce que tu veux. Pour un bug, passe plutôt par #help. |
| #testers | New features to check in game · Les nouveautés à vérifier en jeu |

### #rules

~~~text
# Rules
1. **Be kind.** No insults, harassment or hate.
2. **No cheating.** No bots, banned addons or ways around Blizzard's rules. FORGEVER follows Blizzard's addon policy, and always will.
3. **No ads, no selling.** No gold, accounts, boosts or links to other servers.
4. **Hide other players' names** in your screenshots, unless they agree.
5. **Never share your password** or authenticator code. Nobody from the team will ever ask for it.
6. **Help happens in public.** Questions and bugs go in <#1581274218639659088>, not in private messages: the answer helps everyone.
7. **English in the shared channels**, so everyone can follow. Other languages: <#1581283484805243061>.

# Règles
1. **Reste correct.** Pas d'insultes, de harcèlement ni de propos haineux.
2. **Pas de triche.** Ni bot, ni addon interdit, ni moyen de contourner les règles de Blizzard. FORGEVER respecte la charte des addons de Blizzard, et ça ne changera pas.
3. **Pas de pub ni de vente.** Pas d'or, de comptes, de boosts ni de liens vers d'autres serveurs.
4. **Masque les noms des autres joueurs** sur tes captures, sauf s'ils sont d'accord.
5. **Ne donne jamais ton mot de passe** ni ton code d'authentification. Personne de l'équipe ne te le demandera.
6. **L'aide se fait en public.** Questions et bugs vont dans <#1581274218639659088>, pas en message privé : la réponse sert à tout le monde.
7. **Anglais dans les salons communs**, pour que tout le monde suive. Pour parler français, choisis « Français » dans <id:customize>. Autres langues : <#1581283484805243061>.
~~~

### #welcome

~~~text
# Welcome to FORGEVER
The home of **FORGEVER**, the character and guild addon for World of Warcraft: Forever.

**Get it:** in the CurseForge app, search "FORGEVER". In game, type `/wfo` or click the minimap button.

- A question or a bug? Open a post in <#1581274218639659088>.
- An idea? Share it in <#1581275003050131598>.
- Your best screenshots go in <#1581274080802246796>.
- New versions arrive in <#1581277469913124894>. Click "Follow" to get them on your guild's Discord.
- Change your language anytime in <id:customize>.
- Other languages (Deutsch, Español, Português, Русский…): <#1581283484805243061>

Please read <#1581273178825822289>. Have fun!

# Bienvenue sur FORGEVER
Le coin des joueurs de **FORGEVER**, l'addon de personnage et de guilde pour World of Warcraft: Forever.

**L'installer :** dans l'application CurseForge, cherche « FORGEVER ». En jeu, tape `/wfo` ou clique sur le bouton de la minicarte.

- Une question, un bug ? Ouvre un sujet dans <#1581274218639659088>.
- Une idée ? Propose-la dans <#1581275003050131598>.
- Tes plus belles captures vont dans <#1581274080802246796>.
- Les nouvelles versions arrivent dans <#1581277469913124894>. Clique sur « Suivre » pour les recevoir sur le Discord de ta guilde.
- Choisis « Français » dans <id:customize> pour le salon des francophones.
- Autres langues (Deutsch, Español, Português, Русский…) : <#1581283484805243061>

Lis les <#1581273178825822289>, et bon jeu !
https://www.curseforge.com/wow/addons/forgever
~~~

### #announcements : premier message

~~~text
# The FORGEVER Discord is open
Help, ideas and every new version, in one place. Click "Follow" on this channel to get the new versions on your guild's Discord.

# Le Discord de FORGEVER est ouvert
L'aide, les idées et chaque nouvelle version, au même endroit. Clique sur « Suivre » sur ce salon pour recevoir les nouvelles versions sur le Discord de ta guilde.
~~~

### #testers : message épinglé

~~~text
Here we check new features in game before everyone else. For each one: does it work, is it clear, is anything missing? A screenshot helps a lot.

Ici, on vérifie les nouveautés en jeu avant tout le monde. Pour chacune : est-ce que ça marche, est-ce que c'est clair, est-ce qu'il manque quelque chose ? Une capture aide beaucoup.
~~~

### Consignes des forums

#help :

~~~text
One post per problem. Search first: the answer may already be here.
For a bug, tell us:
- your FORGEVER version (next to "FORGEVER" at the top of the /wfo window);
- what you did, and what happened;
- a screenshot, and the error message if one showed up.
English is best, but you can write in your own language.

Un sujet par souci. Cherche d'abord : la réponse est peut-être déjà là.
Pour un bug, dis-nous :
- ta version de FORGEVER (à côté de « FORGEVER », en haut de la fenêtre /wfo) ;
- ce que tu as fait, et ce qui s'est passé ;
- une capture, et le message d'erreur s'il y en a eu un.
Ajoute l'étiquette « Français » pour une réponse en français.
~~~

#ideas :

~~~text
One idea per post. Say what you want to do in game, not how to code it.
Like the ideas you want with 👍 so we know what matters most.
FORGEVER never automates gameplay and never puts your account at risk: those ideas will be declined.

Une idée par sujet. Dis ce que tu veux faire en jeu, pas comment le coder.
Mets un 👍 aux idées qui te plaisent : on voit ce qui compte le plus.
FORGEVER n'automatise jamais le jeu et ne met jamais ton compte en danger : ces idées-là seront refusées.
~~~

#🌍・international :

~~~text
One post per language. Yours isn't here? Open a post with its name.
Talk about FORGEVER and WoW Forever in your own language. Questions and bugs go in <#1581274218639659088>, so everyone can answer.

Un sujet par langue. La tienne n'y est pas ? Ouvre un sujet à son nom.
Parle de FORGEVER et de WoW Forever dans ta langue. Questions et bugs vont dans <#1581274218639659088>, pour que tout le monde puisse répondre.
~~~

### #🌍・international : un sujet par langue

| Sujet | Premier message |
| --- | --- |
| 🇩🇪 Deutsch | Hallo! Hier kannst du auf Deutsch über FORGEVER und WoW Forever reden. Fragen und Fehler bitte in #help, dann können alle helfen. |
| 🇪🇸 Español | ¡Hola! Aquí puedes hablar en español de FORGEVER y de WoW Forever. Para preguntas y errores, usa #help: así todos pueden ayudar. |
| 🇧🇷 Português | Olá! Aqui você pode conversar em português sobre o FORGEVER e o WoW Forever. Para dúvidas e bugs, use o #help: assim todos podem ajudar. |
| 🇷🇺 Русский | Привет! Здесь можно общаться по-русски о FORGEVER и WoW Forever. Вопросы и ошибки — в #help, так помочь смогут все. |
| 🇮🇹 Italiano | Ciao! Qui puoi parlare in italiano di FORGEVER e di WoW Forever. Per domande e bug usa #help: così tutti possono aiutare. |
| 🇵🇱 Polski | Cześć! Tutaj możesz rozmawiać po polsku o FORGEVER i WoW Forever. Pytania i błędy zgłaszaj na #help, wtedy każdy może pomóc. |

### #❓・help : questions fréquentes (étiquettes Question + Solved)

Chaque sujet : l'anglais, une ligne vide, le français.

- **How do I install and open FORGEVER? · Installer et ouvrir FORGEVER** : application CurseForge, version de jeu
  WoW Forever, chercher « FORGEVER », puis quitter et relancer complètement le jeu ; `/wfo` ou le bouton de la
  minicarte ; `/wfo minimap` affiche ou cache ce bouton.
- **How do I change the addon's language? · Changer la langue de l'addon** : la langue du jeu (français ou anglais),
  sinon `/wfo` › Réglages › Langue.
- **All, My character or Guild only? · Tout, Mon personnage ou Guilde seulement ?** : la question du premier
  lancement ; la partie non choisie ne tourne pas ; `/wfo choix` ou Réglages › Général.
- **Is FORGEVER safe for my account? · FORGEVER est-il sûr pour mon compte ?** : addon classique, n'utilise que ce
  que le jeu permet, ne joue jamais à ta place, respecte la charte des addons de Blizzard, ne demande jamais de mot
  de passe.

### #💡・ideas : idées à voter

Hunter beast journal · Carnet des bêtes du chasseur ; Class quests, step by step · Quêtes de classe, étape par étape
(Rhok'delar…) ; Dungeon run log · Journal des donjons ; Reputation guides · Guides de réputation. Chacune finit par
*Would you use it? · Ça te servirait ?* pour lancer les réponses. Pas d'étiquette « Planned » : ce n'est pas promis.

### #💬・general et #🇫🇷・discussion

~~~text
Welcome! Say hello: which class do you play, and on which server? 👋
Bienvenue ! Dis bonjour : quelle classe joues-tu, et sur quel serveur ?
~~~

Sondage dans #general, 2 semaines, plusieurs réponses : *What do you use FORGEVER for most? · Tu utilises FORGEVER
surtout pour quoi ?* — Gear & talents · Équipement et talents / Guild · Guilde / Dungeons & raids · Donjons et raids /
Auction house · Hôtel des ventes / Professions · Métiers / Quests & map · Quêtes et carte.

Dans #discussion : *Salut et bienvenue ! Ici, on parle français. Présente-toi : ta classe, ton serveur, et ce que tu
fais le plus avec FORGEVER.*

## 8. À chaque nouvelle version

Automatique depuis le 13/12/2026 : après chaque « Publication CurseForge » réussie, la tâche GitHub « Annonce Discord »
(.github/workflows/annonce-discord.yml, script tools/discord/envoyer_annonce.py) fait poster l'annonce par le bot
FORGEVER dans #announcements, puis la publie : elle part aussi sur le Discord des guildes qui suivent le salon.
Tout tourne sur les serveurs de GitHub : rien ne dépend d'un PC allumé.

- **Le texte** vient de tools/discord/annonce.py, au format des premières annonces : le titre, « Important » en citation,
  les points forts en puces, puis toutes les autres notes par groupe (autres nouveautés, améliorations, corrections),
  « /wfo notes » et le lien CurseForge à la fin. L'anglais d'abord, puis le français. Discord limitant un message à
  2 000 caractères, l'annonce tient en plusieurs messages (4 pour la 3.10.0), coupés avant un groupe.
- **Le moment** : dès que la version se voit sur api.cfwidget.com, ou 30 minutes après la release GitHub au plus
  (cfwidget relit CurseForge avec plusieurs heures de retard ; CurseForge montre un nouveau fichier en un quart d'heure
  environ).
- **Jamais deux fois** : le bot relit ses propres messages depuis la release et ne reposte que ce qui manque. Il ne voit
  pas le texte des messages des autres (option « Message Content » absente) : ne poste plus l'annonce à la main.
- **Droits du bot sur #announcements seulement** : Voir le salon, Envoyer des messages (qui suffit pour publier et
  effacer ses propres messages), Voir les anciens messages, et Intégrer des liens pour la carte CurseForge (donné à
  @everyone par défaut). Le jeton est le secret DISCORD_BOT_TOKEN, le même que le compteur.
- **Relancer** : Actions > Annonce Discord > Run workflow (version vide = celle du .toc). Case « Remplacer » : le bot
  efface ses messages depuis la release et reposte l'annonce.
- **Voir le texte sans rien poster** :

```powershell
python -X utf8 tools/discord/annonce.py
```

## 9. Compteur de téléchargements

Le salon vocal **📥 Downloads** (START HERE, connexion refusée à @everyone) affiche le total des téléchargements
de CurseForge. Toutes les heures, la tâche GitHub « Compteur Discord » lit le total sur api.cfwidget.com (public,
sans clé) et renomme le salon s'il a changé. Discord accepte 2 renommages par 10 minutes, et CurseForge met le total à
jour avec quelques heures de retard.

Mise en route, une seule fois, par toi (le jeton du bot ne passe jamais par la conversation) :
Fait le 12/12/2026 : application « FORGEVER » (id 1581312263271489629), bot FORGEVER#2901, privé.

1. https://discord.com/developers/applications › **New Application**, nom « FORGEVER » (icône : `icone_serveur.png`).
2. Onglet **Bot** : décoche « Public Bot », puis **Reset Token** et copie le jeton.
3. GitHub, le dépôt › Settings › Secrets and variables › Actions › **New repository secret** : nom
   `DISCORD_BOT_TOKEN`, valeur : le jeton.
4. Onglet **OAuth2** › URL Generator : coche `bot`, aucune permission ; ouvre le lien, choisis FORGEVER, **Authorize**.
5. Sur le serveur : salon compteur › Modifier › Permissions › ajouter le bot FORGEVER › **Voir le salon**, **Gérer le salon**
   et **Se connecter** ✓. Sans « Se connecter », Discord refuse de renommer un salon vocal (erreur 403).
6. GitHub › Actions › Compteur Discord › **Run workflow** pour la première mise à jour (sinon, dans l'heure).

Vérifier sans rien changer : `python -X utf8 tools/discord/compteur.py` donne le nom qu'aurait le salon.
Si la tâche échoue, son journal dit pourquoi (jeton refusé, droit manquant, salon supprimé), avec le message de Discord.

## 10. Pour que le serveur vive

- **Les premiers jours** : réponds vite dans #help, même par un mot ; passe les sujets réglés en « Solved ».
- **Les idées** : quand une idée est prise, mets « Planned », puis « Done » à la version qui l'apporte.
- **Les captures** : poste 2 ou 3 de tes propres captures dans #screenshots, un salon vide n'invite personne.
- **Des modérateurs** : 1 ou 2 joueurs de confiance, un anglophone et un francophone, avec le rôle Moderator.
- **Le sondage** se ferme seul après 2 semaines : ses résultats peuvent guider les prochaines versions.

## 11. Plus tard, si tu veux

- **Le lien sur CurseForge** : mettre https://discord.gg/K9qnddkSk6 dans les liens du projet.
