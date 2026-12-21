-- Membres : membre pas à jour signalé par une icône (triangle « ! ») à côté du nom, sans numéro de version dans
-- la liste ; le sous-titre compte seulement les membres à mettre à jour ; la version reste dans l'infobulle
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
CLOCK = 1000
function GetTime() return CLOCK end
table.insert(GUILD_ROSTER, { "Glaras-Hurlesang", "Membre", 3, 60, "", "", "", "", true, 0, "PALADIN" })
table.insert(GUILD_ROSTER, { "Mox-Hurlesang", "Membre", 3, 60, "", "", "", "", true, 0, "WARRIOR" })
C_AddOns = C_AddOns or {}
C_AddOns.GetAddOnMetadata = function(_, k) if k == "Version" then return "3.9.2" end end
ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
local fails = 0
local function check(label, ok) print((ok and "OK     " or "ÉCHEC  ") .. label); if not ok then fails = fails + 1 end end
local now = time()
local function P(name, class, ver)
  return "1~P~" .. table.concat({ name, class, "Orc", 60, "Spé", "D", "60.0", "80", "", "000000000",
    string.rep("0", 21), "", now, ver, "" }, "^")
end
ns:OnGuildMessage("WFOG", P("Glaras-Hurlesang", "PALADIN", "3.9.1"), "GUILD", "Glaras-Hurlesang")
ns:OnGuildMessage("WFOG", P("Mox-Hurlesang", "WARRIOR", "3.9.2"), "GUILD", "Mox-Hurlesang")
CLOCK = CLOCK + 30
ns:ShowHub("guild")
local list = ns._GuildTabList("members")
local header, glaras, mox = WFOHubFrame.pageSub:GetText()
for _, x in ipairs(list or {}) do
  if x.title == "Glaras" then glaras = x end
  if x.title == "Mox" then mox = x end
end
print(header)
local ALERT = "Interface\\DialogFrame\\UI-Dialog-Icon-AlertNew"
check("sous-titre : nombre à mettre à jour avec l'icône, sans numéros de version", header and header:find("1 à mettre à jour", 1, true)
  and header:find(ALERT, 1, true) and not header:find("3.9.1", 1, true) and not header:find("versions", 1, true))
check("membre en 3.9.1 : icône « à mettre à jour » à côté du nom", glaras and glaras.mark2 == ALERT and ns.UPDATE_MARK == ALERT)
check("membre en 3.9.1 : plus de version dans la ligne", glaras and not glaras.sub:find("3.9.1", 1, true) and not glaras.sub:find("mettre à jour", 1, true))
local tipOld = glaras and table.concat(glaras.tipLines, "\n") or ""
check("infobulle : sa version et la plus récente", tipOld:find("3.9.1", 1, true) and tipOld:find("3.9.2", 1, true) and tipOld:find(ALERT, 1, true))
check("membre à jour non signalé", mox and mox.mark2 == nil and not mox.sub:find("mettre à jour", 1, true))
-- Affichage : le triangle se montre après le logo, seulement sur la ligne du membre pas à jour
WFOHubFrame.gtab = "members"; ns:ShowHub("guild")
local shownOld, shownOk
for _, r in ipairs(WFOHubFrame.rows or {}) do
  if r._shown and r.data and r.data.title == "Glaras" then shownOld = r.cardF.mark2._shown == true and r.data.mark2 == ALERT end
  if r._shown and r.data and r.data.title == "Mox" then shownOk = not r.cardF.mark2._shown end
end
check("liste affichée : triangle sur Glaras, rien sur Mox", shownOld and shownOk)
check("comparaison numérique (3.10.0 > 3.9.2)", ns._VerNewer("3.10.0", "3.9.2") and not ns._VerNewer("3.9.2", "3.9.2"))
if fails > 0 then os.exit(1) end
