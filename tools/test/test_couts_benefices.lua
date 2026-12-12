-- Métiers › Coûts et bénéfices (lot C2) : plusieurs fabrications par recette, recharge (transmutation), marge en %,
-- compétence demandée, spécialisation, fourchette chiffrée de compétence, âge des prix, fiche de la recette
dofile("tools/test/test_drakotan.lua")
local fails = 0
local function check(label, ok, why) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why) and (" · " .. tostring(why)) or "")); if not ok then fails = fails + 1 end end
local function clean(s) return (tostring(s or ""):gsub("|T.-|t", ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
ns.charKey = "Drakotan-"
ns.db.crafts = {
  [3575] = { n = "Barre de fer", p = "Forge", m = 1, r = { [2772] = 1 }, by = { ["Drakotan-"] = true } },
  [7915] = { n = "Heaume test", p = "Forge", m = 1, r = { [3575] = 2, [2321] = 1 }, by = { ["Drakotan-"] = true } },
}
ns.db.syncVendor = { [2321] = "100~~" }
local d = ns:AHData()
d.t = time() - 3 * 86400 -- (prix lus il y a 3 jours)
d.prices[2772] = { p = 3000, n = 10 }
d.prices[3575] = { p = 8000, n = 5 }
d.prices[7915] = { p = 50000, n = 1 }
local RANK = 150
ns.MyProfessions = function() return { { name = "Forge", rank = RANK, max = 300, skillLine = 164 } } end
ns:ShowHub("profs")
local H = WFOHubFrame
H.profTab = "cost"
ns:ShowHub("profs")
local function list() local t = {}; for i = 1, #(H.list or {}) do t[#t + 1] = H.list[i] end return t end
local function find(pat) for _, x in ipairs(list()) do if clean(x.title or x.header):find(pat, 1, true) then return x end end end
local helm = find("Heaume test")
local spell = ns.RecipeSpellOfItem(7915)
local e = ns:RecipeBySpell(spell or 0)
print("  heaume :", clean(helm and helm.sub), "|", clean(helm and helm.right2), "| sort", spell, "compétence", e and e.skill)
-- Marge en % du coût de revient
check("marge en %", helm and clean(helm.right2):find("%%") and helm.pct ~= nil, helm and helm.right2)
-- Compétence demandée : en rouge au-dessus de la tienne
check("compétence demandée affichée", e and clean(helm.sub):find("compétence " .. e.skill, 1, true), helm and clean(helm.sub))
check("au-dessus de ta compétence : en rouge", e and (e.skill <= RANK or helm.sub:find("|cffff5050compétence", 1, true)), helm.sub)
-- Âge des prix
check("âge des prix : il y a 3 j", clean(helm.sub):find("prix lus il y a 3 j", 1, true), clean(helm.sub))
-- Spécialisation exigée (pas la tienne : en rouge)
local realSpec, realMine = ns.RecipeSpec, ns.ProfessionSpec
ns.RecipeSpec = function(_, sp) if sp == spell then return "Fabricant d'armures" end end
ns.ProfessionSpec = function() return nil end
ns:ShowHub("profs")
helm = find("Heaume test")
check("spécialisation exigée, pas la tienne : en rouge", helm.sub:find("|cffff5050spécialisation Fabricant d'armures", 1, true), helm.sub)
ns.ProfessionSpec = function() return "Fabricant d'armures" end
ns:ShowHub("profs")
helm = find("Heaume test")
check("ta spécialisation : sans rouge", clean(helm.sub):find("spécialisation Fabricant d'armures", 1, true) and not helm.sub:find("|cffff5050spécialisation", 1, true))
ns.RecipeSpec, ns.ProfessionSpec = realSpec, realMine
-- Recharge : celle de la recette pour ce personnage ; la transmutation seulement si elle est suivie (arcanite)
ns.db.cds = { ["Drakotan-"] = { ["s" .. spell] = { e = time() + 2 * 3600 + 120 } } }
ns:ShowHub("profs")
helm = find("Heaume test")
check("recharge de la recette affichée", clean(helm.sub):find("recharge : dans 2 h", 1, true), clean(helm.sub))
check("transmutation sans suivi (pas d'arcanite) : rien", ns._CraftCooldown(11479) == nil)
ns.db.cds["Drakotan-"].tr = { e = time() - 10 }
check("transmutation suivie : « prêt »", clean(ns._CraftCooldown(11479) or ""):find("prêt", 1, true) ~= nil, ns._CraftCooldown(11479))
ns.db.cds = {}
-- Fourchette chiffrée de compétence
local C = ns._CostState
C.lo, C.hi, H.costSkill = 1, (e and e.skill or 100) - 1, "range"
ns:ShowHub("profs")
check("fourchette sous la recette : le heaume n'y est plus", find("Heaume test") == nil)
C.lo, C.hi = e and e.skill or 100, e and e.skill or 100
ns:ShowHub("profs")
check("fourchette qui la contient : le heaume y est", find("Heaume test") ~= nil)
C.lo, C.hi, H.costSkill = nil, nil, false
-- Plusieurs fabrications : la sélection compte tout, la liste de courses aussi
ns:ShowHub("profs")
helm = find("Heaume test")
helm.onClick() -- (détail ouvert)
local qrow = find("Fabrications prévues : 1")
check("détail : nombre de fabrications, et la fiche de la recette", qrow and find("Voir la fiche de la recette"))
local realAsk, asked = ns.Ask, nil
ns.Ask = function(o) asked = o end
qrow.onClick()
asked.onAccept("3")
ns.Ask = realAsk
check("3 fabrications notées", C.qty[7915] == 3 and find("Fabrications prévues : 3") and clean(find("Heaume test").sub):find("3 fabrications", 1, true))
find("Heaume test").onRightClick()
local sel = find("Sélection : 1 recette")
local cost = ns:RecipeCost(7915)
check("sélection : 3 fabrications, coût triplé", sel and clean(sel.sub):find("3 fabrications : il faut " .. clean(ns.MoneyText(math.floor(cost.total * 3 + 0.5))), 1, true), sel and clean(sel.sub))
local oldOpen = ns.OpenCraftList
ns.OpenCraftList = function() end
ns:CraftListClear()
for i = 1, 6 do local b = H.toolButtons[i]; if b and b._shown ~= false and clean(b.text and b.text._text):find("Ajouter à mes courses", 1, true) then b:GetScript("OnClick")(b) end end
ns.OpenCraftList = oldOpen
check("liste de courses : 3 fabrications du heaume", ns:CraftListGet(spell) == 3, ns:CraftListGet(spell))
-- Fiche de la recette
local shown
local realShow = ns._ShowRecipe
ns._ShowRecipe = function(_, sp) shown = sp end
find("Voir la fiche de la recette").onClick()
ns._ShowRecipe = realShow
check("clic : la fiche de la recette s'ouvre", shown == spell, shown)

if fails > 0 then print(fails .. " ÉCHEC(S)") os.exit(1) end
print("COÛTS ET BÉNÉFICES OK")
