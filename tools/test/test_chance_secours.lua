-- Chance de butin de secours (20/12/2026, relecture de OneForAll : « Oui ») : quand Wowhead Forever n'a pas de relevé,
-- la chance de Classic (ou mesurée sur Forever) de DropFallbackData.lua, seulement pour le boss de l'objet
dofile("tools/test/wowmock.lua")
PLAYER = { class = "WARRIOR", level = 60, faction = "Horde", name = "Drakotan" }
local ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
local fails = 0
local function check(label, c, why) print((c and "OK     " or "ÉCHEC  ") .. label .. ((not c and why ~= nil) and (" · " .. tostring(why)) or "")); if not c then fails = fails + 1 end end

local n = 0
for _ in pairs(ns.DROP_FALLBACK) do n = n + 1 end
check("plus de 150 chances de secours", n >= 150, n)
local p, kills, est = ns.DropChance(3865, 6341)
check("6341 sur son boss (3865) : 6,2 % de Classic", p == 6.2 and kills == nil and est == "classic", tostring(p) .. " " .. tostring(est))
check("… pas sur un autre boss", ns.DropChance(3866, 6341) == nil)
local p2, _, est2 = ns.DropChance(0, 1454)
check("objet des monstres du donjon (1454) : chance des monstres", p2 ~= nil and est2 == "classic", p2)
-- Un relevé de Wowhead Forever passe toujours devant
local npc, raw = next(ns.DROP_RATES)
local id = raw:match("|(%d+):")
local pw, kw = ns.DropChance(npc, id)
check("relevé de Wowhead Forever d'abord (victoires connues)", pw ~= nil and (kw or 0) >= 20 or (pw == nil), tostring(pw) .. "/" .. tostring(kw))
local txt = ns:SourceText({ id = 6341, src = "d:209:3865:1" })
check("source : « (Classic) » derrière la chance", txt:find("(Classic)", 1, true) ~= nil, txt)
print(fails == 0 and "TOUT OK" or (fails .. " ÉCHEC(S)"))
os.exit(fails == 0 and 0 or 1)
