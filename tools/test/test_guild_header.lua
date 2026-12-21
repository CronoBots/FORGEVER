-- En haut du menu : FORGEVER, son logo et ta spé, les mêmes sur les pages du personnage et de la guilde ; titre de la
-- page = onglet actif.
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
ns:ShowHub("guild")
local hub = WFOHubFrame
local hd = hub.header
hub.gtab = "members"
ns:ShowHub("guild")
print("  en-tête :", hd.brand:GetText(), "|", hub.subtitle:GetText(), "| titre :", hub.pageTitle:GetText())
-- (21/12/2026, refonte : le même en-tête des deux côtés, « Guilde » est une entrée du menu)
check("titre : « FORGEVER », comme côté personnage", hd.brand:GetText() == "FORGEVER")
check("nom de la guilde : plus dans la bannière", rawget(hd, "guild") == nil and hub.navButtons["g:overview"] ~= nil)
check("logo de FORGEVER, sans filigrane", hd.logo:IsShown() and rawget(hd, "emblem") == nil and rawget(hd, "ghost") == nil)
check("sous le nom : ton personnage et sa spé, comme sur les autres pages", hub.subtitle:GetText():find("Drakotan", 1, true) ~= nil and hub.specButton:IsShown()
  and not hub.subtitle:GetText():find("Les Forever", 1, true))
check("titre de la page : l'onglet actif (Membres)", hub.pageTitle:GetText() == "Membres")
hub.gtab = "bank"
ns:ShowHub("guild")
check("titre de la page : Banque de guilde", hub.pageTitle:GetText() == "Banque de guilde")
ns:ShowHub("g:cds")
check("ancienne vue « Cooldown » : la page Artisans", hub.pageTitle:GetText() == "Artisans")
hub.gCraftView = "list"

-- Guilde sans tabard : tabard du jeu
C_GuildInfo.GetGuildTabardInfo = function() return nil end
ns:ShowHub("guild")
check("guilde sans tabard : le logo", hd.logo:IsShown())

-- Côté « Mon personnage » : nom et logo de l'addon
local P = WFOMinimapButton
P._scripts.OnClick(P, "LeftButton")
ns:ShowHub("home")
check("côté personnage : « FORGEVER » et le logo", hd.brand:GetText():upper() == "FORGEVER" and hd.logo:IsShown()
)
-- Sans guilde : le titre reste, rien à côté
IsInGuild = function() return false end

ns:ShowHub("guild")
check("sans guilde : « FORGEVER », rien à côté", hd.brand:GetText() == "FORGEVER")

-- Plus de bannière (21/12/2026) : la recherche et la croix au-dessus de la page ; version et taille dans les Réglages
check("page : version et taille cachées", not hub.sizeBar:IsShown())
ns:ShowHub("settings")
check("Réglages : version et taille au bout des onglets", hub.sizeBar:IsShown() and hub.version:GetText():find("Version", 1, true) == 1)
ns:ShowHub("home")
check("et cachées en repartant", not hub.sizeBar:IsShown())
-- (21/12/2026 : le logo, le nom et la spé sont en haut de la fenêtre ; menu replié, rien n'y change)
hd.brand:Show(); hd.low:Show()
ns.db.navCollapsed = true; ns._PlaceNav()
check("menu replié : la ligne du haut ne change pas", hd.logo:IsShown() and hd.brand:IsShown() and hd.low:IsShown())
ns.db.navCollapsed = nil; ns._PlaceNav()

if fails > 0 then print("LUA ERROR " .. fails .. " échec(s)") os.exit(1) else print("EN-TÊTE GUILDE OK") end
