local ADDON, ns = ...
-- Partie « Mon personnage » : exécutée au démarrage seulement si le choix d'utilisation la comprend (Modules.lua)
ns.DeferModule("perso", function()

-- Onglet « Forever Optimizer » dans la fenêtre officielle de l'hôtel des ventes, comme les autres addons :
-- mise à jour des prix utilisés par l'addon (équipement, composants), état des derniers scans,
-- et mise à jour automatique à l'ouverture (une fois par heure au plus, option).
-- Seuls des cadres de l'addon sont créés ; les onglets de Blizzard ne sont pas modifiés (pas de contamination).

local tab, panel
local AUTO_EVERY = 3600

local function M(c) return ns.MoneyText(c) end

local function lastScans()
  local d = ns:AHData()
  local gear, reag, newest = 0, 0, 0
  for _ in pairs(d.prices or {}) do gear = gear + 1 end
  for _, r in pairs(d.reagents or {}) do if time() - (r.t or 0) < 7 * 86400 then reag = reag + 1; newest = math.max(newest, r.t or 0) end end
  return d.t or 0, gear, newest, reag, #ns:ReagentsToPrice()
end

local function when(t)
  if not t or t == 0 then return "jamais" end
  local s = time() - t
  if s < 90 then return "à l'instant" elseif s < 3600 then return string.format("il y a %d min", math.floor(s / 60)) end
  if s < 86400 then return string.format("il y a %d h", math.floor(s / 3600)) end
  return date("le %d/%m à %H:%M", t)
end

-- Tout mettre à jour : équipement, puis composants dès la fin du premier scan
function ns:AHUpdateAll()
  if not self:IsAHOpen() then return end
  if self:IsScanning() or (self.IsReagentScanning and self:IsReagentScanning()) then return end
  self:ScanAH()
  local tk
  tk = C_Timer.NewTicker(0.5, function()
    if not ns:IsAHOpen() then tk:Cancel() return end
    if not ns:IsScanning() then
      tk:Cancel()
      if #ns:ReagentsToPrice() > 0 then ns:ScanReagentPrices() end
    end
  end)
end

-- Le compteur d'une seconde ne met à jour que l'état ; les listes (prix, améliorations, reventes) ne sont
-- recalculées que si quelque chose a changé, toutes les 5 s pendant un scan, ou une fois par minute (« il y a … »)
local lastSig, lastFull = nil, -1e9
local function refresh(force)
  if not (panel and panel:IsShown()) then return end
  local busy = ns:IsScanning() or (ns.IsReagentScanning and ns:IsReagentScanning())
  panel.status:SetText(ns.ahStatus or (busy and "Recherche en cours…" or ""))
  for _, b in ipairs(panel.buttons) do pcall(b.SetEnabled, b, not busy) end
  local now = GetTime and GetTime() or 0
  local sig = table.concat({ tostring(ns.gen or 0), tostring(ns:AHData().t or 0), tostring(ns:AHData().ahSyncT or 0), busy and "1" or "0" }, ":")
  if not (force == true or sig ~= lastSig or (busy and now - lastFull >= 5) or now - lastFull >= 60) then return end
  lastSig, lastFull = sig, now
  local gt, gn, rt, rn, rwant = lastScans()
  panel.gear:SetText(string.format("|cffffd100Équipement|r : %d objet%s, dernier scan : %s.", gn, gn > 1 and "s" or "", when(gt)))
  panel.reag:SetText(string.format("|cffffd100Composants de tes recettes|r : %d prix sur %d, dernière mise à jour : %s.", rn, rwant, when(rt)))
  -- Prix lus par la guilde (GuildAH.lua)
  local gcount, gtime, gwho = 0, 0, nil
  if ns.AHGuildInfo then gcount, gtime, gwho = ns:AHGuildInfo() end
  if panel.guild then
    local inG = IsInGuild and IsInGuild()
    panel.guild:SetText(not inG and "" or gcount > 0
      and string.format("|cffffd100Prix de la guilde|r : %d prix, le dernier lu par %s %s.", gcount, ns.ShortName(gwho or "?"), when(gtime))
      or "|cffffd100Prix de la guilde|r : aucun pour l'instant. Les prix que tu lis sont partagés avec la guilde.")
  end
  -- Aperçu : meilleures améliorations et reventes
  local ups = ns:AHUpgrades()
  local lines = {}
  for i = 1, math.min(4, #ups) do
    local x = ups[i]
    lines[#lines + 1] = string.format("%s  |cff00ff00+%.1f|r  %s", x.link or ns:ItemLinkOrName(x.id), x.gain, M(x.price))
  end
  local resale = ns.PriceCompareList and select(1, ns:PriceCompareList()) or {}
  for i = 1, math.min(3, #resale) do
    local c = resale[i]
    lines[#lines + 1] = string.format("%s  |cff40ff40revente +%s|r", ns:ItemLinkOrName(c.id), M(math.floor(c.resale + 0.5)))
  end
  panel.preview:SetText(#lines > 0 and table.concat(lines, "\n") or "|cff999999Rien à montrer pour l'instant : lance une mise à jour.|r")
end
ns.RefreshAHTab = function() refresh(true) end

local function showPanel(on)
  if not panel then return end
  if on then panel:Show() else panel:Hide() end
  if tab then tab:SetAlpha(on and 1 or 0.85) end
  if on then refresh(true) end
end

local function button(parent, text, w, onClick, tip)
  local b = ns.TrFS(CreateFrame("Button", nil, parent, "UIPanelButtonTemplate"))
  b:SetSize(w, 26); b:SetText(text)
  b:SetScript("OnClick", onClick)
  if tip then
    b:SetScript("OnEnter", function(self) GameTooltip:SetOwner(self, "ANCHOR_TOP"); ns.TrAdd(GameTooltip, text, 1, 1, 1); ns.TrAdd(GameTooltip, tip, nil, nil, nil, true); GameTooltip:Show() end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
  end
  return b
end

-- Réglage « Onglet dans l'hôtel des ventes » : onglet et panneau cachés (ou remontrés) sans recharger
function ns:UpdateAHTab()
  local on = not (self.opts and self.opts.ahTab == false)
  if not tab then
    if on and (AuctionHouseFrame or AuctionFrame) then self:AttachAHTab() end
    return
  end
  tab:SetShown(on)
  if not on and panel and panel:IsShown() then showPanel(false) end
end

function ns:AttachAHTab()
  if self:UsageMode() == "guild" then return end
  if self.opts and self.opts.ahTab == false then return end
  local parent = AuctionHouseFrame or AuctionFrame
  if not parent or tab then return end
  -- Onglet à droite du dernier onglet existant (Blizzard, puis ceux d'autres addons)
  local last
  if type(parent.Tabs) == "table" and #parent.Tabs > 0 then last = parent.Tabs[#parent.Tabs] end
  if AuctionFrame and parent == AuctionFrame then last = _G["AuctionFrameTab" .. (AuctionFrame.numTabs or 3)] end
  -- Modèle d'onglet générique (jamais celui des onglets de l'HV, qui piloterait l'affichage de Blizzard)
  local t
  for _, tpl in ipairs({ "PanelTabButtonTemplate", "CharacterFrameTabButtonTemplate" }) do
    local okT, f = pcall(CreateFrame, "Button", t and nil or "WFOAuctionTab", parent, tpl)
    if okT and f then t = f; break end
  end
  if not t then t = ns.TrFS(CreateFrame("Button", "WFOAuctionTab", parent, "UIPanelButtonTemplate")); t:SetSize(110, 24) end
  t:SetText("Forever Optimizer")
  if t.GetFontString and t:GetFontString() and PanelTemplates_TabResize then pcall(PanelTemplates_TabResize, t, 0) end
  -- Plusieurs addons ajoutent des onglets (Auctionator…), parfois après nous : la place est recalculée à chaque
  -- ouverture de l'HV, juste à droite de l'onglet le plus à droite sous la fenêtre (quel que soit son nom)
  local function place()
    local pb = parent:GetBottom()
    local rightmost, rx = last, last and last:GetRight() or 0
    local okC, kids = pcall(function() return { parent:GetChildren() } end)
    for _, child in ipairs(okC and kids or {}) do
      if type(child) == "table" and child ~= t and child.IsObjectType and child:IsObjectType("Button") and child:IsShown() then
        local r, top, h = child:GetRight(), child:GetTop(), child:GetHeight()
        -- Onglet : bouton accroché sous le bord bas de la fenêtre
        if r and top and pb and h and top <= pb + 12 and top >= pb - 40 and h >= 16 and h <= 48 and r > rx then rightmost, rx = child, r end
      end
    end
    t:ClearAllPoints()
    if rightmost then t:SetPoint("TOPLEFT", rightmost, "TOPRIGHT", 2, 0) else t:SetPoint("TOPLEFT", parent, "BOTTOMLEFT", 20, 2) end
  end
  place()
  parent:HookScript("OnShow", function() place(); C_Timer.After(0.5, place); C_Timer.After(2, place) end)
  C_Timer.After(0.5, place); C_Timer.After(2, place)
  t:SetScript("OnClick", function() showPanel(not (panel and panel:IsShown())) end)
  tab = t

  -- Panneau posé sur le contenu de la fenêtre
  local p = CreateFrame("Frame", "WFOAuctionPanel", parent, BackdropTemplateMixin and "BackdropTemplate" or nil)
  p:SetPoint("TOPLEFT", parent, "TOPLEFT", 8, -60)
  p:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", -8, 28)
  p:SetFrameStrata("HIGH")
  if p.SetBackdrop then
    p:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 14, insets = { left = 3, right = 3, top = 3, bottom = 3 } })
    p:SetBackdropColor(0.05, 0.06, 0.09, 0.97); p:SetBackdropBorderColor(0.3, 0.6, 0.9, 0.9)
  end
  p:EnableMouse(true)
  local title = ns.TrFS(p:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge"))
  title:SetPoint("TOPLEFT", 18, -16); title:SetText("Forever Optimizer · prix utilisés par l'addon")
  local sub = ns.TrFS(p:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"))
  sub:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -6); sub:SetWidth(620); sub:SetJustifyH("LEFT")
  sub:SetText("Les prix servent aux améliorations à acheter, aux coûts de fabrication et à la comparaison avec les marchands.")
  p.gear = ns.TrFS(p:CreateFontString(nil, "OVERLAY", "GameFontHighlight")); p.gear:SetPoint("TOPLEFT", sub, "BOTTOMLEFT", 0, -16)
  p.reag = ns.TrFS(p:CreateFontString(nil, "OVERLAY", "GameFontHighlight")); p.reag:SetPoint("TOPLEFT", p.gear, "BOTTOMLEFT", 0, -6)
  p.buttons = {}
  local b1 = button(p, "Tout mettre à jour", 160, function() ns:AHUpdateAll(); C_Timer.After(0.2, function() refresh(true) end) end,
    "Lit l'équipement en vente, puis le prix de chaque composant de tes recettes. Compte une à deux minutes.")
  p.guild = ns.TrFS(p:CreateFontString(nil, "OVERLAY", "GameFontHighlight")); p.guild:SetPoint("TOPLEFT", p.reag, "BOTTOMLEFT", 0, -6)
  b1:SetPoint("TOPLEFT", p.guild, "BOTTOMLEFT", 0, -16)
  local b2 = button(p, "Équipement seulement", 160, function() ns:ScanAH(); C_Timer.After(0.2, function() refresh(true) end) end,
    "Objets équipables à ton niveau : améliorations et budget.")
  b2:SetPoint("LEFT", b1, "RIGHT", 8, 0)
  local b3 = button(p, "Composants seulement", 160, function() ns:ScanReagentPrices(); C_Timer.After(0.2, function() refresh(true) end) end,
    "Une recherche par composant de tes recettes (sans prix marchand), au rythme autorisé par le jeu.")
  b3:SetPoint("LEFT", b2, "RIGHT", 8, 0)
  local b4 = button(p, "Ouvrir dans l'addon", 150, function() ns:ShowHub("ah") end, "Page Hôtel des ventes de l'addon : améliorations, budget, marchand ou HV.")
  b4:SetPoint("LEFT", b3, "RIGHT", 8, 0)
  p.buttons = { b1, b2, b3 }
  p.status = ns.TrFS(p:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")); p.status:SetPoint("TOPLEFT", b1, "BOTTOMLEFT", 0, -12)
  local ph = ns.TrFS(p:CreateFontString(nil, "OVERLAY", "GameFontNormal")); ph:SetPoint("TOPLEFT", p.status, "BOTTOMLEFT", 0, -16); ph:SetText("Aperçu")
  p.preview = ns.TrFS(p:CreateFontString(nil, "OVERLAY", "GameFontHighlight")); p.preview:SetPoint("TOPLEFT", ph, "BOTTOMLEFT", 0, -6)
  p.preview:SetWidth(620); p.preview:SetJustifyH("LEFT"); p.preview:SetSpacing(4)
  local close = CreateFrame("Button", nil, p, "UIPanelCloseButton"); close:SetPoint("TOPRIGHT", -2, -2)
  close:SetScript("OnClick", function() showPanel(false) end)
  p:Hide()
  panel = p
  -- Un onglet de Blizzard choisi : le panneau se range
  if hooksecurefunc and AuctionHouseFrame and AuctionHouseFrame.SetDisplayMode then hooksecurefunc(AuctionHouseFrame, "SetDisplayMode", function() showPanel(false) end) end
  if hooksecurefunc and AuctionFrameTab_OnClick then hooksecurefunc("AuctionFrameTab_OnClick", function() showPanel(false) end) end
  -- Mise à jour de l'affichage pendant les scans
  C_Timer.NewTicker(1, function() if panel:IsShown() then refresh() end end)
end

-- Ouverture de l'hôtel des ventes : mise à jour seule si la dernière date de plus d'une heure (option)
-- Jamais de scan automatique (demande du joueur) : uniquement les boutons « Scanner » / « Tout mettre à jour »
function ns:AHOnOpen()
  do return end
  local gt = (ns:AHData().t or 0)
  if time() - gt < AUTO_EVERY then return end
  C_Timer.After(1.5, function()
    if ns:IsAHOpen() and not (InCombatLockdown and InCombatLockdown()) then
      ns._ahAutoScan = true
      ns:AHUpdateAll()
    end
  end)
end
end)
