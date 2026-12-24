-- Au comptoir : racheter un objet vendu par erreur (jamais sans clic, jamais pour une vente normale) et « Tout apprendre »
-- chez le maître (après confirmation, rang par rang, sans dépasser ton or).
dofile("tools/test/wowmock.lua")
PLAYER = { class = "MAGE", level = 60, faction = "Horde", name = "Drakotan" }
NOW = 1000
function GetTime() return NOW end
local ITEMS = { -- nom, qualité, prix, emplacement, classe
  [100] = { "Patte de loup", 0, 5, "", 15 }, [101] = { "Étoffe runique", 1, 400, "", 7 }, [102] = { "Lin", 1, 13, "", 7 }, [103] = { "Vieille robe", 2, 900, "INVTYPE_CHEST", 4 } }
C_Item.GetItemInfo = function(x)
  local id = tonumber(x) or tonumber(tostring(x):match("item:(%d+)"))
  local i = ITEMS[id]
  if not i then return nil end
  return i[1], "|Hitem:" .. id .. "|h[" .. i[1] .. "]|h", i[2], 1, 1, "", "", 20, i[4], 134400, i[3], i[5], 1, 0, 0
end
SOLD, BACK = {}, {}
GetNumBuybackItems = function() return #SOLD end
GetBuybackItemInfo = function(i) local s = SOLD[i]; if s then return ITEMS[s.id][1], 1, s.price, s.n or 1, 1, true, s.bound or false end end
GetBuybackItemLink = function(i) local s = SOLD[i]; return s and "|cffffffff|Hitem:" .. s.id .. "|h[" .. ITEMS[s.id][1] .. "]|h|r" end
BuybackItem = function(i) BACK[#BACK + 1] = SOLD[i].id; table.remove(SOLD, i) end
MONEY = 100000
GetMoney = function() return MONEY end
-- Le maître : nom, rang, prix, état ; apprendre un rang débloque le suivant
Enum.TrainerType = { Class = 0, Pet = 2 }
TYPE = 0
C_Trainer = { GetTrainerType = function() return TYPE end }
TEACH = { { "Boule de feu", "Rang 5", 4000, "available" }, { "Boule de feu", "Rang 6", 6000, "unavailable" }, { "Armure de mage", "Rang 1", 8000, "available" }, { "Couture", "", 10, "available", true }, { "Éclair de givre", "Rang 2", 100, "used" } }
GetNumTrainerServices = function() return #TEACH end
GetTrainerServiceInfo = function(i) local t = TEACH[i]; return t[1], t[4], 1, 1, t[2] end
GetTrainerServiceCost = function(i) return TEACH[i][3], TEACH[i][5] or false end
BOUGHT = {}
BuyTrainerService = function(i)
  local t = TEACH[i]
  assert(t[4] == "available", "appris sans être proposé")
  BOUGHT[#BOUGHT + 1] = t[1] .. " " .. t[2]; MONEY = MONEY - t[3]
  C_Timer.After(0.1, function() t[4] = "used"; if t[2] == "Rang 5" then TEACH[2][4] = "available" end end)
end
POPUP = nil
StaticPopupDialogs = StaticPopupDialogs or {}
StaticPopup_Show = function(k, text) POPUP = { k, text } end
StaticPopup_Hide = function() POPUP = nil end

ns = LoadAddon("FORGEVER")
local fails = 0
local function check(label, ok, why) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why ~= nil) and (" · " .. tostring(why)) or "")); if not ok then fails = fails + 1 end end
local function plain(x) return (tostring(x):gsub("|T.-|t", ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|H.-|h", ""):gsub("|h", "")) end
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); FireEvent("PLAYER_ENTERING_WORLD"); RunTimers()
for _, k in ipairs({ "buyBack", "trainAll" }) do ns:SetConfort(k, true) end; RunTimers() -- (nouveautés, coupées au départ)
local function sell(id, price, n, bound) SOLD[#SOLD + 1] = { id = id, price = price, n = n, bound = bound }; FireEvent("MERCHANT_UPDATE") end

-- Racheter
SOLD = { { id = 103, price = 900 } }
ns.ConfortMark(103, "keep")
FireEvent("MERCHANT_SHOW"); FireEvent("MERCHANT_UPDATE")
local card, wrong = ns._BuyBack()
check("ventes d'avant : rien à dire", card == nil and #wrong == 0)
sell(100, 5); sell(102, 13, 20)
card, wrong = ns._BuyBack()
check("ventes normales : aucune carte", card == nil and #wrong == 0)
sell(103, 900)
card, wrong = ns._BuyBack()
check("objet marqué « à garder » vendu : la carte le dit", card and card:IsShown() and #wrong == 1 and plain(card.rows[1].why:GetText()):find("garder") ~= nil, card and card.rows[1].why:GetText())
check("rien n'est racheté tout seul", #BACK == 0)
ns.AHValue = function(_, id) return id == 101 and 9000 or nil end
sell(101, 8000, 20)
card, wrong = ns._BuyBack()
check("étoffe bien plus chère à l'hôtel des ventes : deuxième ligne", #wrong == 2 and card.rows[2]:IsShown() and plain(card.rows[1].why:GetText()):find("18") ~= nil, card.rows[1].why:GetText())
sell(101, 8000, 20, true)
check("liée : l'hôtel des ventes ne compte pas", #select(2, ns._BuyBack()) == 2)
card.rows[1].btn._scripts.OnClick(card.rows[1].btn); FireEvent("MERCHANT_UPDATE")
card, wrong = ns._BuyBack()
check("clic sur « Racheter » : racheté, la ligne s'en va", BACK[1] == 101 and #wrong == 1 and wrong[1].link:find("item:103") ~= nil, #wrong)
card.close._scripts.OnClick(card.close)
check("croix : la carte se ferme", not card:IsShown())
FireEvent("MERCHANT_UPDATE"); check("et ne revient pas pour la même vente", not card:IsShown())
ns.ConfortMark(103)
local OLDGAIN = ns.UpgradeGain
ns.UpgradeGain = function() return 12.5 end
ns.ItemInfo = function() return { id = 103, loc = "INVTYPE_CHEST" } end
sell(103, 950)
check("objet qui t'améliorait", card:IsShown() and plain(card.rows[1].why:GetText()):find("12.5") ~= nil, card.rows[1].why:GetText())
ns.ConfortMark(103, "junk"); sell(103, 951)
check("marqué « à vendre » : jamais signalé", #select(2, ns._BuyBack()) == 1)
FireEvent("MERCHANT_CLOSED"); check("marchand fermé : plus de carte", not card:IsShown())
ns:SetConfort("buyBack", false); ns.ConfortMark(103); FireEvent("MERCHANT_SHOW"); sell(103, 952)
check("option coupée : plus rien", not card:IsShown())
ns.UpgradeGain = OLDGAIN
-- Au choix : un matériau qui fait encore monter ton métier (24/12/2026)
do
  ns:SetConfort("buyBack", true); SOLD = {}; FireEvent("MERCHANT_SHOW")
  local oldP, oldS = ns.ItemProfessions, ns.ItemSkillUse
  ns.ItemProfessions = function(id) return id == 102 and { { line = 197, n = 3, you = true, who = {} } } or {} end
  ns.ItemSkillUse = function() return { up = 2, grey = 0, learn = 0, best = "yellow" } end
  local before = #select(2, ns._BuyBack())
  sell(102, 13, 5)
  check("matériau de ton métier vendu, option éteinte : rien de plus (il se vend souvent exprès)", #select(2, ns._BuyBack()) == before)
  ns:SetConfort("buyBackSkill", true)
  sell(102, 13, 6)
  local c2, w2 = ns._BuyBack()
  check("option allumée : la carte dit qu'il fait encore monter ton métier", #w2 == before + 1 and plain(w2[1].why or ""):find("monter ton métier", 1, true) ~= nil, w2[1] and w2[1].why)
  ns:SetConfort("buyBackSkill", false); ns:SetConfort("buyBack", false)
  ns.ItemProfessions, ns.ItemSkillUse = oldP, oldS
  FireEvent("MERCHANT_CLOSED")
end

-- Tout apprendre
ClassTrainerFrame = CreateFrame("Frame"); ClassTrainerFrame.TrainButton = CreateFrame("Button")
FireEvent("TRAINER_SHOW"); RunTimers()
local b = ns._TrainButton()
check("bouton « Tout apprendre »", b and b:IsShown())
local l, cost = ns._TrainList()
check("ce qui est proposé, sans le nouveau métier", #l == 2 and cost == 12000, cost)
b._scripts.OnClick(b)
check("d'abord la question, avec le prix", LAST_ASK and #BOUGHT == 0 and plain(LAST_ASK.text):find("2 techniques") ~= nil, LAST_ASK and LAST_ASK.text)
LAST_ASK.onAccept(); RunTimers()
check("oui : les deux sorts, puis le rang débloqué, une seule fois chacun", #BOUGHT == 3 and BOUGHT[3] == "Boule de feu Rang 6", table.concat(BOUGHT, ", "))
check("le métier n'est pas pris", TEACH[4][4] == "available" and MONEY == 82000, MONEY)
FireEvent("TRAINER_UPDATE"); RunTimers()
check("plus rien à apprendre : plus de bouton", not b:IsShown())
TEACH = { { "Sort cher", "", 90000, "available" }, { "Petit sort", "", 100, "available" } }; BOUGHT = {}
FireEvent("TRAINER_UPDATE"); RunTimers(); ns:TrainAll(); RunTimers()
check("or insuffisant : seulement ce que tu peux payer", #BOUGHT == 1 and BOUGHT[1] == "Petit sort " and MONEY == 81900, table.concat(BOUGHT, ", "))
TYPE = 2; TEACH = { { "Morsure", "", 10, "available" }, { "Griffe", "", 10, "available" } }; FireEvent("TRAINER_UPDATE"); RunTimers()
check("dresseur de familiers : à choisir toi-même", not b:IsShown() and #ns._TrainList() == 0)
TYPE = 0; FireEvent("TRAINER_CLOSED"); BOUGHT = {}; ns:TrainAll(); RunTimers(); check("maître quitté : rien n'est appris", #BOUGHT == 0)
print(fails == 0 and "COMPTOIR OK" or ("ÉCHEC : " .. fails .. " contrôle(s)"))
