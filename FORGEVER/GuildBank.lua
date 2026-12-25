local ADDON, ns = ...

-- Banque de guilde : contenu et journal des dépôts / retraits.
--  * Banque de guilde du jeu (si le client l'a) : contenu des onglets et journaux du jeu, relus à chaque ouverture.
--    Le jeu ne garde que les 25 dernières opérations par onglet : l'addon les conserve toutes.
--  * Rien d'autre : les sacs et la banque personnelle des joueurs ne sont jamais lus ni partagés (seule la banque
--    de guilde du jeu est commune). L'ancien « personnage banque » (3.8) est retiré.
-- Visible dans la page Guilde > Banque de l'addon.

local MAX_LOG = 4000
local KINDS = { deposit = "Dépôt", withdraw = "Retrait", move = "Déplacement", repair = "Réparation",
  withdrawForTab = "Retrait", buyTab = "Achat d'onglet", depositSummary = "Dépôt" }
ns.GBANK_KINDS = KINDS

local function realmKey()
  local g = IsInGuild and IsInGuild() and GetGuildInfo and GetGuildInfo("player")
  return g or "?"
end

function ns:GBank()
  self.db.gbank = self.db.gbank or {}
  local g = realmKey()
  local b = self.db.gbank[g]
  if not b then b = { log = {}, contents = {} }; self.db.gbank[g] = b end
  return b
end

local function itemIdOf(link)
  return ns.isStr(link) and tonumber(link:match("item:(%d+)")) or nil
end

-- Combien la banque de guilde (toutes sources) en contient
function ns:GuildBankCount(id)
  if not (self.db and IsInGuild and IsInGuild()) then return 0 end
  local n = 0
  for _, c in pairs(self:GBank().contents) do n = n + ((c.items or {})[id] or 0) end
  return n
end

---------------------------------------------------------------------------
-- Banque de guilde du jeu
---------------------------------------------------------------------------
local function hasGuildBank() return GetNumGuildBankTabs and GetGuildBankItemLink and true or false end
ns.HasGuildBank = hasGuildBank

-- Heure approximative d'une ligne du journal du jeu (il donne « il y a N ans/mois/jours/heures »)
local function agoToTime(y, m, d, h)
  local secs = (((tonumber(y) or 0) * 365 + (tonumber(m) or 0) * 30 + (tonumber(d) or 0)) * 24 + (tonumber(h) or 0)) * 3600
  return math.floor((time() - secs) / 3600) * 3600
end

-- Opération sans son heure ni son membre : le jeu ne donne pas toujours le nom à la première lecture (« ? »), il
-- arrive à la suivante
local function opKey(e)
  if e.money then return tostring(e.kind) .. ":or:" .. e.money end
  return tostring(e.kind) .. ":" .. (e.item or 0) .. ":" .. (e.qty or 1) .. ":" .. (e.tab or 0) .. ":" .. (e.tab2 or 0)
end
local function index(have, e)
  local k = opKey(e) .. "@" .. (e.t or 0)
  local l = have[k]
  if l then l[#l + 1] = e else have[k] = { e } end
end
-- Même opération à une heure près, retirée de « have » et rendue. exact : même membre ; sinon l'un des deux noms est
-- encore inconnu
local DRIFT = { 0, -3600, 3600 }
local function takeTwin(have, e, exact)
  local k = opKey(e)
  for _, dt in ipairs(DRIFT) do
    local l = have[k .. "@" .. ((e.t or 0) + dt)]
    for i = 1, l and #l or 0 do
      local match
      if exact then match = l[i].who == e.who else match = l[i].who == "?" or e.who == "?" end
      if match then return table.remove(l, i) end
    end
  end
end

-- Fusion d'une lecture du journal du jeu : seules les lignes nouvelles sont ajoutées. Une même opération peut
-- dériver d'une heure entre deux lectures ; deux opérations identiques dans la même heure restent deux lignes.
local function mergeGameLog(entries)
  local log = ns:GBank().log
  local have, rest, added = {}, {}, 0
  for _, e in ipairs(log) do index(have, e) end
  -- D'abord toutes les lignes au même nom : une ligne « ? » ne prend pas la place de celle d'un membre connu
  for _, e in ipairs(entries) do if not takeTwin(have, e, true) then rest[#rest + 1] = e end end
  for _, e in ipairs(rest) do
    local twin = takeTwin(have, e, false)
    if not twin then log[#log + 1] = e; added = added + 1
    elseif twin.who == "?" then twin.who = e.who end
  end
  if added > 0 then
    table.sort(log, function(x, y) return (x.t or 0) < (y.t or 0) end)
    -- Les plus anciennes au-delà du plafond, en une fois
    local over = #log - MAX_LOG
    if over > 0 then
      for i = 1, MAX_LOG do log[i] = log[i + over] end
      for i = #log, MAX_LOG + 1, -1 do log[i] = nil end
    end
  end
  return added
end

-- Journal déjà enregistré : lignes du courrier et des échanges (ancien « personnage banque ») retirées, champs devenus
-- inutiles effacés, et lignes « ? » écrites en double d'une opération dont le nom est connu
local NOT_BANK = { courrier = true, ["échange"] = true, echange = true }
local function cleanLog(log)
  local have, keep, n = {}, {}, 0
  for _, e in ipairs(log) do
    if not NOT_BANK[e.via or ""] then
      e.via, e.base = nil, nil
      keep[#keep + 1] = e
      if e.who ~= "?" then index(have, e) end
    end
  end
  local size = #log
  for _, e in ipairs(keep) do
    if e.who ~= "?" or not takeTwin(have, e, false) then n = n + 1; log[n] = e end
  end
  for i = size, n + 1, -1 do log[i] = nil end
end

function ns:ReadGuildBankLogs()
  if not hasGuildBank() then return end
  local entries = {}
  local tabs = GetNumGuildBankTabs() or 0
  for tab = 1, tabs do
    for i = 1, (GetNumGuildBankTransactions and GetNumGuildBankTransactions(tab)) or 0 do
      local ok, kind, who, link, count, tab1, tab2, y, m, d, h = pcall(GetGuildBankTransaction, tab, i)
      if ok and kind then
        local id = itemIdOf(link)
        local e = { kind = kind, who = who or "?", item = id, qty = tonumber(count) or 1, tab = tab1 or tab,
          tab2 = tab2, t = agoToTime(y, m, d, h) }
        entries[#entries + 1] = e
      end
    end
  end
  for i = 1, (GetNumGuildBankMoneyTransactions and GetNumGuildBankMoneyTransactions()) or 0 do
    local ok, kind, who, amount, y, m, d, h = pcall(GetGuildBankMoneyTransaction, i)
    if ok and kind then
      entries[#entries + 1] = { kind = kind, who = who or "?", money = tonumber(amount) or 0, t = agoToTime(y, m, d, h) }
    end
  end
  -- Heure de la dernière lecture (affichée dans l'historique : « journal lu le… »)
  ns:GBank().logT = time()
  return mergeGameLog(entries)
end

-- Rangement de la banque : 98 cases par onglet, comme la fenêtre du jeu (Blizzard_GuildBankUI : 7 colonnes de
-- 14 cases ; dans une colonne, cases 1 à 7 de haut en bas à gauche, 8 à 14 à droite)
local SLOTS = 98
ns.GBANK_SLOTS = SLOTS

-- Onglets dont le jeu a envoyé le contenu pendant cette ouverture de la banque : il l'annonce par
-- GUILDBANKBAGSLOTS_CHANGED après la demande de l'onglet, ou une case lue est occupée. Un onglet qui se lit vide
-- sans cette confirmation garde son dernier contenu connu : loin du banquier, ou avant la réponse du serveur, le jeu
-- rend des cases vides (c'est ce qui effaçait la banque : « 0/98 cases »).
local loadedTabs, askedTab = {}, nil

-- Copie « vide » : aucun objet et 0 or. C'est ce que lit une version de l'addon antérieure à la 3.9.4 quand elle
-- lit la banque avant la réponse du jeu ; une vraie banque de guilde a presque toujours de l'or. Une telle copie ne
-- remplace jamais une banque connue (ni à la lecture, ni à la réception d'un autre membre).
local function blank(c) return type(c) == "table" and next(c.items or {}) == nil and (tonumber(c.money) or 0) <= 0 end
ns._GuildBankBlank = blank

-- Numéro de l'objet d'une case quand le jeu n'a pas encore son lien : l'infobulle de la case
-- (C_TooltipInfo.GetGuildBankItem, documentée dans le client Forever)
local function tipItemId(tab, slot)
  local T = C_TooltipInfo
  if not (T and T.GetGuildBankItem) then return nil end
  local ok, data = pcall(T.GetGuildBankItem, tab, slot)
  if not (ok and type(data) == "table") then return nil end
  local id = data.id
  if issecretvalue and id ~= nil and issecretvalue(id) then return nil end
  return tonumber(id)
end

-- Ce que l'addon a vu à la dernière lecture (gardé dans les données de l'addon pour comprendre une banque vide :
-- banque ouverte ?, onglets, cases occupées, liens lus, événements du jeu reçus)
local diagEvents = {}
local function diag(read)
  if not ns.db then return end
  ns.db.gbankDiag = { t = time(), open = ns._GuildBankOpen and ns._GuildBankOpen() or false, read = read, ev = diagEvents }
end

-- (définies plus bas, avec le partage)
local contentSig, shareTime
local SAME_FOR = 5 * 86400

-- Contenu déjà connu d'un onglet qu'on ne peut pas lire : repris tel quel, compté dans « items ». Faux s'il n'y a rien.
-- Gardé sept jours au plus sans qu'un membre qui voit l'onglet le renvoie : un onglet qu'un officier a cessé de partager
-- pendant ton absence ne reste pas chez toi pour toujours (le retrait ne t'était jamais arrivé).
local KEEP_FOR = 7 * 86400
local function keepKnown(L, prev, items)
  if not (prev and not prev.hidden and not prev.missing and next(prev.slots or {})) then return false end
  local since = tonumber(prev.since) or time()
  if time() - since > KEEP_FOR then return false end
  L.kept, L.since = true, since
  for slot, v in pairs(prev.slots) do
    L.slots[slot] = v
    local id, cnt = tostring(v):match("^(%d+):(%d+)$")
    id, cnt = tonumber(id), tonumber(cnt)
    if id and cnt then items[id] = (items[id] or 0) + cnt end
  end
  return true
end
-- Onglets que tu ne partages pas (Réglages › Guilde) : [numéro] = vrai, par guilde
function ns.GuildTabShared(tab) local b = ns:GBank(); return not (type(b.noShare) == "table" and b.noShare[tab]) end

function ns:ReadGuildBankContents()
  if not hasGuildBank() then return end
  local items = {}
  local tabs = GetNumGuildBankTabs() or 0
  local names, layout, seen = {}, {}, {}
  local old = self:GBank().contents["Banque de guilde"]
  -- (dernier contenu connu, lu par toi ou reçu d'un autre membre)
  local oldLayout = old and old.layout or {}
  local pending = 0
  for tab = 1, tabs do
    local okT, name, icon, viewable = pcall(GetGuildBankTabInfo, tab)
    names[tab] = okT and ns.isStr(name) and name ~= "" and name or ("Onglet " .. tab)
    -- Chaque onglet : son nom, son icône et ce que contient chaque case (« objet:quantité »)
    local L = { name = names[tab], icon = okT and tonumber(icon) or nil, slots = {} }
    local prev = oldLayout[tab]
    if okT and viewable == false then
      -- Onglet que ton rang ne voit pas : ce que la guilde t'en avait appris est gardé (il s'effaçait, chez toi puis chez
      -- tous), sans jamais repartir comme lu par toi (25/12/2026)
      if not keepKnown(L, prev, items) then L.hidden = true end
    else
      local got, found, tex, links = {}, 0, 0, 0
      for slot = 1, SLOTS do
        local okI, texture, count = pcall(GetGuildBankItemInfo, tab, slot)
        local id = itemIdOf(GetGuildBankItemLink(tab, slot))
        if id then links = links + 1 end
        if okI and texture then
          tex = tex + 1
          id = id or tipItemId(tab, slot)
          -- (case occupée dont le jeu n'a pas encore l'objet : relue un peu plus tard)
          if not id then pending = pending + 1 end
        end
        if id then
          count = tonumber(count) or 1
          got[slot] = id .. ":" .. count
          found = found + 1
        end
      end
      seen[tab] = tex .. "/" .. links .. "/" .. found
      if found > 0 then loadedTabs[tab] = true end
      local keep = not loadedTabs[tab] and prev and not prev.hidden and next(prev.slots or {})
        and (prev.name == L.name or L.name == "Onglet " .. tab)
      -- Onglet pas encore reçu du jeu : dernier contenu connu (et son nom, si le jeu ne l'a pas encore donné)
      if keep then
        got = prev.slots
        if L.name == "Onglet " .. tab and ns.isStr(prev.name) then L.name, names[tab] = prev.name, prev.name end
      end
      for slot, v in pairs(got) do
        L.slots[slot] = v
        local id, cnt = tostring(v):match("^(%d+):(%d+)$")
        id, cnt = tonumber(id), tonumber(cnt)
        if id and cnt then items[id] = (items[id] or 0) + cnt end
      end
    end
    layout[tab] = L
  end
  diag(seen)
  -- Objets pas encore connus du jeu : nouvelle lecture dans un instant (banque ouverte seulement)
  if pending > 0 and ns._GuildBankOpen and ns._GuildBankOpen() and C_Timer and not self._gbRetry then
    self._gbRetry = true
    C_Timer.After(1.5, function() ns._gbRetry = nil; if ns._GuildBankOpen() then pcall(ns.ReadGuildBankContents, ns) end end)
  end
  local money = GetGuildBankMoney and tonumber(GetGuildBankMoney()) or 0
  -- Rien de neuf du jeu (aucun onglet reçu, 0 or), ou lecture vide alors qu'on connaît la banque : la réponse du jeu
  -- n'est pas encore arrivée, rien n'est remplacé ni envoyé
  if old and ((money <= 0 and next(loadedTabs) == nil) or (blank({ items = items, money = money }) and not blank(old))) then return end
  local b = self:GBank()
  -- (« by » : ton nom, pour afficher qui a fait la dernière mise à jour ; « who » reste vide = copie lue par toi)
  local okN, by = pcall(ns.PlayerFullName, ns)
  local new = { items = items, money = money, t = time(), tabs = names,
    layout = layout, by = okN and ns.isStr(by) and by or nil }
  -- Copie reçue d'un membre : c'est celle que la guilde connaît
  if old and old.who then b.sentSig, b.sentT = contentSig(old), old.t end
  -- Contenu que la guilde connaît déjà, depuis moins de 5 jours : « shareT » est l'heure de sa copie, rien ne repart
  if b.sentSig == contentSig(new) and (b.sentT or 0) > time() - SAME_FOR then new.shareT = b.sentT end
  b.contents["Banque de guilde"] = new
  -- Partagé avec la guilde : chacun voit le contenu vu en dernier par n'importe quel membre
  if not new.shareT then self:ShareGuildBank() end
end

---------------------------------------------------------------------------
-- Partage du contenu entre membres (canal caché de la guilde) : t^or^id:n,id:n,…
-- Chacun garde la copie la plus récente, avec le nom de celui qui l'a vue.
-- Rangement (3.9.3) : un message « G » par onglet, après le « K » : onglet^nb d'onglets^t^nom^icône^case.objet.qté,…
-- (« x » : onglet que celui qui a ouvert la banque ne peut pas voir). Ignoré par les versions plus anciennes.
---------------------------------------------------------------------------
local MAX_IDS = 700
local MAX_TABS = 8
local shareTimer, lastShared = false, 0
local function cleanName(s) return (tostring(s or ""):gsub("[%^~|%c,;]", ""):sub(1, 40)) end
-- Heure donnée à la guilde pour une copie : celle du contenu qu'elle connaît déjà, sinon celle de la lecture
shareTime = function(c) return math.floor(c.shareT or c.mt or c.t or 0) end
local function encodeTab(t, tab, L, n)
  local parts = {}
  -- (« x » : pas visible pour toi ; « - » : tu ne le partages pas, les autres oublient ce qu'ils en savaient)
  if not ns.GuildTabShared(tab) then parts[1] = "-"
  elseif L.hidden or L.kept then parts[1] = "x" else
    for slot = 1, SLOTS do
      local v = L.slots and L.slots[slot]
      local id, cnt
      if ns.isStr(v) then id, cnt = v:match("^(%d+):(%d+)$") end
      if id and cnt then parts[#parts + 1] = slot .. "." .. id .. "." .. cnt end
    end
  end
  return table.concat({ tab, n, t, cleanName(L.name), tonumber(L.icon) or "", table.concat(parts, ",") }, "^")
end
local function encodeContents(c, t)
  -- (objets dans l'ordre de leur numéro : au-delà de MAX_IDS, ce sont toujours les mêmes qui restent)
  local ids, parts = {}, {}
  -- Seulement ce que disent les onglets envoyés : ni ceux que tu ne partages pas, ni ceux que tu ne peux pas voir
  local part = false
  for tab, L in ipairs(c.layout or {}) do if L.kept or not ns.GuildTabShared(tab) then part = true end end
  if part then
    local sum = {}
    for tab, L in ipairs(c.layout) do
      if not L.kept and ns.GuildTabShared(tab) then
        for _, v in pairs(L.slots or {}) do
          local id, cnt = tostring(v):match("^(%d+):(%d+)$")
          id, cnt = tonumber(id), tonumber(cnt)
          if id and cnt then sum[id] = (sum[id] or 0) + cnt end
        end
      end
    end
    c = { items = sum, money = c.money }
  end
  for id in pairs(c.items or {}) do ids[#ids + 1] = id end
  table.sort(ids)
  for i = 1, math.min(#ids, MAX_IDS) do parts[i] = ids[i] .. ":" .. c.items[ids[i]] end
  return t .. "^" .. math.floor(c.money or 0) .. "^" .. table.concat(parts, ",")
end
local function eachTab(c, t, fn)
  local n = math.min(#(c.layout or {}), MAX_TABS)
  for tab = 1, n do fn(encodeTab(t, tab, c.layout[tab], n)) end
end
-- Empreinte du contenu envoyé, sans son heure
contentSig = function(c)
  local all = { encodeContents(c, 0) }
  eachTab(c, 0, function(s) all[#all + 1] = s end)
  return ns.RecipeSig(table.concat(all, "~"))
end
-- Contenu (lu par toutes les versions) puis rangement, onglet par onglet
local function sendContents(c)
  if ns.opts and ns.opts.guildBankShare == false then return end
  local b, t = ns:GBank(), shareTime(c)
  ns._guildSend("K", encodeContents(c, t))
  eachTab(c, t, function(s) ns._guildSend("G", s) end)
  -- Ce que la guilde connaît maintenant : la même banque relue ne repartira pas
  c.shareT, b.sentSig, b.sentT = t, contentSig(c), t
end
-- Envoi groupé, au plus une fois par minute : 20 s après la première lecture, quand tous les onglets ont été lus
-- (environ 13 s), et seulement si la guilde n'a pas déjà ce contenu
function ns:ShareGuildBank()
  if not (ns._guildSend and IsInGuild and IsInGuild()) or shareTimer then return end
  shareTimer = true
  local wait = math.max(20, lastShared + 60 - GetTime())
  C_Timer.After(wait, function()
    shareTimer = false
    local c = ns:GBank().contents["Banque de guilde"]
    if c and not c.who and not c.shareT then lastShared = GetTime(); sendContents(c) end
  end)
end
-- Quelqu'un arrive : contenu vu soi-même dans les 7 derniers jours, sauf si l'arrivant a déjà cette copie
-- (« known » : heure de la sienne) ou si un autre membre vient de renvoyer une copie au moins aussi récente
-- (depuis « since »)
function ns:GuildBankResend(since, known)
  local c = self:GBank().contents["Banque de guilde"]
  if not c or c.who or blank(c) or (c.t or 0) <= time() - 7 * 86400 or not ns._guildSend then return end
  if known and known >= shareTime(c) then return end
  if since and ns.GuildHeardSince and ns.GuildHeardSince("K", "bank", shareTime(c), since) then return end
  sendContents(c)
end
-- Heure de la copie qu'on a (envoyée dans la demande « Q » : on ne reçoit la banque que si elle a changé).
-- Rangement incomplet (un message d'onglet perdu) : 0, pour qu'il soit renvoyé.
function ns:GuildBankKnownTime()
  local c = self.db and self:GBank().contents["Banque de guilde"]
  if not c or blank(c) then return 0 end
  for _, L in ipairs(c.layout or {}) do if L.missing then return 0 end end
  return shareTime(c)
end
-- Réception : gardée si plus récente que la nôtre ; objets et quantités vérifiés
function ns:GuildBankMessage(sender, payload)
  local t, money, list = strsplit("^", payload)
  t, money = tonumber(t), tonumber(money)
  if not (t and money and list) or t > time() + 600 or t < time() - 60 * 86400 or money < 0 or money > 1e12 then return end
  local b = self:GBank()
  local cur = b.contents["Banque de guilde"]
  local items, n = {}, 0
  for id, c in list:gmatch("(%d+):(%d+)") do
    id, c = tonumber(id), tonumber(c)
    n = n + 1
    if n > MAX_IDS then break end
    if id > 0 and id < 10000000 and c > 0 and c < 1000000 then items[id] = c end
  end
  local new = { items = items, money = math.floor(money) }
  -- (une copie vide ne compte pas comme « renvoyée » : les autres membres renvoient quand même la vraie)
  if ns.GuildHeard and not blank(new) then ns.GuildHeard("K", "bank", t) end
  if cur then
    -- Copie vide (version ancienne qui a lu trop tôt) : la banque connue est gardée
    if blank(new) and not blank(cur) then return end
    -- Plus ancienne que la nôtre : ignorée, sauf si la nôtre est une copie vide
    if (cur.mt == t or (cur.t or 0) >= t) and not (blank(cur) and not blank(new)) then
      -- (la guilde vient pourtant de l'adopter, car plus récente que le contenu partagé : le nôtre, relu depuis,
      -- repartira à la prochaine arrivée)
      if cur.shareT and t > cur.shareT then cur.shareT, b.sentSig = nil, nil end
      return
    end
  end
  -- (heure en avance sur la nôtre : ramenée à maintenant, sinon les vraies lectures des autres seraient refusées ensuite ;
  -- « mt », l'heure du message, sert à reconnaître ses onglets)
  b.contents["Banque de guilde"] = { items = items, money = math.floor(money), t = math.min(t, time()), mt = t > time() and t or nil, was = cur and cur.layout or nil, who = ns.GuildClean and ns.GuildClean(sender, 60) or sender }
end
-- Rangement d'un onglet : accepté pour la copie de même heure (le « K » qui le précède), cases et objets vérifiés
function ns:GuildBankTabMessage(sender, payload)
  local tab, n, t, name, icon, list = strsplit("^", payload)
  tab, n, t = tonumber(tab), tonumber(n), tonumber(t)
  if not (tab and n and t and list) or n < 1 or n > MAX_TABS or tab < 1 or tab > n or tab ~= math.floor(tab) then return end
  local c = self:GBank().contents["Banque de guilde"]
  if not c or math.floor(c.mt or c.t or 0) ~= t then return end
  c.layout = c.layout or {}
  for k = n + 1, #c.layout do c.layout[k] = nil end
  local L = { name = cleanName(name) ~= "" and cleanName(name) or ("Onglet " .. tab), icon = tonumber(icon), slots = {} }
  local before = c.layout[tab]
  if list == "x" then
    -- (l'expéditeur ne voit pas cet onglet : ce qu'on en savait reste)
    if before and before.kept then return end
    local prev = c.was and c.was[tab]
    if not (prev and prev.name == L.name and keepKnown(L, prev, c.items)) then L.hidden = true end
  elseif list == "-" then L.hidden = true else
    local k = 0
    for slot, id, cnt in list:gmatch("(%d+)%.(%d+)%.(%d+)") do
      slot, id, cnt = tonumber(slot), tonumber(id), tonumber(cnt)
      k = k + 1
      if k > SLOTS then break end
      if slot >= 1 and slot <= SLOTS and id > 0 and id < 10000000 and cnt > 0 and cnt < 1000000 then L.slots[slot] = id .. ":" .. cnt end
    end
  end
  c.layout[tab] = L
  local full = true
  for k = 1, n do if not c.layout[k] or c.layout[k].missing then full = false end end
  if full then c.was = nil end
  -- Onglets encore absents (message perdu) : vides en attendant, pour garder la numérotation
  for k = 1, n do c.layout[k] = c.layout[k] or { name = "Onglet " .. k, slots = {}, missing = true } end
end

-- Ouverture de la banque : contenu de chaque onglet puis journaux (objets de chaque onglet, puis or), une demande
-- à la fois, comme quand on clique sur les onglets de la fenêtre du jeu. Le jeu ne répond qu'aux demandes faites
-- près du banquier, et ne connaît la liste des onglets qu'un instant après l'ouverture : on attend qu'elle arrive.
local STEP, bankOpen, scanRun = 0.7, false, 0
local function moneyLogTab() return (tonumber(MAX_GUILDBANK_TABS) or 8) + 1 end
function ns:QueryGuildBank(try)
  if not hasGuildBank() or not bankOpen then return end
  scanRun = scanRun + 1
  local run = scanRun
  local tabs = math.min(GetNumGuildBankTabs() or 0, MAX_TABS)
  if tabs == 0 then
    -- Liste des onglets pas encore arrivée : nouvel essai (5 au plus)
    if (try or 1) < 5 then C_Timer.After(1, function() if run == scanRun then ns:QueryGuildBank((try or 1) + 1) end end) end
    return
  end
  local steps = {}
  for tab = 1, tabs do steps[#steps + 1] = { "tab", tab } end
  for tab = 1, tabs do steps[#steps + 1] = { "log", tab } end
  steps[#steps + 1] = { "log", moneyLogTab() }
  for i, st in ipairs(steps) do
    C_Timer.After((i - 1) * STEP, function()
      if run ~= scanRun or not bankOpen then return end
      if st[1] == "tab" then
        -- (l'onglet ne compte comme reçu qu'à la réponse du jeu : GUILDBANKBAGSLOTS_CHANGED ou cases occupées)
        askedTab = st[2]
        if QueryGuildBankTab then pcall(QueryGuildBankTab, st[2]) end
      elseif QueryGuildBankLog then pcall(QueryGuildBankLog, st[2]) end
    end)
  end
  -- Fin : tout relire (au cas où le jeu n'a pas prévenu)
  C_Timer.After(#steps * STEP + 1, function()
    if run ~= scanRun then return end
    pcall(ns.ReadGuildBankLogs, ns)
    if bankOpen then pcall(ns.ReadGuildBankContents, ns) end
  end)
end
ns._GuildBankOpen = function() return bankOpen end

function ns:InitGuildBank()
  -- Contenus et opérations venant d'un personnage (ancien « personnage banque ») : effacés, seule la banque
  -- de guilde du jeu reste
  for _, b in pairs(self.db.gbank or {}) do
    for src in pairs(b.contents or {}) do if src ~= "Banque de guilde" then b.contents[src] = nil end end
    if b.log then cleanLog(b.log) end
  end
  self.db.bankAlts = nil
  local f = CreateFrame("Frame")
  -- Banque de guilde du jeu seulement (plus d'écoute des sacs, de l'or, des échanges ni de la liste de la guilde).
  -- Ouverture et fermeture : événements de la banque de guilde, ou du gestionnaire d'interactions (banquier de
  -- guilde = 10) selon la version du jeu.
  for _, ev in ipairs({ "GUILDBANKFRAME_OPENED", "GUILDBANKFRAME_CLOSED", "PLAYER_INTERACTION_MANAGER_FRAME_SHOW",
    "PLAYER_INTERACTION_MANAGER_FRAME_HIDE", "GUILDBANKBAGSLOTS_CHANGED", "GUILDBANKLOG_UPDATE", "GUILDBANK_UPDATE_MONEY",
    "GUILDBANK_UPDATE_TABS" }) do
    pcall(f.RegisterEvent, f, ev)
  end
  local GUILD_BANKER = (Enum and Enum.PlayerInteractionType and Enum.PlayerInteractionType.GuildBanker) or 10
  local busy = false
  local function opened()
    if bankOpen then return end
    bankOpen = true
    loadedTabs, askedTab = {}, nil
    C_Timer.After(1, function() ns:QueryGuildBank() end)
  end
  local function closed()
    if not bankOpen then return end
    bankOpen = false
    scanRun = scanRun + 1
    loadedTabs, askedTab = {}, nil
    pcall(ns.ReadGuildBankLogs, ns)
    if ns.RefreshHub then pcall(ns.RefreshHub, ns, "guild") end
  end
  -- Fenêtre de la banque de guilde du jeu affichée (Blizzard_GuildBankUI : GuildBankFrame)
  local function frameShown()
    local fr = _G.GuildBankFrame
    local ok, v = pcall(function() return fr and fr.IsShown and fr:IsShown() end)
    return ok and v and true or false
  end
  f:SetScript("OnEvent", function(_, event, a1, a2)
    if not ns.db then return end
    -- (journal des événements reçus, pour le diagnostic d'une banque vide : 20 derniers)
    if event ~= "GUILDBANKLOG_UPDATE" then
      diagEvents[#diagEvents + 1] = date("%H:%M:%S") .. " " .. event .. (a1 ~= nil and (" " .. tostring(a1)) or "")
      while #diagEvents > 20 do table.remove(diagEvents, 1) end
    end
    if event == "GUILDBANKFRAME_OPENED" or (event == "PLAYER_INTERACTION_MANAGER_FRAME_SHOW" and a1 == GUILD_BANKER) then
      opened()
    elseif event == "GUILDBANKFRAME_CLOSED" or (event == "PLAYER_INTERACTION_MANAGER_FRAME_HIDE" and a1 == GUILD_BANKER) then
      closed()
    elseif event == "GUILDBANKBAGSLOTS_CHANGED" or event == "GUILDBANK_UPDATE_MONEY" or event == "GUILDBANK_UPDATE_TABS" then
      -- Banque ouverte sans l'événement d'ouverture (autre version du jeu) : seulement si la fenêtre de la banque du
      -- jeu est affichée. Ces événements arrivent aussi loin du banquier (cases vides) : ils ne suffisent pas.
      if not bankOpen and event ~= "GUILDBANK_UPDATE_MONEY" and frameShown() then opened() end
      if not bankOpen then return end
      -- Contenu reçu : l'onglet demandé, et celui que montre la fenêtre du jeu
      if event == "GUILDBANKBAGSLOTS_CHANGED" then
        if askedTab then loadedTabs[askedTab] = true end
        local okC, cur = pcall(function() return GetCurrentGuildBankTab and GetCurrentGuildBankTab() end)
        if okC and tonumber(cur) then loadedTabs[tonumber(cur)] = true end
      end
      if not busy then busy = true; C_Timer.After(0.5, function() busy = false; if bankOpen then pcall(ns.ReadGuildBankContents, ns) end end) end
    elseif event == "GUILDBANKLOG_UPDATE" then
      pcall(ns.ReadGuildBankLogs, ns)
      if ns.RefreshHubSoon then pcall(ns.RefreshHubSoon, ns, "guild") end
    end
  end)
end

---------------------------------------------------------------------------
-- Réglages › Guilde : les onglets de la banque que tu partages (25/12/2026). Tous au départ, comme avant.
---------------------------------------------------------------------------
local tabWin
local function drawTabs()
  local b, list = ns:GBank(), {}
  local c = b.contents["Banque de guilde"]
  for tab, L in ipairs(c and c.layout or {}) do if tab <= MAX_TABS then list[#list + 1] = { tab = tab, L = L } end end
  tabWin:List(list, function(r, x)
    local on = ns.GuildTabShared(x.tab)
    r:Fill(x, { check = on, icon = x.L.icon or "Interface\\Icons\\INV_Misc_Bag_08", name = ns.isStr(x.L.name) and x.L.name or tostring(x.tab), click = function()
      b.noShare = type(b.noShare) == "table" and b.noShare or {}
      b.noShare[x.tab] = on or nil
      if not next(b.noShare) then b.noShare = nil end
      -- (ta propre lecture repart avec ce nouveau choix ; celle d'un autre membre n'est jamais renvoyée par toi)
      if c and not c.who then c.shareT, b.sentSig = nil, nil; c.t = time(); ns:ShareGuildBank() end
      drawTabs()
    end })
  end, ns.FrEn("Ouvre d'abord la banque de guilde : ses onglets apparaîtront ici.", "Open the guild bank first: its tabs will appear here."))
end
function ns:ShowGuildTabChoice()
  if tabWin and tabWin:IsShown() then tabWin:Hide() return end
  if not tabWin then
    tabWin = ns.ToolWindow("FORGEVERGuildTabs", ns.FrEn("Onglets partagés", "Shared tabs"), 320, 78, 8, function() drawTabs() end)
    tabWin.hint:SetText(ns.FrEn("Un onglet coché part à tous les membres qui ont l'addon, quel que soit leur rang.", "A ticked tab goes to every member who has the addon, whatever their rank."))
  end
  tabWin:Show(); drawTabs()
end
