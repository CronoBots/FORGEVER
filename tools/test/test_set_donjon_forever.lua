-- Set de donjon : Forever donne d'autres numéros aux quêtes de Deliana et Mokvar (84147…, 97411…). Le paladin de la
-- Horde et le chaman de l'Alliance n'ont que ceux-là ; une étape faite sous l'un ou l'autre numéro compte.
dofile("tools/test/test_drakotan.lua")
local fails = 0
local function check(label, ok) print((ok and "OK     " or "ÉCHEC  ") .. label); if not ok then fails = fails + 1 end end
local function has(t, v) for _, x in ipairs(t) do if x == v then return true end end return false end

local faction, class = "Horde", "PALADIN"
UnitFactionGroup = function() return faction end
UnitClass = function() return "Paladin", class end
local p = ns.DungeonSet()
check("paladin de la Horde : brassards 97411", has(p.steps[1].q, 97411))
check("paladin de la Horde : torse 97414", has(p.steps[#p.steps].q, 97414))
faction, class = "Alliance", "SHAMAN"
p = ns.DungeonSet()
check("chaman de l'Alliance : brassards 97447", has(p.steps[1].q, 97447))
faction, class = "Alliance", "MAGE"
p = ns.DungeonSet()
check("mage de l'Alliance : ancien et nouveau numéro", has(p.steps[1].q, 8907) and has(p.steps[1].q, 84149))
check("pas ceux d'une autre classe", not has(p.steps[1].q, 84150))
local n = 0
for _, f in pairs(ns._SetDonjonForeverIDs) do for _, l in pairs(f) do n = n + #l end end
check("72 numéros", n == 72)
print(fails == 0 and "TOUT VA BIEN" or (fails .. " ÉCHEC(S)"))
if fails > 0 then os.exit(1) end
