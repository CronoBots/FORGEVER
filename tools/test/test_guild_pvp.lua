-- Classement JcJ de la guilde (demandé le 11/12/2026) : points de rang et semaine partagés dans la fiche (30e champ), podium,
-- course vers le rang 14, trophées de la semaine, ta place et tes deux voisins.
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
CLOCK = 1000
function GetTime() return CLOCK end
local fails = 0
local function check(label, ok, why) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why ~= nil) and (" · " .. tostring(why)) or "")); if not ok then fails = fails + 1 end end
local function clean(t) return (tostring(t or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
GetRaceAtlas = function(r, g) return "raceicon-" .. r .. "-" .. g end
-- Le jeu : rang 4, 435 / 1 350 ; remise à zéro dans 3 jours
local INFO = { renownLevel = 4, renownReputationEarned = 435, renownLevelThreshold = 1350, currentWeekProgressiveMaxLevel = 9, maxLevel = 14 }
local HK, WHK, RESET, SEASON = 1234, 186, 3 * 86400, 1
GetPVPLifetimeStats = function() return HK, 4 end
GetPVPThisWeekStats = function() return WHK, 4120 end -- (absente de Forever : le repli est testé à la fin)
GetCurrentArenaSeason = function() return SEASON end
C_DateAndTime = C_DateAndTime or {}
C_DateAndTime.GetSecondsUntilWeeklyReset = function() return RESET end
C_MajorFactions = { GetMajorFactionProgressionInfo = function(id) if id == 2800 then return INFO end end,
  GetTotalReputationForRenownLevel = function(_, r) return r > 0 and ns.PVP_RANK_POINTS[r] or 0 end }
ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()

-- 1) Ce que ta fiche partage
local e = math.floor((time() + RESET) / 3600 + 0.5) * 3600
local rec = {}
check("première lecture : 4 335 points, rien de gagné encore", ns:PvPShare(rec) == "4335.0.186.4120." .. e, ns:PvPShare(rec))
INFO.renownReputationEarned = 635
check("200 points gagnés", ns:PvPShare(rec) == "4535.200.186.4120." .. e, ns:PvPShare(rec))
INFO.renownReputationEarned = 0
check("le jeu n'a pas fini de charger (moins de points qu'avant) : pas de gain inventé", ns:PvPShare(rec) == "4100..186.4120." .. e or ns:PvPShare(rec) == "3900..186.4120." .. e, ns:PvPShare(rec))
INFO.renownReputationEarned = 635
check("relu ensuite : toujours 200", ns:PvPShare(rec):find("^4535%.200%.") ~= nil)
RESET = 10 * 86400 - 3 * 86400 -- (sept jours : la semaine suivante)
check("semaine suivante : on repart de zéro", ns:PvPShare(rec):find("^4535%.0%.") ~= nil, ns:PvPShare(rec))
RESET = 3 * 86400; SEASON = 2; INFO.renownLevel, INFO.renownReputationEarned = 1, 10
check("nouvelle saison : moins de points, accepté", ns:PvPShare(rec):find("^760%.0%.") ~= nil, ns:PvPShare(rec))
SEASON = 1; INFO.renownLevel, INFO.renownReputationEarned = 4, 435
local keep = C_MajorFactions; C_MajorFactions = nil
check("jeu sans points de rang : vides, les victoires restent", ns:PvPShare({}) == "..186.4120." .. e, ns:PvPShare({}))
C_MajorFactions = keep
local r0 = C_DateAndTime.GetSecondsUntilWeeklyReset
C_DateAndTime.GetSecondsUntilWeeklyReset = nil
check("jeu sans date de remise à zéro : pas de semaine", ns:PvPShare({}) == "4335..186.4120.0" and ns.ParsePvPShare("4335..186.4120.0").hk == nil)
C_DateAndTime.GetSecondsUntilWeeklyReset = r0

-- 2) Ce qu'on accepte des autres
local function P(s) return ns.ParsePvPShare(s) end
local ok = P("4535.200.186.4120." .. e)
check("lecture : points, gain, victoires, honneur", ok.points == 4535 and ok.gain == 200 and ok.hk == 186 and ok.honor == 4120)
local old = P("4535.200.186.4120." .. (time() - 10))
check("semaine déjà finie : les points seuls", old.points == 4535 and old.gain == nil and old.hk == nil)
check("fin de semaine absurde : pas de semaine", P("4535.200.186.4120." .. (time() + 30 * 86400)).gain == nil)
for _, s in ipairs({ "", "abc", "1.2.3", "4535.9999.1.1." .. e, "99999999.1.1.1." .. e, "1.1.999999999.1." .. e, ("9"):rep(60) }) do
  check("refusé : « " .. s:sub(1, 24) .. " »", P(s) == nil)
end

-- 3) Une guilde : fiches reçues, dont une d'une version d'avant et une qui ment
local function msg(name, class, race, pvp, week)
  return "1~P~" .. table.concat({ name, class, race, 60, "Spé", "D", "60.0", "80", "", "000000000", string.rep("0", 21), "", time(), "3.9.9", "", "", "",
    pvp, "", "", "", "", "", "2", "", "", "", "", "", week }, "^")
end
local function W(p, g, hk) return p .. "." .. g .. "." .. hk .. "." .. hk * 10 .. "." .. e end
local M = { { "Orizine-Hurlesang", "MAGE", "Troll", "8120.9", W(12900, 1980, 412) }, { "Akka-Hurlesang", "WARRIOR", "Orc", "6410.8", W(11480, 640, 120) },
  { "Thalya-Hurlesang", "PRIEST", "Scourge", "3074.8", W(10240, 1900, 377) }, { "Morgrim-Hurlesang", "WARLOCK", "Orc", "9999.4", nil },
  { "Kaelis-Hurlesang", "DRUID", "Tauren", "940.4", W(4100, 1200, 240) }, { "Fizzle-Hurlesang", "MAGE", "Troll", "0.0", W(0, 0, 0) },
  { "Menteur-Hurlesang", "ROGUE", "Troll", "3.1", W(24000, 24000, 2) } }
for _, m in ipairs(M) do
  table.insert(GUILD_ROSTER, { m[1], "Membre", 3, 60, "", "", "", "", true, 0, m[2] })
  ns:OnGuildMessage("WFOG", msg(unpack(m)), "GUILD", m[1]); CLOCK = CLOCK + 30
end
-- (dessins : ce client-là ne connaît ni les noms ni les fichiers du décor et des médailles, seulement ceux de Forever)
local DESSINS, FICHIERS = { ["UI-Character-Info-Honor-Icon-Horde"] = true }, false
C_Texture = C_Texture or {}
C_Texture.GetAtlasInfo = function(n) return DESSINS[n] and { width = 1 } or nil end
ns:UpdateMyRecord()
ns:MyChars()[ns.GuildMe()].pvpBase = { e = e, p = 3600, l = 3600, s = 1 }
local L = ns:GuildPvP()
local function order() local t = {}; for _, x in ipairs(L) do t[#t + 1] = ns.FirstName(x.name) end return table.concat(t, " ") end
check("ordre : points de rang, puis victoires", order() == "Orizine Akka Thalya Drakotan Kaelis Morgrim Menteur Fizzle", order())
local function of(n) for _, x in ipairs(L) do if x.name:find(n, 1, true) == 1 then return x end end end
check("toi : lu dans le jeu, 735 points cette semaine", of("Drakotan").me and of("Drakotan").points == 4335 and of("Drakotan").gain == 735)
check("version d'avant : début de son rang, points inconnus", not of("Morgrim").known and of("Morgrim").points == 3900 and of("Morgrim").hk == 9999)
check("points qui ne vont pas avec le rang : ignorés, sa semaine aussi", not of("Menteur").known and of("Menteur").points == 750 and of("Menteur").gain == nil)
check("places gagnées : toi et Kaelis devant Morgrim", of("Drakotan").up == 1 and of("Kaelis").up == 1 and of("Morgrim").up == -2)
local T = {}
for _, t in ipairs(ns:PvPTrophies(L)) do T[t.key] = t end
check("trophées : héros, lame, vétéran, remontée", T.gain.who.name:find("Orizine") and T.gain.value == 1980 and T.kills.value == 412
  and T.life.who.name:find("Morgrim") and T.climb.who.me and T.climb.value == 1)
local none = ns:PvPTrophies({ { name = "A", hk = 0, up = 0 } })
check("trophées : personne encore", none[1].who == nil and none[3].who == nil)
-- La fiche passe d'un membre à l'autre sans rien perdre, et l'ancienne fiche reste lisible
-- Des victoires mais pas de rang reçu (vu en jeu le 11/12/2026 : 464 victoires, « sans rang ») : on ne prétend pas qu'il n'en a pas
do
  local m = ns:GuildMembers()["Fizzle-Hurlesang"]
  local pvp, week = m.pvp, m.pvpw
  m.pvp, m.pvpw = "464.0", nil
  local function fizzle() for _, x in ipairs(ns:GuildPvP()) do if x.name:find("Fizzle", 1, true) == 1 then return x end end end
  check("464 victoires sans rang reçu : à confirmer", fizzle().unsure and fizzle().points == 0)
  m.pvp = "0.0"; check("aucune victoire : sans rang, c'est sûr", not fizzle().unsure)
  m.pvp, m.pvpw = "12.0", W(300, 0, 12); check("version à jour, 300 points : sans rang, c'est sûr", not fizzle().unsure and fizzle().points == 300)
  m.pvp, m.pvpw = pvp, week
end
check("fiche gardée avec sa semaine", ns:GuildMembers()["Orizine-Hurlesang"].pvpw == M[1][5] and ns:GuildMembers()["Morgrim-Hurlesang"].pvpw == nil)

-- 4) La page
ns:ShowHub("g:pvp"); RunTimers()
local hub = WFOHubFrame
local f = hub.gpvp
check("page ouverte, sous « JcJ », dans le menu", f and f._shown and clean(hub.pageTitle._text) == "Classement JcJ" and hub.navButtons["g:pvp"].bar:IsShown() and hub.subject[1] == "pvp")
check("liste de la page cachée", not hub.scroll:IsShown())
local s = f.stage.cells
check("podium : Orizine, Akka, Thalya", s[1].x.name:find("Orizine") and s[2].x.name:find("Akka") and s[3].x.name:find("Thalya") and clean(s[1].p.name._text) == "Orizine")
check("marche : titre et points", clean(s[1].p.title._text) == ns:PvPRankTitle(9, true) and clean(s[1].p.pts._text) == "12 900 points")
check("la course part du départ à l'ouverture", f.race.t == 0)
f.race._scripts.OnUpdate(f.race, 2)
check("puis chacun est à sa place", f.race.t == 1)
local me, count = nil, 0
for _, b in ipairs(f.race.tokens) do if b.x then count = count + 1 + #b.o.more; if b.x.me then me = b end end end
check("jetons : tous ceux qui ont commencé, toi au plus près du chemin", count == 7 and me and me.level == 1 and math.abs(me.goal - (4 + 435 / 1350)) < 0.001, count)
check("ta place", clean(f.me.place._text) == "4e" and clean(f.me.of._text) == "sur 8" and clean(f.me.up._text) == "▲ 1 cette semaine")
check("ton rival et ton poursuivant", clean(f.me.ahead._text) == "À rattraper : Thalya, encore 5 905 points" and clean(f.me.behind._text) == "Derrière toi : Kaelis, à 235 points",
  clean(f.me.ahead._text) .. " / " .. clean(f.me.behind._text))
local row = f.list.rows
check("classement : toi en surbrillance, gain de la semaine", row[4].x.me and clean(row[4].gain._text) == "+735" and clean(row[1].sub._text) == "Rang 9 · 12 900 points")
check("version d'avant : ses victoires à la place des points", clean(row[6].sub._text) == "Rang 4 · 9 999 victoires" and clean(row[6].up._text) == "▼ 2", clean(row[6].sub._text))
check("trophée de la semaine affiché", clean(f.trophies[1].name._text) == "Orizine" and clean(f.trophies[1].value._text) == "+1 980 points")
check("nom entier au podium : toute la largeur de la marche", s[1].textW >= 170, s[1].textW)
check("trophées : trois lignes chacun, jamais de carte vide", (function()
  for _, c in ipairs(f.trophies) do if clean(c.title._text) == "" or clean(c.name._text) == "" or clean(c.value._text) == "" then return false end end
  return true
end)())
check("sans les dessins du jeu : l'emblème du camp et des pièces numérotées", s[1].p.coin:IsShown() and not s[1].p.medal:IsShown() and clean(s[1].p.num._text) == "1"
  and f.stage.camp:IsShown() and not f.stage.bg:IsShown() and ns.db.gameArt["challenges-medal-gold"] == "absent" and ns.db.gameArt["UI-PetMad"] == "absent")
do
  local tex, coords, file = CreateFrame("Frame"):CreateTexture(), nil, nil
  tex.SetTexture = function(_, p) file = p; return FICHIERS end
  tex.SetTexCoord = function(_, ...) coords = { ... } end
  check("nom inconnu, fichier absent : caché", ns.GameArt(tex, "challenges-medal-gold") == false and not tex:IsShown() and file == nil and coords == nil)
  FICHIERS = true
  check("nom inconnu, fichier présent : découpé dedans", ns.GameArt(tex, "challenges-medal-gold") and tex:IsShown() and file == "Interface\\Challenges\\ChallengeModeMedals"
    and coords[1] == 223 / 512 and coords[4] == 221 / 512 and ns.db.gameArt["challenges-medal-gold"] == "fichier")
  DESSINS["challenges-medal-gold"], file = true, nil
  check("nom connu : lui d'abord", ns.GameArt(tex, "challenges-medal-gold") and file == nil and ns.db.gameArt["challenges-medal-gold"] == "nom")
end
-- Survols : aucun ne casse
for _, b in ipairs({ s[1], f.trophies[1], row[2], me, f.race.marks[4] }) do b._scripts.OnEnter(b); b._scripts.OnLeave(b) end
-- Page rafraîchie sans la quitter (fiche reçue) : la course ne repart pas
f.seen = CLOCK; ns:ShowHub("guild"); RunTimers()
check("fiche reçue pendant que la page est ouverte : les jetons ne repartent pas", f.race.t == 1)
-- Clic : sa fiche, puis retour au classement
row[2]._scripts.OnClick(row[2]); RunTimers()
check("clic : la fiche du membre, classement caché", hub.gtab == "members" and hub.gMember:find("Akka") and not f._shown)
local found
for _, r in ipairs(hub.rows) do if r._shown and r.data and r.data.title == "Points de rang" then found = r.data end end
check("sa fiche dit ses points et sa semaine", found and found.right == "11 480" and found.right2 == "+640 cette semaine", found and found.right2)
hub.toolButtons[1]._scripts.OnClick(hub.toolButtons[1]); RunTimers()
check("« Retour » : le classement", hub.gtab == "pvp" and f._shown)

-- 5) Beaucoup de monde au même rang : des étages, puis un compte, personne d'oublié
local crowd = {}
for i = 1, 40 do crowd[i] = { v = 4.3, name = "M" .. i } end
local st, n = ns._GuildPvPMath.stack(crowd), 0
for _, o in ipairs(st) do n = n + 1 + #o.more end
check("40 membres au même endroit : tous comptés, 3 étages au plus", n == 40 and #st <= 3, #st)
check("rang 14 : au bout du chemin", ns._GuildPvPMath.progressOf({ rank = 14, points = 24750 }) == 14)
check("défilement borné", (function() local l = f.list; l._scripts.OnMouseWheel(l, -1); return l.off == 0 end)())

-- 6) Ni points ni victoires : encouragé à commencer ; premier : félicité
INFO.renownLevel, INFO.renownReputationEarned, HK, WHK = 0, 0, 0, 0
ns:ShowHub("g:overview"); ns:ShowHub("g:pvp")
do -- la ligne d'un membre au rang pas encore reçu : ses victoires, rien d'autre
  local m = ns:GuildMembers()["Fizzle-Hurlesang"]
  local pvp, week = m.pvp, m.pvpw
  m.pvp, m.pvpw = "464.0", nil
  ns:ShowHub("g:overview"); ns:ShowHub("g:pvp")
  local r; for _, b in ipairs(f.list.rows) do if b.x and b.x.unsure then r = b end end
  check("rang pas encore reçu : ses victoires seulement", r and clean(r.sub._text) == "464 victoires", r and clean(r.sub._text))
  m.pvp, m.pvpw = pvp, week
  ns:ShowHub("g:overview"); ns:ShowHub("g:pvp")
end
check("pas encore classé", clean(f.me.place._text) == "Pas encore classé" and clean(f.me.ahead._text):find("première victoire", 1, true) ~= nil)
INFO.renownLevel, INFO.renownReputationEarned, HK = 14, 0, 50000
ns:ShowHub("g:overview"); ns:ShowHub("g:pvp")
check("premier de la guilde", clean(f.me.place._text) == "1er" and clean(f.me.ahead._text):find("Tu mènes la guilde", 1, true) == 1 and s[1].x.me)

-- 7) Envoi : des points gagnés partent à la guilde, regroupés, jamais dans un champ de bataille
INFO.renownLevel, INFO.renownReputationEarned, HK, WHK = 4, 500, 1300, 190
local sent = 0
ns:MyChars()[ns.GuildMe()].pvpBase = { e = e, p = 3600, l = 3600, s = 1 } -- (les rangs essayés plus haut)
local function attendre() CLOCK = CLOCK + 400; for _ = 1, 12 do RunTimers() end end -- (au plus un envoi toutes les 5 minutes)
local bc = ns.GuildBroadcastMe
ns.GuildBroadcastMe = function(...) sent = sent + 1; return bc(...) end
FireEvent("PLAYER_PVP_KILLS_CHANGED"); FireEvent("UPDATE_FACTION"); attendre()
check("plusieurs événements : un seul envoi, fiche à jour", sent == 1 and ns:MyChars()[ns.GuildMe()].pvpw:find("^4400%.800%.190%.") ~= nil, sent .. " " .. tostring(ns:MyChars()[ns.GuildMe()].pvpw))
FireEvent("UPDATE_FACTION"); attendre()
check("rien de changé : rien d'envoyé", sent == 1)
local inst = IsInInstance
IsInInstance = function() return true, "pvp" end
INFO.renownReputationEarned = 600
FireEvent("UPDATE_FACTION"); attendre()
check("en champ de bataille : rien d'envoyé", sent == 1)
IsInInstance = inst
FireEvent("PLAYER_ENTERING_WORLD"); attendre()
check("à la sortie : envoyé", sent == 2)

-- 8) Appel aux armes : le jeu d'abord, la ronde de ses tables sinon (bandeau à droite du titre, sur les deux pages JcJ)
do
  local call = ns._Calls[f]
  check("bandeau de l'appel aux armes", call and clean(call.over._text) == "Appel aux armes" and clean(call.left._text) == "encore 3 jours", call and clean(call.left._text))
  local srv, reset = GetServerTime, C_DateAndTime.GetSecondsUntilWeeklyReset
  local function le(y, m, d, h, left) local t = time({ year = y, month = m, day = d, hour = h }); GetServerTime = function() return t end; C_DateAndTime.GetSecondsUntilWeeklyReset = function() return left end; return ns:CallToArms() end
  local c = le(2026, 12, 11, 13, 4.6 * 86400)
  check("11/12/2026 : îles des Sombrelances (vu en jeu ce jour-là), puis Arathi, puis le goulet", c.name == "Îles des Sombrelances" and c.next[1].name == "Bassin Arathi" and c.next[2].name == "Goulet des Chanteguerres", c.name)
  check("semaine suivante, Europe (mercredi) : Arathi", le(2026, 12, 16, 6, 7 * 86400 - 3600).name == "Bassin Arathi")
  check("mardi soir, Europe : encore les Sombrelances", le(2026, 12, 15, 22, 7 * 3600).name == "Îles des Sombrelances")
  check("deux semaines après : le goulet", le(2026, 12, 25, 12, 5 * 86400).name == "Goulet des Chanteguerres")
  le(2026, 12, 11, 13, 4.6 * 86400)
  -- L'agenda du jeu dit autre chose : c'est lui qui a raison, avec sa date de fin
  local cal = C_Calendar
  C_DateAndTime.GetCurrentCalendarTime = function() return { year = 2026, month = 12, monthDay = 11, weekday = 6, hour = 13, minute = 0 } end
  local asked
  C_Calendar = { GetMonthInfo = function() return { year = 2026, month = 11 } end, -- (l'agenda est ouvert sur novembre)
    GetNumDayEvents = function(off, day) asked = off .. " " .. day; return 3 end,
    GetDayEvent = function(_, _, i) return ({ { eventID = "77", title = "Raid" },
      { eventID = 1840, startTime = { year = 2026, month = 12, monthDay = 4, hour = 8, minute = 0 }, endTime = { year = 2026, month = 12, monthDay = 11, hour = 8, minute = 0 } },
      { eventID = 1842, startTime = { year = 2026, month = 12, monthDay = 11, hour = 8, minute = 0 }, endTime = { year = 2026, month = 12, monthDay = 18, hour = 8, minute = 0 } } })[i] end }
  c = ns:CallToArms()
  check("agenda du jeu : celui qui a commencé, pas celui qui vient de finir", c.name == "Goulet des Chanteguerres" and c.left == 7 * 86400 - 5 * 3600 and asked == "1 11", c.name .. " " .. tostring(c.left) .. " " .. tostring(asked))
  -- Sa liste des champs de bataille passe avant tout, avec ses noms
  C_PvP = C_PvP or {}
  local list, loc = C_PvP.GetBattlegroundInfo, GetLocale
  GetLocale = function() return "frFR" end
  C_PvP.GetBattlegroundInfo = function(i) return ({ { battlegroundID = 2, name = "Goulet des Chanteguerres", isHoliday = false }, { battlegroundID = 3, name = "Bassin d'Arathi", isHoliday = true } })[i] end
  c = ns:CallToArms()
  check("liste du jeu : son champ de bataille et son nom", c.name == "Bassin d'Arathi" and c.next[2].name == "Îles des Sombrelances", c.name)
  C_PvP.GetBattlegroundInfo = function() error("pas prêt") end
  check("le jeu ne répond pas : l'agenda", ns:CallToArms().name == "Goulet des Chanteguerres")
  -- Pendant un boss, l'agenda rend des valeurs cachées (vu en jeu le 11/12/2026 : la page restait blanche). Les lire ou
  -- les comparer est une erreur ; la ronde des semaines prend le relais.
  local SECRET = setmetatable({}, { __eq = function() error("valeur cachée comparée") end, __lt = function() error("valeur cachée comparée") end,
    __tostring = function() error("valeur cachée lue") end })
  local secret0, tonum = issecretvalue, tonumber
  issecretvalue = function(v) return rawequal(v, SECRET) end
  tonumber = function(v, b) if rawequal(v, SECRET) then error("valeur cachée convertie") end return tonum(v, b) end
  local keep = { isNum = ns.isNum, isStr = ns.isStr }
  ns.isNum = function(v) return not rawequal(v, SECRET) and type(v) == "number" end
  ns.isStr = function(v) return not rawequal(v, SECRET) and type(v) == "string" end
  local day = C_Calendar.GetDayEvent
  local hid = { year = SECRET, month = SECRET, monthDay = SECRET, hour = SECRET, minute = SECRET }
  C_Calendar.GetDayEvent = function() return { eventID = SECRET, title = SECRET, startTime = hid, endTime = hid } end
  le(2026, 12, 11, 13, 4.6 * 86400)
  local okS, cS = pcall(ns.CallToArms, ns)
  check("agenda caché par le jeu : la ronde, sans erreur", okS and cS.name == "Îles des Sombrelances", okS and cS.name or cS)
  C_Calendar.GetDayEvent = day
  ns.isNum, ns.isStr, issecretvalue, tonumber = keep.isNum, keep.isStr, secret0, tonum
  C_PvP.GetBattlegroundInfo, GetLocale, C_Calendar = list, loc, cal
  ns._CallToArms(f); call._scripts.OnEnter(call); call._scripts.OnLeave(call)
  -- Le bandeau ne peut pas se remplir : il est caché, la page s'affiche quand même
  local real = ns.CallToArms
  ns.CallToArms = function() error("agenda illisible") end
  ns:ShowHub("guild")
  check("bandeau en panne : caché, le classement est là", not call:IsShown() and f:IsShown() and clean(f.list.head._text) == "Classement")
  ns.CallToArms = real
  -- Une page qui s'arrête en route : ses cadres sont cachés et le message se lit
  local pvp = ns.GuildPvP
  ns.GuildPvP = function() return { {} } end
  ns:ShowHub("guild")
  check("page en panne : cadres cachés, message lisible", not f:IsShown() and hub.scroll:IsShown() and tostring(hub.free._text):find("n'a pas pu", 1, true) ~= nil, hub.free._text)
  ns.GuildPvP = pvp
  ns:ShowHub("guild")
  check("elle revient ensuite", f:IsShown() and call:IsShown())
  local noted = 0
  for m in pairs(ns.db.errLog or {}) do if m:find("agenda illisible", 1, true) or m:find("HubGuildePvp", 1, true) then noted = noted + 1; ns.db.errLog[m] = nil end end
  check("les deux pannes sont notées pour /wfo erreurs", noted == 2, noted)
  GetServerTime, C_DateAndTime.GetSecondsUntilWeeklyReset = srv, reset
end

-- 9) En anglais
ns.LANG = "en"
ns:ShowHub("g:overview"); ns:ShowHub("g:pvp"); RunTimers()
ns.LANG = "fr"
check("ordinaux", ns._GuildPvPMath.ordinal(1) == "1er" and ns._GuildPvPMath.ordinal(22) == "22e")
ns.LANG = "en"
check("ordinaux anglais", (function() local o = ns._GuildPvPMath.ordinal; return o(1) == "1st" and o(2) == "2nd" and o(11) == "11th" and o(23) == "23rd" end)(), ns._GuildPvPMath.ordinal(2))
-- 10) Forever : pas de GetPVPThisWeekStats ; les victoires de la semaine se comptent depuis le total à vie
do
  local old = GetPVPThisWeekStats
  GetPVPThisWeekStats, RESET, HK = nil, 3 * 86400, 2000
  ns.db.pvpWeekHK = nil
  check("premier passage de la semaine : départ gardé", ns:PvPWeekKills() == 0)
  HK = 2053
  check("53 victoires depuis", ns:PvPWeekKills() == 53 and ns:PvPInfo().wHK == 53)
  check("et dans la fiche de guilde", ns.ParsePvPShare(ns:PvPShare(ns:MyChars()[ns.GuildMe()])).hk == 53)
  HK = 0
  check("total pas encore chargé : rien d'inventé", ns:PvPWeekKills() == nil)
  HK, RESET = 2060, 6 * 86400
  check("nouvelle semaine : de nouveau zéro", ns:PvPWeekKills() == 0)
  GetPVPThisWeekStats = old
end
local log = 0
for m in pairs(ns.db.errLog or {}) do log = log + 1; print("JOURNAL", m) end
check("aucune erreur notée", log == 0)
do -- jamais moins de victoires dans la semaine que dans la session (21/12/2026 : 122 et 19)
  local L, P = GetPVPLifetimeStats, GetPVPSessionStats
  GetPVPLifetimeStats = function() return 3826 end; GetPVPSessionStats = function() return 122, 0 end
  ns.db.pvpWeekHK = nil
  check("semaine : au moins la session", ns:PvPWeekKills() == 122, ns:PvPWeekKills())
  GetPVPLifetimeStats, GetPVPSessionStats = L, P; ns.db.pvpWeekHK = nil
end
if fails > 0 then error(fails .. " échec(s)") end
print("OK classement JcJ de la guilde")
