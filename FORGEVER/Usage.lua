local ADDON, ns = ...

-- Choix d'utilisation : Tout, Mon personnage ou Guilde seulement. Demandé une fois (fenêtre de bienvenue),
-- modifiable dans Réglages. La partie qui n'est pas choisie n'est jamais exécutée (Modules.lua) ; un nouveau choix
-- s'applique au rechargement de l'interface. La base reste toujours active : elle calcule et partage les données
-- dont la guilde a besoin.

ns.USAGE_MODES = {
  { key = "all", label = "Tout", icon = "Interface\\Icons\\INV_Misc_Gear_01",
    desc = "L'addon complet : ton personnage et l'espace guilde.",
    points = { "Tout ce qui est dans « Mon personnage »", "Tout ce qui est dans « Guilde »", "Recommandé si tu ne sais pas encore" } },
  { key = "gear", label = "Mon personnage", icon = "Interface\\Icons\\INV_Chest_Plate06",
    desc = "Tout pour ton personnage, sans l'espace guilde.",
    points = { "Équipement, améliorations, talents, sorts", "Donjons et raids, harmonisations", "Métiers, hôtel des ventes, sacs, PvP", "Infobulles et alertes" } },
  { key = "guild", label = "Guilde seulement", icon = "Interface\\Icons\\INV_Shirt_GuildTabard_01",
    desc = "Uniquement l'espace guilde, rien d'autre à l'écran.",
    points = { "Membres, rerolls, rôles, équipement", "Sorties, inscriptions, accès", "Métiers, spécialités, recharges", "Effort de guilde, banque" } },
}

-- Options coupées par mode (celles des parties non chargées n'ont de toute façon plus d'effet)
local GEAR_ONLY_OFF = { "autoRecipes" }
local GUILD_ONLY_OFF = { "tooltip", "tooltipRank", "tooltipBis", "tooltipSpecs", "itemCounts", "npcLoot", "bagArrows", "setArrows", "setPrompt", "charSheet", "autoEquip",
  "manaAdjust", "questReward", "lootToast", "lootAlert", "lootSound", "rollAdvice", "dungeonWindow", "bossAlert", "sellJunk", "autoRepair",
  "trainerAlert", "petAlert", "ahTab", "specMessages" }

-- Mode de cette session : celui avec lequel les parties ont été lancées (un nouveau choix attend le rechargement)
function ns:UsageMode()
  local m = ns.SessionUsageMode and ns.SessionUsageMode()
  if m then return m end
  m = self.db and self.db.usageMode
  return (m == "gear" or m == "guild") and m or "all"
end
function ns:UsageLabel(mode)
  for _, m in ipairs(ns.USAGE_MODES) do if m.key == (mode or self:UsageMode()) then return m.label end end
  return "Base seule"
end

local function askReload(label)
  ns.Ask({ text = "|cff5cb0ffFORGEVER|r\n\n« " .. label .. " » est choisi.\nL'interface doit être rechargée pour l'appliquer.",
    accept = "Recharger maintenant", cancel = "Plus tard", onAccept = function() ReloadUI() end })
end
ns.AskReload = askReload

function ns:SetUsageMode(mode)
  if not self.db then return end
  local cur = self:UsageMode()
  local prev = self.db.usageMode
  self.db.usageMode = mode
  local opts = self.opts or {}
  -- Ce que l'ancien mode avait coupé revient à son réglage par défaut ; tes autres réglages ne bougent pas
  local prevOff = (prev == "guild" and GUILD_ONLY_OFF) or (prev == "gear" and GEAR_ONLY_OFF) or {}
  -- (pour qui avait l'addon avant la 3.10, le départ est l'ancien : ce qui était allumé)
  for _, k in ipairs(prevOff) do opts[k] = ns.StartsOn(k) or (ns.DEFAULT_OPTS or {})[k] end
  if mode == "guild" then for _, k in ipairs(GUILD_ONLY_OFF) do opts[k] = false end
  elseif mode == "gear" then for _, k in ipairs(GEAR_ONLY_OFF) do opts[k] = false end end
  -- Aides allumées d'office chez un nouveau joueur et qu'il n'a pas touchées : « Guilde seulement » les coupe aussi
  if self.db.startNew and type(self.db.confort) == "table" and (mode == "guild" or prev == "guild") then
    for _, k in ipairs(ns.START_ON) do
      if self.db.frozen310 and self.db.frozen310[k] then self.db.confort[k] = mode ~= "guild" end
    end
  end
  -- Espace guilde : son module (FORGEVER_Guilde) coché ou décoché avec lui, une seule chose à choisir
  local gInstalled, gOn, gLoaded = ns.ModuleState("FORGEVER_Guilde")
  local wantGuild = mode ~= "gear"
  if gInstalled and gOn ~= wantGuild then ns.SetModuleEnabled("FORGEVER_Guilde", wantGuild) end
  local guildChange = gInstalled and gLoaded ~= wantGuild
  if ns.OptionsChanged then pcall(ns.OptionsChanged) end
  if self.HideWelcome then self:HideWelcome() end
  -- Premier choix (fenêtre de bienvenue) : les réglages guidés suivent, une fois (Assistant.lua), après le
  -- rechargement s'il en faut un
  local first = prev == nil and self.welcomeOpen
  if first then self.db.setupGuideDue = true end
  if mode ~= cur or guildChange then
    askReload(self:UsageLabel(mode))
  else
    ns.Notice("Utilisation : " .. self:UsageLabel(mode) .. ". À changer quand tu veux dans Réglages.")
    if first and self.ShowSetupGuide and C_Timer then C_Timer.After(0.5, function() pcall(ns.ShowSetupGuide, ns) end) end
  end
end

-- Langue de l'interface : « auto » (celle du client du jeu), « fr » ou « en » ; appliquée au rechargement
ns.LANGUAGE_CHOICES = {
  { key = "auto", label = "Automatique", desc = "La langue de ton jeu : français sur un client français, anglais sinon." },
  { key = "fr", label = "Français", desc = "Interface en français, quelle que soit la langue du jeu." },
  { key = "en", label = "English", desc = "Interface in English, whatever your game language." },
  -- (les autres langues du jeu : leur nom s'écrit dans leur langue, comme « English »)
  { key = "de", label = "Deutsch", desc = "Oberfläche auf Deutsch, egal in welcher Sprache dein Spiel läuft." },
  { key = "es", label = "Español", desc = "Interfaz en español, sea cual sea el idioma de tu juego." },
  { key = "pt", label = "Português", desc = "Interface em português, seja qual for o idioma do seu jogo." },
}
-- (le russe n'est proposé que sur un jeu en russe : les polices des autres jeux n'ont pas l'alphabet cyrillique, les
-- infobulles et les fenêtres posées sur le jeu afficheraient des carrés)
if GetLocale and GetLocale() == "ruRU" then
  ns.LANGUAGE_CHOICES[#ns.LANGUAGE_CHOICES + 1] = { key = "ru", label = "Русский", desc = "Интерфейс на русском языке." }
end
function ns:SetLanguageChoice(key)
  if not self.db then return end
  local known = false
  for _, c in ipairs(ns.LANGUAGE_CHOICES) do known = known or c.key == key end
  if not known then key = "auto" end
  self.db.lang = key ~= "auto" and key or nil
  self.db.langV2 = true
  local want = key == "auto" and ns.ClientLanguage() or key
  -- (module de la langue décoché dans la liste des addons : recoché, sinon l'addon resterait en anglais après le rechargement)
  if ns.OTHER_LANGS[want] then ns.SetModuleEnabled("FORGEVER_Lang_" .. want, true) end
  for _, c in ipairs(ns.LANGUAGE_CHOICES) do
    if c.key == key then
      if want ~= (ns.LANG2 or ns.LANG) then askReload(c.label) else ns.Notice("Langue : " .. c.label .. ".") end
    end
  end
end

---------------------------------------------------------------------------
-- Fenêtre de bienvenue : trois cartes, une seule fois
---------------------------------------------------------------------------
local welcome
local function build()
  local W, H, CW = 780, 400, 236
  local f = CreateFrame("Frame", "WFOWelcomeFrame", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
  f:SetSize(W, H); f:SetPoint("CENTER", 0, 40); f:SetFrameStrata("DIALOG"); f:SetToplevel(true)
  f:EnableMouse(true); f:SetMovable(true); f:RegisterForDrag("LeftButton"); f:SetClampedToScreen(true)
  f:SetScript("OnDragStart", f.StartMoving); f:SetScript("OnDragStop", f.StopMovingOrSizing)
  if f.SetBackdrop then
    f:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\Buttons\\WHITE8x8", edgeSize = 1 })
    f:SetBackdropColor(0.06, 0.07, 0.1, 0.97); f:SetBackdropBorderColor(0.36, 0.69, 1, 0.5)
  end
  if ns.Theme and ns.Theme.panel then ns.Theme.panel(f, ns._Tones().deep); ns.Theme.shadow(f) end -- (style Battle.net)
  tinsert(UISpecialFrames, "WFOWelcomeFrame")
  local title = ns.TrFS(f:CreateFontString(nil, "OVERLAY", "GameFontNormalHuge"))
  title:SetPoint("TOP", 0, -26); title:SetText("Bienvenue dans |cff5cb0ffFORGEVER|r")
  local sub = ns.TrFS(f:CreateFontString(nil, "OVERLAY", "GameFontHighlight"))
  sub:SetPoint("TOP", title, "BOTTOM", 0, -10); sub:SetWidth(W - 80)
  sub:SetText("Que veux-tu utiliser ? Ce que tu ne choisis pas ne tourne pas du tout.\n|cff9a9a9aQuelques aides discrètes sont déjà allumées : le reste s'allume dans Réglages. Ce choix se change avec /wfo choix.|r")
  local close = CreateFrame("Button", nil, f, "UIPanelCloseButton"); close:SetPoint("TOPRIGHT", -4, -4)
  -- Fermer sans choisir : tout reste comme avant (Tout)
  close:HookScript("OnClick", function() if ns.db and not ns.db.usageMode then ns.db.usageMode = ns:UsageMode() end end)
  local cur = ns:UsageMode()
  for i, m in ipairs(ns.USAGE_MODES) do
    local c = CreateFrame("Button", nil, f, BackdropTemplateMixin and "BackdropTemplate" or nil)
    c:SetSize(CW, 260); c:SetPoint("TOPLEFT", 24 + (i - 1) * (CW + 14), -104)
    local function paint(hover)
      if not c.SetBackdrop then return end
      -- (style Battle.net : carte grise, filet bleu au survol et sur le choix en cours)
      local T = ns.Theme
      local sk, a = T and T.skin(), T and T.accent() or { 0.36, 0.69, 1 }
      local bg = sk and (hover and sk.hover or sk.panel) or { hover and 0.13 or 0.09, hover and 0.16 or 0.11, hover and 0.22 or 0.15 }
      c:SetBackdropColor(bg[1], bg[2], bg[3], 1)
      if hover or m.key == cur then c:SetBackdropBorderColor(a[1], a[2], a[3], 0.9)
      elseif sk then c:SetBackdropBorderColor(sk.border[1], sk.border[2], sk.border[3], 1)
      else c:SetBackdropBorderColor(a[1], a[2], a[3], 0.25) end
    end
    if c.SetBackdrop then c:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\Buttons\\WHITE8x8", edgeSize = 1 }) end
    paint(false)
    local ic = c:CreateTexture(nil, "ARTWORK"); ic:SetSize(40, 40); ic:SetPoint("TOP", 0, -18); ic:SetTexture(m.icon); ic:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    local t = ns.TrFS(c:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")); t:SetPoint("TOP", ic, "BOTTOM", 0, -10); t:SetText(m.label)
    local d = ns.TrFS(c:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")); d:SetPoint("TOP", t, "BOTTOM", 0, -6); d:SetWidth(CW - 24)
    d:SetText(m.desc)
    local pts = {}
    for _, p in ipairs(m.points) do pts[#pts + 1] = "|cff4dff66•|r " .. p end
    local l = ns.TrFS(c:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")); l:SetPoint("TOPLEFT", 16, -128); l:SetWidth(CW - 28)
    l:SetJustifyH("LEFT"); l:SetSpacing(4); l:SetText(table.concat(pts, "\n"))
    local b = ns.TrFS(CreateFrame("Button", nil, c, "UIPanelButtonTemplate")); b:SetSize(CW - 32, 26); b:SetPoint("BOTTOM", 0, 14)
    if ns.Theme and ns.Theme.button then ns.Theme.button(b, true) end
    b:SetText(m.key == cur and "Garder ce choix" or "Choisir")
    local pick = function() ns:SetUsageMode(m.key) end
    b:SetScript("OnClick", pick); c:SetScript("OnClick", pick)
    c:SetScript("OnEnter", function() paint(true) end); c:SetScript("OnLeave", function() paint(false) end)
  end
  return f
end

function ns:ShowWelcome()
  if InCombatLockdown and InCombatLockdown() then C_Timer.After(5, function() ns:ShowWelcome() end) return end
  if welcome then welcome:Hide() end
  welcome = build() -- (refaite à chaque fois : le choix actuel est mis en avant)
  welcome:Show()
  ns.welcomeOpen = true
end
function ns:HideWelcome() if welcome then welcome:Hide() end end

-- Premier lancement : la fenêtre de bienvenue, une seule fois
function ns:AskUsageMode()
  if not self.db or self.db.usageMode then return end
  self:ShowWelcome()
end
