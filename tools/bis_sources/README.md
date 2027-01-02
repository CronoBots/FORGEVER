# Listes « meilleur équipement d'avant raid » des guides

Ces fichiers servent à `tools/gen_consensus.py`, qui écrit `FORGEVER/BisConsensus.lua` : le classement
des objets des 28 spés que traitent les guides. Dans chaque emplacement, l'objet que le plus grand nombre de sources
met en premier passe en tête (les deux premiers pour les anneaux et les bijoux) ; à égalité, celui que le plus de
sources citent, puis le mieux placé dans leurs listes ; ex aequo parfaits : poids de stats de la spé, dans le jeu.
Le set WoWSims compte comme une source. Les variantes que les guides ne traitent pas (Fureur deux mains, Survie en
mêlée…) gardent la simulation WoWSims (`BisData.lua`, `tools/gen_bis.py`).

## Les 5 sources de confiance

| Source | Fichier | Pages |
|---|---|---|
| WoWSims Forever (simulation) | `FORGEVER/BisData.lua` | https://github.com/wowsims/forever (ui/specs/*/gear_sets) |
| Icy Veins | `icy-veins.json` | https://www.icy-veins.com/wow-forever/ |
| Wowhead | `wowhead.json` | https://www.wowhead.com/forever/guide/classes/ (pages bis-gear) |
| Method | `method.json` | https://www.method.gg/wow-forever/class-guides |
| Overgear | `overgear.json` | https://overgear.com/guides/wow-forever/pre-raid-bis/ |

Chaque fichier donne, pour chacune des 28 spés, l'adresse de la page, sa date de mise à jour quand la page l'affiche,
et pour chaque emplacement les objets du meilleur au moins bon. Les numéros d'objet viennent des liens Wowhead des
pages. `wowsims.txt` donne la version de WoWSims reprise. Premier relevé : 8 décembre 2026. Relu le 11 décembre, après
l'ouverture des raids : Icy Veins (3 pages changées), Wowhead (4), Method (4), WoWSims (set d'ours), Overgear (aucune).
Relu le 13 décembre : Wowhead (7 pages changées : Affliction, Armes, Équilibre, prêtre Sacré, druide Restauration,
Vindicte, Ombre), Icy Veins et Overgear (aucune), Method et WoWSims (relus le même jour).
Relu le 15 décembre : Method (3 pages de guerrier : Protection change de plastron), Wowhead (6 pages : Affliction,
Maîtrise des bêtes, Farouche, paladin Sacré, guerrier Protection, druide Restauration), Icy Veins (pages du 12 décembre :
enchantements et listes de raid, avant raid inchangé), Overgear (aucune), WoWSims (sets inchangés).
Relu le 22 décembre : les cinq sources et ForeverDB en entier. Wowhead (28 pages), Icy Veins (la plupart des pages, du 14
au 18 décembre, avec de vraies listes de raid), Method (prêtre Sacré et paladin Protection : listes de raid), WoWSims
(sets d'Équilibre, d'Amélioration, d'Ombre, et set de raid du guerrier Protection ajoutés), ForeverDB (16 spés),
Overgear (aucune).
Relu le 23 décembre, après le build 71619 : dates des 28 pages comparées chez Wowhead et Icy Veins. Wowhead (7 pages : les
trois démonistes, Maîtrise des bêtes refaite, Élémentaire, chaman et druide Restauration), Icy Veins (mage Givre et guerrier
Protection : première liste de raid ; Ombre), WoWSims (set Démonologie), Method et Overgear (aucune).

Relu le 25 décembre : Wowhead (12 pages : les trois démonistes, les trois voleurs, les trois chasseurs, guerrier Protection,
ours, druide Restauration ; les pages des chasseurs nomment maintenant leurs onglets « phase-1-bis », « p1-bis » et
« pre-bis » : les deux scripts de relevé les reconnaissent), Method (druide Équilibre refait le 23 : nouvelle mise en page, première
liste de raid, lue à la main car `check_method.py` ne lit pas encore ce format), Icy Veins (paladin Sacré du 22 : liste de
raid), ForeverDB (brassards de 12 spés), WoWSims (sets inchangés), Overgear (aucune).

Relu le 29 décembre : Wowhead (9 pages : les trois voleurs, guerriers Armes et Fureur, druides Équilibre et Restauration,
paladin Sacré, chaman Restauration), Method (les trois guerriers refaits le 26 dans la nouvelle mise en page, avec leur
première liste de raid ; `check_method.py` lit maintenant ce format), Icy Veins (chamans Élémentaire et Restauration du 28),
ForeverDB (11 spés : arme principale surtout), WoWSims (version 8e3e958, un set changé), Overgear (aucune).

Relu le 2 janvier 2027 : Wowhead (9 pages : guerrier Armes, les trois chasseurs, prêtre Discipline, ours, mage Givre, paladin
Protection, druide Restauration ; seuls le paladin Protection, le druide et le mage changent d'objets), Method (les trois
voleurs et le paladin Protection dans la nouvelle mise en page, avec leur liste de raid), Overgear (page du 29 décembre :
5 emplacements), ForeverDB (2 emplacements : paladin Protection, mage Givre), WoWSims (version 718355b), Icy Veins (aucune).
Bijoux de raid du mage Givre chez Wowhead : l'onglet « General DPS », pas celui qui dépend de la cible ou de la zone.

Une seule liste de raid existait le 11 décembre : druide Restauration chez Wowhead, présentée comme expérimentale. Le butin
de raid d'une page n'entre pas dans ces fichiers : il reste classé par les poids de stats.

## Classement « Raid » (depuis le 18 décembre 2026)

La page Meilleur équipement propose deux listes : « Avant raid » (le classement des 5 sources ci-dessus, sans le butin
de raid) et « Raid » (avec le butin de raid). Le classement de raid (`ns.BIS_RAID` de `BisConsensus.lua`) vient de :

| Source | Fichier | Couverture au 22 décembre |
|---|---|---|
| WoWSims Forever | `BisData.lua` (`BIS_RAID_SETS`, sets `raid*`, `bis_*`, `p1_unsealed_wrath`, sets de raid des voleurs) | mages, chasseurs, voleurs, guerriers, paladin Vindicte |
| Wowhead | `wowhead-raid.json` (onglet « Raid BiS » de chaque emplacement, sinon le tableau unique qui range tout ensemble ; Vindicte : onglet « Unsealed Wrath ») | spés dont la page cite du butin de raid |
| Icy Veins | `icy-veins-raid.json` (« Full Raid Best in Slot », puis les options par emplacement) | les 28 spés sauf celles sans liste de raid sur leur page |
| Method | `method-raid.json` (« BIS Gear » avant « Pre-Raid ») | prêtre Sacré, paladin Protection |

Overgear n'a que l'avant raid. Une seule source suffit pour une spé (elle n'en a pas d'autre) ; l'addon le dit
(« liste de raid de Wowhead »). Depuis le 22 décembre, les 28 spés ont une liste de raid ; une spé sans liste serait classée par ses poids de stats, butin de raid compris, et la page le dirait.
Relevé : `wowhead_raid_extract.js` dans la console de chaque page de `wowhead.json`, résultats dans `wowhead-raid.json`
(champ `read`, contrôlé par `check_age.py` comme les autres). Les sets de raid de WoWSims viennent avec `gen_bis.py`.
Pas de liste PvP dans ces sources (Wowhead et Icy Veins n'ont pour Forever que des guides de champs de bataille et des
classements de spés).

Butin de raid écarté : récompenses de la tête d'Onyxia (18403, 18404, 18406), objets lâchés dans un raid (zone de raid de `ns.INSTANCES`, dont The Barrow Deeps de Wowhead =
zone 16871), pièces échangées contre les jetons de palier 1 (Loren Ravenlock, `v:616:268044`), et objets de niveau 65
sans source dans `ItemsData.lua` à partir du numéro 278000 (butin du Sommet d'Hyjal que la base ne situe pas encore ;
Wowhead les donne « Unknown »). Les anneaux de réputation des Veilleurs (faction 2819) restent, comme chez Icy Veins et
Method. « Unknown » seul ne suffit pas : Wowhead l'emploie aussi pour d'anciens objets (Teebu's Blazing Longsword).

Depuis le 13 décembre, des pages de Wowhead ont deux onglets par emplacement (« Raid BiS », « Pre-Raid BiS ») et une
colonne « Rank » : `wowhead_extract.js` lit l'onglet d'avant raid, puis met en tête les rangs Pre-raid BiS/Technical et
les pièces de l'ensemble d'avant raid de la page.

## Classement « PvP » (depuis le 18 décembre 2026)

Aucune source de confiance ne publie de liste PvP pour Forever (Wowhead, Icy Veins, Method, Overgear : seulement les
champs de bataille et les grades ; Skill Capped : 14 spés, listes d'avant raid « en cours » du 25 novembre, conditions
d'utilisation introuvables ; Mobalytics : conditions interdisant la reprise). À la demande du 18/12/2026, la liste PvP
reprend celle de ForeverDB en attendant mieux :

| Source | Fichier | Contenu |
|---|---|---|
| ForeverDB | `foreverdb-pvp.json` | section « Gear at level 60 » de https://foreverdb.net/class/<Classe>/<spé>?ht=guides&gs=pvp, 27 spés, ordre de la page |

Limites, dites au joueur : objets rangés par les poids de stats PvP propres au site (marqués « ForeverDB's own, not
Blizzard's ») ; une partie des objets cités vient de Classic (Season of Discovery) et n'existe pas dans Forever : écartés
par `gen_consensus.py` comme tout objet absent de la base. Licence : GNU GPL v3, « Data from ForeverDB » (voir NOTICE.md).
Les variantes (Fureur deux mains, ours, Givrefeu…) reprennent la liste de leur spé de base. Relevé : script de console
lancé sur chaque page (titres H4 de la section, liens `/item/<id>`), comme pour Wowhead.

Poids PvP (depuis le 22 décembre 2026) : champ `weights` de chaque spé, recopié du bloc « PvP stat weights » de la même
page (`details.pg-weights .chip` : valeur, nom de la stat). La page doit être ouverte dans le navigateur : relue par
`fetch`, elle arrive sans ce bloc. `gen_consensus.py` les convertit en `ns.PVP_WEIGHTS` ; `test_choix_jcj.lua` contrôle les
unités en vérifiant que l'addon range les objets cités comme le site (89 % au relevé).

## Sources examinées et écartées (8 décembre 2026)

| Source | Raison |
|---|---|
| [MythicSim](https://mythicsim.com/wow-forever/bis) | Simulateur sérieux (40 builds de Forever), mais ses conditions d'utilisation interdisent de reprendre ses classements en masse sans autorisation écrite (mythicsim.com/terms). |
| [Mobalytics](https://mobalytics.gg/wow-forever/bis-lists/restoration-shaman) | Conditions d'utilisation : consultation privée et non commerciale seulement (mobalytics.gg/terms). |
| GearQuest Forever | Sa licence interdit de copier ses données ; classe avec des poids de stats repris d'une base TBC. |
| [Swing Timer](https://swingtimer.com/) | Au niveau 60, simule avec le moteur de WoWSims Forever (page d'accueil du site) : compterait deux fois la même simulation. |
| [ConquestCapped](https://conquestcapped.com/guides/wow-forever/) | Moins fiable : d'accord avec les 5 sources sur 59 % des objets (les 5 sources entre elles : 74 à 80 %). Avec lui, moins d'emplacements décidés par les 1ers choix (397 au lieu de 401) et moins de majorités absolues (354 au lieu de 368). |
| [foreverwow.com](https://foreverwow.com/bis-list/) | Listes du 7 novembre ; met en tête des objets de bas niveau (prêtre Sacré : anneau Electrocutioner Lagnut, niveau 29). |
| [wowtbc.gg](https://wowtbc.gg/warcraftforever/bis-list/holy-priest/) | Fiable (d'accord avec les 5 sources sur 73 % des objets) mais n'apporte pas de majorité : en 6e source, plus d'égalités (17 emplacements au lieu de 10) et moins d'emplacements décidés par les 1ers choix (396 au lieu de 401) ; avec ConquestCapped en 7e, 402, au prix d'une source moins fiable. Listes sans date. |
| [Warcraft Tavern](https://www.warcrafttavern.com/forever/guides/restoration-shaman/) | Pas de liste d'équipement d'avant raid pour Forever. |
| Timesaver, RankedBoost | Classements automatiques par poids de stats (accord 19 à 24 %). |
| BISGuide Forever, Eternadex, WoW Forever Progress | Projets récents faits à la main (erreurs visibles pour Eternadex) ou qui recomptent les guides déjà repris. |

## Mettre à jour (avant chaque version, et après chaque mise à jour du jeu)

Les listes changent avec les réglages de classes et les découvertes, pas seulement avec les nouveaux donjons. La
publication refuse des listes relues il y a plus de 3 jours (`check_age.py --max 3`, dans
`.github/workflows/release.yml`).

0. `python3 tools/bis_sources/check_method.py` : pages de Method dont la date a changé.

1. Relire la liste de chaque spé sur chaque site et remplacer `slots` dans le fichier de la source (mêmes clés :
   head, neck, shoulders, back, chest, wrist, hands, waist, legs, feet, finger, trinket, mainhand, twohand, offhand,
   ranged ; les deux premiers anneaux et bijoux d'abord). Mettre à jour `read` (date du relevé).
   Pour Wowhead et Icy Veins, ouvrir chaque page dans un navigateur et exécuter `wowhead_extract.js` ou
   `icyveins_extract.js` dans la console. Ces sites bloquent les téléchargements automatiques. Icy Veins affiche la
   date de la page : seules celles qui ont changé depuis `updated` sont à relire.
2. `python3 tools/gen_bis.py <wowsims-forever>`, sur une copie à jour (écrit aussi `wowsims.txt`).
3. `python3 tools/gen_consensus.py` régénère `BisConsensus.lua` et `tools/test/bis_heads.lua` (il dit combien
   d'emplacements sont décidés par les 1ers choix, les citations, la place moyenne ou les poids de stats).
4. `bash tools/test/run_all.sh` : `test_bis_consensus.lua` vérifie que chaque spé suit les sources, dans les deux camps.
