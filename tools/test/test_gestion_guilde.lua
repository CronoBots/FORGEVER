-- Page « Gestion » de la guilde (27/12/2026) : une vue de la page Membres. Absents depuis plus d'un mois, ce qui manque
-- pour les raids, une annonce de recrutement à copier (jamais envoyée).
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
local fails = 0
local function check(label, ok, got) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and got ~= nil) and (" (" .. tostring(got) .. ")") or "")); if not ok then fails = fails + 1 end end
local SAID = 0
C_ChatInfo = C_ChatInfo or {}
C_ChatInfo.SendChatMessage = function() SAID = SAID + 1 end
ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN")
for _ = 1, 30 do if #TIMERS == 0 then break end RunTimers() end
LOCALIZED_CLASS_NAMES_MALE = { WARRIOR = "Guerrier", PALADIN = "Paladin", HUNTER = "Chasseur", ROGUE = "Voleur", PRIEST = "Prêtre", SHAMAN = "Chaman", MAGE = "Mage", WARLOCK = "Démoniste", DRUID = "Druide" }
ns:UpdateMyRecord()
local G = ns:GuildDB()
G.members["Thrallia-Hurlesang"] = { class = "PRIEST", level = 60, ilvl = 58, spec = "Sacré", ms = "Sacré", seen = time(), t = time(), att = {} }
G.members["Petithrall-Hurlesang"] = { class = "WARRIOR", level = 42, ilvl = 30, spec = "Armes", main = "Thrallia-Hurlesang", seen = time(), t = time(), att = {} }

check("durées : jours, mois, ans", ns.AwayText(12.4) == "12 jours" and ns.AwayText(1) == "1 jour" and ns.AwayText(63) == "2 mois" and ns.AwayText(365) == "1 an" and ns.AwayText(800) == "2 ans")

-- Le jeu ne dit rien des dernières connexions : la page le dit, personne n'est compté absent
local M = ns.GuildManage()
check("dernières connexions inconnues : personne d'absent", M.known == false and #M.away == 0)

-- Sansaddon : deux mois ; le reroll de Thrallia : trois mois, mais Thrallia est en ligne
function GetGuildRosterLastOnline(i) if i == 4 then return 0, 2, 3, 0 end if i == 3 then return 0, 3, 0, 0 end return 0, 0, 1, 5 end
M = ns.GuildManage()
check("absents : un seul (63 jours), le reroll d'un joueur présent ne compte pas", M.known and #M.away == 1 and M.away[1].name == "Sansaddon-Hurlesang" and math.abs(M.away[1].days - 63) < 0.01, #M.away)
-- Sans fiche, le même reroll compte seul
G.members["Petithrall-Hurlesang"].main = nil
M = ns.GuildManage()
check("sans lien avec un principal : le personnage absent compte, le plus ancien d'abord", #M.away == 2 and M.away[1].name == "Petithrall-Hurlesang" and M.away[2].name == "Sansaddon-Hurlesang")
G.members["Petithrall-Hurlesang"].main = "Thrallia-Hurlesang"

-- Recrutement : rôles des joueurs prêts, classes rares au niveau 60
M = ns.GuildManage()
check("prêts : deux joueurs, un soigneur et un DPS", M.ready == 2 and M.roles.H == 1 and M.roles.D == 1 and math.abs(M.share.H - 50) < 0.01)
local lack = {}
for _, x in ipairs(M.lacking) do lack[x.class] = x.n end
check("classes rares : aucune ou une seule au niveau 60 (le mage de niveau 58 ne compte pas)", lack.MAGE == 0 and lack.DRUID == 0 and lack.HUNTER == 1 and lack.PRIEST == 1, lack.MAGE)
check("petite guilde : pas de rôle « cherché » avant cinq joueurs prêts", #M.wanted == 0)
local ad = ns.GuildRecruitText(M)
print("   " .. ad)
check("annonce : la guilde, les classes par leur nom, qui chuchoter", ad:find("recrute pour ses raids", 1, true) and ad:find("Druide", 1, true) and ad:find("Mage", 1, true) and ad:find("Chuchote Drakotan", 1, true) and not ad:find("DRUID", 1, true))
check("annonce : tient dans un message de discussion", #ad <= 255, #ad)
-- Cinq joueurs prêts sans tank : cherché
local real = ns.GuildBoard
ns.GuildBoard = function() return { ready = { n = 10, roles = { T = 0, H = 3, D = 7 } } } end
M = ns.GuildManage()
check("dix joueurs, aucun tank : les tanks sont cherchés, pas les soigneurs (30 %)", #M.wanted == 1 and M.wanted[1] == "T")
check("annonce : « tanks »", ns.GuildRecruitText(M):find("tanks", 1, true) ~= nil)
ns.GuildBoard = real

-- La page : une vue de « Membres », sous son titre
ns:ShowHub("g:manage"); RunTimers()
local hub = WFOHubFrame
check("page ouverte : Gestion, sous l'entrée Membres", hub.page == "guild" and hub.gtab == "manage" and hub.pageTitle._text == "Gestion de la guilde", hub.pageTitle._text)
local heads, rows = {}, {}
for _, r in ipairs(hub.rows) do if r._shown and r.data then if r.isHead then heads[#heads + 1] = r.data.header else rows[r.data.key or r.data.title] = r end end end
check("trois parties : absents, recrutement, raids", #heads == 3 and heads[1] == "Absents depuis plus d'un mois" and heads[2]:find("^Recrutement") and heads[3] == "Raids de la semaine", table.concat(heads, " / "))
local away = rows["mg:away:Sansaddon-Hurlesang"]
check("ligne d'un absent : depuis quand", away and away.data.right == "2 mois" and away.data.sub:find("Niv 58", 1, true) ~= nil)
away._scripts.OnClick(away, "LeftButton"); RunTimers()
check("clic : sa fiche", hub.gtab == "members" and hub.gMember == "Sansaddon-Hurlesang", tostring(hub.gMember))
ns:ShowHub("g:manage"); RunTimers()
rows = {}
for _, r in ipairs(hub.rows) do if r._shown and r.data and not r.isHead then rows[r.data.key or r.data.title] = r end end
local shownTitle, shownText
local realShow = ns.ShowText
ns.ShowText = function(_, title, _, str) shownTitle, shownText = title, str end
rows["mg:ad"]._scripts.OnClick(rows["mg:ad"], "LeftButton")
check("annonce : ouverte dans la fenêtre de texte, rien d'envoyé", shownTitle == "Annonce de recrutement" and shownText == ns.GuildRecruitText() and SAID == 0)
ns.ShowText = realShow
rows["mg:free"]._scripts.OnClick(rows["mg:free"], "LeftButton"); RunTimers()
check("« Qui est encore libre » : la page des raids", hub.gtab == "events", hub.gtab)

-- Le choix « Voir » de la page Membres y mène ; le tableau de bord aussi
ns:ShowHub("g:members"); RunTimers()
check("page Membres : toujours là", hub.gtab == "members")
check("« Gestion » parmi les vues de Membres", ns.PageOn("g:manage") == true)
local alert
for _, a in ipairs(ns.GuildBoard().alerts) do if a.text:find("absent", 1, true) then alert = a end end
check("tableau de bord : la ligne des absents ouvre la Gestion", alert and alert.go == "g:manage")

print(fails == 0 and "=== TOUT EST OK ===" or ("=== " .. fails .. " ÉCHECS ==="))
os.exit(fails == 0 and 0 or 1)
