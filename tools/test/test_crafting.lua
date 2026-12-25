dofile("tools/test/test_drakotan.lua")
-- Recettes : Barre de fer (Forge, depuis minerai) et Heaume (Forge, 2 barres + fil marchand)
ns.charKey = "Drakotan-"
ns.db.crafts = {
  [3575] = { n = "Barre de fer", p = "Forge", m = 1, r = { [2772] = 1 }, by = { ["Drakotan-"] = true } },
  [7915] = { n = "Heaume test", p = "Forge", m = 1, r = { [3575] = 2, [2321] = 1, [9999] = 1 }, by = { ["Drakotan-"] = true } },
}
ns.db.syncVendor = { [2321] = "100~~" }
local d = ns:AHData()
d.t = time()
d.prices[2772] = { p = 3000, n = 10 }   -- minerai 30 pa
d.prices[3575] = { p = 8000, n = 5 }    -- barre 80 pa à l'HV : la fabriquer (30 pa) est moins cher
d.prices[7915] = { p = 50000, n = 1 }   -- heaume 5 po
local rc = ns:RecipeCost(7915)
-- 2 barres fabriquées (30 pa) + fil au marchand (1 pa) ; un composant sans prix : pas de marge
assert(math.floor(rc.total) == 6100 and rc.missing == 1 and rc.margin == nil, "ÉCHEC coût avec un composant sans prix")
print("total", rc.total, "manquants", rc.missing, "marge", rc.margin)
for _, l in ipairs(rc.lines) do print(l.name, l.n, l.cost.src, l.sub, (ns:ComponentAdvice(l):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""))) end
d.reagents = { [9999] = { p = 500, t = time() } }
rc = ns:RecipeCost(7915)
assert(math.floor(rc.total) == 6600 and rc.missing == 0 and rc.margin and rc.margin > 0, "ÉCHEC coût avec tous les prix")
print("total", rc.total, "manquants", rc.missing, "marge", math.floor(rc.margin))
print("infobulle", ns:CraftTooltipLine(7915))
hub = nil
ns:ShowHub("profs")
WFOHubFrame.profTab = "cost"
ns:ShowHub("profs")
print("page", WFOHubFrame.pageSub._text)
ns.MyProfessions = function() return { { name = "Forge", rank = 250, max = 300, skillLine = 164 } } end
ns:ShowHub("profs")
print("page", WFOHubFrame.pageSub._text)
WFOHubFrame.costOpen = { [7915] = true }
ns:ShowHub("profs")
for _, r in ipairs(WFOHubFrame.rows) do if r._shown and r.data then print("ligne", (tostring(r.data.title or r.data.header):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")), r.data.right or "") end end
-- Marchand ou HV
local c = ns:PriceCompare(2321)
d.prices[2321] = { p = 300, n = 3 }
c = ns:PriceCompare(2321)
print("compare", c.buy, c.ah, c.resale and math.floor(c.resale), c.save, #c.advice)
ns:ShowHub("ah"); WFOHubFrame.ahVendor = true; ns:ShowHub("ah")
for _, r in ipairs(WFOHubFrame.rows) do if r._shown and r.data then print("hv", (tostring(r.data.title or r.data.header or r.data.id):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")), r.data.right or "", r.data.right2 or "") end end
assert(c.buy == 100 and c.ah == 300 and c.resale and c.resale > 0 and c.resale < 200, "ÉCHEC marchand ou hôtel des ventes")
print("OK coût des recettes")
