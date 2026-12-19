-- Minimap : un seul bouton FORGEVER (demandé le 19/12/2026 : « un seul bouton sur la minicarte »). Clic : la fenêtre,
-- sur la dernière section vue (Personnage, Guilde, Hauts faits) ; second clic : fermée ; clic droit : les réglages.
-- En haut de la fenêtre, une rangée de sections, seulement celles qui sont utilisées.
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
local fails = 0
local function check(label, ok, info) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and info ~= nil) and (" · " .. tostring(info)) or "")); if not ok then fails = fails + 1 end end
local function clean(t) return (tostring(t or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end

ns:InitMinimap()
local P = WFOMinimapButton
check("un seul bouton", P ~= nil and WFOMinimapGuildButton == nil and P:IsShown())
check("réglage par défaut : coché", ns:Opt("minimap") == true)

-- Clics : ouvre, referme, rouvre là où on était
P._scripts.OnClick(P, "LeftButton")
local hub = WFOHubFrame
check("clic : la fenêtre s'ouvre", hub:IsShown())
P._scripts.OnClick(P, "LeftButton")
check("second clic : fermée", not hub:IsShown())
ns:ShowHub("upgrades"); hub:Hide()
P._scripts.OnClick(P, "LeftButton")
check("rouverte sur la dernière page vue", hub:IsShown() and hub.page == "upgrades")
ns:ShowHub("guild"); hub:Hide()
P._scripts.OnClick(P, "LeftButton")
check("rouverte côté guilde si on y était", hub:IsShown() and hub.page == "guild" and hub.navGuild)
hub:Hide()
P._scripts.OnClick(P, "RightButton")
check("clic droit : une seule page Réglages", hub:IsShown() and hub.page == "settings" and clean(hub.pageTitle._text) == "Réglages")

-- Sections en haut : Personnage, Guilde et Hauts faits (modules chargés)
local secs = ns._HubSections()
local names = {}
for _, s in ipairs(secs) do names[#names + 1] = s.label end
check("sections : Personnage, Guilde, Hauts faits", table.concat(names, " | ") == "Personnage | Guilde | Hauts faits", table.concat(names, " | "))
check("onglets affichés", hub.sections.perso and hub.sections.perso:IsShown() and hub.sections.guild and hub.sections.guild:IsShown())
hub.sections.guild._scripts.OnClick(hub.sections.guild, "LeftButton")
check("onglet Guilde : la guilde, son menu", hub.page == "guild" and hub.navGuild and hub.sections.guild.active)
hub.sections.perso._scripts.OnClick(hub.sections.perso, "LeftButton")
check("onglet Personnage : dernière page du personnage", hub.page == "upgrades" and not hub.navGuild and hub.sections.perso.active)
hub:Hide()

-- Infobulle
local lines = {}
local oldAdd = ns.TrAdd
ns.TrAdd = function(_, t) lines[#lines + 1] = t end
P._scripts.OnEnter(P)
ns.TrAdd = oldAdd
local tip = table.concat(lines, " | ")
print("  infobulle :", tip)
check("infobulle : FORGEVER, clic = la fenêtre, clic droit = réglages", tip:find("FORGEVER", 1, true) and tip:find("la fenêtre FORGEVER", 1, true) and tip:find("Clic droit : réglages", 1, true))

-- Réglage
SlashCmdList.WFOPTIMIZER("minimap")
check("/wfo minimap : bouton caché", not P:IsShown())
SlashCmdList.WFOPTIMIZER("minimap")
check("/wfo minimap : revenu", P:IsShown())

-- Guilde seulement : plus de section Personnage ; sans le module Hauts faits, une seule section : la rangée disparaît
local realMode = ns.UsageMode
ns.UsageMode = function() return "guild" end
ns:ShowHub("guild")
names = {}
for _, s in ipairs(ns._HubSections()) do names[#names + 1] = s.label end
check("guilde seulement : Guilde et Hauts faits", table.concat(names, " | ") == "Guilde | Hauts faits", table.concat(names, " | "))
local PF = ns.HubEnv.PAGE_FUNCS
local achPage = PF.achievements
PF.achievements = nil
ns:ShowHub("guild")
check("une seule section : pas de rangée", #ns._HubSections() == 1 and not hub.sections.guild:IsShown() and not hub.sections.perso:IsShown())
PF.achievements = achPage
ns.UsageMode = realMode; hub:Hide()

-- Icône : celle de la classe du personnage
local path, square = ns.PersoMinimapIcon()
check("icône de la classe (chasseur), arrondie", path:find("ClassIcon_Hunter$") ~= nil and square == true)
PLAYER.class = "MAGE"
check("autre personnage (mage) : son icône", (ns.PersoMinimapIcon()):find("ClassIcon_Mage$") ~= nil)
GetFileIDFromPath = function() return nil end
check("icône absente du jeu : logo de l'addon", ns.PersoMinimapIcon() == ns.LOGO)
GetFileIDFromPath = nil
PLAYER.class = "HUNTER"

if fails > 0 then print("LUA ERROR " .. fails .. " échec(s)") os.exit(1) else print("MINIMAP OK") end
