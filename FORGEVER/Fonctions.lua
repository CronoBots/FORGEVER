-- FORGEVER — « Tes fonctions » : une carte par module, allumée ou coupée d'un clic (02/01/2027, retour d'un joueur :
-- « trop massif à prendre en main »). Une seule fenêtre pour la bienvenue d'une nouvelle installation, le bouton « + »
-- au bout du menu, Réglages › Général et /wfo choix. Rien ne change avant le bouton du bas : un seul rechargement de
-- l'interface, quel que soit le nombre de cartes touchées. Elle remplace les trois cartes de la bienvenue et les
-- écrans de réglages guidés qui la suivaient (ceux-ci restent dans Réglages).
local _, ns = ...

local I = "Interface\\Icons\\"
local GUILD = "FORGEVER_Guilde"
-- (dans l'ordre où un nouveau joueur en a besoin ; only : la seule classe concernée ; base : « Essentiel », ce qui est
-- choisi d'avance à une nouvelle installation)
local CARDS = {
  { name = "FORGEVER_Quetes", base = true, label = "Quêtes et réputations", icon = I .. "INV_Misc_Note_01", desc = "Objectifs sur la carte, suites de quêtes, réputations." },
  { name = "FORGEVER_Sacs", base = true, label = "Sacs", icon = I .. "INV_Misc_Bag_08", desc = "Sacs réunis et rangés, repères sur les objets." },
  { name = "FORGEVER_Bis", base = true, label = "BiS", icon = I .. "INV_Chest_Plate06", desc = "Les meilleures pièces de ta spé, d'après les guides." },
  { name = "FORGEVER_HV", label = "Hôtel des ventes", icon = I .. "INV_Misc_Coin_02", desc = "Prix, bonnes affaires et revente." },
  { name = "FORGEVER_Familiers", base = true, label = "Familiers", icon = I .. "Ability_Hunter_BeastTaming", only = "HUNTER", desc = "Bêtes à apprivoiser, techniques et repas." },
  { name = GUILD, label = "Guilde", icon = I .. "INV_Shirt_GuildTabard_01", desc = "Membres, sorties, artisans et banque de guilde." },
  { name = "FORGEVER_JcJ", label = "PvP", icon = I .. (ns.PVP_ICON or "INV_BannerPVP_01"), desc = "Tes parties, ton rang et les récompenses." },
  { name = "FORGEVER_Rares", label = "Rares", icon = I .. "Ability_Hunter_MarkedForDeath", desc = "Une alerte près d'un monstre rare, et son butin." },
  { name = "FORGEVER_Monstres", label = "Monstres", icon = I .. "INV_Misc_Bone_HumanSkull_01", desc = "Où trouver un ingrédient, quoi marquer et où." },
  { name = "FORGEVER_HautsFaits", label = "Hauts faits", icon = I .. "Achievement_Level_60", desc = "Les hauts faits de WoW, recréés pour Forever." },
  { name = "FORGEVER_Heritage", label = "Héritage", icon = I .. "INV_Misc_Book_09", desc = "Tes défis, leurs points et comment les gagner." },
}
ns._FEATURE_CARDS = CARDS -- (tests)

local function rowOf(c) return ns.ConfortRow and ns.ConfortRow(c.name == GUILD and "module:guild" or "addon:" .. c.name) end
-- Allumé d'après le choix du joueur (module coché, page non masquée) ; « Guilde seulement » éteint tout le reste
local function isOn(c)
  if c.name ~= GUILD and ns.db.usageMode == "guild" then return false end
  local r = rowOf(c)
  return r and r.get() == true or false
end
-- Cartes à montrer : les modules installés ; celui d'une seule classe pour elle, ou s'il est resté allumé
local function cards()
  local out, class = {}, select(2, UnitClass("player"))
  for _, c in ipairs(CARDS) do
    if ns.ModuleState(c.name) and rowOf(c) and (not c.only or c.only == class or isOn(c)) then out[#out + 1] = c end
  end
  return out
end
-- Nombre de fonctions qu'on peut encore ajouter (le « + » du menu n'est là que s'il en reste)
function ns.FeaturesLeft()
  local n = 0
  for _, c in ipairs(cards()) do if not isOn(c) then n = n + 1 end end
  return n
end

local win, list
local want, only, first = {}, false, false -- (choix en cours : par module ; « Guilde seulement » ; nouvelle installation)
local function modeWanted() return only and "guild" or want[GUILD] == false and "gear" or "all" end
-- Le choix en cours demande-t-il de recharger l'interface ?
local function needsReload()
  if modeWanted() ~= ns:UsageMode() then return true end
  for _, c in ipairs(list) do
    local _, _, loaded = ns.ModuleState(c.name)
    if c.name == GUILD then if want[GUILD] ~= loaded then return true end
    elseif not only then
      -- (coupé mais chargé, et pas touché : sa page est seulement masquée, rien à recharger)
      if want[c.name] ~= loaded and (want[c.name] or want[c.name] ~= isOn(c) or not select(2, ns.ModuleState(c.name))) then return true end
    end
  end
  return false
end
local function apply()
  local reload = needsReload()
  if not only then
    for _, c in ipairs(list) do
      local r = c.name ~= GUILD and rowOf(c)
      if r and r.get() ~= want[c.name] then r.apply(want[c.name]) end
    end
  end
  -- Nouveau joueur : ses autres personnages suivent son choix, ceux d'aujourd'hui tout de suite, ceux qu'il créera à leur
  -- première connexion (ns:AutoModules) ; ensuite chacun garde le sien
  if first or ns.db.startOff then
    local off = {}
    for _, c in ipairs(list) do if not only and not want[c.name] then off[c.name] = true end end
    ns.db.startOff = off
    if first then for name in pairs(off) do ns.SetModuleEnabled(name, false, true) end end
  end
  ns:SetUsageMode(modeWanted(), true)
  win:Hide()
  if reload then ReloadUI() return end
  if ns.RebuildHub and WFOHubFrame and WFOHubFrame:IsShown() then ns._BuildNav(); ns:RebuildHub() end
  ns.Notice(first and ns.FrEn("C'est prêt ! Tape /wfo ou clique sur le bouton FORGEVER de la minicarte.", "All set! Type /wfo or click the FORGEVER minimap button.")
    or ns.FrEn("Tes fonctions sont à jour.", "Your features are up to date."))
end

local PAD, GAP, CW, CH, TOP, FOOT, COLS = 24, 10, 262, 72, 108, 62, 3
local redraw
local function makeCard(i)
  local E = ns.HubEnv
  local b = CreateFrame("Button", nil, win)
  b:SetSize(CW, CH)
  b:SetPoint("TOPLEFT", PAD + ((i - 1) % COLS) * (CW + GAP), -TOP - math.floor((i - 1) / COLS) * (CH + GAP))
  b.box = E.box(b, "BACKGROUND", 8)
  b.icon = b:CreateTexture(nil, "ARTWORK"); b.icon:SetSize(32, 32); b.icon:SetPoint("TOPLEFT", 12, -12); b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  b.name = E.text(b, "GameFontHighlight", 14, "medium"); b.name:SetPoint("TOPLEFT", 54, -12); b.name:SetPoint("RIGHT", -56, 0); b.name:SetJustifyH("LEFT"); b.name:SetWordWrap(false)
  b.desc = E.text(b, "GameFontHighlightSmall", 12); b.desc:SetPoint("TOPLEFT", 54, -32); b.desc:SetPoint("RIGHT", -12, 0); b.desc:SetHeight(32)
  b.desc:SetJustifyH("LEFT"); b.desc:SetJustifyV("TOP"); b.desc:SetWordWrap(true)
  local sw = CreateFrame("Frame", nil, b); sw:SetSize(36, 20); sw:SetPoint("TOPRIGHT", -12, -10); sw.track, sw.knob = false, false
  b.switch, b.card, b.hover = sw, false, false
  b:SetScript("OnEnter", function(self)
    self.hover = true; redraw()
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    ns.TrAdd(GameTooltip, self.card.label, 1, 0.82, 0)
    local long = self.card.desc
    for _, m in ipairs(ns.MODULES) do if m.name == self.card.name then long = m.desc end end
    ns.TrAdd(GameTooltip, long, 1, 1, 1, true)
    GameTooltip:Show()
  end)
  b:SetScript("OnLeave", function(self) self.hover = false; GameTooltip:Hide(); redraw() end)
  b:SetScript("OnClick", function(self)
    local k = self.card.name
    want[k] = not want[k]
    -- (un module rallumé, ou la guilde coupée : ce n'est plus « Guilde seulement »)
    if k ~= GUILD or not want[k] then only = false end
    redraw()
  end)
  return b
end
local function build()
  local E = ns.HubEnv
  win = CreateFrame("Frame", "WFOWelcomeFrame", UIParent)
  win:SetPoint("CENTER", 0, 30); win:SetFrameStrata("FULLSCREEN_DIALOG"); win:SetClampedToScreen(true); win:SetToplevel(true)
  win:EnableMouse(true); win:SetMovable(true); win:RegisterForDrag("LeftButton")
  win:SetScript("OnDragStart", win.StartMoving); win:SetScript("OnDragStop", win.StopMovingOrSizing)
  E.shadow(win); win.box = E.box(win, "BACKGROUND", 10)
  win.title = E.text(win, "GameFontNormal", 20, "bold"); win.title:SetPoint("TOPLEFT", PAD, -18)
  win.sub = E.text(win, "GameFontHighlightSmall", 12); win.sub:SetPoint("TOPLEFT", PAD, -46); win.sub:SetWidth(COLS * CW + 2 * GAP); win.sub:SetJustifyH("LEFT"); win.sub:SetSpacing(3)
  win.close = E.makeButton(win, "×", 26, 24, function() win:Hide() end, "ghost"); win.close:SetPoint("TOPRIGHT", -10, -10)
  win.all = E.makeButton(win, "Tout", 110, 28, function() only = false; for _, c in ipairs(list) do want[c.name] = true end redraw() end, "secondary")
  win.base = E.makeButton(win, "Essentiel", 110, 28, function() only = false; for _, c in ipairs(list) do want[c.name] = c.base == true end redraw() end, "secondary")
  win.base:SetPoint("BOTTOMLEFT", PAD, 18)
  win.base.tip = "Quêtes, sacs et BiS. Le reste s'ajoute quand tu veux."
  win.all:SetPoint("LEFT", win.base, "RIGHT", 10, 0)
  win.guild = E.makeButton(win, "Guilde seulement", 160, 28, function() only = true; for _, c in ipairs(list) do want[c.name] = c.name == GUILD end redraw() end, "secondary")
  win.guild:SetPoint("LEFT", win.all, "RIGHT", 10, 0)
  win.guild.tip = "Uniquement l'espace guilde, rien d'autre à l'écran."
  win.ok = E.makeButton(win, "", 210, 28, apply, "primary"); win.ok:SetPoint("BOTTOMRIGHT", -PAD, 18)
  win.cards = {}
  win:Hide()
  -- Fermée sans choisir, à la bienvenue : tout reste comme avant, et elle ne revient pas
  win:HookScript("OnHide", function() if ns.db and not ns.db.usageMode then ns.db.usageMode = ns:UsageMode() end end)
  if UISpecialFrames then table.insert(UISpecialFrames, "WFOWelcomeFrame") end -- Échap ferme
end
function redraw()
  local E, s = ns.HubEnv, ns.HubEnv.skin()
  win.box:SetColors(s.panel, s.border)
  win.title:SetTextColor(E.rgb(E.accent())); win.sub:SetTextColor(E.rgb(s.muted))
  for i, c in ipairs(list) do
    local b = win.cards[i] or makeCard(i)
    win.cards[i], b.card = b, c
    local on = want[c.name]
    b.box:SetColors(b.hover and s.hover or ns._Tones().card, on and E.accent() or s.border)
    b.icon:SetTexture(c.icon); b.icon:SetDesaturated(not on); b.icon:SetAlpha(on and 1 or 0.6)
    b.name:SetText(c.label); b.name:SetTextColor(E.rgb(on and s.text or s.muted))
    b.desc:SetText(c.desc); b.desc:SetTextColor(E.rgb(s.muted))
    E.setSwitch(b.switch, on)
    b:Show()
  end
  for i = #list + 1, #win.cards do win.cards[i]:Hide() end
  win.ok:SetLabel(ns.Tr(needsReload() and "Recharger et appliquer" or first and "C'est parti" or "Terminer"))
  win.ok:Restyle(); win.all:Restyle(); win.base:Restyle(); win.guild:SetShown(want[GUILD] ~= nil); win.guild:SetActive(only); win.close:Restyle()
end

function ns:ShowWelcome()
  if not (self.db and ns.HubEnv and ns.ConfortRow) then return end
  if InCombatLockdown and InCombatLockdown() then
    if self.db.usageMode then ns.Notice("Cette fenêtre s'ouvre hors combat.") else C_Timer.After(5, function() ns:ShowWelcome() end) end
    return
  end
  if not win then build() end
  first, only, list, want = not self.db.usageMode, self.db.usageMode == "guild", cards(), {}
  for _, c in ipairs(list) do if first then want[c.name] = c.base == true else want[c.name] = isOn(c) end end
  win:SetSize(2 * PAD + COLS * CW + (COLS - 1) * GAP, TOP + math.ceil(#list / COLS) * (CH + GAP) + FOOT - GAP + 8)
  win.title:SetText(first and "Bienvenue dans FORGEVER" or "Tes fonctions")
  win.sub:SetText(first and "L'essentiel est déjà choisi : ajoute ce qui te tente. Ce que tu laisses coupé ne se charge pas.\nToujours là : ton équipement, tes talents, les donjons et les métiers. Tout se change plus tard avec /wfo choix.\nQuelques aides discrètes sont déjà allumées ; les autres t'attendent dans Réglages › À découvrir."
    or "Garde ce qui te sert. Ce que tu coupes ne se charge pas : moins d'onglets, moins de réglages.\nToujours là : ton équipement, tes talents, les donjons et les métiers. Tu changes d'avis quand tu veux avec /wfo choix.")
  win:Show()
  redraw()
end
function ns:HideWelcome() if win then win:Hide() end end

-- Premier lancement : une seule fois
function ns:AskUsageMode()
  if not self.db then return end
  self.db.setupGuideDue = nil -- (les écrans qui suivaient la bienvenue jusqu'à la 3.15.2)
  if not self.db.usageMode then self:ShowWelcome() end
end
