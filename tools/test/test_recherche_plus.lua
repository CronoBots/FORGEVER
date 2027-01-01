-- Recherche (12/12/2026) : aussi les livres de bibliothèque, les familiers, les talents, les maîtres (classe et métiers),
-- les maîtres de vol, les transports et les quêtes de classe ; chacun s'ouvre au bon endroit ou pose un repère
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
WAYPOINT = nil
LOCALIZED_CLASS_NAMES_MALE = { HUNTER = "Chasseur", WARRIOR = "Guerrier", MAGE = "Mage" }
C_Map = C_Map or {}
C_Map.SetUserWaypoint = function(p) WAYPOINT = p end
UiMapPoint = { CreateFromCoordinates = function(map, x, y) return { map = map, x = x, y = y } end }
ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers(); RunTimers()
local fails = 0
local function check(label, ok, extra) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and extra ~= nil) and (" : " .. tostring(extra)) or "")); if not ok then fails = fails + 1 end end
ns:ShowHub("home"); RunTimers()
local hub = WFOHubFrame
local function show(list) local t = {}; for i, x in ipairs(list) do t[i] = tostring(x.kind) .. ":" .. tostring(x.name or x.id) end return table.concat(t, " | ") end
local function find(kind, q, name)
  ns._FindExtraReset()
  local l = ns:FindAnything(q, nil, 30)
  for _, x in ipairs(l) do if x.kind == kind and (not name or x.name == name) then return x, l end end
  return nil, l
end
local function kindTest(kind, q, name, after)
  local x, l = find(kind, q, name)
  check(kind .. " : « " .. q .. " »", x ~= nil, show(l))
  if x then WAYPOINT = nil; SCREEN = {}; x.open(); RunTimers(); local ok, info = after(x); check(kind .. " : ouvert au bon endroit", ok, info) end
end

-- Livre de bibliothèque : la page des livres, et un repère où le trouver
local book = ns.LIEUX.livres[1]
kindTest("Livre", "Journal de recherche", book[6], function()
  return hub.page == "books" and WAYPOINT and WAYPOINT.map == book[3] and SCREEN[1] and SCREEN[1]:find("Repère", 1, true), tostring(hub.page)
end)
check("livre : aussi par son nom anglais", find("Livre", "Theocritus Research") ~= nil)

-- Maître de vol de ton camp
kindTest("Vol", "La Croisée", "La Croisée", function() return WAYPOINT and WAYPOINT.map == 1413, WAYPOINT and WAYPOINT.map end)
check("maître de vol de l'autre camp : absent", (function()
  for _, v in ipairs(ns.LIEUX.vols) do if v[5] == "A" then return find("Vol", v[7], v[7]) == nil end end
  return true
end)())

-- Transports : zeppelin vers une ville
kindTest("Transport", "zeppelin Fossoyeuse", nil, function(x) return x.name:find("Fossoyeuse", 1, true) and WAYPOINT ~= nil, x.name end)

-- Maîtres : de classe et de métier
local cls = ns.SERVICES.classe[2] -- 1411|42.8|69.3|H|Jen'shan||HUNTER
local trainerName = cls:match("^[^|]*|[^|]*|[^|]*|[^|]*|([^|,]*)")
kindTest("Maître", trainerName, trainerName, function() return WAYPOINT and WAYPOINT.map == 1411, WAYPOINT and WAYPOINT.map end)
kindTest("Maître", "Ug'thok", "Ug'thok", function() return WAYPOINT and WAYPOINT.map == 1454 end)
check("maître : par sa classe", (function() local x = find("Maître", "maitre chasseur"); return x ~= nil end)())

-- Familiers : famille, technique, bête rare
local famFR = ns.PET_WORDS_FR and ns.PET_WORDS_FR.Bat or "Bat"
kindTest("Familier", famFR, famFR, function() return hub.page == "pets" and ns._PetsView.view == "fam" and ns._PetsView.famOpen == "Bat", tostring(hub.page) .. " " .. tostring(ns._PetsView.famOpen) end)
local rare = ns.PET_RARES[2] -- Humar the Pridelord, avec une position
kindTest("Familier", rare[7], nil, function() return hub.page == "pets" and ns._PetsView.view == "beast" and WAYPOINT and WAYPOINT.map == rare[3], tostring(ns._PetsView.view) end)
kindTest("Familier", "Bite", nil, function() return hub.page == "pets" and ns._PetsView.view == "abi", tostring(ns._PetsView.view) end)

-- Talents de toutes les classes : la page Talents › Planifier de cette classe
kindTest("Talent", "Improved Heroic Strike", nil, function() return hub.page == "talents" and hub.talClass == "WARRIOR" and hub.talTab == "plan", tostring(hub.talClass) end)

-- Quêtes de classe : la page, sur cette classe
kindTest("Quête de classe", "Posture défensive", nil, function()
  return hub.page == "cquests" and ns._ClassQuestsView.class == "WARRIOR" and hub.query == "Posture défensive", tostring(hub.page) .. " " .. tostring(hub.query)
end)
check("quête de classe : aussi en anglais", find("Quête de classe", "Defensive Stance") ~= nil)

-- Les objets restent à la fin (« Voir les N objets »), et une recherche courte ne cherche pas dans ces listes
local l = ns:FindAnything("crown")
check("les objets toujours trouvés", (function() for _, x in ipairs(l) do if x.kind == "Objet" then return true end end end)(), show(l))
check("deux lettres : pas de talents ni de familiers", (function()
  for _, x in ipairs(ns:FindAnything("ou", nil, 30)) do if x.kind == "Talent" or x.kind == "Familier" then return false end end
  return true
end)())

if fails > 0 then print("LUA ERROR " .. fails .. " échec(s)"); os.exit(1) end
print("RECHERCHE PLUS OK")
