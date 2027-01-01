-- Pas d'à-coup (01/01/2027) : ce qui revient souvent ne refait pas un gros calcul d'un seul tenant. On compte le travail,
-- pas les millisecondes : le résultat est le même sur tous les ordinateurs.
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Fluide" }
ns = LoadAddon("FORGEVER"); FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
local fails = 0
local function check(label, ok, why) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why ~= nil) and (" · " .. tostring(why)) or "")); if not ok then fails = fails + 1 end end
local function count(obj, name) local real, n = obj[name], { 0 }; obj[name] = function(...) n[1] = n[1] + 1; return real(...) end; return n, function() obj[name] = real end end
EQUIPPED[1] = LINK(13404); FireEvent("PLAYER_EQUIPMENT_CHANGED", 1); RunTimers()

-- Les meilleures pièces : une seule comparaison pour les 1, 3 et 200 premières, et les mêmes pièces
ns:InvalidateCaches("equip")
local n, undo = count(ns, "CompareToEquipped")
local all = ns:BestInGame(200); local once = n[1]
local three, one = ns:BestInGame(3), ns:BestInGame(1)
check("comparées une seule fois", once > 100 and n[1] == once, once .. " puis " .. n[1]); undo()
local same, cut = true, true
for i, r in ipairs(all) do
  for k = 1, math.min(3, #r.list) do if three[i].list[k] ~= r.list[k] then same = false end end
  if one[i].list[1] ~= r.list[1] or #one[i].list > 1 or #three[i].list > 3 or one[i].skipped ~= r.skipped then cut = false end
end
check("les mêmes pièces, dans le même ordre", same and cut and #three == #all)

-- Page Équipement : pas plus de lignes préparées que de lignes montrées
ns:ShowHub("gear"); RunTimers()
ns._PlanView.lo, ns._PlanView.hi = false, 60
local lines = ns._PlanLists.up()
check("150 lignes au plus, les plus gros gains d'abord", #lines > 20 and #lines <= 150 and lines[1]._p >= lines[#lines]._p, #lines)
local sorted = true; for i = 2, #lines do if lines[i]._p > lines[i - 1]._p then sorted = false end end
check("… bien rangées", sorted)

-- Une pièce changée, accueil ouvert : préparé par petits bouts avant d'être refait, une seule fois
ns:ShowHub("home"); RunTimers()
local shows, undoS = count(ns, "ShowHub")
local most, parts, real = 0, 0, ns.CompareToEquipped
local calls = 0; ns.CompareToEquipped = function(...) calls = calls + 1; return real(...) end
EQUIPPED[1] = LINK(15062); FireEvent("PLAYER_EQUIPMENT_CHANGED", 1); EQUIPPED[1] = LINK(13404); FireEvent("PLAYER_EQUIPMENT_CHANGED", 1)
local stop, turns = NOW + 1, 0
while #TIMERS > 0 and turns < 400 do
  local b = 1; for i = 2, #TIMERS do if TIMERS[i].t < TIMERS[b].t or TIMERS[i].t == TIMERS[b].t and TIMERS[i].s < TIMERS[b].s then b = i end end
  if TIMERS[b].t > stop then break end
  local t = table.remove(TIMERS, b); NOW = math.max(NOW, t.t); calls = 0; t.fn(); turns = turns + 1
  if calls > 0 and shows[1] == 0 then parts = parts + 1; most = math.max(most, calls) end
end
check("accueil refait une fois", shows[1] == 1, shows[1])
check("… après des comparaisons par petits bouts", parts >= 5, parts .. " / " .. most)
ns.CompareToEquipped = real; undoS(); WFOHubFrame:Hide()
-- Fenêtre fermée : rien n'est refait
shows, undoS = count(ns, "ShowHub"); FireEvent("BAG_UPDATE_DELAYED"); FireEvent("PLAYER_EQUIPMENT_CHANGED", 1); RunTimers()
check("fenêtre fermée : aucune page refaite", shows[1] == 0, shows[1]); undoS()
if fails > 0 then os.exit(1) end
