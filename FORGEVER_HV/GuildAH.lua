local ADDON, ns = "FORGEVER", FORGEVER_NS -- (module HV : la table partagée de FORGEVER, Data.lua)

-- Prix de l'hôtel des ventes partagés avec la guilde : quand un membre lit les prix (bouton « Lire les prix » ou
-- « Prix des composants », toujours à son initiative), son addon envoie les prix lus par le canal caché de la
-- guilde (message « H »), et chaque addon de la guilde les garde en mémoire, 7 jours au plus. Le prix utilisé
-- partout (améliorations en vente, composants, infobulles) est alors le plus récent : le tien ou celui de la guilde.
-- Un membre qui se connecte reçoit les prix lus pendant son absence : il dit depuis quand il est à jour (dans la
-- demande « Q » de Guild.lua) et un seul membre connecté répond.
-- Rien n'est acheté, vendu ni cherché à l'hôtel des ventes par l'addon : seuls des prix déjà lus circulent.
-- Message : « d^à qui^objet.prix.âge,… » (base 36 ; âge en minutes, pour ne pas dépendre de l'horloge de chacun ;
-- « à qui » : vide pour un scan, « * » pour une réponse à une arrivée).

local KEEP = 7 * 86400   -- prix oubliés au bout de 7 jours
local BATCH = 100        -- prix par message (environ 6 morceaux de 220 caractères)
local MAX_SEND = 1000    -- prix envoyés d'un coup après un scan (environ 70 messages, une minute de file)
local REST_GAP = 120     -- la suite d'une longue lecture : 1000 prix de plus toutes les 2 minutes, jusqu'au dernier
local MAX_RESEND = 600   -- prix renvoyés au plus à un arrivant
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
  d.guild = d.guild or {}
  return d.guild, d
end
local function prune(g)
  local old = time() - KEEP
  for id, e in pairs(g) do
    if type(e) ~= "table" or (e.t or 0) < old then g[id] = nil end
  end
end

-- Nombre de prix de la guilde, heure et auteur du plus récent
function ns:AHGuildInfo()
  local g = store()
  if not g then return 0 end
  local n, newest, by, old = 0, 0, nil, time() - KEEP
  for _, e in pairs(g) do
    if (e.t or 0) >= old then
      n = n + 1
      if e.t > newest then newest, by = e.t, e.by end
    end
  end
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
-- Prix lus soi-même : { objet, prix, heure }. « since » : seulement ceux lus après cette heure.
local function ownPrices(d, since)
  local out, t0 = {}, time()
  local gt = d.t or 0
  if gt > since and gt >= t0 - KEEP then
    for id, p in pairs(d.prices or {}) do
      if ns.isNum(id) and type(p) == "table" and ns.isNum(p.p) and p.p >= 1 then out[id] = { id, p.p, gt } end
    end
  end
  for id, r in pairs(d.reagents or {}) do
    local t = type(r) == "table" and r.t or 0
    if ns.isNum(id) and t > since and t >= t0 - KEEP and ns.isNum(r.p) and r.p >= 1 then
      local x = out[id]
      if not x or t > x[3] then out[id] = { id, r.p, t } end
    end
  end
  return out
end

local function sendList(list, to, max)
  -- Les prix que la guilde ne connaît pas, puis ceux qui ont le plus changé, puis les plus récents
  table.sort(list, function(a, b)
    if (a[4] or 0) ~= (b[4] or 0) then return (a[4] or 0) > (b[4] or 0) end
    if a[3] ~= b[3] then return a[3] > b[3] end
    return a[1] < b[1]
  end)
  -- Réponse à une arrivée : d'abord une annonce d'un seul message, pour que les autres membres n'y répondent pas
  -- aussi (les prix suivent en plusieurs morceaux, plus longs à arriver)
  if to == "*" then ns._guildSend("H", "d^*^") end
  local now, parts = time(), {}
  local function flush()
    if #parts > 0 then ns._guildSend("H", "d^" .. to .. "^" .. table.concat(parts, ",")) end
    parts = {}
  end
  for i = 1, math.min(#list, max) do
    local x = list[i]
    parts[#parts + 1] = b36(x[1]) .. "." .. b36(x[2]) .. "." .. b36(math.max(0, now - x[3]) / 60)
    if #parts >= BATCH then flush() end
  end
  flush()
  return math.min(#list, max)
end

-- Après une lecture : les prix qu'on vient de lire, sauf ceux que la guilde connaît déjà (à 5 % près, moins de 12 h)
local shareTimer, lastShare = false, -1e9
local sent, restFrom = {}, nil -- objet → prix déjà envoyé { p, t } ; lecture en cours d'envoi : depuis quand
local shareNow
shareNow = function()
  shareTimer, lastShare = false, GetTime()
  if not (sharing() and inGuild() and ns._guildSend) then return end
  local g, d = store()
  if not g then return end
  local since = math.min(restFrom or math.huge, d.ahSharedT or 0)
  local list, t0 = {}, time()
  for id, x in pairs(ownPrices(d, since)) do
    local e, s = g[id], sent[id]
    if s and (not e or s.t > (e.t or 0)) then e = s end
    local change = e and e.p and e.p > 0 and math.abs(x[2] - e.p) / e.p
    if not (s and s.t >= x[3]) and not (change and change < 0.05 and (e.t or 0) >= t0 - SAME_GAP) then x[4] = change or 1e9; list[#list + 1] = x end
  end
  if #list == 0 then restFrom, d.ahSharedT = nil, t0 return end
  for i = 1, sendList(list, "", MAX_SEND) do sent[list[i][1]] = { p = list[i][2], t = list[i][3] } end
  restFrom = #list > MAX_SEND and since or nil
  if not restFrom then d.ahSharedT = t0 end -- (déconnexion avant la fin : la suite partira à la prochaine visite de l'hôtel des ventes)
  if restFrom then shareTimer = true; C_Timer.After(REST_GAP, shareNow) end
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
local replyPrices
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
  for id, e in pairs(g) do
    local x = best[id]
    if (e.t or 0) > since and (e.t or 0) >= time() - KEEP and (not x or e.t > x[3]) then best[id] = { id, e.p, e.t } end
  end
  -- Partage coupé : on renvoie seulement ce que la guilde a partagé, pas nos propres prix
  if not sharing() then
    for id, x in pairs(best) do local e = g[id]; if not (e and e.t == x[3]) then best[id] = nil end end
  end
  local list = {}
  for _, x in pairs(best) do list[#list + 1] = x end
  if #list > 0 then sendList(list, "*", MAX_RESEND) end
end

---------------------------------------------------------------------------
-- Réception
---------------------------------------------------------------------------
-- Prix invraisemblable : plus de FAR fois au-dessus ou au-dessous du prix que tu as lu toi-même depuis moins de 7 jours.
-- Le tien est alors gardé (un membre pouvait faire proposer 1 cuivre pour un objet rare)
local FAR, MAX_KNOWN = 5, 20000
local function farFromMine(d, id, p)
  local t0, mine, mt = time() - KEEP, nil, 0
  local a, r = d.prices and d.prices[id], d.reagents and d.reagents[id]
  if type(a) == "table" and ns.isNum(a.p) and (d.t or 0) >= t0 then mine, mt = a.p, d.t end
  if type(r) == "table" and ns.isNum(r.p) and (r.t or 0) >= t0 and (r.t or 0) > mt then mine = r.p end
  return mine and mine >= 1 and (p > mine * FAR or p * FAR < mine) or false
end
-- Nouvel objet : seulement s'il existe dans le jeu (« non » du jeu), et MAX_KNOWN objets au plus
local function unknownItem(id)
  local ok, there = pcall(C_Item and C_Item.DoesItemExistByID or function() end, id)
  return ok and there == false
end
local refreshPending = false
function ns:GuildAHMessage(sender, payload)
  local kind, to, list = strsplit("^", payload)
  if kind ~= "d" or not list or #list > 4000 then return end
  if to == "*" then heardReply = GetTime() end
  local g, d = store()
  if not g then return end
  local by = ns.GuildClean and ns.GuildClean(sender, 60) or sender
  local now, n = time(), 0
  -- (compté une fois par minute au plus : un envoi complet arrive en centaines de messages)
  local kc = knownCount[g]
  if not kc or now - kc.at > 60 then
    kc = { n = 0, at = now }
    for _ in pairs(g) do kc.n = kc.n + 1 end
    knownCount[g] = kc
  end
  local known = kc.n
  for a, b, c in list:gmatch("(%w+)%.(%w+)%.(%w+)") do
    n = n + 1
    if n > 2 * BATCH then break end
    local id, p, age = tonumber(a, 36), tonumber(b, 36), tonumber(c, 36)
    if id and p and age and id > 0 and id < 10000000 and p >= 1 and p < 1e11 and age <= KEEP / 60 then
      local t = now - age * 60
      local e = g[id]
      if (not e or t > (e.t or 0)) and id == math.floor(id) and not farFromMine(d, id, p)
        and (e or (known < MAX_KNOWN and not unknownItem(id))) then
        if not e then known = known + 1; kc.n = known end
        g[id] = { p = p, t = t, by = by }
      end
    end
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
f:SetScript("OnEvent", function(_, event)
  local g, d = store()
  if not g then return end
  if event == "PLAYER_LOGIN" then prune(g)
  elseif inGuild() then d.ahSyncT = time() end
end)
