-- Scan complet d'un autre addon lu au passage (13/12/2026 : « quand il scannait avec leur addon, mon addon indiquait une
-- mise à jour plus ancienne des prix ») : la liste de toutes les offres envoyée par le jeu met les prix de FORGEVER, leur
-- date, l'historique et les bonnes affaires à jour, sans rien demander au jeu.
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
local fails = 0
local function check(label, ok, why) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why ~= nil) and (" · " .. tostring(why)) or "")); if not ok then fails = fails + 1 end end
local CLOCK = 1000
function GetTime() return CLOCK end
GetItemInfo = function(x)
  local id = tonumber(x) or tonumber(tostring(x):match("item:(%d+)"))
  if id and id < 900000 then return "Objet " .. id, "|Hitem:" .. id .. "|h[x]|h", 2, 10, 1, "", "", 20, "", "i", 1 end
end
C_Item.GetItemInfo = GetItemInfo
local GEAR = { [15267] = "INVTYPE_WEAPON", [22673] = "INVTYPE_CHEST", [16000] = "INVTYPE_HEAD", [16001] = "INVTYPE_FEET" }
C_Item.GetItemInfoInstant = function(id) id = tonumber(id); if id then return id, "", "", GEAR[id] or "" end end
C_Item.GetDetailedItemLevelInfo = function(link) local id = tonumber(tostring(link):match("item:(%d+)")); return id == 22673 and 62 or 60 end
ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
AuctionHouseFrame = MockFrame.new("AuctionHouseFrame"); AuctionHouseFrame._shown = true

local SINGE = "|cff1eff00|Hitem:15267::::::::60:1485::1:1:12721|h[Brutaliseur du singe]|h|r"
local INCONNUE = "|cff1eff00|Hitem:16000::::::::60:1485::1:1:12999|h[Casque de l'inconnu]|h|r"
ns.db.ahSuffix = { [12721] = 77 }
-- Liste du jeu : { nombre, achat immédiat du lot, vendeur (seulement le tien), objet, lien, chargé au bout de combien de lectures }
local LIST, reads, asked = {}, {}, 0
local function list(l) LIST, reads = l, {} end
C_AuctionHouse = {
  GetNumReplicateItems = function() asked = asked + 1; return #LIST end,
  GetReplicateItemInfo = function(i)
    local e = LIST[i + 1]
    reads[i] = (reads[i] or 0) + 1
    local all = reads[i] > (e.wait or 0)
    return all and "Objet" or nil, nil, e.n, 2, true, 1, nil, 0, 0, e.buy, 0, nil, nil, e.owner, nil, 0, e.id, all
  end,
  GetReplicateItemLink = function(i) local e = LIST[i + 1]; return reads[i] > (e.wait or 0) and (e.link or ("item:" .. e.id)) or nil end,
}
FireEvent("AUCTION_HOUSE_SHOW"); RunTimers()
local d = ns:AHData()
d.t, d.prices[999] = time() - 3 * 86400, { p = 5, n = 1 }
list({
  { n = 20, buy = 2000, id = 2589 },                          -- 100 l'unité
  { n = 5, buy = 750, id = 2589 },                            -- 150 l'unité
  { n = 1, buy = 10, id = 2589, owner = "Drakotan" },         -- la tienne
  { n = 1, buy = 0, id = 2592 },                              -- enchère sans achat immédiat
  { n = 1, buy = 30000, id = 15267, link = SINGE, wait = 1 }, -- variante chargée à la 2e lecture
  { n = 1, buy = 52000, id = 22673 },
  { n = 1, buy = 8000, id = 16000, link = INCONNUE },         -- variante pas encore reconnue
  { n = 1, buy = 9000, id = 16001, wait = 99 },               -- jamais chargée
})
check("option coupée au départ, parmi les nouveautés", ns:Confort("ahFullScan") ~= true and table.concat(ns.NEW_FEATURES, ","):find("ahFullScan", 1, true) ~= nil)
FireEvent("REPLICATE_ITEM_LIST_UPDATE"); RunTimers()
check("option coupée : la liste n'est pas lue, rien ne change", asked == 0 and d.prices[999] ~= nil and not ns:IsScanning())
ns:SetConfort("ahFullScan", true)
FireEvent("REPLICATE_ITEM_LIST_UPDATE")
check("pendant la lecture : « lecture en cours », pas de second scan", ns:IsScanning())
ns:ScanAH()
check("« Lire les prix » attend la fin de la lecture", ns:IsScanning() and tostring(SCREEN[#SCREEN]):find("Attends", 1, true), SCREEN[#SCREEN])
RunTimers()
check("lecture finie", not ns:IsScanning())
check("prix au détail : le lot divisé par son nombre, le moins cher", ns:AHPrice(2589) == 100 and d.prices[2589].n == 25, d.prices[2589] and d.prices[2589].p)
check("ta propre offre ne compte pas", ns:AHPrice(2589) ~= 10)
check("enchère sans achat immédiat ignorée", d.prices[2592] == nil)
check("pièce d'équipement : son prix", ns:AHPrice(22673) == 52000)
check("variante chargée plus tard : son prix, sous sa variante", ns:AHPriceInfo(15267, SINGE) == 30000 and d.prices[15267] == nil and reads[4] == 2)
check("variante pas encore reconnue : aucun prix inventé", d.prices[16000] == nil and not (d.variants or {})["16000:0"])
check("objet jamais chargé : laissé de côté après les reprises", d.prices[16001] == nil and reads[7] == 4, reads[7])
check("la liste remplace la lecture d'avant", d.prices[999] == nil)
local p, t, who = ns:AHPriceInfo(2589)
check("date des prix : maintenant", d.t >= time() - 5 and t >= time() - 5 and who == "me" and d.n == 4, d.n)
check("historique du jour noté", (ns:AHDays(2589)[1] or {})[2] == 100)
check("bonnes affaires cherchées dans la liste", select(2, ns:AHDeals()) >= time() - 5)

-- Le même événement revient pour chaque objet chargé : la liste n'est pas relue
local before = asked
FireEvent("REPLICATE_ITEM_LIST_UPDATE"); RunTimers()
CLOCK = CLOCK + 600
FireEvent("REPLICATE_ITEM_LIST_UPDATE"); RunTimers()
check("événements des objets chargés ensuite : pas de relecture", asked == before)
-- Nouvelle liste (15 minutes au moins après) : relue
CLOCK = CLOCK + 301
list({ { n = 10, buy = 800, id = 2589 } })
FireEvent("REPLICATE_ITEM_LIST_UPDATE"); RunTimers()
check("nouvelle liste un quart d'heure plus tard : relue", ns:AHPrice(2589) == 80 and d.prices[22673] == nil)

-- Hôtel des ventes refermé pendant le premier passage : rien n'est gardé
CLOCK = CLOCK + 901
local big = {}
for i = 1, 1200 do big[i] = { n = 1, buy = 5000 + i, id = 3000 + i } end
list(big)
FireEvent("REPLICATE_ITEM_LIST_UPDATE")
AuctionHouseFrame._shown = false
RunTimers()
check("refermé avant la fin : les prix d'avant restent", ns:AHPrice(2589) == 80 and d.prices[3001] == nil and not ns:IsScanning())
-- Grande liste lue par paquets
AuctionHouseFrame._shown = true
CLOCK = CLOCK + 901
FireEvent("REPLICATE_ITEM_LIST_UPDATE"); RunTimers()
check("1 200 offres lues par paquets", d.n == 1200 and ns:AHPrice(3001) == 5001 and ns:AHPrice(4200) == 6200, d.n)

if fails > 0 then os.exit(1) end
print("SCAN COMPLET LU OK")
