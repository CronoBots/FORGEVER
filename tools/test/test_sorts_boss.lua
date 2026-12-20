-- Sorts des boss (numéros de ForeverDungeons 0.24.1, licence MIT) et entrées des deux raids de Forever (20/12/2026,
-- « Sorts des boss, Entrées Hyjal et Profondeurs »)
dofile("tools/test/wowmock.lua")
PLAYER = { class = "WARRIOR", level = 60, faction = "Horde", name = "Drakotan" }
local ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); FireEvent("PLAYER_ENTERING_WORLD"); RunTimers()
local fails = 0
local function check(label, ok, why) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why ~= nil) and (" · " .. tostring(why)) or "")); if not ok then fails = fails + 1 end end

local n = 0
for _ in pairs(ns.BOSS_ABILITIES) do n = n + 1 end
check("plus de 280 boss avec leurs sorts", n >= 280, n)
local chill = ns.BossAbilities(259867)
check("Chillhowl : 8 sorts, Froid mordant en premier (1302609)", #chill == 8 and chill[1] == 1302609, #chill)
check("Ravus et Darlissa : les deux PNJ ont les sorts", #ns.BossAbilities(259905) > 0 and #ns.BossAbilities(259906) > 0)
check("Onyxia a ses sorts", #ns.BossAbilities(10184) > 0)
check("PNJ inconnu : aucun sort", #ns.BossAbilities(1) == 0)
local hy, bd = false, 0
for _, e in ipairs(ns.LIEUX.entrees) do
  for i = 4, #e do if e[i] == 16597 then hy = true elseif e[i] == 16871 then bd = bd + 1 end end
end
check("entrée du Sommet d'Hyjal sur la carte", hy)
check("deux portes des Profondeurs des Saisons", bd == 2, bd)
local notice = io.open("FORGEVER/NOTICE.md"):read("*a")
check("mention de ForeverDungeons et de sa licence MIT", notice:find("ForeverDungeons", 1, true) and notice:find("Alex", 1, true) and true)

print(fails == 0 and "TOUT OK" or (fails .. " ÉCHEC(S)"))
os.exit(fails == 0 and 0 or 1)
