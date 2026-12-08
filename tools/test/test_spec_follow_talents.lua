-- Talents changés d'arbre : la spé suit (le choix manuel d'un autre arbre est retiré) ; événements Traits écoutés
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
ns = LoadAddon("WowForeverOptimizer")
FireEvent("ADDON_LOADED", "WowForeverOptimizer"); FireEvent("PLAYER_LOGIN"); RunTimers()
local fails = 0
local function check(label, ok) print((ok and "OK     " or "ÉCHEC  ") .. label); if not ok then fails = fails + 1 end end
local spent = { 31, 20, 0 }
ns.TraitTrees = function() return { { tab = 1, spent = spent[1] }, { tab = 2, spent = spent[2] }, { tab = 3, spent = spent[3] } } end
ns:InvalidateCaches("profil")
check("points en Bêtes : HUNTER_BM", ns:GetProfileKey() == "HUNTER_BM")
ns:SetOverride("HUNTER_BM")
spent = { 5, 31, 15 }
FireEvent("TRAIT_CONFIG_UPDATED"); RunTimers(); ns:InvalidateCaches("profil")
check("talents en Précision : HUNTER_MM, choix manuel retiré", ns:GetProfileKey() == "HUNTER_MM" and not ns:HasOverride())
ns:SetOverride("HUNTER_MM")
check("choix manuel dans le même arbre : gardé", ns:GetProfileKey() == "HUNTER_MM" and ns:HasOverride())
local src = io.open("WowForeverOptimizer/Main.lua"):read("a")
check("événements Traits écoutés", src:find("TRAIT_CONFIG_UPDATED", 1, true) ~= nil)
if fails > 0 then os.exit(1) end
