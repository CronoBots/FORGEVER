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
      local easy, es
      if status == "better" or status == "missing" then
        easy, es = self:BestEasyEnchant(slot, link)
        if easy == best or not easy or es <= cs + 0.05 then easy, es = nil, nil end
      end
      out[#out + 1] = { slot = slot, link = link, best = best, bestScore = bs, cur = cur, curScore = cs, curId = curId, status = status,
        easy = easy, easyScore = es }
    end
  end
  return out
end

---------------------------------------------------------------------------
-- Où trouver un enchantement : recette (enchantement, travail du cuir pour les renforts d'armure),
-- qui la connaît (toi, tes personnages, ta guilde), et la meilleure option que tu peux avoir tout de suite
---------------------------------------------------------------------------
local PROF_FR = { [333] = "Enchantement", [165] = "Travail du cuir", [164] = "Forge", [202] = "Ingénierie", [197] = "Couture" }
local recipeIndex
local function recipeOf(e)
  if not recipeIndex then
    recipeIndex = { spell = {}, item = {} }
    for skillLine in pairs(PROF_FR) do
      for _, r in ipairs(ns.ProfessionRecipes and ns.ProfessionRecipes(skillLine) or {}) do
        r.skillLine = skillLine
        if r.spell then recipeIndex.spell[r.spell] = r end
        if r.teach then recipeIndex.item[r.teach] = recipeIndex.item[r.teach] or r end
        if r.creates then recipeIndex.item[r.creates] = recipeIndex.item[r.creates] or r end
      end
    end
  end
  return recipeIndex.spell[e.spell] or (e.item and recipeIndex.item[e.item]) or nil
end
ns.EnchantRecipe = recipeOf
ns.EnchantList = load

-- Qui sait le faire : toi, tes autres personnages (recettes lues), ta guilde (addon)
local function whoKnows(e, r)
  local me, alts, guild = false, {}, {}
  if r and r.spell and ns.TrainerKnown and ns.TrainerKnown(r.spell) then me = true end
  local crafts = ns.db and ns.db.crafts or {}
  for _, key in ipairs({ e.item or false, r and r.creates or false, r and r.spell and ("s" .. r.spell) or false }) do
    local c = key and crafts[key]
    if c and c.by then
      for who in pairs(c.by) do
        if who == ns.charKey then me = true else alts[#alts + 1] = (tostring(who):match("^[^%-]+") or who) end
      end
    end
  end
  if ns.GuildMembers then
    local ok, members = pcall(ns.GuildMembers, ns)
    local codes = {}
    if r and r.spell then codes["s" .. r.spell] = true end
    if e.item then codes["i" .. e.item] = true end
    if r and r.creates then codes["i" .. r.creates] = true end
    for name, m in pairs(ok and members or {}) do
      for _, list in pairs(m.recipes or {}) do
        for code in tostring(list):gmatch("[^,]+") do
          if codes[code] then guild[#guild + 1] = (tostring(name):match("^[^%-]+") or name); break end
        end
      end
    end
  end
  return me, alts, guild
end

-- Facile à avoir : quelqu'un de chez toi la connaît, ou la recette s'apprend chez un maître ou un vendeur
local function access(e)
  local r = recipeOf(e)
  local me, alts, guild = whoKnows(e, r)
  local easy = me or #alts > 0 or #guild > 0 or (r and (r.src:find("t", 1, true) or r.src:find("v", 1, true)) and #r.rep == 0) or false
  return { r = r, me = me, alts = alts, guild = guild, easy = easy and true or false }
end

-- Texte « comment l'avoir », sur une ou deux lignes
function ns:EnchantHowTo(e)
  if not e then return nil end
  local a = access(e)
  local r = a.r
  local parts = {}
  if a.me then parts[#parts + 1] = "|cff40ff40Tu sais le faire.|r" end
  if #a.alts > 0 then parts[#parts + 1] = "Tes personnages : " .. table.concat(a.alts, ", ") end
  if #a.guild > 0 then
    local g = {}
    for i = 1, math.min(#a.guild, 4) do g[i] = a.guild[i] end
    parts[#parts + 1] = "Guilde : " .. table.concat(g, ", ") .. (#a.guild > 4 and (" +" .. (#a.guild - 4)) or "")
  end
  if r then
    local srcs = {}
    for c in r.src:gmatch("%a") do srcs[#srcs + 1] = (ns.PROF_SOURCE_FR or {})[c] or c end
    local line = (PROF_FR[r.skillLine] or "Métier") .. " " .. (r.skill or 0) .. (#srcs > 0 and (" · recette : " .. table.concat(srcs, ", ")) or "")
    local rep, repOk = ns.RecipeRep and ns:RecipeRep(r)
    if rep then line = line .. " · " .. rep .. (repOk and " ✓" or "") end
    local where = ns.RecipeWhere and ns:RecipeWhere(r) or {}
    if #where > 0 then line = line .. " (" .. table.concat(where, ", ", 1, math.min(#where, 2)) .. ")" end
    parts[#parts + 1] = line
  elseif not (a.me or #a.alts > 0 or #a.guild > 0) then
    parts[#parts + 1] = "Recette inconnue de l'addon : demande à un enchanteur."
  end
  if not a.easy and r then parts[#parts + 1] = "|cffff8000Personne chez toi ne la connaît : rare à trouver.|r" end
  return table.concat(parts, "\n"), a.easy
end

-- Stats de l'enchantement en clair : « +7 Agilité »
function ns:EnchantStatsText(e)
  if not e or not e.stats then return "" end
  local t = {}
  for k, v in pairs(e.stats) do
    local label = (ns.STAT_LABELS[k] or k):gsub(" %(par 1 %%%)", "")
    t[#t + 1] = string.format("+%s %s%s", v, label, ns.PERCENT_STATS[k] and " %" or "")
  end
  table.sort(t)
  return table.concat(t, ", ")
end

-- Meilleur enchantement que tu peux avoir sans chercher une recette rare
function ns:BestEasyEnchant(slot, link)
  local key = self:GetProfileKey()
  local best, bestScore = nil, 0
  for _, e in ipairs(load()) do
    if fits(e, slot, link) then
      local s = self:StatsScore(e.stats, key)
      if s > bestScore and access(e).easy then best, bestScore = e, s end
    end
  end
  return best, bestScore
end
