-- Trajets (26/12/2026 : « afficher les trajets de monstres que l'on veut ? exemple Diablosaure », « garde de pierre etc ») :
-- la ronde d'un monstre qui patrouille, tracée sur la carte du monde à la demande
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Test" }
local fails = 0
local function check(l, ok, v) print((ok and "OK     " or "ÉCHEC  ") .. l .. ((not ok and v ~= nil) and (" · " .. tostring(v)) or "")); if not ok then fails = fails + 1 end end
local COMBAT = false
InCombatLockdown = function() return COMBAT end
GetNumMacros = function() return 0, 0 end
GetLocale = function() return "frFR" end
local MAP, ASKED = 1449, nil
C_Map.GetBestMapForUnit = function() return 1449 end
C_Map.GetMapInfo = function(m) return { name = "Carte " .. m, mapType = 3, parentMapID = 0 } end
C_Map.OpenWorldMap = function(m) ASKED = m end
IsInInstance = function() return false end
C_NamePlate = { GetNamePlates = function() return {} end, GetNamePlateForUnit = function() end }
local cv = CreateFrame("Frame")
-- (le faux jeu rend le cadre lui-même pour une méthode inconnue : ici chaque trait est un objet à part)
getmetatable(cv).CreateLine = function() return CreateFrame("Frame") end
hooksecurefunc = function(t, name, fn)
  if type(t) == "string" then t, name, fn = _G, t, name end
  local old = t[name]
  if type(old) == "function" then t[name] = function(...) local r = { old(...) }; fn(...); return unpack(r) end end
end
cv.GetWidth = function() return 1000 end; cv.GetHeight = function() return 600 end
WorldMapFrame = CreateFrame("Frame")
WorldMapFrame.ScrollContainer = CreateFrame("Frame")
WorldMapFrame.ScrollContainer.Child = cv
WorldMapFrame.ScrollContainer.GetChildren = function() end
WorldMapFrame.GetChildren = function() end
WorldMapFrame.GetMapID = function() return MAP end
WorldMapFrame.GetCanvasScale = function() return 1 end
WorldMapFrame.OnMapChanged = function() end
WorldMapFrame.OnCanvasScaleChanged = function() end
WorldMapFrame:Hide()
local ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); FireEvent("PLAYER_ENTERING_WORLD"); RunTimers()
ns.Notice = function() end
local function shownLines() local n = 0 for _, l in ipairs(ns._PathLines) do if l._shown then n = n + 1 end end return n end
local function shownTags() local n = 0 for _, t in ipairs(ns._PathTags) do if t._shown then n = n + 1 end end return n end

-- 1) les données
local n, bad, pts = 0, nil, 0
for id, raw in pairs(ns.MOB_PATHS) do
  n = n + 1
  local got = ns.MobPaths(id)
  if #got == 0 then bad = id end
  for _, p in ipairs(got) do
    if not (p.map > 1400 and #p.pieces > 0) then bad = id end
    for _, piece in ipairs(p.pieces) do
      pts = pts + #piece / 2
      if #piece < 4 or #piece % 2 ~= 0 then bad = id end
      for _, v in ipairs(piece) do if type(v) ~= "number" or v < -60 or v > 160 then bad = id end end
    end
  end
end
check("données : des centaines de monstres qui patrouillent, chaque ronde se lit", n > 500 and bad == nil and pts > 5000, tostring(bad) .. " / " .. n)
local dev = ns.MobPaths(6498)
check("Diablosaure : trois individus, chacun sa ronde au cratère d'Un'Goro", #dev == 3 and dev[1].map == 1449 and dev[1].npc == 6498, #dev)
check("Garde de pierre : plusieurs rondes", #ns.MobPaths(6560) >= 3 and ns.MobHasPath(6560), #ns.MobPaths(6560))
check("plusieurs numéros : les rondes s'ajoutent", #ns.MobPaths({ 6498, 6560 }) == #dev + #ns.MobPaths(6560))
check("monstre qui ne patrouille pas, numéro inconnu, valeur fausse : rien, pas d'erreur", #ns.MobPaths(3098) == 0 and not ns.MobHasPath(-1) and #ns.MobPaths("x") == 0 and not ns.MobHasPath(nil) and #ns.MobPaths({ "a", false }) == 0)
-- (un tronçon parcouru à l'aller et au retour n'est noté qu'une fois)
local dup = 0
for _, p in ipairs(dev) do
  local seen = {}
  for _, piece in ipairs(p.pieces) do
    for i = 1, #piece - 3, 2 do
      local a, b = piece[i] .. "," .. piece[i + 1], piece[i + 2] .. "," .. piece[i + 3]
      local k = a < b and a .. "|" .. b or b .. "|" .. a
      if seen[k] then dup = dup + 1 end
      seen[k] = true
    end
  end
end
check("aller-retour : chaque tronçon une seule fois", dup == 0, dup)

-- 2) rien n'est tracé tant qu'on n'a rien choisi
WorldMapFrame:Show(); RunTimers()
check("au départ : rien de tracé, aucun calque créé", ns.PathCount() == 0 and #ns._PathLines == 0 and not ns.PathShown("a"))

-- 3) tracer, effacer
local now, map = ns.PathToggle("a", { 6498 }, "Diablosaure")
check("un clic : la ronde est tracée, sa carte est rendue", now == true and map == 1449 and ns.PathShown("a") and ns.PathCount() == 1)
local segs = 0
for _, p in ipairs(dev) do for _, piece in ipairs(p.pieces) do segs = segs + #piece / 2 - 1 end end
check("… un trait par tronçon", shownLines() == segs and segs > 20, shownLines() .. " / " .. segs)
local l1 = ns._PathLines[1]
check("… placé selon la carte", math.abs(l1.from[1] - dev[1].pieces[1][1] / 100) < 1e-9 and math.abs(l1.from[2] - dev[1].pieces[1][2] / 100) < 1e-9)
local cols = {}
for _, l in ipairs(ns._PathLines) do if l._shown then cols[l.col] = true end end
check("… une couleur par individu", cols[1] and cols[2] and cols[3] and not cols[4])
check("… son nom au départ de chaque ronde", shownTags() == 3 and ns._PathTags[1].label == "Diablosaure" and ns._PathTags[3].label == "Diablosaure", shownTags())
ns.PathToggle("b", 6560, "Garde de pierre")
check("un second monstre s'ajoute, avec son nom sur chacune de ses rondes", ns.PathCount() == 2 and shownLines() > segs and shownTags() == 3 + #ns.MobPaths(6560), shownTags())
MAP = 1411; WorldMapFrame:OnMapChanged()
check("autre carte du jeu : rien de tracé", shownLines() == 0 and shownTags() == 0)
MAP = 1449; WorldMapFrame:OnMapChanged()
check("retour sur sa carte : retracé", shownLines() > segs)
now = ns.PathToggle("b", 6560, "Garde de pierre")
check("second clic : effacée, l'autre reste", now == false and not ns.PathShown("b") and shownLines() == segs)
check("monstre sans ronde : rien ne s'allume", ns.PathToggle("c", 3098, "Sanglier") == false and ns.PathCount() == 1)
WorldMapFrame:Hide(); ns._PathDraw()
check("carte fermée : rien", shownLines() == 0)
WorldMapFrame:Show(); ns._PathDraw()

-- 4) carte d'OpenMap : chaque point converti vers sa carte, au-dessus de son dessin
do
  OpenMapAPI = {
    IsStitched = function() return true end,
    WorldFromMap = function(m, x, y) if m == 1449 then return x / 2, y / 2 end end,
    MapFromWorld = function(m, u, v) return u + 1, v - 0.25 end,
    ArtTopLevel = function() return 5000 end,
    RegisterCallback = function() end,
  }
  MAP = 99999; ns._PathDraw()
  check("carte d'OpenMap : la ronde est tracée", shownLines() == segs, shownLines())
  check("… à la place convertie", math.abs(ns._PathLines[1].from[1] - (dev[1].pieces[1][1] / 200 + 1)) < 1e-9)
  OpenMapAPI.WorldFromMap = function() error("changé") end
  check("interface d'OpenMap qui échoue : rien, pas d'erreur", pcall(ns._PathDraw) and shownLines() == 0)
  OpenMapAPI = nil
  MAP = 1449; ns._PathDraw()
end

-- 5) ouvrir la carte après un clic : demandé au jeu, jamais en combat
check("carte ouverte sur la zone de la ronde", ns.PathOpenMap(1449) == true and ASKED == 1449)
COMBAT = true; ASKED = nil
check("en combat : la carte n'est pas touchée", ns.PathOpenMap(1449) == false and ASKED == nil)
COMBAT = false
check("carte inconnue : rien", ns.PathOpenMap(nil) == false)

-- 6) la page « Monstres à marquer » : la mention dans la liste, la ligne chez un monstre choisi
ns.PathClear()
check("tout effacer", ns.PathCount() == 0 and shownLines() == 0)
ns:ShowHub("skull"); RunTimers()
local hub = WFOHubFrame
local function find(k) for _, d in ipairs(hub.list or {}) do if d.key == k then return d end end end
local row, plain = find("skullmob:Diablosaure"), find("skullmob:Limon gluant")
check("liste de la zone : « patrouille » sur ceux qui en ont une, pas sur les autres", row and row.sub:find("patrouille", 1, true) and plain and not plain.sub:find("patrouille", 1, true), row and row.sub)
row.onClick(); RunTimers()
local chosen = find("skull:1449:Diablosaure")
check("monstre choisi : dans ta liste", chosen ~= nil)
check("… replié : pas encore de ligne de ronde", find("skullpath:1449:Diablosaure") == nil)
chosen.onClick(); RunTimers()
local pr = find("skullpath:1449:Diablosaure")
check("… ouvert : « Voir sa ronde sur la carte »", pr and pr.title == "Voir sa ronde sur la carte", pr and pr.title)
ASKED = nil
pr.onClick(); RunTimers()
check("un clic : tracée, la carte s'ouvre sur sa zone", ns.PathShown("skull:Diablosaure") and ASKED == 1449 and shownLines() == segs, shownLines())
pr = find("skullpath:1449:Diablosaure")
check("… la ligne propose de l'effacer", pr and pr.title == "Effacer sa ronde de la carte")
pr.onClick(); RunTimers()
check("second clic : effacée", not ns.PathShown("skull:Diablosaure") and shownLines() == 0)
ns.SkullAdd("Limon gluant", 1449, "zone"); ns:ShowHub("skull"); RunTimers()
find("skull:1449:Limon gluant").onClick(); RunTimers()
check("monstre choisi qui ne patrouille pas : pas de ligne de ronde", find("skullpath:1449:Limon gluant") == nil and find("skulldel:1449:Limon gluant") ~= nil)

-- 7) en anglais
ns.LANG = "en"
ns:ShowHub("skull"); RunTimers()
local en = true
for _, d in ipairs(hub.list or {}) do
  for _, t in ipairs({ d.title, d.sub }) do if type(t) == "string" and (t:find("sa ronde", 1, true) or t:find("patrouille", 1, true)) then en = false end end
end
check("anglais : aucune phrase française sur les rondes", en, (function() for _, d in ipairs(hub.list or {}) do for _, t in ipairs({ d.title, d.sub }) do if type(t) == "string" and (t:find("sa ronde", 1, true) or t:find("patrouille", 1, true)) then return t end end end end)())
print(fails == 0 and "TRAJETS OK" or (fails .. " ÉCHEC(S)")); os.exit(fails == 0 and 0 or 1)
