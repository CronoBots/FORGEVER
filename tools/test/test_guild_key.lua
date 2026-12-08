-- Code de guilde : tiré par un officier, partagé (membres : canal de la guilde, officiers : canal des officiers),
-- renouvelé quand un membre part, écrit pour le synchroniseur (preuve d'appartenance pour le site).
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
function GetTime() return NOW end
local OFFSET = 0
local realTime = os.time
time = function(...) if select("#", ...) > 0 then return realTime(...) end return realTime() + OFFSET end
function GetCurrentRegion() return 3 end
ERR_GUILD_LEAVE_S = "%s a quitté la guilde."
ERR_GUILD_REMOVE_SS = "%s a été renvoyé de la guilde par %s."
-- Maître de guilde (rang 0) en ligne, en plus de la liste de base
table.insert(GUILD_ROSTER, 1, { "Garrosh-Hurlesang", "Maître", 0, 60, "", "Orgrimmar", "", "", true, 0, "WARRIOR" })
ns = LoadAddon("WowForeverOptimizer")
FireEvent("ADDON_LOADED", "WowForeverOptimizer"); FireEvent("PLAYER_LOGIN")

local fails = 0
local function check(label, ok) print((ok and "OK     " or "ÉCHEC  ") .. label); if not ok then fails = fails + 1 end end
local function from(who, kind, payload, chan) ns:OnGuildMessage("WFOG", "1~" .. kind .. "~" .. payload, chan or "GUILD", who) end
-- Messages envoyés : { genre, contenu, canal }
local function sent(kind)
  local out = {}
  for _, m in ipairs(SENT) do
    local k, body = m[2]:match("^%d+~(%a)~(.*)$")
    if k == kind then out[#out + 1] = { body = body, chan = m[3] } end
  end
  return out
end
local function wait(s) C_Timer.After(s, function() end); RunTimers() end

-- 1) Premier code : l'officier connecté le tire, après avoir laissé aux autres le temps de répondre
SENT, CHAT = {}, {}
RunTimers()
local d = ns:GuildDB()
local k = d.gkey
check("premier code tiré par l'officier", k and k.t and #k.m == 20 and k.m:match("^[a-z0-9]+$") and #k.o == 24)
local Y, Z = sent("Y"), sent("Z")
check("code des membres sur le canal de la guilde", #Y == 1 and Y[1].chan == "GUILD" and Y[1].body == k.t .. "^" .. k.m)
check("code des officiers sur le canal des officiers seulement", #Z == 1 and Z[1].chan == "OFFICER" and Z[1].body == k.t .. "^" .. k.m .. "^" .. k.o)
check("liste de la guilde notée", k.roster and k.roster["Thrallia-Hurlesang"] and k.roster["Garrosh-Hurlesang"])
check("rien d'affiché pour le premier code", (function() for _, c in ipairs(CHAT) do if c:find("code de guilde", 1, true) then return false end end return true end)())

-- 2) Ligne pour le synchroniseur
local line = ns:GuildKeyLine()
check("ligne : guilde, région, heure, codes, liste triée", line == table.concat({ "WFOK1", "Les Forever", "eu", k.t, k.m, k.o, "",
  "Drakotan-Hurlesang,Garrosh-Hurlesang,Petithrall-Hurlesang,Sansaddon-Hurlesang,Thrallia-Hurlesang" }, "|"))
ns:WriteSync()
check("sauvegarde : syncGuildKey écrit", WFO_DB.syncGuildKey == line)

-- 3) Messages reçus
local t1, m1, o1 = k.t, k.m, k.o
local mB, oB = string.rep("b", 20), string.rep("c", 24)
from("Thrallia-Hurlesang", "Y", (t1 + 10) .. "^" .. mB)
check("code envoyé par un simple membre : ignoré", d.gkey.t == t1)
from("Garrosh-Hurlesang", "Z", (t1 + 10) .. "^" .. mB .. "^" .. oB, "GUILD")
check("code des officiers par le canal de la guilde : ignoré", d.gkey.t == t1)
from("Garrosh-Hurlesang", "Y", (t1 + 10) .. "^" .. mB, "OFFICER")
check("code des membres par le canal des officiers : ignoré", d.gkey.t == t1)
from("Garrosh-Hurlesang", "Y", (t1 + 10) .. "^short")
from("Garrosh-Hurlesang", "Y", (time() + 4000) .. "^" .. mB)
check("code mal formé ou daté du futur : ignoré", d.gkey.t == t1)
from("Garrosh-Hurlesang", "Y", (t1 + 10) .. "^" .. mB)
check("code plus récent d'un officier : adopté, l'ancien gardé", d.gkey.t == t1 + 10 and d.gkey.m == mB and d.gkey.o == nil
  and d.gkey.hist[1].t == t1 and d.gkey.hist[1].m == m1 and d.gkey.hist[1].o == o1)
from("Garrosh-Hurlesang", "Z", (t1 + 10) .. "^" .. mB .. "^" .. oB, "OFFICER")
check("code des officiers du même tirage : ajouté", d.gkey.o == oB and #d.gkey.hist == 1)
from("Garrosh-Hurlesang", "Y", (t1 + 5) .. "^" .. string.rep("d", 20))
check("code plus ancien : ignoré", d.gkey.m == mB)
from("Garrosh-Hurlesang", "Y", (t1 + 10) .. "^" .. string.rep("a", 20))
check("même heure, code plus petit : ignoré (tout le monde garde le même)", d.gkey.m == mB)
local mC = string.rep("z", 20)
from("Garrosh-Hurlesang", "Y", (t1 + 10) .. "^" .. mC)
check("même heure, code plus grand : adopté", d.gkey.m == mC and d.gkey.hist[1].m == mB)
check("ligne : codes précédents (heure:membres:officiers)", ns:GuildKeyLine():match("|" .. (t1 + 10) .. ":" .. mB .. ":" .. oB .. "," .. t1 .. ":" .. m1 .. ":" .. o1 .. "|") ~= nil)

-- 4) Un membre arrive (« Q ») : un officier lui renvoie le code, sauf si un autre vient de le faire
NOW = NOW + 60; SENT = {}
from("Thrallia-Hurlesang", "Q", "2^0"); RunTimers()
check("arrivée : code renvoyé", #sent("Y") == 1 and sent("Y")[1].body == d.gkey.t .. "^" .. mC)
NOW = NOW + 60; SENT = {}
from("Thrallia-Hurlesang", "Q", "2^0")
from("Garrosh-Hurlesang", "Y", d.gkey.t .. "^" .. mC)
RunTimers()
check("arrivée : déjà renvoyé par un autre officier, rien renvoyé", #sent("Y") == 0)

-- 5) Un membre quitte la guilde : nouveau code par l'officier dont c'est le tour
local function removeFromRoster(name) for i, r in ipairs(GUILD_ROSTER) do if r[1] == name then table.remove(GUILD_ROSTER, i) return end end end
local pats = ns._GuildKeyLeavePatterns
check("messages du jeu reconnus (départ, renvoi)", ("Thrallia a quitté la guilde."):match(pats[1]) and ("Thrallia a été renvoyé de la guilde par Garrosh."):match(pats[2])
  and not ("Thrallia a rejoint la guilde."):match(pats[1]))
NOW = NOW + 60; SENT, CHAT = {}, {}
local before = d.gkey.t
removeFromRoster("Thrallia-Hurlesang")
FireEvent("CHAT_MSG_SYSTEM", "Thrallia a quitté la guilde.")
RunTimers()
check("départ : nouveau code tiré et envoyé", d.gkey.t > before and d.gkey.m ~= mC and #sent("Y") == 1 and #sent("Z") == 1)
check("départ : l'officier est prévenu", #CHAT == 1 and CHAT[1]:find("nouveau code de guilde", 1, true) ~= nil)
check("départ : liste mise à jour", d.gkey.roster["Thrallia-Hurlesang"] == nil and d.gkey.roster["Petithrall-Hurlesang"])
NOW = NOW + 60; SENT = {}
ns:GuildKeyCheck(); RunTimers()
check("pas de nouveau départ : rien de renouvelé", #sent("Y") == 0)

-- 6) Le maître de guilde (avant nous) a l'addon : il renouvelle, nous attendons notre tour puis ne faisons rien
d.members["Garrosh-Hurlesang"] = { class = "WARRIOR", ver = "3.9.3", seen = time() }
NOW = NOW + 60; SENT = {}
local t0 = d.gkey.t
removeFromRoster("Sansaddon-Hurlesang")
ns:GuildKeyCheck()
from("Garrosh-Hurlesang", "Y", (t0 + 50) .. "^" .. string.rep("e", 20))
RunTimers()
check("départ déjà traité par un autre officier : pas de second code", d.gkey.t == t0 + 50 and #sent("Y") == 0)
check("liste mise à jour avec le code reçu", d.gkey.roster["Sansaddon-Hurlesang"] == nil)

-- 7) Arrivée d'un membre : pas de nouveau code, ajouté à la liste
table.insert(GUILD_ROSTER, { "Nouveau-Hurlesang", "Membre", 3, 20, "", "", "", "", true, 0, "ROGUE" })
NOW = NOW + 60; SENT = {}
ns:GuildKeyCheck(); RunTimers()
check("arrivée d'un membre : liste complétée, code inchangé", d.gkey.roster["Nouveau-Hurlesang"] and d.gkey.t == t0 + 50 and #sent("Y") == 0)

-- 8) Liste soudain réduite de plus de moitié (lecture incomplète du jeu) : crue seulement au bout de 10 minutes
local saved = {}
for i, r in ipairs(GUILD_ROSTER) do saved[i] = r end
for i = #GUILD_ROSTER, 1, -1 do if GUILD_ROSTER[i][1] ~= "Drakotan-Hurlesang" then table.remove(GUILD_ROSTER, i) end end
NOW = NOW + 60; SENT = {}
ns:GuildKeyCheck(); RunTimers()
check("liste réduite de moitié : pas encore de nouveau code", #sent("Y") == 0 and d.gkey.t == t0 + 50)
OFFSET = OFFSET + 700; NOW = NOW + 60
ns:GuildKeyCheck(); RunTimers()
check("toujours réduite 10 minutes plus tard : nouveau code", #sent("Y") >= 1 and d.gkey.t > t0 + 50)
GUILD_ROSTER = saved

-- 9) Simple membre : ne tire ni ne renvoie de code, ne donne pas la liste de la guilde
d.officerRank = 0
d.gkey = nil
NOW = NOW + 60; SENT = {}
ns:GuildKeyFirst(); from("Thrallia-Hurlesang", "Q", "2^0"); RunTimers()
check("membre : aucun code tiré ni envoyé", d.gkey == nil and #sent("Y") == 0 and #sent("Z") == 0)
from("Garrosh-Hurlesang", "Y", (time() - 5) .. "^" .. string.rep("f", 20))
local ml = ns:GuildKeyLine()
check("membre : code reçu, ligne sans code des officiers ni liste", ml and ml:match("^WFOK1|Les Forever|eu|%d+|" .. string.rep("f", 20) .. "|||$") ~= nil)
d.officerRank = 1

-- 10) Sans guilde : la ligne n'est pas écrite
check("sans code : pas de ligne", (function() local g = d.gkey; d.gkey = nil; local r = ns:GuildKeyLine(); d.gkey = g; return r == nil end)())

if fails > 0 then print("LUA ERROR " .. fails .. " échec(s)") else print("CODE DE GUILDE OK") end
