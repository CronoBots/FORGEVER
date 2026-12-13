-- Rappel de buffs : pour chaque buff, où te prévenir (monde, donjon, raid, JcJ) et pour quelle spé (lot D2, comme
-- OneForAll). Une case reste toujours cochée ; tout coché, rien n'est noté ; le choix se fait dans la fenêtre des buffs.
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

ns = LoadAddon("FORGEVER")
local fails = 0
local function check(label, ok, why) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why ~= nil) and (" · " .. tostring(why)) or "")); if not ok then fails = fails + 1 end end
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); pass(5)
local SPEC = "MAGE_FROST"
ns.GetProfileKey = function() return SPEC end
local F = ns._BuffFilter
local ARMOR, INTEL = 7302, 1459 -- (clés : premier sort de la ligne)
ns:SetConfort("buffReminder", true); pass(2)
local cards = ns._BuffCards()
-- (dehors, les cartes ne se montrent qu'en combat : les lieux « dans le monde » se vérifient donc en combat)
FireEvent("PLAYER_REGEN_DISABLED"); COMBAT = true; pass(1.5)
local function showing()
  local out = {}
  for _, c in ipairs(cards) do if c:IsShown() and c.e then out[c.e.key] = true end end
  return out
end
local function look() FireEvent("ZONE_CHANGED_NEW_AREA"); pass(1) end
local s = showing()
check("au départ, partout : l'armure et l'intelligence", s[ARMOR] and s[INTEL])

-- Lieux
F.toggle(INTEL, "w1"); F.toggle(INTEL, "w2"); F.toggle(INTEL, "w8"); look()
check("intelligence seulement en raid : pas dans le monde", showing()[ARMOR] and not showing()[INTEL])
check("noté pour ce personnage, en lieux", ns.ConfortChar().buffWhere[INTEL] == 4)
KIND = "raid"; look(); check("en raid : de nouveau rappelée", showing()[INTEL])
KIND = "party"; look(); check("en donjon : pas rappelée", not showing()[INTEL])
F.toggle(INTEL, "w4"); check("la dernière case ne se décoche pas", ns.ConfortChar().buffWhere[INTEL] == 4)
KIND = "pvp"; look(); check("champ de bataille : JcJ (pas coché)", not showing()[INTEL])
F.toggle(INTEL, "w8"); look(); check("JcJ coché : rappelée sur le champ de bataille", showing()[INTEL])
KIND = "arena"; look(); check("arène : JcJ aussi", showing()[INTEL])
KIND = "none"

-- Spés
F.toggle(ARMOR, "s2"); F.toggle(ARMOR, "s4"); look()
check("armure pour les Arcanes seulement : pas en Givre", not showing()[ARMOR])
SPEC = "MAGE_ARCANE"; FireEvent("ACTIVE_TALENT_GROUP_CHANGED"); pass(1)
check("passé en Arcanes : rappelée (changement de spé suivi)", showing()[ARMOR])
SPEC = nil; look(); check("spé inconnue : rappelée quand même", showing()[ARMOR])
SPEC = "MAGE_FROST"
COMBAT = false; FireEvent("PLAYER_REGEN_ENABLED"); pass(3)

-- Fenêtre de choix : le second bouton, la liste qui reste ouverte
local menu
ns._OpenChoiceMenu = function(anchor, entries, pick) menu = { anchor = anchor, e = entries, pick = pick } end
ns:ShowBuffChoice()
local w = FORGEVERBuffChoice
local function rowOf(key) for _, r in ipairs(w.rows) do if r:IsShown() and r.x and r.x.e and r.x.e.key == key then return r end end end
local r = rowOf(INTEL)
check("bouton « où » sur la ligne", r and r.btn2:IsShown() and r.btn2.text:GetText() == "En raid + En JcJ", r and r.btn2.text:GetText())
check("armure : « Partout · Arcanes »", rowOf(ARMOR).btn2.text:GetText() == "Partout · Arcanes", rowOf(ARMOR).btn2.text:GetText())
r.btn2._scripts.OnClick(r.btn2)
local function entry(v) for _, e in ipairs(menu.e) do if e[1] == v then return e end end end
check("liste : quatre lieux et trois spés", menu and entry("w1") and entry("w8") and entry("s1") and entry("s4") and entry("s4")[2]:find("Givre", 1, true), menu and #menu.e)
check("cochés en doré : raid et JcJ", entry("w4").on and entry("w8").on and not entry("w1").on and not entry("w2").on)
local anchor = menu.anchor
menu.pick("w1")
check("un clic : monde coché, la liste se rouvre", menu.anchor == anchor and entry("w1").on and ns.ConfortChar().buffWhere[INTEL] == 13)
check("le bouton suit", rowOf(INTEL).btn2.text:GetText() == "Dans le monde + En raid + En JcJ", rowOf(INTEL).btn2.text:GetText())
menu.pick("w2")
check("tout coché : plus rien de noté", ns.ConfortChar().buffWhere[INTEL] == nil and rowOf(INTEL).btn2.text:GetText() == "Partout")
-- Buff décoché : pas de bouton « où »
rowOf(INTEL)._scripts.OnClick(rowOf(INTEL))
check("buff décoché : ni délai ni lieux", not rowOf(INTEL).btn2:IsShown() and not rowOf(INTEL).btn:IsShown())
check("aucun message dans la discussion", #CHAT == 0, CHAT[1])

print(fails == 0 and "TOUT VA BIEN" or (fails .. " échec(s)"))
os.exit(fails == 0 and 0 or 1)
