-- Champs de bataille (demandé le 18/12/2026) : chaque partie notée (durée, victoire, honneur, points de rang) quand
-- l'option est allumée, rien sinon ; la page JcJ dit lequel rapporte le plus à l'heure.
dofile("tools/test/wowmock.lua")
PLAYER = { class = "WARRIOR", level = 60, faction = "Horde", name = "Test" }
NOW = NOW or 0
GetTime = function() return NOW end
local INST = { "Orgrimmar", "none", 0, "", 5, 0, false, 1 }
GetInstanceInfo = function() return unpack(INST) end
local HONOR, PTS, WINNER = 1000, 360, nil
GetPVPSessionStats = function() return 3, HONOR end
GetBattlefieldWinner = function() return WINNER end
C_MajorFactions = C_MajorFactions or {}
C_MajorFactions.GetMajorFactionProgressionInfo = function() return { renownLevel = 2, renownReputationEarned = PTS, renownLevelThreshold = 1050 } end
ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
ns.CallToArms = function() return { name = "Îles des Sombrelances", map = 2997 } end -- (appel aux armes ailleurs)
local fails = 0
local function check(label, ok, why)
  print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why ~= nil) and (" · " .. tostring(why)) or ""))
  if not ok then fails = fails + 1 end
end
local function enter(name, map) INST = { name, "pvp", 0, "", 40, 0, false, map }; FireEvent("PLAYER_ENTERING_WORLD", false, false) end
local function leave() INST = { "Orgrimmar", "none", 0, "", 5, 0, false, 1 }; FireEvent("PLAYER_ENTERING_WORLD", false, false) end
local MATCH -- (durée de la partie d'après le jeu, en secondes ; nil : il ne la donne pas)
C_PvP = C_PvP or {}
C_PvP.GetActiveMatchDuration = function() return MATCH or 0 end
local function play(name, map, min, honor, pts, won, real)
  enter(name, map)
  MATCH = (real or min) * 60
  NOW = NOW + min * 60
  HONOR, PTS = HONOR + honor, PTS + pts
  WINNER = won and 0 or 1
  FireEvent("UPDATE_BATTLEFIELD_STATUS", 1)
  NOW = NOW + 90 -- (attente avant de sortir : pas comptée)
  leave()
  WINNER, MATCH = nil, nil
end

check("option éteinte au départ", not ns:ConfortOn("bgStats"))
play("Goulet des Chanteguerres", 489, 20, 400, 200, true)
check("éteinte : rien n'est noté", #ns:BGStats() == 0)

ns:SetConfort("bgStats", true)
play("Goulet des Chanteguerres", 489, 20, 400, 200, true)
play("Goulet des Chanteguerres", 489, 30, 500, 250, false)
play("Bassin Arathi", 529, 15, 600, 300, true, 18)
-- Entré puis ressorti aussitôt : pas une partie
enter("Bassin Arathi", 529); NOW = NOW + 20; leave()
local list, last = ns:BGStats()
local by = {}
for _, x in ipairs(list) do if not x.call then by[x.map] = x end end
local wsg, ab = by[489], by[529]
check("deux champs de bataille notés", #list == 2 and wsg and ab)
check("Goulet : 2 parties, 1 victoire, 25 min en moyenne", wsg.n == 2 and wsg.w == 1 and math.abs(wsg.min - 25) < 0.01, wsg and (wsg.n .. " " .. wsg.w .. " " .. wsg.min))
check("durée d'après le jeu, même arrivé en cours de route (21/12/2026 : « partie 5 min arathi ? »)", math.abs(ab.dur - 18) < 0.01 and ab.durN == 1 and math.abs(wsg.dur - 25) < 0.01, ab.dur)
check("Goulet : 900 honneur en 50 min = 1 080 à l'heure", math.abs(wsg.honorH - 1080) < 0.5, wsg.honorH)
check("Bassin : 2 400 honneur et 1 200 points à l'heure", math.abs(ab.honorH - 2400) < 0.5 and math.abs(ab.ptsH - 1200) < 0.5)
check("le plus rentable en tête, marqué", list[1] == ab and ab.bestHonor and ab.bestPts and not wsg.bestHonor)
check("sortie aussitôt entré : pas comptée", ab.n == 1)
check("dernières parties gardées, la plus récente d'abord", #last == 3 and last[1].map == 529 and last[1].won == true and last[1].honor == 600)
-- Honneur du jour remis à zéro pendant la partie : gain non compté, la partie si
enter("Bassin Arathi", 529); NOW = NOW + 600; HONOR = 50; leave()
list = ns:BGStats(); for _, x in ipairs(list) do if not x.call then by[x.map] = x end end
check("honneur remis à zéro : partie comptée, gain pas inventé", by[529].n == 2 and math.abs(by[529].honorH - 2400) < 0.5, by[529].honorH)

-- Page JcJ : la section, le plus rentable marqué
local function clean(x) return (tostring(x or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
local function rows()
  local t = {}
  for _, r in ipairs(WFOHubFrame.rows) do
    if r._shown then t[#t + 1] = { head = r.isHead and clean(r.data.header or r.head._text) or nil, name = not r.isHead and clean(r.name._text) or nil,
      sub = r.sub and clean(r.sub._text), right = r.right and clean(r.right._text), right2 = r.right2 and clean(r.right2._text) } end
  end
  return t
end
local function findRow(list, key, text) for _, r in ipairs(list) do if r[key] and r[key]:find(text, 1, true) then return r end end end
ns:ShowHub("pvp"); RunTimers()
local L = rows()
local r = findRow(L, "name", "Bassin Arathi")
check("page JcJ : section des champs de bataille", findRow(L, "head", "Champs de bataille") ~= nil)
check("Bassin Arathi : à l'heure (la partie sans points en compte aussi), le plus rentable", r and r.right == "2 400 honneur/h" and r.right2 == "720 points/h" and r.name:find("le plus rentable", 1, true), r and (tostring(r.right) .. " | " .. tostring(r.right2) .. " | " .. tostring(r.name)))
check("Bassin Arathi : victoires, durée d'une partie et file", r and r.sub:find("100 % gagnées (1/1)", 1, true) and r.sub:find("partie moyenne 18 min", 1, true) and r.sub:find("file —", 1, true), r and r.sub)
ns:SetConfort("bgStats", false); ns:ShowHub("home"); ns:ShowHub("pvp"); RunTimers()
check("option éteinte : une ligne pour l'allumer", findRow(rows(), "name", "Savoir lequel rapporte le plus") ~= nil)
-- Grade avec le pseudo dans les listes JcJ (demandé le 18/12/2026)
check("grade devant le pseudo : Garde de pierre Drakotan", ns:PvPRankedName("Drakotan-Hurlesang", 6, true) == "Garde de pierre Drakotan", ns:PvPRankedName("Drakotan-Hurlesang", 6, true))
check("sans rang : le pseudo seul", ns:PvPRankedName("Drakotan-Hurlesang", 0, true) == "Drakotan")
check("Alliance : Chevalier Zoé", ns:PvPRankedName("Zoé", 6, false) == "Chevalier Zoé", ns:PvPRankedName("Zoé", 6, false))
-- Marques, réputation, parties du jour et de la semaine, attente en file, compteur, quête de la semaine (18/12/2026)
ns:SetConfort("bgStats", true)
local MARKS, REP = 10, 3000
C_CurrencyInfo = { GetCurrencyListSize = function() return 2 end,
  GetCurrencyListInfo = function(i) return i == 1 and { name = "Honneur", quantity = HONOR, currencyID = 1 } or { name = "Marque d'honneur du goulet des Chanteguerres", quantity = MARKS, currencyID = 2 } end }
C_Reputation = C_Reputation or {}
C_Reputation.GetFactionDataByID = function(id) return { reaction = 5, currentStanding = id == 889 and REP or 0 } end
enter("Goulet des Chanteguerres", 489); NOW = NOW + 1200; MARKS, REP = MARKS + 3, REP + 70; HONOR = HONOR + 400; WINNER = 0
FireEvent("UPDATE_BATTLEFIELD_STATUS", 1); leave(); WINNER = nil
list = ns:BGStats(); for _, x in ipairs(list) do if not x.call then by[x.map] = x end end
-- (les parties d'avant n'ont rapporté aucune marque : elles comptent pour zéro dans la moyenne depuis le 24/12/2026)
check("marques gagnées notées : 3 sur cette partie", by[489].marksGame and math.abs(by[489].marksGame * by[489].n - 3) < 0.01, by[489].marksGame)
check("réputation gagnée notée à l'heure", by[489].repH and math.abs(by[489].repH - 210) < 0.5, by[489].repH)
-- (24/12/2026 : les marques sont des objets des sacs sur Forever ; elles n'étaient jamais mesurées)
do
  local keepStats, keepCount, bag = ns.db.bgStats, GetItemCount, 4
  ns.db.bgStats = nil
  GetItemCount = function(id, ...) if id == 20559 then return bag end return keepCount(id, ...) end
  enter("Bassin Arathi", 529); NOW = NOW + 900; bag = 7; WINNER = 0
  FireEvent("UPDATE_BATTLEFIELD_STATUS", 1); leave(); WINNER = nil
  local m
  for _, x in ipairs(ns:BGStats()) do if not x.call and x.map == 529 then m = x end end
  check("marques des sacs : 3 gagnées dans la partie (4 → 7)", m and m.marksGame and math.abs(m.marksGame - 3) < 0.01, m and m.marksGame)
  GetItemCount, ns.db.bgStats = keepCount, keepStats
end
local today, week = ns:BGDays()
check("parties d'aujourd'hui et de la semaine", today.n >= 1 and today.w >= 1 and week.n >= today.n, today.n .. "/" .. week.n)
-- File d'attente : temps noté quand la place est proposée
local QS, WAITED, EST = "queued", 0, 0
GetMaxBattlefieldID = function() return 1 end
GetBattlefieldStatus = function() return QS, "Bassin Arathi" end
GetBattlefieldTimeWaited = function() return WAITED end
GetBattlefieldEstimatedWaitTime = function() return EST end
ns:SetConfort("bgLive", true)
FireEvent("UPDATE_BATTLEFIELD_STATUS", 1)
WAITED, EST = 95000, 300000; local live = ns._BGLive()

check("en file : une ligne, temps passé / attente estimée, sans ~", live and live:IsShown() and live.title:GetText() == "En file : Bassin Arathi" and live.right:GetText() == "1:35  |cff9a9a9a/ 5 min|r", live and (tostring(live.title:GetText()) .. " " .. tostring(live.right:GetText())))
check("en file : tes victoires, défaites et durée sur ce champ de bataille", live.lines[1]:IsShown() and live.lines[1]:GetText():find("victoire") ~= nil and live.lines[1]:GetText():find("défaite") ~= nil and live.lines[1].v:GetText():find("^partie moyenne %d+ min$") ~= nil, live.lines[1]:GetText() .. " | " .. live.lines[1].v:GetText())
check("en file : honneur et points de rang par partie", live.lines[2]:IsShown() and live.lines[2]:GetText() == "Par partie" and live.lines[2].v:GetText():find("honneur") ~= nil and live.lines[2].v:GetText():find("points de rang") ~= nil, live.lines[2] and live.lines[2].v:GetText())
check("en file : la barre avance vers l'attente estimée", ns._BGLiveBar() and ns._BGLiveBar():IsShown())
local art, artFile = ns._BGLiveArt()
check("en file : l'écran de chargement du bassin d'Arathi en fond", art and art:IsShown() and artFile == 131820, artFile)
EST = 0; ns._BGLive(); check("attente que le jeu ne donne pas, pas de moyenne : le temps passé seul", live.right:GetText() == "1:35" and not ns._BGLiveBar():IsShown(), live.right:GetText())
-- Deux files : une ligne chacune, la fenêtre s'élargit pour tout montrer (19/12/2026 : noms coupés)
GetMaxBattlefieldID = function() return 2 end
GetBattlefieldStatus = function(i) return QS, i == 1 and "Îles des Sombrelances" or "Bassin Arathi" end
EST = 1860000; ns._BGLive()
check("deux files : titre et une ligne par champ de bataille", live.title:GetText() == "En file : 2 champs de bataille"
  and live.lines[1]:GetText() == "Îles des Sombrelances" and live.lines[1].v:GetText() == "1:35  ·  31 min" and live.lines[2]:GetText() == "Bassin Arathi", live.lines[1].v:GetText())
GetMaxBattlefieldID = function() return 1 end
GetBattlefieldStatus = function() return QS, "Bassin Arathi" end
EST = 0; ns._BGLive(); check("de nouveau une file", live.title:GetText() == "En file : Bassin Arathi" and live.lines[1]:GetText():find("victoire") ~= nil)
-- Place proposée : le temps qu'il reste pour entrer (24/12/2026 : « combien de temps avant que la demande disparaisse ? »)
do
  local LEFT = 80
  GetBattlefieldPortExpiration = function() return LEFT end
  QS = "confirm"; ns._BGLive()
  check("place prête : le nom et le temps qu'il reste", live.title:GetText() == "Place prête : Bassin Arathi" and live.right:GetText() == "|cffffd1001:20|r" and live.lines[1].v:GetText() == "encore 80 secondes", tostring(live.title:GetText()) .. " / " .. tostring(live.right:GetText()))
  check("… barre pleine au début", ns._BGLiveBar():IsShown() and live:IsShown())
  LEFT = 15; ns._BGLive()
  check("sous 20 secondes : en rouge, la durée entière retenue pour la barre", live.right:GetText() == "|cffff40400:15|r" and ns._BGReady().total == 80 and ns._BGReady().left == 15 and ns._BGLiveBar():IsShown(), tostring(live.right:GetText()))
  LEFT = 1; ns._BGLive(); check("une seconde, au singulier", live.lines[1].v:GetText() == "encore 1 seconde")
  -- Fenêtre « Champ de bataille prêt » du jeu ouverte : le temps et tes chiffres passent dans un bandeau collé dessous
  LEFT = 55
  local dlg = MockFrame.new("PVPReadyDialog"); dlg._shown = true
  dlg.GetWidth = function() return 340 end
  local hooks = {}
  dlg.HookScript = function(_, ev, fn) hooks[ev] = fn end
  PVPReadyDialog = dlg
  ns._BGLive()
  local strip = ns._BGReadyStrip()
  check("fenêtre du jeu ouverte : notre compteur se cache, le bandeau la suit", strip ~= nil and strip:IsShown() and not live:IsShown())
  check("bandeau : le temps pour entrer, en or", strip and strip.label:GetText() == "Temps pour entrer" and strip.time:GetText() == "|cffffd1000:55|r", strip and strip.time:GetText())
  check("bandeau : la bordure des fenêtres du jeu, glissé sous la fenêtre", strip and rawget(strip, "look") == "DialogBorderDarkTemplate", strip and tostring(rawget(strip, "look")))
  check("bandeau : tes chiffres ici quand on en a", strip and (#strip.lines == 0 or strip.lines[1]:GetText() ~= ""))
  check("la fenêtre du jeu est suivie à l'ouverture et à la fermeture", type(hooks.OnShow) == "function" and type(hooks.OnHide) == "function")
  LEFT = 12; ns._BGLive()
  check("bandeau : en rouge sous 20 secondes", strip.time:GetText() == "|cffff40400:12|r")
  dlg._shown = false; ns._BGLive()
  check("fenêtre du jeu réduite : le compteur habituel reprend", not strip:IsShown() and live:IsShown() and live.title:GetText() == "Place prête : Bassin Arathi")
  dlg._shown = true; ns:SetConfort("bgReadyDialog", false); ns._BGLive()
  check("réglage coupé : le compteur à part, comme avant", not strip:IsShown() and live:IsShown())
  ns:SetConfort("bgReadyDialog", true); ns._BGLive()
  check("réglage rallumé : de nouveau dans la fenêtre du jeu", strip:IsShown() and not live:IsShown())
  LEFT = 0; ns._BGLive(); check("invitation passée : plus de fenêtre ni de bandeau", ns._BGReady() == nil and not live:IsShown() and not strip:IsShown())
  PVPReadyDialog = nil
  LEFT = 0; ns._BGLive(); check("invitation passée : plus de fenêtre", ns._BGReady() == nil and not live:IsShown())
  LEFT = 40; GetBattlefieldPortExpiration = nil; ns._BGLive(); check("jeu sans ce compteur : rien, sans erreur", ns._BGReady() == nil)
  GetBattlefieldPortExpiration = function() return 60 end
  GetMaxBattlefieldID = function() return 2 end
  GetBattlefieldStatus = function(i) if i == 1 then return "queued", "Bassin Arathi" end return "confirm", "Îles des Sombrelances" end
  ns._BGLive(); check("une file et une place prête : la place passe devant", live.title:GetText() == "Place prête : Îles des Sombrelances" and live.right:GetText() == "|cffffd1001:00|r", tostring(live.title:GetText()))
  GetMaxBattlefieldID = function() return 1 end
  GetBattlefieldStatus = function() return QS, "Bassin Arathi" end
  GetBattlefieldPortExpiration = nil; QS = "queued"; ns._BGLive()
  check("retour en file : la ligne de file revient", live.title:GetText() == "En file : Bassin Arathi", tostring(live.title:GetText()))
end
-- Historique d'avant, d'après les statistiques du jeu (19/12/2026 : « historique d'avant ? »)
GetStatistic = function(id) return ({ [55] = "40", [51] = "25", [1114] = "300", [1496] = "50", [59] = "--" })[id] or "--" end
local L = ns.BGLifetime(529)
check("historique du jeu : batailles, victoires, victoires honorables", L and L.n == 40 and L.w == 25 and L.hk == 300 and L.deaths == 0, L and (L.n .. "/" .. L.w))
check("pas de partie dans le jeu : pas d'historique", ns.BGLifetime(30) == nil)
ns._BGLive()
check("en file : victoires et défaites depuis toujours", live.lines[1]:GetText() == "25 victoires · 15 défaites", live.lines[1]:GetText())
GetStatistic = nil
-- (19/12/2026 : « moyenne notée ne bouge jamais » : à la place proposée, le jeu remet l'attente à zéro)
WAITED = 240000; FireEvent("UPDATE_BATTLEFIELD_STATUS", 1)
WAITED, QS = 0, "confirm"; FireEvent("UPDATE_BATTLEFIELD_STATUS", 1); QS = "none"
list = ns:BGStats(); for _, x in ipairs(list) do if not x.call then by[x.map] = x end end
check("attente notée pour ce champ de bataille", by[529].waitMin and math.abs(by[529].waitMin - 4) < 0.01, by[529].waitMin)
-- En partie : durée et gains depuis l'entrée
enter("Bassin Arathi", 529); NOW = NOW + 300; HONOR, MARKS = HONOR + 150, MARKS + 1
live = ns._BGLive()
check("en partie : durée et honneur gagné", live:IsShown() and live.title:GetText() == "Bassin Arathi" and live.right:GetText():find("^5:00  |cff9a9a9a/ %d+ min|r$") ~= nil and live.lines[1]:GetText() == "Honneur" and live.lines[1].v:GetText() == "+150", tostring(live.right:GetText()) .. " " .. tostring(live.lines[1].v:GetText()))
check("en partie : marques gagnées sur leur ligne, rien à zéro", live.lines[2]:GetText() == "Marques" and live.lines[2].v:GetText() == "+1", live.lines[2]:GetText())
-- Aide pendant la partie ouverte : les gains vont dans sa fenêtre, une seule fenêtre à l'écran (19/12/2026)
check("gains en une ligne pour l'aide", (ns.BGGainsText() or ""):find("^Tes gains : Honneur %+150") ~= nil, ns.BGGainsText())
check("gains compacts pour l'aperçu à l'écran", (ns.BGGainsText(true) or ""):find("^%+150 honneur  ·  %+1 marques") ~= nil, ns.BGGainsText(true))
-- Honneur : la colonne du tableau du jeu, objectifs compris (22/12/2026) ; caché pendant la partie, montré sans être lu
do
  local g, n, un, sec = C_PvP.GetScoreInfo, GetNumBattlefieldScores, UnitName, issecretvalue
  local row = { name = "Moi", honorGained = 420 }
  UnitName = function(u) if u == "player" then return "Moi" end end
  GetNumBattlefieldScores = function() return 1 end; C_PvP.GetScoreInfo = function() return row end
  NOW = NOW + 3
  check("honneur du tableau du jeu, objectifs compris", ns.BGGainsText(true):find("^%+420 honneur") ~= nil, ns.BGGainsText(true))
  local S = setmetatable({}, { __lt = function() error("secret comparé") end }); row.honorGained = S
  issecretvalue = function(v) return v == S end; NOW = NOW + 3
  check("honneur caché : pas de faux chiffre", not ns.BGGainsText(true):find("honneur", 1, true), ns.BGGainsText(true))
  local got; local v = live.lines[1].v; v.SetFormattedText = function(_, f, x) got = f == "+%d" and x end
  ns._BGLive(); check("honneur caché : montré par le compteur", got == S); v.SetFormattedText = nil
  C_PvP.GetScoreInfo, GetNumBattlefieldScores, UnitName, issecretvalue = g, n, un, sec; NOW = NOW + 3
end
local realShown = ns.BGHelperShown
ns.BGHelperShown = function() return true end
ns._BGLive(); check("aide ouverte : le compteur se cache", not live:IsShown())
ns.BGHelperShown = realShown
leave(); ns._BGLive(); check("sorti, plus en file : compteur caché", not live:IsShown())
ns:SetConfort("bgLive", false)
-- Quête de la semaine
local QLOG = {}
C_QuestLog.GetNumQuestLogEntries = function() return #QLOG end
C_QuestLog.GetInfo = function(i) return QLOG[i] end
local COMPLETE = false
C_QuestLog.IsComplete = function() return COMPLETE end
GetQuestLogRewardHonor = function() return 1500 end
ns.CallToArms = function() return { name = "Bassin Arathi", map = 529 } end
ns:SetConfort("bgWeekly", true)
SCREEN = {}
enter("Bassin Arathi", 529)
local function screen(t) for _, m in ipairs(SCREEN or {}) do if tostring(m):find(t, 1, true) then return true end end return false end
check("champ de bataille de la semaine sans la quête : rappel à l'écran", screen("Quête de la semaine pas encore prise"), table.concat(SCREEN or {}, " | "))
leave()
QLOG = { { title = "Appel aux armes : bassin Arathi !", questID = 11339 } }
list = ns:BGStats(); for _, x in ipairs(list) do if not x.call then by[x.map] = x end end
check("quête prise : son honneur compte dans le champ de bataille de la semaine", by[529].weeklyHonor == 1500)
COMPLETE = true; FireEvent("QUEST_LOG_UPDATE")
check("quête prête à rendre : rappel à l'écran", screen("Quête de la semaine prête à rendre"))
ns:ShowHub("home"); ns:ShowHub("pvp"); RunTimers()
L = rows()
check("page : la quête et son état", findRow(L, "sub", "prête à rendre") ~= nil)
ns._PvpOpen("games"); check("vue Mes parties : la semaine", findRow(rows(), "name", "Tes parties") ~= nil); ns._PvpHome()
-- Par heure, file comprise (attente de 4 min notée pour le bassin Arathi)
list = ns:BGStats(); for _, x in ipairs(list) do if not x.call then by[x.map] = x end end
check("file comprise : moins d'honneur à l'heure qu'en partie seule", by[529].honorHQ and by[529].honorHQ < by[529].honorH, tostring(by[529].honorHQ) .. " / " .. tostring(by[529].honorH))
-- Tes chiffres de partie, lus dans le tableau des scores à la fin
function GetNumBattlefieldScores() return 1 end
C_PvP = C_PvP or {}
C_PvP.GetScoreInfo = function() return { name = "Test", killingBlows = 6, honorableKills = 21, deaths = 3, damageDone = 54000, healingDone = 0 } end
play("Bassin Arathi", 529, 14, 500, 100, true)
C_PvP.GetScoreInfo = function() return { name = "Test-Serveur", killingBlows = 2, honorableKills = 9, deaths = 5, damageDone = 30000, healingDone = 2000 } end
play("Goulet des Chanteguerres", 489, 18, 300, 80, false)
local avg, rec, lastG = ns:BGMine()
check("moyenne par partie", avg and avg.n == 2 and avg.kb == 4 and avg.hk == 15 and avg.deaths == 4 and avg.dmg == 42000, avg and (avg.n .. " " .. avg.kb .. " " .. avg.dmg))
check("records et où", rec.kb and rec.kb.v == 6 and rec.kb.map == "Bassin Arathi" and rec.heal.v == 2000)
check("dernière partie : tes chiffres gardés", lastG[1].kb == 2 and lastG[1].deaths == 5 and lastG[1].won == false)
ns:ShowHub("home"); ns._PvpOpen("games"); RunTimers()
L = rows()
check("page : ta moyenne, tes records, tes dernières parties", findRow(L, "name", "Ta moyenne par partie") ~= nil and findRow(L, "name", "Tes records") ~= nil
  and findRow(L, "sub", "Perdue · ") ~= nil, findRow(L, "name", "Ta moyenne par partie") and findRow(L, "name", "Ta moyenne par partie").sub)
check("page : tous les champs de bataille ensemble", findRow(L, "name", "Tous les champs de bataille") ~= nil)
ns._PvpOpen("bg"); check("vue Champs de bataille : tous ensemble, puis chacun", findRow(rows(), "name", "Tous les champs de bataille") ~= nil and findRow(rows(), "name", "Bassin Arathi") ~= nil); ns._PvpHome()
-- Points de rang attendus (100 par victoire hors appel aux armes ; défaite hors appel : jamais relevée)
list = ns:BGStats(); for _, x in ipairs(list) do if not x.call then by[x.map] = x end end
-- (24/12/2026 : les deux parties quittées sans vainqueur lu ne sont ni gagnées ni perdues)
-- (30/12/2026 : ce que rapporte une partie vient d'abord de tes parties notées — ici une victoire à 300 points)
do
  local g, seen = ns.BGGamePoints()
  check("points d'une victoire : ceux de tes parties notées", g.w == 300 and seen.w == true, tostring(g.w))
  check("jamais vu chez toi (défaite pendant l'appel aux armes) : le chiffre relevé, 35", g.lc == 35 and not seen.lc, tostring(g.wc) .. " " .. tostring(g.lc) .. " " .. tostring(g.l))
  check("points attendus : 1 victoire sur 1 résultat connu = les points d'une victoire", by[529].ptsExp and math.abs(by[529].ptsExp - g.w) < 0.01, by[529].ptsExp)
  -- Le chiffre le plus souvent vu l'emporte ; sans partie notée, les chiffres relevés
  local st = ns.db.bgStats[ns.charKey]
  local keep, keepLast = st.seen, st.last
  st.seen, st.last = { w = { [100] = 5, [250] = 1 }, l = { [20] = 2 } }, {}
  g, seen = ns.BGGamePoints()
  check("le chiffre le plus souvent vu l'emporte", g.w == 100 and g.l == 20 and seen.l == true and g.wc == 150, tostring(g.w) .. " " .. tostring(g.l))
  st.seen = {}
  g, seen = ns.BGGamePoints()
  check("aucune partie notée : victoire 100, 150 pendant l'appel ; défaite 35 pendant l'appel, inconnue sinon", g.w == 100 and g.wc == 150 and g.lc == 35 and g.l == nil and next(seen) == nil)
  -- Parties d'avant ce relevé : lues dans les dernières parties gardées
  st.seenFrom = 1000
  st.last = { { map = 529, t = 500, won = true, pts = 120 }, { map = 529, t = 500, won = true, pts = 120 }, { map = 30, t = 500, won = false, pts = 0 }, { map = 489, t = 500, won = false, call = true, pts = 40 }, { map = 489, t = 2000, won = false, pts = 77 } }
  g, seen = ns.BGGamePoints()
  check("parties d'avant : lues dans les dernières parties, Alterac à part, pas deux fois", g.w == 120 and g.lc == 40 and g.l == nil, tostring(g.w) .. " " .. tostring(g.lc) .. " " .. tostring(g.l))
  st.seen, st.last = keep, keepLast
end
check("parties sans résultat : comptées à part", by[529].n == 3 and by[529].known == 1, tostring(by[529].known))
-- Quêtes Field of Honor : reconnues dans le journal, faites comptées
QLOG = { { title = "Field of Honor: Week 1", questID = 90001 } }
COMPLETE = false
local foh = ns:FieldOfHonor()
check("quête Field of Honor reconnue", foh and #foh.list == 1 and foh.list[1].qid == 90001 and not foh.list[1].ready)
QLOG = {}
C_QuestLog.IsQuestFlaggedCompleted = function(q) return q == 90001 end
foh = ns:FieldOfHonor()
check("rendue : comptée comme faite", foh.done == 1 and #foh.list == 0)
ns:ShowHub("home"); ns:ShowHub("pvp"); RunTimers()
check("page : la quête Field of Honor et où la prendre", findRow(rows(), "sub", "Wizzik Dustfizz") ~= nil)
-- Honneur près du plafond : 25 000 sur Forever si le jeu n'en donne pas
HONOR = 23000
C_CurrencyInfo = { GetCurrencyListSize = function() return 1 end, GetCurrencyListInfo = function() return { name = "Honneur", quantity = HONOR, currencyID = 1 } end }
SCREEN = {}
ns._HonorCapCheck()
check("option éteinte : pas d'avertissement", not screen("plafond"))
ns:SetConfort("honorCap", true); ns._HonorCapCheck()
check("près du plafond : avertissement à l'écran", screen("Honneur presque au plafond : 23 000 / 25 000"), table.concat(SCREEN or {}, " | "))
SCREEN = {}; ns._HonorCapCheck()
check("une seule fois tant qu'on reste près du plafond", not screen("plafond"))
ns:ShowHub("home"); ns:ShowHub("pvp"); RunTimers()
check("page : honneur presque au plafond", findRow(rows(), "name", "Honneur presque au plafond") ~= nil)
-- Appel aux armes sur le bassin Arathi : la partie est comptée à part, et c'est elle qui dit ce qu'il rapporte cette semaine
HONOR = 1000; play("Bassin Arathi", 529, 20, 2000, 150, true)
list = ns:BGStats()
local normal, appel
for _, x in ipairs(list) do if x.map == 529 then if x.call then appel = x else normal = x end end end
check("parties d'appel aux armes comptées à part", appel and appel.n == 2 and normal and normal.n == 3 and not normal.call, appel and (appel.n .. " / " .. normal.n))
check("cette semaine : l'appel aux armes compte, la ligne ordinaire passe derrière", appel.current and not normal.current)
check("dernière partie marquée appel aux armes", ns:BGMine() and select(3, ns:BGMine())[1].call == true)
ns:ShowHub("home"); ns:ShowHub("pvp"); RunTimers()
check("page : ligne de l'appel aux armes", findRow(rows(), "name", "Bassin Arathi  pendant l'appel aux armes") ~= nil)
check("aucun message dans la discussion", #(CHAT or {}) == 0)
-- Durée des parties : l'écart quand elles ne se ressemblent pas (21/12/2026)
do
  local last = ns.db.bgStats[ns.CharKey and ns.CharKey() or next(ns.db.bgStats)]
  if not last then for _, v in pairs(ns.db.bgStats) do last = v end end
  local keep = last.last
  last.last = { { map = 7, run = 343 }, { map = 7, run = 1062 }, { map = 7, run = 287 }, { map = 7, run = 461 } }
  check("durées très différentes : de la moyenne, puis l'écart", ns.BGLengthText(7, 9) == "partie moyenne 9 min (5 à 18)", ns.BGLengthText(7, 9))
  last.last = { { map = 7, run = 480 }, { map = 7, run = 500 } }
  check("durées proches : la moyenne", ns.BGLengthText(7, 8.2) == "partie moyenne 8 min", ns.BGLengthText(7, 8.2))
  last.last = keep
  check("moyenne pour l'aide pendant la partie ; aucune partie : rien", ns.BGAverage(529) > 0 and ns.BGAverage(12345) == nil, tostring(ns.BGAverage(529)))
end
if fails > 0 then error(fails .. " échec(s)") end
