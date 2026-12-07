dofile("tools/test/test_drakotan.lua")
IsPlayerSpell = function() return false end
C_Spell = C_Spell or {}
local names = { [10660] = "Travail du cuir tribal", [10656] = "Travail du cuir d'écailles de dragon", [10658] = "Travail du cuir élémentaire" }
local old = C_Spell.GetSpellName
C_Spell.GetSpellName = function(id) return names[id] or (old and old(id)) end
-- Les recettes « écailles de dragon » de la liste du maître exigent la spécialisation
local dragon = {}
for _, row in ipairs(ns.RECIPES[165]) do
  local sp, skill = row:match("^(%d+)|(%d+)|")
  if tonumber(skill) and tonumber(skill) >= 225 and #dragon < 3 then dragon[tonumber(sp)] = true; dragon.n = (dragon.n or 0) + 1 end
end
C_TooltipInfo = { GetSpellByID = function(id) return { lines = { { leftText = "x" }, { leftText = dragon[id] and "Requiert Travail du cuir d'écailles de dragon" or "" } } } end }
ns.db.recipeSpecReq = nil
local p = { name = "Travail du cuir", rank = 300, max = 300, skillLine = 165 }
local plan = ns:ProfessionPlan(p, 25)
print("maintenant", #plan.now, "bloqués", #plan.locked, "spé", plan.spec)
for _, r in ipairs(plan.locked) do if dragon[r.spell] then print("bloqué", r.spell, r._why) end end
for _, r in ipairs(plan.now) do assert(not dragon[r.spell], "recette de spécialisation proposée chez le maître") end
