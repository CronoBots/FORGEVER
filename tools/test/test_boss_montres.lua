-- Boss dont le butin est rangé sous un autre boss : montrés quand même sur la page du donjon (20/12/2026)
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Test" }
ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
local fails = 0
local function check(label, ok) print((ok and "OK     " or "ÉCHEC  ") .. label); if not ok then fails = fails + 1 end end
local function shown(zid, npc)
  for _, g in ipairs(ns:_InstanceContent(zid)) do if g.kind == "boss" and g.npc == npc then return #g.items end end
end
check("Terrasse du Façonneur : Snowtalon avec son butin", (shown(16667, 262297) or 0) >= 2)
check("Terrasse du Façonneur : Vitrix avec son butin", (shown(16667, 272561) or 0) >= 5)
check("Scholomance : le Voracien et dame Illucia Barov", shown(2057, 10507) and shown(2057, 10502))
check("Temple d'Atal'Hakkar : Morphaz et Hazzas", shown(1477, 5719) and shown(1477, 5722))
local once = {}
for _, g in ipairs(ns:_InstanceContent(16667)) do if g.kind == "boss" then once[g.npc] = (once[g.npc] or 0) + 1 end end
local dup = false
for _, n in pairs(once) do if n > 1 then dup = true end end
check("chaque boss une seule fois", not dup)
if fails > 0 then error(fails .. " échec(s)") end
print("BOSS MONTRÉS OK")
