-- FORGEVER — page « Monstres à marquer » (Progression) : pour chaque zone, les monstres que la macro du crâne cible et marque,
-- du premier choix au dernier. Un clic sur un monstre ouvre ce qu'on peut faire avec. Macro : ConfortCrane.lua.
local ADDON, ns = "FORGEVER", FORGEVER_NS -- (module Monstres : la table partagée de FORGEVER, Data.lua)
ns.DeferModule("perso", function()
if not ns.HubEnv then return end
if setfenv then setfenv(1, ns.HubEnv) end
local FrEn = ns.FrEn
local GREEN, GREY, GOLD = { 0.35, 1, 0.45 }, { 0.6, 0.6, 0.62 }, { 1, 0.82, 0.3 }
local I = "Interface\\Icons\\"
local SKULL = "Interface\\TargetingFrame\\UI-RaidTargetingIcon_8"
local open = nil -- monstre ouvert : « clé:nom »
local function again() ns:ShowHub("skull") end

PAGE_FUNCS.skull = function()
  clearToolbar()
  hub.pageTitle:SetText("Monstres à marquer")
  hub.pageSub:SetText("Un appui sur ta macro cible le premier monstre trouvé près de toi et lui met un crâne.")
  local here, zone = ns.SkullZone()
  local all = type(ns.db.skullMobs) == "table" and ns.db.skullMobs or {}
  local mine, on = ns.SkullList(here), ns:ConfortOn("skullMacro") and ns.SkullHasMacro()
  toolButton(1, "Ajouter ma cible", 140, function() ns.SkullAddTarget(); again() end, nil, "primary").tip = "Cible un monstre dans le jeu, puis clique ici : il s'ajoute à la zone où tu es"
  toolButton(2, on and "Reprendre le bouton" or "Mettre le bouton sur ma barre", on and 160 or 210, function() ns.SkullButton(); again() end, nil, "ghost").tip = "La macro vient sur ta souris : pose-la sur ta barre d'action"

  local list, total = {}, 0
  -- Un monstre déjà choisi, retrouvé par son nom parmi les monstres et les rares de sa zone : son portrait, ses numéros
  local faces, numbers = {}, {}
  local function known(key)
    if not faces[key] then
      local f, n = {}, {}
      for _, m in ipairs(ns.isNum(key) and ns.ZoneMobs and ns.ZoneMobs(key) or {}) do
        if m.disp and not f[m.name] then f[m.name] = m.disp end
        n[m.name] = n[m.name] or m.ids
      end
      for _, r in ipairs(ns.RareList and ns.RareList() or {}) do
        local tn = ns.RareTargetName and ns.RareTargetName(r) or r.name
        if tn and ns.isNum(r.disp) and r.disp > 0 and not f[tn] then f[tn] = r.disp end
        if tn then n[tn] = n[tn] or { r.id } end
      end
      faces[key], numbers[key] = f, n
    end
    return faces[key], numbers[key]
  end
  local function faceOf(key, name) return (known(key))[name] end
  -- Sa ronde sur la carte (Trajets.lua) : une ligne pour la tracer ou l'effacer, s'il patrouille
  local function pathRow(key, name, id, ids)
    ids = ids or select(2, known(key))[name]
    if not (ns.MobHasPath and ids and ns.MobHasPath(ids)) then return end
    local pk = "skull:" .. name
    local on = ns.PathShown(pk)
    list[#list + 1] = { title = on and FrEn("Effacer sa ronde de la carte", "Remove its patrol from the map") or FrEn("Voir sa ronde sur la carte", "Show its patrol on the map"),
      key = "skullpath:" .. id, quality = 1, noWish = true, indent = 26, icon = I .. "INV_Misc_Map_01", titleColor = on and GREEN or nil,
      sub = on and FrEn("Tracée sur la carte du monde, une couleur par individu", "Drawn on the world map, one colour per individual")
        or FrEn("Le chemin qu'il parcourt, tracé sur la carte du monde", "The route it walks, drawn on the world map"),
      onClick = function()
        local now, map = ns.PathToggle(pk, ids, name)
        if now then ns.PathOpenMap(map) end
        again()
      end }
  end
  local function group(key, title)
    local names = ns.SkullList(key)
    if #names == 0 then return end
    list[#list + 1] = { header = title, count = #names }
    local _, fits = ns.SkullBody(names)
    for i, n in ipairs(names) do
      total = total + 1
      local id = key .. ":" .. n
      local shut = i > (fits or 0)
      list[#list + 1] = { title = n, key = "skull:" .. id, quality = 1, noWish = true, icon = SKULL, face = faceOf(key, n),
        sub = shut and FrEn("La macro est pleine : retire un monstre au-dessus", "The macro is full: remove a monster above") or i == 1 and FrEn("Ciblé en premier", "Targeted first") or FrEn("S'il n'y a aucun des précédents près de toi", "If none of the previous ones is near you"),
        right = FrEn(i .. (i == 1 and "er" or "e") .. " choix", "Choice " .. i), rightColor = shut and GREY or i == 1 and GREEN or GOLD,
        onClick = function() open = open ~= id and id or nil; again() end }
      if open == id then
        if i > 1 then
          list[#list + 1] = { title = FrEn("Cibler en premier", "Target first"), key = "skulltop:" .. id, quality = 1, noWish = true, indent = 26, icon = I .. "Ability_Hunter_SniperShot", onClick = function() ns.SkullAdd(n, key, nil, true); again() end }
        end
        pathRow(key, n, id)
        list[#list + 1] = { title = FrEn("Retirer de la liste", "Remove from the list"), key = "skulldel:" .. id, quality = 1, noWish = true, indent = 26, icon = I .. "Spell_ChargeNegative", onClick = function() open = nil; ns.SkullRemove(n, key); again() end }
      end
    end
  end
  if here then group(here, zone or FrEn("Ta zone", "Your zone")) end
  -- Ce qui reste à proposer pour la zone, chaque monstre une seule fois : autour de toi, rares, puis toute la zone
  local offered = {}
  local function offer(title, mobs, icon)
    local rows = {}
    for _, m in ipairs(mobs) do
      if not offered[m.name] and not ns.SkullHas(m.name, here) then offered[m.name] = true; rows[#rows + 1] = m end
    end
    if #rows == 0 then return end
    list[#list + 1] = { header = title, count = #rows }
    for _, m in ipairs(rows) do
      -- (27/12/2026, « tracer une ronde en un clic » : un monstre qui patrouille s'ouvre sur deux choix, voir sa ronde
      --  ou l'ajouter — plus besoin de le mettre dans la macro pour voir son trajet ; les autres : un clic les ajoute)
      local ids = m.ids or select(2, known(here))[m.name]
      local walks = ns.MobHasPath and ids and ns.MobHasPath(ids)
      local id = "mob:" .. m.name
      local add = function() open = nil; ns.SkullAdd(m.name, here, zone); again() end
      list[#list + 1] = { title = m.name, key = "skullmob:" .. m.name, quality = 1, noWish = true, icon = icon, face = m.disp or faceOf(here, m.name),
        sub = ns.SkullLevelText(m) .. (walks and " · " .. FrEn("patrouille", "patrols") or ""),
        right = not walks and FrEn("Ajouter", "Add") or ns.PathShown("skull:" .. m.name) and FrEn("Ronde tracée", "Patrol shown") or FrEn("Ronde ou ajout", "Patrol or add"),
        rightColor = walks and ns.PathShown("skull:" .. m.name) and GREEN or GOLD,
        onClick = walks and function() open = open ~= id and id or nil; again() end or add }
      if walks and open == id then
        pathRow(here, m.name, id, ids)
        list[#list + 1] = { title = FrEn("Ajouter à ma liste", "Add to my list"), key = "skulladd:" .. id, quality = 1, noWish = true, indent = 26, icon = SKULL,
          sub = FrEn("Ta macro le ciblera et lui mettra un crâne", "Your macro will target it and put a skull on it"), onClick = add }
      end
    end
  end
  if here then offer(FrEn("Autour de toi", "Around you"), ns.SkullAround(), I .. "Ability_Hunter_SniperShot") end
  -- Rares de la zone pas encore choisis (module Rares) : un clic les ajoute
  if here and ns.RareList then
    local rares = {}
    for _, r in ipairs(ns.RareList()) do
      -- (le nom mis dans la macro est celui de ton jeu : ns.RareTargetName ; sans nom sûr, le rare n'est pas proposé)
      local tn = ns.RareTargetName and ns.RareTargetName(r) or r.name
      for _, p in ipairs(r.places) do if tn and p.map == here and not ns.SkullHas(tn, here) and not offered[tn] then rares[#rares + 1] = r; offered[tn] = true break end end
    end
    if #rares > 0 then
      list[#list + 1] = { header = FrEn("Rares de cette zone à ajouter", "Rares of this zone to add"), count = #rares }
      for _, r in ipairs(rares) do
        local tn = ns.RareTargetName and ns.RareTargetName(r) or r.name
        local walks = ns.MobHasPath and ns.MobHasPath(r.id)
        local id = "rare:" .. r.id
        local add = function() open = nil; ns.SkullAdd(tn, here, zone); again() end
        list[#list + 1] = { title = r.name, key = "skullrare:" .. r.id, quality = 1, noWish = true, icon = I .. "Ability_Hunter_MarkedForDeath", face = r.disp,
          sub = ns.RareLevelText(r) .. (walks and " · " .. FrEn("patrouille", "patrols") or ""),
          right = not walks and FrEn("Ajouter", "Add") or ns.PathShown("skull:" .. tn) and FrEn("Ronde tracée", "Patrol shown") or FrEn("Ronde ou ajout", "Patrol or add"),
          rightColor = walks and ns.PathShown("skull:" .. tn) and GREEN or GOLD,
          onClick = walks and function() open = open ~= id and id or nil; again() end or add }
        if walks and open == id then
          pathRow(here, tn, id, r.id)
          list[#list + 1] = { title = FrEn("Ajouter à ma liste", "Add to my list"), key = "skulladd:" .. id, quality = 1, noWish = true, indent = 26, icon = SKULL,
            sub = FrEn("Ta macro le ciblera et lui mettra un crâne", "Your macro will target it and put a skull on it"), onClick = add }
        end
      end
    end
  end
  if here then offer(FrEn("Monstres de cette zone", "Monsters of this zone"), ns.SkullZoneMobs(here), I .. "Ability_Hunter_SniperShot") end
  local others = {}
  for k, z in pairs(all) do if k ~= here then others[#others + 1] = { k, z.name or (ns.isNum(k) and ns.UiMapName(k)) or "?" } end end
  table.sort(others, function(a, b) if a[2] ~= b[2] then return ns.Fold(a[2]) < ns.Fold(b[2]) end return tostring(a[1]) < tostring(b[1]) end)
  for _, o in ipairs(others) do group(o[1], o[2]) end

  ns._Hero({ icon = I .. "INV_Misc_Bone_HumanSkull_01", over = zone or FrEn("Ta zone", "Your zone"),
    title = mine[1] or FrEn("Aucun monstre choisi ici", "No monster picked here"),
    line = not on and FrEn("Mets le bouton sur ta barre pour t'en servir.", "Put the button on your bar to use it.")
      or #mine > 0 and FrEn("Ta macro est prête pour cette zone.", "Your macro is ready for this zone.") or FrEn("Ici, ta macro met un crâne sur ta cible.", "Here, your macro puts a skull on your target."),
    stats = { { #mine, FrEn("dans cette zone", "in this zone") }, { total, FrEn("au total", "in total") } },
    head = FrEn("Comment faire", "How to"), rows = {
      { icon = I .. "Ability_Hunter_SniperShot", title = FrEn("1. Choisis un monstre", "1. Pick a monster"), sub = FrEn("Dans la liste, ou « Ajouter ma cible »", "From the list, or “Add my target”") },
      { icon = I .. "INV_Misc_Bone_HumanSkull_01", title = FrEn("2. Pose le bouton", "2. Place the button"), sub = FrEn("Une seule fois, sur ta barre", "Only once, on your bar") },
      { icon = SKULL, title = FrEn("3. Appuie dessus", "3. Press it"), sub = FrEn("Il change tout seul avec la zone", "It changes with the zone by itself") } } })
  showRows(list, FrEn("Cible un monstre, puis clique sur « Ajouter ma cible ».", "Target a monster, then click “Add my target”."))
end
end)
