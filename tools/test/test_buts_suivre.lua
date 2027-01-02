-- Tout ce qui s'obtient se suit, au choix du joueur (01/01/2027, « on peut suivre tout ce que l'on veut dans l'addon ?
-- Décider si on le veut ou pas » et « pour les donjons et raids, il ne faut pas oublier d'indiquer qu'il faut monter un
-- groupe ») : les nouvelles sortes d'objectifs avec les vraies données, l'étape de groupe, et les boutons des pages.
dofile("tools/test/test_drakotan.lua")
local ns = FORGEVER_NS
local fails = 0
local function check(label, ok, why) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why ~= nil) and (" · " .. tostring(why)) or "")); if not ok then fails = fails + 1 end end
local G = ns.Goals
ns:SetConfort("goals", true)
ns.Notice = function() end
local GROUP, RAID, KIND = 0, false, "none"
GetNumGroupMembers = function() return GROUP end
IsInRaid = function() return RAID end
IsInGroup = function() return GROUP > 0 end
IsInInstance = function() return KIND ~= "none", KIND end
local INSIDE
ns.InstanceByMap = function() return INSIDE end
local function steps(kind, id, g) g = g or { kind = kind, id = id }; local o = G.kinds[kind](g); o.now = o.now or G.pick(o.steps, g); return o end
local function texts(o) local t = {}; for _, s in ipairs(o.steps) do t[#t + 1] = (s.done and "[x] " or "") .. tostring(s.text) .. (s.need and (" " .. tostring(s.cur) .. "/" .. s.need) or "") end return table.concat(t, " | ") end

---------------------------------------------------------------------------
-- 1) Le groupe
---------------------------------------------------------------------------
local LVL = UnitLevel("player")
check("le personnage du test est au niveau 60", LVL == 60, LVL)
local s = G.group(2057)
check("donjon, seul : « Forme un groupe » 1/5, niveaux dits", s.text == "Forme un groupe" and s.cur == 1 and s.need == 5 and not s.done and s.where == "Niveaux 58 à 60 conseillés", s.text)
check("… un clic lance la recherche de groupe du jeu", type(s.act) == "function" and s.actText ~= nil)
local asked
do local real = ns.SearchGroupFor; ns.SearchGroupFor = function(z) asked = z end; s.act(); ns.SearchGroupFor = real end
check("… pour ce donjon", asked == 2057, asked)
GROUP = 3; check("à trois : 3/5, pas fini", G.group(2057).cur == 3 and not G.group(2057).done)
GROUP = 5; s = G.group(2057); check("à cinq : fait, plus rien à chercher", s.done == true and s.act == nil)
check("raid à 40 : cinq joueurs ne suffisent pas", not G.group(2159).done and G.group(2159).text == "Rejoins ou forme un raid" and G.group(2159).need == 40)
GROUP, RAID = 27, true; check("dans un raid, même à 27 sur 40 : fait", G.group(2159).done == true)
KIND = "pvp"; check("le raid d'un champ de bataille ne compte pas", not G.group(2159).done and G.group(2159).cur == 1)
GROUP, RAID, KIND = 0, false, "none"
check("Pic Rochenoire supérieur : un groupe de raid de 10", G.group(9015832).text == "Forme un groupe de raid" and G.group(9015832).need == 10)
INSIDE = 2057; check("déjà dans l'instance : fait", G.group(2057).done == true); INSIDE = nil
s = G.group(1581); check("donjon bien en dessous de ton niveau : un conseil qui n'arrête pas", s.quiet == true and s.text == "Groupe conseillé")

---------------------------------------------------------------------------
-- 2) Un donjon, un raid
---------------------------------------------------------------------------
local bad
for zid in pairs(ns.INSTANCE_INFO) do
  local ok, o = pcall(steps, "inst", zid)
  if not ok then bad = zid .. " : " .. tostring(o)
  else
    local group, go
    for i, x in ipairs(o.steps) do
      if x.group then group = i elseif x.at and x.text:find("^Va à") then go = i end
      if not (ns.isStr(x.text) and x.text ~= "") then bad = zid .. " : texte vide" end
    end
    if not (group and go and group < go) then bad = zid .. " : " .. texts(o) end
  end
end
check("chaque donjon et chaque raid : du monde, puis l'entrée avec son lieu", bad == nil, bad)
check("suivre Scholomance", G.follow("inst", 2057) == true and G.has("inst", 2057))
local g; for _, x in ipairs(G.list()) do if x.kind == "inst" then g = x end end
local o = G.steps(g)
check("la clé d'abord, mais la flèche mène quand même à l'entrée", o.steps[1].text:find("^Obtiens la clé") ~= nil and o.at ~= nil and o.at.map == 1422, texts(o))
local need = o.steps[#o.steps].need
check("les boss sont comptés", o.steps[#o.steps].text == "Boss vaincus" and o.steps[#o.steps].cur == 0 and need > 5, texts(o))
-- Un boss tombe : compté, et retenu après la sortie
local real, DEAD = ns._DungeonKilled, {}
ns._DungeonKilled = function(n) return DEAD[n] == true end
DEAD[10503] = true -- (Jandice Barov)
G.refresh(); o = G.steps(g)
check("un boss vaincu : 1", o.steps[#o.steps].cur == 1, texts(o))
DEAD = {}
G.refresh(); o = G.steps(g)
check("sorti du donjon : toujours retenu", o.steps[#o.steps].cur == 1, texts(o))
local named
for _, x in ipairs(G.allSteps(o)) do if x.boss and x.done then named = x.text end end
check("sur la page : ce boss est coché", named ~= nil and named:find("^Vaincs ") ~= nil, named)
DEAD[1853] = true -- (Sombre Maître Gandling, le dernier)
G.refresh()
check("dernier boss vaincu : objectif atteint", G.steps(g).done == true and g.done ~= nil, texts(G.steps(g)))
ns._DungeonKilled = real
G.remove("inst", 2057)
o = steps("inst", 2159)
check("raid sans l'accès : l'accès d'abord, compté", o.steps[1].text:find("^Obtiens l'accès : Amulette drakefeu") ~= nil and o.steps[1].need == 14 and type(o.steps[1].act) == "function", texts(o))

---------------------------------------------------------------------------
-- 3) Quête et pièce qui se font dans un donjon
---------------------------------------------------------------------------
check("une quête connaît son donjon, et son aile", G.questZone(1098) == 209 and G.questZone(7463) == 9025572 and G.questZone(1) == nil)
local ON = { [4903] = true }
local isOn, objs, near = C_QuestLog.IsOnQuest, C_QuestLog.GetQuestObjectives, ns.QuestObjectiveSpot
local done4903 = C_QuestLog.IsComplete
C_QuestLog.IsOnQuest = function(q) return ON[q] == true end
C_QuestLog.IsComplete = function() return false end
C_QuestLog.GetQuestObjectives = function() return { { text = "Généralissime Omokk tué : 0/1", type = "monster", finished = false, numRequired = 1, numFulfilled = 0 } } end
ns.QuestObjectiveSpot = function() return nil end
local q = G.questSteps(4903)
check("quête de donjon du journal : du monde, puis l'objectif avec l'entrée pour lieu", q[1].group == 9015831 and q[2].at ~= nil and q[2].at.map == 1427 and q[2].where:find("Pic Rochenoire", 1, true) ~= nil, q[1].text)
ns.QuestObjectiveSpot = function() return { map = 1428, x = 50, y = 50, text = "Généralissime Omokk tué : 0/1" } end
q = G.questSteps(4903)
check("objectif dehors : pas de groupe demandé", q[1].group == nil and q[1].at.map == 1428, q[1].text)
-- L'accès suit la même quête
ns.QuestObjectiveSpot = function() return nil end
o = steps("att", "ony")
check("accès d'Onyxia, quête en cours : du monde d'abord", o.steps[1].group == 9015831 and o.title:find("0/14", 1, true) ~= nil, texts(o))
C_QuestLog.IsOnQuest, C_QuestLog.GetQuestObjectives, ns.QuestObjectiveSpot, C_QuestLog.IsComplete = isOn, objs, near, done4903

---------------------------------------------------------------------------
-- 4) Accès, montures et mascottes, rang, livres, rares
---------------------------------------------------------------------------
bad = nil
for _, a in ipairs(ns.ATTUNEMENTS) do
  local ok, r = pcall(steps, "att", a.key)
  if not ok then bad = a.key .. " : " .. tostring(r) elseif #r.steps == 0 or not r.done and not r.now then bad = a.key .. " : " .. texts(r) end
end
check("chaque accès a des étapes et une étape en cours", bad == nil, bad)
check("… le set de donjon aussi", #steps("att", "set05").steps > 0)
o = steps("att", "dm")
check("clé en croissant : groupe, entrée, objet", #o.steps == 3 and o.steps[1].group == 9025571 and o.steps[2].at.map == 1444 and o.steps[3].item == 18249, texts(o))
local rec = ns:MyChars()[ns.charKey]
if rec then
  local was = rec.attManual; rec.attManual = { dm = true }
  check("accès coché à la main : rien à suivre", steps("att", "dm").done == true); rec.attManual = was
end
bad = nil
local seen = 0
for _, k in ipairs({ "m", "p" }) do
  for id in pairs(k == "m" and ns.COLLECTION_MOUNTS or ns.COLLECTION_PETS) do
    seen = seen + 1
    local ok, r = pcall(steps, "coll", k .. id)
    if not ok then bad = k .. id .. " : " .. tostring(r) elseif #r.steps == 0 or r.title == "?" then bad = k .. id .. " : " .. texts(r) end
  end
end
check("chaque monture et mascotte (" .. seen .. ") a son nom et ses étapes", bad == nil and seen > 100, bad)
o = nil
for id in pairs(ns.COLLECTION_MOUNTS) do local r = steps("coll", "m" .. id); if texts(r):find("Vaillefendre", 1, true) or texts(r):find("Rivendare", 1, true) then o = r end end
check("monture de Stratholme : du monde, l'entrée, le boss", o ~= nil and o.steps[1].group == 2017 and o.steps[2].at ~= nil and o.steps[2].at.map == 1423, o and texts(o))
ns.PvPRankState = function() return { rank = 3, cur = 400, max = 1000, left = 600, room = 200 } end
ns.PvPRankNeeds = function(left) return { { key = "w", win = true, pts = 60, games = math.ceil(left / 60) } } end
local rankWas = ns.PvPRank; ns.PvPRank = function() return 3 end
check("rang suivant", G.nextRank() == 4)
o = steps("rank", 4)
check("rang PvP : points, victoires, plafond", o.steps[1].cur == 400 and o.steps[1].need == 1000 and o.steps[2].text:find("10 victoires", 1, true) ~= nil and o.steps[3].text:find("200", 1, true) ~= nil, texts(o))
ns.PvPRank = function() return 4 end; check("rang atteint", steps("rank", 4).done == true); ns.PvPRank = rankWas
o = steps("books", "all")
check("livres : trois à l'écran, tous sur la page, avec leur lieu", o.steps[1].at ~= nil and #o.steps == 4 and #o.all >= 38, texts(o))
local r = ns.RareList()[1]
g = { kind = "rare", id = r.id, t = time() }
o = steps("rare", r.id, g)
check("rare : où le chercher", o.steps[#o.steps].at ~= nil and not o.done, texts(o))
local kills = ns.RareKills
ns.RareKills = function() return { n = 1, t = g.t - 50 } end; check("… tué avant de le suivre : reste à faire", not steps("rare", r.id, g).done)
ns.RareKills = function() return { n = 2, t = g.t + 50 } end; check("… tué depuis : atteint", steps("rare", r.id, g).done == true)
ns.RareKills = kills

---------------------------------------------------------------------------
-- 5) Les boutons des pages
---------------------------------------------------------------------------
local H = ns.HubEnv
ns:ShowHub("gear")
local hub = H.hub
local function button(label)
  for _, b in ipairs(hub.toolButtons) do if b:IsShown() and b.text:GetText() == label then return b end end
end
local FOLLOW, STOP = G.toggleLabel("x", "x"), "Ne plus suivre"
ns._OpenInstance(1584, "boss")
local b = button(FOLLOW)
check("page d'un donjon : « Suivre comme une quête »", b ~= nil)
if b then b:GetScript("OnClick")(b) end
check("… un clic le suit", G.has("inst", 1584))
b = button(STOP); check("… puis « Ne plus suivre »", b ~= nil)
if b then b:GetScript("OnClick")(b) end
check("… qui l'arrête", not G.has("inst", 1584))
ns:ShowHub("books"); check("page des livres", button(FOLLOW) ~= nil)
ns:ShowHub("pvp"); check("page PvP : dit ce qu'elle suit", button("Suivre le prochain rang") ~= nil)
local ROWS = {}
do local rr = ns._FollowRow; ns._FollowRow = function(list, kind, id, ...) local ok = rr(list, kind, id, ...); if ok then ROWS[kind] = { row = list[#list], id = id } end return ok end end
ns._OpenAccess("dm"); b = button(FOLLOW); check("page des accès", b ~= nil)
if b then b:GetScript("OnClick")(b); check("… un clic suit l'accès", G.has("att", "dm")) end
ns._CollectionView.kind = "m"
for _, m in ipairs(ns.CollectionList("m")) do if not m.owned and #ns.CollectionSources(m) > 0 then ns._CollectionView.open = "m" .. m.id break end end
ns:ShowHub("collection"); check("page des montures", ROWS.coll ~= nil)
ns._RareView.open = nil
ns._RareView.zone = "lvl"; ns:ShowHub("rares")
for _, x in ipairs(ns.RareList()) do ROWS.rare = nil; ns._RareView.open = x.id; ns:ShowHub("rares"); if ROWS.rare then break end end
check("page des rares", ROWS.rare ~= nil)
ns:SetConfort("goals", false); ROWS = {}
ns:ShowHub("books"); check("objectifs coupés : plus de bouton", button(FOLLOW) == nil)
ns:ShowHub("attune"); check("… ni sur les accès", button(FOLLOW) == nil and button(STOP) == nil)
ns:SetConfort("goals", true)
-- La fiche d'une pièce : suivre sans passer par la liste de souhaits
local ITEM = 647
H.hub.planTab = "detail"
ns:ShowHub("gear")
H.showDetail({ id = ITEM })
local t = hub.detail.track
check("fiche d'une pièce : le bouton est là, en plus de la liste de souhaits", t:IsShown() == true and t.text:GetText() == FOLLOW and hub.detail.primary:IsShown() == true, t.text:GetText())
t:GetScript("OnClick")(t)
check("… un clic la suit, sans toucher à la liste de souhaits", G.has("item", ITEM) and not ns:Wishlist()[ITEM])
H.showDetail({ id = ITEM })
check("… et se relit « Ne plus suivre »", t.text:GetText() == STOP, t.text:GetText())
t:GetScript("OnClick")(t)
check("… qui l'arrête", not G.has("item", ITEM))

if fails > 0 then error(fails .. " échec(s)") end
print("SUIVRE TOUT CE QU'ON VEUT : OK")
