-- FORGEVER — la traque des bêtes : celles que tu suis (page Familiers) et, au choix, toutes les rares. Points lumineux sur la
-- carte du monde là où elles apparaissent, dernière fois vue (heure, lieu, vivante ou morte), retour possible après une mort,
-- et une petite carte quand l'une d'elles est près de toi. Rien d'automatique : l'addon regarde ce que le jeu te montre déjà
-- (barres de nom, cible, souris, marques de la minicarte). Layers : chaque copie de la zone a sa propre bête et son propre
-- délai ; le numéro du layer est dans l'identifiant des créatures, les morts sont donc notées layer par layer. Délais : cMaNGOS classic-db (BetesData.lua), valeurs de Classic.
local ADDON, ns = "FORGEVER", FORGEVER_NS -- (module Familiers : la table partagée de FORGEVER, Data.lua)

local function num(v) return ns.isNum(v) and v or nil end
local function str(v) return ns.isStr(v) and v ~= "" and v or nil end
local function clock() return GetServerTime and num(GetServerTime()) or time() end

---------------------------------------------------------------------------
-- Ce qui est suivi, et ce qui a été vu (par royaume)
---------------------------------------------------------------------------
local refresh -- (écouter ou non, points de la carte)
function ns.PetFollows()
  if not ns.db then return {} end
  ns.db.petFav = type(ns.db.petFav) == "table" and ns.db.petFav or {}
  return ns.db.petFav
end
function ns.PetFollow(id, on) ns.PetFollows()[id] = on and true or nil; refresh() end
local function seenStore()
  local r = str(GetRealmName and GetRealmName()) or "?"
  ns.db.petSeen = type(ns.db.petSeen) == "table" and ns.db.petSeen or {}
  ns.db.petSeen[r] = type(ns.db.petSeen[r]) == "table" and ns.db.petSeen[r] or {}
  return ns.db.petSeen[r]
end
function ns.PetSeen(id) return ns.db and seenStore()[id] or nil end
local function wanted(b) return b ~= nil and (ns.PetFollows()[b.id] == true or (b.rare and ns:ConfortOn("petTrack"))) end

---------------------------------------------------------------------------
-- Textes : délai, dernière fois vue, retour possible
---------------------------------------------------------------------------
local function span(s)
  if s < 5400 then return string.format("%d min", math.max(1, math.floor(s / 60 + 0.5))) end
  if s < 172800 then return string.format("%d h", math.floor(s / 3600 + 0.5)) end
  return string.format(ns.FrEn("%d j", "%d d"), math.floor(s / 86400 + 0.5))
end
ns._PetSpan = span -- (tests)
-- « 8 h à 12 h » ; nil sans délai connu
function ns.PetRespawnText(b)
  if not b.back then return nil end
  if b.back[1] == b.back[2] then return span(b.back[1]) end
  return span(b.back[1]) .. ns.FrEn(" à ", " to ") .. span(b.back[2])
end
local function day(t)
  local a, b = date("%d/%m", t), date("%d/%m", clock())
  return (a ~= b and a .. " " or "") .. date("%H:%M", t)
end
function ns.PetSeenText(s)
  local ago = clock() - s.t
  return (s.dead and ns.Tr("morte") or ns.Tr("vivante")) .. ", " .. (ago < 60 and ns.Tr("à l'instant") or string.format(ns.FrEn("il y a %s", "%s ago"), span(ago)))
end
-- Le layer où tu es, comparé à ceux où tu l'as cherchée : ce que ça change pour toi. Rend le texte et s'il est bon signe
function ns.PetLayerText(b, s)
  local lay = ns.PetLayerNow()
  if not (lay and s and s.l and next(s.l)) then return nil end
  local e = s.l[lay]
  if not e then return ns.Tr("autre layer : elle peut y être"), true end
  if e.dead then return ns.Tr("morte sur ton layer"), false end
  return ns.Tr("vue vivante sur ton layer"), true
end
-- Morte à une heure connue : la fourchette de son retour (nil si elle a été revue vivante, ou sans délai connu)
function ns.PetReturnText(b, s)
  -- (chaque layer a son délai : celui de ton layer s'il est connu, sinon le dernier vu ; layer pas encore vu : rien à attendre)
  local lay = ns.PetLayerNow()
  if lay and s and s.l and next(s.l) then s = s.l[lay] end
  if not (s and s.dead and b.back) then return nil end
  local from, to, now = s.dead + b.back[1], s.dead + b.back[2], clock()
  if now >= to then return ns.Tr("elle devrait être revenue") end
  if now >= from then return string.format(ns.FrEn("possible maintenant, au plus tard %s", "possible now, at the latest %s"), day(to)) end
  return string.format(ns.FrEn("entre %s et %s", "between %s and %s"), day(from), day(to))
end

---------------------------------------------------------------------------
-- Vue ou morte
---------------------------------------------------------------------------
local drawDots
local told = {}
-- Numéro de la bête et du layer (Creature-0-serveur-instance-layer-numéro-apparition)
local function npcOf(guid)
  guid = str(guid)
  if not guid then return nil end
  local layer, id = guid:match("^Creature%-%d+%-%d+%-%d+%-(%d+)%-(%d+)%-%x+$")
  return tonumber(id), layer
end
local here = {} -- { layer, map } : le layer où tu es, lu sur la dernière créature vue
local function layerNow()
  if not here.layer then return nil end
  local ok, map = pcall(C_Map and C_Map.GetBestMapForUnit or function() end, "player")
  return ok and map == here.map and here.layer or nil
end
local function myPlace()
  local ok, map = pcall(C_Map and C_Map.GetBestMapForUnit or function() end, "player")
  map = ok and num(map)
  if not map then return nil end
  local ok2, p = pcall(C_Map.GetPlayerMapPosition or function() end, map, "player")
  if not (ok2 and type(p) == "table") then return map end
  local x, y = p.x, p.y
  if p.GetXY then x, y = p:GetXY() end
  if num(x) and num(y) and x > 0 then return map, x * 100, y * 100 end
  return map
end
ns.PetLayerNow = layerNow
local KEEP = 3 * 86400 -- (un layer pas revu depuis trois jours est oublié : ses numéros changent)
local function mark(b, dead, lay, map, x, y)
  local store, t = seenStore(), clock()
  local s = store[b.id] or {}
  store[b.id] = s
  if not map then map, x, y = myPlace() end
  -- (déjà notée morte : l'heure de la première fois est la plus proche de sa vraie mort)
  s.dead = dead and (s.dead or t) or nil
  s.t = t
  if lay then
    s.l = type(s.l) == "table" and s.l or {}
    for k, e in pairs(s.l) do if t - e.t > KEEP then s.l[k] = nil end end
    local e = s.l[lay] or {}
    s.l[lay] = e
    e.dead = dead and (e.dead or t) or nil
    e.t = t
    s.dead = e.dead
  end
  if map then s.map = map; s.x = x and math.floor(x * 10 + 0.5) / 10 or nil; s.y = y and math.floor(y * 10 + 0.5) / 10 or nil end
  drawDots()
end
local function announce(b, dead, name, lay)
  local k = b.id .. ":" .. (lay or "") -- (autre layer, autre bête : prévenu à nouveau)
  if dead or not ns._PetShowCard or (told[k] and clock() - told[k] < 900) then return end
  told[k] = clock()
  local lvl = num(UnitLevel and UnitLevel("player")) or 60
  local bits = { string.format(ns.FrEn("Niveau %s", "Level %s"), b.hi > b.lo and b.lo .. "-" .. b.hi or b.lo) }
  if b.lo > lvl then bits[1] = "|cffff7359" .. string.format(ns.FrEn("Niveau %d : trop haut pour toi", "Level %d: too high for you"), b.lo) .. "|r" end
  if b.speed > 0 then bits[#bits + 1] = string.format(ns.FrEn("attaque %.1f s", "attacks every %.1f s"), b.speed) end
  ns._PetShowCard(string.format(ns.FrEn("%s est près de toi", "%s is near you"), name), table.concat(bits, " · "), "Interface\\Icons\\" .. b.f[2], name, nil, nil)
end
local function look(unit)
  local id, lay = npcOf(ns.SafeGUID(unit))
  if lay and lay ~= here.layer or not here.map then
    local ok, map = pcall(C_Map and C_Map.GetBestMapForUnit or function() end, "player")
    here.layer, here.map = lay, ok and num(map) or nil
  end
  local b = id and ns.PetBeast(id)
  if not wanted(b) then return end
  local dead = UnitIsDead and UnitIsDead(unit) == true or false
  -- (apprivoisée par un joueur : ce n'est plus elle)
  if UnitPlayerControlled then local ok, mine = pcall(UnitPlayerControlled, unit); if ok and mine == true then return end end
  mark(b, dead, lay)
  announce(b, dead, str((UnitName(unit))) or ns.PetNpcName and ns.PetNpcName(b.id, b.en) or b.en, lay)
end
ns._PetTrackLook = look -- (tests)
local function died(guid)
  local id, lay = npcOf(guid)
  local b = id and ns.PetBeast(id)
  if wanted(b) then mark(b, true, lay) end
end
local function vignettes()
  local V = C_VignetteInfo
  if not (V and V.GetVignettes and V.GetVignetteInfo) then return end
  local ok, list = pcall(V.GetVignettes)
  for _, g in ipairs(ok and type(list) == "table" and list or {}) do
    local ok2, v = pcall(V.GetVignetteInfo, g)
    local id, lay
    if ok2 and type(v) == "table" then id, lay = npcOf(v.objectGUID) end
    local b = id and ns.PetBeast(id)
    local k = id and "v:" .. id .. ":" .. (lay or "")
    if wanted(b) and not (told[k] and clock() - told[k] < 30) then
      told[k] = clock()
      local map = myPlace()
      local x, y
      if map and V.GetVignettePosition then
        local ok3, p = pcall(V.GetVignettePosition, g, map)
        if ok3 and type(p) == "table" then
          x, y = p.x, p.y
          if p.GetXY then x, y = p:GetXY() end
          x, y = num(x) and x * 100, num(y) and y * 100
        end
      end
      local dead = v.isDead == true
      if x and y then mark(b, dead, lay, map, x, y) else mark(b, dead, lay) end
      announce(b, dead, str(v.name) or b.en, lay)
    end
  end
end

---------------------------------------------------------------------------
-- Points lumineux sur la carte du monde
---------------------------------------------------------------------------
local layer, dots, hooked = nil, {}, false
local function canvas() return WorldMapFrame and WorldMapFrame.ScrollContainer and WorldMapFrame.ScrollContainer.Child end
local function dotTip(self)
  local b = self.beast
  if not b then return end
  local s = ns.PetSeen(b.id)
  GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
  GameTooltip:AddLine((ns.PetNpcName and ns.PetNpcName(b.id, b.en)) or b.en, 1, 0.82, 0)
  GameTooltip:AddLine(string.format(ns.FrEn("Niveau %s", "Level %s"), b.hi > b.lo and b.lo .. "-" .. b.hi or b.lo) .. (b.speed > 0 and " · " .. string.format(ns.FrEn("attaque %.1f s", "attacks every %.1f s"), b.speed) or ""), 1, 1, 1)
  local back = ns.PetRespawnText(b)
  if back then GameTooltip:AddLine(ns.FrEn("Réapparition : ", "Respawn: ") .. back, 0.75, 0.75, 0.8) end
  if s then GameTooltip:AddLine(ns.FrEn("Vue par toi : ", "Seen by you: ") .. ns.PetSeenText(s), 0.4, 1, 0.5) end
  local lay, good = ns.PetLayerText(b, s)
  if lay then GameTooltip:AddLine("Layer : " .. lay, good and 0.4 or 1, good and 1 or 0.6, 0.5) end
  local ret = ns.PetReturnText(b, s)
  if ret then GameTooltip:AddLine(ns.FrEn("Retour : ", "Return: ") .. ret, 1, 0.82, 0.3) end
  GameTooltip:Show()
end
local function dot(i)
  local d = dots[i]
  if d then return d end
  d = CreateFrame("Frame", nil, layer)
  d.halo = d:CreateTexture(nil, "ARTWORK"); d.halo:SetTexture("Interface\\AddOns\\FORGEVER\\Media\\circle"); d.halo:SetAllPoints()
  d.core = d:CreateTexture(nil, "OVERLAY"); d.core:SetTexture("Interface\\AddOns\\FORGEVER\\Media\\circle"); d.core:SetPoint("CENTER")
  pcall(d.halo.SetBlendMode, d.halo, "ADD")
  -- Le halo respire doucement
  if d.halo.CreateAnimationGroup then
    local g = d.halo:CreateAnimationGroup()
    local a = g and g.CreateAnimation and g:CreateAnimation("Alpha")
    if a then a:SetFromAlpha(0.65); a:SetToAlpha(0.15); a:SetDuration(1.1); g:SetLooping("BOUNCE"); g:Play() end
  end
  d:EnableMouse(true)
  -- (la carte garde ses clics : le point ne prend que le survol)
  if d.SetMouseClickEnabled and not (InCombatLockdown and InCombatLockdown()) then pcall(d.SetMouseClickEnabled, d, false) end
  d:SetScript("OnEnter", dotTip); d:SetScript("OnLeave", function() GameTooltip:Hide() end)
  dots[i] = d
  return d
end
-- Bêtes à montrer sur cette carte : celles que tu suis, et toutes les rares si tu l'as choisi
function ns.PetDotsOn(map)
  local out, all = {}, ns:ConfortOn("petDots")
  for _, b in ipairs(ns.PetBeasts()) do
    if ns.PetFollows()[b.id] or (all and b.rare) then
      for _, p in ipairs(b.places) do if p.map == map and #p.pts > 0 then out[#out + 1] = { b = b, pts = p.pts, mine = ns.PetFollows()[b.id] == true } end end
    end
  end
  return out
end
local function anyDot() return ns.db and ns:IsHunter() and (ns:ConfortOn("petDots") or next(ns.PetFollows()) ~= nil) end
function drawDots()
  for _, d in ipairs(dots) do d:Hide() end
  local c = canvas()
  if not (layer and c and WorldMapFrame:IsShown() and anyDot()) then return end
  local map = WorldMapFrame.GetMapID and num(WorldMapFrame:GetMapID())
  local w, h = c:GetWidth(), c:GetHeight()
  local z = WorldMapFrame.GetCanvasScale and num(WorldMapFrame:GetCanvasScale()) or 1
  if not (map and num(w) and num(h) and w > 0) then return end
  z = z > 0 and z or 1
  local n = 0
  local function put(b, x, y, col, size)
    n = n + 1
    local d = dot(n)
    d.beast = b
    d:SetSize(size / z, size / z); d.core:SetSize(size * 0.42 / z, size * 0.42 / z)
    d.halo:SetVertexColor(col[1], col[2], col[3], 0.6); d.core:SetVertexColor(col[1], col[2], col[3], 1)
    d:ClearAllPoints(); d:SetPoint("CENTER", layer, "TOPLEFT", x / 100 * w, -y / 100 * h)
    d:Show()
  end
  for _, e in ipairs(ns.PetDotsOn(map)) do
    for _, p in ipairs(e.pts) do put(e.b, p[1], p[2], e.mine and { 1, 0.82, 0.2 } or { 0.45, 0.72, 1 }, e.mine and 24 or 18) end
    -- Là où tu l'as vue en dernier : plus grand, en vert (en rouge si elle y est morte)
    local s = ns.PetSeen(e.b.id)
    if s and s.map == map and s.x and s.y then put(e.b, s.x, s.y, s.dead and { 1, 0.4, 0.3 } or { 0.35, 1, 0.45 }, 32) end
  end
end
ns._PetDots = function() local n = {}; for _, d in ipairs(dots) do if d:IsShown() then n[#n + 1] = d end end return n end -- (tests)
ns._PetDrawDots = function() drawDots() end
local function hook()
  if hooked or not (WorldMapFrame and canvas()) then return end
  hooked = true
  layer = CreateFrame("Frame", nil, canvas())
  layer:SetAllPoints(canvas())
  layer:SetFrameLevel((ns.MapPinLevel and ns.MapPinLevel() or 2017) + 2) -- (au-dessus des zones explorées, qui les cachaient)
  WorldMapFrame:HookScript("OnShow", function() drawDots() end)
  hooksecurefunc(WorldMapFrame, "OnMapChanged", function() drawDots() end)
  if WorldMapFrame.OnCanvasScaleChanged then hooksecurefunc(WorldMapFrame, "OnCanvasScaleChanged", function() drawDots() end) end
end

---------------------------------------------------------------------------
-- Écoute : seulement un chasseur qui suit une bête ou a allumé la traque
---------------------------------------------------------------------------
local ON = { NAME_PLATE_UNIT_ADDED = look, PLAYER_TARGET_CHANGED = function() look("target") end, UPDATE_MOUSEOVER_UNIT = function() look("mouseover") end,
  UNIT_DIED = died, VIGNETTES_UPDATED = vignettes, VIGNETTE_MINIMAP_UPDATED = vignettes }
local ev, listening = CreateFrame("Frame"), false
ev:SetScript("OnEvent", function(_, event, arg)
  local ok, err = pcall(ON[event], arg)
  if not ok and ns.LogError then pcall(ns.LogError, ns, err) end
end)
function refresh()
  local on = ns.db and ns:IsHunter() and (ns:ConfortOn("petTrack") or next(ns.PetFollows()) ~= nil) or false
  if on ~= listening then
    listening = on
    for e in pairs(ON) do if on then pcall(ev.RegisterEvent, ev, e) else ev:UnregisterEvent(e) end end
  end
  if anyDot() then hook() end
  drawDots()
end
ns._PetTrackOn = function() return listening end -- (tests)
ns.ConfortWhen("petTrack", function() refresh() end)
ns.ConfortWhen("petDots", function() refresh() end)
local start = CreateFrame("Frame")
start:RegisterEvent("PLAYER_LOGIN")
start:SetScript("OnEvent", function(self) self:UnregisterAllEvents(); C_Timer.After(3, refresh) end)
