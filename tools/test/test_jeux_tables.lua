-- Jeux de la guilde à plusieurs (12/12/2026, étudié dans OneForAll) : tables annoncées à la guilde, rejointes d'un clic ou
-- sur invitation, Death Roll et Haut/Bas jusqu'à 10 joueurs, celui qui ne lance pas à temps sorti par l'hôte, l'hôte
-- remplacé s'il s'en va, historique des parties. Trois joueurs, chacun avec son addon ; messages cachés seulement.
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan", surname = "Dubois" }
NOW = 1000
function GetTime() return NOW end
IsInInstance = function() return false end
InCombatLockdown = function() return false end
IsInGuild = function() return true end
GetNormalizedRealmName = function() return "" end
GUILD_ROSTER = {
  { "Drakotan Dubois-", "Officier", 1, 60, "", "Orgrimmar", "", "", true, 0, "HUNTER" },
  { "Thrallia Sombrelune-", "Membre", 3, 60, "", "Durotar", "", "", true, 0, "PRIEST" },
  { "Aria Ventlame-", "Membre", 3, 58, "", "Tanaris", "", "", true, 0, "MAGE" },
  { "Petit Thrall-", "Reroll", 4, 42, "", "", "", "", false, 0, "WARRIOR" },
}
local function run(sec)
  local stop = NOW + (sec or 0)
  for _ = 1, 2000 do
    local best
    for i, t in ipairs(TIMERS) do if t.t <= stop and (not best or t.t < TIMERS[best].t or (t.t == TIMERS[best].t and t.s < TIMERS[best].s)) then best = i end end
    if not best then break end
    local t = table.remove(TIMERS, best)
    if t.t > NOW then NOW = t.t end
    t.fn()
  end
  NOW = stop
end
ns = LoadAddon("FORGEVER")
local fails = 0
local function check(label, ok, why) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why ~= nil) and (" · " .. tostring(why)) or "")); if not ok then fails = fails + 1 end end
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); run(30)

local ME, THR, ARIA = "Drakotan Dubois", "Thrallia Sombrelune", "Aria Ventlame"
local SENT, LASTMAX, INST = {}, {}, {}
-- Le canal de la guilde : chacun reçoit les messages des autres ; un chuchotement : son destinataire seulement
local function deliver(from, prefix, msg, chan, to)
  assert(#msg <= 255, "message trop long : " .. #msg)
  SENT[#SENT + 1] = { from, msg, chan, to }
  if chan == "GUILD" then
    for name, x in pairs(INST) do
      if name ~= from then C_Timer.After(0.05, function() x.J.receive(prefix, msg, "GUILD", from .. "-") end) end
    end
  elseif chan == "WHISPER" then
    local x = INST[ns.GuildFullName(to) or to]
    if x then C_Timer.After(0.05, function() x.J.receive(prefix, msg, "WHISPER", from .. "-") end) end
  end
  return 0
end
C_ChatInfo.SendAddonMessage = function(p, m, c, t) return deliver(ME, p, m, c, t) end
RandomRoll = function(lo, hi) LASTMAX[ME] = hi end
-- Les addons des deux autres : le même fichier, chacun dans son espace
local function instance(name)
  local x = setmetatable({ db = {}, printed = {} }, { __index = ns })
  x.ConfortDefine = function() end
  x.ConfortEvent = function() end
  x.ConfortWhen = function(_, fn) x.switch = fn end
  x.GuildMe = function() return name end
  x.Notice = function(t) x.printed[#x.printed + 1] = t end
  local env = setmetatable({
    C_ChatInfo = { SendAddonMessage = function(p, m, c, t) return deliver(name, p, m, c, t) end, RegisterAddonMessagePrefix = function() return true end },
    RandomRoll = function(lo, hi) LASTMAX[name] = hi end,
  }, { __index = _G })
  local chunk = assert(loadfile("FORGEVER/JeuxGuilde.lua", "t", env))
  chunk("FORGEVER", x)
  x.switch(true)
  return { ns = x, J = x._Jeux }
end
ns:SetConfort("guildGames", true)
INST[ME] = { ns = ns, J = ns._Jeux }
INST[THR] = instance(THR)
INST[ARIA] = instance(ARIA)
local J, T, A = INST[ME].J, INST[THR].J, INST[ARIA].J
run(12) -- (chacun dit à la guilde qu'il a les jeux allumés, les autres répondent : on laisse passer ces messages)
-- Lancer le dé (le vrai /rand du jeu, puis sa ligne dans la discussion)
local function rollAs(x, short, v)
  LASTMAX[short] = nil
  x.J.roll()
  local who = x.ns.GuildMe()
  local max = LASTMAX[who]
  if not max then return false end
  FireEvent("CHAT_MSG_SYSTEM", short .. " obtient un " .. v .. " (1-" .. max .. ").")
  run(1)
  return true
end

-- 1) Thrallia ouvre une table de Death Roll : annoncée à la guilde, je la vois dans ma fenêtre
local sentBefore = #SENT
ns:ShowGuildGames(); run(1)
local win = FORGEVERJeux
local asked = SENT[sentBefore + 1]
check("fenêtre ouverte : les tables demandées à la guilde", asked and asked[2] == "1~Q~0" and asked[3] == "GUILD")
INST[THR].ns.db.jeu = "D"
T.open(); run(1)
local _, others = J.tbl()
check("table annoncée à toute la guilde", others[THR] and others[THR].game == "D" and others[THR].n == 1, others[THR])
check("ma fenêtre : la table d'abord, avec « Rejoindre »", win.rows[1].label._text:find("Table de Thrallia", 1, true) and win.rows[1].go.text._text == "Rejoindre", win.rows[1].label._text)
check("une table ouverte compte dans la barre d'infos", ns.GuildGamesOpenTables() == 1)

-- 2) Je la rejoins d'un clic ; Aria y est invitée par l'hôte
win.rows[1].go._scripts.OnClick(win.rows[1].go); run(2)
local mine, theirs = J.tbl(), T.tbl()
check("rejointe : assis des deux côtés", mine and not mine.joining and #mine.seats == 2 and #theirs.seats == 2 and mine.seats[2] == ME, mine and #mine.seats)
check("ma fenêtre montre la table : les places, l'hôte attend", win.score._text:find("table de Thrallia", 1, true) and win.turn._text == "En attente de l'hôte…", win.score._text)
T.tableInvite(ARIA); run(2)
local _, asked = A.state()
check("Aria reçoit l'invitation à la table", asked and asked.tbl and asked.from == THR)
A.answer(true); run(2)
check("trois à la table, chez chacun", #J.tbl().seats == 3 and #T.tbl().seats == 3 and #A.tbl().seats == 3)
check("deux joueurs au moins : seul l'hôte lance la partie", not win.again:IsShown())

-- 3) Death Roll à trois : chacun son tour, le serveur lance le dé
T.start(); run(2)
local g = J.tbl().g
check("partie lancée partout, l'hôte commence", J.tbl().state == "play" and A.tbl().state == "play" and g.order[1] == THR, g and g.order[1])
check("pas mon tour : mon dé ne part pas", rollAs(INST[ME], "Drakotan", 500) == false)
check("son tour : elle lance", rollAs(INST[THR], "Thrallia Sombrelune", 500))
check("son lancer arrive chez chacun", J.tbl().g.max == 500 and A.tbl().g.max == 500 and J.tbl().g.order[J.tbl().g.turn] == ME)
check("ma fenêtre : à moi, avec le bouton du dé", win.turn._text == "À toi de lancer !" and win.roll:IsShown() and win.roll.text._text:find("1-500", 1, true), win.turn._text)
J.receive(J.prefix, "1~R~" .. J.tbl().id .. "~1~1~400", "GUILD", ARIA .. "-"); run(1)
check("lancer d'un joueur dont ce n'est pas le tour : refusé", J.tbl().g.max == 500 and #J.tbl().log == 1, J.tbl().g.max)
win.roll._scripts.OnClick(win.roll); FireEvent("CHAT_MSG_SYSTEM", "Drakotan obtient un 1 (1-500)."); run(1)
check("un 1 : j'ai perdu, celle d'avant gagne", J.tbl().state == "over" and J.tbl().res.lose == ME and J.tbl().res.win == THR and T.tbl().res.lose == ME)
check("ma fenêtre : gagnant et perdant", win.turn._text:find("Thrallia", 1, true) and win.turn._text:find("toi", 1, true), win.turn._text)
local mineStats, herStats, ariaStats = J.stats().by.D, T.stats().by.D, A.stats().by.D
check("historique : perdue chez moi, gagnée chez elle, jouée chez Aria", mineStats.l == 1 and herStats.w == 1 and ariaStats.n == 1 and ariaStats.w == 0 and ariaStats.l == 0)

-- 4) Revanche ; je ne lance pas à temps : l'hôte me sort de la table
T.start(); run(2)
check("revanche : celui qui commence change", J.tbl().round == 2 and J.tbl().g.order[1] == ME, J.tbl().g.order[1])
run(125)
local gone = J.tbl()
check("pas lancé à temps : sorti de la table, et c'est dit", gone == nil and select(4, J.state()):find("à temps", 1, true), select(4, J.state()))
check("partie perdue dans mon historique", J.stats().by.D.l == 2)
check("les autres continuent à deux, au tour suivant", #T.tbl().seats == 2 and T.tbl().state == "play" and T.tbl().g.order[T.tbl().g.turn] == ARIA)

-- 5) L'hôte s'en va : Aria prend la table
T.quitTable(); run(2)
check("hôte parti : Aria devient l'hôte", A.tbl() and A.tbl().host == ARIA and T.tbl() == nil)
check("seule restante : gagne la partie", A.stats().by.D.w == 1)
local _, myOthers = J.tbl()
check("la table d'Aria est annoncée à sa place", myOthers[ARIA] and not myOthers[THR], myOthers[THR])
A.quitTable(); run(2)
check("dernière partie : la table disparaît de la liste", ns.GuildGamesOpenTables() == 0)

-- 5 bis) L'hôte se déconnecte en pleine partie : la place suivante devient l'hôte chez chacun, la partie continue
INST[THR].ns.db.jeu = "D"
T.open(); run(1)
J.join(THR); run(2)
T.tableInvite(ARIA); run(2); A.answer(true); run(2)
T.start(); run(2)
check("trois à la table, partie lancée", J.tbl() and #J.tbl().seats == 3 and J.tbl().state == "play")
GUILD_ROSTER[2][9] = false; NOW = NOW + 10
J.roster(); A.roster(); run(1)
local seats = J.tbl() and J.tbl().seats or {}
check("hôte déconnecté : la place suivante devient l'hôte, chez moi et chez Aria", J.tbl() and A.tbl() and J.tbl().host == A.tbl().host and J.tbl().host ~= THR, J.tbl() and J.tbl().host)
check("hôte retiré des places", #seats == 2 and seats[1] ~= THR and seats[2] ~= THR)
check("la partie continue à deux", J.tbl().state == "play" or J.tbl().state == "over", J.tbl().state)
GUILD_ROSTER[2][9] = true; NOW = NOW + 10
J.quitTable(); A.quitTable(); T.quitTable(); run(2)

-- 5 ter) L'hôte recharge son interface en pleine partie (il reste en ligne) : il quitte la table tout de suite, la place
-- suivante devient l'hôte, et sa table n'est plus annoncée
T.open(); run(1)
J.join(THR); run(2)
T.tableInvite(ARIA); run(2); A.answer(true); run(2)
T.start(); run(2)
check("reload : trois à la table, partie lancée", J.tbl() and #J.tbl().seats == 3 and J.tbl().state == "play")
local tLost = T.stats().by.D.l or 0
T.logout(); run(1)
seats = J.tbl() and J.tbl().seats or {}
check("reload de l'hôte : retiré des places chez moi et chez Aria", #seats == 2 and A.tbl() and #A.tbl().seats == 2 and not seats[3], #seats)
check("reload de l'hôte : nouvel hôte, le même chez chacun", J.tbl().host == A.tbl().host and J.tbl().host ~= THR, J.tbl().host)
local _, oth = J.tbl()
check("reload de l'hôte : sa table n'est plus annoncée", oth[THR] == nil)
check("reload en pleine partie : compté perdu chez lui", (T.stats().by.D.l or 0) == tLost + 1)
J.quitTable(); A.quitTable(); T.quitTable(); run(2)
INST[THR].J.hello(); run(12)

-- 6) Haut/Bas : règles à plusieurs (plus haut gagne, plus bas perd, égalités relancées)
local H = J.multi.H
local h = H.new({ "a", "b", "c" })
H.play(h, "a", 50); H.play(h, "b", 50); local r = H.play(h, "c", 10)
check("égalité en tête : seuls ceux-là relancent", r == "next" and h.phase == "high" and h.need.a and h.need.b and not h.need.c)
H.play(h, "a", 70); r = H.play(h, "b", 20)
check("départagés : le plus haut gagne, le plus bas du premier lancer perd", r == "over" and h.win == "a" and h.lose == "c", tostring(h.win) .. "/" .. tostring(h.lose))
h = H.new({ "a", "b" }); H.play(h, "a", 30); r = H.play(h, "b", 30)
check("à deux, égalité : tout le monde relance", r == "next" and h.phase == "all" and h.sub == 1)
check("un lancer de trop : refusé", not H.waits(h, "c") and H.waits(h, "a"))
H.play(h, "a", 40); r = H.play(h, "b", 20)
check("puis départagés", r == "over" and h.win == "a" and h.lose == "b")
h = H.new({ "a", "b", "c" }); H.play(h, "a", 10); H.play(h, "b", 80)
r = H.drop(h, "c")
check("un joueur part en pleine manche : on termine sans lui", r == "over" and h.win == "b" and h.lose == "a")

-- 7) Haut/Bas à la table, avec dix places (liste en deux messages si besoin)
INST[ARIA].ns.db.jeu = "H"
A.open(); run(2)
local big = A.tbl()
for i = 1, 8 do big.seats[#big.seats + 1] = string.format("Personnagelong%02d Nomdefamilletreslong", i) end
local before = #SENT
A.start(); run(2)
local w = 0
for i = before + 1, #SENT do if SENT[i][2]:match("^1~W~") then w = w + 1 end end
check("dix places : la liste part en deux messages, chacun sous 255 caractères", w == 2, w)
A.quitTable(); run(2)

-- 8) Tes parties, sur l'accueil
ns.db.jeu = "D"; win:Hide(); ns:ShowGuildGames(); run(1)
check("accueil : tes parties de Death Roll (dont celles quittées après le départ de l'hôte)", win.hist._text:find("4 perdues", 1, true) and win.hist._text:find("au total", 1, true), win.hist._text)
check("raccourci clavier : les jeux", BINDING_NAME_FORGEVER_GAMES ~= nil)

-- 9) Option coupée : plus rien ; jamais une ligne dans la discussion
ns:SetConfort("guildGames", false)
check("option coupée : aucune table comptée", ns.GuildGamesOpenTables() == 0)
local ok = true
for _, m in ipairs(SENT) do if m[3] ~= "GUILD" and m[3] ~= "WHISPER" then ok = false end end
check("messages : cachés seulement", ok)

print(fails == 0 and "JEUX À PLUSIEURS OK" or (fails .. " échec(s)"))
