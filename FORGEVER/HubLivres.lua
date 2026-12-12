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
function ns.LibraryBooks()
  local out, n = {}, { done = 0, bag = 0, bank = 0, todo = 0 }
  local m = marks()
  for _, b in ipairs(ns.LIEUX and ns.LIEUX.livres or {}) do
    local st = (done(b[1]) or m[b[1]]) and "done" or count(b[2], false) > 0 and "bag" or count(b[2], true) > 0 and "bank" or "todo"
    n[st] = n[st] + 1
    out[#out + 1] = { q = b[1], item = b[2], map = b[3], x = b[4], y = b[5], title = L(b[6], b[7]), where = L(b[8], b[9]), state = st }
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
  local level = ns.isNum(UnitLevel and UnitLevel("player")) and UnitLevel("player") or 1
  -- Prochaine récompense : la première pas encore reçue
  local nextT
  for _, t in ipairs(TIERS) do if not done(t.q) then nextT = t; break end end
  showTiles({
    { n.done .. " / " .. #books, "Livres rapportés", BOOK, #books > 0 and n.done / #books * 100 or nil, n.done == #books and GOLD_T or nil },
    { tostring(n.bag + n.bank), "À rapporter", "Interface\\Icons\\INV_Misc_Bag_08" },
    { tostring(n.todo), "Encore à trouver", "Interface\\Icons\\INV_Misc_Map_01" },
    { nextT and (n.done >= nextT.need and "Maintenant" or tostring(nextT.need - n.done)) or "—",
      nextT and (n.done >= nextT.need and "Récompense à prendre" or "Livres avant la récompense") or "Toutes les récompenses reçues", "Interface\\Icons\\INV_Jewelry_Necklace_07" },
  })
  placeList(LIST_TOP - 88)

  local list = {}
  local function bookRow(b, extra)
    local e = { key = "livre:" .. b.q, title = b.title, quality = 1, icon = BOOK, sub = ns.UiMapName(b.map) .. (b.where ~= "" and " · " .. b.where or "") }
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
    local need = ns.FrEn(t.need .. " livres" .. (t.unsure and " (à confirmer)" or ""), t.need .. " books" .. (t.unsure and " (to confirm)" or ""))
    local left = math.max(0, t.need - n.done)
    list[#list + 1] = { key = "livret:" .. t.q, title = ns.Tr(t.name) .. " · " .. need, quality = 1, icon = "Interface\\Icons\\INV_Misc_Note_02",
      sub = got and ns.Tr("Reçue") or (level < t.lvl and ns.FrEn("À partir du niveau " .. t.lvl .. ". ", "From level " .. t.lvl .. ". ") or "") ..
        ns.FrEn("Un objet au choix :", "One item of your choice:"),
      right = got and "Reçue" or ready and "À prendre" or ns.FrEn("Encore " .. left, left .. " to go"), rightColor = (got or ready) and GREEN_T or nil,
      right2 = "", pct = not got and math.min(100, n.done / t.need * 100) or nil }
    if not got then
      for _, id in ipairs(t.items) do list[#list + 1] = { id = id, key = "livreo:" .. id, indent = 18, sub = ns.FrEn("Au choix", "Your choice"), right = "", right2 = "" } end
    end
  end
  -- À trouver : par zone
  local todo = {}
  for _, b in ipairs(books) do if b.state == "todo" then todo[#todo + 1] = b end end
  table.sort(todo, function(a, b)
    local za, zb = ns.UiMapName(a.map), ns.UiMapName(b.map)
    if za ~= zb then return za < zb end
    return a.title < b.title
  end)
  list[#list + 1] = { header = "À trouver", count = #todo }
  for _, b in ipairs(todo) do
    list[#list + 1] = bookRow(b, { right = "", right2 = "", tip = "Clic : un repère sur la carte · Clic droit : le marquer rapporté",
      onClick = function() ns.GoTo(b.map, b.x, b.y, b.title, true) end, onRightClick = function() ns.ToggleBookMark(b.q); ns:RefreshHub() end })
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

-- Un livre ramassé ou rapporté : la page se met à jour si elle est affichée
local f = CreateFrame("Frame")
for _, e in ipairs({ "QUEST_TURNED_IN", "BAG_UPDATE_DELAYED" }) do pcall(f.RegisterEvent, f, e) end
f:SetScript("OnEvent", function() if ns.RefreshHubSoon then ns:RefreshHubSoon("books") end end)
end)
