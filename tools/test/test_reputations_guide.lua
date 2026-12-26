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
  C_QuestLog.IsQuestFlaggedCompleted = function(id) return id == wool[1] or id == again[1] end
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
  check("ses quêtes : combien sont déjà faites", qr and #G[76].q == 4 * G[76].n and qr.right:find("^%d+ déjà faite") ~= nil, qr and qr.right)
  for _, r in ipairs(hub.list) do
    if r.key == "rept:76:" .. again[1] then check("une quête à refaire reste proposée", r.right:find("^%+") ~= nil, r.right) end
  end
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
  for _, r in ipairs(list) do local p = tonumber((r.right:gsub("[^%d]", ""))); if p > prev then sorted = false end prev = p end
  check("… les plus généreuses d'abord, chacune avec ses points", sorted and list[1].right:find("^%+%d") ~= nil, list[1].right)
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
  local keep = { q[4], q[8] }
  local before = tonumber(head.title:match("(%d+) quêtes"))
  check("le total ne compte que les quêtes de ton camp et de ta classe", before and before <= G[81].n and before > 100, head.title)
  q[4], q[8] = 1, 2 + 4 * 1 -- (la 1re : Alliance ; la 2e : Horde, guerriers seulement — Drakotan est chasseur)
  C_QuestLog.IsQuestFlaggedCompleted = function() return false end
  ns:ShowHub("reps"); RunTimers()
  local a, b, head2 = false, false, nil
  for _, r in ipairs(hub.list) do
    if r.key == "repl:81:" .. q[1] then a = true end
    if r.key == "repl:81:" .. q[5] then b = true end
    if r.key == "repq:81" then head2 = r end
  end
  check("quête de l'Alliance ou d'une autre classe : ni listée ni comptée", not a and not b and head2.title:find(tostring(before - 2) .. " quêtes", 1, true) ~= nil, head2.title)
  q[4], q[8] = keep[1], keep[2]
  head2.onClick(); RunTimers()
  n = 0
  for _, r in ipairs(hub.list) do if type(r.key) == "string" and r.key:find("^repl:") then n = n + 1 end end
  check("un second clic replie la liste", n == 0 and S.quests == nil)
  C_QuestLog.IsQuestFlaggedCompleted = realC
  S.open = 76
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
check("faction sans guide : aucune ligne, pas d'erreur", #rows == 0)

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
