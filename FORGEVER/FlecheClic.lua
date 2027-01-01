local _, ns = ...

-- FORGEVER — « Emmène-moi là » d'un geste sur la carte (30/12/2026 : « fais tout cela, mais vraiment pro »).
-- Ctrl + clic droit sur la carte du monde : le repère se pose là et la flèche t'y mène. Avec Maj en plus : le lieu
-- s'ajoute comme arrêt de ton trajet (FlecheArrets.lua).
-- Une feuille transparente couvre la carte, mais ne prend les clics que pendant que Ctrl est enfoncé : sans Ctrl, la
-- carte garde tous ses clics. Elle laisse passer le survol (les infobulles dessous restent) et le clic gauche.
-- Sur la carte d'un continent, le repère va dans la zone qui se trouve sous le curseur. Avec la carte d'un seul tenant,
-- le lieu vient du lien commun (ns.MapBridge.cursor).

ns.ConfortDefine("carte", "Flèche vers ta destination", {
  { key = "arrowMapClick", parent = "arrow", label = "Ctrl + clic droit sur la carte",
    desc = "Pose ton repère là où tu cliques, et la flèche t'y mène. Avec Maj en plus, le lieu s'ajoute à ton trajet.", def = true },
}, 45)

local ZONE = 3 -- Enum.UIMapType
local function num(v) return ns.isNum(v) and v or nil end
local function ask(f, ...)
  if type(f) ~= "function" then return nil end
  local ok, a, b, c = pcall(f, ...)
  if ok then return a, b, c end
end
local function yes(v) return v ~= nil and not (issecretvalue and issecretvalue(v)) and v and true or false end
local function on() return ns:ConfortOn("arrow") and ns:ConfortOn("arrowMapClick") end
local function inside(x, y) return num(x) and num(y) and x >= 0 and x <= 1 and y >= 0 and y <= 1 end

-- Le lieu sous le curseur : carte (une zone quand c'est possible), x, y de 0 à 1 ; rien hors de la carte
local function point()
  local B = ns.MapBridge
  if B and B.on() then return B.cursor() end
  local sc = WorldMapFrame.ScrollContainer
  local x, y = ask(sc.GetNormalizedCursorPosition, sc)
  if not (num(x) and num(y)) then
    -- (sans la fonction du jeu : la place du curseur dans le rectangle de la carte)
    local cv = sc.Child
    local cx, cy = ask(GetCursorPosition)
    local s = cv and num(ask(cv.GetEffectiveScale, cv))
    local l, t, w, h = cv and num(ask(cv.GetLeft, cv)), cv and num(ask(cv.GetTop, cv)), cv and num(ask(cv.GetWidth, cv)), cv and num(ask(cv.GetHeight, cv))
    if not (num(cx) and num(cy) and s and s > 0 and l and t and w and h and w > 0 and h > 0) then return nil end
    x, y = (cx / s - l) / w, (t - cy / s) / h
  end
  if not inside(x, y) then return nil end
  local shown = num(ask(WorldMapFrame.GetMapID, WorldMapFrame))
  if not shown then return nil end
  local info = ask(C_Map and C_Map.GetMapInfo, shown)
  if type(info) == "table" and (num(info.mapType) or ZONE) < ZONE then
    local at = ask(C_Map.GetMapInfoAtPosition, shown, x, y)
    local zone = type(at) == "table" and num(at.mapID)
    if zone and zone ~= shown and ns.PathPlace then
      local zx, zy = ns.PathPlace(shown, x, y, zone)
      if inside(zx, zy) then return zone, zx, zy end
    end
  end
  return shown, x, y
end
local function label(map, x, y)
  local info = ask(C_Map and C_Map.GetMapInfo, map)
  local name = type(info) == "table" and ns.isStr(info.name) and info.name ~= "" and info.name or nil
  local at = string.format("%d, %d", math.floor(x * 100 + 0.5), math.floor(y * 100 + 0.5))
  return name and (name .. " " .. at) or at
end
local function click()
  if yes(ask(IsInInstance)) then
    ns.Notice(ns.FrEn("En donjon, la flèche ne peut pas te guider.", "In a dungeon, the arrow cannot guide you."))
    return false
  end
  local map, x, y = point()
  if not map then return false end
  if C_Map and C_Map.CanSetUserWaypointOnMap and ask(C_Map.CanSetUserWaypointOnMap, map) == false then
    ns.Notice(ns.FrEn("Le jeu ne permet pas de repère sur cette carte.", "The game does not allow a pin on this map."))
    return false
  end
  local done = ns.GoTo(map, x * 100, y * 100, label(map, x, y))
  if done and ns.GoLabel then ns.GoLabel.hand = true end -- (posé par toi : il reste quand tu suis autre chose)
  if done and PlaySound and SOUNDKIT and SOUNDKIT.UI_MAP_WAYPOINT_CLICK_TO_PLACE then pcall(PlaySound, SOUNDKIT.UI_MAP_WAYPOINT_CLICK_TO_PLACE) end
  return done
end

-- La feuille est faite hors combat, dès que la carte existe : le jeu refuse en combat de laisser passer le clic gauche.
-- Tant que ce n'est pas réglé, elle ne prend rien (sinon Ctrl + clic gauche serait avalé pendant tout le combat).
local sheet, passes
local function fighting() return InCombatLockdown and InCombatLockdown() end
local function update()
  local want = on() and WorldMapFrame and WorldMapFrame.ScrollContainer and WorldMapFrame:IsShown() and IsControlKeyDown and IsControlKeyDown() and true or false
  if not sheet then
    if not (on() and WorldMapFrame and WorldMapFrame.ScrollContainer) or fighting() and not want then return end
    sheet = CreateFrame("Frame", "FORGEVERCarteClic", WorldMapFrame.ScrollContainer)
    sheet:SetAllPoints(WorldMapFrame.ScrollContainer)
    sheet:SetFrameStrata("HIGH"); sheet:SetFrameLevel(505) -- (sous les boutons posés sur la carte : ils gardent leurs clics)
    sheet:SetScript("OnMouseUp", function(_, button)
      if button == "RightButton" and IsControlKeyDown and IsControlKeyDown() then
        local ok, err = pcall(click)
        if not ok and ns.LogError then pcall(ns.LogError, ns, err) end
      end
    end)
  end
  if not passes and not fighting() then
    passes = not sheet.SetPassThroughButtons or pcall(sheet.SetPassThroughButtons, sheet, "LeftButton", "MiddleButton", "Button4", "Button5")
  end
  want = want and (passes or not fighting())
  sheet:EnableMouse(want)
  -- Le survol passe dessous (infobulles des repères)
  if want and sheet.SetMouseMotionEnabled then pcall(sheet.SetMouseMotionEnabled, sheet, false) end
end
local hooked = false
local function hook()
  if hooked or not (WorldMapFrame and WorldMapFrame.ScrollContainer) then return end
  hooked = true
  WorldMapFrame:HookScript("OnShow", update)
  WorldMapFrame:HookScript("OnHide", update)
end
ns.ConfortEvent("arrowMapClick", { "MODIFIER_STATE_CHANGED", "PLAYER_ENTERING_WORLD", "PLAYER_REGEN_ENABLED" }, function() pcall(hook); update() end)
ns.ConfortWhen({ "arrow", "arrowMapClick" }, function() pcall(hook); update() end)

ns._FlecheClic = { update = update, point = point, click = click, sheet = function() return sheet end } -- (tests)
