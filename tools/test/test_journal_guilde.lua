-- Journal de la guilde (27/12/2026) : une vue de l'accueil de la guilde. Les nouvelles (journal du jeu, niveaux
-- atteints, boss vaincus, record en ligne) et les heures où la guilde est en ligne. Rien n'est envoyé.
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
local fails = 0
local function check(label, ok, got) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and got ~= nil) and (" (" .. tostring(got) .. ")") or "")); if not ok then fails = fails + 1 end end
local SAID = 0
C_ChatInfo = C_ChatInfo or {}
C_ChatInfo.SendChatMessage = function() SAID = SAID + 1 end
local T = 0
local realGetTime = GetTime
function GetTime() return T end
ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN")
for _ = 1, 30 do if #TIMERS == 0 then break end RunTimers() end
local G = ns:GuildDB()
local function fresh() T = T + 100; return ns._GuildJournalDiff(true) end
local function kinds() local t = {}; for _, e in ipairs(G.journal or {}) do t[#t + 1] = e.k .. ":" .. tostring(e.a or e.x) end return table.concat(t, " ") end

-- 1. Première lecture : la liste est retenue, rien n'est annoncé
G.journal, G.snap, G.activity, G.peak = nil, nil, nil, nil
check("première lecture : rien d'annoncé, la liste retenue", fresh() and #G.journal == 0 and G.snap["Thrallia-Hurlesang"] ~= nil, kinds())
check("le premier record est posé sans être annoncé", G.peak and G.peak.n == 2, G.peak and G.peak.n)

-- 2. Un membre passe au niveau maximum, un autre monte en grade, un nouveau arrive, un part
local keep = {}
for i, r in ipairs(GUILD_ROSTER) do keep[i] = { table.unpack(r) } end
GUILD_ROSTER[4][4] = 60                      -- Sansaddon : 58 → 60
GUILD_ROSTER[2][2], GUILD_ROSTER[2][3] = "Officier", 1 -- Thrallia : Membre → Officier
GUILD_ROSTER[5] = { "Nouveau-Hurlesang", "Membre", 3, 12, "", "Durotar", "", "", true, 0, "ROGUE" }
table.remove(GUILD_ROSTER, 3)                -- Petithrall part
fresh()
local k = " " .. kinds() .. " "
check("niveau maximum atteint", k:find(" ding:Sansaddon-Hurlesang ", 1, true) ~= nil, k)
check("promotion vue", k:find(" up:Thrallia-Hurlesang ", 1, true) ~= nil, k)
check("arrivée et départ vus", k:find(" join:Nouveau-Hurlesang ", 1, true) ~= nil and k:find(" left:Petithrall-Hurlesang ", 1, true) ~= nil, k)
local n = #G.journal
fresh()
check("rien de neuf : rien n'est répété", #G.journal == n, #G.journal)

-- 3. Liste incomplète (le jeu n'a pas tout donné) : pas de faux départs
local full = GUILD_ROSTER
GUILD_ROSTER = { full[1] }
local realN = GetNumGuildMembers
function GetNumGuildMembers() return 4 end
fresh()
check("liste incomplète : aucun départ inventé", #G.journal == n, kinds())
GetNumGuildMembers = realN
fresh()
check("… ni quand presque toute la guilde manque d'un coup", #G.journal == n, kinds())
GUILD_ROSTER = full
fresh()
check("… la liste revenue entière : toujours rien d'inventé", #G.journal == n, kinds())
-- (un vrai départ en masse finit par être cru : trois lectures de suite le confirment)
GUILD_ROSTER = { full[1] }
fresh(); fresh()
check("départ en masse vu deux fois : pas encore cru", #G.journal == n, kinds())
fresh()
check("… vu trois fois de suite : noté", #G.journal == n + 3, kinds())
GUILD_ROSTER = full
fresh()
n = #G.journal

-- 4. Phrases
local function text(e) local a, b = ns.GuildJournalText(e); return a .. (b and (" | " .. b) or "") end
check("phrases : arrivée, départ, niveau", text({ k = "join", a = "Aube-Hurlesang" }) == "Aube a rejoint la guilde" and text({ k = "left", a = "Aube-Hurlesang" }) == "Aube a quitté la guilde"
  and text({ k = "ding", a = "Aube-Hurlesang", x = 60 }) == "Aube a atteint le niveau 60")
check("phrases : promotion avec le rang et l'auteur", text({ k = "up", a = "Aube", b = "Drakotan", x = "Officier" }) == "Aube est promu : Officier | par Drakotan", text({ k = "up", a = "Aube", b = "Drakotan", x = "Officier" }))
check("phrases : boss, première fois puis les suivantes", text({ k = "kill", a = "Onyxia", n = 30, of = 40, first = true }) == "Première victoire : Onyxia | 30 de la guilde sur 40"
  and text({ k = "kill", a = "Onyxia", n = 30, of = 40 }):find("^Onyxia vaincu") ~= nil)

-- 5. Le journal du jeu : il passe devant ce que la liste comparée a vu
local LOG = {
  { "join", "Aube", nil, nil, 0, 0, 0, 2 },
  { "promote", "Drakotan", "Aube", "Vétéran", 0, 0, 1, 0 },
  { "remove", "Drakotan", "Vilain", nil, 0, 0, 3, 0 },
  { "invite", "Drakotan", "Aube", nil, 0, 0, 0, 3 },
  { "quit", "Lassé", nil, nil, 0, 1, 0, 0 },
}
function GetNumGuildEvents() return #LOG end
function GetGuildEventInfo(i) return table.unpack(LOG[i], 1, 8) end
local asked = 0
QueryGuildEventLog = function() asked = asked + 1 end
T = T + 100
check("le journal est demandé au jeu, pas deux fois de suite", ns._GuildJournalAsk() == true and ns._GuildJournalAsk() == false and asked == 1, asked)
local news, has = ns.GuildJournal()
local order = {}
for _, e in ipairs(news) do order[#order + 1] = e.k .. ":" .. tostring(e.a or e.x) end
order = table.concat(order, " ")
check("journal du jeu lu, sans les invitations", has and order:find("join:Aube", 1, true) and order:find("kick:Vilain", 1, true) and not order:find("invite", 1, true), order)
check("… le plus récent d'abord", order:find("join:Aube", 1, true) < order:find("up:Aube", 1, true) and order:find("up:Aube", 1, true) < order:find("kick:Vilain", 1, true) and order:find("kick:Vilain", 1, true) < order:find("left:Lassé", 1, true), order)
check("… la liste comparée se tait, le niveau atteint reste", not order:find("join:Nouveau", 1, true) and order:find("ding:Sansaddon", 1, true) ~= nil, order)
local kick
for _, e in ipairs(news) do if e.k == "kick" then kick = e end end
check("renvoi : qui est parti, et par qui", kick and kick.a == "Vilain" and kick.b == "Drakotan" and text(kick) == "Vilain a été renvoyé | par Drakotan", kick and text(kick))

-- 6. Boss vaincu par un groupe de la guilde
local UNIT = { raid1 = { "Drakotan" }, raid2 = { "Thrallia" }, raid3 = { "Inconnu", "Ailleurs" } }
local rU, rN, rG, rR = UnitExists, UnitName, GetNumGroupMembers, IsInRaid
UnitExists = function(u) return UNIT[u] ~= nil end
UnitName = function(u) local x = UNIT[u]; if x then return x[1], x[2] end end
GetNumGroupMembers = function() return 3 end
IsInRaid = function() return false end
n = #G.journal
FireEvent("ENCOUNTER_END", 1084, "Onyxia", 9, 40, 1)
check("boss de donjon à cinq : pas dans le journal", #G.journal == n)
IsInRaid = function() return true end
FireEvent("ENCOUNTER_END", 1084, "Onyxia", 9, 40, 0)
check("boss raté : rien", #G.journal == n)
FireEvent("ENCOUNTER_END", 1084, "Onyxia", 9, 40, 1)
local last = G.journal[#G.journal]
check("boss vaincu à deux de la guilde sur trois : noté, première fois", #G.journal == n + 1 and last.k == "kill" and last.a == "Onyxia" and last.n == 2 and last.of == 3 and last.first == true, last and last.n)
check("… les présents sont gardés", last.who and #last.who == 2, last.who and #last.who)
FireEvent("ENCOUNTER_END", 1084, "Onyxia", 9, 40, 1)
check("deuxième victoire : plus « première »", G.journal[#G.journal].first == nil and #G.journal == n + 2)
UNIT.raid2 = { "Inconnu2", "Ailleurs" }
FireEvent("ENCOUNTER_END", 1085, "Ragnaros", 9, 40, 1)
check("groupe surtout hors de la guilde : pas compté", #G.journal == n + 2, kinds())
UnitExists, UnitName, GetNumGroupMembers, IsInRaid = rU, rN, rG, rR

-- 7. Présence en ligne : moyenne par tranche de trois heures, jour le plus actif, record
G.activity, G.peak = {}, { n = 2, t = 0 }
G.activity[1 * 24 + 21] = { n = 4, s = 40 }  -- lundi 21 h : 10 en moyenne
G.activity[1 * 24 + 22] = { n = 2, s = 8 }   -- lundi 22 h : 4
G.activity[3 * 24 + 9] = { n = 2, s = 2 }    -- mercredi 9 h : 1
local A = ns.GuildActivity()
check("présence : huit tranches, 21 h à 24 h à 8 en moyenne", #A.slots == 8 and math.abs(A.slots[8].avg - 8) < 0.01 and A.slots[1].avg == nil and math.abs(A.max - 8) < 0.01 and A.samples == 8, A.slots[8].avg)
check("présence : lundi d'abord, 8 en moyenne", #A.days == 7 and A.days[1].wday == 2 and math.abs(A.days[1].avg - 8) < 0.01 and math.abs(A.days[3].avg - 1) < 0.01)
T = T + 1000
local before = 0
for _, a in pairs(G.activity) do before = before + a.n end
ns._GuildJournalDiff(true)
local after = 0
for _, a in pairs(G.activity) do after = after + a.n end
check("un relevé toutes les dix minutes, pas à chaque mise à jour", after == before + 1 and (function() T = T + 30; ns._GuildJournalDiff(true); local c = 0; for _, a in pairs(G.activity) do c = c + a.n end return c == after end)(), after - before)

-- Record battu : une seule ligne dans le journal, la dernière
G.peak = { n = 2, t = 0 }
GUILD_ROSTER[5], GUILD_ROSTER[6], GUILD_ROSTER[7] = { "Un-Hurlesang", "Membre", 3, 60, "", "", "", "", true, 0, "MAGE" }, { "Deux-Hurlesang", "Membre", 3, 60, "", "", "", "", true, 0, "MAGE" }, { "Trois-Hurlesang", "Membre", 3, 60, "", "", "", "", true, 0, "MAGE" }
T = T + 1000; ns._GuildJournalDiff(true)
GUILD_ROSTER[8] = { "Quatre-Hurlesang", "Membre", 3, 60, "", "", "", "", true, 0, "MAGE" }
T = T + 1000; ns._GuildJournalDiff(true)
local recs, lastRec = 0, nil
for _, e in ipairs(G.journal) do if e.k == "record" then recs = recs + 1; lastRec = e end end
check("record battu deux fois : une seule ligne, la dernière", recs == 1 and lastRec.x == G.peak.n and G.peak.n >= 6, recs .. " / " .. tostring(G.peak.n))
check("phrase du record", ns.GuildJournalText(lastRec) == "Record : " .. G.peak.n .. " membres en ligne", ns.GuildJournalText(lastRec))

-- 8. La page
G.activity = { [1 * 24 + 21] = { n = 4, s = 40 }, [1 * 24 + 22] = { n = 2, s = 8 }, [3 * 24 + 9] = { n = 2, s = 2 } }
ns:ShowHub("g:journal")
for _ = 1, 10 do if #TIMERS == 0 then break end RunTimers() end
local hub = WFOHubFrame
local heads, rows = {}, {}
for _, r in ipairs(hub.rows or {}) do
  if r._shown and r.data then
    if r.data.header then heads[#heads + 1] = r.data.header else rows[#rows + 1] = r.data end
  end
end
check("page : deux parties, la présence puis les nouvelles", #heads == 2 and heads[1] == "Quand la guilde est en ligne" and heads[2] == "Dernières nouvelles", table.concat(heads, " / "))
local best, bestDay
for _, d in ipairs(rows) do
  if d.key == "jr:slot:21" then best = d end
  if d.key == "jr:day" then bestDay = d end
end
check("page : la meilleure tranche est dite, sa barre pleine", best and tostring(best.sub):find("Le meilleur moment", 1, true) ~= nil and math.abs(best.pct - 100) < 0.01 and best.right == "8.0", best and best.right)
check("page : le jour le plus actif", bestDay and bestDay.title == "Le jour le plus actif : lundi", bestDay and bestDay.title)
check("page : titre et choix « Voir »", tostring(hub.pageTitle._text):find("Journal", 1, true) ~= nil, hub.pageTitle._text)
check("rien n'a été envoyé dans la discussion", SAID == 0, SAID)

-- 9. Sans relevés : la page le dit
G.activity = {}
ns:ShowHub("g:journal")
for _ = 1, 10 do if #TIMERS == 0 then break end RunTimers() end
local few
for _, r in ipairs(hub.rows or {}) do if r._shown and r.data and r.data.title == "Encore trop peu de relevés" then few = true end end
check("trop peu de relevés : la page le dit au lieu d'une courbe vide", few == true)

print(fails == 0 and "JOURNAL DE GUILDE : TOUT OK" or ("=== " .. fails .. " ÉCHECS ==="))
if fails > 0 then error(fails .. " échec(s)") end
