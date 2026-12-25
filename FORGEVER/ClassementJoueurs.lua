-- FORGEVER — Classement de tous les joueurs de l'addon (23/12/2026, « j'aimerais entre tous les joueurs qui ont l'addon, et
-- pareil pour le classement JcJ ») : records de vitesse des donjons et rang JcJ.
-- Un addon n'a pas Internet, et les serveurs de Forever coupent un canal de discussion dès que beaucoup de joueurs y sont :
-- les records passent donc par le groupe et la guilde, et chacun retransmet les meilleurs qu'il connaît. Ils font ainsi le tour
-- des joueurs, même de ceux qui ne se sont jamais croisés. Messages d'addons, invisibles et rares ; rien dans la discussion.
-- Option « worldRank », allumée au départ pour tous (choix du 23/12/2026) : rien n'est envoyé ni gardé sans elle. La couper retire tes fiches chez ceux qui
-- sont là ; ailleurs elles s'effacent d'elles-mêmes après KEEP_DAYS jours sans nouvelles.
--   1~V~nom^classe^heure^victoires.rang^points.gain.…   rang JcJ (dernier reçu gardé)
--   1~D~nom^classe^heure^zone.secondes.façon,…          records (le plus rapide gardé)
--   1~U~nom^heure                                       retrait, accepté du joueur lui-même
local _, ns = ...
local PREFIX = "WFOW"
local KEEP_DAYS, MAX = 30, 600     -- joueurs gardés
local TOP_RUN, TOP_PVP = 10, 30    -- places retransmises, par donjon et pour le JcJ
local GAP, GUILD_EVERY, HEARD_FOR = 1.5, 120, 1200
local FASTEST = 180                -- un donjon en moins de 3 minutes n'est pas un vrai temps
local LOCKED = Enum and Enum.SendAddonMessageResult and Enum.SendAddonMessageResult.AddOnMessageLockdown or 11

local queue, sending = {}, false
local newBy, NEW_MAX = {}, 100     -- envoyeur → noms inconnus apportés depuis une heure
local heard, peers = {}, {}        -- « nom|V » → heure où c'est passé dans la guilde ; envoyeurs récents
local lastGroup, lastGuild, sentMine = -1e9, -1e9, nil

local function on() return ns.db ~= nil and ns.ConfortOn ~= nil and ns:ConfortOn("worldRank") and true or false end
local function server() return (GetServerTime and GetServerTime()) or time() end
local function clock() return GetTime and GetTime() or 0 end
local function store()
  if type(ns.db.world) ~= "table" then ns.db.world = {} end
  return ns.db.world
end
local CLASSES = { WARRIOR = 1, PALADIN = 1, HUNTER = 1, ROGUE = 1, PRIEST = 1, SHAMAN = 1, MAGE = 1, WARLOCK = 1, DRUID = 1 }
local function known(zid) return type(ns.INSTANCES) == "table" and (ns.INSTANCES[zid] ~= nil or (ns.WingParent and ns.WingParent(zid) ~= zid)) end
-- Records valables d'une liste reçue : { « zone.façon » = secondes }
local LETTER = { entry = "e", kill = "k", boss = "b" }
local function runsOf(s)
  local out
  for _, e in ipairs(ns.ParseRunBests and ns.ParseRunBests(s) or {}) do
    if e.s >= FASTEST and known(e.zid) then
      out = out or {}
      local k = e.zid .. "." .. LETTER[e.mode]
      if not out[k] or e.s < out[k] then out[k] = e.s end
    end
  end
  return out
end
local function pvpOf(s)
  local hk, rank = (ns.isStr(s) and s or ""):match("^(%d+)%.(%d+)$")
  hk, rank = tonumber(hk), tonumber(rank)
  return hk and hk <= 1e6 and rank <= 14 and s or nil
end
local function mineToo(name) return ns.MyChars and ns:MyChars()[name] ~= nil end
local count -- (fiches en mémoire, compté une fois puis tenu à jour)
local function countAll() local n = 0; for _ in pairs(store()) do n = n + 1 end return n end
local function prune()
  local w, cut, list = store(), server() - KEEP_DAYS * 86400, {}
  for name, x in pairs(w) do
    if type(x) ~= "table" or type(x.t) ~= "number" or x.t < cut then w[name] = nil else list[#list + 1] = name end
  end
  if #list > MAX then
    -- (les fiches jamais dites par leur joueur partent d'abord : de faux noms ne peuvent pas chasser les vraies)
    local function said(x) return (x.ownD or x.ownV) and 1 or 0 end
    table.sort(list, function(a, b)
      local x, y = said(w[a]), said(w[b])
      if x ~= y then return x < y end
      return w[a].t < w[b].t
    end)
    for i = 1, #list - MAX do w[list[i]] = nil end
  end
end

---------------------------------------------------------------------------
-- Ta fiche, et ce qui se retransmet
---------------------------------------------------------------------------
local function updateMine()
  local me = ns.GuildMe and ns.GuildMe()
  if not me then return end
  local rec = ns.MyChars and ns:MyChars()[me]
  local runs = runsOf(ns.RunBestsString and ns.RunBestsString() or "")
  local pvp = pvpOf(ns._MyPvP and ns._MyPvP())
  local x = store()[me] or {}
  x.t, x.class = server(), UnitClass and select(2, UnitClass("player")) or nil
  x.runs, x.pvp, x.pvpw = runs, pvp, rec and ns.PvPShare and ns:PvPShare(rec) or x.pvpw
  store()[me] = x
  return me, x
end
local function encode(name, x, kind)
  local head = "1~" .. kind .. "~" .. name .. "^" .. (x.class or "") .. "^" .. string.format("%d", kind == "V" and x.vt or x.t) .. "^"
  if kind == "V" then return x.pvp and { head .. x.pvp .. "^" .. (x.pvpw or "") } or {} end
  local list, out, cur = {}, {}, ""
  for k, s in pairs(x.runs or {}) do
    local z, m = k:match("^(%d+)%.(%a)$")
    if z then list[#list + 1] = z .. "." .. string.format("%d", s) .. "." .. m end
  end
  table.sort(list)
  for _, e in ipairs(list) do
    if cur ~= "" and #head + #cur + #e + 1 > 250 then out[#out + 1] = head .. cur; cur = "" end
    cur = cur == "" and e or (cur .. "," .. e)
  end
  if cur ~= "" then out[#out + 1] = head .. cur end
  return out
end
-- Les mieux classés que personne n'a dits depuis un moment ; ceux jamais dits d'abord. { { nom, sorte } }
local function toRelay(n, all)
  local w, by, pick, seen = store(), {}, {}, {}
  local function add(name, kind, place)
    local k = name .. "|" .. kind
    if seen[k] then seen[k].place = math.min(seen[k].place, place) return end
    local at = heard[k]
    if at and not all and clock() - at < HEARD_FOR then return end
    seen[k] = { name = name, kind = kind, place = place, at = at or -1e9 }
    pick[#pick + 1] = seen[k]
  end
  local pvp = {}
  for name, x in pairs(w) do
    if x.pvp then
      local hk, r = x.pvp:match("^(%d+)%.(%d+)$")
      local s = ns.ParsePvPShare and ns.ParsePvPShare(x.pvpw)
      pvp[#pvp + 1] = { name = name, r = tonumber(r), p = s and s.points or 0, hk = tonumber(hk) }
    end
    for k, s in pairs(x.runs or {}) do by[k] = by[k] or {}; table.insert(by[k], { name = name, s = s }) end
  end
  table.sort(pvp, function(a, b)
    if a.r ~= b.r then return a.r > b.r end
    if a.p ~= b.p then return a.p > b.p end
    if a.hk ~= b.hk then return a.hk > b.hk end
    return a.name < b.name
  end)
  for i = 1, math.min(TOP_PVP, #pvp) do add(pvp[i].name, "V", i) end
  for _, l in pairs(by) do
    table.sort(l, function(a, b) if a.s ~= b.s then return a.s < b.s end return a.name < b.name end)
    for i = 1, math.min(TOP_RUN, #l) do add(l[i].name, "D", i) end
  end
  table.sort(pick, function(a, b)
    if a.at ~= b.at then return a.at < b.at end
    if a.place ~= b.place then return a.place < b.place end
    return a.name .. a.kind < b.name .. b.kind
  end)
  while #pick > n do table.remove(pick) end
  return pick
end

---------------------------------------------------------------------------
-- Envoi : un message à la fois ; le jeu suspend ces messages pendant un boss ou une partie, ils attendent alors
---------------------------------------------------------------------------
local pump
pump = function()
  local m = queue[1]
  if not m then sending = false return end
  local ch = m.ch == "GUILD" and (IsInGuild and IsInGuild() and "GUILD") or m.ch == "GROUP" and ns.GroupChannel() or nil
  if not (ch and (on() or m.last)) then table.remove(queue, 1); return pump() end
  local ok, res = pcall(C_ChatInfo.SendAddonMessage, PREFIX, m.text, ch)
  if ok and res == LOCKED then C_Timer.After(20, pump) return end
  if ok and (res == false or (type(res) == "number" and res ~= 0)) and m.tries < 3 then
    m.tries = m.tries + 1
    C_Timer.After(5, pump)
    return
  end
  table.remove(queue, 1)
  if m.key and ch == "GUILD" then heard[m.key] = clock() end
  C_Timer.After(GAP, pump)
end
local function post(ch, text, key, last)
  if #queue >= 40 or not (C_ChatInfo and C_ChatInfo.SendAddonMessage and C_Timer) then return end
  queue[#queue + 1] = { ch = ch, text = text, key = key, tries = 0, last = last }
  if not sending then sending = true; C_Timer.After(0.1, pump) end
end
local function postOne(ch, name, kind)
  local x = store()[name]
  for _, t in ipairs(x and encode(name, x, kind) or {}) do post(ch, t, name .. "|" .. kind) end
end
local function sayMine(ch)
  local me = updateMine()
  if me then postOne(ch, me, "V"); postOne(ch, me, "D") end
  return me
end
-- Un groupe rejoint : ta fiche, puis les mieux classés que tu connais
local function toGroup()
  if not on() or not ns.GroupChannel() or clock() - lastGroup < 300 then return end
  lastGroup = clock()
  local me = sayMine("GROUP")
  for _, p in ipairs(toRelay(10, true)) do if p.name ~= me then postOne("GROUP", p.name, p.kind) end end
end
-- La guilde : ta fiche à la connexion et quand elle change, puis un seul record à la fois, d'autant plus rare qu'on est nombreux
local function toGuild()
  if not on() or not (IsInGuild and IsInGuild()) then return end
  local n = 0
  for k, at in pairs(peers) do if clock() - at < HEARD_FOR then n = n + 1 else peers[k] = nil end end
  if clock() - lastGuild < GUILD_EVERY * (1 + n / 4) * (0.8 + math.random() * 0.4) then return end
  lastGuild = clock()
  local me, x = updateMine()
  local sig = me and me .. "|" .. (x.pvp or "") .. "|" .. (ns.RunBestsString and ns.RunBestsString() or "")
  if me and sig ~= sentMine then sentMine = sig; postOne("GUILD", me, "V"); postOne("GUILD", me, "D") return end
  local p = toRelay(1)[1]
  if p then postOne("GUILD", p.name, p.kind) end
end
ns._WorldTick, ns._WorldGroup = toGuild, toGroup -- (tests)

---------------------------------------------------------------------------
-- Réception
---------------------------------------------------------------------------
function ns.WorldMessage(text, sender, ch)
  if not on() or not ns.isStr(text) or #text > 255 then return nil end
  local kind, body = text:match("^1~([VDU])~(.+)$")
  if not kind then return nil end
  -- (sur Forever l'envoyeur arrive « Prénom Nom- », royaume vide : mis sous la même forme que le nom des fiches, sinon
  -- le retrait d'une fiche par son auteur n'était jamais accepté)
  local who = ns.GuildFullName(ns.GuildClean(sender, 60) or "")
  if who and ch == "GUILD" then peers[who] = clock() end
  local f = {}
  for p in (body .. "^"):gmatch("([^%^]*)%^") do f[#f + 1] = p end
  local name = ns.GuildClean(f[1], 60)
  if not name or name ~= f[1] or mineToo(name) then return nil end
  local w, now = store(), server()
  if kind == "U" then
    if name == who and w[name] then w[name] = nil; count = nil end
    return nil
  end
  local class, t = f[2], tonumber(f[3])
  if not (t and t <= now + 600 and t >= now - KEEP_DAYS * 86400) then return nil end
  local x = w[name]
  -- Ce que le joueur dit lui-même fait foi (24/12/2026) : sa fiche REMPLACE ce qui a été relayé sur lui, et une fois
  -- entendu en personne, ce que d'autres relaient à son nom n'est plus pris. Avant, n'importe qui pouvait inscrire un
  -- faux record au nom d'un autre, que celui-ci ne pouvait plus corriger (seul le meilleur temps était gardé).
  local own = name == who
  local fresh, taken = x == nil, true
  -- Un même joueur n'apporte pas plus de NEW_MAX noms inconnus par heure (l'envoi normal en fait une trentaine)
  if fresh and not own and who then
    local c = newBy[who]
    if not c or clock() - c.at >= 3600 then c = { at = clock(), n = 0 }; newBy[who] = c end
    if c.n >= NEW_MAX then return nil end
    c.n = c.n + 1
  end
  if kind == "V" then
    local pvp = pvpOf(f[4])
    if not pvp then return nil end
    x = x or { t = 0 }
    if own or (not x.ownV and t >= (x.vt or 0)) then
      x.vt, x.pvp, x.pvpw = t, pvp, ns.ParsePvPShare and ns.ParsePvPShare(f[5]) and f[5] or nil
      x.ownV = own or nil
    else taken = false end
  else
    local runs = runsOf(f[4])
    if not runs then return nil end
    x = x or { t = 0 }
    -- (une longue liste arrive en plusieurs messages de même heure : le premier remplace, les suivants s'ajoutent)
    if own and x.ownD and x.ownT == t and x.runs then for k, s in pairs(runs) do x.runs[k] = s end
    elseif own then x.runs, x.ownD, x.ownT = runs, true, t
    elseif x.ownD then taken = false
    else
      x.runs = x.runs or {}
      for k, s in pairs(runs) do if not x.runs[k] or s < x.runs[k] then x.runs[k] = s end end
    end
  end
  -- Relais ignoré : la date ne bouge pas, pour que la fiche entendue en personne finisse par s'effacer (KEEP_DAYS) et
  -- laisse la place aux nouvelles ; repoussée à chaque relais, elle restait figée pour toujours
  if not taken then
    if ch == "GUILD" then heard[name .. "|" .. kind] = clock() end
    return name
  end
  -- (la table ne grossit plus sans limite pendant la session : au-delà de MAX fiches, les plus anciennes partent)
  x.t = math.max(x.t, t)
  if fresh then
    count = (count or countAll()) + 1
    if count > MAX then w[name] = x; prune(); count = countAll(); if not w[name] then return nil end end
  end
  x.t = math.max(x.t, t)
  x.class = CLASSES[class] and class or x.class
  w[name] = x
  if ch == "GUILD" then heard[name .. "|" .. kind] = clock() end
  return name
end

---------------------------------------------------------------------------
-- Les classements
---------------------------------------------------------------------------
-- Tous les joueurs connus, tes personnages et la guilde compris : { nom = { class, pvp, pvpw, runs } }
function ns.WorldPlayers()
  local out = {}
  for name, x in pairs(on() and store() or {}) do
    local list = {}
    for k, s in pairs(x.runs or {}) do
      local z, m = k:match("^(%d+)%.(%a)$")
      if z then list[#list + 1] = z .. "." .. string.format("%d", s) .. "." .. m end
    end
    out[name] = { class = x.class, pvp = x.pvp, pvpw = x.pvpw, runs = #list > 0 and table.concat(list, ",") or nil, world = true }
  end
  for name, rec in pairs(ns.GuildMembersAndMe and ns:GuildMembersAndMe() or {}) do out[name] = rec end
  for name, rec in pairs(ns.MyChars and ns:MyChars() or {}) do if not tostring(name):find("%-$") then out[name] = rec end end
  return out
end
-- Quel classement montrer : la guilde, ou tous les joueurs (sans guilde, il n'y a que lui)
function ns.RankAll() return not (ns.GuildKey and ns.GuildKey()) or (ns.db ~= nil and ns.db.rankAll == true) end
-- Les boutons des deux pages de classement (vitesse, JcJ)
function ns.RankTools(i)
  local function open() ns:ShowHub("guild") end
  if ns.GuildKey and ns.GuildKey() then
    ns._ToolChoice(i, "", { { "guild", "Guilde" }, { "all", "Tous les joueurs" } }, ns.RankAll() and "all" or "guild", function(v) ns.db.rankAll = v == "all" or nil; open() end)
    i = i + 1
  end
  if ns.RankAll() then
    ns._ToolCheck(i, "Participer", on(), function() ns:SetConfort("worldRank", not on()); open() end).tip =
      "Tes records de donjon et ton rang JcJ, avec ton nom, échangés avec les joueurs qui ont l'addon."
  end
end
ns.WORLD_OFF = "Coche « Participer » pour voir le classement de tous les joueurs et y entrer.\n\nTes records de donjon et ton rang JcJ, avec ton nom, passent alors de joueur en joueur, par tes groupes et ta guilde. Le classement se remplit en jouant."

---------------------------------------------------------------------------
-- Réglage et événements
---------------------------------------------------------------------------
local function changed()
  if not ns.db then return end
  if on() then
    lastGroup, lastGuild, sentMine = -1e9, -1e9, nil
    prune(); updateMine(); toGroup(); toGuild()
    return
  end
  -- Coupé : tes fiches retirées chez ceux qui sont là, et plus rien n'est gardé ici
  queue = {}
  for name in pairs(store()) do
    if mineToo(name) then
      local t = "1~U~" .. name .. "^" .. server()
      post("GROUP", t, nil, true); post("GUILD", t, nil, true)
    end
  end
  ns.db.world = nil
  heard, peers = {}, {}
end
ns.ConfortDefine("general", "Classement de tous les joueurs", {
  -- (rangé à part : ni un profil, ni les réglages d'un autre joueur, ni « Réglages de départ » ne rallument ce partage)
  { key = "worldRank", def = true, noReset = true, label = "Participer au classement",
    get = function() return ns.db ~= nil and not ns.db.worldRankOff end,
    set = function(v)
      if not ns.db then return end
      ns.db.worldRankOff = not v or nil
      changed()
    end,
    desc = "Tes records de donjon et ton rang JcJ, avec ton nom, échangés par tes groupes et ta guilde avec ceux qui ont l'addon. Les records passent de joueur en joueur. Page Classements, choix « Tous les joueurs ». Chacun annonce ses propres records : le jeu ne les vérifie pas." },
}, 55)

local CHANNELS = { GUILD = true, PARTY = true, RAID = true, INSTANCE_CHAT = true }
local ev, waiting = CreateFrame("Frame"), false
for _, e in ipairs({ "PLAYER_LOGIN", "GROUP_JOINED", "GROUP_ROSTER_UPDATE", "CHAT_MSG_ADDON" }) do pcall(ev.RegisterEvent, ev, e) end
ev:SetScript("OnEvent", function(_, e, prefix, text, ch, sender)
  if e == "CHAT_MSG_ADDON" then
    -- (groupe et guilde seulement : un inconnu pouvait remplir le classement en chuchotant)
    if not (ns.isStr(ch) and CHANNELS[ch]) then return end
    if ns.isStr(prefix) and prefix == PREFIX and ns.isStr(text) and ns.isStr(sender) then pcall(ns.WorldMessage, text, sender, ch) end
    return
  end
  if e == "PLAYER_LOGIN" then
    if C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix then pcall(C_ChatInfo.RegisterAddonMessagePrefix, PREFIX) end
    C_Timer.After(20, function()
      if on() then prune() end
      C_Timer.NewTicker(60, function() if on() then pcall(toGuild) end end)
    end)
  elseif not waiting and on() then
    waiting = true
    C_Timer.After(6 + math.random() * 6, function() waiting = false; pcall(toGroup) end)
  end
end)
