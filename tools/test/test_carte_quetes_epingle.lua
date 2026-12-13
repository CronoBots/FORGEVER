-- Carte du monde (lot A2) : les repères de quêtes pâlissent sous l'épingle que le joueur pose sur la carte du jeu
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

local map = ns._ConfortQuestMap
MockFrame.SetAlpha = function(f, a) rawset(f, "_a", a) end
local function alpha(f) return rawget(f, "_a") end
local function ouvrir() WorldMapFrame:Hide(); WorldMapFrame:Show(); RunTimers() end
local function chez(who)
  for i = 1, map.used do
    local s = map.pins[i].spot
    if s and s.who[who] then return s, s.who[who], map.pins[i] end
  end
end
local PIN
C_Map.GetUserWaypoint = function() return PIN end
ouvrir()
local s, _, p = chez("3143")
check("Gornek : son repère, normal sans épingle", p and alpha(p) == 1 and not p.under, p and alpha(p))
-- Épingle du joueur posée sur Gornek : son repère pâlit et ne montre plus d'infobulle (la souris est à l'épingle)
PIN = { uiMapID = 1411, position = { x = s.x + 0.01, y = s.y - 0.01 } }
FireEvent("USER_WAYPOINT_UPDATED"); RunTimers()
s, _, p = chez("3143")
check("épingle posée sur Gornek : son repère pâlit", p and alpha(p) == 0.25 and p.under == true, p and alpha(p))
rawset(p, "_mouse", true)
map.holder._scripts.OnUpdate(map.holder, 0.2)
check("… sans infobulle sous l'épingle", map.over ~= p)
rawset(p, "_mouse", false)
-- (pâles : seulement ceux à 2 % de la carte de l'épingle, comme elle les couvre)
local wrong, far = 0, 0
for i = 1, map.used do
  local q = map.pins[i]
  local near = math.abs(q.spot.x - PIN.position.x) <= 0.02 and math.abs(q.spot.y - PIN.position.y) <= 0.02
  if near ~= (alpha(q) == 0.25) then wrong = wrong + 1 end
  if not near then far = far + 1 end
end
check("les repères plus loin restent normaux", wrong == 0 and far > 0, wrong .. " / " .. far)
PIN = nil
FireEvent("USER_WAYPOINT_UPDATED"); RunTimers()
s, _, p = chez("3143")
check("épingle retirée : le repère revient", p and alpha(p) == 1 and not p.under)

print(fails == 0 and "QUÊTES : ÉPINGLE OK" or (fails .. " ÉCHEC(S)"))
os.exit(fails == 0 and 0 or 1)
