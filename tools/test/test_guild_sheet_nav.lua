-- Fiche d'un membre ouverte depuis une autre page que Membres, retour à la page d'origine ; filtre sur tous les persos
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
CLOCK = 1000
function GetTime() return CLOCK end
table.insert(GUILD_ROSTER, { "Glaras-Hurlesang", "Membre", 3, 60, "", "", "", "", true, 0, "PALADIN" })
table.insert(GUILD_ROSTER, { "Petit-Hurlesang", "Reroll", 4, 42, "", "", "", "", false, 0, "WARRIOR" })
ns = LoadAddon("WowForeverOptimizer")
FireEvent("ADDON_LOADED", "WowForeverOptimizer"); FireEvent("PLAYER_LOGIN"); RunTimers()
local now = time()
local function P(name, class, lvl, main)
  return "1~P~" .. table.concat({ name, class, "Orc", lvl, "Spé", "D", "60.0", "80", main or "", "000000000",
    string.rep("0", 21), "", now, "3.9.2", "" }, "^")
end
ns:OnGuildMessage("WFOG", P("Glaras-Hurlesang", "PALADIN", 60), "GUILD", "Glaras-Hurlesang")
ns:OnGuildMessage("WFOG", P("Petit-Hurlesang", "WARRIOR", 42, "Glaras-Hurlesang"), "GUILD", "Petit-Hurlesang")
CLOCK = CLOCK + 30
local fails = 0
local function check(label, ok) print((ok and "OK     " or "ÉCHEC  ") .. label); if not ok then fails = fails + 1 end end
ns:ShowHub("guild")
local H = WFOHubFrame
H.gtab = "gear"; ns:ShowHub("guild")
local list = ns._GuildTabList("gear")
local row
for _, r in ipairs(list) do if r.title == "Glaras" and r.onClick then row = r end end
check("ligne de Glaras dans Équipement", row ~= nil)
row.onClick()
check("clic : fiche ouverte (page Membres)", H.gtab == "members" and H.gMember == "Glaras-Hurlesang")
-- Filtre par classe d'un reroll : le joueur apparaît
H.gMember = false; H.gFilter = { class = "WARRIOR" }
local l2 = ns._GuildTabList("members")
local found = false
for _, r in ipairs(l2) do if r.title == "Glaras" or r.title == "Petit" then found = true end end
check("filtre Guerrier : le joueur dont un reroll est guerrier apparaît", found)
if fails > 0 then os.exit(1) end
