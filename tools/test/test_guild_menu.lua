-- Menu de la guilde (demandé le 10/12/2026) : horizontal, sous la bannière ; une entrée par vue, plus aucun onglet
-- (« il y a beaucoup trop de sous-menus, je préfère un menu principal plus chargé »). La page prend toute la largeur ;
-- ses boutons sont sur la ligne du titre.
dofile("tools/test/wowmock.lua")
MockFrame.SetPoint = function(self, ...) rawset(self, "_lastPoint", { ... }) end
MockFrame.SetWidth = function(self, w) rawset(self, "_w", w) end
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
local ORDER = { "g:overview", "g:members", "g:showcase", "g:map", "g:me", "g:events", "g:avail", "g:att", "g:gear", "g:tasks", "g:crafts", "g:artisans", "g:shop", "g:bank", "settings" }
local function menu()
  local t = {}
  for _, k in ipairs(ORDER) do
    local b = hub.navButtons[k]
    if b then t[#t + 1] = clean(b.label._text) ~= "" and clean(b.label._text) or "(roue)" end
  end
  return table.concat(t, " | ")
end
local function lit()
  local t = {}
  for k, b in pairs(hub.navButtons) do if b.bar:IsShown() then t[#t + 1] = k end end
  return table.concat(t, " ")
end
local function tools()
  local t = {}
  for _, b in ipairs(hub.toolButtons) do if b:IsShown() then t[#t + 1] = clean(b.text._text):gsub("|T.-|t ?", "") end end
  return table.concat(t, " | ")
end
local function tool(label) for _, b in ipairs(hub.toolButtons) do if b:IsShown() and clean(b.text._text):gsub("|T.-|t ?", "") == label then return b end end end
local function count() local n = 0 for _ in pairs(hub.navButtons) do n = n + 1 end return n end
local function click(b) b._scripts.OnClick(b, "LeftButton") end

-- 1) Le menu : quatorze entrées et la roue, rangées par usage
check("quatorze entrées et la roue", count() == 15 and menu() == "Accueil | Membres | Vitrine | Carte | Ma fiche | Raids | Dispos | Accès | Équipement | Effort | Recettes | Artisans | Courses | Banque | (roue)", menu())
check("quatre traits entre les groupes", #hub.navSeps == 4)
check("barre sous la bannière, plus de menu à gauche", rawget(hub, "topNav") ~= nil and rawget(hub, "nav") == nil and #hub.topNav.rows == 1)
check("page sur toute la largeur", ns.HubEnv.BODY_W == 1080 and ns.HubEnv.LIST_TOP == -60, ns.HubEnv.BODY_W)
check("accueil : pas de titre", not hub.pageTitle:IsShown() and lit() == "g:overview")
check("plus de barre d'onglets", rawget(hub, "groupTabs") == nil)
-- Largeurs : toutes les entrées tiennent entre le bord gauche et la roue
local w = 0
for k, b in pairs(hub.navButtons) do if k ~= "settings" then w = w + (tonumber(rawget(b, "_w")) or 0) end end
check("les entrées tiennent sur une ligne", w > 500 and w <= 1010, w)

-- 2) Un clic : la page, son titre, son entrée allumée (et elle seule)
local TITLES = { ["g:members"] = "Membres", ["g:showcase"] = "Vitrine 3D", ["g:map"] = "Carte", ["g:me"] = "Ma fiche", ["g:events"] = "Prochains raids",
  ["g:avail"] = "Disponibilités", ["g:att"] = "Accès aux raids", ["g:gear"] = "Équipement des membres", ["g:tasks"] = "Effort de guilde",
  ["g:artisans"] = "Artisans", ["g:shop"] = "Liste de courses", ["g:bank"] = "Banque de guilde", settings = "Réglages" }
for _, k in ipairs(ORDER) do
  click(hub.navButtons[k]); RunTimers()
  local t = clean(hub.pageTitle._text)
  check(k .. " : sa page, son entrée allumée", lit() == k and (not TITLES[k] or t:find(TITLES[k], 1, true) == 1)
    and not clean(hub.free._text):find("pas pu s'afficher", 1, true), t .. " : " .. tools())
end
-- Vues sans entrée : celle de leur page s'allume, le titre dit où on est
for _, v in ipairs({ { "g:classes", "g:members", "Membres par classe" }, { "g:specs", "g:members", "Membres par spécialisation" },
  { "g:fav", "g:crafts", "Recettes favorites" }, { "g:banklog", "g:bank", "Historique de la banque" }, { "g:cds", "g:artisans", "Artisans" } }) do
  ns:ShowHub(v[1])
  check(v[1] .. " : " .. v[3], lit() == v[2] and clean(hub.pageTitle._text) == v[3], clean(hub.pageTitle._text) .. " · " .. lit())
end

-- 3) Les choix sont dans des listes : classes et spécialisations dans « Trier par »
ns:ShowHub("g:members")
check("membres : quatre filtres et « Trier par »", tools() == "Tous | En ligne | Rerolls | En ligne en premier | Trier par : iLvl", tools())
PickChoice(hub.toolButtons[5], "Classe")
check("« Trier par : classe » : les membres par classe", clean(hub.pageTitle._text) == "Membres par classe" and tools():find("Trier par : classe", 1, true) ~= nil, tools())
PickChoice(tool("Trier par : classe"), "Spécialisation")
check("puis par spécialisation", clean(hub.pageTitle._text) == "Membres par spécialisation")
PickChoice(tool("Trier par : spécialisation"), "Nom")
check("retour à la liste, triée par nom", clean(hub.pageTitle._text) == "Membres" and tools():find("Trier par : nom", 1, true) ~= nil, tools())

-- 4) Banque : l'historique s'ouvre depuis la page, « ← Banque » ramène
ns:ShowHub("g:bank")
click(tool("Dépôts et retraits"))
check("historique : « ← Banque » à gauche du titre", hub.toolFirst and hub.toolButtons[1].text._text == "← Banque" and rawget(hub.toolButtons[1], "_lastPoint")[4] == 0
  and lit() == "g:bank", tools())
click(hub.toolButtons[1])
check("retour à la banque", clean(hub.pageTitle._text) == "Banque de guilde" and not hub.toolFirst)

-- 5) Recettes : Favoris dans la colonne des métiers
ns:ShowHub("g:crafts")
local fav
for _, b in ipairs(hub.craftView.nav) do if b:IsShown() and clean(b.name._text) == "Favoris" then fav = b end end
check("« Favoris » dans la colonne de gauche", fav ~= nil)
if fav then click(fav); check("clic : les recettes favorites", clean(hub.pageTitle._text) == "Recettes favorites" and lit() == "g:crafts") end

-- 6) Fiche d'un membre : « ← Retour » et son nom
ns:ShowHub("g:members")
ns._GuildOpenSheet("Drakotan")
check("fiche : « Retour » à gauche puis le nom", hub.toolFirst and hub.pageTitle:IsShown() and clean(hub.pageTitle._text) == "Drakotan"
  and rawget(hub.toolButtons[1], "_lastPoint")[4] == 0, hub.pageTitle._text)
click(hub.toolButtons[1])
check("retour à la liste", clean(hub.pageTitle._text) == "Membres" and not hub.toolFirst)

-- 7) Pages masquées dans les réglages : l'entrée part, la commande l'ouvre encore
local function toggle(...)
  for _, k in ipairs({ ... }) do
    ns:ShowHub("settings:guild")
    for _, r in ipairs(hub.rows) do if r:IsShown() and r.data and r.data.key == "page:" .. k then r.data.onClick() break end end
  end
end
toggle("g:map", "g:bank")
check("carte et banque masquées", hub.navButtons["g:map"] == nil and hub.navButtons["g:bank"] == nil and count() == 13)
check("groupe entièrement masqué : pas de trait en trop", #hub.navSeps == 3, #hub.navSeps)
ns:ShowHub("g:map")
check("ouverte quand même par commande", clean(hub.pageTitle._text) == "Carte" and lit() == "")
toggle("g:map", "g:bank")
check("réaffichées", hub.navButtons["g:map"] ~= nil and hub.navButtons["g:bank"] ~= nil and #hub.navSeps == 4)

-- 8) Réglages : deux colonnes, une ligne par page
ns:ShowHub("settings:guild")
local names, left, right = {}, 0, 0
for _, r in ipairs(hub.rows) do
  if r:IsShown() and r.data then
    if r.data.col == 2 then right = right + 1 else left = left + 1 end
    if r.data.key and tostring(r.data.key):find("^page:") then names[#names + 1] = clean(r.data.title) end
  end
end
check("réglages : une ligne par page, avec son nom complet", #names == 13 and table.concat(names, " | "):find("Disponibilités", 1, true) ~= nil, table.concat(names, " | "))
check("réglages : deux colonnes", left > 5 and right > 10, left .. " / " .. right)

-- 9) Retour côté personnage, puis guilde : chacun son menu, la même disposition
ns:ShowHub("upgrades")
check("« Mon personnage » : son menu, page et listes à leur place", rawget(hub, "topNav") ~= nil and not hub.navGuild and hub.navButtons["g:members"] == nil
  and hub.navButtons.upgrades:IsShown() and ns.HubEnv.BODY_W == 1080 and ns.HubEnv.LIST_TOP == -60 and hub.pageTitle:IsShown() and hub.pageSub:IsShown())
ns:ShowHub("g:overview")
check("guilde : de nouveau son menu", hub.navGuild and hub.navButtons["g:members"]:IsShown() and hub.navButtons.upgrades == nil and count() == 15)

if fails > 0 then print("LUA ERROR " .. fails .. " échec(s)") os.exit(1) else print("MENU DE LA GUILDE OK") end
