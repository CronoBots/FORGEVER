local ADDON, ns = ...

-- Donjons et raids : niveaux, butin par boss, quêtes, ouverture ; objets des prochaines mises à jour.
-- Niveaux : guide des donjons de Classic ; nouveaux donjons de Forever : liste officielle de Blizzard
-- (forum EU, après la correction de Krol'dok). Ouvertures : feuille de route officielle (raids le 9 décembre 2026).

local LATER = "9999-12-31" -- objets des mises à jour suivantes, sans date annoncée (voir tools/gen_items.py)
ns.LATER_DATE = LATER

-- zone = { niveau min, niveau max, joueurs, nom de secours }
ns.INSTANCE_INFO = {
  [2437] = { 13, 18, 5, "Gouffre de Ragefeu" },
  [16919] = { 13, 18, 5, "La salle des Thanes" },
  [16611] = { 15, 20, 5, "Ruines de Lordaeron" },
  [718] = { 17, 24, 5, "Cavernes des Lamentations" },
  [1581] = { 17, 26, 5, "Les Mortemines" },
  [209] = { 22, 30, 5, "Donjon d'Ombrecroc" },
  [16732] = { 24, 29, 5, "Excavations : les Paluns" },
  [719] = { 24, 32, 5, "Profondeurs de Brassenoire" },
  [717] = { 24, 32, 5, "La Prison" },
  [16544] = { 28, 33, 5, "Cité de Dalaran" },
  [721] = { 29, 38, 5, "Gnomeregan" },
  [491] = { 29, 38, 5, "Kraal de Tranchebauge" },
  [796] = { 34, 45, 5, "Monastère Écarlate" },
  [16550] = { 35, 40, 5, "La cité Submergée" },
  [722] = { 37, 46, 5, "Souilles de Tranchebauge" },
  [16842] = { 40, 45, 5, "Bastion Krol'dok" },
  [1337] = { 41, 51, 5, "Uldaman" },
  [1176] = { 44, 54, 5, "Zul'Farrak" },
  [2100] = { 46, 55, 5, "Maraudon" },
  [16620] = { 48, 53, 5, "Prison d'Alcaz" },
  [1477] = { 50, 56, 5, "Le temple d'Atal'Hakkar" },
  [1584] = { 52, 60, 5, "Profondeurs de Rochenoire" },
  [1583] = { 55, 60, 5, "Pic Rochenoire" },
  [2557] = { 55, 60, 5, "Hache-Tripes" },
  [16554] = { 55, 60, 5, "Repaire des Noiregueules" },
  [2017] = { 58, 60, 5, "Stratholme" },
  [2057] = { 58, 60, 5, "Scholomance" },
  [16667] = { 58, 60, 5, "La terrasse du Façonneur" },
  [2159] = { 60, 60, 40, "Repaire d'Onyxia" },
  [2717] = { 60, 60, 40, "Cœur du Magma" },
  [2677] = { 60, 60, 40, "Repaire de l'Aile noire" },
  [1977] = { 60, 60, 20, "Zul'Gurub" },
  [3429] = { 60, 60, 20, "Ruines d'Ahn'Qiraj" },
  [3428] = { 60, 60, 40, "Temple d'Ahn'Qiraj" },
  [3456] = { 60, 60, 40, "Naxxramas" },
}

-- Ouvertures annoncées (feuille de route officielle) : priment sur les objets (une quête liée peut être déjà ouverte)
ns.INSTANCE_OPEN = { [2159] = "2026-12-09" }

-- Raids annoncés dont le butin n'est pas encore dans les fichiers du jeu
ns.ANNOUNCED_RAIDS = {
  { name = "Profondeurs des tertres", size = 10, date = "2026-12-09", where = "Mont Hyjal" },
  { name = "Sommet d'Hyjal", size = 20, date = "2026-12-09", where = "Mont Hyjal" },
}

-- « dès le 09/12 » ou « date non annoncée »
function ns.OpenDateText(d)
  local dt = type(d) == "table" and d.date or d
  if not dt then return "disponible" end
  if dt == LATER then return "prochaine mise à jour (date non annoncée)" end
  local y, m, dd = tostring(dt):match("(%d+)-(%d+)-(%d+)")
  if not y then return tostring(dt) end
  return "dès le " .. dd .. "/" .. m .. "/" .. y
end

local function instName(zid)
  local info = ns.INSTANCE_INFO[zid]
  return (ns.ZoneName and ns.ZoneName(zid)) or (info and info[4]) or ("Zone " .. zid)
end
ns.InstanceName = instName

-- Index : zone instanciée -> { bosses = { npc -> {ids} }, quests = { qid -> {ids} }, ids = {}, date = plus tôt }
local index
function ns:InstanceIndex()
  if index then return index end
  index = {}
  for id in pairs(ns.ITEMS_DB or {}) do
    local d = ns.DBItem(id)
    if d and d.src ~= "" then
      local t, a, b = ns.ParseSource(d.src)
      local zid = tonumber(a)
      if zid and (t == "d" or t == "q") and (ns.INSTANCES[zid] or ns.INSTANCE_INFO[zid]) then
        local z = index[zid]
        if not z then z = { zid = zid, bosses = {}, quests = {}, ids = {}, open = false, date = nil }; index[zid] = z end
        local key = tonumber(b) or 0
        local bucket = t == "d" and z.bosses or z.quests
        bucket[key] = bucket[key] or {}
        table.insert(bucket[key], id)
        z.ids[#z.ids + 1] = id
        if not d.date then z.open = true
        elseif not z.date or d.date < z.date then z.date = d.date end
      end
    end
  end
  return index
end

-- Liste des instances triée par niveau, avec l'état d'ouverture et le nombre d'améliorations pour le joueur
function ns:InstanceList()
  local c = self._instList
  if c and c.gen == self.gen and c.day == date("%Y-%m-%d") then return c.list end
  local today = date("%Y-%m-%d")
  local out = {}
  for zid, z in pairs(self:InstanceIndex()) do
    local info = ns.INSTANCE_INFO[zid] or { 60, 60, ns.INSTANCES[zid] == 2 and 40 or 5 }
    local open = z.open or (z.date and z.date <= today)
    local announced = ns.INSTANCE_OPEN[zid]
    if announced then open = announced <= today; z.date = announced end
    local ups, best = 0, 0
    for _, id in ipairs(z.ids) do
      local d = ns.DBItem(id)
      if d and self:CanWear(d, math.max(info[1], self:PlayerInfo().level)) then
        local diff = self:UpgradeGain("wfo:" .. id)
        if diff and diff > 0.05 then ups = ups + 1; if diff > best then best = diff end end
      end
    end
    out[#out + 1] = { zid = zid, name = instName(zid), min = info[1], max = info[2], size = info[3],
      raid = (ns.INSTANCES[zid] == 2) or info[3] > 5, open = open, date = (not open) and z.date or nil,
      count = #z.ids, ups = ups, best = best }
  end
  table.sort(out, function(a, b)
    if a.raid ~= b.raid then return not a.raid end
    if a.min ~= b.min then return a.min < b.min end
    return a.name < b.name
  end)
  self._instList = { gen = self.gen, day = today, list = out }
  return out
end

-- Contenu d'une instance : boss (et leur butin) puis quêtes, chaque objet avec son gain pour la spé
function ns:InstanceContent(zid)
  -- Mis en cache (molette, portraits et clics redessinent souvent la page ; un raid compte des centaines d'objets)
  local key = self:GetProfileKey()
  local c = self._instContent
  if not c or c.gen ~= self.gen or c.key ~= key then c = { gen = self.gen, key = key, z = {} }; self._instContent = c end
  if c.z[zid] then return c.z[zid] end
  local res = self:_InstanceContent(zid)
  c.z[zid] = res
  return res
end

function ns:_InstanceContent(zid)
  local z = self:InstanceIndex()[zid]
  if not z then return {} end
  local groups = {}
  local function entries(ids)
    local list = {}
    for _, id in ipairs(ids) do
      local d = ns.DBItem(id)
      if d then
        local wear = self:CanWear(d, 60)
        local diff, pct
        if wear then diff, pct = self:UpgradeGain("wfo:" .. id) end
        list[#list + 1] = { d = d, wear = wear, gain = diff or 0, pct = pct or 0 }
      end
    end
    table.sort(list, function(a, b)
      if a.wear ~= b.wear then return a.wear end
      if a.gain ~= b.gain then return a.gain > b.gain end
      return a.d.ilvl > b.d.ilvl
    end)
    return list
  end
  for npc, ids in pairs(z.bosses) do
    groups[#groups + 1] = { kind = "boss", npc = npc, name = ns.NpcName(npc) or "Monstres de l'instance",
      items = entries(ids) }
  end
  -- Boss nommés d'abord (plus gros butin en tête), « Monstres de l'instance » à la fin
  table.sort(groups, function(a, b)
    local ta, tb = ns.NpcName(a.npc) == nil, ns.NpcName(b.npc) == nil
    if ta ~= tb then return tb end
    return #a.items > #b.items
  end)
  local quests = {}
  for qid, ids in pairs(z.quests) do
    local title
    if C_QuestLog and C_QuestLog.GetTitleForQuestID then
      local ok, v = pcall(C_QuestLog.GetTitleForQuestID, qid)
      if ok and ns.isStr(v) then title = v end
    end
    local done = C_QuestLog and C_QuestLog.IsQuestFlaggedCompleted and select(2, pcall(C_QuestLog.IsQuestFlaggedCompleted, qid))
    quests[#quests + 1] = { kind = "quest", qid = qid, name = title or ("Quête n° " .. qid), done = done == true, items = entries(ids) }
  end
  table.sort(quests, function(a, b) return a.name < b.name end)
  for _, q in ipairs(quests) do groups[#groups + 1] = q end
  return groups
end

-- Objets des prochaines mises à jour que la classe pourra porter au niveau 60, avec le gain pour la spé
function ns:UpcomingItems()
  local c = self._upcoming
  if c and c.gen == self.gen then return c.list end
  local today = date("%Y-%m-%d")
  local list = {}
  for id in pairs(ns.ITEMS_DB or {}) do
    local d = ns.DBItem(id)
    if d and d.date and d.date > today and d.loc and self:CanWear(d, 60) then
      local diff, pct = self:UpgradeGain("wfo:" .. id)
      list[#list + 1] = { d = d, gain = diff or 0, pct = pct or 0 }
    end
  end
  table.sort(list, function(a, b)
    if a.d.date ~= b.d.date then return a.d.date < b.d.date end
    return a.gain > b.gain
  end)
  self._upcoming = { gen = self.gen, list = list }
  return list
end

-- Quêtes d'une instance (InstQuestsData.lua, QuestieDB) pour ton camp, avec leur état et leurs récompenses.
-- state : done (rendue), log (dans ton journal), ok (tu peux la prendre), pre (une quête préalable manque),
--         low (niveau trop bas)
local function questDone(qid)
  if not (C_QuestLog and C_QuestLog.IsQuestFlaggedCompleted) then return false end
  local ok, v = pcall(C_QuestLog.IsQuestFlaggedCompleted, qid)
  return ok and v == true
end
local function questInLog(qid)
  if not (C_QuestLog and C_QuestLog.GetLogIndexForQuestID) then return false end
  local ok, v = pcall(C_QuestLog.GetLogIndexForQuestID, qid)
  return ok and ns.isNum(v) and v > 0
end
function ns.QuestTitle(qid, fallback)
  if C_QuestLog and C_QuestLog.GetTitleForQuestID then
    local ok, v = pcall(C_QuestLog.GetTitleForQuestID, qid)
    if ok and ns.isStr(v) and v ~= "" then return v end
  end
  return fallback or ("Quête n° " .. qid)
end

function ns:InstanceQuests(zid)
  local fac = UnitFactionGroup and UnitFactionGroup("player")
  fac = fac == "Alliance" and "A" or (fac == "Horde" and "H" or nil)
  local lvl = UnitLevel and UnitLevel("player") or 60
  local rewards = {}
  for _, g in ipairs(self:InstanceContent(zid)) do if g.kind == "quest" then rewards[g.qid] = g end end
  local out, seen = {}, {}
  local byId = {}
  for _, raw in ipairs((ns.INST_QUESTS or {})[zid] or {}) do
    local f = {}
    for x in (raw .. "|"):gmatch("([^|]*)|") do f[#f + 1] = x end
    local q = { qid = tonumber(f[1]), level = tonumber(f[2]) or 0, req = tonumber(f[3]) or 0, fac = f[4] ~= "" and f[4] or nil,
      npc = tonumber(f[5]), npcName = f[6] ~= "" and f[6] or nil, npcZone = tonumber(f[7]), pre = {}, obj = f[10] }
    for p in (f[8] or ""):gmatch("%d+") do q.pre[#q.pre + 1] = tonumber(p) end
    -- Suite de quêtes : toutes les étapes dans l'ordre, celle-ci comprise
    if f[11] and f[11] ~= "" then
      q.chain = {}
      for cid, cname in f[11]:gmatch("(%d+)~([^;]*)") do
        cid = tonumber(cid)
        q.chain[#q.chain + 1] = { qid = cid, name = ns.QuestTitle(cid, cname), done = questDone(cid), cur = cid == q.qid }
        if cid == q.qid then q.step = #q.chain end
      end
      if #q.chain < 2 then q.chain = nil end
    end
    if q.qid and (not q.fac or not fac or q.fac == fac) then
      q.name = ns.QuestTitle(q.qid, f[9])
      if q.npc then q.npcName = ns.NpcName(q.npc) or q.npcName end
      byId[q.qid] = q
      out[#out + 1] = q; seen[q.qid] = true
    end
  end
  -- Quêtes à récompense connues des objets mais absentes de la base des quêtes
  for qid, g in pairs(rewards) do
    if not seen[qid] then out[#out + 1] = { qid = qid, level = 0, req = 0, pre = {}, name = g.name } end
  end
  for _, q in ipairs(out) do
    local g = rewards[q.qid]
    q.items = g and g.items or {}
    q.done = questDone(q.qid)
    q.inLog = not q.done and questInLog(q.qid)
    -- Préalables : il suffit d'en avoir rendu un (les listes mêlent souvent les versions Alliance et Horde)
    local preOk = #q.pre == 0
    for _, p in ipairs(q.pre) do if questDone(p) then preOk = true end end
    q.preNames = {}
    for _, p in ipairs(q.pre) do
      local other = byId[p]
      local fromChain
      for _, c in ipairs(q.chain or {}) do if c.qid == p then fromChain = c.name end end
      q.preNames[#q.preNames + 1] = { qid = p, name = other and other.name or ns.QuestTitle(p, fromChain), done = questDone(p) }
    end
    q.state = q.done and "done" or (q.inLog and "log") or ((q.req > lvl) and "low") or ((not preOk) and "pre") or "ok"
  end
  local order = { log = 1, ok = 2, pre = 3, low = 4, done = 5 }
  table.sort(out, function(a, b)
    if order[a.state] ~= order[b.state] then return order[a.state] < order[b.state] end
    if a.level ~= b.level then return a.level < b.level end
    return a.name < b.name
  end)
  return out
end

-- Nombre de quêtes de l'instance pour ton camp, et combien sont rendues (pour les cartes)
function ns:InstanceQuestCount(zid)
  local fac = UnitFactionGroup and UnitFactionGroup("player")
  fac = fac == "Alliance" and "A" or (fac == "Horde" and "H" or nil)
  local n, done = 0, 0
  for _, raw in ipairs((ns.INST_QUESTS or {})[zid] or {}) do
    local qid, qf = raw:match("^(%d+)|[^|]*|[^|]*|([^|]*)|")
    if qid and (qf == "" or not fac or qf == fac) then
      n = n + 1
      if questDone(tonumber(qid)) then done = done + 1 end
    end
  end
  return n, done
end
