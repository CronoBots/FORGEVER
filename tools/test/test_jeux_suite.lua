-- Jeux de la guilde, la suite (12/12/2026, comportement étudié dans OneForAll) : qui a les jeux allumés, recherche par
-- nom, réponse de chaque invité, table rejointe en pleine partie (on regarde, puis on joue), Morpion à une table avec
-- ceux qui regardent, petite fenêtre « à toi de jouer », journal de la table, historique complet, position gardée,
-- « pas maintenant » fini en rouvrant les jeux. Trois joueurs, chacun avec son addon ; messages cachés seulement.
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
  { "Gorak Pierrefer-", "Membre", 3, 60, "", "Les Tarides", "", "", true, 0, "WARRIOR" }, -- (en ligne, jeux coupés)
  { "Petit Thrall-", "Reroll", 4, 42, "", "", "", "", false, 0, "WARRIOR" },
}
local function run(sec)
  local stop = NOW + (sec or 0)
  for _ = 1, 4000 do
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

local ME, THR, ARIA, GORAK = "Drakotan Dubois", "Thrallia Sombrelune", "Aria Ventlame", "Gorak Pierrefer"
local SENT, LASTMAX, INST = {}, {}, {}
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
local function rollAs(x, short, v)
  LASTMAX[short] = nil
  x.J.roll()
  local max = LASTMAX[x.ns.GuildMe()]
  if not max then return false end
  FireEvent("CHAT_MSG_SYSTEM", short .. " obtient un " .. v .. " (1-" .. max .. ").")
  run(1)
  return true
end
local function shownRows(win) local t = {}; for _, r in ipairs(win.rows) do if r:IsShown() then t[#t + 1] = r end end return t end
local function has(list, v) for _, x in ipairs(list) do if x == v then return true end end return false end
local function journal(x) return table.concat((x.J.tbl() or {}).journal or {}, "\n") end

-- 1) Qui a les jeux allumés : chacun le dit à la guilde en les allumant, les autres répondent
run(12)
local P = J.present()
check("jeux allumés : les deux autres sont connus, pas Gorak (jeux coupés)", P[THR] and P[ARIA] and not P[GORAK])
check("et ils me connaissent aussi", T.present()[ME] and A.present()[ME])
ns:ShowGuildGames(); run(1)
local win = FORGEVERJeux
check("accueil : combien ont les jeux allumés", win.count._text:find("2 membres ont les jeux allumés", 1, true), win.count._text)
local rows = shownRows(win)
check("ceux qui ont les jeux allumés d'abord, Gorak ensuite", #rows == 3 and rows[1].label._text:find("Aria", 1, true) and rows[2].label._text:find("Thrallia", 1, true) and rows[3].label._text:find("Gorak", 1, true), #rows)
check("« prêt à jouer » pour eux, la zone pour Gorak, avec un mot d'avertissement", rows[1].zone._text:find("prêt à jouer", 1, true) and rows[3].zone._text == "Les Tarides" and rows[3].go.tip and not rows[1].go.tip, rows[3].zone._text)

-- 2) Recherche par nom
win.search:SetText("gor"); win.search._scripts.OnTextChanged(win.search, true); run(1)
rows = shownRows(win)
check("recherche : seulement Gorak", #rows == 1 and rows[1].label._text:find("Gorak", 1, true), #rows)
win.search:SetText("zzz"); win.search._scripts.OnTextChanged(win.search, true); run(1)
check("personne avec ce nom : c'est dit", win.none:IsShown() and win.none._text == "Personne avec ce nom.", win.none._text)
win.search.clear._scripts.OnClick(win.search.clear); run(1)
check("recherche effacée : tout le monde revient", #shownRows(win) == 3)

-- 3) Aria coupe ses jeux : elle n'est plus comptée ; rallumés : de nouveau
INST[ARIA].ns.switch(false); run(2)
check("jeux coupés : « B » à la guilde, Aria n'est plus comptée", not J.present()[ARIA] and win.count._text:find("1 membre a les jeux allumés", 1, true), win.count._text)
INST[ARIA].ns.switch(true); run(12)
check("rallumés : comptée de nouveau, et elle me connaît", J.present()[ARIA] and A.present()[ME])

-- 4) Ma table : la réponse de chaque invité (refusé, en pause, pas de réponse)
ns.db.jeu = "D"; J.open(); run(2)
J.tableInvite(THR); run(2)
check("Thrallia invitée : en attente", J.tbl().invited[THR].s == "wait" and select(2, T.state()) and select(2, T.state()).tbl)
T.answer(false); run(2)
check("elle refuse : l'hôte le voit", J.tbl().invited[THR].s == "n")
local refused
for _, r in ipairs(shownRows(win)) do if r.label._text:find("Thrallia", 1, true) then refused = r end end
check("ma fenêtre : « a refusé », avec « Réinviter »", refused and refused.zone._text:find("a refusé", 1, true) and refused.go.text._text == "Réinviter", refused and refused.zone._text)
J.tableInvite(ARIA); run(2)
FORGEVERJeuxInvitation.quiet._scripts.OnClick(FORGEVERJeuxInvitation.quiet); run(2) -- (la fenêtre d'invitation d'Aria)
check("« pas maintenant » : l'hôte voit « en pause »", J.tbl().invited[ARIA].s == "q")
run(11); J.tableInvite(ARIA); run(3)
check("toujours en pause : réponse toute seule, sans fenêtre", J.tbl().invited[ARIA].s == "q" and select(2, A.state()) == nil)
J.tableInvite(GORAK); run(40)
check("Gorak (jeux coupés) : « pas de réponse »", J.tbl().invited[GORAK].s == "gone")
check("le journal de la table le raconte", journal(INST[ME]):find("Invitation envoyée à Thrallia", 1, true) and journal(INST[ME]):find("Thrallia : a refusé", 1, true) and journal(INST[ME]):find("Gorak n'a pas répondu", 1, true), journal(INST[ME]))
local menuRows
local realMenu = ns.HubEnv.openChoiceMenu
ns.HubEnv.openChoiceMenu = function(_, list) menuRows = list end
win.inv._scripts.OnClick(win.inv)
local seen = {}
for _, e in ipairs(menuRows or {}) do if e[2] then seen[#seen + 1] = e[2] end end
local menu = table.concat(seen, " | ")
check("menu Inviter : recherche, puis chaque membre avec sa réponse", seen[1] == "Chercher un nom…" and menu:find("Thrallia Sombrelune   |cffffd100a refusé", 1, true) and menu:find("Aria Ventlame   |cffffd100en pause", 1, true), menu)
J.setQuery("ari"); win.inv._scripts.OnClick(win.inv)
seen = {}
for _, e in ipairs(menuRows or {}) do if e[2] then seen[#seen + 1] = e[2] end end
check("menu Inviter filtré par le nom cherché", #seen == 2 and seen[2]:find("Aria", 1, true), table.concat(seen, " | "))
J.setQuery(""); ns.HubEnv.openChoiceMenu = realMenu

-- 5) Rejoindre en pleine partie : on regarde celle-ci, on joue la suivante
T.join(ME); run(2)
J.start(); run(2)
check("partie lancée à deux", J.tbl().state == "play" and #J.tbl().g.order == 2)
check("mon tour : je lance", rollAs(INST[ME], "Drakotan", 500))
local _, aOthers = A.tbl()
check("Aria voit ma table « partie en cours »", aOthers[ME] and aOthers[ME].phase == "p")
A.join(ME); run(3)
local at = A.tbl()
check("Aria assise en pleine partie : elle la voit où elle en est", at and not at.joining and at.state == "play" and at.g.max == 500 and at.g.order[at.g.turn] == THR, at and at.state)
check("elle ne joue pas celle-ci", at and not has(at.g.order, ARIA))
check("son journal : elle regarde", journal(INST[ARIA]):find("tu la regardes", 1, true))
check("mon journal : elle joue la prochaine", journal(INST[ME]):find("Aria s'est assis : il joue la prochaine partie.", 1, true), journal(INST[ME]))
check("son tour : elle lance", rollAs(INST[THR], "Thrallia Sombrelune", 200))
check("Aria suit les lancers", A.tbl().g.max == 200 and A.tbl().g.order[A.tbl().g.turn] == ME)
rollAs(INST[ME], "Drakotan", 1)
check("fin de partie, chez elle aussi", A.tbl().state == "over" and A.tbl().res.lose == ME and A.tbl().res.win == THR)
check("pas comptée dans son historique (elle regardait)", not A.stats().by.D or A.stats().by.D.n == 0)
J.start(); run(2)
check("partie suivante : Aria joue", has(J.tbl().g.order, ARIA) and has(A.tbl().g.order, ARIA) and #A.tbl().g.order == 3)
J.quitTable(); run(2); T.quitTable(); run(2); A.quitTable(); run(2)

-- 6) Morpion à une table : deux joueurs, les autres regardent ; fenêtre fermée, « à toi de jouer »
INST[ARIA].ns.db.jeu = "M"; A.open(); run(2)
J.join(ARIA); run(2); T.join(ARIA); run(2)
check("trois à la table de Morpion", #A.tbl().seats == 3 and #J.tbl().seats == 3)
A.start(); run(2)
local g = J.tbl().g
check("deux joueurs : Aria (X) et moi (O) ; Thrallia regarde", g.order[1] == ARIA and g.order[2] == ME and #g.order == 2 and #T.tbl().g.order == 2)
win:Hide()
A.cell(5); run(2)
check("son coup arrive chez moi et chez Thrallia", J.tbl().g.cells[5] == 1 and T.tbl().g.cells[5] == 1)
local tp = J.turnPop()
check("fenêtre fermée : « à toi de jouer », aspect des infobulles", tp and tp:IsShown() and tp.text._text == "À toi de jouer au Morpion !", tp and tp.text._text)
tp:Hide(); J.draw()
check("une seule fois par tour", not tp:IsShown())
tp:Show(); tp.ok._scripts.OnClick(tp.ok); run(1)
check("OK ouvre les jeux, la petite fenêtre s'en va", win:IsShown() and not tp:IsShown())
check("la grille, avec ceux qui regardent", win.cells[5]:IsShown() and win.cells[5].text._text == "X" and win.info._text:find("Regardent : Thrallia", 1, true), win.info._text)
win.cells[1]._scripts.OnClick(win.cells[1]); run(2)
check("mon coup d'un clic, chez chacun", A.tbl().g.cells[1] == 2 and T.tbl().g.cells[1] == 2)
A.cell(1); run(1)
check("case déjà prise : refusée", A.tbl().g.k == 2)
A.cell(3); run(2); J.cell(2); run(2); A.cell(7); run(2)
check("trois en diagonale : Aria gagne, je perds", J.tbl().state == "over" and J.tbl().res.win == ARIA and J.tbl().res.lose == ME and T.tbl().res.win == ARIA)
check("historique : perdue chez moi, gagnée chez Aria, rien chez Thrallia", J.stats().by.M.l == 1 and A.stats().by.M.w == 1 and not T.stats().by.M)
win.jbtn._scripts.OnClick(win.jbtn)
check("journal de la table : coups et résultat", win.jtext:IsShown() and win.jtext._text:find("au centre (X)", 1, true) and win.jtext._text:find("Gagnant : Aria · perdant : toi", 1, true), win.jtext._text)
check("journal : la grille laisse la place", not win.cells[5]:IsShown())
win.jbtn._scripts.OnClick(win.jbtn)
A.start(); run(2)
g = J.tbl().g
check("partie suivante : les joueurs tournent (moi et Thrallia, Aria regarde)", g.order[1] == ME and g.order[2] == THR)
-- Règles : égalité, départ d'un joueur
local M = J.multi.M
local m = M.new({ "a", "b", "c" })
local seq, r = { 1, 2, 3, 5, 4, 6, 8, 7, 9 }
for i, c in ipairs(seq) do r = M.play(m, m.order[m.turn], c) end
check("Morpion : grille pleine sans ligne, égalité", r == "over" and m.draw and not m.win)
m = M.new({ "a", "b" }); M.play(m, "a", 1)
check("un joueur part : l'autre gagne", M.drop(m, "b") == "over" and m.win == "a")
-- Où en est la partie, pour qui arrive : relu à l'identique
local H = J.multi.H
local h = H.new({ "a", "b", "c" }); H.play(h, "a", 50); H.play(h, "b", 50); H.play(h, "c", 10)
local h2 = H.load(J.split(H.save(h, { c = 1, a = 2, b = 3 })), { "c", "a", "b" })
check("Haut/Bas relu : égalité en tête, premier lancer gardé", h2 and h2.phase == "high" and h2.need.a and h2.need.b and not h2.need.c and h2.first.c == 10 and h2.sub == h.sub)
H.play(h2, "a", 70)
check("puis départagés comme chez les autres", H.play(h2, "b", 20) == "over" and h2.win == "a" and h2.lose == "c")
m = M.new({ "a", "b" }); M.play(m, "a", 5); M.play(m, "b", 9)
local m2 = M.load(J.split(M.save(m, { a = 1, b = 2 })), { "a", "b" })
check("Morpion relu : cases et tour", m2 and m2.cells[5] == 1 and m2.cells[9] == 2 and m2.turn == 1 and m2.k == 2)
J.quitTable(); run(2); T.quitTable(); run(2); A.quitTable(); run(2)

-- 7) Historique complet ; tout effacer en deux clics
win.hbtn._scripts.OnClick(win.hbtn)
local ht = win.htext._text
check("historique : chaque jeu et le total", win.htext:IsShown() and ht:find("Morpion : ", 1, true) and ht:find("Death Roll : ", 1, true) and ht:find("Tous les jeux : ", 1, true), ht)
check("chaque partie, avec qui", ht:find("avec Aria", 1, true) and ht:find("perdue", 1, true), ht)
check("l'accueil laisse la place", not win.tabs[1]:IsShown() and not win.search:IsShown())
win.reset._scripts.OnClick(win.reset)
check("effacer : un deuxième clic est demandé", win.reset.text._text == "Sûr ? Clique encore" and #J.stats().log > 0, win.reset.text._text)
win.reset._scripts.OnClick(win.reset)
check("deuxième clic : tout est effacé", #J.stats().log == 0 and next(J.stats().by) == nil)
win.hbtn._scripts.OnClick(win.hbtn)
check("retour à l'accueil", win.tabs[1]:IsShown() and not win.htext:IsShown())

-- 8) Position de la fenêtre gardée
rawset(win, "GetLeft", function() return 321 end); rawset(win, "GetTop", function() return 654 end)
win._scripts.OnDragStop(win)
check("position gardée", ns.db.jeuxPos and ns.db.jeuxPos.l == 321 and ns.db.jeuxPos.t == 654)

-- 9) « Pas maintenant » : fini en rouvrant les jeux
win:Hide()
INST[ARIA].ns.db.jeu = "D"; A.invite(ME); run(2)
check("Aria m'invite", select(2, J.state()) ~= nil)
FORGEVERJeuxInvitation.quiet._scripts.OnClick(FORGEVERJeuxInvitation.quiet); run(2) -- (ma fenêtre d'invitation)
check("« pas maintenant » : Aria sait que je ne veux pas être dérangé", (select(4, A.state()) or ""):find("dérangé", 1, true), select(4, A.state()))
run(11); A.invite(ME); run(2)
check("en pause : pas d'invitation", select(2, J.state()) == nil)
ns:ShowGuildGames(); run(11); A.invite(ME); run(2)
check("jeux rouverts : la pause est finie", select(2, J.state()) ~= nil)
J.answer(false); run(2)

-- 10) Option coupée : la guilde le sait ; jamais une ligne dans la discussion
local n0 = #SENT
ns:SetConfort("guildGames", false); run(2)
local bye = false
for i = n0 + 1, #SENT do if SENT[i][1] == ME and SENT[i][2] == "1~B~0" and SENT[i][3] == "GUILD" then bye = true end end
check("option coupée : « B » à la guilde", bye)
local ok = true
for _, x in ipairs(SENT) do if x[3] ~= "GUILD" and x[3] ~= "WHISPER" then ok = false end end
check("messages : cachés seulement", ok)

print(fails == 0 and "JEUX, LA SUITE OK" or (fails .. " échec(s)"))
