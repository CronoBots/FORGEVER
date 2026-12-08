-- Corrections de Core / Items / Enchants : main gauche, enchantements à effet, deux armes, baguettes…
-- Lancer depuis la racine du dépôt (noms de personnages fictifs).
dofile("tools/test/wowmock.lua")
PLAYER = { class = "ROGUE", level = 60, faction = "Alliance", name = "Testvoleur" }
local ns = LoadAddon("WowForeverOptimizer")
FireEvent("ADDON_LOADED", "WowForeverOptimizer"); FireEvent("PLAYER_LOGIN"); RunTimers()

local function ok(cond, msg) assert(cond, "ÉCHEC : " .. msg); print("OK  " .. msg) end
local function setClass(class, profile)
  PLAYER.class = class
  for k in pairs(EQUIPPED) do EQUIPPED[k] = nil end
  ns:InvalidateCaches()
  ns:SetOverride(profile)
end
local function findAll(test)
  local out = {}
  for id in pairs(ns.ITEMS_DB) do local d = ns.DBItem(id); if test(d) then out[#out + 1] = d end end
  table.sort(out, function(a, b) return a.id < b.id end)
  return out
end
local function s(id, slot) return ns:ScoreItem("wfo:" .. id, { slot = slot }) or 0 end

---------------------------------------------------------------------------
-- Voleur : une dague moyenne améliore la main gauche (pas la main droite)
---------------------------------------------------------------------------
setClass("ROGUE", "ROGUE_COMBAT")
local daggers = findAll(function(d) return d.loc == "INVTYPE_WEAPON" and d.cls == 2 and d.sub == 15 and ns:CanWear(d) end)
table.sort(daggers, function(a, b) return s(a.id, 16) < s(b.id, 16) end)
local low, mid, high = daggers[math.floor(#daggers * 0.1) + 1], daggers[math.floor(#daggers * 0.6)], daggers[#daggers]
EQUIPPED[16], EQUIPPED[17] = LINK(high.id), LINK(low.id)
ns:InvalidateCaches("equip")
local diff, pct, where = ns:UpgradeGain(LINK(mid.id))
ok(s(mid.id, 16) < s(high.id, 16), "dague moyenne moins bonne que la main droite")
ok(diff and diff > 0 and where == ns.SLOT_NAMES[17], "dague moyenne : amélioration de la main gauche (+" .. string.format("%.1f", diff or 0) .. ", " .. tostring(where) .. ")")
local _, _, w17 = ns:CompareToEquipped(EQUIPPED[17])
ok(w17 == "porté" and ns:UpgradeGain(EQUIPPED[17]) == nil, "arme de main gauche portée : « porté »")
local n16, o16 = ns:CompareToEquipped(EQUIPPED[16])
ok(n16 == o16, "arme de main droite portée : identique (pas d'amélioration de la main gauche)")

-- Enchantement à effet ou inconnu : pas « better »
local function adviceFor(slot)
  ns:InvalidateCaches("equip")
  for _, a in ipairs(ns:EnchantAdvice()) do if a.slot == slot then return a end end
end
EQUIPPED[16] = LINK(high.id, "7940") -- Grand Crusader (sans stats dans la base)
ok(adviceFor(16).status == "proc", "Grand Crusader : gardé (statut proc)")
EQUIPPED[16] = LINK(high.id, "99999") -- inconnu de la base
ok(adviceFor(16).status == "proc", "enchantement inconnu : gardé (statut proc)")
EQUIPPED[16] = LINK(high.id, "2567") -- Esprit 22 : inutile au voleur
ok(adviceFor(16).status == "better", "enchantement à stats faibles : toujours « better »")
EQUIPPED[16] = LINK(high.id)
ns:InvalidateCaches("equip")

-- Objet unique : pas proposé à la fois en main droite et en main gauche
EQUIPPED[16], EQUIPPED[17] = nil, nil
ns:InvalidateCaches("equip")
local function bestOf(key)
  for _, r in ipairs(ns:BestInGame(3)) do if r.group.key == key then return r.list end end
end
local top = bestOf("mh")[1]
local ohIds = {}
for _, x in ipairs(bestOf("oh")) do ohIds[x.d.id] = true end
print("   meilleure arme main droite :", top.d.id, "unique :", top.d.unique, "aussi proposée en main gauche :", ohIds[top.d.id] or false)
top.d.unique = true -- le cas qui pose problème, même si l'objet choisi ne l'est pas
ns:InvalidateCaches("equip")
ok(bestOf("mh")[1].d.id == top.d.id, "objet unique toujours en tête pour la main droite")
local again = false
for _, x in ipairs(bestOf("oh")) do if x.d.id == top.d.id then again = true end end
ok(not again, "objet unique absent de la main gauche")

-- Anneaux : emplacement verrouillé jamais remplacé
local rings = findAll(function(d) return d.loc == "INVTYPE_FINGER" and ns:CanWear(d) end)
table.sort(rings, function(a, b) return s(a.id, 11) < s(b.id, 11) end)
local rLow, rMid, rHigh = rings[math.floor(#rings * 0.1) + 1], rings[math.floor(#rings * 0.5)], rings[#rings]
EQUIPPED[11], EQUIPPED[12] = LINK(rLow.id), LINK(rHigh.id)
ns:InvalidateCaches("equip")
local _, _, wr = ns:CompareToEquipped(LINK(rMid.id))
ok(wr == ns.SLOT_NAMES[11], "anneau comparé au plus faible (Doigt 1)")
ns:Locked()[11] = true; ns:InvalidateCaches("equip")
local nr, or_, wr2 = ns:CompareToEquipped(LINK(rMid.id))
ok(wr2 == ns.SLOT_NAMES[12] and nr < or_, "Doigt 1 verrouillé : comparé au Doigt 2 (pas d'amélioration)")
ns:Locked()[12] = true; ns:InvalidateCaches("equip")
ok(ns:UpgradeGain(LINK(rMid.id)) == nil, "deux anneaux verrouillés : pas d'amélioration")
ns:Locked()[11] = nil; ns:Locked()[12] = nil; ns:InvalidateCaches("equip")

-- Objet pas encore chargé : pas comparable, puis comparé une fois chargé (sans changement de « gen »)
INSTANT[888888] = "INVTYPE_HEAD"
local unloaded = LINK(888888)
ok(ns:ScoreItem(unloaded) == nil and ns:CompareToEquipped(unloaded) == nil, "objet pas chargé : score nil")
CLIENT_STATS[888888] = { ITEM_MOD_AGILITY_SHORT = 10 }
ok(ns.isNum((ns:CompareToEquipped(unloaded))), "objet chargé ensuite : comparé (rien n'était en cache)")

-- Combat : rien de partiel en cache
local g = ns.gen
InCombatLockdown = function() return true end
ns:InvalidateCaches("equip")
ok(ns.gen == g + 1, "InvalidateCaches(\"equip\") fait changer gen")
ns:GetCurrentHit("melee"); ns:RatingPerPercent("CRIT")
ok(ns.hitCache.melee == nil and ns.ratingCache.CRIT == nil, "en combat : toucher et conversions pas gardés en cache")
InCombatLockdown = function() return false end
ns:GetCurrentHit("melee")
ok(ns.hitCache.melee ~= nil and ns.ratingCache.HIT ~= nil, "hors combat : mis en cache")

---------------------------------------------------------------------------
-- Paladin sans maniement de deux armes : pas d'arme de main gauche
---------------------------------------------------------------------------
CanDualWield = function() return false end
setClass("PALADIN", "PALADIN_PROT")
local guardian = ns.DBItem(12939) -- épée de main gauche
ok(guardian.loc == "INVTYPE_WEAPONOFFHAND" and not ns:CanWear(guardian), "main gauche refusée quand CanDualWield() renvoie false")
ok(ns:UpgradeGain("wfo:12939") == nil, "main gauche : pas comparée sans deux armes")
local inIndex = false
for _, d in ipairs(ns:WearableIndex().byLoc.INVTYPE_WEAPONOFFHAND or {}) do if d.id == 12939 then inIndex = true end end
ok(not inIndex, "main gauche absente de l'index")
CanDualWield = function() return true end -- appris chez l'entraîneur, sans changer de niveau
inIndex = false
for _, d in ipairs(ns:WearableIndex().byLoc.INVTYPE_WEAPONOFFHAND or {}) do if d.id == 12939 then inIndex = true end end
ok(ns:CanWear(guardian) and inIndex, "deux armes apprises : index reconstruit")
CanDualWield = function() return false end

-- Date : contenu annoncé visible dès le jour J, sans recharger
local gated = findAll(function(d) return d.date and d.loc and d.src ~= "" and ns:CanWear(d) end)[1]
if gated then
  local realDate, realTime = date, time
  local fake, fakeT
  date = function(f, t) if f == "%Y-%m-%d" and fake then return fake end return realDate(f, t) end
  -- L'heure suit la date simulée (ouvertures à heure précise : ns.OPEN_AT)
  time = function(x) if x then return realTime(x) end return fakeT or realTime() end
  local AT = ns.OPEN_AT["2026-12-09"].at
  local function indexed()
    for _, d in ipairs(ns:WearableIndex().byLoc[gated.loc] or {}) do if d.id == gated.id then return true end end
    return false
  end
  fake, fakeT = "2026-12-08", AT - 86400
  ok(not indexed(), "objet du " .. gated.date .. " : caché la veille")
  fake, fakeT = gated.date, AT + 400 * 86400
  ok(indexed(), "objet du " .. gated.date .. " : visible le jour même (index reconstruit)")
  date, time = realDate, realTime
end

---------------------------------------------------------------------------
-- Mage : baguette pas « sans enchantement », objet tenu en main gauche enchantable
---------------------------------------------------------------------------
setClass("MAGE", "MAGE_FROST")
local wand = findAll(function(d) return d.loc == "INVTYPE_RANGEDRIGHT" and d.sub == 19 and ns:CanWear(d) end)[1]
local gun = findAll(function(d) return d.loc == "INVTYPE_RANGEDRIGHT" and d.sub == 3 end)[1]
local held = findAll(function(d) return d.loc == "INVTYPE_HOLDABLE" and ns:CanWear(d) end)[1]
EQUIPPED[18], EQUIPPED[17] = LINK(wand.id), LINK(held.id)
ns:InvalidateCaches("equip")
local miss = {}
for _, sl in ipairs(ns:MissingEnchants()) do miss[sl] = true end
ok(not ns:IsEnchantable(18, EQUIPPED[18]) and not miss[18], "baguette non signalée sans enchantement")
ok(ns:IsEnchantable(18, LINK(gun.id)), "fusil : lunette possible")
local a17 = adviceFor(17)
ok(ns:IsEnchantable(17, EQUIPPED[17]) and miss[17] and a17 and a17.status == "missing"
  and ns:EnchantName(a17.best):find("Off%-Hand") ~= nil, "objet tenu en main gauche : « " .. ns:EnchantName(a17 and a17.best) .. " » conseillé")
print("Tous les tests passent.")
