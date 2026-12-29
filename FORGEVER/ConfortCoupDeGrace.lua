local ADDON, ns = ...

-- Coup de grâce qui tue (23/12/2026, relecture de l'addon « Does It Die », MIT) : l'icône de ton coup de grâce à gauche de
-- la barre de vie de ta cible, quand il suffirait à la finir. Exécution, Morsure féroce, Éviscération, Marteau de courroux,
-- Mot de l'ombre : Mort, Brûlure de l'ombre.
-- La vie de la cible est cachée aux addons : elle n'est jamais lue. Même montage que le crâne des drains (ConfortDrains.lua) :
-- une très longue barre invisible graduée de 0 à la vie de la cible et remplie de la force du coup, dans une petite fenêtre ;
-- l'icône suit le bord du remplissage et n'apparaît que quand la force atteint la vie.
-- La force est comptée au plus bas, exprès (une icône absente coûte un coup, une icône fausse peut coûter la vie) :
--   • le plus petit nombre de la description du sort (« 474 à 522 » : 474), sans la rage ni l'énergie en plus ;
--   • fois une part prudente tant que rien n'est mesuré (armure et résistances de la cible) ;
--   • puis la part mesurée sur tes vrais coups : après ton coup de grâce, les dégâts que le jeu annonce sur la cible
--     (UNIT_COMBAT, pas le journal de combat), coups critiques écartés, jamais au-dessus de la description.

ns.ConfortDefine("combat", "Barres de vie des monstres", {
  { key = "executeKill", label = "Ton coup de grâce quand il suffit à la tuer", def = false,
    desc = "À gauche de la barre de vie de ta cible : l'icône de ton coup de grâce (Exécution, Marteau de courroux, Brûlure de l'ombre, Éviscération…) quand il la finirait. Compté au plus bas, pour ne pas te tromper." },
})

local WHITE = "Interface\\Buttons\\WHITE8x8"
local SIZE, LONG = 16, 10000
-- Par classe : les sorts du jeu qui portent le nom du coup de grâce (tous les rangs, tables du jeu de Forever) ; melee : coup
-- physique (armure de la cible) ; finisher : force par point de combo
local EXECUTES = {
  WARRIOR = { ids = { 5308, 20658, 20660, 20661, 20662, 1300599 }, melee = true },
  DRUID = { ids = { 22568, 22827, 22828, 22829, 31018, 1289142, 1328618 }, melee = true, finisher = true },
  ROGUE = { ids = { 2098, 6760, 6761, 6762, 8623, 8624, 11299, 11300, 31016, 1271520 }, melee = true, finisher = true },
  PALADIN = { ids = { 24275, 24274, 24239, 429151 } },
  PRIEST = { ids = { 401955, 401962, 402833, 1309595, 1309598, 1309633, 1309635, 1309636 } },
  WARLOCK = { ids = { 17877, 18867, 18868, 18869, 18870, 18871 } },
}
ns._Executes = EXECUTES -- (tests)
-- Part de la description qui arrive vraiment, tant que rien n'est mesuré : armure pour un coup physique, résistances pour un sort
local CAUTION_MELEE, CAUTION_SPELL = 0.6, 0.85

local function ask(fn, ...)
  if type(fn) ~= "function" then return nil end
  local ok, a, b = pcall(fn, ...)
  if ok then return a, b end
end
local function secret(v) return issecretvalue ~= nil and issecretvalue(v) == true end
local function plain(v) if secret(v) then return nil end return v end

local function knows(id)
  if plain(ask(C_SpellBook and C_SpellBook.IsSpellKnown, id)) == true then return true end
  return plain(ask(IsPlayerSpell, id)) == true
end

---------------------------------------------------------------------------
-- Force du coup
---------------------------------------------------------------------------
-- Les nombres d'une description : les fourchettes « 474 à 522 » dans l'ordre, et le plus grand nombre seul
local RANGES = { "(%d+)%s*%-%s*(%d+)", "(%d+)%s*–%s*(%d+)", "(%d+)%s+à%s+(%d+)", "(%d+)%s+to%s+(%d+)", "(%d+)%s+bis%s+(%d+)" }
local function numbers(text)
  local ranges, top = {}, nil
  text = text:gsub("\194\160", " "):gsub("\226\128\175", " "):gsub("(%d)[ .,](%d%d%d)%f[%D]", "%1%2")
  -- « 474 à 522 », « 474 to 522 », « 474-522 » : une fourchette si le second nombre est un peu plus grand
  local found = {}
  for _, pat in ipairs(RANGES) do
    local from = 1
    while true do
      local s, e, a, b = text:find(pat, from)
      if not s then break end
      a, b = tonumber(a), tonumber(b)
      if b > a and b <= a * 2 then found[#found + 1] = { s, e, a }; from = e + 1 else from = s + 1 end
    end
  end
  table.sort(found, function(x, y) return x[1] < y[1] end)
  local rest, at = {}, 1
  for _, f in ipairs(found) do
    if f[1] >= at then ranges[#ranges + 1] = f[3]; rest[#rest + 1] = text:sub(at, f[1] - 1); at = f[2] + 1 end
  end
  rest[#rest + 1] = text:sub(at)
  for s in table.concat(rest, " "):gmatch("%d+") do
    local v = tonumber(s)
    if not top or v > top then top = v end
  end
  return ranges, top
end
ns._ExecNumbers = numbers -- (tests)

local best, known = nil, {} -- le sort retenu { id, low = { par point } ou nombre }, et ce qui a été lu
local function forget() best, known = nil, {} end
-- Le plus petit dégât de la description de ce sort : un nombre, ou une liste par point de combo
local function lowOf(id, def)
  local text = ask(C_Spell and C_Spell.GetSpellDescription, id)
  if secret(text) or type(text) ~= "string" or text == "" then return nil end
  local ranges, top = numbers(text)
  if def.finisher then
    if #ranges >= 5 then return { ranges[1], ranges[2], ranges[3], ranges[4], ranges[5] } end
    return nil
  end
  return ranges[1] or top
end
-- Ton coup de grâce : le rang connu le plus fort
local function mine()
  if best ~= nil then return best or nil end
  best = false
  local class = select(2, UnitClass("player"))
  local def = EXECUTES[plain(class) or ""]
  if not def then return nil end
  for _, id in ipairs(def.ids) do
    if knows(id) then
      local low = known[id]
      if low == nil then low = lowOf(id, def) or false; known[id] = low end
      local v = type(low) == "table" and low[1] or low
      local cur = best and (type(best.low) == "table" and best.low[1] or best.low)
      if v and (not cur or v > cur) then best = { id = id, low = low, def = def } end
    end
  end
  return best or nil
end

-- Part mesurée sur tes vrais coups, par sort et par personnage ; nil : pas encore mesurée
local function ratios()
  local db = ns.db
  if not db then return {} end
  db.execRatio = type(db.execRatio) == "table" and db.execRatio or {}
  return db.execRatio
end
local function force()
  local b = mine()
  if not b then return nil end
  local low = b.low
  if type(low) == "table" then
    local p = plain(ask(GetComboPoints, "player", "target"))
    low = low[ns.isNum(p) and p >= 1 and p <= 5 and p or 1]
  end
  local r = ratios()[b.id]
  r = ns.isNum(r) and math.min(1, math.max(0.3, r)) or (b.def.melee and CAUTION_MELEE or CAUTION_SPELL)
  return low * r, b
end
ns._ExecForce = force -- (tests)

---------------------------------------------------------------------------
-- Dessin
---------------------------------------------------------------------------
local marks = {} -- barre de vie du jeu → { clip, bar, icon }
local function markOf(hb)
  if marks[hb] == nil then
    local ok, m = pcall(function()
      local clip = CreateFrame("Frame", nil, hb)
      -- (à gauche du crâne des drains, qui tient la première place)
      clip:SetSize(SIZE, SIZE); clip:SetPoint("RIGHT", hb, "LEFT", -5 - SIZE, 0); clip:SetClipsChildren(true); clip:SetFrameLevel(hb:GetFrameLevel() + 2)
      local b = CreateFrame("StatusBar", nil, clip)
      b:SetSize(LONG, SIZE); b:SetPoint("RIGHT", clip, "RIGHT"); b:SetStatusBarTexture(WHITE); b:SetStatusBarColor(0, 0, 0, 0)
      b.icon = b:CreateTexture(nil, "OVERLAY"); b.icon:SetSize(SIZE, SIZE); b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
      b.icon:SetPoint("RIGHT", b:GetStatusBarTexture(), "RIGHT")
      b.clip = clip; clip:Hide()
      return b
    end)
    marks[hb] = ok and m or false
  end
  return marks[hb] or nil
end
local shown = {} -- barres où l'icône est montée
local function hideAll()
  for hb in pairs(shown) do
    local m = marks[hb]
    if m then m.clip:Hide() end
  end
  for hb in pairs(shown) do shown[hb] = nil end -- (la même liste, vidée : appelé cinq fois par seconde)
end
local function usable(id)
  local ok = ask(C_Spell and C_Spell.IsSpellUsable, id)
  if secret(ok) or ok == nil then return true end -- (le jeu ne le dit pas : on montre)
  return ok == true
end
local function draw()
  hideAll()
  if ask(UnitExists, "target") ~= true or ask(UnitCanAttack, "player", "target") == false or plain(ask(UnitIsDeadOrGhost, "target")) == true then return false end
  local hit, b = force()
  if not hit or hit <= 0 or not usable(b.id) then return true end
  local icon = ask(C_Spell and C_Spell.GetSpellTexture, b.id)
  local bars = { ns.DrainBarsOf and ns.DrainBarsOf("target") or false }
  local plate = ask(C_NamePlate and C_NamePlate.GetNamePlateForUnit, "target")
  local pu = ns.PlateUnit and ns.PlateUnit(plate)
  if pu and ns.DrainBarsOf then bars[#bars + 1] = ns.DrainBarsOf(pu) or false end
  for _, hb in ipairs(bars) do
    local m = hb and markOf(hb)
    if m then
      -- La vie de la cible passe du jeu à la barre, sans être lue
      local ok = pcall(function()
        if not secret(icon) and icon ~= nil then m.icon:SetTexture(icon) end
        m:SetMinMaxValues(0, UnitHealth("target")); m:SetValue(hit)
      end)
      m.clip:SetShown(ok and true or false)
      if ok then shown[hb] = true end
    end
  end
  return true
end
ns._ExecMarks = marks -- (tests)

---------------------------------------------------------------------------
-- Suivi
---------------------------------------------------------------------------
local on, ticker = false, nil
local sent -- ton dernier coup de grâce : { id, at, hit attendu sans la part }
local function stop() if ticker then ticker:Cancel(); ticker = nil end end
local function refresh()
  if not on then return end
  -- (classe sans coup de grâce, ou sort pas encore appris : rien à surveiller cinq fois par seconde)
  if not mine() then hideAll(); stop() return end
  local live = draw()
  -- Cinq vérifications par seconde, seulement tant que tu as une cible à attaquer
  if live and not ticker then ticker = C_Timer.NewTicker(0.2, function() if not draw() then stop() end end)
  elseif not live then stop() end
end
ns.ConfortWhen("executeKill", function(v)
  on = v and true or false
  if not on then hideAll(); stop(); return end
  forget(); refresh()
end)
ns.ConfortEvent("executeKill", { "PLAYER_TARGET_CHANGED", "SPELLS_CHANGED", "PLAYER_EQUIPMENT_CHANGED", "PLAYER_REGEN_ENABLED",
  "UNIT_SPELLCAST_SUCCEEDED", "UNIT_COMBAT" }, function(event, unit, a, b, c, school)
  if event == "PLAYER_TARGET_CHANGED" then sent = nil; refresh() return end
  -- (la description d'un sort suit ton équipement et tes talents : relue après un changement, et à la sortie du combat)
  if event == "SPELLS_CHANGED" or event == "PLAYER_EQUIPMENT_CHANGED" or event == "PLAYER_REGEN_ENABLED" then forget(); refresh() return end
  if secret(unit) or type(unit) ~= "string" then return end
  if event == "UNIT_SPELLCAST_SUCCEEDED" then
    local me = mine()
    if unit ~= "player" or secret(b) or not me or b ~= me.id then return end
    local low = me.low
    if type(low) == "table" then
      local p = plain(ask(GetComboPoints, "player", "target"))
      -- (points déjà dépensés quand le jeu annonce le lancer : sans eux, rien à apprendre de ce coup)
      low = ns.isNum(p) and p >= 1 and p <= 5 and low[p] or nil
    end
    sent = low and { id = me.id, at = GetTime(), low = low, melee = me.def.melee and true or false } or nil
    return
  end
  -- UNIT_COMBAT : unité, action, précision (« CRITICAL »…), montant, école
  if unit ~= "target" or not sent then return end
  if secret(a) or secret(b) or secret(c) or a ~= "WOUND" or not ns.isNum(c) or c <= 0 then return end
  -- (un sort lancé met un instant à arriver ; un coup physique touche tout de suite)
  if GetTime() - sent.at > (sent.melee and 0.6 or 1.2) then sent = nil return end
  -- Un coup d'une autre nature que ton coup de grâce (coup blanc à côté d'un sort, sort à côté d'un coup physique) : pas lui
  if secret(school) or (school == 1) ~= sent.melee then return end
  if b == "CRITICAL" or b == "CRUSHING" or b == "GLANCING" or ask(IsInGroup) == true then sent = nil return end
  local r = c / sent.low
  local t = ratios()
  -- Hors de 0,3 à 3 : autre chose s'est mêlé au coup. Jamais plus que la description (la rage en plus ne compte pas).
  if r >= 0.3 and r <= 3 then
    r = math.min(1, r)
    t[sent.id] = ns.isNum(t[sent.id]) and (t[sent.id] * 0.7 + r * 0.3) or r
  end
  sent = nil
end)
