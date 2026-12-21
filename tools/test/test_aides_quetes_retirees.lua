-- Aides des quêtes retirées (21/12/2026 : « Supprime les modules inutiles », choix : aides de quêtes en pause) : quêtes
-- suggérées sur la carte et chez les PNJ, tournée de la flèche, étoile « vaut le détour ». Plus de ligne dans les
-- Réglages, les choix enregistrés sont oubliés, et le reste des quêtes marche toujours.
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
local GONE = { "mapQuests", "npcQuestTip", "questTour", "questValue", "mapQuestGivers", "mapQuestTurnins", "mapQuestsContinent", "mapQuestsGrey",
  "mapQuestNoRoutes", "questTourLow" }
WFO_DB = { optsV = 14, opts = {}, confort = { arrow = true, questReward = true, questAreas = true } }
for _, k in ipairs(GONE) do WFO_DB.confort[k] = true end
ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
local fails = 0
local function check(label, ok, why) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why ~= nil) and (" · " .. tostring(why)) or "")); if not ok then fails = fails + 1 end end
local left = {}
for _, k in ipairs(GONE) do if ns.ConfortRow(k) or ns:ConfortOn(k) or ns.db.confort[k] ~= nil then left[#left + 1] = k end end
check("ni ligne, ni travail, ni choix enregistré", #left == 0, table.concat(left, " "))
check("la flèche et tes objectifs sur la carte marchent toujours", ns:ConfortOn("arrow") and ns:ConfortOn("questAreas") and ns.ConfortRow("questReward") ~= nil)
check("les lieux des objectifs aussi (Sarkoth, Durotar)", ns._QuestSpots(1411)[790] and #ns._QuestSpots(1411)[790].i1 >= 1)
check("où rendre une quête : toujours connu", ns.QuestTurnIn(788) ~= nil)
local lost = {}
for _, list in ipairs({ ns.NEW_FEATURES, ns.ON_BEFORE_3_10 }) do for _, k in ipairs(list) do for _, g in ipairs(GONE) do if k == g then lost[#lost + 1] = k end end end end
for _, p in ipairs(ns._SETUP_PAGES) do for _, k in ipairs(p.keys) do for _, g in ipairs(GONE) do if k == g then lost[#lost + 1] = k end end end end
check("plus proposées nulle part", #lost == 0, table.concat(lost, " "))
if fails > 0 then print(fails .. " ÉCHEC(S)"); os.exit(1) end
print("AIDES DES QUÊTES RETIRÉES OK")
