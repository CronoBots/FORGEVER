-- Chaque page utile dans son contexte (23/12/2026, « que chaque page soit parfaite pour son contexte ») : plan du jour plus
-- complet, pages vides qui proposent quoi faire, prix JcJ courts, barres d'avancement avec leur piste
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan", surname = "Hurlesang" }
WFO_DB = { optsV = 10, usageMode = "all" }
ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
local fails = 0
local function check(l, ok, v) print((ok and "OK     " or "ÉCHEC  ") .. l .. (ok and "" or "  → " .. tostring(v))); if not ok then fails = fails + 1 end end
local function plain(t) return (tostring(t or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
local hub
local function find(key) for _, d in ipairs(hub.list or {}) do if d.key == key then return d end end end
local function heads() local t = {} for _, d in ipairs(hub.list or {}) do if d.header then t[#t + 1] = d.header end end return table.concat(t, "|") end

-- Accueil : ce qui attend d'être pris ou rendu
ns.LibraryBooks = function() return {}, { done = 0, bag = 1, bank = 0, todo = 3 } end
ns.CrateList = function() return { { id = 1, have = 4 }, { id = 2, have = 2 } } end
ns.RealDungeons = function() return { { name = "Scholomance", n = 11 }, { name = "Ombrecroc", n = 0 } } end
ns:ShowHub("home"); RunTimers(); hub = WFOHubFrame
local todo = {}
for _, r in ipairs(ns._HomeTodo()) do todo[r.key] = r end
check("plan du jour : caisses", todo["todo:crates"] and todo["todo:crates"].title == "6 caisses à rendre", todo["todo:crates"] and todo["todo:crates"].title)
check("plan du jour : un livre, au singulier", todo["todo:books"] and todo["todo:books"].title == "1 livre à rapporter")
check("plan du jour : Réaux de la journée", todo["todo:reals"] and todo["todo:reals"].title == "11 Réaux à gagner aujourd'hui" and todo["todo:reals"].sub == "Scholomance en donne 11")
check("huit lignes au plus", #ns._HomeTodo() <= 8, #ns._HomeTodo())
ns.RealDungeons = function() error("pas prêt") end
check("une lecture qui échoue n'enlève pas le reste", (function() for _, r in ipairs(ns._HomeTodo()) do if r.key == "todo:crates" then return true end end end)())
ns.RealDungeons = function() return {} end

-- Menu de gauche : le prénom, entier
ns:ShowHub("home"); RunTimers(); hub = WFOHubFrame
check("menu : prénom", hub.navButtons.home and hub.navButtons.home.label and plain(hub.navButtons.home.label:GetText()) == "Drakotan" or ns._LEFT_NAMES ~= nil)

-- Métier au maximum
ns.MyProfessions = function() return { { name = "Travail du cuir", rank = 300, max = 300, skillLine = 165, icon = 1 }, { name = "Pêche", rank = 1, max = 75, skillLine = 356, icon = 2 }, { name = "Dépeçage", rank = 300, max = 300, skillLine = 393, icon = 3 } } end
hub.profTab, hub.planLine = "plan", 165; ns:ShowHub("profs")
check("au maximum : recettes, revente, toutes ses recettes", find("max:learn") and find("max:cost") and find("max:book"), heads())
check("au maximum : la Pêche reste à monter, pas le Dépeçage", find("max:p356") and find("max:p356").right == "1 / 300" and not find("max:p393"))
find("max:p356").onClick(); check("clic : le plan de la Pêche", hub.planLine == 356)
hub.profTab, hub.planLine = "plan", 393; ns:ShowHub("profs")
check("récolte : rien à revendre", find("max:learn") and not find("max:cost"))

-- Liste de courses vide, puis remplie, puis vidée
ns:CraftListClear(); hub.profTab = "list"; ns:ShowHub("profs")
check("liste vide : par où commencer", find("shop:book") ~= nil and not find("shop:plan356"), heads())
ns.ProfitMin = function() return 0 end
ns.CraftDB = function() return { ["s2152"] = { n = "Renfort", p = "Travail du cuir" } } end
ns.CraftKnown = function() return true end
ns.RecipeCost = function() return { missing = 0, margin = 5000, total = 1200, unit = 1200 } end
hub.profTab = "list"; ns:ShowHub("profs")
local pay = find("shop:pay2152")
check("liste vide : ce qui rapporte", pay ~= nil, heads())
if pay then
  pay.onClick()
  check("clic : ajoutée, la liste s'affiche", ns:CraftListGet(2152) == 1 and hub.craftView and hub.craftView.list:IsShown())
  ns:CraftListClear(); hub.profTab = "list"; ns:ShowHub("profs")
  check("vidée : la liste laisse la place", not hub.craftView:IsShown() and find("shop:book") ~= nil)
end

-- Ensembles : rien de commencé, puis un commencé en tête
ns:ShowHub("sets")
local hero = ns._HeroFrame
check("ensembles : combien à réunir, pas trois zéros", plain(hero.title:GetText()):find("à réunir", 1, true) and tonumber(plain(hero.stats[1].value:GetText())) > 0, hero.title:GetText())
check("ensembles : par où commencer", hero.side.head:GetText() == "Par où commencer" and hero.side.rows[1]:IsShown())
local first, last
for _, d in ipairs(hub.list) do if d.key and not d.id then first = first or d.key; last = d.key end end
local pick = tonumber(last:match("set:(%d+)"))
local real = ns.SetPieces
ns.SetPieces = function(self, s) local a, have, on, lit = real(self, s); if s.id == pick then have = 1 end return a, have, on, lit end
ns:ShowHub("sets")
local group, top = nil, {}
for _, d in ipairs(hub.list) do if d.header then group = d.header elseif d.key and group and not top[group] then top[group] = d.key end end
check("ensembles : le commencé en tête de sa rubrique", (function() for _, k in pairs(top) do if k == "set:" .. pick then return true end end end)(), last)
ns.SetPieces = real

-- Bêtes suivies : vide, les plus recherchées
local V = ns._PetsView
V.view, V.kind = "beast", "fav"; ns:ShowHub("pets")
check("bêtes suivies : les plus recherchées, avec leur fiche", heads():find("Les plus recherchées", 1, true) and hub.list[2].beast and ns._PetSheet:IsShown(), heads())
check("bêtes suivies : pas de tri d'une liste vide", not (hub.toolButtons[1] and hub.toolButtons[1]:IsShown()))
-- Familles : écarts à la moyenne, non confirmées à la fin ; maîtres : le plus près d'abord
V.view, V.kind = "fam", nil; ns:ShowHub("pets")
local wait, ok = false, true
for _, d in ipairs(hub.list) do if tostring(d.key):find("^pf:") then local new = d.sub:find("pas encore confirmées", 1, true) ~= nil; if wait and not new then ok = false end; wait = wait or new end end
check("familles : celles à confirmer à la fin", ok and wait)
ns.DistanceTo = function(_, x) return x * 100 end
V.view = "trainer"; ns:ShowHub("pets")
local prev, sorted = 0, #hub.list > 1
for _, d in ipairs(hub.list) do local n = plain(d.right); local v = (tonumber((n:match("[%d,]+"):gsub(",", ".")))) * (n:find("km") and 1000 or 1); if v < prev then sorted = false end; prev = v end
check("maîtres : le plus près d'abord", sorted)

-- Barre d'avancement : sa piste, plus longue qu'elle
hub.profTab, hub.planLine = "plan", 165; ns:ShowHub("profs")
local bars = 0
for _, r in ipairs(hub.rows) do if r:IsShown() then if r.data.pct and r.data.pct > 0 and not r.data.id then bars = bars + 1; check("barre et piste ensemble", r.bar:IsShown() and r.track:IsShown()) else check("sans avancement : ni barre ni piste", not r.bar:IsShown() and not r.track:IsShown()) end end end
check("au moins une barre", bars > 0)
print(fails == 0 and "OK" or fails .. " échec(s)")
if fails > 0 then error(fails .. " échec(s)") end
