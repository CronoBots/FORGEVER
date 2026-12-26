-- Réputations : « comment la monter » pour chaque faction, capitales comprises (26/12/2026, « pas de guide pour les
-- réputations principales ? Orgrimmar, les Pitons… » puis « oui, et pour toutes les autres réputations aussi »)
dofile("tools/test/test_drakotan.lua")
local fails = 0
local function check(label, ok, info) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and info ~= nil) and (" · " .. tostring(info)) or "")); if not ok then fails = fails + 1 end end
ns:ShowHub("home")
local hub = WFOHubFrame
local G = ns.REP_GUIDE

-- Les données : toutes les capitales, chaque valeur lisible
check("le guide existe", type(G) == "table")
for _, id in ipairs({ 76, 81, 68, 530, 72, 47, 54, 69 }) do
  local g = G[id]
  check("capitale " .. id .. " : des quêtes, des dons de tissu, son camp", g and g.city and g.n > 50 and g.t and #g.t >= 4 and (g.side == "A" or g.side == "H"), g and g.n)
end
check("Orgrimmar : Horde ; Hurlevent : Alliance", G[76].side == "H" and G[72].side == "A")
local wool = G[76].t[1]
check("Orgrimmar : d'abord 60 laines, une seule fois", wool[4] == 2592 and wool[5] == 60 and wool[3] == 0 and wool[2] > 0, wool[4])
local again
for _, t in ipairs(G[76].t) do if t[4] == 14047 and t[3] == 1 then again = t end end
check("… et l'étoffe runique à refaire", again ~= nil and again[5] == 20)
local bad = {}
for id, g in pairs(G) do
  if not ns.isStr(g.en) then bad[#bad + 1] = id .. " nom" end
  for _, z in ipairs(g.z or {}) do
    if not ns.isNum(z[1]) then
      local kind, v = tostring(z[1]):match("^(%a):(.+)$")
      if kind == "k" and not ns._REP_KIND[v] then bad[#bad + 1] = id .. " genre " .. v end
      if kind == "i" and not ns.INSTANCE_INFO[tonumber(v)] then bad[#bad + 1] = id .. " donjon " .. v end
      if not (kind == "k" or kind == "i" or kind == "c") then bad[#bad + 1] = id .. " lieu " .. tostring(z[1]) end
    end
  end
  for _, t in ipairs(g.t or {}) do
    if not (ns.isNum(t[1]) and ns.isNum(t[2]) and t[2] > 0 and ns.isNum(t[4]) and ns.isNum(t[5]) and (#t - 3) % 2 == 0) then bad[#bad + 1] = id .. " apport" end
  end
  for _, k in ipairs(g.k or {}) do
    if not (k[1] >= 4 and k[1] <= 8 and k[2] >= 1 and type(k[3]) == "table" and ns.isStr(k[3][2])) then bad[#bad + 1] = id .. " monstres" end
  end
end
check("chaque ligne du guide est lisible (lieu, apport, monstres)", #bad == 0, table.concat(bad, " ; "))
check("Grumegueules : des monstres, jusqu'à un rang", G[576] and G[576].k and G[576].k[1][1] >= 5)

-- La liste : les capitales de ton camp y sont, pas celles d'en face (Drakotan est de la Horde)
-- (le jeu d'essai répond « honoré » pour n'importe quelle faction ; le vrai ne connaît pas celles d'en face ; et il
-- n'a pas de cartes : on lui en donne)
local ALLY = { [72] = true, [47] = true, [54] = true, [69] = true }
local mockP = ns._FactionProgress
ns._FactionProgress = function(id) if ALLY[id] then return nil end return mockP(id) end
C_Map = C_Map or {}
C_Map.GetMapInfo = function(id) return { name = "Carte " .. id } end
local ids = {}
for _, f in ipairs(ns:RepCatalog()) do ids[f.id] = f end
check("les quatre capitales de la Horde sont dans la liste", ids[76] and ids[81] and ids[68] and ids[530])
check("pas celles de l'Alliance", not ids[72] and not ids[47] and not ids[54] and not ids[69])
check("les factions à intendant y sont toujours", ids[529] and ids[609])
check("filtre « recettes » : les capitales, sans récompense, n'y sont pas", (function() for _, f in ipairs(ns:RepCatalog("r")) do if f.id == 76 then return false end end return true end)())
-- (le jeu a le dernier mot : une faction d'en face que tu aurais montée se montre)
local realP = ns._FactionProgress
ns._FactionProgress = function(id) if id == 72 then return 5, "Hurlevent", 100, 6000 end return realP(id) end
check("faction d'en face jamais vue : cachée", (function() for _, f in ipairs(ns:RepCatalog()) do if f.id == 47 then return false end end return true end)())
local seen72
for _, f in ipairs(ns:RepCatalog()) do if f.id == 72 then seen72 = true end end
check("faction déjà montée : montrée quoi que dise son camp", seen72 == true)
ns._FactionProgress = realP

-- La page : Orgrimmar ouverte
local realTurn, realTitle = ns.QuestTurnIn, ns.QuestTitle
local realTurnStub = function(q) return { map = 1454, x = 63.2, y = 51.0, name = "Rashona Brisepaille" } end
ns.QuestTurnIn = realTurnStub
ns.QuestTitle = function(q) return "Don de laine" end
ns._RepsView.open, ns._RepsView.kind = 76, nil
ns:ShowHub("reps"); RunTimers()
local byKey = {}
for _, d in ipairs(hub.list) do if d.key then byKey[d.key] = d end end
local row = byKey["rep:76"]
check("Orgrimmar a sa ligne, avec par quoi elle se monte", row and row.sub:find("quêtes", 1, true) and row.sub:find("objets à apporter", 1, true), row and row.sub)
check("… sans « 0 récompense »", row and row.right2 == "", row and row.right2)
local q = byKey["repq:76"]
check("ouverte : ses quêtes, et où elles sont", q and q.title:find("%d+ quêtes donnent de la réputation") and q.sub:find("Surtout", 1, true), q and q.sub)
local t = byKey["rept:76:" .. wool[1]]
check("… le don de laine : l'objet, « × 60 », une seule fois, à qui le rendre, les points", t and t.id == 2592 and t.sub:find("× 60", 1, true) and t.sub:find("une seule fois", 1, true)
  and t.sub:find("à rendre à Rashona", 1, true) and t.right == "+" .. wool[2], t and (t.sub .. " / " .. tostring(t.right)))
check("… une étoffe tombe partout : pas de « Butin » sur une créature au hasard", t and not t.sub:find("Butin", 1, true), t and t.sub)
local ta = byKey["rept:76:" .. again[1]]
check("… l'étoffe runique, à refaire : combien de fois jusqu'à Exalté", ta and ta.sub:find("Exalté : encore %d+ fois") ~= nil, ta and ta.sub)
local went
local realGo, realNotice = ns.GoTo, ns.Notice
ns.GoTo = function(map, x, y, who) went = { map, x, y, who }; return true end
ns.Notice = function() end
t.onClick()
check("un clic : le repère là où on le rend (nos données)", went and went[1] == 1454 and went[4] == ns.RecipeNpc(ns.REP_TURN[wool[1]]).name and t.tip:find("rend", 1, true), went and went[4])
-- Déjà rendu (le jeu le sait) : plus de ligne à lui ; une seule, grise, à la fin, dit combien et lesquels
do
  local realC = C_QuestLog.IsQuestFlaggedCompleted
  C_QuestLog.IsQuestFlaggedCompleted = function(id) return id == wool[1] end
  ns:ShowHub("reps"); RunTimers()
  local d, sum, iSum, iLast
  for i, r in ipairs(hub.list) do
    if r.key == "rept:76:" .. wool[1] then d = r end
    if r.key == "reptd:76" then sum, iSum = r, i end
    if type(r.key) == "string" and r.key:find("^rept:76:") then iLast = i end
  end
  check("don déjà rendu : plus de ligne à lui", d == nil)
  check("… une ligne grise : « 1 apport déjà rendu », sans clic", sum and sum.title == "1 apport déjà rendu" and sum.onClick == nil and sum.titleColor ~= nil and sum.right == "", sum and sum.title)
  check("… rangée après ce qu'il reste à apporter", iSum and iLast and iSum > iLast, tostring(iSum) .. " / " .. tostring(iLast))
  local qr
  for _, r in ipairs(hub.list) do if r.key == "repq:76" then qr = r end end
  check("ses quêtes : combien sont déjà faites", qr and #G[76].q == 6 * G[76].n and qr.right:find("^%d+ déjà faite") ~= nil, qr and qr.right)
  local kept
  for _, r in ipairs(hub.list) do if r.key == "rept:76:" .. again[1] then kept = r end end
  check("une quête à refaire, que le jeu ne marque pas : elle reste proposée", kept and kept.right:find("^%+") ~= nil, kept and kept.right)
  -- (« j'avais déjà rendu la quête de la peau de yéti », 26/12/2026 : nos données la disent « à refaire », mais le jeu
  -- la marque faite — il ne marque jamais une quête qui se refait, donc elle ne se refait pas : rangée avec les rendues)
  C_QuestLog.IsQuestFlaggedCompleted = function(id) return id == wool[1] or id == again[1] end
  ns:ShowHub("reps"); RunTimers()
  local still, two
  for _, r in ipairs(hub.list) do
    if r.key == "rept:76:" .. again[1] then still = true end
    if r.key == "reptd:76" then two = r end
  end
  check("apport « à refaire » que le jeu marque fait : plus proposé, compté parmi les rendus", not still and two and two.title == "2 apports déjà rendus", two and two.title)
  C_QuestLog.IsQuestFlaggedCompleted = function() error("lecture impossible") end
  ns:ShowHub("reps"); RunTimers()
  local back, none = false, true
  for _, r in ipairs(hub.list) do if r.key == "rept:76:" .. wool[1] then back = true end if r.key == "reptd:76" then none = false end end
  check("lecture en échec : la ligne reste, à faire, sans résumé", back and none)
  C_QuestLog.IsQuestFlaggedCompleted = realC
  ns:ShowHub("reps"); RunTimers()
end
-- Sans le module Quêtes : le repère reste (le PNJ est dans nos données)
ns.QuestTurnIn = nil
ns:ShowHub("reps"); RunTimers()
for _, d in ipairs(hub.list) do if d.key == "rept:76:" .. wool[1] then check("sans le module Quêtes : la ligne garde son repère", d.onClick ~= nil and d.right2 ~= "") end end
-- PNJ absent de nos données : le lieu du module Quêtes ; ni l'un ni l'autre : le nom de la quête, sans clic
do
  local keep = ns.REP_TURN[wool[1]]
  ns.REP_TURN[wool[1]] = nil
  ns.QuestTurnIn = realTurnStub
  ns:ShowHub("reps"); RunTimers()
  for _, d in ipairs(hub.list) do
    if d.key == "rept:76:" .. wool[1] then
      went = nil; d.onClick()
      check("PNJ inconnu de nos données : celui du module Quêtes", d.sub:find("Rashona Brisepaille", 1, true) and went and went[2] == 63.2, d.sub)
    end
  end
  ns.QuestTurnIn = nil
  ns:ShowHub("reps"); RunTimers()
  for _, d in ipairs(hub.list) do
    if d.key == "rept:76:" .. wool[1] then check("ni l'un ni l'autre : le nom de la quête, sans clic", d.sub:find("« Don de laine »", 1, true) and d.onClick == nil and d.right2 == "", d.sub) end
  end
  ns.REP_TURN[wool[1]] = keep
end
-- « Une liste des quêtes qui permettent d'avoir de la réputation, le montant et où » (26/12/2026)
do
  local S = ns._RepsView
  S.open, S.quests = 81, nil
  ns:ShowHub("reps"); RunTimers()
  local head, n = nil, 0
  for _, r in ipairs(hub.list) do if r.key == "repq:81" then head = r end if type(r.key) == "string" and r.key:find("^repl:") then n = n + 1 end end
  check("repliée : pas de liste, la ligne dit combien il en reste", n == 0 and head and head.title:find("^► ") and head.sub:find("clic : les %d+ qu'il te reste") ~= nil and head.onClick ~= nil, head and head.sub)
  local realC = C_QuestLog.IsQuestFlaggedCompleted
  local q = G[81].q
  C_QuestLog.IsQuestFlaggedCompleted = function(id) return id == q[1] end
  head.onClick(); RunTimers()
  -- Trois groupes sous leur titre : « à prendre maintenant » ouvert, les deux autres repliés jusqu'au clic
  do
    local g, shut = {}, true
    for _, r in ipairs(hub.list) do
      local gi = type(r.key) == "string" and tonumber(r.key:match("^repg:81:(%d)$"))
      if gi then g[gi] = r end
      if rawget(r, "when") and r.when ~= "ok" then shut = false end
    end
    check("groupes : « À prendre maintenant », « Plus tard », « Pas vérifiées », chacun avec son nombre",
      g[1] and g[2] and g[3] and g[1].title == "À prendre maintenant" and g[2].title == "► Plus tard" and g[3].title == "► Pas vérifiées"
      and tonumber(g[1].right) > 5 and tonumber(g[2].right) > 0 and tonumber(g[3].right) > 0, g[1] and g[1].title)
    check("… le premier ne se replie pas, les deux autres sont repliés : aucune de leurs quêtes à l'écran", g[1].onClick == nil and g[2].onClick ~= nil and shut)
    check("… « pas vérifiées » dit pourquoi une seule fois, sur son titre", g[3].sub:find("l'addon n'y envoie pas", 1, true) ~= nil, g[3].sub)
    g[2].onClick(); RunTimers()
    local later, other = 0, 0
    for _, r in ipairs(hub.list) do
      if rawget(r, "when") == "level" or rawget(r, "when") == "before" then later = later + 1 elseif rawget(r, "when") == "unknown" then other = other + 1 end
    end
    check("… un clic sur « Plus tard » : ses quêtes, pas celles de l'autre groupe", later == tonumber(g[2].right) and other == 0, later)
    for _, r in ipairs(hub.list) do if r.key == "repg:81:3" then r.onClick() end end
    RunTimers()
  end
  -- (une quête rangée dans « les quêtes de Druide » : pas pour Drakotan, chasseur)
  do
    local q81 = G[81].q
    local n0 = 0
    for _, r in ipairs(hub.list) do if rawget(r, "when") then n0 = n0 + 1 end end
    local i0
    for i = 1, #q81, 6 do
      for _, r in ipairs(hub.list) do if r.key == "repl:81:" .. q81[i] and r.when == "ok" then i0 = i end end
      if i0 then break end
    end
    local keepP = q81[i0 + 2]
    q81[i0 + 2] = "c:DRUID"
    ns:ShowHub("reps"); RunTimers()
    local still = false
    for _, r in ipairs(hub.list) do if r.key == "repl:81:" .. q81[i0] then still = true end end
    q81[i0 + 2] = "c:HUNTER"
    ns:ShowHub("reps"); RunTimers()
    local back = false
    for _, r in ipairs(hub.list) do if r.key == "repl:81:" .. q81[i0] then back = true end end
    q81[i0 + 2] = keepP
    ns:ShowHub("reps"); RunTimers()
    check("quête d'une autre classe (rangée « quêtes de Druide ») : pas listée ; de la tienne : listée", not still and back)
  end
  local list, hand, seen = {}, {}, {}
  for _, t in ipairs(G[81].t) do hand[t[1]] = true end
  for _, r in ipairs(hub.list) do
    if r.key == "repq:81" then head = r end
    local id = type(r.key) == "string" and tonumber(r.key:match("^repl:81:(%d+)$"))
    if id then list[#list + 1] = r; seen[id] = r end
  end
  check("ouverte : la liste, « ▼ », « replier »", #list > 20 and head.title:find("^▼ ") and head.sub:find("replier", 1, true) ~= nil, #list)
  check("… sans celle déjà faite, ni les apports (ils ont leurs lignes)", seen[q[1]] == nil and (function() for id in pairs(seen) do if hand[id] then return false end end return true end)())
  local sorted, prev = true, math.huge
  local group, nOk, nWait, clickWait = 1, 0, 0, false
  local ORDER = { ok = 1, level = 2, before = 2, unknown = 3 }
  for _, r in ipairs(list) do
    local p = tonumber((r.right:gsub("[^%d]", "")))
    if ORDER[r.when] < group then sorted = false end
    if ORDER[r.when] > group then group, prev = ORDER[r.when], math.huge end
    if r.when == "ok" then nOk = nOk + 1; if p > prev then sorted = false end; prev = p
    else nWait = nWait + 1; if r.onClick or r.right2 ~= "" or not r.titleColor then clickWait = true end end
  end
  check("… ce qui se prend maintenant d'abord, les plus généreuses en tête, chacune avec ses points", sorted and nOk > 5 and list[1].when == "ok" and list[1].right:find("^%+%d") ~= nil, list[1].right)
  check("… ce qui n'est pas encore pour toi ou pas vérifié : en gris, sans « Suivre », avec la raison", nWait > 0 and not clickWait, nWait)
  check("… la ligne des quêtes dit combien se prennent maintenant", head.sub:find(nOk .. " à prendre maintenant", 1, true) ~= nil, head.sub)
  for _, r in ipairs(list) do
    if r.when == "level" then check("niveau : « à partir du niveau »", r.sub:find("à partir du niveau %d+") ~= nil, r.sub) break end
  end
  for _, r in ipairs(list) do
    if r.when == "before" then check("quête d'avant : « d'abord »", r.sub:find("d'abord", 1, true) ~= nil, r.sub) break end
  end
  for _, r in ipairs(list) do
    if r.when == "unknown" then check("pas vérifiée : grise, sans clic, sous le titre « Pas vérifiées »", r.onClick == nil and r.right2 == "" and r.indent == 72, r.sub) break end
  end
  -- Le verdict, source par source
  do
    local W, L = ns._RepQuestWhen, ns._QuestLib
    check("module Quêtes là : ses conditions servent", L ~= nil and L.available ~= nil)
    check("inconnue des deux sources : « unknown »", W(99999901, -1, 0) == "unknown")
    local lvl = { W(99999902, 61, 0) }
    check("Classic, niveau trop bas : « level » et le niveau", lvl[1] == "level" and lvl[2] == 61, tostring(lvl[1]))
    local bef = { W(99999903, 10, 99999904) }
    check("Classic, quête d'avant pas rendue : « before » et laquelle", bef[1] == "before" and bef[2] == 99999904, tostring(bef[1]))
    local realC2 = C_QuestLog.IsQuestFlaggedCompleted
    C_QuestLog.IsQuestFlaggedCompleted = function(id) return id == 99999904 end
    check("… rendue : « ok »", W(99999903, 10, 99999904) == "ok")
    C_QuestLog.IsQuestFlaggedCompleted = realC2
    check("Classic, sans condition : « ok »", W(99999905, 1, 0) == "ok")
    local realOn2 = C_QuestLog.IsOnQuest
    C_QuestLog.IsOnQuest = function(id) return id == 99999906 end
    check("déjà dans ton journal : « ok » sans rien demander", W(99999906, -1, 0) == "ok")
    check("quête d'avant à avoir dans le journal (négative)", W(99999907, 1, -99999906) == "ok" and W(99999907, 1, -99999908) == "before")
    C_QuestLog.IsOnQuest = realOn2
    -- (une quête que le module Quêtes connaît : c'est lui qui tranche, avant nos données de Classic)
    local known
    for _, r in ipairs(list) do if r.when == "ok" then known = tonumber(r.key:match("(%d+)$")) break end end
    local realA, realW = L.available, L.whyNot
    L.available = function() return false end
    L.whyNot = function() return "never" end
    local v = W(known, 1, 0)
    L.available, L.whyNot = realA, realW
    check("module Quêtes : « jamais pour toi » l'emporte sur Classic (ou la quête lui est inconnue)", v == "never" or v == "ok", v)
  end
  local withGiver
  for _, r in ipairs(list) do if r.onClick then withGiver = r break end end
  check("… qui la donne et où, avec un repère", withGiver and withGiver.sub:find("donnée par ", 1, true) and withGiver.right2 ~= "", withGiver and withGiver.sub)
  local went
  local realGo, realNotice = ns.GoTo, ns.Notice
  ns.GoTo = function(map, x, y, who) went = { map, x, y, who }; return true end
  ns.Notice = function() end
  withGiver.onClick()
  check("un clic : le repère sur celui qui la donne", went and ns.isNum(went[1]) and went[2] > 0 and withGiver.sub:find(went[4], 1, true) ~= nil, went and went[4])
  ns.GoTo, ns.Notice = realGo, realNotice
  -- (les quêtes de l'autre camp ou d'une autre classe ne sont ni listées ni comptées)
  local i1, i2
  for i = 1, #q, 6 do if seen[q[i]] and seen[q[i]].when == "ok" then if not i1 then i1 = i elseif not i2 then i2 = i end end end
  local keep = { q[i1 + 3], q[i2 + 3] }
  local before = tonumber(head.title:match("(%d+) quêtes"))
  check("le total ne compte que les quêtes de ton camp et de ta classe", before and before <= G[81].n and before > 100, head.title)
  q[i1 + 3], q[i2 + 3] = 1, 2 + 4 * 1 -- (la 1re : Alliance ; la 2e : Horde, guerriers seulement — Drakotan est chasseur)
  C_QuestLog.IsQuestFlaggedCompleted = function() return false end
  ns:ShowHub("reps"); RunTimers()
  local a, b, head2 = false, false, nil
  for _, r in ipairs(hub.list) do
    if r.key == "repl:81:" .. q[i1] then a = true end
    if r.key == "repl:81:" .. q[i2] then b = true end
    if r.key == "repq:81" then head2 = r end
  end
  check("quête de l'Alliance ou d'une autre classe : ni listée ni comptée", not a and not b and head2.title:find(tostring(before - 2) .. " quêtes", 1, true) ~= nil, head2.title)
  q[i1 + 3], q[i2 + 3] = keep[1], keep[2]
  head2.onClick(); RunTimers()
  n = 0
  for _, r in ipairs(hub.list) do if type(r.key) == "string" and r.key:find("^repl:") then n = n + 1 end end
  check("un second clic replie la liste", n == 0 and S.quests == nil)
  C_QuestLog.IsQuestFlaggedCompleted = realC
  S.open = 76
  ns:ShowHub("reps"); RunTimers()
end
-- « Sélectionner une quête de réputation pour la suivre et montrer la direction, afin de la lancer / valider » (26/12/2026)
do
  local S = ns._RepsView
  local realC, realOn, realReady, realGo, realNotice, realClear = C_QuestLog.IsQuestFlaggedCompleted, C_QuestLog.IsOnQuest, C_QuestLog.ReadyForTurnIn, ns.GoTo, ns.Notice, C_Map.ClearUserWaypoint
  local state, went, said, cleared = {}, nil, nil, 0
  C_QuestLog.IsQuestFlaggedCompleted = function(id) return state[id] == "done" end
  C_QuestLog.IsOnQuest = function(id) return state[id] == "do" or state[id] == "turn" end
  C_QuestLog.ReadyForTurnIn = function(id) return state[id] == "turn" end
  ns.GoTo = function(map, x, y, who) went = { map, x, y, who }; return true end
  ns.Notice = function(m) said = m end
  C_Map.ClearUserWaypoint = function() cleared = cleared + 1 end
  S.open, S.quests = 81, 81
  ns:ShowHub("reps"); RunTimers()
  -- une quête dont on connaît le donneur et celui qui la reprend
  local pick
  local q = G[81].q
  for i = 1, #q, 6 do
    local a, b = ns.REP_START[q[i]], ns.REP_TURN[q[i]]
    local wa, wb = a and ns.RecipeNpc(a), b and ns.RecipeNpc(b)
    if wa and wb and wa.x and wb.x and a ~= b and ns._RepQuestWhen(q[i], q[i + 4], q[i + 5]) == "ok" then pick = q[i] break end
  end
  check("une quête d'essai avec donneur et repreneur connus", pick ~= nil)
  local function row() for _, r in ipairs(hub.list) do if r.key == "repl:81:" .. pick then return r end end end
  local giver, taker = ns.RecipeNpc(ns.REP_START[pick]), ns.RecipeNpc(ns.REP_TURN[pick])
  local r = row()
  check("pas suivie : « Suivre », un clic possible", r and r.right2 == "Suivre" and not r.followed and r.onClick ~= nil, r and r.right2)
  r.onClick(); RunTimers()
  r = row()
  check("suivie : le repère sur celui qui la donne", went and went[4] == giver.name and went[2] == giver.x and ns.RepFollowed() == pick, went and went[4])
  check("… marquée « Suivie », en tête de liste, et dite à l'écran", r.followed and r.right2 == "Suivie" and r.title:find("^● ") and said:find("suivie", 1, true) ~= nil
    and (function() for _, x in ipairs(hub.list) do if type(x.key) == "string" and x.key:find("^repl:81:") then return x.key == r.key end end end)(), said)
  check("… retenue pour ce personnage", ns.db.repFollow[ns.charKey].q == pick and ns.db.repFollow[ns.charKey].f == 81)
  -- prise : en cours, notre repère est retiré (le journal montre les objectifs)
  state[pick] = "do"; went = nil; said = nil
  FireEvent("QUEST_ACCEPTED", pick); RunTimers()
  r = row()
  local c1 = cleared
  check("prise : notre repère retiré, la ligne dit « en cours », rien à l'écran", c1 >= 1 and ns.db.repFollow[ns.charKey].way == nil and went == nil and said == nil and r.sub:find("dans ton journal, en cours", 1, true) ~= nil, r.sub)
  FireEvent("QUEST_LOG_UPDATE"); RunTimers()
  check("… une mise à jour sans changement ne touche à rien", cleared == c1 and went == nil, cleared .. " / " .. c1)
  -- objectifs remplis : le repère sur celui qui la reprend
  state[pick] = "turn"
  FireEvent("QUEST_LOG_UPDATE"); RunTimers()
  r = row()
  check("objectifs remplis : le repère sur celui qui la reprend", went and went[4] == taker.name and went[2] == taker.x and r.sub:find("à rendre à " .. taker.name, 1, true) ~= nil, r.sub)
  -- à l'entrée en jeu : le repère est reposé
  went = nil
  FireEvent("PLAYER_ENTERING_WORLD"); RunTimers()
  check("à l'entrée en jeu : le repère est reposé", went and went[4] == taker.name)
  -- rendue : plus suivie, repère retiré
  state[pick] = "done"
  local c2 = cleared
  FireEvent("QUEST_TURNED_IN", pick); RunTimers()
  check("rendue : plus suivie, repère retiré, la ligne part", ns.RepFollowed() == nil and cleared > c2 and row() == nil, cleared .. " / " .. c2)
  -- un second clic arrête de suivre ; une seule quête à la fois
  local a, b
  for _, x in ipairs(hub.list) do if type(x.key) == "string" and x.key:find("^repl:81:") and x.onClick then if not a then a = x elseif not b then b = x end end end
  a.onClick(); RunTimers()
  local qa = ns.RepFollowed()
  for _, x in ipairs(hub.list) do if x.key == b.key then x.onClick() break end end
  RunTimers()
  check("une seule à la fois : la nouvelle remplace l'ancienne", ns.RepFollowed() ~= nil and ns.RepFollowed() ~= qa)
  local n = 0
  for _, x in ipairs(hub.list) do if x.followed then n = n + 1 end end
  check("… une seule ligne marquée", n == 1, n)
  for _, x in ipairs(hub.list) do if x.followed then x.onClick() break end end
  RunTimers()
  check("clic sur la suivie : plus rien de suivi, dit à l'écran", ns.RepFollowed() == nil and said:find("ne suis plus", 1, true) ~= nil, said)
  FireEvent("QUEST_LOG_UPDATE"); RunTimers()
  -- lecture du journal en échec : pas d'erreur, la quête reste « à prendre »
  C_QuestLog.IsOnQuest = function() error("lecture impossible") end
  check("journal illisible : « à prendre », sans erreur", ns._RepQuestStep(q[7]) == "take")
  C_QuestLog.IsQuestFlaggedCompleted, C_QuestLog.IsOnQuest, C_QuestLog.ReadyForTurnIn, ns.GoTo, ns.Notice, C_Map.ClearUserWaypoint = realC, realOn, realReady, realGo, realNotice, realClear
  S.open, S.quests = 76, nil
  ns:ShowHub("reps"); RunTimers()
end
-- « Ce qu'il en faudrait pour être réputation maximum si quête répétable » (26/12/2026)
do
  check("jusqu'à Exalté : la fin du rang, puis les rangs entiers", ns._RepToExalted(7, 437, 21000) == 20563 and ns._RepToExalted(6, 0, 12000) == 33000
    and ns._RepToExalted(8, 0, 1000) == nil and ns._RepToExalted(nil) == nil)
  local rows = {}
  ns._RepGuideRows(rows, { id = 81 }, 7, 437, 21000)
  local cloth, hide
  for _, r in ipairs(rows) do if r.key == "rept:81:7825" then cloth = r elseif r.key == "rept:81:7738" then hide = r end end
  check("étoffe runique à refaire : 412 fois, soit 8 240", cloth and cloth.sub:find("Exalté : encore 412 fois, soit 8 240", 1, true) ~= nil, cloth and cloth.sub)
  check("peau de yéti (une par fois) : 206 fois, sans « soit »", hide and hide.sub:find("Exalté : encore 206 fois", 1, true) ~= nil and not hide.sub:find("soit", 1, true), hide and hide.sub)
  for _, r in ipairs(rows) do if r.key == "rept:81:7820" then check("un don « une seule fois » : pas de compte", not r.sub:find("Exalté", 1, true), r.sub) end end
  check("… « encore n fois » remplace « à refaire autant que tu veux »", cloth and not cloth.sub:find("autant que tu veux", 1, true))
  -- Le prix à l'hôtel des ventes (« combien d'or pour monter exalté, en sachant qu'on les rend par pack »)
  local realP, realO = ns.AHPrice, ns.OwnedCount
  check("sans prix connu : pas de coût", cloth and not cloth.sub:find("hôtel des ventes", 1, true), cloth and cloth.sub)
  ns.AHPrice = function(_, id) return id == 14047 and 1500 or nil end
  ns.OwnedCount = function() return 0 end
  rows = {}
  ns._RepGuideRows(rows, { id = 81 }, 7, 437, 21000)
  for _, r in ipairs(rows) do if r.key == "rept:81:7825" then cloth = r elseif r.key == "rept:81:7738" then hide = r end end
  check("étoffe runique à 15 pa : 8 240 × 15 pa = 1 236 po", cloth and cloth.sub:find("environ " .. ns.MoneyShort(8240 * 1500) .. " à l'hôtel des ventes", 1, true) ~= nil, cloth and cloth.sub)
  check("peau de yéti sans prix : pas de coût", hide and not hide.sub:find("hôtel des ventes", 1, true))
  ns.OwnedCount = function(_, id) return id == 14047 and 240 or 0 end
  rows = {}
  ns._RepGuideRows(rows, { id = 81 }, 7, 437, 21000)
  for _, r in ipairs(rows) do if r.key == "rept:81:7825" then cloth = r end end
  check("… moins ce que tu as déjà", cloth and cloth.sub:find("environ " .. ns.MoneyShort(8000 * 1500), 1, true) ~= nil and cloth.sub:find("(tu en as 240)", 1, true) ~= nil, cloth and cloth.sub)
  ns.OwnedCount = function() return 99999 end
  rows = {}
  ns._RepGuideRows(rows, { id = 81 }, 7, 437, 21000)
  for _, r in ipairs(rows) do if r.key == "rept:81:7825" then cloth = r end end
  check("… tout en stock : « tu as déjà tout »", cloth and cloth.sub:find("tu as déjà tout", 1, true) ~= nil, cloth and cloth.sub)
  ns.AHPrice = function() error("lecture impossible") end
  rows = {}
  ns._RepGuideRows(rows, { id = 81 }, 7, 437, 21000)
  for _, r in ipairs(rows) do if r.key == "rept:81:7825" then check("prix illisible : la ligne reste, sans coût", r.sub:find("encore 412 fois", 1, true) and not r.sub:find("hôtel", 1, true), r.sub) end end
  ns.AHPrice, ns.OwnedCount = realP, realO
  rows = {}
  ns._RepGuideRows(rows, { id = 81 }, 8, 0, 1000)
  for _, r in ipairs(rows) do if r.key == "rept:81:7825" then check("déjà Exalté : plus de compte", not r.sub:find("encore", 1, true), r.sub) end end
  rows = {}
  ns._RepGuideRows(rows, { id = 81 }, nil)
  for _, r in ipairs(rows) do if r.key == "rept:81:7825" then check("rang inconnu : pas de compte, pas d'erreur", not r.sub:find("encore", 1, true)) end end
end
-- « Peau de yéti ? Où et comment ? » (26/12/2026) : d'où vient l'objet, à qui le rendre, et le bon repère
do
  ns._RepsView.open = 81
  ns:ShowHub("reps"); RunTimers()
  local y
  for _, d in ipairs(hub.list) do if d.key == "rept:81:7738" then y = d end end
  check("peau de yéti : son butin et à qui la rendre", y and y.sub:find("Butin", 1, true) and y.sub:find("à rendre à Jangdor", 1, true) and y.right2 ~= "", y and y.sub)
  went = nil; y.onClick()
  local turn = ns.RecipeNpc(ns.REP_TURN[7738])
  check("… pas dans tes sacs : le repère là où la trouver", went and y.tip:find("trouver", 1, true) and went[4] ~= turn.name, went and went[4])
  local realCount = ns.OwnedCount
  ns.OwnedCount = function(_, id) return id == 18972 and 1 or 0 end
  ns:ShowHub("reps"); RunTimers()
  for _, d in ipairs(hub.list) do if d.key == "rept:81:7738" then y = d end end
  went = nil; y.onClick()
  check("… dans tes sacs : le repère là où la rendre", went and y.tip:find("rend", 1, true) and went[4] == turn.name and went[2] == turn.x, went and went[4])
  ns.OwnedCount = realCount
  ns._RepsView.open = 76
end
ns.GoTo, ns.Notice = realGo, realNotice
ns.QuestTurnIn, ns.QuestTitle = realTurn, realTitle

-- Monstres : jusqu'à quel rang, et « plus pour toi » une fois ce rang passé
local rows = {}
ns._RepGuideRows(rows, { id = 576 }, 4)
local kill
for _, d in ipairs(rows) do if d.key and d.key:find("^repk:576:") then kill = kill or d end end
check("Grumegueules : les monstres, « jusqu'à … »", kill and kill.sub:find("jusqu'à", 1, true) and kill.right:find("jusqu'à", 1, true), kill and kill.sub)
rows = {}
ns._RepGuideRows(rows, { id = 576 }, 8)
kill = nil
for _, d in ipairs(rows) do if d.key and d.key:find("^repk:576:") then kill = kill or d end end
check("… exalté : « plus pour toi »", kill and kill.right == "plus pour toi", kill and kill.right)
rows = {}
ns._RepGuideRows(rows, { id = 999999 }, 4)
check("faction sans guide : seulement la ligne pour la suivre, pas d'erreur", #rows == 1 and rows[1].key == "repw:999999", #rows)

-- Lieux : carte, donjon, classe, genre
check("lieu : une carte donne son nom", ns._RepPlace(1411) == "Carte 1411", ns._RepPlace(1411))
check("lieu : un donjon", ns.isStr(ns._RepPlace("i:3456")))
check("lieu : un genre", ns._RepPlace("k:Crafting") == "l'artisanat")
check("lieu inconnu : rien", ns._RepPlace("k:Inconnu") == nil and ns._RepPlace("x") == nil)

-- Une faction à intendant garde ses intendants et gagne son guide
ns._RepsView.open = 529
ns:ShowHub("reps"); RunTimers()
local hasGuide, hasVendor
for _, d in ipairs(hub.list) do
  if d.key == "repq:529" then hasGuide = true end
  if d.right == "Repère" and not d.key then hasVendor = true end
end
check("Aube d'argent : le guide et les intendants", hasGuide and hasVendor)
ns._RepsView.open = nil

if fails > 0 then print("ÉCHEC " .. fails .. " vérification(s)") os.exit(1) else print("OK guide des réputations") end
