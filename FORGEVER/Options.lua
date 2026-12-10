local ADDON, ns = ...

-- Panneau d'options (Échap > Options > AddOns) et fenêtre de secours
-- { clé, libellé court, description d'une ligne }
local LABELS = {
  { "tooltip", "Score dans les infobulles", "Ton gain ou ta perte avec l'objet, comparé à ce que tu portes." },
  { "tooltipRank", "Rang de l'objet", "Sa place parmi tous les objets du jeu pour cet emplacement, pour ta spé." },
  { "tooltipSpecs", "Rang pour les autres spés", "Ajoute une ligne par spécialisation de ta classe." },
  { "tooltipBis", "BiS par classe et spé", "Pour quelles classes et spés l'objet est dans les 5 premiers d'avant raid, d'après 5 sources (guides et simulation)." },
  { "itemCounts", "Quantité sur tes personnages", "Combien tu en as sur chaque personnage et dans la banque de guilde." },
  { "npcLoot", "Butin des PNJ et des boss", "Au survol, leurs objets qui t'améliorent." },
  { "bagArrows", "Flèche sur les améliorations", "Flèche verte sur les objets de tes sacs qui t'améliorent." },
  { "setArrows", "Flèche bleue pour tes autres spés", "Dans tes sacs, sur un objet qui améliore l'équipement enregistré d'une autre spé." },
  { "setPrompt", "Proposer l'équipement de la spé", "Quand tu changes de spé, un bouton met son équipement en un clic." },
  { "charSheet", "Fiche du personnage enrichie", "Sur la fiche du jeu : une étoile sur tes meilleures pièces, et l'enchantement de chaque pièce à côté, en vert s'il est au top, en or s'il existe mieux, en rouge s'il en manque un." },
  { "autoEquip", "Équiper les améliorations liées", "Hors combat, équipe seul un objet déjà lié qui t'améliore." },
  { "manaAdjust", "Intelligence selon ton usage du mana", "Pour les classes qui utilisent peu de mana (chasseur, chaman amélioration…)." },
  { "questReward", "Meilleure récompense de quête", "Signale le choix qui t'améliore le plus, sinon le plus cher à revendre." },
  { "lootToast", "Objets reçus à l'écran", "Chaque objet que tu reçois s'affiche un instant à côté de ton personnage, avec son prix de revente." },
  { "lootAlert", "Alerte d'amélioration ramassée", "Message quand tu ramasses un objet qui t'améliore." },
  { "lootSound", "Son de l'alerte de butin", "Joue un son avec l'alerte." },
  { "rollAdvice", "Conseil aux jets de butin", "Besoin si c'est une amélioration, sinon cupidité ou passer." },
  { "dungeonWindow", "Ouvrir la fenêtre du donjon en entrant", "En donjon et en raid, une petite fenêtre avec les boss et le butin qui t'améliore (boss vaincus grisés). Décoché : elle ne s'ouvre que sur demande (/wfo donjon) ; les alertes avant un boss restent. Aussi : Maj + clic sur sa croix." },
  { "bossAlert", "Alerte avant un boss", "En ciblant un boss qui peut faire tomber une amélioration pour toi, un bandeau et un son avant le combat." },
  { "sellJunk", "Vendre les objets gris", "Chez le marchand, vend seul les objets de qualité médiocre." },
  { "ahTab", "Onglet dans l'hôtel des ventes", "L'onglet « FORGEVER » sous la fenêtre de l'hôtel des ventes du jeu (mise à jour des prix). La page Hôtel des ventes de l'addon reste disponible." },
  { "autoRepair", "Réparer automatiquement", "Chez le marchand, avec les fonds de la guilde si ton rang le permet." },
  { "trainerAlert", "Rappel des sorts à apprendre", "En gagnant un niveau, liste les sorts disponibles chez ton maître." },
  { "petAlert", "Rappel pour nourrir le familier", "Chasseur : prévient quand ton familier n'est pas content." },
  { "cdAlert", "Annonce des temps de recharge", "Message quand une transmutation, l'étoffe lunaire ou le tamis à sel est prêt." },
  { "updateNotes", "Nouveautés après une mise à jour", "À la première connexion après une mise à jour, une fenêtre montre ce qui est nouveau ou modifié, dans la langue de l'interface. /wfo notes la rouvre à tout moment." },
  { "fadeMoving", "Fenêtre transparente en déplacement", "Quand tu marches ou chevauches, la fenêtre de l'addon s'efface pour te laisser suivre le jeu, même avec la souris dessus. Elle reste pleine à l'arrêt, en vol de taxi, en zeppelin et en bateau." },
  { "specMessages", "Messages de spé dans la discussion", "« Spé détectée… » à la connexion et quand tes talents changent d'arbre. Ta spé reste détectée, sans message." },
  { "recordShare", "Partager ta fiche avec la guilde", "Équipement, métiers, talents et recettes de tes personnages, vus par les membres qui ont l'addon. Coupé : ta fiche est retirée chez eux ; tu vois toujours les leurs." },
  { "guildBankShare", "Partager la banque de guilde", "Son contenu et son historique, lus quand tu ouvres la banque, sont envoyés aux membres qui ont l'addon. Ce que lisent les autres te parvient dans tous les cas." },
  { "autoRecipes", "Partager tes recettes avec la guilde", "Lit tes recettes quand tu ouvres ta fenêtre de métier, et rappelle d'ouvrir celles pas encore lues." },
  { "mapShare", "Partager ta position avec la guilde", "Ta place sur la carte de la guilde (en donjon : son entrée). Sans partage, la guilde voit seulement ta zone, comme dans la liste de guilde du jeu." },
  { "ahShare", "Partager les prix de l'hôtel des ventes", "Les prix que tu lis à l'hôtel des ventes (« Scanner », « Prix des composants ») sont envoyés à la guilde. Ceux que lisent les autres membres te parviennent dans tous les cas : chacun a les prix les plus récents, même sans passer à l'hôtel des ventes." },
  { "mapPins", "Membres sur la carte du monde", "Les membres de la guilde en ligne, en points de la couleur de leur classe, sur la carte du jeu (touche M)." },
  { "minimap", "Bouton « Mon personnage » sur la minimap", "Icône de ta classe. Clic : ton personnage · clic droit : réglages." },
  { "minimapGuild", "Bouton « Guilde » sur la minimap", "Tabard de guilde. Clic : espace guilde · clic droit : réglages." },
  { "shareErrors", "Envoyer les erreurs au développeur", "Si l'addon rencontre une erreur, un court rapport technique part par le canal caché de la guilde (rien d'autre, rien de visible)." },
}

ns.OPTION_LABELS = LABELS
local function onChange()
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

ns.OptionsChanged = function() onChange() end

local function RefreshChecks(self)
  for k, cb in pairs(self.checks) do cb:SetChecked(ns.opts[k] and true or false) end
end

local function BuildPanel(parent)
  local title = ns.TrFS(parent:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge"))
  title:SetPoint("TOPLEFT", 16, -16)
  title:SetText("FORGEVER")
  local sub = ns.TrFS(parent:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"))
  sub:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -6)
  sub:SetText("Poids : " .. ns.WEIGHTS_SOURCE .. "  ·  " .. (ns.ITEMS_COUNT or 0) .. " objets du jeu intégrés")
  -- Liste défilante : toutes les cases ne tiennent pas dans le panneau du jeu
  local sf = CreateFrame("ScrollFrame", nil, parent, "UIPanelScrollFrameTemplate")
  sf:SetPoint("TOPLEFT", 8, -60)
  sf:SetPoint("BOTTOMRIGHT", -34, 12)
  local content = CreateFrame("Frame", nil, sf)
  content:SetSize(560, #LABELS * 30 + 8)
  sf:SetScrollChild(content)
  parent.checks = {}
  local y = -2
  for _, def in ipairs(LABELS) do
    local cb = CreateFrame("CheckButton", nil, content, "UICheckButtonTemplate")
    cb:SetPoint("TOPLEFT", 6, y)
    local t = ns.TrFS(cb.Text or cb:CreateFontString(nil, "OVERLAY", "GameFontHighlight"))
    if not cb.Text then t:SetPoint("LEFT", cb, "RIGHT", 2, 0) end
    t:SetText(def[2])
    cb:SetScript("OnClick", function(self)
      ns.opts[def[1]] = self:GetChecked() and true or false
      onChange()
    end)
    parent.checks[def[1]] = cb
    y = y - 30
  end
end

function ns:InitOptions()
  local panel = CreateFrame("Frame")
  panel:Hide() -- créé affiché, son premier OnShow pourrait ne pas venir
  panel.name = "FORGEVER"
  -- Cases créées à la première ouverture seulement
  local built = false
  panel:SetScript("OnShow", function(self)
    if not built then built = true; BuildPanel(self) end
    RefreshChecks(self)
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

-- side : « perso » ou « guild » (réglages de cette partie de l'addon) ; sans précision, la partie affichée
function ns:OpenOptions(side)
  -- Page « Réglages » de la fenêtre de l'addon. Settings.OpenToCategory est une action protégée dans WoW Forever :
  -- l'appeler depuis un addon déclenche « Action bloquée » (OpenSettingsPanel), on ne l'utilise donc jamais.
  if self.ShowHub then
    local ok = pcall(self.ShowHub, self, (side == "perso" or side == "guild") and ("settings:" .. side) or "settings")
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
    f:SetScript("OnShow", RefreshChecks)
    self.optionsWindow = f
  end
  self.optionsWindow:Show()
end
