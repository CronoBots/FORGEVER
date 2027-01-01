local _, ns = ...

-- FORGEVER — Les endroits d'un objectif sur la carte (01/01/2027). La flèche mène au plus proche ; la carte du monde
-- montre tous les autres : chaque monstre, filon, plante ou marchand de l'étape, à l'icône de l'objectif.
--   · une étape à faire : son lieu, en grand ;
--   · une matière : toutes celles qui manquent, avec les monstres de la zone qui en laissent (le taux au survol) et, si tu
--     as le métier, ses filons ou ses plantes.
-- Dessin : ns.MapDots (Commun.lua). Rien ne tourne sans objectif suivi ni carte ouverte.

local G = ns.Goals
if not G then return end

ns.ConfortDefine("cadres", "Objectifs à l'écran", {
  { key = "goalsMap", parent = "goals", label = "Tous les endroits sur la carte", desc = "Sur la carte du monde : chaque endroit où faire l'étape ou trouver ce qui te manque. La flèche, elle, mène au plus proche.", def = true },
})

local function L(fr, en) return ns.FrEn(fr, en) end
local function num(v) return ns.isNum(v) and v or nil end
local function ask(f, ...)
  if type(f) ~= "function" then return nil end
  local ok, a = pcall(f, ...)
  if ok then return a end
end
local function active() return ns.db ~= nil and G.on() and ns:ConfortOn("goalsMap") and #G.list() > 0 end

-- Les endroits d'une matière sur une carte : { { x, y, name, sub } }, et la taille de leurs points
local MOBS, NODES = 6, 60
function G.spots(id, map)
  local out = {}
  for _, z in ipairs(ask(ns.FindZones, id) or {}) do
    if z.map == map and not (z.skin and not (ask(ns.MyProfessionRanks, ns) or {})[393]) then
      for i, m in ipairs(z.mobs) do
        if i > MOBS then break end
        if num(m.x) and num(m.y) and m.x > 0 and not (ns.NpcKillable and ns.NpcKillable(m.npc) == false) then
          local lvl = m.lo and m.lo > 0 and (L("Niveau ", "Level ") .. (m.hi and m.hi > m.lo and (m.lo .. "–" .. m.hi) or m.lo)) or nil
          out[#out + 1] = { x = m.x, y = m.y, name = ask(ns.NpcName, m.npc) or m.name or L("Monstre", "Monster"), level = lvl,
            how = z.skin and L("À dépecer", "Skin it") or nil, chance = m.chance }
        end
      end
    end
  end
  local g = ask(ns.GatherZones, id)
  local rank = g and num((ask(ns.MyProfessionRanks, ns) or {})[g.line])
  if rank and rank >= g.skill then
    for _, z in ipairs(g.zones) do
      if z.map == map then
        for i, p in ipairs(ask(ns.NodePoints, map, z.node) or {}) do
          if i > NODES then break end
          local x, y = num(p[1] or p.x), num(p[2] or p.y)
          if x and y then out[#out + 1] = { x = x, y = y, name = (G.itemName(id)), small = true } end
        end
      end
    end
  end
  return out
end

-- Tout ce qu'il faut poser sur une carte : { x, y, g, o, step, spot, size }
function G.mapSpots(map)
  local out, lead = {}, G.guided()
  for _, g in ipairs(G.list()) do
    if not g.done and (not G.isOff(g) or g == G.reading) then -- (sa page ouverte dans le journal : ses endroits aussi)
      local o = G.steps(g)
      local cur = o.now and o.steps[o.now]
      for _, s in ipairs(G.allSteps and G.allSteps(o) or o.steps) do
        -- (les matières se prennent dans n'importe quel ordre : toutes sont là ; une étape attend son tour)
        if not s.done and (s == cur or s.any) then
          if s.item and s.any then
            for _, p in ipairs(G.spots(s.item, map)) do out[#out + 1] = { x = p.x, y = p.y, g = g, o = o, step = s, spot = p, size = p.small and 9 or 18 } end
          end
          -- (tous les endroits connus d'une étape de quête : plantes, cristaux, camps ; le plus proche est dessiné en grand)
          for xs, ys in (s.spots and s.spots[map] or ""):gmatch("([%d%.]+),([%d%.]+)") do
            local x, y = tonumber(xs), tonumber(ys)
            if not (s.at and s.at.map == map and s.at.x == x and s.at.y == y) then out[#out + 1] = { x = x, y = y, g = g, o = o, step = s, size = 12 } end
          end
          if s.at and s.at.map == map and not (s.item and s.how == "gather") then
            out[#out + 1] = { x = s.at.x, y = s.at.y, g = g, o = o, step = s, size = (lead == g and s == cur) and 28 or 22 }
          end
        end
      end
    end
  end
  return out
end

local GOLD, WHITE = { 1, 0.82, 0.2 }, { 0.75, 0.85, 1 }
local function tip(d)
  local s = d.step
  GameTooltip:SetText(d.spot and d.spot.name or s.at and s.at.label or tostring(s.text), 1, 0.82, 0)
  if d.spot and d.spot.level then GameTooltip:AddLine(d.spot.level, 0.75, 0.75, 0.75) end
  GameTooltip:AddLine(tostring(s.text) .. (s.need and (L(" : ", ": ") .. (s.cur or 0) .. "/" .. s.need) or ""), 1, 1, 1, true)
  if d.spot and d.spot.chance then
    GameTooltip:AddLine((d.spot.how and (d.spot.how .. " · ") or "") .. (ns.Decimal and ns.Decimal(d.spot.chance) or tostring(d.spot.chance)) .. L(" % de chance", "% chance"), 0.6, 0.9, 1)
  end
  GameTooltip:AddLine(L("Objectif : ", "Goal: ") .. tostring(d.o.title), 0.6, 0.6, 0.6, true)
end
local dots
local function draw(put, map)
  for _, d in ipairs(G.mapSpots(map)) do
    local icon = d.step.item and ask((C_Item and C_Item.GetItemIconByID) or GetItemIcon, d.step.item) or d.o.icon
    put(d, d.x, d.y, G.guided() == d.g and GOLD or WHITE, d.size, d.size >= 18 and { icon = icon, group = d.step } or { group = d.step })
  end
end
local function refresh()
  if not active() then if dots then dots:Draw() end return end
  dots = dots or ns.MapDots(draw, tip, active)
  dots:Hook()
  dots:Draw()
end
G.onChange(refresh)
G.mapRefresh = refresh
ns.ConfortWhen({ "goals", "goalsMap" }, refresh)
local start = CreateFrame("Frame")
start:RegisterEvent("PLAYER_LOGIN")
start:SetScript("OnEvent", function(self) self:UnregisterAllEvents(); C_Timer.After(3, refresh) end)
ns._GoalsMap = { dots = function() return dots end, refresh = refresh } -- (tests)
