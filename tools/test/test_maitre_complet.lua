-- Maître de classe : tout ce que faisait What's Training. Rangs remplacés (le jeu oublie l'ancien rang), sorts bloqués
-- avec leur raison, sorts appris par une quête de classe, plus tard, déjà appris et leur prix, sorts ignorés (tous les rangs,
-- hors du prix et du bouton « Tout apprendre »), réduction de réputation et de grade JcJ, grimoires du démoniste.
dofile("tools/test/wowmock.lua")
PLAYER = { class = "WARRIOR", level = 14, faction = "Horde", name = "Drakotan" }
local fails = 0
local function check(label, ok, why) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why ~= nil) and (" · " .. tostring(why)) or "")); if not ok then fails = fails + 1 end end
-- Guerrier orc niveau 14 : Cri de guerre rang 2 (5242) appris, pas le rang 1 (oublié par le jeu)
local KNOWN = { [5242] = true, [100] = true, [772] = true, [78] = true, [2457] = true }
function IsPlayerSpell(id) return KNOWN[id] or false end
local NAMES = { [78] = "Frappe héroïque", [284] = "Frappe héroïque", [285] = "Frappe héroïque", [71] = "Posture défensive", [6673] = "Cri de guerre", [5242] = "Cri de guerre" }
local RANKS = { [78] = "Rang 1", [284] = "Rang 2", [285] = "Rang 3" }
C_Spell = C_Spell or {}
C_Spell.GetSpellName = function(id) return NAMES[id] or ("Sort" .. id) end
C_Spell.GetSpellSubtext = function(id) return RANKS[id] end
C_Spell.GetSpellTexture = function() return "x" end
local REP = {}
C_Reputation = C_Reputation or {}
C_Reputation.GetFactionDataByID = function(id) return REP[id] and { name = "Orgrimmar", reaction = REP[id] } or { name = "?", reaction = 4 } end
local ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); FireEvent("PLAYER_ENTERING_WORLD"); RunTimers()
local RANK = 0
ns.PvPRank = function() return RANK end
local function ids(l) local t = {} for _, e in ipairs(l) do t[e.id or e.key] = e end return t end

local P = ns:TrainerPlan(6)
local now, known, soon, blocked, quests = ids(P.now), ids(P.known), ids(P.soon), ids(P.blocked), ids(P.quests)
check("rang 1 oublié par le jeu, rang 2 connu : le rang 1 compte comme appris", known[6673] and not now[6673], now[6673] and "proposé")
check("Frappe héroïque rang 2 : à apprendre maintenant", now[284] ~= nil)
check("rang 3 (niveau 16) : bientôt", soon[285] ~= nil)
check("Posture défensive : par une quête de ta race (quête 1498, Tarides)", quests[71] and quests[71].quests[1] == 1498 and quests[71].areas[1] == 17 and quests[71].lvl == 10)
check("Vengeance (niveau 14) : bloquée, il faut d'abord la Posture défensive", blocked[6572] and blocked[6572]._why[1] == "rank" and blocked[6572]._why[2] == 71)
check("déjà appris : prix dépensé compté", P.spent > 0 and #P.known >= 4, #P.known .. " · " .. P.spent)
check("plus tard : les sorts au-delà de 6 niveaux", #P.later > 50, #P.later)
check("sans réputation ni grade : prix plein", P.pct == 0 and P.cost == P.base, P.cost .. "/" .. P.base)

-- Réduction : Honoré avec Orgrimmar → 10 % ; le grade 3 en JcJ ne compte pas sur Forever
REP[76] = 6
P = ns:TrainerPlan(6)
local want = 0
for _, e in ipairs(P.now) do want = want + math.floor((e.cost * 90 + 50) / 100) end
check("Honoré avec Orgrimmar : 10 % de moins", P.pct == 10 and P.cost == want and P.from == "Orgrimmar", P.pct .. " · " .. P.cost .. "/" .. want)
RANK = 3
P = ns:TrainerPlan(6)
check("grade 3 en JcJ : pas de réduction en plus sur Forever (What's Training 12.1.0)", P.pct == 10, P.pct)
REP[76], RANK = nil, 2
check("amical et grade 2 : rien", ns:TrainerPlan(6).pct == 0)
RANK = 0

-- Ignorer (clic droit) : tous les rangs du même sort, hors du prix
local before = ns:TrainerPlan(6)
ns.TrainerToggleIgnore(284)
P = ns:TrainerPlan(6)
local ign = ids(P.ignored)
check("Frappe héroïque ignorée : tous ses rangs", ign[284] and ign[285] and ign[78] == nil, (ign[284] and "284 " or "") .. (ign[285] and "285" or ""))
check("plus dans « maintenant » ni dans le prix", not ids(P.now)[284] and P.cost < before.cost, P.cost .. " < " .. before.cost)
check("rappel au passage de niveau : sans le sort ignoré", #select(1, ns:TrainerList(0)) == #before.now - 1)

-- La page : sections, clic droit pour ignorer / reprendre
ns:ShowHub("trainer")
local heads, row = {}, nil
for _, d in ipairs(WFOHubFrame.list) do
  if d.header then heads[#heads + 1] = d.header end
  if d.spellID == 284 then row = d end
end
local function has(h) for _, x in ipairs(heads) do if x:find(h, 1, true) == 1 then return true end end return false end
check("page : maintenant, bloqués, quête, bientôt, ignorés", has("À apprendre maintenant") and has("Bloqués") and has("Par une quête de classe") and has("Bientôt") and has("Ignorés"), table.concat(heads, " | "))
check("page : « Plus tard » et « Déjà appris » fermés au départ", not has("Plus tard") and not has("Déjà appris"))
check("ligne ignorée : clic droit pour la reprendre", row and row.onRightClick ~= nil)
row.onRightClick()
check("reprise : de nouveau à apprendre", ids(ns:TrainerPlan(6).now)[284] ~= nil)
local tb = WFOHubFrame.toolButtons
tb[2]._scripts.OnClick(tb[2])
heads = {}
for _, d in ipairs(WFOHubFrame.list) do if d.header then heads[#heads + 1] = d.header end end
check("bouton « Déjà appris » : la section s'ouvre avec le total dépensé", has("Déjà appris · "), table.concat(heads, " | "))
tb[2]._scripts.OnClick(tb[2])

-- « Tout apprendre » : le sort ignoré reste chez le maître
ns.TrainerToggleIgnore(284)
Enum.TrainerType = Enum.TrainerType or { Class = 0, Pet = 2 }
C_Trainer = { GetTrainerType = function() return 0 end }
local TEACH = { { "Frappe héroïque", "Rang 2", 100, 284 }, { "Charge", "Rang 2", 100, 6178 } }
GetNumTrainerServices = function() return #TEACH end
GetTrainerServiceInfo = function(i) return TEACH[i][1], "available", 1, 1, TEACH[i][2] end
GetTrainerServiceCost = function(i) return TEACH[i][3], false end
BuyTrainerService = function() end
C_TooltipInfo = C_TooltipInfo or {}
C_TooltipInfo.GetTrainerService = function(i) return { id = TEACH[i][4] } end
local l = ns._TrainList()
check("« Tout apprendre » : le sort ignoré est laissé", #l == 1 and l[1].name:find("Charge") ~= nil, #l)
ns.TrainerToggleIgnore(284)
check("« Tout apprendre » : repris, il revient", #ns._TrainList() == 2)

-- Maîtrises d'armes : connues listées à part, prix du maître le plus proche avec ta réduction
local all = ns:WeaponsToLearn(true)
local k = 0
for _, w in ipairs(all) do if w.known then k = k + 1 end end
check("maîtrises : la liste complète garde aussi les connues", #all >= #ns:WeaponsToLearn() and #all > 0, #all)

-- Démoniste : grimoires, appris d'après le grimoire du démon présent (succube 1863 / incube)
PLAYER = { class = "WARLOCK", level = 30, faction = "Horde", name = "Drakotan" }
P = ns:TrainerPlan(6)
check("démoniste : 70 grimoires à acheter", #P.tomes == 70 and P.tomesKnown == 0, #P.tomes)
local PETBOOK = { [6360] = true }
C_SpellBook = C_SpellBook or {}
C_SpellBook.IsSpellInSpellBook = function(id, bank) return bank == Enum.SpellBookSpellBank.Pet and PETBOOK[id] or false end
Enum.SpellBookSpellBank = Enum.SpellBookSpellBank or { Player = 0, Pet = 1 }
UnitExists = function(u) return u == "pet" end
local PETGUID = "Creature-0-1-2-3-1863-0000AAAA"
UnitGUID = function(u) return u == "pet" and PETGUID or nil end
ns:ScanDemonSpells()
P = ns:TrainerPlan(6)
local tk = {}
for _, t in ipairs(P.tomes) do tk[t.key] = true end
check("succube : Baiser apaisant (grimoire 16375) appris pour elle seule", not tk["tome:16375:Succubus"] and tk["tome:16375:Incubus"] and P.tomesKnown == 1, P.tomesKnown)
PETGUID = "Creature-0-1-2-3-999999-0000AAAA"
ns:ScanDemonSpells()
P = ns:TrainerPlan(6)
check("incube : le même grimoire, noté pour lui aussi", P.tomesKnown == 2, P.tomesKnown)
local t1
for _, t in ipairs(P.tomes) do if t.item == 16321 then t1 = t end end
ns.TomeToggle(t1)
check("clic sur un grimoire : noté appris à la main", ns:TrainerPlan(6).tomesKnown == 3)
ns:ShowHub("trainer")
local th = false
for _, d in ipairs(WFOHubFrame.list) do if d.header and d.header:find("Grimoires du démon", 1, true) then th = true end end
check("page du démoniste : section des grimoires", th)

print(fails == 0 and "MAÎTRE COMPLET OK" or ("ÉCHEC : " .. fails .. " contrôle(s)"))
