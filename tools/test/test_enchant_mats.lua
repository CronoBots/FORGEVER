-- Amélioration d'une pièce : un seul enchantement conseillé, ses composants et combien on en a
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
ns = LoadAddon("WowForeverOptimizer")
FireEvent("ADDON_LOADED", "WowForeverOptimizer"); FireEvent("PLAYER_LOGIN"); RunTimers()
local fails = 0
local function check(label, ok) print((ok and "OK     " or "ÉCHEC  ") .. label); if not ok then fails = fails + 1 end end
C_TradeSkillUI = C_TradeSkillUI or {}
C_TradeSkillUI.GetRecipeSchematic = function(spell)
  if spell == 13931 then return { reagentSlotSchematics = { { reagentType = 1, quantityRequired = 2, reagents = { { itemID = 16203 } } } } } end
end
GetItemCount = function(id) return id == 16203 and 3 or 0 end
if C_Item then C_Item.GetItemCount = nil end
local r = ns:RecipeReagents(13931)
check("composants demandés au jeu", r and r[1].id == 16203 and r[1].n == 2)
check("compte sacs + banque", ns:OwnedCount(16203) == 3)
ns:CraftDB()["s20000"] = { r = { [11176] = 4 } }
check("recette déjà lue : ses composants", ns:RecipeReagents(20000)[1].id == 11176)
local src = io.open("WowForeverOptimizer/Hub.lua"):read("a")
check("détail : un seul conseil « À faire »", src:find('"À faire"', 1, true) and not src:find('"Plus facile à avoir"', 1, true))
if fails > 0 then os.exit(1) end
