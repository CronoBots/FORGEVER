-- Harmonisations : progression étape par étape (Horde), quête du journal, étapes dans n'importe quel ordre,
-- fiche de guilde avec les étapes (16e champ) et compatibilité avec une fiche 3.4 (15 champs)
dofile("tools/test/wowmock.lua")
PLAYER = { class = "WARRIOR", level = 60, faction = "Horde", name = "Drakotan" }
-- Onyxia (Horde) : 8 premières étapes faites, puis l'épreuve « Axtroz » (4e des épreuves) faite avant les autres ;
-- « Clairvoyant » dans le journal ; clé ombreforge : 1re étape faite ; Cœur du Magma fait
local DONE = { [4903] = true, [4941] = true, [4974] = true, [6566] = true, [6567] = true, [6568] = true, [6569] = true, [6570] = true,
  [6585] = true, [3801] = true, [7848] = true }
local INLOG = { [6582] = true }
C_QuestLog.IsQuestFlaggedCompleted = function(id) return DONE[id] or false end
C_QuestLog.IsOnQuest = function(id) return INLOG[id] or false end
function GetItemCount() return 0 end
local ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()

local fails = 0
local function check(label, ok) print((ok and "OK     " or "ÉCHEC  ") .. label); if not ok then fails = fails + 1 end end
local function att(key) for _, a in ipairs(ns.ATTUNEMENTS) do if a.key == key then return a end end end

-- Ordre des accès : il sert d'index dans les messages de guilde, il ne doit pas changer
local order = {}
for _, a in ipairs(ns.ATTUNEMENTS) do order[#order + 1] = a.key end
check("ordre des accès inchangé, nouveaux à la suite (" .. table.concat(order, ",") .. ")",
  table.concat(order, ",") == "brd,dm,strat,scholo,ubrs,mc,ony,bwl,naxx,aqual,dalkey,sceptre,sac,celebras,scarlet,daltome,barrow")
-- Sceptre de Celebras (12/12/2026) : 2 étapes, les deux camps, Maraudon toujours ouvert
local cel = att("celebras")
check("sceptre de Celebras : 2 étapes, 7044 puis 7046", #ns:AttuneSteps(cel) == 2 and ns:AttuneSteps(cel)[1].q[1] == 7044 and ns:AttuneSteps(cel)[2].q[1] == 7046)
check("sceptre de Celebras : montré", ns.AttuneForMe(cel) and ns:AttuneState("celebras") == "open")

local p = ns:AttuneProgress(att("ony"))
check("Onyxia : chaîne Horde de 14 étapes", p.total == 14 and p.steps[1].step.q[1] == 4903)
check("Onyxia : 1 à 8 faites", p.steps[1].state == "done" and p.steps[8].state == "done")
check("Onyxia : épreuve Axtroz faite seule (n'importe quel ordre)", p.steps[12].state == "done" and p.steps[10].state == "todo" and p.steps[11].state == "todo")
check("Onyxia : Clairvoyant dans le journal", p.steps[9].state == "log")
check("Onyxia : étape suivante = Clairvoyant (9)", p.next == 9)
check("Onyxia : pas terminée", not p.done)
local pb = ns:AttuneProgress(att("brd"))
check("clé ombreforge : 1 / 2", pb.reached == 1 and pb.next == 2 and not pb.done)
check("Cœur du Magma : terminé", ns:AttuneProgress(att("mc")).done)
check("Stratholme : une étape, la clé sur Barthilas, pas possédée", ns:AttuneProgress(att("strat")).total == 1 and not ns:AttuneProgress(att("strat")).done)
PLAYER.faction = "Alliance"
check("Onyxia côté Alliance : 16 étapes", ns:AttuneProgress(att("ony")).total == 16)
check("Scholomance côté Alliance : 1re étape « Nettoyer le passage »", ns:AttuneSteps(att("scholo"))[1].q[1] == 5092)
-- Numéros prouvés par l'API (réputation Hurlevent / Fossoyeuse, texte Arbington / Dithers)
local sa = ns:AttuneSteps(att("scholo"))
check("Scholomance Alliance : 5097, 5533, 5801, 5505", sa[2].q[1] == 5097 and sa[3].q[1] == 5533 and sa[6].q[1] == 5801 and sa[8].q[1] == 5505 and #sa[8].q == 1)
PLAYER.faction = "Horde"
check("Scholomance côté Horde : 1re étape « Diversions écarlates »", ns:AttuneSteps(att("scholo"))[1].q[1] == 5096)
local sh = ns:AttuneSteps(att("scholo"))
check("Scholomance Horde : 5098, 838, 5802, 5511", sh[2].q[1] == 5098 and sh[3].q[1] == 838 and sh[6].q[1] == 5802 and sh[8].q[1] == 5511 and #sh[8].q == 1)
-- Une quête Alliance terminée ne fait pas avancer un personnage Horde
DONE[5533] = true
check("Horde : la version Alliance (5533) ne compte pas", ns:AttuneProgress(att("scholo")).count == 0)
DONE[5533] = nil

-- Ajouts du 12/12/2026 : Quintessence aquatique, clé des égouts de Dalaran (Horde), sceptre, sac de couchage
local pq = ns:AttuneProgress(att("aqual"))
check("Quintessence : 12 étapes, les deux premières dans n'importe quel ordre", pq.total == 12 and pq.steps[1].step.par and pq.steps[2].step.par and pq.next == 1)
DONE[6805] = true
pq = ns:AttuneProgress(att("aqual"))
check("Quintessence : « Tempêtes » faite seule, « Eau empoisonnée » reste à faire", pq.steps[2].state == "done" and pq.steps[1].state == "todo" and pq.next == 1)
DONE[6805] = nil
check("Quintessence : montrée quand le Cœur du Magma l'est", ns:AttuneState("aqual") == ns:AttuneState("mc"))
local dk = att("dalkey")
check("clé des égouts : 5 étapes côté Horde, montrée avec la Cité de Dalaran", #ns:AttuneSteps(dk) == 5 and ns.AttuneForMe(dk) and ns:AttuneState("dalkey") ~= "closed" or ns:InstanceOpen(16544) == false)
check("clé des égouts : titre du jeu, sinon l'anglais en attendant", ns.AttStepName(ns:AttuneSteps(dk)[2]) ~= nil and ns.AttStepName(ns:AttuneSteps(dk)[1]) == "L'invasion de la prison")
check("sceptre : 30 étapes, caché tant qu'Ahn'Qiraj n'est pas annoncé", ns:AttuneProgress(att("sceptre")).total == 30 and ns:AttuneState("sceptre") == "closed")
check("sac de couchage : 6 étapes, 1re quête de la Horde (79007)", ns:AttuneSteps(att("sac"))[1].q[1] == 79007 and #ns:AttuneSteps(att("sac")) == 6)
PLAYER.faction = "Alliance"
check("Alliance : clé des égouts montrée aussi, 2 étapes (92432, 92458)", ns.AttuneForMe(dk) and #ns:AttuneSteps(dk) == 2 and ns:AttuneSteps(dk)[2].q[1] == 92458)
check("Alliance : sac de couchage, 1re quête 79008", ns:AttuneSteps(att("sac"))[1].q[1] == 79008)
PLAYER.faction = "Horde"
local BAGK = { [277507] = 1 }
local OLDGIC = GetItemCount
GetItemCount = function(id) return BAGK[id] or 0 end
local OLDCGIC = C_Item.GetItemCount
C_Item.GetItemCount = function(id) return BAGK[id] or 0 end
check("clé des égouts dans le sac : accès fait", ns:AttuneProgress(dk).done)
GetItemCount, C_Item.GetItemCount = OLDGIC, OLDCGIC
check("clé des égouts plus dans le sac (utilisée) : l'accès compte encore", ns:AttuneProgress(dk).done and ns.ConfortChar().keysHad[277507])
ns.ConfortChar().keysHad = nil

-- Étapes sans quête (22/12/2026) : objet à obtenir, réputation à atteindre, étape facultative
do
  local BAGS, REPS = {}, {}
  local oldC, oldG, oldR = C_Item.GetItemCount, GetItemCount, ns.FactionStanding
  C_Item.GetItemCount = function(id) return BAGS[id] or 0 end
  GetItemCount = C_Item.GetItemCount
  function ns:FactionStanding(id) return REPS[id] end
  local tome = att("daltome")
  local t = ns:AttuneProgress(tome)
  check("Tome de Dalaran : 2 étapes, le Tome noir d'abord", t.total == 2 and t.next == 1 and t.steps[1].step.item == 276561)
  BAGS[276561] = 1; ns:AttuneItems(); BAGS[276561] = nil
  t = ns:AttuneProgress(tome)
  check("Tome noir ramassé puis utilisé : l'étape reste faite", t.next == 2 and t.steps[1].state == "done" and not t.done)
  BAGS[275989] = 1
  check("Tome de Dalaran en sac : terminé", ns:AttuneProgress(tome).done)
  check("Clé écarlate : à prendre, puis obtenue", ns:AttuneProgress(att("scarlet")).next == 1)
  BAGS[7146] = 1
  check("Clé écarlate obtenue", ns:AttuneProgress(att("scarlet")).done)
  BAGS[277178] = 1
  local b = ns:AttuneProgress(att("barrow"))
  check("Broche : un éclat du milieu ne coche pas les autres", b.count == 1 and b.steps[4].state == "done" and b.next == 1)
  check("Naxxramas : la réputation d'abord", ns:AttuneProgress(att("naxx")).next == 1)
  REPS[529] = 6
  check("Naxxramas : honoré, reste la quête", ns:AttuneProgress(att("naxx")).next == 2)
  REPS[749] = 7
  local h = ns:AttuneProgress(att("aqual"))
  check("réputation gagnée hors de la chaîne : les quêtes d'avant restent à faire", h.count == 1 and h.steps[5].state == "done" and h.steps[3].state == "todo")
  DONE[6824] = true
  local q = ns:AttuneProgress(att("aqual"))
  check("Quintessence terminée, la récompense facultative reste à prendre", q.done and not q.next and q.steps[12].state == "todo" and q.steps[8].state == "done")
  DONE[6824] = nil; DONE[8599] = true
  local s = ns:AttuneProgress(att("sceptre"))
  check("Sceptre : une étape facultative faite ne coche rien d'autre", s.count == 1 and s.next == 1)
  DONE[8599] = nil
  -- Page : chaque étape sans quête se montre, avec son infobulle, sans erreur
  BAGS = {}; ns.ConfortChar().keysHad = nil; REPS[529], REPS[749] = 5, 5
  ns:ShowHub("attune")
    ns:ShowHub("attune")
  check("entrée du Donjon d'Ombrecroc connue", (ns.InstanceEntrance(209)) == 1421)
  local seenTip, seenRep, went = false, false, nil
  local OLDGO = ns.GoTo; ns.GoTo = function(m) went = m; return true end
  -- (raids pas encore ouverts : montrés ici pour le contrôle)
  local oldState = ns.AttuneState; function ns:AttuneState() return "open" end
  -- (la liste ne dessine que les lignes visibles : une seule suite dépliée à la fois)
  for _, key in ipairs({ "scarlet", "aqual", "barrow", "daltome", "naxx", "dm" }) do
  for _, a in ipairs(ns.ATTUNEMENTS) do WFOHubFrame.attOpen[a.key] = a.key == key end
  ns:ShowHub("attune")
  for _, r in ipairs(WFOHubFrame.rows) do
    local d = r._shown and r.data
    if d and d.tipLines and type(d.tipLines) == "function" then d.tipLines() end
    if d and d.key == "att:scarlet:1" then
      local txt = table.concat(d.tipLines(), "|"); seenTip = txt:find("Armurerie", 1, true) and d.tip == "Objet à obtenir"; d.onClick()
    elseif d and d.key == "att:aqual:5" then
      seenRep = d.tip == "Réputation à atteindre" and table.concat(d.tipLines(), "|"):find("Ta réputation : amical", 1, true) end
  end
  end
  ns.GoTo, ns.AttuneState = OLDGO, oldState
  check("page : la Clé écarlate, son infobulle et son repère", seenTip and went == 1420, went)
  check("page : réputation à atteindre, avec la tienne", seenRep)
  WFOHubFrame.attOpen = {}
  C_Item.GetItemCount, GetItemCount, ns.FactionStanding = oldC, oldG, oldR
  ns.ConfortChar().keysHad = nil
end

-- Fiche : étapes dans le 16e champ, relues par un autre membre
local rec = ns:UpdateMyRecord()
check("fiche : Onyxia = 9 étapes faites (8 + Axtroz), clé ombreforge = 1", rec.attStep.ony == 9 and rec.attStep.brd == 1)
check("fiche : chaîne des étapes", ns.AttStepString(rec) == "1,0,0,0,0,1,9,0,1,1,0,0,0,0,0,0,0", ns.AttStepString(rec))
SENT = {}
ns:GuildBroadcastMe(0); RunTimers()
local out = {}
for _, m in ipairs(SENT) do out[#out + 1] = m[2] end
local realName = UnitName
UnitName = function(u) if u == "player" then return "Thrallia" end return realName(u) end
ns.db.guild = nil
for _, m in ipairs(out) do ns:OnGuildMessage("WFOG", m, "GUILD", "Drakotan-Hurlesang") end
RunTimers()
local m = ns:GuildDB().members["Drakotan-Hurlesang"]
check("fiche reçue : étapes relues (Onyxia 9)", m and m.attStep and m.attStep.ony == 9 and m.attStep.brd == 1)
check("fiche reçue : accès « fait » inchangés (Cœur du Magma)", m and m.att and m.att.mc == true and m.att.ony == false)
-- Fiche d'une version 3.4 (15 champs, sans étapes) : toujours lue
local old = "1~P~Petithrall-Hurlesang^WARRIOR^Orc^58^Guerrier – Armes^D^55.0^40^Drakotan-Hurlesang^000001000^000000000000000000000^^" .. (os.time() - 5) .. "^3.4.0^"
ns:OnGuildMessage("WFOG", old, "GUILD", "Drakotan-Hurlesang")
local m2 = ns:GuildDB().members["Petithrall-Hurlesang"]
check("fiche 3.4 sans étapes acceptée", m2 ~= nil and m2.att.mc == true and m2.attStep == nil)
-- Étapes malformées ou trop grandes : bornées
local bad = "1~P~Drakotan-Hurlesang^WARRIOR^Orc^60^x^D^60.0^70^^000000000^000000000000000000000^^" .. (os.time() + 1) .. "^3.5.0^^1,0,0,0,0,1,999,0,0"
ns:OnGuildMessage("WFOG", bad, "GUILD", "Drakotan-Hurlesang")
m = ns:GuildDB().members["Drakotan-Hurlesang"]
check("étape trop grande bornée à la longueur de la chaîne", m.attStep.ony == 16)
UnitName = realName
ns.db.guild = nil

-- Pages : Harmonisations (Onyxia dépliée car commencée) et Guilde → Accès
ns:ShowHub("attune")
local rows, steps, firstSub = 0, 0, nil
for _, r in ipairs(WFOHubFrame.rows) do
  if r._shown then
    rows = rows + 1
    if r.data.key and r.data.key:match("^att:ony:%d+$") then steps = steps + 1 end
    if r.data.key == "att:ony" then firstSub = r.sub._text end
  end
end
check("page Harmonisations : Onyxia dépliée (14 étapes affichées)", steps == 14)
print("   " .. tostring(firstSub))
check("sous-titre Onyxia : étape suivante citée", firstSub and firstSub:find("L'épreuve des crânes, Clairvoyant", 1, true) ~= nil)
-- Un seul bouton, plus de filtre : clés et raids ensemble, « Tout replier » / « Tout déplier » selon ce qui est ouvert
local function attRows()
  local n, seen = 0, {}
  for _, r in ipairs(WFOHubFrame.rows) do if r._shown and r.data then n = n + 1; seen[r.data.key or ""] = true end end
  return n, seen
end
local function attTools()
  local t = {}
  for _, b in ipairs(WFOHubFrame.toolButtons) do if b:IsShown() then t[#t + 1] = b.text:GetText() end end
  return table.concat(t, " | ")
end
local tool = WFOHubFrame.toolButtons[1]
if attTools() == "Tout replier" then tool._scripts.OnClick(tool) end
local folded, seen = attRows()
check("tout replié : un seul bouton « Tout déplier », Onyxia toujours dans la liste", attTools() == "Tout déplier" and seen["att:ony"] == true)
tool._scripts.OnClick(tool)
local unfolded = attRows()
check("« Tout déplier » : les étapes s'affichent, le bouton devient « Tout replier »", unfolded > folded and attTools() == "Tout replier")
ns:ShowHub("guild"); WFOHubFrame.gtab = "att"; ns:ShowHub("guild")
local attRow
for _, r in ipairs(WFOHubFrame.rows) do if r._shown and not r.isHead and type(r.name._text) == "string" and r.name._text:find("Onyxia", 1, true) then attRow = r end end
print("   " .. tostring(attRow and attRow.sub._text))
-- (avant l'ouverture des raids, la ligne commence par « Ouvre le 10/12 · toi : … » ; depuis le 10/12/2026 à 0 h 01,
-- heure de Paris, « Toi : … » vient en tête, avec sa majuscule)
check("Guilde → Accès : ton étape affichée", attRow and attRow.sub._text:lower():find("toi : 9/14", 1, true) ~= nil)
-- 29/12/2026, capture : « ne suit pas l'évolution en direct ? j'ai déjà tué Clairvoyant mais pas encore ramené la
-- quête » : l'étape du journal dont l'objectif est accompli est dite « à rendre », et la page suit le journal
do
  local function clean(s) return (tostring(s or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
  local function stepSub()
    for _, r in ipairs(WFOHubFrame.rows) do
      if r._shown and r.data and clean(r.name._text):find("L'épreuve des crânes, Clairvoyant", 1, true) and not (r.data.key or ""):find("^att:ony$") then return clean(r.sub._text) end
    end
  end
  local function step() for _, x in ipairs(ns:AttuneProgress(att("ony")).steps) do if x.state == "log" then return x end end end
  WFOHubFrame.attOpen.ony = true
  ns:ShowHub("attune")
  check("quête prise, objectif pas encore fait : « Dans ton journal »", step() and step().ready == false and (stepSub() or ""):find("Dans ton journal", 1, true) ~= nil)
  local ready = false
  C_QuestLog.IsComplete = function(id) return id == 6582 and ready end
  C_QuestLog.ReadyForTurnIn = function() error("absent") end
  ready = true
  local draws, keepRefresh = 0, ns.RefreshHub
  ns.RefreshHub = function(self, ...) draws = draws + 1; return keepRefresh(self, ...) end
  FireEvent("QUEST_LOG_UPDATE"); RunTimers()
  check("le journal change : la page est redessinée toute seule", draws >= 1)
  check("objectif accompli : l'étape dit « à rendre »", step() and step().ready == true and (stepSub() or ""):find("Objectif accompli : à rendre", 1, true) ~= nil, stepSub())
  ns:ShowHub("gear"); draws = 0
  FireEvent("QUEST_LOG_UPDATE"); RunTimers()
  check("autre page affichée : rien n'est redessiné", draws == 0)
  ns.RefreshHub = keepRefresh
  C_QuestLog.IsComplete = function() return false end
  check("objectif plus accompli : « Dans ton journal » revient", step() and step().ready == false)
end
-- Quête rendue : l'étape avance et la fiche est republiée
DONE[6582] = true; INLOG[6582] = nil
SENT = {}
ns:AttuneChanged(); RunTimers()
local republished = false
for _, s in ipairs(SENT) do if s[2]:find("~P~", 1, true) or s[2]:find("~M~", 1, true) then republished = true end end
check("quête rendue : fiche republiée pour la guilde", republished)
-- Set de donjon : la suite de quêtes de Deliana ou de Mokvar, à part des accès (ns.ATTUNEMENTS garde son ordre)
ns:ShowHub("attune")
local S = ns.DungeonSet()
check("set de donjon : 29 étapes, celles du guerrier de la Horde", #S.steps == 29 and S.steps[1].q[1] == 8920 and #S.steps[1].q == 2 and S.steps[1].q[2] == 84162 and S.steps[8].q[1] == 8944 and S.steps[17].q[1] == 9022 and S.steps[29].q[1] == 9013)
check("amulette : Grisesabots à gauche, Isalien à droite pour un guerrier", S.steps[21].q[1] == 8966 and S.steps[24].q[1] == 8990 and S.steps[23].q[1] == 8985)
check("toujours à part des accès de la guilde", #ns.ATTUNEMENTS == 17)
local function setRows() local t = {}; for _, r in ipairs(WFOHubFrame.rows) do if r._shown and r.data and r.data.key and r.data.key:find("^att:set05") then t[r.data.key] = r end end return t end
check("page : une ligne de plus, repliée tant que rien n'est commencé", setRows()["att:set05"] ~= nil)
local BAG = { [22381] = 7, [16203] = 4 }
local OLDCOUNT = C_Item.GetItemCount
C_Item.GetItemCount = function(id) return BAG[id] or 0 end
DONE[8920], INLOG[8923] = true, true
WFOHubFrame.attOpen.set05 = true; ns:ShowHub("attune")
local p05 = ns:AttuneProgress(S)
check("première étape faite, la suivante est dans le journal", p05.next == 2 and p05.steps[2].state == "log" and not p05.done)
local need, gold, cost, all = ns:SetShopping(p05)
local miss = {}; for _, b in ipairs(need) do miss[b[1]] = (miss[b[1]] or 0) + b[2] end
check("liste d'avance : ce qui manque vraiment", miss[16006] == 1 and not miss[16203] and miss[12810] == 20 and miss[20520] == 4 and not miss[21982])
check("or des quêtes qui restent : 200 po", gold == 2000000, gold)
check("ligne « À préparer d'avance »", setRows()["att:set05:buy"] ~= nil and setRows()["att:set05:3"] ~= nil)
check("objets comptés sur l'étape", (setRows()["att:set05:3"].sub._text or ""):find("4/4") ~= nil, setRows()["att:set05:3"].sub._text)
local went; local GO = ns.GoTo; ns.GoTo = function(m, x, y) went = m; return true end
setRows()["att:set05:3"]._scripts.OnClick(setRows()["att:set05:3"], "LeftButton"); ns.GoTo = GO
check("clic : repère chez Mux", went == 1446, went)
check("clic droit : rien à corriger à la main", setRows()["att:set05"].data.onRightClick == nil)
DONE[9013] = true; check("dernière quête faite : tout est vert", ns:AttuneProgress(S).done); DONE[9013], DONE[8920], INLOG[8923] = nil, nil, nil
PLAYER.faction, PLAYER.class = "Alliance", "PALADIN"
S = ns.DungeonSet(); check("paladin de l'Alliance : ses propres quêtes", S.steps[1].q[1] == 8908 and S.steps[21].q[1] == 8969 and S.steps[24].q[1] == 8989 and S.steps[1].bring[1][1] == 21928)
PLAYER.faction, PLAYER.class = "Horde", "WARRIOR"
C_Item.GetItemCount = OLDCOUNT
print(fails == 0 and "HARMONISATIONS OK" or ("ÉCHEC : " .. fails .. " contrôle(s)"))
