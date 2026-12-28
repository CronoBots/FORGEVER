-- Bancs de poissons sur la carte (24/12/2026, module Rares) : points des données, banc pêché appris tout seul, option
-- coupée au départ.
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 25, faction = "Horde", name = "Drakotan" }
local fails = 0
local function check(label, ok, why) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why ~= nil) and (" · " .. tostring(why)) or "")); if not ok then fails = fails + 1 end end
IsInInstance = function() return false end
local here = { map = 1413, x = 0.30, y = 0.60 }
C_Map.GetBestMapForUnit = function() return here.map end
C_Map.GetPlayerMapPosition = function() return here.x and { x = here.x, y = here.y } or nil end
C_Map.GetMapInfo = function(m) return { name = "Carte " .. m } end
local child = CreateFrame("Frame"); child.GetWidth = function() return 1000 end; child.GetHeight = function() return 700 end
WorldMapFrame = CreateFrame("Frame"); WorldMapFrame.ScrollContainer = { Child = child }
local shownMap = 1413
WorldMapFrame.GetMapID = function() return shownMap end; WorldMapFrame.OnMapChanged = function() end; WorldMapFrame.GetCanvasScale = function() return 1 end
WorldMapFrame:Show()
hooksecurefunc = hooksecurefunc or function(t, k, f) local o = t[k]; t[k] = function(...) o(...); f(...) end end
local ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); FireEvent("PLAYER_ENTERING_WORLD"); RunTimers()

-- Les données
check("données chargées", type(ns.FISH_POOLS) == "table" and type(ns.FISH_POOL_KINDS) == "table" and type(ns.FISH_POOL_IDS) == "table")
local nk = #ns.FISH_POOL_KINDS
local bad, pts = 0, 0
for map, s in pairs(ns.FISH_POOLS) do
  for k, list in s:gmatch("(%d+):([^|]+)") do
    if tonumber(k) < 1 or tonumber(k) > nk then bad = bad + 1 end
    for x, y in list:gmatch("([%d.]+),([%d.]+)") do
      pts = pts + 1
      if tonumber(x) <= 0 or tonumber(x) >= 100 or tonumber(y) <= 0 or tonumber(y) >= 100 then bad = bad + 1 end
    end
  end
end
check("chaque point est sur sa carte, d'une sorte connue", bad == 0 and pts > 90, pts .. " / " .. bad)
bad = 0
for id, k in pairs(ns.FISH_POOL_IDS) do if not ns.FISH_POOL_KINDS[k] then bad = bad + 1 end end
check("chaque numéro d'objet mène à une sorte", bad == 0)
local deviate
for k, d in ipairs(ns.FISH_POOL_KINDS) do if d[1] == "School of Deviate Fish" then deviate = k end end
check("banc de poissons déviants : son poisson (6522) en tête", deviate and ns.FishPoolKind(deviate).loot[1].id == 6522 and ns.FishPoolKind(deviate).loot[1].pct > 50)
check("sorte inconnue : rien", ns.FishPoolKind(999) == nil)
-- (audit du 24/12/2026) aucun objet d'essai : pas d'herbe en tête du butin d'un banc (le « banc » de pacifique)
local herb = false
for k = 1, nk do local l = ns.FishPoolKind(k).loot[1]; if l and l.id == 2447 then herb = true end end
check("aucun banc ne donne du pacifique", not herb)
local trunks = 0
for k, d in ipairs(ns.FISH_POOL_KINDS) do if d[1] == "Floating Wreckage" then local n = 0; for _, pct in d[2]:gmatch("(%d+):(%d+)") do if tonumber(pct) > 0 then n = n + 1 end end; trunks = math.max(trunks, n) end end
check("épaves : chaque sorte a son propre coffre, pas trois à la fois", trunks == 1, trunks)

-- Coupé au départ
check("option coupée au départ : ni écoute ni point", not ns:ConfortOn("fishPools") and ns._FishOn() == false and #ns._FishDots() == 0)
local base = #ns.FishPools(1413)
check("les Tarides ont des bancs", base > 8, base)
check("carte sans banc : liste vide", #ns.FishPools(1) == 0)
-- Pêcher option coupée : rien n'est noté
local objId
for id, k in pairs(ns.FISH_POOL_IDS) do if k == deviate then objId = id end end
local LOOT = { "GameObject-0-1-2-3-" .. objId .. "-00AABB" }
GetNumLootItems = function() return #LOOT end
GetLootSourceInfo = function(i) return LOOT[i] end
ns._FishLooted()
check("option coupée : rien d'appris", ns.db.fishSeen == nil)

-- Allumée : les points, puis un banc pêché ailleurs s'ajoute
ns:SetConfort("fishPools", true); RunTimers()
check("allumée : écoute et points sur la carte", ns._FishOn() == true and #ns._FishDots() == base, #ns._FishDots())
for _, d in ipairs(ns._FishDots()) do d._scripts.OnEnter(d) end
do -- (28/12/2026 : une icône de poisson dans chaque point)
  local all = true
  for _, d in ipairs(ns._FishDots()) do all = all and d.kind == "icon" and d.icon._shown and d.ring._shown and not d.core._shown end
  check("chaque banc : une icône dans un anneau, plus de simple point", all and base > 0)
end
FireEvent("LOOT_OPENED")
local seen = ns.db.fishSeen and ns.db.fishSeen[1413]
check("banc pêché : noté là où tu es", seen and #seen == 1 and seen[1].k == deviate and seen[1].x == 30 and seen[1].y == 60 and seen[1].n == 1, seen and #seen)
check("un point de plus sur la carte", #ns._FishDots() == base + 1 and #ns.FishPools(1413) == base + 1, #ns._FishDots())
FireEvent("LOOT_OPENED")
check("même butin rouvert : pas compté deux fois", seen[1].n == 1)
LOOT = { "GameObject-0-1-2-3-" .. objId .. "-00AACC" }
here.x = 0.305
FireEvent("LOOT_OPENED")
check("même banc repêché tout près : une fois de plus, pas un nouveau point", #seen == 1 and seen[1].n == 2)
-- Pêcher sur un point des données : le point n'est pas doublé
local first
for _, p in ipairs(ns.FishPools(1413)) do if p.kind == deviate and not p.seen then first = first or p end end
LOOT = { "GameObject-0-1-2-3-" .. objId .. "-00AADD" }
here.x, here.y = first.x / 100, first.y / 100
FireEvent("LOOT_OPENED")
check("pêché sur un banc connu : il devient le tien, sans doublon", #seen == 2 and #ns.FishPools(1413) == base + 1, #ns.FishPools(1413))
local mine = 0
for _, p in ipairs(ns.FishPools(1413)) do if p.seen then mine = mine + 1 end end
check("deux bancs à toi", mine == 2)
-- Ce qui n'est pas un banc, ou sans position : rien
LOOT = { "Creature-0-1-2-3-3295-00AAEE", "GameObject-0-1-2-3-35591-00AAFF", nil }
GetNumLootItems = function() return 3 end
FireEvent("LOOT_OPENED")
check("butin d'un monstre ou d'eau libre : rien de noté", #seen == 2)
LOOT = { "GameObject-0-1-2-3-" .. objId .. "-00BB00" }
GetNumLootItems = function() return 1 end
here.x = nil
FireEvent("LOOT_OPENED")
check("position inconnue : rien de noté", #seen == 2)
check("note illisible : refusée", ns.FishPoolNote(999, 1413, 1, 1) == nil and ns.FishPoolNote(deviate, nil, 1, 1) == nil and ns.FishPoolNote(deviate, 1413, "x", 1) == nil)
-- Sauvegarde abîmée : ignorée
ns.db.fishSeen[1413][3] = "n'importe quoi"; ns.db.fishSeen[1413][4] = { k = 999, x = 1, y = 1 }
check("lignes abîmées : ignorées", #ns.FishPools(1413) == base + 1)
ns.db.fishSeen[1413][3], ns.db.fishSeen[1413][4] = nil, nil
-- Borne
for i = 1, 230 do ns.FishPoolNote(deviate, 1440, (i % 20) * 4 + 2, math.floor(i / 20) * 4 + 2) end
check("au plus 200 bancs retenus par carte", #ns.db.fishSeen[1440] == 200, #ns.db.fishSeen[1440])
-- Autre carte affichée, puis option coupée
shownMap = 1447
WorldMapFrame.OnMapChanged()
check("autre carte : ses bancs à elle", #ns._FishDots() == #ns.FishPools(1447) and #ns._FishDots() > 0, #ns._FishDots())
ns:SetConfort("fishPools", false); RunTimers()
check("coupée : plus un point, plus d'écoute", #ns._FishDots() == 0 and ns._FishOn() == false)
if fails > 0 then print("ÉCHEC : " .. fails) os.exit(1) end
print("BANCS OK")
