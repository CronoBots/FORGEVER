-- Barre de bijoux : apparition, boutons réglés une fois pour toutes, changement au survol, attente de la fin du combat
dofile("tools/test/test_drakotan.lua")
local fails = 0
local function check(label, ok, extra) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and extra ~= nil) and (" : " .. tostring(extra)) or "")); if not ok then fails = fails + 1 end end
local COMBAT = false
InCombatLockdown = function() return COMBAT end
local F = MockFrame
F.SetAttribute = function(s, k, v) assert(not COMBAT, "attribut changé en combat : " .. k); if not rawget(s, "_attr") then s._attr = {} end s._attr[k] = v end
F.GetAttribute = function(s, k) return rawget(s, "_attr") and s._attr[k] or nil end
-- Bijoux : { nom, qualité, niveau d'objet, niveau requis }
local IT = { [11815] = { "Main de justice", 3, 58, 53 }, [13965] = { "Œil de la bête", 3, 60, 55 }, [19406] = { "Croc de Drake", 4, 75, 60 }, [99001] = { "Trop haut", 4, 90, 70 }, [4306] = { "Étoffe de soie", 1, 1, 0 } }
local function link(id) return "|cffffffff|Hitem:" .. id .. "::::::::60:::::|h[" .. IT[id][1] .. "]|h|r" end
local WORN = { [13] = 11815, [14] = nil }
local BAG = { { 4306 } }
GetInventoryItemID = function(_, s) return WORN[s] end
GetInventoryItemLink = function(_, s) return WORN[s] and link(WORN[s]) end
GetInventoryItemTexture = function(_, s) return WORN[s] end
GetInventoryItemCooldown = function() return 10, 120, 1 end
NUM_BAG_SLOTS = 0
C_Container = C_Container or {}
C_Container.GetContainerNumSlots = function(b) return b == 0 and 16 or 0 end
C_Container.GetContainerItemID = function(_, s) return BAG[s] and BAG[s][1] end
C_Container.GetContainerItemInfo = function(b, s) local x = b == 0 and BAG[s]; return x and { itemID = x[1], hyperlink = link(x[1]), quality = IT[x[1]][2], stackCount = 1, iconFileID = x[1] } end
C_Container.GetContainerItemCooldown = function() return 0, 0, 1 end
local function idOf(l) return tonumber(l) or tonumber(tostring(l):match("item:(%d+)")) end
C_Item.GetItemInfoInstant = function(l) local id = idOf(l); if IT[id] then return id, "", "", id == 4306 and "" or "INVTYPE_TRINKET", id, id == 4306 and 7 or 4, 0 end end
local old = C_Item.GetItemInfo
C_Item.GetItemInfo = function(l) local x = IT[idOf(l)]; if x then return x[1], link(idOf(l)), x[2], x[3], x[4] end return old and old(l) end
C_Item.GetItemIconByID = function(l) return idOf(l) end
local DB = ns.DBItem
ns.DBItem = function(id) if IT[id] then return nil end return DB(id) end
local equipped = {}
C_Item.EquipItemByName = function(l, slot)
  assert(not COMBAT, "équipement en combat")
  local id = idOf(l); equipped[#equipped + 1] = id .. ">" .. slot
  for s = 1, 16 do if BAG[s] and BAG[s][1] == id then BAG[s] = WORN[slot] and { WORN[slot] } or nil; WORN[slot] = id; break end end
  FireEvent("PLAYER_EQUIPMENT_CHANGED", slot)
end
FireEvent("PLAYER_LOGIN"); for _ = 1, 20 do RunTimers() end
local X = ns._Trinkets
check("coupée au départ (12/12/2026 : demandé par le joueur)", not ns:ConfortOn("trinketBar") and not (X.bar() and X.bar():IsShown()))
ns:SetConfort("trinketBar", true); for _ = 1, 3 do RunTimers() end
check("rien à changer : pas de barre", not (X.bar() and X.bar():IsShown()))
BAG[2], BAG[3], BAG[4] = { 13965 }, { 19406 }, { 99001 }
FireEvent("BAG_UPDATE_DELAYED"); RunTimers()
check("un autre bijou dans les sacs : la barre apparaît", X.bar() and X.bar():IsShown())
check("deux boutons : emplacements 13 et 14", X.slots[13]:GetAttribute("item") == "13" and X.slots[14]:GetAttribute("item") == "14" and X.slots[13]:GetAttribute("type1") == "item")
local l = ns._BagTrinkets()
check("les bijoux que tu peux porter, le meilleur d'abord", #l == 2 and l[1].id == 19406 and l[2].id == 13965, #l)
X.slots[13]:GetScript("OnEnter")(X.slots[13])
check("au survol : ceux de tes sacs", X.fly() and X.fly():IsShown() and X.fly().b[1].x.id == 19406)
local b = X.fly().b[1]
b:GetScript("OnClick")(b, "LeftButton")
check("clic : à gauche", WORN[13] == 19406 and equipped[1] == "19406>13", equipped[1])
check("la liste se ferme", not X.fly():IsShown())
for _ = 1, 3 do RunTimers() end
check("l'ancien est dans les sacs, la barre reste", X.bar():IsShown() and (function() for _, t in ipairs(ns._BagTrinkets()) do if t.id == 11815 then return true end end end)())
X.slots[14]:GetScript("OnEnter")(X.slots[14])
local function pick(id) for _, t in ipairs(X.fly().b) do if t.x and t.x.id == id then return t end end end
b = pick(13965); b:GetScript("OnClick")(b, "RightButton")
check("clic droit : à droite", WORN[14] == 13965, WORN[14])
-- Emplacement vide : rien à utiliser
local held = WORN[14]; WORN[14] = nil; FireEvent("PLAYER_EQUIPMENT_CHANGED", 14); for _ = 1, 3 do RunTimers() end
check("emplacement vide : le bouton ne fait rien", X.slots[14]:GetAttribute("type1") == nil and X.slots[13]:GetAttribute("type1") == "item")
WORN[14] = held; FireEvent("PLAYER_EQUIPMENT_CHANGED", 14); for _ = 1, 3 do RunTimers() end
check("rempli : il sert de nouveau", X.slots[14]:GetAttribute("type1") == "item")
-- Le combat commence pendant que la barre est déplacée : elle est posée là où elle est
local stops = 0
X.bar().StartMoving, X.bar().StopMovingOrSizing = function() end, function() assert(not COMBAT, "déplacement en combat"); stops = stops + 1 end
X.slots[13]:GetScript("OnDragStart")(X.slots[13])
FireEvent("PLAYER_REGEN_DISABLED")
check("combat pendant un déplacement : la barre est lâchée", stops == 1 and X.bar().moving == false and type(ns.db.confortPos.bijoux) == "table", stops)
-- En combat
COMBAT = true; FireEvent("PLAYER_REGEN_DISABLED")
X.slots[13]:GetScript("OnEnter")(X.slots[13])
check("en combat : la liste s'ouvre aussi", X.fly():IsShown() and pick(11815))
b = pick(11815); b:GetScript("OnClick")(b, "LeftButton")
check("en combat : le choix attend", WORN[13] == 19406 and X.waiting()[13] and X.slots[13].next:IsShown())
COMBAT = false; FireEvent("PLAYER_REGEN_ENABLED"); for _ = 1, 3 do RunTimers() end
check("fin du combat : il est mis", WORN[13] == 11815 and not X.waiting()[13] and not X.slots[13].next:IsShown(), WORN[13])
BAG = { { 4306 } }; FireEvent("BAG_UPDATE_DELAYED"); for _ = 1, 3 do RunTimers() end
check("plus rien à changer : la barre s'en va", not X.bar():IsShown())
BAG[2] = { 13965 }; FireEvent("BAG_UPDATE_DELAYED"); for _ = 1, 3 do RunTimers() end
ns:SetConfort("trinketSize", 125); for _ = 1, 3 do RunTimers() end
check("sa taille", X.bar():IsShown())
ns:SetConfort("trinketBar", false); for _ = 1, 3 do RunTimers() end
check("réglage coupé : plus de barre", not X.bar():IsShown())

---------------------------------------------------------------------------
-- Le sort d'un buff manquant brille
---------------------------------------------------------------------------
local NAMES = { [1243] = "Robustesse", [14752] = "Esprit divin", [585] = "Châtiment" }
C_Spell = C_Spell or {}; C_Spell.GetSpellName = function(id) return NAMES[id] end
local ACT = { [1] = { "spell", 585 }, [2] = { "macro", 1243, "spell" }, [13] = { "spell", 1243 }, [14] = { "spell", 14752 } }
GetActionInfo = function(s) if ACT[s] then return ACT[s][1], ACT[s][2], ACT[s][3] end end
for i = 1, 3 do local a = CreateFrame("Button", "ActionButton" .. i, UIParent); a.action = i; a.IsVisible = function() return true end; a:SetSize(36, 36)
  _G["ActionButton" .. i] = a end
ns:SetConfort("buffBar", true); RunTimers() -- (nouveauté, coupée au départ)
ns.BuffGlow({ ["Robustesse"] = true })
local g, n = ns._Glows()
check("le sort oublié brille, même dans une macro", n == 1 and g[1]:IsShown(), n)
ns.BuffGlow({ ["Esprit divin"] = true }); g, n = ns._Glows()
check("pas dans une barre visible : rien", n == 0 and not g[1]:IsShown(), n)
ActionButton3.action = 14; FireEvent("ACTIONBAR_PAGE_CHANGED"); RunTimers(); g, n = ns._Glows()
check("la barre change de page : il brille", n == 1 and g[1]:IsShown(), n)
ns.BuffGlow({}); g, n = ns._Glows()
check("buff posé : plus de lueur", n == 0 and not g[1]:IsShown())
ns.BuffGlow({ ["Robustesse"] = true }); ns:SetConfort("buffBar", false); g, n = ns._Glows()
check("réglage coupé : plus de lueur", n == 0)
print(fails == 0 and "TOUT EST BON" or (fails .. " échec(s)"))
os.exit(fails == 0 and 0 or 1)
