-- Analyse du 24/12/2026, données d'objets : familles « Unique - Équipé », toucher / critique d'une seule sorte,
-- cannes à pêche, puissance d'attaque comptée une fois, étiquettes de butin.
dofile("tools/test/test_drakotan.lua")
local fails = 0
local function check(label, ok, why) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why ~= nil) and (" · " .. tostring(why)) or "")); if not ok then fails = fails + 1 end end
FireEvent("PLAYER_LOGIN"); RunTimers(); RunTimers()
local ns = FORGEVER_NS

-- Familles « Unique - Équipé »
check("deux chevalières des Guetteurs : même famille", ns.ItemClash(275981, 275977) == true and ns.ITEM_LIMIT[275981] == 710)
check("deux bijoux de Terremine : même famille", ns.ItemClash(272437, 272439) == true)
check("le même objet n'est pas « une autre pièce de la famille »", ns.ItemClash(275981, 275981) == false)
check("objets sans famille, ou de familles différentes", ns.ItemClash(275981, 272437) == false and ns.ItemClash(13965, 13968) == false and ns.ItemClash(nil, 5) == false)
local bad
for id in pairs(ns.ITEM_LIMIT) do if not ns.DBItem(id) then bad = id end end
check("chaque objet d'une famille est dans la base", bad == nil, bad)
-- Une chevalière portée : une autre de la famille ne peut que la remplacer, jamais aller à l'autre doigt
do
  local links = {}
  for sl, l in pairs(ns:Equipped().links) do links[sl] = l end
  local keepEq = ns.Equipped
  local real = ns:Equipped()
  local function wear(a, b)
    links[11], links[12] = a and ("item:" .. a) or nil, b and ("item:" .. b) or nil
    local e = setmetatable({ links = links }, { __index = real })
    ns.Equipped = function() return e end
    ns:InvalidateCaches("gear")
  end
  -- doigt 1 : une chevalière forte de la famille ; doigt 2 : un anneau très faible
  wear(275981, 862)
  local new, old, where = ns:CompareToEquipped("wfo:275977")
  check("autre chevalière : comparée à celle que tu portes (Doigt 1), pas à l'anneau faible", where == ns.SLOT_NAMES[11], where)
  wear(862, 275981)
  new, old, where = ns:CompareToEquipped("wfo:275977")
  check("… quel que soit le doigt qui la porte (Doigt 2)", where == ns.SLOT_NAMES[12], where)
  wear(862, 863)
  new, old, where = ns:CompareToEquipped("wfo:275977")
  check("aucune chevalière portée : comparaison normale, au plus faible", where == ns.SLOT_NAMES[11] or where == ns.SLOT_NAMES[12])
  ns.Equipped = keepEq
  ns:InvalidateCaches("gear")
end

-- Toucher / critique d'une seule sorte
local d = ns.DBItem(13255) -- Gantelets de vise-juste : « toucher avec les armes à distance » 3 %
check("gants de toucher à distance : RHIT dans les données, plus de HIT", d and d.stats.RHIT == 30 and d.stats.HIT == nil, d and d.stats.HIT)
check("bijou de critique des sorts : SCRIT ; bijou de critique physique : PCRIT", ns.DBItem(13968).stats.SCRIT == 14 and ns.DBItem(13965).stats.PCRIT == 14)
local P = ns.PROFILES
check("ns.SchoolStat : à distance pour le chasseur seulement", ns.SchoolStat("RHIT", P.HUNTER_MM) == "HIT" and ns.SchoolStat("RHIT", P.WARRIOR_FURY) == nil and ns.SchoolStat("RHIT", P.MAGE_FIRE) == nil)
check("ns.SchoolStat : critique physique pour qui tape, des sorts pour qui lance", ns.SchoolStat("PCRIT", P.ROGUE_COMBAT) == "CRIT" and ns.SchoolStat("PCRIT", P.HUNTER_MM) == "CRIT"
  and ns.SchoolStat("PCRIT", P.MAGE_FIRE) == nil and ns.SchoolStat("SCRIT", P.MAGE_FIRE) == "CRIT" and ns.SchoolStat("SCRIT", P.PRIEST_HOLY) == "CRIT" and ns.SchoolStat("SCRIT", P.ROGUE_COMBAT) == nil)
check("ns.SchoolStat : les autres stats ne changent pas", ns.SchoolStat("HIT", P.MAGE_FIRE) == "HIT" and ns.SchoolStat("AGI", nil) == "AGI")
local function sc(stats, key) return ns:StatsScore(stats, key) end
check("toucher à distance : compte pour un chasseur qui en a besoin, zéro pour un guerrier",
  sc({ RHIT = 30 }, "HUNTER_MM") == sc({ HIT = 30 }, "HUNTER_MM") and sc({ RHIT = 30 }, "WARRIOR_FURY") == 0 and sc({ HIT = 30 }, "WARRIOR_FURY") > 0)
check("critique des sorts : compte pour un mage, zéro pour un voleur", sc({ SCRIT = 14 }, "MAGE_FIRE") == sc({ CRIT = 14 }, "MAGE_FIRE") and sc({ SCRIT = 14 }, "MAGE_FIRE") > 0 and sc({ SCRIT = 14 }, "ROGUE_COMBAT") == 0)
check("critique physique : compte pour un voleur, zéro pour un mage", sc({ PCRIT = 14 }, "ROGUE_COMBAT") == sc({ CRIT = 14 }, "ROGUE_COMBAT") and sc({ PCRIT = 14 }, "MAGE_FIRE") == 0)
local eye = ns:ScoreItem("wfo:13968", { profileKey = "ROGUE_COMBAT", intrinsic = true })
local eyeMage = ns:ScoreItem("wfo:13968", { profileKey = "MAGE_FIRE", intrinsic = true })
check("Œil de la bête (critique des sorts) : rien pour un voleur, quelque chose pour un mage", (eye or 0) == 0 and (eyeMage or 0) > 0, tostring(eye) .. " / " .. tostring(eyeMage))

-- Cannes à pêche : plus des haches
for _, id in ipairs({ 19022, 19970 }) do
  local f = ns.DBItem(id)
  check("canne à pêche " .. id .. " : sous-classe 20, aucune classe ne la porte comme arme", f and f.sub == 20 and not ns.ClassCanWear(f, "ROGUE", 60) and not ns.ClassCanWear(f, "WARRIOR", 60), f and f.sub)
end
local blank
for id in pairs(ns.ITEMS_DB) do
  local x = ns.DBItem(id)
  if x and x.cls == 2 and x.loc == "INVTYPE_2HWEAPON" and x.sub == 0 then blank = id end
end
check("aucune arme à deux mains rangée « hache à une main »", blank == nil, blank)
if ns.BisBoard then
  local two
  for _, r in ipairs(ns.BisBoard("ROGUE_COMBAT_VENOM", "pre").rows) do if r.slot == "2h" then two = r end end
  check("voleur : pas de ligne « Deux mains » dans le tableau BiS", two == nil, two and two.items[1].id)
end

-- Puissance d'attaque d'un effet : comptée une fois
local crest = ns.DBItem(23041)
check("Cimier du tueur : PA 107,3 et plus de PA à distance en double", crest and crest.stats.AP == 107.3 and crest.stats.RAP == nil, crest and crest.stats.RAP)

-- Étiquettes de table de butin : le nom du PNJ
check("noms anglais des PNJ : plus d'étiquette de table de butin", ns.ITEMS_NPC[9537] == "Hurley Blackbreath" and ns.ITEMS_NPC[9438] == "Dark Keeper Bethek" and ns.ITEMS_NPC[5716] == "Zul'Lor")
-- Vendeurs JcJ et camp gardés (la base du 23/12 les avait retirés)
local kc = ns.DBItem(16437)
check("récompense JcJ : vendeur et camp toujours là", kc and kc.fac == 1 and tostring(kc.src):sub(1, 2) == "v:", kc and kc.src)
check("pièce de raid qui avait perdu sa source : retrouvée", (ns.DBItem(278948) or {}).src ~= "")
if fails > 0 then print("ÉCHEC : " .. fails) os.exit(1) end
print("OBJETS (ANALYSE) OK")
