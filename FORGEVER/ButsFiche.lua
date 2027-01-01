local _, ns = ...

-- FORGEVER — La page d'un objectif, comme une quête du journal (01/01/2027 : « ça doit vraiment faire pro comme une quête
-- du jeu réel »). Clic droit sur un objectif (à l'écran ou dans le journal) : le parchemin du journal des quêtes, avec ce
-- qu'on te demande, chaque étape et où la faire, la récompense, et ce que ça coûte.
--   · survoler une étape : l'objet et tous les endroits connus ; cliquer dessus : la flèche y mène ;
--   · en bas : « M'y emmener », « Ne plus suivre », « Voir la fiche » (sa page dans FORGEVER).
-- Images et polices : celles du journal des quêtes du jeu. Rien du jeu n'est touché : c'est une fenêtre à nous.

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

local W, H, PAGE_W, PAD = 322, 520, 306, 18
local INK, DONE, SOFT, LINK = { 0.16, 0.09, 0.03 }, { 0.36, 0.31, 0.22 }, { 0.36, 0.22, 0.08 }, { 0.5, 0.05, 0.02 }
local win, page, shownGoal
local rows = {}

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
local function row(i)
  local r = rows[i]
  if r then return r end
  r = CreateFrame("Button", nil, page)
  r.step = false
  r.hover = r:CreateTexture(nil, "BACKGROUND"); r.hover:SetPoint("TOPLEFT", -6, 1); r.hover:SetPoint("BOTTOMRIGHT", 4, -1); r.hover:SetColorTexture(0.45, 0.25, 0.05, 0.16); r.hover:Hide()
  r.mark = label(r, "QuestFont", "GameFontHighlight", INK); r.mark:SetPoint("TOPLEFT", 0, 0)
  r.text = label(r, "QuestFont", "GameFontHighlight", INK); r.text:SetPoint("TOPLEFT", 15, 0)
  r.where = label(r, "QuestFontNormalSmall", "GameFontHighlightSmall", SOFT); r.where:SetPoint("TOPLEFT", r.text, "BOTTOMLEFT", 0, -1)
  r:SetScript("OnEnter", function(self) self.hover:SetShown(self.step and (self.step.at or self.step.act) and not self.step.done and true or false); stepTip(self) end)
  r:SetScript("OnLeave", function(self) self.hover:Hide(); GameTooltip:Hide() end)
  r:SetScript("OnClick", function(self)
    local s = self.step
    if s and s.act and not s.done then GameTooltip:Hide(); pcall(s.act) return end
    if s and s.at and not s.done and shownGoal then GameTooltip:Hide(); G.go(shownGoal, nil, nil, s) end
  end)
  rows[i] = r
  return r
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
  win:SetScript("OnHide", function() shownGoal = nil; GameTooltip:Hide() end)
  if UISpecialFrames then table.insert(UISpecialFrames, "FORGEVERObjectifPage") end -- (Échap ferme)
  local p = ns.db.confortPos and ns.db.confortPos.objectifPage
  if type(p) == "table" and p[1] then win:SetPoint(p[1], UIParent, p[2] or p[1], p[3] or 0, p[4] or 0) else win:SetPoint("LEFT", UIParent, "LEFT", 290, 20) end

  -- Le parchemin du journal, et son bas sombre pour la récompense
  local bg = win:CreateTexture(nil, "ARTWORK")
  bg:SetPoint("TOPLEFT", 8, -24); bg:SetPoint("BOTTOMRIGHT", -8, 34)
  if not ns.GameArt(bg, "questdetailsbackgrounds") then bg:SetColorTexture(0.84, 0.72, 0.5, 1); bg:Show() end
  win.foot = win:CreateTexture(nil, "ARTWORK", nil, 1)
  win.foot:SetPoint("BOTTOMLEFT", bg, "BOTTOMLEFT"); win.foot:SetPoint("BOTTOMRIGHT", bg, "BOTTOMRIGHT")
  if not ns.GameArt(win.foot, "questdetails-rewardsoverlay") then win.foot:SetColorTexture(0.17, 0.1, 0.04, 0.95); win.foot:Show() end

  win.view = CreateFrame("ScrollFrame", nil, win)
  win.view:SetPoint("TOPLEFT", bg, "TOPLEFT", 0, -6)
  page = CreateFrame("Frame", nil, win.view); page:SetSize(PAGE_W, 10)
  win.view:SetScrollChild(page)
  win.view:EnableMouseWheel(true)
  -- (une page trop longue défile à la molette ; un fin curseur brun le montre)
  win.slide = win:CreateTexture(nil, "OVERLAY"); win.slide:SetWidth(4); win.slide:SetColorTexture(0.35, 0.18, 0.05, 0.75); win.slide:Hide()
  win.Slide = function()
    local f = win.view
    local all, seen = page:GetHeight() or 1, f:GetHeight() or 1
    win.slide:SetShown(all > seen + 1)
    if all <= seen + 1 then return end
    local long = math.max(24, (seen - 12) * seen / all)
    win.slide:SetHeight(long)
    win.slide:ClearAllPoints(); win.slide:SetPoint("TOPRIGHT", f, "TOPRIGHT", -9, -6 - (seen - 12 - long) * (f:GetVerticalScroll() or 0) / (all - seen))
  end
  win.view:SetScript("OnMouseWheel", function(f, d)
    local most = math.max(0, page:GetHeight() - f:GetHeight())
    f:SetVerticalScroll(math.max(0, math.min(most, (f:GetVerticalScroll() or 0) - d * 36)))
    win.Slide()
  end)
  win.icon = page:CreateTexture(nil, "ARTWORK"); win.icon:SetSize(30, 30); win.icon:SetPoint("TOPLEFT", PAD, -12); win.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  win.name = label(page, "QuestTitleFont", "GameFontNormalLarge", { 0, 0, 0 }); win.name:SetPoint("TOPLEFT", win.icon, "TOPRIGHT", 9, 0); win.name:SetWidth(PAGE_W - PAD * 2 - 39)
  win.story = label(page, "QuestFont", "GameFontHighlight", INK); win.story:SetWidth(PAGE_W - PAD * 2)
  win.head = label(page, "QuestTitleFont", "GameFontNormalLarge", { 0, 0, 0 })

  win.foot.head = label(win, "QuestFont_Shadow_Huge", "GameFontNormalLarge", { 1, 0.82, 0 })
  win.foot.head:SetPoint("TOPLEFT", win.foot, "TOPLEFT", PAD, -8)
  win.gift = CreateFrame("Button", nil, win); win.gift:SetHeight(34); win.gift.item = false
  win.gift:SetPoint("TOPLEFT", win.foot, "TOPLEFT", PAD, -40); win.gift:SetPoint("RIGHT", win.foot, "RIGHT", -PAD, 0)
  win.gift.icon = win.gift:CreateTexture(nil, "ARTWORK"); win.gift.icon:SetSize(32, 32); win.gift.icon:SetPoint("LEFT"); win.gift.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  win.gift.text = label(win.gift, "GameFontHighlight", "GameFontHighlight", { 1, 1, 1 }); win.gift.text:SetPoint("LEFT", win.gift.icon, "RIGHT", 9, 0); win.gift.text:SetPoint("RIGHT")
  win.gift:SetScript("OnEnter", function(b)
    if not b.item then return end
    GameTooltip:SetOwner(b, "ANCHOR_RIGHT")
    if pcall(GameTooltip.SetHyperlink, GameTooltip, "item:" .. b.item) then GameTooltip:Show() end
  end)
  win.gift:SetScript("OnLeave", function() GameTooltip:Hide() end)
  win.cost = label(win, "GameFontHighlight", "GameFontHighlight", { 1, 1, 1 }); win.cost:SetPoint("RIGHT", win.foot, "RIGHT", -PAD, 0)

  -- Les boutons rouges du jeu, comme sous une quête
  local function button(w, fn) local b = CreateFrame("Button", nil, win, "UIPanelButtonTemplate"); b:SetSize(w, 22); b:SetScript("OnClick", fn); return b end
  win.goTo = button(104, function() if shownGoal then G.go(shownGoal) end end); win.goTo:SetPoint("BOTTOMLEFT", 8, 7)
  win.stop = button(104, function()
    local g = shownGoal
    if not g then return end
    win:Hide()
    if G.unfollow then G.unfollow(g) else G.remove(g.kind, g.id) end
  end); win.stop:SetPoint("LEFT", win.goTo, "RIGHT", 1, 0)
  win.more = button(96, function() local g = shownGoal; if g then win:Hide(); G.open(g) end end); win.more:SetPoint("LEFT", win.stop, "RIGHT", 1, 0)
end

-- Ce qu'on te demande, en une ou deux phrases
local function story(g, o)
  if g.done then return L("C'est fait ! Tu peux ranger cet objectif.", "Done! You can put this goal away.") end
  if ns.isStr(o.story) then return plain(o.story) end
  if g.kind == "item" then
    local d = ns.DBItem and ns.DBItem(g.id)
    local src = d and ask(ns.SourceText, ns, d, true)
    return L("Tu veux obtenir cette pièce. ", "You want to get this piece. ") .. (ns.isStr(src) and plain(ns.Tr(src)) .. "." or "")
  end
  return L("Suis les étapes dans l'ordre : la flèche passe toute seule de l'une à l'autre.", "Follow the steps in order: the arrow moves from one to the next by itself.")
end
function draw()
  local g = shownGoal
  if not (win and g) then return end
  if not G.has(g.kind, g.id) then win:Hide() return end
  local o = G.steps(g)
  win.icon:SetTexture(o.icon or "Interface\\Icons\\INV_Misc_QuestionMark")
  win.name:SetText(plain(o.title))
  local y = -12 - math.max(30, height(win.name, 18)) - 10
  win.story:ClearAllPoints(); win.story:SetPoint("TOPLEFT", page, "TOPLEFT", PAD, y); win.story:SetText(story(g, o))
  y = y - height(win.story, 14) - 14
  win.head:ClearAllPoints(); win.head:SetPoint("TOPLEFT", page, "TOPLEFT", PAD, y); win.head:SetText(L("Objectifs", "Objectives"))
  y = y - height(win.head, 18) - 7
  local cur, n, cost = o.now and o.steps[o.now], 0, 0
  for _, s in ipairs(allSteps(o)) do
    n = n + 1
    local r = row(n)
    r.step = s
    cost = cost + (s.done and 0 or num(s.cost) or 0)
    local c = (g.done or s.done) and DONE or s == cur and LINK or INK
    r:ClearAllPoints(); r:SetPoint("TOPLEFT", page, "TOPLEFT", PAD, y); r:SetWidth(PAGE_W - PAD * 2)
    r.mark:SetText(s.done and "|TInterface\\RaidFrame\\ReadyCheck-Ready:12:12|t" or s == cur and "›" or "•"); r.mark:SetTextColor(c[1], c[2], c[3])
    r.text:SetWidth(PAGE_W - PAD * 2 - 15)
    r.text:SetText(plain(s.text) .. (s.need and (L(" : ", ": ") .. (s.cur or 0) .. "/" .. s.need .. (s.count and (" " .. s.count) or "")) or ""))
    r.text:SetTextColor(c[1], c[2], c[3])
    local h = height(r.text, 14)
    local where = not s.done and not g.done and (s.where or s.at and s.at.label ~= plain(s.text) and G.mapName(s.at.map)) or nil
    if where and tostring(s.text):find(where, 1, true) then where = nil end -- (« Va voir X, Mulgore » le dit déjà)
    r.where:SetShown(where ~= nil)
    if where then r.where:SetWidth(PAGE_W - PAD * 2 - 15); r.where:SetText(plain(where)); h = h + 1 + height(r.where, 11) end
    r:SetHeight(h); r:Show()
    y = y - h - 6
  end
  for i = n + 1, #rows do rows[i]:Hide(); rows[i].step = false end
  page:SetHeight(-y + 10)
  -- La récompense et le coût, sur le bas sombre ; rien à y mettre : pas de bas
  local gift = type(o.reward) == "table" and o.reward or nil
  local total = num(o.cost) or cost
  local foot = (gift or total > 0) and (gift and 84 or 40) or 0
  win.foot:SetShown(foot > 0); win.foot.head:SetShown(gift ~= nil); win.gift:SetShown(gift ~= nil)
  if foot > 0 then win.foot:SetHeight(foot) end
  if gift then
    win.foot.head:SetText(L("Récompense", "Reward"))
    win.gift.item = gift.item or false
    win.gift.icon:SetTexture(gift.item and ask((C_Item and C_Item.GetItemIconByID) or GetItemIcon, gift.item) or o.icon)
    win.gift.text:SetText(gift.item and (G.itemName(gift.item)) or plain(gift.text))
    local q = gift.item and o.quality and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[o.quality]
    if q then win.gift.text:SetTextColor(q.r, q.g, q.b) else win.gift.text:SetTextColor(1, 1, 1) end
  end
  win.cost:ClearAllPoints(); win.cost:SetPoint("TOPRIGHT", win.foot, "TOPRIGHT", -PAD, -12)
  win.cost:SetShown(total > 0 and not g.done)
  win.cost:SetText(L("Coût : ", "Cost: ") .. ns.MoneyShort(total))
  win.view:SetSize(PAGE_W, H - 24 - 34 - 12 - foot)
  local most = math.max(0, page:GetHeight() - win.view:GetHeight())
  if (win.view:GetVerticalScroll() or 0) > most then win.view:SetVerticalScroll(most) end
  win.Slide()
  win.goTo:SetText(L("M'y emmener", "Take me there")); if o.at and not g.done then win.goTo:Enable() else win.goTo:Disable() end
  win.stop:SetText(g.done and L("Ranger", "Put away") or L("Ne plus suivre", "Stop tracking"))
  win.more:SetText(L("Voir la fiche", "Open details"))
end
local function safe()
  local ok, err = pcall(draw)
  if not ok and ns.LogError then pcall(ns.LogError, ns, err) end
end
-- Ouvre la page d'un objectif ; un deuxième clic droit sur le même la referme
function G.sheet(g)
  if win and win:IsShown() and shownGoal == g then win:Hide() return end
  if not win then build() end
  shownGoal = g
  win.view:SetVerticalScroll(0)
  win:Show()
  safe()
end
G.onChange(function() if win and win:IsShown() then safe() end end)
ns.ConfortWhen({ "goals", "goalsSheet" }, function() if win and not (G.on() and ns:ConfortOn("goalsSheet")) then win:Hide() end end)
ns._GoalSheet = { win = function() return win end, rows = rows } -- (tests)
