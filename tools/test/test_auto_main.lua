-- Personnage principal : le premier arrivé au niveau maximum ; échange principal / reroll accepté chez les autres
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
CLOCK = 1000
function GetTime() return CLOCK end
table.insert(GUILD_ROSTER, { "Glaras-Hurlesang", "Membre", 3, 13, "", "", "", "", false, 0, "PALADIN" })
table.insert(GUILD_ROSTER, { "Mox-Hurlesang", "Membre", 3, 60, "", "", "", "", true, 0, "WARRIOR" })
ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
local fails = 0
local function check(label, ok) print((ok and "OK     " or "ÉCHEC  ") .. label); if not ok then fails = fails + 1 end end
local g = ns.GuildKey()
local me = ns.GuildMe()
local chars = ns:MyChars()
chars["Petit-Hurlesang"] = { guild = g, level = 13, class = "PALADIN", ilvl = 9 }
chars["Vieux60-Hurlesang"] = { guild = g, level = 60, class = "MAGE", ilvl = 50, lvlMaxAt = 500 }
chars["Neuf60-Hurlesang"] = { guild = g, level = 60, class = "ROGUE", ilvl = 70, lvlMaxAt = 900 }
-- Drakotan (60 depuis avant l'addon : date inconnue) passe avant ceux dont on a vu l'arrivée au 60
check("60 depuis avant l'addon : principal", ns:AutoMain(g) == me)
chars[me].lvlMaxAt = 950
check("premier personnage arrivé au niveau 60 : principal", ns:AutoMain(g) == "Vieux60-Hurlesang")
chars[me].lvlMaxAt = nil
chars["Vieux60-Hurlesang"] = nil; chars["Neuf60-Hurlesang"] = nil
check("jamais un personnage bas niveau quand un 60 existe", ns:AutoMain(g) ~= "Petit-Hurlesang")
chars["Petit-Hurlesang"] = nil
-- Chez les autres : Glaras (principal) puis Mox devient principal
local now = time()
local function P(name, class, lvl, main, t)
  return "1~P~" .. table.concat({ name, class, "Orc", lvl, "Spé", "D", "60.0", "80", main or "", "000000000",
    string.rep("0", 21), "", t, "3.9.2", "" }, "^")
end
ns:OnGuildMessage("WFOG", P("Glaras-Hurlesang", "PALADIN", 13, nil, now - 100), "GUILD", "Glaras-Hurlesang")
ns:OnGuildMessage("WFOG", P("Mox-Hurlesang", "WARRIOR", 60, "Glaras-Hurlesang", now - 100), "GUILD", "Mox-Hurlesang")
-- Glaras publie lui-même Mox comme son reroll : la preuve qu'ils sont au même joueur (sans elle, l'échange est refusé
-- depuis le 25/12/2026 : le principal que Mox est seul à déclarer ne prouve rien)
ns:OnGuildMessage("WFOG", P("Mox-Hurlesang", "WARRIOR", 60, "Glaras-Hurlesang", now - 100), "GUILD", "Glaras-Hurlesang")
-- Mox devient principal : il publie d'abord sa propre fiche (sans principal), puis Glaras comme son reroll
ns:OnGuildMessage("WFOG", P("Mox-Hurlesang", "WARRIOR", 60, nil, now), "GUILD", "Mox-Hurlesang")
ns:OnGuildMessage("WFOG", P("Glaras-Hurlesang", "PALADIN", 13, "Mox-Hurlesang", now), "GUILD", "Mox-Hurlesang")
local d = ns:GuildDB()
check("échange principal / reroll accepté", d.members["Glaras-Hurlesang"].main == "Mox-Hurlesang" and not d.members["Mox-Hurlesang"].main)
-- Un inconnu ne peut pas s'approprier Glaras
table.insert(GUILD_ROSTER, { "Intrus-Hurlesang", "Membre", 3, 60, "", "", "", "", true, 0, "ROGUE" })
CLOCK = CLOCK + 30
ns:OnGuildMessage("WFOG", P("Intrus-Hurlesang", "ROGUE", 60, nil, now + 1), "GUILD", "Intrus-Hurlesang")
ns:OnGuildMessage("WFOG", P("Glaras-Hurlesang", "PALADIN", 13, "Intrus-Hurlesang", now + 2), "GUILD", "Intrus-Hurlesang")
check("un autre joueur ne peut pas s'approprier ce personnage", d.members["Glaras-Hurlesang"].main == "Mox-Hurlesang")
if fails > 0 then print("LUA ERROR " .. fails .. " échec(s)") end
