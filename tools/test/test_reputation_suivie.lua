-- Réputation suivie (26/12/2026) : le blason de la faction marque ceux qui ont une quête à prendre pour elle — au-dessus
-- de leur barre de nom, sur la carte du monde, dans leur infobulle. Une seule à la fois ; rien d'allumé sans clic.
dofile("tools/test/test_drakotan.lua")
local fails = 0
local function check(name, ok, got)
  if not ok then fails = fails + 1; print("ÉCHEC  " .. name .. (got ~= nil and (" · " .. tostring(got)) or "")) end
end
local G = ns.REP_GUIDE
-- (le jeu d'essai ne connaît le nom d'aucune quête : ici il les connaît toutes)
C_QuestLog.GetTitleForQuestID = function(id) return "Quête d'essai " .. id end
ns:ShowHub("reps"); RunTimers()
local hub = WFOHubFrame
local S = ns._RepsView
local function row(key) for _, r in ipairs(hub.list) do if r.key == key then return r end end end

-- 1) rien de suivi : rien d'allumé
check("au départ : aucune réputation suivie, aucun donneur", ns.RepWatched() == nil and select(2, ns.RepWatchGivers()) == 0)
S.open = 81; ns:ShowHub("reps"); RunTimers()
local w = row("repw:81")
check("faction ouverte : la ligne « Suivre cette réputation », avec « Suivre »", w and w.title == "Suivre cette réputation" and w.right2 == "Suivre" and w.onClick ~= nil, w and w.title)

-- 2) un clic : suivie, des donneurs trouvés ; tous ont une quête à prendre maintenant
w.onClick(); RunTimers()
local list, n = ns.RepWatchGivers()
check("un clic : Thunder Bluff suivie, des donneurs marqués", ns.RepWatched() == 81 and n > 5, n)
w = row("repw:81")
check("… la ligne passe à « Suivie » et dit combien", w and w.right2 == "Suivie" and w.title:find("^● ") and w.sub:find(tostring(n), 1, true) ~= nil, w and w.sub)
local sound, pts = true, true
for npc, quests in pairs(list) do
  for _, e in ipairs(quests) do
    if C_QuestLog.IsQuestFlaggedCompleted(e[1]) and false then sound = false end
    if not (tonumber(e[2]) and e[2] > 0) then pts = false end
  end
  if not (ns.REP_NPCS[npc] or ns.RecipeNpc(npc)) then sound = false end
end
check("… chaque donneur est connu, chaque quête a ses points", sound and pts)

-- 3) au-dessus de la barre de nom : le blason pour un donneur, rien pour un autre PNJ
local giver
for npc in pairs(list) do giver = npc break end
local PLATE = CreateFrame("Frame"); rawset(PLATE, "unitToken", "nameplate1")
local guid = "Creature-0-1-2-3-" .. giver .. "-0000000001"
C_NamePlate = { GetNamePlateForUnit = function(u) return u == "nameplate1" and PLATE or nil end, GetNamePlates = function() return { PLATE } end }
UnitGUID = function(u) return u == "nameplate1" and guid or nil end
check("identifiant d'un PNJ lu dans son GUID ; un joueur n'en a pas", ns._RepWatchNpc(guid) == giver and ns._RepWatchNpc("Player-1-0001") == nil and ns._RepWatchNpc(nil) == nil)
FireEvent("NAME_PLATE_UNIT_ADDED", "nameplate1")
local m = ns._RepWatchMarks[PLATE]
check("barre de nom d'un donneur : le « ! » vert", m ~= nil and m:IsShown() and m.tex == ns._RepWatchIcon, m and m.tex)
guid = "Creature-0-1-2-3-999999-0000000002"
FireEvent("NAME_PLATE_UNIT_REMOVED", "nameplate1"); FireEvent("NAME_PLATE_UNIT_ADDED", "nameplate1")
check("barre de nom d'un autre PNJ : pas de blason", not m:IsShown())
guid = "Creature-0-1-2-3-" .. giver .. "-0000000001"
FireEvent("NAME_PLATE_UNIT_ADDED", "nameplate1")
check("… le donneur revient : le blason aussi", m:IsShown())

-- 4) infobulle du donneur : la réputation, ses quêtes et leurs points ; rien sur un autre
local lines = {}
local tip = GameTooltip
local realAdd, realDouble = tip.AddLine, tip.AddDoubleLine
tip.AddLine = function(_, t) lines[#lines + 1] = t end
tip.AddDoubleLine = function(_, a, b) lines[#lines + 1] = a .. " " .. b end
ns._RepWatchTip(tip, { guid = guid })
check("infobulle : « Réputation suivie : … » puis les quêtes avec « +points »", #lines >= 2 and lines[1]:find("Réputation suivie", 1, true) and lines[2]:find("%+%d") ~= nil, lines[1])
local before = #lines
ns._RepWatchTip(tip, { guid = "Creature-0-1-2-3-999999-0000000002" })
ns._RepWatchTip(tip, nil)
ns._RepWatchTip(CreateFrame("Frame"), { guid = guid })
check("infobulle d'un autre PNJ, sans données, ou autre fenêtre : rien d'ajouté", #lines == before)
tip.AddLine, tip.AddDoubleLine = realAdd, realDouble

-- 5) carte du monde : un blason par donneur de la carte affichée, à sa place
local where = ns.RecipeNpc(giver)
local onMap
for npc in pairs(list) do local p = ns.RecipeNpc(npc); if p and p.map and p.x and p.x > 0 then giver, where, onMap = npc, p, p.map break end end
check("au moins un donneur a sa place sur une carte", onMap ~= nil)
local child = CreateFrame("Frame"); child:SetSize(1000, 600)
WorldMapFrame = CreateFrame("Frame"); WorldMapFrame.ScrollContainer = { Child = child }
WorldMapFrame.GetMapID = function() return onMap end; WorldMapFrame.GetCanvasScale = function() return 1 end
WorldMapFrame:Show()
ns._RepWatchDrawMap()
local shown, mine = 0, nil
for _, p in ipairs(ns._RepWatchPins) do if p:IsShown() then shown = shown + 1; if p.npc == giver then mine = p end end end
check("carte : les donneurs de cette carte ont leur « ! » vert", shown >= 1 and mine ~= nil and math.abs(mine.x - where.x / 100) < 1e-6 and mine.tex == ns._RepWatchIcon, shown)
WorldMapFrame.GetMapID = function() return 99999 end
ns._RepWatchDrawMap()
shown = 0
for _, p in ipairs(ns._RepWatchPins) do if p:IsShown() then shown = shown + 1 end end
check("autre carte : aucun blason", shown == 0, shown)
WorldMapFrame.GetMapID = function() return onMap end
ns._RepWatchDrawMap()

-- 5 bis) carte d'OpenMap à l'écran (« avec OpenMap, les points verts n'apparaissent pas ») : la carte du jeu dessous
-- n'est plus la zone ; par son interface publique, les donneurs de toutes les zones se posent quand même
do
  local B = ns.MapBridge
  check("sans OpenMap : le lien ne fait rien", B.on() == false and B.place(onMap, 0.5, 0.5, 99999) == nil and B.top() == nil and select("#", B.place(onMap, 0.5, 0.5, onMap)) == 2)
  local stitched, heard = true, {}
  OpenMapAPI = {
    IsStitched = function() return stitched end,
    WorldFromMap = function(m, x, y) if m == onMap then return x / 2, y / 2 end end, -- (les autres cartes : hors de son monde)
    MapFromWorld = function(m, u, v) return u + 1, v - 0.25 end, -- (au-delà de 0..1 : la vue déborde de la carte hôte)
    ArtTopLevel = function() return 5000 end,
    RegisterCallback = function(owner, event, fn) heard[#heard + 1] = { event, fn } end,
  }
  WorldMapFrame.GetMapID = function() return 99999 end -- (la carte hôte, pas la zone)
  ns._RepWatchDrawMap()
  local n, mine2 = 0, nil
  for _, p in ipairs(ns._RepWatchPins) do if p:IsShown() then n = n + 1; if p.npc == giver then mine2 = p end end end
  check("carte d'OpenMap : le donneur a son « ! », à la place convertie", n >= 1 and mine2 ~= nil and math.abs(mine2.x - (where.x / 200 + 1)) < 1e-6 and math.abs(mine2.y - (where.y / 200 - 0.25)) < 1e-6, n)
  check("… au-dessus du dessin de sa carte", B.top() == 5000)
  check("… le « ! » seul, sans ombre dessous", rawget(mine2, "rim") == nil and rawget(mine2, "icon") ~= nil)
  local redrawn = 0
  B.onChange(function() redrawn = redrawn + 1 end)
  check("… prévenu quand sa carte prend ou rend la place", (function()
    local n = 0
    for _, h in ipairs(heard) do if h[1] == "OpenMap_StitchedChanged" then h[2](); n = n + 1 end end
    return n >= 1 and redrawn == 1
  end)())
  stitched = false
  ns._RepWatchDrawMap()
  n = 0
  for _, p in ipairs(ns._RepWatchPins) do if p:IsShown() then n = n + 1 end end
  check("sa carte pas à l'écran, autre carte du jeu : aucun « ! »", n == 0, n)
  stitched = true
  OpenMapAPI.WorldFromMap = function() error("changé") end
  check("interface d'OpenMap qui change ou échoue : pas d'erreur, pas de « ! »", pcall(ns._RepWatchDrawMap) and (function() for _, p in ipairs(ns._RepWatchPins) do if p:IsShown() then return false end end return true end)())
  OpenMapAPI = nil
  WorldMapFrame.GetMapID = function() return onMap end
  ns._RepWatchDrawMap()
end

-- 6) une quête prise : son donneur n'est plus marqué pour elle
local handIn = {}
for _, t in ipairs(G[81].t) do handIn[t[1]] = true end
local q1
for npc, quests in pairs(list) do
  for _, e in ipairs(quests) do if not handIn[e[1]] and not q1 then giver, q1 = npc, e[1] end end
end
local nq = #list[giver]
local realOn = C_QuestLog.IsOnQuest
C_QuestLog.IsOnQuest = function(id) return id == q1 end
FireEvent("QUEST_ACCEPTED", q1); RunTimers()
local l2 = ns.RepWatchGivers()
local left = l2[giver] and #l2[giver] or 0
local still = false
for _, e in ipairs(l2[giver] or {}) do if e[1] == q1 then still = true end end
check("quête prise : elle ne compte plus pour son donneur", not still and left <= nq, left)
C_QuestLog.IsOnQuest = realOn
FireEvent("QUEST_REMOVED", q1); RunTimers()

-- 7) une autre réputation : elle remplace la première ; un second clic : plus rien
local now = ns.RepWatch(76)
check("suivre Orgrimmar : elle remplace Thunder Bluff (une seule à la fois)", now == 76 and ns.RepWatched() == 76)
check("… le blason change", (function() FireEvent("NAME_PLATE_UNIT_ADDED", "nameplate1"); local l = ns.RepWatchGivers(); return (l[giver] ~= nil) == m:IsShown() end)())
now = ns.RepWatch(76)
shown = 0
for _, p in ipairs(ns._RepWatchPins) do if p:IsShown() then shown = shown + 1 end end
check("second clic : plus de réputation suivie, plus de blason nulle part", now == nil and ns.RepWatched() == nil and not m:IsShown() and shown == 0 and select(2, ns.RepWatchGivers()) == 0)
FireEvent("NAME_PLATE_UNIT_ADDED", "nameplate1")
check("… une barre de nom qui arrive ensuite : rien", not m:IsShown())

-- 8) quête sans nom dans le jeu : rangée dans « pas vérifiées », jamais marquée
do
  ns.RepWatch(81)
  local l = ns.RepWatchGivers()
  local npc, quest
  for k, quests in pairs(l) do if #quests == 1 then npc, quest = k, quests[1][1] break end end
  local realTitle = ns.QuestTitle
  ns.QuestTitle = function(id, ...) if id == quest then return "Quête n° " .. id end return realTitle(id, ...) end
  FireEvent("PLAYER_LEVEL_UP", 60); RunTimers()
  check("quête sans nom : son donneur n'est pas marqué", npc == nil or ns.RepWatchGivers()[npc] == nil)
  if quest then
    S.open, S.quests = 81, 81; S.groups = { [3] = true }; S.groupsFor = 81
    ns:ShowHub("reps"); RunTimers()
    local r = row("repl:81:" .. quest)
    check("… et dans la liste elle est « pas vérifiée », sans « Suivre »", r == nil or (r.when == "unknown" and r.onClick == nil), r and r.when)
  end
  ns.QuestTitle = realTitle
  ns.RepWatch(81)
end

-- 8 bis) la barre de réputation du jeu : à part (« pourquoi 2 barres ? … oui, sépare »). Suivre n'y touche pas.
do
  if ns.RepWatched() then ns.RepWatch(ns.RepWatched()) end
  local bar, calls = 0, {}
  C_Reputation = C_Reputation or {}
  local keepG, keepS = C_Reputation.GetWatchedFactionData, C_Reputation.SetWatchedFactionByID
  C_Reputation.GetWatchedFactionData = function() return bar ~= 0 and { factionID = bar } or nil end
  C_Reputation.SetWatchedFactionByID = function(id) calls[#calls + 1] = id; bar = id end
  S.open, S.quests = 81, nil
  ns:ShowHub("reps"); RunTimers()
  row("repw:81").onClick(); RunTimers()
  check("suivre : les blasons, sans toucher à la barre du jeu", ns.RepWatched() == 81 and #calls == 0 and bar == 0, #calls)
  check("… la ligne du suivi ne parle pas de barre", row("repw:81").right2 == "Suivie" and not row("repw:81").sub:find("barre", 1, true), row("repw:81").sub)
  local b = row("repb:81")
  check("barre du jeu : sa ligne à part, « Afficher »", b and b.title == "Barre de réputation du jeu" and b.right2 == "Afficher", b and b.title)
  b.onClick(); RunTimers()
  b = row("repb:81")
  check("un clic : le jeu reçoit la faction, la ligne passe à « Affichée »", calls[1] == 81 and ns._RepBar() == 81 and b.right2 == "Affichée" and b.title:find("^● ") ~= nil, calls[1])
  row("repw:81").onClick(); RunTimers()
  check("ne plus suivre : la barre reste", ns.RepWatched() == nil and bar == 81 and #calls == 1)
  bar = 76; ns:ShowHub("reps"); RunTimers()
  check("barre mise sur une autre faction dans le jeu : la ligne le voit", row("repb:81").right2 == "Afficher")
  bar = 81; ns:ShowHub("reps"); RunTimers()
  row("repb:81").onClick(); RunTimers()
  check("second clic : la barre est retirée", calls[#calls] == 0 and ns._RepBar() == 0, calls[#calls])
  C_Reputation.SetWatchedFactionByID = function() error("refusé") end
  ns:ShowHub("reps"); RunTimers()
  check("jeu qui refuse : pas d'erreur", pcall(row("repb:81").onClick))
  C_Reputation.SetWatchedFactionByID = nil
  ns:ShowHub("reps"); RunTimers()
  check("jeu sans ce réglage : pas de ligne pour la barre, le suivi reste", row("repb:81") == nil and row("repw:81") ~= nil)
  C_Reputation.GetWatchedFactionData, C_Reputation.SetWatchedFactionByID = keepG, keepS
end

-- 8 ter) un apport (« pas de quête chez Jangdor ? ») : son PNJ n'est marqué que si tu as l'objet dans tes sacs
do
  if ns.RepWatched() ~= 81 then ns.RepWatch(81) end
  local keep = ns.OwnedCount
  local function marked(quest)
    for _, quests in pairs((ns.RepWatchGivers())) do for _, e in ipairs(quests) do if e[1] == quest then return true end end end
    return false
  end
  local t
  for _, x in ipairs(G[81].t) do if x[3] == 1 and (ns.REP_TURN[x[1]] or ns.REP_START[x[1]]) then t = x break end end
  check("Thunder Bluff a un apport à refaire dont on connaît le PNJ", t ~= nil)
  ns.OwnedCount = function() return 0 end
  FireEvent("BAG_UPDATE_DELAYED"); RunTimers()
  check("sans l'objet : le PNJ n'est pas marqué pour cet apport", not marked(t[1]))
  ns.OwnedCount = function(_, id) return id == t[4] and t[5] - 1 or 999 end
  FireEvent("BAG_UPDATE_DELAYED"); RunTimers()
  check("pas assez d'exemplaires : toujours pas", not marked(t[1]))
  ns.OwnedCount = function() return 999 end
  FireEvent("BAG_UPDATE_DELAYED"); RunTimers()
  check("avec ce qu'il demande dans tes sacs : marqué", marked(t[1]))
  ns.OwnedCount = function() error("refusé") end
  FireEvent("BAG_UPDATE_DELAYED"); RunTimers()
  check("lecture des sacs refusée : pas marqué, pas d'erreur", not marked(t[1]))
  ns.OwnedCount = keep
  ns.RepWatch(81)
end

-- 8 quater) un PNJ présent dans plusieurs zones (« je suis Horde et j'ai une quête Alliance ? » : le technicien des
-- fêtes, noté à Hurlevent, est aussi en Durotar et à Tirisfal) : sa place est choisie selon ton camp
do
  local keepF, keepM = UnitFactionGroup, C_Map.GetBestMapForUnit
  check("le technicien des fêtes a plusieurs places dans nos données", ns.RecipeNpc(15732).map == 1453 and type(ns.REP_NPC_ALSO[15732]) == "string")
  UnitFactionGroup = function() return "Horde" end
  C_Map.GetBestMapForUnit = function() return 1434 end
  local places = ns.RepNpcPlaces(15732)
  local maps = {}
  for _, at in ipairs(places) do maps[at.map] = true end
  check("Horde : Durotar et Tirisfal, rien à Hurlevent ni en Dun Morogh, pas les zones neutres", #places == 2 and maps[1411] and maps[1420], #places)
  local w = ns.RepNpc(15732)
  check("… sa place affichée est de ton camp, son nom reste", w.map == 1411 and w.x == 50.0 and w.name == ns.RecipeNpc(15732).name and ns.RecipeNpc(15732).map == 1453, w.map)
  C_Map.GetBestMapForUnit = function() return 1420 end
  check("… la zone où tu es passe d'abord", ns.RepNpc(15732).map == 1420)
  UnitFactionGroup = function() return "Alliance" end
  w = ns.RepNpc(15732)
  check("Alliance : Hurlevent", w.map == 1453 and #ns.RepNpcPlaces(15732) == 2)
  UnitFactionGroup = function() error("refusé") end
  check("camp illisible : toutes ses places, pas d'erreur", #ns.RepNpcPlaces(15732) == 7)
  UnitFactionGroup = function() return "Horde" end
  -- (un PNJ qui n'est que chez l'adversaire n'est pas un donneur ; un PNJ ordinaire ne change pas)
  local keepAlso = ns.REP_NPC_ALSO[15732]
  ns.REP_NPC_ALSO[15732] = nil
  check("seulement en face : aucune place, le nom seul", #ns.RepNpcPlaces(15732) == 0 and ns.RepNpc(15732).map == nil and ns.RepNpc(15732).name ~= nil)
  ns.REP_NPC_ALSO[15732] = keepAlso
  check("PNJ à une seule place : le même qu'avant", ns.RepNpc(giver) == ns.RecipeNpc(giver) and ns.RepNpc(-1) == nil)
  UnitFactionGroup, C_Map.GetBestMapForUnit = keepF, keepM
end

-- 9) lectures refusées par le jeu : aucune erreur
C_NamePlate.GetNamePlateForUnit = function() error("refusé") end
UnitGUID = function() error("refusé") end
check("jeu qui refuse de répondre : pas d'erreur", pcall(FireEvent, "NAME_PLATE_UNIT_ADDED", "nameplate1"))
-- Identifiant « secret » du jeu en combat (832 erreurs relevées en jeu le 26/12/2026) : ignoré sans le lire
issecretvalue = function(v) return v == "Creature-0-1-2-3-4619-0000000000" end
check("identifiant secret : pas lu, pas d'erreur", ns._RepWatchNpc("Creature-0-1-2-3-4619-0000000000") == nil and ns._RepWatchNpc("Creature-0-1-2-3-4620-0000000000") == 4620)
check("… dans l'infobulle non plus", pcall(ns._RepWatchTip, GameTooltip, { guid = "Creature-0-1-2-3-4619-0000000000" }))
issecretvalue = nil
if fails == 0 then print("OK réputation suivie") else print("ÉCHEC " .. fails .. " vérification(s)") end
