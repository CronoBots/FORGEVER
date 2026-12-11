-- Boss vaincus partagés dans le groupe (demandé le 11/12/2026) : arrivé en route, interface rechargée ou mort pendant un
-- boss, la fenêtre du donjon coche ce que les autres membres ont vu tomber. Messages d'addons du groupe, peu nombreux ;
-- jamais un boss d'une autre copie du donjon, jamais un faux record.
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Test", surname = "Essai" }
local T, T0 = 0, 1000000
time = function(t) return t and os.time(t) or T0 + math.floor(T) end
local realDate = date or os.date
date = function(f, t) return (realDate)(f, t or time()) end
GetTime = function() return T end
GetMoney = function() return 5000 end
INSIDE, ZONE, INAME, SUB, RAID, LOCK, SENT2 = false, "Maleterres de l'est", "", "", false, false, {}
IsInInstance = function() return INSIDE, INSIDE and "party" or "none" end
GetRealZoneText = function() return ZONE end
GetInstanceInfo = function() return INAME, "party", 1 end
GetSubZoneText = function() return SUB end
InCombatLockdown = function() return false end
UnitGUID = function(u) return u == "player" and "Player-1-000000AA" or nil end -- (en donjon, le jeu cache les numéros des créatures)
GROUP = {}
IsInGroup = function(cat) return next(GROUP) ~= nil and cat == nil end
IsInRaid = function() return RAID end
UnitExists = function(u) return GROUP[u] ~= nil end
UnitIsVisible = function(u) return GROUP[u] ~= nil and GROUP[u].near == true end
local me = UnitName
UnitName = function(u) if u and GROUP[u] then return GROUP[u][1], GROUP[u][2] end return me(u) end
-- Temps : les minuteries d'un intervalle, dans l'ordre
TIMERS = {}
C_Timer.After = function(d, fn) TIMERS[#TIMERS + 1] = { t = T + d, n = #TIMERS, fn = fn } end
local function run(sec)
  local stop = T + sec
  while true do
    local b
    for i, x in ipairs(TIMERS) do if x.t <= stop and (not b or x.t < TIMERS[b].t) then b = i end end
    if not b then break end
    local x = table.remove(TIMERS, b)
    T = math.max(T, x.t); x.fn()
  end
  T = stop
end
C_ChatInfo.SendAddonMessage = function(prefix, msg, chan)
  if prefix ~= "WFOD" then return 0 end
  if LOCK then return 11 end
  assert(#msg <= 255, "message trop long " .. #msg)
  SENT2[#SENT2 + 1] = { msg, chan }
  return 0
end
ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); run(30)
local fails = 0
local function check(label, ok, why) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why ~= nil) and (" · " .. tostring(why)) or "")); if not ok then fails = fails + 1 end end
local clean = function(s) return (tostring(s or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", "")) end
local notices = {}
ns.Notice = function(t) notices[#notices + 1] = t end
local st = ns._DungeonState
local function enter(sub) INSIDE, ZONE, INAME, SUB = true, "Stratholme", "Stratholme", sub or "Place du Roi"; ns:UpdateDungeonWindow() end
local function leave() INSIDE, ZONE, INAME, SUB = false, "Maleterres de l'est", "", ""; ns:UpdateDungeonWindow() end
local function from(who, text, prefix) FireEvent("CHAT_MSG_ADDON", prefix or "WFOD", text, "PARTY", who) end
local function kinds() local t = {}; for _, m in ipairs(SENT2) do t[#t + 1] = m[1]:match("^1~(%a)") end return table.concat(t) end
local function said() return SENT2[#SENT2] and SENT2[#SENT2][1]:match("^1~K~%d+~2017~(.*)$") end
local function dead() local n = 0; for _ in pairs(st.killed) do n = n + 1 end return n end
local function stateOf(npc) for _, h in ipairs(WFODungeonFrame.heads) do if h:IsShown() and h.npc == npc then return clean(h.state) end end end
local function reset() leave(); run(60); SENT2, notices = {}, {}; ns.db.confortChar[ns.charKey] = nil end

-- 1) Seul : rien n'est envoyé
enter(); run(20)
ns._DungeonKilledByName(ns.NpcName(10808)); run(20)
check("seul : aucun message", #SENT2 == 0, kinds())
reset()

-- 2) Arrivé en route : la question, puis la réponse d'un membre
GROUP = { party1 = { "Tani", "Côt", near = true }, party2 = { "Que", "Lin" } }
enter(); run(10)
check("en entrant : une seule question, au groupe", kinds() == "Q" and SENT2[1][2] == "PARTY" and SENT2[1][1]:match("^1~Q~%d+~2017$"), kinds())
from("Tani Côt-Hurlesang", "1~K~111111~2017~10516:900.10808:300.99999:5")
check("boss déjà tombés : cochés, inconnu ignoré", st.killed[10516] and st.killed[10808] and dead() == 2, dead())
check("comptés dans la fenêtre", clean(WFODungeonFrame.count._text):find("^Boss 2 / ") ~= nil, clean(WFODungeonFrame.count._text))
check("infobulle : avant ton arrivée", stateOf(10808) == "Vaincu avant ton arrivée", stateOf(10808))
check("ton temps ne vaudra pas un record", ns._Run().partial and next(ns._Run().killed) == nil)
run(60)
check("rien à redire au groupe", kinds() == "Q", kinds())

-- 3) Un boss tombe pendant que je suis là, hors de ma vue : compté à son heure
run(400); local before = math.floor(T) - (ns._Run().start - T0)
from("Tani Côt-Hurlesang", "1~K~111111~2017~11032:60")
check("tombé il y a une minute : compté à son heure", ns._Run().killed[11032] == before - 60, tostring(ns._Run().killed[11032]) .. " / " .. before)
check("son infobulle donne l'heure", stateOf(11032) == "Vaincu · " .. string.format("%d:%02d", math.floor((before - 60) / 60), (before - 60) % 60), stateOf(11032))
-- Rechargée : tout reste coché, même sans réponse
ns.RunLeave(true); st.killed, st.zone, st.parent = {}, nil, nil
ns:UpdateDungeonWindow()
check("interface rechargée : toujours cochés", st.killed[10516] and st.killed[10808] and st.killed[11032] and stateOf(10808) == "Vaincu avant ton arrivée")
reset()

-- 4) Je réponds : un message, toutes mes heures ; je me tais si un autre a déjà répondu
enter(); run(100)
ns._DungeonKilledByName(ns.NpcName(10516)); run(200)
ns._DungeonKilledByName(ns.NpcName(10808)); run(50)
check("chaque boss vaincu : dit une fois au groupe", kinds() == "QKK" and said():match("^10808:%d$"), kinds() .. " " .. tostring(said()))
SENT2 = {}
from("Que Lin-Hurlesang", "1~Q~222222~2017"); run(20)
check("un membre arrive : mes deux boss et leur heure", kinds() == "K" and said():match("^10516:25%d%.10808:5%d$"), tostring(said()))
SENT2 = {}; run(30)
from("Que Lin-Hurlesang", "1~Q~222222~2017")
from("Tani Côt-Hurlesang", "1~K~111111~2017~10516:250.10808:50"); run(20)
check("quelqu'un a déjà répondu : silence", #SENT2 == 0, kinds())
from("Que Lin-Hurlesang", "1~Q~222222~2017"); from("Que Lin-Hurlesang", "1~Q~222222~2017"); from("Que Lin-Hurlesang", "1~Q~222222~2017"); run(20)
check("question répétée : une seule réponse", #SENT2 == 1, kinds())
-- Même heures des deux côtés : ce que j'envoie, relu par un autre, redonne les mêmes
local mine, t1, t2 = said(), ns._Run().at[10516], ns._Run().at[10808]
local sentAt = time()
local a1, a2 = mine:match("^10516:(%d+)%.10808:(%d+)$")
check("les heures se relisent à l'identique", math.abs(sentAt - a1 - t1) <= 20 and t2 - t1 == a1 - a2, mine)
reset()

-- 5) Le jeu suspend les messages pendant un boss : envoyé après
enter(); run(10); SENT2 = {}; LOCK = true
ns._DungeonKilledByName(ns.NpcName(10516)); run(60)
check("messages suspendus : rien ne part", #SENT2 == 0)
LOCK = false; run(15)
check("puis le message part, avec le bon délai", kinds() == "K" and tonumber(said():match("^10516:(%d+)$")) >= 60, tostring(said()))
reset()

-- 6) Une autre copie du donjon : le membre n'est pas en vue, sa liste attend
enter(); run(10)
from("Que Lin-Hurlesang", "1~K~222222~2017~10516:100"); run(30)
check("membre hors de vue : rien n'est coché", dead() == 0)
GROUP.party2.near = true; run(10)
check("il te rejoint : ses boss se cochent", st.killed[10516] and dead() == 1)
GROUP.party2.near = nil
from("Que Lin-Hurlesang", "1~K~222222~2017~10808:100"); GROUP.party2 = nil; run(30)
check("parti du groupe : sa liste ne sert plus", not st.killed[10808])
GROUP.party2 = { "Que", "Lin" }
local secret = issecretvalue
issecretvalue = function(v) return v == "caché" end
UnitIsVisible = function() return "caché" end
from("Tani Côt-Hurlesang", "1~K~111111~2017~10808:100")
check("réponse cachée par le jeu : prudence", not st.killed[10808])
FireEvent("CHAT_MSG_ADDON", "caché", "caché", "PARTY", "caché")
issecretvalue = secret
UnitIsVisible = function(u) return GROUP[u] ~= nil and GROUP[u].near == true end
reset()

-- 7) Messages à ignorer : autre donjon, autre version, mes propres messages, autre addon, texte abîmé ; dehors
enter(); run(10)
local id = SENT2[1][1]:match("^1~Q~(%d+)")
from("Tani Côt-Hurlesang", "1~K~111111~2057~10516:100"); from("Tani Côt-Hurlesang", "2~K~111111~2017~10516:100")
from("Test Essai-Hurlesang", "1~K~" .. id .. "~2017~10516:100"); from("Tani Côt-Hurlesang", "1~K~111111~2017~10516:100", "AUTRE")
from("Tani Côt-Hurlesang", "1~K~111111~2017~"); from("Tani Côt-Hurlesang", "1~K~111111~2017~10516:999999999"); from("Tani Côt-Hurlesang", "n'importe quoi")
check("messages ignorés", dead() == 0, dead())
leave()
from("Tani Côt-Hurlesang", "1~K~111111~2017~10516:100"); check("dehors : rien", dead() == 0)
reset()

-- 8) Heure inconnue : coché, sans record ni heure inventée ; le chronomètre continue
enter(); run(300)
from("Tani Côt-Hurlesang", "1~K~111111~2017~10516:")
check("heure inconnue : coché, pas de record", st.killed[10516] and ns._Run().partial and ns._Run().before[10516] == 0 and stateOf(10516) == "Vaincu avant ton arrivée", stateOf(10516))
SENT2 = {}; from("Que Lin-Hurlesang", "1~Q~222222~2017"); run(20)
check("redit sans heure", said() == "10516:", tostring(said()))
reset()

-- 9) Le dernier boss tombe sans moi (mort, revenu ensuite) : le temps s'arrête à son heure ; avant mon arrivée, il continue
enter(); run(600)
INSIDE = false; UnitIsGhost = function() return true end; ns:UpdateDungeonWindow(); run(120)
UnitIsGhost = function() return false end; SENT2 = {}; enter(); run(10)
check("retour après la mort : la question est reposée", kinds() == "Q", kinds())
from("Tani Côt-Hurlesang", "1~K~111111~2017~10812:100")
check("dernier boss tombé pendant ce temps : terminé à son heure", ns._Run().done and math.abs(ns._Run().done - 630) <= 2 and #notices == 1, ns._Run().done)
reset()
enter(); run(10)
from("Tani Côt-Hurlesang", "1~K~111111~2017~10812:100")
check("dernier boss tombé avant ton arrivée : pas de « terminé »", not ns._Run().done and #notices == 0 and not (select(3, ns._Run()) or {})[9020171])
reset()

-- 10) Boss de l'autre partie tombé sans moi : coché de son côté, la fenêtre et la course ne bougent pas
enter(); run(100)
from("Tani Côt-Hurlesang", "1~K~111111~2017~11121:30")
check("autre partie : cochée, la course reste", st.killed[11121] and ns._Run().zid == 9020171 and not ns._Run().partial and not ns._Run().killed[11121])
SUB = "Le Défi"; FireEvent("ZONE_CHANGED")
check("en y arrivant : déjà coché", clean(WFODungeonFrame.count._text):find("^Boss 1 / ") ~= nil and stateOf(11121) == "Vaincu avant ton arrivée", tostring(stateOf(11121)))
reset()

-- 11) Groupe rejoint à l'intérieur, raid, beaucoup de boss
GROUP = {}; enter(); run(20); check("entré seul", #SENT2 == 0)
GROUP = { raid1 = { "Tani", "Côt", near = true } }; RAID = true
FireEvent("GROUP_JOINED"); run(10)
check("groupe rejoint à l'intérieur : la question, au raid", kinds() == "Q" and SENT2[1][2] == "RAID")
SENT2 = {}
for i = 1, 30 do st.killed[200000 + i] = true end
from("Tani Côt-Hurlesang", "1~Q~111111~2017"); run(40)
local n = 0
for _, m in ipairs(SENT2) do for _ in m[1]:gmatch("(%d+):") do n = n + 1 end end
check("trente boss : plusieurs messages courts, rien d'oublié", #SENT2 == 3 and n == 30, #SENT2 .. " " .. n)
reset(); RAID = false

local log = 0
for m in pairs(ns.db.errLog or {}) do log = log + 1; print("JOURNAL", m) end
check("aucune erreur notée", log == 0)
if fails > 0 then print("ÉCHEC " .. fails .. " vérification(s)") os.exit(1) else print("OK boss partagés dans le groupe") end
