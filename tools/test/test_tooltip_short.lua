-- Infobulle d'objet courte (09/12/2026 : bloc FORGEVER jugé trop long) : montants arrondis, fabrication en deux
-- lignes sans formule. Prix de vente (demande du 11/12/2026) : marchand et hôtel des ventes, pile comprise, le plus
-- rentable en vert, l'âge du prix, le prix habituel seulement s'il s'écarte nettement ; objet lié : le marchand seul
dofile("tools/test/test_drakotan.lua")
local fails = 0
local function check(label, ok) print((ok and "OK     " or "ÉCHEC  ") .. label); if not ok then fails = fails + 1 end end
local function plain(x) return (x:gsub("|T.-|t", ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|H.-|h", ""):gsub("|h", "")) end

local ID = 90011
ns.db.crafts = ns.db.crafts or {}
ns.db.crafts[ID] = { r = { [90012] = 2 }, m = 1, p = "Travail du cuir", by = { "Moi" } }
local P = { [90012] = 1241748, [ID] = 2779886 }
local realAH, realInfo, realHist, realCmp, realSell = ns.AHPrice, ns.AHPriceInfo, ns.AHHistory, ns.PriceCompare, ns.VendorSellPrice
local SELL, READ, USUAL, DAYS = 32856, time(), nil, 0
ns.AHPrice = function(_, id) return P[id] end
ns.AHPriceInfo = function(_, id) if P[id] then return P[id], READ, "me" end end
ns.AHHistory = function() return USUAL, DAYS end
ns.VendorSellPrice = function() return SELL end
ns.PriceCompare = function() return { ah = P[ID], sell = SELL } end

local RAW
local function tip(boundText, stack)
  local t = { out = {} }
  function t:GetTooltipData() return stack and { guid = "Item-1", lines = GAME_PRICE and { { type = 11, price = GAME_PRICE } } or nil } or {} end
  C_Item.GetItemLocation = function(g) return g == "Item-1" and { bag = 0 } or nil end
  C_Item.GetStackCount = function() return stack end
  function t:AddLine(l) self.out[#self.out + 1] = l end
  function t:AddDoubleLine(a, b) self.out[#self.out + 1] = a .. "  ||  " .. b end
  function t:GetName() return "WFOTestTip" end
  t.GetItem = function() return "x", "|cff0070dd|Hitem:" .. ID .. "::::::::60:::::|h[Armure de l'aube]|h|r" end
  _G.WFOTestTipTextLeft4 = { GetText = function() return boundText end }
  ns._OnTooltipItem(t)
  RAW = table.concat(t.out, "\n")
  return plain(RAW)
end

local free = tip("Torse")
print(free)
check("fabrication : coût le plus bas, arrondi (2 × 124 po 17 pa = 248 po)", free:find("Coût de fabrication  ||  248", 1, true) ~= nil)
check("bénéfice à l'HV sur une ligne (278 po − 5 % − dépôt − 248 po), sans formule", free:find("Bénéfice à l'HV  ||  +13 77", 1, true) ~= nil and not free:find("commission", 1, true))
check("prix de vente : marchand 3 po 29, HV arrondi (277 po 98 pa 86 pc → 278 po), avec la date du prix",
  free:find("Marchand  ||  3 29", 1, true) ~= nil and (free .. "\n"):find("Hôtel des ventes · " .. os.date("%d/%m") .. "  ||  278\n", 1, true) ~= nil)
check("titre : le logo devant FORGEVER", RAW:find("Media\\logo:14:14:0:0|t |cff33ccffFORGEVER|r", 1, true) ~= nil)
check("le plus rentable en vert : l'HV", RAW:find("Hôtel des ventes[^\n]*  ||  |cff40ff40") ~= nil and not RAW:find("Marchand|r  ||  |cff40ff40", 1, true))
check("plus de « Coût en achetant », « Vends-le » ni « Rapporte plus »", not free:find("achetant", 1, true)
  and not free:find("Vends-le", 1, true) and not free:find("Rapporte plus", 1, true))

-- Gangrétoffe de la capture : 20 pa au marchand, 70 pa 21 à l'HV hier, une pile de 13, 95 pa d'habitude
P[ID], SELL, READ, USUAL, DAYS = 7021, 2000, time() - 86400, 9500, 4
local pile = tip("Torse", 13)
print(pile)
check("pile : le prix d'une pièce, puis ×13 et le total ; date du prix", pile:find("Marchand  ||  20 ×13 : 2 60", 1, true) ~= nil
  and pile:find("Hôtel des ventes · " .. os.date("%d/%m", os.time() - 86400) .. "  ||  70 21 ×13 : 9 13", 1, true) ~= nil, pile)
-- Le jeu écrit déjà le total de la pile (31/12/2026, « marqué 2x le prix au marchand ? ») : notre ligne ne donne que la pièce
GAME_PRICE = 26000
local once = tip("Torse", 13)
GAME_PRICE = nil
check("total déjà écrit par le jeu : « Marchand » ne donne que le prix d'une pièce", once:find("Marchand  ||  20 la pièce\n", 1, true) ~= nil
  and once:find("Hôtel des ventes · " .. os.date("%d/%m", os.time() - 86400) .. "  ||  70 21 ×13 : 9 13", 1, true) ~= nil, once)
-- La ligne du jeu trouvée (31/12/2026, « le premier prix de vente doit être celui unitaire ») : elle passe au prix d'une
-- pièce, et « Marchand » donne le total de la pile
do
  local frame, got = { staticMoney = 26000 }, nil
  _G.WFOTestTipMoneyFrame1 = frame
  MoneyFrame_Update = function(f, v) got = f == frame and v or got; f.staticMoney = v end
  GAME_PRICE = 26000
  local unit = tip("Torse", 13)
  check("ligne du jeu : le prix d'une pièce (20 pa)", got == 2000, got)
  check("« Marchand » : le total de la pile", unit:find("Marchand  ||  ×13 : 2 60\n", 1, true) ~= nil, unit)
  frame.staticMoney, got = 555, nil
  local other = tip("Torse", 13)
  check("cadre d'argent d'un autre montant : pas touché, « Marchand » garde le prix d'une pièce", got == nil and other:find("Marchand  ||  20 la pièce\n", 1, true) ~= nil, other)
  GAME_PRICE, _G.WFOTestTipMoneyFrame1, MoneyFrame_Update = nil, nil, nil
end
check("plus de ligne « Prix habituel » : seul le dernier prix vu à l'HV (24/12/2026)", not pile:find("habituel", 1, true))
USUAL = 7500
check("prix habituel proche : pas de ligne non plus", not tip("Torse", 13):find("habituel", 1, true))
-- Après la commission de 5 %, 2 100 ne rapporte que 1 995 : le marchand est devant
P[ID] = 2100
tip("Torse")
check("l'HV rapporte moins une fois la commission payée : le marchand en vert", RAW:find("Marchand|r  ||  |cff40ff40", 1, true) ~= nil and not RAW:find("Hôtel des ventes[^\n]*  ||  |cff40ff40"))
local bound = tip("Lié")
check("objet lié : le marchand seul", bound:find("Marchand  ||", 1, true) ~= nil and not bound:find("Hôtel des ventes", 1, true))
-- Objet gris (31/12/2026) : pas de prix à l'hôtel des ventes, le marchand seul
do
  local was = C_Item.GetItemQualityByID
  C_Item.GetItemQualityByID = function() return 0 end
  local g = tip("Torse")
  C_Item.GetItemQualityByID = was
  check("objet gris : le marchand seul, pas l'hôtel des ventes", g:find("Marchand  ||", 1, true) ~= nil and not g:find("Hôtel des ventes", 1, true), g)
end
SELL = nil
check("objet lié sans prix : aucune ligne", not tip("Lié"):find("Vente", 1, true))

ns.AHPrice, ns.AHPriceInfo, ns.AHHistory, ns.PriceCompare, ns.VendorSellPrice = realAH, realInfo, realHist, realCmp, realSell
ns.db.crafts[ID] = nil
if fails > 0 then print("LUA ERROR " .. fails .. " échec(s)") os.exit(1) else print("OK infobulle courte") end
