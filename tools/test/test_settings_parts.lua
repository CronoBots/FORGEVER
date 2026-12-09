-- Réglages propres à chaque partie : depuis l'espace guilde, ceux de la guilde ; depuis « Mon personnage », ceux du
-- personnage. Utilisation, langue et envoi des erreurs valent pour toute l'addon. Clic droit sur chaque bouton de la
-- minimap : les réglages de sa partie. Pages du menu de la guilde masquables.
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
ns = LoadAddon("WowForeverOptimizer")
FireEvent("ADDON_LOADED", "WowForeverOptimizer"); FireEvent("PLAYER_LOGIN"); RunTimers()
local fails = 0
local function check(label, ok) print((ok and "OK     " or "ÉCHEC  ") .. label); if not ok then fails = fails + 1 end end
local function clean(t) return (tostring(t or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end

-- Ce que montre la page : sections et clés des lignes
local function shown()
  local heads, keys = {}, {}
  for _, r in ipairs(WFOHubFrame.rows) do
    if r._shown and r.isHead then heads[#heads + 1] = clean(r.head._text) end
    if r._shown and not r.isHead and r.data and r.data.key then keys[r.data.key] = r.data end
  end
  return table.concat(heads, " / "), keys
end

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
check("options de la guilde : recettes, temps de recharge, bouton Guilde", keys["opt:autoRecipes"] and keys["opt:cdAlert"] and keys["opt:minimapGuild"])
check("aucune option du personnage (infobulles, sacs, butin…)", not keys["opt:tooltip"] and not keys["opt:bagArrows"] and not keys["opt:lootAlert"]
  and not keys["opt:minimap"] and not heads:find("Infobulles", 1, true))
check("communs : utilisation, langue, envoi des erreurs", heads:find("Utilisation de l'addon", 1, true) and heads:find("Langue", 1, true)
  and keys["opt:shareErrors"] ~= nil)
check("pages du menu de la guilde (pas celles du personnage)", keys["page:g:bank"] and keys["page:g:events"] and not keys["page:upgrades"]
  and not keys["page:g:overview"] and not keys["page:settings"])

-- 2) Page de la guilde masquée : retirée du menu de la guilde
keys["page:g:bank"].onClick()
hub = WFOHubFrame
check("« Banque de guilde » masquée du menu de la guilde", hub.navGuild and hub.navButtons["g:bank"] == nil and hub.navButtons["g:crafts"] ~= nil)
heads, keys = shown()
check("toujours les réglages de la guilde, page à réafficher", hub.page == "settings" and keys["page:g:bank"] and keys["page:g:bank"].toggle == false)
keys["page:g:bank"].onClick()
check("réaffichée", WFOHubFrame.navButtons["g:bank"] ~= nil)

-- 3) Clic droit sur le bouton « Mon personnage » (fenêtre du côté guilde) : réglages du personnage
P._scripts.OnClick(P, "RightButton")
hub = WFOHubFrame
heads, keys = shown()
print("  perso :", heads)
check("côté personnage : menu Mon personnage", hub.page == "settings" and not hub.navGuild)
check("titre « Réglages · Mon personnage »", clean(hub.pageTitle._text) == "Réglages · Mon personnage")
check("options du personnage", keys["opt:tooltip"] and keys["opt:bagArrows"] and keys["opt:minimap"])
check("aucune option de la guilde", not keys["opt:autoRecipes"] and not keys["opt:minimapGuild"] and not keys["opt:cdAlert"])
check("envoi des erreurs : une seule fois, dans « Toute l'addon »", keys["opt:shareErrors"] ~= nil and select(2, heads:gsub("Toute l'addon", "")) == 1)
check("pages du menu du personnage (pas celles de la guilde)", keys["page:upgrades"] and not keys["page:g:bank"])

-- 4) Réglages ouverts sans précision : la partie affichée
ns:ShowHub("g:members")
ns:ShowHub("settings")
check("réglages depuis la guilde : ceux de la guilde", clean(WFOHubFrame.pageTitle._text) == "Réglages · Guilde")
ns:ShowHub("upgrades")
ns:ShowHub("settings")
check("réglages depuis Mon personnage : ceux du personnage", clean(WFOHubFrame.pageTitle._text) == "Réglages · Mon personnage")

if fails > 0 then print("LUA ERROR " .. fails .. " échec(s)") os.exit(1) else print("RÉGLAGES PAR PARTIE OK") end
