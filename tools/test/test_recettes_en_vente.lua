-- Recettes de tes métiers que tu ne connais pas et qui sont en vente (24/12/2026) : la liste, le groupe de la page
-- Hôtel des ventes › Acheter, et le mot à l'écran après une lecture des prix (éteint au départ)
dofile("tools/test/test_drakotan.lua")
local fails = 0
local function check(label, ok, extra) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and extra ~= nil) and (" : " .. tostring(extra)) or "")); if not ok then fails = fails + 1 end end
FireEvent("PLAYER_LOGIN"); RunTimers(); RunTimers()
local LW = { name = "Travail du cuir", rank = 300, max = 300, skillLine = 165 }
ns.MyProfessions = function() return { LW } end
local KNOWN = {}
IsPlayerSpell = function(id) return KNOWN[id] == true end
ns._ros = nil
-- Deux patrons de ce métier que le joueur n'a pas : pris dans le plan
local plan = ns:ProfessionPlan(LW, 25)
local picks = {}
for _, k in ipairs({ "elsewhere", "otherSide" }) do for _, r in ipairs(plan[k]) do if r.teach and #picks < 3 then picks[#picks + 1] = r end end end
check("des recettes à trouver ailleurs, avec leur patron", #picks == 3, #picks)
local d = ns:AHData()
local now = time()
d.reagents = d.reagents or {}
check("rien en vente : liste vide", #ns:RecipesOnSale() == 0)
d.reagents[picks[1].teach] = { p = 50000, t = now - 60 }
d.reagents[picks[2].teach] = { p = 20000, t = now - 60 }
d.reagents[picks[3].teach] = { p = 10, t = now - 3 * 86400 } -- lu il y a trois jours : pas « en vente »
ns._ros = nil
local l = ns:RecipesOnSale()
local ids = {}; for _, x in ipairs(l) do ids[x.id] = x end
check("deux recettes en vente, celle lue il y a trois jours écartée", #l == 2 and ids[picks[1].teach] and ids[picks[2].teach] and not ids[picks[3].teach], #l)
check("chaque ligne : métier, compétence, prix", ids[picks[1].teach].prof == "Travail du cuir" and ids[picks[1].teach].price == 50000 and ids[picks[1].teach].ready == true and ids[picks[1].teach].spell == picks[1].spell)
check("même utilité : la moins chère d'abord", l[1].gain > l[2].gain or (l[1].gain == l[2].gain and l[1].price <= l[2].price))
-- Apprise : elle sort
KNOWN[picks[1].spell] = true
ns._ros = nil
l = ns:RecipesOnSale()
check("recette apprise : plus proposée", #l == 1 and l[1].id == picks[2].teach, #l)
KNOWN[picks[1].spell] = nil
-- Déjà dans les sacs : elle sort
local owned = ns.OwnedCount
ns.OwnedCount = function(self, id) if id == picks[2].teach then return 1 end return 0 end
ns._ros = nil
l = ns:RecipesOnSale()
check("patron déjà dans tes sacs : plus proposé", #l == 1 and l[1].id == picks[1].teach, #l)
ns.OwnedCount = owned
-- Hors de portée : compétence trop basse
LW.rank = 1
ns._ros = nil
local far = ns:RecipesOnSale()
local bad = 0; for _, x in ipairs(far) do if x.skill > 26 then bad = bad + 1 end end
check("compétence trop basse : seulement ce qui est à 25 points", bad == 0, bad)
LW.rank = 300
ns.MyProfessions = function() return {} end
ns._ros = nil
check("sans métier : rien, sans erreur", #ns:RecipesOnSale() == 0)
ns.MyProfessions = function() return { LW } end
ns._ros = nil

-- La page
ns:ShowHub("ah"); local hub = WFOHubFrame
hub.ahVendor, hub.ahTrend, hub.ahFor = false, false, false; ns:ShowHub("ah")
local head, rows = nil, {}
for _, r in ipairs(hub.list or {}) do
  if r.header and tostring(r.header):find("Recettes que tu ne connais pas", 1, true) then head = r end
  if tostring(r.key):find("^ahrec:") then rows[#rows + 1] = r end
end
check("page Acheter : le groupe des recettes en vente", head ~= nil and head.count == 2 and #rows == 2, #rows)
check("la ligne dit le métier et le prix", rows[1] and tostring(rows[1].sub):find("Travail du cuir", 1, true) and rows[1].right ~= nil and rows[1].right2 == "à l'HV", rows[1] and rows[1].sub)
hub.ahVendor = true; ns:ShowHub("ah")
local inSell = false
for _, r in ipairs(hub.list or {}) do if tostring(r.key):find("^ahrec:") then inSell = true end end
check("page Vendre : pas ce groupe", not inSell)
hub.ahVendor = false

-- (audit du 24/12/2026) une recette que la dernière lecture complète n'a plus trouvée n'est plus « en vente »
do
  local keepR, keepT, keepF = d.reagents, d.t, d.fullT
  local id = picks[1].teach
  d.reagents = { [id] = { p = 50000, t = now - 3 * 3600 } } -- vue il y a trois heures dans une recherche
  d.t, d.fullT = now - 300, now - 300                       -- lecture complète il y a cinq minutes : elle n'y est plus
  d.prices[id] = nil
  d.hist = d.hist or {}
  local keepH = d.hist[id]
  d.hist[id] = nil
  ns._ros = nil
  check("partie depuis la dernière lecture : plus annoncée", #ns:RecipesOnSale() == 0, #ns:RecipesOnSale())
  check("ns:AHOnSaleNow : rien", ns:AHOnSaleNow(id) == nil)
  d.prices[id] = { p = 42000, n = 1 }
  ns._ros = nil
  local l2 = ns:RecipesOnSale()
  check("trouvée par la dernière lecture : annoncée à ce prix", #l2 == 1 and l2[1].price == 42000, #l2)
  d.prices[id] = nil
  d.reagents[id] = { p = 51000, t = now - 60 } -- revue dans une recherche APRÈS la lecture complète
  ns._ros = nil
  check("revue depuis dans une recherche : annoncée", #ns:RecipesOnSale() == 1 and select(1, ns:AHOnSaleNow(id)) == 51000)
  -- Le mot à l'écran après NOTRE lecture des prix : rien tant que l'option est éteinte, un mot une fois allumée
  local said = {}
  local keepN = ns.NoticeAuto
  ns.NoticeAuto = function(key, text) said[#said + 1] = key .. ":" .. tostring(text) end
  ns._AHSayRecipes()
  check("option éteinte : pas un mot", #said == 0)
  ns:SetConfort("ahRecipeSay", true)
  ns._AHSayRecipes()
  check("option allumée : un mot après la lecture", #said == 1 and said[1]:find("ahRecipeSay", 1, true) and said[1]:find("recette", 1, true), said[1])
  ns:SetConfort("ahRecipeSay", false)
  ns.NoticeAuto = keepN
  d.reagents, d.t, d.fullT, d.hist[id] = keepR, keepT, keepF, keepH
  ns._ros = nil
end

-- Le mot à l'écran : éteint au départ
check("option éteinte au départ", not ns:ConfortOn("ahRecipeSay"))
print(fails == 0 and "OK     Recettes en vente" or ("ÉCHEC  " .. fails))
if fails > 0 then os.exit(1) end
