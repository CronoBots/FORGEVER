local ADDON, ns = ...

-- Services (données : ServicesData.lua, TrainersData.lua) : maîtres de ta classe et de tes métiers, maîtres d'armes, banque,
-- hôtel des ventes, auberge, écurie, munitions, réparation. Repères sur la carte du monde (ConfortLieux.lua les dessine) et
-- maîtrises d'armes encore à apprendre (page « Sorts à apprendre »). Rien n'est demandé au jeu tant qu'aucune carte n'est ouverte.

local TRACK = "Interface\\Minimap\\Tracking\\"
-- Réglage, dessin du jeu, titre, importance (les premiers posés gardent leur place quand deux repères se touchent)
local KIND = {
  classe = { "lmTrainers", TRACK .. "Class", "Maître de ta classe" },
  armes = { "lmTrainers", "Interface\\Icons\\INV_Sword_04", "Maître d'armes" },
  metier = { "lmProfs", TRACK .. "Profession", "Maître de métier" },
  banque = { "lmBank", TRACK .. "Banker", "Banque" },
  hv = { "lmBank", TRACK .. "Auctioneer", "Hôtel des ventes" },
  auberge = { "lmBank", TRACK .. "Innkeeper", "Auberge" },
  ecurie = { "lmHunter", TRACK .. "StableMaster", "Écurie" },
  munitions = { "lmHunter", TRACK .. "Ammunition", "Munitions" },
  repare = { "lmRepair", TRACK .. "Repair", "Réparation" },
  recette = { "lmRecipes", "Interface\\Icons\\INV_Scroll_03", "Recette à trouver" },
}
local ORDER = { "classe", "armes", "banque", "hv", "auberge", "metier", "ecurie", "munitions", "repare", "recette" }
-- Maîtres à part : dresseur de familiers, maître des démons, maître des portails
local SPECIAL = { pet = "Dresseur de familiers", demon = "Vendeur de grimoires de démon", portal = "Maître des portails" }
-- Vendeur de grimoires absent des données des services (QuestieDB) : Greshka, à Stonard (d'après OneForAll, voir plus bas)
local DEMON_EXTRA = { "1435|48.6|55.3|H|Greshka||WARLOCK:demon" }

local function class() return (select(2, UnitClass("player"))) end
local function side() local f = UnitFactionGroup and UnitFactionGroup("player"); return f == "Horde" and "H" or f == "Alliance" and "A" or nil end
local function forMe(s) local m = side(); return not m or s:find(m, 1, true) ~= nil end

-- Lieux d'un service, par carte (lus une fois, à la première carte ouverte)
local byMap = {}
local function places(kind)
  local t = byMap[kind]
  if t then return t end
  t = {}
  local rows = {}
  for _, row in ipairs(ns.SERVICES and ns.SERVICES[kind] or {}) do rows[#rows + 1] = row end
  if kind == "classe" then for _, row in ipairs(DEMON_EXTRA) do rows[#rows + 1] = row end end
  for _, row in ipairs(rows) do
    local map, x, y, s, fr, en, extra = row:match("^(%d+)|([%d.]+)|([%d.]+)|(%u+)|([^|]*)|([^|]*)|(.*)$")
    map = tonumber(map)
    if map then
      t[map] = t[map] or {}
      table.insert(t[map], { svc = kind, map = map, x = tonumber(x), y = tonumber(y), side = s, name = ns.LANG == "en" and en ~= "" and en or fr, extra = extra })
    end
  end
  byMap[kind] = t
  return t
end

---------------------------------------------------------------------------
-- Maîtrises d'armes
---------------------------------------------------------------------------
local weapons
local function weaponData()
  if weapons then return weapons end
  weapons = {}
  for id, row in pairs(ns.WEAPON_SKILLS or {}) do
    local cl, who, lvl, cost = row:match("^([^|]*)|([^|]*)|(%d+)|(%d+)$")
    if cl then
      local w = { id = id, classes = {}, who = {}, level = tonumber(lvl), cost = tonumber(cost) }
      for c in cl:gmatch("%u+") do w.classes[c] = true end
      for n in who:gmatch("%d+") do w.who[tonumber(n)] = true end
      weapons[#weapons + 1] = w
    end
  end
  table.sort(weapons, function(a, b) return a.id < b.id end)
  return weapons
end
local function mapName(map)
  local ok, i = pcall(C_Map.GetMapInfo, map)
  return ok and type(i) == "table" and ns.isStr(i.name) and i.name or "?"
end
-- Maîtrises que ta classe peut apprendre et que tu n'as pas : { id, level, cost, price, masters = { lieu… } (le plus proche d'abord) }
-- all : aussi celles que tu connais (known = true). price : chez le maître le plus proche, avec ta réduction de réputation
-- cls : une autre classe (pour préparer un autre personnage) : toutes ses maîtrises, rien n'est « connu »
function ns:WeaponsToLearn(all, cls)
  local c, out = cls or class(), {}
  local other = cls and cls ~= class()
  local here = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
  for _, w in ipairs(weaponData()) do
    local known = not other and ns.TrainerKnown(w.id)
    if w.classes[c or ""] and (all or not known) then
      local masters = {}
      for _, list in pairs(places("armes")) do
        for _, p in ipairs(list) do
          if forMe(p.side) then
            for n in p.extra:gmatch("%d+") do if w.who[tonumber(n)] then masters[#masters + 1] = p break end end
          end
        end
      end
      if #masters > 0 then
        table.sort(masters, function(a, b)
          if (a.map == here) ~= (b.map == here) then return a.map == here end
          return a.map < b.map
        end)
        local pct = 0
        for n in masters[1].extra:gmatch("%d+") do
          if w.who[tonumber(n)] and ns.TrainerNpcDiscount then pct = math.max(pct, (ns:TrainerNpcDiscount(tonumber(n)))) end
        end
        out[#out + 1] = { id = w.id, level = w.level, cost = w.cost, price = ns.TrainerPriced and ns.TrainerPriced(w.cost, pct) or w.cost,
          masters = masters, known = known or nil }
      end
    end
  end
  return out
end
function ns.ServiceMapName(map) return mapName(map) end

---------------------------------------------------------------------------
-- Vendeurs de grimoires du démoniste (lignes « WARLOCK:demon » de ServicesData.lua)
-- Ce que chacun vend : ceux des capitales et Greshka (Marais des Chagrins) vendent tout ; les autres, les grimoires de
-- certains démons seulement, plus quelques grimoires à part. D'après l'addon OneForAll - Forever (Data/WarlockGrimoires.lua,
-- GPL-3.0-or-later), lui-même d'après QuestieDB Forever. Greshka manque aux données des services : ajouté ici.
---------------------------------------------------------------------------
local DEMON_ONLY = {
  ["Dannie Fizzwizzle"] = { Imp = true, Voidwalker = true },
  ["Wren Darkspring"] = { Imp = true, [16376] = true },
  ["Hraug"] = { Imp = true },
  ["Kitha"] = { Imp = true, Voidwalker = true },
  ["Cylina Darkheart"] = { Imp = true, Voidwalker = true, [16374] = true },
  ["Dane Winslow"] = { Imp = true, [16373] = true },
  ["Gina Lang"] = { Imp = true, Voidwalker = true },
  ["Kayla Smithe"] = { Imp = true },
}
-- Grimoire vendu par deux marchands seulement (Dévorer la magie, rang 3)
local DEMON_RARE = { [16382] = { ["Jubahl Corpseseeker"] = true, ["Greshka"] = true } }
local DEMON_FR = { Imp = "diablotin", Voidwalker = "marcheur du Vide", Succubus = "succube", Felhunter = "chasseur corrompu" }
ns._DEMON_FR = DEMON_FR
local demonVendors
local function demonList()
  if demonVendors then return demonVendors end
  demonVendors = {}
  local rows = {}
  for _, row in ipairs(ns.SERVICES and ns.SERVICES.classe or {}) do if row:find("|WARLOCK:demon", 1, true) then rows[#rows + 1] = row end end
  for _, row in ipairs(DEMON_EXTRA) do rows[#rows + 1] = row end
  for _, row in ipairs(rows) do
    local map, x, y, s, fr, en = row:match("^(%d+)|([%d.]+)|([%d.]+)|(%u+)|([^|]*)|([^|]*)|")
    if map then
      local key = en ~= "" and en or fr
      demonVendors[#demonVendors + 1] = { map = tonumber(map), x = tonumber(x), y = tonumber(y), side = s, key = key,
        name = ns.LANG == "en" and key or fr, only = DEMON_ONLY[key] }
    end
  end
  return demonVendors
end
-- Ce vendeur a-t-il ce grimoire ? (sans grimoire : vrai) ; succube et incube lisent les mêmes grimoires
local function demonSells(v, item, family)
  if not item then return true end
  if DEMON_RARE[item] then return DEMON_RARE[item][v.key] == true end
  if not v.only then return true end
  family = family == "Incubus" and "Succubus" or family
  return (v.only[family] or v.only[item]) and true or false
end
-- Vendeurs de ton camp (ou de tous les camps), ceux de ta zone d'abord, puis ceux qui vendent tout.
-- item / family : seulement ceux qui vendent ce grimoire. Chaque vendeur : map, x, y, name, side, only (démons, en français)
function ns:DemonTomeVendors(item, family, anySide)
  local here = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
  local out = {}
  for _, v in ipairs(demonList()) do
    if (anySide or forMe(v.side)) and demonSells(v, item, family) then
      local only
      if v.only then
        only = {}
        for _, d in ipairs({ "Imp", "Voidwalker", "Succubus", "Felhunter" }) do if v.only[d] then only[#only + 1] = ns.Tr(DEMON_FR[d]) end end
      end
      out[#out + 1] = { map = v.map, x = v.x, y = v.y, name = v.name, side = v.side, only = only, all = not v.only }
    end
  end
  table.sort(out, function(a, b)
    if (a.map == here) ~= (b.map == here) then return a.map == here end
    if a.all ~= b.all then return a.all end
    return a.name < b.name
  end)
  return out
end

---------------------------------------------------------------------------
-- Repères de la carte
---------------------------------------------------------------------------
-- Ce que ce maître de métier peut encore t'apprendre : rien si tu as dépassé son rang
local function profPlaces(map, put)
  if not (ns.MyProfessions and ns.ProfTrainers) then return end
  for _, p in ipairs(ns:MyProfessions() or {}) do
    for _, t in ipairs(ns:ProfTrainers(ns.RecipeLineName(p.skillLine)) or {}) do
      if t.map == map and t.x and t.y and t.cap >= (p.rank or 0) then
        put({ svc = "metier", map = map, x = t.x, y = t.y, name = t.name, prof = p.name, cap = t.cap, spec = t.spec, icon = p.icon })
      end
    end
  end
end
-- Recettes favorites (étoile du livre de recettes) pas encore apprises : leurs vendeurs, les monstres qui les donnent
-- et le donneur de leur quête, sur cette carte (ce que What's Training montrait pour les recettes épinglées) ; map nil :
-- sur toutes les cartes (fenêtre « Recettes favorites à trouver », ConfortLieux.lua)
local function recipePlaces(map, put)
  local fav = ns.db and ns.db.favRecipes
  if not (fav and next(fav) and ns.RecipeBySpell) then return end
  local fac, at, mine = side(), {}, {}
  for _, p in ipairs(ns:MyProfessions()) do mine[p.skillLine] = true end
  local cur
  local function spot(key, n, x, y, recipe, where)
    if not (x and y) then return end
    local p = at[key]
    if not p then
      p = { svc = "recette", map = where or map, x = x, y = y, name = n, recipes = {}, spells = {} }
      at[key] = p
      put(p)
    end
    p.recipes[#p.recipes + 1] = recipe
    p.spells[#p.spells + 1] = cur
  end
  local function here(m) return map == nil or m == map end
  for spell in pairs(fav) do
    local e = ns:RecipeBySpell(spell)
    local r = e and e.r
    if r and mine[e.line] and not (ns.TrainerKnown and ns.TrainerKnown(spell)) then
      local name = ns:RecipeName(r)
      cur = spell
      for _, v in ipairs(r.vendors or {}) do
        local n = (not v.fac or not fac or v.fac == fac) and ns.RecipeNpc(v.npc)
        if n and here(n.map) then spot("n" .. v.npc, n.name .. " · " .. ns.Tr("vendeur"), n.x, n.y, name, n.map) end
      end
      for kind, id in tostring(ns.RECIPE_DROPS and ns.RECIPE_DROPS[spell] or ""):gsub("^%d+|", ""):gmatch("([bz]?)(%d+)") do
        local n = kind ~= "z" and (not ns.NpcKillable or ns.NpcKillable(id)) and ns.RecipeNpc(id)
        if n and here(n.map) then spot("n" .. id, n.name .. " · " .. ns.Tr(kind == "b" and "boss" or "butin"), n.x, n.y, name, n.map) end
      end
      for _, q in ipairs(r.quests or {}) do
        local g = (not q.fac or not fac or q.fac == fac) and ns.RecipeQuestGiver and ns.RecipeQuestGiver(q.id)
        if g and here(g.map) then spot("q" .. q.id, g.name .. " · " .. ns.Tr("quête"), g.x, g.y, name, g.map) end
      end
    end
  end
end
ns._RecipePlaces = recipePlaces -- (tests)
function ns._MapServices(map)
  local out = {}
  local me = class()
  local function put(p) out[#out + 1] = p end
  for _, k in ipairs(ORDER) do
    if ns:ConfortOn(KIND[k][1]) and not (KIND[k][1] == "lmHunter" and me ~= "HUNTER" and not (k == "munitions" and (me == "WARRIOR" or me == "ROGUE"))) then
      if k == "metier" then profPlaces(map, put)
      elseif k == "recette" then recipePlaces(map, put)
      else
        for _, p in ipairs(places(k)[map] or {}) do
          if forMe(p.side) and (k ~= "classe" or p.extra:match("^%u+") == me) then put(p) end
        end
      end
    end
  end
  return out
end
-- Le lieu le plus proche d'un service pour ton camp : { map, x, y, name } (autre continent : en dernier). Maître de classe :
-- celui de ta classe (role : « pet », « demon » ou « portal », les maîtres à part).
function ns.NearestService(kind, role)
  local want = kind == "classe" and class() .. (role and ":" .. role or "") or nil
  local l = {}
  for _, list in pairs(places(kind)) do for _, p in ipairs(list) do if forMe(p.side) and (not want or p.extra == want) then l[#l + 1] = p end end end
  table.sort(l, function(a, b) if a.map ~= b.map then return a.map < b.map end return a.x < b.x end)
  return ns.NearestPlace and ns.NearestPlace(l) or l[1]
end
function ns._ServiceIcon(p) return KIND[p.svc][2] end

function ns._ServiceTip(tt, p)
  local title = KIND[p.svc][3]
  local special = p.svc == "classe" and SPECIAL[p.extra:match(":(%l+)$") or ""]
  if p.svc == "metier" then tt:AddLine(p.prof, 1, 0.82, 0) else ns.TrAdd(tt, special or title, 1, 0.82, 0) end
  tt:AddLine(p.name, 1, 1, 1, true)
  if p.svc == "recette" then for _, n in ipairs(p.recipes or {}) do tt:AddLine(n, 0.35, 1, 0.45, true) end end
  if p.svc == "metier" then
    tt:AddLine(ns.FrEn("Enseigne jusqu'à " .. p.cap .. " de compétence", "Teaches up to skill " .. p.cap), 0.8, 0.8, 0.85)
    if p.spec then tt:AddLine(ns.Tr(p.spec), 0.8, 0.8, 0.85) end
  elseif p.svc == "classe" and (not special or p.extra == "HUNTER:pet") and ns.TrainerList then
    local now, _, cost, pet, petCost = ns:TrainerList(0)
    local n, c = #now, cost
    if special then n, c = pet and #pet or 0, petCost or 0 end
    if n > 0 then ns.TrAdd(tt, ns.N(n, special and "technique à apprendre" or "sort à apprendre", special and "techniques à apprendre" or "sorts à apprendre") .. " · " .. ns.MoneyText(c), 0.35, 1, 0.45)
    else ns.TrAdd(tt, "Rien de nouveau pour toi", 0.6, 0.6, 0.65) end
  elseif p.svc == "armes" then
    local c = class()
    for _, w in ipairs(weaponData()) do
      local here = false
      for n in p.extra:gmatch("%d+") do if w.who[tonumber(n)] then here = true end end
      if here and w.classes[c or ""] then
        local name = ns:SpellLabel(w.id)
        if ns.TrainerKnown(w.id) then tt:AddDoubleLine(name, ns.Tr("connue"), 0.55, 0.55, 0.6, 0.55, 0.55, 0.6)
        else tt:AddDoubleLine(name, ns.MoneyText(w.cost), 0.35, 1, 0.45, 1, 1, 1) end
      end
    end
  end
  ns.TrAdd(tt, "Clic : poser un repère et suivre la flèche", 0.55, 0.55, 0.6)
end
function ns._ServiceClick(p)
  if ns.GoTo(p.map, p.x, p.y, p.name) then ns.Notice(string.format("Repère placé : %s.", p.name)) end
end
