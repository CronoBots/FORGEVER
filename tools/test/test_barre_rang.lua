-- Barre des points de rang JcJ (30/12/2026, « suivre les points de rank pvp comme une barre de réputation », « en passant la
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
local function tip(st) local t = {}; for _, l in ipairs(ns._RankBarTip(st)) do t[#t + 1] = clean(l[1]) end return table.concat(t, "\n") end

-- 1. Le réglage : allumé au départ (demandé par le joueur), et il coupe tout
check("réglage « Barre des points de rang » : il existe, allumé au départ", ns.ConfortRow("pvpRankBar") ~= nil and ns:ConfortOn("pvpRankBar"))
ns._RankBarDraw(); RunTimers()
local bar = ns._RankBar()
check("barre à l'écran", bar ~= nil and bar:IsShown())

-- 2. Les chiffres : ceux du panneau JcJ du jeu
local st = ns.PvPRankState()
check("rang, points du rang et ce qui manque", st and st.rank == 12 and st.cur == 1300 and st.max == 2650 and st.left == 1350 and not st.top, st and st.left)
check("texte de la barre : rang, titre et points", clean(bar.t:GetText()):find("^Rang 12") ~= nil and clean(bar.t:GetText()):find("1300 / 2650", 1, true) ~= nil
  and clean(bar.t:GetText()):find(ns:PvPRankTitle(12, true, true), 1, true) ~= nil, bar.t:GetText())
do
  local lo, hi, val
  rawset(bar.sb, "SetMinMaxValues", function(_, a, b) lo, hi = a, b end)
  rawset(bar.sb, "SetValue", function(_, v) val = v end)
  ns._RankBarDraw()
  check("remplissage : les points sur ceux du rang", lo == 0 and hi == 2650 and val == 1300, tostring(val) .. " / " .. tostring(hi))
end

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
  ns._RankBarDraw()
  local s3 = ns.PvPRankState()
  check("rang maximum : barre pleine, dit, aucun compte de parties", s3.top and s3.left == 0 and clean(bar.t:GetText()):find("rang maximum", 1, true) ~= nil and not tip(s3):find("victoire", 1, true), bar.t:GetText())
  INFO = keep
end

-- 6. Sa place : au-dessus des barres de suivi du jeu ; déplacée, gardée ; clic droit, remise
do
  local host = CreateFrame("Frame"); host.IsShown = function() return true end; host.GetWidth = function() return 571 end
  MainStatusTrackingBarContainer = host
  local at, w
  rawset(bar, "SetPoint", function(_, a, r, b, x, y) at = { a, r, b, x, y } end)
  rawset(bar, "SetSize", function(_, ww) w = ww end)
  ns._RankBarDraw()
  do -- (capture du 30/12/2026 : elle passait sous le décor de la barre d'action)
    local strata, level
    host.GetFrameStrata = function() return "MEDIUM" end; host.GetFrameLevel = function() return 4 end
    rawset(bar, "SetFrameStrata", function(_, v) strata = v end); rawset(bar, "SetFrameLevel", function(_, v) level = v end)
    ns._RankBarDraw()
    check("dessinée au-dessus du décor du jeu : même plan que ses barres de suivi, niveau plus haut", strata == "MEDIUM" and level == 24, tostring(strata) .. " " .. tostring(level))
  end
  check("au-dessus de la barre de suivi du jeu, à sa largeur", at and at[1] == "BOTTOM" and at[2] == host and at[3] == "TOP" and w == 571, at and at[1])
  -- (31/12/2026) le jeu ne montre aucune barre dans son emplacement : la nôtre s'y pose ; il en montre une : juste au-dessus
  host.bars = { { IsShown = function() return false end } }
  ns._RankBarDraw()
  check("emplacement du jeu vide : la barre s'y pose", at[1] == "CENTER" and at[2] == host and at[3] == "CENTER", at[1])
  host.bars = { { IsShown = function() return true end } }
  ns._RankBarDraw()
  check("le jeu y montre une barre : la nôtre juste au-dessus", at[1] == "BOTTOM" and at[2] == host and at[3] == "TOP", at[1])
  bar.GetCenter = function() return 400.4, 300.6 end
  bar:GetScript("OnDragStart")(bar); bar:GetScript("OnDragStop")(bar)
  check("déplacée à la souris : place gardée", ns.db.rankBarPos and ns.db.rankBarPos[1] == 400 and ns.db.rankBarPos[2] == 301 and at[1] == "CENTER" and at[4] == 400)
  bar:GetScript("OnClick")(bar, "RightButton")
  check("clic droit : remise à sa place", ns.db.rankBarPos == nil and at[1] == "BOTTOM" and at[2] == host)
  MainStatusTrackingBarContainer = nil
  ns._RankBarDraw()
  check("sans barre du jeu : en bas de l'écran", at[1] == "BOTTOM" and at[2] == UIParent)
  ns:ShowHub("home"); RunTimers()
  bar:GetScript("OnClick")(bar, "LeftButton"); RunTimers()
  check("clic : la page JcJ", WFOHubFrame.page == "pvp", WFOHubFrame.page)
end

-- 7. Points gagnés : la barre suit ; réglage coupé : plus de barre ; jeu muet : pas de barre
INFO.renownReputationEarned = 1400
FireEvent("UPDATE_FACTION"); RunTimers()
check("points gagnés : la barre suit", clean(bar.t:GetText()):find("1400 / 2650", 1, true) ~= nil, bar.t:GetText())
ns:SetConfort("pvpRankBar", false); RunTimers()
check("réglage coupé : la barre disparaît", not bar:IsShown())
INFO.renownReputationEarned = 1500
FireEvent("UPDATE_FACTION"); RunTimers()
check("… et ne revient pas toute seule", not bar:IsShown())
ns:SetConfort("pvpRankBar", true); RunTimers()
check("rallumé : elle revient à jour", bar:IsShown() and clean(bar.t:GetText()):find("1500 / 2650", 1, true) ~= nil, bar.t:GetText())
C_MajorFactions.GetMajorFactionProgressionInfo = function() return nil end
ns._RankBarDraw()
check("le jeu ne donne pas les points : pas de barre", not bar:IsShown() and ns.PvPRankState() == nil)

-- 8. En anglais
do
  C_MajorFactions.GetMajorFactionProgressionInfo = function() return INFO end
  local lang = ns.LANG
  ns.LANG = "en"
  ns._RankBarDraw()
  local t = tip(ns.PvPRankState())
  check("anglais : barre et infobulle traduites", clean(bar.t:GetText()):find("^Rank 12") ~= nil and t:find("During the call to arms", 1, true) ~= nil and t:find("wins", 1, true) ~= nil and not t:find("victoire", 1, true), t)
  ns.LANG = lang
end

print(fails == 0 and "BARRE DE RANG OK" or (fails .. " échec(s)"))
if fails > 0 then error(fails .. " échec(s)") end
