local ADDON, ns = ...

-- Jeux entre membres de la guilde : Death Roll, Haut/Bas et Morpion, à deux, pour passer le temps ensemble. Rien n'est
-- jamais mis en jeu : on compte seulement les parties gagnées. Comportement étudié dans OneForAll (GPL-3), écrit ici
-- pour FORGEVER.
--  * Messages : cachés, chuchotés à l'autre joueur seulement (préfixe « WFOJ »), au plus 5 d'un coup puis 1 par seconde.
--    Seuls les membres de la guilde sont écoutés.
--  * Dés : le vrai /rand du jeu, lancé par le clic du joueur ; son résultat est lu dans la ligne que le jeu affiche. Le
--    serveur tire le nombre : l'addon ne peut ni le choisir ni le relancer.
--  * Chacun des deux addons suit la partie et refuse un coup impossible (mauvais tour, case prise, nombre trop grand).

ns.ConfortDefine("outils", "Jeux", {
  { key = "guildGames", label = "Jeux entre membres de la guilde", desc = "Death Roll, Haut/Bas et Morpion, pour passer le temps ensemble. Aussi avec /wfo jeux.", def = false, ofa = "guildGames", both = true,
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
  local ok, res = pcall(C_ChatInfo.SendAddonMessage, PREFIX, m.text, "WHISPER", m.to)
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
  if why and not (win and win:IsShown()) then ns.Print(why) end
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
    -- Personne ne relance : la place se libère toute seule
    arm(TURN, function() leave(nil, true) end)
  end
  if not mine and not (win and win:IsShown()) then
    ns.Print(S.state == "over" and (first(S.foe) .. " a joué : la partie est finie. /wfo jeux pour voir le résultat.") or (first(S.foe) .. " a joué, c'est ton tour. /wfo jeux pour rouvrir la partie."))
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
  if not active or S or asked then return end
  S = { id = string.format("%d%04d", math.random(1, 9999), math.random(0, 9999)), game = ns.db.jeu or "D", foe = full, state = "ask", wins = { me = 0, foe = 0 } }
  notice = nil
  send(full, "I", S.id, S.game)
  arm(INVITE + 2, function() leave(first(S.foe) .. " n'a pas répondu. Cette option est peut-être coupée de son côté.", true) end)
  draw()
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
  move(true, v)
end
local function rollDice()
  local r = S and GAMES[S.game].roll
  if not r or rolling or not myTurn() then return end
  local mine = { max = r(S.g) }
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
    ns.Print("Le jeu n'a pas donné le résultat du dé. Relance-le.")
    draw()
  end)
  draw()
end

---------------------------------------------------------------------------
-- Réception
---------------------------------------------------------------------------
local closePop, showPop
local REFUSED = { b = " est occupé en ce moment.", n = " ne veut pas jouer pour l'instant.", v = " n'a pas la même version de FORGEVER : mettez-la à jour tous les deux." }
local function answer(yes, reason)
  local a = asked
  if not a then return end
  asked = nil
  closePop()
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
    if S or asked or inFight() or t < quietUntil then send(from, "R", id, "b") return end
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
    if mine and S.state == "ask" then begin(1, false); if not (win and win:IsShown()) then ns.Print(first(from) .. " a accepté ta partie. /wfo jeux pour jouer.") end end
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
  if not (ns.isStr(msg) and ns.isStr(channel) and ns.isStr(sender)) or channel ~= "WHISPER" then return end
  local from = ns.GuildFullName(sender)
  if not from or from == ns.GuildMe() or not ns:GuildRoster()[from] then return end
  receive(msg, from)
end

ns.ConfortEvent("guildGames", "CHAT_MSG_ADDON", function(_, ...) onMessage(...) end)
ns.ConfortEvent("guildGames", "PLAYER_REGEN_DISABLED", function() if asked then answer(false, "b") end end)
ns.ConfortEvent("guildGames", "GUILD_ROSTER_UPDATE", function() if win and win:IsShown() and not S then draw() end end)
ns.ConfortWhen("guildGames", function(on)
  active = on
  if on then pcall(C_ChatInfo.RegisterAddonMessagePrefix, PREFIX) return end
  if asked then answer(false, "n") end
  leave(nil, true)
  if win then win:Hide() end
end)

---------------------------------------------------------------------------
-- Fenêtre
---------------------------------------------------------------------------
local W, H, ROW, ROWS = 420, 440, 32, 8
local CELL = 70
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
  r:SetSize(W - 28, ROW - 3); r:SetPoint("TOPLEFT", 14, -128 - (i - 1) * ROW)
  r.box = E.box(r, "BACKGROUND", 6)
  r.icon = r:CreateTexture(nil, "ARTWORK"); r.icon:SetSize(20, 20); r.icon:SetPoint("LEFT", 6, 0); r.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  r.go = E.makeButton(r, "Inviter", 80, 22, function() if r.name then invite(r.name) end end); r.go:SetPoint("RIGHT", -4, 0)
  r.label = E.text(r, "GameFontHighlight", 12, "medium"); r.label:SetPoint("LEFT", r.icon, "RIGHT", 8, 0); r.label:SetWordWrap(false)
  r.zone = E.text(r, "GameFontHighlightSmall", 11); r.zone:SetPoint("RIGHT", r.go, "LEFT", -8, 0); r.zone:SetJustifyH("RIGHT"); r.zone:SetWordWrap(false); r.zone:SetWidth(130)
  return r
end

local function build()
  local E = ns.HubEnv
  local f = CreateFrame("Frame", "FORGEVERJeux", UIParent)
  f:SetSize(W, H); f:SetPoint("CENTER", 0, 40); f:SetFrameStrata("DIALOG"); f:EnableMouse(true); f:SetClampedToScreen(true)
  f.box = E.box(f, "BACKGROUND", 10)
  f:SetMovable(true); f:RegisterForDrag("LeftButton"); f:SetScript("OnDragStart", f.StartMoving); f:SetScript("OnDragStop", f.StopMovingOrSizing)
  f.title = E.text(f, "GameFontNormal", 14, "bold"); f.title:SetPoint("TOPLEFT", 14, -13); f.title:SetText("Jeux de la guilde")
  f.close = E.makeButton(f, "×", 26, 24, function() f:Hide() end, "ghost"); f.close:SetPoint("TOPRIGHT", -8, -8)
  -- Accueil : choix du jeu, règle, membres à inviter
  f.tabs = {}
  for i, k in ipairs(ORDER) do
    local b = E.makeButton(f, GAMES[k].label, 126, 26, function() ns.db.jeu = k; notice = nil; draw() end, "seg")
    b:SetPoint("TOPLEFT", 14 + (i - 1) * 132, -42); b.game = k
    f.tabs[i] = b
  end
  f.rule = E.text(f, "GameFontHighlightSmall", 12); f.rule:SetPoint("TOPLEFT", 16, -76); f.rule:SetWidth(W - 32)
  f.news = E.text(f, "GameFontHighlightSmall", 12, "medium"); f.news:SetPoint("BOTTOMLEFT", 16, 16); f.news:SetWidth(W - 32)
  f.none = E.text(f, "GameFontHighlight", 12); f.none:SetPoint("TOPLEFT", 16, -136); f.none:SetWidth(W - 32)
  f.rows, f.off = {}, 0
  f:EnableMouseWheel(true)
  f:SetScript("OnMouseWheel", function(_, d) f.off = f.off - d; draw() end)
  -- Partie : score, tour, dé ou grille
  f.score = E.text(f, "GameFontNormal", 14, "bold"); f.score:SetPoint("TOP", 0, -50); f.score:SetJustifyH("CENTER"); f.score:SetWidth(W - 40)
  f.turn = E.text(f, "GameFontHighlight", 13, "medium"); f.turn:SetPoint("TOP", 0, -76); f.turn:SetJustifyH("CENTER"); f.turn:SetWidth(W - 40)
  f.big = E.text(f, "GameFontNormal", 52, "bold"); f.big:SetPoint("TOP", 0, -112); f.big:SetJustifyH("CENTER")
  f.info = E.text(f, "GameFontHighlightSmall", 12); f.info:SetPoint("TOP", 0, -180); f.info:SetJustifyH("CENTER"); f.info:SetWidth(W - 40)
  f.log = E.text(f, "GameFontHighlightSmall", 12); f.log:SetPoint("TOP", 0, -256); f.log:SetJustifyH("CENTER"); f.log:SetWidth(W - 40)
  f.roll = E.makeButton(f, "", 200, 32, rollDice, "primary"); f.roll:SetPoint("TOP", 0, -208)
  f.cells = {}
  for i = 1, 9 do
    local c = E.makeButton(f, "", CELL, CELL, function() move(true, i) end, "cell")
    c:SetPoint("TOPLEFT", (W - 3 * CELL - 12) / 2 + ((i - 1) % 3) * (CELL + 6), -110 - math.floor((i - 1) / 3) * (CELL + 6))
    E.setFont(c.text, "bold", 34)
    f.cells[i] = c
  end
  f.again = E.makeButton(f, "Rejouer", 130, 28, playAgain, "primary"); f.again:SetPoint("BOTTOMRIGHT", f, "BOTTOM", -5, 14)
  f.quit = E.makeButton(f, "", 130, 28, function() leave(nil, true) end); f.quit:SetPoint("BOTTOMLEFT", f, "BOTTOM", 5, 14)
  f:Hide()
  if UISpecialFrames then table.insert(UISpecialFrames, "FORGEVERJeux") end -- Échap ferme ; la partie continue
  win = f
end

draw = function()
  if not (win and win:IsShown()) then return end
  local E, f = ns.HubEnv, win
  local s, a = E.skin(), E.accent()
  f.box:SetColors(s.panel, s.border); f.title:SetTextColor(E.rgb(a)); f.close:Restyle()
  local home, play = not S, S and S.state ~= "ask" or false
  local G = S and GAMES[S.game]
  -- Accueil
  local game = ns.db.jeu or "D"
  for _, b in ipairs(f.tabs) do b:SetActive(b.game == game); b:SetShown(home) end
  f.rule:SetShown(home); f.rule:SetText(GAMES[game] and GAMES[game].rule or ""); f.rule:SetTextColor(E.rgb(s.text))
  f.news:SetShown(home); f.news:SetText(notice or ""); f.news:SetTextColor(E.rgb(a))
  local list = home and mates() or {}
  f.off = math.max(0, math.min(f.off, #list - ROWS))
  f.none:SetShown(home and #list == 0)
  f.none:SetText("Aucun autre membre en ligne pour l'instant."); f.none:SetTextColor(E.rgb(s.muted))
  for i = 1, ROWS do
    local x, r = list[f.off + i], f.rows[i]
    if x then
      if not r then r = makeRow(E, i); f.rows[i] = r end
      r.name = x.name
      r.box:SetColors(s.row, s.border); r.icon:SetTexture(E.classIcon(x.r.class))
      r.label:SetText(short(x.name)); r.label:SetTextColor(E.rgb(x.has and E.classColor(x.r.class) or s.muted))
      r.icon:SetAlpha(x.has and 1 or 0.45)
      r.go.tip = not x.has and "Ce joueur n'a peut-être pas FORGEVER : sans lui, il ne verra pas ton invitation." or false
      r.zone:SetText(ns.isStr(x.r.zone) and x.r.zone or ""); r.zone:SetTextColor(E.rgb(s.muted))
      r.go:Restyle(); r:Show()
    elseif r then r.name = nil; r:Hide() end
  end
  -- Partie
  local dice = play and G.roll and true or false
  f.score:SetShown(not home); f.turn:SetShown(not home)
  f.big:SetShown(dice); f.info:SetShown(dice); f.log:SetShown(dice)
  f.roll:SetShown(dice and S.state == "play")
  for _, c in ipairs(f.cells) do c:SetShown(play and S.game == "M") end
  f.again:SetShown(play and S.state == "over"); f.quit:SetShown(not home)
  if home then return end
  local who = first(S.foe)
  f.score:SetTextColor(E.rgb(s.text)); f.turn:SetTextColor(E.rgb(a))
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
      ns.Print("Cette fenêtre fait partie de « Mon personnage », qui n'est pas dans ton choix d'utilisation. Pour la changer : /wfo choix.")
      return
    end
    ns.Print("Active d'abord « Jeux entre membres de la guilde », dans la page Confort.")
    if ns._ConfortPage then ns._ConfortPage.cat, ns._ConfortPage.off = "outils", 0 end
    ns:ShowHub("confort")
    return
  end
  if win and win:IsShown() then win:Hide() return end
  if not (IsInGuild and IsInGuild()) then ns.Print("Ces jeux se jouent entre membres d'une guilde : rejoins-en une d'abord.") return end
  if not win then build() end
  if C_GuildInfo and C_GuildInfo.GuildRoster then pcall(C_GuildInfo.GuildRoster) end -- qui est en ligne maintenant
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
  pop.msg:SetText(short(asked.from) .. " te propose une partie."); pop.msg:SetTextColor(E.rgb(s.text))
  pop.yes:Restyle(); pop.no:Restyle(); pop.quiet:Restyle()
  pop:Show()
  if PlaySound and SOUNDKIT and SOUNDKIT.IG_PLAYER_INVITE then pcall(PlaySound, SOUNDKIT.IG_PLAYER_INVITE) end
end

ns._Jeux = { prefix = PREFIX, send = send, invite = invite, answer = answer, move = move, roll = rollDice, again = playAgain, leave = leave, parse = parseRoll,
  receive = onMessage, state = function() return S, asked, rolling, notice end } -- (tests)
