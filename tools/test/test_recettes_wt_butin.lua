-- Créatures qui lâchent les recettes, complétées avec What's Training? RecipeSources 12.1.1 (MIT) le 20/12/2026
-- (tools/merge_wt_drops.py) : listes de donjon entières, recettes épiques d'Hyjal nommées, chaque PNJ connu
dofile("tools/test/wowmock.lua")
PLAYER = { class = "MAGE", level = 60, faction = "Horde", name = "Test" }
local ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
local fails = 0
local function check(label, ok, why) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why) and (" · " .. why) or "")); if not ok then fails = fails + 1 end end
local function count(s) local n = 0; for _ in tostring(ns.RECIPE_DROPS[s] or ""):gsub("^%d+|", ""):gmatch("%d+") do n = n + 1 end return n end
check("patron 1254987 : 34 créatures, boss d'abord", count(1254987) == 34 and ns.RECIPE_DROPS[1254987]:find("^34|b"))
check("patron 1257396 : 18 créatures", count(1257396) >= 18)
check("épique d'Hyjal 1306530 : 4 créatures nommées, sans « butin rare »", count(1306530) == 4 and not ns.RECIPE_FROM[1306530])
local missing = {}
for s, raw in pairs(ns.RECIPE_DROPS) do
  for kind, id in raw:gsub("^%d+|", ""):gmatch("([bz]?)(%d+)") do
    if kind ~= "z" and not ns.RecipeNpc(id) then missing[#missing + 1] = s .. ":" .. id end
  end
end
check("chaque créature citée est connue (nom, lieu)", #missing == 0, table.concat(missing, " "))
if fails > 0 then error(fails .. " échec(s)") end
print("RECETTES WT OK")
