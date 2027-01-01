-- Héritage, « Explorer » : pas la zone de départ de l'autre camp d'abord (01/01/2027, vérification)
dofile("tools/test/wowmock.lua")
PLAYER = { class = "WARRIOR", level = 12, faction = "Horde", name = "T" }
ns = LoadAddon("FORGEVER"); FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
local A = { [1] = { "Continent", { { "Dun Morogh", 8, false, 0, 1, 627, 1 }, { "Durotar", 8, false, 0, 1, 728, 2 }, { "Mulgore", 8, false, 0, 1, 736, 3 } } } }
for _, x in ipairs({ { 627, "Dun Morogh", 506 }, { 728, "Durotar", 832 }, { 736, "Mulgore", 908 } }) do A[x[1]] = { x[2], { { "Lieu", 43, false, 0, 1, 1, x[3] } } } end
A[62382] = A[1]
function GetAchievementInfo(id) local x = A[id]; if x then return id, x[1], 0, false, nil, nil, nil, "", 0, 1, "", false, false end end
function GetAchievementCategory() return 15596 end
function GetAchievementNumCriteria(id) return A[id] and #A[id][2] or 0 end
function GetAchievementCriteriaInfo(id, i) local c = A[id][2][i]; return c[1], c[2], c[3], c[4], c[5], "", 0, c[6], "", c[7], true end
C_Map.GetBestMapForUnit = function() return 1454 end
ns.DistanceTo = function(m) if m == 1411 then return 500 elseif m == 1412 then return 4000 end end
local ok = ns.HerSteps(62382).steps[1].text == "Durotar"
print((ok and "OK     " or "ÉCHEC  ") .. "Horde, niveau 12 : la zone de départ de son camp, la plus proche · " .. ns.HerSteps(62382).steps[1].text)
if not ok then error("1 échec") end
