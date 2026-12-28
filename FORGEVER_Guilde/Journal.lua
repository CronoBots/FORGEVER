-- FORGEVER — Guilde : le journal (27/12/2026, tableau de bord de guilde : « Journal de la guilde »). Une vue de
-- l'accueil de la guilde (choix « Voir ») : ce qui s'est passé, et les heures où la guilde est en ligne.
-- D'où viennent les nouvelles :
--   * le journal de guilde du jeu (GetNumGuildEvents, GetGuildEventInfo) : arrivées, départs, renvois, promotions,
--     avec qui l'a fait et quand. Demandé au jeu à l'ouverture de la page ;
--   * ce que ton addon voit pendant que tu joues, gardé dans ta sauvegarde : les niveaux maximum atteints, les
--     boss vaincus par un groupe de la guilde, le record de membres en ligne. Sans journal du jeu, la liste de guilde
--     comparée d'une fois sur l'autre donne aussi les arrivées, départs et changements de rang ;
--   * la présence en ligne, relevée toutes les dix minutes : la moyenne par tranche de trois heures et par jour.
-- Rien n'est envoyé ni écrit dans la discussion. Module Guilde décoché : rien n'est relevé.
--   ns.GuildJournal(limite)  → les nouvelles, la plus récente d'abord : { t, k, a, b, x, c, first, n }
--   ns.GuildJournalText(e)   → sa phrase, et la précision dessous
--   ns.GuildActivity()       → { slots = { { from, to, avg } × 8 }, days = { { wday, avg } × 7 }, max, samples, peak }
local ADDON, ns = "FORGEVER", FORGEVER_NS -- (module Guilde : la table partagée de FORGEVER, Data.lua)
ns.DeferModule("guild", function()
if not ns.HubEnv then return end
if setfenv then setfenv(1, ns.HubEnv) end
local GUILD_TABS = ns._GuildTabs
if not GUILD_TABS then return end

local FrEn = ns.FrEn
local KEEP, SHOWN = 400, 60        -- nouvelles gardées dans la sauvegarde, lignes montrées
local SAMPLE_EVERY = 600           -- secondes entre deux relevés de présence
local DIFF_EVERY = 20              -- secondes entre deux comparaisons de la liste
local function maxLevel() return (GetMaxPlayerLevel and GetMaxPlayerLevel()) or 60 end
local function now() return (time and time()) or 0 end
local function store()
  local d = ns:GuildDB()
  if not d then return nil end
  d.journal = type(d.journal) == "table" and d.journal or {}
  d.activity = type(d.activity) == "table" and d.activity or {}
  return d
end
local function add(d, e)
  e.t = e.t or now()
  table.insert(d.journal, e)
  while #d.journal > KEEP do table.remove(d.journal, 1) end
end

---------------------------------------------------------------------------
-- Ce que l'addon relève
---------------------------------------------------------------------------
-- La liste de guilde comparée à la dernière vue : seulement quand le jeu a donné tous les membres. Un quart de la
-- guilde qui « disparaît » d'un coup est d'abord pris pour une liste incomplète : cru à la troisième lecture de suite.
local lastDiff, lastSample, doubt = -1e9, -1e9, 0
function ns._GuildJournalDiff(force)
  local d = store()
  if not d then return false end
  local t = GetTime and GetTime() or 0
  if not force and t - lastDiff < DIFF_EVERY then return false end
  lastDiff = t
  local roster = ns:GuildRoster()
  if not (ns.GuildRosterComplete() and next(roster)) then return false end
  local snap, top = d.snap, maxLevel()
  local total, online, fresh = 0, 0, {}
  for name, r in pairs(roster) do
    total = total + 1
    if r.online then online = online + 1 end
    fresh[name] = { l = tonumber(r.level) or 0, r = tonumber(r.rankIndex) or 99, c = r.class, n = r.rank }
  end
  if type(snap) == "table" then
    local gone, had = {}, 0
    for name in pairs(snap) do had = had + 1; if not fresh[name] then gone[#gone + 1] = name end end
    -- (trois membres ou plus d'un coup, et plus du quart de la guilde : cru seulement à la troisième lecture de suite)
    if #gone >= 3 and #gone > had / 4 then
      doubt = doubt + 1
      if doubt < 3 then return false end
    end
    doubt = 0
    for _, name in ipairs(gone) do add(d, { k = "left", a = name, c = snap[name].c, own = true }) end
    for name, f in pairs(fresh) do
      local o = snap[name]
      if not o then add(d, { k = "join", a = name, c = f.c, own = true })
      else
        if o.l < top and f.l >= top then add(d, { k = "ding", a = name, c = f.c, x = f.l }) end
        if f.r < o.r then add(d, { k = "up", a = name, c = f.c, x = f.n, own = true })
        elseif f.r > o.r and o.r ~= 99 then add(d, { k = "down", a = name, c = f.c, x = f.n, own = true }) end
      end
    end
  end
  d.snap = fresh
  -- Présence en ligne : un relevé toutes les dix minutes, rangé par heure de la semaine
  if force == "sample" or t - lastSample >= SAMPLE_EVERY then
    lastSample = t
    local w = date and date("*t", now())
    if type(w) == "table" and ns.isNum(w.wday) and ns.isNum(w.hour) then
      local k = (w.wday - 1) * 24 + w.hour
      local a = d.activity[k]
      if type(a) ~= "table" then a = { n = 0, s = 0 }; d.activity[k] = a end
      a.n, a.s = a.n + 1, a.s + online
    end
    -- Le record : noté dès qu'il est battu (le tout premier relevé le pose sans l'annoncer)
    local p = d.peak
    if type(p) ~= "table" then d.peak = { n = online, t = now() }
    elseif online > (tonumber(p.n) or 0) then
      d.peak = { n = online, t = now() }
      -- (une seule ligne de record dans le journal : la nouvelle remplace l'ancienne)
      if online >= 5 then
        for i = #d.journal, 1, -1 do if d.journal[i].k == "record" then table.remove(d.journal, i) end end
        add(d, { k = "record", x = online })
      end
    end
  end
  return true
end

-- Boss de raid vaincu : compté pour la guilde quand au moins la moitié du raid en est (les boss de donjon à cinq
-- noieraient le journal). Les présents sont gardés (qui était là : la page des présences s'en sert).
function ns._GuildJournalKill(id, name, size)
  local d = store()
  if not (d and ns.isStr(name) and name ~= "") then return false end
  local roster = ns:GuildRoster()
  local inRaid = IsInRaid and IsInRaid()
  local n = (GetNumGroupMembers and GetNumGroupMembers()) or 0
  local who, group = {}, 0
  local function see(unit)
    local ok, exists = pcall(UnitExists, unit)
    if not (ok and exists) then return end
    group = group + 1
    -- (Forever : UnitName rend le prénom puis le nom ; la liste de guilde garde « Prénom Nom- »)
    local okN, first, sur = pcall(UnitName, unit)
    if not (okN and ns.isStr(first)) then return end
    local full = ns.GuildFullName((ns.isStr(sur) and sur ~= "") and (first .. " " .. sur) or first)
    if full and roster[full] then who[#who + 1] = full
    elseif roster[first] then who[#who + 1] = first end
  end
  if not inRaid then return false end
  for i = 1, math.max(n, 1) do see("raid" .. i) end
  if group < 2 or #who * 2 < group then return false end
  table.sort(who)
  local first = true
  for _, e in ipairs(d.journal) do if e.k == "kill" and e.id == id then first = false break end end
  add(d, { k = "kill", id = id, a = name, n = #who, of = group, first = first or nil, who = who, zone = GetRealZoneText and GetRealZoneText() or nil })
  return true
end

---------------------------------------------------------------------------
-- Le journal du jeu
---------------------------------------------------------------------------
local GAME = { join = "join", quit = "left", remove = "kick", promote = "up", demote = "down" }
local function gameLog()
  local out = {}
  if not (GetNumGuildEvents and GetGuildEventInfo) then return out, false end
  local okN, n = pcall(GetNumGuildEvents)
  n = okN and ns.isNum(n) and n or 0
  local t0 = now()
  for i = 1, math.min(n, 200) do
    local ok, kind, p1, p2, rank, y, m, d, h = pcall(GetGuildEventInfo, i)
    local k = ok and ns.isStr(kind) and GAME[kind]
    if k then
      local function v(x) return ns.isNum(x) and x or 0 end
      local ago = ((v(y) * 365 + v(m) * 30 + v(d)) * 24 + v(h)) * 3600
      -- (promotion, renvoi : p1 l'a fait, p2 le subit ; arrivée, départ : p1 seul)
      local a, b = p1, nil
      if k == "up" or k == "down" or k == "kick" then a, b = p2, p1 end
      if ns.isStr(a) and a ~= "" then out[#out + 1] = { t = t0 - ago, k = k, a = a, b = ns.isStr(b) and b ~= "" and b or nil, x = ns.isStr(rank) and rank ~= "" and rank or nil, game = true } end
    end
  end
  return out, n > 0
end
-- Demande son journal au jeu (réponse : GUILD_EVENT_LOG_UPDATE) ; une fois toutes les 30 s au plus
local asked = -1e9
function ns._GuildJournalAsk()
  local t = GetTime and GetTime() or 0
  if t - asked < 30 then return false end
  asked = t
  if QueryGuildEventLog then pcall(QueryGuildEventLog) return true end
  return false
end

function ns.GuildJournal(limit)
  local d = store()
  local out = {}
  if not d then return out end
  local game, has = gameLog()
  for _, e in ipairs(game) do out[#out + 1] = e end
  -- (ce que la liste comparée a vu : seulement sans le journal du jeu, qui le dit mieux — par qui, et quand)
  for _, e in ipairs(d.journal) do if not (e.own and has) then out[#out + 1] = e end end
  local classOf = {}
  for name, r in pairs(ns:GuildRoster()) do classOf[name] = r.class; classOf[ns.ShortName(name)] = classOf[ns.ShortName(name)] or r.class end
  local rank = {}
  for i, e in ipairs(out) do e.c = e.c or classOf[e.a or ""]; rank[e] = i end
  table.sort(out, function(x, y) if x.t ~= y.t then return x.t > y.t end return rank[x] < rank[y] end)
  for i = #out, (limit or SHOWN) + 1, -1 do out[i] = nil end
  return out, has
end

-- « à l'instant », « il y a 3 h », « il y a 2 j », puis la date
local function ago(t)
  local s = math.max(0, now() - (t or 0))
  if s < 3600 then return s < 300 and FrEn("à l'instant", "just now") or string.format(FrEn("il y a %d min", "%d min ago"), math.floor(s / 60)) end
  if s < 86400 then return string.format(FrEn("il y a %d h", "%d h ago"), math.floor(s / 3600)) end
  if s < 30 * 86400 then return string.format(FrEn("il y a %d j", "%d d ago"), math.floor(s / 86400)) end
  return date and date("%d/%m/%Y", t) or ""
end
ns._JournalAgo = ago

local LOOK = {
  join = { "Interface\\Icons\\Achievement_GuildPerk_EverybodysFriend", { 0.45, 1, 0.5 } },
  left = { "Interface\\Icons\\Ability_Rogue_Sprint", { 0.7, 0.7, 0.74 } },
  kick = { "Interface\\Icons\\Ability_Rogue_Sprint", { 1, 0.45, 0.4 } },
  up = { "Interface\\Icons\\Spell_ChargePositive", { 1, 0.82, 0.3 } },
  down = { "Interface\\Icons\\Spell_ChargeNegative", { 0.7, 0.7, 0.74 } },
  ding = { "Interface\\Icons\\Spell_Holy_SurgeOfLight", { 1, 0.82, 0.3 } },
  kill = { "Interface\\Icons\\INV_Misc_Head_Dragon_01", { 1, 0.6, 0.25 } },
  record = { "Interface\\Icons\\Achievement_GuildPerk_MassResurrection", { 0.5, 0.8, 1 } },
}
function ns.GuildJournalText(e)
  local who = ns.ShortName(e.a or "")
  local by = e.b and ns.ShortName(e.b) or nil
  local k = e.k
  if k == "join" then return string.format(FrEn("%s a rejoint la guilde", "%s joined the guild"), who)
  elseif k == "left" then return string.format(FrEn("%s a quitté la guilde", "%s left the guild"), who)
  elseif k == "kick" then return string.format(FrEn("%s a été renvoyé", "%s was removed"), who), by and string.format(FrEn("par %s", "by %s"), by) or nil
  elseif k == "up" then
    return string.format(FrEn("%s est promu", "%s was promoted"), who) .. (e.x and (" : " .. e.x) or ""), by and string.format(FrEn("par %s", "by %s"), by) or nil
  elseif k == "down" then
    return string.format(FrEn("%s est rétrogradé", "%s was demoted"), who) .. (e.x and (" : " .. e.x) or ""), by and string.format(FrEn("par %s", "by %s"), by) or nil
  elseif k == "ding" then return string.format(FrEn("%s a atteint le niveau %d", "%s reached level %d"), who, tonumber(e.x) or maxLevel())
  elseif k == "kill" then
    local sub = string.format(FrEn("%d de la guilde sur %d", "%d from the guild out of %d"), e.n or 0, e.of or 0) .. (ns.isStr(e.zone) and e.zone ~= "" and (" · " .. e.zone) or "")
    return string.format(e.first and FrEn("Première victoire : %s", "First kill: %s") or FrEn("%s vaincu", "%s defeated"), e.a or "?"), sub
  elseif k == "record" then return string.format(FrEn("Record : %d membres en ligne", "Record: %d members online"), tonumber(e.x) or 0) end
  return who
end

---------------------------------------------------------------------------
-- Présence en ligne
---------------------------------------------------------------------------
function ns.GuildActivity()
  local d = store()
  local A = { slots = {}, days = {}, max = 0, samples = 0, peak = d and type(d.peak) == "table" and d.peak or nil }
  local act = d and d.activity or {}
  local function avg(pick)
    local n, s = 0, 0
    for k, a in pairs(act) do
      if type(a) == "table" and ns.isNum(k) and pick(math.floor(k / 24) + 1, k % 24) then n, s = n + (tonumber(a.n) or 0), s + (tonumber(a.s) or 0) end
    end
    return n > 0 and s / n or nil, n
  end
  for i = 0, 7 do
    local v, n = avg(function(_, h) return h >= i * 3 and h < i * 3 + 3 end)
    A.slots[i + 1] = { from = i * 3, to = i * 3 + 3, avg = v, n = n }
    A.samples = A.samples + n
    if v and v > A.max then A.max = v end
  end
  -- (lundi d'abord : date("*t").wday compte 1 = dimanche)
  for _, wd in ipairs({ 2, 3, 4, 5, 6, 7, 1 }) do
    local v, n = avg(function(day) return day == wd end)
    A.days[#A.days + 1] = { wday = wd, avg = v, n = n }
  end
  return A
end

---------------------------------------------------------------------------
-- La page
---------------------------------------------------------------------------
local DAY = { { "dimanche", "Sunday" }, { "lundi", "Monday" }, { "mardi", "Tuesday" }, { "mercredi", "Wednesday" }, { "jeudi", "Thursday" }, { "vendredi", "Friday" }, { "samedi", "Saturday" } }
GUILD_TABS.journal = function()
  ns._GuildJournalAsk()
  ns._GuildJournalDiff()
  local news, has = ns.GuildJournal(SHOWN)
  local A = ns.GuildActivity()
  local roster = ns:GuildRoster()
  local list = {}
  hub.pageSub:SetText(FrEn("Ce qui s'est passé dans la guilde, et les heures où elle est en ligne. Rien n'est envoyé d'ici.",
    "What happened in the guild, and the hours it is online. Nothing is sent from here."))

  -- 1. Quand la guilde est en ligne
  list[#list + 1] = { header = FrEn("Quand la guilde est en ligne", "When the guild is online") }
  if A.samples < 6 then
    list[#list + 1] = { title = FrEn("Encore trop peu de relevés", "Not enough readings yet"), quality = 1, icon = "Interface\\Icons\\INV_Misc_PocketWatch_01",
      sub = FrEn("Ton addon note la présence toutes les dix minutes pendant que tu joues : reviens dans quelques jours.",
        "Your addon notes who is online every ten minutes while you play: come back in a few days.") }
  else
    local best
    for _, s in ipairs(A.slots) do if s.avg and (not best or s.avg > best.avg) then best = s end end
    for _, s in ipairs(A.slots) do
      list[#list + 1] = { key = "jr:slot:" .. s.from, rawTitle = true, title = string.format(FrEn("%d h à %d h", "%d:00 to %d:00"), s.from, s.to), quality = 1,
        icon = "Interface\\Icons\\INV_Misc_PocketWatch_01",
        sub = s == best and ("|cff40ff40" .. FrEn("Le meilleur moment", "The best time") .. "|r") or (not s.avg and FrEn("Pas encore relevé", "No reading yet") or nil),
        right = s.avg and string.format("%.1f", s.avg) or "–", right2 = s.avg and FrEn("en ligne en moyenne", "online on average") or nil,
        pct = s.avg and A.max > 0 and s.avg / A.max * 100 or 0 }
    end
    local bestDay
    for _, x in ipairs(A.days) do if x.avg and (not bestDay or x.avg > bestDay.avg) then bestDay = x end end
    if bestDay then
      list[#list + 1] = { key = "jr:day", rawTitle = true, title = string.format(FrEn("Le jour le plus actif : %s", "Busiest day: %s"), FrEn(DAY[bestDay.wday][1], DAY[bestDay.wday][2])),
        quality = 2, icon = "Interface\\Icons\\INV_Misc_Note_01", right = string.format("%.1f", bestDay.avg), right2 = FrEn("en ligne en moyenne", "online on average"),
        sub = A.peak and string.format(FrEn("Record : %d en ligne", "Record: %d online"), tonumber(A.peak.n) or 0) or nil }
    end
    list[#list + 1] = { title = FrEn("D'après ce que ton addon a vu pendant que tu jouais", "From what your addon saw while you were playing"), quality = 0,
      icon = "Interface\\Icons\\INV_Misc_QuestionMark", sub = string.format(FrEn("%d relevés", "%d readings"), A.samples) }
  end

  -- 2. Les nouvelles
  list[#list + 1] = { header = FrEn("Dernières nouvelles", "Latest news"), count = #news }
  if #news == 0 then
    list[#list + 1] = { title = FrEn("Rien pour l'instant", "Nothing yet"), quality = 1, icon = "Interface\\Icons\\INV_Misc_Note_02",
      sub = FrEn("Arrivées, départs, promotions, niveaux atteints et boss vaincus s'écriront ici.", "Arrivals, departures, promotions, levels reached and bosses defeated will be written here.") }
  end
  for i, e in ipairs(news) do
    local look = LOOK[e.k] or LOOK.join
    local title, sub = ns.GuildJournalText(e)
    local member = e.k ~= "kill" and e.k ~= "record" and e.a or nil
    local full = member and (roster[member] and member or (roster[ns.GuildFullName(member) or ""] and ns.GuildFullName(member))) or nil
    list[#list + 1] = { key = "jr:" .. i, rawTitle = true, title = title, titleColor = (e.k == "ding" or e.k == "join") and e.c and classColor(e.c) or nil,
      icon = (member and e.c and classIcon(e.c)) or look[1], quality = 1, sub = sub, right = ago(e.t), color = look[2],
      onClick = full and function() ns._GuildOpenSheet(full) end or nil, tip = full and "Clic : sa fiche" or nil }
  end
  if not has and #news > 0 then
    list[#list + 1] = { title = FrEn("Le journal du jeu n'est pas encore lu", "The game's log is not read yet"), quality = 0, icon = "Interface\\Icons\\INV_Misc_QuestionMark",
      sub = FrEn("En attendant, ce sont les changements que ton addon a vus d'une connexion à l'autre.", "Meanwhile, these are the changes your addon saw from one login to the next.") }
  end
  return list
end

---------------------------------------------------------------------------
-- Écoute
---------------------------------------------------------------------------
local ev = CreateFrame("Frame")
for _, e in ipairs({ "GUILD_ROSTER_UPDATE", "GUILD_EVENT_LOG_UPDATE", "ENCOUNTER_END" }) do pcall(ev.RegisterEvent, ev, e) end
ev:SetScript("OnEvent", function(_, event, a, b, _, d, e)
  if not ns.db then return end
  local ok, err
  if event == "ENCOUNTER_END" then
    if e == 1 or e == true then ok, err = pcall(ns._GuildJournalKill, a, b, d) end
  elseif event == "GUILD_EVENT_LOG_UPDATE" then
    if hub and hub.page == "guild" and hub.gtab == "journal" and ns.RefreshHubSoon then ok, err = pcall(ns.RefreshHubSoon, ns, "guild") end
  else ok, err = pcall(ns._GuildJournalDiff) end
  if ok == false and ns.LogError then pcall(ns.LogError, ns, err) end
end)
ns._GuildJournalFrame = ev -- (tests)
end)
