-- FORGEVER — Mon personnage : page « Quêtes de classe » (Persos › Quêtes de classe). Les quêtes qui donnent un sort,
-- un familier, une monture ou un objet de classe, étape par étape pour ta race (ou pour une autre classe de ton camp),
-- avec ce qui est fait, la prochaine quête et son donneur (un clic pose un repère). Plus les chaînes spéciales de
-- WoW Forever. Données : ClassQuestsData.lua ; titres des quêtes : ceux du jeu.
local ADDON, ns = "FORGEVER", FORGEVER_NS -- (module Quêtes : la table partagée de FORGEVER, Data.lua)
-- Partie « Mon personnage » : exécutée au démarrage seulement si le choix d'utilisation la comprend (Modules.lua)
ns.DeferModule("perso", function()
if not ns.HubEnv then return end
if setfenv then setfenv(1, ns.HubEnv) end

local CLASS_ORDER = { "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID" }
local FACTION_RACES = { Alliance = { 1, 3, 4, 7, 33 }, Horde = { 2, 5, 6, 8, 34 } }

local function en() return ns.LANG == "en" end
local function txt(s)
  local fr, e = (s or ""):match("^(.-)|(.*)$")
  if not fr then return s or "" end
  return ns.FrEn(fr, e)
end
local function person(name)
  if not ns.isStr(name) or name == "" then return nil end
  return (not en() and ns.CLASS_QUEST_NAMES_FR and ns.CLASS_QUEST_NAMES_FR[name]) or name
end
local function mapName(map)
  map = tonumber(map)
  if not (map and map > 0 and C_Map and C_Map.GetMapInfo) then return nil end
  local ok, mi = pcall(C_Map.GetMapInfo, map)
  return ok and type(mi) == "table" and ns.isStr(mi.name) and mi.name or nil
end
local function hasBit(mask, race)
  if not mask or mask == 0 then return true end
  return math.floor(mask / 2 ^ (race - 1)) % 2 == 1
end
local function split(s, sep)
  local out = {}
  for p in ((s or "") .. sep):gmatch("([^" .. sep .. "]*)" .. sep) do out[#out + 1] = p end
  return out
end
local function ids(s)
  local out = {}
  for n in (s or ""):gmatch("%d+") do out[#out + 1] = tonumber(n) end
  return out
end

-- Fiche d'une quête de classe : { name, lvl, mask, pre1, preAll, giver, map, x, y }
local infoCache = {}
-- Une quête que chaque capitale propose n'a ici qu'un donneur : s'il est chez l'autre camp, c'est celui du tien qui compte
-- (neuf quêtes pour la Horde, une pour l'Alliance ; donneurs : Preparation.lua)
local function mySide(i)
  if not i.side and ns.EnemyCity(i.map) then
    local ok, g = pcall(function() return ns.QuestGiverAt and ns.QuestGiverAt(i.id) end)
    if ok and type(g) == "table" and g.map and not ns.EnemyCity(g.map) then i.giver, i.map, i.x, i.y, i.side = g.name, g.map, g.x, g.y, true end
  end
  return i
end
function ns.ClassQuestInfo(id)
  if infoCache[id] then return mySide(infoCache[id]) end
  local raw = ns.CLASS_QUEST_INFO and ns.CLASS_QUEST_INFO[id]
  if not raw then return nil end
  local p = split(raw, "|")
  local i = { id = id, name = p[1] ~= "" and p[1] or nil, lvl = tonumber(p[2]) or 1, mask = tonumber(p[3]) or 0, pre1 = ids(p[4]), preAll = ids(p[5]),
    giver = p[6], map = tonumber(p[7]), x = tonumber(p[8]), y = tonumber(p[9]), excl = ids(p[11]) }
  infoCache[id] = i
  return mySide(i)
end

local function questDone(id)
  local Q = C_QuestLog
  if not (Q and Q.IsQuestFlaggedCompleted) then return false end
  local ok, v = pcall(Q.IsQuestFlaggedCompleted, id)
  return ok and v == true
end
local function onQuest(id)
  local Q = C_QuestLog
  if not (Q and Q.IsOnQuest) then return false end
  local ok, v = pcall(Q.IsOnQuest, id)
  return ok and v == true
end
local function title(id, fallback)
  local t = ns.QuestTitle and ns.QuestTitle(id) or nil
  if not t or t:find("^Quête n° ") then
    t = fallback or (ns.LANG == "fr" and ns.KnownQuestName and ns.KnownQuestName(id)) or (ns.QUEST_NAMES_EN and ns.QUEST_NAMES_EN[id]) or ("Quête n° " .. id)
  end
  return t
end
-- Une quête dont le jumeau est fait (même quête donnée ailleurs, autre camp, autre choix) ne se propose plus
local function otherDone(i, done)
  for _, p in ipairs(i.excl or {}) do if done(p) then return true end end
  return false
end
local function ready(i, done)
  if #i.pre1 > 0 then
    local any = false
    for _, p in ipairs(i.pre1) do if done(p) then any = true; break end end
    if not any then return false end
  end
  for _, p in ipairs(i.preAll) do
    local o = ns.ClassQuestInfo(p)
    if not done(p) and not (o and otherDone(o, done)) then return false end -- (4962 ou 4963 : l'une des deux suffit)
  end
  return true
end

-- Une étape de classe pour une race (ou pour tout un camp) : ses quêtes, celles faites, la prochaine, terminée ou non
-- Premières quêtes trouvées dans le Cœur du Magma : chasseur (feuille ancienne), prêtre (œil de divinité)
local RAID_START = { [7632] = 2717, [7621] = 2717 }
function ns:ClassMilestone(m, races, done)
  done = done or questDone
  -- (quêtes qui se refont sans fin, m[5].again : montrées, jamais comptées ni attendues)
  local list, isPre, again, repeats = {}, {}, {}, {}
  for _, id in ipairs(ids(m[5] and m[5].again)) do repeats[id] = true end
  for _, id in ipairs(ids(m[4])) do
    local i = ns.ClassQuestInfo(id)
    local ok = false
    if i then for _, r in ipairs(races) do if hasBit(i.mask, r) then ok = true; break end end end
    if ok and not repeats[id] then list[#list + 1] = i elseif ok then again[#again + 1] = i end
  end
  local inList = {}
  for _, i in ipairs(list) do inList[i.id] = true end
  for _, i in ipairs(list) do
    for _, p in ipairs(i.pre1) do if inList[p] then isPre[p] = true end end
    for _, p in ipairs(i.preAll) do if inList[p] then isPre[p] = true end end
  end
  local nDone, finished, nextQ = 0, false, nil
  -- Fins connues de la suite (m[5], ClassQuestsForever.lua) : any, une suffit ; all, toutes celles de ta race ; intro, les quêtes
  -- qui ne font qu'envoyer chez quelqu'un. Sans elles : la quête après laquelle rien ne vient.
  local E, intro, begun = m[5], {}, false
  if E then
    local ends = {}
    for _, id in ipairs(ids(E.any or E.all)) do if inList[id] then ends[#ends + 1] = id end end
    if #ends > 0 then
      local n = 0
      for _, id in ipairs(ends) do if done(id) then n = n + 1 end end
      finished = E.all and n == #ends or (not E.all and n > 0)
      local isEnd = {}
      for _, id in ipairs(ends) do isEnd[id] = true end
      for _, i in ipairs(list) do
        if #i.pre1 == 0 and #i.preAll == 0 and not isPre[i.id] and not isEnd[i.id] then intro[i.id] = true end
        if not isEnd[i.id] then isPre[i.id] = true end
      end
    end
    for _, id in ipairs(ids(E.intro)) do intro[id], isPre[id] = true, true end
  end
  for _, i in ipairs(list) do begun = begun or done(i.id) or onQuest(i.id) end
  local lvl = UnitLevel and UnitLevel("player") or 1
  for _, i in ipairs(list) do
    if done(i.id) then
      nDone = nDone + 1
      if not isPre[i.id] and not (E and (E.any or E.all)) then finished = true end
    elseif not nextQ and ready(i, done) and i.lvl <= lvl and not (intro[i.id] and begun and not onQuest(i.id)) and not otherDone(i, done) then
      nextQ = i
    end
  end
  -- Suite qui part d'un raid pas encore ouvert dans Forever : rien à faire pour l'instant
  local soon
  local first = list[1] and RAID_START[list[1].id]
  if first and nDone == 0 and not onQuest(list[1].id) and ns.InstanceOpen and ns:InstanceOpen(first) == false then soon, nextQ = first, nil end
  return { quests = list, done = nDone, finished = finished or (#list > 0 and nDone == #list), next = nextQ, soon = soon, again = again }
end

local S = {}
-- Page ouverte sur une autre classe (depuis les sorts à apprendre d'une autre classe)
function ns.SetClassQuestClass(c) S.class = c; S.open = nil end
ns._ClassQuestsView = S -- (tests)
local function redraw() ns:ShowHub("cquests") end
-- Alt + clic sur une quête : son adresse sur le web, à copier (comme Alt + clic sur un objet) ; sinon le clic ordinaire
local LINK_TIP = "Alt + clic : son lien à copier"
local function orLink(id, name, go)
  return function()
    if IsAltKeyDown and IsAltKeyDown() then ns:ShowWebLinks({ { "quest", id, title(id, name) } }, title(id, name)) return end
    if go then go() end
  end
end
local function goGiver(name, map, x, y)
  if not (map and x and x > 0) then return nil end
  return function()
    local n = person(name) or ns.Tr("donneur de quête")
    if ns.GoTo(map, x, y, n) then ns.Notice(string.format(ns.FrEn("Repère placé : %s.", "Pin placed: %s."), n)) end
  end
end
local function placeText(map, x, y)
  local z = mapName(map)
  if not z then return nil end
  return (x and x > 0) and string.format("%s (%.1f, %.1f)", z, x, y) or z
end

local sum -- { done, on, n, rows } : la fiche en tête, remplie par les lignes de la page
local function milestoneRows(list, class, races, q)
  local lvl = UnitLevel and UnitLevel("player") or 1
  for mi, m in ipairs((ns.CLASS_QUESTS or {})[class] or {}) do
    local label = txt(m[1])
    if q == "" or ns.Fold(label):find(q, 1, true) then
      local st = ns:ClassMilestone(m, races)
      local key = class .. ":" .. mi
      if #st.quests > 0 then
        if not st.soon then sum.n = sum.n + 1 else sum.soon = sum.soon + 1 end
        if st.finished then sum.done = sum.done + 1 elseif st.done > 0 then sum.on = sum.on + 1 end
        if st.next and not st.finished and lvl >= m[2] then
          local i = st.next
          sum.rows[#sum.rows + 1] = { _k = st.done / #st.quests, icon = "Interface\\Icons\\" .. m[3], title = title(i.id, i.name), sub = label .. (person(i.giver) and " · " .. person(i.giver) or ""),
            right = st.done .. " / " .. #st.quests, tip = "Clic : un repère chez son donneur", go = goGiver(i.giver, i.map, i.x, i.y) }
        end
      end
      -- (rien de choisi : la suite qu'il te reste à faire est déjà ouverte ; S.open = false : tout refermé)
      local open = S.open == key or (S.open == nil and class == select(2, UnitClass("player")) and not st.finished and st.next ~= nil and lvl >= m[2])
      local sub = string.format(ns.FrEn("Dès le niveau %d", "From level %d"), m[2])
      if st.next then
        local who = person(st.next.giver)
        sub = sub .. " · " .. ns.Tr("prochaine") .. " : " .. title(st.next.id, st.next.name) .. (who and (" (" .. who .. ")") or "")
      end
      local right, color
      if st.finished then right, color = ns.Tr("terminé"), { 0.3, 1, 0.4 }
      elseif #st.quests == 0 then right, color = ns.Tr("pas pour ta race"), { 0.62, 0.62, 0.62 }
      elseif st.soon then
        right, color = ns.FrEn("à venir", "coming"), { 0.62, 0.62, 0.62 }
        sub = sub .. " · " .. string.format(ns.FrEn("commence dans un raid pas encore ouvert : %s", "starts in a raid not open yet: %s"), ns.InstanceName(st.soon) or "?")
      elseif lvl < m[2] then right, color = string.format(ns.FrEn("niveau %d", "level %d"), m[2]), { 0.62, 0.62, 0.62 }
      else right, color = st.done .. " / " .. #st.quests, { 1, 0.82, 0.2 } end
      list[#list + 1] = { key = "cq:" .. key, title = (open and "▼ " or "► ") .. label, icon = "Interface\\Icons\\" .. m[3], quality = 1,
        sub = sub, right = right, rightColor = color,
        onClick = function() S.open = (not open) and key; redraw() end }
      -- Suivre la suite comme une quête (G.kinds.cq, en bas de ce fichier)
      local G, first = ns.Goals, ids(m[4])[1]
      if open and G and G.on() and first and class == select(2, UnitClass("player")) and not st.finished and not st.soon and #st.quests > 0 then
        local on = G.has("cq", first)
        list[#list + 1] = { key = "cqf:" .. key, indent = 24, title = G.toggleLabel("cq", first), icon = "Interface\\Icons\\INV_Misc_Spyglass_03", quality = 1, titleColor = { 1, 0.82, 0.2 },
          sub = ns.FrEn("La quête du moment sous tes quêtes : qui la donne, où la faire, à qui la rendre", "The current quest under your quests: who gives it, where to do it, who to hand it to"),
          right = on and "" or ns.FrEn("Suivre ›", "Track ›"), onClick = function() G.toggle("cq", first); redraw() end }
      end
      if open then
        for _, i in ipairs(st.quests) do
          local d = questDone(i.id)
          local state = d and ("|cff4dff66" .. ns.Tr("faite") .. "|r") or (onQuest(i.id) and ("|cffffd100" .. ns.Tr("en cours") .. "|r"))
            or (i.lvl > lvl and string.format(ns.FrEn("niveau %d", "level %d"), i.lvl)) or ns.Tr("à faire")
          local who, where = person(i.giver), placeText(i.map, i.x, i.y)
          list[#list + 1] = { indent = 24, title = title(i.id, i.name), icon = "Interface\\GossipFrame\\AvailableQuestIcon", quality = 1,
            sub = (who or ns.Tr("donneur pas encore connu")) .. (where and (" · " .. where) or ""), right = state,
            tip = LINK_TIP, onClick = orLink(i.id, i.name, (not d) and goGiver(i.giver, i.map, i.x, i.y) or nil) }
        end
        for _, i in ipairs(st.again) do
          local who, where = person(i.giver), placeText(i.map, i.x, i.y)
          local wait = not ready(i, questDone) and ns.FrEn("après la suite", "after the chain") or i.lvl > lvl and string.format(ns.FrEn("niveau %d", "level %d"), i.lvl) or nil
          list[#list + 1] = { indent = 24, title = title(i.id, i.name), icon = "Interface\\GossipFrame\\AvailableQuestIcon", quality = 1, sub = (who or ns.Tr("donneur pas encore connu")) .. (where and (" · " .. where) or ""),
            right = onQuest(i.id) and ("|cffffd100" .. ns.Tr("en cours") .. "|r") or wait or ns.FrEn("à refaire sans fin", "repeatable"), tip = LINK_TIP, onClick = orLink(i.id, i.name, goGiver(i.giver, i.map, i.x, i.y)) }
        end
      end
    end
  end
end

-- Chaînes spéciales : pour ton camp (et ta classe quand la chaîne en demande une)
local function specialRows(list, class, q)
  local SQ = ns.SPECIAL_QUESTS
  if not SQ then return end
  local fac = UnitFactionGroup and UnitFactionGroup("player")
  fac = fac == "Alliance" and "A" or (fac == "Horde" and "H" or nil)
  local rows = {}
  for ci, c in ipairs(SQ.chains or {}) do
    if (not c.side or not fac or c.side == fac) and (not c.cls or c.cls == class) then
      local steps = ids(c.q)
      local nDone = 0
      -- (une quête qui se refait, à l'intérieur d'une autre : faite quand l'autre l'est, le jeu ne le retient pas)
      local function stepDone(id) local over = c.within and c.within[id]; return questDone(id) or over and questDone(over) or false end
      for _, id in ipairs(steps) do if stepDone(id) then nDone = nDone + 1 end end
      sum.n = sum.n + 1
      if nDone == #steps then sum.done = sum.done + 1 elseif nDone > 0 then sum.on = sum.on + 1 end
      local key = "sq:" .. ci
      local open = S.open == key
      local name = ns.ItemLinkOrName and ns:ItemLinkOrName(c.n) or nil
      if q == "" or (ns.isStr(name) and ns.Fold(name):find(q, 1, true)) then
        rows[#rows + 1] = { key = key, link = "item:" .. c.n, id = c.n, titleItem = c.n, titlePrefix = open and "▼ " or "► ", quality = 4,
          sub = string.format(ns.FrEn("Dès le niveau %d · %d étapes", "From level %d · %d steps"), c.lv or 1, #steps),
          right = nDone == #steps and ns.Tr("terminé") or (nDone .. " / " .. #steps),
          rightColor = nDone == #steps and { 0.3, 1, 0.4 } or { 1, 0.82, 0.2 },
          onClick = function() S.open = (not open) and key or nil; redraw() end }
        if open then
          for _, id in ipairs(steps) do
            local p = split((SQ.quests or {})[id] or "", "|")
            local at = c.at and c.at[id] and split(c.at[id], "|")
            local giver, map, x, y = p[3], tonumber(p[4]), tonumber(p[5]), tonumber(p[6])
            if at then giver, map, x, y = at[1], tonumber(at[2]), tonumber(at[3]), tonumber(at[4]) end
            local e = (SQ.ends or {})[id] and split(SQ.ends[id], "|")
            local d = stepDone(id)
            local bits = {}
            if person(giver) then bits[#bits + 1] = ns.Tr("début") .. " : " .. person(giver) .. (placeText(map, x, y) and (" · " .. placeText(map, x, y)) or "") end
            if e and person(e[1]) then bits[#bits + 1] = ns.Tr("rendre") .. " : " .. person(e[1]) end
            rows[#rows + 1] = { indent = 24, title = title(id, p[1] ~= "" and p[1] or nil), icon = "Interface\\GossipFrame\\AvailableQuestIcon", quality = 1,
              sub = table.concat(bits, " · "),
              right = d and ("|cff4dff66" .. ns.Tr("faite") .. "|r") or (onQuest(id) and ("|cffffd100" .. ns.Tr("en cours") .. "|r") or ns.Tr("à faire")),
              tip = LINK_TIP, onClick = orLink(id, p[1] ~= "" and p[1] or nil, (not d) and goGiver(giver, map, x, y) or nil) }
          end
        end
      end
    end
  end
  if #rows > 0 then
    list[#list + 1] = { header = ns.Tr("Quêtes spéciales de Forever") }
    for _, r in ipairs(rows) do list[#list + 1] = r end
  end
end

PAGE_FUNCS.cquests = function()
  clearToolbar()
  local _, mine = UnitClass("player")
  if type(S.class) ~= "string" then S.class = mine end
  hub.pageTitle:SetText("Quêtes de classe")
  hub.pageSub:SetText("Un sort, une monture ou un objet de ta classe. Clique sur une suite pour ses étapes, puis sur une quête pour un repère.")
  local classes = {}
  for _, c in ipairs(CLASS_ORDER) do classes[#classes + 1] = { c, className(c) .. (c == mine and ns.FrEn(" (ta classe)", " (your class)") or "") } end
  ns._ToolChoice(1, "Classe", classes, S.class, function(v) S.class = v; S.open = nil; resetScroll(); redraw() end)
  -- Ta race pour ta classe ; pour une autre classe, toutes les races de ton camp
  local races
  if S.class == mine then
    local _, _, r = UnitRace("player")
    races = { ns.RaceBit(r) or 1 }
  else
    races = FACTION_RACES[UnitFactionGroup and UnitFactionGroup("player") or ""] or { 1, 2, 3, 4, 5, 6, 7, 8 }
  end
  local q = hub.query and ns.Fold(hub.query) or ""
  local list = {}
  sum = { done = 0, on = 0, n = 0, soon = 0, rows = {} }
  milestoneRows(list, S.class, races, q)
  specialRows(list, S.class, q)
  table.sort(sum.rows, function(a, b) if a._k ~= b._k then return a._k > b._k end return a.title < b.title end)
  ns._Hero({ icon = classIcon(S.class), over = className(S.class),
    title = ns.N(sum.done, ns.FrEn("suite terminée", "chain done"), ns.FrEn("suites terminées", "chains done")) .. ns.FrEn(" sur ", " out of ") .. sum.n, pct = sum.n > 0 and sum.done / sum.n * 100 or nil,
    -- (capture du 29/12/2026 : « 2 suites terminées sur 2 » au-dessus de trois lignes ; la suite pas encore ouverte
    -- n'est pas comptée, alors on le dit)
    line = ns.FrEn("Sorts, montures et objets de ta classe", "Spells, mounts and items of your class")
      .. (sum.soon > 0 and " · " .. sum.soon .. ns.FrEn(" à venir, pas comptée" .. (sum.soon > 1 and "s" or ""), " coming, not counted") or ""),
    stats = { { sum.done, ns.FrEn("terminées", "done"), sum.done > 0 and { 0.35, 1, 0.45 } or nil }, { sum.on, ns.FrEn("en cours", "in progress") }, { sum.n - sum.done - sum.on, ns.FrEn("à commencer", "to start") } },
    rows = sum.rows, none = ns.FrEn("Rien à faire à ton niveau pour l'instant.", "Nothing to do at your level for now.") })
  showRows(list, "Aucune quête de classe.")
end

-- Une suite de quêtes de classe, suivie comme un objectif (01/01/2027). Son numéro : la première quête de la suite.
if ns.Goals then
  local G = ns.Goals
  function G.kinds.cq(g)
    local _, class = UnitClass("player")
    local _, _, r = UnitRace("player")
    local m
    for _, x in ipairs((ns.CLASS_QUESTS or {})[class] or {}) do if ids(x[4])[1] == g.id then m = x end end
    local o = { title = m and txt(m[1]) or ns.FrEn("Quête de classe", "Class quest"), icon = m and "Interface\\Icons\\" .. m[3] or "Interface\\Icons\\INV_Misc_Book_08", steps = {}, page = "cquests" }
    if not m then o.steps[1] = { text = ns.FrEn("Pas pour ta classe", "Not for your class") } return o end
    local st = ns:ClassMilestone(m, { ns.RaceBit(r) or 1 })
    if st.finished then o.done = true; o.steps[1] = { text = ns.FrEn("Suite terminée", "Chain complete"), done = true } return o end
    o.reward = { text = txt(m[1]) }
    local function at(map, x, y, label) return map and x and x > 0 and { map = map, x = x, y = y, label = label } or nil end
    local function one(i)
      local name = title(i.id, i.name)
      if questDone(i.id) then return { text = name, done = true } end
      local who = person(i.giver)
      return { text = who and string.format(ns.FrEn("Prends « %s » : %s", "Take “%s”: %s"), name, who) or string.format(ns.FrEn("Prends « %s »", "Take “%s”"), name), at = at(i.map, i.x, i.y, who or name), where = G.mapName(i.map),
        tip = i.lvl > 1 and string.format(ns.FrEn("Dès le niveau %d", "From level %d"), i.lvl) or nil }
    end
    -- La quête du moment : celle de ton journal d'abord, sinon la prochaine à prendre
    local cur
    for _, i in ipairs(st.quests) do if onQuest(i.id) then cur = i break end end
    cur = cur or st.next
    o.full = {}
    for _, i in ipairs(st.quests) do
      -- (celle de ton journal : une étape par objectif, avec ton avancement)
      local parts = not questDone(i.id) and G.questSteps(i.id) or { one(i) }
      for _, s in ipairs(parts) do
        if cur and i.id == cur.id then o.steps[#o.steps + 1] = s end
        o.full[#o.full + 1] = s
      end
    end
    if not cur then
      local lvl, want = UnitLevel("player") or 1, nil
      for _, i in ipairs(st.quests) do if not questDone(i.id) and i.lvl > lvl and (not want or i.lvl < want) then want = i.lvl end end
      o.steps[1] = want and { text = ns.FrEn("Niveau", "Level"), cur = lvl, need = want } or { text = ns.FrEn("Rien à prendre pour l'instant", "Nothing to take for now") }
    end
    o.steps[#o.steps + 1] = { text = ns.FrEn("Quêtes de la suite", "Quests in the chain"), cur = st.done, need = #st.quests }
    o.story = string.format(ns.FrEn("Une suite de ta classe, dès le niveau %d. La flèche va du donneur à l'objectif, puis à celui qui te récompense.", "A chain for your class, from level %d. The arrow goes from the giver to the objective, then to whoever rewards you."), m[2])
    return o
  end
end
end)
