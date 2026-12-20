-- Thème « Officiel » (19/12/2026 : « j'aime beaucoup le style officiel de la partie hauts faits… thème Officiel ») :
-- cadre métallique des fenêtres du jeu tout autour, fond de pierre du jeu, titres dorés ; caché sur les autres thèmes.
-- 20/12/2026 (« exactement le même que les fenêtres officielles ») : barre de titre, croix rouge, boutons rouges du jeu,
-- page en zone intérieure du jeu, police du jeu
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
local layout
NineSliceUtil = { ApplyLayoutByName = function(_, name) layout = name end }
C_Texture = C_Texture or {}
C_Texture.GetAtlasInfo = function(n) return n == "UI-Background-Rock-Brown" and { width = 256 } or nil end
GameFontNormal = setmetatable({ GetFont = function() return "Fonts\\FRIZQT__.TTF", 12, "" end }, { __index = MockFrame })
ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
local fails = 0
local function check(label, ok, why) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why ~= nil) and (" · " .. tostring(why)) or "")); if not ok then fails = fails + 1 end end

ns:ShowHub("home")
local rock, metal = ns._HubOfficialArt()
check("autre thème : ni cadre métallique ni pierre", not rock and not metal)
ns.db.skin = "official"; ns:RebuildHub()
rock, metal = ns._HubOfficialArt()
check("officiel : le cadre métallique des fenêtres du jeu", metal and ns._Off.frame and ns._Off.frame:IsShown() and layout == "ButtonFrameTemplateNoPortrait", layout)
check("officiel : le fond de pierre du jeu", rock and rock:IsShown())
check("officiel : titres dorés", ns.Theme.skin().title[1] == 1 and ns.Theme.skin().title[2] == 0.82)
local _, _, title, close = ns._HubOfficialArt()
check("officiel : titre FORGEVER dans la barre de titre du jeu", title and title:GetText() == "FORGEVER", title and title:GetText())
check("officiel : croix rouge du jeu", close ~= nil)
check("officiel : police du jeu", ns._Off.font ~= nil)
-- Bouton de l'addon : le bouton rouge du jeu dessous
local okB = ns._GameButton({ text = CreateFrame("Frame"):CreateFontString(), box = { SetShown = function() end }, line = { Hide = function() end },
  hover = false, active = false, disabled = false, GetFrameLevel = function() return 1 end, SetAlpha = function() end }, false) == false
check("autre bouton : dessin de l'addon", okB)
ns.db.skin = "polar"; ns:RebuildHub()
check("retour à Polaire : cadre et pierre cachés", not ns._Off.frame:IsShown() and not rock:IsShown())
check("retour à Polaire : police de l'addon", ns._Off.font == nil)
-- Dessin absent du jeu : le thème sans lui, sans erreur
ns.db.skin = "official"; ns:RebuildHub()
check("de nouveau officiel : tout revient", ns._Off.frame:IsShown() and rock:IsShown())
ns.db.skin = "polar"

if fails > 0 then error(fails .. " échec(s)") end
print("OK thème officiel")
