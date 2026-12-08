-- Tri rapide sur la ligne brute de la base (WearableIndex, RankIndex) : mêmes listes qu'avec la lecture complète,
-- pour toutes les classes, plusieurs niveaux et les deux factions ; et moins de fiches lues après la connexion.
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Test" }
local ns = LoadAddon("WowForeverOptimizer")
FireEvent("ADDON_LOADED", "WowForeverOptimizer"); FireEvent("PLAYER_LOGIN"); RunTimers()
local fails = 0
local function check(c, m) print((c and "OK     " or "ÉCHEC  ") .. m); if not c then fails = fails + 1 end end

local function sig(idx)
  local out = {}
  for loc, list in pairs(idx.byLoc) do
    local ids = {}
    for _, d in ipairs(list) do ids[#ids + 1] = d.id end
    table.sort(ids)
    out[#out + 1] = loc .. "=" .. table.concat(ids, ",")
  end
  table.sort(out)
  return table.concat(out, ";")
end
local function build(filter)
  ns._noRawFilter = not filter
  ns._player, ns._wearable, ns._rankIdx = nil, nil, nil
  local w, r = sig(ns:WearableIndex()), sig(ns:RankIndex())
  ns._noRawFilter = nil
  return w, r
end

local all = true
for _, class in ipairs({ "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID" }) do
  for _, faction in ipairs({ "Horde", "Alliance" }) do
    for _, level in ipairs({ 8, 24, 40, 52, 60 }) do
      PLAYER.class, PLAYER.faction, PLAYER.level = class, faction, level
      local w1, r1 = build(true)
      local w0, r0 = build(false)
      if w1 ~= w0 or r1 ~= r0 then all = false; print("  écart : " .. class .. " " .. faction .. " niv " .. level) end
    end
  end
end
check(all, "listes identiques avec et sans le tri rapide (9 classes × 2 factions × 5 niveaux)")

-- Format inattendu ou classe inconnue : jamais écarté (lecture complète)
check(ns._RawMayWear("bizarre", "HUNTER", 60) == true, "ligne au format inattendu : lue en entier")
check(ns._RawMayWear("1|4|3|41|46|2|||ARMOR=206||||||c:8:1", "INCONNUE", 60) == true, "classe inconnue : lue en entier")
check(ns._RawMayWear("1|4|3|41|46|2|||ARMOR=206||||||", "HUNTER", 60) == false, "objet sans source : écarté")
check(ns._RawMayWear("1|4|4|41|46|2|||ARMOR=206||||||c:8:1", "HUNTER", 60) == false, "plaques pour un chasseur : écartées")
check(ns._RawMayWear("1|4|3|41|46|2|||ARMOR=206||||||c:8:1", "HUNTER", 30) == false, "niveau requis trop haut : écarté")
check(ns._RawMayWear("1|4|3|41|46|2|||ARMOR=206||||||c:8:1", "HUNTER", 60) == true, "mailles niveau 41 pour un chasseur 60 : gardées")

-- Moins de fiches lues après la connexion (chasseur 60)
PLAYER.class, PLAYER.faction, PLAYER.level = "HUNTER", "Horde", 60
ns._player, ns._wearable, ns._rankIdx = nil, nil, nil
local total, kept = 0, 0
for id, raw in pairs(ns.ITEMS_DB) do
  total = total + 1
  if ns._RawMayWear(raw, "HUNTER", 60) then kept = kept + 1 end
end
print(string.format("       fiches à lire : %d sur %d", kept, total))
check(kept < total * 0.6, "le tri écarte au moins 40 % des fiches pour un chasseur 60")

print(fails == 0 and "TRI RAPIDE OK" or ("ÉCHEC : " .. fails))
