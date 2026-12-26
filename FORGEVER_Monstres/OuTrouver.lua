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
--   ns.FindGather(id)    → { line, skill, nodes = { { i, chance, name, skill }… }, zones = { { map, score, n, nodes, skill }… } }
--                          ou nil : les filons et les plants qui le donnent, et les zones où ils sont le plus nombreux
--   ns.FindCraft(id)     → { line, skill, made, reag = { { id, n, name }… } } ou nil : la recette qui le fabrique
--   ns.FindFishing(id)   → { { map, chance }… } : où le pêcher, le meilleur taux par prise d'abord
--   ns.FindBoxes(id)     → { { id, chance, name }… } : les objets qui s'ouvrent et le contiennent (palourde, caisse)
--   ns.FindGround(id)    → { { map, n, x, y, pool }… } : posé dans le monde (cristaux, plantes de quête), par zone ;
--                          pool : un banc de poissons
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
    -- (six parties après le nom : butin, dépeçage, récolte, pêche, contenants, posé dans le monde)
    local loot, cut, nodes, fish, box, ground = (zones .. "#####"):match("^([^#]*)#([^#]*)#([^#]*)#([^#]*)#([^#]*)#([^#]*)")
    if fr and fr ~= "" then
      parsed[id] = { fr = fr, en = en ~= "" and en or fr, zones = (loot or "") .. "#" .. (cut or ""), nodes = nodes or "", fish = fish or "", box = box or "", ground = ground or "" }
    end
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

-- Récolte (27/12/2026 : « thorium », « lotus noir » ne donnaient rien, la page ne connaissait que le butin des monstres).
-- Les filons et les plants qui donnent l'objet (le minerai à coup sûr, une gemme de temps en temps), puis les zones :
-- chacune vaut « nombre d'endroits × taux », la meilleure d'abord. Les lieux sont ceux de la carte des récoltes
-- (RecoltesData.lua, et ceux que tu as trouvés toi-même) : ils changent, rien n'est gardé d'une lecture à l'autre.
local MAX_GATHER_ZONES, MIN_SPOTS = 6, 4
function ns.FindGather(id)
  local e = entry(id)
  if not (e and e.nodes ~= "" and type(ns.NODES) == "table" and type(ns.NODE_SPOTS) == "table" and ns.NodePoints) then return nil end
  local nodes, byMap, zones = {}, {}, {}
  for i, chance in e.nodes:gmatch("(%d+),([%d.]+)") do
    i, chance = tonumber(i), tonumber(chance)
    local node = ns.NODES[i]
    if node and chance and chance > 0 then
      nodes[#nodes + 1] = { i = i, chance = chance, line = node[1], skill = node[2], name = ns.FrEn(node[5], node[4]) }
      for map, spots in pairs(ns.NODE_SPOTS) do
        if spots[i] then
          local ok, pts = pcall(ns.NodePoints, map, i)
          local c = ok and type(pts) == "table" and #pts or 0
          if c > 0 then
            local z = byMap[map]
            if not z then z = { map = map, score = 0, n = 0, nodes = {}, skill = node[2] }; byMap[map] = z; zones[#zones + 1] = z end
            z.score, z.n = z.score + c * chance / 100, z.n + c
            z.nodes[#z.nodes + 1] = i
            z.skill = math.min(z.skill, node[2])
          end
        end
      end
    end
  end
  if #nodes == 0 then return nil end
  -- (une zone de quelques endroits seulement n'est pas un endroit où aller exprès, sauf si c'est tout ce qu'il y a)
  local big = {}
  for _, z in ipairs(zones) do if z.n >= MIN_SPOTS then big[#big + 1] = z end end
  if #big > 0 then zones = big end
  table.sort(zones, function(a, b)
    if a.score ~= b.score then return a.score > b.score end
    return a.map < b.map
  end)
  for k = #zones, MAX_GATHER_ZONES + 1, -1 do zones[k] = nil end
  local skill = nodes[1].skill
  for _, n in ipairs(nodes) do skill = math.min(skill, n.skill) end
  return { line = nodes[1].line, skill = skill, nodes = nodes, zones = zones }
end

-- La recette qui le fabrique (barre, rouleau d'étoffe, cuir traité…) : métier, compétence, composants
function ns.FindCraft(id)
  id = tonumber(id)
  if not (id and ns.RecipeSpellOfItem and ns.RecipeBySpell) then return nil end
  local ok, e = pcall(function()
    local spell = ns.RecipeSpellOfItem(id)
    return spell and ns:RecipeBySpell(spell) or nil
  end)
  if not (ok and type(e) == "table" and e.item == id and type(e.reag) == "table" and #e.reag >= 2) then return nil end
  local reag = {}
  for k = 1, #e.reag, 2 do
    local rid, n = e.reag[k], e.reag[k + 1]
    reag[#reag + 1] = { id = rid, n = n, name = ns.FindName(rid) or (ns.CraftItemName and ns.CraftItemName(rid)) or ("#" .. tostring(rid)) }
  end
  return { line = e.line, skill = e.skill or 0, made = ns.isNum(e.made) and e.made or 1, reag = reag, spell = e.spell }
end

-- Pêche, contenants, objets posés dans le monde : lus tels quels dans OuTrouverData.lua (déjà rangés, le meilleur d'abord)
function ns.FindFishing(id)
  local e, out = entry(id), {}
  for map, chance in (e and e.fish or ""):gmatch("(%d+),([%d.]+)") do out[#out + 1] = { map = tonumber(map), chance = tonumber(chance) } end
  return out
end
function ns.FindBoxes(id)
  local e, out = entry(id), {}
  for box, chance in (e and e.box or ""):gmatch("(%d+),([%d.]+)") do
    local raw = type(ns.FIND_BOXES) == "table" and ns.FIND_BOXES[tonumber(box)]
    local fr, en = tostring(raw or ""):match("^([^|]*)|(.*)$")
    if fr and fr ~= "" then out[#out + 1] = { id = tonumber(box), chance = tonumber(chance), name = ns.LANG == "en" and en ~= "" and en or fr } end
  end
  return out
end
function ns.FindGround(id)
  local e, out = entry(id), {}
  for map, n, x, y, pool in (e and e.ground or ""):gmatch("(%d+),(%d+),([%d.]+),([%d.]+)(p?)") do
    out[#out + 1] = { map = tonumber(map), n = tonumber(n), x = tonumber(x), y = tonumber(y), pool = pool == "p" or nil }
  end
  return out
end
