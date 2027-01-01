-- Le menu rangé du 31/12/2026 (test_menu_cinq_points.lua), en anglais : les petits titres de groupe de Personnage et de
-- Guilde sont traduits, aucun ne reste en français.
dofile("tools/test/wowmock.lua")
GetLocale = function() return "enUS" end
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
GetGuildInfo = function() return "The Testers" end
ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
local fails = 0
local function check(label, ok, why) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why ~= nil) and (" · " .. tostring(why)) or "")); if not ok then fails = fails + 1 end end
ns:SetConfort("achievements", true)
ns:ShowHub("home")
local hub = WFOHubFrame
local function heads() local t = {}; for _, o in ipairs(hub.topNav.row) do if o.title then t[#t + 1] = o.head._text end end return table.concat(t, " / ") end
check("l'addon est en anglais", ns.LANG == "en", ns.LANG)
ns:ShowHub("talents")
check("Classe : titres traduits", heads() == "Your class / Pets / Training", heads())
ns:ShowHub("g:overview")
check("Guilde : titres traduits", heads() == "Members / Raids / Shared", heads())
for k, v in pairs({ reps = "Progress / Collections / My things", gear = "Catalog", instances = "Dungeons and raids / World", pvp = "Rewards / Compare", craftsum = "My professions / Tools" }) do ns:ShowHub(k); check(k .. " : titres traduits", heads() == v, heads()) end
print(fails == 0 and "MENU CINQ POINTS EN OK" or (fails .. " échec(s)"))
if fails > 0 then error(fails .. " échec(s)") end
