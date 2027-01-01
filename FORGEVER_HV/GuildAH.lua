local ADDON, ns = "FORGEVER", FORGEVER_NS -- (module HV : la table partagée de FORGEVER, Data.lua)

-- Prix de l'hôtel des ventes partagés avec la guilde : quand un membre lit les prix (bouton « Lire les prix » ou
-- « Prix des composants », toujours à son initiative), son addon envoie les prix lus par le canal caché de la
-- guilde (message « H »), et chaque addon de la guilde les garde en mémoire, 7 jours au plus. Le prix utilisé
-- partout (améliorations en vente, composants, infobulles) est alors le plus récent : le tien ou celui de la guilde.
-- Un membre qui se connecte reçoit les prix lus pendant son absence : il dit depuis quand il est à jour (dans la
-- demande « Q » de Guild.lua) et un seul membre connecté répond.
-- Rien n'est acheté, vendu ni cherché à l'hôtel des ventes par l'addon : seuls des prix déjà lus circulent.
-- Message : « d^à qui^objet.prix.âge.nombre,… » (base 36 ; âge en minutes, pour ne pas dépendre de l'horloge de chacun ;
-- « à qui » : vide pour un scan, « * » pour une réponse à une arrivée ; nombre : exemplaires en vente à cette lecture,
-- absent quand on ne le sait pas — les versions d'avant la 3.15 lisent les trois premiers champs).
-- Depuis le 25/12/2026 (« mes membres de guilde ont tous des prix différents ») : un arrivant reçoit TOUS les prix lus
-- pendant son absence, par tranches, et plus seulement les 600 premiers ; et les prix passent aussi par le groupe, de
-- joueur en joueur (plus bas, « Tous les joueurs »).

local KEEP = 7 * 86400   -- prix oubliés au bout de 7 jours
local BATCH = 100        -- prix par message (environ 6 morceaux de 220 caractères)
local MAX_SEND = 1000    -- prix envoyés d'un coup après un scan (environ 70 messages, une minute de file)
local REST_GAP = 120     -- la suite d'une longue lecture : 1000 prix de plus toutes les 2 minutes, jusqu'au dernier
local MAX_RESEND = 600   -- prix renvoyés à un arrivant par tranche (la suite toutes les REST_GAP secondes)
local MAX_ROUNDS = 12    -- tranches au plus pour une arrivée (7 200 prix)
local SAME_GAP = 12 * 3600 -- prix déjà connu de la guilde (à 5 % près) et de moins de 12 h : pas renvoyé
local SHARE_GAP = 600    -- un envoi toutes les 10 minutes au plus

local function sharing() return not ns.opts or ns.opts.ahShare ~= false end
local function inGuild() local ok, g = pcall(IsInGuild); return ok and g and true or false end

---------------------------------------------------------------------------
-- Base 36 (nombres plus courts dans les messages)
---------------------------------------------------------------------------
local DIGITS = "0123456789abcdefghijklmnopqrstuvwxyz"
local function b36(n)
  n = math.floor(tonumber(n) or 0)
  if n <= 0 then return "0" end
  local s = ""
  while n > 0 do
    local r = n % 36
    s = DIGITS:sub(r + 1, r + 1) .. s
    n = math.floor(n / 36)
  end
  return s
end
ns._b36 = b36

---------------------------------------------------------------------------
-- Prix gardés : AHData(true).guild[objet] = { p = prix, t = heure où il a été lu, by = qui l'a lu }
---------------------------------------------------------------------------
local knownCount = setmetatable({}, { __mode = "k" }) -- [table des prix] = { n = nombre de prix connus, at = heure du compte }
local function store()
  if not (ns.db and ns.AHData) then return nil end
  local d = ns:AHData(true)
  if not d.guild then d.guild = {}; ns._AHShape(d) end
  return d.guild, d
end
local function prune(g)
  local old = time() - KEEP
  for id, e in ns._AHPairs(g) do
    if type(e) ~= "table" or (e.t or 0) < old then g[id] = nil end
  end
end

-- Nombre de prix de la guilde, heure et auteur du plus récent
-- (gardé cinq secondes : l'onglet et la page le demandent à chaque dessin, pour des milliers de prix)
local info = { at = -99 }
function ns:AHGuildInfo()
  local g, d = store()
  if not g then return 0 end
  local now = GetTime()
  if info.g == g and info.sync == d.ahSyncT and now >= info.at and now - info.at < 5 then return info.n, info.newest, info.by end
  local n, newest, by, old = 0, 0, nil, time() - KEEP
  for _, e in ns._AHPairs(g) do
    if (e.t or 0) >= old then
      n = n + 1
      if e.t > newest then newest, by = e.t, e.by end
    end
  end
  info.g, info.sync, info.at, info.n, info.newest, info.by = g, d.ahSyncT, now, n, newest, by
  return n, newest, by
end

-- Prix de la guilde pour un objet (et l'heure où il a été lu), s'il a moins de 7 jours
function ns:AHGuildPrice(id)
  local g = store()
  local e = g and g[id]
  if e and (e.t or 0) >= time() - KEEP then return e.p, e.t, e.by end
end

---------------------------------------------------------------------------
-- Envoi
---------------------------------------------------------------------------
-- Un long calcul coupé entre les images (02/01/2027, pics de lag après une lecture) : fn reçoit « pause », à appeler
-- souvent ; elle rend la main au jeu dès que l'image a donné ses 2,5 ms. Les listes lues pendant ce temps sont notées
-- d'abord (keysOf) : elles peuvent changer entre deux images.
local function breathing(fn, failed)
  local ms, t = debugprofilestop, 0
  local co = coroutine.create(fn)
  local function pause() if ms and ms() - t > 2.5 then coroutine.yield() end end
  local function step()
    t = ms and ms() or 0
    local ok, err = coroutine.resume(co, pause)
    if not ok then if failed then failed() end local h = geterrorhandler and geterrorhandler(); if h then pcall(h, err) end return end
    if coroutine.status(co) ~= "dead" then C_Timer.After(0, step) end
  end
  step()
end
local function nothing() end
local function keysOf(t) local l = {}; for id in pairs(t or {}) do l[#l + 1] = id end return l end
-- Tri par fusion, le même résultat que table.sort quand l'ordre est complet, avec des pauses
local function sortSlow(list, before, pause)
  local n, size = #list, 32
  for a = 1, n, size do
    local part = {}
    for i = a, math.min(a + size - 1, n) do part[#part + 1] = list[i] end
    table.sort(part, before)
    for i, x in ipairs(part) do list[a + i - 1] = x end
    pause()
  end
  while size < n do
    for a = 1, n, 2 * size do
      local m, e = math.min(a + size, n + 1), math.min(a + 2 * size - 1, n)
      local out, i, j = {}, a, m
      while i < m or j <= e do
        if j > e or (i < m and not before(list[j], list[i])) then out[#out + 1] = list[i]; i = i + 1
        else out[#out + 1] = list[j]; j = j + 1 end
        if #out % 50 == 0 then pause() end
      end
      for k, x in ipairs(out) do list[a + k - 1] = x end
      pause()
    end
    size = size * 2
  end
end
ns._AHSortSlow = sortSlow -- (tests)

-- Prix lus soi-même : { objet, prix, heure }. « since » : seulement ceux lus après cette heure.
local function ownPrices(d, since, pause)
  pause = pause or nothing
  local out, t0 = {}, time()
  local gt = d.t or 0
  if gt > since and gt >= t0 - KEEP then
    for k, id in ipairs(keysOf(ns._AHCol(d.prices))) do
      if k % 25 == 0 then pause() end
      local p = d.prices[id]
      if ns.isNum(id) and type(p) == "table" and ns.isNum(p.p) and p.p >= 1 then out[id] = { id, p.p, gt, nil, ns.isNum(p.n) and p.n or nil } end
    end
  end
  local rp, rt = ns.AHReagents(d)
  for k, id in ipairs(keysOf(rp)) do
    if k % 25 == 0 then pause() end
    local p, t = rp[id], rt[id] or 0
    if ns.isNum(id) and t > since and t >= t0 - KEEP and ns.isNum(p) and p >= 1 then
      local x = out[id]
      if not x or t > x[3] then out[id] = { id, p, t } end
    end
  end
  return out
end

local function entry(x, now)
  local s = b36(x[1]) .. "." .. b36(x[2]) .. "." .. b36(math.max(0, now - x[3]) / 60)
  if ns.isNum(x[5]) and x[5] >= 1 then s = s .. "." .. b36(math.min(x[5], 46655)) end
  return s
end
ns._AHEntry = entry -- (tests)
local function sendFirst(a, b)
  if (a[4] or 0) ~= (b[4] or 0) then return (a[4] or 0) > (b[4] or 0) end
  if a[3] ~= b[3] then return a[3] > b[3] end
  return a[1] < b[1]
end
local function sendList(list, to, max, from, pause)
  -- Les prix que la guilde ne connaît pas, puis ceux qui ont le plus changé, puis les plus récents
  if pause then sortSlow(list, sendFirst, pause) else table.sort(list, sendFirst) end
  -- Réponse à une arrivée : d'abord une annonce d'un seul message, pour que les autres membres n'y répondent pas
  -- aussi (les prix suivent en plusieurs morceaux, plus longs à arriver)
  from = from or 1
  if to == "*" and from == 1 then ns._guildSend("H", "d^*^") end
  local now, parts = time(), {}
  local function flush()
    if #parts > 0 then ns._guildSend("H", "d^" .. to .. "^" .. table.concat(parts, ",")) end
    parts = {}
  end
  local last = math.min(#list, from + max - 1)
  for i = from, last do
    parts[#parts + 1] = entry(list[i], now)
    if #parts >= BATCH then flush(); if pause then pause() end end
  end
  flush()
  return math.max(0, last - from + 1)
end

-- Après une lecture : les prix qu'on vient de lire, sauf ceux que la guilde connaît déjà (à 5 % près, moins de 12 h)
local shareTimer, lastShare = false, -1e9
local sent, restFrom = {}, nil -- objet → prix déjà envoyé { p, t } ; lecture en cours d'envoi : depuis quand
local shareNow
local sharingNow = false -- (un envoi se prépare, sur plusieurs images)
local function share(pause)
  if not (sharing() and inGuild() and ns._guildSend) then return end
  local g, d = store()
  if not g then return end
  local since = math.min(restFrom or math.huge, d.ahSharedT or 0)
  local list, t0 = {}, time()
  local own = ownPrices(d, since, pause)
  for k, id in ipairs(keysOf(own)) do
    if k % 25 == 0 then pause() end
    local x, e, s = own[id], g[id], sent[id]
    if s and (not e or s.t > (e.t or 0)) then e = s end
    local change = e and e.p and e.p > 0 and math.abs(x[2] - e.p) / e.p
    if not (s and s.t >= x[3]) and not (change and change < 0.05 and (e.t or 0) >= t0 - SAME_GAP) then x[4] = change or 1e9; list[#list + 1] = x end
  end
  -- Prix reçus d'un joueur croisé en groupe : relayés à la guilde une fois (les membres ne l'ont pas croisé)
  for k, id in ipairs(keysOf(ns._AHCol(g))) do
    if k % 50 == 0 then pause() end
    local e = g[id]
    if e and e.fwd then
      e.fwd = nil; g[id] = e
      local s = sent[id]
      if (e.t or 0) >= t0 - KEEP and not (s and s.t >= e.t) then list[#list + 1] = { id, e.p, e.t, 1e8, e.n } end
    end
  end
  if #list == 0 then restFrom, d.ahSharedT = nil, t0 return end
  for i = 1, sendList(list, "", MAX_SEND, 1, pause) do sent[list[i][1]] = { p = list[i][2], t = list[i][3] } end
  restFrom = #list > MAX_SEND and since or nil
  if not restFrom then d.ahSharedT = t0 end -- (déconnexion avant la fin : la suite partira à la prochaine visite de l'hôtel des ventes)
  if restFrom then shareTimer = true; C_Timer.After(REST_GAP, shareNow) end
end
shareNow = function()
  if sharingNow then C_Timer.After(5, shareNow) return end
  shareTimer, lastShare, sharingNow = false, GetTime(), true
  breathing(function(pause)
    share(pause)
    sharingNow = false
  end, function() sharingNow = false end)
end
function ns:ShareAHPrices()
  if shareTimer or not (sharing() and inGuild() and ns._guildSend) then return end
  shareTimer = true
  C_Timer.After(math.max(5, lastShare + SHARE_GAP - GetTime()), shareNow)
end

-- Heure jusqu'à laquelle on est à jour (envoyée dans la demande « Q » à la connexion) : la dernière fois qu'on
-- était connecté à l'écoute de la guilde ; 0 si jamais.
function ns:GuildAHKnownTime()
  local _, d = store()
  return d and math.floor(d.ahSyncT or 0) or 0
end

-- Arrivant(s) : on garde le plus ancien « à jour depuis » ; réponse dans GuildAHResend (après le délai de Guild.lua)
local askedSince, heardReply = nil, -1e9
function ns:GuildAHAsked(since)
  since = tonumber(since)
  if not since then return end -- version sans partage des prix
  askedSince = math.min(askedSince or math.huge, math.max(0, since))
end
-- Réponse : prix (les nôtres et ceux de la guilde) lus depuis, 600 au plus, sauf si un autre membre a déjà répondu
local replyPrices, resend
function ns:GuildAHResend(qT)
  local since = askedSince
  askedSince = nil
  if not since or heardReply >= (qT or 0) or not ns._guildSendWhenTurn then return end
  -- (décidé quand notre tour arrive dans la file : un autre membre a pu répondre entre-temps)
  ns._guildSendWhenTurn(function() if heardReply < (qT or 0) then replyPrices(since) end end)
end
replyPrices = function(since)
  if not (inGuild() and ns._guildSend) then return end
  local g, d = store()
  if not g then return end
  local best = ownPrices(d, since)
  for id, e in ns._AHPairs(g) do
    local x = best[id]
    if (e.t or 0) > since and (e.t or 0) >= time() - KEEP and (not x or e.t > x[3]) then best[id] = { id, e.p, e.t, nil, e.n } end
  end
  -- Partage coupé : on renvoie seulement ce que la guilde a partagé, pas nos propres prix
  if not sharing() then
    for id, x in pairs(best) do local e = g[id]; if not (e and e.t == x[3]) then best[id] = nil end end
  end
  local list = {}
  for _, x in pairs(best) do list[#list + 1] = x end
  if #list == 0 then return end
  -- Par tranches : la première tout de suite (triée : les plus récents d'abord), la suite toutes les REST_GAP secondes.
  -- Une nouvelle arrivée pendant l'envoi repart du début avec la date la plus ancienne des deux.
  local run = { since = since }
  if resend and resend.since < since then run.since = resend.since; resend = nil; return replyPrices(run.since) end
  resend = run
  local from, round = 1, 0
  local function step()
    if resend ~= run or not (inGuild() and ns._guildSend) then return end
    round = round + 1
    -- (seule la première tranche est marquée « réponse » : les suivantes ne font pas taire les réponses à un autre arrivant)
    from = from + sendList(list, round == 1 and "*" or "", MAX_RESEND, from)
    if from > #list or round >= MAX_ROUNDS then resend = nil return end
    C_Timer.After(REST_GAP, step)
  end
  step()
end
ns._AHResendState = function() return resend end -- (tests)

-- Nombre en vente à la dernière lecture connue d'un objet : nombre, heure de cette lecture, « me » ou « guild », par qui.
-- Celle des deux lectures (la tienne, celle reçue) qui est la plus récente ; nil quand aucune ne l'a compté.
function ns:AHCountInfo(id)
  local g, d = store()
  if not (g and ns.isNum(id)) then return nil end
  local old = time() - KEEP
  local n, t, who, by
  local own = d.prices and d.prices[id]
  if type(own) == "table" and ns.isNum(own.n) and (d.t or 0) >= old then n, t, who = own.n, d.t, "me" end
  local e = g[id]
  if type(e) == "table" and ns.isNum(e.n) and (e.t or 0) >= old and (not t or e.t > t) then n, t, who, by = e.n, e.t, "guild", e.by end
  return n, t, who, by
end

---------------------------------------------------------------------------
-- Tous les joueurs (25/12/2026, « il faut entre tous les joueurs qui possèdent l'addon ») : les prix passent aussi par le
-- groupe (groupe, raid, champ de bataille), de joueur en joueur, puis chaque guilde les relaie à ses membres. Pas de canal
-- caché (les serveurs les coupent) ni de serveur. Messages d'addon invisibles ; rien dans la discussion.
--   1~H~camp~nombre~âge du plus récent     « voici ce que j'ai » (à l'arrivée dans un groupe)
--   1~P~camp~objet.prix.âge.nombre,…        les prix plus récents que ceux de l'arrivant, W_MAX au plus
-- « camp » : royaume et faction (un hôtel des ventes par camp). Un prix reçu ne remplace jamais une lecture plus récente,
-- ni un prix connu (le tien ou celui de ta guilde) dont il s'écarte de plus de FAR fois.
-- Réglage « ahShareWorld », à part, allumé au départ pour tous (accord du 25/12/2026) : rien n'est envoyé ni pris sans lui.
---------------------------------------------------------------------------
local WPREFIX = "WFOP"
local W_GAP, W_MAX, W_EVERY, W_MARGIN = 1.5, 300, 300, 600
local LOCKED = Enum and Enum.SendAddonMessageResult and Enum.SendAddonMessageResult.AddOnMessageLockdown or 11
local wQueue, wSending = {}, false
local wSent = {}                       -- objet → heure de lecture déjà passée dans un groupe (cette session)
local wHello, wOffer, wHeardP = -1e9, -1e9, -1e9
local function wOn() return ns.db ~= nil and ns.ConfortOn ~= nil and ns:ConfortOn("ahShareWorld") and true or false end
local function clock() return GetTime and GetTime() or 0 end
local function camp()
  local fg = UnitFactionGroup and UnitFactionGroup("player") or "?"
  local s, h = (GetRealmName and GetRealmName() or "?") .. "-" .. tostring(fg), 7
  for i = 1, #s do h = (h * 31 + s:byte(i)) % 1679616 end
  return b36(h)
end
local wPump
wPump = function()
  local m = wQueue[1]
  if not m then wSending = false return end
  local ch = ns.GroupChannel and ns.GroupChannel()
  if not (ch and wOn()) then wQueue = {}; wSending = false return end
  local ok, res = pcall(C_ChatInfo.SendAddonMessage, WPREFIX, m.text, ch)
  if ok and res == LOCKED then C_Timer.After(20, wPump) return end -- (boss ou partie en cours : le jeu suspend ces messages)
  if ok and (res == false or (type(res) == "number" and res ~= 0)) and m.tries < 3 then
    m.tries = m.tries + 1
    C_Timer.After(5, wPump)
    return
  end
  table.remove(wQueue, 1)
  C_Timer.After(W_GAP, wPump)
end
local function wPost(text)
  if #wQueue >= 60 or not (C_ChatInfo and C_ChatInfo.SendAddonMessage and C_Timer) then return end
  wQueue[#wQueue + 1] = { text = text, tries = 0 }
  if not wSending then wSending = true; C_Timer.After(0.1, wPump) end
end
-- Tout ce qu'on sait (lectures à soi et prix reçus), lu après « since » : { objet, prix, heure, _, nombre }
local function allPrices(since)
  local g, d = store()
  if not g then return {} end
  local best = ownPrices(d, since)
  for id, e in ns._AHPairs(g) do
    local x = best[id]
    if (e.t or 0) > since and (e.t or 0) >= time() - KEEP and (not x or e.t > x[3]) then best[id] = { id, e.p, e.t, nil, e.n } end
  end
  return best
end
local function newestKnown()
  local newest, n = 0, 0
  for _, x in pairs(allPrices(0)) do
    n = n + 1
    if x[3] > newest then newest = x[3] end
  end
  return newest, n
end
-- Un groupe rejoint : « voici ce que j'ai » (une fois toutes les W_EVERY secondes)
local function wSayHello()
  if not wOn() or not (ns.GroupChannel and ns.GroupChannel()) or clock() - wHello < W_EVERY then return end
  wHello = clock()
  local newest, n = newestKnown()
  wPost("1~H~" .. camp() .. "~" .. b36(n) .. "~" .. b36(newest > 0 and math.max(0, time() - newest) / 60 or 46655))
end
-- Quelqu'un a moins récent que nous : nos prix lus depuis, les plus récents d'abord, W_MAX au plus ; ceux déjà passés
-- dans un groupe ne repartent pas, la fois suivante envoie donc la suite
local function wSendPrices(theirNewest)
  if not wOn() or clock() - wOffer < 120 then return 0 end
  local list = {}
  for id, x in pairs(allPrices(theirNewest + W_MARGIN)) do
    if not (wSent[id] and wSent[id] >= x[3]) then list[#list + 1] = x end
  end
  if #list == 0 then return 0 end
  wOffer = clock()
  table.sort(list, function(a, b) if a[3] ~= b[3] then return a[3] > b[3] end return a[1] < b[1] end)
  local now, head = time(), "1~P~" .. camp() .. "~"
  local line, n = head, 0
  for i = 1, math.min(#list, W_MAX) do
    local s = entry(list[i], now)
    if #line + #s + 1 > 250 then wPost(line); line = head end
    line = line .. (line == head and "" or ",") .. s
    wSent[list[i][1]] = list[i][3]
    n = n + 1
  end
  if line ~= head then wPost(line) end
  return n
end
ns._AHWorldHello, ns._AHWorldSend, ns._AHWorldQueue = wSayHello, wSendPrices, function() return wQueue end -- (tests)

local wAccept -- (défini avec la réception de la guilde, plus bas)
local wRefresh = false
function ns.AHWorldMessage(text, sender)
  if not wOn() or not ns.isStr(text) or #text > 255 then return nil end
  local kind, where, body = text:match("^1~([HP])~(%w+)~(.*)$")
  if not kind or where ~= camp() then return nil end
  if kind == "H" then
    local n, age = body:match("^(%w+)~(%w+)$")
    age = age and tonumber(age, 36)
    if not age then return nil end
    local theirs = age >= 46655 and 0 or time() - age * 60
    local mine = newestKnown()
    if mine <= theirs + W_MARGIN then return nil end
    -- Dans un raid, un seul répond : attente au hasard, et silence si quelqu'un a commencé entre-temps
    local asked = clock()
    C_Timer.After(3 + math.random() * 9, function()
      if wHeardP > asked then return end
      pcall(wSendPrices, theirs)
    end)
    return "offer"
  end
  wHeardP = clock()
  local g, d = store()
  if not g then return nil end
  local by = ns.GuildClean and ns.GuildClean(sender, 60) or sender
  local now, n, taken = time(), 0, 0
  for a, b, c, q in body:gmatch("(%w+)%.(%w+)%.(%w+)%.?(%w*)") do
    n = n + 1
    if n > 40 then break end
    if wAccept(g, d, tonumber(a, 36), tonumber(b, 36), tonumber(c, 36), q ~= "" and tonumber(q, 36) or nil, by, now, true) then taken = taken + 1 end
  end
  if taken > 0 then
    if ns.ShareAHPrices then pcall(ns.ShareAHPrices, ns) end -- (relayés à la guilde)
    if not wRefresh then
      wRefresh = true
      C_Timer.After(3, function()
        wRefresh = false
        if ns.InvalidateCaches then pcall(ns.InvalidateCaches, ns, "bags") end
        if ns.RefreshHubSoon then pcall(ns.RefreshHubSoon, ns, "ah") end
      end)
    end
  end
  return taken
end

---------------------------------------------------------------------------
-- Réception
---------------------------------------------------------------------------
-- Prix invraisemblable : plus de FAR fois au-dessus ou au-dessous du prix que tu as lu toi-même depuis moins de 7 jours.
-- Le tien est alors gardé (un membre pouvait faire proposer 1 cuivre pour un objet rare)
local FAR, MAX_KNOWN = 5, 20000
local function farFromMine(d, id, p)
  local t0, mine, mt = time() - KEEP, nil, 0
  local a = d.prices and d.prices[id]
  local rp, rt = ns.AHReagent(d, id)
  if type(a) == "table" and ns.isNum(a.p) and (d.t or 0) >= t0 then mine, mt = a.p, d.t end
  if ns.isNum(rp) and (rt or 0) >= t0 and (rt or 0) > mt then mine = rp end
  return mine and mine >= 1 and (p > mine * FAR or p * FAR < mine) or false
end
-- Nouvel objet : seulement s'il existe dans le jeu (« non » du jeu), et MAX_KNOWN objets au plus
local function unknownItem(id)
  local ok, there = pcall(C_Item and C_Item.DoesItemExistByID or function() end, id)
  return ok and there == false
end
-- Un prix reçu, gardé s'il est plus récent que celui qu'on a et vraisemblable. « outside » : d'un joueur croisé en groupe
-- (il doit aussi rester proche du prix de ta guilde, et il sera relayé à ta guilde).
local function countKnown(g, now)
  local kc = knownCount[g]
  if not kc or now - kc.at > 60 then
    kc = { n = 0, at = now }
    for _ in pairs(ns._AHCol(g)) do kc.n = kc.n + 1 end
    knownCount[g] = kc
  end
  return kc
end
wAccept = function(g, d, id, p, age, q, by, now, outside)
  if not (id and p and age and id > 0 and id < 10000000 and id == math.floor(id) and p >= 1 and p < 1e11 and age <= KEEP / 60) then return false end
  local t = now - age * 60
  local e = g[id]
  if e and t <= (e.t or 0) then return false end
  if farFromMine(d, id, p) then return false end
  if outside then
    if (d.t or 0) >= t and d.prices and d.prices[id] then return false end -- (ta lecture est plus récente)
    if e and not e.x and ns.isNum(e.p) and e.p >= 1 and (p > e.p * FAR or p * FAR < e.p) then return false end
  end
  local kc = countKnown(g, now)
  if not e then
    if kc.n >= MAX_KNOWN or unknownItem(id) then return false end
    kc.n = kc.n + 1
  end
  local x = { p = p, t = t, by = by } -- (le reste seulement quand il existe : deux fois moins de place par prix)
  if q then x.n = q end
  if outside then x.x, x.fwd = true, true end
  g[id] = x
  if outside then wSent[id] = t end
  return true
end
ns._AHAccept = wAccept -- (tests)
local refreshPending = false
function ns:GuildAHMessage(sender, payload)
  local kind, to, list = strsplit("^", payload)
  if kind ~= "d" or not list or #list > 4000 then return end
  if to == "*" then heardReply = GetTime() end
  local g, d = store()
  if not g then return end
  local by = ns.GuildClean and ns.GuildClean(sender, 60) or sender
  local now, n = time(), 0
  -- (objets connus comptés une fois par minute au plus : un envoi complet arrive en centaines de messages)
  for a, b, c, q in list:gmatch("(%w+)%.(%w+)%.(%w+)%.?(%w*)") do
    n = n + 1
    if n > 2 * BATCH then break end
    wAccept(g, d, tonumber(a, 36), tonumber(b, 36), tonumber(c, 36), q ~= "" and tonumber(q, 36) or nil, by, now, false)
  end
  d.ahSyncT = now
  -- Pages et infobulles recalculées une fois, après le dernier message d'un envoi
  if not refreshPending then
    refreshPending = true
    C_Timer.After(3, function()
      refreshPending = false
      if ns.InvalidateCaches then pcall(ns.InvalidateCaches, ns, "bags") end
      if ns.RefreshHubSoon then pcall(ns.RefreshHubSoon, ns, "ah") end
    end)
  end
end

---------------------------------------------------------------------------
-- Connexion et déconnexion : prix trop vieux oubliés ; heure jusqu'à laquelle on était à l'écoute
---------------------------------------------------------------------------
local f = CreateFrame("Frame")
f:RegisterEvent("PLAYER_LOGIN")
f:RegisterEvent("PLAYER_LOGOUT")
for _, e in ipairs({ "GROUP_JOINED", "GROUP_ROSTER_UPDATE", "CHAT_MSG_ADDON" }) do pcall(f.RegisterEvent, f, e) end
local W_CHANNELS = { PARTY = true, RAID = true, INSTANCE_CHAT = true }
local wWaiting = false
f:SetScript("OnEvent", function(_, event, prefix, text, ch, sender)
  if event == "CHAT_MSG_ADDON" then
    -- (groupe seulement : un inconnu ne peut pas glisser des prix en chuchotant ; la guilde a son propre message)
    if not (ns.isStr(prefix) and prefix == WPREFIX and ns.isStr(ch) and W_CHANNELS[ch] and ns.isStr(text) and ns.isStr(sender)) then return end
    if ns.IsMyName and ns.IsMyName(sender) then return end
    pcall(ns.AHWorldMessage, text, sender)
    return
  end
  if event == "GROUP_JOINED" or event == "GROUP_ROSTER_UPDATE" then
    if wWaiting or not wOn() then return end
    wWaiting = true
    C_Timer.After(8 + math.random() * 8, function() wWaiting = false; pcall(wSayHello) end)
    return
  end
  local g, d = store()
  if not g then return end
  if event == "PLAYER_LOGIN" then
    prune(g)
    if C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix then pcall(C_ChatInfo.RegisterAddonMessagePrefix, WPREFIX) end
  elseif inGuild() then d.ahSyncT = time() end
end)

if ns.ConfortDefine then
  ns.ConfortDefine("hv", "Prix partagés", {
    { key = "ahShareWorld", def = true, -- (allumé pour tous, accord du 25/12/2026 ; se coupe)
      label = "Prix échangés avec tous les joueurs",
      desc = "Dans un groupe, un raid ou un champ de bataille, ton addon échange ses prix les plus récents avec ceux des autres joueurs, puis ta guilde les reçoit. Rien dans la discussion.",
      tip = "Un prix reçu ne remplace jamais une lecture plus récente, ni un prix très éloigné du tien." },
  }, 30)
end
