-- Effets d'objets chiffrés (24/12/2026) : les dégâts d'un effet (ItemEffectsData.lua, clé PROC) comptent dans la note
-- comme du DPS d'arme, pour qui tape avec ; jamais pour un lanceur de sorts, un druide, ni option coupée.
dofile("tools/test/test_drakotan.lua")
local fails = 0
local function check(label, ok, why) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why ~= nil) and (" · " .. tostring(why)) or "")); if not ok then fails = fails + 1 end end

-- Les données
local n, bad = 0, nil
for id, s in pairs(ns.ITEM_EFFECTS) do
  n = n + 1
  for k, v in s:gmatch("(%u+)=([%d%.]+)") do
    if (k ~= "PROC" and k ~= "HASTE") or not tonumber(v) or tonumber(v) <= 0 or tonumber(v) > 60 then bad = id .. ":" .. s end
  end
  if not s:find("=") or not ns.ITEMS_DB[id] then bad = bad or (id .. " sans fiche ou vide") end
end
check("données : plus de 150 objets, clés et valeurs plausibles, tous dans la base", n > 150 and not bad, bad or n)
local TF, HOJ = 19019, 11815
check("Lame-tonnerre : 300 de nature, 6 fois par minute → 30", ns.DBItem(TF).stats.PROC == 30, ns.DBItem(TF).stats.PROC)
local hoj = ns.DBItem(HOJ).stats
check("Main de justice : un effet chiffré, et sa puissance d'attaque gardée", ns.isNum(hoj.PROC) and hoj.PROC > 1 and hoj.PROC < 6 and hoj.AP == 12, tostring(hoj.PROC))

-- La note, par spé
local function score(id, key) return ns:ScoreItem("wfo:" .. id, { profileKey = key, intrinsic = true }) end
local function bump() ns._slotRanks = nil; ns.valGen = ns.valGen + 1 end
local with = { WARRIOR_FURY = score(HOJ, "WARRIOR_FURY"), ROGUE_COMBAT = score(HOJ, "ROGUE_COMBAT"), HUNTER_MM = score(HOJ, "HUNTER_MM"),
  DRUID_FERAL = score(HOJ, "DRUID_FERAL"), MAGE_FROST = score(HOJ, "MAGE_FROST"), tf = score(TF, "WARRIOR_FURY") }
ns.opts.scoreEffects = false; bump()
local without = { WARRIOR_FURY = score(HOJ, "WARRIOR_FURY"), ROGUE_COMBAT = score(HOJ, "ROGUE_COMBAT"), HUNTER_MM = score(HOJ, "HUNTER_MM"),
  DRUID_FERAL = score(HOJ, "DRUID_FERAL"), MAGE_FROST = score(HOJ, "MAGE_FROST"), tf = score(TF, "WARRIOR_FURY") }
ns.opts.scoreEffects = true; bump()
check("guerrier : la Main de justice vaut plus avec son effet", with.WARRIOR_FURY > without.WARRIOR_FURY, with.WARRIOR_FURY .. " / " .. without.WARRIOR_FURY)
check("voleur : pareil", with.ROGUE_COMBAT > without.ROGUE_COMBAT)
check("chasseur à distance : rien de plus (l'effet part au corps à corps)", with.HUNTER_MM == without.HUNTER_MM, with.HUNTER_MM .. " / " .. without.HUNTER_MM)
check("druide farouche : rien de plus (pas d'effet en forme animale)", with.DRUID_FERAL == without.DRUID_FERAL)
check("mage : rien de plus", with.MAGE_FROST == without.MAGE_FROST)
check("Lame-tonnerre : l'effet pèse comme 30 points de DPS d'arme", math.abs((with.tf - without.tf) - 30 * ns.ProcWeight(ns, ns.PROFILES.WARRIOR_FURY, ns:GetWeights("WARRIOR_FURY"), "INVTYPE_WEAPON")) < 0.01, with.tf - without.tf)
-- (repère connu des joueurs : l'attaque en plus de la Main de justice vaut quelques dizaines de points de puissance d'attaque)
local apEq = (with.WARRIOR_FURY - without.WARRIOR_FURY) / (ns:GetWeights("WARRIOR_FURY").AP or 1)
check("Main de justice : l'effet vaut entre 20 et 80 points de puissance d'attaque", apEq >= 20 and apEq <= 80, apEq)

-- Le poids
local P, W = ns.PROFILES, function(k) return ns:GetWeights(k) end
check("poids : arme à distance pour qui tire seulement", ns.ProcWeight(ns, P.HUNTER_MM, W("HUNTER_MM"), "INVTYPE_RANGEDRIGHT") > 0 and ns.ProcWeight(ns, P.WARRIOR_FURY, W("WARRIOR_FURY"), "INVTYPE_RANGEDRIGHT") == 0)
check("poids : sans poids de DPS, 14 points de puissance d'attaque", ns.ProcWeight(ns, P.WARRIOR_FURY, { AP = 2 }, "INVTYPE_TRINKET") == 28)
check("poids : sans profil ni poids utile, 0", ns.ProcWeight(ns, nil, {}, nil) == 0 and ns.ProcWeight(ns, P.WARRIOR_FURY, {}, nil) == 0)

-- La fiche de l'objet et la comparaison
local key = ns:GetProfileKey()
local info = ns._HubItemDetail({ id = HOJ })
local line
for _, l in ipairs(info.lines) do if l[1] == "Effet compté" then line = l[2] end end
local want = ns.ProcWeight(ns, P[key], W(key), "INVTYPE_TRINKET") > 0
check("fiche : « Effet compté » seulement si ta spé en profite (" .. key .. ")", (line ~= nil) == want and (not line or line:find("dégâts par seconde", 1, true) ~= nil), tostring(line))
check("libellé de la stat", ns.STAT_LABELS.PROC ~= nil)
print(fails == 0 and "EFFETS D'OBJETS : TOUT OK" or (fails .. " échec(s)"))
if fails > 0 then error(fails .. " échec(s)") end
