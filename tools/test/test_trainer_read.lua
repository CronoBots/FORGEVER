dofile("tools/test/test_drakotan.lua")
-- Fenêtre du maître Una (Thunder Bluff, 3007) : seulement le rang, sans infobulle des services (cas de Forever)
C_TooltipInfo = C_TooltipInfo or {}
local realTip = C_TooltipInfo.GetTrainerService
C_TooltipInfo.GetTrainerService = nil
UnitGUID = function(u) if u == "npc" then return "Creature-0-0-0-0-3007-0000" end return "Player-1" end
UnitName = function(u) if u == "npc" then return "Una" end return "Drakotan" end
GetNumTrainerServices = function() return 1 end
GetTrainerServiceInfo = function(i) return "Travail du cuir (artisan)", "used", 1, 0, "" end
GetTrainerServiceTypeFilter = function() return true end -- (rien de masqué dans la fenêtre)
local printed
local realPrint = ns.Print
ns.Print = function(m) printed = m end
ns:ReadProfessionTrainer()
ns.Print = realPrint
print(ns.db.trainerDiag.step)
assert(ns.db.trainerOffers[3007], "visite d'Una enregistrée sans infobulle")
assert(printed == nil, "lecture du maître : rien dans la discussion")
IsPlayerSpell = function(id) return id == 10660 end
local plan = ns:ProfessionPlan({ name = "Travail du cuir", rank = 300, max = 300, skillLine = 165 }, 25)
for _, r in ipairs(plan.now) do
  for _, t in ipairs(r._teachers or {}) do assert(t.id ~= 3007, "Una encore proposée pour " .. r.spell) end
end
local locked = {}
for _, r in ipairs(plan.locked) do locked[r.spell] = r._why end
print("24655 :", locked[24655]); assert(locked[24655], "gantelets vert : réservés écailles de dragon")
C_TooltipInfo.GetTrainerService = realTip
print("OK lecture du maître sans infobulle")
