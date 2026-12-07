local ADDON, ns = ...

-- Panneau d'options (Échap > Options > AddOns) et fenêtre de secours
local LABELS = {
  { "tooltip", "Score dans les infobulles des objets" },
  { "tooltipSpecs", "Infobulle : afficher aussi le rang pour les autres spécialisations de ta classe" },
  { "bagArrows", "Flèche verte sur les améliorations dans les sacs" },
  { "charSheet", "Fiche du personnage : niveau d'objet et enchantements manquants" },
  { "questReward", "Conseiller la meilleure récompense de quête" },
  { "lootAlert", "Alerte quand tu ramasses une amélioration" },
  { "lootSound", "Son avec l'alerte" },
  { "autoEquip", "Équiper tout seul les améliorations déjà liées (hors combat)" },
  { "rollAdvice", "Conseil aux jets de dés de butin de groupe (Besoin / pas une amélioration)" },
  { "minimap", "Bouton sur la minimap" },
  { "npcLoot", "Infobulle des PNJ et des boss : leur butin qui t'améliore" },
  { "instanceSummary", "En entrant dans un donjon ou un raid : améliorations boss par boss" },
  { "sellJunk", "Marchand : vendre automatiquement les objets gris" },
  { "autoRecipes", "Guilde : lire mes recettes automatiquement à la connexion (une fois par jour)" },
  { "trainerAlert", "Maître de classe : rappel des sorts à apprendre en gagnant un niveau" },
  { "autoRepair", "Marchand : réparer automatiquement (avec les fonds de la guilde si ton rang le permet)" },
  { "itemCounts", "Infobulle : combien tu en as sur chaque personnage et dans la banque de guilde" },
  { "rareAlert", "Monstres rares : alerte quand un rare apparaît (barres de nom, survol, cible, minimap)" },
  { "rareSound", "Monstres rares : son avec l'alerte" },
  { "rareMark", "Monstres rares : poser un crâne dessus (seul, chef ou assistant)" },
  { "rareShare", "Monstres rares : partager avec la guilde et recevoir ses alertes" },
  { "treasureAlert", "Trésors et coffres : message, son et point sur la carte quand la minimap en montre un" },
  { "manaAdjust", "Intelligence : valeur ajustée à ton usage réel du mana (chasseur, chaman amélioration…)" },
  { "petAlert", "Chasseur : rappel quand ton familier n'est pas content (à nourrir)" },
  { "tooltipRank", "Infobulle : rang de l'objet parmi tous les objets du jeu pour son emplacement (ta spé)" },
  { "ahAutoScan", "Hôtel des ventes : mettre à jour les prix seul à l'ouverture (une fois par heure au plus)" },
}

ns.OPTION_LABELS = LABELS
local function onChange()
  ns:InvalidateCaches()
  if ns.RefreshUI then ns:RefreshUI() end
  if ns.UpdateBagArrows then ns:UpdateBagArrows() end
  if ns.UpdateCharacterSheet then ns:UpdateCharacterSheet() end
  if ns.UpdateMinimapButton then ns:UpdateMinimapButton() end
end

ns.OptionsChanged = function() onChange() end

local function BuildPanel(parent)
  local title = parent:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
  title:SetPoint("TOPLEFT", 16, -16)
  title:SetText("Forever Optimizer")
  local sub = parent:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  sub:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -6)
  sub:SetText("Poids : " .. ns.WEIGHTS_SOURCE .. "  ·  " .. (ns.ITEMS_COUNT or 0) .. " objets du jeu intégrés")
  parent.checks = {}
  local y = -64
  for _, def in ipairs(LABELS) do
    local cb = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
    cb:SetPoint("TOPLEFT", 14, y)
    local t = cb.Text or cb:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    if not cb.Text then t:SetPoint("LEFT", cb, "RIGHT", 2, 0) end
    t:SetText(def[2])
    cb:SetScript("OnClick", function(self)
      ns.opts[def[1]] = self:GetChecked() and true or false
      onChange()
    end)
    parent.checks[def[1]] = cb
    y = y - 30
  end
  parent:SetScript("OnShow", function(self)
    for k, cb in pairs(self.checks) do cb:SetChecked(ns.opts[k]) end
  end)
end

function ns:InitOptions()
  local panel = CreateFrame("Frame")
  panel.name = "Forever Optimizer"
  BuildPanel(panel)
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

function ns:OpenOptions()
  -- Page « Réglages » de la fenêtre de l'addon. Settings.OpenToCategory est une action protégée dans WoW Forever :
  -- l'appeler depuis un addon déclenche « Action bloquée » (OpenSettingsPanel), on ne l'utilise donc jamais.
  if self.ShowHub then
    local ok = pcall(self.ShowHub, self, "settings")
    if ok then return end
  end
  -- Secours : fenêtre autonome
  if not self.optionsWindow then
    local f = CreateFrame("Frame", "WFOOptionsFrame", UIParent, "BasicFrameTemplateWithInset")
    f:Hide() -- créée cachée : le :Show() ci-dessous déclenche OnShow, qui coche les cases selon les options
    f:SetSize(620, 560)
    f:SetPoint("CENTER")
    f:SetFrameStrata("DIALOG")
    f:SetMovable(true); f:EnableMouse(true); f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving); f:SetScript("OnDragStop", f.StopMovingOrSizing)
    tinsert(UISpecialFrames, "WFOOptionsFrame")
    BuildPanel(f)
    self.optionsWindow = f
  end
  self.optionsWindow:Show()
end
