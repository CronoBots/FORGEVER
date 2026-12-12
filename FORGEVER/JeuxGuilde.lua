local ADDON, ns = ...

-- Jeux entre membres de la guilde : Death Roll, Haut/Bas et Morpion, pour passer le temps ensemble. Rien n'est jamais mis
-- en jeu : on compte seulement les parties gagnées (historique par personnage). Comportement étudié dans OneForAll
-- (GPL-3), écrit ici pour FORGEVER.
--  * À deux : invitation, puis messages cachés chuchotés à l'autre joueur seulement (préfixe « WFOJ »).
--  * Tables à plusieurs (Death Roll et Haut/Bas, jusqu'à 10 joueurs) : messages cachés au canal de la guilde, un seul
--    envoi pour toute la table. Une table ouverte est annoncée à la guilde : on la rejoint d'un clic. L'hôte (le premier
--    assis) accepte les joueurs, lance les parties et sort celui qui ne lance pas à temps ; s'il s'en va, le suivant
--    prend la table.
--  * Au plus 5 messages d'un coup puis 1 par seconde. Seuls les membres de la guilde sont écoutés.
--  * Dés : le vrai /rand du jeu, lancé par le clic du joueur ; son résultat est lu dans la ligne que le jeu affiche. Le
--    serveur tire le nombre : l'addon ne peut ni le choisir ni le relancer.
--  * Chacun des deux addons suit la partie et refuse un coup impossible (mauvais tour, case prise, nombre trop grand).

ns.ConfortDefine("social", "Jeux", {
  { key = "guildGames", label = "Jeux entre membres de la guilde", desc = "Death Roll, Haut/Bas et Morpion, à deux ou jusqu'à dix autour d'une table. Aussi avec /wfo jeux.", def = false, ofa = "guildGames", both = true,
    tip = "L'autre joueur doit avoir activé cette option lui aussi. Les dés sont ceux du jeu : chaque lancer s'affiche comme un /rand.",
    more = { { key = "guildGamesOpen", kind = "action", button = "Jouer…", run = function() ns:ShowGuildGames() end } } },
})

local PREFIX, PROTO = "WFOJ", "1"
local INVITE, TURN, ROLL, QUIET = 30, 120, 8, 1800 -- secondes : invitation, tour, lancer, « pas maintenant »
local active = false
local S               -- partie : { id, game, foe, state = "ask" | "play" | "over", round, n, first, g, log, wins, again, result }
local asked           -- invitation reçue : { id, game, from }
local rolling         -- lancer attendu : { max }
local notice          -- dernière nouvelle, montrée sur l'accueil
local quietUntil, lastAsk, lastBye = 0, {}, {}
local win, pop, draw

local function now() return GetTime() end
local function short(full) return ns.ShortName(full) end
local function first(full) return ns.FirstName(ns.ShortName(full)) end
local function inFight() return (InCombatLockdown and InCombatLockdown()) or (IsInInstance and IsInInstance() and true) or false end

---------------------------------------------------------------------------
-- Règles. play(g, mine, v) : nil = coup impossible, "next", "win", "lose" ou "draw" (vu de ce joueur)
---------------------------------------------------------------------------
local LINES = { { 1, 2, 3 }, { 4, 5, 6 }, { 7, 8, 9 }, { 1, 4, 7 }, { 2, 5, 8 }, { 3, 6, 9 }, { 1, 5, 9 }, { 3, 5, 7 } }
local ORDER = { "D", "H", "M" }
local GAMES = {
  D = { label = "Death Roll", rule = "Chacun lance le dé, de 1 au dernier résultat. On part de 1000. Celui qui tombe sur 1 a perdu.",
    new = function() return { max = 1000 } end,
    roll = function(g) return g.max end,
    info = function(g) return "Prochain lancer : de 1 à " .. g.max end,
    play = function(g, mine, v)
      if v < 1 or v > g.max then return nil end
      g.max = v
      if v == 1 then return mine and "lose" or "win" end
      return "next"
    end },
  H = { label = "Haut/Bas", rule = "Chacun lance le dé, de 1 à 100 : le plus haut gagne la manche. Le premier à deux manches a gagné.",
    new = function() return { me = false, foe = false, a = 0, b = 0 } end,
    roll = function() return 100 end,
    info = function(g) return "Manches gagnées : " .. g.a .. " – " .. g.b end,
    play = function(g, mine, v)
      if v < 1 or v > 100 then return nil end
      g[mine and "me" or "foe"] = v
      if g.me and g.foe then
        if g.me > g.foe then g.a = g.a + 1 elseif g.foe > g.me then g.b = g.b + 1 end -- (égalité : manche à refaire)
        g.me, g.foe = false, false
        if g.a == 2 then return "win" elseif g.b == 2 then return "lose" end
      end
      return "next"
    end },
  M = { label = "Morpion", rule = "Chacun son tour, pose ton signe. Le premier à en aligner trois a gagné.",
    new = function() return { cells = {}, n = 0 } end,
    play = function(g, mine, v)
      if v < 1 or v > 9 or g.cells[v] then return nil end
      local who = mine and "me" or "foe"
      g.cells[v], g.n = who, g.n + 1
      for _, l in ipairs(LINES) do
        if g.cells[l[1]] == who and g.cells[l[2]] == who and g.cells[l[3]] == who then g.line = l; return mine and "win" or "lose" end
      end
      return g.n == 9 and "draw" or "next"
    end },
}

---------------------------------------------------------------------------
-- Envoi : petite file d'attente, jamais plus vite que ce que le serveur accepte
---------------------------------------------------------------------------
local BURST = 5
local LOCKED = Enum and Enum.SendAddonMessageResult and Enum.SendAddonMessageResult.AddOnMessageLockdown or 11
local out, tokens, tokensT, running = {}, BURST, 0, false
local pump
local function later(d) C_Timer.After(d, function() pump(d) end) end
pump = function(waited)
  local t = now()
  while out[1] and t - out[1].t > out[1].keep do table.remove(out, 1) end -- trop vieux : la partie a changé depuis
  if #out == 0 then running = false return end
  running = true
  tokens = math.min(BURST, tokens + math.max(t - tokensT, waited or 0)); tokensT = t
  if tokens < 1 then later(1) return end
  local m = out[1]
  local ok, res
  if m.guild then ok, res = pcall(C_ChatInfo.SendAddonMessage, PREFIX, m.text, "GUILD")
  else ok, res = pcall(C_ChatInfo.SendAddonMessage, PREFIX, m.text, "WHISPER", m.to) end
  -- Messages d'addons suspendus par le jeu (boss, JcJ), ou refus passager : le message attend son tour
  if ok and res == LOCKED then later(5) return end
  if ok and (res == false or (type(res) == "number" and res ~= 0)) and m.tries < 4 then
    m.tries = m.tries + 1; tokens = 0
    later(1)
    return
  end
  table.remove(out, 1); tokens = tokens - 1
  later(0.2)
end
local function send(to, kind, id, ...)
  local parts = { PROTO, kind, id, ... }
  for i = 1, #parts do parts[i] = tostring(parts[i]) end
  out[#out + 1] = { to = short(to), text = table.concat(parts, "~"), t = now(), tries = 0, keep = kind == "P" and TURN or INVITE }
  if not running then pump() end
end
-- À toute la guilde (tables à plusieurs) : chacun garde ce qui le concerne
local function gsend(kind, id, ...)
  local parts = { PROTO, kind, id, ... }
  for i = 1, #parts do parts[i] = tostring(parts[i]) end
  out[#out + 1] = { guild = true, text = table.concat(parts, "~"), t = now(), tries = 0, keep = TURN }
  if not running then pump() end
end

---------------------------------------------------------------------------
-- Historique : parties gagnées, perdues, nulles par jeu, et les 20 dernières (par personnage)
---------------------------------------------------------------------------
local function statsDB()
  local db = ns.db
  db.gameStats = db.gameStats or {}
  local k = ns.charKey or "?"
  db.gameStats[k] = db.gameStats[k] or { by = {}, log = {} }
  return db.gameStats[k]
end
-- res : "win" | "lose" | "draw" | "played" (à plusieurs, ni premier ni dernier) ; with : prénoms des autres joueurs
local function record(game, res, with)
  local st = statsDB()
  local x = st.by[game] or { w = 0, l = 0, d = 0, n = 0 }
  st.by[game] = x
  x.n = x.n + 1
  if res == "win" then x.w = x.w + 1 elseif res == "lose" then x.l = x.l + 1 elseif res == "draw" then x.d = x.d + 1 end
  table.insert(st.log, 1, { t = time(), g = game, r = res, with = with })
  while #st.log > 20 do table.remove(st.log) end
end

---------------------------------------------------------------------------
-- Partie
---------------------------------------------------------------------------
-- Une seule échéance à la fois : réponse à l'invitation, puis chaque tour
local token = 0
local function disarm() token = token + 1 end
local function arm(sec, fn)
  token = token + 1
  local t = token
  C_Timer.After(sec, function() if t == token then fn() end end)
end
local function myTurn() return S and S.state == "play" and (S.n % 2 == 0) == S.first end
local rollFrame
local function stopRoll()
  rolling = nil
  if rollFrame then rollFrame:UnregisterEvent("CHAT_MSG_SYSTEM") end
end
-- Fin de la rencontre : why = texte montré sur l'accueil ; tell = prévenir l'autre
local function leave(why, tell)
  local s = S
  if not s then return end
  S, notice = nil, why
  disarm(); stopRoll()
  if tell then send(s.foe, "C", s.id) end
  if why and not (win and win:IsShown()) then ns.Notice(why) end
  draw()
end
local function armTurn()
  local mine = myTurn()
  -- Un peu plus longtemps pour l'autre : son dernier message peut être en route
  arm(TURN + (mine and 0 or 10), function()
    leave(mine and "Tu n'as pas joué à temps : la partie est arrêtée." or (first(S.foe) .. " ne répond plus : la partie est arrêtée."), true)
  end)
end
local function begin(round, iStart)
  S.state, S.round, S.n, S.first = "play", round, 0, iStart
  S.g, S.log, S.again, S.result = GAMES[S.game].new(), {}, {}, nil
  notice = nil
  stopRoll(); armTurn(); draw()
end
-- Un coup, de moi (mine) ou de l'autre : refusé s'il est impossible
local function move(mine, v)
  if not S or S.state ~= "play" or myTurn() ~= mine then return false end
  if not v or v ~= math.floor(v) then return false end
  local max = GAMES[S.game].roll and GAMES[S.game].roll(S.g) or nil
  local r = GAMES[S.game].play(S.g, mine, v)
  if not r then return false end
  if mine then send(S.foe, "P", S.id, S.round, S.n, v) end
  S.log[#S.log + 1] = { mine = mine, v = v, max = max }
  S.n = S.n + 1
  if r == "next" then armTurn()
  else
    S.state, S.result = "over", r
    if r == "win" then S.wins.me = S.wins.me + 1 elseif r == "lose" then S.wins.foe = S.wins.foe + 1 end
    record(S.game, r, first(S.foe))
    -- Personne ne relance : la place se libère toute seule
    arm(TURN, function() leave(nil, true) end)
  end
  if not mine and not (win and win:IsShown()) then
    ns.Notice(S.state == "over" and (first(S.foe) .. " a joué : la partie est finie. /wfo jeux pour voir le résultat.") or (first(S.foe) .. " a joué, c'est ton tour. /wfo jeux pour rouvrir la partie."))
  end
  draw()
  return true
end
local function rematch()
  if S and S.again.me and S.again.foe then begin(S.round + 1, not S.first) end -- chacun commence à son tour
end
local function playAgain()
  if not S or S.state ~= "over" or S.again.me then return end
  S.again.me = true
  send(S.foe, "N", S.id, S.round + 1)
  rematch(); draw()
end

local function invite(full)
  if not active or S or asked or TBL then return end
  S = { id = string.format("%d%04d", math.random(1, 9999), math.random(0, 9999)), game = ns.db.jeu or "D", foe = full, state = "ask", wins = { me = 0, foe = 0 } }
  notice = nil
  send(full, "I", S.id, S.game)
  arm(INVITE + 2, function() leave(first(S.foe) .. " n'a pas répondu. Cette option est peut-être coupée de son côté.", true) end)
  draw()
end

---------------------------------------------------------------------------
-- Tables à plusieurs : Death Roll et Haut/Bas, jusqu'à 10 joueurs, au canal de la guilde
---------------------------------------------------------------------------
local SEATS = 10
local TBL            -- { id, game, host, seats = { noms }, state = "open" | "play" | "over", round, g, log, res, joining }
local others = {}    -- tables ouvertes des autres : [hôte] = { id, game, n, phase, t }
local lastQ = -99
-- Règles à plusieurs (sur les noms, dans l'ordre de jeu g.order). play : nil = lancer impossible, "next" ou "over"
local function extremes(rolls, names)
  local best, worst, hi, lo = -1, 1e9, {}, {}
  for _, n in ipairs(names) do local v = rolls[n]; if v then if v > best then best = v end; if v < worst then worst = v end end end
  for _, n in ipairs(names) do local v = rolls[n]; if v == best then hi[#hi + 1] = n end; if v == worst then lo[#lo + 1] = n end end
  return hi, lo, best, worst
end
local function needList(g) local t = {}; for _, n in ipairs(g.order) do if g.need[n] then t[#t + 1] = n end end return t end
local function reroll(g, names)
  g.need, g.rolls, g.sub = {}, {}, g.sub + 1
  for _, n in ipairs(names) do g.need[n] = true end
  return "next"
end
-- Le dernier : le plus petit du premier lancer (hors gagnant) ; égalité : ceux-là relancent
local function lowPhase(g)
  local names = {}
  for _, n in ipairs(g.order) do if n ~= g.win and g.first[n] then names[#names + 1] = n end end
  local _, lo = extremes(g.first, names)
  if #lo <= 1 then g.lose = lo[1]; return "over" end
  g.phase = "low"
  return reroll(g, lo)
end
local function hlResolve(g)
  local names = needList(g)
  if #names == 0 then g.phase = "all"; return reroll(g, g.order) end
  for _, n in ipairs(names) do if not g.rolls[n] then return "next" end end
  local hi, lo, best, worst = extremes(g.rolls, names)
  if g.phase == "all" then
    if best == worst then return reroll(g, names) end -- tous à égalité : tout le monde relance
    g.first = {}
    for k, v in pairs(g.rolls) do g.first[k] = v end
    if #hi > 1 then g.phase = "high"; return reroll(g, hi) end
    g.win = hi[1]
    return lowPhase(g)
  elseif g.phase == "high" then
    if #hi > 1 then return reroll(g, hi) end
    g.win = hi[1]
    return lowPhase(g)
  end
  if #lo > 1 then return reroll(g, lo) end
  g.lose = lo[1]
  return "over"
end
local function without(list, name) for i, n in ipairs(list) do if n == name then table.remove(list, i) return i end end end
local MULTI = {
  D = { rule = "Chacun son tour, de 1 au dernier résultat. On part de 1000. Celui qui tombe sur 1 a perdu.",
    new = function(order) return { order = order, max = 1000, turn = 1, k = 0 } end,
    step = function(g) return g.k end,
    range = function(g) return g.max end,
    waits = function(g, n) return g.order[g.turn] == n end,
    play = function(g, n, v)
      if v < 1 or v > g.max then return nil end
      g.k = g.k + 1
      if v == 1 then g.lose, g.win = n, g.last; return "over" end
      g.max, g.last = v, n
      g.turn = g.turn % #g.order + 1
      return "next"
    end,
    drop = function(g, n)
      local i = without(g.order, n)
      if not i then return "next" end
      if i < g.turn then g.turn = g.turn - 1 end
      if g.turn > #g.order then g.turn = 1 end
      if g.last == n then g.last = nil end
      if #g.order < 2 then g.win = g.order[1]; return "over" end
      return "next"
    end },
  H = { rule = "Tout le monde lance de 1 à 100 : le plus haut gagne, le plus bas perd. Égalité : ceux-là relancent.",
    new = function(order)
      local g = { order = order, phase = "all", need = {}, rolls = {}, sub = 0 }
      for _, n in ipairs(order) do g.need[n] = true end
      return g
    end,
    step = function(g) return g.sub end,
    range = function() return 100 end,
    waits = function(g, n) return g.need[n] and not g.rolls[n] or false end,
    play = function(g, n, v)
      if v < 1 or v > 100 then return nil end
      g.rolls[n] = v
      return hlResolve(g)
    end,
    drop = function(g, n)
      if not without(g.order, n) then return "next" end
      g.need[n], g.rolls[n] = nil, nil
      if g.first then g.first[n] = nil end
      if g.win == n then g.win = nil end
      if #g.order < 2 then g.win = g.order[1]; return "over" end
      return hlResolve(g)
    end },
}
local function me() return ns.GuildMe() end
local function seatOf(name) for i, n in ipairs(TBL and TBL.seats or {}) do if n == name then return i end end end
local function isHost() return TBL ~= nil and TBL.host == me() end
local function inGame(name) if TBL and TBL.g then for _, n in ipairs(TBL.g.order) do if n == name then return true end end end return false end
local function announce()
  if not isHost() or TBL.joining then return end
  gsend("T", TBL.id, TBL.game, #TBL.seats, TBL.state == "play" and "p" or "o")
end
-- Les places, de l'hôte à toute la table (255 caractères par message : en deux morceaux si besoin)
local function sendSeats()
  if not isHost() then return end
  local a, b, len = {}, {}, 0
  for _, n in ipairs(TBL.seats) do
    len = len + #n + 1
    if len < 200 then a[#a + 1] = n else b[#b + 1] = n end
  end
  gsend("W", TBL.id, "1", TBL.game, table.concat(a, ","))
  if #b > 0 then gsend("W", TBL.id, "2", TBL.game, table.concat(b, ",")) end
end
local function firstNames(list)
  local t = {}
  for _, n in ipairs(list) do if n ~= me() then t[#t + 1] = first(n) end end
  return table.concat(t, ", ")
end
local armTable
local function tableOver()
  local g = TBL.g
  TBL.state, TBL.res = "over", { win = g.win, lose = g.lose }
  disarm(); stopRoll()
  if inGame(me()) then record(TBL.game, (g.win == me() and "win") or (g.lose == me() and "lose") or "played", firstNames(g.order)) end
  announce()
end
local function after(r)
  if r == "over" then tableOver() else armTable() end
  if TBL.state == "play" and MULTI[TBL.game].waits(TBL.g, me()) and not (win and win:IsShown()) then
    ns.Notice("C'est à toi de lancer le dé. /wfo jeux pour rouvrir la table.")
  end
  draw()
end
-- Un lancer à la table (le mien ou celui d'un autre) : refusé s'il est impossible
local function tableMove(name, v)
  local G = TBL and MULTI[TBL.game]
  if not G or TBL.state ~= "play" or not G.waits(TBL.g, name) or not v or v ~= math.floor(v) then return false end
  local max = G.range(TBL.g)
  local r = G.play(TBL.g, name, v)
  if not r then return false end
  TBL.log[#TBL.log + 1] = { who = name, v = v, max = max }
  after(r)
  return true
end
local function startGame(round)
  local order = {}
  for _, n in ipairs(TBL.seats) do order[#order + 1] = n end
  -- Celui qui commence change à chaque partie
  for _ = 1, (round - 1) % #order do table.insert(order, table.remove(order, 1)) end
  TBL.state, TBL.round, TBL.g, TBL.log, TBL.res = "play", round, MULTI[TBL.game].new(order), {}, nil
  notice = nil
  stopRoll()
  after("next")
  announce()
end
-- Quelqu'un quitte la table (lui-même, ou sorti par l'hôte s'il n'a pas lancé à temps)
local function dropSeat(name, quit)
  if not seatOf(name) then return end
  without(TBL.seats, name)
  if name == me() then
    if TBL.state == "play" and inGame(name) then record(TBL.game, "lose", firstNames(TBL.g.order)) end
    TBL = nil
    notice = not quit and "Tu n'as pas lancé à temps : tu as quitté la table." or nil
    disarm(); stopRoll()
    if notice and not (win and win:IsShown()) then ns.Notice(notice) end
    draw()
    return
  end
  if name == TBL.host then TBL.host = TBL.seats[1] end
  if TBL.state == "play" and inGame(name) then after(MULTI[TBL.game].drop(TBL.g, name)) end
  if TBL and isHost() then announce() end
  draw()
end
-- L'hôte sort ceux qui n'ont pas lancé à temps
armTable = function()
  arm(TURN, function()
    if not (TBL and TBL.state == "play" and isHost()) then return end
    local late = {}
    for _, n in ipairs(TBL.g.order) do if MULTI[TBL.game].waits(TBL.g, n) then late[#late + 1] = n end end
    for _, n in ipairs(late) do gsend("K", TBL.id, n); dropSeat(n, false) end
  end)
end
local function openTable()
  if not active or S or asked or TBL or not MULTI[ns.db.jeu or "D"] then return end
  TBL = { id = string.format("%d%04d", math.random(1, 9999), math.random(0, 9999)), game = ns.db.jeu or "D", host = me(), seats = { me() }, state = "open", round = 0, log = {} }
  notice = nil
  announce(); draw()
end
local function joinTable(host)
  local t = others[host]
  if not active or S or asked or TBL or not t or t.phase == "p" then return end
  TBL = { id = t.id, game = t.game, host = host, seats = { host }, state = "open", round = 0, log = {}, joining = true }
  gsend("J", t.id)
  local mine = TBL
  -- Pas de place (table complète, fermée ou partie lancée entre-temps)
  C_Timer.After(10, function()
    if TBL == mine and TBL.joining then TBL = nil; notice = "Cette table n'a plus de place pour l'instant."; draw() end
  end)
  draw()
end
local function hostStart()
  if not (isHost() and #TBL.seats >= 2 and TBL.state ~= "play") then return end
  local r = TBL.round + 1
  sendSeats()
  gsend("G", TBL.id, r)
  startGame(r)
end
local function leaveTable(why)
  if not TBL then return end
  local t = TBL
  if not t.joining then
    if t.state == "play" and inGame(me()) then record(t.game, "lose", firstNames(t.g.order)) end
    gsend("L", t.id)
    if #t.seats <= 1 and isHost() then gsend("X", t.id) end
  end
  TBL, notice = nil, why
  disarm(); stopRoll()
  draw()
end
local function inviteToTable(full)
  if not (isHost() and TBL.state ~= "play") or seatOf(full) then return end
  gsend("V", TBL.id, TBL.game, full)
  ns.Notice(string.format(ns.FrEn("Invitation envoyée à %s.", "Invitation sent to %s."), first(full)))
end
local function tableRolled(v)
  local G = MULTI[TBL.game]
  local step = G.step(TBL.g)
  if tableMove(me(), v) then gsend("R", TBL.id, TBL.round, step, v) end
end
-- Messages de la guilde : tables annoncées, et la table où je suis assis
local closePop, showPop
local function receiveTable(text, from)
  local proto, kind, id, rest = text:match("^(%d+)~(%a)~(%w+)~?(.*)$")
  if proto ~= PROTO or not id or #id > 12 then return end
  if kind == "T" then
    local game, n, ph = rest:match("^(%a)~(%d+)~(%a)$")
    if MULTI[game or ""] then others[from] = { id = id, game = game, n = tonumber(n), phase = ph, t = now() } end
    if win and win:IsShown() and not S and not TBL then draw() end
    return
  elseif kind == "X" or (kind == "L" and others[from] and others[from].id == id) then
    if others[from] and others[from].id == id then others[from] = nil; if win and win:IsShown() and not S and not TBL then draw() end end
    if kind == "X" then return end
  elseif kind == "Q" then
    if isHost() and not TBL.joining then C_Timer.After(math.random() * 2, function() if isHost() then announce() end end) end
    return
  elseif kind == "V" then
    local game, who = rest:match("^(%a)~(.+)$")
    if who ~= me() or not MULTI[game or ""] then return end
    local t = now()
    if t - (lastAsk[from] or -99) < 10 or S or asked or TBL or inFight() or t < quietUntil then return end
    lastAsk[from] = t
    others[from] = { id = id, game = game, n = (others[from] and others[from].n) or 1, phase = "o", t = t }
    local a = { id = id, game = game, from = from, tbl = true }
    asked = a
    showPop()
    C_Timer.After(INVITE, function() if asked == a then asked = nil; if pop then pop:Hide() end end end)
    return
  end
  if not TBL or TBL.id ~= id then return end
  if kind == "J" then
    if isHost() and not seatOf(from) and TBL.state ~= "play" and #TBL.seats < SEATS then
      TBL.seats[#TBL.seats + 1] = from
      sendSeats(); announce(); draw()
      if not (win and win:IsShown()) then ns.Notice(first(from) .. " s'est assis à ta table. /wfo jeux pour la voir.") end
    end
  elseif kind == "W" then
    local part, game, list = rest:match("^(%d)~(%a)~(.*)$")
    if from ~= TBL.host or not MULTI[game or ""] then return end
    if part == "1" then TBL.seats = {} end
    for n in list:gmatch("[^,]+") do if not seatOf(n) then TBL.seats[#TBL.seats + 1] = n end end
    TBL.game = game
    if TBL.joining and seatOf(me()) then TBL.joining = nil; notice = nil end
    draw()
  elseif kind == "G" then
    if from == TBL.host and not TBL.joining and seatOf(me()) then startGame(tonumber(rest) or (TBL.round + 1)) end
  elseif kind == "R" then
    local round, step, v = rest:match("^(%d+)~(%d+)~(%d+)$")
    if TBL.state == "play" and tonumber(round) == TBL.round and tonumber(step) == MULTI[TBL.game].step(TBL.g) then tableMove(from, tonumber(v)) end
  elseif kind == "L" then
    dropSeat(from, true)
  elseif kind == "K" then
    if from == TBL.host then dropSeat(rest, false) end
  end
end
-- Tables annoncées encore là : l'hôte est en ligne, et on en a eu des nouvelles il y a moins d'une heure
local function openTables()
  local list, roster = {}, ns:GuildRoster()
  for host, t in pairs(others) do
    local r = roster[host]
    if not r or not r.online or now() - t.t > 3600 then others[host] = nil
    else list[#list + 1] = { host = host, t = t } end
  end
  table.sort(list, function(a, b) if (a.t.phase == "o") ~= (b.t.phase == "o") then return a.t.phase == "o" end return a.host < b.host end)
  return list
end
function ns.GuildGamesOpenTables()
  if not active then return 0 end
  local n = 0
  for _, x in ipairs(openTables()) do if x.t.phase == "o" then n = n + 1 end end
  return n
end

---------------------------------------------------------------------------
-- Dés : /rand du jeu
---------------------------------------------------------------------------
-- « %s obtient un %d (%d-%d). » selon la langue du client ; certaines numérotent les champs (%1$s)
local rollPat, rollOrder
local function parseRoll(line)
  if not rollPat then
    local fmt = ns.isStr(_G.RANDOM_ROLL_RESULT) and _G.RANDOM_ROLL_RESULT or "%s obtient un %d (%d-%d)."
    rollOrder = {}
    local p = fmt:gsub("%%(%d?)%$?([sd])", function(n, k)
      rollOrder[#rollOrder + 1] = tonumber(n) or (#rollOrder + 1)
      return k == "s" and "\1" or "\2"
    end)
    p = p:gsub("[%^%$%(%)%%%.%[%]%*%+%-%?]", "%%%0"):gsub("\1", "(.+)"):gsub("\2", "(%%d+)")
    rollPat = "^" .. p
  end
  local m = { line:match(rollPat) }
  if #m < 4 then return nil end
  local f = {}
  for i, v in ipairs(m) do f[rollOrder[i] or i] = v end
  return f[1], tonumber(f[2]), tonumber(f[3]), tonumber(f[4])
end
local function isMe(name)
  return name == UnitName("player") or name == short(ns.GuildMe()) or ns.GuildFullName(name) == ns.GuildMe()
end
local function onRoll(line)
  if not (rolling and ns.isStr(line)) then return end
  local name, v, lo, hi = parseRoll(line)
  if not name or lo ~= 1 or hi ~= rolling.max or not isMe(name) then return end
  stopRoll()
  if TBL then tableRolled(v) else move(true, v) end
end
local function rollDice()
  local max
  if TBL then
    -- À la table : seulement quand on attend mon lancer
    if TBL.state ~= "play" or not MULTI[TBL.game].waits(TBL.g, me()) then return end
    max = MULTI[TBL.game].range(TBL.g)
  else
    local r = S and GAMES[S.game].roll
    if not r or not myTurn() then return end
    max = r(S.g)
  end
  if rolling then return end
  local mine = { max = max }
  rolling = mine
  if not rollFrame then
    rollFrame = CreateFrame("Frame")
    rollFrame:SetScript("OnEvent", function(_, _, line) onRoll(line) end)
  end
  rollFrame:RegisterEvent("CHAT_MSG_SYSTEM") -- écouté seulement le temps du lancer
  RandomRoll(1, mine.max)
  C_Timer.After(ROLL, function()
    if rolling ~= mine then return end
    stopRoll()
    ns.Notice("Le jeu n'a pas donné le résultat du dé. Relance-le.")
    draw()
  end)
  draw()
end

---------------------------------------------------------------------------
-- Réception
---------------------------------------------------------------------------
local REFUSED = { b = " est occupé en ce moment.", n = " ne veut pas jouer pour l'instant.", v = " n'a pas la même version de FORGEVER : mettez-la à jour tous les deux." }
local function answer(yes, reason)
  local a = asked
  if not a then return end
  asked = nil
  closePop()
  -- Invitation à une table : on la rejoint (refus : rien à dire, l'hôte attend d'autres joueurs)
  if a.tbl then
    if yes then joinTable(a.from); if not (win and win:IsShown()) then ns:ShowGuildGames() end end
    return
  end
  if not yes then send(a.from, "R", a.id, reason or "n") return end
  S = { id = a.id, game = a.game, foe = a.from, state = "ask", wins = { me = 0, foe = 0 } }
  send(a.from, "A", a.id)
  begin(1, true) -- l'invité commence
  if not (win and win:IsShown()) then ns:ShowGuildGames() end
end
local function receive(textIn, from)
  local proto, kind, id, rest = textIn:match("^(%d+)~(%a)~(%w+)~?(.*)$")
  if not proto or #id > 12 then return end
  local mine = S and S.id == id and S.foe == from
  if kind == "I" then
    local t = now()
    if t - (lastAsk[from] or -99) < 10 then return end -- invitations répétées : ignorées
    lastAsk[from] = t
    if proto ~= PROTO or not GAMES[rest] then send(from, "R", id, "v") return end
    if S or asked or TBL or inFight() or t < quietUntil then send(from, "R", id, "b") return end
    local a = { id = id, game = rest, from = from }
    asked = a
    showPop()
    C_Timer.After(INVITE, function() if asked == a then asked = nil; closePop() end end)
    return
  end
  if proto ~= PROTO then return end
  if kind == "C" then
    if asked and asked.id == id and asked.from == from then asked = nil; closePop()
    elseif mine then leave(S.state == "over" and (first(from) .. " a quitté la table.") or (first(from) .. " a arrêté la partie."), false) end
  elseif kind == "A" then
    if mine and S.state == "ask" then begin(1, false); if not (win and win:IsShown()) then ns.Notice(first(from) .. " a accepté ta partie. /wfo jeux pour jouer.") end end
  elseif kind == "R" then
    if mine and S.state == "ask" then leave(first(from) .. (REFUSED[rest] or REFUSED.n), false) end
  elseif kind == "P" then
    if not mine then
      -- Partie oubliée ici (interface rechargée) : l'autre n'attend pas pour rien
      if now() - (lastBye[from] or -99) > 10 then lastBye[from] = now(); send(from, "C", id) end
      return
    end
    local round, n, v = rest:match("^(%d+)~(%d+)~(%d+)$")
    if tonumber(round) == S.round and tonumber(n) == S.n then move(false, tonumber(v)) end
  elseif kind == "N" then
    if mine and S.state == "over" and tonumber(rest) == S.round + 1 then S.again.foe = true; rematch(); draw() end
  end
end
local function onMessage(prefix, msg, channel, sender)
  if not active or not (ns.isStr(prefix) and prefix == PREFIX) then return end
  if not (ns.isStr(msg) and ns.isStr(channel) and ns.isStr(sender)) or (channel ~= "WHISPER" and channel ~= "GUILD") then return end
  local from = ns.GuildFullName(sender)
  if not from or from == ns.GuildMe() or not ns:GuildRoster()[from] then return end
  if channel == "GUILD" then receiveTable(msg, from) else receive(msg, from) end
end

ns.ConfortEvent("guildGames", "CHAT_MSG_ADDON", function(_, ...) onMessage(...) end)
ns.ConfortEvent("guildGames", "PLAYER_REGEN_DISABLED", function() if asked then answer(false, "b") end end)
-- Liste de la guilde relue : l'hôte libère les places de ceux qui se sont déconnectés ; l'hôte lui-même déconnecté, chacun
-- à la table le retire de son côté et la place suivante devient l'hôte (la même chez tous : les places sont les mêmes)
local function rosterChanged()
  if not TBL or TBL.joining then return end
  local roster = ns:GuildRoster()
  if not isHost() then
    local r = roster[TBL.host]
    if not (r and not r.online) then return end
    dropSeat(TBL.host, false)
    if not (TBL and isHost()) then return end
    if TBL.state == "play" then armTable() end
  end
  local gone = {}
  for _, n in ipairs(TBL.seats) do local r = roster[n]; if n ~= me() and r and not r.online then gone[#gone + 1] = n end end
  for _, n in ipairs(gone) do gsend("K", TBL.id, n); dropSeat(n, false) end
end
ns.ConfortEvent("guildGames", "GUILD_ROSTER_UPDATE", function()
  rosterChanged()
  if win and win:IsShown() and not S then draw() end
end)
ns.ConfortWhen("guildGames", function(on)
  active = on
  if on then pcall(C_ChatInfo.RegisterAddonMessagePrefix, PREFIX) return end
  if asked then answer(false, "n") end
  leave(nil, true)
  leaveTable()
  others = {}
  if win then win:Hide() end
end)

---------------------------------------------------------------------------
-- Fenêtre
---------------------------------------------------------------------------
local W, H, ROW, ROWS = 420, 480, 32, 8
local CELL = 70
local TOP = 146 -- (haut de la liste)
-- Membres en ligne, ceux dont l'espace guilde connaît la fiche (ils ont donc FORGEVER) d'abord
local function mates()
  local list, me = {}, ns.GuildMe()
  local known = ns.GuildLoaded and ns.GuildLoaded() and ns:GuildMembers() or {}
  for name, r in pairs(ns:GuildRoster()) do
    if r.online and name ~= me then list[#list + 1] = { name = name, r = r, has = known[name] ~= nil } end
  end
  table.sort(list, function(a, b) if a.has ~= b.has then return a.has end return a.name < b.name end)
  return list
end
local function makeRow(E, i)
  local r = CreateFrame("Frame", nil, win)
  r:SetSize(W - 28, ROW - 3); r:SetPoint("TOPLEFT", 14, -TOP - (i - 1) * ROW)
  r.box = E.box(r, "BACKGROUND", 6)
  r.icon = r:CreateTexture(nil, "ARTWORK"); r.icon:SetSize(20, 20); r.icon:SetPoint("LEFT", 6, 0); r.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  r.go = E.makeButton(r, "Inviter", 80, 22, function() if r.act then r.act() elseif r.name then invite(r.name) end end); r.go:SetPoint("RIGHT", -4, 0)
  r.label = E.text(r, "GameFontHighlight", 12, "medium"); r.label:SetPoint("LEFT", r.icon, "RIGHT", 8, 0); r.label:SetWordWrap(false)
  r.zone = E.text(r, "GameFontHighlightSmall", 11); r.zone:SetPoint("RIGHT", r.go, "LEFT", -8, 0); r.zone:SetJustifyH("RIGHT"); r.zone:SetWordWrap(false); r.zone:SetWidth(130)
  return r
end
-- Inviter à ma table : les membres en ligne pas encore assis
local function inviteMenu(anchor)
  local E, list = ns.HubEnv, {}
  for _, x in ipairs(mates()) do
    if not seatOf(x.name) then list[#list + 1] = { x.name, short(x.name) .. (x.has and "" or "   |cff8a94a6" .. ns.FrEn("FORGEVER pas vu", "FORGEVER not seen") .. "|r") } end
  end
  if #list == 0 then ns.Notice("Aucun autre membre en ligne pour l'instant.") return end
  E.openChoiceMenu(anchor, list, function(v) inviteToTable(v) end)
end

local function build()
  local E = ns.HubEnv
  local f = CreateFrame("Frame", "FORGEVERJeux", UIParent)
  f:SetSize(W, H); f:SetPoint("CENTER", 0, 40); f:SetFrameStrata("DIALOG"); f:EnableMouse(true); f:SetClampedToScreen(true)
  f.box = E.box(f, "BACKGROUND", 10)
  f:SetMovable(true); f:RegisterForDrag("LeftButton"); f:SetScript("OnDragStart", f.StartMoving); f:SetScript("OnDragStop", f.StopMovingOrSizing)
  f.title = E.text(f, "GameFontNormal", 14, "bold"); f.title:SetPoint("TOPLEFT", 14, -13); f.title:SetText("Jeux de la guilde")
  f.close = E.makeButton(f, "×", 26, 24, function() f:Hide() end, "ghost"); f.close:SetPoint("TOPRIGHT", -8, -8)
  f.inv = E.makeButton(f, "Inviter…", 90, 24, function(self) inviteMenu(self) end); f.inv:SetPoint("TOPRIGHT", -40, -8)
  -- Accueil : choix du jeu, règle, tables ouvertes, membres à inviter, tes parties
  f.tabs = {}
  for i, k in ipairs(ORDER) do
    local b = E.makeButton(f, GAMES[k].label, 126, 26, function() ns.db.jeu = k; notice = nil; draw() end, "seg")
    b:SetPoint("TOPLEFT", 14 + (i - 1) * 132, -42); b.game = k
    f.tabs[i] = b
  end
  f.rule = E.text(f, "GameFontHighlightSmall", 12); f.rule:SetPoint("TOPLEFT", 16, -76); f.rule:SetWidth(W - 32)
  f.open = E.makeButton(f, "Ouvrir une table à plusieurs", 220, 24, openTable); f.open:SetPoint("TOPLEFT", 14, -112)
  f.open.tip = "Jusqu'à 10 joueurs. Ta table est annoncée à la guilde : chacun peut la rejoindre."
  f.hist = E.text(f, "GameFontHighlightSmall", 11); f.hist:SetPoint("BOTTOMLEFT", 16, 36); f.hist:SetWidth(W - 32)
  f.news = E.text(f, "GameFontHighlightSmall", 12, "medium"); f.news:SetPoint("BOTTOMLEFT", 16, 16); f.news:SetWidth(W - 32)
  f.none = E.text(f, "GameFontHighlight", 12); f.none:SetPoint("TOPLEFT", 16, -TOP - 8); f.none:SetWidth(W - 32)
  f.rows, f.off = {}, 0
  f:EnableMouseWheel(true)
  f:SetScript("OnMouseWheel", function(_, d) f.off = f.off - d; draw() end)
  -- Partie : score, tour, dé ou grille
  f.score = E.text(f, "GameFontNormal", 14, "bold"); f.score:SetPoint("TOP", 0, -50); f.score:SetJustifyH("CENTER"); f.score:SetWidth(W - 40)
  f.turn = E.text(f, "GameFontHighlight", 13, "medium"); f.turn:SetPoint("TOP", 0, -76); f.turn:SetJustifyH("CENTER"); f.turn:SetWidth(W - 40)
  f.big = E.text(f, "GameFontNormal", 52, "bold"); f.big:SetPoint("TOP", 0, -112); f.big:SetJustifyH("CENTER")
  f.info = E.text(f, "GameFontHighlightSmall", 12); f.info:SetJustifyH("CENTER"); f.info:SetWidth(W - 40)
  f.log = E.text(f, "GameFontHighlightSmall", 12); f.log:SetPoint("TOP", 0, -256); f.log:SetJustifyH("CENTER"); f.log:SetWidth(W - 40)
  f.roll = E.makeButton(f, "", 200, 32, rollDice, "primary")
  f.cells = {}
  for i = 1, 9 do
    local c = E.makeButton(f, "", CELL, CELL, function() move(true, i) end, "cell")
    c:SetPoint("TOPLEFT", (W - 3 * CELL - 12) / 2 + ((i - 1) % 3) * (CELL + 6), -110 - math.floor((i - 1) / 3) * (CELL + 6))
    E.setFont(c.text, "bold", 34)
    f.cells[i] = c
  end
  f.again = E.makeButton(f, "Rejouer", 130, 28, function() if TBL then hostStart() else playAgain() end end, "primary"); f.again:SetPoint("BOTTOMRIGHT", f, "BOTTOM", -5, 14)
  f.quit = E.makeButton(f, "", 130, 28, function() if TBL then leaveTable() else leave(nil, true) end end); f.quit:SetPoint("BOTTOMLEFT", f, "BOTTOM", 5, 14)
  f:Hide()
  if UISpecialFrames then table.insert(UISpecialFrames, "FORGEVERJeux") end -- Échap ferme ; la partie continue
  win = f
end

-- Tes parties du jeu choisi
local function histText(game)
  local x = statsDB().by[game]
  if not x or x.n == 0 then return "" end
  local t = { ns.N(x.w, "gagnée", "gagnées"), ns.N(x.l, "perdue", "perdues") }
  if x.d > 0 then t[#t + 1] = ns.N(x.d, "nulle", "nulles") end
  return string.format(ns.FrEn("Tes parties : %s · %s au total", "Your games: %s · %s in all"), table.concat(t, " · "), x.n)
end
local function seatStatus(n)
  local g = TBL.g
  if TBL.state == "open" or not g then return "" end
  if not inGame(n) then return "prochaine partie" end
  if TBL.state == "over" then
    if TBL.res and TBL.res.win == n then return "|cff4dff66" .. ns.Tr("gagne") .. "|r" end
    if TBL.res and TBL.res.lose == n then return "|cffff5959" .. ns.Tr("perd") .. "|r" end
  end
  if TBL.state == "play" and MULTI[TBL.game].waits(g, n) then return "|cffffd100" .. ns.Tr("doit lancer") .. "|r" end
  local v
  if TBL.game == "H" then v = g.rolls[n] or (g.first and g.first[n])
  else for i = #TBL.log, 1, -1 do if TBL.log[i].who == n then v = TBL.log[i].v break end end end
  return v and tostring(v) or ""
end
local function who(n) return n == me() and ns.Tr("toi") or first(n) end
local function drawTable(f, E, s, a)
  local G, g = MULTI[TBL.game], TBL.g
  f.score:SetText(string.format(ns.FrEn("%s · table de %s (%d/%d)", "%s · %s's table (%d/%d)"), GAMES[TBL.game].label, first(TBL.host), #TBL.seats, SEATS))
  local mine = TBL.state == "play" and G.waits(g, me())
  local t
  if TBL.joining then t = "Demande envoyée…"
  elseif TBL.state == "open" then t = isHost() and "Invite des joueurs, puis commence (deux au moins)." or "En attente de l'hôte…"
  elseif TBL.state == "over" then
    t = string.format(ns.FrEn("Gagnant : %s · perdant : %s", "Winner: %s · loser: %s"), g.win and who(g.win) or "—", g.lose and who(g.lose) or "—")
    if not isHost() then t = t .. "\n" .. ns.Tr("L'hôte peut relancer une partie.") end
  elseif rolling then t = "Le dé roule…"
  elseif mine then t = "À toi de lancer !"
  elseif TBL.game == "D" then t = string.format(ns.FrEn("Au tour de %s…", "%s's turn…"), first(g.order[g.turn]))
  elseif g.phase == "high" then t = "Égalité en tête : ils relancent."
  elseif g.phase == "low" then t = "Égalité en bas : ils relancent."
  else t = "Tout le monde lance…" end
  f.turn:SetText(t)
  f.info:ClearAllPoints(); f.info:SetPoint("TOP", 0, -112)
  f.info:SetShown(true)
  f.info:SetText(TBL.state == "play" and TBL.game == "D" and string.format(ns.FrEn("Prochain lancer : de 1 à %d", "Next roll: from 1 to %d"), g.max) or G.rule)
  f.info:SetTextColor(E.rgb(s.muted))
  f.roll:ClearAllPoints(); f.roll:SetPoint("BOTTOM", 0, 52)
  f.roll:SetShown(mine)
  if mine then f.roll.text:SetText(ns.Tr("Lancer le dé") .. " (1-" .. G.range(g) .. ")"); f.roll:SetUsable(not rolling) end
  f.again:SetShown(isHost() and TBL.state ~= "play")
  f.again.text:SetText(TBL.state == "open" and ns.Tr("Commencer") or ns.Tr("Rejouer")); f.again:SetUsable(#TBL.seats >= 2); f.again:Restyle()
  f.inv:SetShown(isHost() and TBL.state ~= "play"); f.inv:Restyle()
  f.quit.text:SetText(ns.Tr("Quitter la table")); f.quit:Restyle(); f.quit:Show()
end

draw = function()
  if not (win and win:IsShown()) then return end
  local E, f = ns.HubEnv, win
  local s, a = E.skin(), E.accent()
  f.box:SetColors(s.panel, s.border); f.title:SetTextColor(E.rgb(a)); f.close:Restyle()
  local home, play = not S and not TBL, S and S.state ~= "ask" or false
  local G = S and GAMES[S.game]
  -- Accueil
  local game = ns.db.jeu or "D"
  for _, b in ipairs(f.tabs) do b:SetActive(b.game == game); b:SetShown(home) end
  f.rule:SetShown(home); f.rule:SetText(GAMES[game] and GAMES[game].rule or ""); f.rule:SetTextColor(E.rgb(s.text))
  f.open:SetShown(home and MULTI[game] ~= nil); f.open:Restyle()
  f.news:SetShown(home); f.news:SetText(notice or ""); f.news:SetTextColor(E.rgb(a))
  f.hist:SetShown(home); f.hist:SetText(home and histText(game) or ""); f.hist:SetTextColor(E.rgb(s.muted))
  f.inv:SetShown(false)
  local list = {}
  if home then
    for _, x in ipairs(openTables()) do list[#list + 1] = { tbl = x } end
    for _, x in ipairs(mates()) do list[#list + 1] = x end
  elseif TBL then
    for _, n in ipairs(TBL.seats) do list[#list + 1] = { seat = n } end
  end
  f.off = math.max(0, math.min(f.off, #list - ROWS))
  f.none:SetShown(home and #list == 0)
  f.none:SetText("Aucun autre membre en ligne pour l'instant."); f.none:SetTextColor(E.rgb(s.muted))
  local roster = ns:GuildRoster()
  for i = 1, ROWS do
    local x, r = list[f.off + i], f.rows[i]
    if x then
      if not r then r = makeRow(E, i); f.rows[i] = r end
      r.box:SetColors(s.row, s.border); r.go.tip = false
      if x.tbl then
        local t = x.tbl.t
        r.name, r.act = false, function() joinTable(x.tbl.host) end
        r.icon:SetTexture("Interface\\Icons\\INV_Misc_Dice_02"); r.icon:SetAlpha(1)
        r.label:SetText(string.format(ns.FrEn("Table de %s · %s", "%s's table · %s"), first(x.tbl.host), GAMES[t.game].label)); r.label:SetTextColor(E.rgb(a))
        r.zone:SetText(t.phase == "p" and ns.Tr("partie en cours") or (t.n .. " / " .. SEATS)); r.zone:SetTextColor(E.rgb(s.muted))
        r.go:SetLabel(ns.Tr("Rejoindre")); r.go:SetUsable(t.phase ~= "p"); r.go:Show()
      elseif x.seat then
        local rr = roster[x.seat] or {}
        r.name, r.act = false, false
        r.icon:SetTexture(E.classIcon(rr.class)); r.icon:SetAlpha(1)
        r.label:SetText((x.seat == me() and ns.Tr("Toi") or short(x.seat)) .. (x.seat == TBL.host and ("  |cff8a94a6" .. ns.Tr("hôte") .. "|r") or ""))
        r.label:SetTextColor(E.rgb(rr.class and E.classColor(rr.class) or s.text))
        r.zone:SetText(seatStatus(x.seat)); r.zone:SetTextColor(E.rgb(s.text))
        r.go:Hide()
      else
        r.name, r.act = x.name, false
        r.icon:SetTexture(E.classIcon(x.r.class))
        r.label:SetText(short(x.name)); r.label:SetTextColor(E.rgb(x.has and E.classColor(x.r.class) or s.muted))
        r.icon:SetAlpha(x.has and 1 or 0.45)
        r.go:SetLabel(ns.Tr("Inviter")); r.go:SetUsable(true); r.go:Show()
        r.go.tip = not x.has and "Ce joueur n'a peut-être pas FORGEVER : sans lui, il ne verra pas ton invitation." or false
        r.zone:SetText(ns.isStr(x.r.zone) and x.r.zone or ""); r.zone:SetTextColor(E.rgb(s.muted))
      end
      r.go:Restyle(); r:Show()
    elseif r then r.name, r.act = false, false; r:Hide() end
  end
  -- Partie
  f.score:SetShown(not home); f.turn:SetShown(not home)
  f.score:SetTextColor(E.rgb(s.text)); f.turn:SetTextColor(E.rgb(a))
  if TBL then
    f.big:Hide(); f.log:Hide()
    for _, c in ipairs(f.cells) do c:Hide() end
    drawTable(f, E, s, a)
    return
  end
  local dice = play and G.roll and true or false
  f.info:ClearAllPoints(); f.info:SetPoint("TOP", 0, -180)
  f.roll:ClearAllPoints(); f.roll:SetPoint("TOP", 0, -208)
  f.big:SetShown(dice); f.info:SetShown(dice); f.log:SetShown(dice)
  f.roll:SetShown(dice and S.state == "play")
  for _, c in ipairs(f.cells) do c:SetShown(play and S.game == "M") end
  f.again:SetShown(play and S.state == "over"); f.quit:SetShown(not home)
  f.again.text:SetText(ns.Tr("Rejouer"))
  if home then return end
  local who = first(S.foe)
  f.quit.text:SetText(S.state == "ask" and "Annuler" or "Quitter"); f.quit:Restyle()
  if S.state == "ask" then
    f.score:SetText(G.label); f.turn:SetText("Invitation envoyée à " .. who .. "…")
    return
  end
  f.score:SetText("Toi " .. S.wins.me .. " · " .. S.wins.foe .. " " .. who)
  local mine = myTurn()
  if S.state == "over" then
    local T = { win = "Gagné !", lose = "Perdu…", draw = "Égalité" }
    f.turn:SetText(T[S.result] .. (S.again.foe and not S.again.me and (" " .. who .. " veut rejouer.") or (S.again.me and (" En attente de " .. who .. "…") or "")))
  else f.turn:SetText(rolling and "Le dé roule…" or (mine and "À toi de jouer !" or ("Au tour de " .. who .. "…"))) end
  f.again:SetUsable(not S.again.me)
  if dice then
    local last = S.log[#S.log]
    f.big:SetText(last and tostring(last.v) or "–"); f.big:SetTextColor(E.rgb(a))
    f.info:SetText(G.info(S.g)); f.info:SetTextColor(E.rgb(s.muted))
    local t = {}
    for i = #S.log, math.max(1, #S.log - 5), -1 do
      local l = S.log[i]
      t[#t + 1] = (l.mine and "Toi" or who) .. " : " .. l.v .. " (1-" .. l.max .. ")"
    end
    f.log:SetText(table.concat(t, "\n")); f.log:SetTextColor(E.rgb(s.muted))
    f.roll.text:SetText("Lancer le dé" .. " (1-" .. G.roll(S.g) .. ")")
    f.roll:SetUsable(mine and not rolling)
  else
    local lit = {}
    for _, i in ipairs(S.g.line or {}) do lit[i] = true end
    for i, c in ipairs(f.cells) do
      local v = S.g.cells[i]
      -- Celui qui commence a les croix
      c.text:SetText(v and ((v == "me") == S.first and "X" or "O") or "")
      c.cellBg, c.cellBorder = lit[i] and s.hover or s.row, lit[i] and a or s.border
      c:SetUsable(mine and not v); c:SetAlpha(1)
      if v then c.text:SetTextColor(E.rgb(v == "me" and a or s.muted)) end
    end
  end
end

function ns:ShowGuildGames()
  if not active then
    if not (ns.PersoLoaded and ns.PersoLoaded()) then
      ns.Notice("Cette fenêtre fait partie de « Mon personnage », qui n'est pas dans ton choix d'utilisation. Pour la changer : /wfo choix.")
      return
    end
    ns.Notice("Active d'abord « Jeux entre membres de la guilde », dans les réglages.")
    ns:ShowSettings("guildGames")
    return
  end
  if win and win:IsShown() then win:Hide() return end
  if not (IsInGuild and IsInGuild()) then ns.Notice("Ces jeux se jouent entre membres d'une guilde : rejoins-en une d'abord.") return end
  if not win then build() end
  if C_GuildInfo and C_GuildInfo.GuildRoster then pcall(C_GuildInfo.GuildRoster) end -- qui est en ligne maintenant
  -- Tables ouvertes : on demande aux hôtes de se signaler (au plus toutes les 10 secondes)
  if now() - lastQ > 10 then lastQ = now(); gsend("Q", "0") end
  win.off = 0
  win:Show()
  draw()
end

---------------------------------------------------------------------------
-- Invitation reçue : une petite fenêtre, jamais en combat ni en donjon (refus « occupé » envoyé tout seul)
---------------------------------------------------------------------------
closePop = function() if pop then pop:Hide() end end
showPop = function()
  local E = ns.HubEnv
  if not pop then
    local f = CreateFrame("Frame", "FORGEVERJeuxInvitation", UIParent)
    f:SetSize(340, 112); f:SetPoint("TOP", 0, -150); f:SetFrameStrata("DIALOG"); f:EnableMouse(true)
    f.box = E.box(f, "BACKGROUND", 10)
    f.title = E.text(f, "GameFontNormal", 14, "bold"); f.title:SetPoint("TOPLEFT", 14, -12)
    f.msg = E.text(f, "GameFontHighlight", 12); f.msg:SetPoint("TOPLEFT", 14, -36); f.msg:SetWidth(312)
    f.yes = E.makeButton(f, "Jouer", 90, 26, function() answer(true) end, "primary"); f.yes:SetPoint("BOTTOMLEFT", 14, 12)
    f.no = E.makeButton(f, "Non merci", 96, 26, function() answer(false) end); f.no:SetPoint("LEFT", f.yes, "RIGHT", 8, 0)
    f.quiet = E.makeButton(f, "Pas maintenant", 110, 26, function() quietUntil = now() + QUIET; answer(false) end, "ghost"); f.quiet:SetPoint("LEFT", f.no, "RIGHT", 4, 0)
    f.quiet.tip = "Plus d'invitation à jouer pendant 30 minutes."
    f:Hide()
    pop = f
  end
  local s = E.skin()
  pop.box:SetColors(s.panel, s.border)
  pop.title:SetText(GAMES[asked.game].label); pop.title:SetTextColor(E.rgb(E.accent()))
  pop.msg:SetText(short(asked.from) .. (asked.tbl and " t'invite à sa table." or " te propose une partie.")); pop.msg:SetTextColor(E.rgb(s.text))
  pop.yes:Restyle(); pop.no:Restyle(); pop.quiet:Restyle()
  pop:Show()
  if PlaySound and SOUNDKIT and SOUNDKIT.IG_PLAYER_INVITE then pcall(PlaySound, SOUNDKIT.IG_PLAYER_INVITE) end
end

ns._Jeux = { prefix = PREFIX, send = send, invite = invite, answer = answer, move = move, roll = rollDice, again = playAgain, leave = leave, parse = parseRoll,
  receive = onMessage, state = function() return S, asked, rolling, notice end,
  open = openTable, join = joinTable, start = hostStart, quitTable = leaveTable, tableInvite = inviteToTable, stats = statsDB,
  tbl = function() return TBL, others end, multi = MULTI, roster = rosterChanged } -- (tests)
