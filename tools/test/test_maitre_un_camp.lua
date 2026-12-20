-- Recettes qu'un maître n'enseigne qu'à un camp (20/12/2026, relecture avant suppression ; What's Training? 12.1.1,
-- sourceSides) : fer en or et mithril en vrai-argent chez l'Alliance seulement, ailes de busard chez la Horde seulement
dofile("tools/test/wowmock.lua")
PLAYER = { class = "MAGE", level = 60, faction = "Horde", name = "Test" }
local ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
local fails = 0
local function check(label, ok) print((ok and "OK     " or "ÉCHEC  ") .. label); if not ok then fails = fails + 1 end end
IsPlayerSpell = function() return false end
ns.db.trainerOffers = {}
local function where(plan, spell)
  for _, k in ipairs({ "now", "soon", "locked", "elsewhere" }) do
    for _, r in ipairs(plan[k] or {}) do if r.spell == spell then return k end end
  end
end
local ALC = { name = "Alchimie", rank = 250, max = 300, skillLine = 171 }
local COOK = { name = "Cuisine", rank = 200, max = 300, skillLine = 185 }
check("Horde : fer en or pas chez le maître, chez le marchand", where(ns:ProfessionPlan(ALC, 25), 11479) == "elsewhere")
check("Horde : mithril en vrai-argent pareil", where(ns:ProfessionPlan(ALC, 25), 11480) == "elsewhere")
check("Horde : ailes de busard chez le maître", where(ns:ProfessionPlan(COOK, 25), 4094) == "now")
PLAYER.faction = "Alliance"
check("Alliance : fer en or chez le maître", where(ns:ProfessionPlan(ALC, 25), 11479) == "now")
check("Alliance : ailes de busard ailleurs", where(ns:ProfessionPlan(COOK, 25), 4094) == "elsewhere")
if fails > 0 then error(fails .. " échec(s)") end
print("MAÎTRE D'UN CAMP OK")
