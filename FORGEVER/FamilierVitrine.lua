local _, ns = ...

-- (sorti du module Familiers le 01/01/2027 : ce module se décoche tout seul chez qui n'est pas chasseur, et un démoniste
-- perdait son démon dans la vitrine de la guilde)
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
