# Sources des talents conseillés (consensus des guides)

Relevé du **22/12/2026**, relu le **02/01/2027** (Wowhead : chasseur Précision, guerrier Fureur, chaman Restauration ; Method : voleur Finesse, guerrier Protection). Demande : « faire comme pour les équipements, comparer les sources les plus fiables et
regarder celles qui correspondent le plus souvent ». `tools/gen_talent_consensus.py` lit ces fichiers et écrit
`FORGEVER/TalentConsensusData.lua` (et `tools/test/fixture_trees_live.lua`).

## Sources

Un seul build par guide et par spécialisation : le **build principal PvE (donjon et raid)**, c'est-à-dire le premier
présenté par le guide.

| Fichier | Guide | Pages | Format du build |
|---|---|---|---|
| `icyveins.txt` | Icy Veins | `https://www.icy-veins.com/wow-forever/<spé>-pve-spec-builds-talents` | `spells` : `sort:rang` |
| `wowhead.txt` | Wowhead (Forever) | `https://www.wowhead.com/forever/guide/classes/<classe>/<spé>/talent-builds-pve-…` | `digits` |
| `method.txt` | Method | `https://www.method.gg/wow-forever/class-guides/<spé>/talents` | `nodes` : `nœud:rang` |
| `warcrafttavern.txt` | Warcraft Tavern | `https://www.warcrafttavern.com/forever/guides/<spé>/` | `wt` |
| `wowsims.txt` | WoWSims Forever (simulateur) | préréglages de `github.com/wowsims/forever` (`ui/specs/…`) | `digits` |
| `tools/talent_builds/*.txt` | ForeverDB | `https://foreverdb.net/class/<Classe>/talents` (build de niveau 60) | `digits` |

Précisions sur certains guides :

- **Icy Veins, druide farouche :** « Cat DPS » sert au groupe, « Bear Tank Only » au tank.
- **Wowhead, druide tank :** le build « (1) ».
- **Warcraft Tavern :**
  - Pas de paladin, de prêtre ni de guerrier, car leurs builds ne sont donnés qu'en image.
  - Le build hybride du druide farouche sert au tank.
- **WoWSims :** le préréglage par défaut de chaque spécialisation (lien dans le fichier).

Les lignes des fichiers ont toutes le même format : `CLASSE|spé-usage|titre du build|format|build|adresse`.

Formats des builds :

- **digits :** un chiffre par talent, dans l'ordre rangée puis colonne, avec un `-` entre les arbres.
- **spells :** le sort du rang 1 de chaque talent, et son rang.
- **nodes :** le nœud du jeu. `method_nodes.txt` donne pour chaque nœud sa définition de talent, qui est la même que
  `définition` dans `trees.txt`.
- **wt :** `A/B/C` donne l'arbre, puis un caractère en base 36 par point, égal à la case `rangée*4+colonne` (à partir
  de 0).

## Arbres

`trees.txt` contient les arbres **actuels** du jeu, après la refonte des talents (talents renommés ou déplacés, rangs
changés).

- **Origine :** les arbres de WoWSims Forever (`ui/sim/talents/trees/*.json`, branche master au 22/12/2026).
- **Contrôle :** les codes ForeverDB décodés en jeu sur l'arbre réel passent tous sur ces arbres.
- **Ancienne fixture :** `tools/test/fixture_trees.lua` (client 1.60.1) est antérieure à la refonte.

Un talent renommé qui reste sur la même case avec les mêmes rangs est rattaché à son nouveau sort (`RENAMED` dans le
script). Seul cas : Icy Veins donne encore Moonfury (16896) sur la case d'Équilibre devenue 408258.

## Règles

1. Chaque build est vérifié sur l'arbre : rangs maximum, 5 points par rangée au-dessus, prérequis au rang maximum, et
   **40 à 51 points**. Un guide qui ne donne que le cœur du build (44 points par exemple) ne vote que pour ces points.
2. Il faut au moins deux guides valides pour une spécialisation.
3. Chaque guide vote pour chacun de ses points (talent T au rang r). Le consensus est le build légal de 51 points qui
   recoupe le plus de votes :
   - pose gloutonne du point permis le plus voté ;
   - puis échanges tant qu'ils gagnent des votes.
4. En cas d'égalité, on départage dans cet ordre :
   - le guide le plus proche de l'avis général ;
   - l'arbre de la spécialisation ;
   - la case la plus haute.
5. Dans l'addon, le consensus remplace le build ForeverDB du même usage (groupe, soins, tank). Les builds ForeverDB
   de montée de niveau et de PvP restent proposés. Si le consensus ne se pose pas en entier sur l'arbre du joueur, le
   build ForeverDB est repris.

## Écartés au relevé du 22/12/2026

- **Warcraft Tavern, Équilibre :** ancien arbre (Improved Starfire 5/2).
- **Warcraft Tavern, Assassinat :** ancien arbre (Lethality 5/2, Seal Fate 5/3…).

## Mettre à jour

1. Relever à nouveau les builds dans les fichiers ci-dessus :
   - Method, Warcraft Tavern, WoWSims : `check_sources.py` donne les écarts.
   - Icy Veins : dans un navigateur, chaque case du calculateur est un `input[data-talenturlid]` dont la valeur est le
     rang, et le sort est le `data-spell` voisin. Seules les pages dont « Last Updated » a changé sont à relire.
   - Wowhead : le build est dans la source de la page, `[talent=<classe>/v…<build>_t0`, sous le titre « PvE Raid Build ».
   - ForeverDB : ouvrir `/class/<Classe>/<spé>?ht=talents` ; le build est le paramètre `t` de l'adresse.
   Puis mettre la date dans `gen_talent_consensus.py` et `tools/fraicheur/releve.json`.
2. Lancer `python -X utf8 tools/gen_talent_consensus.py`, qui écrit les données et affiche le rapport (accord, builds
   écartés).
3. Lancer `tools/test/test_talent_consensus.lua`.
