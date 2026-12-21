-- Menu de « Mon personnage » : une entrée par sujet (10/12/2026), en liste à gauche avec icône et nom, repliable ; les
-- pages d'un même sujet en boutons au-dessus de la page (20/12/2026 : « un menu sur la gauche sous forme de liste et
-- sous menu dans la partie de droite dans le haut avec des boutons »).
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
  for k in pairs(hub.navButtons) do if not k:find("^g:") then n = n + 1 end end -- (21/12/2026 : la guilde suit, sous son titre)
  return n
end
-- Entrées allumées
local function lit()
  local t = {}
  for k, b in pairs(hub.navButtons) do if b.bar:IsShown() then t[#t + 1] = k end end
  table.sort(t)
  return table.concat(t, " ")
end
-- La rangée du menu : ses noms, « | » entre deux groupes ; sa largeur
local function row()
  local t = {}
  for _, o in ipairs(hub.topNav.row) do
    if o.head then if #t > 0 then break end -- (titre du groupe de la guilde : la suite est la guilde)
    elseif o.sep then t[#t + 1] = "|" elseif not o.b.key:find("^g:") then t[#t + 1] = clean(o.b.label._text) end
  end
  return table.concat(t, " "), 0
end
-- Autres pages du sujet, proposées par le titre
local function views()
  local t = {}
  for _, b in ipairs(rawget(hub, "viewButtons") or {}) do
    if b and b._shown then t[#t + 1] = strtrim((clean(b.text._text):gsub("%s+%d+$", ""))) end
  end
  return table.concat(t, " | ")
end
local function hasViews() return views() ~= "" end

-- 1) Le menu : onze sujets et la roue, sur une seule rangée
local KEYS = { "home", "gear", "transmog", "talents", "upgrades", "bags", "ah", "instances", "pvp", "profs", "achievements", "heritage", "chars", "settings" }
local missing = {}
for _, k in ipairs(KEYS) do if not hub.navButtons[k] then missing[#missing + 1] = k end end
check("treize entrées et la roue", #missing == 0 and entries() == #KEYS, entries() .. " " .. table.concat(missing, " "))
check("plus de barre d'onglets ; la liste à gauche", rawget(hub, "groupTabs") == nil and rawget(hub, "nav") == nil and rawget(hub, "topNav") ~= nil)
local r1, w1 = row()
local ALL = "Accueil Équipement Transmo Talents | Améliorations Sacs HV | Donjons JcJ Métiers Hauts faits Héritage | Persos"
check("une rangée : toi, tes objets, tes sorties et métiers, tes personnages", r1 == ALL, r1)
check("trois traits entre les groupes", hub.navSepsBy.perso == 3)
check("les réglages en bas de la liste, avec leur nom", hub.navButtons.settings.pinned and hub.topNav.gear == hub.navButtons.settings
  and clean(hub.navButtons.settings.label._text) == "Réglages" and not hub.navButtons.home.pinned)
-- Liste : les entrées l'une sous l'autre, la page garde sa largeur, la fenêtre s'élargit de la liste
local ys, down = {}, true
for _, o in ipairs(hub.topNav.row) do if o.b then local pt = rawget(o.b, "_lastPoint"); ys[#ys + 1] = pt and pt[3] or 0 end end
for i = 2, #ys do if not (ys[i] < ys[i - 1]) then down = false end end
check("liste : une entrée sous l'autre, dans la fenêtre", down and #ys > 5 and ys[#ys] > -(760 - 72 - 70), table.concat(ys, ","))
check("page : même largeur ; fenêtre élargie de la liste", ns.HubEnv.BODY_W == 1160 and rawget(hub, "_w") == 1200 + ns._NavWidth(), rawget(hub, "_w"))
ns.db.navCollapsed = true; ns._PlaceNav(); ns._FitTopNav(hub.topNav)
check("repliée : des icônes, sans nom ; fenêtre plus étroite", clean(hub.navButtons.gear.label._text) == "" and rawget(hub, "_w") == 1200 + 52)
ns.db.navCollapsed = nil; ns._PlaceNav(); ns._FitTopNav(hub.topNav)
check("dépliée de nouveau", row() == ALL and rawget(hub, "_w") == 1200 + 184)

-- 2) Chaque entrée : un clic ouvre sa page, elle seule s'allume, et le titre dit la même chose
local TITLES = { home = "Tableau de bord", gear = "Équipement", transmog = "Transmogrification", talents = "Talents", trainer = "Sorts à apprendre",
  upgrades = "Améliorations", wish = "Liste de souhaits", upcoming = "Objets à venir", lookup = "Tous les objets", bags = "Sacs et banque",
  ah = "Hôtel des ventes", instances = "Donjons et raids", saves = "Raids de la semaine", reals = "Réaux de Terremine", attune = "Harmonisations", books = "Livres de bibliothèque", pvp = "JcJ", learn = "Recettes à apprendre", plan = "Monter son métier",
  cost = "Coûts et bénéfices", shop = "Liste de courses", chars = "Mes personnages", settings = "Réglages" }
local function good(k, entry)
  local title = clean(hub.pageTitle._text)
  check(k .. " : sa page, son entrée allumée", lit() == entry and (not TITLES[k] or title:find(TITLES[k], 1, true) == 1)
    and not clean(hub.free._text):find("pas pu s'afficher", 1, true), title)
  -- Quatre boutons au plus, sur la ligne du titre (les choix sont dans des listes)
  local n = 0
  for _, b in ipairs(hub.toolButtons) do if b:IsShown() then n = n + 1 end end
  check(k .. " : 4 boutons au plus", n <= 4, n)
end
for _, k in ipairs(KEYS) do
  hub.navButtons[k]._scripts.OnClick(hub.navButtons[k], "LeftButton"); RunTimers()
  good(k, k)
end

-- 2 bis) Le titre d'une page qui en a d'autres : un clic les propose, un choix l'ouvre
local VIEWS = {
  gear = { "gear", "sets", list = "Équipement | Ensembles" },
  chars = { "chars", "reps", "cquests", "pets", list = "Mes personnages | Réputations | Quêtes de classe | Familiers" },
  talents = { "talents", "trainer", list = "Talents | Sorts à apprendre" },
  upgrades = { "upgrades", "best3", "wish", "upcoming", "lookup", list = "Améliorations | Mes 3 meilleures | Liste de souhaits | Objets à venir | Tous les objets" },
  instances = { "instances", "saves", "reals", "attune", "books", list = "Donjons et raids | Raids de la semaine | Réaux de Terremine | Harmonisations | Livres de bibliothèque" },
  profs = { "recipes", "learn", "plan", "cost", "shop", list = "Recettes | Recettes à apprendre | Monter son métier | Coûts et bénéfices | Liste de courses | Caisses et commissions" } }
for entry, v in pairs(VIEWS) do
  hub.navButtons[entry]._scripts.OnClick(hub.navButtons[entry], "LeftButton"); RunTimers()
  check(entry .. " : ses pages en boutons au-dessus", views() == v.list, views())
  for _, k in ipairs(v) do ns:ShowHub(k); RunTimers(); good(k, entry); check(k .. " : boutons des pages", hasViews() and not hub.titleViews:IsShown()) end
end
for _, k in ipairs({ "home", "transmog", "bags", "ah", "pvp", "settings" }) do
  ns:ShowHub(k); check(k .. " : une seule page, pas de boutons de pages", not hasViews())
end
ns:ShowHub("instances"); hub.instSel = 1584; ns:ShowHub("instances")
check("fiche d'un donjon : « ← Retour », pas de boutons de pages", hub.toolFirst and not hasViews())
hub.instSel = false

-- 3) Anciennes adresses (commandes, liens) : toujours bonnes
ns:ShowHub("progress")
check("« Progression » : le tableau de bord, avec l'évolution", hub.page == "home" and lit() == "home")
ns:ShowHub("recipes")
check("« recettes »", hub.page == "profs" and (hub.profTab or "book") == "book" and lit() == "profs")
ns:ShowHub("shop")
check("« Liste de courses »", hub.page == "profs" and hub.profTab == "list" and lit() == "profs")
hub.profTab = "unknown"; ns:ShowHub("profs")
check("ancienne vue des métiers inconnue : les recettes", lit() == "profs" and hub.craftView.mid:IsShown())
ns:ShowHub("confort")
check("« Confort » : dans les réglages", hub.page == "settings" and lit() == "settings")

-- 4) Compteurs : sur l'entrée du sujet ; chaque page a le sien dans la liste du titre
ns:ShowHub("trainer")
local n = hub.pageCounts and hub.pageCounts.trainer
check("pastille de « Sorts à apprendre » sur Talents", type(n) == "number" and n > 0 and hub.navButtons.talents.badge:IsShown()
  and clean(hub.navButtons.talents.badge.text._text) == (n > 99 and "99+" or tostring(n)), n)
ns:ToggleWish(19019)
ns:ShowHub("upgrades")
check("la liste de souhaits n'allume pas la pastille d'Améliorations", hub.pageCounts.wish == 1
  and clean(hub.navButtons.upgrades.badge.text._text) ~= "" and hub.navButtons.upgrades.badge:IsShown() == (hub.pageCounts.upgrades ~= nil))
local wish
for _, b in ipairs(rawget(hub, "viewButtons") or {}) do if b and b._shown and b.text._text:find("Liste de souhaits", 1, true) then wish = clean(b.text._text) end end
check("son compteur est sur son bouton", wish and wish:find("1$") ~= nil, wish)

-- 5) Réglages › Menu : une ligne par entrée ; masquée, elle part, la commande l'ouvre encore
check("une ligne par entrée, sauf l'accueil et les réglages", (function()
  local l = 0
  for _, k in ipairs(KEYS) do if ns.ConfortRow("page:" .. k) then l = l + 1 end end
  return l == #KEYS - 2 and not ns.ConfortRow("page:home") and not ns.ConfortRow("page:settings")
end)())
ns:ShowSettings("menu")
ns:SetConfort("page:upgrades", false)
local r2 = row()
check("masquée : plus d'entrée", hub.navButtons.upgrades == nil and entries() == #KEYS - 1 and not r2:find("Améliorations", 1, true), r2)
ns:ShowHub("upcoming")
check("ouverte quand même par commande", hub.page == "upcoming" and clean(hub.pageTitle._text) == "Objets à venir" and lit() == "")
ns:SetConfort("page:upgrades", true)
check("réaffichée", hub.navButtons.upgrades ~= nil and row() == ALL)
for _, k in ipairs({ "upgrades", "bags", "ah" }) do ns:SetConfort("page:" .. k, false) end
r2 = row()
check("groupe entièrement masqué : pas de trait en trop", r2 == "Accueil Équipement Transmo Talents | Donjons JcJ Métiers Hauts faits Héritage | Persos" and hub.navSepsBy.perso == 2, r2)
for _, k in ipairs({ "upgrades", "bags", "ah" }) do ns:SetConfort("page:" .. k, true) end
check("groupe réaffiché", row() == ALL and hub.navSepsBy.perso == 3)
-- Ordre des boutons choisi par le joueur (Réglages › Menu, vu dans OneForAll)
do
  local menu
  local oldMenu = ns._OpenChoiceMenu
  ns._OpenChoiceMenu = function(_, e, pick) menu = { e = e, pick = pick } end
  ns.ConfortRow("navOrderPerso").run(CreateFrame("Button"))
  local hasHome = false
  for _, e in ipairs(menu.e) do if e[1] == "home" or e[1] == "settings" then hasHome = true end end
  check("ordre des boutons : « Ordre de départ », puis les pages (ni l'accueil ni la roue)", menu.e[1][1] == "_reset" and menu.e[2][1] == "gear" and not hasHome, menu.e[2] and menu.e[2][1])
  menu.pick("chars")
  local after = row()
  check("Persos en premier, juste après l'accueil ; sans traits", after:find("^Accueil Persos Équipement") and not after:find("|", 1, true) and hub.navSepsBy.perso == 0, after)
  check("la liste reste ouverte, dans le nouvel ordre", menu.e[2][1] == "chars")
  check("les réglages restent en bas", hub.topNav.gear == hub.navButtons.settings)
  menu.pick("_reset")
  check("ordre de départ : le menu d'avant", row() == ALL and ns.db.navOrder.perso == nil, row())
  ns._OpenChoiceMenu = oldMenu
end

-- 6) Infobulle d'une entrée : son nom, ce qu'on y trouve
local lines = {}
GameTooltip.AddLine = function(_, t) lines[#lines + 1] = clean(t) end
ns.db.navCollapsed = true -- (infobulle seulement menu replié, 21/12/2026)
hub.navButtons.profs._scripts.OnEnter(hub.navButtons.profs)
ns.db.navCollapsed = nil
local quiet = {}
GameTooltip.AddLine = function(_, t) quiet[#quiet + 1] = t end
hub.navButtons.profs._scripts.OnEnter(hub.navButtons.profs)
check("menu déplié : pas d'infobulle sur la page", #quiet == 0)
GameTooltip.AddLine = function(_, t) lines[#lines + 1] = clean(t) end
check("infobulle : nom et description", lines[1] == "Métiers" and (lines[2] or "") ~= "", table.concat(lines, " / "))
hub.navButtons.profs._scripts.OnLeave(hub.navButtons.profs)

-- 7) Menu de la guilde : le sien (détail : test_guild_menu.lua) ; retour
ns:ShowHub("g:members")
-- (21/12/2026 : menu unique ; le groupe de la guilde déplié, celui du personnage replié à son titre, la roue toujours là)
local mine = hub.topNav.sides.all.buttons
check("guilde : son groupe déplié, celui du personnage replié", hub.navGuild and not mine.home._shown and mine.settings._shown and mine["g:members"]._shown and not hasViews())
ns:ShowHub("wish")
check("retour côté personnage", not hub.navGuild and mine.home._shown and lit() == "upgrades"
  and not mine["g:members"]._shown)

-- 8) Flèche des listes déroulantes : un caractère que la police de l'addon contient, jamais « ▾ »
ns:ShowHub("bags")
local b = hub.toolButtons[1]
-- (20/12/2026, « Tout en boutons » : 5 choix au plus, un bouton chacun, celui en cours allumé, sans flèche)
local segs, on = 0, 0
for _, x in ipairs(rawget(b, "segs") or {}) do if x._shown then segs = segs + 1; if x.active then on = on + 1 end end end
check("« Afficher » : un bouton par choix, celui en cours allumé, sans flèche", segs >= 2 and on == 1 and not b.arrow:IsShown()
  and not b.text._shown and not b.text._text:find("▾", 1, true), segs .. " " .. on)
ns:ShowHub("home")
check("bouton ordinaire : pas de flèche", not b.arrow:IsShown() and b.arrowW == 0)

-- 9) Joueur qui avait masqué des pages dans l'ancien menu (une entrée par page) : un sujet ne part que si toutes ses pages
-- l'étaient
EVENT_FRAMES, WFO_DB = {}, { hiddenPages = { wish = true, upcoming = true, saves = true, pvp = true, profs = true, learn = true, cost = true, shop = true } }
ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
local h = ns.db.hiddenPages
-- Guilde : « Dispos » et « Accès » ont rejoint « Raids »
local function guilde(t) EVENT_FRAMES, WFO_DB = {}, { hiddenPages = t, hiddenPagesV2 = true }; ns = LoadAddon("FORGEVER"); FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers(); return ns.db.hiddenPages end
local g = guilde({ ["g:events"] = true, ["g:me"] = true, ["g:bank"] = true })
check("« Raids » masquée, pas les deux autres : elle revient ; la banque reste masquée", not g["g:events"] and not g["g:me"] and g["g:bank"])
g = guilde({ ["g:events"] = true, ["g:avail"] = true, ["g:att"] = true })
check("les trois masquées : « Raids » reste masquée", g["g:events"] and not g["g:avail"] and not g["g:att"])
check("anciennes pages masquées reprises", not h.upgrades and not h.wish and not h.upcoming and not h.instances and h.pvp and h.profs)

if fails > 0 then print("LUA ERROR " .. fails .. " échec(s)") os.exit(1) end
print("MENU OK")
