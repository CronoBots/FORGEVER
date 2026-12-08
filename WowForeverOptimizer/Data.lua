local ADDON, ns = ...
-- Espace partagé avec les modules « Mon personnage » et « Guilde » (dossiers à part, chargés après celui-ci)
WFO_NS = ns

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
  ITEM_MOD_EXTRA_ARMOR_SHORT = "ARMOR",
  ITEM_MOD_FERAL_ATTACK_POWER_SHORT = "FAP",
}

ns.STAT_ORDER = {
  "STR", "AGI", "STA", "INT", "SPI",
  "AP", "RAP", "SP", "SPDMG", "HEAL",
  "HIT", "CRIT", "HASTE", "EXP",
  "DEF", "DODGE", "PARRY", "BLOCK", "BLOCKVAL",
  "MP5", "ARMOR", "DPS", "FAP",
  "SPARC", "SPFIRE", "SPFROST", "SPHOLY", "SPNAT", "SPSHA",
}

ns.STAT_LABELS = {
  STR = "Force", AGI = "Agilité", STA = "Endurance", INT = "Intelligence", SPI = "Esprit",
  AP = "Puissance d'attaque", RAP = "PA à distance", SP = "Puissance des sorts",
  SPDMG = "Dégâts des sorts", HEAL = "Soins",
  HIT = "Toucher (par 1 %)", CRIT = "Critique (par 1 %)", HASTE = "Hâte (par 1 %)", EXP = "Expertise (par 1 %)",
  DEF = "Défense", DODGE = "Esquive", PARRY = "Parade", BLOCK = "Blocage", BLOCKVAL = "Valeur de blocage",
  MP5 = "Mana / 5 s", ARMOR = "Armure", DPS = "DPS de l'arme", FAP = "PA en forme farouche",
  SPARC = "Dégâts des sorts d'arcanes", SPFIRE = "Dégâts des sorts de feu", SPFROST = "Dégâts des sorts de givre",
  SPHOLY = "Dégâts des sorts du sacré", SPNAT = "Dégâts des sorts de nature", SPSHA = "Dégâts des sorts d'ombre",
}

-- Ces stats sont pondérées « par 1 % » puis converties en points de score.
ns.PERCENT_STATS = { HIT = true, CRIT = true, HASTE = true, EXP = true }

-- Conversions officielles (table gtCombatRatings des fichiers du jeu Forever, identique du niveau 1 à 60) :
-- 1 % = toucher 10, critique 14, hâte 10, expertise 10. Utilisées si le client ne fournit pas sa propre conversion.
ns.RATING_FALLBACK = { HIT = 10, CRIT = 14, HASTE = 10, EXP = 10 }

-- Plafonds de toucher contre un boss de raid, lus sur la feuille de personnage du client Forever
-- (Blizzard ne publie pas de chiffre). Modifiables avec /wfo cap
ns.DEFAULT_CAPS = { melee = 8, ranged = 8, spell = 17 }

-- Poids des stats : simulations WoWSims Forever publiées par swingtimer.com
-- (build de jeu 1.60.1.71139, calcul du 2026-12-03, niveau 60 contre cible niv. 63,
--  120 s, 20 000 combats par build). https://swingtimer.com/wow-forever/stat-weights/
--
-- Unités : stat de référence = 1 (PA en mêlée, PA à distance pour les chasseurs,
-- puissance des sorts pour les lanceurs de sorts, soins pour les soigneurs).
-- Toucher / critique / hâte = valeur de 1 %. Les autres stats = valeur d'un point.
-- Valeurs négatives ou nulles de la simulation (bruit statistique) ramenées à 0.
--
-- Hors simulation (règles du jeu, pas des estimations) :
--   * AP = 1 pour les chasseurs : la puissance d'attaque s'applique aussi à distance.
--   * SP (puissance des sorts « dégâts et soins ») = 1 pour les soigneurs.
--   * DPS d'arme = 14 : 14 points de PA ajoutent 1 DPS à l'arme.
--     Mis à 0 pour les druides farouches (les formes ignorent l'arme) et les lanceurs de sorts.
--   * Bonus de dégâts d'une école (SPARC, SPFIRE, SPFROST, SPHOLY, SPNAT, SPSHA) : valent la puissance des sorts
--     pour les spés qui lancent surtout des sorts de cette école (moitié chacune pour les spés à deux écoles).

-- Expertise (EXP, « réduit le risque d'être esquivé ou paré », valeur d'1 %) : swingtimer.com ne la publie pas ; elle
-- vient des préréglages de poids de WoWSims Forever (ui/specs/*/presets.ts et druid/feral_ep.ts, licence MIT,
-- commit ee21e3521a du 2026-12-08) : poids d'un point d'expertise ÷ poids d'un point de PA (PA à distance pour la
-- Survie en alternance) × 10 points par 1 %. Même échelle que les poids ci-dessus (la Force y vaut aussi ≈ 2,2 PA).
-- Voleurs : préréglage de chaque build (Venin → Attaque pernicieuse, Hémorragie / Coup du destin → Finesse).
-- Tanks (guerrier « Balanced », ours) : préréglages qui mêlent la menace et les dégâts subis.
-- Paladin Protection : aucun préréglage, expertise non comptée.
-- Pas de plafond appliqué (6,5 % chez WoWSims) : l'équipement en donne au plus 2 % par pièce.
local P = {}
ns.PROFILES = P
ns.WEIGHTS_SOURCE = "WoWSims Forever via swingtimer.com — build 1.60.1.71139 (2026-12-03)"

local function melee(t) t.hit = "melee"; t.dps = "melee"; return t end
local function ranged(t) t.hit = "ranged"; t.dps = "ranged"; return t end
local function caster(t) t.hit = "spell"; return t end
local function healer(t) return t end
local function tank(t) t.hit = "melee"; t.dps = "melee"; t.threat = true; return t end

-- Guerrier
P.WARRIOR_ARMS = melee{ weapons = "2h", class = "WARRIOR", name = "Guerrier – Armes",
  w = { AP = 1, STR = 2.16, AGI = 1.917, CRIT = 35.225, HIT = 12.362, EXP = 15.7, DPS = 14 } }
P.WARRIOR_FURY = melee{ weapons = "dw", class = "WARRIOR", name = "Guerrier – Fureur (2 armes)",
  w = { AP = 1, STR = 2.16, AGI = 2.059, CRIT = 38.116, HIT = 21.463, HASTE = 20.103, EXP = 23.5, DPS = 14 } }
P.WARRIOR_FURY_2H = melee{ weapons = "2h", class = "WARRIOR", name = "Guerrier – Fureur (deux mains)",
  w = { AP = 1, STR = 2.24, AGI = 2.084, CRIT = 37.982, HIT = 13.546, HASTE = 19.362, EXP = 22.6, DPS = 14 } }
P.WARRIOR_PROT = tank{ weapons = "shield", class = "WARRIOR", name = "Guerrier – Protection (menace)",
  w = { AP = 1, STR = 2.206, AGI = 0.836, CRIT = 23.668, HIT = 45.511, HASTE = 12.209, STA = 0.2, EXP = 76.3, DPS = 14 } }

-- Paladin
P.PALADIN_HOLY = healer{ class = "PALADIN", name = "Paladin – Sacré",
  w = { HEAL = 1, SP = 1, INT = 2.682, MP5 = 2.704, CRIT = 23.538, SPI = 0.501 } }
P.PALADIN_PROT = tank{ weapons = "shield", class = "PALADIN", name = "Paladin – Protection (menace)",
  w = { AP = 1, STR = 2.399, AGI = 1.692, CRIT = 46.106, HIT = 72.889, HASTE = 26.11, DPS = 14 } }
P.PALADIN_RET = melee{ weapons = "2h", class = "PALADIN", name = "Paladin – Vindicte",
  w = { AP = 1, STR = 2.4, AGI = 1.777, CRIT = 32.355, HIT = 0, HASTE = 35.206, EXP = 54.5, DPS = 14 } }
P.PALADIN_SHOCK = melee{ class = "PALADIN", name = "Paladin – Shockadin (Horion sacré)",
  w = { AP = 1, STR = 2.46, AGI = 1.802, CRIT = 32.47, HIT = 46.303, HASTE = 45.531, EXP = 48.1, DPS = 14 } }

-- Chasseur
P.HUNTER_BM = ranged{ class = "HUNTER", name = "Chasseur – Maîtrise des bêtes",
  w = { RAP = 1, AP = 1, AGI = 2.948, CRIT = 38.619, HIT = 0, INT = 2.138, DPS = 14 } }
P.HUNTER_MM = ranged{ class = "HUNTER", name = "Chasseur – Précision",
  w = { RAP = 1, AP = 1, AGI = 2.896, CRIT = 35.426, HIT = 0, INT = 4.478, DPS = 14 } }
P.HUNTER_SV = ranged{ class = "HUNTER", name = "Chasseur – Survie (distance)",
  w = { RAP = 1, AP = 1, AGI = 3.296, CRIT = 34.288, HIT = 0, INT = 3.585, DPS = 14 } }
P.HUNTER_SV_WEAVE = ranged{ class = "HUNTER", name = "Chasseur – Survie (alternance mêlée / distance)",
  w = { RAP = 1, AP = 1, AGI = 4.972, CRIT = 54.706, HIT = 0, INT = 2.131, EXP = 33.7, DPS = 14 } }
P.HUNTER_SV_MELEE = melee{ class = "HUNTER", name = "Chasseur – Survie (mêlée)",
  w = { AP = 1, STR = 1.12, AGI = 2.78, CRIT = 41.907, HIT = 0, HASTE = 15.093, EXP = 54.1, DPS = 14 } }

-- Voleur
P.ROGUE_ASSA = melee{ class = "ROGUE", name = "Voleur – Assassinat (Mutilation)",
  w = { AP = 1, STR = 1.12, AGI = 2.076, CRIT = 20.682, HIT = 18.679, HASTE = 11.994, EXP = 27.7, DPS = 14 } }
P.ROGUE_COMBAT = melee{ class = "ROGUE", name = "Voleur – Combat (Attaque pernicieuse)",
  w = { AP = 1, STR = 1.12, AGI = 1.43, CRIT = 9.359, HIT = 25.087, HASTE = 14.413, EXP = 25.5, DPS = 14 } }
P.ROGUE_COMBAT_BS = melee{ class = "ROGUE", name = "Voleur – Combat (Attaque sournoise)",
  w = { AP = 1, STR = 1.12, AGI = 1.472, CRIT = 10.471, HIT = 14.602, HASTE = 13.78, EXP = 22.1, DPS = 14 } }
P.ROGUE_COMBAT_VENOM = melee{ class = "ROGUE", name = "Voleur – Combat (Venin)",
  w = { AP = 1, STR = 1.12, AGI = 1.79, CRIT = 18.669, HIT = 16.26, HASTE = 14.295, EXP = 25.5, DPS = 14 } }
P.ROGUE_SUB = melee{ class = "ROGUE", name = "Voleur – Finesse (Hémorragie)",
  w = { AP = 1, STR = 1.121, AGI = 1.888, CRIT = 16.549, HIT = 14.985, HASTE = 16.017, EXP = 24.2, DPS = 14 } }
P.ROGUE_HEMO_SF = melee{ class = "ROGUE", name = "Voleur – Hémorragie / Coup du destin",
  w = { AP = 1, STR = 1.12, AGI = 1.538, CRIT = 12.856, HIT = 33.15, HASTE = 12.088, EXP = 24.2, DPS = 14 } }

-- Prêtre
P.PRIEST_DISC = healer{ class = "PRIEST", name = "Prêtre – Discipline",
  w = { HEAL = 1, SP = 1, INT = 2.312, MP5 = 1.494, CRIT = 13.843, SPI = 0.495 } }
P.PRIEST_HOLY = healer{ class = "PRIEST", name = "Prêtre – Sacré",
  w = { HEAL = 1, SP = 1, INT = 4.097, MP5 = 3.5, CRIT = 11.57, SPI = 1.59 } }
P.PRIEST_SHADOW = caster{ class = "PRIEST", name = "Prêtre – Ombre",
  w = { SP = 1, SPDMG = 1, SPSHA = 1, INT = 0.261, CRIT = 13.968, HIT = 12.536 } }

-- Chaman
P.SHAMAN_ELE = caster{ class = "SHAMAN", name = "Chaman – Élémentaire",
  w = { SP = 1, SPDMG = 1, SPNAT = 1, INT = 0.257, CRIT = 10.272, HIT = 13.778 } }
P.SHAMAN_ENH = melee{ class = "SHAMAN", name = "Chaman – Amélioration",
  w = { AP = 1, STR = 2.16, AGI = 1.408, CRIT = 24.704, HIT = 11.459, HASTE = 26.766, EXP = 50.2, DPS = 14 } }
P.SHAMAN_RESTO = healer{ class = "SHAMAN", name = "Chaman – Restauration",
  w = { HEAL = 1, SP = 1, INT = 3.675, MP5 = 3.307, CRIT = 18.135, SPI = 1.05 } }

-- Mage
P.MAGE_ARCANE = caster{ class = "MAGE", name = "Mage – Arcanes",
  w = { SP = 1, SPDMG = 1, SPARC = 1, INT = 1.04, CRIT = 10.963, HIT = 16.342, SPI = 0.206 } }
P.MAGE_ARCANE_FIRE = caster{ class = "MAGE", name = "Mage – Arcanes / Feu",
  w = { SP = 1, SPDMG = 1, SPARC = 0.5, SPFIRE = 0.5, INT = 0.828, CRIT = 12.425, HIT = 18.122, SPI = 0.107 } }
P.MAGE_FIRE = caster{ class = "MAGE", name = "Mage – Feu",
  w = { SP = 1, SPDMG = 1, SPFIRE = 1, INT = 0.305, CRIT = 11.778, HIT = 17.297 } }
P.MAGE_FROSTFIRE = caster{ class = "MAGE", name = "Mage – Éclair de givrefeu",
  w = { SP = 1, SPDMG = 1, SPFIRE = 0.5, SPFROST = 0.5, INT = 0.265, CRIT = 13.601, HIT = 16.984, SPI = 0.031 } }
P.MAGE_FROST = caster{ class = "MAGE", name = "Mage – Givre (Incinération)",
  w = { SP = 1, SPDMG = 1, SPFROST = 1, INT = 0.246, CRIT = 9.743, HIT = 15.872, SPI = 0.033 } }
P.MAGE_FROST_AM = caster{ class = "MAGE", name = "Mage – Givre (Méditation des Arcanes)",
  w = { SP = 1, SPDMG = 1, SPFROST = 1, INT = 0.195, CRIT = 9.66, HIT = 16.28, SPI = 0.013 } }

-- Démoniste
P.WARLOCK_AFF = caster{ class = "WARLOCK", name = "Démoniste – Affliction",
  w = { SP = 1, SPDMG = 1, SPSHA = 1, INT = 0.383, CRIT = 10.087, HIT = 6.203, SPI = 0.009 } }
P.WARLOCK_SMRUIN = caster{ class = "WARLOCK", name = "Démoniste – SM / Ruine",
  w = { SP = 1, SPDMG = 1, SPSHA = 1, INT = 0.453, CRIT = 13.094, HIT = 11.168, SPI = 0.119 } }
P.WARLOCK_DEMO = caster{ class = "WARLOCK", name = "Démoniste – Démonologie (Marque de l'ombre)",
  w = { SP = 1, SPDMG = 1, SPSHA = 1, INT = 0.525, CRIT = 12.016, HIT = 13.421, SPI = 0.129 } }
P.WARLOCK_DEMO_FIRE = caster{ class = "WARLOCK", name = "Démoniste – Démonologie (Marque du feu)",
  w = { SP = 1, SPDMG = 1, SPFIRE = 1, INT = 0.503, CRIT = 7.743, HIT = 12.498, SPI = 0.082 } }
P.WARLOCK_DESTRO = caster{ class = "WARLOCK", name = "Démoniste – Destruction",
  w = { SP = 1, SPDMG = 1, SPSHA = 0.5, SPFIRE = 0.5, INT = 0.374, CRIT = 10.066, HIT = 13.028, SPI = 0.135 } }

-- Druide
P.DRUID_BALANCE = caster{ class = "DRUID", name = "Druide – Équilibre",
  w = { SP = 1, SPDMG = 1, SPNAT = 0.5, SPARC = 0.5, INT = 0.185, CRIT = 9.213, HIT = 10.327 } }
P.DRUID_FERAL = melee{ class = "DRUID", name = "Druide – Farouche (chat)",
  w = { AP = 1, FAP = 1, STR = 2.4, AGI = 2.599, CRIT = 27.36, HIT = 22.023, HASTE = 6.004, EXP = 22.5 } }
P.DRUID_BEAR = tank{ class = "DRUID", name = "Druide – Farouche (ours, menace)",
  w = { AP = 1, FAP = 1, STR = 2.16, AGI = 0.904, CRIT = 20.851, HIT = 32.331, HASTE = 10.552, EXP = 77.8 } }
P.DRUID_RESTO = healer{ class = "DRUID", name = "Druide – Restauration",
  w = { HEAL = 1, SP = 1, INT = 2.287, MP5 = 1.087, CRIT = 12.787, SPI = 2.943 } }

-- Secours (classe inconnue) : poids neutres, non simulés
P.GENERIC = { name = "Générique (non simulé)",
  w = { STR = 1, AGI = 1, INT = 1, SP = 1, SPDMG = 1, HEAL = 1, AP = 0.5, RAP = 0.5 } }

-- Toucher nul dans la simulation (chasseurs, Vindicte) : son équipement de test était déjà au plafond, la valeur mesurée
-- ne dit rien de la valeur du toucher sous le plafond. Estimation hors simulation : 1 % de toucher vaut au moins 1 % de
-- critique (un coup raté ne fait aucun dégât, un critique ajoute un coup). Le plafond reste appliqué (toucher en trop = 0).
for _, prof in pairs(P) do
  if prof.hit and prof.w and (prof.w.HIT or 0) <= 0 and (prof.w.CRIT or 0) > 0 then prof.w.HIT = prof.w.CRIT; prof.hitEstimated = true end
end

ns.PROFILE_ORDER = {
  "WARRIOR_ARMS", "WARRIOR_FURY", "WARRIOR_FURY_2H", "WARRIOR_PROT",
  "PALADIN_HOLY", "PALADIN_PROT", "PALADIN_RET", "PALADIN_SHOCK",
  "HUNTER_BM", "HUNTER_MM", "HUNTER_SV", "HUNTER_SV_WEAVE", "HUNTER_SV_MELEE",
  "ROGUE_ASSA", "ROGUE_COMBAT", "ROGUE_COMBAT_BS", "ROGUE_COMBAT_VENOM", "ROGUE_SUB", "ROGUE_HEMO_SF",
  "PRIEST_DISC", "PRIEST_HOLY", "PRIEST_SHADOW",
  "SHAMAN_ELE", "SHAMAN_ENH", "SHAMAN_RESTO",
  "MAGE_ARCANE", "MAGE_ARCANE_FIRE", "MAGE_FIRE", "MAGE_FROSTFIRE", "MAGE_FROST", "MAGE_FROST_AM",
  "WARLOCK_AFF", "WARLOCK_SMRUIN", "WARLOCK_DEMO", "WARLOCK_DEMO_FIRE", "WARLOCK_DESTRO",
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
-- Style d'armes d'une spé (champ « weapons » du profil) : « 2h » arme à deux mains, « dw » deux armes, « shield » arme + bouclier.
-- Les coefficients de WoWSims sont simulés avec ce style : comparer deux armes à une arme à deux mains avec les mêmes
-- coefficients avantagerait à tort les deux armes (deux fois plus de statistiques). Sans style : la meilleure combinaison.
ns.WEAPON_STYLE_FR = { ["2h"] = "arme à deux mains", dw = "deux armes à une main", shield = "arme à une main et bouclier" }
ns.RANGED_LOCS = { INVTYPE_RANGED = true, INVTYPE_RANGEDRIGHT = true, INVTYPE_THROWN = true }
-- Emplacements qu'une classe peut équiper sans en tirer profit : une arme de jet ne sert pas aux tirs du chasseur
-- (Tir automatique et techniques de chasseur : arc, fusil ou arbalète)
ns.CLASS_EXCLUDED_LOCS = { HUNTER = { INVTYPE_THROWN = true } }
function ns.IsExcludedLoc(equipLoc)
  if not equipLoc then return false end
  local _, class = UnitClass("player")
  local ex = class and ns.CLASS_EXCLUDED_LOCS[class]
  return ex and ex[equipLoc] or false
end
