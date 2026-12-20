local ADDON, ns = ...
-- Table partagée avec les modules de FORGEVER (dossiers FORGEVER_JcJ, FORGEVER_HV, FORGEVER_Guilde : addons à part,
-- rangés sous FORGEVER dans la liste des addons du jeu et décochables un par un)
FORGEVER_NS = ns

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
  -- Sans poids conseillé : seulement pour tes propres poids (lus sur le client)
  ITEM_MOD_SPELL_PENETRATION_SHORT = "SPEN",
  ITEM_MOD_HEALTH_SHORT = "HP",
  ITEM_MOD_HEALTH_REGEN_SHORT = "HP5",
  ITEM_MOD_HEALTH_REGENERATION_SHORT = "HP5",
  ITEM_MOD_FERAL_ATTACK_POWER_SHORT = "FAP",
}

ns.STAT_ORDER = {
  "STR", "AGI", "STA", "INT", "SPI",
  "AP", "RAP", "SP", "SPDMG", "HEAL",
  "HIT", "CRIT", "HASTE", "EXP",
  "DEF", "DODGE", "PARRY", "BLOCK", "BLOCKVAL",
  "MP5", "ARMOR", "DPS", "FAP",
  "SPARC", "SPFIRE", "SPFROST", "SPHOLY", "SPNAT", "SPSHA",
  "SPEN", "HP", "HP5", "SPEED",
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
  SPEN = "Pénétration des sorts", HP = "Points de vie", HP5 = "Vie / 5 s", SPEED = "Vitesse de l'arme (par seconde)",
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
-- (build de jeu 1.60.1.71346, correctifs de Blizzard jusqu'au 10/12/2026 compris, calcul du 2026-12-10, niveau 60
--  contre cible niv. 63, 120 s, 20 000 combats par build). https://swingtimer.com/wow-forever/stat-weights/
-- Mis à jour par tools/gen_weights.py, qui explique aussi la correction du toucher près du plafond.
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
ns.WEIGHTS_SOURCE = "WoWSims Forever via swingtimer.com — build 1.60.1.71346 (2026-12-10)"

local function melee(t) t.hit = "melee"; t.dps = "melee"; return t end
local function ranged(t) t.hit = "ranged"; t.dps = "ranged"; return t end
local function caster(t) t.hit = "spell"; return t end
local function healer(t) return t end
local function tank(t) t.hit = "melee"; t.dps = "melee"; t.threat = true; return t end

-- Guerrier
P.WARRIOR_ARMS = melee{ weapons = "2h", class = "WARRIOR", name = "Guerrier – Armes",
  w = { AP = 1, STR = 2.24, AGI = 1.841, CRIT = 34.188, HIT = 0, HASTE = 23.439, EXP = 15.7, DPS = 14 } }
P.WARRIOR_FURY = melee{ weapons = "dw", class = "WARRIOR", name = "Guerrier – Fureur (2 armes)",
  w = { AP = 1, STR = 2.24, AGI = 2.003, CRIT = 36.09, HIT = 17.721, HASTE = 20.572, EXP = 23.5, DPS = 14 } }
P.WARRIOR_FURY_2H = melee{ weapons = "2h", class = "WARRIOR", name = "Guerrier – Fureur (deux mains)",
  w = { AP = 1, STR = 2.24, AGI = 1.978, CRIT = 35.976, HIT = 0, HASTE = 18.172, EXP = 22.6, DPS = 14 } }
P.WARRIOR_PROT = tank{ weapons = "shield", class = "WARRIOR", name = "Guerrier – Protection (menace)",
  w = { AP = 1, STR = 2.33, AGI = 1.019, CRIT = 22.757, HIT = 45.499, HASTE = 11.668, STA = 0.217, EXP = 76.3, DPS = 14 } }

-- Paladin
P.PALADIN_HOLY = healer{ class = "PALADIN", name = "Paladin – Sacré",
  w = { HEAL = 1, SP = 1, INT = 3.078, MP5 = 3.069, CRIT = 25.706, SPI = 0.566 } }
P.PALADIN_PROT = tank{ weapons = "shield", class = "PALADIN", name = "Paladin – Protection (menace)",
  w = { AP = 1, STR = 2.236, AGI = 1.439, CRIT = 38.168, HIT = 0, HASTE = 39.949, STA = 0.451, DPS = 14 } }
P.PALADIN_RET = melee{ weapons = "2h", class = "PALADIN", name = "Paladin – Vindicte",
  w = { AP = 1, STR = 2.401, AGI = 1.906, CRIT = 34.804, HIT = 0, HASTE = 13.554, EXP = 54.5, DPS = 14 } }
P.PALADIN_SHOCK = melee{ class = "PALADIN", name = "Paladin – Shockadin (Horion sacré)",
  w = { AP = 1, STR = 2.4, AGI = 1.823, CRIT = 32.757, HIT = 35.76, HASTE = 36.192, EXP = 48.1, DPS = 14 } }

-- Chasseur
P.HUNTER_BM = ranged{ class = "HUNTER", name = "Chasseur – Maîtrise des bêtes",
  w = { RAP = 1, AP = 1, AGI = 3.084, INT = 1.639, CRIT = 39.281, HIT = 0, DPS = 14 } }
P.HUNTER_MM = ranged{ class = "HUNTER", name = "Chasseur – Précision",
  w = { RAP = 1, AP = 1, AGI = 3.076, INT = 3.193, CRIT = 39.076, HIT = 0, DPS = 14 } }
P.HUNTER_SV = ranged{ class = "HUNTER", name = "Chasseur – Survie (distance)",
  w = { RAP = 1, AP = 1, AGI = 3.282, INT = 2.994, CRIT = 33.428, HIT = 0, DPS = 14 } }
P.HUNTER_SV_WEAVE = ranged{ class = "HUNTER", name = "Chasseur – Survie (alternance mêlée / distance)",
  w = { RAP = 1, AP = 1, AGI = 4.765, INT = 2.009, CRIT = 52.957, HIT = 0, EXP = 33.7, DPS = 14 } }
P.HUNTER_SV_MELEE = melee{ class = "HUNTER", name = "Chasseur – Survie (mêlée)",
  w = { AP = 1, STR = 1.08, AGI = 2.708, CRIT = 42.681, HIT = 0, HASTE = 20.1, EXP = 54.1, DPS = 14 } }

-- Voleur
P.ROGUE_ASSA = melee{ class = "ROGUE", name = "Voleur – Assassinat (Mutilation)",
  w = { AP = 1, STR = 1.12, AGI = 2.117, CRIT = 25.853, HIT = 12.817, HASTE = 11.546, EXP = 27.7, DPS = 14 } }
P.ROGUE_COMBAT = melee{ class = "ROGUE", name = "Voleur – Combat (Attaque pernicieuse)",
  w = { AP = 1, STR = 1.08, AGI = 1.982, CRIT = 22.038, HIT = 15.619, HASTE = 13.185, EXP = 25.5, DPS = 14 } }
P.ROGUE_COMBAT_BS = melee{ class = "ROGUE", name = "Voleur – Combat (Attaque sournoise)",
  w = { AP = 1, STR = 1.08, AGI = 1.857, CRIT = 20.637, HIT = 15.504, HASTE = 14.643, EXP = 22.1, DPS = 14 } }
P.ROGUE_COMBAT_VENOM = melee{ class = "ROGUE", name = "Voleur – Combat (Venin)",
  w = { AP = 1, STR = 1.08, AGI = 1.929, CRIT = 20.63, HIT = 14.572, HASTE = 14.077, EXP = 25.5, DPS = 14 } }
P.ROGUE_SUB = melee{ class = "ROGUE", name = "Voleur – Finesse (Hémorragie)",
  w = { AP = 1, STR = 1.081, AGI = 1.992, CRIT = 22.361, HIT = 11.912, HASTE = 11.392, EXP = 24.2, DPS = 14 } }
P.ROGUE_HEMO_SF = melee{ class = "ROGUE", name = "Voleur – Hémorragie / Coup du destin",
  w = { AP = 1, STR = 1.08, AGI = 1.998, CRIT = 21.9, HIT = 12.362, HASTE = 9, EXP = 24.2, DPS = 14 } }

-- Prêtre
P.PRIEST_DISC = healer{ class = "PRIEST", name = "Prêtre – Discipline",
  w = { HEAL = 1, SP = 1, INT = 3.201, MP5 = 3.331, CRIT = 13.824, SPI = 1.212 } }
P.PRIEST_HOLY = healer{ class = "PRIEST", name = "Prêtre – Sacré",
  w = { HEAL = 1, SP = 1, INT = 4.074, MP5 = 7.568, CRIT = 11.635, SPI = 3.225 } }
P.PRIEST_SHADOW = caster{ class = "PRIEST", name = "Prêtre – Ombre",
  w = { SP = 1, SPDMG = 1, SPSHA = 1, INT = 0.274, CRIT = 14.052, HIT = 12.145, SPI = 0.005 } }

-- Chaman
P.SHAMAN_ELE = caster{ class = "SHAMAN", name = "Chaman – Élémentaire",
  w = { SP = 1, SPDMG = 1, SPNAT = 1, INT = 0.193, CRIT = 10.485, HIT = 14.806 } }
P.SHAMAN_ENH = melee{ class = "SHAMAN", name = "Chaman – Amélioration",
  w = { AP = 1, STR = 2.24, AGI = 1.422, CRIT = 25.255, HIT = 50.614, HASTE = 28.251, EXP = 50.2, DPS = 14 } }
P.SHAMAN_RESTO = healer{ class = "SHAMAN", name = "Chaman – Restauration",
  w = { HEAL = 1, SP = 1, INT = 3.726, MP5 = 3.112, CRIT = 17.92, SPI = 1.027 } }

-- Mage
P.MAGE_ARCANE = caster{ class = "MAGE", name = "Mage – Arcanes",
  w = { SP = 1, SPDMG = 1, SPARC = 1, INT = 1.026, CRIT = 10.793, HIT = 16.454, SPI = 0.204 } }
P.MAGE_ARCANE_FIRE = caster{ class = "MAGE", name = "Mage – Arcanes / Feu",
  w = { SP = 1, SPDMG = 1, SPARC = 0.5, SPFIRE = 0.5, INT = 0.823, CRIT = 12.302, HIT = 18.216, SPI = 0.115 } }
P.MAGE_FIRE = caster{ class = "MAGE", name = "Mage – Feu",
  w = { SP = 1, SPDMG = 1, SPFIRE = 1, INT = 0.315, CRIT = 11.832, HIT = 17.978, SPI = 0.041 } }
P.MAGE_FROSTFIRE = caster{ class = "MAGE", name = "Mage – Éclair de givrefeu",
  w = { SP = 1, SPDMG = 1, SPFIRE = 0.5, SPFROST = 0.5, INT = 0.248, CRIT = 13.705, HIT = 17.263 } }
P.MAGE_FROST = caster{ class = "MAGE", name = "Mage – Givre (Incinération)",
  w = { SP = 1, SPDMG = 1, SPFROST = 1, INT = 0.3, CRIT = 9.835, HIT = 17.661, SPI = 0.068 } }
P.MAGE_FROST_AM = caster{ class = "MAGE", name = "Mage – Givre (Méditation des Arcanes)",
  w = { SP = 1, SPDMG = 1, SPFROST = 1, INT = 0.205, CRIT = 9.815, HIT = 16.061, SPI = 0.032 } }

-- Démoniste
P.WARLOCK_AFF = caster{ class = "WARLOCK", name = "Démoniste – Affliction",
  w = { SP = 1, SPDMG = 1, SPSHA = 1, INT = 0.426, CRIT = 10.249, HIT = 6.901, SPI = 0.016 } }
P.WARLOCK_SMRUIN = caster{ class = "WARLOCK", name = "Démoniste – SM / Ruine",
  w = { SP = 1, SPDMG = 1, SPSHA = 1, INT = 0.372, CRIT = 13.12, HIT = 10.739, SPI = 0.118 } }
P.WARLOCK_DEMO = caster{ class = "WARLOCK", name = "Démoniste – Démonologie (Marque de l'ombre)",
  w = { SP = 1, SPDMG = 1, SPSHA = 1, INT = 0.498, CRIT = 12.427, HIT = 13.051, SPI = 0.106 } }
P.WARLOCK_DEMO_FIRE = caster{ class = "WARLOCK", name = "Démoniste – Démonologie (Marque du feu)",
  w = { SP = 1, SPDMG = 1, SPFIRE = 1, INT = 0.452, CRIT = 7.842, HIT = 12.086, SPI = 0.088 } }
P.WARLOCK_DESTRO = caster{ class = "WARLOCK", name = "Démoniste – Destruction",
  w = { SP = 1, SPDMG = 1, SPFIRE = 0.5, SPSHA = 0.5, INT = 0.41, CRIT = 9.953, HIT = 13.379, SPI = 0.16 } }

-- Druide
P.DRUID_BALANCE = caster{ class = "DRUID", name = "Druide – Équilibre",
  w = { SP = 1, SPDMG = 1, SPARC = 0.5, SPNAT = 0.5, INT = 0.216, CRIT = 9.519, HIT = 10.609, SPI = 0.019 } }
P.DRUID_FERAL = melee{ class = "DRUID", name = "Druide – Farouche (chat)",
  w = { AP = 1, FAP = 1, STR = 2.4, AGI = 2.629, CRIT = 27.271, HIT = 20.903, HASTE = 9.616, EXP = 22.5 } }
P.DRUID_BEAR = tank{ class = "DRUID", name = "Druide – Farouche (ours, menace)",
  w = { AP = 1, FAP = 1, STR = 2.16, AGI = 0.857, CRIT = 20.634, HIT = 32.592, HASTE = 7.902, STA = 0.163, EXP = 77.8 } }
P.DRUID_RESTO = healer{ class = "DRUID", name = "Druide – Restauration",
  w = { HEAL = 1, SP = 1, INT = 2.762, MP5 = 1.782, CRIT = 12.934, SPI = 6.095 } }

-- Secours (classe inconnue) : poids neutres, non simulés
P.GENERIC = { name = "Générique (non simulé)",
  w = { STR = 1, AGI = 1, INT = 1, SP = 1, SPDMG = 1, HEAL = 1, AP = 0.5, RAP = 0.5 } }

-- Toucher nul dans la simulation (chasseurs, Vindicte, armes à deux mains…) : son équipement de test était déjà au plafond, la valeur mesurée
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
