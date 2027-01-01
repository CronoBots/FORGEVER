-- Métiers › Coûts et bénéfices : filtre de compétence, recettes pas encore apprises, sélection (clic droit) avec ce
-- qu'elle coûte et rapporte, et ajout à la liste de courses (lot E de la revue du 12/12/2026)
dofile("tools/test/test_drakotan.lua")
local fails = 0
local function check(label, ok, why) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why) and (" · " .. tostring(why)) or "")); if not ok then fails = fails + 1 end end
local function clean(s) return (tostring(s or ""):gsub("|T.-|t", ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
ns.charKey = "Drakotan-"
-- Barre de fer (3575, sort 3307, compétence 125) et un heaume de test
ns.db.crafts = {
  [3575] = { n = "Barre de fer", p = "Forge", m = 1, r = { [2772] = 1 }, by = { ["Drakotan-"] = true } },
  [7915] = { n = "Heaume test", p = "Forge", m = 1, r = { [3575] = 2, [2321] = 1 }, by = { ["Drakotan-"] = true } },
}
ns.db.syncVendor = { [2321] = "100~~" }
local d = ns:AHData()
d.t = time()
d.prices[2772] = { p = 3000, n = 10 }
d.prices[3575] = { p = 8000, n = 5 }
d.prices[7915] = { p = 50000, n = 1 }
ns.MyProfessions = function() return { { name = "Forge", rank = 250, max = 300, skillLine = 164 } } end
ns:ShowHub("profs")
local H = WFOHubFrame
H.profTab = "cost"
ns:ShowHub("profs")
local function list()
  local t = {}
  for i = 1, #(H.list or {}) do t[#t + 1] = H.list[i] end
  return t
end
local function find(pat) for _, x in ipairs(list()) do if clean(x.title or x.header):find(pat, 1, true) then return x end end end
check("page : le heaume chiffré", find("Heaume test") ~= nil)

-- Recettes pas encore apprises : celles du métier, avec leurs composants
H.costUnknown = true
ns:ShowHub("profs")
local unknown = 0
for _, x in ipairs(list()) do if clean(x.sub):find("pas encore apprise", 1, true) then unknown = unknown + 1 end end
check("pas encore apprises : ajoutées, marquées", unknown > 50, unknown)
-- Compétence : seulement celles qui font encore progresser à 250
H.costSkill = "up"
ns:ShowHub("profs")
local bad, n = 0, 0
for _, x in ipairs(list()) do
  local key = tostring(x.key or ""):match("^craft:(.+)$")
  if key then
    n = n + 1
    local e = tonumber(key) and ns:RecipeBySpell(ns.RecipeSpellOfItem(tonumber(key)) or 0) or ns:RecipeBySpell(tonumber(key:match("^s(%d+)$")) or 0)
    if e and not (e.skill <= 250 and e.gr > 250) then bad = bad + 1 end
  end
end
check("qui te font progresser : rien de gris, rien de trop haut", n > 0 and bad == 0, n .. " / " .. bad)
check("barre de fer (grise à 250) retirée", find("Barre de fer") == nil)
H.costSkill, H.costUnknown = false, false

-- Sélection : clic droit, total investi et bénéfice
ns:ShowHub("profs")
local helm = find("Heaume test")
helm.onRightClick()
local sel = find("Sélection : 1 recette")
check("sélection : une ligne en tête, avec coût et bénéfice", sel and clean(sel.sub):find("Une fabrication de chaque", 1, true) and sel.right, sel and clean(sel.sub))
check("la recette choisie est cochée", clean(find("Heaume test").title) ~= "" and find("Heaume test").title:find("ReadyCheck", 1, true) ~= nil)
-- Ajouter la sélection à la liste de courses
local opened = false
local oldOpen = ns.OpenCraftList
ns.OpenCraftList = function() opened = true end
ns:CraftListClear()
for i = 1, 6 do local b = H.toolButtons[i]; if b and b._shown ~= false and clean(b.text and b.text._text):find("Ajouter à mes courses", 1, true) then b:GetScript("OnClick")(b) end end
ns.OpenCraftList = oldOpen
check("ajoutée à la liste de courses", opened and #ns:CraftList() == 1, #ns:CraftList())
find("Heaume test").onRightClick()
check("clic droit encore : retirée", find("Sélection :") == nil)

-- HV : améliorations en vente pour un de tes autres personnages (son équipement lu à sa dernière connexion)
do
  ns:UpdateMyRecord()
  local mine = ns:MyChars()[ns.GuildMe()]
  local alt = {}
  for k, v in pairs(mine) do alt[k] = v end
  alt.gear = ("0.0,"):rep(18) .. "0.0" -- rien sur lui : tout l'améliore
  ns:MyChars()["Autre Perso-"] = alt
  local pick
  for id in pairs(ns.ITEMS_DB) do
    local it = ns.DBItem(id)
    if it and it.loc == "INVTYPE_CHEST" and it.req <= 60 and ns.ClassCanWear(it, alt.class, 60) and (not pick or id < pick) then pick = id end
  end
  d.prices[pick] = { p = 12345, n = 1 }
  d.t = time() + 1
  local ups = ns:AHUpgradesFor("Autre Perso-")
  local found
  for _, x in ipairs(ups) do if x.id == pick then found = x end end
  check("autre personnage : la pièce en vente l'améliore", found and found.gain > 0 and found.price == 12345, pick)
  check("gardé tant que les prix ne changent pas", ns:AHUpgradesFor("Autre Perso-") == ups)
  H.ahFor = "Autre Perso-"
  ns:ShowHub("ah")
  local row
  for i = 1, #(H.list or {}) do if H.list[i].id == pick then row = H.list[i] end end
  check("page HV « Pour » cet autre personnage : la pièce y est", row ~= nil and H.pageTitle._text == "Hôtel des ventes · Acheter")
  H.ahFor = false
end

if fails > 0 then print(fails .. " ÉCHEC(S)") os.exit(1) end
print("BÉNÉFICES OK")
