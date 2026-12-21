-- Style Battle.net sur tout l'addon (21/12/2026 : « Il faut modifier tout l'addon pour avoir le style battlenet », puis
-- « Continue le style battlenet sur les petites fenêtres » et « Tu fais tout cela 100% pro ») : un seul thème plat, accent
-- bleu, boutons pleins, titres de section en petites majuscules grises, petites fenêtres sans dessin de pierre ni bordure
-- d'infobulle.
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
WFO_DB = { optsV = 14, opts = {}, usageMode = "all" }
ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
local fails = 0
local function check(l, ok, v) print((ok and "OK     " or "ÉCHEC  ") .. l .. ((not ok and v ~= nil) and (" · " .. tostring(v)) or "")); if not ok then fails = fails + 1 end end

local T = ns.Theme
local sk = T.skin()
check("un seul thème, Battle.net, plat et sans étoiles", sk.label == "Battle.net" and sk.flat and sk.artA == 0)
check("accent bleu vif", sk.accent[3] > 0.9 and sk.accent[1] < 0.2)

-- Titres de section : majuscules avec accents, codes de couleur intacts
check("majuscules françaises", ns.UpperFR("Réputations à faire") == "RÉPUTATIONS À FAIRE", ns.UpperFR("Réputations à faire"))
check("codes de couleur gardés", ns.UpperFR("a |cffff0000b|r") == "A |cffff0000B|r", ns.UpperFR("a |cffff0000b|r"))

-- La fenêtre s'ouvre, ses pages se dessinent sans erreur
ns:ShowHub("home"); RunTimers()
check("fenêtre principale ouverte", ns:IsHubShown() ~= false)

-- Petites fenêtres : les outils du style ne cassent rien, même sur des cadres sans dessin du jeu
local f = CreateFrame("Frame", "WFOTestBnet", UIParent)
check("window() sans erreur", pcall(T.window, f, f:CreateFontString()))
check("window() marque la fenêtre", rawget(f, "bnet") == true)
local b = CreateFrame("Button", nil, f)
check("button() sans erreur", pcall(T.button, b, true))
check("panel() sans backdrop : rien à faire", pcall(T.panel, CreateFrame("Frame", nil, f)))

-- Les fenêtres qui s'en servent s'ouvrent
check("guide des améliorations", pcall(ns.ShowGuide, ns, "quest"))
-- (le dernier onglet dépassait du bord droit de la fenêtre)
local tw, n = 0, 0
for _, tb in pairs(WFOGuideFrame.tabs) do tw = tw + (tb:GetSize()); n = n + 1 end
check("guide : les sept onglets tiennent entre les marges", n == 7 and 14 + tw + 4 * (n - 1) <= 560 - 14, tw)
check("fenêtre d'export", pcall(function() if ns.ShowExport then ns:ShowExport("x", "titre") end end))

if fails > 0 then print("LUA ERROR " .. fails .. " échec(s)") end
