-- Pages de la guilde dans le menu unique (21/12/2026, « il faut bien séparer la partie guilde de personnage », choix
-- « Tout dans Guilde ») : cinq entrées sous le titre « Guilde », leurs autres pages en onglets. La page garde sa largeur ; ses boutons sont sur la ligne du titre.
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
-- Page → son entrée du menu
local ORDER = { "g:overview", "g:members", "g:showcase", "g:map", "g:me", "g:events", "g:avail", "g:att", "g:gear", "g:speed", "g:pvp", "g:ach", "g:crafts", "g:artisans", "g:shop", "g:bank", "settings" }
local ENTRY = { ["g:crafts"] = "recipes", ["g:shop"] = "shop", settings = "", ["g:showcase"] = "g:members", ["g:avail"] = "g:events" } -- (le reste : sa propre ligne)
ns:SetConfort("achievements", true); ns:ShowHub("g:overview")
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
local function count() local n = 0 for k in pairs(hub.navButtons) do if k:find("^g:") then n = n + 1 end end return n end
local function click(b) b._scripts.OnClick(b, "LeftButton") end

-- 1) L'onglet « Guilde » : ses pages à gauche (21/12/2026, « Onglets + pages à gauche »)
local function row() local t = {} for _, o in ipairs(hub.topNav.row) do t[#t + 1] = o.b and clean(o.b.label._text) or o.title and ("#" .. o.title) or "|" end return table.concat(t, " ") end
-- (31/12/2026 : un petit titre par groupe à la place des traits)
local ROW = "Vue d'ensemble #Membres Membres Carte Ma fiche #Raids Prochains raids Accès aux raids Équipement #Métiers et banque Banque Artisans #Classements Hauts faits"
check("onglet Guilde : douze pages avec le JcJ", count() == 12 and row() == ROW and hub.subject[1] == "guild", count() .. " " .. row())
check("liste à gauche (topNav), plus l'ancien menu", rawget(hub, "topNav") ~= nil and rawget(hub, "nav") == nil)
check("page sur toute la largeur", ns.HubEnv.BODY_W == 1160 and ns.HubEnv.LIST_TOP == -60, ns.HubEnv.BODY_W)
check("accueil : pas de titre", not hub.pageTitle:IsShown() and lit() == "g:overview")
check("plus de barre d'onglets", rawget(hub, "groupTabs") == nil)
-- Liste : les entrées l'une sous l'autre
local ys, down = {}, true
for _, o in ipairs(hub.topNav.row) do if o.b then local pt = rawget(o.b, "_lastPoint"); ys[#ys + 1] = pt and pt[3] or 0 end end
for i = 2, #ys do if not (ys[i] < ys[i - 1]) then down = false end end
check("les entrées l'une sous l'autre, dans la fenêtre", down and #ys >= 10 and ys[#ys] > -(760 - 59 - 6 - 8 - 26 - 26), table.concat(ys, ","))

-- 2) Un clic : la page, son titre, son entrée allumée (et elle seule)
local TITLES = { ["g:members"] = "Membres", ["g:showcase"] = "Aperçu 3D", ["g:map"] = "Carte", ["g:events"] = "Prochains raids",
  ["g:gear"] = "Équipement", ["g:speed"] = "Vitesse des donjons",
  ["g:artisans"] = "Artisans", ["g:shop"] = "Liste de courses", ["g:bank"] = "Banque de guilde", settings = "Réglages" }
for _, k in ipairs(ORDER) do
  ns:ShowHub(k); RunTimers()
  local t = clean(hub.pageTitle._text)
  check(k .. " : sa page, son entrée allumée", lit() == (ENTRY[k] or k) and (not TITLES[k] or t:find(TITLES[k], 1, true) == 1)
    and not clean(hub.free._text):find("pas pu s'afficher", 1, true), t .. " : " .. tools())
end
ns:ShowHub("g:me")
check("en-tête : pas de spé dans la barre du haut", not hub.specButton:IsShown() and not hub.sheetButton:IsShown())
for k, tab in pairs({ ["g:pvp"] = "pvp", ["g:crafts"] = "crafts", ["g:shop"] = "crafts", ["g:bank"] = "guild" }) do ns:ShowHub(k); check(k .. " : onglet " .. tab, hub.subject[1] == tab, hub.subject[1]) end
-- Vues sans entrée : celle de leur page s'allume, le titre dit où on est
for _, v in ipairs({ { "g:classes", "g:members", "Membres par classe" }, { "g:specs", "g:members", "Membres par spécialisation" },
  { "g:fav", "g:crafts", "Recettes favorites" }, { "g:banklog", "g:bank", "Historique de la banque" }, { "g:cds", "g:artisans", "Artisans" } }) do
  ns:ShowHub(v[1])
  check(v[1] .. " : " .. v[3], lit() == (ENTRY[v[2]] or v[2]) and clean(hub.pageTitle._text) == v[3], clean(hub.pageTitle._text) .. " · " .. lit())
end

-- 3) Les choix sont dans des listes : classes et spécialisations dans « Trier par »
ns:ShowHub("g:members")
check("membres : « Voir », « Montrer », les rerolls et le tri", ToolText(hub.toolButtons[0]) == "Voir : Portraits" and tools() == "Montrer : Tous | Rerolls | Trier par : iLvl", tools())
PickChoice(hub.toolButtons[3], "Classe")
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
if fav then click(fav); check("clic : les recettes favorites", clean(hub.pageTitle._text) == "Recettes favorites" and lit() == "recipes") end

-- 6) Fiche d'un membre : « ← Retour » et son nom
ns:ShowHub("g:members")
ns._GuildOpenSheet("Drakotan")
check("fiche : « Retour » à gauche puis le nom", hub.toolFirst and hub.pageTitle:IsShown() and clean(hub.pageTitle._text) == "Drakotan"
  and rawget(hub.toolButtons[1], "_lastPoint")[4] == 0, hub.pageTitle._text)
click(hub.toolButtons[1])
check("retour à la liste", clean(hub.pageTitle._text) == "Membres" and not hub.toolFirst)

-- 7) Pages éteintes dans les réglages : l'onglet part, la commande l'ouvre encore
local function toggle(...)
  ns:ShowHub("settings:guild")
  for _, k in ipairs({ ... }) do ns:SetConfort("page:" .. k, not ns:Confort("page:" .. k)) end
end
toggle("g:map", "g:bank")
ns:ShowHub("g:members"); check("carte éteinte : plus de ligne", not row():find("Carte", 1, true), row())
check("banque éteinte : plus d'entrée", hub.navButtons["g:bank"] == nil)
ns:ShowHub("g:map")
check("ouverte quand même par commande, dans son onglet", clean(hub.pageTitle._text) == "Carte" and lit() == "" and hub.subject[1] == "guild")
toggle("g:map", "g:bank")
ns:ShowHub("g:members"); check("rallumées", row() == ROW, row())

-- 8) Réglages uniques (19/12/2026) : les sujets du personnage et de la guilde ensemble ; « Menu » a une ligne par
-- onglet, « Ce que tu utilises » un interrupteur par sujet
ns:ShowHub("settings:guild")
local cats = {}
for _, b in ipairs(hub.settingsView.nav) do -- (cinq onglets, leurs sujets l'un sous l'autre ; 21/12/2026)
  if b:IsShown() then
    b._scripts.OnClick(b)
    for _, r in ipairs(hub.settingsView.rows) do if r:IsShown() and r.x and r.x.topic then cats[#cats + 1] = clean(r.name._text) end end
  end
end
check("sujets : personnage et guilde ensemble", table.concat(cats, " | "):find("Guilde", 1, true) ~= nil and table.concat(cats, " | "):find("Minicarte", 1, true) ~= nil, table.concat(cats, " | "))
check("titre : Réglages, sans côté", clean(hub.pageTitle._text) == "Réglages", hub.pageTitle._text)
local names = {}
for _, x in ipairs((ns._ConfortRows("menu"))) do if x.key and x.key:find("^page:g:") then names[#names + 1] = x.label end end
-- (13 : les pages d'un même sujet se masquent aussi, demandé le 12/12/2026 : « Disponibilités », « Accès aux raids »…)
check("une ligne par onglet de la guilde", #names == 9 and table.concat(names, " | "):find("Disponibilités", 1, true) ~= nil and table.concat(names, " | "):find("Équipement", 1, true) ~= nil, #names .. " " .. table.concat(names, " | "))

-- 9) D'une page à l'autre : les mêmes onglets, à la même place ; à gauche, les pages du sujet ouvert seulement
local function tabs() local t = {} for _, b in ipairs(hub.tabRow) do t[#t + 1] = b.subject[2] end return table.concat(t, " ") end
ns:ShowHub("upgrades"); local before = tabs()
check("page du personnage : l'onglet Guilde là, ses pages cachées", before:find("Guilde", 1, true) and not hub.navButtons["g:overview"]:IsShown() and not hub.navGuild)
ns:ShowHub("g:overview")
check("page de la guilde : les onglets n'ont pas bougé", tabs() == before and not hub.navButtons.upgrades:IsShown() and hub.navButtons["g:bank"]:IsShown() and hub.navGuild, tabs())

if fails > 0 then print("LUA ERROR " .. fails .. " échec(s)") os.exit(1) else print("MENU DE LA GUILDE OK") end
