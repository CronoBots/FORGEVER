-- Minimap : un seul bouton FORGEVER (demandé le 19/12/2026 : « un seul bouton sur la minicarte »). Clic : la fenêtre,
-- sur la dernière section vue (personnage, guilde) ; second clic : fermée ; clic droit : les réglages.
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

-- Sections en haut : le personnage (son nom) et la guilde ; les hauts faits sont dans le menu du personnage
local secs = ns._HubSections()
local names = {}
for _, s in ipairs(secs) do names[#names + 1] = s.label end
check("sections : le personnage (son nom), Guilde", #names == 2 and names[2] == "Guilde" and names[1] ~= "Hauts faits" and names[1] ~= "", table.concat(names, " | "))
-- (21/12/2026 : plus de bascule dans l'en-tête, personnage et guilde dans le même menu à gauche)
local anyTab = false
for _, b in pairs(hub.sections) do if b:IsShown() then anyTab = true end end
ns:ShowHub("upgrades")
local gh = hub.topNav.heads.guild
check("plus de bascule dans l'en-tête ; la guilde repliée à son titre dans le menu", not anyTab and hub.navButtons.upgrades ~= nil and hub.navButtons["g:members"] == nil and gh and gh:IsShown())
gh._scripts.OnClick(gh, "LeftButton")
check("titre de la guilde : sa page, son groupe déplié, celui du personnage replié", hub.page == "guild" and hub.navGuild and hub.navButtons["g:members"] ~= nil and hub.navButtons.upgrades == nil)
local ph = hub.topNav.heads.perso
ph._scripts.OnClick(ph, "LeftButton")
hub.navButtons.upgrades._scripts.OnClick(hub.navButtons.upgrades, "LeftButton")
check("entrée du personnage : sa page", hub.page == "upgrades" and not hub.navGuild)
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

-- Guilde seulement : une seule section, la rangée disparaît
local realMode = ns.UsageMode
ns.UsageMode = function() return "guild" end
ns:ShowHub("guild")
names = {}
for _, s in ipairs(ns._HubSections()) do names[#names + 1] = s.label end
check("une seule section : pas de rangée", table.concat(names, " | ") == "Guilde" and not (rawget(hub.sections, "guild") and hub.sections.guild:IsShown()), table.concat(names, " | "))
ns.UsageMode = realMode; hub:Hide()

-- Icône : le logo FORGEVER, quelle que soit la classe
local path, square = ns.PersoMinimapIcon()
check("icône : le logo", path == ns.LOGO and square == false)
local mb = WFOMinimapButton
check("bouton de la minicarte : le globe du logo dans l'anneau du jeu", mb and mb.iconFile == ns.LOGO_GLOBE, mb and tostring(mb.iconFile))
-- Placement des icônes voisines : fond sombre du jeu sous le logo, dans le trou de l'anneau
check("logo calé sur le fond du jeu, dans le trou de l'anneau", mb.bg ~= nil and mb.icon ~= nil)
-- Sections de la fenêtre : la classe du personnage, le tabard blanc de la guilde
local icons = {}
for _, s in ipairs(ns._HubSections()) do icons[s.key] = s.icon end
check("section du personnage : icône de sa classe", ns.isStr(icons.perso) and icons.perso:find("ClassIcon_Hunter$") ~= nil, tostring(icons.perso))
check("section guilde : le tabard blanc", icons.guild == ns.GUILD_ICON, tostring(icons.guild))
GetFileIDFromPath = function() return nil end
check("icône de classe absente du jeu : le logo", ns.ClassIcon() == ns.LOGO)
GetFileIDFromPath = nil

if fails > 0 then print("LUA ERROR " .. fails .. " échec(s)") os.exit(1) else print("MINIMAP OK") end
