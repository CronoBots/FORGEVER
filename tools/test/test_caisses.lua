-- Caisses détournées et commissions d'artisan : données, lot le moins cher, commission déjà faite, infobulles, page, prix à lire
dofile("tools/test/test_drakotan.lua")
local fails = 0
local function check(label, ok, extra) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and extra ~= nil) and (" : " .. tostring(extra)) or "")); if not ok then fails = fails + 1 end end
local DONE, OWN, P = {}, {}, {}
C_QuestLog = C_QuestLog or {}
C_QuestLog.IsQuestFlaggedCompleted = function(q) return DONE[q] == true end
local oldCur = C_CurrencyInfo and C_CurrencyInfo.GetCurrencyInfo
C_CurrencyInfo = C_CurrencyInfo or {}
C_CurrencyInfo.GetCurrencyInfo = function(id) if id == 3402 then return { quantity = 47, iconFileID = 135725 } end return oldCur and oldCur(id) end
FireEvent("PLAYER_LOGIN"); RunTimers(); RunTimers()
for _, k in ipairs({ "crateTip" }) do ns:SetConfort(k, true) end; RunTimers() -- (nouveautés, coupées au départ)
function ns:OwnedCount(id) return OWN[id] or 0 end
function ns:AHPrice(id) return P[id] end
local level = 60; UnitLevel = function() return level end

-- Données
local nc, nw = 0, 0
for _ in ns.CRATES:gmatch("%d+=%d%d:") do nc = nc + 1 end
for _ in ns.WRITS:gmatch("%d+=%d:%d+:") do nw = nw + 1 end
check("30 caisses, 150 commissions", nc == 30 and nw == 150, nc .. "/" .. nw)
local herbs, parts = ns.CrateOf(248682), ns.CrateOf(248713)
check("plantes d'apprenti : cinq lots, 5 faveurs, 2 pa 50", #herbs.lots == 5 and herbs.favor == 5 and herbs.money == 250)
check("composants d'artisan : 40 faveurs, niveau 35", parts.favor == 40 and parts.level == 35)
check("nom de la caisse", ns.CrateName(herbs) == "Plantes d'apprenti", ns.CrateName(herbs))
local known = 0
for id in pairs((function() local t = {}; for w in ns.WRITS:gmatch("(%d+)=") do t[tonumber(w)] = true end return t end)()) do if ns.RecipeSpellOfItem(ns.WritOf(id).item) then known = known + 1 end end
check("presque tous les objets demandés ont une recette connue", known >= 140, known)
check("200 balles dures pour leur commission", ns.WritOf(264037).n == 200 and ns.WritOf(264037).item == 8069)

-- Le lot le moins cher
P[2447], P[765], P[2449], P[785] = 100, 30, 90, 40 -- 20, 20, 10, 10 : 2000, 600, 900, 400
local c = ns:CrateCost(248682)
check("le moins cher : 10 mages royales", c.best.item == 785 and c.best.cost == 400, c.best.item)
check("coût par faveur", c.per == 80, c.per)
check("le lot sans prix passe à la fin", c.lots[5].item == 2450 and c.lots[5].cost == nil)
OWN[2447] = 25
c = ns:CrateCost(248682)
check("un lot déjà dans les sacs", c.ready and c.ready.item == 2447 and c.ready.buy == 0)
check("aucun prix : pas de meilleur lot", ns:CrateCost(248713).best == nil)
local l = ns:CrateList()
check("la moins chère par faveur d'abord, sans prix à la fin", l[1].per and l[1].per <= (l[2].per or 1e9) and l[30].per == nil)

-- Commissions
P[7922] = 50000; P[264068] = 10000
local w = ns:WritCost(264068)
check("objet et commission comptés", w.cost == 60000 and w.paper == 10000, w.cost)
OWN[264068] = 1
check("commission dans les sacs : plus à payer", ns:WritCost(264068).cost == 50000)
DONE[94268] = true
check("déjà faite : la quête le dit", ns:WritDone(264068) and ns:WritCost(264068).done)
check("les autres non", not ns:WritDone(264069))
check("ses prix ne sont plus lus", (function() for _, id in ipairs(ns:CrateItems("writs")) do if id == 7922 then return false end end return #ns:CrateItems("writs") >= 140 end)(), #ns:CrateItems("writs"))

-- Infobulles
local function tip(id)
  local t, head = {}, 0
  local T = { AddLine = function(_, s) t[#t + 1] = s end, AddDoubleLine = function(_, a, b) t[#t + 1] = a .. " > " .. b end }
  for _, fn in ipairs(ns.TOOLTIP_EXTRA) do pcall(fn, T, id, "item:" .. id, function() head = head + 1 end) end
  return (table.concat(t, "\n"):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")), head
end
local t, h = tip(248682)
check("caisse : faveurs et lot le moins cher", t:find("Faveurs marchandes > +5", 1, true) and t:find("Le moins cher 10 × ", 1, true) and h >= 1, t)
check("caisse : le lot que tu as déjà", t:find("déjà dans tes sacs", 1, true), t)
check("commission déjà faite", tip(264068):find("Déjà faite par ce personnage", 1, true), (tip(264068)))
DONE[94268] = nil
t = tip(264068)
check("commission à faire : réputation et objet", t:find("+225", 1, true) and t:find("À fournir 1 × ", 1, true), t)
ns:SetConfort("crateTip", false)
check("réglage coupé : rien", tip(264068) == "", (tip(264068)))
ns:SetConfort("crateTip", true)
check("un autre objet : rien", tip(7922):find("Réputation", 1, true) == nil)

-- Page
local function rows() local t = {}; for _, r in ipairs(WFOHubFrame.lastRows or {}) do t[#t + 1] = r end return t end
local shown
local env = ns.HubEnv
local oldShow = env.showRows
env.showRows = function(list, empty) shown = list; return oldShow(list, empty) end
level = 22
ns:ShowHub("crates"); local f = WFOHubFrame
local function headers() local t = {}; for _, r in ipairs(shown) do if r.header then t[#t + 1] = r.header .. " " .. r.count end end return table.concat(t, " | ") end
check("titre", f.pageTitle:GetText() == "Caisses et commissions", f.pageTitle:GetText())
check("caisses : à remplir, sans prix, plus tard", headers():find("Les moins chères à remplir", 1, true) and headers():find("Prix à lire", 1, true) and headers():find("Plus tard 8", 1, true), headers())
OWN[248682] = 2
ns:ShowHub("crates")
local first = shown[2]
check("la tienne en tête, prête à remplir", shown[1].header == "Dans tes sacs" and first.title == "2 × Plantes d'apprenti" and first.right == "Prête à remplir", first and first.title .. " / " .. tostring(first.right))
check("tous ses lots au survol", #first.tipLines == 7, #first.tipLines)
local sought; function ns:SearchAH(id) sought = id end
first.onClick()
check("clic : cherche le moins cher", sought == 785, sought)
f.crateView = "writs"; DONE[94268] = true
ns:ShowHub("crates")
check("commissions : 149 à faire", (function() local n = 0; for _, r in ipairs(shown) do if not r.header then n = n + 1 end end return n end)() == 149, headers())
f.writMine = true
ns:ShowHub("crates")
check("que je sais fabriquer : moins", #shown < 149, #shown)
f.writMine, f.crateView = false, false

-- Calculateur de faveurs : la caisse s'achète, puis son lot le moins cher ; ce que tu as déjà d'abord
for k in pairs(OWN) do OWN[k] = nil end
level = 60
P[248682] = 100 -- (caisse de plantes d'apprenti : 5 faveurs ; lot le moins cher 10 mages royales, 400)
local plan = ns:FavorPlan(20)
check("étiquette pas encore faite : la première caisse rapporte 50 de plus", plan.label and plan.crates == 1 and plan.favor == 55, plan.favor)
DONE[98247] = true
plan = ns:FavorPlan(20)
check("20 faveurs : 4 caisses, 2000", plan.crates == 4 and plan.favor == 20 and plan.cost == 2000 and plan.per == 100, plan.crates .. " " .. plan.cost)
check("à acheter : 4 caisses et 40 mages royales", plan.buy[248682] == 4 and plan.buy[785] == 40)
plan = ns:FavorPlan(20, true)
check("bonus +15 % : 23 faveurs en 4 caisses", plan.crates == 4 and plan.favor == 23, plan.favor)
OWN[248682], OWN[785] = 1, 10
plan = ns:FavorPlan(5)
check("caisse et lot déjà dans les sacs : rien à payer", plan.crates == 1 and plan.cost == 0 and next(plan.buy) == nil, plan.cost)
OWN[248682], OWN[785] = nil, nil
f.crateView = "plan"
ns:ShowHub("crates")
check("page : caisses à rendre, puis à acheter", headers():find("Caisses à rendre 1", 1, true) and headers():find("À acheter 2", 1, true), headers())
P[248682] = nil
plan = ns:FavorPlan(20)
check("aucune caisse à prix connu : rien de prévu", plan.short and plan.crates == 0)
f.crateView = false

-- Prix à lire
ns.IsAHOpen = function() return true end; ns.IsScanning = function() return false end
local asked = {}
C_AuctionHouse = C_AuctionHouse or {}
C_AuctionHouse.MakeItemKey = function(id) return { itemID = id } end
C_AuctionHouse.SendSearchQuery = function(k) asked[#asked + 1] = k.itemID end
local said; ns.Notice = function(s) said = s end
ns.AHPriceInfo = function(_, id) if P[id] then return P[id], time() end end
for _, id in ipairs(ns:CrateItems("crates")) do P[id] = P[id] or 10 end
ns:ScanReagentPrices(ns:CrateItems("crates"))
check("tout lu il y a moins d'une heure : rien à relire", said:find("rien à relire", 1, true) and not ns:IsReagentScanning(), said)
P[2770] = nil
ns:ScanReagentPrices(ns:CrateItems("crates"))
check("seulement celui qui manque", said:find("1 prix à lire", 1, true) and ns:IsReagentScanning(), said)
-- Juste après une lecture complète, les prix sont frais mais pas les quantités en vente : la faveur les relit
FireEvent("AUCTION_HOUSE_CLOSED"); said = nil
local wasOpen = ns.IsAHOpen; ns.IsAHOpen = function() return true end
check("lecture finie à la fermeture", not ns:IsReagentScanning())
ns.AHPriceInfo = function(_, id) return 10, time() end
local D = {}
ns.AHDepth = function(_, id) if D[id] then return { { p = 10, n = 5 } }, D[id] end end
for _, id in ipairs(ns:CrateItems("crates")) do D[id] = time() end
D[2770] = time() - 7200
ns:ScanReagentPrices(ns:CrateItems("crates"), true)
check("faveur : quantités en vente vieilles d'une heure ou plus relues", said and said:find("1 prix à lire", 1, true), said)
FireEvent("AUCTION_HOUSE_CLOSED"); said = nil
ns:ScanReagentPrices(ns:CrateItems("crates"))
check("ailleurs : le prix frais suffit", said and said:find("rien à relire", 1, true), said)
ns.IsAHOpen = wasOpen
print(fails == 0 and "TOUT EST BON" or (fails .. " échec(s)"))
os.exit(fails == 0 and 0 or 1)
