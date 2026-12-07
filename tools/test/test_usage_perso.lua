-- Mon personnage : le dossier Guilde n'est pas chargé
LOADED_ADDONS = { WowForeverOptimizer = true, WowForeverOptimizer_Perso = true, WowForeverOptimizer_Guilde = false }
dofile("tools/test/test_drakotan.lua")
assert(ns:UsageMode() == "gear", "mode Mon personnage")
ns:ShowHub("guild")
assert(WFOHubFrame.page == "home", "guilde absente : tableau de bord")
assert(not WFOHubFrame.navButtons.guild and WFOHubFrame.navButtons.upgrades and WFOHubFrame.navButtons.instances and WFOHubFrame.navButtons.profs, "menu sans guilde")
for _, p in ipairs({ "home", "gear", "upgrades", "progress", "talents", "lookup", "wish", "bags", "ah", "instances", "rares", "attune", "profs", "pvp", "chars", "settings" }) do
  ns:ShowHub(p)
  assert(WFOHubFrame.page == p, "page " .. p)
end
print("OK mon personnage")
