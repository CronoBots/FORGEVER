-- Rang moyen des deux camps, dit au raid au début d'un champ de bataille (23/12/2026)
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Test" }
WFO_DB = { optsV = 10, usageMode = "all" }
NOW = 1000
function GetTime() return NOW end
local EPOCH = 1700000000
time = function() return EPOCH + math.floor(NOW) end
local INST = { "Bassin d'Arathi", "pvp", 0, "", 15, 0, false, 529 }
function GetInstanceInfo() return table.unpack(INST) end
local fails = 0
local function check(l, ok, v) print((ok and "OK     " or "ÉCHEC  ") .. l .. (v ~= nil and ("  · " .. tostring(v)) or "")); if not ok then fails = fails + 1 end end
local SC, DUR, LOCK, SAID = {}, 0, false, {}
function GetNumBattlefieldScores() return #SC end
C_PvP = C_PvP or {}
C_PvP.GetScoreInfo = function(i) return SC[i] end
C_PvP.GetActiveMatchDuration = function() return DUR end
C_ChatInfo = C_ChatInfo or {}
C_ChatInfo.InChatMessagingLockdown = function() return LOCK end
C_ChatInfo.SendChatMessage = function(m, ch) SAID[#SAID + 1] = { m, ch } end
LE_PARTY_CATEGORY_INSTANCE = 2
IsInGroup, IsInRaid = function() return true end, function() return true end
local ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
local function teams(h, a, hr, ar)
  SC = {}
  for i = 1, h do SC[#SC + 1] = { name = "H" .. i, faction = 0, honorLevel = hr } end
  for i = 1, a do SC[#SC + 1] = { name = "A" .. i, faction = 1, honorLevel = ar } end
end
local function run(s) for _ = 1, s * 2 do NOW = NOW + 0.5; ns._BGHelper.draw() end end
local function newGame() INST[2] = "none"; ns._BGHelper.draw(); NOW = NOW + 600; INST[2] = "pvp"; SAID, LOCK, DUR = {}, false, 0 end
check("réglage coupé d'office, sous l'aide pendant la partie", ns.ConfortRow("bgRankSay").def == false and ns.ConfortRow("bgRankSay").parent == "bgHelper")
ns:SetConfort("bgHelper", true); teams(15, 15, 7, 5); run(30)
check("coupé : aucun message", #SAID == 0)
ns:SetConfort("bgRankSay", true); newGame()
teams(15, 0, 7, 5); run(40); check("un seul camp connu : on attend", #SAID == 0)
teams(15, 14, 7, 5); run(8)
check("les deux connus : un message au groupe de la partie", #SAID == 1 and SAID[1][1] == "Rang moyen : Horde 7.0 · Alliance 5.0" and SAID[1][2] == "INSTANCE_CHAT", SAID[1] and SAID[1][1])
run(60); check("une seule fois par partie", #SAID == 1, #SAID)
newGame(); teams(5, 4, 8, 6); run(5); check("équipes incomplètes : on laisse le temps aux autres d'arriver", #SAID == 0)
run(8); check("… puis il part quand même, sans trop attendre (le jeu ferme vite le chat)", #SAID == 1, #SAID)
newGame(); teams(15, 15, 7, 5); LOCK = true; run(10); LOCK = false; run(10)
check("chat fermé par le jeu : rien n'est tenté", #SAID == 0 and ns.db.bgRankSay.why == "locked", ns.db.bgRankSay.why)
check("… et la sauvegarde dit où en était la partie", ns.isNum(ns.db.bgRankSay.since) and ns.db.bgRankSay.h == 15 and ns.db.bgRankSay.a == 15, ns.db.bgRankSay.since)
do
  local old = InCombatLockdown
  newGame(); teams(15, 15, 7, 5); InCombatLockdown = function() return true end; run(10)
  check("en combat : le message attend", #SAID == 0, #SAID)
  InCombatLockdown = old; run(3)
  check("… et part dès la fin du combat", #SAID == 1, #SAID)
end
newGame(); teams(15, 15, 7, 5); DUR = 400; run(10); check("arrivé en cours de partie : rien", #SAID == 0 and ns.db.bgRankSay.why == "late")
newGame(); teams(0, 0); run(2); FireEvent("CHAT_MSG_INSTANCE_CHAT", "Average rank: Horde 7.0 · Alliance 5.0"); teams(15, 15, 7, 5); run(10)
check("un autre joueur l'a déjà dit : on ne répète pas", #SAID == 0 and ns.db.bgRankSay.why == "heard", ns.db.bgRankSay.why)
newGame(); INST[2] = "none"; run(10); check("hors champ de bataille : rien", #SAID == 0)
INST[2] = "pvp"; LE_PARTY_CATEGORY_INSTANCE = nil; newGame(); run(10); check("raid ordinaire : canal raid", SAID[1] and SAID[1][2] == "RAID")
if fails > 0 then print("LUA ERROR " .. fails .. " échec(s)") end
