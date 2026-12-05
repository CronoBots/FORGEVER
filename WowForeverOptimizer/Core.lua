local ADDON, ns = ...

local C_Item_ = C_Item or {}
local GetItemStatsF = C_Item_.GetItemStats or GetItemStats
local GetItemInfoInstantF = C_Item_.GetItemInfoInstant or GetItemInfoInstant

function ns.Print(msg)
  DEFAULT_CHAT_FRAME:AddMessage("|cff33ccff[WFO]|r " .. tostring(msg))
end

-- Valeurs « secrètes » (restrictions Midnight) : on ne les lit jamais.
local function isNum(v)
  if issecretvalue and issecretvalue(v) then return false end
  return type(v) == "number"
end
ns.isNum = isNum

local function isStr(v)
  if issecretvalue and issecretvalue(v) then return false end
  return type(v) == "string"
end
ns.isStr = isStr

function ns.GetEquipLoc(link)
  if not isStr(link) then return nil end
  local ok, _, _, _, equipLoc = pcall(GetItemInfoInstantF, link)
  if ok and isStr(equipLoc) and equipLoc ~= "" then return equipLoc end
  return nil
end

function ns.GetItemID(link)
  if not isStr(link) then return nil end
  local ok, itemID = pcall(GetItemInfoInstantF, link)
  if ok and isNum(itemID) then return itemID end
  return nil
end

---------------------------------------------------------------------------
-- Base de données
---------------------------------------------------------------------------
function ns:InitDB()
  WFO_DB = WFO_DB or {}
  local db = WFO_DB
  db.override = db.override or {}
  db.weights = db.weights or {}
  db.caps = db.caps or {}
  for k, v in pairs(ns.DEFAULT_CAPS) do
    if db.caps[k] == nil then db.caps[k] = v end
  end
  if db.tooltip == nil then db.tooltip = true end
  self.db = db
  self.charKey = (UnitName("player") or "?") .. "-" .. (GetRealmName() or "?")
end

---------------------------------------------------------------------------
-- Profil (spé)
---------------------------------------------------------------------------
function ns:DetectProfileKey()
  local _, class = UnitClass("player")
  local info = ns.CLASSES[class]
  if not info then return "GENERIC" end

  -- Client moderne : spécialisation
  if GetSpecialization then
    local ok, idx = pcall(GetSpecialization)
    if ok and isNum(idx) and idx > 0 and info.specs[idx] then
      return info.specs[idx]
    end
  end

  -- Arbres de talents : celui qui a le plus de points
  if GetNumTalentTabs and GetTalentTabInfo then
    local ok, n = pcall(GetNumTalentTabs)
    if ok and isNum(n) and n > 0 then
      local bestIdx, bestPts = nil, 0
      for i = 1, n do
        local r = { pcall(GetTalentTabInfo, i) }
        if r[1] then
          local pts
          -- Format récent : id, nom, description, icône, points…  / ancien : nom, icône, points…
          if isNum(r[6]) then pts = r[6] elseif isNum(r[4]) then pts = r[4] end
          if pts and pts > bestPts then bestIdx, bestPts = i, pts end
        end
      end
      if bestIdx and info.tabs[bestIdx] then return info.tabs[bestIdx] end
    end
  end

  return info.default
end

function ns:HasOverride()
  local key = self.db and self.db.override[self.charKey]
  return key ~= nil and ns.PROFILES[key] ~= nil
end

function ns:GetProfileKey()
  if self:HasOverride() then return self.db.override[self.charKey] end
  return self:DetectProfileKey()
end

function ns:GetProfile()
  local key = self:GetProfileKey()
  return ns.PROFILES[key] or ns.PROFILES.GENERIC, key
end

function ns:SetOverride(key)
  if key ~= nil and not ns.PROFILES[key] then return false end
  self.db.override[self.charKey] = key
  self:InvalidateCaches()
  if self.RefreshUI then self:RefreshUI() end
  return true
end

---------------------------------------------------------------------------
-- Poids
---------------------------------------------------------------------------
function ns:GetWeights(key)
  key = key or self:GetProfileKey()
  local custom = self.db and self.db.weights[key]
  if custom then return custom, true end
  local p = ns.PROFILES[key] or ns.PROFILES.GENERIC
  return p.w, false
end

function ns:SetWeights(key, weights)
  self.db.weights[key] = weights
  self:InvalidateCaches()
end

function ns:ResetWeights(key)
  self.db.weights[key] = nil
  self:InvalidateCaches()
end

-- "STR=1, AGI=0.5, HIT=15"  ->  table
function ns:ParseWeights(text)
  local base = {}
  local cur = self:GetWeights()
  for k, v in pairs(cur) do base[k] = v end
  local count = 0
  for stat, val in tostring(text):gmatch("(%a+)%s*[=:]%s*(-?[%d%.]+)") do
    stat = stat:upper()
    local num = tonumber(val)
    if ns.STAT_LABELS[stat] and num then
      base[stat] = num
      count = count + 1
    end
  end
  return base, count
end

---------------------------------------------------------------------------
-- Conversions de score
---------------------------------------------------------------------------
local CR_CANDIDATES = {
  HIT = { "CR_HIT", "CR_HIT_MELEE", "CR_HIT_SPELL", "CR_HIT_RANGED" },
  CRIT = { "CR_CRIT", "CR_CRIT_MELEE", "CR_CRIT_SPELL", "CR_CRIT_RANGED" },
  HASTE = { "CR_HASTE", "CR_HASTE_MELEE", "CR_HASTE_SPELL", "CR_HASTE_RANGED" },
  EXP = { "CR_EXPERTISE" },
}

ns.ratingCache = {}
ns.measured = {}

function ns:InvalidateCaches()
  wipe(self.ratingCache)
  self.hitCache = nil
end

function ns:RatingPerPercent(stat)
  local cached = self.ratingCache[stat]
  if cached then return cached end
  local ratio
  if GetCombatRating and GetCombatRatingBonus and not InCombatLockdown() then
    for _, name in ipairs(CR_CANDIDATES[stat] or {}) do
      local id = _G[name]
      if isNum(id) then
        local ok1, rating = pcall(GetCombatRating, id)
        local ok2, bonus = pcall(GetCombatRatingBonus, id)
        if ok1 and ok2 and isNum(rating) and isNum(bonus) and rating > 0 and bonus > 0 then
          ratio = rating / bonus
          break
        end
      end
    end
  end
  self.measured[stat] = ratio ~= nil
  ratio = ratio or ns.RATING_FALLBACK[stat] or 10
  self.ratingCache[stat] = ratio
  return ratio
end

-- Toucher actuel (en points de score) pour le type melee / ranged / spell
function ns:GetCurrentHit(hitType)
  self.hitCache = self.hitCache or {}
  local c = self.hitCache[hitType]
  if c then return c.rating, c.pct end

  local pct = 0
  if GetCombatRatingBonus and not InCombatLockdown() then
    local names
    if hitType == "spell" then names = { "CR_HIT_SPELL", "CR_HIT" }
    elseif hitType == "ranged" then names = { "CR_HIT_RANGED", "CR_HIT" }
    else names = { "CR_HIT_MELEE", "CR_HIT" } end
    for _, n in ipairs(names) do
      local id = _G[n]
      if isNum(id) then
        local ok, b = pcall(GetCombatRatingBonus, id)
        if ok and isNum(b) then pct = b; break end
      end
    end
  end
  local modF = (hitType == "spell") and GetSpellHitModifier or GetHitModifier
  if modF then
    local ok, m = pcall(modF)
    if ok and isNum(m) and m > 0 and m < 30 then pct = pct + m end
  end
  local rating = pct * self:RatingPerPercent("HIT")
  self.hitCache[hitType] = { rating = rating, pct = pct }
  return rating, pct
end

---------------------------------------------------------------------------
-- Stats et score d'un objet
---------------------------------------------------------------------------
function ns:GetItemStatTable(link)
  if not isStr(link) or not GetItemStatsF then return nil end
  local ok, raw = pcall(GetItemStatsF, link)
  if not ok or type(raw) ~= "table" then return nil end
  local t = {}
  for key, val in pairs(raw) do
    local stat = ns.STAT_KEYS[key]
    if stat and isNum(val) then t[stat] = (t[stat] or 0) + val end
  end
  return t, raw
end

function ns:HitOf(link)
  if not link then return 0 end
  local t = self:GetItemStatTable(link)
  return (t and t.HIT) or 0
end

-- opts.slot : emplacement visé (16/17 pour les armes)
-- opts.replacedHit : toucher de l'objet qui serait retiré (pour le plafond)
function ns:ScoreItem(link, opts)
  opts = opts or {}
  local stats = self:GetItemStatTable(link)
  if not stats then return nil end
  local key = opts.profileKey or self:GetProfileKey()
  local profile = ns.PROFILES[key] or ns.PROFILES.GENERIC
  local w = self:GetWeights(key)
  local equipLoc = ns.GetEquipLoc(link)
  local score = 0

  for stat, val in pairs(stats) do
    local weight = w[stat] or 0
    if weight ~= 0 then
      local v = val
      if stat == "HIT" and profile.hit then
        local capPct = self.db.caps[profile.hit] or 0
        local capRating = capPct * self:RatingPerPercent("HIT")
        local current = self:GetCurrentHit(profile.hit)
        local room = math.max(0, capRating - (current - (opts.replacedHit or 0)))
        v = math.min(val, room)
      end
      if ns.PERCENT_STATS[stat] then
        weight = weight / self:RatingPerPercent(stat)
      elseif stat == "DPS" then
        local isRanged = equipLoc and ns.RANGED_LOCS[equipLoc] or false
        local wantRanged = profile.dps == "ranged"
        if isRanged ~= wantRanged then weight = weight * 0.1 end
        if opts.slot == 17 then weight = weight * 0.5 end
      end
      score = score + weight * v
    end
  end
  return score, stats
end

---------------------------------------------------------------------------
-- Ensembles (bonus officiels convertis en stats, voir SetsData.lua)
---------------------------------------------------------------------------
-- Score d'un tableau de stats (sans plafond de toucher) pour le profil donné
function ns:StatsScore(stats, key)
  key = key or self:GetProfileKey()
  local w = self:GetWeights(key)
  local s = 0
  for stat, val in pairs(stats or {}) do
    local weight = w[stat] or 0
    if weight ~= 0 then
      if ns.PERCENT_STATS[stat] then weight = weight / self:RatingPerPercent(stat) end
      s = s + weight * val
    end
  end
  return s
end

function ns:SetBonusValue(setId, count, key)
  local set = ns.SETS and ns.SETS[setId]
  if not set or count < 2 then return 0 end
  local s = 0
  for _, b in ipairs(set.b) do
    if b[1] <= count then s = s + self:StatsScore(b[2], key) end
  end
  return s
end

function ns:ItemSetID(link)
  local id = ns.GetItemID(link)
  return id and ns.ITEM_SET and ns.ITEM_SET[id] or nil
end

-- Pièces de chaque ensemble portées (en ignorant les emplacements donnés)
function ns:EquippedSetCounts(exclude)
  local counts, seen = {}, {}
  for slot = 1, 18 do
    if not (exclude and exclude[slot]) then
      local link = GetInventoryItemLink("player", slot)
      local id = link and ns.GetItemID(link)
      local sid = id and ns.ITEM_SET and ns.ITEM_SET[id]
      if sid and not seen[id] then
        seen[id] = true
        counts[sid] = (counts[sid] or 0) + 1
      end
    end
  end
  return counts
end

-- Variation des bonus d'ensemble si « link » remplace les emplacements « slots »
function ns:SetDelta(link, slots)
  if not ns.SETS then return 0 end
  local key = self:GetProfileKey()
  local exclude = {}
  for _, sl in ipairs(slots) do exclude[sl] = true end
  local before = self:EquippedSetCounts(nil)
  local after = self:EquippedSetCounts(exclude)
  local sid = link and self:ItemSetID(link)
  if sid then after[sid] = (after[sid] or 0) + 1 end
  local delta, touched = 0, {}
  for k in pairs(before) do touched[k] = true end
  for k in pairs(after) do touched[k] = true end
  for k in pairs(touched) do
    delta = delta + self:SetBonusValue(k, after[k] or 0, key) - self:SetBonusValue(k, before[k] or 0, key)
  end
  return delta
end

-- Compare un objet à ce qui est porté. Renvoie newScore, oldScore, label
function ns:CompareToEquipped(link)
  local equipLoc = ns.GetEquipLoc(link)
  if not equipLoc then return nil end

  local function eq(slot) return GetInventoryItemLink("player", slot) end
  local function score(l, slot, replaced)
    if not l then return 0 end
    return self:ScoreItem(l, { slot = slot, replacedHit = self:HitOf(replaced) }) or 0
  end

  local slots = ns.LOC_SLOTS[equipLoc]
  if slots and #slots == 1 then
    local s = slots[1]
    local cur = eq(s)
    return score(link, s, cur) + self:SetDelta(link, { s }), score(cur, s, cur), ns.SLOT_NAMES[s]
  elseif slots and #slots == 2 then
    local a, b = eq(slots[1]), eq(slots[2])
    local sa, sb = score(a, slots[1], a), score(b, slots[2], b)
    if a == link or b == link then
      return score(link, slots[1], link), score(link, slots[1], link), "porté"
    end
    local worst, worstScore, worstSlot = a, sa, slots[1]
    if sb < sa then worst, worstScore, worstSlot = b, sb, slots[2] end
    return score(link, worstSlot, worst) + self:SetDelta(link, { worstSlot }), worstScore, ns.SLOT_NAMES[worstSlot]
  elseif ns.TWOH_LOCS[equipLoc] then
    local mh, oh = eq(16), eq(17)
    local old = score(mh, 16, mh) + score(oh, 17, oh)
    local repHit = self:HitOf(mh) + self:HitOf(oh)
    local new = (self:ScoreItem(link, { slot = 16, replacedHit = repHit }) or 0) + self:SetDelta(link, { 16, 17 })
    return new, old, "deux mains"
  elseif ns.MH_LOCS[equipLoc] then
    local mh = eq(16)
    return score(link, 16, mh) + self:SetDelta(link, { 16 }), score(mh, 16, mh), ns.SLOT_NAMES[16]
  elseif ns.OH_LOCS[equipLoc] then
    local oh = eq(17)
    return score(link, 17, oh) + self:SetDelta(link, { 17 }), score(oh, 17, oh), ns.SLOT_NAMES[17]
  end
  return nil
end
