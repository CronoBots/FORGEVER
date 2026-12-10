-- Réglages propres à chaque partie : depuis l'espace guilde, ceux de la guilde ; depuis « Mon personnage », ceux du
-- personnage. Utilisation, langue et envoi des erreurs valent pour toute l'addon. Clic droit sur chaque bouton de la
-- minimap : les réglages de sa partie. Pages du menu de la guilde masquables.
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
local fails = 0
local function check(label, ok, info) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and info ~= nil) and (" · " .. tostring(info)) or "")); if not ok then fails = fails + 1 end end
local function clean(t) return (tostring(t or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end

-- Ce que montre la page : ses sujets, et chaque réglage par sa clé
local function shown() return SettingsShown(ns) end

ns:InitMinimap()
local P, G = WFOMinimapButton, WFOMinimapGuildButton
local hub

-- 1) Clic droit sur le bouton « Guilde » : réglages de la guilde
G._scripts.OnClick(G, "RightButton")
hub = WFOHubFrame
local heads, keys = shown()
print("  guilde :", heads)
check("côté guilde : page Réglages, menu de la guilde", hub.page == "settings" and hub.navGuild)
check("titre « Réglages · Guilde »", clean(hub.pageTitle._text) == "Réglages · Guilde")
check("options de la guilde : recettes, temps de recharge, bouton Guilde", keys.autoRecipes and keys.cdAlert and keys.minimapGuild)
check("aucune option du personnage (infobulles, sacs, butin…)", not keys.tooltip and not keys.bagArrows and not keys.lootAlert
  and not keys.minimap and not heads:find("Infobulles", 1, true))
check("communs : parties utilisées, langue, envoi des erreurs", keys["module:guild"] and keys.lang and keys.shareErrors ~= nil)
check("pages du menu de la guilde (pas celles du personnage)", keys["page:g:bank"] and keys["page:g:events"] and not keys["page:upgrades"]
  and not keys["page:g:overview"] and not keys["page:settings"])

-- 2) Page de la guilde masquée : retirée du menu de la guilde
ns:SetConfort("page:g:bank", false)
hub = WFOHubFrame
check("« Banque de guilde » masquée du menu de la guilde", hub.navGuild and hub.navButtons["g:bank"] == nil and hub.navButtons["g:crafts"] ~= nil)
heads, keys = shown()
check("toujours les réglages de la guilde, page à réafficher", hub.page == "settings" and keys["page:g:bank"] and ns:Confort("page:g:bank") == false)
ns:SetConfort("page:g:bank", true)
check("réaffichée", WFOHubFrame.navButtons["g:bank"] ~= nil)

-- 3) Clic droit sur le bouton « Mon personnage » (fenêtre du côté guilde) : réglages du personnage
P._scripts.OnClick(P, "RightButton")
hub = WFOHubFrame
heads, keys = shown()
print("  perso :", heads)
check("côté personnage : menu Mon personnage", hub.page == "settings" and not hub.navGuild)
check("titre « Réglages · Mon personnage »", clean(hub.pageTitle._text) == "Réglages · Mon personnage")
check("options du personnage", keys.tooltip and keys.bagArrows and keys.minimap)
check("aucune option de la guilde", not keys.autoRecipes and not keys.recordShare and not heads:find("Guilde", 1, true))
check("envoi des erreurs des deux côtés", keys.shareErrors ~= nil)
check("pages du menu du personnage (pas celles de la guilde)", keys["page:upgrades"] and not keys["page:g:bank"])

-- 4) Réglages ouverts sans précision : la partie affichée
ns:ShowHub("g:members")
ns:ShowHub("settings")
check("réglages depuis la guilde : ceux de la guilde", clean(WFOHubFrame.pageTitle._text) == "Réglages · Guilde")
ns:ShowHub("upgrades")
ns:ShowHub("settings")
check("réglages depuis Mon personnage : ceux du personnage", clean(WFOHubFrame.pageTitle._text) == "Réglages · Mon personnage")

-- 5) La page : un sujet à gauche, ses lignes à droite ; recherche, options qui en dépendent, réglages de départ
local v = WFOHubFrame.settingsView
local function cat(label) for _, b in ipairs(v.nav) do if b:IsShown() and clean(b.name._text) == label then return b end end end
local function line(key) for _, r in ipairs(v.rows) do if r:IsShown() and r.x and r.x.key == key then return r end end end
check("un sujet par ligne à gauche", cat("Général") and cat("Infobulles") and cat("Donjons et raids") and cat("Menu") and cat("Aide") and not cat("Guilde"))
cat("Infobulles")._scripts.OnClick(cat("Infobulles"))
check("clic : ses réglages", ns._ConfortPage.cat == "infobulles" and line("tooltip") ~= nil)
local was = ns:Confort("tooltip")
line("tooltip")._scripts.OnClick(line("tooltip"))
check("un clic sur la ligne la change", ns:Confort("tooltip") == not was)
check("« Réglages de départ » apparaît", clean(WFOHubFrame.toolButtons[1].text._text) == "Réglages de départ" and WFOHubFrame.toolButtons[1]:IsShown())
ns._SettingsReset("infobulles")
check("réglages de départ : tout revient", ns:Confort("tooltip") == was and not WFOHubFrame.toolButtons[1]:IsShown())
WFOHubFrame.query = "minimap"; ns:ShowHub("settings")
local found = 0
for _, r in ipairs(v.rows) do if r:IsShown() and r.x and r.x.key then found = found + 1 end end
check("recherche « minimap » : dans tous les sujets (" .. found .. ")", found > 0 and clean(WFOHubFrame.pageSub._text) == "Résultats dans tous les réglages.")
WFOHubFrame.query = "zzzqqq"; ns:ShowHub("settings")
check("rien trouvé : dit", clean(v.none._text):find("Aucun réglage ne correspond", 1, true) ~= nil)
WFOHubFrame.query = nil
-- Une option qui dépend d'une autre ne se montre qu'avec elle
local child, parent
for _, g in ipairs(ns.CONFORT_ROWS) do for _, r in ipairs(g.rows) do if not child and r.parent and g.side ~= "guild" and not r.hide and not ns.ConfortRow(r.parent).parent then child, parent = r, ns.ConfortRow(r.parent) end end end
check("une option en dépend d'une autre", child ~= nil)
if child then
  local catKey = child.cat
  for _, g in ipairs(ns.CONFORT_ROWS) do for _, r in ipairs(g.rows) do if r == child then catKey = g.cat end end end
  local function has(k) for _, x in ipairs((ns._ConfortRows(catKey))) do if x.key == k then return true end end return false end
  local before = ns:Confort(parent.key)
  ns:SetConfort(parent.key, false)
  check("« " .. child.label .. " » caché quand « " .. parent.label .. " » est coupé", has(parent.key) and not has(child.key))
  ns:ShowSettings(child.key)
  check("lien vers l'option cachée : montre celle dont elle dépend", ns._ConfortPage.focus == parent.key, ns._ConfortPage.focus)
  ns:SetConfort(parent.key, true)
  check("montré quand il est activé", has(child.key))
  ns:SetConfort(parent.key, before)
end
-- Lien direct (/wfo confort carte, clic dans la recherche)
ns:ShowSettings("carte")
check("lien vers un sujet", WFOHubFrame.page == "settings" and ns._ConfortPage.cat == "carte" and not WFOHubFrame.navGuild)
ns:ShowSettings("recordShare")
check("lien vers un réglage de la guilde : de son côté, encadré", WFOHubFrame.navGuild and ns._ConfortPage.cat == "guilde" and ns._ConfortPage.focus == "recordShare")

if fails > 0 then print("LUA ERROR " .. fails .. " échec(s)") os.exit(1) else print("RÉGLAGES PAR PARTIE OK") end
