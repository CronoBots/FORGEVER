-- Caractéristiques cachées par le jeu en champ de bataille : les dernières lues restent, même après un /reload (22/12/2026)
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Test" }
local hidden = false
UnitStat = function(_, i) if hidden then return nil end return 100, 100 + i, 5, 0 end
local function start() EVENT_FRAMES = {}; ns = LoadAddon("FORGEVER"); FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); FireEvent("PLAYER_ENTERING_WORLD"); RunTimers(); ns:ShowHub("gear"); RunTimers() end
local fails = 0
local function check(l, ok, v) print((ok and "OK     " or "ÉCHEC  ") .. l .. (v ~= nil and ("  · " .. tostring(v)) or "")); if not ok then fails = fails + 1 end end
local function val() return WFOHubFrame.armory.stats[1].val._text end
start(); local a = val()
check("lues hors combat", a and a:find("%d") ~= nil, a)
hidden = true; start()
check("cachées après un rechargement : les dernières connues", val() == a, val())
if fails > 0 then print("LUA ERROR " .. fails .. " échec(s)") end
