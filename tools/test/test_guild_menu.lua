-- Menu de la guilde (demandé le 10/12/2026) : horizontal, sous la bannière, 5 entrées et la roue des réglages au lieu
-- de 14 boutons ; les vues de chaque entrée en onglets, sur la ligne des outils ; la page prend toute la largeur.
-- « Mon personnage » garde son menu à gauche.
dofile("tools/test/wowmock.lua")
MockFrame.SetPoint = function(self, ...) rawset(self, "_lastPoint", { ... }) end
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
local fails = 0
local function check(label, ok, info)
  print((ok and "OK     " or "ÉCHEC  ") .. label .. (info ~= nil and (" · " .. tostring(info)) or "")); if not ok then fails = fails + 1 end
end
local function clean(t) return (tostring(t or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end

ns:ShowHub("g:overview")
local hub = WFOHubFrame
local function tabs()
  if not hub.groupTabs:IsShown() then return "" end
  local t = {}
  for _, b in ipairs(hub.groupTabs.buttons) do if b:IsShown() then t[#t + 1] = clean(b.text._text) .. (b.active and "*" or "") end end
  return table.concat(t, " | ")
end
local function menu()
  local t = {}
  for _, k in ipairs({ "g:overview", "g:members", "g:events", "g:crafts", "g:bank", "settings" }) do
    local b = hub.navButtons[k]
    if b then t[#t + 1] = (clean(b.label._text) ~= "" and clean(b.label._text) or "(roue)") .. (b.bar:IsShown() and "*" or "") end
  end
  return table.concat(t, " | ")
end
local function count() local n = 0 for _ in pairs(hub.navButtons) do n = n + 1 end return n end

-- 1) Le menu
check("cinq entrées et la roue", count() == 6 and menu() == "Accueil* | Membres | Sorties | Métiers | Banque | (roue)", menu())
check("barre sous la bannière, menu de gauche caché", hub.topNav:IsShown() and not hub.nav:IsShown())
check("page sur toute la largeur", ns.HubEnv.BODY_W == 1080 and ns.HubEnv.LIST_TOP == -60, ns.HubEnv.BODY_W)
check("accueil : ni titre ni onglets", tabs() == "" and not hub.pageTitle:IsShown() and not hub.pageSub:IsShown())

-- 2) Chaque vue : son onglet, son entrée, la bonne page
local VIEWS = {
  { "g:members", "Membres", "Liste* | Classes | Vitrine 3D | Carte | Ma fiche" }, { "g:classes", "Membres", "Liste | Classes* | Vitrine 3D | Carte | Ma fiche" },
  { "g:showcase", "Membres", "Liste | Classes | Vitrine 3D* | Carte | Ma fiche" }, { "g:map", "Membres", "Liste | Classes | Vitrine 3D | Carte* | Ma fiche" },
  { "g:me", "Membres", "Liste | Classes | Vitrine 3D | Carte | Ma fiche*" },
  { "g:events", "Sorties", "Raids* | Disponibilités | Accès | Équipement | Effort de guilde" }, { "g:avail", "Sorties", "Raids | Disponibilités* | Accès | Équipement | Effort de guilde" },
  { "g:att", "Sorties", "Raids | Disponibilités | Accès* | Équipement | Effort de guilde" }, { "g:gear", "Sorties", "Raids | Disponibilités | Accès | Équipement* | Effort de guilde" },
  { "g:tasks", "Sorties", "Raids | Disponibilités | Accès | Équipement | Effort de guilde*" },
  { "g:crafts", "Métiers", "Recettes* | Favoris | Artisans | Cooldown | Liste de courses" }, { "g:fav", "Métiers", "Recettes | Favoris* | Artisans | Cooldown | Liste de courses" },
  { "g:artisans", "Métiers", "Recettes | Favoris | Artisans* | Cooldown | Liste de courses" }, { "g:cds", "Métiers", "Recettes | Favoris | Artisans | Cooldown* | Liste de courses" },
  { "g:shop", "Métiers", "Recettes | Favoris | Artisans | Cooldown | Liste de courses*" },
  { "g:bank", "Banque", "Contenu* | Historique" }, { "g:banklog", "Banque", "Contenu | Historique*" },
}
for _, v in ipairs(VIEWS) do
  ns:ShowHub(v[1])
  check(v[1] .. " : onglets et entrée allumée", tabs() == v[3] and menu():find(v[2] .. "*", 1, true) ~= nil and ns._GuildPageKey() == v[1]
    and not clean(hub.free._text):find("pas pu s'afficher", 1, true), tabs())
end

-- 3) Clics : entrée du menu → sa première vue ; onglet → sa vue
local function click(b) b._scripts.OnClick(b, "LeftButton") end
click(hub.navButtons["g:crafts"])
check("clic sur « Métiers » : les recettes", tabs():find("^Recettes%*") ~= nil and hub.gCraftView == "list")
for _, b in ipairs(hub.groupTabs.buttons) do if b:IsShown() and clean(b.text._text) == "Artisans" then click(b) break end end
check("clic sur l'onglet « Artisans »", hub.gCraftView == "who" and tabs():find("Artisans*", 1, true) ~= nil)
click(hub.navButtons["g:events"])
check("clic sur « Sorties » : les raids", hub.gtab == "events" and hub.gEvView == "list")

-- 4) Outils sur la même ligne que les onglets, calés à droite
ns:ShowHub("g:members")
local p = rawget(hub.toolbar, "_lastPoint")
check("outils à droite, à la hauteur des onglets", p and p[1] == "TOPRIGHT" and not hub.toolLine:IsShown())
check("titre caché quand les onglets le disent", not hub.pageTitle:IsShown())

-- 5) Fiche d'un membre : « ← Retour » et son nom à la place des onglets
ns._GuildOpenSheet("Drakotan")
check("fiche : pas d'onglets, « Retour » à gauche puis le nom", tabs() == "" and hub.toolFirst and hub.pageTitle:IsShown()
  and clean(hub.pageTitle._text) == "Drakotan" and rawget(hub.toolbar, "_lastPoint")[1] == "TOPLEFT", hub.pageTitle._text)
click(hub.toolButtons[1])
check("retour à la liste", tabs():find("^Liste%*") ~= nil and not hub.toolFirst)

-- 6) Vues masquées dans les réglages : l'onglet part ; toutes masquées : l'entrée aussi ; anciens choix gardés
local function toggle(...)
  for _, k in ipairs({ ... }) do
    ns:ShowHub("settings:guild")
    for _, r in ipairs(hub.rows) do if r:IsShown() and r.data and r.data.key == "page:" .. k then r.data.onClick() break end end
  end
end
toggle("g:map", "g:bank")
ns:ShowHub("g:members")
check("carte masquée : son onglet part", tabs() == "Liste* | Classes | Vitrine 3D | Ma fiche", tabs())
check("banque masquée : plus d'entrée", hub.navButtons["g:bank"] == nil and count() == 5)
ns:ShowHub("g:map")
check("ouverte quand même par commande : son onglet revient le temps de la visite", tabs() == "Liste | Classes | Vitrine 3D | Carte* | Ma fiche", tabs())
toggle("g:map", "g:bank", "g:members")
check("banque réaffichée", hub.navButtons["g:bank"] ~= nil)
ns:ShowHub("g:overview")
click(hub.navButtons["g:members"])
check("première vue masquée : l'entrée ouvre la suivante", ns._GuildPageKey() == "g:classes", ns._GuildPageKey())
toggle("g:members")

-- 7) Réglages : deux colonnes, une ligne par vue
ns:ShowHub("settings:guild")
local names, left, right = {}, 0, 0
for _, r in ipairs(hub.rows) do
  if r:IsShown() and r.data then
    if r.data.col == 2 then right = right + 1 else left = left + 1 end
    if r.data.key and tostring(r.data.key):find("^page:") then names[#names + 1] = clean(r.data.title) end
  end
end
check("réglages : « Membres › Classes », « Banque »", table.concat(names, " | "):find("Membres › Classes", 1, true) and table.concat(names, " | "):find("| Banque", 1, true), #names)
check("réglages : deux colonnes", left > 5 and right > 10, left .. " / " .. right)
check("roue allumée", hub.navButtons.settings.bar:IsShown())

-- 8) Retour côté personnage, puis guilde : chacun sa disposition
ns:ShowHub("upgrades")
check("« Mon personnage » : menu à gauche, page et listes à leur place", hub.nav:IsShown() and not hub.topNav:IsShown()
  and ns.HubEnv.BODY_W == 868 and ns.HubEnv.LIST_TOP == -100 and hub.pageTitle:IsShown() and hub.pageSub:IsShown() and hub.toolLine:IsShown())
ns:ShowHub("g:overview")
check("guilde : de nouveau le menu horizontal", hub.topNav:IsShown() and not hub.nav:IsShown() and ns.HubEnv.BODY_W == 1080)

if fails > 0 then print("LUA ERROR " .. fails .. " échec(s)") os.exit(1) else print("MENU DE LA GUILDE OK") end
