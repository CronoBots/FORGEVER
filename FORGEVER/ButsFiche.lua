local _, ns = ...

-- FORGEVER — La page d'un objectif, comme une quête du journal (01/01/2027 : « ça doit vraiment faire pro comme une quête
-- du jeu réel »). Clic droit sur un objectif (à l'écran ou dans le journal) : le parchemin du journal des quêtes, avec ce
-- qu'on te demande, chaque étape et où la faire, la récompense, et ce que ça coûte.
--   · survoler une étape : l'objet et tous les endroits connus ; cliquer dessus : la flèche y mène ;
--   · « Voir sa fiche » : sa page dans FORGEVER ;
--   · en bas, comme sous une quête : « Abandonner », « M'y emmener », « Suivre » ou « Ne plus suivre ».
-- Images et polices : celles du journal des quêtes du jeu. Rien du jeu n'est touché : ce sont des cadres à nous.

local G = ns.Goals
if not G then return end

ns.ConfortDefine("cadres", "Objectifs à l'écran", {
  { key = "goalsSheet", parent = "goals", label = "La page de l'objectif au clic droit", desc = "Un parchemin comme dans le journal des quêtes : les étapes, où aller, la récompense et le coût. Coupé : le clic droit ouvre la fiche dans FORGEVER.", def = true },
})

local function L(fr, en) return ns.FrEn(fr, en) end
local function num(v) return ns.isNum(v) and v or nil end
local function ask(f, ...)
  if type(f) ~= "function" then return nil end
  local ok, a, b = pcall(f, ...)
  if ok then return a, b end
end
local function plain(t) return (tostring(t or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|cn[^:]+:", ""):gsub("|r", "")) end

local W, H, PAD = 322, 520, 18
local INK, DONE, SOFT, LINK = { 0.16, 0.09, 0.03 }, { 0.36, 0.31, 0.22 }, { 0.36, 0.22, 0.08 }, { 0.5, 0.05, 0.02 }
local win -- la fenêtre du clic droit ; la même page s'ouvre aussi dans le journal des quêtes (ButsJournal.lua)

local function font(fs, name, fallback) local f = _G[name] or _G[fallback]; if f and fs.SetFontObject then pcall(fs.SetFontObject, fs, f) end end
local function label(parent, name, fallback, c)
  local fs = parent:CreateFontString(nil, "OVERLAY", fallback)
  font(fs, name, fallback)
  fs:SetJustifyH("LEFT"); if fs.SetWordWrap then fs:SetWordWrap(true) end
  fs:SetTextColor(c[1], c[2], c[3])
  if fs.SetShadowColor then fs:SetShadowColor(0, 0, 0, 0) end
  return fs
end
local function height(fs, min) local h = num(ask(fs.GetStringHeight, fs)); return math.max(min or 12, h and h > 0 and h < 600 and h or (min or 12)) end

local function stepTip(r)
  local s = r.step
  if not s then return end
  GameTooltip:SetOwner(r, "ANCHOR_RIGHT")
  if not (s.item and GameTooltip.SetHyperlink and pcall(GameTooltip.SetHyperlink, GameTooltip, "item:" .. s.item)) then GameTooltip:SetText(plain(s.text), 1, 0.82, 0, 1, true) end
  if ns.isStr(s.tip) and s.tip ~= "" then
    GameTooltip:AddLine(" ")
    GameTooltip:AddLine(s.item and L("Où en trouver", "Where to find it") or L("À savoir", "Good to know"), 1, 0.82, 0)
    GameTooltip:AddLine(s.tip, 1, 1, 1, true)
  end
  if s.act and not s.done then GameTooltip:AddLine(s.actText, 0.3, 1, 0.3, true)
  elseif s.at and not s.done then GameTooltip:AddLine(string.format(L("Clic : m'y emmener (%s)", "Click: take me there (%s)"), s.at.label or plain(s.text)), 0.3, 1, 0.3, true) end
  GameTooltip:Show()
end
local function row(f, i)
  local r = f.rows[i]
  if r then return r end
  r = CreateFrame("Button", nil, f.page)
  r.step = false
  r.hover = r:CreateTexture(nil, "BACKGROUND"); r.hover:SetPoint("TOPLEFT", -6, 1); r.hover:SetPoint("BOTTOMRIGHT", 4, -1); r.hover:SetColorTexture(0.45, 0.25, 0.05, 0.16); r.hover:Hide()
  r.mark = label(r, "QuestFont", "GameFontHighlight", INK); r.mark:SetPoint("TOPLEFT", 0, 0)
  r.text = label(r, "QuestFont", "GameFontHighlight", INK); r.text:SetPoint("TOPLEFT", 15, 0)
  r.where = label(r, "QuestFontNormalSmall", "GameFontHighlightSmall", SOFT); r.where:SetPoint("TOPLEFT", r.text, "BOTTOMLEFT", 0, -1)
  r:SetScript("OnEnter", function(self) self.hover:SetShown(self.step and (self.step.at or self.step.act) and not self.step.done and true or false); stepTip(self) end)
  r:SetScript("OnLeave", function(self) self.hover:Hide(); GameTooltip:Hide() end)
  r:SetScript("OnClick", function(self)
    local s, g = self.step, f.goal
    if s and s.act and not s.done then GameTooltip:Hide(); pcall(s.act) return end
    if s and s.at and not s.done and g then GameTooltip:Hide(); G.go(g, nil, nil, s) end
  end)
  f.rows[i] = r
  return r
end

-- Une récompense : son icône et son nom, comme dans le bas d'une quête
local function gift(f, i)
  local b = f.gifts[i]
  if b then return b end
  b = CreateFrame("Button", nil, f.foot); b:SetHeight(32); b.item, b.spell = false, false
  b:SetPoint("TOPLEFT", f.foot, "TOPLEFT", PAD, -54 - (i - 1) * 37); b:SetPoint("RIGHT", f.foot, "RIGHT", -PAD, 0)
  b.icon = b:CreateTexture(nil, "ARTWORK"); b.icon:SetSize(32, 32); b.icon:SetPoint("LEFT"); b.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  b.text = label(b, "GameFontHighlight", "GameFontHighlight", { 1, 1, 1 }); b.text:SetPoint("LEFT", b.icon, "RIGHT", 9, 0); b.text:SetPoint("RIGHT")
  b:SetScript("OnEnter", function(self)
    if not (self.item or self.spell) then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    local ok
    if self.item then ok = pcall(GameTooltip.SetHyperlink, GameTooltip, "item:" .. self.item)
    else ok = GameTooltip.SetSpellByID and pcall(GameTooltip.SetSpellByID, GameTooltip, self.spell) end
    if ok then GameTooltip:Show() else GameTooltip:Hide() end
  end)
  b:SetScript("OnLeave", function() GameTooltip:Hide() end)
  f.gifts[i] = b
  return b
end

-- Toutes les étapes : celles du bloc à l'écran, puis la liste complète quand il n'en montre qu'une partie
local function allSteps(o)
  if o.all then return o.all end
  if not o.full then return o.steps end
  local full, out = {}, {}
  for _, s in ipairs(o.full) do full[s] = true end
  for _, s in ipairs(o.steps) do if not full[s] and not s.quiet then out[#out + 1] = s end end
  for _, s in ipairs(o.full) do out[#out + 1] = s end
  return out
end
G.allSteps = allSteps

local draw
local function safe(f)
  local ok, err = pcall(draw, f)
  if not ok and ns.LogError then pcall(ns.LogError, ns, err) end
end
-- La page, posée dans le cadre f. o : { w = largeur, x, top, bottom = ses marges, buttons = { x, y, trois largeurs } }
local function fill(f, o)
  f.o, f.rows, f.gifts, f.goal, f.sure, f.closed = o, {}, {}, false, false, false
  -- Le parchemin du journal
  local bg = f:CreateTexture(nil, "ARTWORK")
  bg:SetPoint("TOPLEFT", o.x, -o.top); bg:SetPoint("BOTTOMRIGHT", f, "BOTTOMLEFT", o.x + o.w, o.bottom)
  if not ns.GameArt(bg, "questdetailsbackgrounds") then bg:SetColorTexture(0.84, 0.72, 0.5, 1); bg:Show() end
  f.view = CreateFrame("ScrollFrame", nil, f)
  f.view:SetPoint("TOPLEFT", bg, "TOPLEFT", 0, -(o.band or 6))
  f.page = CreateFrame("Frame", nil, f.view); f.page:SetSize(o.w, 10)
  f.view:SetScrollChild(f.page)
  f.view:EnableMouseWheel(true)
  -- (une page trop longue défile à la molette ; un fin curseur brun le montre)
  f.slide = f:CreateTexture(nil, "OVERLAY"); f.slide:SetWidth(4); f.slide:SetColorTexture(0.35, 0.18, 0.05, 0.75); f.slide:Hide()
  f.Slide = function()
    local v = f.view
    local all, seen = f.page:GetHeight() or 1, v:GetHeight() or 1
    f.slide:SetShown(all > seen + 1)
    if all <= seen + 1 then return end
    local long = math.max(24, (seen - 12) * seen / all)
    f.slide:SetHeight(long)
    f.slide:ClearAllPoints(); f.slide:SetPoint("TOPRIGHT", v, "TOPRIGHT", -7, -6 - (seen - 12 - long) * (v:GetVerticalScroll() or 0) / (all - seen))
  end
  f.view:SetScript("OnMouseWheel", function(v, d)
    local most = math.max(0, f.page:GetHeight() - v:GetHeight())
    v:SetVerticalScroll(math.max(0, math.min(most, (v:GetVerticalScroll() or 0) - d * 36)))
    f.Slide()
  end)
  local page, inner = f.page, o.w - PAD * 2
  f.icon = page:CreateTexture(nil, "ARTWORK"); f.icon:SetSize(30, 30); f.icon:SetPoint("TOPLEFT", PAD, -12); f.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  f.place = label(page, "QuestFontNormalSmall", "GameFontHighlightSmall", SOFT); f.place:SetPoint("TOPLEFT", f.icon, "TOPRIGHT", 9, 0); f.place:SetWidth(inner - 39)
  f.name = label(page, "QuestTitleFont", "GameFontNormalLarge", { 0, 0, 0 }); f.name:SetPoint("TOPLEFT", f.icon, "TOPRIGHT", 9, 0); f.name:SetWidth(inner - 39)
  f.story = label(page, "QuestFont", "GameFontHighlight", INK); f.story:SetWidth(inner)
  -- « Voir sa fiche » : un lien dans le texte
  f.more = CreateFrame("Button", nil, page); f.more:SetSize(inner, 15)
  f.more.text = label(f.more, "QuestFont", "GameFontHighlight", LINK); f.more.text:SetPoint("LEFT")
  f.more:SetScript("OnEnter", function() f.more.text:SetTextColor(0.75, 0.2, 0.05) end)
  f.more:SetScript("OnLeave", function() f.more.text:SetTextColor(LINK[1], LINK[2], LINK[3]) end)
  f.more:SetScript("OnClick", function() local g = f.goal; if g then f:Hide(); G.open(g) end end)
  f.head = label(page, "QuestTitleFont", "GameFontNormalLarge", { 0, 0, 0 })

  -- Le bas sombre des récompenses : son bandeau sculpté, puis le fond qui se répète
  f.foot = CreateFrame("Frame", nil, f)
  f.foot:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", o.x, o.bottom); f.foot:SetWidth(o.w)
  local top, tile = f.foot:CreateTexture(nil, "BORDER"), f.foot:CreateTexture(nil, "BACKGROUND")
  top:SetPoint("TOPLEFT"); top:SetPoint("TOPRIGHT"); top:SetHeight(56)
  tile:SetPoint("TOPLEFT", 0, -50); tile:SetPoint("BOTTOMRIGHT")
  if not ns.GameArt(tile, "questlog-reward-tile-vertical") then tile:SetColorTexture(0.17, 0.1, 0.04, 1); tile:Show() end
  if not ns.GameArt(top, "questlog-reward-header-top") then top:SetColorTexture(0.22, 0.13, 0.05, 1); top:Show() end
  f.foot.head = label(f.foot, "QuestFont_Huge", "GameFontNormalLarge", { 0.902, 0.788, 0.671 }); f.foot.head:SetPoint("TOP", 0, -22)
  f.cost = label(f.foot, "GameFontHighlight", "GameFontHighlight", { 1, 1, 1 }); f.cost:SetPoint("BOTTOMLEFT", PAD, 9)
  f.gift = gift(f, 1)

  -- Les trois boutons rouges du jeu, comme sous une quête
  local x = o.buttons[1]
  local function button(w, fn)
    local b = CreateFrame("Button", nil, f, "UIPanelButtonTemplate"); b:SetSize(w, 22); b:SetPoint("BOTTOMLEFT", x, o.buttons[2]); b:SetScript("OnClick", fn)
    x = x + w
    return b
  end
  f.drop = button(o.buttons[3], function()
    local g = f.goal
    if not g then return end
    -- (comme pour une quête : un premier clic demande, le deuxième abandonne)
    if not g.done and f.sure ~= g then
      f.sure = g
      safe(f)
      if C_Timer and C_Timer.After then C_Timer.After(4, function() if f.sure == g then f.sure = false; if f:IsShown() then safe(f) end end end) end
      return
    end
    f:Hide()
    G.drop(g)
  end)
  f.goTo = button(o.buttons[4], function() if f.goal then G.go(f.goal) end end)
  f.stop = button(o.buttons[5], function()
    local g = f.goal
    if g and not g.done then G.trackSay(g, G.isOff(g)) end
  end)
  f:SetScript("OnHide", function()
    f.goal, f.sure = false, false
    GameTooltip:Hide()
    if f.closed then f.closed() end
  end)
end
local function open(f, g)
  f.goal, f.sure = g, false
  f.view:SetVerticalScroll(0)
  f:Show()
  safe(f)
end
G.page = { fill = fill, open = open, draw = safe }

local function build()
  for _, t in ipairs({ "ButtonFrameTemplateNoPortrait", "PortraitFrameTemplate", "BackdropTemplate" }) do
    local ok, f = pcall(CreateFrame, "Frame", "FORGEVERObjectifPage", UIParent, t)
    if ok and f then win = f break end
  end
  win:SetSize(W, H); win:SetFrameStrata("HIGH"); win:SetToplevel(true); win:SetClampedToScreen(true); win:SetMovable(true); win:EnableMouse(true)
  if type(rawget(win, "Inset")) == "table" then win.Inset:Hide() end
  if win.SetTitle then pcall(win.SetTitle, win, G.name()) end
  if type(rawget(win, "CloseButton")) ~= "table" then
    local x = CreateFrame("Button", nil, win, "UIPanelCloseButton"); x:SetPoint("TOPRIGHT", 0, 0); x:SetScript("OnClick", function() win:Hide() end)
  end
  win:RegisterForDrag("LeftButton")
  win:SetScript("OnDragStart", function(f) f:StartMoving() end)
  win:SetScript("OnDragStop", function(f)
    f:StopMovingOrSizing()
    local p, _, rp, x, y = f:GetPoint()
    ns.db.confortPos = ns.db.confortPos or {}
    ns.db.confortPos.objectifPage = { p, rp, x, y }
  end)
  if UISpecialFrames then table.insert(UISpecialFrames, "FORGEVERObjectifPage") end -- (Échap ferme)
  local p = ns.db.confortPos and ns.db.confortPos.objectifPage
  if type(p) == "table" and p[1] then win:SetPoint(p[1], UIParent, p[2] or p[1], p[3] or 0, p[4] or 0) else win:SetPoint("LEFT", UIParent, "LEFT", 290, 20) end
  fill(win, { w = 306, x = 8, top = 24, bottom = 34, buttons = { 8, 7, 100, 100, 106 } })
end

-- Un mot trop long pour son bouton (allemand, russe) : écrit un peu plus petit, jamais coupé
local function fit(b)
  local fs = ask(b.GetFontString, b)
  if type(fs) ~= "table" or type(fs.SetTextScale) ~= "function" then return end
  ask(fs.SetTextScale, fs, 1)
  local w, room = num(ask(fs.GetStringWidth, fs)), (num(ask(b.GetWidth, b)) or 105) - 12
  if w and w > room then ask(fs.SetTextScale, fs, math.max(0.7, room / w)) end
end
-- Ce qu'on te demande, en une ou deux phrases
local function story(g, o)
  if g.done or o.done then return L("C'est fait ! Tu peux ranger cet objectif.", "Done! You can put this goal away.") end
  if ns.isStr(o.story) then return plain(o.story) end
  if g.kind == "item" then
    local d = ns.DBItem and ns.DBItem(g.id)
    local src = d and ask(ns.SourceText, ns, d, true)
    return L("Tu veux obtenir cette pièce. ", "You want to get this piece. ") .. (ns.isStr(src) and plain(ns.Tr(src)) .. "." or "")
  end
  return L("Suis les étapes dans l'ordre : la flèche passe toute seule de l'une à l'autre.", "Follow the steps in order: the arrow moves from one to the next by itself.")
end
function draw(f)
  local g = f.goal
  if not g then return end
  if G.get(g.kind, g.id) ~= g then f:Hide() return end
  local o = G.steps(g)
  local page, inner = f.page, f.o.w - PAD * 2
  f.icon:SetTexture(o.icon or "Interface\\Icons\\INV_Misc_QuestionMark")
  f.name:SetText(plain(o.title))
  -- (la zone, le donjon ou le raid avant le titre, comme dans la liste)
  local place = ns:ConfortOn("goalsPlace") and G.place(g) or nil
  f.place:SetText(place or ""); f.place:SetShown(place ~= nil)
  local up = place and height(f.place, 11) + 2 or 0
  f.name:ClearAllPoints(); f.name:SetPoint("TOPLEFT", f.icon, "TOPRIGHT", 9, -up)
  local y = -12 - math.max(30, up + height(f.name, 18)) - 10
  f.story:ClearAllPoints(); f.story:SetPoint("TOPLEFT", page, "TOPLEFT", PAD, y); f.story:SetText(story(g, o))
  y = y - height(f.story, 14) - 7
  f.more:ClearAllPoints(); f.more:SetPoint("TOPLEFT", page, "TOPLEFT", PAD, y); f.more.text:SetText(L("Voir sa fiche ›", "Open its page ›"))
  y = y - 15 - 13
  f.head:ClearAllPoints(); f.head:SetPoint("TOPLEFT", page, "TOPLEFT", PAD, y); f.head:SetText(L("Objectifs", "Objectives"))
  y = y - height(f.head, 18) - 7
  local cur, n, cost = o.now and o.steps[o.now], 0, 0
  for _, s in ipairs(allSteps(o)) do
    n = n + 1
    local r = row(f, n)
    r.step = s
    cost = cost + (s.done and 0 or num(s.cost) or 0)
    local c = (g.done or s.done) and DONE or s == cur and LINK or INK
    r:ClearAllPoints(); r:SetPoint("TOPLEFT", page, "TOPLEFT", PAD, y); r:SetWidth(inner)
    r.mark:SetText(s.done and "|TInterface\\RaidFrame\\ReadyCheck-Ready:12:12|t" or s == cur and "›" or "•"); r.mark:SetTextColor(c[1], c[2], c[3])
    r.text:SetWidth(inner - 15)
    r.text:SetText(plain(s.text) .. (s.need and (L(" : ", ": ") .. (s.cur or 0) .. "/" .. s.need .. (s.count and (" " .. s.count) or "")) or ""))
    r.text:SetTextColor(c[1], c[2], c[3])
    local h = height(r.text, 14)
    local where = not s.done and not g.done and (s.where or s.at and s.at.label ~= plain(s.text) and G.mapName(s.at.map)) or nil
    if where and tostring(s.text):find(where, 1, true) then where = nil end -- (« Va voir X, Mulgore » le dit déjà)
    r.where:SetShown(where ~= nil)
    if where then r.where:SetWidth(inner - 15); r.where:SetText(plain(where)); h = h + 1 + height(r.where, 11) end
    r:SetHeight(h); r:Show()
    y = y - h - 6
  end
  for i = n + 1, #f.rows do f.rows[i]:Hide(); f.rows[i].step = false end
  page:SetHeight(-y + 10)
  -- Les récompenses et le coût, sur le bas sombre ; rien à y mettre : pas de bas
  local list = type(o.reward) == "table" and (o.reward[1] and o.reward or (o.reward.item or o.reward.text) and { o.reward }) or {}
  local total = not g.done and (num(o.cost) or cost) or 0
  for i, x in ipairs(list) do
    local b = gift(f, i)
    b.item, b.spell = x.item or false, x.spell or false
    b.icon:SetTexture(x.icon or x.item and ask((C_Item and C_Item.GetItemIconByID) or GetItemIcon, x.item) or x.spell and ask(ns.SpellIcon, ns, x.spell) or o.icon)
    local name, q = nil, nil
    if x.item then name, q = G.itemName(x.item) end
    b.text:SetText((x.item and name or plain(x.text)) .. (x.sub and ("\n|cffb0a080" .. x.sub .. "|r") or ""))
    q = x.item and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[num(q) or o.quality or -1]
    if q then b.text:SetTextColor(q.r, q.g, q.b) else b.text:SetTextColor(1, 1, 1) end
    b:Show()
  end
  for i = #list + 1, #f.gifts do f.gifts[i]:Hide(); f.gifts[i].item, f.gifts[i].spell = false, false end
  local rest = type(o.reward) == "table" and num(o.reward.more) or 0
  local foot = (#list > 0 or total > 0) and 56 + #list * 37 + ((total > 0 or rest > 0) and 22 or 0) or 0
  f.foot:SetShown(foot > 0); f.foot:SetHeight(math.max(1, foot))
  f.foot.head:SetText(#list == 0 and L("Coût", "Cost") or #list > 1 and L("Récompenses", "Rewards") or L("Récompense", "Reward"))
  f.cost:SetShown(total > 0 or rest > 0)
  f.cost:SetText((rest > 0 and string.format(L("et %d de plus", "and %d more"), rest) or "") .. (rest > 0 and total > 0 and " · " or "")
    .. (total > 0 and L("Coût : ", "Cost: ") .. ns.MoneyShort(total) or ""))
  f.view:SetSize(f.o.w, (num(f:GetHeight()) or H) - f.o.top - f.o.bottom - (f.o.band or 6) - (foot > 0 and foot or 6))
  local most = math.max(0, page:GetHeight() - f.view:GetHeight())
  if (f.view:GetVerticalScroll() or 0) > most then f.view:SetVerticalScroll(most) end
  f.Slide()
  f.drop:SetText(g.done and L("Retirer", "Remove") or f.sure == g and L("Sûr ?", "Sure?") or L("Abandonner", "Abandon"))
  f.goTo:SetText(L("M'y emmener", "Take me there")); if o.at and not g.done then f.goTo:Enable() else f.goTo:Disable() end
  f.stop:SetText(G.isOff(g) and L("Suivre", "Track") or L("Ne plus suivre", "Stop tracking")); if g.done then f.stop:Disable() else f.stop:Enable() end
  fit(f.drop); fit(f.goTo); fit(f.stop)
end
-- Ouvre la page d'un objectif ; un deuxième clic droit sur le même la referme
local rows = {} -- (tests)
function G.sheet(g)
  if win and win:IsShown() and win.goal == g then win:Hide() return end
  if not win then build(); win.rows = rows end
  open(win, g)
end
G.onChange(function() if win and win:IsShown() then safe(win) end end)
ns.ConfortWhen({ "goals", "goalsSheet" }, function() if win and not (G.on() and ns:ConfortOn("goalsSheet")) then win:Hide() end end)
ns._GoalSheet = { win = function() return win end, rows = rows } -- (tests)
