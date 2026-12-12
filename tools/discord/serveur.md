# Serveur Discord FORGEVER

Serveur créé le 12/12/2026, identifiant `1581237784826486886`. Mis en place le même jour.
Invitation permanente (sans date de fin, sans limite) : https://discord.gg/K9qnddkSk6
Les joueurs viennent du monde entier : tout est en anglais, avec un coin à part pour les francophones.
Les messages longs sont écrits en anglais d'abord, puis en français, comme sur CurseForge.

Fichiers : `icone_serveur.png` (icône 512 × 512, le logo définitif), `annonce.py` (annonce de chaque version).

---

## 1. Plan du serveur

| Catégorie | Salon | Type | Qui écrit |
| --- | --- | --- | --- |
| START HERE | #welcome | Texte | Équipe |
| | #announcements | Annonces (les guildes peuvent le suivre) | Équipe |
| | #rules | Texte (salon des règles de Community) | Équipe |
| COMMUNITY | #general | Texte | Tout le monde |
| | #screenshots | Texte | Tout le monde |
| | #off-topic | Texte | Tout le monde |
| HELP & IDEAS | #help | Forum | Tout le monde |
| | #ideas | Forum | Tout le monde |
| FRANÇAIS (rôle Français) | #discussion | Texte | Francophones |
| VOICE | Tavern | Vocal | Tout le monde |
| STAFF (privée) | #mod-log | Texte : nouvelles de Discord, alertes AutoMod et de sécurité | Developer, Moderator |
| | #testers | Texte | + Tester |

#off-topic existe parce que l'accueil de Discord demande au moins 5 salons par défaut où l'on peut écrire.

## 2. Langues

- **Langue principale** du serveur : English (Community Overview).
- **À l'arrivée**, une question obligatoire : *Which language do you speak? · Quelle langue parles-tu ?*
  - 🌐 English → rôle English ;
  - 🇫🇷 Français → rôle Français, qui ouvre la catégorie FRANÇAIS.
  - Plusieurs réponses possibles. Chacun peut changer plus tard dans « Channels & Roles ».
- **Ajouter une langue** (par exemple Deutsch) :
  1. créer le rôle ;
  2. créer une catégorie privée ouverte à ce rôle et à Moderator, avec un salon #discussion ;
  3. ajouter la réponse dans Onboarding › Questions.

## 3. Rôles

| Rôle | Couleur | Affiché à part | Droits en plus |
| --- | --- | --- | --- |
| Developer | `#E6912B` (l'or du logo) | oui | aucun : tu es propriétaire, tu as déjà tout |
| Moderator | `#3B9AD9` | oui | Voir les logs, Expulser, Exclure temporairement, Gérer les messages, Gérer les fils et sujets |
| Tester | `#7FB77E` | non | seulement l'accès à #testers |
| English, Français | sans couleur | non | aucun : donnés par la question de langue |

`@everyone` ne peut pas mentionner @everyone, @here et tous les rôles. Il ne peut pas non plus créer d'émojis
ni d'événements. Bannir reste à toi seul.

## 4. Permissions

| Où | @everyone | Rôles en plus |
| --- | --- | --- |
| START HERE | Envoyer des messages ✗, Écrire dans les fils ✗, Créer des fils ✗ | Moderator : Envoyer ✓ |
| COMMUNITY, HELP & IDEAS, VOICE | par défaut | |
| FRANÇAIS | Voir ✗ | Français, Moderator : Voir ✓ |
| STAFF | Voir ✗ | Developer, Moderator : Voir ✓ ; #testers : + Tester |

Pour une catégorie, les salons suivent ses permissions (« Synchroniser » si Discord dit le contraire).

Étiquettes des forums marquées 🔒 : seuls les modérateurs peuvent les mettre.
- **#help** : Question · Bug · Français · Gear · Auction House · Professions · Dungeons & Raids · Guild ·
  Solved 🔒 · Fix coming 🔒. Une étiquette est obligatoire pour publier.
- **#ideas** : Français · Planned 🔒 · Done 🔒 · Declined 🔒. Réaction par défaut : 👍.

## 5. Sécurité

- **Vérification** : Medium (e-mail vérifié, compte Discord de plus de 5 minutes).
- **Images sensibles** : filtrées pour tous les membres.
- **Alertes d'activité** (arrivées ou messages privés en masse) : dans #mod-log.
- **AutoMod**, alertes dans #mod-log :
  - plus de 5 mentions dans un message : bloqué ;
  - contenu suspecté d'être du spam : bloqué ;
  - insultes et contenu sexuel : bloqués ;
  - règle « Gold selling » : `cheap gold`, `gold for sale`, `buy wow gold`, `*wowgold*`, `gold shop`, `*goldshop*`,
    `vente d'or`, `achat d'or`, `or pas cher`.
- **Nettoyage des membres inactifs** : réservé aux administrateurs.
- **Double authentification pour les actions de modération** : à activer une fois la double authentification
  en place sur ton compte Discord (Paramètres utilisateur › Mon compte).
- Pas de bot : rien à surveiller, rien à mettre à jour.

## 6. Accueil (Onboarding)

- **Salons par défaut** : START HERE, COMMUNITY, HELP & IDEAS, VOICE.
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
| #general | Anything about FORGEVER and WoW Forever |
| #screenshots | Your screenshots with FORGEVER. Hide other players' names unless they agree. |
| #off-topic | Anything that isn't about the addon. The rules still apply. |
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
7. **English in the shared channels**, so everyone can follow.

# Règles
1. **Reste correct.** Pas d'insultes, de harcèlement ni de propos haineux.
2. **Pas de triche.** Ni bot, ni addon interdit, ni moyen de contourner les règles de Blizzard. FORGEVER respecte la charte des addons de Blizzard, et ça ne changera pas.
3. **Pas de pub ni de vente.** Pas d'or, de comptes, de boosts ni de liens vers d'autres serveurs.
4. **Masque les noms des autres joueurs** sur tes captures, sauf s'ils sont d'accord.
5. **Ne donne jamais ton mot de passe** ni ton code d'authentification. Personne de l'équipe ne te le demandera.
6. **L'aide se fait en public.** Questions et bugs vont dans <#1581274218639659088>, pas en message privé : la réponse sert à tout le monde.
7. **Anglais dans les salons communs**, pour que tout le monde suive. Pour parler français, choisis « Français » dans <id:customize>.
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

Please read <#1581273178825822289>. Have fun!

# Bienvenue sur FORGEVER
Le coin des joueurs de **FORGEVER**, l'addon de personnage et de guilde pour World of Warcraft: Forever.

**L'installer :** dans l'application CurseForge, cherche « FORGEVER ». En jeu, tape `/wfo` ou clique sur le bouton de la minicarte.

- Une question, un bug ? Ouvre un sujet dans <#1581274218639659088>.
- Une idée ? Propose-la dans <#1581275003050131598>.
- Tes plus belles captures vont dans <#1581274080802246796>.
- Les nouvelles versions arrivent dans <#1581277469913124894>. Clique sur « Suivre » pour les recevoir sur le Discord de ta guilde.
- Choisis « Français » dans <id:customize> pour le salon des francophones.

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

## 8. À chaque nouvelle version

```powershell
python -X utf8 tools/discord/annonce.py
```

Le script donne l'annonce à coller dans #announcements : les points forts des notes, en anglais puis en français,
avec le lien CurseForge. Il refuse un texte de plus de 2 000 caractères.
Après l'envoi, clique sur « Publish » sous le message : il part alors sur le Discord des guildes qui suivent le salon.

## 9. Plus tard, si tu veux

- **Le lien sur CurseForge** : mettre https://discord.gg/K9qnddkSk6 dans les liens du projet.
- **Annonce automatique** à chaque version publiée, par un webhook dans #announcements.
