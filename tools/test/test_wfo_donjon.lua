-- Dans un donjon, /wfo et la touche de FORGEVER ouvrent la fiche de ce donjon (option « wfoDungeon », coupée au départ)
dofile("tools/test/wowmock.lua")
PLAYER = { class = "PALADIN", level = 60, faction = "Horde", name = "Test" }
ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
local fails = 0
local function check(label, ok, why) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why ~= nil) and (" · " .. tostring(why)) or "")); if not ok then fails = fails + 1 end end
INSIDE, KIND, ZONE, INAME = false, "none", "Forêt des Pins-Argentés", ""
IsInInstance = function() return INSIDE, INSIDE and KIND or "none" end
GetRealZoneText = function() return ZONE end
GetInstanceInfo = function() return INAME, KIND, 1 end
GetSubZoneText = function() return "" end
local function hub() return WFOHubFrame end

check("option coupée au départ, parmi les nouveautés", ns:Confort("wfoDungeon") ~= true and table.concat(ns.NEW_FEATURES, ","):find("wfoDungeon", 1, true) ~= nil)
-- Dans le Donjon d'Ombrecroc
INSIDE, KIND, ZONE, INAME = true, "party", "Donjon d'Ombrecroc", "Donjon d'Ombrecroc"
ns:UpdateDungeonWindow()
check("Ombrecroc reconnu", ns._DungeonState.zid == 209, ns._DungeonState.zid)
-- Option coupée : /wfo ouvre la fenêtre comme d'habitude (page d'accueil)
SlashCmdList.WFOPTIMIZER("")
check("option coupée : /wfo ouvre FORGEVER comme d'habitude", hub() and hub():IsShown() and hub().page ~= "instances", hub() and hub().page)
SlashCmdList.WFOPTIMIZER("")
check("… et le referme", not hub():IsShown())
-- Option allumée : la fiche du donjon
ns:SetConfort("wfoDungeon", true)
SlashCmdList.WFOPTIMIZER("")
check("option allumée : /wfo ouvre la fiche d'Ombrecroc", hub():IsShown() and hub().page == "instances" and hub().instSel == 209 and hub().instTab == "boss", hub().page .. " " .. tostring(hub().instSel))
SlashCmdList.WFOPTIMIZER("")
check("… re-/wfo : fermée", not hub():IsShown())
-- La touche de FORGEVER fait pareil
hub().instSel = false
FORGEVER_Key("toggle")
check("touche : la fiche d'Ombrecroc", hub():IsShown() and hub().instSel == 209)
FORGEVER_Key("toggle")
check("touche : re-appui, fermée", not hub():IsShown())
-- Hors instance : comme d'habitude
INSIDE, KIND, ZONE, INAME = false, "none", "Forêt des Pins-Argentés", ""
ns:UpdateDungeonWindow()
hub().instSel = false
SlashCmdList.WFOPTIMIZER("")
check("hors donjon : FORGEVER comme d'habitude", hub():IsShown() and hub().instSel == false)
SlashCmdList.WFOPTIMIZER("")
-- Champ de bataille, arène : pas une fiche de donjon
INSIDE, KIND = true, "pvp"
check("champ de bataille : rien de spécial", ns.OpenHereDungeon() == false)

print(fails == 0 and "WFO DANS UN DONJON OK" or ("ÉCHEC  " .. fails))
