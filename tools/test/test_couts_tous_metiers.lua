-- Métiers › Coûts et bénéfices pour tous les métiers (31/12/2026, « pour tous les métiers les bénéfices ») : la colonne
-- de gauche liste tes métiers puis les autres qui fabriquent quelque chose ; un métier que ce personnage n'a pas montre
-- les recettes de tes autres personnages, sinon toutes celles du métier.
dofile("tools/test/test_drakotan.lua")
local fails = 0
local function check(label, ok, why) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why ~= nil) and (" · " .. tostring(why)) or "")); if not ok then fails = fails + 1 end end
local function clean(s) return (tostring(s or ""):gsub("|T.-|t", ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
ns.charKey = "Drakotan-"
ns.db.crafts = {
  [3575] = { n = "Barre de fer", p = "Forge", m = 1, r = { [2772] = 1 }, by = { ["Drakotan-"] = true } },
  -- (une recette de couture connue d'un autre de tes personnages)
  [2996] = { n = "Rouleau test", p = "Couture", m = 1, r = { [2589] = 2 }, by = { ["Autre-"] = true } },
}
ns.MyProfessions = function() return { { name = "Forge", rank = 150, max = 300, skillLine = 164 } } end
ns:ShowHub("profs")
local H = WFOHubFrame
H.profTab = "cost"; H.profSel = nil
ns:ShowHub("profs")
local function nav()
  local t, by = {}, {}
  for _, l in ipairs(ns._CraftLines()) do
    local b = H.navButtons["recipes:" .. l.key]
    if l.group < 4 and b and b:IsShown() then t[#t + 1] = l.name; by[l.name] = { on = b.active, _scripts = { OnClick = function() b._scripts.OnClick(b, "LeftButton") end } } end
  end
  return t, by
end
local function titles() local n = 0; for _, x in ipairs(H.list or {}) do if x.key and tostring(x.key):find("^cost:") or x.id then n = n + 1 end end return n end
local function has(name) for _, x in ipairs(H.list or {}) do if clean(x.title):find(name, 1, true) then return x end end end

-- 1. La colonne : ton métier d'abord, puis tous ceux qui fabriquent ; pas les métiers de récolte sans recette
local names, by = nav()
local set = {}
for _, n in ipairs(names) do set[n] = true end
check("ton métier en tête", names[1] == "Forge", names[1])
check("les autres métiers de fabrication sont là", set["Alchimie"] and set["Couture"] and set["Enchantement"] and set["Ingénierie"] and set["Travail du cuir"] and set["Cuisine"] and set["Secourisme"], table.concat(names, ", "))
local empty = {}
for _, l in ipairs(ns.RECIPE_LINES) do
  if #ns:RecipeBook(l[1]) == 0 and set[ns.RecipeLineLabel(l[1])] and l[1] ~= 164 then empty[#empty + 1] = l[2] end
end
for _, e in ipairs(empty) do by[e]._scripts.OnClick(); RunTimers(); check(e .. " : rien à fabriquer, la page mène à sa récolte", H.profTab == "cost" and H.list[1].key == "cost:gather", H.list[1].key) end
H.profSel = 164; ns:ShowHub("profs")
check("pas de deuxième liste de métiers à côté de la première", not (H.craftView and H.craftView:IsShown()))
check("ni « Tous » ni « Favoris » ni « Comparer » dans cette liste", not set["Tous"] and not set["Favoris"] and not set["Comparer"])
check("ton métier ouvert : ses recettes", has("Barre de fer") ~= nil and not has("Rouleau test"))

-- 2. Un métier appris par un autre de tes personnages : ses recettes à lui
by["Couture"]._scripts.OnClick(by["Couture"], "LeftButton"); RunTimers()
check("clic sur Couture : la page des coûts de la couture", H.page == "profs" and H.profTab == "cost" and H.profSel == 197, tostring(H.profSel))
check("les recettes de ton autre personnage, pas celles de la forge", has("Rouleau test") ~= nil and not has("Barre de fer"))
check("dit : pas appris sur ce personnage", clean(H.pageSub._text):find("Pas appris sur ce personnage", 1, true) ~= nil, H.pageSub._text)
names, by = nav()
check("la colonne reste la même, Couture allumée", by["Couture"] and by["Couture"].on == true and by["Forge"] and not by["Forge"].on)

-- 3. Un métier que personne n'a : toutes ses recettes, sans cocher « Pas encore apprises »
H.costUnknown = false
by["Alchimie"]._scripts.OnClick(by["Alchimie"], "LeftButton"); RunTimers()
local nAlch = 0
for _, x in ipairs(H.list or {}) do if x.id or tostring(x.key or ""):find("^s?%d") then nAlch = nAlch + 1 end end
check("Alchimie, connue de personne : la page n'est pas vide", H.profSel == 171 and #(H.list or {}) > 20, #(H.list or {}))
check("dit : aucun de tes personnages n'a ce métier", clean(H.pageSub._text):find("Aucun de tes personnages n'a ce métier", 1, true) ~= nil, H.pageSub._text)
local red = false
for _, x in ipairs(H.list or {}) do if tostring(x.sub or ""):find("|cffff5050compétence", 1, true) then red = true end end
check("pas de compétence en rouge pour un métier que tu n'as pas", not red)

-- 4. « À apprendre » garde tes métiers seulement
H.profTab = "learn"; ns:ShowHub("profs"); RunTimers()
names = nav()
check("« À apprendre » garde le métier choisi (pas appris : ses rangs et ses maîtres)", H.profSel == 171 and clean(H.pageTitle._text):find("^Alchimie") and H.list[1].header, H.pageTitle._text)
names, by = nav(); by["Forge"]._scripts.OnClick(); RunTimers()
check("clic sur Forge : toujours « À apprendre », pour la forge", H.profTab == "learn" and H.profSel == 164 and clean(H.pageTitle._text):find("^Forge"), H.pageTitle._text)
H.navButtons["recipes:book"]._scripts.OnClick(H.navButtons["recipes:book"], "LeftButton"); RunTimers()
check("« Recettes » : celles du métier choisi", H.profTab == "book" and ns._CraftShown() == 164, ns._CraftShown())

-- 5. Aucun métier appris : les coûts restent consultables
ns.MyProfessions = function() return {} end
H.profTab = "cost"; H.profSel = nil; ns:ShowHub("profs"); RunTimers()
names = nav()
check("sans métier : la page s'ouvre sur le premier métier de fabrication", #names >= 7 and ns.isNum(H.profSel) and #(H.list or {}) > 0, #names)

-- 6. En anglais
do
  local lang = ns.LANG
  ns.LANG = "en"
  ns:ShowHub("profs"); RunTimers()
  check("anglais : la phrase est traduite", clean(H.pageSub._text):find("of your characters", 1, true) ~= nil, H.pageSub._text)
  ns.LANG = lang
end

print(fails == 0 and "COÛTS POUR TOUS LES MÉTIERS OK" or (fails .. " échec(s)"))
if fails > 0 then error(fails .. " échec(s)") end
