-- Sacs rangés par usage (18/12/2026) : une fenêtre pour tous les sacs, une rubrique par usage (Équipement,
-- Consommables, Quêtes, Artisanat, Autres, Inutile, places libres). Coupée au départ ; allumée, elle remplace les
-- fenêtres de sacs du jeu (la banque reste au jeu), avec les cases du jeu (ContainerFrameItemButtonTemplate).
dofile("tools/test/wowmock.lua")
PLAYER = { class = "WARRIOR", level = 60, faction = "Horde", name = "Test" }
NEW_PLAYER = true
local combat = false
InCombatLockdown = function() return combat end
NUM_TOTAL_EQUIPPED_BAG_SLOTS = 1
-- Contenu : objet, qualité, classe d'objet du jeu ; la case 7 du sac 0 est un objet de quête
local ITEMS = {
  [0] = { { 2589, 1, 7 }, { 13963, 3, 4 }, { 858, 1, 0 }, { 4306, 0, 15 }, { 20000, 1, 15 }, nil, { 5000, 1, 15 } },
  [1] = { { 2592, 1, 7 }, nil, { 12345, 4, 2 } },
}
local CLASS = {}
for _, list in pairs(ITEMS) do for _, x in pairs(list) do CLASS[x[1]] = x[3] end end
C_Container.GetContainerNumSlots = function(b) return b == 0 and 8 or (b == 1 and 4 or 0) end
C_Container.GetContainerItemInfo = function(b, s)
  local x = ITEMS[b] and ITEMS[b][s]
  return x and { itemID = x[1], quality = x[2], iconFileID = 1, stackCount = 1, hyperlink = LINK(x[1]) } or nil
end
C_Container.GetContainerItemQuestInfo = function(b, s) return { isQuestItem = (b == 0 and s == 7) } end
C_Item = C_Item or {}
C_Item.GetItemInfoInstant = function(id) return id, "", "", "", 1, CLASS[id] end
ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
local fails = 0
local function check(label, ok, why) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why ~= nil) and (" · " .. tostring(why)) or "")); if not ok then fails = fails + 1 end end

check("coupé au départ", ns:ConfortOn("bagView") == false)
ns.BagViewOpen()
check("coupé : aucune fenêtre", not ns.BagViewShown())
check("réglage dans Réglages › Cadres", ns.ConfortRow("bagView") ~= nil)

ns:SetConfort("bagView", true); RunTimers()
ns.BagViewOpen(); RunTimers()
check("allumé : la fenêtre s'ouvre à la place des sacs du jeu", ns.BagViewShown())
local G = ns._BagViewGroups or {}
local function ids(cat) local t = {} for _, x in ipairs(G[cat] or {}) do t[#t + 1] = x.id end return table.concat(t, ",") end
check("Équipement : armes et armures, la meilleure qualité d'abord", ids("equip") == "12345,13963", ids("equip"))
check("Consommables", ids("cons") == "858", ids("cons"))
check("Artisanat", ids("craft") == "2589,2592", ids("craft"))
check("Quêtes : objet de quête", ids("quest") == "5000", ids("quest"))
check("Inutile : objet gris", ids("junk") == "4306", ids("junk"))
check("Autres : le reste", ids("other") == "20000", ids("other"))
check("places libres : 8 + 4 - 8 objets = 4", #(G.free or {}) == 4, #(G.free or {}))
-- Marques « à vendre » / « à garder »
ns.ConfortIsJunk = function(id) return id == 20000 end
ns.ConfortIsKept = function(id) return id == 4306 end
ns._BagViewLayout()
G = ns._BagViewGroups
check("marqué « à vendre » : dans Inutile", ids("junk") == "20000", ids("junk"))
check("gris marqué « à garder » : plus dans Inutile", ids("other") == "4306", ids("other"))
-- Cases du jeu, aussi pour les icônes des sacs
local n = 0
ns._BagIconButtons(function() n = n + 1 end)
check("icônes des sacs : posées aussi sur ces cases, chaque place libre comprise", n == 12, n)
-- Combat : rubriques gardées, refaites à la fin
ITEMS[0][6] = { 858, 1, 0 }
combat = true
FireEvent("BAG_UPDATE_DELAYED"); RunTimers()
check("combat : rubriques pas refaites", ids("cons") == "858")
combat = false
FireEvent("PLAYER_REGEN_ENABLED"); RunTimers()
G = ns._BagViewGroups
check("fin du combat : rubriques refaites", ids("cons") == "858,858", ids("cons"))
-- 19/12/2026 : pierre de foyer à part, munitions, métiers (outils, temps de recharge), marques d'honneur, objets de
-- quêtes finies dans Inutile, prix de revente, roue des réglages, plus de tri des sacs du jeu à l'ouverture
ITEMS[1] = { { 2592, 1, 7 }, { 6948, 1, 15 }, { 12345, 4, 2 }, { 2512, 1, 6 } }
ITEMS[0][8] = { 20560, 2, 15 }
C_Container.GetContainerNumSlots = function(b) return b == 0 and 9 or (b == 1 and 5 or 0) end
ITEMS[0][9] = { 2901, 1, 7 }
ITEMS[1][5] = { 750, 1, 12 }
CLASS[6948], CLASS[2512], CLASS[20560], CLASS[2901], CLASS[750] = 15, 6, 15, 7, 12
ns.QuestLeftover = function(id) return id == 750 end
local PRICE = { [2589] = 10, [2592] = 25, [20000] = 12500, [750] = 0 }
local AH = { [2589] = 300, [2592] = 900 }
ns.AHValue = function(_, id) return AH[id] end
ns.AHPrice = ns.AHValue -- (la case montre le dernier prix vu, comme l'infobulle)
C_Item.GetItemInfo = function(id) return "x", nil, 1, 1, 1, "", "", 1, "", 1, PRICE[id] or 5 end
ns._BagViewLayout()
G = ns._BagViewGroups
local order = {}
for _, o in ipairs(ns.BAG_VIEW_ORDER) do order[#order + 1] = o[1] end
check("ordre : PdF près des consommables, artisanat et équipement juste au-dessus des places libres, munitions tout en bas",
  table.concat(order, " ") == "hearth cons prof quest marks other junk sellah trash craft equip boe free ammo", table.concat(order, " "))
check("pierre de foyer à part", ids("hearth") == "6948", ids("hearth"))
-- (29/12/2026, capture : « le livre ne va pas au bon endroit ») livre de bibliothèque : le jeu le dit « composant »
do
  CLASS[228140] = 5
  local flag = C_QuestLog.IsQuestFlaggedCompleted
  C_QuestLog.IsQuestFlaggedCompleted = function() return false end
  check("livre de bibliothèque : avec les quêtes, pas dans Artisanat", ns.BagCategory({ itemID = 228140, quality = 1, isBound = true }, {}) == "quest")
  C_QuestLog.IsQuestFlaggedCompleted = function(q) return q == 84401 end
  local c, why = ns.BagCategory({ itemID = 228140, quality = 1, isBound = true }, {})
  check("… sa quête déjà rendue : « À supprimer »", c == "trash" and why == "done", c)
  C_QuestLog.IsQuestFlaggedCompleted = flag
  check("un vrai composant reste dans Artisanat", ns.BagCategory({ itemID = 2589, quality = 1 }, {}) == "craft")
end
-- (28/12/2026, « il faut des catégories à revendre PNJ, à revendre HV : les objets liés reçus en donjon dont je n'ai pas besoin »)
do
  local keepJ, keepG, keepA, keepK, keepKept = ns.JunkItems, ns.UpgradeGain, ns.SellAdvice, ns.ClassProfileKeys, ns.ConfortIsKept
  local cat = function(info) ns._BagSellReset(); return ns.BagCategory(info, {}) end
  local bound = { itemID = 13963, quality = 3, isBound = true, hyperlink = LINK(13963) }
  local free = { itemID = 13963, quality = 3, isBound = false, hyperlink = LINK(13963) }
  check("les deux rubriques, l'une après l'autre", ns.BAG_VIEW_ORDER[7][2] == "Vendre au marchand" and ns.BAG_VIEW_ORDER[8][2] == "Vendre à l'HV"
    and ns.BagRules.PRICED.sellah == true and ns:ConfortOn("bagSell") == true)
  ns.JunkItems = function() return { { itemID = 13963 } } end
  local c, why = cat(bound)
  check("équipement lié qui ne sert à aucune spé : « Vendre au marchand »", c == "junk" and why == "sell", c)
  -- (29/12/2026, capture : « idole devrait être à vendre ») équipement lié que ta classe ne portera jamais
  do
    local keepI, keepW = ns.ItemInfo, ns.CanWear
    ns.JunkItems = function() return {} end
    ns.ItemInfo = function() return { db = { id = 13963 } } end
    ns.CanWear = function() return false end
    check("équipement lié que ta classe ne peut pas porter : « Vendre au marchand »", cat(bound) == "junk", cat(bound))
    check("… sans valeur chez le marchand : il reste où il est", cat({ itemID = 13963, quality = 3, isBound = true, hyperlink = LINK(13963), hasNoValue = true }) == "equip")
    ns.CanWear = function() return true end
    check("… celui que tu peux porter et qui sert : « Équipement lié »", cat(bound) == "equip")
    ns.ItemInfo = function() return { } end
    ns.CanWear = function() return false end
    check("… inconnu de la base d'objets : on ne dit rien", cat(bound) == "equip")
    ns.ItemInfo, ns.CanWear = keepI, keepW
    ns.JunkItems = function() return { { itemID = 13963 } } end
  end
  ns.ConfortIsKept = function(id) return id == 13963 end
  check("… sauf ce que tu gardes", cat(bound) == "equip")
  -- (capture du 28/12 : « ça veut vendre au marchand ma ceinture T0.5 ? ») une pièce d'ensemble n'est jamais à vendre
  do
    local piece = ns.SET_CATALOG[1].i[1]
    local info0 = C_Item.GetItemInfo
    ns.JunkItems = function() return { { itemID = piece }, { itemID = 77001 }, { itemID = 13963 } } end
    C_Item.GetItemInfo = function(id) return "x", nil, 3, 1, 1, "", "", 1, "", 1, 5, 4, 0, 1, 0, id == 77001 and 518 or nil end
    check("pièce d'un ensemble de nos listes : jamais à vendre", ns.ItemInAnySet(piece) == true and cat({ itemID = piece, quality = 3, isBound = true }) ~= "junk")
    check("pièce que le jeu dit d'un ensemble : jamais à vendre", ns.ItemInAnySet(77001) == true and cat({ itemID = 77001, quality = 3, isBound = true }) ~= "junk")
    check("… les autres restent proposées", ns.ItemInAnySet(13963) == false)
    C_Item.GetItemInfo = info0
    ns.JunkItems = function() return { { itemID = 13963 } } end
  end
  ns.ConfortIsKept = keepKept
  cat(bound) -- (calculé ici)
  ns.JunkItems = function() return {} end
  check("… pas encore recalculé : même réponse (une fois par changement des sacs)", ns.BagCategory(bound, {}) == "junk")
  FireEvent("BAG_UPDATE")
  check("… les sacs changent : recalculé", ns.BagCategory(bound, {}) == "equip")
  ns.ClassProfileKeys = function() return { "a" } end
  ns.UpgradeGain = function() return -3 end
  ns.SellAdvice = function() return { best = "ah", ah = 500, sell = 40 } end
  check("pas encore lié, ne t'améliore pas, vaut plus à l'HV : « Vendre à l'HV »", cat(free) == "sellah", cat(free))
  ns.SellAdvice = function() return { best = "vendor", ah = 10, sell = 40 } end
  check("… vaut plus au marchand : « Vendre au marchand »", cat(free) == "junk", cat(free))
  ns.UpgradeGain = function() return 2 end
  check("… il t'améliore : reste dans « Lié quand équipé »", cat(free) == "boe", cat(free))
  ns.UpgradeGain = function() return -3 end
  ns.SellAdvice = function() return { best = "ah", ah = 500, sell = 40 } end
  local inst = C_Item.GetItemInfoInstant
  C_Item.GetItemInfoInstant = function(id) return id, "", "", "INVTYPE_TRINKET", 1, 4 end
  check("… un bijou : jamais proposé à la vente", cat(free) == "boe", cat(free))
  C_Item.GetItemInfoInstant = inst
  ns:SetConfort("bagSell", false)
  ns.JunkItems = function() return { { itemID = 13963 } } end
  check("réglage coupé : comme avant", cat(bound) == "equip" and cat(free) == "boe")
  ns:SetConfort("bagSell", true)
  ns.JunkItems, ns.UpgradeGain, ns.SellAdvice, ns.ClassProfileKeys = keepJ, keepG, keepA, keepK
  ns._BagSellReset()
end
check("munitions", ids("ammo") == "2512", ids("ammo"))
check("marque d'honneur d'Alterac", ids("marks") == "20560", ids("marks"))
-- JcJ : marques d'Arathi même quand le jeu les dit « objet de quête », étendard de bataille, marques des Sombrelances
check("équipement lié : rubrique « Équipement lié »", ns.BagCategory({ itemID = 12345, quality = 4, isBound = true }, {}) == "equip")
check("pas encore lié (se revend) : « Lié quand équipé »", ns.BagCategory({ itemID = 12345, quality = 4, isBound = false }, {}) == "boe" and ns.BAG_VIEW_ORDER[12][2] == "Lié quand équipé")
check("rubrique « PvP »", ns.BAG_VIEW_ORDER[5][2] == "PvP", ns.BAG_VIEW_ORDER[5][2])
check("pierre de foyer abrégée : « PdF »", ns.BAG_VIEW_ORDER[1][2] == "PdF")
-- Commissions d'artisan : objets de quête (19/12/2026)
check("commission d'artisan : dans Quêtes", ns.BagCategory({ itemID = 22600, quality = 1, itemName = "Commission d'artisan - Cailloux denses" }, {}) == "quest"
  and ns.BagCategory({ itemID = 22600, quality = 1, itemName = "Craftsman's Writ - Dense Weightstone" }, {}) == "quest")
check("marque d'Arathi (objet de quête) : en PvP", ns.BagCategory({ itemID = 20559, quality = 2 }, { isQuestItem = true }) == "marks")
check("étendard de bataille de la Horde : en PvP", ns.BagCategory({ itemID = 18607, quality = 1 }, {}) == "marks")
check("marque des îles des Sombrelances : en PvP", ns.BagCategory({ itemID = 274895, quality = 2 }, {}) == "marks")
check("une marque d'un nouveau champ de bataille, par son nom", ns.BagCategory({ itemID = 999999, quality = 2, itemName = "Marque d’honneur de quelque part" }, {}) == "marks")
check("métiers : la pioche", ids("prof") == "2901", ids("prof"))
-- (28/12/2026 : sa propre rubrique « À supprimer », il ne se vend pas)
check("objet d'une quête finie : dans « À supprimer », plus avec ce qui se vend", ids("trash"):find("750", 1, true) ~= nil and not ids("junk"):find("750", 1, true)
  and ns.BAG_VIEW_ORDER[9][2] == "À supprimer" and not ns.BagRules.PRICED.trash, ids("trash"))
local junk750
for _, x in ipairs(G.trash) do if x.id == 750 then junk750 = x end end
check("objet de quête finie : marqué", junk750 and junk750.done == true)
check("artisanat : le prix de l'HV, pas celui du marchand", G.craft[1].price == 300 and G.craft[2].price == 900, G.craft[1].price)
-- Les autres objets : ce qui rapporte le plus (24/12/2026)
do
  local oldInfo, oldAH = C_Item.GetItemInfo, ns.AHPrice
  local VENDOR = 500
  C_Item.GetItemInfo = function() return "x", nil, 1, 1, 1, "", "", 20, "", 1, VENDOR end
  local AHP
  ns.AHPrice = function() return AHP end
  local it = { itemID = 4242, stackCount = 2 }
  AHP = 3000; local p, w = ns._BagShownPrice(it, "craft")
  check("artisanat, l'HV paie mieux : son dernier prix, pile entière", p == 6000 and w == nil, p)
  AHP = 510; p = ns._BagShownPrice(it, "craft")
  check("artisanat, l'HV ne paie pas mieux une fois la commission payée : le marchand", p == 1000, p)
  AHP = nil; p = ns._BagShownPrice(it, "craft")
  check("artisanat jamais vu à l'HV : le prix du marchand", p == 1000, p)
  p = ns._BagShownPrice(it, "junk"); check("inutile : toujours le marchand", p == 1000, p)
  C_Item.GetItemInfo, ns.AHPrice = oldInfo, oldAH
end
-- Pas encore lié (21/12/2026) : son prix à l'HV ; lié, il ne se vend plus : aucun prix
local realInfo = C_Container.GetContainerItemInfo
local bound = false
C_Container.GetContainerItemInfo = function(b, s) local i = realInfo(b, s); if i and i.itemID == 12345 then i.isBound = bound end return i end
AH[12345] = 420000
ns._BagViewLayout()
local x = (ns._BagViewGroups.boe or {})[1]
check("lié quand équipé : le prix de l'HV sur la case", x and x.price == 420000 and ns._BagPriceText[x.b]:IsShown() and ns._BagPriceText[x.b]:GetText():find("^42|T") ~= nil, x and x.price)
check("où le vendre, écrit sur la case : HV", x and ns._BagWhereText[x.b]:IsShown() and ns._BagWhereText[x.b]:GetText() == "HV")
bound = true; ns._BagViewLayout()
check("une fois lié : plus de « HV »", x and not ns._BagWhereText[x.b]:IsShown())
check("une fois lié : plus de prix", #(ns._BagViewGroups.boe or {}) == 0 and x and not ns._BagPriceText[x.b]:IsShown())
C_Container.GetContainerItemInfo = realInfo; ns._BagViewLayout(); G = ns._BagViewGroups
local j20000
for _, x in ipairs(G.junk) do if x.id == 20000 then j20000 = x end end
do
    -- (23/12/2026) à côté de l'or : le total des rubriques qui montrent un prix, et elles seules
    local sum = 0
    for _, k in ipairs({ "junk", "craft", "boe" }) do for _, it in ipairs(G[k] or {}) do sum = sum + (it.price or 0) end end
    local old = GetMoney; GetMoney = function() return 5940000 end
    ns._BagViewLayout(); local s = ns._BagWindow.money:GetText()
    check("or du sac : le total en po, en gris entre parenthèses", sum > 0 and s:find("594", 1, true) == 1 and s:find("|cffa8a8a8(" .. ns.BigNum(math.floor((5940000 + sum) / 10000)) .. ")|r", 1, true) ~= nil, s)
    if ns._BagWindow:IsShown() then ns:SetConfort("bagMoneyPlus", false); RunTimers() else ns:SetConfort("bagMoneyPlus", false); check("sac ouvert pour l'essai", false) end; check("réglage coupé : l'or seul", ns._BagWindow.money:GetText() == ns.MoneyShort(5940000), ns._BagWindow.money:GetText())
    ns:SetConfort("bagMoneyPlus", true); GetMoney = old; ns._BagViewLayout()
  end
  check("inutile : le prix du marchand", j20000 and j20000.price == 12500, j20000 and j20000.price)
do -- argent des ventes en route, à côté de l'or
  local real, txt = ns.SalesPending, nil
  local function cell() ns._BagViewLayout(); local _, cells = ns._BagLow(); for _, c in ipairs(cells) do if c:IsShown() and c.x and c.x.sales then return c end end end
  check("aucune vente : rien en bas", not cell())
  ns.SalesPending = function() return { list = { { name = "Serre", amount = 84000, eta = time() + 600 } }, coming = 84000, here = 0, unknown = 0 } end
  -- (29/12/2026, « pas besoin de les afficher ici, mais bien compter dans la parenthèse grise ») coupé au départ
  check("réglage coupé au départ : la vente en route n'est plus en bas du sac", ns:Confort("bagSales") == false and not cell())
  ns:SetConfort("bagSales", true)
  local c = cell(); check("réglage rallumé : son montant en bas du sac", c and c.text:GetText() == "+ " .. ns.MoneyShort(84000), c and c.text:GetText())
  check("survol : sans erreur", c and pcall(c._scripts.OnEnter, c))
  do -- l'argent du courrier compte dans le total gris (24/12/2026)
    local old = GetMoney; GetMoney = function() return 5940000 end
    ns.SalesPending = function() return nil end; ns._BagViewLayout()
    local without = tonumber((ns._BagWindow.money:GetText():match("%((.-)%)") or "594"):gsub("%D", ""), 10)
    ns.SalesPending = function() return { list = {}, coming = 300000, here = 200000, unknown = 0 } end; ns._BagViewLayout()
    local with = tonumber((ns._BagWindow.money:GetText():match("%((.-)%)") or "0"):gsub("%D", ""), 10)
    check("total gris : 50 po de courrier en plus", with == without + 50, tostring(without) .. " → " .. tostring(with))
    GetMoney = old
    ns.SalesPending = function() return { list = { { name = "Serre", amount = 84000, eta = time() + 600 } }, coming = 84000, here = 0, unknown = 0 } end
  end
  ns:SetConfort("bagSales", false); check("réglage coupé : rien", not cell())
  do -- … mais l'argent du courrier compte toujours dans le total gris
    local old = GetMoney; GetMoney = function() return 5940000 end
    ns.SalesPending = function() return nil end; ns._BagViewLayout()
    local without = tonumber((ns._BagWindow.money:GetText():match("%((.-)%)") or "594"):gsub("%D", ""), 10)
    ns.SalesPending = function() return { list = {}, coming = 300000, here = 200000, unknown = 0 } end; ns._BagViewLayout()
    local with = tonumber((ns._BagWindow.money:GetText():match("%((.-)%)") or "0"):gsub("%D", ""), 10)
    check("réglage coupé : le courrier compte toujours dans le total gris", with == without + 50, tostring(without) .. " → " .. tostring(with))
    GetMoney = old
  end
  ns.SalesPending = real; ns._BagViewLayout()
end
check("indice du prix : la plus grande pièce", ns.BagPriceHint(12500):find("^1|T") ~= nil and ns.BagPriceHint(250):find("^2|T.-Silver") ~= nil and ns.BagPriceHint(0) == "")


check("roue des réglages des sacs", WFOLieux_Sacs.gear ~= nil)
local opened
local was = ns.ShowSettings
ns.ShowSettings = function(_, k) opened = k end
WFOLieux_Sacs.gear._scripts.OnClick(WFOLieux_Sacs.gear)
ns.ShowSettings = was
check("un clic : Réglages › Sacs", opened == "sacs", opened)
local sorted = 0
C_Container.SortBags = function() sorted = sorted + 1 end
ns._BagOpened({})
check("plus de tri des sacs du jeu à l'ouverture (option retirée)", sorted == 0 and ns.ConfortRow("bagSort") == nil, sorted)
-- Audit du 19/12/2026 : en combat, une case qui change d'objet perd le prix de l'ancien ; l'or seul ne refait pas tout
local craftBtn = G.craft[1].b
check("prix posé sur l'objet d'artisanat", ns._BagPriceText[craftBtn] and ns._BagPriceText[craftBtn]:IsShown())
ITEMS[0][1] = { 858, 1, 0 }
combat = true
FireEvent("BAG_UPDATE_DELAYED"); RunTimers()
check("combat : la case a changé d'objet, son prix disparaît", not ns._BagPriceText[craftBtn]:IsShown())
combat = false
FireEvent("PLAYER_REGEN_ENABLED"); RunTimers()
local rebuilt = ns._BagViewGroups
FireEvent("PLAYER_MONEY"); RunTimers()
check("or qui change : les rubriques ne sont pas refaites", ns._BagViewGroups == rebuilt)
-- Plus compact (19/12/2026, « optimise ») : une case par objet avec le total ; places libres en une case seulement si
-- tu le choisis (19/12/2026 : « chaque place libre »)
check("places libres en une case : coupé au départ", ns:ConfortOn("bagFreeOne") == false)
ns:SetConfort("bagFreeOne", true); RunTimers()
ITEMS[0][6], ITEMS[0][4] = nil, nil
ns._BagViewLayout(); G = ns._BagViewGroups
local function shownOf(cat) local k, b = 0, nil for _, x in ipairs(G[cat]) do if x.b:IsShown() then k, b = k + 1, x.b end end return k, b end
local k, b858 = shownOf("cons")
check("deux piles identiques : une seule case, le total dessus", #G.cons >= 2 and k == 1 and ns._BagMerged(b858) == #G.cons, k .. " " .. #G.cons .. " " .. tostring(ns._BagMerged(b858)) .. " free " .. #G.free)
local kf, bf = shownOf("free")
check("places libres : une seule case, leur nombre dessus", #G.free >= 2 and kf == 1 and ns._BagMerged(bf) == #G.free, kf)
ns:SetConfort("bagStack", false); ns:SetConfort("bagFreeOne", false); RunTimers(); G = ns._BagViewGroups
check("options coupées : chaque pile et chaque place libre", select(1, shownOf("cons")) == 2 and select(1, shownOf("free")) == #G.free)
ns:SetConfort("bagStack", true); ns:SetConfort("bagFreeOne", true); RunTimers()
local PTS = setmetatable({}, { __mode = "k" })
for _, list in pairs(G) do for _, x in ipairs(list) do rawset(x.b, "SetPoint", function(self, _, _, _, px, py) PTS[self] = { px, py } end) end end
ns._BagViewLayout()
G = ns._BagViewGroups
local function at(b) local p = PTS[b] or {}; return p[1], p[2] end
local hx, hy = at(G.hearth[1].b)
local ex, ey = at(G.cons[1].b)
check("petites rubriques côte à côte : PdF et consommables sur la même ligne", hy == ey and ex > hx, tostring(hy) .. " " .. tostring(ey))
-- Carquois : ses places vides vont avec les munitions et ne comptent pas comme libres (19/12/2026 : « 37, et 35 sur mon sac »)
local keep11 = ITEMS[1][1]; ITEMS[1][1] = nil; ns._BagViewLayout(); G = ns._BagViewGroups -- (une place vide dans le sac 1)
local freeBefore, qBag, inQ = #G.free, nil, 0
for _, x in ipairs(G.free) do if x.bag > 0 then qBag = qBag or x.bag end end
for _, x in ipairs(G.free) do if x.bag == qBag then inQ = inQ + 1 end end
local wasFree = C_Container.GetContainerNumFreeSlots
C_Container.GetContainerNumFreeSlots = function(b) return 0, b == qBag and 1 or 0 end
local wasInvTex, wasInvID = GetInventoryItemTexture, C_Container.ContainerIDToInventoryID
GetInventoryItemTexture = function() return 135000 end
C_Container.ContainerIDToInventoryID = function(b) return 30 + b end
ns._BagViewLayout(); G = ns._BagViewGroups
local emptyAmmo = 0
for _, x in ipairs(G.ammo or {}) do if x.id == 0 then emptyAmmo = emptyAmmo + 1 end end
check("carquois : places vides avec les munitions, pas libres", inQ > 0 and emptyAmmo == inQ and #G.free == freeBefore - inQ, emptyAmmo .. " " .. #G.free .. "/" .. freeBefore)
local resOK = true
for _, x in ipairs(G.ammo or {}) do if x.id == 0 and not ns._BagReserved(x.b) then resOK = false end end
check("carquois : ses places vides montrent l'icône du carquois", resOK and emptyAmmo > 0, tostring(resOK) .. " " .. emptyAmmo)
GetInventoryItemTexture, C_Container.ContainerIDToInventoryID = wasInvTex, wasInvID
C_Container.GetContainerNumFreeSlots = wasFree
ITEMS[1][1] = keep11
ns._BagViewLayout(); G = ns._BagViewGroups
check("sac ordinaire : pas d'icône de réserve", not ns._BagReserved(G.free[1].b))
-- Temps de recharge : compteur du jeu reparti de zéro (début dans le futur) remis en place (20/12/2026 : tamis à sel
-- bloqué sur 3 jours)
do
  local got
  local fake = { Cooldown = { SetCooldown = function(_, st, d) got = { st, d } end } }
  local wasT, wasCd = GetTime, C_Container.GetContainerItemCooldown
  GetTime = function() return 1000 end
  local W = 2 ^ 32 / 1000
  C_Container.GetContainerItemCooldown = function() return 1000 - 100000 + W, 259200, 1 end
  ns._BagFixCooldown(fake, 0, 1)
  check("recharge dans le futur : remise au vrai début", got and math.abs(got[1] - (1000 - 100000)) < 0.01 and got[2] == 259200, got and got[1])
  got = nil
  C_Container.GetContainerItemCooldown = function() return 900, 259200, 1 end
  ns._BagFixCooldown(fake, 0, 1)
  check("recharge normale : laissée au jeu", got == nil)
  GetTime, C_Container.GetContainerItemCooldown = wasT, wasCd
end
-- Bas du sac (22/12/2026) : marques et monnaies à côté de l'argent, munitions à gauche « 1587/3200 »
do
  local wasI, wasN, wasF, wasInfo = ITEMS, C_Container.GetContainerNumSlots, C_Container.GetContainerNumFreeSlots, C_Container.GetContainerItemInfo
  ITEMS = { [0] = { { 2589, 1, 7 }, { 20560, 2, 15, 12 }, { 20558, 2, 15, 3 }, { 18606, 2, 15, 1 } }, [1] = {} }
  CLASS[20558], CLASS[18606] = 15, 15
  for i = 1, 7 do ITEMS[1][i] = { 2512, 1, 6, 200 } end
  ITEMS[1][8] = { 2512, 1, 6, 187 }
  C_Container.GetContainerNumSlots = function(b) return b == 0 and 6 or (b == 1 and 16 or 0) end
  C_Container.GetContainerNumFreeSlots = function(b) if b == 1 then return 8, 1 end return 2, 0 end
  C_Container.GetContainerItemInfo = function(b, s) local x = ITEMS[b] and ITEMS[b][s]; return x and { itemID = x[1], quality = x[2], iconFileID = 1, stackCount = x[4] or 1, hyperlink = LINK(x[1]) } or nil end
  C_Item.GetItemMaxStackSizeByID = function() return 200 end
  local wasC = C_CurrencyInfo
  local CUR = { [1792] = 8420, [3469] = 37, [9000] = 0, [9001] = 5, [9002] = 6 }
  C_CurrencyInfo = { GetCurrencyListSize = function() return 4 end,
    GetCurrencyListInfo = function(i) return ({ { isHeader = true, name = "x" }, { currencyID = 9000 }, { currencyID = 9001 }, { currencyID = 9002, isTypeUnused = true } })[i] end,
    GetCurrencyInfo = function(id) return CUR[id] and { name = "c" .. id, quantity = CUR[id], iconFileID = id } end }
  check("bas du sac : coupé au départ", not ns:ConfortOn("bagLowMoney") and not ns:ConfortOn("bagLowAmmo"))
  ns._BagViewLayout(); G = ns._BagViewGroups
  local ammo, cells = ns._BagLow()
  check("coupé : tout reste dans les cases", #G.ammo == 16 and #G.marks == 3 and not ammo and not (cells[1] and cells[1]:IsShown()))
  ns:SetConfort("bagLowMoney", true); ns:SetConfort("bagLowAmmo", true); RunTimers(); ns._BagViewLayout(); G = ns._BagViewGroups
  ammo, cells = ns._BagLow()
  local function low() local t = {}; for _, c in ipairs(cells) do if c:IsShown() then t[#t + 1] = c.text:GetText() end end return table.concat(t, " ") end
  check("munitions : 1587/3200, plus dans les cases", ammo:IsShown() and ammo.text:GetText() == "1587/3200" and #G.ammo == 0, ammo.text:GetText())
  check("marques, puis autres monnaies, Réaux et honneur", low() == "12 3 5 37 8420", low())
  check("l'étendard reste dans le sac, les marques non", ids("marks") == "18606", ids("marks"))
  ammo:GetScript("OnClick")(ammo); G = ns._BagViewGroups
  check("clic : les munitions reviennent dans le sac", #G.ammo == 16 and ammo.text:GetText() == "1587/3200")
  ammo:GetScript("OnClick")(ammo); G = ns._BagViewGroups
  check("deuxième clic : elles repartent", #G.ammo == 0)
  local wasCount = C_Item.GetItemCount
  C_Item.GetItemCount = function(id) return id == 2512 and 1500 or 12 end
  combat = true; FireEvent("BAG_UPDATE_DELAYED"); RunTimers()
  check("en combat : le nombre de munitions suit", ammo.text:GetText() == "1500/3200", ammo.text:GetText())
  ammo:GetScript("OnClick")(ammo); check("en combat : le clic ne déplace rien", #ns._BagViewGroups.ammo == 0)
  combat = false; FireEvent("PLAYER_REGEN_ENABLED"); RunTimers(); C_Item.GetItemCount = wasCount
  CUR[1792] = 9000; FireEvent("CURRENCY_DISPLAY_UPDATE"); RunTimers()
  check("honneur gagné : mis à jour", low() == "12 3 5 37 9000", low())
  -- (30/12/2026, « pouvoir choisir quelle monnaie/marque suivre dans le bas du sac ») clic droit, et liste à cocher
  do
    local function cellOf(txt) for _, c in ipairs(cells) do if c:IsShown() and c.text:GetText() == txt then return c end end end
    local nMarks = #ns._BagViewGroups.marks
    local c = cellOf("37")
    c:GetScript("OnClick")(c, "RightButton")
    check("clic droit sur une monnaie : elle quitte le bas du sac", low() == "12 3 5 9000", low())
    check("… retenu dans la sauvegarde", ns.db.bagLowHide and ns.db.bagLowHide["c" .. c.x.cur] == true or next(ns.db.bagLowHide) ~= nil)
    local list, off = ns.BagLowChoices(), nil
    for _, x in ipairs(list) do if not x.on then off = x end end
    check("liste : toutes les monnaies et marques, celle retirée décochée", #list >= 5 and off and off.key:sub(1, 1) == "c", #list)
    ns.BagLowToggle(off.key); ns._BagViewLayout()
    check("recochée : elle revient", low() == "12 3 5 37 9000", low())
    local m = cellOf("3")
    local key = "i" .. m.x.id
    m:GetScript("OnClick")(m, "RightButton"); G = ns._BagViewGroups
    check("clic droit sur une marque : elle reprend sa case dans le sac", low() == "12 5 37 9000" and #G.marks == nMarks + 1, low() .. " · " .. #G.marks)
    local seen
    for _, x in ipairs(ns.BagLowChoices()) do if x.key == key then seen = x end end
    check("… et reste dans la liste, décochée", seen and seen.on == false)
    do
      local real = ns.MailMarks
      ns.MailMarks = function() return { [20560] = 3, [424242] = 1 } end
      local got = {}
      for _, x in ipairs(ns.BagLowChoices()) do got[x.key] = (got[x.key] or 0) + 1 end
      ns.MailMarks = function() error("boîte illisible") end
      local okM = pcall(ns.BagLowChoices)
      ns.MailMarks = real
      check("marque seulement dans la boîte aux lettres : dans la liste, une fois", got.i20560 == 1 and got.i424242 == 1 and okM, tostring(got.i20560) .. " " .. tostring(got.i424242))
    end
    ns.BagLowToggle(key); ns._BagViewLayout(); G = ns._BagViewGroups
    check("recochée : de retour en bas", low() == "12 3 5 37 9000" and #G.marks == nMarks, low())
    combat = true; c = cellOf("37"); c:GetScript("OnClick")(c, "RightButton")
    check("en combat : le clic droit ne change rien", low() == "12 3 5 37 9000")
    combat = false
    local menu
    local oldMenu = ns._OpenChoiceMenu
    ns._OpenChoiceMenu = function(_, e, pick) menu = { e = e, pick = pick } end
    ns.ConfortRow("bagLowPick").run(CreateFrame("Button"))
    check("réglage « Choisir… » : la liste à cocher", menu and #menu.e == #ns.BagLowChoices() and menu.e[1].on == true)
    local first = menu.e[1][1]
    menu.pick(first)
    check("… un clic décoche, la liste reste ouverte", ns.db.bagLowHide[first] == true and menu.e[1].on == false)
    menu.pick(first); ns._OpenChoiceMenu = oldMenu; ns._BagViewLayout()
    check("… un autre recoche", ns.db.bagLowHide[first] == nil and low() == "12 3 5 37 9000", low())
  end
  -- Marques du courrier (31/12/2026, « compter ces marques dans celles du sac et retirer la limite ») : elles s'ajoutent
  -- au nombre du bas du sac, sans maximum ; une marque qui n'est qu'au courrier s'affiche aussi
  do
    local r = ns:MyInventory()
    local wasMail, wasWait = r.mail, r.mailWait
    r.mail, r.mailWait = { [20560] = 40, [2589] = 9 }, { [20560] = 5, [274895] = 45 }
    local mm = ns.MailMarks()
    check("marques au courrier : boîte et fins de partie réunies, rien d'autre", mm[20560] == 45 and mm[274895] == 45 and mm[2589] == nil and mm[20558] == nil)
    ns._BagViewLayout()
    check("bas du sac : sac et courrier ensemble, plus de « /30 »", low() == "57 45 3 5 37 9000", low())
    local big, seen = nil, {}
    for _, c in ipairs(cells) do if c:IsShown() and c.text:GetText() == "57" then big = c end end
    local wasAdd = GameTooltip.AddDoubleLine
    GameTooltip.AddDoubleLine = function(_, l, v) seen[#seen + 1] = l .. "=" .. v end
    big:GetScript("OnEnter")(big)
    GameTooltip.AddDoubleLine = wasAdd
    check("infobulle : ce qui est dans le sac, ce qui est au courrier", table.concat(seen, " ") == "Dans le sac=12 Au courrier=45", table.concat(seen, " "))
    local only
    for _, c in ipairs(cells) do if c:IsShown() and c.text:GetText() == "45" then only = c end end
    only:GetScript("OnClick")(only, "RightButton")
    check("clic droit sur une marque seulement au courrier : elle quitte le bas", low() == "57 3 5 37 9000", low())
    ns.db.bagLowHide["i274895"] = nil
    r.mail, r.mailWait = wasMail, wasWait
    ns._BagViewLayout()
    check("courrier vidé : retour au seul sac", low() == "12 3 5 37 9000", low())
  end
  for i = 9010, 9030 do CUR[i] = 12345; ns.db.bagCur[i] = true end
  local W, h, h2 = ns._BagWindow, 0, 0; local sh = W.SetHeight; W.SetHeight = function(self, v) h2 = v; return sh(self, v) end
  local many = ns.db.bagCur; ns.db.bagCur = {}; ns._BagViewLayout(); h = h2; ns.db.bagCur = many; ns._BagViewLayout(); W.SetHeight = sh
  check("beaucoup de monnaies : la fenêtre s'agrandit", h2 > h, h .. " " .. h2)
  -- Composants de la classe connectée : fragments d'âme du démoniste (12, sac d'âme de 16 places), runes du mage
  do
    local wasU, items, slots, free = UnitClass, ITEMS, C_Container.GetContainerNumSlots, C_Container.GetContainerNumFreeSlots
    local who = "WARLOCK"; UnitClass = function() return who, who end
    ITEMS = { [0] = { { 17031, 1, 7, 4 } }, [1] = {} }
    for i = 1, 12 do ITEMS[1][i] = { 6265, 1, 7, 1 } end
    C_Container.GetContainerNumFreeSlots = function(b) if b == 1 then return 4, 4 end return 5, 0 end
    ns._BagViewLayout()
    local _, _, regs = ns._BagLow()
    check("démoniste : 12/16 fragments en bas, la rune du mage reste dans le sac", regs[1]:IsShown() and regs[1].text:GetText() == "12/16" and not (regs[2] and regs[2]:IsShown())
      and not ids("other"):find("6265"), regs[1] and regs[1].text:GetText())
    regs[1]:GetScript("OnClick")(regs[1]); check("clic : ils reviennent", regs[1].text:GetText() == "12/16" and #ns._BagViewGroups.other + #(ns._BagViewGroups.prof or {}) >= 12)
    regs[1]:GetScript("OnClick")(regs[1])
    who = "MAGE"; ns._BagViewLayout()
    check("mage : sa rune en bas", regs[1].text:GetText() == "4" and not (regs[2] and regs[2]:IsShown()), regs[1].text:GetText())
    UnitClass, ITEMS, C_Container.GetContainerNumSlots, C_Container.GetContainerNumFreeSlots = wasU, items, slots, free
    ns._BagViewLayout()
  end
  ns:SetConfort("bagLowMoney", false); ns:SetConfort("bagLowAmmo", false); RunTimers()
  check("recoupé : le bas du sac redevient simple", low() == "" and not ammo:IsShown() and #ns._BagViewGroups.marks == 3, low())
  ITEMS, C_Container.GetContainerNumSlots, C_Container.GetContainerNumFreeSlots, C_Container.GetContainerItemInfo, C_CurrencyInfo = wasI, wasN, wasF, wasInfo, wasC
end
-- Un prix de l'HV change (recherche, mise en vente) : les cases sont repeintes, comme l'infobulle (24/12/2026)
do
  local was, reads = C_Container.GetContainerItemInfo, 0
  C_Container.GetContainerItemInfo = function(...) reads = reads + 1; return was(...) end
  check("fenêtre ouverte pour l'essai", ns.BagViewShown())
  RunTimers(); reads = 0
  ns.BagPricesSoon(); ns.BagPricesSoon(); RunTimers()
  local once = reads
  check("prix de l'HV changé : les cases sont relues", once > 0, once)
  ns:SetConfort("bagView", false); RunTimers(); reads = 0
  ns.BagPricesSoon(); RunTimers()
  check("fenêtre fermée : rien n'est relu", reads == 0, reads)
  ns:SetConfort("bagView", true); RunTimers()
  C_Container.GetContainerItemInfo = was
end
-- Coupé : la fenêtre se ferme
ns:SetConfort("bagView", false); RunTimers()
check("coupé : fenêtre fermée", not ns.BagViewShown())
print(fails == 0 and "OK sacs rangés par usage" or ("ÉCHEC " .. fails))
if fails > 0 then os.exit(1) end
