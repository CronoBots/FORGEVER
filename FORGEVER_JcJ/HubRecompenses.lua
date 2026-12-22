-- FORGEVER — onglet JcJ, page « Récompenses » (22/12/2026, « je veux voir les objets échangeables contre marques et
-- honneur ») : tout ce qui s'achète chez les vendeurs JcJ, son prix et ce que tu as déjà. Prix : PrixJcJ.lua.
local ADDON, ns = "FORGEVER", FORGEVER_NS -- (module JcJ : la table partagée de FORGEVER, Data.lua)
ns.DeferModule("perso", function()
if not ns.HubEnv then return end
if setfenv then setfenv(1, ns.HubEnv) end
local FrEn = ns.FrEn
local LOOK = { all = false, slot = false, mark = false }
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

  local me, rank = ns:PlayerInfo(), ns:PvPRank()
  local now, soon, later, unknown = {}, {}, {}, {}
  for _, d in ipairs(pieces()) do
    local mine
    if LOOK.all then mine = d.fac == 0 or me.faction == 0 or d.fac == me.faction else mine = ns:CanWear(d, 60) end
    if mine and ns:IsOpen(d) and (not LOOK.slot or S.of[d.loc] == LOOK.slot) then
      local c = ns.PvPCost(d)
      if not LOOK.mark or paidWith(c, LOOK.mark) then
        local need, can = ns:PvPRankRequired(d), ns.PvPCanBuy(d)
        local gain, pct
        if ns:CanWear(d, 60) then gain, pct = ns:UpgradeGain("wfo:" .. d.id) end
        local have = owned(d.id)
        local where = S.label[S.of[d.loc] or ""]
        local e = { id = d.id, _g = gain or -1e9, _r = need,
          sub = (where and (ns.Tr(where) .. " · ") or "") .. (need > 0 and (FrEn("rang ", "rank ") .. need .. " · ") or "") .. (ns.PvPCostShort(d) or ""),
          right = have and FrEn("Tu l'as", "You have it") or gain and gain > 0.05 and string.format("+%.1f", gain) or "", rightColor = GREEN,
          right2 = not have and gain and gain > 0.05 and pct and string.format("+%.0f %%", pct) or "" }
        local to = not (c.honor or c.raw) and unknown or need > rank and later or can and now or soon
        to[#to + 1] = e
      end
    end
  end
  local list = {}
  local function group(title, rows, byRank)
    if #rows == 0 then return end
    table.sort(rows, function(a, b)
      if byRank and a._r ~= b._r then return a._r < b._r end
      if a._g ~= b._g then return a._g > b._g end
      return a.id < b.id
    end)
    list[#list + 1] = { header = title, count = #rows }
    for _, r in ipairs(rows) do list[#list + 1] = r end
  end
  group(FrEn("Tu peux l'acheter maintenant", "You can buy it now"), now)
  group(FrEn("Encore un peu d'honneur ou de marques", "A bit more honor or marks needed"), soon)
  group(FrEn("À un rang plus haut", "At a higher rank"), later, true)
  -- Montures, potions, tabards… : relevés quand tu ouvres un vendeur
  if not LOOK.slot then
    local rows = {}
    for _, x in ipairs(ns.PvPShop()) do
      if not LOOK.mark or paidWith(x.c, LOOK.mark) then
        rows[#rows + 1] = { id = x.id, _g = x.ok and 1 or 0, _r = 0, sub = x.text, noWish = true,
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
