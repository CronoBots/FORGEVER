-- Objectifs et hôtel des ventes (01/01/2027, « ça ne me dit pas quoi faire, juste hôtel des ventes, et même pas ouvert sur
-- l'objet ») : ButsOu.lua dit combien acheter et à quel prix, ouvre l'hôtel des ventes sur l'objet, et se souvient de ce
-- qui est acheté mais encore au courrier. Jamais d'achat : seulement la recherche.
dofile("tools/test/test_drakotan.lua")
local fails = 0
local function check(l, ok, v) print((ok and "OK     " or "ÉCHEC  ") .. l .. (ok and "" or "  → " .. tostring(v))); if not ok then fails = fails + 1 end end
local G = ns.Goals
ns:SetConfort("goals", true)
for i = #G.list(), 1, -1 do table.remove(G.list(), i) end
local BAG, AH, OPEN, FOUND, CLOCK, LEFT = {}, {}, false, {}, 1800000000, 0
UnitFactionGroup = function() return "Horde" end
ns.OwnedCount = function(_, id) return BAG[id] or 0 end
ns.AHPrice = function(_, id) return AH[id] end
ns.IsAHOpen = function() return OPEN end
ns.AHTabFind = function(name, want) FOUND[#FOUND + 1] = { name = name, want = want } return true end
time = function() return CLOCK end
GetInboxNumItems = function() return LEFT, LEFT end
local info = function(id) return "Objet " .. tostring(id) end
C_Item.GetItemInfo, GetItemInfo = info, info
local function open() OPEN = true; FireEvent("AUCTION_HOUSE_SHOW"); RunTimers() end

-- L'étape dit quoi faire
AH[14047] = 1500; G.forgetWhere()
local s = G.mat(14047, 20, 5)
check("combien en acheter, et le prix", s.where:find("Achètes-en 15 à l'hôtel des ventes", 1, true) and s.where:find("environ", 1, true) and s.buy == 15, s.where)
s = G.mat(14047, 6, 5); check("un seul : « Achète-le »", s.where:find("^Achète%-le à l'hôtel des ventes") and s.buy == 1, s.where)

-- Un objectif dont l'étape en cours est un achat
local buy = { text = "Libram", item = 14047, need = 15, cur = 0, how = "ah", buy = 15, at = { map = 1454, x = 55, y = 63 } }
local goal = { kind = "test", id = 1 }
local steps, guided = { steps = { buy }, now = 1 }, goal
local realSteps, realGuided = G.steps, G.guided
G.steps = function() return steps end
G.guided = function() return guided end
open()
check("arrivé avec la flèche : l'objet cherché, avec sa quantité", #FOUND == 1 and FOUND[1].name == "Objet 14047" and FOUND[1].want.id == 14047 and FOUND[1].want.n == 15, #FOUND)
check("… sans changer ta vue habituelle", FOUND[1] and FOUND[1].want.keep == true)
ns:SetConfort("goalsAH", false); open()
check("option coupée : rien", #FOUND == 1, #FOUND); ns:SetConfort("goalsAH", true)
guided = nil; C_Map.GetUserWaypoint = function() return nil end; open()
check("venu pour autre chose : rien", #FOUND == 1, #FOUND)
guided = goal
OPEN = true; FireEvent("AUCTION_HOUSE_SHOW"); OPEN = false; RunTimers()
check("fenêtre déjà refermée : rien", #FOUND == 1, #FOUND)
buy.done = true; open(); check("déjà fait : rien", #FOUND == 1, #FOUND); buy.done = nil
steps = { steps = { { text = "Va voir X", at = buy.at }, buy }, now = 1 }
open(); check("l'étape en cours est ailleurs : rien", #FOUND == 1, #FOUND)
-- Nom pas encore connu : redemandé, puis cherché
steps = { steps = { buy }, now = 1 }
local asks = 0
C_Item.GetItemInfo = function(id) asks = asks + 1; if asks > 1 then return info(id) end end
open(); check("nom arrivé en retard : cherché quand même", #FOUND == 2, #FOUND)
C_Item.GetItemInfo = info
G.steps, G.guided = realSteps, realGuided

-- Acheté, encore au courrier
check("un objectif suivi", G.add("ench", 5))
BAG[14047] = 2
G.bought(14047, 10)
check("au courrier : 10", G.inMail(14047) == 10, G.inMail(14047))
s = G.mat(14047, 12, 2); check("rien à racheter : il t'attend", s.how == "mail" and s.where:find("boîte aux lettres", 1, true) and not s.cost, s.where)
s = G.mat(14047, 20, 2); check("il en manque encore : seulement le reste", s.buy == 8, s.buy)
BAG[14047] = 6; check("une partie relevée", G.inMail(14047) == 6, G.inMail(14047))
G.bought(14047, 4); check("un autre achat s'ajoute", G.inMail(14047) == 10, G.inMail(14047))
BAG[14047] = 16; check("tout arrivé : oublié", G.inMail(14047) == 0, G.inMail(14047))
G.bought(14047, 5); LEFT = 3; FireEvent("MAIL_INBOX_UPDATE"); FireEvent("MAIL_CLOSED")
check("boîte fermée avec des lettres : gardé", G.inMail(14047) == 5, G.inMail(14047))
LEFT = 0; FireEvent("MAIL_INBOX_UPDATE"); FireEvent("MAIL_CLOSED")
check("boîte vide : oublié", G.inMail(14047) == 0, G.inMail(14047))
G.bought(14047, 5); CLOCK = CLOCK + 31 * 86400
check("après un mois : oublié", G.inMail(14047) == 0, G.inMail(14047))
ns:SetConfort("goals", false); G.bought(14047, 5); ns:SetConfort("goals", true)
check("objectifs coupés : rien de retenu", G.inMail(14047) == 0, G.inMail(14047))
if fails > 0 then error(fails .. " échec(s)") end
print("BUTS HV : OK")
