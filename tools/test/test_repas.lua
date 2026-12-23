-- Manger et boire (23/12/2026) : la nourriture et les boissons des sacs sous la souris, les plus fortes d'abord, lues dans
-- la description des objets ; un clic ou 1 à 9 ; hors combat seulement ; coupé d'office.
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 40, faction = "Horde", name = "Test" }
local fails = 0
local function check(l, ok, v) print((ok and "OK     " or "ÉCHEC  ") .. l .. ((not ok and v ~= nil) and (" · " .. tostring(v)) or "")); if not ok then fails = fails + 1 end end
COMBAT = false
InCombatLockdown = function() return COMBAT end
local F = MockFrame
F.SetAttribute = function(s, k, v) assert(not COMBAT, "attribut changé en combat : " .. k); if not rawget(s, "_attr") then s._attr = {} end s._attr[k] = v end
F.GetAttribute = function(s, k) return rawget(s, "_attr") and s._attr[k] or nil end
local TEXT = {
  [101] = "Utiliser : Rend 874 points de vie en 27 sec. Vous devez rester assis pendant que vous mangez.",
  [102] = "Utiliser : Rend 2 148 points de vie en 30 sec. Vous devez rester assis pendant que vous mangez.",
  [103] = "Use: Restores 1,992 mana over 30 sec.  Must remain seated while drinking.",
  [104] = "Utiliser : Rend 700 à 900 points de vie.", -- une potion : pas un repas
  [105] = "Utiliser : Rend 1392 points de vie en 27 sec. Vous devez rester assis pendant que vous mangez.", -- niveau 45
  [106] = "Utiliser : Rend 1200 points de vie et 2100 points de mana en 30 sec. Vous devez rester assis.",
  [107] = "Utiliser : Rend 4\194\160410 points de mana en 30 sec. Vous devez rester assis pendant que vous buvez.", -- espace insécable
}
local READS, LOADED, ASKED, CLASS = {}, {}, {}, { [200] = 4 } -- (200 : une pièce d'armure)
C_Item.GetItemInfoInstant = function(id) return id, "", "", "", 0, CLASS[id] or 0, 0 end
C_Item.IsItemDataCachedByID = function(id) return LOADED[id] ~= false end
C_Item.RequestLoadItemDataByID = function(id) ASKED[id] = true end
local REQ = { [105] = 45 }
C_TooltipInfo = C_TooltipInfo or {}
C_TooltipInfo.GetItemByID = function(id) READS[id] = (READS[id] or 0) + 1; return { lines = { { leftText = "Objet " .. id }, { leftText = TEXT[id] or "Rien" } } } end
C_Item.GetItemInfo = function(id) id = tonumber(id) or tonumber(tostring(id):match("item:(%d+)")); return "Objet " .. tostring(id), nil, 1, 1, REQ[id] or 1 end
local function link(id) return "|cffffffff|Hitem:" .. id .. "::::::::60:::::|h[Objet " .. id .. "]|h|r" end
local BAG = {}
C_Container.GetContainerNumSlots = function(b) return b == 0 and 16 or 0 end
C_Container.GetContainerItemInfo = function(b, s) local x = b == 0 and BAG[s]; return x and { hyperlink = link(x[1]), itemID = x[1], stackCount = x[2], iconFileID = 134000 + x[1] } or nil end
local HP, HPMAX, MP, MPMAX = 1000, 1000, 500, 1000
UnitHealth = function() return HP end; UnitHealthMax = function() return HPMAX end
UnitPower = function() return MP end; UnitPowerMax = function() return MPMAX end
local BOUND, CLEARED = {}, 0
SetOverrideBindingClick = function(_, _, key, btn) BOUND[key] = btn end
ClearOverrideBindings = function() CLEARED = CLEARED + 1; BOUND = {} end
GetCursorPosition = function() return 400, 300 end
local ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); FireEvent("PLAYER_ENTERING_WORLD"); RunTimers()
local said = {}
ns.Notice = function(m, x) said[#said + 1] = tostring(m == ns and x or m) end

-- La lecture du texte
local hp, mp = ns.FoodFromText(TEXT[102]); check("français, nombre avec espace : 2148 PV", hp == 2148 and mp == 0, tostring(hp))
hp, mp = ns.FoodFromText(TEXT[103]); check("anglais, nombre avec virgule : 1992 mana", hp == 0 and mp == 1992, tostring(mp))
hp, mp = ns.FoodFromText(TEXT[106]); check("les deux : 1200 PV et 2100 mana", hp == 1200 and mp == 2100)
check("une potion n'est pas un repas", ns.FoodFromText(TEXT[104]) == nil)
hp, mp = ns.FoodFromText(TEXT[107]); check("espace insécable des milliers : 4410 mana", mp == 4410, tostring(mp))
-- Ce qui est lu, et quand
BAG = { { 200, 1 }, { 107, 5 } }; LOADED[107] = false
local l0 = ns.FoodList()
check("une pièce d'armure : sa description n'est même pas lue", READS[200] == nil)
check("objet pas encore chargé par le jeu : laissé pour l'instant, demandé au jeu, rien de retenu", #l0 == 0 and ASKED[107] == true and READS[107] == nil)
LOADED[107] = nil; l0 = ns.FoodList()
check("… chargé : il est là à l'ouverture suivante", #l0 == 1 and l0[1].id == 107 and l0[1].mp == 4410)
ns.FoodList(); check("… et sa description n'est lue qu'une fois", READS[107] == 1, READS[107])

-- La liste
BAG = { { 101, 5 }, { 104, 2 }, { 102, 20 }, { 103, 7 }, { 105, 3 }, { 101, 4 } }
local l = ns.FoodList()
local ids = {}
for i, x in ipairs(l) do ids[i] = x.id end
check("il te manque du mana : la boisson d'abord, puis la nourriture la plus forte", table.concat(ids, ",") == "103,102,101", table.concat(ids, ","))
check("deux piles du même objet : comptées ensemble", l[3].count == 9, l[3].count)
check("au-dessus de ton niveau et potion : laissées", #l == 3)
HP, MP = 300, 1000
l = ns.FoodList(); check("il te manque de la vie : la nourriture d'abord", l[1].id == 102 and l[3].id == 103, l[1].id)
MPMAX = 0
l = ns.FoodList(); check("sans mana : la nourriture seule", #l == 2 and l[1].id == 102)
MPMAX = 1000

-- La touche
check("coupée d'office : la touche dit où l'allumer, rien ne s'ouvre", ns.FoodMenu() == false and #said == 1 and ns._FoodMenuFrame() == nil, said[1])
ns:SetConfort("foodMenu", true)
COMBAT = true; check("en combat : refusé", ns.FoodMenu() == false and said[#said] == "Pas en combat."); COMBAT = false
check("ouverte", FORGEVER_Key("food") == true)
local m = ns._FoodMenuFrame()
check("… trois lignes, la première sur l'objet le plus utile", m:IsShown() and m.b[1]:IsShown() and m.b[3]:IsShown() and not m.b[4]:IsShown() and m.b[1]:GetAttribute("item") == "item:102", m.b[1]:GetAttribute("item"))
check("… avec ce qu'il rend et le nombre", tostring(m.b[1].sub:GetText()):find("2148", 1, true) and m.b[1].count:GetText() == "×20", m.b[1].sub:GetText())
check("… touches 1 à 3 prises le temps de la liste", BOUND["1"] == "FORGEVERRepas1" and BOUND["3"] == "FORGEVERRepas3" and BOUND["4"] == nil)
check("deuxième appui : fermée, touches rendues", ns.FoodMenu() == false and not m:IsShown() and BOUND["1"] == nil)
SlashCmdList.WFOPTIMIZER("repas"); check("« /wfo repas » l'ouvre aussi", m:IsShown())
FireEvent("PLAYER_REGEN_DISABLED"); check("le combat commence : fermée", not m:IsShown() and BOUND["1"] == nil)
BAG = { { 104, 2 } }
local n = #said; check("rien à manger : un mot, rien ne s'ouvre", ns.FoodMenu() == false and #said == n + 1 and not m:IsShown(), said[#said])
print(fails == 0 and "TOUT OK" or (fails .. " ÉCHEC(S)")); os.exit(fails == 0 and 0 or 1)
