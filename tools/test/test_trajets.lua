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
-- (27/12/2026 : la ronde se trace sans ajouter le monstre à la macro)
check("monstre qui patrouille, pas encore choisi : « Ronde ou ajout » ; un autre : « Ajouter »", row.right == "Ronde ou ajout" and plain.right == "Ajouter", row.right)
row.onClick(); RunTimers()
local seeIt, addIt = find("skullpath:mob:Diablosaure"), find("skulladd:mob:Diablosaure")
check("un clic l'ouvre sur deux choix, sans l'ajouter", seeIt and addIt and seeIt.title == "Voir sa ronde sur la carte" and addIt.title == "Ajouter à ma liste" and not ns.SkullHas("Diablosaure", 1449))
seeIt.onClick(); RunTimers()
check("« Voir sa ronde » : tracée, toujours pas dans la macro", ns.PathShown("skull:Diablosaure") and not ns.SkullHas("Diablosaure", 1449)
  and find("skullmob:Diablosaure").right == "Ronde tracée" and find("skullpath:mob:Diablosaure").title == "Effacer sa ronde de la carte")
find("skullpath:mob:Diablosaure").onClick(); RunTimers()
check("… un second clic l'efface", not ns.PathShown("skull:Diablosaure") and find("skullmob:Diablosaure").right == "Ronde ou ajout")
find("skullmob:Diablosaure").onClick(); RunTimers()
check("… un clic sur le monstre le referme", find("skullpath:mob:Diablosaure") == nil and find("skulladd:mob:Diablosaure") == nil)
find("skullmob:Diablosaure").onClick(); RunTimers()
find("skulladd:mob:Diablosaure").onClick(); RunTimers()
local chosen = find("skull:1449:Diablosaure")
check("« Ajouter à ma liste » : dans ta liste, plus proposé", chosen ~= nil and ns.SkullHas("Diablosaure", 1449) and find("skullmob:Diablosaure") == nil)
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
-- 8) la minicarte (26/12/2026 : « j'aimerais voir ces parcours sur la minimap aussi »)
ns.LANG = "fr"
ns.PathClear()
local M = ns._PathMini
local function miniShown() local n = 0 for _, l in ipairs(M.lines) do if l._shown then n = n + 1 end end return n end
local PX, PY, RADIUS, SHAPE, INSIDE = 0.347, 0.238, 200, "ROUND", false
CreateVector2D = function(x, y) return { x = x, y = y } end
C_Map.GetWorldPosFromMapPos = function(_, p) return 1, { x = 3333 - p.y * 3333, y = 5000 - p.x * 5000 } end
UnitPosition = function() return 3333 - PY * 3333, 5000 - PX * 5000, 0, 1 end
C_Minimap = { GetViewRadius = function() return RADIUS end }
GetMinimapShape = function() return SHAPE end
IsInInstance = function() return INSIDE end
Minimap.GetWidth = function() return 140 end
getmetatable(Minimap).CreateLine = function() return CreateFrame("Frame") end
check("minicarte : rien tant qu'aucune ronde n'est tracée", miniShown() == 0)
ns.PathToggle("d", 6498, "Diablosaure"); M.tick()
local near = miniShown()
check("ronde tracée, toi tout près : des traits sur la minicarte", near > 0 and near < segs + 40, near)
local okIn = true
for _, l in ipairs(M.lines) do
  if l._shown then for _, p in ipairs({ l.from, l.to }) do if p[1] * p[1] + p[2] * p[2] > 70 * 70 + 0.01 then okIn = false end end end
end
check("… aucun trait ne dépasse le bord rond", okIn)
RADIUS = 5000; M.tick()
check("vue très large : plus de traits visibles", miniShown() > near, miniShown())
RADIUS = 200; SHAPE = "SQUARE"; M.tick()
local okSq = miniShown() >= near
for _, l in ipairs(M.lines) do
  if l._shown then for _, p in ipairs({ l.from, l.to }) do if math.abs(p[1]) > 70.01 or math.abs(p[2]) > 70.01 then okSq = false end end end
end
check("minicarte carrée : coupé au carré, au moins autant de traits", okSq, miniShown())
SHAPE = "ROUND"
PX, PY = 0.9, 0.9; M.tick()
check("toi loin de la ronde : rien", miniShown() == 0, miniShown())
PX, PY = 0.347, 0.238; MAPHERE = 1413
C_Map.GetBestMapForUnit = function() return MAPHERE end; M.tick()
check("dans une autre zone : rien", miniShown() == 0)
MAPHERE = 1449; INSIDE = true; M.tick()
check("en donjon : rien", miniShown() == 0)
INSIDE = false; M.tick()
check("de retour : les traits reviennent", miniShown() == near, miniShown())
C_Minimap.GetViewRadius = function() error("refusé") end
check("jeu qui refuse le rayon : rien, pas d'erreur", pcall(M.tick) and miniShown() == 0)
C_Minimap.GetViewRadius = function() return RADIUS end
ns.PathToggle("d", 6498, "Diablosaure")
check("ronde effacée : la minicarte se vide", miniShown() == 0)
-- (la coupe d'un trait)
local a, b, c, d = M.clip(-10, 0, 10, 0, 5, false)
check("coupe ronde : un trait qui traverse est raccourci aux deux bords", a == -5 and c == 5 and b == 0 and d == 0, a)
check("coupe ronde : un trait dehors disparaît, un trait dedans reste entier", M.clip(6, 6, 9, 9, 5, false) == nil and select(3, M.clip(1, 1, 2, 2, 5, false)) == 2)
a, b, c, d = M.clip(0, -10, 0, 3, 5, true)
check("coupe carrée : raccourci au bord", b == -5 and d == 3, b)
check("coupe carrée : dehors, rien ; point seul dedans, pas d'erreur", M.clip(6, 0, 9, 0, 5, true) == nil and pcall(M.clip, 1, 1, 1, 1, 5, false))
-- (27/12/2026) Un rare qui patrouille : sa ronde aussi sans l'ajouter
do
  local rare, map
  for _, r in ipairs(ns.RareList and ns.RareList() or {}) do
    if not rare and ns.MobHasPath(r.id) and (ns.RareTargetName and ns.RareTargetName(r) or r.name) and r.places[1] then rare, map = r, r.places[1].map end
  end
  if rare then
    C_Map.GetBestMapForUnit = function() return map end
    ns:ShowHub("skull"); RunTimers()
    local rr = find("skullrare:" .. rare.id)
    check("rare qui patrouille : « Ronde ou ajout »", rr and rr.right == "Ronde ou ajout", rr and rr.right)
    if rr then
      rr.onClick(); RunTimers()
      local see = find("skullpath:rare:" .. rare.id)
      check("… il s'ouvre sur sa ronde et l'ajout", see ~= nil and find("skulladd:rare:" .. rare.id) ~= nil)
      if see then
        see.onClick(); RunTimers()
        local tn = ns.RareTargetName and ns.RareTargetName(rare) or rare.name
        check("… ronde tracée sans l'ajouter", ns.PathShown("skull:" .. tn) and not ns.SkullHas(tn, map) and find("skullrare:" .. rare.id).right == "Ronde tracée")
        find("skullpath:rare:" .. rare.id).onClick(); RunTimers()
      end
    end
  else
    check("un rare qui patrouille existe dans les données", false)
  end
end

-- Allègement du 29/12/2026 : les traits de la minicarte gardent leurs deux tables d'un pas à l'autre (rien de créé
-- pendant que tu marches), et sans ronde tracée la position n'est plus lue
do
  local M2 = ns._PathMini
  local function firstShown() M2.tick(); for _, l in ipairs(M2.lines) do if l._shown then return l end end end
  INSIDE, SHAPE, PX, PY = false, "ROUND", 0.347, 0.238
  C_Map.GetBestMapForUnit = function() return 1449 end
  ns.PathToggle("d", 6498, "Diablosaure")
  local first = firstShown()
  check("une ronde tracée près de toi : des traits sur la minicarte", first ~= nil)
  if first then
    local from, to = rawget(first, "from"), rawget(first, "to")
    PX = PX + 0.0005; M2.step()
    check("un pas plus loin : les mêmes tables resservent", rawget(first, "from") == from and rawget(first, "to") == to)
  end
  local reads, up = 0, UnitPosition
  UnitPosition = function(...) reads = reads + 1; return up(...) end
  M2.step()
  check("ronde tracée : la position est lue", reads == 1, reads)
  local best = C_Map.GetBestMapForUnit
  C_Map.GetBestMapForUnit = function() return 99999 end
  M2.tick(); reads = 0
  for _ = 1, 20 do M2.step() end
  local shown = 0
  for _, l in ipairs(M2.lines) do if l._shown then shown = shown + 1 end end
  check("zone sans ronde : vingt pas, aucune lecture, aucun trait", reads == 0 and shown == 0, reads .. " / " .. shown)
  C_Map.GetBestMapForUnit = best
  UnitPosition = up
end

print(fails == 0 and "TRAJETS OK" or (fails .. " ÉCHEC(S)")); os.exit(fails == 0 and 0 or 1)
