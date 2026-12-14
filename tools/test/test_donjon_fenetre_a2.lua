-- Fenêtre du donjon (lot A2, ce que faisait OneForAll) : écart au record en direct, départ du temps au premier ennemi ou
-- au premier boss, image de fond, portraits par rangée, boss montrés, boss en liste, boss sautés, souhait et quête sur
-- les portraits, toutes les quêtes avec leur compte, taille de 60 à 200 % et coin pour la tirer
dofile("tools/test/wowmock.lua")
PLAYER = { class = "PALADIN", level = 60, faction = "Horde", name = "Test" }
local NOW, XP, MAX, GOLD = 1000000, 1000, 50000, 5000
time = function(t) return t and os.time(t) or NOW end
UnitXP = function() return XP end; UnitXPMax = function() return MAX end; GetMoney = function() return GOLD end
UnitIsGhost = function() return false end
INSIDE, ZONE, INAME = false, "Maleterres de l'est", ""
IsInInstance = function() return INSIDE, INSIDE and "party" or "none" end
GetRealZoneText = function() return ZONE end
GetInstanceInfo = function() return INAME, "party", 1 end
GetSubZoneText = function() return "" end
InCombatLockdown = function() return false end
MockFrame.SetScale = function(self, s) self._scale = s end
MockFrame.GetScale = function(self) return self._scale or 1 end
MockFrame.SetSize = function(self, w, h) self._w, self._h = w, h end
MockFrame.SetPoint = function(self, ...) self._point = { ... } end
ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
local fails = 0
local function check(label, ok, why) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why ~= nil) and (" · " .. tostring(why)) or "")); if not ok then fails = fails + 1 end end
local clean = function(s) return (tostring(s or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", "")) end
ns.Notice = function() end
local BARON, BARTH = 10440, 10435
local UD = 9020172
local function kill(id) ns._DungeonKilledByName(ns.NpcName(id)) end
local function enter() INSIDE, ZONE, INAME = true, "Stratholme", "Stratholme - Entrée de service"; ns:UpdateDungeonWindow() end
local function leave() INSIDE, ZONE, INAME = false, "Maleterres de l'est", ""; FireEvent("PLAYER_LEAVING_WORLD"); ns:UpdateDungeonWindow() end

-- Réglages : tout est comme avant au départ
check("au départ : comme avant (pas d'image, portraits par 9, tous les boss, pas toutes les quêtes, temps dès l'entrée)",
  ns:Confort("dwPicture") == false and ns:Confort("dwBossList") == false and ns:Confort("dwBossPerRow") == 9 and ns:Confort("dwBossMax") == 0
  and ns:Confort("dwAllQuests") == false and ns:Confort("runStart") == "entry" and ns:Confort("runDelta") == true)
local opts = {}
for _, o in ipairs(ns.ConfortRow("dwScale").options) do opts[#opts + 1] = o[1] end
check("taille : de 60 à 200 %", opts[1] == 60 and opts[#opts] == 200, table.concat(opts, ","))
for _, k in ipairs({ "dwPicture", "dwBossList", "dwBossPerRow", "dwBossMax", "dwAllQuests" }) do check(k .. " : sous la fenêtre du donjon", ns.ConfortRow(k).parent == "dungeonWindow") end
check("écart et départ : sous « Le temps »", ns.ConfortRow("runDelta").parent == "runTime" and ns.ConfortRow("runStart").parent == "runTime")

enter()
local f = WFODungeonFrame
local function heads() local t = {}; for _, h in ipairs(f.heads) do if h._shown then t[#t + 1] = h end end return t end
local H = heads()
check("Stratholme mort-vivante : des portraits", #H >= 6, #H)

-- Taille
ns:SetConfort("dwScale", 200); check("200 %", f._scale == 2, f._scale)
ns:SetConfort("dwScale", 60); check("60 %", f._scale == 0.6, f._scale)
ns:SetConfort("dwScale", 100)
-- Coin à tirer : la taille suit la souris, par pas de 10 %, et reste choisie
local CX = 500
GetCursorPosition = function() return CX, 300 end
UIParent.GetEffectiveScale = function() return 1 end
check("coin pour la taille : montré", f.grip._shown)
f.grip._scripts.OnMouseDown(f.grip)
CX = 500 + 330 * 0.5 -- (la moitié de la largeur : + 50 %)
f.grip._scripts.OnUpdate(f.grip, 0.1)
check("tirer : la fenêtre grandit", math.abs(f._scale - 1.5) < 0.001, f._scale)
CX = 500 + 330 * 5
f.grip._scripts.OnUpdate(f.grip, 0.1)
check("jamais plus de 200 %", f._scale == 2, f._scale)
f.grip._scripts.OnMouseUp(f.grip)
check("relâché : 200 % gardé dans les réglages", ns:Confort("dwScale") == 200, ns:Confort("dwScale"))
ns:SetConfort("dwScale", 100)
ns:SetConfort("dwLock", true)
check("verrouillée : plus de coin", not f.grip._shown)
f.grip._scripts.OnMouseDown(f.grip)
check("… et tirer ne fait rien", f.grip._scripts.OnUpdate == nil or f._scale == 1)
ns:SetConfort("dwLock", false)

-- Image de fond
check("pas d'image au départ", not f.art._shown)
ns:SetConfort("dwPicture", true)
check("image du donjon derrière le titre", f.art._shown and f.shade._shown)
ns:SetConfort("dwPicture", false)

-- Portraits par rangée : plus grands quand il y en a moins
ns:SetConfort("dwBossPerRow", 5)
H = heads()
check("5 par rangée : le 6e commence la deuxième rangée", H[6] and H[6]._point[4] == H[1]._point[4] and H[6]._point[5] < H[1]._point[5], H[6] and H[6]._point[5])
check("… des portraits plus grands", H[1]._w == 46, H[1]._w)
ns:SetConfort("dwBossPerRow", 9)
H = heads()
check("9 par rangée : taille d'avant", H[1]._w == 29, H[1]._w)

-- Boss montrés : 3, ceux qui restent d'abord ; « + » pour le reste
local all = select(1, ns._DungeonBuild(UD))
local n = #all
ns:SetConfort("dwBossMax", 3)
H = heads()
check("3 boss montrés", #H == 3, #H)
kill(all[1].npc)
H = heads()
check("le premier vaincu : il laisse sa place aux suivants", #H == 3 and H[1].npc ~= all[1].npc, H[1] and H[1].npc)
ns._DungeonState.allHeads = true; ns:RefreshDungeonWindow()
check("« + » : tous les boss", #heads() == n, #heads())
ns._DungeonState.allHeads = false
ns:SetConfort("dwBossMax", 0)
check("« Tous » : comme avant", #heads() == n)

-- Boss sautés : un boss plus loin tombé, ceux d'avant encore debout sont sautés. Pas entre ziggourats (dans l'ordre qu'on
-- veut), ni à cause d'un boss qu'on tue à tout moment (forgelame de la Garde noire, Barthilas qui s'enfuit) : 14/12/2026,
-- Maleki « sauté » après le forgelame
local function skippedNow()
  local t, n = {}, 0
  for _, b in ipairs((ns._DungeonBuild(UD))) do if b.skipped then t[b.npc] = true; n = n + 1 end end
  return t, n
end
local ANA, NERUB, MALEKI, SMITH, RAM = 10436, 10437, 10438, 11121, 10439
kill(NERUB)
local sk, nsk = skippedNow()
check("ziggourats dans l'ordre qu'on veut : Anastari et Maleki pas sautés", nsk == 0, nsk)
kill(SMITH); kill(BARTH)
sk, nsk = skippedNow()
check("forgelame et Barthilas, tués à tout moment : personne de sauté", nsk == 0, nsk)
kill(RAM)
sk, nsk = skippedNow()
local anaDead = ns._DungeonState.killed[ANA]
check("Ramstein vaincu : les ziggourats encore debout sont sautés, pas le baron", sk[MALEKI] and (anaDead or sk[ANA]) and not sk[BARON]
  and nsk == (anaDead and 1 or 2), nsk)
local built = select(1, ns._DungeonBuild(UD))
-- En liste : le nom, l'heure, « sauté »
ns:SetConfort("dwBossList", true)
H = heads()
local names, sk = 0, false
for _, h in ipairs(H) do
  if h.name._shown and clean(h.name._text) ~= "" then names = names + 1 end
  if h.boss.skipped and clean(h.when._text) == "sauté" then sk = true end
end
check("boss en liste : une ligne par boss avec son nom", names == #H and H[1]._w == 330 - 24, H[1]._w)
check("… « sauté » pour ceux d'avant", sk)
local tip = {}
GameTooltip.AddLine = function(_, t) tip[#tip + 1] = clean(t) end
for _, h in ipairs(H) do if h.boss.skipped then h._scripts.OnEnter(h); break end end
check("infobulle d'un boss sauté", table.concat(tip, " / "):find("Sauté", 1, true) ~= nil, table.concat(tip, " / "))
ns:SetConfort("dwBossList", false)

-- Souhait sur le portrait d'un boss
local target
for _, b in ipairs(built) do if not b.dead and b.npc ~= BARTH then target = b; break end end
local content = ns:InstanceContent(UD)
local itemOf
for _, g in ipairs(content) do if g.kind == "boss" and g.npc == target.npc and g.items[1] then itemOf = g.items[1].d.id end end
local wl = ns:Wishlist(); wl[itemOf] = true
ns:RefreshDungeonWindow()
local wished
for _, h in ipairs(heads()) do if h.npc == target.npc then wished = h.wish._shown end end
check("objet sur ta liste de souhaits : étoile sur son boss", wished == true)
wl[itemOf] = nil

ns._DungeonState.killed[RAM] = nil -- (Ramstein, visé par la quête, encore debout)
-- Quête de ton journal qui vise un boss : « ! » sur son portrait ; toutes les quêtes avec leur compte
-- (6163 : un objet sur Ramstein le Glouton, d'après les objectifs de la base)
local qid, qnpc = 6163, 10439
check("donnée : la quête 6163 vise Ramstein", (ns.QUEST_BOSSES[qid] or ""):find("i1:10439", 1, true) ~= nil, ns.QUEST_BOSSES[qid])
local realQ = ns.InstanceQuests
ns.InstanceQuests = function()
  return { { qid = qid or 1, state = "log", name = "Quête du test", items = {} }, { qid = 2, state = "done", name = "Rendue", items = {} },
    { qid = 3, state = "ok", name = "À prendre", items = {}, npcName = "Donneur" }, { qid = 4, state = "pre", name = "Plus tard", items = {} } }
end
C_QuestLog.GetQuestObjectives = function(q) if q == qid then return { { type = "item", finished = false, text = "Boss : 0/1", numFulfilled = 0, numRequired = 1 } } end return {} end
ns:RefreshDungeonWindow()
local marked
for _, h in ipairs(heads()) do if h.npc == qnpc then marked = h.quest._shown end end
check("quête de ton journal : « ! » sur le boss qu'elle vise", qid ~= nil and marked == true, qid)
local function lines() local t = {}; for _, b in ipairs(f.lines) do if b._shown then t[#t + 1] = clean(b.text._text) .. " | " .. clean(b.right._text) .. " | " .. clean(b.sub._text) end end return t end
local l = table.concat(lines(), "\n")
check("sans le réglage : seulement la quête du journal", l:find("Quête du test", 1, true) ~= nil and not l:find("À prendre |", 1, true), l)
ns:SetConfort("dwAllQuests", true)
l = table.concat(lines(), "\n")
check("toutes les quêtes : le compte « 2/4 » (prises ou rendues)", l:find("Quêtes | 2/4", 1, true) ~= nil, l)
check("… et celles à prendre, avec leur donneur", l:find("À prendre | à prendre | Donnée par Donneur", 1, true) ~= nil and l:find("Plus tard", 1, true) ~= nil, l)
ns:SetConfort("dwAllQuests", false)
ns.InstanceQuests = realQ

-- Écart avec le record : au dernier boss, puis en direct, puis à la fin (une heure plus tard : une nouvelle instance)
leave(); NOW = NOW + 3600
local c = ns.ConfortChar()
c.runBest = { [UD] = 600 }
c.runBestKills = { [UD] = { [BARTH] = 100 } }
enter()
local cur = ns._Run()
NOW = NOW + 90; kill(BARTH)
ns.PaintRunFoot()
check("Barthilas 10 s plus tôt que dans le record : « -0:10 » en vert", clean(f.foot._text) == "1:30  -0:10" and f.foot._text:find("4dff66", 1, true), f.foot._text)
NOW = NOW + 600; ns.PaintRunFoot()
check("record dépassé : le retard en direct, en rouge", clean(f.foot._text) == "11:30  +1:30" and f.foot._text:find("ff5a4a", 1, true), f.foot._text)
ns:SetConfort("runDelta", false); ns.PaintRunFoot()
check("réglage coupé : le temps seul", clean(f.foot._text) == "11:30", f.foot._text)
ns:SetConfort("runDelta", true)
kill(BARON)
ns.PaintRunFoot()
check("fini : l'écart final", clean(f.foot._text) == "11:30  +1:30", f.foot._text)
local d = {}
for _, e in ipairs(ns.RunDetails()) do d[#d + 1] = e[1] .. (e[2] and (" " .. clean(e[2])) or "") end
check("infobulle : l'écart avec ton record", table.concat(d, " | "):find("Écart avec ton record +1:30", 1, true) ~= nil, table.concat(d, " | "))

-- Le temps part au premier boss : record à part
leave(); NOW = NOW + 3600
ns:SetConfort("runStart", "boss")
enter()
cur = ns._Run()
check("au premier boss : le temps attend", cur.wait == "boss" and cur.mode == "boss")
ns.PaintRunFoot(); check("… « 0:00 »", clean(f.foot._text) == "0:00", f.foot._text)
NOW = NOW + 120
FireEvent("PLAYER_REGEN_DISABLED"); check("un combat sans boss : il attend toujours", cur.wait == "boss")
FireEvent("ENCOUNTER_START", 1, "Boss"); check("combat de boss : le temps part", cur.wait == nil and cur.start == NOW, cur.start)
NOW = NOW + 30; ns.PaintRunFoot(); check("… compté depuis le boss", clean(f.foot._text) == "0:30", f.foot._text)
kill(BARON)
check("record du départ « au premier boss » : à part", c.runBest_boss and c.runBest_boss[UD] == 30 and c.runBest[UD] == 600, c.runBest_boss and c.runBest_boss[UD])
-- Au premier ennemi vaincu
leave(); NOW = NOW + 3600
ns:SetConfort("runStart", "kill")
enter()
cur = ns._Run()
NOW = NOW + 45
FireEvent("ENCOUNTER_START", 1, "Boss"); check("au premier ennemi : un combat de boss ne compte pas", cur.wait == "kill")
FireEvent("PARTY_KILL"); check("premier ennemi vaincu : le temps part", cur.wait == nil and cur.start == NOW)
leave()
ns:SetConfort("runStart", "entry")
local hist = c.runs or {}
-- (la course « au premier ennemi », sans boss ni expérience, ne rejoint pas l'historique)
check("historique : la façon de compter est gardée", hist[1] and hist[1].mode == "boss" and hist[2] and hist[2].mode == nil, hist[1] and hist[1].mode)

print(fails == 0 and "FENÊTRE DU DONJON A2 OK" or (fails .. " ÉCHEC(S)"))
os.exit(fails == 0 and 0 or 1)
