-- Page JcJ : le rang et ses points sont ceux du panneau JcJ de Forever (faction « à renommée » n° 2800,
-- interface du jeu Camelot/PVPRankFrame.lua), pas le niveau d'honneur de la version moderne (UnitHonor*, 5 500)
dofile("tools/test/test_drakotan.lua")
local fails = 0
local function check(label, ok) print((ok and "OK     " or "ÉCHEC  ") .. label); if not ok then fails = fails + 1 end end
local function clean(s) return (tostring(s or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
local function rows()
  local t = {}
  for _, r in ipairs(WFOHubFrame.rows) do
    if r._shown then
      t[#t + 1] = { head = r.isHead and clean(r.data.header or r.head._text) or nil, name = not r.isHead and clean(r.name._text) or nil,
        sub = r.sub and clean(r.sub._text), right = r.right and clean(r.right._text), right2 = r.right2 and clean(r.right2._text) }
    end
  end
  return t
end
local function find(list, key, text)
  for _, r in ipairs(list) do if r[key] and r[key]:find(text, 1, true) then return r end end
end
-- La fiche du haut : textes, progression du trait, rang choisi à droite
local function card()
  local v = ns._Pvp.view()
  local t = { over = clean(v.over._text), title = clean(v.title._text), points = clean(v.points._text), todo = clean(v.todo._text), week = clean(v.week._text),
    num = clean(v.med.num.text._text), goal = v.med.goal, head = clean(v.side.head._text), need = clean(v.side.need._text), side = clean(v.side.title._text), sub = clean(v.side.sub._text), rows = {} }
  for i, x in ipairs(v.side.rows) do if x._shown then t.rows[#t.rows + 1] = clean(x.text._text) end end
  return t
end
local function tipOf(r) local t = {}; for _, l in ipairs(ns._Pvp.view().steps[r].tip) do t[#t + 1] = clean(l[1]) end return table.concat(t, " | ") end

-- Le niveau d'honneur moderne du client (ce qu'affichait l'addon : « Rang 1 », « 0 / 5 500 ») doit être ignoré
UnitHonor = function() return 0 end
UnitHonorMax = function() return 5500 end
UnitHonorLevel = function() return 1 end
GetPVPRankInfo = function(r) return "Sergent", r - 4 end
GetPVPLifetimeStats = function() return 1234, 8 end
GetPVPSessionStats = function() return 5, 120 end
UnitFactionGroup = function() return "Horde", "Horde" end
C_CurrencyInfo = C_CurrencyInfo or {}
C_CurrencyInfo.GetCurrencyListSize = function() return 3 end
C_CurrencyInfo.GetCurrencyListInfo = function(i)
  return ({ { name = "Points d'honneur", quantity = 4200, maxQuantity = 15000 }, { name = "Points de rang", quantity = 3000 }, { name = "Insigne", quantity = 1 } })[i]
end

-- Faction des points de rang (valeurs lues par le panneau JcJ du jeu)
local INFO, totals = nil, true
C_MajorFactions = {
  GetMajorFactionProgressionInfo = function(id) if id == 2800 then return INFO end end,
  GetTotalReputationForRenownLevel = function(id, r)
    if totals and id == 2800 then return r > 0 and ns.PVP_RANK_POINTS[r] or 0 end
  end,
}

-- 1) Rang 6, à mi-chemin du rang 7, plafond de la semaine au rang 8, saison limitée au rang 10
INFO = { renownLevel = 6, renownReputationEarned = 825, renownLevelThreshold = 1650,
  currentWeekProgressiveMaxLevel = 8, previousWeekProgressiveMaxLevel = 7, maxLevel = 10 }
local p = ns:PvPInfo()
check("rang 6 lu sur la faction 2800 (pas le niveau d'honneur 1)", p.rank == 6 and ns:PvPRank() == 6)
check("points du rang en cours : 825 / 1650", p.rankCur == 825 and p.rankMax == 1650)
check("points de rang cumulés : 6750 + 825", p.rankPoints == 7575)
check("plafond de la semaine : rang 8 (10 200 points)", p.weekRank == 8 and p.weekPoints == 10200 and p.seasonMax == 10)
check("honneur lu dans les monnaies", p.honor == 4200)
ns:ShowHub("pvp")
check("page JcJ ouverte", WFOHubFrame.page == "pvp")
local c = card()
check("fiche : rang 6, insigne et titre", c.num == "6" and c.over:find("Rang 6", 1, true) and c.title == ns:PvPRankTitle(6, true))
check("fiche : 825 / 1 650, encore 825", c.points == "825 / 1 650 points de rang" and c.todo:find("encore 825 avant", 1, true) == 1)
check("arc : à moitié", math.abs(c.goal - 0.5) < 0.001)
check("plafond de la semaine : encore 2 625 points, jusqu'au rang 8", c.week == "Cette semaine : encore 2 625 points possibles, jusqu'au rang 8")
check("à droite : le prochain rang et ce qu'il débloque", c.head == "Prochain rang" and c.need == "" and c.side == ns:PvPRankTitle(7, true) and c.rows[1] == "Étendard de bataille")
check("infobulle d'un rang atteint, d'un rang hors semaine, d'un rang hors saison", tipOf(3):find("Débloqué", 1, true) and tipOf(9):find("Pas encore accessible cette semaine", 1, true)
  and tipOf(12):find("Pas accessible cette saison", 1, true) and not tipOf(8):find("accessible", 1, true))
do -- survols : une marche de l'échelle, une pièce de la fiche
  local v = ns._Pvp.view()
  local a, e1 = pcall(v.steps[8]._scripts.OnEnter, v.steps[8]); local b, e2 = pcall(v.steps[8]._scripts.OnLeave, v.steps[8])
  local r = v.side.rows[1]; local id = r.id; r.id = 1001
  local c2, e3 = pcall(r._scripts.OnEnter, r); r.id = id
  check("survols de la fiche sans erreur " .. tostring(e1 or e2 or e3 or ""), a and b and c2)
end
ns._Pvp.view().steps[8]._scripts.OnClick(ns._Pvp.view().steps[8])
c = card()
check("clic sur le rang 8 : total lu dans le jeu, points restants, récompense", c.head == "Rang 8" and c.sub:find("10 200 points de rang au total", 1, true) and c.need == "encore 2 625 points" and c.rows[1]:find("poignets", 1, true))
ns:ShowHub("home"); ns:ShowHub("pvp"); c = card()
check("page quittée puis rouverte : le prochain rang", c.head == "Prochain rang")
ns._PvpOpen("games")
local list = rows()
check("vue Mes parties : sans la fiche, titre", not ns._Pvp.view():IsShown() and WFOHubFrame.pageTitle._text == "JcJ · Mes parties")
check("aucun « 5 500 » sur la page", not find(list, "sub", "5 500") and not find(list, "right", "5 500"))
check("liste : session et à vie", find(list, "name", "Cette session") and find(list, "name", "À vie").right == "1 234")
ns._PvpHome(); list = rows()
check("page d'accueil : ce qu'il faut réunir", find(list, "head", "À réunir") ~= nil and find(list, "name", "Choisis tes récompenses") ~= nil and ns._Pvp.view():IsShown())
check("pièces JcJ pour toi", find(list, "head", "Pièces JcJ pour toi") ~= nil)

-- 1 bis) Valeurs relevées dans l'onglet JcJ du jeu (Drakotan, 8 décembre 2026) : « Rang 2 - Grunt »,
-- « Points de rang : 360 / 1050 », « Progression de rang totale : 2010 / 12150 »,
-- « Augmentation du plafond cette semaine : 1950 », « Récompenses au rang 3 : Cape de faction »
INFO = { renownLevel = 2, renownReputationEarned = 360, renownLevelThreshold = 1050,
  currentWeekProgressiveMaxLevel = 9, previousWeekProgressiveMaxLevel = 8, maxLevel = 14 }
p = ns:PvPInfo()
check("jeu : rang 2 Grunt, 360 / 1050", p.rank == 2 and p.rankName == "Grunt" and p.rankCur == 360 and p.rankMax == 1050)
check("jeu : progression totale 2010 / 12150, plafond +1950", p.rankPoints == 2010 and p.weekPoints == 12150 and p.weekRaise == 1950)
ns:ShowHub("pvp")
c = card()
check("jeu : rang 2 Grunt, 34 % de l'arc", c.num == "2" and c.title == "Grunt" and math.abs(c.goal - 360 / 1050) < 0.001)
check("jeu : rang 3 débloque la cape de faction, 360 / 1 050, encore 690", c.rows[1] == "Cape de faction" and c.points == "360 / 1 050 points de rang" and c.todo:find("encore 690", 1, true) == 1 and c.need == "")
check("jeu : plafond rang 9, encore 10 140", c.week == "Cette semaine : encore 10 140 points possibles, jusqu'au rang 9")

-- 2) Plafond de la semaine atteint
INFO = { renownLevel = 8, renownReputationEarned = 0, renownLevelThreshold = 1950, currentWeekProgressiveMaxLevel = 8, maxLevel = 14 }
ns:ShowHub("pvp")
check("plafond atteint", card().week == "Plafond de la semaine atteint : la suite s'ouvre la semaine prochaine")

-- 3) Rang maximum : plus de seuil (0) → 100 %, pas de « prochain rang »
INFO = { renownLevel = 14, renownReputationEarned = 0, renownLevelThreshold = 0, currentWeekProgressiveMaxLevel = 14, maxLevel = 14 }
ns:ShowHub("pvp")
c = card()
check("rang 14 : arc plein, rang maximum, plus rien à faire", c.num == "14" and c.goal == 1 and c.points == "Rang maximum atteint" and c.todo == "" and c.week == "")
check("rang 14 : ses récompenses, débloquées", c.head == "Débloqué" and c.need == "" and c.rows[1] == "Armes épiques")

-- 4) Sans rang : 0 / 750
INFO = { renownLevel = 0, renownReputationEarned = 300, renownLevelThreshold = 750, currentWeekProgressiveMaxLevel = 3, maxLevel = 14 }
p = ns:PvPInfo()
check("sans rang : rang 0, 300 points", p.rank == 0 and p.rankPoints == 300)
ns:ShowHub("pvp")
c = card()
check("sans rang : 0, 40 % de l'arc", c.num == "0" and c.title == "Pas encore de rang" and math.abs(c.goal - 0.4) < 0.001 and c.side == ns:PvPRankTitle(1, true))

-- 5) Le jeu ne donne pas les totaux : table de l'addon (mêmes valeurs)
totals = false
INFO = { renownLevel = 6, renownReputationEarned = 825, renownLevelThreshold = 1650, currentWeekProgressiveMaxLevel = 8, maxLevel = 10 }
p = ns:PvPInfo()
check("totaux de repli : 7575 et 10 200", p.rankPoints == 7575 and p.weekPoints == 10200)
totals = true

-- 6) Client sans cette faction : rang du jeu (UnitPVPRank), points lus dans la monnaie « Points de rang »
C_MajorFactions = nil
UnitPVPRank = function() return 8 end
p = ns:PvPInfo()
check("repli : rang 8, points de rang 3000", p.rank == 8 and p.rankPoints == 3000 and p.rankCur == nil)
UnitPVPRank = function() return 12 + 4 end -- (Classic : rang + 4)
check("repli Classic : 16 → rang 12", ns:PvPRank() == 12)
UnitPVPRank = nil
check("repli : meilleur rang de la saison", ns:PvPRank() == 8)
ns:ShowHub("pvp")
check("repli : page affichée", WFOHubFrame.page == "pvp" and card().num == "8")

-- 7) Anglais
EVENT_FRAMES, WFO_DB = {}, { lang = "en", langV2 = true }
local en = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
ns = en
UnitFactionGroup = function() return "Horde", "Horde" end
C_MajorFactions = { GetMajorFactionProgressionInfo = function() return { renownLevel = 4, renownReputationEarned = 435, renownLevelThreshold = 1350, currentWeekProgressiveMaxLevel = 9, maxLevel = 14 } end,
  GetTotalReputationForRenownLevel = function(_, r) return r > 0 and ns.PVP_RANK_POINTS[r] or 0 end,
  GetRenownRewardsForLevel = function(_, r) return r == 5 and { { uiOrder = 2, icon = 1, description = "Second" }, { uiOrder = 1, icon = 2, description = "Combat potions" } } or {} end }
GetText = function(k) return ({ PVP_RANK_8_0 = "Senior Sergeant", PVP_RANK_9_0 = "First Sergeant" })[k] end
GetLocale = function() return "enUS" end
ns:ShowHub("pvp"); RunTimers(); c = card()
check("anglais : titres et récompenses du jeu, dans l'ordre du jeu", c.title == "Senior Sergeant" and c.side == "First Sergeant" and c.rows[1] == "Combat potions" and c.rows[2] == "Second")
check("anglais : phrases (" .. c.todo .. " / " .. c.week .. ")", c.todo == "915 to First Sergeant" and c.points == "435 / 1,350 rank points" and c.week == "This week: 7,815 more points possible, up to rank 9" and c.head == "Next rank")
GetLocale = function() return "deDE" end
check("jeu dans une autre langue que l'addon : textes de l'addon", ns:PvPRankTitle(4, true) == "Sergent-chef" and #ns:PvPRewards(5) == 1)

if fails > 0 then error(fails .. " échec(s)") end
print("OK page JcJ")
