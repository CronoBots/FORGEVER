-- Fenêtres animées (22/12/2026, « Modernise encore l'addon » : fenêtre plus vivante) : chaque mouvement finit exactement
-- où il doit, le cadre qui anime s'arrête, et le réglage coupé pose tout d'un coup.
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
WFO_DB = { optsV = 14, opts = {}, usageMode = "all" }
ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
local fails = 0
local function check(l, ok, v) print((ok and "OK     " or "ÉCHEC  ") .. l .. ((not ok and v ~= nil) and (" · " .. tostring(v)) or "")); if not ok then fails = fails + 1 end end
local M = ns.Motion
local function run(s) for _ = 1, math.ceil(s / 0.02) do M._tick(nil, 0.02) end end

local f = CreateFrame("Frame", nil, UIParent); local a, w
f.SetAlpha = function(_, v) a = v end; f.SetWidth = function(_, v) w = v end
M.Fade(f, 0.2); check("fondu : part de 20 %", math.abs(a - 0.2) < 0.001, a)
run(0.06); check("… en chemin", a > 0.2 and a < 1, a)
run(0.2); check("… finit à 100 %", a == 1 and M.Goal(f) == nil, a)

-- Barre : se remplit à l'ouverture de la page, ne repart pas quand la page se redessine
local T0, gt = 100, GetTime
GetTime = function() return T0 end
M.Fresh(); M.Width(f, 200); check("barre : part de presque rien", w == 2, w)
run(0.1); local mid = w; M.Width(f, 200); check("… redessinée en route : elle continue", w == mid and mid > 2 and mid < 200, w)
run(0.6); check("… finit à sa longueur", w == 200, w)
T0 = 110; M.Width(f, 150); check("plus tard : posée d'un coup", w == 150, w)

-- Survol
local o = { SetColor = function(s, _, _, _, k) s.a = k or 1 end, SetShown = function(s, v) s.shown = v end }
M.Soft(o, false, 1, 1, 1); check("ligne au repos : pas de fond", o.shown == false)
M.Soft(o, true, 1, 1, 1); check("survol : le fond apparaît", o.shown == true and o.a < 0.1, o.a); run(0.2); check("… plein", o.a == 1)
M.Soft(o, false); run(0.04); check("sortie : il s'efface", o.shown == true and o.a < 1, o.a); run(0.2); check("… caché", o.shown == false)
M.Soft(o, true, 1, 1, 1); M.Soft(o, false); run(0.3); check("survol éclair : rien ne reste allumé", o.shown == false)
-- Un mouvement qui en lance un autre à sa fin, un autre qui échoue
local second = false
M.Run("a", 0.1, function() end, function() M.Run("b", 0.1, function() end, function() second = true end) end)
M.Run("c", 0.1, function(p) if p > 0 then error("x") end end); run(0.4)
check("enchaînés, et une erreur n'arrête pas les autres", second and M.Goal("c") == nil)

-- La vraie fenêtre : onglet changé, le trait finit sous le bon
ns:ShowHub("home"); RunTimers(); run(1)
local hub = WFOHubFrame
local s2 = hub.tabRow[2].subject
hub.tabRow[2]._scripts.OnClick(hub.tabRow[2]); RunTimers()
check("onglet changé : le trait est en route", rawget(hub.tabRow[2], "gliding") == true)
run(1)
check("… arrivé sous le nouvel onglet", rawget(hub.tabRow[2], "gliding") == nil and hub.subject == s2 and hub.tabRow[2].line:IsShown() == true and not hub.tabRow[1].line:IsShown() and not hub.glideT:IsShown())
hub.tabRow[3]._scripts.OnClick(hub.tabRow[3]); hub.tabRow[1]._scripts.OnClick(hub.tabRow[1]); RunTimers(); run(1)
check("deux clics rapprochés : un seul trait, au bon endroit", hub.tabRow[1].line:IsShown() == true and not hub.tabRow[3].line:IsShown() and not hub.glideT:IsShown())
ns:ShowHub("settings"); ns:ShowHub("home"); RunTimers(); run(1); check("retour des Réglages : trait en place", hub.tabRow[1].line:IsShown() == true)

-- Boutons d'une petite fenêtre : seulement sous la souris
local win, x, xa, inside = CreateFrame("Frame"), CreateFrame("Button"), nil, false
win.IsMouseOver = function() return inside end; x.SetAlpha = function(_, v) xa = v end; x.GetAlpha = function() return xa end
local made; local cf = CreateFrame; CreateFrame = function(...) made = cf(...); return made end
ns.Theme.onHover(win, { x }); CreateFrame = cf
local up = made._scripts.OnUpdate
check("croix cachée au repos", xa == 0)
inside = true; up(made, 0.2); run(0.3); check("souris dessus : elle apparaît", xa == 1, xa)
inside = false; up(made, 0.2); run(0.3); check("souris partie : elle s'efface", xa == 0, xa)

-- Réglage coupé
ns:SetConfort("hubMotion", false)
a = 1; M.Fade(f, 0.2); check("coupé : pas de fondu", a == 1)
M.Fresh(); M.Width(f, 80); check("coupé : barre posée d'un coup", w == 80)
M.Soft(o, true, 1, 1, 1); check("coupé : survol immédiat", o.shown == true and o.a == 1)
hub.tabRow[2]._scripts.OnClick(hub.tabRow[2]); RunTimers()
check("coupé : trait posé d'un coup", hub.tabRow[2].line:IsShown() == true and rawget(hub.tabRow[2], "gliding") == nil)
GetTime = gt
if fails > 0 then print("LUA ERROR " .. fails .. " échec(s)") os.exit(1) end
