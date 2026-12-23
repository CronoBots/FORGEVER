-- Macro du crâne (23/12/2026) : des monstres par zone, une macro qui suit la zone, écrite hors combat seulement ; « /tm !8 »
-- pose le crâne sans l'enlever ; la page, la commande et le lien depuis un rare.
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Test" }
local fails = 0
local function check(l, ok, v) print((ok and "OK     " or "ÉCHEC  ") .. l .. ((not ok and v ~= nil) and (" · " .. tostring(v)) or "")); if not ok then fails = fails + 1 end end
COMBAT = false
InCombatLockdown = function() return COMBAT end
local MACROS, HAND, EDITS = { { "Soin", 1, "/cast Soin" } }, nil, 0
GetNumMacros = function() return #MACROS, 0 end
GetMacroInfo = function(i) local m = MACROS[i]; if m then return m[1], m[2], m[3] end end
CreateMacro = function(n, icon, b) assert(not COMBAT); MACROS[#MACROS + 1] = { n, icon, b }; return #MACROS end
EditMacro = function(i, n, icon, b) assert(not COMBAT, "écrit en combat"); EDITS = EDITS + 1; local m = MACROS[i]; m[1], m[2], m[3] = n or m[1], icon or m[2], b or m[3]; return i end
PickupMacro = function(i) HAND = i end
local MAP, INST = 1413, nil
local INFO = { [1413] = { name = "Les Tarides", mapType = 3, parentMapID = 1414 }, [1429] = { name = "Forêt d'Elwynn", mapType = 3, parentMapID = 1415 }, [9001] = { name = "Une grotte", mapType = 5, parentMapID = 1413 } }
IsInInstance = function() return INST ~= nil end
GetInstanceInfo = function() return INST, "party", 1, "", 5, 0, false, 189 end
C_Map.GetBestMapForUnit = function() return MAP end
C_Map.GetMapInfo = function(m) return INFO[m] or { name = "Carte " .. m, mapType = 3, parentMapID = 0 } end
local T
UnitExists = function(u) return u == "player" or (u == "target" and T ~= nil) end
UnitIsPlayer = function(u) return u == "player" or (T and T.player) or false end
UnitPlayerControlled = function(u) return u == "player" or (T and T.pet) or false end
local oName = UnitName
UnitName = function(u) if u == "target" then return T and T.name end return oName(u) end
local ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); FireEvent("PLAYER_ENTERING_WORLD"); RunTimers()
local said = {}
ns.Notice = function(m, x) said[#said + 1] = tostring(m == ns and x or m) end

check("coupée d'office, aucune macro créée", not ns:ConfortOn("skullMacro") and #MACROS == 1)
-- Choisir des monstres
T = { name = "Joueur", player = true }; check("un joueur : refusé", ns.SkullAddTarget() == false and #ns.SkullList(1413) == 0)
T = { name = "Médor", pet = true }; check("un familier de joueur : refusé", ns.SkullAddTarget() == false)
T = { name = "Croc du désert" }; ns.SkullAddTarget()
SlashCmdList.WFOPTIMIZER("crane Zhevra Coursier"); T = nil
check("ta cible, puis un nom tapé (majuscules gardées)", table.concat(ns.SkullList(1413), "/") == "Croc du désert/Zhevra Coursier", table.concat(ns.SkullList(1413), "/"))
ns.SkullAdd("Croc du désert"); check("pas deux fois le même", #ns.SkullList(1413) == 2)
-- La macro
ns.SkullButton()
check("macro créée une fois, prise sur la souris", #MACROS == 2 and HAND == 2 and ns:ConfortOn("skullMacro"))
-- (24/12/2026, « la macro ne doit pas cibler une cible morte » : chaque ligne ne cherche que sans cible ou sur un mort)
check("premier choix en premier, jamais un mort, crâne jamais enlevé", MACROS[2][3] == "/cleartarget\n/targetexact [noexists][dead] Croc du désert\n/targetexact [noexists][dead] Zhevra Coursier\n/cleartarget [dead]\n/tm [exists,nodead] !8", MACROS[2][3])
do
  local long = {}
  for i = 1, 12 do long[i] = "Monstre au nom assez long " .. i end
  local text, fits = ns.SkullBody(long)
  check("longue liste : 255 caractères au plus, les premiers choix gardés, la fin intacte", #text <= 255 and fits < 12 and fits >= 3 and text:find("long 1\n", 1, true) ~= nil and text:sub(-42) == "/cleartarget [dead]\n/tm [exists,nodead] !8", #text .. " / " .. fits)
end
ns.SkullButton(); check("repris : pas de deuxième macro", #MACROS == 2)
ns.SkullAdd("Zhevra Coursier", 1413, nil, true); check("« Cibler en premier »", MACROS[2][3]:find("Zhevra Coursier\n/targetexact [noexists][dead] Croc", 1, true) ~= nil and #ns.SkullList(1413) == 2)
-- Elle suit la zone
MAP = 1429; FireEvent("ZONE_CHANGED_NEW_AREA"); RunTimers()
check("autre zone sans monstre : le crâne sur ta cible, sans la perdre", MACROS[2][3] == "/tm [exists,nodead] !8", MACROS[2][3])
MAP = 9001; FireEvent("ZONE_CHANGED_NEW_AREA"); RunTimers(); check("une grotte compte pour sa zone", MACROS[2][3]:find("Zhevra", 1, true) ~= nil)
local n = EDITS; FireEvent("ZONE_CHANGED_NEW_AREA"); RunTimers(); check("rien de changé : pas réécrite", EDITS == n)
COMBAT = true; MAP = 1429; FireEvent("ZONE_CHANGED_NEW_AREA"); RunTimers(); check("en combat : rien d'écrit", EDITS == n)
COMBAT = false; FireEvent("PLAYER_REGEN_ENABLED"); check("fin du combat : écrite", EDITS == n + 1 and MACROS[2][3] == "/tm [exists,nodead] !8")
INST = "Monastère écarlate"; ns.SkullAdd("Moine écarlate"); check("une instance a sa liste", ns.SkullList("i189")[1] == "Moine écarlate" and MACROS[2][3]:find("Moine", 1, true) ~= nil)
INST = nil; MAP = 1413; FireEvent("ZONE_CHANGED_NEW_AREA"); RunTimers()
-- Longueur
for i = 1, 12 do ns.SkullAdd("Monstre au nom assez long numéro " .. i) end
local text, fits = ns.SkullBody(ns.SkullList(1413))
check("jamais plus de 255 caractères, les premiers choix gardés", #MACROS[2][3] <= 255 and fits < 14 and text:find("Zhevra Coursier", 1, true) ~= nil, #MACROS[2][3])
ns.SkullAdd("Loup\n/run x"); check("un nom ne peut pas ajouter une ligne", ns.SkullHas("Loup/run x", 1413))
-- Coupée
ns:SetConfort("skullMacro", false); check("option coupée : macro simple", MACROS[2][3] == "/tm [exists,nodead] !8")
ns:SetConfort("skullMacro", true); check("rallumée : la zone revient", MACROS[2][3]:find("Zhevra", 1, true) ~= nil)
-- La page
SlashCmdList.WFOPTIMIZER("crane"); local hub = WFOHubFrame
local function find(k) for _, d in ipairs(hub.list or {}) do if d.key and d.key:find(k, 1, true) == 1 then return d end end end
check("/wfo crane sans cible : la page", hub.page == "skull" and find("skull:1413:Zhevra Coursier") ~= nil and find("skull:i189:") ~= nil)
check("macro pleine : c'est dit", find("skull:1413:Monstre au nom assez long numéro 12").sub:find("pleine", 1, true) ~= nil)
find("skull:1413:Croc").onClick(); check("un clic : premier choix ou retirer", find("skulltop:") and find("skulldel:"))
find("skulldel:").onClick(); check("retiré", not ns.SkullHas("Croc du désert", 1413) and not find("skull:1413:Croc"))
local r = find("skullrare:"); check("rares de la zone proposés", r ~= nil); r.onClick(); check("ajouté d'un clic", ns.SkullHas(r.title, 1413))
check("depuis la fiche d'un rare", (function()
  local x; for _, v in ipairs(ns.RareList()) do if v.places[1].map == 1429 then x = v break end end
  ns.ShowRare(x.id); find("rskull:").onClick(); return ns.SkullHas(x.name, 1429)
end)())
MAP = nil; ns:ShowHub("skull"); check("zone inconnue du jeu : la page tient, rien d'ajouté", hub.page == "skull" and ns.SkullAdd("X") == false)
check("aucune erreur de page", not (ns.db.errLog and next(ns.db.errLog)), ns.db.errLog and next(ns.db.errLog))
if fails > 0 then error(fails .. " échec(s)") end
print("MACRO DU CRÂNE OK")
