-- FORGEVER — bancs de poissons sur la carte du monde (24/12/2026, module Rares). Des points là où un banc peut
-- apparaître (BancsData.lua, tools/gen_bancs.py : données de Classic, peu nombreuses), et là où tu en as pêché un :
-- l'addon l'apprend tout seul, au moment du butin (le jeu dit de quel objet il vient ; un banc a son numéro). Rien
-- d'automatique, rien d'envoyé. Tout est coupé tant que l'option « Bancs de poissons sur la carte » l'est.
local ADDON, ns = "FORGEVER", FORGEVER_NS -- (module Rares : la table partagée de FORGEVER, Data.lua)

local function num(v) return ns.isNum(v) and v or nil end
local NEAR = 1.5 -- (en % de carte : deux points plus proches sont le même banc)
local MAX_SEEN = 200 -- par carte

-- Sorte d'un banc : { name (anglais, jamais affiché), loot = { { id, pct } } }
local KINDS
local function kind(i)
  if not KINDS then
    KINDS = {}
    for k, d in ipairs(ns.FISH_POOL_KINDS or {}) do
      local loot = {}
      for id, pct in d[2]:gmatch("(%d+):(%d+)") do loot[#loot + 1] = { id = tonumber(id), pct = tonumber(pct) } end
      KINDS[k] = { name = d[1], loot = loot }
    end
  end
  return KINDS[i]
end
ns.FishPoolKind = kind

-- Ce que tu as pêché : WFO_DB.fishSeen[carte] = { { k = sorte, x, y, n = fois, t = dernière fois } }
local function seenStore(map, make)
  if not ns.db then return nil end
  if type(ns.db.fishSeen) ~= "table" then if not make then return nil end ns.db.fishSeen = {} end
  local l = ns.db.fishSeen[map]
  if type(l) ~= "table" then if not make then return nil end l = {}; ns.db.fishSeen[map] = l end
  return l
end
local function close(a, b, x, y) return (a - x) ^ 2 + (b - y) ^ 2 <= NEAR * NEAR end

-- Les bancs d'une carte : { { kind, x, y, seen = fois (pêché par toi), t } }, ceux des données puis les tiens ; un banc
-- des données où tu as pêché n'est compté qu'une fois (le tien)
function ns.FishPools(map)
  local out, mine, at = {}, {}, {}
  for _, s in ipairs(seenStore(map) or {}) do
    if type(s) == "table" and num(s.k) and num(s.x) and num(s.y) and kind(s.k) then mine[#mine + 1] = s end
  end
  for k, pts in ((ns.FISH_POOLS or {})[map] or ""):gmatch("(%d+):([^|]+)") do
    k = tonumber(k)
    for x, y in pts:gmatch("([%d.]+),([%d.]+)") do
      -- (plusieurs sortes possibles au même point : un seul point, qui les dit toutes ; 25/12/2026)
      local p = at[x .. "," .. y]
      if p then if p.kinds[#p.kinds] ~= k then p.kinds[#p.kinds + 1] = k end
      else p = { kind = k, kinds = { k }, x = tonumber(x), y = tonumber(y) }; at[x .. "," .. y] = p; out[#out + 1] = p end
    end
  end
  -- (chacun de tes bancs remplace le point des données le plus proche, où cette sorte peut venir, s'il est tout près)
  local also = {}
  for _, s in ipairs(mine) do
    local best, d0
    for i, p in ipairs(out) do
      local d = (p.x - s.x) ^ 2 + (p.y - s.y) ^ 2
      local same = false
      for _, k in ipairs(p.kinds) do if k == s.k then same = true end end
      if same and d <= NEAR * NEAR and (not d0 or d < d0) then best, d0 = i, d end
    end
    if best then
      -- (les autres sortes possibles à cet endroit restent dites, après la tienne)
      for _, k in ipairs(table.remove(out, best).kinds) do if k ~= s.k then also[s] = also[s] or { s.k }; table.insert(also[s], k) end end
    end
  end
  for _, s in ipairs(mine) do out[#out + 1] = { kind = s.k, kinds = also[s] or { s.k }, x = s.x, y = s.y, seen = num(s.n) or 1, t = num(s.t) } end
  return out
end

-- Tu viens de pêcher dans un banc de cette sorte, ici : noté (un banc déjà noté tout près : une fois de plus)
function ns.FishPoolNote(k, map, x, y)
  if not (kind(k) and num(map) and num(x) and num(y)) then return nil end
  local l = seenStore(map, true)
  if not l then return nil end
  for _, s in ipairs(l) do
    if type(s) == "table" and s.k == k and num(s.x) and close(s.x, s.y, x, y) then s.n, s.t = (num(s.n) or 1) + 1, time() return s end
  end
  while #l >= MAX_SEEN do table.remove(l, 1) end
  local s = { k = k, x = x, y = y, n = 1, t = time() }
  l[#l + 1] = s
  return s
end

local function myPlace()
  local ok, map = pcall(C_Map and C_Map.GetBestMapForUnit or function() end, "player")
  map = ok and num(map)
  if not map then return nil end
  local ok2, p = pcall(C_Map.GetPlayerMapPosition or function() end, map, "player")
  if not (ok2 and type(p) == "table") then return nil end
  local x, y = p.x, p.y
  if p.GetXY then x, y = p:GetXY() end
  if num(x) and num(y) and x > 0 then return map, math.floor(x * 1000 + 0.5) / 10, math.floor(y * 1000 + 0.5) / 10 end
  return nil
end

---------------------------------------------------------------------------
-- La carte
---------------------------------------------------------------------------
local WATER, MINE = { 0.35, 0.75, 1 }, { 0.4, 1, 0.85 }
local dots
local function on() return ns.db ~= nil and ns:ConfortOn("fishPools") end
-- Dans le point : l'icône du poisson qu'on y pêche (le premier de sa sorte), sinon celle de la pêche (28/12/2026)
local FISHING = "Interface\\Icons\\Trade_Fishing"
local arts = {}
local function art(p)
  local one = p.kinds and p.kinds[1] or p.kind
  local a = arts[one or 0]
  if a then return a end
  local k = one and kind(one)
  local id = k and k.loot and k.loot[1] and k.loot[1].id
  local ok, icon = false, nil
  if id and C_Item and C_Item.GetItemIconByID then ok, icon = pcall(C_Item.GetItemIconByID, id) end
  a = { icon = ok and (ns.isNum(icon) or ns.isStr(icon)) and icon or FISHING }
  arts[one or 0] = a
  return a
end
local function draw(put, map)
  if not on() then return end
  for _, p in ipairs(ns.FishPools(map)) do put({ pool = p }, p.x, p.y, p.seen and MINE or WATER, p.seen and 22 or 19, art(p)) end
end
local function tip(d)
  local p = d.pool
  if not p then return end
  GameTooltip:AddLine(ns.FrEn("Banc de poissons", "Fishing pool"), 0.45, 0.8, 1)
  -- Ce qu'on y pêche : d'abord ce dont la chance est connue. Plusieurs sortes possibles ici : une à la fois, chacune la sienne
  local kinds = p.kinds or { p.kind }
  if #kinds > 1 then GameTooltip:AddLine(ns.FrEn("L'une de ces sortes à la fois :", "One of these kinds at a time:"), 0.75, 0.75, 0.8) end
  for i, one in ipairs(kinds) do
  if i > 4 then break end
  local k, n = kind(one), 0
  for pass = 1, 2 do
    for _, l in ipairs(k and k.loot or {}) do
      if n < (#kinds > 1 and 1 or 3) and (pass == 1) == (l.pct > 0) then
        n = n + 1
        GameTooltip:AddLine("  " .. ns:ItemLinkOrName(l.id) .. (l.pct > 0 and ("  |cffb0b0b8" .. l.pct .. " %|r") or ""))
      end
    end
  end
  end
  if p.seen then
    GameTooltip:AddLine(p.seen > 1 and string.format(ns.FrEn("Tu y as pêché %d fois", "You fished here %d times"), p.seen) or ns.FrEn("Tu y as pêché", "You fished here"), 0.4, 1, 0.5)
  else
    GameTooltip:AddLine(ns.FrEn("Un banc peut apparaître ici", "A pool can appear here"), 0.75, 0.75, 0.8)
  end
end
ns._FishDots = function() return dots and dots:Shown() or {} end -- (tests)

---------------------------------------------------------------------------
-- Apprendre : au butin, l'objet d'où il vient est un banc connu
---------------------------------------------------------------------------
local done = {}
local function looted()
  if not (on() and GetLootSourceInfo and GetNumLootItems) then return end
  local okN, count = pcall(GetNumLootItems)
  for i = 1, okN and num(count) or 0 do
    local ok, guid = pcall(GetLootSourceInfo, i)
    local id = ok and ns.isStr(guid) and tonumber(guid:match("^GameObject%-%d+%-%d+%-%d+%-%d+%-(%d+)%-%x+$"))
    local k = id and (ns.FISH_POOL_IDS or {})[id]
    if k and not done[guid] then
      done[guid] = true
      local map, x, y = myPlace()
      if map and ns.FishPoolNote(k, map, x, y) and dots then dots:Draw() end
    end
  end
end
ns._FishLooted = looted -- (tests)

local ev, listening = CreateFrame("Frame"), false
ev:SetScript("OnEvent", function()
  local ok, err = pcall(looted)
  if not ok and ns.LogError then pcall(ns.LogError, ns, err) end
end)
local function refresh()
  local want = on() or false
  if want ~= listening then
    listening = want
    if want then pcall(ev.RegisterEvent, ev, "LOOT_OPENED") else pcall(ev.UnregisterEvent, ev, "LOOT_OPENED") end
  end
  if want then
    dots = dots or ns.MapDots(draw, tip, on)
    dots:Hook()
  end
  if dots then dots:Draw() end
end
ns._FishOn = function() return listening end -- (tests)
ns.ConfortWhen("fishPools", function() refresh() end)
local start = CreateFrame("Frame")
start:RegisterEvent("PLAYER_LOGIN")
start:SetScript("OnEvent", function(self) self:UnregisterAllEvents(); C_Timer.After(3, refresh) end)
