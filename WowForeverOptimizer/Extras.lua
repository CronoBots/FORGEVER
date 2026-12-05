local ADDON, ns = ...

-- Fonctions inspirées des addons d'équipement de Forever : verrouillage d'emplacements, banque,
-- améliorations de la zone, conseil aux jets de dés, poids Pawn, sets du gestionnaire d'équipement.

local SLOT_ALIASES = {
  tete = 1, ["tête"] = 1, cou = 2, epaules = 3, ["épaules"] = 3, dos = 15, cape = 15, torse = 5, poignets = 9,
  mains = 10, taille = 6, ceinture = 6, jambes = 7, pieds = 8, doigt1 = 11, doigt2 = 12, anneau1 = 11, anneau2 = 12,
  bijou1 = 13, bijou2 = 14, md = 16, ["main droite"] = 16, mg = 17, ["main gauche"] = 17, distance = 18, relique = 18,
}
ns.SLOT_ALIASES = SLOT_ALIASES

---------------------------------------------------------------------------
-- Emplacements verrouillés : l'addon ne propose ni n'équipe rien dessus
---------------------------------------------------------------------------
function ns:Locked()
  self.db.locked = self.db.locked or {}
  local t = self.db.locked[self.charKey]
  if not t then t = {}; self.db.locked[self.charKey] = t end
  return t
end

function ns:IsLocked(slot) return self:Locked()[slot] == true end

function ns:ToggleLock(slot)
  local t = self:Locked()
  t[slot] = not t[slot] or nil
  ns.Print((ns.SLOT_NAMES[slot] or slot) .. (t[slot] and " : verrouillé (l'addon n'y touchera plus)" or " : déverrouillé"))
  self:InvalidateCaches("equip")
  if self.UpdateCharacterSheet then self:UpdateCharacterSheet() end
  if self.RefreshUI then self:RefreshUI() end
end

---------------------------------------------------------------------------
-- Banque : mémorisée à chaque visite (elle n'est lisible qu'ouverte)
---------------------------------------------------------------------------
function ns:ScanBank()
  if not C_Container then return end
  local links = {}
  local bags = { BANK_CONTAINER or -1 }
  local first = (NUM_BAG_SLOTS or 4) + 1
  for b = first, first + (NUM_BANKBAGSLOTS or 7) - 1 do bags[#bags + 1] = b end
  for _, bag in ipairs(bags) do
    local n = C_Container.GetContainerNumSlots(bag) or 0
    for s = 1, n do
      local info = C_Container.GetContainerItemInfo(bag, s)
      local link = info and info.hyperlink
      if ns.isStr(link) and ns.GetEquipLoc(link) then links[#links + 1] = link end
    end
  end
  self.db.bank = self.db.bank or {}
  self.db.bank[self.charKey] = links
  self:InvalidateCaches("bags")
end

function ns:BankUpgrades()
  local out = {}
  for _, link in ipairs((self.db.bank or {})[self.charKey] or {}) do
    local i = ns.ItemInfo(link)
    if not (i and i.db and not self:CanWear(i.db)) then
      local diff, pct, where = self:UpgradeGain(link)
      if diff and diff > 0.05 then out[#out + 1] = { link = link, gain = diff, pct = pct, where = where } end
    end
  end
  table.sort(out, function(a, b) return a.gain > b.gain end)
  return out
end

---------------------------------------------------------------------------
-- Améliorations obtenables dans la zone actuelle (donjon compris)
---------------------------------------------------------------------------
function ns:ZoneUpgrades(max)
  local zone = (GetRealZoneText and GetRealZoneText()) or (GetZoneText and GetZoneText()) or ""
  if zone == "" then return {}, zone end
  local out, names = {}, {}
  local idx = self:WearableIndex()
  for _, list in pairs(idx.byLoc) do
    for _, d in ipairs(list) do
      local zid = tonumber((d.src or ""):match("^[dqv]:(%d+)") or "")
      if zid then
        local n = names[zid]
        if n == nil then
          n = false
          if C_Map and C_Map.GetAreaInfo then
            local ok, v = pcall(C_Map.GetAreaInfo, zid)
            if ok and ns.isStr(v) then n = v end
          end
          names[zid] = n
        end
        if n == zone then
          local diff, pct, where = self:UpgradeGain("wfo:" .. d.id)
          if diff and diff > 0.05 then out[#out + 1] = { d = d, gain = diff, pct = pct, where = where } end
        end
      end
    end
  end
  table.sort(out, function(a, b) return a.gain > b.gain end)
  while #out > (max or 8) do table.remove(out) end
  return out, zone
end

---------------------------------------------------------------------------
-- Jets de dés de butin de groupe : conseil (l'addon ne lance jamais les dés à ta place)
---------------------------------------------------------------------------
function ns:AdviseRoll(rollID)
  if not self:Opt("rollAdvice") or not GetLootRollItemLink then return end
  local link = GetLootRollItemLink(rollID)
  if not ns.isStr(link) or not ns.GetEquipLoc(link) then return end
  local i = ns.ItemInfo(link)
  if i and i.db and not self:CanWear(i.db) then
    ns.Print("Jet : " .. link .. " — |cffaaaaaatu ne peux pas le porter.|r")
    return
  end
  local diff, pct = self:UpgradeGain(link)
  local mine = diff and diff > 0.05
  local others = {}
  for _, k in ipairs(self:ClassProfileKeys()) do
    if k ~= self:GetProfileKey() then
      local d2 = self:UpgradeGain(link, k)
      if d2 and d2 > 0.05 then others[#others + 1] = (ns.PROFILES[k].name:match("–%s*(.+)$")) or k end
    end
  end
  if mine then
    ns.Print(string.format("Jet : %s — |cff00ff00amélioration +%.1f (+%.0f %%)|r : Besoin conseillé.", link, diff, pct))
  elseif #others > 0 then
    ns.Print("Jet : " .. link .. " — pas mieux pour ta spé actuelle, mieux en " .. table.concat(others, ", ") .. ".")
  else
    ns.Print("Jet : " .. link .. " — |cffaaaaaapas une amélioration.|r")
  end
end

---------------------------------------------------------------------------
-- Poids au format Pawn :  ( Pawn: v1: "Nom": Strength=1, Agility=0.5, … )
---------------------------------------------------------------------------
local PAWN = {
  Strength = "STR", Agility = "AGI", Stamina = "STA", Intellect = "INT", Spirit = "SPI", Ap = "AP", Rap = "RAP",
  FeralAp = "FAP", SpellPower = "SP", SpellDamage = "SPDMG", Healing = "HEAL", HitRating = "HIT", CritRating = "CRIT",
  HasteRating = "HASTE", ExpertiseRating = "EXP", DefenseRating = "DEF", DodgeRating = "DODGE", ParryRating = "PARRY",
  BlockRating = "BLOCK", BlockValue = "BLOCKVAL", Mp5 = "MP5", Armor = "ARMOR", Dps = "DPS",
}
local PAWN_REV = {}
for k, v in pairs(PAWN) do PAWN_REV[v] = k end

function ns:IsPawnString(text) return tostring(text):find("Pawn:%s*v1") ~= nil end

function ns:ParsePawn(text)
  local t, count = {}, 0
  local body = tostring(text):match('Pawn:%s*v1:%s*"[^"]*":%s*(.-)%s*%)?%s*$') or ""
  for name, val in body:gmatch("([%a]+)%s*=%s*(-?[%d%.]+)") do
    local key = PAWN[name]
    if key then t[key] = tonumber(val); count = count + 1 end
  end
  return t, count
end

-- Export : poids de la spé en points (le toucher, la critique… sont convertis du % au point de score)
function ns:PawnString(key)
  key = key or self:GetProfileKey()
  local w = self:GetWeights(key)
  local parts = {}
  for _, stat in ipairs(ns.STAT_ORDER) do
    local v = w[stat]
    if v and v ~= 0 and PAWN_REV[stat] then
      if ns.PERCENT_STATS[stat] then v = v / self:RatingPerPercent(stat) end
      parts[#parts + 1] = string.format("%s=%.3f", PAWN_REV[stat], v)
    end
  end
  return string.format('( Pawn: v1: "WFO %s": %s )', ns.PROFILES[key].name, table.concat(parts, ", "))
end

---------------------------------------------------------------------------
-- Gestionnaire d'équipement du jeu
---------------------------------------------------------------------------
function ns:SaveEquipmentSet()
  local ES = C_EquipmentSet
  if not ES or not ES.CreateEquipmentSet then ns.Print("Le gestionnaire d'équipement n'est pas disponible sur ce client.") return end
  local profile = self:GetProfile()
  local name = "WFO " .. ((profile.name:match("–%s*(.+)$")) or profile.name):sub(1, 12)
  local id = ES.GetEquipmentSetID and ES.GetEquipmentSetID(name)
  local ok
  if id then ok = pcall(ES.SaveEquipmentSet, id) else ok = pcall(ES.CreateEquipmentSet, name, "INV_Misc_Gear_01") end
  ns.Print(ok and ("Équipement actuel enregistré dans le gestionnaire : « " .. name .. " ».") or "Impossible d'enregistrer le set.")
end

-- Objets protégés : présents dans un set du gestionnaire d'équipement
function ns:EquipmentSetItemIDs()
  local ids = {}
  local ES = C_EquipmentSet
  if ES and ES.GetEquipmentSetIDs and ES.GetItemIDs then
    local ok, list = pcall(ES.GetEquipmentSetIDs)
    for _, sid in ipairs(ok and list or {}) do
      local ok2, items = pcall(ES.GetItemIDs, sid)
      for _, iid in pairs(ok2 and items or {}) do if ns.isNum(iid) and iid > 0 then ids[iid] = true end end
    end
  end
  return ids
end
