-- « Il y a encore des objets indiqués par leurs numéros » (22/12/2026, page Bonus de campement) : un objet que le serveur
-- ne donne pas a quand même son nom, dans la langue de l'addon.
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
WFO_DB = { optsV = 14, opts = {}, usageMode = "all" }
ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
local fails = 0
local function check(l, ok, v) print((ok and "OK     " or "ÉCHEC  ") .. l .. ((not ok and v ~= nil) and (" · " .. tostring(v)) or "")); if not ok then fails = fails + 1 end end
-- Le serveur ne répond pour aucun objet
C_Item.GetItemInfo = function() end; GetItemInfo = C_Item.GetItemInfo
C_Item.GetItemNameByID = function() end
if ns.db.itemNames then wipe(ns.db.itemNames) end
check("Festin de Macaron, Four en fer", ns.CraftItemName(279957) == "Festin de Macaron" and ns.CraftItemName(279982) == "Four en fer", ns.CraftItemName(279957))
-- (objet que les fichiers du jeu n'ont pas : le nom de sa recette)
C_Spell = C_Spell or {}
local wasS = C_Spell.GetSpellName
C_Spell.GetSpellName = function(s) return s and s > 0 and "Recette du sort " .. s or nil end
check("absent des fichiers du jeu : le nom de sa recette", ns.CraftItemName(238925) == "Recette du sort 1226689", ns.CraftItemName(238925))
check("un objet inconnu garde son numéro", ns.CraftItemName(9999999):find("9999999") ~= nil and ns.KeptItemName(nil) == nil)
check("un numéro n'en prend pas un autre", ns.KeptItemName(27995) == nil and ns.KeptItemName(79957) == nil)
local bad, n = {}, 0
local function try(id) id = tonumber(id); if id and id > 0 then n = n + 1; if ns.CraftItemName(id):find("n° ") then bad[#bad + 1] = id end end end
for _, g in ipairs(ns:CampingObjects()) do for _, o in ipairs(g.rows) do try(o.item) end end
check("campement : aucun numéro", n > 30 and #bad == 0, n .. " : " .. table.concat(bad, " "))
for _, id in ipairs({ 1283400, 1262978, 1291341, 1263067 }) do
  local e = ns:RecipeBySpell(id); if e then try(e.item); for i = 1, #e.reag, 2 do try(e.reag[i]) end end
end
local seen = 0
for _, rows in pairs(ns.RECIPES or ns.RECIPES_DB or {}) do if type(rows) == "table" then for _, raw in ipairs(rows) do
  local item, book = tostring(raw):match("^%d+|%d*|(%d*)|(%d*)|")
  if item then seen = seen + 1; try(item) end
end end end
check("toutes les recettes : objet fabriqué nommé", seen > 1000 and #bad == 0, seen .. " lignes ; " .. #bad .. " : " .. table.concat(bad, " ", 1, math.min(80, #bad)))
if fails > 0 then print("LUA ERROR " .. fails .. " échec(s)") os.exit(1) end
