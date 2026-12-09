local ADDON, ns = ...

-- Familier de chasseur : bonheur, loyauté, expérience, points d'entraînement, régime, techniques connues ;
-- techniques à apprendre lues dans la fenêtre « Dressage des bêtes » (avec leur coût en points et leur niveau) ;
-- écurie vue à la dernière visite. Rappel quand le familier n'est pas content.

local HAPPY = { [1] = "Mécontent", [2] = "Satisfait", [3] = "Content" }
local HAPPY_DMG = { [1] = "inflige 75 % de ses dégâts", [2] = "inflige 100 % de ses dégâts", [3] = "inflige 125 % de ses dégâts" }

local function charDB()
  ns.db.pets = ns.db.pets or {}
  local k = ns.charKey or "?"
  ns.db.pets[k] = ns.db.pets[k] or { stable = {}, training = {} }
  return ns.db.pets[k]
end

function ns:IsHunter()
  local _, class = UnitClass("player")
  return class == "HUNTER"
end

-- État du familier actuel (nil s'il n'y en a pas)
function ns:PetStatus()
  if not (UnitExists and UnitExists("pet")) then return nil end
  local s = { name = UnitName("pet"), level = UnitLevel("pet"), family = UnitCreatureFamily and UnitCreatureFamily("pet") }
  -- Forever : C_PetInfo (documentée ; fiche du personnage et maître des familiers de Blizzard s'en servent),
  -- les anciennes fonctions globales en secours
  local PI = C_PetInfo or {}
  local happyFn = PI.GetPetHappiness or GetPetHappiness
  if happyFn then
    local ok, h, dmg, rate = pcall(happyFn)
    if ok then s.happy, s.dmg, s.loyaltyRate = h, dmg, rate end
  end
  local loyaltyFn = PI.GetPetLoyalty or GetPetLoyalty
  if loyaltyFn then local ok, l = pcall(loyaltyFn); if ok then s.loyalty = l end end
  if GetPetExperience then
    local ok, cur, max = pcall(GetPetExperience)
    if ok then s.xp, s.xpMax = cur, max end
  end
  local pointsFn = PI.GetPetTrainingPoints or GetPetTrainingPoints
  if pointsFn then
    local ok, total, spent = pcall(pointsFn)
    if ok then s.tpTotal, s.tpSpent = total, spent end
  end
  -- Valeurs « secrètes » (en combat ou selon le client) : jamais gardées, elles feraient planter les calculs
  for _, k in ipairs({ "level", "happy", "dmg", "loyaltyRate", "xp", "xpMax", "tpTotal", "tpSpent" }) do
    if s[k] ~= nil and not ns.isNum(s[k]) then s[k] = nil end
  end
  for _, k in ipairs({ "name", "family", "loyalty" }) do
    if s[k] ~= nil and not ns.isStr(s[k]) then s[k] = nil end
  end
  if PI.GetPetFoodTypes then
    -- Une liste de noms (documentation de Forever : foodTypes, table de textes)
    local ok, t = pcall(PI.GetPetFoodTypes)
    if ok and type(t) == "table" then
      s.foods = {}
      for _, v in ipairs(t) do if ns.isStr(v) then s.foods[#s.foods + 1] = v end end
    end
  elseif GetPetFoodTypes then
    local t = { pcall(GetPetFoodTypes) }
    if t[1] then
      s.foods = {}
      for i = 2, #t do if ns.isStr(t[i]) then s.foods[#s.foods + 1] = t[i] end end
    end
  end
  -- Techniques connues (grimoire du familier)
  s.spells = {}
  local SB = C_SpellBook
  local bank = Enum and Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Pet
  if SB and SB.HasPetSpells and SB.GetSpellBookItemName and bank then
    local okH, n = pcall(SB.HasPetSpells)
    for i = 1, (okH and tonumber(n)) or 0 do
      local okN, name, sub = pcall(SB.GetSpellBookItemName, i, bank)
      if okN and ns.isStr(name) then
        local icon = SB.GetSpellBookItemTexture and select(2, pcall(SB.GetSpellBookItemTexture, i, bank))
        local info = SB.GetSpellBookItemInfo and select(2, pcall(SB.GetSpellBookItemInfo, i, bank))
        s.spells[#s.spells + 1] = { name = name, rank = (ns.isStr(sub) and sub ~= "") and sub or nil,
          icon = icon, id = type(info) == "table" and (info.spellID or info.actionID) or nil }
      end
    end
  else
    local n = HasPetSpells and select(1, HasPetSpells()) or 0
    for i = 1, n or 0 do
      local okN, name, rank = pcall(GetSpellBookItemName or GetSpellName, i, BOOKTYPE_PET or "pet")
      if okN and ns.isStr(name) then
        local icon = GetSpellTexture and select(2, pcall(GetSpellTexture, i, BOOKTYPE_PET or "pet"))
        s.spells[#s.spells + 1] = { name = name, rank = ns.isStr(rank) and rank or nil, icon = icon }
      end
    end
  end
  return s
end

-- Fenêtre « Dressage des bêtes » ouverte : techniques connues, à apprendre, pas encore disponibles
function ns:ReadBeastTraining()
  if not (GetNumCrafts and GetCraftInfo) then return end
  -- Seulement le dressage des bêtes (l'enchantement utilise la même fenêtre dans ce client)
  local okN, n1 = pcall(function() return GetCraftName and GetCraftName() end)
  local okL, n2 = pcall(function() return GetCraftDisplaySkillLine and GetCraftDisplaySkillLine() end)
  local line = (okN and ns.isStr(n1) and n1) or (okL and ns.isStr(n2) and n2) or nil
  local low = line and line:lower() or ""
  local isBeast = low:find("bête") or low:find("bete") or low:find("beast") or low:find("dressage")
  -- Nom de fenêtre absent ou inattendu : on reconnaît le dressage à ses lignes (coût en points d'entraînement)
  if not isBeast and not (low:find("enchant")) then
    for i = 1, math.min(GetNumCrafts() or 0, 40) do
      local ok, _, _, kind, _, _, tp = pcall(GetCraftInfo, i)
      if ok and kind ~= "header" and tonumber(tp) and tonumber(tp) > 0 then isBeast = true; break end
    end
  end
  if not isBeast then return end
  local out = {}
  for i = 1, GetNumCrafts() or 0 do
    local ok, name, rank, kind, _, _, tp, reqLevel = pcall(GetCraftInfo, i)
    if ok and ns.isStr(name) and kind ~= "header" then
      out[#out + 1] = { name = name, rank = ns.isStr(rank) and rank or nil, kind = kind, tp = tonumber(tp) or 0, level = tonumber(reqLevel) or 0 }
    end
  end
  if #out > 0 then
    local d = charDB()
    d.training, d.trainingT, d.trainingPet = out, time(), UnitName("pet")
  end
end

-- Écurie ouverte : familiers rangés
function ns:ReadStable()
  local SI = C_StableInfo
  local list = {}
  if SI and SI.GetStablePetInfo then
    -- Forever (interface de Blizzard, Camelot/Blizzard_StableUI.lua) : case 1 = familier actuel,
    -- cases 2 à 1 + GetNumStableSlots() = écurie ; chaque familier est une table (name, icon, level, familyName…)
    local okN, n = pcall(SI.GetNumStableSlots or function() return 2 end)
    for i = 1, 1 + ((okN and tonumber(n)) or 2) do
      local ok, p = pcall(SI.GetStablePetInfo, i)
      if ok and type(p) == "table" and ns.isStr(p.name) then
        list[#list + 1] = { slot = i - 1, icon = p.icon, name = p.name, level = p.level, family = p.familyName,
          loyalty = ns.isStr(p.loyaltyName) and p.loyaltyName or nil }
      end
    end
  elseif GetStablePetInfo then
    for i = 0, (GetNumStableSlots and GetNumStableSlots() or 2) do
      local ok, icon, name, level, family, loyalty = pcall(GetStablePetInfo, i)
      if ok and ns.isStr(name) then list[#list + 1] = { slot = i, icon = icon, name = name, level = level, family = family, loyalty = loyalty } end
    end
  else
    return
  end
  local d = charDB()
  d.stable, d.stableT = list, time()
end

function ns:PetData() return charDB() end

local lastWarn = 0
local function checkHappiness()
  if not (ns.db and ns:Opt("petAlert") and ns:IsHunter()) then return end
  local s = ns:PetStatus()
  if s and s.happy and s.happy < 3 and GetTime() - lastWarn > 300 and not (InCombatLockdown and InCombatLockdown()) then
    lastWarn = GetTime()
    ns.Print(string.format("|cffff8000Familier %s : %s|r — il %s. Nourris-le (régime : %s).", s.name or "",
      (HAPPY[s.happy] or "?"):lower(), HAPPY_DMG[s.happy] or "", table.concat(s.foods or {}, ", ")))
  end
end

ns.PET_HAPPY = HAPPY
ns.PET_HAPPY_DMG = HAPPY_DMG

-- Apparence du familier (chasseur, démoniste) pour la vitrine 3D de la guilde : son numéro d'affichage
-- (creatureDisplayID), la scène du jeu qui le cadre et son nom, gardés par personnage (le familier renvoyé reste
-- montré) et envoyés dans la fiche de la guilde.
-- Chasseur : familier actuel de l'écurie, case 1 (C_StableInfo.GetStablePetInfo : displayID, uiModelSceneID, comme
-- la fenêtre de l'écurie de Forever, Blizzard_StableUI). Sinon (démoniste, écurie pas lue) : un cadre de modèle
-- invisible dessine le familier (PlayerModel:SetUnit("pet")) et en donne le numéro (GetDisplayInfo), comme pour les
-- portraits des PNJ ; scène : C_PetInfo.GetPetUIModelSceneID. Fonctions documentées dans l'interface de Forever.
local PET_CLASSES = { HUNTER = true, WARLOCK = true }
local looker
local function lookStore()
  ns.db.petLook = ns.db.petLook or {}
  return ns.db.petLook
end
function ns:MyPetLook()
  local _, class = UnitClass("player")
  if not (self.db and PET_CLASSES[class]) then return nil end
  local l = lookStore()[ns.charKey or "?"]
  return type(l) == "table" and ns.isNum(l.d) and l or nil
end
local function saveLook(d, s)
  local name = UnitName and UnitName("pet")
  local store, k = lookStore(), ns.charKey or "?"
  local old = store[k]
  if old and old.d == d and old.n == name then return end
  store[k] = { d = d, s = ns.isNum(s) and s > 0 and s or nil, n = ns.isStr(name) and name ~= "" and name or nil }
  -- Fiche de la guilde mise à jour et renvoyée ; vitrine ouverte redessinée
  if ns.UpdateMyRecord then pcall(ns.UpdateMyRecord, ns) end
  if ns.GuildBroadcastMe then pcall(ns.GuildBroadcastMe, ns, 5) end
  if ns.RefreshHubSoon then pcall(ns.RefreshHubSoon, ns, "guild") end
end
ns._SavePetLook = saveLook
function ns:ReadPetLook()
  local _, class = UnitClass("player")
  if not (self.db and PET_CLASSES[class] and UnitExists and UnitExists("pet")) then return end
  if class == "HUNTER" and C_StableInfo and C_StableInfo.GetStablePetInfo then
    local ok, info = pcall(C_StableInfo.GetStablePetInfo, 1)
    if ok and type(info) == "table" and ns.isNum(info.displayID) and info.displayID > 0
      and (not ns.isStr(info.name) or info.name == UnitName("pet")) then
      saveLook(info.displayID, info.uiModelSceneID)
      return
    end
  end
  if not CreateFrame then return end
  if not looker then
    looker = CreateFrame("PlayerModel", nil, UIParent)
    looker:SetSize(1, 1); looker:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", -10, -10); looker:SetAlpha(0)
    ns._PetLooker = looker
  end
  looker:Show()
  pcall(looker.ClearModel, looker)
  if not pcall(looker.SetUnit, looker, "pet") then looker:Hide() return end
  local waited = 0
  looker:SetScript("OnUpdate", function(self, el)
    waited = waited + (el or 0)
    local ok, id = pcall(self.GetDisplayInfo, self)
    if ok and ns.isNum(id) and id > 0 then
      self:SetScript("OnUpdate", nil); self:Hide()
      local scene
      if C_PetInfo and C_PetInfo.GetPetUIModelSceneID then
        local okS, sid = pcall(C_PetInfo.GetPetUIModelSceneID)
        if okS then scene = sid end
      end
      saveLook(id, scene)
    elseif waited > 3 then
      self:SetScript("OnUpdate", nil); self:Hide()
    end
  end)
end
do
  local f = CreateFrame("Frame")
  for _, ev in ipairs({ "PLAYER_ENTERING_WORLD", "UNIT_PET", "PET_STABLE_UPDATE" }) do pcall(f.RegisterEvent, f, ev) end
  f:SetScript("OnEvent", function(_, event, unit)
    if event == "UNIT_PET" and unit ~= "player" then return end
    C_Timer.After(1.5, function() pcall(ns.ReadPetLook, ns) end)
  end)
end

function ns:InitPet()
  if not self:IsHunter() then return end
  local f = CreateFrame("Frame")
  for _, ev in ipairs({ "CRAFT_SHOW", "CRAFT_UPDATE", "PET_STABLE_SHOW", "PET_STABLE_UPDATE", "UNIT_HAPPINESS", "UNIT_PET",
    "PET_UI_UPDATE", "UNIT_PET_EXPERIENCE", "PLAYER_REGEN_ENABLED", "TRAINER_SHOW", "TRAINER_UPDATE", "CHAT_MSG_SYSTEM" }) do pcall(f.RegisterEvent, f, ev) end
  -- Familiers des autres joueurs du groupe : ignorés (UNIT_PET donne le maître, les autres le familier)
  local MINE = { player = true, pet = true }
  f:SetScript("OnEvent", function(_, event, msg)
    if (event == "UNIT_PET" or event == "UNIT_HAPPINESS" or event == "UNIT_PET_EXPERIENCE") and msg and not MINE[msg] then return end
    if event == "TRAINER_SHOW" or event == "TRAINER_UPDATE" then C_Timer.After(0.2, function() pcall(ns.ReadPetTrainer, ns) end)
    elseif event == "CHAT_MSG_SYSTEM" then pcall(ns.OnLearnMessage, ns, msg); return
    elseif event == "CRAFT_SHOW" or event == "CRAFT_UPDATE" then
      C_Timer.After(0.2, function() pcall(ns.ReadBeastTraining, ns) end)
      C_Timer.After(1.5, function() pcall(ns.ReadBeastTraining, ns); if ns.RefreshHub then pcall(ns.RefreshHub, ns, "pet") end end)
    elseif event == "PET_STABLE_SHOW" or event == "PET_STABLE_UPDATE" then C_Timer.After(0.2, function() pcall(ns.ReadStable, ns) end)
    else pcall(checkHappiness) end
    if ns.RefreshHub then ns:RefreshHub("pet") end
  end)
end
