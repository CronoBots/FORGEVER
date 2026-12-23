-- Rotation des bijoux (24/12/2026) : une liste de priorité, hors combat seulement, sans toucher aux bijoux hors de la liste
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
local NOW, CD = 1000, {} -- recharges par bijou : { début, durée, 1 } ; rien : pas de recharge
GetTime = function() return NOW end
GetInventoryItemCooldown = function(_, s) local c = WORN[s] and CD[WORN[s]]; if c then return c[1], c[2], c[3] end return 0, 0, 1 end
NUM_BAG_SLOTS = 0
C_Container = C_Container or {}
C_Container.GetContainerNumSlots = function(b) return b == 0 and 16 or 0 end
C_Container.GetContainerItemID = function(_, s) return BAG[s] and BAG[s][1] end
C_Container.GetContainerItemInfo = function(b, s) local x = b == 0 and BAG[s]; return x and { itemID = x[1], hyperlink = link(x[1]), quality = IT[x[1]][2], stackCount = 1, iconFileID = x[1] } end
C_Container.GetContainerItemCooldown = function(_, s) local c = BAG[s] and CD[BAG[s][1]]; if c then return c[1], c[2], c[3] end return 0, 0, 1 end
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
local SHIFT, CAST, DEAD = false, nil, false
IsShiftKeyDown = function() return SHIFT end
UnitCastingInfo = function() return CAST end
UnitChannelInfo = function() return nil end
UnitIsDeadOrGhost = function() return DEAD end
CursorHasItem = function() return false end
FireEvent("PLAYER_LOGIN"); for _ = 1, 20 do RunTimers() end
local X = ns._Trinkets
local function settle() for _ = 1, 6 do RunTimers() end end
-- (le clic du jeu sur un bouton sécurisé, puis ce que l'addon y a accroché)
local function click(slot) for _, fn in ipairs(X.slots[slot]._hooks.OnClick or {}) do fn(X.slots[slot], "LeftButton") end end
-- A = 19406 (à utiliser, 2 min), B = 13965 (à utiliser), P = 11815 (sans effet à utiliser)
local A, B, P = 19406, 13965, 11815
WORN = { [13] = A, [14] = P }; BAG = { { 4306 }, { B } }
ns:SetConfort("trinketBar", true); settle()
check("rotation coupée d'office", ns.ConfortRow("trinketQueue").def == false and not ns:ConfortOn("trinketQueue"))
check("coupée : Maj-clic ne fait rien, aucun rang affiché", X.toggle(A) == nil and #X.queue() == 0 and X.slots[13]:GetAttribute("shift-type1") == nil)
CD[A] = { NOW - 60, 120, 1 }; FireEvent("BAG_UPDATE_COOLDOWN"); settle()
check("coupée : un bijou en recharge n'est pas changé", WORN[13] == A and #equipped == 0)
ns:SetConfort("trinketQueue", true); settle()
check("allumée, liste vide : rien ne bouge", WORN[13] == A and #equipped == 0)
check("allumée : Maj-clic sur un bijou porté ne l'utilise plus", X.slots[13]:GetAttribute("shift-type1") == "none" and X.slots[13]:GetAttribute("type1") == "item")
-- La liste : Maj-clic
SHIFT = true; click(13); SHIFT = false
check("Maj-clic sur le bijou porté : premier de la liste, son rang affiché", X.queue()[1] == A and X.slots[13].rank:GetText() == "1", X.slots[13].rank:GetText())
settle()
check("seul dans la liste et en recharge : rien à mettre à sa place", WORN[13] == A and #equipped == 0)
X.slots[13]:GetScript("OnEnter")(X.slots[13])
local function pick(id) for _, t in ipairs(X.fly().b) do if t.x and t.x.id == id then return t end end end
SHIFT = true; local b = pick(B); b:GetScript("OnClick")(b, "LeftButton"); SHIFT = false
check("Maj-clic dans les sacs : ajouté à la liste, pas équipé par le clic", X.queue()[2] == B and #equipped == 0)
settle()
check("A en recharge pour une minute, B prêt : B prend sa place", WORN[13] == B and equipped[1] == B .. ">13", equipped[1])
check("le bijou hors de la liste n'a pas bougé", WORN[14] == P)
-- A redevient prêt : il reprend sa place (premier de la liste)
equipped = {}
CD[A] = { NOW - 100, 120, 1 }; NOW = NOW + 5; settle(); ns._TrinketRotate(); settle()
check("A prêt dans moins de 30 s : il revient", WORN[13] == A and equipped[1] == A .. ">13", equipped[1])
-- Tu utilises A : il reste le temps de son effet, puis B le remplace
equipped = {}
CD[A] = { NOW, 120, 1 }; FireEvent("BAG_UPDATE_COOLDOWN"); settle()
check("A vient de servir : on n'y touche pas pendant 30 s", WORN[13] == A and #equipped == 0)
NOW = NOW + 31; ns._TrinketRotate(); settle()
check("30 s après : B le remplace", WORN[13] == B, WORN[13])
-- Effet en cours (la recharge n'a pas commencé) : on n'y touche pas
equipped = {}
CD[A] = nil; CD[B] = { 0, 0, 0 }; ns._TrinketRotate(); settle()
check("effet en cours sur le bijou porté : pas de changement, même si A est prêt", WORN[13] == B and #equipped == 0)
CD[B] = nil
-- En combat, mort, en train de lancer un sort : jamais
CD[B] = { NOW - 60, 120, 1 }
COMBAT = true; ns._TrinketRotate(); check("en combat : jamais", WORN[13] == B and #equipped == 0); COMBAT = false
DEAD = true; ns._TrinketRotate(); check("mort : jamais", #equipped == 0); DEAD = false
CAST = "Tir assuré"; ns._TrinketRotate(); check("pendant un sort : jamais", #equipped == 0); CAST = nil
FireEvent("PLAYER_REGEN_ENABLED"); settle()
check("à la fin du combat : A, prêt, reprend la place de B en recharge", WORN[13] == A, WORN[13])
CD[B] = nil
-- Un bijou que tu mets toi-même reste, jusqu'à ce qu'il ait servi
equipped = {}
X.slots[13]:GetScript("OnEnter")(X.slots[13]); b = pick(B); b:GetScript("OnClick")(b, "LeftButton"); settle()
check("tu mets B toi-même (A, prioritaire, est prêt) : B reste", WORN[13] == B and #equipped == 1, table.concat(equipped, " "))
NOW = NOW + 60; ns._TrinketRotate(); settle()
check("… une minute plus tard aussi", WORN[13] == B)
CD[B] = { NOW, 120, 1 }; ns._TrinketRotate(); NOW = NOW + 31; ns._TrinketRotate(); settle()
check("… il a servi : la rotation reprend, A revient", WORN[13] == A, WORN[13])
CD[B] = nil
-- Deux emplacements dans la rotation, bijou sans effet en dernier recours
WORN = { [13] = A, [14] = P }; BAG = { { 4306 }, { B } }; FireEvent("BAG_UPDATE_DELAYED"); settle()
SHIFT = true; click(14); SHIFT = false
check("liste : A, B, puis le bijou sans effet", table.concat(X.queue(), ",") == A .. "," .. B .. "," .. P)
equipped = {}; settle()
check("A et B prêts : A reste, B remplace le bijou sans effet", WORN[13] == A and WORN[14] == B, tostring(WORN[13]) .. "/" .. tostring(WORN[14]))
CD[A] = { NOW - 40, 120, 1 }; ns._TrinketRotate(); settle()
check("A en recharge : le bijou sans effet prend sa place, B ne bouge pas", WORN[13] == P and WORN[14] == B, tostring(WORN[13]) .. "/" .. tostring(WORN[14]))
equipped = {}; ns._TrinketRotate(); ns._TrinketRotate(); settle()
check("stable : aucun va-et-vient", #equipped == 0, table.concat(equipped, " "))
local scans, oEach = 0, ns.ConfortEachBagSlot
ns.ConfortEachBagSlot = function(...) scans = scans + 1; return oEach(...) end
for _ = 1, 20 do ns._TrinketRotate() end
check("vingt coups d'œil sans rien de changé : les sacs ne sont relus qu'une fois au plus", scans <= 1, scans)
ns.ConfortEachBagSlot = oEach
-- Retirer de la liste ; état d'une recharge
SHIFT = true; click(14); SHIFT = false
check("Maj-clic de nouveau : retiré, rang effacé", table.concat(X.queue(), ",") == A .. "," .. P and X.slots[14].rank:GetText() == "")
local st = ns._TrinketState
check("états : prêt, vient de servir, en recharge, bientôt prêt, 30 s d'équipement, sans réponse du jeu",
  st(0, 0, 1) == "ready" and st(NOW - 5, 120, 1) == "fresh" and st(NOW - 60, 300, 1) == "wait" and st(NOW - 100, 120, 1) == "ready" and st(NOW - 2, 30, 1) == "ready" and st(nil) == "fresh")
ns:SetConfort("trinketQueue", false); settle()
equipped = {}; CD[P] = { NOW - 60, 120, 1 }; FireEvent("BAG_UPDATE_COOLDOWN"); settle()
check("coupée de nouveau : plus aucun changement, Maj-clic utilise de nouveau", #equipped == 0 and X.slots[13]:GetAttribute("shift-type1") == nil)

print(fails == 0 and "TOUT OK" or (fails .. " échec(s)"))
os.exit(fails == 0 and 0 or 1)
