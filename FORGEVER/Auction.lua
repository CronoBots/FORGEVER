local ADDON, ns = ...

-- Hôtel des ventes : lecture de tout ce qui est en vente (bouton « Lire les prix »), améliorations triées par gain et
-- par prix, prix connus, recherche, vente, achat et annulation (écrans : AHTab.lua).
-- Règles du jeu : la lecture ne part que sur ton clic ; un clic = une mise en vente, un achat ou une annulation (le jeu
-- refuse ces trois demandes à un addon qui les ferait seul) ; jamais plus vite que ce que le jeu accepte (ns.AHReady).
-- Écrit d'après la documentation et la fenêtre de Blizzard (Blizzard_AuctionHouseUI).

local scanning = false
local upEpoch = 0 -- prix lu à l'unité, offre à toi résolue : la liste des améliorations en vente est à refaire
local ahFrame = CreateFrame("Frame")

-- Hôtels des ventes neutres (Baie-du-Butin, Gadgetzan, Long-Guet) : d'autres offres que celles de ton camp, et une commission
-- de 15 % au lieu de 5 % (table AuctionHouse du client Forever, wago.tools, build 1.60.1.71346). Leurs prix sont gardés à
-- part, et jamais envoyés à la guilde.
local NEUTRAL_MAPS = { [1434] = true, [1446] = true, [1452] = true } -- Strangleronce, Tanaris, Berceau-de-l'Hiver
local neutral = false
local function atNeutral()
  local ok, id = pcall((C_Map and C_Map.GetBestMapForUnit) or function() end, "player")
  for _ = 1, 4 do
    if not (ok and ns.isNum(id)) then return false end
    if NEUTRAL_MAPS[id] then return true end
    local ok2, info = pcall(C_Map.GetMapInfo or function() end, id)
    ok, id = ok2, ok2 and type(info) == "table" and info.parentMapID or nil
  end
  return false
end
function ns.AHNeutral() return neutral end
function ns.AHCutRate() return neutral and 0.15 or 0.05 end

local function homeKey()
  local fg = UnitFactionGroup and UnitFactionGroup("player") or "?"
  return (GetRealmName() or "?") .. "-" .. fg
end
local function realmKey() return neutral and homeKey() .. "-Neutral" or homeKey() end

-- Prix gardés en colonnes (02/01/2027 : une petite table par prix, 15 000 en mémoire) : data.pp[objet] = prix, data.pn =
-- nombre en vente (absent : un seul ; 0 : pas connu), data.po = une des tiennes dans le lot. Prix de la guilde : data.gp =
-- prix, data.gt = heure de lecture × 1024 + numéro de qui l'a lu dans data.gw, data.gn = nombre, data.gx = reçu d'un joueur
-- croisé (1 ; 2 : à relayer). data.prices et data.guild se lisent et s'écrivent toujours objet par objet, { p, n, own } et
-- { p, t, by, n, x, fwd } : ce sont des vues, vides pour le jeu qui les sauvegarde. Pour tout parcourir : ns._AHPairs (fiche
-- par fiche) ou ns._AHCol (les objets seuls). Une table ordinaire posée à leur place (sauvegarde d'avant) est rangée en
-- colonnes dès qu'on la rencontre. Une fiche lue est une copie : la réécrire pour la changer.
local VIEW = setmetatable({}, { __mode = "k" }) -- [vue] = { of = données, col = nom de la colonne des prix }
local shaped = setmetatable({}, { __mode = "k" }) -- données déjà rangées une fois
local isNum = ns.isNum
local function priceGet(d, id)
  local p = d.pp[id]
  if p == nil then return nil end
  local n = d.pn[id]
  if n == nil then n = 1 elseif n == 0 then n = nil end
  if d.po and d.po[id] then return { p = p, n = n, own = true } end
  return { p = p, n = n }
end
local function priceSet(d, id, x)
  if type(x) ~= "table" or not isNum(x.p) then
    d.pp[id], d.pn[id] = nil, nil
    if d.po then d.po[id] = nil end
    return
  end
  local n = isNum(x.n) and x.n or 0
  if n == 1 then n = nil end
  d.pp[id] = x.p
  if d.pn[id] ~= n then d.pn[id] = n end
  if x.own then d.po = d.po or {}; d.po[id] = true elseif d.po then d.po[id] = nil end
end
local WHO = 1024 -- (1 023 noms au plus ; au-delà, le prix reste, sans nom)
local whoOf = setmetatable({}, { __mode = "k" }) -- [data.gw] = { [nom] = numéro }
local function whoNumber(d, by)
  if type(by) ~= "string" then return 0 end
  local m = whoOf[d.gw]
  if not m then m = {}; for i, n in ipairs(d.gw) do m[n] = i end; whoOf[d.gw] = m end
  local i = m[by]
  if not i then
    i = #d.gw + 1
    if i >= WHO then return 0 end
    d.gw[i], m[by] = by, i
  end
  return i
end
local function guildGet(d, id)
  local p = d.gp[id]
  if p == nil then return nil end
  local t, x = d.gt[id] or 0, d.gx[id]
  return { p = p, t = math.floor(t / WHO), by = d.gw[t % WHO], n = d.gn[id], x = x and true or nil, fwd = x == 2 or nil }
end
local function guildSet(d, id, e)
  if type(e) ~= "table" or not isNum(e.p) then d.gp[id], d.gt[id], d.gn[id], d.gx[id] = nil, nil, nil, nil return end
  d.gp[id], d.gt[id] = e.p, math.floor(isNum(e.t) and e.t or 0) * WHO + whoNumber(d, e.by)
  d.gn[id] = isNum(e.n) and e.n or nil
  d.gx[id] = e.fwd and 2 or e.x and 1 or nil
end
local function view(d, col, get, set)
  local v = setmetatable({}, { __index = function(_, id) return get(d, id) end, __newindex = function(_, id, x) set(d, id, x) end })
  VIEW[v] = { of = d, col = col, get = get }
  return v
end
local function isView(v, d) local x = v and VIEW[v]; return x and x.of == d or false end
local function shape(d)
  local src = d.prices
  if not isView(src, d) then
    -- (au chargement, la vue revient vide et ses colonnes pleines ; une table posée ensuite remplace tout)
    if type(d.pp) ~= "table" or type(d.pn) ~= "table" or shaped[d] or type(src) == "table" and next(src) ~= nil then d.pp, d.pn, d.po = {}, {}, nil end
    d.prices = view(d, "pp", priceGet, priceSet)
    for id, x in pairs(type(src) == "table" and src or {}) do priceSet(d, id, x) end
  end
  src = d.guild
  if src ~= nil and not isView(src, d) then
    if type(d.gp) ~= "table" or type(d.gt) ~= "table" or type(d.gw) ~= "table" or shaped[d] or type(src) == "table" and next(src) ~= nil then
      d.gp, d.gt, d.gn, d.gx, d.gw = {}, {}, {}, {}, {}
    end
    d.gn, d.gx = type(d.gn) == "table" and d.gn or {}, type(d.gx) == "table" and d.gx or {}
    d.guild = view(d, "gp", guildGet, guildSet)
    for id, x in pairs(type(src) == "table" and src or {}) do guildSet(d, id, x) end
  end
  shaped[d] = true
  return d
end
ns._AHShape = shape
-- Les objets d'une liste de prix : sa colonne (à ne pas modifier), ou la table elle-même si elle est ordinaire
local function col(t) local v = t and VIEW[t]; if v then return v.of[v.col] end return t or {} end
ns._AHCol = col
function ns._AHPairs(t)
  local v = t and VIEW[t]
  if not v then return pairs(t or {}) end
  local d, get, c = v.of, v.get, v.of[v.col]
  return function(_, id)
    id = next(c, id)
    if id ~= nil then return id, get(d, id) end
  end, c, nil
end
-- Les données de l'hôtel des ventes du moment, sans les créer
local function peek()
  local d = ns.db and ns.db.ah and ns.db.ah[realmKey()]
  if d and (not isView(d.prices, d) or d.guild ~= nil and not isView(d.guild, d)) then shape(d) end
  return d
end

-- Scan interrompu (rechargement, déconnexion, demande refusée) : les prix d'avant sont rendus, les nouveaux gardés.
-- Pendant le scan, les colonnes d'avant attendent à côté (data._pp, data._pn)
local function restorePrev(d)
  if d._prev then -- (sauvegarde d'avant)
    for id, p in pairs(d._prev) do if d.pp[id] == nil then d.prices[id] = p end end
    d._prev = nil
  end
  if not d._pp then return end
  for id, p in pairs(d._pp) do if d.pp[id] == nil then d.pp[id], d.pn[id] = p, d._pn and d._pn[id] end end
  d._pp, d._pn = nil, nil
end

-- home : toujours l'hôtel des ventes de ton camp (prix de la guilde, tes achats, tes mises en vente)
-- Prix lus un par un (recherche, lecture partielle) : deux colonnes, data.rp[objet] = prix et data.rt[objet] = heure,
-- au lieu d'une petite table { p, t } par objet (29/12/2026 : 6 000 petites tables, 430 Ko de moins en mémoire et une
-- sauvegarde plus courte). L'ancienne forme data.reagents, d'une sauvegarde d'avant ou écrite par une reprise, est
-- rangée en colonnes dès qu'on la rencontre : tout passe par les trois fonctions ci-dessous.
-- (l'ancienne forme, quand elle est là, dit tout : elle remplace les colonnes, comme une sauvegarde d'avant)
local function packReagents(d)
  local old = d.reagents
  d.reagents = nil
  if type(old) == "table" then d.rp, d.rt = {}, {} end
  if type(d.rp) ~= "table" then d.rp = {} end
  if type(d.rt) ~= "table" then d.rt = {} end
  if type(old) ~= "table" then return end
  for id, r in pairs(old) do
    if type(r) == "table" and ns.isNum(r.p) then d.rp[id], d.rt[id] = r.p, ns.isNum(r.t) and r.t or 0 end
  end
end
-- Prix et heure d'un objet lu seul, ou rien
function ns.AHReagent(d, id)
  if type(d) ~= "table" then return nil end
  if d.reagents ~= nil then packReagents(d) end
  local p = d.rp and d.rp[id]
  if p == nil then return nil end
  return p, d.rt and d.rt[id] or 0
end
function ns.AHSetReagent(d, id, p, t)
  if d.reagents ~= nil or type(d.rp) ~= "table" or type(d.rt) ~= "table" then packReagents(d) end
  d.rp[id], d.rt[id] = p, t
end
-- Les deux colonnes, pour tout parcourir : prix par objet, heure par objet
function ns.AHReagents(d)
  if type(d) ~= "table" then return {}, {} end
  if d.reagents ~= nil or type(d.rp) ~= "table" or type(d.rt) ~= "table" then packReagents(d) end
  return d.rp, d.rt
end

function ns:AHData(home)
  self.db.ah = self.db.ah or {}
  local k = home and homeKey() or realmKey()
  local d = self.db.ah[k]
  if not d then d = { t = 0, prices = {} }; self.db.ah[k] = d end
  if not isView(d.prices, d) or d.guild ~= nil and not isView(d.guild, d) then shape(d) end
  if not scanning then restorePrev(d) end
  if d.variants and d.variantsV ~= 2 then ns._AHPackVariants(d) end
  return d
end

-- Prix avec les pièces du jeu (or, argent, cuivre), comme dans les fenêtres de Blizzard
local COIN = {
  g = "|TInterface\\MoneyFrame\\UI-GoldIcon:0:0:2:0|t",
  s = "|TInterface\\MoneyFrame\\UI-SilverIcon:0:0:2:0|t",
  c = "|TInterface\\MoneyFrame\\UI-CopperIcon:0:0:2:0|t",
}
-- Montant arrondi pour les infobulles : pièces d'or seules à partir de 100 po, or et argent à partir de 1 po
function ns.MoneyShort(copper)
  copper = math.floor(tonumber(copper) or 0)
  if copper >= 1000000 then return ns.MoneyText(math.floor(copper / 10000 + 0.5) * 10000) end
  if copper >= 10000 then return ns.MoneyText(math.floor(copper / 100 + 0.5) * 100) end
  return ns.MoneyText(copper)
end
function ns.MoneyText(copper)
  copper = math.floor(tonumber(copper) or 0)
  local g, s, c = math.floor(copper / 10000), math.floor(copper / 100) % 100, copper % 100
  local parts = {}
  if g > 0 then parts[#parts + 1] = (BreakUpLargeNumbers and BreakUpLargeNumbers(g) or tostring(g)) .. COIN.g end
  if s > 0 or (g > 0 and c > 0) then parts[#parts + 1] = s .. COIN.s end
  if c > 0 or #parts == 0 then parts[#parts + 1] = c .. COIN.c end
  return table.concat(parts, " ")
end

function ns:IsAHOpen()
  return (AuctionHouseFrame and AuctionHouseFrame:IsShown()) or (AuctionFrame and AuctionFrame:IsShown()) or false
end

-- Le jeu limite le rythme des demandes à l'hôtel des ventes : faux s'il retarderait ou perdrait la prochaine
-- (vrai quand il ne sait pas le dire)
function ns.AHReady()
  local ready = C_AuctionHouse and C_AuctionHouse.IsThrottledMessageSystemReady
  if not ready then return true end
  local ok, v = pcall(ready)
  return not (ok and v == false)
end

-- Un long travail, un peu à chaque image (02/01/2027, « quand il scanne l'HV, gros pics de lag ») : work() en fait une
-- petite tranche et rend vrai quand tout est fini. On s'arrête au bout de SLICE millisecondes, quelle que soit la
-- puissance de l'ordinateur ; avant, les paquets étaient fixes, et un petit ordinateur en souffrait.
local SLICE = 2.5
function ns._Smooth(work, done)
  local function step()
    local ms = debugprofilestop
    local t = ms and ms()
    repeat
      local ok, over = pcall(work)
      if not ok or over then if done then done() end return end
    until t and ms() - t > SLICE
    C_Timer.After(0, step)
  end
  C_Timer.After(0, step)
end

-- « progress » : le scan avance, seul le texte suit (la page, ses comparaisons et ses tris sont refaits à la fin)
local function setStatus(text, progress)
  ns.ahStatus = text
  if progress then
    local h = WFOHubFrame
    -- (vue « Vendre » : son sous-titre dit autre chose, il attend la page)
    if h and h:IsShown() and h.page == "ah" and not h.ahVendor and h.pageSub then h.pageSub:SetText(text) end
    return
  end
  if ns.RefreshHub then ns:RefreshHub("ah") end
end

-- Historique : prix le plus bas de chaque jour, 14 jours au plus (« jour:prix,jour:prix »)
local HIST_DAYS = 14
local KEEP = HIST_DAYS * 86400 -- un prix lu il y a plus longtemps n'est plus montré
-- Graphique des prix (option « ahChart », 13/12/2026 : « un historique des prix qui construit un graphique avec chaque
-- scan ») : 30 jours gardés au lieu de 14, et aujourd'hui heure par heure. Option coupée : la sauvegarde reste légère.
local CHART_DAYS = 30
local function charting() return ns.Confort and ns:Confort("ahChart") == true or false end
-- Prix du jour d'un objet, ajouté à son historique ; keep : jours gardés
local function noteDay(data, id, price, keep)
  keep = keep or (charting() and CHART_DAYS or HIST_DAYS)
  data.hist = data.hist or {}
  local day, out, found = math.floor(time() / 86400), {}, false
  for d, v in (data.hist[id] or ""):gmatch("(%d+):(%d+)") do
    d, v = tonumber(d), tonumber(v)
    if d == day then v = math.min(v, math.floor(price)); found = true end
    if day - d < keep then out[#out + 1] = d .. ":" .. v end
  end
  if not found then out[#out + 1] = day .. ":" .. math.floor(price) end
  data.hist[id] = table.concat(out, ",")
  if ns._AHTrendsStale then ns._AHTrendsStale() end -- (la liste « En hausse / En baisse » suit ce prix)
end
-- Aujourd'hui, heure par heure : le prix le plus bas de chaque heure où il a été lu (« heure:prix,… », heure comptée
-- depuis le début du jour de l'historique). Oublié le lendemain : son prix le plus bas reste dans l'historique.
-- 24 points au plus par objet, même avec une lecture tous les quarts d'heure.
local function noteHour(data, id, price)
  local now = time()
  local day = math.floor(now / 86400)
  local td = data.today
  if not (td and td.d == day and type(td.p) == "table") then td = { d = day, p = {} }; data.today = td end
  local h, out, found = math.floor(now % 86400 / 3600), {}, false
  for hh, v in (td.p[id] or ""):gmatch("(%d+):(%d+)") do
    hh, v = tonumber(hh), tonumber(v)
    if hh == h then v = math.min(v, math.floor(price)); found = true end
    out[#out + 1] = hh .. ":" .. v
  end
  if not found then out[#out + 1] = h .. ":" .. math.floor(price) end
  td.p[id] = table.concat(out, ",")
end
-- Après une lecture complète, par paquets (des milliers d'objets : d'un seul coup, le jeu marquait un arrêt).
-- Rend une fonction à rappeler jusqu'à ce qu'elle dise vrai ; many : objets à traiter cette fois.
-- low : prix de variantes lus par cette lecture ({ [objet] = { [suffixe] = prix } }), rangés d'abord, un objet à la fois
-- only : les seuls prix lus par une lecture interrompue (les autres, plus vieux, n'entrent pas dans la journée)
local function historyWork(data, low, only)
  data.hist = data.hist or {}
  local day, ids, i = math.floor(time() / 86400), {}, 0
  local chart = charting()
  local keep = chart and CHART_DAYS or HIST_DAYS
  if not chart then data.today = nil end
  for id in pairs(only or col(data.prices)) do ids[#ids + 1] = id end
  local sold = #ids
  for id in pairs(data.hist) do if not (only or col(data.prices))[id] then ids[#ids + 1] = id end end
  local vids, k = {}, 0
  for id in pairs(low or {}) do vids[#vids + 1] = id end
  return function(many)
    while k < #vids and many > 0 do
      k, many = k + 1, many - 1
      ns._AHMergeVariants(data, vids[k], low[vids[k]])
    end
    for _ = 1, many do
      i = i + 1
      local id = ids[i]
      if not id then return true end
      local p = (only or data.prices)[id]
      if p and p.own then -- (peut-être ton prix : noté par ownResolved, une fois celui des autres connu)
      elseif p then
        noteDay(data, id, p.p, keep)
        if chart then noteHour(data, id, p.p) end
      elseif i > sold then
        -- Objet plus en vente : ses jours trop vieux sont retirés aussi (sinon l'historique gardait pour toujours
        -- chaque objet vu une fois, et la sauvegarde grossissait de semaine en semaine)
        local out = {}
        for d, v in tostring(data.hist[id] or ""):gmatch("(%d+):(%d+)") do
          if day - tonumber(d) < keep then out[#out + 1] = d .. ":" .. v end
        end
        data.hist[id] = #out > 0 and table.concat(out, ",") or nil
      end
    end
  end
end
ns._AHHistoryWork = historyWork -- (tests)

-- Prix habituel (celui du milieu des jours précédents, sans aujourd'hui : une offre folle ne le fausse pas), nombre de
-- jours, prix le plus bas vu ; data : les prix d'un autre hôtel des ventes que celui du moment
function ns:AHHistory(id, data)
  data = data or peek()
  local h = data and data.hist and data.hist[id]
  if not h then return nil end
  local today = math.floor(time() / 86400)
  local t, low = {}, nil
  for d, v in h:gmatch("(%d+):(%d+)") do
    d, v = tonumber(d), tonumber(v)
    -- (les 14 derniers jours, même quand le graphique en garde 30)
    if today - d < HIST_DAYS then
      if d ~= today then t[#t + 1] = v end
      low = low and math.min(low, v) or v
    end
  end
  local n = #t
  if n == 0 then return nil, 0, low end
  table.sort(t)
  return (t[math.floor((n + 1) / 2)] + t[math.ceil((n + 1) / 2)]) / 2, n, low
end
-- Tendances (24/12/2026) : le dernier prix lu de chaque composant ou consommable, comparé à son prix habituel (celui du
-- milieu des jours d'avant). Il faut un prix lu aujourd'hui ou hier et au moins trois jours d'avant ; l'équipement, aux
-- prix trop changeants, n'y est pas. Rend { up = hausses, down = baisses, fam = moyenne par famille, n = objets suivis },
-- chaque ligne { id, pct, now, usual, days }. Refait seulement après une nouvelle lecture des prix.
local TREND_MIN, TREND_DAYS, TREND_FLOOR = 10, 3, 20 -- % d'écart, jours d'historique, prix habituel le plus bas (cuivre)
local FAMILIES = { [5] = "cloth", [6] = "leather", [7] = "metal", [9] = "herb", [12] = "enchant" } -- sous-classes des composants
ns.AH_FAMILIES = { "cloth", "metal", "herb", "leather", "enchant" }
local trendCache
local trendEpoch = 0 -- (un prix lu en passant refait la liste : ns._AHTrendsStale, appelé là où les prix changent)
function ns._AHTrendsStale() trendEpoch = trendEpoch + 1 end
function ns:AHTrends()
  local data = peek()
  local today = math.floor(time() / 86400)
  local stamp = tostring(data and data.t) .. ":" .. today .. ":" .. realmKey() .. ":" .. trendEpoch
  if trendCache and trendCache.stamp == stamp then return trendCache end
  local out = { stamp = stamp, up = {}, down = {}, fam = {}, n = 0 }
  local instant = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
  local sums = {}
  for id, h in pairs(data and data.hist or {}) do
    local ok, _, _, _, _, _, class, sub = pcall(instant, id)
    if ok and (class == 7 or class == 0 or class == 5) and type(h) == "string" then
      local last, now, before = -1, nil, {}
      for d, v in h:gmatch("(%d+):(%d+)") do
        d, v = tonumber(d), tonumber(v)
        if today - d < HIST_DAYS then
          if d > last then
            if now then before[#before + 1] = now end
            last, now = d, v
          else before[#before + 1] = v end
        end
      end
      -- « Maintenant » : le dernier prix lu aujourd'hui, pas le plus bas de la journée que garde l'historique (une
      -- hausse dans la journée n'était jamais montrée, 24/12/2026). Dernier relevé d'hier : la ligne dit « hier ».
      local old = now and last < today or nil
      if now and last == today then
        local okP, p, t = pcall(self.AHPriceInfo, self, id)
        if okP and ns.isNum(p) and ns.isNum(t) and math.floor(t / 86400) == today then now = p end
      end
      if now and today - last <= 1 and #before >= TREND_DAYS then
        table.sort(before)
        local nb = #before
        local usual = (before[math.floor((nb + 1) / 2)] + before[math.ceil((nb + 1) / 2)]) / 2
        if usual >= TREND_FLOOR then
          local pct = (now - usual) / usual * 100
          out.n = out.n + 1
          local fam = class == 7 and FAMILIES[sub]
          if fam then
            local s = sums[fam] or { sum = 0, n = 0 }
            sums[fam] = s
            s.sum, s.n = s.sum + pct, s.n + 1
          end
          if math.abs(pct) >= TREND_MIN then
            local t = pct > 0 and out.up or out.down
            t[#t + 1] = { id = id, pct = pct, now = now, usual = usual, days = nb, old = old }
          end
        end
      end
    end
  end
  table.sort(out.up, function(a, b) if a.pct ~= b.pct then return a.pct > b.pct end return a.id < b.id end)
  table.sort(out.down, function(a, b) if a.pct ~= b.pct then return a.pct < b.pct end return a.id < b.id end)
  for _, k in ipairs(ns.AH_FAMILIES) do
    local s = sums[k]
    if s and s.n >= 3 then out.fam[#out.fam + 1] = { key = k, pct = s.sum / s.n, n = s.n } end
  end
  trendCache = out
  return out
end
-- Jours connus, du plus ancien au plus récent : { { jour (en jours depuis 1970), prix }, … }
function ns:AHDays(id)
  local data = peek()
  local out = {}
  for d, v in tostring(data and data.hist and data.hist[id] or ""):gmatch("(%d+):(%d+)") do out[#out + 1] = { tonumber(d), tonumber(v) } end
  table.sort(out, function(a, b) return a[1] < b[1] end)
  return out
end
-- Points d'aujourd'hui, heure par heure (option « ahChart ») : { { heure (0 à 23, depuis le début du jour), prix }, … }
function ns:AHHours(id)
  local data = peek()
  local td = data and data.today
  local out = {}
  if not (td and td.d == math.floor(time() / 86400) and type(td.p) == "table") then return out end
  for h, v in tostring(td.p[id] or ""):gmatch("(%d+):(%d+)") do out[#out + 1] = { tonumber(h), tonumber(v) } end
  table.sort(out, function(a, b) return a[1] < b[1] end)
  return out
end

-- Gain à partir duquel une affaire vaut la peine : 10 pa par exemplaire (demandé le 18/12/2026)
ns.AH_DEAL_MIN = 1000
-- Bonne affaire : au moins 20 % sous le prix habituel d'au moins 3 jours, et 10 pa de moins au moins
function ns:AHDeal(id, price)
  local avg, n = self:AHHistory(id)
  if not (avg and n >= 3 and price and price > 0) then return nil, avg end
  local pct = (avg - price) / avg * 100
  if pct >= 20 and avg - price >= ns.AH_DEAL_MIN then return pct, avg end
  return nil, avg
end

-- Variantes d'un objet (« … du singe ») : une seule chaîne par objet, « suffixe:prix@heure,suffixe:prix@heure » (22/12/2026 :
-- une entrée par variante faisait 45 000 clés, la moitié du poids de la sauvegarde). Lues par ce motif partout.
local VARIANT = "(%-?%d+):(%d+)@(%d+)"
-- Prix ajoutés aux variantes d'un objet ; new = { [suffixe] = prix } ; old : ce qui a été lu avant cette heure est oublié
local function mergeVariants(data, id, new, old)
  local out, hour = {}, math.floor(time() / 3600)
  for s, p, h in tostring(data.variants[id] or ""):gmatch(VARIANT) do
    if not (new and new[tonumber(s)]) and not (old and tonumber(h) * 3600 < old) then out[#out + 1] = s .. ":" .. p .. "@" .. h end
  end
  for s, p in pairs(new or {}) do out[#out + 1] = s .. ":" .. math.floor(p) .. "@" .. hour end
  data.variants[id] = #out > 0 and table.concat(out, ",") or nil
end
-- Sauvegarde d'avant (« objet:suffixe » → « prix@heure ») : rangée une fois, à la première lecture de ces prix
local function packVariants(data)
  if not data.variants or data.variantsV == 2 then return end
  local by = {}
  for k, v in pairs(data.variants) do
    local id, s = tostring(k):match("^(%d+):(%-?%d+)$")
    if id and tostring(v):find("^%d+@%d+$") then
      id = tonumber(id)
      local t = by[id]
      if not t then t = {}; by[id] = t end
      t[#t + 1] = s .. ":" .. v
    end
  end
  for id, t in pairs(by) do by[id] = table.concat(t, ",") end
  data.variants, data.variantsV = by, 2
end
ns._AHPackVariants = packVariants
ns._AHMergeVariants = function(data, id, new)
  packVariants(data)
  data.variants, data.variantsV = data.variants or {}, 2
  mergeVariants(data, id, new)
end

-- Prix lus un par un et variantes : oubliés au bout de 14 jours. Rend une fonction à rappeler jusqu'à ce qu'elle dise vrai
-- (les objets sont notés d'abord : ces listes peuvent changer entre deux images)
local function pruneWork(data)
  local old = time() - KEEP
  local rp, rt = ns.AHReagents(data)
  local function keys(t) local l = {}; for id in pairs(t or {}) do l[#l + 1] = id end return l end
  local jobs = {
    { keys(rt), function(id) if rp[id] == nil or (rt[id] or 0) < old then rp[id], rt[id] = nil, nil end end },
    { keys(rp), function(id) if (rt[id] or 0) < old then rp[id], rt[id] = nil, nil end end },
    { keys(data.depth), function(id) if (tonumber(tostring(data.depth[id]):match("^(%d+)|")) or 0) < old then data.depth[id] = nil end end },
    { keys(data.variants), function(id)
      for h in tostring(data.variants[id] or ""):gmatch("@(%d+)") do if tonumber(h) * 3600 < old then mergeVariants(data, id, nil, old) break end end
    end },
  }
  local j, i = 1, 0
  return function()
    for _ = 1, 25 do
      local job = jobs[j]
      if not job then return true end
      i = i + 1
      if job[1][i] == nil then j, i = j + 1, 0 else job[2](job[1][i]) end
    end
  end
end

-- Rangement après une lecture complète : historique, oubli des vieux prix, envoi à la guilde, un peu par image.
-- Déconnexion avant la fin : l'historique est terminé d'un coup (la sauvegarde s'écrit juste après).
local tidying, HIST_STEP = nil, 20
local function tidy(data, share, low, only)
  local work = historyWork(data, low, only)
  tidying = work
  local gone = false -- (une autre lecture a pris la suite)
  ns._Smooth(function()
    if tidying ~= work then gone = true return true end
    return work(HIST_STEP)
  end, function()
    if gone then return end
    tidying = nil
    ns._Smooth(pruneWork(data), function()
      if share and ns.ShareAHPrices then C_Timer.After(0, function() pcall(ns.ShareAHPrices, ns) end) end
    end)
  end)
end
do
  local out = CreateFrame("Frame")
  out:RegisterEvent("PLAYER_LOGOUT")
  out:SetScript("OnEvent", function() if tidying then pcall(tidying, math.huge); tidying = nil end end)
end

-- Recettes que tu ne connais pas, en vente : un mot à l'écran après une lecture des prix (la nôtre ou une lecture
-- complète), seulement si tu as allumé l'option
function ns._AHSayRecipes()
  if not (ns.RecipesOnSale and ns.ConfortOn and ns:ConfortOn("ahRecipeSay")) then return end
  ns._ros = nil -- (la liste d'avant la lecture ne compte plus)
  local okR, onSale = pcall(ns.RecipesOnSale, ns)
  if okR and type(onSale) == "table" and #onSale > 0 then
    ns.NoticeAuto("ahRecipeSay", #onSale > 1 and string.format(ns.FrEn("%d recettes que tu ne connais pas sont en vente.", "%d recipes you don't know are on sale."), #onSale)
      or ns.FrEn("Une recette que tu ne connais pas est en vente.", "A recipe you don't know is on sale."))
  end
end
-- complete : tout l'hôtel des ventes a été lu (faux : fenêtre fermée ou jeu muet en route) ; cut : sa commission
local function finish(data, count, rows, low, complete, cut)
  if not scanning then return end
  scanning = false
  if C_Timer and C_Timer.After then C_Timer.After(0, function() pcall(ns._AHSayRecipes) end) end
  -- Résultat partiel (autre recherche faite pendant le scan, catégorie filtrée…) : on fusionne avec
  -- le dernier scan complet au lieu de l'écraser (sinon « 0 amélioration en vente » après 500 offres)
  -- Lecture complète mais courte : fusion seulement avec un scan complet de moins d'un jour. Lecture interrompue : fusion
  -- toujours. L'heure des anciens prix ne bouge pas : seuls ceux qui viennent d'être lus sont datés de maintenant.
  local prev, prevN, prevT = data._pp, data.n or 0, data.fullT or 0
  local prevQ = data._pn
  local had = prev and next(prev) ~= nil
  if count == 0 and had then
    -- Aucune offre lue (hôtel des ventes refermé avant la réponse, serveur muet) : les prix d'avant, à leur date
    restorePrev(data)
  else
    local only
    if had and (not complete or prevN > 0 and count < prevN * 0.5 and time() - prevT < 86400) then
      only = {}
      for id, p in ns._AHPairs(data.prices) do
        -- (peut-être le tien : le prix d'avant reste)
        if p.own then data.po[id] = nil; data.pp[id], data.pn[id] = prev[id], prevQ and prevQ[id]
        else only[id] = p; ns.AHSetReagent(data, id, p.p, time()) end
      end
      restorePrev(data)
      if complete then count = prevN end
      upEpoch = upEpoch + 1
    elseif complete then
      data.n, data.fullT, data.t = count, time(), time()
    elseif count > 0 then
      data.t = time() -- (première lecture, interrompue : rien à garder d'avant)
    end
    data._prev, data._pp, data._pn = nil, nil, nil
    tidy(data, count > 0, low, only) -- puis prix envoyés à la guilde (GuildAH.lua)
  end
  ahFrame:UnregisterAllEvents()
  ahFrame:SetScript("OnUpdate", nil)
  ahFrame:SetScript("OnEvent", nil) -- (elle tenait la liste de toutes les offres en mémoire : 10 Mo)
  ns.ahStatus = complete and string.format("Lecture terminée : %d offres", count)
    or string.format(ns.FrEn("Lecture interrompue : %d offres lues", "Reading interrupted: %d listings read"), count)
  if ns.BagPricesSoon then ns.BagPricesSoon() end
  ns:InvalidateCaches("bags")
  -- La fenêtre de l'addon n'est jamais ouverte d'office : mise à jour seulement si elle est déjà ouverte sur l'HV.
  -- (Rien dans la discussion, demandé le 11/12/2026 : améliorations en vente et bonnes affaires ont leur page.)
  if ns.RefreshHub then ns:RefreshHub("ah") end
  -- (lecture interrompue : les bonnes affaires d'une partie de l'hôtel des ventes ne remplacent pas une liste plus longue)
  if count > 0 and rows and rows.n > 0 then ns:AHFindDeals(rows, data, cut, not complete) end
  if count > 0 then ns:AHOwnCheck(rows and rows.mine, data) end
end

-- Tes propres enchères ne comptent pas dans « le prix le plus bas » : la liste du jeu ne dit que « une des tiennes est
-- dedans » ; les offres de ces objets-là (une vingtaine au plus, à la suite, au rythme du jeu) sont relues, et le prix
-- devient celui du moins cher des autres vendeurs (aucun autre : plus de prix). Comme OneForAll (AHScan.lua), qui
-- écarte les offres dont tu es le vendeur.
local OWN_MAX = 20
local ownResolved -- (plus bas, avec les prix lus en passant)
function ns:AHOwnCheck(rows, from)
  local data, n = from or self:AHData(), 0
  for _, r in ipairs(rows or {}) do
    local p = r.own and r.suf == 0 and data.prices[r.id]
    if p and p.own and n < OWN_MAX then
      n = n + 1
      local key = { itemID = r.id, itemLevel = r.lvl or 0, itemSuffix = 0, battlePetSpeciesID = 0 }
      ns.AHAsk("own:" .. r.id, function() C_AuctionHouse.SendSearchQuery(key, ns.AHSorts("Price", "Buyout"), true) end)
    end
  end
  return n
end

---------------------------------------------------------------------------
-- Bonnes affaires, cherchées dans la liste que la lecture vient de donner (demande du 11/12/2026) :
--   « vendor » : en vente moins cher que ce qu'un marchand t'en donne (gain sûr, sans commission) ;
--   « dis »    : moins cher que ce que son désenchantement rapporte (si tu es enchanteur) ;
--   « market » : bien en dessous de son prix habituel (3 jours connus au moins), commission de l'HV comptée.
-- La liste ne donne que le prix le plus bas et le nombre total en vente : les offres exactes sont relues quand tu
-- choisis une ligne (ns:AHDealUnits).
---------------------------------------------------------------------------
local DEAL_PCT = 0.75     -- 25 % au moins sous le prix habituel
local DEAL_ORDER = { vendor = 1, dis = 2, market = 3 }
local DEAL_MAX = 100      -- par sorte
-- Prix au-dessus duquel l'affaire n'en est plus une
local function dealLimit(kind, value, cut)
  if kind == "vendor" then return value - 1 elseif kind == "dis" then return value * (1 - (cut or ns.AHCutRate())) * 0.9 end
  return value * DEAL_PCT
end
-- Toutes les lignes d'une lecture, en colonnes (02/01/2027) : une petite table par ligne faisait 50 000 tables, plus de
-- 15 Mo que le jeu devait ensuite nettoyer, d'où une part des saccades. mine : lignes où une de tes enchères est dedans.
local function newRows() return { n = 0, id = {}, lvl = {}, suf = {}, p = {}, q = {}, own = {}, mine = {} } end
local function putRow(rows, id, lvl, suf, p, q, own)
  local i = rows.n + 1
  rows.n = i
  rows.id[i], rows.lvl[i], rows.suf[i], rows.p[i], rows.q[i] = id, lvl, suf, p, q
  if own then rows.own[i] = true; rows.mine[#rows.mine + 1] = { id = id, lvl = lvl, suf = suf, own = true } end
  return i
end
-- Une ligne : l'affaire trouvée, faux s'il n'y en a pas, nil si le jeu n'a pas encore chargé l'objet.
-- know : ce que le jeu a déjà dit de chaque objet pendant cette recherche (ses variantes ont la même fiche)
local function dealOf(r, enchanter, data, cut, know)
  local quality, sell = know.q[r.id], know.sell[r.id]
  if quality == nil then
    local GetInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo
    local ok, name, _, qual, _, _, _, _, _, _, _, price = pcall(GetInfo, r.id)
    if not (ok and name) then return nil end
    quality, sell = qual or false, price or false
    know.q[r.id], know.sell[r.id] = quality, sell
  end
  local function deal(kind, value, gain) return { kind = kind, id = r.id, lvl = r.lvl, suf = r.suf, p = r.p, n = r.n, v = math.floor(value + 0.5), g = math.floor(gain + 0.5) } end
  if ns.isNum(sell) and sell - r.p >= ns.AH_DEAL_MIN then return deal("vendor", sell, sell - r.p) end
  -- (la moins chère est déjà à toi)
  if r.own then return false end
  local best
  if enchanter and ns.isNum(quality) and quality >= 2 and quality <= 4 and ns.DisenchantOf then
    local value, missing = know.dis[r.id], know.miss[r.id]
    if value == nil then
      value, missing = ns:DisenchantOf(r.id)
      know.dis[r.id], know.miss[r.id] = value or false, missing
    end
    if value and not missing and r.p <= dealLimit("dis", value, cut) then
      local gain = value * (1 - cut) - r.p
      if gain >= ns.AH_DEAL_MIN then best = deal("dis", value, gain) end
    end
  end
  if r.suf == 0 then
    local usual, days = ns:AHHistory(r.id, data)
    if usual and days >= 3 and r.p <= dealLimit("market", usual) then
      local gain = usual * (1 - cut) - r.p
      if gain >= ns.AH_DEAL_MIN and not (best and best.g >= gain) then best = deal("market", usual, gain) end
    end
  end
  return best or false
end
local dealRun, dealing = 0, false
function ns:AHFindingDeals() return dealing end
-- Un peu à chaque image, pour ne pas figer le jeu. Les objets que le jeu n'a pas encore en mémoire lui sont demandés une
-- seule fois chacun, peu à la fois : avant, une demande par ligne, jusqu'à 50 000 d'un coup, et le jeu prévient tous les
-- addons à chaque réponse. Les affaires déjà sûres s'affichent tout de suite, la liste se complète ensuite.
-- rows : voir newRows ; data, cut : les prix et la commission de l'hôtel des ventes qui a été lu (sa fenêtre peut se
-- fermer avant la fin) ; partial : lecture interrompue, une liste plus longue déjà connue reste
local ASK, ASK_GAP, ASK_PASSES = 15, 0.05, 6
ns._ahLoading = {} -- objets demandés pour cette recherche (Main.lua : leur arrivée ne redessine pas la page un par un)
function ns:AHFindDeals(rows, data, cut, partial)
  data, cut = data or self:AHData(), cut or ns.AHCutRate()
  dealRun = dealRun + 1
  local run, found, pass = dealRun, {}, 0
  local okR, ranks = pcall(self.MyProfessionRanks or function() return {} end, self)
  local enchanter = okR and ranks[333] ~= nil
  local know = { q = {}, sell = {}, dis = {}, miss = {} }
  local before, shown = data.deals, nil
  dealing = true
  wipe(ns._ahLoading)
  local function publish()
    dealing = false
    -- (une affaire déjà montrée puis achetée ou retirée ne revient pas)
    local gone = {}
    if shown then
      for d in pairs(shown) do gone[d] = true end
      for _, d in ipairs(data.deals and data.deals.list or {}) do gone[d] = nil end
    end
    table.sort(found, function(a, b)
      if a.kind ~= b.kind then return DEAL_ORDER[a.kind] < DEAL_ORDER[b.kind] end
      if a.g ~= b.g then return a.g > b.g end
      if a.id ~= b.id then return a.id < b.id end
      if a.suf ~= b.suf then return a.suf < b.suf end
      return a.lvl < b.lvl
    end)
    local list, n = {}, { vendor = 0, dis = 0, market = 0 }
    for _, d in ipairs(found) do
      n[d.kind] = n[d.kind] + 1
      if n[d.kind] <= DEAL_MAX and not gone[d] then list[#list + 1] = d end
    end
    if not (partial and type(before) == "table" and type(before.list) == "table" and #before.list > #list) then
      data.deals = { t = time(), list = list }
      shown = shown or {}
      for _, d in ipairs(list) do shown[d] = true end
    end
    if ns._AHSeen then ns._AHSeen("deals") end
  end
  local function done()
    publish()
    if next(ns._ahLoading) then
      wipe(ns._ahLoading)
      if ns.RefreshHubItems then pcall(ns.RefreshHubItems, ns) end
    end
  end
  local walk
  -- Objets manquants : ASK à la fois, puis une seconde pour les dernières réponses
  local function load(need, left)
    local at = 0
    local function some()
      if run ~= dealRun then return end
      for _ = 1, ASK do
        at = at + 1
        local id = need[at]
        if not id then C_Timer.After(1, function() walk(left) end) return end
        ns._ahLoading[id] = true
        if C_Item and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, id) end
      end
      C_Timer.After(ASK_GAP, some)
    end
    some()
  end
  local r = {}
  walk = function(list)
    local i, last, left, need, seen = 0, list and #list or rows.n, {}, {}, {}
    ns._Smooth(function()
      if run ~= dealRun then return true end
      for _ = 1, 20 do
        i = i + 1
        if i > last then return true end
        local k = list and list[i] or i
        local id = rows.id[k]
        if seen[id] then left[#left + 1] = k -- (pas encore chargé : ses autres variantes attendent aussi)
        else
          r.id, r.lvl, r.suf, r.p, r.n, r.own = id, rows.lvl[k], rows.suf[k], rows.p[k], rows.q[k], rows.own[k]
          local ok, d = pcall(dealOf, r, enchanter, data, cut, know)
          if ok and d == nil then seen[id] = true; need[#need + 1] = id; left[#left + 1] = k
          elseif ok and d then found[#found + 1] = d end
        end
      end
    end, function()
      if run ~= dealRun then return end
      pass = pass + 1
      if #need == 0 or pass >= ASK_PASSES then done() return end
      if pass == 1 then publish() end
      load(need, left)
    end)
  end
  walk()
end
function ns:AHDeals()
  local d = self:AHData().deals
  return d and d.list or {}, d and d.t or 0
end
-- Offres d'une affaire encore intéressantes : nombre, coût total, gain total (revente comprise)
function ns:AHDealUnits(deal, offers)
  local n, cost, limit = 0, 0, dealLimit(deal.kind, deal.v)
  for _, o in ipairs(offers) do
    local free = o.n - (o.mine or 0)
    if o.p <= limit and free > 0 then n, cost = n + free, cost + o.p * free end
  end
  return n, cost, math.floor(n * deal.v * (deal.kind == "vendor" and 1 or 1 - ns.AHCutRate()) - cost + 0.5)
end
-- Affaire partie (achetée, retirée, ou sans achat immédiat) : sa ligne s'en va
function ns:AHDropDeal(deal)
  local list = self:AHDeals()
  for i, d in ipairs(list) do if d == deal then table.remove(list, i) return true end end
end

---------------------------------------------------------------------------
-- Objets « … du singe », « … de l'aigle » : même numéro, stats et prix différents. Leur prix est gardé par suffixe,
-- « prix@heure » (des milliers de variantes : une courte chaîne chacune).
-- Dans un lien de Forever, le suffixe est un « bonus » (item:15267::::::::60:1485::1:1:12721 : « Brutaliseur du singe »),
-- et l'hôtel des ventes lui donne un autre numéro (itemSuffix) : la correspondance s'apprend dès qu'on voit les deux
-- ensemble, sur un objet de tes sacs ou dans une offre (WFO_DB.ahSuffix).
---------------------------------------------------------------------------
local function bonusOf(link)
  local s = ns.isStr(link) and link:match("item:([%d%-:]+)")
  if not s then return nil end
  local f = {}
  for x in (s .. ":"):gmatch("([^:]*):") do f[#f + 1] = tonumber(x) or 0 end
  if (f[7] or 0) ~= 0 then return f[7], 1 end -- (ancienne écriture)
  local n = f[13] or 0
  if n > 0 and n < 10 then return f[14], n end
end
ns._AHBonus = bonusOf -- (tests)
local function learnSuffix(link, suffix)
  local b, n = bonusOf(link)
  if not (b and n == 1 and ns.db and ns.isNum(suffix)) then return end
  ns.db.ahSuffix = ns.db.ahSuffix or {}
  if suffix == 0 and (ns.db.ahSuffix[b] or 0) ~= 0 then return end -- (offre sans variante dans sa clé : la correspondance connue reste)
  ns.db.ahSuffix[b] = suffix
end
-- Suffixe d'un lien pour l'hôtel des ventes ; nil : objet ordinaire, ou correspondance pas encore apprise
-- Les deux numérotations se suivent (bonus 12725 → suffixe 14305, 12730 → 14310) : deux correspondances apprises qui
-- donnent le même écart suffisent pour les autres, si cette variante de l'objet a vraiment été vue en vente.
-- Numéro que l'hôtel des ventes donne à la variante d'un lien. D'abord ce que tes relevés ont vu ; sinon les tables du jeu
-- (VariantesData.lua : le numéro du nom de la variante ; 38 variantes apprises en jeu sur 38 identiques, 23/12/2026) ;
-- sinon l'écart constant entre les deux numéros, quand les relevés n'en montrent qu'un.
local function tableSuffix(link)
  local vid = ns.isStr(link) and tonumber(link:match("item:(%d+)"))
  local vlist = vid and ns.VariantOfLink and ns.VariantOfLink(link, vid)
  if not vlist then return nil end
  for _, v in ipairs(ns.VariantsOf(vid) or {}) do if v.list == vlist then return v.name end end
end
local function suffixOf(link)
  local b = bonusOf(link)
  local known = b and ns.db and ns.db.ahSuffix
  local s = known and known[b]
  if s then return s ~= 0 and s or nil end
  local ts = tableSuffix(link)
  if ts then return ts end
  if not known then return nil end
  local gap, n = nil, 0
  for k, v in pairs(known) do
    if v ~= 0 then
      if gap and v - k ~= gap then return nil end
      gap, n = v - k, n + 1
    end
  end
  local id = n >= 2 and link:match("item:(%d+)")
  local data = id and peek()
  return data and ns._AHVariantPrice(data, tonumber(id), b + gap) and b + gap or nil
end
ns._AHSuffix = suffixOf -- (tests)
-- Variante la moins chère de chaque objet (à sa dernière lecture) : la réponse prudente quand on ne sait pas laquelle
-- c'est. Le 11/12/2026, une hache ramassée à 10 pa s'affichait 65 pa, le prix d'une autre variante.
-- cheap[objet] = { v = ses variantes, p = prix, h = heure }, refait quand la chaîne de l'objet a changé
local cheap = {}
local function cheapVariant(data, id)
  if data.variants and data.variantsV ~= 2 then ns._AHPackVariants(data) end
  local v = data.variants and data.variants[id]
  if not v then return nil end
  local c = cheap[id]
  if not c or c.v ~= v then
    local low, last = nil, 0
    for _, _, h in v:gmatch(VARIANT) do last = math.max(last, tonumber(h)) end
    for _, p, h in v:gmatch(VARIANT) do
      p = tonumber(p)
      if tonumber(h) >= last - 1 and (not low or p < low) then low = p end
    end
    c = { v = v, p = low, h = last }
    cheap[id] = c
  end
  if c.p then return c.p, c.h * 3600 end
end
local function noteVariant(data, id, suffix, price)
  ns._AHMergeVariants(data, id, { [suffix] = price })
end
-- Toute une lecture : les prix les plus bas de chaque variante, { [objet] = { [suffixe] = prix } }, rangés par historyWork
-- (la même variante existe à plusieurs niveaux d'objet : la moins chère)
local function lowVariant(low, id, suffix, price)
  local t = low[id]
  if not t then t = {}; low[id] = t end
  if not t[suffix] or price < t[suffix] then t[suffix] = price end
end
local function variantPrice(data, id, suffix)
  if data and data.variants and data.variantsV ~= 2 then ns._AHPackVariants(data) end
  local v = data and data.variants and data.variants[id]
  if not v then return nil end
  local p, h = ("," .. v):match("," .. (suffix < 0 and "%-" or "") .. math.abs(suffix) .. ":(%d+)@(%d+)")
  if p then return tonumber(p), tonumber(h) * 3600 end
end
ns._AHVariantPrice = variantPrice
-- Prix d'un objet lu à l'instant, hors lecture complète (une recherche, une fiche ouverte à l'hôtel des ventes)
local dirty = false
-- Ce qui est en vente, palier par palier (les offres des autres vendeurs, de la moins chère à la plus chère) : acheter
-- beaucoup d'un objet fait monter son prix (calculateur de faveurs, Caisses.lua). Gardé sous la forme courte
-- « heure|prix:nombre,prix:nombre… », 40 paliers au plus, pour les seuls objets dont les offres ont été lues.
local DEPTH_MAX = 40
local function noteDepth(id, offers)
  if not (ns.db and ns.isNum(id)) then return end
  local t, k = {}, 0
  for _, o in ipairs(offers) do
    local n = o.n - (o.mine or 0)
    if n > 0 and ns.isNum(o.p) and o.p > 0 then
      k = k + 1
      t[k] = math.floor(o.p) .. ":" .. n
      if k >= DEPTH_MAX then break end
    end
  end
  local data = ns:AHData()
  data.depth = data.depth or {}
  data.depth[id] = time() .. "|" .. table.concat(t, ",")
end
-- Paliers lus pour un objet : { { p, n }, … }, heure de lecture ; nil : jamais lus (ou trop vieux)
function ns:AHDepth(id)
  local data = peek()
  local raw = data and data.depth and data.depth[id]
  local t, rest = tostring(raw or ""):match("^(%d+)|(.*)$")
  t = tonumber(t)
  -- (plus vieux que la dernière lecture complète : le prix du jour est plus juste)
  if not t or t < math.max(time() - KEEP, data.fullT or 0) then return nil end
  local out = {}
  for p, n in rest:gmatch("(%d+):(%d+)") do out[#out + 1] = { p = tonumber(p), n = tonumber(n) } end
  return out, t
end
-- Ce que coûtent « n » exemplaires achetés d'un coup (24/12/2026) : palier par palier, d'après les offres lues pour cet
-- objet. alt : prix sans limite ailleurs (marchand), le reste y est pris dès qu'il est moins cher. Sans marchand, ce que
-- l'hôtel des ventes n'a pas est compté au prix du dernier palier (au moins « unit »), et le 2e retour dit qu'il n'y en a
-- pas assez. nil : offres jamais lues (ou trop vieilles).
function ns:AHQuantityCost(id, n, unit, alt)
  local depth = self:AHDepth(id)
  if not depth or #depth == 0 or not ns.isNum(n) or n <= 0 then return nil end
  local total, left, top = 0, n, 0
  for _, lv in ipairs(depth) do
    if left <= 0 then break end
    if alt and alt <= lv.p then break end
    local take = math.min(left, lv.n)
    total, top, left = total + take * lv.p, lv.p, left - take
  end
  local thin = left > 0 and not alt
  if left > 0 then total = total + left * (alt or math.max(top, unit or 0)) end
  return total, thin
end
-- Offres lues pour un objet marqué « une des tiennes » (ns:AHOwnCheck) : prix le plus bas des autres vendeurs
ownResolved = function(id, offers)
  local data = peek()
  local p = data and data.prices and data.prices[id]
  if not (p and p.own) then return end
  local low
  for _, o in ipairs(offers) do if o.n - (o.mine or 0) > 0 then low = o.p break end end
  if low then
    data.prices[id] = { p = low, n = p.n }
    noteDay(data, id, low)
    if charting() then noteHour(data, id, low) end
  else data.prices[id] = nil end
  dirty = true
  upEpoch = upEpoch + 1
  if ns.BagPricesSoon then ns.BagPricesSoon() end -- (les prix des cases du sac suivent, 24/12/2026)
end
ns._AHOwnResolved = function(id, offers) return ownResolved(id, offers) end -- (tests)
local function notePrice(id, suffix, price)
  if not (ns.db and ns.isNum(id) and ns.isNum(price) and price > 0) then return end
  local data = ns:AHData()
  dirty = true
  upEpoch = upEpoch + 1
  if ns.BagPricesSoon then ns.BagPricesSoon() end -- (les prix des cases du sac suivent, 24/12/2026)
  if ns.isNum(suffix) and suffix ~= 0 then noteVariant(data, id, suffix, price) return end
  ns.AHSetReagent(data, id, price, time())
  noteDay(data, id, price)
  if charting() then noteHour(data, id, price) end
end

---------------------------------------------------------------------------
-- Scan (une demande, puis les lots suivants jusqu'au dernier)
---------------------------------------------------------------------------
local function scan()
  local AH = C_AuctionHouse
  local data = ns:AHData()
  -- (les colonnes d'avant sont mises de côté, rien n'est recopié)
  data._pp, data._pn, data.pp, data.pn, data.po = data.pp, data.pn, {}, {}, nil
  local count, rows, low = 0, newRows(), {}
  local cut = ns.AHCutRate() -- (la fenêtre fermée, l'hôtel des ventes neutre ne se reconnaît plus)
  local queue, at = nil, 0 -- lot reçu, rangé un peu à chaque image (le jeu range le sien dans l'image où il arrive)
  local function addOne(r)
    local k = r.itemKey
    local id = k and k.itemID
    if not (id and r.minPrice and r.minPrice > 0) then return end
    local suf = k.itemSuffix or 0
    putRow(rows, id, k.itemLevel or 0, suf, r.minPrice, r.totalQuantity or 1, r.containsOwnerItem)
    -- Suffixe aléatoire (« … du singe ») : prix et stats propres à chaque variante, jamais rangés sous l'objet de base
    if suf == 0 then
      local p = data.pp[id]
      if not p or r.minPrice < p then
        -- own : une de tes enchères est dans le lot (le prix le plus bas est peut-être le tien) : ses offres sont
        -- relues après la lecture, pour garder le prix le plus bas des autres vendeurs (ownCheck)
        local n = r.totalQuantity or 1
        data.pp[id], data.pn[id] = r.minPrice, n ~= 1 and n or nil
        if r.containsOwnerItem then data.po = data.po or {}; data.po[id] = true elseif data.po then data.po[id] = nil end
      end
    else lowVariant(low, id, suf, r.minPrice) end
    count = count + 1
  end
  -- Vrai quand le lot est rangé ; all : d'un coup (fenêtre fermée en pleine lecture)
  local function drain(all)
    local ms = not all and debugprofilestop
    local t = ms and ms()
    while queue do
      for _ = 1, 20 do
        at = at + 1
        local r = queue[at]
        if r == nil then queue = nil break end
        addOne(r)
      end
      if t and ms() - t > SLICE then break end
    end
    return queue == nil
  end
  ahFrame:RegisterEvent("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
  ahFrame:RegisterEvent("AUCTION_HOUSE_BROWSE_RESULTS_ADDED")
  ahFrame:RegisterEvent("AUCTION_HOUSE_CLOSED")
  local idle, more = 0, false
  -- Lot suivant : demandé tout de suite, ou dès que le jeu l'accepte (voir ns.AHReady)
  local function askMore()
    more = not ns.AHReady()
    if not more then idle = 0; pcall(AH.RequestMoreBrowseResults) end
  end
  local full = false
  local function ranged()
    if full then finish(data, count, rows, low, true, cut) return end
    -- (où on en est, d'après la dernière lecture complète)
    local before = data.n or 0
    setStatus(string.format("Lecture en cours… %d offres", count) .. (before >= 500 and string.format(" (%d %%)", math.min(99, math.floor(count / before * 100))) or ""), true)
    askMore()
  end
  ahFrame:SetScript("OnEvent", function(_, event, added)
    if event == "AUCTION_HOUSE_CLOSED" then drain(true); finish(data, count, rows, low, false, cut) return end
    -- Lot suivant : ses seules lignes ; nouvelle recherche (ou lot reçu sans sa liste) : tout est relu
    if event == "AUCTION_HOUSE_BROWSE_RESULTS_ADDED" and type(added) == "table" then
      drain(true) -- (un lot pas encore rangé : d'abord lui)
      queue, at = added, 0
    else
      local okB, results = pcall(AH.GetBrowseResults)
      if okB and type(results) == "table" then
        count, rows, low = 0, newRows(), {}; data.pp, data.pn, data.po = {}, {}, nil
        queue, at = results, 0
      end
    end
    idle = 0
    full = not (AH.HasFullBrowseResults and not AH.HasFullBrowseResults() and AH.RequestMoreBrowseResults)
    if not debugprofilestop then drain(true); ranged() end
  end)
  -- Sécurité : fin du scan si le serveur ne répond plus
  ahFrame:SetScript("OnUpdate", function(_, elapsed)
    if queue then
      idle = 0
      if drain() then ranged() end
      return
    end
    idle = idle + elapsed
    if idle > 15 then finish(data, count, rows, low, false, cut) return end
    if more then askMore() end
  end)
  -- Tout l'hôtel des ventes (11/12/2026 ; avant : seulement l'équipement à ta portée, donc jamais le prix d'une étoffe,
  -- d'une herbe ou d'un minerai)
  local ok, err = pcall(AH.SendBrowseQuery, ns.AHQuery(""))
  if not ok then
    scanning = false; restorePrev(data)
    ahFrame:UnregisterAllEvents(); ahFrame:SetScript("OnUpdate", nil); ahFrame:SetScript("OnEvent", nil)
    setStatus("Lecture impossible : " .. tostring(err))
  else
    setStatus("Lecture en cours…")
  end
end

-- Demande de liste au jeu : un nom (ou rien : tout), toutes les qualités, comme la fenêtre du jeu par défaut
local QUALITIES = { "PoorQuality", "CommonQuality", "UncommonQuality", "RareQuality", "EpicQuality", "LegendaryQuality", "ArtifactQuality" }
function ns.AHQuery(name)
  local filters, E = {}, Enum and Enum.AuctionHouseFilter or {}
  for _, q in ipairs(QUALITIES) do if E[q] then filters[#filters + 1] = E[q] end end
  return { searchString = name, sorts = ns.AHSorts("Price", "Name"), filters = filters, itemClassFilters = {} }
end
local SORTS = { Price = 0, Name = 1, Level = 2, Bid = 3, Buyout = 4, TimeRemaining = 5 }
function ns.AHSorts(...)
  local out, E = {}, Enum and Enum.AuctionHouseSortOrder or SORTS
  for _, k in ipairs({ ... }) do out[#out + 1] = { sortOrder = E[k] or SORTS[k], reverseSort = false } end
  return out
end

local replicating = false -- (scan complet d'un autre addon en cours de lecture, plus bas)
function ns:ScanAH()
  if scanning then return end
  if replicating then ns.Notice("Attends la fin de la lecture en cours.") return end
  -- Recherche des composants en cours : deux séries de demandes à la fois, le jeu en perdrait
  if self.IsReagentScanning and self:IsReagentScanning() then ns.Notice("Attends la fin de la lecture en cours.") return end
  if not self:IsAHOpen() then
    ns.Notice("Ouvre l'hôtel des ventes (parle à un commissaire-priseur), puis relance le scan.")
    return
  end
  if not (C_AuctionHouse and C_AuctionHouse.SendBrowseQuery) then
    ns.Notice("Ce client n'expose pas l'hôtel des ventes aux addons.")
    return
  end
  scanning = true
  if ns._AHDropSearch then ns._AHDropSearch() end
  scan()
end

---------------------------------------------------------------------------
-- Scan complet lu au passage (option « ahFullScan », coupée au départ ; 13/12/2026 : « quand il scannait avec leur
-- addon, mon addon indiquait une mise à jour plus ancienne des prix »). Un autre addon d'enchères qui lit tout l'hôtel des ventes d'un coup fait envoyer par le jeu la
-- liste de toutes les offres (C_AuctionHouse.ReplicateItems, une fois par quart d'heure au plus pour le compte) :
-- FORGEVER la lit aussi, sans rien demander au jeu. Ses prix, leur date, les améliorations en vente et les bonnes
-- affaires sont alors à jour sans second scan. D'après warcraft.wiki.gg (API C_AuctionHouse.GetReplicateItemInfo,
-- ReplicateItems et GetReplicateItemLink) :
--   - le prix d'achat immédiat est celui du lot entier : divisé par le nombre d'objets ;
--   - le vendeur n'est jamais donné, sauf pour tes propres offres : elles ne comptent pas dans le prix le plus bas ;
--   - au début, seuls le nombre, les prix et le numéro de l'objet sont connus. Le lien (variante « … du singe », niveau
--     d'objet) attend que le jeu ait chargé l'objet : les pièces d'équipement pas encore chargées sont reprises ;
--   - l'événement revient pour chaque objet chargé ensuite : une nouvelle liste n'arrive pas avant 15 minutes ;
--   - environ 2 000 objets chargés par image au plus : la liste est lue par paquets de 500.
---------------------------------------------------------------------------
local REP_STEP, REP_TRIES, REP_WAIT, REP_GAP = 500, 3, 2, 15 * 60
local repAt = nil -- heure (GetTime) de la dernière liste lue
local repFrame = CreateFrame("Frame")
local function readReplicate()
  local AH = C_AuctionHouse
  local okN, total = pcall(AH.GetNumReplicateItems)
  if not (okN and ns.isNum(total) and total > 0) then return end
  replicating, repAt = true, GetTime()
  local data, cut = ns:AHData(), ns.AHCutRate()
  local Instant = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
  local Level = (C_Item and C_Item.GetDetailedItemLevelInfo) or GetDetailedItemLevelInfo
  local gearOf, prices, rows, byKey, variants = {}, {}, newRows(), {}, {}
  local count, pass = 0, 0
  -- Pièce d'équipement (son lien compte) ? Connu sans que le jeu ait chargé l'objet.
  local function isGear(id)
    local g = gearOf[id]
    if g == nil then
      local ok, _, _, _, loc = pcall(Instant or function() end, id)
      g = ok and ns.isStr(loc) and loc ~= "" and loc ~= "INVTYPE_NON_EQUIP_IGNORE" or false
      gearOf[id] = g
    end
    return g
  end
  -- Une offre : vrai si lue (ou écartée), faux si elle attend que le jeu charge l'objet
  local function add(i, last)
    local ok, _, _, n, _, _, _, _, _, _, buyout, _, _, _, owner, _, _, id, all = pcall(AH.GetReplicateItemInfo, i)
    if not ok then return nil end
    if not (ns.isNum(id) and ns.isNum(n) and n > 0 and ns.isNum(buyout) and buyout > 0) then return true end
    if ns.isStr(owner) and owner ~= "" then return true end -- (la tienne)
    local lvl, suf = 0, 0
    if isGear(id) then
      local okL, link = pcall(AH.GetReplicateItemLink, i)
      link = okL and ns.isStr(link) and link or nil
      if not (all and link) then return last or false end
      local b, nb = bonusOf(link)
      local s = suffixOf(link)
      if s then suf = s
      elseif b and nb == 1 and not (ns.db.ahSuffix and ns.db.ahSuffix[b] == 0) then return true -- (variante pas encore reconnue : aucun prix inventé)
      end
      local okV, v = pcall(Level or function() end, link)
      lvl = okV and ns.isNum(v) and v or 0
    end
    local p = math.floor(buyout / n + 0.5)
    local k = id .. ":" .. lvl .. ":" .. suf
    local r = byKey[k]
    if not r then r = putRow(rows, id, lvl, suf, p, 0, false); byKey[k] = r end
    rows.q[r] = rows.q[r] + n
    if p < rows.p[r] then rows.p[r] = p end
    if suf == 0 then
      local x = prices[id]
      if not x then prices[id] = { p = p, n = n } else x.n = x.n + n; if p < x.p then x.p = p end end
    else
      lowVariant(variants, id, suf, p)
    end
    count = count + 1
    return true
  end
  local function stop()
    replicating = false
    if ns.RefreshHub then ns:RefreshHub("ah") end
  end
  -- Liste lue : elle remplace la dernière lecture, comme un scan de FORGEVER
  local function commit()
    stop()
    if count == 0 then return end
    data._prev, data._pp, data._pn = nil, nil, nil
    data.pp, data.pn, data.po = {}, {}, nil
    for id, x in pairs(prices) do data.prices[id] = x end
    data.n, data.fullT, data.t = count, time(), time()
    tidy(data, true, variants) -- historique, puis prix envoyés à la guilde (GuildAH.lua)
    ns.ahStatus = string.format("Lecture terminée : %d offres", count)
    if ns.BagPricesSoon then ns.BagPricesSoon() end
    ns:InvalidateCaches("bags")
    if ns.RefreshHub then ns:RefreshHub("ah") end
    if rows.n > 0 then ns:AHFindDeals(rows, data, cut) end
    ns._AHSayRecipes()
  end
  local function run(list, from, waiting)
    -- Hôtel des ventes refermé avant la fin du premier passage : rien n'est gardé (une liste à moitié lue fausserait tout)
    if pass == 0 and not ns:IsAHOpen() then stop() return end
    local last = pass >= REP_TRIES
    local to = math.min(from + REP_STEP - 1, list and #list or total - 1)
    local ms, t = debugprofilestop, debugprofilestop and debugprofilestop()
    for j = from, to do
      local i = list and list[j] or j
      local done = add(i, last)
      -- Le jeu ne répond plus : rien au premier passage ; ensuite, ce qui est déjà lu
      if done == nil then if pass == 0 then stop() else commit() end return end
      if not done then waiting[#waiting + 1] = i end
      if t and j % 10 == 0 and ms() - t > SLICE then to = j break end
    end
    if pass == 0 then setStatus(string.format("Lecture en cours… %d offres", count), true) end
    if to < (list and #list or total - 1) then C_Timer.After(0, function() run(list, to + 1, waiting) end) return end
    pass = pass + 1
    if #waiting > 0 and pass <= REP_TRIES then C_Timer.After(REP_WAIT, function() run(waiting, 1, {}) end) return end
    commit()
  end
  run(nil, 0, {})
end
ns._AHReadReplicate = readReplicate -- (tests)
pcall(repFrame.RegisterEvent, repFrame, "REPLICATE_ITEM_LIST_UPDATE")
repFrame:SetScript("OnEvent", function()
  -- (option « ahFullScan », coupée au départ)
  if not (ns.Confort and ns:Confort("ahFullScan") == true) then return end
  if replicating or scanning or (repAt and GetTime() - repAt < REP_GAP) then return end
  local AH = C_AuctionHouse
  if not (ns.db and AH and AH.GetNumReplicateItems and AH.GetReplicateItemInfo and ns:IsAHOpen()) then return end
  readReplicate()
end)

function ns:IsScanning() return scanning or replicating end

---------------------------------------------------------------------------
-- Améliorations en vente
---------------------------------------------------------------------------
-- Prix en vente : les tiens, et ceux lus par la guilde depuis (7 jours au plus), posés en colonnes dans w : objets, prix,
-- nombre (0 : pas connu), et qui l'a lu quand il vient de la guilde
local function pricesNow(data, w)
  local pp, pn, gp, gt, n = data.pp, data.pn, data.guild and data.gp, data.gt, 0
  local since = math.max(time() - 7 * 86400, (data.t or 0) + 1)
  local function fresh(id) local t = gp and gp[id] and gt[id]; return t and math.floor(t / WHO) >= since end
  for id, p in pairs(pp) do
    if not fresh(id) then n = n + 1; w.ids[n], w.ps[n], w.qs[n] = id, p, pn[id] or 1 end
  end
  for id, p in pairs(gp or {}) do
    if fresh(id) then
      n = n + 1
      w.ids[n], w.ps[n], w.qs[n] = id, p, pp[id] == p and (pn[id] or 1) or 0
      w.by[n] = data.gw[gt[id] % WHO]
    end
  end
  w.ni = n
end
-- Améliorations en vente, gardées tant que rien n'a bougé : prix (scan, prix lus à l'unité, guilde), équipement, spé,
-- niveau, métiers ; 5 min au plus (prix de la guilde périmés), 3 s quand le jeu doit encore charger une variante. Un gros relevé se
-- calcule un peu à chaque image : le 13/12/2026, 5 700 prix et 38 000 variantes après un scan complet demandaient 130 ms
-- d'un coup, un petit arrêt du jeu à chaque clic sur « HV ».
local UP_TTL, UP_TTL_SHORT, UP_SMALL, UP_BUDGET = 300, 3, 3000, 4
local upCache, upJobs = {}, {}
local function upNow() return (GetTime and GetTime()) or 0 end
local function upFresh(c, key)
  local t = upNow()
  return c and c.key == key and t >= c.at and t - c.at < (c.short and UP_TTL_SHORT or UP_TTL) or false
end
-- q : la liste demandée, { slot = "me:…", maxLevel = niveau requis le plus haut } pour toi, { slot = "for:…", rec = sa
-- fiche } pour un autre de tes personnages
local function upKey(self, data, q)
  return table.concat({ tostring(data), tostring(data.prices), tostring(data.variants), tostring(data.hist), tostring(data.guild),
    data.t or 0, data.ahSyncT or 0,
    self.valGen or 0, upEpoch, ns._WearSig and tostring(ns._WearSig()) or "", q.slot, q.rec and tostring(q.rec.gear) or "", q.rec and tostring(q.rec.level) or "" }, "|")
end
-- Une ligne ne garde que ce qui lui est propre (13 000 lignes après un scan complet) : sa fiche (d) et son lien (link)
-- sont retrouvés à la demande
local UP_ROW = { __index = function(x, k)
  if k == "d" then return ns.DBItem(x.id) or ns.GameItemRecord(x.id) end
  if k == "link" and rawget(x, "suf") then return ns.AHVariantLink(x.id, x.suf, (ns:PlayerInfo() or {}).level or 60) end
end }
-- Gain d'un objet noté au passage : rien n'en est gardé
local function upGain(self, link)
  local before = ns._Passing(link)
  local ok, diff, pct, where = pcall(self.UpgradeGain, self, link)
  ns._Passing(before)
  if ok then return diff, pct, where end
end
local function mayWear(w, id)
  local raw = ns.ITEMS_DB and ns.ITEMS_DB[id]
  if not raw or ns._noRawFilter then return true end
  if not w.class then local p = ns:PlayerInfo(); w.class, w.upTo = p.class, w.q.maxLevel or p.level end
  return ns._RawMayWear(raw, w.class, w.upTo, id, true)
end
-- Ajoute une ligne ; une demande « count » (la pastille du menu) ne veut que le nombre
local function upAdd(w, id, price, gain, pct, where, suf)
  w.n = w.n + 1
  if w.q.count then return nil end
  local x = setmetatable({ id = id, price = price, gain = gain, pct = pct, where = where }, UP_ROW)
  if suf then x.suf = suf end
  w.out[w.n] = x
  return x
end
-- Ce qu'il y a à lire, copié au départ : les prix peuvent changer pendant le calcul
local function upWork(self, data, q)
  local w = { q = q, out = {}, n = 0, ids = {}, ps = {}, qs = {}, by = {}, ni = 0, i = 1, vk = {}, vv = {}, nv = 0, j = 1, size = 0, at = 1, seen = 0 }
  pricesNow(data, w)
  if not q.rec then
    w.recent = math.floor((data.t or 0) / 3600) - 1
    w.level = (self:PlayerInfo() or {}).level or 60
    for id, v in pairs(data.variants or {}) do w.nv = w.nv + 1; w.vk[w.nv], w.vv[w.nv] = id, v; w.size = w.size + math.ceil(#v / 18) end
  end
  w.short = tidying ~= nil -- (historique en cours de rangement : bonnes affaires à revoir bientôt)
  return w
end
-- Avance le calcul ; enough() : vrai quand l'image a assez travaillé. Rend vrai une fois la liste finie et triée.
local function upStep(self, w, enough)
  local q, out = w.q, w.out
  while w.i <= w.ni do
    local id, price, many, by = w.ids[w.i], w.ps[w.i], w.qs[w.i], w.by[w.i]
    if many == 0 then many = nil end
    w.i = w.i + 1
    if q.rec then
      local ok, gain, pct = pcall(self.MemberUpgrade, self, q.rec, id)
      if ok and gain then
        local x = upAdd(w, id, price, gain, pct, ns.Tr("ce qu'il porte"))
        if x then x.count, x.guild = many, by; x.deal, x.avg = self:AHDeal(id, price) end
      end
    else
      -- (une pièce que ta classe ne portera pas est écartée sur la ligne brute : sa fiche n'est ni lue ni gardée)
      local d = mayWear(w, id) and (ns.DBItem(id) or ns.GameItemRecord(id)) -- (pas dans la base : lue sur le jeu, voir Items.lua)
      if d and self:CanWear(d, q.maxLevel) then
        local diff, pct, where = upGain(self, d.game and ("item:" .. id) or ("wfo:" .. id))
        if diff and diff > 0.05 then
          local x = upAdd(w, id, price, diff, pct, where)
          if x then x.count, x.guild = many, by; x.deal, x.avg = self:AHDeal(id, price) end
        end
      end
    end
    if enough and w.i % 64 == 0 and enough() then return false end
  end
  -- Objets à suffixe (« … de l'aigle ») vus à la dernière lecture : leurs stats viennent du jeu, d'après le lien de la
  -- variante (rien tant que le jeu ne l'a pas chargée : elle apparaît au calcul suivant)
  while w.j <= w.nv do
    local id = w.vk[w.j]
    local _, to, suf, price, h = w.vv[w.j]:find(VARIANT, w.at)
    if to then w.at, w.seen = to + 1, w.seen + 1 else w.j, w.at = w.j + 1, 1 end
    suf, price, h = tonumber(suf), tonumber(price), tonumber(h)
    local d = id and h and h >= w.recent and mayWear(w, id) and ns.DBItem(id)
    if d and self:CanWear(d, q.maxLevel) then
      local link = ns.AHVariantLink(id, suf, w.level)
      local diff, pct, where
      if link then
        diff, pct, where = upGain(self, link)
      end
      if diff and diff > 0.05 then
        upAdd(w, id, price, diff, pct, where, suf)
      elseif link and not diff and C_Item and C_Item.RequestLoadItemDataByID then
        pcall(C_Item.RequestLoadItemDataByID, id)
        w.short = true
      end
    end
    if enough and w.seen % 64 == 0 and enough() then return false end
  end
  table.sort(out, function(a, b) return a.gain > b.gain end)
  return true
end
local function upSame(a, b)
  if type(a) == "number" or type(b) == "number" then return a == b end
  if not a or #a ~= #b then return false end
  for i, x in ipairs(b) do
    local y = a[i]
    if y.id ~= x.id or y.suf ~= x.suf or y.price ~= x.price or y.gain ~= x.gain or y.deal ~= x.deal then return false end
  end
  return true
end
-- La liste à jour (gardée : ne pas la modifier). soon : sans attendre, la dernière liste tout de suite et busy vrai si
-- la page doit attendre la nouvelle, calculée un peu à chaque image ; ns._AHUpgradesReady() est appelé quand elle est
-- prête et que la page l'attendait ou qu'elle a changé. Petit relevé (3 000 prix et variantes au plus) : d'un coup.
-- Fenêtre fermée depuis une minute : les listes sont rendues à la mémoire (la pastille garde son nombre)
local upTrim = false
local function upKeep(q, w, key)
  upCache[q.slot] = { key = key, out = q.count and w.n or w.out, at = upNow(), short = w.short }
  if q.count or upTrim or w.n < 200 or not (C_Timer and C_Timer.After) then return end
  upTrim = true
  local function look()
    if WFOHubFrame and WFOHubFrame:IsShown() then C_Timer.After(60, look) return end
    upTrim = false
    for slot, c in pairs(upCache) do if type(c.out) == "table" then upCache[slot] = nil end end
  end
  C_Timer.After(60, look)
end
local function upGet(self, q, soon)
  local data = self:AHData()
  local key = upKey(self, data, q)
  local c = upCache[q.slot]
  if q.count then -- (la liste entière est là : son nombre)
    local full = upCache[q.full]
    if full and upFresh(full, upKey(self, data, { slot = q.full })) then return #full.out, false end
  end
  if upFresh(c, key) then return c.out, false end
  local stale = c and c.out or q.count and 0 or {}
  local job = upJobs[q.slot]
  if soon and job and job.key == key then return stale, job.wait end
  if soon and self:IsScanning() then return stale, false end -- (prix à moitié lus : la fin de la lecture redemande la page)
  local w = upWork(self, data, q)
  local ms = debugprofilestop
  if not soon or w.ni + w.size <= UP_SMALL or not (ms and C_Timer and C_Timer.After) then
    upJobs[q.slot] = nil
    upStep(self, w)
    upKeep(q, w, key)
    return upCache[q.slot].out, false
  end
  -- (une liste périmée par le temps seul se refait sans rien dire : la page n'attend rien)
  w.key, w.wait = key, not (c and c.key == key)
  upJobs[q.slot] = w
  local function step()
    if upJobs[q.slot] ~= w then return end
    if self:IsScanning() then upJobs[q.slot] = nil return end
    local d2 = self:AHData()
    local k2 = upKey(self, d2, q)
    if k2 ~= w.key then -- prix ou équipement changés pendant le calcul : il reprend du début
      local wait = w.wait
      w = upWork(self, d2, q)
      w.key, w.wait = k2, wait
      upJobs[q.slot] = w
    end
    local started, budget = ms(), (InCombatLockdown and InCombatLockdown()) and 1 or UP_BUDGET -- (en combat : 1 ms par image)
    if not upStep(self, w, function() return ms() - started > budget end) then C_Timer.After(0, step) return end
    upJobs[q.slot] = nil
    local before = upCache[q.slot]
    upKeep(q, w, w.key)
    if (w.wait or not upSame(before and before.out, upCache[q.slot].out)) and ns._AHUpgradesReady then pcall(ns._AHUpgradesReady) end
  end
  C_Timer.After(0, step)
  return stale, w.wait
end
ns._AHUpgradesReset = function() wipe(upCache); wipe(upJobs) end -- (tests)
ns._AHUpgradesJobs = function() local n = 0; for _ in pairs(upJobs) do n = n + 1 end return n end -- (tests)

-- Améliorations en vente pour un de tes autres personnages (sa fiche : classe, niveau, spé, équipement), même forme
-- que ns:AHUpgrades (soon : voir upGet)
function ns:AHUpgradesFor(name, soon)
  local rec = self:MyChars()[name]
  local data = self:AHData()
  if not (rec and rec.gear) then return {}, data.t, false end
  local out, busy = upGet(self, { slot = "for:" .. name, rec = rec }, soon)
  return out, data.t, busy
end
-- Bonus d'un lien pour un suffixe de l'hôtel des ventes (le chemin inverse de suffixOf) : appris, sinon d'après l'écart
-- constant entre les deux numérotations (deux correspondances au moins qui donnent le même)
local function bonusFor(suffix)
  local known = ns.db and ns.db.ahSuffix
  if not (known and ns.isNum(suffix) and suffix ~= 0) then return nil end
  local gap, n, same = nil, 0, true
  for b, v in pairs(known) do
    if v == suffix then return b end
    if v ~= 0 then
      if gap == nil then gap = v - b elseif v - b ~= gap then same = false end
      n = n + 1
    end
  end
  if same and gap and n >= 2 then return suffix - gap end
end
ns._AHBonusFor = bonusFor -- (tests)
-- Lien d'une variante « … de l'aigle » (pour ses stats : le jeu les calcule d'après le bonus du lien)
function ns.AHVariantLink(id, suffix, level)
  local b = bonusFor(suffix)
  if not (ns.isNum(id) and b) then return nil end
  return string.format("item:%d::::::::%d::::1:%d", id, level or 60, b)
end
-- opts : { count = seulement leur nombre (rien d'autre n'est gardé), maxLevel = niveau requis le plus haut (par défaut le tien), soon = sans attendre (voir upGet) }. Rend la
-- liste triée par gain (gardée : ne pas la modifier), l'heure de la lecture des prix, et busy.
function ns:AHUpgrades(opts)
  local maxLevel = opts and ns.isNum(opts.maxLevel) and opts.maxLevel or nil
  local slot = "me:" .. tostring(maxLevel or "")
  local q = { slot = slot, maxLevel = maxLevel }
  if opts and opts.count then q.slot, q.full, q.count = "n:" .. slot, slot, true end
  local out, busy = upGet(self, q, opts and opts.soon)
  return out, self:AHData().t, busy
end

-- Meilleur achat pour un budget total : un objet par emplacement (deux pour les doigts et les bijoux, une seule
-- arme), en prenant d'abord les plus gros gains qui tiennent dans ce qui reste du budget
-- (« ups » : liste de ns:AHUpgrades déjà calculée par l'appelant, triée par gain)
local GROUP_OF = {}
for _, g in ipairs(ns.ITEM_GROUPS or {}) do
  for loc in pairs(g.locs) do
    local k = (g.key == "mh" or g.key == "oh") and "weapon" or g.key
    if not GROUP_OF[loc] or k ~= "weapon" then GROUP_OF[loc] = k end
  end
end
function ns:AHBudgetPlan(budget, ups)
  ups = ups or self:AHUpgrades()
  local room = { finger = 2, trinket = 2 }
  local taken, used, gain, plan = {}, 0, 0, {}
  local seen = {}
  for _, x in ipairs(ups) do
    local g = x.d and GROUP_OF[x.d.loc or ""] or "?"
    if not seen[x.id] and (taken[g] or 0) < (room[g] or 1) and x.price and used + x.price <= budget then
      taken[g] = (taken[g] or 0) + 1
      seen[x.id] = true
      used, gain = used + x.price, gain + x.gain
      plan[#plan + 1] = x
    end
  end
  return plan, used, gain
end

-- Recherche d'un objet à l'hôtel des ventes, lancée par ton clic (composants d'un enchantement…) : dans notre onglet
-- FORGEVER, vue « Acheter » ; l'achat reste à toi. Vrai si la recherche est partie.
-- Jamais dans la fenêtre de Blizzard : changer son onglet depuis l'addon (SetDisplayMode, StartSearch) marquait son mode
-- d'affichage comme écrit par FORGEVER ; le jeu le relit à chaque clic droit dans les sacs, hôtel des ventes ouvert, et
-- bloquait alors l'utilisation de l'objet au nom de FORGEVER (UseContainerItem, rapports de la guilde du 08 et 10/12/2026,
-- Blizzard_AuctionHouseFrame.lua : IsListingAuctions). Il reste ainsi d'une visite à l'autre (rouverte, la fenêtre ne
-- réécrit pas un mode déjà « Acheter »).
function ns:SearchAH(id)
  id = tonumber(id)
  if not id then return false end
  local GetInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo
  local okN, name = pcall(GetInfo or function() end, id)
  if not (okN and ns.isStr(name) and name ~= "") then
    if C_Item and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, id) end
    ns.Notice("Nom de l'objet pas encore reçu du jeu : clique à nouveau dans un instant.")
    return false
  end
  if not self:IsAHOpen() then
    ns.Notice("Ouvre l'hôtel des ventes, puis clique à nouveau sur « " .. name .. " » : il y sera cherché.")
    return false
  end
  if ns.AHTabFind and ns.AHTabFind(name) then return true end
  ns.Notice("Recherche impossible : ouvre l'onglet FORGEVER de l'hôtel des ventes et cherche « " .. name .. " ».")
  return false
end

-- Prix d'un autre addon de l'hôtel des ventes (Auctionator, TradeSkillMaster), gardés 5 minutes : TSM recalcule
-- tout à chaque demande
local other = { t = 0, auctionator = {}, tsm = {} }
local OTHERS = { "auctionator", "tsm" }
local READ = {
  -- prix, et son âge en jours
  auctionator = function(id, link)
    local api = Auctionator and Auctionator.API and Auctionator.API.v1
    if not api then return nil end
    if link then return api.GetAuctionPriceByItemLink and api.GetAuctionPriceByItemLink(ADDON, link), api.GetAuctionAgeByItemLink and api.GetAuctionAgeByItemLink(ADDON, link) end
    return api.GetAuctionPriceByItemID and api.GetAuctionPriceByItemID(ADDON, id), api.GetAuctionAgeByItemID and api.GetAuctionAgeByItemID(ADDON, id)
  end,
  tsm = function(id, link)
    if link then return nil end
    local api = rawget(_G, "TSM_API")
    if not (api and api.GetCustomPriceValue) then return nil end
    return api.GetCustomPriceValue("DBMinBuyout", "i:" .. id) or api.GetCustomPriceValue("DBMarket", "i:" .. id)
  end,
}
function ns.AHSourceLoaded(which)
  if which == "other" then
    for _, o in ipairs(OTHERS) do if ns.AHSourceLoaded(o) then return true end end
    return false
  end
  if which == "tsm" then return rawget(_G, "TSM_API") ~= nil end
  if Auctionator and Auctionator.API then return true end
  return false
end
-- prix, heure où il a été lu (0 : inconnue). L'autre addon donne un nombre de jours : compté au début de ce jour-là,
-- un prix lu par toi le même jour passe donc devant.
local function otherPrice(which, id, link)
  if not ns.AHSourceLoaded(which) then return nil end
  local now = GetTime and GetTime() or 0
  if now - other.t > 300 or now < other.t then other.t, other.auctionator, other.tsm = now, {}, {} end
  local k = link or id
  local v = other[which][k]
  if v == nil then
    local ok, p, age = pcall(READ[which], id, link)
    v = ok and ns.isNum(p) and p > 0 and { p, ns.isNum(age) and time() - time() % 86400 - age * 86400 or 0 } or false
    other[which][k] = v
  end
  if v then return v[1], v[2] end
end
-- Prix des autres addons d'enchères installés : le plus récent s'il y en a plusieurs (âge inconnu : en dernier)
local function othersPrice(id, link)
  local best, bt, bw
  for _, o in ipairs(OTHERS) do
    local v, t = otherPrice(o, id, link)
    if v and (not best or t > bt) then best, bt, bw = v, t, o end
  end
  return best, bt, bw
end

-- Prix le plus bas connu à l'hôtel des ventes, heure où il a été lu (0 : inconnue), qui l'a lu (« me », « guild » ou un
-- autre addon), nom du membre. nil si jamais vu depuis 14 jours. Le plus récent l'emporte, d'où qu'il vienne : avant le
-- 11/12/2026, ta dernière lecture passait devant, même vieille de plusieurs semaines (« le prix n'est pas souvent le
-- bon »). Source réglable dans Réglages. Objet « … du singe » : le prix de cette variante seulement, d'après son lien ou
-- son suffixe à l'HV (suffix) s'il est connu.
function ns:AHPriceInfo(id, link, suffix)
  local source = ns.Confort and ns:Confort("ahSource") or "auto"
  if source == "auctionator" or source == "tsm" then source = "other" end -- (choix d'avant le 12/12/2026)
  local data = peek()
  suffix = ns.isNum(suffix) and suffix ~= 0 and suffix or suffixOf(link)
  local vlink = (suffix or bonusOf(link)) and link or nil
  local old = time() - KEEP
  -- « … du singe » dont on ne connaît pas la variante : la moins chère (et jamais le prix d'une autre, donné par un
  -- autre addon qui ne sait pas laquelle c'est)
  local low, lowT
  if data and not suffix and not data.pp[id] then low, lowT = cheapVariant(data, id) end
  if low and lowT < old then low = nil end
  if source == "other" and (vlink or not low) then
    local v, t, w = othersPrice(id, vlink)
    if v then return v, t, w end
  end
  if low then return low, lowT, "me" end
  local price, t, who, by
  if suffix then
    price, t = variantPrice(data, id, suffix)
    if price and t < old then price = nil end
    who = price and "me" or nil
    -- Variante absente des dernières offres lues (23/12/2026 : « du singe » à 8 po 40, lu 7 jours plus tôt, devant une liste
    -- qui commençait à 2 po 60) : son vieux prix ne dépasse pas la variante la moins chère du moment
    if price then
      local now, nowT = cheapVariant(data, id)
      if now and now < price and nowT - t > 86400 then price, t = now, nowT end
    end
  elseif data then
    local p = data.pp[id]
    if p and (data.t or 0) >= old then price, t, who = p, data.t, "me" end
    local rp, rt = ns.AHReagent(data, id)
    if rp and rt >= old and (not price or rt > t) then price, t, who = rp, rt, "me" end
    -- Prix lu par un membre de la guilde (GuildAH.lua), gardé 7 jours
    local g = data.guild and data.guild[id]
    if g and ns.isNum(g.p) and time() - (g.t or 0) < 7 * 86400 and (not price or (g.t or 0) > t) then price, t, who, by = g.p, g.t, "guild", g.by end
    -- Plus en vente à la dernière lecture : le dernier jour où on l'a vu
    if not price and data.hist and data.hist[id] then
      local d, v = data.hist[id]:match("(%d+):(%d+)$")
      if d and tonumber(d) * 86400 >= old then price, t, who = tonumber(v), tonumber(d) * 86400, "me" end
    end
  end
  if source == "auto" then
    for _, o in ipairs(OTHERS) do
      local v, vt = otherPrice(o, id, vlink)
      -- (âge inconnu : seulement s'il n'y a rien d'autre)
      if v and (vt == 0 and not price or vt >= old and (not price or vt > t)) then price, t, who, by = v, vt, o, nil end
    end
  end
  return price, t, who, by
end
function ns:AHPrice(id, link, suffix)
  local price = self:AHPriceInfo(id, link, suffix)
  return price
end
-- Ce qu'un objet ramassé vaut vraiment à l'HV (butin à l'écran : « le prix est toujours exagéré », 11/12/2026) : jamais
-- plus que son prix habituel, ni que deux fois la variante la moins chère ; une seule offre, jamais vue avant, est un
-- prix au hasard du vendeur : rien.
function ns:AHValue(id, link)
  local p = self:AHPriceInfo(id, link)
  if not p then return nil end
  local data = peek()
  local low = data and not data.pp[id] and cheapVariant(data, id)
  if low then return math.min(p, low * 2) end
  local usual, days = self:AHHistory(id)
  local x = data and data.prices[id]
  if x and x.n == 1 and (days or 0) < 2 then return nil end
  return usual and math.min(p, usual) or p
end
-- « hier », « il y a 5 j » : âge d'un prix ; rien s'il est d'aujourd'hui ou inconnu
function ns.AHAge(t)
  if not t or t <= 0 then return nil end
  local d = math.floor(time() / 86400) - math.floor(t / 86400)
  if d <= 0 then return nil end
  return d == 1 and "hier" or string.format("il y a %d j", d)
end

---------------------------------------------------------------------------
-- Demandes au jeu : une à la fois, à son rythme. Une demande du même genre (kind) remplace celle qui attend.
---------------------------------------------------------------------------
local asks, job = {}, false
local askFrame = CreateFrame("Frame"); askFrame:Hide()
local function pump()
  if not ns:IsAHOpen() then wipe(asks); job = false; askFrame:Hide() return end
  if job and scanning and not job.sent then job.t = GetTime() end -- (elle attend la fin de la lecture complète)
  if job and GetTime() - job.t > 12 then job.finish() end -- (le serveur ne répond plus)
  if #asks > 0 and ns.AHReady() then
    for i, a in ipairs(asks) do
      if not (a.browse and scanning) then table.remove(asks, i); pcall(a.fn) break end
    end
  end
  if #asks == 0 and not job then askFrame:Hide() end
end
askFrame:SetScript("OnUpdate", pump)
function ns.AHAsk(kind, fn, browse)
  for i = #asks, 1, -1 do if asks[i].kind == kind then table.remove(asks, i) end end
  asks[#asks + 1] = { kind = kind, fn = fn, browse = browse or false }
  askFrame:Show(); pump()
end
function ns.AHKeyText(k) return k and table.concat({ k.itemID or 0, k.itemLevel or 0, k.itemSuffix or 0 }, ":") or "" end

-- Recherche dans la liste du jeu (une seule à la fois, la nouvelle remplace l'ancienne) : send() la lance, done(lignes)
-- reçoit tout, 500 lignes au plus ; mine(ligne) : reconnaît nos réponses (une autre recherche peut répondre avant)
local MAX_ROWS = 500
function ns:AHBrowse(send, done, mine)
  local me = { t = GetTime(), sent = false, rows = {} }
  job = me
  function me.finish()
    if job ~= me then return end
    job = false
    done(me.rows)
  end
  function me.ask()
    ns.AHAsk("browse", function()
      if job ~= me then return end
      me.sent, me.t = true, GetTime()
      if not pcall(send) then me.finish() end
    end, true)
  end
  me.ask()
  function me.read()
    local ok, rows = pcall(C_AuctionHouse.GetBrowseResults)
    rows = ok and type(rows) == "table" and rows or {}
    if mine and #rows > 0 then
      local hit = false
      for _, r in ipairs(rows) do if mine(r) then hit = true break end end
      if not hit then return end
    end
    me.rows, me.t = rows, GetTime()
    local full = not C_AuctionHouse.HasFullBrowseResults or C_AuctionHouse.HasFullBrowseResults()
    if full or #rows >= MAX_ROWS or not C_AuctionHouse.RequestMoreBrowseResults then me.finish()
    else ns.AHAsk("more", function() if job == me then pcall(C_AuctionHouse.RequestMoreBrowseResults) end end) end
  end
end
-- Lecture complète qui commence : la recherche en cours laisse la place, et repart d'elle-même après (avant le 25/12/2026,
-- elle était oubliée sans prévenir : « Recherche en cours… » restait affiché sans fin)
function ns._AHDropSearch()
  wipe(asks)
  if job then job.sent, job.rows, job.t = false, {}, GetTime(); job.ask() end
end
function ns:AHSearchName(name, done) self:AHBrowse(function() C_AuctionHouse.SendBrowseQuery(ns.AHQuery(name)) end, done) end
-- Prix de beaucoup d'objets d'un coup (le contenu de tes sacs, tes enchères, une liste) : 50 par demande, au lieu d'une
-- recherche par objet. done(trouvés) : clé de l'objet → { p, n, own }
local PER_ASK = 50
function ns:AHLookKeys(keys, done)
  local found, i = {}, 1
  local function step()
    if i > #keys or not self:IsAHOpen() then done(found) return end
    -- want : la clé demandée. Sans niveau ni suffixe (un composant d'une liste), l'objet est reconnu à son numéro : le jeu
    -- peut répondre avec un niveau dans la clé (capture du 11/12/2026 : des composants en vente marqués « pas en vente »)
    local part, want = {}, {}
    while i <= #keys and #part < PER_ASK do
      local k = keys[i]
      part[#part + 1] = k; want[ns.AHKeyText(k)] = ns.AHKeyText(k); i = i + 1
      if (k.itemLevel or 0) == 0 and (k.itemSuffix or 0) == 0 then want[k.itemID] = ns.AHKeyText(k) end
    end
    local function asked(k) return want[ns.AHKeyText(k)] or (k.itemSuffix or 0) == 0 and want[k.itemID] or nil end
    self:AHBrowse(function() C_AuctionHouse.SearchForItemKeys(part, ns.AHSorts("Price", "Name")) end, function(rows)
      for _, r in ipairs(rows) do
        local k = asked(r.itemKey)
        if k and ns.isNum(r.minPrice) and r.minPrice > 0 then
          local f = found[k]
          found[k] = { p = math.min(f and f.p or r.minPrice, r.minPrice), n = (f and f.n or 0) + (r.totalQuantity or 0), own = r.containsOwnerItem and true or f and f.own or false }
        end
      end
      step()
    end, function(r) return asked(r.itemKey) end)
  end
  step()
end
function ns.AHKeyOf(id)
  local ok, k = pcall(C_AuctionHouse.MakeItemKey, id)
  return ok and type(k) == "table" and k or nil
end

-- Offres d'un objet, de la moins chère à la plus chère : { { p, n, own, id = enchère, owner, key, link, left }, … }
function ns:AHOffers(key, commodity)
  local AH, out = C_AuctionHouse, {}
  if not key then return out end
  if commodity then
    for i = 1, math.min(100, AH.GetNumCommoditySearchResults(key.itemID) or 0) do
      local r = AH.GetCommoditySearchResultInfo(key.itemID, i)
      if r and ns.isNum(r.unitPrice) then
        out[#out + 1] = { p = r.unitPrice, n = r.quantity or 1, mine = r.numOwnerItems or 0, own = r.containsOwnerItem and true or false, id = r.auctionID, owner = r.owners and r.owners[1], more = (r.totalNumberOfOwners or 1) - 1, left = r.timeLeftSeconds }
      end
    end
  else
    for i = 1, math.min(100, AH.GetNumItemSearchResults(key) or 0) do
      local r = AH.GetItemSearchResultInfo(key, i)
      if r and ns.isNum(r.buyoutAmount) and r.buyoutAmount > 0 then
        if r.itemLink and r.itemKey then learnSuffix(r.itemLink, r.itemKey.itemSuffix) end
        out[#out + 1] = { p = r.buyoutAmount, n = r.quantity or 1, mine = r.containsOwnerItem and (r.quantity or 1) or 0, own = r.containsOwnerItem and true or false, id = r.auctionID, owner = r.owners and r.owners[1], more = 0, key = r.itemKey, link = r.itemLink, left = r.timeLeftSeconds }
      end
    end
  end
  table.sort(out, function(a, b) if a.p ~= b.p then return a.p < b.p end return (a.id or 0) > (b.id or 0) end)
  return out
end
-- Demande les offres d'un objet (cette variante-là, pour « … du singe »)
function ns:AHAskOffers(key, commodity, kind)
  ns.AHAsk(kind or "offers", function() C_AuctionHouse.SendSearchQuery(key, commodity and ns.AHSorts("Price", "Name") or ns.AHSorts("Buyout", "Bid"), true) end)
end
-- Ce que le jeu sait d'un objet de l'HV : nom (avec « … du singe »), icône, qualité, vendu à l'unité ou non ; nil : pas
-- encore chargé (l'événement ITEM_KEY_ITEM_INFO_RECEIVED suit)
function ns.AHKeyInfo(key)
  local f = C_AuctionHouse.GetItemKeyInfo
  local ok, i = pcall(f or function() end, key)
  return ok and type(i) == "table" and i or nil
end

---------------------------------------------------------------------------
-- Prix lus en passant : ce que la fenêtre de l'hôtel des ventes affiche (ta recherche, la fiche d'un objet) met les prix
-- de l'addon à jour. Rien n'est demandé au jeu pour ça.
---------------------------------------------------------------------------
local seen = CreateFrame("Frame")
local READ_EVENTS = { "AUCTION_HOUSE_BROWSE_RESULTS_UPDATED", "AUCTION_HOUSE_BROWSE_RESULTS_ADDED", "AUCTION_HOUSE_BROWSE_FAILURE",
  "COMMODITY_SEARCH_RESULTS_UPDATED", "ITEM_SEARCH_RESULTS_UPDATED", "AUCTION_HOUSE_AUCTION_CREATED",
  "AUCTION_HOUSE_PURCHASE_COMPLETED", "COMMODITY_PRICE_UPDATED", "COMMODITY_PURCHASE_SUCCEEDED" }
-- Tes achats (demande du 11/12/2026) : notés quand le jeu les confirme, qu'ils partent de notre panneau ou de la fenêtre du
-- jeu. Le même objet acheté plusieurs fois dans la journée tient sur une ligne.
-- AHData().buys = { { t, id, lvl, suf, link, n, p = total payé, by = vendeur, w = personnage }, … }, le plus récent d'abord
local BUY_MAX = 300
local bids, quote = {}, nil -- demandes parties : enchère → ce qu'on achète ; objet vendu à l'unité
local function noteBuy(b)
  local d = ns:AHData(true)
  local l = d.buys or {}
  d.buys = l
  b.t, b.w = time(), ns.charKey
  if ns.Goals and ns.Goals.bought then pcall(ns.Goals.bought, b.id, b.n) end -- (ButsOu.lua : acheté, au courrier)
  for i, o in ipairs(l) do
    if date("%Y%m%d", o.t) ~= date("%Y%m%d", b.t) then break end
    if o.id == b.id and (o.suf or 0) == (b.suf or 0) and (o.lvl or 0) == (b.lvl or 0) and o.w == b.w then
      table.remove(l, i)
      o.t0 = o.t0 or o.t -- (heure du premier achat du jour : le Portefeuille compte les reventes faites après)
      o.n, o.p, o.t = o.n + b.n, o.p + b.p, b.t
      b.t0 = nil
      if o.by ~= b.by then o.by = nil end
      b = o
      break
    end
  end
  table.insert(l, 1, b)
  while #l > BUY_MAX do table.remove(l) end
  if ns._AHSeen then ns._AHSeen("buys") end
end
ns._AHNoteBuy = noteBuy -- (tests)
function ns:AHBuys() return self:AHData(true).buys or {} end
-- En vente à la dernière lecture (24/12/2026) : prix et heure, ou rien. Pas le dernier prix connu (ns:AHPriceInfo le
-- garde des jours) : seulement ce que la dernière lecture complète a vu, ou une recherche faite depuis.
function ns:AHOnSaleNow(id)
  local d = self:AHData()
  local p = d.prices and d.prices[id]
  if type(p) == "table" and ns.isNum(p.p) and p.p > 0 and ns.isNum(d.t) and d.t > 0 then return p.p, d.t end
  local rp, rt = ns.AHReagent(d, id)
  if ns.isNum(rp) and rp > 0 and ns.isNum(rt) and rt >= (d.fullT or d.t or 0) then return rp, rt end
  return nil
end

---------------------------------------------------------------------------
-- Portefeuille (24/12/2026) : ce que tes achats à l'hôtel des ventes t'ont vraiment rapporté.
-- AHData().sold = { { t, id, n, a = reçu commission retirée (sans le dépôt rendu), k = repère de la vente, w }, … }, la
-- plus récente d'abord : notée quand le jeu annonce la vente (Bags.lua), montant corrigé à l'ouverture du courrier.
---------------------------------------------------------------------------
local SOLD_MAX, soldSeq = 300, 0
function ns:AHNoteSold(id, n, amount, k, when)
  if not (ns.isNum(id) and ns.isNum(n) and n > 0 and ns.isNum(amount) and amount > 0) then return nil end
  local d = self:AHData(true)
  local l = d.sold or {}
  d.sold = l
  if k then
    for _, o in ipairs(l) do if o.k == k then o.n, o.a = n, math.floor(amount + 0.5) return k end end
  else
    soldSeq = soldSeq + 1
    k = "s" .. time() .. "." .. soldSeq
  end
  -- (when : vente lue après coup dans un courrier, à sa date ; la liste reste de la plus récente à la plus ancienne)
  local e = { t = ns.isNum(when) and when <= time() and when or time(), id = id, n = n, a = math.floor(amount + 0.5), k = k, w = ns.charKey }
  local at = 1
  while l[at] and (l[at].t or 0) > e.t do at = at + 1 end
  table.insert(l, at, e)
  while #l > SOLD_MAX do table.remove(l) end
  return k
end
-- Montant exact lu dans le courrier pour une vente déjà notée ; n : combien d'exemplaires il paie (une pile peut partir en
-- plusieurs fois)
function ns:AHFixSold(k, amount, n)
  if not (k and ns.isNum(amount) and amount > 0) then return end
  for _, o in ipairs(self:AHData(true).sold or {}) do
    if o.k == k then
      o.a = math.floor(amount + 0.5)
      if ns.isNum(n) and n > 0 then o.n = n end
      return true
    end
  end
end
-- Vente estimée que les courriers ont entièrement payée : sa ligne à elle s'en va
function ns:AHDropSold(k)
  local l = k and self:AHData(true).sold or {}
  for i = #l, 1, -1 do if l[i].k == k then table.remove(l, i) return true end end
end
-- Par objet acheté ces « days » derniers jours (30) : { id, bought, paid, avg, sold (revendus, au plus ce que tu as
-- acheté), back (reçu pour eux), gain (reçu moins leur prix d'achat moyen), left (pas revendus), tied (leur prix
-- d'achat), now (prix du jour), latent (ce que le reste rapporterait vendu aujourd'hui, commission retirée) }.
-- Seules les ventes faites après le premier achat comptent ; ce que tu vends sans l'avoir acheté n'est pas ici.
-- Renvoie { rows (revendus d'abord, du plus gros gain à la plus grosse perte ; puis le reste, le plus cher d'abord),
-- gain, paid, back, tied, latent, n }.
function ns:AHPortfolio(days)
  local d = self:AHData(true)
  local since = time() - (days or 30) * 86400
  -- Une ligne par variante (« … du singe », « … de l'ours » : même numéro d'objet, pas le même objet ni le même prix).
  -- Avant le 24/12/2026 elles étaient mêlées : prix moyen faux et fausses pertes. Le relevé des ventes ne dit pas
  -- quelle variante est partie : quand tu en as acheté plusieurs du même objet, leurs reventes ne sont pas attribuées
  -- (mixed), plutôt que comptées au hasard.
  local by, rows, kinds = {}, {}, {}
  for _, b in ipairs(d.buys or {}) do
    if ns.isNum(b.id) and ns.isNum(b.n) and b.n > 0 and ns.isNum(b.p) and (b.t or 0) >= since then
      local suf = ns.isNum(b.suf) and b.suf ~= 0 and b.suf or nil
      local key = b.id .. ":" .. (suf or 0)
      local x = by[key]
      local t0 = ns.isNum(b.t0) and b.t0 or b.t -- (plusieurs achats le même jour tiennent sur une ligne : le premier)
      if not x then
        x = { id = b.id, suf = suf, bought = 0, paid = 0, first = t0, soldAll = 0, backAll = 0 }
        by[key] = x; rows[#rows + 1] = x
        kinds[b.id] = kinds[b.id] or {}
        table.insert(kinds[b.id], x)
      end
      x.bought, x.paid = x.bought + b.n, x.paid + b.p
      if t0 < x.first then x.first = t0 end
      x.link = x.link or b.link
    end
  end
  for _, l in pairs(kinds) do if #l > 1 then for _, x in ipairs(l) do x.mixed = true end end end
  for _, s in ipairs(d.sold or {}) do
    local l = kinds[s.id]
    local x = l and #l == 1 and l[1]
    if x and (s.t or 0) >= x.first then x.soldAll, x.backAll = x.soldAll + s.n, x.backAll + s.a end
  end
  local out = { rows = rows, gain = 0, paid = 0, back = 0, tied = 0, latent = 0, n = #rows }
  local cut = 1 - ns.AHCutRate()
  for _, x in ipairs(rows) do
    x.avg = x.paid / x.bought
    x.sold = math.min(x.soldAll, x.bought)
    x.back = x.soldAll > 0 and x.backAll * x.sold / x.soldAll or 0
    x.gain = x.back - x.avg * x.sold
    x.left = x.bought - x.sold
    x.tied = x.avg * x.left
    x.now = self:AHPrice(x.id, x.link, x.suf)
    x.latent = x.now and x.left > 0 and (x.now * cut - x.avg) * x.left or nil
    out.gain, out.paid, out.back, out.tied = out.gain + x.gain, out.paid + x.paid, out.back + x.back, out.tied + x.tied
    out.latent = out.latent + (x.latent or 0)
  end
  table.sort(rows, function(a, b)
    if (a.sold > 0) ~= (b.sold > 0) then return a.sold > 0 end
    if a.sold > 0 and a.gain ~= b.gain then return a.gain > b.gain end
    if a.sold == 0 and a.paid ~= b.paid then return a.paid > b.paid end
    return a.id < b.id
  end)
  return out
end
function ns:AHDropBuy(b) for i, o in ipairs(self:AHBuys()) do if o == b then table.remove(self:AHBuys(), i) return end end end
-- Enchère que l'on s'apprête à acheter depuis notre panneau : son vendeur est connu
function ns.AHNoteBid(id, p, key, link, by) bids[id] = { id = key.itemID, lvl = key.itemLevel, suf = key.itemSuffix, link = link, n = 1, p = p, by = by } end
local posted -- mise en vente qui vient de partir : notée quand le jeu la confirme
-- Tes mises en vente, depuis notre panneau ou la fenêtre du jeu (23/12/2026, « montant inconnu alors que j'ai fait la vente
-- juste avant ») : le prix est connu dès ton clic, sans attendre la liste de tes enchères. On écoute, rien n'est changé.
local function hookPosts()
  local AH = C_AuctionHouse
  -- each : pas une marchandise. Le jeu crée alors une enchère par exemplaire (et l'annonce une par une) : chacune se
  -- vend à part. Avant le 24/12/2026, trois épées postées d'un clic étaient gardées comme UNE vente de trois : la
  -- première vendue comptait pour les trois (montant en route et relevé des ventes triplés).
  local function note(loc, dur, n, p, each)
    local ok, id = pcall(C_Item.GetItemID, loc)
    if ok and ns.isNum(id) and ns.isNum(n) then posted = { id = id, n = n, p = ns.isNum(p) and p > 0 and p or nil, dur = dur, each = each or nil } end
  end
  for _, f in ipairs({ "PostCommodity", "ConfirmPostCommodity" }) do
    if AH[f] then hooksecurefunc(AH, f, function(loc, dur, n, p) pcall(note, loc, dur, n, p) end) end
  end
  for _, f in ipairs({ "PostItem", "ConfirmPostItem" }) do
    if AH[f] then hooksecurefunc(AH, f, function(loc, dur, n, _, p) pcall(note, loc, dur, n, p, true) end) end
  end
end
local hookedBuys = false
local function hookBuys()
  if hookedBuys or not (hooksecurefunc and C_AuctionHouse and C_AuctionHouse.PlaceBid and C_AuctionHouse.StartCommoditiesPurchase) then return end
  hookedBuys = true
  pcall(hookPosts)
  hooksecurefunc(C_AuctionHouse, "PlaceBid", function(id, p)
    if not (ns.isNum(id) and ns.isNum(p)) or bids[id] then return end
    local ok, i = pcall(C_AuctionHouse.GetAuctionInfoByID or function() end, id)
    -- (une simple enchère, sous le prix d'achat immédiat, n'est pas un achat)
    if ok and type(i) == "table" and type(i.itemKey) == "table" and ns.isNum(i.buyoutAmount) and p >= i.buyoutAmount then
      ns.AHNoteBid(id, p, i.itemKey, i.itemLink)
    end
  end)
  hooksecurefunc(C_AuctionHouse, "StartCommoditiesPurchase", function(id, n)
    quote = ns.isNum(id) and ns.isNum(n) and { id = id, n = n } or nil
  end)
end
local function noteRows(rows)
  local low = {}
  for _, r in ipairs(rows) do
    local k = r.itemKey
    -- (une de tes enchères est dedans : le prix est peut-être le tien, celui des autres vient de la fiche de l'objet)
    if k and ns.isNum(k.itemID) and ns.isNum(r.minPrice) and r.minPrice > 0 and not r.containsOwnerItem then
      local n = k.itemID .. ":" .. (k.itemSuffix or 0)
      if not low[n] or r.minPrice < low[n][3] then low[n] = { k.itemID, k.itemSuffix or 0, r.minPrice } end
    end
  end
  for _, x in pairs(low) do notePrice(x[1], x[2], x[3]) end
end
seen:RegisterEvent("AUCTION_HOUSE_SHOW"); seen:RegisterEvent("AUCTION_HOUSE_CLOSED")
seen:SetScript("OnEvent", function(self, event, arg, arg2)
  if event == "AUCTION_HOUSE_SHOW" then
    hookBuys()
    local was = neutral
    neutral = atNeutral()
    if neutral ~= was and ns.InvalidateCaches then pcall(ns.InvalidateCaches, ns, "bags") end
    for _, e in ipairs(READ_EVENTS) do pcall(self.RegisterEvent, self, e) end
  elseif event == "AUCTION_HOUSE_CLOSED" then
    for _, e in ipairs(READ_EVENTS) do pcall(self.UnregisterEvent, self, e) end
    wipe(asks); job = false; askFrame:Hide()
    wipe(bids); quote, posted = nil, nil
    local was = neutral
    neutral = false
    if dirty or was then
      if ns.InvalidateCaches then pcall(ns.InvalidateCaches, ns, "bags") end
      if dirty and not was and ns.ShareAHPrices then pcall(ns.ShareAHPrices, ns) end
      dirty = false
    end
  elseif scanning and event:find("BROWSE", 1, true) then return -- (la lecture complète range ses prix elle-même)
  elseif event == "COMMODITY_SEARCH_RESULTS_UPDATED" then
    -- Le prix le plus bas des autres vendeurs : tes propres offres n'y comptent pas
    local all = ns.isNum(arg) and self:offers({ itemID = arg }, true) or {}
    local first
    for _, o in ipairs(all) do if o.n - (o.mine or 0) > 0 then first = o break end end
    if first then notePrice(arg, 0, first.p) end
    if ns.isNum(arg) then ownResolved(arg, all); noteDepth(arg, all) end
    if ns._AHSeen then ns._AHSeen("offers", arg) end
  elseif event == "ITEM_SEARCH_RESULTS_UPDATED" then
    local low = {}
    if type(arg) == "table" then
      local all = self:offers(arg, false)
      for _, o in ipairs(all) do
        local k = o.key or arg
        local n = (k.itemSuffix or 0)
        if n == 0 then n = suffixOf(o.link) or 0 end -- (clé sans variante : celle du lien)
        if not low[n] and not o.own then low[n] = true; notePrice(arg.itemID, n, o.p) end
      end
      if ns.isNum(arg.itemID) and (arg.itemSuffix or 0) == 0 then ownResolved(arg.itemID, all); noteDepth(arg.itemID, all) end
    end
    if ns._AHSeen then ns._AHSeen("offers", type(arg) == "table" and arg.itemID) end
  elseif event == "AUCTION_HOUSE_PURCHASE_COMPLETED" then
    local b = ns.isNum(arg) and bids[arg]
    if b then bids[arg] = nil; noteBuy(b) end
  elseif event == "COMMODITY_PRICE_UPDATED" then
    if quote then quote.p = ns.isNum(arg2) and arg2 or nil end
  elseif event == "COMMODITY_PURCHASE_SUCCEEDED" then
    if quote and quote.p then noteBuy(quote) end
    quote = nil
  elseif event == "AUCTION_HOUSE_BROWSE_FAILURE" then
    if job and job.sent then job.finish() end
  elseif event == "AUCTION_HOUSE_AUCTION_CREATED" then
    -- Tes cinq dernières mises en vente de cet objet
    if posted then
      if posted.p then
        local d = ns:AHData(true)
        d.posts = d.posts or {}
        local l = d.posts[posted.id] or {}
        if not posted.noted then
          table.insert(l, 1, { t = time(), p = posted.p, n = posted.n, each = posted.each })
          l[6] = nil
        end
        d.posts[posted.id] = l
      end
      if posted.each and posted.n > 1 then
        -- (une enchère par exemplaire : chacune notée pour un seul objet, jusqu'à la dernière annoncée)
        if ns.NotePosted then pcall(ns.NotePosted, ns, arg, { id = posted.id, n = 1, p = posted.p, dur = posted.dur }) end
        posted.noted = (posted.noted or 0) + 1
        if posted.noted >= posted.n then posted = nil end
      else
        if ns.NotePosted then pcall(ns.NotePosted, ns, arg, posted) end
        posted = nil
      end
    end
  else
    noteRows(type(arg) == "table" and arg or select(2, pcall(C_AuctionHouse.GetBrowseResults)) or {})
    if job and job.sent then job.read() end
  end
end)
function seen:offers(key, commodity)
  local ok, l = pcall(ns.AHOffers, ns, key, commodity)
  return ok and l or {}
end

---------------------------------------------------------------------------
-- Vendre
---------------------------------------------------------------------------
-- Ce que tes sacs contiennent de vendable : { { key, kt, id, link, n, quality, commodity, loc, sell (marchand) }, … }
function ns:AHSellable()
  local AH, CC, out, by = C_AuctionHouse, C_Container, {}, {}
  if not (ItemLocation and CC and AH.GetItemKeyFromItem) then return out end
  for bag = 0, 5 do
    for slot = 1, CC.GetContainerNumSlots(bag) or 0 do
      local i = CC.GetContainerItemInfo(bag, slot)
      if i and i.hyperlink and not i.isBound and not (ns.ConfortIsKept and ns.ConfortIsKept(i.itemID)) then -- (« À garder »)
        local loc = ItemLocation:CreateFromBagAndSlot(bag, slot)
        local okV, valid = pcall(AH.IsSellItemValid, loc, false)
        local okK, key = pcall(AH.GetItemKeyFromItem, loc)
        if okV and valid and okK and key then
          local kt = ns.AHKeyText(key)
          learnSuffix(i.hyperlink, key.itemSuffix)
          local x = by[kt]
          if not x then
            local id = i.itemID or key.itemID
            x = { key = key, kt = kt, id = id, link = i.hyperlink, n = 0, quality = i.quality or 1, loc = loc, icon = i.iconFileID,
              commodity = AH.GetItemCommodityStatus(loc) == 2, sell = self:VendorSellPrice(id) }
            by[kt] = x; out[#out + 1] = x
          end
          x.n = x.n + (i.stackCount or 1)
        end
      end
    end
  end
  return out
end
-- Prix conseillé face aux offres : le moins cher en vente (à prix égal, la vente la plus récente part en premier : aucun
-- besoin de casser le prix). Une petite offre bradée à moins de la moitié de la suivante est passée. Retour : prix,
-- raison (« own » : tu es déjà le moins cher, « low », « skip »), prix de l'offre passée
local CUT = { copper = function(p) return p - 1 end, p1 = function(p) return p * 0.99 end, p5 = function(p) return p * 0.95 end }
function ns:AHAdvice(offers, qty)
  local i = 1
  while offers[i + 1] and i <= 3 and not offers[i].own and offers[i].n <= math.max(2, (qty or 1) * 0.25) and offers[i].p < offers[i + 1].p * 0.5 do i = i + 1 end
  local o = offers[i]
  if not o then return nil end
  if o.own then return o.p, "own" end
  local cut = CUT[ns.Confort and ns:Confort("ahUndercut") or "same"]
  return math.max(1, math.floor(cut and cut(o.p) or o.p)), i > 1 and "skip" or "low", i > 1 and offers[1].p or nil
end
-- Le jeu de Forever accepte le cuivre ; sinon, prix arrondi à la pièce d'argent au-dessus
function ns.AHRound(p)
  p = math.max(1, math.floor(p or 0))
  local f = C_AuctionHouse.SupportsCopperValues
  if f and not f() then p = math.ceil(p / 100) * 100 end
  return p
end
-- Dépôt : part du prix marchand pour 2, 8 ou 24 h, la règle d'origine (Wowhead Classic, « Auction House Economy » ; mêmes
-- durées sur Forever). Elle sert tant que le jeu n'a pas donné la sienne (ahDepRate). Le jeu rend le dépôt à la vente
-- (courrier : prix + dépôt - commission, Blizzard_MailFrame) et le garde sinon.
local DEPOSIT = { 0.05, 0.20, 0.60 }
function ns:AHDeposit(x, qty, duration)
  local AH = C_AuctionHouse
  local ok, v
  if x.commodity then ok, v = pcall(AH.CalculateCommodityDeposit, x.id, duration, qty) else ok, v = pcall(AH.CalculateItemDeposit, x.loc, duration, qty) end
  v = ok and ns.isNum(v) and v or 0
  -- Part du prix marchand demandée par le jeu : notée ici, elle sert aux objets que tu n'as pas encore (bénéfices). Un
  -- petit dépôt est arrondi : pas assez précis ; un dépôt bien plus gros vient d'un hôtel des ventes neutre (cinq fois le
  -- tarif) : pas retenu.
  if v > 100 and ns.isNum(x.sell) and x.sell > 0 and ns.isNum(qty) and qty > 0 then
    local rate = v / (x.sell * qty)
    if rate <= (DEPOSIT[duration] or 0.6) * 3 then
      ns.db.ahDepRate = ns.db.ahDepRate or {}
      ns.db.ahDepRate[duration] = rate
    end
  end
  return v
end
-- Dépôt d'un objet que tu n'as pas encore, à l'unité, pour la durée que tu choisis d'habitude. À l'hôtel des ventes, le
-- tarif est demandé au jeu avec un objet de tes sacs (un calcul : rien n'est mis en vente).
local rateT = -1e9
function ns:AHDepositFor(id)
  local dur = self.db.ahDuration or 3
  if not (self.db.ahDepRate and self.db.ahDepRate[dur]) and self:IsAHOpen() and math.abs(GetTime() - rateT) > 30 then
    rateT = GetTime()
    for _, x in ipairs(self:AHSellable()) do
      if x.commodity and (x.sell or 0) > 0 then self:AHDeposit(x, math.ceil(20000 / x.sell), dur) end
      if self.db.ahDepRate and self.db.ahDepRate[dur] then break end
    end
  end
  local rate = self.db.ahDepRate and self.db.ahDepRate[dur] or DEPOSIT[dur] or DEPOSIT[3]
  return math.max((self:VendorSellPrice(id) or 0) * rate, 1)
end
-- Mise en vente, depuis ton clic seulement. Vrai : partie ; « confirm » : le jeu demande un second clic (confirm = true)
function ns:AHPost(x, qty, duration, price, confirm)
  if ns.Restricted() then return false end -- (vente fermée par le jeu pendant un combat)
  local AH = C_AuctionHouse
  -- L'objet a pu changer de place dans les sacs depuis
  local now
  for _, y in ipairs(self:AHSellable()) do if y.kt == x.kt then now = y break end end
  if not now or now.n < qty then return false end
  x.loc = now.loc
  price = ns.AHRound(price)
  if confirm then
    if x.commodity then AH.ConfirmPostCommodity(x.loc, duration, qty, price) else AH.ConfirmPostItem(x.loc, duration, qty, nil, price) end
  else
    local need
    if x.commodity then need = AH.PostCommodity(x.loc, duration, qty, price) else need = AH.PostItem(x.loc, duration, qty, nil, price) end
    if need then return "confirm" end
  end
  posted = { id = x.id, p = price, n = qty, dur = duration, each = not x.commodity or nil }
  return true
end
function ns:AHPosts(id) local p = self:AHData(true).posts; return p and p[id] or {} end

---------------------------------------------------------------------------
-- Tes enchères
---------------------------------------------------------------------------
function ns:AHAskOwned() ns.AHAsk("owned", function() C_AuctionHouse.QueryOwnedAuctions(ns.AHSorts("Name", "Price")) end) end
-- Le jeu ne dit pas si le montant d'un lot est celui du lot ou d'un seul exemplaire : reconnu d'après tes mises en vente
-- notées (retenu ensuite), sinon d'après le prix du marché (le plus proche des deux)
local function unitOf(a, id)
  if a.n <= 1 or a.p <= 0 then return a.p end
  local db = ns.db
  if not db.ahLotPrice then
    for _, x in ipairs(ns:AHPosts(id)) do
      if x.n == a.n and x.p > 0 then
        if x.p == a.p then db.ahLotPrice = "unit" elseif x.p * x.n == a.p then db.ahLotPrice = "lot" end
      end
    end
  end
  local lot = db.ahLotPrice == "lot"
  if not db.ahLotPrice then
    local m = ns:AHPrice(id) or ns:VendorSellPrice(id)
    lot = m and m > 0 and math.abs(math.log(a.p / a.n / m)) < math.abs(math.log(a.p / m)) or false
  end
  return lot and math.floor(a.p / a.n + 0.5) or a.p
end
function ns:AHOwned()
  local AH, out = C_AuctionHouse, {}
  for i = 1, AH.GetNumOwnedAuctions and AH.GetNumOwnedAuctions() or 0 do
    local a = AH.GetOwnedAuctionInfo(i)
    if a and a.itemKey then
      local x = { id = a.auctionID, key = a.itemKey, kt = ns.AHKeyText(a.itemKey), link = a.itemLink, n = a.quantity or 1, p = a.buyoutAmount or a.bidAmount or 0, bidder = a.bidder, left = a.timeLeftSeconds, sold = a.status == 1 }
      x.p = unitOf(x, a.itemKey.itemID)
      out[#out + 1] = x
    end
  end
  return out
end
-- Annule une enchère, depuis ton clic seulement ; coût éventuel : ns:AHCancelCost (une offre en cours)
function ns:AHCancelCost(a)
  local ok, c = pcall(C_AuctionHouse.GetCancelCost, a.id)
  return ok and ns.isNum(c) and c or 0
end
function ns:AHCancel(a)
  if ns.Restricted() then return false end
  if C_AuctionHouse.CanCancelAuction and not C_AuctionHouse.CanCancelAuction(a.id) then return false end
  C_AuctionHouse.CancelAuction(a.id)
  return true
end

---------------------------------------------------------------------------
-- Bouton sur la fenêtre de l'hôtel des ventes
---------------------------------------------------------------------------
function ns:AttachAHButton()
  if ns.PersoLoaded and not ns.PersoLoaded() then return end
  -- Onglet « FORGEVER » dans la fenêtre de l'hôtel des ventes (voir AHTab.lua)
  -- (une erreur ici laissait la fenêtre sans onglet et sans trace : elle est notée)
  if self.AttachAHTab then
    local ok, err = pcall(self.AttachAHTab, self)
    if not ok and self.LogError then pcall(self.LogError, self, err) end
  end
end
