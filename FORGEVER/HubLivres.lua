-- FORGEVER — Mon personnage : page « Livres de bibliothèque » (vue du sujet Donjons, à côté des harmonisations)
-- Les 38 livres de Forever (positions : LieuxData.lua, ns.LIEUX.livres), ceux rapportés, ceux dans tes sacs ou ta banque,
-- ceux à trouver, et les trois récompenses du bibliothécaire.
-- Récompenses : quêtes 78150 « Ami de la bibliothèque », 79536 et 82208 « Mécène de la bibliothèque », objets au choix et
-- niveau requis lus le 12/12/2026 sur forever.warcraftdb.com et Wowhead Forever. Nombre de livres de chaque palier :
-- addon OneForAll (GPL-3.0), 10 et 20 livres, 25 pour le troisième (pas encore confirmé, il le dit aussi).
local _, ns = ...
-- Partie « Mon personnage » : exécutée au démarrage seulement si le choix d'utilisation la comprend (Modules.lua)
ns.DeferModule("perso", function()
if not ns.HubEnv then return end
if setfenv then setfenv(1, ns.HubEnv) end
local GREEN_T, GOLD_T, GREY_T = { 0.35, 1, 0.45 }, { 1, 0.82, 0.3 }, { 0.6, 0.6, 0.62 }
local BOOK = "Interface\\Icons\\INV_Misc_Book_09"
local TIERS = {
  { q = 78150, need = 10, lvl = 1, name = "Ami de la bibliothèque", items = { 277203, 277204 } },
  { q = 79536, need = 20, lvl = 20, name = "Mécène de la bibliothèque", items = { 281634, 281635 } },
  { q = 82208, need = 25, lvl = 35, name = "Mécène de la bibliothèque", items = { 277254, 277258, 277260 }, unsure = true },
}
ns.BOOK_TIERS = TIERS
-- Bibliothécaire de ton camp : Owen Thadd à Fossoyeuse, Garion Wendell à Hurlevent (données des quêtes, QuestieDB)
local function librarian()
  local f = UnitFactionGroup and UnitFactionGroup("player")
  if f == "Horde" then return "Owen Thadd", ns.FrEn("à Fossoyeuse", "in Undercity"), 1458, 73.4, 33.0 end
  return "Garion Wendell", ns.FrEn("à Hurlevent", "in Stormwind"), 1453, 48.9, 86.5
end
function ns.Librarian() local who, _, map, x, y = librarian(); return { name = who, map = map, x = x, y = y } end
local function done(q)
  local ok, v = pcall((C_QuestLog and C_QuestLog.IsQuestFlaggedCompleted) or function() end, q)
  return ok and v == true
end
local function count(item, bank)
  local ok, n = pcall((C_Item and C_Item.GetItemCount) or function() end, item, bank)
  return ok and ns.isNum(n) and n or 0
end
local function L(fr, en) return ns.LANG == "en" and en or fr end

-- État de chaque livre : « done » rapporté, « bag » dans tes sacs, « bank » à la banque, « todo » à trouver
-- Marque posée à la main (clic droit) : livre rapporté que le jeu ne signale pas
local function marks() local c = ns.ConfortChar and ns.ConfortChar(); if not c then return {} end c.booksMarked = c.booksMarked or {}; return c.booksMarked end
function ns.ToggleBookMark(q) local m = marks(); m[q] = not m[q] or nil end
-- Ensembles de livres (numéros de quête) et camp de la zone où chacun se trouve : d'après l'addon OneForAll (GPL-3.0),
-- « Set 1 - Level 20 » à « Set 4 - Level 60 » et territoire de chaque zone ; les autres zones sont contestées
local SETS = { { lvl = 20 }, { lvl = 35 }, { lvl = 45 }, { lvl = 60 } }
local function bookSet(q)
  if q >= 84395 then return 4 end
  if q >= 81947 then return 3 end
  if q == 79535 or (q >= 79947 and q <= 79952) then return 2 end
  return 1
end
ns.BookSet = bookSet
local ZONE_SIDE = { [1433] = "Alliance", [1429] = "Alliance", [1455] = "Alliance", [1436] = "Alliance", [1432] = "Alliance",
  [1431] = "Alliance", [1437] = "Alliance", [1439] = "Alliance",
  [1421] = "Horde", [1420] = "Horde", [1413] = "Horde", [1454] = "Horde" }
local SIDE_COLOR = { Alliance = { 0.3, 0.62, 1 }, Horde = { 1, 0.28, 0.22 } }
function ns.BookSide(map) return ZONE_SIDE[map] end
-- Ensembles repliés (page des livres) : gardés d'une session à l'autre
local function setFolds()
  if not ns.db then return {} end
  if type(ns.db.bookSetsFold) ~= "table" then ns.db.bookSetsFold = {} end
  return ns.db.bookSetsFold
end
function ns.LibraryBooks()
  local out, n = {}, { done = 0, bag = 0, bank = 0, todo = 0 }
  local m = marks()
  for _, b in ipairs(ns.LIEUX and ns.LIEUX.livres or {}) do
    local st = (done(b[1]) or m[b[1]]) and "done" or count(b[2], false) > 0 and "bag" or count(b[2], true) > 0 and "bank" or "todo"
    n[st] = n[st] + 1
    out[#out + 1] = { q = b[1], item = b[2], map = b[3], x = b[4], y = b[5], title = L(b[6], b[7]), where = L(b[8], b[9]), state = st,
      set = bookSet(b[1]), side = ZONE_SIDE[b[3]] }
  end
  return out, n
end

PAGE_FUNCS.books = function()
  clearToolbar()
  local who, city, map, x, y = librarian()
  hub.pageTitle:SetText("Livres de bibliothèque")
  hub.pageSub:SetText(ns.FrEn("Rapporte chaque livre à " .. who .. ", " .. city .. ". Avec assez de livres, il t'offre un objet au choix.",
    "Turn in each book to " .. who .. " " .. city .. ". With enough books, you get an item of your choice."))
  toolButton(1, ns.FrEn("Aller chez " .. who, "Go to " .. who), 160, function() ns.GoTo(map, x, y, who, true) end).tip = "Pose un repère et ouvre la carte"
  local books, n = ns.LibraryBooks()
  ns._FollowButton(2, "books", "all", n.done < #books, "books")
  local level = ns.isNum(UnitLevel and UnitLevel("player")) and UnitLevel("player") or 1
  -- Prochaine récompense : la première pas encore reçue
  local nextT
  for _, t in ipairs(TIERS) do if not done(t.q) then nextT = t; break end end
  -- Les zones où il en reste le plus : une sortie, plusieurs livres
  local zones, byZone = {}, {}
  for _, b in ipairs(books) do
    if b.state == "todo" then
      local z = byZone[b.map]
      if not z then z = { n = 0, b = b, map = b.map }; byZone[b.map] = z; zones[#zones + 1] = z end
      z.n = z.n + 1
    end
  end
  table.sort(zones, function(a, b) if a.n ~= b.n then return a.n > b.n end return a.map < b.map end)
  local rows = {}
  if n.bag + n.bank > 0 then
    rows[1] = { icon = "Interface\\Icons\\INV_Misc_Bag_08", title = ns.FrEn("Rapporter tes livres", "Turn in your books"), sub = ns.FrEn("À " .. who, "To " .. who), right = tostring(n.bag + n.bank), color = GOLD_T,
      tip = "Pose un repère et ouvre la carte", go = function() ns.GoTo(map, x, y, who, true) end }
  end
  for _, z in ipairs(zones) do
    if #rows >= 3 then break end
    rows[#rows + 1] = { icon = "Interface\\Icons\\INV_Misc_Map_01", title = ns.UiMapName(z.map), sub = z.b.title, right = ns.N(z.n, ns.FrEn("livre", "book"), ns.FrEn("livres", "books")),
      tip = "Pose un repère et ouvre la carte", go = function() ns.GoTo(z.b.map, z.b.x, z.b.y, z.b.title, true) end }
  end
  ns._Hero({ icon = BOOK, over = ns.FrEn("Ta collection", "Your collection"), title = ns.N(n.done, ns.FrEn("livre rapporté", "book turned in"), ns.FrEn("livres rapportés", "books turned in")) .. ns.FrEn(" sur ", " out of ") .. #books, pct = #books > 0 and n.done / #books * 100 or nil,
    line = nextT and ns.Tr(nextT.name) or ns.Tr("Toutes les récompenses reçues"),
    todo = nextT and (n.done >= nextT.need and ns.Tr("Récompense à prendre") or string.format(ns.FrEn("encore %d avant la récompense", "%d to go to the reward"), nextT.need - n.done)) or "",
    stats = { { n.done .. " / " .. #books, "Livres rapportés", n.done == #books and GOLD_T or nil }, { n.bag + n.bank, "À rapporter" }, { n.todo, "Encore à trouver" } },
    head = ns.FrEn("Par où commencer", "Where to start"), rows = rows, none = ns.FrEn("Tu as trouvé tous les livres.", "You found every book.") })

  local list = {}
  local function bookRow(b, extra)
    local e = { key = "livre:" .. b.q, title = b.title, quality = 1, icon = BOOK, rawTitle = true, sub = ns.UiMapName(b.map) .. (b.where ~= "" and " · " .. b.where or "") }
    for k, v in pairs(extra or {}) do e[k] = v end
    return e
  end
  -- À rapporter
  local carry = {}
  for _, b in ipairs(books) do if b.state == "bag" or b.state == "bank" then carry[#carry + 1] = b end end
  if #carry > 0 then
    list[#list + 1] = { header = "À rapporter", count = #carry }
    for _, b in ipairs(carry) do
      local where = b.state == "bag" and "Dans tes sacs" or "À la banque"
      list[#list + 1] = bookRow(b, { right = where, rightColor = GOLD_T, right2 = "" })
    end
  end
  -- Les récompenses
  list[#list + 1] = { header = "Récompenses du bibliothécaire", count = #TIERS }
  for i, t in ipairs(TIERS) do
    local got, ready = done(t.q), n.done >= t.need and level >= t.lvl and (i == 1 or done(TIERS[i - 1].q))
    local need = ns.FrEn((t.unsure and "environ " or "") .. t.need .. " livres", (t.unsure and "about " or "") .. t.need .. " books")
    local left = math.max(0, t.need - n.done)
    list[#list + 1] = { key = "livret:" .. t.q, title = ns.Tr(t.name) .. " · " .. need, quality = 1, icon = "Interface\\Icons\\INV_Misc_Note_02",
      sub = got and ns.Tr("Reçue") or (level < t.lvl and ns.FrEn("À partir du niveau " .. t.lvl .. ". ", "From level " .. t.lvl .. ". ") or "") ..
        ns.FrEn("Un objet au choix :", "One item of your choice:"),
      right = got and "Reçue" or ready and "À prendre" or ns.FrEn("Encore " .. left, left .. " to go"), rightColor = (got or ready) and GREEN_T or nil,
      right2 = "", pct = not got and math.min(100, n.done / t.need * 100) or nil }
    if not got then
      -- (l'emplacement et ce que ça t'apporterait : « Au choix » était déjà dit au-dessus)
      for _, id in ipairs(t.items) do
        local d = ns.DBItem(id)
        local where = d and ns._Slots.label[ns._Slots.of[d.loc or ""] or ""]
        local ok, _, pct = pcall(ns.UpgradeGain, ns, "wfo:" .. id)
        local better = ok and ns.isNum(pct) and pct > 0
        list[#list + 1] = { id = id, key = "livreo:" .. id, indent = 18, sub = where and ns.Tr(where) or ns.FrEn("Au choix", "Your choice"), right = better and string.format("+%.0f %%", pct) or "", rightColor = GREEN_T, right2 = "" }
      end
    end
  end
  -- À trouver : par ensemble (repliable), puis par zone ; le camp de la zone à droite
  local todo, bySet = {}, {}
  for _, b in ipairs(books) do if b.state == "todo" then todo[#todo + 1] = b; bySet[b.set] = (bySet[b.set] or 0) + 1 end end
  table.sort(todo, function(a, b)
    if a.set ~= b.set then return a.set < b.set end
    local za, zb = ns.UiMapName(a.map), ns.UiMapName(b.map)
    if za ~= zb then return za < zb end
    return a.title < b.title
  end)
  list[#list + 1] = { header = "À trouver", count = #todo }
  local folds, lastSet = setFolds(), nil
  for _, b in ipairs(todo) do
    if b.set ~= lastSet then
      lastSet = b.set
      local k, open = b.set, not folds[b.set]
      list[#list + 1] = { key = "livreset:" .. k, title = ns.FrEn("Ensemble " .. k .. " · niveau " .. SETS[k].lvl, "Set " .. k .. " · level " .. SETS[k].lvl),
        icon = BOOK, quality = 1, sub = ns.FrEn(bySet[k] > 1 and (bySet[k] .. " livres à trouver") or "1 livre à trouver", bySet[k] > 1 and (bySet[k] .. " books to find") or "1 book to find"),
        right = tostring(bySet[k]) .. "  " .. (open and "|TInterface\\Buttons\\UI-MinusButton-Up:20:20|t" or "|TInterface\\Buttons\\UI-PlusButton-Up:20:20|t"), right2 = "",
        tip = open and "Clic : replier" or "Clic : déplier",
        onClick = function() folds[k] = open or nil; ns:ShowHub("books") end }
    end
    if not folds[b.set] then
      list[#list + 1] = bookRow(b, { indent = 18, right = b.side or "", rightColor = b.side and SIDE_COLOR[b.side] or nil, right2 = "",
        tip = "Clic : un repère sur la carte · Clic droit : le marquer rapporté",
        onClick = function() ns.GoTo(b.map, b.x, b.y, b.title, true) end, onRightClick = function() ns.ToggleBookMark(b.q); ns:RefreshHub() end })
    end
  end
  if #todo == 0 then list[#list + 1] = { title = "Tu as trouvé tous les livres", quality = 1, icon = BOOK, sub = "Il ne reste qu'à les rapporter, s'il en reste dans tes sacs." } end
  -- Rapportés
  local back = {}
  for _, b in ipairs(books) do if b.state == "done" then back[#back + 1] = b end end
  if #back > 0 then
    list[#list + 1] = { header = "Rapportés", count = #back }
    for _, b in ipairs(back) do
      local hand = marks()[b.q] and not done(b.q)
      list[#list + 1] = bookRow(b, { titleColor = GREY_T, right = hand and "Marqué" or "Rapporté", rightColor = GREEN_T, right2 = "",
        tip = hand and "Clic droit : retirer ta marque" or nil, onRightClick = hand and function() ns.ToggleBookMark(b.q); ns:RefreshHub() end or nil })
    end
  end
  showRows(list)
end

-- Un livre choisi sur la carte (clic sur son repère, ConfortLieux.lua) : la page des livres, son ensemble déplié, la
-- liste amenée sur lui et sa ligne surlignée quelques secondes
local flash = 0
function ns.ShowBook(q)
  if bookSet(q) then setFolds()[bookSet(q)] = nil end
  ns:ShowHub("books")
  local key = "livre:" .. q
  local L = hub.list
  local y
  for i, d in ipairs(L or {}) do if d.key == key then y = math.max(0, L.y[i] - 40) end end
  if not y then return false end
  local function go()
    local maxS = hub.scroll.GetVerticalScrollRange and hub.scroll:GetVerticalScrollRange()
    hub.scroll:SetVerticalScroll(ns.isNum(maxS) and maxS > 0 and math.min(y, maxS) or y)
    ns._DrawRows()
  end
  pcall(go)
  hub.selKey = key
  ns:ShowHub("books") -- (même page : la liste garde sa place, la ligne est surlignée)
  if C_Timer then
    C_Timer.After(0, function() if hub.page == "books" then pcall(go) end end)
    flash = flash + 1
    local mine = flash
    C_Timer.After(5, function()
      if mine == flash and hub.selKey == key and hub.page == "books" then
        hub.selKey = false
        if hub:IsShown() then ns:ShowHub("books") end
      end
    end)
  end
  return true
end

-- Un livre ramassé ou rapporté : la page se met à jour si elle est affichée
local f = CreateFrame("Frame")
for _, e in ipairs({ "QUEST_TURNED_IN", "BAG_UPDATE_DELAYED" }) do pcall(f.RegisterEvent, f, e) end
f:SetScript("OnEvent", function() if ns.RefreshHubSoon then ns:RefreshHubSoon("books") end end)
end)
