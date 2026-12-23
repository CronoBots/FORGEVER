-- Connexion dans une instance : la fenêtre du donjon attend le classement préparé en arrière-plan, au lieu de tout lire
-- d'un coup dans une seule image (à-coup de plus de 40 ms à 2 s après la connexion)
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
-- Horloge du jeu : les tâches de fond s'arrêtent après quelques millisecondes par image
debugprofilestop = function() return os.clock() * 1000 end
ns = LoadAddon("FORGEVER")
local fails = 0
local function check(c, m) print((c and "OK     " or "ÉCHEC  ") .. m); if not c then fails = fails + 1 end end

FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); FireEvent("PLAYER_ENTERING_WORLD", true, false)
-- Images une par une, chacune chronométrée
local worst, worstAt, ranAfter = 0, "?", false
ns:AfterRankIndex(function() ranAfter = true end) -- (avant le départ de la préparation : tout de suite)
check(ranAfter, "pas de préparation en cours : la tâche passe tout de suite")
local waited, readyWhenRun = false, nil
local n = 0
while #TIMERS > 0 and n < 3000 do
  local best = 1
  for i = 2, #TIMERS do local a, b = TIMERS[i], TIMERS[best]; if a.t < b.t or (a.t == b.t and a.s < b.s) then best = i end end
  local tm = table.remove(TIMERS, best)
  if tm.t > NOW then NOW = tm.t end
  -- (le ramasse-miettes du banc tourne entre deux images, hors chrono : selon ce que le chargement a alloué, sa pause
  -- de 10 ms tombait dans une image ou dans une autre et faisait passer ou échouer le contrôle, 24/12/2026 ; le jeu,
  -- lui, ramasse par petits pas)
  -- (un ramassage complet toutes les 40 images suffit : un par image faisait durer le contrôle une minute)
  if n % 40 == 0 then collectgarbage("collect") end
  collectgarbage("stop")
  local c = os.clock(); tm.fn(); local ms = (os.clock() - c) * 1000
  if ms > worst then local i = debug.getinfo(tm.fn, "S"); worst, worstAt = ms, i.short_src:match("[^/]+$") .. ":" .. i.linedefined end
  if not waited and NOW >= 2 and not ns._rankIdx then
    waited = true
    ns:AfterRankIndex(function() readyWhenRun = ns._rankIdx ~= nil end)
  end
  n = n + 1
end
collectgarbage("restart")
check(waited and readyWhenRun == true, "pendant la préparation : la tâche attend que le classement soit dressé")
print(string.format("        image la plus longue : %.1f ms (%s)", worst, worstAt))
check(not worstAt:find("DungeonWindow", 1, true), "la fenêtre du donjon ne fait plus l'image la plus longue")
check(worst < 25, "aucune image de plus de 25 ms après la connexion")
-- Les comparaisons préparées restent en cache : tout recalculer ne refait aucune comparaison (le cache tenait 3 000
-- objets, il y en a plus de 3 400 depuis les raids : il se vidait au milieu de chaque passage)
local raw, origRaw = 0, ns.CompareRaw
ns.CompareRaw = function(...) raw = raw + 1; return origRaw(...) end
ns._bestInGame = nil
ns:BestInGame(1)
ns.CompareRaw = origRaw
check(raw == 0, "classement du jour refait sans aucune nouvelle comparaison (" .. raw .. ")")
if fails > 0 then print("ÉCHEC : " .. fails) end
