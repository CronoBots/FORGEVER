-- Pêche à une touche (ConfortPeche.lua) : la touche lance puis ramène, l'appât qu'il faut, les armes rendues, les réglages du
-- jeu remis, rien en combat
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
NOW = 1000
function GetTime() return NOW end
local COMBAT = false
InCombatLockdown = function() return COMBAT end
IsInInstance = function() return false end
hooksecurefunc = function() end
local F = MockFrame
F.SetAttribute = function(s, k, v) assert(not COMBAT, "attribut changé en combat"); if not rawget(s, "_attr") then s._attr = {} end s._attr[k] = v end
F.SetTexture = function(s, t) s._tex = t end
F.GetLeft = function() return 100 end; F.GetTop = function() return 500 end
F.GetEffectiveScale = function() return 1 end
local realHide = F.Hide
F.Hide = function(s, ...) if COMBAT and s._name == "FORGEVERPeche" then error("bouton sécurisé caché en combat") end return realHide(s, ...) end

-- Objets
local KIND = { [6256] = { 2, 20, "Canne à pêche" }, [19970] = { 2, 20, "Canne à pêche en arcanite" }, [1001] = { 2, 1, "Grande hache" }, [1002] = { 2, 0, "Hache" }, [1003] = { 4, 6, "Bouclier" },
  [19972] = { 4, 1, "Chapeau du pêcheur chanceux" }, [1010] = { 4, 3, "Casque" }, [6529] = { 0, 0, "Verroterie brillante" }, [6532] = { 0, 0, "Verroterie" }, [6533] = { 0, 0, "Attracteur" }, [259846] = { 4, 1, "Chapeau à large bord" } }
local WORN = { [16] = 1002, [17] = 1003, [1] = 1010 }
local BAG = {}
local function link(id) return id and ("|cffffffff|Hitem:" .. id .. "::::::::60:::::|h[" .. KIND[id][3] .. "]|h|r") end
GetInventoryItemID = function(_, s) return WORN[s] end
GetInventoryItemLink = function(_, s) return link(WORN[s]) end
NUM_BAG_SLOTS = 0
C_Container = C_Container or {}
C_Container.GetContainerNumSlots = function(b) return b == 0 and 16 or 0 end
C_Container.GetContainerItemID = function(_, s) return BAG[s] and BAG[s][1] end
C_Container.GetContainerItemLink = function(_, s) return BAG[s] and link(BAG[s][1]) end
C_Container.GetContainerItemInfo = function(_, s) return BAG[s] and { itemID = BAG[s][1], stackCount = BAG[s][2] } end
C_Item.GetItemInfoInstant = function(id) id = tonumber(id) or tonumber(tostring(id):match("item:(%d+)")); local k = KIND[id]; if k then return id, "", "", "", 1, k[1], k[2] end end
C_Item.GetItemNameByID = function(id) return KIND[id] and KIND[id][3] end
C_Item.GetItemIconByID = function(id) return id end
C_Item.IsUsableItem = function() return true end
C_Item.EquipItemByName = function(l, slot)
  assert(not COMBAT, "équipement en combat")
  local id = tonumber(l:match("item:(%d+)"))
  for s = 1, 16 do
    if BAG[s] and BAG[s][1] == id then
      BAG[s] = WORN[slot] and { WORN[slot], 1 } or nil
      WORN[slot] = id
      if KIND[id][2] == 20 and WORN[17] then for k = 1, 16 do if not BAG[k] then BAG[k] = { WORN[17], 1 }; WORN[17] = nil break end end end
      FireEvent("PLAYER_EQUIPMENT_CHANGED", slot)
      return
    end
  end
end
local LURE
C_Item.GetWeaponEnchantInfo = function() return LURE and { { hasEnchant = true, enchantType = 2, timeLeft = LURE * 1000 } } or {} end
C_Spell = C_Spell or {}
C_Spell.GetSpellName = function(id) return (id == 7620 or id == 18248) and "Pêche" or "Autre" end

-- Métiers, zone, réglages du jeu, touches
local RANK = 225
GetProfessions = function() return 1, nil, nil, 4 end
GetProfessionInfo = function(i)
  if i == 1 then return "Couture", 1, 300, 300, 0, 0, 197 end
  local plus = (WORN[16] == 19970 and 35 or 0) + (WORN[1] == 19972 and 5 or 0) + (LURE and 75 or 0)
  return "Pêche", 1, RANK, 300, 0, 0, 356, plus
end
local MAP = 1446
C_Map = C_Map or {}
C_Map.GetBestMapForUnit = function() return MAP end
C_Map.GetMapInfo = function(id) return { mapID = id, mapType = 3, parentMapID = 1414, name = "Carte" } end
local CV = { SoftTargetInteract = "1", SoftTargetInteractArc = "0", SoftTargetInteractRange = "10", Sound_MusicVolume = "0.4", Sound_AmbienceVolume = "0.6", Sound_EnableSoundWhenGameIsInBG = "0" }
C_CVar = C_CVar or {}
local oldGet, oldSet = C_CVar.GetCVar, C_CVar.SetCVar
C_CVar.GetCVar = function(n) if CV[n] then return CV[n] end return oldGet and oldGet(n) end
C_CVar.SetCVar = function(n, v) if CV[n] then assert(not COMBAT, "réglage changé en combat"); CV[n] = v return true end return oldSet and oldSet(n, v) end
local KEY = "F"
GetBindingKey = function(a) if a == "INTERACTTARGET" then return KEY end end
GetBindingText = function(k) return k end
local BOUND = {}
SetOverrideBinding = function(_, _, k, a) assert(not COMBAT); BOUND[k] = a end
SetOverrideBindingClick = function(_, _, k, b) assert(not COMBAT); BOUND[k] = "CLICK " .. b end
ClearOverrideBindings = function() assert(not COMBAT, "touche rendue trop tard"); BOUND = {} end
local SOFT
UnitExists = function(u) return u == "softinteract" and SOFT ~= nil or u == "player" end
UnitIsGameObject = function() return SOFT == "objet" end
CheckInteractDistance = function() return true end
local SAID = {}

ns = LoadAddon("FORGEVER")
local fails = 0
local function check(label, ok, why) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why ~= nil) and (" · " .. tostring(why)) or "")); if not ok then fails = fails + 1 end end
ns.Notice = function(t) SAID[#SAID + 1] = t end
local function tickAll() NOW = NOW + 1; RunTimers() end
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
local function st() return (ns._Fish.state()) end
local function win() return (select(2, ns._Fish.state())) end
local function but() return (select(3, ns._Fish.state())) end

check("sans canne : ni fenêtre, ni touche prise", not win() and not BOUND.F)
ns:FishToggle()
check("aucune canne : dit simplement", SAID[#SAID]:find("Aucune canne", 1, true))
BAG = { { 6256, 1 }, { 19970, 1 }, { 19972, 1 }, { 6529, 5 }, { 6532, 3 }, { 6533, 2 } }
ns:FishToggle(); tickAll()
check("la meilleure canne et le chapeau", WORN[16] == 19970 and WORN[1] == 19972, tostring(WORN[16]) .. " " .. tostring(WORN[1]))
check("la fenêtre s'ouvre, la touche d'interaction sert à pêcher", win() and win()._shown and BOUND.F == "CLICK FORGEVERPeche")
check("musique et ambiance coupées", CV.Sound_MusicVolume == "0" and CV.Sound_AmbienceVolume == "0" and CV.Sound_EnableSoundWhenGameIsInBG == "1")
check("portée de la touche d'interaction : pas changée tant que rien n'est à l'eau", CV.SoftTargetInteractRange == "10")

-- Tanaris demande 300 : 225 + 40 = 265, la petite verroterie (+25) ne suffit pas, la moyenne (+75) oui
check("appât : le plus petit qui suffit ici", st() == "lure" and but()._attr.item == "item:6532" and but()._attr["target-slot"] == 16, tostring(st()) .. " " .. tostring(but()._attr.item))
but():GetScript("PostClick")(but())
check("appât en cours : l'appui suivant n'annule rien", st() == "wait" and but()._attr.type1 == nil)
LURE = 600; tickAll()
check("appât posé : on peut lancer", st() == "cast" and but()._attr.type1 == "spell" and but()._attr.spell == "Pêche" and but()._attr.item == nil)
check("temps d'appât affiché", (win().lure._text or ""):find("10 min", 1, true), win().lure._text)

FireEvent("UNIT_SPELLCAST_CHANNEL_START", "player", "g", 18248)
check("ligne à l'eau : la même touche ramène", st() == "reel" and BOUND.F == "INTERACTTARGET" and CV.SoftTargetInteractRange == "30" and CV.SoftTargetInteract == "3")
FireEvent("UNIT_SPELLCAST_CHANNEL_STOP", "player", "g", 18248)
check("poisson pris : elle relance, et la portée est rendue", BOUND.F == "CLICK FORGEVERPeche" and CV.SoftTargetInteractRange == "10" and CV.SoftTargetInteract == "1" and CV.SoftTargetInteractArc == "0")
FireEvent("UNIT_SPELLCAST_CHANNEL_START", "player", "g", 999)
check("un autre sort canalisé : rien", st() == "cast")

SOFT = "pnj"; FireEvent("PLAYER_SOFT_INTERACT_CHANGED"); tickAll()
check("quelqu'un tout près : la touche sert à lui parler", st() == "talk" and BOUND.F == "INTERACTTARGET")
SOFT = "objet"; tickAll(); check("un objet tout près : elle pêche", st() == "cast")
SOFT = nil

-- Les eaux où tu es
LURE = nil; MAP = 1411; tickAll()
check("eaux faciles : pas d'appât gaspillé", st() == "cast" and (win().lure._text or ""):find("Aucun poisson", 1, true), win().lure._text)
ns:SetConfort("pecheAppat", "always"); tickAll()
check("réglage « toujours » : le plus petit appât", st() == "lure" and but()._attr.item == "item:6529", but()._attr.item)
ns:SetConfort("pecheAppat", "off"); MAP = 1446; tickAll()
check("réglage « jamais » : il prévient que des poissons s'échappent", st() == "cast" and (win().lure._text or ""):find("il faut 300", 1, true), win().lure._text)
ns:SetConfort("pecheAppat", "need")
MAP = 1452; tickAll(); check("eaux inconnues : rien d'inventé", st() == "cast" and win().lure._text == "", win().lure._text)
MAP = 1446

-- Combat : tout est rendu avant, rien ne bouge pendant
FireEvent("UNIT_SPELLCAST_CHANNEL_START", "player", "g", 7620)
FireEvent("PLAYER_REGEN_DISABLED"); COMBAT = true
check("combat : touche, fenêtre et réglages rendus", next(BOUND) == nil and not win()._shown and CV.SoftTargetInteractRange == "10" and CV.Sound_MusicVolume == "0.4" and CV.Sound_EnableSoundWhenGameIsInBG == "0")
FireEvent("UNIT_SPELLCAST_CHANNEL_STOP", "player", "g", 7620); FireEvent("BAG_UPDATE_DELAYED"); tickAll()
ns:FishToggle(); check("combat : il ne change pas d'arme", WORN[16] == 19970)
COMBAT = false; FireEvent("PLAYER_REGEN_ENABLED"); tickAll()
check("fin du combat : la pêche reprend", win()._shown and BOUND.F ~= nil)

-- Une autre touche
ns.FishKey()
local c = WFOLieux_pecheTouche
c:GetScript("OnKeyDown")(c, "LSHIFT")
check("Maj seule : il attend la suite", c._shown)
IsShiftKeyDown = function() return true end
c:GetScript("OnKeyDown")(c, "G")
IsShiftKeyDown = function() return false end
check("touche choisie : prise à la place de F", not c._shown and BOUND["SHIFT-G"] and not BOUND.F, ns.db.pecheTouche)
ns.FishKey(); c:GetScript("OnKeyDown")(c, "ESCAPE")
check("Échap : rien ne change", ns.db.pecheTouche == "SHIFT-G")

-- Ranger la canne
ns:FishToggle(); tickAll()
check("canne rangée : arme, bouclier et casque remis", WORN[16] == 1002 and WORN[17] == 1003 and WORN[1] == 1010, tostring(WORN[16]) .. tostring(WORN[17]) .. tostring(WORN[1]))
check("la touche, la fenêtre et le son sont rendus", next(BOUND) == nil and not win()._shown and CV.Sound_MusicVolume == "0.4" and CV.Sound_AmbienceVolume == "0.6")

-- Canne équipée à la main : pareil, et les armes d'avant sont connues
C_Item.EquipItemByName(link(6256), 16); tickAll()
check("canne équipée à la main : la fenêtre s'ouvre", win()._shown)
win().close:GetScript("OnClick")(win().close)
check("fenêtre fermée : la touche est rendue", not win()._shown and next(BOUND) == nil)
ns:FishToggle(); tickAll()
check("et l'arme d'avant revient quand même", WORN[16] == 1002 and WORN[17] == 1003)
KEY, ns.db.pecheTouche = nil, nil
C_Item.EquipItemByName(link(6256), 16); tickAll()
check("aucune touche : il demande d'en choisir une", next(BOUND) == nil and (win().line._text or ""):find("Choisis", 1, true), win().line._text)
ns:SetConfort("peche", false); tickAll()
check("option coupée : plus rien", not win()._shown)

print(fails == 0 and "OK: pêche" or ("FAIL: " .. fails .. " échec(s)"))
if fails > 0 then os.exit(1) end
