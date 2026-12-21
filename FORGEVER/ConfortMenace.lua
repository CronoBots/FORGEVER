local ADDON, ns = ...

-- Jauge de menace sous la barre de vie des monstres (20/12/2026 : « une jauge de menace sur les monstres attaqués, même
-- style que leur barre de vie, afin de mieux surveiller le risque d'attirer le mob »). Une fine barre sous la barre de vie
-- de la barre de nom : ta part de la menace de ce monstre (100 % : il te prend pour cible). Verte, orange dès 80 %, rouge
-- quand il est sur toi. Seulement sur les monstres qui t'ont dans leur liste de menace, rien d'autre.
-- Sources : API du jeu UnitDetailedThreatSituation (warcraft.wiki.gg : « scaledPercentage », 100 = le monstre change de
-- cible) et les événements UNIT_THREAT_LIST_UPDATE / UNIT_THREAT_SITUATION_UPDATE ; barre de nom du jeu :
-- C_NamePlate.GetNamePlateForUnit, son cadre UnitFrame.healthBar (Blizzard_NamePlates, branche forever). Lecture
-- seulement : la barre de nom du jeu n'est pas modifiée, la jauge est un cadre à nous posé dessous.

-- (réglage « threatBar » : Réglages › Combat › Menace, défini dans ConfortFamilier.lua)

local bars, spare = {}, {} -- jauge par barre de nom affichée (« nameplate3 » → cadre)
local WARN = 80

local function ask(fn, ...)
  if type(fn) ~= "function" then return nil end
  local ok, a, b, c, d = pcall(fn, ...)
  if ok then return a, b, c, d end
end
local function plateOf(unit)
  local p = ask(C_NamePlate and C_NamePlate.GetNamePlateForUnit, unit)
  if type(p) ~= "table" or (p.IsForbidden and p:IsForbidden() == true) then return nil end
  return p
end
-- La barre de vie du jeu dans la barre de nom (sinon la barre de nom elle-même)
local function healthOf(p)
  local uf = p.UnitFrame
  local hb = type(uf) == "table" and (uf.healthBar or uf.HealthBar) or nil
  return type(hb) == "table" and hb or nil
end
local function release(unit)
  local b = bars[unit]
  if not b then return end
  bars[unit] = nil
  b:Hide(); b:ClearAllPoints(); b:SetParent(UIParent)
  spare[#spare + 1] = b
end
local function build()
  local b = table.remove(spare)
  if b then return b end
  b = CreateFrame("StatusBar", nil, UIParent)
  b:SetMinMaxValues(0, 100)
  b.bg = b:CreateTexture(nil, "BACKGROUND"); b.bg:SetAllPoints(); b.bg:SetColorTexture(0, 0, 0, 0.6)
  -- (liseré noir d'un pixel, comme autour de la barre de vie)
  b.edge = b:CreateTexture(nil, "BACKGROUND", nil, -1); b.edge:SetPoint("TOPLEFT", -1, 1); b.edge:SetPoint("BOTTOMRIGHT", 1, -1)
  b.edge:SetColorTexture(0, 0, 0, 0.9)
  return b
end
-- Couleur : verte, orange dès 80 %, rouge quand le monstre est sur toi
local function paint(b, pct, tanking)
  if tanking or pct >= 100 then b:SetStatusBarColor(0.95, 0.2, 0.15)
  elseif pct >= WARN then b:SetStatusBarColor(1, 0.6, 0.1)
  else b:SetStatusBarColor(0.25, 0.8, 0.3) end
end
-- (22/12/2026, erreur relevée 3 209 fois) En combat, le jeu peut cacher la menace aux addons : une valeur secrète s'affiche
-- (la barre du jeu l'accepte) mais ne se compare pas. La couleur vient alors de l'état de menace, s'il est lisible, sinon
-- elle reste neutre : la longueur de la barre dit le reste.
local function secret(v) return issecretvalue ~= nil and issecretvalue(v) == true end
local function paintBlind(b, unit)
  local s = ask(UnitThreatSituation, "player", unit)
  if not ns.isNum(s) then b:SetStatusBarColor(0.45, 0.7, 0.95)
  elseif s >= 2 then b:SetStatusBarColor(0.95, 0.2, 0.15)
  elseif s == 1 then b:SetStatusBarColor(1, 0.6, 0.1)
  else b:SetStatusBarColor(0.25, 0.8, 0.3) end
end
local function update(unit)
  if type(unit) ~= "string" or not unit:find("^nameplate") then return end
  local p = plateOf(unit)
  local canHit = p and ask(UnitCanAttack, "player", unit)
  local tanking, _, pct = ask(UnitDetailedThreatSituation, "player", unit)
  if secret(canHit) then canHit = true end -- (une menace existe : c'est donc un ennemi)
  local hidden = secret(pct)
  if not (canHit and (hidden or type(pct) == "number" and pct > 0)) then release(unit); return end
  local b = bars[unit]
  if not b or b:GetParent() ~= p then
    release(unit)
    b = build()
    bars[unit] = b
    local hb = healthOf(p)
    b:SetParent(p)
    b:ClearAllPoints()
    if hb then
      -- Même texture que la barre de vie du jeu, juste dessous, sur toute sa largeur
      local tex = hb.GetStatusBarTexture and hb:GetStatusBarTexture()
      local file = type(tex) == "table" and tex.GetTexture and tex:GetTexture()
      b:SetStatusBarTexture(file or "Interface\\TargetingFrame\\UI-StatusBar")
      b:SetPoint("TOPLEFT", hb, "BOTTOMLEFT", 0, -2); b:SetPoint("TOPRIGHT", hb, "BOTTOMRIGHT", 0, -2)
    else
      b:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
      b:SetPoint("TOP", p, "CENTER", 0, -8); b:SetWidth(110)
    end
    b:SetHeight(4)
    b:SetFrameLevel((hb or p):GetFrameLevel() + 1)
  end
  if hidden then
    if not pcall(b.SetValue, b, pct) then release(unit); return end
    paintBlind(b, unit)
  else
    b:SetValue(math.min(100, pct))
    paint(b, pct, not secret(tanking) and tanking == true)
  end
  b:Show()
end
local function all()
  for unit in pairs(bars) do update(unit) end
  for _, p in ipairs(ask(C_NamePlate and C_NamePlate.GetNamePlates) or {}) do
    local unit = type(p) == "table" and p.namePlateUnitToken
    if unit and not bars[unit] then update(unit) end
  end
end
local function clear() for unit in pairs(bars) do release(unit) end end

ns.ConfortWhen("threatBar", function(on) if on then all() else clear() end end)
ns.ConfortEvent("threatBar", { "NAME_PLATE_UNIT_ADDED", "NAME_PLATE_UNIT_REMOVED", "UNIT_THREAT_LIST_UPDATE",
  "UNIT_THREAT_SITUATION_UPDATE", "PLAYER_REGEN_ENABLED", "PLAYER_TARGET_CHANGED" }, function(event, unit)
  if event == "NAME_PLATE_UNIT_REMOVED" then release(unit)
  elseif event == "PLAYER_REGEN_ENABLED" or event == "PLAYER_TARGET_CHANGED" then all()
  elseif event == "UNIT_THREAT_SITUATION_UPDATE" and unit == "player" then all()
  elseif type(unit) == "string" and unit:find("^nameplate") then update(unit)
  else all() end -- (cible, focus… : leur barre de nom est relue)
end)
ns._ThreatBars = bars -- (tests)
