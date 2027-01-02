local _, ns = ...

-- Flèche à l'écran vers la quête que tu suis ou ton repère sur la carte : direction, distance, temps qui reste.
-- La destination est celle que le jeu suit déjà (clic sur une quête, repère posé sur la carte, « M'y emmener ») : rien à
-- régler deux fois. Si elle est loin, le trajet passe par les vols que tu connais, les quais et les passages entre les
-- zones (LieuxData.lua), et la flèche montre la prochaine étape. À pied, elle suit le relief officiel du jeu (Chemins.lua) :
-- elle contourne montagnes et ravins.
-- Rien en instance ni en vol, où le jeu ne donne pas ta position.

local D = ns.LIEUX
local TEXTURE = "Interface\\AddOns\\FORGEVER\\Media\\fleche"
local SIZES = { { "s", "Petite" }, { "m", "Moyenne" }, { "l", "Grande" } }
local PIXELS = { s = 42, m = 56, l = 74 }
local ALPHAS = { { "100", "Opaque" }, { "80", "80 %" }, { "60", "60 %" }, { "40", "40 %" } }

ns.ConfortDefine("carte", "Flèche vers ta destination", {
  { key = "arrow", label = "Flèche à l'écran", desc = "Vers la quête que tu suis ou ton repère sur la carte, avec la distance et le temps qui reste. Glisse-la où tu veux ; clic droit pour ne plus suivre.",
    def = false, more = { { key = "arrowSize", kind = "choice", options = SIZES, def = "m" }, { key = "arrowAlpha", kind = "choice", options = ALPHAS, def = "100" } } },
  { key = "arrowTravel", parent = "arrow", label = "Passer par les vols et les bateaux", desc = "Si c'est plus rapide, elle te mène d'abord au maître de vol, au quai ou à la zone voisine.", def = true },
  { key = "arrowPath", parent = "arrow", label = "Chemin tracé sur la carte", desc = "Des points sur la carte du monde, de toi à ta destination : à pied en contournant le relief, puis les vols et les bateaux en bleu.", def = true },
  { key = "arrowPathMini", parent = "arrow", label = "Chemin tracé sur la minicarte", desc = "Les mêmes points sur la minicarte, pour le bout du chemin qui passe près de toi.", def = true },
  { key = "arrowFlight", parent = "arrow", label = "Ta destination sur la carte des vols", desc = "Chez un maître de vol, une flèche montre le point où descendre. Clique son étiquette pour t'envoler.", def = true },
  { key = "arrowSound", parent = "arrow", label = "Son à l'arrivée", desc = "Un son discret quand tu arrives à destination.", def = true },
  { key = "arrowLock", parent = "arrow", label = "Verrouiller la flèche", desc = "Elle ne se déplace plus à la souris. Sous la souris, elle redevient toujours opaque.", def = false },
  { key = "arrowNear", parent = "arrow", label = "Sinon, ta quête suivie la plus proche", desc = "Quand tu n'as rien choisi.", def = false },
}, 45)

local function now() return GetTime and GetTime() or 0 end
local function yes(v) return v ~= nil and not (issecretvalue and issecretvalue(v)) and v and true or false end
local function num(v) return ns.isNum(v) and v or nil end
local function ask(f, ...)
  if type(f) ~= "function" then return nil end
  local ok, a, b, c = pcall(f, ...)
  if ok then return a, b, c end
end
local function instance() return yes(ask(IsInInstance)) end
local function onTaxi() return yes(ask(UnitOnTaxi, "player")) end
local function combat() return InCombatLockdown and InCombatLockdown() and true or false end

---------------------------------------------------------------------------
-- Cartes et mètres. nord, ouest : position dans le monde, comme le jeu la compte.
---------------------------------------------------------------------------
local ZONE, CONTINENT = 3, 2 -- Enum.UIMapType
local function mapInfo(id) local i = id and ask(C_Map and C_Map.GetMapInfo, id); return type(i) == "table" and i or nil end
local function mapName(id) local i = mapInfo(id); return i and ns.isStr(i.name) and i.name ~= "" and i.name or nil end
-- Une cave ou une maison a sa propre carte : on remonte à la zone
local function zoneOf(id)
  for _ = 1, 5 do
    local i = mapInfo(id)
    if not i then return nil end
    if (num(i.mapType) or ZONE) <= ZONE then return id end
    id = num(i.parentMapID)
  end
end
-- Le mont Hyjal tient dans le rectangle de la carte de Gangrebois et du Berceau-de-l'Hiver : le jeu y place parfois une
-- quête sous le nom de la mauvaise zone, et la flèche partait à travers les montagnes (01/01/2027). Son vrai contour,
-- d'après le relief : par bandes de 133 m depuis le nord, première et dernière case où l'on marche (tools/relief).
local HYJAL = { [84] = { 1188, 1249 }, [85] = { 1166, 1267 }, [86] = { 1160, 1267 }, [87] = { 1116, 1257 }, [88] = { 1096, 1252 }, [89] = { 1098, 1246 },
  [90] = { 1100, 1231 }, [91] = { 1110, 1227 }, [92] = { 1116, 1259 }, [93] = { 1118, 1260 }, [94] = { 1126, 1246 }, [95] = { 1142, 1236 }, [96] = { 1162, 1210 } }
local function trueZone(zone, c, n, w)
  if c ~= 1 or zone == 2482 then return zone end
  local CELL, TOP = 50 / 3, 32 * 1600 / 3
  local b, k = HYJAL[math.floor((TOP - n) / CELL / 8)], (TOP - w) / CELL
  return b and k >= b[1] and k <= b[2] + 1 and 2482 or zone
end
local function myZone() return zoneOf(num(ask(C_Map and C_Map.GetBestMapForUnit, "player"))) end
-- x, y de 0 à 1 → continent, nord, ouest
local function world(map, x, y)
  if not (C_Map and C_Map.GetWorldPosFromMapPos and CreateVector2D) then return nil end
  local ok, c, p = pcall(function() return C_Map.GetWorldPosFromMapPos(map, CreateVector2D(x, y)) end)
  if not (ok and num(c) and type(p) == "table") then return nil end
  local n, w
  if p.GetXY then n, w = p:GetXY() else n, w = p.x, p.y end
  if num(n) and num(w) then return c, n, w end
end
local function me()
  local ok, n, w, _, c = pcall(UnitPosition or function() end, "player")
  if ok and num(n) and num(w) and num(c) then return c, n, w end
end
local atan2 = math.atan2 or math.atan
local function far(n1, w1, n2, w2) return math.sqrt((n1 - n2) ^ 2 + (w1 - w2) ^ 2) end

---------------------------------------------------------------------------
-- Destination : { key, map, x, y (0 à 1), name, sub }
---------------------------------------------------------------------------
-- Où est une quête : l'étape que donne le jeu, sinon son repère sur la carte, sinon (à rendre) notre base
local function questPlace(q, done)
  local zone, tried = myZone(), {}
  -- Quête à rendre dont on connaît le PNJ dans la zone où tu es (26/12/2026, « bug flèche ? » : à Orgrimmar, la flèche
  -- annonçait 727 m pour un PNJ de la ville — l'étape que donne le jeu était sur la carte d'à côté) : lui d'abord
  local function known()
    for _, e in ipairs(done and zone and ask(ns.QuestPlaces, q, true) or {}) do if e.map == zone then return zone, e.x / 100, e.y / 100 end end
  end
  local ok, m, x, y = pcall((C_QuestLog and C_QuestLog.GetNextWaypoint) or function() end, q)
  if ok and num(m) and num(x) and num(y) then
    if m ~= zone then local km, kx, ky = known(); if km then return km, kx, ky end end
    return m, x, y
  end
  local maps = { num(ask(GetQuestUiMapID, q, true)), num(ask(GetQuestUiMapID, q)), zone }
  for i = 1, 3 do
    local map = maps[i]
    if map and map > 0 and not tried[map] then
      tried[map] = true
      for _, p in ipairs(ask(C_QuestLog and C_QuestLog.GetQuestsOnMap, map) or {}) do
        if type(p) == "table" and p.questID == q and num(p.x) and num(p.y) then return map, p.x, p.y end
      end
    end
  end
  return known()
end
local kept = {} -- le lieu montré pour une quête qui en a plusieurs
local function questTarget(q, tracked)
  local done = yes(ask(C_QuestLog and C_QuestLog.ReadyForTurnIn, q)) or yes(ask(C_QuestLog and C_QuestLog.IsComplete, q))
  local first, after
  if ns.QuestStep then first, after = ns.QuestStep(q, done) end
  if first then -- (une étape que le journal ne dit pas : elle passe avant le lieu donné par le jeu)
    local title = ask(C_QuestLog and C_QuestLog.GetTitleForQuestID, q)
    return { key = "q" .. q .. "a", map = first.map, x = first.x / 100, y = first.y / 100, name = ns.isStr(title) and title or ns.FrEn("Ta quête", "Your quest"), sub = first.text }
  end
  local m, x, y = questPlace(q, done)
  if not m and tracked then -- (ce que le jeu montre sur ta carte)
    local map = myZone()
    local nx, ny = ask(C_Navigation and C_Navigation.GetNextWaypointForMap, map)
    if map and num(nx) and num(ny) then m, x, y = map, nx, ny end
  end
  -- Le jeu la place dans une zone où nous ne lui connaissons aucun lieu, alors que nous en connaissons ailleurs : ceux-là,
  -- le plus proche d'abord (QuetesCarte.lua, « Ambre de sang à Hyjal ? »). Aucun lieu connu : celui du jeu, et la flèche le dit.
  local list, here = ask(ns.QuestPlaces, q, done) or {}, false
  if #list > 0 then
    local at = m and zoneOf(m)
    if at then
      local c, n, w = world(m, x, y)
      if c then at = trueZone(at, c, n, w) end
      for _, p in ipairs(list) do if p.map == at then here = true break end end
    end
    if not here then
      local mc, mn, mw = me()
      local best, near
      for _, p in ipairs(list) do
        local pc, pn, pw = world(p.map, p.x / 100, p.y / 100)
        local d = pc and (pc == mc and far(mn, mw, pn, pw) or 1e8) or 1e9
        -- (le lieu déjà montré garde l'avantage : la flèche ne saute pas de l'un à l'autre en chemin)
        if kept.q == q and kept.map == p.map and kept.x == p.x and kept.y == p.y then d = d * 0.75 - 20 end
        if not best or d < best then best, m, x, y = d, p.map, p.x / 100, p.y / 100; near = p end
      end
      kept.q, kept.map, kept.x, kept.y = q, near.map, near.x, near.y
    end
  end
  if not m then return nil end
  local name = ask(C_QuestLog and C_QuestLog.GetTitleForQuestID, q)
  return { key = "q" .. q, map = m, x = x, y = y, name = ns.isStr(name) and name or ns.FrEn("Ta quête", "Your quest"), done = done, sub = after, unsure = #list == 0 and ns.QuestPlaces ~= nil }
end
local function nearestQuest()
  local best, d
  for i = 1, num(ask(C_QuestLog and C_QuestLog.GetNumQuestWatches)) or 0 do
    local q = num(ask(C_QuestLog.GetQuestIDForQuestWatchIndex, i))
    local sq, here = ask(C_QuestLog.GetDistanceSqToQuest, q)
    if q and num(sq) and yes(here) and (not d or sq < d) then
      local t = questTarget(q)
      if t then best, d = t, sq end
    end
  end
  return best
end
local function readTarget()
  -- En fantôme : ton corps (ou l'entrée du donjon où il est resté) passe avant tout — FlecheCorps.lua
  local body = ns.ArrowCorpse and ns.ArrowCorpse()
  if body then return body end
  local S = C_SuperTrack
  if not S then return nil end
  if yes(ask(S.IsSuperTrackingCorpse)) then
    local map = myZone()
    local p = map and ask(C_DeathInfo and C_DeathInfo.GetCorpseMapPosition, map)
    if type(p) == "table" and num(p.x) and num(p.y) then return { key = "corps", map = map, x = p.x, y = p.y, name = ns.FrEn("Ton corps", "Your corpse"), walk = true } end
  end
  if yes(ask(S.IsSuperTrackingUserWaypoint)) then
    local p = ask(C_Map and C_Map.GetUserWaypoint)
    local at = type(p) == "table" and p.position
    if type(at) == "table" and num(p.uiMapID) and num(at.x) and num(at.y) then
      local g = ns.GoLabel -- (« M'y emmener », livre, artisan : le nom donné par l'addon)
      local same = g and g.map == p.uiMapID and math.abs(g.x / 100 - at.x) < 0.002 and math.abs(g.y / 100 - at.y) < 0.002
      return { key = string.format("w%d:%.3f:%.3f", p.uiMapID, at.x, at.y), map = p.uiMapID, x = at.x, y = at.y, name = same and g.label or ns.FrEn("Ton repère", "Your pin") }
    end
  end
  local q = num(ask(S.GetSuperTrackedQuestID))
  if q and q > 0 then return questTarget(q, true) end
  if yes(ask(S.IsSuperTrackingAnything)) then
    local map = myZone()
    local x, y, text = ask(C_Navigation and C_Navigation.GetNextWaypointForMap, map)
    if map and num(x) and num(y) then return { key = "j" .. map, map = map, x = x, y = y, name = ns.isStr(text) and text ~= "" and text or ns.FrEn("Ton repère", "Your pin") } end
    return nil
  end
  if ns:ConfortOn("arrowNear") then return nearestQuest() end
end

---------------------------------------------------------------------------
-- Trajet : le plus rapide entre ta position et la destination, à pied ou à monture, par les passages entre les zones,
-- les vols appris et les transports. Les points ne sont préparés qu'une fois.
---------------------------------------------------------------------------
local WIND, AIR, TALK = 1.2, 30, 20 -- détours à pied ; mètres par seconde en vol ; parler au maître de vol et décoller
local points -- { kind, zones, c, n, w, … }
local function runSpeed()
  local l = num(ask(UnitLevel, "player")) or 1
  return l >= 60 and 14 or l >= 40 and 11.2 or 7
end
local function side() return ask(UnitFactionGroup, "player") == "Horde" and "H" or "A" end
local function build()
  points = {}
  local function add(p, map, x, y)
    p.c, p.n, p.w = world(map, x / 100, y / 100)
    if p.c then points[#points + 1] = p end
    return p.c and p or nil
  end
  local seen = {}
  for _, g in ipairs(D.passages) do
    if not seen[g[4] .. ">" .. g[1]] then
      seen[g[1] .. ">" .. g[4]] = true
      add({ kind = "passage", zones = { [g[1]] = g[4], [g[4]] = g[1] } }, g[1], g[2], g[3])
    end
  end
  local my = side()
  for _, v in ipairs(D.vols) do
    if v[5]:find(my, 1, true) and not v[9] then add({ kind = "vol", zones = { [v[2]] = true }, v = v }, v[2], v[3], v[4]) end
  end
  for _, q in ipairs(D.quais) do
    if q[5]:find(my, 1, true) then
      local p = add({ kind = "quai", zones = { [q[2]] = true }, q = q, map = q[2], lines = {} }, q[2], q[3], q[4])
      if p then for i = 6, #q do p.lines[#p.lines + 1] = { to = q[i][1], run = q[i][2] } end end
    end
  end
  -- Arrivée de chaque transport : l'autre quai du même trajet, sur la carte de la destination
  for _, p in ipairs(points) do
    for _, l in ipairs(p.lines or {}) do
      local place, loop = D.places[l.to], D.trajets[l.run]
      for j, o in ipairs(points) do
        if o.kind == "quai" and o ~= p and place and o.map == place[2] then
          for _, back in ipairs(o.lines) do if back.run == l.run then l.at = j end end
        end
      end
      l.secs = loop and loop[1] * 0.75 or 300 -- (l'attente moyenne et la traversée)
    end
  end
end
-- { étapes jusqu'à la destination }, secondes ; rien si on ne sait pas. from, to : { c, n, w, map }
local function route(from, to)
  if not points then build() end
  local speed = runSpeed() / WIND
  local N = #points
  local S, T = N + 1, N + 2 -- départ, arrivée ; N + 2 + i : en vol au-dessus du point i
  local cost, prev, done = { [S] = 0 }, {}, {}
  local fly = {}
  for i, p in ipairs(points) do if p.kind == "vol" and ns.FlightLearned(p.v) == true then fly[p.v[1]] = i end end
  local function relax(a, b, c) if not done[b] and (not cost[b] or c < cost[b]) then cost[b], prev[b] = c, a end end
  local function walk(i, p, c0)
    for j, o in ipairs(points) do
      if j ~= i and not done[j] and o.c == p.c then
        local together = false
        for z in pairs(o.zones) do if p.zones[z] then together = true break end end
        if together then relax(i, j, c0 + far(p.n, p.w, o.n, o.w) / speed) end
      end
    end
    if p.zones[to.map] and p.c == to.c then relax(i, T, c0 + far(p.n, p.w, to.n, to.w) / speed) end
  end
  local start = { c = from.c, n = from.n, w = from.w, zones = { [from.map] = true } }
  while true do
    local i, c
    for k, v in pairs(cost) do if not done[k] and (not c or v < c or (v == c and k < i)) then i, c = k, v end end
    if not i then return nil end
    if i == T then break end
    done[i] = true
    if i == S then walk(S, start, 0)
    elseif i <= N then
      local p = points[i]
      walk(i, p, c)
      if p.kind == "vol" and fly[p.v[1]] then relax(i, N + 2 + i, c + TALK) end
      for _, l in ipairs(p.lines or {}) do if l.at then relax(i, l.at, c + l.secs) end end
    else
      local p = points[i - N - 2]
      relax(i, i - N - 2, c + 1)
      for id, len in pairs(D.chemins[p.v[1]] or {}) do if fly[id] then relax(i, N + 2 + fly[id], c + len / AIR) end end
    end
  end
  -- Étapes au sol, dans l'ordre ; air : le vol part de ce point et se pose au suivant
  local back, i = {}, T
  while i and i ~= S do table.insert(back, 1, i); i = prev[i] end
  local steps = {}
  for k, j in ipairs(back) do
    if j <= N then
      local p = points[j]
      local s = { p = p, c = p.c, n = p.n, w = p.w }
      if back[k + 1] and back[k + 1] > N + 2 then s.air = true
      elseif p.kind == "quai" then for _, l in ipairs(p.lines) do if l.at and l.at == back[k + 1] then s.line = l end end end
      steps[#steps + 1] = s
    end
  end
  return steps, cost[T]
end

---------------------------------------------------------------------------
-- La flèche
---------------------------------------------------------------------------
local win, target, leg, plan -- destination ; étape en cours { n, w, text, last } ; trajet complet (infobulle)
local heading, headingOf -- le cap montré, et pour quelle destination
local closing, lastD, lastT, textAt, muted = nil, nil, 0, 0, nil
local arrivedAt -- (la destination où l'arrivée a déjà été annoncée : son, arrêt suivant)
local lost -- (destination connue, mais aucun chemin d'ici : la flèche dit quelle zone rejoindre)
local refresh

local function metres(d)
  if ns.LANG == "en" then return d >= 1760 and string.format("%.1f mi", d / 1760) or string.format("%d yd", math.floor(d + 0.5)) end
  if d >= 1000 then return (string.format("%.1f km", d / 1000):gsub("%.", ",")) end
  return string.format("%d m", math.floor(d + 0.5))
end
local function clock(s) s = math.max(0, math.floor(s + 0.5)); return string.format("%d:%02d", math.floor(s / 60), s % 60) end
local function L(t, i) return ns.LANG == "en" and t[i + 1] or t[i] end
-- Ce qu'il faut faire à cette étape, en une ligne
local function stepText(s, nextOne, here)
  local p = s.p
  if s.air then
    local to = nextOne and nextOne.p.v and L(nextOne.p.v, 7) or "?"
    return ns.FrEn("Vol pour " .. to, "Flight to " .. to)
  elseif s.line then
    local to, z = L(D.places[s.line.to], 3), p.q[1]
    if z == "zeppelin" then return ns.FrEn("Zeppelin pour " .. to, "Zeppelin to " .. to)
    elseif z == "tram" then return ns.FrEn("Tram pour " .. to, "Tram to " .. to) end
    return ns.FrEn("Bateau pour " .. to, "Boat to " .. to)
  elseif p.kind == "passage" then
    local z = p.zones[here]
    z = ns.isNum(z) and mapName(z) or nil
    return z and ns.FrEn("Vers " .. z, "To " .. z) or nil
  end
end

local function build_window()
  local f = CreateFrame("Frame", "FORGEVERFleche", UIParent)
  f:SetSize(120, 110); f:SetFrameStrata("MEDIUM"); f:SetClampedToScreen(true)
  f:EnableMouse(true); f:SetMovable(true); f:RegisterForDrag("LeftButton")
  f:SetScript("OnDragStart", function(self) if not ns:ConfortOn("arrowLock") then self:StartMoving() end end)
  f:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    local p, _, rp, x, y = self:GetPoint()
    ns.db.confortPos = ns.db.confortPos or {}
    ns.db.confortPos.fleche = { p, rp, x, y }
  end)
  f.tex = f:CreateTexture(nil, "ARTWORK"); f.tex:SetTexture(TEXTURE); f.tex:SetPoint("TOP", 0, 0)
  local function line(kind, size, over, gap)
    local t = ns.ConfortText(f, kind, size)
    t:SetJustifyH("CENTER"); t:SetShadowOffset(1, -1); t:SetShadowColor(0, 0, 0, 1)
    t:SetPoint("TOP", over, "BOTTOM", 0, gap); t:SetWidth(280)
    return t
  end
  f.dist = line("bold", 15, f.tex, -2)
  f.name = line("medium", 12, f.dist, -2)
  f.step = line("regular", 12, f.name, -2)
  -- (01/01/2027 : une consigne un peu longue passe sur deux lignes, elle n'est plus coupée par « … »)
  if f.step.SetWordWrap then f.step:SetWordWrap(true) end
  if f.step.SetMaxLines then f.step:SetMaxLines(2) end
  f:SetScript("OnMouseUp", function(self, button)
    if button ~= "RightButton" or not target then return end
    -- Ne plus suivre : le repère posé à la main s'en va, la quête reste dans le journal
    muted = target.key
    local S = C_SuperTrack
    if target.key:sub(1, 1) == "w" then ask(C_Map and C_Map.ClearUserWaypoint) end
    if S and S.ClearAllSuperTracked and target.key:sub(1, 5) ~= "corps" then ask(S.ClearAllSuperTracked) end
    GameTooltip:Hide(); refresh()
  end)
  f:SetScript("OnEnter", function(self)
    if not target then return end
    local T = GameTooltip
    T:SetOwner(self, "ANCHOR_BOTTOM")
    ns.TrAdd(T, "Ton trajet", 1, 0.82, 0)
    local at = myZone()
    for i, s in ipairs(plan or {}) do
      local text = stepText(s, plan[i + 1], at)
      if text then T:AddLine(text, 1, 1, 1) end
      if s.p.kind == "passage" and ns.isNum(s.p.zones[at]) then at = s.p.zones[at]
      elseif plan[i + 1] then for z in pairs(plan[i + 1].p.zones) do at = z break end end
    end
    T:AddLine(target.name, 1, 1, 1)
    if target.unsure then T:AddLine(ns.FrEn("Lieu donné par le jeu, que FORGEVER n'a pas pu vérifier.", "Place given by the game, which FORGEVER could not verify."), 0.7, 0.72, 0.78, true) end
    if ns.Stops then ns.Stops.tip(T) end
    if not ns:ConfortOn("arrowLock") then ns.TrAdd(T, "Glisser : déplacer", 0.7, 0.72, 0.78) end
    ns.TrAdd(T, "Clic droit : ne plus suivre", 0.7, 0.72, 0.78)
    T:Show()
  end)
  f:SetScript("OnLeave", function() GameTooltip:Hide() end)
  local p = ns.db.confortPos and ns.db.confortPos.fleche
  if type(p) == "table" and p[1] then f:SetPoint(p[1], UIParent, p[2] or p[1], p[3] or 0, p[4] or 0) else f:SetPoint("TOP", UIParent, "TOP", 0, -150) end
  f:Hide()
  return f
end

-- Par où tu es entré sous un toit : tes pas depuis le dehors. Dans une grotte que nos données ne connaissent pas, ils sont le
-- seul chemin sûr pour en sortir (01/01/2027, « Bug dans caverne ? »). Une boucle s'efface quand tu recroises tes pas.
local trail = {} -- { n, w, … }, le premier : ta dernière place dehors
local trailC
local function indoors() return yes(ask(IsIndoors)) end
local function crumb()
  local c, n, w = me()
  if not c then trail = {} return end
  local k = #trail
  if c ~= trailC or (k > 0 and far(n, w, trail[k - 1], trail[k]) > 60) then trail, trailC, k = {}, c, 0 end -- (téléportation, chargement)
  if not indoors() then trail = { n, w } return end
  if k == 0 then return end -- (arrivé ici sans passer par l'entrée)
  for i = 1, k - 3, 2 do
    if far(n, w, trail[i], trail[i + 1]) < 5 then for j = k, i + 2, -1 do trail[j] = nil end return end
  end
  if far(n, w, trail[k - 1], trail[k]) >= 6 and k < 1000 then trail[k + 1] = n; trail[k + 2] = w end
end

-- Chemin à pied jusqu'à l'étape (leg.pts), tournant par tournant, calculé en arrière-plan sans gêner le jeu. La carte et la
-- minicarte tracent le même : la pointe et les points disent toujours la même chose.
local P = ns.Chemins
local function walk(l)
  if not (P and P.has(l.c)) then return end
  local c, n, w = me()
  if c ~= l.c then return end
  if l.job then l.job.cancelled = true end
  local inside = indoors()
  l.roof = inside
  local steps = inside and #trail >= 4 and not P.tunnel(c, n, w) and { unpack(trail) } or nil
  -- (la destination tout près de toi ou de tes pas : sans doute dans la même grotte, on ne t'en fait pas sortir)
  if steps then
    for i = 3, #steps, 2 do if far(steps[i], steps[i + 1], l.n, l.w) < 60 then l.pts = nil return end end
    if far(n, w, l.n, l.w) < 120 then l.pts = nil return end
  end
  l.busy = true
  l.job = P.start(function()
    local pts = P.way(c, n, w, l.n, l.w, { inside = inside, trail = steps })
    l.busy, l.job = false, nil
    if not pts then l.pts = nil return end
    l.pts, l.at, l.inside = pts, 1, inside
    local len = 0
    l.left = {} -- mètres qui restent depuis chaque tournant
    for i = #pts - 1, 1, -2 do
      if pts[i + 2] then len = len + far(pts[i], pts[i + 1], pts[i + 2], pts[i + 3]) end
      l.left[i] = len
    end
    local C = ns._FlecheChemin
    if C and l == leg then C.draw() end
  end, true, function() l.busy, l.job = false, nil end)
end
-- Ta place sur le chemin : segment, écart. On cherche d'abord un peu devant et un peu derrière la dernière, pour ne pas
-- sauter d'une branche à l'autre quand le chemin repasse près de lui-même.
local function onPath(n, w)
  local pts = leg.pts
  local i, d, t = P.project(pts, n, w, math.max(1, leg.at - 4), leg.at + 12)
  if not i or d > 20 then i, d, t = P.project(pts, n, w) end
  leg.at = i
  return i, d, t
end
-- Où viser : un point du chemin un peu devant toi (il tourne donc en douceur) ; et la distance à pied qui reste
local AHEAD, AHEAD_IN = 18, 8
local function walkAim(n, w)
  local pts = leg.pts
  local i, d, t = onPath(n, w)
  if not i then return nil end
  local an, aw = pts[i] + (pts[i + 2] - pts[i]) * t, pts[i + 1] + (pts[i + 3] - pts[i + 1]) * t
  local left = leg.left[i + 2] + far(an, aw, pts[i + 2], pts[i + 3]) + d
  local go = leg.inside and AHEAD_IN or AHEAD
  while true do
    local len = far(an, aw, pts[i + 2], pts[i + 3])
    if len >= go then an, aw = an + (pts[i + 2] - an) * go / len, aw + (pts[i + 3] - aw) * go / len break end
    go, an, aw = go - len, pts[i + 2], pts[i + 3]
    if not pts[i + 4] then break end
    i = i + 2
  end
  return left, an, aw, d
end
-- Ce qui reste du chemin, depuis là où tu es (FlecheChemin.lua, FlecheMinicarte.lua)
local function rest(n, w)
  if not (leg and leg.pts) then return nil end
  local out, i = { n, w }, onPath(n, w)
  for j = (i or 1) + 2, #leg.pts do out[#out + 1] = leg.pts[j] end
  return out
end
local function paint(angle)
  local a = ns.Theme and ns.Theme.accent() or { 1, 0.82, 0 }
  -- Couleur du thème quand tu vas droit dessus, grise quand tu lui tournes le dos
  local k = 1 - math.min(1, math.abs(angle) / math.pi)
  win.tex:SetVertexColor(0.62 + (a[1] - 0.62) * k, 0.64 + (a[2] - 0.64) * k, 0.68 + (a[3] - 0.68) * k)
end
-- Opacité choisie ; sous la souris, toujours opaque ; en combat, discrète
local function alpha()
  if win.IsMouseOver and ask(win.IsMouseOver, win) == true then return 1 end
  local a = (tonumber(ns:Confort("arrowAlpha")) or 100) / 100
  return combat() and math.min(a, 0.45) or a
end
-- Ta vitesse du moment, en mètres par seconde (01/01/2027, « en monture ça descend très vite ») : celle que donne le jeu,
-- monture, course et nage comprises. Elle change d'un coup quand tu montes en selle, et ne bouge pas quand tu tournes ou
-- t'arrêtes : le temps reste juste. En vol, ou si le jeu ne la dit pas : celle à laquelle tu t'approches.
local function pace()
  if ask(UnitOnTaxi, "player") == true then return nil end
  local ok, _, run, _, swim = pcall(GetUnitSpeed or function() end, "player")
  local v = ok and num(ask(IsSwimming) == true and swim or run) or nil
  return v and v > 1 and v or nil
end
ns._FlechePace = pace -- (tests)
local function step(_, elapsed)
  if lost then
    win:SetAlpha(alpha())
    if now() - lost > 5 then refresh(true) end -- (tu as peut-être rejoint un endroit d'où l'on sait y aller)
    return
  end
  local c, n, w = me()
  if not c or not leg or c ~= leg.c then if win then win:SetAlpha(0) end return end
  win:SetAlpha(alpha())
  local dn, dw = leg.n - n, leg.w - w
  local d, t = math.sqrt(dn * dn + dw * dw), now()
  -- (arrivé, elle ne clignote pas au moindre pas)
  local here = d < (leg.last and (leg.here and 18 or 12) or 25)
  leg.here = here
  if leg.pts then
    local wd, an, aw, off = walkAim(n, w)
    d = math.max(d, wd)
    if not here then dn, dw = an - n, aw - w end
    -- (tu t'es écarté du chemin, ou tu passes un seuil : on le refait, l'ancien guide en attendant)
    if not (leg.busy or here) and (off > 25 and t - (leg.tried or 0) > 1.5 or leg.inside ~= indoors() and t - (leg.tried or 0) > 3) then leg.tried = t; walk(leg) end
  elseif not (leg.busy or here) and t - (leg.tried or 0) > (leg.roof ~= indoors() and 1 or 10) then leg.tried = t; walk(leg) end -- (pas de chemin d'ici : on réessaie plus loin)
  local facing = num(ask(GetPlayerFacing))
  win.tex:SetShown(facing ~= nil and not here)
  if facing and not here then
    -- Le cap glisse vers le nouveau en un quart de seconde, sans à-coup ; ta propre rotation, elle, se voit tout de suite
    local to = atan2(dw, dn)
    if heading and headingOf == target then
      local turn = (to - heading + math.pi) % (2 * math.pi) - math.pi
      heading = heading + turn * (1 - math.exp(-12 * (elapsed or 0)))
    else heading = to end
    headingOf = target
    local angle = (heading - facing + math.pi) % (2 * math.pi) - math.pi
    win.tex:SetRotation(angle); paint(angle)
  end
  if t - textAt < 0.25 then return end
  -- Vitesse à laquelle tu t'en approches, lissée : le temps qui reste n'est donné que si tu avances vraiment
  if lastD and t > lastT then
    local v = (lastD - d) / (t - lastT)
    if math.abs(v) < 60 then closing = closing and closing + (v - closing) * 0.25 or v else closing = nil end -- (téléportation)
  end
  lastD, lastT, textAt = d, t, t
  local s = ns.Theme and ns.Theme.skin() or { text = { 1, 1, 1 }, muted = { 0.7, 0.7, 0.7 } }
  win.dist:SetTextColor(1, 1, 1); win.name:SetTextColor(1, 0.82, 0); win.step:SetTextColor(0.8, 0.83, 0.88)
  if here and (leg.last or leg.text) then ns.SetShownText(win.dist, ns.FrEn("Tu y es", "You are there"))
  else
    local v = pace()
    -- (sans chemin calculé, la ligne droite : on compte les détours)
    local left = v and d * (leg.pts and 1 or WIND) / v or closing and closing > 2 and d / closing or nil
    ns.SetShownText(win.dist, metres(d) .. (left and (" · " .. clock(left)) or ""))
  end
  if arrivedAt and d > 40 then arrivedAt = nil end -- (reparti : la prochaine arrivée sonnera de nouveau)
  -- Arrivé : un son discret, une fois ; s'il reste des arrêts, le trajet passe au suivant (FlecheArrets.lua)
  if here and leg.last and target and arrivedAt ~= target.key then
    arrivedAt = target.key
    if ns:ConfortOn("arrowSound") and PlaySound and SOUNDKIT and SOUNDKIT.MAP_PING then pcall(PlaySound, SOUNDKIT.MAP_PING) end
    if target.key:sub(1, 1) == "w" and ns.Stops and ns.Stops.arrived() then return end
    if target.key:sub(1, 1) == "w" and ns.PinReached then ns.PinReached() end
  end
  -- Étape atteinte, ou trajet plus très jeune : on le refait
  if (here and not leg.last and t - leg.t > 3) or t - leg.t > 15 then refresh(true) end
end

-- Choisit l'étape à montrer
local before -- le trajet commencé : { leg, plan, secs, far, to }
local function aim()
  local c, n, w = me()
  local tc, tn, tw = world(target.map, target.x, target.y)
  if not (c and tc) then return nil end
  plan = nil
  local map = myZone()
  local goal = zoneOf(target.map)
  local info = mapInfo(goal)
  -- Repère posé sur la carte d'un continent : la zone qui s'y trouve
  if info and (num(info.mapType) or ZONE) <= CONTINENT then
    local i = ask(C_Map and C_Map.GetMapInfoAtPosition, goal, target.x, target.y)
    goal = type(i) == "table" and zoneOf(num(i.mapID)) or nil
  end
  goal = goal and trueZone(goal, tc, tn, tw)
  target.zone = goal
  local direct = c == tc and far(n, w, tn, tw) or nil
  if ns:ConfortOn("arrowTravel") and not target.walk and map and goal and not (direct and direct < 400) then
    local ok, steps, secs = pcall(route, { c = c, n = n, w = w, map = map }, { c = tc, n = tn, w = tw, map = goal })
    -- (passage qui manque à nos données : pas de grand détour pour rien)
    if ok and steps and not (direct and secs > 3 * direct * WIND / runSpeed() + 120) then
      -- Les passages déjà atteints, et ceux d'où l'on voit la suite, ne sont pas des étapes
      while steps[1] and steps[1].p.kind == "passage" and far(n, w, steps[1].n, steps[1].w) < 60 do table.remove(steps, 1) end
      -- Deux trajets presque aussi courts : on garde celui qui est commencé, la flèche n'hésite plus entre les deux
      local s, o = steps[1], before
      if o and o.leg.map == map and o.to == target.key .. target.map .. ":" .. target.x .. ":" .. target.y and o.plan[1] and not (s and s.n == o.leg.n and s.w == o.leg.w)
        and o.leg.c == c and far(n, w, o.leg.n, o.leg.w) > 25 then
        local rest0 = o.secs + (far(n, w, o.leg.n, o.leg.w) - o.far) * WIND / runSpeed()
        if secs > rest0 * 0.9 then steps, secs, s = o.plan, rest0, o.plan[1] end
      end
      plan = steps
      if s then
        local l = { c = s.c, n = s.n, w = s.w, text = stepText(s, steps[2], map), map = map, t = now() }
        before = { leg = { c = l.c, n = l.n, w = l.w, map = map }, plan = steps, secs = secs, far = far(n, w, l.n, l.w), to = target.key .. target.map .. ":" .. target.x .. ":" .. target.y }
        return l
      end
    end
  end
  if not direct then return nil end
  return { c = tc, n = tn, w = tw, last = true, map = map, t = now() }
end

-- again : refaire le trajet même si rien n'a changé (étape atteinte, ou toutes les 15 secondes)
function refresh(again)
  local on = ns:ConfortOn("arrow") and not instance() and not onTaxi()
  local t = on and readTarget() or nil
  if muted and (not t or t.key ~= muted) then muted = nil end
  if t and muted then t = nil end
  if not target or not t or t.key ~= target.key then closing, lastD = nil, nil end
  local same = t and target and t.key == target.key and t.map == target.map and t.x == target.x and t.y == target.y
  target = t
  local old = leg
  if again or not (same and leg and leg.map == myZone()) then
    leg = t and aim() or nil
    -- Même étape qu'avant : le chemin déjà calculé reste bon
    if leg and old and old.c == leg.c and old.n == leg.n and old.w == leg.w and (old.pts or old.busy) then
      for _, k in ipairs({ "c", "n", "w", "text", "last", "map", "t", "secs" }) do old[k] = leg[k] end
      leg = old
    elseif leg then
      if old and old.job then old.job.cancelled = true end
      walk(leg)
    end
  end
  lost = nil
  if not leg then
    plan = nil
    -- Destination connue mais aucun chemin d'ici (un autre continent, sans trajet) : la flèche reste, sans pointe, et
    -- dit quelle zone rejoindre, au lieu de disparaître
    local zone = t and mapName(zoneOf(t.map) or t.map)
    if not zone then if win then win:Hide() end return end
    win = win or build_window()
    lost = now()
    win.tex:Hide()
    win.dist:SetTextColor(0.75, 0.77, 0.82); win.name:SetTextColor(1, 0.82, 0)
    ns.SetShownText(win.dist, ns.FrEn("Rejoins " .. zone, "Head to " .. zone))
    ns.SetShownText(win.name, t.name)
    ns.SetShownText(win.step, "")
    win:Show()
    return
  end
  if old and (old.n ~= leg.n or old.w ~= leg.w) then closing, lastD = nil, nil end
  win = win or build_window()
  local size = PIXELS[ns:Confort("arrowSize")] or PIXELS.m
  win.tex:SetSize(size, size); win:SetSize(math.max(90, size + 20), size + 22)
  ns.SetShownText(win.name, target.name)
  ns.SetShownText(win.step, leg.text or target.sub or (target.done and ns.FrEn("À rendre", "Ready to turn in")) or "")
  textAt = 0
  win:Show()
end
local soon = false
local function later(delay)
  if soon then return end
  soon = true
  C_Timer.After(delay or 0.2, function() soon = false; local ok, err = pcall(refresh); if ok and ns.MarkLanding then ok, err = pcall(ns.MarkLanding) end; if not ok and ns.LogError then pcall(ns.LogError, ns, err) end end)
end
local steps -- (deux fois par seconde : tes pas sous un toit)
local function setup()
  if ns:ConfortOn("arrow") then
    win = win or build_window()
    win:SetScript("OnUpdate", step)
    if not steps then
      steps = CreateFrame("Frame")
      local wait = 0
      steps:SetScript("OnUpdate", function(_, e) wait = wait + (e or 0); if wait >= 0.5 then wait = 0; crumb() end end)
    end
    steps:Show()
    later()
  elseif win then win:SetScript("OnUpdate", nil); win:Hide(); if steps then steps:Hide() end end
end
ns.ConfortEvent("arrow", { "SUPER_TRACKING_CHANGED", "USER_WAYPOINT_UPDATED", "QUEST_LOG_UPDATE", "QUEST_POI_UPDATE", "QUEST_WATCH_LIST_CHANGED",
  "ZONE_CHANGED_NEW_AREA", "PLAYER_ENTERING_WORLD", "PLAYER_CONTROL_LOST", "PLAYER_CONTROL_GAINED", "QUEST_ACCEPTED", "QUEST_TURNED_IN", "QUEST_REMOVED" }, function(event)
  if event == "ZONE_CHANGED_NEW_AREA" or event == "PLAYER_CONTROL_LOST" then later(0.5) else later() end
end)
ns.ConfortWhen({ "arrow", "arrowTravel", "arrowNear", "arrowSize", "arrowAlpha" }, function() leg = nil; setup() end)

-- Le trajet en cours, pour qui veut le montrer (FlecheChemin.lua) : destination, étape en cours, étapes suivantes
function ns.ArrowRefresh() refresh(true) end
function ns.ArrowTrip() return target, leg, plan, rest end
ns._Fleche = { me = me, crumb = crumb, trail = function() return trail end, aim = walkAim, refresh = function(again) refresh(again) end, route = route, target = readTarget, step = step, zoneOf = zoneOf, trueZone = trueZone, world = world, metres = metres, questPlace = questPlace,
  get = function() return win, target, leg, plan, lost end, forget = function() points = nil end } -- (tests)
