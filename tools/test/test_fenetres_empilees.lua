-- Petites fenêtres à l'écran (26/12/2026, « vol en cours » et « en file » l'une sur l'autre) : deux fenêtres qui se
-- recouvrent s'empilent, la plus haute garde sa place ; sans recouvrement, rien ne bouge.
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
local fails = 0
local function check(label, ok, more) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and more) and ("  → " .. tostring(more)) or "")); if not ok then fails = fails + 1 end end
local S = ns._StackShifts
check("la fonction existe", type(S) == "function" and type(ns._StackWindows) == "function")
local function R(top, h, left, w) return { top = top, bottom = top - h, left = left, right = left + w } end
-- vol (en haut, 74 de haut) et file (30 plus bas) au milieu de l'écran
local s = S({ R(880, 74, 835, 300), R(850, 74, 860, 250) })
check("la plus haute garde sa place", s[1] == 0)
check("l'autre descend juste dessous, avec un petit écart", s[2] == 850 - (806 - 6), s[2])
s = S({ R(880, 74, 835, 300), R(780, 74, 860, 250) })
check("pas de recouvrement : rien ne bouge", s[1] == 0 and s[2] == 0)
s = S({ R(880, 74, 100, 300), R(870, 74, 900, 250) })
check("côte à côte : rien ne bouge", s[1] == 0 and s[2] == 0)
s = S({ R(880, 74, 835, 300), R(850, 74, 860, 250), R(800, 60, 840, 280) })
check("trois fenêtres : chacune sous la précédente", s[1] == 0 and s[2] == 50 and s[3] == 800 - (726 - 6), table.concat(s, " "))
check("aucune fenêtre montrée : sans erreur", pcall(ns._StackWindows))
local w = ns.ConfortWindow("essaiPile", 200, 60, -120)
w:Show(); RunTimers()
check("une fenêtre garde la place de départ", type(w.home) == "table" and w.home[1] == "TOP" and w.home[4] == -120 and (rawget(w, "stackShift") or 0) == 0, type(w.home) == "table" and table.concat(w.home, " ") or tostring(w.home))
print(fails == 0 and "OK fenêtres empilées" or ("ÉCHEC fenêtres empilées : " .. fails))
os.exit(fails == 0 and 0 or 1)
