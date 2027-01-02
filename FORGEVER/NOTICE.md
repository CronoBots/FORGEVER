# FORGEVER — licence et crédits

FORGEVER est distribué sous licence **GNU GPL version 3 ou ultérieure** (voir `LICENSE.md`).
Copyright (c) 2026 Vincent (CronoBots).

## Données et code de tiers

- **Quintessence aquatique et Sceptre des Sables changeants (Guild.lua, page Harmonisations)** : numéros, titres et
  suites des quêtes tirés de [QuestieDB](https://github.com/Questie/QuestieDB) (données WoW Forever, GPL-3).
  **Clé des égouts de Dalaran et Sac de couchage douillet** : quêtes propres à WoW Forever, ordre et lieux relevés dans les
  guides publics de [Warcraft Tavern](https://www.warcrafttavern.com/forever/guides/) (City of Dalaran Quests, Cozy
  Sleeping Bag Guide) ; leur titre est donné par le jeu.
- **Monstres à tuer de chaque quête (FORGEVER_Quetes/QuetesMonstresData.lua, quêtes du groupe dans l'infobulle d'un
  monstre)** : objectifs « à tuer » tirés de [QuestieDB](https://github.com/Questie/QuestieDB) (données WoW Forever,
  GPL-3). Généré par tools/gen_quest_kills.lua.
- **Passages des donjons (DonjonTrajet.lua, donjon étape par étape)** : place des portes, coffres et autels d'après
  [cMaNGOS classic-db](https://github.com/cmangos/classic-db) (GPL-3.0, table « gameobject ») ; ce qui ouvre quoi relevé
  dans les scripts d'instance de [cMaNGOS](https://github.com/cmangos/mangos-classic) (GPL-2.0) et sur
  [warcraft.wiki.gg](https://warcraft.wiki.gg/) ; textes écrits pour FORGEVER. Liste des objets d'une carte :
  tools/donjon/objets_carte.py.
- **Sources d'objets manquantes (ItemsData.lua)** : pour les objets que WoWSims laisse sans source, la quête, le
  vendeur ou le monstre tirés de [forever-db](https://github.com/foreverfraddons/forever-db) (Fatedfr et ses
  contributeurs, licence GPL-3.0), seulement quand le butin a été relevé par des joueurs sur Forever. Généré par
  tools/foreverdb/gen_item_sources.lua.
- **Étapes des harmonisations et du set de donjon (HarmonisationsData.lua)** : niveau, niveau requis, objectif (français
  et anglais), où prendre et où rendre chaque quête, tirés de [QuestieDB](https://github.com/Questie/QuestieDB) (données
  WoW Forever, GPL-3) : quêtes, PNJ, objets du décor, noms français et cartes. Généré par tools/gen_harmonisations.lua.
- **Quêtes des 9 donjons propres à WoW Forever (InstQuestsForever.lua)** : liste des quêtes et ordre des suites relevés
  dans les guides « … Quests » de [Warcraft Tavern](https://www.warcrafttavern.com/forever/guides/) ; niveau, camp, donneur
  et textes anglais tirés de [forever.warcraftdb.com](https://forever.warcraftdb.com/) ; noms et objectifs français tirés
  des infobulles de [Wowhead Forever](https://www.wowhead.com/forever/fr/). Générés par tools/gen_forever_dungeon_quests.py.
- **Récompenses du bibliothécaire (HubLivres.lua)** : quêtes « Ami de la bibliothèque » et « Mécène de la bibliothèque »,
  objets au choix et niveau requis tirés de [forever.warcraftdb.com](https://forever.warcraftdb.com/) et des infobulles de
  [Wowhead Forever](https://www.wowhead.com/forever/fr/) ; nombre de livres de chaque palier d'après l'addon
  [OneForAll - Forever](https://github.com/smoergi/OneForAll_Forever) (Smoergi), licence GPL-3.0-or-later. Sceptre de
  Celebras (Guild.lua) : quêtes tirées de [QuestieDB](https://github.com/Questie/QuestieDB) (données WoW Forever).
- **Clés des donjons (Instances.lua)** : objets, quêtes et camps d'après l'addon
  [OneForAll - Forever](https://github.com/smoergi/OneForAll_Forever) (Smoergi), licence GPL-3.0-or-later, lui-même
  d'après [QuestieDB](https://github.com/Questie/QuestieDB) (données WoW Forever) ; textes écrits pour FORGEVER.
- **Territoire des donjons et donjons ajoutés par Forever (Instances.lua)** : camp de la zone de l'entrée et liste des
  instances propres à WoW Forever d'après l'addon [OneForAll - Forever](https://github.com/smoergi/OneForAll_Forever)
  (Smoergi), licence GPL-3.0-or-later. **Ensembles des livres de bibliothèque et camp de leurs zones (HubLivres.lua)** :
  d'après le même addon.
- **Où trouver les composants (ComposantsData.lua)** : marchands, créatures, dépeçage, pêche, contenants et composants
  vendus en quantité limitée d'après l'addon [OneForAll - Forever](https://github.com/smoergi/OneForAll_Forever) (Smoergi),
  licence GPL-3.0-or-later, lui-même d'après [QuestieDB](https://github.com/Questie/QuestieDB) et Wowhead Forever ; noms
  français et zones des PNJ tirés de QuestieDB. Généré par tools/gen_reagent_sources.lua.
- **Notes des quêtes de donjon (InstNotesData.lua)** : conseils de chaque quête (textes anglais et français) d'après
  l'addon [OneForAll - Forever](https://github.com/smoergi/OneForAll_Forever) (Smoergi), licence GPL-3.0-or-later ;
  français remis au tutoiement pour FORGEVER (tools/i18n/notes_tu.txt). Généré par tools/gen_dungeon_notes.lua.
- **Crochetage des voleurs (PlanMetier.lua)** : où monter de 1 à 300 (coffres et cantines, zones, paliers) d'après le
  guide de récolte de l'addon [OneForAll - Forever](https://github.com/smoergi/OneForAll_Forever) (Smoergi), licence
  GPL-3.0-or-later (Data/GatheringGuide.lua, lui-même d'après les guides Forever de wow-professions.com) ; textes écrits
  pour FORGEVER. Marge « assez 9 fois sur 10 » du plan de métier : même principe (loi normale, 1,2816 écart type) que
  l'aide à la montée de métier de OneForAll ; calcul écrit pour FORGEVER.
- **Boss et quêtes des donjons (BossInfoData.lua)** : niveau, type de créature, boss d'un seul camp, facultatifs ou appelés,
  leur description, quêtes de métier, objets reçus en plus, objet qui commence une quête et quêtes qui se ferment d'après
  l'addon [OneForAll - Forever](https://github.com/smoergi/OneForAll_Forever) (Smoergi), licence GPL-3.0-or-later, lui-même
  d'après [QuestieDB](https://github.com/Questie/QuestieDB), Wowhead Forever, foreverchanges.pro et CMaNGOS ; textes
  français écrits pour FORGEVER. Généré par tools/gen_boss_info.lua.
- **Objets de campement (CampementData.lua)** : effet de chaque objet et sa traduction française d'après l'addon
  [OneForAll - Forever](https://github.com/smoergi/OneForAll_Forever) (Smoergi), licence GPL-3.0-or-later. Généré par
  tools/gen_camping.lua.
- **Calculateur de faveurs (Caisses.lua)** : bonus d'héritage « Performance Bonus » (+15 %), étiquette d'expédition
  (+50 faveurs sur la première caisse, quêtes 98247 et 98248) et plafond de 6000 faveurs d'après l'addon
  [OneForAll - Forever](https://github.com/smoergi/OneForAll_Forever) (Smoergi), licence GPL-3.0-or-later ; calcul écrit
  pour FORGEVER. Les cinq étapes du guide des caisses (page « Comment ça marche », HubCaisses.lua) suivent celles de son
  guide de faveur (ExtraData.lua, CRATE_STEPS), réécrites en français.
- **Maîtres de métier (TrainersData.lua)** : noms, titres, positions et zones tirés de
  [QuestieDB](https://github.com/Questie/QuestieDB) (données WoW Forever), par l'équipe Questie et ses contributeurs.
  Utilisés selon les conditions GPL-3 indiquées par l'équipe Questie (voir le LICENSE.md de QuestieDB).
  Questie et son logo ne sont pas utilisés ; FORGEVER n'est pas un projet de l'équipe Questie.
- **Seuil des maîtres de métier (TrainerMinData.lua)** : à partir de quelle compétence chaque maître ouvre sa fenêtre,
  d'après les rangs qu'il enseigne relevés par [OneForAll - Forever](https://github.com/smoergi/OneForAll_Forever) (Smoergi),
  licence GPL-3.0-or-later, d'après CMaNGOS classic-db (GPL-3). Généré par tools/gen_trainer_min.lua. Les PNJ qui
  apprennent les potions décolorées viennent du même fichier (ProfessionFees.lua).
- **Noms français des PNJ (NpcNamesFR.lua)** : tirés de QuestieDB (l10n Forever, frFR), mêmes conditions GPL-3.
- **Quêtes des donjons et raids (InstQuestsData.lua)** : niveau, camp, donneur, préalables, nom et objectif en français, tirés de QuestieDB (l10n Forever, frFR), mêmes conditions GPL-3. Généré par tools/gen_inst_quests.py.
- **Sets gris, blancs et verts de la transmogrification (LooksData.lua)** : objets et apparences lus dans les tables du client
  WoW Forever sur [wago.tools](https://wago.tools) ; vendeurs, quêtes et noms français des PNJ tirés de QuestieDB, mêmes
  conditions GPL-3. Généré par tools/gen_looks.py.
- **Sorts du maître de classe (TrainerData.lua) et recettes des métiers (RecipesData.lua)** : addon « What's Training? »,
  version WoW Forever, de Sveng (Fusionpit), licence MIT, mention d'origine « Copyright (c) 2019 » (texte de la licence ci-dessous).
- **Réputations requises chez les intendants (RepReqsData.lua)** : données « Armory » de l'addon
  [OneForAll - Forever](https://github.com/smoergi/OneForAll_Forever) (Smoergi), licence GPL-3.0-or-later.
- **Composants, paliers et catégories des recettes (RecipeDetailsData.lua)** : tables du client WoW Forever lues sur
  [wago.tools](https://wago.tools), contrôlées avec les recettes de l'addon
  [OneForAll - Forever](https://github.com/smoergi/OneForAll_Forever) (Smoergi), licence GPL-3.0-or-later, qui donne aussi
  les recettes vendues par les marchands et absentes de « What's Training? » (noms vérifiés sur Wowhead Forever).
  Généré par tools/gen_recipe_details.py. La page Métiers s'inspire de la présentation de OneForAll ; son code est propre
  à FORGEVER.
- **Relief et chemins à pied (ReliefData.lua)** : hauteurs, pentes, eau et trous du terrain lus dans les fichiers officiels du
  client WoW Forever (cartes ADT et WDT, tables LiquidType, UiMap et UiMapAssignment, version 1.60.1.71346) sur
  [wago.tools](https://wago.tools). Généré par tools/relief/gen.js ;
  gros arbres et rochers ajoutés par tools/relief/obstacles.js, d'après les fichiers du jeu installé.
- **Lieux des objectifs de quête (ObjectifsData.lua)** : monstres, objets, lieux à découvrir et ce qui donne chaque objet,
  tirés de [QuestieDB](https://github.com/Questie/QuestieDB) (données WoW Forever, corrections comprises), mêmes conditions
  GPL-3 ; regroupés par lieu par tools/relief/objectifs.lua et tools/relief/gen.js.
- **Récompenses des quêtes (RecompensesData.lua)** : expérience (relevée en jeu sur WoW Forever par les joueurs de Questie,
  support/Forever/QuestXP/xpDB-traces.lua, sinon la base Classic de QuestieDB), réputations, objets et quêtes qui en ouvrent
  une autre, tirés de [QuestieDB](https://github.com/Questie/QuestieDB) (données WoW Forever, corrections comprises), mêmes
  conditions GPL-3. Généré par tools/gen_quest_rewards.lua. L'argent est lu dans le jeu.
- **Effets des enchantements (EnchantEffectsData.lua)** : texte officiel de chaque enchantement, en français et en anglais,
  lu dans les tables du client WoW Forever sur [wago.tools](https://wago.tools). Généré par tools/gen_enchant_effects.py.
- **Où trouver chaque recette (RecipeSourcesData.lua)** : créatures, boss, vendeurs et contenants de l'addon
  [OneForAll - Forever](https://github.com/smoergi/OneForAll_Forever) (Smoergi), licence GPL-3.0-or-later, d'après QuestieDB et
  Wowhead Forever (infobulles publiques) ; zones et noms français des PNJ tirés de QuestieDB (GPL-3) ; numéros des lieux lus sur
  [wago.tools](https://wago.tools). Généré par tools/gen_recipe_sources.lua, complété le 11/12/2026 avec les vendeurs et le
  butin donnés par « What's Training? » v12 (licence MIT).
- **Recettes qui tombent sur des monstres de toutes les zones (RecipeWorldData.lua)** : niveaux des monstres et zone, tirés de
  « What's Training? » v12 (Fusionpit), licence MIT (texte ci-dessous). Généré par tools/gen_recipe_world.lua.
- **Vendeurs de grimoires du démoniste (Services.lua)** : ce que vend chaque vendeur hors des capitales, et Greshka à
  Stonard, d'après l'addon [OneForAll - Forever](https://github.com/smoergi/OneForAll_Forever) (Smoergi), licence
  GPL-3.0-or-later (Data/WarlockGrimoires.lua), lui-même d'après [QuestieDB](https://github.com/Questie/QuestieDB).
- **Sorts appris par quête, grimoires du démoniste, rangs qui remplacent les précédents, factions des maîtres
  (TrainerExtraData.lua) ; donneurs des quêtes de recette (RecipeQuestGiversData.lua)** : « What's Training? » v12
  (Fusionpit), version WoW Forever, licence MIT (texte ci-dessous). Règle de prix de Forever (10 % à Honoré, 10 % de plus
  au grade 3 en PvP) relevée par What's Training (Pricing.lua). Générés par tools/gen_trainer_extra.lua et
  tools/gen_recipe_quest_givers.lua.
- **Variantes des objets à enchantement aléatoire (VariantesData.lua)** : arbres de variantes, parts de budget et noms
  (« de la chouette »…) lus dans les tables du client WoW Forever sur [wago.tools](https://wago.tools) (ItemXBonusTree,
  ItemBonusTreeNode, ItemBonus, ItemNameDescription, RandPropPoints) ; valeurs contrôlées sur les infobulles de
  [Wowhead Forever](https://www.wowhead.com/forever). Généré par tools/gen_variantes.py.
- Monstres de chaque zone (`FORGEVER_Monstres/MonstresZoneData.lua`, page « Monstres à marquer ») : noms anglais et français, niveaux et
  rang tirés de [QuestieDB](https://github.com/Questie/QuestieDB) (données WoW Forever, GPL-3) ; qui peut être attaqué
  d'après la table des camps du jeu (wago.tools) ; l'apparence de chaque monstre (son portrait) vient de
  [classic-db de cMaNGOS](https://github.com/cmangos/classic-db) (GPL-3). Généré par `tools/gen_monstres_zone.py`.
- Rondes des monstres qui patrouillent (`FORGEVER_Monstres/TrajetsData.lua`, tracées sur la carte à la demande) : points de passage de
  [classic-db de cMaNGOS](https://github.com/cmangos/classic-db) (GPL-3, valeurs de Classic), posés sur les cartes du
  jeu avec la table UiMapAssignment (wago.tools). Généré par `tools/gen_trajets.py`.
- Montures et mascottes (`FORGEVER/CollectionData.lua`, page « Montures et mascottes ») : la liste, les sorts, les objets et les
  prix viennent des tables du client WoW Forever (wago.tools : Mount, BattlePetSpecies, ItemEffect, ItemXItemEffect, ItemSparse,
  Map, UiMapAssignment) ; les marchands, le butin et les quêtes de cMaNGOS classic-db (GPL-2) ; les quêtes propres à Forever et
  les noms français des personnages de QuestieDB (GPL-3). Généré par `tools/gen_collection.py`. Cinq phrases écrites à la main
  (montures de classe, Jubelin), d'après Classic.
- Où trouver un ingrédient (`FORGEVER_Monstres/OuTrouverData.lua`, page « Où trouver ») : taux de butin et lieux des monstres de
  [classic-db de cMaNGOS](https://github.com/cmangos/classic-db) (GPL-3, valeurs de Classic) ; noms des objets de la
  table ItemSparse du client (wago.tools). Depuis le 27/12/2026, des mêmes sources : ce que donnent les filons et les plants
  (`gameobject_loot_template`), la pêche par zone (`fishing_loot_template`, zones rattachées par la table AreaTable du client),
  les objets qui s'ouvrent (`item_loot_template`) et les objets posés dans le monde (`gameobject`). Généré par `tools/gen_ou_trouver.py`.
- **Rotation des bijoux (ConfortBijoux.lua)** : l'idée d'une liste de priorité qui change de bijou hors combat vient de
  l'addon « Forever Trinket Menu » de sk0lu (licence MIT, « Copyright (c) 2026 sk0lu ») ; code écrit pour FORGEVER.
- **Talent « Heures supplémentaires » (PlanMetier.lua)** : les numéros de l'arbre et du nœud, et le relevé de 408
  fabrications qui montre que la chance est multipliée, viennent de l'addon « SkillUp Forever » de cjber (GPL-3) ;
  code écrit pour FORGEVER.
- **Désenchantement (ConfortCadresData.lua)** : la liste des baguettes d'enchanteur que le jeu refuse de désenchanter
  vient de l'addon « Disenchantry » de x_Raven_x, licence MIT (« Copyright (c) 2026 x_Raven_x », « Copyright (c) 2026
  Rakuga »). Du même addon, des idées seulement (ConfortDesenchant.lua, code écrit pour FORGEVER) : remettre un objet à
  plus tard, le total depuis toujours et la touche de raccourci.
- **Désenchantement sur WoW Forever (ConfortCadresData.lua, DesenchantAppris.lua, tools/gen_desenchant.py)** : ce que
  Forever change aux chances (essence des armes vertes de 21 à 30, bleus sous le niveau 21, épiques dès 56, bleus qui
  donnent ce que donne un vert), l'effet du Récupérateur arcanique, les deux drapeaux des fichiers du jeu à lire, et les
  règles pour corriger la table d'après les résultats du joueur viennent de l'addon « Disenchant Forever » d'aur3o,
  licence MIT (« Copyright (c) 2026 aur3o »). La liste des objets refusés est tirée par FORGEVER des fichiers du jeu ;
  code écrit pour FORGEVER.
- **Bancs de poissons (FORGEVER_Rares/BancsData.lua)** : les endroits où un banc peut apparaître et ce qu'on y pêche
  viennent de [cMaNGOS classic-db](https://github.com/cmangos/classic-db) (GPL-3.0 ; valeurs de Classic), avec quelques
  points de [QuestieDB](https://github.com/Questie/QuestieDB) (GPL-3.0). Généré par tools/gen_bancs.py ; code écrit pour
  FORGEVER.
- **Crâne de l'aperçu des drains (ConfortDrains.lua)** : le montage qui laisse le jeu comparer la vie cachée d'un monstre à
  tes dégâts à venir (longue barre invisible dans une petite fenêtre) vient de l'addon « Does It Die » de Joe Greive,
  licence MIT, « Copyright (c) 2026 Joe Greive » (texte de la licence ci-dessous) ; code écrit pour FORGEVER. Du même
  addon : l'idée de mesurer les coups sur les dégâts annoncés par le jeu, et le relevé en jeu des coups de la
  malédiction d'agonie (quatre faibles, quatre moyens, quatre forts) ; et l'idée de l'icône du coup de grâce qui
  tue (ConfortCoupDeGrace.lua : force comptée au plus bas, apprise des vrais coups).
- **Page Confort (Confort*.lua, HubConfort.lua)** : la liste des aides et leur comportement s'inspirent de la page
  « Quality of Life » de [OneForAll - Forever](https://github.com/smoergi/OneForAll_Forever) (Smoergi), licence
  GPL-3.0-or-later ; code écrit pour FORGEVER, même licence.
- **Désenchantement, herbes et filons (ConfortCadresData.lua)** : chances de désenchantement (estimation d'après Classic),
  compétences requises et noms français tirés de [OneForAll - Forever](https://github.com/smoergi/OneForAll_Forever)
  (Smoergi), licence GPL-3.0-or-later. Formulation des bonus verts relevée sur
  [Wowhead Forever](https://www.wowhead.com/forever). L'idée de la lueur des récoltes vient de l'addon « Lueur »
  d'Armytille, licence MIT ; l'effet est réécrit avec une image du jeu.
- **Lieux et voyages (LieuxData.lua)** : entrées des donjons propres à Forever et livres de bibliothèque tirés de OneForAll
  (GPL-3.0-or-later) ; maîtres de vol et entrées de [QuestieDB](https://github.com/Questie/QuestieDB) (GPL-3) ; passages
  entre zones de Carbonite (GPL-3) ; horaires des bateaux et zeppelins d'« Azeroth Tripview » de Cloverdev (GPL-3) ; lignes
  telluriques et convergences de « Skyborne Leyline & Convergence Marker » de tr0tsky (licence MIT) ; noms et longueur des
  vols lus dans les tables du client sur [wago.tools](https://wago.tools). Généré par tools/gen_lieux.py.
- **Quêtes sur la carte (ConfortQuetesData.lua, ConfortQuetesFRData.lua)** : conditions des quêtes, donneurs et noms français
  tirés de [QuestieDB](https://github.com/Questie/QuestieDB) (GPL-3) ; placement par carte, monstres qui portent les objets
  de quête, livres des bibliothécaires et niveaux conseillés des zones (ConfortExploration.lua) tirés de
  [OneForAll - Forever](https://github.com/smoergi/OneForAll_Forever) (Smoergi), licence GPL-3.0-or-later. Généré par
  tools/gen_confort_quests.py.
- **Poids pendant la montée de niveau (LevelWeightsData.lua)** : forme des poids de chaque arbre de talents du niveau 10
  au niveau 58, tirée de [OneForAll - Forever](https://github.com/smoergi/OneForAll_Forever) (Smoergi),
  licence GPL-3.0-or-later, Data/GearWeights.lua, elle-même tirée de Geared Forever 1.4 (fistedwaffles05, GPL-3.0). Les
  poids du niveau 60 restent ceux des simulations. Généré par tools/gen_level_weights.py.
- **Ensembles (EnsemblesData.lua)** : liste des ensembles d'objets, leurs pièces, classes, camps et paliers de bonus, tirée de
  [OneForAll - Forever](https://github.com/smoergi/OneForAll_Forever) (Smoergi), licence GPL-3.0-or-later, Data/Armory.lua.
  Noms et bonus : ceux du jeu. Généré par tools/gen_set_catalog.py.
- **Réputations (FORGEVER_Quetes/ReputationsData.lua)** : factions, intendants et ce qu'ils vendent à chaque rang, tirés de
  [OneForAll - Forever](https://github.com/smoergi/OneForAll_Forever) (Smoergi), licence GPL-3.0-or-later, Data/Armory.lua
  (d'après Wowhead Forever et QuestieDB). Généré par tools/gen_rep_catalog.py.
- **Familiers (FamiliersData.lua)** : familles, techniques et leurs rangs, bêtes à apprivoiser ou qui enseignent, bêtes rares
  et maîtres des familiers, tirés de [OneForAll - Forever](https://github.com/smoergi/OneForAll_Forever) (Smoergi), licence
  GPL-3.0-or-later (Data/HunterPets.lua, HunterPetTames.lua, HunterPetSpells.lua, PetTrainers.lua, textes français de
  Locales/frFR.lua), d'après [wow-petopia.com/forever](https://www.wow-petopia.com/forever/) ; positions et noms français
  des bêtes de [QuestieDB](https://github.com/Questie/Questie-db) (GPL-3). Généré par tools/gen_pet_catalog.py.
- **Arbres de talents de toutes les classes (TalentClassesData.lua)** : place, rangs et prérequis de chaque talent, données
  de [Talents Forever](https://talentsforever.com) (https://talentsforever.com/data.json), licence
  [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) : « Data from talentsforever.com ». Reprises dans la forme de
  [OneForAll - Forever](https://github.com/smoergi/OneForAll_Forever) (Smoergi), licence GPL-3.0-or-later (TalentData.lua,
  TalentSpellIDs.lua). Noms, icônes et descriptions des talents : ceux du jeu. Généré par tools/gen_talent_classes.py.
- **Quêtes de classe (ClassQuestsData.lua)** : étapes des quêtes de classe et chaînes spéciales de Forever, tirées de
  [OneForAll - Forever](https://github.com/smoergi/OneForAll_Forever) (Smoergi), licence GPL-3.0-or-later
  (Data/ClassQuests.lua, SpecialQuests.lua), d'après [QuestieDB](https://github.com/Questie/Questie-db) (GPL-3). Titres
  des quêtes : ceux du jeu. Généré par tools/gen_class_quests.py.
- **Chances de butin des objets de quête (ConfortButinQuetesData.lua)** : tirées de
  [QuestieDB](https://github.com/Questie/Questie-db) (GPL-3), d'après la base CMaNGOS et les relevés de Wowhead. Généré par
  tools/gen_quest_drops.py.
- **Zones pas encore explorées (ConfortBrouillardData.lua)** : découpage des cartes, lu dans les tables du client WoW Forever
  sur [wago.tools](https://wago.tools) ; les images sont celles du jeu, rien n'est copié. Généré par tools/gen_map_overlays.py.
- **Objets de quête oubliés (ConfortSacsData.lua)** : objets donnés par les monstres et quêtes qui les demandent, tirés de
  [QuestieDB](https://github.com/Questie/QuestieDB) (GPL-3) par OneForAll (GPL-3.0-or-later). Généré par
  tools/gen_confort_data.py.
- **Techniques de familier (ConfortFamilierData.lua)** : bêtes qui enseignent chaque rang d'après
  [Petopia](https://www.wow-petopia.com/forever/) et QuestieDB (GPL-3), sorts lus dans les tables du client sur
  [wago.tools](https://wago.tools), réunis par OneForAll (GPL-3.0-or-later). Généré par tools/gen_confort_data.py.
- **Services sur la carte et maîtrises d'armes (ServicesData.lua)** : maîtres de classe et d'armes, banques, hôtels des
  ventes, auberges, écuries, munitions et réparations tirés de [QuestieDB](https://github.com/Questie/QuestieDB) (GPL-3) ;
  maîtrises d'armes et leur prix tirés de « What's Training? » (Fusionpit), licence MIT. Généré par tools/gen_services.lua.
- **Prix des marchands (PrixMarchandsData.lua)** : prix de base des fournitures et des recettes, lus dans les tables du client
  WoW Forever sur [wago.tools](https://wago.tools). Généré par tools/gen_vendor_prices.py.
- **Nourriture, élixirs, huiles et pierres (ConsommablesData.lua)** : buffs et caractéristiques lus dans les tables du client
  WoW Forever sur [wago.tools](https://wago.tools). Généré par tools/gen_consumables.py.
- **Herbes et filons sur la carte (RecoltesData.lua)** : emplacements, compétence demandée et noms tirés de
  [QuestieDB](https://github.com/Questie/QuestieDB) (GPL-3). Généré par tools/gen_recoltes.lua.
- **Monter un métier (PlanMetierData.lua, PlanMetier.lua)** : ateliers et outils de chaque recette lus dans les tables du
  client WoW Forever sur [wago.tools](https://wago.tools) ; maîtres, quêtes et bêtes à dépecer tirés de QuestieDB (GPL-3) ;
  paliers de récolte vérifiés sur [wow-professions.com](https://www.wow-professions.com/forever/) et
  [games.gg](https://games.gg/world-of-warcraft/guides/). Le chemin est calculé par l'addon. Généré par tools/gen_plan_metier.lua.
- **Pêche (ConfortPeche.lua)** : niveau des eaux et appâts relevés sur
  [Icy Veins](https://www.icy-veins.com/wow-forever/fishing) et
  [Pro Game Guides](https://progameguides.com/wow/wow-classic-fishing-skill-level-by-zone/), cannes et chapeaux lus sur
  [wago.tools](https://wago.tools).
- **Caisses détournées et commissions d'artisan (CaissesData.lua)** : tables du client WoW Forever lues sur
  [wago.tools](https://wago.tools) ; lots, faveurs et quantités vérifiés sur
  [The Forever Era](https://theforeverera.com/en/merchants-favor/), [Zockify](https://www.zockify.com/forever/waylaid-crates/)
  et [MetaForge](https://metaforge.app/wow-forever). Généré par tools/gen_caisses.py.
- **À quoi sert un objet (UsagesData.lua)** : quêtes qui demandent un objet ordinaire, tirées de
  [QuestieDB](https://github.com/Questie/QuestieDB) (GPL-3). Généré par tools/gen_usages.lua.
- **Réaux de Terremine (Reals.lua)** : boss et prix relevés sur [Wowhead Forever](https://www.wowhead.com/forever),
  [forg.gg](https://forg.gg/en/forever/tips/undermine-real) et
  [wowforevertierlist.org](https://wowforevertierlist.org/guides/undermine-reals), puis corrigés par ce que tes boss donnent.
- **Amélioration du set de donjon (SetDonjon.lua)** : quêtes, ordre, classes et noms français tirés de
  [QuestieDB](https://github.com/Questie/QuestieDB) (GPL-3) ; quantités, or et lieux vérifiés sur les guides WoW Forever de
  [Warcraft Tavern](https://www.warcrafttavern.com/forever/guides/dungeon-set-2-quests/) et de
  [Method](https://www.method.gg/wow-forever/dungeon-tier-sets-and-full-tier-dungeon-set-quest-chain-guide-in-wow-forever) ;
  textes écrits pour l'addon.
- **Liste PvP de la page Meilleur équipement (BisConsensus.lua, BIS_PVP)** : « Data from ForeverDB » — section « Gear at level 60 » des guides PvP de foreverdb.net (relevée le 18/12/2026), publiée sous licence GNU GPL v3 (https://foreverdb.net/about). Les objets y sont rangés par les poids de stats PvP propres à ForeverDB ; l'addon la reprend en attendant une source PvP plus sûre. Ces poids (« PvP stat weights » de chaque guide, relevés le 22/12/2026 ; PVP_WEIGHTS) servent aussi aux scores quand le joueur choisit PvP, convertis pour compter le toucher, le critique, la hâte et l'expertise par 1 %. ForeverDB n'est pas associé à ce projet.
- **Builds de talents conseillés (TalentBuildsData.lua)** : répartitions de points publiées par ForeverDB
  (foreverdb.net), citées avec leur source dans l'addon ; ForeverDB n'est pas associé à ce projet.
- **Explications « Pourquoi » de chaque talent (ns.TALENT_WHY, TalentBuildsData.lua)** : rédigées pour l'addon, avec nos
  propres mots, à partir des arbres et effets des talents publiés par ForeverDB (consulté le 07/12/2026).
- **Noms français de l'équipement (NomsEquipementData.lua)** : table ItemSparse du client Forever et de WoW Classic
  (wago.tools), noms du jeu © Blizzard Entertainment, montrés en attendant que le jeu charge l'objet.
- **Effets d'objets chiffrés (ItemEffectsData.lua)** : fréquence de chaque effet (fois par minute, chance par coup,
  temps de recharge) lue dans la base de WoWSims Forever (assets/database/db.json), licence MIT, « Copyright (c) 2022
  wowsims team » ; dégâts, durées et déclencheurs lus dans les tables du jeu Forever (wago.tools). Données seulement,
  aucun code repris ; le calcul et ses hypothèses sont dans tools/gen_item_effects.py.
- **Sets « meilleur équipement » par spé (BisData.lua)** : sets d'avant raid simulés par WoWSims Forever
  (ui/specs/*/gear_sets), licence MIT, « Copyright (c) 2022 wowsims team » ; l'une des 5 sources du classement
  ci-dessous, et classement des variantes que les guides ne traitent pas.
- **Classement d'avant raid des 28 spés (BisConsensus.lua)** : pour chaque emplacement, nombre de sources qui mettent
  un objet en premier dans leur liste « meilleur équipement d'avant raid », et nombre de sources qui le citent,
  relevées le 11/12/2026 : WoWSims Forever (sets ci-dessus),
  [Icy Veins](https://www.icy-veins.com/wow-forever/), [Wowhead](https://www.wowhead.com/forever/guides/classes),
  [Method](https://www.method.gg/wow-forever/class-guides) et [Overgear](https://overgear.com/guides/wow-forever/pre-raid-bis/).
  Seuls des numéros d'objet et des décomptes sont repris, ni textes ni images. Ces sites ne sont pas associés à ce
  projet. Généré par tools/gen_consensus.py ; listes et adresses des pages dans tools/bis_sources/.
- **Objets, ensembles et enchantements** : base de [WoWSims Forever](https://github.com/wowsims/forever), licence MIT,
  « Copyright (c) 2022 wowsims team » (texte de la licence ci-dessous). Contrôlés le 11/12/2026 avec les tables du client
  WoW Forever et les correctifs de Blizzard sur [wago.tools](https://wago.tools) (pénalités, bonus d'ensemble) ; butin des
  raids complété avec [Method](https://www.method.gg/wow-forever/all-wow-forever-phase-1-raid-loot-hyjal-summit-the-barrow-deeps-and-onyxias-lair).
- **Poids de l'expertise (Data.lua)** : préréglages de poids de [WoWSims Forever](https://github.com/wowsims/forever)
  (ui/specs/*/presets.ts et ui/specs/druid/feral_ep.ts, commit ee21e3521a du 08/12/2026), licence MIT ; seuls des
  nombres sont repris, convertis en points de puissance d'attaque par 1 %.
- **Enchantements présents sur les serveurs et lien avec leur recette (Enchants.lua, NOT_IN_GAME et RECIPE_BY_NAME)** :
  infobulles d'objets (« PTR Only ») et noms anglais des sorts de recette de
  [Wowhead Forever](https://www.wowhead.com/forever), lus le 08/12/2026 ; seuls des numéros sont repris. Généré par
  tools/check_enchants.py. Résultat recoupé avec les données de l'addon
  [Crafter's Journal](https://www.curseforge.com/wow/addons/crafters-journal) (venturaaa_, GPL-3), dont rien n'est
  copié dans l'addon ; deux recettes apprises d'office en prenant Enchantement (bracelets +2 Endurance et +3 Défense,
  « basic » chez Crafter's Journal) sont gardées sur cette base.
- **Chances de butin de secours (DropFallbackData.lua)** : quand Wowhead Forever n'a pas de relevé, chance de Classic
  des tables de [foreverchanges.pro](https://foreverchanges.pro/) (d'après Wowhead) ou chance mesurée sur Forever, telles
  que relevées par l'addon [OneForAll - Forever](https://github.com/smoergi/OneForAll_Forever) (Smoergi), licence
  GPL-3.0-or-later ; seuls les nombres sont repris. Généré par tools/gen_drop_fallback.py.
- **Zone des bêtes à apprivoiser (FamilierZonesData.lua)** : contours des apparitions de chaque bête, calculés par l'addon
  [OneForAll - Forever](https://github.com/smoergi/OneForAll_Forever) (Smoergi), licence GPL-3.0-or-later, d'après les
  apparitions de [QuestieDB](https://github.com/Questie/QuestieDB) (données WoW Forever) ; seuls les nombres sont repris.
  Généré par tools/gen_pet_areas.py.
- **Sorts des boss (BossAbilitiesData.lua)** : numéros des sorts de chaque boss de donjon et de raid tirés de l'addon
  [ForeverDungeons](https://www.curseforge.com/wow/addons/foreverdungeons) 0.24.1 de rakfunk_, « Copyright (c) 2026 Alex
  Bumbac », licence MIT (texte ci-dessous), relevés par son auteur sur les fiches PNJ de Wowhead Forever ; nom, icône et
  texte de chaque sort donnés par le jeu. Généré par tools/gen_boss_abilities.py.
- **Quêtes de donjon ajoutées et boss de 11 objets (InstQuestsData.lua, InstQuestsForever.lua, ItemsData.lua)** : liste de
  ForeverDungeons 0.24.1 (licence MIT) ; chaque quête vérifiée dans [QuestieDB](https://github.com/Questie/QuestieDB) ou sur
  les infobulles de Wowhead Forever et forever.warcraftdb.com, chaque objet sur sa page Wowhead Forever (20/12/2026).
- **Entrées du Sommet d'Hyjal et des Profondeurs des Saisons (LieuxData.lua)** : « /way » des guides de raid de
  [Wowhead Forever](https://www.wowhead.com/forever/guide/raids/hyjal-summit-overview), tels que repris par ForeverDungeons
  0.24.1 (licence MIT) ; positions des guides, à confirmer en jeu.
- **Plans des donjons (DonjonCartesData.lua, Media/Cartes)** : place des salles, des boss et des entrées d'après Forever Simple
  World Map 0.30.2 de Tarolg, copyright (c) 2026 Tarolg, licence MIT (texte ci-dessous), repris par l'addon
  [OneForAll - Forever](https://github.com/smoergi/OneForAll_Forever) (Smoergi), licence GPL-3.0-or-later. Sommet d'Hyjal et
  Profondeurs des Saisons : plans du même addon, place des boss d'après Forever Dungeon Routes de Checkov23, licence GPL-3.0.
  Les images des salles sont celles de la mini-carte du jeu. Généré par tools/gen_donjon_cartes.lua.
  Boss que ces plans ne placent pas : place réelle sur le serveur d'après [cMaNGOS classic-db](https://github.com/cmangos/classic-db),
  licence GPL-3.0 (tools/gen_boss_places.py). Profondeurs de Brassenoire, Cité engloutie, Repaire des Noiregueules, prison
  d'Alcaz, Terrasse du Façonneur et Bastion Krol'dok : plans calculés pour FORGEVER à partir des fichiers du jeu lui-même
  (tables et fichiers du client WoW Forever lus sur wago.tools, tools/gen_donjon_plans_jeu.py), entrée des Profondeurs de
  Brassenoire d'après cMaNGOS classic-db.
- **Gear Score (GearScore.lua)** : formule et nombres (poids des emplacements, tables par qualité, règles du chasseur et des
  deux armes à deux mains) du module GearScore de [TacoTip](https://github.com/kebabstorm/TacoTip) de kebabstorm, licence
  MIT (texte ci-dessous), d'après GearScoreLite de Mirrikat45 ; code écrit pour FORGEVER.
- **Noms français, conditions et prix** : API officielle Blizzard (namespace WoW Forever).
- **Police Inter** : SIL Open Font License 1.1 (`Media/Fonts/OFL.txt`).

Les licences MIT et OFL de ces éléments sont compatibles avec la GPL-3 ; leurs mentions sont conservées.

## Texte de la licence MIT (What's Training?, WoWSims, ForeverDungeons, TacoTip, Forever Simple World Map)

Permission is hereby granted, free of charge, to any person obtaining a copy of this software and associated
documentation files (the "Software"), to deal in the Software without restriction, including without limitation
the rights to use, copy, modify, merge, publish, distribute, sublicense, and/or sell copies of the Software, and to
permit persons to whom the Software is furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all copies or substantial portions of
the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO THE
WARRANTIES OF MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE AUTHORS OR
COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR
OTHERWISE, ARISING FROM, OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE SOFTWARE.
