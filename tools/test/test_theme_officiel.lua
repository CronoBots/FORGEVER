-- Thème « Officiel » (19/12/2026 : « j'aime beaucoup le style officiel de la partie hauts faits… thème Officiel ») :
-- cadre métallique des fenêtres du jeu tout autour, fond de pierre du jeu, titres dorés ; caché sur les autres thèmes.
-- 20/12/2026 (« exactement le même que les fenêtres officielles ») : barre de titre, croix rouge, boutons rouges du jeu,
-- page en zone intérieure du jeu, police du jeu
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
local layout
NineSliceUtil = { ApplyLayoutByName = function(_, name) layout = name end }
C_Texture = C_Texture or {}
C_Texture.GetAtlasInfo = function(n) return (n == "UI-Background-Rock-Brown" or n:find("^UI%-Character%-Info")) and { width = 256 } or nil end
local selected = {}
PanelTemplates_SelectTab = function(b) selected[b] = true end
PanelTemplates_DeselectTab = function(b) selected[b] = false end
PanelTemplates_TabResize = function() end
-- Onglet de côté du jeu (LargeSideTabButtonTemplate) : ses textures, comme dans Blizzard_SharedXML
local mkFrame = CreateFrame
CreateFrame = function(kind, name, parent, tpl, ...)
  local fr = mkFrame(kind, name, parent, tpl, ...)
  if tpl == "LargeSideTabButtonTemplate" then
    fr.Icon = fr:CreateTexture(); fr.SelectedTexture = fr:CreateTexture()
  elseif tpl == "PanelTopTabButtonTemplate" then fr.Left = fr:CreateTexture() end
  return fr
end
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
check("officiel : le cadre métallique des fenêtres du jeu", metal and ns._Off.frame and ns._Off.frame:IsShown() and layout == "PortraitFrameTemplate", layout)
-- Captures du 20/12/2026 (Métiers, Personnage) : portrait rond ; le menu reste en haut
check("officiel : le logo dans le portrait rond du jeu", ns._Off.portrait ~= nil)
local hub = ns._HubFrame and ns._HubFrame() or WFOHubFrame
local tabs, shown, labels = 0, 0, 0
for _, b in pairs(hub.navButtons) do
  if rawget(b, "sideTab") and b.sideTab:IsShown() then tabs = tabs + 1 end
  if b:IsShown() then shown = shown + 1; if b.label and b.label:IsShown() then labels = labels + 1 end end
end
-- (20/12/2026, choix « Rangée en haut » : plus d'onglets sur le côté, le menu reste en haut avec ses noms)
check("officiel : menu en haut, aucun onglet sur le côté", tabs == 0, tabs)
check("officiel : les entrées du menu montrent leur nom", shown > 0 and labels == shown, labels .. "/" .. shown)
check("officiel : le nom dans la barre de titre, plus dans la bannière", not hub.header.brand:IsShown())
-- Fiche Personnage : lignes sur la bande du jeu, titres de section dans son bandeau
ns:ShowHub("upgrades")
local band, ribbon = false, false
for _, r in ipairs(hub.rows) do
  if r:IsShown() and rawget(r, "band") and r.band:IsShown() then band = true end
  if r:IsShown() and r.isHead and rawget(r, "ribbon") and r.ribbon:IsShown() then ribbon = true end
end
check("officiel : lignes sur la bande du jeu", band)
check("officiel : titres de section dans le bandeau du jeu", ribbon)
-- Talents « Principale / Secondaire » : les pages du même sujet en onglets du haut, celle ouverte active
local tabsN, active = 0, 0
for _, b in ipairs(rawget(hub, "viewTabs") or {}) do if b and b:IsShown() then tabsN = tabsN + 1; if selected[b] then active = active + 1 end end end
check("officiel : pages du même sujet en onglets du haut", tabsN >= 2 and active == 1, tabsN .. " / " .. active)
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
local back = true
for _, b in pairs(hub.navButtons) do if rawget(b, "sideTab") and b.sideTab:IsShown() then back = false end end
check("retour à Polaire : le menu revient en haut", back and hub.header.brand:IsShown())
local noTabs, noBand = true, true
for _, b in ipairs(rawget(hub, "viewTabs") or {}) do if b and b:IsShown() then noTabs = false end end
for _, r in ipairs(hub.rows) do if rawget(r, "band") and r.band:IsShown() then noBand = false end end
check("retour à Polaire : ni onglets du haut ni bandes", noTabs and noBand)
-- Dessin absent du jeu : le thème sans lui, sans erreur
ns.db.skin = "official"; ns:RebuildHub()
check("de nouveau officiel : tout revient", ns._Off.frame:IsShown() and rock:IsShown())
ns.db.skin = "polar"

if fails > 0 then error(fails .. " échec(s)") end
print("OK thème officiel")
