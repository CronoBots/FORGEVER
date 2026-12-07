-- Toucher : jamais compté deux fois (équipement + modificateur du jeu qui l'inclut déjà), identique en et hors combat
dofile("tools/test/test_drakotan.lua")
local per = ns:RatingPerPercent("HIT")
local _, gear = ns:HitBreakdown("ranged")
local function check(c, l) print((c and "OK     " or "ÉCHEC  ") .. l) end
GetHitModifier = function() return gear end          -- le jeu inclut l'équipement
ns:InvalidateCaches("equip")
local t1 = ns:HitBreakdown("ranged")
check(math.abs(t1 - gear) < 0.01, string.format("modificateur = équipement : %.2f (pas %.2f)", t1, 2 * gear))
GetHitModifier = function() return gear + 3 end      -- + 3 % de talents
local t2 = ns:HitBreakdown("ranged")
check(math.abs(t2 - (gear + 3)) < 0.01, string.format("talents ajoutés une fois : %.2f", t2))
GetHitModifier = function() return 3 end              -- le jeu ne compte que les talents
local t3 = ns:HitBreakdown("ranged")
check(math.abs(t3 - (gear + 3)) < 0.01, string.format("talents seuls : %.2f", t3))
GetCombatRatingBonus = function() return gear end     -- bonus de combat : jamais ajouté en plus
local t4 = ns:HitBreakdown("ranged")
check(math.abs(t4 - (gear + 3)) < 0.01, string.format("bonus de combat ignoré : %.2f", t4))
local inC = InCombatLockdown; InCombatLockdown = function() return true end
local t5 = ns:HitBreakdown("ranged"); InCombatLockdown = inC
check(math.abs(t5 - t4) < 0.01, "même valeur en combat")
