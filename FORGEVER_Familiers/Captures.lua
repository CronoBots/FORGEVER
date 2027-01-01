-- FORGEVER — suivre une capture comme une quête (01/01/2027 : « le module que l'on a construit tantôt pour suivre une
-- capture, comme une quête »). Sorte d'objectif « pet » du moteur Buts.lua : la flèche, le son et l'avancement sont les siens.
--   · les étapes : ton niveau, l'écurie, le voyage (ou ce qui la fait venir : BetesAppel.lua), la trouver, l'apprivoiser ;
--   · la capture est reconnue toute seule : le sort « Apprivoise une bête » lancé sur elle, puis un familier de sa famille ;
--   · suivre une bête (page Familiers) la met aussi sur la carte et prévient quand elle est proche (FamilierTraque.lua) ;
--     retirer l'objectif de l'écran cesse de la suivre.
-- Rien d'inventé : une bête sans lieu connu n'a pas de repère.
local ADDON, ns = "FORGEVER", FORGEVER_NS -- (module Familiers : la table partagée de FORGEVER, Data.lua)

local G = ns.Goals
local function L(fr, en) return ns.FrEn(fr, en) end
local function num(v) return ns.isNum(v) and v or nil end
local function ask(f, ...)
  if type(f) ~= "function" then return nil end
  local ok, a, b, c = pcall(f, ...)
  if ok then return a, b, c end
end
local function txt(s) local fr, e = (s or ""):match("^(.-)|(.*)$"); if not fr then return s or "" end return ns.LANG == "en" and e or fr end
local function level() local l = num(ask(UnitLevel, "player")); return l and l > 0 and l or 60 end
local function here() return num(ask(C_Map and C_Map.GetBestMapForUnit, "player")) end
local function nameOf(b) return ask(ns.PetNpcName, b.id, b.en) or b.en end

ns.ConfortDefine("cadres", "Objectifs à l'écran", {
  { key = "goalsPets", parent = "goals", label = "Suivre une capture", desc = "Dans la fiche d'une bête, « Suivre la capture » met ses étapes sous tes quêtes : l'écurie, le voyage, où la trouver, et la flèche pour y aller.",
    def = true, hide = function() return not ns:IsHunter() end },
})

---------------------------------------------------------------------------
-- Lieux et étapes d'une bête (aussi lus par sa fiche, HubBetes.lua)
---------------------------------------------------------------------------
-- Bête à faire venir : l'objet est-il dans tes sacs, et la première étape qui reste
function ns._PetOwnsItem(item) local n = item and num(ask(C_Item and C_Item.GetItemCount, item)); return n ~= nil and n > 0 end
function ns._PetNextStep(b)
  local at, own = 1, ns._PetOwnsItem
  for i, t in ipairs(b.call) do if t[5] and own(t[5]) then at = math.max(at, b.call[i + 1] and b.call[i + 1][5] == t[5] and i + 1 or (i == 1 and b.call[2] and 2) or i) end end
  return at
end
local function callPlace(t) return t[2] and { map = t[2], pts = { { t[3], t[4] } } } or nil end
-- Le lieu où aller d'abord : ta zone, sinon le premier qui a un repère
function ns.PetBestPlace(b)
  if b.call then
    for i = ns._PetNextStep(b), #b.call do local p = callPlace(b.call[i]); if p then return p end end
  end
  local m, first = here(), nil
  for _, p in ipairs(b.places) do
    if p.map and p.pts[1] then
      if p.map == m then return p end
      first = first or p
    end
  end
  return first
end
local function zoneName(p) return p.map and ns.MapNameOrNil(p.map) or p.zone and ask(ns.ZoneName, p.zone) or nil end
local function inZone(p)
  local m = here()
  if not m then return false end
  if p.map then return p.map == m end
  local z = zoneName(p)
  return z ~= nil and z == ns.MapNameOrNil(m)
end
-- L'endroit visé dans une zone : le plus proche au moment où on la suit, puis toujours le même (la flèche ne saute pas)
local aim = {}
local function spot(b, p)
  local a = aim[b.id]
  if a and a.map == p.map then return a end
  local best, far
  for _, pt in ipairs(p.pts) do
    local d = num(ask(ns.DistanceTo, p.map, pt[1], pt[2])) or 1e9
    if not far or d < far then best, far = pt, d end
  end
  if not best then return nil end
  a = { map = p.map, x = best[1], y = best[2], label = nameOf(b) }
  aim[b.id] = a
  return a
end
local function char() return ns.ConfortChar() end
local function tamedStore() local c = char(); c.petTamed = type(c.petTamed) == "table" and c.petTamed or {}; return c.petTamed end
function ns.PetTamed(id) return ns.db and tamedStore()[id] or nil end
function ns.PetTamedList() return ns.db and tamedStore() or {} end
-- Bêtes déjà eues et suivies de nouveau : leur première date reste
local function againStore() local c = char(); c.petAgain = type(c.petAgain) == "table" and c.petAgain or {}; return c.petAgain end
local function has(id) return ns.PetTamed(id) ~= nil and not againStore()[id] end

-- { steps, done } : chaque étape { text, sub, done, at, cur, need } (sub : la page seulement)
function ns.PetCapture(b)
  local name, lvl, out = nameOf(b), level(), { steps = {} }
  local function add(t) out.steps[#out.steps + 1] = t end
  if has(b.id) then
    out.done = true
    add({ text = string.format(L("%s est à toi", "%s is yours"), name), done = true })
    return out
  end
  local side = b.call and b.call.side
  if side and ask(UnitFactionGroup, "player") ~= (side == "H" and "Horde" or "Alliance") then
    add({ text = side == "H" and L("Sa quête est réservée à la Horde", "Its quest is Horde only") or L("Sa quête est réservée à l'Alliance", "Its quest is Alliance only") })
  end
  if lvl < 10 and b.lo <= 10 then add({ text = L("Niveau", "Level"), cur = lvl, need = 10, sub = L("On apprivoise à partir du niveau 10.", "Taming starts at level 10.") })
  elseif b.lo > lvl then add({ text = L("Niveau", "Level"), cur = lvl, need = b.lo, sub = L("On n'apprivoise qu'une bête de son niveau ou d'en dessous.", "You can only tame a beast at your level or below.") }) end
  local pet = ask(ns.PetInTheWay)
  if pet then
    local s = ask(ns.NearestService, "ecurie")
    add({ text = string.format(L("Laisse %s à l'écurie", "Leave %s at the stable"), pet), sub = L("On apprivoise sans familier : le renvoyer ne suffit pas.", "You tame without a pet: dismissing it is not enough."),
      at = s and { map = s.map, x = s.x, y = s.y, label = s.name } or nil })
  else add({ text = L("Pars sans familier", "Go without a pet"), done = true, sub = L("Renvoyé, il compte encore : il doit être à l'écurie.", "Dismissed, it still counts: it must be at the stable.") }) end
  local at
  if b.call then
    local now = ns._PetNextStep(b)
    for i, t in ipairs(b.call) do
      local cp = callPlace(t)
      add({ text = txt(t[1]), sub = txt(t[6]), done = i < now, at = cp and { map = cp.map, x = cp.pts[1][1], y = cp.pts[1][2], label = txt(t[1]) } or nil })
    end
  else
    local seen = ask(ns.PetSeen, b.id)
    local best = ns.PetBestPlace(b) or b.places[1]
    -- (vue vivante : c'est là qu'on va)
    if seen and not seen.dead and seen.map and seen.x and seen.y then at = { map = seen.map, x = seen.x, y = seen.y, label = name } end
    if best then
      if not at and best.map then at = spot(b, best) end
      if not at and best.zone then
        local m, x, y = ask(ns.InstanceEntrance, best.zone)
        if num(m) and num(x) and num(y) then at = { map = m, x = x, y = y, label = zoneName(best) } end
      end
      local z, n = zoneName(at and at.map and best.map and { map = at.map } or best), best.pts and #best.pts or 0
      if best.zone and not best.map and ns.INSTANCE_INFO and ns.INSTANCE_INFO[best.zone] then add(G.group(best.zone)) end
      if z then
        add({ text = string.format(L("Va à : %s", "Go to: %s"), z), done = inZone(at and best.map and { map = at.map } or best), at = at,
          sub = n > 1 and string.format(L("Elle peut y être à %d endroits : tous sont sur la carte.", "It can be in %d places there: all are on the map."), n) or nil })
      end
    end
    local say = seen and (ask(ns.PetReturnText, b, seen) or ask(ns.PetSeenText, seen)) or nil
    local back = b.rare and ask(ns.PetRespawnText, b) or nil
    add({ text = string.format(L("Trouve %s", "Find %s"), name) .. (say and " (" .. say .. ")" or ""), at = at,
      sub = back and string.format(L("Après sa mort, elle revient en %s.", "After it dies, it returns in %s."), back)
        or not best and L("Son lieu n'est pas encore connu.", "Its location is not known yet.") or nil })
  end
  add({ text = string.format(L("Apprivoise %s", "Tame %s"), name) .. (b.lo <= lvl and b.hi > lvl and string.format(L(" (elle ne doit pas dépasser le niveau %d)", " (it must not be above level %d)"), lvl) or ""),
    sub = L("Un piège givrant d'abord, puis le sort à portée maximale.", "A freezing trap first, then the spell at maximum range."), at = b.call and nil or at, tame = true })
  return out
end

---------------------------------------------------------------------------
-- L'objectif à l'écran
---------------------------------------------------------------------------
local function goals(f) for _, g in ipairs(G and G.list() or {}) do if g.kind == "pet" and f(g) then return g end end end
function ns.PetGoal(id) return goals(function(g) return g.id == id end) end
local function canShow() return G ~= nil and G.on() and ns:ConfortOn("goalsPets") end
ns.PetCaptureShown = canShow
if G then
  function G.kinds.pet(g)
    local b = ns.PetBeast(g.id)
    if not b then return { title = L("Bête inconnue", "Unknown beast"), steps = {} } end
    local r = ns.PetCapture(b)
    return { name = nameOf(b), title = string.format(L("Apprivoiser %s", "Tame %s"), nameOf(b)), icon = "Interface\\Icons\\" .. b.f[2], steps = r.steps, done = r.done, page = "pets",
      reward = { text = nameOf(b), icon = "Interface\\Icons\\" .. b.f[2] },
      story = b.call and L("Cette bête ne vient pas toute seule : suis les étapes qui la font apparaître, puis apprivoise-la.", "This beast does not come by itself: follow the steps that make it appear, then tame it.")
        or L("Cette bête t'intéresse. Rejoins l'endroit où elle apparaît, puis apprivoise-la.", "You want this beast. Go to the place where it appears, then tame it."),
      open = function() if ns._PetShowCaptures then ns._PetShowCaptures(b.id) else ns:ShowHub("pets") end end }
  end
  G.shown.pet = function() return ns:IsHunter() and ns:ConfortOn("goalsPets") end
  -- Retiré de l'écran (ou capture rangée) : la bête n'est plus suivie
  G.onChange(function()
    if not (ns.db and ns.charKey) then return end
    local c = char()
    c.petGoals = type(c.petGoals) == "table" and c.petGoals or {}
    for id in pairs(c.petGoals) do
      if not ns.PetGoal(id) then
        c.petGoals[id], aim[id] = nil, nil
        againStore()[id] = nil
        if ns.PetFollows()[id] then ns.PetFollow(id, false) end
      end
    end
    -- (gardée dans le journal sans être suivie : plus de traque non plus ; suivie de nouveau : elle reprend)
    goals(function(g)
      c.petGoals[g.id] = true
      if not g.done and (ns.PetFollows()[g.id] == true) == G.isOff(g) then ns.PetFollow(g.id, not G.isOff(g)) end
    end)
  end)
end
-- Le bouton de la fiche : suivre la capture, ou ne plus la suivre
function ns.PetCaptureToggle(id)
  local on = not ns.PetFollows()[id]
  if on and G and ns.PetGoal(id) then G.remove("pet", id) end -- (capture réussie encore à l'écran : un objectif neuf la remplace)
  aim[id] = nil
  ns.PetFollow(id, on)
  if on then
    againStore()[id] = ns.PetTamed(id) and true or nil
    if canShow() then G.follow("pet", id) end
  else
    againStore()[id] = nil
    if G then G.remove("pet", id) end
  end
  return on
end
-- La bête a été vue, ou est morte (FamilierTraque.lua)
function ns._PetSeenNow(id) if G and ns.PetGoal(id) then G.soon("PET_SEEN") end end

---------------------------------------------------------------------------
-- La capture, reconnue toute seule
---------------------------------------------------------------------------
local TAME = 1515 -- (sort « Apprivoise une bête »)
local trying = false -- { bête, fin du sort (secondes) }
local function npcId(unit)
  local g = ask(ns.SafeGUID, unit)
  return ns.isStr(g) and tonumber(g:match("^%a+%-%d+%-%d+%-%d+%-%d+%-(%d+)%-%x+$")) or nil
end
local function now() return GetTime and GetTime() or 0 end
local function caught(id)
  trying = false
  if has(id) then return end
  tamedStore()[id] = time and time() or 0
  againStore()[id] = nil
  ns.PetFollow(id, false)
  if G and ns.PetGoal(id) then G.soon("PET_TAMED") end
  if ns.RefreshHub and ns.HubEnv and ns.HubEnv.hub and ns.HubEnv.hub.page == "pets" and ns.HubEnv.hub:IsShown() then pcall(ns.RefreshHub, ns) end
end
local function check()
  if not ask(UnitExists, "pet") then return end
  local list = ask(ns.PetStableList)
  local p = type(list) == "table" and list[1]
  local id = npcId("pet")
  local b = trying and ns.PetBeast(trying.id)
  if b and now() <= trying.to + 15 and (id == b.id or p and p.out and p.family == b.fam) then caught(b.id) return end
  -- (déjà avec toi : le jeu donne son numéro ; suivie de nouveau, c'est une autre qu'on veut)
  if id and ns.PetFollows()[id] and not againStore()[id] then caught(id) end
end
ns._PetCheckTame = check -- (tests)
local function start(read)
  local id = npcId("target")
  local b = id and ns.PetBeast(id)
  if not b then trying = false return end
  local ends
  local ok, _, _, _, _, e = pcall(read or error, "player")
  if ok and num(e) then ends = e / 1000 end
  trying = { id = id, to = ends or now() + 25, sure = ends ~= nil }
end
-- (étapes à l'écran ou non, la capture est notée : ces événements ne dépendent pas du réglage)
local function redo(event) if canShow() and goals(function() return true end) then G.soon(event) end end
local function heard(event, unit, _, spell)
  if event == "PLAYER_LEVEL_UP" or event == "PET_STABLE_UPDATE" then redo(event) return end
  if not ns.isStr(unit) or unit ~= "player" then return end
  if event == "UNIT_PET" then
    redo(event)
    -- (sa famille arrive parfois un instant après lui)
    if trying or next(ns.PetFollows()) then check(); for _, s in ipairs({ 1, 3 }) do C_Timer.After(s, check) end end
    return
  end
  if num(spell) ~= TAME then return end
  if event == "UNIT_SPELLCAST_CHANNEL_START" then start(UnitChannelInfo)
  elseif event == "UNIT_SPELLCAST_START" then start(UnitCastingInfo)
  elseif event == "UNIT_SPELLCAST_INTERRUPTED" then trying = false
  elseif trying and trying.sure and now() < trying.to - 0.5 then trying = false end -- (canalisation coupée avant la fin)
end
local ear = CreateFrame("Frame")
ear:RegisterEvent("PLAYER_LOGIN")
ear:SetScript("OnEvent", function(self, event, ...)
  if event ~= "PLAYER_LOGIN" then heard(event, ...) return end
  self:UnregisterEvent("PLAYER_LOGIN")
  if not ns:IsHunter() then return end
  for _, e in ipairs({ "UNIT_SPELLCAST_CHANNEL_START", "UNIT_SPELLCAST_START", "UNIT_SPELLCAST_CHANNEL_STOP", "UNIT_SPELLCAST_INTERRUPTED", "UNIT_PET" }) do pcall(self.RegisterUnitEvent, self, e, "player") end
  for _, e in ipairs({ "PET_STABLE_UPDATE", "PLAYER_LEVEL_UP" }) do pcall(self.RegisterEvent, self, e) end
end)
ns.ConfortWhen("goalsPets", function(on)
  if G then
    -- Bêtes suivies sans leurs étapes à l'écran (suivies avant, ou réglage coupé) : elles y viennent, cinq captures au plus
    if on and ns.db and ns.charKey and ns:IsHunter() then
      local n = 0
      for _, g in ipairs(G.list()) do if g.kind == "pet" then n = n + 1 end end
      for id in pairs(ns.PetFollows()) do if n < 5 and not ns.PetGoal(id) and ns.PetBeast(id) and G.add("pet", id) then n = n + 1 end end
    end
    G.changed()
  end
end)
