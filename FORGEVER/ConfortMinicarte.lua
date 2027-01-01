local ADDON, ns = ...

-- Confort : minicarte. Boutons des addons rangés dans une barre, minicarte carrée, et où la déplacer.
-- Comportement et leçons étudiés dans OneForAll (GPL-3), écrits ici pour FORGEVER. La minicarte elle-même n'est jamais
-- déplacée : le Mode Édition du jeu s'en charge, et deux réglages de place se battraient. L'ouvrir depuis un addon
-- ferait tourner son code sous notre nom (actions bloquées ensuite) : on explique seulement comment y aller.

local DIRS = { { "auto", "Automatique" }, { "left", "Vers la gauche" }, { "right", "Vers la droite" }, { "top", "Vers le haut" }, { "bottom", "Vers le bas" } }
local CLOSE = { { 0, "Jamais" }, { 5, "Après 5 secondes" }, { 10, "Après 10 secondes" }, { 15, "Après 15 secondes" } }
local layout, chooseKept, chooseOrder, resetOpener

local function addonLoaded(name)
  local ok, v = pcall(C_AddOns.IsAddOnLoaded, name)
  return ok and v and true or false
end

ns.ConfortDefine("minicarte", "Boutons de FORGEVER", {
  { key = "minimapPerso", opt = "minimap", label = "Bouton FORGEVER", desc = "Icône de ta classe. Clic : la fenêtre · clic droit : réglages." },
  { key = "minimapSize", kind = "choice", def = 115, label = "Taille des boutons", desc = "Les boutons de FORGEVER autour de la minicarte. 135 % : la taille de la lune du jeu.",
    options = { { 70, "70 %" }, { 80, "80 %" }, { 90, "90 %" }, { 100, "100 %" }, { 115, "115 %" }, { 130, "130 %" }, { 135, "135 % (comme la lune)" }, { 150, "150 %" } }, ofa = "logoSize", -- (135 : mesuré sur la capture du 29/12/2026)
    fromOfa = function(v) v = tonumber(v); if not v then return nil end local b = 100; for _, o in ipairs({ 70, 80, 90, 100, 115, 130 }) do if math.abs(o - v) < math.abs(b - v) then b = o end end return b end,
    changed = function() ns:UpdateMinimapButton() end },
}, 10)
ns.ConfortDefine("minicarte", "Boutons des autres addons", {
  { key = "mmCollect", label = "Ranger les boutons dans une barre", desc = "Un seul bouton au bord de la minicarte : un clic ouvre la barre avec tous les autres.", def = false, ofa = "mmCollect",
    more = { { key = "mmDir", kind = "choice", options = DIRS, def = "auto", ofa = "mmDir", ofaDef = "auto", changed = function() layout() end } } },
  { key = "mmAutoClose", parent = "mmCollect", kind = "choice", options = CLOSE, def = 0, ofa = "mmAutoClose", label = "Refermer la barre toute seule",
    desc = "Quand la souris n'est plus dessus." },
  { key = "mmKeep", parent = "mmCollect", kind = "action", button = "Choisir…", label = "Boutons à laisser sur la minicarte", desc = "Ceux que tu veux garder sous les yeux.",
    run = function(self) chooseKept(self) end },
  { key = "mmOrder", parent = "mmCollect", kind = "action", button = "Choisir…", label = "Ordre des boutons dans la barre", desc = "Clique un bouton pour le mettre en premier.",
    run = function(self) chooseOrder(self) end },
  { key = "mmOurs", parent = "mmCollect", label = "Ranger aussi ceux de FORGEVER", desc = "« Mon personnage » et « Guilde » passent dans la barre avec les autres.", def = false },
  { key = "mmBarReset", parent = "mmCollect", kind = "action", button = "Remettre", label = "Remettre le bouton de la barre à sa place", desc = "À gauche de la minicarte, comme au départ.",
    run = function() resetOpener() end },
})
ns.ConfortDefine("minicarte", "Forme et place", {
  { key = "mmSquare", label = "Minicarte carrée", desc = "Avec un fin cadre noir. Les boutons suivent le bord du carré, ceux du zoom vont au coin.", def = false, ofa = "mmSquare",
    note = function() return addonLoaded("ElvUI") and "|cffffd100Un autre addon s'occupe déjà de la minicarte|r" or nil end },
})

local function num(v) return ns.isNum(v) and v or nil end
local function points(f)
  local pts = {}
  for i = 1, num(f:GetNumPoints()) or 0 do pts[i] = { f:GetPoint(i) } end
  return pts
end
-- LibDBIcon : la bibliothèque commune des boutons de minicarte (absente si aucun addon ne s'en sert)
local function iconLib()
  local stub = _G.LibStub
  if type(stub) ~= "table" then return nil end
  local ok, lib = pcall(function() return stub("LibDBIcon-1.0", true) end)
  return ok and type(lib) == "table" and type(lib.objects) == "table" and lib or nil
end

---------------------------------------------------------------------------
-- Barre des boutons
---------------------------------------------------------------------------
local OURS = { WFOMinimapButton = "Mon personnage", WFOMinimapGuildButton = "Guilde", FORGEVERRankBadge = "Rang PvP" }
local PER_ROW, SLOT, PAD = 8, 36, 6
local taken = {}      -- [bouton] = ce qu'il faut pour le remettre en place
local hooked = setmetatable({}, { __mode = "k" })
local bar, opener, ticker, idle
local proto           -- cadre neuf : ses méthodes sont celles du jeu, même si un addon a changé celles de son bouton

local function kept()
  local db = ns.db
  if not db then return {} end
  db.confortBar = db.confortBar or {}
  db.confortBar.keep = db.confortBar.keep or {}
  return db.confortBar.keep
end
-- Boutons du jeu et repères posés sur la minicarte (quêtes, minerais, flèches…) : jamais ramassés
local SKIP = { "^GameTime", "^TimeManager", "^QueueStatus", "^GarrisonLanding", "^ExpansionLanding", "^LFG", "^BattlefieldMinimap",
  "^AddonCompartment", "^HelpOpen", "^FeedbackUI", "^WFO", "^FORGEVER", "^Questie", "^HandyNotes", "^GatherMate", "^TomTom", "^TTMinimap",
  "Pin", "Arrow", "Ping", "Blip", "Node", "Icon%d+$" }
local BUTTON = { Button = true, CheckButton = true, ItemButton = true, DropdownButton = true }
-- Nommé par le jeu lui-même (sa variable est sûre : écrite par le code de Blizzard). Un addon qui appelle son bouton
-- « Minimap… » ou « MiniMap… » n'est pas une pièce du jeu : ramassé comme les autres (signalé le 14/12/2026 : des boutons
-- de membres de la guilde manquaient dans la barre). Sans moyen de le savoir : prudence, laissé
local function gameName(name)
  if type(issecurevariable) ~= "function" then return true end
  local ok, secure = pcall(issecurevariable, name)
  return not ok or secure ~= false
end
local function candidate(b, fromLib)
  if type(b) ~= "table" or not b.GetName or b == opener then return nil end
  if b.IsForbidden and b:IsForbidden() == true then return nil end
  local name = b:GetName()
  if not ns.isStr(name) then return nil end
  local ok, prot = pcall(b.IsProtected, b)
  if not ok or prot == true then return nil end
  if OURS[name] then return ns:ConfortOn("mmOurs") and name or nil end
  if fromLib or name:find("^LibDBIcon10_") then return name end
  if name:find("^MinimapButton_") and name:find("LibDBIcon", 1, true) then return name end -- (bibliothèque D4Lib)
  if name:find("^Mini[Mm]ap") and gameName(name) then return nil end
  for _, p in ipairs(SKIP) do if name:find(p) then return nil end end
  if not BUTTON[b:GetObjectType()] and not b:GetScript("OnMouseUp") then return nil end
  -- (jusqu'à 64 : certains addons laissent choisir la taille de leur bouton)
  local w, h = num(b:GetWidth()) or 0, num(b:GetHeight()) or 0
  if w < 18 or w > 64 or h < 18 or h > 64 or math.abs(w - h) > 10 then return nil end
  return name
end
-- Les enfants d'un cadre ; nil s'ils sont trop nombreux pour être listés d'un coup (des milliers de repères de carte
-- posés sur la minicarte par un addon de quêtes ou de récolte font déborder la liste)
local function children(p)
  local n = num(p.GetNumChildren and p:GetNumChildren())
  if n and n > 3000 then return nil end
  local kids = { pcall(p.GetChildren, p) }
  if not kids[1] then return nil end
  table.remove(kids, 1)
  return kids
end
-- Minicarte trop chargée : tous les cadres du jeu passés un à un, ceux qui lui appartiennent gardés. Avant, plus rien
-- n'était trouvé que les boutons de la bibliothèque commune. Plus long : une fois toutes les 10 secondes au plus
local walkAt, walked = -math.huge, {}
local function walk(homes)
  local t = GetTime and GetTime() or 0
  if t - walkAt < 10 then return walked end
  walkAt, walked = t, {}
  if type(EnumerateFrames) ~= "function" then return walked end
  local f = EnumerateFrames()
  while f do
    if not (f.IsForbidden and f:IsForbidden() == true) and f.GetParent and homes[f:GetParent() or false] and ns.isStr(f:GetName()) then
      walked[#walked + 1] = f
    end
    f = EnumerateFrames(f)
  end
  return walked
end
-- Posé sur la minicarte sans lui appartenir (accroché à elle depuis l'écran) : un bouton d'addon comme un autre. Les pièces
-- du jeu accrochées à elle (horloge, courrier, file d'attente…) ne sont jamais prises : seulement ce qu'un addon a créé
local function anchoredOn(f, homes)
  local ok, _, rel = pcall(f.GetPoint, f, 1)
  return ok and homes[rel or false] or false
end
-- Tous les boutons autour de la minicarte (déjà rangés compris) : { [bouton] = nom }
local function find()
  local out, homes, crowded = {}, {}, false
  for b, t in pairs(taken) do out[b] = t.name end
  local parts = { Minimap or false, MinimapBackdrop or false, MinimapCluster or false }
  for _, p in ipairs(parts) do if type(p) == "table" then homes[p] = true end end
  for _, p in ipairs(parts) do
    if type(p) == "table" then
      local kids = children(p)
      if not kids then crowded = true end
      for _, k in ipairs(kids or {}) do
        local n = not out[k] and candidate(k)
        if n then out[k] = n end
      end
    end
  end
  for _, k in ipairs(crowded and walk(homes) or {}) do
    local n = not out[k] and homes[k:GetParent() or false] and candidate(k) -- (liste d'il y a moins de 10 secondes)
    if n then out[k] = n end
  end
  for _, k in ipairs(UIParent and children(UIParent) or {}) do
    if not out[k] and anchoredOn(k, homes) then
      local n = candidate(k)
      if n and gameName(n) then n = nil end
      if n then out[k] = n end
    end
  end
  local lib = iconLib()
  for _, b in pairs(lib and lib.objects or {}) do
    -- Déjà déplacé par un autre addon qui range les boutons : laissé là-bas
    if type(b) == "table" and not out[b] and b.GetParent and homes[b:GetParent() or false] then
      local n = candidate(b, true)
      if n then out[b] = n end
    end
  end
  return out
end
local function title(name)
  if OURS[name] then return OURS[name] end
  local s = name:gsub("^LibDBIcon10_", ""):gsub("_?[Mm]ini[Mm]ap", ""):gsub("_?Button$", ""):gsub("_", " ")
  s = strtrim(s)
  return s ~= "" and s or name
end

local pending
local function layoutSoon()
  if pending then return end
  pending = true
  C_Timer.After(0, function() pending = nil; layout() end)
end
-- Rangé, un bouton ne se replace plus tout seul : son addon le remettrait sur la minicarte au moindre réglage
local FIXED = { "SetPoint", "ClearAllPoints", "SetAllPoints", "SetParent", "SetFrameStrata", "SetFrameLevel", "SetAlpha", "SetScale" }
local function noop() end
-- Couche d'affichage verrouillée par l'addon du bouton (la bibliothèque commune le fait pour tous les siens) : tant
-- qu'elle l'est, le bouton garde sa couche et passe sous le fond de la barre (signalé le 26/12/2026 : barre ouverte,
-- places vides). Le jeu le dit par HasFixedFrameStrata et HasFixedFrameLevel ; les noms demandés avant n'existent pas
-- dans le client, le verrou n'était donc jamais levé.
local function fixed(b, what)
  local f = b["HasFixedFrame" .. what]
  if type(f) ~= "function" then return false end
  local ok, v = pcall(f, b)
  return ok and v == true
end
local function unfix(b)
  if fixed(b, "Strata") and b.SetFixedFrameStrata then b:SetFixedFrameStrata(false) end
  if fixed(b, "Level") and b.SetFixedFrameLevel then b:SetFixedFrameLevel(false) end
end
local function take(b, name)
  proto = proto or CreateFrame("Button")
  local t = { name = name, parent = b:GetParent(), points = points(b), strata = b:GetFrameStrata(), level = num(b:GetFrameLevel()),
    alpha = num(b:GetAlpha()) or 1, scale = num(b:GetScale()) or 1, raw = {}, drag = b:GetScript("OnDragStart") and true or false }
  t.fixS, t.fixL = fixed(b, "Strata"), fixed(b, "Level")
  unfix(b)
  for _, m in ipairs(FIXED) do t.raw[m] = rawget(b, m) or false; rawset(b, m, noop) end
  taken[b] = t
  proto.SetParent(b, bar)
  proto.SetFrameStrata(b, bar:GetFrameStrata()); proto.SetFrameLevel(b, (num(bar:GetFrameLevel()) or 1) + 2)
  proto.SetAlpha(b, 1)
  if t.drag then b:RegisterForDrag() end -- glissé dans la barre, il changerait sa place sur la minicarte sans le montrer
  if not hooked[b] then
    hooked[b] = true
    b:HookScript("OnShow", function() if taken[b] then layoutSoon() end end)
    b:HookScript("OnHide", function() if taken[b] and bar:IsShown() then layoutSoon() end end)
  end
end
local function release(b)
  local t = taken[b]
  if not t then return end
  taken[b] = nil
  for m, f in pairs(t.raw) do rawset(b, m, f or nil) end
  proto.SetParent(b, t.parent)
  proto.SetFrameStrata(b, t.strata); if t.level then proto.SetFrameLevel(b, t.level) end
  if t.fixS and b.SetFixedFrameStrata then b:SetFixedFrameStrata(true) end
  if t.fixL and b.SetFixedFrameLevel then b:SetFixedFrameLevel(true) end
  proto.SetScale(b, t.scale); proto.SetAlpha(b, t.alpha)
  proto.ClearAllPoints(b)
  for _, p in ipairs(t.points) do pcall(proto.SetPoint, b, unpack(p, 1, 5)) end
  if t.drag then b:RegisterForDrag("LeftButton") end
  -- Forme de la minicarte changée entre-temps : chacun reprend sa place au bord
  if OURS[t.name] then ns.PlaceMinimapButton(b)
  else
    local lib = iconLib()
    for n, o in pairs(lib and lib.objects or {}) do if o == b and lib.Refresh then pcall(lib.Refresh, lib, n) end end
  end
end

-- Sens d'ouverture : celui choisi, sinon vers le milieu de l'écran
local function direction()
  local d = ns:Confort("mmDir")
  if d ~= "auto" then return d end
  local x = opener:GetCenter()
  local k = (num(opener:GetEffectiveScale()) or 1) / (num(UIParent:GetEffectiveScale()) or 1)
  return (num(x) or 0) * k > (num(UIParent:GetWidth()) or 0) / 2 and "left" or "right"
end
local ANCHOR = { left = { "RIGHT", "LEFT", -6, 0 }, right = { "LEFT", "RIGHT", 6, 0 }, top = { "BOTTOM", "TOP", 0, 6 }, bottom = { "TOP", "BOTTOM", 0, -6 } }
-- Rangé mais repris entre-temps (un autre addon qui range aussi les boutons, ou qui les remet sur la minicarte) :
-- remis dans la barre, à sa couche, opaque, sans fondu (signalé le 12/12/2026 : boutons trouvés mais absents de la barre)
local function hold(b)
  for _, m in ipairs(FIXED) do if rawget(b, m) ~= noop then rawset(b, m, noop) end end
  if b:GetParent() ~= bar then proto.SetParent(b, bar) end
  unfix(b) -- (verrouillée à nouveau par son addon entre-temps)
  proto.SetFrameStrata(b, bar:GetFrameStrata()); proto.SetFrameLevel(b, (num(bar:GetFrameLevel()) or 1) + 2)
  if type(b.fadeOut) == "table" and b.fadeOut.Stop then pcall(b.fadeOut.Stop, b.fadeOut) end
  proto.SetAlpha(b, 1)
end
layout = function()
  if not (bar and opener) then return end
  local list = {}
  for b, t in pairs(taken) do
    if b:IsShown() then
      hold(b)
      list[#list + 1] = { b = b, t = t, title = title(t.name) }
    end
  end
  -- L'ordre choisi par le joueur d'abord, puis l'ordre alphabétique : toujours le même, quel que soit l'ordre de
  -- chargement des addons
  local pos = {}
  for i, nm in ipairs(type(ns.db.mmOrder) == "table" and ns.db.mmOrder or {}) do pos[nm] = i end
  table.sort(list, function(a, c)
    local pa, pc = pos[a.t.name] or 1000, pos[c.t.name] or 1000
    if pa ~= pc then return pa < pc end
    return a.title:lower() < c.title:lower()
  end)
  local dir = direction()
  local tall = dir == "top" or dir == "bottom"
  local n = math.max(1, #list)
  local long, wide = math.min(n, PER_ROW), math.ceil(n / PER_ROW)
  local cols, rows = tall and wide or long, tall and long or wide
  for i, x in ipairs(list) do
    local a, c = (i - 1) % PER_ROW, math.floor((i - 1) / PER_ROW)
    local col, row = tall and c or a, tall and a or c
    local s = 31 / math.max(18, num(x.b:GetWidth()) or 31)
    proto.SetScale(x.b, s)
    proto.ClearAllPoints(x.b)
    proto.SetPoint(x.b, "CENTER", bar, "TOPLEFT", (PAD + (col + 0.5) * SLOT) / s, -(PAD + (row + 0.5) * SLOT) / s)
  end
  bar.none:SetShown(#list == 0)
  bar:SetSize(#list == 0 and 210 or cols * SLOT + 2 * PAD, rows * SLOT + 2 * PAD)
  local a = ANCHOR[dir] or ANCHOR.left
  bar:ClearAllPoints(); bar:SetPoint(a[1], opener, a[2], a[3], a[4])
end

local function closeBar()
  if ticker then ticker:Cancel(); ticker = nil end
  if bar then bar:Hide() end
end
-- Bouton de la barre remis à sa place de départ (à gauche de la minicarte) ; la barre le suit
resetOpener = function()
  ns.db.minimapBar = { angle = 180 }
  if opener and ns.PlaceMinimapButton then ns.PlaceMinimapButton(opener); layout() end
end
-- Referme après quelques secondes sans la souris ; la minuterie ne tourne que barre ouverte
local function watch()
  if ticker then ticker:Cancel(); ticker = nil end
  idle = 0
  local wait = num(ns:Confort("mmAutoClose")) or 0
  if wait <= 0 then return end
  ticker = C_Timer.NewTicker(1, function()
    if bar:IsMouseOver() == true or opener:IsMouseOver() == true then idle = 0 else idle = idle + 1 end
    if idle >= wait then closeBar() end
  end)
end

local function build()
  if bar then return end
  bar = CreateFrame("Frame", "FORGEVERBarreBoutons", UIParent)
  bar:SetFrameStrata("HIGH"); bar:SetClampedToScreen(true); bar:EnableMouse(true); bar:Hide()
  bar.none = ns.TrFS(bar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"))
  bar.none:SetPoint("CENTER"); bar.none:SetText("Aucun bouton à ranger.")
  local T = ns.Theme
  if T then bar.box = T.box(bar, "BACKGROUND", 8); T.font(bar.none, "regular", 12) end
  ns.db.minimapBar = ns.db.minimapBar or { angle = 180 }
  opener = ns.MakeMinimapButton("WFOMinimapBarButton", "minimapBar", 180, "Interface\\Icons\\INV_Misc_Bag_10", true)
  opener:SetScript("OnClick", function(_, button)
    if button == "RightButton" then
      ns:ShowSettings("minicarte")
    elseif bar:IsShown() then closeBar()
    else ns._ConfortBar.open() end
  end)
  opener:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    ns.TrAdd(GameTooltip, "|cff33ccffFORGEVER|r · Boutons des addons")
    ns.TrAdd(GameTooltip, "Clic : ouvrir ou fermer la barre", 1, 0.82, 0)
    ns.TrAdd(GameTooltip, "Clic droit : réglages · glisser : déplacer", 1, 0.82, 0)
    GameTooltip:Show()
  end)
end

-- Range les nouveaux boutons, rend ceux qui ne doivent plus l'être
local function refresh()
  if not ns:ConfortOn("mmCollect") or not (Minimap and ns.MakeMinimapButton) then return end
  ns.ConfortCalm("boutons", function()
    if not ns:ConfortOn("mmCollect") then return end
    build()
    ns.PlaceMinimapButton(opener); opener:Show()
    local keep, ours = kept(), ns:ConfortOn("mmOurs")
    for b, t in pairs(taken) do if keep[t.name] or (OURS[t.name] and not ours) then release(b) end end
    for b, name in pairs(find()) do if not taken[b] and not keep[name] then take(b, name) end end
    layout()
  end)
end
local function openBar()
  refresh() -- un addon a pu ajouter son bouton depuis
  local T = ns.Theme
  if T and bar.box then local s = T.skin(); bar.box:SetColors(s.panel, s.border, 0.95); bar.none:SetTextColor(T.rgb(s.muted)) end
  bar:Show(); layout(); watch()
end

ns.ConfortWhen({ "mmCollect", "mmOurs" }, function(on)
  if on then
    refresh()
    -- Certains addons ne créent leur bouton qu'un moment après la connexion
    C_Timer.After(5, refresh); C_Timer.After(15, refresh)
    return
  end
  closeBar()
  ns.ConfortCalm("boutons", function()
    if ns:ConfortOn("mmCollect") then return end
    local list = {}
    for b in pairs(taken) do list[#list + 1] = b end
    for _, b in ipairs(list) do release(b) end
    if opener then opener:Hide() end
  end)
end)
local soon
ns.ConfortEvent("mmCollect", "ADDON_LOADED", function()
  if soon then return end
  soon = true
  C_Timer.After(2, function() soon = nil; refresh() end)
end)

-- Boutons laissés sur la minicarte : une liste où chaque clic change un bouton, et qui reste ouverte
chooseKept = function(anchor)
  local keep, list = kept(), {}
  for _, name in pairs(find()) do list[#list + 1] = name end
  if #list == 0 then ns.Notice("Aucun bouton d'addon autour de la minicarte pour l'instant.") return end
  table.sort(list, function(a, b) return title(a):lower() < title(b):lower() end)
  local entries = {}
  for _, name in ipairs(list) do
    entries[#entries + 1] = { name, title(name) .. (keep[name] and "  |cffffd100reste sur la minicarte|r" or "  |cff9d9d9ddans la barre|r") }
  end
  ns._OpenChoiceMenu(anchor, entries, function(name)
    keep[name] = not keep[name] or nil
    refresh()
    chooseKept(anchor)
  end)
end
-- Ordre de la barre : un clic met un bouton en premier ; « Ordre alphabétique » efface l'ordre choisi
chooseOrder = function(anchor)
  local list = {}
  for b, t in pairs(taken) do list[#list + 1] = { name = t.name, title = title(t.name) } end
  if #list == 0 then ns.Notice("Aucun bouton rangé dans la barre pour l'instant.") return end
  local pos = {}
  for i, nm in ipairs(type(ns.db.mmOrder) == "table" and ns.db.mmOrder or {}) do pos[nm] = i end
  table.sort(list, function(a, c)
    local pa, pc = pos[a.name] or 1000, pos[c.name] or 1000
    if pa ~= pc then return pa < pc end
    return a.title:lower() < c.title:lower()
  end)
  local entries = { { "_abc", ns.FrEn("Ordre alphabétique", "Alphabetical order") } }
  for _, x in ipairs(list) do entries[#entries + 1] = { x.name, x.title } end
  ns._OpenChoiceMenu(anchor, entries, function(name)
    if name == "_abc" then ns.db.mmOrder = nil
    else
      local order = { name }
      for _, x in ipairs(list) do if x.name ~= name then order[#order + 1] = x.name end end
      ns.db.mmOrder = order
    end
    layout()
    chooseOrder(anchor)
  end)
end
ns._ConfortBar = { open = openBar, close = closeBar, refresh = refresh, taken = taken, title = title, choose = function(a) chooseKept(a) end, order = function(a) chooseOrder(a) end }

---------------------------------------------------------------------------
-- Minicarte carrée
---------------------------------------------------------------------------
local SQ = { on = false }
local MASK = "Interface\\ChatFrame\\ChatFrameBackground"
local ROUND = 186178 -- masque rond, par son numéro : par son chemin, la minicarte restait vide sur Forever
-- Masque que le jeu pose lui-même (Blizzard_Minimap/Camelot/Minimap.lua, ModeData) : remis tel quel en revenant au rond.
-- On ne demande pas au jeu de le refaire (MinimapCluster:UpdateMinimapConfig) : appelé depuis l'addon, il écrivait sa
-- mémoire des réglages (CVarCallbackRegistry) au nom de FORGEVER.
local GAME_MASK = "ui-hud-minimap-frame-generic-mask"

-- Place d'un bouton posé à (x, y) sur un cercle de rayon r : la même direction, au bord du carré (Minimap.lua). Même règle
-- que la bibliothèque commune des boutons (LibDBIcon-1.0, updatePosition : son rayon, 5 points hors du bord, et les coins
-- un peu rentrés) : tous les boutons d'un même côté sur une même ligne (capture du 11/12/2026 : les nôtres 5 points plus loin)
function ns.MinimapEdge(x, y, r)
  if not SQ.on or not (ns.isNum(r) and r > 0) then return x, y end
  local lib = iconLib()
  local pad = lib and ns.isNum(lib.radius) and lib.radius or 5
  local w, h = Minimap:GetWidth() / 2 + pad, Minimap:GetHeight() / 2 + pad
  local dw, dh = math.sqrt(2 * w * w) - 10, math.sqrt(2 * h * h) - 10
  return math.max(-w, math.min(x / r * dw, w)), math.max(-h, math.min(y / r * dh, h))
end
-- Convention entre addons : cette fonction (absente du jeu) dit la forme de la minicarte, leurs boutons s'y adaptent
local function shape() return "SQUARE" end

local function ring(alpha)
  -- Rendus transparents, pas cachés : le jeu montre et cache lui-même ces textures selon l'orientation de la minicarte
  for _, t in ipairs({ MinimapCompassTexture or false, MinimapCompassTextureUnderlay or false }) do
    if type(t) == "table" then t:SetAlpha(alpha) end
  end
end
local function dial(on)
  local d = type(MinimapCluster) == "table" and MinimapCluster.DielFrame
  if type(d) ~= "table" or not d.GetPoint then return end
  local _, rel, rp = d:GetPoint(1)
  local corner = rel == Minimap and rp == "TOPRIGHT"
  if on then
    if not corner then SQ.dial = points(d) end
    d:ClearAllPoints(); d:SetPoint("CENTER", Minimap, "TOPRIGHT", 0, 0)
  elseif corner and SQ.dial and #SQ.dial > 0 then
    d:ClearAllPoints()
    for _, p in ipairs(SQ.dial) do pcall(d.SetPoint, d, unpack(p, 1, 5)) end
  end
end
-- Boutons + et − du zoom : posés sur le bord du rond, ils flottaient dans le carré. Au coin en bas à droite, juste hors
-- du bord, comme dans OneForAll (12 points à droite, à 34 et 10 points du bas). Selon la version du jeu, ils ont un nom
-- (MinimapZoomIn) ou pendent à la minicarte (Minimap.ZoomIn). Leur place d'origine est notée, et rendue au retour au rond.
local ZOOM = { { "ZoomIn", 12, 34 }, { "ZoomOut", 12, 10 } }
local function zoomButton(key)
  local b = rawget(_G, "Minimap" .. key)
  if type(b) ~= "table" then
    for _, holder in ipairs({ Minimap, MinimapCluster or false, MinimapBackdrop or false }) do
      local c = type(holder) == "table" and rawget(holder, key)
      if type(c) == "table" then b = c; break end
    end
  end
  return type(b) == "table" and b.GetPoint and b.SetPoint and b or nil
end
local function zoom(on)
  SQ.zoom = SQ.zoom or {}
  for _, z in ipairs(ZOOM) do
    local b = zoomButton(z[1])
    if b then
      local p, rel, rp, x, y = b:GetPoint(1)
      local there = p == "CENTER" and rel == Minimap and rp == "BOTTOMRIGHT" and x == z[2] and y == z[3]
      if on then
        if not there then
          SQ.zoom[z[1]] = points(b)
          b:ClearAllPoints(); b:SetPoint("CENTER", Minimap, "BOTTOMRIGHT", z[2], z[3])
        end
      elseif there and SQ.zoom[z[1]] and #SQ.zoom[z[1]] > 0 then
        b:ClearAllPoints()
        for _, pt in ipairs(SQ.zoom[z[1]]) do pcall(b.SetPoint, b, unpack(pt, 1, 5)) end
        SQ.zoom[z[1]] = nil
      end
    end
  end
end
-- Anneau des zones de quête (et de fouille, de tâche) : le jeu le dessine en rond au bord de la minicarte quand la zone
-- en dépasse ; sur le carré, un cercle dans le carré (signalé le 19/12/2026). Effacé sur le carré, rendu au rond.
local function blobRings(on)
  for _, k in ipairs({ "Quest", "Arch", "Task" }) do
    for _, what in ipairs({ "Scalar", "Alpha" }) do
      local f = Minimap["Set" .. k .. "BlobRing" .. what]
      if type(f) == "function" then pcall(f, Minimap, on and 1 or 0) end
    end
  end
end
local function paint()
  if not SQ.on then return end
  Minimap:SetMaskTexture(MASK)
  ring(0); dial(true); zoom(true); blobRings(false)
end
local function frame()
  if SQ.frame then return SQ.frame end
  local f = CreateFrame("Frame", nil, Minimap)
  f:SetAllPoints(Minimap)
  local function edge(p1, p2, x1, y1, x2, y2)
    local t = f:CreateTexture(nil, "OVERLAY")
    t:SetColorTexture(0, 0, 0, 1)
    t:SetPoint(p1, f, p1, x1, y1); t:SetPoint(p2, f, p2, x2, y2)
    return t
  end
  edge("TOPLEFT", "TOPRIGHT", -2, 2, 2, 2):SetHeight(2)
  edge("BOTTOMLEFT", "BOTTOMRIGHT", -2, -2, 2, -2):SetHeight(2)
  edge("TOPLEFT", "BOTTOMLEFT", -2, 2, -2, -2):SetWidth(2)
  edge("TOPRIGHT", "BOTTOMRIGHT", 2, 2, 2, -2):SetWidth(2)
  SQ.frame = f
  return f
end
-- Boutons au nouveau bord : les nôtres, et ceux de la bibliothèque commune
-- Boutons d'autres addons posés à la main sur le bord du rond (sans la bibliothèque commune, ou placés avant que la
-- minicarte ne devienne carrée) : même direction, au bord du carré ; rendus à leur place au retour au rond. Seulement
-- ceux qui sont encore à la place du rond : un bouton déplacé depuis n'est pas touché (signalé le 19/12/2026).
SQ.moved = SQ.moved or {}
local function looseButtons()
  local r = Minimap:GetWidth() / 2
  if not (ns.isNum(r) and r > 0) then return end
  local mine = { [ns.minimapButton or 0] = true, [ns.minimapGuildButton or 0] = true, [ns.minimapRankButton or 0] = true, [opener or 0] = true }
  local lib = iconLib()
  if lib and type(lib.objects) == "table" then for _, b in pairs(lib.objects) do mine[b] = true end end
  for _, holder in ipairs({ Minimap, MinimapBackdrop or false }) do
    if type(holder) == "table" and holder.GetChildren then
      for _, b in ipairs({ holder:GetChildren() }) do
        if not mine[b] and b.GetObjectType and b:GetObjectType() == "Button" and b.GetNumPoints and b:GetNumPoints() == 1 then
          local p, rel, rp, x, y = b:GetPoint(1)
          local m = SQ.moved[b]
          if SQ.on and p == "CENTER" and rel == Minimap and rp == "CENTER" and ns.isNum(x) and ns.isNum(y) then
            -- (décalages comptés à l'échelle du bouton, le bord à celle de la minicarte : sans cela, un bouton agrandi à
            -- 115 % partait 15 % trop loin, capture du 01/01/2027)
            local s = Minimap:GetEffectiveScale() / b:GetEffectiveScale()
            if not (ns.isNum(s) and s > 0) then s = 1 end
            local mx, my = x / s, y / s
            local d = math.sqrt(mx * mx + my * my)
            local placed = m and math.abs(m.at[1] - x) < 0.5 and math.abs(m.at[2] - y) < 0.5
            -- (sur le bord du rond, à quelques points près, et pas déjà mis au carré par nous)
            if not placed and d > r * 0.85 and d < r * 1.35 then
              local nx, ny = ns.MinimapEdge(mx, my, d)
              nx, ny = nx * s, ny * s
              b:ClearAllPoints(); b:SetPoint("CENTER", Minimap, "CENTER", nx, ny)
              SQ.moved[b] = { home = { x, y }, at = { nx, ny } }
            end
          elseif not SQ.on and m and p == "CENTER" and rel == Minimap and ns.isNum(x) and math.abs(m.at[1] - x) < 0.5 and math.abs(m.at[2] - y) < 0.5 then
            b:ClearAllPoints(); b:SetPoint("CENTER", Minimap, "CENTER", m.home[1], m.home[2])
            SQ.moved[b] = nil
          end
        end
      end
    end
  end
  if not SQ.on then SQ.moved = {} end
end
local function replaceButtons()
  for _, b in ipairs({ ns.minimapButton or false, ns.minimapGuildButton or false, ns.minimapRankButton or false, opener or false }) do if b then ns.PlaceMinimapButton(b) end end
  local lib = iconLib()
  if lib and lib.Refresh then for n in pairs(lib.objects) do pcall(lib.Refresh, lib, n) end end
  pcall(looseButtons)
end
ns._MinimapLoose = function() pcall(looseButtons) end -- (tests)
-- Œil de la recherche de groupe (QueueStatusButton) : le jeu le pose au bord de la minicarte ronde (son centre, -68, -68,
-- Blizzard_EditMode/Camelot/EditModePresetLayoutConstants.lua) ; sur le carré il restait à l'intérieur (capture du
-- 11/12/2026). Au coin, comme les boutons des addons. Seulement à sa place d'origine : déplacé en Mode Édition, il reste où
-- tu l'as mis. Minicarte ronde : la place du jeu.
local function eye()
  local b = _G.QueueStatusButton
  if type(b) ~= "table" or not (b.GetPoint and b.SetPoint and b.GetEffectiveScale) then return end
  if b.IsInDefaultPosition then
    local ok, def = pcall(b.IsInDefaultPosition, b)
    if not ok or not def then return end
  end
  local p, rel, rp, x, y = b:GetPoint(1)
  local atHome = p == "CENTER" and rel == Minimap and rp == "CENTER" and ns.isNum(x) and ns.isNum(y)
  -- Retour au rond : la place que le jeu lui avait donnée, notée avant de le bouger (sans rappeler la fonction du jeu,
  -- UpdateDefaultAnchor : appelée depuis l'addon, elle écrivait dans la fenêtre de la file d'attente au nom de FORGEVER)
  if not SQ.on then
    local home = SQ.eyeHome
    if SQ.eyeMoved and home and atHome then b:ClearAllPoints(); b:SetPoint("CENTER", Minimap, "CENTER", home[1], home[2]) end
    SQ.eyeMoved, SQ.eyeHome = false, nil
    return
  end
  if not atHome or (x == 0 and y == 0) then return end
  if SQ.eyeMoved and SQ.eyeAt and math.abs(SQ.eyeAt[1] - x) < 0.01 and math.abs(SQ.eyeAt[2] - y) < 0.01 then return end -- (déjà au coin)
  -- (décalage dans l'échelle de l'œil ; le bord, dans celle de la minicarte)
  local s = Minimap:GetEffectiveScale() / b:GetEffectiveScale()
  if not (ns.isNum(s) and s > 0) then return end
  local mx, my = x / s, y / s
  local nx, ny = ns.MinimapEdge(mx, my, math.sqrt(mx * mx + my * my))
  b:ClearAllPoints(); b:SetPoint("CENTER", Minimap, "CENTER", nx * s, ny * s)
  SQ.eyeMoved, SQ.eyeHome, SQ.eyeAt = true, { x, y }, { nx * s, ny * s }
end
local function square(want)
  if want == SQ.on or not (Minimap and Minimap.SetMaskTexture) then return end
  if want then
    local other = _G.GetMinimapShape
    if other and other ~= shape then
      local ok, v = pcall(other)
      if ok and v == "SQUARE" then return end -- déjà carrée : un autre addon s'en occupe
    end
    if addonLoaded("ElvUI") then return end
    SQ.on, SQ.prev = true, other
    _G.GetMinimapShape = shape
    paint(); frame():Show()
    if not SQ.hooked and hooksecurefunc and type(MinimapCluster) == "table" then
      SQ.hooked = true
      -- Le jeu remet le masque rond (orientation changée) et la lune à sa place (taille changée) : le carré juste après
      for _, m in ipairs({ "UpdateMinimapConfig", "SetEditModeScale" }) do
        if type(MinimapCluster[m]) == "function" then hooksecurefunc(MinimapCluster, m, paint) end
      end
    end
    -- (le jeu replace l'œil quand la minicarte change de taille : remis au coin juste après)
    local qb = _G.QueueStatusButton
    if not SQ.eyeHooked and hooksecurefunc and type(qb) == "table" and type(qb.UpdateDefaultAnchor) == "function" then
      SQ.eyeHooked = true
      hooksecurefunc(qb, "UpdateDefaultAnchor", eye)
    end
  else
    SQ.on = false
    if _G.GetMinimapShape == shape then _G.GetMinimapShape = SQ.prev end
    Minimap:SetMaskTexture(ROUND)
    local atlas = C_Texture and C_Texture.GetAtlasInfo
    if atlas and pcall(atlas, GAME_MASK) and atlas(GAME_MASK) then pcall(Minimap.SetMaskTexture, Minimap, GAME_MASK) end
    ring(1); dial(false); zoom(false); blobRings(true); frame():Hide()
  end
  replaceButtons()
  eye()
end
-- Addons chargés après nous, ou qui posent leurs boutons un peu après la connexion : remis au carré à ce moment-là
local late = CreateFrame("Frame")
late:RegisterEvent("PLAYER_ENTERING_WORLD")
late:SetScript("OnEvent", function()
  for _, s in ipairs({ 3, 10 }) do C_Timer.After(s, function() if SQ.on then pcall(looseButtons) end end) end
end)
ns.ConfortWhen("mmSquare", function()
  ns.ConfortCalm("minicarteCarree", function() square(ns:ConfortOn("mmSquare")) end)
end)
ns._ConfortSquare = SQ -- (tests)
