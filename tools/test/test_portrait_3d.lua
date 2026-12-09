-- Portrait 3D (demandé le 09/12/2026) : ton visage en 3D, animé, à la place de l'image fixe du cadre de ton
-- personnage ; le modèle passe sous l'anneau du cadre, l'image fixe devient transparente ; réglage « portrait3D »
dofile("tools/test/test_drakotan.lua")
local fails = 0
local function check(label, ok) print((ok and "OK     " or "ÉCHEC  ") .. label); if not ok then fails = fails + 1 end end

-- Cadre du joueur de Forever : PlayerFrame.PlayerFrameContainer.PlayerPortrait (image ronde de 60 px)
local pf = CreateFrame("Button", "PlayerFrame", UIParent)
local cont = CreateFrame("Frame", nil, pf)
local portrait = cont:CreateTexture(nil, "BACKGROUND")
pf.PlayerFrameContainer, cont.PlayerPortrait = cont, portrait
rawset(cont, "GetFrameLevel", function() return 5 end)
rawset(portrait, "SetAlpha", function(self, a) rawset(self, "_a", a) end)

-- Le modèle n'existe pas encore : on enregistre ce qu'on lui demande dès sa création
local calls = {}
local realCreate = CreateFrame
CreateFrame = function(kind, ...)
  local f = realCreate(kind, ...)
  if kind == "PlayerModel" then
    for _, m in ipairs({ "SetUnit", "SetPortraitZoom", "SetFrameLevel", "EnableMouse", "SetSize", "ClearModel" }) do
      rawset(f, m, function(_, v) calls[#calls + 1] = m; rawset(f, "_" .. m, v) end)
    end
  end
  return f
end

CreateColor = CreateColor or function(r, g, b, a) return { r = r, g = g, b = b, a = a } end -- (fonction du jeu)
ns.opts.portrait3D = true
ns:UpdatePortrait3D(true)
local m = ns._Portrait3D()
check("modèle 3D créé et affiché", m and m:IsShown())
check("ton personnage, de face", m and rawget(m, "_SetUnit") == "player" and rawget(m, "_SetPortraitZoom") == 1)
check("sous l'anneau du cadre (niveau 4, l'anneau au niveau 5)", m and rawget(m, "_SetFrameLevel") == 4)
check("ne prend pas les clics : le cadre se clique comme avant", m and rawget(m, "_EnableMouse") == false)
check("coins sous l'anneau : 51 px pour une image de 60 (à 60 et à 54, ils débordaient)", m and rawget(m, "_SetSize") == 51)
check("bords du carré fondus dans le fond (4 dégradés, par-dessus le visage, dans le cercle)", m and type(m.fades) == "table" and #m.fades == 4)
check("image fixe transparente", rawget(portrait, "_a") == 0)
check("fond rond derrière le visage", m and m.bg ~= nil)

-- Simple mise à jour de l'image par le jeu : le modèle n'est pas rechargé (pas de clignotement)
calls = {}
FireEvent("UNIT_PORTRAIT_UPDATE", "player")
local reloaded = false
for _, c in ipairs(calls) do if c == "SetUnit" then reloaded = true end end
check("image du jeu mise à jour : modèle gardé tel quel", not reloaded and rawget(portrait, "_a") == 0)
-- Apparence changée (forme, casque) : modèle relu
calls = {}
FireEvent("UNIT_MODEL_CHANGED", "player")
reloaded = false
for _, c in ipairs(calls) do if c == "SetUnit" then reloaded = true end end
check("apparence changée : modèle relu", reloaded)
-- Autre unité : rien
calls = {}
FireEvent("UNIT_MODEL_CHANGED", "target")
check("autre unité : rien", #calls == 0)

-- Réglage coupé : l'image fixe revient
ns.opts.portrait3D = false
ns.OptionsChanged()
check("réglage coupé : modèle caché, image fixe revenue", not m:IsShown() and rawget(portrait, "_a") == 1)
ns.opts.portrait3D = true
ns.OptionsChanged()
check("réglage remis : visage 3D de nouveau", m:IsShown() and rawget(portrait, "_a") == 0)
check("activé par défaut, section Interface", ns.DEFAULT_OPTS.portrait3D == true)

-- Familier (demandé le 09/12/2026) : PetFrame porte lui-même l'image ronde (37 px) et l'anneau ; réglage à part
local pet = CreateFrame("Button", "PetFrame", pf)
local pp = pet:CreateTexture(nil, "BACKGROUND")
rawset(pet, "Portrait", pp)
rawset(pet, "GetFrameLevel", function() return 3 end)
rawset(pp, "SetAlpha", function(self, a) rawset(self, "_a", a) end)
rawset(pp, "GetWidth", function() return 37 end)
ns.opts.petPortrait3D = true
calls = {}
FireEvent("UNIT_PET", "player")
local pm = ns._PetPortrait3D()
check("familier : modèle 3D de ton familier", pm and pm:IsShown() and rawget(pm, "_SetUnit") == "pet" and pm ~= m)
check("familier : sous son cadre, donc sous l'anneau (niveau 2, cadre au niveau 3)", pm and rawget(pm, "_SetFrameLevel") == 2)
check("familier : coins sous son anneau plus fin (30 px pour 37)", pm and rawget(pm, "_SetSize") == 30 and #pm.fades == 4)
check("familier : image fixe transparente, clics laissés au cadre", rawget(pp, "_a") == 0 and rawget(pm, "_EnableMouse") == false)
calls = {}
FireEvent("UNIT_MODEL_CHANGED", "pet")
check("familier changé d'apparence : son modèle seul est relu", #calls > 0 and rawget(m, "_SetUnit") == "player")
-- Réglages séparés : familier coupé, ton portrait reste
ns.opts.petPortrait3D = false
ns.OptionsChanged()
check("familier coupé seul : son image fixe revient, ton visage 3D reste", not pm:IsShown() and rawget(pp, "_a") == 1
  and m:IsShown() and rawget(portrait, "_a") == 0)
ns.opts.petPortrait3D = true
ns.OptionsChanged()
check("familier remis", pm:IsShown() and rawget(pp, "_a") == 0)
check("familier : activé par défaut", ns.DEFAULT_OPTS.petPortrait3D == true)

CreateFrame = realCreate
if fails > 0 then print("LUA ERROR " .. fails .. " échec(s)") os.exit(1) else print("OK portraits 3D du personnage et du familier") end
