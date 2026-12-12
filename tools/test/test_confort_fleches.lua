-- Flèche des sacs : verte, ou jaune pour une armure plus légère que celle de la classe (option « arrowTiers »)
dofile("tools/test/wowmock.lua")
PLAYER = { class = "WARRIOR", level = 60, faction = "Horde", name = "Test" }
ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
local fails = 0
local function check(label, ok, why) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why ~= nil) and (" · " .. tostring(why)) or "")); if not ok then fails = fails + 1 end end
-- Une pièce de chaque type d'armure, une cape et une arme
local function find(loc, cls, sub)
  local ids = {}
  for id in pairs(ns.ITEMS_DB) do ids[#ids + 1] = id end
  table.sort(ids)
  for _, id in ipairs(ids) do local d = ns.DBItem(id); if d.loc == loc and d.cls == cls and d.sub == sub and d.mask == 0 and d.req >= 45 then return LINK(id) end end
end
local cuir, plaques, cape = find("INVTYPE_LEGS", 4, 2), find("INVTYPE_LEGS", 4, 4), find("INVTYPE_CLOAK", 4, 1)
check("guerrier 60 : le cuir est plus léger, les plaques et la cape non", ns:LighterArmor(cuir) and not ns:LighterArmor(plaques) and not ns:LighterArmor(cape))
BAGS[0][1], BAGS[0][2] = cuir, plaques
local cf = MockFrame.new("ContainerFrame1"); cf._id = 0; cf.size = 2; cf._shown = true
for j = 1, 2 do local b = MockFrame.new("ContainerFrame1Item" .. j); b._id = j end
-- Couleurs posées sur les flèches
local tinted = {}
for j = 1, 2 do
  local b = _G["ContainerFrame1Item" .. j]
  local t = b:CreateTexture()
  rawset(t, "SetVertexColor", function(_, r, g, bl) tinted[j] = bl == 0 and "jaune" or "vert" end)
  rawset(t, "SetDesaturated", function() end)
  rawset(t, "wfoLighter", false)
  rawset(b, "WFOArrow", t)
end
ns.IsUpgrade = function() return true, 10 end
ns.CanUseBagItem = function() return true end
ns:UpdateBagArrows()
check("option coupée : flèches vertes", ContainerFrame1Item1.WFOArrow._shown and tinted[1] ~= "jaune" and tinted[2] ~= "jaune")
ns:SetConfort("arrowTiers", true); RunTimers()
check("option active : jaune pour le cuir, vert pour les plaques", tinted[1] == "jaune" and tinted[2] ~= "jaune", tostring(tinted[1]) .. " " .. tostring(tinted[2]))
ns:SetConfort("arrowTiers", false); RunTimers()
check("option recoupée : tout redevient vert", tinted[1] == "vert")
-- Double flèche : la pièce améliore ta spé ET l'ensemble d'une autre de tes spés (option « setArrows »)
ns.opts.bagArrows, ns.opts.setArrows = true, true
local OTHER = { [cuir] = true, [plaques] = true }
ns.IsUpgrade = function(_, link) return link == cuir, 10 end
ns.OtherSetGain = function(_, link) if OTHER[link] then return "WARRIOR_PROT", 5, 3 end end
ns:UpdateBagArrows()
local both = ns._BagBothArrows
check("améliore les deux spés : deux flèches", ContainerFrame1Item1.WFOArrow._shown and both[ContainerFrame1Item1] and both[ContainerFrame1Item1]._shown)
check("seulement l'autre spé : une flèche bleue, pas deux", ContainerFrame1Item2.WFOArrow._shown and not (both[ContainerFrame1Item2] and both[ContainerFrame1Item2]._shown))
OTHER[cuir] = nil; ns:UpdateBagArrows()
check("seulement ta spé : plus de deuxième flèche", ContainerFrame1Item1.WFOArrow._shown and not both[ContainerFrame1Item1]._shown)
OTHER[cuir] = true; ns.opts.setArrows = false; ns:UpdateBagArrows()
check("flèches bleues coupées : jamais deux flèches", not both[ContainerFrame1Item1]._shown)
print(fails == 0 and "FLÈCHES OK" or (fails .. " ÉCHEC(S)"))
os.exit(fails == 0 and 0 or 1)
