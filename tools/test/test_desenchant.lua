-- Désenchantement : ce que WoW Forever change, les objets refusés par le jeu, le Récupérateur arcanique, les essences
-- sans prix, et ce que l'addon apprend de tes propres résultats (ConfortInfobulles.lua, DesenchantAppris.lua)
dofile("tools/test/test_drakotan.lua")
local fails = 0
local function check(label, ok, extra) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and extra ~= nil) and (" : " .. tostring(extra)) or "")); if not ok then fails = fails + 1 end end
FireEvent("PLAYER_LOGIN"); RunTimers(); RunTimers()
local function near(a, b) return a and math.abs(a - b) < 1e-9 end
local function of(q, il, wp, id, sal) local t = {}; local parts = ns.DisenchantParts(q, il, wp, id, sal); for _, p in ipairs(parts or {}) do t[p[1]] = p end; return t, parts end

-- Ce que Forever change
local g, parts = of(2, 28, true)
check("arme verte 26-30 : essence de magie supérieure, pas d'astrale", near(g[10939][2], 0.75) and not g[11082] and near(g[11083][2], 0.20) and near(g[11084][2], 0.05))
g = of(2, 28, false)
check("armure verte 26-30 : l'astrale reste", near(g[11082][2], 0.20) and near(g[11083][2], 0.75))
g, parts = of(3, 12, false)
check("bleu sous 16 : poussière et essence, à confirmer", near(g[10940][2], 0.77) and near(g[10938][2], 0.23) and parts.unsure == true and parts.key == "a3:15", parts.key)
g, parts = of(3, 18, true)
check("arme bleue 16-20 : essence d'abord, taux sûrs", near(g[10939][2], 0.75) and near(g[10978][2], 0.05) and not parts.unsure and parts.key == "w3:20")
g, parts = of(3, 23, false)
check("bleu dès 21 : son éclat, toujours", near(g[10978][2], 1) and parts.key == "3:25")
g, parts = of(4, 58, false)
check("épique 56-60 : cristal à 80 %, sinon de grands éclats", near(g[20725][2], 0.8) and near(g[14344][2], 0.2) and g[14344][3] == 2 and g[14344][4] == 4 and parts.unsure == true)
g = of(4, 70, true)
check("épique au-delà de 60 : un ou deux cristaux", g[20725][3] == 1 and g[20725][4] == 2)
g = of(4, 53, false)
check("épique 51-55 : inchangé", near(g[14343][2], 1))
g, parts = of(3, 40, false, 9398)
check("un bleu qui donne ce que donne un vert", g[11137] and g[11135] and parts.unsure == true and parts.key == nil)
check("objet de niveau trop bas : rien", ns.DisenchantParts(2, 3, false) == nil)
for q = 2, 4 do for ilvl = 5, 90 do for _, wp in ipairs({ false, true }) do
  local sum, p0 = 0, ns.DisenchantParts(q, ilvl, wp)
  for _, p in ipairs(p0 or {}) do sum = sum + p[2] end
  if not p0 or math.abs(sum - 1) > 0.001 or not p0.key then check("chances à 100 % et palier connu", false, q .. "/" .. ilvl .. " = " .. sum) end
end end end

-- Objets refusés par le jeu : la liste des fichiers du jeu
local n = 0; for _ in pairs(ns.NO_DISENCHANT) do n = n + 1 end
check("liste des objets non désenchantables : plus de mille", n > 1000, n)
for _, id in ipairs({ 11287, 11288, 11289, 11290, 247789, 249144, 249234, 249232, 249237, 249385, 16345, 18582 }) do
  if not ns.NO_DISENCHANT[id] then check("objet refusé par le jeu", false, id) end
end
check("un objet ordinaire n'y est pas", not ns.NO_DISENCHANT[2589] and not ns.NO_DISENCHANT[12640])
check("version des fichiers du jeu écrite", ns.isStr(ns.DISENCHANT_BUILD) and ns.DISENCHANT_BUILD:find("^%d+%.%d+%.%d+%.%d+$") ~= nil)
local own = next(ns.DISENCHANT_OWN_LOOT)
check("objet à butin propre : aucune estimation", own and ns.DisenchantParts(3, 60, false, own) == nil)

-- Récupérateur arcanique
g, parts = of(2, 57, false, nil, true)
check("récupérateur : un de plus par lot", g[16204][3] == 1 and g[16204][4] == 3 and g[16203][4] == 3 and parts.salvager == true and parts.key == "a2:60+", parts.key)
check("récupérateur : l'éclat reste seul", g[14344][3] == 1 and g[14344][4] == 1)
g, parts = of(3, 57, false, nil, true)
check("récupérateur : rien de changé sur un bleu", g[14344][4] == 1 and not parts.salvager and parts.key == "3:999")
local aura
C_UnitAuras = C_UnitAuras or {}
C_UnitAuras.GetPlayerAuraBySpellID = function(id) if id == ns.SALVAGER_BUFF then return aura end end
check("pas d'effet : pas de récupérateur", ns.NearSalvager() == false)
aura = { spellId = ns.SALVAGER_BUFF }
check("effet présent : récupérateur", ns.NearSalvager() == true)
local combat = false
InCombatLockdown = function() return combat end
combat = true; check("en combat : impossible à savoir", ns.NearSalvager() == nil); combat = false
aura = nil

-- Essence sans prix : celui de sa jumelle
local PRICE = { [16204] = 1000, [16203] = 30000, [14344] = 100000 }
ns.AHPrice = function(_, id) return PRICE[id] end
local v, missing = ns:DisenchantValue({ { 16202, 1, 1, 1 } })
check("essence inférieure sans prix : un tiers de la supérieure", near(v, 10000) and not missing, v)
PRICE[16203], PRICE[16202] = nil, 9000
v = ns:DisenchantValue({ { 16203, 1, 1, 1 } })
check("essence supérieure sans prix : trois inférieures", near(v, 27000), v)
PRICE[16202] = nil
v, missing = ns:DisenchantValue({ { 16203, 0.2, 1, 2 } })
check("ni l'une ni l'autre : prix manquant", v == 0 and missing == true)
PRICE[16203] = 30000

-- Apprendre de tes résultats
ns:SetConfort("deLearn", true)
ns.DisenchantForget()
check("rien de noté au départ", ns.DisenchantSeenCount() == 0)
local base = ns.DisenchantParts(2, 57, false)
check("sans relevé : la table telle quelle", ns.DisenchantLearned(base) == base)
for i = 1, 40 do ns.DisenchantNote("a2:60", 16204, 1 + i % 2) end
for _ = 1, 10 do ns.DisenchantNote("a2:60", 16203, 1) end
check("cinquante relevés comptés", ns.DisenchantSeenCount() == 50)
local l = ns.DisenchantLearned(ns.DisenchantParts(2, 57, false))
local lt = {}; for _, p in ipairs(l) do lt[p[1]] = p end
check("résultats proches de la table : elle bouge un peu", l.learned == "blend" and l.own == 50 and lt[16204][2] > 0.75 and lt[16204][2] < 0.80 and lt[14344][2] < 0.05, lt[16204][2])
local sum = 0; for _, p in ipairs(l) do sum = sum + p[2] end
check("mélange : toujours 100 %", near(sum, 1), sum)
check("mélange : moyenne tirée vers ce que tu as vu", lt[16203][5] > 1.4 and lt[16203][5] < 1.5, lt[16203][5])
ns:SetConfort("deLearn", false)
local off = ns.DisenchantParts(2, 57, false)
check("apprentissage éteint : la table seule", ns.DisenchantLearned(off) == off)
ns:SetConfort("deLearn", true)
-- Une table fausse : tes résultats la remplacent
ns.DisenchantForget()
for _ = 1, 60 do ns.DisenchantNote("a2:60", 16203, 2) end
l = ns.DisenchantLearned(ns.DisenchantParts(2, 57, false))
check("résultats loin de la table : les tiens la remplacent", l.learned == "own" and #l == 1 and l[1][1] == 16203 and near(l[1][2], 1) and near(l[1][5], 2) and l.own == 60)
check("la note le dit", tostring(ns.DisenchantNoteText(l)):find("60", 1, true) ~= nil, ns.DisenchantNoteText(l))
-- Un taux mal connu : gardé tant qu'il y a peu de relevés, remplacé ensuite
ns.DisenchantForget()
for _ = 1, 10 do ns.DisenchantNote("4:60", 20725, 1) end
l = ns.DisenchantLearned(ns.DisenchantParts(4, 58, false))
check("taux mal connu, dix relevés : la table reste", l.unsure == true and l.own == 10 and not l.learned and near(l[1][2], 0.8))
check("la note prévient", tostring(ns.DisenchantNoteText(l)):find("mal connues", 1, true) ~= nil, ns.DisenchantNoteText(l))
for _ = 1, 25 do ns.DisenchantNote("4:60", 20725, 1) end
for _ = 1, 5 do ns.DisenchantNote("4:60", 14344, 3) end
l = ns.DisenchantLearned(ns.DisenchantParts(4, 58, false))
check("taux mal connu, quarante relevés : les tiens", l.learned == "own" and near(l[1][2], 35 / 40) and l[1][1] == 20725 and near(l[2][5], 3) and not l.unsure)
check("récupérateur : relevés à part", ns.DisenchantLearned(ns.DisenchantParts(2, 57, false, nil, true)).own == nil)
check("note refusée sans palier ni quantité", ns.DisenchantNote(nil, 1, 1) == false and ns.DisenchantNote("a2:60", 16204, 0) == false)

-- Noter un vrai désenchantement
ns.DisenchantForget()
local R = ns._DisRecorder
local LINK = "|cff1eff00|Hitem:9001::::::::60:::::|h[Robe]|h|r"
local LINK2 = "|cff1eff00|Hitem:9002::::::::60:::::|h[Épée]|h|r"
local INFO = { [9001] = { 2, 57, 4 }, [9002] = { 3, 57, 2 } }
C_Item.GetItemInfo = function(l)
  local i = INFO[tonumber(l) or tonumber(tostring(l):match("item:(%d+)"))]
  if i then return "Objet", l, i[1], i[2], 50, "", "", 1, "INVTYPE_CHEST", 0, 0, i[3] end
end
GetItemInfo = C_Item.GetItemInfo
local bags = { [LINK] = 1, [LINK2] = 1 }
ns._DisBags = function() local t = {}; for k, v in pairs(bags) do t[k] = v end; return t end
local T = 100
GetTime = function() return T end
R.Start(); R.Success(); R.Loot(16204, 2); bags[LINK] = nil; R.Bags()
check("un désenchantement noté", ns.DisenchantSeenCount() == 1 and ns.db.disSeen["a2:60"]["16204x2"] == 1, R.Dropped())
-- Le butin arrive après le sac
bags[LINK] = 1
R.Start(); R.Success(); bags[LINK] = nil; R.Bags(); R.Loot(16203, 1)
check("butin après le sac : noté aussi", ns.db.disSeen["a2:60"]["16203x1"] == 1, R.Dropped())
-- Un bleu
R.Start(); R.Success(); R.Loot(14344, 1); bags[LINK2] = nil; R.Bags()
check("un bleu : dans son palier", ns.db.disSeen["3:999"] and ns.db.disSeen["3:999"]["14344x1"] == 1, R.Dropped())
-- Cas douteux : rien n'est noté
local before = ns.DisenchantSeenCount()
bags = { [LINK] = 1, [LINK2] = 1 }
R.Start(); R.Success(); R.Loot(16204, 2); bags = {}; R.Bags()
check("deux objets partis : rien de noté", ns.DisenchantSeenCount() == before and R.Dropped() ~= nil)
bags = { [LINK] = 1 }
R.Start(); R.Success(); R.Loot(16204, 2); R.Loot(16203, 1); bags = {}; R.Bags()
check("deux composants : rien de noté", ns.DisenchantSeenCount() == before)
bags = { [LINK] = 1 }
R.Start(); R.Stop(); R.Loot(16204, 2); bags = {}; R.Bags()
check("sort interrompu : rien de noté", ns.DisenchantSeenCount() == before)
bags = { [LINK] = 1 }
R.Start(); R.Success(); T = T + 60; R.Loot(16204, 2); bags = {}; R.Bags()
check("butin trop tardif : rien de noté", ns.DisenchantSeenCount() == before)
bags = { [LINK2] = 1 }
R.Start(); R.Success(); R.Loot(16204, 2); bags = {}; R.Bags()
check("un bleu qui ne donne pas son éclat : rien de noté", ns.DisenchantSeenCount() == before, R.Dropped())
bags = { [LINK] = 1 }
R.Start(); R.Success(); R.Loot(2589, 3); bags = {}; R.Bags()
check("un butin qui n'est pas un composant : rien de noté", ns.DisenchantSeenCount() == before)
bags = { [LINK] = 1 }
combat = true; R.Start(); combat = false; R.Success(); R.Loot(16204, 2); bags = {}; R.Bags()
check("récupérateur illisible : rien de noté", ns.DisenchantSeenCount() == before)
bags = { [LINK] = 1 }
R.Start(); aura = { spellId = 1 }; R.Success(); R.Loot(16204, 2); bags = {}; R.Bags(); aura = nil
check("récupérateur arrivé en route : rien de noté", ns.DisenchantSeenCount() == before)
bags = { [LINK] = 1 }
aura = { spellId = 1 }; R.Start(); R.Success(); R.Loot(16204, 3); bags = {}; R.Bags(); aura = nil
check("avec le récupérateur : noté à part", ns.db.disSeen["a2:60+"] and ns.db.disSeen["a2:60+"]["16204x3"] == 1, R.Dropped())
ns:SetConfort("deLearn", false)
before = ns.DisenchantSeenCount()
bags = { [LINK] = 1 }
R.Start(); R.Success(); R.Loot(16204, 2); bags = {}; R.Bags()
check("apprentissage éteint : rien de noté", ns.DisenchantSeenCount() == before)
ns:SetConfort("deLearn", true)
-- Par les événements du jeu
bags = { [LINK] = 1 }
FireEvent("UNIT_SPELLCAST_START", "player", "x", 13262); FireEvent("UNIT_SPELLCAST_SUCCEEDED", "player", "x", 13262)
R.Loot(16204, 1); bags = {}; FireEvent("BAG_UPDATE_DELAYED")
check("événements du jeu : noté", ns.DisenchantSeenCount() == before + 1, R.Dropped())
bags = { [LINK] = 1 }
FireEvent("UNIT_SPELLCAST_START", "player", "x", 2575); R.Loot(16204, 1); bags = {}; FireEvent("BAG_UPDATE_DELAYED")
check("un autre sort : rien", ns.DisenchantSeenCount() == before + 1)
ns._DisBags = nil

print(fails == 0 and "OK     Désenchantement" or ("ÉCHEC  " .. fails))
if fails > 0 then os.exit(1) end
