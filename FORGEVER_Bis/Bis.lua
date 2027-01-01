-- FORGEVER — module BiS (24/12/2026, « afficher super professionnellement les listes bis de toutes les classes et
-- spécialisations ») : pour une spé et une liste, les meilleurs objets de chaque emplacement, du premier au cinquième.
-- Rien de neuf dans les données : les classements des guides (BisConsensus.lua : avant raid, raid, JcJ), les sets
-- simulés (BisData.lua) et les poids de stats de la spé pour le reste (variantes sans guide, montée en niveau).
-- Tout est lu pour la classe demandée, jamais pour le personnage : ni ses poids à lui, ni sa liste suivie.
local ADDON, ns = "FORGEVER", FORGEVER_NS -- (module : la table partagée de FORGEVER, Data.lua)

local FrEn = ns.FrEn
-- Les listes, dans l'ordre du choix : { clé, nom, niveau le plus haut (montée en niveau) }
ns.BIS_LISTS = {
  { "pre", "Avant raid" }, { "raid", "Avec le raid" }, { "pvp", "PvP" },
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
local FILL = 3 -- choix d'après les stats pour un emplacement que la liste cite sans objet encore en jeu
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
-- (un emplacement que la source traite garde sa ligne même vide : elle est remplie par les stats, voir ns.BisBoard)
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
    if c[slot] then rows[#rows + 1] = { slot = slot, label = LABEL[slot], pair = PAIRED[slot], items = items } end
  end
  return rows
end
-- La spé tient-elle une arme à une main en main gauche ? Ce sont les données qui le disent (24/12/2026) : une liste de
-- guides qui en cite une en main gauche, sinon la main gauche du set simulé.
local function offhandWeapon(key, c, list)
  for _, v in ipairs(c and c.oh or {}) do
    local d = ns.DBItem(v[1])
    if d and d.loc == "INVTYPE_WEAPON" then return true end
  end
  for _, t in ipairs({ list == "raid" and ns.BIS_RAID_SET_HANDS or false, ns.BIS_SET_HANDS or false }) do
    local h = t and t[key]
    local d = h and ns.DBItem(h[2])
    if d and d.loc == "INVTYPE_WEAPON" then return true end
  end
  return false
end
-- D'après les poids de stats : tout ce que la classe peut porter et obtenir aujourd'hui. keep(d) : la liste le garde-t-elle ?
-- ohW : la spé tient une arme à une main en main gauche (elle entre aussi dans cette ligne) ; hands : { main droite,
-- main gauche } du set simulé, pour que chacune soit en tête de SA ligne.
local function fromWeights(class, key, w, keep, head, fac, today, many, ohW, hands)
  local style = ns.PROFILES[key].weapons
  local by = {}
  local function add(slot, id, d, s, sim)
    if sim then s = s + 1e6 end -- (pièce du set simulé : en tête de son emplacement)
    by[slot] = by[slot] or {}
    table.insert(by[slot], { id = id, d = d, s = s, sim = sim or nil })
  end
  for id in pairs(ns.ITEMS_DB or {}) do
    local d = ns.DBItem(id)
    local slot = d and GROUP_OF[d.loc or ""]
    if slot and d.src ~= "" and fits(d, class, 60, fac) and styleOk(style, slot, d.loc) and keep(d) and ns:IsOpen(d, today) then
      local vb = ns.VariantBest and ns.VariantBest(ns, id, key, w)
      -- (d : le DPS d'une arme du mauvais type compte dix fois moins et son effet est compté, comme dans l'infobulle, 25/12/2026)
      local s = ns:StatsScore(vb and vb.merged or d.stats, key, w, d)
      if s >= 0.05 then
        local sim = head and head[id] and true or false
        local both = ohW and d.loc == "INVTYPE_WEAPON"
        if both and hands then
          add("mh", id, d, s, sim and (id ~= hands[2] or hands[1] == hands[2]))
          add("oh", id, d, s, sim and id == hands[2])
        else
          add(slot, id, d, s, sim)
          if both then add("oh", id, d, s, false) end
        end
      end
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
      if styleOk(style, g.key, x.d.loc) or slot == "2h" then
        -- (mailles du chasseur et du chaman, plaques du guerrier et du paladin : portées au niveau 40 seulement ; la liste
        -- « Niveau 40 » les garde, la case le dit, 24/12/2026)
        local late = hi == 40 and (x.d.req or 0) < 40 and not ns.ClassCanWear(x.d, class, 39) or nil
        items[#items + 1] = { id = x.d.id, d = x.d, s = x.s, rank = #items + 1, late = late }
      end
    end
    if #items > 0 and not skip then rows[#rows + 1] = { slot = slot, label = LABEL[slot] or g.label, pair = PAIRED[slot], items = items } end
  end
  return rows
end

-- Deux mains, ou une arme dans chaque main ? (26/12/2026, « faire la différence si c'est mieux d'avoir une arme à deux
-- mains ou deux armes à une main ») Pour une spé qui peut les deux (aucun style d'armes imposé : ses lignes « Deux mains »
-- et « Main droite » sont toutes là), le premier choix à deux mains est comparé à la paire des premiers choix, par les
-- stats de la spé. Comme partout dans l'addon, les dégâts d'une arme tenue en main gauche comptent pour moitié.
-- Résultat : b.hands = { best = "2h" | "pair" | "tie", pct, two, pair } et, sur chaque ligne d'arme, hand = "best" | "less"
-- | "tie". Moins de 2 % d'écart : « au choix ».
local TIE = 0.02
local function handScore(e, key, w, off, level)
  if not e then return 0 end
  if level then return e.s or 0 end -- (montée en niveau : la note de ce niveau, celle qui a classé la ligne)
  local vb = ns.VariantBest and ns.VariantBest(ns, e.id, key, w)
  local stats = vb and vb.merged or e.d.stats
  if off and stats and stats.DPS then
    local half = {}
    for k, v in pairs(stats) do half[k] = v end
    half.DPS = stats.DPS / 2
    stats = half
  end
  return ns:StatsScore(stats, key, w, e.d)
end
local function compareHands(b, p, w)
  if p.weapons then return end -- (style imposé : la spé ne choisit pas, ses autres lignes sont déjà des « variantes »)
  local two, main, off
  for _, r in ipairs(b.rows) do
    if r.slot == "2h" then two = r elseif r.slot == "mh" or r.slot == "1h" then main = r elseif r.slot == "oh" then off = r end
  end
  if not (two and main and two.items[1] and main.items[1]) then return end
  local m, o = main.items[1], off and off.items[1]
  -- (la même arme unique en tête des deux mains : la main gauche prend son choix suivant)
  if o and o.id == m.id and o.d.unique then o = off.items[2] end
  -- (classe qui manie deux armes et liste sans ligne de main gauche : la seconde main prend la même arme, ou la
  -- suivante si elle est unique ; sinon la paire n'aurait qu'une arme face à l'arme entière)
  if not off and ns.DUAL_WIELD[b.class] and m.d.loc == "INVTYPE_WEAPON" then
    o = not m.d.unique and m or nil
    for i = 2, #main.items do if not o and main.items[i].d.loc == "INVTYPE_WEAPON" then o = main.items[i] end end
  end
  local s2 = handScore(two.items[1], b.key, w, false, b.level)
  local sp = handScore(m, b.key, w, false, b.level) + handScore(o, b.key, w, o and (o.d.loc == "INVTYPE_WEAPON" or o.d.loc == "INVTYPE_WEAPONOFFHAND"), b.level)
  local hi = math.max(s2, sp)
  if hi <= 0 then return end
  local gap = math.abs(s2 - sp) / hi
  local best = gap < TIE and "tie" or s2 > sp and "2h" or "pair"
  b.hands = { best = best, pct = math.floor(gap * 100 + 0.5), two = s2, pair = sp }
  two.hand = best == "tie" and "tie" or best == "2h" and "best" or "less"
  local other = best == "tie" and "tie" or best == "pair" and "best" or "less"
  main.hand = other
  if off then off.hand = other end
end

-- Libram, totem, idole : sans stats (leur effet est un sort), les poids de la spé ne peuvent pas les classer. Une spé sans
-- guide (paladin « Horion sacré », 28/12/2026) n'avait donc aucune ligne « Distance », alors que son set simulé en porte
-- un : cette pièce du set fait la ligne. Listes d'avant raid et de raid seulement (le set est un set de JcE à 60).
local function relicFromSet(b, key, fac, today)
  if b.level or b.list == "pvp" then return end
  for _, r in ipairs(b.rows) do if r.slot == "ranged" then return end end
  for _, set in ipairs({ b.list == "raid" and ns.BIS_RAID_SETS and ns.BIS_RAID_SETS[key] or false, ns.BIS_SETS and ns.BIS_SETS[key] or false }) do
    for id in pairs(set or {}) do
      local d = ns.DBItem(id)
      if d and d.loc == "INVTYPE_RELIC" and fits(d, b.class, 60, fac) then
        b.rows[#b.rows + 1] = { slot = "ranged", label = LABEL.ranged, items = { { id = id, d = d, rank = 1, sim = true, soon = not ns:IsOpen(d, today) } } }
        return
      end
    end
  end
end

-- Chasseur : le carquois (ou la giberne) et les munitions (28/12/2026, « on peut aussi inclure le carquois dans les bis et
-- personne n'en parle jamais (cela change la vitesse d'attaque) »). Deux lignes de plus à ses tableaux, d'après les tables
-- du jeu (CarquoisData.lua) : le carquois par vitesse de tir puis par cases, les munitions par dégâts. Le carquois va
-- avec un arc ou une arbalète, la giberne avec un fusil : à bonus égal, ils sont à égalité (même rang). Ces lignes ne
-- comptent pas parmi les premiers choix (extra) : ni « déjà à toi », ni « où aller ».
local function extraItem(v, loc, score, note)
  local n = #v
  return { id = v[1], rank = 0, score = score, note = note,
    -- (les mêmes champs qu'un objet de la base, ns.DBItem : tout ce qui lit une case du tableau s'en sert)
    d = { id = v[1], q = v[n - 2], loc = loc, cls = 11, sub = 0, req = v[n - 3], ilvl = 0, mask = 0, fac = 0, stats = {}, dps = 0, speed = 0,
      set = 0, src = "", extra = true, names = { v[n], v[n - 1] } } }
end
local function hunterRows(b)
  if b.class ~= "HUNTER" then return end
  local cap = b.level or 60
  local function rank(items)
    table.sort(items, function(x, y) if x.score ~= y.score then return x.score > y.score end return x.id < y.id end)
    for i = #items, KEEP + 1, -1 do items[i] = nil end
    for i, e in ipairs(items) do e.rank = (i > 1 and items[i - 1].score == e.score) and items[i - 1].rank or i end
    return items
  end
  local q = {}
  for _, v in ipairs(ns.BIS_QUIVERS or {}) do
    if v[5] <= cap then
      q[#q + 1] = extraItem(v, "INVTYPE_QUIVER", v[4] * 100 + v[3],
        function() return string.format(FrEn("+%d %% de vitesse de tir · %d cases", "+%d%% ranged speed · %d slots"), v[4], v[3]) end)
    end
  end
  if #q > 0 then b.rows[#b.rows + 1] = { slot = "quiver", label = "Carquois", extra = "quiver", items = rank(q) } end
  local a = {}
  for _, v in ipairs(ns.BIS_AMMO or {}) do
    if v[4] <= cap then
      a[#a + 1] = extraItem(v, "INVTYPE_AMMO", v[3],
        function() return string.format(FrEn("+%.1f dégâts par seconde", "+%.1f damage per second"), v[3] / 10) end)
    end
  end
  if #a > 0 then b.rows[#b.rows + 1] = { slot = "ammo", label = "Munitions", extra = "ammo", items = rank(a) } end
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
      -- (spé à deux armes ou à bouclier dont un guide cite aussi une arme à deux mains : la ligne reste, dite « variante »,
      -- et ne compte pas parmi les premiers choix, 25/12/2026)
      if p.weapons == "dw" or p.weapons == "shield" then
        for _, r in ipairs(b.rows) do if r.slot == "2h" then r.alt = true end end
      end
      -- (29/12/2026, « oui, retire-les ») Une ligne des guides plus courte que le tableau n'est plus complétée d'après
      -- les stats : seuls leurs choix sont montrés, ici comme sur la page « BiS par emplacement ». Reste un seul cas :
      -- l'emplacement que la liste cite sans aucun objet encore en jeu (liste JcJ) ; plutôt qu'une ligne qui disparaît,
      -- les stats de la spé, dites comme telles (« fill »).
      -- (spé à arme à deux mains dont la source cite la « main droite » sans objet encore en jeu : sa ligne est « Deux mains »)
      if p.weapons == "2h" then
        local two
        for _, r in ipairs(b.rows) do if r.slot == "2h" then two = true end end
        for _, r in ipairs(b.rows) do
          if r.slot == "mh" and #r.items == 0 and not two then r.slot, r.label, two = "2h", LABEL["2h"], true end
        end
      end
      local empty = false
      for _, r in ipairs(b.rows) do if #r.items == 0 then empty = true end end
      if empty then
        local w = list == "pvp" and ns.PVP_WEIGHTS and ns.PVP_WEIGHTS[key] or p.w
        local keep = list == "raid" and function() return true end or function(d) return not raidItem(d) end
        local more = {}
        for _, r in ipairs(fromWeights(p.class, key, w, keep, nil, fac, today, KEEP + FILL, offhandWeapon(key, c, list))) do more[r.slot] = r.items end
        for _, r in ipairs(b.rows) do
          if #r.items == 0 then
            for _, e in ipairs(more[r.slot] or {}) do
              if #r.items >= FILL then break end
              -- (copie : la même arme peut remplir la main droite et la main gauche)
              r.items[#r.items + 1] = { id = e.id, d = e.d, s = e.s, fill = true, rank = #r.items + 1 }; b.filled = true
            end
          end
        end
      end
      -- (emplacement cité par la source et que rien ne remplit : pas de ligne vide)
      for i = #b.rows, 1, -1 do if #b.rows[i].items == 0 then table.remove(b.rows, i) end end
      -- Liste de raid qui ne vient que du set simulé (variantes sans guide) : dite comme telle, pas « un guide »
      local srcs = list == "raid" and ns.BIS_RAID_SOURCES and ns.BIS_RAID_SOURCES[key]
      if type(srcs) == "table" and #srcs == 1 and srcs[1] == "wowsims" then
        b.from, b.sources = "sim", nil
        for _, r in ipairs(b.rows) do for _, e in ipairs(r.items) do if not e.fill then e.sim = true end end end
      end
    else
      local w = list == "pvp" and ns.PVP_WEIGHTS and ns.PVP_WEIGHTS[key] or p.w
      local head = list == "pre" and ns.BIS_SETS and ns.BIS_SETS[key] or nil
      local keep = list == "raid" and function() return true end or function(d) return not raidItem(d) end
      b.rows, b.from = fromWeights(p.class, key, w, keep, head, fac, today, nil, offhandWeapon(key, nil, list),
        head and ns.BIS_SET_HANDS and ns.BIS_SET_HANDS[key] or nil), head and "sim" or "stats"
    end
  end
  compareHands(b, p, list == "pvp" and ns.PVP_WEIGHTS and ns.PVP_WEIGHTS[key] or p.w)
  relicFromSet(b, key, fac, today)
  hunterRows(b)
  -- (capture du 29/12/2026 : « Manchettes de dryade » en 2e et en 3e choix — la même récompense à trois niveaux de
  -- réputation, trois objets du même nom ; un nom n'occupe qu'une case, la première, la mieux classée)
  for _, r in ipairs(b.rows or {}) do
    local seenName = {}
    for i = 1, #r.items do
      local e = r.items[i]
      local n = e and ns.ITEMS_NAME and ns.ITEMS_NAME[e.id]
      if n and seenName[n] then r.items[i] = false elseif n then seenName[n] = true end
    end
    for i = #r.items, 1, -1 do if r.items[i] == false then table.remove(r.items, i) end end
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
    -- (deux mains ou deux armes : seul le côté gagnant compte parmi les premiers choix)
    for i = 1, (r.alt or r.extra or r.hand == "less") and 0 or r.pair and 2 or 1 do if r.items[i] then out[#out + 1] = r.items[i] end end
  end
  return out
end
-- Où vont ces premiers choix : { { name, kind, n, zid, rank } … }, le lieu qui en donne le plus d'abord
-- (rank : le plus haut rang demandé, pour les récompenses JcJ ; 0 : aucun)
function ns.BisPlaces(b)
  local at, out = {}, {}
  for _, x in ipairs(ns.BisHeads(b)) do
    local kind, place = ns:SourceBrief(x.d)
    kind = kind or "Autre"
    local name = (kind == "Donjon" or kind == "Raid" or kind == "Réputation" or kind == "Artisanat") and place or kind
    local e = at[name]
    if not e then
      local t, a, npc = ns.ParseSource(x.d.src)
      e = { name = name, kind = kind, n = 0, rank = 0, zid = t == "d" and (ns.WingOf and ns.WingOf(a, "d", npc) or tonumber(a)) or nil }
      at[name] = e; out[#out + 1] = e
    end
    e.n = e.n + 1
    if kind == "PvP" and ns.PvPNeedRank then e.rank = math.max(e.rank, ns.PvPNeedRank(x.id) or 0) end
  end
  table.sort(out, function(a, c) if a.n ~= c.n then return a.n > c.n end return a.name < c.name end)
  return out
end
-- Le personnage a-t-il cet objet (sur lui, dans ses sacs ou à la banque) ?
function ns.BisOwned(id)
  for _, l in pairs(ns:Equipped().links) do if ns.GetItemID(l) == id then return true end end
  return ns:OwnedCount(id) > 0
end
