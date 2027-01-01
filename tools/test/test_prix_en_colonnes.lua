-- Prix de l'hôtel des ventes en colonnes (02/01/2027) : sauvegarde d'avant convertie sans perte, aller-retour par la
-- sauvegarde, scan interrompu, place prise ; pages Familiers et Recettes rendues à la mémoire fenêtre fermée
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
local fails = 0
local function check(name, ok, extra) if not ok then fails = fails + 1; print("ÉCHEC  " .. name, extra or "") else print("ok  " .. name) end end
function GetTime() return 1000 + NOW end
ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
local function size(t) local n = 0; for _ in pairs(t or {}) do n = n + 1 end return n end
local d = ns:AHData()
local key; for k, v in pairs(ns.db.ah) do if v == d then key = k end end
-- Ce que le jeu écrit puis relit : les champs bruts, sans les vues
local function reload(t)
  local function copy(v) if type(v) ~= "table" then return v end local o = {}; for k, x in next, v do o[k] = copy(x) end return o end
  ns.db.ah[key] = copy(t)
  return ns:AHData()
end
local T = time()
-- 1. Sauvegarde d'avant
local old = { t = T - 50, fullT = T - 50, n = 4, prices = { [2589] = { p = 90, n = 20 }, [2592] = { p = 300, n = 1, own = false }, [4306] = { p = 7 }, [2770] = { p = 5, n = 3, own = true } },
  guild = { [2589] = { p = 80, t = T - 20, by = "Brennos Lame", n = 12 }, [4338] = { p = 900, t = T - 9, x = true, fwd = true }, [14047] = { p = 4, t = T - 99999, by = "Zoé" } } }
d = reload(old)
local function same(d, tag)
  local p, g = d.prices, d.guild
  check(tag .. " : mes prix", p[2589].p == 90 and p[2589].n == 20 and p[2592].n == 1 and not p[2592].own and p[4306].p == 7 and p[4306].n == nil and p[2770].own == true and size(d.pp) == 4)
  check(tag .. " : prix de la guilde", g[2589].p == 80 and g[2589].t == T - 20 and g[2589].by == "Brennos Lame" and g[2589].n == 12 and g[4338].x and g[4338].fwd and g[4338].by == nil
    and g[14047].t == T - 99999 and g[14047].by == "Zoé" and size(d.gp) == 3)
  check(tag .. " : objet jamais vu", p[1] == nil and g[1] == nil)
end
same(d, "sauvegarde d'avant")
check("rien d'écrit dans les vues", next(d.prices) == nil and next(d.guild) == nil)
d = reload(d); same(d, "sauvegardé puis relu")
d = reload(d); same(d, "deux fois")
local seen = 0; for id, e in ns._AHPairs(d.prices) do seen = seen + e.p; if id == 2589 then d.prices[id] = nil end end
check("parcours fiche par fiche, effacement permis", seen == 402 and d.prices[2589] == nil)
d.prices = {}; d = ns:AHData()
check("table vide posée : plus aucun prix à moi, ceux de la guilde restent", size(d.pp) == 0 and size(d.gp) == 3)
-- Accès direct à la sauvegarde, avant le premier ns:AHData
reload(old); ns.db.ah[key] = { t = T, prices = { [2589] = { p = 91, n = 2 } } }
check("prix lu avant tout le reste", ns:AHPrice(2589) == 91, ns:AHPrice(2589))
-- Plus de noms que de numéros : le prix reste
d = ns:AHData(); d.guild = {}; d = ns:AHData()
for i = 1, 1100 do d.guild[i] = { p = i, t = T - i, by = "Joueur" .. i } end
local good = true; for i = 1, 1100 do local e = d.guild[i]; good = good and e.p == i and e.t == T - i and (i < 1024 and e.by == "Joueur" .. i or i >= 1024 and e.by == nil) end
check("1 100 auteurs : chaque prix et son heure sont justes", good)
-- Scan coupé par un rechargement : les colonnes mises de côté reviennent, le neuf gagne
d = reload({ t = T - 9, prices = {}, pp = { [1] = 50 }, pn = {}, _pp = { [1] = 40, [2] = 60 }, _pn = { [2] = 9 } })
check("scan coupé : prix d'avant rendus, le neuf gardé", d.prices[1].p == 50 and d.prices[2].p == 60 and d.prices[2].n == 9 and d._pp == nil)
d = reload({ t = T - 9, prices = { [1] = { p = 50, n = 1 } }, _prev = { [1] = { p = 40, n = 1 }, [2] = { p = 60, n = 9 } } })
check("scan coupé avec la version d'avant : pareil", d.prices[1].p == 50 and d.prices[2].n == 9 and d._prev == nil)
-- 2. Place prise
d = reload({ t = T, prices = {}, guild = {} })
collectgarbage(); collectgarbage(); local a = collectgarbage("count")
for i = 1, 8000 do d.prices[i] = { p = i * 7, n = i % 3 + 1 }; d.guild[i] = { p = i * 6, t = T - i, by = "Membre " .. i % 40, n = 2 } end
collectgarbage(); collectgarbage(); local took = collectgarbage("count") - a
check("16 000 prix : moins de 2 Mo", took < 2048, took); print("  Ko :", math.floor(took))

-- 3. Familiers et Recettes, fenêtre fermée
local function pets() local o = {}; for i, b in ipairs(ns.PetBeasts()) do o[i] = b.id .. b.fam .. b.lo .. ":" .. #b.teach .. ":" .. #b.places end return table.concat(o, ",") end
local function books() local o = {}; for _, l in ipairs(ns.RECIPE_LINES) do for _, e in ipairs(ns:RecipeBook(l[1])) do o[#o + 1] = e.spell .. ":" .. e.y .. ":" .. e.gr .. ":" .. e.made .. ":" .. table.concat(e.reag, "/") end end return table.concat(o, ",") end
ns:ShowHub("home"); RunTimers()
local p1, b1 = pets(), books()
local held = ns:RecipeBook(ns.RECIPE_LINES[1][1])[1]
local beast = ns.PetBeasts()[1].id
local list = ns.PetBeasts()
WFOHubFrame:Hide()
local combat = InCombatLockdown
InCombatLockdown = function() return true end
for _ = 1, 3 do NOW = NOW + 70; RunTimers() end
check("en combat : rien n'est rendu", ns.PetBeasts() == list)
InCombatLockdown = combat
for _ = 1, 3 do NOW = NOW + 70; RunTimers() end
check("fenêtre fermée : une bête seule se lit sans dresser les autres", ns.PetBeast(beast) and ns.PetBeast(beast).id == beast and ns.PetBeast(1) == nil)
check("les bêtes ont été rendues puis redressées à l'identique", ns.PetBeasts() ~= list and pets() == p1 and #p1 > 1000)
check("une recette tenue ailleurs reste la même", ns:RecipeBySpell(held.spell) == held)
check("recettes redressées à l'identique", books() == b1 and #b1 > 1000)
check("recette tenue : toujours celle du livre", ns:RecipeBook(held.line)[1] == held)
print(fails == 0 and "=== TOUT EST OK ===" or "=== " .. fails .. " ÉCHECS ===")
if fails > 0 then os.exit(1) end
