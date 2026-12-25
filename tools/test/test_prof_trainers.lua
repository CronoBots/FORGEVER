dofile("tools/test/test_drakotan.lua")
local p = { name = "Travail du cuir", rank = 300, max = 300, skillLine = 165 }
local plan = ns:ProfessionPlan(p, 25)
local by = {}
for _, r in ipairs(plan.now) do local t = r._teachers and r._teachers[1]; by[t and t.name or "?"] = (by[t and t.name or "?"] or 0) + 1 end
for k, v in pairs(by) do print("chez", k, v) end
-- Visite d'Una : elle ne propose pas la recette X -> elle n'est plus proposée pour X
local x = plan.now[#plan.now]
if x then
  ns.db.trainerOffers = { [3007] = { t = 1, full = true, s = {} } }
  local tt = ns:RecipeTeachers(x, "Travail du cuir", nil)
  print("après visite d'Una", x.spell, tt[1] and tt[1].name)
  for _, t in ipairs(tt) do assert(t.id ~= 3007, "Una proposée alors qu'elle n'a pas la recette") end
end
ns:ShowHub("profs")
-- Tribal : les recettes réservées aux autres spés ne sont plus « à apprendre » chez un maître ordinaire
IsPlayerSpell = function(id) return id == 10660 end
ns.db.trainerOffers = {}
local plan2 = ns:ProfessionPlan(p, 25)
local nowSet, lockSet = {}, {}
for _, r in ipairs(plan2.now) do nowSet[r.spell] = true end
for _, r in ipairs(plan2.locked) do lockSet[r.spell] = r._why end
for _, sp in ipairs({ 10619, 10650, 10630, 10632 }) do
  assert(not nowSet[sp], "recette d'une autre spé proposée : " .. sp)
end
print("verrouillée 10619 :", lockSet[10619])
-- Maître visité dont la fenêtre ne contient que le rang (aucune recette) : plus proposé
local q = plan2.now[1]
if q then
  local t1 = ns:RecipeTeachers(q, "Travail du cuir", nil)[1]
  if t1 then
    ns.db.trainerOffers = { [t1.id] = { t = 1, full = true, s = {}, n = { ["Travail du cuir (compagnon)"] = "used" } } }
    for _, t in ipairs(ns:RecipeTeachers(q, "Travail du cuir", nil)) do assert(t.id ~= t1.id, "maître visité sans la recette encore proposé") end
  end
end
print("OK spés et maîtres visités")
