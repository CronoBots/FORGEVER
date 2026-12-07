local ADDON, ns = ...

-- Choix d'utilisation : tout, guilde seulement ou équipement seulement. Demandé une fois au premier lancement,
-- modifiable dans Réglages. Ce qui n'est pas choisi est masqué du menu et ses fonctions en arrière-plan coupées.

ns.USAGE_MODES = {
  { key = "all", label = "Tout", desc = "Équipement, guilde, métiers, donjons, HV, rares… : l'addon complet." },
  { key = "guild", label = "Guilde seulement", desc = "Forever Guilde : membres, équipement, artisans, temps de recharge, accès, raids, banque. Rien de l'optimiseur (ni infobulles, ni alertes, ni pages)." },
  { key = "gear", label = "Équipement seulement", desc = "Optimisation de l'équipement, talents, donjons, HV, rares… sans l'espace guilde." },
}

-- Pages gardées en mode guilde ; options coupées par mode
local GEAR_ONLY_OFF = { "autoRecipes", "rareShare" }
local GUILD_ONLY_OFF = { "tooltip", "tooltipRank", "tooltipSpecs", "itemCounts", "npcLoot", "bagArrows", "charSheet", "autoEquip",
  "manaAdjust", "questReward", "lootAlert", "lootSound", "rollAdvice", "instanceSummary", "sellJunk", "autoRepair", "ahAutoScan",
  "rareAlert", "rareSound", "rareMark", "rareShare", "treasureAlert", "trainerAlert", "petAlert" }

function ns:UsageMode() return self.db and self.db.usageMode or "all" end

function ns:SetUsageMode(mode, pages)
  if not self.db then return end
  local prev = self.db.usageMode
  self.db.usageMode = mode
  local opts = self.opts or {}
  -- Ce que l'ancien mode avait coupé revient à son réglage par défaut ; tes autres réglages ne bougent pas
  local prevOff = (prev == "guild" and GUILD_ONLY_OFF) or (prev == "gear" and GEAR_ONLY_OFF) or {}
  for _, k in ipairs(prevOff) do opts[k] = (ns.DEFAULT_OPTS or {})[k] end
  if mode == "guild" then
    for _, k in ipairs(GUILD_ONLY_OFF) do opts[k] = false end
  elseif mode == "gear" then
    for _, k in ipairs(GEAR_ONLY_OFF) do opts[k] = false end
  end
  -- Les pages se règlent par le menu de chaque mode (guilde : menu à part ; équipement : sans la guilde)
  if mode == "gear" then self.db.hiddenPages = self.db.hiddenPages or {}; self.db.hiddenPages.guild = true
  elseif self.db.hiddenPages then self.db.hiddenPages.guild = nil end
  if ns.OptionsChanged then pcall(ns.OptionsChanged) end
  if self.RebuildHub then pcall(self.RebuildHub, self) end
  -- Changement après le premier choix : rechargement pour activer ou couper l'espace guilde et les infobulles
  if ((prev and prev ~= mode) or (not prev and mode ~= "all")) and StaticPopupDialogs and StaticPopup_Show then
    StaticPopupDialogs.WFO_USAGE_RELOAD = { text = "Recharger l'interface pour appliquer ce changement ?", button1 = "Recharger", button2 = "Plus tard",
      OnAccept = function() ReloadUI() end, timeout = 0, whileDead = true, hideOnEscape = true }
    StaticPopup_Show("WFO_USAGE_RELOAD")
  end
  local m
  for _, x in ipairs(ns.USAGE_MODES) do if x.key == mode then m = x end end
  ns.Print("Utilisation : " .. (m and m.label or mode) .. ". À changer quand tu veux dans Réglages.")
end

-- Premier lancement : une fenêtre de choix (trois boutons), une seule fois
function ns:AskUsageMode()
  if not self.db or self.db.usageMode or not StaticPopupDialogs or not StaticPopup_Show then return end
  if InCombatLockdown and InCombatLockdown() then C_Timer.After(10, function() ns:AskUsageMode() end) return end
  StaticPopupDialogs.WFO_USAGE = {
    text = "|cff5cb0ffForever Optimizer|r\n\nQue veux-tu utiliser ?\n\n|cffffd100Tout|r : l'addon complet.\n|cffffd100Guilde|r : l'espace guilde seulement (métiers, temps de recharge, accès, raids).\n|cffffd100Équipement|r : l'optimisation sans l'espace guilde.\n\n|cff9a9a9aÀ changer quand tu veux dans Réglages.|r",
    button1 = "Tout", button2 = "Équipement", button3 = "Guilde",
    OnAccept = function() ns:SetUsageMode("all", ns.NavPageKeys and ns.NavPageKeys()) end,
    OnCancel = function(_, _, reason) if reason == "clicked" then ns:SetUsageMode("gear", ns.NavPageKeys and ns.NavPageKeys()) end end,
    OnAlt = function() ns:SetUsageMode("guild", ns.NavPageKeys and ns.NavPageKeys()) end,
    timeout = 0, whileDead = true, hideOnEscape = false, preferredIndex = 3,
  }
  StaticPopup_Show("WFO_USAGE")
end
