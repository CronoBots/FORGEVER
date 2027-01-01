local _, ns = ...

-- FORGEVER — Les autres sortes d'objectifs (31/12/2026, après l'équipement : « Go »), branchées sur le même bloc
-- (moteur : Buts.lua ; écran : ButsEcran.lua). Rien n'est refait : chacune lit ce que l'addon sait déjà.
--   · « ench » : l'enchantement conseillé pour un emplacement (Enchants.lua) — ses matières, puis qui le pose ;
--     suivi depuis la page « Mes enchantements » ;
--   · « prof » : le plan de métier que tu suis (PlanGuide.lua) — l'étape du moment, ce qui manque, ta compétence ;
--     c'est le reflet du plan : suivre un plan l'ajoute, l'arrêter l'enlève, et l'inverse ;
--   · « rep » : la réputation que tu suis (ReputationSuivie.lua, module Quêtes) — où tu en es, et le donneur de quêtes
--     le plus proche qui a quelque chose pour toi ; reflet, de la même façon.

local G = ns.Goals
if not G then return end

local function L(fr, en) return ns.FrEn(fr, en) end
local function num(v) return ns.isNum(v) and v or nil end
local function ask(f, ...)
  if type(f) ~= "function" then return nil end
  local ok, a, b, c, d = pcall(f, ...)
  if ok then return a, b, c, d end
end
local function call(name, ...) return ask(ns[name], ns, ...) end
local function plain(t) return (tostring(t or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end

---------------------------------------------------------------------------
-- Enchantement d'un emplacement
---------------------------------------------------------------------------
local ENCH_ICON = "Interface\\Icons\\Trade_Engraving"
local function slotName(slot)
  local n = ns.SLOT_NAMES and ns.SLOT_NAMES[slot]
  return ns.isStr(n) and ns.Tr(n) or (L("emplacement ", "slot ") .. tostring(slot))
end
-- Le conseil de tous les emplacements : calculé une fois par relecture et partagé entre les objectifs
local advice
local function allAdvice()
  if not advice then
    local adv = call("EnchantAdvice")
    advice = type(adv) == "table" and adv or {}
  end
  return advice
end
G.onChange(function() advice = nil end)
do
  local forget = G.forget
  G.forget = function() advice = nil; forget() end
end
local function adviceFor(slot)
  for _, x in ipairs(allAdvice()) do if x.slot == slot then return x end end
end
-- Les emplacements où un enchantement reste à poser (page « Mes enchantements »)
function G.enchTodo()
  local out = {}
  advice = nil
  for _, x in ipairs(allAdvice()) do
    if (x.status == "missing" or x.status == "better") and call("EnchantPick", x) then out[#out + 1] = x.slot end
  end
  return out
end
function G.kinds.ench(g)
  local slot = g.id
  local x = adviceFor(slot)
  local o = { icon = ENCH_ICON, steps = {}, page = "enchants" }
  if not x then
    o.title = L("Enchantement · ", "Enchant · ") .. slotName(slot)
    o.steps[1] = { text = L("Équipe d'abord une pièce à cet emplacement", "Equip a piece in this slot first") }
    return o
  end
  local pick = call("EnchantPick", x)
  if x.status == "ok" or not pick then
    local cur = x.cur or pick
    o.title = (cur and call("EnchantName", cur) or L("Enchantement", "Enchant")) .. " · " .. slotName(slot)
    o.done = true
    o.steps[1] = { text = x.status == "ok" and L("Il est posé sur ta pièce", "It is on your piece") or L("Rien de mieux à poser ici", "Nothing better to put here"), done = true }
    return o
  end
  o.title = (call("EnchantName", pick) or L("Enchantement", "Enchant")) .. " · " .. slotName(slot)
  o.icon = ask(ns._EnchantIcon, pick) or ENCH_ICON
  local needs = call("EnchantNeeds", pick)
  for i, r in ipairs(type(needs) == "table" and needs.rows or {}) do
    if i > 6 then break end
    local have = num(r.have) or 0
    o.steps[#o.steps + 1] = { text = (G.itemName(r.id)), cur = math.min(have, r.n), need = r.n, done = have >= r.n, item = r.id }
  end
  -- Qui le pose : toi, un de tes personnages, la guilde ; sinon comment avoir la recette ou l'objet
  -- (la page liste les matières sous ce texte ; ici elles sont au-dessus : la phrase « listé ci-dessous » n'a pas sa place)
  local how = plain(call("EnchantHowTo", pick)):gsub(" Apporte%-lui tout ce qui est listé ci%-dessous%.", "")
  local makers = call("EnchantMakers", pick)
  local last
  if how:find("Tu sais le faire", 1, true) then last = L("Pose-le sur ta pièce", "Put it on your piece")
  elseif type(makers) == "table" and makers[1] then
    last = string.format(L("Demande-le à %s", "Ask %s for it"), makers[1].name) .. (makers[1].online and L(" (en ligne)", " (online)") or "")
      .. (#makers > 1 and (L(" ou ", " or ") .. ns.N(#makers - 1, L("autre de la guilde", "other in the guild"), L("autres de la guilde", "others in the guild"))) or "")
  elseif how:find("recette", 1, true) then last = string.format(L("Fais-le poser par un artisan (%s)", "Have a crafter put it on (%s)"), ns.Tr(how))
  elseif how ~= "" then last = ns.Tr(how)
  else last = L("Fais-le poser par un artisan", "Have a crafter put it on") end
  o.steps[#o.steps + 1] = { text = last }
  return o
end

---------------------------------------------------------------------------
-- Le plan de métier suivi
---------------------------------------------------------------------------
function G.kinds.prof(g)
  local line = g.id
  local label = ask(ns.RecipeLineLabel, line) or L("Métier", "Profession")
  local o = { title = label, icon = ask(ns.RecipeLineIcon, line) or "Interface\\Icons\\INV_Misc_Note_01", steps = {}, page = "plan" }
  local act, p, rank = ask(ns._PlanNow)
  if not (type(act) == "table" and type(p) == "table" and p.line == line) then
    o.steps[1] = { text = L("Plan arrêté", "Plan stopped") }
    return o
  end
  o.title = label .. L(" : ", ": ") .. tostring(p.to)
  if act.done then
    o.done = true
    o.steps[1] = { text = string.format(L("%s est à %d", "%s is at %d"), label, num(rank) or p.to), done = true }
    return o
  end
  local text = ns.Tr(act.title or "")
  if ns.isStr(act.sub) and act.sub ~= "" then text = text .. " · " .. ns.Tr(act.sub) end
  local at = type(act.button) == "table" and type(act.button.place) == "table" and act.button.place or nil
  o.steps[1] = { text = text, at = at and num(at.map) and num(at.x) and num(at.y) and at or nil }
  local shown = 0
  for _, m in ipairs(type(act.mats) == "table" and act.mats or {}) do
    if (num(m.have) or 0) < (num(m.need) or 0) and shown < 5 then
      shown = shown + 1
      o.steps[#o.steps + 1] = { text = (G.itemName(m.id)), cur = m.have, need = m.need, item = m.id }
    end
  end
  o.steps[#o.steps + 1] = { text = L("Compétence", "Skill"), cur = num(rank) or 0, need = p.to }
  return o
end

---------------------------------------------------------------------------
-- La réputation suivie
---------------------------------------------------------------------------
local function standingName(st)
  local n = st and _G["FACTION_STANDING_LABEL" .. st]
  return ns.isStr(n) and n or nil
end
-- Le donneur le plus proche : dans ta zone d'abord, sinon le premier qu'on sait situer (toujours le même)
local function nearestGiver(list)
  local here = ask(C_Map and C_Map.GetBestMapForUnit, "player")
  local ids = {}
  for npc in pairs(list) do ids[#ids + 1] = npc end
  table.sort(ids, function(a, b) return tostring(a) < tostring(b) end)
  local best
  for _, npc in ipairs(ids) do
    local who = ask(ns.RepNpc, npc)
    if type(who) == "table" and num(who.map) and num(who.x) and who.x > 0 then
      local at = { map = who.map, x = who.x, y = who.y, label = who.name or who.fr or who.en }
      if who.map == here then return at end
      best = best or at
    end
  end
  return best
end
function G.kinds.rep(g)
  local fid = g.id
  local st, name, cur, max = ask(ns._FactionProgress, fid)
  name = ns.isStr(name) and name or ask(ns.FactionName, fid) or L("Réputation", "Reputation")
  local o = { title = name, icon = ask(ns._FactionIcon, fid) or "Interface\\Icons\\INV_Misc_Note_02", steps = {}, page = "reps" }
  if num(st) and st >= 8 then
    o.done = true
    o.steps[1] = { text = standingName(8) or L("Exalté", "Exalted"), done = true }
    return o
  end
  local label = standingName(st) or L("Ta réputation", "Your standing")
  o.steps[1] = { text = label, cur = num(cur), need = num(cur) and num(max) or nil }
  local list, n = ask(ns.RepWatchGivers)
  n = num(n) or 0
  if type(list) == "table" and n > 0 then
    local at = nearestGiver(list)
    o.steps[2] = { at = at, short = n > 1 and string.format(L("%d donneurs de quêtes pour toi", "%d quest givers for you"), n) or nil, text = n > 1 and string.format(L("%d donneurs de quêtes ont quelque chose pour toi", "%d quest givers have something for you"), n)
      or (at and at.label and string.format(L("%s a une quête pour toi", "%s has a quest for you"), at.label) or L("Un donneur de quêtes a quelque chose pour toi", "A quest giver has something for you")) }
  else
    o.steps[2] = { text = L("Aucune quête à prendre pour l'instant", "No quest to take for now") }
  end
  return o
end

---------------------------------------------------------------------------
-- Les reflets : le plan de métier et la réputation que tu suis sont toujours dans la liste, et rien d'autre de leur sorte
---------------------------------------------------------------------------
local MIRROR = G.mirror
MIRROR.prof, MIRROR.rep = true, true
local function wanted()
  local p = ask(ns.PlanFollowed)
  return { prof = type(p) == "table" and p.on and num(p.line) or nil, rep = num(ask(ns.RepWatched)) }
end
function G.sync()
  if not (ns.db and ns.charKey) then return end
  local l, want, moved = G.list(), wanted(), false
  local have = {}
  for i = #l, 1, -1 do
    local g = l[i]
    if MIRROR[g.kind] then
      if g.id == want[g.kind] and not have[g.kind] then have[g.kind] = true
      else table.remove(l, i); moved = true end
    end
  end
  for _, kind in ipairs({ "prof", "rep" }) do
    if want[kind] and not have[kind] then l[#l + 1] = { kind = kind, id = want[kind], t = time and time() or 0 }; moved = true end
  end
  if moved then G.changed() end
end
-- Ne plus suivre, depuis le bloc : un reflet arrête ce qu'il reflète
function G.unfollow(g)
  if g.kind == "prof" then
    if ns.PlanGuideStop then pcall(ns.PlanGuideStop, ns) end
    G.sync()
  elseif g.kind == "rep" then
    if ns.RepWatch and ask(ns.RepWatched) == g.id then pcall(ns.RepWatch, g.id) end
    G.sync()
  end
  if G.has(g.kind, g.id) then G.remove(g.kind, g.id) end
end
-- Suivre plusieurs objectifs d'un coup, ou ne plus les suivre (page « Mes enchantements ») ; rend combien ont changé,
-- et combien n'ont pas pu être suivis faute de place (G.MAX)
function G.followMany(kind, ids, on)
  local n, full = 0, 0
  for _, id in ipairs(ids or {}) do
    if on then
      local ok, why = G.add(kind, id)
      if ok then n = n + 1 elseif why == "full" then full = full + 1 end
    elseif G.remove(kind, id) then n = n + 1 end
  end
  return n, full
end
-- Tous suivis ? (ceux qui ne tiennent plus dans la liste pleine ne comptent pas : le bouton doit pouvoir les retirer)
function G.hasAll(kind, ids)
  if not ids or #ids == 0 then return false end
  local some, room = false, G.room()
  for _, id in ipairs(ids) do
    if G.has(kind, id) then some = true elseif room > 0 then return false end
  end
  return some
end

ns.ConfortEvent("goals", { "PLAYER_ENTERING_WORLD", "SKILL_LINES_CHANGED", "NEW_RECIPE_LEARNED" }, function(event)
  -- (l'équipement, les sacs et les quêtes sont déjà écoutés par le moteur ; pas d'évènement qui tombe sans cesse ici)
  pcall(G.sync)
  if G.soon then G.soon(event) end
end)
