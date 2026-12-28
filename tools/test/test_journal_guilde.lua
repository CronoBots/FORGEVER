-- Journal de la guilde (27/12/2026) : une vue de l'accueil de la guilde. Les nouvelles (journal du jeu, niveaux
-- atteints, boss vaincus). Les heures où la guilde est en ligne ne sont pas relevées. Rien n'est envoyé.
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
G.journal, G.snap = nil, nil
check("première lecture : rien d'annoncé, la liste retenue", fresh() and #G.journal == 0 and G.snap["Thrallia-Hurlesang"] ~= nil, kinds())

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

-- 7. Présence en ligne : plus relevée, et ce qu'une version d'essai avait gardé est effacé
G.activity, G.peak = { [45] = { n = 4, s = 40 } }, { n = 9, t = 0 }
table.insert(G.journal, { k = "record", x = 9, t = 0 })
T = T + 1000; ns._GuildJournalDiff(true)
local rec = false
for _, e in ipairs(G.journal) do if e.k == "record" then rec = true end end
check("présence en ligne : rien de relevé, l'ancien effacé", G.activity == nil and G.peak == nil and not rec and ns.GuildActivity == nil)
check("… les nouvelles restent", #G.journal > 0, #G.journal)

-- 8. La page
ns:ShowHub("g:journal")
for _ = 1, 10 do if #TIMERS == 0 then break end RunTimers() end
local hub = WFOHubFrame
local heads, rows = {}, {}
for _, r in ipairs(hub.rows or {}) do
  if r._shown and r.data then
    if r.data.header then heads[#heads + 1] = r.data.header else rows[#rows + 1] = r.data end
  end
end
check("page : les nouvelles seulement", #heads == 1 and heads[1] == "Dernières nouvelles" and #rows > 0, table.concat(heads, " / "))
check("page : titre et choix « Voir »", tostring(hub.pageTitle._text):find("Journal", 1, true) ~= nil, hub.pageTitle._text)
check("rien n'a été envoyé dans la discussion", SAID == 0, SAID)

print(fails == 0 and "JOURNAL DE GUILDE : TOUT OK" or ("=== " .. fails .. " ÉCHECS ==="))
if fails > 0 then error(fails .. " échec(s)") end
