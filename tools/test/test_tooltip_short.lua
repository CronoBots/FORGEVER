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
  function t:GetName() return TIPNAME or "WFOTestTip" end
  t.GetItem = function() return "x", "|cff0070dd|Hitem:" .. ID .. "::::::::60:::::|h[Armure de l'aube]|h|r" end
  _G.WFOTestTipTextLeft4 = { GetText = function() return boundText end }
  if HIDE_PRICE then HID = ns._HideGamePrice(t, { price = HIDE_PRICE }) end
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
check("titre : le logo devant FORGEVER", RAW:find("Media\\logo:16:16:0:0|t |cff33ccffFORGEVER|r", 1, true) ~= nil)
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
check("total déjà écrit par le jeu : « Marchand » détaille quand même, comme l'hôtel des ventes", once:find("Marchand  ||  20 ×13 : 2 60\n", 1, true) ~= nil
  and once:find("Hôtel des ventes · " .. os.date("%d/%m", os.time() - 86400) .. "  ||  70 21 ×13 : 9 13", 1, true) ~= nil, once)
-- La ligne « Prix de vente » du jeu retirée (31/12/2026, « oui, masque-la ») : refusée sur l'infobulle du jeu, notre
-- « Marchand » toujours écrit ; remise telle quelle si notre ligne ne vient pas ; jamais sur une autre infobulle
do
  local back
  SetTooltipMoney = function(_, money, _, prefix) back = prefix .. money end
  TIPNAME, HIDE_PRICE, GAME_PRICE = "GameTooltip", 26000, 26000
  local g = tip("Torse", 13)
  check("infobulle du jeu : la ligne de prix est refusée", HID == true)
  check("… « Marchand » la remplace, pièce puis pile, et rien n'est remis", g:find("Marchand  ||  20 ×13 : 2 60\n", 1, true) ~= nil and back == nil, g)
  HIDE_PRICE, GAME_PRICE = 2000, 2000
  local one = tip("Torse")
  check("une seule pièce, l'HV paie mieux : « Marchand » écrit quand même", one:find("Marchand  ||  20\n", 1, true) ~= nil and back == nil, one)
  local wasW = ns._WhereLine
  ns._WhereLine = function() return true end
  local put = tip("Torse")
  ns._WhereLine = wasW
  -- (toujours en texte : le cadre d'argent du jeu n'est jamais touché — erreur « tainted by FORGEVER » du 31/12/2026)
  check("notre ligne « Marchand » pas écrite : la ligne du jeu revient, en texte", put:find("Prix de vente : 20", 1, true) ~= nil, put)
  check("… sans jamais passer par le cadre d'argent du jeu", back == nil, back)
  back = nil
  ns:SetConfort("tipOnePrice", false)
  tip("Torse")
  check("réglage coupé : la ligne du jeu n'est pas refusée", HID == nil and back == nil)
  ns:SetConfort("tipOnePrice", true)
  TIPNAME = "AutreInfobulle"
  tip("Torse")
  check("infobulle d'un autre addon : jamais refusée", HID == nil)
  TIPNAME, HIDE_PRICE, GAME_PRICE, HID, SetTooltipMoney = nil, nil, nil, nil, nil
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
