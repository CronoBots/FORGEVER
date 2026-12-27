-- Tableau de bord de la guilde (27/12/2026) : trois cartes sous les tuiles de la vue d'ensemble (prochaine sortie,
-- prêts pour le raid, à surveiller), le chat de guilde replié en bas. Les chiffres viennent de ns.GuildBoard().
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
local fails = 0
local function check(label, ok, got) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and got ~= nil) and (" (" .. tostring(got) .. ")") or "")); if not ok then fails = fails + 1 end end
ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN")
for _ = 1, 30 do if #TIMERS == 0 then break end RunTimers() end
local function clean(s) return (tostring(s or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|A.-|a", "")) end
local function alertOf(B, pat) for _, a in ipairs(B.alerts) do if a.text:find(pat) then return a end end end

function GetAddOnMetadata(_, k) if k == "Version" then return "3.15.0" end end
ns:UpdateMyRecord()
local G = ns:GuildDB()
local me = ns.GuildMe()
G.events = {}
G.members["Thrallia-Hurlesang"] = { class = "PRIEST", level = 60, ilvl = 58, spec = "Sacré", ms = "Sacré", ver = "1.0.0", seen = time(), t = time(), att = {} }
G.members["Petithrall-Hurlesang"] = { class = "WARRIOR", level = 42, ilvl = 30, spec = "Armes", main = "Thrallia-Hurlesang", ver = "1.0.0", seen = time(), t = time(), att = {} }

-- Sans sortie : l'officier est invité à en créer une
local B = ns.GuildBoard()
check("moi : officier dans la liste du jeu", ns:IsOfficer())
check("aucune sortie : pas de carte « prochaine », une ligne pour l'officier", B.next == nil and alertOf(B, "Aucune sortie prévue") and alertOf(B, "Aucune sortie prévue").go == "g:events")
local cards = ns.GuildBoardCards()
check("trois cartes", #cards == 3 and cards[1].big == "Aucune sortie prévue" and cards[3].title == "À surveiller", cards[1].big)

-- Une sortie dans deux jours : inscrits par rôle, accès manquant, ma réponse
G.events.mc = { raid = "MC", date = time() + 2 * 86400 + 4 * 3600 + 60, signups = {
  ["Thrallia-Hurlesang"] = { st = "Y" }, ["Sansaddon-Hurlesang"] = { st = "Y" }, ["Petithrall-Hurlesang"] = { st = "N" } } }
B = ns.GuildBoard()
local N = B.next
check("sortie : 2 présents, 1 absent", N and N.yes == 2 and N.no == 1 and N.maybe == 0)
check("rôles des inscrits : la prêtresse soigne, l'inconnu compte en DPS", N.roles.H == 1 and N.roles.D == 1 and N.roles.T == 0)
check("accès : une fiche sans l'harmonisation est signalée, pas un membre sans fiche", N.access == "mc" and N.noAccess == 1, tostring(N.access) .. " / " .. N.noAccess)
check("ligne « sans l'accès » vers la page des accès", alertOf(B, "1 inscrit sans l'accès") and alertOf(B, "1 inscrit sans l'accès").go == "g:att")
check("pas encore répondu : dit, vers les raids", N.mine == nil and alertOf(B, "Pas encore répondu") and alertOf(B, "Pas encore répondu").level == "warn")
check("plus de ligne « aucune sortie »", not alertOf(B, "Aucune sortie"))
cards = ns.GuildBoardCards()
check("carte de la sortie : le raid, le temps restant, les présents", cards[1].big == "MC" and cards[1].lines[1].right == "dans 2 j 4 h" and cards[1].lines[2].right == "2 présents", cards[1].lines[1].right)
check("carte de la sortie : ma réponse en dernier", cards[1].lines[#cards[1].lines].text == "Tu n'as pas répondu")
G.events.mc.signups[me] = { st = "Y" }
B = ns.GuildBoard(); cards = ns.GuildBoardCards()
check("inscrit : plus de rappel, « Tu viens »", not alertOf(B, "Pas encore répondu") and cards[1].lines[#cards[1].lines].text == "Tu viens" and B.next.yes == 3)
G.members["Thrallia-Hurlesang"].att = { mc = true, ony = true }
check("accès obtenu : plus signalé", ns.GuildBoard().next.noAccess == 0 and not alertOf(ns.GuildBoard(), "accès"))

-- Temps restant
check("temps : jours, heures, minutes, en cours", ns._BoardLeft(3 * 86400 + 7200) == "dans 3 j 2 h" and ns._BoardLeft(2 * 3600 + 300) == "dans 2 h 5 min" and ns._BoardLeft(35 * 60) == "dans 35 min" and ns._BoardLeft(-10) == "en cours")
check("nom court d'un accès", ns._BoardAccessName({ name = "Amulette drakefeu (Onyxia)" }) == "Onyxia" and ns._BoardAccessName({ name = "Harmonisation au Cœur du Magma" }) == "Cœur du Magma" and ns._BoardAccessName({ name = "Naxxramas" }) == "Naxxramas")

-- Prêts pour le raid : une personne compte une fois (le reroll de niveau 42 ne compte pas)
local R = B.ready
check("prêts : deux joueurs au niveau 60 avec l'addon", R.n == 2, R.n)
check("prêts : un soigneur, un DPS", R.roles.H == 1 and R.roles.D == 1)
local mine = ns:GuildMembersAndMe()[me]
check("prêts : niveau d'objet moyen des fiches lues", R.ilvl and math.abs(R.ilvl - ((mine.ilvl or 0) > 0 and (mine.ilvl + 58) / 2 or 58)) < 0.01, R.ilvl)
local ony
for _, x in ipairs(ns.GuildBoard().ready.access) do if x.key == "ony" then ony = x end end
check("prêts : accès à Onyxia compté (raid ouvert), sous son nom court", ony and ony.have == 1 and ony.name == "Onyxia", ony and ony.have)
check("prêts : un raid pas encore ouvert n'a pas de ligne", (function() for _, x in ipairs(R.access) do if ns:AttuneState(x.key) ~= "open" then return false end end return true end)())
check("carte « prêts » : rôles en grand, lignes chiffrées", clean(cards[2].big):find("1") and cards[2].lines[1].text == "Niveau d'objet moyen" and cards[2].go == "g:gear")

-- Ancienne version de l'addon : une personne, pas ses deux personnages
check("addon ancien : un membre (son reroll ne compte pas deux fois)", B.oldAddon == 1 and alertOf(B, "1 addon à mettre à jour"), B.oldAddon)

-- Absents depuis longtemps : la liste du jeu donne années, mois, jours, heures
function GetGuildRosterLastOnline(i) if i == 4 then return 0, 2, 3, 0 end return 0, 0, 1, 5 end
local roster = ns:GuildRoster()
check("jours d'absence : 63 pour deux mois et trois jours, 0 en ligne", math.abs(ns.GuildAwayDays(roster["Sansaddon-Hurlesang"]) - 63) < 0.01 and ns.GuildAwayDays(roster["Thrallia-Hurlesang"]) == 0)
B = ns.GuildBoard()
check("absent depuis plus d'un mois : un membre (officier)", B.away == 1 and alertOf(B, "1 absent depuis plus d'un mois"), B.away)
function GetGuildRosterLastOnline() return nil end
check("le jeu ne dit rien : personne n'est compté absent", ns.GuildBoard().away == 0)
GetGuildRosterLastOnline = nil

-- À l'écran : les cartes sous les tuiles, la liste dessous, le chat replié en bas
ns:ShowHub("g:overview"); RunTimers()
local hub, F = WFOHubFrame, ns._BoardFrame
check("cartes affichées sur la vue d'ensemble", F and F:IsShown() and #F.cards == 3 and F.cards[1]:IsShown() and F.cards[3]:IsShown())
check("carte 1 : le raid en grand", F.cards[1].big._text == "MC" and clean(F.cards[1].title._text) == "PROCHAINE SORTIE", F.cards[1].title._text)
local P = hub.craftViews.gchat
check("chat replié au départ : la bande seule, la flèche pour l'ouvrir", not ns._GuildChatOpen() and P:IsShown() and not P.scroll:IsShown() and not P.edit:IsShown() and P.peek:IsShown())
local heads = {}
for _, r in ipairs(hub.rows) do if r._shown and r.isHead then heads[#heads + 1] = clean(r.data.header) end end
check("liste : la composition, sans doublon de la sortie", #heads == 3 and not table.concat(heads, " "):find("Prochaine sortie"), table.concat(heads, " / "))
-- Une ligne d'alerte ouvre sa page
local line
for _, l in ipairs(F.cards[3].lines) do if l._shown and l.d and l.d.go == "g:members" then line = l end end
check("à surveiller : la ligne de l'addon ancien est là", line ~= nil)
if line then line._scripts.OnClick(line, "LeftButton"); RunTimers() end
check("clic sur la ligne : la page des membres", hub.gtab == "members", hub.gtab)
-- (les cartes sont des enfants du chat : cachées avec lui)
check("autre page : le chat et ses cartes cachés", not P:IsShown())
ns:ShowHub("g:overview"); RunTimers()
F.cards[1]._scripts.OnClick(F.cards[1], "LeftButton"); RunTimers()
check("clic sur la carte de la sortie : les raids", hub.gtab == "events", hub.gtab)

-- Ouvrir le chat : le fil et la ligne pour écrire, gardé d'une fois à l'autre
ns:ShowHub("g:overview"); RunTimers()
ns._GuildChatToggle(); RunTimers()
check("chat ouvert : le fil, la ligne pour écrire", ns._GuildChatOpen() and ns.db.gChatOpen == true and P.scroll:IsShown() and P.edit:IsShown() and not P.peek:IsShown() and ns._GuildChatHeight() > 200)
ns._GuildChatToggle(); RunTimers()
check("replié de nouveau", not ns._GuildChatOpen() and ns.db.gChatOpen == nil and not P.scroll:IsShown())

-- Tout va bien : une ligne verte
G.members["Thrallia-Hurlesang"].ver, G.members["Petithrall-Hurlesang"].ver = nil, nil
ns._GuildEnchMissing = function(m) return 0, {}, false end
B = ns.GuildBoard()
print("   alertes restantes : " .. #B.alerts)
for _, a in ipairs(B.alerts) do print("     " .. a.text) end

print(fails == 0 and "=== TOUT EST OK ===" or ("=== " .. fails .. " ÉCHECS ==="))
os.exit(fails == 0 and 0 or 1)
