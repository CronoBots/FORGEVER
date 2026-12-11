local ADDON, ns = ...

-- Familier de chasseur : rappel quand il n'est pas content (avec son régime). Plus bas, son apparence pour la
-- vitrine 3D de la guilde, et les techniques apprises chez le maître des familiers (page Sorts à apprendre).

local HAPPY = { [1] = "Mécontent", [2] = "Satisfait", [3] = "Content" }
local HAPPY_DMG = { [1] = "inflige 75 % de ses dégâts", [2] = "inflige 100 % de ses dégâts", [3] = "inflige 125 % de ses dégâts" }

function ns:IsHunter()
  local _, class = UnitClass("player")
  return class == "HUNTER"
end

-- Bonheur du familier : 1 à 3, nil sans familier ou si le jeu ne le dit pas. Forever : C_PetInfo (documentée ; fiche
-- du personnage et maître des familiers de Blizzard s'en servent), l'ancienne fonction globale en secours
local function petHappiness()
  local fn = C_PetInfo and C_PetInfo.GetPetHappiness or GetPetHappiness
  if not (fn and UnitExists and UnitExists("pet")) then return nil end
  local ok, h = pcall(fn)
  return ok and ns.isNum(h) and h or nil -- (valeur « secrète » : jamais gardée)
end
ns._PetHappiness = petHappiness

-- Régime du familier : liste de noms (C_PetInfo rend une table, l'ancienne fonction une suite de valeurs)
local function petFoods()
  local modern = C_PetInfo and C_PetInfo.GetPetFoodTypes
  local r = modern and { pcall(modern) } or { pcall(GetPetFoodTypes) }
  local list = r[1] and (type(r[2]) == "table" and r[2] or { select(2, unpack(r)) }) or {}
  local out = {}
  for _, v in ipairs(list) do if ns.isStr(v) then out[#out + 1] = v end end
  return out
end
ns._PetFoods = petFoods

-- Rappel toutes les 5 min au plus, hors combat. Appelé à chaque gain d'expérience du familier et fin de combat :
-- seul le bonheur est lu, le reste attend d'avoir un message à afficher
local lastWarn = 0
local function checkHappiness()
  if GetTime() - lastWarn <= 300 or (InCombatLockdown and InCombatLockdown()) then return end
  if not (ns.db and ns:Opt("petAlert")) then return end
  local h = petHappiness()
  if not (h and h < 3) then return end
  lastWarn = GetTime()
  local name = UnitName("pet")
  ns.Notice(string.format("|cffff8000Familier %s : %s|r — il %s. Nourris-le (régime : %s).", ns.isStr(name) and name or "",
    (HAPPY[h] or "?"):lower(), HAPPY_DMG[h] or "", table.concat(petFoods(), ", ")))
end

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
  -- Écurie et dressage notés pour l'ancienne page Familier (retirée) : effacés de la sauvegarde
  if self.db then self.db.pets = nil end
  if not self:IsHunter() then return end
  local f = CreateFrame("Frame")
  for _, ev in ipairs({ "UNIT_HAPPINESS", "UNIT_PET", "PET_UI_UPDATE", "UNIT_PET_EXPERIENCE", "PLAYER_REGEN_ENABLED",
    "TRAINER_SHOW", "TRAINER_UPDATE", "CHAT_MSG_SYSTEM" }) do pcall(f.RegisterEvent, f, ev) end
  -- Familiers des autres joueurs du groupe : ignorés (UNIT_PET donne le maître, les autres le familier)
  local MINE = { player = true, pet = true }
  f:SetScript("OnEvent", function(_, event, msg)
    if (event == "UNIT_PET" or event == "UNIT_HAPPINESS" or event == "UNIT_PET_EXPERIENCE") and msg and not MINE[msg] then return end
    if event == "TRAINER_SHOW" or event == "TRAINER_UPDATE" then C_Timer.After(0.2, function() pcall(ns.ReadPetTrainer, ns) end)
    elseif event == "CHAT_MSG_SYSTEM" then pcall(ns.OnLearnMessage, ns, msg)
    else pcall(checkHappiness) end
  end)
end
