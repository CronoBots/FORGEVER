-- Métiers, hôtel des ventes, talents, transmogrification, butin à l'écran : prix rendus après un scan interrompu, scan
-- lu lot par lot et au rythme du jeu, recettes d'un métier abandonné écartées, rappel du maître juste et jamais en
-- combat, aperçu 3D gardé quand la page se réaffiche
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
local fails = 0
local function check(label, ok) print((ok and "OK     " or "ÉCHEC  ") .. label); if not ok then fails = fails + 1 end end
local clock = 1000
function GetTime() return clock end
local fight = false
function InCombatLockdown() return fight end
-- (le simulateur ne retire pas les événements : nécessaire ici pour un scan terminé)
function MockFrame:UnregisterAllEvents() self._events = {} end
function MockFrame:UnregisterEvent(e) self._events[e] = nil end
-- Modèle 3D : ce qu'on lui demande ; un joueur proche pour « Autre sexe »
local LOG = {}
MockFrame.SetUnit = function(_, u) LOG[#LOG + 1] = "unit:" .. u end
MockFrame.Undress = function() LOG[#LOG + 1] = "undress" end
MockFrame.TryOn = function(_, x) LOG[#LOG + 1] = "try:" .. tostring(x); return 0 end
local ACTOR = { SetModelByUnit = function() return true end, Undress = function() end, SetOnModelLoadedCallback = function() end,
  TryOn = function(_, x) LOG[#LOG + 1] = "actor:" .. tostring(x); return 0 end }
MockFrame.GetPlayerActor = function() return ACTOR end
CAMERA_TRANSITION_TYPE_IMMEDIATE, CAMERA_MODIFICATION_TYPE_DISCARD = 1, 1
local UNITS = {}
function UnitSex(u) return u and UNITS[u] and 3 or 2 end
function UnitExists(u) return u == "player" or UNITS[u] ~= nil end
function UnitIsPlayer(u) return u == "player" or UNITS[u] ~= nil end
function UnitIsVisible() return true end
function UnitIsUnit(a, b) return a == b end
EQUIPPED = { [1] = LINK(11925), [5] = LINK(11726), [16] = LINK(12940) }

ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers(); RunTimers()
local function count(t) local n = 0; for _ in pairs(t or {}) do n = n + 1 end return n end
-- Compte les appels d'une fonction pendant « fn »
local function calls(tbl, name, fn)
  local real, n = tbl[name], 0
  tbl[name] = function(...) n = n + 1; return real(...) end
  fn()
  tbl[name] = real
  return n
end
local function said(text, from) for i = from or 1, #SCREEN do if SCREEN[i]:find(text, 1, true) then return true end end return false end

---------------------------------------------------------------------------
-- 1) Hôtel des ventes
---------------------------------------------------------------------------
AuctionHouseFrame = MockFrame.new("AuctionHouseFrame"); AuctionHouseFrame._shown = true
local AH = C_AuctionHouse
local sent, full = 0, true
AH.SendBrowseQuery = function() sent = sent + 1 end
AH.HasFullBrowseResults = function() return full end
local function row(id, price) return { itemKey = { itemID = id }, minPrice = price, totalQuantity = 1 } end
local function onUpdate(elapsed)
  for f in pairs(EVENT_FRAMES) do
    if f._events.AUCTION_HOUSE_BROWSE_RESULTS_ADDED and f._scripts.OnUpdate then f._scripts.OnUpdate(f, elapsed) end
  end
end
FireEvent("AUCTION_HOUSE_SHOW"); RunTimers()
check("ouverture de l'hôtel des ventes : aucun scan sans clic", sent == 0 and not ns:IsScanning())

local GEAR = { 22673, 13404, 15411, 15062, 17728, 15063, 9533, 19120, 15789, 18738 }
AH_RESULTS = {}
for i, id in ipairs(GEAR) do AH_RESULTS[i] = row(id, 1000 * i) end
ns:ScanAH(); FireEvent("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
local data = ns:AHData()
local t0 = data.t - 2 * 86400 -- (dernier scan complet : avant-hier)
data.t, data.fullT = t0, t0
check("scan complet : " .. count(ns._AHCol(data.prices)) .. " prix", count(ns._AHCol(data.prices)) == 10 and data.n == 10 and not ns:IsScanning())

-- Rechargement pendant le scan : fichier relu, même sauvegarde
ns:ScanAH()
check("pendant le scan : copie de secours", count(ns._AHCol(data.prices)) == 0 and count(data._pp) == 10)
for f in pairs(EVENT_FRAMES) do if f._events.AUCTION_HOUSE_BROWSE_RESULTS_ADDED then f._events, f._scripts = {}, {} end end
assert(loadfile("FORGEVER/Auction.lua"))("FORGEVER", ns)
ns:AHData()
check("scan interrompu par un rechargement : prix d'avant rendus, à leur date", count(ns._AHCol(data.prices)) == 10 and data._pp == nil
  and data.t == t0 and ns:AHPrice(22673) == 1000)
AH.SendBrowseQuery = function() error("refusé") end
ns:ScanAH()
check("demande refusée : prix gardés", not ns:IsScanning() and count(ns._AHCol(data.prices)) == 10 and data._pp == nil and data.t == t0)
AH.SendBrowseQuery = function() sent = sent + 1 end
ns:ScanAH(); FireEvent("AUCTION_HOUSE_CLOSED")
check("hôtel des ventes refermé avant la réponse : prix gardés, à leur date", not ns:IsScanning() and count(ns._AHCol(data.prices)) == 10
  and data.t == t0 and data.n == 10)

-- Lots : seules les nouvelles lignes sont lues, la page n'est pas refaite à chaque lot
ns:ShowHub("ah")
full = false
local reads, asks, pages = 0, 0, 0
AH.GetBrowseResults = function() reads = reads + 1; return AH_RESULTS end
AH.RequestMoreBrowseResults = function() asks = asks + 1 end
local ids = {}
for id in pairs(ns.ITEMS or {}) do ids[#ids + 1] = id; if #ids >= 1000 then break end end
for i = #ids + 1, 1000 do ids[i] = 900000 + i end
AH_RESULTS = {}
for i = 1, 500 do AH_RESULTS[i] = row(ids[i], 5000 + i) end
local ups = 0
local realUps = ns.AHUpgrades
ns.AHUpgrades = function(...) ups = ups + 1; return realUps(...) end
pages = calls(ns, "ShowHub", function()
  ns:ScanAH()
  FireEvent("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
  for lot = 1, 10 do
    local added = {}
    for i = 1, 50 do added[i] = row(ids[500 + (lot - 1) * 50 + i], 7000 + i) end
    for _, r in ipairs(added) do AH_RESULTS[#AH_RESULTS + 1] = r end
    full = lot == 10
    FireEvent("AUCTION_HOUSE_BROWSE_RESULTS_ADDED", added)
    if lot == 5 then check("le texte suit le scan", WFOHubFrame.pageSub._text:find("750 offres", 1, true) ~= nil) end
  end
end)
ns.AHUpgrades = realUps
check("11 lots : liste relue une seule fois (" .. reads .. "), lots suivants demandés (" .. asks .. ")", reads == 1 and asks == 10)
check("page refaite au début et à la fin seulement (" .. pages .. " ; améliorations calculées " .. ups .. " fois)", pages == 2 and ups <= 7)
check("prix et nombre d'offres : comme une lecture complète", not ns:IsScanning() and data.n == 1000 and count(ns._AHCol(data.prices)) == 1000
  and data.prices[ids[1000]].p == 7050)
-- Lot annoncé sans sa liste : tout est relu
AH_RESULTS = { row(22673, 500) }; full, reads = false, 0
ns:ScanAH(); FireEvent("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
AH_RESULTS[2] = row(13404, 900); full = true
FireEvent("AUCTION_HOUSE_BROWSE_RESULTS_ADDED")
check("lot sans liste : relecture complète", reads == 2 and data.prices[22673].p == 500 and data.prices[13404].p == 900)

-- Rythme du jeu : le lot suivant attend qu'il soit prêt ; jamais plus de 15 s
local ready = false
AH.IsThrottledMessageSystemReady = function() return ready end
AH_RESULTS = { row(22673, 500) }; full, asks = false, 0
ns:ScanAH(); FireEvent("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
onUpdate(1)
check("jeu pas prêt : lot suivant pas demandé", asks == 0 and ns:IsScanning())
ready = true; onUpdate(1); onUpdate(1)
check("jeu prêt : demandé une fois (" .. asks .. ")", asks == 1 and ns:IsScanning())
ready = false; onUpdate(16)
check("15 s sans réponse : scan terminé", not ns:IsScanning())
AH.IsThrottledMessageSystemReady = nil
full = true

-- Budget : liste des améliorations déjà calculée, pas refaite
data.prices = { [22673] = { p = 1000, n = 1 }, [13404] = { p = 2000, n = 1 } }
local list = ns:AHUpgrades()
local p1, u1, g1 = ns:AHBudgetPlan(1000000)
local p2, u2, g2
local again = calls(ns, "AHUpgrades", function() p2, u2, g2 = ns:AHBudgetPlan(1000000, list) end)
check("meilleur achat : même résultat avec la liste de la page, sans la refaire", again == 0 and #p1 > 0 and #p1 == #p2 and u1 == u2 and g1 == g2)
WFOHubFrame:Hide()

---------------------------------------------------------------------------
-- 2) Prix des composants : une recherche à la fois, au rythme du jeu
---------------------------------------------------------------------------
local ME = { [ns.charKey or "?"] = true }
ns.db.syncVendor = {}
ns.db.crafts = { [7915] = { n = "Heaume", p = "Forge", m = 1, r = { [101] = 1, [102] = 1, [103] = 1 }, by = ME } }
data.reagents = {}
local searched, PRICE = {}, {}
AH.MakeItemKey = function(id) return { itemID = id } end
AH.SendSearchQuery = function(key) searched[#searched + 1] = key.itemID end
AH.GetItemSearchResultInfo = function(key) return PRICE[key.itemID] and { buyoutAmount = PRICE[key.itemID] } or nil end
local qf
for f in pairs(EVENT_FRAMES) do if f._events.ITEM_SEARCH_RESULTS_UPDATED then qf = f end end
local function tick(s) -- temps qui passe, image par image
  for _ = 1, math.floor(s * 10 + 0.5) do
    clock = clock + 0.1
    for f in pairs(EVENT_FRAMES) do if f._events.ITEM_SEARCH_RESULTS_UPDATED and f._scripts.OnUpdate then f._scripts.OnUpdate(f, 0.1) end end
  end
end
ns:ScanReagentPrices()
tick(0.1)
check("première recherche", #searched == 1 and searched[1] == 101)
local n0, s0 = #SCREEN, sent
ns:ScanAH()
check("« Scanner » pendant la recherche des composants : refusé, avec un mot", sent == s0 and not ns:IsScanning() and said("Attends la fin de la lecture", n0 + 1))
tick(4.2)
check("4 s sans réponse : objet suivant", #searched == 2 and searched[2] == 102)
-- Réponse en retard de 101 pendant la recherche de 102
PRICE[101] = 11
FireEvent("ITEM_SEARCH_RESULTS_UPDATED", { itemID = 101 })
PRICE[102] = 22
FireEvent("ITEM_SEARCH_RESULTS_UPDATED", { itemID = 102 })
check("réponse en retard : le prix cherché n'est pas perdu", ns.AHReagent(data, 102) == 22 and ns.AHReagent(data, 101) == nil)
-- Le jeu retient les demandes : rien n'est envoyé, puis la recherche reprend
ready = false
AH.IsThrottledMessageSystemReady = function() return ready end
tick(3)
check("jeu pas prêt : aucune recherche envoyée", #searched == 2)
ready = true; tick(0.1)
check("jeu prêt : recherche suivante", #searched == 3 and searched[3] == 103)
PRICE[103] = 33; FireEvent("ITEM_SEARCH_RESULTS_UPDATED", { itemID = 103 })
tick(0.8)
check("objet sans réponse : cherché une seconde fois, à la fin", #searched == 4 and searched[4] == 101)
tick(4.2)
check("toujours rien : abandonné, recherche terminée", not ns:IsReagentScanning() and #searched == 4 and said("2 objets lus", n0))
searched, ready = {}, false
ns:ScanReagentPrices(); tick(9)
check("jeu jamais prêt : attente…", #searched == 0)
tick(2)
check("… de 10 s au plus", #searched == 1)
FireEvent("AUCTION_HOUSE_CLOSED")
check("hôtel des ventes fermé : recherche arrêtée", not ns:IsReagentScanning())
AH.IsThrottledMessageSystemReady = nil

---------------------------------------------------------------------------
-- 3) Coûts de fabrication
---------------------------------------------------------------------------
data.prices, data.reagents, data.guild = { [3575] = { p = 8000 }, [2772] = { p = 3000 }, [7915] = { p = 50000 } }, {}, nil
ns.db.syncVendor = { [2321] = "100~~", [3575] = "9000~~" }
ns.db.crafts = {
  [3575] = { n = "Barre de fer", p = "Forge", m = 1, r = { [2772] = 1 }, by = { ["Drakotan-"] = true } },
  [7915] = { n = "Heaume", p = "Forge", m = 1, r = { [3575] = 2, [2321] = 1 }, by = ME },
}
local c = ns:ItemCost(3575)
check("composant fabricable : le moins cher des trois", c.src == "craft" and c.unit == 3000 and c.vendor == 9000 and c.ah == 8000
  and c.craft.unit == 3000 and c.craft.recipe == ns.db.crafts[3575])
check("coût de la recette avec sous-fabrication", ns:RecipeCost(7915).total == 6100 and ns:CraftTooltipLines(3575) ~= nil)
ns.db.crafts[3575].by = {}
c = ns:ItemCost(3575)
check("métier abandonné : plus compté comme fabricable", c.craft == nil and c.src == "ah" and c.unit == 8000 and ns:CraftTooltipLines(3575) == nil
  and ns:RecipeCost(7915).total == 16100)
local want = {}
for _, id in ipairs(ns:ReagentsToPrice()) do want[id] = true end
check("métier abandonné : ses composants ne sont plus cherchés", want[2772] == nil)
ns.db.crafts[2772] = { r = { [999999] = 1 }, by = ME }
data.prices[2772] = nil
check("composant dont la recette n'est pas chiffrable : signalé", ns:ItemCost(2772).craftIncomplete == ns.db.crafts[2772] and ns:ItemCost(2772).unit == nil)

-- Marchand ou hôtel des ventes : phrases écrites seulement si on les lit
local realSell = ns.VendorSellPrice
ns.VendorSellPrice = function(_, id) return id == 3575 and 500 or nil end
data.prices = { [3575] = { p = 8000 }, [2321] = { p = 300 } }
for i = 1, 200 do data.prices[800000 + i] = { p = i } end
data.guild = { [2320] = { p = 900, t = time(), by = "Mira" }, [2322] = { p = 900, t = time() - 9 * 86400, by = "Mira" } }
ns.db.syncVendor[2320], ns.db.syncVendor[2322], ns.db.syncVendor[2323] = "10~~", "10~~", "10~~"
local texts = calls(ns, "MoneyText", function() c = ns:PriceCompare(3575) end)
check("comparaison : les chiffres, sans les phrases", texts == 0 and c.save == 1000 and c.better == 7100 and c.resale == nil and c.net == 7600)
check("phrases à la lecture : économie puis vente", #c.advice == 2 and c.advice[1]:find("Moins cher à l'HV", 1, true) == 1
  and c.advice[2]:find("À vendre : l'HV rapporte", 1, true) == 1 and rawget(c, "advice") == c.advice)
check("pas de prix à l'HV : aucune phrase", #ns:PriceCompare(2323).advice == 0)
local resale, cheaper
local done = calls(ns, "PriceCompare", function() resale, cheaper = ns:PriceCompareList() end)
check("liste : seuls les objets vus chez un marchand sont comparés (" .. done .. ")", done == 3)
check("revente (plus gros gain d'abord) et moins cher à l'HV ; prix de guilde trop vieux ignoré", #resale == 2 and resale[1].id == 2320 and resale[2].id == 2321
  and #cheaper == 1 and cheaper[1].id == 3575)
ns.VendorSellPrice = realSell

-- Fenêtre de métier : fiche de chaque recette demandée une seule fois
local sheets = 0
C_TradeSkillUI = {
  GetAllRecipeIDs = function() return { 501, 502, 503 } end,
  GetBaseProfessionInfo = function() return { professionName = "Forge" } end,
  GetRecipeInfo = function(id) return { learned = id ~= 503, name = "Recette " .. id } end,
  GetRecipeSchematic = function(id)
    sheets = sheets + 1
    return { outputItemID = id == 501 and 15501 or nil, quantityMin = 1, quantityMax = 3,
      reagentSlotSchematics = { { reagentType = 1, quantityRequired = 2, reagents = { { itemID = 2772 } } },
        { reagentType = 0, quantityRequired = 1, reagents = { { itemID = 1 } } } } }
  end,
}
ns.db.crafts = {}
check("composants lus : 2 recettes apprises", ns:ScanCraftReagents("Forge") == 2)
local r1 = ns.db.crafts[15501]
ns.db.crafts[15501].by = {}
ns:ScanCraftReagents("Forge"); ns:ScanCraftReagents("Forge", { 501, 502 }, { "Recette 501", "Recette 502" })
check("relue : une seule demande par recette (" .. sheets .. "), même contenu", sheets == 2 and r1.n == "Recette 501" and r1.m == 2 and r1.r[2772] == 2
  and r1.r[1] == nil and ns.db.crafts.s502 ~= nil and ns.db.crafts.s503 == nil and next(r1.by) ~= nil)
check("composants d'une recette par son sort", ns:RecipeReagents(502)[1].id == 2772 and ns:RecipeReagents(502)[1].n == 2)
C_TradeSkillUI = nil
ns.db.crafts = {}

---------------------------------------------------------------------------
-- 4) Maître de métier
---------------------------------------------------------------------------
local LW = { name = "Travail du cuir", rank = 300, max = 300, skillLine = 165 }
local KNOWN = {}
IsPlayerSpell = function(id) return KNOWN[id] == true end
ns.db.trainerOffers = {}
local function find(t, spell) for _, r in ipairs(t) do if r.spell == spell then return r end end end
local plan = ns:ProfessionPlan(LW, 25)
local wolf = find(plan.locked, 10621)
check("recette d'une autre spécialisation : bloquée, avec son motif", wolf ~= nil and wolf._why ~= nil)
KNOWN[10660] = true
plan = ns:ProfessionPlan(LW, 25)
wolf = find(plan.now, 10621)
check("spécialisation apprise : à apprendre, sans l'ancien motif", wolf ~= nil and wolf._why == nil)
-- Rappel : calcul allégé, même compte et même coût
local same, cases = true, 0
for _, rank in ipairs({ 1, 60, 150, 225, 245, 300 }) do
  for _, line in ipairs({ 165, 164, 202, 171 }) do
    local p = { name = line == 165 and "Travail du cuir" or line == 164 and "Forge" or line == 202 and "Ingénierie" or "Alchimie", rank = rank, max = 300, skillLine = line }
    local a, b = ns:ProfessionPlan(p, 0), ns:ProfessionPlan(p, 0, true)
    cases = cases + 1
    if #a.now ~= #b.now or a.costNow ~= b.costNow then same = false end
  end
end
check("rappel allégé : même nombre et même coût (" .. cases .. " cas)", same)
local tr, bl
bl = calls(ns, "TrainerBlocked", function() tr = calls(ns, "ProfTrainers", function() ns:ProfessionPlan(LW, 25) end) end)
check("maîtres et refus lus une fois par calcul (" .. tr .. ", " .. bl .. ")", tr == 1 and bl == 1)

-- Compte du rappel : redescend quand tout est appris, pour annoncer les recettes du point suivant
local rank = 200
GetProfessions = function() return 1 end
GetProfessionInfo = function() return "Travail du cuir", "", rank, 300, 0, 0, 165 end
ns.opts.trainerAlert = true
local function event(e, ...) FireEvent(e, ...); RunTimers() end
event("SKILL_LINES_CHANGED")
for _, r in ipairs(ns.ProfessionRecipes(165)) do if r.skill <= 200 then KNOWN[r.spell] = true end end
event("NEW_RECIPE_LEARNED", 1)
rank = 230; n0 = #SCREEN
event("SKILL_LINES_CHANGED")
check("tout appris, puis la compétence monte : nouvelles recettes annoncées", said("à apprendre chez le maître", n0 + 1))
-- Jamais en combat, une fois après
fight = true
local checks = calls(ns, "CheckProfessionTrainer", function() for _ = 1, 3 do event("SKILL_LINES_CHANGED") end end)
check("compétence montée en combat : rien de calculé", checks == 0)
fight = false
checks = calls(ns, "CheckProfessionTrainer", function() event("PLAYER_REGEN_ENABLED"); event("PLAYER_REGEN_ENABLED") end)
check("fin du combat : calculé une fois (" .. checks .. ")", checks == 1)

-- Maître de métier lu : les scores d'objets ne sont pas vidés
local cached, asked, readsTip = false, 0, 0
local specNames = { [10656] = "Travail du cuir d'écailles de dragon", [10658] = "Travail du cuir élémentaire", [10660] = "Travail du cuir tribal" }
C_Spell = { GetSpellName = function(id) return specNames[id] end, IsSpellDataCached = function() return cached end,
  RequestLoadSpellData = function() asked = asked + 1 end }
UnitGUID = function() return "Creature-0-0-0-0-3007-0000" end
GetNumTrainerServices = function() return 1 end
GetTrainerServiceInfo = function() return "Travail du cuir (artisan)", "used", 1, 0, "" end
local gen, val = ns.gen, ns.valGen
ns:ReadProfessionTrainer()
UnitGUID = function(u) return "Player-1-" .. tostring(u) end
check("maître lu : scores et comparaisons gardés", ns.db.trainerOffers[3007] ~= nil and ns.gen == gen and ns.valGen == val)

-- Spécialisation exigée : « aucune » n'est enregistrée que si le texte du sort est arrivé
local tips = { [71] = "x", [72] = "x", [73] = "Requiert Travail du cuir tribal" }
C_TooltipInfo.GetSpellByID = function(id) readsTip = readsTip + 1; return { lines = { { leftText = tips[id] } } } end
ns.db.recipeSpecReq = {}
check("texte pas encore reçu : rien d'enregistré, texte demandé au jeu", ns:RecipeSpec(71, "Travail du cuir") == nil and ns.db.recipeSpecReq[71] == nil and asked == 1)
ns:RecipeSpec(71, "Travail du cuir")
check("pas relue en boucle dans la même session", readsTip == 1)
cached = true
check("texte reçu : « aucune » enregistrée", ns:RecipeSpec(72, "Travail du cuir") == nil and ns.db.recipeSpecReq[72] == 0)
check("spécialisation trouvée : enregistrée", ns:RecipeSpec(73, "Travail du cuir") == "Tribal" and ns.db.recipeSpecReq[73] == 10660)
ns.db.recipeSpecV = nil
pcall(ns.InitProfessions, ns)
check("anciens « aucune » relus une fois, le reste gardé", ns.db.recipeSpecReq[72] == nil and ns.db.recipeSpecReq[73] == 10660)
ns.db.recipeSpecReq[72] = 0
pcall(ns.InitProfessions, ns)
check("puis plus jamais vidés", ns.db.recipeSpecReq[72] == 0)
C_Spell = nil

---------------------------------------------------------------------------
-- 5) Talents : arbres lus une seule fois quand l'appelant les a déjà
---------------------------------------------------------------------------
local tree = { { tab = 1, name = "A", spent = 3, talents = {} }, { tab = 2, name = "B", spent = 9, talents = {} }, { tab = 3, name = "C", spent = 0, talents = {} } }
ns.TraitTrees = function() return tree end
local trees = ns:TalentTrees()
local builds
local lus = calls(ns, "TraitTrees", function()
  builds = ns:ClassBuilds(trees)
  ns:TalentPlanSync(trees, true, builds)
  ns:FollowedBuild(nil, trees)
  ns:ActiveSpecIndex(trees)
end)
check("page Talents : arbres pas relus (" .. lus .. ")", lus == 0 and ns:ActiveSpecIndex(trees) == 2 and ns:ActiveSpecIndex() == 2)
if builds[1] then
  lus = calls(ns, "TraitTrees", function() ns:ApplyBuild(builds[1], trees) end)
  check("build appliqué sur les arbres donnés", lus == 0 and ns:ChosenBuildKey() == builds[1].key)
end
lus = calls(ns, "TraitTrees", function() ns:ClassBuilds() end)
check("sans arbres donnés : lus une seule fois (" .. lus .. ")", lus == 1)

---------------------------------------------------------------------------
-- 6) Transmogrification
---------------------------------------------------------------------------
ns:ShowHub("transmog")
local view = WFOHubFrame.tmogView
local line
for _, r in ipairs(WFOHubFrame.rows) do if r._shown and r.data and r.data.key == "tmog:186" then line = r end end
line.data.onClick()
local function tipOK()
  local okT, t = pcall(line.data.tipLines)
  return okT and type(t) == "table" and #t > 3 and pcall(line._scripts.OnEnter, line)
end
for _, e in ipairs({ "PLAYER_EQUIPMENT_CHANGED", "TRANSMOG_COLLECTION_UPDATED", "TRANSMOG_COLLECTION_SOURCE_ADDED" }) do
  FireEvent(e, 5)
  check("survol d'un set juste après " .. e .. " : infobulle sans erreur", tipOK())
end
RunTimers()
-- Pièce en mailles portée sur le torse : la case du set ne dit pas « rien d'équipé » juste après le changement
EQUIPPED[5] = "item:16674"
FireEvent("PLAYER_EQUIPMENT_CHANGED", 5)
local TT = {}
local add = GameTooltip.AddLine
GameTooltip.AddLine = function(_, t) TT[#TT + 1] = tostring(t) end
for _, b in ipairs(view.pieces) do if b.piece and b.piece.itemID == 16674 then b._scripts.OnEnter(b) end end
GameTooltip.AddLine = add
check("survol d'une pièce juste après : bon matériau vu", table.concat(TT, "\n"):find("Bon matériau", 1, true) ~= nil)
RunTimers()

LOG = {}
FireEvent("BAG_UPDATE_DELAYED"); RunTimers(); ns:ShowHub("transmog")
check("objet ramassé, page réaffichée : personnage pas rechargé (" .. #LOG .. ")", #LOG == 0 and view._shown)
view._scripts.OnHide(view); ns:ShowHub("transmog")
check("cadre caché puis remontré : personnage rhabillé", LOG[1] == "unit:player" and #LOG > 3)
LOG = {}
FireEvent("PLAYER_ENTERING_WORLD"); RunTimers(); ns:ShowHub("transmog")
check("écran de chargement : personnage rhabillé", LOG[1] == "unit:player")
LOG = {}
FireEvent("PLAYER_EQUIPMENT_CHANGED", 5); RunTimers()
check("« Set seul » : pièce changée, rien à refaire", #LOG == 0)
view.gear._scripts.OnClick(view.gear)
LOG = {}
FireEvent("PLAYER_EQUIPMENT_CHANGED", 5); RunTimers()
local units = 0
for _, l in ipairs(LOG) do if l == "unit:player" then units = units + 1 end end
check("« Avec mon équipement » : pièce changée remontrée une fois (" .. units .. ")", units == 1)
view.alone._scripts.OnClick(view.alone)
-- Autre sexe : le joueur servant de modèle s'éloigne, l'aperçu reste
UNITS.target = true
view.sexButton._scripts.OnClick(view.sexButton)
check("autre sexe : aperçu sur un joueur proche", view.otherSex == true)
UNITS = {}
LOG, n0 = {}, #SCREEN
FireEvent("BAG_UPDATE_DELAYED"); RunTimers(); ns:ShowHub("transmog")
check("il n'est plus là, objet ramassé : aperçu gardé, aucun message", view.otherSex == true and #SCREEN == n0 and #LOG == 0)
local other
for _, r in ipairs(WFOHubFrame.rows) do if r._shown and r.data and r.data.onClick and r.data.key ~= "tmog:186" then other = r end end
other.data.onClick()
check("autre set choisi ensuite : le jeu ne trouve plus personne, on le dit", view.otherSex == false and #SCREEN == n0 + 1 and LOG[1] == "unit:player")
WFOHubFrame:Hide()

---------------------------------------------------------------------------
-- 7) Butin à l'écran : le prix relu plus tard reste sur son objet
---------------------------------------------------------------------------
local SELL = { [2320] = 7 }
ns.VendorSellPrice = function(_, id) return SELL[id] end
ns.AHPrice = function() return nil end
ns.AHValue = function() return nil end
ns.opts.lootToast = true
local function toast(id) return ns:ShowLootToast(id, "|cffffffff|Hitem:" .. id .. "::|h[Objet " .. id .. "]|h|r", 1) end
local first = toast(5001)
check("objet sans prix connu : rien d'affiché d'abord", first.price:GetText() == "")
SELL[5001] = 1000000
local last
for _ = 1, 6 do last = toast(2320) end -- même image du jeu : le cadre du premier est repris
local before = last.price:GetText()
RunTimers()
check("cadre repris par un autre objet : il garde son prix", last == first and last.price:GetText() == before and before ~= "")
clock = clock + 10; ns._LootToastStep(nil, 0.1)
SELL[5002] = nil
local one = toast(5002)
SELL[5002] = 7
RunTimers()
check("objet seul : prix affiché dès qu'il est connu", one.price:GetText() == before)
ns.VendorSellPrice = realSell

if fails > 0 then print("LUA ERROR " .. fails .. " échec(s)"); os.exit(1) end
