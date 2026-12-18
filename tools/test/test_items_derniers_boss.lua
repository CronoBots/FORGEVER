-- Butin des quatre derniers boss des Profondeurs des Saisons (ouverts le 15/12/2026) : dans la base d'objets, rangé
-- dans le raid (Darlissa quand Wowhead Forever le dit, sinon le raid sans boss), donc classé (demandé le 18/12/2026).
dofile("tools/test/wowmock.lua")
PLAYER = { class = "PRIEST", level = 60, faction = "Horde", name = "Test" }
local ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
local fails = 0
local function check(label, ok, info) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and info) and (" · " .. tostring(info)) or "")); if not ok then fails = fails + 1 end end
local function src(id) local d = ns.DBItem(id); return d and d.src or nil end
check("Étreinte de Darlissa : tombe sur Darlissa", src(278964) == "d:16871:259906:2", src(278964))
check("Darlissa a un nom", ns.NpcName(259906) == "Darlissa", ns.NpcName(259906))
for _, id in ipairs({ 278940, 278913, 279498, 280212, 278965, 278975 }) do
  check("objet " .. id .. " : dans le raid, boss pas encore connu", src(id) == "d:16871:-1:2", src(id))
end
local d = ns.DBItem(278913)
check("Cœur d'Umbrinoth : « boss pas encore connu », pas les monstres", d and ns:SourceText(d):find("^Raid : boss pas encore connu") ~= nil, d and ns:SourceText(d))
local inRank = false
for _, x in ipairs((ns:SlotTop(50)[2] or {}).items or {}) do if x.id == 278913 then inRank = true end end
ns:SetBisMode("raid")
for _, g in ipairs(ns:SlotTop(50)) do for _, x in ipairs(g.items) do if x.id == 278913 then inRank = true end end end
check("Cœur d'Umbrinoth : classé dans la liste de raid", inRank)
ns:SetBisMode("pre")
-- Monstre nommé hors du chemin des boss (Mopes, Repaire des Noiregueules, placé là par WoWSims le 18/12/2026) :
-- son butin va avec les monstres de l'instance, l'infobulle garde son nom
local z = ns:InstanceIndex()[16554]
local inMobs = false
for _, id in ipairs(z and z.bosses[0] or {}) do if id == 280081 then inMobs = true end end
check("Mopes : pas un boss, son butin avec les monstres du donjon", inMobs and not (z.bosses[247412]))
check("Mopes : l'infobulle le nomme", ns:SourceText(ns.DBItem(280081)):find("Mopes", 1, true) ~= nil, ns:SourceText(ns.DBItem(280081)))
if fails > 0 then error(fails .. " échec(s)") end
print("OK butin des derniers boss")
