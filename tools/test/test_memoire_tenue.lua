-- Mémoire tenue (02/01/2027, page « Mémoire de tes addons » : 93,5 Mo gardés par FORGEVER) : un gros relevé de l'hôtel
-- des ventes ne laisse presque rien derrière lui. Le menu ne demande que le nombre d'améliorations en vente, la page garde
-- des lignes courtes, et tout est rendu une minute après la fermeture de la fenêtre.
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
local fails = 0
local function check(label, ok, why) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why ~= nil) and (" · " .. tostring(why)) or "")); if not ok then fails = fails + 1 end end
local clock = 1000
function GetTime() return clock end
ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); for _ = 1, 30 do RunTimers() end
local function ko() collectgarbage(); collectgarbage(); return collectgarbage("count") end

-- Un relevé comme après un scan complet : des prix, et des milliers de « … de l'aigle »
local d = ns:AHData()
d.prices, d.variants, d.variantsV, d.t = {}, {}, 2, time() - 600
local hour = math.floor(d.t / 3600)
local ids, seen = {}, 0
for id in pairs(ns.VARIANT_ITEMS) do ids[#ids + 1] = id end
table.sort(ids)
ns.db.ahSuffix = {}
for _, id in ipairs(ids) do
  local it, vs = ns.DBItem(id), ns.VariantsOf(id)
  if it and vs and ns:CanWear(it) and seen < 3000 then
    local t = {}
    for i, v in ipairs(vs) do if i <= 12 then ns.db.ahSuffix[v.list] = v.list; t[#t + 1] = v.list .. ":" .. (1000 + id % 500 + i) .. "@" .. hour; seen = seen + 1 end end
    d.variants[id] = table.concat(t, ",")
  end
end
for id in pairs(ns.ITEMS_NAME) do d.prices[id] = { p = 100 + id % 900, n = 1 } end
check("relevé de test : des milliers de variantes (" .. seen .. ")", seen > 1500)

-- 1) Le nombre seul ne garde rien
local a = ko()
local n = ns:AHUpgrades({ count = true })
local b = ko()
check("le menu reçoit un nombre (" .. tostring(n) .. ")", type(n) == "number" and n > 300)
check("compter ne garde presque rien (" .. math.floor(b - a) .. " Ko)", b - a < 400, b - a)

-- 2) La liste entière : le même nombre, des lignes courtes
local list = ns:AHUpgrades()
local c = ko()
check("liste entière : le même nombre", #list == n)
check("moins de 450 octets par ligne (" .. math.floor((c - b) * 1024 / #list) .. ")", (c - b) * 1024 / #list < 450)
check("nombre demandé, liste déjà là : rien à recompter", ns:AHUpgrades({ count = true, soon = true }) == n and ns._AHUpgradesJobs() == 0)
local suf, plain
for _, x in ipairs(list) do if x.suf then suf = suf or x else plain = plain or x end end
check("une variante a toujours sa fiche et son lien", suf and suf.d == ns.DBItem(suf.id) and suf.link == ns.AHVariantLink(suf.id, suf.suf, 60) and suf.link ~= nil)
check("un objet simple a sa fiche, et pas de lien", plain and plain.d and plain.d.id == plain.id and plain.link == nil)

-- 3) Noté au passage ou non : le même gain
local same = true
for i, x in ipairs(list) do if i <= 300 then
  local g, pct, where = ns:UpgradeGain(x.link or ("wfo:" .. x.id))
  if g ~= x.gain or pct ~= x.pct or where ~= x.where then same = false end
end end
check("gain au passage : le même que celui de l'infobulle", same)
local one = suf.link
local p = ns._Passing(one); local in1 = ns:GetItemStatTable(one); ns._Passing(p)
local in2 = ns:GetItemStatTable(one)
for k, v in pairs(in2) do if in1[k] ~= v then same = false end end
check("caractéristiques au passage : les mêmes", same and next(in2) ~= nil)
local outer = ns._Passing("item:1"); local mid = ns._Passing("item:2")
check("les passages s'emboîtent", outer == nil and mid == "item:1" and ns._Passing(mid) == "item:2" and ns._Passing(nil) == "item:1")

-- 4) Fenêtre ouverte : la liste reste ; fermée depuis une minute : rendue, et refaite à l'identique
ns:ShowHub("ah"); RunTimers(); RunTimers()
local kept = ns:AHUpgrades()
RunTimers()
check("fenêtre ouverte : la liste reste", ns:AHUpgrades() == kept)
list, kept, suf, plain = nil, nil, nil, nil
WFOHubFrame:Hide()
local full = ko()
for _ = 1, 3 do RunTimers() end
local free = ko()
check("fenêtre fermée : la liste est rendue (" .. math.floor(full - free) .. " Ko)", full - free > 200, full - free)
check("puis refaite, la même", #ns:AHUpgrades() == n)

-- 5) Une fiche d'objet n'écrit que ce qui sort de l'ordinaire, et répond pareil
local it
for id in pairs(ns.ITEMS_DB) do local x = ns.DBItem(id); if x.q == 2 then it = x break end end
check("qualité ordinaire : pas écrite, mais connue", it and rawget(it, "q") == nil and it.q == 2)

if fails > 0 then print("LUA ERROR " .. fails .. " échec(s)") os.exit(1) else print("MÉMOIRE TENUE OK") end
