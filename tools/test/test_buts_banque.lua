-- Un objet resté à la banque (02/01/2027, « mon diamant noir était à la banque, je n'avais pas vu : il faut le signaler quand
-- le joueur n'a pas un objet sur lui alors qu'il doit le rendre à quelqu'un »).
dofile("tools/test/test_drakotan.lua")
local fails = 0
local function check(label, ok, why) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why ~= nil) and (" · " .. tostring(why)) or "")); if not ok then fails = fails + 1 end end
local G = ns.Goals
ns:SetConfort("goals", true)
for i = #G.list(), 1, -1 do table.remove(G.list(), i) end
local BEST = { item = 11647, spell = 0, effect = 2543, stats = { AGI = 8 }, name = "x" }
ns.EnchantAdvice = function() return { { slot = 1, status = "missing", best = BEST } } end
ns.EnchantPick = function(_, x) return x.best end
ns.EnchantMakers = function() return {} end
local BAG, BANK = { [11737] = 1, [11951] = 4, [11563] = 4 }, { [11754] = 1 }
ns.OwnedCount = function(_, id, bags) return (BAG[id] or 0) + (bags and 0 or BANK[id] or 0) end
local MAP, FACTION = 1428, "Horde"
C_QuestLog.IsQuestFlaggedCompleted = function() return true end
C_Map.GetBestMapForUnit = function() return MAP end
C_Map.GetPlayerMapPosition = function() return { x = 0.5, y = 0.5 } end
UnitFactionGroup = function() return FACTION end
G.add("ench", 1)
local g = G.list()[1]
local function read() G.forget(); return G.steps(g) end
local function byItem(o, id) for _, s in ipairs(o.steps) do if s.item == id then return s end end end
local function screen() G.forget(); ns._GoalsScreen.redraw(); local t = {}; for _, b in ipairs(ns._GoalsScreen.blocks or {}) do for _, l in ipairs(b.lines) do if l:IsShown() then t[#t + 1] = l:GetText() end end end return table.concat(t, "|") end
local function diamond() return byItem(read(), 11754) end

-- 1) Le cas vu en jeu : tout dans les sacs, sauf le diamant noir
for _, f in ipairs({ "Horde", "Alliance" }) do
  FACTION = f
  local o = read(); local now = o.steps[o.now]
  check(f .. " : le diamant n'est plus coché, c'est l'étape en cours", not diamond().done and now.item == 11754 and now.cur == 0, now.text)
  check(f .. " : « à la banque », et la flèche y mène", now.where == "À la banque : prends-le" and o.at and o.at.label == "Banque", now.where)
  local b = ns.NearestService("banque"); check(f .. " : la banque la plus proche, de ton camp", b and o.at.map == b.map and o.at.x == b.x)
  check(f .. " : la livraison vient après", o.steps[#o.steps].text:find("Mathredis", 1, true) ~= nil and o.now < #o.steps)
end
FACTION = "Horde"
-- 2) Repris à la banque : coché, direction la livraison
BAG[11754], BANK[11754] = 1, nil
local o = read(); check("repris : coché, on va livrer", diamond().done and o.steps[o.now].text:find("Mathredis", 1, true) ~= nil)
-- 3) Il manque encore autre chose : c'est dit, sans dérouter
BAG[11754], BANK[11754], BAG[11737] = nil, 1, nil
o = read(); check("il manque aussi le libram : d'abord lui", o.steps[o.now].item == 11737, o.steps[o.now].text)
check("… mais le diamant n'est pas coché et le dit", not diamond().done and diamond().where:find("banque", 1, true) ~= nil)
-- 4) Tu passes dans une ville qui a une banque : c'est le moment
local bank = ns.NearestService("banque"); MAP = bank.map
o = read(); check("dans une ville avec banque : tout de suite", o.steps[o.now].item == 11754, o.steps[o.now].text)
MAP = 1428; BAG[11737] = 1
-- 5) Une partie dans les sacs, le reste à la banque
BAG[11951], BANK[11951] = 1, 3
o = read(); local r = byItem(o, 11951); check("une partie : 1/4, prends-en 3", r.cur == 1 and r.need == 4 and r.where == "À la banque : prends-en 3", r.where)
BAG[11951], BANK[11951] = 1, 2
r = byItem(read(), 11951); check("même avec la banque il en manque : à récolter d'abord", r.cur == 3 and not r.bank, r.cur)
BAG[11951], BANK[11951] = 4, nil
-- 6) Option coupée : comme avant
ns:SetConfort("goalsBank", false); check("option coupée : coché comme avant", diamond().done == true); ns:SetConfort("goalsBank", true)
check("rallumée", not diamond().done)
check("à l'écran : la ligne est là", screen():find("À la banque", 1, true) ~= nil or not ns._GoalsScreen.blocks, screen())
-- 7) Devant le personnage
local SAID = {}
local notice = ns.Notice; ns.Notice = function(t) SAID[#SAID + 1] = t end
local ASK = { { "Diamant noir", 1, 11754 }, { "Libram de voracité", 1, 11737 }, { "Tubercule de navetille", 4, 11951 } }
GetNumQuestItems = function() return #ASK end
GetQuestItemInfo = function(_, i) local a = ASK[i]; return a[1], 1, a[2], 1, true, a[3] end
FireEvent("QUEST_PROGRESS"); check("devant lui : « Resté à la banque : Diamant noir », rien d'autre", #SAID == 1 and SAID[1] == "Resté à la banque : Diamant noir", SAID[1])
BAG[11951], BANK[11951] = 1, 9; FireEvent("QUEST_PROGRESS"); check("avec le nombre à prendre", SAID[2] == "Resté à la banque : Diamant noir, 3 × Tubercule de navetille", SAID[2])
BAG[11951], BAG[11754] = 4, 1; FireEvent("QUEST_PROGRESS"); check("tout est dans les sacs : rien", #SAID == 2)
BAG[11754], BANK[11754] = nil, nil; FireEvent("QUEST_PROGRESS"); check("tu ne l'as nulle part : rien", #SAID == 2)
BANK[11754] = 1; ns:SetConfort("goalsBank", false); FireEvent("QUEST_PROGRESS"); check("option coupée : rien", #SAID == 2); ns:SetConfort("goalsBank", true)
ns.Notice = notice
-- 8) Une réputation : ce qui se rend d'abord pris à la banque
local steps = {}
ns.RepTurnIns = function() return { { quest = 1, pts = 50, item = 14047, n = 20, have = true, at = { map = 1454, x = 50, y = 50, label = "Rashona" } } } end
BANK[14047] = 60
G.repSteps(steps, 76, 8); local rep = { steps = steps }; G.fetch(rep, {})
local i = rep.now; check("réputation : 20 à prendre à la banque avant de rendre", i and steps[i].bank == 20 and tostring(steps[i + 1].text):find("Rends", 1, true) ~= nil, i)
BAG[14047] = 20; steps = {}; G.repSteps(steps, 76, 8); rep = { steps = steps }; G.fetch(rep, {})
check("réputation : dans les sacs, rien à prendre", rep.now == nil)
-- 9) Une recette, un livre : « dans tes sacs » seulement s'ils y sont
BANK[999] = 1; local st = G.fromBank(999)
check("recette à la banque : on va l'y prendre", st and st.at.label == "Banque" and st.where:find("banque", 1, true) ~= nil)
BAG[999] = 1; check("dans les sacs : rien à prendre", G.fromBank(999) == nil)
-- 10) Un plan de métier : toutes les matières sont là, mais à la banque
local act = { title = "40 × Bandage", bank = true, mats = { { id = 14047, need = 40, have = 60 }, { id = 2589, need = 5, have = 5 } }, button = {} }
BAG[2589], BAG[14047], BANK[14047] = 5, 0, 60
ns._PlanNow = function() return act, { line = 129, to = 300, steps = {} }, 250 end
local p = { kind = "prof", id = 129 }; local po = G.steps(p)
check("plan : 40 étoffes à prendre à la banque, rien d'autre", po.steps[po.now].item == 14047 and po.steps[po.now].bank == 40 and po.at.label == "Banque", po.steps[po.now].text)
-- 11) Sans banque connue, sans nom : pas d'erreur
local near = ns.NearestService; ns.NearestService = function() end
MAP = 1428; BAG[11754] = nil; BANK[11754] = 1; o = read(); check("banque inconnue : dit quand même", o.steps[o.now].where == "À la banque : prends-le")
ns.NearestService = near
-- 12) Ce que ça coûte
local t0 = os.clock(); for _ = 1, 2000 do G.fetch({ steps = { { item = 11754, need = 1, cur = 1, done = true }, { text = "x" } } }, g) end
print(string.format("  %.3f ms par objectif", (os.clock() - t0) * 1000 / 2000))
print(fails == 0 and "BANQUE : OK" or ("BANQUE : " .. fails .. " défaut(s)"))
if fails > 0 then os.exit(1) end
