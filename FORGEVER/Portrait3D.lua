local ADDON, ns = ...
-- Partie « Mon personnage » : exécutée au démarrage seulement si le choix d'utilisation la comprend (Modules.lua)
ns.DeferModule("perso", function()

-- Portraits 3D : sur le cadre de ton personnage (option « portrait3D »), de ton familier (« petPortrait3D ») et de ta
-- cible et ta focalisation (« targetPortrait3D »), le visage en 3D, animé, à la place de l'image fixe. Cadres de
-- Forever (interface Camelot, Blizzard_UnitFrame/Mainline/PlayerFrame.xml, PetFrame.xml et TargetFrame.xml) :
--  * joueur : PlayerFrame.PlayerFrameContainer porte l'image ronde (PlayerPortrait, 60 px) puis l'anneau
--    (FrameTexture) par-dessus ; le modèle se place juste sous ce conteneur ;
--  * familier : PetFrame porte lui-même l'image ronde (Portrait, 37 px, masque « CircleMask ») et l'anneau
--    (PetFrameTexture, couche BORDER) ; le modèle se place juste sous PetFrame ;
--  * cible et focalisation : comme le joueur, TargetFrame.TargetFrameContainer porte l'image ronde (Portrait, 58 px,
--    masque « CircleMask ») puis l'anneau ; une cible hors de vue (trop loin) garde l'image fixe du jeu.
-- L'anneau passe ainsi devant le modèle. L'image fixe est seulement rendue transparente ; rien d'autre ne change sur
-- les cadres du jeu (aucune action protégée, aucun clic intercepté : les cadres se cliquent comme avant).

-- Le jeu n'affiche un modèle 3D que dans un carré (pas de masque rond possible). Constaté en jeu le 09/12/2026 :
--  * à la taille du cercle, les coins du carré débordent de l'anneau (joueur et familier) ;
--  * à 90 % (joueur), les bords du carré se voient à l'intérieur du cercle, et le coin en bas à droite déborde encore
--    un peu (l'épaule) ; à 85 %, plus rien à l'arrêt, mais en courant (la tête bouge dans le cadre) le coin en haut
--    à gauche déborde ; à 75 %, les coins sont à peine plus loin que le cercle : sous l'anneau même en mouvement.
-- Même taille pour tous les cadres (le familier et la cible bougent aussi).
local FIT = 0.75
-- Mais le visage, cadré pour tout le cercle, ne remplissait plus que la moitié du cercle, assombri par les fondus
-- (« l'avatar c'est beaucoup moins bien qu'avant », 09/12/2026). La caméra s'approche donc d'autant : le visage
-- garde la taille qu'il avait à la taille du cercle (celle de l'image fixe du jeu), seul le carré reste petit.
-- (SetCamDistanceScale : distance de la caméra, < 1 = plus près ; même réglage que les portraits d'ElvUI.)
local CAM = 0.8
-- D'où : un carré assez petit pour que ses coins restent sous l'anneau (fit), et ses bords fondus dans le fond sombre
-- (bandes en dégradé, de la couleur du fond, par-dessus le modèle) : le visage sort doucement de l'ombre.
local BG = { 0.075, 0.08, 0.105 } -- fond du cercle, et couleur des fondus
-- Fondus fins (7 %, 3 px pour le personnage) : à 16 %, ils mangeaient le visage sur tout le tour
local FADE = 0.07                 -- largeur des fondus : 7 % du côté du modèle
-- En bas, un fondu à peine marqué : 16 % assombrissait tout le bas du cercle sous le visage, en plus de la bande
-- sombre entre le carré et l'anneau (« trop gros fondu noir en dessous du personnage », vu en jeu le 09/12/2026)
local FADE_BOTTOM = 0.05

local SPECS = {
  player = { opt = "portrait3D", unit = "player", size = 60, fit = FIT, cam = CAM, mask = "UI-HUD-UnitFrame-Player-Portrait-Mask",
    parts = function()
      local f = rawget(_G, "PlayerFrame")
      local c = type(f) == "table" and f.PlayerFrameContainer
      local t = type(c) == "table" and c.PlayerPortrait
      if type(t) == "table" and t.SetAlpha then return f, c, t end
    end },
  pet = { opt = "petPortrait3D", unit = "pet", size = 37, fit = FIT, cam = CAM, mask = "CircleMask",
    parts = function()
      local f = rawget(_G, "PetFrame")
      local t = type(f) == "table" and (rawget(f, "Portrait") or rawget(_G, "PetPortrait"))
      if type(t) == "table" and t.SetAlpha then return f, f, t end
    end },
}
-- Cible : à 75 %, le coin en haut à droite sortait encore de l'anneau (constaté en jeu le 09/12/2026, anneau de la
-- cible plus fin à cet endroit). À 70 %, la demi-diagonale du carré égale le rayon du cercle : les coins restent dans
-- le cercle, quel que soit l'anneau.
local TARGET_FIT = 0.7
local TARGET_CAM = 0.75 -- caméra approchée d'autant (carré encore un peu plus petit)
local function targetParts(name)
  return function()
    local f = rawget(_G, name)
    local c = type(f) == "table" and f.TargetFrameContainer
    local t = type(c) == "table" and rawget(c, "Portrait")
    if type(t) == "table" and t.SetAlpha then return f, c, t end
  end
end
SPECS.target = { opt = "targetPortrait3D", unit = "target", size = 58, fit = TARGET_FIT, cam = TARGET_CAM, mask = "CircleMask", far = true,
  parts = targetParts("TargetFrame") }
SPECS.focus = { opt = "targetPortrait3D", unit = "focus", size = 58, fit = TARGET_FIT, cam = TARGET_CAM, mask = "CircleMask", far = true,
  parts = targetParts("FocusFrame") }
local ORDER = { "player", "pet", "target", "focus" }
local BY_UNIT = {}
for k, s in pairs(SPECS) do BY_UNIT[s.unit] = k end

-- Unité assez proche pour que le jeu en ait le modèle (sinon le modèle resterait vide) ; en cas de doute : oui
local function inView(unit)
  if not UnitIsVisible then return true end
  local ok, v = pcall(function() return UnitIsVisible(unit) and true or false end)
  return not ok or v
end

local function build(spec, frame, portrait)
  local w = tonumber(portrait:GetWidth())
  w = (w and w > 10) and w or spec.size
  local side = math.floor(w * spec.fit + 0.5)
  local m = CreateFrame("PlayerModel", nil, frame)
  m:SetSize(side, side)
  m:SetPoint("CENTER", portrait, "CENTER", 0, 0)
  m:EnableMouse(false)
  -- Le modèle entre le fond (BACKGROUND) et les fondus (OVERLAY)
  if m.SetModelDrawLayer then pcall(m.SetModelDrawLayer, m, "ARTWORK") end
  local mask
  if m.CreateMaskTexture then
    mask = m:CreateMaskTexture()
    pcall(mask.SetAtlas, mask, spec.mask)
    mask:SetPoint("TOPLEFT", portrait, "TOPLEFT", 0, 0); mask:SetPoint("BOTTOMRIGHT", portrait, "BOTTOMRIGHT", 0, 0)
  end
  local function round(t) if mask and t.AddMaskTexture then t:AddMaskTexture(mask) end end
  -- Fond sombre dans le cercle, derrière le visage
  local bg = m:CreateTexture(nil, "BACKGROUND")
  bg:SetPoint("TOPLEFT", portrait, "TOPLEFT", 0, 0); bg:SetPoint("BOTTOMRIGHT", portrait, "BOTTOMRIGHT", 0, 0)
  bg:SetColorTexture(BG[1], BG[2], BG[3], 1)
  round(bg)
  m.bg = bg
  -- Bords du carré fondus dans le fond : opaques au bord, transparents vers le visage
  local e = math.max(3, math.floor(side * FADE + 0.5))
  local eb = math.max(2, math.floor(side * FADE_BOTTOM + 0.5))
  local solid, clear = CreateColor and CreateColor(BG[1], BG[2], BG[3], 1), CreateColor and CreateColor(BG[1], BG[2], BG[3], 0)
  m.fades, m.fadeSize = {}, {}
  -- { côté, sens du dégradé, couleur du début (gauche ou bas), couleur de la fin (droite ou haut) }
  for _, d in ipairs({ { "LEFT", "HORIZONTAL", solid, clear }, { "RIGHT", "HORIZONTAL", clear, solid },
    { "TOP", "VERTICAL", clear, solid }, { "BOTTOM", "VERTICAL", solid, clear } }) do
    local t = m:CreateTexture(nil, "OVERLAY")
    if d[1] == "LEFT" or d[1] == "RIGHT" then
      t:SetPoint("TOP" .. d[1]); t:SetPoint("BOTTOM" .. d[1]); t:SetWidth(e)
    else
      t:SetPoint(d[1] .. "LEFT"); t:SetPoint(d[1] .. "RIGHT"); t:SetHeight(d[1] == "BOTTOM" and eb or e)
    end
    m.fadeSize[d[1]] = d[1] == "BOTTOM" and eb or e
    t:SetColorTexture(1, 1, 1, 1)
    local ok = solid and pcall(t.SetGradient, t, d[2], d[3], d[4])
    if ok then round(t); m.fades[#m.fades + 1] = t else t:Hide() end
  end
  return m
end

-- Un cadre : reload = relire le modèle (apparence, forme ou familier changé) ; sinon, seulement le garder affiché
local function update(key, reload)
  local spec = SPECS[key]
  local frame, ref, portrait = spec.parts()
  if not frame then return end
  -- En véhicule, les cadres montrent une autre unité : images fixes du jeu
  local on = ns:Opt(spec.opt) and not (UnitHasVehicleUI and UnitHasVehicleUI("player"))
  if on and spec.far and not inView(spec.unit) then on = false end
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
    model:ClearModel()
    model:SetUnit(spec.unit)
    -- Cadrage après le chargement de l'unité (comme oUF et ElvUI) : visage de face, caméra approchée
    model:SetPortraitZoom(1)
    model:SetCamDistanceScale(spec.cam or 1)
    model:SetPosition(0, 0, 0)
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
ns._TargetPortrait3D = function() return SPECS.target.model end

local ev = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_ENTERING_WORLD", "UNIT_PET", "UNIT_MODEL_CHANGED", "UNIT_PORTRAIT_UPDATE",
  "UNIT_ENTERED_VEHICLE", "UNIT_EXITED_VEHICLE", "PLAYER_TARGET_CHANGED", "PLAYER_FOCUS_CHANGED" }) do ev:RegisterEvent(e) end
ev:SetScript("OnEvent", function(_, event, unit)
  if event == "PLAYER_ENTERING_WORLD" then ns:UpdatePortrait3D(true) return end
  if event == "PLAYER_TARGET_CHANGED" then pcall(update, "target", true) return end
  if event == "PLAYER_FOCUS_CHANGED" then pcall(update, "focus", true) return end
  if not ns.isStr(unit) then return end -- valeur secrète : ignorée
  if event == "UNIT_PET" then
    -- Familier appelé, renvoyé ou changé
    if unit == "player" then pcall(update, "pet", true) end
  elseif event == "UNIT_ENTERED_VEHICLE" or event == "UNIT_EXITED_VEHICLE" then
    if unit == "player" then ns:UpdatePortrait3D(true) end
  else
    -- Image mise à jour par le jeu (aussi quand une cible lointaine arrive en vue) : modèle gardé, ou remis s'il
    -- était retiré ; apparence changée : modèle relu
    local key = BY_UNIT[unit]
    if key then pcall(update, key, event == "UNIT_MODEL_CHANGED") end
  end
end)
ns:UpdatePortrait3D(true)
end)
