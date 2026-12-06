local ADDON, ns = ...

-- Enchantements (fichiers du jeu) : le meilleur pour chaque emplacement, classé pour ta spé.

-- Type d'emplacement des fichiers du jeu -> emplacements du personnage
local ENCH_SLOT = { [1] = { 1 }, [3] = { 3 }, [4] = { 15 }, [5] = { 5 }, [6] = { 9 }, [7] = { 10 }, [9] = { 7 }, [10] = { 8 },
  [13] = { 16, 17 }, [14] = { 18 } }
-- Enchantements à effet (non chiffrables en stats, mais souvent les meilleurs) : Croisé, Arme ardente, Vol de vie,
-- Froid glacial, Impie, Frappe et Impact supérieurs
ns.PROC_ENCHANTS = { [1900] = true, [803] = true, [1898] = true, [1894] = true, [1899] = true, [1897] = true, [1896] = true }

local list
local function load()
  if list then return list end
  list = {}
  for _, raw in ipairs(ns.ENCHANTS_DB or {}) do
    local f = {}
    for x in (raw .. "|"):gmatch("([^|]*)|") do f[#f + 1] = x end
    local types = { [tonumber(f[4]) or 0] = true }
    for t in (f[5] or ""):gmatch("%d+") do types[tonumber(t)] = true end
    local slots = {}
    for t in pairs(types) do for _, s in ipairs(ENCH_SLOT[t] or {}) do slots[s] = true end end
    local stats = {}
    for k, v in (f[7] or ""):gmatch("(%u+)=([%d%.%-]+)") do stats[k] = tonumber(v) end
    list[#list + 1] = { effect = tonumber(f[1]) or 0, spell = tonumber(f[2]) or 0, item = tonumber(f[3]), type = tonumber(f[4]) or 0,
      slots = slots, weapon = tonumber(f[6]) or 0, stats = stats, nameEN = f[8] }
  end
  return list
end

local byEffect
function ns.EnchantByEffect(id)
  if not byEffect then
    byEffect = {}
    for _, e in ipairs(load()) do byEffect[e.effect] = e end
  end
  return byEffect[id]
end

-- Nom de l'enchantement dans la langue du jeu (nom du sort), sinon nom anglais des fichiers du jeu
function ns:EnchantName(e)
  if not e then return "?" end
  local name
  if C_Spell and C_Spell.GetSpellName then
    local ok, n = pcall(C_Spell.GetSpellName, e.spell); if ok and ns.isStr(n) then name = n end
  elseif GetSpellInfo then
    local ok, n = pcall(GetSpellInfo, e.spell); if ok and ns.isStr(n) then name = n end
  end
  return name or e.nameEN or ("Enchantement " .. e.effect)
end

local function fits(e, slot, link)
  if not e.slots[slot] then return false end
  if e.type ~= 13 then return true end
  local loc = link and ns.GetEquipLoc(link) or ""
  -- 0 toute arme, 1 deux mains, 2 bouclier, 4 bâton, 5 main gauche tenue
  if e.weapon == 2 then return loc == "INVTYPE_SHIELD" end
  if e.weapon == 5 then return loc == "INVTYPE_HOLDABLE" end
  if loc == "INVTYPE_SHIELD" or loc == "INVTYPE_HOLDABLE" then return false end
  if e.weapon == 1 or e.weapon == 4 then return loc == "INVTYPE_2HWEAPON" end
  return true
end

-- Meilleur enchantement chiffrable pour l'emplacement (et l'objet porté), et l'enchantement actuel
function ns:BestEnchant(slot, link)
  local key = self:GetProfileKey()
  local best, bestScore = nil, 0
  for _, e in ipairs(load()) do
    if fits(e, slot, link) then
      local s = self:StatsScore(e.stats, key)
      if s > bestScore then best, bestScore = e, s end
    end
  end
  local curId = link and ns.GetEnchantID(link) or 0
  local cur = curId > 0 and ns.EnchantByEffect(curId) or nil
  local curScore = cur and self:StatsScore(cur.stats, key) or 0
  return best, bestScore, cur, curScore, curId
end

-- Conseil d'enchantement pour chaque emplacement porté
function ns:EnchantAdvice()
  local out = {}
  local e = self:Equipped()
  for slot = 1, 18 do
    local link = e.links[slot]
    if link and self:IsEnchantable(slot, link) then
      local best, bs, cur, cs, curId = self:BestEnchant(slot, link)
      local status
      -- Enchantement actuel sans stats chiffrables (effet, dégâts…) ou absent de la base : sa valeur est
      -- inconnue, on ne conseille pas de le remplacer par un enchantement à stats
      local unmeasured = curId > 0 and (not cur or next(cur.stats) == nil)
      if curId > 0 and (ns.PROC_ENCHANTS[curId] or unmeasured) then status = "proc"
      elseif curId == 0 then status = best and "missing" or "none"
      elseif best and bs > cs + 0.05 then status = "better"
      else status = "ok" end
      out[#out + 1] = { slot = slot, link = link, best = best, bestScore = bs, cur = cur, curId = curId, status = status }
    end
  end
  return out
end
