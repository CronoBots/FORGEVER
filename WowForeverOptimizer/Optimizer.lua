local ADDON, ns = ...

local EPS = 0.05
local NUM_BAGS = NUM_BAG_SLOTS or 4

local function isRed(c)
  return c and ns.isNum(c.r) and c.r > 0.9 and c.g < 0.2 and c.b < 0.2
end

-- Texte rouge dans l'infobulle = objet inutilisable (niveau, armure, classe…)
function ns:CanUseBagItem(bag, slot)
  if C_TooltipInfo and C_TooltipInfo.GetBagItem then
    local ok, data = pcall(C_TooltipInfo.GetBagItem, bag, slot)
    if ok and type(data) == "table" and data.lines then
      for _, line in ipairs(data.lines) do
        if isRed(line.leftColor) or isRed(line.rightColor) then return false end
      end
    end
  end
  return true
end

function ns:ScanBags()
  local items = {}
  if not C_Container then return items end
  for bag = 0, NUM_BAGS do
    local n = C_Container.GetContainerNumSlots(bag) or 0
    for s = 1, n do
      local info = C_Container.GetContainerItemInfo(bag, s)
      local link = info and info.hyperlink
      if ns.isStr(link) then
        local loc = ns.GetEquipLoc(link)
        if loc and (ns.LOC_SLOTS[loc] or ns.MH_LOCS[loc] or ns.OH_LOCS[loc] or ns.TWOH_LOCS[loc])
           and self:CanUseBagItem(bag, s) then
          items[#items + 1] = {
            link = link, loc = loc, bag = bag, bagSlot = s,
            bound = info.isBound and true or false,
            itemID = ns.GetItemID(link),
            id = "b" .. bag .. ":" .. s,
          }
        end
      end
    end
  end
  return items
end

local function eqItem(slot)
  local link = GetInventoryItemLink("player", slot)
  if not ns.isStr(link) then return nil end
  return { link = link, loc = ns.GetEquipLoc(link), equipped = slot, itemID = ns.GetItemID(link), id = "e" .. slot, bound = true }
end

-- Calcule le meilleur set à partir de ce qui est porté + les sacs
function ns:ComputeBestSet()
  local key = self:GetProfileKey()
  local res = { changes = {}, gain = 0, profileKey = key }
  local bags = self:ScanBags()

  local function sc(item, slot, replaced)
    if not item then return 0 end
    return self:ScoreItem(item.link, { slot = slot, replacedHit = self:HitOf(replaced and replaced.link), profileKey = key }) or 0
  end
  local function addChange(item, target, newScore, oldScore, oldItem)
    res.changes[#res.changes + 1] = {
      link = item.link, bag = item.bag, bagSlot = item.bagSlot, target = target,
      bound = item.bound, newScore = newScore, oldScore = oldScore, oldLink = oldItem and oldItem.link,
    }
    res.gain = res.gain + (newScore - oldScore)
  end

  -- 1) Emplacements simples
  local single = { 1, 2, 3, 5, 6, 7, 8, 9, 10, 15, 18 }
  for _, slot in ipairs(single) do
    local cur = eqItem(slot)
    local best, bestScore = nil, sc(cur, slot, cur)
    local curScore = bestScore
    for _, it in ipairs(bags) do
      local slots = ns.LOC_SLOTS[it.loc]
      if slots and #slots == 1 and slots[1] == slot then
        local s = sc(it, slot, cur) + self:SetDelta(it.link, { slot }) -- bonus d'ensemble gagnés ou perdus
        if s > bestScore + EPS then best, bestScore = it, s end
      end
    end
    if best then addChange(best, slot, bestScore, curScore, cur) end
  end

  -- 2) Paires (anneaux, bijoux)
  for _, pair in ipairs({ { 11, 12, "INVTYPE_FINGER" }, { 13, 14, "INVTYPE_TRINKET" } }) do
    local a, b = eqItem(pair[1]), eqItem(pair[2])
    local weakest = a
    if a and b and sc(b, pair[2], b) < sc(a, pair[1], a) then weakest = b end
    if not a or not b then weakest = nil end
    local pool = {}
    if a then pool[#pool + 1] = a end
    if b then pool[#pool + 1] = b end
    for _, it in ipairs(bags) do
      if it.loc == pair[3] then pool[#pool + 1] = it end
    end
    for _, it in ipairs(pool) do it._s = sc(it, pair[1], it.equipped and it or weakest) end
    table.sort(pool, function(x, y) return x._s > y._s end)
    local chosen = {}
    for _, it in ipairs(pool) do
      local dup = false
      for _, c in ipairs(chosen) do
        if c.itemID and c.itemID == it.itemID then dup = true end
      end
      if not dup then chosen[#chosen + 1] = it end
      if #chosen == 2 then break end
    end
    -- On garde en place ce qui est déjà porté et choisi
    local keep = {}
    for _, c in ipairs(chosen) do if c.equipped then keep[c.equipped] = true end end
    local free = {}
    for _, s in ipairs({ pair[1], pair[2] }) do if not keep[s] then free[#free + 1] = s end end
    for _, c in ipairs(chosen) do
      if not c.equipped then
        local target = table.remove(free, 1)
        if target then
          local old = (target == pair[1]) and a or b
          local oldScore = old and sc(old, target, old) or 0
          if c._s > oldScore + EPS then addChange(c, target, c._s, oldScore, old) end
        end
      end
    end
  end

  -- 3) Armes
  local mh, oh = eqItem(16), eqItem(17)
  local curScore = sc(mh, 16, mh) + sc(oh, 17, oh)
  local mhList, ohList, twoList = {}, {}, {}
  local canDW = CanDualWield and CanDualWield() or false
  for _, it in ipairs(bags) do
    if ns.TWOH_LOCS[it.loc] then twoList[#twoList + 1] = it end
    if ns.MH_LOCS[it.loc] then mhList[#mhList + 1] = it end
    if ns.OH_LOCS[it.loc] or (canDW and it.loc == "INVTYPE_WEAPON") then ohList[#ohList + 1] = it end
  end
  if mh and ns.MH_LOCS[mh.loc] then table.insert(mhList, 1, mh) end
  if oh then table.insert(ohList, 1, oh) end
  if mh and ns.TWOH_LOCS[mh.loc] then table.insert(twoList, 1, mh) end

  local function weaponScore(it, slot)
    -- toucher remplacé = celui de l'ensemble des armes actuelles
    local hit = self:HitOf(mh and mh.link) + self:HitOf(oh and oh.link)
    return self:ScoreItem(it.link, { slot = slot, replacedHit = hit, profileKey = key }) or 0
  end

  local bestTwo, bestTwoScore = nil, -1
  for _, it in ipairs(twoList) do
    local s = weaponScore(it, 16)
    if s > bestTwoScore then bestTwo, bestTwoScore = it, s end
  end

  local bestPair, bestPairScore = nil, -1
  for _, m in ipairs(mhList) do
    local ms = weaponScore(m, 16)
    if ms > bestPairScore then bestPair, bestPairScore = { m, nil }, ms end
    for _, o in ipairs(ohList) do
      if o.id ~= m.id then
        local total = ms + weaponScore(o, 17)
        if total > bestPairScore then bestPair, bestPairScore = { m, o }, total end
      end
    end
  end

  if bestTwo and bestTwoScore >= bestPairScore and bestTwoScore > curScore + EPS then
    if not bestTwo.equipped then
      addChange(bestTwo, 16, bestTwoScore, curScore, mh)
      res.twoHandSwap = oh ~= nil
    end
  elseif bestPair and bestPairScore > curScore + EPS then
    local m, o = bestPair[1], bestPair[2]
    local mScore = weaponScore(m, 16)
    if not m.equipped then addChange(m, 16, mScore, sc(mh, 16, mh), mh) end
    if o and not o.equipped then addChange(o, 17, bestPairScore - mScore, sc(oh, 17, oh), oh) end
  end

  table.sort(res.changes, function(x, y) return x.target < y.target end)
  return res
end

function ns:BuildReport()
  local profile, key = self:GetProfile()
  local lines = {}
  local res = self:ComputeBestSet()

  if #res.changes == 0 then
    lines[#lines + 1] = "|cff00ff00Rien de mieux dans tes sacs : tu portes déjà le meilleur set pour " .. profile.name .. ".|r"
  else
    lines[#lines + 1] = string.format("|cffffd100%d amélioration(s) trouvée(s), gain total : +%.1f|r", #res.changes, res.gain)
    lines[#lines + 1] = " "
    for _, c in ipairs(res.changes) do
      local pct = c.oldScore > 0 and ((c.newScore - c.oldScore) / c.oldScore * 100) or 100
      local tag = c.bound and "" or "  |cffff8800(lié quand équipé : à mettre à la main)|r"
      lines[#lines + 1] = string.format("|cffffffff%s|r : %s  |cff00ff00+%.1f (+%.0f %%)|r%s",
        ns.SLOT_NAMES[c.target] or c.target, c.link, c.newScore - c.oldScore, pct, tag)
      if c.oldLink then
        lines[#lines + 1] = "      remplace " .. c.oldLink
      end
    end
    if res.twoHandSwap then
      lines[#lines + 1] = " "
      lines[#lines + 1] = "|cffaaaaaaL'arme à deux mains retirera ta main gauche : garde une place libre dans tes sacs.|r"
    end
  end
  return table.concat(lines, "\n"), res
end

-- Équipe les améliorations liées (les objets « lié quand équipé » sont ignorés)
function ns:EquipBest()
  if InCombatLockdown() then ns.Print("Impossible en combat.") return end
  local res = self:ComputeBestSet()
  local queue, skipped = {}, 0
  for _, c in ipairs(res.changes) do
    if c.bound then queue[#queue + 1] = c else skipped = skipped + 1 end
  end
  if #queue == 0 then
    if skipped > 0 then
      ns.Print(skipped .. " amélioration(s) « lié quand équipé » : équipe-les toi-même pour confirmer la liaison.")
    else
      ns.Print("Tu portes déjà le meilleur set.")
    end
    return
  end

  local i, done = 0, 0
  local function step()
    i = i + 1
    local c = queue[i]
    if not c then
      ns.Print(string.format("%d objet(s) équipé(s).%s", done,
        skipped > 0 and (" " .. skipped .. " objet(s) « lié quand équipé » à mettre à la main.") or ""))
      ns:InvalidateCaches()
      if ns.RefreshUI then ns:RefreshUI() end
      return
    end
    if InCombatLockdown() then ns.Print("Combat : équipement interrompu.") return end
    local info = C_Container.GetContainerItemInfo(c.bag, c.bagSlot)
    if info and info.hyperlink == c.link then
      ClearCursor()
      C_Container.PickupContainerItem(c.bag, c.bagSlot)
      EquipCursorItem(c.target)
      done = done + 1
    end
    C_Timer.After(0.4, step)
  end
  step()
end
