-- Ensembles : nom et icône choisis, Maj + clic droit qui demande quoi faire (mettre, seulement mettre, garder pour un
-- autre ensemble) et prévient d'une liaison, pièces que tu as pour un emplacement, « tu possèdes mieux » dans l'infobulle
dofile("tools/test/wowmock.lua")
local HOOKS = {}
function hooksecurefunc(name, fn) HOOKS[name] = fn end
function HandleModifiedItemClick() end
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers(); RunTimers()
local fails = 0
local function check(label, ok, extra) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and extra ~= nil) and (" : " .. tostring(extra)) or "")); if not ok then fails = fails + 1 end end
local function said(text) for _, m in ipairs(SCREEN) do if tostring(m):find(text, 1, true) then return true end end return false end

-- Objets de la base portables par un chasseur, du meilleur au moins bon pour sa spé
local KEY = "HUNTER_MM"
local byLoc = {}
for id in pairs(ns.ITEMS_DB) do
  local d = ns.DBItem(id)
  if d and ns:CanWear(d, 60) and ns:IsOpen(d) and d.q >= 3 then byLoc[d.loc] = byLoc[d.loc] or {}; table.insert(byLoc[d.loc], id) end
end
for _, l in pairs(byLoc) do
  table.sort(l, function(a, b)
    local x, y = ns:ScoreItem(LINK(a), { profileKey = KEY, intrinsic = true }) or 0, ns:ScoreItem(LINK(b), { profileKey = KEY, intrinsic = true }) or 0
    if x ~= y then return x > y end return a < b end)
end
local function L(loc, i) return LINK(byLoc[loc][i]) end
local cursor
function ClearCursor() cursor = nil end
function CursorHasItem() return cursor ~= nil end
function GetCursorInfo() if cursor then return "item", ns.GetItemID(cursor.link) end end
function SpellIsTargeting() return false end
C_Container.PickupContainerItem = function(b, s) if BAGS[b][s] then cursor = { link = BAGS[b][s], bag = b, slot = s } end end
C_Container.GetContainerItemLink = function(b, s) return BAGS[b] and BAGS[b][s] end
local function moved() ns:InvalidateCaches("equip"); ns:InvalidateCaches("bags") end
function EquipCursorItem(t)
  if not cursor then return end
  local old = EQUIPPED[t]
  EQUIPPED[t] = cursor.link
  BAGS[cursor.bag][cursor.slot] = old
  cursor = nil; moved()
end

-- Ce que tu portes : le 10e casque, la 5e bague ; ensemble de ta spé et un ensemble à ton nom
EQUIPPED[1], EQUIPPED[5], EQUIPPED[11], EQUIPPED[12] = L("INVTYPE_HEAD", 10), L("INVTYPE_CHEST", 10), L("INVTYPE_FINGER", 5), L("INVTYPE_FINGER", 6)
BAGS[0] = {}
moved()
ns:SetOverride(KEY)
ns:SaveGearSet(KEY)
ns:SaveGearSet("n:Résistance au feu")

-- Nom et icône
local k = ns:RenameGearSet("n:Résistance au feu", "Feu")
check("ensemble à ton nom renommé : nouvelle clé", k == "n:Feu" and ns:GearSet("n:Feu") and not ns:GearSet("n:Résistance au feu") and ns:GearSetName(k) == "Feu")
ns:RenameGearSet(KEY, "Raid")
check("ensemble d'une spé renommé", ns:GearSetName(KEY) == "Raid")
local names = {}; for _, x in ipairs(ns:GearSets()) do names[x.key] = x.name end
check("la liste des ensembles montre les nouveaux noms", names[KEY] == "Raid" and names["n:Feu"] == "Feu")
ns:SaveGearSet(KEY)
check("enregistré à nouveau : le nom reste", ns:GearSetName(KEY) == "Raid")
check("icône par défaut", ns:GearSetIcon(KEY) ~= nil)
local list = ns:PickGearSetIcon(KEY)
check("choix d'icônes : celles du jeu proposées", type(list) == "table" and #list >= 30)
local b = ns._SetIconPicker.buttons[#list]
b._scripts.OnClick(b)
check("clic sur une icône : elle est retenue", ns:GearSetIcon(KEY) == list[#list] and ns:GearSet(KEY).icon == list[#list])
ns:SaveGearSet(KEY)
check("enregistré à nouveau : l'icône reste", ns:GearSet(KEY).icon == list[#list])
ns:RenameGearSet(KEY, "")
check("nom vide : celui de la spé revient", ns:GearSetName(KEY) == ns.SpecShortName(KEY))
-- Question du menu « Nom et icône »
LAST_ASK = nil
ns:EditGearSet("n:Feu")
check("question : le nom actuel à modifier, un bouton pour l'icône", LAST_ASK and LAST_ASK.edit == "Feu" and LAST_ASK.alt ~= nil)

-- Maj + clic droit sur une pièce de tes sacs : une question sous la pièce
ns:SetConfort("setQuick", true)
local NEWHEAD = L("INVTYPE_HEAD", 1)
BAGS[0][1] = NEWHEAD
moved()
local menu
ns._OpenChoiceMenu = function(anchor, entries, onPick) menu = { anchor = anchor, entries = entries, pick = onPick } end
local BAGBTN = CreateFrame("Button")
function BAGBTN:GetBagID() return 0 end
function BAGBTN:GetID() return 1 end
function GetMouseFoci() return { BAGBTN } end
function GetMouseButtonClicked() return "RightButton" end
IsShiftKeyDown = function() return true end
check("le clic des sacs est suivi", type(HOOKS.HandleModifiedItemClick) == "function")
HOOKS.HandleModifiedItemClick(NEWHEAD)
local function has(text) for _, e in ipairs(menu and menu.entries or {}) do if tostring(e[2] or e.header or ""):find(text, 1, true) then return e end end end
check("question sous la pièce, rien de mis tout de suite", menu and menu.anchor == BAGBTN and EQUIPPED[1] ~= NEWHEAD)
check("choix : la mettre et la garder dans l'ensemble de ta spé", has("La mettre et la garder dans") ~= nil)
check("choix : la garder pour un autre ensemble", has("Feu") ~= nil and has("Feu")[1] == "keep:n:Feu")
check("déjà liée : pas d'avertissement", not has("liée à toi"))
-- Pièce pas encore liée, liée quand équipée : prévenu
local GCI = C_Container.GetContainerItemInfo
C_Container.GetContainerItemInfo = function(bg, s) local i = GCI(bg, s); if i then i.isBound = false end return i end
local GII = C_Item.GetItemInfo
C_Item.GetItemInfo = function(l) if l == NEWHEAD then return "Casque", l, 4, 60, 60, "Armure", "Mailles", 1, "INVTYPE_HEAD", 1, 100, 4, 3, 2 end return GII and GII(l) end
menu = nil
HOOKS.HandleModifiedItemClick(NEWHEAD)
check("pas encore liée : « elle sera liée à toi »", has("Elle sera liée à toi") ~= nil)
-- Garder pour l'autre ensemble, sans la mettre
menu.pick("keep:n:Feu")
check("gardée dans « Feu », pas mise", ns:GearSet("n:Feu").s[1] == NEWHEAD and EQUIPPED[1] ~= NEWHEAD and said("gardé dans l'ensemble « Feu »"))
-- La mettre et la garder dans l'ensemble de ta spé
menu.pick("wear"); RunTimers(); RunTimers()
check("mise et gardée dans l'ensemble de ta spé", EQUIPPED[1] == NEWHEAD and ns:GearSet(KEY).s[1] == NEWHEAD)
-- Seulement la mettre : l'ensemble ne change pas
local OLDHEAD = BAGS[0][1]
menu.pick = nil
HOOKS.HandleModifiedItemClick(OLDHEAD)
menu.pick("only"); RunTimers(); RunTimers()
check("seulement mise : l'ensemble garde l'autre", EQUIPPED[1] == OLDHEAD and ns:GearSet(KEY).s[1] == NEWHEAD)
C_Container.GetContainerItemInfo, C_Item.GetItemInfo = GCI, GII
-- Option coupée : rien
ns:SetConfort("setQuick", false); menu = nil
HOOKS.HandleModifiedItemClick(NEWHEAD)
check("option coupée : pas de question", menu == nil)

-- Pièces que tu as pour un emplacement : sacs et banque, la meilleure d'abord
BAGS[0][2] = L("INVTYPE_FINGER", 1)
ns.db.bank = { [ns.charKey] = { L("INVTYPE_FINGER", 3), L("INVTYPE_HEAD", 2) } }
moved()
local own = ns:OwnedForSlot(11)
check("anneaux possédés : sacs puis banque, le meilleur d'abord", #own == 2 and own[1].where == "bags" and own[2].where == "bank" and own[1].score >= own[2].score)
local head = ns:OwnedForSlot(1)
check("casques possédés : celui des sacs et celui de la banque", #head == 2)
local hub = WFOHubFrame or ns._Hub
ns:ShowHub("gear"); hub = WFOHubFrame
hub.selKey, hub.planTab = "slot:11", "detail"; ns:ShowHub("gear")
local dt = {}
for _, l in ipairs(hub.detail.lines or {}) do if l.v:IsShown() then dt[#dt + 1] = (l.k:GetText() or "") .. " = " .. (l.v:GetText() or "") end end
dt = table.concat(dt, " | ")
check("détail de l'emplacement : « Tu as aussi », avec sacs et banque", dt:find("Tu as aussi", 1, true) and dt:find("sacs", 1, true) and dt:find("banque", 1, true) and true, dt)

-- « Tu possèdes mieux » : un anneau moins bon que deux des tiens (dont un dans tes sacs)
local worse = L("INVTYPE_FINGER", 4)
local ob = ns:OwnBetter(worse)
check("anneau moins bon que deux des tiens : tu possèdes mieux (le meilleur des sacs)", ob and ob.link == BAGS[0][2] and ob.where == "bags")
check("le meilleur anneau : rien", ns:OwnBetter(L("INVTYPE_FINGER", 1)) == nil)
check("seule la pièce portée est meilleure : rien (déjà dit)", ns:OwnBetter(L("INVTYPE_CHEST", 15)) == nil)
local lines = {}
local tip = { AddLine = function(_, t) lines[#lines + 1] = t end, AddDoubleLine = function(_, a, b) lines[#lines + 1] = tostring(a) .. " " .. tostring(b) end }
ns:SetConfort("ownBetter", true)
for _, fn in ipairs(ns.TOOLTIP_EXTRA) do pcall(fn, tip, ns.GetItemID(worse), worse, function() end) end
local found = false; for _, t in ipairs(lines) do if tostring(t):find("Tu possèdes mieux", 1, true) then found = true end end
check("infobulle : « Tu possèdes mieux » avec l'option", found)
ns:SetConfort("ownBetter", false); lines = {}
for _, fn in ipairs(ns.TOOLTIP_EXTRA) do pcall(fn, tip, ns.GetItemID(worse), worse, function() end) end
found = false; for _, t in ipairs(lines) do if tostring(t):find("Tu possèdes mieux", 1, true) then found = true end end
check("option coupée : rien", not found)
check("nouveauté coupée au départ", ns.NEW_FEATURES and (function() for _, k in ipairs(ns.NEW_FEATURES) do if k == "ownBetter" then return true end end end)() == true)
print(fails == 0 and "ENSEMBLES : QUESTION, NOM, ICÔNE OK" or (fails .. " ÉCHEC(S)"))
os.exit(fails == 0 and 0 or 1)
