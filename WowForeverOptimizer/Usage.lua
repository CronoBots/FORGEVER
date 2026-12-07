local ADDON, ns = ...

-- Choix d'utilisation : tout, guilde seulement ou équipement seulement. Demandé une fois au premier lancement,
-- modifiable dans Réglages. Ce qui n'est pas choisi est masqué du menu et ses fonctions en arrière-plan coupées.

ns.USAGE_MODES = {
  { key = "all", label = "Tout", desc = "Équipement, guilde, métiers, donjons, HV, rares… : l'addon complet." },
  { key = "guild", label = "Guilde seulement", desc = "Onglet Guilde, métiers, temps de recharge et accès. Rien d'autre : pas d'infobulles ni d'alertes." },
  { key = "gear", label = "Équipement seulement", desc = "Optimisation de l'équipement, talents, donjons, HV, rares… sans l'espace guilde." },
}

-- Pages gardées en mode guilde ; options coupées par mode
local GUILD_PAGES = { home = true, guild = true, profs = true, attune = true, chars = true, settings = true }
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
  local hidden = {}
  if mode == "guild" then
    for _, k in ipairs(GUILD_ONLY_OFF) do opts[k] = false end
    for _, key in ipairs(pages or {}) do if not GUILD_PAGES[key] then hidden[key] = true end end
  elseif mode == "gear" then
    for _, k in ipairs(GEAR_ONLY_OFF) do opts[k] = false end
    hidden.guild = true
  end
  self.db.hiddenPages = next(hidden) and hidden or nil
  if ns.OptionsChanged then pcall(ns.OptionsChanged) end
  if self.RebuildHub then pcall(self.RebuildHub, self) end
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
