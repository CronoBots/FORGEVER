-- Liste JcJ suivie (page Meilleur équipement) : enchantements JcJ conseillés (demandé le 18/12/2026, « vitesse sur
-- botte etc »). Bottes : Vitesse (+8 %, Vitesse mineure ne donne que 4 % dans Forever) pour tous ; cape : Résistance
-- supérieure pour lanceurs de sorts et soigneurs ; arme : Croisé pour la mêlée et les chasseurs, sauf farouches et
-- Vindicte. Source : Skill Capped, Enchants by Role. Hors liste JcJ : rien ne change.
dofile("tools/test/wowmock.lua")
local T0 = os.time({ year = 2026, month = 12, day = 18, hour = 12 })
time = function(t) return t and os.time(t) or T0 end
date = function(f, t) return os.date(f, t or T0) end
local fails = 0
local function check(label, ok, info) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and info) and (" · " .. tostring(info)) or "")); if not ok then fails = fails + 1 end end
local SWORD2H, STAFF = "|cff0070dd|Hitem:13361::::::::60:::::|h[x]|h|r", "|cff0070dd|Hitem:13937::::::::60:::::|h[x]|h|r"
local function eff(e) return e and e.effect end
local res = {}
for _, c in ipairs({ { "WARRIOR", "WARRIOR_ARMS" }, { "MAGE", "MAGE_FROST" }, { "PRIEST", "PRIEST_HOLY" }, { "DRUID", "DRUID_FERAL" }, { "HUNTER", "HUNTER_MM" } }) do
  PLAYER = { class = c[1], level = 60, faction = "Horde", name = "Test" }
  local ns = LoadAddon("FORGEVER")
  FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
  ns:InvalidateCaches("profil"); ns._detected, ns._detectedByPoints = c[2], true
  local r = { pre = {}, pvp = {} }
  for _, mode in ipairs({ "pre", "pvp" }) do
    ns:SetBisMode(mode)
    r[mode].feet = eff(ns:BestEnchant(8))
    r[mode].back = eff(ns:BestEnchant(15))
    r[mode].weap = eff(ns:BestEnchant(16, c[2] == "MAGE_FROST" and STAFF or SWORD2H))
    local l = ns:SlotEnchants(8)
    r[mode].listFirst = l[1] and l[1].pvp and l[1].e.effect
  end
  res[c[2]] = r
  ns:SetBisMode("pre")
end
for k, r in pairs(res) do
  check(k .. " avant raid : pas de Vitesse imposée aux bottes", r.pre.feet ~= 8737 and r.pre.feet ~= 911, r.pre.feet)
  check(k .. " PvP : bottes Vitesse (+8 %)", r.pvp.feet == 8737, r.pvp.feet)
  check(k .. " PvP : Vitesse en tête de la liste des enchantements", r.pvp.listFirst == 8737, r.pvp.listFirst)
end
check("mage et prêtre Sacré PvP : cape Résistance supérieure", res.MAGE_FROST.pvp.back == 1888 and res.PRIEST_HOLY.pvp.back == 1888)
check("guerrier et farouche PvP : cape selon leurs stats", res.WARRIOR_ARMS.pvp.back ~= 1888 and res.DRUID_FERAL.pvp.back ~= 1888)
check("guerrier PvP : arme Croisé", res.WARRIOR_ARMS.pvp.weap == 1900)
check("chasseur PvP : pas de Croisé imposé, ses stats décident (27/12/2026)", res.HUNTER_MM.pvp.weap ~= 1900 and res.HUNTER_MM.pvp.weap ~= nil, res.HUNTER_MM.pvp.weap)
check("farouche et mage PvP : pas de Croisé imposé", res.DRUID_FERAL.pvp.weap ~= 1900 and res.MAGE_FROST.pvp.weap ~= 1900)
check("avant raid : rien ne change pour la cape du mage", res.MAGE_FROST.pre.back ~= 1888 or res.MAGE_FROST.pre.back == nil)
-- Cou, épaules et main gauche (25/12/2026) : table « Enchants by Role » de Skill Capped
local HELD, SHIELD = "INVTYPE_HOLDABLE", "INVTYPE_SHIELD"
local NECK = { WARRIOR_ARMS = 856, SHAMAN_ENH = 856, HUNTER_BM = 904, ROGUE_SUB = 904, DRUID_FERAL = 904, MAGE_FROST = 8218, WARLOCK_AFF = 8218,
  PRIEST_SHADOW = 8218, PRIEST_HOLY = 8219, PALADIN_HOLY = 8219, DRUID_RESTO = 8219 }
local CASTER = { MAGE_FROST = true, WARLOCK_AFF = true, PRIEST_SHADOW = true, PRIEST_HOLY = true, PALADIN_HOLY = true, DRUID_RESTO = true }
for key, neck in pairs(NECK) do
  PLAYER = { class = key:match("^%u+"), level = 60, faction = "Horde", name = "Test" }
  local ns = LoadAddon("FORGEVER")
  FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
  ns:InvalidateCaches("profil"); ns._detected, ns._detectedByPoints = key, true
  check(key .. " : le cou s'enchante", ns:IsEnchantable(2, SWORD2H) == true)
  ns:SetBisMode("pre")
  check(key .. " avant raid : cou selon les stats", eff(ns:BestEnchant(2)) ~= nil)
  check(key .. " avant raid : rien d'imposé aux épaules", ns:BestEnchant(3) == nil)
  ns:SetBisMode("pvp")
  check(key .. " PvP : cou du guide", eff(ns:BestEnchant(2)) == neck, eff(ns:BestEnchant(2)))
  local sh, score = ns:BestEnchant(3)
  check(key .. " PvP : épaules, conseillées mais pas comptées manquantes", eff(sh) == 2488 and score == 0, score)
  local loc = ns.GetEquipLoc
  ns.GetEquipLoc = function() return HELD end
  local held = eff(ns:BestEnchant(17, SWORD2H))
  if CASTER[key] then check(key .. " PvP : objet tenu, Intelligence supérieure", held == 7659, held) end
  ns.GetEquipLoc = function() return SHIELD end
  local onShield = eff(ns:BestEnchant(17, SWORD2H))
  check(key .. " PvP : jamais Croisé sur un bouclier", onShield ~= 1900 and onShield ~= 7659, onShield)
  ns.GetEquipLoc = function() return "INVTYPE_WEAPON" end
  local off = eff(ns:BestEnchant(17, SWORD2H))
  if key == "ROGUE_SUB" or key == "SHAMAN_ENH" then check(key .. " PvP : arme en main gauche, Croisé", off == 1900, off) end
  ns.GetEquipLoc = loc
  check(key .. " : source du mantelet dite incertaine, jamais l'HV", not ns:EnchantHowTo(sh):find("HV") and ns:EnchantHowTo(sh):find("classi") ~= nil)
  -- Un même effet (n° 904) sur plusieurs emplacements : le nom suit l'emplacement
  check(key .. " : +5 Agilité nommé selon l'emplacement", ns.EnchantByEffect(904, 2).nameEN:find("Necklace") and ns.EnchantByEffect(904, 9).nameEN:find("Bracer")
    and ns.EnchantByEffect(904, 8).nameEN:find("Boots") and true)
  -- Fiabilité dite avec le conseil : le guide et sa date, ou le calcul ; la source, sans jamais dire « vérifié en jeu »
  local t3 = ns:EnchantTrust(sh, 3)
  check(key .. " : fiabilité du mantelet, guide daté et source de WoW classique", t3:find("Skill Capped", 1, true) and t3:find("25/12", 1, true) and t3:find("classique", 1, true) and true, t3)
  local n = ns:BestEnchant(2)
  local t2 = ns:EnchantTrust(n, 2)
  check(key .. " : fiabilité du cou, calcul avec les poids PvP et recette connue", t2:find("ForeverDB", 1, true) and t2:find("recette connue", 1, true) and true, t2)
  check(key .. " : la fiabilité ne prétend jamais « en jeu »", not t2:find("en jeu", 1, true) and not t3:find("en jeu", 1, true))
  ns:SetBisMode("pre")
  check(key .. " avant raid : fiabilité sans guide PvP", not ns:EnchantTrust(n, 2):find("PvP", 1, true), ns:EnchantTrust(n, 2))
end
if fails > 0 then error(fails .. " échec(s)") end
print("OK enchantements PvP")
