local ADDON, ns = ...

-- Choix d'utilisation : Tout, Mon personnage ou Guilde seulement. Il suit les cartes de « Tes fonctions » (Fonctions.lua :
-- la bienvenue d'une nouvelle installation, puis /wfo choix) et les deux interrupteurs des Réglages. La partie qui n'est pas choisie n'est jamais exécutée (Modules.lua) ; un nouveau choix
-- s'applique au rechargement de l'interface. La base reste toujours active : elle calcule et partage les données
-- dont la guilde a besoin.

ns.USAGE_MODES = {
  { key = "all", label = "Tout" },
  { key = "gear", label = "Mon personnage" },
  { key = "guild", label = "Guilde seulement" },
}

-- Options coupées par mode (celles des parties non chargées n'ont de toute façon plus d'effet)
local GEAR_ONLY_OFF = {}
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

-- (quiet : « Tes fonctions » recharge elle-même, une seule fois pour tout)
function ns:SetUsageMode(mode, quiet)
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
  if quiet then return end
  if mode ~= cur or guildChange then
    askReload(self:UsageLabel(mode))
  else
    ns.Notice("Utilisation : " .. self:UsageLabel(mode) .. ". À changer quand tu veux dans Réglages.")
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
