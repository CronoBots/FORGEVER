-- FORGEVER — onglet JcJ, page « Récompenses » (22/12/2026, « je veux voir les objets échangeables contre marques et
-- honneur ») : tout ce qui s'achète chez les vendeurs JcJ, son prix et ce que tu as déjà. Prix : PrixJcJ.lua.
-- 23/12/2026, « affichées par rang, avec les sceaux ; ce qu'il me faut pour les dernières pièces épiques, puis les armes que je
-- veux » : un titre par rang, du plus haut au plus bas, et en tête ce qu'il reste à réunir.
local ADDON, ns = "FORGEVER", FORGEVER_NS -- (module JcJ : la table partagée de FORGEVER, Data.lua)
ns.DeferModule("perso", function()
if not ns.HubEnv then return end
if setfenv then setfenv(1, ns.HubEnv) end
local FrEn = ns.FrEn
local LOOK = { all = false, slot = false, mark = false, rank = false }
local GREEN = { 0.12, 1, 0.2 }

-- Toutes les pièces JcJ de ton camp ; une seule lecture de la base
local pool
local function pieces()
  if not pool then
    pool = {}
    for id in pairs(ns.ITEMS_DB or {}) do
      local d = ns.DBItem(id)
      if d and d.loc and (d.src or ""):sub(1, 1) == "p" then pool[#pool + 1] = d end
    end
  end
  return pool
end
local function owned(id)
  local ok, n = pcall((C_Item and C_Item.GetItemCount) or GetItemCount, id, true)
  return ok and ns.isNum(n) and n > 0
end
local function paidWith(c, mark)
  for _, m in ipairs(c and c.marks or {}) do if m[1] == mark then return true end end
  return false
end

PAGE_FUNCS.pvpshop = function()
  hub.pageTitle:SetText(FrEn("Récompenses JcJ", "PvP rewards"))
  hub.pageSub:SetText(FrEn("Tu as : ", "You have: ") .. ns.PvPPurse())
  clearToolbar()
  local function again() resetScroll(); ns:ShowHub("pvpshop") end
  ns._ToolCheck(1, "Pour ma classe", not LOOK.all, function() LOOK.all = not LOOK.all; again() end).tip = "Seulement ce que ta classe peut porter"
  local S = ns._Slots or { order = {}, label = {}, of = {} }
  local slots = { { false, FrEn("Tous", "All") } }
  for _, g in ipairs(S.order) do slots[#slots + 1] = { g, S.label[g] or g } end
  ns._ToolChoice(2, "Emplacement", slots, LOOK.slot, function(v) LOOK.slot = v; again() end)
  local all = FrEn("Toutes les marques", "All marks")
  local pay, name = { { "", all, on = not LOOK.mark } }, all
  for _, m in ipairs(ns.PvPMarks()) do
    pay[#pay + 1] = { tostring(m[1]), m[2], on = LOOK.mark == m[1] }
    if LOOK.mark == m[1] then name = m[2] end
  end
  ns._ToolMenu(3, name, pay, function(v) LOOK.mark = tonumber(v) or false; again() end)

  local ranks = { { false, FrEn("Tous", "All") }, { 14, "14" }, { 13, "13" }, { 12, "12" }, { 10, "10" }, { 9, "9" }, { 8, "8" }, { 4, "4" }, { 3, "3" }, { 2, "2" }, { 0, FrEn("Sans rang", "No rank") } }
  ns._ToolChoice(4, "Rang", ranks, LOOK.rank, function(v) LOOK.rank = v; again() end)

  local me, rank, info = ns:PlayerInfo(), ns:PvPRank(), ns:PvPInfo()
  local wish = ns:Wishlist()
  local by, unknown, epic, arms = {}, {}, {}, {}
  local function put(need, e) by[need] = by[need] or {}; table.insert(by[need], e) end
  for _, d in ipairs(pieces()) do
    local wear = ns:CanWear(d, 60)
    local mine
    if LOOK.all then mine = d.fac == 0 or me.faction == 0 or d.fac == me.faction else mine = wear end
    if (mine or wear) and ns:IsOpen(d) then
      local c, need = ns.PvPCost(d), ns:PvPRankRequired(d)
      local gain, pct
      if wear then gain, pct = ns:UpgradeGain("wfo:" .. d.id) end
      local have = owned(d.id)
      -- Ce qu'il reste à réunir : une pièce épique par emplacement (la tienne, sinon la meilleure pour toi), et les armes choisies
      if wear and c.seal then
        local g = S.of[d.loc] or d.loc
        local was = epic[g]
        if not was or (have and not was.have) or (have == was.have and (gain or -1e9) > was.gain) then epic[g] = { d = d, have = have, gain = gain or -1e9 } end
      elseif wish[d.id] and need == 14 and not have then arms[#arms + 1] = d end
      if mine and (not LOOK.slot or S.of[d.loc] == LOOK.slot) and (not LOOK.mark or paidWith(c, LOOK.mark)) and (not LOOK.rank or LOOK.rank == need) then
        local where = S.label[S.of[d.loc] or ""]
        local buy = not have and need <= rank and ns.PvPCanBuy(d)
        local up = not have and gain and gain > 0.05
        local e = { id = d.id, _g = gain or -1e9, sub = (where and (ns.Tr(where) .. " · ") or "") .. (ns.PvPCostShort(d) or ""),
          right = have and FrEn("Tu l'as", "You have it") or buy and FrEn("à ta portée", "within reach") or up and string.format("+%.1f", gain) or "", rightColor = GREEN,
          right2 = up and pct and string.format("+%.0f %%", pct) or "" }
        if c.honor or c.raw then put(need, e) else unknown[#unknown + 1] = e end
      end
    end
  end
  -- Les sceaux, en tête de leur rang
  for _, x in ipairs(ns.PvPSeals()) do
    local need = ns:PvPRankRequired({ src = "p", loc = x.loc, q = 4, cls = 4 })
    if not LOOK.mark and (not LOOK.slot or S.of[x.loc] == LOOK.slot) and (not LOOK.rank or LOOK.rank == need) then
      local c, have = { honor = x.honor, marks = {} }, owned(x.id)
      local where = S.label[S.of[x.loc] or ""]
      put(need, { id = x.id, _seal = true, _g = 0, noWish = true, sub = (where and (ns.Tr(where) .. " · ") or "") .. ns._PvPCostText(c),
        right = have and FrEn("Tu l'as", "You have it") or need <= rank and ns._PvPEnough(c) and FrEn("à ta portée", "within reach") or "", rightColor = GREEN,
        right2 = FrEn("Sceau", "Seal") })
    end
  end
  local list = {}
  local function group(title, rows)
    if #rows == 0 then return end
    table.sort(rows, function(a, b)
      if (a._seal or false) ~= (b._seal or false) then return a._seal == true end
      if a._g ~= b._g then return a._g > b._g end
      return a.id < b.id
    end)
    list[#list + 1] = { header = title, count = #rows }
    for _, r in ipairs(rows) do list[#list + 1] = r end
  end
  -- En tête : ce qu'il te reste à réunir
  if not (LOOK.slot or LOOK.mark or LOOK.rank or LOOK.all) then
    local left, n, all8 = {}, 0, 0
    for _, x in pairs(epic) do all8 = all8 + 1; if x.have then n = n + 1 else left[#left + 1] = x.d end end
    if all8 > 0 then
      list[#list + 1] = { header = FrEn("Ce qu'il te reste à réunir", "What you still need") }
      list[#list + 1] = { key = "goal:epic", noWish = true, icon = "Interface\\Icons\\INV_Chest_Plate16", title = FrEn("Armure épique", "Epic armor"),
        sub = #left == 0 and FrEn("Tu as toutes les pièces.", "You have every piece.") or ns.PvPCostTotal(left, false, 1) or "",
        right = n .. "/" .. all8, right2 = FrEn("pièces", "pieces") }
      list[#list + 1] = { key = "goal:arms", noWish = true, icon = "Interface\\Icons\\INV_Sword_39", title = FrEn("Armes que tu veux", "Weapons you want"),
        sub = ns.PvPCostTotal(arms, false, 1) or FrEn("Clic droit sur une arme du rang 14 pour la choisir : son prix s'ajoute ici.", "Right-click a rank 14 weapon to pick it: its price adds up here."),
        right = #arms > 0 and tostring(#arms) or "", right2 = "", onClick = function() LOOK.rank = 14; again() end }
    end
  end
  for r = 14, 0, -1 do
    local t
    if r == 0 then t = FrEn("Sans rang", "No rank needed")
    else
      t = FrEn("Rang ", "Rank ") .. r .. " · " .. ns.Tr(ns:PvPRankTitle(r, info.horde, true) or "")
      if r <= rank then t = t .. " · " .. FrEn("atteint", "reached")
      elseif ns.isNum(info.rankPoints) then
        t = t .. " · " .. string.format(FrEn("encore %s points de rang", "%s rank points to go"), ns.BigNum(math.max(0, ns:PvPRankTotal(r) - info.rankPoints)))
      end
    end
    group(t, by[r] or {})
  end
  -- Montures, potions, tabards… : relevés quand tu ouvres un vendeur
  if not LOOK.slot and not LOOK.rank then
    local rows = {}
    for _, x in ipairs(ns.PvPShop()) do
      if not LOOK.mark or paidWith(x.c, LOOK.mark) then
        rows[#rows + 1] = { id = x.id, _g = x.ok and 1 or 0, sub = x.text, noWish = true,
          right = owned(x.id) and FrEn("Tu l'as", "You have it") or x.ok and FrEn("à ta portée", "within reach") or "", rightColor = GREEN, right2 = "" }
      end
    end
    group(FrEn("Autres objets des vendeurs", "Other vendor items"), rows)
  end
  group(FrEn("Prix pas encore relevé : ouvre le vendeur JcJ une fois", "Price not read yet: open the PvP vendor once"), unknown)
  showRows(list, FrEn("Aucune récompense avec ces choix.", "No reward matches these choices."))
end

-- Honneur gagné, marques reçues, vendeur ouvert : la page ouverte suit
local ev = CreateFrame("Frame")
for _, e in ipairs({ "CURRENCY_DISPLAY_UPDATE", "BAG_UPDATE_DELAYED", "MERCHANT_SHOW" }) do pcall(ev.RegisterEvent, ev, e) end
ev:SetScript("OnEvent", function() if ns.RefreshHubSoon then ns:RefreshHubSoon("pvpshop") end end)
end)
