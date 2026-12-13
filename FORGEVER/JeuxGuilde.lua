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
--  * Une table en pleine partie se rejoint aussi : on regarde la partie en cours (l'hôte envoie où elle en est), et on
--    joue la suivante. Le Morpion se joue aussi à une table : deux joueurs à la fois, les autres regardent, puis chacun
--    son tour.
--  * Qui a les jeux allumés : un petit signe à la guilde à l'allumage (« H »), chacun répond en chuchotant (« E »),
--    et « B » au départ. L'hôte voit la réponse de chaque invité (en attente, refusé, occupé, en pause, pas de réponse).
--  * Fenêtre fermée : une petite fenêtre « à toi de jouer », une seule fois par tour. Journal de la table, historique de
--    toutes tes parties, recherche par nom, position de la fenêtre gardée.

-- (côté guilde des réglages depuis le 13/12/2026, avec le bouton « Jeux » du menu de la guilde ; ils tournent aussi en
-- « Guilde seulement », mais pas en « Équipement seulement », sans espace guilde)
ns.ConfortDefine("guilde", "Jeux", {
  { key = "guildGames", label = "Jeux entre membres de la guilde", desc = "Death Roll, Haut/Bas et Morpion, à deux ou jusqu'à dix autour d'une table. Bouton « Jeux » du menu, ou /wfo jeux.", def = false, ofa = "guildGames", both = true,
    tip = "L'autre joueur doit avoir activé cette option lui aussi. Les dés sont ceux du jeu : chaque lancer s'affiche comme un /rand.",
    more = { { key = "guildGamesOpen", kind = "action", button = "Jouer…", run = function() ns:ShowGuildGames() end } } },
}, 30)

local PREFIX, PROTO = "WFOJ", "1"
local INVITE, TURN, ROLL, QUIET = 30, 120, 8, 1800 -- secondes : invitation, tour, lancer, « pas maintenant »
local active = false
local TBL             -- table à plusieurs (plus bas)
local S               -- partie : { id, game, foe, state = "ask" | "play" | "over", round, n, first, g, log, wins, again, result }
local asked           -- invitation reçue : { id, game, from }
local rolling         -- lancer attendu : { max }
local notice          -- dernière nouvelle, montrée sur l'accueil
local quietUntil, lastAsk, lastBye = 0, {}, {}
local win, pop, draw
local present, lastHere, lastHello = {}, {}, -999 -- membres qui ont les jeux allumés : [nom] = dernier signe reçu
local homeView, tableView, query = "main", "main", "" -- accueil « main » ou « hist » ; à la table « main » ou « journal »
local PRESENT_KEEP = 6 * 3600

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
-- Historique : parties gagnées, perdues, nulles par jeu, et les 200 dernières (par personnage)
---------------------------------------------------------------------------
local LOG_MAX = 200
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
  while #st.log > LOG_MAX do table.remove(st.log) end
end
-- Tout effacer (deuxième clic sur le bouton de l'historique)
local function resetStats()
  ns.db.gameStats = ns.db.gameStats or {}
  ns.db.gameStats[ns.charKey or "?"] = { by = {}, log = {} }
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
  -- (Ton tour, fenêtre fermée : la petite fenêtre « à toi de jouer », montrée par draw)
  if not mine and S.state == "over" and not (win and win:IsShown()) then
    ns.Notice(first(S.foe) .. " a joué : la partie est finie. /wfo jeux pour voir le résultat.")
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
-- TBL (déclarée en haut) : { id, game, host, seats = { noms }, state = "open" | "play" | "over", round, g, log, res, joining }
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
-- Où en est une partie, pour celui qui rejoint la table en pleine partie (message « Y ») : chaque joueur par son numéro
-- de place (les places viennent juste avant, message « W »), pour tenir dans un message
local function split(s) local t = {}; for p in (s .. "~"):gmatch("([^~]*)~") do t[#t + 1] = p end return t end
local function idxList(list, idx) local t = {}; for _, n in ipairs(list) do t[#t + 1] = idx[n] or 0 end return table.concat(t, ",") end
local function nameList(s, seats) local t = {}; for i in (s or ""):gmatch("%d+") do local n = seats[tonumber(i)]; if n then t[#t + 1] = n end end return t end
local function idxMap(m, idx) local t = {}; for n, v in pairs(m or {}) do if idx[n] then t[#t + 1] = idx[n] .. "=" .. v end end return table.concat(t, ",") end
local function nameMap(s, seats) local m = {}; for i, v in (s or ""):gmatch("(%d+)=(%d+)") do local n = seats[tonumber(i)]; if n then m[n] = tonumber(v) end end return m end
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
    end,
    save = function(g, idx) return table.concat({ g.k, g.max, g.turn, idx[g.last] or 0, idxList(g.order, idx) }, "~") end,
    load = function(f, seats)
      local order = nameList(f[5], seats)
      local g = { order = order, k = tonumber(f[1]), max = tonumber(f[2]), turn = tonumber(f[3]), last = seats[tonumber(f[4]) or 0] }
      if #order < 2 or not (g.k and g.max and g.turn) or g.turn < 1 or g.turn > #order then return nil end
      return g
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
    end,
    save = function(g, idx)
      return table.concat({ g.sub, g.phase, idxList(g.order, idx), idxList(needList(g), idx), idxMap(g.rolls, idx), g.first and idxMap(g.first, idx) or "-", idx[g.win] or 0 }, "~")
    end,
    load = function(f, seats)
      local order = nameList(f[3], seats)
      local g = { order = order, sub = tonumber(f[1]), phase = f[2], need = {}, rolls = nameMap(f[5], seats), first = f[6] ~= "-" and nameMap(f[6], seats) or nil, win = seats[tonumber(f[7]) or 0] }
      for _, n in ipairs(nameList(f[4], seats)) do g.need[n] = true end
      if #order < 2 or not g.sub or not (g.phase == "all" or g.phase == "high" or g.phase == "low") then return nil end
      return g
    end },
  -- Morpion à une table : deux joueurs à la fois (les deux premières places, qui tournent à chaque partie), les autres
  -- regardent. Cases : 1 = celui qui commence (X), 2 = l'autre (O).
  M = { rule = "Deux joueurs à la fois, chacun son tour : le premier qui aligne trois signes gagne. Les autres regardent, puis jouent à leur tour.",
    new = function(order) return { order = { order[1], order[2] }, cells = {}, turn = 1, k = 0 } end,
    step = function(g) return g.k end,
    range = function() return nil end, -- (pas de dé)
    waits = function(g, n) return #g.order == 2 and g.order[g.turn] == n end,
    play = function(g, n, v)
      if v < 1 or v > 9 or g.cells[v] then return nil end
      local p = g.turn
      g.cells[v], g.k = p, g.k + 1
      for _, l in ipairs(LINES) do
        if g.cells[l[1]] == p and g.cells[l[2]] == p and g.cells[l[3]] == p then g.line, g.win, g.lose = l, n, g.order[3 - p]; return "over" end
      end
      if g.k == 9 then g.draw = true; return "over" end
      g.turn = 3 - p
      return "next"
    end,
    drop = function(g, n)
      local i = (g.order[1] == n and 1) or (g.order[2] == n and 2) or nil
      if not i then return "next" end
      g.win = g.order[3 - i]
      table.remove(g.order, i)
      return "over"
    end,
    save = function(g, idx)
      local c = {}
      for i = 1, 9 do c[i] = g.cells[i] or 0 end
      return table.concat({ g.k, g.turn, idxList(g.order, idx), table.concat(c) }, "~")
    end,
    load = function(f, seats)
      local order = nameList(f[3], seats)
      local g = { order = order, cells = {}, turn = tonumber(f[2]), k = tonumber(f[1]) }
      if #order ~= 2 or not g.k or not (g.turn == 1 or g.turn == 2) or #(f[4] or "") ~= 9 then return nil end
      for i = 1, 9 do local v = tonumber(f[4]:sub(i, i)); if v == 1 or v == 2 then g.cells[i] = v end end
      return g
    end },
}
-- Cases du Morpion, pour le journal
local CELLS = { "en haut à gauche", "en haut", "en haut à droite", "à gauche", "au centre", "à droite", "en bas à gauche", "en bas", "en bas à droite" }
local function me() return ns.GuildMe() end
local function seatOf(name) for i, n in ipairs(TBL and TBL.seats or {}) do if n == name then return i end end end
local function isHost() return TBL ~= nil and TBL.host == me() end
local function inGame(name) if TBL and TBL.g then for _, n in ipairs(TBL.g.order) do if n == name then return true end end end return false end
local function who(n) return n == me() and ns.Tr("toi") or first(n) end
local function Who(n) return n == me() and ns.Tr("Toi") or first(n) end
-- Journal de la table : arrivées, départs, lancers, coups, égalités, résultats (les 40 derniers)
local JOURNAL = 40
local function jot(text)
  if not TBL then return end
  TBL.journal = TBL.journal or {}
  local j = TBL.journal
  j[#j + 1] = text
  while #j > JOURNAL do table.remove(j, 1) end
end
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
-- Où en est la partie, pour celui qui vient de s'asseoir en pleine partie (envoyé juste après les places)
local function sendSnapshot()
  local idx = {}
  for i, n in ipairs(TBL.seats) do idx[n] = i end
  gsend("Y", TBL.id, TBL.round, TBL.game, MULTI[TBL.game].save(TBL.g, idx))
end
local function firstNames(list)
  local t = {}
  for _, n in ipairs(list) do if n ~= me() then t[#t + 1] = first(n) end end
  return table.concat(t, ", ")
end
local armTable
local function tableOver()
  local g = TBL.g
  TBL.state, TBL.res = "over", { win = g.win, lose = g.lose, draw = g.draw }
  disarm(); stopRoll()
  if inGame(me()) then record(TBL.game, (g.win == me() and "win") or (g.lose == me() and "lose") or (g.draw and "draw") or "played", firstNames(g.order)) end
  if g.draw then jot(ns.Tr("Égalité : personne n'a gagné."))
  else jot(string.format(ns.FrEn("Gagnant : %s · perdant : %s", "Winner: %s · loser: %s"), g.win and who(g.win) or "—", g.lose and who(g.lose) or "—")) end
  announce()
end
-- (Ton tour, fenêtre fermée : la petite fenêtre « à toi de jouer », montrée par draw)
local function after(r)
  if r == "over" then tableOver() else armTable() end
  draw()
end
-- Un lancer (ou une case du Morpion) à la table, le mien ou celui d'un autre : refusé s'il est impossible
local function tableMove(name, v)
  local G = TBL and MULTI[TBL.game]
  if not G or TBL.state ~= "play" or not G.waits(TBL.g, name) or not v or v ~= math.floor(v) then return false end
  local max, sub = G.range(TBL.g), TBL.g.sub
  local r = G.play(TBL.g, name, v)
  if not r then return false end
  TBL.log[#TBL.log + 1] = { who = name, v = v, max = max }
  if TBL.game == "M" then jot(Who(name) .. " : " .. ns.Tr(CELLS[v]) .. " (" .. (TBL.g.cells[v] == 1 and "X" or "O") .. ")")
  else jot(Who(name) .. " : " .. v .. ((max and max ~= 100) and (" (1-" .. max .. ")") or "")) end
  -- Haut/Bas : égalité, ceux-là relancent
  if r == "next" and TBL.game == "H" and TBL.g.sub ~= sub then
    local t = {}
    for _, n in ipairs(needList(TBL.g)) do t[#t + 1] = who(n) end
    jot(string.format(ns.FrEn("Égalité : %s relancent.", "Tie: %s roll again."), table.concat(t, ", ")))
  end
  after(r)
  return true
end
local function startGame(round)
  local order = {}
  for _, n in ipairs(TBL.seats) do order[#order + 1] = n end
  -- Celui qui commence change à chaque partie (au Morpion : les deux joueurs aussi, chacun son tour)
  for _ = 1, (round - 1) % #order do table.insert(order, table.remove(order, 1)) end
  TBL.state, TBL.round, TBL.g, TBL.log, TBL.res = "play", round, MULTI[TBL.game].new(order), {}, nil
  notice = nil
  stopRoll()
  local g = TBL.g
  if TBL.game == "M" then jot(string.format(ns.FrEn("Partie %d : X pour %s, O pour %s.", "Game %d: X for %s, O for %s."), round, who(g.order[1]), who(g.order[2])))
  elseif TBL.game == "H" then jot(string.format(ns.FrEn("Partie %d : tout le monde lance.", "Game %d: everyone rolls."), round))
  else jot(string.format(ns.FrEn("Partie %d, premier lancer : %s.", "Game %d, first roll: %s."), round, who(g.order[1]))) end
  after("next")
  announce()
end
-- Quelqu'un quitte la table (lui-même, ou sorti par l'hôte s'il n'a pas lancé à temps ou s'est déconnecté)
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
  jot(string.format(quit and ns.FrEn("%s a quitté la table.", "%s left the table.") or ns.FrEn("%s ne joue plus : sorti de la table.", "%s stopped playing: removed from the table."), first(name)))
  if name == TBL.host then
    TBL.host = TBL.seats[1]
    if TBL.host then jot(TBL.host == me() and ns.Tr("Tu deviens l'hôte de la table.") or string.format(ns.FrEn("%s devient l'hôte.", "%s is the new host."), first(TBL.host))) end
  end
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
-- Assis à une table : la liste de la guilde est redemandée toutes les 30 s (le jeu ne la tient pas à jour tout seul),
-- pour voir partir ceux qui se déconnectent (rosterChanged)
local keeping = false
local function keepRoster()
  if keeping then return end
  keeping = true
  local function tick()
    if not (active and TBL) then keeping = false return end
    if C_GuildInfo and C_GuildInfo.GuildRoster then pcall(C_GuildInfo.GuildRoster) end
    C_Timer.After(30, tick)
  end
  C_Timer.After(30, tick)
end
local function openTable()
  if not active or S or asked or TBL or not MULTI[ns.db.jeu or "D"] then return end
  TBL = { id = string.format("%d%04d", math.random(1, 9999), math.random(0, 9999)), game = ns.db.jeu or "D", host = me(), seats = { me() }, state = "open", round = 0, log = {}, journal = {} }
  notice, tableView = nil, "main"
  keepRoster()
  announce(); draw()
end
-- Rejoindre une table, même en pleine partie : on la regarde, puis on joue la suivante
local function joinTable(host)
  local t = others[host]
  if not active or S or asked or TBL or not t or (t.n or 0) >= SEATS then return end
  TBL = { id = t.id, game = t.game, host = host, seats = { host }, state = "open", round = 0, log = {}, joining = true, journal = {} }
  tableView = "main"
  keepRoster()
  gsend("J", t.id)
  local mine = TBL
  -- Pas de place (table complète ou fermée entre-temps)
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
-- Réponse de chaque invité, vue par l'hôte : n = refusé, b = occupé, q = en pause ; sans réponse : « gone »
local INV_STATUS = { wait = "invité, en attente…", n = "a refusé", b = "occupé", q = "en pause", gone = "pas de réponse" }
-- Inviter à ma table, même en pleine partie (l'invité regarde, puis joue la suivante)
local function inviteToTable(full)
  if not isHost() or seatOf(full) then return end
  gsend("V", TBL.id, TBL.game, full)
  TBL.invited = TBL.invited or {}
  local x, mine = { s = "wait", t = now() }, TBL
  TBL.invited[full] = x
  C_Timer.After(INVITE + 5, function()
    if x.s == "wait" and TBL == mine and mine.invited[full] == x then x.s = "gone"; jot(string.format(ns.FrEn("%s n'a pas répondu.", "%s did not answer."), first(full))); draw() end
  end)
  local txt = string.format(ns.FrEn("Invitation envoyée à %s.", "Invitation sent to %s."), first(full))
  jot(txt); ns.Notice(txt)
  draw()
end
local function tableRolled(v)
  local G = MULTI[TBL.game]
  local step = G.step(TBL.g)
  if tableMove(me(), v) then gsend("R", TBL.id, TBL.round, step, v) end
end
-- Morpion à la table : une case, d'un clic
local function tableCell(i)
  if not (TBL and TBL.game == "M" and TBL.state == "play") then return end
  local step = MULTI.M.step(TBL.g)
  if tableMove(me(), i) then gsend("R", TBL.id, TBL.round, step, i) end
end
-- Messages de la guilde : signes de présence, tables annoncées, et la table où je suis assis
local closePop, showPop
local function homeShown() return win and win:IsShown() and not S and not TBL end
local function receiveTable(text, from)
  local proto, kind, id, rest = text:match("^(%d+)~(%a)~(%w+)~?(.*)$")
  if proto ~= PROTO or not id or #id > 12 then return end
  if kind == "H" then
    -- Un membre vient d'allumer ses jeux : on lui répond (au plus une fois toutes les 10 secondes), un hôte lui montre
    -- sa table
    if now() - (lastHere[from] or -999) > 10 then
      lastHere[from] = now()
      C_Timer.After(math.random() * 3, function() if active then send(from, "E", "0") end end)
    end
    if isHost() and not TBL.joining then C_Timer.After(math.random() * 2, function() if isHost() then announce() end end) end
    if homeShown() then draw() end
    return
  elseif kind == "B" then
    -- Ses jeux s'éteignent (déconnexion, interface rechargée) : sa table n'est plus annoncée, et il quitte la mienne
    present[from] = nil
    others[from] = nil
    if TBL and not TBL.joining and seatOf(from) then dropSeat(from, true)
    elseif TBL and TBL.joining and TBL.host == from then TBL = nil; notice = "Cette table n'a plus de place pour l'instant." end
    if S and S.foe == from and S.state ~= "over" then leave(first(from) .. " a arrêté la partie.", false) return end
    draw()
    return
  elseif kind == "T" then
    local game, n, ph = rest:match("^(%a)~(%d+)~(%a)$")
    if MULTI[game or ""] then others[from] = { id = id, game = game, n = tonumber(n), phase = ph, t = now() } end
    if homeShown() then draw() end
    return
  elseif kind == "X" or (kind == "L" and others[from] and others[from].id == id) then
    if others[from] and others[from].id == id then others[from] = nil; if homeShown() then draw() end end
    if kind == "X" then return end
  elseif kind == "Q" then
    if isHost() and not TBL.joining then C_Timer.After(math.random() * 2, function() if isHost() then announce() end end) end
    return
  elseif kind == "V" then
    local game, who = rest:match("^(%a)~(.+)$")
    if who ~= me() or not MULTI[game or ""] then return end
    local t = now()
    if t - (lastAsk[from] or -99) < 10 then return end
    lastAsk[from] = t
    -- Pas libre : l'hôte voit pourquoi (occupé, ou en pause)
    if S or asked or TBL or inFight() then send(from, "D", id, "b") return end
    if t < quietUntil then send(from, "D", id, "q") return end
    others[from] = { id = id, game = game, n = (others[from] and others[from].n) or 1, phase = (others[from] and others[from].phase) or "o", t = t }
    local a = { id = id, game = game, from = from, tbl = true }
    asked = a
    showPop()
    C_Timer.After(INVITE, function() if asked == a then asked = nil; if pop then pop:Hide() end end end)
    return
  end
  if not TBL or TBL.id ~= id then return end
  if kind == "J" then
    -- Même en pleine partie : il regarde celle-ci (l'hôte lui envoie où elle en est) et joue la suivante
    if isHost() and not seatOf(from) and #TBL.seats < SEATS then
      TBL.seats[#TBL.seats + 1] = from
      if TBL.invited then TBL.invited[from] = nil end
      jot(string.format(TBL.state == "play" and ns.FrEn("%s s'est assis : il joue la prochaine partie.", "%s sat down: plays the next game.") or ns.FrEn("%s s'est assis.", "%s sat down."), first(from)))
      sendSeats()
      if TBL.state == "play" then sendSnapshot() end
      announce(); draw()
      if not (win and win:IsShown()) then ns.Notice(first(from) .. " s'est assis à ta table. /wfo jeux pour la voir.") end
    end
  elseif kind == "W" then
    local part, game, list = rest:match("^(%d)~(%a)~(.*)$")
    if from ~= TBL.host or not MULTI[game or ""] then return end
    local before = {}
    for _, n in ipairs(TBL.seats) do before[n] = true end
    if part == "1" then TBL.seats = {} end
    for n in list:gmatch("[^,]+") do if not seatOf(n) then TBL.seats[#TBL.seats + 1] = n end end
    TBL.game = game
    if TBL.joining and seatOf(me()) then TBL.joining = nil; notice = nil
    elseif not TBL.joining then
      for _, n in ipairs(TBL.seats) do if not before[n] and n ~= me() then jot(string.format(ns.FrEn("%s s'est assis.", "%s sat down."), first(n))) end end
    end
    draw()
  elseif kind == "Y" then
    -- Assis en pleine partie : on la regarde (je ne suis pas parmi ses joueurs)
    local round, game, body = rest:match("^(%d+)~(%a)~(.*)$")
    local G = MULTI[game or ""]
    if from ~= TBL.host or TBL.joining or TBL.state == "play" or not G or game ~= TBL.game or not seatOf(me()) then return end
    local g = G.load(split(body), TBL.seats)
    if not g then return end
    TBL.state, TBL.round, TBL.g, TBL.log, TBL.res = "play", tonumber(round), g, {}, nil
    jot(ns.Tr("Partie en cours : tu la regardes, puis tu joues la suivante."))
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
function ns.GuildGamesOn() return active end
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
    if not max then return end -- (Morpion : pas de dé)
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
local REFUSED = { b = " est occupé en ce moment.", n = " ne veut pas jouer pour l'instant.", q = " ne veut pas être dérangé pour l'instant.", v = " n'a pas la même version de FORGEVER : mettez-la à jour tous les deux." }
local function answer(yes, reason)
  local a = asked
  if not a then return end
  asked = nil
  closePop()
  -- Invitation à une table : on la rejoint ; un refus est dit à l'hôte (il voit la réponse de chaque invité)
  if a.tbl then
    if yes then joinTable(a.from); if not (win and win:IsShown()) then ns:ShowGuildGames() end
    else send(a.from, "D", a.id, reason or "n") end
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
    if S or asked or TBL or inFight() then send(from, "R", id, "b") return end
    if t < quietUntil then send(from, "R", id, "q") return end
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
  elseif kind == "E" then
    -- Réponse à mon signe : il a les jeux allumés (noté par onMessage)
    if homeShown() then draw() end
  elseif kind == "D" then
    -- Un invité à ma table répond non : refusé, occupé ou en pause
    local x = TBL and TBL.id == id and isHost() and TBL.invited and TBL.invited[from]
    if x and x.s == "wait" and (rest == "n" or rest == "b" or rest == "q") then
      x.s = rest
      jot(first(from) .. " : " .. ns.Tr(INV_STATUS[rest]) .. ".")
      draw()
    end
  end
end
local function onMessage(prefix, msg, channel, sender)
  if not active or not (ns.isStr(prefix) and prefix == PREFIX) then return end
  if not (ns.isStr(msg) and ns.isStr(channel) and ns.isStr(sender)) or (channel ~= "WHISPER" and channel ~= "GUILD") then return end
  local from = ns.GuildFullName(sender)
  if not from or from == ns.GuildMe() or not ns:GuildRoster()[from] then return end
  present[from] = now() -- (un message de lui : il a les jeux allumés)
  if channel == "GUILD" then receiveTable(msg, from) else receive(msg, from) end
end

ns.ConfortEvent("guildGames", "CHAT_MSG_ADDON", function(_, ...) onMessage(...) end)
ns.ConfortEvent("guildGames", "PLAYER_REGEN_DISABLED", function() if asked then answer(false, "b") end end)
-- Déconnexion ou interface rechargée : je quitte ma table (la place suivante devient l'hôte chez tous), l'autre joueur
-- d'une partie à deux est prévenu, et la guilde sait que mes jeux s'éteignent. Envoyé tout de suite, sans attendre la file.
local function logout()
  if not (active and IsInGuild and IsInGuild()) then return end
  local function now_(kind, id, chan, to) pcall(C_ChatInfo.SendAddonMessage, PREFIX, PROTO .. "~" .. kind .. "~" .. id, chan, to) end
  if TBL and not TBL.joining then
    if TBL.state == "play" and inGame(me()) then record(TBL.game, "lose", firstNames(TBL.g.order)) end
    now_("L", TBL.id, "GUILD")
    if #TBL.seats <= 1 and isHost() then now_("X", TBL.id, "GUILD") end
  end
  if S and S.foe then now_("C", S.id, "WHISPER", short(S.foe)) end
  now_("B", "0", "GUILD")
end
ns.ConfortEvent("guildGames", "PLAYER_LOGOUT", logout)
-- Petit signe à la guilde : ceux qui ont les jeux allumés répondent, les hôtes montrent leur table
local function hello()
  if not active or not (IsInGuild and IsInGuild()) then return end
  lastHello = now()
  gsend("H", "0")
end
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
  local was = active
  active = on
  if on then
    pcall(C_ChatInfo.RegisterAddonMessagePrefix, PREFIX)
    C_Timer.After(8, function() if now() - lastHello > 10 then hello() end end)
    return
  end
  if was and IsInGuild and IsInGuild() then gsend("B", "0") end
  present = {}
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
local HLINES, JLINES = 24, 18 -- lignes de l'historique, du journal de la table
local histOff, resetUntil = 0, 0
local function isOn(name) local t = present[name]; return t ~= nil and now() - t < PRESENT_KEEP end
local function matches(name) return query == "" or name:lower():find(query:lower(), 1, true) ~= nil end
-- Membres en ligne (filtrés par la recherche) : ceux qui ont les jeux allumés d'abord, puis ceux dont l'espace guilde
-- connaît la fiche (ils ont FORGEVER)
local function mates(all)
  local list, mine = {}, ns.GuildMe()
  local known = ns.GuildLoaded and ns.GuildLoaded() and ns:GuildMembers() or {}
  for name, r in pairs(ns:GuildRoster()) do
    if r.online and name ~= mine and (all or matches(name)) then list[#list + 1] = { name = name, r = r, has = known[name] ~= nil, on = isOn(name) } end
  end
  table.sort(list, function(a, b)
    if a.on ~= b.on then return a.on end
    if a.has ~= b.has then return a.has end
    return a.name < b.name
  end)
  return list
end
local function playersOn() local n = 0; for _, x in ipairs(mates(true)) do if x.on then n = n + 1 end end return n end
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
-- Inviter à ma table : les membres en ligne pas encore assis, avec la réponse de ceux déjà invités ; recherche par nom
local function inviteMenu(anchor)
  local E, list, n = ns.HubEnv, { { "?", ns.Tr("Chercher un nom…") } }, 0
  if query ~= "" then list[#list + 1] = { header = string.format(ns.FrEn("Noms avec « %s »", "Names with \"%s\""), query) } end
  for _, x in ipairs(mates()) do
    if not seatOf(x.name) then
      local st = TBL and TBL.invited and TBL.invited[x.name]
      local extra = st and ("   |cffffd100" .. ns.Tr(INV_STATUS[st.s]) .. "|r") or (x.on and "" or ("   |cff8a94a6" .. ns.Tr("jeux pas allumés") .. "|r"))
      list[#list + 1] = { x.name, short(x.name) .. extra }
      n = n + 1
    end
  end
  if n == 0 and query == "" then ns.Notice("Aucun autre membre en ligne pour l'instant.") return end
  if n == 0 then list[#list + 1] = { header = ns.Tr("Personne avec ce nom.") } end
  E.openChoiceMenu(anchor, list, function(v)
    if v ~= "?" then inviteToTable(v) return end
    ns.Ask({ text = "Nom à chercher :", edit = query, max = 30, accept = "Chercher", cancel = "Annuler", onAccept = function(t)
      query = t or ""
      if win and win.search then win.search.Put(query) end
      inviteMenu(anchor)
    end })
  end)
end

local function build()
  local E = ns.HubEnv
  local f = CreateFrame("Frame", "FORGEVERJeux", UIParent)
  f:SetSize(W, H); f:SetFrameStrata("DIALOG"); f:EnableMouse(true); f:SetClampedToScreen(true)
  -- Position gardée d'une fois sur l'autre
  local p = ns.db.jeuxPos
  if type(p) == "table" and ns.isNum(p.l) and ns.isNum(p.t) then f:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", p.l, p.t) else f:SetPoint("CENTER", 0, 40) end
  f.box = E.box(f, "BACKGROUND", 10)
  f:SetMovable(true); f:RegisterForDrag("LeftButton"); f:SetScript("OnDragStart", f.StartMoving)
  f:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    local l, t = self:GetLeft(), self:GetTop()
    if ns.isNum(l) and ns.isNum(t) then self:ClearAllPoints(); self:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", l, t); ns.db.jeuxPos = { l = l, t = t } end
  end)
  f.title = E.text(f, "GameFontNormal", 14, "bold"); f.title:SetPoint("TOPLEFT", 14, -13); f.title:SetText("Jeux de la guilde")
  f.close = E.makeButton(f, "×", 26, 24, function() f:Hide() end, "ghost"); f.close:SetPoint("TOPRIGHT", -8, -8)
  f.inv = E.makeButton(f, "Inviter…", 90, 24, function(self) inviteMenu(self) end); f.inv:SetPoint("TOPRIGHT", -40, -8)
  -- Journal de la table, ou les places
  f.jbtn = E.makeButton(f, ns.FrEn("Journal", "Log"), 90, 24, function() tableView = tableView == "journal" and "main" or "journal"; draw() end)
  f.jbtn.tip = "Ce qui s'est passé à la table : arrivées, départs, lancers, égalités, résultats."
  -- Historique de toutes tes parties, depuis l'accueil
  f.hbtn = E.makeButton(f, "Historique", 100, 24, function() homeView = homeView == "hist" and "main" or "hist"; histOff = 0; draw() end); f.hbtn:SetPoint("TOPRIGHT", -40, -8)
  -- Accueil : choix du jeu, règle, tables ouvertes, membres à inviter, tes parties
  f.tabs = {}
  for i, k in ipairs(ORDER) do
    local b = E.makeButton(f, GAMES[k].label, 126, 26, function() ns.db.jeu = k; notice = nil; draw() end, "seg")
    b:SetPoint("TOPLEFT", 14 + (i - 1) * 132, -42); b.game = k
    f.tabs[i] = b
  end
  f.rule = E.text(f, "GameFontHighlightSmall", 12); f.rule:SetPoint("TOPLEFT", 16, -76); f.rule:SetWidth(W - 32)
  f.open = E.makeButton(f, "Ouvrir une table à plusieurs", 220, 24, openTable); f.open:SetPoint("TOPLEFT", 14, -112)
  f.search = ns._SearchField(f, 160, "Chercher un nom", function() return f:IsShown() end, function(q) query = q or ""; f.off = 0; draw() end)
  f.search:SetPoint("TOPRIGHT", -14, -110)
  f.count = E.text(f, "GameFontHighlightSmall", 11); f.count:SetPoint("TOPLEFT", 16, -TOP - ROWS * ROW - 4); f.count:SetWidth(W - 32)
  f.hist = E.text(f, "GameFontHighlightSmall", 11); f.hist:SetPoint("BOTTOMLEFT", 16, 36); f.hist:SetWidth(W - 32)
  f.news = E.text(f, "GameFontHighlightSmall", 12, "medium"); f.news:SetPoint("BOTTOMLEFT", 16, 16); f.news:SetWidth(W - 32)
  f.none = E.text(f, "GameFontHighlight", 12); f.none:SetPoint("TOPLEFT", 16, -TOP - 8); f.none:SetWidth(W - 32)
  -- Historique : tes parties par jeu, puis chaque partie (la plus récente d'abord) ; tout effacer en deux clics
  f.htext = E.text(f, "GameFontHighlightSmall", 12); f.htext:SetPoint("TOPLEFT", 16, -44); f.htext:SetWidth(W - 32); f.htext:SetJustifyV("TOP")
  f.reset = E.makeButton(f, "Tout effacer", 150, 26, function()
    if now() < resetUntil then resetUntil = 0; resetStats(); histOff = 0; ns.Notice("Historique des jeux effacé.")
    else resetUntil = now() + 5; C_Timer.After(5.1, function() draw() end) end
    draw()
  end)
  f.reset:SetPoint("BOTTOMLEFT", 14, 12)
  f.rows, f.off = {}, 0
  f:EnableMouseWheel(true)
  f:SetScript("OnMouseWheel", function(_, d)
    if not S and not TBL and homeView == "hist" then histOff = math.max(0, histOff - d * 3) else f.off = f.off - d end
    draw()
  end)
  -- Partie : score, tour, dé ou grille, journal
  f.score = E.text(f, "GameFontNormal", 14, "bold"); f.score:SetPoint("TOP", 0, -50); f.score:SetJustifyH("CENTER"); f.score:SetWidth(W - 40)
  f.turn = E.text(f, "GameFontHighlight", 13, "medium"); f.turn:SetPoint("TOP", 0, -76); f.turn:SetJustifyH("CENTER"); f.turn:SetWidth(W - 40)
  f.big = E.text(f, "GameFontNormal", 52, "bold"); f.big:SetPoint("TOP", 0, -112); f.big:SetJustifyH("CENTER")
  f.info = E.text(f, "GameFontHighlightSmall", 12); f.info:SetJustifyH("CENTER"); f.info:SetWidth(W - 40)
  f.log = E.text(f, "GameFontHighlightSmall", 12); f.log:SetPoint("TOP", 0, -256); f.log:SetJustifyH("CENTER"); f.log:SetWidth(W - 40)
  f.jtext = E.text(f, "GameFontHighlightSmall", 12); f.jtext:SetPoint("TOPLEFT", 18, -110); f.jtext:SetWidth(W - 36); f.jtext:SetJustifyV("TOP")
  f.roll = E.makeButton(f, "", 200, 32, rollDice, "primary")
  f.cells = {}
  for i = 1, 9 do
    local c = E.makeButton(f, "", CELL, CELL, function() if TBL then tableCell(i) else move(true, i) end end, "cell")
    c:SetPoint("TOPLEFT", (W - 3 * CELL - 12) / 2 + ((i - 1) % 3) * (CELL + 6), -110 - math.floor((i - 1) / 3) * (CELL + 6))
    E.setFont(c.text, "bold", 34)
    f.cells[i] = c
  end
  f.again = E.makeButton(f, "Rejouer", 130, 28, function() if TBL then hostStart() else playAgain() end end, "primary"); f.again:SetPoint("BOTTOMRIGHT", f, "BOTTOM", -5, 14)
  f.quit = E.makeButton(f, "", 130, 28, function() if TBL then leaveTable() else leave(nil, true) end end); f.quit:SetPoint("BOTTOMLEFT", f, "BOTTOM", 5, 14)
  -- Fermée pendant mon tour : la petite fenêtre « à toi de jouer » ne revient pas pour ce tour-là (déjà vu)
  f:SetScript("OnHide", function() draw() end)
  f:Hide()
  if UISpecialFrames then table.insert(UISpecialFrames, "FORGEVERJeux") end -- Échap ferme ; la partie continue
  win = f
end

-- Tes parties du jeu choisi
local function counts(x)
  local t = { ns.N(x.w, "gagnée", "gagnées"), ns.N(x.l, "perdue", "perdues") }
  if x.d > 0 then t[#t + 1] = ns.N(x.d, "nulle", "nulles") end
  return table.concat(t, " · ")
end
local function histText(game)
  local x = statsDB().by[game]
  if not x or x.n == 0 then return "" end
  return string.format(ns.FrEn("Tes parties : %s · %s au total", "Your games: %s · %s in all"), counts(x), x.n)
end
-- Historique complet : chaque jeu, le total, puis chaque partie gardée (200 au plus), la plus récente d'abord
local RES = { win = "gagnée", lose = "perdue", draw = "nulle", played = "jouée" }
local RES_COLOR = { win = "|cff4dff66", lose = "|cffff5959" }
local function histLines()
  local st, t = statsDB(), {}
  local all = { w = 0, l = 0, d = 0, n = 0 }
  t[#t + 1] = "|cffffd100" .. ns.Tr("Tes parties, par jeu") .. "|r"
  for _, k in ipairs(ORDER) do
    local x = st.by[k] or { w = 0, l = 0, d = 0, n = 0 }
    for _, f in ipairs({ "w", "l", "d", "n" }) do all[f] = all[f] + (x[f] or 0) end
    t[#t + 1] = GAMES[k].label .. " : " .. counts(x) .. " · " .. string.format(ns.FrEn("%d au total", "%d in all"), x.n)
  end
  t[#t + 1] = ns.Tr("Tous les jeux") .. " : " .. counts(all) .. " · " .. string.format(ns.FrEn("%d au total", "%d in all"), all.n)
  t[#t + 1] = " "
  t[#t + 1] = "|cffffd100" .. string.format(ns.FrEn("Tes %d dernières parties", "Your last %d games"), #st.log) .. "|r"
  if #st.log == 0 then t[#t + 1] = ns.Tr("Aucune partie pour l'instant.") end
  for _, e in ipairs(st.log) do
    local when = (date and ns.isNum(e.t)) and date("%d/%m %H:%M", e.t) or ""
    local label = GAMES[e.g] and GAMES[e.g].label or "?"
    local res = (RES_COLOR[e.r] or "|cffc8c8c8") .. ns.Tr(RES[e.r] or "jouée") .. "|r"
    t[#t + 1] = when .. " · " .. label .. " · " .. res .. ((ns.isStr(e.with) and e.with ~= "") and (" · " .. ns.FrEn("avec ", "with ") .. e.with) or "")
  end
  return t
end
local function seatStatus(n)
  local g = TBL.g
  if TBL.state == "open" or not g then return "" end
  if not inGame(n) then return ns.Tr(TBL.game == "M" and TBL.state == "play" and "regarde" or "prochaine partie") end
  if TBL.state == "over" then
    if TBL.res and TBL.res.win == n then return "|cff4dff66" .. ns.Tr("gagne") .. "|r" end
    if TBL.res and TBL.res.lose == n then return "|cffff5959" .. ns.Tr("perd") .. "|r" end
    if TBL.res and TBL.res.draw then return ns.Tr("égalité") end
  end
  if TBL.state == "play" and MULTI[TBL.game].waits(g, n) then return "|cffffd100" .. ns.Tr(TBL.game == "M" and "doit jouer" or "doit lancer") .. "|r" end
  if TBL.game == "M" then return g.order[1] == n and "X" or "O" end
  local v
  if TBL.game == "H" then v = g.rolls[n] or (g.first and g.first[n])
  else for i = #TBL.log, 1, -1 do if TBL.log[i].who == n then v = TBL.log[i].v break end end end
  return v and tostring(v) or ""
end
-- Les dernières lignes du journal de la table
local function journalText()
  local j, t = TBL.journal or {}, {}
  for i = math.max(1, #j - JLINES + 1), #j do t[#t + 1] = j[i] end
  if #t == 0 then return ns.Tr("Rien pour l'instant.") end
  return table.concat(t, "\n")
end
-- Morpion à la table : la grille, les deux joueurs et ceux qui regardent
local function drawTableGrid(f, E, s, a)
  local g = TBL.g
  local lit = {}
  for _, i in ipairs(g.line or {}) do lit[i] = true end
  local mine = TBL.state == "play" and MULTI.M.waits(g, me())
  for i, c in ipairs(f.cells) do
    local v = g.cells[i]
    c.text:SetText(v == 1 and "X" or v == 2 and "O" or "")
    c.cellBg, c.cellBorder = lit[i] and s.hover or s.row, lit[i] and a or s.border
    c:SetUsable(mine and not v and not rolling); c:SetAlpha(1)
    if v then c.text:SetTextColor(E.rgb(g.order[v] == me() and a or s.muted)) end
    c:Show()
  end
  local watch = {}
  for _, n in ipairs(TBL.seats) do if not inGame(n) then watch[#watch + 1] = who(n) end end
  local t = string.format(ns.FrEn("X : %s · O : %s", "X: %s · O: %s"), g.order[1] and who(g.order[1]) or "—", g.order[2] and who(g.order[2]) or "—")
  if #watch > 0 then t = t .. "\n" .. string.format(ns.FrEn("Regardent : %s", "Watching: %s"), table.concat(watch, ", ")) end
  f.info:ClearAllPoints(); f.info:SetPoint("TOP", 0, -340)
  ns.SetShownText(f.info, t); f.info:SetTextColor(E.rgb(s.muted)); f.info:Show()
end
local function drawTable(f, E, s, a)
  local G, g = MULTI[TBL.game], TBL.g
  f.score:SetText(string.format(ns.FrEn("%s · table de %s (%d/%d)", "%s · %s's table (%d/%d)"), GAMES[TBL.game].label, first(TBL.host), #TBL.seats, SEATS))
  local mine = TBL.state == "play" and G.waits(g, me())
  local t
  if TBL.joining then t = "Demande envoyée…"
  elseif TBL.state == "open" then t = isHost() and "Invite des joueurs, puis commence (deux au moins)." or "En attente de l'hôte…"
  elseif TBL.state == "over" then
    t = g.draw and ns.Tr("Égalité : personne n'a gagné.") or string.format(ns.FrEn("Gagnant : %s · perdant : %s", "Winner: %s · loser: %s"), g.win and who(g.win) or "—", g.lose and who(g.lose) or "—")
    if not isHost() then t = t .. "\n" .. ns.Tr("L'hôte peut relancer une partie.") end
  elseif rolling then t = "Le dé roule…"
  elseif mine then t = TBL.game == "M" and "À toi de jouer !" or "À toi de lancer !"
  elseif not inGame(me()) then t = TBL.game == "M" and "Tu regardes : tu joues à ton tour, à une prochaine partie." or "Tu regardes : tu joues la prochaine partie."
  elseif TBL.game == "D" or TBL.game == "M" then t = string.format(ns.FrEn("Au tour de %s…", "%s's turn…"), first(g.order[g.turn]))
  elseif g.phase == "high" then t = "Égalité en tête : ils relancent."
  elseif g.phase == "low" then t = "Égalité en bas : ils relancent."
  else t = "Tout le monde lance…" end
  f.turn:SetText(t)
  local journal = tableView == "journal"
  f.jtext:SetShown(journal)
  if journal then ns.SetShownText(f.jtext, journalText()); f.jtext:SetTextColor(E.rgb(s.text)) end
  local grid = not journal and TBL.game == "M" and g ~= nil
  for _, c in ipairs(f.cells) do if not grid then c:Hide() end end
  if grid then drawTableGrid(f, E, s, a)
  elseif journal then f.info:Hide()
  else
    f.info:ClearAllPoints(); f.info:SetPoint("TOP", 0, -112)
    f.info:SetShown(true)
    f.info:SetText(TBL.state == "play" and TBL.game == "D" and string.format(ns.FrEn("Prochain lancer : de 1 à %d", "Next roll: from 1 to %d"), g.max) or G.rule)
    f.info:SetTextColor(E.rgb(s.muted))
  end
  local dice = mine and G.range(g) ~= nil
  f.roll:ClearAllPoints(); f.roll:SetPoint("BOTTOM", 0, 52)
  f.roll:SetShown(dice)
  if dice then f.roll.text:SetText(ns.Tr("Lancer le dé") .. " (1-" .. G.range(g) .. ")"); f.roll:SetUsable(not rolling) end
  f.again:SetShown(isHost() and TBL.state ~= "play")
  f.again.text:SetText(TBL.state == "open" and ns.Tr("Commencer") or ns.Tr("Rejouer")); f.again:SetUsable(#TBL.seats >= 2); f.again:Restyle()
  -- L'hôte invite aussi en pleine partie : l'invité regarde, puis joue la suivante
  f.inv:SetShown(isHost()); f.inv:Restyle()
  f.jbtn:ClearAllPoints(); f.jbtn:SetPoint("TOPRIGHT", isHost() and -136 or -40, -8)
  f.jbtn:SetLabel(journal and ns.FrEn("Places", "Seats") or ns.FrEn("Journal", "Log")); f.jbtn:SetActive(journal); f.jbtn:Show(); f.jbtn:Restyle()
  f.quit.text:SetText(ns.Tr("Quitter la table")); f.quit:Restyle(); f.quit:Show()
end

---------------------------------------------------------------------------
-- À toi de jouer, fenêtre fermée : une petite fenêtre (aspect des infobulles du jeu), une fois par tour, avec un son.
-- OK ouvre les jeux ; × la ferme pour ce tour. Elle s'en va toute seule quand le tour passe ou que la fenêtre s'ouvre.
---------------------------------------------------------------------------
local turnPop, turnSaid
local function turnKey()
  if TBL then
    if TBL.state == "play" and not TBL.joining and MULTI[TBL.game].waits(TBL.g, me()) then return "t" .. TBL.id .. ":" .. TBL.round .. ":" .. MULTI[TBL.game].step(TBL.g), TBL.game end
  elseif S and myTurn() then return "s" .. S.id .. ":" .. S.round .. ":" .. S.n, S.game end
end
local function buildTurnPop()
  local f = CreateFrame("Frame", "FORGEVERJeuxTour", UIParent, "TooltipBackdropTemplate")
  f:SetSize(300, 96); f:SetPoint("TOP", 0, -180); f:SetFrameStrata("DIALOG"); f:EnableMouse(true); f:SetClampedToScreen(true)
  f:SetMovable(true); f:RegisterForDrag("LeftButton"); f:SetScript("OnDragStart", f.StartMoving); f:SetScript("OnDragStop", f.StopMovingOrSizing)
  f.title = ns.TrFS(f:CreateFontString(nil, "OVERLAY", "GameFontNormal")); f.title:SetPoint("TOP", 0, -12)
  f.text = ns.TrFS(f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")); f.text:SetPoint("TOP", 0, -34); f.text:SetWidth(270); f.text:SetJustifyH("CENTER")
  f.x = CreateFrame("Button", nil, f, "UIPanelCloseButton"); f.x:SetPoint("TOPRIGHT", -2, -2); f.x:SetScript("OnClick", function() f:Hide() end)
  f.ok = CreateFrame("Button", nil, f, "UIPanelButtonTemplate"); f.ok:SetSize(100, 22); f.ok:SetPoint("BOTTOM", 0, 12); f.ok:SetText("OK")
  f.ok:SetScript("OnClick", function() f:Hide(); if not (win and win:IsShown()) then ns:ShowGuildGames() end end)
  f:Hide()
  return f
end
local function checkTurn()
  local key, game = turnKey()
  if (win and win:IsShown()) or not key then
    if turnPop then turnPop:Hide() end
    turnSaid = key -- (vu dans la fenêtre : pas redit en la fermant)
    return
  end
  if turnSaid == key then return end
  turnSaid = key
  turnPop = turnPop or buildTurnPop()
  turnPop.title:SetText("Jeux de la guilde")
  turnPop.text:SetText(game == "M" and ns.Tr("À toi de jouer au Morpion !") or string.format(ns.FrEn("À toi de lancer le dé : %s.", "Your roll: %s."), GAMES[game].label))
  turnPop:Show()
  if PlaySound and SOUNDKIT and SOUNDKIT.READY_CHECK then pcall(PlaySound, SOUNDKIT.READY_CHECK) end
end

draw = function()
  checkTurn()
  if not (win and win:IsShown()) then return end
  local E, f = ns.HubEnv, win
  local s, a = E.skin(), E.accent()
  f.box:SetColors(s.panel, s.border); f.title:SetTextColor(E.rgb(a)); f.close:Restyle()
  local home, play = not S and not TBL, S and S.state ~= "ask" or false
  local hist = home and homeView == "hist"
  local main = home and not hist
  local G = S and GAMES[S.game]
  -- Accueil
  local game = ns.db.jeu or "D"
  for _, b in ipairs(f.tabs) do b:SetActive(b.game == game); b:SetShown(main) end
  f.rule:SetShown(main); f.rule:SetText(GAMES[game] and GAMES[game].rule or ""); f.rule:SetTextColor(E.rgb(s.text))
  f.open:SetShown(main and MULTI[game] ~= nil); f.open:Restyle()
  f.open.tip = game == "M" and "Deux joueurs à la fois ; les autres regardent la partie, puis jouent à leur tour. Annoncée à la guilde."
    or "Jusqu'à 10 joueurs. Ta table est annoncée à la guilde : chacun peut la rejoindre, même en pleine partie."
  f.search:SetShown(main); if main then f.search.Put(query) end
  f.news:SetShown(main); f.news:SetText(notice or ""); f.news:SetTextColor(E.rgb(a))
  f.hist:SetShown(main); f.hist:SetText(main and histText(game) or ""); f.hist:SetTextColor(E.rgb(s.muted))
  f.hbtn:SetShown(home); f.hbtn:SetLabel(hist and ns.Tr("Retour") or ns.Tr("Historique")); f.hbtn:SetActive(hist); f.hbtn:Restyle()
  f.inv:SetShown(false); f.jbtn:SetShown(false)
  -- Historique complet
  f.htext:SetShown(hist); f.reset:SetShown(hist)
  if hist then
    local lines = histLines()
    histOff = math.max(0, math.min(histOff, #lines - HLINES))
    local t = {}
    for i = histOff + 1, math.min(#lines, histOff + HLINES) do t[#t + 1] = lines[i] end
    ns.SetShownText(f.htext, table.concat(t, "\n")); f.htext:SetTextColor(E.rgb(s.text))
    local armed = now() < resetUntil
    f.reset:SetLabel(armed and ns.Tr("Sûr ? Clique encore") or ns.Tr("Tout effacer")); f.reset:SetUsable(#statsDB().log > 0 or next(statsDB().by) ~= nil); f.reset:Restyle()
    f.reset.tip = "Efface toutes tes parties de ce personnage. Deuxième clic pour confirmer."
  end
  local list = {}
  if main then
    for _, x in ipairs(openTables()) do list[#list + 1] = { tbl = x } end
    for _, x in ipairs(mates()) do list[#list + 1] = x end
  elseif TBL and tableView ~= "journal" and not (TBL.game == "M" and TBL.g) then
    for _, n in ipairs(TBL.seats) do list[#list + 1] = { seat = n } end
    -- L'hôte voit la réponse de chaque invité pas encore assis
    if isHost() and TBL.invited then
      local inv = {}
      for n, x in pairs(TBL.invited) do if not seatOf(n) then inv[#inv + 1] = { invited = n, st = x } end end
      table.sort(inv, function(x, y) return x.st.t > y.st.t end)
      for _, x in ipairs(inv) do list[#list + 1] = x end
    end
  end
  f.off = math.max(0, math.min(f.off, #list - ROWS))
  f.none:SetShown(main and #list == 0)
  f.none:SetText(query ~= "" and "Personne avec ce nom." or "Aucun autre membre en ligne pour l'instant."); f.none:SetTextColor(E.rgb(s.muted))
  -- Combien ont les jeux allumés ; combien de lignes plus bas
  f.count:SetShown(main)
  if main then
    local n = playersOn()
    local t = n == 0 and ns.Tr("Personne d'autre n'a les jeux allumés pour l'instant.")
      or (n == 1 and ns.FrEn("1 membre a les jeux allumés.", "1 member has the games on.") or string.format(ns.FrEn("%d membres ont les jeux allumés.", "%d members have the games on."), n))
    local more = #list - f.off - ROWS
    if more > 0 then t = t .. "   " .. string.format(ns.FrEn("Encore %d plus bas.", "%d more below."), more) end
    ns.SetShownText(f.count, t); f.count:SetTextColor(E.rgb(s.muted))
  end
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
        r.zone:SetText(t.phase == "p" and (ns.Tr("partie en cours") .. " · " .. t.n .. "/" .. SEATS) or (t.n .. " / " .. SEATS)); r.zone:SetTextColor(E.rgb(s.muted))
        r.go:SetLabel(ns.Tr("Rejoindre")); r.go:SetUsable((t.n or 0) < SEATS); r.go:Show()
        r.go.tip = t.phase == "p" and "Partie en cours : tu la regardes, puis tu joues la suivante." or false
      elseif x.seat then
        local rr = roster[x.seat] or {}
        r.name, r.act = false, false
        r.icon:SetTexture(E.classIcon(rr.class)); r.icon:SetAlpha(1)
        r.label:SetText((x.seat == me() and ns.Tr("Toi") or short(x.seat)) .. (x.seat == TBL.host and ("  |cff8a94a6" .. ns.Tr("hôte") .. "|r") or ""))
        r.label:SetTextColor(E.rgb(rr.class and E.classColor(rr.class) or s.text))
        r.zone:SetText(seatStatus(x.seat)); r.zone:SetTextColor(E.rgb(s.text))
        r.go:Hide()
      elseif x.invited then
        -- Invité pas encore assis : en attente, refusé, occupé, en pause ou pas de réponse
        local rr = roster[x.invited] or {}
        r.name, r.act = false, false
        r.icon:SetTexture(E.classIcon(rr.class)); r.icon:SetAlpha(0.6)
        r.label:SetText(short(x.invited)); r.label:SetTextColor(E.rgb(s.muted))
        local col = x.st.s == "wait" and "|cffffd100" or x.st.s == "n" and "|cffff5959" or "|cff8a94a6"
        r.zone:SetText(col .. ns.Tr(INV_STATUS[x.st.s] or "") .. "|r"); r.zone:SetTextColor(E.rgb(s.text))
        if x.st.s ~= "wait" then
          r.act = function() inviteToTable(x.invited) end
          r.go:SetLabel(ns.Tr("Réinviter")); r.go:SetUsable(true); r.go:Show()
        else r.go:Hide() end
      else
        r.name, r.act = x.name, false
        r.icon:SetTexture(E.classIcon(x.r.class))
        r.label:SetText(short(x.name)); r.label:SetTextColor(E.rgb((x.on or x.has) and E.classColor(x.r.class) or s.muted))
        r.icon:SetAlpha((x.on or x.has) and 1 or 0.45)
        r.go:SetLabel(ns.Tr("Inviter")); r.go:SetUsable(true); r.go:Show()
        if x.on then r.go.tip = false
        elseif x.has then r.go.tip = "Pas de signe de ses jeux : il ne verra peut-être pas ton invitation, l'option est sans doute coupée de son côté."
        else r.go.tip = "Ce joueur n'a peut-être pas FORGEVER : sans lui, il ne verra pas ton invitation." end
        if x.on then r.zone:SetText("|cff4dff66" .. ns.Tr("prêt à jouer") .. "|r"); r.zone:SetTextColor(E.rgb(s.text))
        else r.zone:SetText(ns.isStr(x.r.zone) and x.r.zone or ""); r.zone:SetTextColor(E.rgb(s.muted)) end
      end
      r.go:Restyle(); r:Show()
    elseif r then r.name, r.act = false, false; r:Hide() end
  end
  -- Partie
  f.score:SetShown(not home); f.turn:SetShown(not home)
  f.score:SetTextColor(E.rgb(s.text)); f.turn:SetTextColor(E.rgb(a))
  if TBL then
    f.big:Hide(); f.log:Hide()
    drawTable(f, E, s, a)
    return
  end
  f.jtext:Hide()
  local dice = play and G.roll and true or false
  f.info:ClearAllPoints(); f.info:SetPoint("TOP", 0, -180)
  f.roll:ClearAllPoints(); f.roll:SetPoint("TOP", 0, -208)
  f.big:SetShown(dice); f.info:SetShown(dice); f.log:SetShown(dice)
  f.roll:SetShown(dice and S.state == "play")
  for _, c in ipairs(f.cells) do c:SetShown(play and S.game == "M") end
  f.again:SetShown(play and S.state == "over"); f.quit:SetShown(not home)
  f.again.text:SetText(ns.Tr("Rejouer"))
  if home then return end
  local foe = first(S.foe)
  f.quit.text:SetText(S.state == "ask" and "Annuler" or "Quitter"); f.quit:Restyle()
  if S.state == "ask" then
    f.score:SetText(G.label); f.turn:SetText("Invitation envoyée à " .. foe .. "…")
    return
  end
  f.score:SetText("Toi " .. S.wins.me .. " · " .. S.wins.foe .. " " .. foe)
  local mine = myTurn()
  if S.state == "over" then
    local T = { win = "Gagné !", lose = "Perdu…", draw = "Égalité" }
    f.turn:SetText(T[S.result] .. (S.again.foe and not S.again.me and (" " .. foe .. " veut rejouer.") or (S.again.me and (" En attente de " .. foe .. "…") or "")))
  else f.turn:SetText(rolling and "Le dé roule…" or (mine and "À toi de jouer !" or ("Au tour de " .. foe .. "…"))) end
  f.again:SetUsable(not S.again.me)
  if dice then
    local last = S.log[#S.log]
    f.big:SetText(last and tostring(last.v) or "–"); f.big:SetTextColor(E.rgb(a))
    f.info:SetText(G.info(S.g)); f.info:SetTextColor(E.rgb(s.muted))
    local t = {}
    for i = #S.log, math.max(1, #S.log - 5), -1 do
      local l = S.log[i]
      t[#t + 1] = (l.mine and "Toi" or foe) .. " : " .. l.v .. " (1-" .. l.max .. ")"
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
    if not (ns.GuildLoaded and ns.GuildLoaded()) then
      ns.Notice("Les jeux font partie de l'espace guilde, qui n'est pas dans ton choix d'utilisation. Pour le changer : /wfo choix.")
      return
    end
    ns.Notice("Active d'abord « Jeux entre membres de la guilde », dans les réglages de la guilde.")
    ns:ShowSettings("guildGames")
    return
  end
  if win and win:IsShown() then win:Hide() return end
  if not (IsInGuild and IsInGuild()) then ns.Notice("Ces jeux se jouent entre membres d'une guilde : rejoins-en une d'abord.") return end
  if not win then build() end
  quietUntil = 0 -- (rouvrir les jeux met fin au « pas maintenant »)
  if C_GuildInfo and C_GuildInfo.GuildRoster then pcall(C_GuildInfo.GuildRoster) end -- qui est en ligne maintenant
  -- Tables ouvertes : on demande aux hôtes de se signaler (au plus toutes les 10 secondes) ; qui a les jeux allumés :
  -- redemandé au plus toutes les 10 minutes
  if now() - lastQ > 10 then lastQ = now(); gsend("Q", "0") end
  if now() - lastHello > 600 then hello() end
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
    f.quiet = E.makeButton(f, "Pas maintenant", 110, 26, function() quietUntil = now() + QUIET; answer(false, "q") end, "ghost"); f.quiet:SetPoint("LEFT", f.no, "RIGHT", 4, 0)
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
  tbl = function() return TBL, others end, multi = MULTI, roster = rosterChanged, cell = tableCell, hello = hello, logout = logout,
  present = function() return present end, mates = mates, histLines = histLines, turnPop = function() return turnPop end,
  setQuery = function(q) query = q or "" end, draw = function() draw() end, split = split, view = function(h, t) homeView, tableView = h or homeView, t or tableView end } -- (tests)
