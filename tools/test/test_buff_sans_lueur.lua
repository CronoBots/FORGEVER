-- Buff manquant : seulement la carte (le message dans un cadre, avec l'icône), plus aucune lueur sur les boutons des
-- barres d'action (demandé le 13/12/2026 : « ne pas faire clignoter les boutons de buff manquant, juste le message dans
-- le cadre avec l'icône »). L'ancien réglage est oublié dans la sauvegarde, profils compris.
dofile("tools/test/wowmock.lua")
PLAYER = { class = "MAGE", level = 40, faction = "Horde", name = "Drakotan" }
NOW = 1000
function GetTime() return NOW end
function UnitClass() return "Mage", "MAGE" end
COMBAT = false
InCombatLockdown = function() return COMBAT end
function MockFrame:SetAttribute(k, v) rawset(self, "_attr", rawget(self, "_attr") or {}); self._attr[k] = v end
local SPELLS = { [168] = { "Armure de givre", "Rang 1" }, [1459] = { "Intelligence des Arcanes", "Rang 1" } }
C_Spell = { GetSpellName = function(id) return SPELLS[id] and SPELLS[id][1] end, GetSpellSubtext = function(id) return SPELLS[id] and SPELLS[id][2] end,
  GetSpellTexture = function() return 1 end }
Enum.SpellBookSpellBank = { Player = 0, Pet = 1 }
local BOOK = { 168, 1459 }
C_SpellBook = { GetNumSpellBookSkillLines = function() return 1 end, GetSpellBookSkillLineInfo = function() return { itemIndexOffset = 0, numSpellBookItems = #BOOK } end,
  GetSpellBookItemInfo = function(i, bank) local id = bank ~= 1 and BOOK[i]; return id and { name = SPELLS[id][1], subName = SPELLS[id][2], spellID = id } or nil end,
  HasPetSpells = function() return 0 end, IsSpellKnown = function() return false end }
C_UnitAuras = { GetAuraDataByIndex = function() return nil end }
C_Minimap = { GetNumTrackingTypes = function() return 0 end }
UnitIsDeadOrGhost = function() return false end
UnitOnTaxi = function() return false end
C_Map.GetBestMapForUnit = function() return 1411 end
C_Map.GetMapInfo = function() return { parentMapID = 0 } end
local KIND = "party" -- (en donjon : les cartes s'y montrent même au calme)
IsInInstance = function() return KIND ~= "none", KIND end
local function pass(s)
  local stop = NOW + s
  while true do
    local best
    for i, t in ipairs(TIMERS) do if t.t <= stop and (not best or t.t < TIMERS[best].t) then best = i end end
    if not best then break end
    local t = table.remove(TIMERS, best)
    NOW = math.max(NOW, t.t); t.fn()
  end
  NOW = stop
end

WFO_DB = { optsV = 10, confort = { buffBar = true, buffReminder = true }, frozen310 = { buffBar = true },
  profiles = { Raid = { c = { buffBar = true, buffItems = true }, o = {}, l = {} } } }
for i = 1, 3 do local a = CreateFrame("Button", "ActionButton" .. i, UIParent); a.action = i; a.IsVisible = function() return true end; a:SetSize(36, 36)
  _G["ActionButton" .. i] = a end
GetActionInfo = function(s) if s == 1 then return "spell", 168 end if s == 2 then return "spell", 1459 end end
-- (le simulateur ne garde ni les points d'ancrage ni les images : on les note ici, et chaque cadre créé)
local ALL = {}
local oldCreate = CreateFrame
CreateFrame = function(...) local f = oldCreate(...); ALL[#ALL + 1] = f; return f end
MockFrame.SetPoint = function(self, _, rel) rawset(self, "_rel", rawget(self, "_rel") or {}); table.insert(self._rel, rel); return self end
MockFrame.SetTexture = function(self, t) rawset(self, "_tex", t); return self end
ns = LoadAddon("FORGEVER")
local fails = 0
local function check(label, ok, why) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why ~= nil) and (" · " .. tostring(why)) or "")); if not ok then fails = fails + 1 end end
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); pass(5)
ns.GetProfileKey = function() return "MAGE_FROST" end

-- 1) Le réglage n'existe plus, la sauvegarde l'oublie
check("plus de réglage « Le sort d'un buff manquant brille »", ns.ConfortRow("buffBar") == nil and ns.ConfortRow("buffBarChoice") == nil)
check("plus de lueur dans l'addon", ns.BuffGlow == nil and ns._Glows == nil)
check("sauvegarde : ancien choix oublié, le rappel reste allumé", WFO_DB.confort.buffBar == nil and WFO_DB.confort.buffReminder == true and WFO_DB.frozen310.buffBar == nil)
check("profil « Raid » : ancien choix oublié, ses autres gardés", WFO_DB.profiles.Raid.c.buffBar == nil and WFO_DB.profiles.Raid.c.buffItems == true)
local inNew = false
for _, k in ipairs(ns.NEW_FEATURES) do if k == "buffBar" then inNew = true end end
check("plus dans « Allumer les nouveautés »", not inNew)

-- 2) Un buff manque : la carte, avec son icône et son nom ; rien sur les boutons des barres
local cards = ns._BuffCards()
local shown
for _, c in ipairs(cards) do if c:IsShown() and c.e then shown = c end end
check("la carte du buff manquant s'affiche", shown ~= nil)
check("avec l'icône du sort", shown and rawget(shown.icon, "_tex") ~= nil, shown and tostring(rawget(shown.icon, "_tex")))
check("et son nom", shown and tostring(shown.name._text or ""):find("Armure de givre", 1, true) ~= nil or (shown and tostring(shown.name._text or ""):find("Intelligence", 1, true) ~= nil), shown and shown.name._text)
local function overButtons()
  local n = 0
  for _, f in ipairs(ALL) do
    for _, rel in ipairs(rawget(f, "_rel") or {}) do if rel == ActionButton1 or rel == ActionButton2 or rel == ActionButton3 then n = n + 1 end end
  end
  return n
end
check("aucun cadre posé sur les boutons des barres", #ALL > 0 and overButtons() == 0, overButtons())
FireEvent("ACTIONBAR_PAGE_CHANGED"); FireEvent("ACTIONBAR_SLOT_CHANGED", 1); pass(1)
check("changer de page de barre : toujours rien sur les boutons", overButtons() == 0)

if fails > 0 then print("LUA ERROR " .. fails .. " échec(s)") os.exit(1) else print("BUFF SANS LUEUR OK") end
