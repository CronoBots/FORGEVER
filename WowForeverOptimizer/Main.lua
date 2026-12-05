local ADDON, ns = ...

local f = CreateFrame("Frame")
f:RegisterEvent("ADDON_LOADED")
f:RegisterEvent("PLAYER_LOGIN")

local REFRESH_EVENTS = {
  "PLAYER_EQUIPMENT_CHANGED", "PLAYER_LEVEL_UP", "PLAYER_REGEN_ENABLED",
  "PLAYER_TALENT_UPDATE", "ACTIVE_TALENT_GROUP_CHANGED", "PLAYER_SPECIALIZATION_CHANGED",
  "CHARACTER_POINTS_CHANGED", "BAG_UPDATE_DELAYED",
}

local pending = false
local function ScheduleRefresh()
  if pending then return end
  pending = true
  C_Timer.After(0.5, function()
    pending = false
    ns:InvalidateCaches()
    ns:RefreshUI()
  end)
end

f:SetScript("OnEvent", function(self, event, arg1)
  if event == "ADDON_LOADED" and arg1 == ADDON then
    ns:InitDB()
  elseif event == "PLAYER_LOGIN" then
    if not ns.db then ns:InitDB() end
    ns:InitTooltip()
    for _, e in ipairs(REFRESH_EVENTS) do pcall(self.RegisterEvent, self, e) end
    local profile = ns:GetProfile()
    ns.Print("chargé — spé : " .. profile.name .. ". Tape |cffffd100/wfo|r pour ouvrir l'optimiseur.")
  elseif ns.db then
    ScheduleRefresh()
  end
end)

function WFO_OnCompartmentClick()
  ns:ToggleMain()
end

---------------------------------------------------------------------------
-- Commandes
---------------------------------------------------------------------------
local HELP = {
  "|cffffd100/wfo|r : ouvrir / fermer la fenêtre",
  "|cffffd100/wfo analyse|r : lister les améliorations dans tes sacs",
  "|cffffd100/wfo equiper|r : équiper le meilleur set (hors combat)",
  "|cffffd100/wfo profil|r [clé|auto|liste] : choisir la spé",
  "|cffffd100/wfo poids|r : éditer les poids",
  "|cffffd100/wfo import|r STR=1, AGI=0.5, HIT=15 … : importer des poids",
  "|cffffd100/wfo cap|r melee|ranged|spell <n> : changer un plafond de toucher (%)",
  "|cffffd100/wfo export|r : code à coller sur le site WOWFOREVER (équipement + sacs)",
  "|cffffd100/wfo stats|r : stats brutes de l'objet survolé (débogage)",
  "|cffffd100/wfo infobulle|r : activer / couper le score dans les infobulles",
}

local function HoveredLink()
  if TooltipUtil and TooltipUtil.GetDisplayedItem then
    local ok, _, l = pcall(TooltipUtil.GetDisplayedItem, GameTooltip)
    if ok and ns.isStr(l) then return l end
  end
  local ok, _, l = pcall(GameTooltip.GetItem, GameTooltip)
  if ok and ns.isStr(l) then return l end
  return nil
end

SLASH_WFOPTIMIZER1 = "/wfo"
SLASH_WFOPTIMIZER2 = "/optimiseur"
SlashCmdList.WFOPTIMIZER = function(msg)
  msg = strtrim(msg or "")
  local cmd, rest = msg:match("^(%S*)%s*(.-)$")
  cmd = (cmd or ""):lower()

  if cmd == "" then
    ns:ToggleMain()
  elseif cmd == "aide" or cmd == "help" then
    for _, l in ipairs(HELP) do ns.Print(l) end
  elseif cmd == "analyse" or cmd == "scan" then
    ns:ShowReport()
  elseif cmd == "equiper" or cmd == "équiper" or cmd == "equip" then
    ns:EquipBest()
  elseif cmd == "export" or cmd == "exporter" then
    ns:ShowExport()
  elseif cmd == "poids" or cmd == "weights" then
    ns:ToggleWeights()
  elseif cmd == "profil" or cmd == "spec" then
    local arg = rest:upper()
    if arg == "" or arg == "LISTE" or arg == "LIST" then
      local _, class = UnitClass("player")
      ns.Print("Profils disponibles (actuel : " .. ns:GetProfile().name .. ") :")
      for _, key in ipairs(ns.PROFILE_ORDER) do
        local p = ns.PROFILES[key]
        if p.class == class or p.class == nil then ns.Print("  " .. key .. " — " .. p.name) end
      end
      ns.Print("  AUTO — détection automatique")
    elseif arg == "AUTO" then
      ns:SetOverride(nil)
      ns.Print("Détection automatique : " .. ns:GetProfile().name)
    elseif ns:SetOverride(arg) then
      ns.Print("Profil : " .. ns.PROFILES[arg].name)
    else
      ns.Print("Profil inconnu. Tape /wfo profil liste")
    end
  elseif cmd == "import" then
    local weights, count = ns:ParseWeights(rest)
    if count == 0 then
      ns.Print("Rien à importer. Exemple : /wfo import STR=1, AGI=0.55, CRIT=13, HIT=15")
    else
      local key = ns:GetProfileKey()
      ns:SetWeights(key, weights)
      ns.Print(count .. " poids importé(s) pour " .. ns.PROFILES[key].name .. ".")
      ns:RefreshUI()
    end
  elseif cmd == "cap" then
    local kind, val = rest:match("^(%a+)%s+([%d%.]+)$")
    kind = kind and kind:lower()
    if kind and ns.DEFAULT_CAPS[kind] and tonumber(val) then
      ns.db.caps[kind] = tonumber(val)
      ns:InvalidateCaches()
      ns.Print("Plafond de toucher " .. kind .. " : " .. val .. " %")
      ns:RefreshUI()
    else
      ns.Print(string.format("Plafonds actuels : mêlée %s %%, distance %s %%, sorts %s %%. Ex. : /wfo cap spell 16",
        ns.db.caps.melee, ns.db.caps.ranged, ns.db.caps.spell))
    end
  elseif cmd == "stats" then
    local link = HoveredLink()
    if not link then ns.Print("Survole un objet puis retape /wfo stats (via une macro ou un raccourci).") return end
    local t, raw = ns:GetItemStatTable(link)
    ns.Print("Stats brutes de " .. link .. " :")
    for k, v in pairs(raw or {}) do
      ns.Print(string.format("  %s = %s%s", k, tostring(v), ns.STAT_KEYS[k] and "" or "  |cffff8800(non reconnue)|r"))
    end
    local s = ns:ScoreItem(link)
    if s then ns.Print(string.format("  Score : %.1f", s)) end
  elseif cmd == "infobulle" or cmd == "tooltip" then
    ns.db.tooltip = not ns.db.tooltip
    ns.Print("Score dans les infobulles : " .. (ns.db.tooltip and "activé" or "désactivé"))
    ns:RefreshUI()
  else
    for _, l in ipairs(HELP) do ns.Print(l) end
  end
end
