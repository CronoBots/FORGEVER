-- Temps de recharge : départ « dans le futur » (horloge du jeu qui a fait le tour) corrigé, valeurs aberrantes ignorées
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
ns = LoadAddon("WowForeverOptimizer")
FireEvent("ADDON_LOADED", "WowForeverOptimizer"); FireEvent("PLAYER_LOGIN"); RunTimers()
local T = 1000
GetTime = function() return T end
local f = ns._CooldownRemaining
local fails = 0
local function check(label, ok) print((ok and "OK     " or "ÉCHEC  ") .. label); if not ok then fails = fails + 1 end end
check("recharge normale : 4 jours moins 100 s", math.abs(f(T - 100, 345600) - 345500) < 1)
check("départ d'avant le redémarrage (horloge 32 bits) : 4 jours moins 1 h, pas 53 jours",
  math.abs(f(T - 3600 + 4294967.296, 345600) - (345600 - 3600)) < 1)
check("temps global ou prêt : 0", f(T, 1.5) == 0 and f(0, 0) == 0)
check("valeur impossible : ignorée", f(T + 99999999, 345600) == nil)
if fails > 0 then print("LUA ERROR " .. fails .. " échec(s)") end
