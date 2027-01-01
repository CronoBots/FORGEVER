local ADDON, ns = ...

-- Jauge de menace sous la barre de vie des monstres (20/12/2026 : « une jauge de menace sur les monstres attaqués, même
-- style que leur barre de vie, afin de mieux surveiller le risque d'attirer le mob »). Une fine barre sous la barre de vie
-- de la barre de nom : ta part de la menace de ce monstre (100 % : il te prend pour cible). Claire, orange dès 80 %, rouge
-- quand il est sur toi ; pour un tank, verte quand il est sur lui, rouge quand il lui échappe. Seulement sur les monstres qui t'ont dans leur liste de menace, rien d'autre.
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
  -- (23/12/2026, capture : la texture de la barre de vie est une planche de dessins, reprise entière elle donnait une barre
  -- noire traversée d'un filet rouge ; la texture lisse des barres du jeu, teintée, à la place)
  b:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
  b:SetMinMaxValues(0, 100)
  -- Fond sombre aux bouts ronds, comme le cadre des monstres (23/12/2026, « moyen de mieux faire » : une plaque carrée,
  -- plus large que le cadre). Un milieu et deux demi-cercles, deux pixels autour du remplissage.
  local CIRCLE = "Interface\\AddOns\\FORGEVER\\Media\\circle"
  b.bg = b:CreateTexture(nil, "BACKGROUND"); b.bg:SetPoint("TOPLEFT", 0, 2); b.bg:SetPoint("BOTTOMRIGHT", 0, -2); b.bg:SetColorTexture(0.03, 0.04, 0.06, 0.9)
  for i, side in ipairs({ "LEFT", "RIGHT" }) do
    local c = b:CreateTexture(nil, "BACKGROUND"); c:SetTexture(CIRCLE); c:SetVertexColor(0.03, 0.04, 0.06, 0.9); c:SetWidth(4)
    c:SetTexCoord(i == 1 and 0 or 0.5, i == 1 and 0.5 or 1, 0, 1)
    c:SetPoint(i == 1 and "TOPRIGHT" or "TOPLEFT", b, "TOP" .. side, 0, 2); c:SetPoint(i == 1 and "BOTTOMRIGHT" or "BOTTOMLEFT", b, "BOTTOM" .. side, 0, -2)
  end
  -- (23/12/2026, capture « comment optimiser la barre de menace ») le chiffre au bout, et un repère à 80 % : là, lève le pied
  b.pct = ns.ConfortText and ns.ConfortText(b, "bold", 10) or b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  -- (01/01/2027, « % de menace remis à droite » : au bout de sa jauge, la même place qu'avant : sous la progression de quête)
  b.pct:SetPoint("LEFT", b, "RIGHT", 12, -5); b.pct:SetJustifyH("LEFT"); b.pct:SetShadowOffset(1, -1)
  b.mark = b:CreateTexture(nil, "OVERLAY"); b.mark:SetColorTexture(1, 1, 1, 0.55); b.mark:SetWidth(1)
  local function mark(s, w)
    if not ns.isNum(w) or w <= 0 then s.mark:Hide() return end
    s.mark:ClearAllPoints(); s.mark:SetPoint("TOPLEFT", s, "TOPLEFT", w * WARN / 100, 0); s.mark:SetPoint("BOTTOMLEFT", s, "BOTTOMLEFT", w * WARN / 100, 0); s.mark:Show()
  end
  b:SetScript("OnSizeChanged", mark)
  b.mark:Hide()
  return b
end
-- Couleur : pâle et presque effacée sous 50 % (rien à surveiller), jaune ensuite, orange dès 80 %,
-- rouge quand le monstre est sur toi. Tank : vert quand le monstre est sur lui, orange s'il s'en approche, rouge sinon.
local WARM = { 1, 0.86, 0.35 }
local CALM, HOT, BAD, GOOD = { 0.78, 0.84, 0.92 }, { 1, 0.6, 0.1 }, { 0.95, 0.2, 0.15 }, { 0.25, 0.8, 0.3 }
local tank = false
local function isTank()
  local ok, key = pcall(ns.GetProfileKey, ns)
  local p = ok and ns.PROFILES[key or ""]
  return p and ns.RoleOfSpec and ns.RoleOfSpec(p.name, p.name) == "T" or false
end
local function tint(b, c) b:SetStatusBarColor(c[1], c[2], c[3]); b.pct:SetTextColor(c[1], c[2], c[3]) end
local function paint(b, pct, tanking)
  local on = tanking or pct >= 100
  if tank then tint(b, on and GOOD or pct >= WARN and HOT or BAD)
  else tint(b, on and BAD or pct >= WARN and HOT or pct >= 50 and WARM or CALM) end
  b:SetAlpha((tank or pct >= 50) and 1 or 0.6)
  if pct < 50 and not tank then b.pct:Hide() end
end
-- (22/12/2026, erreur relevée 3 209 fois) En combat, le jeu peut cacher la menace aux addons : une valeur secrète s'affiche
-- (la barre du jeu l'accepte) mais ne se compare pas. La couleur vient alors de l'état de menace, s'il est lisible, sinon
-- elle reste neutre : la longueur de la barre dit le reste.
local function secret(v) return issecretvalue ~= nil and issecretvalue(v) == true end
local function paintBlind(b, unit)
  local s = ask(UnitThreatSituation, "player", unit)
  if not ns.isNum(s) then tint(b, CALM)
  elseif s >= 2 then tint(b, tank and GOOD or BAD)
  elseif s == 1 then tint(b, HOT)
  else tint(b, tank and BAD or CALM) end
end
-- Seul et sans familier, tout monstre est forcément sur toi : une jauge rouge n'apprendrait rien
local function useful() return ask(IsInGroup) == true or ask(UnitExists, "pet") == true end
-- Un joueur, ou son familier, choisit lui-même sa cible : aucune menace (23/12/2026, capture en champ de bataille : le jeu
-- cachait la valeur, la jauge montrait 0 %). Réponse cachée : en champ de bataille et en arène, pas de jauge non plus.
local function byPlayerSays(f, unit)
  local v = f and ask(f, unit)
  if secret(v) then
    local _, kind = ask(IsInInstance)
    return kind == "pvp" or kind == "arena"
  end
  return v == true
end
-- (les deux questions l'une après l'autre, sans liste créée à chaque appel : appelé à chaque variation de menace)
local function byPlayer(unit)
  return byPlayerSays(UnitIsPlayer, unit) or byPlayerSays(UnitPlayerControlled, unit) or false
end
-- Valeur cachée, mais le jeu dit que tu n'es pas dans la liste de menace de ce monstre
local function offList(unit)
  if type(UnitThreatSituation) ~= "function" then return false end
  local ok, s = pcall(UnitThreatSituation, "player", unit)
  return ok and not secret(s) and s == nil
end
local function update(unit)
  if type(unit) ~= "string" or not unit:find("^nameplate") then return end
  -- (seul et sans familier : aucune jauge, rien d'autre à demander au jeu)
  if not useful() then release(unit); return end
  local p = plateOf(unit)
  local canHit = p and ask(UnitCanAttack, "player", unit)
  if p and byPlayer(unit) then release(unit); return end
  local tanking, _, pct = ask(UnitDetailedThreatSituation, "player", unit)
  if secret(canHit) then canHit = true end -- (une menace existe : c'est donc un ennemi)
  local hidden = secret(pct)
  if hidden and offList(unit) then release(unit); return end
  if not (canHit and useful() and (hidden or type(pct) == "number" and pct > 0)) then release(unit); return end
  local b = bars[unit]
  if not b or b:GetParent() ~= p then
    release(unit)
    b = build()
    bars[unit] = b
    local hb = healthOf(p)
    b:SetParent(p)
    b:ClearAllPoints()
    if hb then
      -- Juste sous la barre de vie du jeu, un peu plus étroite, détachée de son cadre arrondi
      b:SetPoint("TOPLEFT", hb, "BOTTOMLEFT", 8, -7); b:SetPoint("TOPRIGHT", hb, "BOTTOMRIGHT", -8, -7)
    else
      b:SetPoint("TOP", p, "CENTER", 0, -8); b:SetWidth(110)
    end
    b:SetHeight(4)
    local w = ask(b.GetWidth, b)
    if not secret(w) then local f = b:GetScript("OnSizeChanged"); if f then f(b, w) end end
    b:SetFrameLevel((hb or p):GetFrameLevel() + 1)
  end
  -- (le chiffre : sur ta cible seulement, les autres barres restent nues)
  local mine = ask(UnitIsUnit, unit, "target")
  b.pct:SetShown(secret(mine) or mine == true); b:SetAlpha(1)
  if hidden then
    if not pcall(b.SetValue, b, pct) then release(unit); return end
    if not pcall(b.pct.SetFormattedText, b.pct, "%.0f%%", pct) then b.pct:SetText("") end -- (le jeu écrit le nombre caché)
    paintBlind(b, unit)
  else
    b:SetValue(math.min(100, pct))
    b.pct:SetText(math.floor(math.min(100, pct) + 0.5) .. "%")
    paint(b, pct, not secret(tanking) and tanking == true)
  end
  b:Show()
end
local function all()
  for unit in pairs(bars) do update(unit) end
  for _, p in ipairs(ask(C_NamePlate and C_NamePlate.GetNamePlates) or {}) do
    local unit = ns.PlateUnit(p)
    if unit and not bars[unit] then update(unit) end
  end
end
local function clear() for unit in pairs(bars) do release(unit) end end

ns.ConfortWhen("threatBar", function(on) tank = isTank(); if on then all() else clear() end end)
ns.ConfortEvent("threatBar", { "NAME_PLATE_UNIT_ADDED", "NAME_PLATE_UNIT_REMOVED", "UNIT_THREAT_LIST_UPDATE",
  "UNIT_THREAT_SITUATION_UPDATE", "PLAYER_REGEN_ENABLED", "PLAYER_REGEN_DISABLED", "PLAYER_TARGET_CHANGED", "GROUP_ROSTER_UPDATE", "UNIT_PET" }, function(event, unit)
  if event == "PLAYER_REGEN_DISABLED" or event == "GROUP_ROSTER_UPDATE" then tank = isTank() end -- (la spé a pu changer)
  if event == "NAME_PLATE_UNIT_REMOVED" then release(unit)
  elseif event == "PLAYER_REGEN_ENABLED" or event == "PLAYER_TARGET_CHANGED" then all()
  elseif event == "UNIT_THREAT_SITUATION_UPDATE" and unit == "player" then all()
  elseif type(unit) == "string" and unit:find("^nameplate") then update(unit)
  else all() end -- (cible, focus… : leur barre de nom est relue)
end)
ns._ThreatBars = bars -- (tests)
