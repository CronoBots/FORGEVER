-- Une aide en panne s'arrête seule (30/12/2026) : cinq erreurs de suite sur le même événement, la réaction n'est plus
-- appelée jusqu'au rechargement ; les autres aides du même événement continuent ; un appel réussi remet le compte à zéro.
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
local fails = 0
local function check(l, ok, v) print((ok and "OK     " or "ÉCHEC  ") .. l .. (ok and "" or "  → " .. tostring(v))); if not ok then fails = fails + 1 end end

local errors = 0
local old = geterrorhandler
geterrorhandler = function() return function() errors = errors + 1 end end
local bad, good, flaky, fail = 0, 0, 0, true
ns:SetConfort("safeStop", true); ns:SetConfort("hubHistory", true); RunTimers()
ns.ConfortEvent("hubHistory", "PLAYER_STARTED_MOVING", function() bad = bad + 1; error("panne") end)
ns.ConfortEvent("hubHistory", "PLAYER_STARTED_MOVING", function() good = good + 1 end)
ns.ConfortEvent("hubHistory", "PLAYER_STOPPED_MOVING", function() flaky = flaky + 1; if fail then error("par moments") end end)
RunTimers()
check("réglage allumé au départ", ns.ConfortRow("safeStop").def == true and #ns.ConfortStopped() == 0)
for i = 1, 4 do FireEvent("PLAYER_STARTED_MOVING") end
check("quatre erreurs : toujours appelée", bad == 4 and good == 4 and errors == 4 and #ns.ConfortStopped() == 0, bad)
FireEvent("PLAYER_STARTED_MOVING")
check("cinquième erreur : l'aide est arrêtée, et dite", bad == 5 and #ns.ConfortStopped() == 1 and ns.ConfortStopped()[1].key == "hubHistory" and ns.ConfortStopped()[1].event == "PLAYER_STARTED_MOVING")
for i = 1, 3 do FireEvent("PLAYER_STARTED_MOVING") end
check("ensuite : plus appelée, plus d'erreur ; l'autre aide du même événement continue", bad == 5 and good == 8 and errors == 5, bad .. " " .. good .. " " .. errors)
local note = ns.ConfortRow("safeStop").note()
check("le réglage dit laquelle est arrêtée", type(note) == "string" and note:find("Précédent", 1, true) ~= nil, note)
-- un appel réussi entre deux pannes remet le compte à zéro
for i = 1, 4 do FireEvent("PLAYER_STOPPED_MOVING") end
fail = false; FireEvent("PLAYER_STOPPED_MOVING"); fail = true
for i = 1, 4 do FireEvent("PLAYER_STOPPED_MOVING") end
check("erreurs par moments : jamais cinq de suite, elle reste", flaky == 9 and #ns.ConfortStopped() == 1, flaky)
-- réglage coupé : l'aide n'est jamais arrêtée
ns:SetConfort("safeStop", false)
for i = 1, 6 do FireEvent("PLAYER_STOPPED_MOVING") end
check("réglage coupé : toujours appelée malgré les erreurs", flaky == 15 and #ns.ConfortStopped() == 1, flaky)
geterrorhandler = old
print(fails == 0 and "PANNE ISOLÉE OK" or ("ÉCHEC : " .. fails))
if fails > 0 then os.exit(1) end
