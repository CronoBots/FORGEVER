local ADDON, ns = ...

-- FORGEVER — Trajet à plusieurs arrêts (30/12/2026 : « fais tout cela, mais vraiment pro »).
-- Jusqu'ici la flèche ne tenait qu'un seul repère : celui du jeu. Ici, une liste d'arrêts par personnage :
--   · le premier arrêt EST le repère du jeu (rien à régler deux fois : la flèche, la carte et le jeu disent pareil) ;
--   · Maj + clic sur un bouton « M'y emmener » ajoute un arrêt au bout, au lieu de remplacer la destination ;
--   · arrivé à un arrêt, la flèche passe au suivant ;
--   · sur la carte du monde, les arrêts sont numérotés (clic : y aller maintenant ; clic droit : retirer), et une petite
--     barre en bas offre « Ordre le plus court », « Arrêt suivant » et « Effacer » ;
--   · clic droit sur la flèche : le trajet se met en pause, les arrêts restent (« Reprendre » sur la carte).
-- Avec un seul repère, rien ne change par rapport à avant : la barre et les numéros n'apparaissent qu'à partir de deux.
--   ns.Stops.add / first / remove / next / clear / shortest / resume / list / count / paused

local S = {}
ns.Stops = S
local MEDIA = "Interface\\AddOns\\" .. ADDON .. "\\Media\\"
local MOST = 12 -- arrêts au plus

ns.ConfortDefine("carte", "Flèche vers ta destination", {
  { key = "arrowStops", parent = "arrow", label = "Trajet à plusieurs arrêts",
    desc = "Garde Maj enfoncé en cliquant sur « M'y emmener » pour ajouter un arrêt. Tes arrêts sont numérotés sur la carte, et la flèche passe au suivant quand tu arrives.", def = true },
}, 45)

local function num(v) return ns.isNum(v) and v or nil end
local function ask(f, ...)
  if type(f) ~= "function" then return nil end
  local ok, a, b, c, d = pcall(f, ...)
  if ok then return a, b, c, d end
end
local function on() return ns:ConfortOn("arrow") and ns:ConfortOn("arrowStops") end
local function state()
  local c = ns.ConfortChar()
  if type(c.stops) ~= "table" or type(c.stops.list) ~= "table" then c.stops = { list = {} } end
  return c.stops
end
local function list() return state().list end
local function same(s, map, x, y) return s.map == map and math.abs(s.x - x) < 0.3 and math.abs(s.y - y) < 0.3 end
local function nameOf(s) return ns.isStr(s.label) and s.label ~= "" and s.label or ns.FrEn("Ton repère", "Your pin") end
-- Le repère du jeu : carte, x, y (0 à 100), ou rien
local function gameWay()
  local p = ask(C_Map and C_Map.GetUserWaypoint)
  local at = type(p) == "table" and p.position
  if type(at) == "table" and num(p.uiMapID) and num(at.x) and num(at.y) then return p.uiMapID, at.x * 100, at.y * 100 end
end

local changed -- (redessine la carte et la barre)
local applying = false
-- Le premier arrêt devient le repère du jeu
local function apply()
  local s = list()[1]
  if not s then return end
  applying = true
  local ok, err = pcall(ns.GoTo, s.map, s.x, s.y, nameOf(s), false, true)
  applying = false
  if not ok and ns.LogError then pcall(ns.LogError, ns, err) end
end
local function clearWay()
  applying = true
  ask(C_Map and C_Map.ClearUserWaypoint)
  applying = false
end
local function done() if changed then changed() end if ns._Fleche then ns._Fleche.refresh(true) end end

function S.list() return list() end
function S.count() return on() and #list() or 0 end
function S.paused() return state().paused == true and #list() >= 2 end
-- Ajoute un arrêt au bout (x, y de 0 à 100). Rend son rang, ou nil (liste pleine, coupé) ; le même lieu ne s'ajoute pas deux fois.
function S.add(map, x, y, label)
  map, x, y = tonumber(map), tonumber(x), tonumber(y)
  if not (on() and map and x and y) then return nil end
  local L = list()
  for i, s in ipairs(L) do if same(s, map, x, y) then return i, true end end
  if #L >= MOST then return nil end
  L[#L + 1] = { map = map, x = x, y = y, label = ns.isStr(label) and label ~= "" and label or nil }
  if #L == 1 or state().paused then state().paused = nil; apply() end
  done()
  return #L
end
-- Y aller maintenant : cet arrêt passe en tête, les autres restent derrière dans leur ordre
function S.first(i)
  local L = list()
  if not (on() and L[i]) then return false end
  table.insert(L, 1, table.remove(L, i))
  state().paused = nil
  apply(); done()
  return true
end
function S.remove(i)
  local L = list()
  if not L[i] then return false end
  table.remove(L, i)
  local was = state().paused
  if i == 1 and not was then if L[1] then apply() else clearWay() end end
  if #L < 2 then
    state().paused = nil
    -- (en pause, il ne reste qu'un arrêt : la pause n'a plus de sens, son repère est reposé — sinon l'arrêt restait
    -- dans la liste sans repère, et le suivant ajouté passait pour le deuxième d'un trajet invisible)
    if was and L[1] then apply() end
  end
  done()
  return true
end
-- L'arrêt en cours est fait (ou tu le sautes) : au suivant
function S.next()
  local L = list()
  if #L < 2 then return false end
  table.remove(L, 1)
  state().paused = nil
  apply(); done()
  return true
end
function S.clear()
  local had = #list() > 0
  local paused = state().paused
  state().list, state().paused = {}, nil
  if had and not paused then clearWay() end
  done()
end
function S.resume()
  if not S.paused() then return false end
  state().paused = nil
  apply(); done()
  return true
end

-- Ordre le plus court depuis là où tu es : au plus proche d'abord, puis les croisements défaits (les arrêts d'un autre
-- continent restent à la fin, dans leur ordre). Rend vrai si l'ordre a changé.
local function far(a, b) return math.sqrt((a.n - b.n) ^ 2 + (a.w - b.w) ^ 2) end
function S.order(here, pts)
  local out, left = {}, {}
  for _, p in ipairs(pts) do left[#left + 1] = p end
  local at = here
  while #left > 0 do
    local best, bd
    for i, p in ipairs(left) do local d = far(at, p); if not bd or d < bd then best, bd = i, d end end
    at = table.remove(left, best)
    out[#out + 1] = at
  end
  -- Défaire les croisements : retourner un morceau quand ça raccourcit
  local function at0(i) return i == 0 and here or out[i] end
  local better, turns = true, 0
  while better and turns < 20 do
    better, turns = false, turns + 1
    for i = 1, #out - 1 do
      for j = i + 1, #out do
        local before = far(at0(i - 1), out[i]) + (out[j + 1] and far(out[j], out[j + 1]) or 0)
        local after = far(at0(i - 1), out[j]) + (out[j + 1] and far(out[i], out[j + 1]) or 0)
        if after < before - 0.01 then
          local a, b = i, j
          while a < b do out[a], out[b] = out[b], out[a]; a, b = a + 1, b - 1 end
          better = true
        end
      end
    end
  end
  return out
end
function S.shortest()
  local L = list()
  if not on() or #L < 2 or not ns._Fleche then return false end
  local n, w, _, c = ask(UnitPosition, "player")
  if not (num(n) and num(w) and num(c)) then return false end
  local near, rest = {}, {}
  for _, s in ipairs(L) do
    local sc, sn, sw = ns._Fleche.world(s.map, s.x / 100, s.y / 100)
    if sc == c then near[#near + 1] = { n = sn, w = sw, s = s } else rest[#rest + 1] = s end
  end
  local sorted = S.order({ n = n, w = w }, near)
  local out = {}
  for _, p in ipairs(sorted) do out[#out + 1] = p.s end
  for _, s in ipairs(rest) do out[#out + 1] = s end
  local moved = false
  for i, s in ipairs(out) do if L[i] ~= s then moved = true end end
  state().list, state().paused = out, nil
  apply(); done()
  return moved
end

-- Le repère du jeu a changé sans nous (clic sur la carte, « M'y emmener », clic droit sur la flèche) : la liste suit
local function sync()
  if applying or not on() then return end
  local L, st = list(), state()
  local map, x, y = gameWay()
  if not map then
    if #L >= 2 then st.paused = true else L[1] = nil; st.paused = nil end
  elseif L[1] and same(L[1], map, x, y) then st.paused = nil
  else
    local g = ns.GoLabel
    local label = g and g.map == map and math.abs(g.x - x) < 0.3 and math.abs(g.y - y) < 0.3 and g.label or nil
    local new = { map = map, x = x, y = y, label = label }
    if #L >= 2 then
      -- Une nouvelle destination pendant un trajet : elle passe devant, les arrêts restent derrière
      for i = #L, 1, -1 do if same(L[i], map, x, y) then table.remove(L, i) end end
      table.insert(L, 1, new)
      while #L > MOST do table.remove(L) end
    else L[1] = new end
    st.paused = nil
  end
  if changed then changed() end
end
-- La flèche dit « Tu y es » : s'il reste des arrêts, au suivant (le son d'arrivée vient de la flèche)
function S.arrived()
  if not on() or S.paused() or #list() < 2 then return false end
  local map, x, y = gameWay()
  if not (map and same(list()[1], map, x, y)) then return false end
  return S.next()
end
-- Maj + clic sur « M'y emmener » (ns.GoTo) : un arrêt de plus, la destination en cours ne change pas
function S.catch(map, x, y, label)
  if not on() or not (IsShiftKeyDown and IsShiftKeyDown()) then return false end
  local L = list()
  -- (le repère posé avant d'allumer le réglage compte comme premier arrêt)
  if #L == 0 then
    local m, wx, wy = gameWay()
    if m then L[1] = { map = m, x = wx, y = wy } end
  end
  local i, known = S.add(map, x, y, label)
  if not i then ns.Notice(ns.FrEn("Ton trajet est plein : " .. MOST .. " arrêts au plus.", "Your route is full: " .. MOST .. " stops at most."))
  elseif known then ns.Notice(ns.FrEn("Cet arrêt est déjà dans ton trajet.", "This stop is already in your route."))
  elseif i > 1 then ns.Notice(ns.FrEn("Arrêt " .. i .. " ajouté à ton trajet.", "Stop " .. i .. " added to your route.")) end
  return true
end
-- Infobulle de la flèche : les arrêts suivants
function S.tip(T)
  local L = list()
  if not on() or #L < 2 or S.paused() then return end
  T:AddLine(ns.FrEn("Ensuite", "Then"), 1, 0.82, 0)
  for i = 2, #L do T:AddLine(i .. ". " .. (ns.Tr and ns.Tr(nameOf(L[i])) or nameOf(L[i])), 0.85, 0.87, 0.92) end
end

---------------------------------------------------------------------------
-- Sur la carte du monde : les arrêts numérotés, et la barre du trajet
---------------------------------------------------------------------------
local layer, pins, bar = nil, {}, nil
local function canvas() return WorldMapFrame and WorldMapFrame.ScrollContainer and WorldMapFrame.ScrollContainer.Child end
local function gameText(parent, size)
  local t = parent:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  pcall(t.SetFont, t, STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF", size, "")
  return t
end
local function pin(i)
  local p = pins[i]
  if p then return p end
  p = CreateFrame("Button", nil, layer)
  p.ring = p:CreateTexture(nil, "BORDER"); p.ring:SetTexture(MEDIA .. "circle"); p.ring:SetAllPoints()
  p.fill = p:CreateTexture(nil, "ARTWORK"); p.fill:SetTexture(MEDIA .. "circle"); p.fill:SetPoint("CENTER")
  p.fill:SetVertexColor(0.05, 0.08, 0.17, 1) -- (bleu nuit du thème)
  p.t = p:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall"); p.t:SetPoint("CENTER", 0, 0)
  p:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  p:SetScript("OnClick", function(self, button)
    if button == "RightButton" then S.remove(self.i) else S.first(self.i) end
    GameTooltip:Hide()
  end)
  p:SetScript("OnEnter", function(self)
    local s = list()[self.i]
    if not s then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:AddLine(ns.FrEn("Arrêt ", "Stop ") .. self.i .. " · " .. (ns.Tr and ns.Tr(nameOf(s)) or nameOf(s)), 1, 0.82, 0)
    if self.i > 1 or S.paused() then ns.TrAdd(GameTooltip, "Clic : y aller maintenant", 0.7, 0.72, 0.78) end
    ns.TrAdd(GameTooltip, "Clic droit : retirer cet arrêt", 0.7, 0.72, 0.78)
    GameTooltip:Show()
  end)
  p:SetScript("OnLeave", function() GameTooltip:Hide() end)
  pins[i] = p
  return p
end
local function link(parent, label, run)
  local b = CreateFrame("Button", nil, parent)
  b.t = gameText(b, 12); b.t:SetPoint("CENTER"); b.t:SetTextColor(1, 0.82, 0)
  b.label = label
  b:SetScript("OnEnter", function(self) self.t:SetTextColor(1, 1, 1) end)
  b:SetScript("OnLeave", function(self) self.t:SetTextColor(1, 0.82, 0) end)
  b:SetScript("OnClick", function() run(); if PlaySound and SOUNDKIT and SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON then pcall(PlaySound, SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON) end end)
  return b
end
local function buildBar()
  local parent = WorldMapFrame.ScrollContainer
  local ok, f = pcall(CreateFrame, "Frame", "FORGEVERTrajet", parent, "TooltipBackdropTemplate")
  if not ok or not f then f = CreateFrame("Frame", "FORGEVERTrajet", parent) end
  f:SetFrameStrata("HIGH"); f:SetFrameLevel(510)
  f:SetPoint("BOTTOM", parent, "BOTTOM", 0, 10)
  f:EnableMouse(true) -- (un clic dans la barre ne déplace pas la carte dessous)
  if ns.Theme and ns.Theme.hud then ns.Theme.hud(f) end
  f.title = gameText(f, 13); f.title:SetPoint("LEFT", 12, 0); f.title:SetTextColor(1, 1, 1)
  f.links = {
    resume = link(f, "Reprendre", function() S.resume() end),
    short = link(f, "Ordre le plus court", function()
      if not S.shortest() then ns.Notice(ns.FrEn("Tes arrêts sont déjà dans l'ordre le plus court.", "Your stops are already in the shortest order.")) end
    end),
    next = link(f, "Arrêt suivant", function() S.next() end),
    clear = link(f, "Effacer", function() S.clear() end),
  }
  return f
end
local function drawBar(n)
  local show = n >= 2 and WorldMapFrame and WorldMapFrame.ScrollContainer and WorldMapFrame:IsShown()
  if not show then if bar then bar:Hide() end return end
  bar = bar or buildBar()
  local paused = S.paused()
  ns.SetShownText(bar.title, paused and ns.FrEn("Trajet en pause · " .. n .. " arrêts", "Route paused · " .. n .. " stops") or ns.FrEn("Trajet · " .. n .. " arrêts", "Route · " .. n .. " stops"))
  local x = 12 + (num(bar.title:GetStringWidth()) or 120) + 18
  local order = paused and { "resume", "clear" } or { "short", "next", "clear" }
  for _, b in pairs(bar.links) do b:Hide() end
  bar.shown = {}
  for _, key in ipairs(order) do
    local b = bar.links[key]
    ns.SetShownText(b.t, b.label)
    local w = (num(b.t:GetStringWidth()) or 90) + 10
    b:SetSize(w, 22); b:ClearAllPoints(); b:SetPoint("LEFT", bar, "LEFT", x, 0); b:Show()
    bar.shown[#bar.shown + 1] = key
    x = x + w + 12
  end
  bar:SetSize(x, 30)
  bar:Show()
end
local function draw()
  local n = S.count()
  drawBar(n)
  local used = 0
  local cv = canvas()
  if layer and cv and n >= 2 and WorldMapFrame:IsShown() and ns.PathPlace then
    local shown = num(ask(WorldMapFrame.GetMapID, WorldMapFrame))
    local W, H = num(cv:GetWidth()), num(cv:GetHeight())
    local z = num(ask(WorldMapFrame.GetCanvasScale, WorldMapFrame))
    z = z and z > 0 and z or 1
    layer:SetFrameLevel((ns.MapPinLevel and ns.MapPinLevel() or 2017) + 4)
    local a = ns.Theme and ns.Theme.accent() or { 1, 0.82, 0 }
    local paused = S.paused()
    for i, s in ipairs(list()) do
      local x, y = nil, nil
      if shown and W and H then x, y = ns.PathPlace(s.map, s.x / 100, s.y / 100, shown) end
      if x and x >= 0 and x <= 1 and y >= 0 and y <= 1 then
        used = used + 1
        local p = pin(used)
        p.i = i
        local size = 20 / z
        p:SetSize(size, size); p.fill:SetSize(size * 0.78, size * 0.78)
        pcall(p.t.SetFont, p.t, STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF", 11 / z, "OUTLINE")
        p.t:SetText(i)
        -- (l'arrêt en cours en clair ; les suivants, et tout le trajet en pause, plus sobres)
        local live = i == 1 and not paused
        p.ring:SetVertexColor(a[1], a[2], a[3], live and 1 or 0.75)
        p.t:SetTextColor(live and 1 or a[1], live and 1 or a[2], live and 1 or a[3])
        p:ClearAllPoints(); p:SetPoint("CENTER", layer, "TOPLEFT", x * W, -y * H)
        p.x, p.y = x, y -- (tests)
        p:Show()
      end
    end
  end
  for i = used + 1, #pins do pins[i]:Hide() end
end
function changed()
  local ok, err = pcall(draw)
  if not ok and ns.LogError then pcall(ns.LogError, ns, err) end
  if ns._FlecheChemin then ns._FlecheChemin.draw() end
end
-- La carte a bougé (zoom, autre carte) : seuls les arrêts sont replacés — le chemin a ses propres accroches
-- (FlecheChemin.lua) ; l'appeler ici aussi le dessinait deux fois à chaque image d'un zoom
local function mapMoved()
  local ok, err = pcall(draw)
  if not ok and ns.LogError then pcall(ns.LogError, ns, err) end
end
local hooked = false
local function hook()
  if hooked or not (WorldMapFrame and canvas()) then return end
  hooked = true
  layer = CreateFrame("Frame", nil, canvas())
  layer:SetAllPoints(canvas())
  WorldMapFrame:HookScript("OnShow", mapMoved)
  if hooksecurefunc then
    if WorldMapFrame.OnMapChanged then hooksecurefunc(WorldMapFrame, "OnMapChanged", mapMoved) end
    if WorldMapFrame.OnCanvasScaleChanged then hooksecurefunc(WorldMapFrame, "OnCanvasScaleChanged", mapMoved) end
  end
  if ns.MapBridge then
    ns.MapBridge.onChange(mapMoved)
    ns.MapBridge.onView(function() if WorldMapFrame:IsShown() and S.count() >= 2 then mapMoved() end end)
  end
end
local function setup()
  if on() then pcall(hook)
  else state().list, state().paused = {}, nil end -- (coupé : pas de trajet gardé dans le dos du joueur)
  changed()
end
ns.ConfortEvent("arrowStops", { "USER_WAYPOINT_UPDATED", "PLAYER_ENTERING_WORLD" }, function(event)
  if event == "PLAYER_ENTERING_WORLD" then
    setup()
    -- Retour en jeu avec un trajet en cours et plus de repère : il reprend où il en était
    if on() and #list() >= 2 and not state().paused and not gameWay() then apply() end
  else sync() end
end)
ns.ConfortWhen({ "arrow", "arrowStops" }, setup)

S._sync, S._draw = sync, function() draw() end -- (tests)
S._pins = pins
S._bar = function() return bar end
