local ADDON, ns = ...

-- Clés renvoyées par GetItemStats -> stat interne
ns.STAT_KEYS = {
  ITEM_MOD_STRENGTH_SHORT = "STR",
  ITEM_MOD_AGILITY_SHORT = "AGI",
  ITEM_MOD_STAMINA_SHORT = "STA",
  ITEM_MOD_INTELLECT_SHORT = "INT",
  ITEM_MOD_SPIRIT_SHORT = "SPI",
  ITEM_MOD_ATTACK_POWER_SHORT = "AP",
  ITEM_MOD_MELEE_ATTACK_POWER_SHORT = "AP",
  ITEM_MOD_RANGED_ATTACK_POWER_SHORT = "RAP",
  ITEM_MOD_SPELL_POWER_SHORT = "SP",
  ITEM_MOD_SPELL_DAMAGE_DONE_SHORT = "SPDMG",
  ITEM_MOD_SPELL_HEALING_DONE_SHORT = "HEAL",
  ITEM_MOD_HIT_RATING_SHORT = "HIT",
  ITEM_MOD_HIT_MELEE_RATING_SHORT = "HIT",
  ITEM_MOD_HIT_RANGED_RATING_SHORT = "HIT",
  ITEM_MOD_HIT_SPELL_RATING_SHORT = "HIT",
  ITEM_MOD_CRIT_RATING_SHORT = "CRIT",
  ITEM_MOD_CRIT_MELEE_RATING_SHORT = "CRIT",
  ITEM_MOD_CRIT_RANGED_RATING_SHORT = "CRIT",
  ITEM_MOD_CRIT_SPELL_RATING_SHORT = "CRIT",
  ITEM_MOD_HASTE_RATING_SHORT = "HASTE",
  ITEM_MOD_HASTE_MELEE_RATING_SHORT = "HASTE",
  ITEM_MOD_HASTE_SPELL_RATING_SHORT = "HASTE",
  ITEM_MOD_EXPERTISE_RATING_SHORT = "EXP",
  ITEM_MOD_DEFENSE_SKILL_RATING_SHORT = "DEF",
  ITEM_MOD_DODGE_RATING_SHORT = "DODGE",
  ITEM_MOD_PARRY_RATING_SHORT = "PARRY",
  ITEM_MOD_BLOCK_RATING_SHORT = "BLOCK",
  ITEM_MOD_BLOCK_VALUE_SHORT = "BLOCKVAL",
  ITEM_MOD_POWER_REGEN0_SHORT = "MP5",
  ITEM_MOD_MANA_REGENERATION_SHORT = "MP5",
  RESISTANCE0_NAME = "ARMOR",
  ITEM_MOD_DAMAGE_PER_SECOND_SHORT = "DPS",
}

ns.STAT_ORDER = {
  "STR", "AGI", "STA", "INT", "SPI",
  "AP", "RAP", "SP", "SPDMG", "HEAL",
  "HIT", "CRIT", "HASTE", "EXP",
  "DEF", "DODGE", "PARRY", "BLOCK", "BLOCKVAL",
  "MP5", "ARMOR", "DPS",
}

ns.STAT_LABELS = {
  STR = "Force", AGI = "Agilité", STA = "Endurance", INT = "Intelligence", SPI = "Esprit",
  AP = "Puissance d'attaque", RAP = "PA à distance", SP = "Puissance des sorts",
  SPDMG = "Dégâts des sorts", HEAL = "Soins",
  HIT = "Toucher (par 1 %)", CRIT = "Critique (par 1 %)", HASTE = "Hâte (par 1 %)", EXP = "Expertise (par 1 %)",
  DEF = "Défense", DODGE = "Esquive", PARRY = "Parade", BLOCK = "Blocage", BLOCKVAL = "Valeur de blocage",
  MP5 = "Mana / 5 s", ARMOR = "Armure", DPS = "DPS de l'arme",
}

-- Ces stats sont pondérées « par 1 % » puis converties en points de score.
ns.PERCENT_STATS = { HIT = true, CRIT = true, HASTE = true, EXP = true }

-- Conversion de secours (score -> %) si le client ne la donne pas.
-- HIT 10 et CRIT 14 = valeurs au niveau 60 relevées par la communauté ; HASTE et EXP sont des estimations.
ns.RATING_FALLBACK = { HIT = 10, CRIT = 14, HASTE = 10, EXP = 10 }

-- Plafonds de toucher par défaut (contre un boss de raid), modifiables avec /wfo cap
ns.DEFAULT_CAPS = { melee = 8, ranged = 8, spell = 17 }

-- Poids de départ : estimations relatives à la stat principale (= 1).
-- Ajustables en jeu (/wfo poids) ou importables (/wfo import).
local P = {}
ns.PROFILES = P

local function melee(t) t.hit = "melee"; t.dps = "melee"; return t end
local function ranged(t) t.hit = "ranged"; t.dps = "ranged"; return t end
local function caster(t) t.hit = "spell"; return t end
local function healer(t) return t end
local function tank(t) t.hit = "melee"; t.dps = "melee"; return t end

-- Guerrier
P.WARRIOR_ARMS = melee{ class = "WARRIOR", name = "Guerrier – Armes",
  w = { STR = 1, AGI = 0.55, AP = 0.5, CRIT = 13, HIT = 15, HASTE = 9, EXP = 11, STA = 0.05, ARMOR = 0.002, DPS = 4 } }
P.WARRIOR_FURY = melee{ class = "WARRIOR", name = "Guerrier – Fureur",
  w = { STR = 1, AGI = 0.55, AP = 0.5, CRIT = 14, HIT = 17, HASTE = 11, EXP = 11, STA = 0.05, DPS = 3.5 } }
P.WARRIOR_PROT = tank{ class = "WARRIOR", name = "Guerrier – Protection",
  w = { STA = 1, ARMOR = 0.06, DEF = 1.3, DODGE = 1.1, PARRY = 1.0, BLOCK = 0.7, BLOCKVAL = 0.4,
        AGI = 0.6, STR = 0.45, AP = 0.1, HIT = 6, EXP = 6, CRIT = 2, DPS = 0.8 } }

-- Paladin
P.PALADIN_HOLY = healer{ class = "PALADIN", name = "Paladin – Sacré",
  w = { HEAL = 1, SP = 1, INT = 0.75, SPI = 0.1, MP5 = 1.6, CRIT = 9, HASTE = 7, STA = 0.05 } }
P.PALADIN_PROT = tank{ class = "PALADIN", name = "Paladin – Protection",
  w = { STA = 1, ARMOR = 0.06, DEF = 1.3, DODGE = 1.1, PARRY = 1.0, BLOCK = 0.7, BLOCKVAL = 0.5,
        AGI = 0.5, STR = 0.4, SP = 0.35, SPDMG = 0.35, INT = 0.15, HIT = 7, EXP = 6, DPS = 0.6 } }
P.PALADIN_RET = melee{ class = "PALADIN", name = "Paladin – Vindicte",
  w = { STR = 1, AGI = 0.6, AP = 0.5, CRIT = 12, HIT = 14, HASTE = 10, EXP = 10,
        SP = 0.3, SPDMG = 0.3, INT = 0.15, MP5 = 0.3, STA = 0.05, DPS = 3.5 } }

-- Chasseur
P.HUNTER_BM = ranged{ class = "HUNTER", name = "Chasseur – Maîtrise des bêtes",
  w = { AGI = 1, RAP = 0.45, AP = 0.05, INT = 0.12, CRIT = 11, HIT = 14, HASTE = 9, MP5 = 0.3, STA = 0.05, DPS = 2.8 } }
P.HUNTER_MM = ranged{ class = "HUNTER", name = "Chasseur – Précision",
  w = { AGI = 1, RAP = 0.45, INT = 0.12, CRIT = 12, HIT = 15, HASTE = 9, MP5 = 0.3, STA = 0.05, DPS = 3 } }
P.HUNTER_SV = ranged{ class = "HUNTER", name = "Chasseur – Survie",
  w = { AGI = 1, RAP = 0.4, AP = 0.15, STR = 0.1, INT = 0.12, CRIT = 12, HIT = 14, HASTE = 8, EXP = 4, STA = 0.05, DPS = 2.6 } }

-- Voleur
P.ROGUE_ASSA = melee{ class = "ROGUE", name = "Voleur – Assassinat",
  w = { AGI = 1, STR = 0.5, AP = 0.5, CRIT = 11, HIT = 15, HASTE = 9, EXP = 10, STA = 0.05, DPS = 3.2 } }
P.ROGUE_COMBAT = melee{ class = "ROGUE", name = "Voleur – Combat",
  w = { AGI = 1, STR = 0.5, AP = 0.5, CRIT = 11, HIT = 16, HASTE = 10, EXP = 11, STA = 0.05, DPS = 3.4 } }
P.ROGUE_SUB = melee{ class = "ROGUE", name = "Voleur – Finesse",
  w = { AGI = 1, STR = 0.5, AP = 0.5, CRIT = 12, HIT = 14, HASTE = 8, EXP = 9, STA = 0.05, DPS = 3.2 } }

-- Prêtre
P.PRIEST_DISC = healer{ class = "PRIEST", name = "Prêtre – Discipline",
  w = { HEAL = 1, SP = 1, INT = 0.6, SPI = 0.45, MP5 = 1.4, CRIT = 7, HASTE = 8, STA = 0.05 } }
P.PRIEST_HOLY = healer{ class = "PRIEST", name = "Prêtre – Sacré",
  w = { HEAL = 1, SP = 1, INT = 0.55, SPI = 0.55, MP5 = 1.4, CRIT = 7, HASTE = 8, STA = 0.05 } }
P.PRIEST_SHADOW = caster{ class = "PRIEST", name = "Prêtre – Ombre",
  w = { SP = 1, SPDMG = 1, INT = 0.3, SPI = 0.25, CRIT = 6, HIT = 13, HASTE = 11, MP5 = 0.4, STA = 0.05 } }

-- Chaman
P.SHAMAN_ELE = caster{ class = "SHAMAN", name = "Chaman – Élémentaire",
  w = { SP = 1, SPDMG = 1, INT = 0.35, SPI = 0.05, CRIT = 11, HIT = 13, HASTE = 10, MP5 = 0.6, STA = 0.05 } }
P.SHAMAN_ENH = melee{ class = "SHAMAN", name = "Chaman – Amélioration",
  w = { STR = 1, AGI = 0.8, AP = 0.5, CRIT = 12, HIT = 15, HASTE = 10, EXP = 10,
        INT = 0.2, SP = 0.15, SPDMG = 0.15, MP5 = 0.3, STA = 0.05, DPS = 3.5 } }
P.SHAMAN_RESTO = healer{ class = "SHAMAN", name = "Chaman – Restauration",
  w = { HEAL = 1, SP = 1, INT = 0.55, SPI = 0.1, MP5 = 1.7, CRIT = 8, HASTE = 8, STA = 0.05 } }

-- Mage
P.MAGE_ARCANE = caster{ class = "MAGE", name = "Mage – Arcanes",
  w = { SP = 1, SPDMG = 1, INT = 0.45, SPI = 0.15, CRIT = 9, HIT = 13, HASTE = 11, MP5 = 0.5, STA = 0.05 } }
P.MAGE_FIRE = caster{ class = "MAGE", name = "Mage – Feu",
  w = { SP = 1, SPDMG = 1, INT = 0.3, SPI = 0.05, CRIT = 12, HIT = 13, HASTE = 10, MP5 = 0.3, STA = 0.05 } }
P.MAGE_FROST = caster{ class = "MAGE", name = "Mage – Givre",
  w = { SP = 1, SPDMG = 1, INT = 0.3, SPI = 0.05, CRIT = 10, HIT = 13, HASTE = 10, MP5 = 0.3, STA = 0.05 } }

-- Démoniste
P.WARLOCK_AFF = caster{ class = "WARLOCK", name = "Démoniste – Affliction",
  w = { SP = 1, SPDMG = 1, INT = 0.25, SPI = 0.2, CRIT = 5, HIT = 13, HASTE = 11, MP5 = 0.2, STA = 0.1 } }
P.WARLOCK_DEMO = caster{ class = "WARLOCK", name = "Démoniste – Démonologie",
  w = { SP = 1, SPDMG = 1, INT = 0.25, SPI = 0.1, CRIT = 8, HIT = 13, HASTE = 10, STA = 0.15 } }
P.WARLOCK_DESTRO = caster{ class = "WARLOCK", name = "Démoniste – Destruction",
  w = { SP = 1, SPDMG = 1, INT = 0.25, SPI = 0.05, CRIT = 8, HIT = 13, HASTE = 10, STA = 0.1 } }

-- Druide
P.DRUID_BALANCE = caster{ class = "DRUID", name = "Druide – Équilibre",
  w = { SP = 1, SPDMG = 1, INT = 0.35, SPI = 0.15, CRIT = 10, HIT = 13, HASTE = 10, MP5 = 0.5, STA = 0.05 } }
P.DRUID_FERAL = melee{ class = "DRUID", name = "Druide – Farouche (chat)",
  w = { AGI = 1, STR = 1.1, AP = 0.5, CRIT = 10, HIT = 13, HASTE = 5, EXP = 9, STA = 0.05, DPS = 0.2 } }
P.DRUID_BEAR = tank{ class = "DRUID", name = "Druide – Farouche (ours, tank)",
  w = { STA = 1, AGI = 1, ARMOR = 0.1, DEF = 1.1, DODGE = 1.1, STR = 0.4, AP = 0.15, HIT = 5, EXP = 5, CRIT = 2 } }
P.DRUID_RESTO = healer{ class = "DRUID", name = "Druide – Restauration",
  w = { HEAL = 1, SP = 1, INT = 0.5, SPI = 0.55, MP5 = 1.4, CRIT = 6, HASTE = 8, STA = 0.05 } }

-- Secours
P.GENERIC = { name = "Générique",
  w = { STR = 1, AGI = 1, INT = 1, STA = 0.5, SPI = 0.3, AP = 0.5, RAP = 0.4, SP = 1, SPDMG = 1, HEAL = 0.8,
        HIT = 8, CRIT = 8, HASTE = 6, EXP = 5, DEF = 0.5, MP5 = 0.5, DPS = 2 } }

ns.PROFILE_ORDER = {
  "WARRIOR_ARMS", "WARRIOR_FURY", "WARRIOR_PROT",
  "PALADIN_HOLY", "PALADIN_PROT", "PALADIN_RET",
  "HUNTER_BM", "HUNTER_MM", "HUNTER_SV",
  "ROGUE_ASSA", "ROGUE_COMBAT", "ROGUE_SUB",
  "PRIEST_DISC", "PRIEST_HOLY", "PRIEST_SHADOW",
  "SHAMAN_ELE", "SHAMAN_ENH", "SHAMAN_RESTO",
  "MAGE_ARCANE", "MAGE_FIRE", "MAGE_FROST",
  "WARLOCK_AFF", "WARLOCK_DEMO", "WARLOCK_DESTRO",
  "DRUID_BALANCE", "DRUID_FERAL", "DRUID_BEAR", "DRUID_RESTO",
  "GENERIC",
}

-- tabs = ordre des arbres de talents, specs = ordre GetSpecialization (client moderne)
ns.CLASSES = {
  WARRIOR = { tabs = { "WARRIOR_ARMS", "WARRIOR_FURY", "WARRIOR_PROT" }, default = "WARRIOR_FURY" },
  PALADIN = { tabs = { "PALADIN_HOLY", "PALADIN_PROT", "PALADIN_RET" }, default = "PALADIN_RET" },
  HUNTER  = { tabs = { "HUNTER_BM", "HUNTER_MM", "HUNTER_SV" }, default = "HUNTER_MM" },
  ROGUE   = { tabs = { "ROGUE_ASSA", "ROGUE_COMBAT", "ROGUE_SUB" }, default = "ROGUE_COMBAT" },
  PRIEST  = { tabs = { "PRIEST_DISC", "PRIEST_HOLY", "PRIEST_SHADOW" }, default = "PRIEST_HOLY" },
  SHAMAN  = { tabs = { "SHAMAN_ELE", "SHAMAN_ENH", "SHAMAN_RESTO" }, default = "SHAMAN_ENH" },
  MAGE    = { tabs = { "MAGE_ARCANE", "MAGE_FIRE", "MAGE_FROST" }, default = "MAGE_FROST" },
  WARLOCK = { tabs = { "WARLOCK_AFF", "WARLOCK_DEMO", "WARLOCK_DESTRO" }, default = "WARLOCK_AFF" },
  DRUID   = { tabs = { "DRUID_BALANCE", "DRUID_FERAL", "DRUID_RESTO" },
              specs = { "DRUID_BALANCE", "DRUID_FERAL", "DRUID_BEAR", "DRUID_RESTO" }, default = "DRUID_FERAL" },
}
for _, info in pairs(ns.CLASSES) do
  info.specs = info.specs or info.tabs
end

-- Emplacements
ns.SLOT_NAMES = {
  [1] = "Tête", [2] = "Cou", [3] = "Épaules", [5] = "Torse", [6] = "Taille", [7] = "Jambes",
  [8] = "Pieds", [9] = "Poignets", [10] = "Mains", [11] = "Doigt 1", [12] = "Doigt 2",
  [13] = "Bijou 1", [14] = "Bijou 2", [15] = "Dos", [16] = "Main droite", [17] = "Main gauche",
  [18] = "Distance / relique",
}

ns.LOC_SLOTS = {
  INVTYPE_HEAD = { 1 }, INVTYPE_NECK = { 2 }, INVTYPE_SHOULDER = { 3 },
  INVTYPE_CHEST = { 5 }, INVTYPE_ROBE = { 5 }, INVTYPE_WAIST = { 6 }, INVTYPE_LEGS = { 7 },
  INVTYPE_FEET = { 8 }, INVTYPE_WRIST = { 9 }, INVTYPE_HAND = { 10 },
  INVTYPE_FINGER = { 11, 12 }, INVTYPE_TRINKET = { 13, 14 }, INVTYPE_CLOAK = { 15 },
  INVTYPE_RANGED = { 18 }, INVTYPE_RANGEDRIGHT = { 18 }, INVTYPE_THROWN = { 18 }, INVTYPE_RELIC = { 18 },
}

ns.MH_LOCS = { INVTYPE_WEAPON = true, INVTYPE_WEAPONMAINHAND = true }
ns.OH_LOCS = { INVTYPE_WEAPONOFFHAND = true, INVTYPE_SHIELD = true, INVTYPE_HOLDABLE = true }
ns.TWOH_LOCS = { INVTYPE_2HWEAPON = true }
ns.RANGED_LOCS = { INVTYPE_RANGED = true, INVTYPE_RANGEDRIGHT = true, INVTYPE_THROWN = true }
