-- Insigne de rang JcJ au bord de la minicarte (31/12/2026 : la barre retirée, l'icône du rang en bouton rond ; 30/12/2026, « suivre les points de rank pvp comme une barre de réputation », « en passant la
-- souris dessus indiquer combien de victoires/défaites il faut sur un bg (appel aux armes ou pas) pour passer le rank
-- suivant ») : une barre à l'écran, ses chiffres sont ceux du jeu, l'infobulle compte les parties qu'il faut encore.
dofile("tools/test/wowmock.lua")
PLAYER = { class = "WARRIOR", level = 60, faction = "Horde", name = "Test" }
NOW = NOW or 0
GetTime = function() return NOW end
local INFO = { renownLevel = 12, renownReputationEarned = 1300, renownLevelThreshold = 2650, currentWeekProgressiveMaxLevel = 14 }
C_MajorFactions = C_MajorFactions or {}
C_MajorFactions.GetMajorFactionProgressionInfo = function() return INFO end
ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()

local fails = 0
local function check(label, ok, why)
  if not ok then fails = fails + 1; print("ÉCHEC  " .. label .. (why ~= nil and (" · " .. tostring(why)) or "")) end
end
local function clean(x) return (tostring(x or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
local function tip(st) local t = {}; for _, l in ipairs(ns._RankBadgeTip(st)) do t[#t + 1] = clean(l[1]) end return table.concat(t, "\n") end

-- 1. Le réglage : allumé au départ (demandé par le joueur), et il coupe tout
check("réglage « Barre des points de rang » : il existe, allumé au départ", ns.ConfortRow("pvpRankIcon") ~= nil and ns:ConfortOn("pvpRankIcon"))
ns._RankBadgeDraw(); RunTimers()
local bar = ns._RankBadge()
check("insigne à l'écran, celui du rang en cours", bar ~= nil and bar:IsShown() and bar.rank == 12 and bar.icon ~= nil)

-- 2. Les chiffres : ceux du panneau JcJ du jeu
local st = ns.PvPRankState()
check("rang, points du rang et ce qui manque", st and st.rank == 12 and st.cur == 1300 and st.max == 2650 and st.left == 1350 and not st.top, st and st.left)
check("infobulle : le rang, son titre et ses points", tip(st):find("^Rang 12") ~= nil and tip(st):find(ns:PvPRankTitle(12, true, true), 1, true) ~= nil and tip(st):find("1[^%d]*300 / 2[^%d]*650") ~= nil, tip(st))

-- 3. L'infobulle : victoires et défaites qu'il faut encore, hors appel aux armes et pendant
do
  ns.db.bgStats = nil -- (aucune partie notée : les chiffres relevés)
  local n = ns.PvPRankNeeds(1350)
  local by = {}
  for _, x in ipairs(n) do by[x.key] = x end
  check("hors appel : 14 victoires à 100 points ; défaite jamais vue, pas de chiffre inventé", by.w.games == 14 and by.w.pts == 100 and by.l.games == nil and by.l.pts == nil, by.w.games)
  check("pendant l'appel : 9 victoires à 150 points, 39 défaites à 35", by.wc.games == 9 and by.wc.pts == 150 and by.lc.games == 39 and by.lc.pts == 35, tostring(by.wc.games) .. " " .. tostring(by.lc.games))
  local t = tip(st)
  check("infobulle : ce qui manque pour le rang suivant", t:find("Encore 1350 points pour le rang 13", 1, true) ~= nil or t:find("Encore 1 350 points pour le rang 13", 1, true) ~= nil, t)
  check("infobulle : les deux cas, chacun ses victoires et ses défaites", t:find("hors appel aux armes", 1, true) ~= nil and t:find("14 victoires", 1, true) ~= nil and t:find("Pendant l'appel aux armes", 1, true) ~= nil
    and t:find("9 victoires", 1, true) ~= nil and t:find("39 défaites", 1, true) ~= nil and t:find("Défaite : points pas encore relevés", 1, true) ~= nil, t)
  check("infobulle : Alterac ne rapporte rien, dit", t:find("vallée d'Alterac", 1, true) ~= nil)
  -- Tes parties passent avant : une défaite hors appel vue à 20 points
  ns.db.bgStats = { [ns.charKey] = { maps = {}, last = {}, seen = { l = { [20] = 3 }, w = { [110] = 2 } }, seenFrom = 0 } }
  t = tip(st)
  check("tes parties notées passent avant : 13 victoires à 110, 68 défaites à 20", t:find("13 victoires", 1, true) ~= nil and t:find("68 défaites", 1, true) ~= nil and t:find("110 points chacune", 1, true) ~= nil, t)
  ns.db.bgStats = nil
  -- Une seule partie : au singulier
  local one = tip({ rank = 12, cur = 2600, max = 2650, left = 50, top = false })
  check("une seule partie : « 1 victoire », « 2 défaites »", one:find("1 victoire  ", 1, true) ~= nil and one:find("2 défaites", 1, true) ~= nil, one)
end

-- 4. Plafond de la semaine
do
  INFO.currentWeekProgressiveMaxLevel = 12
  local s2 = ns.PvPRankState()
  check("plafond de la semaine au rang en cours : plus aucun point possible", s2.room == 0, s2.room)
  check("… dit dans l'infobulle", tip(s2):find("Plafond de la semaine atteint", 1, true) ~= nil)
  INFO.currentWeekProgressiveMaxLevel = 14
  check("plafond plus haut que le rang suivant : rien n'est dit", not tip(ns.PvPRankState()):find("Plafond", 1, true))
end

-- 5. Rang maximum
do
  local keep = INFO
  INFO = { renownLevel = 14, renownReputationEarned = 0, renownLevelThreshold = 0 }
  ns._RankBadgeDraw()
  local s3 = ns.PvPRankState()
  check("rang maximum : barre pleine, dit, aucun compte de parties", s3.top and s3.left == 0 and tip(s3):find("Rang maximum atteint", 1, true) ~= nil and not tip(s3):find("victoire", 1, true), tip(s3))
  INFO = keep
end

-- 6. Sa place : un bouton rond au bord de la minicarte, comme ceux des autres addons ; un clic ouvre la page JcJ
do
  check("bouton de minicarte : le même anneau que le bouton de FORGEVER, enfant de la minicarte", _G.FORGEVERRankBadge == bar and bar:GetParent() == Minimap and bar.dbKey == "minimapRank" and bar.bg ~= nil
    and ns.minimapRankButton == bar)
  check("sa place est gardée (angle au bord de la carte)", type(ns.db.minimapRank) == "table" and ns.db.minimapRank.angle == 250, ns.db.minimapRank and ns.db.minimapRank.angle)
  local at
  rawset(bar, "SetPoint", function(_, a, r, b, x, y) at = { a, r, b, x, y } end)
  ns.db.minimapRank.angle = 0
  ns._RankBadgeDraw()
  check("posé au bord de la minicarte, à l'angle choisi", at and at[1] == "CENTER" and at[2] == Minimap and at[4] > 0 and math.abs(at[5]) < 0.01, at and at[4])
  check("glissable", bar:GetScript("OnDragStart") ~= nil and bar:GetScript("OnDragStop") ~= nil)
  local scaled
  rawset(bar, "SetScale", function(_, v) scaled = v end)
  ns:UpdateMinimapButton()
  check("il suit la taille réglée pour nos boutons de minicarte", scaled ~= nil, scaled)
  local lines, add = {}, GameTooltip.AddLine
  GameTooltip.AddLine = function(_, t) lines[#lines + 1] = clean(t) end
  bar:GetScript("OnEnter")(bar)
  GameTooltip.AddLine = add
  check("survol : l'infobulle du rang, avec le geste pour le déplacer", lines[1] and lines[1]:find("^Rang 12") ~= nil and lines[#lines]:find("glisser", 1, true) ~= nil, lines[1])
  ns:ShowHub("home"); RunTimers()
  bar:GetScript("OnClick")(bar, "LeftButton"); RunTimers()
  check("clic : la page PvP", WFOHubFrame.page == "pvp", WFOHubFrame.page)
end

-- 7. Rang gagné : l'insigne suit ; réglage coupé : plus d'insigne ; jeu muet : pas d'insigne
INFO.renownReputationEarned = 1400
FireEvent("UPDATE_FACTION"); RunTimers()
check("points gagnés : l'infobulle suit", bar.st.cur == 1400 and tip(bar.st):find("1[^%d]*400 / 2[^%d]*650") ~= nil, bar.st.cur)
ns:SetConfort("pvpRankIcon", false); RunTimers()
check("réglage coupé : l'insigne disparaît", not bar:IsShown())
INFO.renownReputationEarned = 1500
FireEvent("UPDATE_FACTION"); RunTimers()
check("… et ne revient pas tout seul", not bar:IsShown())
ns:SetConfort("pvpRankIcon", true); RunTimers()
check("rallumé : il revient à jour", bar:IsShown() and bar.st.cur == 1500, bar.st.cur)
C_MajorFactions.GetMajorFactionProgressionInfo = function() return nil end
ns._RankBadgeDraw()
check("le jeu ne donne pas les points : pas d'insigne", not bar:IsShown() and ns.PvPRankState() == nil)

-- 8. En anglais
do
  C_MajorFactions.GetMajorFactionProgressionInfo = function() return INFO end
  local lang = ns.LANG
  ns.LANG = "en"
  ns._RankBadgeDraw()
  local t = tip(ns.PvPRankState())
  check("anglais : barre et infobulle traduites", t:find("^Rank 12") ~= nil and t:find("During the call to arms", 1, true) ~= nil and t:find("wins", 1, true) ~= nil and not t:find("victoire", 1, true), t)
  ns.LANG = lang
end

print(fails == 0 and "INSIGNE DE RANG OK" or (fails .. " échec(s)"))
if fails > 0 then error(fails .. " échec(s)") end
