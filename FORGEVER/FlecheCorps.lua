local _, ns = ...

-- FORGEVER — La flèche te ramène à ton corps (30/12/2026 : « fais tout cela, mais vraiment pro »).
-- En fantôme, la flèche vise ton corps d'elle-même, avant toute autre destination (jusqu'ici il fallait que le jeu le
-- suive déjà). Après une mort en donjon, ton corps est à l'intérieur : la flèche te ramène à l'entrée du donjon, et
-- quand il en a plusieurs (Stratholme, Uldaman, le mont Rochenoire, Hache-Tripes), à celle de l'aile où tu es tombé,
-- ou sinon à la plus proche.
-- Le donjon où tu es mort est noté au moment de la mort (dehors, le jeu ne le dit plus) et gardé d'une session à
-- l'autre ; il s'efface dès que tu revis ou que tu rentres dans une instance.
--   ns.ArrowCorpse() → la destination { key, map, x, y, name, sub, walk }, ou nil (vivant, coupé, lieu inconnu)

ns.ConfortDefine("carte", "Flèche vers ta destination", {
  { key = "arrowCorpse", parent = "arrow", label = "Te ramener à ton corps",
    desc = "En fantôme, la flèche te mène à ton corps. Après une mort en donjon, elle te ramène à son entrée, celle de l'aile où tu es tombé.", def = true },
}, 45)

local function num(v) return ns.isNum(v) and v or nil end
local function ask(f, ...)
  if type(f) ~= "function" then return nil end
  local ok, a, b, c, d = pcall(f, ...)
  if ok then return a, b, c, d end
end
local function yes(v) return v ~= nil and not (issecretvalue and issecretvalue(v)) and v and true or false end
local function note() return ns.ConfortChar().corpse end
local function forget() ns.ConfortChar().corpse = nil end

-- Les entrées d'un donjon (LieuxData.lua) : celles de l'aile d'abord, sinon toutes celles du donjon
local function wingOf(id) return id > 9000000 and math.floor((id - 9000000) / 10) or nil end
local function entrances(parent, wing)
  local exact, all = {}, {}
  for _, d in ipairs(ns.LIEUX and ns.LIEUX.entrees or {}) do
    local mine, sure = false, false
    for i = 4, #d do
      if wing and d[i] == wing then sure = true end
      if d[i] == parent or d[i] == wing or (parent and wingOf(d[i]) == parent) then mine = true end
    end
    if sure then exact[#exact + 1] = d end
    if mine then all[#all + 1] = d end
  end
  return #exact > 0 and exact or all
end
-- La plus proche de toi ; sur un autre continent (ou sans position) : la première
local function nearest(list)
  local F = ns._Fleche
  local n, w, _, c = ask(UnitPosition, "player")
  local best, bd
  for _, d in ipairs(list) do
    local dc, dn, dw = nil, nil, nil
    if F and num(n) and num(w) then dc, dn, dw = F.world(d[1], d[2] / 100, d[3] / 100) end
    if dc and dc == c then
      local dist = (dn - n) ^ 2 + (dw - w) ^ 2
      if not bd or dist < bd then best, bd = d, dist end
    end
  end
  return best or list[1]
end

function ns.ArrowCorpse()
  if not ns:ConfortOn("arrowCorpse") or not yes(ask(UnitIsGhost, "player")) then return nil end
  local name = ns.FrEn("Ton corps", "Your corpse")
  -- Mort en donjon : son entrée
  local c = note()
  if type(c) == "table" and (num(c.parent) or num(c.wing)) then
    local d = nearest(entrances(num(c.parent), num(c.wing)))
    if d then
      local zone = ns.ZoneName and ns.ZoneName(num(c.parent) or 0)
      return { key = string.format("corpsD%d:%d:%d", d[1], math.floor(d[2] * 10), math.floor(d[3] * 10)), map = d[1], x = d[2] / 100, y = d[3] / 100,
        name = name, sub = zone and ns.FrEn("Entrée : " .. zone, "Entrance: " .. zone) or ns.FrEn("À l'entrée du donjon", "At the dungeon entrance"), walk = true, dungeon = true }
    end
  end
  -- Mort dehors : là où le jeu montre ton corps, sur ta zone puis sur le continent
  local F = ns._Fleche
  local zone = num(ask(C_Map and C_Map.GetBestMapForUnit, "player"))
  zone = zone and F and F.zoneOf(zone) or zone
  local maps = { zone }
  local info = zone and ask(C_Map and C_Map.GetMapInfo, zone)
  if type(info) == "table" and num(info.parentMapID) and info.parentMapID > 0 then maps[2] = info.parentMapID end
  for _, map in ipairs(maps) do
    local p = ask(C_DeathInfo and C_DeathInfo.GetCorpseMapPosition, map)
    local x, y
    if type(p) == "table" then if p.GetXY then x, y = ask(p.GetXY, p) else x, y = p.x, p.y end end
    if num(x) and num(y) and x >= 0 and x <= 1 and y >= 0 and y <= 1 and not (x == 0 and y == 0) then
      return { key = "corps", map = map, x = x, y = y, name = name, walk = true }
    end
  end
end

local function again() if ns._Fleche then C_Timer.After(0.3, function() pcall(ns._Fleche.refresh, true) end) end end
ns.ConfortEvent("arrowCorpse", { "PLAYER_DEAD", "PLAYER_ALIVE", "PLAYER_UNGHOST", "PLAYER_ENTERING_WORLD" }, function(event)
  local inside = yes(ask(IsInInstance))
  if event == "PLAYER_DEAD" then
    if inside then
      local parent = ns.HereInstance and num((ns.HereInstance()))
      local st = ns._DungeonState
      local wing = st and num(st.zid) or nil
      if parent or wing then ns.ConfortChar().corpse = { parent = parent or (wing and wingOf(wing)) or nil, wing = wing ~= parent and wing or nil } end
    else forget() end -- (mort dehors : l'ancienne note de donjon ne vaut plus)
  elseif event == "PLAYER_UNGHOST" then forget()
  elseif not yes(ask(UnitIsDeadOrGhost, "player")) then forget() -- (ramené à la vie, ou rentré vivant dans une instance)
  end
  again()
end)
ns.ConfortWhen("arrowCorpse", again)
ns._FlecheCorps = { entrances = entrances, nearest = nearest, note = note } -- (tests)
