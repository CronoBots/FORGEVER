local ADDON, ns = ...
-- Table partagée avec les modules de FORGEVER (dossiers FORGEVER_JcJ, FORGEVER_HV, FORGEVER_Guilde : addons à part,
-- rangés sous FORGEVER dans la liste des addons du jeu et décochables un par un)
FORGEVER_NS = ns
ns._loadAt = debugprofilestop and debugprofilestop() or nil -- (durée du chargement : Verification.lua)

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
  MP5 = "Mana / 5 s", ARMOR = "Armure", DPS = "DPS de l'arme", FAP = "PA en forme farouche", PROC = "Effet de l'objet (dégâts par seconde)",
  SPARC = "Dégâts des sorts d'arcanes", SPFIRE = "Dégâts des sorts de feu", SPFROST = "Dégâts des sorts de givre",
  SPHOLY = "Dégâts des sorts du sacré", SPNAT = "Dégâts des sorts de nature", SPSHA = "Dégâts des sorts d'ombre",
  SPEN = "Pénétration des sorts", HP = "Points de vie", HP5 = "Vie / 5 s", SPEED = "Vitesse de l'arme (par seconde)",
}

-- Ces stats sont pondérées « par 1 % » puis converties en points de score.
ns.PERCENT_STATS = { HIT = true, CRIT = true, HASTE = true, EXP = true }

-- Conversions officielles (table gtCombatRatings des fichiers du jeu Forever, identique du niveau 1 à 60) :
-- 1 % = toucher 10, critique 14, hâte 10, expertise 10. Utilisées si le client ne fournit pas sa propre conversion.
ns.RATING_FALLBACK = { HIT = 10, CRIT = 14, HASTE = 10, EXP = 10 }

-- Toucher et critique d'une seule sorte (24/12/2026). Quelques objets et enchantements disent « avec les armes à
-- distance » ou « des sorts » : ils ne valent que pour qui s'en sert (tools/gen_items.py, school_stats). Avant, ils
-- comptaient pour tout le monde : un bijou de critique des sorts montait dans la liste d'un voleur.
--   RHIT / RCRIT : à distance (chasseurs) ; PCRIT : mêlée et distance, pas les sorts ; SCRIT : sorts (lanceurs, soigneurs)
ns.SCHOOL_STATS = { RHIT = { "HIT", "ranged" }, RCRIT = { "CRIT", "ranged" }, PCRIT = { "CRIT", "phys" }, SCRIT = { "CRIT", "spell" } }
ns.SCHOOL_LABELS = { RHIT = "Toucher à distance", RCRIT = "Critique à distance", PCRIT = "Critique (mêlée et distance)", SCRIT = "Critique des sorts" }
-- La stat que compte cette spé pour « stat » : elle-même, « HIT » ou « CRIT » pour une stat d'une seule sorte dont la spé
-- se sert, nil sinon
function ns.SchoolStat(stat, profile)
  local s = ns.SCHOOL_STATS[stat]
  if not s then return stat end
  local dps = type(profile) == "table" and profile.dps or nil
  if s[2] == "ranged" then return dps == "ranged" and s[1] or nil end
  if s[2] == "phys" then return dps and s[1] or nil end
  return (not dps) and s[1] or nil
end

-- Plafonds de toucher contre un boss de raid, lus sur la feuille de personnage du client Forever
-- (Blizzard ne publie pas de chiffre). Modifiables avec /wfo cap
-- exp, exptank : objectifs d'expertise (frapper de dos ; tank, de face), voir ns:ExpCap dans Core.lua
ns.DEFAULT_CAPS = { melee = 8, ranged = 8, spell = 17, exp = 6.5, exptank = 14,
  -- Deux armes : les coups blancs ratent 19 % de plus (WoWSims Forever, sim/core/spell_outcome.go : « missChance += 0.19 »
  -- quand IsDualWielding), le toucher leur sert donc jusqu'à 8 + 19 = 27 %. Le poids publié pour ces spés (voleurs,
  -- guerrier Fureur) est mesuré entre 11 et 15 % de toucher : c'est déjà la valeur de cette tranche.
  dw = 19,
  -- Contre un joueur de ton niveau (choix JcJ) : 5 % de coups ratés en mêlée et à distance, 4 % pour les sorts
  -- (sim/core/target.go : BaseMissChance 0.05, spellMissChance 0.04 à niveau égal). Pas d'objectif d'expertise en JcJ :
  -- l'esquive d'un joueur dépend de son Agilité et de ses talents.
  pvpmelee = 5, pvpranged = 5, pvpspell = 4 }

-- Poids des stats : simulations WoWSims Forever publiées par swingtimer.com
-- (build de jeu 1.60.1.71542, correctifs de Blizzard jusqu'au 19/12/2026 compris, calcul du 2026-12-19, niveau 60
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
-- commit 59d831b du 2026-12-24) : poids d'un point d'expertise ÷ poids d'un point de PA (PA à distance pour la
-- Survie en alternance) × 10 points par 1 %. Même échelle que les poids ci-dessus (la Force y vaut aussi ≈ 2,2 PA).
-- Vindicte, Shockadin et Amélioration tapent aussi avec des sorts : dégâts des sorts, du Sacré / de la Nature / du Feu et
-- Intelligence viennent des mêmes préréglages (swingtimer ne les mesure pas pour ces trois spés ; ajouté le 24/12/2026,
-- avant ils valaient 0 et une pièce à dégâts du Sacré ne comptait pas pour un paladin Vindicte).
-- Voleurs : préréglage de chaque build (Venin → Attaque pernicieuse, Hémorragie / Coup du destin → Finesse).
-- Tanks (guerrier « Balanced », ours) : préréglages qui mêlent la menace et les dégâts subis.
-- Paladin Protection : aucun préréglage, expertise non comptée.
-- Objectif appliqué depuis le 24/12/2026 (6,5 % de dos, 14 % pour un tank) : voir ns:ExpCap dans Core.lua.
local P = {}
ns.PROFILES = P
ns.WEIGHTS_SOURCE = "WoWSims Forever via swingtimer.com — build 1.60.1.71542 (2026-12-19)"

local function melee(t) t.hit = "melee"; t.dps = "melee"; return t end
local function ranged(t) t.hit = "ranged"; t.dps = "ranged"; return t end
local function caster(t) t.hit = "spell"; return t end
local function healer(t) return t end
local function tank(t) t.hit = "melee"; t.dps = "melee"; t.threat = true; return t end

-- Guerrier
P.WARRIOR_ARMS = melee{ weapons = "2h", class = "WARRIOR", name = "Guerrier – Armes",
  w = { AP = 1, STR = 2.16, AGI = 2.05, CRIT = 37.23, HIT = 0, HASTE = 21.942, EXP = 15.7, DPS = 14 } }
P.WARRIOR_FURY = melee{ weapons = "dw", class = "WARRIOR", name = "Guerrier – Fureur (2 armes)",
  w = { AP = 1, STR = 2.16, AGI = 1.919, CRIT = 35.386, HIT = 17.669, HASTE = 19.107, EXP = 23.5, DPS = 14 } }
P.WARRIOR_FURY_2H = melee{ weapons = "2h", class = "WARRIOR", name = "Guerrier – Fureur (deux mains)",
  w = { AP = 1, STR = 2.16, AGI = 2.089, CRIT = 37.349, HIT = 0, HASTE = 16.976, EXP = 22.6, DPS = 14 } }
P.WARRIOR_PROT = tank{ weapons = "shield", class = "WARRIOR", name = "Guerrier – Protection (menace)",
  w = { AP = 1, STR = 2.316, AGI = 0.945, CRIT = 24.383, HIT = 45.499, HASTE = 13.853, STA = 0.256, EXP = 80, DPS = 14 } }

-- Paladin
P.PALADIN_HOLY = healer{ class = "PALADIN", name = "Paladin – Sacré",
  w = { HEAL = 1, SP = 1, INT = 2.8, MP5 = 2.561, CRIT = 34.708, SPI = 0.436 } }
P.PALADIN_PROT = tank{ weapons = "shield", class = "PALADIN", name = "Paladin – Protection (menace)",
  w = { AP = 1, STR = 2.24, AGI = 1.496, CRIT = 40.18, HIT = 0, HASTE = 40.087, STA = 0.301, DPS = 14 } }
P.PALADIN_RET = melee{ weapons = "2h", class = "PALADIN", name = "Paladin – Vindicte",
  w = { AP = 1, STR = 2.399, AGI = 1.924, CRIT = 35.13, HIT = 0, HASTE = 47.399, EXP = 53.4, DPS = 14,
    SP = 1.46, SPDMG = 1.46, SPHOLY = 1.46, INT = 1.11 } }
P.PALADIN_SHOCK = melee{ class = "PALADIN", name = "Paladin – Shockadin (Horion sacré)",
  w = { AP = 1, STR = 2.456, AGI = 1.806, CRIT = 32.173, HIT = 35.76, HASTE = 28.966, EXP = 46.1, DPS = 14,
    SP = 1.76, SPDMG = 1.76, SPHOLY = 1.76, INT = 0.97 } }

-- Chasseur
P.HUNTER_BM = ranged{ class = "HUNTER", name = "Chasseur – Maîtrise des bêtes",
  w = { RAP = 1, AP = 1, AGI = 3, INT = 1.122, CRIT = 40.99, HIT = 0, DPS = 14 } }
P.HUNTER_MM = ranged{ class = "HUNTER", name = "Chasseur – Précision",
  w = { RAP = 1, AP = 1, AGI = 2.998, INT = 1.096, CRIT = 40.243, HIT = 0, DPS = 14 } }
P.HUNTER_SV = ranged{ class = "HUNTER", name = "Chasseur – Survie (distance)",
  w = { RAP = 1, AP = 1, AGI = 3.27, INT = 1.128, CRIT = 33.384, HIT = 0, DPS = 14 } }
P.HUNTER_SV_WEAVE = ranged{ class = "HUNTER", name = "Chasseur – Survie (alternance mêlée / distance)",
  w = { RAP = 1, AP = 1, AGI = 4.922, INT = 2.009, CRIT = 56.546, HIT = 0, EXP = 33.7, DPS = 14 } }
P.HUNTER_SV_MELEE = melee{ class = "HUNTER", name = "Chasseur – Survie (mêlée)",
  w = { AP = 1, STR = 1.12, AGI = 2.828, CRIT = 43.691, HIT = 0, HASTE = 18.187, EXP = 54.1, DPS = 14 } }

-- Voleur
P.ROGUE_ASSA = melee{ class = "ROGUE", name = "Voleur – Assassinat (Mutilation)",
  w = { AP = 1, STR = 1.08, AGI = 2.064, CRIT = 24.301, HIT = 14.877, HASTE = 13.124, EXP = 27.7, DPS = 14 } }
P.ROGUE_COMBAT = melee{ class = "ROGUE", name = "Voleur – Combat (Attaque pernicieuse)",
  w = { AP = 1, STR = 1.08, AGI = 1.792, CRIT = 18.982, HIT = 14.33, HASTE = 12.291, EXP = 25.5, DPS = 14 } }
P.ROGUE_COMBAT_BS = melee{ class = "ROGUE", name = "Voleur – Combat (Attaque sournoise)",
  w = { AP = 1, STR = 1.08, AGI = 1.944, CRIT = 21.138, HIT = 13.606, HASTE = 14.691, EXP = 22.1, DPS = 14 } }
P.ROGUE_COMBAT_VENOM = melee{ class = "ROGUE", name = "Voleur – Combat (Venin)",
  w = { AP = 1, STR = 1.08, AGI = 1.764, CRIT = 18.266, HIT = 14.43, HASTE = 13.124, EXP = 25.5, DPS = 14 } }
P.ROGUE_SUB = melee{ class = "ROGUE", name = "Voleur – Finesse (Hémorragie)",
  w = { AP = 1, STR = 1.081, AGI = 2.011, CRIT = 22.916, HIT = 9.606, HASTE = 8.373, EXP = 24.2, DPS = 14 } }
P.ROGUE_HEMO_SF = melee{ class = "ROGUE", name = "Voleur – Hémorragie / Coup du destin",
  w = { AP = 1, STR = 1.08, AGI = 1.854, CRIT = 20.634, HIT = 11.832, HASTE = 11.51, EXP = 24.2, DPS = 14 } }

-- Prêtre
P.PRIEST_DISC = healer{ class = "PRIEST", name = "Prêtre – Discipline",
  w = { HEAL = 1, SP = 1, INT = 2.58, MP5 = 3.463, CRIT = 17.25, SPI = 1.384 } }
P.PRIEST_HOLY = healer{ class = "PRIEST", name = "Prêtre – Sacré",
  w = { HEAL = 1, SP = 1, INT = 4.078, MP5 = 5.973, CRIT = 11.806, SPI = 2.626 } }
P.PRIEST_SHADOW = caster{ class = "PRIEST", name = "Prêtre – Ombre",
  w = { SP = 1, SPDMG = 1, SPSHA = 1, INT = 0.29, CRIT = 14.6, HIT = 12.145 } }

-- Chaman
P.SHAMAN_ELE = caster{ class = "SHAMAN", name = "Chaman – Élémentaire",
  w = { SP = 1, SPDMG = 1, SPNAT = 1, INT = 0.193, CRIT = 10.914, HIT = 14.806 } }
P.SHAMAN_ENH = melee{ class = "SHAMAN", name = "Chaman – Amélioration",
  w = { AP = 1, STR = 2.24, AGI = 1.62, CRIT = 28.67, HIT = 50.614, HASTE = 36.667, EXP = 50.2, DPS = 14,
    SP = 1.38, SPDMG = 1.38, SPFIRE = 0.69, SPNAT = 0.69, INT = 2.21 } }
P.SHAMAN_RESTO = healer{ class = "SHAMAN", name = "Chaman – Restauration",
  w = { HEAL = 1, SP = 1, INT = 3.6, MP5 = 3.092, CRIT = 19.329, SPI = 0.884 } }

-- Mage
P.MAGE_ARCANE = caster{ class = "MAGE", name = "Mage – Arcanes",
  w = { SP = 1, SPDMG = 1, SPARC = 1, INT = 1.113, CRIT = 11.047, HIT = 11.262, SPI = 0.267 } }
P.MAGE_ARCANE_FIRE = caster{ class = "MAGE", name = "Mage – Arcanes / Feu",
  w = { SP = 1, SPDMG = 1, SPARC = 0.5, SPFIRE = 0.5, INT = 1.217, CRIT = 12.602, HIT = 16.516, SPI = 0.44 } }
P.MAGE_FIRE = caster{ class = "MAGE", name = "Mage – Feu",
  w = { SP = 1, SPDMG = 1, SPFIRE = 1, INT = 0.402, CRIT = 12.447, HIT = 17.563, SPI = 0.044 } }
P.MAGE_FROSTFIRE = caster{ class = "MAGE", name = "Mage – Éclair de givrefeu",
  w = { SP = 1, SPDMG = 1, SPFIRE = 0.5, SPFROST = 0.5, INT = 0.391, CRIT = 14.131, HIT = 16.085, SPI = 0.043 } }
P.MAGE_FROST = caster{ class = "MAGE", name = "Mage – Givre (Incinération)",
  w = { SP = 1, SPDMG = 1, SPFROST = 1, INT = 0.238, CRIT = 9.978, HIT = 17.661, SPI = 0.024 } }
P.MAGE_FROST_AM = caster{ class = "MAGE", name = "Mage – Givre (Méditation des Arcanes)",
  w = { SP = 1, SPDMG = 1, SPFROST = 1, INT = 0.204, CRIT = 10.133, HIT = 16.061, SPI = 0.017 } }

-- Démoniste
P.WARLOCK_AFF = caster{ class = "WARLOCK", name = "Démoniste – Affliction",
  w = { SP = 1, SPDMG = 1, SPSHA = 1, INT = 0.3, CRIT = 10.745, HIT = 6.901 } }
P.WARLOCK_SMRUIN = caster{ class = "WARLOCK", name = "Démoniste – SM / Ruine",
  w = { SP = 1, SPDMG = 1, SPSHA = 1, INT = 0.5, CRIT = 13.595, HIT = 10.739, SPI = 0.244 } }
P.WARLOCK_DEMO = caster{ class = "WARLOCK", name = "Démoniste – Démonologie (Marque de l'ombre)",
  w = { SP = 1, SPDMG = 1, SPSHA = 1, INT = 0.551, CRIT = 12.895, HIT = 13.593, SPI = 0.099 } }
P.WARLOCK_DEMO_FIRE = caster{ class = "WARLOCK", name = "Démoniste – Démonologie (Marque du feu)",
  w = { SP = 1, SPDMG = 1, SPFIRE = 1, INT = 0.525, CRIT = 7.749, HIT = 11.787, SPI = 0.066 } }
P.WARLOCK_DESTRO = caster{ class = "WARLOCK", name = "Démoniste – Destruction",
  w = { SP = 1, SPDMG = 1, SPFIRE = 0.5, SPSHA = 0.5, INT = 0.448, CRIT = 10.108, HIT = 11.643, SPI = 0.151 } }

-- Druide
P.DRUID_BALANCE = caster{ class = "DRUID", name = "Druide – Équilibre",
  w = { SP = 1, SPDMG = 1, SPARC = 0.5, SPNAT = 0.5, INT = 0.21, CRIT = 10.004, HIT = 10.609 } }
P.DRUID_FERAL = melee{ class = "DRUID", name = "Druide – Farouche (chat)",
  w = { AP = 1, FAP = 1, STR = 2.4, AGI = 2.685, CRIT = 28.645, HIT = 20.903, HASTE = 10.894, EXP = 22.5 } }
P.DRUID_BEAR = tank{ class = "DRUID", name = "Druide – Farouche (ours, menace)",
  w = { AP = 1, FAP = 1, STR = 2.24, AGI = 1.08, CRIT = 20.808, HIT = 28.965, HASTE = 9.181, STA = 0.195, EXP = 102.9 } }
P.DRUID_RESTO = healer{ class = "DRUID", name = "Druide – Restauration",
  w = { HEAL = 1, SP = 1, INT = 2.303, MP5 = 1.082, CRIT = 13.291, SPI = 3.626 } }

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
