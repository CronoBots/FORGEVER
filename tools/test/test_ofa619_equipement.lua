-- Relecture de OneForAll 6.19 (20/12/2026), lot « équipement et métiers » : pièces d'un ensemble choisies à la main et
-- où elles sont, prix JcJ lus chez le vendeur, filtre par type et « Mes 3 meilleures », vitesse d'arme et stats sans
-- poids, ateliers de campement dans le plan, revente à l'hôtel des ventes, liste « sacs sans la banque », boutons
-- « Fabriquer », comparaison à un ensemble, enchantement visé
dofile("tools/test/wowmock.lua")
PLAYER = { class = "WARRIOR", level = 60, faction = "Horde", name = "Drakotan" }
local ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); FireEvent("PLAYER_ENTERING_WORLD"); RunTimers()
local fails = 0
local function check(label, ok, why) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why ~= nil) and (" · " .. tostring(why)) or "")); if not ok then fails = fails + 1 end end

-- Ateliers de campement : table tirée des fichiers du jeu
check("ateliers : 10 tirés du jeu", #ns.PLAN_STATIONS == 10, #ns.PLAN_STATIONS)
local tan = ns.RecipeStation(10650)
check("cuir : râtelier de tannage (279941, compétence 140)", tan and tan[1] == "Tanning Rack" and tan[2] == 279941 and tan[3] == 140, tan and tan[1])
check("recette ordinaire : pas d'atelier", ns.RecipeStation(2149) == nil)
check("un atelier n'est pas posable sans l'objet ni sa recette", not ns.HasStation(tan))
local oldOwned = ns.OwnedCount
ns.OwnedCount = function(self, id, b) if id == 279941 then return 1 end return oldOwned(self, id, b) end
check("objet dans les sacs : posable", ns.HasStation(tan))
ns.OwnedCount = oldOwned

-- Vitesse de l'arme : poids à toi, compté pour une arme seulement
local key = ns:GetProfileKey()
local w = ns:GetWeights(key)
local slow
for id in pairs(ns.ITEMS_NAME or {}) do
  local d = ns.DBItem(id)
  if d and d.loc == "INVTYPE_2HWEAPON" and (d.speed or 0) > 3 then slow = id; break end
end
check("une arme lente existe dans la base", slow ~= nil)
if slow then
  local link = "item:" .. slow .. "::::::::60"
  local before = ns:ScoreItem(link, { slot = 16, intrinsic = true }) or 0
  local t = {}; for k, v in pairs(w) do t[k] = v end; t.SPEED = 10
  ns:SetWeights(key, t); ns:InvalidateCaches()
  local after = ns:ScoreItem(link, { slot = 16, intrinsic = true }) or 0
  check("vitesse : + poids × vitesse", math.abs(after - before - 10 * ns.DBItem(slow).speed) < 0.01, after - before)
  t.SPEED = nil; ns:SetWeights(key, t); ns:InvalidateCaches()
end
check("stats sans poids conseillé : dans l'éditeur", ns.STAT_LABELS.SPEN and ns.STAT_LABELS.HP5 and ns.STAT_LABELS.SPEED and true)
check("pénétration des sorts : lue sur le client", ns.STAT_KEYS.ITEM_MOD_SPELL_PENETRATION_SHORT == "SPEN")

-- Liste de courses : sacs de tous tes personnages, sans la banque
ns:SetConfort("listCount", "bagsAlts")
local oldCounts = ns.ItemCounts
ns.ItemCounts = function() return { { who = "Autre", bags = 3, bank = 50 }, { who = ns.charKey, bags = 1, bank = 9 } } end
local _, others = ns:OwnedEverywhere(2589)
check("sans la banque : 3 sur l'autre personnage", others == 3, others)
ns:SetConfort("listCount", "all")
_, others = ns:OwnedEverywhere(2589)
check("tout : 53 sur l'autre personnage", others == 53, others)
ns.ItemCounts = oldCounts

-- Prix JcJ : lus chez le vendeur, montrés dans l'infobulle
local pvpId
for id in pairs(ns.ITEMS_NAME or {}) do local d = ns.DBItem(id); if d and (d.src or ""):sub(1, 1) == "p" then pvpId = id; break end end
check("une pièce JcJ existe", pvpId ~= nil)
GetMerchantNumItems = function() return 1 end
GetMerchantItemLink = function() return "|cff0070dd|Hitem:" .. pvpId .. "::::::::60|h[x]|h|r" end
GetMerchantItemCostInfo = function() return 2 end
GetMerchantItemCostItem = function(_, j) if j == 1 then return nil, 7200, "|Hcurrency:1901|h[Honneur]|h", "Points d'honneur" end return nil, 20, "|Hitem:20558|h[Marque]|h", "Marque d'honneur" end
FireEvent("MERCHANT_SHOW")
check("prix JcJ : lu chez le vendeur", ns.db.pvpCosts[pvpId] == "7200 Points d'honneur + 20 Marque d'honneur", ns.db.pvpCosts[pvpId])

-- Ensembles : pièces choisies à la main, où elles sont, comparaison dans l'infobulle
ns.db.gearSets = ns.db.gearSets or {}; ns.db.gearSets[ns.charKey] = ns.db.gearSets[ns.charKey] or {}
ns.db.gearSets[ns.charKey].test = { s = {}, name = "Test" }
check("pièce absente : introuvable", ns:GearSetPieceWhere("item:19019") == nil)
check("comparaison : aucun ensemble au départ", ns:CompareSetKey() == nil)
ns:SetCompareSet("test")
check("comparaison : ensemble choisi", ns:CompareSetKey() == "test")
ns:SetCompareSet(nil)

-- Enchantement visé
ns:SetEnchantWish(5, 1891)
check("enchantement visé : gardé pour l'emplacement", ns:EnchantWish(5) == 1891)
ns:SetEnchantWish(5, nil)
check("enchantement visé : retiré", ns:EnchantWish(5) == nil)

print(fails == 0 and "TOUT OK" or (fails .. " ÉCHEC(S)"))
os.exit(fails == 0 and 0 or 1)
