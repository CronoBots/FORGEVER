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
-- Liste BiS d'une autre classe
P.hi = 60
ns._WhoPick("ROGUE:ROGUE_SUB")
local first, want
for _, r in ipairs(ns._PlanLists.bis()) do if r.id then first = first or r end end
want = ns:OtherClassBis("ROGUE_SUB")[1].items[1].id
check("liste BiS du voleur Finesse", first and first.id == want and first.right:find("^BiS"), first and first.id)
check("bouton : la classe et la spé", ns._WhoLabel("ROGUE", "ROGUE_SUB"):find("Finesse", 1, true), ns._WhoLabel("ROGUE", "ROGUE_SUB"))
local pre = ns:OtherClassBis("ROGUE_SUB"); ns:SetBisMode("raid"); local raid = ns:OtherClassBis("ROGUE_SUB"); ns:SetBisMode("pre")
local diff = false
for i, g in ipairs(raid) do if not pre[i] or pre[i].items[1].id ~= g.items[1].id then diff = true end end
check("objectif Raid : la liste de raid de l'autre classe", diff)
local n = 0; for _, e in ipairs(ns._WhoEntries("HUNTER", ns:GetProfileKey())) do if e.header then n = n + 1 end end
check("toutes les classes au choix", n == 9, n)
ns._WhoPick("HUNTER:" .. ns:GetProfileKey())
check("retour à ta spé", #ns._PlanLists.bis() > 0)
if fails > 0 then print("LUA ERROR " .. fails .. " échec(s)") end
