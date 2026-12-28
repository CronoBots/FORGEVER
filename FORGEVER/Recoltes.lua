local _, ns = ...

-- Herbes et minerais (points : RecoltesData.lua, d'après QuestieDB) : sur la carte du monde, autour de toi sur la minicarte,
-- et une tournée qui passe par les meilleurs endroits de la zone.
--   * on ne voit que ce que ton métier sait récolter ; le bouton de la carte choisit le reste ;
--   * le jeu ne dit pas aux addons quels filons sont là : un point est un endroit possible. Celui que tu viens de récolter,
--     ou près duquel tu es passé, s'efface donc quelques minutes ;
--   * un endroit que nos données ne connaissent pas est retenu quand tu y récoltes.
-- La carte du jeu reste intacte : les points sont de simples dessins posés dessus, aucun ne prend la souris.

local HERBS, MINES = 182, 186
local ROUND = "Interface\\CharacterFrame\\TempPortraitAlphaMask"
local DOT = "Interface\\AddOns\\FORGEVER\\Media\\circle"
local CHECK = "Interface\\AddOns\\FORGEVER\\Media\\mark_check"
local JOIN = 1.1 -- deux points plus proches que ça (en centièmes de carte) n'en font qu'un
local TAKEN, PASSED = 600, 300 -- secondes pendant lesquelles un point reste effacé

ns.ConfortDefine("metiers", "Herbes et minerais", {
  { key = "gatherMap", label = "Herbes et minerais sur la carte", desc = "Tous les endroits où ils peuvent apparaître, selon ton métier. Sur la carte, le petit bouton rond choisit lesquels et trace une tournée.", def = false },
  { key = "gatherMini", parent = "gatherMap", label = "Aussi autour de toi, sur la minicarte", desc = "Un endroit où tu viens de passer s'efface quelques minutes.", def = true },
}, 47)

local function num(v) return ns.isNum(v) and v or nil end
local function ask(f, ...)
  if type(f) ~= "function" then return nil end
  local ok, a, b, c, d = pcall(f, ...)
  if ok then return a, b, c, d end
end
local function yes(v) return v ~= nil and not (issecretvalue and issecretvalue(v)) and v and true or false end
local function now() return GetTime and GetTime() or 0 end

---------------------------------------------------------------------------
-- Métiers et choix du personnage
---------------------------------------------------------------------------
local ranks
local function readRanks()
  ranks = {}
  local a, b = ask(GetProfessions)
  for _, p in ipairs({ a or false, b or false }) do
    if p then
      local ok, _, _, rank, _, _, _, line = pcall(GetProfessionInfo, p)
      if ok and (line == HERBS or line == MINES) then ranks[line] = num(rank) or 0 end
    end
  end
  return ranks
end
local function myRanks() return ranks or readRanks() end
local function nodeName(i) local n = ns.NODES[i]; return ns.FrEn(n[5], n[4]) end
local function choices()
  local c = ns.ConfortChar()
  if type(c.recoltes) ~= "table" then c.recoltes = {} end
  return c.recoltes
end
-- Choisi par toi, sinon : ce que ton métier sait récolter. only : montré par le guide des métiers, le temps que la carte
-- reste ouverte ; tes choix, eux, ne bougent pas
local only
local function wanted(i)
  local n, r = ns.NODES[i], myRanks()
  if not r[n[1]] then return false end
  if only then return only[i] or false end
  local v = choices()[i]
  if v ~= nil then return v end
  return r[n[1]] >= n[2]
end

---------------------------------------------------------------------------
-- Points d'une carte. x, y : de 0 à 100
---------------------------------------------------------------------------
local LETTER, CHAR = {}, {}
for c = 33, 126 do if c ~= 34 and c ~= 39 and c ~= 92 and c ~= 124 then CHAR[#CHAR + 1] = string.char(c); LETTER[c] = #CHAR - 1 end end
local function decode(s, out)
  for k = 1, #s - 2, 3 do
    local a, b, c = s:byte(k, k + 2)
    a, b, c = LETTER[a], LETTER[b], LETTER[c]
    if a and b and c then
      local v = a * 8100 + b * 90 + c
      out[#out + 1] = { math.floor(v / 854) / 8.53, v % 854 / 8.53 }
    end
  end
  return out
end
local function encode(x, y)
  local v = math.min(853, math.floor(x * 8.53 + 0.5)) * 854 + math.min(853, math.floor(y * 8.53 + 0.5))
  return CHAR[math.floor(v / 8100) + 1] .. CHAR[math.floor(v / 90) % 90 + 1] .. CHAR[v % 90 + 1]
end
ns._NodeCode = { encode = encode, decode = decode } -- (tests)
local function near(x1, y1, x2, y2) return (x1 - x2) ^ 2 + ((y1 - y2) * 0.667) ^ 2 end

local cache = {} -- [carte][numéro] = points, ceux que tu as trouvés toi-même compris
local function mine() ns.db.recoltes = type(ns.db.recoltes) == "table" and ns.db.recoltes or {}; return ns.db.recoltes end
local function points(map, i)
  cache[map] = cache[map] or {}
  local l = cache[map][i]
  if not l then
    l = {}
    local d, m = ns.NODE_SPOTS[map], mine()[map]
    if d and d[i] then decode(d[i], l) end
    if m and m[i] then decode(m[i], l) end
    cache[map][i] = l
  end
  return l
end
ns.NodePoints = points -- (guide des métiers)
-- Ce qui pousse dans une zone : { numéro, combien d'endroits }, herbes puis filons, par compétence
local function zoneNodes(map)
  local out, r = {}, myRanks()
  for i, n in ipairs(ns.NODES) do
    if r[n[1]] then
      local c = #points(map, i)
      if c > 0 then out[#out + 1] = { i = i, n = c } end
    end
  end
  return out
end

-- Points à montrer : { x, y, nodes = { numéros } } ; un même endroit peut donner plusieurs filons, le plus rare devant
local built = {} -- la dernière liste, par carte
local function pins(map)
  local key = {}
  for i in ipairs(ns.NODES) do if wanted(i) then key[#key + 1] = i end end
  key = table.concat(key, ",")
  if built[map] and built[map].key == key then return built[map] end
  local out, grid = { key = key }, {}
  for i = #ns.NODES, 1, -1 do
    if wanted(i) then
      for _, p in ipairs(points(map, i)) do
        local gx, gy, hit = math.floor(p[1] / JOIN), math.floor(p[2] / JOIN), nil
        for a = gx - 1, gx + 1 do
          for b = gy - 2, gy + 2 do
            for _, o in ipairs(not hit and grid[a * 1000 + b] or {}) do if not hit and near(o.x, o.y, p[1], p[2]) < JOIN * JOIN then hit = o end end
          end
        end
        if hit then
          if hit.nodes[#hit.nodes] ~= i then hit.nodes[#hit.nodes + 1] = i end
        else
          hit = { x = p[1], y = p[2], nodes = { i } }
          out[#out + 1] = hit
          local g = gx * 1000 + gy
          grid[g] = grid[g] or {}
          table.insert(grid[g], hit)
        end
      end
    end
  end
  built[map] = out
  return out
end
ns._GatherPins = pins -- (tests)

---------------------------------------------------------------------------
-- Ce que tu viens de récolter
---------------------------------------------------------------------------
local function harvests()
  ns.db.recoltesPris = type(ns.db.recoltesPris) == "table" and ns.db.recoltesPris or {}
  return ns.db.recoltesPris
end
-- Depuis combien de secondes ce point a été récolté (rien si c'est vieux)
local function takenSince(map, p)
  local t, best = time(), nil
  for _, h in ipairs(harvests()) do
    if h[1] == map and t - h[4] < TAKEN and near(h[2], h[3], p.x, p.y) < 1.4 * 1.4 and (not best or t - h[4] < best) then best = t - h[4] end
  end
  return best
end
local function faded(map, p) return (p.seen and now() - p.seen < PASSED) or takenSince(map, p) ~= nil end

local ZONE = 3 -- Enum.UIMapType
local function zoneOf(id)
  for _ = 1, 5 do
    local i = id and ask(C_Map and C_Map.GetMapInfo, id)
    if type(i) ~= "table" then return nil end
    if (num(i.mapType) or ZONE) <= ZONE then return id end
    id = num(i.parentMapID)
  end
end
local function myZone() return zoneOf(num(ask(C_Map and C_Map.GetBestMapForUnit, "player"))) end
local function myXY(map)
  local p = map and ask(C_Map and C_Map.GetPlayerMapPosition, map, "player")
  if type(p) == "table" and num(p.x) and num(p.y) and (p.x > 0 or p.y > 0) then return p.x * 100, p.y * 100 end
end
local drawMap, setupMini
local byName
local function nodeNamed(s)
  if not byName then
    byName = {}
    for i, n in ipairs(ns.NODES) do byName[n[4]:lower()] = i; byName[n[5]:lower()] = i end
    -- (couvert de limon : le même filon)
    for _, l in pairs(ns.NODE_SKILLS or {}) do
      for _, r in ipairs(l) do
        local base = r[2]:match("^Ooze Covered (.+)$")
        base = base == "Thorium Vein" and "Small Thorium Vein" or base
        if base and byName[base:lower()] then byName[r[2]:lower()] = byName[base:lower()]; byName[r[3]:lower()] = byName[base:lower()] end
      end
    end
  end
  return byName[s:lower()]
end
local function harvested(i)
  local map = myZone()
  local x, y = myXY(map)
  if not x then return end
  local known = false
  for _, p in ipairs(points(map, i)) do if near(p[1], p[2], x, y) < JOIN * JOIN then known = true break end end
  if not known then
    local m = mine()
    m[map] = m[map] or {}
    m[map][i] = (m[map][i] or "") .. encode(x, y)
    cache[map][i], built[map] = nil, nil
  end
  local h, t = harvests(), time()
  for k = #h, 1, -1 do if type(h[k]) ~= "table" or t - (h[k][4] or 0) > TAKEN then table.remove(h, k) end end
  h[#h + 1] = { map, math.floor(x * 10 + 0.5) / 10, math.floor(y * 10 + 0.5) / 10, t, i }
  drawMap()
  if not known then setupMini() end
end
local casting = {}
ns.ConfortEvent("gatherMap", "UNIT_SPELLCAST_SENT", function(_, unit, target, guid)
  if unit ~= "player" or not (ns.isStr(target) and ns.isStr(guid)) then return end
  local i = target ~= "" and nodeNamed(target)
  casting.guid, casting.i = i and guid or nil, i or nil
end)
ns.ConfortEvent("gatherMap", "UNIT_SPELLCAST_SUCCEEDED", function(_, unit, guid)
  if unit ~= "player" or not casting.guid or not ns.isStr(guid) or guid ~= casting.guid then return end
  local i = casting.i
  casting.guid, casting.i = nil, nil
  harvested(i)
end)

---------------------------------------------------------------------------
-- Tournée : une boucle par les endroits les plus fournis de la zone. Les points voisins sont réunis, la boucle est
-- raccourcie jusqu'à ne plus rien gagner, puis les détours qui rapportent peu sont retirés.
---------------------------------------------------------------------------
local REACH, STOPS = 60, 46 -- mètres autour d'une étape ; étapes au plus
local function mapSize(map)
  local w, h = ask(C_Map and C_Map.GetMapWorldSize, map)
  if num(w) and num(h) and w > 0 and h > 0 then return w, h end
  return 5000, 3333
end
local function dist(a, b) return math.sqrt((a.mx - b.mx) ^ 2 + (a.my - b.my) ^ 2) end
local function shorten(t)
  local n = #t
  for _ = 1, 40 do
    local better = false
    for i = 1, n - 1 do
      for j = i + 1, n do
        local a, b, c, e = t[i], t[i + 1], t[j], t[j % n + 1]
        if a ~= e and dist(a, c) + dist(b, e) < dist(a, b) + dist(c, e) - 0.01 then
          local l, r = i + 1, j
          while l < r do t[l], t[r] = t[r], t[l]; l, r = l + 1, r - 1 end
          better = true
        end
      end
    end
    if not better then break end
  end
  local sum = 0
  for i = 1, n do sum = sum + dist(t[i], t[i % n + 1]) end
  return sum
end
local lastTour = {}
-- { étapes { x, y, n }, length (mètres), spots } ; rien s'il y a trop peu de points
local function tour(map)
  local list = pins(map)
  if #list < 6 then return nil end
  local key = map .. ":" .. list.key .. ":" .. #list
  if lastTour.key == key then return lastTour.t end
  local w, h = mapSize(map)
  -- Points rangés par cases de la taille d'une étape : les voisins ne se cherchent que dans les neuf cases autour
  local left, groups, cells = {}, {}, {}
  for i, p in ipairs(list) do
    local a = { i = i, mx = p.x / 100 * w, my = p.y / 100 * h }
    a.cx, a.cy = math.floor(a.mx / REACH), math.floor(a.my / REACH)
    local c = a.cx * 4096 + a.cy
    cells[c] = cells[c] or {}
    table.insert(cells[c], a)
    left[i] = a
  end
  for _, a in ipairs(left) do
    a.near = {}
    for x = a.cx - 1, a.cx + 1 do
      for y = a.cy - 1, a.cy + 1 do
        for _, b in ipairs(cells[x * 4096 + y] or {}) do
          if (a.mx - b.mx) ^ 2 + (a.my - b.my) ^ 2 < REACH * REACH then a.near[#a.near + 1] = b end
        end
      end
    end
    a.c = #a.near
  end
  -- L'endroit qui a le plus de voisins d'abord, puis le suivant parmi ceux qui restent
  while #groups < STOPS do
    local best, count = nil, 0
    for _, a in ipairs(left) do if not a.gone and a.c > count then best, count = a, a.c end end
    if not best then break end
    local taken = {}
    for _, b in ipairs(best.near) do if not b.gone then taken[#taken + 1] = b end end
    table.sort(taken, function(a, b) return a.i < b.i end)
    local sx, sy = 0, 0
    for _, b in ipairs(taken) do
      sx, sy, b.gone = sx + b.mx, sy + b.my, true
      for _, o in ipairs(b.near) do o.c = o.c - 1 end
    end
    groups[#groups + 1] = { mx = sx / count, my = sy / count, n = count }
  end
  -- Au plus proche voisin, pour partir d'une boucle raisonnable
  local t = { table.remove(groups, 1) }
  while #groups > 0 do
    local from, k, d = t[#t], nil, nil
    for i, g in ipairs(groups) do
      local x = dist(g, from)
      if not d or x < d then k, d = i, x end
    end
    t[#t + 1] = table.remove(groups, k)
  end
  local length = shorten(t)
  for _ = 1, 30 do
    if #t <= 6 then break end
    local sum, worst, cut = 0, nil, 0
    for _, g in ipairs(t) do sum = sum + g.n end
    for i, g in ipairs(t) do
      local a, b = t[(i - 2) % #t + 1], t[i % #t + 1]
      local extra = (dist(a, g) + dist(g, b) - dist(a, b)) / g.n
      if extra > cut then worst, cut = i, extra end
    end
    if cut < 1.9 * length / sum then break end
    table.remove(t, worst)
    length = shorten(t)
  end
  local out = { map = map, length = length, spots = 0 }
  for i, g in ipairs(t) do out[i] = { x = g.mx / w * 100, y = g.my / h * 100, n = g.n }; out.spots = out.spots + g.n end
  lastTour.key, lastTour.t = key, out
  return out
end
ns._GatherTour = tour -- (tests)

-- Suivre la tournée : la flèche mène d'une étape à la suivante
local follow
local function goStep()
  local s = follow.t[follow.i]
  ns.GoTo(follow.t.map, s.x, s.y, string.format(ns.Tr("Tournée : étape %d sur %d"), follow.done + 1, #follow.t))
  follow.label = ns.GoLabel
end
local function stopFollow(quiet)
  if not follow then return end
  if follow.tick then follow.tick:Cancel() end
  local stillMine = follow.label and follow.label == ns.GoLabel
  follow = nil
  if stillMine and C_Map and C_Map.ClearUserWaypoint then pcall(C_Map.ClearUserWaypoint) end
  if not quiet then drawMap() end
end
local function startFollow(map)
  stopFollow(true)
  local t = tour(map)
  if not t then return end
  local first, d, x, y = 1, nil, nil, nil
  if myZone() == map then x, y = myXY(map) end
  if x then for i, s in ipairs(t) do local e = near(s.x, s.y, x, y); if not d or e < d then first, d = i, e end end end
  follow = { t = t, i = first, done = 0 }
  goStep()
  follow.tick = C_Timer.NewTicker(1, function()
    if not follow then return end
    if follow.label ~= ns.GoLabel then return stopFollow() end -- (un autre repère a pris la place)
    if myZone() ~= map then return end
    local px, py = myXY(map)
    if not px then return end
    local w, h = mapSize(map)
    local s = follow.t[follow.i]
    if ((px - s.x) / 100 * w) ^ 2 + ((py - s.y) / 100 * h) ^ 2 < 45 * 45 then
      follow.i, follow.done = follow.i % #follow.t + 1, (follow.done + 1) % #follow.t
      goStep()
    end
  end)
  drawMap()
end
ns._GatherFollow = { start = startFollow, stop = stopFollow, get = function() return follow end } -- (tests)

---------------------------------------------------------------------------
-- Dessins : un disque sombre et, dessus, l'icône ronde de ce qu'on y récolte
---------------------------------------------------------------------------
local iconOf = {}
local function icon(i)
  if not iconOf[i] then iconOf[i] = ask(C_Item and C_Item.GetItemIconByID, ns.NODES[i][3]) or "Interface\\Icons\\INV_Misc_QuestionMark" end
  return iconOf[i]
end
local function round(tex) if tex.SetMask then pcall(tex.SetMask, tex, ROUND) end end
local function newSpot(parent)
  local s = { back = parent:CreateTexture(nil, "ARTWORK", nil, 1), tex = parent:CreateTexture(nil, "ARTWORK", nil, 2) }
  s.back:SetTexture(DOT); s.back:SetVertexColor(0.05, 0.06, 0.08)
  round(s.tex)
  return s
end
-- Opacité des points (choisie dans la liste du bouton de la carte) : carte du monde et minicarte, chacune la sienne
local ALPHAS = { 1, 0.75, 0.5, 0.25 }
local function spotAlpha(where) return tonumber(choices()[where == "mini" and "aMini" or "aMap"]) or 1 end
local function nextAlpha(where)
  local k, cur = where == "mini" and "aMini" or "aMap", spotAlpha(where)
  for i, a in ipairs(ALPHAS) do if math.abs(a - cur) < 0.01 then choices()[k] = ALPHAS[i % #ALPHAS + 1]; return end end
  choices()[k] = 1
end
local function paintSpot(s, node, alpha)
  if s.node ~= node then s.node = node; s.tex:SetTexture(icon(node)) end
  if s.alpha ~= alpha then s.alpha = alpha; s.tex:SetAlpha(alpha); s.back:SetAlpha(alpha * 0.9) end
end
local function showSpot(s, on) if s.on ~= on then s.on = on; s.tex:SetShown(on); s.back:SetShown(on) end end
local function moveSpot(s, to, at, x, y)
  s.back:ClearAllPoints(); s.back:SetPoint("CENTER", to, at, x, y)
  s.tex:ClearAllPoints(); s.tex:SetPoint("CENTER", to, at, x, y)
end

---------------------------------------------------------------------------
-- Carte du monde
---------------------------------------------------------------------------
local layer, spots, lines, shown = nil, {}, {}, nil
local button, panel
local function canvasOf() return WorldMapFrame and WorldMapFrame.ScrollContainer and WorldMapFrame.ScrollContainer.Child end
local function zoomOf()
  local z = WorldMapFrame.GetCanvasScale and WorldMapFrame:GetCanvasScale()
  return num(z) and z > 0 and z or 1
end
-- Taille constante à l'écran, quel que soit le zoom
local function placeSpots()
  if not (layer and shown) then return end
  local c, z = canvasOf(), zoomOf()
  local w, h = c:GetWidth(), c:GetHeight()
  for k, p in ipairs(shown) do
    local s = spots[k]
    s.back:SetSize(15 / z, 15 / z); s.tex:SetSize(12.5 / z, 12.5 / z)
    moveSpot(s, layer, "TOPLEFT", (p.dx or p.x) / 100 * w, -(p.dy or p.y) / 100 * h)
  end
  local t = shown.tour
  for k = 1, t and #t or 0 do
    local l, a, b = lines[k], t[k], t[k % #t + 1]
    l:SetThickness(2.5 / z)
    l:SetStartPoint("TOPLEFT", layer, (a.dx or a.x) / 100 * w, -(a.dy or a.y) / 100 * h)
    l:SetEndPoint("TOPLEFT", layer, (b.dx or b.x) / 100 * w, -(b.dy or b.y) / 100 * h)
  end
end

local function skillColor(need, rank)
  if rank < need then return 1, 0.3, 0.25 end
  if rank < need + 25 then return 1, 0.5, 0.25 end
  if rank < need + 50 then return 1, 1, 0.2 end
  if rank < need + 100 then return 0.35, 0.8, 0.35 end
  return 0.62, 0.62, 0.65
end
local function skillLine(tt, n)
  local rank = myRanks()[n[1]] or 0
  local r, g, b = skillColor(n[2], rank)
  tt:AddLine(string.format(ns.Tr(n[1] == HERBS and "Herboristerie %d (toi : %d)" or "Minage %d (toi : %d)"), n[2], rank), r, g, b)
end
local function ago(s) return s < 90 and ns.Tr("Récolté à l'instant") or string.format(ns.Tr("Récolté il y a %d min"), math.floor(s / 60 + 0.5)) end
local function spotTip(p)
  local tt = GameTooltip
  tt:SetOwner(layer, "ANCHOR_CURSOR")
  for _, i in ipairs(p.nodes) do
    local n = ns.NODES[i]
    local v = ns:AHValue(n[3])
    tt:AddDoubleLine("|T" .. icon(i) .. ":15:15:0:0:64:64:5:59:5:59|t " .. nodeName(i), v and ns.MoneyShort(v) or "", 1, 0.82, 0, 1, 1, 1)
    skillLine(tt, n)
  end
  local t = takenSince(shown.map, p)
  if t then tt:AddLine(ago(t), 0.55, 0.55, 0.6) end
  tt:Show()
end
-- La souris sur un point : lue sur la carte, aucun point ne l'arrête
local hot
local function hover()
  if not shown then return end
  local box, found = WorldMapFrame.ScrollContainer, nil
  if box:IsMouseOver() and not (panel and panel:IsShown() and panel:IsMouseOver()) and not (button and button:IsMouseOver()) then
    local c = canvasOf()
    local x, y = GetCursorPosition()
    local s, left, top = c:GetEffectiveScale(), c:GetLeft(), c:GetTop()
    if num(x) and num(left) and num(top) and num(s) and s > 0 then
      local w, h = c:GetWidth(), c:GetHeight()
      x, y = x / s - left, top - y / s
      local best = (8 / zoomOf()) ^ 2
      for _, p in ipairs(shown) do
        local d = ((p.dx or p.x) / 100 * w - x) ^ 2 + ((p.dy or p.y) / 100 * h - y) ^ 2
        if d < best then found, best = p, d end
      end
    end
  end
  if found == hot then return end
  if found then
    -- (un repère du jeu ou de FORGEVER garde son infobulle)
    if GameTooltip:IsShown() and not GameTooltip:IsOwned(layer) then return end
    hot = found; spotTip(found)
  else
    hot = nil
    if GameTooltip:IsOwned(layer) then GameTooltip:Hide() end
  end
end
ns._GatherHover = hover -- (tests)

local function active() return ns:ConfortOn("gatherMap") and (myRanks()[HERBS] or myRanks()[MINES]) and true or false end
local paintPanel
local mark -- (carte d'un seul tenant : retient la zone au centre de sa vue — CarteOpenMap.lua)
function drawMap()
  local c = canvasOf()
  local map = WorldMapFrame and WorldMapFrame:IsShown() and num(WorldMapFrame:GetMapID())
  -- Carte d'un seul tenant à l'écran (27/12/2026) : la carte du jeu dessous n'est plus la zone. Les points de la zone
  -- au centre de sa vue (sinon de celle où tu es), posés à leur place sur sa carte.
  local host, bridge = nil, ns.MapBridge
  if mark then mark() end
  if map and bridge and ns.NODE_SPOTS[map] == nil then
    for _, zone in ipairs(bridge.zones(map)) do
      if not host and ns.NODE_SPOTS[zone] then host, map = map, zone end
    end
  end
  local on = c and map and active() and ns.NODE_SPOTS[map] ~= nil
  shown, hot = nil, nil
  if on then
    if not layer then
      layer = CreateFrame("Frame", nil, c)
      layer:SetAllPoints(c)
      local wait = 0
      layer:SetScript("OnUpdate", function(_, e) wait = wait + e; if wait > 0.06 then wait = 0; hover() end end)
      layer:SetScript("OnHide", function() if GameTooltip:IsOwned(layer) then GameTooltip:Hide() end; hot = nil end)
    end
    -- (sous nos autres repères ; sur la carte d'un seul tenant, au-dessus de son dessin)
    layer:SetFrameLevel(math.max(1, (ns.MapPinLevel and ns.MapPinLevel() or 2017) - (host and 0 or 2)))
    local all = pins(map)
    -- (carte d'un seul tenant : chaque point à sa place convertie ; la liste de la zone est gardée d'une fois sur
    -- l'autre, on n'y retire rien : ceux qui n'ont pas de place restent hors de la liste montrée)
    shown = all
    if host then
      shown = {}
      for _, p in ipairs(all) do
        local x, y = bridge.place(map, p.x / 100, p.y / 100, host)
        p.dx, p.dy = x and y and x * 100 or nil, x and y and y * 100 or nil
        if p.dx then shown[#shown + 1] = p end
      end
    else for _, p in ipairs(all) do p.dx, p.dy = nil, nil end end
    shown.map, shown.tour = map, choices().tour and tour(map) or nil
    -- (la tournée est gardée d'une fois sur l'autre : on n'y retire rien ; une étape sans place, pas de tracé)
    for _, p in ipairs(shown.tour or {}) do
      p.dx, p.dy = nil, nil
      if host then
        local x, y = bridge.place(map, p.x / 100, p.y / 100, host)
        if x and y then p.dx, p.dy = x * 100, y * 100 else shown.tour = nil break end
      end
    end
    for k, p in ipairs(shown) do
      local s = spots[k]
      if not s then s = newSpot(layer); spots[k] = s end
      paintSpot(s, p.nodes[1], (faded(map, p) and 0.3 or 1) * spotAlpha("map")); showSpot(s, true)
    end
    for k = 1, shown.tour and #shown.tour or 0 do
      if not lines[k] then lines[k] = layer:CreateLine(nil, "ARTWORK", nil, 0); lines[k]:SetColorTexture(1, 0.82, 0.2, 0.75) end
      lines[k]:Show()
    end
    placeSpots()
  end
  if layer then layer:SetShown(shown ~= nil) end
  for k = (shown and #shown or 0) + 1, #spots do showSpot(spots[k], false) end
  for k = (shown and shown.tour and #shown.tour or 0) + 1, #lines do lines[k]:Hide() end
  paintPanel(on and map or nil)
end
function ns._GatherShown() return shown end -- (tests)

---------------------------------------------------------------------------
-- Bouton rond sur la carte, et sa liste : ce qui pousse ici, à cocher ; la tournée en bas
---------------------------------------------------------------------------
local W, ROW = 262, 20
local function pick(self, mouse)
  local c, list = choices(), zoneNodes(panel.map)
  if mouse == "RightButton" then -- seulement celui-ci ; une deuxième fois : comme au départ
    local alone = wanted(self.i)
    for _, z in ipairs(list) do if z.i ~= self.i and wanted(z.i) then alone = false end end
    if only then only = not alone and { [self.i] = true } or nil
    else for _, z in ipairs(list) do if alone then c[z.i] = nil else c[z.i] = z.i == self.i end end end
  elseif only then only[self.i] = not only[self.i] or nil
  else c[self.i] = not wanted(self.i) end
  drawMap(); setupMini()
end
local function rowTip(self)
  GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
  GameTooltip:AddLine(nodeName(self.i), 1, 0.82, 0)
  skillLine(GameTooltip, ns.NODES[self.i])
  GameTooltip:AddLine(string.format(ns.Tr("%d endroits possibles ici"), self.count), 1, 1, 1)
  ns.TrAdd(GameTooltip, "Clic : afficher ou cacher. Clic droit : seulement celui-ci.", 0.55, 0.55, 0.6, true)
  GameTooltip:Show()
end
local function panelRow(k)
  local r = panel.rows[k]
  if r then return r end
  r = CreateFrame("Button", nil, panel)
  r:SetSize(W - 16, ROW); r:SetPoint("TOPLEFT", 8, -32 - (k - 1) * ROW)
  r:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  r.hl = r:CreateTexture(nil, "HIGHLIGHT"); r.hl:SetAllPoints(); r.hl:SetColorTexture(1, 1, 1, 0.08)
  r.check = r:CreateTexture(nil, "ARTWORK"); r.check:SetSize(12, 12); r.check:SetPoint("LEFT", 2, 0); r.check:SetTexture(CHECK)
  r.icon = r:CreateTexture(nil, "ARTWORK"); r.icon:SetSize(16, 16); r.icon:SetPoint("LEFT", 18, 0); round(r.icon)
  r.name = ns.GameText(r, "medium", 12); r.name:SetPoint("LEFT", 39, 0); r.name:SetPoint("RIGHT", -78, 0)
  r.price = ns.GameText(r, "medium", 12); r.price:SetPoint("RIGHT", -2, 0); r.price:SetJustifyH("RIGHT")
  r:SetScript("OnClick", pick); r:SetScript("OnEnter", rowTip); r:SetScript("OnLeave", function() GameTooltip:Hide() end)
  panel.rows[k] = r
  return r
end
local function textButton(parent, w)
  local b = CreateFrame("Button", nil, parent)
  b:SetSize(w, 22)
  b.bg = b:CreateTexture(nil, "BACKGROUND"); b.bg:SetAllPoints(); b.bg:SetColorTexture(1, 0.82, 0, 0.14)
  b.hl = b:CreateTexture(nil, "HIGHLIGHT"); b.hl:SetAllPoints(); b.hl:SetColorTexture(1, 0.82, 0, 0.16)
  b.text = ns.GameText(b, "medium", 12); b.text:SetPoint("CENTER"); b.text:SetJustifyH("CENTER")
  return b
end
local function makePanel()
  panel = CreateFrame("Frame", "WFOGatherPanel", WorldMapFrame.ScrollContainer, "TooltipBackdropTemplate")
  if ns.Theme and ns.Theme.panel then ns.Theme.panel(panel) end -- (style Battle.net)
  panel:SetWidth(W); panel:SetFrameStrata("HIGH"); panel:SetFrameLevel(512); panel:EnableMouse(true)
  panel.rows = {}
  panel.title = ns.GameText(panel, "bold", 14); panel.title:SetPoint("TOPLEFT", 10, -10); panel.title:SetTextColor(0.97, 0.975, 0.985)
  panel.title:SetText("Herbes et minerais")
  panel.info = ns.GameText(panel, "medium", 12); panel.info:SetTextColor(0.8, 0.8, 0.84)
  panel.tour = textButton(panel, (W - 26) / 2)
  panel.tour:SetScript("OnClick", function()
    local c = choices()
    c.tour = not c.tour or nil
    if not c.tour then stopFollow(true) end
    drawMap()
  end)
  panel.go = textButton(panel, (W - 26) / 2)
  panel.go:SetScript("OnClick", function() if follow then stopFollow() else startFollow(panel.map) end end)
  -- Opacité des points : un clic passe à la suivante (100, 75, 50, 25 %)
  panel.aMap = textButton(panel, (W - 26) / 2)
  panel.aMap:SetScript("OnClick", function() nextAlpha("map"); drawMap() end)
  panel.aMini = textButton(panel, (W - 26) / 2)
  for _, b in ipairs({ panel.aMap, panel.aMini }) do b.bg:Hide(); b.text:SetTextColor(0.62, 0.64, 0.7) end -- (réglage discret : du texte seul)
  panel.aMini:SetScript("OnClick", function() nextAlpha("mini"); setupMini(); drawMap() end)
end
function paintPanel(map)
  if button then button:SetShown(map ~= nil) end
  local open = map and button and (choices().open or only)
  if not open then if panel then panel:Hide() end return end
  if not panel then makePanel() end
  panel.map = map
  panel:ClearAllPoints(); panel:SetPoint("TOPLEFT", button, "BOTTOMLEFT", 0, -5)
  local list, c = zoneNodes(map), choices()
  for k, z in ipairs(list) do
    local r, on, n = panelRow(k), wanted(z.i), ns.NODES[z.i]
    r.i, r.count = z.i, z.n
    r.check:SetShown(on); r.icon:SetTexture(icon(z.i)); r.icon:SetAlpha(on and 1 or 0.4)
    ns.SetShownText(r.name, nodeName(z.i))
    if on then r.name:SetTextColor(skillColor(n[2], myRanks()[n[1]] or 0)) else r.name:SetTextColor(0.5, 0.5, 0.53) end
    local v = ns:AHValue(n[3])
    ns.SetShownText(r.price, v and ns.MoneyShort(v) or ""); r.price:SetAlpha(on and 1 or 0.45)
    r:Show()
  end
  for k = #list + 1, #panel.rows do panel.rows[k]:Hide() end
  local y = -36 - #list * ROW
  local t = c.tour and tour(map)
  panel.info:ClearAllPoints(); panel.info:SetPoint("TOPLEFT", 10, y - 2)
  if t then
    local km = ns.LANG == "en" and string.format("%.1f mi", t.length / 1760) or (string.format("%.1f km", t.length / 1000):gsub("%.", ","))
    panel.info:SetText(string.format(ns.Tr("Tournée : %s pour %d endroits"), km, t.spots)); y = y - 20
  elseif c.tour then panel.info:SetText("Trop peu de points pour une tournée."); y = y - 20
  else panel.info:SetText("") end
  panel.tour:ClearAllPoints(); panel.tour:SetPoint("TOPLEFT", 10, y - 4)
  panel.tour.text:SetText(c.tour and "Cacher la tournée" or "Tracer une tournée")
  panel.go:ClearAllPoints(); panel.go:SetPoint("LEFT", panel.tour, "RIGHT", 6, 0)
  panel.go:SetShown(t and true or false)
  panel.go.text:SetText(follow and "Arrêter" or "Me guider")
  y = y - 28
  panel.aMap:ClearAllPoints(); panel.aMap:SetPoint("TOPLEFT", 10, y - 4)
  panel.aMap.text:SetText(string.format(ns.Tr("Carte : %d %%"), math.floor(spotAlpha("map") * 100 + 0.5)))
  panel.aMini:ClearAllPoints(); panel.aMini:SetPoint("LEFT", panel.aMap, "RIGHT", 6, 0)
  panel.aMini.text:SetText(string.format(ns.Tr("Minicarte : %d %%"), math.floor(spotAlpha("mini") * 100 + 0.5)))
  panel:SetHeight(-y + 36)
  panel:Show()
end

local function placeButton()
  if not button then return end
  button:ClearAllPoints()
  local logo = ns._MapButton
  if logo and logo:IsShown() then button:SetPoint("LEFT", logo, "RIGHT", 6, 0) else button:SetPoint("TOPLEFT", WorldMapFrame.ScrollContainer, "TOPLEFT", 8, -8) end
end
local function makeButton()
  if button then return end
  button = CreateFrame("Button", "WFOGatherButton", WorldMapFrame.ScrollContainer)
  button:SetSize(26, 26); button:SetFrameStrata("HIGH"); button:SetFrameLevel(510)
  button.back = button:CreateTexture(nil, "BACKGROUND"); button.back:SetAllPoints(); button.back:SetTexture(DOT); button.back:SetVertexColor(0.85, 0.66, 0.2)
  button.tex = button:CreateTexture(nil, "ARTWORK"); button.tex:SetPoint("TOPLEFT", 1.5, -1.5); button.tex:SetPoint("BOTTOMRIGHT", -1.5, 1.5); round(button.tex)
  button.hl = button:CreateTexture(nil, "HIGHLIGHT"); button.hl:SetAllPoints(); button.hl:SetTexture(DOT); button.hl:SetVertexColor(1, 1, 1, 0.2)
  button:SetScript("OnClick", function()
    local c = choices()
    if only then only, c.open = nil, nil; setupMini() else c.open = not c.open or nil end
    drawMap()
  end)
  button:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    ns.TrAdd(GameTooltip, "Herbes et minerais", 1, 0.82, 0)
    ns.TrAdd(GameTooltip, "Clic : choisir ce qui s'affiche, tracer une tournée", 0.8, 0.8, 0.85)
    GameTooltip:Show()
  end)
  button:SetScript("OnLeave", function() GameTooltip:Hide() end)
  ns._GatherButton = button
end
-- Depuis le guide des métiers : où trouver cet objet { carte, numéro } ; ta zone d'abord, sinon la plus fournie à ta portée
function ns.GatherFind(item)
  local here, best, most = myZone(), nil, 0
  for i, n in ipairs(ns.NODES) do
    if n[3] == item and myRanks()[n[1]] then
      if here and ns.NODE_SPOTS[here] and #points(here, i) >= 8 then return here, i end
      for map in pairs(ns.NODE_SPOTS) do
        local lo = ns.ZoneLevels and ns.ZoneLevels(map) or 0
        local c = #points(map, i) * (lo <= (num(ask(UnitLevel, "player")) or 60) + 2 and 1 or 0.1)
        if c > most or (c == most and best and map < best[1]) then best, most = { map, i }, c end
      end
    end
  end
  if best then return best[1], best[2] end
end
-- Ouvre la carte de cette zone avec seulement ces herbes ou filons ; sans zone : là où l'objet se trouve
function ns.GatherShow(map, item, nodes)
  if ns.Restricted() then ns.Notice("En combat, l'addon ne peut pas changer la carte.") return end
  if item then local m, i = ns.GatherFind(item); map, nodes = map or m, i and { i } or nil end
  if not (map and nodes) then return end
  if not ns:ConfortOn("gatherMap") then ns:SetConfort("gatherMap", true) end
  ask(C_Map and C_Map.OpenWorldMap, map)
  only = {}
  for _, i in ipairs(nodes) do only[i] = true end
  drawMap(); setupMini()
end
local function openMap()
  if active() then
    makeButton()
    button.tex:SetTexture(myRanks()[HERBS] and "Interface\\Icons\\Trade_Herbalism" or "Interface\\Icons\\Trade_Mining")
    placeButton()
    C_Timer.After(0.25, placeButton) -- (le bouton FORGEVER se range un instant après l'ouverture)
  end
  drawMap()
end
local hooked = false
local function hookMap()
  if hooked or not (WorldMapFrame and WorldMapFrame.ScrollContainer) then return end
  hooked = true
  WorldMapFrame:HookScript("OnShow", openMap)
  WorldMapFrame:HookScript("OnHide", function() if only then only = nil; setupMini() end end)
  hooksecurefunc(WorldMapFrame, "OnMapChanged", function() drawMap() end)
  if ns.MapBridge then mark = ns.MapBridge.watch(function() drawMap() end, active) end
  hooksecurefunc(WorldMapFrame, "OnCanvasScaleChanged", function() placeSpots() end)
end

---------------------------------------------------------------------------
-- Minicarte : les points autour de toi, en mètres ; rien n'est recalculé tant que tu ne bouges pas
---------------------------------------------------------------------------
local mini, dots, area = nil, {}, nil
local function corner(map, x, y)
  if not (C_Map and C_Map.GetWorldPosFromMapPos and CreateVector2D) then return nil end
  local ok, _, p = pcall(function() return C_Map.GetWorldPosFromMapPos(map, CreateVector2D(x, y)) end)
  if not (ok and type(p) == "table") then return nil end
  local n, w
  if p.GetXY then n, w = p:GetXY() else n, w = p.x, p.y end
  if num(n) and num(w) then return n, w end
end
ns._WorldCorner = corner -- (aussi pour les recettes sur la minicarte, ConfortLieux.lua)
-- Les points de ta zone, avec leur place dans le monde (nord, ouest)
local function readArea()
  area = nil
  if yes(ask(IsInInstance)) then return end
  local map = myZone()
  if not (map and ns.NODE_SPOTS[map]) then return end
  local n0, w0 = corner(map, 0, 0)
  local n1, w1 = corner(map, 1, 1)
  if not (n0 and n1) then return end
  local l = pins(map)
  for _, p in ipairs(l) do p.n, p.w = n0 + p.y / 100 * (n1 - n0), w0 + p.x / 100 * (w1 - w0) end
  area = { map = map, list = l }
end
local last = {}
local function tickMini(force)
  if not area then return end
  local n, w = ask(UnitPosition, "player")
  local radius = num(ask(C_Minimap and C_Minimap.GetViewRadius))
  if not (num(n) and num(w) and radius and radius > 0) then for _, d in ipairs(dots) do showSpot(d, false) end return end
  local turn = ns.ConfortGetCVar("rotateMinimap") == "1" and num(ask(GetPlayerFacing)) or 0
  if not force and last.n == n and last.w == w and last.r == radius and last.t == turn then return end
  last.n, last.w, last.r, last.t = n, w, radius, turn
  local half = (Minimap:GetWidth() or 140) / 2
  local cos, sin = math.cos(turn), math.sin(turn)
  local square = _G.GetMinimapShape and ask(_G.GetMinimapShape) == "SQUARE"
  local k, t, edge = 0, now(), radius * 0.93
  local reach = square and radius * 1.42 or radius
  for _, p in ipairs(area.list) do
    local e, u = w - p.w, p.n - n -- mètres vers l'est, vers le nord
    if e < reach and e > -reach and u < reach and u > -reach then
      local d = e * e + u * u
      if d < 625 then p.seen = t end
      local x, y = e * cos + u * sin, u * cos - e * sin
      local inside = square and math.abs(x) < edge and math.abs(y) < edge or not square and d < edge * edge
      if inside then
        k = k + 1
        local s = dots[k]
        if not s then
          s = newSpot(mini)
          s.back:SetSize(13, 13); s.tex:SetSize(11, 11)
          dots[k] = s
        end
        paintSpot(s, p.nodes[1], (faded(area.map, p) and 0.35 or 1) * spotAlpha("mini"))
        moveSpot(s, Minimap, "CENTER", x / radius * half, y / radius * half)
        showSpot(s, true)
      end
    end
  end
  for i = k + 1, #dots do showSpot(dots[i], false) end
end
ns._GatherMini = { tick = tickMini, dots = dots, area = function() return area end } -- (tests)
function setupMini()
  local want = active() and ns:ConfortOn("gatherMini") and Minimap ~= nil
  if want and not mini then
    mini = CreateFrame("Frame", nil, Minimap)
    mini:SetAllPoints(Minimap)
    local wait = 0
    mini:SetScript("OnUpdate", function(_, e) wait = wait + e; if wait > 0.05 then wait = 0; tickMini() end end)
  end
  if mini then mini:SetShown(want) end
  if want then readArea(); tickMini(true) else area = nil end
  if not area then for _, d in ipairs(dots) do showSpot(d, false) end end
end

---------------------------------------------------------------------------
ns.ConfortWhen("gatherMap", function(on)
  ranks = nil
  if on then hookMap() else stopFollow(true) end
  setupMini()
  if WorldMapFrame and WorldMapFrame:IsShown() then openMap() end
end)
ns.ConfortWhen("gatherMini", function() setupMini() end)
ns.ConfortEvent("gatherMap", "ADDON_LOADED", function(_, name) if name == "Blizzard_WorldMap" then hookMap() end end)
local soon = false
ns.ConfortEvent("gatherMap", { "SKILL_LINES_CHANGED", "ZONE_CHANGED_NEW_AREA", "ZONE_CHANGED", "ZONE_CHANGED_INDOORS", "PLAYER_ENTERING_WORLD" }, function(event)
  if event == "SKILL_LINES_CHANGED" then ranks = nil end
  if soon then return end
  soon = true
  C_Timer.After(1, function() soon = false; if ns:ConfortOn("gatherMap") then setupMini() end end)
end)
