-- FORGEVER — Mon personnage : page « Préparer un donjon » (données : Preparation.lua)
local _, ns = ...
-- Partie « Mon personnage » : exécutée au démarrage seulement si le choix d'utilisation la comprend (Modules.lua)
ns.DeferModule("perso", function()
if not ns.HubEnv then return end
if setfenv then setfenv(1, ns.HubEnv) end
local QUEST, DONE = "Interface\\GossipFrame\\AvailableQuestIcon", "Interface\\RaidFrame\\ReadyCheck-Ready"
local LOG_ICON = "Interface\\GossipFrame\\ActiveQuestIcon"

-- Donjons ouverts qui ont des quêtes pour ton camp, par niveau
local function dungeons()
  local out, today = {}, ns.ContentToday()
  for zid in pairs(ns:InstanceIndex()) do
    local info = ns.INSTANCE_INFO[zid]
    if info and ns:InstanceOpen(zid, today) then
      local n, done = ns:InstanceQuestCount(zid)
      if n > 0 then out[#out + 1] = { zid = zid, name = ns.InstanceName(zid), min = info[1], max = info[2], left = n - done, raid = ns.IsRaidInstance(zid) } end
    end
  end
  table.sort(out, function(a, b) if a.min ~= b.min then return a.min < b.min end if a.max ~= b.max then return a.max < b.max end return a.name < b.name end)
  return out
end
-- Celui de ton niveau qui a le plus de quêtes à faire
local function suggested(list)
  local lvl, best, score = UnitLevel("player") or 60, nil, nil
  for _, x in ipairs(list) do
    local off = lvl < x.min and x.min - lvl or (lvl > x.max and lvl - x.max or 0)
    local s = -off * 100 + math.min(x.left, 20) - (x.raid and 50 or 0)
    if not best or s > score then best, score = x.zid, s end
  end
  return best
end
local function far(d)
  if not d then return nil end
  if d < 995 then return math.max(10, math.floor(d / 10 + 0.5) * 10) .. " m" end
  local km = string.format("%.1f km", d / 1000)
  return ns.LANG == "en" and km or (km:gsub("%.", ","))
end
-- Récompense qui t'améliore
local function reward(x)
  local best
  for _, it in ipairs(x.items or {}) do if it.wear and it.gain > 0.05 and (not best or it.gain > best.gain) then best = it end end
  return best and string.format("|cff59ff70récompense : +%.0f %%|r", best.pct) or nil
end
local function giver(x) return x.giver and (x.object and x.giver or "chez " .. x.giver) or nil end
local function level(x) return (x.level or 0) > 1 and "niveau " .. x.level or nil end
local function lines(...) -- (sans les vides)
  local t = {}
  for i = 1, select("#", ...) do local v = select(i, ...); if v and v ~= "" then t[#t + 1] = v end end
  return t
end
local function join(...) return table.concat(lines(...), "  ·  ") end

PAGE_FUNCS.prep = function()
  clearToolbar()
  hub.pageTitle:SetText("Préparer un donjon")
  local all = dungeons()
  local valid
  for _, x in ipairs(all) do if x.zid == hub.prepSel then valid = x end end
  if not valid then
    hub.prepSel = suggested(all)
    for _, x in ipairs(all) do if x.zid == hub.prepSel then valid = x end end
  end
  if not valid then
    hub.pageSub:SetText("Les quêtes à prendre avant d'entrer, la plus proche d'abord.")
    showRows({}, "Aucun donjon ouvert n'a de quête connue pour ton camp.")
    return
  end
  local zid = hub.prepSel
  local entries, lvl = {}, UnitLevel("player") or 60
  entries[1] = { header = "Pour ton niveau" }
  for _, x in ipairs(all) do if lvl >= x.min - 2 and lvl <= x.max + 2 then entries[#entries + 1] = { x.zid, x.name .. "  |cff9a9a9a" .. x.left .. "|r" } end end
  if #entries == 1 then entries = {} end
  entries[#entries + 1] = { header = "Les autres" }
  local n = 0
  for _, x in ipairs(all) do
    if not (lvl >= x.min - 2 and lvl <= x.max + 2) then
      n = n + 1
      if n % 18 == 0 then entries[#entries + 1] = { column = true } end
      entries[#entries + 1] = { x.zid, x.name .. "  |cff9a9a9a" .. x.min .. "-" .. x.max .. "|r" }
    end
  end
  if n == 0 then entries[#entries] = nil end
  toolButton(1, valid.name .. " ▾", 200, function(self)
    openChoiceMenu(self, entries, function(v) hub.prepSel = v; if ns:PrepGuiding() then ns:PrepGuide(v) end; resetScroll(); ns:ShowHub("prep") end, zid)
  end)
  local guiding = ns:PrepGuiding() == zid
  ns._ToolCheck(2, "Me guider", guiding, function() ns:PrepGuide(not guiding and zid or false, not guiding); ns:ShowHub("prep") end)
  toolButton(3, "Boss et butin", 110, function()
    ns:ShowHub("instances"); hub.instSel, hub.instTab, hub.instBoss, hub.instQuest, hub.bossOff, hub.lootOff = zid, "boss", false, false, 0, 0; resetScroll(); ns:ShowHub("instances")
  end)
  hub.pageSub:SetText("Les quêtes à prendre avant d'entrer, la plus proche d'abord. Clic : sa place sur la carte.")

  local r = ns:DungeonPrep(zid)
  showTiles({
    { tostring(#r.take + #r.lost), "À prendre avant d'entrer", QUEST },
    { tostring(#r.log), "Dans ton journal", "Interface\\Icons\\INV_Misc_Note_01" },
    { r.done .. " / " .. r.total, "Quêtes rendues", DONE, r.total > 0 and r.done / r.total * 100 or nil },
    { valid.min == valid.max and tostring(valid.min) or (valid.min .. " – " .. valid.max), "Niveau conseillé", "Interface\\Icons\\INV_Misc_Key_10" },
  })
  placeList(LIST_TOP - 88)
  local list = {}
  local function quit(x)
    return function() ns:PrepHide(x.qid, true); ns:ShowHub("prep") end
  end
  -- Par zone, dans l'ordre du trajet
  local zone, head
  for _, x in ipairs(r.take) do
    if x.at.map ~= zone then zone = x.at.map; head = { header = ns.UiMapName(zone), count = 0 }; list[#list + 1] = head end
    head.count = head.count + 1
    local also = x.also and (#x.also == 1 and x.also[1] ~= x.name and "aussi pour « " .. x.also[1] .. " »" or "ouvre " .. #x.also .. (#x.also > 1 and " autres quêtes" or " autre quête")) or nil
    local away = not x.at.d and r.here and r.here.c and x.at.c and r.here.c ~= x.at.c
    list[#list + 1] = { key = "prep:" .. x.qid, title = x.stepName or x.name, quality = 1, icon = QUEST, titleColor = head.count == 1 and head == list[1] and accent() or nil,
      sub = join(giver(x), x.stepName and "mène à « " .. x.name .. " » (" .. x.left .. " étapes)" or level(x), also, reward(x)),
      right = "Carte", rightColor = accent(), right2 = far(x.at.d) or (away and "Autre continent" or ""),
      onClick = function() ns.GoTo(x.at.map, x.at.x, x.at.y, x.stepName or x.name, true) end, onRightClick = quit(x),
      tipLines = lines(x.stepName or x.name, ns.isStr(x.q.obj) and x.q.obj or nil, x.also and "Ouvre aussi : " .. table.concat(x.also, ", ") or nil, "Clic : sa place sur la carte", "Clic droit : l'enlever de la liste") }
  end
  for _, sec in ipairs({ { r.inside, "Se prennent dans le donjon" }, { r.lost, "Sans repère sur la carte" } }) do
    if #sec[1] > 0 then
      list[#list + 1] = { header = sec[2], count = #sec[1] }
      for _, x in ipairs(sec[1]) do
        local z = sec[1] == r.lost and x.zone and ns.ZoneName and ns.ZoneName(x.zone)
        local from = giver(x) or (sec[1] == r.inside and "un objet trouvé sur place la commence") or nil
        list[#list + 1] = { key = "prep:" .. x.qid, title = x.stepName or x.name, quality = 1, icon = QUEST,
          sub = join(from and from .. (z and " (" .. z .. ")" or ""), x.stepName and "mène à « " .. x.name .. " »" or level(x), reward(x)),
          onRightClick = quit(x), tip = "Clic droit : l'enlever de la liste" }
      end
    end
  end
  if #r.log > 0 then
    list[#list + 1] = { header = "Dans ton journal", count = #r.log }
    for _, x in ipairs(r.log) do
      list[#list + 1] = { key = "prep:" .. x.qid, title = x.stepName or x.name, quality = 1, icon = x.ready and DONE or LOG_ICON,
        sub = join(x.stepName and "à finir d'abord : mène à « " .. x.name .. " »" or nil, not x.stepName and ns.isStr(x.q.obj) and x.q.obj or nil),
        right = x.ready and "Prête à rendre" or (x.stepName and "Étape" or "Prise"), rightColor = x.ready and { 0.35, 1, 0.45 } or nil, right2 = "" }
    end
  end
  if #r.later > 0 then
    list[#list + 1] = { header = "Plus tard", count = #r.later }
    for _, x in ipairs(r.later) do
      list[#list + 1] = { key = "prep:" .. x.qid, title = x.name, quality = 1, titleColor = skin().muted, icon = QUEST,
        sub = type(x.req) == "number" and "À partir du niveau " .. x.req or (x.why == "level" and "Une quête qui y mène demande un niveau plus haut" or "Une quête qui y mène n'est pas encore possible pour toi"), onRightClick = quit(x), tip = "Clic droit : l'enlever de la liste" }
    end
  end
  if #r.hidden > 0 then
    list[#list + 1] = { header = "Enlevées de la liste", count = #r.hidden }
    for _, x in ipairs(r.hidden) do
      list[#list + 1] = { key = "prep:" .. x.qid, title = x.name, quality = 1, titleColor = skin().muted, icon = QUEST, sub = "Clic : la remettre dans la liste",
        onClick = function() ns:PrepHide(x.qid, false); ns:ShowHub("prep") end }
    end
  end
  local first
  for _, x in ipairs(r.log) do first = first or (x.onStep and x) or nil end
  if #r.take + #r.lost + #r.inside > 0 then -- (il reste des quêtes à prendre : la liste suffit)
  elseif first then
    table.insert(list, 1, { title = "Finis d'abord « " .. (first.stepName or first.name) .. " »", quality = 1, icon = LOG_ICON,
      sub = "Elle est dans ton journal. La suite se débloque quand tu la rends." })
  elseif #r.later > 0 then
    table.insert(list, 1, { title = "Rien d'autre à prendre pour l'instant", quality = 1, icon = DONE,
      sub = #r.log > 0 and "Tu peux y aller, ou attendre les quêtes de « Plus tard »." or "Ses quêtes sont dans « Plus tard »." })
  else
    table.insert(list, 1, { title = #r.log > 0 and "Tout est pris : tu peux y aller" or (r.done == r.total and "Toutes ses quêtes sont déjà rendues" or "Rien à prendre pour l'instant"), quality = 1, icon = DONE,
      sub = #r.log > 0 and "Les quêtes de ce donjon sont dans ton journal." or "Choisis un autre donjon en haut à droite." })
  end
  showRows(list)
end
end)
