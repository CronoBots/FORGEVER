-- OneForAll en entier (12/12/2026), troisième lot : réputations (factions, intendants, récompenses par rang), familiers
-- (familles, techniques, bêtes, rares, maîtres, alerte par technique), quêtes de classe et chaînes spéciales, détail des
-- personnages (lieu, repos, équipement, réputations), cacher ou oublier un personnage.
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Test" }
-- Réputation : Aube d'argent honoré, le reste inconnu (neutre, 0)
local STAND = { [529] = { 6, 3000, 12000 } }
C_Reputation = C_Reputation or {}
C_Reputation.GetFactionDataByID = function(id)
  local s = STAND[id] or { 4, 0, 3000 }
  return { name = "Faction" .. id, reaction = s[1], currentStanding = s[2], currentReactionThreshold = 0, nextReactionThreshold = s[3] }
end
local DONE = {}
C_QuestLog.IsQuestFlaggedCompleted = function(id) return DONE[id] == true end
C_QuestLog.IsOnQuest = function() return false end
function UnitXP() return 1000 end
function UnitXPMax() return 8000 end
function GetXPExhaustion() return 2000 end
function IsResting() return true end
function GetSubZoneText() return "Auberge" end
ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
for _, k in ipairs({ "questShareSync", "charDetail" }) do ns:SetConfort(k, true) end; RunTimers() -- (nouveautés, coupées au départ)
local fails = 0
local function check(label, ok, why) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why ~= nil) and (" · " .. tostring(why)) or "")); if not ok then fails = fails + 1 end end
local function rows()
  local out = {}
  for _, d in ipairs(WFOHubFrame.list or {}) do out[#out + 1] = d end
  return out
end
local function find(pred) for _, d in ipairs(rows()) do if pred(d) then return d end end end
ns:ShowHub("chars"); RunTimers()
local hub = WFOHubFrame

-- Réputations
check("catalogue : des factions", #ns.REP_CATALOG > 20, #ns.REP_CATALOG)
local cat = ns:RepCatalog()
local alliance
for _, f in ipairs(cat) do if f.side == "A" then alliance = f end end
check("faction de l'autre camp : cachée", alliance == nil)
local recipes = ns:RepCatalog("r")
check("filtre recettes : moins de factions", #recipes > 0 and #recipes < #cat, #recipes .. " / " .. #cat)
ns:ShowHub("reps")
local ad = find(function(d) return d.key == "rep:529" end)
check("Aube d'argent : rang honoré et progression", ad and ad.right:find("Honoré", 1, true) and ad.right:find("3 000 / 12 000", 1, true), ad and ad.right)
check("rangée dans « Tes factions »", find(function(d) return d.header == "Tes factions" end) ~= nil)
check("faction jamais vue : à part", find(function(d) return d.header == "Pas encore rencontrées" end) ~= nil)
ad.onClick(); RunTimers()
local vendor = find(function(d) return d.indent and d.right == "Repère" end)
check("intendant : un repère", vendor ~= nil and vendor.onClick ~= nil)
local placed
local goTo = ns.GoTo
ns.GoTo = function(map, x, y, label) placed = { map, x, y, label }; return true end
if vendor then vendor.onClick() end
check("repère posé chez l'intendant", placed and placed[1] and placed[2] > 0, placed and placed[1])
ns.GoTo = goTo
local reached = find(function(d) return d.id and d.indent and d.right == "Honoré" end)
local notYet = find(function(d) return d.id and d.indent and d.right == "Révéré" end)
check("récompense d'un rang atteint : en vert", reached and reached.rightColor[1] < 0.5, reached and reached.id)
check("récompense d'un rang à atteindre : en gris", notYet and notYet.rightColor[1] > 0.5, notYet and notYet.id)

-- Familiers (aucun sort connu au départ)
ns.TrainerKnown = function() return false end
check("familles, techniques, rares, maîtres", #ns.PET_FAMILIES >= 19 and #ns.PET_ABILITIES >= 30 and #ns.PET_RARES > 20 and #ns.PET_TRAINERS > 10)
ns._PetsView.view = "fam"; ns:ShowHub("pets")
local bat = find(function(d) return d.key == "pf:Bat" end)
check("famille : rôle, régime, bonus", bat and bat.sub:find("Attaque", 1, true) and bat.sub:find("+7 %", 1, true) and bat.sub:find("Champignons", 1, true), bat and bat.sub)
local bear = find(function(d) return d.key == "pf:Bear" end)
check("ours : seul à avoir une technique", bear and bear.right2 and bear.right2:find("Seule", 1, true), bear and bear.right2)
bat.onClick(); RunTimers()
check("famille ouverte : ses bêtes avec le niveau", find(function(d) return d.indent and d.sub and d.sub:find("Niveau 6%-7") end) ~= nil)
ns._PetsView.view = "abi"; ns._PetsView.open = "a:Bite"; ns:ShowHub("pets")
local bite = find(function(d) return d.key == "pa:Bite" end)
check("technique : pas apprise", bite and bite.right:find("pas apprise", 1, true), bite and bite.right)
local alert = find(function(d) return d.title == "Alerte en croisant une bête qui l'enseigne" end)
check("alerte de la technique : oui", alert and alert.right == "oui")
alert.onClick()
check("alerte coupée pour Morsure", ns.PetAlertIgnored("Bite") == true)
check("Dérobade sans alerte au départ", ns.PetAlertIgnored("Cower") == true)
local r1 = find(function(d) return d.title == "Rang 1" end)
check("rang : niveau et points d'apprentissage", r1 and r1.sub:find("points d'apprentissage", 1, true), r1 and r1.sub)
check("rang : bêtes qui l'enseignent", find(function(d) return d.indent == 48 end) ~= nil)
r1.onRightClick()
check("clic droit : rang marqué connu", ns.PetSpellKnown(17254) == true)
ns:ShowHub("pets")
bite = find(function(d) return d.key == "pa:Bite" end)
check("technique : rang 1 / 8", bite and bite.right:find("1 / 8", 1, true), bite and bite.right)
ns._PetsView.view = "beast"; ns._PetsView.open = nil; ns:ShowHub("pets")
local humar = find(function(d) return d.beast and d.beast.id == 5828 end)
check("rare : vitesse d'attaque", humar and humar.beast.speed == 1.3, humar and humar.beast.speed)
ns._PetsView.view = "trainer"; ns:ShowHub("pets")
local trainers = 0
for _, d in ipairs(rows()) do if d.title then trainers = trainers + 1 end end
check("maîtres : ceux de ton camp seulement", trainers > 0 and trainers < #ns.PET_TRAINERS, trainers)

-- Quêtes de classe (chasseur orc : Apprivoiser une bête)
ns:ShowHub("cquests")
local tame = find(function(d) return d.key == "cq:HUNTER:1" end)
check("étape : quêtes pour ta race", tame and tame.right:find("0 / ", 1, true), tame and tame.right)
local st = ns:ClassMilestone(ns.CLASS_QUESTS.HUNTER[1], { 2 })
check("orc : seulement les quêtes de sa race", #st.quests > 0 and #st.quests < 10, #st.quests)
for _, i in ipairs(st.quests) do DONE[i.id] = true end
ns:ShowHub("cquests")
tame = find(function(d) return d.key == "cq:HUNTER:1" end)
check("toutes faites : terminé", tame and tame.right == "terminé", tame and tame.right)
local q1 = st.quests[1]
DONE = {}
local st2 = ns:ClassMilestone(ns.CLASS_QUESTS.HUNTER[1], { 2 })
check("prochaine quête : la première sans prérequis", st2.next and #st2.next.pre1 == 0 and #st2.next.preAll == 0, st2.next and st2.next.id)
ns._ClassQuestsView.class = "PALADIN"; ns:ShowHub("cquests")
check("autre classe : ses étapes", find(function(d) return d.key == "cq:PALADIN:1" end) ~= nil)
check("chaîne paladin spéciale", find(function(d) return d.titleItem == 267369 end) ~= nil)
ns._ClassQuestsView.class = "HUNTER"; ns:ShowHub("cquests")
check("chaîne spéciale de ton camp", find(function(d) return d.titleItem == 211527 end) ~= nil)
check("chaîne paladin : pas pour un chasseur", find(function(d) return d.titleItem == 267369 end) == nil)

-- Détail des personnages
ns:SaveCharDetail()
local m = ns.CharDetail(ns.charKey)
check("détail gardé : lieu, repos, réputations", m and m.zone and m.sub == "Auberge" and m.resting and m.rested == 2000 and m.reps[529] == 6, m and m.zone)
-- À la déconnexion, le client répond 0 sur 0 et « pas à l'auberge » : seule l'heure est notée
local oX, oM, oE, oR = UnitXP, UnitXPMax, GetXPExhaustion, IsResting
UnitXP, UnitXPMax, GetXPExhaustion, IsResting = function() return 0 end, function() return 0 end, function() return 0 end, function() return false end
local t0 = m.t; m.t = t0 - 50
FireEvent("PLAYER_LOGOUT")
check("déconnexion : expérience et repos gardés, heure notée", m.xpMax == 8000 and m.rested == 2000 and m.resting == true and m.t >= t0, m.xpMax)
UnitXP, UnitXPMax, GetXPExhaustion, IsResting = oX, oM, oE, oR
local est = ns.RestedNow({ xp = 0, xpMax = 8000, rested = 0, resting = true, level = 30, t = time() - 8 * 3600 })
check("repos estimé : 5 % d'un niveau par 8 h à l'auberge", est and math.abs(est - 400) < 1, est)
local capped = ns.RestedNow({ xp = 0, xpMax = 8000, rested = 0, resting = true, level = 30, t = time() - 1000 * 3600 })
check("repos estimé : 150 % au plus", capped == 12000, capped)
local outside = ns.RestedNow({ xp = 0, xpMax = 8000, rested = 0, resting = false, level = 30, t = time() - 8 * 3600 })
check("hors auberge : le quart", outside and math.abs(outside - 100) < 1, outside)
-- Un autre personnage
ns.db.chars["Alt Nom-"] = { class = "MAGE", level = 30, spec = "Feu", ilvl = 30, pct = 50, t = time() - 86400 }
ns.db.charMore["Alt Nom-"] = { level = 30, xp = 0, xpMax = 8000, rested = 0, resting = true, t = time() - 16 * 3600, zone = "Orgrimmar", reps = {}, gear = {} }
ns.db.inv = ns.db.inv or {}
ns.db.inv["Alt Nom-"] = { bags = { [2589] = 5 }, bank = {}, money = 12345 }
ns:ShowHub("chars")
local alt = find(function(d) return d.key == "char:Alt Nom-" end)
check("autre personnage dans la liste", alt ~= nil)
alt.onClick()
check("détail : lieu", find(function(d) return d.key == "cplace" and d.title == "Orgrimmar" end) ~= nil)
check("détail : repos estimé", find(function(d) return d.key == "cxp" and d.sub:find("estimé", 1, true) end) ~= nil)
ns.HideChar("Alt Nom-", "perm")
ns:ShowHub("chars")
check("caché : plus dans la liste", find(function(d) return d.key == "char:Alt Nom-" end) == nil)
ns._CharsView.hidden = true; ns:ShowHub("chars")
check("persos cachés : on le retrouve", find(function(d) return d.key == "char:Alt Nom-" end) ~= nil)
ns._CharsView.hidden = false
ns.HideChar(ns.charKey, "perm")
check("le perso joué ne se cache pas", ns.CharHidden(ns.charKey) == nil)
ns.HideChar("Alt Nom-", "login")
ns:ForgetChar("Alt Nom-")
check("oublié : plus rien de lui", ns.db.chars["Alt Nom-"] == nil and ns.db.inv["Alt Nom-"] == nil and ns.db.charMore["Alt Nom-"] == nil and ns.CharHidden("Alt Nom-") == nil)

-- Détail des persos : se coupe
ns:SetConfort("charDetail", false)
ns.db.charMore[ns.charKey].t = 1
ns._SaveCharDetailThrottled(true)
check("détail coupé : plus rien de gardé", ns.db.charMore[ns.charKey].t == 1)
ns:SetConfort("charDetail", true)

-- Partage de quêtes : quêtes faites dites au groupe, entendues d'un équipier, « Tout partager »
local zone
for z, list in pairs(ns.INST_QUESTS or {}) do if #list > 2 then zone = z; break end end
local q1, q2 = tonumber(ns.INST_QUESTS[zone][1]:match("^(%d+)|")), tonumber(ns.INST_QUESTS[zone][2]:match("^(%d+)|"))
IsInGroup = function() return true end
IsInRaid = function() return false end
GetNumSubgroupMembers = function() return 1 end
UnitIsConnected = function() return true end
local oldUN = UnitName
UnitName = function(u) if u == "party1" then return "Bob", "Durand" end return oldUN(u) end
local sent = {}
C_ChatInfo.SendAddonMessage = function(prefix, text, ch) sent[#sent + 1] = { prefix, text, ch }; return true end
DONE[q1] = true
ns._ConfortShareSay(zone, 1)
check("quêtes faites dites au groupe (message invisible)", sent[1] and sent[1][1] == "WFOQ" and sent[1][2] == "1~D~" .. zone .. "~" .. q1 and sent[1][3] == "PARTY", sent[1] and sent[1][2])
ns:SetConfort("questShareSync", false)
sent = {}
ns._ConfortShareSay(zone, 2)
check("synchro coupée : rien d'envoyé", #sent == 0)
ns:SetConfort("questShareSync", true)
check("message d'un équipier : lu", ns._ConfortShareHeard("1~D~" .. zone .. "~" .. q2, "Bob-Royaume") == true)
local sh = ns._ConfortShare
check("son équipier l'a déjà rendue : plus proposée", sh.blocked[q2] and sh.blocked[q2]["Bob Durand"] and sh.replies[q2]["Bob Durand"] == "déjà faite")
check("message d'un inconnu : ignoré", ns._ConfortShareHeard("1~D~" .. zone .. "~" .. q2, "Inconnu-Royaume") == nil)
local pushed = 0
QuestLogPushQuest = function() pushed = pushed + 1 end
sh.list = { { id = q1, who = {} }, { id = q2, who = {} } }
sh.pushed = {}
ns.ShareNextQuest(); ns.ShareNextQuest()
check("Tout partager : une quête par clic", pushed == 2 and sh.pushed[q1] and sh.pushed[q2], pushed)
ns.ShareNextQuest()
check("toutes proposées : on repart du début", pushed == 2 and not next(sh.pushed))
UnitName = oldUN

-- Interrupteurs : chaque page d'un sujet se masque dans Réglages › Menu
local row = ns.ConfortRow("page:reps")
check("Réputations : interrupteur dans le menu", row and row.parent == "page:chars" and row.get() == true)
row.set(false)
check("Réputations masquée", ns.db.hiddenPages.reps == true and row.get() == false)
row.set(true)
check("questShareSync et charDetail ont un réglage", ns.ConfortRow("questShareSync") and ns.ConfortRow("charDetail"))

print(fails == 0 and "ONEFORALL PERSOS OK" or ("ONEFORALL PERSOS : " .. fails .. " échec(s)"))
if fails > 0 then os.exit(1) end
