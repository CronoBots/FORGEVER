-- Menu de « Mon personnage » (demandé le 10/12/2026 : beaucoup trop de sous-menus, un menu principal plus chargé) : une
-- entrée par page, plus aucun onglet. Sections Mon personnage / Objets / Activités / Métiers, « Compte » fixé en bas.
dofile("tools/test/wowmock.lua")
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
local function sections()
  local t = {}
  for _, s in ipairs(hub.navSections) do t[#t + 1] = clean(s._text) end
  return table.concat(t, " / ")
end

-- 1) Le menu : toutes les pages, et la place pour elles
local KEYS = { "home", "gear", "transmog", "talents", "trainer", "upgrades", "wish", "upcoming", "lookup", "bags", "ah", "instances", "prep",
  "saves", "attune", "pvp", "profs", "learn", "cost", "shop", "chars", "confort", "settings" }
local missing = {}
for _, k in ipairs(KEYS) do if not hub.navButtons[k] then missing[#missing + 1] = k end end
check("une entrée par page, sans sous-menu", #missing == 0 and entries() == #KEYS + (hub.navButtons.guild and 1 or 0), entries() .. " " .. table.concat(missing, " "))
check("sections : Mon personnage / Objets / Activités / Métiers", sections() == "Mon personnage / Objets / Activités / Métiers", sections())
check("plus de barre d'onglets", rawget(hub, "groupTabs") == nil)
local h = 0
for _, b in pairs(hub.navButtons) do h = h + b.navRowH end
check("le menu tient dans la hauteur de la fenêtre", h + 4 * 18 + 50 <= 760 - ns.HubEnv.HEADER_H, h)
check("lignes d'au moins 23 px", hub.navButtons.home.navRowH >= 23 and hub.navButtons.shop.navRowH >= 23, hub.navButtons.home.navRowH)
check("Mes personnages, Confort et Réglages fixés en bas, sous un filet", hub.navButtons.chars.pinned and hub.navButtons.confort.pinned
  and hub.navButtons.settings.pinned and not hub.navButtons.home.pinned and #hub.navSeps == 1)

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
check("masquée : plus d'entrée", hub.navButtons.upcoming == nil and entries() == #KEYS - 1 + (hub.navButtons.guild and 1 or 0))
ns:ShowHub("upcoming")
check("ouverte quand même par commande", hub.page == "upcoming" and clean(hub.pageTitle._text) == "Objets à venir" and lit() == "")
toggle("upcoming")
check("réaffichée", hub.navButtons.upcoming ~= nil)

-- 6) Infobulle d'une entrée : son nom et ce qu'on y trouve
local lines = {}
GameTooltip.AddLine = function(_, t) lines[#lines + 1] = clean(t) end
hub.navButtons.cost._scripts.OnEnter(hub.navButtons.cost)
check("infobulle : nom et description", lines[1] == "Coûts de fabrication" and (lines[2] or "") ~= "", table.concat(lines, " / "))
hub.navButtons.cost._scripts.OnLeave(hub.navButtons.cost)

-- 7) Menu de la guilde : horizontal (détail : test_guild_menu.lua) ; retour : le menu de gauche
ns:ShowHub("g:members")
check("guilde : menu horizontal, celui de gauche caché", hub.navGuild and hub.topNav._shown and not hub.nav._shown)
ns:ShowHub("wish")
check("retour côté personnage : menu de gauche", not hub.navGuild and hub.nav._shown and not hub.topNav._shown and lit() == "wish")

-- 8) Flèche des listes déroulantes : un caractère que la police de l'addon contient, jamais « ▾ »
ns:ShowHub("bags")
local b = hub.toolButtons[1]
check("« Afficher : … » : flèche dessinée à part", b.arrow and b.arrow:IsShown() and b.arrow._text == "▼" and not b.text._text:find("▾", 1, true), b.text._text)
ns:ShowHub("home")
check("bouton ordinaire : pas de flèche", not b.arrow:IsShown() and b.arrowW == 0)

print(fails == 0 and "MENU OK" or (fails .. " ÉCHEC(S)"))
if fails > 0 then os.exit(1) end
