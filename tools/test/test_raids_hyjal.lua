-- Raids ouverts le 10/12/2026 (Sommet d'Hyjal, Les profondeurs des Saisons) et hôtels des ventes neutres (11/12/2026) :
--  * les deux raids ont leurs boss, leur butin et leur taille ; ils ne sont plus « à venir » ;
--  * le client n'a pas de nom de zone pour eux : reconnus à leur numéro de carte, boss vaincus à leur numéro de combat ;
--  * pièces de palier 1 : contre un jeton ; bonus à 2 et 4 pièces, 6 pièces à réunir parmi 10 ;
--  * Gadgetzan, Baie-du-Butin, Long-Guet : commission de 15 %, prix gardés à part, jamais envoyés à la guilde.
dofile("tools/test/wowmock.lua")
local T = os.time({ year = 2026, month = 12, day = 11, hour = 12 })
time = function(t) return t and os.time(t) or T end
date = function(f, t) return os.date(f, t or T) end
GetServerTime = function() return T end
PLAYER = { class = "PRIEST", level = 60, faction = "Horde", name = "Test" }
ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers(); RunTimers()
local fails = 0
local function check(label, ok, extra)
  print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and extra ~= nil) and (" : " .. tostring(extra)) or "")); if not ok then fails = fails + 1 end
end
local clean = function(s) return (tostring(s or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
local HYJAL, SAISONS = 16597, 16871

---------------------------------------------------------------------------
-- 1) Les deux raids dans la liste
---------------------------------------------------------------------------
local by = {}
for _, x in ipairs(ns:InstanceList()) do by[x.zid] = x end
check("Sommet d'Hyjal : raid ouvert, 20 joueurs", by[HYJAL] and by[HYJAL].open and by[HYJAL].raid and by[HYJAL].size == 20 and by[HYJAL].name == "Sommet d'Hyjal")
check("Les profondeurs des Saisons : raid ouvert, 10 joueurs", by[SAISONS] and by[SAISONS].open and by[SAISONS].raid and by[SAISONS].size == 10
  and by[SAISONS].name == "Les profondeurs des Saisons")
check("Cœur du Magma : toujours fermé", by[2717] and not by[2717].open)
check("plus de raid annoncé sans butin", ns.ANNOUNCED_RAIDS == nil)
check("pas encore ouverts la veille", ns:InstanceOpen(HYJAL, "2026-12-08") == false and ns:InstanceOpen(SAISONS, "2026-12-08") == false)
local function bosses(zid)
  local out = {}
  local mobs
  for _, g in ipairs(ns:InstanceContent(zid)) do
    if g.kind == "boss" and g.npc == -1 then out.unknown = g; if mobs then out.late = true end -- (boss pas encore connu)
    elseif g.kind == "boss" and g.npc == 0 then mobs = g -- (butin des monstres du raid, après les boss)
    elseif g.kind == "boss" then out[#out + 1] = g; if mobs then out.late = true end end
  end
  out.mobs = mobs
  return out
end
local h, s = bosses(HYJAL), bosses(SAISONS)
check("Sommet d'Hyjal : 13 boss, dans l'ordre du raid", #h == 13 and h[1].npc == 249790 and h[13].npc == 250079, #h)
-- Les quatre derniers boss (ouverts le 15/12/2026, butin rangé le 20/12/2026) et Umbrinoth, boss caché ; deux objets
-- restent sans boss connu
local ord = {}
for i, b in ipairs(s) do ord[i] = b.npc end
-- (dans l'ordre des combats du jeu, numéros de BigWigs_Forever)
check("Les profondeurs des Saisons : 9 boss, les quatre derniers et Umbrinoth compris", table.concat(ord, ",") == "259866,259907,259906,259904,259911,259913,259902,259912,259867", table.concat(ord, ","))
check("Les profondeurs des Saisons : « Boss pas encore connu » après les boss, avant les monstres", s.unknown and s.unknown.name == "Boss pas encore connu"
  and #s.unknown.items == 1)
check("butin des monstres des deux raids, après les boss", h.mobs and s.mobs and #h.mobs.items == 6 and #s.mobs.items == 3 and not h.late and not s.late
  and h.mobs.name == "Monstres de l'instance")
local noName, noLoot = 0, 0
for _, l in ipairs({ h, s }) do for _, b in ipairs(l) do if not ns.NpcName(b.npc) then noName = noName + 1 end if #b.items == 0 then noLoot = noLoot + 1 end end end
check("chaque boss a un nom et du butin", noName == 0 and noLoot == 0)
local n = 0
for enc, npc in pairs(ns.ENCOUNTER_BOSS) do n = n + 1; if not ns.NPC_LOOT[npc] then noLoot = noLoot + 1 end end
check("chaque combat numéroté mène à un boss qui a du butin", n > 300 and noLoot == 0, n .. " / " .. noLoot)
ns:ShowHub("home"); WFOHubFrame.instFilter = "soon"; ns:ShowHub("instances")
check("page « À venir » : s'affiche sans les deux raids", (function()
  for _, c in ipairs(WFOHubFrame.instView.cards) do if c._shown and (c.zid == HYJAL or c.zid == SAISONS) then return false end end
  return true
end)())
for _, zid in ipairs({ HYJAL, SAISONS }) do
  for _, tab in ipairs({ "boss", "loot", "quests" }) do
    WFOHubFrame.instSel, WFOHubFrame.instTab, WFOHubFrame.instBoss = zid, tab, false
    local ok, err = pcall(ns.ShowHub, ns, "instances")
    check(ns.InstanceName(zid) .. ", onglet « " .. tab .. " »", ok, err)
  end
end
WFOHubFrame.instSel, WFOHubFrame.instTab = SAISONS, "boss"; ns:ShowHub("instances")
check("sous-titre : 9 boss, tous au butin connu", clean(WFOHubFrame.pageSub._text):find("10 joueurs · 9 boss · 2 quêtes. En vert", 1, true) ~= nil, WFOHubFrame.pageSub._text)
WFOHubFrame.instSel = nil

---------------------------------------------------------------------------
-- 2) Pièces de palier 1 et leurs jetons
---------------------------------------------------------------------------
check("pièce dont le boss est connu", ns:SourceText(ns.DBItem(280450)) == "Raid : The Wild King (Sommet d'Hyjal) · contre un jeton", ns:SourceText(ns.DBItem(280450)))
-- Gants et jambières : boss connus depuis le 20/12/2026 (Ravus et Darlissa, Sonya Darkhallow)
check("gants de palier : chez Ravus et Darlissa", ns:SourceText(ns.DBItem(280451)) == "Raid : Ravus and Darlissa (Les profondeurs des Saisons) · contre un jeton", ns:SourceText(ns.DBItem(280451)))
local tokens, sets, bad = 0, 0, {}
for piece in pairs(ns.TOKEN_ITEMS) do
  tokens = tokens + 1
  local d = ns.DBItem(piece)
  if not (d and d.src ~= "" and d.date == "2026-12-09" and d.set and ns.SETS[d.set]) then bad[#bad + 1] = piece end
end
check("108 pièces de palier, toutes dans un ensemble et datées du raid", tokens == 108 and #bad == 0, table.concat(bad, " "))
for id = 2098, 2115 do
  local set = ns.SETS[id]
  if set and #set.items == 10 and set.n == 6 and #set.b == 2 and set.b[1][1] == 2 and set.b[2][1] == 4 then sets = sets + 1 end
end
check("18 ensembles : 6 pièces à réunir parmi 10, bonus à 2 et à 4 pièces", sets == 18, sets)
check("bonus à 4 pièces compté", ns:SetBonusValue(2098, 4, "MAGE_FIRE") > ns:SetBonusValue(2098, 2, "MAGE_FIRE"))
check("chance de butin d'un boss assez relevé", clean(ns:SourceText(ns.DBItem(278202))):find("%d+ %% de chance") ~= nil, ns:SourceText(ns.DBItem(278202)))
check("boss tué moins de 20 fois : pas de chance affichée", not ns:SourceText(ns.DBItem(18203)):find("chance"))
check("objet passé d'un raid fermé à un raid ouvert", ns.DBItem(18203).src == "d:16597:257638:2" and ns:IsOpen(ns.DBItem(18203)))

---------------------------------------------------------------------------
-- 3) Dans le raid : reconnu à son numéro de carte, boss vaincu à son numéro de combat
---------------------------------------------------------------------------
local INSIDE, MAP = true, 2981
IsInInstance = function() return INSIDE, INSIDE and "raid" or "none" end
GetRealZoneText = function() return "Hyjal Summit" end -- (un nom que la base ne connaît pas)
GetSubZoneText = function() return "" end
GetInstanceInfo = function() return "Hyjal Summit", "raid", 1, "", 20, 0, false, MAP end
check("numéro de carte → Sommet d'Hyjal", ns.InstanceByMap() == HYJAL)
MAP = 3052; check("numéro de carte → Les profondeurs des Saisons", ns.InstanceByMap() == SAISONS)
MAP = 1; check("autre carte : rien", ns.InstanceByMap() == nil)
MAP = 2981
ns:UpdateDungeonWindow()
local st = ns._DungeonState
check("fenêtre du donjon : Sommet d'Hyjal", st.zid == HYJAL, st.zid)
FireEvent("ENCOUNTER_END", 3339, "Vaelorian's Time-Lost Battalion", 1, 20, 1)
check("boss vaincu reconnu à son numéro de combat", st.killed[250081] == true)
FireEvent("ENCOUNTER_END", 3344, "Ancient of Decay", 1, 20, 0)
check("combat perdu : pas vaincu", not st.killed[250076])
INSIDE = false; GetInstanceInfo = function() return "Kalimdor", "none", 0, "", 5, 0, false, 1 end; GetRealZoneText = function() return "Mont Hyjal" end
ns:UpdateDungeonWindow()

---------------------------------------------------------------------------
-- 4) Hôtels des ventes neutres
---------------------------------------------------------------------------
local WHERE = 1454
C_Map.GetBestMapForUnit = function() return WHERE end
C_Map.GetMapInfo = function(id) return id == 99001 and { parentMapID = 1446 } or { parentMapID = 947 } end
AuctionHouseFrame = AuctionHouseFrame or CreateFrame("Frame"); AuctionHouseFrame:Show()
local home = ns:AHData(); home.prices[2589] = { p = 100, n = 5 }; home.t = T
FireEvent("AUCTION_HOUSE_SHOW")
check("Orgrimmar : 5 %, prix de ton camp", not ns.AHNeutral() and ns.AHCutRate() == 0.05 and ns:AHData() == home)
FireEvent("AUCTION_HOUSE_CLOSED")
local shared = 0
local oShare = ns.ShareAHPrices
ns.ShareAHPrices = function() shared = shared + 1 end
for _, map in ipairs({ 1446, 1434, 1452, 99001 }) do
  WHERE = map; FireEvent("AUCTION_HOUSE_SHOW")
  check("carte " .. map .. " : 15 %, prix à part", ns.AHNeutral() and ns.AHCutRate() == 0.15 and ns:AHData() ~= home and ns:AHData(true) == home)
  FireEvent("AUCTION_HOUSE_CLOSED")
  check("fermé : on retrouve les prix de ton camp", not ns.AHNeutral() and ns:AHData() == home and home.prices[2589].p == 100)
end
check("rien d'envoyé à la guilde", shared == 0)
ns.ShareAHPrices = oShare
WHERE = 1446; FireEvent("AUCTION_HOUSE_SHOW")
ns:AHData().prices[2589] = { p = 900, n = 1 }; ns:AHData().t = T
check("prix neutre : pas mélangé", home.prices[2589].p == 100 and ns:AHPrice(2589) == 900, ns:AHPrice(2589))
local net = ns:PriceCompare(2589).net
check("comparaison : 15 % retirés", net and math.abs(net - 900 * 0.85) < 0.01, net)
FireEvent("AUCTION_HOUSE_CLOSED")
net = ns:PriceCompare(2589).net
check("de retour : prix et commission de ton camp", net and math.abs(net - 95) < 0.01, net)

---------------------------------------------------------------------------
-- 5) En anglais
---------------------------------------------------------------------------
WFO_DB = { lang = "en" }
ns = LoadAddon("FORGEVER"); FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
check("anglais : noms des raids", ns.Tr("Les profondeurs des Saisons") == "The Barrow Deeps" and ns.Tr("Sommet d'Hyjal") == "Hyjal Summit")
local e = ns.Tr(ns:SourceText(ns.DBItem(280451)))
check("anglais : gants contre un jeton", e:find("for a token", 1, true) ~= nil and e:find("The Barrow Deeps", 1, true) ~= nil, e)
e = ns.Tr(ns:SourceText(ns.DBItem(280450)))
check("anglais : contre un jeton", e:find("for a token", 1, true) ~= nil and e:find("Hyjal Summit", 1, true) ~= nil, e)

if fails > 0 then print("LUA ERROR " .. fails .. " échec(s)") os.exit(1) else print("RAIDS ET HÔTELS NEUTRES OK") end
