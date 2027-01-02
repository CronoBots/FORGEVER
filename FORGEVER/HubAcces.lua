-- FORGEVER — PvE › Accès aux raids (02/01/2027, « que harmonisation soit présenté comme ceci ») : à gauche les accès, rangés par
-- genre ; à droite l'arbre de celui qu'on regarde. Chaque case est une étape, les traits disent ce qu'elle ouvre : vert, c'est
-- fait ; doré, c'est le moment ; gris, pas encore. Une chaîne courte montre tout (prendre, accomplir, rendre) ; une longue
-- n'ouvre en détail que l'étape du moment. L'état vient de ns:AttuneProgress (Guild.lua), les lieux de ns.AttuneQuest
-- (HubPerso.lua), les branches et les objectifs de ArbreAccesData.lua.
local _, ns = ...
ns.DeferModule("perso", function()
if not ns.HubEnv then return end
if setfenv then setfenv(1, ns.HubEnv) end

local I = "Interface\\Icons\\"
local LIST_W, GAP, HEAD_H, ROW, HROW = 244, 14, 78, 40, 28
local NODE_H, TALL_H, VGAP, HGAP, MINW = 50, 64, 26, 14, 152
local WIDTHS = { 340, 280, 222 } -- (largeur d'une case selon le nombre de colonnes)
local DETAIL_MAX = 4 -- (chaîne de quatre étapes au plus : toutes en détail)
local GREEN, GOLD, RED = { 0.3, 0.9, 0.42 }, { 1, 0.82, 0.3 }, { 1, 0.42, 0.38 }
local VERB = { take = { "Prendre", "Take" }, item = { "Objet", "Item" }, foe = { "Objectif", "Objective" }, goal = { "Objectif", "Objective" }, ret = { "Rendre", "Hand in" } }
local ICON = { take = "Interface\\GossipFrame\\AvailableQuestIcon", ret = "Interface\\GossipFrame\\ActiveQuestIcon", foe = I .. "Ability_Hunter_SniperShot", goal = I .. "INV_Misc_Spyglass_03",
  rep = I .. "INV_Misc_Token_ArgentDawn", level = I .. "Spell_Holy_BlessingOfStrength" }
local GROUPS = { { "raid", "Raids", "Raids" }, { "key", "Clés de donjon", "Dungeon keys" }, { "item", "Objets utiles", "Useful items" }, { "set", "Set de donjon", "Dungeon set" },
  { "soon", "Ouvrent bientôt", "Opening soon" }, { "done", "Terminés", "Completed" }, { "hidden", "Masqués", "Hidden" } }
local view
local function hideTip() GameTooltip:Hide() end

local function L(fr, en) return ns.FrEn(fr, en) end
local function level() return UnitLevel("player") or 60 end
local function onQuest(id)
  local f = C_QuestLog and C_QuestLog.IsOnQuest
  local ok, on = pcall(f or function() end, id)
  return ok and on == true
end
local function owned(id)
  local f = (C_Item and C_Item.GetItemCount) or GetItemCount
  local ok, n = pcall(f or function() end, id, true)
  return ok and ns.isNum(n) and n or 0
end
local function gameName(id, fr, en)
  local n = C_Item and C_Item.GetItemNameByID and C_Item.GetItemNameByID(id)
  return ns.isStr(n) and n ~= "" and n or fr and L(fr, en) or ns.CraftItemName(id)
end
local function placeName(p)
  if not p then return nil end
  local n = p.inst or p.map and ns._MapName and ns._MapName(p.map)
  return n and (n:gsub(" %(.-%)$", "")) or p.item and L("objet trouvé", "found item") or nil
end

---------------------------------------------------------------------------
-- L'arbre, sans rien dessiner : blocs empilés ; un bloc = des colonnes ; une colonne = des cases { depth, … }
---------------------------------------------------------------------------
-- Quête d'une étape, avec son départ (celui écrit dans la chaîne quand la base n'en a pas)
local function questOf(st)
  local aq = ns.AttuneQuest(st)
  local from, to = aq and aq.s, aq and aq.e
  if st.go and not (from and from.map) then from = { map = st.go[1], x = st.go[2], y = st.go[3], who = from and from.who, item = from and from.item } end
  if st.fin and not (to and to.map) then to = { map = st.fin[1], x = st.fin[2], y = st.fin[3], who = to and to.who } end
  if st.inst and not from then
    local m, x, y = ns.InstanceEntrance(st.inst)
    from = { map = m, x = x, y = y, inst = ns.InstanceName and ns.InstanceName(st.inst) }
  end
  return aq, from, to
end
-- La version de la quête que tu as vraiment prise (certaines existent en double)
local function taken(st) for _, q in ipairs(st.q or {}) do if onQuest(q) then return q end end end
-- Ce que l'étape demande : { { kind, name, icon, cur, need, done } }, au plus quatre ; le jeu d'abord (quête en cours)
local function goalsOf(x, aq)
  local st, out = x.step, {}
  local known = aq and ns.ATTUNE_GOALS[aq.id] or {}
  for _, b in ipairs(st.bring or {}) do
    local n = math.min(owned(b[1]), b[2])
    out[#out + 1] = { kind = "item", name = gameName(b[1]), item = b[1], cur = n, need = b[2], done = n >= b[2] }
  end
  if #out == 0 and x.state == "log" and taken(st) then
    local ok, list = pcall(C_QuestLog.GetQuestObjectives or function() end, taken(st))
    for _, o in ipairs(ok and type(list) == "table" and list or {}) do
      local t = type(o) == "table" and ns.isStr(o.text) and o.text or ""
      -- (le jeu écrit le compte avant ou après le nom : il est montré à part)
      local name = t:gsub("^%s*%d+/%d+%s+", ""):gsub("%s*:%s*%d+/%d+%s*$", "")
      if name:find("%S") then
        local g = { kind = o.type == "item" and "item" or "foe", name = name, done = o.finished == true, live = true }
        if ns.isNum(o.numRequired) and o.numRequired > 1 then g.need, g.cur = o.numRequired, math.min(ns.isNum(o.numFulfilled) and o.numFulfilled or 0, o.numRequired) end
        for _, k in ipairs(known) do if k[1] == "i" and name:find(gameName(k[2], k[3], k[4]), 1, true) then g.item = k[2] end end
        out[#out + 1] = g
      end
    end
  end
  if #out == 0 then
    local seen = {}
    for _, k in ipairs(known) do
      local name = k[1] == "i" and gameName(k[2], k[3], k[4]) or L(k[3], k[4])
      if not seen[name] then seen[name] = true; out[#out + 1] = { kind = k[1] == "i" and "item" or "foe", name = name, item = k[1] == "i" and k[2] or nil } end
    end
  end
  -- Rien de précis : l'objectif en une phrase, s'il y a autre chose à faire qu'aller parler à quelqu'un
  if #out == 0 and aq and aq.obj and (aq.s and aq.e and aq.s.who == aq.e.who) then out[1] = { kind = "goal", name = L("Objectif", "Objective"), text = aq.obj } end
  return out
end
local function merged(goals, aq)
  if #goals < 2 then return goals end
  local n = 0
  for _, g in ipairs(goals) do if g.done then n = n + 1 end end
  local names = {}
  for i, g in ipairs(goals) do names[i] = g.name end
  return { { kind = "goal", name = table.concat(names, ", "), text = aq and aq.obj, cur = n, need = #goals, done = n == #goals, live = goals[1].live } }
end
-- Cases d'une étape, du haut vers le bas : { { case, … }, … }. deep : prendre, accomplir, rendre ; one : une seule colonne
local function unit(i, x, deep, now, one)
  local st = x.step
  local aq, from, to = questOf(st)
  local base = { i = i, x = x, aq = aq, from = from, to = to, name = ns.Tr(ns.AttStepName(st)) }
  local function node(kind, t) for k, v in pairs(base) do if t[k] == nil then t[k] = v end end t.kind = kind; return t end
  local done = x.state == "done"
  local free = now and "now" or "todo"
  if st.item then return { { node("item", { state = done and "done" or free, item = st.item, name = gameName(st.item, ns.Tr(st.t), ns.Tr(st.t)) }) } } end
  if st.rep then
    local _, _, cur, max = ns._FactionProgress(st.rep[1])
    local hv = not done and ns.isNum(cur) and ns.isNum(max)
    return { { node("rep", { state = done and "done" or free, cur = hv and cur or nil, need = hv and max or nil }) } }
  end
  if not deep then return { { node("step", { state = done and "done" or x.state == "log" and "now" or free }) } } end
  local log = x.state == "log"
  local rows = { { node("take", { state = (done or log) and "done" or free }) } }
  -- La clé vient en acceptant la quête : l'accès est là, le reste de la quête n'y change rien
  if st.key then
    local have = done or owned(st.key) > 0
    if have then rows[1][1].state = "done" end
    rows[2] = { node("item", { state = have and "done" or log and "now" or "todo", item = st.key, name = gameName(st.key) }) }
    return rows
  end
  local goals = goalsOf(x, aq)
  if one or #goals > 4 then goals = merged(goals, aq) end
  if #goals > 0 then
    local row = {}
    for k, g in ipairs(goals) do g.goal = true; g.state = (done or log and (x.ready or g.done)) and "done" or log and "now" or "todo"; row[k] = node(g.kind, g) end
    rows[2] = row
  end
  rows[#rows + 1] = { node("ret", { state = done and "done" or log and (x.ready or #goals == 0) and "now" or "todo" }) }
  return rows
end
-- Étapes libres : celles dont les précédentes sont finies
local function openSteps(p)
  local free, first = {}, p.next
  if not first then return free end
  local byQuest = {}
  for i, x in ipairs(p.steps) do for _, q in ipairs(x.step.q or {}) do byQuest[q] = i end end
  local lead = p.steps[first].step.par
  for i = first, #p.steps do
    local x = p.steps[i]
    if i > first and not (lead and x.step.par) then break end
    local ok = x.state ~= "done" and not x.step.opt
    for _, q in ipairs(x.step.q or {}) do for _, b in ipairs(ns.ATTUNE_PRE[q] or {}) do local y = byQuest[b] and p.steps[byQuest[b]]; if y and y.state ~= "done" then ok = false end end end
    -- (un objet qui ne tombe qu'avec sa quête : la quête d'abord)
    if x.step.quest and not onQuest(x.step.quest) then ok = false end
    free[i] = ok or nil
  end
  return free
end
function ns._AccessTree(a, p)
  local free, blocks, more = openSteps(p), {}, {}
  local quests = 0
  for _, x in ipairs(p.steps) do if not x.step.opt then quests = quests + 1 end end
  local all = quests <= DETAIL_MAX
  local function deep(i, x) return x.step.q and (all or x.state == "log" or i == p.next) end
  local function row(nodes) local cols = {}; for c, n in ipairs(nodes) do n.depth = 0; cols[c] = { n } end blocks[#blocks + 1] = { cols = cols, h = 1, sinks = nodes, tops = nodes } end
  -- Le niveau demandé, en tête
  local first = p.steps[1]
  if first then
    local aq = ns.AttuneQuest(first.step)
    local info = ns.INSTANCE_INFO[first.step.inst or a.inst or 0]
    local need = a.set and 58 or aq and aq.req or info and info[1] or 0
    if need > 1 then row({ { kind = "level", state = (level() >= need or p.done) and "done" or "now", name = string.format(L("Atteindre le niveau %d", "Reach level %d"), need), need = level() < need and need or nil, cur = level() < need and level() or nil } }) end
  end
  local i, n = 1, #p.steps
  while i <= n do
    local x = p.steps[i]
    if x.step.opt then more[#more + 1] = { i, x }; i = i + 1
    elseif not x.step.par then
      for _, r in ipairs(unit(i, x, deep(i, x), free[i])) do row(r) end
      i = i + 1
    else
      local group, last = {}, i
      while last <= n and p.steps[last].step.par do
        if p.steps[last].step.opt then more[#more + 1] = { last, p.steps[last] } else group[#group + 1] = last end
        last = last + 1
      end
      -- Des objets demandés par la quête qui suit : elle se prend avant, et se rend après
      local nx = p.steps[last]
      local holds = nx and group[1] and nx.step.q and p.steps[group[1]].step.quest == nx.step.q[1]
      if holds then
        local _, from = questOf(nx.step)
        local on = onQuest(nx.step.q[1])
        row({ { kind = "take", i = last, x = nx, aq = ns.AttuneQuest(nx.step), from = from, name = ns.Tr(ns.AttStepName(nx.step)), state = (on or nx.state == "done") and "done" or p.next == group[1] and "now" or "todo" } })
      end
      -- Colonnes : une étape reste sous celle qui l'ouvre, les suivantes partent sur le côté
      local b = { cols = {}, h = 0, sinks = {}, tops = {}, links = {} }
      local byQuest, kids, roots = {}, {}, {}
      for _, k in ipairs(group) do for _, q in ipairs(p.steps[k].step.q or {}) do byQuest[q] = k end end
      for _, k in ipairs(group) do
        local up
        for _, q in ipairs(p.steps[k].step.q or {}) do for _, pre in ipairs(ns.ATTUNE_PRE[q] or {}) do up = up or byQuest[pre] end end
        if up then kids[up] = kids[up] or {}; table.insert(kids[up], k) else roots[#roots + 1] = k end
      end
      local flat = next(kids) == nil
      local function put(k, col, depth, parent)
        local cases, head, tail = unit(k, p.steps[k], (deep(k, p.steps[k]) or free[k]) and p.steps[k].step.q and (flat or p.steps[k].state == "log"), free[k], true), nil, nil
        for _, r in ipairs(cases) do
          local c = r[1]
          c.depth, c.col = depth, col
          table.insert(b.cols[col], c)
          if tail then b.links[#b.links + 1] = { tail, c } end
          head, tail, depth = head or c, c, depth + 1
        end
        b.h = math.max(b.h, depth)
        if parent then b.links[#b.links + 1] = { parent, head } else b.tops[#b.tops + 1] = head end
        if not kids[k] then b.sinks[#b.sinks + 1] = tail end
        for j, kid in ipairs(kids[k] or {}) do
          local c = col
          if j > 1 then b.cols[#b.cols + 1] = {}; c = #b.cols end
          put(kid, c, depth, tail)
        end
      end
      for _, k in ipairs(roots) do b.cols[#b.cols + 1] = {}; put(k, #b.cols, 0) end
      if #group > 0 then blocks[#blocks + 1] = b end
      i = last
      if holds then
        local rows = unit(last, nx, true, false)
        local ret = rows[#rows][1]
        ret.state = nx.state == "done" and "done" or nx.ready and "now" or "todo"
        row({ ret }); i = last + 1
      end
    end
  end
  return blocks, more
end

---------------------------------------------------------------------------
-- Membres de la guilde arrivés à chaque étape (fiches partagées). Une fiche donne le nombre d'étapes faites : sûr tant que
-- l'ordre est imposé, donc rien après la première étape libre.
---------------------------------------------------------------------------
local function guildAt(a, p)
  local at, have = {}, {}
  if a.set or not ns.GuildMe or not ns:GuildDB() then return at, have end
  local stop = #p.steps
  for i, x in ipairs(p.steps) do if x.step.par or x.step.opt or x.step.rep then stop = i - 1 break end end
  local mine, roster = ns.GuildMe(), ns:GuildRoster()
  for name, m in pairs(ns:GuildMembersAndMe()) do
    if name ~= mine and roster[name] then
      local n = m.attStep and m.attStep[a.key] or 0
      if m.att and m.att[a.key] then have[#have + 1] = ns.ShortName(name)
      elseif n > 0 and n < stop then at[n + 1] = at[n + 1] or {}; table.insert(at[n + 1], ns.ShortName(name)) end
    end
  end
  table.sort(have); for _, t in pairs(at) do table.sort(t) end
  return at, have
end

---------------------------------------------------------------------------
-- Clic et infobulle d'une case
---------------------------------------------------------------------------
local function liveSpot(n)
  local G = ns.Goals
  for _, s in ipairs(G and taken(n.x.step) and G.questSteps(taken(n.x.step)) or {}) do if s.at and (not n.goal or not n.live or s.text == n.name or n.kind == "goal") then return s.at end end
end
local function target(n)
  if n.kind == "level" or n.kind == "final" or n.kind == "rep" then return nil end
  if n.kind == "ret" then return n.to end
  if n.kind == "step" and n.x.state == "log" then return n.x.ready and n.to or liveSpot(n) end
  if n.goal then return n.state == "now" and liveSpot(n) or nil end
  return n.from
end
local function go(n, back)
  local p = target(n)
  if back then p = n.to end
  if p and p.map then ns.GoTo(p.map, p.x, p.y, (n.goal or n.kind == "item") and n.name or ns.Tr(ns.AttStepName(n.x.step)) .. ((back or n.kind == "ret" or n.kind == "step" and n.x.ready) and " · " .. ns.Tr("à rendre") or ""), true) end
end
local function tipLines(n)
  local t = {}
  local function add(s) if s and s ~= "" then t[#t + 1] = s end end
  if n.kind == "level" then return t end
  if n.kind == "final" then
    if #n.have > 0 then add("|cffffd100" .. L("Dans ta guilde, ils l'ont :", "In your guild, they have it:") .. "|r " .. table.concat(n.have, ", ", 1, math.min(12, #n.have)) .. (#n.have > 12 and "…" or "")) end
    return t
  end
  local st, aq = n.x.step, n.aq
  add((n.x.state == "done" or n.state == "done" and n.kind ~= "take") and "|cff4dff66" .. L("Fait", "Done") .. "|r" or n.x.ready and "|cff4dff66" .. L("Objectif accompli : à rendre", "Objective complete: hand it in") .. "|r" or n.x.state == "log" and "|cffffd100" .. L("Dans ton journal", "In your log") .. "|r" or nil)
  if st.quest and n.state == "todo" then add("|cffff8000" .. L("Prends d'abord la quête qui le demande", "First take the quest that asks for it") .. "|r") end
  if n.goal and n.state == "todo" then add("|cffff8000" .. L("Prends d'abord la quête", "First take the quest") .. "|r") end
  if aq and aq.lvl and aq.lvl > 0 then
    add(aq.req and aq.req > 0 and string.format(L("Niveau %d · dès le niveau %d", "Level %d · from level %d"), aq.lvl, aq.req) or string.format(L("Niveau %d", "Level %d"), aq.lvl))
  end
  if st.rep then
    local at = ns:FactionStanding(st.rep[1])
    if at and ns.REP_LABELS[at] then add(ns.Tr("Ta réputation :") .. " " .. ns.Tr(ns.REP_LABELS[at]) .. (n.cur and string.format(" (%d / %d)", n.cur, n.need) or "")) end
  end
  if aq and aq.obj then add("|cffffd100" .. ns.Tr("Objectif :") .. "|r " .. aq.obj) end
  add(st.z and "|cffffd100" .. L("Où :", "Where:") .. "|r " .. ns.Tr(st.z))
  add(st.how and ns.Tr(st.how))
  add(ns.SetStepNeeds(st))
  add(st.give and L("Tu y gagnes : ", "You get: ") .. ns.Tr(st.give))
  if n.from and not st.item then add("|cffffd100" .. ns.Tr("Départ :") .. "|r " .. ns._AttPlaceText(n.from)) end
  if n.to then add("|cffffd100" .. ns.Tr("À rendre :") .. "|r " .. ns._AttPlaceText(n.to)) end
  if n.guild then add("|cff7fb8ff" .. L("Ta guilde en est là : ", "Your guild is here: ") .. table.concat(n.guild, ", ", 1, math.min(12, #n.guild)) .. (#n.guild > 12 and "…" or "") .. "|r") end
  local p, click = target(n), {}
  if p and p.map then click[1] = n.kind == "ret" and L("Clic : où la rendre", "Click: where to hand it in") or L("Clic : t'y mener", "Click: lead you there") end
  if n.to and n.to.map and n.kind ~= "ret" then click[#click + 1] = ns.Tr("clic droit : repère où la rendre") end
  if #click > 0 then add("|cff9a9a9a" .. table.concat(click, " · ") .. "|r") end
  return t
end
ns._AccessTip, ns._AccessGo = tipLines, go -- (tests)

---------------------------------------------------------------------------
-- Dessin
---------------------------------------------------------------------------
local function nodeFrame(i)
  local f = view.nodes[i]
  if f then return f end
  f = CreateFrame("Button", nil, view.page); view.nodes[i] = f
  f:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  f.box = box(f, "BACKGROUND", 7)
  f.edge = f:CreateTexture(nil, "ARTWORK", nil, 0); f.edge:SetTexture(WHITE); f.edge:SetSize(34, 34); f.edge:SetPoint("LEFT", 8, 0)
  f.icon = f:CreateTexture(nil, "ARTWORK", nil, 1); f.icon:SetPoint("CENTER", f.edge, "CENTER")
  f.mark = f:CreateTexture(nil, "OVERLAY"); f.mark:SetSize(16, 16); f.mark:SetPoint("TOPRIGHT", -6, -7); f.mark:SetTexture("Interface\\RaidFrame\\ReadyCheck-Ready")
  f.count = text(f, "GameFontHighlightSmall", 12, "medium"); f.count:SetPoint("TOPRIGHT", -8, -9); f.count:SetJustifyH("RIGHT")
  f.name = text(f, "GameFontNormal", 13, "medium"); f.name:SetJustifyH("LEFT"); f.name:SetWordWrap(false)
  f.sub = text(f, "GameFontHighlightSmall", 12); f.sub:SetPoint("BOTTOMLEFT", f.edge, "BOTTOMRIGHT", 9, 0); f.sub:SetPoint("RIGHT", -8, 0); f.sub:SetJustifyH("LEFT"); f.sub:SetWordWrap(false)
  f.pill = CreateFrame("Frame", nil, f); f.pill:SetSize(22, 18); f.pill:SetPoint("CENTER", f, "TOPRIGHT", -42, 0); f.pill.box = box(f.pill, "BACKGROUND", 6)
  f.pill.n = text(f.pill, "GameFontHighlightSmall", 12, "medium"); f.pill.n:SetPoint("CENTER")
  f.n = false
  function f:Paint(over)
    local s, t, st = skin(), ns._Tones(), self.n.state
    local fill = st == "done" and { 0.055, 0.17, 0.115 } or st == "now" and { 0.17, 0.14, 0.07 } or st == "no" and { 0.2, 0.075, 0.085 } or t.well
    if over then fill = { fill[1] * 1.35 + 0.015, fill[2] * 1.35 + 0.015, fill[3] * 1.35 + 0.015 } end
    self.box:SetColors(fill, st == "done" and { 0.16, 0.45, 0.25 } or st == "now" and GOLD or st == "no" and { 0.6, 0.2, 0.2 } or s.border)
  end
  f:SetScript("OnEnter", function(self)
    self:Paint(true)
    local lines = tipLines(self.n)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:AddLine(self.n.name, 1, 0.82, 0, true)
    for _, l in ipairs(lines) do GameTooltip:AddLine(l, 1, 1, 1, true) end
    GameTooltip:Show()
  end)
  f:SetScript("OnLeave", function(self) self:Paint(false); hideTip() end)
  f:SetScript("OnClick", function(self, b) if self.n.x then go(self.n, b == "RightButton") end end)
  return f
end
local function line(x1, y1, x2, y2, c, a)
  view.nLine = view.nLine + 1
  local t = view.lines[view.nLine]
  if not t then t = view.page:CreateTexture(nil, "BACKGROUND", nil, 1); t:SetTexture(WHITE); view.lines[view.nLine] = t end
  local W2 = 3
  t:ClearAllPoints(); t:SetPoint("TOPLEFT", math.min(x1, x2) - W2 / 2, -math.min(y1, y2) + (y1 == y2 and W2 / 2 or 0))
  t:SetSize(math.abs(x2 - x1) + W2, math.max(W2, math.abs(y2 - y1)))
  t:SetVertexColor(c[1], c[2], c[3], a or 1); t:Show()
end
local GREY = { 0.27, 0.31, 0.42 }
local function wire(from, to) return from.state == "done" and (to.state == "done" and GREEN or to.state == "now" and GOLD) or GREY end
-- Une case vers une autre, par un coude à mi-hauteur
local function link(a, b)
  local c = wire(a, b)
  local y = b.y - VGAP / 2
  if a.cx == b.cx then line(a.cx, a.y + a.h, b.cx, b.y, c) return end
  line(a.cx, a.y + a.h, a.cx, y, c); line(a.cx, y, b.cx, y, c); line(b.cx, y, b.cx, b.y, c)
end
-- Toutes les fins d'un bloc vers tous les débuts du suivant : un trait commun à mi-hauteur
local function bus(ends, tops, y)
  local lo, hi, best = math.huge, -math.huge, GREY
  local done = true
  for _, n in ipairs(ends) do lo, hi = math.min(lo, n.cx), math.max(hi, n.cx); if n.state ~= "done" then done = false end end
  local any
  for _, n in ipairs(tops) do lo, hi = math.min(lo, n.cx), math.max(hi, n.cx); if n.state == "now" then any = GOLD end end
  local full = done
  for _, n in ipairs(tops) do if n.state ~= "done" then full = false end end
  if done then best = full and GREEN or any or GREY end
  if hi > lo then line(lo, y, hi, y, best) end
  for _, n in ipairs(ends) do line(n.cx, n.y + n.h, n.cx, y, n.state == "done" and GREEN or GREY) end
  for _, n in ipairs(tops) do line(n.cx, y, n.cx, n.y, done and (n.state == "done" and GREEN or n.state == "now" and GOLD) or n.state == "done" and GREEN or GREY) end
end

local function paintNode(n, w)
  view.nNode = view.nNode + 1
  local f, s = nodeFrame(view.nNode), skin()
  f.n = n; n.f = f
  local tall = n.h > NODE_H -- (colonne étroite : titre sur deux lignes, petite image)
  f:SetSize(w, n.h); f:ClearAllPoints(); f:SetPoint("TOPLEFT", n.cx - w / 2, -n.y)
  local st = n.x and n.x.step
  local flat = n.kind == "take" or n.kind == "ret" or n.kind == "step" -- (signes de quête du jeu : sans contour)
  local pic = n.kind == "final" and n.icon or n.item and itemIcon(n.item) or n.kind == "step" and (n.x.state == "log" and ICON.ret or ICON.take) or ICON[n.kind] or I .. "INV_Misc_Bag_08"
  f.edge:SetVertexColor(rgb(s.border)); f.edge:SetAlpha(flat and 0 or 1)
  f.edge:SetSize(tall and 26 or 34, tall and 26 or 34); f.edge:ClearAllPoints(); f.edge:SetPoint("LEFT", tall and 6 or 8, 0)
  f.icon:SetTexture(pic); local px = tall and 24 or flat and 28 or 32; f.icon:SetSize(px, px)
  if flat then f.icon:SetTexCoord(0, 1, 0, 1) else f.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92) end
  local dim = n.state == "todo"
  if f.icon.SetDesaturated then f.icon:SetDesaturated(dim) end
  f.icon:SetAlpha(dim and 0.7 or 1)
  f.name:SetText(n.short or n.name); f.name:SetTextColor(rgb(n.state == "no" and RED or dim and ns._Tones().label or s.text))
  local right = ""
  if n.state ~= "done" and n.need then right = "|cffffd100" .. n.cur .. "|r / " .. n.need
  elseif w >= 300 and st and n.state ~= "done" then right = st.give and "|cffffd100" .. ns.Tr(st.give) .. "|r" or "" end
  f.count:SetText(right); f.count:SetTextColor(rgb(s.muted))
  f.mark:SetShown(n.state == "done")
  f.name:ClearAllPoints(); f.name:SetPoint("TOPLEFT", tall and 39 or 51, tall and -7 or -9); f.name:SetWordWrap(tall); f.name:SetMaxLines(tall and 2 or 1); ns.Theme.font(f.name, "medium", tall and 12 or 13)
  f.sub:ClearAllPoints(); f.sub:SetPoint("BOTTOMLEFT", tall and 39 or 51, 8); f.sub:SetPoint("RIGHT", -8, 0)
  if n.state == "done" then f.name:SetPoint("RIGHT", f.mark, "LEFT", -4, 0) elseif right ~= "" then f.name:SetPoint("RIGHT", f.count, "LEFT", -6, 0) else f.name:SetPoint("RIGHT", -8, 0) end
  -- Seconde ligne : quoi faire, et où
  local sub
  local function verb(k) return (n.state == "done" and "|cff8fbf9c" or n.state == "todo" and "|cffb9c4dc" or "|cffffd100") .. L(VERB[k][1], VERB[k][2]) .. "|r" end
  local function where(p) return placeName(p) or st and st.z and ns.Tr(st.z) or "" end
  if n.kind == "level" then sub = n.state == "done" and L("Niveau atteint", "Level reached") or L("Niveau demandé", "Required level")
  elseif n.kind == "final" then sub = n.sub
  elseif n.kind == "rep" then sub = ns.Tr(st.z)
  elseif n.kind == "take" then sub = verb("take") .. " · " .. where(n.from)
  elseif n.kind == "ret" then sub = verb("ret") .. " · " .. where(n.to)
  elseif n.goal then sub = n.text and n.kind == "goal" and n.text or verb(n.kind) .. " · " .. ns.Tr(st.z)
  elseif n.kind == "item" then sub = verb("item") .. " · " .. ns.Tr(st.z)
  elseif n.state == "done" then sub = where(n.from)
  elseif n.x.state == "log" then sub = n.x.ready and verb("ret") .. " · " .. where(n.to) or "|cffffd100" .. L("En cours", "In progress") .. "|r · " .. ns.Tr(st.z)
  else sub = ns.SetStepNeeds(st) or verb("take") .. " · " .. where(n.from) end
  f.sub:SetText(sub or ""); f.sub:SetTextColor(rgb(s.muted))
  local g = n.kind == "final" and n.have or n.guild
  f.pill:SetShown(g and #g > 0 or false)
  if g and #g > 0 then f.pill:SetWidth(#g > 99 and 34 or 24); f.pill.box:SetColors({ 0.12, 0.32, 0.58 }, { 0.3, 0.55, 0.9 }); f.pill.n:SetText(tostring(#g)); f.pill.n:SetTextColor(1, 1, 1) end
  f:Paint(false); f:Show()
end

local function treeHeight() return BODY_H + LIST_TOP - HEAD_H - 10 - (view.buy:IsShown() and 34 or 0) end
local function scrollTree(y)
  local vh, sc = treeHeight(), view.scale
  local total = view.total * sc
  view.off = math.max(0, math.min(y, total - vh))
  view.page:ClearAllPoints(); view.page:SetPoint("TOPLEFT", 0, view.off / sc)
  view.bar:SetLong(vh - 8); view.bar:Set(view.off, vh, total)
  view.fadeT:SetShown(total - view.off - vh > 2)
end
local function scrollList(y)
  local vh = BODY_H + LIST_TOP - 62
  view.lOff = math.max(0, math.min(y, view.lTotal - vh))
  view.lPage:ClearAllPoints(); view.lPage:SetPoint("TOPLEFT", 0, view.lOff)
  view.lBar:SetLong(vh - 8); view.lBar:Set(view.lOff, vh, view.lTotal)
end
local function drawTree(e, keep)
  local a, p = e.a, e.p
  local w = BODY_W - LIST_W - GAP
  view.nNode, view.nLine = 0, 0
  local blocks, more = ns._AccessTree(a, p)
  local at, have = guildAt(a, p)
  local final = { kind = "final", state = e.done and "done" or "no", icon = attIcon(a), name = e.done and (a.set and L("Ton set est amélioré", "Your set is upgraded") or L("Accès obtenu", "Access earned")) or L("Pas encore obtenu", "Not earned yet"), sub = ns.Tr(a.name), have = have, depth = 0 }
  blocks[#blocks + 1] = { cols = { { final } }, h = 1, sinks = { final }, tops = { final } }
  if #more > 0 then
    local cols, all = {}, {}
    for c, m in ipairs(more) do local n = unit(m[1], m[2], false, e.done and m[2].state ~= "done")[1][1]; n.depth = 0; cols[c] = { n }; all[c] = n end
    blocks[#blocks + 1] = { cols = cols, h = 1, sinks = all, tops = all, more = true }
  end
  -- « L'épreuve des crânes, Somnus », « … , Clairvoyant » côte à côte : seule la fin les distingue
  for _, b in ipairs(blocks) do
    local heads = {}
    for _, col in ipairs(b.cols) do local h = col[1].i and col[1].name:match("^(.-), "); if h then heads[h] = (heads[h] or 0) + 1 end end
    for _, col in ipairs(b.cols) do for _, n in ipairs(col) do local h, e2 = n.name:match("^(.-), (.+)$"); if h and (heads[h] or 0) > 1 and n.kind ~= "goal" then n.short = e2 end end end
  end
  local widest = 1
  for _, b in ipairs(blocks) do widest = math.max(widest, #b.cols) end
  -- Trop de colonnes pour la place : l'arbre entier rapetisse, rien ne déborde
  local room = w - 28
  local need = widest * MINW + (widest - 1) * HGAP
  view.scale = math.min(1, room / need)
  view.page:SetScale(view.scale)
  local inner = room / view.scale
  local cx0, y, before, now = 10 + inner / 2, 12, nil, nil
  view.more:Hide()
  for _, b in ipairs(blocks) do
    local k = #b.cols
    local nw = math.floor(math.min(WIDTHS[k] or 400, (inner - (k - 1) * HGAP) / k))
    local left = cx0 - (k * nw + (k - 1) * HGAP) / 2
    if b.more then view.more:SetText(L("En plus, si tu veux", "Extra, if you want")); view.more:SetTextColor(rgb(skin().muted)); view.more:ClearAllPoints(); view.more:SetPoint("TOP", view.page, "TOPLEFT", cx0, -y); view.more:Show(); y = y + 24 end
    local h = nw < WIDTHS[3] and TALL_H or NODE_H
    for c, col in ipairs(b.cols) do for _, n in ipairs(col) do n.h, n.w, n.cx, n.y = h, nw, left + (c - 1) * (nw + HGAP) + nw / 2, y + n.depth * (h + VGAP); n.guild = n.i and (n.kind == "take" or n.kind == "step" or n.kind == "item") and at[n.i] or nil end end
    if before and not b.more then bus(before.sinks, b.tops, y - VGAP / 2) end
    for _, l in ipairs(b.links or {}) do link(l[1], l[2]) end
    for _, col in ipairs(b.cols) do for _, n in ipairs(col) do paintNode(n, nw); if n.state == "now" and not now and n.kind ~= "level" then now = n end end end
    y = y + b.h * (h + VGAP)
    before = b
  end
  for i = view.nNode + 1, #view.nodes do view.nodes[i]:Hide() end
  for i = view.nLine + 1, #view.lines do view.lines[i]:Hide() end
  view.total, view.wide = y, inner + 20
  view.page:SetSize(inner + 20, y)
  view.blocks = blocks -- (tests)
  -- À l'ouverture : l'étape du moment au milieu
  scrollTree(keep and view.off or now and now.y * view.scale - treeHeight() / 2 + NODE_H or 0)
end

local function listRow(i)
  local r = view.rows[i]
  if r then return r end
  r = CreateFrame("Button", nil, view.lPage); view.rows[i] = r
  r:SetSize(LIST_W - 12, ROW)
  r.bg = r:CreateTexture(nil, "BACKGROUND"); r.bg:SetAllPoints(); r.bg:SetTexture(WHITE)
  r.bar = r:CreateTexture(nil, "ARTWORK"); r.bar:SetTexture(WHITE); r.bar:SetWidth(3); r.bar:SetPoint("TOPLEFT", 0, -5); r.bar:SetPoint("BOTTOMLEFT", 0, 5)
  r.icon = r:CreateTexture(nil, "ARTWORK"); r.icon:SetSize(26, 26); r.icon:SetPoint("LEFT", 10, 0); r.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  r.right = text(r, "GameFontHighlightSmall", 12, "medium"); r.right:SetPoint("RIGHT", -10, 0); r.right:SetJustifyH("RIGHT")
  r.ok = r:CreateTexture(nil, "ARTWORK"); r.ok:SetSize(16, 16); r.ok:SetPoint("RIGHT", -10, 0); r.ok:SetTexture("Interface\\RaidFrame\\ReadyCheck-Ready")
  r.name = text(r, "GameFontHighlight", 13, "medium"); r.name:SetPoint("TOPLEFT", 44, -5); r.name:SetPoint("RIGHT", r.right, "LEFT", -6, 0); r.name:SetWordWrap(false)
  r.sub = text(r, "GameFontHighlightSmall", 12); r.sub:SetPoint("BOTTOMLEFT", 44, 5); r.sub:SetPoint("RIGHT", r.right, "LEFT", -6, 0); r.sub:SetWordWrap(false)
  r.on, r.go = false, false
  function r:Paint(over) local c = skin().hover; self.bg:SetVertexColor(c[1], c[2], c[3], (self.on or over) and 1 or 0) end
  r:SetScript("OnEnter", function(self)
    self:Paint(true)
    if self.tip then GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:AddLine(self.tip[1], 1, 0.82, 0, true); GameTooltip:AddLine(self.tip[2], 1, 1, 1, true); GameTooltip:Show() end
  end)
  r:SetScript("OnLeave", function(self) self:Paint(false); hideTip() end)
  r:SetScript("OnClick", function(self) if self.go then self.go() end end)
  r.tip = false
  return r
end
local function listHead(i)
  local h = view.heads[i]
  if h then return h end
  h = CreateFrame("Button", nil, view.lPage); view.heads[i] = h
  h:SetSize(LIST_W - 12, HROW)
  h.text = text(h, "GameFontHighlightSmall", 12, "bold"); h.text:SetPoint("LEFT", 8, -2)
  h.sign = h:CreateTexture(nil, "ARTWORK"); h.sign:SetSize(14, 14); h.sign:SetPoint("RIGHT", -10, -2)
  h.g = false
  h:SetScript("OnClick", function(self) hub.attFold[self.g] = not hub.attFold[self.g]; ns:ShowHub("attune") end)
  return h
end
local function build()
  local v = CreateFrame("Frame", nil, hub.body)
  v:SetPoint("TOPLEFT", hub.body, "TOPLEFT", 0, LIST_TOP); v:SetPoint("BOTTOMRIGHT", hub.body, "BOTTOMRIGHT", 0, 0)
  v.nodes, v.lines, v.rows, v.heads, v.off, v.lOff, v.total, v.lTotal, v.scale, v.nNode, v.nLine = {}, {}, {}, {}, 0, 0, 1, 1, 1, 0, 0
  -- Colonne des accès
  local l = CreateFrame("Frame", nil, v); v.list = l
  l:SetPoint("TOPLEFT"); l:SetPoint("BOTTOMLEFT"); l:SetWidth(LIST_W); l.box = box(l, "BACKGROUND", 8)
  v.sum = text(l, "GameFontNormal", 14, "bold"); v.sum:SetPoint("TOPLEFT", 14, -13)
  v.sumT = l:CreateTexture(nil, "ARTWORK", nil, 0); v.sumT:SetTexture(WHITE); v.sumT:SetHeight(4); v.sumT:SetPoint("TOPLEFT", 14, -38); v.sumT:SetPoint("RIGHT", -14, 0)
  v.sumF = l:CreateTexture(nil, "ARTWORK", nil, 1); v.sumF:SetTexture(WHITE); v.sumF:SetHeight(4); v.sumF:SetPoint("TOPLEFT", 14, -38)
  local lc = CreateFrame("Frame", nil, l); lc:SetPoint("TOPLEFT", 6, -52); lc:SetPoint("BOTTOMRIGHT", -6, 8)
  if lc.SetClipsChildren then pcall(lc.SetClipsChildren, lc, true) end
  v.lPage = CreateFrame("Frame", nil, lc); v.lPage:SetPoint("TOPLEFT")
  v.lBar = ns._HubSlimBar(l, 100, function(y) scrollList(y) end); v.lBar:SetPoint("TOPRIGHT", -1, -54)
  l:EnableMouseWheel(true); l:SetScript("OnMouseWheel", function(_, d) scrollList(view.lOff - d * 60) end)
  -- En-tête de l'accès
  local r = CreateFrame("Frame", nil, v); v.right = r
  r:SetPoint("TOPLEFT", LIST_W + GAP, 0); r:SetPoint("BOTTOMRIGHT"); r.box = box(r, "BACKGROUND", 8)
  v.edge = r:CreateTexture(nil, "ARTWORK", nil, 0); v.edge:SetTexture(WHITE); v.edge:SetSize(46, 46); v.edge:SetPoint("TOPLEFT", 16, -14)
  v.icon = r:CreateTexture(nil, "ARTWORK", nil, 1); v.icon:SetSize(44, 44); v.icon:SetPoint("CENTER", v.edge, "CENTER"); v.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  v.num = text(r, "GameFontNormalLarge", 16, "bold"); v.num:SetPoint("TOPRIGHT", -18, -15); v.num:SetJustifyH("RIGHT")
  v.title = text(r, "GameFontNormalLarge", 18, "bold"); v.title:SetPoint("TOPLEFT", 74, -12); v.title:SetPoint("RIGHT", v.num, "LEFT", -12, 0); v.title:SetWordWrap(false)
  v.state = text(r, "GameFontHighlightSmall", 12); v.state:SetPoint("TOPLEFT", 74, -36); v.state:SetPoint("RIGHT", -18, 0); v.state:SetWordWrap(false)
  v.track = r:CreateTexture(nil, "ARTWORK", nil, 0); v.track:SetTexture(WHITE); v.track:SetHeight(5); v.track:SetPoint("TOPLEFT", 74, -56); v.track:SetPoint("RIGHT", -18, 0)
  v.fill = r:CreateTexture(nil, "ARTWORK", nil, 1); v.fill:SetTexture(WHITE); v.fill:SetHeight(5); v.fill:SetPoint("TOPLEFT", 74, -56)
  v.sep = r:CreateTexture(nil, "ARTWORK"); v.sep:SetTexture(WHITE); v.sep:SetHeight(1); v.sep:SetPoint("TOPLEFT", 1, -HEAD_H + 4); v.sep:SetPoint("RIGHT", -1, 0)
  -- Décor : l'écran de l'instance que l'accès ouvre, en haut, fondu dans le fond
  v.art = r:CreateTexture(nil, "BACKGROUND", nil, 2); v.art:SetPoint("TOPLEFT", 2, -2); v.art:SetPoint("TOPRIGHT", -2, -2)
  v.artLow = ns.Theme.fade(r, "BACKGROUND", 3, "up"); v.artLow:SetAllPoints(v.art)
  v.artLeft = ns.Theme.fade(r, "BACKGROUND", 4, "right"); v.artLeft:SetPoint("TOPLEFT", v.art); v.artLeft:SetPoint("BOTTOMLEFT", v.art)
  -- Set de donjon : ce qui s'achète d'avance
  v.buy = CreateFrame("Button", nil, r); v.buy:SetPoint("TOPLEFT", 12, -HEAD_H - 2); v.buy:SetPoint("RIGHT", -12, 0); v.buy:SetHeight(30); v.buy.box = box(v.buy, "BACKGROUND", 6)
  v.buy.cost = text(v.buy, "GameFontHighlightSmall", 12, "medium"); v.buy.cost:SetPoint("RIGHT", -12, 0)
  v.buy.text = text(v.buy, "GameFontHighlightSmall", 12); v.buy.text:SetPoint("LEFT", 12, 0); v.buy.text:SetPoint("RIGHT", v.buy.cost, "LEFT", -10, 0); v.buy.text:SetWordWrap(false)
  v.buy.tip = false
  v.buy:SetScript("OnEnter", function(self) GameTooltip:SetOwner(self, "ANCHOR_BOTTOM"); GameTooltip:AddLine(ns.Tr("À préparer d'avance"), 1, 0.82, 0); for _, t in ipairs(self.tip or {}) do GameTooltip:AddLine(t, 1, 1, 1, true) end GameTooltip:Show() end)
  v.buy:SetScript("OnLeave", hideTip); v.buy:Hide()
  v.clip = CreateFrame("Frame", nil, r); v.clip:SetPoint("BOTTOMRIGHT", -4, 4)
  if v.clip.SetClipsChildren then pcall(v.clip.SetClipsChildren, v.clip, true) end
  v.page = CreateFrame("Frame", nil, v.clip); v.page:SetPoint("TOPLEFT")
  v.more = text(v.page, "GameFontHighlightSmall", 12, "medium")
  v.fadeT = CreateFrame("Frame", nil, r); v.fadeT:SetPoint("BOTTOMLEFT", 2, 2); v.fadeT:SetPoint("BOTTOMRIGHT", -12, 2); v.fadeT:SetHeight(30); v.fadeT:SetFrameLevel((v.page:GetFrameLevel() or 1) + 20)
  v.fadeT.t = ns.Theme.fade(v.fadeT, "OVERLAY", 0, "up"); v.fadeT.t:SetAllPoints()
  v.bar = ns._HubSlimBar(r, 100, function(y) scrollTree(y) end); v.bar:SetPoint("TOPRIGHT", -2, -HEAD_H)
  r:EnableMouseWheel(true); r:SetScript("OnMouseWheel", function(_, d) scrollTree(view.off - d * 76) end)
  ns._EXTRA_VIEWS = ns._EXTRA_VIEWS or {}
  ns._EXTRA_VIEWS.access = v -- (cachée avec les autres quand la page change)
  ns._AccessView = v -- (tests)
  return v
end

-- Ouvre la page sur un accès (raids de la semaine, donjons, accueil, objectifs suivis)
local function hiddenSet()
  ns.db.attHide = type(ns.db.attHide) == "table" and ns.db.attHide or {}
  local t = ns.db.attHide[ns.charKey]
  if type(t) ~= "table" then t = {}; ns.db.attHide[ns.charKey] = t end
  return t
end
-- Un accès qui ne t'intéresse pas (par personnage) : rangé tout en bas, hors des comptes et des autres vues
function ns.AttHide(key, on) hiddenSet()[key] = on and true or nil end
function ns._OpenAccess(key) if hub then hub.attKey, hub.attView = key, "tree" end ns:ShowHub("attune"); if hub and hub.attKey ~= key then hub.attKey = key; ns:ShowHub("attune") end end

-- Les accès de ton personnage, dans l'ordre de la colonne : { group, a, p, done, n, when, sub }
local function entries()
  local rec, out = ns:UpdateMyRecord(), {}
  local function add(a, st, when)
    local p = ns:AttuneProgress(a)
    local e = { a = a, p = p, n = p.count, when = when, key = a.key, manual = not a.set and rec.attManual and rec.attManual[a.key] }
    if a.set then e.done = p.done else e.done = ns.AttOf(rec, a.key) and true or false end
    e.hidden = hiddenSet()[a.key] or false
    e.group = e.hidden and "hidden" or e.done and "done" or st == "soon" and "soon" or a.set and "set" or a.kind
    e.next = not e.done and p.next and p.steps[p.next] or nil
    local aq = e.next and ns.AttuneQuest(e.next.step)
    local info = e.next and ns.INSTANCE_INFO[e.next.step.inst or a.inst or 0]
    local from = a.set and 58 or aq and aq.req or info and info[1] or 0
    e.from = e.next and from > level() and from or nil
    local short, where = ns.Tr(a.name):match("^(.-) %((.+)%)$")
    e.name = short or ns.Tr(a.name)
    e.sub = when and "|cffffd100" .. L("Ouvre le ", "Opens ") .. when:gsub("^(%d+)-(%d+)-(%d+)$", ns.LANG == "en" and "%2/%3" or "%3/%2") .. "|r" or e.from and "|cffff8000" .. L("dès le niveau ", "from level ") .. e.from .. "|r"
      or where or a.kind == "raid" and L("Raid", "Raid") or a.set and L("dès le niveau 58", "from level 58") or ""
    out[#out + 1] = e
  end
  for _, a in ipairs(ns.ATTUNEMENTS) do local st, when = ns:AttuneState(a.key); if st ~= "closed" then add(a, st, st == "soon" and when or nil) end end
  add(ns.DungeonSet(), "open")
  return out
end
ns._AccessEntries = entries -- (autres vues : HubAccesVues.lua)
ns._AccessBox = box

PAGE_FUNCS.attune = function()
  clearToolbar()
  hub.pageTitle:SetText("Accès aux raids")
  for _, k in ipairs({ "access", "accessTable" }) do local f = ns._EXTRA_VIEWS and ns._EXTRA_VIEWS[k]; if f then f:Hide() end end
  ns._ToolChoice(1, "", { { "tree", L("Étapes", "Steps") }, { "left", L("Reste à faire", "Left to do") }, { "chars", L("Mes personnages", "My characters") }, { "group", L("Mon groupe", "My group") } },
    hub.attView, function(v) hub.attView, hub.attAsked = v, false; resetScroll(); ns:ShowHub("attune") end)
  local other = ns._AccessViews and ns._AccessViews[hub.attView]
  if other then return other() end
  view = view or build()
  hub.pageSub:SetText("Clique sur une étape pour y être mené. Clic droit : où la rendre.")
  hub.scroll:Hide(); ns._HideRows()
  view:Show()
  local s, a, t = skin(), accent(), ns._Tones()
  local list, by, got, all = entries(), {}, 0, 0
  for i, e in ipairs(list) do
    by[e.group] = by[e.group] or {}; table.insert(by[e.group], e); e.at = i
    if not e.a.set and not e.when and not e.hidden then all = all + 1; if e.done then got = got + 1 end end
  end
  -- Commencés d'abord, le plus avancé en tête
  local function part(e) return not e.done and e.n > 0 and e.n / math.max(1, e.p.total) or 0 end
  local function before(x, y) if part(x) ~= part(y) then return part(x) > part(y) end return x.at < y.at end
  local sel, best, first
  for _, g in ipairs(GROUPS) do
    table.sort(by[g[1]] or {}, before)
    for _, e in ipairs(by[g[1]] or {}) do
      if e.key == hub.attKey then sel = e end
      if not e.a.set and not e.when and not e.hidden and part(e) > 0 and (not best or part(e) > part(best)) then best = e end
      if not e.done and not e.hidden then first = first or e end
    end
  end
  sel = sel or best or first or list[1]
  hub.attKey = sel.key
  if hub.attFold[sel.group] and view.shown ~= sel.key then hub.attFold[sel.group] = false end
  -- Colonne
  view.list.box:SetColors(t.well, s.border); view.right.box:SetColors(t.card, s.border)
  view.sum:SetText(string.format(L("%d accès sur %d", "%d accesses out of %d"), got, all)); view.sum:SetTextColor(rgb(s.text))
  view.sumT:SetVertexColor(1, 1, 1, 0.08); view.sumF:SetVertexColor(rgb(a)); view.sumF:SetShown(got > 0)
  ns.Motion.Width(view.sumF, math.max(2, (LIST_W - 28) * got / math.max(1, all)))
  local y, nr, nh, selY = 0, 0, 0, 0
  for _, g in ipairs(GROUPS) do
    local l = by[g[1]]
    if l then
      nh = nh + 1
      local h, fold = listHead(nh), hub.attFold[g[1]]
      h.g = g[1]; h:ClearAllPoints(); h:SetPoint("TOPLEFT", 0, -y); h:Show(); y = y + HROW
      h.text:SetText(ns.UpperFR(L(g[2], g[3])) .. "  |cff8a93a8" .. #l .. "|r"); h.text:SetTextColor(rgb(g[1] == "done" and GREEN or t.label))
      h.sign:SetTexture(fold and "Interface\\Buttons\\UI-PlusButton-Up" or "Interface\\Buttons\\UI-MinusButton-Up")
      if not fold then
        for _, e in ipairs(l) do
          nr = nr + 1
          local r = listRow(nr)
          r.on = e == sel
          if r.on then selY = y end
          r:ClearAllPoints(); r:SetPoint("TOPLEFT", 0, -y); y = y + ROW
          r.icon:SetTexture(attIcon(e.a)); r.name:SetText(e.name); r.name:SetTextColor(rgb(r.on and a or s.text))
          r.sub:SetText(e.sub); r.sub:SetTextColor(rgb(s.muted))
          r.right:SetText(e.done and "     " or e.n .. " / " .. e.p.total); r.right:SetTextColor(rgb(e.n > 0 and GOLD or s.muted)); r.ok:SetShown(e.done)
          r.bar:SetVertexColor(rgb(HX and HX.BLUE or a)); r.bar:SetShown(r.on)
          r.tip = { ns.Tr(e.a.name), e.next and L("Étape suivante : ", "Next step: ") .. ns.Tr(ns.AttStepName(e.next.step)) or L("Terminé", "Completed") }
          r.go = function() hub.attKey = e.key; ns:ShowHub("attune") end
          r:Paint(false); r:Show()
        end
      end
    end
  end
  for i = nr + 1, #view.rows do view.rows[i]:Hide() end
  for i = nh + 1, #view.heads do view.heads[i]:Hide() end
  view.lTotal = y; view.lPage:SetSize(LIST_W - 12, y)
  local lh = BODY_H + LIST_TOP - 62
  if selY < view.lOff or selY + ROW > view.lOff + lh then view.lOff = selY - lh / 2 end
  scrollList(view.lOff)
  -- En-tête
  local e = sel
  view.edge:SetVertexColor(rgb(s.border)); view.icon:SetTexture(attIcon(e.a))
  view.title:SetText(ns.Tr(e.a.name)); view.title:SetTextColor(rgb(s.text))
  view.num:SetText(e.p.total > 0 and e.n .. " / " .. e.p.total or ""); view.num:SetTextColor(rgb(e.done and GREEN or GOLD))
  local st
  if e.done then st = "|cff4dff66" .. L("Terminé", "Completed") .. "|r" .. (e.manual ~= nil and " · " .. L("coché à la main", "ticked by hand") or "")
  elseif not e.next then st = L("Toutes les étapes sont faites", "Every step is done") .. (e.manual == false and " · " .. L("décoché à la main", "unticked by hand") or "")
  else
    st = (e.n == 0 and L("Première étape : ", "First step: ") or L("Étape suivante : ", "Next step: ")) .. "|cffffd100" .. ns.Tr(ns.AttStepName(e.next.step)) .. "|r"
    if e.from then st = "|cffff8000" .. L("dès le niveau ", "from level ") .. e.from .. "|r · " .. st end
  end
  if e.when then st = e.sub .. " · " .. st end
  view.state:SetText(st); view.state:SetTextColor(rgb(s.muted))
  local tw = BODY_W - LIST_W - GAP - 74 - 18
  view.track:SetVertexColor(1, 1, 1, 0.08); view.fill:SetVertexColor(rgb(e.done and GREEN or a))
  local k = e.done and 1 or e.p.total > 0 and e.n / e.p.total or 0
  view.fill:SetShown(k > 0); ns.Motion.Width(view.fill, math.max(2, tw * k))
  view.sep:SetVertexColor(rgb(s.border))
  local fc = t.card; view.fadeT.t:SetVertexColor(fc[1], fc[2], fc[3], 1)
  local aw = BODY_W - LIST_W - GAP - 4
  local ah = math.floor(aw / 2.667)
  local zone = e.a.set and 1583 or ns.ATT_ZONE[e.key]
  view.art:SetHeight(ah); view.artLeft:SetWidth(aw * 0.75)
  local has = zone and ns._SetInstArt(view.art, zone, aw, ah, true) or false
  view.art:SetShown(has); view.art:SetAlpha(0.42)
  for _, x in ipairs({ view.artLow, view.artLeft }) do x:SetShown(has); x:SetVertexColor(t.card[1], t.card[2], t.card[3], 1) end
  -- Courses du set de donjon
  local need, gold, cost, full
  if e.a.set and not e.done then need, gold, cost, full = ns:SetShopping(e.p) end
  view.buy:SetShown(need and (#need > 0 or gold > 0) or false)
  if view.buy:IsShown() then
    local lines = ns.SetShoppingLines(need)
    view.buy.box:SetColors(t.well, s.border)
    view.buy.text:SetText("|cffffd100" .. ns.Tr("À préparer d'avance") .. "|r  " .. (#need > 0 and table.concat(lines, " · ") or ns.Tr("Tu as déjà tout ce qui s'achète."))); view.buy.text:SetTextColor(rgb(s.text))
    view.buy.cost:SetText(ns.MoneyShort(gold + (cost or 0)))
    table.insert(lines, ns.Tr("Or demandé par les quêtes : ") .. ns.MoneyText(gold))
    table.insert(lines, cost and ns.Tr(full and "Objets, aux prix de l'hôtel des ventes : " or "Objets, pour ceux dont le prix est connu : ") .. ns.MoneyText(cost) or ns.Tr("Ouvre l'hôtel des ventes pour connaître le prix des objets."))
    view.buy.tip = lines
  end
  view.clip:ClearAllPoints(); view.clip:SetPoint("TOPLEFT", 4, -HEAD_H - 2 - (view.buy:IsShown() and 34 or 0)); view.clip:SetPoint("BOTTOMRIGHT", -4, 4)
  view.entry = e
  drawTree(e, view.shown == e.key)
  view.shown = e.key
  -- Boutons : suivre, et corriger ton statut quand le jeu ne le dit pas
  local b = ns._FollowButton(2, "att", e.key, not e.done and not e.when and not e.hidden, "attune") and 3 or 2
  local more = {}
  if e.done and not e.a.set and IsInGuild and IsInGuild() then more[#more + 1] = { "say", L("L'annoncer à la guilde", "Tell the guild") } end
  if not e.a.set and not (e.p.done and e.manual == nil) then more[#more + 1] = { "have", e.done and L("Je ne l'ai pas encore", "I don't have it yet") or L("Je l'ai déjà", "I already have it") } end
  more[#more + 1] = { "hide", e.hidden and L("Ne plus le masquer", "Stop hiding it") or L("Masquer cet accès", "Hide this access") }
  ns._ToolMenu(b, L("Plus", "More"), more, function(v)
    if v == "say" then
      -- (écrit dans la ligne de discussion : rien ne part sans ta touche Entrée)
      ns.OpenChat("/g " .. string.format(L("Accès terminé : %s !", "Access completed: %s!"), ns.Tr(e.a.name)))
    elseif v == "have" then ns:ToggleAttManual(e.key)
    elseif v == "hide" then
      ns.AttHide(e.key, not e.hidden)
      if not e.hidden then hub.attKey = false end -- (le plus avancé des autres)
    end
    ns:ShowHub("attune")
  end).tip = L("Annoncer un accès terminé, corriger ton statut si l'addon se trompe, ou masquer un accès qui ne t'intéresse pas", "Announce a completed access, fix your status if the addon is wrong, or hide an access you do not care about")
end
end)
