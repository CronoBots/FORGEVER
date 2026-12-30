-- Rares sur la carte (28/12/2026) : un seul portrait par rare, un endroit partagé par plusieurs rares en un seul point qui
-- les nomme tous, la ronde d'un rare qui patrouille tracée au survol, et les mêmes repères sur la minicarte (réglage).
dofile("tools/test/wowmock.lua")
PLAYER = { class = "WARRIOR", level = 40, faction = "Horde", name = "Drakotan" }
local fails = 0
local function check(label, ok, why) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why ~= nil) and (" · " .. tostring(why)) or "")); if not ok then fails = fails + 1 end end
IsInInstance = function() return false end
local PX, PY, RADIUS = 0.5, 0.5, 200
C_Map.GetBestMapForUnit = function() return 1413 end
C_Map.GetPlayerMapPosition = function() return { x = PX, y = PY } end
C_Map.GetMapInfo = function(m) return { name = "Carte " .. m } end
C_Map.GetWorldPosFromMapPos = function(_, p) return 1, { x = 3333 - p.y * 3333, y = 5000 - p.x * 5000 } end
CreateVector2D = function(x, y) return { x = x, y = y } end
UnitPosition = function() return 3333 - PY * 3333, 5000 - PX * 5000, 0, 1 end
C_Minimap = { GetViewRadius = function() return RADIUS end }
GetPlayerFacing = function() return 0 end
Minimap = CreateFrame("Frame"); Minimap.GetWidth = function() return 140 end
local child = CreateFrame("Frame"); child.GetWidth = function() return 1000 end; child.GetHeight = function() return 700 end
WorldMapFrame = CreateFrame("Frame"); WorldMapFrame.ScrollContainer = { Child = child }
WorldMapFrame.GetMapID = function() return 1413 end; WorldMapFrame.OnMapChanged = function() end; WorldMapFrame.GetCanvasScale = function() return 1 end
WorldMapFrame:Show()
hooksecurefunc = hooksecurefunc or function(t, k, f) local o = t[k]; t[k] = function(...) o(...); f(...) end end
local ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); FireEvent("PLAYER_ENTERING_WORLD"); RunTimers()

-- Quatre rares d'essai : A et B se partagent leurs trois endroits, C n'en a qu'un, D en a deux et patrouille
ns.RARES = {
  [900001] = { "Alpha", "Alpha", 30, 30, "", 101, "3600:7200", "1413:10,10;20,20;30,30", "" },
  [900002] = { "Beta", "Bêta", 31, 31, "", 102, "3600:7200", "1413:10,10;20,20;30,30", "" },
  [900003] = { "Gamma", "Gamma", 32, 32, "", 103, "3600:7200", "1413:50,50", "" },
  [900004] = { "Delta", "Delta", 33, 33, "", 104, "3600:7200", "1413:60,60;70,70", "" },
}
ns.RARE_CHESTS = {}
ns.MOB_PATHS = ns.MOB_PATHS or {}
ns.MOB_PATHS[900004] = "1413:60,60,65,62,70,70"
ns._RareReload()
ns:SetConfort("rareDots", true); RunTimers()
local function dots() return ns._RareDots() end
local function at(x, y) for _, d in ipairs(dots()) do if d._points and false then end end end
local faces, minors = {}, {}
for _, d in ipairs(dots()) do if d.data.minor then minors[#minors + 1] = d else faces[d.data.r.id] = (faces[d.data.r.id] or 0) + 1; faces[#faces + 1] = d end end
check("six endroits, six points : jamais deux points au même endroit", #dots() == 6, #dots())
check("un portrait par rare, même quand deux rares ont les mêmes endroits", faces[900001] == 1 and faces[900002] == 1 and faces[900003] == 1 and faces[900004] == 1 and #faces == 4)
check("deux petits points : le troisième endroit partagé, le second de Delta", #minors == 2, #minors)
local shared, lone
for _, d in ipairs(minors) do if #d.data.rs == 2 then shared = d else lone = d end end
check("l'endroit partagé nomme les deux rares", shared ~= nil and lone ~= nil and lone.data.r.id == 900004)
-- Son infobulle
local lines = {}
local add0 = GameTooltip.AddLine
GameTooltip.AddLine = function(self, t, ...) lines[#lines + 1] = tostring(t); if add0 then return add0(self, t, ...) end end
shared._scripts.OnEnter(shared)
local txt = table.concat(lines, "\n")
check("… « L'un de ces rares peut apparaître ici », avec Alpha et Bêta", txt:find("L'un de ces rares", 1, true) and txt:find("Alpha", 1, true) and txt:find("Bêta", 1, true), txt)
local grown = 0
for _, d in ipairs(dots()) do if d.boost > 1 then grown = grown + 1 end end
check("… au survol, tout ce qui va avec grossit : lui et les deux portraits", grown == 3, grown)
shared._scripts.OnLeave(shared)
grown = 0; for _, d in ipairs(dots()) do if d.boost > 1 then grown = grown + 1 end end
check("… et tout revient", grown == 0)
-- Portrait d'un rare qui partage un endroit : « Aussi possible ici »
local fa; for _, d in ipairs(faces) do if d.data.r.id == 900001 then fa = d end end
lines = {}; fa._scripts.OnEnter(fa); txt = table.concat(lines, "\n"); fa._scripts.OnLeave(fa)
check("portrait à un endroit partagé : « Aussi possible ici : Bêta »", txt:find("Aussi possible ici", 1, true) and txt:find("Bêta", 1, true), txt)
-- Rare qui patrouille : sa ronde au survol
local fd, fc; for _, d in ipairs(faces) do if d.data.r.id == 900004 then fd = d elseif d.data.r.id == 900003 then fc = d end end
check("Delta patrouille, Gamma non", fd.data.walks == true and fc.data.walks == false)
if ns.PathToggle then
  lines = {}; fd._scripts.OnEnter(fd); txt = table.concat(lines, "\n")
  check("survol de Delta : sa ronde est tracée, et l'infobulle le dit", ns._RareHoverPath() ~= nil and ns.PathCount() == 1 and txt:find("patrouille", 1, true) ~= nil, txt)
  -- (30/12/2026, « le nom du rare marqué 2 fois ? ») l'infobulle le nomme déjà : pas d'étiquette sur la ronde du survol
  local tagged = 0
  for _, t in ipairs(ns._PathTags or {}) do if t:IsShown() and t.label then tagged = tagged + 1 end end
  check("… sans son nom écrit une deuxième fois sur la carte", tagged == 0 and txt:find(fd.data.r.name, 1, true) ~= nil, tagged)
  fd._scripts.OnLeave(fd)
  check("la souris s'en va : la ronde s'efface", ns._RareHoverPath() == nil and ns.PathCount() == 0)
  -- (30/12/2026, « plus rien sur la carte ? ») chaque dessin laisse sa trace dans la sauvegarde
  do
    local p
    for _, x in pairs(ns.db.mapProbe or {}) do if type(x) == "table" and x.n then p = x end end
    check("le dessin des points est noté : carte, nombre de points, zones", p ~= nil and type(p.map) == "number" and p.n >= 1 and type(p.zones) == "table" and p.err == nil, p and p.n)
  end
  ns.PathToggle("rare:900004", 900004, "Delta")
  fd._scripts.OnEnter(fd); fd._scripts.OnLeave(fd)
  check("ronde déjà tracée depuis sa fiche : le survol n'y touche pas", ns.PathShown("rare:900004") and ns.PathCount() == 1)
  ns.PathClear()
  fc._scripts.OnEnter(fc)
  check("survol d'un rare qui ne patrouille pas : rien de tracé", ns._RareHoverPath() == nil and ns.PathCount() == 0)
  fc._scripts.OnLeave(fc)
else check("module Monstres chargé", false) end
GameTooltip.AddLine = add0

-- Déjà tué : terni, plus petit
ns.ConfortChar().rareKills = { [900003] = { n = 1, t = 1 } }
WorldMapFrame:OnMapChanged()
for _, d in ipairs(dots()) do if d.data.r.id == 900003 then fc = d end end
check("Gamma déjà tué : portrait plus petit", fc.size == 19, fc.size)

-- Minicarte : coupée au départ
check("minicarte : réglage coupé au départ, aucun point", not ns:ConfortOn("rareMini") and ns._RareMini() == nil)
ns:SetConfort("rareMini", true); RunTimers()
local m = ns._RareMini()
m:Tick()
check("allumé, tu es sur Gamma : son portrait au centre de la minicarte", #m:Shown() == 1 and m:Shown()[1].data.r.id == 900003, #m:Shown())
RADIUS = 1500; m:Tick()
local ids = {}
for _, d in ipairs(m:Shown()) do ids[d.data.r.id] = (ids[d.data.r.id] or 0) + 1 end
check("vue plus large : Delta et son second endroit s'ajoutent", ids[900004] == 2 and ids[900003] == 1, #m:Shown())
local big, small
for _, d in ipairs(m:Shown()) do if d.data.r.id == 900004 then if d.data.minor then small = d else big = d end end end
check("… plus petits que sur la carte, le portrait reste le plus grand", big.size < 25 and small.size < big.size and small.size >= 5, big.size)
IsInInstance = function() return true end; m:Tick()
check("en donjon : rien", #m:Shown() == 0)
IsInInstance = function() return false end; m:Tick()
ns:SetConfort("rareMini", false); RunTimers()
check("coupé : plus un point", #m:Shown() == 0)
ns:SetConfort("rareMini", true); ns:SetConfort("rareDots", false); RunTimers()
check("rares coupés sur la carte : rien non plus sur la minicarte", #m:Shown() == 0, #m:Shown())
-- Allègement du 29/12/2026 : dans une zone sans rare, la position n'est plus lue vingt fois par seconde
do
  ns:SetConfort("rareDots", true); RunTimers()
  local reads, up = 0, UnitPosition
  UnitPosition = function(...) reads = reads + 1; return up(...) end
  m:Tick(); reads = 0
  PX = PX + 0.001; m:Step()
  check("zone avec des rares : la position est lue à chaque pas", reads == 1 and #m:Shown() > 0, reads)
  local best = C_Map.GetBestMapForUnit
  C_Map.GetBestMapForUnit = function() return 99999 end
  m:Tick(); reads = 0
  for _ = 1, 20 do m:Step() end
  check("zone sans rare : vingt pas, aucune lecture, aucun point", reads == 0 and #m:Shown() == 0, reads)
  C_Map.GetBestMapForUnit = best
  m:Tick(); reads = 0
  PX = PX + 0.001; m:Step()
  check("de retour dans la zone : les points reviennent et suivent", reads == 1 and #m:Shown() > 0, reads)
  UnitPosition = up
end
if fails > 0 then error(fails .. " échec(s)") end
print("RARES CARTE OK")
