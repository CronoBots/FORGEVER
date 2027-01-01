local ADDON, ns = "FORGEVER", FORGEVER_NS -- (module Quêtes : la table partagée de FORGEVER, Data.lua)

-- Objectifs des quêtes de ton journal sur la carte du monde (18/12/2026, demandé : « améliorer la visibilité des monstres
-- à tuer pour une quête ou qui donnent un objet pour une quête, pour les quêtes de notre journal ») : là où vivent les
-- monstres à tuer, ceux qui portent un objet demandé, les objets du décor à utiliser et les lieux à découvrir, pour les
-- objectifs pas encore finis. Rien n'est proposé : seulement ce que ton journal demande. Lieux : ObjectifsData.lua
-- (QuestieDB Forever, GPL-3.0), regroupés en zones avec leur rayon. Survol : la quête, l'objectif et ta progression.

ns.ConfortDefine("carte", "Tes quêtes en cours", {
  { key = "questAreas", label = "Objectifs de tes quêtes sur la carte", desc = "Là où sont les monstres à tuer, ceux qui portent un objet de ta quête et les objets à ramasser. Seulement les quêtes de ton journal, pas encore finies. Passe la souris pour ta progression.", def = false },
  { key = "questAreasTracked", parent = "questAreas", label = "Seulement les quêtes suivies", desc = "Celles affichées à l'écran.", def = false },
}, 3)

local function str(v) return type(v) == "string" and v ~= "" and v or nil end
local function num(v) return type(v) == "number" and v or nil end
local function ask(fn, ...) if type(fn) ~= "function" then return nil end local ok, a = pcall(fn, ...); if ok then return a end end

---------------------------------------------------------------------------
-- Lieux des objectifs (ObjectifsData.lua), lus carte par carte
---------------------------------------------------------------------------
local ABC = "0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz+-"
local VAL = {}
for i = 1, #ABC do VAL[ABC:byte(i)] = i - 1 end
local spotMemo = {}
-- { [quête] = { ["m1"] = { { x, y, r }, … } } } ; x, y de 0 à 100, r en mètres
local function spots(map)
  local s = spotMemo[map]
  if s ~= nil then return s end
  s = {}
  local raw = ns.QUEST_SPOTS and ns.QUEST_SPOTS[map]
  for line in (raw or ""):gmatch("[^\n]+") do
    local q, rest = line:match("^(%d+) (.*)$")
    if q then
      local t = {}
      for key, code in rest:gmatch("(%a%d)(%S+)") do
        local list = {}
        for i = 1, #code - 4, 5 do
          local b = { code:byte(i, i + 4) }
          list[#list + 1] = { x = (VAL[b[1]] * 64 + VAL[b[2]]) / 40.95, y = (VAL[b[3]] * 64 + VAL[b[4]]) / 40.95, r = VAL[b[5]] * 5 }
        end
        t[key] = list
      end
      s[tonumber(q)] = t
    end
  end
  spotMemo[map] = s
  return s
end
ns._QuestSpots = spots -- (page d'un donjon)

-- Sortes d'objectifs : couleur de la zone et image au centre
local KIND = { monster = "m", item = "i", object = "o", event = "e", area = "e" }
local LOOK = {
  m = { 1, 0.25, 0.2, "Crosshair_Attack_32", "Interface\\Cursor\\Attack", "À tuer" },
  i = { 0.3, 1, 0.35, "Crosshair_pickup_32", "Interface\\Cursor\\Pickup", "À ramasser" },
  o = { 0.35, 0.7, 1, "Crosshair_interact_32", "Interface\\Cursor\\Interact", "À utiliser" },
  -- (01/01/2027, « la quête a été prise mais ça affiche toujours ça ? » : un « ! » et « À découvrir » faisaient croire à une
  -- quête à prendre ; les trois points sont ceux d'une quête en cours dans le journal)
  e = { 1, 0.82, 0, "quest-in-progress-icon-yellow", "Interface\\GossipFrame\\IncompleteQuestIcon", "Objectif" },
}
-- Où se fait vraiment une quête, d'après nos lieux, dans toutes les zones : { { map, x, y } (x, y de 0 à 100), … }, pour
-- les objectifs pas finis ; done : la place de ceux à qui la rendre. Vide : rien de connu.
-- (01/01/2027, « Ambre de sang à Hyjal ? » : le jeu plaçait « Purifie Gangrebois » au mont Hyjal, alors que l'ambre se
-- ramasse aux Bois d'Arbrefer, à Gangrebois. « Ça ne doit jamais arriver d'envoyer où il ne faut pas » : toute quête est
-- donc comparée à ses lieux connus avant que la flèche y mène.)
local placed, endsOf = {}, nil -- [quête] = cartes où l'on a ses lieux ; [quête] = places de ceux à qui la rendre
function ns.QuestPlaces(q, done)
  local out = {}
  if done then
    local lib = ns._QuestLib
    if not endsOf and lib then
      endsOf = {}
      for map, raw in pairs(ns.CONFORT_QUEST_PINS or {}) do
        for x, y, list in raw:gmatch("%?([%d.]+),([%d.]+),o?%d+,([%d/]+)") do
          for id in list:gmatch("%d+") do
            id = tonumber(id); endsOf[id] = endsOf[id] or {}
            table.insert(endsOf[id], { map = map, x = tonumber(x), y = tonumber(y) })
          end
        end
      end
    end
    return endsOf and endsOf[q] or out
  end
  if not placed[q] then
    placed[q] = {}
    for map, raw in pairs(ns.QUEST_SPOTS or {}) do
      if raw:sub(1, #tostring(q) + 1) == q .. " " or raw:find("\n" .. q .. " ", 1, true) then table.insert(placed[q], map) end
    end
  end
  if #placed[q] == 0 then return out end
  local left, rank = {}, {}
  for _, o in ipairs(ask(C_QuestLog and C_QuestLog.GetQuestObjectives, q) or {}) do
    if type(o) == "table" then
      local k = KIND[str(o.type) or ""] or "x"
      rank[k] = (rank[k] or 0) + 1
      if not o.finished then left[#left + 1] = k .. rank[k] end
    end
  end
  for _, map in ipairs(placed[q]) do
    local s = spots(map)[q] or {}
    for _, key in ipairs(left) do for _, p in ipairs(s[key] or {}) do out[#out + 1] = { map = map, x = p.x, y = p.y, key = key } end end
  end
  return out
end

-- Étape que le journal ne dit pas (01/01/2027, « Sabres corrompus : ça ne me guide pas où aller ? » : il n'écrit que « ramener le
-- chat à Winna », et la flèche y menait avant que le chaton soit lâché au puits). Lieux : QuestieDB (GPL-3.0), comparés aux
-- nôtres pour les 89 quêtes à étape cachée : les autres mènent déjà au bon endroit. L'objet de la quête s'utilise une fois et
-- disparaît : tant qu'il est dans tes sacs, l'étape reste à faire.
-- [quête] = { objet, carte, x, y, l'étape, la suite }
local FIRST = {
  [4506] = { 12565, 1448, 32.32, 66.56, { "D'abord : lâche le chaton près du puits de lune corrompu", "First: release the kitten near the corrupted moonwell" },
    { "Ramène le chat à Winna", "Bring the cat back to Winna" } },
  [5721] = { 15209, 1423, 38.8, 91.2, { "D'abord : pose les reliques sur la place de Darrowshire", "First: place the relics in Darrowshire's town square" } },
}
-- { map, x, y, text } tant que l'étape reste à faire ; sinon nil, et ce qu'il reste à faire après elle
function ns.QuestStep(q)
  local f = FIRST[q]
  if not f then return nil end
  if (num(ask(C_Item and C_Item.GetItemCount or GetItemCount, f[1])) or 0) > 0 then return { map = f[2], x = f[3], y = f[4], text = ns.FrEn(f[5][1], f[5][2]) } end
  return nil, f[6] and ns.FrEn(f[6][1], f[6][2]) or nil
end

local MAX_AREAS = 240 -- zones dessinées au plus sur une carte

-- Quêtes du journal pas encore finies, et pour chacune ses objectifs pas finis : { q, titre, { key, text, kind } }
local function logQuests()
  local out = {}
  local Q = C_QuestLog
  if not (Q and Q.GetNumQuestLogEntries and Q.GetInfo) then return out end
  local tracked = ns:ConfortOn("questAreasTracked")
  local n = num(ask(Q.GetNumQuestLogEntries)) or 0
  for i = 1, n do
    local info = ask(Q.GetInfo, i)
    local q = type(info) == "table" and not info.isHeader and num(info.questID)
    if q and not (Q.IsComplete and ask(Q.IsComplete, q)) and not (tracked and Q.GetQuestWatchType and ask(Q.GetQuestWatchType, q) == nil) then
      local objs, rank, left = ask(Q.GetQuestObjectives, q), {}, {}
      for _, o in ipairs(type(objs) == "table" and objs or {}) do
        if type(o) == "table" then
          local k = KIND[str(o.type) or ""] or "x"
          rank[k] = (rank[k] or 0) + 1
          if not o.finished then left[#left + 1] = { key = k .. rank[k], text = str(o.text), kind = k } end
        end
      end
      if #left > 0 then out[#out + 1] = { q = q, title = str(info.title) or ("#" .. q), left = left } end
    end
  end
  return out
end
ns._QuestAreasLog = logQuests -- (tests)

-- Zones de la carte : { x, y (0 à 1), r (en part de la largeur), kind, quêtes = { { titre, texte } } }
function ns.QuestAreas(mapID)
  local spots = ns._QuestSpots and ns._QuestSpots(mapID)
  if type(spots) ~= "table" then return {} end
  local out = {}
  for _, quest in ipairs(logQuests()) do
    local at, first = spots[quest.q], ns.QuestStep(quest.q)
    if first then -- (le reste attend : seule l'étape à faire maintenant est montrée)
      at = nil
      if first.map == mapID then out[#out + 1] = { x = first.x / 100, y = first.y / 100, r = 15, kind = "e", quest = quest.title, text = first.text } end
    end
    for _, o in ipairs(at and quest.left or {}) do
      for _, p in ipairs(at[o.key] or {}) do
        if #out >= MAX_AREAS then return out end
        out[#out + 1] = { x = p.x / 100, y = p.y / 100, r = p.r, kind = LOOK[o.kind] and o.kind or "e", quest = quest.title, text = o.text }
      end
    end
  end
  return out
end

---------------------------------------------------------------------------
-- Dessin sur la carte du monde (calque à nous, au-dessus de la carte du jeu)
---------------------------------------------------------------------------
local DOT = "Interface\\AddOns\\FORGEVER\\Media\\circle"
local layer, pins, areasShown = nil, {}, {}
local function canvas() return WorldMapFrame and WorldMapFrame.ScrollContainer and WorldMapFrame.ScrollContainer.Child end
-- Largeur de la carte dans le monde (pour le rayon des zones), si le jeu la donne
local function mapWidth(m)
  local f = ns._Fleche
  if not (f and f.world) then return nil end
  local c0, _, w0 = f.world(m, 0, 0)
  local c1, _, w1 = f.world(m, 1, 1)
  if c0 and c0 == c1 and w0 ~= w1 then return math.abs(w0 - w1) end
end
local function pinTip(p)
  GameTooltip:SetOwner(p, "ANCHOR_RIGHT")
  -- Toutes les zones sous la souris : plusieurs quêtes au même endroit
  local seen = {}
  for _, a in ipairs(p.under or { p.area }) do
    local key = (a.quest or "") .. "|" .. (a.text or "")
    if not seen[key] then
      seen[key] = true
      GameTooltip:AddLine(a.quest or "?", 1, 0.82, 0)
      local look = LOOK[a.kind]
      GameTooltip:AddLine("  " .. ns.Tr(look[6]) .. (a.text and (" : " .. a.text) or ""), 1, 1, 1, true)
    end
  end
  GameTooltip:Show()
end
-- Survol seulement : une zone couvre une bonne part de la carte, ses clics (dézoomer, glisser, repère) restent à la carte
local function letClicks(p)
  if not p.through and p.SetMouseClickEnabled and not (InCombatLockdown and InCombatLockdown()) then p.through = pcall(p.SetMouseClickEnabled, p, false) end
  return p
end
local function pin(i)
  local p = pins[i]
  if p then return letClicks(p) end
  p = CreateFrame("Frame", nil, layer); p.through = false
  p.zone = p:CreateTexture(nil, "BACKGROUND"); p.zone:SetAllPoints(); p.zone:SetTexture(DOT)
  p.icon = p:CreateTexture(nil, "ARTWORK"); p.icon:SetSize(18, 18); p.icon:SetPoint("CENTER")
  p:EnableMouse(true)
  p:SetScript("OnEnter", pinTip); p:SetScript("OnLeave", function() GameTooltip:Hide() end)
  pins[i] = p
  return letClicks(p)
end
local function layout()
  local cv = canvas()
  if not (cv and layer) then return end
  local w, h = num(cv:GetWidth()), num(cv:GetHeight())
  local z = num(WorldMapFrame.GetCanvasScale and WorldMapFrame:GetCanvasScale()) or 1
  if not (w and h) then return end
  for _, p in ipairs(pins) do
    if p:IsShown() then
      local a = p.area
      -- Zone : son rayon à l'échelle de la carte (au moins 14 points pour rester visible) ; l'image garde sa taille
      local d = math.max(14 / z, (p.span or 0) * w * 2)
      p:SetSize(d, d)
      p.icon:SetSize(18 / z, 18 / z)
      p:ClearAllPoints(); p:SetPoint("CENTER", layer, "TOPLEFT", a.x * w, -a.y * h)
    end
  end
end
local function draw()
  for _, p in ipairs(pins) do p:Hide() end
  local cv = canvas()
  local shown = cv and WorldMapFrame:IsShown() and num(WorldMapFrame:GetMapID())
  if not (shown and ns:ConfortOn("questAreas")) then if layer then layer:Hide() end return end
  if not layer then layer = CreateFrame("Frame", nil, cv); layer:SetAllPoints(cv) end
  layer:SetFrameLevel((ns.MapPinLevel and ns.MapPinLevel() or 2017) + 1)
  layer:Show()
  local width = mapWidth(shown)
  areasShown = ns.QuestAreas(shown)
  for _, a in ipairs(areasShown) do a.span = width and a.r > 0 and (a.r / width) or 0 end
  -- Carte d'OpenMap à l'écran (« Quêtes et lieux utiles », 26/12/2026) : la carte du jeu dessous n'est plus la zone.
  -- Les zones d'objectifs de toutes les cartes où tes quêtes se passent, posées à leur place sur sa carte.
  local bridge = ns.MapBridge
  if bridge and bridge.on() and ns._QuestMaps then
    local seen = { [shown] = true }
    for _, quest in ipairs(logQuests()) do
      for _, m in ipairs(ns._QuestMaps(quest.q) or {}) do
        if not seen[m] then
          seen[m] = true
          local wm = mapWidth(m)
          for _, a in ipairs(ns.QuestAreas(m)) do
            local x, y = bridge.place(m, a.x, a.y, shown)
            if x and y and #areasShown < MAX_AREAS then
              -- (le rayon suit : un point à un rayon de là, converti lui aussi)
              local span = wm and a.r > 0 and (a.r / wm) or 0
              local x2 = span > 0 and bridge.place(m, a.x + span, a.y, shown)
              a.x, a.y, a.span = x, y, x2 and math.abs(x2 - x) or 0
              areasShown[#areasShown + 1] = a
            end
          end
        end
      end
    end
  end
  for i, a in ipairs(areasShown) do
    local p = pin(i)
    local look = LOOK[a.kind]
    p.area, p.under = a, nil
    p.span = a.span or 0
    p.zone:SetVertexColor(look[1], look[2], look[3], 0.22)
    if C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(look[4]) then p.icon:SetAtlas(look[4]) else p.icon:SetTexture(look[5]) end
    p:Show()
  end
  -- Zones qui se recouvrent : l'infobulle les cite toutes
  for _, p in ipairs(pins) do
    if p:IsShown() then
      local list = {}
      for _, a in ipairs(areasShown) do
        local reach = math.max(p.span or 0, 0.01)
        if math.abs(a.x - p.area.x) <= reach and math.abs(a.y - p.area.y) <= reach then list[#list + 1] = a end
      end
      p.under = list
    end
  end
  layout()
end
ns._QuestAreasDraw = draw -- (tests)
ns._QuestAreasPins = pins -- (tests)
local hooked = false
local function hook()
  if hooked or not (WorldMapFrame and WorldMapFrame.HookScript) then return end
  hooked = true
  if ns.MapBridge then ns.MapBridge.onChange(function() draw() end) end
  WorldMapFrame:HookScript("OnShow", function() draw() end)
  if WorldMapFrame.OnMapChanged then hooksecurefunc(WorldMapFrame, "OnMapChanged", function() draw() end) end
  if WorldMapFrame.OnCanvasScaleChanged then hooksecurefunc(WorldMapFrame, "OnCanvasScaleChanged", function() layout() end) end
end
local pending = false
local function drawSoon()
  if pending or not (WorldMapFrame and WorldMapFrame:IsShown()) then return end
  pending = true
  C_Timer.After(0.3, function() pending = false; draw() end)
end
ns.ConfortWhen({ "questAreas", "questAreasTracked" }, function(on) if on then pcall(hook) end; draw() end)
-- L'objet vient d'être utilisé (ou reçu) : la flèche et la carte passent à la suite sans attendre
local had = {}
ns.ConfortEvent({ "arrow", "questAreas" }, { "BAG_UPDATE_DELAYED", "PLAYER_ENTERING_WORLD" }, function()
  local moved = false
  for q in pairs(FIRST) do
    local now = ns.QuestStep(q) ~= nil
    if had[q] ~= now then had[q] = now; moved = true end
  end
  if moved then drawSoon(); if ns._Fleche then ns._Fleche.refresh(true) end end
end)
ns.ConfortEvent("questAreas", { "QUEST_LOG_UPDATE", "QUEST_WATCH_LIST_CHANGED" }, drawSoon)
