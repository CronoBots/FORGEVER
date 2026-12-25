-- Derniers manques de l'ancien journal des donjons (20/12/2026, « Il faut tjrs combler avant de passer à autre chose ») :
-- « /wfo donjons brd », bouton Groupe (chercher un groupe, écrire les quêtes), quêtes des autres classes, réputation
-- demandée, masquer un donjon, ordre du joueur.
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
local ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
local fails = 0
local function check(label, ok, why) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why ~= nil) and (" · " .. tostring(why)) or "")); if not ok then fails = fails + 1 end end
-- Commande
check("nom court : brd", ns.InstanceByText("brd") == 1584)
check("nom court : strat (Stratholme vivante)", ns.InstanceByText("strat") == ns._OfaDungeon("stratlive"))
check("bout de nom : « scholo »", ns.InstanceByText("scholo") == 2057)
check("inconnu", ns.InstanceByText("zzzz") == nil)
SlashCmdList.WFOPTIMIZER("donjons brd")
check("/wfo donjons brd : la fiche", WFOHubFrame and WFOHubFrame.page == "instances" and WFOHubFrame.instSel == 1584, WFOHubFrame and WFOHubFrame.instSel)
-- Chercher un groupe
local acts = ns.GroupActivitiesOf(1584)
check("activité de la recherche de groupe", #acts > 0 and acts[1] == 811, acts[1])
C_LFGList = C_LFGList or {}
local searched
C_LFGList.GetActivityInfoTable = function(a) return { categoryID = 2, fullName = "BRD" } end
-- (ordre du jeu : catégorie, deux filtres en nombres, langues, autre camp, filtre avancé, activités ; un mauvais type est refusé)
C_LFGList.Search = function(cat, filter, preferred, lang, cross, adv, ids)
  if type(cat) ~= "number" or type(filter) ~= "number" or type(preferred) ~= "number" or type(ids) ~= "table" then error("mauvais type") end
  searched = { cat, ids }
end
LFGBrowseFrame = MockFrame.new("LFGBrowseFrame"); LFGBrowseFrame._shown = false
SCREEN = {}
check("fenêtre du jeu fermée : on dit de l'ouvrir, rien n'est cherché", ns.SearchGroupFor(1584) and not searched and SCREEN[#SCREEN] and SCREEN[#SCREEN]:find("touche", 1, true), SCREEN[#SCREEN])
LFGBrowseFrame._shown = true; for _, fn in ipairs(LFGBrowseFrame._hooks.OnShow or {}) do fn(LFGBrowseFrame) end; RunTimers()
check("… elle cherche ce donjon dès son ouverture", searched and searched[1] == 2 and searched[2][1] == 811)
searched = nil
check("fenêtre ouverte : tout de suite", ns.SearchGroupFor(1584) and searched and searched[2][1] == 811)
-- Quêtes : réputation demandée, autres classes, ligne pour la discussion
local qs = ns:InstanceQuests(2717, true) -- (Cœur du Magma : Lokhtos)
local thor
for _, q in ipairs(qs) do if q.qid == 6642 then thor = q end end
local realStanding = ns.FactionStanding
ns.FactionStanding = function(_, id) return id == 59 and 3 or 4 end
local txt = thor and ns.QuestRepText(thor)
check("confrérie du thorium : neutre demandé, dit tant qu'il manque", thor and thor.rep and thor.rep.id == 59 and thor.rep.need == 4 and txt and txt:find("neutre", 1, true), txt)
ns.FactionStanding = function() return 4 end
check("… plus rien une fois atteint", thor and ns.QuestRepText(thor) == nil)
ns.FactionStanding = realStanding
local function count(z) local n, o = 0, 0; for _, q in ipairs(ns:InstanceQuests(z, true)) do n = n + 1; if q.otherClass then o = o + 1 end end return n, o end
local n0 = count(1584)
ns.db.questAllClasses = true
local n1, o1 = count(1584)
check("toutes les classes : les quêtes des autres classes en plus", n1 > n0 and o1 == n1 - n0, n0 .. " → " .. n1)
ns.db.questAllClasses = nil
local line = ns.QuestsChatLine(1584)
check("ligne pour la discussion du groupe", line:find("^/p ") and #line <= 255 and line:find("[", 1, true), line)
-- Liste : masquer un donjon, ordre du joueur
local hub = WFOHubFrame
hub.instSel = false; hub.instFilter = "all"; hub.query = ""
ns:ShowHub("instances")
local before = #hub.instOrder
ns.db.instHiddenZ = { [1584] = true }
ns:ShowHub("instances")
local gone = true
for _, z in ipairs(hub.instOrder) do if z == 1584 then gone = false end end
check("donjon masqué : absent de la liste", gone and #hub.instOrder == before - 1, #hub.instOrder)
ns.db.instHiddenZ = nil
hub.instSort = "perso"; ns.db.instPos = { [2057] = 1 }
ns:ShowHub("instances")
check("mon ordre : Scholomance en tête", hub.instOrder[1] == 2057, hub.instOrder[1])
if fails > 0 then error(fails .. " échec(s)") end
print("ATELIER DU JOURNAL OK")
