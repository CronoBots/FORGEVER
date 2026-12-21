-- Listes (21/12/2026, choix « Liste et détail ») : le détail toujours à droite, celui de la première ligne tant que
-- rien n'est choisi ; une liste vide prend toute la largeur.
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Test" }
WFO_DB = { optsV = 10, usageMode = "all" }
local ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
local fails = 0
local function check(label, ok, why) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why ~= nil) and (" · " .. tostring(why)) or "")); if not ok then fails = fails + 1 end end
ns:ShowHub("upgrades"); RunTimers()
local hub = WFOHubFrame
local function firstItem() for _, d in ipairs(hub.list) do if not d.header and d.id then return d end end end
check("détail affiché sans clic", hub.detailShown == true and hub.detail:IsShown())
check("c'est celui de la première ligne", hub.selData == firstItem() and hub.selData ~= nil)
local rows = {}
for _, r in ipairs(hub.rows) do if r:IsShown() and not r.isHead then rows[#rows + 1] = r end end
rows[2]._scripts.OnClick(rows[2], "LeftButton"); RunTimers()
check("clic sur une autre ligne : son détail", hub.selData and hub.selData.id ~= firstItem().id, hub.selData and hub.selData.id)
local id = hub.selData.id
for _, r in ipairs(hub.rows) do if r:IsShown() and r.data and r.data.id == id then r._scripts.OnClick(r, "LeftButton") break end end
RunTimers()
check("second clic : le détail reste", hub.detail:IsShown() and hub.selData and hub.selData.id == id)
ns:ShowHub("lookup"); RunTimers()
check("liste vide : pas de détail", hub.detailShown == false and not hub.detail:IsShown())
if fails > 0 then error(fails .. " échec(s)") end
print("LISTE ET DÉTAIL OK")
