-- Mon personnage : la partie Guilde ne tourne pas
WFO_DB = { usageMode = "gear" }
dofile("tools/test/test_drakotan.lua")
assert(ns:UsageMode() == "gear", "mode Mon personnage")
ns:ShowHub("guild")
assert(WFOHubFrame.page == "home", "guilde absente : tableau de bord")
assert(not WFOHubFrame.navButtons.guild and WFOHubFrame.navButtons.upgrades and WFOHubFrame.navButtons.instances and WFOHubFrame.navButtons.profs, "menu sans guilde")
for _, p in ipairs({ "home", "gear", "upgrades", "talents", "lookup", "wish", "bags", "ah", "instances", "attune", "profs", "pvp", "chars", "settings" }) do
  ns:ShowHub(p)
  assert(WFOHubFrame.page == p, "page " .. p)
end
ns:ShowHub("progress")
assert(WFOHubFrame.page == "home", "ancienne page Progression : le tableau de bord")
print("OK mon personnage")
-- Jeux de guilde (13/12/2026) : ils font partie de l'espace guilde, absent ici ; un ancien choix allumé ne les lance pas
IsInGuild = function() return true end
assert(not ns._ConfortPartOn("guildGames") and ns._ConfortPartOn("bagSort"), "aides du côté guilde arrêtées")
ns:SetConfort("guildGames", true); RunTimers()
assert(not ns.GuildGamesOn(), "jeux jamais lancés sans espace guilde")
SCREEN = {}
ns:ShowGuildGames()
assert(FORGEVERJeux == nil and SCREEN[1] and SCREEN[1]:find("espace guilde", 1, true), "on dit pourquoi : " .. tostring(SCREEN[1]))
print("OK jeux sans espace guilde")
