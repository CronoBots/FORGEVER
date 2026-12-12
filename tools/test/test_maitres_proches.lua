-- Maîtres : le plus proche pour chaque métier (distance, repère), la liste triée par distance, et le nom du livre quand un
-- rang s'apprend par un livre
dofile("tools/test/test_drakotan.lua")
local fails = 0
local function check(label, ok, extra) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and extra ~= nil) and (" : " .. tostring(extra)) or "")); if not ok then fails = fails + 1 end end
FireEvent("PLAYER_LOGIN"); RunTimers(); RunTimers()
ns.MyProfessions = function() return { { name = "Couture", rank = 60, max = 75, skillLine = 197, icon = 1 }, { name = "Cuisine", rank = 160, max = 225, skillLine = 185, icon = 1 } } end
UnitFactionGroup = function() return "Horde", "Horde" end
-- Positions : un seul continent, les cartes côte à côte (10 km chacune) ; tu es au milieu d'Orgrimmar (1454)
CreateVector2D = function(x, y) return { x = x, y = y } end
C_Map.GetBestMapForUnit = function() return 1454 end
C_Map.GetPlayerMapPosition = function() return { GetXY = function() return 0.5, 0.5 end } end
C_Map.GetWorldPosFromMapPos = function(map, v) return 1, { GetXY = function() return (map - 1400) * 10000 + v.x * 10000, v.y * 10000 end } end
local went; ns.GoTo = function(map, x, y, name) went = { map, x, y, name } return true end

-- Le plus proche pour chaque métier
local near = ns:NearestTrainers()
local profs, mineFirst, seenOther = {}, true, false
for _, x in ipairs(near) do
  profs[x.prof] = x
  if not x.mine then seenOther = true elseif seenOther then mineFirst = false end
end
check("un maître pour chaque métier", profs["Couture"] and profs["Forge"] and profs["Alchimie"] and profs["Pêche"], #near)
check("tes métiers d'abord", mineFirst and near[1].mine)
local c = profs["Couture"]
local best = math.huge
for _, t in ipairs(ns:ProfTrainers("Couture")) do
  if not t.spec and t.map and t.x and ns.TrainerMinSkill(t) <= 60 then best = math.min(best, ns.DistanceTo(t.map, t.x, t.y) or math.huge) end
end
check("couture : vraiment le plus proche", c and c.dist and math.abs(c.dist - best) < 1, c and c.dist)

-- Page « Maîtres et rangs »
ns:ShowHub("profs"); local hub = WFOHubFrame
hub.profTab, hub.profView, hub.profSel = "learn", "trainers", 185
ns:ShowHub("profs")
local function rows() local t = {}; for _, r in ipairs(hub.rows) do if r:IsShown() and r.data then t[#t + 1] = r.data end end return t end
local nearRows, trainers, sorted, prev = 0, 0, true, -1
for _, d in ipairs(rows()) do
  if tostring(d.key):find("^near:") then nearRows = nearRows + 1 end
  if tostring(d.key):find("^trainer:") then
    trainers = trainers + 1
    local id = tonumber(d.key:match("trainer:(%d+)"))
    for _, t in ipairs(ns:ProfTrainers("Cuisine")) do
      if t.id == id then local v = t.map and t.x and ns.DistanceTo(t.map, t.x, t.y); if v then if v < prev then sorted = false end; prev = v end end
    end
  end
end
check("maîtres du métier : le plus près d'abord, avec la distance", trainers > 0 and sorted, trainers)
check("le plus proche de chaque métier, en bas de la page", nearRows >= 8, nearRows)
local row; for _, d in ipairs(rows()) do if d.key == "near:Couture" then row = d end end
check("avec sa distance", row and row.right and (row.right:find(" m$") or row.right:find(" km$")), row and row.right)
if row then row.onClick() end
check("clic : repère chez lui", went and went[4] == c.t.name, went and went[4])

-- Rang appris par un livre : son nom
local book
for _, line in ipairs({ 185, 129, 356 }) do
  for _, r in ipairs(ns._PlanRanks(line, 0, 1000)) do if r.book and not book then book = { line = line, r = r } end end
end
check("un rang appris par un livre", book ~= nil)
if book then
  ns.MyProfessions = function() return { { name = ns.RecipeLineName(book.line), rank = 1, max = 75, skillLine = book.line, icon = 1 } } end
  hub.profSel = book.line
  ns:ShowHub("profs")
  local name = ns.CraftItemName(book.r.book)
  local seen = false
  for _, d in ipairs(rows()) do if tostring(d.key):find("^rank:") and tostring(d.sub):find(name, 1, true) then seen = true end end
  check("le nom du livre sur la ligne du rang", seen, name)
end
print(fails == 0 and "OK     maîtres les plus proches" or ("ÉCHEC  " .. fails))
if fails > 0 then os.exit(1) end
