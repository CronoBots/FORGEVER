-- Repas du familier (« pas optimisé du tout », 11/12/2026) : la carte qui remplace le long message. Bon plat proposé, un
-- clic sécurisé, jamais en combat, jamais collée à l'écran, et du silence quand il n'y a rien à faire.
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Test" }
local T, FIGHT, PET, HAPPY, DEAD = 1000, false, true, 3, {}
GetTime = function() return T end
InCombatLockdown = function() return FIGHT end
UnitExists = function(u) return u == "player" or u == "pet" and PET end
UnitName = function(u) if u == "pet" then return "Hurlesang" end return "Test" end
UnitLevel = function() return 60 end
UnitIsDead = function(u) return DEAD[u] == true end
UnitIsDeadOrGhost = UnitIsDead
UnitOnTaxi = function() return false end
TIMERS = {}
C_Timer.After = function(d, fn) TIMERS[#TIMERS + 1] = { t = T + d, fn = fn } end
local function run(sec)
  local stop = T + sec
  while true do
    local b
    for i, x in ipairs(TIMERS) do if x.t <= stop and (not b or x.t < TIMERS[b].t) then b = i end end
    if not b then break end
    local x = table.remove(TIMERS, b)
    T = math.max(T, x.t); x.fn()
  end
  T = stop
end
-- Sacs : plats (numéro → nom, niveau, prix du marchand, classe), pain refusé par le loup
local DB = { [1] = { "Loup rôti", 55, 100, 0 }, [2] = { "Calmar grillé", 55, 100, 0 }, [3] = { "Viande filandreuse", 5, 1, 0 }, [4] = { "Pain de mage", 55, 0, 0 },
  [5] = { "Viande de quête", 60, 0, 12 }, [6] = { "Viande d'ours", 51, 60, 0 } }
BAG = {}
C_Container = C_Container or {}
C_Container.GetContainerNumSlots = function(b) return b == 0 and 16 or 0 end
C_Container.GetContainerItemInfo = function(b, s) local x = b == 0 and BAG[s]; return x and { itemID = x[1], stackCount = x[2], iconFileID = 100 + x[1], hyperlink = "|Hitem:" .. x[1] .. "|h[x]|h", isLocked = false } or nil end
C_Item = C_Item or {}
C_Item.GetItemInfo = function(id) local d = DB[id]; if d then return d[1], "link", 1, d[2], 45, "", "", 20, "", 1, d[3], d[4] end end
C_Item.GetItemCount = function(id) local n = 0; for _, x in pairs(BAG) do if x[1] == id then n = n + x[2] end end return n end
C_PetInfo = { GetPetHappiness = function() return HAPPY, ({ 75, 100, 125 })[HAPPY], 0 end, GetPetFoodTypes = function() return { "Viande", "Poisson" } end,
  CanPetEatItem = function(id) return DB[id] ~= nil and id ~= 4 end }
ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); run(60)
ns.VendorSellPrice = function(_, id) return DB[id] and DB[id][3] end
ns.AHValue = function(_, id) return id == 2 and 9000 or nil end
local fails = 0
local function check(label, ok, why) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why ~= nil) and (" · " .. tostring(why)) or "")); if not ok then fails = fails + 1 end end
local function card() return (ns._PetFood()) end
local function shown() local c = card(); return c and c:IsShown() and true or false end
local function say(e, a) FireEvent(e or "UNIT_HAPPINESS", a or "pet"); run(0.6) end
local attrs = {}
local function att(k) return attrs[k] end
-- Le bouton du jeu : ses réglages sécurisés (refusés en combat), la souris jamais dessus
local make = CreateFrame
CreateFrame = function(kind, name, ...)
  local f = make(kind, name, ...)
  if name == "FORGEVERPetFood" then
    f.SetAttribute = function(_, k, v) assert(not FIGHT, "réglé en combat"); attrs[k] = v end
    f.IsMouseOver = function() return false end
  end
  return f
end
BAG = { { 4, 20 }, { 3, 10 }, { 2, 5 }, { 1, 20 }, { 5, 3 }, { 1, 7 }, { 6, 4 } }

say(); check("content : pas de carte", not shown())
HAPPY = 2; FIGHT = true; say(); check("en combat : rien", not shown())
FIGHT = false; FireEvent("PLAYER_REGEN_ENABLED"); run(1); check("juste après le combat : rien", not shown())
run(1.5); check("deux secondes de calme : la carte", shown())
local _, list, sel = ns._PetFood()
check("plats : ce qu'il mange seulement, ni pain ni objet de quête", #list == 4, #list)
check("le moins cher parmi ceux qui le nourrissent bien, le calmar à 90 pièces en dernier des bons, le petit niveau à la fin",
  list[1].id == 1 and list[2].id == 6 and list[3].id == 2 and list[4].id == 3, list[1].id .. list[2].id .. list[3].id .. list[4].id)
check("son nom et son plat, en deux lignes courtes", card().title._text == "Hurlesang a faim" and card().line._text == "Clic : Loup rôti" and card().count._text == "27", card().title._text .. " / " .. card().line._text)
check("le clic : Nourrir le familier, sur la pile entamée", att("type1") == "spell" and att("spell") == 6991 and att("target-bag") == 0 and att("target-slot") == 6, tostring(att("target-slot")))
card()._scripts.OnEnter(card()); card()._scripts.OnLeave(card())

-- Molette : un autre plat, retenu
card()._scripts.OnMouseWheel(card(), -1)
check("molette : le plat suivant", card().line._text == "Clic : Viande d'ours" and att("target-slot") == 7, card().line._text)
card()._scripts.OnMouseWheel(card(), 1); card()._scripts.OnMouseWheel(card(), 1)
check("dans l'autre sens, en boucle", card().line._text == "Clic : Viande filandreuse", card().line._text)
card()._scripts.OnMouseWheel(card(), -1); card()._scripts.OnMouseWheel(card(), -1)

-- Un clic qui échoue (trop loin) : la carte reste ; un clic réussi : elle se tait le temps du repas, puis regarde encore
card()._scripts.PostClick(card(), "LeftButton"); FireEvent("BAG_UPDATE_DELAYED"); run(1)
check("clic sans effet : la carte reste", shown())
card()._scripts.PostClick(card(), "LeftButton"); BAG[7][2] = 3; FireEvent("BAG_UPDATE_DELAYED")
check("il mange : la carte s'en va", not shown())
say(); check("pendant le repas : rien", not shown())
run(26); check("il a encore faim après : elle revient, avec le même plat", shown() and card().line._text == "Clic : Viande d'ours", card().line._text)
HAPPY = 3; say(); run(1); check("content : elle s'en va toute seule", not shown())

-- Seulement satisfait : vingt secondes, puis cinq minutes de silence ; la souris dessus la garde
HAPPY = 2; say(); check("satisfait : la carte", shown())
run(22); check("vingt secondes : elle s'efface", not shown())
run(200); say(); check("silence", not shown())
run(120); say(); check("cinq minutes après : elle revient", shown())
FIGHT = true; FIGHT = false; FireEvent("PLAYER_REGEN_DISABLED"); check("début d'un combat : cachée tout de suite", not shown())
FIGHT = true; run(5); check("jamais remontrée en combat", not shown()); FIGHT = false
FireEvent("PLAYER_REGEN_ENABLED"); run(3); check("après : de nouveau là", shown())
-- Clic droit
card()._scripts.PostClick(card(), "RightButton"); check("clic droit : cachée", not shown())
run(800); say(); check("un quart d'heure de silence", not shown())
run(120); say(); check("puis elle revient", shown())

-- Mécontent : elle reste jusqu'au repas
HAPPY = 1; say(); local before = #TIMERS; run(60)
check("une seule minuterie, même après une minute", #TIMERS <= before + 1, before .. " → " .. #TIMERS)
check("mécontent : elle reste, en rouge", shown() and card().title._text == "Hurlesang est mécontent", card().title._text)
-- Mort, familier renvoyé, réglage coupé
DEAD.pet = true; say(); run(1); check("familier mort : rien", not shown()); DEAD.pet = nil
say(); check("ranimé : elle revient", shown())
PET = false; run(1.5); check("renvoyé : elle s'en va", not shown()); PET = true
ns.opts.petAlert = false; say(); check("réglage coupé : rien", not shown()); ns.opts.petAlert = true

-- Rien à lui donner : son régime, pas de clic, un seul rappel ; la nourriture arrive : la carte aussi
BAG = { { 4, 20 } }; HAPPY = 2; say()
check("sacs vides : ce qu'il mange, aucun clic", shown() and card().line._text == "Il mange : Viande, Poisson" and att("type1") == nil, card().line._text)
run(25); check("elle s'efface", not shown())
run(900); say(); check("un quart d'heure après : toujours rien", not shown())
BAG[2] = { 1, 5 }; FireEvent("BAG_UPDATE_DELAYED"); run(1)
check("de la viande dans les sacs : la carte revient", shown() and card().line._text == "Clic : Loup rôti")
BAG = {}; FireEvent("BAG_UPDATE_DELAYED"); check("dernier plat parti ailleurs : plus de clic", att("type1") == nil)
-- Vieux client sans la question « mange-t-il ceci ? »
C_PetInfo.CanPetEatItem = nil; BAG = { { 1, 5 } }; FireEvent("BAG_UPDATE_DELAYED")
check("le jeu ne sait pas dire ce qu'il mange : son régime", card().line._text == "Il mange : Viande, Poisson")

-- Un autre chasseur que moi, ou pas chasseur
card()._scripts.PostClick(card(), "RightButton"); run(1000)
FireEvent("UNIT_HAPPINESS", "party1pet"); run(1); check("familier d'un autre joueur : rien", not shown())
local said = 0
for _, m in ipairs(SCREEN) do if m:find("familier", 1, true) or m:find("Hurlesang", 1, true) then said = said + 1 end end
check("plus aucun long message à l'écran", said == 0)
ns.LANG = "en"; say(); check("en anglais", card().title._text == "Hurlesang is hungry" and card().line._text == "Eats: Viande, Poisson", card().title._text); ns.LANG = "fr"
local log = 0
for m in pairs(ns.db.errLog or {}) do log = log + 1; print("JOURNAL", m) end
check("aucune erreur notée", log == 0)
if fails > 0 then print("ÉCHEC " .. fails .. " vérification(s)") os.exit(1) else print("OK repas du familier") end
