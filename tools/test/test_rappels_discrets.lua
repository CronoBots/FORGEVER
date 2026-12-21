-- Rappel de buffs plus discret (demandé le 13/12/2026) : des icônes seules, dans le cadre des infobulles du jeu comme la
-- fenêtre du vol, montrées en instance ou en combat dans le monde, jamais au calme dehors. Le nom revient si on le
-- rallume ; les anciens joueurs passent aux icônes seules une fois, profils compris.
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
local KIND = "none"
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

WFO_DB = { optsV = 11, confort = { buffReminder = true, buffIconOnly = false },
  profiles = { Raid = { c = { buffIconOnly = false, buffItems = true }, o = {}, l = {} } } }
local ALL, TEMPLATES = {}, {}
local oldCreate = CreateFrame
CreateFrame = function(kind, name, parent, template)
  local f = oldCreate(kind, name, parent, template)
  ALL[#ALL + 1] = f
  if template then TEMPLATES[#TEMPLATES + 1] = { f = f, parent = parent, template = template } end
  return f
end
ns = LoadAddon("FORGEVER")
local fails = 0
local function check(label, ok, why) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why ~= nil) and (" · " .. tostring(why)) or "")); if not ok then fails = fails + 1 end end
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); pass(5)
ns.GetProfileKey = function() return "MAGE_FROST" end
local cards, secures = ns._BuffCards()
local function n() local k = 0; for _, c in ipairs(cards) do if c:IsShown() then k = k + 1 end end return k end
local function armed() local k = 0; for _, b in pairs(secures) do if b:IsShown() then k = k + 1 end end return k end

-- 1) Icônes seules : pour tout le monde une fois, profils compris ; le nom se rallume
check("ancien joueur : le nom revient (20/12/2026)", WFO_DB.confort.buffIconOnly == nil and ns:Confort("buffIconOnly") == false and WFO_DB.optsV >= 14)
check("profil « Raid » aussi, ses autres réglages gardés", WFO_DB.profiles.Raid.c.buffIconOnly == nil and WFO_DB.profiles.Raid.c.buffItems == true)
check("nouveau joueur : avec le nom d'office", ns.ConfortRow("buffIconOnly").def == false)
ns:SetConfort("buffIconOnly", true)

-- 2) Dehors : rien au calme, l'icône en combat (cliquable si le buff manquait au début), encore six secondes après
check("dehors, au calme : aucune carte", n() == 0, n())
FireEvent("PLAYER_REGEN_DISABLED"); COMBAT = true; pass(1.5)
check("en combat dehors : les icônes", n() == 2, n())
check("en combat : cliquables, préparées juste avant (21/12/2026)", armed() == 2 and secures[1]._attr.spell == select(1, cards[1].label), armed())
do -- un buff relancé en plein combat : sa carte part, l'autre garde sa place sous son bouton
  local k2 = cards[2].e.key
  local old = C_UnitAuras.GetAuraDataByIndex
  local name = cards[1].label
  C_UnitAuras.GetAuraDataByIndex = function(_, i) if i == 1 then return { name = name, expirationTime = NOW + 1800, duration = 1800 } end end
  FireEvent("UNIT_AURA", "player"); pass(1.5)
  check("relancé : sa carte part, l'autre ne change pas de place", not cards[1]:IsShown() and cards[2]:IsShown() and cards[2].e.key == k2 and secures[2]._attr.spell == cards[2].label)
  C_UnitAuras.GetAuraDataByIndex = old
  FireEvent("UNIT_AURA", "player"); pass(1.5)
end
local c = cards[1]
check("une icône seule : ni nom ni ligne", not c.name:IsShown() and not c.sub:IsShown())
local framed = false
for _, x in ipairs(TEMPLATES) do if x.parent == c and x.template == "TooltipBackdropTemplate" then framed = true end end
check("dans le cadre des infobulles du jeu, comme la fenêtre du vol", framed)
COMBAT = false; FireEvent("PLAYER_REGEN_ENABLED"); pass(1)
check("juste après le combat : encore là, et cliquables", n() == 2 and armed() == 2, n() .. "/" .. armed())
pass(5.5)
check("six secondes de calme dehors : rangées", n() == 0 and armed() == 0, n() .. "/" .. armed())

-- 3) En instance : aussi au calme, et le clic
KIND = "party"; FireEvent("ZONE_CHANGED_NEW_AREA"); pass(1)
check("en donjon, au calme : les icônes, cliquables", n() == 2 and armed() == 2, n() .. "/" .. armed())
KIND = "raid"; FireEvent("ZONE_CHANGED_NEW_AREA"); pass(1); check("en raid aussi", n() == 2)
KIND = "pvp"; FireEvent("ZONE_CHANGED_NEW_AREA"); pass(1); check("en JcJ aussi", n() == 2)
KIND = "none"; FireEvent("ZONE_CHANGED_NEW_AREA"); pass(1); check("ressorti : plus rien", n() == 0)

-- 4) Le nom rallumé : la carte avec son nom, dans le même cadre
ns:SetConfort("buffIconOnly", false); KIND = "party"; FireEvent("ZONE_CHANGED_NEW_AREA"); pass(1.5)
check("nom rallumé : la carte et son nom", n() == 2 and cards[1].name:IsShown(), n())
-- 5) « Essayer » : partout, même dehors au calme
KIND = "none"; FireEvent("ZONE_CHANGED_NEW_AREA"); pass(1); ns:TestBuffCards(); pass(0.5)
check("« Essayer » : l'exemple se montre même dehors", n() == 1, n())

if fails > 0 then print("LUA ERROR " .. fails .. " échec(s)") os.exit(1) else print("RAPPELS DISCRETS OK") end
