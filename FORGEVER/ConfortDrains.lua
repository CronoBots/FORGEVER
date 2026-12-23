local ADDON, ns = ...

-- Aperçu des drains sur la barre de vie des monstres (23/12/2026 : « avoir un aperçu des techniques qui drainent les PV ou
-- le mana pour savoir jusqu'où ça descend après »). Tes sorts qui agissent petit à petit (morsures, saignements, drains…) :
-- la part de vie qu'ils vont encore retirer est assombrie, un trait clair marque où la barre s'arrêtera. Pour le mana, une
-- fine barre bleue sous la barre de vie, le temps du drain. Aussi sur le cadre de ta cible.
-- La vie d'un monstre est cachée aux addons (UnitHealth : « SecretReturns ») : elle n'est jamais lue ni calculée ici. L'aperçu
-- est une barre à nous, accrochée au bout de celle du jeu et remplie à l'envers ; le jeu fait la mesure (SetMinMaxValues et
-- SetValue acceptent les valeurs cachées). Force des sorts : leur description dans le jeu, sinon DrainsData.lua.
-- Le crâne (23/12/2026, « la mort annoncée par tes dégâts sur la durée ») : quand tes sorts en cours suffisent à tuer le
-- monstre, un crâne à gauche de sa barre. Là aussi le jeu mesure : une petite barre invisible graduée de « tes dégâts à
-- venir » à « un point de plus », à qui la vie du monstre est donnée sans être lue. Vide : le monstre va mourir, et le
-- crâne accroché au bout de son remplissage est dans la fenêtre ; pleine, il en est poussé dehors.

ns.ConfortDefine("combat", "Barres de vie des monstres", {
  { key = "drainPreview", label = "Aperçu de tes drains", desc = "Assombrit la vie que tes sorts en cours vont encore retirer, avec un trait là où elle s'arrêtera. Pour un drain de mana, une fine barre bleue dessous.", def = false },
  { key = "drainKill", parent = "drainPreview", label = "Un crâne quand tes sorts suffisent à le tuer", desc = "À gauche de la barre de vie : tes sorts en cours vont finir le monstre, tu peux passer au suivant.", def = false },
})

local WHITE = "Interface\\Buttons\\WHITE8x8"
local MANA = 0
local looks = {} -- unité (« nameplate3 », « target ») → { hp, mp, bar }
-- Tes sorts lancés, quand le jeu cache les débuffs : monstre (son GUID, sinon l'unité) → { [famille] = { id, exp } }. Par
-- monstre : changer de cible, ou perdre sa barre de nom un instant, n'efface rien
local casts = {}
local ticker

local function ask(fn, ...)
  if type(fn) ~= "function" then return nil end
  local ok, a, b = pcall(fn, ...)
  if ok then return a, b end
end
local function secret(v) return issecretvalue ~= nil and issecretvalue(v) == true end
local function num(v) return not secret(v) and ns.isNum(v) and v or nil end

---------------------------------------------------------------------------
-- Force d'un sort
---------------------------------------------------------------------------
-- Par coup : le nombre de la description (rang, talents et puissance compris) le plus proche de celui des tables, donné par
-- coup ou pour toute la durée ; celui des tables s'il n'y en a pas de vraisemblable
local function perTick(id, d)
  local base, n = d[3], d[5] / d[4]
  local best
  local text = ask(C_Spell and C_Spell.GetSpellDescription, id)
  if not secret(text) and type(text) == "string" then
    text = text:gsub("\194\160", " "):gsub("\226\128\175", " "):gsub("(%d)[ .,](%d%d%d)%f[%D]", "%1%2")
    for s in text:gmatch("%d+") do
      local v = tonumber(s)
      for _, t in ipairs({ v, v / n }) do
        if t >= base * 0.95 and t <= base * 4 and (not best or t < best) then best = t end
      end
    end
  end
  return best or base
end
ns._DrainTick = perTick -- (tests)
-- Coup de grâce : sa force dépend des points de combo ; seulement si le jeu la donne avec le débuff
local function fromPoints(a, d)
  local p = a and not secret(a.points) and type(a.points) == "table" and num(a.points[1])
  return p and p >= d[3] and p <= d[3] * 20 and p or nil
end

---------------------------------------------------------------------------
-- Tes drains en cours sur une unité : vie et mana qu'ils retireront encore
---------------------------------------------------------------------------
local function left(now, exp, d, tick) return math.max(0, math.ceil((exp - now) / d[4] - 0.05)) * tick end
local function castsOf(unit)
  local g = ns.SafeGUID(unit)
  return g and casts[g] or casts[unit]
end
local function drains(unit)
  local now, hp, mp = GetTime(), 0, 0
  local blind, any = false, false
  local get = C_UnitAuras and C_UnitAuras.GetAuraDataByIndex
  local function add(id, exp, a)
    for _, d in ipairs(ns.DRAINS[id] or {}) do
      local tick
      if d[6] == "f" then tick = fromPoints(a, d) else tick = perTick(id, d) end
      if tick then
        local v = left(now, exp, d, tick)
        if d[2] == "m" then mp = mp + v else hp = hp + v end
      end
    end
  end
  for i = 1, 40 do
    local ok, a = pcall(get or error, unit, i, "HARMFUL|PLAYER")
    if not ok then blind, any = true, true; break end
    if secret(a) then blind, any = true, true; break end
    if type(a) ~= "table" then break end
    any = true
    local id, exp = num(a.spellId), num(a.expirationTime)
    if id and exp then add(id, exp, a) else blind = true end
  end
  -- Débuffs cachés : ce que tu as lancé fait foi ; aucun débuff de toi : rien n'est en cours (raté, dissipé)
  if blind then
    hp, mp = 0, 0
    local mine = castsOf(unit) or {}
    for fam, c in pairs(mine) do
      if c.exp <= now then mine[fam] = nil else add(c.id, c.exp) end
    end
  end
  return hp, mp, any
end
ns._Drains = drains -- (tests)

---------------------------------------------------------------------------
-- Dessin
---------------------------------------------------------------------------
-- La part à venir, au bout de la barre donnée : un cadre qui coupe ce qui dépasse, une barre à l'envers, un trait à son bout
local function segment(bar)
  local clip = CreateFrame("Frame", nil, bar)
  clip:SetAllPoints(bar); clip:SetClipsChildren(true); clip:SetFrameLevel(bar:GetFrameLevel() + 1)
  local s = CreateFrame("StatusBar", nil, clip)
  s:SetStatusBarTexture(WHITE); s:SetStatusBarColor(0, 0, 0, 0.55); s:SetReverseFill(true)
  local fill = bar:GetStatusBarTexture()
  s:SetPoint("TOPRIGHT", fill, "TOPRIGHT"); s:SetPoint("BOTTOMRIGHT", fill, "BOTTOMRIGHT")
  s.line = s:CreateTexture(nil, "OVERLAY"); s.line:SetTexture(WHITE); s.line:SetVertexColor(1, 0.92, 0.6); s.line:SetWidth(2)
  s.line:SetPoint("TOPLEFT", s:GetStatusBarTexture(), "TOPLEFT"); s.line:SetPoint("BOTTOMLEFT", s:GetStatusBarTexture(), "BOTTOMLEFT")
  -- (cadre de la cible : bouts arrondis comme sa barre de vie)
  local mask = rawget(bar, "HealthBarMask") or rawget(bar, "ManaBarMask")
  if mask then pcall(function() s:GetStatusBarTexture():AddMaskTexture(mask) end) end
  s.clip, s.bar = clip, bar
  return s
end
local function fillSegment(s, max, value)
  local ok = value > 0 and pcall(function()
    s:SetWidth(s.bar:GetWidth()); s:SetMinMaxValues(0, max); s:SetValue(value)
  end)
  s.clip:SetShown(ok and true or false)
end
-- Les barres du jeu pour une unité : vie, et mana (cadre de la cible seulement)
local function barsOf(unit)
  if unit == "target" then
    local f = type(TargetFrame) == "table" and TargetFrame or nil
    return f and rawget(f, "healthbar") or nil, f and rawget(f, "manabar") or nil
  end
  local p = ask(C_NamePlate and C_NamePlate.GetNamePlateForUnit, unit)
  if type(p) ~= "table" or (p.IsForbidden and p:IsForbidden() == true) then return nil end
  local uf = p.UnitFrame
  return type(uf) == "table" and (uf.healthBar or uf.HealthBar) or nil
end
-- Le crâne : une fenêtre de 16 sur 16 à gauche de la barre de vie ; dedans, le bout droit d'une très longue barre invisible,
-- graduée de 0 à la vie du monstre et remplie de tes dégâts à venir. Le crâne suit le bord droit du remplissage : il n'entre
-- dans la fenêtre que quand le remplissage arrive au bout, donc quand tes dégâts atteignent sa vie (il commence à glisser
-- 0,16 % avant). Montage repris de l'addon « Does It Die » de Joe Greive (licence MIT, voir NOTICE.md), éprouvé en jeu ; le
-- premier montage (23/12/2026) comptait sur un remplissage vide, que le jeu ne promet pas de placer.
local SKULL, KILL, KILL_LONG = "Interface\\TargetingFrame\\UI-TargetingFrame-Skull", 16, 10000
local kills = {} -- barre de vie du jeu → son crâne
local function killOf(hb)
  if kills[hb] == nil then
    local ok, k = pcall(function()
      local clip = CreateFrame("Frame", nil, hb)
      clip:SetSize(KILL, KILL); clip:SetPoint("RIGHT", hb, "LEFT", -3, 0); clip:SetClipsChildren(true); clip:SetFrameLevel(hb:GetFrameLevel() + 2)
      local b = CreateFrame("StatusBar", nil, clip)
      b:SetSize(KILL_LONG, KILL); b:SetPoint("RIGHT", clip, "RIGHT"); b:SetStatusBarTexture(WHITE); b:SetStatusBarColor(0, 0, 0, 0)
      b.skull = b:CreateTexture(nil, "OVERLAY"); b.skull:SetTexture(SKULL); b.skull:SetSize(KILL, KILL)
      b.skull:SetPoint("RIGHT", b:GetStatusBarTexture(), "RIGHT")
      b.clip = clip; clip:Hide()
      return b
    end)
    kills[hb] = ok and k or false
  end
  return kills[hb] or nil
end
-- hp : ce que tes sorts retireront encore. La vie du monstre passe du jeu à la barre, sans être lue
local function fillKill(k, unit, hp)
  local ok = hp > 0 and ns:ConfortOn("drainKill") and pcall(function()
    k:SetMinMaxValues(0, UnitHealth(unit)); k:SetValue(hp)
  end)
  k.clip:SetShown(ok and true or false)
end
local segs = {} -- barre du jeu → son aperçu (les barres de nom resservent d'un monstre à l'autre)
local mbars = {} -- barre de vie → la fine barre de mana dessous
local function segOf(bar)
  if type(bar) ~= "table" or not bar.GetStatusBarTexture then return nil end
  if not segs[bar] then
    local ok, s = pcall(segment, bar)
    segs[bar] = ok and s or false
  end
  return segs[bar] or nil
end
local function manaBar(hb)
  local m = mbars[hb]
  if not m then
    m = CreateFrame("StatusBar", nil, hb)
    m:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar"); m:SetStatusBarColor(0.2, 0.45, 1); m:SetHeight(4)
    m.bg = m:CreateTexture(nil, "BACKGROUND"); m.bg:SetPoint("TOPLEFT", -1, 1); m.bg:SetPoint("BOTTOMRIGHT", 1, -1); m.bg:SetColorTexture(0, 0, 0, 0.85)
    mbars[hb] = m
  end
  local y = ns:ConfortOn("threatBar") and -15 or -2 -- (sous la jauge de menace)
  m:ClearAllPoints(); m:SetPoint("TOPLEFT", hb, "BOTTOMLEFT", 0, y); m:SetPoint("TOPRIGHT", hb, "BOTTOMRIGHT", 0, y)
  return m
end
local function hide(unit)
  local l = looks[unit]
  if not l then return end
  looks[unit] = nil
  for _, s in ipairs({ l.hp or false, l.mp or false, l.kill or false }) do if s then s.clip:Hide() end end
  if l.bar then l.bar:Hide() end
end
local function update(unit)
  local hp, mp = drains(unit)
  local hb, mb = barsOf(unit)
  if not hb or (hp <= 0 and mp <= 0) then hide(unit); return false end
  local l = looks[unit]
  if l and l.hb ~= hb then hide(unit); l = nil end
  if not l then l = { hb = hb, hp = segOf(hb) or false, mp = false, bar = false }; looks[unit] = l end
  if l.hp then fillSegment(l.hp, ask(UnitHealthMax, unit), hp) end
  if l.kill == nil then l.kill = killOf(hb) or false end
  if l.kill then fillKill(l.kill, unit, hp) end
  -- Mana : sur la barre du cadre de la cible, sinon sur la nôtre (un monstre sans mana n'en a pas)
  local pmax = ask(UnitPowerMax, unit, MANA)
  local has = mp > 0 and pmax ~= nil and (secret(pmax) or pmax > 0)
  if has and not mb then
    l.bar = manaBar(hb)
    has = pcall(function() l.bar:SetMinMaxValues(0, pmax); l.bar:SetValue(UnitPower(unit, MANA)) end)
    l.bar:SetShown(has); mb = l.bar
  elseif l.bar then l.bar:Hide(); l.bar = false end
  if mb and not l.mp then l.mp = segOf(mb) or false end
  if l.mp then fillSegment(l.mp, pmax, has and mp or 0) end
  return true
end

---------------------------------------------------------------------------
-- Suivi
---------------------------------------------------------------------------
local on = false
local refresh
-- Une vérification cinq fois par seconde, seulement tant qu'un drain est en cours
local function arm()
  if ticker or not on then return end
  ticker = C_Timer.NewTicker(0.2, function() refresh() end)
end
local function look(unit) if update(unit) then arm() end end
refresh = function()
  local t = {}
  for unit in pairs(looks) do t[#t + 1] = unit end
  for _, unit in ipairs(t) do update(unit) end
  if next(looks) == nil and ticker then ticker:Cancel(); ticker = nil end
end
local function targetPlate()
  local p = ask(C_NamePlate and C_NamePlate.GetNamePlateForUnit, "target")
  return ns.PlateUnit(p)
end
local function cast(id)
  local list = num(id) and ns.DRAINS[id]
  if not list or ask(UnitCanAttack, "player", "target") == false then return end
  local c = { id = id, exp = GetTime() + list[1][5], channel = list[1][6] == "c" }
  for k, l in pairs(casts) do -- (les sorts finis ne s'accumulent pas)
    for fam, old in pairs(l) do if old.exp <= GetTime() then l[fam] = nil end end
    if next(l) == nil then casts[k] = nil end
  end
  local units = { "target", targetPlate() }
  local g = ns.SafeGUID("target")
  for _, k in ipairs(g and { g } or units) do
    casts[k] = casts[k] or {}
    casts[k][list[1][1]] = c
  end
  for _, unit in ipairs(units) do look(unit) end
end
ns.ConfortWhen("drainKill", function() if on then refresh() end end)
ns.ConfortWhen("drainPreview", function(v)
  on = v and true or false
  if not on then
    for unit in pairs(looks) do hide(unit) end
    casts = {}
    if ticker then ticker:Cancel(); ticker = nil end
    return
  end
  look("target")
  for _, p in ipairs(ask(C_NamePlate and C_NamePlate.GetNamePlates) or {}) do
    local u = ns.PlateUnit(p)
    if u then look(u) end
  end
end)
ns.ConfortEvent("drainPreview", { "UNIT_AURA", "UNIT_SPELLCAST_SUCCEEDED", "UNIT_SPELLCAST_CHANNEL_STOP", "NAME_PLATE_UNIT_ADDED",
  "NAME_PLATE_UNIT_REMOVED", "PLAYER_TARGET_CHANGED" }, function(event, unit, _, id)
  if event == "PLAYER_TARGET_CHANGED" then
    local u = targetPlate()
    casts.target = u and casts[u] or nil
    look("target")
    return
  end
  if secret(unit) or type(unit) ~= "string" then return end
  if event == "UNIT_SPELLCAST_SUCCEEDED" then if unit == "player" and not secret(id) then cast(id) end
  elseif event == "UNIT_SPELLCAST_CHANNEL_STOP" then
    if unit ~= "player" then return end
    for _, l in pairs(casts) do for fam, c in pairs(l) do if c.channel then l[fam] = nil end end end
    refresh()
  elseif event == "NAME_PLATE_UNIT_REMOVED" then hide(unit); casts[unit] = nil
  elseif unit == "target" or unit:find("^nameplate") then look(unit) end
end)
ns._DrainLooks = looks -- (tests)
