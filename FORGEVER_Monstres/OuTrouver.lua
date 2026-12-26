local ADDON, ns = "FORGEVER", FORGEVER_NS -- (module Monstres : la table partagée de FORGEVER, Data.lua)

---------------------------------------------------------------------------
-- FORGEVER — Où trouver un ingrédient (26/12/2026 : « possible de rechercher un ingrédient (exemple "étoffe runique")
-- et de dire où est-ce que cet objet est le plus facilement récupérable, sur quels monstres etc ? »).
-- Données : OuTrouverData.lua (noms, zones où le ramasser sur des monstres ordinaires) ; le reste (marchands, pêche,
-- dépeçage, récolte) vient de ns.ReagentWhere (RecipeBook.lua). Page : HubOuTrouver.lua.
--   ns.FindName(id)      → son nom dans ta langue
--   ns.FindSearch(texte) → { id… } : les objets dont le nom contient le texte (français ou anglais), au plus 40
--   ns.FindFamilies()    → { { key, ids }… } : toute la liste, rangée par familles
--   ns.FindZones(id)     → { { map, score, lo, hi, mobs = { { npc, chance, count, x, y, name, lo, hi, disp }… } }… }
---------------------------------------------------------------------------
local MAX_FOUND = 40
local parsed = {}
local function entry(id)
  id = tonumber(id)
  if not id then return nil end
  if parsed[id] ~= nil then return parsed[id] or nil end
  local raw = type(ns.FIND) == "table" and ns.FIND[id]
  parsed[id] = false
  if ns.isStr(raw) then
    local names, zones = raw:match("^([^#]*)#?(.*)$")
    local fr, en = names:match("^([^|]*)|(.*)$")
    if fr and fr ~= "" then parsed[id] = { fr = fr, en = en ~= "" and en or fr, zones = zones } end
  end
  return parsed[id] or nil
end
function ns.FindName(id)
  local e = entry(id)
  return e and (ns.LANG == "en" and e.en or e.fr) or nil
end

-- Recherche : sans accents ni majuscules, dans les deux langues ; les noms qui commencent par le texte d'abord
local folded
function ns.FindSearch(text)
  local q = ns.isStr(text) and ns.Fold(text) or ""
  q = q:gsub("^%s+", ""):gsub("%s+$", "")
  if #q < 2 then return {} end
  if not folded then
    folded = {}
    for id in pairs(type(ns.FIND) == "table" and ns.FIND or {}) do
      local e = entry(id)
      if e then folded[#folded + 1] = { id, ns.Fold(e.fr), ns.Fold(e.en) } end
    end
    table.sort(folded, function(a, b) return a[2] < b[2] end)
  end
  local first, rest = {}, {}
  for _, f in ipairs(folded) do
    local a = f[2]:find(q, 1, true) or f[3]:find(q, 1, true)
    if a then
      if f[2]:find(q, 1, true) == 1 or f[3]:find(q, 1, true) == 1 then first[#first + 1] = f[1] else rest[#rest + 1] = f[1] end
    end
  end
  -- (le nom exact passe devant tout : « étoffe runique » avant « sac en étoffe runique »)
  local out, exact = {}, nil
  for _, f in ipairs(folded) do if f[2] == q or f[3] == q then exact = f[1] break end end
  if exact then
    out[1] = exact
    for _, list in ipairs({ first, rest }) do for i = #list, 1, -1 do if list[i] == exact then table.remove(list, i) end end end
  end
  for _, list in ipairs({ first, rest }) do
    for _, id in ipairs(list) do if #out < MAX_FOUND then out[#out + 1] = id end end
  end
  return out, #first + #rest + (exact and 1 or 0), exact
end

-- Les familles, dans l'ordre : { { key, ids = { … } }… }, chaque liste rangée par nom dans ta langue
local families
function ns.FindFamilies()
  if not families then
    families = {}
    for _, f in ipairs(type(ns.FIND_FAMILIES) == "table" and ns.FIND_FAMILIES or {}) do
      local ids = {}
      for id in tostring(f[2] or ""):gmatch("%d+") do if ns.FindName(tonumber(id)) then ids[#ids + 1] = tonumber(id) end end
      table.sort(ids, function(a, b)
        local na, nb = ns.Fold(ns.FindName(a)), ns.Fold(ns.FindName(b))
        if na ~= nb then return na < nb end
        return a < b
      end)
      if #ids > 0 then families[#families + 1] = { key = f[1], ids = ids } end
    end
  end
  return families
end

-- Les monstres d'une zone par numéro (noms de ton jeu, niveaux, portrait : ns.ZoneMobs, ConfortCrane.lua)
local byId = {}
local function mobsOf(map)
  if not byId[map] then
    local t = {}
    local ok, list = pcall(function() return ns.ZoneMobs and ns.ZoneMobs(map) end)
    for _, m in ipairs(ok and type(list) == "table" and list or {}) do
      for _, id in ipairs(m.ids or {}) do t[id] = t[id] or m end
    end
    byId[map] = t
  end
  return byId[map]
end
-- Zones où le ramasser ou le dépecer, la meilleure d'abord. score : ce qu'un tour complet de la zone rapporte, à peu près.
function ns.FindZones(id)
  local e = entry(id)
  if not e then return {} end
  if e.list then return e.list end -- (lu une fois)
  local out = {}
  e.list = out
  local loot, cut = e.zones:match("^([^#]*)#?(.*)$")
  for kind, text in pairs({ loot = loot, skin = cut }) do
  for part in text:gmatch("[^/]+") do
    local map, total, hard, list = part:match("^(%d+)=([%d.]+)(e?):(.+)$")
    map = tonumber(map)
    -- (total : tous les monstres de la zone comptés, pas seulement ceux cités ; skin : en dépeçant ; elite : faute de mieux)
    local z = map and { map = map, score = tonumber(total) or 0, mobs = {}, skin = kind == "skin" or nil, elite = hard == "e" or nil }
    for npc, chance, count, x, y in (list or ""):gmatch("(%d+),([%d.]+),(%d+),([%d.]+),([%d.]+)") do
      local known = mobsOf(map)[tonumber(npc)]
      local m = { npc = tonumber(npc), chance = tonumber(chance), count = tonumber(count), x = tonumber(x), y = tonumber(y),
        name = known and known.name or nil, lo = known and known.lo or nil, hi = known and known.hi or nil, disp = known and known.disp or nil }
      z.mobs[#z.mobs + 1] = m
      if m.lo and m.lo > 0 then z.lo = math.min(z.lo or m.lo, m.lo); z.hi = math.max(z.hi or m.hi, m.hi) end
    end
    if z and #z.mobs > 0 then out[#out + 1] = z end
  end
  end
  -- (la meilleure d'abord, butin et dépeçage mêlés ; à égalité, le butin, puis le numéro de carte)
  table.sort(out, function(a, b)
    if a.score ~= b.score then return a.score > b.score end
    if (a.skin or false) ~= (b.skin or false) then return not a.skin end
    return a.map < b.map
  end)
  return out
end
