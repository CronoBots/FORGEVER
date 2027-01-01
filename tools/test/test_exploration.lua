-- Explorer une zone (01/01/2027 : « pour les découvertes de zone, existe-t-il un guidage aussi ? » — « oui, et proposer
-- pour la zone en cours ») : proposition à l'arrivée, bouton de la carte, case des Hauts faits ; parcours entier, deux camps.
local fails = 0
local function check(label, ok, why) if not ok then fails = fails + 1 end; print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why ~= nil) and (" · " .. tostring(why)) or "")) end
local function run(who)
  dofile("tools/test/wowmock.lua")
  PLAYER = { class = who.class, level = 60, faction = who.faction, name = "Drakotan" }
  local camp = who.faction .. " · "
  local taxi, fight, inside, pin, here = false, false, false, nil, 1454
  UnitOnTaxi = function() return taxi end; InCombatLockdown = function() return fight end; IsInInstance = function() return inside, inside and "party" or "none" end
  UnitIsDeadOrGhost = function() return false end
  C_Map.GetBestMapForUnit = function() return here end
  C_Map.CanSetUserWaypointOnMap = function() return true end
  C_Map.SetUserWaypoint = function(p) pin = p end; C_Map.GetUserWaypoint = function() return pin end
  C_Map.HasUserWaypoint = function() return pin ~= nil end; C_Map.ClearUserWaypoint = function() pin = nil end
  UiMapPoint = { CreateFromCoordinates = function(m, x, y) return { uiMapID = m, position = { x = x, y = y } } end }
  -- la carte du monde
  local W = CreateFrame("Frame", "WorldMapFrame", UIParent); WorldMapFrame = W
  W.ScrollContainer = CreateFrame("Frame", nil, W); W.ScrollContainer.Child = CreateFrame("Frame", nil, W.ScrollContainer)
  local shownMap = 1411
  W.GetMapID = function() return shownMap end; W.OnMapChanged = function() end; W.OnCanvasScaleChanged = function() end
  W.GetChildren = function() end; W.ScrollContainer.GetChildren = function() end
  W:Hide()
  hooksecurefunc = function(o, k, f)
    if type(o) ~= "table" then o, k, f = _G, o, k end
    local old = o[k]; if type(old) ~= "function" then return end
    o[k] = function(...) old(...); f(...) end
  end
  local ns = LoadAddon("FORGEVER")
  -- le jeu : chaque zone de nos données, deux lieux découverts
  local A = {}
  for id, raw in pairs(ns.HER_PLACES) do
    local c, i = {}, 0
    for n in raw:gmatch("(%d+):[%d.]+,") do i = i + 1; c[i] = { "Lieu " .. n, 43, i <= 2, 0, 1, i, tonumber(n) } end
    A[id] = { "Exploration " .. id, "Explorer", false, 14778, c }
  end
  A[62355] = { "Exploration de Kalimdor", "", false, 15607, { { "Durotar", 8, false, 0, 1, 728, 1 }, { "Mulgore", 8, false, 0, 1, 736, 2 } } }
  A[855][5][1][3] = false -- (Reflet-de-Lune n'a qu'un lieu)
  function GetAchievementInfo(id) local x = A[id]; if x then return id, x[1], 0, x[3], nil, nil, nil, x[2], 0, 136243, "", false, x[3] end end
  function GetAchievementCategory(id) return A[id] and A[id][4] end
  function GetAchievementNumCriteria(id) return A[id] and #A[id][5] or 0 end
  function GetAchievementCriteriaInfo(id, i) local c = A[id][5][i]; return c[1], c[2], c[3], c[4], c[5], "", 0, c[6], "", c[7], true end
  FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
  local G, T, S = ns.Goals, ns._HerZoneTest, ns._GoalsScreen
  for i = #G.list(), 1, -1 do table.remove(G.list(), i) end; G.changed()
  -- (les minuteurs du jeu, tenus à la main : arrivée 4 s)
  local late, after = {}, C_Timer.After
  C_Timer.After = function(s, f) if s >= 4 then late[#late + 1] = { s, f } else after(s, f) end end
  local function wait(s) local l = late; late = {}; for _, x in ipairs(l) do if x[1] <= s then x[2]() else late[#late + 1] = x end end; RunTimers() end
  local function go(map) here = map; FireEvent("ZONE_CHANGED_NEW_AREA"); RunTimers() end
  local function row() local r = S.offer(); return r and r:IsShown() and S.win():IsShown() and r or nil end
  ns._HerForget(); T.reset()

  -- Arrivée dans la zone
  go(1411)
  check(camp .. "à peine arrivé : rien", row() == nil)
  wait(6)
  check(camp .. "après six secondes : la zone proposée, sans aucun objectif suivi", row() and row().title:GetText():find("Exploration 728 · 2/", 1, true) ~= nil, row() and row().title:GetText())
  local n = #A[728][5] - 2
  check(camp .. "le nombre de lieux qui manquent", row() and row().text:GetText():find(tostring(n), 1, true) ~= nil, row() and row().text:GetText())
  A[728][5][3][3] = true; FireEvent("CRITERIA_EARNED", 728); RunTimers()
  check(camp .. "un lieu découvert : le compte suit", row() and row().title:GetText():find("3/", 1, true) ~= nil and row().text:GetText():find(tostring(n - 1), 1, true) ~= nil)
  wait(60)
  check(camp .. "après une minute : toujours là, tant que tu n'as pas répondu", row() ~= nil)
  go(1412); check(camp .. "autre zone : elle part", row() == nil); go(1411); wait(6)
  check(camp .. "revenu sans avoir répondu : reproposée", row() ~= nil)

  -- Refus
  go(1412); wait(6)
  check(camp .. "zone suivante : proposée", row() and row().title:GetText():find("736", 1, true) ~= nil)
  go(1411); check(camp .. "zone quittée : la ligne part tout de suite", row() == nil)
  T.reset(); go(1412); wait(6)
  row().x._scripts.OnClick(row().x)
  check(camp .. "croix : partie", row() == nil and #G.list() == 0)
  T.reset(); go(1411); go(1412); wait(6)
  check(camp .. "… et plus jamais pour cette zone, même à la connexion suivante", row() == nil)

  -- Combat, vol, instance, niveau
  T.reset(); fight = true; go(1413); wait(6)
  check(camp .. "monstre après monstre, toujours en combat : proposée quand même", row() ~= nil); fight = false
  T.reset(); S.redraw(); here = 9999; go(9999); wait(6); check(camp .. "sous terre, carte inconnue : rien", row() == nil)
  here = 1413; FireEvent("ZONE_CHANGED"); RunTimers(); wait(6); check(camp .. "sorti du tunnel, sans changement de zone annoncé : proposée", row() ~= nil)
  T.reset(); S.redraw(); taxi = true; go(1441); wait(6)
  check(camp .. "en vol : rien", row() == nil)
  taxi = false; FireEvent("PLAYER_CONTROL_GAINED"); wait(6)
  check(camp .. "… à l'atterrissage : oui", row() ~= nil)
  T.reset(); S.redraw(); inside = true; go(1442); wait(6)
  check(camp .. "en instance : rien", row() == nil); inside = false
  PLAYER.level = 12; go(1446); wait(6)
  check(camp .. "zone trop haute pour toi : rien", row() == nil); PLAYER.level = 60
  go(1454); wait(6); check(camp .. "une ville : rien", row() == nil)

  -- Acceptée : suivie, et la flèche part
  T.reset(); go(1411); wait(6)
  row()._scripts.OnClick(row(), "LeftButton"); RunTimers()
  local g = G.get("her", 728)
  check(camp .. "clic : suivie, la ligne laisse la place à l'objectif", g and G.has("her", 728) and row() == nil and S.shown() == 1)
  check(camp .. "… la flèche mène au premier lieu, dans la zone", pin and pin.uiMapID == 1411 and G.guided() == g, pin and pin.uiMapID)
  local p0 = pin
  for _, c in ipairs(A[728][5]) do if math.abs(0) == 0 and not c[3] and c[1] == G.steps(g).at.label then c[3] = true end end
  FireEvent("CRITERIA_EARNED", 728); RunTimers()
  check(camp .. "lieu découvert : la flèche passe au suivant", pin and pin ~= p0 and G.guided() == g)
  for _, c in ipairs(A[728][5]) do c[3] = true end; A[728][3] = true
  FireEvent("ACHIEVEMENT_EARNED", 728); RunTimers()
  check(camp .. "tout découvert : objectif atteint, plus rien à proposer", g.done and ns.HerZone(1411) == nil)
  G.drop(g); pin = nil

  -- Une destination déjà choisie n'est pas remplacée
  T.reset(); S.redraw(); pin = UiMapPoint.CreateFromCoordinates(1413, 0.5, 0.5); local mine = pin
  go(1413); wait(6); row()._scripts.OnClick(row(), "LeftButton"); RunTimers()
  check(camp .. "flèche déjà occupée : ta destination reste", pin == mine and G.has("her", ns.HerZone(1413).id)); pin = nil
  G.track(G.get("her", ns.HerZone(1413).id), false)
  T.reset(); go(1411); go(1413); wait(6)
  check(camp .. "déjà choisie puis plus suivie : pas reproposée", row() == nil)
  -- Un défi plus large la couvre déjà
  A[728][3] = false; A[728][5][4][3] = false; ns.ConfortChar().exploreNo = nil
  G.add("her", 62355); T.reset(); go(1413); go(1411); wait(6)
  check(camp .. "Kalimdor suivi : sa zone n'est pas proposée en plus", row() == nil)
  G.remove("her", 62355)

  -- Carte du monde
  shownMap = 1412; W:Show(); RunTimers()
  local b = T.button()
  check(camp .. "carte : le bouton, pour la zone affichée", b and b:IsShown() and b.zone.id == 736)
  b._scripts.OnEnter(b); b._scripts.OnClick(b, "LeftButton"); RunTimers()
  check(camp .. "carte : un clic la suit, sans flèche (tu es ailleurs)", G.has("her", 736) and pin == nil)
  b._scripts.OnClick(b, "LeftButton"); RunTimers()
  check(camp .. "carte : un autre ne la suit plus", not G.has("her", 736) and G.get("her", 736) ~= nil and b:IsShown())
  shownMap = 1454; W:OnMapChanged(1454); RunTimers(); check(camp .. "carte d'une ville : pas de bouton", not b:IsShown())
  shownMap = 1414; W:OnMapChanged(1414); RunTimers(); check(camp .. "carte d'un continent : pas de bouton", not b:IsShown())
  local bad = {}
  for id, raw in pairs(ns.HER_PLACES) do
    if not A[id][3] then
      shownMap = tonumber(raw:match("^(%d+)")); W:OnMapChanged(shownMap)
      if not (b:IsShown() and b.zone.id == id) then bad[#bad + 1] = id end
    end
  end
  check(camp .. "les 43 zones : chacune son bouton et son défi", #bad == 0, table.concat(bad, " "))
  OpenMapAPI = nil
  local on, view = ns.MapBridge.on, ns.MapBridge.viewMap
  ns.MapBridge.on = function() return true end; ns.MapBridge.viewMap = function() return 1446 end; T.draw()
  check(camp .. "carte d'un seul tenant : la zone au centre de la vue", b:IsShown() and T.map(1446) == b.zone.id)
  ns.MapBridge.on, ns.MapBridge.viewMap = on, view
  ns:SetConfort("goalsZoneMap", false); RunTimers(); check(camp .. "réglage coupé : plus de bouton", not b:IsShown())
  ns:SetConfort("goalsZoneMap", true); RunTimers(); shownMap = 1412; T.draw(); check(camp .. "rallumé : de retour", b:IsShown())

  -- Hauts faits : la même case suit le même défi
  local function ach(id) for _, a in ipairs(ns.ACHIEVEMENTS) do if a.id == id then return a end end end
  check(camp .. "haut fait de zone et de continent : leur défi", ns.HerForAch(ach(736)) == 736 and ns.HerForAch(ach(43)) == 62355 and ns.HerForAch(ach(42)) == nil and ns.HerForAch(ach(6) or ns.ACHIEVEMENTS[1]) == nil)
  ns:SetConfort("achievements", true); ns:SetConfort("achTrack", false); RunTimers()
  ns:ShowHub("ach:cat:exploration"); RunTimers()
  local row736
  for _, x in ipairs(ns._AchPanel().pool) do if x:IsShown() and x.a and x.a.id == 736 then row736 = x end end
  check(camp .. "Hauts faits : la case « Suivre », même sans la petite fenêtre", row736 and row736.track:IsShown())
  if row736 then
    row736.track:SetChecked(true); row736.track._scripts.OnClick(row736.track)
    check(camp .. "… cochée : sous tes quêtes", G.has("her", 736) and not ns.AchIsTracked(736) and row736.track:GetChecked() == true)
    row736.track:SetChecked(false); row736.track._scripts.OnClick(row736.track)
    check(camp .. "… décochée : plus suivie", not G.has("her", 736) and row736.track:GetChecked() == false)
  end

  -- Réglage de la proposition
  ns.ConfortChar().exploreNo = nil; T.reset(); go(1411); go(1443); wait(6)
  check(camp .. "proposée encore", row() ~= nil)
  ns:SetConfort("goalsZone", false); RunTimers(); check(camp .. "réglage coupé : la ligne part", row() == nil)
  T.reset(); go(1444); wait(6); check(camp .. "… et ne revient pas", row() == nil)
  ns:SetConfort("goalsZone", true); RunTimers(); wait(6); check(camp .. "rallumé : proposée", row() ~= nil)
  local c0 = os.clock(); for _ = 1, 200 do T.draw() end; local a1 = (os.clock() - c0) * 5
  c0 = os.clock(); for _ = 1, 200 do T.propose() end; local a2 = (os.clock() - c0) * 5
  print(string.format("  %sbouton %.3f ms · proposition %.3f ms", camp, a1, a2))
  check(camp .. "léger : moins d'une milliseconde", a1 < 1 and a2 < 1)
  check(camp .. "aucune erreur notée", not (ns.db.errors and next(ns.db.errors)), ns.db.errors and next(ns.db.errors) and tostring((select(2, next(ns.db.errors)).msg)))
end
run({ class = "HUNTER", faction = "Horde" })
run({ class = "MAGE", faction = "Alliance" })
print(fails == 0 and "EXPLORATION : OK" or ("EXPLORATION : " .. fails .. " ÉCHEC(S)"))
if fails > 0 then os.exit(1) end
