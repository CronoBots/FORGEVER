-- Réaux de Terremine : boss qui en donnent, une fois par jour, ce qu'ils donnent vraiment, prix du marchand, page et portraits
dofile("tools/test/test_drakotan.lua")
local fails = 0
local function check(label, ok, extra) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and extra ~= nil) and (" : " .. tostring(extra)) or "")); if not ok then fails = fails + 1 end end
local NOW, LEFT = GetServerTime and GetServerTime() or time(), 5 * 3600
GetServerTime = function() return NOW end
C_DateAndTime = C_DateAndTime or {}; C_DateAndTime.GetSecondsUntilDailyReset = function() return LEFT end
local money = { quantity = 39, maxQuantity = 250, name = "Réal de Terremine terni", iconFileID = 133799 }
C_CurrencyInfo = C_CurrencyInfo or {}
local oldCur = C_CurrencyInfo.GetCurrencyInfo
C_CurrencyInfo.GetCurrencyInfo = function(id) if id == 3469 then return money end return oldCur and oldCur(id) end
FireEvent("PLAYER_LOGIN"); RunTimers(); RunTimers()

check("compteur du jeu et plafond", ns:RealCount() == 39 and select(2, ns:RealCount()) == 250)
check("un boss de niveau 55 et plus", ns:RealGives(9019) == 1)
check("un boss trop bas des Profondeurs : non", ns:RealGives(9018) == nil)
check("un boss de raid : non tant qu'il n'en a pas donné", ns:RealGives(11502, 2717) == nil)
local function dungeon(zid) for _, d in ipairs(ns:RealDungeons()) do if d.zid == zid then return d end end end
local scholo = dungeon(2057)
check("Scholomance compte ses boss", scholo and scholo.n >= 6, scholo and scholo.n)
local new = 0; for _, d in ipairs(ns:RealDungeons()) do if d.zid == 16554 or d.zid == 16667 then new = new + 1 end end
check("les deux donjons de Forever y sont", new == 2, new)
local raid = false; for _, d in ipairs(ns:RealDungeons()) do if ns.IsRaidInstance(d.zid) then raid = true end end
check("aucun raid", not raid)

-- Corps fouillé : le Réal vient de ce boss
local slots = {}
GetNumLootItems = function() return #slots end
GetLootSlotInfo = function(i) local s = slots[i]; return 1, s.n, s.q or 1, s.cur, 1 end
GetLootSlotLink = function(i) return slots[i].link end
GetLootSourceInfo = function(i) return slots[i].guid, 1 end
IsInInstance = function() return true, "party" end
local function guid(npc, uid) return "Creature-0-1465-289-12345-" .. npc .. "-0000" .. (uid or npc) end
local n0 = scholo.n
slots = { { n = "Épée", guid = guid(10503), link = "|Hitem:1|h" }, { n = "Réal", q = 1, cur = 3469, guid = guid(10503) } }
FireEvent("LOOT_READY"); FireEvent("LOOT_OPENED")
check("boss compté une seule fois", ns:RealGot(10503) == 1)
check("il quitte la liste du jour", dungeon(2057).n == n0 - 1, dungeon(2057).n)
check("vu en donner : confirmé", select(2, ns:RealGives(10503)) == true)
-- Le dernier boss en donne trois : retenu pour les prochains jours
slots = { { n = "Réal", q = 3, cur = 3469, guid = guid(1853) } }; FireEvent("LOOT_READY")
check("trois d'un coup", ns:RealGot(1853) == 3 and ns:RealGives(1853) == 3)
-- Objet et non monnaie : reconnu aussi
slots = { { n = "Réal", q = 1, link = "|Hitem:226404::|h[Réal]|h", guid = guid(10432) } }; FireEvent("LOOT_READY")
check("en objet : reconnu", ns:RealGot(10432) == 1)
-- Sans corps (coffre) : le compteur du jeu, après le combat gagné
ns.ENCOUNTER_BOSS[2805] = 10506
FireEvent("ENCOUNTER_END", 2805, "Kirtonos", 1, 5, 1)
FireEvent("CURRENCY_DISPLAY_UPDATE", 3469, 43, 1)
check("reçu sans corps : le boss qu'on vient de vaincre", ns:RealGot(10506) == 1)
FireEvent("CURRENCY_DISPLAY_UPDATE", 3469, 0, -43)
check("dépensé : rien de compté", ns:RealGot(10506) == 1)
-- Un boss qui n'en donne jamais : deux fois, et il sort de la liste
slots = { { n = "Épée", guid = guid(10505, "a") } }; FireEvent("LOOT_READY"); RunTimers()
check("une fois sans : encore attendu", ns:RealGives(10505) == 1)
slots = { { n = "Épée", guid = guid(10505, "b") } }; FireEvent("LOOT_READY"); FireEvent("LOOT_OPENED"); RunTimers()
check("deux fois sans : plus attendu", ns:RealGives(10505) == nil)
-- Remise à zéro
NOW = NOW + LEFT + 60; LEFT = 86400
check("le lendemain : tout est de nouveau possible", ns:RealGot(10503) == nil and ns:RealGives(1853) == 3)

-- Marchand : prix des guides, puis les siens
local price, sure = ns:RealCost(272440)
check("bijou : prix des guides", price == 125 and sure == false, price)
check("ceinture : prix des guides", ns:RealCost(272403) == 100)
check("relique : prix des guides", ns:RealCost(272434) == 50)
check("objet d'un autre : pas de prix", ns:RealCost(19019) == nil)
GetMerchantNumItems = function() return 2 end
GetMerchantItemLink = function(i) return i == 1 and "|Hitem:272440::|h[Bijou]|h" or "|Hitem:13518::|h[Recette]|h" end
GetMerchantItemCostInfo = function() return 1 end
GetMerchantItemCostItem = function(i) return 1, i == 1 and 130 or 50, "|Hcurrency:3469|h[Réal]|h", "Réal" end
FireEvent("MERCHANT_SHOW")
price, sure = ns:RealCost(272440)
check("lu chez lui : son vrai prix", price == 130 and sure == true, price)
check("ses recettes sont retenues", ns:RealCost(13518) == 50)

-- Page
ns:ShowHub("reals"); local hub = WFOHubFrame
local function rows() local t = {}; for _, r in ipairs(hub.rows) do if r:IsShown() and r.data then t[#t + 1] = r.data end end return t end
check("titre de la page", hub.pageTitle._text == "Réaux de Terremine", hub.pageTitle._text)
check("tuile : combien tu en as", FORGEVER_NS._HeroFrame.title._text:find("39 / 250", 1, true) == 1, FORGEVER_NS._HeroFrame.title._text)
local gain, dun = 0, 0
for _, d in ipairs(rows()) do if tostring(d.key):find("^reel:") then gain = gain + 1 elseif tostring(d.key):find("^reeld:") then dun = dun + 1 end end
check("objets qui t'améliorent, donjons du jour", gain > 0 and dun >= 5, gain .. "/" .. dun)
hub.realAll = true; ns:ShowHub("reals")
local all = 0; for _, d in ipairs(rows()) do if tostring(d.key):find("^reel:") then all = all + 1 end end
check("« Pour moi » décoché : tout ce qu'il vend", all > gain, all)
hub.realAll = false
money.quantity = 250; ns:ShowHub("reals")
check("bourse pleine : prévenu", rows()[1].title == "Ta bourse est pleine", rows()[1].title)
-- En-tête : le nom de la meilleure amélioration suit le jeu quand il arrive (24/12/2026 : il restait en anglais)
do
  local H = FORGEVER_NS._HeroFrame
  local line = tostring(H.line._text or "")
  if line:find("meilleure amélioration", 1, true) then
    local old, oldC = GetItemInfo, C_Item and C_Item.GetItemInfo
    GetItemInfo = function() return nil end; if C_Item then C_Item.GetItemInfo = GetItemInfo end
    ns._heroWait = nil; ns:ShowHub("reals"); RunTimers()
    check("nom pas encore chargé : la page attend le jeu", ns._heroWait == "reals", tostring(ns._heroWait))
    GetItemInfo = function(id) return "Nom du jeu", "|Hitem:" .. tostring(id) .. "|h[x]|h", 3 end; if C_Item then C_Item.GetItemInfo = GetItemInfo end
    ns:RefreshHubItems(); RunTimers()
    check("nom arrivé : l'en-tête le reprend", tostring(H.line._text):find("Nom du jeu", 1, true) ~= nil and ns._heroWait == nil, H.line._text)
    GetItemInfo = old; if C_Item then C_Item.GetItemInfo = oldC end
  else check("en-tête : une meilleure amélioration à tester", false, line) end
end
print(fails == 0 and "OK     Réaux de Terremine" or ("ÉCHEC  " .. fails))
