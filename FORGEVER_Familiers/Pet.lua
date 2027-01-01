local ADDON, ns = "FORGEVER", FORGEVER_NS -- (module Familiers : la table partagée de FORGEVER, Data.lua)

-- Familier de chasseur : son humeur et son régime (la carte pour le nourrir : PetFood.lua) et les techniques apprises chez le maître des familiers (page Sorts à apprendre).

function ns:IsHunter()
  local _, class = UnitClass("player")
  return class == "HUNTER"
end

-- Bonheur du familier : 1 à 3 (et ses dégâts, en %), nil sans familier ou si le jeu ne le dit pas. Forever : C_PetInfo (documentée ; fiche
-- du personnage et maître des familiers de Blizzard s'en servent), l'ancienne fonction globale en secours
local function petHappiness()
  local fn = C_PetInfo and C_PetInfo.GetPetHappiness or GetPetHappiness
  if not (fn and UnitExists and UnitExists("pet")) then return nil end
  local ok, h, dmg = pcall(fn)
  if not (ok and ns.isNum(h)) then return nil end -- (valeur « secrète » : jamais gardée)
  return h, ns.isNum(dmg) and dmg or nil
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

function ns:InitPet()
  -- Écurie et dressage notés pour l'ancienne page Familier (retirée) : effacés de la sauvegarde
  if self.db then self.db.pets = nil end
  if not self:IsHunter() then return end
  local f = CreateFrame("Frame")
  for _, ev in ipairs({ "UNIT_HAPPINESS", "UNIT_PET", "PET_UI_UPDATE", "UNIT_PET_EXPERIENCE", "PLAYER_REGEN_ENABLED", "PLAYER_REGEN_DISABLED", "BAG_UPDATE_DELAYED",
    "PLAYER_ENTERING_WORLD", "ZONE_CHANGED_NEW_AREA", "TRAINER_SHOW", "TRAINER_UPDATE", "CHAT_MSG_SYSTEM" }) do pcall(f.RegisterEvent, f, ev) end
  -- Familiers des autres joueurs du groupe : ignorés (UNIT_PET donne le maître, les autres le familier)
  local MINE = { player = true, pet = true }
  f:SetScript("OnEvent", function(_, event, msg)
    if (event == "UNIT_PET" or event == "UNIT_HAPPINESS" or event == "UNIT_PET_EXPERIENCE") and msg and not MINE[msg] then return end
    if event == "TRAINER_SHOW" or event == "TRAINER_UPDATE" then C_Timer.After(0.2, function() pcall(ns.ReadPetTrainer, ns) end)
    elseif event == "CHAT_MSG_SYSTEM" then pcall(ns.OnLearnMessage, ns, msg)
    else pcall(ns.PetFoodCheck, event) end
  end)
end
