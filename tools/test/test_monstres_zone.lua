-- Monstres à marquer (24/12/2026) : la page propose les monstres autour de toi et tous ceux de la zone, pas seulement les rares
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Test" }
local fails = 0
local function check(l, ok, v) print((ok and "OK     " or "ÉCHEC  ") .. l .. ((not ok and v ~= nil) and (" · " .. tostring(v)) or "")); if not ok then fails = fails + 1 end end
InCombatLockdown = function() return false end
GetNumMacros = function() return 0, 0 end
local MAP = 1449
C_Map.GetBestMapForUnit = function() return MAP end
C_Map.GetMapInfo = function(m) return { name = "Carte " .. m, mapType = 3, parentMapID = 0 } end
IsInInstance = function() return false end
-- Les unités à l'écran
local U = {}
local boom = function() error("valeur secrète lue") end
local SECRET = setmetatable({}, { __lt = boom, __le = boom, __concat = boom, __index = boom })
issecretvalue = function(v) return rawequal(v, SECRET) end
UnitExists = function(u) return u == "player" or U[u] ~= nil end
UnitIsPlayer = function(u) return u == "player" or (U[u] and U[u].player) or false end
UnitPlayerControlled = function(u) return u == "player" or (U[u] and U[u].pet) or false end
UnitCanAttack = function(_, u) return U[u] ~= nil and not U[u].friend end
UnitIsDead = function(u) return U[u] and U[u].dead or false end
local oName = UnitName
UnitName = function(u) if U[u] then return U[u].name end return oName(u) end
local oLevel = UnitLevel
UnitLevel = function(u) if U[u] then return U[u].level end return oLevel(u) end
UnitClassification = function(u) return U[u] and U[u].kind or "normal" end
UnitGUID = function(u) return U[u] and (U[u].guid or ("Creature-0-1-2-3-" .. (U[u].id or 1) .. "-00001")) or nil end
local PLATES = {}
C_NamePlate = { GetNamePlates = function() return PLATES end, GetNamePlateForUnit = function() end }
local function plates(...) PLATES = {}; for i, u in ipairs({ ... }) do PLATES[i] = { unitToken = u } end end
local ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); FireEvent("PLAYER_ENTERING_WORLD"); RunTimers()
ns.Notice = function() end

-- Les données
local n, lines = 0, 0
for _, text in pairs(ns.ZONE_MOBS) do n = n + 1; for _ in text:gmatch("[^\n]+") do lines = lines + 1 end end
check("données : une quarantaine de zones, plus de 2 000 monstres", n >= 38 and lines > 2000, n .. "/" .. lines)
local function has(list, name) for _, m in ipairs(list) do if m.name == name then return m end end end
GetLocale = function() return "frFR" end
local fr = ns.ZoneMobs(1449)
check("client français : noms français, niveaux, élite", has(fr, "Diablosaure") and has(fr, "Diablosaure").flag == "e" and has(fr, "Ravasaure").lo == 48 and has(fr, "Ravasaure").hi == 49)
check("… un nom sans traduction reste tel quel (nom propre)", has(fr, "Gruff") ~= nil and has(fr, "Gruff").flag == "er")
check("… ni repère du jeu, ni habitant, ni ligne vide", not has(fr, "World Trigger") and not has(fr, "") and #fr >= 40, #fr)
check("capitale : rien", #ns.ZoneMobs(1454) == 0)
check("zone de départ : ses premiers monstres y sont (neutres compris)", has(ns.ZoneMobs(1411), "Sanglier tacheté") ~= nil)
check("chaque ligne se lit", (function()
  for _, text in pairs(ns.ZONE_MOBS) do for line in text:gmatch("[^\n]+") do
    local en, _, lo, hi = line:match("^([^|]*)|([^|]*)|(%d+)|(%d+)|([^|]*)|([%d,]*)|(%d*)$")
    if not en or en == "" or tonumber(lo) < 1 or tonumber(hi) < tonumber(lo) or en:find("[%[%];\r]") then return false end
  end end
  return true
end)())

-- Autour de toi
U.target = { name = "Diablosaure Rex", level = 55, kind = "elite", id = 6499 }
U.nameplate1 = { name = "Ravasaure", level = 48, id = 6505 }
U.nameplate2 = { name = "Ravasaure", level = 49, id = 6505 }
U.nameplate3 = { name = "Un joueur", player = true, level = 60 }
U.nameplate4 = { name = "Familier", pet = true, level = 60 }
U.nameplate5 = { name = "Garde ami", friend = true, level = 55 }
U.nameplate6 = { name = "Cadavre", dead = true, level = 50 }
U.nameplate7 = { name = SECRET, level = 50 }
U.nameplate8 = { name = "Gardien de joueur", level = 50, guid = "Pet-0-1-2-3-417-00001" }
U.nameplate9 = { name = "Monstre nouveau", level = SECRET, kind = "rare", id = 999001 }
plates("nameplate1", "nameplate2", "nameplate3", "nameplate4", "nameplate5", "nameplate6", "nameplate7", "nameplate8", "nameplate9")
local around = ns.SkullAround()
check("ta cible d'abord, puis les barres de nom, sans doublon", #around == 3 and around[1].name == "Diablosaure Rex" and around[2].name == "Ravasaure", #around)
check("… niveaux réunis, élite noté", around[2].lo == 48 and around[2].hi == 49 and around[1].flag == "e")
check("… ni joueur, ni familier, ni ami, ni mort, ni nom caché ; niveau caché : « ? »", around[3].name == "Monstre nouveau" and around[3].lo == 0 and ns.SkullLevelText(around[3]):find("?", 1, true) ~= nil)
check("texte du niveau", ns.SkullLevelText(around[2]) == "Niveau 48-49" and ns.SkullLevelText(around[1]) == "Niveau 55 · élite", ns.SkullLevelText(around[1]))

-- La page
ns:ShowHub("skull"); local hub = WFOHubFrame
local function find(k) for _, d in ipairs(hub.list or {}) do if d.key and d.key:find(k, 1, true) == 1 then return d end end end
local function count(k) local c = 0; for _, d in ipairs(hub.list or {}) do if d.key == k then c = c + 1 end end return c end
local function header(t) for _, d in ipairs(hub.list or {}) do if d.header == t then return d end end end
check("page : « Autour de toi » avec les trois", header("Autour de toi") and header("Autour de toi").count == 3)
check("page : « Monstres de cette zone », chacun une seule fois", header("Monstres de cette zone") ~= nil and count("skullmob:Ravasaure") == 1 and count("skullmob:Diablosaure Rex") == 1, count("skullmob:Ravasaure"))
check("… le monstre croisé absent des données y figurera aussi", (function() local z = ns.SkullZoneMobs(1449); return has(z, "Monstre nouveau") and has(z, "Monstre nouveau").seen and has(z, "Monstre nouveau").flag == "r" end)())
local row = find("skullmob:Limon gluant")
check("… un monstre ordinaire de la zone est proposé, avec son niveau", row ~= nil and row.sub == "Niveau 52-54" and row.right == "Ajouter", row and row.sub)
row.onClick()
check("un clic l'ajoute à la zone, et il n'est plus proposé", ns.SkullHas("Limon gluant", 1449) and not find("skullmob:Limon gluant") and find("skull:1449:Limon gluant") ~= nil)
find("skullmob:Ravasaure").onClick()
check("ajouté depuis « Autour de toi » : plus proposé nulle part", ns.SkullHas("Ravasaure", 1449) and count("skullmob:Ravasaure") == 0 and find("skullmob:Ravasaure chasseur") ~= nil)
local rare = find("skullrare:")
check("les rares ne sont pas proposés deux fois", not rare or count("skullmob:" .. rare.title) == 0)
-- Portraits (« avoir les images des monstres et rares ? », 26/12/2026) : chaque ligne porte l'apparence du monstre
do
  local n, with = 0, 0
  for _, d in ipairs(hub.list or {}) do
    -- (ceux de nos données ; un monstre croisé qu'elles ne connaissent pas garde l'icône)
    if d.key and d.key:find("^skullmob:") and has(ns.ZoneMobs(MAP), d.title) and has(ns.ZoneMobs(MAP), d.title).disp then
      n = n + 1; if type(d.face) == "number" and d.face > 0 then with = with + 1 end
    end
  end
  check("monstres de la zone : chacun a son portrait", n > 20 and with == n, with .. " / " .. n)
  local unknown = find("skullmob:Monstre nouveau")
  check("monstre croisé absent des données : pas de portrait, l'icône", unknown ~= nil and unknown.face == nil and unknown.icon ~= nil)
  check("rares de la zone : leur portrait aussi", not rare or (type(rare.face) == "number" and rare.face > 0))
  local total, faced = 0, 0
  for _, text in pairs(ns.ZONE_MOBS) do
    for line in text:gmatch("[^\n]+") do total = total + 1; if line:match("|%d+$") then faced = faced + 1 end end
  end
  check("données : une apparence pour tous les monstres", total > 2000 and faced == total, faced .. " / " .. total)
  -- (la ligne dessinée : le portrait par l'apparence ; jeu qui ne sait pas, ou qui refuse : l'icône, sans erreur)
  local asked = {}
  SetPortraitTextureFromCreatureDisplayID = function(tex, id) asked[#asked + 1] = id end
  ns:ShowHub("skull"); RunTimers()
  local okFace = false
  local first
  for _, d in ipairs(hub.list or {}) do if not first and d.key and d.key:find("^skullmob:") and d.face then first = d end end
  for _, id in ipairs(asked) do if id == first.face then okFace = true end end
  check("ligne dessinée : le portrait est demandé au jeu par son apparence", okFace, #asked)
  SetPortraitTextureFromCreatureDisplayID = function() error("refusé") end
  check("portrait refusé par le jeu : l'icône, sans erreur", pcall(function() ns:ShowHub("skull"); RunTimers() end))
  SetPortraitTextureFromCreatureDisplayID = nil
  check("jeu sans portraits : la page s'ouvre", pcall(function() ns:ShowHub("skull"); RunTimers() end))
  -- (un monstre choisi garde son portrait dans ta liste)
  ns.SkullAdd(first.title, MAP, "zone")
  ns:ShowHub("skull"); RunTimers()
  local picked
  for _, d in ipairs(hub.list or {}) do if d.key and d.key:find("^skull:") and d.title == first.title then picked = d end end
  check("monstre choisi : son portrait dans ta liste", picked and picked.face == first.face, picked and tostring(picked.face))
  ns.SkullRemove(first.title, MAP)
  ns:ShowHub("skull"); RunTimers()
end

-- Monstre renommé sur Forever : le vrai nom, vu en jeu, remplace celui des données
ns:SetConfort("skullMacro", true); RunTimers()
U.target = { name = "Gorille du cratère", level = 50, id = 6514 } -- (« Gorille d'Un'Goro » dans les données)
FireEvent("PLAYER_TARGET_CHANGED")
check("nom vrai retenu", has(ns.ZoneMobs(1449), "Gorille du cratère") ~= nil and not has(ns.ZoneMobs(1449), "Gorille d'Un'Goro"))
check("… et gardé pour la suite", ns.db.skullNames[6514] == "Gorille du cratère")
-- Croisés : gardés par zone, sans grossir sans fin
MAP = 1413
for i = 1, 170 do U.target = { name = "Bête " .. i, level = 20, id = 800000 + i }; FireEvent("PLAYER_TARGET_CHANGED") end
local c = 0; for _ in pairs(ns.db.skullSeen[1413]) do c = c + 1 end
check("au plus 150 monstres croisés gardés par zone", c <= 150 and ns.db.skullSeen[1413]["Bête 170"] ~= nil, c)
ns:SetConfort("skullMacro", false)
U.target = { name = "Pas retenu", level = 20 }; FireEvent("PLAYER_TARGET_CHANGED")
check("macro coupée : rien n'est retenu au passage", ns.db.skullSeen[1413]["Pas retenu"] == nil)
-- Autre langue : pas de liste aux noms faux, mais ce que tu croises reste proposé
GetLocale = function() return "deDE" end
MAP = 1440
check("client allemand : pas de noms anglais ou français proposés", #ns.ZoneMobs(1440) == 0)
GetLocale = function() return "enUS" end
check("client anglais : noms anglais", has(ns.ZoneMobs(1443), "Kolkar Centaur") ~= nil or #ns.ZoneMobs(1443) > 50, #ns.ZoneMobs(1443))
print(fails == 0 and "TOUT OK" or (fails .. " ÉCHEC(S)")); os.exit(fails == 0 and 0 or 1)
