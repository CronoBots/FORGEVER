-- Barre d'outils de la fenêtre : boutons remplis dans le désordre ou numéro sauté.
-- En jeu (3.9.1) : « Hub.lua:1853: attempt to index local 'prevB' (a nil value) » en ouvrant Guilde › Classes :
-- la page posait le bouton n° 4 (« Rôle : tous ») avant les n° 2 et 3, jamais créés à la première ouverture.
dofile("tools/test/wowmock.lua")
ns = LoadAddon("WowForeverOptimizer")
FireEvent("ADDON_LOADED", "WowForeverOptimizer"); FireEvent("PLAYER_LOGIN"); RunTimers()

-- Ancrages notés (le banc de test ne place rien)
function MockFrame:SetPoint(p, rel, ...) local t = rawget(self, "_pts") or {}; rawset(self, "_pts", t); t[#t + 1] = { p, rel, ... }; return self end
function MockFrame:ClearAllPoints() rawset(self, "_pts", {}); return self end
local function anchor(b) local t = rawget(b, "_pts"); return t and t[#t] and t[#t][2] end

local fails = 0
local function check(label, ok) print((ok and "OK     " or "ÉCHEC  ") .. label); if not ok then fails = fails + 1 end end

ns:ShowHub("home")
local hub = WFOHubFrame
local E = ns.HubEnv
local toolButton, clearToolbar = E.toolButton, E.clearToolbar
check("barre d'outils accessible aux pages", type(toolButton) == "function" and type(clearToolbar) == "function")

-- 1. Barre neuve (première ouverture de la fenêtre) : n° 1, puis n° 4 avant les n° 2 et 3
clearToolbar()
hub.toolButtons = {}
local ok, err = pcall(function()
  toolButton(1, "Niveau 60 seulement", 130, function() end, true)
  toolButton(4, "Rôle : tous", 100, function() end, false)
end)
check("n° 4 posé avant les n° 2 et 3 : pas d'erreur" .. (ok and "" or (" (" .. tostring(err) .. ")")), ok)
local B = hub.toolButtons
check("n° 2 et 3 créés cachés en attendant leur page", B[2] and B[3] and not B[2]:IsShown() and not B[3]:IsShown())
check("n° 4 affiché, ancré au n° 3", B[4] and B[4]:IsShown() and anchor(B[4]) == B[3])
local b2, b3 = B[2], B[3]
ok, err = pcall(function()
  toolButton(2, "Tout déplier", 100, function() end)
  toolButton(3, "Tout replier", 100, function() end)
end)
check("puis n° 2 et 3 : pas d'erreur", ok)
check("n° 2 et 3 : les boutons créés en attente sont repris", B[2] == b2 and B[3] == b3)
check("les quatre affichés avec leur texte", B[1]:IsShown() and B[2]:IsShown() and B[3]:IsShown() and B[4]:IsShown()
  and B[2].text:GetText() == "Tout déplier" and B[3].text:GetText() == "Tout replier" and B[4].text:GetText() == "Rôle : tous")
check("chaîne des ancrages : 2 → 1, 3 → 2, 4 → 3", anchor(B[2]) == B[1] and anchor(B[3]) == B[2] and anchor(B[4]) == B[3])

-- 2. Numéro sauté (n° 5 et 6 jamais remplis) : pas d'erreur, la suite reste ancrée
clearToolbar()
ok, err = pcall(function()
  toolButton(1, "Un", 60, function() end)
  toolButton(2, "Deux", 60, function() end)
  toolButton(7, "Sept", 60, function() end)
end)
check("n° 7 sans n° 3 à 6 sur cette page : pas d'erreur", ok)
local n = 0
for _ in ipairs(hub.toolButtons) do n = n + 1 end
check("barre sans trou (7 boutons, parcourus en entier)", n == 7)
check("n° 5 et 6 cachés, n° 7 affiché et ancré au n° 6", not B[5]:IsShown() and not B[6]:IsShown() and B[7]:IsShown() and anchor(B[7]) == B[6])

-- 3. Pages complètes ensuite : aucune n'affiche « Cette page n'a pas pu s'afficher »
for _, p in ipairs({ "home", "settings", "home" }) do
  ns:ShowHub(p)
  local txt = hub.free and hub.free._text or ""
  check("page " .. p .. " affichée sans erreur", not tostring(txt):find("n'a pas pu", 1, true))
end

if fails > 0 then print("LUA ERROR " .. fails .. " échec(s)") os.exit(1) else print("BARRE D'OUTILS OK") end
