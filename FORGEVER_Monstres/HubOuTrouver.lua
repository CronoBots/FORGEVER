-- FORGEVER — page « Où trouver » (Métiers) : tu tapes le nom d'un ingrédient dans la recherche, la page dit où le
-- récupérer le plus facilement — d'abord le plus simple (marchand, pêche, récolte, dépeçage), puis les meilleures zones
-- où le ramasser sur des monstres ordinaires, puis son prix à l'hôtel des ventes. Données et calculs : OuTrouver.lua.
local ADDON, ns = "FORGEVER", FORGEVER_NS -- (module Monstres : la table partagée de FORGEVER, Data.lua)
ns.DeferModule("perso", function()
if not ns.HubEnv then return end
if setfenv then setfenv(1, ns.HubEnv) end
local FrEn = ns.FrEn
local GREEN, GREY, GOLD = { 0.35, 1, 0.45 }, { 0.6, 0.6, 0.62 }, { 1, 0.82, 0.3 }
local I = "Interface\\Icons\\"
local S = { open = nil, fam = nil } -- objet ouvert, famille dépliée
-- Les familles de la liste complète (« il n'y a que ceux-là ? », 26/12/2026 : « oui, par familles »)
local FAMILY = {
  cloth = { FrEn("Étoffes et fils", "Cloth and thread") },
  leather = { FrEn("Cuirs et peaux", "Leather and hides") },
  metal = { FrEn("Minerais, barres et pierres", "Ore, bars and stone") },
  herb = { FrEn("Herbes", "Herbs") },
  elem = { FrEn("Élémentaires et essences", "Elementals and essences") },
  ench = { FrEn("Enchantement", "Enchanting") },
  food = { FrEn("Viandes et poissons", "Meat and fish") },
  parts = { FrEn("Pièces d'ingénierie", "Engineering parts") },
  use = { FrEn("Potions, boissons et consommables", "Potions, drinks and consumables") },
  quest = { FrEn("Objets de quête et de réputation", "Quest and reputation items") },
  other = { FrEn("Divers", "Miscellaneous") },
}
ns._FindView = S -- (tests)
-- Sans recherche : ce qu'on cherche le plus souvent (étoffes, cuirs)
local OFTEN = { 2589, 2592, 4306, 4338, 14047, 2318, 2319, 4234, 4304, 8170 }
local function again() ns:ShowHub("find") end
local function levels(lo, hi)
  if not (ns.isNum(lo) and lo > 0) then return nil end
  return string.format(FrEn("Niveau %s", "Level %s"), hi and hi > lo and (lo .. "-" .. hi) or tostring(lo))
end
local function price(id)
  local ok, unit = pcall(function() return ns:AHPrice(id) end)
  return ok and ns.isNum(unit) and unit > 0 and unit or nil
end
-- Ce qu'un tour de la zone rapporte : « environ 12 » ; moins d'un : « moins d'un »
local function yield(score)
  if score < 1 then return FrEn("moins d'un par tour de la zone", "less than one per lap of the zone") end
  return string.format(FrEn("environ %d par tour de la zone", "about %d per lap of the zone"), math.floor(score + 0.5))
end

-- Une ligne de ns.ReagentWhere à garder : pas les « et n autres » ; pas le butin d'un monstre isolé quand on connaît
-- des zones entières où le ramasser (elles le disent mieux, classées) ; pas la ligne de récolte quand la page montre
-- elle-même ses zones (gather)
local function simple(l, zones, gather, fish)
  if l.more or not (ns.isStr(l[2]) and l[2] ~= "") then return false end
  if gather and l.gather then return false end
  if fish and l[1] == ns.Tr("Pêche") then return false end -- (la page donne ses zones de pêche, avec la part des prises)
  if #zones > 0 and (l[1] == ns.Tr("Butin") or l[1] == ns.Tr("Dépeçage")) then return false end
  return true
end
-- Un taux, écrit comme dans ta langue : « 2,9 % » en français, « 2.9% » en anglais
local function pct(v)
  local t = tostring(v)
  if ns.LANG == "en" then return t .. "%" end
  return (t:gsub("%.", ",")) .. " %"
end
-- Ce que ni les monstres ni la récolte ne donnent, dit en une phrase (écrit à la main, d'après Classic) : récompenses de
-- champ de bataille, trophées, objets de raid. Rien n'est écrit pour un objet dont l'origine sur Forever n'est pas sûre.
local NOTES = {
  [20558] = FrEn("Récompense d'une partie au goulet des Chanteguerres.", "Reward for a Warsong Gulch match."),
  [19322] = FrEn("Récompense d'une partie au goulet des Chanteguerres.", "Reward for a Warsong Gulch match."),
  [20559] = FrEn("Récompense d'une partie au bassin d'Arathi.", "Reward for an Arathi Basin match."),
  [20560] = FrEn("Récompense d'une partie à la vallée d'Alterac.", "Reward for an Alterac Valley match."),
  [19725] = FrEn("Ramassée au bassin d'Arathi, pendant une partie.", "Picked up in Arathi Basin, during a match."),
  [18142] = FrEn("Sur les joueurs adverses tués à la vallée d'Alterac.", "On enemy players killed in Alterac Valley."),
  [18143] = FrEn("Sur les joueurs adverses tués à la vallée d'Alterac.", "On enemy players killed in Alterac Valley."),
  [18144] = FrEn("Sur les joueurs adverses tués à la vallée d'Alterac.", "On enemy players killed in Alterac Valley."),
  [18145] = FrEn("Sur les joueurs adverses tués à la vallée d'Alterac.", "On enemy players killed in Alterac Valley."),
  [18146] = FrEn("Sur les joueurs adverses tués à la vallée d'Alterac.", "On enemy players killed in Alterac Valley."),
  [18147] = FrEn("Sur les joueurs adverses tués à la vallée d'Alterac.", "On enemy players killed in Alterac Valley."),
  [20800] = FrEn("Récompense des missions cénariennes de Silithus.", "Reward from the Cenarion field duties in Silithus."),
  [20801] = FrEn("Récompense des missions cénariennes de Silithus.", "Reward from the Cenarion field duties in Silithus."),
  [20802] = FrEn("Récompense des missions cénariennes de Silithus.", "Reward from the Cenarion field duties in Silithus."),
  [20513] = FrEn("Sur les templiers abyssaux invoqués à Silithus.", "On the Abyssal Templars summoned in Silithus."),
  [20514] = FrEn("Sur les ducs abyssaux invoqués à Silithus.", "On the Abyssal Dukes summoned in Silithus."),
  [20515] = FrEn("Sur les seigneurs abyssaux invoqués à Silithus.", "On the Abyssal Lords summoned in Silithus."),
  [19228] = FrEn("Réunis les huit cartes de la suite, de l'as au huit.", "Gather the eight cards of the suit, Ace to Eight."),
  [19257] = FrEn("Réunis les huit cartes de la suite, de l'as au huit.", "Gather the eight cards of the suit, Ace to Eight."),
  [19267] = FrEn("Réunis les huit cartes de la suite, de l'as au huit.", "Gather the eight cards of the suit, Ace to Eight."),
  [19277] = FrEn("Réunis les huit cartes de la suite, de l'as au huit.", "Gather the eight cards of the suit, Ace to Eight."),
  [18562] = FrEn("Sur les techniciens du repaire de l'Aile noire.", "On the technicians of Blackwing Lair."),
  [13180] = FrEn("Dans les caisses de Stratholme.", "In the crates of Stratholme."),
  [18255] = FrEn("Dans les plants de Hache-tripes.", "In the tubers of Dire Maul."),
  [22682] = FrEn("Sur les murs de Naxxramas.", "On the walls of Naxxramas."),
  [19726] = FrEn("Herbe de Zul'Gurub (herboristerie 300).", "Herb of Zul'Gurub (Herbalism 300)."),
  [19774] = FrEn("Filons de Zul'Gurub (minage 300).", "Veins of Zul'Gurub (Mining 300)."),
  [15409] = FrEn("Avec une salière et du sel de Fonderoc (travail du cuir, une fois tous les trois jours).", "With a Salt Shaker and Deeprock Salt (Leatherworking, once every three days)."),
}
ns._FindNotes = NOTES -- (tests)
local function gatherOf(id)
  local ok, g = pcall(ns.FindGather, id)
  return ok and type(g) == "table" and g or nil
end
local function lineName(line)
  local ok, n = pcall(function() return ns.RecipeLineLabel(line) end)
  return ok and ns.isStr(n) and n or ""
end
-- Les filons ou les plants d'une zone, en clair : « Riche filon de thorium, Petit filon de thorium (0,8 %) »
local function nodeText(g, z)
  local parts = {}
  for _, i in ipairs(z.nodes) do
    for _, n in ipairs(g.nodes) do
      if n.i == i and #parts < 3 then
        parts[#parts + 1] = n.name .. (n.chance < 100 and " (" .. pct(n.chance) .. ")" or "")
      end
    end
  end
  return table.concat(parts, ", ")
end
-- Le plus court chemin en une phrase, gardé quelques secondes (une famille dépliée en demande des dizaines)
local short, shortAt = {}, {}
local function summary(id)
  local now = GetTime and GetTime() or 0
  if short[id] ~= nil and now - (shortAt[id] or 0) < 15 and (shortAt.lang == ns.LANG) then return short[id] or nil end
  if shortAt.lang ~= ns.LANG then short, shortAt = {}, { lang = ns.LANG } end
  local best
  local okZ, zones = pcall(ns.FindZones, id)
  zones = okZ and type(zones) == "table" and zones or {}
  local gather = gatherOf(id)
  local okW, where = pcall(function() return ns.ReagentWhere and ns.ReagentWhere(id, 3) end)
  for _, w in ipairs(okW and type(where) == "table" and where or {}) do
    if simple(w, zones, gather, #ns.FindFishing(id) > 0) and ns.isStr(w[1]) and w[1] ~= "" then best = w[1] .. " : " .. w[2] break end
  end
  local said = best and 1 or 0
  local function also(text) best = best and (best .. " · " .. text) or text; said = said + 1 end
  -- (ce qu'un filon ou un plant donne à coup sûr se récolte d'abord ; une gemme rare d'un filon : dit en dernier)
  local sure = gather and gather.nodes[1].chance >= 100
  local g = gather and gather.zones[1] and string.format(FrEn("À récolter : %s", "To gather: %s"), ns.UiMapName(gather.zones[1].map))
  if g and sure then also(g) end
  if zones[1] then
    also(string.format(zones[1].skin and FrEn("À dépecer : %s", "To skin: %s") or FrEn("À ramasser : %s", "To farm: %s"), ns.UiMapName(zones[1].map)))
  end
  if g and not sure then also(g) end
  -- (pêche, bancs de poissons, objets posés, contenants : deux façons au plus dans la phrase, le détail dit le reste)
  local fish, ground, boxes = ns.FindFishing(id), ns.FindGround(id), ns.FindBoxes(id)
  if fish[1] and said < 2 then also(string.format(FrEn("À pêcher : %s", "To fish: %s"), ns.UiMapName(fish[1].map))) end
  if ground[1] and said < 2 then
    also(string.format(ground[1].pool and FrEn("Bancs de poissons : %s", "Fishing pools: %s") or FrEn("Posé au sol : %s", "On the ground: %s"), ns.UiMapName(ground[1].map)))
  end
  if not best and boxes[1] then also(string.format(FrEn("Dans : %s", "Inside: %s"), boxes[1].name)) end
  if not best and NOTES[id] then best = NOTES[id] end
  -- (il se fabrique : dit d'abord, sauf si un marchand le vend — un butin de boss n'est pas le plus court chemin)
  local c = ns.FindCraft(id)
  if c then
    local made = string.format(FrEn("Se fabrique : %s %d", "Crafted: %s %d"), lineName(c.line), c.skill)
    if best and best:sub(1, #ns.Tr("Marchand")) == ns.Tr("Marchand") then best = best .. " · " .. made
    else best = best and (made .. " · " .. best) or made end
  end
  short[id], shortAt[id] = best or false, now
  return best
end
ns._FindSummaryReset = function() short, shortAt = {}, {} end -- (tests)
local function detail(list, id, base)
  local n = 0
  local IN1, IN2 = base + 26, base + 52
  -- 1) Le plus simple : marchand, pêche, récolte, dépeçage, butin connu des recettes
  local okZ, zones = pcall(ns.FindZones, id)
  zones = okZ and type(zones) == "table" and zones or {}
  local gather = gatherOf(id)
  local okW, where = pcall(function() return ns.ReagentWhere and ns.ReagentWhere(id, 6) end)
  for i, l in ipairs(okW and type(where) == "table" and where or {}) do
    if simple(l, zones, gather, #ns.FindFishing(id) > 0) then
      n = n + 1
      local way = type(l.way) == "table" and l.way or nil
      list[#list + 1] = { title = ns.isStr(l[1]) and l[1] ~= "" and l[1] or FrEn("Aussi", "Also"), key = "findw:" .. id .. ":" .. i, quality = 1, noWish = true, indent = IN1,
        icon = I .. "INV_Misc_Map_01", sub = l[2], right = way and FrEn("Repère", "Pin") or nil, rightColor = GOLD,
        onClick = way and function() pcall(ns.TrainerWaypoint, ns, way) end or nil }
    end
  end
  -- 1 bis) Il se fabrique : le métier, la compétence et ce qu'il faut ; un clic ouvre le premier composant
  local craft = ns.FindCraft(id)
  if craft then
    n = n + 1
    local parts = {}
    for _, r in ipairs(craft.reag) do parts[#parts + 1] = r.n .. " " .. r.name end
    local first = craft.reag[1]
    list[#list + 1] = { title = string.format(FrEn("Se fabrique : %s %d", "Crafted: %s %d"), lineName(craft.line), craft.skill), key = "findc:" .. id, quality = 1, noWish = true, indent = IN1,
      icon = I .. "Trade_BlackSmithing", sub = (craft.made > 1 and string.format(FrEn("donne %d · ", "makes %d · "), craft.made) or "") .. table.concat(parts, ", "),
      right = first and ns.FindName(first.id) and FrEn("Composant", "Reagent") or nil, rightColor = GOLD,
      tip = "Un clic ouvre la fiche de son premier composant.",
      onClick = first and ns.FindName(first.id) and function() hub.query = ns.FindName(first.id); again() end or nil } -- (comme si tu tapais son nom : sa fiche s'ouvre)
  end
  -- 1 ter) Il se récolte : les zones où ses filons ou ses plants sont le plus nombreux ; un clic ouvre la carte
  if gather then
    for zi, z in ipairs(gather.zones) do
      n = n + 1
      local sure = gather.nodes[1].chance >= 100
      local sub = { nodeText(gather, z), ns.N(z.n, FrEn("endroit", "spot"), FrEn("endroits", "spots")), lineName(gather.line) .. " " .. z.skill }
      if not sure then sub[#sub + 1] = yield(z.score) end
      list[#list + 1] = { title = ns.UiMapName(z.map), key = "findg:" .. id .. ":" .. z.map, quality = 1, noWish = true, indent = IN1, icon = I .. (gather.line == 182 and "Trade_Herbalism" or "Trade_Mining"),
        sub = table.concat(sub, " · "), right = FrEn("Carte", "Map"), rightColor = zi == 1 and GREEN or GOLD,
        tip = "Tous les endroits où il peut apparaître ; le jeu ne dit pas lesquels sont là en ce moment. Taux de Classic.",
        onClick = function() if ns.GatherShow then pcall(ns.GatherShow, z.map, nil, z.nodes) end end }
    end
    if #gather.zones == 0 then
      n = n + 1
      list[#list + 1] = { title = FrEn("À récolter", "To gather"), key = "findg:" .. id, quality = 1, noWish = true, indent = IN1, icon = I .. (gather.line == 182 and "Trade_Herbalism" or "Trade_Mining"),
        sub = nodeText(gather, { nodes = (function() local t = {} for _, x in ipairs(gather.nodes) do t[#t + 1] = x.i end return t end)() }) .. " · " .. lineName(gather.line) .. " " .. gather.skill }
    end
  end
  -- 1 quater) Il se pêche : les zones, le meilleur taux par prise d'abord
  do
    for zi, z in ipairs(ns.FindFishing(id)) do
      n = n + 1
      list[#list + 1] = { title = ns.UiMapName(z.map), key = "findp:" .. id .. ":" .. z.map, quality = 1, noWish = true, indent = IN1, icon = I .. "Trade_Fishing",
        sub = string.format(FrEn("À pêcher · %s des prises", "By fishing · %s of catches"), pct(z.chance)), right = FrEn("Carte", "Map"), rightColor = zi == 1 and GREEN or GOLD,
        tip = "Dans les eaux libres de la zone. Taux de Classic.",
        onClick = function() if not (ns.Restricted and ns.Restricted()) and C_Map and C_Map.OpenWorldMap then pcall(C_Map.OpenWorldMap, z.map) end end }
    end
  end
  -- 1 quinquies) Posé dans le monde : la zone, le nombre d'endroits, un repère au cœur du groupe
  for zi, z in ipairs(ns.FindGround(id)) do
    n = n + 1
    local zone = ns.UiMapName(z.map)
    list[#list + 1] = { title = zone, key = "findo:" .. id .. ":" .. z.map, quality = 1, noWish = true, indent = IN1, icon = I .. (z.pool and "Trade_Fishing" or "INV_Misc_Bag_10"),
      sub = (z.pool and FrEn("Bancs de poissons · ", "Fishing pools · ") or FrEn("Posé au sol · ", "On the ground · ")) .. ns.N(z.n, FrEn("endroit", "spot"), FrEn("endroits", "spots")), right = FrEn("Repère", "Pin"), rightColor = zi == 1 and GREEN or GOLD,
      tip = "Le repère est posé au cœur du groupe. Lieux de Classic.",
      onClick = function()
        pcall(ns.GoTo, z.map, z.x, z.y, ns.FindName(id))
        if ns.Notice then ns.Notice(string.format(FrEn("Repère posé : %s, %s", "Pin set: %s, %s"), ns.FindName(id), zone)) end
      end }
  end
  -- 1 sexies) Dans un objet qui s'ouvre (palourde, caisse) ; s'il est connu de la page, un clic ouvre sa fiche
  for _, b in ipairs(ns.FindBoxes(id)) do
    n = n + 1
    local known = ns.FindName(b.id)
    list[#list + 1] = { title = FrEn("Dans : ", "Inside: ") .. b.name, key = "findb:" .. id .. ":" .. b.id, quality = 1, noWish = true, indent = IN1, icon = itemIcon(b.id),
      sub = string.format(FrEn("%s de chances à l'ouverture", "%s chance when opened"), pct(b.chance)), right = known and FrEn("Voir", "Show") or nil, rightColor = GOLD,
      onClick = known and function() hub.query = known; again() end or nil }
  end
  -- 2) Les meilleures zones où le ramasser ou le dépecer
  for zi, z in ipairs(zones) do
    n = n + 1
    local parts = {}
    if z.skin then parts[#parts + 1] = FrEn("À dépecer", "By skinning") end
    if z.elite then parts[#parts + 1] = FrEn("Monstres élites", "Elite monsters") end
    if levels(z.lo, z.hi) then parts[#parts + 1] = levels(z.lo, z.hi) end
    parts[#parts + 1] = yield(z.score)
    list[#list + 1] = { title = ns.UiMapName(z.map), key = "findz:" .. id .. ":" .. z.map, quality = 1, noWish = true, indent = IN1, icon = I .. "INV_Misc_Map02",
      sub = table.concat(parts, " · "), right = zi == 1 and FrEn("Meilleure zone", "Best zone") or FrEn("Zone", "Zone"), rightColor = zi == 1 and GREEN or GREY,
      tip = z.elite and "Aucun monstre ordinaire ne le donne : seuls des élites. Nombre d'individus × taux. Valeurs de Classic."
        or "Compté sur les monstres ordinaires de la zone, ni élites ni rares : nombre d'individus × taux. Valeurs de Classic." }
    for _, m in ipairs(z.mobs) do
      local name = m.name or FrEn("Monstre", "Monster")
      local sub = {}
      if levels(m.lo, m.hi) then sub[#sub + 1] = levels(m.lo, m.hi) end
      sub[#sub + 1] = string.format(z.skin and FrEn("%s en le dépeçant", "%s by skinning") or FrEn("%s de chances", "%s chance"), pct(m.chance))
      sub[#sub + 1] = ns.N(m.count, FrEn("individu", "spawn"), FrEn("individus", "spawns"))
      local walks = ns.MobHasPath and ns.MobHasPath(m.npc)
      if walks then sub[#sub + 1] = FrEn("patrouille", "patrols") end
      list[#list + 1] = { title = name, key = "findm:" .. id .. ":" .. z.map .. ":" .. m.npc, quality = 1, noWish = true, indent = IN2,
        icon = I .. "Ability_Hunter_SniperShot", face = m.disp, sub = table.concat(sub, " · "), right = FrEn("Repère", "Pin"), rightColor = GOLD,
        onClick = function()
          -- (le repère au cœur de son groupe ; s'il patrouille, sa ronde est tracée en plus)
          pcall(ns.GoTo, z.map, m.x, m.y, name)
          if walks and ns.PathToggle and not ns.PathShown("find:" .. m.npc) then pcall(ns.PathToggle, "find:" .. m.npc, m.npc, name) end
          if ns.Notice then ns.Notice(string.format(FrEn("Repère posé : %s, %s", "Pin set: %s, %s"), name, ns.UiMapName(z.map))) end
        end }
    end
  end
  -- 3) L'hôtel des ventes, pour comparer avec le temps passé à le ramasser
  local unit = price(id)
  list[#list + 1] = { title = FrEn("Hôtel des ventes", "Auction house"), key = "finda:" .. id, quality = 1, noWish = true, indent = IN1, icon = I .. "INV_Misc_Coin_01",
    sub = unit and string.format(FrEn("%s l'unité au dernier relevé", "%s each at the last scan"), ns.MoneyShort(unit))
      or FrEn("Pas de prix connu : il n'a pas été vu en vente à ton dernier passage", "No known price: not seen for sale on your last visit"),
    titleColor = not unit and GREY or nil }
  if n == 0 then
    list[#list + 1] = { title = NOTES[id] and FrEn("Comment l'obtenir", "How to get it") or FrEn("Aucune source connue", "No known source"), key = "findn:" .. id, quality = 1, noWish = true, indent = IN1, icon = I .. "INV_Misc_QuestionMark",
      sub = NOTES[id] or FrEn("Il vient d'un donjon, d'une quête ou d'un coffre que l'addon ne connaît pas.", "It comes from a dungeon, a quest or a chest the addon does not know."), titleColor = not NOTES[id] and GREY or nil }
  end
end

-- La ligne d'un objet : son nom, le plus court chemin en une phrase, son prix
local function itemRow(list, id, base, tag)
  base = base or 0
  local name = ns.FindName(id)
  if not name then return end
  local best = summary(id)
  local unit = price(id)
  -- (tag : le même objet peut figurer deux fois sur la page, dans « Souvent cherchés » et dans sa famille)
  local me = (tag or "") .. id
  list[#list + 1] = { title = name, key = "find:" .. me, quality = 1, noWish = true, icon = itemIcon(id), indent = base > 0 and base or nil,
    sub = best or FrEn("Pas de source connue", "No known source"), titleColor = not best and GREY or nil,
    right = unit and ns.MoneyShort(unit) or "", rightColor = GOLD,
    onClick = function() S.open = S.open ~= me and me or nil; again() end }
  if S.open == me then detail(list, id, base) end
end

PAGE_FUNCS.find = function()
  clearToolbar()
  hub.pageTitle:SetText(FrEn("Où trouver", "Where to find"))
  local q = ns.isStr(hub.query) and hub.query or ""
  local list = {}
  local found, total, exact = ns.FindSearch(q)
  if #found > 0 then
    -- (un seul résultat, ou le nom exact : sa fiche s'ouvre toute seule, une fois par recherche — on peut la refermer)
    if q ~= S.asked then
      S.asked = q
      if #found == 1 or exact then S.open = tostring(exact or found[1]) end
    end
    hub.pageSub:SetText(total > #found and string.format(FrEn("%d objets trouvés, les %d premiers affichés. Précise ta recherche.", "%d items found, the first %d shown. Narrow your search."), total, #found)
      or ns.LANG == "en" and (total == 1 and "1 item found." or total .. " items found. Click one to see where it comes from.")
      or (total == 1 and "1 objet trouvé." or total .. " objets trouvés. Clique sur l'un d'eux pour voir d'où il vient."))
    for _, id in ipairs(found) do itemRow(list, id) end
    showRows(list)
    return
  end
  if ns.Fold(q):gsub("%s", "") ~= "" and #ns.Fold(q):gsub("%s", "") >= 2 then
    hub.pageSub:SetText(FrEn("Rien à ce nom parmi les ingrédients des métiers et des réputations.", "Nothing by that name among profession and reputation ingredients."))
    showRows({}, FrEn("Aucun ingrédient à ce nom. Essaie un mot plus court.", "No ingredient by that name. Try a shorter word."))
    return
  end
  S.asked = nil
  hub.pageSub:SetText(FrEn("Tape le nom d'un ingrédient dans la barre de recherche : la page dit où le récupérer le plus facilement.",
    "Type an ingredient's name in the search box: the page tells where to get it most easily."))
  list[#list + 1] = { header = FrEn("Souvent cherchés", "Often looked for") }
  for _, id in ipairs(OFTEN) do itemRow(list, id) end
  -- Toute la liste, par familles : une famille dépliée à la fois
  local fams = ns.FindFamilies()
  local total = 0
  for _, f in ipairs(fams) do total = total + #f.ids end
  list[#list + 1] = { header = FrEn("Toute la liste", "The whole list"), count = total }
  for _, f in ipairs(fams) do
    local info = FAMILY[f.key] or FAMILY.other
    local openF = S.fam == f.key
    list[#list + 1] = { title = info[1], key = "findf:" .. f.key, quality = 1, noWish = true, icon = itemIcon(f.ids[1]), -- (l'image de son premier objet : toujours une image que le jeu a)
      sub = ns.N(#f.ids, FrEn("objet", "item"), FrEn("objets", "items")), right = openF and FrEn("Replier", "Fold") or FrEn("Voir", "Show"), rightColor = GOLD,
      onClick = function() S.fam = not openF and f.key or nil; again() end }
    if openF then for _, id in ipairs(f.ids) do itemRow(list, id, 26, "f") end end
  end
  showRows(list)
end
end)
