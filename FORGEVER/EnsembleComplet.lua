local ADDON, ns = ...
-- Ensemble complet (24/12/2026) : les pièces qui vont le mieux ENSEMBLE pour une spé, parmi tout ce que le personnage
-- peut porter à son niveau dans la liste suivie (avant raid, raid, JcJ). Le classement par emplacement note chaque
-- pièce seule ; ici le toucher s'arrête au plafond pour tout l'équipement, les bonus d'ensemble comptent, un objet
-- n'est pris qu'une fois, et les armes suivent le style de la spé.
--
-- Méthode : quelques candidats par emplacement (les mieux notés seuls, plus les pièces d'ensemble), un départ avec le
-- meilleur de chacun, puis on reprend chaque emplacement tour à tour en gardant ce qui monte le total, jusqu'à ce que
-- plus rien ne bouge. Toujours le même résultat pour les mêmes données.
local isNum = ns.isNum
local KEEP, KEEP_SET, KEEP_MIN, PASSES = 8, 4, 5, 8
-- Manque sur un minimum : coûte bien plus que n'importe quel gain de note, en proportion de ce qui manque
local MIN_COST = 1e5

-- Minimums de stats (24/12/2026) : « au moins 150 de résistance au feu », « au moins 300 d'endurance ». Comptés sur
-- les pièces de l'ensemble (pas les enchantements ni les améliorations). Par personnage et par spé.
ns.GEAR_MIN_STATS = { { "STA", "Endurance" }, { "INT", "Intelligence" }, { "SPI", "Esprit" }, { "ARMOR", "Armure" }, { "DEF", "Défense" },
  { "MP5", "Mana / 5 s" }, { "RESFIRE", "Résistance au feu" }, { "RESNAT", "Résistance à la nature" }, { "RESFROST", "Résistance au givre" },
  { "RESSHA", "Résistance à l'ombre" }, { "RESARC", "Résistance aux arcanes" } }
local MIN_OK = {}
for _, s in ipairs(ns.GEAR_MIN_STATS) do MIN_OK[s[1]] = true end
function ns:GearMins(key)
  key = key or self:GetProfileKey()
  local all = self.db and self.db.gearMin
  local mine = type(all) == "table" and self.charKey and all[self.charKey]
  local t = type(mine) == "table" and mine[key]
  return type(t) == "table" and t or nil
end
function ns:SetGearMin(stat, value, key)
  if not (self.db and self.charKey and MIN_OK[stat]) then return end
  key = key or self:GetProfileKey()
  value = isNum(value) and math.floor(value + 0.5) or 0
  if value > 9999 then value = 9999 end
  self.db.gearMin = type(self.db.gearMin) == "table" and self.db.gearMin or {}
  local mine = self.db.gearMin[self.charKey]
  if type(mine) ~= "table" then mine = {}; self.db.gearMin[self.charKey] = mine end
  local t = type(mine[key]) == "table" and mine[key] or {}
  t[stat] = value > 0 and value or nil
  mine[key] = next(t) and t or nil
  if not next(mine) then self.db.gearMin[self.charKey] = nil end
  self.valGen = (self.valGen or 0) + 1
end
-- Ce qu'une pièce apporte à une stat à minimum (résistances : ItemResistData.lua, hors de la note)
local function minStat(self, link, id, k)
  if k:sub(1, 3) == "RES" then
    local raw = ns.ITEM_RESIST and ns.ITEM_RESIST[id]
    return raw and tonumber(raw:match(k .. "=(%d+)")) or 0
  end
  local t = self:GetItemStatTable(link)
  local v = t and t[k]
  return isNum(v) and v or 0
end

-- Emplacements dans l'ordre de la fenêtre : { emplacement, groupe d'objets }
local SLOTS = { { 1, "head" }, { 2, "neck" }, { 3, "shoulder" }, { 15, "back" }, { 5, "chest" }, { 9, "wrist" }, { 10, "hands" },
  { 6, "waist" }, { 7, "legs" }, { 8, "feet" }, { 11, "finger" }, { 12, "finger" }, { 13, "trinket" }, { 14, "trinket" },
  { 16, "mh" }, { 17, "oh" }, { 18, "ranged" } }
ns.FULLSET_SLOTS = SLOTS

-- Une arme de main gauche va-t-elle avec le style de la spé ?
local function ohOk(self, style, loc)
  if style == "2h" then return false end
  if style == "dw" then return loc == "INVTYPE_WEAPON" or loc == "INVTYPE_WEAPONOFFHAND" end
  if style == "shield" then return loc == "INVTYPE_SHIELD" end
  return loc ~= "INVTYPE_WEAPON" or self:CanDW()
end
local function mhOk(style, loc)
  local two = ns.TWOH_LOCS[loc] and true or false
  if style == "2h" then return two end
  if style == "dw" or style == "shield" then return not two end
  return true
end

-- Candidats d'un emplacement : { id, s (note seule, toucher entier), hit, set, two }
local function candidates(self, key, slot, group, style, idx, mins)
  local locked = self:IsLocked(slot)
  local out, seen = {}, {}
  local function add(link, id, loc)
    if seen[id] then return end
    local s = self:ScoreItem(link, { slot = slot, profileKey = key, intrinsic = true })
    if not isNum(s) then return end
    seen[id] = true
    local c = { id = id, link = link, s = s, hit = self:HitOf(link), exp = self:ExpOf(link), set = ns.ITEM_SET and ns.ITEM_SET[id] or nil,
      two = ns.TWOH_LOCS[loc or ""] and true or nil, loc = loc }
    if mins then
      c.m = {}
      for k in pairs(mins) do c.m[k] = minStat(self, link, id, k) end
    end
    out[#out + 1] = c
  end
  local worn = self:Equipped().links[slot]
  local wornId = worn and ns.GetItemID(worn)
  if locked then
    -- Emplacement verrouillé : ta pièce, rien d'autre
    if worn and wornId then add(worn, wornId, ns.GetEquipLoc(worn)) end
    return out, true
  end
  for loc in pairs(group.locs) do
    if (slot ~= 16 or mhOk(style, loc)) and (slot ~= 17 or ohOk(self, style, loc)) then
      for _, d in ipairs(idx.byLoc[loc] or {}) do
        if self:InGearMode(d, key) then add("wfo:" .. d.id, d.id, loc) end
      end
    end
  end
  table.sort(out, function(a, b) if a.s ~= b.s then return a.s > b.s end return a.id < b.id end)
  -- Les mieux notés, plus les meilleures pièces d'ensemble (leur bonus peut les faire passer devant)
  local keep, nSet, kept = {}, 0, {}
  for i, c in ipairs(out) do
    if i <= KEEP then keep[#keep + 1] = c; kept[c] = true
    elseif c.set and nSet < KEEP_SET and c.s > 0 then keep[#keep + 1] = c; kept[c] = true; nSet = nSet + 1 end
  end
  -- Minimums : pour chaque stat demandée, les pièces qui en donnent le plus (à égalité : la mieux notée)
  if mins then
    for k in pairs(mins) do
      local by = {}
      for _, c in ipairs(out) do if c.m[k] > 0 then by[#by + 1] = c end end
      table.sort(by, function(a, b) if a.m[k] ~= b.m[k] then return a.m[k] > b.m[k] end if a.s ~= b.s then return a.s > b.s end return a.id < b.id end)
      for i = 1, math.min(KEEP_MIN, #by) do if not kept[by[i]] then kept[by[i]] = true; keep[#keep + 1] = by[i] end end
    end
  end
  -- (ta pièce reste un choix possible, même hors de la liste suivie : l'ensemble calculé ne fait jamais moins bien)
  if worn and wornId and not seen[wornId] and not (slot == 16 and not mhOk(style, ns.GetEquipLoc(worn) or ""))
      and not (slot == 17 and not ohOk(self, style, ns.GetEquipLoc(worn) or "")) then
    local n = #out
    add(worn, wornId, ns.GetEquipLoc(worn))
    if #out > n then keep[#keep + 1] = out[#out] end
  elseif worn and wornId and seen[wornId] then
    for _, c in ipairs(out) do if c.id == wornId and not kept[c] then keep[#keep + 1] = c end end
  end
  return keep, false
end

-- Total d'un choix { [emplacement] = candidat } : notes, moins le toucher au-delà du plafond, plus les bonus d'ensemble
local function total(self, key, pick, hitRoom, hitW, mins, ex)
  local s, hit, sets, ids = 0, 0, nil, nil
  local exp = 0
  local got = mins and {}
  for _, c in pairs(pick) do
    s = s + c.s; hit = hit + c.hit; exp = exp + (c.exp or 0)
    if got and c.m then for k, v in pairs(c.m) do got[k] = (got[k] or 0) + v end end
    if c.set then
      sets = sets or {}; ids = ids or {}
      if not ids[c.id] then ids[c.id] = true; sets[c.set] = (sets[c.set] or 0) + 1 end
    end
  end
  if hitRoom and hit > hitRoom then s = s - (hit - hitRoom) * hitW end
  -- (l'expertise au-delà de l'objectif ne compte pas non plus)
  if ex and exp > ex.room then s = s - (exp - ex.room) * ex.w end
  if sets then for sid, n in pairs(sets) do s = s + self:SetBonusValue(sid, n, key) end end
  -- (la note sans le coût des minimums, puis ce coût : le choix se fait sur la différence)
  local cost = 0
  if mins then for k, need in pairs(mins) do local g = got[k] or 0; if g < need then cost = cost + (need - g) / need * MIN_COST end end end
  return s, hit, sets, cost, got, exp
end

-- Le toucher : place sous le plafond pour l'équipement (plafond moins ce qui ne vient pas des pièces), et ce que
-- vaut un point de toucher. nil : la spé n'a pas de plafond.
local function hitInfo(self, key)
  local profile = ns.PROFILES[key]
  local w = self:GetWeights(key)
  if not (profile and profile.hit and isNum(w.HIT) and w.HIT ~= 0) then return nil end
  local rpp = self:RatingPerPercent("HIT")
  if not (isNum(rpp) and rpp > 0) then return nil end
  local cap = ((self.db and self.db.caps and self.db.caps[profile.hit]) or 0) * rpp
  local gear = 0
  for _, l in pairs(self:Equipped().links) do gear = gear + self:HitOf(l) end
  local base = math.max(0, (self:GetCurrentHit(profile.hit) or 0) - gear)
  return math.max(0, cap - base), w.HIT / rpp, cap, base, rpp
end

-- Expertise : la place sous l'objectif hors équipement, et ce que vaut un point ; nil sans objectif pour cette spé
local function expInfo(self, key)
  local profile, w = ns.PROFILES[key], self:GetWeights(key)
  local capPct = self.ExpCap and self:ExpCap(profile, w)
  local rpp = self:RatingPerPercent("EXP")
  if not (capPct and isNum(rpp) and rpp > 0) then return nil end
  local gear = 0
  for _, l in pairs(self:Equipped().links) do gear = gear + self:ExpOf(l) end
  local base = math.max(0, (self:GetCurrentExp() or 0) - gear)
  local cap = capPct * rpp
  return { room = math.max(0, cap - base), w = w.EXP / rpp, cap = cap, base = base, rpp = rpp }
end

local cache
-- { rows = { { slot, group, id, link, worn (déjà porté), score } }, total, worn (total de ton équipement, même calcul),
--   gain, pct, hit = { gear, base, cap, rpp }, sets = { { id, n, value } }, key }
function ns:BestFullSet(key)
  key = key or self:GetProfileKey()
  local idx = self:WearableIndex()
  if not (cache and cache.gen == self.valGen and cache.idx == idx and cache.e == self:Equipped()) then
    cache = { gen = self.valGen, idx = idx, e = self:Equipped() }
  end
  if cache[key] then return cache[key] end
  local style = ns.PROFILES[key] and ns.PROFILES[key].weapons
  if style == "dw" and not self:CanDW() then style = nil end
  local groups = {}
  for _, g in ipairs(ns.ITEM_GROUPS) do groups[g.key] = g end
  local room, hitW, cap, base, rpp = hitInfo(self, key)
  local ex = expInfo(self, key)
  local mins = self:GearMins(key)

  local cands, lockedSlot = {}, {}
  for _, sg in ipairs(SLOTS) do
    cands[sg[1]], lockedSlot[sg[1]] = candidates(self, key, sg[1], groups[sg[2]], style, idx, mins)
  end
  -- Un choix est permis si l'objet n'est pas déjà pris ailleurs, et si les armes vont ensemble
  local pick = {}
  local function taken(id, except)
    for sl, c in pairs(pick) do if sl ~= except and (c.id == id or ns.ItemClash(c.id, id)) then return true end end
    return false
  end
  local function value() local s, _, _, cost = total(self, key, pick, room, hitW, mins, ex); return s - cost end

  -- Départ : le mieux noté de chaque emplacement
  for _, sg in ipairs(SLOTS) do
    local sl = sg[1]
    if not (sl == 17 and pick[16] and pick[16].two) then
      for _, c in ipairs(cands[sl]) do
        if not taken(c.id, sl) then pick[sl] = c; break end
      end
    end
  end
  -- Armes : toutes les paires possibles, d'un coup (arme à deux mains seule, ou main droite et main gauche)
  local function weapons()
    local bestV, bestM, bestO = value(), pick[16], pick[17]
    local keepM, keepO = pick[16], pick[17]
    for _, m in ipairs(cands[16]) do
      if not taken(m.id, 16) or (pick[17] and pick[17].id == m.id) then
        pick[16] = m
        if m.two and not lockedSlot[17] then
          pick[17] = nil
          local v = value()
          if v > bestV + 1e-6 then bestV, bestM, bestO = v, m, nil end
        else
          pick[17] = nil
          local v = value()
          if not m.two and v > bestV + 1e-6 then bestV, bestM, bestO = v, m, nil end
          if not m.two then
            for _, o in ipairs(cands[17]) do
              if o.id ~= m.id and not taken(o.id, 17) then
                pick[17] = o
                v = value()
                if v > bestV + 1e-6 then bestV, bestM, bestO = v, m, o end
              end
            end
          end
        end
      end
    end
    local changed = bestM ~= keepM or bestO ~= keepO
    pick[16], pick[17] = bestM, bestO
    return changed
  end
  for _ = 1, PASSES do
    local moved = false
    for _, sg in ipairs(SLOTS) do
      local sl = sg[1]
      if sl ~= 16 and sl ~= 17 then
        local cur, bestV, best = pick[sl], value(), pick[sl]
        for _, c in ipairs(cands[sl]) do
          if c ~= cur and not taken(c.id, sl) then
            pick[sl] = c
            local v = value()
            if v > bestV + 1e-6 then bestV, best = v, c end
          end
        end
        pick[sl] = best
        if best ~= cur then moved = true end
      end
    end
    if weapons() then moved = true end
    if not moved then break end
  end

  -- Résultat, et ton équipement mesuré de la même façon
  local e = self:Equipped()
  local sum, hit, sets, _, got, expGot = total(self, key, pick, room, hitW, mins, ex)
  local wornPick = {}
  for _, sg in ipairs(SLOTS) do
    local sl = sg[1]
    local l = e.links[sl]
    local id = l and ns.GetItemID(l)
    if l and id then
      local s = self:ScoreItem(l, { slot = sl, profileKey = key, intrinsic = true })
      if isNum(s) then
        local wc = { id = id, s = s, hit = self:HitOf(l), exp = self:ExpOf(l), set = ns.ITEM_SET and ns.ITEM_SET[id] or nil }
        if mins then wc.m = {}; for k in pairs(mins) do wc.m[k] = minStat(self, l, id, k) end end
        wornPick[sl] = wc
      end
    end
  end
  local wornSum, _, _, _, wornGot = total(self, key, wornPick, room, hitW, mins, ex)
  local res = { key = key, rows = {}, total = sum, worn = wornSum, gain = sum - wornSum,
    pct = wornSum > 0 and (sum - wornSum) / wornSum * 100 or nil, sets = {}, changes = 0 }
  for _, sg in ipairs(SLOTS) do
    local sl, c = sg[1], pick[sg[1]]
    if c then
      local isWorn = wornPick[sl] and wornPick[sl].id == c.id or false
      -- (anneaux et bijoux : la même pièce portée dans l'autre emplacement de la paire compte comme portée)
      if not isWorn and (sg[2] == "finger" or sg[2] == "trinket") then
        for sl2, wc in pairs(wornPick) do if wc.id == c.id and (sl2 == 11 or sl2 == 12 or sl2 == 13 or sl2 == 14) then isWorn = true end end
      end
      if not isWorn then res.changes = res.changes + 1 end
      res.rows[#res.rows + 1] = { slot = sl, group = sg[2], id = c.id, link = c.link, worn = isWorn, score = c.s, locked = lockedSlot[sl] or nil }
    end
  end
  if room then res.hit = { gear = hit, base = base, cap = cap, rpp = rpp, over = math.max(0, hit - room) } end
  if ex then res.exp = { gear = expGot, base = ex.base, cap = ex.cap, rpp = ex.rpp, over = math.max(0, expGot - ex.room) } end
  for sid, n in pairs(sets or {}) do
    local v = self:SetBonusValue(sid, n, key)
    if n >= 2 and v > 0 then res.sets[#res.sets + 1] = { id = sid, n = n, value = v } end
  end
  -- Minimums demandés : ce que l'ensemble donne, ce que tu portes, atteint ou non (dans l'ordre de la liste)
  if mins then
    res.mins = {}
    for _, st in ipairs(ns.GEAR_MIN_STATS) do
      local need = mins[st[1]]
      if need then res.mins[#res.mins + 1] = { k = st[1], label = st[2], need = need, got = got[st[1]] or 0, worn = wornGot[st[1]] or 0, ok = (got[st[1]] or 0) >= need } end
    end
  end
  table.sort(res.sets, function(a, b) if a.value ~= b.value then return a.value > b.value end return a.id < b.id end)
  cache[key] = res
  return res
end
