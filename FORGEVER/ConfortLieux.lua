local ADDON, ns = ...

-- Confort : la carte du monde et les voyages. Repères sur la carte (donjons, maîtres de vol, bateaux, passages, livres),
-- temps de vol, minuteur des quais, livre de bibliothèque tout près, bouton FORGEVER sur la carte.
-- Comportements étudiés dans OneForAll (GPL-3), écrits ici pour FORGEVER ; lieux et horaires : LieuxData.lua.
--
-- La carte du jeu reste intacte : nos points sont nos propres cadres posés sur son fond. On ne demande jamais à la carte
-- de rafraîchir ses repères, et on ne touche pas à ses données : sinon elle est marquée « modifiée par un addon » et le
-- jeu bloque ses clics en combat. Les repères qui ne font qu'informer laissent passer les clics.

local MEDIA = "Interface\\AddOns\\FORGEVER\\Media\\"
local D = ns.LIEUX
local function L(fr, en) return ns.LANG == "en" and en or fr end

ns.ConfortDefine("carte", "Repères", {
  { key = "mapLandmarks", label = "Repères sur la carte du monde", desc = "Tes lieux utiles sur la carte du jeu. Passe la souris sur un repère pour le détail.", def = false, ofa = "mapLandmarks", ofaDef = true },
  { key = "lmDungeons", parent = "mapLandmarks", label = "Entrées des donjons et des raids", desc = "Un clic ouvre la page du donjon : boss, butin et quêtes.", def = true, ofa = "lmDungeons", ofaDef = true },
  { key = "lmFlight", parent = "mapLandmarks", label = "Maîtres de vol", desc = "Ceux de ton camp. En rouge : pas encore appris (dès que tu as ouvert une carte des vols sur ce continent).", def = true, ofa = "lmFlight", ofaDef = true },
  { key = "lmFlightCont", parent = "mapLandmarks", label = "Maîtres de vol sur le continent", desc = "Les mêmes, sur la carte du continent entier.", def = true, ofa = "lmFlightCont", ofaDef = true },
  { key = "lmTransport", parent = "mapLandmarks", label = "Bateaux, zeppelins et tram", desc = "Leur destination et le prochain départ. Un clic ouvre la carte d'arrivée.", def = true, ofa = "lmTransport", ofaDef = true },
  { key = "lmTransportOther", parent = "lmTransport", label = "Ceux de l'autre camp aussi", desc = "Plus pâles, pour savoir où ils partent même s'ils ne sont pas pour toi.", def = false },
  { key = "lmTrainers", parent = "mapLandmarks", label = "Maîtres de ta classe et maîtres d'armes", desc = "Passe la souris dessus : ce qu'ils peuvent encore t'apprendre, et à quel prix. Un clic pose un repère.", def = false },
  { key = "lmProfs", parent = "mapLandmarks", label = "Maîtres de tes métiers", desc = "Ceux qui ont encore quelque chose pour toi. Un clic pose un repère.", def = false },
  { key = "lmRecipes", parent = "mapLandmarks", label = "Où trouver tes recettes favorites", desc = "Vendeurs, monstres et donneurs de quête des recettes marquées d'une étoile dans le livre de recettes, tant que tu ne les connais pas. Un clic pose un repère.", def = false,
    more = { { key = "lmRecipesList", kind = "action", button = "Liste…", run = function() ns:ShowRecipeFavSources() end } } },
  { key = "lmRecipesMini", parent = "lmRecipes", label = "Aussi sur la minicarte", desc = "Les mêmes repères autour de toi, sur la minicarte, en dehors des donjons.", def = false },
  { key = "lmRecipesSize", parent = "lmRecipes", label = "Taille de leurs repères", desc = "Sur la carte du monde et sur la minicarte.", kind = "choice", def = 100,
    options = { { 75, "75 %" }, { 100, "100 %" }, { 125, "125 %" }, { 150, "150 %" } } },
  { key = "lmBank", parent = "mapLandmarks", label = "Banque, hôtel des ventes et auberge", desc = "Dans les villes et les villages.", def = false },
  { key = "lmHunter", parent = "mapLandmarks", label = "Écuries et munitions", desc = "Pour les chasseurs : où laisser ton familier et remplir ton carquois.", def = false, hide = function() return select(2, UnitClass("player")) ~= "HUNTER" end },
  { key = "lmRepair", parent = "mapLandmarks", label = "Réparation", desc = "Les marchands qui réparent ton équipement.", def = false },
  { key = "lmTransitions", parent = "mapLandmarks", label = "Passages entre les zones", desc = "La zone où mène chaque passage. Un clic ouvre sa carte.", def = true, ofa = "lmTransitions", ofaDef = true },
  { key = "mapBooks", parent = "mapLandmarks", label = "Livres de bibliothèque à trouver", desc = "Un livre quitte la carte dès que tu l'as ramassé ou rapporté.", def = true, ofa = "mapBooks", ofaDef = true },
  { key = "lmSkyborne", parent = "mapLandmarks", label = "Lignes telluriques des Célestins", desc = "Les endroits où un Célestin recharge son pouvoir racial.", def = false, ofa = "lmSkyborne",
    -- (là-bas : allumé d'office pour un Célestin, rangé à part et éteint d'office pour les autres races)
    fromOfa = function(v)
      local okR, _, race = pcall(UnitRace, "player")
      if okR and race == "Skyborne" then if v == nil then return true end return v end
      local q = type(OneForAllDB) == "table" and type(OneForAllDB.qol) == "table" and OneForAllDB.qol or {}
      return q.lmSkyborneOther == true
    end },
  { key = "mapButton", label = "Bouton FORGEVER sur la carte", desc = "Un petit logo en haut à gauche de la carte, pour choisir tes repères sans la quitter.", def = false, ofa = "mapButton", ofaDef = true },
})
ns.ConfortDefine("carte", "Voyages", {
  { key = "flightTimes", menu = false, label = "Temps de vol", desc = "Le temps qui reste pendant le vol, avec le bouton pour demander l'arrêt, et la durée de chaque trajet sur la carte des vols. Plus tu voles, plus c'est juste.", def = false, ofa = "flightTimes", ofaDef = true },
  { key = "flightRemind", menu = false, label = "Rappel des maîtres de vol", desc = "Un mot à l'écran en arrivant dans une zone dont tu n'as pas appris le maître de vol.", def = false, ofa = "flightRemind", ofaDef = true },
})
ns.ConfortDefine("carte", "Voyages", {
  { key = "dockTimer", label = "Bateaux et zeppelins", desc = "Quand tu attends à un quai : dans combien de temps le prochain arrive ou repart.", def = false, ofa = "dockTimer", ofaDef = true },
  { key = "bookAlert", label = "Livre de bibliothèque tout près", desc = "Une petite fenêtre quand tu passes à côté d'un livre qui te manque.", def = false,
    ofa = ".nearbyAlertsEnabled", ofaDef = true }, -- (OneForAllDB.nearbyAlertsEnabled : ses alertes de livres tout près)
  { key = "bookAlertNoFly", parent = "bookAlert", label = "Pas en vol", desc = "Aucune alerte quand tu survoles un livre.", def = false, ofa = "bookAlertNoFlying" },
})

---------------------------------------------------------------------------
-- Outils communs
---------------------------------------------------------------------------
local function calm() return not (InCombatLockdown and InCombatLockdown()) end
-- Épingle posée par le joueur sur la carte du jeu (C_Map.GetUserWaypoint) : nos repères juste dessous (à 2 % de la
-- carte près) pâlissent et lui laissent la souris. Rend sa place (0 à 1) sur cette carte, sinon rien.
function ns.UserPinOn(map)
  local ok, p = pcall(C_Map and C_Map.GetUserWaypoint or error)
  local at = ok and type(p) == "table" and p.position
  if type(at) == "table" and ns.isNum(p.uiMapID) and p.uiMapID == map and ns.isNum(at.x) and ns.isNum(at.y) then return at.x, at.y end
end
function ns.UnderUserPin(px, py, x, y) return ns.isNum(px) and ns.isNum(py) and math.abs(px - x) <= 0.02 and math.abs(py - y) <= 0.02 or false end
local function now() return GetTime and GetTime() or 0 end
local function clock(s) s = math.max(0, math.floor(s + 0.5)); return string.format("%d:%02d", math.floor(s / 60), s % 60) end
local function side() local f = UnitFactionGroup and UnitFactionGroup("player"); return f == "Horde" and "H" or "A" end
local function forMe(sides) return sides:find(side(), 1, true) ~= nil end
local function onTaxi() return UnitOnTaxi and UnitOnTaxi("player") and true or false end
local function inInstance() local ok, i = pcall(IsInInstance); return ok and i and true or false end
local function mapInfo(id)
  local ok, i = pcall((C_Map and C_Map.GetMapInfo) or function() end, id)
  return ok and type(i) == "table" and i or nil
end
local function mapName(id) local i = mapInfo(id); return i and ns.isStr(i.name) and i.name ~= "" and i.name or nil end
local function myMap()
  local ok, id = pcall((C_Map and C_Map.GetBestMapForUnit) or function() end, "player")
  return ok and ns.isNum(id) and id > 0 and id or nil
end
-- Ta position sur cette carte, en pour cent (rien en instance)
local function myXY(map)
  local ok, p = pcall((C_Map and C_Map.GetPlayerMapPosition) or function() end, map, "player")
  if ok and type(p) == "table" and ns.isNum(p.x) and ns.isNum(p.y) and (p.x > 0 or p.y > 0) then return p.x * 100, p.y * 100 end
end
-- Taille d'une carte en mètres du jeu (une zone moyenne si le jeu ne la donne pas)
local function mapSize(map)
  local ok, w, h = pcall((C_Map and C_Map.GetMapWorldSize) or function() end, map)
  if ok and ns.isNum(w) and ns.isNum(h) and w > 0 and h > 0 then return w, h end
  return 5000, 3333
end
-- La carte du jeu change de zone elle-même (C_Map.OpenWorldMap) : lui imposer la zone depuis l'addon la « salirait »
local function openMap(map)
  if not calm() or ns.Restricted() then ns.Notice("En combat, l'addon ne peut pas changer la carte.") return end
  pcall((C_Map and C_Map.OpenWorldMap) or function() end, map)
end

ns.OpenMapOn = openMap

-- Petite fenêtre à l'écran, que l'on déplace et qui garde sa place. Elle a l'allure des infobulles du jeu (demandé le
-- 11/12/2026, capture à l'appui) : leur cadre, leur fond et leur police ; le titre garde la couleur de l'addon.
local function gameFont(t, size)
  local from = rawget(_G, "GameTooltipText")
  local ok, file = pcall(function() return from:GetFont() end)
  if ok and ns.isStr(file) then t:SetFontObject(from); t:SetFont(file, size, "") end
end
local function fs(parent, _, size)
  local t = ns.TrFS(parent:CreateFontString(nil, "OVERLAY", "GameTooltipText"))
  gameFont(t, size)
  t:SetJustifyH("LEFT"); t:SetWordWrap(false)
  return t
end
ns.GameText = fs -- (fenêtre du donjon : la même allure)
-- Nom donné par le jeu, ou déjà dans la bonne langue : posé tel quel, sans passer par la traduction
local function raw(t, s) if ns.SetShownText then ns.SetShownText(t, s) else t:SetText(s) end end
local function skin() return ns.Theme and ns.Theme.skin() or { bg = { 0, 0, 0 }, border = { 0.3, 0.3, 0.3 }, text = { 1, 1, 1 }, muted = { 0.6, 0.6, 0.6 } } end
local function accent() return ns.Theme and ns.Theme.accent() or { 1, 0.82, 0 } end
-- Lâchée à moins de SNAP points du milieu de l'écran : centrée tout juste (« c'est centré ? », 11/12/2026 : le cadre
-- des zeppelins, lâché 30 points à gauche, le paraissait sans l'être)
local SNAP = 40
local function centered(f)
  local cx, ux = f:GetCenter(), UIParent:GetCenter()
  local top, utop = f:GetTop(), UIParent:GetTop()
  if not (ns.isNum(cx) and ns.isNum(ux) and ns.isNum(top) and ns.isNum(utop)) or math.abs(cx - ux) >= SNAP then return nil end
  return top - utop
end
-- Deux petites fenêtres au même endroit (vol en cours et file d'attente, 26/12/2026) : celle du dessous descend sous
-- l'autre tant que les deux sont montrées, puis reprend sa place. La place gardée (celle que le joueur a choisie) ne change
-- pas. rects : { { top, bottom, left, right } } dans l'ordre de priorité ; renvoie de combien descendre chacune.
local STACK_GAP = 6
local function stackShifts(rects)
  local out, placed = {}, {}
  for i, r in ipairs(rects) do
    local shift = 0
    for _ = 1, #placed + 1 do
      local hit
      for _, p in ipairs(placed) do
        local top, bottom = r.top - shift, r.bottom - shift
        if r.left < p.right and r.right > p.left and bottom < p.top and top > p.bottom then hit = p; break end
      end
      if not hit then break end
      shift = r.top - (hit.bottom - STACK_GAP)
    end
    out[i] = shift
    placed[#placed + 1] = { top = r.top - shift, bottom = r.bottom - shift, left = r.left, right = r.right }
  end
  return out
end
ns._StackShifts = stackShifts
local stackAll, stackBusy, stackAsked = {}, false, false
local function home(f)
  local h = f.home
  f:ClearAllPoints(); f:SetPoint(h[1], UIParent, h[2] or h[1], h[3] or 0, (h[4] or 0) - (rawget(f, "stackShift") or 0))
end
local function rectOf(f)
  local okR, l, b, w, h = pcall(f.GetRect, f)
  local okS, s = pcall(f.GetEffectiveScale, f)
  if not (okR and ns.isNum(l) and ns.isNum(b) and ns.isNum(w) and ns.isNum(h)) then return nil end
  s = okS and ns.isNum(s) and s or 1
  return { top = (b + h) * s, bottom = b * s, left = l * s, right = (l + w) * s, s = s }
end
local function stackNow()
  stackAsked = false
  if stackBusy then return end
  stackBusy = true
  local shown, rects = {}, {}
  for _, f in ipairs(stackAll) do
    if rawget(f, "home") and f:IsShown() and not rawget(f, "dragging") then
      f.stackShift = 0; home(f)
      local r = rectOf(f)
      if r then shown[#shown + 1] = { f = f, r = r } end
    end
  end
  -- (la plus haute garde sa place ; à égalité, la première créée)
  table.sort(shown, function(a, b) if a.r.top ~= b.r.top then return a.r.top > b.r.top end return a.f.stackN < b.f.stackN end)
  for i, e in ipairs(shown) do rects[i] = e.r end
  for i, shift in ipairs(stackShifts(rects)) do
    if shift > 0 then shown[i].f.stackShift = shift / shown[i].r.s; home(shown[i].f) end
  end
  stackBusy = false
end
local function stackSoon()
  if stackAsked or stackBusy then return end
  stackAsked = true
  if C_Timer and C_Timer.After then C_Timer.After(0, stackNow) else stackNow() end
end
ns._StackWindows = stackNow
-- at : place de départ { point, x, y } ; sinon en haut de l'écran, y plus bas
local function window(name, w, h, y, onClose, at)
  local function places() ns.db.confortPos = ns.db.confortPos or {}; return ns.db.confortPos end
  local f = CreateFrame("Frame", "WFOLieux_" .. name, UIParent, "TooltipBackdropTemplate")
  f:SetSize(w, h); f:SetFrameStrata("MEDIUM"); f:SetClampedToScreen(true)
  if ns.Theme and ns.Theme.hud then ns.Theme.hud(f); f.bnet = true end -- (style Battle.net : fond plat, filet d'un pixel)
  f:EnableMouse(true); f:SetMovable(true); f:RegisterForDrag("LeftButton")
  f:SetScript("OnDragStart", function(self) self.dragging = true; self:StartMoving() end)
  f:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing(); self.dragging = nil; self.stackShift = 0
    local p, _, rp, x, dy = self:GetPoint()
    local top = centered(self)
    if top then
      p, rp, x, dy = "TOP", "TOP", 0, top
      self:ClearAllPoints(); self:SetPoint("TOP", UIParent, "TOP", 0, top)
    end
    places()[name] = { p, rp, x, dy }
    self.home = { p, rp, x, dy }; stackSoon()
  end)
  f.title = fs(f, "bold", 14); f.title:SetPoint("TOPLEFT", 10, -9); f.title:SetPoint("TOPRIGHT", -64, -9)
  f.right = fs(f, "medium", 13); f.right:SetPoint("TOPRIGHT", onClose and -30 or -10, -8); f.right:SetJustifyH("RIGHT")
  if onClose then
    local x = CreateFrame("Button", nil, f); x:SetSize(22, 22); x:SetPoint("TOPRIGHT", -5, -4)
    x.t = fs(x, "medium", 15); x.t:SetPoint("CENTER"); x.t:SetText("×")
    x:SetScript("OnClick", onClose)
    f.close = x
    if ns.Theme and ns.Theme.onHover then ns.Theme.onHover(f, { x }) end
  end
  function f:Paint()
    local s, a = skin(), accent()
    if not rawget(self, "bnet") and ns.Theme and ns.Theme.hud then ns.Theme.hud(self); self.bnet = true end -- (style Battle.net)
    self.title:SetTextColor(s.text[1], s.text[2], s.text[3]); self.right:SetTextColor(s.text[1], s.text[2], s.text[3])
  end
  local p = places()[name]
  -- (place gardée avant le recentrage : un peu à côté du milieu, remise au milieu)
  if type(p) == "table" and p[1] == "TOP" and (p[2] or "TOP") == "TOP" and ns.isNum(p[3]) and p[3] ~= 0 and math.abs(p[3]) < SNAP then p[3] = 0 end
  if type(p) == "table" and p[1] then f.home = { p[1], p[2] or p[1], p[3] or 0, p[4] or 0 } elseif at then f.home = { at[1], at[1], at[2], at[3] } else f.home = { "TOP", "TOP", 0, y } end
  f:SetPoint(f.home[1], UIParent, f.home[2], f.home[3], f.home[4])
  f:Hide()
  stackAll[#stackAll + 1] = f; f.stackN = #stackAll
  f:HookScript("OnShow", function() ns.Motion.Fade(f, 0, 0.2); stackSoon() end)
  f:HookScript("OnHide", stackSoon)
  f:HookScript("OnSizeChanged", stackSoon)
  return f
end

---------------------------------------------------------------------------
-- Maîtres de vol appris : le jeu ne les donne que sur une carte des vols ouverte. Elle est lue à ce moment-là et gardée
-- pour le personnage ; un maître n'est « pas appris » que sur un continent dont la carte a déjà été vue.
---------------------------------------------------------------------------
local taxi = { node = {}, name = {}, pos = {}, memo = {} } -- carte des vols ouverte : par case (slot)
local draw -- (repères de la carte, plus bas)
local viewZone -- (carte d'OpenMap : la zone dont les repères sont montrés)
local function flightBook()
  local c = ns.ConfortChar()
  if type(c.vols) ~= "table" then c.vols = { known = {}, seen = {} } end
  return c.vols
end
local function learned(v)
  local b = flightBook()
  if b.known[v[1]] then return true end
  local cont = not v[9] and ns.GuildMapContinentOf and ns.GuildMapContinentOf(v[2])
  if cont and b.seen[cont] then return false end
  return nil
end
-- Reflet-de-Lune a deux maîtres de vol réservés aux druides
local function masterForMe(v)
  if not forMe(v[5]) then return false end
  return not v[9] or (UnitClass and select(2, UnitClass("player"))) == "DRUID"
end
local function readTaxi()
  taxi = { node = {}, name = {}, pos = {}, memo = {}, map = GetTaxiMapID and GetTaxiMapID() }
  local ok, list = pcall((C_TaxiMap and C_TaxiMap.GetAllTaxiNodes) or function() end, taxi.map)
  if not (ok and type(list) == "table") then return end
  local b, here = flightBook(), {}
  for _, n in ipairs(list) do
    if type(n) == "table" and ns.isNum(n.nodeID) and ns.isNum(n.slotIndex) then
      taxi.node[n.slotIndex], taxi.pos[n.slotIndex] = n.nodeID, n.position
      taxi.name[n.slotIndex] = ns.isStr(n.name) and n.name or nil
      here[n.nodeID] = true
      -- état : 0 ici, 1 accessible, 2 hors d'atteinte
      if n.state == 0 then taxi.here = n.slotIndex end
      if n.state == 0 or n.state == 1 then b.known[n.nodeID] = true end
    end
  end
  for _, v in ipairs(D.vols) do
    local cont = here[v[1]] and ns.GuildMapContinentOf and ns.GuildMapContinentOf(v[2])
    if cont then b.seen[cont] = true end
  end
end
ns.ConfortEvent({ "mapLandmarks", "flightRemind", "flightTimes" }, "TAXIMAP_OPENED", function() readTaxi() end)
-- « Nouvelle destination apprise ! » : c'est le maître de vol le plus proche
ns.ConfortEvent({ "mapLandmarks", "flightRemind" }, "UI_INFO_MESSAGE", function(_, _, msg)
  if not (ns.isStr(msg) and ns.isStr(ERR_NEWTAXIPATH) and msg == ERR_NEWTAXIPATH) then return end
  local map = myMap()
  local x, y = myXY(map)
  if not x then return end
  local best, far
  for _, v in ipairs(D.vols) do
    local d = v[2] == map and masterForMe(v) and (v[3] - x) ^ 2 + (v[4] - y) ^ 2
    if d and (not far or d < far) then best, far = v, d end
  end
  if best then flightBook().known[best[1]] = true; draw() end
end)

-- Rappel en arrivant dans une zone (une fois par zone et par connexion)
local reminded = {}
local function remind()
  local map = myMap()
  if not map or reminded[map] or inInstance() or onTaxi() then return end
  local list = {}
  for _, v in ipairs(D.vols) do
    if v[2] == map and masterForMe(v) and learned(v) == false then
      list[#list + 1] = string.format("%s (%d, %d)", L(v[7], v[8]), math.floor(v[3] + 0.5), math.floor(v[4] + 0.5))
    end
  end
  if #list == 0 then return end
  reminded[map] = true
  ns.Notice(ns.Tr("Maître de vol pas encore appris dans cette zone :") .. " " .. table.concat(list, ", "))
end
local remindSoon = false
ns.ConfortEvent("flightRemind", { "ZONE_CHANGED_NEW_AREA", "PLAYER_CONTROL_GAINED" }, function()
  if remindSoon then return end
  remindSoon = true
  C_Timer.After(3, function() remindSoon = false; if ns:ConfortOn("flightRemind") then remind() end end)
end)

---------------------------------------------------------------------------
-- Horaires : les bateaux, zeppelins et trams suivent l'horloge du serveur (millisecondes sur 32 bits, remise à zéro tous
-- les 49,7 jours) et leur boucle a une durée fixe. Leur place se calcule donc sans jamais les avoir vus.
---------------------------------------------------------------------------
local WRAP = 4294967.296
-- Heure du serveur à la fraction de seconde près (le jeu ne donne que des secondes entières : l'écart avec GetTime le
-- plus grand vu est le bon)
local srvOff
local function serverNow()
  local st, gt = GetServerTime and GetServerTime(), now()
  if not ns.isNum(st) then return nil end
  local o = st - gt
  if not srvOff or o > srvOff or o < srvOff - 1.5 then srvOff = o end
  return gt + srvOff
end
local function sinceWrap(at) return at - math.floor((at - 1) / WRAP) * WRAP end
-- Correction de la durée de chaque boucle, apprise en voyant partir ou arriver le transport où tu es monté (19/12/2026 :
-- « le temps restant des transports bug sur une dizaine de secondes »). La boucle connue est juste à quelques
-- millièmes de seconde près ; depuis la dernière remise à zéro de l'horloge, des milliers de boucles ont passé et l'écart
-- s'accumule. Une seule observation suffit à le corriger pour la suite. Commune à tous tes personnages.
local function fixes() local db = ns.db; db.transportFix = type(db.transportFix) == "table" and db.transportFix or {}; return db.transportFix end
local function loopOf(name, run)
  local f = ns.db and type(ns.db.transportFix) == "table" and ns.db.transportFix[name]
  return run[1] + (ns.isNum(f) and f or 0), ns.isNum(f)
end
-- dest = { code du lieu, trajet, arrêt, … } → à quai ?, secondes avant le départ ou l'arrivée, approximatif ?
local function nextRun(dest, at)
  at = at or serverNow()
  if not ns.isNum(at) then return nil end
  local since = sinceWrap(at)
  local best, docked, secs, rough
  for i = 2, #dest, 2 do
    local run = D.trajets[dest[i]]
    local stop = run and run[2 + dest[i + 1]]
    if stop then
      local loop, fixed = loopOf(dest[i], run)
      local stay, into = (stop[2] - stop[1]) % loop, (since - stop[1]) % loop
      local wait = into <= stay and 0 or loop - into
      local leave = into <= stay and stay - into or wait + stay
      -- (le tram a deux rames : celle qui part la première)
      if not best or leave < best then best, docked, secs, rough = leave, into <= stay, into <= stay and stay - into or wait, run[2] >= 20 and not fixed end
    end
  end
  return docked, secs, rough
end
local function runText(dest)
  local docked, secs, rough = nextRun(dest)
  if not secs then return "" end
  return ns.Tr(docked and "part dans" or "arrive dans") .. " " .. (rough and (ns.Tr("environ") .. " ") or "") .. clock(secs), docked
end
local KIND = { bateau = "Bateau", zeppelin = "Zeppelin", tram = "Tram des profondeurs" }

---------------------------------------------------------------------------
-- Livres de bibliothèque : manquant = ni dans tes sacs, ni à la banque, ni déjà rapporté
---------------------------------------------------------------------------
local function missing(b)
  local ok, done = pcall((C_QuestLog and C_QuestLog.IsQuestFlaggedCompleted) or function() end, b[1])
  if ok and done then return false end
  local ok2, n = pcall((C_Item and C_Item.GetItemCount) or function() end, b[2], true)
  return not (ok2 and ns.isNum(n) and n > 0)
end

---------------------------------------------------------------------------
-- Repères sur la carte du monde
---------------------------------------------------------------------------
-- Hauteur des repères : au-dessus des terres explorées, du brouillard et des zones en surbrillance de la carte, sous les
-- quêtes, les points que tu poses et la flèche de ton personnage (ordre de Blizzard_WorldMap.lua de Forever : terres
-- explorées 2002, surbrillance 2009, entrées 2015, quêtes 2200 et plus). Le niveau des terres explorées est seulement lu.
local explored
local function pinLevel()
  if not explored and type(WorldMapFrame.dataProviders) == "table" then
    for dp in pairs(WorldMapFrame.dataProviders) do
      local p = type(dp) == "table" and dp.pin
      if type(p) == "table" and p.RefreshOverlays and p.GetFrameLevel then explored = p break end
    end
  end
  local n = explored and explored:GetFrameLevel()
  -- (carte d'OpenMap à l'écran : au-dessus de son dessin — CarteOpenMap.lua)
  local top = ns.MapBridge and ns.MapBridge.top()
  return math.min(math.max((ns.isNum(n) and n > 0 and n or 2002) + 15, top and top + 1 or 0), 9000)
end
ns.MapPinLevel = pinLevel -- (points de la guilde aussi, GuildMap.lua)
local CLICK = { entree = true, quai = true, passage = true, service = true, livre = true }
local holder
local pins, shown = {}, {}

local function openDungeon(zid)
  if not WFOHubFrame then ns:ShowHub("instances") end
  local h = WFOHubFrame
  if not h then return end
  h.instSel, h.instTab, h.instBoss, h.instQuest, h.bossOff, h.lootOff = zid, "boss", false, false, 0, 0
  if h.scroll and h.scroll.SetVerticalScroll then h.scroll:SetVerticalScroll(0) end
  ns:ShowHub("instances")
  -- La carte du monde reste ouverte (Échap ou sa croix) : fermée par l'addon (HideUIPanel), le gestionnaire de fenêtres
  -- du jeu passait au nom de FORGEVER, et marchand, banque ou courrier ouverts ensuite pouvaient bloquer un clic dans
  -- les sacs (UseContainerItem, rapport d'Aswald Balthazar).
end
-- Un livre de bibliothèque : la page des livres (HubLivres.lua), où chacun se trouve et à qui le rapporter, ce livre
-- amené dans la liste et surligné
local function openBooks(q)
  if not (q and ns.ShowBook and ns.ShowBook(q)) then ns:ShowHub("books") end
end
-- Un raid pas encore ouvert : sa date (seulement pour les raids, l'index des instances est long à construire)
local function notOpen(zid)
  if not (ns.IsRaidInstance and ns.IsRaidInstance(zid) and ns.InstanceOpen) then return nil end
  local ok, open, date = pcall(ns.InstanceOpen, ns, zid)
  return ok and open == false and (date or true) or nil
end

local function fillTip(tt, e)
  local d = e.d
  if e.kind == "service" then return ns._ServiceTip(tt, d) end
  if e.kind == "entree" then
    for i = 4, #d do
      local info, date = ns.INSTANCE_INFO[d[i]], notOpen(d[i])
      local right = date and ns.Tr(date == true and "pas encore ouvert" or ns.OpenDateText(date))
        or (info and (info[1] == info[2] and tostring(info[1]) or (info[1] .. " – " .. info[2]))) or ""
      tt:AddDoubleLine(ns.InstanceName(d[i]), right, 1, 0.82, 0, 0.8, 0.8, 0.85)
    end
    ns.TrAdd(tt, "Clic : boss, butin et quêtes", 0.55, 0.55, 0.6)
  elseif e.kind == "vol" then
    tt:AddLine(L(d[7], d[8]), 1, 0.82, 0)
    ns.TrAdd(tt, "Maître de vol", 0.8, 0.8, 0.85)
    if learned(d) == false then ns.TrAdd(tt, "Pas encore appris", 1, 0.35, 0.3) end
  elseif e.kind == "quai" then
    ns.TrAdd(tt, KIND[d[1]], 1, 0.82, 0)
    if e.other then ns.TrAdd(tt, d[5] == "H" and "Réservé à la Horde" or "Réservé à l'Alliance", 1, 0.36, 0.3) end
    for i = 6, #d do
      local p = D.places[d[i][1]]
      local when, docked = runText(d[i])
      if docked then tt:AddDoubleLine(L(p[3], p[4]), when, 1, 1, 1, 0.4, 1, 0.45) else tt:AddDoubleLine(L(p[3], p[4]), when, 1, 1, 1, 0.8, 0.8, 0.85) end
    end
    ns.TrAdd(tt, "Clic : la carte d'arrivée", 0.55, 0.55, 0.6)
  elseif e.kind == "passage" then
    tt:AddLine(mapName(d[4]) or "?", 1, 0.82, 0)
    ns.TrAdd(tt, "Passage entre deux zones", 0.8, 0.8, 0.85)
    ns.TrAdd(tt, "Clic : ouvrir sa carte", 0.55, 0.55, 0.6)
  elseif e.kind == "livre" then
    tt:AddLine(L(d[6], d[7]), 1, 0.82, 0)
    ns.TrAdd(tt, "Livre de bibliothèque", 0.8, 0.8, 0.85)
    if d[8] ~= "" then tt:AddLine(L(d[8], d[9]), 1, 1, 1, true) end
    ns.TrAdd(tt, side() == "H" and "À rapporter à Owen Thadd, à Fossoyeuse" or "À rapporter à Garion Wendell, à Hurlevent", 0.55, 0.55, 0.6)
    ns.TrAdd(tt, "Clic : ce livre dans la liste des livres", 0.55, 0.55, 0.6)
  elseif e.kind == "ligne" then
    ns.TrAdd(tt, side() == "H" and "Convergence élémentaire" or "Ligne tellurique", 1, 0.82, 0)
    ns.TrAdd(tt, "Les Célestins y rechargent leur pouvoir racial.", 0.8, 0.8, 0.85, true)
  end
end
local function tip(pin)
  GameTooltip:SetOwner(pin, "ANCHOR_RIGHT")
  fillTip(GameTooltip, pin.entry)
  GameTooltip:Show()
end
local function stopTip(pin) if pin.tick then pin.tick:Cancel(); pin.tick = false end end
local function pinEnter(pin)
  if not pin.entry then return end
  tip(pin)
  stopTip(pin)
  -- (un quai : le temps avance tant que la souris reste dessus)
  if pin.entry.kind == "quai" then
    pin.tick = C_Timer.NewTicker(1, function()
      if pin.entry and pin:IsVisible() and GameTooltip:IsOwned(pin) then tip(pin) else stopTip(pin) end
    end)
  end
end
local function pinLeave(pin) stopTip(pin); GameTooltip:Hide() end
local function pinClick(pin)
  local e = pin.entry
  if not e then return end
  local d = e.d
  if e.kind == "service" then return ns._ServiceClick(d) end
  if e.kind == "entree" then
    if #d == 4 then return openDungeon(d[4]) end
    local l = {}
    for i = 4, #d do l[#l + 1] = { d[i], ns.InstanceName(d[i]) } end
    if ns._OpenChoiceMenu then ns._OpenChoiceMenu(pin, l, openDungeon) end
  elseif e.kind == "passage" then openMap(d[4])
  elseif e.kind == "livre" then openBooks(d[1])
  elseif e.kind == "quai" then
    if #d == 6 then return openMap(D.places[d[6][1]][2]) end
    local l = {}
    for i = 6, #d do local p = D.places[d[i][1]]; l[#l + 1] = { p[2], L(p[3], p[4]) } end
    if ns._OpenChoiceMenu then ns._OpenChoiceMenu(pin, l, openMap) end
  end
end
ns._LieuxPinClick = pinClick -- (tests)
-- Clic droit (dézoomer) rendu à la carte. Réglage interdit en combat : il attend alors la fin du combat.
local function passRight()
  for _, p in ipairs(pins) do
    if not p.passes and p.SetPassThroughButtons then p.passes = pcall(p.SetPassThroughButtons, p, "RightButton") end
  end
end
local function newPin()
  local p = CreateFrame("Button", nil, holder)
  p.entry, p.passes, p.tick = false, false, false
  p.tex = p:CreateTexture(nil, "ARTWORK"); p.tex:SetAllPoints()
  p.hl = p:CreateTexture(nil, "HIGHLIGHT"); p.hl:SetAllPoints(); p.hl:SetBlendMode("ADD"); p.hl:SetAlpha(0.35)
  p:RegisterForClicks("LeftButtonUp")
  p:SetScript("OnEnter", pinEnter); p:SetScript("OnLeave", pinLeave); p:SetScript("OnClick", pinClick)
  pins[#pins + 1] = p
  ns.ConfortCalm("lieuxClics", passRight)
  return p
end
local function icon(tex, e)
  local atlas = e.atlas and C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(e.atlas) and e.atlas
  if atlas then tex:SetAtlas(atlas)
  elseif e.kind == "service" then -- (les petits dessins du jeu ; une icône d'objet perd son cadre)
    tex:SetTexture(e.tex)
    if e.tex:find("Icons", 1, true) then tex:SetTexCoord(0.08, 0.92, 0.08, 0.92) else tex:SetTexCoord(0, 1, 0, 1) end
  else tex:SetTexture(MEDIA .. "lieu_" .. e.tex); tex:SetTexCoord(0, 1, 0, 1) end
  local c = not atlas and e.color
  if c then tex:SetVertexColor(c[1], c[2], c[3]) else tex:SetVertexColor(1, 1, 1) end
end

local GOLD, BLUE, RED, GREEN, PALE, VIOLET = { 1, 0.85, 0.4 }, { 0.62, 0.85, 1 }, { 1, 0.36, 0.3 }, { 0.6, 1, 0.62 }, { 0.85, 0.86, 0.9 }, { 0.82, 0.68, 1 }
-- Repères d'une carte, les plus importants d'abord : { kind, x, y (0 à 1), d = ligne de LieuxData, taille, dessin }
local function entries(map)
  local out, info = {}, mapInfo(map)
  local function add(kind, x, y, d, size, tex, color, atlas) out[#out + 1] = { kind = kind, x = x / 100, y = y / 100, d = d, size = size, tex = tex, color = color, atlas = atlas } end
  -- (carte assemblée à l'écran : elle dessine déjà ses maîtres de vol ; le nôtre, dessous, lui faisait une ombre noire —
  -- « supprime l'ombre de maître de vol », 26/12/2026)
  local stitched = ns.MapBridge and ns.MapBridge.on()
  local function on(k) return ns:ConfortOn(k) and not (stitched and (k == "lmFlight" or k == "lmFlightCont")) end
  if info and info.mapType == 2 then -- un continent
    if on("lmFlightCont") and ns.GuildMapProject then
      for _, v in ipairs(D.vols) do
        local x, y
        if masterForMe(v) then x, y = ns:GuildMapProject(v[2], v[3] / 100, v[4] / 100, map) end
        if x and x > 0 and x < 1 and y > 0 and y < 1 then add("vol", x * 100, y * 100, v, 13, "vol", learned(v) == false and RED or BLUE) end
      end
    end
    return out, true
  end
  if on("lmDungeons") then
    for _, d in ipairs(D.entrees) do
      if d[1] == map then
        local dungeon, closed = false, true
        for i = 4, #d do
          if not ns.IsRaidInstance(d[i]) then dungeon, closed = true, false elseif not notOpen(d[i]) then closed = false end
        end
        add("entree", d[2], d[3], d, 24, "porte", GOLD, dungeon and "dungeon" or "raid")
        out[#out].alpha = closed and 0.55 or 1
      end
    end
  end
  if on("lmTransport") then
    -- (ceux de l'autre camp, si demandé : plus pâles, et leur infobulle dit pour qui ils sont)
    local others = on("lmTransportOther")
    for _, d in ipairs(D.quais) do
      if d[2] == map then
        local mine = forMe(d[5])
        if mine or others then
          add("quai", d[3], d[4], d, 20, d[1], GOLD)
          if not mine then out[#out].alpha, out[#out].other = 0.45, true end
        end
      end
    end
  end
  if on("lmFlight") then
    for _, v in ipairs(D.vols) do
      if v[2] == map and masterForMe(v) then add("vol", v[3], v[4], v, 18, "vol", learned(v) == false and RED or BLUE) end
    end
  end
  for _, p in ipairs(ns._MapServices(map)) do
    local size = p.svc == "armes" and 15 or 18
    if p.svc == "recette" then size = math.floor(size * (tonumber(ns:Confort("lmRecipesSize")) or 100) / 100 + 0.5) end
    add("service", p.x, p.y, p, size, ns._ServiceIcon(p))
  end
  if on("mapBooks") then
    for _, b in ipairs(D.livres) do
      if b[3] == map and missing(b) then add("livre", b[4], b[5], b, 18, "livre", GREEN) end
    end
  end
  if on("lmTransitions") then
    for _, d in ipairs(D.passages) do
      if d[1] == map and mapName(d[4]) then add("passage", d[2], d[3], d, 16, "passage", PALE) end
    end
  end
  if on("lmSkyborne") then
    for _, d in ipairs(D.celestins[side()]) do
      if d[1] == map then add("ligne", d[2], d[3], d, 15, "ligne", VIOLET) end
    end
  end
  return out, false
end

-- Place les repères affichés : taille constante à l'écran, quel que soit le zoom ; deux repères au même endroit
-- (l'entrée d'un donjon et un livre) se décalent
local function place()
  if #shown == 0 then return end
  local canvas = WorldMapFrame.ScrollContainer.Child
  local w, h = canvas:GetWidth(), canvas:GetHeight()
  local zoom = WorldMapFrame.GetCanvasScale and WorldMapFrame:GetCanvasScale()
  if not (ns.isNum(zoom) and zoom > 0) then zoom = 1 end
  for i, e in ipairs(shown) do
    local x, y = e.x * w * zoom, e.y * h * zoom
    if not e.free then
      for _ = 1, 4 do
        local hit
        for j = 1, i - 1 do
          local o = shown[j]
          if math.abs(o.px - x) < 13 and math.abs(o.py - y) < 13 then hit = o break end
        end
        if not hit then break end
        x = hit.px + (hit.size + e.size) / 2
      end
    end
    e.px, e.py = x, y
    local p = pins[i]
    p:SetScale(1 / zoom)
    p:ClearAllPoints(); p:SetPoint("CENTER", holder, "TOPLEFT", x, -y)
  end
end

function draw()
  for i = 1, #shown do local p = pins[i]; stopTip(p); p.entry = false; p:Hide() end
  shown = {}
  if not (WorldMapFrame and WorldMapFrame:IsShown() and ns:ConfortOn("mapLandmarks")) then return end
  local canvas = WorldMapFrame.ScrollContainer and WorldMapFrame.ScrollContainer.Child
  local map = WorldMapFrame:GetMapID()
  local w = canvas and canvas:GetWidth()
  if not (ns.isNum(map) and ns.isNum(w) and w > 0) then return end
  if not holder then
    holder = CreateFrame("Frame", nil, canvas)
    holder:SetAllPoints(canvas)
  end
  local list, continent = entries(map)
  -- Carte d'OpenMap à l'écran (« Quêtes et lieux utiles », 26/12/2026) : la carte du jeu dessous n'est plus la zone.
  -- Les repères de la zone au centre de sa vue et de celle où tu es, posés à leur place sur sa carte.
  local bridge = ns.MapBridge
  if bridge and bridge.on() then
    local zones, seen = {}, { [map] = true }
    local okH, here = pcall(function() return C_Map.GetBestMapForUnit("player") end)
    for _, m in ipairs({ bridge.viewMap() or false, okH and here or false }) do
      if ns.isNum(m) and not seen[m] then seen[m] = true; zones[#zones + 1] = m end
    end
    viewZone = zones[1]
    -- (ceux de la carte hôte restent : un continent montré par le jeu garde ses repères de continent)
    for _, m in ipairs(zones) do
      for _, e in ipairs((entries(m))) do
        local x, y = bridge.place(m, e.x, e.y, map)
        if x and y then e.x, e.y = x, y; list[#list + 1] = e end
      end
    end
  else viewZone = nil end
  local level = pinLevel()
  local ux, uy = ns.UserPinOn(map)
  shown = list
  for i, e in ipairs(list) do
    local p = pins[i] or newPin()
    e.free = continent
    -- Sous l'épingle du joueur : pâle, et la souris passe à l'épingle
    e.under = ux ~= nil and not continent and ns.UnderUserPin(ux, uy, e.x, e.y)
    p.entry = e
    p:SetSize(e.size, e.size); p:SetAlpha(e.under and 0.25 or e.alpha or 1)
    p:SetFrameLevel(level + (e.kind == "entree" and 1 or 0))
    icon(p.tex, e); icon(p.hl, e)
    -- Un repère qui ne fait qu'informer laisse tous les clics à la carte
    p:SetMouseClickEnabled(not e.under and CLICK[e.kind] and true or false); p:SetMouseMotionEnabled(not e.under)
    p:Show()
  end
  place()
end

---------------------------------------------------------------------------
-- Bouton FORGEVER sur la carte : un menu avec les options d'affichage de la famille « Carte du monde »
---------------------------------------------------------------------------
local CHECK = "  |TInterface\\AddOns\\FORGEVER\\Media\\mark_check:12:12|t"
local button
local function menuRows()
  local out = {}
  for _, g in ipairs(ns.CONFORT_ROWS) do
    if g.cat == "carte" then
      for _, r in ipairs(g.rows) do
        if r.key and not r.kind and r.key ~= "mapButton" and r.menu ~= false and not (r.hide and r.hide()) and (not r.parent or ns:ConfortOn(r.parent)) then
          out[#out + 1] = r
        end
      end
    end
  end
  return out
end
local function openMenu()
  if not ns._OpenChoiceMenu then return end
  local l = {}
  for _, r in ipairs(menuRows()) do
    local on = ns:Confort(r.key)
    l[#l + 1] = { r.key, (r.parent and "    " or "") .. (on and (r.label .. CHECK) or ("|cff8a8d95" .. r.label .. "|r")) }
  end
  if ns:ConfortOn("lmRecipes") then l[#l + 1] = { "#fav", "|cffffd100" .. ns.Tr("Recettes favorites à trouver…") .. "|r" } end
  l[#l + 1] = { "", "|cffffd100Tous les réglages de la carte…|r" }
  ns._OpenChoiceMenu(button, l, function(key)
    if key == "" then
      ns:ShowSettings("carte")
      return
    end
    if key == "#fav" then ns:ShowRecipeFavSources(); return end
    ns:SetConfort(key, not ns:Confort(key))
    openMenu() -- (reste ouvert : on règle souvent plusieurs repères d'affilée)
  end)
end
-- Sous le menu des étages ou le petit bouton d'un autre addon, s'il y en a un dans ce coin
local function placeButton()
  if not (button and button:IsShown()) then return end
  local box = WorldMapFrame.ScrollContainer
  local left, top = box:GetLeft(), box:GetTop()
  local y = 8
  if ns.isNum(left) and ns.isNum(top) then
    local near = {}
    for _, parent in ipairs({ WorldMapFrame, box }) do
      for _, f in ipairs({ parent:GetChildren() }) do
        if f ~= button and f ~= ns._GatherButton and not (f.IsForbidden and f:IsForbidden()) and f:IsShown() then
          local l, t, w, h = f:GetLeft(), f:GetTop(), f:GetWidth(), f:GetHeight()
          if ns.isNum(l) and ns.isNum(t) and ns.isNum(w) and ns.isNum(h) and h > 8 and h <= 44 and w <= 260 and l - left > -20 and l - left < 36 and top - t > -20 then
            near[#near + 1] = { top - t, h }
          end
        end
      end
    end
    table.sort(near, function(a, b) return a[1] < b[1] end)
    for _, n in ipairs(near) do if n[1] < y + 28 and n[1] + n[2] > y then y = n[1] + n[2] + 4 end end
  end
  button:ClearAllPoints(); button:SetPoint("TOPLEFT", box, "TOPLEFT", 8, -y)
end
local function setupButton()
  local want = ns:ConfortOn("mapButton")
  if not (WorldMapFrame and WorldMapFrame.ScrollContainer) then return end
  if not button then
    if not (want and WorldMapFrame:IsShown()) then return end
    button = CreateFrame("Button", "WFOMapButton", WorldMapFrame.ScrollContainer)
    button:SetSize(26, 26); button:SetFrameStrata("HIGH"); button:SetFrameLevel(510) -- (comme les boutons du jeu sur la carte)
    button.tex = button:CreateTexture(nil, "ARTWORK"); button.tex:SetAllPoints(); button.tex:SetTexture(MEDIA .. "logo")
    button.hl = button:CreateTexture(nil, "HIGHLIGHT"); button.hl:SetAllPoints(); button.hl:SetTexture(MEDIA .. "logo"); button.hl:SetBlendMode("ADD"); button.hl:SetAlpha(0.35)
    button:SetScript("OnClick", openMenu)
    button:SetScript("OnEnter", function(self)
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
      GameTooltip:AddLine("FORGEVER", 1, 0.82, 0)
      ns.TrAdd(GameTooltip, "Clic : choisir les repères de la carte", 0.8, 0.8, 0.85)
      GameTooltip:Show()
    end)
    button:SetScript("OnLeave", function() GameTooltip:Hide() end)
    ns._MapButton = button -- (Recoltes.lua range le sien à côté)
  end
  button:SetShown(want)
  placeButton()
  -- (les autres addons posent parfois leur bouton un instant après l'ouverture)
  if want then C_Timer.After(0.2, placeButton) end
end

local hooked = false
local function hookMap()
  if hooked or not (WorldMapFrame and WorldMapFrame.ScrollContainer) then return end
  hooked = true
  WorldMapFrame:HookScript("OnShow", function() draw(); setupButton() end)
  WorldMapFrame:HookScript("OnHide", function() if button and button:IsShown() and ns._CloseChoiceMenu then ns._CloseChoiceMenu() end end)
  hooksecurefunc(WorldMapFrame, "OnMapChanged", function() draw() end)
  hooksecurefunc(WorldMapFrame, "OnCanvasScaleChanged", function() place() end)
  if ns.MapBridge then
    ns.MapBridge.onChange(function() draw() end)
    -- (sa vue glisse : on redessine seulement quand la zone au centre change)
    ns.MapBridge.onView(function() if WorldMapFrame:IsShown() and ns.MapBridge.viewMap() ~= viewZone then draw() end end)
  end
end
ns.ConfortWhen({ "mapLandmarks", "lmDungeons", "lmFlight", "lmFlightCont", "lmTransport", "lmTransportOther", "lmTransitions", "mapBooks", "lmSkyborne", "lmTrainers", "lmProfs", "lmRecipes", "lmBank", "lmHunter", "lmRepair" }, function(on)
  if on then hookMap() end
  draw()
end)
ns.ConfortWhen("mapButton", function(on) if on then hookMap() end; setupButton() end)
-- Épingle du joueur posée, déplacée ou retirée : les repères dessous pâlissent ou reviennent
ns.ConfortEvent("mapLandmarks", "USER_WAYPOINT_UPDATED", function() if WorldMapFrame and WorldMapFrame:IsShown() then draw() end end)
ns.ConfortEvent({ "mapLandmarks", "mapButton" }, "ADDON_LOADED", function(_, name) if name == "Blizzard_WorldMap" then hookMap() end end)

---------------------------------------------------------------------------
-- Temps de vol. Les montures volent à 30 mètres par seconde exactement : 22 vols chronométrés en jeu tombent à moins
-- d'une demi-seconde de la longueur du chemin divisée par 30 (11/12/2026 ; avant, 3 secondes de trop pour le décollage).
-- Un tronçon qui manque à nos données est estimé, puis corrigé par tes propres vols.
---------------------------------------------------------------------------
local SPEED = 30
local trip, flightWin, flightTick = nil, nil, nil
local function flightDB()
  local db = ns.db
  if type(db.confortVols) ~= "table" then db.confortVols = { t = {} } end
  -- (k corrigeait aussi les trajets connus, 3 secondes trop longs : il repart de 1 et ne sert plus qu'aux estimations)
  if db.confortVols.v ~= 2 then db.confortVols.k, db.confortVols.v = 1, 2 end
  return db.confortVols
end
local function legLength(a, b) -- entre deux cases voisines de la carte des vols
  local path = D.chemins[taxi.node[a] or 0]
  local len = path and path[taxi.node[b] or 0]
  if len then return len, true end
  local p, q = taxi.pos[a], taxi.pos[b]
  if not (type(p) == "table" and type(q) == "table" and ns.isNum(p.x) and ns.isNum(q.x) and ns.isNum(p.y) and ns.isNum(q.y)) then return nil end
  local w, h = mapSize(taxi.map)
  return 1.25 * math.sqrt(((p.x - q.x) * w) ^ 2 + ((p.y - q.y) * h) ^ 2) -- (un vol n'est jamais tout droit)
end
-- Trajet vers une case : { key, name, secs, exact (pas une estimation), base (calcul sans correction) }, ou rien si on ne sait pas
local function flightTo(slot)
  if not (ns.isNum(slot) and taxi.here and taxi.node[slot]) or slot == taxi.here then return nil end
  if taxi.memo[slot] then return taxi.memo[slot] end
  local db = flightDB()
  local r = { key = taxi.node[taxi.here] .. ">" .. taxi.node[slot], name = taxi.name[slot] }
  local ok, n = pcall(GetNumRoutes or function() end, slot)
  n = ok and ns.isNum(n) and n or 0
  local sum, stops, known = 0, {}, true
  if n > 0 and TaxiGetNodeSlot then
    for i = 1, n do
      local ok2, a = pcall(TaxiGetNodeSlot, slot, i, true)
      local ok3, b = pcall(TaxiGetNodeSlot, slot, i, false)
      local len, sure
      if ok2 and ok3 then len, sure = legLength(a, b) end
      if not len then sum = nil break end
      known = known and sure or false
      sum = sum + len / SPEED
      stops[i] = { name = taxi.name[b], secs = sum }
    end
  else
    local len, sure = legLength(taxi.here, slot)
    sum, known = len and len / SPEED, sure or false
  end
  r.base, r.stops = sum, sum and stops[1] and stops or nil -- (étapes : les maîtres de vol survolés, l'arrivée en dernier)
  -- Ton propre vol ne sert que si le calcul manque, ou s'il en est loin (le jeu a changé le trajet)
  local mine = ns.isNum(db.t[r.key]) and db.t[r.key]
  r.known = sum ~= nil and known
  if mine and (not r.known or math.abs(mine - sum) > 3) then r.secs, r.exact = mine, true
  else r.secs, r.exact = sum and (known and sum or sum * db.k), r.known end
  taxi.memo[slot] = r
  return r
end
local function flightTip(slot)
  if not ns:ConfortOn("flightTimes") then return end
  local r = flightTo(slot)
  if not (r and r.secs) then return end
  GameTooltip:AddLine(ns.Tr("Temps de vol :") .. " " .. (r.exact and "" or (ns.Tr("environ") .. " ")) .. clock(r.secs), 0.6, 0.85, 1)
  GameTooltip:Show()
end

-- Bouton rouge du jeu (« demander l'arrêt », près des barres) : en vol, il est dans notre fenêtre. Rendu invisible et
-- sans clic, jamais caché : le cacher lancerait depuis l'addon la mise en page des barres du jeu.
local gameStopOff = false
local function gameStop(off)
  local b = rawget(_G, "MainMenuBarVehicleLeaveButton")
  if off == gameStopOff or type(b) ~= "table" or (off and b.isInEditMode) then return end
  if not calm() and b.IsProtected and b:IsProtected() then return end -- (repris à la demi-seconde suivante)
  gameStopOff = off
  b:SetAlpha(off and 0 or 1); b:EnableMouse(not off)
end

local function endTrip(keep)
  gameStop(false)
  if flightTick then flightTick:Cancel(); flightTick = nil end
  if flightWin then flightWin:Hide() end
  local c = ns.ConfortChar()
  if not (trip == nil and type(c.vol) == "table" and c.vol.gone) then c.vol = nil end -- (un vol mis de côté reste)
  local r = trip
  trip = nil
  if not (keep and r and r.t0 and r.key) or r.cut then return end
  local took, db = now() - r.t0, flightDB()
  if took < 5 then return end
  -- Un vol interrompu ou une durée invraisemblable ne compte pas. Trajet estimé (un tronçon manque à nos données) : il
  -- peut être loin du compte, ton vol est gardé jusqu'à trois fois l'estimation (Orgrimmar → Gadgetzan, 18/12/2026 :
  -- refusé à chaque vol, le compte à rebours finissait sur « bientôt » bien avant l'arrivée)
  local ratio = r.base and took / r.base
  if ratio and (ratio < (r.known and 0.6 or 0.33) or ratio > (r.known and 1.6 or 3)) then return end
  -- (un vol déjà mesuré et très différent : le nouveau remplace l'ancien au lieu d'en faire la moyenne)
  local old = db.t[r.key]
  db.t[r.key] = math.floor(((old and math.abs(old - took) < 0.2 * took) and (old + took) / 2 or took) * 10 + 0.5) / 10
  if ratio and not r.known and ratio >= 0.6 and ratio <= 1.6 then db.k = math.floor((0.8 * db.k + 0.2 * ratio) * 1000 + 0.5) / 1000 end
end
-- Prochain maître de vol du trajet après ce temps de vol : nom, secondes depuis le départ, vrai si c'est l'arrivée (rien si
-- le trajet est inconnu)
local function nextStop(r, gone)
  if not (r.stops and r.secs and r.base) then return nil end
  for i, s in ipairs(r.stops) do
    local t = s.secs * r.secs / r.base
    if t > gone + 1 then return s.name, t, i == #r.stops end
  end
  return r.name, r.secs, true
end
local function city(name) return name:match("^(.-),") or name end -- (« Gadgetzan, Tanaris » : la ville)
-- Où tu te poses, et quand : l'arrivée, ou l'étape suivante si tu as demandé l'arrêt ; exact : pas une estimation
local function landing(r)
  if r.cut then
    local name, t = nextStop(r, r.cutAt or 0)
    return name, t, r.exact
  end
  return r.name, r.secs, r.exact
end
local function about(exact, s) return (exact and "" or "~ ") .. clock(s) end

local function flightWinTip(w)
  local r = trip
  if not (r and r.t0) then return end
  local _, secs, exact = landing(r)
  GameTooltip:SetOwner(w, "ANCHOR_BOTTOM") -- (la ville et l'heure d'arrivée sont déjà dans la fenêtre)
  if not r.cut and r.stops and #r.stops > 1 and r.secs and r.base then
    ns.TrAdd(GameTooltip, "Arrêts du trajet", 1, 0.82, 0)
    local gone = now() - r.t0
    for _, s in ipairs(r.stops) do
      local t = s.secs * r.secs / r.base
      local c = t > gone + 1 and 1 or 0.5
      GameTooltip:AddDoubleLine(s.name or "?", c == 1 and about(r.exact, t - gone) or ns.Tr("passé"), c, c, c, c, c, c)
    end
  end
  if secs and not exact then ns.TrAdd(GameTooltip, "Durée estimée : elle s'affine à chaque vol.", 1, 1, 1, true) end
  ns.TrAdd(GameTooltip, "Glisser : déplacer", 0.7, 0.72, 0.78)
  GameTooltip:Show()
end
local function stopTip(b)
  local r = trip
  if not (r and r.t0) then return end
  GameTooltip:SetOwner(b, "ANCHOR_BOTTOM")
  ns.TrAdd(GameTooltip, "Demander l'arrêt", 1, 0.82, 0)
  local name = nextStop(r, now() - r.t0)
  if name then GameTooltip:AddLine(ns.Tr("Tu te poses ici :") .. " " .. name, 1, 1, 1, true)
  else ns.TrAdd(GameTooltip, "Tu te poses au prochain maître de vol du trajet.", 1, 1, 1, true) end
  GameTooltip:Show()
end
-- Petit bouton carré d'une fenêtre à l'écran : un dessin (Media\\bouton_…) aux couleurs du thème
local function iconButton(parent, icon, size)
  local b = CreateFrame("Button", nil, parent)
  b:SetSize(size, size); b.hover, b.Tip = false, false
  b.box = ns.Theme and ns.Theme.box(b, "BACKGROUND", 5) or nil
  b.tex = b:CreateTexture(nil, "ARTWORK"); b.tex:SetPoint("CENTER"); b.tex:SetSize(math.floor(size * 0.56), math.floor(size * 0.56))
  function b:Icon(name) self.tex:SetTexture("Interface\\AddOns\\FORGEVER\\Media\\bouton_" .. name) end
  function b:Paint()
    local s, a = skin(), accent()
    local c = self.hover and a or s.text
    if self.box then self.box:SetColors(self.hover and s.hover or s.row or s.bg, self.hover and a or s.border) end
    self.tex:SetVertexColor(c[1], c[2], c[3])
  end
  b:Icon(icon); b:Paint()
  b:SetScript("OnEnter", function(self) self.hover = true; self:Paint(); if self.Tip then self:Tip() end end)
  b:SetScript("OnLeave", function(self) self.hover = false; self:Paint(); GameTooltip:Hide() end)
  return b
end

ns.FlightLearned, ns.ConfortWindow, ns.ConfortText, ns.ConfortFont, ns.ConfortIconButton = learned, window, fs, gameFont, iconButton -- (compteur de farm)

-- Fenêtre du vol : la ville et sa zone, l'heure d'arrivée, le temps qui reste, la progression avec un trait par arrêt ; dessous,
-- le prochain arrêt possible, dans combien de temps, et le bouton qui t'y pose (demandé le 11/12/2026).
-- Sa largeur suit les noms : « Chapelle de l'Espoir de Lumière » se lit en entier.
local FLIGHT_W, FLIGHT_MAX, FLIGHT_H, FLIGHT_ROW = 230, 480, 60, 28
local function fitFlight(w)
  local function wide(t)
    local ok, n = pcall(t.GetUnboundedStringWidth or t.GetStringWidth, t)
    return ok and ns.isNum(n) and n or 0
  end
  -- (marge ; texte, espace, temps ; marge) et (marge ; arrêt, espace, temps, espace, bouton ; marge)
  local width = 11 + math.max(wide(w.title), wide(w.sub)) + 16 + math.max(wide(w.right), 44) + 11
  if w.row then width = math.max(width, 11 + wide(w.next) + (w.stop:IsShown() and 14 + wide(w.nextIn) + 8 + 22 or 0) + 11) end
  if w.alone then width = 11 + math.max(wide(w.title), wide(w.sub)) + 16 + 22 + 11 end
  width = math.ceil(math.max(FLIGHT_W, math.min(FLIGHT_MAX, width)) / 2) * 2
  if width ~= w.fit then w.fit = width; w:SetWidth(width) end
end
local function buildFlight()
  local w = window("vol", FLIGHT_W, FLIGHT_H, -120)
  w.row, w.alone = false, false
  local b = iconButton(w, "atterrir", 22)
  b:SetScript("OnClick", function() TaxiRequestEarlyLanding() end) -- (la suite : voir l'écoute de cette demande, plus bas)
  b.Tip = stopTip
  w.stop = b
  gameFont(w.right, 18)
  w.right:ClearAllPoints(); w.right:SetPoint("TOPRIGHT", -11, -15)
  w.nextIn = fs(w, "medium", 13); w.nextIn:SetPoint("RIGHT", b, "LEFT", -8, 0); w.nextIn:SetJustifyH("RIGHT")
  w.next = fs(w, "regular", 12); w.next:SetPoint("LEFT", w, "TOPLEFT", 11, -70)
  w.title:ClearAllPoints(); w.title:SetPoint("TOPLEFT", 11, -10); w.title:SetPoint("RIGHT", w.right, "LEFT", -8, 0)
  w.sub = fs(w, "regular", 12); w.sub:SetPoint("TOPLEFT", w.title, "BOTTOMLEFT", 0, -3); w.sub:SetPoint("RIGHT", w.right, "LEFT", -8, 0)
  local p = CreateFrame("StatusBar", nil, w)
  p:SetPoint("TOPLEFT", 11, -49); p:SetPoint("TOPRIGHT", -11, -49); p:SetHeight(3)
  p:SetStatusBarTexture("Interface\\Buttons\\WHITE8x8"); p:SetMinMaxValues(0, 1)
  p.bg = p:CreateTexture(nil, "BACKGROUND"); p.bg:SetAllPoints(); p.bg:SetColorTexture(1, 1, 1, 0.08)
  w.bar, w.ticks = p, {}
  w:SetScript("OnEnter", flightWinTip); w:SetScript("OnLeave", function() GameTooltip:Hide() end)
  return w
end
-- Un trait par arrêt sur la barre : passé, il s'éteint ; le prochain est le plus clair
local function drawTicks(w, r, gone)
  local n = (not r.cut and r.stops and r.secs and r.base) and #r.stops - 1 or 0
  local first = true
  for i = 1, math.max(n, #w.ticks) do
    local k = w.ticks[i]
    if i <= n and not k then
      k = w.bar:CreateTexture(nil, "OVERLAY"); k:SetSize(2, 9); w.ticks[i] = k
    end
    if k then k:SetShown(i <= n) end
    if i <= n then
      local part = r.stops[i].secs / r.base
      local ahead = part * r.secs > gone + 1
      local m = skin().text
      k:SetColorTexture(m[1], m[2], m[3], not ahead and 0.25 or first and 1 or 0.55)
      if ahead then first = false end
      k:ClearAllPoints(); k:SetPoint("CENTER", w.bar, "LEFT", part * (w.fit - 22), 0)
    end
  end
end
-- La ligne du dessous : où le bouton te pose, et dans combien de temps. Trajet inconnu (alone) : ni durée ni arrêt à montrer,
-- le bouton vient à droite de la seule ligne qui reste.
local function drawNext(w, r, gone)
  local can, name, t, last = TaxiRequestEarlyLanding ~= nil and not r.cut, nextStop(r, gone)
  local s = skin()
  w.alone, w.row = can and not r.secs, can and r.secs ~= nil
  w.next:SetShown(w.row); w.nextIn:SetShown(w.row and name ~= nil and not last); w.stop:SetShown(can and not last)
  w.stop:ClearAllPoints(); w.stop:SetPoint("TOPRIGHT", -11, w.alone and -15 or -59)
  w:SetHeight(w.alone and 52 or FLIGHT_H + (w.row and FLIGHT_ROW or 0))
  if not can then return end
  w.stop:Paint()
  local line = w.alone and w.sub or w.next
  line:SetTextColor(s.text[1], s.text[2], s.text[3])
  if not name then line:SetText("Arrêt possible en route")
  elseif last then
    line:SetText(#r.stops > 1 and "Plus d'arrêt avant l'arrivée" or "Vol direct, sans arrêt"); line:SetTextColor(s.muted[1], s.muted[2], s.muted[3])
  else
    local function h(v) return math.floor(v * 255) end
    raw(line, string.format("|cff%02x%02x%02x%s|r %s", h(s.muted[1]), h(s.muted[2]), h(s.muted[3]), ns.Tr("Prochain arrêt :"), city(name)))
    w.nextIn:SetText(about(r.exact, t - gone)); w.nextIn:SetTextColor(s.text[1], s.text[2], s.text[3])
  end
end
-- Parti en champ de bataille (ou en donjon) en plein vol : le vol est mis de côté, le jeu t'y remet au retour et le
-- compte reprend où il en était (18/12/2026 : « après le bg, plus de temps de vol ni d'arrêt possible »)
local function pauseTrip()
  local r = trip
  gameStop(false)
  if flightTick then flightTick:Cancel(); flightTick = nil end
  if flightWin then flightWin:Hide() end
  trip = nil
  if not (r and r.t0) then return end
  r.gone, r.t0 = now() - r.t0, nil
  ns.ConfortChar().vol = r
end
local function flightStep()
  if not trip then return endTrip(false) end
  if not onTaxi() then
    if inInstance() then return pauseTrip() end
    return endTrip(true)
  end
  flightWin = flightWin or buildFlight()
  local w, a, m = flightWin, accent(), skin().text
  local name, secs, exact = landing(trip)
  local gone = now() - trip.t0
  w:Paint(); w.sub:SetTextColor(m[1], m[2], m[3])
  -- « Thunder Bluff, Mulgore », et l'heure d'arrivée dessous
  if name then raw(w.title, name) else w.title:SetText(trip.cut and "Prochain maître de vol" or "En vol") end
  if secs and secs > gone then raw(w.sub, ns.Tr(trip.cut and "Arrêt demandé, arrivée vers" or "Arrivée vers") .. " " .. date("%H:%M", time() + math.floor(secs - gone)))
  else w.sub:SetText(trip.cut and "Arrêt demandé" or "") end
  w.right:SetText(not secs and "" or secs > gone and about(exact, secs - gone) or "bientôt")
  w.bar:SetShown(secs ~= nil)
  w.bar:SetStatusBarColor(a[1], a[2], a[3]); w.bar:SetValue(secs and math.max(0, math.min(1, gone / secs)) or 0)
  drawNext(w, trip, gone)
  w:Show()
  fitFlight(w); drawTicks(w, trip, gone)
  if TaxiRequestEarlyLanding then gameStop(true) end
end
-- Un vol suivi : gardé avec le personnage, pour reprendre le compte après un /reload
local function follow(r)
  trip = r
  ns.ConfortChar().vol = r
  flightStep()
  if trip and not flightTick then flightTick = C_Timer.NewTicker(0.5, flightStep) end
end
-- Déjà en vol (après un /reload, ou l'option remise en route) : le trajet noté au départ, sinon un vol sans durée connue
local function resume()
  local r = ns.ConfortChar().vol
  local paused = type(r) == "table" and ns.isNum(r.gone) and r.gone or nil
  -- (revenu sans être remis en vol : le vol mis de côté est fini)
  if paused and not onTaxi() and not inInstance() then ns.ConfortChar().vol = nil return end
  if trip and trip.t0 or not onTaxi() then return end
  if paused then
    r.gone, r.t0 = nil, now() - paused
    r.at = time() - paused -- (un /reload ensuite repart du bon moment)
    return follow(r)
  end
  local gone = type(r) == "table" and ns.isNum(r.at) and time() - r.at
  if not gone or gone < 0 or gone > (r.secs or 600) * 1.6 then r, gone = { at = time() }, 0 end
  r.t0 = now() - gone
  follow(r)
end
-- Le vol commence quand le jeu prend les commandes ; on vérifie un instant plus tard que c'est bien un vol
local function takeOff()
  if trip and trip.t0 then return end
  if trip and now() - trip.asked > 10 then trip = nil end
  -- (vol offert par un dialogue : pas de destination connue, mais le bouton d'arrêt sert quand même)
  local t0, at, asked = now(), time(), trip
  C_Timer.After(0.5, function()
    if trip ~= asked or not onTaxi() or not ns:ConfortOn("flightTimes") then return end
    local r = asked or {}
    r.t0, r.at = t0, at
    follow(r)
  end)
end
ns.ConfortEvent("flightTimes", { "PLAYER_CONTROL_LOST", "PLAYER_CONTROL_GAINED", "PLAYER_ENTERING_WORLD" }, function(event)
  if event == "PLAYER_CONTROL_LOST" then return takeOff() end
  if trip and trip.t0 and not onTaxi() then
    if event == "PLAYER_ENTERING_WORLD" and inInstance() then pauseTrip() else endTrip(event == "PLAYER_CONTROL_GAINED") end
  end
  if event == "PLAYER_ENTERING_WORLD" then C_Timer.After(1, function() if ns:ConfortOn("flightTimes") then resume() end end) end
end)

local taxiHooked, pinHooked = false, false
local function hookFlightMap()
  local m = FlightMap_FlightPointPinMixin
  if pinHooked or type(m) ~= "table" or not m.OnMouseEnter then return end
  pinHooked = true
  hooksecurefunc(m, "OnMouseEnter", function(pin) local n = type(pin.taxiNodeData) == "table" and pin.taxiNodeData; if n then flightTip(n.slotIndex) end end)
end
ns.ConfortWhen("flightTimes", function(on)
  if not on then trip = nil; return endTrip(false) end
  if not taxiHooked then
    taxiHooked = true
    if TakeTaxiNode then
      hooksecurefunc("TakeTaxiNode", function(slot)
        local r = ns:ConfortOn("flightTimes") and flightTo(slot)
        trip = r and { key = r.key, name = r.name, secs = r.secs, exact = r.exact, known = r.known, base = r.base, stops = r.stops, asked = now() } or nil
      end)
    end
    -- Arrêt demandé en route (notre bouton, ou celui du jeu) : ce vol-là ne sert pas de mesure
    if TaxiRequestEarlyLanding then
      hooksecurefunc("TaxiRequestEarlyLanding", function()
        if not (trip and trip.t0) or trip.cut then return end
        trip.cut, trip.cutAt = true, now() - trip.t0
        if flightWin and flightWin.stop:IsMouseOver() then GameTooltip:Hide() end -- (le bouton s'en va avec sa ligne)
        flightStep()
      end)
    end
    if TaxiNodeOnButtonEnter then hooksecurefunc("TaxiNodeOnButtonEnter", function(b) if b and b.GetID then flightTip(b:GetID()) end end) end
  end
  hookFlightMap(); resume()
end)
ns.ConfortEvent("flightTimes", "ADDON_LOADED", function(_, name) if name == "Blizzard_FlightMap" then hookFlightMap() end end)

---------------------------------------------------------------------------
-- Tout près : quai où tu attends, livre de bibliothèque. Une vérification par seconde, seulement dans une zone qui a
-- un quai ou un livre qui te manque.
---------------------------------------------------------------------------
local DOCK_IN, DOCK_OUT, BOOK_IN, BOOK_OUT = 100, 130, 120, 250 -- mètres
local near = { docks = {}, books = {} }
local dock, dockClosed, dockWin, bookWin, nearTick
local told = {} -- livres déjà signalés depuis que tu es dans le coin

-- Une ligne par destination, de l'allure de la fenêtre du vol : où tu vas, la durée de la traversée, le temps qui reste en
-- grand et une jauge. À quai (vert) elle se vide jusqu'au départ, sinon elle se remplit jusqu'à l'arrivée.
local ROW, READY, HURRY = 46, { 0.4, 1, 0.45 }, { 1, 0.55, 0.2 }
local function dockRow(w, k)
  local r = CreateFrame("Frame", nil, w)
  r:SetPoint("TOPLEFT", 11, -10 - (k - 1) * ROW); r:SetPoint("TOPRIGHT", -11, -10 - (k - 1) * ROW); r:SetHeight(ROW - 10)
  r.icon = r:CreateTexture(nil, "ARTWORK"); r.icon:SetSize(26, 26); r.icon:SetPoint("LEFT", 0, 2)
  r.state = fs(r, "regular", 12); r.state:SetPoint("TOPRIGHT", -20, 0); r.state:SetJustifyH("RIGHT")
  r.time = fs(r, "bold", 18); r.time:SetPoint("TOPRIGHT", r.state, "BOTTOMRIGHT", 0, -1); r.time:SetJustifyH("RIGHT")
  r.name = fs(r, "bold", 14); r.name:SetPoint("TOPLEFT", 34, -1)
  r.sub = fs(r, "regular", 11); r.sub:SetPoint("TOPLEFT", r.name, "BOTTOMLEFT", 0, -3)
  r.bar = CreateFrame("StatusBar", nil, r)
  r.bar:SetPoint("BOTTOMLEFT", 0, -3); r.bar:SetPoint("BOTTOMRIGHT", 0, -3); r.bar:SetHeight(3)
  r.bar:SetStatusBarTexture("Interface\\Buttons\\WHITE8x8"); r.bar:SetMinMaxValues(0, 1)
  r.bar.bg = r.bar:CreateTexture(nil, "BACKGROUND"); r.bar.bg:SetAllPoints(); r.bar.bg:SetColorTexture(1, 1, 1, 0.08)
  return r
end
-- Durée de la traversée jusqu'à la i-ème destination du quai : les arrêts d'une même ligne se suivent
local function crossing(d, i)
  local run, hop = D.trajets[d[i][2]], 1
  for j = 6, i - 1 do if d[j][2] == d[i][2] then hop = hop + 1 end end
  local n = #run - 2
  local from, to = run[2 + d[i][3]], run[2 + (d[i][3] - 1 + hop) % n + 1]
  return (to[1] - from[2]) % run[1], (from[2] - from[1]) % run[1], run[1]
end
local function wide(t)
  local ok, n = pcall(t.GetUnboundedStringWidth or t.GetStringWidth, t)
  return ok and ns.isNum(n) and n or 0
end
local function showDock(d)
  dock = d
  if not d then if dockWin then dockWin:Hide() end return end
  if not dockWin then
    dockWin = window("quai", 260, 56, -170, function() dockClosed = dock; dockWin:Hide() end)
    dockWin.rows = {}
    dockWin.title:Hide(); dockWin.right:Hide()
    dockWin.close:SetFrameLevel((dockWin:GetFrameLevel() or 1) + 5)
  end
  local s, a, left, right = skin(), accent(), 0, 0
  dockWin.close.t:SetTextColor(s.muted[1], s.muted[2], s.muted[3])
  for k = 1, math.max(#d - 5, #dockWin.rows) do
    local dest, r = d[k + 5], dockWin.rows[k]
    if dest then
      if not r then r = dockRow(dockWin, k); dockWin.rows[k] = r end
      local p = D.places[dest[1]]
      local docked, secs, rough = nextRun(dest)
      local sail, stay, loop = crossing(d, k + 5)
      local info = C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(p[2])
      local zone, city = info and ns.isStr(info.name) and info.name or nil, L(p[3], p[4])
      r.icon:SetTexture(MEDIA .. "lieu_" .. d[1]); r.icon:SetVertexColor(GOLD[1], GOLD[2], GOLD[3])
      raw(r.name, ns.FrEn("Vers ", "To ") .. city); r.name:SetTextColor(a[1], a[2], a[3])
      raw(r.sub, (zone and zone ~= city and zone .. " · " or "") .. ns.FrEn("trajet ", "trip ") .. clock(sail)); r.sub:SetTextColor(s.muted[1], s.muted[2], s.muted[3])
      r.time:SetText(secs and ((rough and "~ " or "") .. clock(secs)) or "")
      local c = docked and (secs <= 10 and HURRY or READY) or s.text
      r.time:SetTextColor(c[1], c[2], c[3])
      r.state:SetText(docked and "Départ dans" or "Arrivée dans")
      r.state:SetTextColor(docked and c[1] or s.muted[1], docked and c[2] or s.muted[2], docked and c[3] or s.muted[3])
      local b = docked and c or a
      r.bar:SetStatusBarColor(b[1], b[2], b[3])
      r.bar:SetValue(not secs and 0 or docked and math.min(1, secs / math.max(1, stay)) or math.max(0, 1 - secs / math.max(1, loop - stay)))
      left, right = math.max(left, wide(r.name), wide(r.sub)), math.max(right, wide(r.time) + 20, wide(r.state) + 20)
      r:Show()
    elseif r then r:Hide() end
  end
  local w = math.ceil(math.max(240, math.min(460, 22 + 34 + left + 18 + right)) / 2) * 2
  if w ~= dockWin.fit then dockWin.fit = w; dockWin:SetWidth(w) end
  dockWin:SetHeight(10 + (#d - 5) * ROW)
  dockWin:Show()
end


local function hideBook() if bookWin then bookWin.book = false; bookWin:Hide() end end
local function textButton(parent, label, onClick)
  local b = CreateFrame("Button", nil, parent)
  b.t = fs(b, "medium", 11); b.t:SetPoint("LEFT"); b.t:SetText(label)
  local w = b.t:GetStringWidth()
  b:SetSize((ns.isNum(w) and w or 90) + 4, 18)
  local function color(hover) local a, s = accent(), skin(); local c = hover and a or s.muted; b.t:SetTextColor(c[1], c[2], c[3]) end
  color(false)
  b:SetScript("OnEnter", function() color(true) end); b:SetScript("OnLeave", function() color(false) end)
  b:SetScript("OnClick", onClick)
  return b
end
local function showBook(b)
  if not bookWin then
    bookWin = window("livre", 300, 82, -220, hideBook)
    bookWin.name = fs(bookWin, "medium", 12); bookWin.name:SetPoint("TOPLEFT", 10, -28); bookWin.name:SetPoint("TOPRIGHT", -10, -28)
    bookWin.where = fs(bookWin, "regular", 11); bookWin.where:SetPoint("TOPLEFT", 10, -44); bookWin.where:SetPoint("TOPRIGHT", -10, -44)
    bookWin.map = textButton(bookWin, "Voir sur la carte", function()
      local k = bookWin.book
      if not k then return end
      ns.GoTo(k[3], k[4], k[5], L(k[6], k[7]), true)
    end)
    bookWin.map:SetPoint("BOTTOMLEFT", 10, 6)
    bookWin.later = textButton(bookWin, "Pas d'alerte pendant 30 minutes", function() ns.ConfortChar().livrePause = time() + 1800; hideBook() end)
    bookWin.later:SetPoint("BOTTOMRIGHT", -8, 6)
  end
  local s = skin()
  bookWin.book = b
  bookWin:Paint()
  bookWin.title:SetText("Livre de bibliothèque tout près"); bookWin.right:SetText("")
  raw(bookWin.name, L(b[6], b[7])); bookWin.name:SetTextColor(s.text[1], s.text[2], s.text[3])
  raw(bookWin.where, L(b[8], b[9])); bookWin.where:SetTextColor(s.muted[1], s.muted[2], s.muted[3])
  bookWin:Show()
  C_Timer.After(20, function() if bookWin.book == b then hideBook() end end)
end

-- Départ ou arrivée vus de tes yeux (kind = 2 : départ, 1 : arrivée) au quai d, à l'heure at du serveur : la boucle du
-- trajet qui devait partir ou arriver à ce moment-là est corrigée
local function observe(d, kind, at)
  local since = sinceWrap(at)
  local pick, gap, n
  for i = 6, #d do
    local name, k = d[i][2], d[i][3]
    local run = D.trajets[name]
    local stop = run and run[2 + k]
    if stop then
      local loop = loopOf(name, run)
      local delta = (since - stop[kind]) % loop
      if delta > loop / 2 then delta = delta - loop end
      local loops = math.floor((since - stop[kind]) / loop + 0.5)
      if math.abs(delta) <= math.max(run[2], 10) + 10 and loops >= 50 and (not gap or math.abs(delta) < math.abs(gap)) then pick, gap, n = name, delta, loops end
    end
  end
  if not pick then return false end
  local f = fixes()
  local v = (ns.isNum(f[pick]) and f[pick] or 0) + gap / n
  f[pick] = math.max(-0.02, math.min(0.02, math.floor(v * 1e6 + 0.5) / 1e6))
  return pick, gap
end
-- Toi sur le bateau : immobile, puis emporté sans bouger toi-même = il part ; emporté, puis immobile à un quai = il arrive.
-- Gardé seulement après un vrai trajet (emporté au moins 5 secondes et 40 mètres), pour ne rien apprendre d'une poussée.
local ride = {}
local function selfMoving() return (IsPlayerMoving and IsPlayerMoving()) or (IsFalling and IsFalling()) or onTaxi() or false end
local function watchRide(x, y, here)
  local t, mx, my = now(), x / 100 * near.w, y / 100 * near.h
  local me = selfMoving() and true or false
  if ride.map == near.map and ride.x and not me and not ride.me then
    local moved = math.sqrt((mx - ride.x) ^ 2 + (my - ride.y) ^ 2)
    local mid = serverNow()
    mid = mid and mid - (t - ride.t) / 2
    if moved < 0.3 then
      if ride.carried >= 5 and ride.far >= 40 and here and mid then observe(here, 1, mid) end
      ride.still, ride.carried, ride.far, ride.leave = ride.still + 1, 0, 0, nil
    elseif moved >= 0.6 then
      if ride.still >= 2 and ride.dock and mid then ride.leave = { ride.dock, mid } end
      ride.still, ride.carried, ride.far = 0, ride.carried + 1, ride.far + moved
      if ride.leave and ride.carried >= 5 and ride.far >= 40 then observe(ride.leave[1], 2, ride.leave[2]); ride.leave = nil end
    end
  else ride.still, ride.carried, ride.far, ride.leave = 0, 0, 0, nil end
  ride.x, ride.y, ride.t, ride.map, ride.me, ride.dock = mx, my, t, near.map, me, here
end
local function nearStep()
  local x, y = myXY(near.map)
  if not x then showDock(nil); ride = {}; return end
  local function dist(px, py) return math.sqrt(((px - x) / 100 * near.w) ^ 2 + ((py - y) / 100 * near.h) ^ 2) end
  -- Quai : le plus proche ; fermé à la main, il revient quand tu es reparti
  local best, far
  for _, d in ipairs(near.docks) do
    local m = dist(d[3], d[4])
    if m <= (d == dock and DOCK_OUT or DOCK_IN) and (not far or m < far) then best, far = d, m end
    if d == dockClosed and m > DOCK_OUT then dockClosed = nil end
  end
  if onTaxi() then best = nil end
  local at
  for _, d in ipairs(near.docks) do if dist(d[3], d[4]) <= DOCK_IN and (not at or dist(d[3], d[4]) < dist(at[3], at[4])) then at = d end end
  watchRide(x, y, at)
  showDock(best ~= dockClosed and best or nil)
  -- Livres
  local flying = ns:ConfortOn("bookAlertNoFly") and (onTaxi() or (IsFlying and IsFlying() and true or false))
  local pause = ns.ConfortChar().livrePause
  local quiet = flying or (ns.isNum(pause) and time() < pause)
  for _, b in ipairs(near.books) do
    local m = dist(b[4], b[5])
    if m > BOOK_OUT then told[b[1]] = nil
    elseif m <= BOOK_IN and not told[b[1]] and not quiet then
      told[b[1]] = true
      if missing(b) then showBook(b) end
    end
  end
  if bookWin and bookWin.book and not missing(bookWin.book) then hideBook() end -- (ramassé)
end
local function nearSetup()
  local map = not inInstance() and myMap() or nil
  near = { map = map, docks = {}, books = {} }
  if map and ns:ConfortOn("dockTimer") then
    -- (le tram part toutes les deux minutes, sous les yeux de tous : pas de fenêtre pour lui)
    for _, d in ipairs(D.quais) do if d[2] == map and d[1] ~= "tram" and forMe(d[5]) then near.docks[#near.docks + 1] = d end end
  end
  if map and ns:ConfortOn("bookAlert") then
    for _, b in ipairs(D.livres) do if b[3] == map and missing(b) then near.books[#near.books + 1] = b end end
  end
  if #near.docks == 0 then showDock(nil); dockClosed = nil end
  if #near.books == 0 then hideBook() end
  if #near.docks + #near.books > 0 then
    near.w, near.h = mapSize(map)
    if not nearTick then nearTick = C_Timer.NewTicker(1, nearStep) end
  elseif nearTick then nearTick:Cancel(); nearTick = nil end
end
local nearSoon = false
ns.ConfortEvent({ "dockTimer", "bookAlert" }, { "ZONE_CHANGED_NEW_AREA", "PLAYER_ENTERING_WORLD", "QUEST_TURNED_IN" }, function()
  if nearSoon then return end
  nearSoon = true
  C_Timer.After(2, function() nearSoon = false; nearSetup() end)
end)
ns.ConfortWhen({ "dockTimer", "bookAlert" }, function() nearSetup() end)

-- (tests)
ns._Lieux = { nextRun = nextRun, observe = observe, serverNow = serverNow, resetClock = function() srvOff, ride = nil, {} end, learned = learned, readTaxi = readTaxi, flightTo = flightTo, remind = remind, openMenu = openMenu, menuRows = menuRows,
  tip = fillTip, shown = function() return shown end, pins = pins, nearSetup = nearSetup, nearStep = nearStep,
  trip = function() return trip end, step = flightStep, windows = function() return { vol = flightWin, quai = dockWin, livre = bookWin, bouton = button, tick = nearTick } end }

---------------------------------------------------------------------------
-- Recettes favorites sur la minicarte (18/12/2026, ce que What's Training y montrait) : vendeurs, monstres et donneurs
-- de quête de ta zone, autour de toi ; rien en donjon ni en intérieur. Les points ne bougent que si tu bouges.
---------------------------------------------------------------------------
local rMini, rDots, rArea, rLast = nil, {}, nil, {}
local function recipeArea()
  rArea = nil
  if inInstance() or not (ns._RecipePlaces and ns._WorldCorner) then return end
  local map = myMap()
  if not map then return end
  local n0, w0 = ns._WorldCorner(map, 0, 0)
  local n1, w1 = ns._WorldCorner(map, 1, 1)
  if not (n0 and n1) then return end
  local list = {}
  ns._RecipePlaces(map, function(p) list[#list + 1] = p end)
  for _, p in ipairs(list) do p.n, p.w = n0 + p.y / 100 * (n1 - n0), w0 + p.x / 100 * (w1 - w0) end
  rArea = { map = map, list = list }
  rLast = {}
end
local function recipeDot(i)
  local d = rDots[i]
  if d then return d end
  d = CreateFrame("Button", nil, rMini)
  d.tex = d:CreateTexture(nil, "ARTWORK"); d.tex:SetAllPoints(); d.tex:SetTexture("Interface\\Icons\\INV_Scroll_03")
  d.tex:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  d:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    if self.p and ns._ServiceTip then ns._ServiceTip(GameTooltip, self.p) end
    GameTooltip:Show()
  end)
  d:SetScript("OnLeave", function() GameTooltip:Hide() end)
  rDots[i] = d
  return d
end
local function recipeTick(force)
  if not rArea then for _, d in ipairs(rDots) do d:Hide() end return end
  local okP, n, w = pcall(UnitPosition, "player")
  local radius = C_Minimap and C_Minimap.GetViewRadius and C_Minimap.GetViewRadius()
  if not (okP and ns.isNum(n) and ns.isNum(w) and ns.isNum(radius) and radius > 0) then for _, d in ipairs(rDots) do d:Hide() end return end
  local turn = ns.ConfortGetCVar and ns.ConfortGetCVar("rotateMinimap") == "1" and GetPlayerFacing and (GetPlayerFacing() or 0) or 0
  if not force and rLast.n == n and rLast.w == w and rLast.r == radius and rLast.t == turn then return end
  rLast.n, rLast.w, rLast.r, rLast.t = n, w, radius, turn
  local half = (Minimap:GetWidth() or 140) / 2
  local cos, sin = math.cos(turn), math.sin(turn)
  local okS, shape = pcall(function() return _G.GetMinimapShape and _G.GetMinimapShape() end)
  local square = okS and shape == "SQUARE"
  local edge = radius * 0.93
  local size = math.floor(14 * (tonumber(ns:Confort("lmRecipesSize")) or 100) / 100 + 0.5)
  local k = 0
  for _, p in ipairs(rArea.list) do
    local e, u = w - p.w, p.n - n -- mètres vers l'est, vers le nord
    local x, y = e * cos + u * sin, u * cos - e * sin
    local inside = square and math.abs(x) < edge and math.abs(y) < edge or not square and (x * x + y * y) < edge * edge
    if inside then
      k = k + 1
      local d = recipeDot(k)
      d.p = p
      d:SetSize(size, size)
      d:ClearAllPoints(); d:SetPoint("CENTER", Minimap, "CENTER", x / radius * half, y / radius * half)
      d:Show()
    end
  end
  for i = k + 1, #rDots do rDots[i]:Hide() end
end
ns._RecipeMini = { tick = recipeTick, dots = rDots, area = function() return rArea end, read = recipeArea } -- (tests)
local function recipeMiniSetup()
  local want = ns:ConfortOn("mapLandmarks") and ns:ConfortOn("lmRecipes") and ns:ConfortOn("lmRecipesMini") and Minimap ~= nil
  if want and not rMini then
    rMini = CreateFrame("Frame", nil, Minimap)
    rMini:SetAllPoints(Minimap); rMini:SetFrameLevel((Minimap:GetFrameLevel() or 1) + 5)
    local wait = 0
    rMini:SetScript("OnUpdate", function(_, e) wait = wait + e; if wait > 0.1 then wait = 0; recipeTick() end end)
  end
  if rMini then rMini:SetShown(want) end
  if want then recipeArea(); recipeTick(true) else rArea = nil; for _, d in ipairs(rDots) do d:Hide() end end
end
function ns.RefreshRecipeMini() if rMini and rMini:IsShown() then recipeArea(); recipeTick(true) end end
ns.ConfortWhen({ "mapLandmarks", "lmRecipes", "lmRecipesMini", "lmRecipesSize" }, function() recipeMiniSetup() end)
ns.ConfortEvent("lmRecipesMini", { "ZONE_CHANGED_NEW_AREA", "ZONE_CHANGED_INDOORS", "PLAYER_ENTERING_WORLD", "NEW_RECIPE_LEARNED" }, function()
  C_Timer.After(1, recipeMiniSetup)
end)

---------------------------------------------------------------------------
-- Fenêtre « Recettes favorites à trouver » (18/12/2026, la liste des repères de What's Training) : chaque endroit,
-- sa zone et ses recettes. Clic : repère posé et carte ouverte ; « Retirer » enlève l'étoile de ses recettes.
---------------------------------------------------------------------------
local favWin
local favFirst = 0
local FAV_ROWS, FAV_H, FAV_W = 8, 46, 330
local function favList()
  local out = {}
  if ns._RecipePlaces then ns._RecipePlaces(nil, function(p) out[#out + 1] = p end) end
  local here = myMap()
  table.sort(out, function(a, b)
    if (a.map == here) ~= (b.map == here) then return a.map == here end
    local za, zb = mapName(a.map) or "", mapName(b.map) or ""
    if za ~= zb then return za < zb end
    return a.name < b.name
  end)
  return out
end
ns._RecipeFavList = favList -- (tests)
local function favRow(i)
  local r = favWin.rows[i]
  if r then return r end
  r = CreateFrame("Button", nil, favWin)
  r:SetSize(FAV_W - 16, FAV_H - 4)
  r:SetPoint("TOPLEFT", 8, -32 - (i - 1) * FAV_H)
  r.hl = r:CreateTexture(nil, "HIGHLIGHT"); r.hl:SetAllPoints(); r.hl:SetColorTexture(1, 1, 1, 0.06)
  r.icon = r:CreateTexture(nil, "ARTWORK"); r.icon:SetSize(16, 16); r.icon:SetPoint("TOPLEFT", 0, -3)
  r.icon:SetTexture("Interface\\Icons\\INV_Scroll_03"); r.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  r.name = fs(r, "medium", 13); r.name:SetPoint("TOPLEFT", 22, -2); r.name:SetPoint("RIGHT", -70, 0)
  r.zone = fs(r, "regular", 11); r.zone:SetPoint("TOPLEFT", r.name, "BOTTOMLEFT", 0, -2); r.zone:SetPoint("RIGHT", -70, 0)
  r.what = fs(r, "regular", 11); r.what:SetPoint("TOPLEFT", r.zone, "BOTTOMLEFT", 0, -1); r.what:SetPoint("RIGHT", -70, 0)
  r.drop = CreateFrame("Button", nil, r, "UIPanelButtonTemplate"); r.drop:SetSize(62, 20); r.drop:SetPoint("RIGHT", 0, 0)
  if ns.Theme and ns.Theme.button then ns.Theme.button(r.drop) end
  r.drop:SetText(ns.Tr("Retirer"))
  r.drop:SetScript("OnClick", function()
    for _, sp in ipairs(r.p and r.p.spells or {}) do if ns.db.favRecipes then ns.db.favRecipes[sp] = nil end end
    if ns.RefreshRecipeMini then ns.RefreshRecipeMini() end
    ns:ShowRecipeFavSources(true)
  end)
  r.drop:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    ns.TrAdd(GameTooltip, "Enlève l'étoile de ces recettes", 1, 1, 1)
    GameTooltip:Show()
  end)
  r.drop:SetScript("OnLeave", function() GameTooltip:Hide() end)
  r:SetScript("OnClick", function(self) if self.p then ns.GoTo(self.p.map, self.p.x, self.p.y, self.p.name, true) end end)
  r:SetScript("OnEnter", function(self)
    if not self.p then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    if ns._ServiceTip then ns._ServiceTip(GameTooltip, self.p) end
    ns.TrAdd(GameTooltip, "Clic : poser un repère et ouvrir la carte", 0.6, 0.6, 0.6)
    GameTooltip:Show()
  end)
  r:SetScript("OnLeave", function() GameTooltip:Hide() end)
  favWin.rows[i] = r
  return r
end
local function favPaint()
  local list = favList()
  local s = skin()
  local first = favFirst
  if first > math.max(0, #list - FAV_ROWS) then first = math.max(0, #list - FAV_ROWS) end
  favFirst = first
  for i = 1, FAV_ROWS do
    local p = list[first + i]
    local r = favRow(i)
    r.p = p
    if p then
      raw(r.name, p.name); r.name:SetTextColor(s.text[1], s.text[2], s.text[3])
      raw(r.zone, mapName(p.map) or ""); r.zone:SetTextColor(s.muted[1], s.muted[2], s.muted[3])
      raw(r.what, table.concat(p.recipes, ", ")); r.what:SetTextColor(0.35, 1, 0.45)
      r:Show()
    else r:Hide() end
  end
  local n = math.min(#list, FAV_ROWS)
  favWin:SetHeight(40 + math.max(1, n) * FAV_H)
  favWin.empty:SetShown(#list == 0)
  favWin.right:SetText(#list > FAV_ROWS and string.format("%d-%d / %d", first + 1, first + n, #list) or tostring(#list))
  favWin:Paint()
end
function ns.RefreshRecipeFavWin() if favWin and favWin:IsShown() then favPaint() end end
function ns:ShowRecipeFavSources(keep)
  if not favWin then
    favWin = window("RecettesFavorites", FAV_W, 120, -160, function() favWin:Hide() end, { "RIGHT", -300, 0 })
    favWin.rows = {}
    favWin.title:SetText(ns.Tr("Recettes favorites à trouver"))
    favWin.empty = fs(favWin, "regular", 12); favWin.empty:SetPoint("TOPLEFT", 12, -36); favWin.empty:SetPoint("RIGHT", -12, 0)
    favWin.empty:SetWordWrap(true)
    favWin.empty:SetText(ns.Tr("Aucune : mets une étoile à une recette que tu n'as pas dans le livre de recettes."))
    favWin:EnableMouseWheel(true)
    favWin:SetScript("OnMouseWheel", function(_, delta) favFirst = math.max(0, favFirst - delta); favPaint() end)
  end
  if favWin:IsShown() and not keep then favWin:Hide() return end
  favPaint()
  favWin:Show()
end

