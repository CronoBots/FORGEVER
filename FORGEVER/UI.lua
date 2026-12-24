local ADDON, ns = ...
-- Partie « Mon personnage » : exécutée au démarrage seulement si le choix d'utilisation la comprend (Modules.lua)
ns.DeferModule("perso", function()

local main, weightsFrame

local function MakeButton(parent, text, width, onClick)
  local b = ns.TrFS(CreateFrame("Button", nil, parent, "UIPanelButtonTemplate"))
  b:SetSize(width, 24)
  b:SetText(text)
  b:SetScript("OnClick", onClick)
  if ns.Theme and ns.Theme.button then ns.Theme.button(b) end
  return b
end

local function MakeWindow(name, w, h, title)
  local f = CreateFrame("Frame", name, UIParent, "BasicFrameTemplateWithInset")
  f:SetSize(w, h)
  f:SetPoint("CENTER")
  f:SetFrameStrata("HIGH")
  f:SetMovable(true)
  f:EnableMouse(true)
  f:RegisterForDrag("LeftButton")
  f:SetScript("OnDragStart", f.StartMoving)
  f:SetScript("OnDragStop", f.StopMovingOrSizing)
  f:SetClampedToScreen(true)
  f:Hide()
  tinsert(UISpecialFrames, name)
  local t = ns.TrFS(f.TitleText or f:CreateFontString(nil, "OVERLAY", "GameFontHighlight"))
  if not f.TitleText then t:SetPoint("TOP", 0, -5) end
  t:SetText(title)
  if ns.Theme and ns.Theme.window then ns.Theme.window(f, t) end -- (style Battle.net)
  return f
end

---------------------------------------------------------------------------
-- Fenêtre principale
---------------------------------------------------------------------------
local function CreateMain()
  local f = MakeWindow("WFOMainFrame", 500, 560, "FORGEVER")

  local label = ns.TrFS(f:CreateFontString(nil, "OVERLAY", "GameFontNormal"))
  label:SetPoint("TOPLEFT", 18, -38)
  label:SetText("Profil :")

  local dd
  local ok = pcall(function() dd = CreateFrame("DropdownButton", nil, f, "WowStyle1DropdownTemplate") end)
  if ok and dd and dd.SetupMenu then
    dd:SetPoint("LEFT", label, "RIGHT", 10, 0)
    dd:SetWidth(260)
    dd:SetupMenu(function(_, root)
      local _, class = UnitClass("player")
      root:CreateRadio("Auto-détection",
        function() return not ns:HasOverride() end,
        function() ns:SetOverride(nil) end)
      for _, key in ipairs(ns.PROFILE_ORDER) do
        local p = ns.PROFILES[key]
        if p.class == class or p.class == nil then
          root:CreateRadio(p.name,
            function(k) return ns:HasOverride() and ns:GetProfileKey() == k end,
            function(k) ns:SetOverride(k) end,
            key)
        end
      end
    end)
  else
    dd = MakeButton(f, "", 260, function() ns:CycleProfile() end)
    dd:SetPoint("LEFT", label, "RIGHT", 10, 0)
    dd.isFallback = true
  end
  f.dd = dd

  local status = ns.TrFS(f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"))
  status:SetPoint("TOPLEFT", 18, -66)
  status:SetWidth(460)
  status:SetJustifyH("LEFT")
  f.status = status

  local b1 = MakeButton(f, "Analyser mes sacs", 150, function() ns:ShowReport() end)
  b1:SetPoint("TOPLEFT", 16, -136)
  local b2 = MakeButton(f, "Équiper le meilleur", 150, function() ns:EquipBest() end)
  b2:SetPoint("LEFT", b1, "RIGHT", 6, 0)
  local b3 = MakeButton(f, "Poids des stats", 150, function() ns:ToggleWeights() end)
  b3:SetPoint("LEFT", b2, "RIGHT", 6, 0)

  local b5 = MakeButton(f, "Options", 80, function() ns:OpenOptions() end)
  b5:SetPoint("TOPRIGHT", -16, -164)
  local b6 = MakeButton(f, "Guide", 70, function() ns:ShowGuide() end)
  b6:SetPoint("RIGHT", b5, "LEFT", -6, 0)

  local cb = CreateFrame("CheckButton", nil, f, "UICheckButtonTemplate")
  cb:SetPoint("TOPLEFT", 14, -164)
  cb:SetSize(24, 24)
  local cbText = ns.TrFS(cb.Text or cb:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"))
  if not cb.Text then cbText:SetPoint("LEFT", cb, "RIGHT", 2, 0) end
  cbText:SetText("Afficher le score dans les infobulles")
  cb:SetScript("OnClick", function(self) ns.opts.tooltip = self:GetChecked() and true or false end)
  f.tooltipCheck = cb

  local sf = CreateFrame("ScrollFrame", nil, f, "UIPanelScrollFrameTemplate")
  sf:SetPoint("TOPLEFT", 16, -196)
  sf:SetPoint("BOTTOMRIGHT", -34, 14)
  local content = CreateFrame("Frame", nil, sf)
  content:SetSize(440, 10)
  sf:SetScrollChild(content)
  local text = ns.TrFS(content:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"))
  text:SetPoint("TOPLEFT", 2, -2)
  text:SetWidth(436)
  text:SetJustifyH("LEFT")
  text:SetJustifyV("TOP")
  text:SetSpacing(3)
  f.resultText, f.content = text, content

  f:SetScript("OnShow", function() ns:RefreshUI() end)
  return f
end

function ns:SetResult(str)
  if not main then return end
  main.resultText:SetText(str)
  main.content:SetHeight(main.resultText:GetStringHeight() + 10)
end

function ns:ShowReport()
  if not main then main = CreateMain() end
  if not main:IsShown() then main:Show() return end -- l'affichage lance l'analyse
  local ok, report = pcall(self.BuildReport, self)
  if ok then
    self:SetResult(report)
  else
    self:SetResult("|cffff4040Erreur pendant l'analyse :|r " .. tostring(report))
  end
end

function ns:CycleProfile()
  local _, class = UnitClass("player")
  local list = {}
  for _, key in ipairs(ns.PROFILE_ORDER) do
    if ns.PROFILES[key].class == class then list[#list + 1] = key end
  end
  local cur = self:HasOverride() and self:GetProfileKey() or nil
  local nextKey
  if not cur then nextKey = list[1]
  else
    for i, k in ipairs(list) do if k == cur then nextKey = list[i + 1] end end
  end
  self:SetOverride(nextKey) -- nil = retour à l'auto-détection
end

function ns:RefreshUI()
  if main and main:IsShown() then
    if not main.dd then return end
    local profile, key = self:GetProfile()
    local auto = not self:HasOverride()
    if main.dd.isFallback then
      main.dd:SetText(auto and ("Auto : " .. profile.name) or profile.name)
    elseif main.dd.GenerateMenu then
      main.dd:GenerateMenu()
    end

    local lines = {}
    local _, custom = self:GetWeights(key)
    lines[#lines + 1] = string.format("Spé utilisée : |cffffffff%s|r%s%s", profile.name,
      auto and " |cffaaaaaa(détectée)|r" or " |cffaaaaaa(choisie)|r",
      custom and "  |cffffd100poids perso|r" or "")
    if profile.hit then
      local _, pct = self:GetCurrentHit(profile.hit)
      local cap = self.db.caps[profile.hit] or 0
      local color = pct >= cap and "00ff00" or "ffd100"
      lines[#lines + 1] = string.format("Toucher : |cff%s%.1f %%|r / plafond %.0f %% (%s)", color, pct, cap,
        profile.hit == "spell" and "sorts" or (profile.hit == "ranged" and "distance" or "mêlée"))
    end
    local expCap = self:ExpCap(profile, (self:GetWeights(key)))
    if expCap then
      local _, pct = self:GetCurrentExp()
      lines[#lines + 1] = string.format(ns.FrEn("Expertise : |cff%s%.1f %%|r / objectif %s %%", "Expertise: |cff%s%.1f%%|r / goal %s%%"),
        pct >= expCap and "00ff00" or "ffd100", pct, (tostring(expCap):gsub("%.", ns.FrEn(",", "."))))
    end
    local m = {}
    for _, s in ipairs({ "HIT", "CRIT" }) do
      local r = self:RatingPerPercent(s)
      m[#m + 1] = string.format("%s %.1f = 1 %%%s", s == "HIT" and "toucher" or "crit", r, self.measured[s] and "" or "*")
    end
    local miss = #self:MissingEnchants()
    lines[#lines + 1] = string.format("iLvl moyen : |cffffffff%.1f|r%s", self:AverageItemLevel(),
      miss > 0 and ("  ·  |cffff4040" .. ns.N(miss, "emplacement sans enchantement, renfort, arcanum ni lunette", "emplacements sans enchantement, renfort, arcanum ni lunette") .. "|r") or "  ·  |cff00ff00rien ne manque (enchantements, renforts, lunette)|r")
    lines[#lines + 1] = "|cffaaaaaaConversion : " .. table.concat(m, ", ") .. "  (* = valeur par défaut)|r"
    lines[#lines + 1] = "|cffaaaaaaPoids : " .. (custom and "personnalisés" or ns.WEIGHTS_SOURCE) .. "|r"
    main.status:SetText(table.concat(lines, "\n"))
    main.tooltipCheck:SetChecked(self.opts.tooltip)
    -- L'analyse se met à jour toute seule (équipement, sacs, spé, noms d'objets reçus du serveur)
    local ok, report = pcall(self.BuildReport, self)
    self:SetResult(ok and report or ("|cffff4040Erreur pendant l'analyse :|r " .. tostring(report)))
  end
  if weightsFrame and weightsFrame:IsShown() then self:FillWeights() end
end

function ns:IsMainShown() return main and main:IsShown() end

function ns:ToggleMain()
  if not main then main = CreateMain() end
  if main:IsShown() then main:Hide() else main:Show() end
end

---------------------------------------------------------------------------
-- Éditeur de poids
---------------------------------------------------------------------------
local function CreateWeights()
  -- Deux colonnes : sur une seule, les dernières stats passaient sous les boutons et hors de la fenêtre
  local rows = math.ceil(#ns.STAT_ORDER / 2)
  local f = MakeWindow("WFOWeightsFrame", 620, 80 + rows * 23 + 52, "Poids des stats")
  f.boxes = {}

  local hint = ns.TrFS(f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"))
  hint:SetPoint("TOPLEFT", 16, -32)
  hint:SetWidth(580)
  hint:SetJustifyH("LEFT")
  f.hint = hint

  for i, stat in ipairs(ns.STAT_ORDER) do
    local x, y = 20 + (i > rows and 300 or 0), -80 - ((i - 1) % rows) * 23
    local l = ns.TrFS(f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"))
    l:SetPoint("TOPLEFT", x, y - 4)
    l:SetText(ns.STAT_LABELS[stat])
    local eb = CreateFrame("EditBox", nil, f, "InputBoxTemplate")
    eb:SetSize(70, 20)
    eb:SetPoint("TOPLEFT", x + 200, y)
    eb:SetAutoFocus(false)
    eb:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    eb:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    f.boxes[stat] = eb
  end

  -- Poids tapés dans les cases
  local function typed()
    local t = {}
    for stat, eb in pairs(f.boxes) do
      local v = tonumber((eb:GetText():gsub(",", ".")))
      if v and v ~= 0 then t[stat] = v end
    end
    return t
  end
  local save = MakeButton(f, "Enregistrer", 100, function()
    local key = ns:GetProfileKey()
    local t = typed()
    ns:SetWeights(key, t)
    ns.Notice("Poids enregistrés pour " .. ns.PROFILES[key].name .. ".")
    ns:RefreshUI()
  end)
  save:SetPoint("BOTTOMLEFT", 16, 14)

  local reset = MakeButton(f, "Par défaut", 100, function()
    local key = ns:GetProfileKey()
    ns:ResetWeights(key)
    ns.Notice("Poids par défaut rétablis pour " .. ns.PROFILES[key].name .. ".")
    ns:RefreshUI()
  end)
  reset:SetPoint("LEFT", save, "RIGHT", 6, 0)

  local close = MakeButton(f, "Fermer", 90, function() f:Hide() end)
  close:SetPoint("LEFT", reset, "RIGHT", 6, 0)

  -- Poids gardés sous un nom (tous tes personnages) : pour passer d'un jeu de poids à l'autre
  local keep = MakeButton(f, "Garder sous un nom…", 150, function()
    ns.Ask{ text = "Nom de ces poids :", edit = "", max = 30, accept = "Garder", cancel = "Annuler",
      onAccept = function(name) if ns:KeepWeights(name, typed()) then ns.Notice(ns.FrEn("Poids « " .. name .. " » gardés.", "Weights “" .. name .. "” kept.")) end end }
  end)
  keep:SetPoint("LEFT", close, "RIGHT", 18, 0)
  local load = MakeButton(f, "Reprendre…", 110, function(self) ns:WeightProfileMenu(self) end)
  load:SetPoint("LEFT", keep, "RIGHT", 6, 0)

  f:SetScript("OnShow", function() ns:FillWeights() end)
  return f
end

function ns:FillWeights()
  if not weightsFrame then return end
  local profile, key = self:GetProfile()
  local w = self:GetWeights(key)
  weightsFrame.hint:SetText("Profil : |cffffffff" .. profile.name ..
    "|r\nStat de référence = 1 (PA, PA distance, puissance des sorts ou soins).\nToucher, critique, hâte, expertise : valeur de 1 %.")
  for stat, eb in pairs(weightsFrame.boxes) do
    local v = w[stat]
    eb:SetText(v and tostring(v) or "0")
    eb:SetCursorPosition(0)
  end
end

-- Poids gardés sous un nom : { [nom] = { w = poids, class = classe, t = date } }, communs à tous tes personnages
function ns:WeightProfiles()
  if not self.db then return {} end
  self.db.weightProfiles = type(self.db.weightProfiles) == "table" and self.db.weightProfiles or {}
  return self.db.weightProfiles
end
function ns:KeepWeights(name, w)
  name = tostring(name or ""):gsub("^%s+", ""):gsub("%s+$", "")
  if name == "" or type(w) ~= "table" or not next(w) then return false end
  local copy = {}
  for k, v in pairs(w) do copy[k] = v end
  self:WeightProfiles()[name] = { w = copy, class = self:PlayerInfo().class, t = time() }
  return true
end
function ns:UseWeightProfile(name)
  local p = self:WeightProfiles()[name]
  if not p then return false end
  local key, copy = self:GetProfileKey(), {}
  for k, v in pairs(p.w) do copy[k] = v end
  self:SetWeights(key, copy)
  ns.Notice(ns.FrEn("Poids « " .. name .. " » repris pour " .. ns.PROFILES[key].name .. ".", "Weights “" .. name .. "” used for " .. ns.PROFILES[key].name .. "."))
  if self.RefreshUI then self:RefreshUI() end
  self:FillWeights()
  return true
end
function ns:WeightProfileMenu(anchor)
  local E = ns.HubEnv
  local names = {}
  for n in pairs(self:WeightProfiles()) do names[#names + 1] = n end
  table.sort(names)
  if #names == 0 then ns.Notice("Aucun poids gardé : « Garder sous un nom… » d'abord.") return end
  if not (E and E.openChoiceMenu) then return end
  local _, mine = UnitClass("player")
  local entries = { { header = "Reprendre pour ta spé" } }
  for _, n in ipairs(names) do
    local p = self:WeightProfiles()[n]
    local other = p.class and p.class ~= mine and ((LOCALIZED_CLASS_NAMES_MALE or {})[p.class] or p.class)
    entries[#entries + 1] = { "use:" .. n, n .. (other and ("  |cff9a9a9a" .. other .. "|r") or "") }
  end
  entries[#entries + 1] = { header = "Oublier" }
  for _, n in ipairs(names) do entries[#entries + 1] = { "drop:" .. n, n } end
  E.openChoiceMenu(anchor, entries, function(v)
    local what, n = v:match("^(%a+):(.+)$")
    if what == "use" then ns:UseWeightProfile(n)
    elseif what == "drop" then ns:WeightProfiles()[n] = nil; ns.Notice(ns.FrEn("Poids « " .. n .. " » oubliés.", "Weights “" .. n .. "” forgotten.")) end
  end)
end

function ns:ToggleWeights()
  if not weightsFrame then weightsFrame = CreateWeights() end
  if weightsFrame:IsShown() then weightsFrame:Hide() else weightsFrame:Show() end
end
end)
