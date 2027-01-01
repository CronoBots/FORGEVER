-- Relecture des captures du 01/01/2027 : titres avec une image, nombres à virgule, montures de la vallée d'Alterac,
-- bannière de ton camp, accueil sans bande estompée, « Familles » dans les captures
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Test" }
local fails = 0
local function check(l, ok, v) print((ok and "OK     " or "ÉCHEC  ") .. l .. ((not ok and v ~= nil) and (" · " .. tostring(v)) or "")); if not ok then fails = fails + 1 end end
InCombatLockdown = function() return false end
GetLocale = function() return "frFR" end
UnitFactionGroup = function() return "Horde", "Horde" end
local ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); FireEvent("PLAYER_ENTERING_WORLD"); RunTimers()

-- Un titre en capitales garde ses images et ses couleurs telles quelles
local coin = "|TInterface\\MoneyFrame\\UI-GoldIcon:12:12:2:0|t"
local up = ns.UpperFR("|cffFFD100à vendre|r 12" .. coin .. " |A:common-icon:12:12|a")
check("titre : image et dessin gardés tels quels", up:find(coin, 1, true) and up:find("|A:common-icon:12:12|a", 1, true), up)
check("titre : le texte en capitales, la couleur valable", up:find("À VENDRE", 1, true) and up:find("|cffffd100", 1, true) and up:find("|r", 1, true), up)

check("nombre à virgule, dans une couleur aussi", ns.Dec("|cff1eff00+5.8|r") == "|cff1eff00+5,8|r" and ns.Dec("+1.6 % Toucher") == "+1,6 % Toucher")
check("une version reste une version", ns.Dec("3.15.1") == "3.15.1")
check("sans texte : rien ne casse", ns.Dec(nil) == nil)
local lang = ns.LANG
ns.LANG = "en"; check("anglais : le point reste", ns.Dec("+1.6") == "+1.6"); ns.LANG = lang

-- Une monture gagnée à la réputation d'un camp n'est pas proposée à l'autre
local f = assert(io.open("FORGEVER/CollectionData.lua", "rb")); local src = f:read("a"); f:close()
check("Alterac : hurleur Loup-de-givre à la Horde, destrier Foudrepique à l'Alliance", src:find("23509|19029|H|", 1, true) and src:find("23510|19030|A|", 1, true))

check("bannière du PvP : celle de la Horde", ns.PVP_ICON == "INV_BannerPVP_01", ns.PVP_ICON)

-- L'accueil n'a pas de liste : aucune bande estompée sur ses raccourcis
ns:ShowHub("home"); RunTimers()
local hub = WFOHubFrame
hub.scrollFade.sync()
check("accueil : rien d'estompé en bas", not hub.scrollFade:IsShown())

-- Les captures ouvrent les familles, même si une autre page des familiers était ouverte
local src2 = assert(io.open("FORGEVER/Captures.lua", "rb")):read("a")
check("captures : « Familles » ouverte par son propre geste", src2:find('key == "pets" and ns._PetHome', 1, true) ~= nil and type(ns._PetHome) == "function", type(ns._PetHome))
if fails > 0 then print("LUA ERROR " .. fails .. " échec(s)") else print("RELECTURE DES CAPTURES OK") end
