local ADDON, ns = "FORGEVER", FORGEVER_NS -- (module JcJ : la table partagée de FORGEVER, Data.lua)

-- Champs de bataille notés (sorti de Pvp.lua le 18/12/2026, module FORGEVER_JcJ). Rangs et partage : Pvp.lua.
do -- (variables à part : rien ne se mêle au reste du fichier)
local isHonor = ns.IsHonorName -- (Commun.lua)
-- Champs de bataille (demandé le 18/12/2026) : chaque partie est notée (durée, victoire, honneur et points de rang
-- gagnés) pour savoir lequel rapporte le plus à l'heure. Option « Noter chaque champ de bataille » (Réglages ›
-- Donjons), éteinte au départ. Lecture seule : rien n'est cliqué ni écrit à ta place, aucun message.
-- Honneur : la monnaie du jeu, sinon l'honneur du jour (GetPVPSessionStats) ; points de rang : faction n° 2800
-- (ns:PvPProgression). Vainqueur : GetBattlefieldWinner (0 = Horde, 1 = Alliance).

local function num(v) return type(v) == "number" and v or nil end
-- (Lua 5.1 du jeu : ni table.pack ni table.unpack)
local function after(ok, ...) if not ok then return nil end return ... end
local function call(f, ...)
  if type(f) ~= "function" then return nil end
  return after(pcall(f, ...))
end

-- Points de rang d'une partie, hors vallée d'Alterac (aucun). Relevés le 30/12/2026 sur vingt parties notées par l'addon :
-- victoire 100, et 150 pendant l'appel aux armes ; défaite pendant l'appel 35 ; défaite hors appel : jamais vue, donc
-- pas de chiffre. (Le guide JcJ Wowhead du 16/12/2026 donnait 150 et 35 pour toutes les parties : vrai pendant l'appel
-- seulement.) Tes propres parties passent avant ces chiffres : ns.BGGamePoints.
local PTS_KNOWN = { w = 100, wc = 150, lc = 35 }
local function ptsKey(won, call) return (won and "w" or "l") .. (call and "c" or "") end
local MIN_GAME = 60   -- secondes : en dessous, ce n'était pas une partie (sortie aussitôt entré)
local KEEP_LAST = 20  -- dernières parties gardées en détail

-- Honneur et points de rang du moment ; nil si le jeu ne les donne pas encore
local function honorNow()
  local p = ns.PvPInfo and select(2, pcall(ns.PvPInfo, ns))
  if type(p) == "table" and num(p.honor) then return p.honor, "c" end
  local _, h = call(GetPVPSessionStats)
  if num(h) then return h, "s" end
  return nil
end
local function pointsNow()
  local info = ns.PvPProgression and ns:PvPProgression()
  if not info then return nil end
  return (ns:PvPRankTotal(ns:PvPRank()) or 0) + (num(info.renownReputationEarned) or 0)
end

-- Marques (monnaies JcJ qui ne sont ni l'honneur ni le rang) et réputation des champs de bataille, en points bruts
local function marksNow()
  local p = ns.PvPInfo and select(2, pcall(ns.PvPInfo, ns))
  if type(p) ~= "table" then return nil, nil end
  -- Les marques sont des objets des sacs sur Forever (Goulet, Arathi, Alterac, Sombrelances) : comptées là d'abord. Avant
  -- le 24/12/2026 seules les monnaies étaient lues, et les marques gagnées par partie n'étaient jamais mesurées.
  local marks
  local count = (C_Item and C_Item.GetItemCount) or GetItemCount
  if count then
    for _, id in ipairs({ 20558, 20559, 20560, 274895 }) do
      local ok, n = pcall(count, id, true)
      if ok and num(n) then marks = (marks or 0) + n end
    end
  end
  -- (plus une monnaie qui porterait le nom d'une marque, si le jeu en a une : toujours la même somme, avant et après)
  for _, c in ipairs(p.currencies or {}) do
    local low = c.name:lower()
    if low:find("marque", 1, true) or low:find("mark", 1, true) then
      marks = (marks or 0) + (num(c.qty) or 0)
    end
  end
  local rep
  for _, r in ipairs(p.reps or {}) do
    local d = C_Reputation and call(C_Reputation.GetFactionDataByID, r.id)
    if type(d) == "table" and num(d.currentStanding) then rep = (rep or 0) + d.currentStanding end
  end
  return marks, rep
end

local function store()
  if not (ns.db and ns.charKey) then return nil end
  ns.db.bgStats = ns.db.bgStats or {}
  local s = ns.db.bgStats[ns.charKey]
  if type(s) ~= "table" then s = { maps = {}, last = {} }; ns.db.bgStats[ns.charKey] = s end
  s.maps, s.last, s.days, s.wait = s.maps or {}, s.last or {}, s.days or {}, s.wait or {}
  s.callMaps = s.callMaps or {} -- (parties jouées pendant l'appel aux armes : récompenses différentes, comptées à part)
  -- (points de rang vus par sorte de partie, { w = { [100] = 12 }, … } ; les parties d'avant « seenFrom » sont lues dans s.last)
  if type(s.seen) ~= "table" then s.seen, s.seenFrom = {}, time() end
  return s
end
-- Ce que rapporte une partie en points de rang : { w, wc, l, lc } (victoire, victoire pendant l'appel aux armes, défaite,
-- défaite pendant l'appel ; nil : jamais vu) et, de même, « seen » : vrai si le chiffre vient de tes parties. Le chiffre
-- le plus souvent vu l'emporte (une quête rendue pendant la partie fausserait une partie, pas vingt).
function ns.BGGamePoints()
  local out, seen, count = {}, {}, {}
  local function add(k, pts, n)
    if not (ns.isStr(k) and num(pts) and pts > 0 and num(n) and n > 0) then return end
    count[k] = count[k] or {}
    count[k][pts] = (count[k][pts] or 0) + n
  end
  local s = store()
  if s then
    for k, t in pairs(s.seen) do if type(t) == "table" then for pts, n in pairs(t) do add(k, tonumber(pts), n) end end end
    for _, x in ipairs(s.last) do
      if type(x) == "table" and x.map ~= 30 and x.won ~= nil and (num(x.t) or 0) < (num(s.seenFrom) or 0) then add(ptsKey(x.won, x.call), x.pts, 1) end
    end
  end
  for k, t in pairs(count) do
    local top = 0
    for pts, n in pairs(t) do if n > top or (n == top and pts > (out[k] or 0)) then out[k], top = pts, n end end
    seen[k] = true
  end
  for k, v in pairs(PTS_KNOWN) do out[k] = out[k] or v end
  return out, seen
end
-- Points attendus par partie, d'après le taux de victoire (0 à 1) ; une défaite jamais vue compte pour rien
local function expPts(map, wr, call)
  if map == 30 then return 0 end
  local g = ns.BGGamePoints()
  return wr * (g[call and "wc" or "w"] or 0) + (1 - wr) * (g[call and "lc" or "l"] or 0)
end

local cur = nil -- partie en cours : { map, name, t0, h0, hk, p0, done, won, me }

-- Ta ligne du tableau des scores (C_PvP.GetScoreInfo) : coups fatals, victoires honorables, morts, dégâts, soins
local function sv(v) if v == nil or (issecretvalue and issecretvalue(v)) then return nil end return v end
local function myScore()
  local get, me = C_PvP and C_PvP.GetScoreInfo, call(UnitName, "player")
  if not (get and ns.isStr(me)) then return nil end
  local count = num(call(GetNumBattlefieldScores)) or 0
  for i = 1, count do
    local sc = call(get, i)
    local nm = type(sc) == "table" and sv(sc.name)
    if ns.isStr(nm) and ns.IsMyName(nm) then
      return { kb = num(sv(sc.killingBlows)), hk = num(sv(sc.honorableKills)), deaths = num(sv(sc.deaths)),
        dmg = num(sv(sc.damageDone)), heal = num(sv(sc.healingDone)), honor = num(sv(sc.honorGained)) }
    end
  end
end
-- Honneur de la partie (22/12/2026, « il ne compte que les victoires proches, pas les points gagnés avec les objectifs ») : la
-- colonne d'honneur du tableau des scores du jeu. Rend la valeur et « true » si le jeu la cache pendant la partie (elle peut
-- alors être affichée, jamais lue ni comparée).
local board = { t = -99 }
local function boardHonor()
  local now = GetTime and GetTime() or 0
  if now - board.t < 2 and now >= board.t then return board.v, board.hidden end
  -- (ta ligne absente, onglet de l'autre camp choisi dans le tableau : la dernière lecture de la partie reste)
  board = { t = now, v = board.v, hidden = board.hidden }
  local get, me = C_PvP and C_PvP.GetScoreInfo, call(UnitName, "player")
  if not (get and ns.isStr(me)) then return nil end
  for i = 1, num(call(GetNumBattlefieldScores)) or 0 do
    local ok, sc = pcall(get, i)
    local nm = ok and type(sc) == "table" and sv(sc.name)
    if ns.isStr(nm) and ns.IsMyName(nm) then
      local v = sc.honorGained
      if v ~= nil and sv(v) == nil then board.v, board.hidden = v, true else board.v, board.hidden = num(v), nil end
      break
    end
  end
  return board.v, board.hidden
end
-- Le plus grand des deux : ce qu'a gagné ta monnaie depuis l'entrée, ce que dit le tableau du jeu
local function best(a, b) if a and b then return math.max(a, b) end return a or b or nil end
local SCORE_KEYS = { "kb", "hk", "deaths", "dmg", "heal" }

local function inBattleground()
  local name, kind, _, _, _, _, _, map = call(GetInstanceInfo)
  if kind == "pvp" then return true, num(map) or 0, name end
  return false
end

-- Durée de la partie elle-même, donnée par le jeu (secondes) : compter depuis ton entrée faisait des parties de 1 minute
-- quand tu arrivais en cours de route (19/12/2026). 21/12/2026, « partie 5 min arathi ? » : la fonction lue jusque-là
-- (GetBattlefieldInstanceRunTime) n'existe pas dans Forever, aucune vraie durée n'était notée.
local function runTime()
  local v = num(call(C_PvP and C_PvP.GetActiveMatchDuration))
  return v and v > 0 and v or nil
end
-- Tout ce que le jeu a compté depuis toujours sur chaque champ de bataille (ses statistiques : batailles, victoires,
-- victoires honorables, coups fatals, morts ; table Achievement du client Forever) : ton historique d'avant l'addon
local LIFE = {
  [30] = { 53, 49, 1113, 1495, 57 }, [489] = { 52, 105, 1115, 1497, 56 }, [529] = { 55, 51, 1114, 1496, 59 },
  [2997] = { 64179, 64176, 64180, 64181, 64182 },
}
LIFE[2996] = LIFE[489]
function ns.BGLifetime(map)
  local ids, get = LIFE[map], rawget(_G, "GetStatistic")
  if not (ids and get) then return nil end
  local function v(id) local ok, x = pcall(get, id); x = ok and tonumber((tostring(x or ""):gsub("[^%d]", ""))) or nil; return x or 0 end
  local n, w = v(ids[1]), v(ids[2])
  if n <= 0 then return nil end
  return { n = n, w = math.min(w, n), hk = v(ids[3]), kb = v(ids[4]), deaths = v(ids[5]) }
end
ns.BG_LIFE_MAPS = { 529, 489, 30, 2997 }

local function finish(now)
  local c = cur
  cur = nil
  if not c then return end
  local t1 = c.done or now
  local sec = t1 - c.t0
  if sec < MIN_GAME then return end
  local h1, hk = honorNow()
  local p1 = pointsNow()
  -- (honneur lu de deux façons différentes, ou remis à zéro entre-temps : pas compté plutôt que faux)
  local honor = (c.h0 and h1 and hk == c.hk and h1 >= c.h0) and (h1 - c.h0) or nil
  local shown = c.me and c.me.honor
  honor = best(honor, shown)
  local pts = (c.p0 and p1 and p1 >= c.p0) and (p1 - c.p0) or nil
  local mk1, rp1 = marksNow()
  local marks = (c.m0 and mk1 and mk1 >= c.m0) and (mk1 - c.m0) or nil
  local rep = (c.r0 and rp1 and rp1 >= c.r0) and (rp1 - c.r0) or nil
  local s = store()
  if not s then return end
  local bucket = c.call and s.callMaps or s.maps
  local m = bucket[c.map]
  if type(m) ~= "table" then m = { n = 0, w = 0, sec = 0, honor = 0, hn = 0, pts = 0, pn = 0 }; bucket[c.map] = m end
  m.name = c.name or m.name
  m.n, m.sec = m.n + 1, m.sec + sec
  -- (partie finie seulement : sortie avant la fin, sa durée n'est pas connue)
  if c.done and c.run and c.run >= MIN_GAME then m.gsec, m.gn = (m.gsec or 0) + c.run, (m.gn or 0) + 1 end
  if c.won then m.w = m.w + 1 end
  -- (partie quittée avant la fin, ou vainqueur jamais lu : ni gagnée ni perdue, hors du taux de victoire)
  if c.won == nil then m.u = (m.u or 0) + 1 end
  -- (temps et gains comptés seulement sur les parties où le gain a pu être lu)
  if honor then m.honor, m.hn, m.hsec = m.honor + honor, m.hn + 1, (m.hsec or 0) + sec end
  if pts then m.pts, m.pn, m.psec = m.pts + pts, m.pn + 1, (m.psec or 0) + sec end
  -- Ce que rapporte cette sorte de partie (ns.BGGamePoints) : partie finie, résultat connu, hors Alterac, et pas au
  -- plafond de la semaine (au plafond, le jeu ne donne plus rien)
  if pts and pts > 0 and c.won ~= nil and c.map ~= 30 then
    local p = ns.PvPInfo and select(2, pcall(ns.PvPInfo, ns))
    local capped = type(p) == "table" and num(p.weekPoints) and num(p.rankPoints) and p.rankPoints >= p.weekPoints
    if not capped then
      local k = ptsKey(c.won, c.call)
      s.seen[k] = type(s.seen[k]) == "table" and s.seen[k] or {}
      s.seen[k][pts] = (s.seen[k][pts] or 0) + 1
    end
  end
  if marks then m.marks, m.mn = (m.marks or 0) + marks, (m.mn or 0) + 1 end
  if rep then m.rep, m.rn, m.rsec = (m.rep or 0) + rep, (m.rn or 0) + 1, (m.rsec or 0) + sec end
  -- Tes chiffres de la partie : totaux (moyennes sur la page) et records
  local me = c.me
  if me then
    s.tot = s.tot or { n = 0 }
    s.best = s.best or {}
    s.tot.n = s.tot.n + 1
    for _, k in ipairs(SCORE_KEYS) do
      local v = me[k]
      if v then
        s.tot[k] = (s.tot[k] or 0) + v
        if k ~= "deaths" and v > 0 and (not s.best[k] or v > s.best[k].v) then s.best[k] = { v = v, map = c.name, t = time() } end
      end
    end
  end
  -- Parties du jour (gardées deux semaines) : aujourd'hui et cette semaine sur la page
  local day = date("%Y-%m-%d")
  local d = s.days[day] or { n = 0, w = 0, honor = 0 }
  d.n, d.w, d.honor = d.n + 1, d.w + (c.won and 1 or 0), d.honor + (honor or 0)
  -- (et par champ de bataille : « aujourd'hui ici » sous la place prête, ns.BGToday)
  d.m = d.m or {}
  local dm = d.m[c.map] or { n = 0, w = 0 }
  dm.n, dm.w = dm.n + 1, dm.w + (c.won and 1 or 0)
  d.m[c.map] = dm
  s.days[day] = d
  local old = date("%Y-%m-%d", time() - 14 * 86400)
  for k in pairs(s.days) do if k < old then s.days[k] = nil end end
  table.insert(s.last, 1, { map = c.map, t = time(), sec = math.floor(sec + 0.5), run = c.done and c.run and math.floor(c.run + 0.5) or nil, won = c.won, call = c.call, honor = honor, hb = shown, pts = pts, marks = marks, rep = rep,
    kb = me and me.kb, hk = me and me.hk, deaths = me and me.deaths, dmg = me and me.dmg, heal = me and me.heal })
  while #s.last > KEEP_LAST do table.remove(s.last) end
  if ns.RefreshHub then pcall(ns.RefreshHub, ns, "pvp") end
end

local function look()
  if not (ns.ConfortOn and ns:ConfortOn("bgStats")) then cur = nil return end
  local now = GetTime and GetTime() or 0
  local inside, map, name = inBattleground()
  if inside then
    if cur and cur.map ~= map then finish(now) end
    if not cur then
      local h0, hk = honorNow()
      local m0, r0 = marksNow()
      -- Appel aux armes : plus d'honneur, de réputation et de points de rang (150 par victoire au lieu de 100, relevé le 30/12/2026)
      local ca = ns.CallToArms and select(2, pcall(ns.CallToArms, ns))
      board = { t = -99 }
      cur = { map = map, name = name, t0 = now, h0 = h0, hk = hk, p0 = pointsNow(), m0 = m0, r0 = r0,
        call = type(ca) == "table" and ca.map == map or nil }
    end
  elseif cur then
    finish(now)
  end
end

-- Tes parties d'aujourd'hui : partout { n, w }, et sur un champ de bataille { n, w } (nil : aucune ici aujourd'hui).
-- 26/12/2026, « je perds tout et ça met victoire ? » : sous la place prête du Goulet, « Aujourd'hui : 3 victoires sur 4 »
-- comptait tous les champs de bataille (trois victoires ailleurs), juste sous « Tes parties ici ». Le compte par champ
-- de bataille est tenu depuis ce jour ; pour les parties d'avant, les dernières parties gardées en détail le donnent.
function ns.BGToday(map)
  local s = store()
  local day = date("%Y-%m-%d")
  local d = s and s.days[day]
  if not d then return nil, nil end
  local here
  if map then
    local known = 0
    for _, x in pairs(d.m or {}) do known = known + (x.n or 0) end
    if known >= d.n then here = d.m[map]
    else
      for _, x in ipairs(s.last) do
        if x.map == map and x.t and date("%Y-%m-%d", x.t) == day then
          here = here or { n = 0, w = 0 }
          here.n, here.w = here.n + 1, here.w + (x.won and 1 or 0)
        end
      end
    end
  end
  return { n = d.n, w = d.w }, here and here.n > 0 and { n = here.n, w = here.w } or nil
end
local function winsText(x) return string.format(ns.Tr(x.w > 1 and "%d victoires sur %d" or "%d victoire sur %d"), x.w, x.n) end

-- Fin de la partie : vainqueur connu, le temps d'attente avant de sortir n'est plus compté
local function over()
  if not cur or cur.done then return end
  cur.me = myScore() or cur.me
  cur.run = runTime() or cur.run -- (relue à chaque score : si le jeu la vide à la fin, la dernière lue reste)
  local w = call(GetBattlefieldWinner)
  if not num(w) then return end
  local fac = call(UnitFactionGroup, "player")
  cur.won = (w == 0 and fac == "Horde") or (w == 1 and fac == "Alliance")
  cur.done = GetTime and GetTime() or nil
end

-- File d'attente (18/12/2026 : « le timer est indiqué en VO mais sans temps ») : le temps passé en file, noté pour chaque
-- champ de bataille quand la place est proposée. Le jeu : GetBattlefieldStatus, GetBattlefieldTimeWaited (millisecondes),
-- GetBattlefieldEstimatedWaitTime (millisecondes, 0 : il ne sait pas)
local queued = {} -- [case de file] = { name, t }
local function queues()
  local out = {}
  for i = 1, num(call(GetMaxBattlefieldID)) or 0 do
    local status, name = call(GetBattlefieldStatus, i)
    if status == "queued" and ns.isStr(name) and name ~= "" then
      local waited, est = num(call(GetBattlefieldTimeWaited, i)), num(call(GetBattlefieldEstimatedWaitTime, i))
      out[#out + 1] = { i = i, name = name, waited = waited and waited / 1000 or nil, est = est and est > 0 and est / 1000 or nil }
    end
  end
  return out
end
-- Place proposée (24/12/2026 : « combien de temps avant que la demande disparaisse ? ça arrive quand je suis en combat
-- et je stresse de ne pas avoir le temps de finir ») : le temps qu'il te reste pour entrer, d'après le jeu
-- (GetBattlefieldPortExpiration, en secondes). Renvoie la place qui expire le plus tôt : { i, name, left, total }
local offered = {} -- [case de file] = le plus long temps restant vu (la durée entière de l'invitation)
local function ready()
  local best
  for i = 1, num(call(GetMaxBattlefieldID)) or 0 do
    local status, name = call(GetBattlefieldStatus, i)
    local left = status == "confirm" and GetBattlefieldPortExpiration and num(call(GetBattlefieldPortExpiration, i))
    if left and left > 0 and ns.isStr(name) and name ~= "" then
      offered[i] = math.max(offered[i] or 0, left)
      if not best or left < best.left then best = { i = i, name = name, left = left, total = offered[i] } end
    else offered[i] = nil end
  end
  return best
end
ns._BGReady = ready -- (tests)
local function readQueues()
  if not (ns.ConfortOn and ns:ConfortOn("bgStats")) then queued = {} return end
  for i = 1, num(call(GetMaxBattlefieldID)) or 0 do
    local status, name = call(GetBattlefieldStatus, i)
    if status == "queued" and ns.isStr(name) then
      queued[i] = queued[i] or { name = name, t = time() }
      -- (temps passé en file, gardé tant qu'on y est : à l'arrivée de « Entrer », le jeu le remet à zéro)
      local waited = num(call(GetBattlefieldTimeWaited, i))
      if waited and waited > 0 then queued[i].waited = waited / 1000 end
    elseif status == "confirm" and queued[i] then
      -- 19/12/2026 : « moyenne notée ne bouge jamais » : le jeu dit 0 seconde d'attente une fois la place proposée
      local q, waited = queued[i], num(call(GetBattlefieldTimeWaited, i))
      local sec = math.max(waited and waited / 1000 or 0, q.waited or 0, time() - q.t)
      queued[i] = nil
      local st = store()
      if st and sec >= 5 and sec < 6 * 3600 then
        local w = st.wait[q.name] or { n = 0, sec = 0 }
        if (w.n or 0) > 0 and (w.sec or 0) < w.n * 5 then w = { n = 0, sec = 0 } end -- (anciennes attentes notées à 0 : oubliées)
        w.n, w.sec = w.n + 1, w.sec + sec
        st.wait[q.name] = w
      end
    elseif status ~= "queued" then queued[i] = nil end
  end
end

-- Quête de la semaine (« Appel aux armes ») : cherchée dans ton journal par son nom, son numéro gardé une fois vue ; son
-- honneur compte dans le champ de bataille de la semaine. Rien n'est accepté ni rendu à ta place.
local WEEKLY_WORDS = { "appel aux armes", "call to arms" }
local function weeklyStore() local st = store(); if st then st.weekly = type(st.weekly) == "table" and st.weekly or {} end return st and st.weekly end
function ns:BGWeekly()
  if not (ns.ConfortOn and ns:ConfortOn("bgStats") and ns:ConfortOn("bgWeekly")) then return nil end
  local w = weeklyStore()
  if not w then return nil end
  local Q = C_QuestLog
  local out = { bg = ns.CallToArms and ns:CallToArms().name }
  for i = 1, num(Q and call(Q.GetNumQuestLogEntries)) or 0 do
    local info = call(Q.GetInfo, i)
    local title = type(info) == "table" and not info.isHeader and ns.isStr(info.title) and info.title:lower()
    if title then
      for _, word in ipairs(WEEKLY_WORDS) do
        if title:find(word, 1, true) and num(info.questID) then
          out.qid, out.title, out.taken = info.questID, info.title, true
          out.ready = call(Q.IsComplete, info.questID) == true
          local h = num(call(GetQuestLogRewardHonor, info.questID))
          if h and h > 0 then out.honor = h end
          w.qid, w.title, w.honor, w.week = info.questID, info.title, out.honor or w.honor, ns.WeekKey and ns.WeekKey() or w.week
        end
      end
    end
  end
  if not out.taken and num(w.qid) then
    out.qid, out.title, out.honor = w.qid, w.title, w.honor
    out.done = Q and call(Q.IsQuestFlaggedCompleted, w.qid) == true
  end
  return out
end
-- Quêtes « Field of Honor » (« Season's Journey ») : une par semaine de la saison, niveau 60, chez Wizzik Dustfizz à
-- Gadgetzan, 300 d'honneur et 500 (semaines 1 à 3) ou 750 points de rang ; une semaine manquée se rattrape (guide JcJ
-- Wowhead du 16/12/2026, guide JcJ Icy Veins).
-- Reconnues dans ton journal par leur nom ; leur numéro est gardé une fois vues, pour savoir lesquelles sont faites.
local FOH_WORDS = { "field of honor", "champ d'honneur", "champs d'honneur" }
function ns:FieldOfHonor()
  if not (ns.ConfortOn and ns:ConfortOn("bgStats") and ns:ConfortOn("bgWeekly")) then return nil end
  local st = store()
  if not st then return nil end
  st.foh = type(st.foh) == "table" and st.foh or {}
  local Q = C_QuestLog
  local out = { list = {} }
  for i = 1, num(Q and call(Q.GetNumQuestLogEntries)) or 0 do
    local info = call(Q.GetInfo, i)
    local title = type(info) == "table" and not info.isHeader and ns.isStr(info.title) and info.title
    if title and num(info.questID) then
      for _, word in ipairs(FOH_WORDS) do
        if title:lower():find(word, 1, true) then
          st.foh[info.questID] = title
          out.list[#out.list + 1] = { qid = info.questID, title = title, ready = call(Q.IsComplete, info.questID) == true }
          break
        end
      end
    end
  end
  out.done = 0
  for qid in pairs(st.foh) do if Q and call(Q.IsQuestFlaggedCompleted, qid) == true then out.done = out.done + 1 end end
  return out
end
-- Rappels à l'écran (jamais dans la discussion) : prête à rendre ; ou, en entrant dans le champ de bataille de la
-- semaine, pas prise
-- (« prête » annoncée une fois par quête et par semaine : une zone repliée dans le journal ou un /reload ne la
-- relance pas)
local function weeklyNotice(entering, bgName)
  local q = ns:BGWeekly()
  if not q then return end
  local left = C_DateAndTime and C_DateAndTime.GetSecondsUntilWeeklyReset and tonumber(C_DateAndTime.GetSecondsUntilWeeklyReset())
  local week = left and math.floor((time() + left + 1800) / 3600) or date("%Y-%W") -- (heure de la prochaine remise à zéro)
  local mark = tostring(q.qid or q.title or "") .. ":" .. week
  if q.ready and ns.db and ns.db.bgWeeklyTold ~= mark and ns.Notice then
    ns.db.bgWeeklyTold = mark
    ns.Notice(ns.Tr("Quête de la semaine prête à rendre :") .. " " .. (q.title or ""))
  end
  if entering and not q.taken and not q.done and q.bg and bgName and bgName:lower() == q.bg:lower() and ns.Notice then
    ns.Notice(ns.Tr("Quête de la semaine pas encore prise :") .. " " .. q.bg)
  end
end

-- Compteur à l'écran (option « Compteur pendant la file et la partie ») : en file, l'attente ; en partie, la durée et
-- les gains depuis l'entrée. Lecture seule, une fois par seconde.
local live, liveTick, liveClosed
local function clock(s)
  s = math.max(0, math.floor(s))
  local h, m = math.floor(s / 3600), math.floor(s % 3600 / 60)
  return h > 0 and string.format("%d:%02d:%02d", h, m, s % 60) or string.format("%d:%02d", m, s % 60)
end
local function plus(v) return v and v > 0 and ("+" .. ns.BigNum(math.floor(v + 0.5))) or "+0" end
local function buildLive()
  local w = ns.ConfortWindow("jcj", 250, 74, 0, function() liveClosed = true; if live then live:Hide() end end, { "TOP", 0, -150 })
  w.lines = {}
  return w
end
-- Ligne n : libellé à gauche (atténué), valeur alignée à droite (19/12/2026 : contenu tassé à gauche, vide à droite)
local function liveRow(n, label, value)
  local l = live.lines[n]
  if not l then
    l = ns.ConfortText(live, "regular", 12); l:SetPoint("TOPLEFT", 12, -32 - (n - 1) * 18); l:SetJustifyH("LEFT"); l:SetWordWrap(false)
    l.v = ns.ConfortText(live, "medium", 12); l.v:SetPoint("TOPRIGHT", -12, -32 - (n - 1) * 18); l.v:SetJustifyH("RIGHT"); l.v:SetWordWrap(false)
    live.lines[n] = l
  end
  l:SetText(label); l.v:SetText(value or "")
  l:SetTextColor(0.78, 0.78, 0.78); l.v:SetTextColor(1, 1, 1)
  l:Show(); l.v:Show()
  return l
end
-- Taille faite pour les textes : rien n'est coupé (19/12/2026 : « Îles des Sombr… », « pour ce cha… »), ni trop de vide
local function fitLive(n)
  for i = n + 1, #live.lines do local l = live.lines[i]; l:SetText(""); l.v:SetText(""); l:Hide(); l.v:Hide() end
  local function w(fsx) local v = fsx and fsx.GetStringWidth and fsx:GetStringWidth(); return ns.isNum(v) and v or 0 end
  local need = math.max(220, w(live.title) + w(live.right) + (live.close and 84 or 64))
  for i = 1, n do local l = live.lines[i]; need = math.max(need, w(l) + w(l.v) + 48) end
  live:SetSize(math.min(560, math.ceil(need)), 40 + n * 18)
end
-- Fine barre en bas du compteur (file : temps passé sur l'attente estimée) ; nil la cache
local barFg, barBg
local function liveBar(frac)
  if not frac then if barFg then barFg:Hide(); barBg:Hide() end return end
  if not barFg then
    barBg = live:CreateTexture(nil, "ARTWORK"); barBg:SetColorTexture(0, 0, 0, 0.45); barBg:SetHeight(3)
    barBg:SetPoint("BOTTOMLEFT", 8, 7); barBg:SetPoint("BOTTOMRIGHT", -8, 7)
    barFg = live:CreateTexture(nil, "ARTWORK", nil, 1); barFg:SetColorTexture(0.62, 0.86, 0.38, 0.9); barFg:SetHeight(3)
    barFg:SetPoint("BOTTOMLEFT", barBg, "BOTTOMLEFT")
  end
  local W = live:GetWidth()
  barFg:SetWidth(math.max(1, ((ns.isNum(W) and W or 220) - 16) * frac))
  barBg:Show(); barFg:Show()
end
-- Tes chiffres pour un champ de bataille en file, retrouvé par son nom (parties ordinaires, sinon celles de l'appel)
local function int(v) local t = tostring(math.floor(v + 0.5)); return (t:reverse():gsub("(%d%d%d)", "%1 "):reverse():gsub("^ ", "")) end
local function queueStats(name)
  if not (ns.BGStats and ns.isStr(name)) then return nil end
  local ok, list = pcall(ns.BGStats, ns)
  if not ok or type(list) ~= "table" then return nil end
  -- (parties ordinaires et d'appel aux armes ensemble ; gains par partie de celles qui comptent cette semaine)
  local f, out = ns.Fold(name), nil
  for _, x in ipairs(list) do
    if ns.isStr(x.name) and ns.Fold(x.name) == f then
      if not out then out = { n = 0, w = 0, known = 0, dsum = 0, dn = 0, map = x.map } end
      out.n, out.w, out.known = out.n + x.n, out.w + x.w, out.known + (x.known or x.n)
      if x.dur then out.dsum, out.dn = out.dsum + x.dur * x.durN, out.dn + x.durN end
      local week = x.call or not x.callWeek
      if week or not out.pick then out.pick = x end
    end
  end
  if not out then return nil end
  out.dur = out.dn > 0 and out.dsum / out.dn or nil
  out.honorGame, out.ptsGame = out.pick.honorGame, out.pick.ptsGame
  local wr = out.known > 0 and out.w / out.known or 0
  out.ptsExp = expPts(out.map, wr, out.pick.call)
  return out
end
local function minutes(s) return math.max(1, math.floor(s / 60 + 0.5)) .. " min" end
-- 22/12/2026, « il faut indiquer la moyenne » : la moyenne d'abord, puis l'écart quand les parties ne se ressemblent pas
-- (« partie moyenne 9 min (5 à 18) »). Avant : la plus courte et la plus longue de tes dernières parties mesurées. 21/12/2026, « la durée
-- des parties n'est toujours pas bonne » : la mesure était juste (5:43, 17:42, 4:47, 7:41), mais leur moyenne, 8 min, ne
-- ressemblait à aucune. dur (minutes) : la moyenne, seulement si les parties se valent. call : nil, toutes les parties
function ns.BGLengthText(map, dur, call)
  local s, lo, hi = store(), nil, nil
  for _, x in ipairs(s and s.last or {}) do
    if x.map == map and x.run and (call == nil or (x.call or false) == call) then lo, hi = math.min(lo or x.run, x.run), math.max(hi or x.run, x.run) end
  end
  if lo then
    local a, b = math.max(1, math.floor(lo / 60 + 0.5)), math.max(1, math.floor(hi / 60 + 0.5))
    if b - a >= 2 and dur then return string.format(ns.Tr("partie moyenne %s"), minutes(dur * 60)) .. " (" .. string.format(ns.Tr("%d à %d"), a, b) .. ")" end
  end
  return dur and string.format(ns.Tr("partie moyenne %s"), minutes(dur * 60)) or nil
end
-- Durée moyenne (minutes) de tes parties mesurées sur un champ de bataille ; nil : aucune
function ns.BGAverage(map)
  local ok, list = pcall(ns.BGStats, ns)
  local sum, n = 0, 0
  for _, x in ipairs(ok and type(list) == "table" and list or {}) do
    if x.map == map and x.dur then sum, n = sum + x.dur * x.durN, n + x.durN end
  end
  return n > 0 and sum / n or nil
end
-- Tes gains depuis l'entrée, en une ligne (seulement ce qui a bougé, l'honneur toujours) : pour l'aide pendant la partie
-- (ChampAide.lua), qui les montre dans sa fenêtre au lieu d'en ouvrir une deuxième
function ns.BGGainsText(compact)
  if not (cur and ns.ConfortOn and ns:ConfortOn("bgStats") and ns:ConfortOn("bgLive")) then return nil end
  local h1, hk = honorNow()
  local p1 = pointsNow()
  local mk1, rp = marksNow()
  -- (compact, pour l'aperçu à l'écran : « +12 honneur · +150 rang · aujourd'hui 2/3 »)
  local function item(label, v) return compact and (plus(v) .. " " .. ns.Tr(label):lower()) or (ns.Tr(label) .. " " .. plus(v)) end
  -- (honneur caché par le jeu : la part lue dans ta monnaie serait fausse, il est affiché à part)
  local bh, hidden = boardHonor()
  local parts = {}
  if not hidden then parts[1] = item("Honneur", best(cur.h0 and h1 and hk == cur.hk and h1 - cur.h0 or nil, bh)) end
  local function add(label, v) if v and v > 0 then parts[#parts + 1] = item(label, v) end end
  add("Rang", cur.p0 and p1 and p1 - cur.p0)
  add("Marques", cur.m0 and mk1 and mk1 - cur.m0)
  add("Réputation", cur.r0 and rp and rp - cur.r0)
  local st = store()
  local d = st and st.days[date("%Y-%m-%d")]
  if d then parts[#parts + 1] = string.format(ns.Tr("aujourd'hui : %d gagnées sur %d"), d.w, d.n) end
  if compact then return table.concat(parts, "  ·  ") end
  return ns.Tr("Tes gains :") .. " " .. table.concat(parts, "  ·  ")
end
-- Écran de chargement du champ de bataille en fond du compteur (19/12/2026 : « un background du champ de bataille comme
-- pour les donjons ») ; en file, retrouvé par son nom
local NAME_MAP = { { 30, "alterac" }, { 489, "chanteguerres" }, { 489, "warsong" }, { 529, "arathi" }, { 2997, "sombrelance" }, { 2997, "darkspear" } }
local function mapOfName(name)
  if not ns.isStr(name) then return nil end
  local f = ns.Fold(name)
  for _, x in ipairs(NAME_MAP) do if f:find(x[2], 1, true) then return x[1] end end
end
local liveTex, liveFile
local function liveArt(map)
  local art, g = ns.BGArt and ns.BGArt(map)
  if not art then if liveTex then liveTex:Hide() end return end
  if not liveTex then
    liveTex = live:CreateTexture(nil, "BORDER", nil, -7)
    liveTex:SetPoint("TOPLEFT", 4, -4); liveTex:SetPoint("BOTTOMRIGHT", -4, 4)
  end
  g = g or { 0.02, 0.98, 0, 1, 1.28 }
  local w, h = live:GetWidth(), live:GetHeight()
  local R = (ns.isNum(w) and ns.isNum(h) and h > 0) and (w - 8) / math.max(1, h - 8) or 4
  local vh = math.min(g[4] - g[3], (g[4] - g[3]) * g[5] / R)
  local top = math.max(g[3], math.min(g[4] - vh, g[3] + (g[4] - g[3]) * 0.45 - vh / 2))
  liveTex:SetTexture(art); liveFile = art
  pcall(liveTex.SetTexCoord, liveTex, g[1], g[2], top, top + vh)
  if CreateColor then pcall(liveTex.SetGradient, liveTex, "HORIZONTAL", CreateColor(1, 1, 1, 0.12), CreateColor(1, 1, 1, 0.42)) else liveTex:SetAlpha(0.3) end
  liveTex:Show()
end
-- Place prête : dans la fenêtre du jeu (25/12/2026, « supprimer mon cadre mais intégrer ce temps au cadre officiel avec
-- d'autres stats »). Un bandeau collé sous la fenêtre « Champ de bataille prêt » du jeu, de sa largeur : le temps pour
-- entrer, sa barre, et tes chiffres pour ce champ de bataille. Rien n'est posé DANS la fenêtre du jeu ni changé chez elle
-- (ses boutons sont réservés au jeu) : on se colle dessous et on suit son affichage. Fenêtre du jeu réduite ou absente :
-- le compteur habituel reprend.
local strip, stripHooked
local drawLive
local function readyDialog()
  local d = rawget(_G, "PVPReadyDialog")
  if type(d) ~= "table" or not (ns.ConfortOn and ns:ConfortOn("bgReadyDialog")) then return nil end
  if not stripHooked and d.HookScript then
    stripHooked = true
    pcall(d.HookScript, d, "OnShow", function() C_Timer.After(0, function() pcall(drawLive) end) end)
    pcall(d.HookScript, d, "OnHide", function() C_Timer.After(0, function() pcall(drawLive) end) end)
  end
  local ok, shown = pcall(d.IsShown, d)
  return ok and shown and d or nil
end
-- Allure (26/12/2026, « fondu dans la fenêtre ») : la bordure et le fond des fenêtres de dialogue du jeu, le haut glissé
-- sous le bas de la fenêtre « Champ de bataille prêt » : on voit une seule fenêtre, plus haute. Modèles du jeu essayés
-- dans l'ordre ; aucun : la bordure dorée des dialogues posée à la main, puis l'allure d'infobulle.
local STRIP_PAD, STRIP_TOP, STRIP_UNDER, STRIP_BOTTOM = 24, 16, 9, 18
local function stripLook(f)
  for _, tpl in ipairs({ "DialogBorderDarkTemplate", "DialogBorderTemplate" }) do
    local ok, b = pcall(CreateFrame, "Frame", nil, f, tpl)
    if ok and type(b) == "table" then
      pcall(b.SetAllPoints, b, f)
      if tpl == "DialogBorderTemplate" and type(b.Bg) == "table" and b.Bg.SetColorTexture then pcall(b.Bg.SetColorTexture, b.Bg, 0, 0, 0, 0.88) end
      pcall(b.SetFrameLevel, b, math.max(0, (f:GetFrameLevel() or 1) - 1))
      f.look = tpl
      return
    end
  end
  local ok = pcall(function()
    local b = CreateFrame("Frame", nil, f, "BackdropTemplate")
    b:SetAllPoints(f)
    b:SetBackdrop({ bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background-Dark", edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Gold-Border",
      tile = true, tileSize = 32, edgeSize = 32, insets = { left = 11, right = 11, top = 11, bottom = 11 } })
  end)
  f.look = ok and "backdrop" or "plain"
  if not ok then local t = f:CreateTexture(nil, "BACKGROUND"); t:SetAllPoints(f); t:SetColorTexture(0, 0, 0, 0.88) end
end
local function stripRow(n, label, value)
  local l = strip.lines[n]
  if not l then
    l = strip:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"); l:SetPoint("TOPLEFT", STRIP_PAD, -STRIP_TOP - 31 - (n - 1) * 16); l:SetJustifyH("LEFT")
    l.v = strip:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"); l.v:SetPoint("TOPRIGHT", -STRIP_PAD, -STRIP_TOP - 31 - (n - 1) * 16); l.v:SetJustifyH("RIGHT")
    l:SetTextColor(0.78, 0.78, 0.78)
    strip.lines[n] = l
  end
  l:SetText(label); l.v:SetText(value); l:Show(); l.v:Show()
end
local function readyStrip(rd)
  local d = rd and readyDialog()
  if not d then if strip then strip:Hide() end return false end
  if not strip then
    strip = CreateFrame("Frame", "FORGEVERPlacePrete", UIParent)
    stripLook(strip)
    strip.lines = {}
    strip.label = strip:CreateFontString(nil, "OVERLAY", "GameFontNormal"); strip.label:SetPoint("TOPLEFT", STRIP_PAD, -STRIP_TOP - 2)
    strip.time = strip:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge"); strip.time:SetPoint("TOPRIGHT", -STRIP_PAD, -STRIP_TOP)
    strip.barBg = strip:CreateTexture(nil, "ARTWORK"); strip.barBg:SetColorTexture(1, 1, 1, 0.12); strip.barBg:SetHeight(4)
    strip.barBg:SetPoint("TOPLEFT", STRIP_PAD, -STRIP_TOP - 21); strip.barBg:SetPoint("TOPRIGHT", -STRIP_PAD, -STRIP_TOP - 21)
    strip.bar = strip:CreateTexture(nil, "ARTWORK", nil, 1); strip.bar:SetHeight(4); strip.bar:SetPoint("TOPLEFT", strip.barBg, "TOPLEFT")
  end
  local okW, w = pcall(d.GetWidth, d)
  w = okW and ns.isNum(w) and w > 120 and w or 340
  local okS, strata = pcall(d.GetFrameStrata, d)
  if okS and ns.isStr(strata) then pcall(strip.SetFrameStrata, strip, strata) end
  local okC, sc = pcall(d.GetEffectiveScale, d)
  local okU, us = pcall(UIParent.GetEffectiveScale, UIParent)
  if okC and okU and ns.isNum(sc) and ns.isNum(us) and us > 0 and sc > 0 then pcall(strip.SetScale, strip, sc / us) end
  -- (juste sous la fenêtre du jeu dans l'ordre d'affichage : son bord du bas recouvre le haut du bandeau)
  local okL, lvl = pcall(d.GetFrameLevel, d)
  if okL and ns.isNum(lvl) then pcall(strip.SetFrameLevel, strip, math.max(1, lvl - 2)) end
  strip:ClearAllPoints(); strip:SetPoint("TOP", d, "BOTTOM", 0, STRIP_UNDER)
  local hot = rd.left <= 20
  strip.label:SetText(ns.FrEn("Temps pour entrer", "Time to enter"))
  strip.time:SetText((hot and "|cffff4040" or "|cffffd100") .. clock(rd.left) .. "|r")
  strip.bar:SetColorTexture(hot and 1 or 0.62, hot and 0.25 or 0.86, hot and 0.25 or 0.38, 0.95)
  strip.bar:SetWidth(math.max(1, (w - STRIP_PAD * 2) * math.min(1, rd.left / math.max(1, rd.total))))
  -- Tes chiffres ici : seulement ceux qu'on connaît
  local n = 0
  local s = queueStats(rd.name)
  if s and s.n > 0 then
    n = n + 1
    stripRow(n, ns.FrEn("Tes parties ici", "Your games here"), s.known > 0
      and string.format(ns.FrEn("%d jouées · %d %% gagnées", "%d played · %d%% won"), s.n, math.floor(s.w / s.known * 100 + 0.5))
      or string.format(ns.FrEn("%d jouées", "%d played"), s.n))
    if s.dur then n = n + 1; stripRow(n, ns.FrEn("Durée moyenne", "Average length"), minutes(s.dur * 60)) end
    if s.honorGame and s.honorGame > 0 then n = n + 1; stripRow(n, ns.FrEn("Honneur par partie", "Honor per game"), plus(s.honorGame)) end
  end
  -- (aujourd'hui : ici d'abord, puis tous les champs de bataille, chacun dit lequel)
  local all, here = ns.BGToday(s and s.map)
  if here then n = n + 1; stripRow(n, ns.FrEn("Aujourd'hui ici", "Today here"), winsText(here)) end
  if all and not (here and here.n == all.n) then n = n + 1; stripRow(n, ns.FrEn("Aujourd'hui, partout", "Today, everywhere"), winsText(all)) end
  for i = n + 1, #strip.lines do strip.lines[i]:Hide(); strip.lines[i].v:Hide() end
  strip:SetSize(w, STRIP_TOP + 29 + n * 16 + (n > 0 and 4 or 0) + STRIP_BOTTOM)
  strip:Show()
  return true
end
ns._BGReadyStrip = function() return strip end -- (tests)
drawLive = function()
  local on = ns.ConfortOn and ns:ConfortOn("bgStats") and ns:ConfortOn("bgLive")
  local qs = on and not cur and queues() or {}
  local rd = on and not cur and ready() or nil
  -- (place prête et fenêtre du jeu ouverte : tout est dans son bandeau, pas de deuxième fenêtre)
  if readyStrip(rd) then
    if live then live:Hide() end
    if not liveTick then liveTick = C_Timer.NewTicker(1, drawLive) end
    return
  end
  if not on or (not cur and #qs == 0 and not rd) then
    liveClosed = false; if live then live:Hide() end
    if liveTick then liveTick:Cancel(); liveTick = nil end
    return
  end
  live = live or buildLive()
  if liveClosed then return end
  -- En partie avec l'aide ouverte : les gains sont dans sa fenêtre, une seule fenêtre à l'écran
  if cur and ns.BGHelperShown and ns.BGHelperShown() then
    live:Hide()
    if not liveTick then liveTick = C_Timer.NewTicker(1, drawLive) end
    return
  end
  live:Paint()
  local st = store()
  if cur then
    local now = GetTime and GetTime() or 0
    local h1, hk = honorNow()
    local p1 = pointsNow()
    local mk1, rp1 = marksNow()
    live.title:SetText((cur.name or ns.Tr("Champ de bataille")) .. (cur.call and (" · " .. ns.Tr("appel aux armes")) or ""))
    if not cur.done then cur.run = runTime() or cur.run end
    -- (la durée moyenne de tes parties ici à côté, en gris, comme l'attente en file)
    if cur.avg == nil then cur.avg = ns.BGAverage(cur.map) or false end
    live.right:SetText(clock(cur.run or (cur.done or now) - cur.t0) .. (cur.avg and ("  |cff9a9a9a/ " .. minutes(cur.avg * 60) .. "|r") or ""))
    -- (l'honneur toujours ; le reste seulement quand il a bougé)
    local n = 1
    local bh, hidden = boardHonor()
    liveRow(1, ns.Tr("Honneur"), hidden and "" or plus(best(cur.h0 and h1 and hk == cur.hk and h1 - cur.h0 or nil, bh)))
    if hidden then pcall(live.lines[1].v.SetFormattedText, live.lines[1].v, "+%d", bh) end
    local function add(label, v) if v and v > 0 then n = n + 1; liveRow(n, ns.Tr(label), plus(v)) end end
    add("Rang", cur.p0 and p1 and p1 - cur.p0)
    add("Marques", cur.m0 and mk1 and mk1 - cur.m0)
    add("Réputation", cur.r0 and rp1 and rp1 - cur.r0)
    local all, here = ns.BGToday(cur.map)
    if here then n = n + 1; liveRow(n, ns.FrEn("Aujourd'hui ici", "Today here"), winsText(here)) end
    if all and not (here and here.n == all.n) then n = n + 1; liveRow(n, ns.FrEn("Aujourd'hui, partout", "Today, everywhere"), winsText(all)) end
    fitLive(n)
  elseif rd then
    -- Une place t'attend : son compte à rebours passe devant les files (rouge sous 20 secondes), la barre se vide
    live.title:SetText(ns.Tr("Place prête :") .. " " .. rd.name)
    live.right:SetText((rd.left <= 20 and "|cffff4040" or "|cffffd100") .. clock(rd.left) .. "|r")
    liveRow(1, ns.Tr("Pour entrer"), string.format(ns.Tr(rd.left >= 2 and "encore %d secondes" or "encore %d seconde"), math.floor(rd.left)))
    fitLive(1)
    liveBar(math.min(1, rd.left / rd.total))
  elseif #qs == 1 then
    local q = qs[1]
    -- Une seule ligne (19/12/2026 : « moyen d'encore optimiser ? et ne pas mettre le ~ ») : temps passé / attente
    -- estimée (celle du jeu, sinon ta moyenne notée), et une fine barre qui se remplit vers l'attente estimée
    local waited = q.waited or (queued[q.i] and time() - queued[q.i].t) or 0
    local w = st and st.wait[q.name]
    if w and ((w.n or 0) == 0 or (w.sec or 0) < w.n * 5) then w = nil end
    local est = q.est or (w and w.sec / w.n)
    live.title:SetText(ns.Tr("En file :") .. " " .. q.name)
    live.right:SetText(clock(waited) .. (est and ("  |cff9a9a9a/ " .. minutes(est) .. "|r") or ""))
    -- Tes chiffres sur ce champ de bataille (19/12/2026 : « stats de victoire défaite, moyenne de temps de partie,
    -- honneur et points gagnés ? ») : victoires et défaites, durée moyenne, honneur et points de rang par partie
    local x = queueStats(q.name)
    -- (victoires et défaites depuis toujours, d'après le jeu, si elles en disent plus que les parties notées)
    local life = ns.BGLifetime(mapOfName(q.name))
    local rec = (life and (not x or life.n >= x.n)) and life or x
    local rows = 0
    if rec then
      rows = 1
      local l = rec.n - rec.w
      liveRow(1, string.format(ns.Tr(rec.w > 1 and "%d victoires" or "%d victoire"), rec.w) .. " · " .. string.format(ns.Tr(l > 1 and "%d défaites" or "%d défaite"), l),
        x and ns.BGLengthText(x.map, x.dur) or "")
    end
    if x then
      rows = 2
      local gain = {}
      if x.honorGame then gain[#gain + 1] = int(x.honorGame) .. " " .. ns.Tr("honneur") end
      local pts = x.ptsGame or x.ptsExp
      if pts and pts > 0 then gain[#gain + 1] = int(pts) .. " " .. ns.Tr("points de rang") end
      if #gain > 0 then liveRow(2, ns.Tr("Par partie"), table.concat(gain, " · ")) else rows = 1 end
    end
    fitLive(rows)
    liveBar(est and est > 0 and math.min(1, waited / est) or nil)
  else
    -- Plusieurs files : une ligne chacune, avec le temps passé et l'attente estimée
    live.title:SetText(string.format(ns.Tr("En file : %d champs de bataille"), #qs))
    live.right:SetText("")
    for n, q in ipairs(qs) do
      local w = st and st.wait[q.name]
      local est = q.est and minutes(q.est) or (w and w.n > 0 and w.sec >= w.n * 5 and minutes(w.sec / w.n)) or "?"
      liveRow(n, q.name, clock(q.waited or (queued[q.i] and time() - queued[q.i].t) or 0) .. "  ·  " .. est)
    end
    fitLive(#qs)
  end
  if cur or (not rd and #qs ~= 1) then liveBar(nil) end
  liveArt(cur and cur.map or (rd and mapOfName(rd.name)) or (#qs == 1 and mapOfName(qs[1].name)) or nil)
  live:Show()
  if not liveTick then liveTick = C_Timer.NewTicker(1, drawLive) end
end
ns._BGLive = function() drawLive(); return live end -- (tests)
ns._BGLiveArt = function() return liveTex, liveFile end -- (tests)
ns._BGLiveBar = function() return barFg end -- (tests)

-- Honneur près du plafond (option « Honneur près du plafond ») : un avertissement à l'écran en passant les 90 %, de
-- nouveau seulement après être redescendu en dessous
local capWarned = false
local function honorCapCheck()
  if not (ns.ConfortOn and ns:ConfortOn("honorCap")) then return end
  local p = ns.PvPInfo and select(2, pcall(ns.PvPInfo, ns))
  if type(p) ~= "table" or not (num(p.honor) and num(p.honorMax)) then return end
  local near = p.honor >= p.honorMax * 0.9
  if near and not capWarned and ns.Notice then
    ns.Notice(string.format(ns.Tr("Honneur presque au plafond : %s / %s. Dépense-le, sinon ce que tu gagnes sera perdu."),
      ns.BigNum(p.honor), ns.BigNum(p.honorMax)))
  end
  capWarned = near
end
ns._HonorCapCheck = honorCapCheck -- (tests)
local f = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_ENTERING_WORLD", "ZONE_CHANGED_NEW_AREA", "UPDATE_BATTLEFIELD_STATUS", "PVP_MATCH_COMPLETE", "CURRENCY_DISPLAY_UPDATE",
  "UPDATE_BATTLEFIELD_SCORE", "QUEST_LOG_UPDATE" }) do pcall(f.RegisterEvent, f, e) end
f:SetScript("OnEvent", function(_, event)
  if event == "CURRENCY_DISPLAY_UPDATE" then honorCapCheck() return end
  if event == "QUEST_LOG_UPDATE" then
    if ns.ConfortOn and ns:ConfortOn("bgWeekly") then weeklyNotice(false) end
    return
  end
  if event == "PLAYER_ENTERING_WORLD" or event == "ZONE_CHANGED_NEW_AREA" then
    local was = cur
    look()
    if cur and not was then weeklyNotice(true, cur.name) end
  else
    if event == "UPDATE_BATTLEFIELD_STATUS" then readQueues() end
    if cur then over() end
  end
  drawLive()
end)
if ns.ConfortWhen then ns.ConfortWhen({ "bgStats", "bgLive" }, function() drawLive() end) end

-- Pour la page JcJ : un champ de bataille par ligne, le plus rentable d'abord.
-- { map, name, n, w, winPct, min (ton temps moyen dedans), dur (durée moyenne d'une partie d'après le jeu, nil si
-- jamais lue), durN (parties mesurées), honorH, ptsH (par heure, nil si jamais lu), best = "honor"/"pts" }
function ns:BGStats()
  local s = store()
  local out = {}
  if not s then return out end
  local ca = ns.CallToArms and select(2, pcall(ns.CallToArms, ns))
  local callMap = type(ca) == "table" and ca.map or nil
  for _, src in ipairs({ { s.maps, false }, { s.callMaps or {}, true } }) do
  for map, m in pairs(src[1]) do
    if type(m) == "table" and (m.n or 0) > 0 then
      local known = math.max(0, m.n - (m.u or 0))
      local x = { map = map, name = m.name or ("n° " .. map), n = m.n, w = m.w or 0, known = known, winPct = known > 0 and (m.w or 0) / known * 100 or 0,
        min = m.sec / m.n / 60, dur = (m.gn or 0) > 0 and m.gsec / m.gn / 60 or nil, durN = m.gn or 0, call = src[2] or nil, callWeek = map == callMap or nil }
      if (m.hn or 0) > 0 and (m.hsec or 0) > 0 then x.honorH = m.honor / m.hsec * 3600; x.honorGame = m.honor / m.hn end
      if (m.pn or 0) > 0 and (m.psec or 0) > 0 then x.ptsH = m.pts / m.psec * 3600; x.ptsGame = m.pts / m.pn end
      if (m.mn or 0) > 0 then x.marksGame = m.marks / m.mn end
      if (m.rn or 0) > 0 and (m.rsec or 0) > 0 then x.repH = m.rep / m.rsec * 3600 end
      local wt = s.wait[x.name]
      if type(wt) == "table" and (wt.n or 0) > 0 and (wt.sec or 0) >= wt.n * 5 then x.waitMin = wt.sec / wt.n / 60 end
      x.repGame = (m.rn or 0) > 0 and m.rep / m.rn or nil
      -- Attendu par partie : les points de rang d'une victoire et d'une défaite (ns.BGGamePoints), aucun dans la vallée
      -- d'Alterac ; 3 marques par victoire, 1 par défaite (guide JcJ Wowhead du 16/12/2026)
      local wr = x.winPct / 100
      x.ptsExp = expPts(map, wr, src[2])
      x.marksExp = wr * 3 + (1 - wr) * 1
      -- Par heure, file comprise : chaque partie compte aussi le temps passé en file avant elle
      local w = (x.waitMin or 0) * 60
      if (m.hn or 0) > 0 and (m.hsec or 0) > 0 then x.honorHQ = m.honor / (m.hsec + w * m.hn) * 3600 end
      if (m.pn or 0) > 0 and (m.psec or 0) > 0 then x.ptsHQ = m.pts / (m.psec + w * m.pn) * 3600 end
      if x.marksGame then x.marksHQ = x.marksGame * 3600 / (m.sec / m.n + w) end
      x.cycleMin = x.min + w / 60
      if x.cycleMin > 0 then x.ptsExpH = x.ptsExp * 60 / x.cycleMin end
      if not x.marksGame then x.marksGame, x.marksGuess = x.marksExp, true end
      out[#out + 1] = x
    end
  end
  end
  -- Ce que rapporte chaque champ de bataille cette semaine : celui de l'appel aux armes avec ses parties d'appel (sans
  -- elles, ses parties ordinaires), les autres avec leurs parties ordinaires
  local callSeen = {}
  for _, x in ipairs(out) do if x.call then callSeen[x.map] = true end end
  for _, x in ipairs(out) do
    if x.callWeek then x.current = x.call or not callSeen[x.map] or nil else x.current = not x.call or nil end
  end
  -- Quête de la semaine pas encore rendue : sa prochaine partie rapporte aussi l'honneur de la quête
  local q = ns.BGWeekly and ns:BGWeekly()
  if q and q.bg and q.honor and not q.done then
    for _, x in ipairs(out) do
      if x.current and x.name:lower() == q.bg:lower() and x.honorGame and x.min > 0 then
        x.weeklyHonor = q.honor
        x.honorH = (x.honorGame + q.honor) / (x.min / 60)
      end
    end
  end
  for _, x in ipairs(out) do
    if x.weeklyHonor and x.cycleMin > 0 then x.honorHQ = (x.honorGame + x.weeklyHonor) * 60 / x.cycleMin end
  end
  table.sort(out, function(a, b)
    if (a.current or false) ~= (b.current or false) then return a.current or false end
    local ah, bh = a.honorHQ or a.honorH or -1, b.honorHQ or b.honorH or -1
    if ah ~= bh then return ah > bh end
    return a.n > b.n
  end)
  local bh, bp
  for _, x in ipairs(out) do
    local hx, px = x.current and (x.honorHQ or x.honorH), x.current and (x.ptsHQ or x.ptsH)
    if hx and (not bh or hx > (bh.honorHQ or bh.honorH)) then bh = x end
    if px and (not bp or px > (bp.ptsHQ or bp.ptsH)) then bp = x end
  end
  if bh then bh.bestHonor = true end
  if bp then bp.bestPts = true end
  return out, s.last
end
-- Tes chiffres par partie : moyennes ({ n, kb, hk, deaths, dmg, heal }), records ({ [clé] = { v, map, t } }) et
-- dernières parties
function ns:BGMine()
  local s = store()
  if not (s and s.tot and (s.tot.n or 0) > 0) then return nil end
  local avg = { n = s.tot.n }
  for _, k in ipairs(SCORE_KEYS) do avg[k] = (s.tot[k] or 0) / s.tot.n end
  return avg, s.best or {}, s.last
end
-- Parties d'aujourd'hui et de cette semaine (lundi au dimanche) : { n, w, honor }
function ns:BGDays()
  local s = store()
  local today, week = { n = 0, w = 0, honor = 0 }, { n = 0, w = 0, honor = 0 }
  if not s then return today, week end
  local t = date("*t")
  local monday = date("%Y-%m-%d", time() - ((t.wday + 5) % 7) * 86400)
  local key = date("%Y-%m-%d")
  for k, d in pairs(s.days) do
    if type(d) == "table" and k >= monday then
      week.n, week.w, week.honor = week.n + (d.n or 0), week.w + (d.w or 0), week.honor + (d.honor or 0)
      if k == key then today.n, today.w, today.honor = d.n or 0, d.w or 0, d.honor or 0 end
    end
  end
  return today, week
end
function ns:BGStatsClear()
  if ns.db and ns.db.bgStats and ns.charKey then ns.db.bgStats[ns.charKey] = nil end
  cur = nil
end
-- (tests)
ns._BGLook, ns._BGOver = look, over
end

---------------------------------------------------------------------------
-- Rang moyen des deux camps, dit au raid au début de la partie (23/12/2026, « envoyer un message sur /raid pour donner le rang
-- moyen de la Horde et de l'Alliance quand ils sont connus tous les deux »). Une fois par partie, et une seule fois pour le raid
-- si plusieurs joueurs l'ont allumé. Le jeu ferme le chat aux addons une fois la partie lancée (InChatMessagingLockdown) :
-- c'est donc pendant l'attente devant les portes ; trop tard, rien n'est tenté.
---------------------------------------------------------------------------
-- (26/12/2026, « le message en début de bg ne fonctionne pas » : la sauvegarde disait « locked », le jeu avait déjà fermé
-- le chat quand l'addon s'est décidé. Il attend donc moins les retardataires, 8 s au lieu de 20, regarde le chat
-- dès le début, et note où en était la partie pour savoir, la prochaine fois, quand le jeu ferme.)
local SAY_WAIT, SAY_LATE = 8, 180 -- secondes : attente des derniers joueurs ; partie trop avancée
local heardAt -- le même message, vu dans la discussion
local function sayLocked()
  local ok, v = pcall(C_ChatInfo and C_ChatInfo.InChatMessagingLockdown or function() end)
  return ok and v == true
end
function ns._BGRankSay(game, t, size)
  if game.said then return end
  local H, A = game.teams and game.teams[0], game.teams and game.teams[1]
  local okD, dur = pcall(C_PvP and C_PvP.GetActiveMatchDuration or function() end)
  dur = okD and ns.isNum(dur) and dur or nil
  -- (pourquoi, et où en était la partie : secondes depuis l'entrée, durée du match, joueurs lus de chaque camp)
  local function done(why)
    game.said = why
    ns.db.bgRankSay = { map = game.map, t = time(), why = why, since = math.floor(t - game.started), dur = dur and math.floor(dur) or nil,
      h = H and H.rn or 0, a = A and A.rn or 0 }
  end
  -- (même partie après un /reload)
  local was = ns.db.bgRankSay
  if type(was) == "table" and was.map == game.map and was.why == "sent" and time() - (was.t or 0) < 240 then game.said = "sent"; return end
  if heardAt and t - heardAt < 240 and heardAt >= game.started - 1 then done("heard"); return end
  if dur and dur > SAY_LATE or t - game.started > 600 then done("late"); return end
  -- (chat fermé par le jeu : rien n'est tenté, ni maintenant ni plus tard dans cette partie)
  if sayLocked() then done("locked"); return end
  if not (H and A and H.rn > 0 and A.rn > 0) then return end
  game.bothAt = game.bothAt or t
  -- Presque tout le monde est là, ou assez attendu ; un petit décalage au hasard, pour ne pas parler à deux
  local full = size and H.rn >= size * 0.8 and A.rn >= size * 0.8
  if not full and t - game.bothAt < SAY_WAIT then return end
  game.sayAt = game.sayAt or t + math.random(0, 30) / 10
  if t < game.sayAt then return end
  if ns.Restricted() then return end -- (combat ou match engagé : au passage suivant, tant que le chat reste ouvert)
  local ch, send = ns.GroupChannel(), (C_ChatInfo and C_ChatInfo.SendChatMessage) or SendChatMessage
  if not (ch and send) then return end
  local msg = string.format(ns.FrEn("Rang moyen : Horde %.1f · Alliance %.1f", "Average rank: Horde %.1f · Alliance %.1f"), H.rs / H.rn, A.rs / A.rn)
  done(pcall(send, msg, ch) and "sent" or "refused")
end
local sayEv = CreateFrame("Frame")
for _, e in ipairs({ "CHAT_MSG_INSTANCE_CHAT", "CHAT_MSG_INSTANCE_CHAT_LEADER", "CHAT_MSG_RAID", "CHAT_MSG_RAID_LEADER" }) do pcall(sayEv.RegisterEvent, sayEv, e) end
sayEv:SetScript("OnEvent", function(_, _, text)
  if ns.isStr(text) and (text:find("^Rang moyen : Horde ") or text:find("^Average rank: Horde ")) then heardAt = GetTime() end
end)
