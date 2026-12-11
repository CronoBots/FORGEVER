local ADDON, ns = ...

-- Réglages : une seule page, dans la fenêtre de l'addon (Confort.lua, HubConfort.lua). Ici : ce qui suit un changement, et
-- la ligne « FORGEVER » d'Échap › Options › AddOns, qui mène à cette page.
function ns.OptionsChanged()
  ns:InvalidateCaches()
  if ns.UpdateAHTab then pcall(ns.UpdateAHTab, ns) end
  -- Partage de ta fiche changé : publiée de nouveau, ou retirée chez les autres membres
  if ns.GuildRecordShareChanged then pcall(ns.GuildRecordShareChanged, ns) end
  if ns.RefreshUI then ns:RefreshUI() end
  if ns.UpdateBagArrows then ns:UpdateBagArrows() end
  if ns.UpdateCharacterSheet then ns:UpdateCharacterSheet() end
  if ns.UpdateMinimapButton then ns:UpdateMinimapButton() end
  if ns._GuildMapPinsRefresh then pcall(ns._GuildMapPinsRefresh) end
  if ns._GuildMapSend then pcall(ns._GuildMapSend) end
end

function ns:InitOptions()
  local panel = CreateFrame("Frame")
  panel:Hide() -- créé affiché, son premier OnShow pourrait ne pas venir
  panel.name = "FORGEVER"
  -- Rempli à la première ouverture seulement
  panel.open = false
  panel:SetScript("OnShow", function(self)
    if self.open then return end
    local title = ns.TrFS(self:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge"))
    title:SetPoint("TOPLEFT", 16, -16)
    title:SetText("FORGEVER")
    local sub = ns.TrFS(self:CreateFontString(nil, "OVERLAY", "GameFontHighlight"))
    sub:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -10); sub:SetWidth(560); sub:SetJustifyH("LEFT")
    sub:SetText("Tous les réglages sont dans la fenêtre FORGEVER. Tu les retrouves aussi avec la roue, à droite de son menu, ou d'un clic droit sur son bouton de la minicarte.")
    local b = CreateFrame("Button", nil, self, "UIPanelButtonTemplate")
    b:SetSize(220, 26); b:SetPoint("TOPLEFT", sub, "BOTTOMLEFT", 0, -16)
    b:SetText(ns.Tr("Ouvrir les réglages"))
    b:SetScript("OnClick", function() ns:OpenOptions() end)
    self.open = b
  end)
  if Settings and Settings.RegisterCanvasLayoutCategory and Settings.RegisterAddOnCategory then
    local ok, cat = pcall(Settings.RegisterCanvasLayoutCategory, panel, panel.name)
    if ok and cat then
      pcall(Settings.RegisterAddOnCategory, cat)
      self.settingsCategory = cat
    end
  elseif InterfaceOptions_AddCategory then
    pcall(InterfaceOptions_AddCategory, panel)
  end
  self.optionsPanel = panel
end

-- side : « perso » ou « guild » (réglages de cette partie de l'addon) ; sans précision, la partie affichée.
-- Settings.OpenToCategory est une action protégée dans WoW Forever : l'appeler depuis un addon déclenche « Action
-- bloquée » (OpenSettingsPanel), on ne l'utilise donc jamais.
function ns:OpenOptions(side)
  self:ShowHub((side == "perso" or side == "guild") and ("settings:" .. side) or "settings")
end
