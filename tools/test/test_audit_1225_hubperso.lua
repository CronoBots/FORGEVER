-- Relecture du 25/12/2026, pages du personnage et fenêtre de donjon : une ligne par objet même donné par plusieurs boss,
-- chance de Classic signalée, niveaux écrits sous le niveau 60, « où aller d'abord » sans les pertes, sacs et ventes
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
local ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers(); RunTimers()
local fails = 0
local function check(label, ok, why) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why ~= nil) and (" · " .. tostring(why)) or "")); if not ok then fails = fails + 1 end end
local function level(n) PLAYER.level = n; ns.gen = (ns.gen or 0) + 1; ns.valGen = (ns.valGen or 0) + 1; FireEvent("PLAYER_LEVEL_UP", n); RunTimers() end
ns:ShowHub("upgrades")
local hub = WFOHubFrame
local function rows() local t = {} for _, d in ipairs(hub.list or {}) do t[#t + 1] = d end return t end
local function sub() return tostring(hub.pageSub:GetText()) end
local function has(s, x) return tostring(s):find(x, 1, true) ~= nil end

---------------------------------------------------------------------------
-- Améliorations : niveau des objets, sous le niveau 60 seulement
---------------------------------------------------------------------------
-- (31/12/2026 : la vue « BiS par emplacement » est retirée ; l'onglet « Liste BiS » de la page Équipement écrit le
-- niveau de chaque objet, à tout niveau — sauf une récompense JcJ, qui dit ce qu'elle coûte)
local function levels()
  local bad, seen = {}, 0
  for _, d in ipairs(rows()) do
    if d.id and not d.link then
      local need = ns.LevelToGet(ns.DBItem(d.id))
      local n = tonumber(tostring(d.sub):match("niv%. (%d+)"))
      if n then seen = seen + 1; if n ~= need then bad[#bad + 1] = d.id end end
    end
  end
  return seen, #bad
end
ns:ShowHub("bislist")
local seen, bad = levels()
check("niveau 60, liste BiS : le niveau écrit est celui où l'objet s'obtient", hub.page == "gear" and seen > 20 and bad == 0, seen .. " / " .. bad)
level(12); ns:ShowHub("bislist")
seen, bad = levels()
check("niveau 12, liste BiS : les meilleures pièces de ces niveaux, chacune son niveau", seen > 5 and bad == 0, seen .. " / " .. bad)
local est, sure = 0, 0
for _, d in ipairs(rows()) do
  if d.id and d.sub and has(d.sub, "vers niv. ") then est = est + 1; if (ns.DBItem(d.id).req or 0) == ns.LevelToGet(ns.DBItem(d.id)) then sure = sure + 1 end end
end
check("niveau estimé : « vers niv. », jamais pour un niveau écrit", sure == 0, est .. " / " .. sure)

-- Objets à venir : niveau de la quête, plus de « niv. 1 » ; texte prudent
ns:ShowHub("upcoming")
bad, seen = {}, 0
for _, d in ipairs(rows()) do
  if d.id then
    seen = seen + 1
    if tonumber((tostring(d.sub):match("niv%. (%d+)"))) ~= ns.LevelToGet(ns.DBItem(d.id)) then bad[#bad + 1] = d.id end
  end
end
check("objets à venir : le niveau où la pièce s'obtient", seen > 10 and #bad == 0, seen .. " / " .. #bad)
check("objets à venir : dit que c'est lu dans les fichiers et peut changer", has(sub(), "fichiers du jeu") and has(sub(), "peuvent changer"), sub())

-- Harmonisations : le niveau de la première étape
local function att(key) for _, e in ipairs(ns._AccessEntries()) do if e.key == key then return e end end end
level(8); ns:ShowHub("attune")
check("niveau 8 : la clé squelette dit le niveau de sa première quête", att("scholo") and has(att("scholo").sub, "dès le niveau 50"), att("scholo") and att("scholo").sub)
check("niveau 8 : la clé de Stratholme, le niveau de son donjon", att("strat") and has(att("strat").sub, "dès le niveau " .. ns.INSTANCE_INFO[9020171][1]), att("strat") and att("strat").sub)
-- Talents : premier point au niveau 10
ns._traitBudget = nil
local realTrees = ns.TalentTrees
ns.TalentTrees = function() return { { name = "Un", talents = {}, spent = 0 }, { name = "Deux", talents = {}, spent = 0 }, { name = "Trois", talents = {}, spent = 0 } } end
hub.talTab = "trees"; ns:ShowHub("talents")
check("niveau 8 : « Premier point de talent au niveau 10 (dans 2 niveaux) »", has(sub(), "Premier point de talent au niveau 10 (dans 2 niveaux)"), sub())
level(9); ns:ShowHub("talents")
check("niveau 9 : « dans 1 niveau »", has(sub(), "(dans 1 niveau)"), sub())
level(10); ns:ShowHub("talents")
check("niveau 10 : le compte des points", has(sub(), "0 / 1 points"), sub())
level(8); ns.TalentTrees = realTrees
-- Sans métier : les maîtres
local realProfs, realNear = ns.MyProfessions, ns.NearestTrainers
ns.MyProfessions = function() return {} end
ns.NearestTrainers = function() return { {} } end
-- (31/12/2026 : « Coûts et bénéfices » s'ouvre maintenant sans métier, sur tous les métiers ; « À apprendre » garde la ligne des maîtres)
hub.profTab = "learn"; ns:ShowHub("profs")
local r = rows()[1]
check("sans métier : une ligne mène aux maîtres les plus proches", r and has(r.title, "maîtres les plus proches") and type(r.onClick) == "function")
ns.NearestTrainers = realNear
if r then r.onClick() end
check("elle ouvre la Vue d'ensemble", hub.profTab == "sum" and hub.page == "profs", tostring(hub.profTab))
ns.MyProfessions = realProfs
level(60)
ns:ShowHub("attune")
check("niveau 60 : plus aucun « dès le niveau » sur les accès", not has(att("scholo") and att("scholo").sub or "", "dès le niveau"))

---------------------------------------------------------------------------
-- Donjon : une ligne par objet
---------------------------------------------------------------------------
local SCHOLO
for _, x in ipairs(ns:InstanceList()) do
  local by = {}
  for _, g in ipairs(ns:InstanceContent(x.zid)) do for _, it in ipairs(g.items) do if it.d.id == 18680 and g.kind == "boss" then by[#by + 1] = g.npc end end end
  if #by > 1 then SCHOLO = x.zid end
end
check("l'arc d'os des Anciens est partagé par plusieurs boss de Scholomance", SCHOLO ~= nil)
local _, mine, _, forGroup, _, trash = ns._DungeonBuild(SCHOLO)
local n, twice, bow = {}, 0, nil
for _, x in ipairs(mine) do if n[x.d.id] then twice = twice + 1 end; n[x.d.id] = true; if x.d.id == 18680 then bow = x end end
check("« Pour toi » : aucun objet en double", #mine > 5 and twice == 0, #mine .. " / " .. twice)
check("l'arc garde tous ses boss", bow and bow.boss > 1 and #bow.npcs >= bow.boss, bow and bow.boss)
check("le boss retenu est celui qui le donne le plus souvent", bow and (function()
  local best = ns.DropChance(bow.npc, 18680) or -1
  for _, b in ipairs(bow.npcs) do if ns.NpcName(b) and (ns.DropChance(b, 18680) or -1) > best then return false end end
  return true
end)())
-- Onglet « Tout le butin »
hub.instSel, hub.instTab, hub.instMine = SCHOLO, "loot", false; ns:ShowHub("instances")
n, twice, bow = {}, 0, nil
for _, d in ipairs(rows()) do if d.id then if n[d.id] then twice = twice + 1 end; n[d.id] = true; if d.id == 18680 then bow = d end end end
local all, total = {}, 0
for _, g in ipairs(ns:InstanceContent(SCHOLO)) do for _, it in ipairs(g.items) do if not all[it.d.id] then all[it.d.id] = true; total = total + 1 end end end
local shown = 0
for _ in pairs(n) do shown = shown + 1 end
check("tout le butin : une ligne par objet, tous montrés", twice == 0 and shown == math.min(200, total), shown .. " sur " .. total .. ", doubles " .. twice)
check("l'arc dit combien de boss, leurs noms au survol", bow and bow.sub:find("^%d+ boss") and has(bow.tipLines[1], "Vient de"), bow and bow.sub)

-- Cases de butin : chance de Classic signalée ; objet pas encore ouvert, la date en tête
local P = ns._InstParts
local zid, npc, classic
for _, x in ipairs(ns:InstanceList()) do
  for _, g in ipairs(ns:InstanceContent(x.zid)) do
    if g.kind == "boss" and g.npc > 0 then for _, it in ipairs(g.items) do
      if it.wear and select(3, ns.DropChance(g.npc, it.d.id)) == "classic" and ns:IsOpen(it.d) then npc, classic = g.npc, it end
    end end
  end
end
check("un objet a une chance reprise de Classic", classic ~= nil)
hub.instTab, hub.instBoss = "boss", false; ns:ShowHub("instances")
local cell = P.cell(hub.instView, 1)
P.fill(cell, classic, npc)
check("case : « % (Classic) »", has(cell.sub:GetText(), "% (Classic)"), cell.sub:GetText())
local soon
for _, x in ipairs(ns:UpcomingItems()) do if x.d.src:match("^d:") then soon = x break end end
if soon then
  P.fill(cell, { d = soon.d, wear = true, gain = 0, pct = 0 }, nil)
  check("case d'un objet pas ouvert : la date d'abord", has(cell.sub:GetText(), ns.OpenDateText(soon.d)) and (cell.sub:GetText()):find(ns.OpenDateText(soon.d), 1, true) < 15, cell.sub:GetText())
end
-- Carte : bandeau du boss caché, boss sans place comptés
local far = 0
for z in pairs(ns.DONJON_CARTES) do
  hub.instSel, hub.instTab = z, "map"; hub.instView.banner:Show(); ns:ShowHub("instances")
  local m = hub.instView.carte
  if hub.instView.banner:IsShown() then far = -1000 end
  if #m.far > 2 then
    far = far + 1
    if not has(m.hint:GetText(), #m.far .. " boss sans place connue") or has(m.hint:GetText(), m.far[1]) then far = -1000 end
  end
end
check("carte : bandeau caché, trop de boss sans place = leur nombre", far > 0, far)
hub.instSel = false

---------------------------------------------------------------------------
-- Liste de souhaits : un objet qui fait perdre n'est pas « où aller d'abord »
---------------------------------------------------------------------------
local wl = ns:Wishlist()
for k in pairs(wl) do wl[k] = nil end
local ids = {}
for _, x in ipairs(mine) do ids[#ids + 1] = x.d.id if #ids == 2 then break end end
local realGain, realHero, H = ns.UpgradeGain, ns._Hero, nil
local lose, win1 = 15050, 18680 -- (cuirasse en écailles de dragon noir : artisanat ; arc : Scholomance)
wl[lose], wl[win1] = true, true
ns.UpgradeGain = function(self, l) return l == "wfo:" .. lose and -50 or 5, l == "wfo:" .. lose and -51 or 8 end
ns._Hero = function(x) H = x; return realHero(x) end
ns:ShowHub("wish")
check("un seul endroit : la perte n'est pas proposée", H and #H.rows == 1 and not has(H.rows[1].title, "Artisanat"), H and H.rows[1] and H.rows[1].title)
check("elle reste dans la liste", (function() for _, d in ipairs(rows()) do if d.id == lose then return true end end end)() == true)
wl[win1] = nil; ns:ShowHub("wish")
check("que des pertes : pas « Tu as déjà tout »", H and #H.rows == 0 and has(H.none, "ne t'améliore"), H and H.none)
ns.UpgradeGain = realGain
wl[lose] = nil

---------------------------------------------------------------------------
-- Hôtel des ventes : fourchette de niveau, conseil quand rien n'est à vendre
---------------------------------------------------------------------------
local realCmp, realInfo = ns.PriceCompareList, ns.AHGuildInfo
ns.PriceCompareList = function() return {}, {}, {} end
ns.AHGuildInfo = function() return 0, 0, nil end
hub.ahVendor = true
ns:AHData().t = nil; ns:ShowHub("ah")
check("aucun prix lu : le conseil de les lire reste", H and has(H.none, "lis les prix"), H and H.none)
ns.AHGuildInfo = function() return 5, time() - 60, "Kern" end
ns:ShowHub("ah")
check("prix connus, rien à vendre : dit tel quel", H and has(H.none, "Rien dans tes sacs ne se vend mieux"), H and H.none)
check("la liste vide dit la même chose", has(hub.free:GetText(), "Rien dans tes sacs"), hub.free:GetText())
ns.PriceCompareList, ns.AHGuildInfo = realCmp, realInfo
ns._Hero = realHero
hub.ahVendor = false

---------------------------------------------------------------------------
-- Sacs et banque : la phrase accordée aux sacs, et une seule fois quand la banque n'a jamais été vue
---------------------------------------------------------------------------
local inv, me = ns:Inventories(), ns.charKey
inv[me] = inv[me] or {}
local realScan = ns.ScanInventory
ns.ScanInventory = function() end
inv[me].bagLayout, inv[me].bankLayout, inv[me].t = inv[me].bagLayout or {}, nil, time()
hub.pbWho, hub.pbWhat, hub.bagView = false, "bags", "list"; ns:ShowHub("bags")
check("sacs : « Gardés…, jamais partagés »", has(sub(), "Sacs de") and has(sub(), "Gardés sur ton ordinateur, jamais partagés"), sub())
hub.pbWhat = "bank"; ns:ShowHub("bags")
check("banque demandée : elle, et la phrase une seule fois", has(sub(), "Banque de") and not has(hub.free:GetText(), "jamais partagée"), sub())
ns.ScanInventory = realScan

print(fails == 0 and "Tout est bon." or (fails .. " échec(s)"))
if fails > 0 then error(fails .. " échec(s)") end
