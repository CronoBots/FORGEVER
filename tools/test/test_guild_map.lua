-- Carte de la guilde (onglet « Carte » et carte du monde du jeu) : chaque addon envoie la position de son joueur
-- (message « L ») ; en donjon, l'entrée du donjon ; en champ de bataille, son nom seulement ; partage coupé : les
-- autres l'oublient. Membres sans l'addon : la zone de la liste de guilde (centre de la zone, approximatif) ou
-- l'entrée du donjon de la liste. Onglet : une seule carte, le monde, en tuiles du jeu, avec chaque continent
-- détaillé (zones) posé à sa place, bords fondus ; un point par membre en ligne (clic : sa fiche).
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
CLOCK = 1000
function GetTime() return CLOCK end
local fails = 0
local function check(label, ok) print((ok and "OK     " or "ÉCHEC  ") .. label); if not ok then fails = fails + 1 end end
local function near(a, b) return type(a) == "number" and math.abs(a - b) < 1e-6 end

-- Cartes du jeu (numéros et noms de test) : monde, deux continents, des zones, un donjon dans Orgrimmar
local MAPS = {
  [947] = { "Azeroth", 1, 0 },
  [1414] = { "Kalimdor", 2, 947 }, [1415] = { "Royaumes de l'Est", 2, 947 },
  [1411] = { "Durotar", 3, 1414 }, [1413] = { "Les Tarides", 3, 1414 }, [1454] = { "Orgrimmar", 3, 1414 },
  [1429] = { "Forêt d'Elwynn", 3, 1415 },
  [213] = { "Gouffre de Ragefeu", 4, 1454 },
}
-- Rectangle de chaque carte sur sa carte parente : minX, maxX, minY, maxY
local RECT = {
  [1414] = { 0, 0.5, 0, 1 }, [1415] = { 0.5, 1, 0, 1 },
  [1411] = { 0.6, 0.7, 0.4, 0.55 }, [1413] = { 0.45, 0.6, 0.4, 0.7 }, [1454] = { 0.6, 0.65, 0.35, 0.4 },
  [1429] = { 0.4, 0.5, 0.75, 0.85 }, [213] = { 0.4, 0.6, 0.4, 0.6 },
}
local function rectOn(id, top)
  if id == top then return 0, 1, 0, 1 end
  local m, r = MAPS[id], RECT[id]
  if not (m and r and m[3] ~= 0) then return nil end
  local l, rr, t, b = rectOn(m[3], top)
  if not l then return nil end
  return l + r[1] * (rr - l), l + r[2] * (rr - l), t + r[3] * (b - t), t + r[4] * (b - t)
end
ME = { map = 1411, x = 0.4, y = 0.6 }
C_Map = {
  GetAreaInfo = function(id) return "Zone" .. id end,
  GetMapInfo = function(id) local m = MAPS[id]; return m and { mapID = id, name = m[1], mapType = m[2], parentMapID = m[3] } end,
  GetBestMapForUnit = function() return ME.map end,
  GetPlayerMapPosition = function(map) if ME.inst or map ~= ME.map then return nil end return { x = ME.x, y = ME.y } end,
  GetFallbackWorldMapID = function() return 947 end,
  GetMapChildrenInfo = function(id, mtype, all)
    local out = {}
    for cid, m in pairs(MAPS) do
      local p, ok = m[3], false
      while p and p ~= 0 do if p == id then ok = true; break end; if not all then break end; p = MAPS[p] and MAPS[p][3] end
      if ok and (not mtype or m[2] == mtype) then out[#out + 1] = { mapID = cid, name = m[1], mapType = m[2], parentMapID = m[3] } end
    end
    return out
  end,
  GetMapRectOnMap = function(id, top) return rectOn(id, top) end,
  GetMapArtLayers = function() return { { layerWidth = 1002, layerHeight = 668, tileWidth = 256, tileHeight = 256 } } end,
  GetMapArtLayerTextures = function(id) local t = {} for i = 1, 12 do t[i] = id * 100 + i end return t end,
}
C_EncounterJournal = {
  GetDungeonEntrancesForMap = function(id)
    if id == 1454 then return { { areaPoiID = 1, position = { x = 0.5, y = 0.6 }, name = "Gouffre de Ragefeu", description = "",
      atlasName = "", journalInstanceID = 226 } } end
    return {}
  end,
  GetInstanceForGameMap = function(id) if id == 213 then return 226 end end,
}
function IsInInstance() if ME.inst then return true, ME.itype end return false, "none" end
function GetInstanceInfo() return ME.inst or "Kalimdor" end

-- Liste de guilde : nom, rang, n° de rang, niveau, classe affichée, zone, notes, en ligne, statut, classe
local function R(name, class, zone, online) return { name .. "-Hurlesang", "Membre", 3, 60, "", zone, "", "", online, 0, class } end
GUILD_ROSTER = {
  { "Drakotan-Hurlesang", "Officier", 1, 60, "", "Durotar", "", "", true, 0, "HUNTER" },
  R("Aube", "PRIEST", "Les Tarides", true), R("Brax", "WARRIOR", "Orgrimmar", true),
  R("Cael", "MAGE", "Gouffre de Ragefeu", true), R("Dun", "ROGUE", "Gouffre de Ragefeu", true),
  R("Elo", "DRUID", "Forêt d'Elwynn", true), R("Fen", "SHAMAN", "Vallée d'Alterac", true),
  R("Gor", "WARLOCK", "Durotar", false), R("Hil", "PALADIN", "Zone inconnue", true),
}

-- Points posés et couleurs (le cadre imité ne les garde pas)
MockFrame.SetPoint = function(self, ...) self._pt = { ... }; local l = rawget(self, "_pts") or {}; rawset(self, "_pts", l); table.insert(l, { ... }) end
MockFrame.ClearAllPoints = function(self) self._pt, self._pts = nil, nil end
MockFrame.SetScale = function(self, s) self._scale = s end
MockFrame.SetColorTexture = function(self, ...) self._color = { ... } end
MockFrame.SetTexture = function(self, t) self._tex = t end
MockFrame.SetSize = function(self, w, h) self._w, self._h = w, h end
MockFrame.SetTexCoord = function(self, ...) self._tc = { ... } end
MockFrame.SetVertexColor = function(self, ...) self._vc = { ... }; self._grad = nil end
MockFrame.SetGradient = function(self, o, a, b) self._grad = { o, a, b }; self._vc = nil end
CreateColor = CreateColor or function(r, g, b, a) return { r = r, g = g, b = b, a = a } end

ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
local function sentL()
  local out = {}
  for _, s in ipairs(SENT) do local b = s[2]:match("^1~L~(.*)$"); if b then out[#out + 1] = b end end
  return out
end
local function lastL() local l = sentL(); return l[#l], #l end

-- 1. Envoi de ta position
local b, n0 = lastL()
check("position envoyée à la connexion : Durotar, 40,00 / 60,00", b == "1411^4000^6000^o^")
CLOCK = CLOCK + 10; ns._GuildMapSend(); RunTimers()
check("10 s plus tard, sans bouger : rien de plus", select(2, lastL()) == n0)
CLOCK = CLOCK + 15; ME.x = 0.403; ns._GuildMapSend(); RunTimers()
check("petit pas (0,3 %) : rien", select(2, lastL()) == n0)
ME.x = 0.42; ns._GuildMapSend(); RunTimers()
b = lastL()
check("déplacement de 2 % après 20 s : envoyé", b == "1411^4200^6000^o^")
local _, n1 = lastL()
CLOCK = CLOCK + 121; ns._GuildMapSend(); RunTimers()
check("2 minutes sans bouger : renvoyée", select(2, lastL()) == n1 + 1)

-- 2. En donjon : l'entrée du donjon ; donjon sans entrée connue : le dernier endroit dehors ; champ de bataille
CLOCK = CLOCK + 6; ME.inst, ME.itype, ME.map = "Gouffre de Ragefeu", "party", 213; ns._GuildMapSend(); RunTimers()
check("en donjon : l'entrée du Gouffre de Ragefeu (carte d'Orgrimmar)", lastL() == "1454^5000^6000^i^Gouffre de Ragefeu")
CLOCK = CLOCK + 6; ME.inst, ME.map = "Caverne inconnue", nil; ns._GuildMapSend(); RunTimers()
check("donjon sans entrée connue : là où tu étais dehors", lastL() == "1411^4200^6000^i^Caverne inconnue")
CLOCK = CLOCK + 6; ME.inst, ME.itype = "Vallée d'Alterac", "pvp"; ns._GuildMapSend(); RunTimers()
check("champ de bataille : son nom, sans coordonnées", lastL() == "0^^^p^Vallée d'Alterac")
CLOCK = CLOCK + 6; ME.inst, ME.itype, ME.map = nil, nil, 1411; ns._GuildMapSend(); RunTimers()
check("de retour dehors : position envoyée", lastL() == "1411^4200^6000^o^")

-- 3. Partage coupé : un message pour que les autres oublient ta position, puis plus rien
ns.opts.mapShare = false
CLOCK = CLOCK + 6; ns._GuildMapSend(); RunTimers()
local _, nh = lastL()
check("partage coupé : « oublie ma position » envoyé", lastL() == "0^^^h^")
CLOCK = CLOCK + 200; ME.x = 0.6; ns._GuildMapSend(); RunTimers()
check("partage coupé : plus aucune position", select(2, lastL()) == nh)
ns.opts.mapShare = true

-- 4. Positions reçues
local function L(name, body) ns:OnGuildMessage("WFOG", "1~L~" .. body, "GUILD", name .. "-Hurlesang") end
L("Aube", "1413^5000^5000^o^"); L("Dun", "1454^5000^6000^i^Gouffre de Ragefeu")
L("Elo", "1429^5000^5000^o^"); L("Fen", "0^^^p^Vallée d'Alterac"); L("Gor", "1411^1000^1000^o^")
L("Cael", "0^^^h^") -- (addon, partage coupé)
ME.x = 0.4
local on, off = ns:GuildMapMembers(1414)
local by = {}
for _, m in ipairs(on) do by[m.name:match("^[^-]+")] = m end
for _, m in ipairs(off) do by[m.name:match("^[^-]+")] = by[m.name:match("^[^-]+")] or m end
local names = {}
for _, m in ipairs(on) do names[#names + 1] = m.name:match("^[^-]+") end
check("Kalimdor : toi, Aube, Cael, Dun ; pas Brax, sans l'addon (" .. table.concat(names, ", ") .. ")", table.concat(names, ",") == "Aube,Cael,Drakotan,Dun")
check("Aube (addon, Les Tarides 50/50) : à sa place sur le continent", near(by.Aube.x, 0.525) and near(by.Aube.y, 0.55) and not by.Aube.approx)
check("Brax, Hil (sans l'addon) : nulle part, ni sur la carte ni ailleurs", by.Brax == nil and by.Hil == nil)
check("Cael (addon, partage coupé, au Gouffre de Ragefeu) : à l'entrée du donjon", near(by.Cael.x, 0.625) and near(by.Cael.y, 0.38)
  and by.Cael.kind == "i" and not by.Cael.approx)
check("Dun (addon, en donjon) : à l'entrée aussi", near(by.Dun.x, 0.625) and by.Dun.kind == "i" and by.Dun.inst == "Gouffre de Ragefeu")
check("toi : ta position du moment", by.Drakotan.me and near(by.Drakotan.x, 0.64) and near(by.Drakotan.y, 0.49))
check("ailleurs : Elo (autre continent), Fen (champ de bataille)", #off == 2
  and by.Elo.map == 1429 and not by.Elo.x and by.Fen.kind == "p")
check("Gor (hors ligne) : nulle part", by.Gor == nil)
local onW = ns:GuildMapMembers(947)
local elo
for _, m in ipairs(onW) do if m.name:find("^Elo") then elo = m end end
check("monde : Elo à sa place (Royaumes de l'Est, à droite)", elo and near(elo.x, 0.5 + 0.45 * 0.5) and near(elo.y, 0.8))
L("Aube", "0^^^h^")
on = ns:GuildMapMembers(1414)
for _, m in ipairs(on) do if m.name:find("^Aube") then by.Aube = m end end
check("Aube coupe son partage : sa zone seulement (centre des Tarides)", by.Aube.approx and near(by.Aube.x, 0.525) and near(by.Aube.y, 0.55))
L("Aube", "1413^5000^5000^o^")

-- 5. Onglet « Carte » de la guilde : une seule carte, le monde, avec les continents détaillés posés dessus
ns:ShowHub("g:map")
local W = WFOHubFrame
local f = W.gmap
check("onglet Carte affiché, sans liste dessous", f and f._shown and not W.scroll._shown)
local labels = {}
for _, bt in ipairs(W.toolButtons) do if bt._shown then labels[#labels + 1] = bt.text:GetText() end end
check("une seule carte : pas de boutons de continents (" .. table.concat(labels, " | ") .. ")", #labels == 0)
check("la carte monte à la place des boutons", rawget(f, "_pts") and f._pts[1][5] == -100 + 40)
check("carte : Azeroth (le monde)", W.gMapID == 947)
local wdots = 0
for _, d in ipairs(f.dots) do if d._shown then wdots = wdots + 1 end end
check("Azeroth : tous ceux qui ont une position (5)", wdots == 5)
check("rien sous la carte : ni « Ailleurs », ni légende", rawget(f, "foot") == nil)
check("points plus petits (9)", f.dots[1]._w == 9)
local tiles = 0
for _, t in ipairs(f.tiles) do if t._shown then tiles = tiles + 1 end end
check("fond : 12 tuiles du monde, rangée par rangée", tiles == 12 and f.tiles[5]._tex == 94705 and f.tiles[5]._pt and f.tiles[5]._pt[4] == 0)
-- Continents détaillés : morceaux de leurs tuiles, dans leur partie terrestre (zones + 1 %), à leur place sur le monde
-- (Kalimdor : moitié gauche du monde, zones de 45 à 70 % / 35 à 70 %, Orgrimmar compris ; Royaumes de l'Est :
-- moitié droite, Elwynn, et 9 % du monde de plus à l'ouest pour couvrir le nom peint sur le monde)
local vw, vh = f.vw, f.vh
local kal, ek, inside, coords, faded, opaque = 0, 0, true, true, 0, 0
local ekLeft
for _, p in ipairs(f.pieces) do
  if p._shown then
    local x, y = p._pt[4], -p._pt[5]
    local cont = math.floor(p._tex / 100)
    local box = cont == 1414 and { 0.44 * 0.5, 0.71 * 0.5, 0.34, 0.71 } or { 0.5 + 0.39 * 0.5 - 0.09, 0.5 + 0.51 * 0.5, 0.74, 0.86 }
    if cont == 1414 then kal = kal + 1 elseif cont == 1415 then ek = ek + 1; ekLeft = math.min(ekLeft or x, x) end
    if x < box[1] * vw - 0.5 or x + p._w > box[2] * vw + 0.5 or y < box[3] * vh - 0.5 or y + p._h > box[4] * vh + 0.5 then inside = false end
    local tc = rawget(p, "_tc")
    if not (tc and tc[1] >= -1e-6 and tc[2] <= 1 + 1e-6 and tc[3] >= -1e-6 and tc[4] <= 1 + 1e-6 and tc[2] > tc[1]) then coords = false end
    if rawget(p, "_grad") then faded = faded + 1 elseif rawget(p, "_vc") and p._vc[4] == 1 then opaque = opaque + 1 end
  end
end
check("continents détaillés posés : Kalimdor (" .. kal .. " morceaux) et Royaumes de l'Est (" .. ek .. ")", kal > 0 and ek > 0)
check("morceaux dans la partie terrestre de leur continent, à sa place sur le monde", inside)
check("Royaumes de l'Est : étendus à l'ouest sur le nom peint du monde", ekLeft and math.abs(ekLeft - (0.5 + 0.39 * 0.5 - 0.09) * vw) < 1)
check("morceaux : coordonnées dans leur tuile", coords)
check("bords fondus (" .. faded .. " morceaux en dégradé), cœur opaque (" .. opaque .. ")", faded > 0 and opaque > 0)
local dots = {}
for _, d in ipairs(f.dots) do if d._shown then dots[#dots + 1] = d end end
local cael, dun
for _, d in ipairs(dots) do
  if d.member.name:find("^Cael") then cael = d elseif d.member.name:find("^Dun") then dun = d end
end
check("deux membres à la même entrée : points écartés", cael and dun and cael._pt and dun._pt
  and (cael._pt[4] ~= dun._pt[4] or cael._pt[5] ~= dun._pt[5]))
check("deux membres au même endroit : noms de côtés différents", cael.label._pt[1] ~= dun.label._pt[1], tostring(cael.label._pt[1]) .. " / " .. tostring(dun.label._pt[1]))
check("contour doré en donjon", dun.ring._color[1] == 1 and dun.ring._color[2] == 0.82)
check("sous-titre : 4 autres membres sur cette carte (toi en plus dans la liste)", W.pageSub:GetText():find("^4 autres membres sur cette carte%.") ~= nil)
-- Infobulle et clic
GameTooltip.lines = {}
GameTooltip.AddLine = function(self, t) table.insert(self.lines, t) end
dun._scripts.OnEnter(dun)
local tip = table.concat(GameTooltip.lines, " | ")
check("infobulle : nom, donjon, « montré à l'entrée », clic", tip:find("^Dun") and tip:find("Gouffre de Ragefeu", 1, true)
  and tip:find("entrée", 1, true) and tip:find("Clic : sa fiche", 1, true))
local aubeDot
for _, d in ipairs(dots) do if d.member.name:find("^Aube") then aubeDot = d end end
aubeDot._scripts.OnClick(aubeDot)
check("clic sur un point : sa fiche, retour vers la carte", W.gtab == "members" and W.gMember == "Aube-Hurlesang" and W.gBack == "map")
check("carte cachée sur les autres onglets", not f._shown)
ns:ShowHub("g:map")
check("retour sur la carte : le monde, mêmes continents", W.gMapID == 947 and f.pieces[1]._shown)

-- 6. Points sur la carte du monde du jeu : dessinés par-dessus, rien d'inscrit dans la carte du jeu (un « fournisseur de
-- données » à nous la faisait passer au nom de FORGEVER, ses repères bloqués en combat)
WorldMapFrame = MockFrame.new("WorldMapFrame"); WorldMapFrame._shown = true
WorldMapFrame.AddDataProvider = function() error("rien ne doit être inscrit dans la carte du jeu") end
WorldMapFrame.GetMapID = function() return 1414 end
local canvas = MockFrame.new()
canvas.GetWidth = function() return 1000 end; canvas.GetHeight = function() return 668 end
WorldMapFrame.ScrollContainer = MockFrame.new(); WorldMapFrame.ScrollContainer.Child = canvas
WorldMapFrame.GetCanvasScale = function() return 2 end
WorldMapFrame.OnMapChanged = function() end
WorldMapFrame.OnCanvasScaleChanged = function() end
hooksecurefunc = hooksecurefunc or function(a, b, c)
  if type(a) == "string" then local old = _G[a]; _G[a] = function(...) local r = old(...); b(...); return r end
  else local old = a[b]; a[b] = function(...) local r = old(...); c(...); return r end end
end
-- Points créés à part (pas exposés) : comptés à leur création
local made = {}
local orig = ns.GuildMapDot
ns.GuildMapDot = function(...) local d = orig(...); made[#made + 1] = d; return d end
ns._GuildMapSetupWorldMap()
local P = { RefreshAllData = function() WorldMapFrame:OnMapChanged() end }
P:RefreshAllData()
local function shownPins()
  local out = {}
  for _, d in ipairs(made) do if d._shown then out[#out + 1] = d end end
  return out
end
local pins = shownPins()
local aube
for _, d in ipairs(pins) do if d.member.name:find("^Aube") then aube = d end end
check("carte du jeu : 3 points sur Kalimdor (toi : la flèche du jeu ; personne sans l'addon)", #pins == 3)
check("point de taille fixe quel que soit le zoom (échelle 1/2 au zoom 2), à sa place", aube and aube._scale == 0.5
  and aube._pt and aube._pt[2] ~= nil and near(aube._pt[4], 1050) and near(aube._pt[5], -0.55 * 668 * 2))
ns.opts.mapPins = false
P:RefreshAllData()
check("réglage coupé : plus de points sur la carte du jeu", #shownPins() == 0)
ns.opts.mapPins = true
-- Carte d'un seul tenant à l'écran (27/12/2026) : tout Azeroth d'un coup, chaque membre à sa place convertie
do
  P:RefreshAllData()
  local plain = #shownPins()
  local heard = {}
  OpenMapAPI = {
    IsStitched = function() return true end,
    GetView = function() return 0.5, 0.5, 4 end,
    MapAt = function() return 1411 end,
    WorldFromMap = function(m, x, y) return x / 2, y / 2 end,
    MapFromWorld = function(m, u, v) return u + 1, v end,
    ArtTopLevel = function() return 5000 end,
    RegisterCallback = function(owner, event, fn) heard[#heard + 1] = { event, fn } end,
  }
  local keep = WorldMapFrame.GetMapID
  WorldMapFrame.GetMapID = function() return 99999 end -- (la carte hôte : pas une zone)
  P:RefreshAllData()
  local all = shownPins()
  local on, off = ns:GuildMapMembers(nil)
  local want = 0
  for _, t in ipairs({ on, off }) do for _, m in ipairs(t) do if m.map and m.rx and not m.me then want = want + 1 end end end
  check("carte d'un seul tenant : tous les membres qui ont une position, pas seulement un continent", #all == want and want >= plain and want >= 3)
  local d = all[1]
  check("… à la place convertie depuis sa propre carte", d and near(d.member.x, d.member.rx / 2 + 1) and near(d.member.y, d.member.ry / 2))
  OpenMapAPI.WorldFromMap = function() error("changé") end
  P:RefreshAllData()
  check("interface de cette carte qui échoue : pas d'erreur, aucun point mal placé", #shownPins() == 0)
  OpenMapAPI = nil
  WorldMapFrame.GetMapID = keep
  P:RefreshAllData()
  check("sans elle : comme avant", #shownPins() == plain)
end
ns.GuildMapDot = orig

-- 6 bis. Liste de guilde en retard : la zone écrite est celle du point
do
  local real = ns.GuildRoster
  ns.GuildRoster = function(...)
    local out = {}
    for name, r in pairs(real(...)) do local c = {}; for k, v in pairs(r) do c[k] = v end; if name:find("^Aube") then c.zone = "Durotar" end; out[name] = c end
    return out
  end
  L("Aube", "1413^5000^5000^o^")
  local a; for _, m in ipairs((ns:GuildMapMembers(1414))) do if m.name:find("^Aube") then a = m end end
  check("liste en retard : la zone du point (Les Tarides), pas celle de la liste", a and a.zone == "Les Tarides", a and a.zone)
  ns.GuildRoster = real
end

-- 7. Positions oubliées après 5 min 30 sans nouvelles
CLOCK = CLOCK + 400
on, off = ns:GuildMapMembers(1415)
local e2
for _, m in ipairs(on) do if m.name:find("^Elo") then e2 = m end end
check("Elo sans nouvelles : sa zone seulement (approximatif)", e2 and e2.approx and not e2.shared)

if fails > 0 then print("LUA ERROR " .. fails .. " échec(s)") else print("CARTE OK") end
