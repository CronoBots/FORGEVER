-- Thème « Officiel » (19/12/2026 : « j'aime beaucoup le style officiel de la partie hauts faits… thème Officiel ») :
-- cadre métallique des fenêtres du jeu tout autour, fond de pierre du jeu, titres dorés ; caché sur les autres thèmes
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
local layout
NineSliceUtil = { ApplyLayoutByName = function(_, name) layout = name end }
C_Texture = C_Texture or {}
C_Texture.GetAtlasInfo = function(n) return n == "UI-Background-Rock-Brown" and { width = 256 } or nil end
ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
local fails = 0
local function check(label, ok, why) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why ~= nil) and (" · " .. tostring(why)) or "")); if not ok then fails = fails + 1 end end

ns:ShowHub("home")
local rock, metal = ns._HubOfficialArt()
check("autre thème : ni cadre métallique ni pierre", not rock and not metal)
ns.db.skin = "official"; ns:RebuildHub()
rock, metal = ns._HubOfficialArt()
check("officiel : le cadre métallique des fenêtres du jeu", metal and metal:IsShown() and layout == "ButtonFrameTemplateNoPortrait", layout)
check("officiel : le fond de pierre du jeu", rock and rock:IsShown())
check("officiel : titres dorés", ns.Theme.skin().title[1] == 1 and ns.Theme.skin().title[2] == 0.82)
ns.db.skin = "polar"; ns:RebuildHub()
check("retour à Polaire : cadre et pierre cachés", not metal:IsShown() and not rock:IsShown())
-- Dessin absent du jeu : le thème sans lui, sans erreur
ns.db.skin = "official"; ns:RebuildHub()
check("de nouveau officiel : tout revient", metal:IsShown() and rock:IsShown())
ns.db.skin = "polar"

if fails > 0 then error(fails .. " échec(s)") end
print("OK thème officiel")
