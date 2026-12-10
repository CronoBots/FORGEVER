-- En-tête côté guilde : le nom de la guilde à la place de « Forever Guilde », son tabard à la place du logo, ton
-- personnage et ton rang dessous (le nom de la guilde n'est plus répété) ; titre de la page = onglet actif.
-- Côté « Mon personnage » : « FORGEVER » et le logo de l'addon.
dofile("tools/test/wowmock.lua")
-- (texture gardée : emblème affiché)
MockFrame.SetTexture = function(self, t) rawset(self, "_tex", t) end
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
-- Tabard de la guilde (C_GuildInfo.GetGuildTabardInfo) : couleurs (ColorMixin) et fichier de l'emblème
local function color(r, g, b) return { GetRGB = function() return r, g, b end } end
C_GuildInfo = C_GuildInfo or {}
C_GuildInfo.GetGuildTabardInfo = function(unit)
  return { backgroundColor = color(0.1, 0.2, 0.6), borderColor = color(0.9, 0.8, 0.1), emblemColor = color(1, 0.5, 0),
    emblemFileID = 132040, emblemStyle = 12 }
end
ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
local fails = 0
local function check(label, ok) print((ok and "OK     " or "ÉCHEC  ") .. label); if not ok then fails = fails + 1 end end

ns:InitMinimap()
local G = WFOMinimapGuildButton
G._scripts.OnClick(G, "LeftButton")
local hub = WFOHubFrame
local hd = hub.header
hub.gtab = "members"
ns:ShowHub("guild")
print("  en-tête :", hd.brand:GetText(), "|", hub.subtitle:GetText(), "| titre :", hub.pageTitle:GetText())
check("nom de la guilde à la place de « Forever Guilde »", hd.brand:GetText():upper() == "LES FOREVER")
check("tabard de la guilde affiché, logo de l'addon caché", hd.tabBg:IsShown() and hd.emblem:IsShown() and not hd.logo:IsShown())
-- Emblème entier : planche du jeu (16 par ligne), case n° 12 ; le fichier emblemFileID n'en est qu'une moitié
check("emblème du tabard : entier, dans la planche du jeu", tostring(rawget(hd.emblem, "_tex")):find("GuildEmblemsLG_01", 1, true) ~= nil
  and tostring(rawget(hd.ghost, "_tex")):find("GuildEmblemsLG_01", 1, true) ~= nil and hd.ghost:IsShown())
local full = C_GuildInfo.GetGuildTabardInfo
C_GuildInfo.GetGuildTabardInfo = function(u) local t = full(u); t.emblemStyle = nil; return t end
ns:ShowHub("guild")
check("sans numéro d'emblème : le fichier donné par le jeu", rawget(hd.emblem, "_tex") == 132040)
C_GuildInfo.GetGuildTabardInfo = full
check("sous le nom : ton personnage et ton rang, sans répéter la guilde", hub.subtitle:GetText():find("Officier", 1, true) ~= nil
  and not hub.subtitle:GetText():find("Les Forever", 1, true))
check("titre de la page : l'onglet actif (Membres)", hub.pageTitle:GetText() == "Membres")
hub.gtab = "bank"
ns:ShowHub("guild")
check("titre de la page : Banque", hub.pageTitle:GetText() == "Banque")
hub.gtab, hub.gCraftView = "crafts", "cd"
ns:ShowHub("guild")
check("titre de la page : Cooldown (vue des métiers)", hub.pageTitle:GetText() == "Cooldown")
hub.gCraftView = "list"

-- Guilde sans tabard : tabard du jeu
C_GuildInfo.GetGuildTabardInfo = function() return nil end
ns:ShowHub("guild")
check("guilde sans tabard : tabard du jeu", hd.emblem:IsShown() and tostring(rawget(hd.emblem, "_tex")):find("GuildTabard", 1, true) ~= nil)

-- Côté « Mon personnage » : nom et logo de l'addon
local P = WFOMinimapButton
P._scripts.OnClick(P, "LeftButton")
ns:ShowHub("home")
check("côté personnage : « FORGEVER » et le logo", hd.brand:GetText():upper() == "FORGEVER" and hd.logo:IsShown()
  and not hd.emblem:IsShown())

if fails > 0 then print("LUA ERROR " .. fails .. " échec(s)") os.exit(1) else print("EN-TÊTE GUILDE OK") end
