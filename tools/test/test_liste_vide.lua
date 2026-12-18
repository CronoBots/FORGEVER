-- Liste vide dans la fenêtre : message au milieu de la page sous une icône, et retour en haut à gauche ensuite (18/12/2026)
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Test" }
WFO_DB = { optsV = 10, usageMode = "all" }
local fails = 0
local function check(label, ok, why) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why ~= nil) and (" · " .. tostring(why)) or "")); if not ok then fails = fails + 1 end end
local ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
local hub
ns:ShowHub("home"); RunTimers(); hub = WFOHubFrame
local jh
rawset(hub.free, "SetJustifyH", function(_, v) jh = v end)
ns:ShowHub("wish"); RunTimers()
check("liste de souhaits vide : message", (hub.free:GetText() or ""):find("Ta liste est vide") ~= nil, hub.free:GetText())
check("icône montrée", hub.emptyIcon:IsShown())
check("message centré", jh == "CENTER", jh)
ns:ShowHub("trainer"); RunTimers()
check("page avec des lignes : plus d'icône", not hub.emptyIcon:IsShown())
check("texte libre revenu à gauche", jh == "LEFT", jh)
if fails > 0 then error(fails .. " échec(s)") end
print("OK liste vide")
