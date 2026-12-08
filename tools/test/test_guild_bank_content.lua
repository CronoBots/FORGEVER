-- Banque de guilde : « Contenu » par défaut, rangé par catégorie puis par nom
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
ns = LoadAddon("WowForeverOptimizer")
FireEvent("ADDON_LOADED", "WowForeverOptimizer"); FireEvent("PLAYER_LOGIN"); RunTimers()
local fails = 0
local function check(label, ok) print((ok and "OK     " or "ÉCHEC  ") .. label); if not ok then fails = fails + 1 end end
local CLS = { [13444] = { 0, "Potion" }, [2589] = { 7, "Tissu" }, [14047] = { 7, "Tissu" }, [12345] = { 4, "Plaques" } }
local real = C_Item.GetItemInfoInstant
C_Item.GetItemInfoInstant = function(id) local c = CLS[id]; if c then return id, "Type", c[2], "", "", c[1] end return real(id) end
ns:GBank().contents["Banque de guilde"] = { items = { [13444] = 5, [2589] = 40, [14047] = 12, [12345] = 1 }, money = 5000, t = time() }
ns:ShowHub("guild")
WFOHubFrame.gtab = "bank"
local list = ns._GuildTabList("bank")
local heads = {}
for _, r in ipairs(list) do if r.header then heads[#heads + 1] = r.header end end
print(table.concat(heads, " | "))
check("contenu par défaut, catégories dans l'ordre", heads[1] == "Consommables" and heads[2] == "Composants d'artisanat" and heads[3] == "Équipement")
local subOk = false
for _, r in ipairs(list) do if r.id == 13444 and r.sub == "Potion" then subOk = true end end
check("sous-ligne : type précis (Potion)", subOk)
if fails > 0 then os.exit(1) end
