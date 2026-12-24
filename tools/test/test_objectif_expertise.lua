-- Objectif d'expertise (24/12/2026) : l'expertise au-delà de ce que la cible esquive (ou pare, pour un tank) ne compte
-- plus dans la note d'un objet. Lancer depuis la racine du dépôt (noms de personnages fictifs).
dofile("tools/test/wowmock.lua")
PLAYER = { class = "WARRIOR", level = 60, faction = "Alliance", name = "Testguerrier" }
local ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
local n = 0
local function ok(cond, msg, extra) n = n + 1; assert(cond, "ÉCHEC : " .. msg .. (extra ~= nil and (" · " .. tostring(extra)) or "")); print("OK  " .. msg) end

-- Objets fictifs : seulement de l'expertise (10 points = 1 %)
local FAKE = {
  ["item:900001"] = { EXP = 20 }, ["item:900002"] = { EXP = 30 }, ["item:900003"] = { EXP = 100 },
  ["item:900004"] = { EXP = 20, STR = 10 }, ["item:900005"] = { STR = 10 },
}
local realStats, realEq, realLoc = ns.GetItemStatTable, ns.Equipped, ns.GetEquipLoc
ns.GetItemStatTable = function(self, link) if FAKE[link] then return FAKE[link] end return realStats(self, link) end
ns.GetEquipLoc = function(link) if FAKE[link] then return "INVTYPE_NECK" end return realLoc(link) end
local worn = {}
ns.Equipped = function() return { links = worn } end
local function reset() ns:InvalidateCaches("equip") end
local KEY, TANK = "WARRIOR_FURY", "WARRIOR_PROT"
local w = ns:GetWeights(KEY)
ok(type(w.EXP) == "number" and w.EXP > 0, "la spé compte l'expertise", w.EXP)
local per = w.EXP / ns:RatingPerPercent("EXP")
local function score(link, key, opts)
  opts = opts or {}; opts.slot = opts.slot or 2; opts.profileKey = key or KEY
  return ns:ScoreItem(link, opts)
end
local function near(a, b) return math.abs(a - b) < 0.01 end

-- Réglages de départ
ok(ns.db.caps.exp == 6.5 and ns.db.caps.exptank == 14, "objectifs de départ : 6,5 % de dos, 14 % pour un tank")
ok(ns:ExpCap(ns.PROFILES[KEY]) == 6.5, "spé d'attaque : 6,5 %")
ok(ns:ExpCap(ns.PROFILES[TANK]) == 14 or ns:GetWeights(TANK).EXP == nil or ns:GetWeights(TANK).EXP == 0, "tank : 14 % (s'il compte l'expertise)")
ok(ns:ExpCap(ns.PROFILES.MAGE_FROST or ns.PROFILES.MAGE_FIRE) == nil, "lanceur de sorts : aucun objectif")
ok(ns:ExpCap(nil) == nil, "spé inconnue : aucun objectif")

-- Rien de porté : tout compte jusqu'à 6,5 % (65 points)
reset()
local _, pct0 = ns:GetCurrentExp()
ok(pct0 == 0, "sans expertise portée : 0 %", pct0)
ok(near(score("item:900001"), 20 * per), "20 points sous l'objectif : tout compte", score("item:900001"))
ok(near(score("item:900003"), 65 * per), "100 points d'un coup : seuls 65 comptent", score("item:900003"))
ok(near(score("item:900003", KEY, { intrinsic = true }), 100 * per), "valeur propre (classements) : sans objectif")

-- 50 points déjà portés : il reste 15 points de place
worn[11] = "item:900001"; worn[12] = "item:900002"; reset()
local rating, pct = ns:GetCurrentExp()
ok(rating == 50 and pct == 5, "expertise portée lue : 50 points, 5 %", rating)
ok(near(score("item:900001", KEY, { slot = 3 }), 15 * per), "nouvelle pièce : seule la place restante compte", score("item:900001", KEY, { slot = 3 }))
-- La pièce portée, notée à sa place : son expertise retirée avant de compter
ok(near(score("item:900002", KEY, { slot = 12, replacedExp = 30 }), 30 * per), "pièce portée : toute son expertise sert")
ok(near(score("item:900003", KEY, { slot = 12, replacedExp = 30 }), 45 * per), "remplaçante de 100 points : 45 utiles")
-- Objectif atteint : l'expertise en plus ne vaut plus rien, le reste de l'objet si
worn[13] = "item:900001"; reset()
ok(near(score("item:900004", KEY, { slot = 3 }), score("item:900005", KEY, { slot = 3 })) and score("item:900005", KEY, { slot = 3 }) > 0,
  "objectif atteint : l'objet vaut ses autres stats")
-- Le jeu annonce plus que l'équipement (talents, race) : c'est lui qui compte
worn[13] = nil
GetExpertisePercent = function() return 6 end
reset()
ok(select(2, ns:GetCurrentExp()) == 6, "le jeu annonce 6 % : pris tel quel")
ok(near(score("item:900001", KEY, { slot = 3 }), 5 * per), "il ne reste que 0,5 % de place")
GetExpertisePercent = function() return "?" end
reset()
ok(select(2, ns:GetCurrentExp()) == 5, "réponse illisible du jeu : l'équipement fait foi")
GetExpertisePercent = nil

-- Tank : 14 %
if ns:ExpCap(ns.PROFILES[TANK]) then
  local wt = ns:GetWeights(TANK)
  local pt = wt.EXP / ns:RatingPerPercent("EXP")
  reset()
  ok(near(score("item:900003", TANK, { slot = 3 }), 90 * pt), "tank : 140 points d'objectif, 50 portés, 90 utiles", score("item:900003", TANK, { slot = 3 }))
end

-- Objectif changé ou coupé (/wfo cap exp)
SlashCmdList.WFOPTIMIZER("cap exp 10")
ok(ns.db.caps.exp == 10, "/wfo cap exp 10 : pris")
ok(near(score("item:900003", KEY, { slot = 3 }), 50 * per), "objectif à 10 % : 50 points de place")
SlashCmdList.WFOPTIMIZER("cap exp 0")
ok(ns:ExpCap(ns.PROFILES[KEY]) == nil and near(score("item:900003", KEY, { slot = 3 }), 100 * per), "objectif à 0 : plus de limite")
SlashCmdList.WFOPTIMIZER("cap exp 6.5")
-- (audit du 24/12/2026) « /wfo cap » seul dit aussi l'objectif d'expertise
do
  local out, keep = {}, ns.Print
  ns.Print = function(t) out[#out + 1] = tostring(t) end
  SlashCmdList.WFOPTIMIZER("cap")
  ns.Print = keep
  local all = table.concat(out, " | ")
  ok(all:find("expertise", 1, true) ~= nil and all:find("6.5", 1, true) ~= nil and all:find("14", 1, true) ~= nil, "/wfo cap : les objectifs d'expertise sont affichés", all)
end

-- Tout l'ensemble au niveau 60 : même règle, et le résumé le dit
worn = {}; ns.Equipped = function() return { links = worn } end; reset()
ns.GetItemStatTable, ns.GetEquipLoc, ns.Equipped = realStats, realLoc, realEq
reset()
local full = ns.BestFullSet and ns:BestFullSet(KEY)
if full then
  ok(full.exp ~= nil and full.exp.cap == 65 and full.exp.over >= 0, "tout l'ensemble : l'objectif d'expertise est suivi", full.exp and full.exp.cap)
end
print(n .. " vérifications OK")
