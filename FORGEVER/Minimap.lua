local ADDON, ns = ...

-- Bouton de la minimap (sans bibliothèque externe) : un seul depuis le 19/12/2026, le logo FORGEVER (le F sur le globe,
-- demandé le 19/12/2026 : « icône de minimap avec nouveau logo »). Il se déplace autour de la minimap en le faisant
-- glisser. Clic = la fenêtre (dernière section vue), Maj + clic = améliorations dans le chat, Ctrl + clic = guide,
-- clic droit = réglages.

local RADIUS_PAD = 10
-- Logo de l'addon : Media\logo.tga, 64 × 64, médaillon FORGEVER (fond transparent) ; logo_big.tga (128) pour l'en-tête
ns.LOGO = "Interface\\AddOns\\" .. ADDON .. "\\Media\\logo"
ns.GUILD_ICON = "Interface\\Icons\\INV_Shirt_GuildTabard_01"

-- Icône du bouton : le logo (rond, fond transparent, lisible à 20 px), pour tout le monde
function ns.PersoMinimapIcon() return ns.LOGO, false end

-- Icône officielle de la classe du personnage (section du personnage dans la fenêtre, 19/12/2026 : « le logo du
-- personnage avec le logo de la classe ») ; classe inconnue ou icône absente du jeu : le logo
function ns.ClassIcon()
  local _, cls = UnitClass("player")
  if not (ns.isStr(cls) and cls ~= "") then return ns.LOGO end
  local path = "Interface\\Icons\\ClassIcon_" .. cls:sub(1, 1) .. cls:sub(2):lower()
  if GetFileIDFromPath then
    local ok, id = pcall(GetFileIDFromPath, path)
    if ok and not id then return ns.LOGO end
  end
  return path
end

local function place(button)
  local pos = ns.db[button.dbKey]
  local angle = math.rad(pos.angle or button.defAngle)
  local r = (Minimap:GetWidth() / 2) + RADIUS_PAD
  local x, y = math.cos(angle) * r, math.sin(angle) * r
  -- Minicarte carrée (Confort, ConfortMinicarte.lua) : le bouton suit le bord du carré
  if ns.MinimapEdge then x, y = ns.MinimapEdge(x, y, r) end
  -- (bouton agrandi ou réduit : ses distances sont comptées à sa taille)
  local s = button.GetScale and tonumber(button:GetScale()) or 1
  if not s or s <= 0 then s = 1 end
  button:ClearAllPoints()
  button:SetPoint("CENTER", Minimap, "CENTER", x / s, y / s)
end
ns.PlaceMinimapButton = place

local function onUpdate(button)
  local mx, my = Minimap:GetCenter()
  local scale = Minimap:GetEffectiveScale()
  local cx, cy = GetCursorPosition()
  cx, cy = cx / scale, cy / scale
  ns.db[button.dbKey].angle = math.deg(math.atan2 and math.atan2(cy - my, cx - mx) or math.atan(cy - my, cx - mx))
  place(button)
end

-- Fenêtre ouverte du côté de la guilde (ses réglages compris) ?
local function onGuild()
  local h = WFOHubFrame
  return h and h:IsShown() and (h.page == "guild" or h.side == "guild")
end

-- Bouton de la minicarte : ouvre la fenêtre là où tu l'avais laissée (ou la referme)
function ns:ToggleHub()
  local h = WFOHubFrame
  if h and h:IsShown() then h:Hide() return end
  self:ShowHub()
end
-- Bouton personnage : ouvre la fenêtre sur la dernière page de « Mon personnage » (ou la referme si elle y est déjà)
function ns:ToggleHubPerso()
  local h = WFOHubFrame
  if h and h:IsShown() and not onGuild() then h:Hide() return end
  local last = h and h.lastPerso
  self:ShowHub(type(last) == "string" and last or "home")
end

-- Bouton guilde : ouvre l'espace guilde (dernier onglet vu), ou le referme s'il est déjà affiché
function ns:ToggleHubGuild()
  if onGuild() then WFOHubFrame:Hide() return end
  self:ShowHub("guild")
end

local function makeButton(name, dbKey, defAngle, icon, square)
  local b = CreateFrame("Button", name, Minimap)
  b.dbKey, b.defAngle = dbKey, defAngle
  -- Logo : le médaillon entier, sans l'anneau du jeu (il en a déjà un), à la taille des boutons voisins (19/12/2026 :
  -- « le logo est toujours dégueu » : dans l'anneau du jeu, il était tout petit, ou coupé)
  local medal = icon == ns.LOGO and not square
  b:SetSize(medal and 34 or 31, medal and 34 or 31)
  b:SetFrameStrata("MEDIUM")
  b:SetFrameLevel(8)
  b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  b:RegisterForDrag("LeftButton")
  local ic = b:CreateTexture(nil, "BACKGROUND")
  b.iconFile, b.medal = icon, medal
  ic:SetTexture(icon)
  b.icon = ic
  if medal then
    ic:SetAllPoints()
    local hl = b:CreateTexture(nil, "HIGHLIGHT"); hl:SetAllPoints(); hl:SetTexture(icon); hl:SetBlendMode("ADD"); hl:SetAlpha(0.3)
    b:SetScript("OnDragStart", function(self) self:SetScript("OnUpdate", onUpdate) end)
    b:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return b
  end
  b:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
  if square then
    -- Icône carrée du jeu : bords coupés et arrondie, pour tenir dans l'anneau comme le logo
    ic:SetSize(20, 20); ic:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    if b.CreateMaskTexture and ic.AddMaskTexture then
      pcall(function()
        local m = b:CreateMaskTexture()
        m:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
        m:SetAllPoints(ic); ic:AddMaskTexture(m)
      end)
    end
  else
    -- Logo : fond sombre rond du jeu derrière (comme les autres boutons de la minicarte), logo coupé en rond pour
    -- tenir dans l'anneau sans déborder
    local bg = b:CreateTexture(nil, "BACKGROUND", nil, -1)
    bg:SetTexture("Interface\\Minimap\\UI-Minimap-Background"); bg:SetSize(22, 22); bg:SetPoint("CENTER", 0, 1)
    ic:SetSize(22, 22)
    if b.CreateMaskTexture and ic.AddMaskTexture then
      pcall(function()
        local m = b:CreateMaskTexture()
        m:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
        m:SetAllPoints(ic); ic:AddMaskTexture(m)
      end)
    end
  end
  ic:SetPoint("CENTER", 0, 1)
  b.icon = ic
  local border = b:CreateTexture(nil, "OVERLAY")
  border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
  border:SetSize(53, 53)
  border:SetPoint("TOPLEFT")
  b:SetScript("OnDragStart", function(self) self:SetScript("OnUpdate", onUpdate) end)
  b:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
  b:SetScript("OnLeave", function() GameTooltip:Hide() end)
  return b
end
ns.MakeMinimapButton = makeButton -- (bouton de la barre des addons, ConfortMinicarte.lua)

function ns:InitMinimap()
  self.db.minimap = self.db.minimap or { angle = 210 }
  -- Bouton guilde : juste à côté du bouton personnage au départ (30° plus bas), déplaçable à part
  self.db.minimapGuild = self.db.minimapGuild or { angle = (self.db.minimap.angle or 210) + 30 }
  if not Minimap or self.minimapButton then return end

  -- Un seul bouton (demandé le 19/12/2026 : « un seul bouton sur la minicarte ») : il ouvre la fenêtre sur la dernière
  -- section vue (Personnage, Guilde, Hauts faits), clic droit les réglages
  local icon, square = ns.PersoMinimapIcon()
  local b = makeButton("WFOMinimapButton", "minimap", 210, icon, square)
  b:SetScript("OnClick", function(_, button)
    -- (Maj + clic droit : ta liste de courses)
    if button == "RightButton" and IsShiftKeyDown and IsShiftKeyDown() and ns.OpenCraftList then ns:OpenCraftList()
    elseif button == "RightButton" then ns:OpenOptions()
    elseif IsShiftKeyDown and IsShiftKeyDown() and not (ns.GuildOnlyMode and ns.GuildOnlyMode()) then SlashCmdList.WFOPTIMIZER("chercher")
    elseif IsControlKeyDown and IsControlKeyDown() then ns:ShowGuide()
    elseif IsAltKeyDown and IsAltKeyDown() and ns.PlanGuideToggle then ns:PlanGuideToggle() -- (ton guide de métier, PlanGuide.lua)
    else ns:ToggleHub() end
  end)
  b:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    ns.TrAdd(GameTooltip, "|cff33ccffFORGEVER|r")
    local guildOnly = ns.GuildOnlyMode and ns.GuildOnlyMode()
    if not guildOnly then
      local profile = ns:GetProfile()
      ns.TrAdd(GameTooltip, profile.name, 1, 1, 1)
      local ok, ilvl = pcall(ns.AverageItemLevel, ns)
      if ok then ns.TrAdd(GameTooltip, string.format("iLvl moyen %.1f", ilvl), 0.8, 0.8, 0.8) end
      local ok2, best = pcall(ns.BestInGame, ns, 1)
      if ok2 then
        local n = 0
        for _, r in ipairs(best) do if r.list[1] then n = n + 1 end end
        ns.TrAdd(GameTooltip, n > 0 and (ns.N(n, "emplacement à améliorer en jeu", "emplacements à améliorer en jeu")) or "Meilleur équipement disponible porté", 0.2, 1, 0.2)
      end
    end
    if ns.GuildSpaceLoaded and ns.GuildSpaceLoaded() then
      local okG, gname = pcall(GetGuildInfo, "player")
      local okN, total, online = pcall(GetNumGuildMembers)
      if okG and ns.isStr(gname) then
        ns.TrAdd(GameTooltip, gname .. ((okN and ns.isNum(total) and total > 0 and ns.isNum(online)) and ("  ·  " .. string.format(ns.Tr("%d en ligne sur %d membres"), online, total)) or ""), 0.55, 0.85, 1)
      end
    end
    ns.TrAdd(GameTooltip, " ")
    ns.TrAdd(GameTooltip, "Clic gauche : la fenêtre FORGEVER", 1, 0.82, 0)
    if not guildOnly then ns.TrAdd(GameTooltip, "Maj + clic : améliorations dans le chat", 1, 0.82, 0) end
    ns.TrAdd(GameTooltip, "Ctrl + clic : guide (donjons, quêtes, réputations…)", 1, 0.82, 0)
    if ns.PlanGuideToggle then ns.TrAdd(GameTooltip, "Alt + clic : ton guide de métier", 1, 0.82, 0) end
    ns.TrAdd(GameTooltip, "Clic droit : réglages · glisser : déplacer", 1, 0.82, 0)
    ns.TrAdd(GameTooltip, "Maj + clic droit : ta liste de courses", 1, 0.82, 0)
    GameTooltip:Show()
  end)
  self.minimapButton = b
  place(b)
  self:UpdateMinimapButton()
end

-- Chaque bouton : son dossier chargé et son réglage coché
function ns:UpdateMinimapButton()
  if self.minimapButton then self.minimapButton:SetShown(self:Opt("minimap") and true or false) end
  -- Réglages › Minicarte : taille des boutons de FORGEVER
  local s = (self.Confort and tonumber(self:Confort("minimapSize")) or 100) / 100
  for _, b in ipairs({ self.minimapButton, self.minimapGuildButton }) do if b and b.SetScale then b:SetScale(s); place(b) end end
end
