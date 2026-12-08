-- Minimap : deux boutons séparés, « Mon personnage » (icône de la classe) et « Guilde » (tabard), chacun avec son réglage, sa
-- place et son clic ; seulement ceux dont le dossier est chargé
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
ns = LoadAddon("WowForeverOptimizer")
FireEvent("ADDON_LOADED", "WowForeverOptimizer"); FireEvent("PLAYER_LOGIN"); RunTimers()
local fails = 0
local function check(label, ok) print((ok and "OK     " or "ÉCHEC  ") .. label); if not ok then fails = fails + 1 end end

ns:InitMinimap()
local P, G = WFOMinimapButton, WFOMinimapGuildButton
check("deux boutons : personnage et guilde", P ~= nil and G ~= nil and P ~= G)
check("mode Tout : les deux affichés", ns:UsageMode() == "all" and P:IsShown() and G:IsShown())
check("places séparées (guilde 30° plus loin au départ)", ns.db.minimap.angle == 210 and ns.db.minimapGuild.angle == 240)
check("réglages par défaut : les deux cochés", ns:Opt("minimap") == true and ns:Opt("minimapGuild") == true)

-- Clics : chacun ouvre sa partie, un second clic referme
G._scripts.OnClick(G, "LeftButton")
local hub = WFOHubFrame
check("clic sur le bouton guilde : espace guilde", hub:IsShown() and hub.page == "guild")
P._scripts.OnClick(P, "LeftButton")
check("clic sur le bouton personnage depuis la guilde : Mon personnage (sans fermer)", hub:IsShown() and hub.page == "home")
P._scripts.OnClick(P, "LeftButton")
check("nouveau clic sur le bouton personnage : fenêtre fermée", not hub:IsShown())
ns:ShowHub("upgrades"); hub:Hide()
P._scripts.OnClick(P, "LeftButton")
check("bouton personnage : rouvre la dernière page de Mon personnage", hub:IsShown() and hub.page == "upgrades")
G._scripts.OnClick(G, "LeftButton")
G._scripts.OnClick(G, "LeftButton")
check("bouton guilde : second clic, fenêtre fermée", not hub:IsShown())

-- Deux côtés séparés : aucun lien de l'un vers l'autre dans la fenêtre
ns:ShowHub("home")
check("menu Mon personnage : plus d'entrée « Guilde »", hub.navButtons.guild == nil and hub.navButtons.upgrades ~= nil and not hub.navGuild)
ns:ShowHub("guild")
check("menu de la guilde : plus d'entrée « Mon personnage »", hub.navGuild and hub.navButtons.home == nil and hub.navButtons["g:crafts"] ~= nil)
check("côté guilde : en-tête « Forever Guilde », sans bouton de spé", hub.specButton:IsShown() == false)
ns:ShowHub("settings")
check("réglages ouverts depuis la guilde : le menu de la guilde reste", hub.page == "settings" and hub.navGuild)
G._scripts.OnClick(G, "LeftButton")
check("bouton guilde depuis ses réglages : fenêtre fermée", not hub:IsShown())
ns:ShowHub("guild"); hub.gtab = "overview"
hub.searchBox._scripts.OnTextChanged(hub.searchBox, true)
hub.searchBox:SetText("Thrallia")
local okS = pcall(function() hub.searchBox._scripts.OnEnterPressed(hub.searchBox) end)
ns:ShowHub("guild")
check("recherche depuis la guilde : reste dans la guilde", hub.page == "guild" and hub.navGuild)
P._scripts.OnClick(P, "LeftButton")
check("bouton personnage depuis la guilde : dernière page de Mon personnage, menu normal", hub.page == "home" and not hub.navGuild)
hub:Hide()

-- Infobulles
local lines = {}
local oldAdd = ns.TrAdd
ns.TrAdd = function(_, t) lines[#lines + 1] = t end
G._scripts.OnEnter(G)
local tipG = table.concat(lines, " | ")
lines = {}
P._scripts.OnEnter(P)
local tipP = table.concat(lines, " | ")
ns.TrAdd = oldAdd
print("  guilde :", tipG)
print("  perso :", tipP)
check("infobulle guilde : nom de la guilde, clic = espace guilde", tipG:find("Les Forever", 1, true) and tipG:find("Clic gauche : espace guilde", 1, true))
check("infobulle personnage : « Mon personnage »", tipP:find("Mon personnage", 1, true) ~= nil)

-- Réglages séparés
ns.opts.minimapGuild = false; ns:UpdateMinimapButton()
check("bouton guilde décoché : seul le bouton personnage reste", P:IsShown() and not G:IsShown())
ns.opts.minimapGuild = true
SlashCmdList.WFOPTIMIZER("minimap guilde")
check("/wfo minimap guilde : bouton guilde caché", not G:IsShown() and P:IsShown())
SlashCmdList.WFOPTIMIZER("minimap guilde")
SlashCmdList.WFOPTIMIZER("minimap")
check("/wfo minimap : bouton personnage caché, guilde revenu", not P:IsShown() and G:IsShown())
SlashCmdList.WFOPTIMIZER("minimap")

-- Modes : seulement les boutons des dossiers chargés
local realMode = ns.UsageMode
ns.UsageMode = function() return "guild" end; ns:UpdateMinimapButton()
check("Guilde seulement : bouton guilde seul", G:IsShown() and not P:IsShown())
ns.UsageMode = function() return "gear" end; ns:UpdateMinimapButton()
check("Mon personnage seulement : bouton personnage seul", P:IsShown() and not G:IsShown())
ns.UsageMode = realMode; ns:UpdateMinimapButton()

-- Icône du bouton personnage : celle de la classe du personnage (icône du jeu arrondie, lisible en petit), plus le
-- logo de l'addon (texte illisible dans le petit cercle)
local path, square = ns.PersoMinimapIcon()
check("bouton personnage : icône de la classe (chasseur), arrondie comme le tabard", path:find("ClassIcon_Hunter$") ~= nil and square == true)
PLAYER.class = "MAGE"
check("autre personnage (mage) : son icône", (ns.PersoMinimapIcon()):find("ClassIcon_Mage$") ~= nil)
GetFileIDFromPath = function() return nil end
check("icône absente du jeu : logo de l'addon", ns.PersoMinimapIcon() == ns.LOGO)
GetFileIDFromPath = nil
PLAYER.class = "HUNTER"

if fails > 0 then print("LUA ERROR " .. fails .. " échec(s)") os.exit(1) else print("MINIMAP OK") end
