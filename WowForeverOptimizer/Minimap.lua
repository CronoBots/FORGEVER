local ADDON, ns = ...

-- Bouton de la minimap (sans bibliothèque externe) : clic gauche = fenêtre, clic droit = options,
-- Maj + clic = analyse dans le chat. Se déplace autour de la minimap en le faisant glisser.

local RADIUS_PAD = 10
-- Logo de l'addon : Media\logo.tga, 64 × 64, rond (fond transparent)
ns.LOGO = "Interface\\AddOns\\WowForeverOptimizer\\Media\\logo"

local function place(button)
  local angle = math.rad(ns.db.minimap.angle or 210)
  local r = (Minimap:GetWidth() / 2) + RADIUS_PAD
  button:ClearAllPoints()
  button:SetPoint("CENTER", Minimap, "CENTER", math.cos(angle) * r, math.sin(angle) * r)
end

local function onUpdate(button)
  local mx, my = Minimap:GetCenter()
  local scale = Minimap:GetEffectiveScale()
  local cx, cy = GetCursorPosition()
  cx, cy = cx / scale, cy / scale
  ns.db.minimap.angle = math.deg(math.atan2 and math.atan2(cy - my, cx - mx) or math.atan(cy - my, cx - mx))
  place(button)
end

function ns:InitMinimap()
  self.db.minimap = self.db.minimap or { angle = 210 }
  if not Minimap or self.minimapButton then return end
  local b = CreateFrame("Button", "WFOMinimapButton", Minimap)
  b:SetSize(31, 31)
  b:SetFrameStrata("MEDIUM")
  b:SetFrameLevel(8)
  b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  b:RegisterForDrag("LeftButton")
  b:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")

  -- Logo du projet (le même que sur CurseForge), déjà rond : il remplit l'anneau sans coins qui dépassent
  local icon = b:CreateTexture(nil, "BACKGROUND")
  icon:SetTexture(ns.LOGO)
  icon:SetSize(21, 21)
  icon:SetPoint("CENTER", 0, 1)
  b.icon = icon
  local border = b:CreateTexture(nil, "OVERLAY")
  border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
  border:SetSize(53, 53)
  border:SetPoint("TOPLEFT")

  b:SetScript("OnClick", function(_, button)
    if button == "RightButton" then ns:OpenOptions()
    elseif IsShiftKeyDown and IsShiftKeyDown() then SlashCmdList.WFOPTIMIZER("chercher")
    elseif IsControlKeyDown and IsControlKeyDown() then ns:ShowGuide()
    else ns:ToggleHub() end
  end)
  b:SetScript("OnDragStart", function(self) self:SetScript("OnUpdate", onUpdate) end)
  b:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
  b:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    ns.TrAdd(GameTooltip, "|cff33ccffForever|r Optimizer")
    local profile = ns:GetProfile()
    ns.TrAdd(GameTooltip, profile.name, 1, 1, 1)
    local ok, ilvl = pcall(ns.AverageItemLevel, ns)
    if ok then ns.TrAdd(GameTooltip, string.format("iLvl moyen %.1f", ilvl), 0.8, 0.8, 0.8) end
    local ok2, best = pcall(ns.BestInGame, ns, 1)
    if ok2 then
      local n = 0
      for _, r in ipairs(best) do if r.list[1] then n = n + 1 end end
      ns.TrAdd(GameTooltip, n > 0 and (n .. " emplacement(s) à améliorer en jeu") or "Meilleur équipement disponible porté", 0.2, 1, 0.2)
    end
    ns.TrAdd(GameTooltip, " ")
    ns.TrAdd(GameTooltip, "Clic gauche : fenêtre de l'optimiseur", 1, 0.82, 0)
    ns.TrAdd(GameTooltip, "Maj + clic : améliorations dans le chat", 1, 0.82, 0)
    ns.TrAdd(GameTooltip, "Ctrl + clic : guide (donjons, quêtes, réputations…)", 1, 0.82, 0)
    ns.TrAdd(GameTooltip, "Clic droit : options · glisser : déplacer", 1, 0.82, 0)
    GameTooltip:Show()
  end)
  b:SetScript("OnLeave", function() GameTooltip:Hide() end)
  self.minimapButton = b
  place(b)
  self:UpdateMinimapButton()
end

function ns:UpdateMinimapButton()
  if not self.minimapButton then return end
  if self:Opt("minimap") then self.minimapButton:Show() else self.minimapButton:Hide() end
end
