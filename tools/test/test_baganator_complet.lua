-- Baganator et Syndicator en entier (12/12/2026) : cadre des ensembles, « LqE », repères dans la banque, recherche
-- (mots-clés, niveaux, & | !), sacs des autres personnages, courrier, monnaies, options des quantités, oublier un
-- personnage, objets cherchés déplacés d'un clic
dofile("tools/test/wowmock.lua")
PLAYER = { class = "WARRIOR", level = 60, faction = "Horde", name = "Test" }
local cf = MockFrame.new("ContainerFrame1"); cf._id = 0; cf.size = 3
for j = 1, 3 do local b = MockFrame.new("ContainerFrame1Item" .. j); b._id = j end
ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
-- (nouveautés de la 3.10, coupées au départ : allumées pour le test)
for _, k in ipairs({ "bagIlvl", "bagGreyJunk", "bagUnusable", "bagFade", "bagAltSame", "bagSetMark", "bagBoE" }) do ns:SetConfort(k, true) end
RunTimers()
local fails = 0
local function check(label, ok, why) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why ~= nil) and (" · " .. tostring(why)) or "")); if not ok then fails = fails + 1 end end

-- Objets : une armure liée quand équipée (pas encore liée), un objet gris, la même armure déjà liée
local gear
do
  local ids = {}
  for id in pairs(ns.ITEMS_DB) do ids[#ids + 1] = id end
  table.sort(ids)
  for _, id in ipairs(ids) do local d = ns.DBItem(id); if d.loc == "INVTYPE_HEAD" and d.cls == 4 then gear = id break end end
end
check("une pièce de tête pour l'essai", gear ~= nil)
BAGS[0][1], BAGS[0][2], BAGS[0][3] = LINK(gear), LINK(6948), LINK(gear)
local ITEMS = { [1] = { id = gear, bound = false }, [2] = { id = 6948, bound = true, quality = 0, count = 4 }, [3] = { id = gear, bound = true } }
C_Container.GetContainerItemInfo = function(bag, slot)
  if bag == 6 then
    return slot == 1 and { hyperlink = LINK(gear), itemID = gear, isBound = false, stackCount = 1, quality = 3, iconFileID = 1 } or nil
  end
  local l, x = BAGS[bag] and BAGS[bag][slot], ITEMS[slot]
  return l and x and { hyperlink = l, itemID = x.id, isBound = x.bound, stackCount = x.count or 1, quality = x.quality or 3, iconFileID = 134400 + slot } or nil
end
-- Infos du jeu : nom, qualité, niveau, type, sous-type, emplacement, prix, liaison
C_Item.GetItemInfo = function(id)
  id = tonumber(id) or tonumber(tostring(id):match("item:(%d+)"))
  if id == gear then return "Casque du test", nil, 3, 62, 55, "Armure", "Plaques", 1, "INVTYPE_HEAD", 1, 5000, 4, 4, 2 end
  if id == 6948 then return "Pierre de foyer", nil, 0, 1, 1, "Divers", "Camelote", 1, "", 1, 0, 15, 0, 1 end
  return nil
end
C_Item.GetDetailedItemLevelInfo = function(id) return (tonumber(tostring(id):match("item:(%d+)")) or tonumber(id)) == gear and 62 or nil end
INVTYPE_HEAD = "Tête"
ns.EquipmentSetItemIDs = function() return { [gear] = true } end

-- Textures et textes créés sur les boutons des sacs
local made = {}
local realCreate = MockFrame.CreateTexture
local function watch(b, j)
  made[j] = { tex = {}, fs = {} }
  rawset(b, "CreateTexture", function(self) local t = realCreate(self); table.insert(made[j].tex, t); return t end)
  rawset(b, "CreateFontString", function(self) local t = MockFrame.new(); table.insert(made[j].fs, t); return t end)
end
for j = 1, 3 do watch(_G["ContainerFrame1Item" .. j], j) end
-- (module Sacs chargé après le cœur : une autre aide dessine sur la case avant lui, ses dessins sont un rang plus loin)
local function setMark(j)
  local t = made[j].tex
  for _, o in ipairs({ 0, 1 }) do if t[5 + o] and t[5 + o]._shown and t[8 + o] and t[8 + o]._shown and not (o == 0 and t[9] and t[9]._shown) then return true end end
  return false
end
local function boe(j) local f = made[j].fs[2]; return f and f._shown and f._text end

cf:Show(); RunTimers()
check("cadre bleu sur les pièces d'un ensemble", setMark(1) and setMark(3))
check("pas de cadre sur un objet hors ensemble", not setMark(2))
check("« LqE » sur la pièce pas encore liée", boe(1) == "LqE", boe(1))
check("pas de « LqE » sur la même pièce déjà liée", not boe(3))
ns:SetConfort("bagSetMark", false); ns:SetConfort("bagBoE", false); RunTimers()
check("options coupées : ni cadre ni « LqE »", not setMark(1) and not boe(1))
ns:SetConfort("bagSetMark", true); ns:SetConfort("bagBoE", true); RunTimers()

-- Banque : les cases de l'onglet affiché ont les mêmes repères
BankFrame = MockFrame.new("BankFrame")
BankPanel = MockFrame.new("BankPanel")
local bb = MockFrame.new()
rawset(bb, "GetBankTabID", function() return 6 end)
rawset(bb, "GetContainerSlotID", function() return 1 end)
watch(bb, 9)
rawset(BankPanel, "EnumerateValidItems", function() local done = false; return function() if not done then done = true; return bb end end end)
BankFrame._shown, BankPanel._shown = true, true
FireEvent("BANKFRAME_OPENED"); RunTimers()
check("banque : niveau d'objet sur sa case", made[9].fs[1] and made[9].fs[1]._shown and made[9].fs[1]._text == "62", made[9].fs[1] and made[9].fs[1]._text)
check("banque : cadre de l'ensemble et « LqE »", setMark(9) and boe(9) == "LqE")
ns:SetConfort("bagBankToo", false); RunTimers()
check("banque : rien si l'option est coupée", not setMark(9) and not boe(9) and not made[9].fs[1]._shown)
ns:SetConfort("bagBankToo", true); RunTimers()

-- Recherche
local function m(q) return ns.ItemMatches(gear, "Casque du test", ns.Fold(q)) end
local function g(q) return ns.ItemMatches(6948, "Pierre de foyer", ns.Fold(q)) end
check("recherche : un mot du nom", m("casque") and not g("casque"))
check("recherche : le type du jeu (« armure », « tête »)", m("armure") and m("tête") and m("plaq") and not g("armure"))
check("recherche : niveau exact, au moins, au plus, entre", m("62") and m(">60") and m("<62") and m("60-65") and not m(">63") and not m("<61"))
check("recherche : pas de niveau sur ce qui ne s'équipe pas", not g("<100"))
check("recherche : qualité (bleu, gris)", m("bleu") and m("rare") and g("gris") and not m("gris"))
check("recherche : liaison (lqe, lie)", m("lqe") and m("boe") and g("lie") and not g("lqe"))
check("recherche : ensemble et équipement", m("ensemble") and m("equipement") and not g("ensemble") and not g("gear"))
check("recherche : camelote", g("camelote") and not m("junk"))
check("recherche : & (et), | (ou), ! (sauf)", m("tete&>60") and not m("tete&<50") and m("potion|casque") and g("!lqe") and not m("!lqe"))
check("recherche : vide = tout", m("") and g(""))
C_TooltipInfo.GetItemByID = function(id) if id == 6948 then return { lines = { { leftText = "Pierre de foyer" }, { leftText = "Utiliser : vous ramène à l'auberge." } } } end end
check("recherche : une phrase de l'infobulle", g("utiliser") and g("auberge") and not m("auberge"))

-- Sacs de chaque personnage, case par case
ns:ScanInventory()
local me = ns:MyInventory()
check("sacs gardés case par case", me.bagLayout and me.bagLayout[1] and me.bagLayout[1].slots[1] == gear .. ":1" and me.bagLayout[1].slots[2] == "6948:4",
  me.bagLayout and me.bagLayout[1] and me.bagLayout[1].slots[2])
local inv = ns:Inventories()
inv["Alt Second-"] = { class = "MAGE", faction = "Horde", bags = { [gear] = 1 }, bank = {}, money = 100, t = 1,
  bagLayout = { { name = "Sac à dos", size = 2, slots = { [1] = gear .. ":1" } } } }
inv["Autre Camp-"] = { class = "PRIEST", faction = "Alliance", bags = { [gear] = 2 }, bank = {}, money = 5, t = 1 }
pcall(ns.ShowHub, ns, "bags")
local hub = WFOHubFrame
hub.pbWho, hub.pbWhat, hub.bagView = "Alt Second-", "bags", "list"
ns:ShowHub("bags")
local function rows() local out = {}; for _, r in ipairs(hub.list or {}) do out[#out + 1] = r end; return out end
local found, titled = false, false
for _, r in ipairs(rows()) do
  if r.id == gear then found = true end
  if r.title and tostring(r.title):find("Sacs de", 1, true) then titled = true end
end
check("page : les sacs d'un autre personnage", titled and found)

-- Courrier : ta boîte, et ce que tu envoies à un de tes personnages
GetInboxNumItems = function() return 2, 2 end
GetInboxItem = function(i, j) if i == 1 and j == 1 then return "Pierre", 6948, 1, 5 end if i == 2 and j == 2 then return "Casque", gear, 1, 1 end end
FireEvent("MAIL_INBOX_UPDATE")
check("courrier : ta boîte est comptée", me.mail and me.mail[6948] == 5 and me.mail[gear] == 1)
local c
for _, x in ipairs(ns:ItemCounts(6948)) do if x.who == ns.charKey then c = x end end
check("courrier : dans les quantités", c and c.mail == 5)
GetSendMailItem = function(i) if i == 1 then return "Pierre", 6948, 1, 3 end end
FireEvent("MAIL_SEND_INFO_UPDATE")
ns._MailRecipient("alt")
FireEvent("MAIL_SEND_SUCCESS")
check("courrier : l'envoi à ton personnage est compté chez lui", inv["Alt Second-"].mail and inv["Alt Second-"].mail[6948] == 3)
GetSendMailItem = function(i) if i == 1 then return "Pierre", 6948, 1, 2 end end
FireEvent("MAIL_SEND_INFO_UPDATE"); ns._MailRecipient("Inconnu"); FireEvent("MAIL_SEND_SUCCESS")
check("courrier : l'envoi à quelqu'un d'autre n'est compté nulle part", inv["Alt Second-"].mail[6948] == 3)

-- Infobulle des quantités : options
local function tipText(id)
  local lines = {}
  local tt = { AddDoubleLine = function(_, l, r) lines[#lines + 1] = tostring(l) .. " " .. tostring(r) end, AddLine = function(_, l) lines[#lines + 1] = tostring(l) end }
  ns:AddCountLines(tt, id)
  return table.concat(lines, "\n")
end
check("infobulle : le courrier est dit", tipText(6948):find("courrier", 1, true) ~= nil, tipText(6948))
-- (31/12/2026 : « Possédé » en doré comme les autres noms de ligne ; le lieu puis le nombre, plus de « 1 sacs »)
check("infobulle : « Possédé » en doré, le total en gris", tipText(6948):find("^|cffffd100Possédé|r |cff9a9a9a%(%d+%)|r ") ~= nil, tipText(6948))
check("infobulle : le lieu puis le nombre (« courrier 3 »)", tipText(6948):find("courrier %d+") ~= nil and not tipText(6948):find("%d+ courrier") and not tipText(6948):find("%d+ sacs"), tipText(6948))
check("infobulle : l'autre camp caché par défaut", not tipText(gear):find("Autre", 1, true))
ns:SetConfort("itemCountsAllFactions", true)
check("infobulle : l'autre camp sur demande", tipText(gear):find("Autre", 1, true) ~= nil, tipText(gear))
ns:SetConfort("itemCountsByName", true)
local names = {}
for _, x in ipairs(ns:ItemCounts(gear)) do names[#names + 1] = x.who end
check("infobulle : personnages par ordre alphabétique", names[1] == "Alt Second-" and names[2] == "Autre Camp-", table.concat(names, ","))
ns:SetConfort("itemCountsAllFactions", false); ns:SetConfort("itemCountsByName", false)
ns:SetConfort("itemCountsShift", true)
check("infobulle : seulement avec Maj", tipText(6948) == "")
IsShiftKeyDown = function() return true end
check("infobulle : Maj enfoncé, elle revient", tipText(6948) ~= "")
IsShiftKeyDown = function() return false end
ns:SetConfort("itemCountsShift", false)

-- Monnaies de chaque personnage
C_CurrencyInfo = C_CurrencyInfo or {}
local CUR = { { name = "Honneur", isHeader = true }, { name = "Marque", isHeader = false, quantity = 12, currencyID = 20 }, { name = "Vide", quantity = 0, currencyID = 21 } }
C_CurrencyInfo.GetCurrencyListSize = function() return #CUR end
C_CurrencyInfo.GetCurrencyListInfo = function(i) return CUR[i] end
ns:ScanCurrencies()
check("monnaies : gardées pour ce personnage", me.cur and me.cur[20] == 12 and me.cur[21] == nil)
local lines = {}
local tt = { AddDoubleLine = function(_, l, r) lines[#lines + 1] = tostring(l) .. " " .. tostring(r) end }
ns:AddCurrencyLines(tt, 20)
check("monnaies : rien à dire si toi seul en as", #lines == 0)
inv["Alt Second-"].cur = { [20] = 7 }
ns:AddCurrencyLines(tt, 20)
check("monnaies : chaque personnage dans l'infobulle", #lines == 1 and lines[1]:find("19", 1, true) ~= nil, lines[1])

-- Oublier un personnage (après une question)
local asked
ns.Ask = function(o) asked = o end
ns.ForgetCharacter(ns.charKey)
check("oublier : jamais le personnage en cours", asked == nil)
ns.ForgetCharacter("Autre Camp-")
check("oublier : une question d'abord", asked ~= nil and inv["Autre Camp-"] ~= nil)
asked.onAccept()
check("oublier : il disparaît des listes", inv["Autre Camp-"] == nil)
hub.bagView = "chars"; ns:ShowHub("bags")
local right = false
for _, r in ipairs(rows()) do if r.key == "char:Alt Second-" and r.onRightClick then right = true end end
check("oublier : clic droit sur un personnage de la liste", right)

-- Objets cherchés, déplacés d'un clic
-- (les liens de l essai portent « Objet N » : on cherche par le type du jeu)
local used = {}
C_Container.UseContainerItem = function(b, s) used[#used + 1] = b .. ":" .. s end
C_Bank = C_Bank or {}
C_Bank.FetchPurchasedBankTabData = function() return { { ID = 6, name = "Onglet" } } end
BAGS[6] = {}
check("à la banque : la place est connue", ns.TransferPlace() == "bank")
ns:MoveMatching("bags", ns.Fold("plaques")); RunTimers()
check("à la banque : les casques des sacs sont déposés", #used == 2 and used[1] == "0:1" and used[2] == "0:3", table.concat(used, ","))
used = {}
ns:MoveMatching("bank", ns.Fold("plaques")); RunTimers()
check("à la banque : retirer prend la case de la banque", #used == 1 and used[1] == "6:1", table.concat(used, ","))
BankFrame._shown = false
MerchantFrame = MockFrame.new("MerchantFrame"); MerchantFrame._shown = true
used, asked = {}, nil
ns:MoveMatching("bags", ns.Fold("camelote|plaques")); RunTimers()
check("marchand : une question avant de vendre", asked ~= nil and #used == 0)
check("marchand : les pièces d'un ensemble ne sont pas proposées", asked and #ns:MatchingSlots("sell", ns.Fold("camelote|plaques")) == 1)
if asked then asked.onAccept(); RunTimers() end
check("marchand : seule la pierre est vendue", #used == 1 and used[1] == "0:2", table.concat(used, ","))
MerchantFrame._shown = false
check("ailleurs : rien à déplacer", ns.TransferPlace() == nil)

print(fails == 0 and "BAGANATOR COMPLET OK" or (fails .. " échec(s)"))
if fails > 0 then os.exit(1) end
