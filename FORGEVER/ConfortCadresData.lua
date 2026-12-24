local ADDON, ns = ...

-- Données des aides « infobulles » et « récolte » (page Réglages, ConfortInfobulles.lua).

---------------------------------------------------------------------------
-- Désenchantement
---------------------------------------------------------------------------
-- Estimation d'après les chances bien connues de Classic, réunies dans OneForAll (Data/Disenchant.lua, GPL-3) :
-- WoW Forever peut s'en écarter un peu.
-- Vert : { niveau d'objet le plus haut, poussière, min, max, essence, min, max, éclat }. Une armure donne surtout de la
-- poussière (75 %), une arme surtout des essences (75 %), un éclat dans 5 % des cas ; sans éclat possible : 80 %.
-- Relu le 24/12/2026 sur warcraft.wiki.gg (« Disenchanting tables ») : mêmes paliers et mêmes quantités ; écarts corrigés
-- (éclat à 10 % de 21 à 25, 3 % sur les armes dès 51 ; épiques 51-55 : petit éclat brillant). Ce que WoW Forever
-- change (essence des armes vertes 21-30, bleus de bas niveau, épiques dès 56) : plus bas, « Ce que WoW Forever change ».
-- Baguettes fabriquées par les enchanteurs : le jeu refuse de les désenchanter, quels que soient leur qualité et leur
-- niveau (liste reprise de l'addon « Disenchantry » de x_Raven_x, licence MIT, voir NOTICE.md ; 24/12/2026).
-- La liste complète vient maintenant des fichiers du jeu (DesenchantData.lua) ; ces deux baguettes n'y sont pas marquées.
ns.NO_DISENCHANT = ns.NO_DISENCHANT or {}
ns.NO_DISENCHANT[11290], ns.NO_DISENCHANT[247789] = true, true
ns.DISENCHANT_GREEN = {
  { 15, 10940, 1, 2, 10938, 1, 2 },
  { 20, 10940, 2, 3, 10939, 1, 2, 10978 },
  { 25, 10940, 4, 6, 10998, 1, 2, 10978 },
  { 30, 11083, 1, 2, 11082, 1, 2, 11084 },
  { 35, 11083, 2, 5, 11134, 1, 2, 11138 },
  { 40, 11137, 1, 2, 11135, 1, 2, 11139 },
  { 45, 11137, 2, 5, 11174, 1, 2, 11177 },
  { 50, 11176, 1, 2, 11175, 1, 2, 11178 },
  { 55, 11176, 2, 5, 16202, 1, 2, 14343 },
  { 60, 16204, 1, 2, 16203, 1, 2, 14344 },
  { 999, 16204, 2, 5, 16203, 2, 3, 14344 },
}
-- Bleu et violet : { niveau d'objet le plus haut, { objet, chance, min, max }… }
ns.DISENCHANT_HIGH = {
  [3] = {
    { 25, { 10978, 1, 1, 1 } }, { 30, { 11084, 1, 1, 1 } }, { 35, { 11138, 1, 1, 1 } }, { 40, { 11139, 1, 1, 1 } },
    { 45, { 11177, 1, 1, 1 } }, { 50, { 11178, 1, 1, 1 } }, { 55, { 14343, 1, 1, 1 } },
    { 999, { 14344, 0.995, 1, 1 }, { 20725, 0.005, 1, 1 } },
  },
  [4] = {
    -- (épiques sous le niveau d'objet 40 : la table du jeu n'a aucun palier pour eux ; Forever en a pourtant, de niveau
    -- 30 à 35. Palier à part, dit « mal connu », que tes propres désenchantements règlent, 24/12/2026)
    { 39, unsure = true, { 11177, 1, 2, 4 } },
    { 45, { 11177, 1, 2, 4 } }, { 50, { 11178, 1, 2, 4 } }, { 55, { 14343, 1, 2, 4 } }, { 60, { 20725, 1, 1, 1 } }, -- (51-55 : petit éclat brillant, corrigé le 24/12/2026)
    { 999, { 20725, 1, 1, 2 } },
  },
}
-- Ce que WoW Forever change (24/12/2026). Relevé par l'addon « Disenchant Forever » d'aur3o (MIT, voir NOTICE.md) sur
-- les désenchantements de Forever comptés par Wowhead, le 22/12/2026 ; les paliers sont ceux de la table
-- ItemDisenchantLoot du client. « unsure » : trop peu de relevés, l'addon le dit au joueur et apprend de ses résultats.
-- Armes vertes de 21 à 30 : l'essence de magie supérieure, jamais l'essence astrale.
ns.DISENCHANT_WEAPON_ESSENCE = { [25] = 10939, [30] = 10939 }
-- Bleus sous le niveau 21 : poussière et essence, comme un vert. { niveau le plus haut, armure, arme }
ns.DISENCHANT_RARE_LOW = {
  { 15, { unsure = true, { 10940, 0.77, 2, 3 }, { 10938, 0.23, 2, 3 } }, { unsure = true, { 10938, 0.77, 2, 3 }, { 10940, 0.23, 2, 3 } } },
  { 20, { unsure = true, { 10940, 0.75, 2, 3 }, { 10939, 0.20, 1, 2 }, { 10978, 0.05, 1, 1 } },
    { { 10939, 0.75, 2, 3 }, { 10940, 0.20, 2, 3 }, { 10978, 0.05, 1, 1 } } },
}
-- Épiques dès 56 : le cristal n'est pas sûr (70 à 90 % selon l'objet), sinon de grands éclats brillants
ns.DISENCHANT_EPIC_HIGH = {
  { 60, { unsure = true, { 20725, 0.8, 1, 1 }, { 14344, 0.2, 2, 4 } } },
  { 999, { unsure = true, { 20725, 0.8, 1, 2 }, { 14344, 0.2, 2, 4 } } },
}
-- Bleus qui donnent ce que donne un vert : [objet] = niveau du vert auquel il ressemble
ns.DISENCHANT_LIKE_GREEN = {
  [1934] = 20, [1936] = 18, [5444] = 20, [6632] = 20, [6898] = 25, [3562] = 29,
  [6686] = 34, [6688] = 34, [9450] = 34, [10333] = 36, [10329] = 37, [10331] = 38, [9398] = 40,
  [7747] = 41, [7749] = 41, [17508] = 41, [6832] = 42, [10772] = 42, [11265] = 42, [1604] = 45,
  [9419] = 47, [17751] = 51, [10803] = 54, [10804] = 54, [10805] = 54, [12018] = 54, [12041] = 54,
  [11902] = 56, [18345] = 60, [18346] = 60,
  [18347] = 61, [18350] = 61, [18351] = 61, [18352] = 61, [18353] = 61,
}
-- Trois essences inférieures en font une supérieure, et l'inverse : sans prix pour l'une, celui de l'autre sert
ns.ESSENCE_PAIRS = { [10938] = 10939, [10998] = 11082, [11134] = 11135, [11174] = 11175, [16202] = 16203 }
-- Récupérateur arcanique (objet 279985, effet 1283701 « Boosted Disenchanting ») : à côté, chaque lot d'un objet vert
-- peut compter un composant de plus ; les éclats, toujours un par un, ne changent pas.
ns.SALVAGER_ITEM, ns.SALVAGER_BUFF = 279985, 1283701

---------------------------------------------------------------------------
-- Herbes et filons : compétence à avoir pour les récolter
---------------------------------------------------------------------------
-- { compétence, nom anglais, nom français }. Le jeu ne donne aux addons que le nom affiché : les deux langues sont là.
-- Compétences et noms réunis dans OneForAll (QoLExtras.lua et Names_frFR.lua, GPL-3).
ns.NODE_SKILLS = {
  [182] = {
    { 1, "Peacebloom", "Pacifique" }, { 1, "Silverleaf", "Feuillargent" }, { 15, "Earthroot", "Terrestrine" },
    { 50, "Mageroyal", "Mage royal" }, { 70, "Briarthorn", "Eglantine" }, { 85, "Stranglekelp", "Etouffante" },
    { 100, "Bruiseweed", "Doulourante" }, { 115, "Wild Steelbloom", "Aciérite sauvage" }, { 120, "Grave Moss", "Tombeline" },
    { 125, "Kingsblood", "Sang-royal" }, { 150, "Liferoot", "Vietérule" }, { 160, "Fadeleaf", "Pâlerette" },
    { 170, "Goldthorn", "Dorépine" }, { 185, "Khadgar's Whisker", "Moustache de Khadgar" }, { 195, "Wintersbite", "Hivernale" },
    { 205, "Firebloom", "Fleur de feu" }, { 210, "Purple Lotus", "Lotus pourpre" }, { 220, "Arthas' Tears", "Larmes d'Arthas" },
    { 230, "Sungrass", "Soleillette" }, { 235, "Blindweed", "Aveuglette" }, { 245, "Ghost Mushroom", "Champignon fantôme" },
    { 250, "Gromsblood", "Gromsang" }, { 260, "Golden Sansam", "Sansam doré" }, { 270, "Dreamfoil", "Feuillerêve" },
    { 280, "Mountain Silversage", "Sauge-argent des montagnes" }, { 285, "Plaguebloom", "Fleur de peste" },
    { 290, "Icecap", "Calot de glace" }, { 300, "Black Lotus", "Lotus noir" },
  },
  [186] = {
    { 1, "Copper Vein", "Filon de cuivre" }, { 65, "Tin Vein", "Filon d'étain" }, { 65, "Incendicite Mineral Vein", "Filon d'incendicite" },
    { 75, "Silver Vein", "Filon d'argent" }, { 75, "Lesser Bloodstone Deposit", "Gisement de pierre de sang inférieure" },
    { 125, "Iron Deposit", "Gisement de fer" }, { 150, "Indurium Mineral Vein", "Filon d'indurium" }, { 155, "Gold Vein", "Filon d'or" },
    { 175, "Mithril Deposit", "Gisement de mithril" }, { 230, "Truesilver Deposit", "Gisement de vrai-argent" },
    { 230, "Dark Iron Deposit", "Gisement de sombrefer" }, { 245, "Small Thorium Vein", "Petit filon de thorium" },
    { 275, "Rich Thorium Vein", "Riche filon de thorium" }, { 275, "Hakkari Thorium Vein", "Filon de thorium Hakkari" },
    { 75, "Ooze Covered Silver Vein", "Filon d'argent couvert de limon" }, { 155, "Ooze Covered Gold Vein", "Filon d'or couvert de limon" },
    { 175, "Ooze Covered Mithril Deposit", "Gisement de mithril couvert de vase" },
    { 230, "Ooze Covered Truesilver Deposit", "Gisement de vrai-argent couvert de vase" },
    { 245, "Ooze Covered Thorium Vein", "Filon de thorium couvert de limon" },
    { 275, "Ooze Covered Rich Thorium Vein", "Riche filon de thorium couvert de limon" },
  },
}

---------------------------------------------------------------------------
-- Bonus verts raccourcis
---------------------------------------------------------------------------
-- { texte du jeu, texte court }, essayés dans l'ordre ; %1 et %2 : les nombres et les mots du texte. Le texte du jeu
-- est d'abord mis à plat (ConfortInfobulles.lua) : sans « Équipé : », sans majuscule ni point final, « 1.0 % »
-- devenu « 1% », « augmente de 1% vos chances… » devenu « augmente vos chances… de 1% ».
-- Formulations relevées sur Wowhead Forever (français et anglais), objet par objet, le 10/12/2026.
-- free : texte que le jeu écrit aussi sans « Équipé : » devant.
local N, P = "(%d+)", "([%d%.]+)%%"
ns.SHORT_FLIP = { "^%S+ de ([%d%.]+%%) (vos chances .+)$", "augmente %2 de %1" } -- deux tournures pour le même bonus
ns.SHORT_SMALL = { " Against ", " against " }
ns.SHORT_STATS = {
  fr = {
    { "^augmente vos chances de coup critique de " .. P .. "$", "+%1 %% Coup critique" },
    { "^augmente vos chances d'infliger un coup critique de " .. P .. "$", "+%1 %% Coup critique" },
    { "^augmente vos chances d'infliger un coup critique avec [^%d%.]-sorts de " .. P .. "$", "+%1 %% Coup critique des sorts" },
    { "^augmente vos chances d'infliger un coup critique avec [^%d%.]-en mêlée et à distance de " .. P .. "$", "+%1 %% Coup critique en mêlée et à distance" },
    { "^augmente vos chances de toucher de " .. P .. "$", "+%1 %% Toucher" },
    { "^augmente vos chances de toucher avec [^%d%.]-sorts de " .. P .. "$", "+%1 %% Toucher des sorts" },
    { "^augmente vos chances de toucher avec [^%d%.]-à distance de " .. P .. "$", "+%1 %% Toucher à distance" },
    { "^augmente vos chances d'esquiver [^%d%.]-de " .. P .. "$", "+%1 %% Esquive" },
    { "^augmente vos chances de parer [^%d%.]-de " .. P .. "$", "+%1 %% Parade" },
    { "^augmente vos chances de bloquer [^%d%.]-de " .. P .. "$", "+%1 %% Blocage" },
    { "^réduit les chances que vos attaques soient esquivées ou parées de " .. P .. "$", "−%1 %% Attaques esquivées ou parées" },
    { "^augmente les dégâts et les soins des sorts et effets magiques de " .. N .. " au maximum$", "+%1 Dégâts des sorts et soins" },
    { "^augmente les dégâts et les soins des sorts et effets magiques d'un maximum de " .. N .. "$", "+%1 Dégâts des sorts et soins" },
    { "^augmente les soins d'un maximum de " .. N .. " et les dégâts d'un maximum de " .. N .. " pour tous les sorts et effets magiques$", "+%1 Soins, +%2 Dégâts des sorts" },
    { "^augmente les soins des sorts et effets magiques d'un maximum de " .. N .. "$", "+%1 Soins" },
    { "^augmente les dégâts des sorts et effets magiques contre ([^%d%.]+) d'un maximum de " .. N .. "$", "+%2 Dégâts des sorts contre %1" },
    { "^augmente les dégâts des sorts et effets magiques ([^%d%.]+) d'un maximum de " .. N .. "$", "+%2 Dégâts %1" },
    { "^%+" .. N .. " de puissance d'attaque$", "+%1 Puissance d'attaque" },
    { "^%+" .. N .. " à la puissance d'attaque$", "+%1 Puissance d'attaque" },
    { "^%+" .. N .. " à la puissance d'attaque contre ([^%d%.]+)$", "+%1 Puissance d'attaque contre %2" },
    { "^%+" .. N .. " à la puissance d'attaque pour les formes de félin[^%d%.]*$", "+%1 Puissance d'attaque en félin et en ours" },
    { "^augmente la puissance d'attaque de %+?" .. N .. "$", "+%1 Puissance d'attaque" },
    { "^augmente la puissance d'attaque à distance de %+?" .. N .. "$", "+%1 Puissance d'attaque à distance", free = true },
    { "^augmente la valeur de blocage [^%d%.]-de %+?" .. N .. "$", "+%1 Valeur de blocage", free = true },
    { "^rend %+?" .. N .. " points de mana toutes les " .. N .. " s[econdes%.]*$", "+%1 Mana toutes les %2 s", free = true },
    { "^rend %+?" .. N .. " points de vie toutes les " .. N .. " s[econdes%.]*$", "+%1 Vie toutes les %2 s", free = true },
    { "^vos sorts pénètrent " .. N .. " [^%d%.]-résistances? magiques?$", "+%1 Pénétration des sorts" },
    { "^augmente vos vitesses d'attaque et d'incantation de " .. P .. "$", "+%1 %% Vitesse d'attaque et d'incantation" },
    { "^augmente [^%d%.]-vitesse d'attaque de " .. P .. "$", "+%1 %% Vitesse d'attaque" },
    { "^réduit toute la menace générée de " .. P .. "$", "−%1 %% Menace" },
    { "^augmente toute la menace générée de " .. P .. "$", "+%1 %% Menace" },
    { "^augmente votre niveau de camouflage effectif de " .. N .. "$", "+%1 Camouflage" },
    { "^augmente votre niveau de détection du camouflage effectif de " .. N .. "$", "+%1 Détection du camouflage" },
    -- Défense et compétences d'armes : « Défense augmentée de +5 », « armes d'hast augmentées de 1 »
    { "^([^%d%.]+) augmentée?s? de %+?" .. N .. "$", "+%2 %1", name = true },
  },
  en = {
    { "^improves your chance to get a critical strike by " .. P .. "$", "+%1%% Critical Strike" },
    { "^improves your chance to get a critical strike with melee and ranged attacks by " .. P .. "$", "+%1%% Melee and Ranged Critical Strike" },
    { "^improves your chance to get a critical strike with [^%d%.]*spells by " .. P .. "$", "+%1%% Spell Critical Strike" },
    { "^improves your chance to hit by " .. P .. "$", "+%1%% Hit" },
    { "^improves your chance to hit with [^%d%.]*spells by " .. P .. "$", "+%1%% Spell Hit" },
    { "^improves your chance to hit with ranged weapons by " .. P .. "$", "+%1%% Ranged Hit" },
    { "^increases your chance to dodge an attack by " .. P .. "$", "+%1%% Dodge" },
    { "^increases your chance to parry an attack by " .. P .. "$", "+%1%% Parry" },
    { "^increases your chance to block attacks with a shield by " .. P .. "$", "+%1%% Block" },
    { "^reduces chance to be dodged or parried by " .. P .. "$", "-%1%% Attacks Dodged or Parried" },
    { "^increases damage and healing done by magical spells and effects by up to " .. N .. "$", "+%1 Spell Damage and Healing" },
    { "^increases healing done by up to " .. N .. " and damage done by up to " .. N .. " for all magical spells and effects$", "+%1 Healing, +%2 Spell Damage" },
    { "^increases healing done by [^%d%.]-spells and effects by up to " .. N .. "$", "+%1 Healing" },
    { "^increases damage done to ([%a%- ]+) by magical spells and effects by up to " .. N .. "$", "+%2 Spell Damage against %1", name = true },
    { "^increases damage done by (%a+) spells and effects by up to " .. N .. "$", "+%2 %1 Spell Damage", name = true },
    { "^%+" .. N .. " attack power$", "+%1 Attack Power" },
    { "^%+" .. N .. " ranged attack power$", "+%1 Ranged Attack Power" },
    { "^%+" .. N .. " attack power against ([%a%- ]+)$", "+%1 Attack Power against %2", name = true },
    { "^%+" .. N .. " attack power when fighting ([%a%- ]+)$", "+%1 Attack Power against %2", name = true },
    { "^%+" .. N .. " attack power in cat, bear, and dire bear forms only$", "+%1 Feral Attack Power" },
    { "^restores %+?" .. N .. " mana per " .. N .. " sec$", "+%1 Mana per %2 sec", free = true },
    { "^restores %+?" .. N .. " health per " .. N .. " sec$", "+%1 Health per %2 sec", free = true },
    { "^increases the block value of your shield by %+?" .. N .. "$", "+%1 Block Value", free = true },
    { "^your spells pierce " .. N .. " magical resistances?$", "+%1 Spell Penetration" },
    { "^increases your attack speed and casting speed by " .. P .. "$", "+%1%% Attack and Casting Speed" },
    { "^increases your attack speed by " .. P .. "$", "+%1%% Attack Speed" },
    { "^decreases all threat generated by " .. P .. "$", "-%1%% Threat" },
    { "^increases all threat generated by " .. P .. "$", "+%1%% Threat" },
    { "^increases your effective stealth level by " .. N .. "$", "+%1 Stealth" },
    { "^increases your effective stealth detection level by " .. N .. "$", "+%1 Stealth Detection" },
    { "^increased ([%a%- ]+) %+" .. N .. "$", "+%2 %1", name = true },
  },
}
