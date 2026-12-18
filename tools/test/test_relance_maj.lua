-- Mise à jour posée pendant que le jeu tourne (19/12/2026, joueur : « après un reload, la mise à jour ne charge pas ») :
-- le jeu garde la version lue à son lancement ; l'addon le voit et demande de relancer complètement le jeu.
dofile("tools/test/wowmock.lua")
local fails = 0
local function check(label, ok, extra) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and extra ~= nil) and (" : " .. tostring(extra)) or "")); if not ok then fails = fails + 1 end end
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
VERSION = "3.10.2" -- (lue au lancement du jeu, avant la mise à jour)
C_AddOns.GetAddOnMetadata = function(_, k) if k == "Version" then return VERSION end end
WFO_DB = { usageMode = "all", notesSeen = "3.10.2" }
ns = LoadAddon("FORGEVER")
local asked
local realAsk = ns.Ask
FireEvent("ADDON_LOADED", "FORGEVER")
ns.Ask = function(o) asked = o end
FireEvent("PLAYER_LOGIN"); RunTimers(); RunTimers()
local files = ns.UPDATE_NOTES[1].v
check("fichiers plus récents que le jeu : relance demandée", asked and asked.text:find(files, 1, true) and asked.text:find("3.10.2", 1, true) and asked.text:find("/reload", 1, true), asked and asked.text)
check("nouveautés gardées pour le vrai lancement", WFO_DB.notesSeen == "3.10.2", WFO_DB.notesSeen)
-- Jeu relancé : même version partout, plus de question
asked = nil; VERSION = files; ns:CheckUpdateNotes(); RunTimers()
check("jeu relancé : plus de question", asked == nil and WFO_DB.notesSeen == files)
ns.Ask = realAsk
print(fails == 0 and "OK relance après mise à jour" or ("ÉCHEC " .. fails))
if fails > 0 then os.exit(1) end
