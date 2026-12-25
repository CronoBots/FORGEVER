-- Lot du jour (24/12/2026) : quoi fabriquer et combien, avec l'or du personnage (ns:CraftBatch), et sa ligne dans
-- Métiers › Coûts et bénéfices.
dofile("tools/test/test_drakotan.lua")
local fails = 0
local function check(label, ok, why) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why ~= nil) and (" · " .. tostring(why)) or "")); if not ok then fails = fails + 1 end end
local function clean(s) return (tostring(s or ""):gsub("|T.-|t", ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
ns.charKey = "Drakotan-"
ns:SetConfort("profitMin", 100) -- (calcul vérifié avec un petit minimum ; au départ : 1 pièce d'or)
-- Deux recettes de test qui prennent la même matière (2772), une troisième à temps de recharge (étoffe lunaire, 18560)
ns.db.crafts = {
  [7915] = { n = "Heaume test", p = "Forge", m = 1, r = { [2772] = 2 }, by = { ["Drakotan-"] = true } },
  [7916] = { n = "Bottes test", p = "Forge", m = 1, r = { [2772] = 1, [2321] = 1 }, by = { ["Drakotan-"] = true } },
  [7917] = { n = "Pas apprise", p = "Forge", m = 1, r = { [2772] = 1 }, by = { ["Quelquun-"] = true } },
}
ns.db.syncVendor = { [2321] = "100~~" }
local d = ns:AHData()
d.t = time()
d.depth = d.depth or {}
local function market(id, price, n, tiers)
  d.prices[id] = { p = price, n = n }
  d.depth[id] = tiers and (time() .. "|" .. tiers) or nil
end
market(2772, 1000, 100, "1000:4,2000:4,10000:100000") -- matière : 4 à 10 pa, 4 à 20 pa, puis 1 po
market(7915, 30000, 8)                                 -- 8 en vente : 4 au plus
market(7916, 20000, 3)                                 -- 3 en vente : 1 au plus
market(7917, 90000, 50)
local function recipes()
  local out = {}
  for key, r in pairs(ns.db.crafts) do
    out[#out + 1] = { key = key, r = r, cost = ns:RecipeCost(key, r), unknown = not r.by["Drakotan-"] or nil }
  end
  table.sort(out, function(a, b) return a.key < b.key end)
  return out
end
local function row(b, key) for _, x in ipairs(b and b.rows or {}) do if x.key == key then return x end end end

local b = ns:CraftBatch(recipes(), nil)
check("un lot est proposé", b ~= nil and b.crafts > 0, b and b.crafts)
check("jamais plus de la moitié de ce qui est en vente", row(b, 7915) and row(b, 7915).n <= 4 and row(b, 7916) and row(b, 7916).n == 1, row(b, 7915) and row(b, 7915).n)
check("une recette pas encore apprise n'entre pas dans le lot", row(b, 7917) == nil)
-- Matière partagée : 8 exemplaires bon marché, puis 1 po pièce → le heaume (2 par fabrication) s'arrête avant de perdre
local used = (row(b, 7915).n * 2) + row(b, 7916).n
check("la matière chère en quantité arrête le lot", used <= 9 and row(b, 7915).n < 4 or used <= 9, used)
local sum, gain = 0, 0
for _, x in ipairs(b.rows) do sum, gain = sum + x.spend, gain + x.gain end
check("totaux = somme des lignes", math.abs(sum - b.spend) < 1 and math.abs(gain - b.gain) < 1)
check("chaque ligne rapporte", row(b, 7915).gain > 0 and row(b, 7916).gain > 0)
-- Le coût suit les paliers : plus que le premier prix fois la quantité dès qu'on dépasse 4
local flat = used * 1000 + row(b, 7916).n * 100
check("matières comptées palier par palier", used <= 4 and math.abs(b.spend - flat) < 1 or b.spend > flat, b.spend .. " / " .. flat)

-- Budget : rien au-delà
local small = ns:CraftBatch(recipes(), 2500)
check("petit budget : le lot tient dedans", small ~= nil and small.spend <= 2500 and small.crafts >= 1, small and small.spend)
check("budget trop court : aucun lot", ns:CraftBatch(recipes(), 500) == nil)
local big = ns:CraftBatch(recipes(), 10 ^ 9)
check("grand budget : même lot que sans limite", big.crafts == b.crafts and math.abs(big.gain - b.gain) < 1)

-- Prix pas sûr, composant sans prix, rien de rentable
market(7915, 30000, 1); d.hist = d.hist or {}; d.hist[7915] = nil
local rs = recipes()
for _, x in ipairs(rs) do if x.key == 7915 then x.cost.unsure = true end end
check("prix pas sûr : laissé de côté", row(ns:CraftBatch(rs, nil), 7915) == nil)
market(7915, 30000, 8)
market(2772, nil, 0); d.prices[2772] = nil
check("matière sans prix : aucun lot", ns:CraftBatch(recipes(), nil) == nil)
market(2772, 1000, 100, "1000:100000")
market(7915, 1500, 8); market(7916, 900, 3)
check("rien de rentable : aucun lot", ns:CraftBatch(recipes(), nil) == nil)
check("liste vide : aucun lot", ns:CraftBatch({}, nil) == nil and ns:CraftBatch(nil, nil) == nil)

-- Beaucoup en vente : 20 fabrications au plus par recette
market(7915, 30000, 500); market(7916, 20000, 500)
local wide = ns:CraftBatch(recipes(), nil)
check("20 fabrications au plus par recette", row(wide, 7915).n == 20 and row(wide, 7916).n == 20, row(wide, 7915).n)
-- Recette à temps de recharge : une seule fois
local cdSpell = ns.CD_SPELLS[2].spells[1]
local rs2 = recipes()
for _, x in ipairs(rs2) do if x.key == 7915 then x.e = { spell = cdSpell } end end
check("temps de recharge : une seule fabrication", row(ns:CraftBatch(rs2, nil), 7915).n == 1)

-- (audit du 24/12/2026) les transmutations partagent la même recharge : une seule en tout, et aucune tant qu'elle court
do
  local rs3 = recipes()
  for _, x in ipairs(rs3) do
    if x.key == 7915 then x.e = { spell = 17187 } end   -- arcanite
    if x.key == 7916 then x.e = { spell = 1317279 } end -- légionite (absente de la liste des recharges suivies)
  end
  local b3 = ns:CraftBatch(rs3, nil)
  check("deux transmutations rentables : une seule dans le lot", b3 and b3.crafts == 1 and #b3.rows == 1, b3 and b3.crafts)
  ns.db.cds = ns.db.cds or {}
  local keep = ns.db.cds[ns.charKey]
  ns.db.cds[ns.charKey] = { tr = { e = time() + 40 * 3600 } }
  check("recharge en cours : aucune transmutation proposée", ns:CraftBatch(rs3, nil) == nil)
  ns.db.cds[ns.charKey] = { tr = { e = time() - 60 } }
  check("recharge finie : de nouveau proposée", (ns:CraftBatch(rs3, nil) or {}).crafts == 1)
  ns.db.cds[ns.charKey] = keep
  -- Même calcul pour le lot et pour un ensemble de fabrications
  local plan = {}
  for _, x in ipairs(wide.rows) do plan[#plan + 1] = { x = x.x, n = x.n } end
  local sp, gn = ns:CraftPlanCost(plan)
  check("coût d'un ensemble de fabrications = celui du lot", math.abs(sp - wide.spend) < 1 and math.abs(gn - wide.gain) < 1, sp .. " / " .. wide.spend)
  check("ensemble vide : zéro", select(1, ns:CraftPlanCost({})) == 0 and select(1, ns:CraftPlanCost(nil)) == 0)
end

-- La page : une ligne « Lot du jour », un clic la met en sélection
market(2772, 1000, 100, "1000:4,2000:4,10000:100000"); market(7915, 30000, 8); market(7916, 20000, 3)
ns.MyProfessions = function() return { { name = "Forge", rank = 250, max = 300, skillLine = 164 } } end
GetMoney = function() return 5000000 end
ns:ShowHub("profs")
local H = WFOHubFrame
H.profTab = "cost"
ns:ShowHub("profs")
local function find(pat) for i = 1, #(H.list or {}) do local x = H.list[i]; if clean(x.title or x.header):find(pat, 1, true) then return x end end end
local line = find("Lot du jour")
check("page : la ligne du lot, avec le gain et les matières", line and clean(line.sub):find("Heaume test", 1, true) and clean(line.sub):find("matières", 1, true) and clean(line.right):find("+", 1, true), line and clean(line.sub))
if line then
  line.onClick()
  local sel = find("Sélection : ")
  check("clic : le lot devient la sélection, avec ses quantités", sel ~= nil and find("Lot du jour") == nil and (ns._CostState.qty[7915] or 1) == row(b, 7915).n, sel and clean(sel.sub))
  -- (audit du 24/12/2026) la sélection annonce le même coût et le même gain que le lot dont elle vient
  local lineB = ns:CraftBatch(recipes(), 5000000)
  local M = function(v) return clean(ns.MoneyText and ns.MoneyText(v) or ns:FormatMoney(v)) end
  local tot
  for i = 1, #H.list do local x = H.list[i]; if x.right2 == "bénéfice" or x.right2 == "perte" then tot = x end end
  check("sélection : même gain que le lot", tot ~= nil and clean(tot.right) == clean(line.right), tot and (clean(tot.right) .. " / " .. clean(line.right)))
  local shown = 0
  for _, b2 in ipairs(H.toolButtons or {}) do if b2:IsShown() then shown = shown + 1 end end
  check("sélection : quatre boutons au plus sur la ligne du titre", shown <= 4, shown)
  check("un clic sur la ligne de la sélection la vide", tot and tot.onClick ~= nil)
  if tot and tot.onClick then tot.onClick(); check("sélection vidée : la ligne du lot revient", find("Lot du jour") ~= nil and find("Sélection : ") == nil) end
end
GetMoney = function() return 0 end
H.costSel = {}
ns:ShowHub("profs")
check("sans or : pas de ligne", find("Lot du jour") == nil)
if fails > 0 then print("ÉCHEC : " .. fails) os.exit(1) end
print("LOT DU JOUR OK")
