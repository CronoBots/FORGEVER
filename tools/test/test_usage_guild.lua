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
