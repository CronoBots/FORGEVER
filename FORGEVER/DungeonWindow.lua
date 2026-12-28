-- Petite fenêtre en donjon : les boss de l'instance (ou de l'aile), ceux déjà vaincus, leur butin qui améliore ton
-- équipement ou celui du groupe, et les récompenses de quête utiles. Ouverte seule en entrant, déplaçable, repliable ; réglage « Ouvrir la fenêtre du donjon en entrant » (aussi Maj + clic sur sa croix), commande /wfo donjon.
-- Réglage coupé : la fenêtre ne s'ouvre plus seule, mais boss vaincus et alertes avant un boss restent suivis.
local ADDON, ns = ...
-- Partie « Mon personnage » : exécutée au démarrage seulement si le choix d'utilisation la comprend (Modules.lua)
ns.DeferModule("perso", function()

-- Largeur, marge, ligne simple, ligne double, portrait, bas de l'en-tête ; objets montrés avant « autres objets »
local W, PAD, ROW, TALL, HEAD, TOP, MAX_MINE, MAX_GROUP, MAX_TRASH, MAX_QUESTS = 330, 12, 20, 34, 29, 54, 6, 5, 3, 6
local ALL_MINE, ALL_GROUP = 14, 12 -- (dépliées : jamais plus haut que l'écran)
local win
local state = { zid = nil, parent = nil, wing = nil, manual = false, killed = {}, closed = false, zone = nil }

---------------------------------------------------------------------------
-- Où suis-je ? zone de l'instance (nom donné par le jeu), puis aile
---------------------------------------------------------------------------
local function fold(s) return (ns.Fold and ns.Fold(s)) or tostring(s or ""):lower() end

local function parentZone()
  if not (IsInInstance and IsInInstance()) then return nil end
  local zone = GetRealZoneText and GetRealZoneText() or ""
  local iname = GetInstanceInfo and select(1, GetInstanceInfo()) or ""
  local byMap = ns.InstanceByMap and ns.InstanceByMap()
  if byMap then return byMap, zone, iname end
  for id, info in pairs(ns.INSTANCE_INFO or {}) do
    if not info.dungeon then
      local zn = ns.RawZoneName and ns.RawZoneName(id)
      if (zn and (zn == zone or zn == iname)) or info[4] == zone or info[4] == iname then return id, zone, iname end
    end
  end
  -- Nom d'instance qui commence par celui de la zone (« Stratholme - Entrée de service »)
  for id, info in pairs(ns.INSTANCE_INFO or {}) do
    if not info.dungeon then
      local zn = ns.RawZoneName and ns.RawZoneName(id) or info[4]
      if ns.isStr(zn) and zn ~= "" and ns.isStr(iname) and fold(iname):find(fold(zn), 1, true) == 1 then return id, zone, iname end
    end
  end
  return nil, zone, iname
end

-- Mots qui désignent une aile dans le nom d'instance ou de sous-zone (français et anglais), mots entiers
local WING_WORDS = {
  [2017] = { { "vivant", "vivante", "principale", "main", "live", "living", "écarlate", "scarlet" }, { "service", "mort", "morts", "undead", "dead", "ud" } },
  [1583] = { { "inférieur", "lower", "lbrs" }, { "supérieur", "upper", "ubrs" } },
  [2557] = { { "est", "east" }, { "ouest", "west" }, { "nord", "north" } },
  [796] = { { "cimetière", "graveyard" }, { "bibliothèque", "library" }, { "armurerie", "armory" }, { "cathédrale", "cathedral" } },
}
-- Lieux qu'on ne trouve que dans une aile (français et anglais) : l'aile change dès que tu y entres. Noms officiels : table
-- WMOAreaTable du client WoW Forever (wago.tools, build 1.60.1.71346) ; côté de chaque lieu : warcraft.wiki.gg « King's
-- Square », « Elders' Square », « Gauntlet ». L'Allée du festival relie les deux moitiés : elle ne dit rien.
local PLACES = {
  [2017] = {
    { "Porte principale", "Main Gate", "Place du Roi", "King's Square", "Allée du marché", "Market Row", "Place des croisés", "Crusaders' Square",
      "Le Bastion écarlate", "The Scarlet Bastion", "Hall des lumières", "Le Hall des lumières", "The Hall of Lights", "Le Trésor", "The Hoard",
      "Le Trône cramoisi", "The Crimson Throne" },
    { "Entrée de service", "Service Entrance", "Place des Anciens", "Elders' Square", "Chapelle d'Alonsus", "Alonsus Chapel", "Le Défi", "The Gauntlet",
      "Place du massacre", "Slaughter Square", "L'Abattoir", "The Slaughter House" },
  },
  [796] = {
    { "Chambre de l'expiation", "Chamber of Atonement", "Cloître solitaire", "Forlorn Cloister", "Tombe de l'honneur", "Honor's Tomb" },
    { "Cloître du veneur", "Huntsman's Cloister", "Galerie des trésors", "Gallery of Treasures", "Athenaeum" },
    { "Armurerie des Croisés", "Crusader's Armory", "Armurerie des fantassins", "Footman's Armory", "Hall des Champions", "Hall of Champions",
      "Terrain d'entraînement", "Terrains d'entraînement", "Training Grounds" },
    { "Jardins de la chapelle", "Chapel Gardens", "Chapelle des Croisés", "Crusader's Chapel" },
  },
}
local function plain(s) return (fold(s):gsub("’", "'")) end
local placeOf = {}
for parent, list in pairs(PLACES) do
  placeOf[parent] = {}
  for n, names in ipairs(list) do for _, s in ipairs(names) do placeOf[parent][plain(s)] = n end end
end
-- Aile du lieu où tu es (nom sous la mini-carte), sinon nil
local function placeWing(parent)
  local map = placeOf[parent]
  if not map then return nil end
  for _, s in ipairs({ GetSubZoneText and GetSubZoneText() or "", GetMinimapZoneText and GetMinimapZoneText() or "" }) do
    local n = ns.isStr(s) and map[plain(s)]
    if n then return n end
  end
  return nil
end
-- Porte prise pour une instance à deux entrées (Stratholme : porte principale côté vivant, entrée de service côté
-- mort-vivant) : ta place sur la carte juste avant l'écran de chargement. Le jeu donne aux deux moitiés le même nom, la
-- même carte, et pas de sous-zone à leur début (14/12/2026 : fenêtre « Vivante » au début de l'entrée de service).
-- Portails sur la carte des Maleterres de l'Est (1423) : porte principale 26.1, 11.3 (fantôme d'Anthion Harmon, « à
-- l'entrée de Stratholme », données des quêtes) ; entrée de service 43, 18 (warcraft.wiki.gg « Stratholme Service
-- Entrance », porte du Mur-de-l'est)
local GATES = { [2017] = { map = 1423, { 0.265, 0.104 }, { 0.415, 0.177 } } } -- (entrées du jeu, LieuxData.lua ; le wiki dit 43, 18)
local GATE_NEAR, GATE_KEEP, GATE_EVERY = 0.07, 180, 1 -- (assez près d'un portail ; un écran de chargement peut durer)
local gate
local function readGate()
  if not (C_Map and C_Map.GetBestMapForUnit and C_Map.GetPlayerMapPosition) then return end
  local okM, map = pcall(C_Map.GetBestMapForUnit, "player")
  if not (okM and ns.isNum(map)) then return end
  for parent, g in pairs(GATES) do
    if g.map == map then
      local ok, p = pcall(C_Map.GetPlayerMapPosition, map, "player")
      if ok and type(p) == "table" and ns.isNum(p.x) and ns.isNum(p.y) and (p.x > 0 or p.y > 0) then -- (0, 0 : place inconnue, la lecture d'avant reste)
        local best, bestD
        for n, at in ipairs(g) do
          local d = math.sqrt((p.x - at[1]) ^ 2 + (p.y - at[2]) ^ 2)
          if d < GATE_NEAR and (not bestD or d < bestD) then best, bestD = n, d end
        end
        gate = best and { parent = parent, n = best, at = GetTime() } or nil
      end
    end
  end
end
-- Lue chaque seconde tant que tu es sur cette carte : à l'instant où le monde se ferme, le jeu peut ne plus dire où tu es
-- (21/12/2026 : encore « Vivante » par l'entrée de service, la place n'était lue qu'à cet instant)
local gateTicker
local function outside() return not (IsInInstance and IsInInstance()) end
local function watchGate()
  local ok, map = pcall(C_Map and C_Map.GetBestMapForUnit or function() end, "player")
  local near = false
  for _, g in pairs(GATES) do near = near or (ok and ns.isNum(map) and g.map == map) end
  if near and outside() then
    pcall(readGate)
    if not gateTicker and C_Timer and C_Timer.NewTicker then
      gateTicker = C_Timer.NewTicker(GATE_EVERY, function() if outside() then pcall(readGate) end end)
    end
  elseif gateTicker then gateTicker:Cancel(); gateTicker = nil end
end
local function gateWing(parent)
  local g = gate
  gate = nil
  return g and g.parent == parent and GetTime() - g.at < GATE_KEEP and g.n or nil
end
-- Aile d'après la taille du groupe : plus de joueurs que la plus petite aile n'en admet (raid de 10 au Pic Rochenoire :
-- partie supérieure), l'aile la plus petite qui les accueille
local function wingBySize(parent)
  local list = ns.INSTANCE_WINGS and ns.INSTANCE_WINGS[parent]
  local n = GetNumGroupMembers and GetNumGroupMembers() or 0
  if not list or n <= 5 then return nil end
  local best
  for i, w in ipairs(list) do
    local size = ns.INSTANCE_INFO[w.zid] and ns.INSTANCE_INFO[w.zid][3] or 5
    if size >= n and (not best or size < best[2]) then best = { i, size } end
  end
  return best and best[1] or nil
end
local function wingFromText(parent, text)
  local list = WING_WORDS[parent]
  if not list or not ns.isStr(text) then return nil end
  local words = {}
  for w in fold(text):gmatch("[%w\128-\255]+") do words[w] = true end
  for n, keys in ipairs(list) do
    for _, k in ipairs(keys) do if words[fold(k)] then return n end end
  end
  return nil
end

local function wings(parent) return ns.INSTANCE_WINGS and ns.INSTANCE_WINGS[parent] end
-- Zone dont on lit le contenu : l'aile courante dans une zone à ailes, sinon l'instance elle-même
local function wingZone(n)
  local w = (wings(state.parent) or {})[n or 1]
  return w and w.zid or state.parent
end
local function contentZone()
  local list = wings(state.parent)
  local w = list and (list[state.wing or 1] or list[1])
  return w and w.zid or state.parent
end

-- PNJ d'une unité (cible, survol) : sert à reconnaître l'aile et les boss
local SAME = { [10813] = 10812 } -- boss qui change de forme en plein combat : Balnazzar, d'abord grand croisé Dathrohan
local function npcIn(guid) -- numéro de PNJ dans l'identifiant d'une créature
  if not ns.isStr(guid) then return nil end
  local kind, _, _, _, _, id = strsplit("-", guid)
  if kind == "Creature" or kind == "Vehicle" then id = tonumber(id); return SAME[id] or id end
  return nil
end
local function npcOf(unit)
  return npcIn(ns.SafeGUID and ns.SafeGUID(unit))
end

---------------------------------------------------------------------------
-- Contenu : boss avec leurs améliorations, puis quêtes
---------------------------------------------------------------------------
local function upgradesOf(items, today)
  today = today or ns.ContentToday()
  local out = {}
  for _, x in ipairs(items or {}) do
    if x.wear and x.gain > 0.05 and ns:IsOpen(x.d, today) then out[#out + 1] = x end
  end
  return out
end

-- Membres du groupe qui ont l'addon, et ce que cet objet leur apporterait
local function groupNeeds(id, group)
  local out = {}
  for _, g in ipairs(group) do
    local ok, gain, pct = pcall(ns.MemberUpgrade, ns, g.rec, id, g.gear, g.key)
    if ok and gain then out[#out + 1] = { name = g.name, class = g.rec.class, gain = gain, pct = pct } end
  end
  table.sort(out, function(a, b) return a.gain > b.gain end)
  return out
end

-- Avancement d'une quête du journal : « 1/5 » (premier objectif pas encore fait), ou « à rendre »
-- Objectif fini ? nil si le jeu cache la valeur (combat)
local function finished(o)
  local f = o.finished
  if issecretvalue and issecretvalue(f) then return nil end
  return f and true or false
end
local function questProgress(qid)
  if not (C_QuestLog and C_QuestLog.GetQuestObjectives) then return nil end
  local ok, objs = pcall(C_QuestLog.GetQuestObjectives, qid)
  if not ok or type(objs) ~= "table" or #objs == 0 then return nil end
  local all = true
  for _, o in ipairs(objs) do
    local fin
    if type(o) == "table" then fin = finished(o) else fin = true end
    if fin == nil then return nil end
    if fin == false then
      all = false
      if ns.isNum(o.numFulfilled) and ns.isNum(o.numRequired) and o.numRequired > 0 then
        return string.format("%d/%d", o.numFulfilled, o.numRequired)
      end
    end
  end
  return all and "à rendre" or nil
end

-- Prochain objectif d'une quête du journal, dans l'ordre du donjon : texte, boss qui le donne (encore debout), son rang.
-- Boss de chaque objectif : ObjectifsData.lua (QuestieDB Forever).
local KIND = { monster = "m", item = "i", object = "o", event = "e", area = "e" }
local LATER, LAST = 1e6, 1e7 -- objectif sans boss connu : après les boss ; quête à rendre : tout à la fin
local function nextObjective(qid)
  local ok, objs = pcall(C_QuestLog.GetQuestObjectives, qid)
  if not ok or type(objs) ~= "table" then return nil end
  local raw = ns.QUEST_BOSSES and ns.QUEST_BOSSES[qid] or ""
  local best, bestTurn, bestNpc
  local rank = {}
  for _, o in ipairs(objs) do
    if type(o) == "table" then
      local k = KIND[ns.isStr(o.type) and o.type or ""] or "?"
      rank[k] = (rank[k] or 0) + 1
      if finished(o) == false then
        -- (les rangs des boss se suivent d'un donjon à l'autre : ils dépassent vite 100)
        local turn, npc = nil, nil
        for id in (raw:match(k .. rank[k] .. ":([%d/]+)") or ""):gmatch("%d+") do
          id = tonumber(id)
          local t = ns.BossTurn and ns.BossTurn(id)
          if t and not state.killed[id] and (not turn or t < turn) then turn, npc = t, id end
        end
        turn = turn or LATER
        if not bestTurn or turn < bestTurn then best, bestTurn, bestNpc = ns.isStr(o.text) and o.text or nil, turn, npc end
      end
    end
  end
  return best, bestTurn, bestNpc
end

-- Renvoie : tous les boss { npc, name, ups, dead }, les objets qui t'améliorent et ceux qui servent au groupe (boss encore
-- en vie seulement : le butin des autres est déjà tombé), les quêtes, le nombre de membres qui ont l'addon, les objets des
-- monstres qui servent au groupe, et vrai une fois le donjon terminé : le butin des monstres et des boss rares jamais vus ne
-- compte plus (« les loot encore affichés sont ceux des trash ? », 11/12/2026, capture à l'appui)
-- Boss visés par une quête de ton journal pas encore finie (objectifs encore à faire) : { [npc] = nom de la quête }
local function questTargets(qlist)
  local out = {}
  for _, q in ipairs(qlist or {}) do
    if q.state == "log" then
      local ok, objs = pcall(C_QuestLog.GetQuestObjectives, q.qid)
      local raw = ns.QUEST_BOSSES and ns.QUEST_BOSSES[q.qid] or ""
      local rank = {}
      for _, o in ipairs(ok and type(objs) == "table" and objs or {}) do
        if type(o) == "table" then
          local k = KIND[ns.isStr(o.type) and o.type or ""] or "?"
          rank[k] = (rank[k] or 0) + 1
          if finished(o) == false then
            for id in (raw:match(k .. rank[k] .. ":([%d/]+)") or ""):gmatch("%d+") do out[tonumber(id)] = out[tonumber(id)] or q.name end
          end
        end
      end
    end
  end
  return out
end
-- Une ligne par objet, même quand plusieurs boss le donnent (Scholomance : six fois le même arc, 25/12/2026) : npcs, tous
-- ceux qui le donnent ; npc, celui qui le donne le plus souvent (un vrai boss avant les monstres)
local function oneLine(list)
  local out, by = {}, {}
  for _, x in ipairs(list) do
    local g = by[x.d.id]
    if not g then g = x; g.npcs = {}; by[x.d.id] = g; out[#out + 1] = g end
    g.npcs[#g.npcs + 1] = x.npc
  end
  for _, g in ipairs(out) do
    local id = g.d.id
    local function chance(n) return ns.DropChance and ns.DropChance(n, id) or -1 end
    table.sort(g.npcs, function(a, b)
      local na, nb = ns.NpcName(a) ~= nil, ns.NpcName(b) ~= nil
      if na ~= nb then return na end
      local ca, cb = chance(a), chance(b)
      if ca ~= cb then return ca > cb end
      return a < b
    end)
    g.npc = g.npcs[1]
    g.boss = 0
    for _, n in ipairs(g.npcs) do if ns.NpcName(n) then g.boss = g.boss + 1 end end
    -- (« jusqu'à » parle des boss comptés sur la ligne, rangés en tête : pas des monstres ordinaires qui suivent)
    g.varies = chance(g.npcs[1]) ~= chance(g.npcs[g.boss > 0 and g.boss or #g.npcs])
  end
  return out
end
-- « 6,2 % », et « (Classic) » quand la chance vient de Classic : Forever peut différer
local function chanceText(p, est) return ns.ChanceText(p) .. (est == "classic" and " (Classic)" or "") end
local function build(zid)
  local all, mine, quests, forGroup = {}, {}, {}, {}
  local wl = ns.Wishlist and ns:Wishlist() or {}
  local ok, groups = pcall(ns.InstanceContent, ns, zid)
  if not ok or type(groups) ~= "table" then groups = {} end
  local okG, group = pcall(ns.GroupMembersWithAddon, ns)
  if not okG or type(group) ~= "table" then group = {} end
  -- Équipement et spé de chaque membre, date du jour : lus une fois, pas pour chaque objet
  for _, g in ipairs(group) do g.gear, g.key = ns.ParseGear(g.rec.gear), ns.ProfileKeyOf(g.rec) end
  local today = ns.ContentToday()
  local wantGroup = ns:ConfortOn("dwGroupLoot") -- (coupé : rien à chercher pour les autres)
  for _, g in ipairs(groups) do
    -- (boss que seul l'autre camp affronte : amical pour toi, ni à vaincre ni à attendre, BossInfo.lua)
    if g.kind == "boss" and not (ns.BossOtherSide and ns.BossOtherSide(g.npc)) then
      local ups, dead, isMine = upgradesOf(g.items, today), state.killed[g.npc] and true or false, {}
      local now = dead or (ns.BossTurn and ns.BossTurn(g.npc) ~= nil)
      for _, x in ipairs(now and {} or g.items) do now = now or ns:IsOpen(x.d, today) end -- (présent seulement pendant un événement)
      -- (sur ta liste de souhaits : un de ses objets)
      local wish = false
      for _, x in ipairs(dead and {} or g.items) do if wl[x.d.id] then wish = true; break end end
      if now and ns.NpcName(g.npc) then all[#all + 1] = { npc = g.npc, name = ns.NpcName(g.npc), ups = ups, dead = dead, wish = wish } end
      for _, x in ipairs(ups) do
        isMine[x.d.id] = true
        if not dead then mine[#mine + 1] = { d = x.d, gain = x.gain, pct = x.pct, npc = g.npc, group = groupNeeds(x.d.id, group) } end
      end
      for _, x in ipairs(#group > 0 and not dead and wantGroup and g.items or {}) do
        if not isMine[x.d.id] and ns:IsOpen(x.d, today) then
          local need = groupNeeds(x.d.id, group)
          if #need > 0 then forGroup[#forGroup + 1] = { d = x.d, npc = g.npc, group = need, best = need[1].gain } end
        end
      end
    end
  end
  -- Quêtes de l'instance : celles de ton journal (dans l'ordre des boss), et celles dont la récompense t'améliore ; toutes
  -- avec le réglage « Toutes les quêtes du donjon ». Compte : prises ou rendues, sur toutes celles de ton camp
  local okQ, qlist = pcall(ns.InstanceQuests, ns, zid)
  if not (okQ and type(qlist) == "table") then qlist = {} end
  local allQ = ns:ConfortOn("dwAllQuests")
  local qcount = { n = #qlist, got = 0 }
  local onQuest = questTargets(qlist)
  for _, b in ipairs(all) do b.quest = not b.dead and onQuest[b.npc] or nil end
  for _, q in ipairs(qlist) do
    if q.state == "done" or q.state == "log" then qcount.got = qcount.got + 1 end
    if q.state ~= "done" then
      local ups = upgradesOf(q.items, today)
      if #ups > 0 or q.state == "log" or allQ then
        q.ups, q.best = ups, ups[1] and ups[1].gain or 0
        if q.state == "log" then
          q.progress = questProgress(q.qid)
          q.next, q.turn, q.boss = nextObjective(q.qid)
          if q.progress == "à rendre" then q.turn = LAST end
        end
        quests[#quests + 1] = q
      end
    end
  end
  -- Le plus gros gain d'abord
  table.sort(mine, function(a, b) if a.gain ~= b.gain then return a.gain > b.gain end return a.d.id < b.d.id end)
  local order = { log = 1, ok = 2, pre = 3, low = 4 }
  table.sort(quests, function(a, b)
    if (order[a.state] or 9) ~= (order[b.state] or 9) then return (order[a.state] or 9) < (order[b.state] or 9) end
    if (a.turn or LATER) ~= (b.turn or LATER) then return (a.turn or LATER) < (b.turn or LATER) end -- (en cours : le prochain boss d'abord)
    if a.best ~= b.best then return a.best > b.best end
    return a.qid < b.qid
  end)
  table.sort(forGroup, function(a, b) if a.best ~= b.best then return a.best > b.best end return a.d.id < b.d.id end)
  -- Terminé : dernier boss vaincu, ou plus aucun boss debout (les rares ne comptent pas)
  local over, left = false, 0
  for _, b in ipairs(all) do
    if b.dead and ns.IsFinalBoss and ns.IsFinalBoss(b.npc) then over = true end
    if not b.dead and not ns.IsRareBoss(b.npc) then left = left + 1 end
  end
  over = over or (#all > 0 and left == 0)
  local function split(list)
    local bosses, trash = {}, {}
    for _, x in ipairs(list) do
      local t = ns.NpcName(x.npc) == nil
      if not (over and (t or ns.IsRareBoss(x.npc))) then local to = t and trash or bosses; to[#to + 1] = x end
    end
    return bosses, trash
  end
  if over then
    mine = (split(mine))
    for _, b in ipairs(all) do b.absent = ns.IsRareBoss(b.npc) and not b.dead end
  end
  -- Boss sautés : encore debout alors qu'un boss plus loin dans le donjon est tombé (les rares ne comptent pas, ni les
  -- PNJ sans combat numéroté, ni les boss qu'on tue à tout moment ; « plus loin » : dans le sens du donjon, sauf entre
  -- boss qu'on fait dans l'ordre qu'on veut : Instances.lua)
  local function rank(b) return not ns.IsRareBoss(b.npc) and ns.BossSkipRank and ns.BossSkipRank(zid, b.npc) or nil end
  local downs = {}
  for _, b in ipairs(all) do
    local t = b.dead and rank(b)
    if t then downs[#downs + 1] = { npc = b.npc, t = t } end
  end
  for _, b in ipairs(all) do
    local t = not b.dead and not b.absent and rank(b)
    local skipped = false
    for _, d in ipairs(t and downs or {}) do
      if d.t > t and not (ns.BossFreeOrder and ns.BossFreeOrder(zid, b.npc, d.npc)) then skipped = true; break end
    end
    b.skipped = skipped
  end
  local bosses, trash = split(forGroup)
  return all, oneLine(mine), quests, oneLine(bosses), #group, oneLine(trash), over, qcount
end
ns._DungeonBuild = function(zid) return build(zid) end -- (tests)

---------------------------------------------------------------------------
-- Fenêtre, refaite le 11/12/2026 (capture à l'appui : sous-titre coupé, boss vaincus absents, deux ou trois lignes par
-- objet). Elle a l'allure des infobulles du jeu. De haut en bas : la partie ; le temps, les boss vaincus et tes gains ;
-- tous les boss en portraits ; ce qui t'améliore ; ce qui sert au groupe ; les quêtes.
---------------------------------------------------------------------------
-- Elle grandit et rétrécit par le bas : sa place est celle de son coin haut gauche, et son titre ne bouge jamais
local function pin(save)
  local p, _, rp, x, y = win:GetPoint(1)
  local l, t = win:GetLeft(), win:GetTop()
  if ns.isNum(l) and ns.isNum(t) then
    p, rp, x, y = "TOPLEFT", "BOTTOMLEFT", l, t
    win:ClearAllPoints(); win:SetPoint(p, UIParent, rp, x, y)
  end
  win.pinned = true
  if not (save and ns.db) then return end
  ns.db.dungeonWin = ns.db.dungeonWin or {}
  ns.db.dungeonWin.p, ns.db.dungeonWin.rp, ns.db.dungeonWin.x, ns.db.dungeonWin.y = p, rp, x, y
end

-- Nouvelle taille : le coin haut gauche reste où il est (la fenêtre grandit vers la droite et le bas)
local function setScale(sc)
  local old, l, t = win:GetScale(), win:GetLeft(), win:GetTop()
  win:SetScale(sc)
  if win.pinned and ns.isNum(old) and old > 0 and ns.isNum(l) and ns.isNum(t) and old ~= sc then
    win:ClearAllPoints(); win:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", l * old / sc, t * old / sc)
  end
end

-- Couleurs du thème, police des infobulles du jeu (ConfortLieux.lua)
local T = ns.Theme
local MEDIA = "Interface\\AddOns\\FORGEVER\\Media\\"
local WHITE = "Interface\\Buttons\\WHITE8x8"
local function S() return T and T.skin() or { bg = { 0.1, 0.11, 0.12 }, border = { 0.2, 0.21, 0.23 }, text = { 0.96, 0.97, 0.98 }, muted = { 0.62, 0.65, 0.69 } } end
local function ACC() return T and T.accent() or { 0.36, 0.69, 1 } end
local function hex(c) return string.format("%02x%02x%02x", math.floor(c[1] * 255 + 0.5), math.floor(c[2] * 255 + 0.5), math.floor(c[3] * 255 + 0.5)) end
local function fs(parent, size, right)
  local f
  if ns.GameText then f = ns.GameText(parent, nil, size)
  else f = ns.TrFS(parent:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")); f:SetWordWrap(false) end
  f:SetJustifyH(right and "RIGHT" or "LEFT")
  return f
end
-- Texte déjà dans la bonne langue, ou nom donné par le jeu : posé tel quel
local function raw(f, s) ns.SetShownText(f, s or "") end
local function tint(f, c) f:SetTextColor(c[1], c[2], c[3]) end
-- (la police du jeu n'a ni flèche ni étoile : un carré vide à la place, signalé le 11/12/2026, capture à l'appui)
local STAR = " |T" .. MEDIA .. "mark_star:13:13:0:0:32:32:0:32:0:32:255:209:0|t"
-- Infobulle au-dessus de la fenêtre, jamais sur son titre ; à côté s'il n'y a pas la place
local function tipAbove(owner)
  GameTooltip:SetOwner(owner, "ANCHOR_NONE"); GameTooltip:ClearAllPoints()
  local top, high = win:GetTop(), UIParent:GetHeight()
  if ns.isNum(top) and ns.isNum(high) and high - top < 190 then GameTooltip:SetPoint("TOPRIGHT", win, "TOPLEFT", -4, 0)
  else GameTooltip:SetPoint("BOTTOMLEFT", win, "TOPLEFT", 0, 4) end
end
local GREEN = "4dff66"
local QUALITY = { [0] = { 0.62, 0.62, 0.62 }, { 1, 1, 1 }, { 0.12, 1, 0 }, { 0, 0.44, 0.87 }, { 0.64, 0.21, 0.93 }, { 1, 0.5, 0 } }
local function quality(d) return QUALITY[d.q or 2] or QUALITY[2] end
-- Nom de l'objet, sans crochets, à sa couleur (le bleu du jeu éclairci : il se lisait mal sur un fond sombre)
local function itemName(d)
  local s = ns:ItemLinkOrName(d.id)
  local c = d.q == 3 and { 0.2, 0.6, 1 } or quality(d)
  return "|cff" .. hex(c) .. ((s:match("%[(.-)%]")) or (s:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""))) .. "|r"
end
local function iconOf(id)
  local get = (C_Item and C_Item.GetItemIconByID) or GetItemIcon
  return (get and get(id)) or "Interface\\Icons\\INV_Misc_QuestionMark"
end
local classHex = ns.ClassHex
-- « Kern +5.1 +1 » : ce que l'objet apporte aux membres du groupe qui ont l'addon ; names : « Kern, Sneezy »
local function groupText(list, maxN, names)
  local parts, firsts = {}, {}
  -- Prénom seul, sauf si deux joueurs du groupe ont le même : nom complet
  local function first(g) return (ns.ShortName(g.name):gsub(" .*$", "")) end
  for _, g in ipairs(list) do firsts[first(g)] = (firsts[first(g)] or 0) + 1 end
  for k, g in ipairs(list) do
    if k > maxN then parts[#parts + 1] = "|cff" .. hex(S().muted) .. "+" .. (#list - k + 1) .. "|r" break end
    local who = "|cff" .. classHex(g.class) .. (firsts[first(g)] > 1 and ns.ShortName(g.name) or first(g)) .. "|r"
    parts[#parts + 1] = names and who or who .. string.format(" |cff%s+%.1f|r", GREEN, g.gain)
  end
  return table.concat(parts, names and ", " or "  ")
end

-- Portrait d'un boss allumé pendant que tu regardes l'un de ses objets
local function glow(npc, on)
  for _, h in ipairs(win.heads) do if h.npc == npc and h:IsShown() then h.glow:SetShown(on) end end
end
-- Quête sans objet en récompense : ce qu'il faut faire, et chez qui (b.extra), sans infobulle d'objet
local function questTip(self)
  GameTooltip:SetOwner(self, "ANCHOR_LEFT")
  for k, s in ipairs(self.extra) do
    if k == 1 then GameTooltip:AddLine(s, 1, 0.82, 0) else GameTooltip:AddLine(s, 0.8, 0.8, 0.8, true) end
  end
  if self.qid then ns.TrAdd(GameTooltip, "|cff9a9a9aMaj+clic : son nom dans la discussion|r") end
  GameTooltip:Show()
end
-- Parties repliées d'un clic sur leur titre (28/12/2026, « il doit être possible de replier les quêtes, les récompenses
-- ou les boss ») : gardé pour le compte, d'un donjon à l'autre. Clés : boss, mine, group, trash, quests.
local function partFolded(key)
  local d = ns.db and ns.db.dungeonWin
  return type(d) == "table" and type(d.parts) == "table" and d.parts[key] == true
end
local function togglePart(key)
  ns.db.dungeonWin = type(ns.db.dungeonWin) == "table" and ns.db.dungeonWin or {}
  local d = ns.db.dungeonWin
  d.parts = type(d.parts) == "table" and d.parts or {}
  d.parts[key] = not d.parts[key] or nil
end
ns._DungeonPartFolded, ns._DungeonTogglePart = partFolded, togglePart -- (tests)
local function lineEnter(self)
  if self.fold then
    self.sel:Show()
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    GameTooltip:SetText(partFolded(self.fold) and ns.FrEn("Clic : déplier", "Click: unfold") or ns.FrEn("Clic : replier", "Click: fold"), 1, 1, 1)
    GameTooltip:Show()
    return
  end
  if self.more then self.sel:Show() return end
  if not self.id then if self.extra then questTip(self) end return end
  local many = self.entry and self.entry.npcs and #self.entry.npcs > 1 and self.entry.npcs or nil
  for _, n in ipairs(many or { self.npc or nil }) do glow(n, true) end
  GameTooltip:SetOwner(self, "ANCHOR_LEFT")
  local okL = pcall(GameTooltip.SetHyperlink, GameTooltip, "item:" .. self.id)
  if not okL then ns.TrTip(GameTooltip, ns:ItemLinkOrName(self.id)) end
  local x = self.entry
  ns.TrAdd(GameTooltip, " ")
  if x.gain then ns.TrAdd(GameTooltip, string.format("Pour toi : |cff40ff40+%.1f|r (+%.0f %%) %s", x.gain, x.pct or 0, ns:GetProfile().name or ""), 1, 0.82, 0) end
  if many then
    -- (plusieurs boss le donnent : chacun avec sa chance)
    GameTooltip:AddLine(ns.Tr("Vient de"), 0.8, 0.8, 0.8)
    for _, n in ipairs(many) do
      local p, est
      if ns.DropChance then local _; p, _, est = ns.DropChance(n, self.id) end
      GameTooltip:AddDoubleLine("  " .. (ns.NpcName(n) or ns.Tr("Monstres de l'instance")) .. (ns.IsRareBoss(n) and " " .. ns.RareMark(14) or ""), p and chanceText(p, est) or " ", 1, 1, 1, 0.8, 0.8, 0.8)
    end
  elseif self.npc then GameTooltip:AddDoubleLine(ns.Tr("Vient de"), (ns.NpcName(self.npc) or ns.Tr("Monstres de l'instance")) .. (ns.IsRareBoss(self.npc) and " " .. ns.RareMark(14) or ""), 0.8, 0.8, 0.8, 1, 1, 1) end
  if self.drop and not many then
    if self.kills then
      ns.TrAdd(GameTooltip, string.format("Chance de butin : %s (Wowhead Forever, %s victoires relevées)", ns.ChanceText(self.drop), ns.BigNum(self.kills)), 0.8, 0.8, 0.8)
    elseif self.est == "forever" then
      GameTooltip:AddLine(string.format(ns.Tr("Chance de butin : %s (mesurée sur Forever)"), ns.ChanceText(self.drop)), 0.8, 0.8, 0.8)
    else
      GameTooltip:AddLine(string.format(ns.Tr("Chance de butin : %s (celle de Classic, Forever peut différer)"), ns.ChanceText(self.drop)), 0.8, 0.8, 0.8)
    end
  end
  local okR, r, t, _, _, pair = pcall(ns.SlotRank, ns, "wfo:" .. self.id)
  if okR and r then ns.TrAdd(GameTooltip, string.format("Rang %d / %d de l'emplacement%s", r, t, pair and " (paire)" or ""), 0.8, 0.8, 0.8) end
  local why = ns.BisReason and ns:BisReason(self.id)
  if why then ns.TrAdd(GameTooltip, "En tête pour ta spé : " .. why, 1, 0.6, 0.24) end
  for _, g in ipairs(x.group or {}) do
    local cc = RAID_CLASS_COLORS and RAID_CLASS_COLORS[g.class or ""]
    ns.TrAdd2(GameTooltip, ns.ShortName(g.name), string.format("+%.1f (+%.0f %%)", g.gain, g.pct or 0),
      cc and cc.r or 1, cc and cc.g or 1, cc and cc.b or 1, 0.25, 1, 0.25)
  end
  -- Quête : ce qu'il faut faire, et chez qui
  for k, s in ipairs(self.extra or {}) do
    if k == 1 then GameTooltip:AddLine(" "); GameTooltip:AddLine(s, 1, 0.82, 0) else GameTooltip:AddLine(s, 0.8, 0.8, 0.8, true) end
  end
  ns.TrAdd(GameTooltip, "|cff9a9a9aMaj+clic : lier · clic droit : liste de souhaits|r")
  GameTooltip:Show()
  -- Comparaison avec ce que tu portes (Maj enfoncée ou réglage « toujours comparer » du jeu)
  if GameTooltip_ShowCompareItem then pcall(GameTooltip_ShowCompareItem, GameTooltip) end
end
local function lineLeave(self)
  if self.fold then self.sel:Hide(); GameTooltip:Hide() return end
  if self.more then self.sel:Hide() return end
  for _, n in ipairs(self.entry and self.entry.npcs or { self.npc or nil }) do glow(n, false) end
  GameTooltip:Hide()
  if ShoppingTooltip1 then ShoppingTooltip1:Hide() end
  if ShoppingTooltip2 then ShoppingTooltip2:Hide() end
end
local function lineClick(self, button)
  if self.fold then togglePart(self.fold); GameTooltip:Hide(); ns:RefreshDungeonWindow() return end
  if self.more then state[self.more] = not state[self.more]; ns:RefreshDungeonWindow() return end
  if not self.id then
    -- (Maj+clic sur une quête : son nom « [Nom] » dans la discussion ; jamais de lien fabriqué, que le jeu peut refuser)
    if self.qid and IsModifiedClick and IsModifiedClick("CHATLINK") and ns.InsertLink then
      local name = ns.QuestTitle and ns.QuestTitle(self.qid)
      if ns.isStr(name) then pcall(ns.InsertLink, "[" .. name .. "]") end
    end
    return
  end
  if button == "RightButton" and ns.ToggleWish then ns:ToggleWish(self.id); ns:RefreshDungeonWindow() return end
  if IsModifiedClick and IsModifiedClick("CHATLINK") then ns.ShareItem(self.id) end
end
local function makeLine(parent)
  local b = CreateFrame("Button", nil, parent)
  b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  b.sel = b:CreateTexture(nil, "BACKGROUND"); b.sel:SetPoint("TOPLEFT", -PAD + 5, 0); b.sel:SetPoint("BOTTOMRIGHT", PAD - 5, 0); b.sel:SetTexture(WHITE); b.sel:Hide()
  b.hl = b:CreateTexture(nil, "HIGHLIGHT"); b.hl:SetAllPoints(b.sel); b.hl:SetTexture(WHITE); b.hl:SetVertexColor(1, 1, 1, 0.07)
  b.edge = b:CreateTexture(nil, "ARTWORK"); b.edge:SetTexture(WHITE)
  b.icon = b:CreateTexture(nil, "ARTWORK", nil, 1); b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92); b.edge:SetPoint("CENTER", b.icon, "CENTER")
  b.rule = b:CreateTexture(nil, "ARTWORK"); b.rule:SetTexture(WHITE); b.rule:SetHeight(1)
  b.arrow = b:CreateTexture(nil, "ARTWORK"); b.arrow:SetTexture(MEDIA .. "fleche"); b.arrow:SetSize(15, 15); b.arrow:SetPoint("LEFT", 1, 0)
  b.text, b.right, b.sub, b.side = fs(b, 12), fs(b, 12, true), fs(b, 11), fs(b, 11, true)
  b:SetScript("OnEnter", lineEnter); b:SetScript("OnLeave", lineLeave); b:SetScript("OnClick", lineClick)
  return b
end

-- Les boss : un portrait rond par boss, cerclé de vert s'il a un objet pour toi, coché une fois vaincu
local COIN_MARK = "|TInterface\\Icons\\INV_Misc_Coin_04:13:13:0:0:64:64:5:59:5:59|t"
local function headEnter(self)
  self.glow:Show()
  local b = self.boss
  -- Alt + clic : le cibler (bouton sécurisé du jeu, hors combat), et le signe choisi au-dessus (Commun.lua)
  local who = b.npc and b.npc > 0 and ns.NpcClientName(b.npc)
  if who then ns.TargetOver(self, who, "alt") end
  tipAbove(self)
  GameTooltip:SetText(b.name, 1, 0.82, 0)
  if ns.IsRareBoss(b.npc) then GameTooltip:AddLine(ns.RareMark(14) .. " " .. ns.Tr("Boss rare : il n'est pas toujours là."), 0.8, 0.85, 0.95) end
  if self.state ~= "" then GameTooltip:AddLine(self.state, 0.45, 0.9, 0.45) end
  if b.skipped then ns.TrAdd(GameTooltip, "Sauté : un boss plus loin est déjà tombé.", 1, 0.6, 0.25, true) end
  if b.wish then ns.TrAdd(GameTooltip, "Un de ses objets est sur ta liste de souhaits.", 1, 0.82, 0, true) end
  if b.quest then GameTooltip:AddLine(ns.Tr("Pour ta quête : ") .. b.quest, 1, 0.82, 0, true) end
  if self.real then GameTooltip:AddLine(COIN_MARK .. " " .. ns.Tr(self.real), 0.95, 0.85, 0.55) end
  for _, x in ipairs(b.ups) do
    local p, est
    if ns.DropChance then local _; p, _, est = ns.DropChance(b.npc, x.d.id) end
    GameTooltip:AddDoubleLine(itemName(x.d), string.format("|cff%s+%.1f|r", GREEN, x.gain) .. (p and "  " .. chanceText(p, est) or ""), 1, 1, 1, 0.8, 0.8, 0.8)
  end
  for _, s in ipairs(self.tip) do ns.TrAdd(GameTooltip, s, 0.8, 0.8, 0.8, true) end
  -- Ce qu'il a donné pendant cette course, et à qui
  for _, g in ipairs(ns.RunDrops and ns.RunDrops(b.npc) or {}) do
    GameTooltip:AddDoubleLine(ns.Tr("Tombé : ") .. ns:ItemLinkOrName(g.id), g.who, 1, 1, 1, 0.8, 0.8, 0.8)
  end
  if ns._OpenInstance then ns.TrAdd(GameTooltip, "Clic : tout son butin", 0.6, 0.6, 0.6) end
  if who then
    local m = ns.TargetMark and ns.TargetMark() or 0
    ns.TrAdd(GameTooltip, (InCombatLockdown() or m == 0) and "Alt + clic : le cibler (pas en combat)" or ("Alt + clic : le cibler et lui mettre ce signe : " .. ns.MarkIcon(m, 14)), 0.6, 0.6, 0.6)
  end
  GameTooltip:Show()
end
local function makeHead(parent)
  local h = CreateFrame("Button", nil, parent)
  h:SetSize(HEAD, HEAD)
  h.npc, h.boss, h.state, h.tip, h.real = false, false, "", {}, false
  -- Le portrait rond dans son disque, à gauche du bouton : seul dans la grille, suivi du nom et de l'heure dans la liste
  local d = CreateFrame("Frame", nil, h); d:SetSize(HEAD, HEAD); d:SetPoint("LEFT"); h.disc = d
  h.glow = d:CreateTexture(nil, "BACKGROUND", nil, 0); h.glow:SetTexture(MEDIA .. "glow"); h.glow:SetSize(HEAD * 1.9, HEAD * 1.9); h.glow:SetPoint("CENTER", d); h.glow:Hide()
  h.ring = d:CreateTexture(nil, "BACKGROUND", nil, 1); h.ring:SetTexture(MEDIA .. "circle"); h.ring:SetAllPoints(d)
  h.face = d:CreateTexture(nil, "ARTWORK"); h.face:SetPoint("TOPLEFT", d, "TOPLEFT", 2, -2); h.face:SetPoint("BOTTOMRIGHT", d, "BOTTOMRIGHT", -2, 2)
  pcall(h.face.SetMask, h.face, "Interface\\CharacterFrame\\TempPortraitAlphaMask")
  h.check = d:CreateTexture(nil, "OVERLAY"); h.check:SetTexture(MEDIA .. "mark_check"); h.check:SetSize(17, 17); h.check:SetPoint("CENTER", d); h.check:SetVertexColor(0.35, 1, 0.45); h.check:Hide()
  h.rare = d:CreateTexture(nil, "OVERLAY", nil, 2); h.rare:SetSize(19, 19); h.rare:SetPoint("CENTER", d, "TOPRIGHT", -5, -5); h.rare:SetAtlas(ns.RARE_ATLAS); h.rare:Hide()
  h.coin = d:CreateTexture(nil, "OVERLAY", nil, 2); h.coin:SetTexture("Interface\\Icons\\INV_Misc_Coin_04"); h.coin:SetTexCoord(0.08, 0.92, 0.08, 0.92); h.coin:SetSize(13, 13); h.coin:SetPoint("CENTER", d, "BOTTOMLEFT", 7, 6); h.coin:Hide()
  if ns.RoundIcon then ns.RoundIcon(h.coin, d) end
  -- Sur ta liste de souhaits (étoile dorée, en haut à gauche) ; visé par une quête de ton journal (« ! », en bas à droite)
  h.wish = d:CreateTexture(nil, "OVERLAY", nil, 3); h.wish:SetTexture(MEDIA .. "mark_star"); h.wish:SetSize(13, 13); h.wish:SetPoint("CENTER", d, "TOPLEFT", 5, -5); h.wish:SetVertexColor(1, 0.82, 0); h.wish:Hide()
  h.quest = d:CreateTexture(nil, "OVERLAY", nil, 3); h.quest:SetTexture("Interface\\GossipFrame\\AvailableQuestIcon"); h.quest:SetSize(14, 14); h.quest:SetPoint("CENTER", d, "BOTTOMRIGHT", -4, 5); h.quest:Hide()
  -- Vue en liste : son nom, et à droite l'heure où il est tombé (ou « sauté »)
  h.name = fs(h, 12); h.name:SetPoint("LEFT", d, "RIGHT", 8, 0); h.name:SetPoint("RIGHT", h, "RIGHT", -52, 0); h.name:Hide()
  h.when = fs(h, 11, true); h.when:SetPoint("RIGHT", h, "RIGHT", 0, 0); h.when:Hide()
  h:SetScript("OnEnter", headEnter)
  h:SetScript("OnLeave", function(self) self.glow:Hide(); GameTooltip:Hide() end)
  h:SetScript("OnClick", function(self) GameTooltip:Hide(); if ns._OpenInstance then ns._OpenInstance(state.zid, "boss", self.npc) end end)
  return h
end

-- Petit bouton de l'en-tête (‹ › – ×) : discret, couleur du texte au survol
local function headBtn(parent, label, tip, onClick)
  local b = CreateFrame("Button", nil, parent)
  b:SetSize(20, 20)
  b.bg = b:CreateTexture(nil, "BACKGROUND"); b.bg:SetAllPoints(); b.bg:SetColorTexture(1, 1, 1, 0)
  b.t = ns.TrFS(b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"))
  if T then T.font(b.t, "medium", 14) end
  b.t:SetPoint("CENTER", 0, 0); b.t:SetText(label)
  b:SetScript("OnClick", onClick)
  b:SetScript("OnEnter", function(self)
    self.bg:SetColorTexture(1, 1, 1, 0.1); local c = S().text; self.t:SetTextColor(c[1], c[2], c[3])
    GameTooltip:SetOwner(self, "ANCHOR_TOP"); ns.TrTip(GameTooltip, type(tip) == "function" and tip() or tip); GameTooltip:Show()
  end)
  b:SetScript("OnLeave", function(self) self.bg:SetColorTexture(1, 1, 1, 0); local m = S().muted; self.t:SetTextColor(m[1], m[2], m[3]); GameTooltip:Hide() end)
  return b
end

local function create()
  local f = CreateFrame("Frame", "WFODungeonFrame", UIParent, "TooltipBackdropTemplate")
  if ns.Theme and ns.Theme.hud then ns.Theme.hud(f) end -- (style Battle.net)
  f:SetSize(W, 80)
  f:SetFrameStrata("MEDIUM")
  f:SetClampedToScreen(true)
  f:EnableMouse(true); f:SetMovable(true); f:RegisterForDrag("LeftButton")
  f:SetScript("OnDragStart", function(self) if not ns:ConfortOn("dwLock") then self:StartMoving() end end)
  f:SetScript("OnDragStop", function(self) self:StopMovingOrSizing(); pin(true) end)
  f.lines, f.heads, f.pinned = {}, {}, false
  local pos = ns.db and ns.db.dungeonWin
  if pos and pos.p then f:SetPoint(pos.p, UIParent, pos.rp or pos.p, pos.x or 0, pos.y or 0)
  else f:SetPoint("RIGHT", UIParent, "RIGHT", -240, 120) end

  -- Image du donjon derrière le titre et le temps (réglage « Image du donjon en fond »), assombrie et fondue vers le bas
  f.art = f:CreateTexture(nil, "BACKGROUND", nil, 2); f.art:SetPoint("TOPLEFT", 3, -3); f.art:SetPoint("TOPRIGHT", -3, -3); f.art:SetHeight(TOP - 3); f.art:Hide()
  f.shade = f:CreateTexture(nil, "BACKGROUND", nil, 3); f.shade:SetAllPoints(f.art); f.shade:SetColorTexture(0, 0, 0, 0.45); f.shade:Hide()
  f.fade = f:CreateTexture(nil, "BACKGROUND", nil, 4); f.fade:SetPoint("BOTTOMLEFT", f.art); f.fade:SetPoint("BOTTOMRIGHT", f.art); f.fade:SetHeight(18); f.fade:SetTexture(WHITE); f.fade:Hide()
  if CreateColor then pcall(f.fade.SetGradient, f.fade, "VERTICAL", CreateColor(0, 0, 0, 0.85), CreateColor(0, 0, 0, 0)) end
  f.title = fs(f, 14); f.title:SetPoint("TOPLEFT", PAD, -10)
  -- Le temps, les boss vaincus, tes gains : la course (ConfortCourse.lua)
  f.foot = fs(f, 15); f.foot:SetPoint("TOPLEFT", PAD, -31)
  f.count = fs(f, 12)
  f.gain = fs(f, 12, true); f.gain:SetPoint("TOPRIGHT", -PAD, -33)
  -- Survol de cette ligne : le détail de la course ; clic : les derniers donjons
  local r = CreateFrame("Button", nil, f)
  r:SetPoint("TOPLEFT", 6, -28); r:SetPoint("TOPRIGHT", -6, -28); r:SetHeight(24)
  r:RegisterForDrag("LeftButton"); r:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  r:SetScript("OnDragStart", function() if not ns:ConfortOn("dwLock") then f:StartMoving() end end)
  r:SetScript("OnDragStop", function() f:StopMovingOrSizing(); pin(true) end)
  r:SetScript("OnEnter", function(self)
    local list, rows
    if ns.RunDetails then list, rows = ns.RunDetails() end
    if not list then return end
    tipAbove(self); ns.TrTip(GameTooltip, "Ce donjon", 1, 0.82, 0)
    for _, e in ipairs(list) do
      if not e[2] then ns.TrAdd(GameTooltip, e[1], 0.3, 1, 0.4)
      elseif e[3] then GameTooltip:AddDoubleLine(ns.Tr(e[1]), e[2], 1, 0.82, 0, 1, 1, 1)
      else GameTooltip:AddDoubleLine(ns.Tr(e[1]), e[2], 0.8, 0.8, 0.8, 1, 1, 1) end
    end
    if #rows > 0 then GameTooltip:AddLine(" ") end
    for k = 1, math.min(6, #rows) do
      local x = rows[k].x
      GameTooltip:AddDoubleLine(ns.Tr(x.link) .. (x.n > 1 and " |cffffffffx" .. x.n .. "|r" or ""), ns.MoneyShort(rows[k].v), 1, 1, 1, 1, 1, 1)
    end
    if #rows > 6 then ns.TrAdd(GameTooltip, ns.N(#rows - 6, "autre objet", "autres objets"), 0.6, 0.6, 0.6) end
    ns.TrAdd(GameTooltip, "Clic : tes derniers donjons", 0.6, 0.6, 0.6)
    ns.TrAdd(GameTooltip, "Clic droit : nouvelle course", 0.6, 0.6, 0.6)
    GameTooltip:Show()
  end)
  r:SetScript("OnLeave", function() GameTooltip:Hide() end)
  r:SetScript("OnClick", function(_, button)
    GameTooltip:Hide()
    if button == "RightButton" then ns.DungeonNewRun() return end
    if ns.ShowDungeonRuns then ns:ShowDungeonRuns() end
  end)
  f.run = r
  f.rule = f:CreateTexture(nil, "ARTWORK"); f.rule:SetTexture(WHITE); f.rule:SetHeight(1); f.rule:SetPoint("TOPLEFT", PAD, -TOP); f.rule:SetPoint("TOPRIGHT", -PAD, -TOP)

  -- Fermer ; Maj + clic : ne plus l'ouvrir seule en entrant (réglage « Ouvrir la fenêtre du donjon en entrant »)
  local close = headBtn(f, "×", function()
    return ns:Opt("dungeonWindow") and "Fermer : elle revient à la prochaine instance (ou /wfo donjon). Maj + clic : ne plus l'ouvrir seule en entrant."
      or "Fermer. Elle ne s'ouvre plus seule en entrant : /wfo donjon pour l'ouvrir."
  end, function()
    state.closed = true; f:Hide()
    if ns:Opt("dungeonWindow") and IsShiftKeyDown and IsShiftKeyDown() then
      ns.opts.dungeonWindow = false
      ns.Notice("Fenêtre du donjon : elle ne s'ouvrira plus seule en entrant. /wfo donjon pour l'ouvrir ; Réglages › « Ouvrir la fenêtre du donjon en entrant » pour la remettre.")
    elseif ns:Opt("dungeonWindow") and ns.db and not ns.db.dungeonWinHint then
      -- Première fermeture : comment ne plus la voir s'ouvrir seule
      ns.db.dungeonWinHint = true
      ns.Notice("Fenêtre du donjon fermée : elle revient à la prochaine instance. Pour qu'elle ne s'ouvre plus seule : Maj + clic sur sa croix, ou Réglages › « Ouvrir la fenêtre du donjon en entrant ».")
    end
  end)
  close:SetPoint("TOPRIGHT", -6, -7)
  -- Replier / déplier (le titre, le temps et les boss vaincus restent)
  f.fold = headBtn(f, "–", function() return ns.db.dungeonWin and ns.db.dungeonWin.folded and "Déplier" or "Replier" end, function()
    ns.db.dungeonWin = ns.db.dungeonWin or {}
    ns.db.dungeonWin.folded = not ns.db.dungeonWin.folded
    ns:RefreshDungeonWindow()
  end)
  f.fold:SetPoint("RIGHT", close, "LEFT", 0, 0)
  -- Aile précédente / suivante (Stratholme vivante ou mort-vivante, Pic Rochenoire inférieur ou supérieur…)
  local function wingStep(dir)
    local list = wings(state.parent)
    if not list then return end
    state.wing = ((state.wing or 1) - 1 + dir) % #list + 1
    state.manual = true
    ns:RefreshDungeonWindow()
  end
  f.next = headBtn(f, "›", "Aile suivante", function() wingStep(1) end); f.next:SetPoint("RIGHT", f.fold, "LEFT", -4, 0)
  f.prev = headBtn(f, "‹", "Aile précédente", function() wingStep(-1) end); f.prev:SetPoint("RIGHT", f.next, "LEFT", 0, 0)
  f.btns = { close, f.fold, f.next, f.prev }
  -- Coin en bas à droite : tirer pour changer la taille (de 60 à 200 %, par pas de 10), pas quand elle est verrouillée
  local g = CreateFrame("Button", nil, f)
  g:SetSize(14, 14); g:SetPoint("BOTTOMRIGHT", -3, 3); g:SetFrameLevel((f:GetFrameLevel() or 1) + 5)
  g:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
  g:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
  g:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")
  local function cursorX()
    local x = GetCursorPosition and GetCursorPosition()
    local u = UIParent:GetEffectiveScale()
    return ns.isNum(x) and x / ((ns.isNum(u) and u > 0) and u or 1) or nil
  end
  g:SetScript("OnMouseDown", function(self)
    if ns:ConfortOn("dwLock") then return end
    self.x0, self.s0 = cursorX(), f:GetScale()
    if not (self.x0 and ns.isNum(self.s0)) then return end
    if not f.pinned then pin() end
    self:SetScript("OnUpdate", function()
      local x = cursorX()
      if not x then return end
      -- (largeur à l'écran : W × taille ; tirer de toute la largeur double la taille)
      local sc = math.floor((self.s0 + (x - self.x0) / W) * 10 + 0.5) / 10
      sc = math.max(0.6, math.min(2, sc))
      if math.abs(sc - f:GetScale()) > 0.001 then setScale(sc) end
    end)
  end)
  g:SetScript("OnMouseUp", function(self)
    self:SetScript("OnUpdate", nil)
    if not self.x0 then return end
    self.x0 = nil
    pin(true)
    ns:SetConfort("dwScale", math.floor(f:GetScale() * 100 + 0.5))
  end)
  g:SetScript("OnEnter", function(self) GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); ns.TrTip(GameTooltip, "Tirer pour changer la taille"); GameTooltip:Show() end)
  g:SetScript("OnLeave", function() GameTooltip:Hide() end)
  f.grip = g
  if ns.Theme and ns.Theme.onHover then ns.Theme.onHover(f, { close, f.fold, f.next, f.prev, g }) end
  f:Hide()
  return f
end

-- Couleurs du thème courant (le joueur peut changer de thème à tout moment)
local function paint()
  local s = S()
  tint(win.title, ACC()); tint(win.count, s.text); tint(win.gain, s.text)
  win.rule:SetVertexColor(s.border[1], s.border[2], s.border[3], 1)
  for _, b in ipairs(win.btns) do tint(b.t, s.muted) end
end

-- Ligne n° i, vide, à la hauteur y
local function line(i, y, h)
  local b = win.lines[i]
  if not b then b = makeLine(win); win.lines[i] = b end
  b:ClearAllPoints(); b:SetPoint("TOPLEFT", win, "TOPLEFT", PAD, -y); b:SetPoint("TOPRIGHT", win, "TOPRIGHT", -PAD, -y); b:SetHeight(h)
  b.id, b.entry, b.npc, b.drop, b.kills, b.est, b.extra, b.more, b.qid, b.fold = nil, nil, false, false, false, false, false, false, nil, false
  for _, t in ipairs({ b.icon, b.edge, b.rule, b.arrow, b.sel, b.sub, b.side }) do t:Hide() end
  local s = S()
  tint(b.text, s.text); tint(b.right, s.text); tint(b.sub, s.muted); tint(b.side, s.muted)
  raw(b.text, ""); raw(b.right, ""); raw(b.sub, ""); raw(b.side, "")
  b.text:ClearAllPoints(); b.right:ClearAllPoints()
  b:Show()
  return b
end
-- Titre de partie, un filet, et à droite ce qui la précise. key : la partie se replie d'un clic sur ce titre (petite
-- flèche à gauche : vers le bas dépliée, vers la droite repliée)
local function section(i, y, label, right, key)
  local b = line(i, y, ROW)
  local s = S()
  tint(b.text, ACC()); tint(b.right, s.muted)
  raw(b.text, ns.Tr(label)); raw(b.right, right)
  b.text:SetPoint("LEFT", key and 16 or 0, 0); b.right:SetPoint("RIGHT")
  if key then
    b.fold = key
    b.arrow:SetSize(11, 11)
    b.arrow:SetVertexColor(s.muted[1], s.muted[2], s.muted[3]); b.arrow:SetRotation(partFolded(key) and -math.pi / 2 or math.pi); b.arrow:Show()
    b.sel:SetVertexColor(1, 1, 1, 0.05)
  end
  b.rule:ClearAllPoints(); b.rule:SetPoint("LEFT", b.text, "RIGHT", 8, 0)
  if (right or "") ~= "" then b.rule:SetPoint("RIGHT", b.right, "LEFT", -8, 0) else b.rule:SetPoint("RIGHT") end
  b.rule:SetVertexColor(s.border[1], s.border[2], s.border[3], 1); b.rule:Show()
  return b
end
local function note(i, y, text) -- phrase seule, discrète
  local b = line(i, y, ROW)
  b.text:SetPoint("LEFT"); b.text:SetPoint("RIGHT")
  tint(b.text, S().muted); raw(b.text, text)
  return b
end
-- « 6 autres objets », « Réduire » : un clic déplie ou replie la partie ; rest : ce qui dépasse encore, déplié
local function more(i, y, key, n, rest)
  local b = note(i, y, state[key] and ns.Tr("Réduire") or ns.Tr(ns.N(n, "autre objet", "autres objets")))
  b.text:SetPoint("LEFT", 25, 0)
  local m = S().muted
  b.arrow:SetSize(15, 15)
  b.arrow:SetVertexColor(m[1], m[2], m[3]); b.arrow:SetRotation(state[key] and 0 or math.pi); b.arrow:Show() -- (vers le haut : replier)
  if state[key] and rest > 0 then
    b.right:SetPoint("RIGHT"); tint(b.right, S().muted); raw(b.right, ns.FrEn("et " .. ns.N(rest, "plus petit", "plus petits"), "and " .. rest .. " smaller"))
  end
  b.more = key
  b.sel:SetVertexColor(1, 1, 1, 0.05)
  return b
end
-- Quête sans récompense pour toi : sur deux lignes, l'icône des quêtes du jeu
local function questLine(i, y, q)
  local b = line(i, y, TALL)
  b.icon:ClearAllPoints(); b.icon:SetPoint("LEFT", 6, 0); b.icon:SetSize(16, 16)
  b.icon:SetTexture(q.progress == "à rendre" and "Interface\\GossipFrame\\ActiveQuestIcon" or "Interface\\GossipFrame\\AvailableQuestIcon"); b.icon:Show()
  b.right:SetPoint("TOPRIGHT", 0, -4)
  b.text:SetPoint("TOPLEFT", 36, -4); b.text:SetPoint("TOPRIGHT", b.right, "TOPLEFT", -8, 0)
  b.sub:ClearAllPoints(); b.sub:SetPoint("TOPLEFT", 36, -19); b.sub:SetPoint("TOPRIGHT", 0, -19); b.sub:Show()
  return b
end
-- Objet : sur deux lignes (big : le nom et le gain, dessous le boss et la chance) ou une seule
local function itemLine(i, y, x, big)
  local b = line(i, y, big and TALL or ROW)
  local size = big and 26 or 16
  b.icon:ClearAllPoints(); b.icon:SetPoint("LEFT", 1, 0); b.icon:SetSize(size, size); b.icon:SetTexture(iconOf(x.d.id)); b.icon:Show()
  local q = quality(x.d)
  b.edge:SetSize(size + 2, size + 2); b.edge:SetVertexColor(q[1], q[2], q[3], 0.9); b.edge:Show()
  if big then
    b.right:SetPoint("TOPRIGHT", 0, -4)
    b.text:SetPoint("TOPLEFT", size + 10, -4); b.text:SetPoint("TOPRIGHT", b.right, "TOPLEFT", -8, 0)
    b.side:ClearAllPoints(); b.side:SetPoint("TOPRIGHT", 0, -19); b.side:Show()
    b.sub:ClearAllPoints(); b.sub:SetPoint("TOPLEFT", size + 10, -19); b.sub:SetPoint("TOPRIGHT", b.side, "TOPLEFT", -8, 0); b.sub:Show()
  else
    b.right:SetPoint("RIGHT"); b.text:SetPoint("LEFT", size + 9, 0); b.text:SetPoint("RIGHT", b.right, "LEFT", -8, 0)
  end
  local wish = ns.Wishlist and ns:Wishlist()[x.d.id]
  local bis = x.gain and ns.IsRankBis and ns:IsRankBis(x.d.id)
  raw(b.text, itemName(x.d) .. (bis and "  |cff" .. hex(ACC()) .. "BiS|r" or "") .. (wish and STAR or ""))
  b.id, b.entry = x.d.id, x
  if x.npc then
    b.npc = x.npc
    local p, kills, est = nil, nil, nil
    if ns.DropChance then p, kills, est = ns.DropChance(x.npc, x.d.id) end
    b.drop, b.kills, b.est = p or false, kills or false, est or false
  end
  return b
end

-- Seules ces lignes changent chaque seconde, pas la fenêtre. Vrai si la course est montrée
local function paintFoot()
  if not (win and win:IsShown()) then return false end
  local left, right, done
  if ns.RunText then left, right, done = ns.RunText() end
  win.foot:SetShown(left ~= nil); win.gain:SetShown(left ~= nil); win.run:SetShown(left ~= nil)
  if not left then return false end
  raw(win.foot, left); raw(win.gain, right)
  if done then win.foot:SetTextColor(0.3, 1, 0.4) else tint(win.foot, S().text) end -- (terminé : le temps ne bouge plus)
  return true
end
ns.PaintRunFoot = paintFoot

-- Réal de Terremine (Reals.lua) : à partir du niveau 60, ce que ce boss t'a donné aujourd'hui, ou peut encore te donner
local function realText(b)
  if not (ns.RealGives and (UnitLevel("player") or 0) >= 60) then return nil end
  local got = ns:RealGot(b.npc)
  if got then return "Réal de Terremine déjà reçu aujourd'hui" end
  if ns:RealGives(b.npc, state.zid) then return "Réal de Terremine : pas encore reçu aujourd'hui" end
end

-- Boss montrés (Réglages › « Boss montrés ») : ceux qui restent d'abord, dans l'ordre du donjon ; un « + » déplie le reste
local function visibleBosses(all)
  local max = tonumber(ns:Confort("dwBossMax")) or 0
  if max <= 0 or #all <= max then return all, 0 end
  if state.allHeads then return all, -1 end
  local keep, n = {}, 0
  for k, b in ipairs(all) do if not (b.dead or b.absent) and n < max then keep[k], n = true, n + 1 end end
  for k, b in ipairs(all) do if not keep[k] and n < max then keep[k], n = true, n + 1 end end
  local out = {}
  for k, b in ipairs(all) do if keep[k] then out[#out + 1] = b end end
  return out, #all - #out
end
-- Bulle « +3 » (ou « – » pour replier) après les portraits
local moreBtn
local function moreHead()
  local m = moreBtn
  if m then return m end
  m = CreateFrame("Button", nil, win)
  m.ring = m:CreateTexture(nil, "BACKGROUND"); m.ring:SetTexture(MEDIA .. "circle"); m.ring:SetAllPoints()
  m.t = fs(m, 12); m.t:SetPoint("CENTER")
  m:SetScript("OnClick", function() state.allHeads = not state.allHeads; ns:RefreshDungeonWindow() end)
  m:SetScript("OnEnter", function(self)
    tipAbove(self); ns.TrTip(GameTooltip, state.allHeads and "Montrer moins de boss" or "Montrer tous les boss", 1, 0.82, 0); GameTooltip:Show()
  end)
  m:SetScript("OnLeave", function() GameTooltip:Hide() end)
  moreBtn = m
  return m
end
-- Les portraits des boss, en grille ou en liste. Renvoie la hauteur prise
local function showHeads(all, y)
  local list = ns:ConfortOn("dwBossList")
  local most = math.max(1, math.floor((W - 2 * PAD + 5) / (HEAD + 5)))
  local per = list and 1 or math.max(1, math.min(most, tonumber(ns:Confort("dwBossPerRow")) or most))
  -- (moins de portraits par rangée : plus grands, jusqu'à remplir la largeur)
  local size = list and 22 or math.min(46, math.floor((W - 2 * PAD + 5) / per) - 5)
  local rowH = list and 24 or (size + 6)
  local shown, hidden = visibleBosses(all)
  local s, a = S(), ACC()
  for k, b in ipairs(shown) do
    local h = win.heads[k]
    if not h then h = makeHead(win); win.heads[k] = h end
    h.npc, h.boss = b.npc, b
    h:ClearAllPoints()
    if list then
      h:SetSize(W - 2 * PAD, size); h:SetPoint("TOPLEFT", win, "TOPLEFT", PAD, -y - (k - 1) * rowH)
    else
      h:SetSize(size, size); h:SetPoint("TOPLEFT", win, "TOPLEFT", PAD + ((k - 1) % per) * (size + 5), -y - math.floor((k - 1) / per) * rowH)
    end
    h.disc:SetSize(size, size); h.glow:SetSize(size * 1.9, size * 1.9)
    h.check:SetSize(math.floor(size * 0.6), math.floor(size * 0.6))
    if ns.SetBossPortrait then pcall(ns.SetBossPortrait, h.face, b.npc) else h.face:SetTexture("Interface\\Icons\\INV_Misc_Bone_Skull_02") end
    if h.face.SetDesaturated then h.face:SetDesaturated(b.dead or b.absent or false) end
    h.face:SetAlpha((b.dead or b.absent) and 0.45 or 1)
    h.check:SetShown(b.dead)
    local rare = ns.IsRareBoss(b.npc)
    local up = not b.dead and not b.absent
    h.rare:SetShown(rare); h.rare:SetAlpha(up and 1 or 0.7)
    -- Cercle : cible du moment, améliorations pour toi, boss sauté (orange), rare
    local c = up and (state.focus == b.npc and a or #b.ups > 0 and { 0.3, 0.95, 0.4 } or b.skipped and { 1, 0.6, 0.25 } or rare and { 0.78, 0.83, 0.92 }) or s.border
    h.ring:SetVertexColor(c[1], c[2], c[3], 1)
    h.glow:SetVertexColor(c[1], c[2], c[3], 0.9); h.glow:Hide()
    h.wish:SetShown(up and b.wish and true or false); h.quest:SetShown(up and b.quest ~= nil)
    -- Infobulle : vaincu et quand, ses objets pour toi, et la chance qu'il en donne au moins un
    local at = b.dead and ns.RunBossTime and ns.RunBossTime(b.npc)
    local before = b.dead and not at and ns.RunBossBefore and ns.RunBossBefore(b.npc)
    h.state = b.dead and ns.Tr(before and "Vaincu avant ton arrivée" or "Vaincu") .. (at and " · " .. at or "") or ""
    h.real = realText(b) or false
    h.coin:SetShown(h.real and up and not rare and ns:RealGot(b.npc) == nil)
    h.tip = {}
    local any = up and #b.ups > 0 and ns.UpgradeChance and ns.UpgradeChance(b.npc, b.ups)
    if any then h.tip = { string.format("Chance qu'il fasse tomber au moins une de tes améliorations : %s.", ns.ChanceText(any)), "Taux de butin relevés sur Wowhead Forever." } end
    for _, x in ipairs(any and b.ups or {}) do
      if ns.DropChance and select(3, ns.DropChance(b.npc, x.d.id)) == "classic" then
        h.tip[2] = ns.FrEn("Taux en partie repris de Classic : Forever peut différer.", "Rates partly taken from Classic: Forever may differ.")
      end
    end
    -- Liste : le nom (gris une fois tombé) et l'heure, ou « sauté »
    h.name:SetShown(list); h.when:SetShown(list)
    if list then
      raw(h.name, b.name); if up then tint(h.name, b.skipped and { 1, 0.6, 0.25 } or s.text) else tint(h.name, s.muted) end
      raw(h.when, b.dead and (at or ns.Tr("vaincu")) or b.skipped and ns.Tr("sauté") or b.absent and ns.Tr("absent") or "")
      if b.skipped and up then tint(h.when, { 1, 0.6, 0.25 }) else tint(h.when, s.muted) end
    end
    h:Show()
  end
  for k = #shown + 1, #win.heads do win.heads[k]:Hide() end
  local n = #shown
  if hidden ~= 0 then
    local m = moreHead()
    m:ClearAllPoints()
    local k = n + 1
    if list then m:SetSize(size, size); m:SetPoint("TOPLEFT", win, "TOPLEFT", PAD, -y - (k - 1) * rowH)
    else m:SetSize(size, size); m:SetPoint("TOPLEFT", win, "TOPLEFT", PAD + ((k - 1) % per) * (size + 5), -y - math.floor((k - 1) / per) * rowH) end
    m.ring:SetVertexColor(s.border[1], s.border[2], s.border[3], 1); tint(m.t, s.muted)
    raw(m.t, hidden > 0 and ("+" .. hidden) or "–")
    m:Show()
    n = n + 1
  elseif moreBtn then moreBtn:Hide() end
  return n > 0 and math.ceil(n / per) * rowH or 0
end

local QUEST_STATE = { log = "|cff" .. GREEN .. "en cours|r", ok = "|cffffd100à prendre|r", pre = "|cffff9a3cpréalable à faire|r", low = "niveau trop bas" }
-- Taille et opacité choisies (Réglages › Donjons et raids)
function ns.DungeonWindowLook()
  if not win then return end
  local s, a = tonumber(ns:Confort("dwScale")) or 100, tonumber(ns:Confort("dwAlpha")) or 100
  setScale(math.max(0.6, math.min(2, s / 100))); win:SetAlpha(math.max(0.3, math.min(1, a / 100)))
  win.grip:SetShown(not ns:ConfortOn("dwLock"))
end
-- Nouvelle course (clic droit sur sa ligne) : le temps repart, les boss redeviennent à faire
function ns.DungeonNewRun()
  if not (ns.RunRestart and ns.RunRestart()) then return end
  state.killed = {}
  ns.Notice(ns.FrEn("Nouvelle course : le temps repart de zéro.", "New run: the timer starts over."))
  ns:RefreshDungeonWindow()
end
function ns:RefreshDungeonWindow()
  if not win or not state.zid then return end
  for _, b in ipairs(win.lines) do b:Hide() end
  paint()
  local list = wings(state.parent)
  state.zid = contentZone()
  local name = ns.InstanceName and ns.InstanceName(state.zid) or "Donjon"
  -- Titre sans l'abréviation (« Pic Rochenoire supérieur (UBRS) ») : il tient à côté des boutons
  win.title:SetText((tostring(name):gsub("%s*%b()%s*$", "")))
  win.title:SetPoint("TOPRIGHT", list and -94 or -50, -10)
  win.prev:SetShown(list ~= nil); win.next:SetShown(list ~= nil)
  local folded = ns.db.dungeonWin and ns.db.dungeonWin.folded and true or false
  win.fold.t:SetText(folded and "+" or "–")
  local all, mine, quests, forGroup, nGroup, trash, over, qcount = build(state.zid)
  -- Image du donjon en fond (réglage) : celle de la liste des donjons (HubPerso.lua)
  local pic = ns:ConfortOn("dwPicture") and ns._InstParts and ns._InstParts.art and ns._InstParts.art(win.art, state.zid, W, TOP) or false
  win.art:SetShown(pic and true or false); win.shade:SetShown(pic and true or false); win.fade:SetShown(pic and true or false)
  -- Boss rares à part : absents, ils ne manquent pas ; vaincus, ils s'ajoutent (« 5 / 7 +1 »)
  local nDead, nBoss, nRare = 0, 0, 0
  for _, b in ipairs(all) do
    local d = b.dead and 1 or 0
    if ns.IsRareBoss(b.npc) then nRare = nRare + d else nBoss, nDead = nBoss + 1, nDead + d end
  end
  local run = paintFoot()
  win.count:ClearAllPoints()
  if run then win.count:SetPoint("BOTTOMLEFT", win.foot, "BOTTOMRIGHT", 14, 1) else win.count:SetPoint("TOPLEFT", PAD, -33) end
  raw(win.count, #all > 0 and string.format("|cff%sBoss|r %d / %d", hex(S().muted), nDead, nBoss) .. (nRare > 0 and " +" .. nRare .. ns.RareMark(14) or "") or "")
  -- Spé pour laquelle les gains sont calculés (celle de ce personnage, suivie quand elle change)
  local profile, pkey = ns:GetProfile()
  state.profileKey = pkey
  win.rule:SetShown(not folded)
  local y, i = TOP + 9, 0
  if folded then
    showHeads({}, y); win:SetHeight(TOP + 2)
    if not win.pinned then pin() end
    return
  end
  -- Les boss : leur titre dit combien ont encore un objet pour toi ; repliés, les portraits partent
  local forMe = 0
  for _, b in ipairs(all) do if not b.dead and #b.ups > 0 then forMe = forMe + 1 end end
  local noBoss, noMine, noQuests = partFolded("boss"), partFolded("mine"), partFolded("quests")
  if #all > 0 then
    y = y - 4
    i = i + 1; section(i, y, "Boss", forMe > 0 and ns.FrEn(forMe .. " pour toi", forMe .. " for you") or "", "boss"); y = y + ROW + 3
  end
  if noBoss then showHeads({}, y) else y = y + showHeads(all, y) end

  -- Ce qui t'améliore, le plus gros gain d'abord : seulement ce qui peut encore tomber
  y = y + 2
  i = i + 1
  section(i, y, "Pour toi", noMine and ns.Tr(ns.N(#mine, "objet", "objets")) or ns.Tr(ns.SpecOnly and ns.SpecOnly(profile.name) or profile.name or ""), "mine")
  y = y + ROW + 1
  for k, x in ipairs(noMine and {} or mine) do
    if k > (state.allMine and ALL_MINE or MAX_MINE) then break end
    i = i + 1
    -- (le boss visé parmi ceux qui le donnent : c'est lui qui est écrit)
    local aim = false
    for _, n in ipairs(x.npcs) do if state.focus and n == state.focus then x.npc, aim = n, true end end
    local lot = x.boss > 1 and not aim
    local b = itemLine(i, y, x, true)
    raw(b.right, string.format("|cff%s+%.1f|r", GREEN, x.gain))
    raw(b.side, b.drop and (lot and x.varies and ns.FrEn("jusqu'à ", "up to ") or "") .. chanceText(b.drop, b.est) or "")
    raw(b.sub, (lot and ns.FrEn(x.boss .. " boss", x.boss .. " bosses") or ns.NpcName(x.npc) or ns.Tr("Monstres de l'instance")) .. (not lot and ns.IsRareBoss(x.npc) and " " .. ns.RareMark(13) or "")
      .. (x.group and #x.group > 0 and " · " .. ns.FrEn("aussi", "also") .. " " .. groupText(x.group, 2, true) or ""))
    if state.focus and state.focus == x.npc then local a = ACC(); b.sel:SetVertexColor(a[1], a[2], a[3], 0.16); b.sel:Show() end
    y = y + TALL
  end
  if not noMine and #mine > MAX_MINE then i = i + 1; more(i, y, "allMine", #mine - MAX_MINE, #mine - ALL_MINE); y = y + ROW end
  if not noMine and #mine == 0 then
    local had = false
    for _, b in ipairs(all) do had = had or #b.ups > 0 end
    i = i + 1; note(i, y, ns.Tr(over and "Donjon terminé : plus rien pour toi ici." or had and "Tes boss sont vaincus : plus rien à gagner ici." or "Rien de mieux que ton équipement ici.")); y = y + ROW
  end

  -- Ce qui ne t'améliore pas mais sert à d'autres membres du groupe : une ligne par objet (le boss : au survol) ; à part, ce
  -- que donnent les monstres du donjon
  local function groupList(list, label, right, key, max, part)
    if #list == 0 then return end
    y = y + 5
    local off = partFolded(part)
    i = i + 1; section(i, y, label, off and ns.Tr(ns.N(#list, "objet", "objets")) or right, part); y = y + ROW + 1
    if off then return end
    for k, x in ipairs(list) do
      if k > (state[key] and ALL_GROUP or max) then break end
      i = i + 1
      for _, n in ipairs(x.npcs) do if state.focus and n == state.focus then x.npc = n end end
      local b = itemLine(i, y, x)
      raw(b.right, groupText(x.group, 1))
      if state.focus and state.focus == x.npc then local a = ACC(); b.sel:SetVertexColor(a[1], a[2], a[3], 0.16); b.sel:Show() end
      y = y + ROW
    end
    if #list > max then i = i + 1; more(i, y, key, #list - max, #list - ALL_GROUP); y = y + ROW end
  end
  local who = ns.FrEn(nGroup .. " avec l'addon", nGroup .. " with the addon")
  groupList(forGroup, "Pour le groupe", who, "allGroup", MAX_GROUP, "group")
  groupList(trash, "Pour le groupe, sur les monstres", #forGroup == 0 and who or "", "allTrash", MAX_TRASH, "trash")

  -- Quêtes dont la récompense t'améliore : la quête et son état, dessous la récompense (chez qui, et quoi faire : au survol).
  -- Réglage « Toutes les quêtes du donjon » : toutes celles pas encore rendues, et le compte (prises ou rendues / toutes)
  local allQ = ns:ConfortOn("dwAllQuests")
  if #quests > 0 or (allQ and qcount.n > 0) then
    y = y + 5
    i = i + 1
    section(i, y, "Quêtes", allQ and (qcount.got .. "/" .. qcount.n) or (noQuests and tostring(#quests)) or nil, "quests")
    y = y + ROW + 1
    if not noQuests and #quests == 0 then i = i + 1; note(i, y, ns.Tr("Toutes les quêtes du donjon sont prises ou rendues.")); y = y + ROW end
    local maxQ = allQ and state.allQuests and 30 or MAX_QUESTS
    for k, q in ipairs(noQuests and {} or quests) do
      if k > maxQ then break end
      local x = q.ups[1]
      i = i + 1
      local b = x and itemLine(i, y, x, true) or questLine(i, y, q)
      raw(b.text, q.name)
      raw(b.right, q.state == "log" and q.progress and "|cff" .. GREEN .. ns.Tr(q.progress) .. "|r" or ns.Tr(QUEST_STATE[q.state] or " "))
      -- En cours : ce qu'il reste et sur quel boss ; sinon la récompense
      local todo = q.next and ((q.boss and ns.NpcName(q.boss) and (ns.NpcName(q.boss) .. " · ") or "") .. q.next) or nil
      if x then raw(b.sub, todo or itemName(x.d)); raw(b.side, string.format("|cff%s+%.1f|r", GREEN, x.gain))
      else raw(b.sub, todo or (q.progress == "à rendre" and ns.Tr("À rendre en sortant")) or (q.state ~= "log" and ns.isStr(q.npcName) and (ns.Tr("Donnée par") .. " " .. q.npcName)) or "") end
      local tip = { q.name }
      if q.obj and q.obj ~= "" then tip[#tip + 1] = q.obj end
      if q.npcName then tip[#tip + 1] = ns.Tr("Donnée par") .. " " .. q.npcName .. (q.npcZone and ns.ZoneName and (" (" .. (ns.ZoneName(q.npcZone) or "?") .. ")") or "") end
      for _, pq in ipairs(q.preNames or {}) do if not pq.done then tip[#tip + 1] = ns.FrEn("Préalable : ", "Prerequisite: ") .. pq.name end end
      b.extra = tip
      b.qid = q.qid
      y = y + TALL
    end
    if not noQuests and allQ and #quests > MAX_QUESTS then
      i = i + 1; local b = more(i, y, "allQuests", #quests - MAX_QUESTS, 0)
      if not state.allQuests then raw(b.text, ns.Tr(ns.N(#quests - MAX_QUESTS, "autre quête", "autres quêtes"))) end
      y = y + ROW
    end
  end
  win:SetHeight(y + 9)
  if not win.pinned then pin() end
end

---------------------------------------------------------------------------
-- Alerte avant un boss : en ciblant (ou survolant) un boss encore en vie, hors combat, qui peut faire tomber une
-- amélioration pour toi : bandeau en haut de l'écran avec l'objet et le gain, un son, et sa ligne mise en avant.
-- Une seule fois par boss et par instance. Réglage « Alerte avant un boss ».
---------------------------------------------------------------------------
local alert
local function makeAlert()
  local a = CreateFrame("Frame", "WFOBossAlert", UIParent, "TooltipBackdropTemplate")
  if ns.Theme and ns.Theme.hud then ns.Theme.hud(a) end -- (style Battle.net)
  a:SetSize(340, 48); a:SetPoint("TOP", UIParent, "TOP", 0, -150); a:SetFrameStrata("HIGH")
  a.edge = a:CreateTexture(nil, "ARTWORK"); a.edge:SetSize(30, 30); a.edge:SetPoint("LEFT", 9, 0)
  a.icon = a:CreateTexture(nil, "ARTWORK", nil, 1); a.icon:SetSize(28, 28); a.icon:SetPoint("CENTER", a.edge); a.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  -- (22/12/2026, plus fine : le boss et combien d'améliorations, dessous la meilleure)
  a.kicker = fs(a, 12, true); a.kicker:SetPoint("TOPRIGHT", -11, -10)
  a.title = fs(a, 14); a.title:SetPoint("TOPLEFT", a.edge, "TOPRIGHT", 10, 1); a.title:SetPoint("RIGHT", a.kicker, "LEFT", -8, 0)
  a.line = fs(a, 12); a.line:SetPoint("TOPLEFT", a.title, "BOTTOMLEFT", 0, -2); a.line:SetPoint("RIGHT", -11, 0)
  a:SetScript("OnUpdate", function(self, dt)
    self.t = (self.t or 0) + dt
    local left = (self.dur or 8) - self.t
    if left <= 0 then self:Hide() elseif left < 1 then self:SetAlpha(left)
    elseif self.t < 0.25 and ns.Motion.On() then self:SetAlpha(self.t / 0.25) else self:SetAlpha(1) end
  end)
  a:Hide()
  return a
end
local function showAlert(boss)
  alert = alert or makeAlert()
  local s, ac, x = S(), ACC(), boss.ups[1]
  local q = quality(x.d)
  alert.edge:SetColorTexture(q[1], q[2], q[3], 1)
  alert.icon:SetTexture(iconOf(x.d.id))
  tint(alert.kicker, ac)
  raw(alert.kicker, #boss.ups > 1 and ns.FrEn(#boss.ups .. " améliorations", #boss.ups .. " upgrades") or ns.FrEn("1 amélioration", "1 upgrade"))
  tint(alert.title, s.text)
  alert.title:SetText(ns.NpcName(boss.npc) or "")
  tint(alert.line, s.text)
  local p, est
  if ns.DropChance then local _; p, _, est = ns.DropChance(boss.npc, x.d.id) end
  alert.line:SetText(itemName(x.d) .. string.format("   |cff%s+%.1f|r", GREEN, x.gain)
    .. (p and string.format(est == "classic" and "  |cff%s%s|r" or "  |cff%s%s de chance|r", hex(s.muted), chanceText(p, est)) or string.format("  |cff%s(+%.0f %%)|r", hex(s.muted), x.pct or 0)))
  alert.t, alert.dur = 0, 8
  alert:SetAlpha(ns.Motion.On() and 0 or 1); alert:Show()
  if PlaySound then pcall(PlaySound, (SOUNDKIT and SOUNDKIT.RAID_WARNING) or 8959, "Master") end
end
state.alerted = state.alerted or {}
local function checkBossAlert(unit)
  if not state.parent or not ns:Opt("bossAlert") then return end
  if InCombatLockdown and InCombatLockdown() then return end
  local npc = npcOf(unit)
  if not npc or state.killed[npc] then return end
  -- Déjà signalé et déjà mis en avant : rien à refaire à chaque survol
  if state.alerted[npc] and state.focus == npc then return end
  -- Monstre ordinaire (presque tous les survols) : sortie immédiate, lue dans l'index (aucun score calculé)
  local okI, index = pcall(ns.InstanceIndex, ns)
  local z = okI and type(index) == "table" and index[state.zid]
  if not (z and z.bosses[npc]) then return end
  local okD, dead = pcall(UnitIsDead, unit)
  if okD and dead == true then return end
  -- Ses objets sont déjà triés par gain (InstanceContent, en cache) : pas besoin de refaire toute la fenêtre
  local okC, groups = pcall(ns.InstanceContent, ns, state.zid)
  local ups = {}
  for _, g in ipairs(okC and type(groups) == "table" and groups or {}) do
    if g.kind == "boss" and g.npc == npc then ups = upgradesOf(g.items); break end
  end
  if #ups == 0 then return end
  if state.focus ~= npc then state.focus = npc; if win and win:IsShown() then ns:RefreshDungeonWindow() end end
  if not state.alerted[npc] then state.alerted[npc] = true; showAlert({ npc = npc, ups = ups }) end
end
ns._DungeonBossAlert = checkBossAlert

-- Joueur en fantôme : il court vers son corps, l'instance n'est pas finie
local GHOST_KEEP = 30 * 60 -- une instance vide se réinitialise au bout d'une demi-heure
local function isGhost()
  if not UnitIsGhost then return false end
  local ok, g = pcall(UnitIsGhost, "player")
  return ok and not (issecretvalue and issecretvalue(g)) and g == true
end

-- Entrée et sortie d'instance, aile, boss vaincus
local function update(force)
  local parent, zone, iname = parentZone()
  if not parent then
    -- Vraie sortie (pas un changement de zone dehors). En fantôme : boss vaincus, alertes, aile et fermeture gardés
    if state.parent then
      local ghost = isGhost()
      if ns.RunLeave then pcall(ns.RunLeave, ghost) end
      if ns.GroupBossLeave then ns.GroupBossLeave() end
      if ghost then state.leftAt = GetTime()
      else
        state.killed, state.closed, state.manual, state.zone = {}, false, false, nil
        state.byHand, state.leftAt = false, nil
      end
    end
    state.zid, state.parent = nil, nil
    if win then win:Hide() end
    if force then ns.Print("Tu n'es pas dans un donjon connu de la base.") end
    return
  end
  local fresh = false
  -- Nouvelle instance : on repart de zéro (boss vaincus, fenêtre fermée, aile choisie)
  local key = parent .. ":" .. tostring(iname)
  local back = state.leftAt -- retour d'une course au cadavre
  state.leftAt = nil
  if state.zone ~= key or (back and GetTime() - back > GHOST_KEEP) then
    state.zone, state.killed, state.closed, state.manual = key, {}, false, false
    state.byHand = false
    state.alerted, state.focus = {}, nil
    state.allMine, state.allGroup, state.allTrash, state.allHeads, state.allQuests = false, false, false, false, false
    state.copy, state.recheck = nil, false
    -- (here : aile du dernier lieu reconnu ; sure : le lieu où tu es la dit ; at : celle où tu es, même si tu en regardes une autre)
    state.sure = placeWing(parent)
    state.here, fresh = state.sure, true
    state.wing = state.sure or gateWing(parent) or wingFromText(parent, iname) or wingFromText(parent, GetSubZoneText and GetSubZoneText())
      or wingBySize(parent) or 1
    state.at = state.wing
  elseif back then state.recheck = true end
  state.parent = parent
  state.zid = contentZone()
  if ns.RunEnter then
    -- (course reprise après /reload : les boss déjà vaincus le restent, et l'aile où tu en étais si le lieu ne la dit pas)
    local ok, kept, zid = pcall(ns.RunEnter, key, wingZone(state.at), state.sure ~= nil)
    for npc in pairs(ok and type(kept) == "table" and kept or {}) do state.killed[npc] = true end
    for n, w in ipairs(ok and fresh and zid and wings(parent) or {}) do if w.zid == zid then state.wing, state.at = n, n; state.zid = contentZone() end end
  end
  if not fresh then ns._DungeonPlace() end
  -- Boss tombés sans toi (arrivé en route, interface rechargée, mort entre-temps) : demandés au groupe
  if (fresh or back) and ns.GroupBossAsk then ns.GroupBossAsk() end
  if force then state.closed, state.byHand = false, true end
  -- Pas d'ouverture seule en entrant (réglage coupé) : seulement sur demande, boss et alertes suivis quand même
  if not ns:Opt("dungeonWindow") and not state.byHand then
    if win then win:Hide() end
    pcall(ns.InstanceContent, ns, state.zid) -- liste et noms des boss préparés maintenant, pas au premier combat
    return
  end
  if state.closed then return end
  if not win then win = create(); ns.DungeonWindowLook() end
  win:Show()
  ns:RefreshDungeonWindow()
end
ns.UpdateDungeonWindow = function(_, force) update(force) end
ns._DungeonState = state
ns._DungeonBuild = build -- (tests)

-- Dans un donjon ou un raid, /wfo et la touche de FORGEVER ouvrent la fiche de cette instance (option « wfoDungeon ») ;
-- la fenêtre déjà ouverte se ferme comme d'habitude. Rend true quand la fiche a été ouverte.
ns.HereInstance = parentZone -- (le donjon ou le raid où tu es : sa zone, ou nil dehors)
function ns.OpenHereDungeon()
  if not (ns.ConfortOn and ns:ConfortOn("wfoDungeon")) then return false end
  if ns.IsHubShown and ns:IsHubShown() then return false end
  local ok, inside, kind = pcall(IsInInstance)
  if not (ok and inside and (kind == "party" or kind == "raid")) then return false end
  local zid = state.zid or parentZone()
  if not (zid and ns._OpenInstance and ns.INSTANCE_INFO and ns.INSTANCE_INFO[zid]) then return false end
  ns._OpenInstance(zid, "boss")
  return true
end

-- Fenêtre à refaire : tout de suite si elle est affichée, à la fin du combat sinon (rien si elle est cachée :
-- elle se refait à l'ouverture)
local dirty = false
local function refreshSoon()
  dirty = true
  if not (InCombatLockdown and InCombatLockdown()) and win and win:IsShown() then dirty = false; ns:RefreshDungeonWindow() end
end
ns.DungeonWindowSoon = refreshSoon

-- Retour d'une course au cadavre : si l'instance a été réinitialisée entre-temps, ses boss sont de nouveau en vie. Le
-- GUID d'une créature dit dans quelle copie de l'instance on est (5e partie) ; contrôlé une fois par retour.
local function checkCopy(unit)
  if state.copy and not state.recheck then return end
  local guid = ns.SafeGUID and ns.SafeGUID(unit)
  if not guid then return end
  local kind, _, _, _, copy = strsplit("-", guid)
  if kind ~= "Creature" or not copy then return end
  local other = state.recheck and state.copy and state.copy ~= copy
  if ns.RunCopy and ns.RunCopy(copy) then other = true end
  if ns.InstanceCopySeen then ns.InstanceCopySeen(copy) end
  state.copy, state.recheck = copy, false
  if other then
    state.killed, state.alerted, state.focus = {}, {}, nil
    refreshSoon()
  end
end

-- Passage dans une autre aile : la fenêtre et la course la suivent. Une aile regardée à la main (flèches) le reste, sauf si
-- tu entres dans un lieu de l'autre aile (placed : lieu reconnu, pas seulement une créature)
local function goWing(n, placed)
  local moved = placed and state.here ~= nil and state.here ~= n
  if placed then state.here = n end
  state.at = n
  if ns.RunWing then pcall(ns.RunWing, wingZone(n)) end
  if state.manual and not moved then return end
  state.manual = false
  if state.wing == n then return end
  state.wing = n; state.zid = contentZone() -- suivie même sans fenêtre (alertes)
  state.focus, state.allMine, state.allGroup, state.allTrash = nil, false, false, false
  refreshSoon()
end
local function checkPlace()
  if not state.parent then return end
  state.sure = placeWing(state.parent)
  if state.sure then goWing(state.sure, true) end
end
ns._DungeonPlace = checkPlace

-- Boss ou monstre propre à une aile, vu (barre de vie), ciblé ou survolé : bascule sur son aile, quand le lieu ne la dit
-- pas déjà (sauf choix fait à la main). Le Pic Rochenoire n'a qu'une carte pour ses deux parties : seuls ses occupants disent où l'on est.
local function checkUnit(unit)
  if not state.parent then return end
  checkCopy(unit)
  if state.sure then return end
  local list = wings(state.parent)
  local npc = list and npcOf(unit)
  if not npc then return end
  local wz = ns.WingOfCreature and ns.WingOfCreature(state.parent, npc)
  if not wz then return end
  for n, w in ipairs(list) do
    if w.zid == wz and (state.at ~= n or state.wing ~= n) then goWing(n) end
  end
end

-- Boss vaincus : fin de combat réussie (son numéro, sinon son nom), mort annoncée par le jeu, boss mort en cible ou au
-- survol, boss fouillé. Plusieurs signes, car un boss rare n'a pas toujours de combat numéroté.
-- (Pas de journal de combat : le jeu interdit aux addons de s'y abonner et bloque l'addon qui essaie.)
local function markKilled(npc)
  if not npc or state.killed[npc] then return end
  state.killed[npc] = true
  if ns._InstMapKill then ns._InstMapKill(npc) end
  if ns.RunBoss then pcall(ns.RunBoss, npc, ns.WingOfCreature and ns.WingOfCreature(state.parent, npc) or state.zid) end
  if ns.GroupBossDown then ns.GroupBossDown() end
  refreshSoon()
end
ns._DungeonKilled = function(npc) return state.parent and state.killed[npc] and true or false end -- (carte du donjon)
-- Boss de cette instance, toutes ailes comprises ?
local function bossHere(npc)
  local index = npc and state.parent and ns.InstanceIndex and ns:InstanceIndex()
  for _, w in ipairs(index and (wings(state.parent) or { { zid = state.parent } }) or {}) do
    if index[w.zid] and index[w.zid].bosses[npc] then return true end
  end
  return false
end
-- Boss vaincu sans toi, dit par un membre du groupe (DungeonShare.lua). at : l'heure de sa mort, nil si personne ne la sait
function ns.DungeonTold(npc, at)
  if not state.parent or state.killed[npc] or not bossHere(npc) then return end
  state.killed[npc] = true
  if ns._InstMapKill then ns._InstMapKill(npc) end
  if ns.RunTold then pcall(ns.RunTold, npc, ns.WingOfCreature and ns.WingOfCreature(state.parent, npc) or state.zid, at) end
  refreshSoon()
end
local function deadUnit(unit)
  if not state.parent or not (UnitExists and UnitExists(unit)) then return end
  local ok, dead = pcall(UnitIsDead, unit)
  if ok and dead == true then
    local npc = npcOf(unit)
    if bossHere(npc) then markKilled(npc) end
  end
end
local function deadGUID(guid)
  local npc = npcIn(guid)
  if bossHere(npc) then markKilled(npc) end
end
-- Corps fouillé : le jeu dit de qui vient chaque objet
local function looted()
  if not state.parent then return end
  for i = 1, GetLootSourceInfo and GetNumLootItems and GetNumLootItems() or 0 do
    local ok, guid = pcall(GetLootSourceInfo, i)
    if ok then deadGUID(guid) end
  end
end
local function killedByName(name)
  if not state.parent or not ns.isStr(name) then return end
  local f = fold(name)
  -- Toutes les ailes (index seul, aucun gain recalculé en plein combat)
  local index = ns.InstanceIndex and ns:InstanceIndex() or {}
  for _, w in ipairs(wings(state.parent) or { { zid = state.parent } }) do
    for npc in pairs(index[w.zid] and index[w.zid].bosses or {}) do
      local n = ns.NpcName(npc)
      if n and fold(n) == f then markKilled(npc) end
    end
  end
end
ns._DungeonKilledByName = killedByName
-- Combat gagné : le numéro du jeu d'abord, le même dans toutes les langues ; le nom pour un combat inconnu de la base
local function won(enc, name)
  if not state.parent then return end
  local npc = ns.isNum(enc) and ns.ENCOUNTER_BOSS and ns.ENCOUNTER_BOSS[enc]
  if not npc then return killedByName(name) end
  for _, other in ipairs(ns.ENCOUNTER_ALSO and ns.ENCOUNTER_ALSO[enc] or {}) do markKilled(other) end
  markKilled(npc)
end

-- Spé changée (talents lus après l'entrée dans l'instance, double spé, choix dans la fenêtre de l'addon) : gains
-- recalculés pour la nouvelle spé, une fois les caches de l'addon remis à zéro (hors combat)
local function specChanged()
  if not (win and win:IsShown() and C_Timer) then return end
  C_Timer.After(1.5, function()
    if not (win and win:IsShown()) then return end
    if InCombatLockdown and InCombatLockdown() then dirty = true return end
    local _, key = ns:GetProfile()
    if key ~= state.profileKey then ns:RefreshDungeonWindow() end
  end)
end
ns._DungeonSpecChanged = specChanged

local ev = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_ENTERING_WORLD", "ZONE_CHANGED_NEW_AREA", "ZONE_CHANGED", "ZONE_CHANGED_INDOORS", "PLAYER_TARGET_CHANGED", "UPDATE_MOUSEOVER_UNIT",
  "ENCOUNTER_END", "BOSS_KILL", "UNIT_DIED", "LOOT_OPENED", "PLAYER_EQUIPMENT_CHANGED", "PLAYER_REGEN_ENABLED", "PLAYER_TALENT_UPDATE",
  "CHARACTER_POINTS_CHANGED", "ACTIVE_TALENT_GROUP_CHANGED", "PLAYER_SPECIALIZATION_CHANGED", "NAME_PLATE_UNIT_ADDED", "PLAYER_LEAVING_WORLD" }) do
  pcall(ev.RegisterEvent, ev, e)
end
ev:SetScript("OnEvent", function(_, e, a1, a2, a3, a4, a5)
  if e == "PLAYER_TALENT_UPDATE" or e == "CHARACTER_POINTS_CHANGED" or e == "ACTIVE_TALENT_GROUP_CHANGED"
    or e == "PLAYER_SPECIALIZATION_CHANGED" then
    specChanged()
  elseif e == "PLAYER_ENTERING_WORLD" or e == "ZONE_CHANGED_NEW_AREA" then
    pcall(watchGate)
    -- (connexion dans une instance : après le classement préparé en arrière-plan, pas tout d'un coup dans une image)
    if C_Timer and C_Timer.After then
      C_Timer.After(2, function()
        if ns.AfterRankIndex then ns:AfterRankIndex(function() pcall(update) end) else pcall(update) end
      end)
    else pcall(update) end
  elseif e == "PLAYER_LEAVING_WORLD" then if outside() then pcall(readGate) end
  elseif e == "ZONE_CHANGED" or e == "ZONE_CHANGED_INDOORS" then pcall(checkPlace)
  elseif e == "PLAYER_TARGET_CHANGED" then pcall(checkUnit, "target"); pcall(deadUnit, "target"); pcall(checkBossAlert, "target")
  elseif e == "UPDATE_MOUSEOVER_UNIT" then pcall(checkUnit, "mouseover"); pcall(deadUnit, "mouseover"); pcall(checkBossAlert, "mouseover")
  elseif e == "NAME_PLATE_UNIT_ADDED" then if state.parent and ns.isStr(a1) then pcall(checkUnit, a1) end
  elseif e == "ENCOUNTER_END" then
    if a5 == 1 then pcall(won, a1, a2) end
  elseif e == "BOSS_KILL" then pcall(won, a1, a2)
  elseif e == "UNIT_DIED" then if state.parent then pcall(deadGUID, a1) end
  elseif e == "LOOT_OPENED" then pcall(looted)
  elseif e == "PLAYER_EQUIPMENT_CHANGED" then
    dirty = true
    if not (InCombatLockdown and InCombatLockdown()) and win and win:IsShown() and C_Timer then
      C_Timer.After(1, function() if dirty then dirty = false; ns:RefreshDungeonWindow() end end)
    end
  elseif e == "PLAYER_REGEN_ENABLED" then
    pcall(deadUnit, "target")
    if dirty and win and win:IsShown() then dirty = false; ns:RefreshDungeonWindow() end
  end
end)
end)
