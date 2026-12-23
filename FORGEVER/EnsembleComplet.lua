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
local KEEP, KEEP_SET, PASSES = 8, 4, 8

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
local function candidates(self, key, slot, group, style, idx)
  local locked = self:IsLocked(slot)
  local out, seen = {}, {}
  local function add(link, id, loc)
    if seen[id] then return end
    local s = self:ScoreItem(link, { slot = slot, profileKey = key, intrinsic = true })
    if not isNum(s) then return end
    seen[id] = true
    out[#out + 1] = { id = id, link = link, s = s, hit = self:HitOf(link), set = ns.ITEM_SET and ns.ITEM_SET[id] or nil,
      two = ns.TWOH_LOCS[loc or ""] and true or nil, loc = loc }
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
  local keep, nSet = {}, 0
  for i, c in ipairs(out) do
    if i <= KEEP then keep[#keep + 1] = c
    elseif c.set and nSet < KEEP_SET and c.s > 0 then keep[#keep + 1] = c; nSet = nSet + 1 end
  end
  -- (ta pièce reste un choix possible, même hors de la liste suivie : l'ensemble calculé ne fait jamais moins bien)
  if worn and wornId and not seen[wornId] and not (slot == 16 and not mhOk(style, ns.GetEquipLoc(worn) or ""))
      and not (slot == 17 and not ohOk(self, style, ns.GetEquipLoc(worn) or "")) then
    local n = #out
    add(worn, wornId, ns.GetEquipLoc(worn))
    if #out > n then keep[#keep + 1] = out[#out] end
  end
  return keep, false
end

-- Total d'un choix { [emplacement] = candidat } : notes, moins le toucher au-delà du plafond, plus les bonus d'ensemble
local function total(self, key, pick, hitRoom, hitW)
  local s, hit, sets, ids = 0, 0, nil, nil
  for _, c in pairs(pick) do
    s = s + c.s; hit = hit + c.hit
    if c.set then
      sets = sets or {}; ids = ids or {}
      if not ids[c.id] then ids[c.id] = true; sets[c.set] = (sets[c.set] or 0) + 1 end
    end
  end
  if hitRoom and hit > hitRoom then s = s - (hit - hitRoom) * hitW end
  if sets then for sid, n in pairs(sets) do s = s + self:SetBonusValue(sid, n, key) end end
  return s, hit, sets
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

  local cands, lockedSlot = {}, {}
  for _, sg in ipairs(SLOTS) do
    cands[sg[1]], lockedSlot[sg[1]] = candidates(self, key, sg[1], groups[sg[2]], style, idx)
  end
  -- Un choix est permis si l'objet n'est pas déjà pris ailleurs, et si les armes vont ensemble
  local pick = {}
  local function taken(id, except)
    for sl, c in pairs(pick) do if sl ~= except and c.id == id then return true end end
    return false
  end
  local function value() return (total(self, key, pick, room, hitW)) end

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
  local sum, hit, sets = total(self, key, pick, room, hitW)
  local wornPick = {}
  for _, sg in ipairs(SLOTS) do
    local sl = sg[1]
    local l = e.links[sl]
    local id = l and ns.GetItemID(l)
    if l and id then
      local s = self:ScoreItem(l, { slot = sl, profileKey = key, intrinsic = true })
      if isNum(s) then wornPick[sl] = { id = id, s = s, hit = self:HitOf(l), set = ns.ITEM_SET and ns.ITEM_SET[id] or nil } end
    end
  end
  local wornSum = total(self, key, wornPick, room, hitW)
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
  for sid, n in pairs(sets or {}) do
    local v = self:SetBonusValue(sid, n, key)
    if n >= 2 and v > 0 then res.sets[#res.sets + 1] = { id = sid, n = n, value = v } end
  end
  table.sort(res.sets, function(a, b) if a.value ~= b.value then return a.value > b.value end return a.id < b.id end)
  cache[key] = res
  return res
end
