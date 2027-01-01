-- Familiers, fiche à droite : le modèle 3D même quand la scène du jeu refuse (capture du 22/12/2026)
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Test" }
local models, oCF = {}, CreateFrame
CreateFrame = function(kind, ...)
  local f = oCF(kind, ...)
  if kind == "PlayerModel" then models[#models + 1] = f; rawset(f, "SetDisplayInfo", function(s, id) rawset(s, "_disp", id) end) end
  return f
end
ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
local fails = 0
local function check(l, ok, v) print((ok and "OK     " or "ÉCHEC  ") .. l .. (v ~= nil and ("  · " .. tostring(v)) or "")); if not ok then fails = fails + 1 end end
ns.SetScenePet = function() return nil end
ns:ShowHub("pets"); ns._PetOpenFamily("Cat"); RunTimers()
local function card() for _, r in ipairs(WFOHubFrame.rows) do local x = r:IsShown() and rawget(r, "cardF") and rawget(r.cardF, "pet"); if x and x.want and r.cardF:IsShown() then return x end end end
local x = card()
check("carte de bête à l'écran, son portrait en attendant", x and x.face:IsShown() and not x.on)
ns._PetTick()
local m = x.model
check("scène refusée : le modèle simple charge l'apparence", type(m) == "table" and (rawget(m, "_disp") or 0) > 0)
m._scripts.OnModelLoaded(m); ns._PetTick()
check("modèle arrivé : il remplace le portrait dans la carte", x.on and x.stage:IsShown() and not x.face:IsShown() and ns.db.pet3D == "modele")
check("scène du familier : celle qui existe dans Forever", ns.PET_SCENE == 7)
check("fiche à droite : plus de modèle", rawget(ns._EXTRA_VIEWS.petSheet, "stage") == nil)
-- Scène acceptée : cadrée d'après la taille de la bête
local got = {}
local actor = { GetActiveBoundingBox = function() return -3, -1, 0, 3, 1, 1.5 end, SetUseCenterForOrigin = function() end, SetPosition = function() end, SetScale = function(_, k) got.k = k end }
local cam = {}; for _, k in ipairs({ "SetTarget", "SetMinZoomDistance", "SetMaxZoomDistance", "SetZoomDistance", "SnapAllInterpolatedValues" }) do cam[k] = function() end end
ns.SetScenePet = function(ms, _, _, _, done) ms.GetActiveCamera = function() return cam end; ms.GetCameraFieldOfView = function() return 0.9 end; done(actor); return actor end
x.has = false; ns._PetTick(); ns._PetTick()
check("scène acceptée : la bête à l'échelle du cadre", x.on and got.k and got.k > 0, got.k)
-- Une bête deux fois plus longue : plus petite ; la longueur tient toujours dans la largeur
local k1, k2 = ns._PetFit(3, 1, 1.5, 160, 124, 0.9), ns._PetFit(6, 1, 1.5, 160, 124, 0.9)
check("bête longue : réduite pour tenir entière", k2 < k1)
local hh = 10 * math.tan(0.9 / math.sqrt(1 + (160 / 124) ^ 2) / 2)
check("… et jamais plus large que le cadre", k2 * math.sqrt(37) / 2 < hh * 160 / 124)
if fails > 0 then print("LUA ERROR " .. fails .. " échec(s)") end
