-- Aide pendant un champ de bataille (fin de ConfortFamilier.lua, 18/12/2026) : bases attaquées et temps avant leur prise,
-- défense, durée apprise, drapeaux et porteur annoncé, score et fin estimée ; rien quand l'option est coupée
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Test" }
WFO_DB = { optsV = 10, usageMode = "all" }
NOW = 1000
function GetTime() return NOW end
local INST = { "Bassin d'Arathi", "pvp", 0, "", 15, 0, false, 529 }
function GetInstanceInfo() return unpack(INST) end
C_Map = C_Map or {}
C_Map.GetBestMapForUnit = function() return 1461 end
local POI = { [1] = { name = "Ferme", textureIndex = 20 }, [2] = { name = "Scierie", textureIndex = 30 } }
C_AreaPoiInfo = { GetAreaPOIForMap = function() return { 1, 2 } end, GetAreaPOIInfo = function(_, id) return POI[id] end,
  GetAreaPOISecondsLeft = function() return nil end }
local SCORE = { 100, 200 }
C_UIWidgetManager = { GetTopCenterWidgetSetID = function() return 1 end, GetAllWidgetsBySetID = function() return { { widgetID = 7 } } end,
  GetDoubleStatusBarWidgetVisualizationInfo = function() return { leftBarValue = SCORE[1], rightBarValue = SCORE[2], leftBarMax = 2000, rightBarMax = 2000 } end }
local FLAGS = {}
function GetNumBattlefieldFlagPositions() return #FLAGS end
C_PvP = C_PvP or {}
C_PvP.GetBattlefieldFlagPosition = function(i) local fl = FLAGS[i]; if fl then return 0.5, 0.5, fl end end
local fails = 0
local function check(label, ok, why) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why ~= nil) and (" · " .. tostring(why)) or "")); if not ok then fails = fails + 1 end end
local ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
local H = ns._BGHelper
local function text()
  local w = WFOLieux_champ
  if not (w and w:IsShown()) then return "" end
  local t = {}
  for _, r in ipairs(rawget(w, "rows") or {}) do if r.l:IsShown() then t[#t + 1] = (r.l:GetText() or "") .. " | " .. (r.r:GetText() or "") end end
  return table.concat(t, "\n")
end
H.draw()
check("option coupée : pas de fenêtre", text() == "")
ns:SetConfort("bgHelper", true)
-- Aperçu sous le score du jeu (19/12/2026) : fin estimée, bases, drapeaux et gains en texte, le reste dans la fenêtre
local function ovText()
  local o = ns._BGOverlay()
  if not (o and o:IsShown()) then return "" end
  local t = {}
  for _, b in ipairs(o.cells) do if b:IsShown() then t[#t + 1] = (b.t:GetText() or "") .. " " .. (b.c:GetText() or "") end end
  for _, l in ipairs(o.lines) do if l:IsShown() then t[#t + 1] = (l:GetText() or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "") end end
  return table.concat(t, "\n")
end
UIWidgetTopCenterContainerFrame = CreateFrame("Frame")
POI[1] = { name = "Ferme", textureIndex = 25 }; H.draw(); NOW = NOW + 5; POI[1] = { name = "Ferme", textureIndex = 27 }; H.draw()
check("aperçu : base attaquée en une ligne courte", ovText():find("^Ferme %d") ~= nil, ovText())
check("aperçu : la fenêtre ne la répète pas", text():find("Ferme attaquée", 1, true) == nil, text())
check("aperçu : montré, compte comme l'aide ouverte (pas de deuxième fenêtre)", ns._BGOverlay():IsShown() and ns.BGHelperShown())
ns:SetConfort("bgHelperOverlay", false); H.draw()
check("aperçu coupé : tout dans la fenêtre", ovText() == "" and text():find("Ferme attaquée", 1, true) ~= nil, text())
UIWidgetTopCenterContainerFrame = nil
INST = { "Orgrimmar", "none", 0, "", 0, 0, false, 1 }; H.draw(); INST = { "Bassin d'Arathi", "pvp", 0, "", 15, 0, false, 529 }
POI[1] = { name = "Ferme", textureIndex = 20 }; NOW = NOW + 5
H.draw()
check("partie : score affiché", text():find("Alliance 100/2000", 1, true) ~= nil, text())
-- La ferme est attaquée
NOW = NOW + 5; POI[1] = { name = "Ferme", textureIndex = 22 }; H.draw()
check("ferme attaquée : temps avant la prise", text():find("Ferme attaquée · Alliance | 1:00", 1, true) ~= nil, text())
-- Temps sous le point, sur la carte du monde ouverte (19/12/2026)
local canvas = CreateFrame("Frame"); canvas.GetWidth = function() return 1000 end; canvas.GetHeight = function() return 660 end
WorldMapFrame = CreateFrame("Frame"); WorldMapFrame.ScrollContainer = { Child = canvas }; WorldMapFrame.GetMapID = function() return 1461 end
WorldMapFrame:Show()
POI[1].position = { x = 0.4, y = 0.5 }; NOW = NOW + 0.5; H.draw()
local m = ns._BGMapTimers().WorldMapFrame
local lab = m and m.labels[1]
check("carte : le temps sous la ferme", lab and lab:IsShown() and (lab:GetText() or ""):find("^[01]:[05]") ~= nil, lab and lab:GetText())
WorldMapFrame.GetMapID = function() return 1 end; H.draw()
check("autre carte : rien", not lab:IsShown())
WorldMapFrame.GetMapID = function() return 1461 end
ns:SetConfort("bgHelperMap", false); H.draw()
check("option coupée : rien sur la carte", not lab:IsShown())
ns:SetConfort("bgHelperMap", true)
-- (30/12/2026, capture d'Alterac) temps écartés sur la carte : jamais l'un sur l'autre, ni sur le point d'une autre base
do
  local W, HH, TW, TH, R = 1000, 660, 37, 17, 11
  local pts = { { x = 0.40, y = 0.20 }, { x = 0.41, y = 0.21 }, { x = 0.40, y = 0.22 }, { x = 0.47, y = 0.21 }, { x = 0.46, y = 0.90 }, { x = 0.46, y = 0.905 }, { x = 0.80, y = 0.50 } }
  local sp = ns.BGMapSpots(pts, W, HH, TW, TH, R)
  local clash
  for i = 1, #sp do
    for j = i + 1, #sp do
      if math.abs(sp[i][1] - sp[j][1]) < TW and math.abs(sp[i][2] - sp[j][2]) < TH then clash = i .. "-" .. j end
    end
    for j = 1, #pts do
      if j ~= i and math.abs(sp[i][1] - pts[j].x * W) < (TW + 2 * R) / 2 and math.abs(sp[i][2] - pts[j].y * HH) < (TH + 2 * R) / 2 then clash = i .. " sur le point " .. j end
    end
  end
  check("carte : sept temps serrés, aucun sur un autre ni sur un point voisin", #sp == #pts and not clash, clash)
  check("… une base seule garde son temps juste dessous", sp[7][1] == 800 and sp[7][2] == 330 + R + TH / 2, sp[7][2])
  local again = ns.BGMapSpots(pts, W, HH, TW, TH, R)
  local same = true
  for i = 1, #sp do same = same and sp[i][1] == again[i][1] and sp[i][2] == again[i][2] end
  check("… mêmes places à chaque dessin", same)
  check("… aucune base : rien", #ns.BGMapSpots({}, W, HH, TW, TH, R) == 0)
end
-- Cases de capture en haut de l'écran : plusieurs lignes, jamais plus de quatre de front
-- (30/12/2026, « mettre Alliance à gauche et Horde à droite ») chaque camp de son côté du milieu, sans camp : dessous
do
  local sp, lines = ns.BGChipSpots({ "Horde", false, false, "Alliance", "Horde", "Horde", "Alliance" }, 100, 4, 12)
  check("Alliance à gauche du milieu, Horde à droite", sp[4][1] == -106 and sp[7][1] == -218 and sp[1][1] == 6 and sp[5][1] == 118, sp[4][1] .. " " .. sp[7][1] .. " " .. sp[1][1] .. " " .. sp[5][1])
  check("deux par camp et par ligne, la troisième dessous", sp[1][2] == 0 and sp[5][2] == 0 and sp[6][2] == 1 and sp[6][1] == 6 and sp[4][2] == 0 and sp[7][2] == 0)
  check("sans camp connu : dessous, centrées", sp[2][2] == 2 and sp[3][2] == 2 and sp[2][1] == -106 and sp[3][1] == 6 and lines == 3, sp[2][1] .. " " .. sp[3][1] .. " " .. lines)
  local one, l1 = ns.BGChipSpots({ "Alliance", "Horde" }, 300, 2, 12)
  check("cases larges : une par camp et par ligne", one[1][1] == -306 and one[2][1] == 6 and l1 == 1)
  local none, l0 = ns.BGChipSpots({ false, false, false, false, false }, 100, 4, 12)
  check("aucun camp connu : lignes centrées comme avant", none[1][1] == -218 and none[4][1] == 118 and none[5][1] == -50 and none[5][2] == 1 and l0 == 2, none[1][1] .. " " .. none[5][1])
  local seen = {}
  for i, x in ipairs(sp) do for j = i + 1, #sp do if sp[j][2] == x[2] and math.abs(sp[j][1] - x[1]) < 100 then seen[#seen + 1] = i .. "/" .. j end end end
  check("jamais deux cases l'une sur l'autre", #seen == 0, table.concat(seen, " "))
end
-- (30/12/2026, « pas besoin du nom complet ») le dessin dit le genre de base : reste le nom du lieu
do
  local S = ns.BGShortName
  check("nom court : fortin, tour, cimetière, mine", S("Fortin de Gîtepierre") == "Gîtepierre" and S("Tour de la Halte") == "Halte" and S("Cimetière Foudrepique") == "Foudrepique" and S("Mine de Froide-dent") == "Froide-dent", S("Tour de la Halte"))
  check("nom court : « de l' », côté gardé", S("Fortin de l'Aile de glace") == "Aile de glace" and S("Tour Loup-de-Givre occidentale") == "Loup-de-Givre occidentale" and S("Fortin nord de Dun Baldar") == "Nord de Dun Baldar", S("Fortin de l'Aile de glace"))
  check("nom court : l'apostrophe du jeu (’) aussi", S("Fortin de l’Aile de glace") == "Aile de glace" and S("Mine d’Irondeep") == "Irondeep" and S("Cimetière de l’Étoile") == "Étoile", S("Mine d’Irondeep"))
  check("nom court en anglais", S("Stonehearth Bunker") == "Stonehearth" and S("Snowfall Graveyard") == "Snowfall" and S("West Frostwolf Tower") == "West Frostwolf")
  check("nom sans genre connu, ou trop court : gardé", S("Forge") == "Forge" and S("Écurie") == "Écurie" and S("Tour A") == "Tour A" and S(nil) == nil)
end
-- (30/12/2026, « dans l'ordre du champ de bataille ») du nord au sud ; sans place connue : après, la plus proche de tomber d'abord
do
  local _, b = ns._BGOverlayRows({ { k = "base", short = "Sud", y = 0.8, ends = 10 }, { k = "base", short = "Sans place B", ends = 50 }, { k = "base", short = "Nord", y = 0.1, ends = 200 },
    { k = "base", short = "Sans place A", ends = 20 }, { k = "base", short = "Milieu", y = 0.5, ends = 90 } })
  local t = {}
  for _, x in ipairs(b) do t[#t + 1] = x.short end
  check("bases du nord au sud, celles sans place après", table.concat(t, ",") == "Nord,Milieu,Sud,Sans place A,Sans place B", table.concat(t, ","))
end
check("cases : quatre étroites par ligne, deux larges, une au moins", ns.BGChipsPerRow(110) == 4 and ns.BGChipsPerRow(180) == 4 and ns.BGChipsPerRow(300) == 2 and ns.BGChipsPerRow(245) == 3 and ns.BGChipsPerRow(900) == 1 and ns.BGChipsPerRow(nil) == 4)
NOW = NOW + 20; H.draw()
check("le temps descend", text():find("0:40", 1, true) ~= nil, text())
-- Défendue : revenue à l'état d'avant
NOW = NOW + 5; POI[1] = { name = "Ferme", textureIndex = 20 }; H.draw()
check("défendue : plus de temps", text():find("Ferme", 1, true) == nil, text())
-- Attaquée puis prise au bout d'une minute (durée retenue)
NOW = NOW + 5; POI[2] = { name = "Scierie", textureIndex = 34 }; H.draw()
NOW = NOW + 61; POI[2] = { name = "Scierie", textureIndex = 35 }; H.draw()
check("prise : plus de temps", text():find("Scierie", 1, true) == nil, text())
check("durée réelle retenue", ns.db.bgLearn[529].n == 1 and math.abs(ns.db.bgLearn[529].sum - 61) < 0.01, ns.db.bgLearn[529].sum)
-- Le jeu donne le temps lui-même : il prime
C_AreaPoiInfo.GetAreaPOISecondsLeft = function(id) return id == 1 and 42 or nil end
NOW = NOW + 2; POI[1] = { name = "Ferme", textureIndex = 22 }; H.draw()
check("temps donné par le jeu, sans ~", text():find("Ferme attaquée · Alliance | 0:42", 1, true) ~= nil, text())
C_AreaPoiInfo.GetAreaPOISecondsLeft = function() return nil end
-- Score : fin estimée au rythme vu
for _ = 1, 4 do NOW = NOW + 10; SCORE[1] = SCORE[1] + 10; SCORE[2] = SCORE[2] + 50; H.draw() end
check("fin estimée : la Horde ; loin de la fin, rien d'affiché", select(2, H.eta()) == "Horde" and text():find("gagne", 1, true) == nil, text())
check("score en une ligne, sans « Il manque » (déjà dit par le score)", text():find("Il manque", 1, true) == nil and text():find("Alliance 140/2000  ·  Horde 400/2000", 1, true) ~= nil, text())
-- Aperçu allumé : le score du jeu n'est pas répété dans la fenêtre, la fin estimée passe dans l'aperçu
ns:SetConfort("bgHelperOverlay", true); H.draw()
check("aperçu : score pas répété, fin pas encore sûre donc pas montrée", ovText():find("Fin", 1, true) == nil and text():find("Alliance 140/2000", 1, true) == nil, ovText())
ns:SetConfort("bgHelperOverlay", false)
-- Une base prise : le rythme repart de là (l'Alliance accélère, elle passe devant)
NOW = NOW + 3; POI[2] = { name = "Scierie", textureIndex = 32 }; H.draw()
NOW = NOW + 60; POI[2] = { name = "Scierie", textureIndex = 33 }; H.draw()
for _ = 1, 3 do NOW = NOW + 5; SCORE[1] = SCORE[1] + 200; SCORE[2] = SCORE[2] + 5; H.draw() end
check("rythme depuis la dernière base prise : l'Alliance gagne", select(2, H.eta()) == "Alliance", text())
-- Équipes : tableau des scores, rangs lus dans les titres
local SC = {
  { name = "Drakotan", faction = 0, classToken = "HUNTER", roleAssigned = 0, healingDone = 0, damageDone = 9000 },
  { name = "Kitty", faction = 0, classToken = "PRIEST", talentSpec = "Sacré", healingDone = 8000, damageDone = 500 },
  { name = "Bob-Serveur", faction = 1, classToken = "PALADIN", roleAssigned = 0, healingDone = 9000, damageDone = 1000 },
  { name = "Max", faction = 1, classToken = "WARRIOR", healingDone = 0, damageDone = 12000 },
}
function GetNumBattlefieldScores() return #SC end
C_PvP.GetScoreInfo = function(i) return SC[i] end
local ASKED = 0
function RequestBattlefieldScoreData() ASKED = ASKED + 1 end
local PV = { raid1 = { "Drakotan", "Centurion Drakotan" }, raid2 = { "Kitty", "Kitty" }, target = { "Bob", "Chevalier Bob" } }
function UnitExists(u) return PV[u] ~= nil end
function UnitIsPlayer(u) return PV[u] ~= nil end
function UnitName(u) return PV[u] and PV[u][1] end
function UnitPVPName(u) return PV[u] and PV[u][2] end
LOCALIZED_CLASS_NAMES_MALE = { HUNTER = "Chasseur", PRIEST = "Prêtre", PALADIN = "Paladin", WARRIOR = "Guerrier" }
ns:SetConfort("bgHelperScore", false); ns:SetConfort("bgHelperBases", false)
NOW = NOW + 11; H.draw()
check("tableau des scores demandé au jeu", ASKED >= 1)
check("Horde : 2 joueurs, 1 soigneur (spécialisation), rang 4.5", text():find("Horde : 2/15 joueurs  ·  1 soigneur | rang 4.5", 1, true) ~= nil, text())
check("Alliance : soigneur deviné aux soins (~), rang 6", text():find("Alliance : 2/15 joueurs  ·  ~1 soigneur | rang 6.0", 1, true) ~= nil, text())
-- Rang donné par le tableau des scores (colonne des insignes) : il prime, pour les deux camps
SC[3].honorLevel, SC[4].honorLevel = 10, 2
NOW = NOW + 1; H.draw()
check("rang du tableau des scores : Alliance 6,0 avec 10 et 2", text():find("Alliance : 2/15 joueurs  ·  ~1 soigneur | rang 6.0", 1, true) ~= nil, text())
SC[4].honorLevel = 8; NOW = NOW + 1; H.draw()
check("rang du tableau des scores : Alliance 9,0", text():find("| rang 9.0", 1, true) ~= nil, text())
check("classes de chaque camp", text():find("ClassIcon_Hunter:.-|t 1") ~= nil and text():find("ClassIcon_Warrior:.-|t 1") ~= nil and not text():find("Chasseur", 1, true), text())
-- Onglet du tableau des scores (22/12/2026, « sélectionner Horde cache les infos du haut ») : le jeu ne rend plus qu'un camp
do
  local all, count, get, un = SC, GetNumBattlefieldScores, C_PvP.GetScoreInfo, UnitName
  UnitName = function(u) if u == "player" then return "Drakotan" end return un(u) end
  NOW = NOW + 3; H.draw()
  check("ta ligne, tous les joueurs affichés", text():find("Toi : ", 1, true) ~= nil, text())
  for _, fac in ipairs({ 0, 1 }) do
    local only = {}
    for _, s in ipairs(all) do if s.faction == fac then only[#only + 1] = s end end
    GetNumBattlefieldScores = function() return #only end; C_PvP.GetScoreInfo = function(i) return only[i] end
    for _ = 1, 2 do NOW = NOW + 3; H.draw() end
    check("onglet " .. (fac == 0 and "Horde" or "Alliance") .. " : les deux camps restent affichés",
      text():find("Horde : 2/15", 1, true) ~= nil and text():find("Alliance : 2/15", 1, true) ~= nil and text():find("| rang 9.0", 1, true) ~= nil, text())
    check("ta ligne reste aussi", text():find("Toi : ", 1, true) ~= nil, text())
  end
  GetNumBattlefieldScores, C_PvP.GetScoreInfo, UnitName = count, get, un
  NOW = NOW + 3; H.draw()
end
-- Chiffres tenus secrets par le jeu en partie (19/12/2026 : « 0 soigneur », « 0 coups fatals · 0 morts ») : pas montrés
local keep = {}
for i, s in ipairs(SC) do keep[i] = { s.talentSpec, s.healingDone, s.damageDone, s.roleAssigned }; s.talentSpec, s.healingDone, s.damageDone, s.roleAssigned = nil, nil, nil, nil end
NOW = NOW + 1; NOW = NOW + 2; H.draw()
check("chiffres secrets : ni soigneurs ni totaux à zéro", text():find("soigneur", 1, true) == nil and text():find("coups fatals · ", 1, true) == nil and text():find("Horde : 2/15 joueurs | rang", 1, true) ~= nil, text())
for i, s in ipairs(SC) do s.talentSpec, s.healingDone, s.damageDone, s.roleAssigned = keep[i][1], keep[i][2], keep[i][3], keep[i][4] end
-- Totaux, objectifs, joueurs à surveiller, ta partie
SC[1].killingBlows, SC[1].deaths, SC[1].stats = 7, 2, { { name = "Bases prises", pvpStatValue = 3, orderIndex = 1 } }
SC[2].killingBlows, SC[2].deaths, SC[2].stats = 1, 4, { { name = "Bases prises", pvpStatValue = 1, orderIndex = 1 } }
SC[3].killingBlows, SC[4].killingBlows, SC[4].honorableKills, SC[4].honorGained = 2, 9, 14, 180
function UnitName(u) if u == "player" then return "Max" end return PV[u] and PV[u][1] end
function UnitFactionGroup() return "Alliance" end
NOW = NOW + 1; NOW = NOW + 2; H.draw()
check("totaux du camp et objectifs", text():find("8 coups fatals · 6 morts · dégâts 9,5 k · soins 8 k  ·  Bases prises 4", 1, true) ~= nil, text())
check("soigneur adverse : le prêtre", text():find("Soigneur adverse : Kitty (Prêtre) | 8 k", 1, true) ~= nil, text())
check("adversaire le plus dangereux", text():find("Plus dangereux : Drakotan (Chasseur) | 7 coups fatals", 1, true) ~= nil, text())
check("ta partie : coups fatals, victoires, morts, honneur", text():find("Toi : 9 coups fatals · 14 victoires honorables · 0 mort | +180", 1, true) ~= nil, text())
check("ta place dans ton camp", text():find("dégâts 12 k (1er)  dans ton camp", 1, true) ~= nil, text())
ns:SetConfort("bgHelperThreat", false); ns:SetConfort("bgHelperMe", false)
ns:SetConfort("bgHelperTeams", false); ns:SetConfort("bgHelperScore", true); ns:SetConfort("bgHelperBases", true)
-- Drapeaux (Goulet des Chanteguerres)
INST = { "Goulet des Chanteguerres", "pvp", 0, "", 10, 0, false, 489 }
C_AreaPoiInfo.GetAreaPOIForMap = function() return {} end
C_UIWidgetManager.GetDoubleStatusBarWidgetVisualizationInfo = function() return nil end
FLAGS = { "Interface\\WorldStateFrame\\HordeFlag" }
NOW = NOW + 3; H.draw()
check("drapeau de la Horde hors de sa base", text():find("Drapeau de la Horde : hors de sa base", 1, true) ~= nil, text())
H.announce("Le drapeau de la Horde a été ramassé par Kitty !")
NOW = NOW + 15; H.draw()
check("porteur annoncé", text():find("porté par Kitty | 0:15", 1, true) ~= nil, text())
FLAGS = {}; NOW = NOW + 1; H.draw()
check("drapeau revenu : plus de ligne", text() == "", text())
-- Sous-option coupée
FLAGS = { "AllianceFlag" }; ns:SetConfort("bgHelperFlags", false); NOW = NOW + 1; H.draw()
check("drapeaux coupés : rien", text() == "", text())
-- Bases lues dans les annonces du champ de bataille (19/12/2026 : rien vu alors que le chat l'annonçait), même quand
-- le dessin du point ne change pas comme prévu (durée apprise faussée, arrivé en cours de partie)
ns:SetConfort("bgHelperOverlay", false)
INST = { "Orgrimmar", "none", 0, "", 0, 0, false, 1 }; H.draw(); INST = { "Bassin d'Arathi", "pvp", 0, "", 15, 0, false, 529 }
C_AreaPoiInfo.GetAreaPOIForMap = function() return { 1, 2 } end
POI[1] = { name = "Ferme", textureIndex = 20 }; POI[2] = { name = "Écurie", textureIndex = 30 }; NOW = NOW + 5; H.draw()
local L = ns.db.bgLearn[529]
L.owned["#32"] = true -- (état faussé par une ancienne partie)
H.announce("Nyrxa Valdrel a pris l'écurie ! Si personne n'intervient, l'Alliance s'en emparera dans 1 minute !")
POI[2] = { name = "Écurie", textureIndex = 32 }; H.draw()
check("annonce : écurie attaquée, 1 minute, par l'Alliance", text():find("Écurie attaquée · Alliance | 1:00", 1, true) ~= nil, text())
local ks = {}; for k in pairs(L.owned) do ks[#ks+1] = "o" .. k end; for k in pairs(L.contested) do ks[#ks+1] = "c" .. k end
check("annonce : l'état faussé est oublié", not L.owned["#32"] and L.contested["#32"], table.concat(ks, " "))
NOW = NOW + 20; H.draw()
check("le temps descend", text():find("Écurie attaquée · Alliance | 0:40", 1, true) ~= nil, text())
H.announce("Muhphisto Hatehoof a défendu l'écurie !")
H.draw()
check("défendue : plus de temps", text():find("Écurie", 1, true) == nil, text())
POI[1] = { name = "Farm", textureIndex = 20 }; H.draw()
H.announce("Muhphisto Hatehoof has assaulted the Farm! If left unchallenged, the Horde will claim it in 1 minute!")
H.draw()
check("annonce en anglais aussi", text():find("Farm attaquée · Horde | 1:00", 1, true) ~= nil, text())
H.announce("The Horde has taken the Farm!")
H.draw()
check("prise (anglais) : plus de temps", text():find("Farm attaquée", 1, true) == nil, text())
POI[1] = { name = "Ferme", textureIndex = 20 }; H.draw()
H.announce("Kitty a pris la ferme ! Si personne n'intervient, la Horde s'en emparera dans 1 minute !")
H.announce("La Horde a pris la ferme !")
H.draw()
check("prise : plus de temps", text():find("Ferme attaquée", 1, true) == nil, text())
H.announce("Kitty a pris la mine ! Si personne n'intervient, la Horde s'en emparera dans 1 minute !")
H.draw()
check("base pas encore vue sur la carte : nom pris dans l'annonce", text():find("Mine attaquée · Horde | 1:00", 1, true) ~= nil, text())
-- Article et apostrophe typographique : la base de la carte est retrouvée (19/12/2026 : « L'écurie » sans temps sur la carte)
H.announce("Kitty a pris L’écurie ! Si personne n’intervient, la Horde s’en emparera dans 1 minute !")
H.draw()
local nEc = 0
for id, n in pairs(H.game().nodes) do if n.name and n.name:find("curie") then nEc = nEc + 1 end end
check("une seule écurie, celle de la carte, prise par la Horde", nEc == 1 and text():find("Écurie attaquée · Horde | 1:00", 1, true) ~= nil, text())
-- Couleur du temps : celle du camp qui capture, jusqu'à la dernière seconde (21/12/2026) ; le camp vient de la phrase, sinon
-- de l'annonce elle-même (Alliance ou Horde), sinon du dessin de la base
local function near(c, r, g, b) return type(c) == "table" and math.abs(c[1] - r) < 0.02 and math.abs(c[2] - g) < 0.02 and math.abs(c[3] - b) < 0.02 end
local function rowOf(name) for _, r in ipairs(WFOLieux_champ.rows) do if r.l:IsShown() and (r.l:GetText() or ""):find(name, 1, true) then return r end end end
local col; local r0 = rowOf("Écurie").r; local sc = r0.SetTextColor
r0.SetTextColor = function(self, ...) col = { ... }; return sc(self, ...) end
H.draw(); check("Horde : temps en rouge", near(col, 1, 0.3, 0.3), col and table.concat(col, ","))
H.announce("Bob a attaqué l'écurie ! Prise dans 1 minute !", "Alliance"); H.draw()
check("camp donné par l'annonce : temps en bleu", near(col, 0.35, 0.6, 1), col and table.concat(col, ","))
NOW = NOW + 53
for _, n in pairs(H.game().nodes) do if n.name ~= "Écurie" then n.ends = false end end
H.draw(); check("sept secondes avant la prise : toujours bleu", near(col, 0.35, 0.6, 1) and text():find("0:07", 1, true) ~= nil, text())
for _, n in pairs(H.game().nodes) do n.ends = false end
NOW = NOW + 10; POI[1] = { name = "Forge", textureIndex = 28 }; H.draw(); ns.db.bgLearn[529].owned["#29"] = nil
NOW = NOW + 10; POI[1] = { name = "Forge", textureIndex = 29 }; H.draw()
check("sans annonce : le dessin de la base donne le camp", text():find("Forge attaquée · Horde", 1, true) ~= nil, text())
-- Alliés sur place, appel en un clic, bases qu'il faut (21/12/2026)
do
  ns:SetConfort("bgHelperOverlay", true)
  for id in pairs(H.game().nodes) do H.game().nodes[id] = nil end
  C_AreaPoiInfo.GetAreaPOIForMap = function() return { 1, 2, 3, 4, 5 } end
  for i, x in ipairs({ { "Écurie", 18, 0.38, 0.28 }, { "Mine", 23, 0.6, 0.28 }, { "Forge", 30, 0.48, 0.45 }, { "Scierie", 35, 0.38, 0.6 }, { "Ferme", 40, 0.58, 0.6 } }) do
    POI[i] = { name = x[1], textureIndex = x[2], position = { x = x[3], y = x[4] } }
  end
  C_Map.GetMapWorldSize = function() return 1756, 1171 end
  local AT = { raid1 = { 0.6, 0.29 }, raid2 = { 0.61, 0.28 }, raid3 = { 0.38, 0.6 } }
  local E, D, R, P = UnitExists, UnitIsDeadOrGhost, IsInRaid, C_Map.GetPlayerMapPosition
  UnitExists = function(u) return AT[u] ~= nil end
  UnitIsDeadOrGhost = function(u) return AT[u] and AT[u].dead or false end
  IsInRaid = function() return true end
  C_Map.GetPlayerMapPosition = function(_, u) local p = AT[u]; return p and p[1] and { x = p[1], y = p[2] } or nil end
  C_UIWidgetManager.GetDoubleStatusBarWidgetVisualizationInfo = function() return { leftBarValue = SCORE[1], rightBarValue = SCORE[2], leftBarMax = 2000, rightBarMax = 2000 } end
  SCORE[1], SCORE[2] = 500, 500; ns.db.bgLearn[529].rate = nil
  UnitFactionGroup = function() return "Horde" end
  NOW = NOW + 5; H.draw()
  local o = ns._BGOverlay()
  local function lines() local t = {} for _, l in ipairs(o.lines) do if l:IsShown() then t[#t + 1] = l:GetText() or "" end end return table.concat(t, "\n") end
  check("trois bases tenues ; ni compte de bases ni fin affichés", H.held().Horde == 3 and not lines():find("base", 1, true) and not lines():find("Fin", 1, true), lines())
  SCORE[1], SCORE[2] = 500, 1500; NOW = NOW + 1; H.draw()
  -- Fin estimée d'après les bases (21/12/2026) : quatre bases, puis la cinquième annoncée prise avant que son dessin change
  do
    local keep = {}
    for i = 1, 5 do keep[i] = POI[i] end
    for i, k in ipairs({ 20, 25, 30, 35, 39 }) do POI[i] = { name = keep[i].name, textureIndex = k, position = keep[i].position } end
    SCORE[1], SCORE[2] = 180, 690; NOW = NOW + 1; H.draw()
    for _, n in pairs(H.game().nodes) do n.ends = false end
    NOW = NOW + 1; H.draw()
    check("quatre bases : 1 310 points en 6:33", H.eta() == "6:33" and not lines():find("Fin", 1, true), H.eta())
    H.announce("Bob a pris la ferme ! Si personne n'intervient, la Horde s'en emparera dans 1 minute !")
    H.draw()
    check("cinquième base dans une minute : comptée à son heure (1:37)", (H.eta() or ""):find("^1:3[67]") ~= nil and not lines():find("Fin", 1, true), H.eta())
    H.announce("La Horde a pris la ferme !"); H.draw()
    check("cinquième base prise : fin en 44 s, sans attendre", lines():find("Fin 0:4[34]") ~= nil and H.held().Horde == 5, lines())
    for i = 1, 5 do POI[i] = keep[i] end
    for id in pairs(H.game().nodes) do H.game().nodes[id] = nil end
    SCORE[1], SCORE[2] = 500, 1500; NOW = NOW + 20; H.draw()
  end
  H.announce("Bob a pris la mine ! Si personne n'intervient, la Horde s'en emparera dans 1 minute !")
  H.announce("Bob a pris la ferme ! Si personne n'intervient, l'Alliance s'en emparera dans 1 minute !")
  NOW = NOW + 2; H.draw()
  local cell = {}
  for _, b in ipairs(o.cells) do if b:IsShown() then cell[b.x.short] = b end end
  check("mine : deux alliés ; ferme : aucun", cell.Mine and cell.Mine.s:GetText() == "2 alliés" and cell.Ferme.s:GetText():find("^0 allié") ~= nil, cell.Mine and cell.Mine.s:GetText())
  AT.raid2.dead = true; NOW = NOW + 2; H.draw(); check("un mort ne compte pas", cell.Mine.s:GetText() == "1 allié", cell.Mine.s:GetText())
  for _, a in pairs(AT) do a[1] = nil end; NOW = NOW + 2; H.draw()
  check("places pas données par le jeu : aucun nombre inventé", (cell.Mine.s:GetText() or "") == "", cell.Mine.s:GetText())
  UnitExists, UnitIsDeadOrGhost, IsInRaid, C_Map.GetPlayerMapPosition = E, D, R, P
  ns:SetConfort("bgHelperAllies", false); ns:SetConfort("bgHelperOverlay", false)
end
-- Aperçu : sous la ligne des bases tenues qui déborde du cadre du score (19/12/2026 : « ça se superpose »)
ns:SetConfort("bgHelperOverlay", true)
UIWidgetTopCenterContainerFrame = CreateFrame("Frame")
local top = UIWidgetTopCenterContainerFrame
top.GetBottom = function() return 700 end; top.GetEffectiveScale = function() return 1 end
local row = CreateFrame("Frame", nil, top); row.GetBottom = function() return 676 end; row.GetEffectiveScale = function() return 1 end; row:Show()
top.GetChildren = function() return row end; top.GetRegions = function() return end
row.GetChildren = function() return end; row.GetRegions = function() return end
H.draw()
local o = ns._BGOverlay()
local rel, oy
local sp = o.SetPoint
o.SetPoint = function(self, a, r, b, x, y) rel, oy = r, y; return sp(self, a, r, b, x, y) end
H.draw()
check("aperçu sous ce qui déborde du score", rel == top and oy == -28, tostring(oy))
UIWidgetTopCenterContainerFrame = nil
-- Hors du champ de bataille
INST = { "Orgrimmar", "none", 0, "", 0, 0, false, 1 }; H.draw()
check("hors du champ de bataille : fenêtre cachée", text() == "")
-- Nom complet sur Forever (« Prénom Nom ») : ta ligne du tableau des scores reconnue (audit du 19/12/2026)
-- Une base change de numéro avec son état (21/12/2026, « Tu tiens 4 bases » avec deux) : comptée une fois
do
  INST = { "Bassin d'Arathi", "pvp", 0, "", 15, 0, false, 529 }
  for _, k in ipairs({ "bgHelperOverlay", "bgHelperBases", "bgHelperScore" }) do ns:SetConfort(k, true) end
  UnitFactionGroup = function() return "Horde" end
  C_UIWidgetManager.GetDoubleStatusBarWidgetVisualizationInfo = function() return { leftBarValue = 40, rightBarValue = 50, leftBarMax = 2000, rightBarMax = 2000 } end
  local IDS, P = {}, { { "Écuries", 0.38, 0.28 }, { "Mine", 0.6, 0.28 }, { "Forge", 0.48, 0.45 }, { "Scierie", 0.38, 0.6 }, { "Ferme", 0.58, 0.6 } }
  C_AreaPoiInfo.GetAreaPOIForMap = function() return IDS end
  local function state(st)
    IDS = {}
    for i, k in ipairs(st) do local id = 1000 + i * 10 + k; IDS[i] = id; POI[id] = { name = P[i][1], textureIndex = 11 + i * 5 + k, position = { x = P[i][2], y = P[i][3] } } end
    NOW = NOW + 20; H.draw()
    if not H.game() then error("pas de partie") end
  end
  local function count() local n, t = { Alliance = 0, Horde = 0 }, 0; for _, x in pairs(H.game().nodes) do t = t + 1; if x.owner then n[x.owner] = n[x.owner] + 1 end end return n, t end
  C_AreaPoiInfo.GetAreaPOIInfo = function(_, id) return POI[id] end
  state({ 4, 4, 0, 0, 0 }); state({ 4, 3, 4, 2, 1 }); state({ 1, 4, 3, 2, 2 }); state({ 2, 4, 4, 2, 1 })
  local n, t = count()
  check("bases qui changent de numéro : cinq fiches, deux tenues par camp", t == 5 and n.Horde == 2 and n.Alliance == 2, t .. " " .. n.Horde .. " " .. n.Alliance)
end
-- « Mine d'or » sur la carte, « la mine » dans l'annonce (22/12/2026, comptée deux fois) : une seule case, au temps de l'annonce
do
  local ids, P = {}, { "Écuries", "Mine d'or", "Forge", "Scierie", "Ferme" }
  C_AreaPoiInfo.GetAreaPOIForMap = function() return ids end
  local function map(k) ids = {}; for i, n in ipairs(P) do local id = 2000 + i; ids[i] = id; POI[id] = { name = n, textureIndex = 11 + i * 5 + (i == 2 and k or 0), position = { x = 0.1 * i, y = 0.3 } } end end
  for id in pairs(H.game().nodes) do H.game().nodes[id] = nil end
  map(0); NOW = NOW + 20; H.draw()
  H.announce("Bob a pris la mine ! Si personne n'intervient, l'Alliance s'en emparera dans 1 minute !"); map(1); NOW = NOW + 1; H.draw()
  local t = ovText()
  -- Icônes du jeu (infobulles) : le temps se pose dessous, la case disparaît ; cadre lu sur la barre du jeu
  do
    local ic = CreateFrame("Frame"); ic.tooltip = "Mine d'or - contestée"; ic:Show()
    local bar = function() local b = CreateFrame("Frame"); for _, k in ipairs({ "BG", "BorderLeft", "BorderRight", "BorderCenter" }) do b[k] = { GetAtlas = function() return "kit-" .. k end } end; b.GetWidth = function() return 120 end; b.GetBottom = function() return 705 end; b.GetEffectiveScale = function() return 1 end; return b end
    UIWidgetTopCenterContainerFrame = CreateFrame("Frame"); local top = UIWidgetTopCenterContainerFrame
    top.GetBottom = function() return 700 end; top.GetEffectiveScale = function() return 1 end; top.GetChildren = function() end; top.GetRegions = function() end
    top.widgetFrames = { [1] = { LeftBar = bar(), RightBar = bar() }, [2] = { iconPool = { EnumerateActive = function() return pairs({ [ic] = true }) end } } }
    local o = ns._BGOverlay()
    H.draw()
    check("temps sous l'icône du jeu, sans case en double", o.times[1] and o.times[1]:IsShown() and o.times[1].t:GetText() == "59" and not o.cells[1]:IsShown(), o.times[1] and o.times[1].t:GetText())
    -- (icône à 690, cadre du jeu à 700 : la ligne se pose sous l'icône, sans le vide des cadres vides du jeu, 22/12/2026)
    ic.GetBottom = function() return 690 end; ic.GetEffectiveScale = function() return 1 end
    local low = CreateFrame("Frame"); low.GetBottom = function() return 600 end; low:Show(); top.GetChildren = function() return low end
    local oy; local sp = o.SetPoint; o.SetPoint = function(self, a, r, b, x, y) oy = y; return sp(self, a, r, b, x, y) end
    NOW = NOW + 1; H.draw(); o.SetPoint = sp
    check("pas de vide sous les icônes", oy == -14, tostring(oy))
    ic.tooltip = "Forge"; H.draw()
    check("icône d'une autre base : la case revient", not o.times[1]:IsShown() and o.cells[1]:IsShown())
    -- (30/12/2026, « avoir les icônes de tours/cimetière/mine en haut avec les captures ») le dessin de la carte devant le nom
    do
      local c = o.cells[1]
      local asked, wasMini = nil, C_Minimap
      c.x.tex, c.x.atlas = 9, nil
      C_Minimap = { GetPOITextureCoords = function(i) asked = i; return 0.25, 0.5, 0, 0.25 end }
      local w0 = ns._BGChipFill({ c.x })
      check("case : le dessin de la base, lu sur la planche du jeu", asked == 9 and c.icon:IsShown())
      C_Minimap = nil; c.x.tex = 9
      local w1 = ns._BGChipFill({ c.x })
      check("jeu sans cette planche : pas de dessin, jamais plus large", not c.icon:IsShown() and w1 <= w0, w1 .. " " .. w0)
      C_Minimap = wasMini; c.x.tex = nil; ns._BGChipFill({ c.x })
      check("base sans dessin connu : rien devant le nom", not c.icon:IsShown())
    end
    UIWidgetTopCenterContainerFrame = nil; H.draw()
  end
  check("la mine n'a qu'une case, sans « ~ »", select(2, t:gsub("Mine", "")) == 1 and t:find("Mine d'or 0:59", 1, true) ~= nil, t)
end
-- Tout sous le score : les équipes et ta partie dans l'aperçu, plus de deuxième fenêtre
do
  for _, k in ipairs({ "bgHelperOverlay", "bgHelperTeams", "bgHelperMe", "bgHelperThreat" }) do ns:SetConfort(k, true) end
  function UnitName(u) if u == "player" then return "Max" end end
  NOW = NOW + 11; H.draw()
  -- (22/12/2026, « plus discret et vraiment le nécessaire ») au survol par défaut ; toujours affichées avec l'option
  do
    local o, t = ns._BGOverlay(), {}
    check("par défaut : rang moyen, le reste au survol, pas de deuxième fenêtre", o.teams.Horde:IsShown() and o.teams.Horde.t:GetText():find("^%d+%.%d$") ~= nil and not ovText():find("coups fatals", 1, true) and text() == "", ovText() .. " // " .. text())
    for _, x in ipairs(o.box.tip) do t[#t + 1] = x[1] .. " " .. x[2] end
    t = table.concat(t, " | ")
    check("au survol : équipes, classes, ta partie", t:find("Toi : 9 coups fatals", 1, true) and true or false, t)
    -- Tableau des deux camps (22/12/2026) : une colonne par classe, l'Alliance au-dessus de la Horde
    o.box:GetScript("OnEnter")(o.box)
    local g, c = ns._BGDetail().grid, {}
    for r, s in ipairs(g.sides) do c[r] = s.name:GetText() .. " " .. s.rank:GetText(); for i in ipairs(g.icons) do c[r] = c[r] .. " " .. s.n[i]:GetText() end end
    -- (22/12/2026, capture : le tableau se répétait cinq fois)
    check("tableau : quatre classes, chaque camp en face, une seule fois", #g.sides == 2 and #g.icons == 4 and c[1] and c[1]:find("^Alliance 2/15 rang %d+%.%d – 1 – 1$") ~= nil and c[2]:find("^Horde 2/15 rang %d+%.%d 1 – 1 –$") ~= nil, table.concat(c, " | "))
    o.box:GetScript("OnLeave")(o.box)
    ns:SetConfort("bgHelperMore", true); H.draw()
  end
  local T = ns._BGOverlay().teams
  check("rang moyen de chaque camp, rien d'autre", T.Horde and T.Horde:IsShown() and T.Alliance:IsShown() and T.Horde.t:GetText():find("^%d+%.%d$") ~= nil and rawget(T.Horde, "icons") == nil, T.Horde and T.Horde.t:GetText())
  -- (30/12/2026, Alterac : « les rangs apparaissent vides ») pas de logo du jeu : le nôtre devant chaque rang
  check("sans logo du jeu : l'emblème du camp devant le rang", T.Horde.logo:IsShown() and T.Alliance.logo:IsShown())
  do -- à côté des logos quand le jeu les montre
    local at, la, lh = {}, CreateFrame("Frame"), CreateFrame("Frame")
    for _, side in ipairs({ "Alliance", "Horde" }) do local sp = T[side].SetPoint; T[side].SetPoint = function(self, a, r, b, x, y) at[side] = { a, r, b }; return sp(self, a, r, b, x, y) end end
    UIWidgetTopCenterContainerFrame = CreateFrame("Frame"); local top = UIWidgetTopCenterContainerFrame
    top.GetBottom = function() return 700 end; top.GetEffectiveScale = function() return 1 end; top.GetChildren = function() end; top.GetRegions = function() end
    top.widgetFrames = { { LeftBar = { Icon = la }, RightBar = { Icon = lh } } }
    H.draw()
    check("logos du jeu là : le nôtre n'est pas redit", not T.Horde.logo:IsShown() and not T.Alliance.logo:IsShown())
    check("à gauche du logo Alliance, à droite du logo Horde", at.Alliance[1] == "RIGHT" and at.Alliance[2] == la and at.Alliance[3] == "LEFT" and at.Horde[1] == "LEFT" and at.Horde[2] == lh and at.Horde[3] == "RIGHT")
    UIWidgetTopCenterContainerFrame = nil; H.draw()
    check("logos du jeu partis : le nôtre revient", T.Horde.logo:IsShown() and T.Alliance.logo:IsShown())
    -- (30/12/2026, « pour Alterac je veux ces icônes-là ») les logos de la barre de score du jeu, une fois vus, sont les nôtres
    check("barre du jeu sans dessin lisible : rien de retenu, notre emblème reste", ns._BGSideLogo("Alliance") == nil and T.Alliance.logoSig == "own")
    local art = {}
    for _, side in ipairs({ "Alliance", "Horde" }) do local sa = T[side].logo.SetAtlas; T[side].logo.SetAtlas = function(self, n) art[side] = n; return sa and sa(self, n) end end
    la.GetAtlas = function() return "jeu-logo-alliance" end; lh.GetAtlas = function() return "jeu-logo-horde" end
    local keepInfo = C_Texture and C_Texture.GetAtlasInfo
    C_Texture = C_Texture or {}; C_Texture.GetAtlasInfo = function(n) return { n = n } end
    UIWidgetTopCenterContainerFrame = top; H.draw()
    check("barre de score du jeu vue : ses deux logos sont retenus", ns._BGSideLogo("Alliance") == "jeu-logo-alliance" and ns._BGSideLogo("Horde") == "jeu-logo-horde")
    UIWidgetTopCenterContainerFrame = nil; H.draw()
    check("champ de bataille sans logo du jeu : les nôtres sont ceux de la barre du jeu", T.Alliance.logo:IsShown() and T.Horde.logo:IsShown() and art.Alliance == "jeu-logo-alliance" and art.Horde == "jeu-logo-horde", tostring(art.Alliance))
    C_Texture.GetAtlasInfo = keepInfo
  end
  -- Goulet (22/12/2026) : les deux logos l'un sous l'autre, le rang à gauche de chacun ; ordre donné par le dessin du logo
  do
    local at = {}
    for _, side in ipairs({ "Alliance", "Horde" }) do local sp = T[side].SetPoint; T[side].SetPoint = function(self, a, r, b, x, y) at[side] = { a, r, b }; return sp(self, a, r, b, x, y) end end
    UIWidgetTopCenterContainerFrame = CreateFrame("Frame"); local top = UIWidgetTopCenterContainerFrame
    top.GetBottom = function() return 700 end; top.GetEffectiveScale = function() return 1 end; top.GetChildren = function() end; top.GetRegions = function() end
    local function line(y, atlas) local w = CreateFrame("Frame"); w:Show(); w.Icon = w:CreateTexture(); w.Icon.GetAtlas = function() return atlas end; w.Text = w:CreateFontString(); w.Text:SetText("2/3"); w.GetTop = function() return y end; return w end
    local a, h = line(760, "alliance_icon_and_flag-icon"), line(730, "horde_icon_and_flag-icon")
    top.widgetFrames = { h, a }; H.draw()
    check("Goulet : rang à gauche de chaque logo", at.Alliance and at.Alliance[1] == "RIGHT" and at.Alliance[2] == a.Text and at.Alliance[3] == "LEFT" and at.Horde[1] == "RIGHT" and at.Horde[2] == h.Text and at.Horde[3] == "LEFT")
    a.Icon.GetAtlas = function() return "horde_icon_alliance_flag-icon" end; H.draw()
    check("Goulet : le camp vient du logo", at.Horde[2] == a.Text)
    a.Icon.GetAtlas = function() return "alliance_icon_horde_flag-icon" end; H.draw()
    check("Goulet : drapeau de la Horde pris, le rang de l'Alliance reste au logo de l'Alliance", at.Alliance[2] == a.Text and at.Horde[2] == h.Text)
    a.Icon.GetAtlas = function() end; H.draw()
    check("Goulet : logo inconnu, l'Alliance en haut", at.Alliance[2] == a.Text and at.Horde[2] == h.Text)
    UIWidgetTopCenterContainerFrame = nil; H.draw()
  end
  -- Chiffres cachés par le jeu pendant la partie : montrés sans être lus, au survol et sous le score, et ils avancent
  do
    local old, was = issecretvalue, { SC[4].killingBlows, SC[4].honorableKills, SC[4].deaths, SC[4].damageDone, SC[4].healingDone }
    local S = {}
    local function sec(v) local x = setmetatable({}, { __lt = function() error("secret comparé") end, __add = function() error("secret additionné") end, __concat = function() error("secret collé") end }); S[x] = v; return x end
    issecretvalue = function(v) return S[v] ~= nil end
    SC[4].killingBlows, SC[4].honorableKills, SC[4].deaths, SC[4].damageDone, SC[4].healingDone = sec(3), sec(12), sec(1), sec(9), sec(0)
    local o, D = ns._BGOverlay(), nil
    local function fmt(l) l.SetFormattedText = function(self, f, ...) local a = { ... }; for i = 1, #a do a[i] = S[a[i]] or a[i] end; self:SetText(string.format(f, unpack(a))) end end
    fmt(o.me); ns:SetConfort("bgHelperMore", true)
    o.teams.Horde:GetScript("OnEnter")(o.teams.Horde); D = ns._BGDetail()
    for _, n in ipairs(D.nums) do fmt(n.v) end
    NOW = NOW + 3; H.draw()
    check("chiffres cachés : montrés au survol, pas « 0 »", D:IsShown() and D.nums[1].v:GetText() == "3" and D.nums[2].v:GetText() == "12" and D.nums[3].v:GetText() == "1", D.nums[1].v:GetText())
    check("chiffres cachés : sous le score aussi", o.me:IsShown() and o.me:GetText() == "Toi : 3 coups fatals · 12 victoires honorables · 1 morts · 180 honneur", o.me:GetText())
    local asked = ASKED
    SC[4].killingBlows = sec(4); NOW = NOW + 3; H.draw()
    check("le détail ouvert suit la partie", D.nums[1].v:GetText() == "4" and ASKED > asked, D.nums[1].v:GetText())
    o.teams.Horde:GetScript("OnLeave")(o.teams.Horde)
    check("souris partie : détail fermé", not D:IsShown() and not H.game().watched)
    ns:SetConfort("bgHelperOverlay", false); NOW = NOW + 3; H.draw()
    check("fenêtre seule : pas de zéros inventés", not text():find("0 coups fatals", 1, true) and WFOLieux_champ.me:IsShown(), text())
    ns:SetConfort("bgHelperOverlay", true)
    ns:SetConfort("bgHelperMore", true)
    SC[4].honorGained = sec(245); NOW = NOW + 3; H.draw()
    o.teams.Horde:GetScript("OnEnter")(o.teams.Horde)
    check("honneur du tableau du jeu, caché : montré", D.nums[4].v:GetText() == "245" and o.me:GetText():find("245 honneur", 1, true) ~= nil, D.nums[4].v:GetText())
    o.teams.Horde:GetScript("OnLeave")(o.teams.Horde); SC[4].honorGained = 180
    issecretvalue = old
    SC[4].killingBlows, SC[4].honorableKills, SC[4].deaths, SC[4].damageDone, SC[4].healingDone = was[1], was[2], was[3], was[4], was[5]
    NOW = NOW + 3; H.draw()
  end
  local s = {}
  for _, l in ipairs(ns._BGOverlay().lines) do if l:IsShown() then s[#s + 1] = l:GetText() or "" end end
  check("ta partie aussi, sans deuxième fenêtre", table.concat(s, " "):find("9 coups fatals", 1, true) ~= nil and text() == "", table.concat(s, " / ") .. " // " .. text())
  ns:SetConfort("bgHelperOne", false); H.draw()
  check("option coupée : la petite fenêtre revient", not T.Horde:IsShown() and text():find("Horde : 2/15", 1, true) ~= nil, text())
  ns:SetConfort("bgHelperOne", true)
end
-- Coût (22/12/2026) : tableau des scores relu toutes les 2 secondes, pas à chaque changement de score ; mis à jour par le jeu, relu au passage suivant
do
  local n, get = 0, C_PvP.GetScoreInfo
  C_PvP.GetScoreInfo = function(i) if i == 1 then n = n + 1 end return get(i) end
  NOW = NOW + 5; H.draw(); n = 0
  for _ = 1, 8 do NOW = NOW + 0.5; H.draw(); FireEvent("UPDATE_UI_WIDGET", { widgetID = 7 }) end
  check("quatre secondes : le tableau lu deux fois", n == 2, n)
  n = 0; FireEvent("UPDATE_BATTLEFIELD_SCORE"); NOW = NOW + 0.5; H.draw()
  check("tableau mis à jour par le jeu : relu au passage suivant", n == 1, n)
  C_PvP.GetScoreInfo = get
end
function UnitName(u) if u == "player" then return "Drakotan", "Hurlesang" end end
check("ta ligne : « Prénom Nom », « Prénom », « Prénom Nom-Royaume »", ns.IsMyName("Drakotan Hurlesang") and ns.IsMyName("Drakotan") and ns.IsMyName("Drakotan Hurlesang-Forever"))
check("pas la ligne d'un autre", not ns.IsMyName("Drakotan Dubois") and not ns.IsMyName("Zelina"))
-- (22/12/2026, « Oui, retire-les ») plus de message d'un clic : le jeu ferme le chat aux addons pendant le match
do
  local f = io.open("FORGEVER_JcJ/ChampAide.lua", "rb"); local s = f:read("*a"); f:close()
  check("aucun message envoyé depuis l'aide", not s:find("SendChatMessage", 1, true) and ns.ConfortRow("bgHelperInc") == nil and ns.ConfortRow("bgHelperCall") == nil)
end
-- Îles des Sombrelances (23/12/2026, « Plus de temps sur objectif en bg ? sombrelance ? ») : dessins mal retenus d'avant
do
  ns:SetConfort("bgHelperOverlay", false)
  INST = { "Orgrimmar", "none", 0, "", 0, 0, false, 1 }; H.draw()
  ns.db.bgLearn[2997] = { owned = { ["#149"] = true, ["#154"] = true, ["#31"] = true }, contested = { ["#152"] = true }, sum = 107, n = 2 }
  INST = { "Îles des Sombrelances", "pvp", 0, "", 15, 0, false, 2997 }
  local asked; C_AreaPoiInfo.GetAreaPOIForMap = function(m) asked = m; return { 1, 2, 3, 4 } end
  C_Map.GetBestMapForUnit = function() return 85 end -- (encore la ville d'avant)
  local function set(a, b, c, d) for i, x in ipairs({ { "Camp", a }, { "Ruines", b }, { "Tour abandonnée", c }, { "Crique de l'Épave", d } }) do POI[i] = { name = x[1], textureIndex = x[2] } end; NOW = NOW + 10; H.draw() end
  set(31, 217, 150, 145)
  check("Sombrelances : sa carte, même entré trop tôt", asked == 2524, asked)
  check("Sombrelances : rien d'attaqué, pas de temps", text():find("attaquée", 1, true) == nil, text())
  set(34, 219, 154, 149)
  for _, n in ipairs({ "Camp", "Ruines", "Tour abandonnée", "Crique de l'Épave" }) do
    check("Sombrelances : " .. n .. ", Horde, une minute", text():find(n .. " attaquée · Horde | 1:00", 1, true) ~= nil, text())
  end
  set(32, 219, 153, 146)
  check("Sombrelances : reprise par l'autre camp, le temps repart", text():find("Camp attaquée · Alliance | 1:00", 1, true) ~= nil, text())
  check("Sombrelances : les autres continuent, prise et défendue sans temps", text():find("Ruines attaquée · Horde | 0:50", 1, true) and not text():find("Tour", 1, true) and not text():find("Crique", 1, true), text())
end
if fails > 0 then error(fails .. " échec(s)") end
print("OK aide de champ de bataille")
