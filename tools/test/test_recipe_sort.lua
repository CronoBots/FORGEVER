-- Recettes d'un artisan rangées comme la fenêtre de métier : catégories (la plus avancée d'abord), recettes de la plus haute à la plus basse
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
ns = LoadAddon("WowForeverOptimizer")
FireEvent("ADDON_LOADED", "WowForeverOptimizer"); FireEvent("PLAYER_LOGIN"); RunTimers()
local fails = 0
local function check(label, ok) print((ok and "OK     " or "ÉCHEC  ") .. label); if not ok then fails = fails + 1 end end
-- Catégories du client : 5997 (élixir, 1), 3391 (élixir, 150), 3387 (potion, 250), 9264 (potion, 250), 5634 (potion, 150)
local CAT = { [5997] = "Élixir", [3391] = "Élixir", [3387] = "Potion", [9264] = "Potion", [5634] = "Potion" }
local real = C_Item.GetItemInfoInstant
C_Item.GetItemInfoInstant = function(id) if CAT[id] then return id, "Consommable", CAT[id], "", "", 0 end return real(id) end
ns:ShowHub("guild")
WFOHubFrame.gRecipes = { name = "Kusanagi-Hurlesang", prof = "Alchimie", list = "i5997,i3391,i3387,i9264,i5634" }
local list = ns._GuildTabList("crafts")
local seq = {}
for _, r in ipairs(list) do seq[#seq + 1] = r.header or ("#" .. tostring(r.id) .. ":" .. tostring(r._sk)) end
print(table.concat(seq, " | "))
check("catégories : Potion (250) avant Élixir (150)", seq[2] == "Potion" and seq[6] == "Élixir")
check("dans Potion : 250, 250, puis 150", list[3]._sk == 250 and list[4]._sk == 250 and list[5]._sk == 150)
check("niveau de la recette affiché", list[3].right:find("250") ~= nil)
check("compteur = nombre de recettes", list[1].count == 5)
if fails > 0 then os.exit(1) end
