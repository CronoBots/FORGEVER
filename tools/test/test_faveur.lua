-- Calculateur de faveurs (lot C2) : objectif libre, prix qui montent avec la quantité achetée, « Sans mes caisses »,
-- caisses comparées (nombre et total), ce qui vient de tes sacs, âge des prix, guide (étapes et paliers)
dofile("tools/test/test_drakotan.lua")
local fails = 0
local function check(label, ok, extra) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and extra ~= nil) and (" : " .. tostring(extra)) or "")); if not ok then fails = fails + 1 end end
local DONE, OWN, P, T = { [98247] = true }, {}, {}, {}
C_QuestLog = C_QuestLog or {}
C_QuestLog.IsQuestFlaggedCompleted = function(q) return DONE[q] == true end
FireEvent("PLAYER_LOGIN"); RunTimers(); RunTimers()
function ns:OwnedCount(id) return OWN[id] or 0 end
function ns:AHPrice(id) return P[id] end
ns.AHPriceInfo = function(_, id) if P[id] then return P[id], T[id] or time() end end
local DEPTH = {}
function ns:AHDepth(id) if DEPTH[id] then return DEPTH[id], time() end end
local level = 60; UnitLevel = function() return level end

-- Plantes d'apprenti (248682, 5 faveurs) : la caisse 100, son lot le moins cher 10 mages royales (785) à 40
P[248682], P[785] = 100, 40
local plan = ns:FavorPlan(20)
check("sans paliers lus : un prix pour tous (4 caisses, 2000)", plan.crates == 4 and plan.cost == 2000, plan.cost)
-- Paliers : 15 mages royales à 40, puis 20 à 60, puis plus rien
DEPTH[785] = { { p = 40, n = 15 }, { p = 60, n = 20 } }
plan = ns:FavorPlan(15)
check("15 faveurs : 30 mages royales, 15 à 40 puis 15 à 60", plan.crates == 3 and plan.spend[785] == 15 * 40 + 15 * 60 and plan.max[785] == 60, plan.spend[785])
check("prix monté noté : jusqu'à 60 l'unité", plan.max[785] == 60)
plan = ns:FavorPlan(100, false, 60, { only = 248682 })
check("seule cette caisse : l'hôtel des ventes n'a pas assez de mages royales (35) au-delà de 3 caisses", plan.crates == 3 and plan.short and plan.thin[785], plan.crates)
-- Ce que tu as déjà : d'abord ; « Sans mes caisses » : tout à acheter
OWN[248682], OWN[785] = 1, 10
plan = ns:FavorPlan(5)
check("caisse et lot dans tes sacs : rien à payer, notés « de tes sacs »", plan.cost == 0 and plan.own[248682] == 1 and plan.own[785] == 10 and next(plan.buy) == nil)
plan = ns:FavorPlan(5, false, 60, { noOwn = true })
check("sans mes caisses : la caisse et son lot achetés", plan.cost == 500 and plan.buy[248682] == 1 and plan.buy[785] == 10 and next(plan.own) == nil, plan.cost)
OWN[248682], OWN[785] = nil, nil

-- Toutes les caisses comparées
local cmp = ns:FavorCompare(20, false, 60)
local herbs
for _, c in ipairs(cmp) do if c.id == 248682 then herbs = c end end
check("comparaison : plantes d'apprenti, 3 caisses possibles (pas assez en vente), total et prix de la première", herbs and herbs.n == 3 and herbs.short and herbs.cost == 100 * 3 + 15 * 40 + 15 * 60 and herbs.each == 500, herbs and herbs.cost)
check("la moins chère par faveur d'abord, les caisses sans prix à la fin", cmp[1].per and cmp[#cmp].per == nil)

-- Page : objectif libre, sections, âge des prix
local shown
local env = ns.HubEnv
local oldShow = env.showRows
env.showRows = function(list, empty) shown = list; return oldShow(list, empty) end
ns:ShowHub("crates")
local f = WFOHubFrame
f.crateView = "plan"
local me = ns.ConfortChar()
me.favorGoal = 15
T[785] = time() - 3 * 86400
OWN[2447] = 3
ns:ShowHub("crates"); f = WFOHubFrame
local function headers() local t = {}; for _, r in ipairs(shown) do if r.header then t[#t + 1] = r.header .. " " .. r.count end end return table.concat(t, " | ") end
local function row(key) for _, r in ipairs(shown) do if r.key == key then return r end end end
check("objectif libre 15 : 3 caisses", headers():find("Caisses à rendre 3", 1, true), headers())
check("à acheter : le prix monte, « jusqu'à » le dit, avec l'âge du prix", row("buy:785") and row("buy:785").sub:find("jusqu'à", 1, true) and row("buy:785").sub:find("il y a 3 j", 1, true), row("buy:785") and row("buy:785").sub)
check("sous-titre : prix lus il y a 3 jours", tostring(f.pageSub:GetText()):find("il y a 3 j", 1, true), f.pageSub:GetText())
check("toutes les caisses comparées", headers():find("Toutes les caisses comparées", 1, true) and row("cmp:248682") and row("cmp:248682").right ~= "", headers())
-- L'objectif se choisit librement
local asked
local realAsk = ns.Ask
ns.Ask = function(o) asked = o end
local btn
for _, b in ipairs(f.toolButtons or {}) do if b:IsShown() and tostring(b.text and b.text._text or ""):find("Objectif", 1, true) then btn = b end end
if btn then PickChoice(btn, "Autre nombre") end
check("« Autre nombre… » demande un nombre", asked and tostring(asked.text):find("Combien de faveurs", 1, true), btn and "question absente" or "bouton absent")
if asked then asked.onAccept("1234") end
ns.Ask = realAsk
check("objectif gardé : 1234", me.favorGoal == 1234, me.favorGoal)
me.favorGoal = 5
-- Sans mes caisses : ce qui vient des sacs n'est plus compté
OWN[248682], OWN[785] = 1, 10
ns:ShowHub("crates")
check("avec tes sacs : « Déjà dans tes sacs »", headers():find("Déjà dans tes sacs 2", 1, true), headers())
me.favorNoOwn = true
ns:ShowHub("crates")
check("sans mes caisses : tout à acheter, plus rien « de tes sacs »", not headers():find("Déjà dans tes sacs", 1, true) and headers():find("À acheter 2", 1, true), headers())
me.favorNoOwn = nil
OWN[248682], OWN[785] = nil, nil

-- Guide
f.crateView = "guide"
ns:ShowHub("crates")
check("guide : 5 étapes, l'endroit où rendre, 9 paliers", headers():find("Les étapes 5", 1, true) and row("step:desk") and headers():find("Ce que rapporte chaque caisse 9", 1, true), headers())
check("palier artisan vert : +40, niveau 35", row("tier:4:2") and row("tier:4:2").right == "+40" and tostring(row("tier:4:2").right2):find("35", 1, true), row("tier:4:2") and row("tier:4:2").right)
f.crateView = false

-- Vitesse : objectif le plus haut, avec la comparaison, chaque objet à prix connu et lu palier par palier
for _, id in ipairs(ns:CrateItems("crates")) do P[id] = P[id] or 50 + id % 37; DEPTH[id] = DEPTH[id] or { { p = P[id], n = 40 }, { p = P[id] * 2, n = 200 }, { p = P[id] * 3, n = 400 } } end
local t0 = os.clock()
ns:FavorCompare(6000, false, 60)
local dt = os.clock() - t0
print(string.format("  comparaison pour 6000 faveurs : %.0f ms", dt * 1000))
check("comparaison pour 6000 faveurs : moins de 300 ms hors jeu", dt < 0.3, dt)
t0 = os.clock()
local big = ns:FavorPlan(6000, false, 60)
dt = os.clock() - t0
print(string.format("  plan pour 6000 faveurs : %.0f ms, %d caisses", dt * 1000, big.crates))
check("plan pour 6000 faveurs : moins de 300 ms hors jeu", dt < 0.3 and big.favor >= 6000, dt)

print(fails == 0 and "FAVEUR OK" or (fails .. " échec(s)"))
os.exit(fails == 0 and 0 or 1)
