-- FORGEVER — Réputation suivie (26/12/2026 : « afficher un repère sur les donneurs de quêtes de la réputation que l'on
-- suit […] qu'ils aient un signe distinctif au-dessus d'eux pour dire qu'ils ont une quête disponible qui monte cette
-- réputation »). Une réputation à la fois, choisie sur sa ligne de la page Réputations. Tant qu'elle est suivie, le
-- « ! » vert marque ceux qui ont une quête à prendre maintenant (ou un apport à leur rendre, si tu as l'objet) :
--   · au-dessus de leur barre de nom (si le jeu l'affiche) ;
--   · sur la carte du monde ;
--   · dans leur infobulle, avec les quêtes et leurs points.
-- Rien n'est allumé tant qu'on ne suit rien : aucun événement écouté, aucun cadre créé.
local ADDON, ns = "FORGEVER", FORGEVER_NS -- (module Quêtes et réputations : la table partagée de FORGEVER, Data.lua)

local function ask(fn, ...) if type(fn) ~= "function" then return nil end local ok, a = pcall(fn, ...); if ok then return a end end
local function store()
  if not ns.db then return nil end
  ns.db.repWatch = type(ns.db.repWatch) == "table" and ns.db.repWatch or {}
  return ns.db.repWatch
end
function ns.RepWatched()
  local s = store()
  return s and ns.charKey and tonumber(s[ns.charKey]) or nil
end

-- Les donneurs du moment, gardés tant que rien ne change (quête prise ou rendue, niveau gagné)
local cache, cacheN
local function givers()
  local f = ns.RepWatched()
  if not (f and ns._RepGivers) then return {}, 0 end
  if not cache then
    local ok, t, n = pcall(ns._RepGivers, f)
    cache, cacheN = ok and type(t) == "table" and t or {}, ok and tonumber(n) or 0
  end
  return cache, cacheN
end
ns.RepWatchGivers = givers

local function npcOf(guid)
  -- (en combat le jeu rend un identifiant « secret » : illisible, et le lire lève une erreur — 832 fois le 26/12/2026)
  if type(guid) ~= "string" or (issecretvalue and issecretvalue(guid)) then return nil end
  local kind, id = guid:match("^(%a+)%-%d+%-%d+%-%d+%-%d+%-(%d+)%-")
  return (kind == "Creature" or kind == "Vehicle") and tonumber(id) or nil
end
ns._RepWatchNpc = npcOf -- (tests)
local function questLine(e)
  local okT, title = pcall(function() return ns.QuestTitle and ns.QuestTitle(e[1]) end)
  return okT and ns.isStr(title) and title or "?", "+" .. (ns.BigNum and ns.BigNum(e[2]) or tostring(e[2]))
end
-- Le signe : le « ! » des quêtes du jeu, en vert (26/12/2026 : « icône reconnaissable de couleur différente que jaune
-- ou bleu, "!" ») — le même au-dessus des PNJ et sur la carte. L'image du jeu, grisée puis teintée ; une ombre noire
-- dessous pour rester lisible sur une carte claire comme sur une forêt.
local MARK, GREEN = "Interface\\GossipFrame\\AvailableQuestIcon", { 0.25, 1, 0.35 }
ns._RepWatchIcon = MARK -- (tests)
local function icon() return MARK end
local function crest(parent, size)
  local m = CreateFrame("Frame", nil, parent)
  m:SetSize(size, size)
  -- (pas d'ombre dessous : « il faut retirer toutes les ombres », 26/12/2026 — le « ! » seul, net)
  m.icon = m:CreateTexture(nil, "ARTWORK"); m.icon:SetAllPoints()
  pcall(m.icon.SetDesaturated, m.icon, true); m.icon:SetVertexColor(GREEN[1], GREEN[2], GREEN[3], 1)
  return m
end

---------------------------------------------------------------------------
-- Au-dessus des barres de nom
---------------------------------------------------------------------------
local marks = {}
ns._RepWatchMarks = marks -- (tests)
local function drawPlate(unit)
  local plate = ask(C_NamePlate and C_NamePlate.GetNamePlateForUnit, unit)
  if type(plate) ~= "table" then return end
  local list = givers()
  local npc = npcOf(ask(UnitGUID, unit))
  local m = marks[plate]
  if not (npc and list[npc]) then if m then m:Hide() end return end
  if not m then
    m = crest(plate, 26)
    -- (le jeu refuse parfois d'accrocher un cadre à une barre protégée : sans accroche, pas de blason)
    if not pcall(m.SetPoint, m, "BOTTOM", plate, "TOP", 0, 2) then m:Hide(); return end
    marks[plate] = m
  end
  m.tex = icon()
  m.icon:SetTexture(m.tex)
  m:Show()
end
local function drawPlates()
  for _, m in pairs(marks) do m:Hide() end
  if not ns.RepWatched() then return end
  for _, plate in ipairs(ask(C_NamePlate and C_NamePlate.GetNamePlates) or {}) do
    local unit = type(plate) == "table" and (plate.namePlateUnitToken or (type(plate.UnitFrame) == "table" and plate.UnitFrame.unit) or plate.unitToken)
    if type(unit) == "string" then pcall(drawPlate, unit) end
  end
end

---------------------------------------------------------------------------
-- Sur la carte du monde (calque à nous, au-dessus de la carte du jeu)
---------------------------------------------------------------------------
local layer, pins = nil, {}
ns._RepWatchPins = pins -- (tests)
local function canvas() return WorldMapFrame and WorldMapFrame.ScrollContainer and WorldMapFrame.ScrollContainer.Child end
local function pinTip(p)
  GameTooltip:SetOwner(p, "ANCHOR_RIGHT")
  GameTooltip:AddLine(p.who or "?", 1, 0.82, 0)
  local f = ns.RepWatched()
  GameTooltip:AddLine(string.format(ns.FrEn("Réputation suivie : %s", "Followed reputation: %s"), f and ns.FactionName and ns.FactionName(f) or "?"), 0.7, 0.7, 0.7)
  for i, e in ipairs(p.quests or {}) do
    if i > 6 then GameTooltip:AddLine(string.format(ns.FrEn("… et %d autres", "… and %d more"), #p.quests - 6), 0.7, 0.7, 0.7) break end
    local a, b = questLine(e)
    GameTooltip:AddDoubleLine(a, b, 1, 1, 1, 0.35, 1, 0.45)
  end
  GameTooltip:Show()
end
local function layout()
  local cv = canvas()
  if not (cv and layer) then return end
  local w, h = tonumber(cv:GetWidth()), tonumber(cv:GetHeight())
  local z = tonumber(WorldMapFrame.GetCanvasScale and WorldMapFrame:GetCanvasScale()) or 1
  if not (w and h) or z <= 0 then return end
  for _, p in ipairs(pins) do
    if p:IsShown() then
      p:SetSize(22 / z, 22 / z)
      p:ClearAllPoints(); p:SetPoint("CENTER", layer, "TOPLEFT", p.x * w, -p.y * h)
    end
  end
end
local function drawMap()
  for _, p in ipairs(pins) do p:Hide() end
  local cv = canvas()
  local shown = cv and WorldMapFrame:IsShown() and tonumber(WorldMapFrame:GetMapID())
  if not (shown and ns.RepWatched()) then if layer then layer:Hide() end return end
  if not layer then layer = CreateFrame("Frame", nil, cv); layer:SetAllPoints(cv) end
  -- (carte d'OpenMap à l'écran : les repères de toutes les zones s'y posent, au-dessus de son dessin — CarteOpenMap.lua)
  local bridge = ns.MapBridge
  local top = bridge and bridge.top()
  layer:SetFrameLevel(math.max((ns.MapPinLevel and ns.MapPinLevel() or 2017) + 2, (top or 0) + 2))
  layer:Show()
  local n, tex = 0, icon()
  for npc, quests in pairs((givers())) do
    -- (un PNJ présent dans plusieurs zones a un « ! » à chacune de ses places permises à ton camp)
    local okW, places, w = pcall(ns.RepNpcPlaces, npc)
    for _, at in ipairs(okW and type(places) == "table" and type(w) == "table" and places or {}) do
    local px, py
    if at.map == shown then px, py = at.x / 100, at.y / 100
    elseif bridge then px, py = bridge.place(at.map, at.x / 100, at.y / 100, shown) end
    if px and py then
      n = n + 1
      local p = pins[n]
      if not p then
        p = crest(layer, 22)
        p:EnableMouse(true)
        -- (survol seulement : les clics — dézoomer, glisser, poser un repère — restent à la carte)
        if p.SetMouseClickEnabled and not (InCombatLockdown and InCombatLockdown()) then pcall(p.SetMouseClickEnabled, p, false) end
        p:SetScript("OnEnter", pinTip); p:SetScript("OnLeave", function() GameTooltip:Hide() end)
        pins[n] = p
      end
      p.x, p.y, p.who, p.quests, p.npc = px, py, w.name, quests, npc
      p.tex = tex
      p.icon:SetTexture(tex)
      p:Show()
    end
    end
  end
  layout()
end
ns._RepWatchDrawMap = drawMap -- (tests)
local hooked = false
local function hookMap()
  if hooked or not (WorldMapFrame and WorldMapFrame.HookScript) then return end
  hooked = true
  if ns.MapBridge then ns.MapBridge.onChange(drawMap) end
  WorldMapFrame:HookScript("OnShow", function() pcall(drawMap) end)
  if WorldMapFrame.OnMapChanged and hooksecurefunc then hooksecurefunc(WorldMapFrame, "OnMapChanged", function() pcall(drawMap) end) end
  if WorldMapFrame.OnCanvasScaleChanged and hooksecurefunc then hooksecurefunc(WorldMapFrame, "OnCanvasScaleChanged", function() pcall(layout) end) end
end

---------------------------------------------------------------------------
-- Dans l'infobulle du donneur
---------------------------------------------------------------------------
local function unitTip(tip, data)
  local f = ns.RepWatched()
  if not f or tip ~= GameTooltip then return end
  local quests = givers()[npcOf(type(data) == "table" and data.guid or nil) or 0]
  if not quests then return end
  tip:AddLine(string.format(ns.FrEn("Réputation suivie : %s", "Followed reputation: %s"), ns.FactionName and ns.FactionName(f) or "?"), 1, 0.82, 0.2)
  for i, e in ipairs(quests) do
    if i > 4 then tip:AddLine(string.format(ns.FrEn("… et %d autres", "… and %d more"), #quests - 4), 0.7, 0.7, 0.7) break end
    local a, b = questLine(e)
    tip:AddDoubleLine(a, b, 1, 1, 1, 0.35, 1, 0.45)
  end
  if tip.Show then tip:Show() end
end
ns._RepWatchTip = unitTip -- (tests)
local tipHooked = false
local function hookTip()
  if tipHooked then return end
  if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType and Enum.TooltipDataType.Unit then
    tipHooked = true
    TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Unit, function(tip, data)
      local ok, err = pcall(unitTip, tip, data)
      if not ok and ns.LogError then pcall(ns.LogError, ns, err) end
    end)
  end
end

---------------------------------------------------------------------------
-- Allumer, éteindre, tenir à jour
---------------------------------------------------------------------------
local frame, pending
local EVENTS = { "NAME_PLATE_UNIT_ADDED", "NAME_PLATE_UNIT_REMOVED", "QUEST_ACCEPTED", "QUEST_TURNED_IN", "QUEST_REMOVED", "PLAYER_LEVEL_UP",
  "BAG_UPDATE_DELAYED" } -- (sacs : un apport n'est proposé que si tu as l'objet)
local function redraw()
  cache = nil
  pcall(drawPlates); pcall(drawMap)
end
local function listen(on)
  if on and not frame then
    frame = CreateFrame("Frame")
    frame:SetScript("OnEvent", function(_, event, unit)
      if event == "NAME_PLATE_UNIT_ADDED" then if type(unit) == "string" then pcall(drawPlate, unit) end
      elseif event == "NAME_PLATE_UNIT_REMOVED" then
        local plate = type(unit) == "string" and ask(C_NamePlate and C_NamePlate.GetNamePlateForUnit, unit)
        if plate and marks[plate] then marks[plate]:Hide() end
      elseif not pending then
        -- (plusieurs quêtes rendues d'un coup : une seule relecture, un instant après que le jeu a tout noté)
        pending = true
        if C_Timer and C_Timer.After then C_Timer.After(0.5, function() pending = false; redraw() end) else pending = false; redraw() end
      end
    end)
  end
  if not frame then return end
  for _, e in ipairs(EVENTS) do if on then pcall(frame.RegisterEvent, frame, e) else pcall(frame.UnregisterEvent, frame, e) end end
end
-- Un clic sur la ligne de la faction : la suivre (une seule à la fois), ou ne plus la suivre. Rend la faction suivie
-- (nil : plus aucune) et le nombre de donneurs marqués.
function ns.RepWatch(faction)
  local s = store()
  faction = tonumber(faction)
  if not (s and ns.charKey and faction) then return nil, 0 end
  if tonumber(s[ns.charKey]) == faction then s[ns.charKey] = nil else s[ns.charKey] = faction end
  local now = ns.RepWatched()
  listen(now ~= nil)
  if now then hookMap(); hookTip() end
  redraw()
  if ns.Goals and ns.Goals.sync then pcall(ns.Goals.sync) end -- (la réputation suivie est aussi un objectif à l'écran)
  return now, now and select(2, givers()) or 0
end
-- À la connexion : reprendre la réputation suivie la dernière fois
local start = CreateFrame("Frame")
start:RegisterEvent("PLAYER_ENTERING_WORLD")
start:SetScript("OnEvent", function()
  if not ns.RepWatched() then return end
  listen(true); hookMap(); hookTip()
  redraw()
end)
