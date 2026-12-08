local _, ns = ...
-- Partie « Mon personnage » : exécutée au démarrage seulement si le choix d'utilisation la comprend (Modules.lua)
ns.DeferModule("perso", function()
if not ns.HubEnv then return end
if setfenv then setfenv(1, ns.HubEnv) end

---------------------------------------------------------------------------
-- Transmogrification : les sets d'apparence de WoW Forever essayés sur ton personnage en 3D.
-- Les sets et leurs pièces sont lus dans la garde-robe du jeu (C_TransmogSets, C_TransmogCollection : fonctions du
-- client Forever 1.60.1, permises aux addons, warcraft.wiki.gg) : les mêmes que la liste de Wowhead Forever
-- (wowhead.com/forever/transmog-sets), dans la langue du jeu, avec les pièces que tu as déjà collectées.
-- Seuls les sets de ta classe et de ton camp sont proposés ; ceux des extensions suivantes (que Forever n'a pas)
-- sont écartés. L'essayage se fait sur un modèle 3D de la fenêtre (DressUpModel:TryOn), sans rien équiper.
---------------------------------------------------------------------------
local CLASS_BIT = { WARRIOR = 0x1, PALADIN = 0x2, HUNTER = 0x4, ROGUE = 0x8, PRIEST = 0x10, DEATHKNIGHT = 0x20, SHAMAN = 0x40,
  MAGE = 0x80, WARLOCK = 0x100, MONK = 0x200, DRUID = 0x400 }
-- Ordre des pièces, de la tête aux pieds, puis les armes
local SLOT_ORDER = { INVTYPE_HEAD = 1, INVTYPE_SHOULDER = 2, INVTYPE_CLOAK = 3, INVTYPE_CHEST = 4, INVTYPE_ROBE = 4, INVTYPE_BODY = 5,
  INVTYPE_TABARD = 6, INVTYPE_WRIST = 7, INVTYPE_HAND = 8, INVTYPE_WAIST = 9, INVTYPE_LEGS = 10, INVTYPE_FEET = 11 }
local VIEW_W = DETAIL_W + 40
local PIECE = 30

local function hasBit(mask, bit)
  if not mask or mask == 0 then return true end
  return math.floor(mask / bit) % 2 == 1
end

-- Pièces d'un set : source (apparence d'objet), objet, emplacement, collectée ou non
local function readPieces(setID)
  local TS, TC = C_TransmogSets, C_TransmogCollection
  local list = {}
  local ok, prim = pcall(TS.GetSetPrimaryAppearances, setID)
  if not ok or type(prim) ~= "table" or #prim == 0 then
    -- Sans apparences principales : toutes les sources du set
    local ok2, srcs = pcall(TS.GetAllSourceIDs or function() end, setID)
    prim = {}
    if ok2 and type(srcs) == "table" then for _, s in ipairs(srcs) do prim[#prim + 1] = { appearanceID = s } end end
  end
  for _, a in ipairs(prim) do
    local src = type(a) == "table" and a.appearanceID or nil
    if src then
      local info
      if TC and TC.GetSourceInfo then
        local ok3, v = pcall(TC.GetSourceInfo, src)
        if ok3 and type(v) == "table" then info = v end
      end
      local itemID = info and info.itemID
      local loc
      if itemID and GetItemInfoInstant then loc = select(4, GetItemInfoInstant(itemID)) end
      local have = a.collected
      if have == nil and info then have = info.isCollected end
      list[#list + 1] = { source = src, itemID = itemID, loc = loc, order = SLOT_ORDER[loc or ""] or 20, have = have and true or false,
        quality = info and info.quality }
    end
  end
  table.sort(list, function(x, y) if x.order ~= y.order then return x.order < y.order end return x.source < y.source end)
  return list
end

-- Sets proposés à ton personnage (gardés le temps de la session ; relus quand ta collection change)
local cache
function ns.TransmogSets()
  local TS = C_TransmogSets
  if not (TS and TS.GetAllSets and TS.GetSetPrimaryAppearances) then return nil end
  if cache then return cache end
  local ok, all = pcall(TS.GetAllSets)
  if not ok or type(all) ~= "table" then return {} end
  local bit = CLASS_BIT[select(2, UnitClass("player")) or ""] or 0
  local faction = UnitFactionGroup and UnitFactionGroup("player")
  local mine, later = {}, 0
  for _, s in ipairs(all) do
    if type(s) == "table" and s.setID and s.name and s.name ~= ""
      and s.validForCharacter ~= false and hasBit(s.classMask, bit)
      and (not s.requiredFaction or s.requiredFaction == faction)
      and not (s.hiddenUntilCollected and not s.collected) then
      local visible = true
      if TS.IsSetVisible then
        local okV, v = pcall(TS.IsSetVisible, s.setID)
        if okV and v == false then visible = false end
      end
      if visible then
        mine[#mine + 1] = s
        if (s.expansionID or 0) > 0 then later = later + 1 end
      end
    end
  end
  -- Extensions suivantes écartées (Forever n'en a pas les objets) ; si le jeu les numérotait autrement, tout est gardé
  if later < #mine then
    local keep = {}
    for _, s in ipairs(mine) do if (s.expansionID or 0) == 0 then keep[#keep + 1] = s end end
    mine = keep
  end
  local out = {}
  for _, s in ipairs(mine) do
    local pieces = readPieces(s.setID)
    if #pieces > 0 then
      local have = 0
      for _, p in ipairs(pieces) do if p.have then have = have + 1 end end
      out[#out + 1] = { id = s.setID, name = s.name, label = s.label, variant = s.description, order = s.uiOrder or 0,
        pieces = pieces, have = have, total = #pieces }
    end
  end
  table.sort(out, function(x, y)
    if (x.label or "") ~= (y.label or "") then return (x.label or "~") < (y.label or "~") end
    if x.order ~= y.order then return x.order < y.order end
    return x.name < y.name
  end)
  cache = out
  return out
end
function ns.InvalidateTransmog() cache = nil end

---------------------------------------------------------------------------
-- Personnage en 3D : glisser pour tourner, molette pour zoomer, double-clic : vue de départ
---------------------------------------------------------------------------
local view
local dressToken = 0
local function selectedSet()
  for _, s in ipairs(ns.TransmogSets() or {}) do if s.id == hub.tmogSel then return s end end
end

-- Pièces du set choisi posées sur le personnage du cadre (déshabillé d'abord en « Set seul »)
local function apply(tries)
  if not view then return end
  local m, set, tok = view.model, selectedSet(), dressToken
  if not set then return end
  if ns.db.tmogAlone ~= false then pcall(m.Undress, m) end
  local pending = false
  for _, p in ipairs(set.pieces) do
    if p.itemID and GetItemInfo then GetItemInfo(p.itemID) end -- (demande l'objet au jeu s'il ne l'a pas encore)
    local ok, res = pcall(m.TryOn, m, p.source)
    if (not ok or res == 2) and p.itemID then ok, res = pcall(m.TryOn, m, "item:" .. p.itemID) end
    if res == 3 then pending = true end
  end
  -- Objets pas encore reçus du serveur : nouvel essai un peu plus tard
  tries = tries or 0
  if pending and tries < 4 and C_Timer then
    C_Timer.After(0.6, function() if tok == dressToken and view:IsShown() then apply(tries + 1) end end)
  end
end

-- Personnage rechargé (vue de départ), puis le set choisi
local function dress()
  if not view then return end
  local m = view.model
  dressToken = dressToken + 1
  pcall(m.SetUnit, m, "player")
  if m.RefreshCamera then pcall(m.RefreshCamera, m) end
  pcall(m.SetFacing, m, m.facing or 0)
  apply(0)
end

local function pieceTip(b)
  local p = b.piece
  if not p then return end
  GameTooltip:SetOwner(b, "ANCHOR_RIGHT")
  if p.itemID then GameTooltip:SetHyperlink("item:" .. p.itemID) end
  ns.TrAdd(GameTooltip, p.have and "|cff4dff66✓ Apparence collectée|r" or "|cff9a9a9aApparence pas encore collectée|r", 1, 1, 1)
  ns.TrAdd(GameTooltip, "Maj + clic : lien · Ctrl + clic : cabine d'essayage du jeu", 0.5, 0.5, 0.5)
  GameTooltip:Show()
end

local function buildView()
  local v = CreateFrame("Frame", nil, hub.body)
  v:SetWidth(VIEW_W)
  v.panel = v:CreateTexture(nil, "BACKGROUND", nil, -4); v.panel:SetAllPoints(); v.panel:SetTexture(WHITE)
  v.panel:SetVertexColor(PANEL_RGB[1], PANEL_RGB[2], PANEL_RGB[3], 0.97)
  local ok, bg = pcall(raceBackdrop, v, H - HEADER_H - FOOTER_H + LIST_TOP)
  v.bg = ok and bg or nil
  local top = CreateFrame("Frame", nil, v); top:SetAllPoints(); top:SetFrameLevel((v.bg and v.bg:GetFrameLevel() or v:GetFrameLevel()) + 4)
  v.title = text(top, "GameFontNormal", 13, "medium"); v.title:SetPoint("TOPLEFT", 12, -10); v.title:SetPoint("TOPRIGHT", -12, -10)
  v.title:SetJustifyH("CENTER")
  v.sub = text(top, "GameFontHighlightSmall", 11); v.sub:SetPoint("TOP", v.title, "BOTTOM", 0, -3); v.sub:SetWidth(VIEW_W - 24)
  v.sub:SetJustifyH("CENTER")
  local m = CreateFrame("DressUpModel", nil, v)
  m:SetPoint("TOPLEFT", 10, -44); m:SetPoint("BOTTOMRIGHT", -10, 92)
  m:SetFrameLevel(top:GetFrameLevel())
  m:EnableMouse(true); pcall(m.EnableMouseWheel, m, true)
  m.facing, m.zoom = 0, 0
  m:SetScript("OnMouseDown", function(self) self.dragX = GetCursorPosition() end)
  m:SetScript("OnMouseUp", function(self)
    self.dragX = nil
    local t = GetTime and GetTime() or 0
    if self.lastUp and t - self.lastUp < 0.35 then self.zoom, self.facing = 0, 0; dress() end
    self.lastUp = t
  end)
  m:SetScript("OnHide", function(self) self.dragX = nil end)
  -- Le jeu charge le personnage en différé : le set est reposé une fois le modèle prêt
  pcall(m.SetScript, m, "OnModelLoaded", function() if view and view:IsShown() then apply(0) end end)
  m:SetScript("OnMouseWheel", function(self, delta)
    self.zoom = math.max(0, math.min(0.7, (self.zoom or 0) + delta * 0.1))
    if self.zoom <= 0 then dress() else pcall(self.SetPortraitZoom, self, self.zoom) end
  end)
  m:SetScript("OnUpdate", function(self)
    if not self.dragX then return end
    local x = GetCursorPosition()
    self.facing = self.facing + (x - self.dragX) * 0.012
    self.dragX = x
    pcall(self.SetFacing, self, self.facing)
  end)
  v.model = m
  -- Pièces du set, sous le personnage
  v.pieces = {}
  for i = 1, 12 do
    local b = CreateFrame("Button", nil, top)
    b:SetSize(PIECE, PIECE)
    b.icon = b:CreateTexture(nil, "ARTWORK"); b.icon:SetAllPoints(); b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    b.edge = b:CreateTexture(nil, "BACKGROUND"); b.edge:SetPoint("TOPLEFT", -1, 1); b.edge:SetPoint("BOTTOMRIGHT", 1, -1); b.edge:SetTexture(WHITE)
    b.check = text(b, "GameFontHighlightSmall", 10, "medium"); b.check:SetPoint("BOTTOMRIGHT", 2, -2)
    b:SetScript("OnEnter", pieceTip)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    b:SetScript("OnClick", function(self)
      local p = self.piece
      if not (p and p.itemID) then return end
      local _, _, link = itemName(p.itemID)
      link = link or ("item:" .. p.itemID)
      if IsShiftKeyDown and IsShiftKeyDown() then linkInChat(link) return end
      if IsControlKeyDown and IsControlKeyDown() and DressUpItemLink then pcall(DressUpItemLink, link) end
    end)
    b:Hide()
    v.pieces[i] = b
  end
  v.alone = flatButton(top, "Set seul", 130, 24, function()
    ns.db.tmogAlone = not (ns.db.tmogAlone ~= false)
    view.refresh()
    dress()
  end)
  v.alone:SetPoint("BOTTOMLEFT", 12, 12)
  v.reset = flatButton(top, "Vue de départ", 130, 24, function() m.zoom, m.facing = 0, 0; dress() end)
  v.reset:SetPoint("BOTTOMRIGHT", -12, 12)
  -- Textes et pièces du set choisi
  v.refresh = function()
    local set = selectedSet()
    v.alone.text:SetText(ns.db.tmogAlone ~= false and "Set seul" or "Avec mon équipement")
    for _, b in ipairs(v.pieces) do b:Hide(); b.piece = nil end
    if not set then
      v.title:SetText("Transmogrification")
      v.sub:SetText("Choisis un set dans la liste pour l'essayer.")
      return
    end
    v.title:SetText(set.name)
    v.sub:SetText(string.format("%d / %d apparences collectées", set.have, set.total))
    local n = math.min(#set.pieces, #v.pieces)
    local gap = 4
    local perRow = math.min(n, 8)
    local rowW = perRow * PIECE + (perRow - 1) * gap
    for i = 1, n do
      local b, p = v.pieces[i], set.pieces[i]
      b.piece = p
      b.icon:SetTexture(itemIcon(p.itemID) or "Interface\\Icons\\INV_Misc_QuestionMark")
      b.icon:SetDesaturated(not p.have)
      local qc = QCOLOR[p.quality or 1] or QCOLOR[1]
      b.edge:SetVertexColor(qc[1], qc[2], qc[3], 1)
      b.check:SetText(p.have and "|cff4dff66✓|r" or "")
      local row, col = math.floor((i - 1) / 8), (i - 1) % 8
      b:ClearAllPoints()
      b:SetPoint("BOTTOMLEFT", v, "BOTTOM", -rowW / 2 + col * (PIECE + gap), 46 + (row == 0 and (n > 8 and PIECE + gap or 0) or 0))
      b:Show()
    end
  end
  -- Collection changée (nouvelle apparence) : liste relue
  local ev = CreateFrame("Frame")
  for _, e in ipairs({ "TRANSMOG_COLLECTION_UPDATED", "TRANSMOG_COLLECTION_SOURCE_ADDED", "TRANSMOG_SETS_UPDATE_FAVORITE" }) do
    pcall(ev.RegisterEvent, ev, e)
  end
  ev:SetScript("OnEvent", function()
    cache = nil
    if hub:IsShown() and hub.page == "transmog" and C_Timer and not ev.wait then
      ev.wait = true
      C_Timer.After(1, function() ev.wait = false; if hub:IsShown() and hub.page == "transmog" then ns:ShowHub("transmog") end end)
    end
  end)
  hub.tmogView = v
  return v
end

---------------------------------------------------------------------------
-- Page « Transmogrification »
---------------------------------------------------------------------------
local FILTERS = { { "all", "Tous" }, { "done", "Collectés" }, { "todo", "À collecter" } }

PAGE_FUNCS.transmog = function()
  hub.pageTitle:SetText("Transmogrification")
  hub.pageSub:SetText("Les sets de ta classe essayés sur ton personnage. Clic : l'essayer · personnage : glisser pour tourner, molette pour zoomer.")
  clearToolbar()
  hub.tmogFilter = hub.tmogFilter or "all"
  for i, f in ipairs(FILTERS) do
    toolButton(i, f[2], 90, function() hub.tmogFilter = f[1]; ns:ShowHub("transmog") end, hub.tmogFilter == f[1])
  end
  local sets = ns.TransmogSets()
  if not sets then
    showText("La garde-robe du jeu n'est pas disponible sur ce client : les sets ne peuvent pas être lus.")
    return
  end
  view = view or buildView()
  -- Liste à gauche, personnage à droite
  hub.scroll:ClearAllPoints()
  hub.scroll:SetPoint("TOPLEFT", hub.body, "TOPLEFT", 0, LIST_TOP)
  hub.scroll:SetPoint("BOTTOMRIGHT", hub.body, "BOTTOMRIGHT", -(VIEW_W + DETAIL_GAP + 16), 0)
  view:ClearAllPoints()
  view:SetPoint("TOPRIGHT", hub.body, "TOPRIGHT", 0, LIST_TOP); view:SetPoint("BOTTOMRIGHT", hub.body, "BOTTOMRIGHT", 0, 0)
  view:Show()
  local q = ns.Fold(hub.query)
  local list, lastLabel, shown = {}, false, 0
  for _, s in ipairs(sets) do
    local keep = (hub.tmogFilter == "all") or (hub.tmogFilter == "done" and s.have == s.total) or (hub.tmogFilter == "todo" and s.have < s.total)
    if keep and q ~= "" then keep = ns.Fold(s.name .. " " .. (s.label or "") .. " " .. (s.variant or "")):find(q, 1, true) ~= nil end
    if keep then
      local label = s.label or "Sets de ta classe"
      if label ~= lastLabel then list[#list + 1] = { header = label }; lastLabel = label end
      local first = s.pieces[1]
      local status = (s.have == s.total and "|cff4dff66collecté|r") or (s.have > 0 and "commencé") or "à collecter"
      local tip = {}
      for _, p in ipairs(s.pieces) do
        local nm = p.itemID and itemName(p.itemID) or nil
        tip[#tip + 1] = (p.have and "|cff4dff66✓|r " or "|cff9a9a9a·|r ") .. (nm or ("objet " .. tostring(p.itemID or "?")))
      end
      tip[#tip + 1] = "|cff9a9a9aClic : l'essayer sur ton personnage|r"
      list[#list + 1] = { key = "tmog:" .. s.id, title = s.name, quality = first and first.quality or 1,
        icon = first and itemIcon(first.itemID) or nil, sub = (s.variant and s.variant ~= "" and (s.variant .. " · ") or "") .. status,
        right = s.have .. " / " .. s.total, rightColor = s.have == s.total and { 0.3, 1, 0.4 } or nil,
        pct = s.total > 0 and (100 * s.have / s.total) or 0, tip = s.name, tipLines = tip, noWish = true,
        onClick = function()
          hub.tmogSel, hub.selKey = s.id, "tmog:" .. s.id
          for _, r in ipairs(hub.rows) do if r:IsShown() then paintRow(r) end end
          view.refresh(); dress()
        end }
      shown = shown + 1
    end
  end
  if hub.searchBox and hub.searchBox.count then hub.searchBox.count:SetText(q ~= "" and tostring(shown) or "") end
  hub.selKey = hub.tmogSel and ("tmog:" .. hub.tmogSel) or false
  showRows(list, #sets == 0 and "Aucun set de transmogrification pour ta classe dans la garde-robe du jeu."
    or "Aucun set ne correspond à ce filtre.")
  view.refresh()
  dress()
end
end)
