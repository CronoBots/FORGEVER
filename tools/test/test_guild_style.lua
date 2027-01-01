-- Habillage de la fenêtre de la guilde (demandé le 10/12/2026 : le menu horizontal seul faisait trop simple) : tour et
-- menu foncés, page claire posée dessus, colonnes foncées, message du jour, ce qui se passe sous chaque entrée du menu.
-- « Mon personnage » a le même habillage depuis que son menu est en haut aussi.
dofile("tools/test/wowmock.lua")
MockFrame.SetPoint = function(self, ...) rawset(self, "_lastPoint", { ... }) end
MockFrame.SetVertexColor = function(self, r, g, b, a) rawset(self, "_vc", { r, g, b, a or 1 }) end
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
local MOTD = "|cffff0000Raid|r  dimanche, voir |Hitem:1|h[Potion]|h"
C_GuildInfo = C_GuildInfo or {}
C_GuildInfo.GetMOTD = function() return MOTD end
ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
local fails = 0
local function check(label, ok, info)
  print((ok and "OK     " or "ÉCHEC  ") .. label .. (info ~= nil and (" · " .. tostring(info)) or "")); if not ok then fails = fails + 1 end
end
local function clean(t) return (tostring(t or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
local moving = false
IsPlayerMoving = function() return moving end

ns:ShowHub("g:overview")
local hub = WFOHubFrame
local d = hub.decor
local function shown(shape) return shape.t[1]:IsShown() and true or false end
local function alpha(shape) return shape.t[1]._vc[4] end
local function lum(c) return c[1] + c[2] + c[3] end

-- 1) Message du jour : texte simple, dans la bande de la page
check("message du jour : sans couleur ni lien", clean(hub.pageSub._text) == "Message du jour   Raid dimanche, voir [Potion]" and hub.pageSub:IsShown(), clean(hub.pageSub._text))
check("dans le cadre unique : pas de bande à part (01/01/2027)", not shown(d.band) and d.stripOn)
MOTD = ""
ns:ShowHub("g:overview")
check("pas de message : pas de bande, la page commence en haut", not shown(d.band) and not hub.pageSub:IsShown())
C_GuildInfo.GetMOTD = function() error("pas prêt") end
ns:ShowHub("g:overview")
check("message pas encore connu du jeu : la page s'affiche quand même", #hub.rows > 0 and not clean(hub.free._text):find("pas pu", 1, true))

-- Le jeu ferme la lecture du message du jour aux addons pendant un combat, un boss, un match ou quand la discussion
-- est verrouillée (rapport d'un membre du 13/12/2026 : « action bloquée » en ouvrant la guilde) : jamais demandé alors,
-- le dernier message lu reste affiché
local asked = 0
MOTD = "Raid ce soir"
C_GuildInfo.GetMOTD = function() asked = asked + 1; return MOTD end
ns:ShowHub("g:overview")
check("message lu hors combat", asked == 1 and clean(hub.pageSub._text):find("Raid ce soir", 1, true) ~= nil, clean(hub.pageSub._text))
local function band() return clean(hub.pageSub._text) end
local function blockedCase(label, on, off)
  asked = 0; on()
  ns:ShowHub("g:overview")
  check(label .. " : le jeu n'est pas interrogé, le dernier message reste", asked == 0 and band():find("Raid ce soir", 1, true) ~= nil, band())
  off()
end
local oldCombat = InCombatLockdown
blockedCase("en combat", function() InCombatLockdown = function() return true end end, function() InCombatLockdown = oldCombat end)
C_RestrictedActions = { IsAddOnRestrictionActive = function(t) return t == 1 end }
blockedCase("pendant un boss (hors combat)", function() end, function() C_RestrictedActions = nil end)
C_RestrictedActions = { IsAddOnRestrictionActive = function(t) return t == 3 end }
blockedCase("pendant un match PvP", function() end, function() C_RestrictedActions = nil end)
local oldChat = C_ChatInfo.InChatMessagingLockdown
blockedCase("discussion verrouillée", function() C_ChatInfo.InChatMessagingLockdown = function() return true end end,
  function() C_ChatInfo.InChatMessagingLockdown = oldChat end)
C_RestrictedActions = { IsAddOnRestrictionActive = function() error("absent") end }
asked = 0
ns:ShowHub("g:overview")
check("test des fermetures en erreur : lecture normale", asked == 1)
C_RestrictedActions = nil
-- Message changé pendant un combat : le jeu l'annonce (GUILD_MOTD), la page le montre sans rien demander
InCombatLockdown = function() return true end
asked = 0
FireEvent("GUILD_MOTD", "Nouveau message")
ns:ShowHub("g:overview")
check("message annoncé pendant le combat : montré", asked == 0 and band():find("Nouveau message", 1, true) ~= nil, band())
InCombatLockdown = oldCombat
MOTD = "Retour au calme"
ns:ShowHub("g:overview")
check("après le combat : relu", asked == 1 and band():find("Retour au calme", 1, true) ~= nil, band())

-- 2) Infobulle de chaque entrée du menu : ce qui s'y passe
local function info(k) return clean(ns._GuildNavInfo()[k]) end
check("accueil : connectés", info("g:overview"):find("^%d+ en ligne$") ~= nil, info("g:overview"))
check("membres : leur nombre", info("g:members"):find("^%d+ membres?$") ~= nil, info("g:members"))
check("sorties : rien de prévu", info("g:events") == "Rien de prévu", info("g:events"))
local tipLines = {}
GameTooltip.AddLine = function(_, t) tipLines[#tipLines + 1] = clean(t) end
ns.db.navCollapsed = true -- (infobulle seulement menu replié, 21/12/2026)
hub.navButtons["g:overview"]._scripts.OnEnter(hub.navButtons["g:overview"])
ns.db.navCollapsed = nil
check("infobulle : le nom complet, ce qu'on y trouve, ce qui s'y passe", table.concat(tipLines, " / "):find("^Vue d'ensemble / En ligne") ~= nil
  and tipLines[#tipLines]:find("en ligne", 1, true), table.concat(tipLines, " / "))
hub.navButtons["g:overview"]._scripts.OnLeave(hub.navButtons["g:overview"])
check("roue des réglages : sans texte", info("settings") == "")
local G = ns:GuildDB()
G.events = G.events or {}
G.events.loin = { raid = "BWL", date = time() + 5 * 86400, signups = {} }
local presAt = time() + 2 * 86400 -- (lu une seule fois : la minute peut changer pendant le test)
G.events.pres = { raid = "MC", date = presAt, signups = {} }
G.events.annule = { raid = "ZG", date = time() + 3600, cancel = true }
ns:ShowHub("g:overview")
check("gardé quelques secondes (rien n'est recompté à chaque clic)", info("g:events") == "Rien de prévu")
local t0 = GetTime()
GetTime = function() return t0 + 30 end
ns:ShowHub("g:overview")
check("sorties : la plus proche, sans les annulées", info("g:events"):find(date("%d/%m à %H:%M", presAt), 1, true) ~= nil, info("g:events"))
ns:GBank().contents["Banque de guilde"] = { items = {}, money = 12345678, t = time() }
GetTime = function() return t0 + 60 end
ns:ShowHub("g:overview")
check("banque : son or", info("g:bank"):find("1235", 1, true) ~= nil, info("g:bank"))

-- 3) Le relief : tour plus foncé que la page, colonne foncée seulement là où la page en a une (Réglages : plus depuis ses onglets, 21/12/2026)
local T = ns._Tones()
check("du plus foncé au plus clair : tour, colonnes, page, bande", lum(T.deep) < lum(T.well) and lum(T.well) < lum(T.card) and lum(T.card) < lum(T.strip))
check("plaques des lignes plus claires que leur fond", lum(T.row) > lum(T.card) and lum(T.row2) > lum(T.well))
check("page posée sur le tour", shown(d.card.fill) and math.abs(lum(hub.frameBox.fill.t[1]._vc) - lum(T.deep)) < 0.001)
for _, v in ipairs({ { "g:overview", true }, { "g:members", false }, { "g:crafts", true }, { "g:events", false }, { "settings", false }, { "g:classes", false }, { "g:cds", false } }) do
  ns:ShowHub(v[1])
  check("colonne foncée : " .. v[1], shown(d.wellBox.fill) == v[2] and d.wellOn == v[2])
end
ns.db.gMembersList = true -- (les lignes ; les portraits : test_scenes)
ns:ShowHub("g:members")
check("un trait fin entre la liste et la page", d.split:IsShown())
local b = hub.navButtons["g:members"]
check("page ouverte : fond clair, trait à gauche", shown(b.bg) and b.bar:IsShown() and math.abs(lum(b.bg.t[1]._vc) - lum(ns.HubEnv.skin().hover)) < 0.001)
check("les autres : sans fond", not shown(hub.navButtons.bags.bg))
local row
for _, r in ipairs(hub.rows) do if r:IsShown() and not r.isHead then row = r break end end
check("ligne au repos : ni plaque ni filet (Battle.net, 21/12/2026)", row ~= nil and not shown(row.bg) and not row.sep:IsShown())
row._scripts.OnEnter(row); check("ligne survolée : sa plaque", shown(row.bg)); row._scripts.OnLeave(row)

-- 4) L'habillage : Battle.net, plat, accent bleu vif (21/12/2026 : « modifier tout l'addon pour avoir le style battlenet »)
do
  local k = "nuit étoilée"
  ns:ShowHub("g:overview")
  local t = ns._Tones()
  check("thème " .. k .. " : relief gardé", lum(t.deep) < lum(t.well) and lum(t.well) < lum(t.card) and lum(t.card) < lum(t.strip)
    and math.abs(lum(d.card.fill.t[1]._vc) - lum(t.card)) < 0.001)
end
do
  local sk = ns.HubEnv.skin()
  check("fond bleu nuit, accent doré", sk.label == "Nuit étoilée" and sk.flat
    and d.card.fill.t[1]._vc[3] > d.card.fill.t[1]._vc[1] and sk.accent[1] > 0.9 and sk.accent[3] < 0.4)
end

-- 5) En déplacement, la fenêtre est transparente : le décor s'efface (des fonds empilés la rendaient presque opaque)
ns:ShowHub("g:overview")
local m = rawget(hub, "moveFader")
local function run(sec) for _ = 1, math.floor(sec * 20 + 0.5) do local u = m._scripts.OnUpdate; if not u then break end u(m, 0.05) end end
moving = true; FireEvent("PLAYER_STARTED_MOVING"); run(1)
check("en déplacement : décor effacé", alpha(d.card.fill) < 0.01 and alpha(d.wellBox.fill) < 0.01, alpha(d.card.fill))
ns:ShowHub("g:crafts")
check("page changée en déplacement : toujours effacé", alpha(d.card.fill) < 0.01)
moving = false; FireEvent("PLAYER_STOPPED_MOVING"); run(1)
check("à l'arrêt : décor plein", alpha(d.card.fill) == 1 and alpha(d.wellBox.fill) == 1)

-- 6) « Mon personnage » : le même habillage
for _, v in ipairs({ { "gear", false }, { "recipes", false }, { "confort", false }, { "settings:perso", false }, { "upcoming", false } }) do
  ns:ShowHub(v[1])
  check("« Mon personnage » : page posée sur le tour, colonne foncée " .. (v[2] and "là" or "absente") .. " (" .. v[1] .. ")", shown(d.card.fill)
    and shown(d.wellBox.fill) == v[2] and math.abs(lum(hub.frameBox.fill.t[1]._vc) - lum(T.deep)) < 0.001)
end
ns:ShowHub("g:overview")
check("retour à la guilde : décor de nouveau là", shown(d.card.fill) and shown(d.wellBox.fill))

if fails > 0 then print("LUA ERROR " .. fails .. " échec(s)") os.exit(1) else print("HABILLAGE DE LA GUILDE OK") end
