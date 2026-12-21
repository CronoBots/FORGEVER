-- Mon personnage : la partie Guilde ne tourne pas
WFO_DB = { usageMode = "gear" }
dofile("tools/test/test_drakotan.lua")
assert(ns:UsageMode() == "gear", "mode Mon personnage")
ns:ShowHub("guild")
assert(WFOHubFrame.page == "home", "guilde absente : tableau de bord")
assert(not WFOHubFrame.navButtons.guild and WFOHubFrame.navButtons.upgrades and WFOHubFrame.navButtons.instances and WFOHubFrame.navButtons.recipes, "menu sans guilde")
for _, p in ipairs({ "home", "gear", "upgrades", "talents", "lookup", "wish", "bags", "ah", "instances", "attune", "profs", "pvp", "chars", "settings" }) do
  ns:ShowHub(p)
  assert(WFOHubFrame.page == p, "page " .. p)
end
ns:ShowHub("progress")
assert(WFOHubFrame.page == "home", "ancienne page Progression : le tableau de bord")
print("OK mon personnage")
