-- FORGEVER — page Familiers, la galerie : chaque bête en carte avec son portrait, et sa fiche à droite (modèle 3D, vitesse
-- d'attaque, techniques qu'elle enseigne, lieux, repas, comparaison avec ton familier) ; « Pour toi » (la bête à
-- apprivoiser pour chaque rang qui te manque) ; les apparences ; le plan de dressage. Données : BetesData.lua.
-- HubFamiliers.lua appelle ns._PetViews[vue](liste, recherche, premier bouton libre).
local ADDON, ns = "FORGEVER", FORGEVER_NS -- (module Familiers : la table partagée de FORGEVER, Data.lua)

---------------------------------------------------------------------------
-- Les bêtes (lues une fois)
---------------------------------------------------------------------------
local ALL, BY = nil, {}
local fams -- [famille] = { bêtes, apparences (ordre des données), bête montrée }
local function split(s, sep) local out = {}; for w in (s or ""):gmatch("[^" .. sep .. "]+") do out[#out + 1] = w end return out end
-- Une seule bête (infobulle, familier suivi) : sans dresser les autres
local function one(id)
  local d = not BY[id] and ns.PET_BEASTS and ns.PET_BEASTS[id]
  if not d then return BY[id] end
  local f = ns.PET_FAMILIES[d[1]]
  local b = { id = id, f = f, fam = f[1], en = d[2], lo = d[3], hi = d[4], rare = d[5]:find("r", 1, true) ~= nil, elite = d[5]:find("e", 1, true) ~= nil,
    speed = d[6], call = ns.PET_CALLS and ns.PET_CALLS[id] or nil, disp = d[7], look = d[8], new = d[9], teach = {}, places = {} }
  local lo, hi = (d[12] or ""):match("(%d+):(%d+)")
  if lo then b.back = { tonumber(lo), tonumber(hi) } end
  for _, t in ipairs(split(d[10], ",")) do
    local a, r = t:match("(%d+):(%d+)")
    local def = ns.PET_TEACH[tonumber(a)]
    if def then b.teach[#b.teach + 1] = { key = def[1], rank = tonumber(r) } end
  end
  for _, p in ipairs(split(d[11], "|")) do
    local z, map, pts = p:match("^(z?)(%d+):(.*)$")
    if map then
      local spots = {}
      for near, x, y in pts:gmatch("(~?)([%d.]+),([%d.]+)") do spots[#spots + 1] = { tonumber(x), tonumber(y), near == "~" } end -- (~ : centre d'une zone, tools/completer_rares.py)
      b.places[#b.places + 1] = { map = z == "" and tonumber(map) or nil, zone = z == "z" and tonumber(map) or nil, pts = spots }
    end
  end
  BY[id] = b
  return b
end
local function load()
  if ALL then return ALL end
  ALL = {}
  for id in pairs(ns.PET_BEASTS or {}) do ALL[#ALL + 1] = one(id) end
  table.sort(ALL, function(x, y) if (x.lo > 0) ~= (y.lo > 0) then return x.lo > 0 end if x.lo ~= y.lo then return x.lo < y.lo end return x.id < y.id end)
  return ALL
end
function ns.PetBeasts() return load() end
function ns.PetBeast(id) return one(tonumber(id) or 0) end
-- Fenêtre fermée depuis une minute : rendu à la mémoire (1,6 Mo), redressé à la prochaine ouverture
ns.OnHubRest(function() ALL, BY, fams = nil, {}, nil end)
-- Points où elle apparaît sur cette carte (contour de sa zone, FamilierZone.lua)
function ns.PetSpots(id, map)
  local b = ns.PetBeast(id)
  for _, p in ipairs(b and b.places or {}) do if p.map == map then return p.pts end end
end

-- Technique par nom anglais (FamiliersData.lua)
local byKey
local function ability(key)
  if not byKey then byKey = {}; for _, a in ipairs(ns.PET_ABILITIES or {}) do byKey[a[1]] = a end end
  return byKey[key]
end
local function known(key, rank)
  local a = ability(key)
  return a ~= nil and rank <= ns:PetBestRank(a)
end
ns._PetRankKnown = known
-- Le seul rang à conseiller (22/12/2026, « toujours le plus haut rang possible pour notre niveau ») : le plus haut que ton
-- niveau permet et qu'une bête de ton niveau enseigne. 0 : aucun.
local lowest -- [technique][rang] = niveau de la plus basse bête qui l'enseigne
function ns.PetTopRank(a)
  if not lowest then
    lowest = {}
    for _, b in ipairs(load()) do
      if b.lo > 0 and #b.places > 0 then
        for _, t in ipairs(b.teach) do
          local l = lowest[t.key] or {}
          lowest[t.key] = l; l[t.rank] = math.min(l[t.rank] or 99, b.lo)
        end
      end
    end
  end
  local lvl = UnitLevel and UnitLevel("player")
  lvl = ns.isNum(lvl) and lvl > 0 and lvl or 60
  local l = lowest[a[1]] or {}
  for i = #a.r, 1, -1 do if a.r[i][1] <= lvl and l[i] and l[i] <= lvl then return i end end
  return 0
end
-- Ce rang est-il celui à apprendre maintenant ?
local function wanted(key, rank)
  local a = ability(key)
  return a ~= nil and rank > ns:PetBestRank(a) and rank == ns.PetTopRank(a)
end
ns._PetRankWanted = wanted
-- Ce qu'on en dit : connu, à apprendre, trop haut pour toi, ou un meilleur rang est possible
local function rankSay(key, rank)
  local a = ability(key)
  if known(key, rank) then return ns.FrEn("connu", "known"), 0.6, 0.6, 0.62 end
  if wanted(key, rank) then return ns.FrEn("à apprendre", "to learn"), 0.3, 1, 0.4 end
  if a.r[rank] and rank > ns.PetTopRank(a) then return string.format(ns.FrEn("niveau %d", "level %d"), a.r[rank][1]), 1, 0.82, 0.3 end
  return string.format(ns.FrEn("mieux : rang %d", "better: rank %d"), math.max(ns:PetBestRank(a), ns.PetTopRank(a))), 0.6, 0.6, 0.62
end
ns._PetRankSay = rankSay

-- Points d'apprentissage d'un familier : ceux du jeu pour le tien, sinon son niveau × (loyauté - 1)
function ns.PetPoints(level, loyalty) return math.max(0, (level or 1) * ((loyalty or 1) - 1)) end
function ns.PetPointsNow()
  local fn = C_PetInfo and C_PetInfo.GetPetTrainingPoints
  if not (fn and UnitExists and UnitExists("pet")) then return nil end
  local ok, total, spent = pcall(fn)
  if ok and ns.isNum(total) and total > 0 then return total, ns.isNum(spent) and spent or 0 end
end

---------------------------------------------------------------------------
-- Infobulle d'une bête, dans le monde (réglage, coupé au départ)
---------------------------------------------------------------------------
local function speedText(v) return ns._HubDec(string.format("%.1f s", v)) end
local function abilityName(a)
  local sid = a.r[1] and a.r[1][4]
  if sid and sid > 0 and C_Spell and C_Spell.GetSpellName then
    local ok, n = pcall(C_Spell.GetSpellName, sid)
    if ok and ns.isStr(n) and n ~= "" then return n end
  end
  return (ns.LANG ~= "en" and ns.PET_WORDS_FR and ns.PET_WORDS_FR[a[1]]) or a[1]
end
local function beastTip(tip, data)
  if not ns:ConfortOn("petTip") or not (tip and tip.AddLine) or not ns:IsHunter() then return end
  local guid = type(data) == "table" and ns.isStr(data.guid) and data.guid
  local kind, id = nil, nil
  if guid then kind, id = guid:match("^(%a+)%-.-%-.-%-.-%-.-%-(%d+)%-") end
  local b = kind == "Creature" and ns.PetBeast(id)
  if not b then return end
  tip:AddLine(ns.FrEn("À apprivoiser", "Tameable") .. (b.speed > 0 and " · " .. string.format(ns.FrEn("attaque toutes les %s", "attacks every %s"), speedText(b.speed)) or ""), 1, 0.82, 0)
  for _, t in ipairs(b.teach) do
    local a = ability(t.key)
    if a then
      local say, r, g, bl = rankSay(t.key, t.rank)
      tip:AddDoubleLine("  " .. abilityName(a) .. " " .. t.rank, say, 1, 1, 1, r, g, bl)
    end
  end
  if tip.Show then tip:Show() end
end
ns._PetBeastTip = beastTip -- (tests)
local tipHooked = false
ns.ConfortWhen("petTip", function(on)
  if not on or tipHooked then return end
  if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType and Enum.TooltipDataType.Unit then
    tipHooked = true
    TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Unit, function(tip, data)
      local ok, err = pcall(beastTip, tip, data)
      if not ok and ns.LogError then pcall(ns.LogError, ns, err) end
    end)
  end
end)

---------------------------------------------------------------------------
-- Page
---------------------------------------------------------------------------
ns.DeferModule("perso", function()
if not ns.HubEnv then return end
if setfenv then setfenv(1, ns.HubEnv) end

local S, T = ns._PetsView, ns._PetTools
if not (S and T) then return end
local VIEWS = {}
ns._PetViews = VIEWS
local SHEET_W, GAP = 348, 14
local GREEN, GREY, GOLD = { 0.3, 1, 0.4 }, { 0.62, 0.62, 0.62 }, { 1, 0.82, 0.3 }
local MASK = "Interface\\CharacterFrame\\TempPortraitAlphaMask"
local sheet

local function nameOf(b) return ns.PetNpcName(b.id, b.en) or b.en end
local function levels(b) return b.lo == 0 and "?" or b.hi > b.lo and (b.lo .. "-" .. b.hi) or tostring(b.lo) end
local function placeName(p) return p.map and ns.MapNameOrNil(p.map) or p.zone and ns.ZoneName and ns.ZoneName(p.zone) or nil end
local function rankWord(b)
  if b.rare and b.elite then return ns.Tr("rare élite") end
  return b.rare and ns.Tr("rare") or b.elite and ns.Tr("élite") or nil
end
local function rankColor(b) return b.rare and { 0.45, 0.72, 1 } or b.elite and { 1, 0.78, 0.25 } or { 0.42, 0.5, 0.68 } end
local function myLevel() local l = UnitLevel and UnitLevel("player"); return ns.isNum(l) and l > 0 and l or 60 end
local function hereMap()
  local ok, m = pcall(C_Map and C_Map.GetBestMapForUnit or function() end, "player")
  return ok and ns.isNum(m) and m or nil
end
local function isHere(b, map)
  if not map then return false end
  local zone
  for _, p in ipairs(b.places) do
    if p.map == map then return true end
    if p.zone then zone = zone or ns.MapNameOrNil(map) or false; if zone and placeName(p) == zone then return true end end
  end
  return false
end
local function missing(b)
  local n = 0
  for _, t in ipairs(b.teach) do if wanted(t.key, t.rank) then n = n + 1 end end
  return n
end
local favs = ns.PetFollows -- (bêtes suivies : FamilierTraque.lua)
local function hit(b, q)
  if q == "" or ns.Fold(nameOf(b)):find(q, 1, true) or ns.Fold(b.en):find(q, 1, true) or ns.Fold(T.word(b.fam)):find(q, 1, true) then return true end
  for _, p in ipairs(b.places) do local z = placeName(p); if z and ns.Fold(z):find(q, 1, true) then return true end end
  for _, t in ipairs(b.teach) do local a = ability(t.key); if a and ns.Fold(abilityName(a)):find(q, 1, true) then return true end end
  return false
end
-- Portrait rond : l'apparence de la bête, sinon l'icône de sa famille. Jamais recadré (SetTexCoord) : l'image a un masque
-- rond, et le jeu refuse les deux ensemble (page en erreur, capture du 22/12/2026)
local function portrait(tex, b)
  if b.disp > 0 and SetPortraitTextureFromCreatureDisplayID and pcall(SetPortraitTextureFromCreatureDisplayID, tex, b.disp) then return end
  tex:SetTexture("Interface\\Icons\\" .. b.f[2])
end

---------------------------------------------------------------------------
-- Cartes (HubScenes.lua : d.draw dessine la carte)
---------------------------------------------------------------------------
local function parts(c)
  local x = rawget(c, "pet")
  if x then return x end
  x = { abi = {}, num = {}, stage = false, want = false, goal = false }
  c.pet = x
  local function tex(layer, sub) local t = c:CreateTexture(nil, layer, nil, sub); c.extra[#c.extra + 1] = t; return t end
  x.ring = tex("ARTWORK", 1); x.ring:SetTexture(MEDIA .. "circle")
  x.face = tex("ARTWORK", 2); pcall(x.face.SetMask, x.face, MASK)
  x.fav = tex("OVERLAY", 3); x.fav:SetTexture(MEDIA .. "circle"); x.fav:SetSize(9, 9)
  x.well = tex("BACKGROUND", 4); x.well:SetTexture(WHITE); x.well:SetVertexColor(0.03, 0.04, 0.09, 0.55)
  x.how = text(c, "GameFontHighlightSmall", 11, "medium"); x.how:SetWordWrap(false); c.extra[#c.extra + 1] = x.how
  for i = 1, 4 do
    x.abi[i] = tex("ARTWORK", 3); x.abi[i]:SetSize(20, 20); x.abi[i]:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    x.num[i] = text(c, "GameFontHighlightSmall", 11, "bold"); c.extra[#c.extra + 1] = x.num[i]
  end
  return x
end
local function clearText(c) for _, t in ipairs({ c.name, c.sub, c.foot, c.val }) do t:ClearAllPoints() end end
-- Le modèle 3D dans la carte (23/12/2026, « l'aperçu dans les cadres de gauche »), la bête entière : caméra à distance fixe,
-- bête centrée et mise à l'échelle d'après sa vraie taille (la scène de l'écurie est faite pour un cadre bien plus grand :
-- la tête du crocilisque sortait du cadre). Le portrait rond reste tant que le modèle charge, ou si le jeu
-- refuse. Une carte coupée par le bord de la liste garde son modèle (le jeu le coupe avec elle).
local CAM = 10
local function box(actor)
  for _, k in ipairs({ "GetActiveBoundingBox", "GetMaxBoundingBox" }) do
    local fn = actor[k]
    local ok, a, b, c, d, e, f = pcall(fn or error, actor)
    if ok and type(a) == "table" and type(b) == "table" then a, b, c, d, e, f = a.x, a.y, a.z, b.x, b.y, b.z end
    if ok and ns.isNum(a) and ns.isNum(b) and ns.isNum(c) and ns.isNum(d) and ns.isNum(e) and ns.isNum(f) and d - a > 0.01 and f - c > 0.01 then return d - a, e - b, f - c end
  end
end
-- Échelle pour que la bête tienne dans un cadre de w × h, même en tournant (fov : angle de la caméra, en diagonale)
function ns._PetFit(dx, dy, dz, w, h, fov, seen)
  local hh = seen or CAM * math.tan(fov / math.sqrt(1 + (w / h) ^ 2) / 2) -- (seen : demi-hauteur vue, mesurée dans le jeu)
  local hw = hh * w / h
  local r = math.max(dx, dy) / 2 * 1.05
  return 0.95 * math.min(hw / (r * (1 + hw / CAM)), hh / ((dz / 2 + 0.25 * r) * (1 + hh / CAM)))
end
local function fit(x, actor)
  local dx, dy, dz = box(actor)
  local ms = x.scene
  local ok, fov = pcall(ms.GetCameraFieldOfView, ms)
  local okC, cam = pcall(ms.GetActiveCamera, ms)
  if not (dx and ok and ns.isNum(fov) and fov > 0.01 and okC and type(cam) == "table") then return end
  -- Ce que la caméra voit vraiment : deux points à un mètre du centre, projetés à l'écran par le jeu
  local seen
  pcall(function()
    cam:SetTarget(0, 0, 0); cam:SetMinZoomDistance(CAM); cam:SetMaxZoomDistance(CAM); cam:SetZoomDistance(CAM); cam:SnapAllInterpolatedValues()
    cam:SynchronizeCamera()
    local _, y1 = ms:Project3DPointTo2D(0, 0, 1)
    local _, y2 = ms:Project3DPointTo2D(0, 0, -1)
    local per = math.abs(y1 - y2) / 2 / ms:GetEffectiveScale() -- (hauteur d'un mètre, en unités de l'interface)
    local hh, plan = x.h / 2 / per, CAM * math.tan(fov / 2)
    if hh > plan * 0.3 and hh < plan * 1.5 then seen = hh end
  end)
  -- (la boîte donnée par le jeu compte tous les mouvements de la bête : au repos elle ne remplissait qu'un tiers du cadre, et
  -- 62 % au plus pour les plus larges — mesuré sur les captures du 01/01/2027)
  local k = ns._PetFit(dx, dy, dz, x.w, x.h, fov, seen) * 1.3
  pcall(function()
    actor:SetUseCenterForOrigin(true, true, true); actor:SetPosition(0, 0, 0)
    if actor.SetNormalizedScaleAggressiveness then actor:SetNormalizedScaleAggressiveness(0); actor:SetRequestedScale(k) end
    actor:SetScale(k)
  end)
  if ns.db then ns.db.pet3D = string.format("scene %d %.2f %.2f %.2f fov %.2f vu %.2f x%.2f", x.want and x.want.id or 0, dx, dy, dz, fov, seen or -1, k) end -- (pour vérifier le cadrage)
end
local function swap(x, on) -- modèle à la place du portrait, ou l'inverse
  x.stage:SetShown(on); x.face:SetShown(not on); x.ring:SetShown(not on)
end
local function load3D(x)
  local b = x.want
  x.has, x.ready, x.actor = b.id, false, false
  if b.disp <= 0 then return end
  x.stage:Show() -- (une scène cachée peut refuser de charger)
  if x.scene == 0 then
    x.scene = ns.NewModelScene and ns.NewModelScene(x.stage) or false
    if x.scene then x.scene:SetAllPoints(x.stage); ns.NoSceneZoom(x.scene); pcall(x.scene.EnableMouse, x.scene, false) end -- (le clic est pour la carte)
  end
  if x.scene then
    x.scene:Show()
    local actor = ns.SetScenePet(x.scene, nil, b.disp, nil, function(a) if x.has == b.id then fit(x, a); x.ready = true end end)
    if actor then x.actor = actor; if x.model and x.model ~= 0 then x.model:Hide() end return end
    x.scene:Hide()
  end
  -- La scène refuse : un modèle simple, caméra reculée (plus encore pour les bêtes tout en longueur)
  if x.model == 0 then
    local ok, m = pcall(CreateFrame, "PlayerModel", nil, x.stage)
    x.model = ok and type(m) == "table" and m or false
    if x.model then
      m:SetAllPoints(x.stage); pcall(m.EnableMouse, m, false); ns.Fade3D(m)
      m:SetScript("OnModelLoaded", function(self)
        if not x.want then return end
        pcall(self.SetCamDistanceScale, self, (x.want.fam == "Crocolisk" or x.want.fam == "Wind Serpent") and 1.8 or 1.4)
        pcall(self.SetFacing, self, 0.5); x.face0 = 0.5; x.ready = true
        if ns.db then ns.db.pet3D = "modele" end
      end)
    end
  end
  if x.model then
    x.model:Show()
    if x.model.ClearModel then pcall(x.model.ClearModel, x.model) end
    if not pcall(x.model.SetDisplayInfo, x.model, b.disp) then x.model:Hide() end
  end
end
local live, driver = {}, nil
local function inView(c)
  local t, b, st, sb = c:GetTop(), c:GetBottom(), hub.scroll:GetTop(), hub.scroll:GetBottom()
  if not (ns.isNum(t) and ns.isNum(b) and ns.isNum(st) and ns.isNum(sb)) then return true end
  return t >= sb and b <= st
end
-- Trois modèles au plus à la fois : la page s'ouvre sans à-coup
local function tick()
  if hub.page ~= "pets" then return end
  local n = 0
  for _, x in ipairs(live) do
    if x.want and x.card:IsVisible() then
      local see = inView(x.card)
      if see and x.has ~= x.want.id and n < 3 then n = n + 1; load3D(x) end
      local on = see and x.has == x.want.id and x.ready
      if on ~= x.on then x.on = on; swap(x, on) end
      if not on then x.stage:SetShown(see and x.has == x.want.id) end -- (il charge : la scène reste ouverte)
    end
  end
end
ns._PetTick = tick -- (tests)
local function x3(y) return type(y.model) == "table" and y.model:IsShown() end
local function stage(c, x, b, left, top, w, h)
  if not x.stage then
    x.stage = CreateFrame("Frame", nil, c); c.extra[#c.extra + 1] = x.stage
    x.card, x.scene, x.model, x.has, x.ready, x.on, x.actor, x.face0 = c, 0, 0, false, false, false, false, 0.5
    live[#live + 1] = x
  end
  if not driver then
    driver = CreateFrame("Frame", nil, hub.body); driver.t = 0
    driver:SetScript("OnUpdate", function(self, el)
      if hub.page ~= "pets" then return end
      -- Sous la souris : la bête tourne sur elle-même
      for _, y in ipairs(live) do
        if y.on and y.card:GetParent().hover == true and y.card:IsVisible() then
          local a = y.actor
          if not a and x3(y) then y.face0 = (y.face0 or 0.5) + el * 0.9; pcall(y.model.SetFacing, y.model, y.face0) end
          if a and a.GetYaw then local ok, v = pcall(a.GetYaw, a); if ok and ns.isNum(v) then pcall(a.SetYaw, a, v + el * 0.9) end end
        end
      end
      self.t = self.t + el
      if self.t >= 0.08 then self.t = 0; tick() end
    end)
  end
  x.stage:ClearAllPoints(); x.stage:SetPoint("TOPLEFT", left, -top); x.stage:SetSize(w, h)
  x.w, x.h = w, h
  x.well:ClearAllPoints(); x.well:SetPoint("TOPLEFT", left, -top); x.well:SetSize(w, h); x.well:Show()
  x.want = b
  local ring = math.min(h - 16, 84)
  x.ring:ClearAllPoints(); x.ring:SetPoint("CENTER", x.well, "CENTER"); x.ring:SetSize(ring, ring); x.ring:SetVertexColor(rgb(rankColor(b)))
  x.face:ClearAllPoints(); x.face:SetPoint("CENTER", x.ring, "CENTER"); x.face:SetSize(ring - 5, ring - 5); portrait(x.face, b)
  x.on = x.has == b.id and x.ready and inView(c)
  swap(x, x.on)
end
local function drawBeast(c, _, d, w, h)
  local b, x, s = d.beast, parts(c), skin()
  c.plate:SetVertexColor(rgb(ns._Tones().row))
  local col = rankColor(b)
  c.edge = (b.rare or b.elite) and { col[1] * 0.55, col[2] * 0.55, col[3] * 0.55 } or false
  local sw = math.floor(w * 0.42)
  stage(c, x, b, 6, 6, sw, h - 12)
  local tx, tw = sw + 18, w - sw - 28
  x.fav:ClearAllPoints(); x.fav:SetPoint("TOPLEFT", 12, -12); x.fav:SetVertexColor(rgb(GOLD)); x.fav:SetShown(favs()[b.id] == true)
  clearText(c)
  for _, t in ipairs({ c.name, c.sub, c.foot, x.how }) do t:SetJustifyH("LEFT"); t:SetWidth(tw) end
  c.name:SetWordWrap(true) -- (un nom long passe sur deux lignes, jamais coupé)
  c.name:SetPoint("TOPLEFT", tx, -9)
  c.sub:SetPoint("TOPLEFT", c.name, "BOTTOMLEFT", 0, -3)
  c.foot:SetPoint("TOPLEFT", c.sub, "BOTTOMLEFT", 0, -3)
  x.how:ClearAllPoints(); x.how:SetPoint("TOPLEFT", c.foot, "BOTTOMLEFT", 0, -3)
  c.val:SetPoint("BOTTOMRIGHT", -10, 9); c.val:SetJustifyH("RIGHT")
  ns.SetShownText(c.name, d.title); c.name:SetTextColor(rgb((b.rare or b.elite) and col or s.text))
  ns.SetShownText(c.sub, d.sub); c.sub:SetTextColor(rgb(b.lo > myLevel() and { 1, 0.5, 0.4 } or s.muted)); c.sub:SetAlpha(1) -- (rouge : trop haute pour toi)
  ns.SetShownText(c.foot, d.line or ""); c.foot:SetTextColor(rgb(d.lineColor or s.muted))
  ns.SetShownText(x.how, d.how or ""); x.how:SetTextColor(rgb(GOLD)); x.how:SetShown(d.how ~= nil)
  ns.SetShownText(c.val, b.speed > 0 and speedText(b.speed) or ""); c.val:SetTextColor(rgb(b.speed > 0 and b.speed < 1.6 and GREEN or s.text))
  for i = 1, 4 do
    local t = b.teach[i]
    local a = t and ability(t.key)
    x.abi[i]:SetShown(a ~= nil); x.num[i]:SetShown(a ~= nil)
    if a then
      local k = not wanted(t.key, t.rank) -- (en couleur : le rang à apprendre)
      x.abi[i]:ClearAllPoints(); x.abi[i]:SetPoint("BOTTOMLEFT", tx + (i - 1) * 38, 8)
      x.abi[i]:SetTexture("Interface\\Icons\\" .. a[2]); x.abi[i]:SetAlpha(k and 0.45 or 1); pcall(x.abi[i].SetDesaturated, x.abi[i], k)
      x.num[i]:ClearAllPoints(); x.num[i]:SetPoint("LEFT", x.abi[i], "RIGHT", 4, 0)
      x.num[i]:SetText(tostring(t.rank)); x.num[i]:SetTextColor(rgb(k and GREY or GREEN))
    end
  end
end
local function drawLook(c, _, d, w, h)
  local b, x, s = d.beast, parts(c), skin()
  c.plate:SetVertexColor(rgb(ns._Tones().row))
  stage(c, x, b, 6, 6, w - 12, h - 64)
  clearText(c)
  for _, t in ipairs({ c.name, c.sub }) do t:SetJustifyH("CENTER"); t:SetWidth(w - 12) end
  c.name:SetWordWrap(true)
  c.name:SetPoint("BOTTOM", 0, 24); c.sub:SetPoint("BOTTOM", 0, 8)
  ns.SetShownText(c.name, d.title); c.name:SetTextColor(rgb(s.text))
  ns.SetShownText(c.sub, d.sub); c.sub:SetTextColor(rgb(s.muted)); c.sub:SetAlpha(1)
  c.foot:SetText(""); c.val:SetText("")
end

---------------------------------------------------------------------------
-- La fiche, à droite
---------------------------------------------------------------------------
local function speedWord(v)
  return v <= 0 and "" or v <= 1.3 and ns.Tr("très rapide") or v < 1.95 and ns.Tr("rapide") or v <= 2.05 and ns.Tr("normale") or ns.Tr("lente")
end
local function goPlace(b, p, i)
  local s = p.map and p.pts[i or 1]
  if not s then return end
  local n = nameOf(b)
  if ns.GoTo(p.map, s[1], s[2], n, true) then
    if ns.ShowPetArea then ns.ShowPetArea(b.id, p.map, s[1], s[2]) end
    ns.Notice(string.format(ns.FrEn("Repère placé : %s, ses lieux sur la carte.", "Pin placed: %s, its spots on the map."), n))
  end
end
-- Bête à faire venir et lieu où aller d'abord : Captures.lua (les mêmes pour la fiche et pour le suivi à l'écran)
local owned, nextStep, bestPlace = ns._PetOwnsItem, ns._PetNextStep, ns.PetBestPlace
local function stepPlace(t) return t[2] and { map = t[2], pts = { { t[3], t[4] } } } or nil end
-- La fiche montre qui porte cette apparence (galerie des apparences, page d'une famille), ou les lieux d'une bête
local function byLook() return S.view == "look" or S.view == "fam" and S.famOpen and S.famMode ~= "beast" end
local function line(v, i)
  local r = v.lines[i]
  if r then return r end
  r = CreateFrame("Button", nil, v)
  r:SetHeight(24)
  r.hl = r:CreateTexture(nil, "BACKGROUND"); r.hl:SetTexture(WHITE); r.hl:SetAllPoints(); r.hl:SetVertexColor(1, 1, 1, 0.07); r.hl:Hide()
  r.icon = r:CreateTexture(nil, "ARTWORK"); r.icon:SetSize(18, 18); r.icon:SetPoint("LEFT", 4, 0); r.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  r.right = text(r, "GameFontHighlightSmall", 12, "medium"); r.right:SetPoint("RIGHT", -4, 0); r.right:SetJustifyH("RIGHT")
  r.name = text(r, "GameFontHighlight", 12); r.name:SetWordWrap(false)
  r:SetScript("OnEnter", function(self)
    if self.go or self.tip then self.hl:Show() end
    if self.tip then tipNearCursor(self); for k = 1, 5 do local t = self.tip[k]; if t then ns.TrAdd(GameTooltip, t, 1, k == 1 and 0.82 or 1, k == 1 and 0 or 1, true) end end; GameTooltip:Show() end
  end)
  r:SetScript("OnLeave", function(self) self.hl:Hide(); GameTooltip:Hide() end)
  r:SetScript("OnClick", function(self) if self.go then self.go() end end)
  v.lines[i] = r
  return r
end
local function buildSheet()
  local v = CreateFrame("Frame", nil, hub.body)
  v:SetWidth(SHEET_W)
  v.panel = v:CreateTexture(nil, "BACKGROUND", nil, -4); v.panel:SetAllPoints(); v.panel:SetTexture(WHITE)
  v.panel:SetVertexColor(PANEL_RGB[1], PANEL_RGB[2], PANEL_RGB[3], 0.97)
  v.lines, v.heads, v.cells = {}, {}, {}
  v.name = text(v, "GameFontNormal", 17, "bold"); v.name:SetWidth(SHEET_W - 28); v.name:SetWordWrap(true)
  v.kind = text(v, "GameFontHighlightSmall", 12); v.kind:SetWidth(SHEET_W - 28); v.kind:SetWordWrap(false)
  for i = 1, 4 do
    local c = CreateFrame("Frame", nil, v); c:SetSize((SHEET_W - 28 - 18) / 4, 42)
    c.bg = c:CreateTexture(nil, "BACKGROUND"); c.bg:SetAllPoints(); c.bg:SetTexture(WHITE)
    c.val = text(c, "GameFontHighlight", 14, "bold"); c.val:SetPoint("TOP", 0, -6)
    c.label = text(c, "GameFontHighlightSmall", 11); c.label:SetPoint("BOTTOM", 0, 5)
    v.cells[i] = c
  end
  for i = 1, 4 do v.heads[i] = text(v, "GameFontNormalSmall", 12, "bold") end
  v.note = text(v, "GameFontHighlightSmall", 12); v.note:SetWidth(SHEET_W - 28); pcall(v.note.SetSpacing, v.note, 2)
  local bw = (SHEET_W - 28 - 8) / 2
  v.fav = makeButton(v, "", bw, 32, nil, "primary"); v.fav:SetPoint("BOTTOMLEFT", 14, 12)
  v.go = makeButton(v, "Voir sur la carte", bw, 32, nil, "secondary"); v.go:SetPoint("BOTTOMRIGHT", -14, 12)
  ns._EXTRA_VIEWS = ns._EXTRA_VIEWS or {}
  ns._EXTRA_VIEWS.petSheet = v -- (cachée avec les autres quand la page change)
  return v
end
local function mults(f)
  local h, a, d = f[7]:match("([^,]+),([^,]+),([^,]+)")
  return tonumber(h) or 1, tonumber(a) or 1, tonumber(d) or 1
end
local function pct(v) v = math.floor((v - 1) * 100 + (v >= 1 and 0.5 or 0.5)); return (v > 0 and "+" or v < 0 and "−" or "") .. math.abs(v) .. " %" end
-- Ton familier du moment face à cette bête (bonus de famille)
local function versus(b)
  local ok, pets = pcall(ns.PetStableList or function() return {} end)
  local p = ok and type(pets) == "table" and pets[1]
  local f = p and T.familyOf(p.family)
  if not f or f[1] == b.fam or f[8] or b.f[8] then return nil end
  local h1, a1, d1 = mults(f)
  local h2, a2, d2 = mults(b.f)
  return string.format(ns.FrEn("Face à %s (%s) : vie %s, armure %s, dégâts %s", "Versus %s (%s): health %s, armor %s, damage %s"), p.name, T.word(p.family), pct(h2 / h1), pct(a2 / a1), pct(d2 / d1))
end
-- Ce qui t'empêche encore de l'apprivoiser
function ns.PetReady(b)
  local out, lvl = {}, myLevel()
  -- (on n'apprivoise que les bêtes de son niveau ou d'en dessous)
  if lvl < 10 and b.lo <= 10 then out[#out + 1] = ns.FrEn("On apprivoise à partir du niveau 10.", "Taming starts at level 10.")
  elseif b.lo > lvl then out[#out + 1] = string.format(ns.FrEn("Il te faut le niveau %d pour l'apprivoiser.", "You need level %d to tame it."), b.lo)
  elseif b.hi > lvl then out[#out + 1] = string.format(ns.FrEn("Elle peut avoir jusqu'au niveau %d : à ton niveau, vérifie le sien avant.", "It can be up to level %d: at your level, check its own first."), b.hi) end
  local side = b.call and b.call.side
  if side and UnitFactionGroup and UnitFactionGroup("player") ~= (side == "H" and "Horde" or "Alliance") then
    out[#out + 1] = side == "H" and ns.FrEn("Sa quête est réservée à la Horde.", "Its quest is Horde only.") or ns.FrEn("Sa quête est réservée à l'Alliance.", "Its quest is Alliance only.")
  end
  local pet = ns.PetInTheWay()
  if pet then out[#out + 1] = string.format(ns.FrEn("Laisse d'abord %s à l'écurie : on apprivoise sans familier.", "Leave %s at the stable first: you tame without a pet."), pet) end
  return out
end
local function whyRare(b)
  for _, r in ipairs(ns.PET_RARES or {}) do if r[1] == b.id then local t = T.txt(r[10]):gsub("%s*; enseigne [^;.]*", ""):gsub("%s*; teaches [^;.]*", ""); return t ~= "" and t or nil end end
end

local fillSheet
function fillSheet(b)
  local v, s = sheet, skin()
  v.b = b
  -- Lignes : techniques, puis lieux (ou les bêtes qui portent cette apparence)
  local n, rows, total = 0, {}, BODY_H + LIST_TOP
  local function head(t) rows[#rows + 1] = { head = t } end
  local function put(d) rows[#rows + 1] = d end
  if #b.teach > 0 then
    head("Elle enseigne")
    for _, t in ipairs(b.teach) do
      local a = ability(t.key)
      if a then
        local r = a.r[t.rank]
        local say, cr, cg, cb = rankSay(t.key, t.rank)
        put({ icon = "Interface\\Icons\\" .. a[2], name = abilityName(a) .. " · " .. string.format(ns.FrEn("rang %d", "rank %d"), t.rank),
          right = say, color = { cr, cg, cb },
          tip = { abilityName(a), r and T.txt(r[3]) or T.txt(a[5]), r and string.format(ns.FrEn("Niveau %d · %d points d'apprentissage", "Level %d · %d training points"), r[1], r[2]) or nil, "Clic : tous les rangs" },
          go = function() S.view, S.open, S.fam = "abi", "a:" .. a[1], nil; resetScroll(); ns:ShowHub("pets") end })
      end
    end
  end
  if byLook() then
    head("Qui la porte")
    local worn = {}
    for _, o in ipairs(load()) do if o.look == b.look then worn[#worn + 1] = o end end
    -- Huit au plus, moins dans une fenêtre basse : les lignes d'après (où la trouver, la traque) ne passent pas sous les boutons
    local used = 70 + 54 + 14 + 56 + 32 + 26 + 24 + 26 + 24 + ((b.rare or favs()[b.id]) and not b.call and 122 or 0)
    for _, r in ipairs(rows) do used = used + (r.head and 26 or 24) end
    local most = math.max(2, math.min(8, math.floor((total - used) / 24)))
    -- (celle choisie toujours montrée ; les autres : la page de la famille, sur toutes ses bêtes)
    local from = 1
    for i, o in ipairs(worn) do if o.id == b.id and i > most then from = i - most + 1 end end
    for i = from, math.min(#worn, from + most - 1) do
      local o = worn[i]
      local p = bestPlace(o) or o.places[1]
      put({ name = nameOf(o) .. (rankWord(o) and " · " .. rankWord(o) or ""), right = (o.speed > 0 and speedText(o.speed) .. " · " or "") .. ns.FrEn("niv. ", "lvl ") .. levels(o), color = o.id == b.id and accent() or s.muted,
        tip = { nameOf(o), p and placeName(p) or "lieu pas encore connu" }, go = function() S.pick = o.id; fillSheet(o) end })
    end
    if #worn > most then put({ name = string.format(ns.FrEn("et %d autres ›", "and %d more ›"), #worn - most), color = s.muted,
      tip = { "Toutes les bêtes de cette famille" }, go = function() S.view, S.famOpen, S.famMode, S.famLevel, S.pick = "fam", b.fam, "beast", "all", b.id; resetScroll(); ns:ShowHub("pets") end }) end
    local p = bestPlace(b) or b.places[1]
    head("Où la trouver")
    put({ icon = "Interface\\Icons\\INV_Misc_Map_01", name = p and placeName(p) or ns.Tr("lieu pas encore connu"), right = p and p.pts[1] and string.format("%.0f, %.0f", p.pts[1][1], p.pts[1][2]) or "", color = s.muted,
      go = p and p.pts[1] and p.map and function() goPlace(b, p) end or nil })
  elseif b.call then
    -- Une quête, un objet ou un geste la fait venir : les étapes dans l'ordre
    head("Comment la faire venir")
    if b.call.quest then
      local t = ns.QuestTitle(b.call.quest)
      if t and (t:find("n° " .. b.call.quest, 1, true) or t:find("#" .. b.call.quest, 1, true)) then t = nil end -- (pas encore nommée)
      put({ icon = "Interface\\Icons\\INV_Misc_Note_01", name = t or ns.Tr("Quête"), right = b.call.side == "H" and "Horde" or b.call.side == "A" and "Alliance" or ns.FrEn("quête", "quest"), color = s.muted })
    end
    local at = nextStep(b)
    for i, t in ipairs(b.call) do
      local have, p = owned(t[5]), stepPlace(t)
      local ok, tex = pcall(C_Item.GetItemIconByID, t[5] or 0)
      put({ icon = t[5] and ok and tex or "Interface\\Icons\\INV_Misc_Map_01", name = i .. ". " .. T.txt(t[1]), right = have and ns.FrEn("dans ton sac", "in your bags") or p and string.format("%.0f, %.0f", t[3], t[4]) or "",
        color = have and GREEN or i == at and GOLD or s.muted, go = p and function() goPlace(b, p) end or nil,
        tip = { T.txt(t[1]), t[5] and ns.KeptItemName(t[5]) or nil, T.txt(t[6]), p and "Clic : un repère à cet endroit" or nil } })
    end
  else
    head("Où la trouver")
    local most = (b.rare or favs()[b.id]) and 2 or 4 -- (la traque prend de la place)
    -- Une rare : chacun de ses lieux, avec le numéro qu'il porte sur la carte
    local spots, shown = 0, 0
    for _, p in ipairs(b.places) do spots = spots + #p.pts end
    local each = b.rare and spots > 1
    local room = math.max(3, math.min(12, math.floor((total - 330 - 24 * (#b.teach + 5)) / 24)))
    if each then
      for _, p in ipairs(b.places) do
        for k, pt in ipairs(p.pts) do
          if shown < room then
            shown = shown + 1
            put({ icon = "Interface\\Icons\\INV_Misc_Map_01", name = (placeName(p) or "") .. " · " .. ns.FrEn("lieu ", "spot ") .. k, color = s.muted,
              right = (pt[3] and ns.FrEn("vers ", "around ") or "") .. string.format("%.0f, %.0f", pt[1], pt[2]), go = function() goPlace(b, p, k) end,
              tip = { placeName(p) or "", "Clic : un repère à cet endroit, et tous ses lieux sur la carte" } })
          end
        end
      end
      if spots > shown then put({ name = string.format(ns.FrEn("et %d autres, tous sur la carte", "and %d more, all on the map"), spots - shown), color = s.muted }) end
    end
    -- (la zone où tu es d'abord)
    local spotsBy, here = {}, hereMap()
    for _, p in ipairs(each and {} or b.places) do if p.map and p.map == here then spotsBy[#spotsBy + 1] = p end end
    for _, p in ipairs(each and {} or b.places) do if not (p.map and p.map == here) then spotsBy[#spotsBy + 1] = p end end
    for i, p in ipairs(spotsBy) do
      if i <= most then
        local pts = #p.pts
        put({ icon = "Interface\\Icons\\INV_Misc_Map_01", name = placeName(p) or ns.Tr("lieu pas encore connu"), right = pts > 0 and string.format("%.0f, %.0f", p.pts[1][1], p.pts[1][2]) or ns.FrEn("lieu exact inconnu", "exact spot unknown"), color = s.muted,
          go = pts > 0 and function() goPlace(b, p) end or nil, tip = pts > 0 and { placeName(p) or "", "Clic : un repère et ses lieux sur la carte" } or nil })
      end
    end
    if not each and #b.places > most then put({ name = string.format(ns.FrEn("et %d autres", "and %d more"), #b.places - most), color = s.muted }) end
    if #b.places == 0 then put({ name = ns.Tr("lieu pas encore connu"), color = s.muted }) end
  end
  -- Traque : délai de réapparition, dernière fois vue, retour possible
  if (b.rare or favs()[b.id]) and not b.call then
    local seen, back = ns.PetSeen(b.id), ns.PetRespawnText(b)
    head("Traque")
    put({ icon = "Interface\\Icons\\INV_Misc_PocketWatch_01", name = ns.Tr("Réapparition"), right = back or "inconnue", color = back and s.text or s.muted,
      tip = back and { "Réapparition", "Temps après sa mort, mesuré sur les serveurs Classic : Forever peut être différent." } or nil })
    put({ icon = "Interface\\Icons\\Ability_Hunter_MarkedForDeath", name = ns.Tr("Vue par toi"), right = seen and ns.PetSeenText(seen) or "pas encore", color = seen and (seen.dead and GOLD or GREEN) or s.muted,
      go = seen and seen.x and function() goPlace(b, { map = seen.map, pts = { { seen.x, seen.y } } }) end or nil,
      tip = seen and { "Vue par toi", (ns.MapNameOrNil(seen.map) or "") .. (seen.x and string.format(" (%.0f, %.0f)", seen.x, seen.y) or ""), seen.x and "Clic : un repère à cet endroit" or nil } or nil })
    local lay, good = ns.PetLayerText(b, seen)
    if lay then put({ icon = "Interface\\Icons\\INV_Misc_Map_01", name = "Layer", right = lay, color = good and GREEN or GOLD,
      tip = { "Layer", "Chaque layer a sa propre bête et son propre délai : si elle est morte sur le tien, elle peut être en vie sur un autre." } }) end
    local ret = ns.PetReturnText(b, seen)
    if ret then put({ icon = "Interface\\Icons\\Spell_Holy_BorrowedTime", name = ns.Tr("Retour possible"), right = ret, color = GOLD }) end
  end
  local note = { ns.Tr("Mange") .. " : " .. T.words(b.f[4]) }
  local vs, why = versus(b), whyRare(b)
  if why then table.insert(note, 1, why) end
  if vs then note[#note + 1] = vs end
  -- (à faire venir : ce que dit l'étape à faire maintenant)
  if b.call then
    table.insert(note, 1, T.txt(b.call[nextStep(b)][6]))
    if why then table.remove(note, 2) end
  end
  for i, t in ipairs(ns.PetReady(b)) do table.insert(note, i, "|cffff9966" .. t .. "|r") end
  if b.f[8] then note[#note + 1] = ns.Tr("Famille pas encore confirmée dans Forever.") end
  v.note:SetText(table.concat(note, "\n")); v.note:SetTextColor(rgb(s.muted))
  local place = bestPlace(b)
  local need, nh = 0, 0
  -- (fenêtre basse : les notes les moins utiles s'effacent d'abord)
  while true do
    nh = v.note:GetStringHeight(); nh = ns.isNum(nh) and nh > 0 and nh or 16 * #note
    need = 70 + 54 + nh + 14 + 56
    for _, r in ipairs(rows) do need = need + (r.head and 26 or 24) end
    if total >= need or #note <= 1 then break end
    note[#note] = nil
    v.note:SetText(table.concat(note, "\n"))
  end
  local y = 12
  v.name:ClearAllPoints(); v.name:SetPoint("TOPLEFT", 14, -y); ns.SetShownText(v.name, nameOf(b)); v.name:SetTextColor(rgb((b.rare or b.elite) and rankColor(b) or s.text))
  v.kind:ClearAllPoints(); v.kind:SetPoint("TOPLEFT", v.name, "BOTTOMLEFT", 0, -3)
  ns.SetShownText(v.kind, T.word(b.fam) .. " · " .. string.format(ns.FrEn("niveau %s", "level %s"), levels(b)) .. (rankWord(b) and " · " .. rankWord(b) or "") .. (b.new and " · " .. ns.Tr("nouvelle dans Forever") or ""))
  v.kind:SetTextColor(rgb(b.lo > myLevel() and { 1, 0.45, 0.35 } or s.muted))
  local tall = v.name:GetStringHeight()
  y = y + 42 + ((ns.isNum(tall) and tall > 26) and 20 or 0) -- (nom sur deux lignes)
  local h, a, d = mults(b.f)
  for i, x in ipairs({ { b.speed > 0 and speedText(b.speed) or "?", b.speed > 0 and speedWord(b.speed) or "attaque" }, { b.f[8] and "?" or pct(h), "vie" }, { b.f[8] and "?" or pct(a), "armure" }, { b.f[8] and "?" or pct(d), "dégâts" } }) do
    local c = v.cells[i]
    c:ClearAllPoints(); c:SetPoint("TOPLEFT", 14 + (i - 1) * ((SHEET_W - 28 - 18) / 4 + 6), -y)
    c.bg:SetVertexColor(rgb(ns._Tones().row))
    ns.SetShownText(c.val, x[1]); c.label:SetText(x[2]); c.label:SetTextColor(rgb(s.muted))
    local good = i == 1 and b.speed > 0 and b.speed < 1.95 or x[1]:sub(1, 1) == "+"
    c.val:SetTextColor(rgb(good and GREEN or x[1]:find("−", 1, true) == 1 and { 1, 0.5, 0.4 } or s.text))
  end
  y = y + 48
  local hi, li = 0, 0
  for _, r in ipairs(rows) do
    if r.head then
      hi = hi + 1
      local t = v.heads[hi]
      t:ClearAllPoints(); t:SetPoint("TOPLEFT", 14, -y - 7); t:SetText(r.head); t:SetTextColor(rgb(s.text)); t:Show()
      y = y + 26
    else
      li = li + 1
      local l = line(v, li)
      l:ClearAllPoints(); l:SetPoint("TOPLEFT", 10, -y); l:SetPoint("TOPRIGHT", -10, -y)
      l.icon:SetShown(r.icon ~= nil); if r.icon then l.icon:SetTexture(r.icon) end
      l.name:ClearAllPoints(); l.name:SetPoint("LEFT", r.icon and 30 or 4, 0); l.name:SetPoint("RIGHT", l.right, "LEFT", -8, 0)
      ns.SetShownText(l.name, r.name); l.name:SetTextColor(rgb(s.text))
      l.right:SetText(r.right or ""); l.right:SetTextColor(rgb(r.color or s.muted))
      l.go, l.tip = r.go or false, r.tip or false
      l:Show()
      y = y + 24
    end
  end
  for i = hi + 1, #v.heads do v.heads[i]:Hide() end
  for i = li + 1, #v.lines do v.lines[i]:Hide() end
  v.note:ClearAllPoints(); v.note:SetPoint("TOPLEFT", 14, -y - 8)
  v.go:SetUsable(place ~= nil); v.go.tip = place and false or "Son lieu exact n'est pas encore connu."
  v.go:SetScript("OnClick", function() if place then goPlace(b, place) end end)
  v.go.text:SetText(place and b.rare and #place.pts > 1 and string.format(ns.FrEn("Voir ses %d lieux", "Show its %d spots"), #place.pts) or "Voir sur la carte")
  v.fav.style = favs()[b.id] and "secondary" or "primary"
  v.fav.text:SetText(favs()[b.id] and "Ne plus suivre" or "Suivre la capture"); v.fav:Restyle()
  v.fav:SetScript("OnClick", function() ns.PetCaptureToggle(b.id); ns:ShowHub("pets") end)
  v.fav.tip = ns.PetCaptureShown() and "Ses étapes sous tes quêtes, ses lieux sur la carte, et une alerte quand elle est près de toi."
    or "Points lumineux sur la carte où elle apparaît, dernière fois vue, et une alerte quand elle est près de toi."
end

-- Liste à gauche, fiche à droite
local function withSheet(list, empty, first)
  sheet = sheet or buildSheet()
  ns._PetSheet = sheet -- (tests)
  hub.scroll:ClearAllPoints()
  hub.scroll:SetPoint("TOPLEFT", hub.body, "TOPLEFT", 0, LIST_TOP)
  hub.scroll:SetPoint("BOTTOMRIGHT", hub.body, "BOTTOMRIGHT", -(SHEET_W + GAP + 4), 0)
  local pick
  for _, d in ipairs(list) do if d.beast and (d.beast.id == S.pick or (byLook() and ns.PetBeast(S.pick) and d.beast.look == ns.PetBeast(S.pick).look)) then pick = byLook() and ns.PetBeast(S.pick) or d.beast; hub.selKey = d.key break end end
  if not pick then
    for _, d in ipairs(list) do if d.beast then pick = d.beast; hub.selKey = d.key break end end
  end
  showRows(list, empty)
  sheet:ClearAllPoints()
  sheet:SetPoint("TOPRIGHT", hub.body, "TOPRIGHT", 0, LIST_TOP); sheet:SetPoint("BOTTOMRIGHT", hub.body, "BOTTOMRIGHT", 0, 0)
  sheet:SetShown(pick ~= nil)
  if pick then S.pick = pick.id; fillSheet(pick) end
end
local function pickFn(b, key)
  return function()
    S.pick, hub.selKey = b.id, key
    for _, r in ipairs(hub.rows) do if r:IsShown() then paintRow(r) end end
    fillSheet(b)
  end
end
local function card(b, o)
  local key = (o and o.key or "beast:") .. b.id
  local p = bestPlace(b) or b.places[1]
  return { key = key, beast = b, title = nameOf(b), noWish = true, cell = 2, cellH = 136, draw = drawBeast, icon = "Interface\\Icons\\" .. b.f[2],
    sub = T.word(b.fam) .. " · " .. ns.FrEn("niv. ", "lvl ") .. levels(b) .. (rankWord(b) and " · " .. rankWord(b) or ""),
    how = b.call and (b.call.by == "quest" and ns.FrEn("vient avec une quête", "comes with a quest") or b.call.by == "item" and ns.FrEn("vient avec un objet", "comes with an item") or ns.FrEn("à faire venir", "must be called")) or nil,
    line = o and o.line or p and placeName(p) or ns.Tr("lieu pas encore connu"), lineColor = o and o.color, onClick = pickFn(b, key) }
end
local function famChoices()
  local fams = { { false, ns.FrEn("Toutes les familles", "All families"), ns.FrEn("toutes", "all") } }
  for _, f in ipairs(ns.PET_FAMILIES or {}) do fams[#fams + 1] = { f[1], T.word(f[1]) } end
  return fams
end

---------------------------------------------------------------------------
-- Vues
---------------------------------------------------------------------------
local FILTERS = { { "all", "Toutes les bêtes", "toutes" }, { "can", "Que tu peux apprivoiser" }, { "hot", "Les plus recherchées" }, { "top", "Rang le plus haut d'une technique" }, { "level", "À ton niveau" }, { "here", "Dans ta zone" }, { "learn", "Avec un rang qui te manque" }, { "rare", "Rares" },
  { "elite", "Élites" }, { "fast", "Attaque rapide" }, { "new", "Nouvelles dans Forever" }, { "call", "À faire venir (quête, objet)" }, { "fav", "Suivies" } }
local SORTS = { { "level", "Niveau" }, { "speed", "Vitesse d'attaque" }, { "name", "Nom" } }
-- Recherchées : la plus rapide de sa famille, ou 1,2 s et moins, ou une rare à 1,3 s et moins
local quick
function ns.PetWanted(b)
  if not quick then
    quick = {}
    for _, x in ipairs(load()) do if x.speed > 0 and x.speed < 1.95 then quick[x.fam] = math.min(quick[x.fam] or 9, x.speed) end end
  end
  return b.speed > 0 and (b.speed == quick[b.fam] or b.speed <= 1.2 or (b.rare and b.speed <= 1.3))
end
HX.FILTERS.pets = { t = S, def = { fam = false, kind = "all" }, when = function() return S.view == "beast" and S.kind ~= "rare" and S.kind ~= "fav" end }
function VIEWS.beast(list, q)
  S.kind, S.sort = S.kind or "all", S.sort or "level"
  local function set(k) return function(v) S[k] = v; resetScroll(); ns:ShowHub("pets") end end
  -- Rien de suivi encore : la page propose les bêtes les plus recherchées, un clic sur « Suivre » dans leur fiche suffit
  if S.kind == "fav" and (next(favs()) or S.capDone) then return VIEWS.captures(list, q) end
  if S.kind == "fav" then
    if next(ns.PetTamedList()) then ns._ToolChoice(1, "", { { false, "En cours" }, { true, "Réussies" } }, false, function(v) S.capDone, S.pick = v, nil; resetScroll(); ns:ShowHub("pets") end) end
    local lvl, hot = myLevel(), {}
    for _, b in ipairs(load()) do if ns.PetWanted(b) and hit(b, q) then hot[#hot + 1] = b end end
    table.sort(hot, function(x, y)
      local a, b = x.lo > 0 and x.lo <= lvl, y.lo > 0 and y.lo <= lvl
      if a ~= b then return a end
      if x.speed ~= y.speed then return x.speed < y.speed end
      return x.id < y.id
    end)
    if #hot > 0 then
      list[#list + 1] = { header = ns.FrEn("Les plus recherchées", "Most sought after"), count = math.min(12, #hot) }
      for i = 1, math.min(12, #hot) do list[#list + 1] = card(hot[i]) end
    end
    hub.pageSub:SetText(ns.FrEn("Tu ne suis pas encore de capture. Choisis une bête et clique sur « Suivre la capture » : ses étapes t'attendront ici et sous tes quêtes.",
      "You don't follow any capture yet. Pick a beast and click “Track the capture”: its steps will wait for you here and under your quests."))
    return withSheet(list, "Aucune bête ne correspond.")
  end
  ns._ToolChoice(1, "Famille", famChoices(), S.fam or false, set("fam"))
  ns._ToolChoice(2, "Trier", SORTS, S.sort, set("sort"))
  -- (rares et suivies ont leur ligne dans la liste de gauche)
  if S.kind ~= "rare" and S.kind ~= "fav" then ns._ToolChoice(3, "Montrer", FILTERS, S.kind, set("kind")) end
  local lvl, map, fav, got = myLevel(), hereMap(), favs(), {}
  local keep = {
    hot = ns.PetWanted, can = function(b) return b.lo > 0 and b.lo <= lvl end, call = function(b) return b.call ~= nil end,
    top = function(b) for _, t in ipairs(b.teach) do local a = ability(t.key); if a and #a.r > 1 and t.rank == #a.r then return true end end return false end,
    all = function() return true end, level = function(b) return b.lo > 0 and b.lo <= lvl and b.hi >= lvl - 10 end, here = function(b) return isHere(b, map) end,
    learn = function(b) return missing(b) > 0 end, rare = function(b) return b.rare or b.call ~= nil end, elite = function(b) return b.elite end,
    fast = function(b) return b.speed > 0 and b.speed < 1.95 end, new = function(b) return b.new end, fav = function(b) return fav[b.id] == true end }
  for _, b in ipairs(load()) do
    if (not S.fam or b.fam == S.fam) and keep[S.kind](b) and hit(b, q) then got[#got + 1] = b end
  end
  if S.sort == "speed" then
    table.sort(got, function(x, y)
      local a, b = x.speed > 0 and x.speed or 99, y.speed > 0 and y.speed or 99
      if a ~= b then return a < b end
      if x.lo ~= y.lo then return x.lo < y.lo end
      return x.id < y.id
    end)
  elseif S.sort == "name" then
    local n = {}
    for _, b in ipairs(got) do n[b] = ns.Fold(nameOf(b)) end
    table.sort(got, function(x, y) if n[x] ~= n[y] then return n[x] < n[y] end return x.id < y.id end)
  end
  for _, b in ipairs(got) do list[#list + 1] = card(b) end
  if #got == 0 then hub.pageSub:SetText("")
  else hub.pageSub:SetText(ns.N(#got, ns.FrEn("bête", "beast"), ns.FrEn("bêtes", "beasts")) .. ns.FrEn(" à apprivoiser. À droite des cartes : le temps entre deux attaques ; en vert, les rangs qui te manquent.",
    " to tame. On the cards: time between attacks; in green, the ranks you are missing.")) end
  withSheet(list, "Aucune bête ne correspond.")
end

-- Les meilleures à ton niveau : une bête par famille (la plus rapide, puis la plus haute), rangée par ce qu'on en attend.
-- Bonus de famille et vitesses : BetesData.lua ; une famille pas confirmée dans Forever n'est pas conseillée.
local function bestBeasts(q)
  local lvl, by = myLevel(), {}
  local function better(x, y)
    if x.elite ~= y.elite then return not x.elite end
    local a, b = x.speed > 0 and x.speed or 9, y.speed > 0 and y.speed or 9
    if a ~= b then return a < b end
    if x.lo ~= y.lo then return x.lo > y.lo end
    return x.id < y.id
  end
  for _, b in ipairs(load()) do
    if b.lo > 0 and b.lo <= lvl and not b.f[8] and bestPlace(b) and hit(b, q or "") and (not by[b.fam] or better(b, by[b.fam])) then by[b.fam] = b end
  end
  local function top(score, keep)
    local t = {}
    for _, b in pairs(by) do if not keep or keep(b) then t[#t + 1] = b end end
    table.sort(t, function(x, y)
      local a, b = score(x), score(y)
      if a ~= b then return a > b end
      return better(x, y)
    end)
    for i = #t, 7, -1 do t[i] = nil end
    return t
  end
  return top(function(b) return (select(3, mults(b.f))) end), top(function(b) local h, a = mults(b.f); return h * a end),
    top(function(b) return -b.speed end, function(b) return b.speed > 0 and b.speed < 1.95 end)
end
ns._PetBest = bestBeasts -- (tests)
-- Les plus recherchées que tu peux apprivoiser, la plus rapide d'abord (23/12/2026 : Brèchedent, 1 seconde, était caché par
-- Ta'shkal, l'autre félin aussi rapide : ici, plusieurs de la même famille)
local function wantedBeasts(q, max)
  local t, lvl = {}, myLevel()
  for _, b in ipairs(load()) do if b.lo > 0 and b.lo <= lvl and ns.PetWanted(b) and not b.f[8] and bestPlace(b) and hit(b, q or "") then t[#t + 1] = b end end
  table.sort(t, function(x, y)
    if x.speed ~= y.speed then return x.speed < y.speed end
    if x.rare ~= y.rare then return x.rare end
    if x.lo ~= y.lo then return x.lo > y.lo end
    return x.id < y.id
  end)
  for i = #t, (max or 8) + 1, -1 do t[i] = nil end
  return t
end
ns._PetWantedList = wantedBeasts -- (tests)
-- (la vitesse d'attaque est déjà en grand sur la carte)
local function quickCard(b) return card(b, { key = "best:w:", color = GREEN, line = ns.Tr("dégâts") .. " " .. pct(select(3, mults(b.f))) }) end
local function hurts(b) return card(b, { key = "best:d:", color = GREEN, line = ns.Tr("dégâts") .. " " .. pct(select(3, mults(b.f))) }) end
function VIEWS.best(list, q)
  local dmg, tank, fast = bestBeasts(q)
  local function group(title, t, make)
    if #t == 0 then return end
    list[#list + 1] = { header = title, count = #t }
    for _, b in ipairs(t) do list[#list + 1] = make(b) end
  end
  group(ns.FrEn("Les plus recherchées", "Most wanted"), wantedBeasts(q), quickCard)
  group(ns.FrEn("Pour faire mal", "To deal damage"), dmg, hurts)
  group(ns.FrEn("Pour encaisser à ta place", "To take the hits for you"), tank, function(b)
    local h, a = mults(b.f)
    return card(b, { key = "best:t:", color = GREEN, line = string.format(ns.FrEn("vie %s, armure %s", "health %s, armor %s"), pct(h), pct(a)) })
  end)
  group(ns.FrEn("En PvP, pour gêner les lanceurs de sorts", "In PvP, to disrupt casters"), fast, function(b)
    return card(b, { key = "best:f:", color = GREEN, line = ns.Tr("dégâts") .. " " .. pct(select(3, mults(b.f))) })
  end)
  hub.pageSub:SetText(myLevel() < 10 and ns.FrEn("On apprivoise à partir du niveau 10 : voici déjà les meilleures à viser.", "Taming starts at level 10: here are the best ones to aim for.") or ns.FrEn("Que tu peux apprivoiser dès maintenant, la meilleure en premier. Sous les plus recherchées : une bête par famille.", "Beasts you can tame right now, the best first. Below the most wanted: one beast per family."))
  withSheet(list, "Aucune bête ne correspond.")
end

-- (la zone est la même pour toutes : l'endroit précis à la place de son nom)
local function spotHere(b, map)
  for _, p in ipairs(b.places) do if p.map == map and p.pts[1] then return ns.FrEn("vers ", "around ") .. string.format("%.0f, %.0f", p.pts[1][1], p.pts[1][2]) end end
end
-- Près de toi : les bêtes de ta zone, celles qui t'apprennent quelque chose d'abord
function VIEWS.near(list, q)
  local map, lvl, now, high = hereMap(), myLevel(), {}, {}
  for _, b in ipairs(load()) do
    if isHere(b, map) and hit(b, q) then local t = (b.lo > 0 and b.lo <= lvl) and now or high; t[#t + 1] = b end
  end
  local n = {}
  for _, t in ipairs({ now, high }) do for _, b in ipairs(t) do n[b] = missing(b) end end
  local function order(x, y)
    if n[x] ~= n[y] then return n[x] > n[y] end
    if x.lo ~= y.lo then return x.lo > y.lo end
    return x.id < y.id
  end
  table.sort(now, order); table.sort(high, order)
  local function group(title, t)
    if #t == 0 then return end
    list[#list + 1] = { header = title, count = #t }
    for _, b in ipairs(t) do
      list[#list + 1] = card(b, { key = "near:", color = n[b] > 0 and GREEN or nil, line = n[b] > 0 and ns.N(n[b], ns.FrEn("rang à apprendre", "rank to learn"), ns.FrEn("rangs à apprendre", "ranks to learn")) or spotHere(b, map) })
    end
  end
  group(ns.FrEn("Que tu peux apprivoiser", "You can tame"), now)
  group(ns.FrEn("Trop hautes pour toi", "Too high for you"), high)
  local zone = map and ns.MapNameOrNil(map)
  hub.pageSub:SetText(zone and string.format(ns.FrEn("Les bêtes de ta zone : %s.", "Beasts in your zone: %s."), zone) or ns.FrEn("Ta zone n'est pas connue pour l'instant.", "Your zone is unknown right now."))
  -- Rien dans ta zone (une ville) : les bêtes à ta portée les plus proches, avec leur distance (24/12/2026 : page vide)
  local around = false
  if #now == 0 and #high == 0 and (q or "") == "" and ns.DistanceTo then
    local t, far, at = {}, {}, {}
    for _, b in ipairs(load()) do
      if b.lo > 0 and b.lo <= lvl then
        for _, p in ipairs(b.places) do
          local pt = p.map and p.pts and p.pts[1]
          local d = pt and ns.DistanceTo(p.map, pt[1], pt[2])
          if d and (not far[b] or d < far[b]) then far[b], at[b] = d, p end
        end
        if far[b] then t[#t + 1] = b end
      end
    end
    table.sort(t, function(x, y) if far[x] ~= far[y] then return far[x] < far[y] end return x.id < y.id end)
    if #t > 0 then
      around = true
      list[#list + 1] = { header = ns.FrEn("Les plus proches d'ici", "Closest to here"), count = math.min(12, #t) }
      for i = 1, math.min(12, #t) do
        local b = t[i]
        list[#list + 1] = card(b, { key = "near:", line = ns.DistanceText(far[b]) .. " · " .. placeName(at[b]) })
      end
    end
  end
  if around then hub.pageSub:SetText(zone and string.format(ns.FrEn("Aucune bête à apprivoiser ici (%s) : voici les plus proches.", "No beast to tame here (%s): these are the closest."), zone) or ns.FrEn("Aucune bête à apprivoiser ici : voici les plus proches.", "No beast to tame here: these are the closest.")) end
  withSheet(list, ns.FrEn("Aucune bête à apprivoiser ici. Change de zone, la liste suivra.", "No beast to tame here. Change zone and the list will follow."))
end

-- Les vues de la page, dans la liste de gauche de l'onglet Familiers (22/12/2026, « des sous-menus dans la liste de
-- gauche, toujours des retours à faire ») : on passe de l'une à l'autre d'un clic. La ligne de la page elle-même : « Familles ».
local LINES = {
  { "zone", "Rangs à apprendre", "Ability_Hunter_BeastTraining" }, { "best", "Meilleures bêtes", "INV_Misc_MonsterClaw_04" },
  { "fav", "Mes captures", "Ability_Hunter_SniperShot", kind = "fav" }, { "beast", "Toutes les bêtes", "INV_Misc_Spyglass_02" },
  { "abi", "Techniques et rangs", "Ability_Druid_FerociousBite", head = "Dressage" }, { "plan", "Plan de dressage", "INV_Misc_Note_01" },
  { "guide", "Bien apprivoiser", "INV_Misc_Book_09" }, { "trainer", "Maîtres des familiers", "INV_Misc_GroupLooking" } }
-- En haut de « Toutes les bêtes » (01/01/2027) : toutes, près de moi, les rares (les apparences sont avec les familles)
local NAMES = { [false] = "Toutes les bêtes", near = "Près de moi", look = "Belles apparences", rare = "Bêtes rares" }
local ABOUT = { { false, "Toutes" }, { "near", "Près de moi" }, { "rare", "Bêtes rares" } }
local function openView(view, kind)
  S.view, S.kind, S.fam, S.open, S.pick, S.famOpen, S.capDone = view, kind, nil, nil, nil, nil, false
  hub.query = nil
  resetScroll(); ns:ShowHub("pets")
end
local function lineOn(l)
  if S.view ~= (l.kind and "beast" or l[1]) then return false end
  if l.kind then return S.kind == l.kind end
  return l[1] ~= "beast" or S.kind ~= "fav"
end
HX.pageView.pets = { function() return (S.view or "fam") .. "|" .. (S.kind or "") .. "|" .. (S.view == "fam" and S.famOpen or "") end, function(v)
  local a, b, c = tostring(v):match("^(.-)|([^|]*)|?(.*)$")
  if a then S.view, S.kind, S.famOpen = a == "home" and "fam" or a, b ~= "" and b or nil, c ~= "" and T.familyOf(c) and c or nil end -- (« home » : l'ancienne vue d'ensemble)
end }
-- Où l'on est dans « Toutes les bêtes » : false, near ou rare ; nil ailleurs
local function about()
  if S.view == "near" then return S.view end
  if S.view == "beast" and S.kind ~= "fav" then return S.kind == "rare" and "rare" or false end
end
HX.VIEWS.pets = { when = function() return about() ~= nil end }
for i, l in ipairs(ABOUT) do
  HX.VIEWS.pets[i] = { "pets", l[2], on = function() return about() == l[1] end,
    set = function() S.view, S.kind, S.fam, S.open, S.pick = l[1] == "near" and "near" or "beast", l[1] == "rare" and "rare" or nil, nil, nil, nil; hub.query = nil end }
end
function ns._PetLines()
  local out = {}
  local here = hub.page == "pets"
  for _, l in ipairs(LINES) do
    out[#out + 1] = { key = l[1], name = l[2], icon = "Interface\\Icons\\" .. l[3], on = here and (lineOn(l) or l[1] == "beast" and about() ~= nil), head = l.head, click = function() openView(l.kind and "beast" or l[1], l.kind) end }
  end
  return out
end
function ns._PetViewName()
  if S.view == "fam" or S.view == "home" then return "Familles" end
  if S.view == "look" then return NAMES.look end
  local a = about()
  if a then return NAMES[a] end
  for _, l in ipairs(LINES) do if lineOn(l) then return l[2] end end
end
function ns._PetHome() openView("fam") end

-- Familles (01/01/2027, « les familiers par famille, en gardant les aperçus 3D ») : une carte par famille, les tiennes
-- d'abord ; un clic ouvre la famille. Dessous, quelques bêtes conseillées (l'ancienne vue d'ensemble).
local ROLE = { o = { "Attaque", { 1, 0.55, 0.4 } }, d = { "Défense", { 0.45, 0.72, 1 } }, g = { "Polyvalent", { 0.8, 0.84, 0.92 } } }
local function family(name)
  if not fams then
    fams = {}
    for _, b in ipairs(load()) do
      local f = fams[b.fam] or { beasts = {}, looks = {}, by = {} }
      fams[b.fam] = f
      f.beasts[#f.beasts + 1] = b
      if b.look > 0 then
        local l = f.by[b.look]
        if not l then l = { look = b.look, list = {}, lo = 99, hi = 0 }; f.by[b.look] = l; f.looks[#f.looks + 1] = l end
        l.list[#l.list + 1] = b
        if b.lo > 0 then l.lo, l.hi = math.min(l.lo, b.lo), math.max(l.hi, b.hi) end
      end
    end
    -- (l'image d'une famille : l'apparence que le plus de bêtes portent)
    for _, f in pairs(fams) do
      local top
      for _, l in ipairs(f.looks) do if l.list[1].disp > 0 and (not top or #l.list > #top.list) then top = l end end
      f.show = top and top.list[1] or f.beasts[1]
    end
  end
  return fams[name]
end
ns._PetFamily = family -- (tests)
-- Techniques que cette famille est seule à avoir
local function onlyOf(name)
  local out = {}
  for _, a in ipairs(ns.PET_ABILITIES or {}) do if a[4] == name then out[#out + 1] = abilityName(a) end end
  return table.concat(out, ", ")
end
local function mine(name)
  local ok, pets = pcall(ns.PetStableList or function() return {} end)
  local out = {}
  for _, p in ipairs(ok and type(pets) == "table" and pets or {}) do if p.family == name then out[#out + 1] = p end end
  return out
end
local function openFamily(name, pick)
  S.view, S.famOpen, S.famMode, S.kind, S.fam, S.pick = "fam", name or nil, "look", nil, nil, pick or nil
  local b = pick and ns.PetBeast(pick)
  if b and b.look == 0 then S.famMode = "beast" end -- (sans apparence connue : elle n'est que dans la liste des bêtes)
  if hub then hub.query = nil; resetScroll() end -- (fenêtre jamais ouverte : rien à remettre à zéro)
  ns:ShowHub("pets")
end
ns._PetOpenFamily = openFamily
local function drawFamily(c, _, d, w, h)
  local x, s, f = parts(c), skin(), d.fam
  c.plate:SetVertexColor(rgb(ns._Tones().row))
  c.edge = d.mine and { 0.2, 0.62, 0.32 } or false
  stage(c, x, d.show, 6, 6, w - 12, h - 84)
  clearText(c)
  for _, t in ipairs({ c.name, c.sub, c.foot, x.how }) do t:SetJustifyH("LEFT"); t:SetWidth(w - 20); t:SetWordWrap(false) end
  c.name:SetPoint("TOPLEFT", 10, -(h - 72)); c.sub:SetPoint("TOPLEFT", 10, -(h - 53)); c.foot:SetPoint("TOPLEFT", 10, -(h - 37))
  x.how:ClearAllPoints(); x.how:SetPoint("TOPLEFT", 10, -(h - 21))
  c.val:SetPoint("TOPRIGHT", -10, -(h - 53)); c.val:SetJustifyH("RIGHT")
  ns.SetShownText(c.name, d.title); c.name:SetTextColor(rgb(s.text))
  ns.SetShownText(c.sub, ns.Tr(ROLE[f[3]][1])); c.sub:SetTextColor(rgb(ROLE[f[3]][2])); c.sub:SetAlpha(1)
  ns.SetShownText(c.foot, d.only ~= "" and d.only or ns.FrEn("Aucune technique à elle", "No ability of its own")); c.foot:SetTextColor(rgb(d.only ~= "" and s.text or s.muted))
  ns.SetShownText(c.val, tostring(d.count)); c.val:SetTextColor(rgb(s.muted))
  ns.SetShownText(x.how, d.mine or d.looks); x.how:SetTextColor(rgb(d.mine and GREEN or s.muted)); x.how:Show()
end
-- Combien de cartes de cette largeur tiennent sur une rangée
local function across(w, least, most, cut)
  return math.max(least, math.min(most, math.floor(((ns.isNum(BODY_W) and BODY_W or 900) - (cut or 0)) / w)))
end
local function familyCard(f)
  local x, own = family(f[1]), mine(f[1])
  if not x then return nil end
  local names = {}
  for _, p in ipairs(own) do names[#names + 1] = p.name .. (p.level and " · " .. ns.FrEn("niv. ", "lvl ") .. p.level or "") end
  return { key = "fam:" .. f[1], fam = f, show = x.show, title = T.word(f[1]), noWish = true, cell = across(178, 3, 7), cellH = 196, draw = drawFamily, icon = "Interface\\Icons\\" .. f[2],
    count = ns.N(#x.beasts, ns.FrEn("bête", "beast"), ns.FrEn("bêtes", "beasts")), looks = ns.N(#x.looks, ns.FrEn("apparence", "look"), ns.FrEn("apparences", "looks")),
    only = onlyOf(f[1]), mine = #names > 0 and table.concat(names, ", ") or nil, onClick = function() openFamily(f[1]) end }
end
-- Ce qu'une famille a de plus ou de moins que la moyenne, pour le bandeau de sa page
local function drawBand(c, _, d, w, h)
  local x, s, f = parts(c), skin(), d.fam
  x.want = false
  c.plate:SetVertexColor(rgb(ns._Tones().well))
  x.ring:ClearAllPoints(); x.ring:SetPoint("LEFT", 12, 0); x.ring:SetSize(h - 20, h - 20); x.ring:SetVertexColor(rgb(ROLE[f[3]][2])); x.ring:Show()
  x.face:ClearAllPoints(); x.face:SetPoint("CENTER", x.ring, "CENTER"); x.face:SetSize(h - 24, h - 24); portrait(x.face, d.show); x.face:Show()
  clearText(c)
  local left = h + 4
  for _, t in ipairs({ c.name, c.sub, c.foot }) do t:SetJustifyH("LEFT"); t:SetWidth(w - left - 170); t:SetWordWrap(false) end
  c.name:SetPoint("TOPLEFT", left, -10); c.sub:SetPoint("TOPLEFT", c.name, "BOTTOMLEFT", 0, -4); c.foot:SetPoint("TOPLEFT", c.sub, "BOTTOMLEFT", 0, -3)
  c.val:SetPoint("RIGHT", -14, 0); c.val:SetJustifyH("RIGHT")
  ns.SetShownText(c.name, ns.Tr(ROLE[f[3]][1])); c.name:SetTextColor(rgb(ROLE[f[3]][2]))
  ns.SetShownText(c.sub, ns.Tr("Mange") .. " : " .. T.words(f[4])); c.sub:SetTextColor(rgb(s.muted)); c.sub:SetAlpha(1)
  ns.SetShownText(c.foot, d.mine or d.only ~= "" and ns.Tr("Seule à avoir") .. " " .. d.only or ""); c.foot:SetTextColor(rgb(d.mine and GREEN or s.text))
  local hp, ar, dm = mults(f)
  local function one(v, word) return "|cff" .. (v > 1.001 and "59ff73" or v < 0.999 and "ff8a66" or "e6e9f2") .. pct(v) .. "|r " .. word end
  c.val:SetText(f[8] and ns.Tr("pas encore confirmée") or one(hp, ns.FrEn("vie", "health")) .. "\n" .. one(ar, ns.FrEn("armure", "armor")) .. "\n" .. one(dm, ns.FrEn("dégâts", "damage")))
  c.val:SetTextColor(rgb(s.text))
end
local GALLERY = { { "fam", "Familles" }, { "look", "Apparences" } }
local function gallery() ns._ToolChoice(1, "", GALLERY, S.view, function(v) S.view, S.famOpen, S.fam, S.pick = v, nil, nil, nil; resetScroll(); ns:ShowHub("pets") end) end

-- Une famille : ce qu'elle vaut, ses apparences (ou toutes ses bêtes) en 3D, ses techniques ; la fiche à droite
local function oneFamily(list, q)
  local f, x = T.familyOf(S.famOpen), family(S.famOpen)
  if not (f and x) then S.famOpen = nil; return VIEWS.fam(list, q) end
  local function redraw() resetScroll(); ns:ShowHub("pets") end
  hub.toolFirst = true
  toolButton(1, "← " .. ns.Tr("Familles"), 100, function() openFamily(nil) end)
  local look = S.famMode ~= "beast"
  S.famSort = S.famSort or "speed"
  ns._ToolChoice(2, "", { { "look", "Apparences" }, { "beast", "Toutes ses bêtes" } }, look and "look" or "beast", function(v) S.famMode = v; redraw() end)
  ns._ToolChoice(3, "", { { "all", "Tous les niveaux" }, { "can", "À ta portée" } }, S.famLevel or "all", function(v) S.famLevel = v; redraw() end)
  HX.listChoice(4, "Trier", { { "speed", "Vitesse d'attaque" }, { "level", "Niveau" }, { "name", "Nom" } }, S.famSort, function(v) S.famSort = v; redraw() end)
  hub.pageTitle:SetText(T.word(f[1]))
  local lvl, names = myLevel(), {}
  local function fits(b) return hit(b, q) and (S.famLevel ~= "can" or b.lo > 0 and b.lo <= lvl) end
  local function before(a, b)
    if S.famSort == "name" then
      names[a], names[b] = names[a] or ns.Fold(nameOf(a)), names[b] or ns.Fold(nameOf(b))
      if names[a] ~= names[b] then return names[a] < names[b] end
    elseif S.famSort == "speed" then
      local u, v = a.speed > 0 and a.speed or 99, b.speed > 0 and b.speed or 99
      if u ~= v then return u < v end
      if a.rare ~= b.rare then return a.rare end
    end
    if a.lo ~= b.lo then return a.lo < b.lo end
    return a.id < b.id
  end
  local own = mine(f[1])
  for i, p in ipairs(own) do
    own[i] = p.name .. (p.level and " · " .. string.format(ns.FrEn("niveau %d", "level %d"), p.level) or "") .. " · " .. (p.out and ns.Tr("avec toi") or p.active and ns.Tr("dans tes emplacements") or ns.Tr("à l'écurie"))
  end
  if q == "" then
    list[#list + 1] = { key = "band:" .. f[1], fam = f, show = x.show, title = T.word(f[1]), only = onlyOf(f[1]), mine = #own > 0 and table.concat(own, " ; ") or nil, noWish = true, cell = 1, cellH = 74, draw = drawBand }
  end
  if look then
    local got = {}
    for _, l in ipairs(x.looks) do
      local keep = {}
      for _, b in ipairs(l.list) do if fits(b) then keep[#keep + 1] = b end end
      table.sort(keep, before)
      if keep[1] then got[#got + 1] = { b = keep[1], list = keep, l = l } end
    end
    table.sort(got, function(a, b) return before(a.b, b.b) end)
    list[#list + 1] = { header = ns.FrEn("Apparences", "Looks"), count = #got }
    for _, g in ipairs(got) do
      local key, lo, hi = "flook:" .. g.l.look, 99, 0
      for _, b in ipairs(g.list) do if b.lo > 0 then lo, hi = math.min(lo, b.lo), math.max(hi, b.hi) end end
      list[#list + 1] = { key = key, beast = g.b, title = nameOf(g.b), noWish = true, cell = across(190, 3, 5, SHEET_W + GAP), cellH = 180, draw = drawLook, icon = "Interface\\Icons\\" .. f[2],
        sub = (#g.list > 1 and ns.N(#g.list, "", ns.FrEn("bêtes", "beasts")) or ns.FrEn("seule à l'avoir", "the only one")) .. (hi > 0 and " · " .. ns.FrEn("niv. ", "lvl ") .. (lo < hi and lo .. "-" .. hi or lo) or ""),
        onClick = pickFn(g.b, key) }
    end
  else
    local got = {}
    for _, b in ipairs(x.beasts) do if fits(b) then got[#got + 1] = b end end
    table.sort(got, before)
    list[#list + 1] = { header = ns.FrEn("Ses bêtes", "Its beasts"), count = #got }
    for _, b in ipairs(got) do list[#list + 1] = card(b, { key = "fbeast:" }) end
  end
  if q == "" then
    list[#list + 1] = { header = ns.FrEn("Ses techniques", "Its abilities") }
    for key in f[5]:gmatch("[^,]+") do
      local a = ability(key)
      if a then
        local best = ns:PetBestRank(a)
        list[#list + 1] = { key = "fabi:" .. key, title = abilityName(a), icon = "Interface\\Icons\\" .. a[2], quality = 1, noWish = true,
          sub = a[4] == f[1] and ns.FrEn("elle est seule à l'avoir", "only this family has it") or T.txt(a[5]),
          right = best == 0 and ns.Tr("pas apprise") or string.format(ns.FrEn("rang %d / %d", "rank %d / %d"), best, #a.r), rightColor = best == #a.r and GREEN or best > 0 and GOLD or GREY,
          onClick = function() S.view, S.open, S.fam = "abi", "a:" .. a[1], nil; resetScroll(); ns:ShowHub("pets") end }
      end
    end
    local n = select(2, f[6]:gsub("[^,]+", ""))
    if n > 0 then
      list[#list + 1] = { key = "fabi:master", title = string.format(ns.FrEn("Et %d chez les maîtres des familiers", "And %d from pet trainers"), n), icon = "Interface\\Icons\\INV_Misc_GroupLooking", quality = 1, noWish = true,
        sub = T.words(f[6]), right = ns.FrEn("Les trouver", "Find them"), onClick = function() S.view = "trainer"; resetScroll(); ns:ShowHub("pets") end }
    end
  end
  hub.pageSub:SetText(f[8] and ns.Tr("Famille pas encore confirmée dans Forever.") or ns.FrEn("Clique sur une apparence : son modèle, les bêtes qui la portent et où les trouver.", "Click a look: its model, the beasts that wear it and where to find them."))
  withSheet(list, "Aucune bête ne correspond.")
end
function VIEWS.fam(list, q)
  if S.famOpen then return oneFamily(list, q) end
  gallery()
  -- Un mot tapé : les familles de ce nom, puis toutes les bêtes qui y répondent
  if q ~= "" then
    for _, f in ipairs(ns.PET_FAMILIES or {}) do
      if ns.Fold(T.word(f[1])):find(q, 1, true) or ns.Fold(f[1]):find(q, 1, true) then
        local x = family(f[1])
        if x then list[#list + 1] = { key = "famrow:" .. f[1], title = T.word(f[1]), icon = "Interface\\Icons\\" .. f[2], quality = 1, noWish = true, sub = ns.Tr("Famille de familiers"),
          right = ns.N(#x.beasts, ns.FrEn("bête", "beast"), ns.FrEn("bêtes", "beasts")), onClick = function() openFamily(f[1]) end } end
      end
    end
    local n = 0
    for _, b in ipairs(load()) do if hit(b, q) then n = n + 1; list[#list + 1] = card(b) end end
    hub.pageSub:SetText(n > 0 and ns.N(n, ns.FrEn("bête trouvée", "beast found"), ns.FrEn("bêtes trouvées", "beasts found")) or "")
    return withSheet(list, "Aucune bête ne correspond.")
  end
  ns._ToolChoice(2, "", { { "all", "Toutes" }, { "o", "Attaque" }, { "d", "Défense" }, { "g", "Polyvalent" } }, S.role or "all", function(v) S.role = v; resetScroll(); ns:ShowHub("pets") end)
  local got, rank, label = {}, {}, {}
  for _, f in ipairs(ns.PET_FAMILIES or {}) do
    if family(f[1]) and ((S.role or "all") == "all" or f[3] == S.role) then got[#got + 1] = f; rank[f] = f[8] and 2 or #mine(f[1]) > 0 and 0 or 1; label[f] = ns.Fold(T.word(f[1])) end
  end
  table.sort(got, function(a, b) if rank[a] ~= rank[b] then return rank[a] < rank[b] end return label[a] < label[b] end)
  for _, f in ipairs(got) do list[#list + 1] = familyCard(f) end
  -- (une famille du jeu sans bête confirmée dans Forever : dite, pas montrée en carte)
  for _, f in ipairs(ns.PET_FAMILIES or {}) do
    if not family(f[1]) and ((S.role or "all") == "all" or f[3] == S.role) then
      list[#list + 1] = { key = "fam:" .. f[1], title = T.word(f[1]), icon = "Interface\\Icons\\" .. f[2], quality = 1, noWish = true, sub = ns.Tr("bêtes pas encore confirmées dans Forever"), right = ns.Tr(ROLE[f[3]][1]), rightColor = ROLE[f[3]][2] }
    end
  end
  -- Conseillées pour toi : des bêtes à prendre maintenant, et pourquoi
  local learn, tips, seen = {}, {}, {}
  for _, g in ipairs(ns.PetGoals()) do if not g.later then learn[#learn + 1] = g end end
  local function put(b, why) if #tips < 4 and not seen[b.id] then seen[b.id] = true; tips[#tips + 1] = { b, why } end end
  for _, b in ipairs(wantedBeasts("", 2)) do put(b, string.format(ns.FrEn("attaque toutes les %s", "attacks every %s"), speedText(b.speed))) end
  for i = 1, 2 do local g = learn[i]; if g then put(g.b, string.format(ns.FrEn("%s rang %d", "%s rank %d"), abilityName(g.a), g.rank)) end end
  for _, b in ipairs((bestBeasts())) do put(b, ns.Tr("dégâts") .. " " .. pct(select(3, mults(b.f)))) end
  if #tips > 0 and (S.role or "all") == "all" then
    list[#list + 1] = { header = ns.FrEn("Conseillées pour toi", "Suggested for you") }
    for _, t in ipairs(tips) do
      local b = t[1]
      list[#list + 1] = { key = "tip:" .. b.id, tipBeast = b, beast = b, title = nameOf(b), sub = t[2], noWish = true, cell = 4, cellH = 168, draw = drawLook, icon = "Interface\\Icons\\" .. b.f[2], onClick = function() openFamily(b.fam, b.id) end }
    end
  end
  hub.pageSub:SetText(ns.FrEn("Choisis une famille : ses apparences en 3D, ses bêtes et où les trouver. Les tiennes d'abord.", "Pick a family: its looks in 3D, its beasts and where to find them. Yours first."))
  showRows(list, "Rien à montrer.")
end

-- Mes captures : les bêtes que tu suis et, pour celle choisie, les étapes une à une ; « Réussies » : celles que tu as eues
function VIEWS.captures(list, q)
  local done = S.capDone == true
  ns._ToolChoice(1, "", { { false, "En cours" }, { true, "Réussies" } }, done, function(v) S.capDone, S.pick = v, nil; resetScroll(); ns:ShowHub("pets") end)
  local got, tamed = {}, ns.PetTamedList()
  for _, b in ipairs(load()) do if (done and tamed[b.id] or not done and favs()[b.id]) and hit(b, q) then got[#got + 1] = b end end
  if done then
    table.sort(got, function(a, b) if tamed[a.id] ~= tamed[b.id] then return tamed[a.id] > tamed[b.id] end return a.id < b.id end)
    for _, b in ipairs(got) do list[#list + 1] = card(b, { key = "tamed:", color = GREEN, line = ns.FrEn("apprivoisée le ", "tamed on ") .. ns.Date("%d/%m/%Y", tamed[b.id]) }) end
    hub.pageSub:SetText(#got > 0 and ns.FrEn("Notées au moment où tu les apprivoises.", "Recorded when you tame them.") or "")
    return withSheet(list, ns.FrEn("Aucune capture notée pour l'instant. Chaque bête que tu apprivoises viendra s'ajouter ici.", "No capture recorded yet. Every beast you tame will be added here."))
  end
  local cur
  for _, b in ipairs(got) do if b.id == S.pick then cur = b end end
  cur = cur or got[1]
  for _, b in ipairs(got) do
    local d = card(b, { key = "cap:" })
    d.onClick = function() S.pick, hub.selKey = b.id, d.key; ns:ShowHub("pets") end
    list[#list + 1] = d
  end
  if cur then
    S.pick, hub.selKey = cur.id, "cap:" .. cur.id
    local r, goal, now, n = ns.PetCapture(cur), ns.PetGoal(cur.id), nil, 0
    for i, t in ipairs(r.steps) do if t.done then n = n + 1 elseif not now then now = i end end
    list[#list + 1] = { header = string.format(ns.FrEn("Les étapes : %s", "The steps: %s"), nameOf(cur)), count = n .. " / " .. #r.steps }
    for i, t in ipairs(r.steps) do
      local at = t.at
      list[#list + 1] = { key = "capstep:" .. i, title = i .. ". " .. t.text, sub = t.sub, noWish = true, quality = 1, titleColor = t.done and GREEN or i == now and GOLD or nil,
        icon = t.done and "Interface\\RaidFrame\\ReadyCheck-Ready" or t.tame and "Interface\\Icons\\Ability_Hunter_BeastTaming" or at and "Interface\\Icons\\INV_Misc_Map_01" or "Interface\\Icons\\INV_Misc_Note_01",
        right = t.need and (t.cur .. " / " .. t.need) or t.tame and ns.FrEn("Les conseils ›", "The tips ›") or not t.done and at and ns.FrEn("M'y emmener ›", "Take me there ›") or nil,
        onClick = t.tame and function() S.view, S.kind = "guide", nil; resetScroll(); ns:ShowHub("pets") end or not t.done and at and function()
          if goal and i == now and ns.PetCaptureShown() then ns.Goals.go(goal) -- (la flèche passera seule à l'étape suivante)
          elseif ns.GoTo(at.map, at.x, at.y, at.label, true) then ns.Notice(string.format(ns.FrEn("Repère placé : %s.", "Pin placed: %s."), at.label)) end
          if ns.ShowPetArea and not cur.call and t.text:find(nameOf(cur), 1, true) then ns.ShowPetArea(cur.id, at.map, at.x, at.y) end
        end or nil }
    end
    list[#list + 1] = { key = "capstep:food", title = (#r.steps + 1) .. ". " .. ns.FrEn("Nourris-la tout de suite", "Feed it right away"), sub = ns.Tr("Mange") .. " : " .. T.words(cur.f[4]), noWish = true, quality = 1,
      icon = "Interface\\Icons\\Ability_Hunter_BeastTraining" }
    if ns.PetCaptureShown() and not goal then
      list[#list + 1] = { key = "capstep:show", title = ns.FrEn("Mettre ses étapes à l'écran", "Put its steps on screen"), sub = ns.FrEn("Elles s'affichent sous tes quêtes, avec la flèche.", "They show under your quests, with the arrow."), noWish = true, quality = 1,
        icon = "Interface\\Icons\\INV_Misc_Spyglass_03", right = ns.FrEn("Suivre ›", "Track ›"), onClick = function() ns.Goals.follow("pet", cur.id); ns:ShowHub("pets") end }
    end
  end
  hub.pageSub:SetText(#got > 0 and (ns.PetCaptureShown() and cur and ns.PetGoal(cur.id) and ns.FrEn("Les étapes sont aussi sous tes quêtes, à l'écran. La capture est notée toute seule.", "The steps are also under your quests, on screen. The capture is recorded on its own.")
    or ns.FrEn("Ses lieux sont sur la carte. La capture est notée toute seule.", "Its spots are on the map. The capture is recorded on its own.")) or "")
  withSheet(list, "Aucune bête ne correspond.")
end
function ns._PetShowCaptures(id) S.view, S.kind, S.capDone, S.fam, S.pick = "beast", "fav", false, nil, id; if hub then hub.query = nil; resetScroll() end; ns:ShowHub("pets") end

-- Guide : ce qui te manque pour apprivoiser, comment s'y prendre, les bêtes à faire venir et les plus recherchées
function VIEWS.guide(list, q)
  local lvl = myLevel()
  local function row(key, icon, title, sub, right, color, click)
    if q ~= "" and not (ns.Fold(ns.Tr(title)):find(q, 1, true) or ns.Fold(ns.Tr(sub)):find(q, 1, true)) then return end
    list[#list + 1] = { key = "guide:" .. key, title = title, sub = sub, icon = "Interface\\Icons\\" .. icon, quality = 1, noWish = true, right = right, rightColor = color, onClick = click }
  end
  local function filter(kind) return function() S.view, S.kind, S.fam, S.sort = "beast", kind, nil, "level"; resetScroll(); ns:ShowHub("pets") end end
  local can, hot, soon, call = 0, {}, {}, {}
  for _, b in ipairs(load()) do
    local ok = b.lo > 0 and b.lo <= lvl
    if ok then can = can + 1 end
    if hit(b, q) then
      if b.call then call[#call + 1] = b
      elseif ns.PetWanted(b) then
        if ok then hot[#hot + 1] = b elseif b.lo > 0 and b.lo <= lvl + 10 then soon[#soon + 1] = b end
      end
    end
  end
  local okP, pets = pcall(ns.PetStableList or function() return {} end)
  local pet = okP and type(pets) == "table" and pets[1] or nil
  local out = pet and pet.out
  list[#list + 1] = { header = "Avant de partir" }
  row("level", "Ability_Hunter_BeastTaming", ns.FrEn("Ton niveau décide de tout", "Your level decides everything"),
    string.format(ns.FrEn("Une bête ne s'apprivoise que si elle a ton niveau ou moins. Au niveau %d : %d bêtes.", "You can only tame a beast at your level or below. At level %d: %d beasts."), lvl, can),
    lvl < 10 and "à partir du niveau 10" or "Les voir", lvl < 10 and GOLD or accent(), filter("can"))
  row("pet", "Ability_Hunter_BeastCall", "Pars sans familier", "Laisse le tien à l'écurie : elle garde deux familiers, en plus de celui qui te suit.",
    out and string.format(ns.FrEn("%s est avec toi", "%s is with you"), pet.name) or pet and "c'est bon" or nil, out and GOLD or GREEN)
  row("call", "INV_Misc_Note_01", "Regarde si elle doit être appelée", "Certaines ne sont pas dans le monde : une quête ou un objet les fait venir. Les étapes sont dans leur fiche.", "Les voir", accent(), filter("call"))
  list[#list + 1] = { header = "Sur place" }
  row("trap", "Spell_Frost_ChainsOfIce", "Pose un piège givrant", "Place-toi derrière : la bête s'y prend en venant vers toi, et tu gagnes du temps.")
  row("range", "Ability_Hunter_SniperShot", "Commence de loin", "Lance Apprivoise une bête à portée maximale. L'incantation est longue : si elle est coupée, recommence.")
  row("alive", "Ability_Hunter_MarkedForDeath", "Ne la tue pas", "Pas de tir avant, pas de poison ni de familier d'un ami : une bête blessée ou prise par un autre se perd.")
  list[#list + 1] = { header = "Ensuite" }
  row("food", "INV_Misc_Food_15", "Nourris-la tout de suite", "Elle arrive méfiante. Contente, elle frappe plus fort et te fait vite confiance. Ce qu'elle mange est dans sa fiche.")
  row("learn", "Ability_Hunter_BeastTraining", "Apprends ses techniques", "Bats-toi avec elle : tu apprends son rang, puis tu peux l'enseigner à tes autres familiers.", "Pour toi", accent(), function() S.view = "zone"; resetScroll(); ns:ShowHub("pets") end)
  local function group(title, t, most)
    if #t == 0 then return end
    list[#list + 1] = { header = title, count = #t }
    for i = 1, math.min(#t, most) do list[#list + 1] = card(t[i], { key = "guide:" }) end
  end
  group("À faire venir : une quête, un objet", call, 40)
  table.sort(hot, function(x, y) if x.speed ~= y.speed then return x.speed < y.speed end if x.lo ~= y.lo then return x.lo > y.lo end return x.id < y.id end)
  group("Les plus recherchées, à ton niveau", hot, 12)
  group("Dans moins de dix niveaux", soon, 12)
  hub.pageSub:SetText("Tout pour réussir ton prochain apprivoisement. En rouge : les bêtes trop hautes pour toi.")
  withSheet(list, "Aucune bête ne correspond.")
end

-- Pour toi : pour chaque technique, le plus haut rang de ton niveau qui te manque et la bête la plus simple à prendre
function ns.PetGoals()
  local lvl, map, out = myLevel(), hereMap(), {}
  local ok, pets = pcall(ns.PetStableList or function() return {} end)
  local mine = {}
  for _, p in ipairs(ok and type(pets) == "table" and pets or {}) do mine[p.family] = mine[p.family] or p.name end
  for _, a in ipairs(ns.PET_ABILITIES or {}) do
    if a[3] == "w" and not (ns.PetAlertIgnored and ns.PetAlertIgnored(a[1])) then
      local best, want, soon = ns:PetBestRank(a), nil, nil
      for i, r in ipairs(a.r) do
        if i > best then if r[1] <= lvl then want = i elseif not soon then soon = i end end
      end
      -- (personne à ton niveau n'enseigne ce rang : le rang d'en dessous, sinon plus tard)
      local function find(rank, any)
        local pick, score, others
        for _, b in ipairs(load()) do
          for _, t in ipairs(b.teach) do
            if t.key == a[1] and t.rank == rank and #b.places > 0 and (any or (b.lo > 0 and b.lo <= lvl)) then
              others = (others or 0) + 1
              local sc = (isHere(b, map) and 0 or 1000) + (bestPlace(b) and 0 or 400) + (b.elite and 300 or 0) + (b.call and 300 or 0) + (b.rare and 200 or 0) + b.lo
              if not score or sc < score then pick, score = b, sc end
            end
          end
        end
        return pick, others
      end
      local b, n, rank, later
      for i = want or 0, best + 1, -1 do b, n = find(i); if b then rank = i break end end
      if not b and (want or soon) then rank, later = want or soon, true; b, n = find(rank, true) end
      if b then
        local pet
        for fam, name in pairs(mine) do if a[4] == "*" or ("," .. a[4] .. ","):find("," .. fam .. ",", 1, true) then pet = pet and (pet < name and pet or name) or name end end
        out[#out + 1] = { a = a, rank = rank, b = b, n = n, later = later, here = not later and isHere(b, map), pet = pet }
      end
    end
  end
  table.sort(out, function(x, y)
    if (x.pet ~= nil) ~= (y.pet ~= nil) then return x.pet ~= nil end
    if x.b.lo ~= y.b.lo then return x.b.lo < y.b.lo end
    return x.a[1] < y.a[1]
  end)
  return out
end
function VIEWS.goals(list, q)
  local groups = { { "Dans ta zone", {} }, { "Ailleurs, à ta portée", {} }, { "Plus tard", {} } }
  for _, g in ipairs(ns.PetGoals()) do
    if hit(g.b, q) or ns.Fold(abilityName(g.a)):find(q, 1, true) then
      local t = groups[g.later and 3 or g.here and 1 or 2][2]
      t[#t + 1] = card(g.b, { key = "goal:" .. g.a[1] .. ":", color = GOLD, line = string.format(ns.FrEn("%s rang %d", "%s rank %d"), abilityName(g.a), g.rank) .. (g.pet and ns.FrEn(" · pour ", " · for ") .. g.pet or "") })
    end
  end
  for _, g in ipairs(groups) do
    if #g[2] > 0 then
      list[#list + 1] = { header = g[1], count = #g[2] }
      for _, d in ipairs(g[2]) do list[#list + 1] = d end
    end
  end
  hub.pageSub:SetText("Une bête par technique : la plus simple à apprivoiser pour le meilleur rang qui te manque à ton niveau.")
  withSheet(list, "Tu connais tous les rangs que des bêtes enseignent.")
end

function VIEWS.look(list, q)
  ns._ToolChoice(1, "", { { "fam", "Familles" }, { "look", "Apparences" } }, "look", function(v) S.view, S.famOpen, S.fam, S.pick = v, nil, nil, nil; resetScroll(); ns:ShowHub("pets") end)
  ns._ToolChoice(2, "Famille", famChoices(), S.fam or false, function(v) S.fam = v; resetScroll(); ns:ShowHub("pets") end)
  local n = 0
  for _, f in ipairs(ns.PET_FAMILIES or {}) do
    if not S.fam or S.fam == f[1] then
      local by, order = {}, {}
      for _, b in ipairs(load()) do
        if b.fam == f[1] and b.look > 0 and hit(b, q) then
          if not by[b.look] then by[b.look] = { b = b, n = 0 }; order[#order + 1] = by[b.look] end
          by[b.look].n = by[b.look].n + 1
        end
      end
      if #order > 0 then
        n = n + #order
        list[#list + 1] = { header = T.word(f[1]), count = #order }
        for _, o in ipairs(order) do
          local key = "look:" .. f[1] .. ":" .. o.b.look
          list[#list + 1] = { key = key, beast = o.b, title = nameOf(o.b), noWish = true, cell = 3, cellH = 180, draw = drawLook, icon = "Interface\\Icons\\" .. f[2],
            sub = (o.n > 1 and ns.N(o.n, "", ns.FrEn("bêtes", "beasts")) .. " · " or "") .. ns.FrEn("dès le niveau ", "from level ") .. o.b.lo, onClick = pickFn(o.b, key) }
        end
      end
    end
  end
  hub.pageSub:SetText(string.format(ns.FrEn("%d allures différentes. Clique sur l'une d'elles : son modèle en 3D et toutes les bêtes qui la portent.", "%d different looks. Click one: its 3D model and every beast that wears it."), n))
  withSheet(list, "Aucune bête ne correspond.")
end

-- Plan de dressage (refait le 23/12/2026) : le meilleur choix pour ton familier, montré tout de suite ; un clic sur une
-- technique le change, et il devient le tien. p = { fam, level, goal, ranks = { [famille] = { [technique] = rang } }, own }
local function plan()
  local c = ns.ConfortChar()
  c.petPlan = type(c.petPlan) == "table" and c.petPlan or {}
  local p = c.petPlan
  local ok, pets = pcall(ns.PetStableList or function() return {} end)
  local pet = ok and type(pets) == "table" and pets[1] or nil
  p.ranks = type(p.ranks) == "table" and p.ranks or {}
  p.own = type(p.own) == "table" and p.own or {}
  p.loyal = nil -- (loyauté : la plus haute, ou celle du familier présent)
  local fam = p.fam or pet and pet.family or "Cat"
  local r = p.ranks[fam]
  if type(r) ~= "table" then r = {}; p.ranks[fam] = r end
  return p, pet, fam, r, (p.own[fam] or next(r) ~= nil) and true or false
end
-- Plan conseillé. D'abord ce qui sert à l'objectif, au plus haut rang possible ; puis tous les points qui restent partagés
-- entre Endurance et Armure : tous les couples de rangs sont essayés, le plus solide gagne (aucun point perdu pour rien).
--   dmg  : technique de la famille, attaques, course · solo : Grondement, technique, une attaque, le reste en résistance
--   pvp  : technique, camouflage, course, attaques, et l'endurance avant l'armure
local GENERIC = { Bite = true, Claw = true, Cower = true, Dash = true, Dive = true, Prowl = true }
local GOAL = { dmg = { { "Claw", "Bite", "Dash", "Dive" }, 1.3, 1 }, solo = { { "Growl", "Claw|Bite" }, 1, 1.1 }, pvp = { { "Prowl", "Dash", "Dive", "Bite", "Claw" }, 2, 1 } }
local function has(f, key) return ("," .. f[5] .. "," .. f[6] .. ","):find("," .. key .. ",", 1, true) ~= nil end
local function amount(r) return tonumber(tostring(r[3]):match("(%d+)%.?|")) or 0 end
local function advised(f, level, total, goal)
  local g = GOAL[goal] or GOAL.dmg
  local out, left, order = {}, total, {}
  for key in f[5]:gmatch("[^,]+") do if not GENERIC[key] then order[#order + 1] = key end end
  for _, k in ipairs(g[1]) do
    for key in k:gmatch("[^|]+") do if has(f, key) then order[#order + 1] = key break end end
  end
  for _, key in ipairs(order) do
    local a = ability(key)
    for i = a and #a.r or 0, 1, -1 do
      if a.r[i][1] <= level and a.r[i][2] <= left then out[key] = i; left = left - a.r[i][2]; break end
    end
  end
  local st, ar = has(f, "Great Stamina") and ability("Great Stamina"), has(f, "Natural Armor") and ability("Natural Armor")
  if not (st and ar) then return out end
  local topS, topA, best, bs, ba, bc = amount(st.r[#st.r]), amount(ar.r[#ar.r]), 0, 0, 0, 0
  for i = 0, #st.r do
    for j = 0, #ar.r do
      local x, y = st.r[i], ar.r[j]
      local cost = (x and x[2] or 0) + (y and y[2] or 0)
      if cost <= left and (not x or x[1] <= level) and (not y or y[1] <= level) then
        local v = (x and amount(x) / topS or 0) * g[2] + (y and amount(y) / topA or 0) * g[3]
        if v > best + 1e-9 or v > best - 1e-9 and cost < bc then best, bs, ba, bc = v, i, j, cost end
      end
    end
  end
  if bs > 0 then out["Great Stamina"] = bs end
  if ba > 0 then out["Natural Armor"] = ba end
  -- (un reste trop petit pour la résistance : encore une attaque ou la course, au rang qui rentre)
  left = left - bc
  for _, key in ipairs({ "Claw", "Bite", "Dash", "Dive" }) do
    local a = not out[key] and has(f, key) and ability(key)
    for i = a and #a.r or 0, 1, -1 do
      if a.r[i][1] <= level and a.r[i][2] <= left then out[key] = i; left = left - a.r[i][2]; break end
    end
  end
  return out
end
ns._PetAdvised = advised -- (tests)
-- Bête la plus simple qui enseigne ce rang, à ton niveau
local function teacher(key, rank)
  local best, score
  local lvl, map = myLevel(), hereMap()
  for _, b in ipairs(load()) do
    if b.lo > 0 and b.lo <= lvl and #b.places > 0 then
      for _, t in ipairs(b.teach) do
        if t.key == key and t.rank == rank then
          local sc = (isHere(b, map) and 0 or 1000) + (bestPlace(b) and 0 or 400) + (b.elite and 300 or 0) + (b.call and 300 or 0) + (b.rare and 200 or 0) + b.lo
          if not score or sc < score then best, score = b, sc end
        end
      end
    end
  end
  return best
end
function VIEWS.plan(list, q)
  local p, pet, fam, saved, own = plan()
  local mine = pet and pet.out and pet.family == fam and pet or nil
  local level = p.level or mine and mine.level or myLevel()
  local real, spentNow
  if mine and not p.level then real, spentNow = ns.PetPointsNow() end
  local total = real or ns.PetPoints(level, 6)
  local f = T.familyOf(fam) or ns.PET_FAMILIES[1]
  local goal = GOAL[p.goal] and p.goal or "dmg"
  local ranks = own and saved or advised(f, level, total, goal)
  -- (premier changement : le plan montré devient le tien)
  local function change(key, r)
    if not own then for k in pairs(saved) do saved[k] = nil end; for k, v in pairs(ranks) do saved[k] = v end; p.own[fam] = true end
    saved[key] = r
    ns:ShowHub("pets")
  end
  local function advise() p.own[fam], p.ranks[fam] = nil, nil end
  local fams, lv = {}, { { false, mine and ns.FrEn("celui de ", "same as ") .. mine.name or ns.FrEn("le tien", "yours") } }
  for _, x in ipairs(ns.PET_FAMILIES) do fams[#fams + 1] = { x[1], T.word(x[1]) } end
  for i = 10, 60, 5 do lv[#lv + 1] = { i, tostring(i) } end
  ns._ToolChoice(1, "Famille", fams, fam, function(v) p.fam = v; resetScroll(); ns:ShowHub("pets") end)
  ns._ToolChoice(2, "Pour", { { "dmg", ns.FrEn("Dégâts en groupe", "Group damage") }, { "solo", ns.FrEn("Seul, tenir l'ennemi", "Solo, hold the enemy") }, { "pvp", ns.FrEn("PvP", "PvP") } }, goal,
    function(v) p.goal = v; advise(); ns:ShowHub("pets") end).tip = "Refait le plan pour cet objectif"
  ns._ToolChoice(3, "Niveau", lv, p.level or false, function(v) p.level = v or nil; ns:ShowHub("pets") end)
  if own then
    toolButton(4, "Plan conseillé", 120, function() advise(); ns:ShowHub("pets") end, nil, "ghost").tip = "Oublie tes changements et remet le meilleur choix"
  end
  -- Ce que ton familier a déjà, ce que tu peux lui enseigner, ce que tu dois encore apprendre
  local book = mine and ns.PetBook and ns.PetBook() or nil
  local spent, chosen, missing = 0, 0, 0
  local inPlan, others, steps = {}, {}, {}
  for gi, keys in ipairs({ f[5], f[6] }) do
    for key in keys:gmatch("[^,]+") do
      local a = ability(key)
      if a then
        local top = 0
        for i, r in ipairs(a.r) do if r[1] <= level then top = i end end
        local r = math.min(ranks[key] or 0, top)
        local name, icon = abilityName(a), "Interface\\Icons\\" .. a[2]
        local say, col, go, tip
        if r > 0 then
          spent, chosen = spent + a.r[r][2], chosen + 1
          local sub
          if book and (book[name] or 0) >= r then say, col = ns.FrEn("il l'a déjà", "already has it"), GREEN
          elseif r <= ns:PetBestRank(a) then
            say, col = book and ns.FrEn("à lui enseigner", "teach it") or ns.FrEn("tu la connais", "you know it"), book and GOLD or GREEN
            if book then sub = ns.FrEn("tu connais ce rang : ouvre Dressage des bêtes", "you know this rank: open Beast Training") end
          else
            missing = missing + 1
            say, col = ns.Tr("à apprendre"), GOLD
            if gi == 2 then
              sub, tip = ns.FrEn("chez un maître des familiers", "at a pet trainer"), "Clic : les maîtres des familiers"
              go = function() openView("trainer") end
            else
              local b = teacher(key, r)
              sub = b and string.format(ns.FrEn("apprivoise %s", "tame %s"), nameOf(b)) or ns.FrEn("aucune bête de ton niveau ne l'enseigne", "no beast at your level teaches it")
              if b then tip = "Clic : sa fiche et son lieu"; go = function() S.view, S.kind, S.fam, S.pick = "beast", nil, b.fam, b.id; hub.query = nil; resetScroll(); ns:ShowHub("pets") end end
            end
          end
          if sub then steps[#steps + 1] = { icon = icon, title = string.format(ns.FrEn("%s, rang %d", "%s, rank %d"), name, r), sub = sub, right = say, color = col, tip = tip, go = go } end
        end
        if q == "" or ns.Fold(name):find(q, 1, true) then
          local def, nxt = a.r[r > 0 and r or math.max(1, top)], a.r[top + 1]
          local cost = a.r[r] and a.r[r][2]
          local t = r > 0 and inPlan or others
          t[#t + 1] = { key = "plan:" .. key, title = name, icon = icon, quality = r > 0 and 2 or 1, noWish = true, _c = cost or -1, _n = #t,
            sub = T.txt(def and def[3] ~= "|" and def[3] or a[5]):match("^(.-%.)%s") or T.txt(def and def[3] ~= "|" and def[3] or a[5]), --[[ première phrase ; le texte entier est dans l'infobulle du sort ]] spellID = def and def[4] > 0 and def[4] or nil,
            right = r > 0 and string.format(ns.FrEn("rang %d / %d", "rank %d / %d"), r, #a.r) or top == 0 and nxt and string.format(ns.FrEn("niveau %d", "level %d"), nxt[1]) or string.format(ns.FrEn("jusqu'au rang %d", "up to rank %d"), top), rightColor = r > 0 and col or GREY,
            right2 = r > 0 and ((cost == 0 and ns.FrEn("gratuit", "free") or ns.N(cost, ns.FrEn("point", "point"), ns.FrEn("points", "points"))) .. " · " .. say) or nil,
            onClick = top > 0 and function() change(key, r < top and r + 1 or nil) end or nil,
            onRightClick = top > 0 and function() change(key, r > 1 and r - 1 or (r == 0 and top or nil)) end or nil }
        end
      end
    end
  end
  for _, g in ipairs({ { own and ns.FrEn("Ton plan", "Your plan") or ns.FrEn("Plan conseillé", "Suggested plan"), inPlan }, { ns.FrEn("À ajouter si tu veux", "Add if you like"), others } }) do
    if #g[2] > 0 then
      list[#list + 1] = { header = g[1], count = #g[2] }
      for _, d in ipairs(g[2]) do list[#list + 1] = d end
    end
  end
  ns._PetPlanSum = { total = total, spent = spent, own = own, steps = steps } -- (tests)
  hub.pageSub:SetText("Clic : un rang de plus. Clic droit : un rang de moins. Tes changements sont gardés pour chaque famille.")
  local left = total - spent
  ns._Hero({ icon = "Interface\\Icons\\" .. f[2], over = mine and mine.name .. " · " .. T.word(fam) or T.word(fam) .. " · " .. ns.FrEn("niveau ", "level ") .. level, title = spent .. " / " .. total .. ns.FrEn(" points", " points"), pct = total > 0 and math.min(100, spent / total * 100) or nil,
    line = left < 0 and ns.FrEn(-left .. " de trop : retire une technique", -left .. " too many: remove an ability") or not real and ns.FrEn("Points d'un familier fidèle (loyauté 6)", "Points of a loyal pet (loyalty 6)") or left > 0 and ns.FrEn("il t'en reste " .. left .. " à placer", left .. " left to spend") or ns.FrEn("tout est placé", "all spent"),
    stats = { { math.abs(left), left < 0 and "points en trop" or "points qui restent", left < 0 and { 1, 0.45, 0.35 } or nil }, spentNow and { spentNow, ns.FrEn("déjà dépensés en vrai", "already spent for real") } or { chosen, ns.FrEn("techniques", "abilities") },
      { missing, ns.FrEn("rangs à apprendre", "ranks to learn"), missing > 0 and GOLD or nil, ns.FrEn("rang à apprendre", "rank to learn") } },
    head = ns.FrEn("Pour y arriver", "How to get there"), rows = steps, none = ns.FrEn("Tu connais déjà tous les rangs de ce plan.", "You already know every rank in this plan.") })
  showRows(list, "Rien à montrer.")
end
end)
