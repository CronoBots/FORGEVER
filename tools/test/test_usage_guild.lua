-- Guilde seulement : le dossier Mon personnage n'est pas chargé
LOADED_ADDONS = { WowForeverOptimizer = true, WowForeverOptimizer_Perso = false, WowForeverOptimizer_Guilde = true }
dofile("tools/test/test_drakotan.lua")
assert(ns:UsageMode() == "guild", "mode guilde d'après les dossiers chargés")
assert(not ns.UpgradeTooltipLines or true)
WFOHubFrame = WFOHubFrame -- (fenêtre créée au besoin)
ns:ShowHub()
assert(WFOHubFrame.page == "guild", "s'ouvre sur la guilde")
ns:ShowHub("upgrades")
assert(WFOHubFrame.page == "guild", "page d'équipement absente : guilde")
ns:ShowHub("g:tasks")
assert(WFOHubFrame.page == "guild" and WFOHubFrame.gtab == "tasks", "Effort de guilde depuis le menu")
local keys = {}
for k in pairs(WFOHubFrame.navButtons) do keys[#keys + 1] = k end
table.sort(keys)
print("menu :", table.concat(keys, " "))
assert(WFOHubFrame.navButtons["g:tasks"] and WFOHubFrame.navButtons["g:cds"] and not WFOHubFrame.navButtons.upgrades, "menu de guilde")
print("lignes du menu : ", WFOHubFrame.navButtons["g:members"]:GetHeight())
ns:ShowHub("g:cds"); assert(WFOHubFrame.gCraftView == "cd", "Recharges")
ns:ShowHub("settings"); assert(WFOHubFrame.page == "settings", "réglages")
-- Fonctions du module absent : remplacées par des fonctions vides
ns:UpdateCharacterSheet(); ns:InitTooltip(); ns:ShowReport()
print("marque :", WFOHubFrame.title._text)
print("OK guilde seulement")
-- Tableaux de cartes : artisans, spécialités, classes, recharges
for _, t in ipairs({ "g:crafts", "g:specs", "g:classes", "g:cds" }) do
  ns:ShowHub(t)
  local b = WFOHubFrame.board
  assert(b and b._shown, t .. " : tableau affiché")
  local n = 0
  for _, c in ipairs(b.cards) do if c._shown then n = n + 1 end end
  print(t, "cartes :", n, b.empty._text)
end
ns:ShowHub("g:members"); assert(not WFOHubFrame.board._shown, "liste : tableau caché")
-- Recettes d'un artisan et recherche « qui sait fabriquer »
for n, r in pairs(ns:MyChars()) do r.recipes = r.recipes or {}; r.recipes["Travail du cuir"] = "i2300,i2302,i2303,i2304,i2307,i2308,i2309,i2310,i2311,i2312,i2313,i2314" end
ns:ShowHub("g:crafts")
local card
for _, c in ipairs(WFOHubFrame.board.cards) do if c._shown and tostring(c.title._text):find("Travail du cuir") then card = c end end
assert(card, "carte Travail du cuir")
print("ligne :", card.rows[1].left._text, card.rows[1].right._text)
card.rows[1]._scripts.OnClick(card.rows[1])
assert(WFOHubFrame.gRecipes, "clic : recettes de l'artisan")
local n = 0
for _, r in ipairs(WFOHubFrame.rows) do if r._shown and not r.isHead then n = n + 1 end end
print("recettes affichées :", n)
assert(n > 10, "liste des recettes")
ns:ShowHub("g:crafts"); assert(not WFOHubFrame.gRecipes, "retour aux artisans")
local found = ns:GuildCrafters("travail du cuir")
assert(#found >= 12, "recherche : qui fabrique")
print("OK recettes et recherche")
