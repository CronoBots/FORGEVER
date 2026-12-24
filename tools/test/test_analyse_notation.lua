-- Analyse du 24/12/2026, notation : toucher à deux armes, plafonds contre un joueur, objectif d'expertise par les poids,
-- style d'armes dans la comparaison, sorts des spés hybrides, total porté.
dofile("tools/test/test_drakotan.lua")
local fails = 0
local function check(label, ok, why) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why ~= nil) and (" · " .. tostring(why)) or "")); if not ok then fails = fails + 1 end end
FireEvent("PLAYER_LOGIN"); RunTimers(); RunTimers()
local ns = FORGEVER_NS
local P = ns.PROFILES
local keepDW, keepMode = ns.CanDW, ns.BisMode
local mode = "pre"
ns.BisMode = function() return mode end

-- Plafonds
ns.CanDW = function() return true end
check("voleur : 8 + 19 = 27 % (coups blancs)", ns:HitCap(P.ROGUE_COMBAT) == 27, ns:HitCap(P.ROGUE_COMBAT))
check("Fureur à deux armes : 27 % ; Armes : 8 %", ns:HitCap(P.WARRIOR_FURY) == 27 and ns:HitCap(P.WARRIOR_ARMS) == 8)
ns.CanDW = function() return false end
check("Fureur sans savoir manier deux armes : 8 %", ns:HitCap(P.WARRIOR_FURY) == 8)
check("mage 17 %, chasseur 8 %, soigneur 0", ns:HitCap(P.MAGE_FIRE) == 17 and ns:HitCap(P.HUNTER_MM) == 8 and ns:HitCap(P.PRIEST_HOLY) == 0)
mode = "pvp"
check("contre un joueur : sorts 4 %, mêlée 5 %, distance 5 %", ns:HitCap(P.MAGE_FIRE) == 4 and ns:HitCap(P.WARRIOR_ARMS) == 5 and ns:HitCap(P.HUNTER_MM) == 5)
check("contre un joueur, voleur : 5 + 19", ns:HitCap(P.ROGUE_COMBAT) == 24)
check("contre un joueur : pas d'objectif d'expertise", ns:ExpCap(P.WARRIOR_ARMS) == nil)
mode = "pre"
check("objectif d'expertise : Armes 6,5 %, tank 14 %", ns:ExpCap(P.WARRIOR_ARMS) == 6.5 and ns:ExpCap(P.WARRIOR_PROT) == 14)
check("chasseur en alternance (poids d'expertise) : objectif 6,5 % aussi", ns:ExpCap(P.HUNTER_SV_WEAVE) == 6.5, ns:ExpCap(P.HUNTER_SV_WEAVE))
check("spés sans poids d'expertise : aucun objectif", ns:ExpCap(P.MAGE_FIRE) == nil and ns:ExpCap(P.HUNTER_MM) == nil)
check("/wfo cap connaît les nouveaux plafonds", ns.DEFAULT_CAPS.dw == 19 and ns.db.caps.dw == 19 and ns.db.caps.pvpspell == 4)

-- Sorts des spés hybrides (préréglages WoWSims)
local function sc(stats, key) return ns:StatsScore(stats, key) end
check("Vindicte : dégâts du Sacré 1,46 par point, Intelligence 1,11", math.abs(sc({ SPHOLY = 100 }, "PALADIN_RET") - 146) < 0.01 and math.abs(sc({ INT = 100 }, "PALADIN_RET") - 111) < 0.01)
check("Shockadin : dégâts des sorts 1,76", math.abs(sc({ SPDMG = 100 }, "PALADIN_SHOCK") - 176) < 0.01 and math.abs(sc({ SP = 100 }, "PALADIN_SHOCK") - 176) < 0.01)
check("Amélioration : sorts 1,38, Nature et Feu 0,69, Intelligence 2,21", math.abs(sc({ SPDMG = 100 }, "SHAMAN_ENH") - 138) < 0.01
  and math.abs(sc({ SPNAT = 100 }, "SHAMAN_ENH") - 69) < 0.01 and math.abs(sc({ SPFIRE = 100 }, "SHAMAN_ENH") - 69) < 0.01 and math.abs(sc({ INT = 10 }, "SHAMAN_ENH") - 22.1) < 0.01)
check("les soins ne comptent toujours pas pour eux", sc({ HEAL = 100 }, "PALADIN_RET") == 0 and sc({ HEAL = 100 }, "SHAMAN_ENH") == 0)
check("expertise : Vindicte 53,4, Shockadin 46,1", P.PALADIN_RET.w.EXP == 53.4 and P.PALADIN_SHOCK.w.EXP == 46.1)

-- Style d'armes dans la comparaison
do
  local real = ns:Equipped()
  local links = {}
  for sl, l in pairs(real.links) do links[sl] = l end
  local keepEq, keepLoc = ns.Equipped, ns.GetEquipLoc
  local LOC = { ["item:900001"] = "INVTYPE_2HWEAPON", ["item:900002"] = "INVTYPE_WEAPON", ["item:900003"] = "INVTYPE_SHIELD", ["item:900004"] = "INVTYPE_WEAPON",
    ["item:900005"] = "INVTYPE_2HWEAPON" }
  ns.GetEquipLoc = function(l) return LOC[l] or keepLoc(l) end
  local e = setmetatable({ links = links }, { __index = real })
  ns.Equipped = function() return e end
  local function wear(mh, oh) links[16], links[17] = mh, oh; ns:InvalidateCaches("gear") end
  ns.CanDW = function() return true end
  wear("item:900001", nil)
  check("style « 2h » avec une arme à deux mains portée", ns:WeaponStyle("WARRIOR_ARMS") == "2h")
  check("Armes : une arme à une main n'est pas comparée à ton arme à deux mains", ns:CompareRaw("item:900002", "WARRIOR_ARMS") == nil)
  check("Armes : un bouclier non plus", ns:CompareRaw("item:900003", "WARRIOR_ARMS") == nil)
  check("Fureur qui porte une arme à deux mains : aucun style imposé", ns:WeaponStyle("WARRIOR_FURY") == nil)
  wear("item:900002", "item:900004")
  check("Armes sans arme à deux mains portée : aucun style imposé (les armes à une main se comparent)", ns:WeaponStyle("WARRIOR_ARMS") == nil)
  check("Fureur à deux armes : pas d'arme à deux mains, pas de bouclier", ns:WeaponStyle("WARRIOR_FURY") == "dw"
    and ns:CompareRaw("item:900005", "WARRIOR_FURY") == nil and ns:CompareRaw("item:900003", "WARRIOR_FURY") == nil)
  wear("item:900002", "item:900003")
  check("Protection : pas d'arme à deux mains", ns:WeaponStyle("WARRIOR_PROT") == "shield" and ns:CompareRaw("item:900005", "WARRIOR_PROT") == nil)
  ns.CanDW = function() return false end
  check("Fureur sans les deux armes apprises : aucun style imposé", ns:WeaponStyle("WARRIOR_FURY") == nil)
  ns.Equipped, ns.GetEquipLoc = keepEq, keepLoc
  ns:InvalidateCaches("gear")
end

-- Total porté de l'infobulle : la même mesure que partout
check("total porté de l'infobulle = score de ton équipement", math.abs(ns._TotalWorn(ns:GetProfileKey()) - ns:EquippedScore(ns:GetProfileKey())) < 0.01)
check("suivi des effets : toucher, toucher des sorts et expertise ensemble", type(ns._HitWatchNow) == "function")
ns.CanDW, ns.BisMode = keepDW, keepMode
if fails > 0 then print("ÉCHEC : " .. fails) os.exit(1) end
print("NOTATION (ANALYSE) OK")
