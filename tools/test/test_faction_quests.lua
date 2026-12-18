-- Camp des récompenses de quête : les quêtes de la Terrasse du Façonneur (zone 16985, ajoutée par Forever) valent
-- pour les deux camps (la base les marque tantôt Alliance, tantôt Horde ; le Trident du tueur de bêtes, récompense
-- d'une quête « Alliance », est porté par des chasseurs de la Horde). Les autres quêtes gardent leur camp.
dofile("tools/test/wowmock.lua")
-- Date figée avant l'ouverture des raids : le butin de raid passe devant ces pièces depuis
local T0 = os.time({ year = 2026, month = 12, day = 8, hour = 12 })
time = function(t) return t and os.time(t) or T0 end
date = function(f, t) return os.date(f, t or T0) end
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
local fails = 0
local function check(label, ok) print((ok and "OK     " or "ÉCHEC  ") .. label); if not ok then fails = fails + 1 end end

local TRIDENT = 279910
local d = ns.DBItem(TRIDENT)
check("Trident du tueur de bêtes : sans camp", d and d.fac == 0 and (d.src == "q:16985:95925" or d.src == "q:16667:95925"))
check("chasseur de la Horde : peut l'obtenir", ns:CanWear(d, 60))
for _, id in ipairs({ 279901, 279903, 279904, 279908, 279912 }) do
  local x = ns.DBItem(id)
  check("récompense de la Terrasse du Façonneur " .. id .. " : sans camp", x and x.fac == 0)
end
-- Les autres quêtes gardent le camp de la base (Sceau de Sylvanas : Horde)
check("autre quête : camp gardé (Sceau de Sylvanas, Horde)", ns.DBItem(6414) and ns.DBItem(6414).fac == 2)

-- Classement « Deux mains » du chasseur Maîtrise des bêtes : le Trident à sa place, juste après le 1er
local top = ns:SlotTop({ default = 6 }, "HUNTER_BM")
local g
for _, x in ipairs(top) do if x.key == "2h" then g = x end end
local pos, rank
for i, x in ipairs(g and g.items or {}) do if x.id == TRIDENT then pos, rank = i, x.rank end end
print("  deux mains :", g and #g.items, "Trident à la place", pos, "rang", rank)
check("Trident dans le classement des deux mains, 2e", pos == 2 and rank == 2)
check("le suivant est 3e", g and g.items[3] and g.items[3].rank == 3)

if fails > 0 then print("LUA ERROR " .. fails .. " échec(s)") os.exit(1) else print("CAMP DES QUÊTES OK") end
