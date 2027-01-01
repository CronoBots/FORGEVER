-- Ton camp, ta race et ta classe (01/01/2027) : sources, donneurs, marchands, capitales de l'autre camp, composants, quêtes de classe
dofile("tools/test/wowmock.lua")
PLAYER = { class = "WARLOCK", level = 60, faction = "Horde", name = "Essai", surname = "Camp" }
WFO_DB = { optsV = 10, usageMode = "all" }
ns = LoadAddon("FORGEVER")
local SIDE = "Horde"
UnitFactionGroup = function() return SIDE end
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
local fails = 0
local function check(l, ok, v) print((ok and "OK     " or "ÉCHEC  ") .. l .. (ok and "" or "  → " .. tostring(v))); if not ok then fails = fails + 1 end end

-- PNJ : Mokvar (Horde), Deliana (Alliance)
check("un PNJ de ton camp te parle et ne se tue pas", ns.NpcTalks(230317) and not ns.NpcKillable(230317))
check("un PNJ de l'autre camp ne te parle pas", not ns.NpcTalks(230319) and ns.NpcKillable(230319))
check("un PNJ sans camp : les deux", ns.NpcTalks(11502) and ns.NpcKillable(11502))
SIDE = nil
check("camp pas encore connu : rien n'est écarté", ns.NpcTalks(230319) and ns.NpcTalks(230317))
SIDE = "Horde"

-- Lieux
check("capitales de l'autre camp", ns.EnemyCity(1453) and not ns.EnemyCity(1454) and not ns.EnemyCity(1434))
local p = ns.BestPlace({ { map = 1453, x = 1, y = 1, who = "230317" }, { map = 1434, x = 2, y = 2, who = "230319" }, { map = 1454, x = 3, y = 3, who = "230317" } })
check("meilleur lieu : ton camp, hors capitale ennemie", p and p.x == 3)
check("meilleur lieu : aucun pour toi", ns.BestPlace({ { map = 1453, x = 1, y = 1, who = "230319" } }) == nil)
check("donjon dans une capitale ennemie", ns.EnemyInstance(717) and not ns.EnemyInstance(2437))
SIDE = "Alliance"; check("… et pour l'Alliance", ns.EnemyInstance(2437) and not ns.EnemyInstance(717)); SIDE = "Horde"

-- Sources des pièces : la fiche ne garde que celle d'un camp, l'autre a la sienne
local nA, nH = 0, 0
for _ in pairs(ns.SRC_CAMP.A) do nA = nA + 1 end
for _ in pairs(ns.SRC_CAMP.H) do nH = nH + 1 end
check("des pièces ont une source par camp", nA > 150 and nH > 50, nA .. "/" .. nH)
local id = next(ns.SRC_CAMP.H)
check("la source suit ton camp", ns.CampSource(id, "x") == ns.SRC_CAMP.H[id])
SIDE = "Alliance"; check("… l'autre camp garde celle de la fiche", ns.CampSource(id, "x") == "x")
SIDE = nil; local s, _, unsure = ns.CampSource(id, "x"); check("camp inconnu : la fiche n'est pas gardée", s == "x" and unsure == true); SIDE = "Horde"
check("la fiche d'une pièce la lit", ns.DBItem(id).src == ns.SRC_CAMP.H[id], ns.DBItem(id).src)

-- Races de Forever
check("Célestins : places 33 et 34 dans les quêtes", ns.RaceBit(95) == 33 and ns.RaceBit(96) == 34 and ns.RaceBit(5) == 5 and ns.RaceBit(nil) == nil)

-- Quêtes de classe
local bad, seen = {}, 0
for class, list in pairs(ns.CLASS_QUESTS) do
  for _, m in ipairs(list) do
    for id in m[4]:gmatch("%d+") do seen = seen + 1; if not ns.ClassQuestInfo(tonumber(id)) then bad[#bad + 1] = class .. id end end
    for _, k in ipairs({ "any", "all", "intro" }) do
      for id in ((m[5] or {})[k] or ""):gmatch("%d+") do if not ("/" .. m[4] .. "/"):find("/" .. id .. "/", 1, true) then bad[#bad + 1] = "fin" .. id end end
    end
  end
end
check("chaque quête de classe a sa fiche, chaque fin est dans sa suite (" .. seen .. ")", #bad == 0 and seen > 450, table.concat(bad, " "))
local function stepOf(class, label) for _, m in ipairs(ns.CLASS_QUESTS[class]) do if m[1]:find(label, 1, true) then return m end end end
local DONE = {}
local function done(id) return DONE[id] == true end
local function st(class, label, race) return ns:ClassMilestone(stepOf(class, label), { race }, done) end
local r = st("PALADIN", "Redemption", 5)
check("paladin mort-vivant : sa Rédemption", r.next and r.next.id == 94427, r.next and r.next.id)
r = st("HUNTER", "Tame Beast", 1); check("chasseur humain : ses bêtes à dompter", r.next and r.next.id == 94792, r.next and r.next.id)
r = st("DRUID", "Cat Form", 34); check("druide célestin de la Horde : la forme de félin", r.next and r.next.id == 98340, r.next and r.next.id)
r = st("DRUID", "Cat Form", 4); check("druide elfe : par Darnassus", r.next and r.next.id == 98393, r.next and r.next.id)
r = st("WARLOCK", "Summon Imp", 5); check("diablotin : la quête de ta race", r.next and r.next.id == 1470 and #r.quests == 1, r.next and r.next.id)
-- Fins : une quête qui ne fait qu'envoyer chez quelqu'un ne termine pas la suite
DONE = { [8417] = true }; r = st("WARRIOR", "Atal'Hakkar", 2)
check("quête d'introduction faite : pas terminé, la suite est proposée", not r.finished and r.next.id == 8423, r.next and r.next.id)
DONE = { [8423] = true }; r = st("WARRIOR", "Atal'Hakkar", 2)
check("commencé sans l'introduction : elle n'est plus proposée", r.next.id == 8424, r.next and r.next.id)
DONE = { [8423] = true, [8424] = true, [8425] = true }; check("la dernière faite : terminé", st("WARRIOR", "Atal'Hakkar", 2).finished == true)
DONE = { [1843] = true }; check("plusieurs récompenses : il en reste", st("WARRIOR", "Warrior's armor", 2).finished == false)
DONE = { [1843] = true, [1845] = true, [1847] = true }; check("… toutes prises : terminé", st("WARRIOR", "Warrior's armor", 2).finished == true)
DONE = { [1799] = true, [4963] = true }; r = st("WARLOCK", "Orb of Orahil", 5)
check("deux choix possibles : l'un des deux suffit pour la suite", r.next and r.next.id == 4961, r.next and r.next.id)
DONE = {}

-- Composants et pierres
PLAYER.level = 20
local rl = ns.ReagentLevel
check("composant : au niveau du premier sort qui s'en sert", rl(6265) == 10 and rl(5565) == 50 and rl(17020) == 56)
check("seuil propre à chaque composant", ns.ReagentLow(5565) == 1 and ns.ReagentLow(17020) == 10 and ns.ReagentLow(424242) == 5)
local COUNT = {}
C_Item.GetItemCount = function(id) return COUNT[id] or 0 end
local poison
for id, row in pairs(ns.CONSUMABLES) do if row:sub(1, 2) == "p|" then poison = id; break end end
COUNT[poison] = 7; check("poisons du voleur comptés", ns.PoisonCount() == 7, ns.PoisonCount())
-- Maître de ta classe seulement
local t = ns.NearestService("classe")
check("le maître de classe le plus proche est un démoniste", t ~= nil and t.map ~= nil)
check("le maître des démons à part", ns.NearestService("classe", "demon") ~= nil and ns.NearestService("classe", "portal") == nil)
print(fails == 0 and "CAMPS OK" or (fails .. " ÉCHEC(S)"))
if fails > 0 then error("échecs") end
