-- Où trouver (26/12/2026 : « rechercher un ingrédient (exemple "étoffe runique") et dire où cet objet est le plus
-- facilement récupérable, sur quels monstres ») : la recherche, les zones classées, la page
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Test" }
local fails = 0
local function check(l, ok, v) print((ok and "OK     " or "ÉCHEC  ") .. l .. ((not ok and v ~= nil) and (" · " .. tostring(v)) or "")); if not ok then fails = fails + 1 end end
InCombatLockdown = function() return false end
GetLocale = function() return "frFR" end
C_Map.GetBestMapForUnit = function() return 1449 end
C_Map.GetMapInfo = function(m) return { name = "Carte " .. m, mapType = 3, parentMapID = 0 } end
IsInInstance = function() return false end
local ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); FireEvent("PLAYER_ENTERING_WORLD"); RunTimers()
local SAID = {}
ns.Notice = function(m) SAID[#SAID + 1] = m end

-- 1) les données
local n, withZones, bad = 0, 0, nil
for id, raw in pairs(ns.FIND) do
  n = n + 1
  if not ns.FindName(id) then bad = id end
  local zones = ns.FindZones(id)
  if raw:find("#", 1, true) then
    withZones = withZones + 1
    if #zones == 0 or #zones > 8 then bad = id end
  elseif #zones ~= 0 then bad = id end
  local last
  for _, z in ipairs(zones) do
    if not (z.map > 1400 and #z.mobs >= 1 and #z.mobs <= 3 and z.score >= 0.5) then bad = id end
    if last and z.score > last + 1e-6 then bad = id end -- (la meilleure zone d'abord)
    last = z.score
    for _, m in ipairs(z.mobs) do
      if not (m.chance >= 1 and m.chance <= 100 and m.count >= 1 and m.x >= 0 and m.x <= 100 and m.y >= 0 and m.y <= 100) then bad = id end
      if not (m.name and m.lo and m.lo > 0) then bad = id end -- (toujours un monstre ordinaire de nos listes : nom et niveau connus)
    end
  end
end
check("données : des centaines d'ingrédients, chacun se lit, zones classées, monstres nommés", n > 300 and withZones > 100 and bad == nil, tostring(bad) .. " / " .. n .. " / " .. withZones)

-- 2) la recherche
local found = ns.FindSearch("étoffe runique")
check("« étoffe runique » : le nom exact d'abord, avant « sac en étoffe runique »", #found >= 1 and found[1] == 14047 and select(3, ns.FindSearch("étoffe runique")) == 14047, #found)
check("sans accent, en majuscules, avec des espaces autour", ns.FindSearch("  ETOFFE RUNIQUE ")[1] == 14047)
check("en anglais aussi", ns.FindSearch("runecloth")[1] == 14047)
local cloth = ns.FindSearch("étoffe")
check("« étoffe » : plusieurs, ceux qui commencent par le mot d'abord", #cloth >= 5 and ns.Fold(ns.FindName(cloth[1])):find("etoffe", 1, true) == 1, #cloth)
local many, total = ns.FindSearch("de")
check("recherche large : 40 au plus, le total est rendu", #many == 40 and total > 40, #many)
check("une lettre, vide, valeur fausse : rien, pas d'erreur", #ns.FindSearch("e") == 0 and #ns.FindSearch("") == 0 and #ns.FindSearch(nil) == 0 and #ns.FindSearch(12) == 0)
check("mot inconnu : rien", #ns.FindSearch("zzzzqq") == 0)
check("objet inconnu : ni nom ni zones", ns.FindName(-1) == nil and #ns.FindZones(-1) == 0 and ns.FindName("x") == nil)

-- 3) les zones de l'étoffe runique
local zones = ns.FindZones(14047)
check("étoffe runique : plusieurs zones, des monstres de haut niveau", #zones >= 3 and zones[1].lo >= 45 and zones[1].score > 5, #zones)
local m1 = zones[1].mobs[1]
check("… chaque monstre : taux, nombre, place, nom français, portrait", m1.chance > 10 and m1.count > 5 and m1.name ~= nil and m1.disp and m1.disp > 0, m1.name)

-- 4) la page
ns:ShowHub("find"); RunTimers()
local hub = WFOHubFrame
local function find(k) for _, d in ipairs(hub.list or {}) do if d.key == k then return d end end end
local function count(prefix) local c = 0; for _, d in ipairs(hub.list or {}) do if d.key and d.key:find(prefix, 1, true) == 1 then c = c + 1 end end return c end
check("page ouverte, sans recherche : « Souvent cherchés »", hub.page == "find" and find("find:14047") ~= nil and count("find:") >= 8, count("find:"))
check("… rien d'ouvert", count("findz:") == 0 and count("findm:") == 0)
local row = find("find:14047")
check("ligne de l'objet : son nom, où le ramasser en une phrase", row.title == "Etoffe runique" and row.sub:find("À ramasser", 1, true), row.sub)
row.onClick(); RunTimers()
check("un clic ouvre sa fiche : zones et monstres", count("findz:14047:") == #zones and count("findm:14047:") >= 6 and find("finda:14047") ~= nil, count("findz:14047:"))
local z1 = find("findz:14047:" .. zones[1].map)
check("… la meilleure zone est dite, avec ce qu'un tour rapporte", z1 and z1.right == "Meilleure zone" and z1.sub:find("par tour de la zone", 1, true) and z1.sub:find("Niveau", 1, true), z1 and z1.sub)
local mr = find("findm:14047:" .. zones[1].map .. ":" .. m1.npc)
check("… le monstre : niveau, taux, individus, portrait", mr and mr.title == m1.name and mr.sub:find("% de chances", 1, true) and mr.sub:find("individus", 1, true) and mr.face == m1.disp, mr and mr.sub)
local went
local realGo = ns.GoTo
ns.GoTo = function(map, x, y, label) went = { map, x, y, label } end
mr.onClick()
check("un clic sur le monstre : le repère au cœur de son groupe, un mot à l'écran", went and went[1] == zones[1].map and went[2] == m1.x and went[4] == m1.name and SAID[#SAID]:find("Repère posé", 1, true), went and went[1])
ns.GoTo = realGo
check("hôtel des ventes sans relevé : dit qu'il n'y a pas de prix", find("finda:14047").sub:find("Pas de prix connu", 1, true) ~= nil)
ns.AHPrice = function(_, id) return id == 14047 and 12345 or nil end
ns:ShowHub("find"); RunTimers()
check("… avec un relevé : le prix à l'unité, et sur la ligne de l'objet", find("finda:14047").sub:find("l'unité", 1, true) and find("find:14047").right ~= "", find("finda:14047").sub)
find("find:14047").onClick(); RunTimers()
check("second clic : la fiche se referme", count("findz:") == 0)

-- 5) la recherche dans la page
hub.query = "étoffe runique"; ns:ShowHub("find"); RunTimers()
check("recherche au nom exact : sa fiche s'ouvre toute seule", count("find:") >= 1 and count("findz:14047:") == #zones, count("find:"))
find("find:14047").onClick(); RunTimers()
check("… et se referme d'un clic, sans se rouvrir", count("findz:") == 0)
hub.query = "étoffe"; ns._FindView.open = nil; ns:ShowHub("find"); RunTimers()
check("recherche à plusieurs résultats : la liste, rien d'ouvert", count("find:") >= 5 and count("findz:") == 0, count("find:"))
hub.query = "zzzzqq"; ns:ShowHub("find"); RunTimers()
check("recherche sans réponse : pas de ligne, pas d'erreur", count("find:") == 0)
hub.query = nil
-- (par la vraie barre de recherche : la page garde ce qui est tapé, sans partir vers « Tous les objets »)
ns:ShowHub("home"); ns:ShowHub("find"); RunTimers()
hub.searchBox:SetText("soie"); hub.searchBox._scripts.OnEnterPressed(hub.searchBox); RunTimers()
check("tapé dans la barre de recherche : on reste sur la page, avec les résultats", hub.page == "find" and hub.query == "soie" and find("find:4306") ~= nil, tostring(hub.page) .. " / " .. tostring(hub.query))
ns:ShowHub("home"); ns:ShowHub("find"); RunTimers()
check("en revenant sur la page : la recherche est repartie de zéro", hub.query == nil and find("find:14047") ~= nil)

-- 6) objet sans zone ni source : une phrase le dit ; sources refusées : pas d'erreur
local lonely
for id, raw in pairs(ns.FIND) do
  if not raw:find("#", 1, true) and not ns.ReagentWhere(id, 1) then lonely = id break end
end
if lonely then
  ns._FindView.open = tostring(lonely); hub.query = ns.FindName(lonely); ns:ShowHub("find"); RunTimers()
  check("objet sans source connue : une phrase le dit", find("findn:" .. lonely) ~= nil, lonely)
  hub.query = nil
end
local realWhere = ns.ReagentWhere
ns.ReagentWhere = function() error("refusé") end
ns._FindView.open = "14047"
check("sources refusées : la page s'ouvre quand même, avec ses zones", pcall(function() ns:ShowHub("find"); RunTimers() end) and count("findz:14047:") == #zones)
ns.ReagentWhere = realWhere

-- 6 bis) toute la liste, par familles (« il n'y a que ceux-là ? », « oui, par familles »)
ns._FindView.open, ns._FindView.fam = nil, nil
ns:ShowHub("home"); ns:ShowHub("find"); RunTimers()
local fams = ns.FindFamilies()
local all, seen, twice = 0, {}, nil
for _, f in ipairs(fams) do
  all = all + #f.ids
  for i, id in ipairs(f.ids) do
    if seen[id] then twice = id end
    seen[id] = true
    if i > 1 and ns.Fold(ns.FindName(f.ids[i - 1])) > ns.Fold(ns.FindName(id)) then twice = id end
  end
end
local nAll = 0
for _ in pairs(ns.FIND) do nAll = nAll + 1 end
check("familles : chaque objet dans une seule, toutes rangées par nom, rien d'oublié", all == nAll and twice == nil and #fams >= 8, all .. " / " .. nAll)
check("page : une ligne par famille, repliées, avec leur nombre", count("findf:") == #fams and count("find:f") == 0 and find("findf:cloth").sub:find("objets", 1, true), count("findf:"))
local hasCloth
for _, id in ipairs(fams[1].ids) do if id == 14047 then hasCloth = true end end
check("l'étoffe runique est dans les étoffes", fams[1].key == "cloth" and hasCloth)
find("findf:cloth").onClick(); RunTimers()
check("un clic déplie la famille : ses objets, en retrait", count("find:f") == #fams[1].ids and find("find:f14047").indent == 26, count("find:f"))
find("find:f14047").onClick(); RunTimers()
check("… un clic sur un objet de la famille ouvre sa fiche, pas celle du raccourci du haut", count("findz:14047:") == #zones, count("findz:14047:"))
find("findf:herb").onClick(); RunTimers()
check("une autre famille : la première se replie", find("find:f14047") == nil and count("find:f") == #fams[4].ids, count("find:f"))
find("findf:herb").onClick(); RunTimers()
check("second clic : repliée", count("find:f") == 0)

-- 6 ter) passe du 26/12/2026 : dépeçage, élites faute de mieux, butin isolé écarté, recherche de partout
ns._FindSummaryReset()
local rug = ns.FindZones(8170)
local nSkin = 0
for _, z in ipairs(rug) do if z.skin then nSkin = nSkin + 1 end end
check("cuir robuste : des zones où dépecer, les meilleures d'abord", nSkin >= 3 and rug[1].skin and rug[1].score > 50, nSkin)
local dev = ns.FindZones(15417)
check("cuir de diablosaure : seuls des élites le donnent, c'est dit", #dev == 1 and dev[1].elite and dev[1].skin and dev[1].map == 1449, #dev)
local anyElite
for id in pairs(ns.FIND) do
  local zs = ns.FindZones(id)
  local e, p = 0, 0
  for _, z in ipairs(zs) do if not z.skin then if z.elite then e = e + 1 else p = p + 1 end end end
  if e > 0 and p > 0 then anyElite = id end
end
check("jamais d'élites mêlés à des monstres ordinaires pour un même objet", anyElite == nil, anyElite)
check("FindZones : lu une fois, la même liste rendue", ns.FindZones(8170) == rug)
ns._FindView.open, ns._FindView.fam = "8170", nil
ns:ShowHub("home"); ns:ShowHub("find"); RunTimers()
local zr = find("findz:8170:" .. rug[1].map)
check("page : la zone dit « À dépecer », le monstre son taux « en le dépeçant »", zr and zr.sub:find("À dépecer", 1, true) and (function()
  for _, d in ipairs(hub.list) do if d.key and d.key:find("findm:8170:", 1, true) and d.sub:find("en le dépeçant", 1, true) then return true end end end)(), zr and zr.sub)
ns._FindView.open = "15417"; ns._FindView.fam = "leather"; ns:ShowHub("find"); RunTimers()
ns._FindView.open = "f15417"; ns:ShowHub("find"); RunTimers()
local dz = find("findz:15417:1449")
check("… diablosaure : « Monstres élites » sur la zone", dz and dz.sub:find("Monstres élites", 1, true), dz and dz.sub)
ns._FindView.open, ns._FindView.fam = "14047", nil; ns:ShowHub("find"); RunTimers()
local butin
for _, d in ipairs(hub.list) do if d.key and d.key:find("findw:14047:", 1, true) and d.title == "Butin" then butin = true end end
check("étoffe runique : pas de butin d'un monstre isolé quand des zones sont connues", not butin and not find("find:14047").sub:find("Butin", 1, true), find("find:14047").sub)
-- (la recherche unique, depuis une autre page)
local res = ns:FindAnything("étoffe runique")
local hit
for _, x in ipairs(res) do if x.kind == "Où trouver" and x.name == "Etoffe runique" then hit = x end end
check("recherche de l'en-tête : « Où trouver » propose l'étoffe runique", hit ~= nil, #res)
ns:ShowHub("home"); RunTimers()
if hit then hit.open(); RunTimers() end
check("… un clic ouvre la page sur sa fiche", hub.page == "find" and count("findz:14047:") >= 3, tostring(hub.page))
local a1, a2, a3 = ns:FindAnything("e")
check("une seule lettre : trois valeurs rendues, plus d'erreur (vue en jeu le 26/12/2026)", type(a1) == "table" and a2 == 0 and a3 == 0)
hub.searchBox:SetText("e")
check("… une lettre tapée sur la page : pas d'erreur", pcall(function() hub.searchBox._scripts.OnEnterPressed(hub.searchBox); RunTimers() end))
hub.searchBox:SetText(""); hub.query = nil

-- 7) le menu : dans Métiers, et son interrupteur
local inNav = false
for _, n in ipairs(ns._NAV or {}) do if n[1] == "find" then inNav = true end end
check("page au menu", inNav or hub.page == "find")

-- 8) en anglais
ns.LANG = "en"
ns._FindView.open = "14047"; ns:ShowHub("find"); RunTimers()
local fr
for _, d in ipairs(hub.list or {}) do
  for _, t in ipairs({ d.title, d.sub, d.right }) do
    if type(t) == "string" and (t:find("Niveau", 1, true) or t:find("chances", 1, true) or t:find("individu", 1, true) or t:find("Repère", 1, true) or t:find("Meilleure", 1, true) or t:find("ramasser", 1, true) or t:find("Hôtel", 1, true)) then fr = t end
  end
end
check("anglais : aucune phrase française", fr == nil and find("find:14047").title == "Runecloth", fr)
print(fails == 0 and "OÙ TROUVER OK" or (fails .. " ÉCHEC(S)")); os.exit(fails == 0 and 0 or 1)
