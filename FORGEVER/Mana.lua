local ADDON, ns = ...

-- Valeur de l'intelligence mesurée sur ta façon de jouer (spés à dégâts physiques dont les poids comptent
-- l'intelligence : le chasseur). Les simulations supposent un combat de boss qu'on finit presque à sec ;
-- si tu gardes du mana, l'intelligence vaut moins pour toi. Après chaque combat de plus de 45 s, l'addon note
-- le mana le plus bas atteint ; sur les 20 derniers combats, la valeur de l'intelligence est ajustée :
--   part des combats finis sous 20 % de mana = p  →  facteur = 0,25 + 0,75 × min(1, 2 × p)
-- (à sec un combat sur deux ou plus : pleine valeur ; jamais à sec : un quart). Sans 5 combats notés : pleine valeur.
-- Le jeu peut rendre le mana illisible pour les addons (valeur secrète) : ce combat n'est alors pas noté.

local MIN_FIGHT, KEEP, LOW = 45, 20, 0.20

local function physicalMana(key)
  local p = ns.PROFILES[key or ns:GetProfileKey()]
  return p and p.dps ~= nil and (p.w and (p.w.INT or 0) > 0)
end

function ns:ManaLog()
  self.db.manaLow = self.db.manaLow or {}
  local k = ns.charKey or "?"
  self.db.manaLow[k] = self.db.manaLow[k] or {}
  return self.db.manaLow[k]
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

local fight -- { t = début, min = mana le plus bas lu (nil tant que rien n'a pu être lu) }
local function usesMana()
  local ok, kind = pcall(UnitPowerType, "player")
  return ok and ns.isNum(kind) and kind == 0
end
local function readMana()
  local okC, cur = pcall(UnitPower, "player", 0)
  local okM, max = pcall(UnitPowerMax, "player", 0)
  -- Valeurs secrètes (en combat, selon le client) : jamais lues
  if okC and okM and ns.isNum(cur) and ns.isNum(max) and max > 0 then fight.min = math.min(fight.min or 1, cur / max) end
end
local function isDead()
  local ok, dead = pcall(UnitIsDeadOrGhost, "player")
  return ok and not (issecretvalue and issecretvalue(dead)) and dead and true or false
end
local function onEvent(_, event, unit)
  if event == "PLAYER_REGEN_DISABLED" then
    fight = physicalMana() and usesMana() and { t = GetTime() } or nil
  elseif event == "UNIT_POWER_UPDATE" then
    if fight and unit == "player" then readMana() end
  elseif event == "PLAYER_REGEN_ENABLED" then
    -- Le mana peut redevenir lisible à la fin du combat (mort : il vaut 0, il ne dit rien)
    if fight and not isDead() then readMana() end
    local f = fight
    fight = nil
    if not (f and f.min and ns.db) or GetTime() - f.t < MIN_FIGHT then return end
    local log = ns:ManaLog()
    log[#log + 1] = math.floor(f.min * 100) / 100
    while #log > KEEP do table.remove(log, 1) end
    -- Scores refaits quand l'écart avec la valeur qu'ils utilisent devient sensible
    local now = ns:ManaFactor()
    if math.abs((ns._manaFactor or 1) - now) > 0.05 then ns._manaFactor = now; ns:InvalidateCaches("poids") end
  end
end

function ns:InitMana()
  local f = CreateFrame("Frame")
  for _, ev in ipairs({ "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED" }) do pcall(f.RegisterEvent, f, ev) end
  -- Mana du joueur seulement : en raid, l'événement de tous les membres arriverait des centaines de fois par seconde
  if not (f.RegisterUnitEvent and pcall(f.RegisterUnitEvent, f, "UNIT_POWER_UPDATE", "player")) then pcall(f.RegisterEvent, f, "UNIT_POWER_UPDATE") end
  f:SetScript("OnEvent", onEvent)
  -- Ancien relevé : un combat au mana illisible y comptait comme « plein de mana ». Oublié
  if ns.db then ns.db.manaLog = nil end
  ns._manaFactor = ns:ManaFactor()
end
