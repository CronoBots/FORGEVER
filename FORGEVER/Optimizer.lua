local ADDON, ns = ...

local EPS = 0.05
local NUM_BAGS = NUM_BAG_SLOTS or 4

local function isRed(c)
  return c and ns.isNum(c.r) and c.r > 0.9 and c.g < 0.2 and c.b < 0.2
end

-- Texte rouge dans l'infobulle = objet inutilisable (niveau, armure, classe…).
-- Lire l'infobulle coûte cher : « utilisable » est gardé par lien jusqu'au prochain niveau ; « inutilisable » aussi,
-- jusqu'au prochain niveau, métier, sort ou recette appris (audit du 19/12/2026 : relu à chaque changement de sac).
-- En combat, l'infobulle peut écrire en rouge ce qui ne se fait pas à cet instant (ConfortSacsIcones.lua) : ce rouge-là
-- n'est pas gardé, et les sacs sont relus à la fin du combat (25/12/2026).
local unusable, redInCombat = {}, false
local redNow = {} -- (refus vus pendant ce combat : gardés jusqu'à sa fin seulement, pour ne pas relire l'infobulle à chaque butin)
function ns:CanUseBagItem(bag, slot, link)
  self._usable = self._usable or {}
  if link and self._usable[link] then return true end
  if link and (unusable[link] or redNow[link]) then return false end
  local ok = self:CanUseBagItemRaw(bag, slot)
  if link then
    if ok then self._usable[link] = true
    elseif InCombatLockdown and InCombatLockdown() then redInCombat = true; redNow[link] = true
    else unusable[link] = true end
  end
  return ok
end
do
  local f = CreateFrame("Frame")
  for _, e in ipairs({ "PLAYER_LEVEL_UP", "SKILL_LINES_CHANGED", "SPELLS_CHANGED", "NEW_RECIPE_LEARNED" }) do pcall(f.RegisterEvent, f, e) end
  pcall(f.RegisterEvent, f, "PLAYER_REGEN_ENABLED")
  f:SetScript("OnEvent", function(_, event)
    if event ~= "PLAYER_REGEN_ENABLED" then wipe(unusable) return end
    wipe(redNow)
    if not redInCombat then return end
    redInCombat = false
    if not ns.db then return end
    ns:InvalidateCaches("bags")
    if ns.ScheduleBagArrows then ns:ScheduleBagArrows() end
  end)
end

-- Données d'infobulle (C_TooltipInfo) sans ligne rouge ; true si le client ne les fournit pas
local function noRedLine(getter, ...)
  if not getter then return true end
  local ok, data = pcall(getter, ...)
  if ok and type(data) == "table" and data.lines then
    for _, line in ipairs(data.lines) do
      if isRed(line.leftColor) or isRed(line.rightColor) then return false end
    end
  end
  return true
end

function ns:CanUseBagItemRaw(bag, slot)
  return noRedLine(C_TooltipInfo and C_TooltipInfo.GetBagItem, bag, slot)
end

-- Objet d'un jet de dés de butin : même test, si le client fournit cette infobulle
function ns:CanUseRollItem(rollID)
  return noRedLine(C_TooltipInfo and C_TooltipInfo.GetLootRollItem, rollID)
end

-- Objets équipables des sacs (mis en cache jusqu'au prochain changement des sacs)
function ns:ScanBags()
  if self._bags then return self._bags end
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
           and self:CanUseBagItem(bag, s, link) then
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
  self._bags = items
  return items
end

local function eqItem(slot)
  local link = ns:EquippedLink(slot)
  if not ns.isStr(link) then return nil end
  return { link = link, loc = ns.GetEquipLoc(link), equipped = slot, itemID = ns.GetItemID(link), id = "e" .. slot, bound = true }
end

-- Calcule le meilleur set à partir de ce qui est porté + les sacs (key : pour une autre spé que la tienne)
function ns:ComputeBestSet(key)
  key = key or self:GetProfileKey()
  local res = { changes = {}, gain = 0, profileKey = key }
  local bags = self:ScanBags()

  local function sc(item, slot, replaced)
    if not item then return 0 end
    return self:ScoreItem(item.link, { slot = slot, replacedHit = self:HitOf(replaced and replaced.link), replacedExp = self:ExpOf(replaced and replaced.link), profileKey = key }) or 0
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
    if not self:IsLocked(slot) then
      local cur = eqItem(slot)
      local best, bestScore = nil, sc(cur, slot, cur)
      local curScore = bestScore
      for _, it in ipairs(bags) do
        local slots = ns.LOC_SLOTS[it.loc]
        if slots and #slots == 1 and slots[1] == slot then
          local s = sc(it, slot, cur) + self:SetDelta(it.link, { slot }, key) -- bonus d'ensemble gagnés ou perdus
          if s > bestScore + EPS then best, bestScore = it, s end
        end
      end
      if best then addChange(best, slot, bestScore, curScore, cur) end
    end
  end

  -- 2) Paires (anneaux, bijoux)
  local function twice(id)
    local d = id and ns.DBItem and ns.DBItem(id)
    return d and not d.unique or false
  end
  for _, pair in ipairs({ { 11, 12, "INVTYPE_FINGER" }, { 13, 14, "INVTYPE_TRINKET" } }) do
    -- un emplacement verrouillé garde son objet : seul l'autre est remplaçable (et l'objet verrouillé,
    -- souvent unique, n'est pas proposé une deuxième fois)
    local slots, cur, lockedID = {}, {}, nil
    for i = 1, 2 do
      local item = eqItem(pair[i])
      if self:IsLocked(pair[i]) then
        lockedID = item and item.itemID
      else
        slots[#slots + 1] = pair[i]
        cur[pair[i]] = item
      end
    end
    if #slots > 0 then
    local a, b = cur[slots[1]], slots[2] and cur[slots[2]]
    -- objet remplacé par un objet des sacs : le plus faible des deux (aucun si un emplacement est vide)
    local weakest
    if #slots == 1 then weakest = a
    elseif a and b then weakest = (sc(b, slots[2], b) < sc(a, slots[1], a)) and b or a end
    local pool = {}
    if a then pool[#pool + 1] = a end
    if b then pool[#pool + 1] = b end
    for _, it in ipairs(bags) do
      if it.loc == pair[3] and not (lockedID and it.itemID == lockedID and not twice(lockedID)) then pool[#pool + 1] = it end
    end
    for _, it in ipairs(pool) do it._s = sc(it, slots[1], it.equipped and it or weakest) end
    table.sort(pool, function(x, y) return x._s > y._s end)
    local chosen = {}
    for _, it in ipairs(pool) do
      local dup = false
      for _, c in ipairs(chosen) do
        -- (même objet, ou même famille « Unique - Équipé » : le jeu n'en laisse porter qu'un)
        -- (deux exemplaires d'un objet que la base sait non unique : les deux se portent)
        if c.itemID and (c.itemID == it.itemID and not twice(it.itemID) or ns.ItemClash(c.itemID, it.itemID)) then dup = true end
      end
      if not dup then chosen[#chosen + 1] = it end
      if #chosen == #slots then break end
    end
    -- On garde en place ce qui est déjà porté et choisi
    local keep = {}
    for _, c in ipairs(chosen) do if c.equipped then keep[c.equipped] = true end end
    local free = {}
    for _, s in ipairs(slots) do if not keep[s] then free[#free + 1] = s end end
    for _, c in ipairs(chosen) do
      if not c.equipped then
        local target = table.remove(free, 1)
        if target then
          local old = cur[target]
          local oldScore = old and sc(old, target, old) or 0
          if c._s > oldScore + EPS then addChange(c, target, c._s, oldScore, old) end
        end
      end
    end
    end
  end

  -- 3) Armes (rien si une main est verrouillée)
  if self:IsLocked(16) or self:IsLocked(17) then
    table.sort(res.changes, function(x, y) return x.target < y.target end)
    return res
  end
  local mh, oh = eqItem(16), eqItem(17)
  local hitMH, hitOH = self:HitOf(mh and mh.link), self:HitOf(oh and oh.link)

  -- Toucher : on part du toucher actuel sans les deux armes portées ; la main droite prend la place
  -- disponible sous le plafond, la main gauche ce qui reste (« before » = toucher de la main droite choisie)
  local expMH, expOH = self:ExpOf(mh and mh.link), self:ExpOf(oh and oh.link)
  -- (l'expertise suit la même règle : « beforeExp » = expertise de la main droite choisie)
  local function weaponScore(it, slot, before, beforeExp)
    return self:ScoreItem(it.link, { slot = slot, replacedHit = hitMH + hitOH - (before or 0),
      replacedExp = expMH + expOH - (beforeExp or 0), profileKey = key }) or 0
  end
  -- Score de la main droite seule, puis de la paire, calculés de la même façon pour l'actuel et les candidats
  local curM = mh and weaponScore(mh, 16) or 0
  local curScore = curM + (oh and weaponScore(oh, 17, hitMH, expMH) or 0)
  local mhList, ohList, twoList = {}, {}, {}
  -- Maniement de deux armes : même règle que la recherche en jeu (Items.lua)
  local canDW = self.CanDW and self:CanDW() or false
  for _, it in ipairs(bags) do
    if ns.TWOH_LOCS[it.loc] then twoList[#twoList + 1] = it end
    if ns.MH_LOCS[it.loc] then mhList[#mhList + 1] = it end
    if ns.OH_LOCS[it.loc] or (canDW and it.loc == "INVTYPE_WEAPON") then ohList[#ohList + 1] = it end
  end
  if mh and ns.MH_LOCS[mh.loc] then table.insert(mhList, 1, mh) end
  if oh then table.insert(ohList, 1, oh) end
  if mh and ns.TWOH_LOCS[mh.loc] then table.insert(twoList, 1, mh) end
  -- Style d'armes de la spé (Armes et Fureur deux mains : arme à deux mains ; Fureur : deux armes ; tanks : bouclier)
  local style = ns.PROFILES[key] and ns.PROFILES[key].weapons
  if style == "2h" then
    if #twoList > 0 then mhList, ohList = {}, {} end
  elseif style == "dw" or style == "shield" then
    twoList = {}
    local keepOH = {}
    for _, it in ipairs(ohList) do
      if (style == "dw" and (it.loc == "INVTYPE_WEAPON" or it.loc == "INVTYPE_WEAPONOFFHAND")) or (style == "shield" and it.loc == "INVTYPE_SHIELD") then keepOH[#keepOH + 1] = it end
    end
    ohList = keepOH
  end

  local bestTwo, bestTwoScore = nil, -1
  for _, it in ipairs(twoList) do
    local s = weaponScore(it, 16)
    if s > bestTwoScore then bestTwo, bestTwoScore = it, s end
  end

  local bestPair, bestPairScore = nil, -1
  for _, m in ipairs(mhList) do
    local ms = weaponScore(m, 16)
    local mHit, mExp = self:HitOf(m.link), self:ExpOf(m.link)
    if ms > bestPairScore then bestPair, bestPairScore = { m, nil }, ms end
    for _, o in ipairs(ohList) do
      if o.id ~= m.id then
        local total = ms + weaponScore(o, 17, mHit, mExp)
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
    local curO = curScore - curM
    -- main gauche gardée : sa part de toucher qui change est attribuée à la nouvelle main droite
    local mNew = mScore + ((o and o.equipped) and (bestPairScore - mScore - curO) or 0)
    if not m.equipped then addChange(m, 16, mNew, curM, mh) end
    if o and not o.equipped then addChange(o, 17, bestPairScore - mScore, curO, oh) end
  end

  table.sort(res.changes, function(x, y) return x.target < y.target end)
  return res
end

-- Objets des sacs déjà liés qui ne servent à aucune spé de la classe (moins bons que l'équipement porté)
function ns:JunkItems()
  local out = {}
  local keys = self:ClassProfileKeys()
  local protected = self:EquipmentSetItemIDs()
  for _, it in ipairs(self:ScanBags()) do
    -- Les bijoux ne sont jamais proposés : beaucoup ont un effet utile sans stats (vitesse de monture…).
    -- Les armes, boucliers et objets de main gauche non plus : jugés seuls, ils se comparent mal
    -- (bouclier contre l'arme à deux mains portée, dague meilleure en main gauche qu'en main droite…)
    local hand = ns.MH_LOCS[it.loc] or ns.OH_LOCS[it.loc] or ns.TWOH_LOCS[it.loc]
    if it.bound and it.loc ~= "INVTYPE_TRINKET" and not hand and not (it.itemID and (protected[it.itemID] or ns.KeptItem(it.itemID) or (ns.ItemInAnySet and ns.ItemInAnySet(it.itemID)))) then
      local useful = false
      for _, k in ipairs(keys) do
        local diff = self:UpgradeGain(it.link, k)
        if diff == nil or diff > -0.05 then useful = true; break end
      end
      if not useful then out[#out + 1] = it end
    end
  end
  return out
end

-- Stats que le jeu renvoie mais que l'addon ne connaît pas (objets absents de la base intégrée)
function ns:UnknownStats()
  local unknown = {}
  for slot = 1, 18 do
    local link = self:EquippedLink(slot)
    local i = link and ns.ItemInfo(link)
    if i and not i.db then
      local _, raw = self:GetItemStatTable(link)
      for k in pairs(raw or {}) do
        if not ns.STAT_KEYS[k] then unknown[k] = true end
      end
    end
  end
  local list = {}
  for k in pairs(unknown) do list[#list + 1] = k end
  table.sort(list)
  return list
end

local function fmtGain(diff, pct)
  return string.format("|cff00ff00+%.1f (+%.0f %%)|r", diff, pct)
end

function ns:BuildReport()
  local profile, key = self:GetProfile()
  local lines = {}
  local function add(l) lines[#lines + 1] = l end
  local res = self:ComputeBestSet()

  -- 1) Dans les sacs
  add("|cffffd100Dans tes sacs|r")
  if #res.changes == 0 then
    add("|cffaaaaaaRien de mieux dans tes sacs pour " .. profile.name .. ".|r")
  else
    add(string.format("%s, gain total |cff00ff00+%.1f|r :", ns.N(#res.changes, "amélioration", "améliorations"), res.gain))
    for _, c in ipairs(res.changes) do
      local pct = self:GainPct(c.newScore - c.oldScore, c.oldScore, key)
      local tag = c.bound and "" or "  |cffff8800(lié quand équipé : à mettre à la main)|r"
      add(string.format("  |cffffffff%s|r : %s  %s%s", ns.SLOT_NAMES[c.target] or c.target, c.link, fmtGain(c.newScore - c.oldScore, pct), tag))
    end
    if res.twoHandSwap then
      add("  |cffaaaaaaL'arme à deux mains retirera ta main gauche : garde une place libre dans tes sacs.|r")
    end
  end

  -- 2) À aller chercher en jeu
  add(" ")
  if ns.ITEMS_DB then
    local best = self:BestInGame(1, key) -- seul le premier sert (et le cache de BestInGame est partagé avec n = 1)
    local count = 0
    add("|cffffd100À aller chercher en jeu|r |cffaaaaaa(objets disponibles maintenant à ton niveau, ta classe et ta faction)|r")
    for _, slotRes in ipairs(best) do
      local x = slotRes.list[1]
      if x then
        count = count + 1
        local name = ns.SLOT_NAMES[slotRes.group.slots[1]] or slotRes.group.key
        if slotRes.group.key == "finger" then name = "Anneau" elseif slotRes.group.key == "trinket" then name = "Bijou" end
        add(string.format("  |cffffffff%s|r : %s  %s", name, self:ItemLinkOrName(x.d.id), fmtGain(x.gain, x.pct)))
        add("      |cffaaaaaa" .. self:SourceText(x.d) .. "|r")
      end
    end
    if count == 0 then
      add("|cff00ff00Tu portes déjà le meilleur objet disponible en jeu à chaque emplacement pour " .. profile.name .. ".|r")
    end
  end

  -- Banque (dernière visite)
  local bank = self:BankUpgrades()
  if #bank > 0 then
    add(" ")
    add("|cffffd100Dans ta banque|r |cffaaaaaa(vue à ta dernière visite)|r")
    for i = 1, math.min(5, #bank) do
      local x = bank[i]
      add(string.format("  %s  %s |cffaaaaaavs %s|r", x.link, fmtGain(x.gain, x.pct), x.where or ""))
    end
  end

  -- Dans la zone actuelle
  if ns.ITEMS_DB then
    local zl, zone = self:ZoneUpgrades(5)
    if #zl > 0 then
      add(" ")
      add("|cffffd100À obtenir ici|r |cffaaaaaa(" .. zone .. ")|r")
      for _, x in ipairs(zl) do
        add(string.format("  %s  %s |cffaaaaaa— %s|r", self:ItemLinkOrName(x.d.id), fmtGain(x.gain, x.pct), self:SourceText(x.d)))
      end
    end
  end

  -- Emplacements verrouillés
  local locked = {}
  for slot in pairs(self:Locked()) do locked[#locked + 1] = ns.SLOT_NAMES[slot] or tostring(slot) end
  if #locked > 0 then
    table.sort(locked)
    add(" ")
    add("|cffaaaaaaVerrouillés (ignorés) : " .. table.concat(locked, ", ") .. "|r")
  end

  -- 3) Enchantements manquants
  local miss = self:MissingEnchants()
  if #miss > 0 then
    local names = {}
    local e = self:Equipped()
    for _, s in ipairs(miss) do
      local ok, w = pcall(ns.EnchantSlotWord, ns, s, e.links[s])
      names[#names + 1] = ns.SLOT_NAMES[s] .. ((ok and w) and (" (" .. w:gsub(" ni ", " ou ") .. ")") or "")
    end
    add(" ")
    add("|cffffd100Rien d'appliqué|r : " .. table.concat(names, ", "))
  end

  -- 4) Objets inutiles dans les sacs
  local junk = self:JunkItems()
  if #junk > 0 then
    add(" ")
    add("|cffffd100Inutiles pour toutes tes spés|r |cffaaaaaa(liés, moins bons que ton équipement : à vendre ou à désenchanter)|r")
    for _, it in ipairs(junk) do add("  " .. it.link) end
  end

  -- 5) Diagnostic
  local unknown = self:UnknownStats()
  if #unknown > 0 then
    add(" ")
    add("|cffff8800Stats non reconnues sur ton équipement|r (comptées 0) : " .. table.concat(unknown, ", ") ..
      ". Signale-les pour qu'elles soient ajoutées.")
  end
  return table.concat(lines, "\n"), res
end

-- Équipe les améliorations liées (les objets « lié quand équipé » sont ignorés).
-- quiet : équipement automatique, sans clic du joueur. Rien n'est tenté tant qu'il tient quelque chose à la souris, qu'un
-- sort attend une cible (prendre l'objet lancerait le sort dessus) ou que l'objet est bloqué par le serveur : nouvel essai
-- une seconde plus tard, dix fois au plus (tries).
local EQUIP_STEP, EQUIP_TRIES, POPUP_WAITS = 0.4, 10, 150
local function spellWaiting() return SpellIsTargeting and SpellIsTargeting() and true or false end
local function cursorBusy() return (GetCursorInfo and GetCursorInfo() ~= nil) or (CursorHasItem and CursorHasItem()) or false end
-- Cet objet est-il encore accroché au curseur ?
local function onCursor(link)
  if not GetCursorInfo then return CursorHasItem and CursorHasItem() or false end
  local kind, id = GetCursorInfo()
  return kind == "item" and id == ns.GetItemID(link)
end
-- Objet de donjon lié mais encore échangeable : le jeu demande une confirmation, et garde l'objet au curseur jusqu'à la
-- réponse (vider le curseur fermerait la question : Blizzard_Game/Camelot/EventImplementation.lua, HandleCursorChanged)
local function confirmOpen()
  return StaticPopup_Visible and (StaticPopup_Visible("EQUIP_BIND_TRADEABLE") or StaticPopup_Visible("EQUIP_BIND")) and true or false
end
-- Pose les objets de la file un par un. c : { link, target, bag, bagSlot } ou { link, target, from } (déjà porté ailleurs).
-- o.quiet : sans clic du joueur ; o.done(n, why) : fin, why = « combat » ou « busy » (souris ou objet occupés, quiet seulement)
-- Une seule file à la fois : un clic arrête celle qui tourne (o.done n'est alors pas appelé), une pose sans clic attend.
-- Au clic, un emplacement que le serveur n'a pas encore rendu est attendu (LOCK_WAITS essais), au lieu de sauter la pièce.
local LOCK_WAITS, LOCK_STEP = 20, 0.1
local run, runAt = 0, nil -- file en cours, et l'heure de sa dernière étape
local ask = 0
-- Nouveau clic : la file en cours s'arrête, et `again` est rappelée une fois la dernière pièce rendue par le serveur (sinon
-- ce qui est porté serait lu trop tôt). Renvoie false s'il n'y avait rien à arrêter.
function ns:_EquipStop(again)
  ask = ask + 1
  if not runAt or GetTime() - runAt >= 3 then return false end
  run, runAt = run + 1, nil
  local mine = ask
  C_Timer.After(0.5, function() if mine == ask then ns:InvalidateCaches("equip"); ns:InvalidateCaches("bags"); again() end end)
  return true
end
local function slotLocked(slot) return slot and IsInventoryItemLocked and IsInventoryItemLocked(slot) and true or false end
function ns:_EquipQueue(queue, o)
  if o.quiet and runAt and GetTime() - runAt < 3 then return o.done(0, "busy") end
  run = run + 1
  local mine = run
  local i, done, waits, locks, held = 0, 0, 0, 0, nil -- held : objet pris à l'étape d'avant
  local pause = o.step or EQUIP_STEP
  local finish = o.done
  o.done = function(...) if mine == run then runAt = nil end return finish(...) end
  local function step()
    if mine ~= run then
      if held and onCursor(held) and not confirmOpen() then ClearCursor() end
      return
    end
    runAt = GetTime()
    -- Compté seulement s'il a quitté le curseur : sinon, confirmation en attente ou refusé par le jeu
    if held and onCursor(held) then
      if confirmOpen() then
        waits = waits + 1
        if waits > POPUP_WAITS then return o.done(done) end
        C_Timer.After(EQUIP_STEP, step)
        return
      end
      ClearCursor()
    elseif held then done = done + 1 end
    held = nil
    local function wait()
      locks = locks + 1
      if o.quiet or locks > LOCK_WAITS then return false end
      C_Timer.After(LOCK_STEP, step)
      return true
    end
    local c = queue[i + 1]
    if not c then
      -- (la dernière pièce est posée quand le serveur a répondu : ce qui est porté peut alors être relu)
      if queue[i] and slotLocked(queue[i].target) and wait() then return end
      return o.done(done)
    end
    if InCombatLockdown() then return o.done(done, "combat") end
    local link, isLocked
    if c.from then link = GetInventoryItemLink("player", c.from); isLocked = slotLocked(c.from)
    else local info = C_Container.GetContainerItemInfo(c.bag, c.bagSlot); link, isLocked = info and info.hyperlink, info and info.isLocked end
    if ns.isStr(link) and link == c.link then
      local busy = spellWaiting() or isLocked or slotLocked(c.target) or (o.quiet and cursorBusy())
      if busy and o.quiet then return o.done(done, "busy") end
      if busy and wait() then return end
      if not busy then
        ClearCursor()
        if c.from then PickupInventoryItem(c.from) else C_Container.PickupContainerItem(c.bag, c.bagSlot) end
        EquipCursorItem(c.target)
        held = c.link
      end
    end
    i, locks = i + 1, 0
    C_Timer.After(pause, step)
  end
  step()
end

local equipPass = 0
-- key : spé visée (la tienne si absente)
-- only : { [lien] = vrai }, équipement automatique : seulement ces objets (le butin ramassé), retirés de la table une fois
-- traités ; une carotte de monture ou une pièce de résistance mise exprès reste en place (25/12/2026)
local HANDS = { [16] = true, [17] = true }
function ns:EquipBest(quiet, tries, key, only)
  equipPass = equipPass + 1
  local pass = equipPass
  if InCombatLockdown() then if not quiet then ns.Notice("Impossible en combat.") end return end
  if not quiet and self:_EquipStop(function() ns:EquipBest(false, tries, key) end) then return end
  local res = self:ComputeBestSet(key)
  local queue, skipped = {}, 0
  local mine, hands = {}, false
  for l in pairs(only or mine) do mine[l] = true end
  -- (une arme ramassée va avec l'autre main choisie pour elle : les deux, ou aucune)
  for _, c in ipairs(res.changes) do if mine[c.link] and HANDS[c.target] then hands = true end end
  for _, c in ipairs(res.changes) do
    if only and not mine[c.link] and not (hands and HANDS[c.target]) then -- (pas ramassé : laissé là)
    elseif c.bound then queue[#queue + 1] = c else skipped = skipped + 1 end
  end
  local function treated() if only then for l in pairs(mine) do only[l] = nil end end end
  if #queue == 0 then
    treated()
    if quiet then return end
    if skipped > 0 then
      ns.Notice(ns.N(skipped, "objet lié quand équipé : équipe-le toi-même pour confirmer.", "objets liés quand équipés : équipe-les toi-même pour confirmer."))
    else
      ns.Notice("Tu portes déjà le meilleur set.")
    end
    return
  end
  self:_EquipQueue(queue, { quiet = quiet, done = function(done, why)
    local say = not quiet or ns:ConfortOn("autoEquipSay") -- (quiet : mises toutes seules)
    if why == "combat" then if say then ns.Notice("Combat : équipement interrompu.") end return end
    if say and (not quiet or done > 0) then
      ns.Notice(ns.N(done, "objet équipé", "objets équipés") .. "."
        .. (skipped > 0 and (" " .. ns.N(skipped, "objet lié quand équipé : équipe-le toi-même pour confirmer", "objets liés quand équipés : équipe-les toi-même pour confirmer") .. ".") or ""))
      ns:InvalidateCaches("equip"); ns:InvalidateCaches("bags")
      if ns.RefreshUI then ns:RefreshUI() end
    end
    if why ~= "busy" then treated() end
    -- Tout est recalculé au nouvel essai (l'objet a pu bouger) ; un butin arrivé entre-temps relance déjà sa passe
    if why == "busy" and (tries or 0) < EQUIP_TRIES then
      C_Timer.After(1, function()
        if pass == equipPass and ns:Opt("autoEquip") then ns:EquipBest(true, (tries or 0) + 1, key, only) end
      end)
    end
  end })
end
