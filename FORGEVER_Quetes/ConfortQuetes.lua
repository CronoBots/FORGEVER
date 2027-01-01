local ADDON, ns = "FORGEVER", FORGEVER_NS -- (module Quêtes : la table partagée de FORGEVER, Data.lua)

-- Confort : quêtes. Repères sur les barres de nom, étincelles, expérience des quêtes terminées, récompense la plus chère et partage en donjon.
-- Comportements étudiés dans OneForAll (GPL-3), écrits ici pour FORGEVER ; données dans ConfortQuetesData.lua (QuestieDB).
-- Rien n'est pris, rendu ni partagé sans un clic du joueur ; les cadres du jeu ne sont que regardés (hooksecurefunc,
-- HookScript), jamais modifiés.

local function str(v) return ns.isStr(v) and v or nil end
local function num(v) return ns.isNum(v) and v or nil end
-- Oui / non du jeu ; nil quand la réponse est une valeur secrète
local function yes(v)
  if issecretvalue and issecretvalue(v) then return nil end
  return v and true or false
end
local function inCombat() return InCombatLockdown and InCombatLockdown() and true or false end
-- Le journal envoie plusieurs événements d'un coup : fn ne passe qu'une fois, un instant après le premier
local function grouped(delay, fn)
  local waiting = false
  return function()
    if waiting then return end
    waiting = true
    C_Timer.After(delay, function() waiting = false; fn() end)
  end
end


-- Position du repère sur la barre de nom. OneForAll le laisse glisser n'importe où autour de la barre (qol.questMarkAt :
-- { z = "L" / "C" / "R", x, y }, en tailles de repère, depuis le bord gauche de la barre, à travers barre + case du
-- niveau, ou depuis le bord droit de la case ; y depuis le milieu de la barre, vers le haut). Ici : cinq places et un
-- décalage en points, et sa position reprise une fois au plus près.
local MARK_SIZE, MARK_SPAN = 20, 138 -- taille du repère, largeur barre + case du niveau (110 + 28), comme placeMark
local MARK_X, MARK_Y = {}, {}
for d = -50, 50, 10 do
  MARK_X[#MARK_X + 1] = { d, d < 0 and ("← " .. -d) or d > 0 and ("→ " .. d) or "↔ 0" }
  MARK_Y[#MARK_Y + 1] = { -d, d < 0 and ("↑ " .. -d) or d > 0 and ("↓ " .. d) or "↕ 0" }
end
local function nearestOf(list, v)
  local best
  for _, o in ipairs(list) do if not best or math.abs(o[1] - v) < math.abs(best - v) then best = o[1] end end
  return best
end
local function ofaMarkAt(a)
  if type(a) ~= "table" then
    local q = type(OneForAllDB) == "table" and type(OneForAllDB.qol) == "table" and OneForAllDB.qol or nil
    a = q and q.questMarkAt
  end
  if type(a) == "table" and (a.z == "L" or a.z == "C" or a.z == "R") and type(a.x) == "number" and type(a.y) == "number" then return a end
end
-- Sa position → la place d'ici la plus proche et le décalage qui reste (en points, vers la droite et vers le haut). Ses
-- cinq places toutes faites (gauche -0,65 ; au-dessus 0,06 / 0,5 / 0,88 à 1,5 de haut ; droite 0,8) sont les nôtres.
local function fromMarkAt(a)
  local U = MARK_SIZE
  if a.z == "L" then return "left", (a.x + 0.65) * U, a.y * U end
  if a.z == "R" then return "right", (a.x - 0.8) * U, a.y * U end
  local pos = a.x < 0.33 and "topleft" or a.x > 0.67 and "topright" or "top"
  local base = pos == "topleft" and 0.06 or pos == "topright" and 0.88 or 0.5
  return pos, (a.x - base) * MARK_SPAN, (a.y - 1.5) * U
end
ns._QuestMarkFromOfa = fromMarkAt -- (tests)
ns.ConfortDefine("quetes", "Repères", {
  { key = "questDropTip", label = "Objets de quête dans les infobulles", desc = "Sur un monstre : ce qu'il peut te donner pour tes quêtes, ta progression et sa chance. Sur l'objet : la quête qui le demande.", def = false },
  { key = "questGroupTip", label = "Quêtes du groupe sur les monstres", desc = "Au survol d'un monstre : les quêtes qui le demandent, où tu en es, et où en sont les membres du groupe qui ont FORGEVER. Ta progression leur est dite par un message invisible. Hors des donjons.", def = false },
  { key = "questMarks", label = "Repères sur les barres de nom", desc = "Une épée sur un monstre à tuer, un sac sur celui qui porte un objet de quête, avec ta progression. Hors des donjons.",
    def = false, ofa = "questMarks",
    -- (à droite depuis le 01/01/2027, « finalement l'objectif à droite de la barre de vie » ; une place déjà choisie reste)
    more = { { key = "questMarkPos", kind = "choice", def = "right", ofa = "questMarkPos", ofaDef = "right",
      fromOfa = function(v) local a = ofaMarkAt(); if a then return (fromMarkAt(a)) end return v end,
      options = { { "right", "À droite" }, { "left", "À gauche" }, { "top", "Au-dessus" }, { "topleft", "Au-dessus, à gauche" }, { "topright", "Au-dessus, à droite" } } } } },
  -- (le réglage vertical porte la ligne : il se place à droite, l'horizontal juste avant lui)
  { key = "questMarkY", parent = "questMarks", kind = "choice", label = "Décaler le repère", desc = "Depuis la place choisie, en points d'écran.",
    def = 0, options = MARK_Y, ofa = "questMarkAt", fromOfa = function(a) a = ofaMarkAt(a); return a and nearestOf(MARK_Y, select(3, fromMarkAt(a))) or nil end,
    more = { { key = "questMarkX", kind = "choice", def = 0, options = MARK_X, ofa = "questMarkAt",
      fromOfa = function(a) a = ofaMarkAt(a); return a and nearestOf(MARK_X, select(2, fromMarkAt(a))) or nil end } } },
  { key = "questMarkOwn", parent = "questMarks", label = "Seulement mes objectifs", desc = "Sans ceux des autres membres du groupe.", def = false, ofa = "questMarkOwn" },
  { key = "questMarkGlow", parent = "questMarks", label = "Halo autour de la barre de vie", desc = "Une lueur dorée autour des monstres qui comptent pour tes quêtes : tu les repères de loin.", def = true },
  { key = "questMarkSize", parent = "questMarks", kind = "choice", label = "Taille du repère", desc = "L'épée ou le sac, et ta progression à côté.", def = 20,
    options = { { 20, "Normale" }, { 26, "Grande" }, { 32, "Très grande" } } },
  { key = "questSparkles", label = "Étincelles sur les objets de quête", desc = "Ce que tu peux ramasser brille, comme certains PNJ. Relance le jeu pour les voir partout.", def = false, ofa = "questSparkles" },
})
ns.ConfortDefine("quetes", "Récompenses et partage", {
  { key = "questReward", opt = "questReward", label = "Récompenses de quête qui t'améliorent", desc = "Une flèche sur chaque récompense qui t'améliore, aussi dans le journal ; le meilleur choix est annoncé, sinon le plus cher à revendre." },
  { key = "questRewardSay", parent = "questReward", label = "Un mot à l'écran", desc = "Le meilleur choix, et la quête qui donne une amélioration. Coupé : les flèches seules.", def = true },
  { key = "questXP", label = "Expérience des quêtes terminées", desc = "Une zone dorée sur ta barre d'expérience : ce que tu gagnes en les rendant. Passe la souris pour la liste.", def = false, ofa = "questXP" },
  { key = "questXPTracked", parent = "questXP", label = "Seulement les quêtes suivies", desc = "Celles affichées à l'écran.", def = false, ofa = "questXPTracked" },
  { key = "questSellCoin", label = "Récompense la plus chère", desc = "Une pièce d'or sur l'objet au choix qui se revend le mieux, aussi dans le journal de quêtes.", def = false, ofa = "questSellCoin", ofaDef = true },
  { key = "questShare", label = "Partager tes quêtes en donjon", desc = "En entrant, une petite fenêtre montre les quêtes du donjon qu'un membre du groupe n'a pas. Un clic pour partager.", def = false,
    ofa = "questShare.popup", ofaDef = true }, -- (OneForAllDB.questShare.popup, sa fenêtre de partage, allumée tant qu'on ne l'a pas coupée)
  { key = "questShareSync", parent = "questShare", label = "Dire au groupe les quêtes que tu as déjà faites", desc = "Un message invisible aux membres qui ont l'addon : leur fenêtre sait qui les a déjà rendues.", def = false },
})

---------------------------------------------------------------------------
-- Journal de quêtes, relu seulement quand il a changé et que quelqu'un le demande
---------------------------------------------------------------------------
local LOG_KEYS = { "questDropTip", "questMarks", "questXP", "questShare", "questGroupTip" }
local log = { age = 0, dirty = true, doneDirty = true, list = {}, on = {}, complete = {}, done = {} }
local function ask(f, ...)
  if not f then return nil end
  local ok, v = pcall(f, ...)
  if ok then return v end
  return nil
end
local function readLog()
  if not log.dirty then return log end
  log.dirty, log.age = false, log.age + 1
  wipe(log.list); wipe(log.on); wipe(log.complete)
  if not C_QuestLog then return log end
  for i = 1, num(ask(C_QuestLog.GetNumQuestLogEntries)) or 0 do
    local info = ask(C_QuestLog.GetInfo, i)
    local id = type(info) == "table" and not info.isHeader and num(info.questID)
    if id and id > 0 then
      log.list[#log.list + 1] = id
      log.on[id] = str(info.title) or true
      -- « prête à rendre » : aussi les quêtes sans objectif (porter une lettre, aller parler à quelqu'un)
      if yes(ask(C_QuestLog.IsComplete, id)) or yes(ask(C_QuestLog.ReadyForTurnIn, id)) then log.complete[id] = true end
    end
  end
  return log
end
-- Quêtes déjà rendues : une longue liste, relue seulement quand une quête vient d'être rendue
local function readDone()
  if not log.doneDirty then return end
  log.doneDirty = false
  wipe(log.done)
  local list = ask(C_QuestLog and C_QuestLog.GetAllCompletedQuestIDs) or {}
  for _, id in ipairs(list) do log.done[id] = true end
  -- À la connexion, le serveur n'a pas encore tout envoyé : liste vide, relue la fois suivante
  if #list == 0 then log.doneDirty = true end
end
-- (premier inscrit : le journal est marqué « à relire » avant que les aides ci-dessous ne s'en servent)
ns.ConfortEvent(LOG_KEYS, { "QUEST_LOG_UPDATE", "QUEST_TURNED_IN", "QUEST_REMOVED", "PLAYER_LEVEL_UP", "PLAYER_ENTERING_WORLD" }, function(event, id)
  log.dirty = true
  if event == "QUEST_TURNED_IN" or event == "PLAYER_ENTERING_WORLD" then
    log.doneDirty = true
    if event == "QUEST_TURNED_IN" and num(id) then
      -- Le jeu la compte comme rendue un peu plus tard
      log.turned = id
      C_Timer.After(3, function() log.doneDirty = true; if log.turned == id then log.turned = nil end end)
    end
  end
end)
ns.ConfortWhen(LOG_KEYS, function() log.dirty, log.doneDirty = true, true end)

---------------------------------------------------------------------------
-- Données : quêtes et donneurs d'une carte
---------------------------------------------------------------------------
-- Une ligne « clé=nom » dans une longue chaîne ; les noms déjà lus sont gardés
local nameMemo = {}
local function nameIn(list, key)
  if not list then return nil end
  local memo = nameMemo[list]
  if not memo then memo = {}; nameMemo[list] = memo end
  local v = memo[key]
  if v == nil then v = list:match("\n" .. key .. "=([^\n]*)") or false; memo[key] = v end
  return v or nil
end
function ns.KnownQuestName(id) return nameIn(ns.CONFORT_QUEST_NAMES_FR, tonumber(id) or 0) end
local function questName(id)
  local t = log.on[id]
  if type(t) == "string" and t ~= "" and ns.LANG ~= "en" then return t end
  return ns.QuestTitle(id, nameIn(ns.CONFORT_QUEST_NAMES_FR, id))
end
local function giverName(key)
  if key == "0" then return nil end
  return ns.LANG ~= "en" and nameIn(ns.CONFORT_QUEST_GIVERS_FR, key) or nameIn(ns.CONFORT_QUEST_GIVERS, key)
end
-- Nom d'un donneur dans la langue du jeu (pour le cibler) ; nil pour un objet du décor ou un nom inconnu
function ns.QuestGiverClientName(key)
  key = tostring(key or "")
  if key == "" or key == "0" or key:sub(1, 1) == "o" then return nil end
  local known = ns.NpcClientName and ns.NpcClientName(tonumber(key))
  if known then return known end
  local loc = (GetLocale and GetLocale() or "enUS"):sub(1, 2)
  if loc == "fr" then return nameIn(ns.CONFORT_QUEST_GIVERS_FR, key) end
  if loc == "en" then return nameIn(ns.CONFORT_QUEST_GIVERS, key) end
  return nil
end

local function ids(s)
  if not s or s == "" then return nil end
  local t = {}
  for v in s:gmatch("%d+") do t[#t + 1] = tonumber(v) end
  return t
end
local function parseQuest(line)
  local f, n = {}, 0
  for v in (line .. "|"):gmatch("([^|]*)|") do n = n + 1; f[n] = v end
  -- (niveau -1 : la quête suit le tien)
  return { id = tonumber(f[1]), lvl = tonumber(f[2]) or -1, req = tonumber(f[3]) or 0, max = tonumber(f[4]) or 0,
    side = f[5] or "", race = tonumber(f[6]), class = tonumber(f[7]) or 0, one = ids(f[8]), all = ids(f[9]), excl = ids(f[10]), to = tonumber(f[11]) }
end
-- { starts = { { x, y, who, quests } }, ends = { { x, y, who, ids } } }, lu à la première ouverture
local parsed = {}
local function mapData(mapID)
  local d = parsed[mapID]
  if d ~= nil then return d end
  local raw = ns.CONFORT_QUEST_PINS and ns.CONFORT_QUEST_PINS[mapID]
  if not raw then parsed[mapID] = false; return false end
  d = { starts = {}, ends = {} }
  local last
  for line in raw:gmatch("[^\n]+") do
    local c = line:sub(1, 1)
    if c == "!" then
      local x, y, who = line:match("^!([%d.]+),([%d.]+),(o?%d+)$")
      last = { x = tonumber(x), y = tonumber(y), who = who, quests = {} }
      d.starts[#d.starts + 1] = last
    elseif c == "?" then
      local x, y, who, list = line:match("^%?([%d.]+),([%d.]+),(o?%d+),([%d/]+)$")
      last = { x = tonumber(x), y = tonumber(y), who = who, ids = ids(list) }
      d.ends[#d.ends + 1] = last
    elseif last and last.quests then
      last.quests[#last.quests + 1] = parseQuest(line)
    end
  end
  parsed[mapID] = d
  return d
end
-- Conditions d'une seule quête (partage en donjon), sans lire toutes les cartes
local questMemo = {}
local function questInfo(id)
  local q = questMemo[id]
  if q ~= nil then return q or nil end
  for _, raw in pairs(ns.CONFORT_QUEST_PINS or {}) do
    local at = raw:find("\n" .. id .. "|", 1, true)
    if at then q = parseQuest(raw:match("^[^\n]*", at + 1)); break end
  end
  questMemo[id] = q or false
  return q
end

-- Ceux à qui rendre une quête : { { map, x, y, who }, … }, toujours dans le même ordre ; nil si l'on n'en connaît pas.
-- Cherchée dans le texte quand on la demande : seules les quêtes vues sont gardées.
local turnIns = {}
function ns.QuestEnds(id)
  local l = turnIns[id]
  if l ~= nil then return l or nil end
  l = {}
  local s = tostring(id)
  for mapID, raw in pairs(ns.CONFORT_QUEST_PINS or {}) do
    local a, b = raw:find(s, 1, true)
    while a do
      local before, after = raw:byte(a - 1), raw:byte(b + 1)
      if (before == 47 or before == 44) and (after == 47 or after == 10) then -- entre « / » ou « , » et « / » ou la fin de ligne
        local i = a
        while i > 1 and raw:byte(i - 1) ~= 10 do i = i - 1 end
        local x, y, who = raw:match("^%?([%d.]+),([%d.]+),(o?%d+),", i)
        if x then l[#l + 1] = { map = mapID, x = tonumber(x), y = tonumber(y), who = who } end
      end
      a, b = raw:find(s, b + 1, true)
    end
  end
  table.sort(l, function(a, b) if a.map ~= b.map then return a.map < b.map end if a.x ~= b.x then return a.x < b.x end return a.y < b.y end)
  turnIns[id] = l[1] and l or false
  return l[1] and l or nil
end
-- Où rendre une quête : { map, x, y, who = nom du PNJ }, le lieu le plus proche chez un PNJ de ton camp
function ns.QuestTurnIn(id)
  id = tonumber(id)
  local l = id and ns.QuestEnds(id)
  local t = l and ns.BestPlace(l)
  if not t then return nil end
  t.name = giverName(t.who)
  return t
end

-- Jusqu'à quel niveau une quête donne vraiment de l'expérience (elle devient grise après) : règle du jeu
local function greyAt(pl)
  if pl <= 5 then return 0 elseif pl <= 39 then return pl - math.floor(pl / 10) - 5 elseif pl <= 59 then return pl - math.floor(pl / 5) - 1 end
  return 48
end
function ns.QuestXPUntil(level)
  if not (ns.isNum(level) and level > 1) then return nil end
  local to = 1
  while to < 60 and level > greyAt(to + 1) do to = to + 1 end
  return to
end

---------------------------------------------------------------------------
-- Cette quête est-elle pour toi maintenant ?
---------------------------------------------------------------------------
-- Les masques dépassent 32 bits (races de Forever) : calcul sans les opérations binaires du jeu
local function bit(mask, n) return math.floor(mask / 2 ^ (n - 1)) % 2 == 1 end
local me = {}
local function readMe()
  me.level = num(UnitLevel and UnitLevel("player")) or 1
  local f = UnitFactionGroup and UnitFactionGroup("player")
  me.side = f == "Horde" and "H" or f == "Alliance" and "A" or nil
  me.race = ns.RaceBit(num(UnitRace and select(3, UnitRace("player"))))
  me.class = num(UnitClass and select(3, UnitClass("player")))
  local range = num(ask(C_QuestLog and C_QuestLog.GetTrivialRange))
  if not range then range = me.level <= 5 and 5 or me.level <= 39 and math.floor(me.level / 10) + 5 or 8 end
  me.grey = me.level - range -- en dessous : grise
  readDone()
  if log.turned then log.done[log.turned] = true end
end
-- Quêtes des bibliothécaires : le PNJ n'en propose une que si tu portes le livre (les trois quêtes « Ami de la
-- bibliothèque » : n'importe lequel). Sans ce tri, un même PNJ en afficherait des dizaines.
local ANY_BOOK = { [78150] = true, [79536] = true, [82208] = true }
local function bookOK(id)
  local books = ns.CONFORT_QUEST_BOOKS or {}
  if books[id] then return ns.ConfortItemCount(books[id]) > 0 end
  if not ANY_BOOK[id] then return true end
  for _, item in pairs(books) do if ns.ConfortItemCount(item) > 0 then return true end end
  return false
end
local function questLevel(q) return q.lvl > 0 and q.lvl or me.level end
-- Cadeaux d'une offre (« Your Reward has Arrived! », « A Special Gift ») : chaque aubergiste les a, mais le jeu ne les
-- propose qu'aux comptes concernés (QuestieDB, corrections Forever : sortKeys.SPECIAL). Jamais proposées (« Quête n° 60860 »)
local GIFT = { [60860] = true, [60870] = true }
local function available(q, grey)
  if GIFT[q.id] then return false end
  if q.req > me.level or (q.max > 0 and me.level > q.max) or q.lvl > me.level + 10 then return false end
  if questLevel(q) < me.grey and not grey then return false end
  if q.side ~= "" and me.side and q.side ~= me.side then return false end
  if q.race and me.race and not bit(q.race, me.race) then return false end
  if q.class > 0 and me.class and not bit(q.class, me.class) then return false end
  local on, done = log.on, log.done
  if on[q.id] or done[q.id] then return false end
  for _, e in ipairs(q.excl or {}) do if on[e] or done[e] then return false end end
  if q.to and (on[q.to] or done[q.to]) then return false end -- elle ne fait qu'envoyer vers une quête déjà prise
  local shut = ns.QUEST_MISSABLE and ns.QUEST_MISSABLE[q.id] -- (fermée par une autre quête, BossInfoData.lua)
  if shut then for e in shut:gmatch("%d+") do e = tonumber(e); if on[e] or done[e] then return false end end end
  for _, p in ipairs(q.all or {}) do if not done[p] then return false end end
  if q.one then
    local ok = false
    for _, p in ipairs(q.one) do if done[p] then ok = true; break end end
    if not ok then return false end
  end
  return bookOK(q.id)
end

-- Pourquoi une quête n'est pas pour toi maintenant : « level » (niveau), « before » (une autre d'abord), « never » (autre
-- camp, race ou classe, ou remplacée par une quête déjà prise ou faite)
-- Quête qui ne se prend plus : une autre l'a remplacée (l'une ou l'autre, faite ou prise), elle menait à une quête déjà
-- prise, ou une quête qui la ferme est faite (BossInfoData.lua, QuestieDB) ; rend la quête en cause, nil sinon.
-- q : la quête de la base, ou son seul numéro
local function missedBy(q)
  local id = type(q) == "table" and q.id or tonumber(q)
  if type(q) == "table" then
    for _, e in ipairs(q.excl or {}) do if log.on[e] or log.done[e] then return e end end
    if q.to and (log.on[q.to] or log.done[q.to]) then return q.to end
  end
  local m = id and ns.QUEST_MISSABLE and ns.QUEST_MISSABLE[id]
  if m then for e in m:gmatch("%d+") do e = tonumber(e); if log.on[e] or log.done[e] then return e end end end
  return nil
end
local function whyNot(q)
  if GIFT[q.id] then return "never" end
  if (q.side ~= "" and me.side and q.side ~= me.side) or (q.race and me.race and not bit(q.race, me.race)) or (q.class > 0 and me.class and not bit(q.class, me.class)) then return "never" end
  local by = missedBy(q)
  if by then return "never", by end -- (2e réponse : la quête qui l'a fermée)
  if q.max > 0 and me.level > q.max then return "never" end
  if q.req > me.level or q.lvl > me.level + 10 then return "level" end
  return "before"
end
-- Pour la vue « Quêtes » d'un donjon (Preparation.lua), même si les aides de cette page sont coupées
ns._QuestLib = { log = log, mapData = mapData, questInfo = questInfo, available = available, whyNot = whyNot, missedBy = missedBy, questName = questName, giverName = giverName,
  refresh = function() log.dirty, log.doneDirty = true, true; readLog(); readMe() end,
  readLog = function() log.dirty = true; return readLog() end } -- (journal seul)

-- Numéro du PNJ d'après son identifiant ; en instance, le jeu le cache (valeur secrète) : rien
local function creature(guid)
  guid = str(guid)
  local kind, id = (guid or ""):match("^(%a+)%-%d+%-%d+%-%d+%-%d+%-(%d+)")
  return (kind == "Creature" or kind == "Vehicle") and tonumber(id) or nil
end

---------------------------------------------------------------------------
-- Repères sur les barres de nom
---------------------------------------------------------------------------
local marks = setmetatable({}, { __mode = "k" }) -- [barre] = repère (rien n'est écrit sur les cadres du jeu)
local kinds, carriers = {}, {} -- texte d'objectif → à tuer ; monstre → { { quête, objet } }
local function plainText(t) return (t:lower():gsub("[%d%p%s]", "")) end
-- Ce que disent les quêtes du journal : objectifs à tuer ou à ramasser, monstres qui portent un objet demandé
local objAge
local function readObjectives()
  readLog()
  if objAge == log.age then return end
  objAge = log.age
  wipe(kinds); wipe(carriers)
  local drops = ns.CONFORT_QUEST_DROPS or {}
  for _, id in ipairs(log.list) do
    if not log.complete[id] then
      for _, o in ipairs(ask(C_QuestLog.GetQuestObjectives, id) or {}) do
        if str(o.text) and o.type then kinds[plainText(o.text)] = o.type == "monster" end
      end
      for item, list in (drops[id] or ""):gmatch("(%d+):([%d,%-]+)") do
        item = tonumber(item)
        for a, b in (list .. ","):gmatch("(%d+)%-?(%d*),") do
          a, b = tonumber(a), tonumber(b) or tonumber(a)
          for npc = a, b do carriers[npc] = carriers[npc] or {}; table.insert(carriers[npc], { id, item }) end
        end
      end
    end
  end
end
-- L'infobulle du jeu ne cite pas les objets à ramasser sur un monstre : la base dit qui les porte, le journal où tu en es
-- (« 3/8 » et le nom de l'objet ; rien si l'objectif est fini)
local function itemProgress(quest, item)
  local name = str(ask(C_Item and C_Item.GetItemNameByID, item))
  for _, o in ipairs(ask(C_QuestLog.GetQuestObjectives, quest) or {}) do
    local text = str(o.text)
    if o.type == "item" and not o.finished and text and (not name or text:find(name, 1, true)) then
      return (num(o.numFulfilled) or 0) .. "/" .. (num(o.numRequired) or 0), name or text:match("^%d+/%d+%s+(.+)$") or text:match("^(.-)%s*:%s*%d+/%d+") or text
    end
  end
end
local dropChance, chanceText -- (plus bas)
local function carried(unit)
  local id = creature(ns.SafeGUID(unit))
  for _, c in ipairs(id and carriers[id] or {}) do
    local n = itemProgress(c[1], c[2])
    if n then
      -- Sa chance de le donner, sous ta progression (« 3/8 », puis « ≈ 25 % » en plus petit)
      local p = dropChance and dropChance(c[2], id)
      return false, n, p and chanceText(p) or nil, c[2]
    end
  end
  return nil
end

-- Chance qu'un monstre donne un objet de quête (ConfortButinQuetesData.lua), en pour cent
function dropChance(item, npc)
  for p, list in ((ns.CONFORT_DROP_CHANCES or {})[item] or ""):gmatch("([%d.]+):([%d,%-]+)") do
    for a, b in (list .. ","):gmatch("(%d+)%-?(%d*),") do
      a, b = tonumber(a), tonumber(b) or tonumber(a)
      if npc >= a and npc <= b then return tonumber(p) end
    end
  end
end
function chanceText(p)
  local t = p >= 1 and string.format("%d", p) or string.format("%.1f", p)
  if p >= 100 then return ns.FrEn("toujours", "always") end
  return "≈ " .. (ns.LANG == "en" and t .. "%" or t:gsub("%.", ",") .. " %")
end
-- Sur un monstre : les objets de tes quêtes qu'il peut donner. Le jeu cite déjà cet objectif : seule la chance s'ajoute à
-- sa ligne.
-- (force : demandé par les quêtes du groupe, QuetesGroupe.lua, même si cette aide est coupée)
local function dropTip(tip, data, force)
  if not (force or ns:ConfortOn("questDropTip")) or not tip or not tip.AddLine then return end
  local guid = type(data) == "table" and str(data.guid)
  if not guid and tip.GetUnit then
    local ok, _, unit = pcall(tip.GetUnit, tip)
    guid = ok and ns.SafeGUID(unit) or nil
  end
  local npc = creature(guid)
  if not npc then return end
  readObjectives()
  local shown, title = 0, nil
  for _, c in ipairs(carriers[npc] or {}) do
    local n, name = itemProgress(c[1], c[2])
    if n and shown < 4 then
      local p = dropChance(c[2], npc)
      p = p and chanceText(p)
      local there
      local base = ask(tip.GetName, tip)
      for i = 2, str(base) and num(ask(tip.NumLines, tip)) or 0 do
        local line = _G[base .. "TextLeft" .. i]
        local text = line and str(ask(line.GetText, line))
        if text and text:find(name, 1, true) and text:find(n, 1, true) then
          there = true
          if p and not text:find("≈", 1, true) then ns.SetShownText(line, text .. " · " .. p) end
          break
        end
      end
      if not there then
        if title ~= c[1] then tip:AddLine(str(log.on[c[1]]) or ns.FrEn("Quête", "Quest"), 1, 0.82, 0); title = c[1] end
        tip:AddLine("  " .. name .. ns.FrEn(" : ", ": ") .. n .. (p and " · " .. p or ""), 1, 1, 1)
      end
      shown = shown + 1
    end
  end
  if shown > 0 and tip.Show then tip:Show() end
end
ns._ConfortDropTip = dropTip -- (tests, et QuetesGroupe.lua)
ns._QuestLib.creature = creature
local dropHooked = false
ns.ConfortWhen("questDropTip", function(on)
  if not on or dropHooked then return end
  if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType and Enum.TooltipDataType.Unit then
    dropHooked = true
    TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Unit, function(tip, data)
      local ok, err = pcall(dropTip, tip, data)
      if not ok and ns.LogError then pcall(ns.LogError, ns, err) end
    end)
  end
end)
-- Sur l'objet : la quête de ton journal qui le demande (Tooltip.lua appelle ces lignes)
table.insert(ns.TOOLTIP_EXTRA, function(tip, id, _, head)
  local quests = ns:ConfortOn("questDropTip") and (ns.QUEST_ITEMS or {})[id]
  if not quests then return end
  readLog()
  for q in quests:gmatch("%d+") do
    q = tonumber(q)
    if log.on[q] then
      head()
      local n = itemProgress(q, id)
      tip:AddDoubleLine(ns.FrEn("Pour ta quête", "For your quest"), (str(log.on[q]) or "?") .. " · " .. (n or ns.FrEn("terminé", "done")), 1, 1, 1, 1, 0.82, 0)
      return
    end
  end
end)
ns._QuestDropChance, ns._QuestChanceText = function(...) return dropChance(...) end, function(...) return chanceText(...) end -- (QuetesCibles.lua)
-- Premier objectif pas encore fini de cette unité : à tuer (vrai ou faux), « 3/8 »
local function objective(unit)
  local data = ask(C_TooltipInfo and C_TooltipInfo.GetUnit, unit)
  local T = Enum and Enum.TooltipDataLineType
  if type(data) ~= "table" or type(data.lines) ~= "table" or not T then return carried(unit) end
  local own, mine, meName = ns:Confort("questMarkOwn"), true, str((UnitName("player")))
  for _, line in ipairs(data.lines) do
    local text, kind = str(line.leftText), num(line.type)
    -- En groupe, les objectifs des autres viennent sous leur nom
    if kind and kind == T.QuestTitle then mine = true
    elseif kind and kind == T.QuestPlayer then mine = text ~= nil and text == meName
    elseif kind and kind == T.QuestObjective and text and (mine or not own) then
      local have, need = text:match("(%d+)%s*/%s*(%d+)")
      have, need = tonumber(have), tonumber(need)
      if have and need and have < need then
        local kill = kinds[plainText(text)]
        if kill == nil then local low = text:lower(); kill = low:find("slain", 1, true) or low:find("killed", 1, true) or low:find("tué", 1, true) or false end
        return kill and true or false, have .. "/" .. need
      end
    end
  end
  return carried(unit)
end

local HALO = 10 -- épaisseur du halo autour de la barre de vie
local function markFor(plate)
  local m = marks[plate]
  if m then return m end
  m = CreateFrame("Frame", nil, plate)
  m:SetSize(20, 20)
  -- Halo autour de la barre de vie (cadre à nous : rien n'est écrit sur celle du jeu). Huit morceaux posés DEHORS,
  -- quatre bords et quatre coins taillés dans la même tache de lumière : rien ne passe sur la barre elle-même
  -- (26/12/2026, « luminosité bizarre dessus » : la tache entière, ajoutée sur la barre, la teintait en orange).
  m.glow = CreateFrame("Frame", nil, plate)
  m.glow.parts = {}
  local G, a, b = HALO, 0.496, 0.504
  local function part(l, r, t, bt, p1, rel1, x1, y1, p2, rel2, x2, y2)
    local t1 = m.glow:CreateTexture(nil, "BACKGROUND")
    t1:SetTexture("Interface\\AddOns\\FORGEVER\\Media\\glow"); t1:SetTexCoord(l, r, t, bt); t1:SetBlendMode("ADD")
    t1:SetPoint(p1, m.glow, rel1, x1, y1); t1:SetPoint(p2, m.glow, rel2, x2, y2)
    m.glow.parts[#m.glow.parts + 1] = t1
  end
  part(a, b, 0, 0.5, "TOPLEFT", "TOPLEFT", G, 0, "BOTTOMRIGHT", "TOPRIGHT", -G, -G)          -- haut
  part(a, b, 0.5, 1, "TOPLEFT", "BOTTOMLEFT", G, G, "BOTTOMRIGHT", "BOTTOMRIGHT", -G, 0)     -- bas
  part(0, 0.5, a, b, "TOPLEFT", "TOPLEFT", 0, -G, "BOTTOMRIGHT", "BOTTOMLEFT", G, G)         -- gauche
  part(0.5, 1, a, b, "TOPLEFT", "TOPRIGHT", -G, -G, "BOTTOMRIGHT", "BOTTOMRIGHT", 0, G)      -- droite
  part(0, 0.5, 0, 0.5, "TOPLEFT", "TOPLEFT", 0, 0, "BOTTOMRIGHT", "TOPLEFT", G, -G)          -- coins
  part(0.5, 1, 0, 0.5, "TOPLEFT", "TOPRIGHT", -G, 0, "BOTTOMRIGHT", "TOPRIGHT", 0, -G)
  part(0, 0.5, 0.5, 1, "TOPLEFT", "BOTTOMLEFT", 0, G, "BOTTOMRIGHT", "BOTTOMLEFT", G, 0)
  part(0.5, 1, 0.5, 1, "TOPLEFT", "BOTTOMRIGHT", -G, G, "BOTTOMRIGHT", "BOTTOMRIGHT", 0, 0)
  function m.glow.tint(r, g, bl, al) for _, t1 in ipairs(m.glow.parts) do t1:SetVertexColor(r, g, bl, al) end end
  m.glow:Hide()
  m.icon = m:CreateTexture(nil, "OVERLAY"); m.icon:SetAllPoints()
  -- (liseré sombre autour de l'image d'un objet, pour qu'elle se détache du décor)
  m.edge = m:CreateTexture(nil, "ARTWORK"); m.edge:SetPoint("TOPLEFT", -1, 1); m.edge:SetPoint("BOTTOMRIGHT", 1, -1); m.edge:SetColorTexture(0, 0, 0, 0.9); m.edge:Hide()
  m.text = ns.TrFS(m:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"))
  local font = m.text:GetFont()
  if str(font) then m.text:SetFont(font, 11, "OUTLINE") end
  -- Sa chance de donner l'objet : sous la progression, plus petite et plus douce
  m.chance = ns.TrFS(m:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"))
  m.chance:SetTextColor(0.82, 0.82, 0.78)
  marks[plate] = m
  return m
end
-- À côté de la barre de vie de Blizzard ; si un autre addon la cache, à côté de la barre entière. Le jeu refuse parfois
-- de donner une taille ou d'accrocher un cadre (barres protégées) : chaque demande est protégée.
local function placeMark(plate, m, chance)
  local uf = type(plate.UnitFrame) == "table" and plate.UnitFrame or nil
  local bar = uf and yes(ask(uf.IsShown, uf)) and type(uf.HealthBarsContainer) == "table" and uf.HealthBarsContainer or plate
  local pos = ns:Confort("questMarkPos")
  local level = num(ask(plate.GetFrameLevel, plate))
  if level then m:SetFrameLevel(math.min(9000, level + 30)) end
  -- La case du niveau tient à droite de la barre de vie
  local opt = type(NamePlateSetupOptions) == "table" and num(NamePlateSetupOptions.playerLevelDiffWidth)
  local levelW = bar ~= plate and (opt or 28) or 0
  -- (à droite : après le halo quand il est allumé, pour que l'image ne soit pas posée dessus)
  local gap = bar ~= plate and levelW + (ns:ConfortOn("questMarkGlow") and HALO + 4 or 8) or 4
  -- Décalage choisi (vers la droite, vers le haut)
  local dx, dy = num(ns:Confort("questMarkX")) or 0, num(ns:Confort("questMarkY")) or 0
  local wide = math.max(num(ask(m.text.GetStringWidth, m.text)) or 0, chance and num(ask(m.chance.GetStringWidth, m.chance)) or 0)
  local half = wide > 0 and math.floor((wide + 2) / 2 + 0.5) or 0
  local function anchor(to)
    m:ClearAllPoints()
    if pos == "left" then return pcall(m.SetPoint, m, "RIGHT", to, "LEFT", -4 + dx, dy)
    -- (au-dessus : l'image et son texte centrés ensemble sur la barre)
    elseif pos == "top" then return pcall(m.SetPoint, m, "BOTTOM", to, "TOP", dx - half, 18 + dy)
    elseif pos == "topleft" then return pcall(m.SetPoint, m, "BOTTOMLEFT", to, "TOPLEFT", dx, 18 + dy)
    elseif pos == "topright" then return pcall(m.SetPoint, m, "BOTTOMRIGHT", to, "TOPRIGHT", (to == bar and levelW or 0) + dx, 18 + dy) end
    return pcall(m.SetPoint, m, "LEFT", to, "RIGHT", (to == bar and gap or 4) + dx, dy)
  end
  if not anchor(bar) and bar ~= plate then anchor(plate) end
  -- Taille choisie ; le halo déborde un peu de la barre de vie
  local size = num(ns:Confort("questMarkSize")) or 20
  m:SetSize(size, size)
  local font = m.text:GetFont()
  if str(font) then
    m.text:SetFont(font, math.floor(size * 0.55 + 0.5), "OUTLINE")
    m.chance:SetFont(font, math.max(8, math.floor(size * 0.45 + 0.5)), "OUTLINE")
  end
  -- Le halo entoure la barre de vie et la case du niveau, sans les recouvrir
  m.glow:ClearAllPoints()
  m.glowOk = pcall(m.glow.SetPoint, m.glow, "TOPLEFT", bar, "TOPLEFT", -HALO, HALO) and pcall(m.glow.SetPoint, m.glow, "BOTTOMRIGHT", bar, "BOTTOMRIGHT", HALO + (levelW > 0 and levelW + 2 or 0), -HALO)
  if not m.glowOk then m.glow:Hide() end
  if level then m.glow:SetFrameLevel(math.max(0, level)) end
  -- La progression à côté du dessin ; avec une chance, les deux lignes se partagent sa hauteur
  local up = chance and size * 0.24 or 0
  m.text:ClearAllPoints(); m.chance:ClearAllPoints()
  if pos == "left" then
    m.text:SetPoint("RIGHT", m, "LEFT", -2, up); m.chance:SetPoint("TOPRIGHT", m.text, "BOTTOMRIGHT", 0, -1)
  else
    m.text:SetPoint("LEFT", m, "RIGHT", 2, up); m.chance:SetPoint("TOPLEFT", m.text, "BOTTOMLEFT", 0, -1)
  end
end
local function drawMark(unit)
  local plate = ask(C_NamePlate and C_NamePlate.GetNamePlateForUnit, unit)
  if type(plate) ~= "table" then return end
  local kill, progress, chance, item
  -- En instance, le jeu cache ces informations : aucun repère, plutôt qu'un repère deviné
  if ns:ConfortOn("questMarks") and not (IsInInstance and IsInInstance()) then kill, progress, chance, item = objective(unit) end
  if kill == nil then
    if marks[plate] then marks[plate]:Hide(); marks[plate].glow:Hide() end
    return
  end
  local m = markFor(plate)
  -- (les textes d'abord : la place au-dessus se centre sur leur largeur)
  m.text:SetText(progress); m.chance:SetText(chance or "")
  placeMark(plate, m, chance)
  -- L'objet que ce monstre porte pour ta quête : son image à lui, nette, plutôt que le sac du curseur agrandi
  -- (26/12/2026, « encore moyen de mieux faire »). Sinon le dessin du jeu : l'épée ou le sac.
  local art = item and ask(C_Item and C_Item.GetItemIconByID, item)
  m.itemId = art ~= nil and (num(art) or str(art)) and item or false
  m.edge:SetShown(m.itemId ~= false)
  local atlas = kill and "Crosshair_Attack_32" or "Crosshair_pickup_32"
  if m.itemId then m.icon:SetTexture(art); m.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  else
    m.icon:SetTexCoord(0, 1, 0, 1)
    if C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(atlas) then m.icon:SetAtlas(atlas)
    else m.icon:SetTexture(kill and "Interface\\Cursor\\Attack" or "Interface\\Cursor\\Pickup") end
  end
  m.kill = kill
  m.text:SetText(progress)
  m.text:SetTextColor(1, 0.82, 0)
  m.chance:SetText(chance or ""); m.chance:SetShown(chance ~= nil)
  m:Show()
  if ns:ConfortOn("questMarkGlow") and m.glowOk then
    -- (dorée pour tous, l'or des quêtes : le vert jurait avec le contour de la cible, 26/12/2026)
    m.glow.tint(1, 0.78, 0.1, 0.8)
    m.glow:Show()
  else m.glow:Hide() end
end
local function drawMarks()
  if ns:ConfortOn("questMarks") then readObjectives() end
  for _, m in pairs(marks) do m:Hide(); m.glow:Hide() end
  for _, plate in ipairs(ask(C_NamePlate and C_NamePlate.GetNamePlates) or {}) do
    local unit = str(plate.namePlateUnitToken) or (type(plate.UnitFrame) == "table" and str(plate.UnitFrame.unit)) or str(plate.unitToken)
    if unit and ns:ConfortOn("questMarks") then drawMark(unit) end
  end
end
ns._ConfortMarks = marks -- (tests)
local marksSoon = grouped(0.3, drawMarks)
ns.ConfortEvent("questMarks", "NAME_PLATE_UNIT_ADDED", function(_, unit) if str(unit) then drawMark(unit) end end)
ns.ConfortEvent("questMarks", "NAME_PLATE_UNIT_REMOVED", function(_, unit)
  local plate = str(unit) and ask(C_NamePlate and C_NamePlate.GetNamePlateForUnit, unit)
  if plate and marks[plate] then marks[plate]:Hide(); marks[plate].glow:Hide() end
end)
ns.ConfortEvent("questMarks", { "QUEST_LOG_UPDATE", "PLAYER_ENTERING_WORLD" }, marksSoon)
ns.ConfortWhen({ "questMarks", "questMarkPos", "questMarkX", "questMarkY", "questMarkOwn", "questMarkGlow", "questMarkSize" }, function()
  -- (la position a toujours une valeur : seule l'option compte)
  if ns:ConfortOn("questMarks") or next(marks) then drawMarks() end
end)

---------------------------------------------------------------------------
-- Étincelles : réglage du jeu, remis comme avant quand l'option est coupée
---------------------------------------------------------------------------
local SPARK = "outlineModeShowLootEffectWhenDisabled"
local function sparkle()
  local db = ns.db
  if not db or ns.ConfortGetCVar(SPARK) == nil then return end
  if ns:ConfortOn("questSparkles") then
    local cur = ns.ConfortGetCVar(SPARK)
    if db.confortSpark == nil then db.confortSpark = cur end
    if cur ~= "1" then ns.ConfortSetCVar(SPARK, "1") end
  elseif db.confortSpark ~= nil then
    ns.ConfortSetCVar(SPARK, db.confortSpark)
    db.confortSpark = nil
  end
end
local function sparkleCalm() ns.ConfortCalm("questSparkles", sparkle) end
ns.ConfortWhen("questSparkles", sparkleCalm)
-- Les préréglages graphiques du jeu remettent ce réglage à zéro
ns.ConfortEvent("questSparkles", "CVAR_UPDATE", function(_, name)
  name = (str(name) or ""):lower()
  if name == SPARK:lower() or name == "graphicsquality" or name == "raidgraphicsquality" then
    if ns.ConfortGetCVar(SPARK) ~= "1" then C_Timer.After(0.5, sparkleCalm) end
  end
end)

---------------------------------------------------------------------------
-- Expérience des quêtes terminées, sur la barre d'expérience
---------------------------------------------------------------------------
local xp = { hooked = setmetatable({}, { __mode = "k" }), list = {}, total = 0 }
local function watched(id) return ask(C_QuestLog and C_QuestLog.GetQuestWatchType, id) ~= nil end
local function readXP()
  readLog(); wipe(xp.list); xp.total = 0
  local tracked = ns:ConfortOn("questXPTracked")
  for _, id in ipairs(log.list) do
    if log.complete[id] and (not tracked or watched(id)) then
      local n = num(ask(GetQuestLogRewardXP, id)) or 0
      if n > 0 then xp.list[#xp.list + 1] = { id, n }; xp.total = xp.total + n end
    end
  end
  table.sort(xp.list, function(a, b) if a[2] ~= b[2] then return a[2] > b[2] end return a[1] < b[1] end)
end
-- La barre d'expérience affichée : elle change d'emplacement quand une réputation est suivie
local function xpBar()
  for _, box in ipairs({ MainStatusTrackingBarContainer or false, SecondaryStatusTrackingBarContainer or false }) do
    for _, b in pairs(box and type(box.bars) == "table" and box:IsShown() and box.bars or {}) do
      if type(b) == "table" and type(b.ExhaustionTick) == "table" and type(b.StatusBar) == "table" and b:IsShown() then return b end
    end
  end
end
local function xpTip()
  if not ns:ConfortOn("questXP") or xp.total <= 0 or not GameTooltip:IsShown() then return end
  local max = num(UnitXPMax and UnitXPMax("player")) or 0
  ns.TrAdd(GameTooltip, " ")
  ns.TrAdd(GameTooltip, string.format("Quêtes à rendre : +%d d'expérience%s", xp.total, max > 0 and string.format(" (%d %%)", math.floor(xp.total / max * 100 + 0.5)) or ""), 1, 0.82, 0)
  for i, q in ipairs(xp.list) do
    if i > 8 then ns.TrAdd(GameTooltip, "et d'autres", 0.6, 0.6, 0.6); break end
    GameTooltip:AddDoubleLine(questName(q[1]), "+" .. q[2], 0.9, 0.9, 0.9, 0.9, 0.9, 0.9)
  end
  GameTooltip:Show()
end
local function drawXP()
  if xp.zone then xp.zone:Hide() end
  if not ns:ConfortOn("questXP") then return end
  local bar = xpBar()
  if not bar then return end
  readXP()
  local cur, max = num(UnitXP and UnitXP("player")), num(UnitXPMax and UnitXPMax("player"))
  local fill, width = bar.StatusBar:GetStatusBarTexture(), num(bar.StatusBar:GetWidth())
  if xp.total <= 0 or not (cur and max and max > cur and fill and width) then return end
  if not xp.zone then
    xp.zone = CreateFrame("Frame", nil, bar.StatusBar)
    xp.tex = xp.zone:CreateTexture(nil, "ARTWORK"); xp.tex:SetAllPoints(); xp.tex:SetColorTexture(1, 0.82, 0.1, 0.5)
  end
  xp.zone:SetParent(bar.StatusBar)
  -- Accrochée à la partie remplie : la zone suit la barre quand elle avance
  xp.zone:ClearAllPoints()
  xp.zone:SetPoint("TOPLEFT", fill, "TOPRIGHT"); xp.zone:SetPoint("BOTTOMLEFT", fill, "BOTTOMRIGHT")
  xp.zone:SetWidth(math.max(1, width * math.min(xp.total, max - cur) / max))
  xp.zone:Show()
  if not xp.hooked[bar] and bar.HookScript then
    xp.hooked[bar] = true
    -- Un instant après : l'infobulle du jeu est déjà remplie
    bar:HookScript("OnEnter", function() if ns:ConfortOn("questXP") then C_Timer.After(0, xpTip) end end)
  end
end
ns._ConfortXP = xp -- (tests)
local xpSoon = grouped(0.4, drawXP)
ns.ConfortEvent("questXP", { "QUEST_LOG_UPDATE", "PLAYER_XP_UPDATE", "PLAYER_LEVEL_UP", "QUEST_WATCH_LIST_CHANGED", "PLAYER_ENTERING_WORLD" }, xpSoon)
ns.ConfortWhen({ "questXP", "questXPTracked" }, function(on)
  if on and not xp.manager and StatusTrackingBarManager and StatusTrackingBarManager.UpdateBarsShown then
    xp.manager = true
    hooksecurefunc(StatusTrackingBarManager, "UpdateBarsShown", function() if ns:ConfortOn("questXP") then xpSoon() end end)
  end
  drawXP()
end)

---------------------------------------------------------------------------
-- Pièce d'or sur la récompense au choix qui se revend le plus cher
---------------------------------------------------------------------------
local coins = setmetatable({}, { __mode = "k" })
local function hideCoins() for _, t in pairs(coins) do t:Hide() end end
local function choicePrice(i)
  local inLog = QuestInfoFrame and QuestInfoFrame.questLog
  local link = str(ask(inLog and GetQuestLogItemLink or GetQuestItemLink, "choice", i))
  if not link then return nil end
  local ok, _, _, count
  if inLog then ok, _, _, count = pcall(GetQuestLogChoiceInfo or function() end, i)
  else ok, _, _, count = pcall(GetQuestItemInfo or function() end, "choice", i) end
  local info = (C_Item and C_Item.GetItemInfo) or GetItemInfo
  local price = num((select(12, pcall(info, link))))
  return price and price * math.max(1, ok and num(count) or 1)
end
local function drawCoins(again)
  hideCoins()
  if not ns:ConfortOn("questSellCoin") then return end
  for _, f in ipairs({ QuestInfoRewardsFrame or false, MapQuestInfoRewardsFrame or false }) do
    local best, bestPrice, n, missing = nil, 0, 0, false
    if f and f:IsVisible() then
      for _, b in ipairs(type(f.RewardButtons) == "table" and f.RewardButtons or {}) do
        if b.type == "choice" and b.objectType == "item" and b:IsShown() then
          n = n + 1
          local p = choicePrice(b:GetID())
          if not p then missing = true elseif p > bestPrice then best, bestPrice = b, p end
        end
      end
    end
    if missing then
      -- Objets pas encore connus du client : un seul nouvel essai, rien au hasard entre-temps
      if not again then C_Timer.After(0.6, function() drawCoins(true) end) end
    elseif best and n > 1 and not (best.WFOArrow and best.WFOArrow:IsShown()) then
      -- (la flèche de FORGEVER est déjà sur cet objet : un seul signe suffit)
      local t = coins[best]
      if not t then
        t = best:CreateTexture(nil, "OVERLAY", nil, 6)
        t:SetTexture("Interface\\MoneyFrame\\UI-GoldIcon"); t:SetSize(14, 14)
        t:SetPoint("TOPRIGHT", best.Icon or best, "TOPRIGHT", 3, 3)
        coins[best] = t
      end
      t:Show()
    end
  end
end
ns._ConfortCoins = coins -- (tests)
local coinHook = false
ns.ConfortWhen("questSellCoin", function(on)
  if on and not coinHook and type(QuestInfo_Display) == "function" then
    coinHook = true
    -- Un instant après l'affichage : la flèche « récompense conseillée » est déjà posée
    local soon = grouped(0.1, drawCoins)
    hooksecurefunc("QuestInfo_Display", function() if ns:ConfortOn("questSellCoin") then hideCoins(); soon() end end)
  end
  drawCoins()
end)

---------------------------------------------------------------------------
-- Partager les quêtes du donjon avec le groupe
---------------------------------------------------------------------------
local share = { rows = {}, list = {}, blocked = {}, replies = {} }
local ROWS, ROW_H = 6, 44
-- Réponses du jeu à un partage, lues dans ses propres phrases (elles marchent dans toutes les langues)
local REPLIES = {
  { "ERR_QUEST_PUSH_ALREADY_DONE_S", "déjà faite", true }, { "ERR_QUEST_PUSH_INVALID_S", "ne peut pas la prendre", true },
  { "ERR_QUEST_PUSH_ACCEPTED_S", "acceptée", true }, { "ERR_QUEST_PUSH_ONQUEST_S", "l'a déjà", true },
  { "ERR_QUEST_PUSH_DECLINED_S", "refusée" }, { "ERR_QUEST_PUSH_LOG_FULL_S", "journal plein" },
  { "ERR_QUEST_PUSH_TOO_FAR_S", "trop loin" }, { "ERR_QUEST_PUSH_BUSY_S", "occupé" }, { "ERR_QUEST_PUSH_DEAD_S", "est mort" },
}
-- Donjon où tu es, s'il a des quêtes dans la base (mêmes noms que la fenêtre du donjon)
local function dungeonHere()
  if not IsInInstance then return nil end
  local inside, kind = IsInInstance()
  if not inside or (kind ~= nil and kind ~= "party") then return nil end
  local zone, name = str(GetRealZoneText and GetRealZoneText()), str((ask(GetInstanceInfo)))
  for id, info in pairs(ns.INSTANCE_INFO or {}) do
    local zn = (ns.INST_QUESTS or {})[id] and ((ns.RawZoneName and str(ns.RawZoneName(id))) or str(info[4]))
    if zn and zn ~= "" and (zn == zone or zn == name or info[4] == name or (name and name:find(zn, 1, true) == 1)) then return id end
  end
end
local function members()
  local out = {}
  if IsInRaid and IsInRaid() then return out end
  for i = 1, num(ask(GetNumSubgroupMembers)) or 0 do
    local unit = "party" .. i
    local first, last = UnitName(unit)
    first, last = str(first), str(last)
    -- Deuxième valeur : le nom de famille sur Forever
    if first and yes(ask(UnitIsConnected, unit)) ~= false then out[#out + 1] = { unit = unit, first = first, name = (last and last ~= "") and first .. " " .. last or first } end
  end
  return out
end
-- Ce membre peut-il encore la prendre, d'après ce que le jeu en dit ? Une valeur secrète n'exclut personne, sauf pour
-- « il a déjà la quête » : sans réponse, on ne propose rien.
local function canTake(m, q)
  if share.blocked[q.id] and share.blocked[q.id][m.name] then return false end
  if yes(ask(C_QuestLog.IsUnitOnQuest, m.unit, q.id)) ~= false then return false end
  local level = num(UnitLevel(m.unit))
  if level and level > 0 and level < q.req then return false end
  local side = str(UnitFactionGroup and UnitFactionGroup(m.unit))
  if side and q.side ~= "" and (side == "Horde" and "H" or side == "Alliance" and "A" or q.side) ~= q.side then return false end
  local class, race = num(UnitClass and select(3, UnitClass(m.unit))), ns.RaceBit(num(UnitRace and select(3, UnitRace(m.unit))))
  if class and q.class > 0 and not bit(q.class, class) then return false end
  return not (race and q.race and not bit(q.race, race))
end
-- Quêtes du donjon déjà faites, dites au groupe par message d'addon invisible (« 1~D~zone~id.id… ») : les membres
-- qui ont l'addon savent qui les a déjà rendues, ce que le jeu ne dit pas. Un envoi par donjon et par composition du
-- groupe, au plus une fois par minute.
local SYNC = "WFOQ"
local function groupChannel()
  if not (IsInGroup and IsInGroup()) or (IsInRaid and IsInRaid()) then return nil end
  if LE_PARTY_CATEGORY_INSTANCE and IsInGroup(LE_PARTY_CATEGORY_INSTANCE) then return "INSTANCE_CHAT" end
  return "PARTY"
end
local function sayDone(zone, size)
  local ch = groupChannel()
  if not ns:ConfortOn("questShareSync") then return end
  if not (zone and ch and C_ChatInfo and C_ChatInfo.SendAddonMessage and ns.INST_QUESTS and ns.INST_QUESTS[zone]) then return end
  local now = GetTime and GetTime() or 0
  local sig = zone .. ":" .. (size or 0)
  if share.saidSig == sig and now - (share.saidAt or -999) < 60 then return end
  share.saidSig, share.saidAt = sig, now
  local done = {}
  for _, raw in ipairs(ns.INST_QUESTS[zone]) do
    local id = tonumber(raw:match("^(%d+)|"))
    if id and yes(ask(C_QuestLog.IsQuestFlaggedCompleted, id)) then done[#done + 1] = id end
  end
  -- 255 caractères par message : 30 quêtes au plus par envoi
  local i = 1
  repeat
    local part = {}
    for k = i, math.min(i + 29, #done) do part[#part + 1] = done[k] end
    pcall(C_ChatInfo.SendAddonMessage, SYNC, "1~D~" .. zone .. "~" .. table.concat(part, "."), ch)
    i = i + 30
  until i > #done
end
ns._ConfortShareSay = sayDone -- (tests)
ns._QuestLib.members, ns._QuestLib.groupChannel, ns._QuestLib.SYNC = members, groupChannel, SYNC -- (QuetesGroupe.lua)
local function heardDone(text, sender)
  local zone, list = text:match("^1~D~(%d+)~([%d%.]*)$")
  zone = tonumber(zone)
  local who = str(sender) and sender:gsub("%-.*$", "")
  if not (zone and who) or who == str((UnitName("player"))) then return end
  for _, m in ipairs(members()) do
    if m.first == who or m.name == who then
      for id in list:gmatch("%d+") do
        id = tonumber(id)
        share.blocked[id] = share.blocked[id] or {}; share.blocked[id][m.name] = true
        share.replies[id] = share.replies[id] or {}; share.replies[id][m.name] = "déjà faite"
      end
      return true
    end
  end
end
ns._ConfortShareHeard = heardDone -- (tests)
if C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix then pcall(C_ChatInfo.RegisterAddonMessagePrefix, SYNC) end

-- (/wfo partage hors d'un donjon : toutes les quêtes de ton journal que le jeu te laisse partager)
local ALL = "all"
local function scanShare()
  wipe(share.list)
  -- Donjon où tu es, ou celui choisi sur la page Donjons (« Partager au groupe », n'importe où en groupe)
  local zone = share.force or dungeonHere()
  if zone ~= share.zone then
    share.zone, share.closed, share.shown = zone, nil, nil
    wipe(share.blocked); wipe(share.replies); share.pushed = {}
  end
  if not zone then return share.list end
  local group = members()
  if #group == 0 then return share.list end
  sayDone(zone, #group)
  readLog()
  local function consider(id, req, side)
    if id and log.on[id] and yes(ask(C_QuestLog.IsPushableQuest, id)) then
      local full = questInfo(id)
      local q = { id = id, req = tonumber(req) or 0, side = side or "", class = full and full.class or 0, race = full and full.race, who = {} }
      for _, m in ipairs(group) do if canTake(m, q) then q.who[#q.who + 1] = m end end
      if #q.who > 0 then share.list[#share.list + 1] = q end
    end
  end
  if zone == ALL then
    for _, id in ipairs(log.list) do
      local full = questInfo(id)
      consider(id, full and full.req, full and full.side)
    end
    return share.list
  end
  for _, raw in ipairs(ns.INST_QUESTS[zone] or {}) do
    local id, _, req, side = raw:match("^(%d+)|([^|]*)|([^|]*)|([^|]*)|")
    -- (quête de classe d'une autre classe : pas pour toi)
    if not ns._QuestForClass or ns._QuestForClass(raw:match("|([A-Z][A-Z,]*)$")) then consider(tonumber(id), req, side) end
  end
  return share.list
end
ns._ConfortShareScan = scanShare -- (tests)

local function pushQuest(q)
  if not q or not QuestLogPushQuest then return end
  -- Le jeu n'accepte un partage que pendant un clic du joueur, hors combat, une quête à la fois
  if inCombat() then ns.Notice("Le partage de quêtes se fait hors combat.") return end
  ask(C_QuestLog.SetSelectedQuest, q.id)
  share.last, share.lastAt = q.id, GetTime and GetTime() or 0
  share.pushed = share.pushed or {}
  share.pushed[q.id] = true
  QuestLogPushQuest()
  return true
end
-- « Tout partager » : le jeu n'accepte qu'un partage par clic ; chaque clic partage la suivante de la liste
function ns.ShareNextQuest()
  share.pushed = share.pushed or {}
  local left = {}
  for _, q in ipairs(share.list) do if not share.pushed[q.id] then left[#left + 1] = q end end
  if #left == 0 then
    share.pushed = {}
    ns.Notice(ns.FrEn("Toutes les quêtes ont été proposées au groupe.", "All quests were offered to the group."))
    return
  end
  if pushQuest(left[1]) then
    local n = #left - 1
    ns.Notice(n > 0 and string.format(ns.FrEn("Partagée : %s. Clique encore pour la suivante (%d).", "Shared: %s. Click again for the next one (%d)."), questName(left[1].id), n)
      or string.format(ns.FrEn("Partagée : %s.", "Shared: %s."), questName(left[1].id)))
  end
end

local drawShare
local function shareWindow()
  if share.win then return share.win end
  local T = ns.Theme
  local function fs(parent, kind, size)
    local f = ns.TrFS(parent:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"))
    T.font(f, kind, size); f:SetJustifyH("LEFT"); f:SetWordWrap(false)
    return f
  end
  local f = CreateFrame("Frame", "FORGEVERPartageQuetes", UIParent)
  f:SetSize(380, 100); f:SetFrameStrata("MEDIUM"); f:SetClampedToScreen(true)
  f:EnableMouse(true); f:SetMovable(true); f:RegisterForDrag("LeftButton")
  f:SetScript("OnDragStart", f.StartMoving)
  f:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    local p, _, rp, x, y = self:GetPoint(1)
    ns.db.confortShareWin = { p, rp, x, y }
  end)
  local pos = ns.db.confortShareWin
  if type(pos) == "table" and pos[1] then f:SetPoint(pos[1], UIParent, pos[2] or pos[1], pos[3] or 0, pos[4] or 0) else f:SetPoint("TOP", 0, -150) end
  T.shadow(f)
  f.box = T.box(f, "BACKGROUND", 8)
  f.title = fs(f, "bold", 14); f.title:SetPoint("TOPLEFT", 14, -12); f.title:SetText("Quêtes à partager")
  f.sub = fs(f, "regular", 11); f.sub:SetPoint("TOPLEFT", 14, -32); f.sub:SetPoint("RIGHT", -14, 0)
  local x = CreateFrame("Button", nil, f); x:SetSize(24, 24); x:SetPoint("TOPRIGHT", -8, -8)
  x.t = fs(x, "medium", 15); x.t:SetPoint("CENTER"); x.t:SetText("×")
  x:SetScript("OnClick", function() share.closed = true; share.force = nil; f:Hide() end)
  x:SetScript("OnEnter", function(self) GameTooltip:SetOwner(self, "ANCHOR_TOP"); ns.TrTip(GameTooltip, "Fermer jusqu'au prochain donjon"); GameTooltip:Show() end)
  x:SetScript("OnLeave", function() GameTooltip:Hide() end)
  f.close = x
  local all = CreateFrame("Button", nil, f); all:SetSize(110, 22); all:SetPoint("TOPRIGHT", -38, -9)
  all.box = T.box(all, "BACKGROUND", 6)
  all.t = fs(all, "medium", 12); all.t:SetPoint("CENTER"); all.t:SetJustifyH("CENTER"); all.t:SetText("Tout partager")
  all:SetScript("OnClick", function() ns.ShareNextQuest() end)
  all:SetScript("OnEnter", function(self)
    self.box:SetColors(T.skin().hover, T.accent())
    GameTooltip:SetOwner(self, "ANCHOR_TOP"); ns.TrTip(GameTooltip, "Une quête par clic : le jeu n'en accepte pas plus"); GameTooltip:Show()
  end)
  all:SetScript("OnLeave", function(self) self.box:SetColors(T.skin().header, T.skin().border); GameTooltip:Hide() end)
  f.all = all
  for i = 1, ROWS do
    local r = CreateFrame("Frame", nil, f); r:SetSize(352, ROW_H - 4); r:SetPoint("TOPLEFT", 14, -54 - (i - 1) * ROW_H)
    r.name = fs(r, "medium", 12); r.name:SetPoint("TOPLEFT", 0, -4); r.name:SetPoint("RIGHT", -100, 0)
    r.who = fs(r, "regular", 11); r.who:SetPoint("TOPLEFT", 0, -21); r.who:SetPoint("RIGHT", -100, 0)
    local b = CreateFrame("Button", nil, r); b:SetSize(92, 24); b:SetPoint("RIGHT", 0, 0)
    b.box = T.box(b, "BACKGROUND", 6)
    b.t = fs(b, "medium", 12); b.t:SetPoint("CENTER"); b.t:SetJustifyH("CENTER"); b.t:SetText("Partager")
    b:SetScript("OnClick", function(self) pushQuest(self.q) end)
    b:SetScript("OnEnter", function(self) self.box:SetColors(T.skin().hover, T.accent()) end)
    b:SetScript("OnLeave", function(self) self.box:SetColors(T.skin().header, T.skin().border) end)
    r.button = b
    share.rows[i] = r
  end
  f:Hide()
  share.win = f
  return f
end
function drawShare()
  local f, T = shareWindow(), ns.Theme
  local s, a = T.skin(), T.accent()
  f.box:SetColors(s.bg, s.border)
  f.title:SetTextColor(a[1], a[2], a[3]); f.sub:SetTextColor(s.muted[1], s.muted[2], s.muted[3]); f.close.t:SetTextColor(s.muted[1], s.muted[2], s.muted[3])
  f.sub:SetText("Des membres de ton groupe peuvent encore les prendre.")
  f.all.box:SetColors(s.header, s.border); f.all.t:SetTextColor(a[1], a[2], a[3]); f.all:SetShown(#share.list > 1)
  local n = math.min(ROWS, #share.list)
  for i, r in ipairs(share.rows) do
    local q = share.list[i]
    if i <= n then
      local names = {}
      for _, m in ipairs(q.who) do
        local said = share.replies[q.id] and share.replies[q.id][m.name]
        names[#names + 1] = m.name .. (said and " (" .. ns.Tr(said) .. ")" or "")
      end
      ns.SetShownText(r.name, questName(q.id)); r.name:SetTextColor(s.text[1], s.text[2], s.text[3])
      ns.SetShownText(r.who, table.concat(names, ", ")); r.who:SetTextColor(s.muted[1], s.muted[2], s.muted[3])
      r.button.q = q
      r.button.box:SetColors(s.header, s.border); r.button.t:SetTextColor(a[1], a[2], a[3])
      r:Show()
    else r.button.q = nil; r:Hide() end
  end
  f:SetHeight(54 + n * ROW_H + 10)
  f:Show()
end
local function checkShare()
  if not ns:ConfortOn("questShare") then
    if share.win then share.win:Hide() end
    return
  end
  local list = scanShare()
  if #list == 0 then
    if share.win then share.win:Hide() end
  elseif share.win and share.win:IsShown() then drawShare()
  elseif not share.closed and not share.shown then
    -- S'ouvre seule une fois par visite, et jamais au milieu d'un combat
    if inCombat() then ns.ConfortCalm("questShare", checkShare) return end
    share.shown = true
    drawShare()
  end
end
ns._ConfortShare = share -- (tests)
local shareSoon = grouped(1.5, checkShare)
-- Depuis la page Donjons : les quêtes de ce donjon à partager, n'importe où en groupe (en ville, à l'entrée). Sans donjon
-- (/wfo partage) : celui où tu es, sinon toutes les quêtes de ton journal. Le partage reste celui du jeu, un clic par quête.
function ns.OpenQuestShare(zone)
  if not (IsInGroup and IsInGroup()) or (IsInRaid and IsInRaid()) then ns.Notice("Le partage de quêtes se fait en groupe, hors raid.") return end
  if zone == nil and not dungeonHere() then zone = ALL end
  share.force, share.closed = zone, nil
  log.dirty = true -- (relu maintenant : les aides qui le suivent sont peut-être coupées)
  local list = scanShare()
  if #list == 0 then
    share.force = nil
    ns.Notice(zone == ALL and "Personne dans ton groupe ne peut prendre tes quêtes." or "Personne dans ton groupe ne peut prendre tes quêtes de ce donjon.")
    return
  end
  share.shown = true
  drawShare()
end
ns.ConfortEvent("questShare", "CHAT_MSG_ADDON", function(_, prefix, text, _, sender)
  if prefix == SYNC and str(text) and heardDone(text, sender) then shareSoon() end
end)
ns.ConfortEvent("questShare", { "PLAYER_ENTERING_WORLD", "ZONE_CHANGED_NEW_AREA", "QUEST_LOG_UPDATE", "UNIT_QUEST_LOG_CHANGED", "GROUP_ROSTER_UPDATE" }, function(event)
  if share.force and event ~= "ZONE_CHANGED_NEW_AREA" and event ~= "PLAYER_ENTERING_WORLD" then shareSoon() return end
  share.force = nil
  if not (IsInInstance and IsInInstance()) then
    share.zone, share.closed, share.shown = nil, nil, nil
    if share.win then share.win:Hide() end
    return
  end
  if event == "GROUP_ROSTER_UPDATE" then
    -- Un nouveau venu : la fenêtre peut s'ouvrir à nouveau
    local n = num(ask(GetNumSubgroupMembers)) or 0
    if n > (share.size or 0) then share.closed, share.shown = nil, nil end
    share.size = n
  end
  shareSoon()
end)
-- « %s » ou « %1$s » devient le nom du joueur
local function replyPattern(key)
  local s = str(_G[key])
  if not s then return nil end
  s = s:gsub("%%%d?%$?s", "\1"):gsub("[%(%)%.%%%+%-%*%?%[%]%^%$]", "%%%0"):gsub("\1", "(.-)", 1):gsub("\1", ".-")
  return "^" .. s .. "$"
end
ns.ConfortEvent("questShare", "CHAT_MSG_SYSTEM", function(_, text)
  if not share.last or (GetTime and GetTime() or 0) - share.lastAt > 60 then return end
  text = str(text)
  if not text then return end
  for _, r in ipairs(REPLIES) do
    if r.pat == nil then r.pat = replyPattern(r[1]) or false end
    local who = r.pat and text:match(r.pat)
    if who then
      who = who:gsub("%-.*$", "")
      for _, m in ipairs(members()) do
        if m.name == who or m.first == who then
          local id = share.last
          share.replies[id] = share.replies[id] or {}; share.replies[id][m.name] = r[2]
          if r[3] then share.blocked[id] = share.blocked[id] or {}; share.blocked[id][m.name] = true end
          shareSoon()
          return
        end
      end
    end
  end
end)
ns.ConfortWhen("questShare", function(on) if on then shareSoon() else checkShare() end end)
