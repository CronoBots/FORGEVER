-- Ensembles d'équipement : deux armes qui changent de main, serveur lent, main verrouillée par le joueur ; Fureur, où la spé
-- suit aussi les armes portées sans qu'un talent ait changé
dofile("tools/test/wowmock.lua")
function GetTime() return 1000 + NOW end
PLAYER = { class = "WARRIOR", level = 60, faction = "Horde", name = "Drakotan" }
ns = LoadAddon("FORGEVER")
ns.TraitTrees = function() return { { tab = 1, spent = 10 }, { tab = 2, spent = 41 } } end
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers(); RunTimers()
local fails = 0
local function check(label, ok, extra) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and extra ~= nil) and (" : " .. tostring(extra)) or "")); if not ok then fails = fails + 1 end end
local byLoc = {}
for id in pairs(ns.ITEMS_DB) do
  local d = ns.DBItem(id)
  if d and ns:CanWear(d, 60) and ns:IsOpen(d) and d.q >= 3 then byLoc[d.loc] = byLoc[d.loc] or {}; table.insert(byLoc[d.loc], id) end
end
for _, l in pairs(byLoc) do table.sort(l) end
local X, Y, Z, T = LINK(byLoc.INVTYPE_WEAPON[1]), LINK(byLoc.INVTYPE_WEAPON[2]), LINK(byLoc.INVTYPE_WEAPON[3]), LINK(byLoc.INVTYPE_2HWEAPON[1])
local HEAD = LINK(byLoc.INVTYPE_HEAD[1])

-- Curseur et emplacements ; un emplacement touché reste bloqué le temps de la réponse du serveur
local cursor, lockUntil, LAT = nil, {}, 0
function ClearCursor() cursor = nil end
function CursorHasItem() return cursor ~= nil end
function GetCursorInfo() if cursor then return "item", ns.GetItemID(cursor.link) end end
function SpellIsTargeting() return false end
C_Container.PickupContainerItem = function(b, s) if BAGS[b][s] then cursor = { link = BAGS[b][s], bag = b, slot = s } end end
function PickupInventoryItem(s) if EQUIPPED[s] then cursor = { link = EQUIPPED[s], from = s } end end
function IsInventoryItemLocked(s) return (lockUntil[s] or 0) > NOW end
local function moved() ns:InvalidateCaches("equip"); ns:InvalidateCaches("bags") end
function EquipCursorItem(t)
  if not cursor or IsInventoryItemLocked(t) then return end -- (refusé : l'objet reste à la souris)
  local old = EQUIPPED[t]
  EQUIPPED[t] = cursor.link; lockUntil[t] = NOW + LAT
  if cursor.from then EQUIPPED[cursor.from] = old; lockUntil[cursor.from] = NOW + LAT else BAGS[cursor.bag][cursor.slot] = old end
  cursor = nil; moved()
end
local function wear(mh, oh, bag) EQUIPPED[16], EQUIPPED[17] = mh, oh; BAGS[0] = { bag }; moved() end
for s in pairs(EQUIPPED) do EQUIPPED[s] = nil end
EQUIPPED[1] = HEAD

local KEY = "WARRIOR_FURY"
for _, ms in ipairs({ 0, 250, 700 }) do
  LAT = ms / 1000; NOW = NOW + 10
  wear(Z, X); ns:SaveGearSet(KEY); wear(X, Y, Z)
  SCREEN = {}; ns:WearGearSet(KEY); RunTimers()
  check("main droite vers main gauche, réponse en " .. ms .. " ms", EQUIPPED[16] == Z and EQUIPPED[17] == X and #SCREEN == 1, table.concat(SCREEN, " / "))
  NOW = NOW + 10
  wear(Y, Z); ns:SaveGearSet(KEY); wear(X, Y, Z)
  SCREEN = {}; ns:WearGearSet(KEY); RunTimers()
  check("main gauche vers main droite, réponse en " .. ms .. " ms", EQUIPPED[16] == Y and EQUIPPED[17] == Z and #SCREEN == 1, table.concat(SCREEN, " / "))
end
LAT = 0; NOW = NOW + 10
wear(Z, X); ns:SaveGearSet(KEY); wear(X, Y); ns:Locked()[16] = true
ns:WearGearSet(KEY); RunTimers(); check("main droite verrouillée par le joueur : son arme n'en bouge pas", EQUIPPED[16] == X and EQUIPPED[17] == Y)
ns:Locked()[16] = nil

-- Fureur : changer d'armes n'est pas changer de spé
ns.db.gearSets[ns.charKey] = {}; ns:_SetsTouched()
wear(X, Y); ns:InvalidateCaches("profil"); ns._SetsChanged()
check("deux armes : Fureur", ns:GetProfileKey() == "WARRIOR_FURY", ns:GetProfileKey())
wear(T, nil); FireEvent("PLAYER_EQUIPMENT_CHANGED", 16); RunTimers()
check("arme à deux mains : Fureur (deux mains)", ns:GetProfileKey() == "WARRIOR_FURY_2H", ns:GetProfileKey())
FireEvent("PLAYER_ENTERING_WORLD"); RunTimers()
check("portail ensuite : aucun ensemble créé", next(ns.db.gearSets[ns.charKey]) == nil)
if fails > 0 then print("LUA ERROR " .. fails .. " échec(s)"); os.exit(1) end
