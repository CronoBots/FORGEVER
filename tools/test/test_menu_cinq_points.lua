-- 01/01/2027 : huit onglets (prénom, équipement, classe, PvE, PvP, métiers, HV, guilde), un seul cadre, l'accueil sans liste.
-- Le menu rangé (31/12/2026, « regarde le menu horizontal/vertical de chaque onglet », choix « les cinq points », « sans
-- rien perdre mais en optimisant tout ») : onglets du haut dans l'ordre où on joue, petits titres de groupe dans
-- Personnage et Guilde, Équipement trié par usage, Monde qui reçoit deux pages. Et surtout : aucune page perdue.
dofile("tools/test/test_drakotan.lua")
local fails = 0
local function check(label, ok, why) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why ~= nil) and (" · " .. tostring(why)) or "")); if not ok then fails = fails + 1 end end
local function clean(s) return (tostring(s or ""):gsub("|T.-|t", ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
UnitClass = function() return "Chasseur", "HUNTER" end
GetGuildInfo = function() return "Les Testeurs" end
ns:SetConfort("achievements", true) -- (coupés au départ : leurs pages ne sont là qu'une fois allumés)
MockFrame.SetSize = function(self, w, h) rawset(self, "_sw", w); rawset(self, "_sh", h) end
MockFrame.SetPoint = function(self, ...) rawset(self, "_lastPoint", { ... }) end
ns:ShowHub("home")
local hub = WFOHubFrame
local HX = ns.HubEnv and ns.HubEnv.HX or ns._HX
local S = ns._SUBJECTS.perso
local function isMark(k) return k == "-" or k:sub(1, 1) == "#" end
local function row() local t = {}; for _, o in ipairs(hub.topNav.row) do t[#t + 1] = o.b and clean(o.b.label._text) or o.title and ("#" .. o.title) or "|" end return table.concat(t, " ") end
local function tab(k) local b = hub.tabButtons[k]; b._scripts.OnClick(b, "LeftButton"); RunTimers() end

-- 1. Rien de perdu : toutes les pages du menu d'avant y sont encore, chacune une seule fois
local BEFORE = { "home", "talents", "trainer", "cquests", "reps", "achievements", "stats", "heritage", "attune", "books", "collection", "crates", "reals", "bags", "chars",
  "gear", "enchants", "sets", "upgrades", "wish", "lookup", "transmog", "pets", "craftsum", "recipes", "learn", "plan", "find", "shop", "cost", "ah",
  "instances", "saves", "skull", "g:speed", "pvp", "pvpshop", "g:pvp", "rares",
  "g:overview", "g:members", "g:map", "g:me", "g:events", "g:att", "g:gear", "g:bank", "g:artisans", "g:ach" }
local at, twice, n = {}, {}, 0
for _, s in ipairs(S) do for _, k in ipairs(s[4]) do if not isMark(k) then n = n + 1; if at[k] then twice[#twice + 1] = k end; at[k] = s[1] end end end
local lost = {}
for _, k in ipairs(BEFORE) do if not at[k] then lost[#lost + 1] = k end end
check("aucune page perdue", #lost == 0, table.concat(lost, " "))
check("aucune page en double, aucune en plus", #twice == 0 and n == #BEFORE, n .. " / " .. #BEFORE .. " " .. table.concat(twice, " "))
local shown = {}
for _, s in ipairs(S) do
  tab(s[1])
  for _, k in ipairs(s[4]) do if not isMark(k) and k ~= "recipes" and k ~= "pvpshop" and k ~= "ah" and not (hub.navButtons[k] and hub.navButtons[k]:IsShown()) then shown[#shown + 1] = k end end
end
check("chaque page a sa ligne à gauche dans son onglet", #shown == 0, table.concat(shown, " ")) -- (Recettes, boutique, HV : une ligne par vue)

-- 2. En haut : dans l'ordre où on joue
local tabs = {}
for _, b in ipairs(hub.tabRow) do tabs[#tabs + 1] = b.subject[1] end
check("huit onglets : toi, équipement, classe, PvE, PvP, métiers, HV, guilde", table.concat(tabs, " ") == "home gear class dungeons pvp crafts auction guild", table.concat(tabs, " "))
local function said(k) return clean(hub.tabButtons[k].text._text) end
check("le prénom du personnage, puis le nom de sa classe", said("home") == "DRAKOTAN" and said("class") == "CHASSEUR" and said("dungeons") == "PVE" and said("pvp") == "PVP", said("home") .. " " .. said("class"))

-- 3. Onglet du personnage : trois petits titres, plus de trait
ns:ShowHub("reps")
check("personnage : trois groupes titrés",
  row() == "Vue d'ensemble #Progression Réputations Hauts faits Statistiques Héritage #Collections Montures et mascottes Livres #Mes affaires Sacs et banque Mes persos", row())
local heads = {}
for _, o in ipairs(hub.topNav.row) do if o.head then heads[#heads + 1] = o.head end end
check("les titres sont écrits et visibles", #heads == 3 and heads[1]._shown and heads[1]._text == "Progression" and heads[3]._text == "Mes affaires", heads[1] and heads[1]._text)
-- L'accueil : pas de liste, la page prend sa place, la fenêtre garde sa taille ; ailleurs un trait sépare la liste de la page
MockFrame.SetWidth = function(self, w) rawset(self, "_w", w) end
ns:ShowHub("home"); ns._PlaceNav()
local w0 = rawget(hub, "_w")
check("accueil : pas de liste à gauche, pas de trait", not hub.topNav:IsShown() and not hub.decor.split:IsShown() and ns._HomeWidth() == ns.HubEnv.BODY_W + 216)
ns:ShowHub("reps"); ns._PlaceNav()
check("autre page : la liste revient, séparée d'un trait, même fenêtre", hub.topNav:IsShown() and hub.decor.split:IsShown() and rawget(hub, "_w") == w0, tostring(w0))
ns:ShowHub("settings"); ns:ShowHub("home"); check("de retour des Réglages : toujours sans liste", not hub.topNav:IsShown())
-- Classe : sorts et talents, puis les familiers du chasseur
ns:ShowHub("talents")
check("classe : talents, sorts, quêtes, puis les familiers et le dressage",
  row() == "#Ta classe Talents Sorts à apprendre Quêtes de classe #Familiers Vue d'ensemble Familles Rangs à apprendre Meilleures bêtes Mes captures Toutes les bêtes #Dressage Techniques et rangs Plan de dressage Bien apprivoiser Maîtres des familiers", row())
-- Les lignes descendent sans se chevaucher et restent assez hautes pour être lues
local hMin, yLast, down, yPrev = 99, 0, true, 1
for _, o in ipairs(hub.topNav.row) do
  if o.b then
    hMin = math.min(hMin, rawget(o.b, "_sh") or 0)
    yLast = (rawget(o.b, "_lastPoint") or {})[3] or 0
    if yLast >= yPrev then down = false end
    yPrev = yLast
  end
end
check("treize lignes et trois titres : chaque ligne garde au moins 26 de haut", hMin >= 26, hMin)
check("une ligne sous l'autre, la dernière dans la fenêtre", down and yLast - hMin > -(774 - 56 - 38), yLast)

-- 4. Un groupe entièrement éteint : son titre part avec lui ; un groupe à moitié éteint garde le sien
for _, k in ipairs({ "collection", "books" }) do ns:SetConfort("page:" .. k, false) end
ns:ShowHub("reps")
check("groupe éteint : plus de titre « Collections »", not row():find("#Collections", 1, true) and row():find("#Progression", 1, true) ~= nil, row())
ns:SetConfort("page:books", true); ns:ShowHub("reps")
check("une page rallumée : le titre revient avec elle", row():find("#Collections Livres #Mes affaires", 1, true) ~= nil, row())
ns:SetConfort("page:collection", true)

-- 5. Menu replié : les titres ne tiennent pas, un trait fin tient leur place
ns.db.navCollapsed = true; ns:ShowHub("reps"); ns._PlaceNav(); ns._FitTopNav(hub.topNav)
local hid, lines = 0, 0
for _, o in ipairs(hub.topNav.row) do if o.head then if not o.head._shown then hid = hid + 1 end; if o.line and o.line._shown then lines = lines + 1 end end end
check("replié : trois titres cachés, trois traits", hid == 3 and lines == 3, hid .. " / " .. lines)
ns.db.navCollapsed = nil; ns:ShowHub("reps"); ns._PlaceNav(); ns._FitTopNav(hub.topNav)
hid, lines = 0, 0
for _, o in ipairs(hub.topNav.row) do if o.head then if o.head._shown then hid = hid + 1 end; if o.line and o.line._shown then lines = lines + 1 end end end
check("déplié : les titres reviennent, sans trait", hid == 3 and lines == 0, hid .. " / " .. lines)

-- 6. Équipement : ce qu'on regarde le plus d'abord ; les origines des ensembles se choisissent dans leur page
tab("gear"); tab("gear")
check("Équipement", row() == "Mon équipement Améliorations Liste de souhaits Enchantements Ensembles #Catalogue Tous les objets Transmo", row())
ns:ShowHub("sets")
local origin; for _, b in ipairs(hub.toolButtons) do if b:IsShown() and (rawget(b, "choices") or clean(b.text._text):find("Origine", 1, true)) then origin = true end end
check("Ensembles : le choix de l'origine est en haut de la page", origin == true)

-- 7. PvE : donjons, raids, accès, réaux, puis le monde
ns:ShowHub("saves")
check("PvE", row() == "#Donjons et raids Donjons et raids Raids de la semaine Accès aux raids Réaux de Terremine Vitesse des donjons #Monde Rares et coffres Monstres à marquer", row())
check("monstres à marquer et rares dans PvE, où trouver et caisses dans Métiers", at.skull == "dungeons" and at.rares == "dungeons" and at.find == "crafts" and at.crates == "crafts" and at.attune == "dungeons")

-- 8. Guilde
tab("guild"); tab("guild")
check("Guilde : trois groupes titrés",
  row() == "Vue d'ensemble #Membres Membres Carte Ma fiche #Raids Prochains raids Accès de chacun Équipement de chacun #En commun Banque Artisans Hauts faits", row())

-- 9. PvP : la boutique en deux lignes, ses rayons en haut de la page
tab("pvp"); tab("pvp")
check("PvP", (row():gsub("JcJ", "PvP")) == "Mon PvP Champs de bataille Mes parties #Récompenses À réunir Boutique #Comparer Classement PvP", row())
hub.navButtons["pvpshop:shop"].go(); RunTimers()
local function views() local b, t = hub.toolButtons[0], {}; for _, x in ipairs(b and b:IsShown() and b.segs or {}) do if x._shown then t[#t + 1] = (x.active and "*" or "") .. clean(x.text._text) end end return table.concat(t, " ") end
check("boutique : ses rayons en boutons, sa ligne allumée", views() == "*Tout Armures Armes et boucliers Sceaux Autres" and hub.navButtons["pvpshop:shop"].active, views())
PickChoice(hub.toolButtons[0], "Armes et boucliers"); check("un rayon d'un clic", views() == "Tout Armures *Armes et boucliers Sceaux Autres" and hub.navButtons["pvpshop:shop"].active, views())
hub.navButtons["pvpshop:goal"].go(); RunTimers(); check("« À réunir » : sa ligne, sans rayons", hub.navButtons["pvpshop:goal"].active and not hub.navButtons["pvpshop:shop"].active and views() == "", views())

-- 10. HV : ses quatre vues dans la liste
tab("auction")
check("HV", row() == "Acheter Vendre Tendances Portefeuille" and hub.navButtons["ah:buy"].active, row())
for k, t in pairs({ sell = "Vendre", trend = "Tendances", wallet = "Portefeuille", buy = "Acheter" }) do
  hub.navButtons["ah:" .. k].go(); RunTimers()
  check("HV › " .. t, hub.navButtons["ah:" .. k].active and clean(hub.pageTitle._text) == "Hôtel des ventes · " .. t, hub.pageTitle._text)
end

-- 11. Métiers : les autres sur une seule ligne, qui se déplie
do
  local keep = ns.MyProfessions
  ns.MyProfessions = function() return { { skillLine = 165, rank = 300 }, { skillLine = 393, rank = 290 }, { skillLine = 185, rank = 0 } } end
  ns:ShowHub("craftsum")
  check("Métiers", row() == "#Mes métiers Vue d'ensemble Travail du cuir Dépeçage Cuisine Secourisme Pêche Les 7 autres métiers #Outils À apprendre Monter son métier Coûts et bénéfices Liste de courses Où trouver Caisses", row())
  check("le niveau du métier au bout de sa ligne", hub.navButtons["recipes:165"].note._text == "300" and hub.navButtons["recipes:165"].note._shown and not hub.navButtons["recipes:185"].note._shown)
  hub.navButtons["recipes:more"].go()
  check("dépliée d'un clic", row():find("Les 7 autres métiers Alchimie Forge", 1, true) ~= nil, row())
  hub.navButtons["recipes:more"].go()
  check("repliée d'un autre", row():find("Les 7 autres métiers #Outils", 1, true) ~= nil, row())
  ns._CraftOpen(164); RunTimers()
  check("un des autres ouvert : la ligne s'ouvre d'elle-même", hub.navButtons["recipes:164"] and hub.navButtons["recipes:164"].active == true, row())
  ns.MyProfessions = keep
end

-- 12. Ordre choisi avant : il suit les sujets réunis
ns.db.navOrder = { tabs = { "world", "char", "crafts" } }; ns._BuildNav(hub)
local o = {}; for _, b in ipairs(hub.tabRow) do o[#o + 1] = b.subject[1] end
check("ancien ordre repris : Monde devient PvE, Personnage la classe", table.concat(o, " "):find("^home dungeons class crafts") ~= nil, table.concat(o, " "))
ns.db.navOrder = {}; ns._BuildNav(hub)
-- Pas chasseur : pas de titre « Familiers » vide
local U = UnitClass; UnitClass = function() return "Mage", "MAGE" end; ns._BuildNav(hub); ns:ShowHub("talents")
check("mage : sa classe, sans familiers", said("class") == "MAGE" and row() == "#Ta classe Talents Sorts à apprendre Quêtes de classe", row()); UnitClass = U; ns._BuildNav(hub)

print(fails == 0 and "MENU CINQ POINTS OK" or (fails .. " échec(s)"))
if fails > 0 then error(fails .. " échec(s)") end
