-- Membres : versions de l'addon en service dans le titre, membre pas à jour signalé
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
CLOCK = 1000
function GetTime() return CLOCK end
table.insert(GUILD_ROSTER, { "Glaras-Hurlesang", "Membre", 3, 60, "", "", "", "", true, 0, "PALADIN" })
table.insert(GUILD_ROSTER, { "Mox-Hurlesang", "Membre", 3, 60, "", "", "", "", true, 0, "WARRIOR" })
C_AddOns = C_AddOns or {}
C_AddOns.GetAddOnMetadata = function(_, k) if k == "Version" then return "3.9.2" end end
ns = LoadAddon("WowForeverOptimizer")
FireEvent("ADDON_LOADED", "WowForeverOptimizer"); FireEvent("PLAYER_LOGIN"); RunTimers()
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
local header, glaras, mox
for _, x in ipairs(list or {}) do
  if x.header and x.header:find("Avec l'addon") then header = x.header end
  if x.title == "Glaras" then glaras = x end
  if x.title == "Mox" then mox = x end
end
print(header)
check("titre : versions en service", header and header:find("versions") and header:find("3.9.1 : 1") ~= nil)
check("membre en 3.9.1 signalé « à mettre à jour »", glaras and glaras.sub:find("à mettre à jour") ~= nil)
check("membre à jour non signalé", mox and not mox.sub:find("à mettre à jour"))
check("comparaison numérique (3.10.0 > 3.9.2)", ns._VerNewer("3.10.0", "3.9.2") and not ns._VerNewer("3.9.2", "3.9.2"))
if fails > 0 then os.exit(1) end
