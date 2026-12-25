local ADDON, ns = ...

-- Fonctions inspirées des addons d'équipement de Forever : verrouillage d'emplacements, banque,
-- améliorations de la zone, conseil aux jets de dés, poids Pawn, sets du gestionnaire d'équipement.

local SLOT_ALIASES = {
  tete = 1, ["tête"] = 1, cou = 2, epaules = 3, ["épaules"] = 3, dos = 15, cape = 15, torse = 5, poignets = 9,
  mains = 10, taille = 6, ceinture = 6, jambes = 7, pieds = 8, doigt1 = 11, doigt2 = 12, anneau1 = 11, anneau2 = 12,
  bijou1 = 13, bijou2 = 14, md = 16, ["main droite"] = 16, mg = 17, ["main gauche"] = 17, distance = 18, relique = 18,
  -- Anglais (interface en anglais) : /wfo lock head
  head = 1, neck = 2, shoulder = 3, shoulders = 3, back = 15, cloak = 15, chest = 5, wrist = 9, wrists = 9, hands = 10,
  gloves = 10, waist = 6, belt = 6, legs = 7, feet = 8, finger1 = 11, finger2 = 12, ring1 = 11, ring2 = 12,
  trinket1 = 13, trinket2 = 14, mainhand = 16, mh = 16, offhand = 17, oh = 17, ranged = 18, relic = 18,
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

-- L'objet ne peut aller que sur des emplacements verrouillés : rien à proposer.
-- Armes : une arme à deux mains libère aussi la main gauche ; une main gauche remplace l'arme à deux mains portée.
function ns:AllSlotsLocked(loc)
  if not loc then return false end
  local L = self:Locked()
  local slots = ns.LOC_SLOTS[loc]
  if slots then
    for _, s in ipairs(slots) do if not L[s] then return false end end
    return true
  end
  if ns.TWOH_LOCS[loc] then return (L[16] or L[17]) and true or false end
  if ns.MH_LOCS[loc] then
    if not L[16] then return false end
    -- Arme à une main : la main gauche reste possible pour qui manie deux armes (mêmes conditions que CompareRaw, Core.lua)
    if loc ~= "INVTYPE_WEAPON" or L[17] or not self:CanDW() or self:WeaponStyle(self:GetProfileKey()) == "shield" then return true end
    local mh, oh = self:EquippedLink(16), self:EquippedLink(17)
    local ohLoc = oh and ns.GetEquipLoc(oh)
    return (mh and ns.TWOH_LOCS[ns.GetEquipLoc(mh) or ""] or oh and ohLoc ~= "INVTYPE_WEAPON" and ohLoc ~= "INVTYPE_WEAPONOFFHAND") and true or false
  end
  if ns.OH_LOCS[loc] then
    if L[17] then return true end
    local mh = self:EquippedLink(16)
    return (L[16] and mh and ns.TWOH_LOCS[ns.GetEquipLoc(mh) or ""]) and true or false
  end
  return false
end

function ns:ToggleLock(slot)
  local t = self:Locked()
  t[slot] = not t[slot] or nil
  ns.Notice((ns.SLOT_NAMES[slot] or slot) .. (t[slot] and " : verrouillé (l'addon n'y touchera plus)" or " : déverrouillé"))
  self:InvalidateCaches("equip")
  if self.UpdateCharacterSheet then self:UpdateCharacterSheet() end
  if self.RefreshUI then self:RefreshUI() end
end

---------------------------------------------------------------------------
-- Banque : mémorisée à chaque visite (elle n'est lisible qu'ouverte)
---------------------------------------------------------------------------
function ns:ScanBank()
  if not C_Container then return end
  -- Mêmes onglets que la page « Sacs et banque » (Bags.lua) : sacs 6 à 14 sur Forever, ni le trousseau (-1) ni la
  -- sacoche de composants (5)
  local links, size = {}, 0
  for _, tab in ipairs(ns.BankTabs()) do
    local n = C_Container.GetContainerNumSlots(tab.bag) or 0
    size = size + n
    for s = 1, n do
      local info = C_Container.GetContainerItemInfo(tab.bag, s)
      local link = info and info.hyperlink
      if ns.isStr(link) and ns.GetEquipLoc(link) then links[#links + 1] = link end
    end
  end
  -- Banque pas encore lisible (onglets pas encore connus) : la liste gardée ne change pas
  if size == 0 then return end
  self.db.bank = self.db.bank or {}
  -- Rien de changé dans l'équipement de la banque (un objet rangé, de l'or) : pas de calculs à refaire (audit du
  -- 19/12/2026 : chaque changement de sac relançait toutes les comparaisons, banque ouverte)
  local old = self.db.bank[self.charKey]
  if type(old) == "table" and table.concat(old, "\1") == table.concat(links, "\1") then return end
  self.db.bank[self.charKey] = links
  self:InvalidateCaches("bags")
end

function ns:BankUpgrades()
  local out = {}
  for _, link in ipairs((self.db.bank or {})[self.charKey] or {}) do
    local i = ns.ItemInfo(link)
    if not (i and i.db and not self:CanWear(i.db)) and not self:AllSlotsLocked(i and i.loc) then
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
  -- Objets déjà portés : jamais proposés (un anneau porté se comparerait à l'autre anneau)
  local worn = {}
  for _, l in pairs(self:Equipped().links) do local id = ns.GetItemID(l); if id then worn[id] = true end end
  for loc, list in pairs(idx.byLoc) do
    local locked = self:AllSlotsLocked(loc)
    for _, d in ipairs(list) do
      local zid = not locked and not worn[d.id] and tonumber((d.src or ""):match("^[dqv]:(%d+)") or "")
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
  if not self:Opt("rollAdvice") then return end
  -- Lien de l'objet : GetLootRollItemLink (non documentée pour Forever), sinon les données d'infobulle du jet
  -- (C_TooltipInfo.GetLootRollItem, documentée ; champ hyperlink lu par TooltipUtil.lua de Blizzard)
  local link
  if GetLootRollItemLink then
    local ok, l = pcall(GetLootRollItemLink, rollID)
    link = ok and l or nil
  end
  if not ns.isStr(link) and C_TooltipInfo and C_TooltipInfo.GetLootRollItem then
    local ok, d = pcall(C_TooltipInfo.GetLootRollItem, rollID)
    link = ok and type(d) == "table" and d.hyperlink or nil
  end
  -- Réservé pour ce raid : c'est dit d'abord, quel que soit l'objet
  local res = ns.ReservedRoll and ns.ReservedRoll(link)
  if res then ns.Notice(link .. " — " .. res) return end
  -- Recette, composant, sac, chemise, tabard… : rien à conseiller (même test que les sacs, Optimizer.lua)
  local loc = ns.isStr(link) and ns.GetEquipLoc(link)
  if not (loc and (ns.LOC_SLOTS[loc] or ns.MH_LOCS[loc] or ns.OH_LOCS[loc] or ns.TWOH_LOCS[loc])) then return end
  local i = ns.ItemInfo(link)
  -- Base intégrée, puis ligne rouge de l'infobulle (objets à suffixe aléatoire, absents de la base)
  -- (rien à dire d'un objet qui ne te sert pas : seules les améliorations s'annoncent)
  if (i and i.db and not self:CanWear(i.db)) or not self:CanUseRollItem(rollID) or self:AllSlotsLocked(i and i.loc) then return end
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
    ns.Notice(string.format("Jet : %s — |cff00ff00amélioration +%.1f (+%.0f %%)|r : Besoin conseillé.", link, diff, pct))
  elseif #others > 0 then
    ns.Notice("Jet : " .. link .. " — pas mieux pour ta spé actuelle, mieux en " .. table.concat(others, ", ") .. ".")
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
-- Noms courts et distincts par spé (12 lettres au plus : le nom d'un set est limité à 16 avec « WFO »)
local SET_NAMES = {
  WARRIOR_ARMS = "Armes", WARRIOR_FURY = "Fureur", WARRIOR_FURY_2H = "Fureur 2M", WARRIOR_PROT = "Protection",
  PALADIN_HOLY = "Sacré", PALADIN_PROT = "Protection", PALADIN_RET = "Vindicte", PALADIN_SHOCK = "Shockadin",
  HUNTER_BM = "Bêtes", HUNTER_MM = "Précision", HUNTER_SV = "Survie", HUNTER_SV_WEAVE = "Survie alt.",
  HUNTER_SV_MELEE = "Survie mêlée",
  ROGUE_ASSA = "Assassinat", ROGUE_COMBAT = "Combat", ROGUE_COMBAT_BS = "Combat dague", ROGUE_COMBAT_VENOM = "Combat venin",
  ROGUE_SUB = "Finesse", ROGUE_HEMO_SF = "Hémorragie",
  PRIEST_DISC = "Discipline", PRIEST_HOLY = "Sacré", PRIEST_SHADOW = "Ombre",
  SHAMAN_ELE = "Élémentaire", SHAMAN_ENH = "Amélioration", SHAMAN_RESTO = "Restauration",
  MAGE_ARCANE = "Arcanes", MAGE_ARCANE_FIRE = "Arcanes Feu", MAGE_FIRE = "Feu", MAGE_FROSTFIRE = "Givrefeu",
  MAGE_FROST = "Givre", MAGE_FROST_AM = "Givre MA",
  WARLOCK_AFF = "Affliction", WARLOCK_SMRUIN = "SM Ruine", WARLOCK_DEMO = "Démono ombre", WARLOCK_DEMO_FIRE = "Démono feu",
  WARLOCK_DESTRO = "Destruction",
  DRUID_BALANCE = "Équilibre", DRUID_FERAL = "Chat", DRUID_BEAR = "Ours", DRUID_RESTO = "Restauration",
  GENERIC = "Générique",
}

-- Enregistre ce que tu portes pour une spé (la tienne si key est absente) : dans l'addon (Ensembles.lua), et dans le
-- gestionnaire d'équipement du jeu s'il existe
function ns:SaveEquipmentSet(key)
  local ES = C_EquipmentSet
  key = key or self:GetProfileKey()
  local profile = ns.PROFILES[key] or ns.PROFILES.GENERIC
  local kept = self.SaveGearSet and self:SaveGearSet(key)
  if not ES or not ES.CreateEquipmentSet then
    ns.Notice(kept and ("Ensemble « " .. ns.SpecShortName(key) .. " » enregistré.") or "Le gestionnaire d'équipement n'est pas disponible sur ce client.")
    return
  end
  -- (ensemble à ton nom : le sien. Avant le 23/12/2026, tous s'appelaient « WFO Générique » et s'écrasaient l'un l'autre)
  local own = key:sub(1, 2) == "n:" and key:sub(3):sub(1, 20):gsub("[\194-\244]$", "") or nil
  local name = "WFO " .. (own or SET_NAMES[key] or ((profile.name:match("–%s*(.+)$")) or profile.name):sub(1, 12))
  local id = ES.GetEquipmentSetID and ES.GetEquipmentSetID(name)
  local ok
  if id then ok = pcall(ES.SaveEquipmentSet, id) else ok = pcall(ES.CreateEquipmentSet, name, "INV_Misc_Gear_01") end
  ns.Notice((kept or ok) and ("Ensemble « " .. ns.SpecShortName(key) .. " » enregistré." .. (ok and " Il est aussi dans le gestionnaire d'équipement du jeu." or "")) or "Impossible d'enregistrer le set.")
end

-- Objets protégés : présents dans un set du gestionnaire d'équipement, ou dans un ensemble de l'addon
function ns:EquipmentSetItemIDs()
  local ids = {}
  for _, set in pairs((self.db and self.db.gearSets or {})[self.charKey or ""] or {}) do
    for _, link in pairs(set.s) do local i = ns.GetItemID(link); if i then ids[i] = true end end
  end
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
