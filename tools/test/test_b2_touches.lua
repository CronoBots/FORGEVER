-- Lot B2 : touches qui ouvrent directement les talents, les livres de bibliothèque et les familiers (comme les touches
-- d'onglet de OneForAll), déclarées au jeu (Bindings.xml) avec leur nom dans Options › Raccourcis.
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Test" }
ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
local fails = 0
local function check(label, ok, why) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why ~= nil) and (" · " .. tostring(why)) or "")); if not ok then fails = fails + 1 end end

local xml = io.open("FORGEVER/Bindings.xml"):read("*a")
for _, k in ipairs({ { "TALENTS", "talents", "Talents" }, { "BOOKS", "books", "Livres de bibliothèque" }, { "PETS", "pets", "Familiers" } }) do
  check("touche " .. k[1] .. " déclarée au jeu", xml:find('name="FORGEVER_' .. k[1] .. '" category="FORGEVER">FORGEVER_Key("' .. k[2] .. '")', 1, true) ~= nil)
  check("touche " .. k[1] .. " : son nom", _G["BINDING_NAME_FORGEVER_" .. k[1]] == k[3], _G["BINDING_NAME_FORGEVER_" .. k[1]])
  FORGEVER_Key(k[2])
  check("touche " .. k[1] .. " : la page s'ouvre", WFOHubFrame and WFOHubFrame:IsShown() and WFOHubFrame.page == k[2], WFOHubFrame and WFOHubFrame.page)
  FORGEVER_Key(k[2])
  check("touche " .. k[1] .. " : deuxième appui, la fenêtre se ferme", not WFOHubFrame:IsShown())
end
-- Chaque touche déclarée a son nom (aucune ligne vide dans Options › Raccourcis)
local n = 0
for name in xml:gmatch('name="(FORGEVER_[%u_]+)"') do
  n = n + 1
  check("nom affiché : " .. name, type(_G["BINDING_NAME_" .. name]) == "string" and _G["BINDING_NAME_" .. name] ~= "")
end
check("toutes les touches comptées (sans celle des jeux de la guilde, retirés le 13/12/2026)", n >= 20, n)

print(fails == 0 and "TOUCHES B2 OK" or (fails .. " échec(s)"))
if fails > 0 then os.exit(1) end
