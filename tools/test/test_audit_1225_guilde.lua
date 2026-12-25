-- Audit du 25/12/2026, lot guilde : messages forgés, file d'envoi, classement des joueurs, réglages reçus, pages
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
table.insert(GUILD_ROSTER, { "Garrosh-Hurlesang", "Officier", 1, 60, "", "", "Forgeron", "", true, 0, "WARRIOR" })
table.insert(GUILD_ROSTER, { "Orizine-Hurlesang", "Membre", 3, 60, "", "", "Note du jeu", "", false, 0, "MAGE" })
local CLOCK = 1000
function GetTime() return CLOCK end
ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN")
for _ = 1, 30 do RunTimers() end
local fails = 0
local function check(label, ok, got) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and got ~= nil) and (" · " .. tostring(got)) or "")); if not ok then fails = fails + 1 end end
local function from(who, kind, payload) ns:OnGuildMessage("WFOG", "1~" .. kind .. "~" .. payload, "GUILD", who) end
local T, me, d = os.time(), ns.GuildMe(), ns:GuildDB()
local G, X, O = "Garrosh-Hurlesang", "Thrallia-Hurlesang", "Orizine-Hurlesang"
local function P(name, class, main, t, note)
  return table.concat({ name, class, "Orc", 60, "", "D", "60.0", "80", main or "", "000000000", string.rep("0", 21), note or "", t, "3.13.0", "Forge:300:300" }, "^")
end

-- 01 : la fiche d'un autre
from(G, "P", P(G, "WARRIOR", nil, T - 100, "la vraie"))
from(X, "P", P(X, "PRIEST", G, T - 50))
from(X, "P", P(G, "WARRIOR", X, T + 500, "FAUX"))
check("fiche d'un officier : pas réécrite par un membre", d.members[G].note == "la vraie", d.members[G].note)
from(X, "U", T .. "^" .. G)
check("ni effacée", d.members[G] ~= nil)
-- le vrai propriétaire : Garrosh publie Thrallia comme son reroll, puis Thrallia devient le principal
from(G, "P", P(X, "PRIEST", G, T - 40))
from(X, "P", P(X, "PRIEST", nil, T - 30))
from(X, "P", P(G, "WARRIOR", X, T - 20, "échange"))
check("échange confirmé entre deux personnages du même joueur : accepté", d.members[G].main == X)

-- 03 : file d'envoi, mêmes fiches demandées sans arrêt
do
  SENT = {}
  for i = 1, 40 do ns._guildSend("P", me .. "^essai") end
  for i = 1, 40 do ns._guildSend("S", "ev^" .. i) end
  for _ = 1, 60 do CLOCK = CLOCK + 1; RunTimers() end
  local p, s, lastS = 0, 0, nil
  for _, m in ipairs(SENT) do if m[2] == "1~P~" .. me .. "^essai" then p = p + 1 elseif m[2]:find("^1~S~ev") then s = s + 1; lastS = m[2] end end
  check("fiche identique déjà en attente : pas empilée", p <= 2 and p >= 1, p)
  check("réponse changée : seule la dernière reste, et part", s <= 2 and lastS == "1~S~ev^40", s .. " " .. tostring(lastS))
  -- un long message entamé finit de partir, le nouveau suit en entier
  SENT = {}
  local long = string.rep("a", 3000)
  for i = 1, 8 do ns._guildSend("H", "x" .. i) end
  ns._guildSend("R", "N^Forge^" .. long)
  CLOCK = CLOCK + 5; RunTimers()
  ns._guildSend("R", "N^Forge^" .. string.rep("b", 3000))
  for _ = 1, 80 do CLOCK = CLOCK + 1; RunTimers() end
  local got = {}
  for _, m in ipairs(SENT) do
    local id, i, n, c = m[2]:match("^1~M~(%d+)~(%d+)~(%d+)~(.*)$")
    if id then got[id] = got[id] or { n = tonumber(n), c = 0 }; got[id].c = got[id].c + 1 end
  end
  local whole, broken = 0, 0
  for _, x in pairs(got) do if x.c == x.n then whole = whole + 1 else broken = broken + 1 end end
  check("messages longs : jamais envoyés à moitié", whole >= 1 and broken == 0, whole .. "/" .. broken)
end

-- 07 : annonce de transmission forgée
from(X, "N", me .. "^0^9999999999")
check("« jusqu'à » forgé : borné à maintenant", (d.relaySince or 0) <= os.time(), d.relaySince)

-- 14 : nombres reçus
d.events["ev1"] = { id = "ev1", raid = "MC", date = T + 3600, by = G, t = T, signups = {} }
from(X, "S", "ev1^Y^D^" .. X .. "^1e999")
check("inscription à l'heure infinie : heure refusée", d.events.ev1.signups[X] and d.events.ev1.signups[X].t == 0)
from(G, "E", "ev3|cffff0000^MC^" .. (T + 7200) .. "^" .. G .. "^^" .. T .. "^0")
local bad = false
for k in pairs(d.events) do if k:find("|", 1, true) then bad = true end end
check("sortie au numéro abîmé : refusée", not bad)

-- 06 : réservation antidatée après l'heure du raid
if ns.GuildReserveMessage then
  local realNow = ns.ServerNow
  ns.ServerNow = function() return T end
  from(X, "B", "ev1^111^" .. T)
  ns.ServerNow = function() return T + 7200 end
  from(X, "B", "ev1^222^" .. (T + 3600))
  check("réservation antidatée : refusée une fois la soirée commencée", d.events.ev1.res[X].l == "111", d.events.ev1.res[X].l)
  ns.ServerNow = realNow
end

-- 02, 04 : prix de l'hôtel des ventes
if ns.GuildAHMessage then
  local b36 = ns._b36
  local a = ns:AHData(true)
  a.reagents = { [2589] = { p = 500000, t = T - 7200 } }
  local realExist = C_Item.DoesItemExistByID
  C_Item.DoesItemExistByID = function(id) return id < 100000 end
  from(X, "H", "d^^" .. b36(2589) .. ".1.0," .. b36(2592) .. "." .. b36(300) .. ".0," .. b36(9000001) .. ".5.0")
  check("prix à 1 cuivre, loin du tien : refusé", a.guild[2589] == nil)
  check("autre prix : gardé", a.guild[2592] and a.guild[2592].p == 300)
  check("objet inconnu du jeu : refusé", a.guild[9000001] == nil)
  from(X, "H", "d^^" .. b36(2589) .. "." .. b36(400000) .. ".0")
  check("prix vraisemblable : gardé", a.guild[2589] and a.guild[2589].p == 400000)
  C_Item.DoesItemExistByID = realExist
end

-- 12 : banque datée du futur
do
  local t0 = os.time()
  from(X, "K", (t0 + 590) .. "^100^2589:1")
  local b = ns:GBank().contents["Banque de guilde"]
  check("copie en avance : ramenée à maintenant", b and b.t <= os.time())
  from(X, "G", "1^1^" .. (t0 + 590) .. "^Tissus^^1.2589.1")
  check("ses onglets la reconnaissent", b.layout and b.layout[1].slots[1] == "2589:1")
  from(G, "K", (os.time() + 1) .. "^5000^2589:20")
  check("vraie lecture faite ensuite : prise", ns:GBank().contents["Banque de guilde"].money == 5000)
end

-- 05, 08, 09 : classement de tous les joueurs
ns:SetConfort("worldRank", true)
do
  local t = (GetServerTime and GetServerTime()) or time()
  local W = ns.db.world or {}; ns.db.world = W
  local zones = {}
  for z in pairs(ns.INSTANCES) do zones[#zones + 1] = z end
  table.sort(zones)
  local ok1 = {}
  for _, z in ipairs(zones) do
    W["Essai X"] = nil
    ns.WorldMessage("1~D~Essai X^MAGE^" .. t .. "^" .. z .. ".1500.e", "Essai X-", "PARTY")
    if W["Essai X"] and next(W["Essai X"].runs or {}) then ok1[#ok1 + 1] = z end
    if #ok1 == 2 then break end
  end
  W["Essai X"] = nil
  local who = "Vif-Autre"
  ns.WorldMessage("1~D~" .. who .. "^ROGUE^" .. t .. "^" .. ok1[1] .. ".1500.e", who, "PARTY")
  local key
  for k in pairs(W) do if k:find("^Vif") then key = k end end
  local x = W[key]
  ns.WorldMessage("1~D~" .. who .. "^ROGUE^" .. t .. "^" .. ok1[2] .. ".1600.e", who, "PARTY")
  local n = 0
  for _ in pairs(W[key].runs) do n = n + 1 end
  check("records en deux messages : tous gardés", n == 2 and x.ownD, n)
  ns.WorldMessage("1~D~" .. who .. "^ROGUE^" .. (t + 5) .. "^" .. ok1[1] .. ".1400.e", who, "PARTY")
  n = 0
  for _ in pairs(W[key].runs) do n = n + 1 end
  check("nouvel envoi : remplace l'ancien", n == 1, n)
  x = W[key]; x.t = t - 864000
  ns.WorldMessage("1~D~" .. who .. "^ROGUE^" .. t .. "^" .. ok1[1] .. ".900.e", "Relais Y-", "PARTY")
  check("relais ignoré : la fiche garde son âge et finira par s'effacer", W[key].t == t - 864000 and W[key].runs[ok1[1] .. ".e"] == 1400)
  FireEvent("CHAT_MSG_ADDON", "WFOW", "1~D~Victime Connue^MAGE^" .. t .. "^" .. ok1[1] .. ".180.e", "WHISPER", "Inconnu-")
  check("chuchotement d'un inconnu : ignoré", W["Victime Connue"] == nil)
  for i = 1, 700 do ns.WorldMessage("1~D~Faux" .. i .. " Nom^MAGE^" .. (t + 500) .. "^" .. ok1[1] .. ".180.e", "Tricheur Z-", "PARTY") end
  local fakes = 0
  for k in pairs(W) do if k:find("^Faux") then fakes = fakes + 1 end end
  check("faux noms d'un seul joueur : limités, la vraie fiche reste", fakes <= 100 and W[key] ~= nil, fakes)
end

-- 10 : les partages ne voyagent pas avec les réglages
do
  local keys = { "mapShare", "guildBankShare", "ahShare", "shareErrors" }
  for _, k in ipairs(keys) do ns.opts[k] = false end
  ns.opts.recordShare = false
  local txt = "FORGEVER2;o.mapShare=b1;o.guildBankShare=b1;o.ahShare=b1;o.shareErrors=b1;o.recordShare=b1;o.sellJunk=b1"
  ns.ApplySettings(ns.ParseSettings(txt))
  local off = ns.opts.recordShare == false
  for _, k in ipairs(keys) do off = off and ns.opts[k] == false end
  check("réglages reçus : aucun partage allumé", off)
  check("les autres réglages passent", ns.opts.sellJunk == true)
  ns.ApplySettings(ns.ParseSettings("FORGEVER1;o.sellJunk=b1"))
  off = ns.opts.recordShare == false
  for _, k in ipairs(keys) do off = off and ns.opts[k] == false end
  check("texte d'avant la 3.10 : aucun non plus", off)
  ns.opts.mapShare = true
  check("ni donnés à un autre", not ns.SettingsText():find("mapShare", 1, true))
  ns.opts.mapShare, ns.opts.recordShare = false, true
end

-- 13, 17 : envoi des réglages, un morceau à la fois, réponse du jeu lue ; nom de profil nettoyé
do
  local real, asked, seen, refuse = C_ChatInfo.SendAddonMessage, nil, {}, 0
  local realAsk, realText, realNotice = ns.Ask, ns.SettingsText, ns.Notice
  local said = {}
  ns.Notice = function(m) said[#said + 1] = m end
  ns.SettingsText = function() return "FORGEVER2;" .. string.rep("x", 4000) end
  C_ChatInfo.SendAddonMessage = function(p, t, ...)
    if p ~= "WFOProfil" then return 0 end
    if t:find("^D~") and refuse > 0 then refuse = refuse - 1 return 3 end
    seen[#seen + 1] = t
    return 0
  end
  ns.SendSettings("Ami")
  local id = seen[1]:match("^Q~(%d+)")
  refuse = 3
  ns.ProfileMessage("A~" .. id, "Ami")
  for _ = 1, 60 do CLOCK = CLOCK + 1; RunTimers() end
  local parts = {}
  for _, t in ipairs(seen) do local i = t:match("^D~%d+~(%d+)~"); if i then parts[#parts + 1] = tonumber(i) end end
  local ordered = #parts == 21
  for i, v in ipairs(parts) do ordered = ordered and v == i end
  check("refus du jeu : morceau renvoyé, tout arrive dans l'ordre", ordered, #parts)
  check("« envoyés » seulement à la fin", said[#said] and said[#said]:find("Ami", 1, true) and true or false, said[#said])
  ns.Ask = function(q) asked = q.text end
  ns:SetConfort("profileReceive", true)
  ns.ProfileMessage("Q~123456~1~|cffff0000Raid|r|n", "Ami")
  check("nom de profil reçu : sans codes d'affichage", asked and not asked:find("|", 1, true), asked)
  C_ChatInfo.SendAddonMessage, ns.Ask, ns.SettingsText, ns.Notice = real, realAsk, realText, realNotice
  ns._ProfileReset()
end

-- 16 : rapports d'erreurs, développeur absent
do
  local real, n = ns._guildSend, 0
  ns._guildSend = function(k) if k == "X" then n = n + 1 end end
  ns.opts.shareErrors = true
  ns:ReportError("E", "essai 1", "essai 1", "")
  check("développeur absent de la guilde : rien n'est envoyé", n == 0 and not (ns.db.errSent or {})["essai 1"])
  ns._guildSend = real
end

-- Pages de la guilde
local function find(list, pat) for _, x in ipairs(list) do if tostring(x.title or x.header or ""):find(pat, 1, true) or tostring(x.sub or ""):find(pat, 1, true) then return x end end end
if ns._GuildTabList then
  ns:ShowHub("guild")
  local hub = ns.hub or WFO_HUB
  -- gear non lu
  d.members[O] = { class = "MAGE", level = 60, by = O, t = T - 9 * 86400, ver = "3.12.0", ilvl = 0, pct = 0, gear = ",", att = {}, profs = {} }
  d.members[G].ilvl, d.members[G].gear = 60, "19019.0"
  local l = ns._GuildTabList("gear")
  local row = find(l, "Orizine")
  check("équipement pas encore lu : ni 0.0 ni « tout est enchanté »", row and row.right == "" and row.sub:find("pas encore lu", 1, true) and true or false, row and row.sub)
  d.gameProfs = d.gameProfs or {}
  -- sans membre 55+
  local att = ns._GuildTabList("att")
  check("page des accès lue", #att > 0)
  local mine = ns._GuildTabList("me")
  check("Ma fiche : la position est citée", find(mine, "Ta position sur la carte") ~= nil)
  ns.opts.recordShare = false
  mine = ns._GuildTabList("me")
  check("partage coupé : la page le dit", find(mine, "Pas partagé en ce moment") ~= nil and not find(mine, "Aussi partagé"))
  ns.opts.recordShare = true
  local crafts = ns._GuildTabList("crafts")
  check("Artisans : page lue", type(crafts) == "table")
  -- Fiches
  local H = WFOHubFrame
  local function sheet(name) H.gMember = name; local l2 = ns._GuildTabList("members"); H.gMember = false; return l2 end
  d.members[O].gear, d.members[O].ilvl = "", 0
  local s = sheet(O)
  check("fiche : datée, avec la version de l'addon", s[1].sub:find("fiche du " .. date("%d/%m", T - 9 * 86400) .. " · addon 3.12.0", 1, true) ~= nil, s[1].sub)
  local shut = find(s, "Pas encore ouverts sur Forever")
  check("accès fermés sur Forever : groupe replié", shut ~= nil and find(s, "Naxxramas") == nil)
  H.gOpenT["sheet:shut"] = true
  s = sheet(O)
  check("déplié : ils sont tous là", find(s, "Naxxramas") ~= nil)
  d.members[O] = nil
  d.gameProfs = d.gameProfs or {}
  d.gameProfs[O] = { { n = "Couture", r = 285 }, { n = "Forge", r = 1 } }
  s = sheet(O)
  local cout, forge = find(s, "Couture"), find(s, "Forge")
  check("sans l'addon : métiers du jeu, niveau seulement s'il est connu", cout and cout.right == "285" and forge and forge.right == "")
  -- Artisans : point vert
  H.gCraftView = "who"; H.gOpenT["prof:Forge"] = true; H.query = nil
  d.members[G].profs = { { n = "Forge", r = 300, m = 300 } }
  local on
  for _, x in ipairs(ns._GuildTabList("crafts")) do if tostring(x.key):find("^rec:Garrosh") then on = x end end
  check("Artisans : un artisan connecté a son point vert", on ~= nil and on.online == true, on and tostring(on.online))
  -- Accès : personne au niveau 55
  local lv = {}
  for i, r in ipairs(GUILD_ROSTER) do lv[i] = r[4]; r[4] = 10 end
  CLOCK = CLOCK + 600
  FireEvent("GUILD_ROSTER_UPDATE"); RunTimers()
  att = ns._GuildTabList("att")
  local zero = false
  for _, x in ipairs(att) do if tostring(x.right):find("0 / 0", 1, true) then zero = true end end
  check("accès sans membre 55+ : jamais « 0 / 0 »", not zero)
  for i, r in ipairs(GUILD_ROSTER) do r[4] = lv[i] end
end
if fails > 0 then print("LUA ERROR " .. fails .. " échec(s)") os.exit(1) else print("AUDIT GUILDE 25/12 OK") end
