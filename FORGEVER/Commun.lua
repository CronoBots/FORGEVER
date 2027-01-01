-- FORGEVER — Trois règles communes à toute l'addon : les objets à ne jamais vendre, les messages de butin du jeu, et
-- « aller quelque part » sur la carte.
local _, ns = ...

---------------------------------------------------------------------------
-- Objets à garder
---------------------------------------------------------------------------
-- Objet à ne pas vendre : « garder » (marqué par le joueur), « quest » (une quête de ton journal le demande), « ensemble » (pièce d'un de tes ensembles
-- d'équipement), sinon false
function ns.KeptItem(id)
  id = tonumber(id)
  if not id then return false end
  if ns.ConfortIsKept and ns.ConfortIsKept(id) then return "garder" end
  if ns.InGearSet and ns:InGearSet(id) then return "ensemble" end
  local quests, Q = (ns.QUEST_ITEMS or {})[id], C_QuestLog
  if quests and Q and Q.IsOnQuest then
    for q in quests:gmatch("%d+") do
      local ok, on = pcall(Q.IsOnQuest, tonumber(q))
      if ok and on and not (issecretvalue and issecretvalue(on)) then return "quest" end
    end
  end
  return false
end

---------------------------------------------------------------------------
-- Objets reçus, d'après le message du jeu (butin à l'écran, compteur de farm)
---------------------------------------------------------------------------
-- Début des messages du jeu pour tes propres objets (formats du client, sinon français et anglais).
-- Les objets des autres joueurs (« X reçoit le butin : … ») et les jets de dés ne commencent pas ainsi.
-- « loot » : monstre, coffre, minerai, plante, peau ; « item » : achat, courrier, récompense de quête ; « craft » : créé.
local FORMATS = {
  { "LOOT_ITEM_SELF", "loot" }, { "LOOT_ITEM_SELF_MULTIPLE", "loot" }, { "LOOT_ITEM_PUSHED_SELF", "item" },
  { "LOOT_ITEM_PUSHED_SELF_MULTIPLE", "item" }, { "LOOT_ITEM_CREATED_SELF", "craft" }, { "LOOT_ITEM_CREATED_SELF_MULTIPLE", "craft" },
}
local FALLBACK = {
  { "Vous recevez le butin : %s.", "loot" }, { "Vous recevez l'objet : %s.", "item" }, { "Vous créez : %s.", "craft" },
  { "You receive loot: %s.", "loot" }, { "You receive item: %s.", "item" }, { "You create: %s.", "craft" },
}
local prefixes
local function selfPrefixes()
  if prefixes then return prefixes end
  prefixes = {}
  local seen = {}
  local function add(fmt, kind)
    local pre = ns.isStr(fmt) and fmt:match("^(.-)%%s")
    if pre and #pre >= 4 and not seen[pre] then seen[pre] = true; prefixes[#prefixes + 1] = { pre, kind } end
  end
  for _, k in ipairs(FORMATS) do add(rawget(_G, k[1]), k[2]) end
  for _, f in ipairs(FALLBACK) do add(f[1], f[2]) end
  return prefixes
end
-- id, lien, nombre, couleur, sorte ; nil si le message ne parle pas d'un objet à toi
function ns.LootMessage(msg)
  if not ns.isStr(msg) then return nil end -- valeur secrète (combat) : ignorée
  local kind
  for _, pre in ipairs(selfPrefixes()) do
    if msg:sub(1, #pre[1]) == pre[1] then kind = pre[2]; break end
  end
  if not kind then return nil end
  local id = tonumber(msg:match("|Hitem:(%d+)"))
  if not id then return nil end
  local s, e = msg:find("|Hitem:.-|h.-|h")
  local link = msg:sub(s, e)
  local color = msg:sub(1, s - 1):match("(|c%x%x%x%x%x%x%x%x)$")
  local tail = msg:sub(e + 1)
  local count = tonumber(tail:match("x(%d+)")) or 1
  return id, (color or "") .. link .. (color and "|r" or ""), count, color, kind
end

---------------------------------------------------------------------------
-- Cibler un PNJ d'un clic, et lui mettre le signe choisi (Réglages › Donjons, « targetMark » : crâne au départ) : un seul
-- bouton sécurisé du jeu (cibler et marquer sont des actions protégées), posé hors combat sur ce que la souris survole,
-- sans y être accroché. Tout se fait dans la macro du bouton, sur le clic du joueur : l'addon n'appelle pas lui-même la
-- fonction qui pose un signe. En combat, rien : le jeu l'interdit, le clic garde son effet ordinaire.
-- mod = "alt" : seulement Alt + clic, le clic simple reste celui dessous.
-- noMark : cibler sans poser de signe (une bête à apprivoiser ou qui enseigne une technique).
---------------------------------------------------------------------------
-- Signes du jeu : 1 étoile … 8 crâne ; 0 : aucun
local MARK_TEX = "Interface\\TargetingFrame\\UI-RaidTargetingIcon_"
ns.MARK_NAMES = { [0] = "Aucun", "Étoile", "Cercle", "Losange", "Triangle", "Lune", "Carré", "Croix", "Crâne" }
function ns.TargetMark()
  local m = tonumber(ns.db and ns:Confort("targetMark"))
  return (m and m >= 0 and m <= 8) and math.floor(m) or 8
end
function ns.MarkIcon(m, size)
  m = tonumber(m) or 0
  return m > 0 and string.format("|T%s%d:%d|t", MARK_TEX, m, size or 14) or ""
end
-- La commande du jeu qui pose un signe (« /targetmarker » ; « /tm » est souvent pris par un autre addon)
local markCmd
local function markCommand()
  if markCmd then return markCmd end
  for i = 1, 9 do
    local c = rawget(_G, "SLASH_TARGET_MARKER" .. i)
    if ns.isStr(c) and c ~= "" and c:lower() ~= "/tm" then markCmd = c; return c end
  end
  markCmd = "/targetmarker"
  return markCmd
end
ns.MarkCommand = markCommand
-- Macro du bouton : la cible d'abord vidée (PNJ trop loin : rien n'est ciblé, le signe ne tombe pas sur un autre), puis
-- « ~ » : pas de signe sur un PNJ qui en a déjà un
function ns.TargetMacro(name, mark)
  mark = mark or ns.TargetMark()
  -- (jamais un mort, comme la macro du crâne : /targetexact prend aussi le cadavre d'un monstre du même nom ;
  -- la cible morte est lâchée avant le signe, qui ne tombe alors sur rien, 24/12/2026)
  if mark <= 0 then return "/targetexact " .. name .. "\n/cleartarget [dead]" end
  return "/cleartarget\n/targetexact " .. name .. "\n/cleartarget [dead]\n" .. markCommand() .. " ~" .. mark
end
local targetBtn
local function targetButton()
  if targetBtn then return targetBtn end
  local b = CreateFrame("Button", "FORGEVERTargetButton", UIParent, "SecureActionButtonTemplate")
  b:SetFrameStrata("TOOLTIP"); b:RegisterForClicks("AnyUp"); b:Hide()
  b:SetAttribute("useOnKeyDown", false)
  b.owner, b.mod, b.who = false, false, false
  local function hide(self) if not InCombatLockdown() then self:Hide(); self.owner = false end end
  b:SetScript("OnEnter", function(self)
    local o, f = self.owner, self.owner and self.owner:GetScript("OnEnter")
    if f then f(o) end
  end)
  b:SetScript("OnLeave", function(self)
    local o, f = self.owner, self.owner and self.owner:GetScript("OnLeave")
    if f then f(o) end
    hide(self)
  end)
  b:SetScript("PostClick", function(self, button)
    local o = self.owner
    if self.mod and not (IsAltKeyDown and IsAltKeyDown()) then
      -- Clic gauche sans Alt : celui du cadre dessous (les autres boutons de la souris n'y faisaient rien)
      local f = button == "LeftButton" and o and o:GetScript("OnClick")
      if f then f(o, button) end
      return
    end
  end)
  local ev = CreateFrame("Frame")
  ev:RegisterEvent("PLAYER_REGEN_ENABLED"); ev:RegisterEvent("PLAYER_REGEN_DISABLED")
  ev:SetScript("OnEvent", function(_, event)
    -- (le combat commence : dernier instant où le jeu permet de le cacher, sinon il garderait les clics jusqu'à la fin)
    if event == "PLAYER_REGEN_DISABLED" then b:Hide(); b.owner = false return end
    if b:IsShown() and not b:IsMouseOver() then hide(b) end
  end)
  targetBtn = b
  return b
end
function ns.TargetOver(owner, name, mod, noMark)
  if InCombatLockdown() or not (owner and ns.isStr(name) and name ~= "") then return false end
  local l, bt, w, h = owner:GetLeft(), owner:GetBottom(), owner:GetWidth(), owner:GetHeight()
  if not (ns.isNum(l) and ns.isNum(bt) and ns.isNum(w) and ns.isNum(h)) then return false end
  local b = targetButton()
  local macro = ns.TargetMacro(name, noMark and 0 or nil)
  b:SetAttribute("type1", (not mod) and "macro" or nil); b:SetAttribute("macrotext1", (not mod) and macro or nil)
  b:SetAttribute("alt-type1", mod == "alt" and "macro" or nil); b:SetAttribute("alt-macrotext1", mod == "alt" and macro or nil)
  b.owner, b.mod, b.who, b.noMark = owner, mod or false, name, noMark and true or false
  -- Même place et même taille que le cadre survolé, mais posé sur l'écran lui-même
  local s = (owner:GetEffectiveScale() or 1) / (UIParent:GetEffectiveScale() or 1)
  b:ClearAllPoints()
  b:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", l * s, bt * s)
  b:SetSize(w * s, h * s)
  b:Show()
  return true
end
ns._TargetButton = function() return targetBtn end -- (tests)

---------------------------------------------------------------------------
-- Aller quelque part : repère du jeu, et la carte si on la demande
---------------------------------------------------------------------------
-- map : numéro de la carte ; x, y : de 0 à 100. Renvoie true si un repère a été posé.
-- Maj enfoncé : un arrêt de plus au trajet, au lieu de remplacer la destination (FlecheArrets.lua) ; raw : jamais.
function ns.GoTo(map, x, y, label, open, raw)
  map, x, y = tonumber(map), tonumber(x), tonumber(y)
  if not (map and x and y) then return false end
  if not raw and ns.Stops and ns.Stops.catch(map, x, y, label) then return true end
  ns.GoLabel = { map = map, x = x, y = y, label = ns.isStr(label) and label ~= "" and label or ns.FrEn("Ton repère", "Your pin") } -- (nom sous la flèche)
  pcall(function() ns.ConfortChar().pin = ns.GoLabel end)
  local done = false
  if C_Map and C_Map.SetUserWaypoint and UiMapPoint then
    done = pcall(function()
      C_Map.SetUserWaypoint(UiMapPoint.CreateFromCoordinates(map, x / 100, y / 100))
      if C_SuperTrack and C_SuperTrack.SetSuperTrackedUserWaypoint then C_SuperTrack.SetSuperTrackedUserWaypoint(true) end
    end)
  end
  if open then
    if ns.Restricted() then ns.Notice("En combat, l'addon ne peut pas changer la carte.")
    elseif C_Map and C_Map.OpenWorldMap then pcall(C_Map.OpenWorldMap, map) end
  end
  return done
end
-- Un repère posé par l'addon s'en va quand il a servi (01/01/2027, « les repères ne disparaissent pas quand terminé ? ») :
-- tu y es, l'objectif est fini, ou tu suis autre chose. Un repère posé à la main sur la carte du jeu n'est jamais touché, ni
-- un trajet à plusieurs arrêts.
local function ourPin()
  local g = ns.GoLabel
  if not g or not (C_Map and C_Map.GetUserWaypoint) or ns.Stops and ns.Stops.count() >= 2 then return nil end
  local ok, p = pcall(C_Map.GetUserWaypoint)
  local at = ok and type(p) == "table" and p.position
  if type(at) ~= "table" or not (ns.isNum(p.uiMapID) and ns.isNum(at.x) and ns.isNum(at.y)) then return nil end
  return p.uiMapID == g.map and math.abs(at.x * 100 - g.x) < 0.3 and math.abs(at.y * 100 - g.y) < 0.3 and g or nil
end
function ns.DropPin(g)
  local mine = ourPin()
  if not mine or g and g ~= mine then return false end
  ns.GoLabel = nil
  pcall(function() ns.ConfortChar().pin = nil end)
  return (pcall(C_Map.ClearUserWaypoint))
end
-- Arrivé (la flèche le dit d'abord quelques secondes). Un objectif suivi, lui, garde son repère tant que l'étape n'est pas faite.
function ns.PinReached()
  local g = ourPin()
  if g and not g.goal and not g.quest then C_Timer.After(6, function() ns.DropPin(g) end) end
end
local function pinCheck()
  local g = ourPin()
  if not g then return end
  -- (les monstres d'une quête : l'objectif fini, ou la quête rendue)
  if g.quest then
    local Q, over = C_QuestLog, false
    pcall(function()
      local l = Q.GetQuestObjectives(g.quest)
      local o = type(l) == "table" and l[g.n]
      over = Q.IsComplete(g.quest) == true or type(o) == "table" and o.finished == true or Q.IsOnQuest ~= nil and Q.IsOnQuest(g.quest) == false
    end)
    if over then ns.DropPin(g) return end
  end
  -- (tu suis autre chose : une quête, un corps… ; un lieu choisi par toi sur la carte reste, lui)
  local S = C_SuperTrack
  if g.hand or not (S and S.IsSuperTrackingUserWaypoint and S.IsSuperTrackingAnything) then return end
  local ok, other = pcall(function() return S.IsSuperTrackingAnything() == true and S.IsSuperTrackingUserWaypoint() == false and not (S.IsSuperTrackingCorpse and S.IsSuperTrackingCorpse()) end)
  if ok and other then ns.DropPin(g) end
end
ns._PinCheck = pinCheck -- (tests)
do
  local f, soon = CreateFrame("Frame"), false
  for _, e in ipairs({ "SUPER_TRACKING_CHANGED", "QUEST_LOG_UPDATE", "PLAYER_ENTERING_WORLD" }) do pcall(f.RegisterEvent, f, e) end
  f:SetScript("OnEvent", function(_, event)
    -- (après un /reload, le jeu garde son repère : on se souvient que c'était le nôtre)
    if event == "PLAYER_ENTERING_WORLD" and not ns.GoLabel then
      local ok, c = pcall(ns.ConfortChar)
      if ok and type(c) == "table" and type(c.pin) == "table" and ns.isNum(c.pin.map) and ns.isNum(c.pin.x) and ns.isNum(c.pin.y) then
        ns.GoLabel = c.pin; c.pin.goal = nil
        if not ourPin() then ns.GoLabel = nil end
      end
    end
    if soon or not ns.GoLabel then return end
    soon = true
    C_Timer.After(0.5, function() soon = false; pinCheck() end)
  end)
end
-- Source d'un objet pour une ligne étroite : la chance de butin ou l'état de réputation d'abord (c'était la fin, coupée),
-- « Donjon : » et « Raid : » retirés (25/12/2026) ; le texte habituel reste dans la fiche
function ns.SourceLine(d)
  local s, t = ns:SourceText(d) or "", ns.ParseSource(d.src)
  if t ~= "d" and t ~= "v" then return s end
  local head, tail = s:match("^(.-%b()) · (.+)$")
  if not head then head, tail = s:match("^(.-) · (.+)$") end
  if not head then return s end
  return tail .. " · " .. head:gsub("^Donjon : ", ""):gsub("^Raid : ", "")
end
---------------------------------------------------------------------------
-- Points lumineux sur la carte du monde (bêtes des Familiers, rares et coffres)
---------------------------------------------------------------------------
-- draw(put, carte) pose les points : put(donnée, x, y, couleur, taille) ; tip(donnée) remplit l'infobulle ; on() : quelque
-- chose à montrer. Rend { Draw, Hook, Shown }. La carte garde ses clics : un point ne prend que le survol.
-- Parmi les endroits { x, y } d'un même monstre, celui du milieu (le plus près de leur centre) : c'est lui qui porte le
-- portrait, les autres restent de petits points (28/12/2026, « sans avoir plein de fois la même icône »)
function ns.MapMiddle(pts)
  local n, cx, cy = #pts, 0, 0
  if n == 0 then return nil end
  for _, p in ipairs(pts) do cx, cy = cx + p[1], cy + p[2] end
  cx, cy = cx / n, cy / n
  local best, d0
  for i, p in ipairs(pts) do
    local d = (p[1] - cx) ^ 2 + (p[2] - cy) ^ 2
    if not d0 or d < d0 then best, d0 = i, d end
  end
  return best
end
-- Un point : halo, cœur, et de quoi porter une image (carte du monde et minicarte)
local function newDot(parent)
  local d = CreateFrame("Frame", nil, parent)
  d.halo = d:CreateTexture(nil, "ARTWORK"); d.halo:SetTexture("Interface\\AddOns\\FORGEVER\\Media\\circle"); d.halo:SetAllPoints()
  d.core = d:CreateTexture(nil, "OVERLAY"); d.core:SetTexture("Interface\\AddOns\\FORGEVER\\Media\\circle"); d.core:SetPoint("CENTER")
  -- Point à image (28/12/2026, « avoir l'image des rares et des icônes de trésors ») : un anneau de la couleur du point,
  -- un fond sombre, et dedans le portrait (pic : jamais recadré, le jeu lui met son masque rond) ou l'icône (icon)
  d.ring = d:CreateTexture(nil, "ARTWORK", nil, 1); d.ring:SetTexture("Interface\\AddOns\\FORGEVER\\Media\\circle"); d.ring:SetAllPoints()
  d.back = d:CreateTexture(nil, "ARTWORK", nil, 2); d.back:SetTexture("Interface\\AddOns\\FORGEVER\\Media\\circle"); d.back:SetPoint("CENTER")
  d.back:SetVertexColor(0.04, 0.05, 0.09, 1)
  d.pic = d:CreateTexture(nil, "OVERLAY", nil, 1); d.pic:SetPoint("CENTER")
  d.icon = d:CreateTexture(nil, "OVERLAY", nil, 2); d.icon:SetPoint("CENTER")
  d.kind, d.boost, d.group, d.artKey = false, 1, false, false
  pcall(d.halo.SetBlendMode, d.halo, "ADD")
  -- Le halo respire doucement
  if d.halo.CreateAnimationGroup then
    local g = d.halo:CreateAnimationGroup()
    local a = g and g.CreateAnimation and g:CreateAnimation("Alpha")
    if a then a:SetFromAlpha(0.65); a:SetToAlpha(0.15); a:SetDuration(1.1); g:SetLooping("BOUNCE"); g:Play() end
  end
  d:EnableMouse(true)
  -- (en combat aussi : ce point n'est pas protégé ; sans ça il garderait les clics de la carte jusqu'au /reload)
  if d.SetMouseClickEnabled then pcall(d.SetMouseClickEnabled, d, false) end
  return d
end
-- L'image d'un point. art : { disp = apparence d'un monstre, atlas = dessin du jeu, icon = icône, grey = terni }.
-- Le portrait d'abord, sinon le dessin du jeu, sinon l'icône ; rien de tout ça : le point rond d'avant.
-- (refait seulement quand l'image change : la carte d'un seul tenant redessine à chaque glissement)
local function picture(d, art)
  local key = art and (tostring(art.disp) .. "|" .. tostring(art.atlas) .. "|" .. tostring(art.icon)) or ""
  if d.artKey ~= key then
    d.artKey, d.kind = key, false
    d.pic:Hide(); d.icon:Hide()
    if art then
      if ns.isNum(art.disp) and art.disp > 0 and SetPortraitTextureFromCreatureDisplayID and pcall(SetPortraitTextureFromCreatureDisplayID, d.pic, art.disp) then
        d.kind = "portrait"; d.pic:Show()
      elseif art.atlas and ns.GameArt and ns.GameArt(d.icon, art.atlas) then
        d.kind = "drawing"
      elseif art.icon then
        d.icon:SetTexture(art.icon); d.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92); d.icon:Show()
        d.kind = "icon"
      end
    end
  end
  local framed = d.kind == "portrait" or d.kind == "icon"
  d.ring:SetShown(framed); d.back:SetShown(framed); d.core:SetShown(not d.kind)
  local grey = art and art.grey and true or false
  if d.pic.SetDesaturated then pcall(d.pic.SetDesaturated, d.pic, grey); pcall(d.icon.SetDesaturated, d.icon, grey) end
end
-- Taille d'un point, en unités de son calque
local function sizeDot(d, s)
  d:SetSize(s, s); d.core:SetSize(s * 0.42, s * 0.42)
  d.back:SetSize(s * 0.86, s * 0.86); d.pic:SetSize(s * 0.86, s * 0.86)
  local k = d.kind == "drawing" and 1 or 0.56
  d.icon:SetSize(s * k, s * k)
end
-- Deux points vont-ils ensemble ? group : un numéro, ou une liste (un endroit que plusieurs monstres se partagent)
local function sameGroup(a, b)
  if not a or not b then return false end
  if type(a) ~= "table" then a = { a } end
  if type(b) ~= "table" then b = { b } end
  for _, x in ipairs(a) do for _, y in ipairs(b) do if x == y then return true end end end
  return false
end
local function paintDot(d, data, col, size, art)
  d.data = data
  d.size, d.boost = size, 1
  d.group = type(data) == "table" and data.group or art and art.group or false
  picture(d, art)
  d.halo:SetVertexColor(col[1], col[2], col[3], 0.6); d.core:SetVertexColor(col[1], col[2], col[3], 1)
  d.ring:SetVertexColor(col[1], col[2], col[3], 1)
end
-- hover(donnée, vrai/faux) : en plus, au survol d'un point (la ronde d'un rare, par exemple)
local mapDotsMade = 0
function ns.MapDots(draw, tip, on, hover)
  local o, layer, dots = {}, nil, {}
  mapDotsMade = mapDotsMade + 1
  local me = mapDotsMade
  -- Ce que la carte répond vraiment à chaque dessin, gardé dans la sauvegarde pour vérifier (30/12/2026, capture « plus
  -- rien sur la carte ? » sans erreur notée) : lu par moi, jamais montré
  local function probe(t)
    if not ns.db then return end
    ns.db.mapProbe = type(ns.db.mapProbe) == "table" and ns.db.mapProbe or {}
    t.t = time and time() or 0
    ns.db.mapProbe[me] = t
  end
  local resize, scale
  -- Survol d'un point : tous ceux du même groupe (data.group ou art.group : les endroits d'un même monstre) grossissent
  -- avec lui
  local function light(group, yes)
    if not group then return end
    local z = scale()
    for _, d in ipairs(dots) do
      if d:IsShown() and sameGroup(d.group, group) then
        d.boost = yes and (d.kind and 1.25 or 2.2) or 1
        resize(d, z)
      end
    end
  end
  local function canvas() return WorldMapFrame and WorldMapFrame.ScrollContainer and WorldMapFrame.ScrollContainer.Child end
  local function dot(i)
    local d = dots[i]
    if d then return d end
    d = newDot(layer)
    d:SetScript("OnEnter", function(self)
      if not self.data then return end
      light(self.group, true)
      if hover then pcall(hover, self.data, true) end
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
      tip(self.data)
      GameTooltip:Show()
    end)
    d:SetScript("OnLeave", function(self) light(self.group, false); if hover and self.data then pcall(hover, self.data, false) end; GameTooltip:Hide() end)
    dots[i] = d
    return d
  end
  function scale()
    local z = WorldMapFrame.GetCanvasScale and WorldMapFrame:GetCanvasScale()
    return ns.isNum(z) and z > 0 and z or 1
  end
  function resize(d, z) sizeDot(d, d.size * d.boost / z) end
  local drawn = false -- (les points de la carte affichée sont posés)
  local mark -- (carte d'un seul tenant : retient la zone au centre de sa vue — CarteOpenMap.lua)
  function o:Draw()
    drawn = false
    for _, d in ipairs(dots) do d:Hide() end
    local c = canvas()
    if not (layer and c and WorldMapFrame:IsShown() and on()) then
      probe({ why = not layer and "layer" or not c and "canvas" or not WorldMapFrame:IsShown() and "closed" or "off" })
      return
    end
    local map = WorldMapFrame.GetMapID and WorldMapFrame:GetMapID()
    local w, h = c:GetWidth(), c:GetHeight()
    local z = WorldMapFrame.GetCanvasScale and WorldMapFrame:GetCanvasScale()
    if not (ns.isNum(map) and ns.isNum(w) and ns.isNum(h) and w > 0) then return end
    z = ns.isNum(z) and z > 0 and z or 1
    layer:SetFrameLevel((ns.MapPinLevel and ns.MapPinLevel() or 2017) + 2)
    local n = 0
    local function put(data, x, y, col, size, art)
      n = n + 1
      local d = dot(n)
      paintDot(d, data, col, size, art)
      resize(d, z)
      d:ClearAllPoints(); d:SetPoint("CENTER", layer, "TOPLEFT", x / 100 * w, -y / 100 * h)
      d:Show()
    end
    -- (un dessin qui échoue ne laisse plus la carte vide sans trace : l'erreur est notée, le reste continue)
    local okD, errD = pcall(draw, put, map)
    if not okD and ns.LogError then pcall(ns.LogError, ns, errD, "") end
    local own = n
    -- Carte d'un seul tenant à l'écran (27/12/2026, « rares, poissons, coffres n'apparaissent pas ») : la carte du jeu
    -- dessous n'est plus la zone. Les points de la zone au centre de sa vue et de celle où tu es, posés à leur place
    -- sur sa carte (comme les repères : ConfortLieux.lua).
    local bridge = ns.MapBridge
    if mark then mark() end
    local zones, lost, errZ = {}, 0, nil
    for _, m in ipairs(bridge and bridge.zones(map) or {}) do
      zones[#zones + 1] = m
      local okZ, e = pcall(draw, function(data, x, y, col, size, art)
        local px, py = bridge.place(m, x / 100, y / 100, map)
        if px and py then put(data, px * 100, py * 100, col, size, art) else lost = lost + 1 end
      end, m)
      if not okZ then errZ = e; if ns.LogError then pcall(ns.LogError, ns, e, "") end end
    end
    drawn = true
    probe({ map = map, n = n, own = own, zones = zones, lost = lost, z = z, w = w, bridge = bridge and bridge.on and bridge.on() and true or false,
      err = (not okD and tostring(errD)) or (errZ and tostring(errZ)) or nil })
  end
  -- Zoom (appelé à chaque image pendant l'animation) : les points déjà posés changent seulement de taille ; leur place suit
  -- la carte (25/12/2026 : tout était refait à chaque image)
  function o:Rescale()
    if not drawn then return o:Draw() end
    local z = WorldMapFrame.GetCanvasScale and WorldMapFrame:GetCanvasScale()
    z = ns.isNum(z) and z > 0 and z or 1
    for _, d in ipairs(dots) do
      if d:IsShown() then resize(d, z) end
    end
  end
  function o:Hook()
    if layer or not (WorldMapFrame and canvas()) then return end
    layer = CreateFrame("Frame", nil, canvas())
    layer:SetAllPoints(canvas())
    layer:SetFrameLevel((ns.MapPinLevel and ns.MapPinLevel() or 2017) + 2) -- (au-dessus des zones explorées, qui les cachaient)
    WorldMapFrame:HookScript("OnShow", function() o:Draw() end)
    hooksecurefunc(WorldMapFrame, "OnMapChanged", function() o:Draw() end)
    if WorldMapFrame.OnCanvasScaleChanged then hooksecurefunc(WorldMapFrame, "OnCanvasScaleChanged", function() o:Rescale() end) end
    if ns.MapBridge then mark = ns.MapBridge.watch(function() o:Draw() end, on) end
  end
  function o:Shown() local n = {}; for _, d in ipairs(dots) do if d:IsShown() then n[#n + 1] = d end end return n end
  return o
end

---------------------------------------------------------------------------
-- Les mêmes points sur la minicarte (28/12/2026, « j'aimerais aussi que ces points apparaissent sur la minicarte (option) »)
---------------------------------------------------------------------------
-- draw(put, carte), tip(donnée), on() : comme ns.MapDots. Rend { Refresh, Shown, Tick }. Rien ne tourne tant que on() est faux.
-- Les points de ta zone sont lus une fois (Refresh, et à chaque changement de zone) ; ensuite seule leur place suit tes pas.
function ns.MiniDots(draw, tip, on)
  local o, frame, dots, area, last = {}, nil, {}, nil, {}
  local function ask(f, ...)
    if type(f) ~= "function" then return nil end
    local ok, a, b = pcall(f, ...)
    if ok then return a, b end
  end
  local function num(v) return ns.isNum(v) and v or nil end
  local function world(map, x, y)
    if not (C_Map and C_Map.GetWorldPosFromMapPos and CreateVector2D) then return nil end
    local ok, _, p = pcall(function() return C_Map.GetWorldPosFromMapPos(map, CreateVector2D(x, y)) end)
    if not (ok and type(p) == "table") then return nil end
    local n, w
    if p.GetXY then n, w = p:GetXY() else n, w = p.x, p.y end
    if num(n) and num(w) then return n, w end
  end
  local function light(group, yes)
    if not group then return end
    for _, d in ipairs(dots) do
      if d:IsShown() and sameGroup(d.group, group) then d.boost = yes and (d.kind and 1.25 or 2) or 1; sizeDot(d, d.size * d.boost) end
    end
  end
  local function dot(i)
    local d = dots[i]
    if d then return d end
    d = newDot(frame)
    d:EnableMouse(true)
    if d.SetMouseClickEnabled then pcall(d.SetMouseClickEnabled, d, false) end -- (la minicarte garde ses clics)
    d:SetScript("OnEnter", function(self)
      if not self.data then return end
      light(self.group, true)
      GameTooltip:SetOwner(self, "ANCHOR_LEFT")
      tip(self.data)
      GameTooltip:Show()
    end)
    d:SetScript("OnLeave", function(self) light(self.group, false); GameTooltip:Hide() end)
    dots[i] = d
    return d
  end
  -- Les points de ta zone, en mètres (nord, ouest) ; rien en donjon ni hors d'une zone connue
  local function read()
    area, last = nil, {}
    if not on() then return end
    local inside = ask(IsInInstance)
    if inside and not (issecretvalue and issecretvalue(inside)) then return end
    local map = num(ask(C_Map and C_Map.GetBestMapForUnit, "player"))
    if not map then return end
    local n0, w0 = world(map, 0, 0)
    local n1, w1 = world(map, 1, 1)
    if not (n0 and n1) then return end
    local list = {}
    draw(function(data, x, y, col, size, art)
      -- (plus petits que sur la carte : un portrait reste lisible, un petit point reste discret)
      list[#list + 1] = { data = data, col = col, art = art, size = math.max(5, math.min(18, size * 0.66)),
        n = n0 + y / 100 * (n1 - n0), w = w0 + x / 100 * (w1 - w0) }
    end, map)
    area = { map = map, list = list }
  end
  local function tick(force)
    -- (rien à poser dans cette zone, ou en instance : pas de position à lire vingt fois par seconde ; les points
    -- d'avant ont été rangés par le passage forcé du changement de zone)
    if not force and not (area and area.list[1]) then return end
    local k = 0
    local n, w = ask(UnitPosition, "player")
    local radius = num(ask(C_Minimap and C_Minimap.GetViewRadius))
    if area and frame and num(n) and num(w) and radius and radius > 0 then
      local turn = ns.ConfortGetCVar and ns.ConfortGetCVar("rotateMinimap") == "1" and num(ask(GetPlayerFacing)) or 0
      if not force and last.n == n and last.w == w and last.r == radius and last.t == turn then return end
      last.n, last.w, last.r, last.t = n, w, radius, turn
      local half = (num(Minimap:GetWidth()) or 140) / 2
      local cos, sin = math.cos(turn), math.sin(turn)
      local square = _G.GetMinimapShape and ask(_G.GetMinimapShape) == "SQUARE"
      local edge = radius * 0.93
      for _, p in ipairs(area.list) do
        local e, u = w - p.w, p.n - n -- (mètres vers l'est, vers le nord)
        if e < radius * 1.42 and e > -radius * 1.42 and u < radius * 1.42 and u > -radius * 1.42 then
          local x, y = e * cos + u * sin, u * cos - e * sin
          local inside = square and math.abs(x) < edge and math.abs(y) < edge or not square and e * e + u * u < edge * edge
          if inside then
            k = k + 1
            local d = dot(k)
            if d.data ~= p.data or d.size ~= p.size then paintDot(d, p.data, p.col, p.size, p.art); sizeDot(d, p.size) end
            d:ClearAllPoints(); d:SetPoint("CENTER", Minimap, "CENTER", x / radius * half, y / radius * half)
            d:Show()
          end
        end
      end
    end
    for i = k + 1, #dots do dots[i]:Hide() end
  end
  -- À rappeler quand le réglage ou les données changent (un rare tué, vu…)
  function o:Refresh()
    local want = on() and Minimap ~= nil
    if want and not frame then
      frame = CreateFrame("Frame", nil, Minimap)
      frame:SetAllPoints(Minimap)
      local wait, slow = 0, 0
      frame:SetScript("OnUpdate", function(_, e)
        wait, slow = wait + e, slow + e
        if slow > 1 then -- (changement de zone : relu une fois par seconde, pas plus)
          slow = 0
          local map = num(ask(C_Map and C_Map.GetBestMapForUnit, "player"))
          if map ~= (area and area.map or nil) then read(); pcall(tick, true) end
        end
        if wait > 0.05 then wait = 0; pcall(tick) end
      end)
    end
    if frame then frame:SetShown(want and true or false) end
    for _, d in ipairs(dots) do d.data = false end -- (tout est repeint : une couleur ou une image a pu changer)
    if want then read() else area = nil end
    pcall(tick, true)
  end
  function o:Tick() read(); tick(true) end -- (tests)
  function o:Step() tick() end -- (tests : un pas ordinaire, comme vingt fois par seconde en jeu)
  function o:Shown() local n = {}; for _, d in ipairs(dots) do if d:IsShown() then n[#n + 1] = d end end return n end
  return o
end

---------------------------------------------------------------------------
-- Petits outils partagés par FORGEVER et ses modules (une seule copie : 18/12/2026)
---------------------------------------------------------------------------
-- Nom d'une carte du jeu (C_Map) : nil s'il ne la connaît pas (MapNameOrNil), « carte n » sinon (UiMapName)
function ns.MapNameOrNil(map)
  if not (map and map > 0 and C_Map and C_Map.GetMapInfo) then return nil end
  local ok, i = pcall(C_Map.GetMapInfo, map)
  return ok and type(i) == "table" and ns.isStr(i.name) and i.name or nil
end
function ns.UiMapName(map) return ns.MapNameOrNil(map) or ("carte " .. tostring(map)) end
-- Nombre lisible (« 12 500 »), « — » s'il manque
function ns.NumOrDash(n) return ns.isNum(n) and ns.BigNum(n) or "—" end
-- Place : « 1er, 2e… » ; « 1st, 2nd, 3rd, 4th… 11th, 12th, 13th… 21st »
function ns.Ordinal(n)
  local en = (n % 100 >= 11 and n % 100 <= 13) and "th" or ({ "st", "nd", "rd" })[n % 10] or "th"
  return n .. ns.FrEn(n == 1 and "er" or "e", en)
end
-- Nom sans le royaume ; withClass : avec la classe entre parenthèses. x = { name, class (« HUNTER »…) }
function ns.ShortName(name) return (tostring(name or "?"):match("^[^%-]+")) end
function ns.ClassColoredName(x, withClass)
  local nm = ns.ShortName(x.name)
  local col = x.class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[x.class]
  local cls = withClass and x.class and LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[x.class]
  return ((col and col.colorStr) and ("|c" .. col.colorStr .. nm .. "|r") or nm) .. (cls and (" (" .. cls .. ")") or "")
end
-- Monnaie « points d'honneur » (pas les marques) d'après son nom, en français ou en anglais
function ns.IsHonorName(name)
  local low = tostring(name or ""):lower()
  return (low:find("honneur", 1, true) or low:find("honor", 1, true)) and not low:find("marque", 1, true) and not low:find("mark", 1, true) and true or false
end
-- Canal des messages d'addon du groupe : instance, raid ou groupe ; nil hors groupe
function ns.GroupChannel()
  if not (IsInGroup and IsInGroup()) then return nil end
  if LE_PARTY_CATEGORY_INSTANCE and IsInGroup(LE_PARTY_CATEGORY_INSTANCE) then return "INSTANCE_CHAT" end
  return IsInRaid and IsInRaid() and "RAID" or "PARTY"
end

---------------------------------------------------------------------------
-- Nom d'un objet que le jeu n'a pas (encore) donné : nom déjà vu en jeu, celui des fichiers du jeu (NomsObjetsData.lua),
-- puis le nom anglais de la base. Certains objets de Forever ne sont jamais donnés par le serveur : sans cela, la page
-- montrait « objet n° 279961 » (22/12/2026).
---------------------------------------------------------------------------
-- Nom français d'une pièce d'équipement de la base (NomsEquipementData.lua), pour l'attente du jeu (24/12/2026 : la
-- fenêtre montrait le nom anglais tant que le jeu n'avait pas chargé l'objet). Lu une fois, à la première demande.
do
  local fr, folded
  local function all()
    if not fr then
      fr = {}
      for id, name in tostring(ns.ITEMS_NAME_FR or ""):gmatch("(%d+)=([^\n]+)") do fr[tonumber(id)] = name end
    end
    return fr
  end
  function ns.ItemNameFr(id) return all()[tonumber(id) or 0] end
  -- (pour la recherche : en minuscules et sans accent, gardé par objet)
  function ns.ItemNameFrFolded(id)
    local n = all()[id]
    if not n then return nil end
    folded = folded or {}
    local f = folded[id]
    if not f then f = ns.Fold and ns.Fold(n) or n:lower(); folded[id] = f end
    return f
  end
end
do
  local found = {}
  function ns.KeptItemName(id)
    id = tonumber(id)
    if not id then return nil end
    local seen = ns.db and ns.db.itemNames and ns.db.itemNames[id]
    if ns.isStr(seen) then return seen end
    if found[id] == nil then
      local all = ns.OBJETS_NOMS or ""
      local _, at = all:find("\n" .. id .. "=", 1, true)
      if not at and all:sub(1, #tostring(id) + 1) == id .. "=" then at = #tostring(id) + 1 end
      local line = at and all:match("^[^\n]*", at + 1)
      found[id] = false
      if line then
        local fr, en = line:match("^(.-)|(.*)$")
        found[id] = { fr or line, en or line }
      end
    end
    local n = found[id]
    return n and ns.FrEn(n[1], n[2]) or (ns.LANG ~= "en" and ns.ItemNameFr(id)) or (ns.ITEMS_NAME and ns.ITEMS_NAME[id])
      or (ns.RARE_ITEM_NAMES and ns.RARE_ITEM_NAMES[id]) or nil
  end
end

---------------------------------------------------------------------------
-- Mouvements de l'addon (22/12/2026, « Fenêtre plus vivante ») : courts, un seul cadre qui ne tourne que pendant un
-- mouvement. Réglage « Fenêtres animées » coupé : tout se pose d'un coup.
---------------------------------------------------------------------------
do
  local M = { freshAt = -9 }
  ns.Motion = M
  local jobs, turn, driver = {}, {}, nil
  function M.On() return ns.ConfortOn ~= nil and ns.db ~= nil and ns:ConfortOn("hubMotion") and true or false end
  local function tick(_, elapsed)
    elapsed = tonumber(elapsed) or 0
    -- (relevé d'abord : la fin d'un mouvement peut en lancer un autre)
    wipe(turn)
    for key in pairs(jobs) do turn[#turn + 1] = key end
    for _, key in ipairs(turn) do
      local j = jobs[key]
      if j then
        j.t = j.t + elapsed
        local p = math.min(1, j.t / j.dur)
        local ok = pcall(j.step, 1 - (1 - p) ^ 3) -- (part vite, finit en douceur)
        if (p >= 1 or not ok) and jobs[key] == j then
          jobs[key] = nil
          if j.done then pcall(j.done) end
        end
      end
    end
    if next(jobs) == nil then driver:Hide() end
  end
  M._tick = tick -- (tests)
  -- key : ce qui bouge (un nouveau mouvement remplace l'ancien) ; step(p), p de 0 à 1 ; goal : but, pour le reconnaître
  function M.Run(key, dur, step, done, goal)
    if not M.On() then jobs[key] = nil; step(1); if done then done() end return end
    if not driver then driver = CreateFrame("Frame", nil, UIParent); driver:SetScript("OnUpdate", tick) end
    jobs[key] = { t = 0, dur = dur, step = step, done = done, goal = goal }
    step(0); driver:Show()
  end
  function M.Goal(key) local j = jobs[key]; return j and j.goal end
  -- Fondu d'un cadre vers sa pleine opacité
  function M.Fade(f, from, dur)
    if not M.On() then return end
    M.Run(f, dur or 0.15, function(p) f:SetAlpha(from + (1 - from) * p) end)
  end
  -- Page qui vient de s'ouvrir : ses barres se remplissent ; redessinée ensuite, elles gardent leur longueur
  function M.Fresh() M.freshAt = GetTime and GetTime() or 0 end
  function M.Width(t, w)
    local g = M.Goal(t)
    if g and math.abs(g - w) < 0.5 then return end
    if not M.On() or (GetTime and GetTime() or 0) - M.freshAt > 0.3 then jobs[t] = nil; t:SetWidth(w) return end
    M.Run(t, 0.45, function(p) t:SetWidth(math.max(2, w * p)) end, nil, w)
  end
  -- Fond d'une ligne survolée (rectangle de la grande fenêtre) : il apparaît et s'efface en douceur
  function M.Soft(o, shown, r, g, b)
    if shown then o.sr, o.sg, o.sb = r, g, b end
    local to = shown and 1 or 0
    if o.k == nil or not M.On() or (o.k == to and jobs[o] == nil) then
      jobs[o], o.k = nil, to
      if shown then o:SetColor(r, g, b) end
      o:SetShown(shown)
      return
    end
    if M.Goal(o) == to then return end
    local from = o.k
    if shown then o:SetShown(true) end
    M.Run(o, 0.12, function(p) o.k = from + (to - from) * p; o:SetColor(o.sr, o.sg, o.sb, o.k) end,
      function() o.k = to; if to == 0 then o:SetShown(false) end end, to)
  end
end

---------------------------------------------------------------------------
-- Infobulle au-dessus d'une fenêtre de l'addon : fond plein. Le fond des infobulles du jeu laisse voir ce qui est
-- dessous ; sur nos pages pleines de texte, les deux se mélangeaient (captures du 24/12/2026 : onglet BiS, sacs).
-- Seulement quand l'infobulle vient d'un de nos cadres (« WFO… ») ; ailleurs, et dès qu'elle se ferme, le fond du jeu.
do
  local saved = setmetatable({}, { __mode = "k" })
  -- (24/12/2026, « retire l'opacité dans cette fenêtre-là aussi » : la fenêtre du personnage et celle d'inspection,
  -- où nos notes, étoiles et chiffres sont posés ; et nos fenêtres nommées « FORGEVER… »)
  local FULL = { CharacterFrame = true, PaperDollFrame = true, InspectFrame = true, InspectPaperDollFrame = true }
  local function ours(tip)
    local o = tip.GetOwner and tip:GetOwner()
    for _ = 1, 16 do
      if type(o) ~= "table" then return false end
      if o ~= tip and saved[o] then return true end -- (infobulle de comparaison : comme celle qu'elle accompagne)
      local n = o.GetName and o:GetName()
      if type(n) == "string" and (n:find("^WFO") or n:find("^FORGEVER") or FULL[n]) then return true end
      o = o.GetParent and o:GetParent()
    end
    return false
  end
  -- (24/12/2026, capture en jeu : changer la couleur du fond du jeu ne suffisait pas, son dessin est lui-même
  -- translucide. Un aplat à nous est posé dessous, à l'intérieur de la bordure, le temps que l'infobulle est chez nous.)
  local plates = setmetatable({}, { __mode = "k" })
  local function restore(tip)
    saved[tip] = nil
    local p = plates[tip]
    if p then p:Hide() end
  end
  local function solid(tip)
    local okO, mine = pcall(ours, tip)
    if not (okO and mine) then return restore(tip) end
    local p = plates[tip]
    if not p then
      if not tip.CreateTexture then return end
      p = tip:CreateTexture(nil, "BACKGROUND", nil, -8)
      p:SetPoint("TOPLEFT", 3, -3); p:SetPoint("BOTTOMRIGHT", -3, 3)
      p:SetColorTexture(0.03, 0.03, 0.07, 1)
      plates[tip] = p
    end
    p:Show()
    saved[tip] = true
  end
  ns._SolidTipPlate = function(tip) return plates[tip] end -- (tests)
  ns._SolidTip, ns._SolidTipRestore = solid, restore -- (tests)
  for _, name in ipairs({ "GameTooltip", "ShoppingTooltip1", "ShoppingTooltip2" }) do
    local tip = rawget(_G, name)
    if type(tip) == "table" and tip.HookScript then
      tip:HookScript("OnShow", function(t) pcall(solid, t) end)
      tip:HookScript("OnHide", function(t) pcall(restore, t) end)
    end
  end
end
