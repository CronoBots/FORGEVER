dofile("tools/test/test_drakotan.lua")
local p = { name = "Travail du cuir", rank = 300, max = 300, skillLine = 165 }
local plan = ns:ProfessionPlan(p, 25)
local by = {}
for _, r in ipairs(plan.now) do local t = r._teachers and r._teachers[1]; by[t and t.name or "?"] = (by[t and t.name or "?"] or 0) + 1 end
for k, v in pairs(by) do print("chez", k, v) end
-- Visite d'Una : elle ne propose pas la recette X -> elle n'est plus proposée pour X
local x = plan.now[#plan.now]
if x then
  ns.db.trainerOffers = { [3007] = { t = 1, s = {} } }
  local tt = ns:RecipeTeachers(x, "Travail du cuir", nil)
  print("après visite d'Una", x.spell, tt[1] and tt[1].name)
  for _, t in ipairs(tt) do assert(t.id ~= 3007, "Una proposée alors qu'elle n'a pas la recette") end
end
ns:ShowHub("profs")
