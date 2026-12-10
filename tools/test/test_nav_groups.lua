-- Menu de « Mon personnage » (demandé le 10/12/2026 : beaucoup trop de sous-menus, un menu principal plus chargé ; puis un
-- menu en haut, comme la guilde) : une entrée par page, aucun onglet, deux rangées sous la bannière, la roue à droite.
dofile("tools/test/wowmock.lua")
MockFrame.SetWidth = function(self, w) rawset(self, "_w", w) end
MockFrame.SetPoint = function(self, ...) rawset(self, "_lastPoint", { ... }) end
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
local fails = 0
local function check(label, ok, info)
  print((ok and "OK     " or "ÉCHEC  ") .. label .. (info ~= nil and (" · " .. tostring(info)) or "")); if not ok then fails = fails + 1 end
end
local function clean(t) return (tostring(t or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end

ns:ShowHub("home")
local hub = WFOHubFrame
local function entries()
  local n = 0
  for _ in pairs(hub.navButtons) do n = n + 1 end
  return n
end
-- Entrées allumées
local function lit()
  local t = {}
  for k, b in pairs(hub.navButtons) do if b.bar:IsShown() then t[#t + 1] = k end end
  table.sort(t)
  return table.concat(t, " ")
end
-- Une rangée du menu : ses noms, « | » entre deux groupes ; sa largeur
local function row(i)
  local t, w = {}, 0
  for _, o in ipairs(hub.topNav.rows[i] or {}) do
    t[#t + 1] = o.sep and "|" or clean(o.b.label._text)
    w = w + (o.sep and 15 or rawget(o.b, "_w"))
  end
  return table.concat(t, " "), w
end

-- 1) Le menu : toutes les pages, et la place pour elles
local KEYS = { "home", "gear", "transmog", "talents", "trainer", "upgrades", "wish", "upcoming", "lookup", "bags", "ah", "instances", "prep",
  "saves", "attune", "pvp", "profs", "learn", "cost", "shop", "chars", "confort", "settings" }
local missing = {}
for _, k in ipairs(KEYS) do if not hub.navButtons[k] then missing[#missing + 1] = k end end
check("une entrée par page, sans sous-menu", #missing == 0 and entries() == #KEYS, entries() .. " " .. table.concat(missing, " "))
check("plus de barre d'onglets, plus de menu à gauche", rawget(hub, "groupTabs") == nil and rawget(hub, "nav") == nil and rawget(hub, "topNav") ~= nil)
local r1, w1 = row(1)
local r2, w2 = row(2)
check("première rangée : toi, puis tes objets", r1 == "Accueil Équipement Transmo Talents Sorts | Améliorations Souhaits À venir Objets Sacs HV", r1)
check("seconde rangée : sorties, métiers, compte", r2 == "Donjons Préparer Raids faits Accès JcJ | Recettes À apprendre Coûts Courses | Persos Confort", r2)
check("deux rangées, pas plus, entre le bord et la roue", #hub.topNav.rows == 2 and w1 <= 1036 and w2 <= 1036 and #hub.navSeps == 3, w1 .. " / " .. w2)
check("la roue des réglages à droite, sans nom", hub.navButtons.settings.pinned and hub.topNav.gear == hub.navButtons.settings
  and clean(hub.navButtons.settings.label._text) == "" and not hub.navButtons.home.pinned)
check("les deux rangées tiennent dans la barre", hub.navButtons.home.navRowH == 28 and rawget(hub.navButtons.shop, "_lastPoint")[3] == -31
  and ns.HubEnv.BODY_W == 1080, rawget(hub.navButtons.shop, "_lastPoint")[3])

-- 2) Chaque entrée : un clic ouvre sa page, elle seule s'allume, et le titre dit la même chose
local TITLES = { home = "Tableau de bord", gear = "Équipement", transmog = "Transmogrification", talents = "Talents", trainer = "Sorts à apprendre",
  upgrades = "Améliorations", wish = "Liste de souhaits", upcoming = "Objets à venir", lookup = "Tous les objets", bags = "Sacs et banque",
  ah = "Hôtel des ventes", instances = "Donjons et raids", attune = "Harmonisations", pvp = "JcJ", learn = "Recettes à apprendre",
  cost = "Coûts de fabrication", shop = "Liste de courses", chars = "Mes personnages", confort = "Confort", settings = "Réglages" }
for _, k in ipairs(KEYS) do
  hub.navButtons[k]._scripts.OnClick(hub.navButtons[k], "LeftButton"); RunTimers()
  local title = clean(hub.pageTitle._text)
  check(k .. " : sa page, son entrée allumée", lit() == k and (not TITLES[k] or title:find(TITLES[k], 1, true) == 1)
    and not clean(hub.free._text):find("pas pu s'afficher", 1, true), title)
  -- Quatre boutons au plus, sur la ligne du titre (les choix sont dans des listes)
  local n = 0
  for _, b in ipairs(hub.toolButtons) do if b:IsShown() then n = n + 1 end end
  check(k .. " : 4 boutons au plus", n <= 4, n)
end

-- 3) Anciennes adresses (commandes, liens) : toujours bonnes
ns:ShowHub("progress")
check("« Progression » : le tableau de bord, avec l'évolution", hub.page == "home" and lit() == "home")
ns:ShowHub("recipes")
check("« recettes »", hub.page == "profs" and (hub.profTab or "book") == "book" and lit() == "profs")
ns:ShowHub("shop")
check("« Liste de courses »", hub.page == "profs" and hub.profTab == "list" and lit() == "shop")
hub.profTab = "unknown"; ns:ShowHub("profs")
check("ancienne vue des métiers inconnue : les recettes", lit() == "profs" and hub.craftView.mid:IsShown())

-- 4) Compteurs : sur l'entrée de la page
ns:ShowHub("trainer")
local n = hub.pageCounts and hub.pageCounts.trainer
check("pastille de « Sorts à apprendre »", type(n) == "number" and n > 0 and hub.navButtons.trainer.badge:IsShown()
  and clean(hub.navButtons.trainer.badge.text._text) == (n > 99 and "99+" or tostring(n)) and not hub.navButtons.talents.badge:IsShown(), n)
ns:ToggleWish(19019)
ns:ShowHub("lookup")
check("pastille de « Liste de souhaits »", hub.navButtons.wish.badge:IsShown() and clean(hub.navButtons.wish.badge.text._text) == "1"
  and not hub.navButtons.lookup.badge:IsShown())

-- 5) Réglages › Pages du menu : une ligne par page ; masquée, son entrée part, la commande l'ouvre encore
local function toggle(k)
  ns:ShowHub("settings:perso")
  for _, r in ipairs(hub.rows) do if r._shown and r.data and r.data.key == "page:" .. k then r.data.onClick() return true end end
end
check("page à masquer dans les réglages", toggle("upcoming"))
check("masquée : plus d'entrée", hub.navButtons.upcoming == nil and entries() == #KEYS - 1 and not row(1):find("À venir", 1, true))
ns:ShowHub("upcoming")
check("ouverte quand même par commande", hub.page == "upcoming" and clean(hub.pageTitle._text) == "Objets à venir" and lit() == "")
toggle("upcoming")
check("réaffichée", hub.navButtons.upcoming ~= nil)
for _, k in ipairs({ "profs", "learn", "cost", "shop" }) do toggle(k) end
check("groupe entièrement masqué : pas de trait en trop", row(2) == "Donjons Préparer Raids faits Accès JcJ | Persos Confort" and #hub.navSeps == 2, row(2))
for _, k in ipairs({ "profs", "learn", "cost", "shop" }) do toggle(k) end
check("métiers réaffichés", row(2) == r2 and #hub.navSeps == 3)

-- 6) Infobulle d'une entrée : son nom et ce qu'on y trouve
local lines = {}
GameTooltip.AddLine = function(_, t) lines[#lines + 1] = clean(t) end
hub.navButtons.cost._scripts.OnEnter(hub.navButtons.cost)
check("infobulle : nom et description", lines[1] == "Coûts de fabrication" and (lines[2] or "") ~= "", table.concat(lines, " / "))
hub.navButtons.cost._scripts.OnLeave(hub.navButtons.cost)

-- 7) Menu de la guilde : une rangée (détail : test_guild_menu.lua) ; retour : le sien
ns:ShowHub("g:members")
local mine = hub.topNav.sides.perso.buttons
check("guilde : son menu, celui du personnage caché", hub.navGuild and #hub.topNav.rows == 1 and not mine.home._shown and not mine.settings._shown)
ns:ShowHub("wish")
check("retour côté personnage : ses deux rangées", not hub.navGuild and #hub.topNav.rows == 2 and mine.home._shown and lit() == "wish"
  and not hub.topNav.sides.guild.buttons["g:members"]._shown)

-- 8) Flèche des listes déroulantes : un caractère que la police de l'addon contient, jamais « ▾ »
ns:ShowHub("bags")
local b = hub.toolButtons[1]
check("« Afficher : … » : flèche dessinée à part", b.arrow and b.arrow:IsShown() and b.arrow._text == "▼" and not b.text._text:find("▾", 1, true), b.text._text)
ns:ShowHub("home")
check("bouton ordinaire : pas de flèche", not b.arrow:IsShown() and b.arrowW == 0)

print(fails == 0 and "MENU OK" or (fails .. " ÉCHEC(S)"))
if fails > 0 then os.exit(1) end
