-- Membres de la guilde : « Tous » / « En ligne » (choix gardé) ; un joueur reste visible si l'un de ses
-- personnages est connecté. Une seule liste (avec et sans l'addon mêlés), logo de l'addon à côté du nom ;
-- case à cocher « Rerolls » ; tri tout à droite, en liste déroulante
dofile("tools/test/wowmock.lua")
-- (dernier point d'ancrage gardé : position du bouton de tri)
local setPoint = MockFrame.SetPoint
MockFrame.SetPoint = function(self, ...) rawset(self, "_lastPoint", { ... }); if type(setPoint) == "function" then return setPoint(self, ...) end end
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
CLOCK = 1000
function GetTime() return CLOCK end
table.insert(GUILD_ROSTER, { "Glaras-Hurlesang", "Membre", 3, 13, "", "", "", "", false, 0, "PALADIN" })
table.insert(GUILD_ROSTER, { "Mox-Hurlesang", "Membre", 3, 60, "", "", "", "", true, 0, "WARRIOR" })
table.insert(GUILD_ROSTER, { "Dormeur-Hurlesang", "Membre", 3, 60, "", "", "", "", false, 0, "ROGUE" })
ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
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
-- Bouton dont le texte (case à cocher comprise) se termine par ce libellé
local function btnEnd(label)
  for _, b in ipairs(hub.toolButtons) do
    local t = b:IsShown() and b.text:GetText() or ""
    if t:sub(-#label) == label then return b end
  end
end

local function seg(label) for _, b in ipairs(hub.toolButtons[1].segs) do if b:IsShown() and b.text:GetText() == label then return b end end end
ns:ShowHub("guild")
hub = WFOHubFrame
hub.gtab = "members"
ns:ShowHub("guild")
local all = names()
check("par défaut : membres hors ligne affichés", all.Dormeur and all.Sansaddon and all.Thrallia)
check("« Tous » choisi, « En ligne » à côté", seg("Tous").active and not seg("En ligne").active and not seg("En ligne d'abord").active)
local list = ns._GuildTabList("members")
local heads, marked, unmarked = 0, {}, {}
for _, r in ipairs(list) do
  if r.header then heads = heads + 1 end
  if r.title and not r.indent then if r.mark then marked[r.title] = true else unmarked[r.title] = true end end
end
check("une seule liste : pas de blocs « Avec l'addon » / « Sans l'addon »", heads == 0)
check("logo de l'addon à côté du nom des membres qui l'ont, pas des autres", marked.Mox and marked.Dormeur and unmarked.Sansaddon
  and not marked.Sansaddon)
print("  sous-titre :", hub.pageSub:GetText())
check("sous-titre : en ligne, avec l'addon", hub.pageSub:GetText():find("en ligne sur", 1, true) ~= nil
  and hub.pageSub:GetText():find("avec l'addon", 1, true) ~= nil)
local alts = btnEnd("Rerolls")
check("case à cocher « Rerolls », décochée", alts and alts.text:GetText():find("CheckBox%-Up"))
alts:GetScript("OnClick")(alts)
check("clic sur « Rerolls » : cochée", ns.db.gShowAlts == true and btnEnd("Rerolls").text:GetText():find("CheckBox%-Check") ~= nil)
btnEnd("Rerolls"):GetScript("OnClick")(btnEnd("Rerolls"))
local sort = btn("Trier par : iLvl")
local last
for _, b in ipairs(hub.toolButtons) do if b:IsShown() then last = b end end
local p = rawget(hub.toolbar, "_lastPoint")
check("tri tout à droite de la barre, elle-même à droite de la page", sort ~= nil and last == sort and p ~= nil and p[1] == "TOPRIGHT")
local b = seg("En ligne d'abord"); b:GetScript("OnClick")(b)
check("« En ligne d'abord » : tout le monde, les connectés devant", ns.db.gOnlineFirst == true and not ns.db.gHideOffline and seg("En ligne d'abord").active and names().Dormeur)
b = seg("En ligne")
b:GetScript("OnClick")(b)
check("clic sur « En ligne » : choix gardé, bouton actif", ns.db.gHideOffline == true and seg("En ligne").active and not seg("Tous").active)
local on = names()
check("hors ligne cachés (avec et sans l'addon)", not on.Dormeur and not on.Sansaddon and not on.Petithrall)
check("en ligne toujours là", on.Thrallia and on.Drakotan)
check("joueur dont un reroll est connecté : visible (Mox, reroll de Glaras)", on.Mox == true)
seg("Tous"):GetScript("OnClick")(seg("Tous"))
check("« Tous » : tout le monde revient", names().Dormeur and not ns.db.gHideOffline)

if fails > 0 then print("LUA ERROR " .. fails .. " échec(s)") os.exit(1) else print("HORS LIGNE OK") end
