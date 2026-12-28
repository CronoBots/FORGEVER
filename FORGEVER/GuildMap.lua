local _, ns = ...

-- Carte de la guilde : où sont les membres en ligne (onglet « Carte » de la guilde et carte du monde du jeu).
-- Chaque addon envoie la position de son joueur par le canal caché de la guilde (message « L ») : carte du jeu et
-- coordonnées (C_Map.GetBestMapForUnit, C_Map.GetPlayerMapPosition), quand il change de carte, après un
-- déplacement (toutes les 20 s au plus) et toutes les 2 minutes. Les autres la gardent en mémoire seulement.
-- En donjon ou en raid, le jeu ne donne pas de coordonnées : c'est l'entrée de l'instance qui part (les entrées que
-- la carte du jeu affiche, C_EncounterJournal.GetDungeonEntrancesForMap), sinon le dernier endroit dehors avant
-- d'y entrer. En champ de bataille ou en arène : son nom seulement.
-- Seulement les membres qui ont l'addon (fiche reçue, ou position reçue pendant la session). L'un d'eux qui ne
-- partage pas sa position : la zone de la liste de guilde du jeu (GetGuildRosterInfo), au centre de la zone et
-- marquée « approximative » ; un donjon de la liste : son entrée.
-- Sources : MapDocumentation.lua, MapConstantsDocumentation.lua et EncounterJournalDocumentation.lua de Forever ;
-- points sur la carte du jeu par un fournisseur de données (MapCanvasDataProviderMixin, Blizzard_MapCanvas).

local TICK, SEND_MIN, SEND_MAX, SEND_GAP = 10, 20, 120, 5 -- secondes
local KEEP = 330   -- position oubliée sans nouvelles depuis 5 min 30 (envoi toutes les 2 min au plus)
local withAddon = {} -- membres dont un message « L » est arrivé pendant la session
local MOVE = 0.01  -- déplacement qui mérite un envoi : 1 % de la carte
-- Enum.UIMapType (MapConstantsDocumentation.lua de Forever)
local UIMT = { cosmic = 0, world = 1, continent = 2, zone = 3, dungeon = 4 }

local function sharing() return not ns.opts or ns.opts.mapShare ~= false end
local function pinsOn() return not ns.opts or ns.opts.mapPins ~= false end
local function inGuild() local ok, g = pcall(IsInGuild); return ok and g and true or false end

---------------------------------------------------------------------------
-- Cartes du jeu
---------------------------------------------------------------------------
-- Informations d'une carte (gardées : elles ne changent pas pendant la session)
local infoCache = {}
local function mapInfo(id)
  if not (ns.isNum(id) and id > 0 and C_Map and C_Map.GetMapInfo) then return nil end
  local c = infoCache[id]
  if c == nil then
    local ok, i = pcall(C_Map.GetMapInfo, id)
    c = ok and type(i) == "table" and i or false
    infoCache[id] = c
  end
  return c or nil
end
local function bestMap()
  if not (C_Map and C_Map.GetBestMapForUnit) then return nil end
  local ok, id = pcall(C_Map.GetBestMapForUnit, "player")
  return ok and ns.isNum(id) and id > 0 and id or nil
end
-- Carte d'un type donné qui contient celle-ci (sa zone, son continent, le monde)
local function ancestor(id, mtype)
  for _ = 1, 12 do
    local i = mapInfo(id)
    if not (i and ns.isNum(i.mapType)) then return nil end
    if i.mapType == mtype then return id end
    if i.mapType < mtype then return nil end
    id = i.parentMapID
  end
  return nil
end
function ns.GuildMapContinentOf(id) return ancestor(id, UIMT.continent) end
-- Noms comparés sans majuscules, espaces ni ponctuation (« Gouffre de Ragefeu », « Hache-tripes »…)
local function norm(s)
  if not ns.isStr(s) then return "" end
  return (s:lower():gsub("’", ""):gsub("[%s%p]", ""))
end

-- Continents, zones et entrées des donjons et raids (lus une fois)
local index
function ns:GuildMapIndex()
  if index and index.ok then return index end
  local idx = { conts = {}, zones = {}, byName = {}, byJid = {}, entrances = 0, ok = false }
  local w = ancestor(bestMap(), UIMT.world)
  if not w and C_Map and C_Map.GetFallbackWorldMapID then
    local ok, id = pcall(C_Map.GetFallbackWorldMapID)
    w = ok and ns.isNum(id) and id > 0 and id or nil
  end
  idx.world = w
  local function children(id, mtype, all)
    if not (id and C_Map and C_Map.GetMapChildrenInfo) then return {} end
    local ok, list = pcall(C_Map.GetMapChildrenInfo, id, mtype, all)
    return ok and type(list) == "table" and list or {}
  end
  for _, c in ipairs(children(w, UIMT.continent)) do
    if type(c) == "table" and ns.isNum(c.mapID) and (c.mapType == nil or c.mapType == UIMT.continent) then
      idx.conts[#idx.conts + 1] = { id = c.mapID, name = c.name }
    end
  end
  table.sort(idx.conts, function(a, b) return a.id < b.id end)
  local getEnt = C_EncounterJournal and C_EncounterJournal.GetDungeonEntrancesForMap
  for _, c in ipairs(idx.conts) do
    for _, z in ipairs(children(c.id, UIMT.zone, true)) do
      if type(z) == "table" and ns.isNum(z.mapID) and ns.isStr(z.name) then
        local k = norm(z.name)
        if not idx.zones[k] then idx.zones[k] = { map = z.mapID, name = z.name, cont = c.id } end
        local ok, ents = false, nil
        if getEnt then ok, ents = pcall(getEnt, z.mapID) end
        for _, e in ipairs(ok and type(ents) == "table" and ents or {}) do
          local p = type(e) == "table" and e.position
          if type(p) == "table" and ns.isNum(p.x) and ns.isNum(p.y) then
            local ent = { map = z.mapID, x = p.x, y = p.y, name = e.name, cont = c.id }
            local n = norm(e.name)
            if n ~= "" and not idx.byName[n] then idx.byName[n] = ent end
            if ns.isNum(e.journalInstanceID) and not idx.byJid[e.journalInstanceID] then idx.byJid[e.journalInstanceID] = ent end
            idx.entrances = idx.entrances + 1
          end
        end
      end
    end
  end
  idx.ok = #idx.conts > 0
  index = idx
  return idx
end

-- Point (x, y) d'une carte, sur une autre carte : son continent ou le monde (rectangle de la carte), ou une zone
-- voisine (coordonnées du monde). nil : pas sur cette carte (autre continent).
local function vec(x, y)
  if CreateVector2D then
    local ok, v = pcall(CreateVector2D, x, y)
    if ok and v then return v end
  end
  return { x = x, y = y }
end
function ns:GuildMapProject(map, x, y, target)
  if not (ns.isNum(map) and ns.isNum(x) and ns.isNum(y) and ns.isNum(target)) then return nil end
  if map == target then return x, y end
  local ti = mapInfo(target)
  if not ti then return nil end
  if ti.mapType ~= UIMT.world and ti.mapType ~= UIMT.cosmic then
    local a, b = ancestor(map, UIMT.continent), ancestor(target, UIMT.continent)
    if not a or a ~= b then return nil end
  end
  if C_Map.GetMapRectOnMap then
    local ok, l, r, t, b = pcall(C_Map.GetMapRectOnMap, map, target)
    if ok and ns.isNum(l) and ns.isNum(r) and ns.isNum(t) and ns.isNum(b) and r > l and b > t then
      return l + x * (r - l), t + y * (b - t)
    end
  end
  if C_Map.GetWorldPosFromMapPos and C_Map.GetMapPosFromWorldPos then
    local ok1, cont, wp = pcall(C_Map.GetWorldPosFromMapPos, map, vec(x, y))
    if ok1 and cont and wp then
      local ok2, _, mp = pcall(C_Map.GetMapPosFromWorldPos, cont, wp, target)
      if ok2 and type(mp) == "table" and ns.isNum(mp.x) and ns.isNum(mp.y) then return mp.x, mp.y end
    end
  end
  return nil
end

---------------------------------------------------------------------------
-- Ta position
---------------------------------------------------------------------------
local outdoor -- dernier endroit dehors : { map, x, y } (gardé par personnage pour un /reload en donjon)
local function instanceName()
  local ok, name = pcall(GetInstanceInfo)
  return ok and ns.isStr(name) and name or ""
end
-- Entrée de l'instance où tu es : par son numéro du journal des donjons, sinon par son nom
local function entranceHere(name)
  local idx = ns:GuildMapIndex()
  local m = bestMap()
  if m and C_EncounterJournal and C_EncounterJournal.GetInstanceForGameMap then
    local ok, jid = pcall(C_EncounterJournal.GetInstanceForGameMap, m)
    if ok and ns.isNum(jid) and idx.byJid[jid] then return idx.byJid[jid] end
  end
  return idx.byName[norm(name)]
end
function ns:GuildMapMyPosition()
  local okI, inInst, itype = pcall(IsInInstance)
  if okI and inInst then
    local name = instanceName()
    if itype == "pvp" or itype == "arena" then return { kind = "p", inst = name } end
    if not outdoor and ns.db and ns.charKey and type(ns.db.mapLast) == "table" then outdoor = ns.db.mapLast[ns.charKey] end
    local p = entranceHere(name) or (type(outdoor) == "table" and ns.isNum(outdoor.map) and outdoor) or nil
    if p then return { kind = "i", inst = name, map = p.map, x = p.x, y = p.y } end
    return { kind = "i", inst = name }
  end
  local m = bestMap()
  if m and C_Map.GetPlayerMapPosition then
    local ok, pos = pcall(C_Map.GetPlayerMapPosition, m, "player")
    if ok and type(pos) == "table" and ns.isNum(pos.x) and ns.isNum(pos.y) and (pos.x > 0 or pos.y > 0) then
      outdoor = { map = m, x = pos.x, y = pos.y }
      if ns.db and ns.charKey then
        ns.db.mapLast = type(ns.db.mapLast) == "table" and ns.db.mapLast or {}
        ns.db.mapLast[ns.charKey] = outdoor
      end
      return { kind = "o", map = m, x = pos.x, y = pos.y }
    end
  end
  return nil
end

-- « carte^x^y^genre^instance » : x et y en dix-millièmes ; genre o (dehors), i (instance : son entrée),
-- p (champ de bataille, sans coordonnées), h (partage coupé : oublier ma position)
local function clamp(v) return math.max(0, math.min(10000, math.floor(v * 10000 + 0.5))) end
local function encode(p)
  local inst = (p.inst or ""):gsub("[|%^~]", ""):sub(1, 60)
  if p.map and p.x and p.y then return string.format("%d^%d^%d^%s^%s", p.map, clamp(p.x), clamp(p.y), p.kind, inst) end
  return "0^^^" .. p.kind .. "^" .. inst
end

local last = { t = -1e9 }
local function sendPos(force)
  if not (ns._guildSend and inGuild()) then return end
  local now = GetTime()
  if not sharing() then
    -- Partage coupé : les autres oublient ta position tout de suite (une fois)
    if last.sent then ns._guildSend("L", "0^^^h^"); last = { t = now } end
    return
  end
  if now - last.t < SEND_GAP and not force then return end
  local p = ns:GuildMapMyPosition()
  if not p then return end
  local changed = p.kind ~= last.kind or p.map ~= last.map or p.inst ~= last.inst
  local moved = p.x and last.x and (math.abs(p.x - last.x) + math.abs(p.y - last.y)) > MOVE
  if force or changed or now - last.t >= SEND_MAX or (moved and now - last.t >= SEND_MIN) then
    ns._guildSend("L", encode(p))
    last = { t = now, kind = p.kind, map = p.map, x = p.x, y = p.y, inst = p.inst, sent = true }
  end
end
ns._GuildMapSend = sendPos

---------------------------------------------------------------------------
-- Positions des autres
---------------------------------------------------------------------------
local pos = {} -- [nom complet] = { kind, map, x, y, inst, t }
local replyPending = false
local function refreshSoon()
  if ns._GuildMapRedrawSoon then pcall(ns._GuildMapRedrawSoon) end
  if ns._GuildMapPinsRefresh then pcall(ns._GuildMapPinsRefresh) end
end
-- Un membre qui arrive : il reçoit ta position sans attendre ton prochain envoi
local function replySoon()
  if replyPending or not sharing() or GetTime() - last.t < 15 then return end
  replyPending = true
  C_Timer.After(3 + math.random() * 5, function() replyPending = false; sendPos(true) end)
end
function ns:GuildMapMessage(sender, payload)
  if not (ns.isStr(sender) and ns.isStr(payload)) then return end
  local map, x, y, kind, inst = payload:match("^(%d*)%^(%d*)%^(%d*)%^(%a)%^?(.*)$")
  if not (kind == "o" or kind == "i" or kind == "p" or kind == "h") then return end
  withAddon[sender] = true
  local known = pos[sender] ~= nil
  if kind == "h" then
    pos[sender] = nil
  else
    local e = { kind = kind, t = GetTime() }
    inst = (inst or ""):gsub("|", ""):sub(1, 60)
    if inst ~= "" then e.inst = inst end
    map, x, y = tonumber(map), tonumber(x), tonumber(y)
    if map and x and y and map > 0 and x <= 10000 and y <= 10000 then e.map, e.x, e.y = map, x / 10000, y / 10000 end
    pos[sender] = e
    if not known then replySoon() end
  end
  refreshSoon()
end

-- Zone de la position partagée d'un membre (Guild.lua) : la liste du jeu est souvent en retard ; nil : pas de position récente
function ns.GuildMapZoneOf(name)
  local e = pos[name]
  if not e or GetTime() - e.t > KEEP then return nil end
  if e.kind ~= "o" then return ns.isStr(e.inst) and e.inst ~= "" and e.inst or nil end
  local ok, info = pcall(C_Map.GetMapInfo, e.map)
  return ok and type(info) == "table" and ns.isStr(info.name) and info.name ~= "" and info.name or nil
end

-- Membres en ligne : ceux qui sont sur la carte « target » (x, y de 0 à 1) et les autres (ailleurs, en champ de
-- bataille, position inconnue). Chaque membre : name, class, level, zone, kind (o / i / p), inst, approx, me, map.
function ns:GuildMapMembers(target)
  local roster = ns:GuildRoster() or {}
  local idx = ns:GuildMapIndex()
  local myName = ns.GuildMe and ns.GuildMe()
  local recs = ns.GuildMembersAndMe and ns:GuildMembersAndMe() or {}
  local now = GetTime()
  local on, off = {}, {}
  for name, r in pairs(roster) do
    local e = pos[name]
    if e and (now - e.t > KEEP or not r.online) then pos[name], e = nil, nil end
    -- (membres sans l'addon : ni sur la carte, ni ailleurs)
    if r.online and (name == myName or e or withAddon[name] or recs[name]) then
      local m = { name = name, class = r.class, level = r.level, zone = r.zone, me = name == myName }
      if m.me then e = ns:GuildMapMyPosition() end
      local map, x, y
      if e then
        m.kind, m.inst, m.shared, map, x, y = e.kind, e.inst, true, e.map, e.x, e.y
        -- La zone de son point : la liste de guilde du jeu est souvent en retard (« Tanaris » écrit, point à Durotar)
        if e.kind ~= "o" then if ns.isStr(e.inst) and e.inst ~= "" then m.zone = e.inst end
        elseif map then
          local okZ, info = pcall(C_Map.GetMapInfo, map)
          if okZ and type(info) == "table" and ns.isStr(info.name) and info.name ~= "" then m.zone = info.name end
        end
      end
      if not map and m.kind ~= "p" then
        local z = norm(r.zone)
        local ent, zone = z ~= "" and idx.byName[z], z ~= "" and idx.zones[z]
        if ent then map, x, y, m.kind, m.inst = ent.map, ent.x, ent.y, "i", m.inst or r.zone
        elseif zone then map, x, y, m.approx = zone.map, 0.5, 0.5, true end
      end
      m.map, m.rx, m.ry = map, x, y -- (rx, ry : sa place sur sa propre carte)
      if map and target then
        local px, py = ns:GuildMapProject(map, x, y, target)
        if px and px >= 0 and px <= 1 and py >= 0 and py <= 1 then m.x, m.y = px, py end
      end
      if m.x then on[#on + 1] = m else off[#off + 1] = m end
    end
  end
  local function byName(a, b) return a.name < b.name end
  table.sort(on, byName); table.sort(off, byName)
  return on, off
end

---------------------------------------------------------------------------
-- Points et infobulle (onglet « Carte » et carte du jeu)
---------------------------------------------------------------------------
local MASK = "Interface\\CHARACTERFRAME\\TempPortraitAlphaMask"
local function classRGB(class)
  local c = (C_ClassColor and C_ClassColor.GetClassColor and class and C_ClassColor.GetClassColor(class))
    or (RAID_CLASS_COLORS and RAID_CLASS_COLORS[class or ""])
  if c then return c.r, c.g, c.b end
  return 0.85, 0.85, 0.85
end
ns.GuildMapClassRGB = classRGB
local function round(tex, owner)
  if not owner.CreateMaskTexture then return end
  local ok, mk = pcall(owner.CreateMaskTexture, owner)
  if not (ok and mk) then return end
  pcall(mk.SetTexture, mk, MASK, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
  mk:SetAllPoints(tex)
  pcall(tex.AddMaskTexture, tex, mk)
end
-- (22/12/2026, « les icônes des membres en ligne ne vont pas ») Une icône recadrée (SetTexCoord) puis arrondie par SetMask
-- s'affiche en rayures dans le jeu : icône recadrée, donc arrondie par une vraie texture de masque, ici.
ns.RoundIcon = round
-- Rond de la couleur de sa classe ; contour doré : dans une instance ; blanc : toi ; pâle : zone seulement
function ns.GuildMapDot(parent, size)
  local d = CreateFrame("Button", nil, parent)
  d:SetSize(size, size)
  d.ring = d:CreateTexture(nil, "ARTWORK"); d.ring:SetAllPoints()
  d.fill = d:CreateTexture(nil, "OVERLAY")
  local inset = math.max(2, math.floor(size / 6))
  d.fill:SetPoint("TOPLEFT", inset, -inset); d.fill:SetPoint("BOTTOMRIGHT", -inset, inset)
  round(d.ring, d); round(d.fill, d)
  d.member = false
  d:SetScript("OnEnter", function(self) ns.GuildMapTooltip(self, self.member) end)
  d:SetScript("OnLeave", function() GameTooltip:Hide() end)
  return d
end
function ns.GuildMapPaint(d, m)
  d.member = m
  local r, g, b = classRGB(m.class)
  d.fill:SetColorTexture(r, g, b, m.approx and 0.45 or 1)
  if m.me then d.ring:SetColorTexture(1, 1, 1, 1)
  elseif m.kind == "i" then d.ring:SetColorTexture(1, 0.82, 0, 1)
  else d.ring:SetColorTexture(0, 0, 0, m.approx and 0.5 or 0.9) end
end
function ns.GuildMapTooltip(owner, m)
  if not m then return end
  GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
  local r, g, b = classRGB(m.class)
  GameTooltip:AddLine(ns.ShortName(m.name) .. (m.me and (" (" .. ns.Tr("toi") .. ")") or ""), r, g, b)
  if ns.isNum(m.level) and m.level > 0 then GameTooltip:AddLine(ns.Tr("Niveau") .. " " .. m.level, 0.8, 0.8, 0.85) end
  if m.kind == "i" then
    if ns.isStr(m.inst) and m.inst ~= "" then GameTooltip:AddLine(m.inst, 1, 0.82, 0) end
    ns.TrAdd(GameTooltip, "En donjon ou en raid : montré à l'entrée sur la carte", 0.6, 0.6, 0.65, true)
  elseif m.kind == "p" then
    if ns.isStr(m.inst) and m.inst ~= "" then GameTooltip:AddLine(m.inst, 1, 0.82, 0) end
    ns.TrAdd(GameTooltip, "En champ de bataille", 0.6, 0.6, 0.65)
  elseif ns.isStr(m.zone) and m.zone ~= "" then
    GameTooltip:AddLine(m.zone, 0.8, 0.8, 0.85)
  end
  if m.approx then
    ns.TrAdd(GameTooltip, "Position approximative : sa zone dans la liste de guilde (partage de position coupé)", 0.6, 0.6, 0.65, true)
  end
  if owner.openSheet then ns.TrAdd(GameTooltip, "Clic : sa fiche", 0.55, 0.55, 0.6) end
  GameTooltip:Show()
end

---------------------------------------------------------------------------
-- Points sur la carte du monde du jeu (touche M)
-- Dessinés par-dessus la carte, comme les repères des lieux (ConfortLieux.lua) : elle est suivie (HookScript,
-- hooksecurefunc) sans que rien n'y soit inscrit. Ajoutés comme « fournisseur de données » (AddDataProvider), ils
-- faisaient passer chaque mise à jour de la carte au nom de FORGEVER : en combat, ses propres repères étaient alors
-- bloqués par le jeu (SetPassThroughButtons).
---------------------------------------------------------------------------
local hookedMap = false
local function setupWorldMap()
  local map = WorldMapFrame
  if hookedMap or not (type(map) == "table" and map.HookScript and hooksecurefunc and type(map.OnMapChanged) == "function") then return end
  hookedMap = true
  local dots, holder = {}, nil
  local function refresh()
    for _, d in ipairs(dots) do d:Hide() end
    if not (map:IsShown() and pinsOn() and inGuild()) then return end
    local id = map.GetMapID and map:GetMapID()
    local canvas = map.ScrollContainer and map.ScrollContainer.Child
    if not (ns.isNum(id) and canvas) then return end
    if not holder then
      holder = CreateFrame("Frame", nil, canvas)
      holder:SetAllPoints(canvas)
    end
    -- Au-dessus des terres explorées (elles cachaient les points) et de nos repères, sous les quêtes du jeu
    holder:SetFrameLevel((ns.MapPinLevel and ns.MapPinLevel() or 2017) + 3)
    local cs = map.GetCanvasScale and map:GetCanvasScale()
    local scale = 1 / ((ns.isNum(cs) and cs > 0) and cs or 1)
    local w, h = canvas:GetWidth(), canvas:GetHeight()
    if not (ns.isNum(w) and ns.isNum(h) and w > 0 and h > 0) then return end
    local n = 0
    local list = (ns:GuildMapMembers(id))
    -- Carte d'un seul tenant à l'écran (27/12/2026) : tout Azeroth d'un coup, donc tous les membres, chacun à sa
    -- place convertie depuis sa propre carte (CarteOpenMap.lua)
    local bridge = ns.MapBridge
    if bridge and bridge.on() then
      local on, off = ns:GuildMapMembers(nil)
      list = {}
      for _, t in ipairs({ on, off }) do
        for _, m in ipairs(t) do
          local x, y
          if m.map and m.rx and m.ry then x, y = bridge.place(m.map, m.rx, m.ry, id) end
          if x and y then m.x, m.y = x, y; list[#list + 1] = m end
        end
      end
    end
    for _, m in ipairs(list) do
      -- (toi : la flèche du jeu)
      if not m.me then
        n = n + 1
        local d = dots[n]
        if not d then d = ns.GuildMapDot(holder, 12); dots[n] = d end
        ns.GuildMapPaint(d, m)
        d:SetScale(scale)
        d:ClearAllPoints()
        d:SetPoint("CENTER", holder, "TOPLEFT", w * m.x / scale, -h * m.y / scale)
        d:Show()
      end
    end
  end
  local function safe() pcall(refresh) end
  map:HookScript("OnShow", safe)
  hooksecurefunc(map, "OnMapChanged", safe)
  if type(map.OnCanvasScaleChanged) == "function" then hooksecurefunc(map, "OnCanvasScaleChanged", safe) end
  if ns.MapBridge then ns.MapBridge.onChange(safe) end
  local pending = false
  ns._GuildMapPinsRefresh = function()
    if pending or not map:IsShown() then return end
    pending = true
    C_Timer.After(1, function() pending = false; if map:IsShown() then safe() end end)
  end
end
ns._GuildMapSetupWorldMap = setupWorldMap

---------------------------------------------------------------------------
-- Démarrage (partie « Guilde ») : envoi régulier, points sur la carte du jeu
---------------------------------------------------------------------------
ns.DeferModule("guild", function()
  -- Sans les fonctions de position du jeu (ou hors du jeu), rien n'est envoyé
  if not (C_Map and C_Map.GetBestMapForUnit and C_Map.GetPlayerMapPosition and C_Timer and C_Timer.NewTicker) then return end
  C_Timer.After(12, function()
    pcall(setupWorldMap)
    pcall(sendPos)
    C_Timer.NewTicker(TICK, function()
      pcall(sendPos)
      if ns._GuildMapRedraw then pcall(ns._GuildMapRedraw) end
    end)
  end)
  -- Carte du jeu chargée plus tard (addon de Blizzard à la demande)
  local f = CreateFrame("Frame")
  pcall(f.RegisterEvent, f, "ADDON_LOADED")
  f:SetScript("OnEvent", function(_, _, name) if name == "Blizzard_WorldMap" then pcall(setupWorldMap) end end)
end)
