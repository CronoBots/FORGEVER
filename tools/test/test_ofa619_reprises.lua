-- Relecture de OneForAll 6.19.1 (20/12/2026, « Oui » à « Je commence par les données et les reprises de réglages ? ») :
-- pièces manquantes, maîtres de métier, quête 96770, éclats de la Broche des Gardiens, réglages repris (fenêtre des
-- bateaux, prix JcJ, dialogues, remerciement, alertes, jets, partage de quêtes, quêtes répétables, dernière page,
-- ensemble de comparaison, enchantements étoilés), pièces inconnues de la base lues sur le jeu
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
OneForAllDB = {
  dockTimerPos = { "CENTER", "CENTER", -3, 208 },
  pvpCosts = { [272492] = { { 15, 134420 }, { 9000, 2173920 } } },
  qol = { gossipStable = true, thanksBuff = true, thanksText = "/bow" },
  nearbyAlertsEnabled = false,
  runTracker = { rollsHide = 25, rollsOn = true },
  questShare = { popup = false },
}
OneForAllCharDB = {
  repeatDone = { [92067] = true, [12345] = true },
  lastTab = "dungeons",
  gearBase = "Raid",
  gearSets = { { name = "Raid", items = { [1] = "item:16866" } } },
  wishlist = { ["ench:s20015"] = true },
}
C_AddOns = C_AddOns or {}
local oldLoaded = C_AddOns.IsAddOnLoaded
C_AddOns.IsAddOnLoaded = function(n) if n == "OneForAll" then return true end return oldLoaded and oldLoaded(n) end
-- Pièce inconnue de la base (900001) : le jeu la décrit
local instant0, info0 = C_Item.GetItemInfoInstant, C_Item.GetItemInfo
C_Item.GetItemInfoInstant = function(id)
  if id == 900001 then return 900001, "Armor", "Leather", "INVTYPE_CHEST", 0, 4, 2 end
  if id == 900002 then return 900002, "Trade Goods", "Herb", "", 0, 7, 9 end
  return instant0(id)
end
C_Item.GetItemInfo = function(id)
  if id == 900001 then return "Gilet de test", "item:900001", 2, 30, 25 end
  return info0(id)
end
local ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); FireEvent("PLAYER_ENTERING_WORLD"); for _ = 1, 20 do RunTimers() end
local fails = 0
local function check(label, c, why) print((c and "OK     " or "ÉCHEC  ") .. label .. ((not c and why ~= nil) and (" · " .. tostring(why)) or "")); if not c then fails = fails + 1 end end

-- Données
check("pièces de Forever ajoutées (Robe de Doan, Jambières gobelines)", ns.DBItem(7711) and ns.DBItem(7711).src:find("^d:796:6487") and ns.DBItem(1943) ~= nil)
check("pièces d'Umbrinoth de la base du jour", ns.DBItem(278613) ~= nil and ns.DBItem(278946) ~= nil)
local emrys = ns.PROF_TRAINERS[267338]
check("maître « Junior » (OneForAll) : herboristerie, jusqu'à 75", emrys and emrys:find("|Herboristerie|75|", 1, true), emrys)
local kali = ns.PROF_TRAINERS[1473]
check("herboriste de QuestieDB : jusqu'à 300", kali and kali:find("|Herboristerie|300|", 1, true), kali)
local n = 0; for _ in pairs(ns.PROF_TRAINERS) do n = n + 1 end
check("plus de 280 maîtres de métier", n > 280, n)
local zf = false
for _, raw in ipairs(ns.INST_QUESTS and ns.INST_QUESTS[1176] or {}) do if raw:find("^96770|") then zf = true end end
check("quête 96770 (Zul'Farrak, Alliance)", zf)
local keys = ns:DungeonKeys(16871)
check("Profondeurs des Saisons : Broche des Gardiens, 5 éclats", keys[1] and keys[1].item == 277136 and keys[1].pn == 5 and keys[1].ph == 0)

-- Réglages repris
check("place de la fenêtre des bateaux", ns.db.confortPos and ns.db.confortPos.quai and ns.db.confortPos.quai[4] == 208)
check("prix JcJ repris avec l'icône de la monnaie", (ns.db.pvpCosts[272492] or ""):find("9000 |T2173920:0|t", 1, true), ns.db.pvpCosts[272492])
check("dialogue des écuries", ns:Confort("gossipStable") == true)
check("remerciement : /bow", ns:Confort("thanksEmote") == "BOW", ns:Confort("thanksEmote"))
check("bêtes qui enseignent : allumé comme là-bas", ns:Confort("petTeach") == true)
check("livres tout près : coupé là-bas, coupé ici", ns:Confort("bookAlert") == false)
check("jets du groupe allumés", ns:Confort("rollWindow") == true)
check("jets : 25 s → 30 s", ns:Confort("rollDelay") == 30, ns:Confort("rollDelay"))
check("partage des quêtes : coupé là-bas, coupé ici", ns:Confort("questShare") == false)
local rq = ns.ConfortChar().repQuests or {}
check("quête répétable rendue reprise, pas les autres", rq[92067] ~= nil and rq[12345] == nil)
check("dernière page : donjons", ns.db.hubLastPage == "instances", ns.db.hubLastPage)
check("ensemble de comparaison", ns:CompareSetKey() == "n:Raid", ns:CompareSetKey())
check("enchantement étoilé → visé pour la cape", ns:EnchantWish(15) == 1889, ns:EnchantWish(15))

-- Pièce inconnue de la base : lue sur le jeu
local g = ns.GameItemRecord(900001)
check("pièce inconnue : fiche du jeu (torse, cuir, niveau 25)", g and g.loc == "INVTYPE_CHEST" and g.sub == 2 and g.req == 25 and g.game)
check("objet qui ne se porte pas : rien", ns.GameItemRecord(900002) == nil)
check("chasseur : peut porter le cuir", g and ns:CanWear(g))
print(fails == 0 and "TOUT OK" or (fails .. " ÉCHEC(S)"))
os.exit(fails == 0 and 0 or 1)
