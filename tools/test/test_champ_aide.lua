-- Aide pendant un champ de bataille (fin de ConfortFamilier.lua, 18/12/2026) : bases attaquées et temps avant leur prise,
-- défense, durée apprise, drapeaux et porteur annoncé, score et fin estimée ; rien quand l'option est coupée
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Test" }
WFO_DB = { optsV = 10, usageMode = "all" }
NOW = 1000
function GetTime() return NOW end
local INST = { "Bassin d'Arathi", "pvp", 0, "", 15, 0, false, 529 }
function GetInstanceInfo() return unpack(INST) end
C_Map = C_Map or {}
C_Map.GetBestMapForUnit = function() return 1461 end
local POI = { [1] = { name = "Ferme", textureIndex = 20 }, [2] = { name = "Scierie", textureIndex = 30 } }
C_AreaPoiInfo = { GetAreaPOIForMap = function() return { 1, 2 } end, GetAreaPOIInfo = function(_, id) return POI[id] end,
  GetAreaPOISecondsLeft = function() return nil end }
local SCORE = { 100, 200 }
C_UIWidgetManager = { GetTopCenterWidgetSetID = function() return 1 end, GetAllWidgetsBySetID = function() return { { widgetID = 7 } } end,
  GetDoubleStatusBarWidgetVisualizationInfo = function() return { leftBarValue = SCORE[1], rightBarValue = SCORE[2], leftBarMax = 2000, rightBarMax = 2000 } end }
local FLAGS = {}
function GetNumBattlefieldFlagPositions() return #FLAGS end
C_PvP = C_PvP or {}
C_PvP.GetBattlefieldFlagPosition = function(i) local fl = FLAGS[i]; if fl then return 0.5, 0.5, fl end end
local fails = 0
local function check(label, ok, why) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why ~= nil) and (" · " .. tostring(why)) or "")); if not ok then fails = fails + 1 end end
local ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
local H = ns._BGHelper
local function text()
  local w = WFOLieux_champ
  if not (w and w:IsShown()) then return "" end
  local t = {}
  for _, r in ipairs(rawget(w, "rows") or {}) do if r.l:IsShown() then t[#t + 1] = (r.l:GetText() or "") .. " | " .. (r.r:GetText() or "") end end
  return table.concat(t, "\n")
end
H.draw()
check("option coupée : pas de fenêtre", text() == "")
ns:SetConfort("bgHelper", true)
H.draw()
check("partie : score affiché", text():find("Alliance 100/2000", 1, true) ~= nil, text())
-- La ferme est attaquée
NOW = NOW + 5; POI[1] = { name = "Ferme", textureIndex = 21 }; H.draw()
check("ferme attaquée : temps avant la prise", text():find("Ferme attaquée | ~1:00", 1, true) ~= nil, text())
NOW = NOW + 20; H.draw()
check("le temps descend", text():find("~0:40", 1, true) ~= nil, text())
-- Défendue : revenue à l'état d'avant
NOW = NOW + 5; POI[1] = { name = "Ferme", textureIndex = 20 }; H.draw()
check("défendue : plus de temps", text():find("Ferme", 1, true) == nil, text())
-- Attaquée puis prise au bout d'une minute (durée retenue)
NOW = NOW + 5; POI[2] = { name = "Scierie", textureIndex = 31 }; H.draw()
NOW = NOW + 61; POI[2] = { name = "Scierie", textureIndex = 32 }; H.draw()
check("prise : plus de temps", text():find("Scierie", 1, true) == nil, text())
check("durée réelle retenue", ns.db.bgLearn[529].n == 1 and math.abs(ns.db.bgLearn[529].sum - 61) < 0.01, ns.db.bgLearn[529].sum)
-- Le jeu donne le temps lui-même : il prime
C_AreaPoiInfo.GetAreaPOISecondsLeft = function(id) return id == 1 and 42 or nil end
NOW = NOW + 2; POI[1] = { name = "Ferme", textureIndex = 22 }; H.draw()
check("temps donné par le jeu, sans ~", text():find("Ferme attaquée | 0:42", 1, true) ~= nil, text())
C_AreaPoiInfo.GetAreaPOISecondsLeft = function() return nil end
-- Score : fin estimée au rythme vu
for _ = 1, 4 do NOW = NOW + 10; SCORE[1] = SCORE[1] + 10; SCORE[2] = SCORE[2] + 50; H.draw() end
check("fin estimée : la Horde gagne", text():find("la Horde gagne", 1, true) ~= nil, text())
-- Drapeaux (Goulet des Chanteguerres)
INST = { "Goulet des Chanteguerres", "pvp", 0, "", 10, 0, false, 489 }
C_AreaPoiInfo.GetAreaPOIForMap = function() return {} end
C_UIWidgetManager.GetDoubleStatusBarWidgetVisualizationInfo = function() return nil end
FLAGS = { "Interface\\WorldStateFrame\\HordeFlag" }
NOW = NOW + 3; H.draw()
check("drapeau de la Horde hors de sa base", text():find("Drapeau de la Horde : hors de sa base", 1, true) ~= nil, text())
H.announce("Le drapeau de la Horde a été ramassé par Kitty !")
NOW = NOW + 15; H.draw()
check("porteur annoncé", text():find("porté par Kitty | 0:15", 1, true) ~= nil, text())
FLAGS = {}; NOW = NOW + 1; H.draw()
check("drapeau revenu : plus de ligne", text() == "", text())
-- Sous-option coupée
FLAGS = { "AllianceFlag" }; ns:SetConfort("bgHelperFlags", false); NOW = NOW + 1; H.draw()
check("drapeaux coupés : rien", text() == "", text())
-- Hors du champ de bataille
INST = { "Orgrimmar", "none", 0, "", 0, 0, false, 1 }; H.draw()
check("hors du champ de bataille : fenêtre cachée", text() == "")
if fails > 0 then error(fails .. " échec(s)") end
print("OK aide de champ de bataille")
