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
  check(k .. " JcJ : bottes Vitesse (+8 %)", r.pvp.feet == 8737, r.pvp.feet)
  check(k .. " JcJ : Vitesse en tête de la liste des enchantements", r.pvp.listFirst == 8737, r.pvp.listFirst)
end
check("mage et prêtre Sacré JcJ : cape Résistance supérieure", res.MAGE_FROST.pvp.back == 1888 and res.PRIEST_HOLY.pvp.back == 1888)
check("guerrier et farouche JcJ : cape selon leurs stats", res.WARRIOR_ARMS.pvp.back ~= 1888 and res.DRUID_FERAL.pvp.back ~= 1888)
check("guerrier et chasseur JcJ : arme Croisé", res.WARRIOR_ARMS.pvp.weap == 1900 and res.HUNTER_MM.pvp.weap == 1900)
check("farouche et mage JcJ : pas de Croisé imposé", res.DRUID_FERAL.pvp.weap ~= 1900 and res.MAGE_FROST.pvp.weap ~= 1900)
check("avant raid : rien ne change pour la cape du mage", res.MAGE_FROST.pre.back ~= 1888 or res.MAGE_FROST.pre.back == nil)
if fails > 0 then error(fails .. " échec(s)") end
print("OK enchantements JcJ")
