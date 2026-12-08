-- Vitrine 3D des membres connectés : cellules remplies (nom, modèle habillé), fiche au clic ; sexe partagé dans la fiche
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
CLOCK = 1000
function GetTime() return CLOCK end
UnitSex = function() return 3 end
table.insert(GUILD_ROSTER, { "Glaras-Hurlesang", "Membre", 3, 60, "", "", "", "", true, 0, "PALADIN" })
ns = LoadAddon("WowForeverOptimizer")
FireEvent("ADDON_LOADED", "WowForeverOptimizer"); FireEvent("PLAYER_LOGIN"); RunTimers()
local now = time()
local rec = "1~P~" .. table.concat({ "Glaras-Hurlesang", "PALADIN", "Scourge", 60, "Spé", "H", "60.0", "80", "", "000000000",
  string.rep("0", 21), "", now, "3.9.3", "", "", "1.0,2.0,,,12345.0", "", "", "", "", "", "-", "3" }, "^")
ns:OnGuildMessage("WFOG", rec, "GUILD", "Glaras-Hurlesang")
CLOCK = CLOCK + 30
local fails = 0
local function check(label, ok) print((ok and "OK     " or "ÉCHEC  ") .. label); if not ok then fails = fails + 1 end end
check("sexe reçu dans la fiche", ns:GuildMembers()["Glaras-Hurlesang"].sex == 3)
check("ma fiche porte mon sexe", ns:UpdateMyRecord().sex == 3)
ns:ShowHub("g:showcase")
local sc = WFOHubFrame.showcase
check("vitrine affichée", sc and sc:IsShown())
local c = sc and sc.cells[1]
check("première cellule : un joueur connecté", c and c.who ~= nil and c:IsShown())
local glaras
for _, cc in ipairs(sc.cells) do if cc.who == "Glaras-Hurlesang" then glaras = cc end end
check("autre race, hors groupe : portrait", glaras and glaras.mode == "portrait" and glaras.icon:IsShown())
local mine
for _, cc in ipairs(sc.cells) do if cc.who == ns.GuildMe() then mine = cc end end
check("toi : modèle 3D", mine and mine.mode == "me")
check("ligne du bas présente", sc.foot ~= nil)
check("clic : sa fiche", (function() c:GetScript("OnClick")(c); return WFOHubFrame.gMember == c.who and WFOHubFrame.gtab == "members" end)())
check("vitrine cachée sur la fiche", not sc:IsShown())
if fails > 0 then os.exit(1) end
