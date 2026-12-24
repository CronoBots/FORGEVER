-- FORGEVER — module BiS (24/12/2026, « afficher super professionnellement les listes bis de toutes les classes et
-- spécialisations ») : pour une spé et une liste, les meilleurs objets de chaque emplacement, du premier au cinquième.
-- Rien de neuf dans les données : les classements des guides (BisConsensus.lua : avant raid, raid, JcJ), les sets
-- simulés (BisData.lua) et les poids de stats de la spé pour le reste (variantes sans guide, montée en niveau).
-- Tout est lu pour la classe demandée, jamais pour le personnage : ni ses poids à lui, ni sa liste suivie.
local ADDON, ns = "FORGEVER", FORGEVER_NS -- (module : la table partagée de FORGEVER, Data.lua)

local FrEn = ns.FrEn
-- Les listes, dans l'ordre du choix : { clé, nom, niveau le plus haut (montée en niveau) }
ns.BIS_LISTS = {
  { "pre", "Avant raid" }, { "raid", "Avec le raid" }, { "pvp", "JcJ" },
  { "l50", "Niveau 50", 50 }, { "l40", "Niveau 40", 40 }, { "l30", "Niveau 30", 30 }, { "l20", "Niveau 20", 20 },
}
local LEVEL = {}
for _, l in ipairs(ns.BIS_LISTS) do LEVEL[l[1]] = l[3] end
local SLOTS = { "head", "neck", "shoulder", "back", "chest", "wrist", "hands", "waist", "legs", "feet", "finger", "trinket", "2h", "mh", "oh", "ranged" }
local LABEL = { head = "Tête", neck = "Cou", shoulder = "Épaules", back = "Dos", chest = "Torse", wrist = "Poignets", hands = "Mains", waist = "Taille",
  legs = "Jambes", feet = "Pieds", finger = "Anneaux", trinket = "Bijoux", mh = "Main droite", oh = "Main gauche", ranged = "Distance",
  ["2h"] = "Deux mains", ["1h"] = "Une main" }
local PAIRED = { finger = true, trinket = true }
local KEEP = 5 -- objets gardés par emplacement
local FILL = 3 -- (25/12/2026) une ligne des guides plus courte est complétée par les stats de la spé
local GROUP_OF = {} -- emplacement du jeu → ligne du tableau
for _, g in ipairs(ns.ITEM_GROUPS or {}) do
  for loc in pairs(g.locs) do if not (g.key == "oh" and loc == "INVTYPE_WEAPON") then GROUP_OF[loc] = g.key end end
end
GROUP_OF.INVTYPE_2HWEAPON = "2h" -- (sa ligne à elle, comme dans les listes des guides)

-- Les spés d'une classe : ses trois arbres, puis ses variantes, par nom
-- (ns:BisSpecs existe déjà : les spés qui citent un objet, pour l'infobulle)
function ns.BisProfiles(class)
  local out, seen = {}, {}
  for _, k in ipairs((ns.CLASSES[class] or {}).tabs or {}) do if ns.PROFILES[k] then out[#out + 1] = k; seen[k] = true end end
  local more = {}
  for k, p in pairs(ns.PROFILES) do if p.class == class and not seen[k] then more[#more + 1] = k end end
  table.sort(more, function(a, b) return ns.PROFILES[a].name < ns.PROFILES[b].name end)
  for _, k in ipairs(more) do out[#out + 1] = k end
  return out
end
-- « Guerrier », « Fureur » : les deux moitiés du nom d'une spé (« Guerrier – Fureur »), dans la langue du jeu
function ns.BisNames(key)
  local p = ns.PROFILES[key]
  if not p then return "", "" end
  local name = ns.Tr(p.name)
  local class, spec = name:match("^(.-)%s*–%s*(.+)$")
  return class or name, spec or name
end
function ns.BisClassName(class)
  local k = (ns.CLASSES[class] or {}).default
  return k and (ns.BisNames(k)) or class
end

local function faction() return ns:PlayerInfo().faction or 0 end
-- La classe peut-elle le porter et l'obtenir dans ton camp ? (niveau : celui de la liste)
local function fits(d, class, level, fac)
  return d and d.loc and ns.ClassCanWear(d, class, level) and (d.fac == 0 or fac == 0 or d.fac == fac)
end
-- Style d'armes de la spé : l'emplacement garde-t-il cette arme ?
local function styleOk(style, slot, loc)
  local two = ns.TWOH_LOCS and ns.TWOH_LOCS[loc]
  if style == "2h" then return slot ~= "oh" and (slot ~= "mh" or two) end
  if style == "shield" then return slot ~= "2h" and not (slot == "mh" and two) and (slot ~= "oh" or loc == "INVTYPE_SHIELD") end
  if style == "dw" then return slot ~= "2h" and not (slot == "mh" and two) and (slot ~= "oh" or loc == "INVTYPE_WEAPON" or loc == "INVTYPE_WEAPONOFFHAND") end
  return true
end

-- D'après un classement de guides : { objet, premiers choix, sources, citations, rang } par emplacement
local function fromRanking(c, class, fac, today)
  local rows = {}
  for _, slot in ipairs(SLOTS) do
    local items = {}
    for _, v in ipairs(c[slot] or {}) do
      local d = ns.DBItem(v[1])
      if fits(d, class, 60, fac) and #items < KEEP then
        items[#items + 1] = { id = v[1], d = d, rank = v[5], first = v[2], of = v[3], cited = v[4], soon = not ns:IsOpen(d, today) }
      end
    end
    if #items > 0 then rows[#rows + 1] = { slot = slot, label = LABEL[slot], pair = PAIRED[slot], items = items } end
  end
  return rows
end
-- D'après les poids de stats : tout ce que la classe peut porter et obtenir aujourd'hui. keep(d) : la liste le garde-t-elle ?
local function fromWeights(class, key, w, keep, head, fac, today, many)
  local style = ns.PROFILES[key].weapons
  local by = {}
  for id in pairs(ns.ITEMS_DB or {}) do
    local d = ns.DBItem(id)
    local slot = d and GROUP_OF[d.loc or ""]
    if slot and d.src ~= "" and fits(d, class, 60, fac) and styleOk(style, slot, d.loc) and keep(d) and ns:IsOpen(d, today) then
      local vb = ns.VariantBest and ns.VariantBest(ns, id, key, w)
      local s = ns:StatsScore(vb and vb.merged or d.stats, key, w)
      -- (pièce du set simulé : en tête de son emplacement)
      if head and head[id] then s = s + 1e6 end
      if s >= 0.05 then by[slot] = by[slot] or {}; table.insert(by[slot], { id = id, d = d, s = s, sim = head and head[id] and true or nil }) end
    end
  end
  local rows = {}
  for _, slot in ipairs(SLOTS) do
    local list = by[slot]
    if list then
      table.sort(list, function(a, b) if a.s ~= b.s then return a.s > b.s end return a.id < b.id end)
      local items = {}
      for i = 1, math.min(many or KEEP, #list) do items[i] = list[i]; items[i].rank = i end
      rows[#rows + 1] = { slot = slot, label = LABEL[slot], pair = PAIRED[slot], items = items }
    end
  end
  return rows
end
-- Montée en niveau : les meilleures pièces qui s'obtiennent dans les dix niveaux sous « hi » (ns:LevelTop, Items.lua)
local function fromLevels(class, key, hi)
  local style = ns.PROFILES[key].weapons
  local rows = {}
  for _, g in ipairs(ns:LevelTop(class, key, hi - 9, hi)) do
    local slot = g.key == "mh" and "1h" or g.key
    local skip = (style == "2h" and (slot == "1h" or slot == "oh")) or ((style == "shield" or style == "dw") and slot == "2h")
    local items = {}
    for _, x in ipairs(g.list) do
      if #items >= KEEP then break end
      if styleOk(style, g.key, x.d.loc) or slot == "2h" then items[#items + 1] = { id = x.d.id, d = x.d, s = x.s, rank = #items + 1 } end
    end
    if #items > 0 and not skip then rows[#rows + 1] = { slot = slot, label = LABEL[slot] or g.label, pair = PAIRED[slot], items = items } end
  end
  return rows
end

-- Le tableau d'une spé pour une liste : { key, class, list, rows = { { slot, label, pair, items = { { id, d, rank, soon,
-- sim } } } }, from = "guides" | "sim" | "stats", sources (nombre de guides) }. Gardé tant que rien ne change.
local cache = {}
function ns.BisBoard(key, list)
  local p = ns.PROFILES[key]
  if not (p and p.class) then return nil end
  list = (list == "raid" or list == "pvp" or LEVEL[list]) and list or "pre"
  local fac, today = faction(), ns.ContentToday()
  local sig = table.concat({ key, list, fac, tostring(today), tostring(ns.valGen) }, "#")
  local b = cache[sig]
  if b then return b end
  b = { key = key, class = p.class, list = list }
  local raidItem = ns.IsRaidItem
  if LEVEL[list] then
    b.rows, b.from, b.level = fromLevels(p.class, key, LEVEL[list]), "stats", LEVEL[list]
  else
    local c = (list == "raid" and ns.BIS_RAID or list == "pvp" and ns.BIS_PVP or ns.BIS_CONSENSUS or {})[key]
    if c then
      b.rows, b.from, b.sources = fromRanking(c, p.class, fac, today), "guides", 0
      for _, l in pairs(c) do for _, v in ipairs(l) do if v[3] > b.sources then b.sources = v[3] end end end
      -- Ligne plus courte que le tableau : la suite d'après les stats de la spé, dite comme telle (« fill »). Seulement
      -- les emplacements que les guides traitent : ils disent quelles armes la spé porte.
      local short = false
      for _, r in ipairs(b.rows) do if #r.items < FILL then short = true end end
      if short then
        local w = list == "pvp" and ns.PVP_WEIGHTS and ns.PVP_WEIGHTS[key] or p.w
        local keep = list == "raid" and function() return true end or function(d) return not raidItem(d) end
        local more = {}
        for _, r in ipairs(fromWeights(p.class, key, w, keep, nil, fac, today, KEEP + FILL)) do more[r.slot] = r.items end
        for _, r in ipairs(b.rows) do
          local seen = {}
          for _, e in ipairs(r.items) do seen[e.id] = true end
          for _, e in ipairs(more[r.slot] or {}) do
            if #r.items >= FILL then break end
            if not seen[e.id] then e.fill, e.rank = true, #r.items + 1; r.items[#r.items + 1] = e; b.filled = true end
          end
        end
      end
    else
      local w = list == "pvp" and ns.PVP_WEIGHTS and ns.PVP_WEIGHTS[key] or p.w
      local head = list == "pre" and ns.BIS_SETS and ns.BIS_SETS[key] or nil
      local keep = list == "raid" and function() return true end or function(d) return not raidItem(d) end
      b.rows, b.from = fromWeights(p.class, key, w, keep, head, fac, today), head and "sim" or "stats"
    end
  end
  -- (une seule liste gardée par spé et par choix : la table ne grossit pas au fil des jours)
  for k in pairs(cache) do if k:sub(1, #key + #list + 2) == key .. "#" .. list .. "#" then cache[k] = nil end end
  cache[sig] = b
  return b
end

-- Les premiers choix d'un tableau (un par emplacement, deux pour les anneaux et les bijoux)
function ns.BisHeads(b)
  local out = {}
  for _, r in ipairs(b and b.rows or {}) do
    for i = 1, r.pair and 2 or 1 do if r.items[i] then out[#out + 1] = r.items[i] end end
  end
  return out
end
-- Où vont ces premiers choix : { { name, kind, n, zid } … }, le lieu qui en donne le plus d'abord
function ns.BisPlaces(b)
  local at, out = {}, {}
  for _, x in ipairs(ns.BisHeads(b)) do
    local kind, place = ns:SourceBrief(x.d)
    kind = kind or "Autre"
    local name = (kind == "Donjon" or kind == "Raid" or kind == "Réputation" or kind == "Artisanat") and place or kind
    local e = at[name]
    if not e then
      local t, a, npc = ns.ParseSource(x.d.src)
      e = { name = name, kind = kind, n = 0, zid = t == "d" and (ns.WingOf and ns.WingOf(a, "d", npc) or tonumber(a)) or nil }
      at[name] = e; out[#out + 1] = e
    end
    e.n = e.n + 1
  end
  table.sort(out, function(a, c) if a.n ~= c.n then return a.n > c.n end return a.name < c.name end)
  return out
end
-- Le personnage a-t-il cet objet (sur lui, dans ses sacs ou à la banque) ?
function ns.BisOwned(id)
  for _, l in pairs(ns:Equipped().links) do if ns.GetItemID(l) == id then return true end end
  return ns:OwnedCount(id) > 0
end
