-- FORGEVER — rares et coffres du monde (23/12/2026, module à part) : prévient quand un monstre rare est près de toi, montre
-- les rares et les coffres sur la carte du monde, et retient ce que tu as vu, tué et ramassé. Rien d'automatique : l'addon
-- regarde ce que le jeu montre déjà (barres de nom, cible, souris, marques de la minicarte). Le jeu dit lui-même quel monstre
-- est rare : un rare absent des données est retenu tout seul. Données : RaresData.lua (tools/gen_rares.py).
local ADDON, ns = "FORGEVER", FORGEVER_NS -- (module Rares : la table partagée de FORGEVER, Data.lua)

ns.ConfortDefine("carte", "Rares et coffres", {
  { key = "rareAlert", label = "Alerte quand un rare est proche", desc = "Une petite carte à l'écran avec son niveau et son butin utile pour toi, dès que sa barre de nom s'affiche ou que tu passes la souris dessus.", def = false },
  { key = "rareNew", parent = "rareAlert", label = "Seulement ceux jamais tués", desc = "Pas d'alerte pour un rare que ce personnage a déjà tué.", def = false },
  { key = "rareSound", parent = "rareAlert", label = "Avec un son", desc = "Un son court quand la carte s'affiche.", def = true },
  -- (28/12/2026, « pour la détection du rare j'aimerais aussi le modèle 3D affiché à l'écran »)
  { key = "rare3d", parent = "rareAlert", label = "Le rare en 3D", desc = "Son modèle 3D à l'écran, sans fond, avec son nom dessous. Coupé : une petite carte avec son portrait.", def = true },
  { key = "rareDots", label = "Rares sur la carte", desc = "Des points lumineux sur la carte du monde, partout où un rare peut apparaître. En gris, ceux que tu as déjà tués.", def = false },
  { key = "rareChests", label = "Coffres sur la carte", desc = "Les endroits où un coffre du monde peut apparaître. Il n'y en a que quelques-uns à la fois.", def = false },
  { key = "rareMini", label = "Rares et coffres sur la minicarte", desc = "Ceux que tu as allumés pour la carte, aussi sur la minicarte autour de toi.", def = false },
  { key = "fishPools", label = "Bancs de poissons sur la carte", desc = "Les endroits où un banc peut apparaître, et ceux où tu en as pêché un : la carte se complète quand tu pêches.", def = false },
})
-- (01/01/2027, demandé : « le ciblage d'un rare tout près, de la même manière que les monstres de quête » ; le bloc est celui de
-- QuetesCibles.lua : sans le module Quêtes, pas de réglage)
if ns._QuestFaces then
  ns.ConfortDefine("carte", "Rares et coffres", {
    { key = "rareFaces", label = "Cibler un rare tout près", desc = "Son portrait à gauche de l'écran, sous les cibles de tes quêtes, tant qu'il est près de toi. Un clic le cible et lui pose ton signe. Clic droit : la flèche t'y mène.", def = true, -- (« oui, pour tous », 01/01/2027)
      search = "rare cible cibler target portrait crâne proche nearby" },
  })
end

local function str(v) return ns.isStr(v) and v ~= "" and v or nil end
local function num(v) return ns.isNum(v) and v or nil end
local function clock() return GetServerTime and num(GetServerTime()) or time() end

---------------------------------------------------------------------------
-- Les rares (lus une fois) : ceux des données, puis ceux que tu as croisés et que les données n'ont pas
---------------------------------------------------------------------------
local ALL, BY = nil, {}
local function points(s)
  local out = {}
  for x, y in s:gmatch("([%d.]+),([%d.]+)") do out[#out + 1] = { tonumber(x), tonumber(y) } end
  return out
end
local function learnedStore()
  if not ns.db then return {} end
  ns.db.rareLearn = type(ns.db.rareLearn) == "table" and ns.db.rareLearn or {}
  return ns.db.rareLearn
end
local function fromLearned(id, l)
  return { id = id, en = l.n, name = l.n, lo = l.lo or 0, hi = l.hi or 0, elite = l.e, disp = 0, places = l.map and { { map = l.map, pts = l.x and { { l.x, l.y } } or {} } } or {}, loot = {}, learned = true }
end
local function load()
  if ALL then return ALL end
  ALL = {}
  local side = UnitFactionGroup and UnitFactionGroup("player") == "Horde" and "H" or "A"
  for id, d in pairs(ns.RARES or {}) do
    if not d[5]:find(side, 1, true) then -- (ami de ton camp : pas à tuer)
      local r = { id = id, en = d[1], fr = d[2], name = ns.LANG ~= "en" and d[2] or d[1], lo = d[3], hi = d[4], elite = d[5]:find("e", 1, true) ~= nil, green = d[5]:find("g", 1, true) ~= nil,
        unseen = d[5]:find("?", 1, true) ~= nil, disp = d[6], places = {}, loot = {} }
      local a, b = d[7]:match("(%d+):(%d+)")
      if a then r.back = { tonumber(a), tonumber(b) } end
      for map, pts in d[8]:gmatch("(%d+):([^|]+)") do r.places[#r.places + 1] = { map = tonumber(map), pts = points(pts) } end
      for item, pct in d[9]:gmatch("(%d+):(%d+)") do r.loot[#r.loot + 1] = { id = tonumber(item), pct = tonumber(pct) } end
      ALL[#ALL + 1] = r; BY[id] = r
    end
  end
  for id, l in pairs(learnedStore()) do
    if type(l) == "table" and str(l.n) and not (ns.RARES or {})[id] then local r = fromLearned(id, l); ALL[#ALL + 1] = r; BY[id] = r end
  end
  table.sort(ALL, function(x, y) if x.lo ~= y.lo then return x.lo < y.lo end return x.id < y.id end)
  return ALL
end
function ns.RareList() return load() end
ns._RareReload = function() ALL = nil; for k in pairs(BY) do BY[k] = nil end end -- (tests)
-- Le nom à CIBLER (« /targetexact ») : celui que ton jeu affiche, pas celui de la langue choisie pour l'addon (un jeu
-- en anglais avec l'addon en français ciblait « Ame égarée », qui n'existe pas dans ce jeu ; 24/12/2026).
-- D'abord le nom lu sur le rare lui-même, sinon celui des données pour un jeu en français ou en anglais ; nil dans une
-- autre langue tant que le rare n'a pas été vu : les boutons qui ciblent ne sont alors pas proposés.
local function nameStore()
  if not ns.db then return {} end
  local loc = GetLocale and GetLocale() or "frFR"
  local s = ns.db.rareNames
  if type(s) ~= "table" or s.loc ~= loc then s = { loc = loc, n = {} }; ns.db.rareNames = s end
  s.n = type(s.n) == "table" and s.n or {}
  return s.n
end
function ns.RareTargetName(r)
  if type(r) ~= "table" then return nil end
  local seen = nameStore()[r.id]
  if str(seen) then return seen end
  if r.learned then return r.name end -- (appris en jeu : déjà le nom de ton jeu)
  local loc = GetLocale and GetLocale() or "frFR"
  if loc == "frFR" then return r.fr or r.en end
  if loc == "enUS" or loc == "enGB" then return r.en end
  return nil
end
function ns.RareOf(id) load(); return BY[tonumber(id) or 0] end
-- Butin connu : celui des données, et ce que tu as vraiment ramassé dessus (own = nombre de fois)
function ns.RareLoot(r)
  local out, at = {}, {}
  for _, l in ipairs(r.loot) do local e = { id = l.id, pct = l.pct }; out[#out + 1] = e; at[l.id] = e end
  for item, n in pairs(ns.db and type(ns.db.rareLoot) == "table" and ns.db.rareLoot[r.id] or {}) do
    local e = at[item]
    if not e then e = { id = item, pct = 0 }; out[#out + 1] = e end
    e.own = n
  end
  return out
end
-- Coffres d'une carte : { { kind, pts } }
function ns.RareChests(map)
  local out = {}
  for k, pts in ((ns.RARE_CHESTS or {})[map] or ""):gmatch("(%d+):([^|]+)") do
    local d = ns.RARE_CHEST_KINDS[tonumber(k)]
    out[#out + 1] = { name = ns.LANG ~= "en" and d[2] or d[1], pts = points(pts) }
  end
  return out
end

---------------------------------------------------------------------------
-- Ce que tu as vu (par royaume) et tué (par personnage)
---------------------------------------------------------------------------
local function seenStore()
  local k = str(GetRealmName and GetRealmName()) or "?"
  ns.db.rareSeen = type(ns.db.rareSeen) == "table" and ns.db.rareSeen or {}
  ns.db.rareSeen[k] = type(ns.db.rareSeen[k]) == "table" and ns.db.rareSeen[k] or {}
  return ns.db.rareSeen[k]
end
function ns.RareSeen(id) return ns.db and seenStore()[id] or nil end
local function kills()
  local c = ns.ConfortChar()
  c.rareKills = type(c.rareKills) == "table" and c.rareKills or {}
  return c.rareKills
end
-- { n = combien de fois, t = la dernière } ; nil : jamais
function ns.RareKills(id) return kills()[id] end
local function span(s)
  if s < 5400 then return string.format("%d min", math.max(1, math.floor(s / 60 + 0.5))) end
  if s < 172800 then return string.format("%d h", math.floor(s / 3600 + 0.5)) end
  return string.format(ns.FrEn("%d j", "%d d"), math.floor(s / 86400 + 0.5))
end
function ns.RareRespawnText(r)
  if not r.back then return nil end
  local a, b = span(r.back[1]), span(r.back[2])
  if a == b then return a end
  -- (même unité des deux côtés : « 32 à 48 h », plus « 32 h à 2 j »)
  if r.back[1] >= 5400 and r.back[1] < 172800 and r.back[2] <= 259200 then return string.format(ns.FrEn("%d à %d h", "%d to %d h"), math.floor(r.back[1] / 3600 + 0.5), math.floor(r.back[2] / 3600 + 0.5)) end
  return a .. ns.FrEn(" à ", " to ") .. b
end
function ns.RareSeenText(s)
  local ago = clock() - s.t
  local when = ago < 60 and ns.FrEn("à l'instant", "just now") or string.format(ns.FrEn("il y a %s", "%s ago"), span(ago))
  return (s.dead and ns.FrEn("mort ", "dead ") or ns.FrEn("vivant ", "alive ")) .. when
end
-- Mort à une heure connue : quand il peut revenir
function ns.RareReturnText(r, s)
  if not (s and s.dead and r.back) then return nil end
  local from, to, now = s.dead + r.back[1], s.dead + r.back[2], clock()
  if now >= to then return ns.FrEn("il devrait être revenu", "it should be back") end
  if now >= from then return ns.FrEn("il peut déjà être revenu", "it may already be back") end
  return string.format(ns.FrEn("pas avant %s", "not for %s"), span(from - now))
end

---------------------------------------------------------------------------
-- Vu, mort, ramassé
---------------------------------------------------------------------------
local dots -- (points de la carte : ns.MapDots, Commun.lua)
local miniDots -- (les mêmes sur la minicarte : ns.MiniDots, Commun.lua)
local function redraw() if dots then dots:Draw() end; if miniDots then miniDots:Refresh() end end
local told, mine = {}, {} -- [monstre] = heure de l'alerte ; [identifiant] = combattu par toi
local function npcOf(guid)
  guid = str(guid)
  local id = guid and guid:match("^Creature%-%d+%-%d+%-%d+%-%d+%-(%d+)%-%x+$")
  return tonumber(id)
end
local function myPlace()
  local ok, map = pcall(C_Map and C_Map.GetBestMapForUnit or function() end, "player")
  map = ok and num(map)
  if not map then return nil end
  local ok2, p = pcall(C_Map.GetPlayerMapPosition or function() end, map, "player")
  if not (ok2 and type(p) == "table") then return map end
  local x, y = p.x, p.y
  if p.GetXY then x, y = p:GetXY() end
  if num(x) and num(y) and x > 0 then return map, math.floor(x * 1000 + 0.5) / 10, math.floor(y * 1000 + 0.5) / 10 end
  return map
end
ns._RarePlace = myPlace
-- L'heure de la mort : la première fois qu'on voit CE corps (la plus proche de la vraie mort). Un autre corps (autre
-- numéro d'apparition), ou une mort plus vieille que la plus longue réapparition, repart de maintenant : avant le
-- 24/12/2026 un corps tout frais gardait l'heure d'une mort vue des jours plus tôt (« mort à l'instant » et « il
-- devrait être revenu » en même temps).
local function mark(r, dead, map, x, y, guid)
  if not map then map, x, y = myPlace() end
  local s = seenStore()[r.id] or {}
  seenStore()[r.id] = s
  local t = clock()
  if not dead then s.dead, s.dg = nil, nil
  else
    local limit = r.back and r.back[2] or 600
    local same = not (str(guid) and str(s.dg) and guid ~= s.dg)
    if not (s.dead and same and t - s.dead <= limit) then s.dead = t end
    if str(guid) then s.dg = guid end
  end
  s.t = t
  if map then s.map, s.x, s.y = map, x, y end
  redraw()
end
-- La traque des Familiers prévient déjà pour cette bête : une seule carte
local function petsTellIt(id)
  if not (ns.IsHunter and ns:IsHunter() and ns.PetBeast and ns.PetFollows) then return false end -- (module Familiers décoché : ns.IsHunter n'existe pas)
  local b = ns.PetBeast(id)
  return b ~= nil and (ns.PetFollows()[id] == true or (b.rare and ns:ConfortOn("petTrack"))) or false
end
local showCard
local function announce(r, unit)
  if not ns:ConfortOn("rareAlert") or petsTellIt(r.id) then return end
  if told[r.id] and clock() - told[r.id] < 900 then return end
  if ns:Confort("rareNew") and ns.RareKills(r.id) then return end
  told[r.id] = clock()
  showCard(r, unit)
end
-- Le jeu dit « rare » : un monstre absent des données est retenu, et sa fiche s'ajoute à la page
local function learn(id, unit)
  local ok, c = pcall(UnitClassification or function() end, unit)
  if not (ok and ns.isStr(c) and (c == "rare" or c == "rareelite")) then return nil end
  local name, lvl = str((UnitName(unit))), num(UnitLevel(unit))
  if not name then return nil end
  local map, x, y = myPlace()
  local l = { n = name, lo = lvl and lvl > 0 and lvl or nil, hi = lvl and lvl > 0 and lvl or nil, e = c == "rareelite" or nil, map = map, x = x, y = y }
  learnedStore()[id] = l
  load()
  local r = fromLearned(id, l)
  ALL[#ALL + 1] = r; BY[id] = r
  return r
end
local function inside() local ok, i = pcall(IsInInstance or function() end); return ok and i == true end
-- Les rares tout près, pour le bloc des cibles : barre de nom affichée, marque de la minicarte, ou vu vivant il y a moins
-- d'une minute et à moins de 150 m
local close = {} -- [monstre] = { t, map, x, y, name }
local CLOSE_TIME, CLOSE_FAR = 60, 150
local function closeChanged() if ns._QuestFaces and ns._QuestFaces.soon and ns:ConfortOn("rareFaces") then ns._QuestFaces.soon() end end
local function own(unit) local ok, v = pcall(UnitPlayerControlled or function() end, unit); return ok and v == true end
function ns.RareClose()
  local out, by = {}, {}
  if inside() then return out end
  local function add(r, name)
    local t = by[r.id]
    if not t and name then t = { r = r, name = name }; by[r.id] = t; out[#out + 1] = t end
    return t
  end
  local ok, plates = pcall(C_NamePlate and C_NamePlate.GetNamePlates or function() end)
  for _, p in ipairs(ok and type(plates) == "table" and plates or {}) do
    local unit = p.namePlateUnitToken or p.unitToken
    local id = unit and npcOf(ns.SafeGUID(unit))
    local r = id and ns.RareOf(id)
    if r and not own(unit) then
      if UnitIsDead and UnitIsDead(unit) == true then close[id] = nil
      else
        local t = add(r, str((UnitName(unit))) or ns.RareTargetName(r))
        local ok2, taken = pcall(UnitIsTapDenied or function() end, unit)
        if t then if ok2 and taken == true then t.taken = not t.near else t.near, t.taken = unit, nil end end
      end
    end
  end
  local V = C_VignetteInfo
  local ok3, marks = pcall(V and V.GetVignettes or function() end)
  for _, g in ipairs(ok3 and type(marks) == "table" and marks or {}) do
    local ok4, v = pcall(V.GetVignetteInfo, g)
    local id = ok4 and type(v) == "table" and v.isDead ~= true and npcOf(v.objectGUID)
    local r = id and ns.RareOf(id)
    if r then add(r, ns.RareTargetName(r)) end
  end
  for id, c in pairs(close) do
    local r = ns.RareOf(id)
    local d = c.map and c.x and num(ns.DistanceTo and ns.DistanceTo(c.map, c.x, c.y))
    if not r or clock() - c.t > CLOSE_TIME or d and d > CLOSE_FAR then close[id] = nil else add(r, c.name) end
  end
  for _, t in ipairs(out) do
    local s = ns.RareSeen(t.r.id)
    if s and s.map and s.x and s.y and clock() - (s.t or 0) < 1800 then t.at = { map = s.map, x = s.x, y = s.y } end
  end
  table.sort(out, function(a, b) return a.r.id < b.r.id end)
  return out
end
local function look(unit)
  local guid = ns.SafeGUID(unit)
  local id = npcOf(guid)
  if not id or inside() then return end
  local r = ns.RareOf(id)
  if not r then
    if (ns.RARES or {})[id] then return end -- (ami de ton camp)
    -- (un familier garde parfois le numéro de sa bête : jamais ceux d'un joueur)
    local ok, own = pcall(UnitPlayerControlled or function() end, unit)
    if ok and own == true then return end
    r = learn(id, unit)
    if not r then return end
  else
    local ok, own = pcall(UnitPlayerControlled or function() end, unit)
    if ok and own == true then return end
  end
  local dead = UnitIsDead and UnitIsDead(unit) == true or false
  -- (son nom dans ton jeu, pour le cibler plus tard)
  local shown = str((UnitName(unit)))
  if shown and not r.learned then nameStore()[r.id] = shown end
  mark(r, dead, nil, nil, nil, guid)
  local was = close[r.id]
  if dead then close[r.id] = nil
  else
    local map, x, y = myPlace()
    close[r.id] = { t = clock(), map = map, x = x, y = y, name = shown or ns.RareTargetName(r) }
  end
  if (was ~= nil) == dead then closeChanged() end
  if not dead then announce(r, unit) end
end
ns._RareLook = look -- (tests)
local function killed(r)
  local k = kills()[r.id] or { n = 0 }
  k.n, k.t = k.n + 1, clock()
  kills()[r.id] = k
end
-- Tué par toi : il meurt alors qu'il est ta cible et qu'il n'est pas à quelqu'un d'autre, ou tu ouvres son butin.
-- (Avant le 24/12/2026 : il suffisait de l'avoir ciblé dans les dix minutes ; un rare tué par un autre joueur après
-- ton passage comptait pour toi, et « Seulement ceux jamais tués » ne t'en parlait plus.)
local function credit(r, guid)
  if mine[guid] then return end
  mine[guid] = clock()
  killed(r)
end
local function died(guid)
  local id = npcOf(guid)
  local r = id and ns.RareOf(id)
  if not r then return end
  if ns.SafeGUID("target") == guid then
    local ok, other = pcall(UnitIsTapDenied or function() end, "target")
    if not (ok and other == true) then credit(r, guid) end
  end
  mark(r, true, nil, nil, nil, guid)
  close[id] = nil; closeChanged()
  if ns.GoLabel and ns.GoLabel.rare == id then ns.DropPin() end -- (mort : son repère n'a plus rien à montrer)
end
-- Son butin, compté une fois par corps
local opened = {}
local function looted()
  if not (GetLootSourceInfo and GetNumLootItems and GetLootSlotLink) then return end
  for i = 1, num(GetNumLootItems()) or 0 do
    local ok, guid = pcall(GetLootSourceInfo, i)
    local id = ok and npcOf(guid)
    local r = id and ns.RareOf(id)
    if r then credit(r, guid) end -- (son butin est à toi : tu y étais, même sans l'avoir en cible à sa mort)
    if r and not (opened[guid] and opened[guid][i]) then
      opened[guid] = opened[guid] or {}; opened[guid][i] = true
      local ok2, link = pcall(GetLootSlotLink, i)
      local item = ok2 and ns.isStr(link) and tonumber(link:match("item:(%d+)"))
      local ok3, _, _, q = pcall(C_Item and C_Item.GetItemInfo or function() end, item or 0)
      if item and ok3 and num(q) and q >= 2 then
        ns.db.rareLoot = type(ns.db.rareLoot) == "table" and ns.db.rareLoot or {}
        local l = ns.db.rareLoot[id] or {}
        ns.db.rareLoot[id] = l
        l[item] = (l[item] or 0) + 1
      end
    end
  end
end
ns._RareLooted = looted -- (tests)
-- Marques de la minicarte, quand le jeu en donne une à un rare
local function vignettes()
  local V = C_VignetteInfo
  if not (V and V.GetVignettes and V.GetVignetteInfo) or inside() then return end
  local ok, list = pcall(V.GetVignettes)
  for _, g in ipairs(ok and type(list) == "table" and list or {}) do
    local ok2, v = pcall(V.GetVignetteInfo, g)
    local id = ok2 and type(v) == "table" and npcOf(v.objectGUID)
    local r = id and ns.RareOf(id)
    local vk = r and "v" .. id
    if r and not (told[vk] and clock() - told[vk] < 30) then
      told[vk] = clock()
      -- (à la place de la marque, quand le jeu la donne ; sinon la tienne)
      local map, x, y = (myPlace())
      if map and V.GetVignettePosition then
        local ok3, p = pcall(V.GetVignettePosition, g, map)
        if ok3 and type(p) == "table" then
          x, y = p.x, p.y
          if p.GetXY then x, y = p:GetXY() end
        end
      end
      if num(x) and num(y) and x > 0 and x <= 1 and y > 0 and y <= 1 then x, y = math.floor(x * 1000 + 0.5) / 10, math.floor(y * 1000 + 0.5) / 10
      else map, x, y = nil, nil, nil end
      mark(r, v.isDead == true, map, x, y, v.objectGUID)
      closeChanged()
      if v.isDead ~= true then announce(r) end
    end
  end
end

---------------------------------------------------------------------------
-- La carte d'alerte
---------------------------------------------------------------------------
local card, turn = nil, 0
local CARD_W, CARD_H = 340, 96
-- (29/12/2026, capture de Rikane : « modèle 3D sans fond avec son nom en dessous », choix « Modèle + nom + boutons ») le
-- rare en 3D flotte à l'écran, sans carte ni carré sombre ; dessous, au centre : son nom, la ligne de niveau, l'objet
-- utile, puis les deux boutons
local FLOAT_W, STAGE_H = 270, 150
-- Montre le rare en 3D dans le cadre de la carte : l'unité devant toi, sinon son apparence connue ; false si le réglage est
-- coupé, si on ne connaît pas son apparence ou si le jeu refuse le modèle
local function show3D(c, r, unit)
  if not ns:Confort("rare3d") or not (unit or r.disp > 0) then return false end
  if not c.model then
    local ok, m = pcall(CreateFrame, "PlayerModel", nil, c.stage)
    if not (ok and type(m) == "table") then return false end
    m:SetAllPoints(c.stage); pcall(m.EnableMouse, m, false)
    m:SetScript("OnModelLoaded", function(self) pcall(self.SetCamDistanceScale, self, 0.95); pcall(self.SetFacing, self, 0.4) end)
    c.model = m
  end
  local m = c.model
  pcall(m.ClearModel, m)
  local ok
  if unit then ok = pcall(m.SetUnit, m, unit) else ok = pcall(m.SetDisplayInfo, m, r.disp) end
  if not ok then return false end
  pcall(m.SetCamDistanceScale, m, 0.95); pcall(m.SetFacing, m, 0.4)
  return true
end
-- Place des textes et des boutons : sous le modèle 3D qui flotte, ou à droite du portrait rond dans la carte
local function layout(c, big)
  c.big = big
  local loot = (c.loot:GetText() or "") ~= ""
  c:SetSize(big and FLOAT_W or CARD_W, big and STAGE_H + (loot and 86 or 70) or CARD_H)
  c.stage:SetShown(big); c.ring:SetShown(not big); c.face:SetShown(not big)
  c.back:SetShown(not big) -- (le fond et l'ombre de la carte : seulement sans la 3D)
  for _, t in ipairs({ c.title, c.sub, c.loot }) do
    t:ClearAllPoints(); t:SetJustifyH(big and "CENTER" or "LEFT")
    -- (sans fond derrière lui, le texte garde une ombre nette pour se lire sur le décor du jeu)
    if t.SetShadowOffset then t:SetShadowOffset(big and 1 or 0, big and -1 or 0) end
    if t.SetShadowColor then t:SetShadowColor(0, 0, 0, big and 1 or 0) end
  end
  c.target:ClearAllPoints()
  if big then
    c.title:SetPoint("TOP", c.stage, "BOTTOM", 0, -2); c.title:SetPoint("LEFT", 4, 0); c.title:SetPoint("RIGHT", -4, 0)
    c.sub:SetPoint("TOP", c.title, "BOTTOM", 0, -3); c.sub:SetPoint("LEFT", 4, 0); c.sub:SetPoint("RIGHT", -4, 0)
    c.loot:SetPoint("TOP", c.sub, "BOTTOM", 0, -3); c.loot:SetPoint("LEFT", 4, 0); c.loot:SetPoint("RIGHT", -4, 0)
    -- (les deux boutons au centre ; « Cibler » absent : la fiche seule au centre)
    local both = c.target:IsShown()
    c.target:SetPoint("BOTTOMLEFT", c, "BOTTOM", -(80 + 6 + 110) / 2, 2)
    c.page:ClearAllPoints()
    if both then c.page:SetPoint("LEFT", c.target, "RIGHT", 6, 0) else c.page:SetPoint("BOTTOM", c, "BOTTOM", 0, 2) end
  else
    c.title:SetPoint("TOPLEFT", c.ring, "TOPRIGHT", 11, -2); c.title:SetPoint("RIGHT", -10, 0)
    c.sub:SetPoint("TOPLEFT", c.title, "BOTTOMLEFT", 0, -3); c.sub:SetPoint("RIGHT", -10, 0)
    c.loot:SetPoint("TOPLEFT", c.sub, "BOTTOMLEFT", 0, -3); c.loot:SetPoint("RIGHT", -10, 0)
    c.target:SetPoint("BOTTOMLEFT", 70, 8)
    c.page:ClearAllPoints(); c.page:SetPoint("LEFT", c.target, "RIGHT", 6, 0)
  end
end
local function newCard()
  local T = ns.Theme
  local c = CreateFrame("Button", "FORGEVERRareCard", UIParent)
  c:SetSize(340, 96); c:SetFrameStrata("MEDIUM"); c:SetClampedToScreen(true); c:SetMovable(true)
  local p = ns.db.rarePos
  if p then c:SetPoint(p.p, UIParent, p.rp, p.x, p.y) else c:SetPoint("TOP", UIParent, "TOP", 0, -200) end
  -- (le fond de la carte et son ombre sur un cadre à part, pour les cacher d'un coup quand le rare flotte en 3D)
  c.back = CreateFrame("Frame", nil, c); c.back:SetAllPoints(c)
  pcall(c.back.SetFrameLevel, c.back, math.max(0, (tonumber(c:GetFrameLevel()) or 1) - 1))
  T.shadow(c.back); c.box = T.box(c.back, "BACKGROUND", 8)
  c.ring = c:CreateTexture(nil, "ARTWORK", nil, 1); c.ring:SetTexture("Interface\\AddOns\\FORGEVER\\Media\\circle"); c.ring:SetSize(50, 50); c.ring:SetPoint("TOPLEFT", 9, -9)
  c.face = c:CreateTexture(nil, "ARTWORK", nil, 2); c.face:SetSize(46, 46); c.face:SetPoint("CENTER", c.ring, "CENTER")
  -- Le rare en 3D (réglage « Le rare en 3D ») : en haut, sans aucun fond ; le texte passe dessous
  c.stage = CreateFrame("Frame", nil, c); c.stage:SetPoint("TOPLEFT", 0, 0); c.stage:SetPoint("TOPRIGHT", 0, 0); c.stage:SetHeight(STAGE_H)
  c.model, c.big = false, false
  c.stage:Hide()
  local function fs(kind, size)
    local t = ns.TrFS(c:CreateFontString(nil, "OVERLAY", "GameFontHighlight"))
    T.font(t, kind, size); t:SetJustifyH("LEFT"); t:SetWordWrap(false); t:SetPoint("RIGHT", -10, 0)
    return t
  end
  c.title = fs("bold", 14); c.title:SetPoint("TOPLEFT", c.ring, "TOPRIGHT", 11, -2)
  c.sub = fs("regular", 11); c.sub:SetPoint("TOPLEFT", c.title, "BOTTOMLEFT", 0, -3)
  c.loot = fs("medium", 11); c.loot:SetPoint("TOPLEFT", c.sub, "BOTTOMLEFT", 0, -3)
  local function button(label, w)
    local b = ns.TrFS(CreateFrame("Button", nil, c, "UIPanelButtonTemplate"))
    b:SetSize(w, 20); b:SetText(label)
    if T.button then T.button(b) end
    return b
  end
  -- « Cibler » : le bouton sécurisé du jeu posé dessus au survol (hors combat) ; c'est ton clic qui cible
  c.target = button("Cibler", 80); c.target:SetPoint("BOTTOMLEFT", 70, 8)
  c.target:SetScript("OnEnter", function(self) if c.who then ns.TargetOver(self, c.who, nil, true) end end)
  c.target:SetScript("OnClick", function() if InCombatLockdown() then ns.Notice("En combat, le jeu ne permet pas de cibler d'un clic.") end end)
  c.page = button("Voir sa fiche", 110); c.page:SetPoint("LEFT", c.target, "RIGHT", 6, 0)
  c.page:SetScript("OnClick", function() local id = c.id; c:Hide(); if id and ns.ShowRare then ns.ShowRare(id) end end)
  c:RegisterForClicks("LeftButtonUp"); c:RegisterForDrag("LeftButton")
  c:SetScript("OnDragStart", c.StartMoving)
  c:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    local pt, _, rp, x, y = self:GetPoint()
    if str(pt) and num(x) and num(y) then ns.db.rarePos = { p = pt, rp = str(rp) or pt, x = x, y = y } end
  end)
  c:SetScript("OnClick", function(self) self:Hide() end)
  c:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
    ns.TrAdd(GameTooltip, "Clic : fermer · Glisser : déplacer", 0.75, 0.75, 0.75, true)
    GameTooltip:Show()
  end)
  c:SetScript("OnLeave", function() GameTooltip:Hide() end)
  return c
end
-- Portrait : l'unité devant toi, sinon l'apparence connue, sinon une icône
function ns.RareFace(tex, r, unit)
  if unit and SetPortraitTexture and pcall(SetPortraitTexture, tex, unit) then return end
  if r.disp > 0 and SetPortraitTextureFromCreatureDisplayID and pcall(SetPortraitTextureFromCreatureDisplayID, tex, r.disp) then return end
  tex:SetTexture("Interface\\Icons\\INV_Misc_Head_Dragon_Black")
end
function ns.RareLevelText(r)
  local l = r.lo == 0 and "?" or r.hi > r.lo and r.lo .. "-" .. r.hi or tostring(r.lo)
  return string.format(ns.FrEn("Niveau %s", "Level %s"), l) .. (r.elite and " · " .. ns.FrEn("élite", "elite") or "")
end
-- Ce qui t'améliore dans son butin : { { d, gain, pct } }
function ns.RareUseful(r, n)
  local ids = {}
  for _, l in ipairs(ns.RareLoot(r)) do ids[#ids + 1] = l.id end
  if #ids == 0 then return {} end
  local ok, out = pcall(ns.UpgradesAmong, ns, table.concat(ids, ","), n or 1)
  return ok and type(out) == "table" and out or {}
end
function showCard(r, unit)
  card = card or newCard()
  local name = unit and str((UnitName(unit))) or r.name
  -- (le bouton « Cibler » prend le nom de ton jeu ; aucun nom sûr : pas de bouton)
  card.who, card.id = unit and name or ns.RareTargetName(r), r.id
  if card.target then card.target:SetShown(card.who ~= nil) end
  local s, a = ns.Theme.skin(), ns.Theme.accent()
  card.box:SetColors(s.bg, a, 0.95); card.ring:SetVertexColor(a[1], a[2], a[3], 1)
  card.title:SetTextColor(a[1], a[2], a[3]); card.sub:SetTextColor(s.text[1], s.text[2], s.text[3]); card.loot:SetTextColor(1, 0.82, 0.3)
  ns.RareFace(card.face, r, unit)
  local big = show3D(card, r, unit)
  card.title:SetText(name)
  local k, lvl = ns.RareKills(r.id), num(UnitLevel and UnitLevel("player")) or 60
  card.sub:SetText(ns.RareLevelText(r) .. " · " .. (r.lo > lvl + 3 and "|cffff7359" .. ns.FrEn("trop fort pour toi", "too strong for you") .. "|r"
    or k and ns.FrEn("déjà tué " .. k.n .. " fois", "killed " .. ns.N(k.n, "time", "times")) or ns.FrEn("jamais tué", "never killed")))
  local up = ns.RareUseful(r)[1]
  card.loot:SetText(up and ns.FrEn("Utile pour toi : ", "Useful for you: ") .. ns:ItemLinkOrName(up.d.id) or r.green and ns.FrEn("Un objet vert à chaque fois", "A green item every time") or "")
  layout(card, big) -- (après les textes : la hauteur dépend de la ligne du butin)
  card:Show()
  if ns:Confort("rareSound") and PlaySound and SOUNDKIT and SOUNDKIT.RAID_WARNING then pcall(PlaySound, SOUNDKIT.RAID_WARNING) end
  turn = turn + 1
  local my = turn
  local function later() if my == turn then if card:IsMouseOver() == true then C_Timer.After(2, later) else card:Hide() end end end
  C_Timer.After(15, later)
end
ns._RareCard = function() return card end -- (tests)
ns._RareShowCard = function(r, unit) showCard(r, unit) end

---------------------------------------------------------------------------
-- Points sur la carte du monde
---------------------------------------------------------------------------
local GOLD, GREY, BLUE, CHEST = { 1, 0.82, 0.2 }, { 0.55, 0.55, 0.6 }, { 0.35, 1, 0.45 }, { 0.75, 0.5, 0.95 }
local function tip(d)
  local r = d.r
  if d.chest then
    GameTooltip:AddLine(d.chest, 0.8, 0.6, 1)
    ns.TrAdd(GameTooltip, "Un coffre peut apparaître ici", 0.75, 0.75, 0.8)
    return
  end
  -- Un endroit que plusieurs rares se partagent : un seul point, qui les nomme tous
  if d.minor and d.rs and #d.rs > 1 then
    GameTooltip:AddLine(ns.FrEn("L'un de ces rares peut apparaître ici", "One of these rares can appear here"), 1, 0.82, 0)
    for _, x in ipairs(d.rs) do GameTooltip:AddLine("  " .. x.name .. "  |cffb0b0b8" .. ns.RareLevelText(x) .. "|r", 1, 1, 1) end
    return
  end
  GameTooltip:AddLine(r.name, 1, 0.82, 0)
  GameTooltip:AddLine(ns.RareLevelText(r), 1, 1, 1)
  if d.minor then GameTooltip:AddLine(ns.FrEn("Un de ses endroits possibles", "One of its possible places"), 0.75, 0.75, 0.8) end
  if d.rs and #d.rs > 1 then
    local names = {}
    for _, x in ipairs(d.rs) do if x ~= r then names[#names + 1] = x.name end end
    GameTooltip:AddLine(ns.FrEn("Aussi possible ici : ", "Also possible here: ") .. table.concat(names, ", "), 0.75, 0.75, 0.8, true)
  end
  if d.walks then GameTooltip:AddLine(ns.FrEn("Il patrouille : sa ronde est tracée tant que tu le survoles", "It patrols: its route is drawn while you hover"), 0.75, 0.75, 0.8, true) end
  local k, s = ns.RareKills(r.id), ns.RareSeen(r.id)
  if k then GameTooltip:AddLine(ns.FrEn("Déjà tué par toi", "Already killed by you"), 0.6, 0.6, 0.62) end
  local n = 0
  for _, l in ipairs(ns.RareLoot(r)) do
    n = n + 1
    if n <= 3 then GameTooltip:AddLine("  " .. ns:ItemLinkOrName(l.id)) end
  end
  local back = ns.RareRespawnText(r)
  if back then GameTooltip:AddLine(ns.FrEn("Réapparition : ", "Respawn: ") .. back, 0.75, 0.75, 0.8) end
  if s then GameTooltip:AddLine(ns.FrEn("Vu par toi : ", "Seen by you: ") .. ns.RareSeenText(s), 0.4, 1, 0.5) end
  local ret = ns.RareReturnText(r, s)
  if ret then GameTooltip:AddLine(ns.FrEn("Retour : ", "Return: ") .. ret, 1, 0.82, 0.3) end
end
local only -- { id, map } : un rare montré depuis sa fiche, même avec les points coupés
local function petsShowIt(id)
  if not (ns.IsHunter and ns:IsHunter() and ns.PetBeast and ns.PetFollows) then return false end -- (module Familiers décoché : ns.IsHunter n'existe pas)
  local b = ns.PetBeast(id)
  return b ~= nil and (ns.PetFollows()[id] == true or (b.rare and ns:ConfortOn("petDots"))) or false
end
-- Sur la carte : le portrait du rare (terni s'il est déjà tué) et le coffre du jeu, au lieu de simples points (28/12/2026)
local CHEST_ART = { atlas = "VignetteLoot", icon = "Interface\\Icons\\INV_Box_02" }
local function face(r, dead) return { disp = r.disp, icon = "Interface\\Icons\\INV_Misc_Head_Dragon_Black", grey = dead } end
local function draw(put, map)
  if ns:ConfortOn("rareChests") then
    -- (plusieurs coffres possibles au même point : un seul point, qui les nomme tous ; 25/12/2026)
    local at, order = {}, {}
    for _, c in ipairs(ns.RareChests(map)) do
      for _, p in ipairs(c.pts) do
        local k = p[1] .. "," .. p[2]
        local x = at[k]
        if not x then x = { p = p, names = {} }; at[k] = x; order[#order + 1] = x end
        if not x.names[c.name] then x.names[c.name] = true; x.names[#x.names + 1] = c.name end
      end
    end
    for _, x in ipairs(order) do put({ chest = table.concat(x.names, "\n") }, x.p[1], x.p[2], CHEST, 20, CHEST_ART) end
  end
  local all = ns:ConfortOn("rareDots")
  -- Les rares de cette carte, et leurs endroits : { r, pts, dead, one }
  local list, at, order = {}, {}, {}
  for _, r in ipairs(all and load() or only and { ns.RareOf(only.id) } or {}) do
    local one = only and only.id == r.id
    if one or not petsShowIt(r.id) then
      for _, p in ipairs(r.places) do
        if p.map == map and #p.pts > 0 then
          local e = { r = r, pts = p.pts, one = one, dead = ns.RareKills(r.id) ~= nil and not one }
          list[#list + 1] = e
          for _, s in ipairs(p.pts) do
            local k = s[1] .. "," .. s[2]
            local x = at[k]
            if not x then x = { s = s, k = k }; at[k] = x; order[#order + 1] = x end
            x[#x + 1] = e
          end
        end
      end
    end
  end
  -- Un seul portrait par rare (28/12/2026, « sans avoir plein de fois la même icône ») : à son endroit du milieu, de
  -- préférence un endroit qu'il ne partage pas, sinon un endroit où aucun autre portrait n'est déjà posé
  for _, e in ipairs(list) do
    local own, free = {}, {}
    for _, s in ipairs(e.pts) do
      local x = at[s[1] .. "," .. s[2]]
      if not x.face then free[#free + 1] = s; if #x == 1 then own[#own + 1] = s end end
    end
    local pool = #own > 0 and own or #free > 0 and free or e.pts
    local s = pool[ns.MapMiddle(pool)]
    local x = at[s[1] .. "," .. s[2]]
    x.face = x.face or {}
    x.face[#x.face + 1] = e
  end
  -- Ses autres endroits : de petits points de sa couleur. Un endroit partagé par plusieurs rares (« plusieurs rares se
  -- partagent les mêmes points jaunes ») : un seul point, qui les nomme tous ; au survol, tout ce qui va avec grossit
  for _, x in ipairs(order) do
    local ids, rs, alive, big = {}, {}, false, false
    for _, e in ipairs(x) do ids[#ids + 1] = e.r.id; rs[#rs + 1] = e.r; alive = alive or not e.dead; big = big or e.one end
    if x.face then
      for _, e in ipairs(x.face) do
        put({ r = e.r, rs = rs, group = ids, walks = ns.MobHasPath and ns.MobHasPath(e.r.id) or false }, x.s[1], x.s[2], e.dead and GREY or GOLD,
          e.one and 32 or e.dead and 19 or 25, face(e.r, e.dead))
      end
    else
      put({ r = rs[1], rs = rs, group = ids, minor = true, walks = false }, x.s[1], x.s[2], alive and GOLD or GREY, big and 14 or alive and 10 or 7)
    end
  end
  for _, r in ipairs(all and load() or only and { ns.RareOf(only.id) } or {}) do
    if (only and only.id == r.id) or not petsShowIt(r.id) then
      local s = ns.RareSeen(r.id)
      if s and s.map == map and s.x and s.y then put({ r = r, group = r.id, seen = true, walks = false }, s.x, s.y, s.dead and { 1, 0.4, 0.3 } or BLUE, 34, face(r, s.dead)) end
    end
  end
end
-- Survol du portrait d'un rare qui patrouille : sa ronde tracée le temps du survol (Trajets.lua, module Monstres), sauf si
-- elle l'est déjà depuis sa fiche
local hoverPath
local function hover(d, yes)
  if not ns.PathToggle then return end
  if hoverPath then
    if ns.PathShown(hoverPath) then ns.PathToggle(hoverPath) end
    hoverPath = nil
  end
  if yes and type(d) == "table" and d.walks and d.r and not ns.PathShown("rare:" .. d.r.id) then
    local key = "survol:" .. d.r.id
    -- (sans étiquette : l'infobulle du survol dit déjà son nom — 30/12/2026, « le nom du rare marqué 2 fois ? »)
    if ns.PathToggle(key, d.r.id) then hoverPath = key end
  end
end
ns._RareHoverPath = function() return hoverPath end -- (tests)
ns._RareMini = function() return miniDots end
local function anyDot() return ns.db ~= nil and (ns:ConfortOn("rareDots") or ns:ConfortOn("rareChests") or only ~= nil) end
local function ensureDots()
  if anyDot() then
    dots = dots or ns.MapDots(draw, tip, anyDot, hover)
    dots:Hook()
  end
  -- Sur la minicarte (réglage) : les mêmes repères, autour de toi
  if ns.db and ns:ConfortOn("rareMini") and anyDot() then
    miniDots = miniDots or ns.MiniDots(draw, tip, function() return ns.db ~= nil and ns:ConfortOn("rareMini") and anyDot() end)
  end
  redraw()
end
ns._RareDots = function() return dots and dots:Shown() or {} end -- (tests)
-- Montrer un rare sur la carte : le point le plus proche de toi (sinon le premier), et tous ses autres points
function ns.RareNearest(r)
  local map, x, y = myPlace()
  local best, d0
  for _, p in ipairs(r.places) do
    for _, s in ipairs(p.pts) do
      local d = p.map == map and x and ((s[1] - x) ^ 2 + (s[2] - y) ^ 2) or 1e6
      if not d0 or d < d0 then best, d0 = { p.map, s[1], s[2] }, d end
    end
  end
  return best, d0 and d0 < 1e6 and math.sqrt(d0) or nil
end
function ns.GoRare(r, map, x, y)
  if not map then local b = ns.RareNearest(r); if not b then return end map, x, y = b[1], b[2], b[3] end
  only = { id = r.id }
  ensureDots()
  if ns.GoTo(map, x, y, r.name, true) then ns.Notice(string.format(ns.FrEn("Repère placé : %s.", "Pin placed: %s."), r.name)) end
  redraw()
end

-- Un rare, suivi comme une quête (01/01/2027) : l'endroit possible le plus proche, puis le suivant quand il n'y est pas ;
-- atteint quand tu l'as tué depuis que tu le suis.
if ns.Goals then
  local G = ns.Goals
  function G.kinds.rare(g)
    local r = ns.RareOf(g.id)
    local o = { title = r and r.name or "?", icon = "Interface\\Icons\\INV_Misc_Head_Dragon_Black", steps = {}, page = "rares",
      open = function() if ns._RareView then ns._RareView.open = g.id end; ns:ShowHub("rares") end }
    if not r then o.steps[1] = { text = ns.FrEn("Rare inconnu", "Unknown rare") } return o end
    local k = ns.RareKills(r.id)
    if k and g.t and (k.t or 0) >= g.t then o.done = true; o.steps[1] = { text = ns.FrEn("Tué", "Killed"), done = true } return o end
    local lvl = num(UnitLevel and UnitLevel("player")) or 60
    if r.lo > lvl + 3 then o.steps[1] = { text = ns.FrEn("Niveau", "Level"), cur = lvl, need = r.lo - 3 } end
    local spots, first, n = {}, nil, 0
    for _, p in ipairs(r.places) do
      local t = {}
      for _, s in ipairs(p.pts) do t[#t + 1] = s[1] .. "," .. s[2] end
      if #t > 0 then spots[p.map] = table.concat(t, " "); first = first or p.map; n = n + #t end
    end
    local map = myPlace()
    local best = ns.RareNearest(r)
    if not spots[map or 0] and best then first = best[1] end
    local seen = ns.RareSeen(r.id)
    local fresh = seen and not seen.dead and seen.map and seen.x and seen.y and clock() - (seen.t or 0) < 1800
    local at = fresh and { map = seen.map, x = seen.x, y = seen.y, label = r.name } or first and G.nearest(spots, first, r.name) or nil
    local back = ns.RareReturnText(r, seen)
    o.steps[#o.steps + 1] = { text = string.format(ns.FrEn("Trouve et tue %s", "Find and kill %s"), r.name), at = at,
      where = at and ns.UiMapName(at.map) .. (back and " · " .. back or fresh and ns.FrEn(" · vu il y a peu", " · seen recently") or n > 1 and " · " .. ns.N(n, ns.FrEn("endroit possible", "possible spot"), ns.FrEn("endroits possibles", "possible spots")) or "") or back or nil,
      tip = ns.RareLevelText(r) .. (r.elite and "\n" .. ns.FrEn("C'est un élite : viens à plusieurs si tu n'es pas sûr de toi.", "It is an elite: bring friends if you are not sure.") or "") }
    local loot = ns.RareLoot(r)
    table.sort(loot, function(a, b) if a.pct ~= b.pct then return a.pct > b.pct end return a.id < b.id end)
    o.reward = {}
    for i = 1, math.min(3, #loot) do o.reward[i] = { item = loot[i].id, sub = loot[i].pct > 0 and loot[i].pct .. ns.FrEn(" % de chance", "% chance") or nil } end
    o.story = ns.FrEn("Fais le tour des endroits où il peut apparaître : la flèche passe au suivant quand il n'y est pas.", "Go around the places where it can appear: the arrow moves to the next one when it is not there.")
    return o
  end
end

-- Le jeu annonce ses marques par rafales (plusieurs fois par seconde près d'une marque) : lues tout de suite la
-- première fois de chaque seconde, puis une seule fois de plus au bout de 0,3 s pour tout ce qui est arrivé entre-temps
local vAt, vAgain = -1e9, false
local function vignettesSoon()
  local t = clock()
  if t - vAt >= 0.3 or t < vAt or not (C_Timer and C_Timer.After) then vAt = t; return vignettes() end
  if vAgain then return end
  vAgain = true
  C_Timer.After(0.3, function()
    vAgain = false
    vAt = clock()
    local ok, err = pcall(vignettes)
    if not ok and ns.LogError then pcall(ns.LogError, ns, err) end
  end)
end
ns._RareVignettes = vignettes -- (tests)

---------------------------------------------------------------------------
-- Écoute : seulement avec l'alerte ou les points allumés
---------------------------------------------------------------------------
local ON = { NAME_PLATE_UNIT_ADDED = look, PLAYER_TARGET_CHANGED = function() look("target") end, UPDATE_MOUSEOVER_UNIT = function() look("mouseover") end,
  UNIT_DIED = died, LOOT_OPENED = looted, VIGNETTES_UPDATED = vignettesSoon, VIGNETTE_MINIMAP_UPDATED = vignettesSoon }
local ev, listening = CreateFrame("Frame"), false
ev:SetScript("OnEvent", function(_, event, arg)
  local ok, err = pcall(ON[event], arg)
  if not ok and ns.LogError then pcall(ns.LogError, ns, err) end
end)
local function refresh()
  local on = ns.db ~= nil and (ns:ConfortOn("rareAlert") or ns:ConfortOn("rareDots") or ns:ConfortOn("rareFaces")) or false
  if on ~= listening then
    listening = on
    for e in pairs(ON) do if on then pcall(ev.RegisterEvent, ev, e) else pcall(ev.UnregisterEvent, ev, e) end end
  end
  ensureDots()
end
ns._RareOn = function() return listening end -- (tests)
for _, k in ipairs({ "rareAlert", "rareDots", "rareChests", "rareMini", "rareFaces" }) do
  ns.ConfortWhen(k, function(on)
    if k == "rareDots" and not on then only = nil end -- (points coupés : le rare montré depuis sa fiche s'efface aussi)
    if k == "rareAlert" and not on and card then card:Hide() end
    refresh()
  end)
end
local start = CreateFrame("Frame")
start:RegisterEvent("PLAYER_LOGIN")
start:SetScript("OnEvent", function(self) self:UnregisterAllEvents(); C_Timer.After(3, refresh) end)
