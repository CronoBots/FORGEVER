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
}
local ORDER = { "classe", "armes", "banque", "hv", "auberge", "metier", "ecurie", "munitions", "repare" }
-- Maîtres à part : dresseur de familiers, maître des démons, maître des portails
local SPECIAL = { pet = "Dresseur de familiers", demon = "Vendeur de grimoires de démon", portal = "Maître des portails" }

local function class() return (select(2, UnitClass("player"))) end
local function side() local f = UnitFactionGroup and UnitFactionGroup("player"); return f == "Horde" and "H" or f == "Alliance" and "A" or nil end
local function forMe(s) local m = side(); return not m or s:find(m, 1, true) ~= nil end

-- Lieux d'un service, par carte (lus une fois, à la première carte ouverte)
local byMap = {}
local function places(kind)
  local t = byMap[kind]
  if t then return t end
  t = {}
  for _, row in ipairs(ns.SERVICES and ns.SERVICES[kind] or {}) do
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
-- Maîtrises que ta classe peut apprendre et que tu n'as pas : { id, level, cost, masters = { lieu… } (le plus proche d'abord) }
function ns:WeaponsToLearn()
  local c, out = class(), {}
  local here = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
  for _, w in ipairs(weaponData()) do
    if w.classes[c or ""] and not ns.TrainerKnown(w.id) then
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
        out[#out + 1] = { id = w.id, level = w.level, cost = w.cost, masters = masters }
      end
    end
  end
  return out
end
function ns.ServiceMapName(map) return mapName(map) end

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
function ns._MapServices(map)
  local out = {}
  local me = class()
  local function put(p) out[#out + 1] = p end
  for _, k in ipairs(ORDER) do
    if ns:ConfortOn(KIND[k][1]) and not (KIND[k][1] == "lmHunter" and me ~= "HUNTER") then
      if k == "metier" then profPlaces(map, put)
      else
        for _, p in ipairs(places(k)[map] or {}) do
          if forMe(p.side) and (k ~= "classe" or p.extra:match("^%u+") == me) then put(p) end
        end
      end
    end
  end
  return out
end
function ns._ServiceIcon(p) return KIND[p.svc][2] end

function ns._ServiceTip(tt, p)
  local title = KIND[p.svc][3]
  local special = p.svc == "classe" and SPECIAL[p.extra:match(":(%l+)$") or ""]
  if p.svc == "metier" then tt:AddLine(p.prof, 1, 0.82, 0) else ns.TrAdd(tt, special or title, 1, 0.82, 0) end
  tt:AddLine(p.name, 1, 1, 1, true)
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
