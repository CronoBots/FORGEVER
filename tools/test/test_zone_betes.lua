-- Contour de la zone d'une bête sur la carte (20/12/2026, relecture de OneForAll : « Oui ») : posé avec le repère de
-- la page Familiers, seulement sur la carte de la bête
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
local ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
local fails = 0
local function check(label, c, why) print((c and "OK     " or "ÉCHEC  ") .. label .. ((not c and why ~= nil) and (" · " .. tostring(why)) or "")); if not c then fails = fails + 1 end end
local n = 0
for _ in pairs(ns.PET_AREAS or {}) do n = n + 1 end
check("plus de 400 bêtes avec leur zone", n >= 400, n)
check("ns.ShowPetArea existe", type(ns.ShowPetArea) == "function")
local ok, shown = pcall(ns.ShowPetArea, 30, 1429, 30.0, 60.0)
check("bête 30 (Forêt d'Elwynn) : contour montré", ok and shown == true, tostring(shown))
local a = ns._PetArea()
check("… un contour d'au moins 3 points", a and a.polys[1] and #a.polys[1] >= 6)
local _, two = pcall(ns.ShowPetArea, 118, 1429, 70, 64)
check("bête 118 : deux zones", two and #ns._PetArea().polys == 2)
local _, wrong = pcall(ns.ShowPetArea, 30, 1411, 30, 60)
check("autre carte : pas de contour", wrong == false and ns._PetArea() == nil)
check("bête inconnue : pas de contour", ns.ShowPetArea(1, 1429, 1, 1) == false)
print(fails == 0 and "TOUT OK" or (fails .. " ÉCHEC(S)"))
os.exit(fails == 0 and 0 or 1)
