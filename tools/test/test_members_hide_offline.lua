-- Membres de la guilde : bouton « Masquer hors ligne » (choix gardé) ; un joueur reste visible si l'un de ses
-- personnages est connecté
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
CLOCK = 1000
function GetTime() return CLOCK end
table.insert(GUILD_ROSTER, { "Glaras-Hurlesang", "Membre", 3, 13, "", "", "", "", false, 0, "PALADIN" })
table.insert(GUILD_ROSTER, { "Mox-Hurlesang", "Membre", 3, 60, "", "", "", "", true, 0, "WARRIOR" })
table.insert(GUILD_ROSTER, { "Dormeur-Hurlesang", "Membre", 3, 60, "", "", "", "", false, 0, "ROGUE" })
ns = LoadAddon("WowForeverOptimizer")
FireEvent("ADDON_LOADED", "WowForeverOptimizer"); FireEvent("PLAYER_LOGIN"); RunTimers()
local now = time()
local function P(name, class, lvl, main)
  return "1~P~" .. table.concat({ name, class, "Orc", lvl, "Spé", "D", "60.0", "80", main or "", "000000000",
    string.rep("0", 21), "", now, "3.9.2", "" }, "^")
end
ns:OnGuildMessage("WFOG", P("Glaras-Hurlesang", "PALADIN", 13), "GUILD", "Glaras-Hurlesang")
ns:OnGuildMessage("WFOG", P("Mox-Hurlesang", "WARRIOR", 60, "Glaras-Hurlesang"), "GUILD", "Mox-Hurlesang")
ns:OnGuildMessage("WFOG", P("Dormeur-Hurlesang", "ROGUE", 60), "GUILD", "Dormeur-Hurlesang")
CLOCK = CLOCK + 30
local fails = 0
local function check(label, ok) print((ok and "OK     " or "ÉCHEC  ") .. label); if not ok then fails = fails + 1 end end

local hub
local function names()
  local t = {}
  for _, r in ipairs(ns._GuildTabList("members")) do if r.title and not r.indent then t[r.title] = true end end
  return t
end
local function btn(label)
  for _, b in ipairs(hub.toolButtons) do if b:IsShown() and b.text:GetText() == label then return b end end
end

ns:ShowHub("guild")
hub = WFOHubFrame
hub.gtab = "members"
ns:ShowHub("guild")
local all = names()
check("par défaut : membres hors ligne affichés", all.Dormeur and all.Sansaddon and all.Thrallia)
local b = btn("Masquer hors ligne")
check("bouton « Masquer hors ligne » dans la barre, pas actif", b ~= nil and not b.active)
b:GetScript("OnClick")(b)
check("clic : choix gardé, bouton actif", ns.db.gHideOffline == true and btn("Masquer hors ligne").active)
local on = names()
check("hors ligne cachés (avec et sans l'addon)", not on.Dormeur and not on.Sansaddon and not on.Petithrall)
check("en ligne toujours là", on.Thrallia and on.Drakotan)
check("joueur dont un reroll est connecté : visible (Mox, reroll de Glaras)", on.Mox == true)
btn("Masquer hors ligne"):GetScript("OnClick")(btn("Masquer hors ligne"))
check("nouveau clic : tout le monde revient", names().Dormeur and not ns.db.gHideOffline)

if fails > 0 then print("LUA ERROR " .. fails .. " échec(s)") os.exit(1) else print("HORS LIGNE OK") end
