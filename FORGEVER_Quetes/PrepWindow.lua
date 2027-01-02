-- FORGEVER — Petite fenêtre de préparation d'un donjon (Réglages › Donjons, « prepWindow », coupée au départ) : pendant
-- « Suivre », les quêtes à aller chercher, la plus proche d'abord, et celles de ton journal à finir avant. Un clic sur une
-- ligne pose un repère (là où la prendre, ou sur l'objectif) ; un clic droit l'enlève de la liste. Elle se ferme en entrant
-- dans le donjon. Rien ne tourne quand elle est cachée. Données : ns:DungeonPrep (Preparation.lua).
local ADDON, ns = "FORGEVER", FORGEVER_NS -- (module Quêtes : la table partagée de FORGEVER, Data.lua)

ns.ConfortDefine("donjons", "Avant d'entrer", {
  { key = "prepWindow", label = "Petite fenêtre de préparation", def = false,
    desc = "Quand tu suis un donjon depuis ses quêtes : les quêtes du donjon à aller chercher, la plus proche d'abord, dans une petite fenêtre à l'écran. Clic sur une ligne : un repère." },
})

local W, ROW, MAX = 300, 34, 7
local win, zid, ticker
local function skin() return ns.Theme and ns.Theme.skin() or { text = { 1, 1, 1 }, muted = { 0.6, 0.6, 0.6 } } end
local function fs(parent, font, size)
  local t = ns.TrFS(parent:CreateFontString(nil, "OVERLAY", font or "GameFontHighlight"))
  if ns.Theme and ns.Theme.font then ns.Theme.font(t, "medium", size or 12) end
  t:SetJustifyH("LEFT"); pcall(t.SetWordWrap, t, false)
  return t
end
local function far(d) return ns.DistanceText(d) end -- (PlanMetier.lua)

local refresh
local function row(i)
  local r = win.rows[i]
  if r then return r end
  r = CreateFrame("Button", nil, win)
  r:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  r:SetSize(W - 16, ROW - 2)
  r.hl = r:CreateTexture(nil, "HIGHLIGHT"); r.hl:SetAllPoints(); r.hl:SetColorTexture(1, 1, 1, 0.08)
  r.icon = r:CreateTexture(nil, "ARTWORK"); r.icon:SetSize(16, 16); r.icon:SetPoint("TOPLEFT", 2, -3)
  r.name = fs(r, "GameFontHighlight", 12); r.name:SetPoint("TOPLEFT", 22, -3); r.name:SetPoint("RIGHT", -52, 0)
  r.right = fs(r, "GameFontHighlightSmall", 11); r.right:SetPoint("TOPRIGHT", -2, -4); r.right:SetJustifyH("RIGHT")
  r.sub = fs(r, "GameFontHighlightSmall", 11); r.sub:SetPoint("TOPLEFT", 22, -18); r.sub:SetPoint("RIGHT", -2, 0)
  r:SetScript("OnClick", function(self, button)
    local x = self.x
    if not x then return end
    if button == "RightButton" then
      if x.qid and not x.onStep then ns:PrepHide(x.qid, true); refresh() end
      return
    end
    if x.at then ns.GoTo(x.at.map, x.at.x, x.at.y, x.stepName or x.name, false)
    elseif x.onStep or x.ready == false then
      local spot = ns.QuestObjectiveSpot and ns.QuestObjectiveSpot(x.onStep and x.step or x.qid)
      if spot then ns.GoTo(spot.map, spot.x, spot.y, x.stepName or x.name, false) end
    end
  end)
  r:SetScript("OnEnter", function(self)
    local x = self.x
    if not x then return end
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    ns.TrTip(GameTooltip, x.stepName or x.name, 1, 0.82, 0)
    if x.stepName then ns.TrAdd(GameTooltip, "Elle ouvre « " .. x.name .. " »", 0.85, 0.85, 0.85, true) end
    ns.TrAdd(GameTooltip, "Clic : un repère sur la carte", 0.6, 0.6, 0.6)
    if not x.onStep then ns.TrAdd(GameTooltip, "Clic droit : l'enlever de la liste", 0.6, 0.6, 0.6) end
    GameTooltip:Show()
  end)
  r:SetScript("OnLeave", function() GameTooltip:Hide() end)
  win.rows[i] = r
  return r
end

local function create()
  win = CreateFrame("Frame", "FORGEVERPrepWindow", UIParent, "TooltipBackdropTemplate")
  if ns.Theme and ns.Theme.panel then ns.Theme.panel(win) end -- (style Battle.net)
  win:SetSize(W, 120); win:SetFrameStrata("MEDIUM"); win:SetClampedToScreen(true)
  win:EnableMouse(true); win:SetMovable(true); win:RegisterForDrag("LeftButton")
  win:SetScript("OnDragStart", win.StartMoving)
  win:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    local p, _, rp, x, y = self:GetPoint(1)
    if ns.db then ns.db.prepWinPos = { p, rp, x, y } end
  end)
  local pos = ns.db and ns.db.prepWinPos
  if type(pos) == "table" and pos[1] then win:SetPoint(pos[1], UIParent, pos[2] or pos[1], pos[3] or 0, pos[4] or 0)
  else win:SetPoint("LEFT", UIParent, "LEFT", 40, 60) end
  win.title = fs(win, "GameFontNormal", 14); win.title:SetPoint("TOPLEFT", 10, -9); win.title:SetPoint("RIGHT", -30, 0)
  win.info = fs(win, "GameFontHighlightSmall", 11); win.info:SetPoint("TOPLEFT", 10, -28); win.info:SetPoint("RIGHT", -10, 0)
  win.foot = fs(win, "GameFontHighlightSmall", 11); win.foot:SetPoint("BOTTOMLEFT", 10, 8); win.foot:SetPoint("RIGHT", -10, 0)
  pcall(win.foot.SetWordWrap, win.foot, true)
  local x = CreateFrame("Button", nil, win); x:SetSize(22, 22); x:SetPoint("TOPRIGHT", -4, -4)
  x.t = fs(x, "GameFontHighlight", 15); x.t:SetPoint("CENTER"); x.t:SetText("×")
  x:SetScript("OnClick", function() win:Hide() end)
  win.close = x
  win.rows = {}
  -- Vivante seulement quand elle est montrée : ta position (toutes les 5 s, la plus proche change) et l'entrée du donjon
  local ev = CreateFrame("Frame", nil, win)
  ev:SetScript("OnEvent", function()
    local okI, inside, kind = pcall(IsInInstance)
    if okI and inside and (kind == "party" or kind == "raid") then win:Hide() else refresh() end
  end)
  win:SetScript("OnShow", function()
    for _, e in ipairs({ "ZONE_CHANGED_NEW_AREA", "PLAYER_ENTERING_WORLD" }) do pcall(ev.RegisterEvent, ev, e) end
    if not ticker and C_Timer and C_Timer.NewTicker then ticker = C_Timer.NewTicker(5, function() if win:IsShown() then refresh() end end) end
  end)
  win:SetScript("OnHide", function()
    ev:UnregisterAllEvents()
    if ticker then ticker:Cancel(); ticker = nil end
  end)
  win:Hide()
  if UISpecialFrames then table.insert(UISpecialFrames, "FORGEVERPrepWindow") end -- (Échap ferme)
end

-- Ce que montre la fenêtre : les quêtes à prendre (la plus proche d'abord), puis celles du journal à finir avant
local QUEST, IN_LOG = "Interface\\GossipFrame\\AvailableQuestIcon", "Interface\\GossipFrame\\ActiveQuestIcon"
refresh = function()
  if not (win and win:IsShown() and zid) then return end
  local r = ns:DungeonPrep(zid)
  local s = skin()
  win.title:SetText(ns.FrEn("Préparation : ", "Preparation: ") .. (ns.InstanceName(zid) or ""))
  local inLog = #r.log
  win.info:SetText(ns.FrEn(inLog .. " dans ton journal · " .. #r.take .. " à prendre", inLog .. " in your log · " .. #r.take .. " to pick up"))
  win.info:SetTextColor(s.muted[1], s.muted[2], s.muted[3])
  local list = {}
  for _, x in ipairs(r.take) do list[#list + 1] = x end
  for _, x in ipairs(r.log) do if x.onStep then list[#list + 1] = x end end
  for _, x in ipairs(r.lost) do list[#list + 1] = x end
  local n = 0
  for i = 1, math.min(MAX, #list) do
    local x = list[i]
    n = n + 1
    local rr = row(n)
    rr.x = x
    rr:ClearAllPoints(); rr:SetPoint("TOPLEFT", 8, -46 - (n - 1) * ROW)
    rr.icon:SetTexture(x.onStep and IN_LOG or QUEST)
    rr.name:SetText(x.stepName or x.name); rr.name:SetTextColor(s.text[1], s.text[2], s.text[3])
    local sub
    if x.onStep then sub = ns.FrEn("À finir d'abord", "Finish it first")
    elseif x.at then sub = (x.giver and ((x.object and "" or ns.FrEn("chez ", "at ")) .. x.giver .. " · ") or "") .. ns.UiMapName(x.at.map)
    else sub = ns.FrEn("pas de repère connu", "no known pin") end
    rr.sub:SetText(sub); rr.sub:SetTextColor(s.muted[1], s.muted[2], s.muted[3])
    rr.right:SetText(x.at and far(x.at.d) or ""); rr.right:SetTextColor(s.muted[1], s.muted[2], s.muted[3])
    rr:Show()
  end
  for i = n + 1, #win.rows do win.rows[i]:Hide() end
  local foot
  if #list == 0 then
    foot = #r.inside > 0 and "Tout est pris : le reste se prend dans le donjon." or "Toutes les quêtes sont prises. Bon donjon !"
  elseif #list > MAX then foot = ns.FrEn("Et " .. (#list - MAX) .. " autres sur la page du donjon.", "And " .. (#list - MAX) .. " more on the dungeon page.") end
  win.foot:SetText(foot or ""); win.foot:SetShown(foot ~= nil); win.foot:SetTextColor(s.muted[1], s.muted[2], s.muted[3])
  win:SetHeight(46 + math.max(1, n) * ROW + (foot and 22 or 6))
end
ns.PrepWindowRefresh = function() pcall(refresh) end

-- « Suivre » (Preparation.lua) : la fenêtre suit le donjon guidé, si le réglage est allumé
function ns.PrepWindowFollow(z)
  if not z then return end
  if not ns:ConfortOn("prepWindow") then return end
  local okI, inside = pcall(IsInInstance)
  if okI and inside then return end
  if not win then create() end
  zid = z
  win:Show()
  refresh()
end
ns.ConfortWhen("prepWindow", function(on) if not on and win then win:Hide() end end)
ns._PrepWindow = function() return win end -- (tests)
