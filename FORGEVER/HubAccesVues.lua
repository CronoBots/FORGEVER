-- FORGEVER — PvE › Accès aux raids, les autres vues de la page (02/01/2027) : ce qu'il te reste à faire, le plus avancé d'abord ;
-- où en sont tous tes personnages ; où en sont les joueurs de ton groupe (AccesGroupe.lua). L'arbre : HubAcces.lua.
local _, ns = ...
ns.DeferModule("perso", function()
if not (ns.HubEnv and ns._AccessEntries) then return end
if setfenv then setfenv(1, ns.HubEnv) end

local GREEN, GOLD = { 0.3, 0.9, 0.42 }, { 1, 0.82, 0.3 }
local NAME_W, ROW, HEAD = 210, 34, 64
local function L(fr, en) return ns.FrEn(fr, en) end
local function hideTip() GameTooltip:Hide() end
local V = {}
ns._AccessViews = V

---------------------------------------------------------------------------
-- Reste à faire : les accès pas finis, le plus avancé en tête ; un clic ouvre ses étapes
---------------------------------------------------------------------------
function V.left()
  local list = {}
  for i, e in ipairs(ns._AccessEntries()) do
    if not e.done and not e.hidden and e.next then
      local st = e.next.step
      local z = st.z and ns.Tr(st.z) or st.inst and ns.InstanceName and ns.InstanceName(st.inst) or nil
      list[#list + 1] = { at = i, k = e.n / math.max(1, e.p.total), rank = e.when and 1 or 0, title = e.name, icon = attIcon(e.a), quality = 1, noWish = true,
        sub = (e.n == 0 and L("Première étape : ", "First step: ") or L("Étape suivante : ", "Next step: ")) .. "|cffffd100" .. ns.Tr(ns.AttStepName(st)) .. "|r" .. (z and " · " .. z or "")
          .. ((e.when or e.from) and " · " .. e.sub or ""),
        right = e.n .. " / " .. e.p.total, rightColor = e.n > 0 and GOLD or nil, pct = e.n / math.max(1, e.p.total) * 100, barColor = GOLD,
        right2 = e.p.total - e.n > 1 and string.format(L("encore %d étapes", "%d steps left"), e.p.total - e.n) or L("encore une étape", "one step left"),
        tip = L("Clic : voir ses étapes", "Click: see its steps"), onClick = function() ns._OpenAccess(e.key) end }
    end
  end
  table.sort(list, function(a, b)
    if a.rank ~= b.rank then return a.rank < b.rank end
    if a.k ~= b.k then return a.k > b.k end
    return a.at < b.at
  end)
  hub.pageSub:SetText(#list > 0 and string.format(L("À finir : %d. Le plus avancé d'abord ; clique sur un accès pour voir ses étapes.", "Left to finish: %d. Most advanced first; click one to see its steps."), #list) or "")
  hub.scroll:Show(); placeList(LIST_TOP)
  showRows(list, L("Tous tes accès sont faits.", "All your accesses are done."))
end

---------------------------------------------------------------------------
-- Le tableau : un joueur par ligne, un accès par colonne
---------------------------------------------------------------------------
local T
local function colName(a) return (ns.Tr(a.name):gsub(" %(.-%)$", "")) end
-- Ses étapes, selon son camp ; et celle qui vient, si l'ordre est imposé jusque-là (une fiche ne donne qu'un nombre)
local function stepsOf(a, side)
  local s = a.steps or {}
  return s[1] and s or s[side or UnitFactionGroup and UnitFactionGroup("player") or "Alliance"] or s.Alliance or {}
end
local function nextOf(steps, n)
  for i = 1, math.min(n + 1, #steps) do local s = steps[i]; if s.par or s.opt or s.rep then return nil end end
  return steps[n + 1] and ns.Tr(ns.AttStepName(steps[n + 1])) or nil
end
local function rowTip(r)
  local p = r.p
  if not p then return end
  GameTooltip:SetOwner(r, "ANCHOR_CURSOR")
  local c = classColor(p.class) or { 1, 1, 1 }
  GameTooltip:AddLine(p.name, c[1], c[2], c[3])
  if not p.att then GameTooltip:AddLine(p.note, 1, 1, 1, true) GameTooltip:Show() return end
  local done, todo = 0, 0
  for _, a in ipairs(T.cols) do
    local n, steps = p.attStep[a.key] or 0, stepsOf(a, p.side)
    if p.att[a.key] then done = done + 1
    elseif n > 0 then
      local nx = nextOf(steps, n)
      GameTooltip:AddDoubleLine(colName(a), n .. " / " .. #steps, 1, 1, 1, 1, 0.82, 0.3)
      if nx then GameTooltip:AddLine("   " .. L("Étape suivante : ", "Next step: ") .. nx, 0.7, 0.72, 0.78, true) end
    else todo = todo + 1 end
  end
  GameTooltip:AddLine(string.format(L("%d faits · %d pas commencés", "%d done · %d not started"), done, todo), 0.3, 0.9, 0.42)
  if p.note then GameTooltip:AddLine(p.note, 0.6, 0.62, 0.66, true) end
  GameTooltip:Show()
end
local function paintScroll()
  local h = T.clip:GetHeight(); if not (ns.isNum(h) and h > 50) then h = BODY_H + LIST_TOP - HEAD end
  T.off = math.max(0, math.min(T.off, T.total - h))
  T.page:ClearAllPoints(); T.page:SetPoint("TOPLEFT", 0, T.off)
  T.bar:SetLong(h - 8); T.bar:Set(T.off, h, T.total)
end
local function build()
  T = CreateFrame("Frame", nil, hub.body)
  T:SetPoint("TOPLEFT", hub.body, "TOPLEFT", 0, LIST_TOP); T:SetPoint("BOTTOMRIGHT", hub.body, "BOTTOMRIGHT", 0, 0)
  T.rows, T.heads, T.cols, T.off, T.total = {}, {}, {}, 0, 1
  T.box = ns._AccessBox(T, "BACKGROUND", 8)
  T.label = text(T, "GameFontHighlightSmall", 12, "bold"); T.label:SetPoint("TOPLEFT", 16, -25)
  T.sep = T:CreateTexture(nil, "ARTWORK"); T.sep:SetTexture("Interface\\Buttons\\WHITE8x8"); T.sep:SetHeight(1); T.sep:SetPoint("TOPLEFT", 1, -HEAD + 2); T.sep:SetPoint("TOPRIGHT", -1, -HEAD + 2)
  T.clip = CreateFrame("Frame", nil, T); T.clip:SetPoint("TOPLEFT", 2, -HEAD); T.clip:SetPoint("BOTTOMRIGHT", -2, 4)
  if T.clip.SetClipsChildren then pcall(T.clip.SetClipsChildren, T.clip, true) end
  T.page = CreateFrame("Frame", nil, T.clip); T.page:SetPoint("TOPLEFT")
  T.bar = ns._HubSlimBar(T, 100, function(y) T.off = y; paintScroll() end); T.bar:SetPoint("TOPRIGHT", -2, -HEAD)
  T.none = text(T, "GameFontHighlight", 14); T.none:SetPoint("TOPLEFT", 20, -24); T.none:SetPoint("RIGHT", -20, 0); T.none:SetJustifyH("LEFT")
  T:EnableMouseWheel(true); T:SetScript("OnMouseWheel", function(_, d) T.off = T.off - d * ROW * 2; paintScroll() end)
  ns._EXTRA_VIEWS.accessTable = T -- (cachée avec les autres quand la page change)
  ns._AccessTable = T -- (tests)
end
local function head(i)
  local h = T.heads[i]
  if h then return h end
  h = CreateFrame("Button", nil, T); T.heads[i] = h
  h.icon = h:CreateTexture(nil, "ARTWORK"); h.icon:SetSize(28, 28); h.icon:SetPoint("TOP", 0, -8); h.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  h.n = text(h, "GameFontHighlightSmall", 12, "medium"); h.n:SetPoint("TOP", h.icon, "BOTTOM", 0, -4)
  h:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
    GameTooltip:AddLine(ns.Tr(self.a.name), 1, 0.82, 0)
    GameTooltip:AddLine(self.have, 1, 1, 1, true)
    GameTooltip:AddLine(L("Clic : voir ses étapes", "Click: see its steps"), 0.6, 0.62, 0.66)
    GameTooltip:Show()
  end)
  h:SetScript("OnLeave", hideTip)
  h:SetScript("OnClick", function(self) ns._OpenAccess(self.a.key) end)
  return h
end
local function line(i)
  local r = T.rows[i]
  if r then return r end
  r = CreateFrame("Frame", nil, T.page); T.rows[i] = r
  r:SetHeight(ROW); r.cells = {}
  r.bg = r:CreateTexture(nil, "BACKGROUND"); r.bg:SetAllPoints(); r.bg:SetTexture("Interface\\Buttons\\WHITE8x8")
  r.icon = r:CreateTexture(nil, "ARTWORK"); r.icon:SetSize(22, 22); r.icon:SetPoint("LEFT", 12, 0)
  r.name = text(r, "GameFontHighlight", 13, "medium"); r.name:SetPoint("LEFT", 42, 0); r.name:SetWidth(NAME_W - 76); r.name:SetWordWrap(false); r.name:SetJustifyH("LEFT")
  r.lvl = text(r, "GameFontHighlightSmall", 12); r.lvl:SetPoint("RIGHT", r, "LEFT", NAME_W - 8, 0)
  r.note = text(r, "GameFontHighlightSmall", 12); r.note:SetPoint("LEFT", NAME_W + 10, 0)
  r.p = false
  function r:Paint(over) local c = skin().hover; self.bg:SetVertexColor(c[1], c[2], c[3], over and 1 or self.odd and 0.35 or 0) end
  r:EnableMouse(true)
  r:SetScript("OnEnter", function(self) self:Paint(true); rowTip(self) end)
  r:SetScript("OnLeave", function(self) self:Paint(false); hideTip() end)
  return r
end
local function cell(r, i)
  local c = r.cells[i]
  if c then return c end
  c = { ok = r:CreateTexture(nil, "ARTWORK"), t = text(r, "GameFontHighlightSmall", 12, "medium") }
  c.ok:SetSize(16, 16); c.ok:SetTexture("Interface\\RaidFrame\\ReadyCheck-Ready")
  r.cells[i] = c
  return c
end
-- people : { { name, class, level, side, att, attStep, note } } ; att absent : rien reçu de ce joueur (note dit pourquoi)
local function drawTable(people, label, none)
  if not T then build() end
  local s, t = skin(), ns._Tones()
  hub.scroll:Hide(); ns._HideRows()
  T.box:SetColors(t.card, s.border); T.sep:SetVertexColor(rgb(s.border)); T.label:SetTextColor(rgb(t.label)); T.label:SetText(label)
  T.none:SetText(#people == 0 and none or ""); T.none:SetTextColor(rgb(s.muted))
  T.label:SetShown(#people > 0); T.sep:SetShown(#people > 0)
  T.cols = {}
  for _, e in ipairs(#people > 0 and ns._AccessEntries() or {}) do if not e.a.set and not e.hidden then T.cols[#T.cols + 1] = e.a end end
  local w = BODY_W - NAME_W - 16
  local cw = math.min(72, math.floor(w / math.max(1, #T.cols)))
  for i, a in ipairs(T.cols) do
    local h, have, known = head(i), 0, 0
    for _, p in ipairs(people) do if p.att then known = known + 1; if p.att[a.key] then have = have + 1 end end end
    h.a = a
    h:SetSize(cw, HEAD - 2); h:ClearAllPoints(); h:SetPoint("TOPLEFT", NAME_W + (i - 1) * cw, 0)
    h.icon:SetTexture(attIcon(a)); h.icon:SetAlpha(have > 0 and 1 or 0.55)
    h.n:SetText(have .. "/" .. known); h.n:SetTextColor(rgb(known > 0 and have == known and GREEN or have > 0 and GOLD or s.muted))
    h.have = string.format(L("%d l'ont, sur %d", "%d of %d have it"), have, known)
    h:Show()
  end
  for i = #T.cols + 1, #T.heads do T.heads[i]:Hide() end
  for i, p in ipairs(people) do
    local r = line(i)
    r.p, r.odd = p, i % 2 == 0
    r:ClearAllPoints(); r:SetPoint("TOPLEFT", 0, -(i - 1) * ROW); r:SetWidth(BODY_W - 14)
    r.icon:SetTexture(classIcon(p.class)); r.name:SetText(p.name); r.name:SetTextColor(rgb(p.att and classColor(p.class) or s.muted))
    r.lvl:SetText(p.level and p.level > 0 and p.level or ""); r.lvl:SetTextColor(rgb(s.muted))
    r.note:SetText(not p.att and p.note or ""); r.note:SetTextColor(rgb(s.muted))
    for k, a in ipairs(T.cols) do
      local c = cell(r, k)
      local x = NAME_W + (k - 0.5) * cw - 2
      c.ok:ClearAllPoints(); c.ok:SetPoint("CENTER", r, "LEFT", x, 0); c.t:ClearAllPoints(); c.t:SetPoint("CENTER", r, "LEFT", x, 0)
      local n = p.att and p.attStep[a.key] or 0
      local done = p.att and p.att[a.key] or false
      c.ok:SetShown(done)
      c.t:SetText(not p.att and "" or done and "" or n > 0 and n .. "/" .. #stepsOf(a, p.side) or "·"); c.t:SetTextColor(rgb(n > 0 and GOLD or s.muted))
    end
    for k = #T.cols + 1, #r.cells do r.cells[k].ok:Hide(); r.cells[k].t:SetText("") end
    r:Paint(false); r:Show()
  end
  for i = #people + 1, #T.rows do T.rows[i]:Hide() end
  T.total = math.max(1, #people * ROW); T.page:SetSize(BODY_W - 4, T.total)
  T:Show(); paintScroll()
end

-- Tes personnages : celui que tu joues d'abord, puis par niveau
function V.chars()
  ns:UpdateMyRecord()
  local out = {}
  local mine = ns.GuildMe() or ns.charKey
  for key, r in pairs(ns:MyChars()) do
    if type(r) == "table" and r.class then
      local att = {}
      for _, a in ipairs(ns.ATTUNEMENTS) do att[a.key] = ns.AttOf(r, a.key) and true or false end
      out[#out + 1] = { name = ns.ShortName(key), class = r.class, level = r.level or 0, side = r.fac, me = key == mine, att = att, attStep = type(r.attStep) == "table" and r.attStep or {},
        note = key ~= mine and ns.isNum(r.t) and L("Vu le ", "Seen on ") .. date(ns.LANG == "en" and "%m/%d" or "%d/%m", r.t) or nil }
    end
  end
  table.sort(out, function(a, b)
    if a.me ~= b.me then return a.me end
    if a.level ~= b.level then return a.level > b.level end
    return a.name < b.name
  end)
  hub.pageSub:SetText(L("Tous tes personnages déjà connectés avec l'addon. Passe la souris sur un nom pour ses étapes.", "Every character of yours that logged in with the addon. Hover a name for its steps."))
  drawTable(out, L("Tes personnages", "Your characters"), "")
end

-- Ton groupe : ceux qui ont l'addon répondent ; leur fiche de guilde sinon
function V.group()
  ns:UpdateMyRecord()
  local out, known = {}, 0
  local side = UnitFactionGroup and UnitFactionGroup("player")
  local on = ns:ConfortOn("accessShare")
  for _, x in ipairs(ns.GroupAccess()) do
    if x.att then known = known + 1 end
    out[#out + 1] = { name = x.name, class = x.class, level = ns.isNum(x.level) and x.level or 0, side = side, me = x.me, att = x.att, attStep = x.attStep,
      note = not x.att and L("Pas de réponse : il faut FORGEVER de son côté", "No answer: they need FORGEVER too") or x.from == "guild" and L("D'après sa fiche de guilde", "From their guild sheet") or nil }
  end
  table.sort(out, function(a, b)
    if (a.att ~= nil) ~= (b.att ~= nil) then return a.att ~= nil end
    if a.me ~= b.me then return a.me end
    return a.name < b.name
  end)
  if on and #out > 0 and hub.attAsked ~= #out then hub.attAsked = #out; ns.GroupAccessAsk() end
  hub.pageSub:SetText(#out == 0 and "" or string.format(L("%d joueurs, %d connus. Seuls ceux qui ont FORGEVER peuvent répondre.", "%d players, %d known. Only those who have FORGEVER can answer."), #out, known))
  drawTable(out, L("Ton groupe", "Your group"), L("Tu n'es pas en groupe. En groupe ou en raid, cette page montre les accès de chacun.", "You are not in a group. In a party or raid, this page shows everyone's accesses."))
  if not on and #out > 0 then hub.pageSub:SetText(L("Partage coupé : Réglages › Donjons et raids › Accès dits au groupe.", "Sharing is off: Settings › Dungeons and raids › Accesses told to the group.")) end
end
ns._AccessGroupShown = function() return T and T:IsShown() and hub.page == "attune" and hub.attView == "group" or false end
end)
