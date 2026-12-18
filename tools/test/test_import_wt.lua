-- Reprise des réglages de What's Training (18/12/2026) : onglet de métier montré ou non, sa place, ses images
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Test" }
WT_HideProfessionTab, WT_ProfessionIcon, WT_SpellbookIcon, WT_ProfessionTabPosition = false, "workshop", "tome", "bottom"
local fails = 0
local function check(label, ok, why) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why ~= nil) and (" · " .. tostring(why)) or "")); if not ok then fails = fails + 1 end end
local ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
check("onglet de métier allumé (montré chez What's Training)", ns:ConfortOn("profLearnTab"))
check("image de l'onglet : atelier", ns:Confort("profLearnTabIcon") == "workshop", ns:Confort("profLearnTabIcon"))
check("image du bouton du grimoire : tome", ns:Confort("spellbookTrainerIcon") == "book11", ns:Confort("spellbookTrainerIcon"))
check("place : en bas", ns:Confort("profLearnTabPos") == "bottom", ns:Confort("profLearnTabPos"))
-- Une seule fois : un choix fait ensuite dans FORGEVER reste
ns:SetConfort("profLearnTabIcon", "recipe")
check("choix fait ensuite gardé", ns:Confort("profLearnTabIcon") == "recipe")
if fails > 0 then error(fails .. " échec(s)") end
print("OK reprise de What's Training")
