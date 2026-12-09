-- Portraits 3D des cadres (personnage, familier, cible) retirés après la 3.9.5, à la demande (09/12/2026 : rendu
-- jugé moins bon, « gros bug de cible ») : plus de module, plus de réglages, réglages d'un joueur de la 3.9.5
-- effacés ; les cadres du jeu gardent leur image d'origine.
dofile("tools/test/wowmock.lua")
local fails = 0
local function check(label, ok) print((ok and "OK     " or "ÉCHEC  ") .. label); if not ok then fails = fails + 1 end end

-- Cadres du jeu (interface Forever) : image ronde du personnage, du familier, de la cible et de la focalisation
local alphas = {}
local function portrait(name)
  return { SetAlpha = function(_, a) alphas[#alphas + 1] = name .. "=" .. tostring(a) end, GetWidth = function() return 60 end }
end
PlayerFrame = CreateFrame("Frame", "PlayerFrame")
PlayerFrame.PlayerFrameContainer = CreateFrame("Frame")
PlayerFrame.PlayerFrameContainer.PlayerPortrait = portrait("joueur")
PetFrame = CreateFrame("Frame", "PetFrame"); rawset(PetFrame, "Portrait", portrait("familier"))
for _, n in ipairs({ "TargetFrame", "FocusFrame" }) do
  local f = CreateFrame("Frame", n)
  f.TargetFrameContainer = CreateFrame("Frame"); rawset(f.TargetFrameContainer, "Portrait", portrait(n))
  _G[n] = f
end
local frames = { [PlayerFrame] = true, [PlayerFrame.PlayerFrameContainer] = true, [PetFrame] = true,
  [TargetFrame] = true, [TargetFrame.TargetFrameContainer] = true, [FocusFrame] = true, [FocusFrame.TargetFrameContainer] = true }
-- Modèles 3D posés sur ces cadres (les autres, hors écran, servent ailleurs : reconnaissance des PNJ, essai de l'API)
local models = 0
local realCreate = CreateFrame
CreateFrame = function(kind, name, parent, ...)
  if (kind == "PlayerModel" or kind == "ModelScene") and frames[parent] then models = models + 1 end
  return realCreate(kind, name, parent, ...)
end

-- Joueur qui avait la 3.9.5 : ses trois réglages de portrait sont dans la sauvegarde
WFO_DB = { usageMode = "all", notesSeen = "3.9.5", opts = { portrait3D = true, petPortrait3D = false, targetPortrait3D = true, minimap = true } }
local ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); FireEvent("PLAYER_ENTERING_WORLD"); RunTimers()

check("module retiré : plus de portraits 3D", ns.UpdatePortrait3D == nil and ns._Portrait3D == nil)
check("fichier retiré du .toc et du dossier", not io.open("FORGEVER/FORGEVER.toc"):read("a"):find("Portrait3D", 1, true)
  and io.open("FORGEVER/Portrait3D.lua") == nil)
FireEvent("PLAYER_TARGET_CHANGED"); FireEvent("UNIT_PET", "player"); FireEvent("UNIT_PORTRAIT_UPDATE", "target"); RunTimers()
check("aucun modèle 3D sur les cadres du personnage, du familier ni de la cible", models == 0)
check("leur image d'origine n'est jamais masquée", #alphas == 0)
local o = WFO_DB.opts
check("réglages de la 3.9.5 effacés, les autres gardés", o.portrait3D == nil and o.petPortrait3D == nil and o.targetPortrait3D == nil and o.minimap == true)
check("plus de valeur par défaut", ns.DEFAULT_OPTS.portrait3D == nil and ns.DEFAULT_OPTS.petPortrait3D == nil and ns.DEFAULT_OPTS.targetPortrait3D == nil)

ns:ShowHub("settings")
local keys = {}
for _, r in ipairs(WFOHubFrame.rows) do if r._shown and not r.isHead and r.data and r.data.key then keys[r.data.key] = true end end
check("réglages : plus de lignes « Portrait 3D »", not keys["opt:portrait3D"] and not keys["opt:petPortrait3D"] and not keys["opt:targetPortrait3D"]
  and keys["opt:minimap"] == true)
if fails > 0 then print("LUA ERROR " .. fails .. " échec(s)") os.exit(1) else print("OK portraits 3D retirés") end
