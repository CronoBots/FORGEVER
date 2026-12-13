-- Jeux de guilde depuis l'espace guilde (demandé le 13/12/2026 : « il faut l'option dans l'onglet guilde c'est mieux ») :
-- un bouton « Jeux » dans le menu de la guilde, après « Carte », qui ouvre la fenêtre des jeux sans quitter la page ;
-- l'option est dans Réglages › Guilde, plus dans « Groupe et discussion ». Coupée : le clic mène à l'option.
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan", surname = "Dubois" }
IsInGuild = function() return true end
ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
local fails = 0
local function check(label, ok, info)
  print((ok and "OK     " or "ÉCHEC  ") .. label .. (info ~= nil and (" · " .. tostring(info)) or "")); if not ok then fails = fails + 1 end
end
local function clean(t) return (tostring(t or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
local function rowKeys(cat)
  local t = {}
  for _, x in ipairs((ns._ConfortRows(cat))) do if x.key then t[x.key] = true end end
  return t
end

-- 1) Le bouton, à sa place
ns:ShowHub("g:overview")
local hub = WFOHubFrame
local b = hub.navButtons["g:games"]
check("bouton « Jeux » dans le menu de la guilde", b ~= nil and clean(b.label._text) == "Jeux", b and b.label._text)
local order = {}
for _, n in ipairs(ns.NavOrdered(true)) do if n[1] then order[#order + 1] = n[1] end end
local at = {}
for i, k in ipairs(order) do at[k] = i end
check("juste après « Carte »", at["g:games"] == at["g:map"] + 1, table.concat(order, " "))
check("titre complet au survol : « Jeux de guilde »", b.title == "Jeux de guilde", b.title)
check("survol, jeux coupés : où les allumer", ns._GuildNavInfo()["g:games"] == "À allumer dans les réglages de la guilde", ns._GuildNavInfo()["g:games"])
check("pas de « Jeux » dans le menu de « Mon personnage »", (function() ns:ShowHub("upgrades"); local none = hub.navButtons["g:games"] == nil; ns:ShowHub("g:overview"); return none end)())

-- 2) L'option : côté guilde des réglages
check("option dans le sujet « Guilde »", ns.ConfortRow("guildGames")._cat == "guilde")
ns:ShowHub("settings:guild")
check("visible dans Réglages › Guilde, avec « Jouer… »", rowKeys("guilde").guildGames == true)
ns:ShowHub("settings:perso")
check("plus dans « Groupe et discussion »", not rowKeys("social").guildGames)
local social
for _, c in ipairs(ns.CONFORT_CATS) do if c.key == "social" then social = c end end
check("description du sujet sans « jeux »", not social.desc:find("jeux", 1, true), social.desc)

-- 3) Coupée : le clic mène à l'option, dans les réglages de la guilde
ns:ShowHub("g:members")
b = hub.navButtons["g:games"]
SCREEN = {}
b._scripts.OnClick(b, "LeftButton"); RunTimers()
check("coupée : réglages de la guilde ouverts", hub.page == "settings" and hub.navGuild == true, tostring(hub.page) .. " " .. tostring(hub.navGuild))
check("coupée : on dit où l'allumer, aucune fenêtre de jeux", SCREEN[1] ~= nil and SCREEN[1]:find("réglages de la guilde", 1, true) ~= nil and FORGEVERJeux == nil, SCREEN[1])
check("coupée : rien ne tourne", not ns.GuildGamesOn())

-- 4) Allumée : le clic ouvre la fenêtre des jeux, la page de la guilde reste
ns:SetConfort("guildGames", true); RunTimers()
check("allumée : les jeux tournent", ns.GuildGamesOn() == true)
ns:ShowHub("g:members")
b = hub.navButtons["g:games"]
b._scripts.OnClick(b, "LeftButton")
check("allumée : fenêtre des jeux ouverte", FORGEVERJeux ~= nil and FORGEVERJeux:IsShown())
check("la page de la guilde ne bouge pas", hub.page == "guild" and hub.gtab == "members" and hub:IsShown(), tostring(hub.page) .. " " .. tostring(hub.gtab))
ns:ShowHub("g:games")
check("deuxième clic : fenêtre fermée", not FORGEVERJeux:IsShown())

-- 5) Comme les autres boutons : masquable (Réglages › Menu), et trouvé par la recherche
ns:ShowHub("settings:guild")
ns:SetConfort("page:g:games", false)
check("bouton masqué dans les réglages", hub.navButtons["g:games"] == nil)
ns:SetConfort("page:g:games", true)
check("bouton réaffiché", hub.navButtons["g:games"] ~= nil)
local found
for _, x in ipairs((ns:FindAnything("morpion", nil, 30))) do if x.kind == "Guilde" and x.name == "Jeux de guilde" then found = x end end
check("recherche « morpion » : « Jeux de guilde »", found ~= nil)
if found then found.open() end
check("ouvert depuis la recherche", FORGEVERJeux:IsShown())

if fails > 0 then print("LUA ERROR " .. fails .. " échec(s)") os.exit(1) else print("JEUX DANS LE MENU DE LA GUILDE OK") end
