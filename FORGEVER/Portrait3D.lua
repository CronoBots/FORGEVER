local ADDON, ns = ...
-- Partie « Mon personnage » : exécutée au démarrage seulement si le choix d'utilisation la comprend (Modules.lua)
ns.DeferModule("perso", function()

-- Portrait 3D (option « portrait3D ») : sur le cadre de ton personnage, ton visage en 3D, animé, à la place de
-- l'image fixe. Cadre du joueur de Forever (interface Camelot, Blizzard_UnitFrame/Mainline/PlayerFrame.xml) :
-- PlayerFrame.PlayerFrameContainer porte l'image ronde (PlayerPortrait, 60 px, masque rond) puis l'anneau
-- (FrameTexture) dessiné par-dessus. Le modèle se place juste sous ce conteneur : l'anneau le recouvre. L'image fixe
-- est seulement rendue transparente ; rien d'autre ne change sur le cadre du jeu (aucune action protégée, aucun clic
-- intercepté : le cadre se clique comme avant).

local SIZE = 54 -- côté du modèle : un carré qui tient sous l'anneau du portrait rond de 60 px
local model

local function parts()
  local f = rawget(_G, "PlayerFrame")
  local c = type(f) == "table" and f.PlayerFrameContainer
  local t = type(c) == "table" and c.PlayerPortrait
  if type(t) == "table" and t.SetAlpha then return f, c, t end
end

local function build(frame, portrait)
  local m = CreateFrame("PlayerModel", nil, frame)
  m:SetSize(SIZE, SIZE)
  m:SetPoint("CENTER", portrait, "CENTER", 0, 0)
  m:EnableMouse(false)
  -- Fond sombre dans le cercle, derrière le visage (les bords du cercle autour du modèle)
  local bg = m:CreateTexture(nil, "BACKGROUND")
  bg:SetPoint("TOPLEFT", portrait, "TOPLEFT", 0, 0); bg:SetPoint("BOTTOMRIGHT", portrait, "BOTTOMRIGHT", 0, 0)
  bg:SetColorTexture(1, 1, 1, 1)
  local okG = CreateColor and pcall(bg.SetGradient, bg, "VERTICAL", CreateColor(0.03, 0.035, 0.05, 1), CreateColor(0.17, 0.18, 0.23, 1))
  if not okG then bg:SetColorTexture(0.08, 0.09, 0.12, 1) end
  if m.CreateMaskTexture and bg.AddMaskTexture then
    local mask = m:CreateMaskTexture()
    pcall(mask.SetAtlas, mask, "UI-HUD-UnitFrame-Player-Portrait-Mask")
    mask:SetAllPoints(bg)
    bg:AddMaskTexture(mask)
  end
  m.bg = bg
  return m
end

-- reload : relire le modèle (apparence ou forme changée) ; sinon, seulement le garder affiché
function ns:UpdatePortrait3D(reload)
  local frame, container, portrait = parts()
  if not frame then return end
  local on = self:Opt("portrait3D") and not (UnitHasVehicleUI and UnitHasVehicleUI("player"))
  if not on then
    if model then model:Hide() end
    portrait:SetAlpha(1)
    return
  end
  if not model then model, reload = build(frame, portrait), true end
  -- Sous le conteneur de l'image et de l'anneau : l'anneau passe devant le modèle
  local lvl = tonumber(container:GetFrameLevel())
  if lvl then model:SetFrameLevel(math.max(0, lvl - 1)) end
  if reload or not model:IsShown() then
    model:SetCamDistanceScale(1)
    model:SetPortraitZoom(1)
    model:SetPosition(0, 0, 0)
    model:ClearModel()
    model:SetUnit("player")
    model.wfoUnit = "player"
  end
  model:Show()
  portrait:SetAlpha(0)
end
ns._Portrait3D = function() return model end -- pour les tests

local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_ENTERING_WORLD")
ev:RegisterEvent("UNIT_MODEL_CHANGED")
ev:RegisterEvent("UNIT_PORTRAIT_UPDATE")
ev:RegisterEvent("UNIT_ENTERED_VEHICLE")
ev:RegisterEvent("UNIT_EXITED_VEHICLE")
ev:SetScript("OnEvent", function(_, event, unit)
  if event ~= "PLAYER_ENTERING_WORLD" and not (ns.isStr(unit) and unit == "player") then return end
  pcall(ns.UpdatePortrait3D, ns, event ~= "UNIT_PORTRAIT_UPDATE")
end)
pcall(ns.UpdatePortrait3D, ns, true)
end)
