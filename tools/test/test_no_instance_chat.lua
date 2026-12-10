-- Plus de résumé du donjon dans la discussion en y entrant (demandé le 10/12/2026 : « 4 boss ont une amélioration
-- pour toi » puis une ligne par boss envahissait la discussion ; la fenêtre du donjon montre les mêmes boss et leur
-- butin). Le réglage disparaît ; /wfo donjon garde le résumé sur demande si la fenêtre du donjon n'est pas chargée.
dofile("tools/test/test_drakotan.lua")
local fails = 0
local function check(label, ok) print((ok and "OK     " or "ÉCHEC  ") .. label); if not ok then fails = fails + 1 end end

-- Entrée dans un donjon connu, avec des améliorations sur ses boss
local zid
for id in pairs(ns.INSTANCES) do zid = id; break end
IsInInstance = function() return true, "party" end
GetRealZoneText = function() return ns.ZoneName(zid) end
CHAT = {}
FireEvent("ZONE_CHANGED_NEW_AREA"); FireEvent("PLAYER_ENTERING_WORLD"); RunTimers()
local spam = false
for _, m in ipairs(CHAT) do if m:find("amélioration pour toi", 1, true) or m:find("aucune amélioration pour toi ici", 1, true) then spam = true end end
check("en entrant dans " .. tostring(ns.ZoneName(zid)) .. " : rien dans la discussion", not spam)

-- Réglage retiré (et effacé des sauvegardes)
local listed = false
for _, g in ipairs(ns.CONFORT_ROWS) do for _, r in ipairs(g.rows) do if r.key == "instanceSummary" or r.opt == "instanceSummary" then listed = true end end end
check("réglage « Résumé en entrant en donjon » retiré", not listed and ns.DEFAULT_OPTS.instanceSummary == nil and ns.opts.instanceSummary == nil)

-- Sur demande (/wfo donjon sans la fenêtre du donjon) : toujours possible
CHAT = {}
ns:InstanceSummary()
check("sur demande : le résumé reste possible", #CHAT > 0)

if fails > 0 then print("ÉCHEC " .. fails .. " vérification(s)") os.exit(1) else print("OK plus de résumé du donjon dans la discussion") end
