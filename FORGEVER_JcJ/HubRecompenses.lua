-- FORGEVER — onglet JcJ, page « Récompenses » (22/12/2026, « je veux voir les objets échangeables contre marques et
-- honneur ») : tout ce qui s'achète chez les vendeurs JcJ, son prix et ce que tu as déjà. Prix : PrixJcJ.lua.
-- 23/12/2026, « affichées par rang, avec les sceaux ; ce qu'il me faut pour les dernières pièces épiques, puis les armes que je
-- veux » : un titre par rang, du plus haut au plus bas. « Il faut un sous-menu à Récompenses » : ses vues sont des lignes de la
-- liste de gauche ; « À réunir » additionne tout ce que tu as mis dans tes souhaits, sceaux compris.
local ADDON, ns = "FORGEVER", FORGEVER_NS -- (module JcJ : la table partagée de FORGEVER, Data.lua)
ns.DeferModule("perso", function()
if not ns.HubEnv then return end
if setfenv then setfenv(1, ns.HubEnv) end
local FrEn = ns.FrEn
local LOOK = { view = false, all = false, slot = false, mark = false, rank = false }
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
local function owned(id) return ns.PvPOwned(id) ~= nil end -- (PrixJcJ.lua)
local function ownedText(id) return ns.PvPOwned(id) == "epic" and FrEn("Tu as l'épique", "You have the epic") or FrEn("Tu l'as", "You have it") end
-- Montures, tabards… que le vendeur t'a refusés à ta dernière visite (PrixJcJ.lua)
local function lockText() return FrEn("refusé par le vendeur", "refused by the vendor") end
local function lockTip() return FrEn("À ta dernière visite, le vendeur ne te laissait pas l'acheter (rang, niveau ou monte). Rouvre-le pour vérifier.", "On your last visit, the vendor would not let you buy it (rank, level or riding). Open it again to check.") end
local function paidWith(c, mark)
  for _, m in ipairs(c and c.marks or {}) do if m[1] == mark then return true end end
  return false
end

---------------------------------------------------------------------------
-- Vues : lignes de la liste de gauche, sous « Récompenses »
---------------------------------------------------------------------------
local VIEWS = {
  { "goal", "À réunir", "INV_Misc_Note_02", "Tout l'honneur et toutes les marques qu'il te faut pour ce que tu veux." },
  { "armor", "Armures", "INV_Chest_Plate16", "Les armures PvP, rang par rang." },
  { "arms", "Armes et boucliers", "INV_Sword_39", "Armes, boucliers et objets tenus en main, rang par rang." },
  { "seals", "Sceaux", "INV_Misc_Rune_07", "Un sceau transforme la pièce bleue du même emplacement en pièce épique." },
  { "other", "Autres objets", "INV_Misc_Bag_10", "Montures, potions, tabards : relevés quand tu ouvres un vendeur PvP." },
}
local ARM = { INVTYPE_2HWEAPON = true, INVTYPE_WEAPON = true, INVTYPE_WEAPONMAINHAND = true, INVTYPE_WEAPONOFFHAND = true, INVTYPE_RANGED = true,
  INVTYPE_RANGEDRIGHT = true, INVTYPE_THROWN = true, INVTYPE_RELIC = true, INVTYPE_SHIELD = true, INVTYPE_HOLDABLE = true }
local function openView(v)
  LOOK.view, LOOK.slot, LOOK.mark, LOOK.rank = v, false, false, false -- (une vue s'ouvre toujours entière : plus de filtre oublié)
  resetScroll(); ns:ShowHub("pvpshop")
end
function ns._ShopLines()
  local out = {}
  -- (01/01/2027 : deux lignes ; armures, armes, sceaux et le reste se choisissent en haut de la boutique)
  local here = hub.page == "pvpshop"
  out[1] = { key = "goal", name = VIEWS[1][2], icon = "Interface\\Icons\\" .. VIEWS[1][3], solo = true, on = here and LOOK.view == "goal", click = function() openView("goal") end }
  out[2] = { key = "shop", name = "Boutique", icon = "Interface\\Icons\\INV_Misc_Coin_02", solo = true, on = here and LOOK.view ~= "goal", click = function() openView(false) end }
  return out
end
function ns._ShopHome() openView(false) end
HX.VIEWS.pvpshop = { when = function() return LOOK.view ~= "goal" end }
for i, l in ipairs({ { false, "Tout" }, { "armor", "Armures" }, { "arms", "Armes et boucliers" }, { "seals", "Sceaux" }, { "other", "Autres" } }) do
  HX.VIEWS.pvpshop[i] = { "pvpshop", l[2], on = function() return (LOOK.view or false) == l[1] end, set = function() LOOK.view, LOOK.slot, LOOK.mark, LOOK.rank = l[1], false, false, false end }
end
ns._ShopOpen = openView
HX.pageView.pvpshop = { function() return LOOK.view end, function(v) if LOOK.view ~= v then LOOK.view, LOOK.slot, LOOK.mark, LOOK.rank = v, false, false, false end end }

---------------------------------------------------------------------------
-- Ce qu'il faut réunir : une ligne par monnaie, avec sa barre (aussi sur « Mon JcJ »)
---------------------------------------------------------------------------
-- Honneur d'une partie, en moyenne, d'après celles que l'addon a notées ; nil : aucune
local function honorPerGame()
  local sum, n = 0, 0
  for _, x in ipairs(ns.BGStats and ns:BGStats() or {}) do if x.honorGame and x.current ~= false then sum, n = sum + x.honorGame * x.n, n + x.n end end
  return n > 0 and sum / n >= 1 and sum / n or nil
end
local function coinIcon(id)
  if id then return itemIcon(id) end
  local ok, x = pcall(function() return C_CurrencyInfo.GetCurrencyInfo(1792) end)
  return ok and type(x) == "table" and x.iconFileID or "Interface\\Icons\\INV_Misc_Coin_02"
end
function ns._WantRows(w, other, col)
  local out, per = {}, nil
  for _, x in ipairs(ns.PvPWantCoins(w, other)) do
    local miss = math.max(0, x.need - x.have)
    local sub
    if other then sub = ""
    elseif miss == 0 then sub = FrEn("Réuni", "All set")
    else
      sub = string.format(FrEn("il t'en manque %s", "%s to go"), ns.BigNum(miss))
      if x.id then sub = sub .. " · " .. ns.N(math.ceil(miss / 3), FrEn("victoire", "win"), FrEn("victoires", "wins"))
      else
        per = per or honorPerGame()
        if per then sub = sub .. " · " .. FrEn("environ ", "about ") .. ns.N(math.ceil(miss / per), FrEn("partie", "game"), FrEn("parties", "games")) end
      end
    end
    out[#out + 1] = { key = "coin:" .. tostring(x.id), title = x.name, quality = 1, noWish = true, col = col, icon = coinIcon(x.id), sub = sub,
      right = other and ns.BigNum(x.need) or ns.BigNum(x.have) .. " / " .. ns.BigNum(x.need), rightColor = not other and miss == 0 and GREEN or nil,
      right2 = "", pct = not other and math.min(100, x.have / x.need * 100) or nil }
  end
  return out
end
-- La fiche de « À réunir » (23/12/2026, « ça ne me dit pas quel total d'honneur et de marques je dois farmer » : les totaux
-- partaient avec la liste) : l'honneur qui manque en grand, les marques à droite, toujours visibles.
local function goalHead(w, other, done8, all8)
  local coins = ns.PvPWantCoins(w, other)
  local rows, per = ns._WantRows(w, other), honorPerGame()
  local honor, marks, wins, side = nil, 0, 0, {}
  for i, x in ipairs(coins) do
    local miss = math.max(0, x.need - x.have)
    if not x.id then honor = { need = x.need, have = x.have, miss = miss }
    else
      marks, wins = marks + miss, wins + math.ceil(miss / 3)
      local r = rows[i]
      side[#side + 1] = { _miss = miss, _i = i, icon = r.icon, id = x.id, title = x.name, sub = r.sub, right = r.right, color = other and { 1, 0.82, 0.3 } or miss == 0 and GREEN or { 1, 0.65, 0.3 } }
    end
  end
  table.sort(side, function(p, q) if p._miss ~= q._miss then return p._miss > q._miss end return p._i < q._i end)
  local unknown = 0
  for _, e in ipairs(w.list) do if not e.have and not (e.c.honor or e.c.marks) then unknown = unknown + 1 end end
  local title
  local due = {}
  if honor and honor.miss > 0 then due[1] = ns.BigNum(honor.miss) .. " " .. FrEn("honneur", "honor") end
  if marks > 0 then due[#due + 1] = ns.N(marks, FrEn("marque", "mark"), FrEn("marques", "marks")) end
  if #due > 0 then title = table.concat(due, " + ")
  elseif #coins == 0 and unknown > 0 then title = FrEn("Prix pas encore relevés", "Prices not read yet")
  else title = FrEn("Tu as de quoi tout prendre", "You can afford it all") end
  local line = unknown > 0 and FrEn("sans compter ", "not counting ") .. ns.N(unknown, FrEn("prix inconnu : ouvre le vendeur PvP", "unknown price: open the PvP vendor"), FrEn("prix inconnus : ouvre le vendeur PvP", "unknown prices: open the PvP vendor"))
    or honor and not other and string.format(FrEn("Tu as %s sur %s", "You have %s out of %s"), ns.BigNum(honor.have), ns.BigNum(honor.need)) or ""
  local games = honor and honor.miss > 0 and per and math.ceil(honor.miss / per)
  -- Le rang qu'il te faut pour tout prendre (« ne pas oublier le rang nécessaire pour l'avoir »)
  local need, rank, info, ask = ns.PvPWantRank(w), ns:PvPRank(), ns:PvPInfo(), ""
  if need > 0 and other then ask = FrEn("Rang " .. need .. " nécessaire", "Rank " .. need .. " needed")
  elseif need > rank then
    ask = FrEn("Rang " .. need .. " nécessaire, tu es " .. rank, "Rank " .. need .. " needed, you are " .. rank)
    if ns.isNum(info.rankPoints) then ask = ask .. " · " .. string.format(FrEn("encore %s points de rang", "%s rank points to go"), ns.BigNum(math.max(0, ns:PvPRankTotal(need) - info.rankPoints))) end
  elseif need > 0 then ask = "|cff59ff73" .. FrEn("Rang " .. need .. " nécessaire : atteint", "Rank " .. need .. " needed: reached") .. "|r" end
  -- (ce qui reste à prendre : une pièce déjà à toi ne se farme plus)
  local togo = 0
  for _, e in ipairs(w.list) do if not e.have then togo = togo + 1 end end
  ns._Hero({ icon = coinIcon(false), over = (#due > 0 and FrEn("À farmer pour tout ce que tu veux", "To farm for everything you want") or FrEn("Pour tout ce que tu veux", "For everything you want")) .. " · " .. ns.N(#due > 0 and togo or #w.list, FrEn("objet", "item"), FrEn("objets", "items")),
    title = title, line = line, todo = ask, pct = honor and not other and math.min(100, honor.have / honor.need * 100) or nil,
    stats = { games and { "~ " .. games, FrEn("parties pour l'honneur", "games for the honor") } or { honor and not other and math.floor(math.min(1, honor.have / honor.need) * 100) .. " %" or "—", FrEn("de l'honneur réuni", "of the honor gathered") },
      { wins, FrEn("victoires pour les marques", "wins for the marks"), wins == 0 and GREEN or nil },
      not other and all8 > 0 and { done8 .. " / " .. all8, FrEn("pièces épiques à toi", "epic pieces owned") } or nil },
    head = FrEn("Marques", "Marks"), rows = side,
    none = FrEn("Aucune marque à farmer pour ce que tu veux.", "No marks to farm for what you want.") })
  -- (la fiche montre trois sortes de marques : la quatrième, s'il y en a une, reste dans la liste)
  return side[4] and rows[side[4]._i] or nil
end
-- Un rang que le jeu ne laisse pas encore atteindre (son plafond de la semaine, son dernier rang de la saison) ; nil :
-- atteignable, ou le jeu n'a rien dit
local function shutRank(info, r)
  if r <= (info.rank or 0) then return nil end
  if ns.isNum(info.seasonMax) and info.seasonMax > 0 and r > info.seasonMax then return FrEn("pas accessible cette saison", "not available this season") end
  if ns.isNum(info.weekRank) and info.weekRank > 0 and r > info.weekRank then return FrEn("pas encore accessible cette semaine", "not available yet this week") end
end
-- La vue « À réunir » : le total, ce que tu veux, puis l'armure épique qui te manque
local function goalView(epic, order)
  local other = ns:PlanForKey() and true or false
  local wish = ns:HubWishlist()
  local w = ns.PvPWantOf(wish, other)
  local list = {}
  local left, n, all8, new = {}, 0, 0, {}
  for _, g in ipairs(order) do
    local x = epic[g]
    if x then
      all8 = all8 + 1
      if x.have then n = n + 1 elseif not wish[x.d.id] then left[#left + 1] = x; new[#new + 1] = x.d.id end
    end
  end
  if #w.list == 0 then
    list[1] = { header = FrEn("Choisis ce que tu veux", "Pick what you want") }
    list[2] = { key = "goal:how", noWish = true, quality = 1, icon = "Interface\\Icons\\INV_Misc_Note_02", title = FrEn("Clic droit sur une armure, une arme ou un sceau", "Right-click an armor piece, a weapon or a seal"),
      sub = FrEn("Il rejoint tes souhaits, et tout l'honneur et les marques à réunir s'additionnent ici.", "It joins your wishlist, and all the honor and marks you need add up here."), onClick = function() openView(false) end }
  else
    local more = goalHead(w, other, n, all8)
    if more then list[1] = more end
    list[#list + 1] = { header = FrEn("Ce que tu veux", "What you want"), count = #w.list }
    -- Ce que le jeu ne permet pas d'un coup : plus d'honneur que son plafond, un rang fermé cette semaine (25/12/2026)
    local info = ns:PvPInfo()
    if not other and ns.isNum(info.honorMax) and w.honor > info.honorMax then
      list[#list + 1] = { key = "goal:cap", noWish = true, quality = 1, icon = coinIcon(false), title = FrEn("Plafond d'honneur : ", "Honor cap: ") .. ns.BigNum(info.honorMax),
        sub = FrEn("Tu ne peux pas en garder plus à la fois : achète au fur et à mesure.", "You can't hold more at once: buy as you go.") }
    end
    local need = ns.PvPWantRank(w)
    local shut = not other and shutRank(info, need)
    if shut then
      list[#list + 1] = { key = "goal:week", noWish = true, quality = 1, icon = "Interface\\Icons\\INV_Misc_PocketWatch_01", title = FrEn("Rang ", "Rank ") .. need .. " : " .. shut,
        sub = (ns.isNum(info.seasonMax) and info.seasonMax > 0 and need > info.seasonMax) and FrEn("Le jeu s'arrête au rang " .. info.seasonMax .. " cette saison.", "The game stops at rank " .. info.seasonMax .. " this season.")
          or FrEn("Cette semaine, le jeu te laisse monter jusqu'au rang " .. info.weekRank .. ".", "This week, the game lets you go up to rank " .. info.weekRank .. ".") }
    end
    -- (ce que tu as déjà à la fin ; le reste, du rang le plus bas au plus haut)
    local rows, at = {}, {}
    for i, e in ipairs(w.list) do rows[i] = e; at[e] = (e.have and 1000 or 0) + (ns.PvPNeedRank(e.id) or 0) + i / 1000 end
    table.sort(rows, function(a, b) return at[a] < at[b] end)
    for _, e in ipairs(rows) do
      local need = ns.PvPNeedRank(e.id)
      local late = not other and need > ns:PvPRank()
      list[#list + 1] = { id = e.id, sub = not e.have and ns._PvPCostText(e.c, other) or "", right = e.have and ownedText(e.id) or late and FrEn("rang ", "rank ") .. need or e.c.locked and lockText() or not other and ns._PvPEnough(e.c) and FrEn("à ta portée", "within reach") or "",
        rightColor = (e.have or not (late or e.c.locked)) and GREEN or { 1, 0.65, 0.3 }, extraTip = not e.have and e.c.locked and lockTip() or nil, right2 = not late and not e.have and need > 0 and FrEn("rang ", "rank ") .. need or "" }
    end
  end
  -- L'armure épique : seulement les pièces qui ne sont pas déjà parmi celles que tu veux, au-dessus
  if all8 > 0 and not other and (#left > 0 or n == all8) then
    list[#list + 1] = { header = FrEn("Ton armure épique", "Your epic armor") .. " · " .. n .. "/" .. all8 }
    if #new > 0 then
      list[#list + 1] = { key = "goal:epic", noWish = true, quality = 1, icon = "Interface\\Icons\\INV_Chest_Plate16", title = FrEn("Vouloir toute l'armure épique", "Want the whole epic armor"),
        sub = FrEn("Clic : ajoute à tes souhaits les pièces qui te manquent.", "Click: adds the pieces you are missing to your wishlist."), right = "+" .. #new, right2 = FrEn("pièces", "pieces"),
        onClick = function() for _, id in ipairs(new) do wish[id] = true end; ns:RefreshHub() end }
    end
    if #left == 0 then list[#list + 1] = { key = "goal:epicdone", noWish = true, quality = 1, icon = "Interface\\RaidFrame\\ReadyCheck-Ready", title = FrEn("Tu as toutes les pièces.", "You have every piece.") } end
    for _, x in ipairs(left) do
      local need = ns:PvPRankRequired(x.d)
      list[#list + 1] = { id = x.d.id, sub = ns.PvPCostShort(x.d) or "", right = need > ns:PvPRank() and FrEn("rang ", "rank ") .. need or ns.PvPCanBuy(x.d) and FrEn("à ta portée", "within reach") or "",
        rightColor = need > ns:PvPRank() and { 1, 0.65, 0.3 } or GREEN, right2 = x.gain > 0.05 and string.format("+%.1f", x.gain) or "" }
    end
  end
  return list
end

PAGE_FUNCS.pvpshop = function()
  hub.pageTitle:SetText(FrEn("Récompenses PvP", "PvP rewards"))
  local V
  for _, l in ipairs(VIEWS) do if l[1] == LOOK.view then V = l end end
  if V then hub.pageTitle:SetText(ns.Tr("Récompenses PvP") .. " · " .. ns.Tr(V[2])) end
  hub.pageSub:SetText((V and ns.Tr(V[4]) .. " " or "") .. FrEn("Tu as : ", "You have: ") .. ns.PvPPurse())
  clearToolbar()
  local function again() resetScroll(); ns:ShowHub("pvpshop") end
  local view = LOOK.view
  local gear = not view or view == "armor" or view == "arms" -- (les autres vues : pas de filtre d'équipement)
  local S = ns._Slots or { order = {}, label = {}, of = {} }
  local slots = { { false, FrEn("Tous", "All") } }
  for _, g in ipairs(S.order) do slots[#slots + 1] = { g, S.label[g] or g } end
  if gear then ns._ToolChoice(2, "Emplacement", slots, LOOK.slot, function(v) LOOK.slot = v; again() end) end
  local all = FrEn("Toutes les marques", "All marks")
  local pay, name = { { "", all, on = not LOOK.mark } }, all
  for _, m in ipairs(ns.PvPMarks()) do
    pay[#pay + 1] = { tostring(m[1]), m[2], on = LOOK.mark == m[1] }
    if LOOK.mark == m[1] then name = m[2] end
  end
  -- Ta classe et la marque demandée : une seule liste (quatre boutons au plus sur la ligne du titre, « Voir » compris)
  if gear then
    table.insert(pay, 1, { "class", "Pour ma classe", on = not LOOK.all }); table.insert(pay, 2, { header = FrEn("Payé avec", "Paid with") })
    local nOn = (LOOK.all and 0 or 1) + (LOOK.mark and 1 or 0)
    ns._ToolMenu(1, FrEn("Filtres", "Filters") .. (nOn > 0 and " (" .. nOn .. ")" or ""), pay, function(v)
      if v == "class" then LOOK.all = not LOOK.all else LOOK.mark = tonumber(v) or false end
      again()
    end)
  elseif view == "other" then ns._ToolMenu(1, name, pay, function(v) LOOK.mark = tonumber(v) or false; again() end) end
  local ranks = { { false, FrEn("Tous", "All") }, { 14, "14" }, { 13, "13" }, { 12, "12" }, { 10, "10" }, { 9, "9" }, { 8, "8" }, { 4, "4" }, { 3, "3" }, { 2, "2" }, { 0, FrEn("Sans rang", "No rank") } }
  if gear and view ~= "arms" then ns._ToolChoice(3, "Rang", ranks, LOOK.rank, function(v) LOOK.rank = v; again() end) end

  local me, rank, info = ns:PlayerInfo(), ns:PvPRank(), ns:PvPInfo()
  local by, unknown, epic = {}, {}, {}
  local got = {} -- déjà à toi : à part, tout en bas, jamais parmi ce qu'il y a à acheter
  local function put(need, e) by[need] = by[need] or {}; table.insert(by[need], e) end
  -- La même pièce existe en deux exemplaires (un par camp : même nom, mêmes statistiques) : une seule ligne. Celle que tu
  -- as, sinon celle de tes souhaits, sinon celle dont le prix a été lu.
  local twin, wished = {}, ns:HubWishlist()
  local function sign(d)
    local t = {}
    for k, v in pairs(d.stats or {}) do t[#t + 1] = k .. "=" .. tostring(v) end
    table.sort(t)
    return table.concat({ tostring(ns.KeptItemName(d.id)), d.loc or "", ((d.fac or 0) == 0 or d.fac == me.faction) and "" or tostring(d.fac), tostring(d.sub), tostring(d.ilvl), table.concat(t, ",") }, "|")
  end
  local function worth(d) return owned(d.id) and 3 or wished[d.id] and 2 or not (ns.PvPCost(d) or {}).est and 1 or 0 end
  for _, d in ipairs(gear and pieces() or {}) do
    local k = ns:IsOpen(d) and sign(d)
    local was = k and twin[k]
    if k and (not was or worth(d) > worth(was)) then twin[k] = d end
  end
  for _, d in ipairs((gear or view == "goal") and pieces() or {}) do
    local wear = ns:CanWear(d, 60)
    local mine
    if LOOK.all then mine = d.fac == 0 or me.faction == 0 or d.fac == me.faction else mine = wear end
    if (mine or wear) and ns:IsOpen(d) then
      local c, need = ns.PvPCost(d), ns:PvPRankRequired(d)
      local gain, pct
      if wear then gain, pct = ns:UpgradeGain("wfo:" .. d.id) end
      local have = owned(d.id)
      -- L'armure épique : une pièce par emplacement (la tienne, sinon la meilleure pour toi)
      if wear and c.seal then
        local g = S.of[d.loc] or d.loc
        local was = epic[g]
        if not was or (have and not was.have) or (have == was.have and (gain or -1e9) > was.gain) then epic[g] = { d = d, have = have, gain = gain or -1e9 } end
      end
      if gear and mine and twin[sign(d)] == d and (not view or (view == "arms") == (ARM[d.loc] or false)) and (not LOOK.slot or S.of[d.loc] == LOOK.slot) and (not LOOK.mark or paidWith(c, LOOK.mark)) and (not LOOK.rank or LOOK.rank == need) then
        local where = S.label[S.of[d.loc] or ""]
        local buy = not have and need <= rank and ns.PvPCanBuy(d)
        local up = not have and gain and gain > 0.05
        local e = { id = d.id, _g = gain or -1e9, sub = (where and (ns.Tr(where) .. " · ") or "") .. (ns.PvPCostShort(d) or ""),
          right = have and ownedText(d.id) or buy and FrEn("à ta portée", "within reach") or up and string.format("+%.1f", gain) or "", rightColor = GREEN,
          right2 = up and pct and string.format("+%.0f %%", pct) or "" }
        if have then got[#got + 1] = e elseif c.honor or c.raw then put(need, e) else unknown[#unknown + 1] = e end
      end
    end
  end
  -- Les sceaux, en tête de leur rang
  for _, x in ipairs(ns.PvPSeals()) do
    local need = ns:PvPRankRequired({ src = "p", loc = x.loc, q = 4, cls = 4 })
    if (not view or view == "seals") and not LOOK.mark and (not LOOK.slot or S.of[x.loc] == LOOK.slot) and (not LOOK.rank or LOOK.rank == need) then
      local c, have = { honor = x.honor, marks = {} }, owned(x.id)
      local where = S.label[S.of[x.loc] or ""]
      local e = { id = x.id, _seal = true, _g = 0, sub = (where and (ns.Tr(where) .. " · ") or "") .. (have and "" or ns._PvPCostText(c)),
        right = have and ownedText(x.id) or need <= rank and ns._PvPEnough(c) and FrEn("à ta portée", "within reach") or "", rightColor = GREEN }
      if have then e.sub = where and ns.Tr(where) or ""; got[#got + 1] = e else put(need, e) end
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
  if view == "goal" then showRows(goalView(epic, S.order), ""); return end
  -- En tête de la page entière : ce que tu veux déjà, en une ligne
  if not (view or LOOK.slot or LOOK.mark or LOOK.rank or LOOK.all) then
    local other = ns:PlanForKey() and true or false
    local w = ns.PvPWantOf(ns:HubWishlist(), other)
    local ids = {}
    for _, e in ipairs(w.list) do ids[#ids + 1] = { id = e.id } end
    list[#list + 1] = { header = FrEn("À réunir", "To gather") }
    list[#list + 1] = { key = "goal:all", noWish = true, quality = 1, icon = "Interface\\Icons\\INV_Misc_Note_02", title = FrEn("Tout ce que tu veux", "Everything you want"),
      sub = ns.PvPCostTotal(ids, other, 1) or FrEn("Clic droit sur une pièce, une arme ou un sceau : son prix s'ajoute ici.", "Right-click a piece, a weapon or a seal: its price adds up here."),
      right = #ids > 0 and tostring(#ids) or "", right2 = "", onClick = function() openView("goal") end }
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
      local shut = shutRank(info, r)
      if shut then t = t .. " · " .. shut end
    end
    group(t, by[r] or {})
  end
  -- Montures, potions, tabards… : relevés quand tu ouvres un vendeur
  if (not view or view == "other") and not LOOK.slot and not LOOK.rank then
    local rows = {}
    for _, x in ipairs(ns.PvPShop()) do
      if not LOOK.mark or paidWith(x.c, LOOK.mark) then
        -- (une potion déjà dans tes sacs se rachète ; une monture ou un tabard, non)
        local once = owned(x.id) and not (ns.isNum(x.stack) and x.stack > 1)
        local to = once and got or rows
        to[#to + 1] = { id = x.id, _g = x.ok and 1 or 0, sub = once and "" or x.text,
          right = once and ownedText(x.id) or x.ok and FrEn("à ta portée", "within reach") or x.locked and lockText() or "",
          rightColor = (once or not x.locked) and GREEN or { 1, 0.65, 0.3 }, extraTip = not once and x.locked and lockTip() or nil, right2 = "" }
      end
    end
    if view == "other" and #rows == 0 and #got > 0 and not LOOK.mark then
      list[#list + 1] = { key = "other:how", noWish = true, quality = 1, icon = "Interface\\Icons\\INV_Misc_Bag_10", title = FrEn("Ouvre un vendeur PvP pour voir le reste", "Open a PvP vendor to see the rest"),
        sub = FrEn("Ses montures, potions et tabards seront listés ici, avec leur prix.", "Its mounts, potions and tabards will be listed here, with their price.") }
    end
    group(FrEn("Autres objets des vendeurs", "Other vendor items"), rows)
  end
  group(FrEn("Prix pas encore relevé : ouvre le vendeur PvP une fois", "Price not read yet: open the PvP vendor once"), unknown)
  group(FrEn("Déjà à toi", "Already yours"), got)
  showRows(list, view == "other" and not LOOK.mark and FrEn("Ouvre une fois un vendeur PvP : ses montures, potions et tabards seront listés ici.", "Open a PvP vendor once: its mounts, potions and tabards will be listed here.")
    or FrEn("Aucune récompense avec ces choix.", "No reward matches these choices."))
end

-- Honneur gagné, marques reçues, vendeur ouvert : la page ouverte suit
local ev = CreateFrame("Frame")
for _, e in ipairs({ "CURRENCY_DISPLAY_UPDATE", "BAG_UPDATE_DELAYED", "MERCHANT_SHOW" }) do pcall(ev.RegisterEvent, ev, e) end
ev:SetScript("OnEvent", function() if ns.RefreshHubSoon then ns:RefreshHubSoon("pvpshop") end end)
end)
