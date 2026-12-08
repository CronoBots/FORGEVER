-- Expertise (« réduit le risque d'être esquivé ou paré ») : comptée pour les spés mêlée et tank, d'après les préréglages
-- de poids de WoWSims Forever (voir Data.lua)
dofile("tools/test/wowmock.lua")
local T0 = os.time({ year = 2026, month = 12, day = 8, hour = 12 })
time = function(t) return t and os.time(t) or T0 end
date = function(f, t) return os.date(f, t or T0) end

PLAYER = { class = "WARRIOR", level = 60, faction = "Horde", name = "Test" }
local ns = LoadAddon("WowForeverOptimizer")
FireEvent("ADDON_LOADED", "WowForeverOptimizer"); FireEvent("PLAYER_LOGIN"); RunTimers()
local function check(label, ok) assert(ok, label); print("OK     " .. label) end

-- Valeurs d'1 % relevées dans les préréglages (poids d'un point ÷ poids de la PA × 10)
local EXPECTED = { WARRIOR_ARMS = 15.7, WARRIOR_FURY = 23.5, WARRIOR_FURY_2H = 22.6, WARRIOR_PROT = 76.3,
  PALADIN_RET = 54.5, PALADIN_SHOCK = 48.1, HUNTER_SV_WEAVE = 33.7, HUNTER_SV_MELEE = 54.1,
  ROGUE_ASSA = 27.7, ROGUE_COMBAT = 25.5, ROGUE_COMBAT_BS = 22.1, ROGUE_COMBAT_VENOM = 25.5, ROGUE_SUB = 24.2,
  ROGUE_HEMO_SF = 24.2, SHAMAN_ENH = 50.2, DRUID_FERAL = 22.5, DRUID_BEAR = 77.8 }
for key, v in pairs(EXPECTED) do
  check(key .. " : expertise " .. v, ns.PROFILES[key] and ns.PROFILES[key].w.EXP == v)
end
-- Sans préréglage (paladin Protection) ou sans attaque de mêlée (lanceurs de sorts, soigneurs, chasseurs à distance) :
-- pas d'expertise
local none = 0
for key, p in pairs(ns.PROFILES) do
  if not EXPECTED[key] then
    assert(not p.w.EXP, key .. " : pas d'expertise")
    none = none + 1
  end
end
check("aucune expertise pour les " .. none .. " autres profils, dont le paladin Protection",
  none >= 15 and not ns.PROFILES.PALADIN_PROT.w.EXP)

-- 10 points d'expertise = 1 % (table des fichiers du jeu Forever) : un point vaut le dixième du poids
check("Fureur : 1 % d'expertise = 23,5 PA", math.abs(ns:StatsScore({ EXP = 10 }, "WARRIOR_FURY") - 23.5) < 0.01)

-- Pièces choisies par les sources, que l'expertise fait maintenant passer devant
local function sc(id, key) return tonumber((ns:ScoreItem("wfo:" .. id, { profileKey = key, intrinsic = true }))) or 0 end
local boots, sabatons = sc(287033, "WARRIOR_PROT"), sc(226871, "WARRIOR_PROT")
check(string.format("guerrier Protection : Furbolg Berserker's Boots (%.1f) devant Sabatons of Heroism (%.1f)", boots, sabatons),
  boots > sabatons)
local aca, charm = sc(272437, "DRUID_BEAR"), sc(18370, "DRUID_BEAR")
check(string.format("ours : Adaptive Combat Assistant (%.1f) devant Vigilance Charm (%.1f)", aca, charm), aca > charm)
check("Fureur : les bottes valent leurs stats, expertise comprise",
  math.abs(sc(287033, "WARRIOR_FURY") - ns:StatsScore({ STR = 18, SPI = 9, EXP = 10, ARMOR = 417 }, "WARRIOR_FURY")) < 0.01)
print("EXPERTISE OK")
