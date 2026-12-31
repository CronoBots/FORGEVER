-- Récompenses de quête sans niveau écrit : proposées au niveau de leur quête ; liste BiS des autres classes (22/12/2026)
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 30, faction = "Horde", name = "Test" }
ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
local fails = 0
local function check(l, ok, v) print((ok and "OK     " or "ÉCHEC  ") .. l .. (v ~= nil and ("  · " .. tostring(v)) or "")); if not ok then fails = fails + 1 end end
local d = ns.DBItem(1490)
check("pièce sans niveau : celui de sa quête", d.req <= 1 and ns.LevelToGet(d) >= 30, ns.LevelToGet(d))
check("quête inconnue : d'après la pièce", ns.LevelToGet({ req = 1, ilvl = 50, src = "q:1:999999" }) == 45)
check("butin : son propre niveau", ns.LevelToGet({ req = 12, ilvl = 50, src = "d:1:2:1" }) == 12)
local bad, seen = 0, 0
for _, l in pairs(ns:WearableIndex().byLoc) do for _, x in ipairs(l) do if x.src:sub(1, 2) == "q:" then seen = seen + 1; if ns.LevelToGet(x) > 30 then bad = bad + 1 end end end end
check("suggestions au niveau 30 : aucune quête trop haute", bad == 0 and seen > 0, seen .. " quêtes, " .. bad .. " trop hautes")
ns:ShowHub("gear"); RunTimers()
local P = ns._PlanView
P.hi = 30
bad, seen = 0, 0
for _, r in ipairs(ns._PlanLists.up()) do if r.id then seen = seen + 1; if ns.LevelToGet(ns.DBItem(r.id)) > 30 then bad = bad + 1 end end end
check("filtre au niveau 30", bad == 0 and seen > 0, seen .. " objets")
-- Liste BiS sous le niveau 60 : les pièces de ces niveaux, jamais celles du donjon 2 (sans niveau requis dans le jeu)
check("donjon 2 : une pièce de niveau 60", ns.LevelToGet({ req = 1, ilvl = 65, src = "v:1637:1" }) == 60)
for _, who in ipairs({ "HUNTER:" .. ns:GetProfileKey(), "ROGUE:ROGUE_SUB", "MAGE:MAGE_FIRE" }) do
  ns._WhoPick(who); bad, seen = 0, 0
  local t0, l = os.clock(), ns._PlanLists.bis()
  for _, r in ipairs(l) do if r.id then seen = seen + 1; local x = ns.DBItem(r.id); if ns.LevelToGet(x) > 30 or (x.ilvl or 0) > 45 then bad = bad + 1; print(r.id, x.ilvl, x.src) end end end
  check("liste BiS jusqu'au niveau 30 : " .. who, bad == 0 and seen > 30, seen .. " pièces, " .. bad .. " trop hautes, " .. math.floor((os.clock() - t0) * 1000) .. " ms")
end
P.lo = 20; bad = 0
for _, r in ipairs(ns._PlanLists.bis()) do if r.id and ns.LevelToGet(ns.DBItem(r.id)) < 20 then bad = bad + 1 end end
check("niveaux 20 à 30 : rien en dessous", bad == 0); P.lo = false
-- Liste BiS d'une autre classe
P.hi = 60
ns._WhoPick("ROGUE:ROGUE_SUB")
local first, want
for _, r in ipairs(ns._PlanLists.bis()) do if r.id then first = first or r end end
want = ns:OtherClassBis("ROGUE_SUB")[1].items[1].id
check("liste BiS du voleur Finesse", first and first.id == want and first.right:find("^BiS"), first and first.id)
ns:ShowHub("bislist"); local sel; for _, b in ipairs(ns._PlanFrame.who.specs) do if b.on and b:IsShown() then sel = b.label:GetText() end end
check("barre : le nom de la spé", sel and sel:find("Finesse", 1, true), sel)
local pre = ns:OtherClassBis("ROGUE_SUB"); ns:SetBisMode("raid"); local raid = ns:OtherClassBis("ROGUE_SUB"); ns:SetBisMode("pre")
local diff = false
for i, g in ipairs(raid) do if not pre[i] or pre[i].items[1].id ~= g.items[1].id then diff = true end end
check("objectif Raid : la liste de raid de l'autre classe", diff)
local n = #ns._PlanFrame.who.classes
check("toutes les classes au choix", n == 9, n)
ns._WhoPick("HUNTER:" .. ns:GetProfileKey())
check("retour à ta spé", #ns._PlanLists.bis() > 0)
-- Pièces déjà à toi (31/12/2026, « je l'ai et ça ne me le met pas à droite ») : une coche devant « BiS n », pour ton
-- personnage seulement ; portée ou dans les sacs, le survol le dit
do
  local ids = {}
  for _, r in ipairs(ns._PlanLists.bis()) do if r.id then ids[#ids + 1] = r.id end end
  local A, B = ids[1], ids[2]
  local wasOwn, wasEq = ns.OwnedCount, ns.Equipped
  ns.OwnedCount = function(_, id) return id == A and 1 or 0 end
  ns.Equipped = function() return { links = { [1] = "|Hitem:" .. B .. "::::::::60:::::|h[x]|h" } } end
  ns._PlanOwnForget()
  local rows, ticks = {}, 0
  for _, r in ipairs(ns._PlanLists.bis()) do if r.id then rows[r.id] = rows[r.id] or r; if r.own then ticks = ticks + 1 end end end
  check("pièce dans tes sacs : coche verte devant « BiS »", rows[A].own == "bags" and rows[A].right:find("^|cff40ff40✓|r BiS %d") ~= nil and tostring(rows[A].extraTip):find("Tu l'as", 1, true) ~= nil, rows[A].right)
  check("pièce portée : coche aussi, « Tu la portes »", rows[B].own == "worn" and rows[B].right:find("✓", 1, true) ~= nil and tostring(rows[B].extraTip):find("Tu la portes", 1, true) ~= nil, rows[B].right)
  local none = 0
  for id, r in pairs(rows) do if id ~= A and id ~= B and (r.own or r.right:find("✓", 1, true)) then none = none + 1 end end
  check("les autres pièces : pas de coche", none == 0, none)
  ns._WhoPick("ROGUE:ROGUE_SUB")
  local other = 0
  for _, r in ipairs(ns._PlanLists.bis()) do if r.own then other = other + 1 end end
  check("liste d'une autre classe : jamais de coche", other == 0, other)
  ns._WhoPick("HUNTER:" .. ns:GetProfileKey())
  ns.OwnedCount, ns.Equipped = wasOwn, wasEq
  ns._PlanOwnForget()
end
if fails > 0 then print("LUA ERROR " .. fails .. " échec(s)") end
