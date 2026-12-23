-- Classement de tous les joueurs de l'addon (23/12/2026) : records de donjon et rang JcJ, passés de joueur en joueur par le
-- groupe et la guilde (ClassementJoueurs.lua). Allumé au départ ; coupé : rien n'est envoyé, reçu ni gardé.
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
CLOCK = 1000
function GetTime() return CLOCK end
local fails = 0
local function check(label, ok, why) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why ~= nil) and (" · " .. tostring(why)) or "")); if not ok then fails = fails + 1 end end
local function clean(t) return (tostring(t or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN")
local SENT, RES = {}, 0
C_ChatInfo.SendAddonMessage = function(p, t, ch) if p == "WFOW" then if RES == 0 then SENT[#SENT + 1] = { t = t, ch = ch } end return RES end return 0 end
RunTimers()
local INGROUP = false
IsInGroup = function(c) return INGROUP and c == nil end
IsInRaid = function() return false end
ns.InstanceName = function(z) return ({ [1584] = "Profondeurs de Rochenoire", [209] = "Château d'Ombrecroc" })[z] or ("Donjon " .. z) end
local c = ns.ConfortChar()
c.runBest = { [1584] = 2400, [209] = 900 }
ns._MyPvP = function() return "1500.4" end
local now = time()
local function D(name, class, runs, t) return "1~D~" .. name .. "^" .. class .. "^" .. (t or now) .. "^" .. runs end
local function V(name, class, pvp, share, t) return "1~V~" .. name .. "^" .. class .. "^" .. (t or now) .. "^" .. pvp .. "^" .. (share or "") end
local function get(name) return type(ns.db.world) == "table" and ns.db.world[name] or nil end

-- 1) Coupé : rien ne part, rien n'est gardé
check("allumé au départ, même chez qui avait déjà l'addon", ns:Confort("worldRank") == true)
ns:SetConfort("worldRank", false); RunTimers(); SENT = {}
INGROUP = true
FireEvent("GROUP_JOINED"); RunTimers(); ns._WorldTick(); ns._WorldGroup(); RunTimers()
FireEvent("CHAT_MSG_ADDON", "WFOW", D("Vif-Autre", "ROGUE", "1584.1500.e"), "PARTY", "Vif-Autre")
check("coupé : rien d'envoyé, rien de gardé", #SENT == 0 and ns.db.world == nil, #SENT)

-- 2) Allumé : ta fiche part au groupe
INGROUP = false
ns:SetConfort("worldRank", true); RunTimers()
INGROUP = true; SENT = {}
CLOCK = CLOCK + 1000; ns._WorldGroup(); RunTimers()
local me = ns.GuildMe()
local v, d
for _, m in ipairs(SENT) do if m.ch == "PARTY" and m.t:find("1~V~" .. me .. "^HUNTER^", 1, true) then v = m.t elseif m.ch == "PARTY" and m.t:find("1~D~" .. me .. "^HUNTER^", 1, true) then d = m.t end end
check("ton rang JcJ part au groupe", v and v:find("^1500.4^", 1, true) ~= nil, v)
check("tes records aussi", d and d:find("^1584.2400.e,209.900.e", 1, true) ~= nil, d)
SENT = {}; CLOCK = CLOCK + 60; ns._WorldGroup(); RunTimers()
check("pas deux fois de suite", #SENT == 0, #SENT)

-- 3) Ce qu'on reçoit, d'un joueur ou retransmis par un autre
local function recv(t, from, ch) return ns.WorldMessage(t, from, ch or "PARTY") end
recv(D("Vif-Autre", "ROGUE", "1584.1500.e,209.1000.e"), "Vif-Autre")
recv(D("Lointain-Autre", "MAGE", "1584.1800.e"), "Vif-Autre")
check("records gardés, retransmis compris", get("Vif-Autre").runs["1584.e"] == 1500 and get("Lointain-Autre").runs["1584.e"] == 1800)
recv(D("Vif-Autre", "ROGUE", "1584.1700.e", now - 500), "Autre-Autre")
check("un temps plus lent ne remplace pas le record", get("Vif-Autre").runs["1584.e"] == 1500)
recv(V("Vif-Autre", "ROGUE", "9000.10"), "Vif-Autre"); recv(V("Vif-Autre", "ROGUE", "100.1", nil, now - 900), "Autre-Autre")
check("JcJ : le plus récent gagne", get("Vif-Autre").pvp == "9000.10", get("Vif-Autre").pvp)
for _, x in ipairs({ { "temps impossible", D("Triche-Autre", "MAGE", "1584.60.e") }, { "donjon inconnu", D("Triche-Autre", "MAGE", "424242.900.e") },
  { "rang impossible", V("Triche-Autre", "MAGE", "10.15") }, { "date future", D("Triche-Autre", "MAGE", "1584.1500.e", now + 90000) },
  { "trop vieux", D("Triche-Autre", "MAGE", "1584.1500.e", now - 40 * 86400) }, { "texte faux", "1~D~~~" }, { "autre version", "2~D~Triche-Autre^MAGE^1^1" } }) do
  recv(x[2], "Triche-Autre")
  check("refusé : " .. x[1], get("Triche-Autre") == nil)
end
recv(D(me, "MAGE", "1584.200.e"), "Triche-Autre")
check("personne ne change ta fiche", ns.WorldPlayers()[me].class == "HUNTER" and (get(me).runs or {})["1584.e"] == 2400)

-- 4) On retransmet les meilleurs à d'autres
SENT = {}; CLOCK = CLOCK + 1000; ns._WorldGroup(); RunTimers()
local all = ""
for _, m in ipairs(SENT) do all = all .. m.t .. "\n"; if #m.t > 255 then check("message trop long", false, #m.t) end end
check("les meilleurs connus sont retransmis", all:find("1~D~Lointain-Autre^MAGE^", 1, true) ~= nil and all:find("1~V~Vif-Autre^ROGUE^", 1, true) ~= nil, all)
check("aucun message perdu en route (peu de messages)", #SENT <= 14, #SENT)
-- 5) Guilde : un message à la fois, et rien de ce qui vient d'y passer
INGROUP = false; SENT = {}
for _ = 1, 12 do CLOCK = CLOCK + 300; ns._WorldTick(); RunTimers() end
local count, chOk = {}, true
for _, m in ipairs(SENT) do count[m.t] = (count[m.t] or 0) + 1; if m.ch ~= "GUILD" then chOk = false end end
local twice = 0; for _, n in pairs(count) do if n > 3 then twice = twice + 1 end end
check("guilde : retransmis au compte-gouttes", #SENT > 0 and #SENT <= 16 and chOk and twice == 0, #SENT)
-- 6) Chat des addons fermé (boss, champ de bataille) : on attend
INGROUP = true; SENT = {}; RES = 11; CLOCK = CLOCK + 1000; ns._WorldGroup()
for _ = 1, 3 do local l = TIMERS; TIMERS = {}; for _, t in ipairs(l) do t.fn() end end
RES = 0; RunTimers()
check("chat fermé : envoyé ensuite", #SENT >= 4, #SENT)

-- 7) Les classements
ns.db.rankAll = true; ns:UpdateMyRecord()
local R = ns:DungeonRanking("entry", true)
local brd; for _, x in ipairs(R) do if x.zid == 1584 then brd = x end end
local t = {}; for _, x in ipairs(brd.list) do t[#t + 1] = x.name:match("^[^%-]+") .. "=" .. x.s end
check("vitesse : tous les joueurs", table.concat(t, " ") == "Vif=1500 Lointain=1800 Drakotan=2400", table.concat(t, " "))
check("vitesse de la guilde : sans eux", #ns:DungeonRanking("entry")[1].list == 1)
local P = ns:GuildPvP(true)
check("JcJ : tous les joueurs", P[1].name == "Vif-Autre" and P[1].world and P[2].me, P[1] and P[1].name)
ns:ShowHub("g:speed"); RunTimers()
local hub = WFOHubFrame
local got
for _, r in ipairs(hub.rows) do if r._shown and clean(r.name._text) == "Profondeurs de Rochenoire" then got = clean(r.sub._text) .. " | " .. clean(r.right2._text) end end
check("page : podium et ta place", got and got:find("1. Vif 25:00", 1, true) and got:find("3e / 3", 1, true) ~= nil, got)
ns:ShowHub("g:pvp"); RunTimers()
check("page JcJ affichée", hub.gpvp and hub.gpvp._shown and hub.gpvp.list.data[1].name == "Vif-Autre")
-- (hors de la guilde : pas de fiche à ouvrir)
local before = hub.gMember; hub.gpvp.list.rows[1]._scripts.OnClick(hub.gpvp.list.rows[1])
check("un joueur hors guilde n'ouvre pas de fiche", hub.gMember == before)
-- Sans guilde : la page montre tous les joueurs
local realKey = ns.GuildKey
ns.GuildKey = function() return nil end
check("sans guilde : tous les joueurs", ns.RankAll() and ns._ViewOk("g:speed") and ns._ViewOk("g:pvp") and not ns._ViewOk("g:members"))
ns:ShowHub("g:speed"); RunTimers()
check("sans guilde : la page s'ouvre", clean(hub.pageTitle._text):find("Vitesse des donjons", 1, true) ~= nil, hub.pageTitle._text)
ns.GuildKey = realKey

-- 8) Retrait : par le joueur lui-même seulement, puis le tien en coupant
recv("1~U~Vif-Autre^" .. now, "Triche-Autre"); check("un autre ne peut pas te retirer", get("Vif-Autre") ~= nil)
recv("1~U~Vif-Autre^" .. now, "Vif-Autre"); check("retrait accepté du joueur", get("Vif-Autre") == nil)
SENT = {}; ns:SetConfort("worldRank", false); RunTimers()
local bye = 0; for _, m in ipairs(SENT) do if m.t:find("1~U~" .. me .. "^", 1, true) then bye = bye + 1 else bye = -99 end end
check("coupé : ta fiche retirée au groupe et à la guilde, plus rien ici", bye == 2 and ns.db.world == nil, bye)
ns.db.rankAll = true; ns:ShowHub("g:speed"); RunTimers()
check("coupé : la page le dit", tostring(hub.free._text):find("Participer", 1, true) ~= nil or tostring(hub.empty and hub.empty._text):find("Participer", 1, true) ~= nil, hub.free._text)
-- Un partage coupé le reste : réglages d'un autre joueur recopiés, réglages de départ, reconnexion
ns.ApplySettings(ns.ParseSettings("FORGEVER2;c.quickLoot=b1;c.worldRank=b1")); RunTimers()
check("coupé : les réglages d'un autre ne le rallument pas", ns:Confort("worldRank") == false and not tostring(ns.SettingsText()):find("worldRank", 1, true))
check("coupé : ni « Réglages de départ »", ns.ConfortDefault(ns.ConfortRow("worldRank")) == false)
ns:InitDB(); check("coupé : ni une reconnexion", ns:Confort("worldRank") == false)
print(fails == 0 and "OK" or "")
if fails > 0 then error(fails .. " échec(s)") end
