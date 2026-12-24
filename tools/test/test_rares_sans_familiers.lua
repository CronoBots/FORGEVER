-- Module Familiers décoché (audit du 24/12/2026) : l'alerte des rares et leurs points sur la carte marchent toujours
-- (Rares.lua demandait ns:IsHunter, qui n'existe que dans le module Familiers : erreur, ni carte ni points).
dofile("tools/test/wowmock.lua")
PLAYER = { class = "MAGE", level = 25, faction = "Horde", name = "Drakotan" }
MODULES_OFF = { FORGEVER_Familiers = true }
local fails = 0
local function check(label, ok, why) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why ~= nil) and (" · " .. tostring(why)) or "")); if not ok then fails = fails + 1 end end
local NOW = 1766400000
GetServerTime = function() return NOW end
UNITS = { player = { level = 25 } }
UnitLevel = function(u) return UNITS[u] and UNITS[u].level or 0 end
UnitGUID = function(u) return UNITS[u] and UNITS[u].guid end
UnitName = function(u) if u == "player" then return PLAYER.name end return UNITS[u] and UNITS[u].name end
UnitExists = function(u) return UNITS[u] ~= nil end
UnitIsDead = function(u) return UNITS[u] and UNITS[u].dead or false end
UnitCreatureFamily = function(u) return UNITS[u] and UNITS[u].family end
UnitPlayerControlled = function(u) return UNITS[u] and UNITS[u].tamed or false end
IsInInstance = function() return false end
C_Map.GetBestMapForUnit = function() return 1413 end
C_Map.GetPlayerMapPosition = function() return { x = 0.62, y = 0.33 } end
C_Map.GetMapInfo = function(m) return { name = "Carte " .. m } end
-- Carte du monde
local child = CreateFrame("Frame"); child.GetWidth = function() return 1000 end; child.GetHeight = function() return 700 end
WorldMapFrame = CreateFrame("Frame"); WorldMapFrame.ScrollContainer = { Child = child }
local shownMap = 1413
WorldMapFrame.GetMapID = function() return shownMap end; WorldMapFrame.OnMapChanged = function() end; WorldMapFrame.GetCanvasScale = function() return 1 end
WorldMapFrame:Show()
hooksecurefunc = hooksecurefunc or function(t, k, f) local o = t[k]; t[k] = function(...) o(...); f(...) end end
local ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); FireEvent("PLAYER_ENTERING_WORLD"); RunTimers()
local pins = {}
local pins, notices = {}, {}
ns.GoTo = function(map, x, y, name) pins[#pins + 1] = { map = map, x = x, y = y, name = name }; return true end
ns.Notice = function(t) notices[#notices + 1] = tostring(t) end
C_Map.OpenWorldMap = function() end
UnitClassification = function(u) return UNITS[u] and UNITS[u].class or "normal" end
UnitIsTapDenied = function(u) return UNITS[u] and UNITS[u].tapped or false end
local function guid(id, n) return "Creature-0-4440-1-30-" .. id .. "-00001234" .. (n or "56") end
local logged = {}
local log = ns.LogError
ns.LogError = function(self, msg, ...) logged[#logged + 1] = tostring(msg); if log then return log(self, msg, ...) end end
check("le module Familiers n'est pas chargé", ns.IsHunter == nil and ns.PetBeast == nil)
local r
for _, x in ipairs(ns.RareList()) do if x.lo <= 25 and x.lo > 10 then for _, p in ipairs(x.places) do if p.map == 1413 then r = x end end end end
check("un rare des Tarides", r ~= nil)
ns:SetConfort("rareAlert", true); RunTimers()
UNITS.target = { guid = guid(r.id), name = r.name, level = r.lo, class = "rare" }
FireEvent("PLAYER_TARGET_CHANGED")
local card = ns._RareCard()
check("rare ciblé : sa carte s'affiche", card ~= nil and card:IsShown() and card.title:GetText() == r.name, card and card.title:GetText())
ns:SetConfort("rareDots", true); RunTimers()
check("les rares de la zone sur la carte", #ns._RareDots() > 20, #ns._RareDots())
check("aucune erreur notée", #logged == 0, logged[1])
if fails > 0 then print("ÉCHEC : " .. fails) os.exit(1) end
print("RARES SANS FAMILIERS OK")
