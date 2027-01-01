-- FORGEVER — page « Rares et coffres » (Progression) : les rares de ta zone, d'une autre zone ou à ton niveau, avec leur
-- portrait et leur butin ; un clic ouvre la fiche (butin, lieux, réapparition). Données et détection : Rares.lua.
local ADDON, ns = "FORGEVER", FORGEVER_NS -- (module Rares : la table partagée de FORGEVER, Data.lua)

ns.DeferModule("perso", function()
if not ns.HubEnv then return end
if setfenv then setfenv(1, ns.HubEnv) end
local FrEn = ns.FrEn
local GREEN, GREY, GOLD, RED = { 0.35, 1, 0.45 }, { 0.6, 0.6, 0.62 }, { 1, 0.82, 0.3 }, { 1, 0.5, 0.4 }
local MASK = "Interface\\CharacterFrame\\TempPortraitAlphaMask"
local I = "Interface\\Icons\\"
local S = { zone = nil, show = "all", open = nil } -- zone : nil (la tienne), "lvl" (à ton niveau), ou une carte
ns._RareView = S -- (un rare suivi comme une quête rouvre sa fiche)
ns._RaresView = S

local function level() local l = UnitLevel and UnitLevel("player"); return ns.isNum(l) and l > 0 and l or 60 end
local function onMap(r, map) for _, p in ipairs(r.places) do if p.map == map then return p end end end
local function zones(r)
  local out = {}
  for _, p in ipairs(r.places) do out[#out + 1] = ns.UiMapName(p.map) end
  return table.concat(out, ", ")
end
-- Rares tués et butin : retenus seulement avec l'alerte ou les points allumés (Rares.lua)
local function tracked() return ns:ConfortOn("rareAlert") or ns:ConfortOn("rareDots") end
local function setZone(z) S.zone = z; S.open = nil; resetScroll(); ns:ShowHub("rares") end

-- La carte d'un rare : portrait, nom, niveau, où tu en es, et son butin en icônes
local function parts(c)
  local x = rawget(c, "rareP")
  if x then return x end
  x = { loot = {}, edge = {} }
  c.rareP = x
  local function keep(t) c.extra[#c.extra + 1] = t; return t end
  x.ring = keep(c:CreateTexture(nil, "ARTWORK", nil, 1)); x.ring:SetTexture(MEDIA .. "circle"); x.ring:SetSize(44, 44); x.ring:SetPoint("LEFT", 10, 0)
  x.face = keep(c:CreateTexture(nil, "ARTWORK", nil, 2)); x.face:SetSize(40, 40); x.face:SetPoint("CENTER", x.ring, "CENTER"); pcall(x.face.SetMask, x.face, MASK)
  for i = 1, 4 do
    x.edge[i] = keep(c:CreateTexture(nil, "ARTWORK", nil, 1)); x.edge[i]:SetTexture(WHITE); x.edge[i]:SetSize(30, 30); x.edge[i]:SetPoint("RIGHT", -176 - (i - 1) * 34, 0)
    x.loot[i] = keep(c:CreateTexture(nil, "ARTWORK", nil, 2)); x.loot[i]:SetSize(27, 27); x.loot[i]:SetPoint("CENTER", x.edge[i], "CENTER"); x.loot[i]:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  end
  return x
end
local function drawRare(c, _, d, w)
  local r, x, s = d.rare, parts(c), skin()
  c.plate:SetVertexColor(rgb(ns._Tones().row))
  c.edge = S.open == r.id and accent() or false
  x.ring:SetVertexColor(rgb(d.kill and GREY or r.elite and GOLD or accent())); x.ring:Show()
  ns.RareFace(x.face, r); x.face:SetAlpha(d.kill and 0.5 or 1); x.face:Show()
  local n = math.min(4, #d.drops)
  for i = 1, 4 do
    local l = d.drops[i]
    x.edge[i]:SetShown(l ~= nil); x.loot[i]:SetShown(l ~= nil)
    if l then
      local q = ns.DBItem(l.id)
      local col = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[q and q.q or 2]
      x.loot[i]:SetTexture(itemIcon(l.id))
      if d.useful == l.id then x.edge[i]:SetVertexColor(rgb(GREEN)) else x.edge[i]:SetVertexColor(col and col.r or 0.3, col and col.g or 0.3, col and col.b or 0.35) end
    end
  end
  for _, t in ipairs({ c.name, c.sub, c.foot, c.val }) do t:ClearAllPoints(); t:SetAlpha(1) end
  local tw = math.max(80, w - 66 - 184 - n * 34)
  for _, t in ipairs({ c.name, c.sub }) do t:SetJustifyH("LEFT"); t:SetWidth(tw) end
  c.name:SetPoint("TOPLEFT", 66, -12); c.sub:SetPoint("TOPLEFT", 66, -32)
  for _, t in ipairs({ c.val, c.foot }) do t:SetJustifyH("RIGHT"); t:SetWidth(160) end
  c.val:SetPoint("TOPRIGHT", -12, -12); c.foot:SetPoint("TOPRIGHT", -12, -32)
  ns.SetShownText(c.name, r.name); c.name:SetTextColor(rgb(d.kill and GREY or s.text))
  ns.SetShownText(c.sub, d.sub); c.sub:SetTextColor(rgb(r.lo > level() + 3 and RED or s.muted))
  ns.SetShownText(c.val, d.state); c.val:SetTextColor(rgb(d.stateColor))
  ns.SetShownText(c.foot, d.when or ""); c.foot:SetTextColor(rgb(s.muted))
end

local function info(r, map)
  local kill, seen = ns.RareKills(r.id), ns.RareSeen(r.id)
  local up = ns.RareUseful(r)[1]
  local lvl = level()
  local ret = ns.RareReturnText(r, seen)
  local d = { key = "rare:" .. r.id, title = r.name, rare = r, kill = kill, useful = up and up.d.id, drops = ns.RareLoot(r), cell = 1, cellH = 60, draw = drawRare, noWish = true, quality = 1,
    sub = ns.RareLevelText(r) .. (map and "" or " · " .. zones(r)) .. (r.green and " · " .. FrEn("objet vert à chaque fois", "green item every time") or ""),
    onClick = function() S.open = S.open ~= r.id and r.id or nil; ns:ShowHub("rares") end }
  if up then
    for i, l in ipairs(d.drops) do if l.id == up.d.id then table.remove(d.drops, i); table.insert(d.drops, 1, l) break end end
  end
  if seen and not seen.dead and time() - seen.t < 3600 then d.state, d.stateColor = FrEn("vu il y a peu", "seen recently"), GREEN
  elseif kill then d.state, d.stateColor = FrEn("tué " .. kill.n .. " fois", "killed " .. ns.N(kill.n, "time", "times")), GREY
  elseif r.lo > lvl + 3 then d.state, d.stateColor = FrEn("trop fort pour toi", "too strong for you"), RED
  elseif up then d.state, d.stateColor = FrEn("butin utile", "useful loot"), GREEN
  else d.state, d.stateColor = FrEn("à trouver", "to find"), GOLD end
  d.when = ret or seen and ns.RareSeenText(seen) or ns.RareRespawnText(r) and FrEn("revient en ", "back in ") .. ns.RareRespawnText(r) or nil
  return d
end
-- Sa fiche, sous sa carte : le butin, puis les lieux
local function sheet(list, r)
  local drops = ns.RareLoot(r)
  for _, l in ipairs(drops) do
    list[#list + 1] = { id = l.id, key = "rloot:" .. r.id .. ":" .. l.id, indent = 26,
      sub = l.own and FrEn("ramassé " .. l.own .. " fois", "looted " .. ns.N(l.own, "time", "times")) or l.pct > 0 and string.format(FrEn("environ %d %% de chances", "about %d %% chance"), l.pct) or FrEn("tombe sur lui", "drops from it") }
  end
  if #drops == 0 then
    list[#list + 1] = { title = r.green and FrEn("Un objet vert au hasard à chaque fois", "A random green item every time") or FrEn("Pas de butin connu à lui", "No known drop of its own"), quality = 1, noWish = true, indent = 26, icon = I .. "INV_Misc_Bag_10",
      sub = tracked() and FrEn("Ce que tu ramasses sur lui s'ajoutera ici.", "What you loot from it will show up here.")
        or FrEn("Avec l'alerte ou les points allumés, ce que tu ramasses sur lui s'ajoutera ici.", "With the alert or the points on, what you loot from it will show up here.") }
  end
  if ns._FollowRow then ns._FollowRow(list, "rare", r.id, true, FrEn("Où le chercher, sous tes quêtes ; la flèche passe d'un endroit à l'autre", "Where to look for it, under your quests; the arrow goes from one spot to the next"), function() ns:ShowHub("rares") end) end
  local near, dist = ns.RareNearest(r)
  for _, p in ipairs(r.places) do
    local here = near and near[1] == p.map
    list[#list + 1] = { title = ns.UiMapName(p.map), key = "rplace:" .. r.id .. ":" .. p.map, quality = 1, noWish = true, indent = 26, icon = I .. "INV_Misc_Map_01",
      sub = #p.pts == 0 and FrEn("Lieu exact pas encore connu", "Exact place not known yet") or ns.N(#p.pts, FrEn("endroit possible", "possible spot"), FrEn("endroits possibles", "possible spots")), right = #p.pts > 0 and ns.Tr("Voir sur la carte") or nil, rightColor = GOLD,
      onClick = #p.pts > 0 and function() if here and dist then ns.GoRare(r) else ns.GoRare(r, p.map, p.pts[1][1], p.pts[1][2]) end end or nil }
  end
  -- Sa ronde sur la carte (Trajets.lua), s'il patrouille
  if ns.MobHasPath and ns.MobHasPath(r.id) then
    local pk = "rare:" .. r.id
    local on = ns.PathShown(pk)
    list[#list + 1] = { title = on and FrEn("Effacer sa ronde de la carte", "Remove its patrol from the map") or FrEn("Voir sa ronde sur la carte", "Show its patrol on the map"),
      key = "rpath:" .. r.id, quality = 1, noWish = true, indent = 26, icon = I .. "INV_Misc_Map_01", titleColor = on and GREEN or nil,
      sub = on and FrEn("Tracée sur la carte du monde", "Drawn on the world map") or FrEn("Le chemin qu'il parcourt, tracé sur la carte du monde", "The route it walks, drawn on the world map"),
      onClick = function()
        local now, map = ns.PathToggle(pk, r.id, r.name)
        if now then ns.PathOpenMap(map) end
        ns:ShowHub("rares")
      end }
  end
  -- Le mettre dans la macro du crâne de sa zone (ConfortCrane.lua)
  local first = r.places[1]
  local tname = ns.RareTargetName(r)
  if first and ns.SkullAdd and tname then
    local has = ns.SkullHas(tname, first.map)
    list[#list + 1] = { title = has and FrEn("Dans ta macro du crâne", "In your skull macro") or FrEn("Ajouter à la macro du crâne", "Add to the skull macro"), key = "rskull:" .. r.id, quality = 1, noWish = true, indent = 26, icon = I .. "INV_Misc_Bone_HumanSkull_01",
      sub = ns.UiMapName(first.map), titleColor = has and GREEN or nil, onClick = function() if has then ns:ShowHub("skull") else ns.SkullAdd(tname, first.map, ns.UiMapName(first.map)); ns:ShowHub("rares") end end }
  end
  local notes = {}
  if ns.RareRespawnText(r) then notes[#notes + 1] = FrEn("Réapparition de ", "Respawns in ") .. ns.RareRespawnText(r) .. FrEn(", d'après Classic", ", from Classic") end
  if r.unseen then notes[#notes + 1] = FrEn("pas encore confirmé sur Forever", "not confirmed on Forever yet") end
  if r.learned then notes[#notes + 1] = FrEn("ajouté par toi en le croisant", "added when you came across it") end
  if #notes > 0 then list[#list + 1] = { title = table.concat(notes, " · "), quality = 1, noWish = true, indent = 26, icon = I .. "INV_Misc_PocketWatch_01", titleColor = GREY } end
end

PAGE_FUNCS.rares = function()
  clearToolbar()
  hub.pageTitle:SetText("Rares et coffres")
  local q = hub.query and ns.Fold(hub.query) or ""
  local all, lvl, here = ns.RareList(), level(), (ns._RarePlace())
  -- Zones qui ont des rares, par nom
  local count, choices = {}, {}
  for _, r in ipairs(all) do for _, p in ipairs(r.places) do count[p.map] = (count[p.map] or 0) + 1 end end
  -- (repli pour cet affichage seulement : S.zone reste le choix du joueur, « Ta zone » revient en changeant de zone)
  local zone = S.zone
  if zone == nil and not (here and count[here]) then zone = "lvl" end
  if zone ~= nil and zone ~= "lvl" and not count[zone] then zone = "lvl" end
  local map = zone == nil and here or zone ~= "lvl" and zone or nil
  for m in pairs(count) do if ns.MapNameOrNil(m) then choices[#choices + 1] = { m, ns.UiMapName(m) } end end
  table.sort(choices, function(a, b) return ns.Fold(a[2]) < ns.Fold(b[2]) end)
  table.insert(choices, 1, { "lvl", FrEn("Partout, à ton niveau", "Everywhere, at your level") })
  if here and count[here] then table.insert(choices, 1, { false, FrEn("Ta zone", "Your zone") }) end
  ns._ToolChoice(1, "Zone", choices, zone or false, function(v) setZone(v or nil) end)
  ns._ToolChoice(2, "Afficher", { { "all", FrEn("Tous", "All") }, { "todo", FrEn("Jamais tués", "Never killed") }, { "good", FrEn("Butin utile", "Useful loot") } }, S.show, function(v) S.show = v; resetScroll(); ns:ShowHub("rares") end)
  local alert = ns:ConfortOn("rareAlert")
  toolButton(3, alert and "Alerte allumée" or "Allumer l'alerte", 130, function() ns:SetConfort("rareAlert", not alert); ns:ShowHub("rares") end, nil, alert and "ghost" or "primary").tip = "Une petite carte à l'écran quand un rare est près de toi"
  local dotsOn = ns:ConfortOn("rareDots")
  toolButton(4, dotsOn and "Points sur la carte : oui" or "Points sur la carte : non", 176, function() ns:SetConfort("rareDots", not dotsOn); ns:ShowHub("rares") end, nil, "ghost").tip = "Montre les rares sur la carte du monde"

  -- Ce qui est montré (recherche : partout)
  local picked = {}
  for _, r in ipairs(all) do
    local ok
    if q ~= "" then
      ok = ns.Fold(r.name):find(q, 1, true) or ns.Fold(r.en):find(q, 1, true) or ns.Fold(zones(r)):find(q, 1, true)
      if not ok then for _, l in ipairs(r.loot) do local n = ns.KeptItemName and ns.KeptItemName(l.id); if ns.isStr(n) and ns.Fold(n):find(q, 1, true) then ok = true break end end end
    elseif map then ok = onMap(r, map)
    else ok = r.lo > 0 and r.lo <= math.max(12, lvl + 2) and r.hi >= lvl - 6 end -- (tout petit niveau : les premiers rares du jeu)
    if ok or S.open == r.id then picked[#picked + 1] = info(r, q == "" and map or nil) end
  end
  local total, done, good = #picked, 0, 0
  for _, d in ipairs(picked) do if d.kill then done = done + 1 end; if d.useful then good = good + 1 end end
  local best = {}
  for _, d in ipairs(picked) do
    if not d.kill and d.rare.lo <= lvl + 3 then
      local _, dist = ns.RareNearest(d.rare)
      best[#best + 1] = { d = d, score = (d.useful and 0 or 1000) + (dist or 300) + math.abs(lvl - d.rare.lo) }
    end
  end
  table.sort(best, function(a, b) if a.score ~= b.score then return a.score < b.score end return a.d.rare.id < b.d.rare.id end)

  local list = {}
  local function group(title, keep)
    local sub = {}
    for _, d in ipairs(picked) do
      if keep(d) and (S.show == "all" or S.open == d.rare.id or S.show == "todo" and not d.kill or S.show == "good" and d.useful) then sub[#sub + 1] = d end
    end
    if #sub == 0 then return end
    list[#list + 1] = { header = title, count = #sub }
    for _, d in ipairs(sub) do list[#list + 1] = d; if S.open == d.rare.id then sheet(list, d.rare) end end
  end
  group(FrEn("À trouver", "To find"), function(d) return not d.kill end)
  group(FrEn("Déjà tués", "Already killed"), function(d) return d.kill ~= nil end)
  -- Les coffres de la zone : par sorte, un clic les montre sur la carte
  local chests, places = map and q == "" and ns.RareChests(map) or {}, 0
  for _, c in ipairs(chests) do places = places + #c.pts end
  if places > 0 and S.show == "all" then
    list[#list + 1] = { header = FrEn("Coffres de la zone", "Chests in this zone"), count = places }
    for _, c in ipairs(chests) do
      list[#list + 1] = { title = c.name, key = "chest:" .. c.name, quality = 1, noWish = true, icon = I .. "INV_Box_02", sub = ns.N(#c.pts, FrEn("endroit possible, quelques coffres à la fois", "possible spot, a few chests at a time"), FrEn("endroits possibles, quelques coffres à la fois", "possible spots, a few chests at a time")),
        right = ns.Tr("Voir sur la carte"), rightColor = GOLD, onClick = function()
          ns:SetConfort("rareChests", true)
          if ns.Restricted() then ns.Notice("En combat, l'addon ne peut pas changer la carte.") elseif C_Map and C_Map.OpenWorldMap then pcall(C_Map.OpenWorldMap, map) end
        end }
    end
  end
  hub.pageSub:SetText("Clique sur un rare pour son butin et ses lieux. En vert : ce qui t'améliore.")
  local rows = {}
  for i = 1, math.min(3, #best) do
    local d = best[i].d
    local up = ns.RareUseful(d.rare)[1]
    rows[i] = { icon = up and itemIcon(up.d.id) or I .. "INV_Misc_Map_01", title = d.rare.name, sub = up and (ns:ItemLinkOrName(up.d.id):gsub("[%[%]]", "")) or ns.RareLevelText(d.rare) .. " · " .. zones(d.rare), right = up and up.pct and up.pct > 0 and string.format("+%d %%", math.floor(up.pct + 0.5)) or nil,
      color = GREEN, tip = "Clic : un repère à l'endroit le plus proche", go = function() ns.GoRare(d.rare) end }
  end
  ns._Hero({ icon = I .. "Ability_Hunter_MarkedForDeath", over = q ~= "" and FrEn("Ta recherche", "Your search") or map and ns.UiMapName(map) or string.format(FrEn("À ton niveau (%d)", "At your level (%d)"), lvl),
    title = done .. " / " .. ns.N(total, FrEn("rare tué", "rare killed"), FrEn("rares tués", "rares killed")), pct = total > 0 and done / total * 100 or nil,
    line = alert and FrEn("L'alerte est allumée.", "The alert is on.") or tracked() and FrEn("Allume l'alerte pour ne plus en rater.", "Turn on the alert so you never miss one.")
      or FrEn("Alerte et points coupés : tes rares tués ne sont pas comptés.", "Alert and points off: your rare kills are not counted."),
    stats = { { total - done, FrEn("à trouver", "to find") }, { good, FrEn("avec butin utile", "with useful loot"), good > 0 and GREEN or nil }, map and { places, FrEn("endroits à coffre", "chest spots") } or { #all, FrEn("rares connus", "known rares") } },
    head = FrEn("À chasser d'abord", "Hunt these first"), rows = rows, none = FrEn("Aucun rare à ta portée ici : choisis une autre zone.", "No rare within reach here: pick another zone.") })
  showRows(list, q ~= "" and FrEn("Aucun rare ne correspond.", "No rare matches.") or FrEn("Rien ici avec ce choix.", "Nothing here with this choice."))
end
-- Depuis la carte d'alerte : sa fiche ouverte
function ns.ShowRare(id)
  local r = ns.RareOf(id)
  if not r then return end
  local here = ns._RarePlace()
  S.show, S.open = "all", r.id
  S.zone = not onMap(r, here) and (r.places[1] and r.places[1].map or "lvl") or nil
  hub.query = nil
  ns:ShowHub("rares")
end
end)
