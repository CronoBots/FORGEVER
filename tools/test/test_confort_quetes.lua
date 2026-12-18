-- Confort, quêtes et exploration (ConfortQuetes.lua, ConfortExploration.lua) : carte du monde, infobulle des PNJ, barres
-- de nom, étincelles, expérience des quêtes terminées, pièce d'or, partage en donjon, zones pas explorées, niveaux.
-- Chaque option fait ce qu'elle dit, coupée ne fait rien, et les valeurs secrètes du jeu ne font jamais d'erreur.
SECRET = {}
function issecretvalue(v) return v == SECRET end
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 5, faction = "Horde", name = "Drakotan" }
NOW = 1000
function GetTime() return NOW end
function UnitClass(u) if u == "party1" then return "Mage", "MAGE", 8 end return "Chasseur", "HUNTER", 3 end
function UnitRace() return "Orc", "Orc", 2 end
COMBAT, INSTANCE = false, false
InCombatLockdown = function() return COMBAT end
IsInInstance = function() return INSTANCE, INSTANCE and "party" or "none" end
local CVARS = { outlineModeShowLootEffectWhenDisabled = "0", mapFade = "1" }
C_CVar = { GetCVar = function(n) return CVARS[n] end, GetCVarBool = function(n) return CVARS[n] == "1" end, SetCVar = function(n, v) CVARS[n] = tostring(v) return true end }
hooksecurefunc = function(a, b, c)
  if type(a) == "string" then local old = _G[a]; _G[a] = function(...) local r = old(...); b(...); return r end
  else local old = a[b]; a[b] = function(...) local r = old(...); c(...); return r end end
end
Enum.UIMapType = { World = 1, Continent = 2, Zone = 3, Dungeon = 4 }
Enum.TooltipDataLineType = { QuestObjective = 8, QuestTitle = 17, QuestPlayer = 18 }

-- Cadre dont les tailles et l'état sont connus du test
local function cadre(w, h)
  local f = CreateFrame("Frame")
  f.GetWidth = function() return w or 10 end
  f.GetHeight = function() return h or 10 end
  f.GetFrameLevel = function() return 1 end
  f.GetAlpha = function(s) return rawget(s, "_alpha") or 1 end
  f.SetAlpha = function(s, a) rawset(s, "_alpha", a) end
  f.IsMouseOver = function(s) return rawget(s, "_mouse") or false end
  f.IsVisible = function(s) return s._shown end
  return f
end

-- Carte du monde
local MAP = 1411
local canvas = cadre(1000, 500)
canvas.CreateLine = function() return CreateFrame("Frame") end
WorldMapFrame = cadre(1000, 600)
WorldMapFrame.ScrollContainer = cadre(1000, 500); rawset(WorldMapFrame.ScrollContainer, "_mouse", true)
WorldMapFrame.GetMapID = function() return MAP end
WorldMapFrame.ScrollContainer.Child = canvas
WorldMapFrame.GetChildren = function() end; WorldMapFrame.ScrollContainer.GetChildren = function() end
local ZOOM = 1
WorldMapFrame.GetCanvasScale = function() return ZOOM end
WorldMapFrame.OnMapChanged = function() end
WorldMapFrame.OnCanvasScaleChanged = function() end
local fogPin = cadre(1002, 668); fogPin.RefreshOverlays = function() end; fogPin.GetFrameLevel = function() return 2002 end
local label = cadre(); label.EvaluateLabels = function() end; label.Name = CreateFrame("Frame"); label.Name.GetFont = function() return nil end
WorldMapFrame.dataProviders = { [{ pin = fogPin }] = true, [{ Label = label }] = true }
local INFO = { [1411] = { name = "Durotar", mapType = 3, parentMapID = 1414 }, [1414] = { name = "Kalimdor", mapType = 2 }, [9] = { name = "Une cave", mapType = 5, parentMapID = 1411 } }
local HERE, GAME_LEVELS = 1411, 0
C_Map = { GetAreaInfo = function(id) return "Zone" .. id end, GetMapInfo = function(id) return INFO[id] end, GetBestMapForUnit = function() return HERE end,
  GetMapChildrenInfo = function(id) return id == 1414 and { { mapID = 1411 } } or {} end,
  GetMapRectOnMap = function() return 0.5, 0.7, 0.2, 0.6 end,
  GetMapLevels = function() return GAME_LEVELS, GAME_LEVELS end,
  GetMapArtID = function(id) return id == 1411 and 2169 or nil end,
  GetMapArtLayers = function() return { { tileWidth = 256, tileHeight = 256 } } end }
local EXPLORED = {}
C_MapExplorationInfo = { GetExploredMapTextures = function() return EXPLORED end }

-- Journal de quêtes
local LOG, DONE, OBJ, WATCH, PUSH, ON = {}, {}, {}, {}, {}, {}
C_QuestLog = {
  GetNumQuestLogEntries = function() return #LOG end, GetInfo = function(i) return LOG[i] end,
  IsComplete = function(id) for _, q in ipairs(LOG) do if q.questID == id then return q.fini end end end,
  ReadyForTurnIn = function() return false end, GetTrivialRange = function() return 5 end,
  GetAllCompletedQuestIDs = function() local t = {} for id in pairs(DONE) do t[#t + 1] = id end return t end,
  IsQuestFlaggedCompleted = function(id) return DONE[id] or false end,
  GetTitleForQuestID = function() return nil end, GetQuestObjectives = function(id) return OBJ[id] or {} end,
  GetQuestWatchType = function(id) return WATCH[id] end, IsPushableQuest = function(id) return PUSH[id] or false end,
  IsUnitOnQuest = function(u, id) return ON[id] == nil and false or ON[id] end, SetSelectedQuest = function(id) SELECTED = id end,
}
local function quete(id, fini, titre) LOG[#LOG + 1] = { questID = id, title = titre or ("Quête " .. id), fini = fini, isHeader = false } end
GetQuestDifficultyColor = function() return { r = 1, g = 1, b = 0 } end
local BAG = {}
C_Item.GetItemCount = function(id) return BAG[id] or 0 end

GameTooltip.AddLine = function(s, t) s._lines[#s._lines + 1] = t end
GameTooltip.AddDoubleLine = function(s, a, b) s._lines[#s._lines + 1] = a .. " / " .. b end
GameTooltip.SetOwner = function(s, o) s._owner = o; s._lines = {} end
GameTooltip.IsOwned = function(s, o) return s._owner == o end
GameTooltip._lines = {}

LOADED_ADDONS = { FORGEVER = true }
ns = LoadAddon("FORGEVER")
-- (aides des quêtes coupées pour tout le monde depuis la 3.10.2, Confort.lua : testées telles qu'elles reviendront)
for k in pairs(ns.CONFORT_PAUSED) do ns.CONFORT_PAUSED[k] = nil end
local fails = 0
local function check(label2, ok, why) print((ok and "OK     " or "ÉCHEC  ") .. label2 .. ((not ok and why ~= nil) and (" · " .. tostring(why)) or "")); if not ok then fails = fails + 1 end end
geterrorhandler = function() return function(e) check("aucune erreur", false, e) end end
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
for _, k in ipairs({ "questValue" }) do ns:SetConfort(k, true) end; RunTimers() -- (nouveautés, coupées au départ)

-- Données -----------------------------------------------------------------------------------------------------------
local maps, bad = 0, 0
for id, raw in pairs(ns.CONFORT_QUEST_PINS) do
  maps = maps + 1
  for line in raw:gmatch("[^\n]+") do
    if not (line:match("^![%d.]+,[%d.]+,o?%d+$") or line:match("^%?[%d.]+,[%d.]+,o?%d+,[%d/]+$") or line:match("^~[%d.,;|]+$") or line:match("^%d+|%-?%d+|%d+|%d+|[HA]?|")) then bad = bad + 1; print(id, line) end
  end
end
check("données de la carte lisibles", maps > 40 and bad == 0, bad)

-- Carte du monde ----------------------------------------------------------------------------------------------------
local map = ns._ConfortQuestMap
local function ouvrir() WorldMapFrame:Hide(); WorldMapFrame:Show(); RunTimers() end
local function dirty() FireEvent("QUEST_LOG_UPDATE"); FireEvent("PLAYER_ENTERING_WORLD"); RunTimers() end
local function chez(who)
  for i = 1, map.used do
    local s = map.pins[i].spot
    if s and s.who[who] then return s, s.who[who], map.pins[i] end
  end
end
local function prend(w, id) for _, q in ipairs(w and w.take or {}) do if q.id == id then return true end end return false end
-- (pour le test : « L'aiguillon du scorpide » devient une quête du Gouffre de Ragefeu)
local RF = 2437
ns.INST_QUESTS[RF] = ns.INST_QUESTS[RF] or {}
local fake = (ns.INST_QUESTS[RF][1] or "1|"):gsub("^%d+", "789")
table.insert(ns.INST_QUESTS[RF], fake)
check("carte fermée : rien de dessiné", map.used == 0)
ouvrir()
local s, w, pin = chez("3143")
check("Gornek : une quête à prendre", prend(w, 788), map.used)
-- Ce que valent ses quêtes (Recompenses.lua) : une étoile si l'une vaut le détour, plus pâle si toutes sont peu utiles
do
  local real = ns.QuestValue
  local setA = MockFrame.SetAlpha
  MockFrame.SetAlpha = function(f, a) rawset(f, "_a", a) end
  ns.QuestValue = function(id) return { tier = id == 788 and "top" or "ok", reps = {}, items = 0 } end
  ouvrir(); local _, _, p = chez("3143")
  check("une quête qui vaut le détour : étoile sur le « ! »", p and p.star and p.star:IsShown())
  ns.QuestValue = function() return { tier = "low", reps = {}, items = 0 } end
  ouvrir(); _, _, p = chez("3143")
  check("toutes peu utiles : pas d'étoile, « ! » plus pâle", p and not p.star:IsShown() and rawget(p.tex, "_a") == 0.75, p and rawget(p.tex, "_a"))
  ns:SetConfort("questValue", false); ouvrir(); _, _, p = chez("3143")
  check("option coupée : le « ! » habituel", p and not p.star:IsShown() and rawget(p.tex, "_a") == 1)
  ns:SetConfort("questValue", true); ns.QuestValue = real; MockFrame.SetAlpha = setA
end
local LEVEL
map.holder.SetFrameLevel = function(_, v) LEVEL = v end
ouvrir(); s, w, pin = chez("3143")
check("repères au-dessus des terres explorées et des lieux, sous la guilde", LEVEL == ns.MapPinLevel() + 1 and LEVEL > 2002, LEVEL)
check("préalable pas rendue : quête cachée", not prend(w, 789) and not prend(w, 3087))
check("à sa place sur la carte", s and math.abs(s.x - 0.421) < 1e-6 and math.abs(s.y - 0.683) < 1e-6)
DONE[788] = true; dirty(); ouvrir()
s, w = chez("3143")
check("préalable rendue : la suite apparaît", prend(w, 789) and not prend(w, 788))
check("quête de ta classe et de ta race seulement", prend(w, 3087) and not prend(w, 3088) and not prend(w, 3082))
quete(789, true, "L'aiguillon du scorpide"); dirty(); ouvrir()
s, w, pin = chez("3143")
check("terminée : « ? » chez celui qui l'attend", s and s.turnin and w.give[1] == 789 and not prend(w, 789))

-- Souris : infobulle sans voler le clic à la carte
for i = 1, map.used do local p = map.pins[i]; p.IsMouseOver = function(f) return rawget(f, "_mouse") or false end end
rawset(pin, "_mouse", true); GameTooltip:Hide()
map.holder._scripts.OnUpdate(map.holder, 0.2)
check("infobulle : donneur et quête", GameTooltip._shown and GameTooltip._lines[1] == "Gornek" and GameTooltip._lines[2]:find("L'aiguillon du scorpide", 1, true) ~= nil, GameTooltip._lines[2])
check("quête de donjon : petit blason sur le repère", pin.inst and pin.inst:IsShown())
local all = table.concat(GameTooltip._lines, " | ")
check("quête de donjon : Maj + clic pour ouvrir le donjon", all:find("Maj + clic : ouvrir", 1, true) ~= nil, all)
check("quêtes à prendre : les niveaux où elles rapportent de l'expérience", all:find("%(%d+%-%d+%)") ~= nil, all)
local opened
local realOpen = ns._OpenInstance
ns._OpenInstance = function(zid, tab, q) opened = { zid, tab, q } end
IsShiftKeyDown = function() return false end
map.shiftClick(nil, "LeftButton")
check("clic simple : la carte garde son clic", opened == nil)
IsShiftKeyDown = function() return true end
map.shiftClick(nil, "LeftButton")
check("Maj + clic : la page du donjon, sur cette quête", opened and opened[1] == RF and opened[2] == "quests" and opened[3] == 789, opened and opened[3])
IsShiftKeyDown = function() return false end
ns._OpenInstance = realOpen
rawset(pin, "_mouse", false); map.holder._scripts.OnUpdate(map.holder, 0.2)
check("souris partie : infobulle fermée", not GameTooltip._shown)
-- Repère sans quête de donjon : pas de blason
local plain = 0
for i = 1, map.used do if not map.pins[i].inst:IsShown() then plain = plain + 1 end end
check("autres repères : pas de blason", plain > 0, plain)

-- Réglages
ns:SetConfort("mapQuestGivers", false)
check("« ! » coupés : seulement les « ? »", map.used >= 1 and (function() for i = 1, map.used do if not map.pins[i].spot.turnin then return false end end return true end)())
ns:SetConfort("mapQuestGivers", true); ns:SetConfort("mapQuestTurnins", false)
s, w = chez("3143"); check("« ? » coupés", s and not s.turnin)
ns:SetConfort("mapQuestTurnins", true)
PLAYER.level = 30; dirty(); ouvrir()
local gris = map.used
ns:SetConfort("mapQuestsGrey", true)
s = chez("3143"); check("quêtes grises : montrées si tu le veux", gris < map.used and s ~= nil, gris .. " / " .. map.used)
ns:SetConfort("mapQuestsGrey", false); PLAYER.level = 5; dirty(); ouvrir()

-- Trajets
check("trajet d'un PNJ qui marche", map.nLines > 0, map.nLines)
ns:SetConfort("mapQuestNoRoutes", true); check("trajets cachés", map.nLines == 0 and map.used > 0)
ns:SetConfort("mapQuestNoRoutes", false)

-- Continent
MAP = 1414; WorldMapFrame:OnMapChanged(); RunTimers()
local x, y = map.used > 0 and map.pins[1].spot.x or 0, map.used > 0 and map.pins[1].spot.y or 0
check("continent : repères dans le rectangle de la zone", map.used > 0 and x >= 0.5 and x <= 0.7 and y >= 0.2 and y <= 0.6, x .. " " .. y)
check("continent : sans trajet", map.nLines == 0)
ns:SetConfort("mapQuestsContinent", false); check("continent coupé", map.used == 0)
ns:SetConfort("mapQuestsContinent", true); MAP = 1411; WorldMapFrame:OnMapChanged(); RunTimers()

-- Livres des bibliothécaires
local livre, objet = next(ns.CONFORT_QUEST_BOOKS)
local function montre(id)
  for i = 1, map.used do for _, e in ipairs(map.pins[i].spot.who) do if prend(e, id) then return true end end end
  return false
end
local carte
for m, raw in pairs(ns.CONFORT_QUEST_PINS) do
  for q, it in pairs(ns.CONFORT_QUEST_BOOKS) do
    if raw:find("\n" .. q .. "|", 1, true) and not raw:match("\n" .. q .. "|%d+|%d+|%d+|A") then carte, livre, objet = m, q, it end
  end
end
if carte then
  MAP = carte; PLAYER.level = 60; dirty(); ouvrir()
  local avant = montre(livre)
  BAG[objet] = 1; ouvrir()
  check("livre : quête montrée seulement avec le livre dans les sacs", not avant and montre(livre), livre)
  BAG[objet] = nil; MAP = 1411; PLAYER.level = 5; dirty(); ouvrir()
end
LOADED_ADDONS.Questie = true; ns:SetConfort("mapQuestsGrey", true)
check("Questie installé : nos repères restent", map.used > 0)
LOADED_ADDONS.Questie = nil; ns:SetConfort("mapQuestsGrey", false)
check("sans Questie : pareil", map.used > 0)

-- Infobulle des PNJ -------------------------------------------------------------------------------------------------
local function bulle(data) local t = { _lines = {}, AddLine = function(b, l) b._lines[#b._lines + 1] = l end }; ns._ConfortNpcTip(t, data); return t._lines end
local GORNEK = { guid = "Creature-0-4170-1-12-3143-000012" }
local l = bulle(GORNEK)
local function at(icon) for i, x in ipairs(l) do if x:find(icon, 1, true) then return i end end end
check("infobulle : à rendre puis à prendre", #l >= 2 and at("ActiveQuestIcon") == 1 and (at("AvailableQuestIcon") or 0) > 1, #l)
check("… sous chaque quête, ce qu'elle rapporte (Recompenses.lua)", l[2] and l[2]:find(" XP", 1, true) ~= nil, l[2])
check("nom français de la quête", table.concat(l, "\n"):find("[1] ", 1, true) ~= nil)
HERE = 9; check("dans une cave : la carte de la zone sert", #bulle(GORNEK) == #l); HERE = 1411
check("autre PNJ : rien", #bulle({ guid = "Creature-0-4170-1-12-999999-000012" }) == 0)
check("identité secrète : rien, sans erreur", #bulle({ guid = SECRET }) == 0)
check("joueur : rien", #bulle({ guid = "Player-4170-0012" }) == 0)
ns:SetConfort("npcQuestTip", false); check("option coupée : rien", #bulle(GORNEK) == 0); ns:SetConfort("npcQuestTip", true)

-- Objets de quête dans les infobulles (quête 789, objet 4862 : queue de scorpide, sur les scorpides 3124…)
local griffe = tonumber(ns.CONFORT_QUEST_DROPS[789]:match("^(%d+):"))
local function monstre(guid, jeu)
  local t = { _lines = {}, _fs = {} }
  t.GetName = function() return "TestTip" end
  t.NumLines = function() return #(jeu or {}) end
  for i, s in ipairs(jeu or {}) do _G["TestTipTextLeft" .. i] = { _text = s, GetText = function(f) return f._text end, SetText = function(f, v) f._text = v end } end
  t.AddLine = function(b, l) b._lines[#b._lines + 1] = l end
  t.Show = function() end
  ns._ConfortDropTip(t, { guid = guid })
  return t._lines
end
LOG = {}; quete(789, false); OBJ[789] = { { text = "Queue de scorpide : 3/10", type = "item", finished = false, numFulfilled = 3, numRequired = 10 } }; dirty()
local SCORPIDE = "Creature-0-4170-1-12-3124-000012"
local g = monstre(SCORPIDE)
check("monstre : la quête, la progression et la chance", #g == 2 and g[2]:find("3/10 · ≈ %d+ %%$"), table.concat(g, " / "))
g = monstre(SCORPIDE, { "Scorpide", " - Queue de scorpide : 3/10" })
check("le jeu cite déjà l'objectif : seule la chance s'ajoute à sa ligne", #g == 0 and _G.TestTipTextLeft2._text:find("^ %- Queue de scorpide : 3/10 · ≈ %d+ %%$"), _G.TestTipTextLeft2._text)
check("autre monstre, identité secrète : rien", #monstre("Creature-0-4170-1-12-999999-000012") == 0 and #monstre(SECRET) == 0)
local function surObjet(id)
  local t, vu = {}, false
  for _, fn in ipairs(ns.TOOLTIP_EXTRA) do fn({ AddDoubleLine = function(_, a, b) t[#t + 1] = a .. " | " .. b end, AddLine = function() end }, id, "item:" .. id, function() vu = true end) end
  return t[1], vu
end
check("objet : la quête qui le demande", (surObjet(griffe) or ""):find("^Pour ta quête | .* · 3/10$"), surObjet(griffe))
OBJ[789][1].finished = true; dirty(); check("objectif fini : plus rien sur le monstre", #monstre(SCORPIDE) == 0)
check("objet : terminé", (surObjet(griffe) or ""):find("terminé$"), surObjet(griffe))
LOG = {}; dirty(); check("quête pas dans le journal : rien", #monstre(SCORPIDE) == 0 and not surObjet(griffe))
quete(789, false); OBJ[789][1].finished = false; dirty(); ns:SetConfort("questDropTip", false)
check("objets de quête coupés : rien", #monstre(SCORPIDE) == 0 and not surObjet(griffe)); ns:SetConfort("questDropTip", true)
LOG = {}; dirty()

-- Barres de nom -----------------------------------------------------------------------------------------------------
local marks, plates = ns._ConfortMarks, {}
local function barre(unit)
  local p = cadre(); p.unitToken = unit; p.UnitFrame = cadre(); p.UnitFrame:Show(); p.UnitFrame.HealthBarsContainer = cadre()
  plates[unit] = p
  return p
end
C_NamePlate = { GetNamePlateForUnit = function(u) return plates[u] end, GetNamePlates = function() local t = {} for _, p in pairs(plates) do t[#t + 1] = p end return t end }
local LINES = {}
C_TooltipInfo.GetUnit = function(u) return { lines = LINES[u] or {} } end
local GUIDS = {}
UnitGUID = function(u) return GUIDS[u] end
local p1 = barre("nameplate1")
quete(500, false); OBJ[500] = { { text = "Sanglier tacheté tué : 3/8", type = "monster", finished = false, numFulfilled = 3, numRequired = 8 } }
LINES.nameplate1 = { { type = 17, leftText = "Quête 500" }, { type = 8, leftText = " - Sanglier tacheté tué : 3/8" } }
FireEvent("NAME_PLATE_UNIT_ADDED", "nameplate1"); check("coupé au départ : aucun repère", marks[p1] == nil)
ns:SetConfort("questMarks", true)
check("à tuer : épée et 3/8", marks[p1] and marks[p1]._shown and marks[p1].kill == true and marks[p1].text._text == "3/8")
LINES.nameplate1 = { { type = 8, leftText = "Défense de sanglier : 1/4" } }; OBJ[500] = { { text = "Défense de sanglier : 1/4", type = "item" } }; dirty()
check("à ramasser : sac", marks[p1]._shown and marks[p1].kill == false and marks[p1].text._text == "1/4", marks[p1].text._text)
LINES.nameplate1 = { { type = 8, leftText = "Défense de sanglier : 4/4" } }; dirty()
check("objectif fini : plus de repère", not marks[p1]._shown)
LINES.nameplate1 = { { type = 17, leftText = "Quête 500" }, { type = 18, leftText = "Godan" }, { type = 8, leftText = "Sanglier : 2/8" } }; dirty()
check("objectif d'un membre du groupe : montré", marks[p1]._shown and marks[p1].text._text == "2/8")
ns:SetConfort("questMarkOwn", true); check("seulement mes objectifs", not marks[p1]._shown); ns:SetConfort("questMarkOwn", false)
-- Objet porté par le monstre, que l'infobulle du jeu ne cite pas (quête 789 : griffes sur les scorpides)
LINES.nameplate1 = {}; GUIDS.nameplate1 = "Creature-0-4170-1-12-3124-000012"
LOG = {}; quete(789, false); OBJ[789] = { { text = "Queue de scorpide : 0/10", type = "item", finished = false, numFulfilled = 0, numRequired = 10 } }; dirty()
check("objet de quête porté par ce monstre, avec sa chance de le donner", marks[p1]._shown and marks[p1].kill == false and marks[p1].text._text == "0/10 · ≈ 80 %", marks[p1].text._text)
check("halo vert autour de la barre de vie du porteur", marks[p1].glow._shown)
local sz
rawset(marks[p1], "SetSize", function(_, w) sz = w end)
ns:SetConfort("questMarkSize", 32); check("repère très grand", sz == 32, sz)
ns:SetConfort("questMarkSize", 20)
ns:SetConfort("questMarkGlow", false); check("halo coupé", not marks[p1].glow._shown)
ns:SetConfort("questMarkGlow", true); check("halo rallumé", marks[p1].glow._shown)
GUIDS.nameplate1 = SECRET; LINES.nameplate1 = { { type = SECRET, leftText = SECRET } }; dirty()
check("valeurs secrètes : aucun repère, sans erreur", not marks[p1]._shown)
GUIDS.nameplate1 = "Creature-0-4170-1-12-3124-000012"; INSTANCE = true; dirty(); check("en donjon : aucun repère", not marks[p1]._shown); INSTANCE = false
p1.UnitFrame.HealthBarsContainer = p1; dirty(); check("de retour dehors", marks[p1]._shown)
local pts
rawset(marks[p1], "SetPoint", function(_, ...) pts[#pts + 1] = { ... } end)
local WANT = { left = "RIGHT", top = "BOTTOM", topleft = "BOTTOMLEFT", topright = "BOTTOMRIGHT", right = "LEFT" }
for _, pos in ipairs({ "left", "top", "topleft", "topright", "right" }) do
  pts = {}; ns:SetConfort("questMarkPos", pos)
  check("position " .. pos, marks[p1]._shown and pts[1] and pts[1][1] == WANT[pos], pts[1] and pts[1][1])
end
pts = {}; ns:SetConfort("questMarkX", 20); ns:SetConfort("questMarkY", -10)
local last = pts[#pts]
check("décalage : 20 vers la droite, 10 vers le bas", last and last[1] == "LEFT" and last[4] == 4 + 20 and last[5] == -10, last and (tostring(last[4]) .. "," .. tostring(last[5])))
pts = {}; ns:SetConfort("questMarkPos", "top"); last = pts[#pts]
check("décalage aussi au-dessus", last and last[1] == "BOTTOM" and last[4] == 20 and last[5] == 18 - 10)
ns:SetConfort("questMarkX", 0); ns:SetConfort("questMarkY", 0); ns:SetConfort("questMarkPos", "right")
-- Position reprise de OneForAll (qol.questMarkAt) : la place la plus proche et le décalage qui reste
local function ofa(a) return ns.ConfortRow("questMarkX").fromOfa(a), ns.ConfortRow("questMarkY").fromOfa(a) end
local PRESETS = { left = { z = "L", x = -0.65, y = 0 }, topleft = { z = "C", x = 0.06, y = 1.5 }, top = { z = "C", x = 0.5, y = 1.5 },
  topright = { z = "C", x = 0.88, y = 1.5 }, right = { z = "R", x = 0.8, y = 0 } }
local same = true
for name, a in pairs(PRESETS) do
  local x, y = ofa(a)
  if ns._QuestMarkFromOfa(a) ~= name or x ~= 0 or y ~= 0 then same = false; print("  " .. name .. " → " .. tostring(ns._QuestMarkFromOfa(a)) .. " " .. tostring(x) .. "," .. tostring(y)) end
end
check("OneForAll : ses cinq places retrouvées sans décalage", same)
local x, y = ofa({ z = "R", x = 1.9, y = 1 })
check("OneForAll : déplacé à droite et vers le haut", ns._QuestMarkFromOfa({ z = "R", x = 1.9, y = 1 }) == "right" and x == 20 and y == 20, tostring(x) .. "," .. tostring(y))
x, y = ofa({ z = "L", x = -4, y = -3 })
check("OneForAll : très loin, ramené au plus grand décalage", x == -50 and y == -50, tostring(x) .. "," .. tostring(y))
check("OneForAll : rien de déplacé, rien de repris", ofa(nil) == nil and ofa({ z = "X", x = 1, y = 1 }) == nil)
FireEvent("NAME_PLATE_UNIT_REMOVED", "nameplate1"); check("barre partie : repère caché", not marks[p1]._shown)
dirty(); ns:SetConfort("questMarks", false); check("option coupée : repères cachés", not marks[p1]._shown and not marks[p1].glow._shown)

-- Étincelles --------------------------------------------------------------------------------------------------------
local SPARK = "outlineModeShowLootEffectWhenDisabled"
COMBAT = true; ns:SetConfort("questSparkles", true); check("étincelles : pas en combat", CVARS[SPARK] == "0")
COMBAT = false; FireEvent("PLAYER_REGEN_ENABLED"); check("étincelles : après le combat", CVARS[SPARK] == "1")
CVARS[SPARK] = "0"; FireEvent("CVAR_UPDATE", "graphicsQuality", "5"); RunTimers(); check("préréglage graphique : étincelles remises", CVARS[SPARK] == "1")
ns:SetConfort("questSparkles", false); check("coupées : réglage d'avant", CVARS[SPARK] == "0" and ns.db.confortSpark == nil)

-- Expérience des quêtes terminées -------------------------------------------------------------------------------------
local bar = cadre(400, 10); bar.StatusBar = cadre(400, 10); bar.ExhaustionTick = cadre(); bar.StatusBar.GetStatusBarTexture = function() return cadre() end; bar:Show()
MainStatusTrackingBarContainer = cadre(); MainStatusTrackingBarContainer.bars = { [4] = bar }; MainStatusTrackingBarContainer:Show()
StatusTrackingBarManager = { UpdateBarsShown = function() end }
UnitXP, UnitXPMax = function() return 200 end, function() return 1000 end
GetQuestLogRewardXP = function(id) return id == 1 and 300 or id == 2 and 150 or 999 end
LOG = {}; quete(1, true, "Les loups"); quete(2, true, "Le moulin"); quete(3, false); WATCH[2] = 0
local xp = ns._ConfortXP
local largeur
ns:SetConfort("questXP", false); ns:SetConfort("questXP", true)
xp.zone.SetWidth = function(_, v) largeur = v end
dirty(); check("barre : les quêtes terminées seulement", xp.total == 450 and xp.zone._shown and math.abs(largeur - 180) < 0.01, tostring(xp.total) .. " " .. tostring(largeur))
GetQuestLogRewardXP = function() return 2000 end; dirty(); check("jamais plus loin que le bout de la barre", math.abs(largeur - 320) < 0.01, largeur)
GetQuestLogRewardXP = function(id) return id == 1 and 300 or 150 end
ns:SetConfort("questXPTracked", true); check("seulement les quêtes suivies", xp.total == 150, xp.total); ns:SetConfort("questXPTracked", false)
GameTooltip:SetOwner(bar); GameTooltip:Show(); for _, h in ipairs(bar._hooks.OnEnter) do h(bar) end; RunTimers()
local tip = table.concat(GameTooltip._lines, "\n")
check("infobulle : total et liste", tip:find("+450 d'expérience (45 %)", 1, true) and tip:find("Les loups / +300", 1, true), tip)
GameTooltip:Hide(); ns:SetConfort("questXP", false); check("coupé : zone cachée", not xp.zone._shown)

-- Pièce d'or ----------------------------------------------------------------------------------------------------------
local PRICE, COUNT = { 10, 50, 30 }, { 1, 1, 5 }
QuestInfoFrame = { questLog = false }
QuestInfoRewardsFrame = cadre(); QuestInfoRewardsFrame.RewardButtons = {}
for i = 1, 3 do local b = cadre(); b.type = "choice"; b.objectType = "item"; b._id = i; b:Show(); QuestInfoRewardsFrame.RewardButtons[i] = b end
QuestInfoRewardsFrame:Show()
GetQuestItemLink = function(_, i) return LINK(9000 + i) end
GetQuestItemInfo = function(_, i) return "Objet", 1, COUNT[i] end
local known = true
C_Item.GetItemInfo = function(link)
  local i = tonumber(tostring(link):match("item:(%d+)")) - 9000
  if not known or not PRICE[i] then return nil end
  return "Objet", link, 1, 1, 1, "", "", 1, "", 1, PRICE[i]
end
QuestInfo_Display = function() end
ns:SetConfort("questSellCoin", false); ns:SetConfort("questSellCoin", true)
QuestInfo_Display(); RunTimers()
local coins, btn = ns._ConfortCoins, QuestInfoRewardsFrame.RewardButtons
local function piece() local n for i = 1, 3 do if coins[btn[i]] and coins[btn[i]]._shown then n = (n or 0) * 10 + i end end return n end
check("pièce sur la plus chère, nombre compris", piece() == 3, piece())
COUNT[3] = 1; QuestInfo_Display(); RunTimers(); check("une seule pièce à la fois", piece() == 2, piece())
rawset(btn[2], "WFOArrow", cadre()); btn[2].WFOArrow:Show(); QuestInfo_Display(); RunTimers()
check("flèche de FORGEVER déjà là : pas deux signes", piece() == nil, piece()); btn[2].WFOArrow:Hide()
known = false; QuestInfo_Display(); known = false
local n0 = #TIMERS; RunTimers(); check("objets inconnus du client : rien au hasard", piece() == nil)
known = true; btn[2]:Hide(); btn[3]:Hide(); QuestInfo_Display(); RunTimers(); check("une seule récompense : pas de pièce", piece() == nil)
btn[2]:Show(); btn[3]:Show(); ns:SetConfort("questSellCoin", false); QuestInfo_Display(); RunTimers(); check("coupé : pas de pièce", piece() == nil)

-- Partage en donjon ---------------------------------------------------------------------------------------------------
local share = ns._ConfortShare
local pushed = {}
QuestLogPushQuest = function() pushed[#pushed + 1] = SELECTED end
ERR_QUEST_PUSH_ALREADY_DONE_S = "%s a déjà accompli cette quête."
GetNumSubgroupMembers = function() return 1 end
local oldName = UnitName
UnitName = function(u) if u == "party1" then return "Godan", "Hurlesang" end return oldName(u) end
local LVL = 20
UnitLevel = function(u) if u == "party1" then return LVL end return PLAYER.level end
UnitIsConnected = function() return true end
GetRealZoneText = function() return ns.ZoneName(718) end
GetInstanceInfo = function() return ns.ZoneName(718) end
IsInRaid = function() return false end
LOG = {}; quete(1486, false, "Les peaux communes"); quete(1491, false, "Les potions d'intelligence"); PUSH[1486] = true; PUSH[1491] = true; ON[1491] = true
dirty(); check("hors d'un donjon : pas de fenêtre", share.win == nil)
INSTANCE = true; dirty(); RunTimers()
check("en donjon : la quête que Godan n'a pas", share.win and share.win._shown and #share.list == 1 and share.list[1].id == 1486, #share.list)
check("ligne : quête et membre", share.rows[1].name._text == "Les peaux communes" and share.rows[1].who._text == "Godan Hurlesang", share.rows[1].who._text)
check("rien n'est partagé sans clic", #pushed == 0)
COMBAT = true; share.rows[1].button._scripts.OnClick(share.rows[1].button); check("en combat : pas de partage", #pushed == 0); COMBAT = false
share.rows[1].button._scripts.OnClick(share.rows[1].button); check("clic : la bonne quête partagée", #pushed == 1 and pushed[1] == 1486)
FireEvent("CHAT_MSG_SYSTEM", SECRET); FireEvent("CHAT_MSG_SYSTEM", "Bonjour")
FireEvent("CHAT_MSG_SYSTEM", "Godan a déjà accompli cette quête."); RunTimers()
check("déjà faite : elle n'est plus proposée", #share.list == 0 and not share.win._shown)
wipe(share.blocked); LVL = 5; dirty(); check("niveau trop bas : pas proposée", #share.list == 0)
LVL = SECRET; share.shown = nil; dirty(); check("niveau secret : proposée quand même", #share.list == 1)
ON[1486] = SECRET; dirty(); check("le jeu ne dit pas s'il l'a : rien", #share.list == 0); ON[1486] = nil
LVL = 20; share.shown = nil; dirty(); share.win.close._scripts.OnClick(share.win.close); dirty()
check("fermée par le joueur : elle ne revient pas", not share.win._shown)
GetNumSubgroupMembers = function() return 2 end; UnitName = function(u) if u == "party1" then return "Godan", "Hurlesang" elseif u == "party2" then return SECRET end return oldName(u) end
FireEvent("GROUP_ROSTER_UPDATE"); RunTimers(); check("nouveau membre : elle revient, nom secret ignoré", share.win._shown and #share.list[1].who == 1)
LOADED_ADDONS.OneForAll = true; OneForAllDB = { qol = {}, questShare = { popup = true } }; dirty()
check("OneForAll installé : proposé quand même", share.win._shown); LOADED_ADDONS.OneForAll = nil; OneForAllDB = nil
share.shown = nil; dirty(); ns:SetConfort("questShare", false); check("coupé : fenêtre fermée", not share.win._shown)
INSTANCE = false
-- /wfo partage : à la main, hors d'un donjon, toutes tes quêtes que ton groupe peut prendre (même l'option coupée)
local GROUPED = false
IsInGroup = function() return GROUPED end
GetNumSubgroupMembers = function() return 1 end
UnitName = function(u) if u == "party1" then return "Godan", "Hurlesang" end return oldName(u) end
SCREEN = {}; SlashCmdList.WFOPTIMIZER("partage")
check("/wfo partage seul : il faut un groupe", SCREEN[#SCREEN] and SCREEN[#SCREEN]:find("en groupe", 1, true))
GROUPED = true
LOG = {}; quete(1486, false, "Les peaux communes"); quete(7001, false, "Une quête des champs"); PUSH[1486] = true; PUSH[7001] = true; ON[1491] = nil
pushed = {}
SlashCmdList.WFOPTIMIZER("share")
check("/wfo share hors donjon : toutes tes quêtes partageables", share.win._shown and #share.list == 2, #share.list)
share.rows[2].button._scripts.OnClick(share.rows[2].button); check("un clic : partagée par le jeu", #pushed == 1 and pushed[1] == 7001, pushed[1])
PUSH[1486], PUSH[7001] = false, false; share.win:Hide(); SCREEN = {}
SlashCmdList.WFOPTIMIZER("partage")
check("rien à partager : dit à l'écran", not share.win._shown and SCREEN[#SCREEN] and SCREEN[#SCREEN]:find("ne peut prendre tes quêtes.", 1, true))
GROUPED = false

-- Zones pas encore explorées --------------------------------------------------------------------------------------------
local fog = ns._ConfortFog
MAP = 1411; WorldMapFrame:Hide(); WorldMapFrame:Show(); RunTimers()
local tout = fog.used
check("carte complète : 11 morceaux, 12 images", tout == 12, tout)
EXPLORED = { { offsetX = 244, offsetY = 0 } }; fogPin:RefreshOverlays(); check("les morceaux explorés restent au jeu", fog.used == 10, fog.used)
MAP = 1414; fogPin:RefreshOverlays(); check("carte sans morceaux : rien", fog.used == 0); MAP = 1411
local couleur; fogPin:RefreshOverlays(); fog.tex[1].SetVertexColor = function(_, r, g, b) couleur = r .. " " .. g .. " " .. b end
ns:SetConfort("mapFogTint", "blue"); check("teinte", couleur == "0.6 0.6 1", couleur)
ns:SetConfort("mapFog", false); check("coupé : la carte du jeu telle quelle", fog.used == 0 and not fog.tex[1]._shown)
fogPin:RefreshOverlays(); check("coupé : rien de redessiné", fog.used == 0)
local vide = 0
for art, raw in pairs(ns.CONFORT_FOG) do for p in raw:gmatch("[^;]+") do if not p:match("^%d+,%d+,%-?%d+,%-?%d+,%d+[%d:%+]*$") then vide = vide + 1 end end end
check("données des cartes lisibles", vide == 0, vide)

-- Carte transparente --------------------------------------------------------------------------------------------------
local fade = ns._ConfortFade
IsPlayerMoving = function() return true end
FireEvent("PLAYER_STARTED_MOVING"); check("50 % : le jeu s'en occupe seul", not fade.run)
ns:SetConfort("mapFadeAlpha", 30); check("autre valeur : active en marchant", fade.run)
for _ = 1, 40 do fade.frame._scripts.OnUpdate(fade.frame, 0.05) end
check("carte à 30 %", math.abs(WorldMapFrame:GetAlpha() - 0.3) < 0.01, WorldMapFrame:GetAlpha())
rawset(WorldMapFrame, "_mouse", true); WorldMapFrame:SetAlpha(1); fade.frame._scripts.OnUpdate(fade.frame, 0.05)
check("souris sur la carte : laissée au jeu", WorldMapFrame:GetAlpha() == 1); rawset(WorldMapFrame, "_mouse", false)
FireEvent("PLAYER_STOPPED_MOVING"); check("à l'arrêt : plus rien ne tourne", not fade.run and fade.frame._scripts.OnUpdate == nil)
ns:SetConfort("mapFade", false); FireEvent("PLAYER_STARTED_MOVING"); check("coupé : réglage du jeu coupé", CVARS.mapFade == "0" and not fade.run)

-- Niveaux des zones -----------------------------------------------------------------------------------------------------
local zone = ns._ConfortZone
ouvrir(); check("niveau de la zone", zone.frame and zone.frame._shown and zone.frame.text._text == "Niveau 1-10", zone.frame and zone.frame.text._text)
MAP = 1414; WorldMapFrame:OnMapChanged(); check("continent : pas de niveau en haut", not zone.frame._shown)
label.Name:SetText("Durotar"); zone.label._scripts.OnUpdate(zone.label)
check("zone survolée : (1-10) à côté du nom", zone.label.text._shown and zone.label.text._text == "(1-10)", zone.label.text._text)
label.Name:SetText("Nulle part"); zone.label._scripts.OnUpdate(zone.label); check("autre nom : rien", not zone.label.text._shown)
GAME_LEVELS = 12; label.Name:SetText("Durotar"); zone.label._scripts.OnUpdate(zone.label); check("le jeu les donne : pas deux fois", not zone.label.text._shown); GAME_LEVELS = 0
MAP = 1411; ns:SetConfort("mapZoneLevel", false); WorldMapFrame:OnMapChanged()
check("coupé : rien", not zone.frame._shown and zone.label._scripts.OnUpdate == nil)


-- Cadeau d'une offre (« Your Reward has Arrived! », chez chaque aubergiste) : jamais proposé (capture du 11/12/2026)
local QL = ns._QuestLib
local gift = { id = 60860, req = 1, lvl = 60, max = 0, side = "", class = 0 }
local plain = { id = 60861, req = 1, lvl = 1, max = 0, side = "", class = 0 }
check("quête cadeau d'une offre : jamais proposée", QL.available(gift, true) == false and QL.whyNot(gift) == "never"
  and QL.available(plain, true) == true)
-- Quête sans nom français : le jeu va chercher son nom, une seule fois ; ensuite son vrai nom
local asked, title = {}, nil
C_QuestLog.RequestLoadQuestByID = function(id) asked[#asked + 1] = id end
local realTitle = C_QuestLog.GetTitleForQuestID
C_QuestLog.GetTitleForQuestID = function(id) return id == 999001 and title or nil end
local first = ns.QuestTitle(999001)
ns.QuestTitle(999001)
title = "Le vrai nom"
check("nom inconnu : demandé au jeu une fois, puis son vrai nom", first == "Quête n° 999001" and #asked == 1 and asked[1] == 999001
  and ns.QuestTitle(999001) == "Le vrai nom", first .. " / " .. #asked)
C_QuestLog.GetTitleForQuestID = realTitle

print(fails == 0 and "CONFORT QUÊTES OK" or (fails .. " ÉCHEC(S)"))
os.exit(fails == 0 and 0 or 1)
