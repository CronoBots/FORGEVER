-- FORGEVER — page Confort : les familles à gauche, leurs options à droite (interrupteur, choix, texte, bouton).
-- Les options et leurs valeurs sont dans Confort.lua et les fichiers Confort*.lua ; ici, seulement l'affichage.
local ADDON, ns = ...

ns.DeferModule("perso", function()
if not ns.HubEnv then return end
if setfenv then setfenv(1, ns.HubEnv) end

local NAV_X, NAV_W2 = 0, 178
local LIST_X = NAV_W2 + 14
local LIST_W = BODY_W - LIST_X - 4
local TOP = LIST_TOP + 40                 -- pas de barre d'outils sur cette page : la liste commence plus haut
local ROW, ROWS_N = 44, 13
local state = { cat = "butin", off = 0, list = {} }
ns._ConfortPage = state -- (tests)

---------------------------------------------------------------------------
-- Ce qu'on montre : une famille, ou tout ce qui répond à la recherche
---------------------------------------------------------------------------
local function haystack(r, g)
  local t = { r.label or "", r.desc or "", g.title or "" }
  if ns.LANG == "en" then for i = 1, #t do t[i] = t[i] .. " " .. ns.Tr(t[i]) end end
  return ns.Fold(table.concat(t, " "))
end
local function counts(cat)
  local on, n = 0, 0
  for _, g in ipairs(ns.CONFORT_ROWS) do
    if g.cat == cat then
      for _, r in ipairs(g.rows) do
        if not r.kind and not (r.hide and r.hide()) then
          n = n + 1
          if ns:Confort(r.key) then on = on + 1 end
        end
      end
    end
  end
  return on, n
end
local function compute(cat, q)
  local out, label = {}, {}
  for _, c in ipairs(ns.CONFORT_CATS) do label[c.key] = c.label end
  local words = {}
  for w in ns.Fold(q or ""):gmatch("%S+") do words[#words + 1] = w end
  for _, c in ipairs(ns.CONFORT_CATS) do
    if #words > 0 or c.key == cat then
      for _, g in ipairs(ns.CONFORT_ROWS) do
        if g.cat == c.key then
          local head
          for _, r in ipairs(g.rows) do
            local ok = not (r.hide and r.hide())
            if ok and #words > 0 then
              local h = haystack(r, g)
              for _, w in ipairs(words) do if not h:find(w, 1, true) then ok = false end end
            end
            if ok then
              if not head then
                head = { header = (#words > 0 and (label[c.key] .. " › ") or "") .. g.title }
                out[#out + 1] = head
              end
              out[#out + 1] = r
            end
          end
        end
      end
    end
  end
  return out
end
ns._ConfortRows = compute

---------------------------------------------------------------------------
-- Réglages à droite d'une ligne
---------------------------------------------------------------------------
local draw
local function optionLabel(r, v)
  for _, o in ipairs(r.options or {}) do if o[1] == v then return o[2] end end
  return r.options and r.options[1] and r.options[1][2] or ""
end
-- Un des trois emplacements de la ligne : bouton (choix, action) ou zone de texte
local function widget(row, i)
  local w = row.ctl[i]
  if w then return w end
  w = { btn = makeButton(row, "", 100, 24, function(self)
    local r = row.ctl[i].r
    if not r then return end
    if r.kind == "action" then r.run(self); return end
    local cur, entries = ns:Confort(r.key), {}
    for _, o in ipairs(r.options) do entries[#entries + 1] = { o[1], (o[1] == cur and "|cffffd100" or "") .. ns.Tr(o[2]) .. (o[1] == cur and "|r" or "") } end
    ns._OpenChoiceMenu(self, entries, function(v) ns:SetConfort(r.key, v); draw() end)
  end), r = false }
  local e = CreateFrame("EditBox", nil, row)
  e:SetSize(80, 24); e:SetAutoFocus(false); e:SetJustifyH("CENTER"); setFont(e, "medium", 12)
  e.box = box(e, "BACKGROUND", 6)
  e:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
  e:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
  -- L'option est retenue au début de la saisie : un clic ailleurs redessine la page avant la fin de la saisie
  e.item = false
  e:SetScript("OnEditFocusGained", function(self) self.item = row.ctl[i].r end)
  e:SetScript("OnEditFocusLost", function(self)
    local r = self.item
    self.item = false
    if not r then return end
    local t = strtrim(self:GetText() or "")
    if t == "" then t = r.def or "" end
    if t ~= ns:Confort(r.key) then ns:SetConfort(r.key, t) end
    if row.ctl[i].r == r then self:SetText(t) end
  end)
  w.edit = e
  row.ctl[i] = w
  return w
end
-- Pose un réglage à droite ; renvoie la place prise
local function place(row, i, r, right, dim)
  local w = widget(row, i)
  w.r = r
  local f
  if r.kind == "text" then
    f = w.edit; w.btn:Hide()
    f:SetWidth(r.width or 80); f:SetMaxLetters(r.max or 20)
    if not f:HasFocus() then f:SetText(tostring(ns:Confort(r.key) or "")) end
    f.box:SetColors(skin().row, skin().border); f:SetTextColor(rgb(skin().text))
  else
    f = w.btn; w.edit:Hide()
    local t = r.kind == "action" and r.button or optionLabel(r, ns:Confort(r.key))
    f.text:SetText(t)
    local tw = f.text:GetStringWidth()
    f:SetWidth(math.max(r.width or 64, (ns.isNum(tw) and tw or #t * 7) + 26))
  end
  f:ClearAllPoints(); f:SetPoint("RIGHT", row, "RIGHT", -right, 0)
  if r.kind ~= "text" then f:Restyle() end
  f:SetAlpha(dim and 0.45 or 1); f:Show()
  return f:GetWidth() + 8
end

local function makeRow(v, i)
  local r = CreateFrame("Button", nil, v)
  r:SetSize(LIST_W - 14, ROW - 4); r:SetPoint("TOPLEFT", LIST_X, TOP - (i - 1) * ROW)
  r.box = box(r, "BACKGROUND", 6)
  r.name = text(r, "GameFontHighlight", 13, "medium"); r.name:SetWordWrap(false)
  r.desc = text(r, "GameFontHighlightSmall", 11); r.desc:SetWordWrap(false)
  r.head = text(r, "GameFontNormal", 13, "bold"); r.head:SetPoint("BOTTOMLEFT", 4, 6)
  local sw = CreateFrame("Frame", nil, r); sw:SetSize(36, 20); sw:SetPoint("RIGHT", -12, 0); sw.track, sw.knob = false, false
  r.switch = sw
  r.ctl, r.x, r.hover = {}, false, false
  function r:Restyle()
    local s = skin()
    if not self.x or self.x.header then self.box:SetShown(false) return end
    self.box:SetColors(self.hover and s.hover or s.row, s.border)
  end
  r:SetScript("OnEnter", function(self)
    self.hover = true; self:Restyle()
    local x = self.x
    if not x or x.header then return end
    GameTooltip:SetOwner(self, "ANCHOR_BOTTOMLEFT", 12, 0)
    ns.TrAdd(GameTooltip, x.label, 1, 0.82, 0)
    if x.desc then ns.TrAdd(GameTooltip, x.desc, 1, 1, 1, true) end
    if x.tip then ns.TrAdd(GameTooltip, x.tip, 0.75, 0.75, 0.75, true) end
    if ns:ConfortElsewhere(x.key) then ns.TrAdd(GameTooltip, "OneForAll s'en occupe déjà : FORGEVER ne le fait pas en double. Coupe l'option là-bas pour l'utiliser ici.", 1, 0.82, 0.3, true) end
    GameTooltip:Show()
  end)
  r:SetScript("OnLeave", function(self) self.hover = false; self:Restyle(); GameTooltip:Hide() end)
  r:SetScript("OnClick", function(self)
    local x = self.x
    if not x or x.header or x.kind then return end
    ns:SetConfort(x.key, not ns:Confort(x.key))
    if PlaySound and SOUNDKIT and SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON then pcall(PlaySound, SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON) end
    draw()
  end)
  return r
end

local function fill(row, x)
  local s = skin()
  row.x = x
  for _, w in ipairs(row.ctl) do w.r = false; w.btn:Hide(); w.edit:Hide() end
  if x.header then
    row.name:Hide(); row.desc:Hide(); row.switch:Hide()
    row.head:SetText(x.header); row.head:SetTextColor(rgb(accent())); row.head:Show()
    row:EnableMouse(false); row:Show(); row:Restyle()
    return
  end
  row.head:Hide(); row:EnableMouse(true)
  local off = x.parent and not ns:Confort(x.parent) or false
  local right, n = 12, 0
  if not x.kind then setSwitch(row.switch, ns:Confort(x.key) and true or false); right = right + 44 else row.switch:Hide() end
  row.switch:SetAlpha(off and 0.45 or 1)
  if x.kind then n = 1; right = right + place(row, 1, x, right, off) end
  -- De droite à gauche : le premier réglage reste le plus à gauche
  local more = x.more or {}
  for i = #more, 1, -1 do
    n = n + 1
    right = right + place(row, n, more[i], right, off or (not x.kind and not ns:Confort(x.key)))
  end
  local left = 12 + (x.parent and 18 or 0)
  row.name:ClearAllPoints(); row.name:SetPoint("TOPLEFT", left, -5); row.name:SetPoint("RIGHT", row, "RIGHT", -right - 6, 0)
  row.desc:ClearAllPoints(); row.desc:SetPoint("TOPLEFT", left, -22); row.desc:SetPoint("RIGHT", row, "RIGHT", -right - 6, 0)
  row.name:SetText(x.label); row.name:SetTextColor(rgb(off and s.muted or s.text)); row.name:Show()
  local note = x.note and x.note()
  local d = x.desc or ""
  if ns:ConfortElsewhere(x.key) then d = "|cffffd100Déjà fait par OneForAll|r · " .. d elseif note then d = note .. " · " .. d end
  row.desc:SetText(d); row.desc:SetTextColor(rgb(s.muted)); row.desc:Show()
  row:Show(); row:Restyle()
end

---------------------------------------------------------------------------
-- Page
---------------------------------------------------------------------------
local function build()
  local v = CreateFrame("Frame", nil, hub.body)
  v:SetAllPoints(hub.body)
  v.nav, v.rows = {}, {}
  v:EnableMouseWheel(true)
  v:SetScript("OnMouseWheel", function(_, d) state.off = state.off - d * 2; if ns._CloseChoiceMenu then ns._CloseChoiceMenu() end; draw() end)
  v.bar = ns._HubSlimBar(v, ROWS_N * ROW - 4, function(p) state.off = p; draw() end)
  v.bar:SetPoint("TOPRIGHT", v, "TOPLEFT", BODY_W - 2, TOP)
  v.none = text(v, "GameFontHighlight", 12); v.none:SetPoint("TOPLEFT", LIST_X + 4, TOP - 8); v.none:SetWidth(LIST_W - 30)
  return v
end
draw = function()
  local v = hub and hub.confortView
  if not v or not v:IsShown() then return end
  local q = hub.query or ""
  local list = compute(state.cat, q)
  state.list = list
  state.off = math.max(0, math.min(state.off, #list - ROWS_N))
  for i = 1, ROWS_N do
    local x = list[state.off + i]
    if x then
      v.rows[i] = v.rows[i] or makeRow(v, i)
      fill(v.rows[i], x)
    elseif v.rows[i] then v.rows[i].x = false; v.rows[i]:Hide() end
  end
  v.bar:Set(state.off, ROWS_N, #list)
  v.none:SetText(#list == 0 and "Aucune option ne correspond à « " .. q .. " »." or "")
  v.none:SetTextColor(rgb(skin().muted))
  for i, c in ipairs(ns.CONFORT_CATS) do
    local on, n = counts(c.key)
    local b = v.nav[i]
    if not b then
      b = ns._HubSideButton(v); b:SetSize(NAV_W2, 34); v.nav[i] = b
    end
    b:ClearAllPoints(); b:SetPoint("TOPLEFT", NAV_X, TOP - (i - 1) * 37)
    b.icon:SetTexture(c.icon); b.name:SetText(c.label); b.num:SetText(n > 0 and (on .. "/" .. n) or "")
    b.on, b.tip = q == "" and state.cat == c.key, c.desc
    b:SetScript("OnClick", function()
      state.cat, state.off = c.key, 0
      hub.query = nil
      ns:ShowHub("confort")
    end)
    b:Restyle(); b:Show()
  end
end
ns._ConfortDraw = function() if draw then draw() end end

PAGE_FUNCS.confort = function()
  for _, r in ipairs(hub.rows) do r:Hide() end
  hub.free:SetText("")
  hub.scroll:Hide()
  clearToolbar()
  hub.toolLine:Hide()
  hub.pageTitle:SetText("Confort")
  local desc
  for _, c in ipairs(ns.CONFORT_CATS) do if c.key == state.cat then desc = c.desc end end
  hub.pageSub:SetText((hub.query or "") ~= "" and "Résultats dans toutes les options de confort." or desc)
  hub.confortView = hub.confortView or build()
  ns:ConfortRefresh()
  hub.confortView:Show()
  draw()
end

---------------------------------------------------------------------------
-- Fenêtre d'une liste d'objets (« À vendre », réapprovisionnement, objets à ne jamais proposer…)
-- ns.CONFORT_LISTS[nom] = { title, hint, empty, ids(), add(id), remove(id), amount(id[, n]) }
---------------------------------------------------------------------------
local LW, LROW, LN = 360, 34, 9
local win
local function dropped()
  if not GetCursorInfo then return end
  local kind, id = GetCursorInfo()
  if kind == "item" and ns.isNum(id) then ClearCursor(); return id end
end
local function drawList()
  local f, l = win, ns.CONFORT_LISTS[win.which]
  local ids = {}
  for id in pairs(l.ids()) do if type(id) == "number" then ids[#ids + 1] = id end end
  table.sort(ids)
  f.off = math.max(0, math.min(f.off, #ids - LN))
  f.title:SetText(l.title); f.hint:SetText(l.hint)
  f.none:SetText(#ids == 0 and l.empty or "")
  for i = 1, LN do
    local r, id = f.rows[i], ids[f.off + i]
    if id then
      if not r then
        r = CreateFrame("Button", nil, f); r:SetSize(LW - 36, LROW - 2); r:SetPoint("TOPLEFT", 14, -74 - (i - 1) * LROW)
        r.box = box(r, "BACKGROUND", 6)
        r.icon = r:CreateTexture(nil, "ARTWORK"); r.icon:SetSize(24, 24); r.icon:SetPoint("LEFT", 6, 0); r.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        r.del = makeButton(r, "×", 24, 22, function() ns.CONFORT_LISTS[win.which].remove(r.id); drawList() end, "ghost"); r.del:SetPoint("RIGHT", -4, 0)
        local e = CreateFrame("EditBox", nil, r); e:SetSize(52, 22); e:SetPoint("RIGHT", r.del, "LEFT", -6, 0)
        e:SetAutoFocus(false); e:SetNumeric(true); e:SetMaxLetters(4); e:SetJustifyH("CENTER"); setFont(e, "medium", 12); e.box = box(e, "BACKGROUND", 5)
        e:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
        e:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
        -- L'objet est retenu au début de la saisie : la ligne peut en montrer un autre entre-temps (défilement, retrait)
        e.item, e.list = false, false
        e:SetScript("OnEditFocusGained", function(self) self.item, self.list = r.id, win.which end)
        e:SetScript("OnEditFocusLost", function(self)
          local id, l2 = self.item, ns.CONFORT_LISTS[self.list or ""]
          self.item, self.list = false, false
          if id and l2 and l2.amount and l2.ids()[id] then l2.amount(id, tonumber(self:GetText()) or l2.amount(id)) end
          local cur = ns.CONFORT_LISTS[win.which]
          if r.id and cur.amount then self:SetText(tostring(cur.amount(r.id) or "")) end
        end)
        r.edit = e
        r.name = text(r, "GameFontHighlight", 12, "medium"); r.name:SetPoint("LEFT", r.icon, "RIGHT", 8, 0); r.name:SetWordWrap(false)
        r:SetScript("OnEnter", function(self) GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:SetHyperlink("item:" .. self.id); GameTooltip:Show() end)
        r:SetScript("OnLeave", function() GameTooltip:Hide() end)
        r:SetScript("OnReceiveDrag", function() f:Receive() end)
        f.rows[i] = r
      end
      r.id = id
      local n, q = itemName(id)
      local c = QCOLOR[q or 1] or QCOLOR[1]
      r.icon:SetTexture(itemIcon(id)); r.name:SetText(n or ""); r.name:SetTextColor(c[1], c[2], c[3])
      r.box:SetColors(skin().row, skin().border)
      r.name:SetPoint("RIGHT", l.amount and r.edit or r.del, "LEFT", -6, 0)
      if l.amount then
        if not r.edit:HasFocus() then r.edit:SetText(tostring(l.amount(id) or "")) end
        r.edit.box:SetColors(skin().panel, skin().border); r.edit:SetTextColor(rgb(skin().text)); r.edit:Show()
      else r.edit:Hide() end
      r.del:Restyle(); r:Show()
    elseif r then r.id = nil; r:Hide() end
  end
end
function ns:ShowConfortList(which)
  if not ns.CONFORT_LISTS[which] then return end
  if win and win:IsShown() and win.which == which then win:Hide() return end
  if not win then
    local f = CreateFrame("Button", "FORGEVERConfortList", UIParent)
    f:SetSize(LW, 74 + LN * LROW + 12); f:SetPoint("CENTER", 260, 0); f:SetFrameStrata("FULLSCREEN_DIALOG"); f:EnableMouse(true)
    f.box = box(f, "BACKGROUND", 10)
    f:SetMovable(true); f:RegisterForDrag("LeftButton"); f:SetScript("OnDragStart", f.StartMoving); f:SetScript("OnDragStop", f.StopMovingOrSizing)
    f.title = text(f, "GameFontNormal", 14, "bold"); f.title:SetPoint("TOPLEFT", 14, -12)
    f.hint = text(f, "GameFontHighlightSmall", 11); f.hint:SetPoint("TOPLEFT", 14, -34); f.hint:SetWidth(LW - 28)
    f.none = text(f, "GameFontHighlight", 12); f.none:SetPoint("TOPLEFT", 16, -90); f.none:SetWidth(LW - 32)
    f.close = makeButton(f, "×", 26, 24, function() f:Hide() end, "ghost"); f.close:SetPoint("TOPRIGHT", -8, -8)
    f.rows, f.off = {}, 0
    f:EnableMouseWheel(true)
    f:SetScript("OnMouseWheel", function(_, d) f.off = f.off - d; drawList() end)
    function f:Receive()
      local id = dropped()
      if id then ns.CONFORT_LISTS[self.which].add(id); drawList() end
    end
    f:SetScript("OnReceiveDrag", f.Receive)
    f:SetScript("OnClick", f.Receive)
    -- Échap ferme
    f:Hide()
    if UISpecialFrames then table.insert(UISpecialFrames, "FORGEVERConfortList") end
    win = f
  end
  win.which, win.off = which, 0
  win.box:SetColors(skin().panel, skin().border)
  win.title:SetTextColor(rgb(accent())); win.hint:SetTextColor(rgb(skin().muted)); win.none:SetTextColor(rgb(skin().muted))
  win.close:Restyle()
  win:Show()
  drawList()
end

end)
