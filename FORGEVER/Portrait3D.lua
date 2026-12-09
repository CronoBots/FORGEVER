local ADDON, ns = ...
-- Partie « Mon personnage » : exécutée au démarrage seulement si le choix d'utilisation la comprend (Modules.lua)
ns.DeferModule("perso", function()

-- Portraits 3D : sur le cadre de ton personnage (option « portrait3D ») et sur celui de ton familier
-- (« petPortrait3D »), le visage en 3D, animé, à la place de l'image fixe. Cadres de Forever (interface Camelot,
-- Blizzard_UnitFrame/Mainline/PlayerFrame.xml et PetFrame.xml) :
--  * joueur : PlayerFrame.PlayerFrameContainer porte l'image ronde (PlayerPortrait, 60 px) puis l'anneau
--    (FrameTexture) par-dessus ; le modèle se place juste sous ce conteneur ;
--  * familier : PetFrame porte lui-même l'image ronde (Portrait, 37 px, masque « CircleMask ») et l'anneau
--    (PetFrameTexture, couche BORDER) ; le modèle se place juste sous PetFrame.
-- L'anneau passe ainsi devant le modèle. L'image fixe est seulement rendue transparente ; rien d'autre ne change sur
-- les cadres du jeu (aucune action protégée, aucun clic intercepté : les cadres se cliquent comme avant).

-- Côté du modèle : celui de l'image ronde. Le jeu n'affiche un modèle que dans un carré : un carré plus petit que le
-- cercle laissait voir ses bords à l'intérieur (constaté en jeu le 09/12/2026 avec 90 %) ; à la taille du cercle, ses
-- bords ne le touchent qu'en haut, en bas et sur les côtés, sous l'anneau, et seuls ses coins débordent.
local FIT = 1

local SPECS = {
  player = { opt = "portrait3D", unit = "player", size = 60, mask = "UI-HUD-UnitFrame-Player-Portrait-Mask",
    parts = function()
      local f = rawget(_G, "PlayerFrame")
      local c = type(f) == "table" and f.PlayerFrameContainer
      local t = type(c) == "table" and c.PlayerPortrait
      if type(t) == "table" and t.SetAlpha then return f, c, t end
    end },
  pet = { opt = "petPortrait3D", unit = "pet", size = 37, mask = "CircleMask",
    parts = function()
      local f = rawget(_G, "PetFrame")
      local t = type(f) == "table" and (rawget(f, "Portrait") or rawget(_G, "PetPortrait"))
      if type(t) == "table" and t.SetAlpha then return f, f, t end
    end },
}
local ORDER = { "player", "pet" }

local function build(spec, frame, portrait)
  local w = tonumber(portrait:GetWidth())
  w = (w and w > 10) and w or spec.size
  local side = math.floor(w * FIT + 0.5)
  local m = CreateFrame("PlayerModel", nil, frame)
  m:SetSize(side, side)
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
    pcall(mask.SetAtlas, mask, spec.mask)
    mask:SetAllPoints(bg)
    bg:AddMaskTexture(mask)
  end
  m.bg = bg
  return m
end

-- Un cadre : reload = relire le modèle (apparence, forme ou familier changé) ; sinon, seulement le garder affiché
local function update(key, reload)
  local spec = SPECS[key]
  local frame, ref, portrait = spec.parts()
  if not frame then return end
  -- En véhicule, les cadres montrent une autre unité : images fixes du jeu
  local on = ns:Opt(spec.opt) and not (UnitHasVehicleUI and UnitHasVehicleUI("player"))
  local model = spec.model
  if not on then
    if model then model:Hide() end
    portrait:SetAlpha(1)
    return
  end
  if not model then model, reload = build(spec, frame, portrait), true; spec.model = model end
  -- Juste sous le cadre (ou le conteneur) qui porte l'anneau : l'anneau passe devant le modèle
  local lvl = tonumber(ref:GetFrameLevel())
  if lvl then model:SetFrameLevel(math.max(0, lvl - 1)) end
  if reload or not model:IsShown() then
    model:SetCamDistanceScale(1)
    model:SetPortraitZoom(1)
    model:SetPosition(0, 0, 0)
    model:ClearModel()
    model:SetUnit(spec.unit)
    model.wfoUnit = spec.unit
  end
  model:Show()
  portrait:SetAlpha(0)
end

-- Tous les cadres (réglage changé, arrivée en jeu)
function ns:UpdatePortrait3D(reload)
  for _, k in ipairs(ORDER) do pcall(update, k, reload) end
end
ns._Portrait3D = function() return SPECS.player.model end   -- pour les tests
ns._PetPortrait3D = function() return SPECS.pet.model end

local ev = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_ENTERING_WORLD", "UNIT_PET", "UNIT_MODEL_CHANGED", "UNIT_PORTRAIT_UPDATE",
  "UNIT_ENTERED_VEHICLE", "UNIT_EXITED_VEHICLE" }) do ev:RegisterEvent(e) end
ev:SetScript("OnEvent", function(_, event, unit)
  if event == "PLAYER_ENTERING_WORLD" then ns:UpdatePortrait3D(true) return end
  if not ns.isStr(unit) then return end -- valeur secrète : ignorée
  if event == "UNIT_PET" then
    -- Familier appelé, renvoyé ou changé
    if unit == "player" then pcall(update, "pet", true) end
  elseif event == "UNIT_ENTERED_VEHICLE" or event == "UNIT_EXITED_VEHICLE" then
    if unit == "player" then ns:UpdatePortrait3D(true) end
  else
    -- Image mise à jour par le jeu : modèle gardé ; apparence changée : modèle relu
    local key = (unit == "player" and "player") or (unit == "pet" and "pet") or nil
    if key then pcall(update, key, event == "UNIT_MODEL_CHANGED") end
  end
end)
ns:UpdatePortrait3D(true)
end)
