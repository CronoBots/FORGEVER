local ADDON, ns = ...

-- Valeur de l'intelligence mesurée sur ta façon de jouer (classes physiques avec du mana : chasseur, chaman
-- amélioration, paladin vindicte…). Les simulations supposent un combat de boss qu'on finit presque à sec ;
-- si tu gardes du mana, l'intelligence vaut moins pour toi. Après chaque combat de plus de 45 s, l'addon note
-- le mana le plus bas atteint ; sur les 20 derniers combats, la valeur de l'intelligence est ajustée :
--   part des combats finis sous 20 % de mana = p  →  facteur = 0,25 + 0,75 × min(1, 2 × p)
-- (à sec un combat sur deux ou plus : pleine valeur ; jamais à sec : un quart). Sans 5 combats notés : pleine valeur.

local MIN_FIGHT, KEEP, LOW = 45, 20, 0.20

local function physicalMana(key)
  local p = ns.PROFILES[key or ns:GetProfileKey()]
  return p and p.dps ~= nil and (p.w and (p.w.INT or 0) > 0)
end

function ns:ManaLog()
  self.db.manaLog = self.db.manaLog or {}
  local k = ns.charKey or "?"
  self.db.manaLog[k] = self.db.manaLog[k] or {}
  return self.db.manaLog[k]
end

-- Facteur appliqué au poids de l'intelligence, nombre de combats, part de combats finis bas
function ns:ManaFactor(key)
  if not (self.db and self:Opt("manaAdjust") and physicalMana(key)) then return 1, 0, nil end
  local log = self:ManaLog()
  if #log < 5 then return 1, #log, nil end
  local low = 0
  for _, m in ipairs(log) do if m < LOW then low = low + 1 end end
  local p = low / #log
  return 0.25 + 0.75 * math.min(1, 2 * p), #log, p
end

local fight
local function onEvent(_, event, unit)
  if event == "PLAYER_REGEN_DISABLED" then
    if not (UnitPowerType and UnitPowerType("player") == 0) then fight = nil return end
    fight = { t = GetTime(), min = 1 }
  elseif event == "UNIT_POWER_UPDATE" or event == "UNIT_POWER_FREQUENT" then
    if fight and unit == "player" then
      local cur, max = UnitPower("player", 0), UnitPowerMax("player", 0)
      -- En combat, le jeu peut rendre ces valeurs secrètes : on ne les lit alors pas
      if ns.isNum(cur) and ns.isNum(max) and max > 0 then fight.min = math.min(fight.min, cur / max) end
    end
  elseif event == "PLAYER_REGEN_ENABLED" then
    local f = fight
    fight = nil
    if not (f and ns.db) or GetTime() - f.t < MIN_FIGHT then return end
    local log = ns:ManaLog()
    log[#log + 1] = math.floor(f.min * 100) / 100
    while #log > KEEP do table.remove(log, 1) end
    local before = ns._manaFactor
    ns._manaFactor = ns:ManaFactor()
    if before and math.abs(before - ns._manaFactor) > 0.05 then ns:InvalidateCaches("poids") end
  end
end

function ns:InitMana()
  local f = CreateFrame("Frame")
  for _, ev in ipairs({ "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED" }) do pcall(f.RegisterEvent, f, ev) end
  -- Mana du joueur seulement : en raid, l'événement de tous les membres arriverait des centaines de fois par seconde
  if not (f.RegisterUnitEvent and pcall(f.RegisterUnitEvent, f, "UNIT_POWER_UPDATE", "player")) then pcall(f.RegisterEvent, f, "UNIT_POWER_UPDATE") end
  f:SetScript("OnEvent", onEvent)
  ns._manaFactor = ns:ManaFactor()
end
