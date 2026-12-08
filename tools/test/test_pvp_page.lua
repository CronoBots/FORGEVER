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
      t[#t + 1] = { head = r.isHead and clean(r.head._text) or nil, name = not r.isHead and clean(r.name._text) or nil,
        sub = r.sub and clean(r.sub._text), right = r.right and clean(r.right._text), right2 = r.right2 and clean(r.right2._text) }
    end
  end
  return t
end
local function find(list, key, text)
  for _, r in ipairs(list) do if r[key] and r[key]:find(text, 1, true) then return r end end
end
local function card(i) return clean(WFOHubFrame.cards[i].value._text), clean(WFOHubFrame.cards[i].label._text) end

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
local v1, l1 = card(1)
local v2, l2 = card(2)
check("case 1 : « Rang 6 »", v1 == "Rang 6")
check("case 2 : « 50 % » vers le rang 7", v2 == "50 %" and l2 == "Vers le rang 7")
local list = rows()
local nextRow = find(list, "name", "Rang 7")
check("prochain rang : 825 / 1 650 points, 825 à faire", nextRow and nextRow.sub:find("825 / 1 650 points de rang", 1, true) and nextRow.right == "825 à faire")
local week = find(list, "name", "Plafond de la semaine")
check("plafond de la semaine : rang 8, encore 2 625 points", week and week.name == "Plafond de la semaine : rang 8" and week.right == "2 625")
check("rang maximum de la saison indiqué", week and week.sub:find("rang maximum de la saison : 10", 1, true))
local r8 = find(list, "sub", "Rang 8 ·")
check("récompenses : total du rang 8 lu dans le jeu", r8 and r8.sub:find("10 200 points de rang au total", 1, true))
check("aucun « 5 500 » sur la page", not find(list, "sub", "5 500") and not find(list, "right", "5 500"))

-- 1 bis) Valeurs relevées dans l'onglet JcJ du jeu (Drakotan, 8 décembre 2026) : « Rang 2 - Grunt »,
-- « Points de rang : 360 / 1050 », « Progression de rang totale : 2010 / 12150 »,
-- « Augmentation du plafond cette semaine : 1950 », « Récompenses au rang 3 : Cape de faction »
INFO = { renownLevel = 2, renownReputationEarned = 360, renownLevelThreshold = 1050,
  currentWeekProgressiveMaxLevel = 9, previousWeekProgressiveMaxLevel = 8, maxLevel = 14 }
p = ns:PvPInfo()
check("jeu : rang 2 Grunt, 360 / 1050", p.rank == 2 and p.rankName == "Grunt" and p.rankCur == 360 and p.rankMax == 1050)
check("jeu : progression totale 2010 / 12150, plafond +1950", p.rankPoints == 2010 and p.weekPoints == 12150 and p.weekRaise == 1950)
ns:ShowHub("pvp")
v1, l1 = card(1); v2, l2 = card(2)
check("jeu : cases « Rang 2 » Grunt, « 34 % » vers le rang 3", v1 == "Rang 2" and l1 == "Grunt" and v2 == "34 %" and l2 == "Vers le rang 3")
list = rows()
nextRow = find(list, "name", "Rang 3")
check("jeu : rang 3 débloque la cape de faction, 360 / 1 050, 690 à faire", nextRow and nextRow.sub:find("Cape de faction", 1, true)
  and nextRow.sub:find("360 / 1 050 points de rang", 1, true) and nextRow.right == "690 à faire")
week = find(list, "name", "Plafond de la semaine")
check("jeu : plafond rang 9, 2 010 / 12 150, relevé de 1 950, encore 10 140", week and week.name == "Plafond de la semaine : rang 9"
  and week.sub:find("progression totale : 2 010 / 12 150", 1, true) and week.sub:find("plafond relevé de 1 950 cette semaine", 1, true)
  and not week.sub:find("saison", 1, true) and week.right == "10 140")

-- 2) Plafond de la semaine atteint
INFO = { renownLevel = 8, renownReputationEarned = 0, renownLevelThreshold = 1950, currentWeekProgressiveMaxLevel = 8, maxLevel = 14 }
ns:ShowHub("pvp")
week = find(rows(), "name", "Plafond de la semaine")
check("plafond atteint", week and week.right == "Atteint" and week.sub:find("semaine prochaine", 1, true) and not week.sub:find("saison", 1, true))

-- 3) Rang maximum : plus de seuil (0) → 100 %, pas de « prochain rang »
INFO = { renownLevel = 14, renownReputationEarned = 0, renownLevelThreshold = 0, currentWeekProgressiveMaxLevel = 14, maxLevel = 14 }
ns:ShowHub("pvp")
v1 = card(1); v2, l2 = card(2)
check("rang 14 : 100 %, « Rang maximum »", v1 == "Rang 14" and v2 == "100 %" and l2 == "Rang maximum")
check("rang 14 : pas de section « Prochain rang »", not find(rows(), "head", "Prochain rang"))

-- 4) Sans rang : 0 / 750
INFO = { renownLevel = 0, renownReputationEarned = 300, renownLevelThreshold = 750, currentWeekProgressiveMaxLevel = 3, maxLevel = 14 }
p = ns:PvPInfo()
check("sans rang : rang 0, 300 points", p.rank == 0 and p.rankPoints == 300)
ns:ShowHub("pvp")
v1 = card(1); v2, l2 = card(2)
check("sans rang : « Aucun », 40 % vers le rang 1", v1 == "Aucun" and v2 == "40 %" and l2 == "Vers le rang 1")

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
check("repli : page affichée", WFOHubFrame.page == "pvp" and card(1) == "Rang 8")

-- 7) Anglais
EVENT_FRAMES, WFO_DB = {}, { lang = "en", langV2 = true }
local en = LoadAddon("WowForeverOptimizer")
FireEvent("ADDON_LOADED", "WowForeverOptimizer"); FireEvent("PLAYER_LOGIN"); RunTimers()
check("anglais : plafond de la semaine", en.Tr("Plafond de la semaine : rang 8") == "Weekly cap: rank 8"
  and en.Tr("Atteint : pas de nouveau rang avant la semaine prochaine · rang maximum de la saison : 10")
    == "Reached: no new rank until next week · season's maximum rank: 10"
  and en.Tr("Points de rang encore possibles avant ce plafond · progression totale : 2 010 / 12 150 · plafond relevé de 1 950 cette semaine")
    == "Rank points still possible before this cap · total progress: 2 010 / 12 150 · cap raised by 1 950 this week"
  and en.Tr("Débloque : x · points de rang pas encore lus par le jeu") == "Unlocks: x · rank points not read by the game yet")

if fails > 0 then error(fails .. " échec(s)") end
print("OK page JcJ")
