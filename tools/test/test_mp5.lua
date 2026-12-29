-- Régénération de mana (« MP5 ») : lue dans la base des objets et des enchantements (la clé contient un chiffre ;
-- elle était ignorée, et les pièces de soigneur à mana sous-estimées dans le classement et les gains)
dofile("tools/test/wowmock.lua")
PLAYER = { class = "PRIEST", level = 60, faction = "Horde", name = "Test" }
ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
local fails = 0
local function check(label, ok) print((ok and "OK     " or "ÉCHEC  ") .. label); if not ok then fails = fails + 1 end end

-- Shard of the Splithooves (bijou, PM5 = 6) et une pièce de Sandarr Ravadune à Zul'Farrak (armure, soins, PM5…)
local shard = ns.DBItem(10659)
check("bijou : PM5 lu", shard and shard.stats.MP5 == 6)
local mixed = ns.DBItem(274659)
check("pièce à plusieurs stats : PM5 lu avec les autres", mixed and mixed.stats.MP5 == 6 and mixed.stats.HEAL == 18 and mixed.stats.ARMOR == 281)
-- Prêtre Sacré : 3,998 de soins par point de PM5 (Swing Timer, simulations WoWSims Forever du 28/12/2026)
local sc = ns:ScoreItem("wfo:10659", { profileKey = "PRIEST_HOLY", intrinsic = true })
check("score du bijou pour un prêtre Sacré : 6 × 3,998 = 24,0", sc and math.abs(sc - 23.988) < 0.01, sc)
check("Ombre (pas de poids pour le PM5) : 0", ns:ScoreItem("wfo:10659", { profileKey = "PRIEST_SHADOW", intrinsic = true }) == 0)
-- Enchantement « Bracelets – Régénération de mana » (PM5 = 4)
local e = ns.EnchantByEffect(2565)
check("enchantement de régénération de mana : PM5 lu", e and e.stats and e.stats.MP5 == 4)
-- Toutes les pièces de la base avec du PM5 : lues
local n, ok = 0, 0
for id, raw in pairs(ns.ITEMS_DB) do
  if raw:find("MP5=", 1, true) then
    n = n + 1
    local d = ns.DBItem(id)
    if d and (d.stats.MP5 or 0) > 0 then ok = ok + 1 end
  end
end
check(string.format("base : PM5 lu sur toutes les pièces qui en ont (%d / %d)", ok, n), n > 300 and ok == n)

if fails > 0 then print("LUA ERROR " .. fails .. " échec(s)") os.exit(1) else print("PM5 OK") end
