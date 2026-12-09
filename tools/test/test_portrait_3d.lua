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

ns.opts.portrait3D = true
ns:UpdatePortrait3D(true)
local m = ns._Portrait3D()
check("modèle 3D créé et affiché", m and m:IsShown())
check("ton personnage, de face", m and rawget(m, "_SetUnit") == "player" and rawget(m, "_SetPortraitZoom") == 1)
check("sous l'anneau du cadre (niveau 4, l'anneau au niveau 5)", m and rawget(m, "_SetFrameLevel") == 4)
check("ne prend pas les clics : le cadre se clique comme avant", m and rawget(m, "_EnableMouse") == false)
check("tient dans le cercle (54 px pour une image de 60)", m and rawget(m, "_SetSize") == 54)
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

CreateFrame = realCreate
if fails > 0 then print("LUA ERROR " .. fails .. " échec(s)") os.exit(1) else print("OK portrait 3D") end
