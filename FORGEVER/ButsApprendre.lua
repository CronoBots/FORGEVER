local _, ns = ...

-- FORGEVER — Ce que tu peux apprendre, suivi comme une quête (01/01/2027 : « tous les métiers, tous les talents, tous les
-- maîtres de classe […] qu'on te guide, qu'on t'explique »). Chaque sorte lit ce que l'addon sait déjà :
--   · « cls » : tes sorts du moment, le maître de ta classe le plus proche, ce que ça coûte (Trainer.lua, Services.lua) ;
--     « pet » du chasseur : les techniques de familier, chez le dresseur ;
--   · « arme » : une maîtrise d'arme, et le maître qui l'enseigne ;
--   · « tal » : ton plan de talents, point après point, et pourquoi celui-là (TalentPlans.lua) ;
--   · « craft » : une recette — l'apprendre, réunir ses matières, la fabriquer (RecipeBook.lua).
-- Les quêtes de classe sont dans leur module (FORGEVER_Quetes/HubQuetesClasse.lua).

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
local function class() local _, c = ask(UnitClass, "player"); return ns.isStr(c) and c or nil end
local function level() return num(ask(UnitLevel, "player")) or 1 end
local function spot(p, label) return type(p) == "table" and num(p.map) and num(p.x) and num(p.y) and { map = p.map, x = p.x, y = p.y, label = label or p.name } or nil end
local function near(p) return p and ((p.name or "?") .. (G.mapName(p.map) and (", " .. G.mapName(p.map)) or "")) or nil end
local function gold() return num(ask(GetMoney)) or 0 end
local function spell(id)
  local n, r = call("SpellLabel", id)
  return (ns.isStr(n) and n or "?") .. (ns.isStr(r) and r ~= "" and (" (" .. r .. ")") or "")
end

---------------------------------------------------------------------------
-- Le maître de classe, et le dresseur de familiers
---------------------------------------------------------------------------
local function trainer(g, pet)
  local P = call("TrainerPlan", 6) or {}
  local list, cost = (pet and P.pet or P.now) or {}, num(pet and P.petCost or P.cost) or 0
  local master = ask(ns.NearestService, "classe", pet and "pet" or nil)
  local o = { title = pet and L("Techniques de familier à apprendre", "Pet skills to learn") or L("Sorts à apprendre", "Spells to learn"),
    icon = "Interface\\Icons\\INV_Misc_Book_11", steps = {}, page = "trainer", cost = cost }
  if #list == 0 then
    o.done = true
    o.steps[1] = { text = pet and L("Tes familiers n'ont plus rien à apprendre à ton niveau", "Nothing left for your pets at your level") or L("Tu connais tous les sorts de ton niveau", "You know every spell for your level"), done = true }
    return o
  end
  o.steps[1] = { text = string.format(L("Va voir %s", "Go and see %s"), near(master) or (pet and L("le dresseur de familiers", "the pet trainer") or L("le maître de ta classe", "your class trainer"))), at = spot(master) }
  if gold() < cost then o.steps[2] = { text = L("Or qu'il te faut : ", "Gold you need: ") .. ns.MoneyText(cost), tip = L("Il te manque : ", "You are short of: ") .. ns.MoneyText(cost - gold()) } end
  for i, e in ipairs(list) do
    local n, r = call("SpellLabel", e.id)
    local s = { text = L("Apprends : ", "Learn: ") .. spell(e.id), tip = L("Niveau ", "Level ") .. (e.lvl or 1) .. " · " .. ns.MoneyText(ask(ns.TrainerPriced, e.cost, pet and P.petPct or P.pct) or e.cost or 0) }
    o.full = o.full or {}
    o.full[i] = s
    if i <= 3 then o.steps[#o.steps + 1] = s end
  end
  if #list > 3 then o.steps[#o.steps + 1] = { text = string.format(L("et %d de plus", "and %d more"), #list - 3), quiet = true } end
  o.story = pet and string.format(L("%s à apprendre à tes familiers, pour %s. Le dresseur le plus proche : %s.", "%s to teach your pets, for %s. Nearest trainer: %s."),
      ns.N(#list, L("technique", "skill"), L("techniques", "skills")), ns.MoneyText(cost), near(master) or "?")
    or string.format(L("Ton maître de classe a %s pour toi, pour %s. Le plus proche : %s.", "Your class trainer has %s for you, for %s. The nearest one: %s."),
      ns.N(#list, L("sort", "spell"), L("sorts", "spells")), ns.MoneyText(cost), near(master) or "?")
  return o
end
function G.kinds.cls(g) return trainer(g, g.id == "pet") end
-- Y a-t-il quelque chose à apprendre maintenant ? (page « Sorts à apprendre »)
function G.trainerTodo()
  local P, out = call("TrainerPlan", 6) or {}, {}
  if #(P.now or {}) > 0 then out[#out + 1] = "class" end
  if class() == "HUNTER" and #(P.pet or {}) > 0 then out[#out + 1] = "pet" end
  return out
end

---------------------------------------------------------------------------
-- Une maîtrise d'arme
---------------------------------------------------------------------------
function G.kinds.arme(g)
  local w
  for _, x in ipairs(call("WeaponsToLearn", true) or {}) do if x.id == g.id then w = x end end
  local o = { title = string.format(L("Maîtrise d'arme : %s", "Weapon skill: %s"), (call("SpellLabel", g.id)) or "?"), icon = call("SpellIcon", g.id) or "Interface\\Icons\\INV_Sword_04", steps = {}, page = "trainer" }
  if not w then o.steps[1] = { text = L("Pas pour ta classe", "Not for your class") } return o end
  if w.known then o.done = true; o.steps[1] = { text = L("Tu la connais", "You know it"), done = true } return o end
  local m = ask(ns.NearestPlace, w.masters) or w.masters[1]
  o.cost = w.price
  if (w.level or 1) > level() then o.steps[1] = { text = L("Niveau", "Level"), cur = level(), need = w.level } end
  o.steps[#o.steps + 1] = { text = string.format(L("Va voir %s", "Go and see %s"), near(m)), at = spot(m) }
  o.steps[#o.steps + 1] = { text = L("Apprends-la pour ", "Learn it for ") .. ns.MoneyText(w.price or 0) }
  o.story = L("Sans cette maîtrise, tu ne peux pas porter ce genre d'arme. Une fois apprise, elle monte toute seule en te battant avec.", "Without this skill you cannot wield that kind of weapon. Once learned, it rises by itself as you fight with it.")
  return o
end

---------------------------------------------------------------------------
-- Ton plan de talents
---------------------------------------------------------------------------
function G.kinds.tal(g)
  local token = class()
  local plan, slot = ask(ns.TalentPlanOf, token)
  local order = type(plan) == "table" and plan.order or {}
  local o = { title = L("Talents : ton plan ", "Talents: your plan ") .. (slot or 1), icon = "Interface\\Icons\\Ability_Marksmanship", steps = {}, page = "talents" }
  local mine = ask(ns.TalentMineByCode, token)
  if #order == 0 then o.steps[1] = { text = L("Compose d'abord ton plan, page Talents", "Build your plan first, on the Talents page") } return o end
  if type(mine) ~= "table" then o.steps[1] = { text = L("Talents pas encore lus par le jeu", "Talents not read by the game yet") } return o end
  local trees = ask(ns.TalentClassTrees, token) or {}
  -- Les points du plan, un par niveau : faits, puis ceux qui viennent
  local seen, got, todo = {}, 0, {}
  for i, k in ipairs(order) do
    seen[k] = (seen[k] or 0) + 1
    local e = trees.all and trees.all[k]
    if seen[k] <= (mine[k] or 0) then got = got + 1
    elseif e then todo[#todo + 1] = { e = e, rank = seen[k], lvl = i + 9, tree = trees[e.tab] and trees[e.tab].name } end
  end
  if #todo == 0 then
    o.done = true
    o.steps[1] = { text = L("Tous les points de ton plan sont placés", "Every point of your plan is placed"), done = true }
    return o
  end
  local placed = 0
  for _, r in pairs(mine) do placed = placed + (num(r) or 0) end
  local free = math.max(0, math.min(51, level() - 9) - placed)
  local function line(t, now)
    local n = ns.LANG == "en" and t.e.en or t.e.name or t.e.en or "?"
    return { text = string.format(now and L("Place un point : %s (%d/%d)", "Spend a point: %s (%d/%d)") or "%s (%d/%d)", n, t.rank, t.e.max or t.rank),
      tip = (t.tree and (ns.Tr(t.tree) .. " · ") or "") .. L("niveau ", "level ") .. t.lvl, quiet = not now or nil }
  end
  o.steps[1] = { text = L("Points placés", "Points spent"), cur = got, need = #order, done = false }
  for i, t in ipairs(todo) do
    local now = i <= free
    local s = line(t, now)
    if not now then s.text = L("Niveau ", "Level ") .. math.max(level() + i - free, 10) .. L(" : ", ": ") .. s.text end
    o.full = o.full or {}
    o.full[i] = s
    if i <= 3 then o.steps[#o.steps + 1] = s end
  end
  if free > 0 then o.now = 2 end
  o.story = (free > 0 and string.format(L("Tu as %s à placer. Ouvre la fenêtre des talents du jeu et suis l'ordre ci-dessous.", "You have %s to spend. Open the game's talent window and follow the order below."),
      ns.N(free, L("point", "point"), L("points", "points")))
    or L("Rien à placer pour l'instant : le prochain point arrive avec ton prochain niveau.", "Nothing to spend for now: the next point comes with your next level."))
  return o
end
-- Un plan commencé pour ta classe, et pas fini ? (page Talents)
function G.talentTodo()
  local token = class()
  return token and ask(ns.TalentPlanNext, token) and true or false
end

---------------------------------------------------------------------------
-- Une recette
---------------------------------------------------------------------------
function G.kinds.craft(g)
  local e = call("RecipeBySpell", g.id)
  if type(e) ~= "table" then return { title = L("Recette inconnue", "Unknown recipe"), steps = {} } end
  local name = call("RecipeTitle", e) or "?"
  local o = { title = name, icon = call("RecipeIcon", e), steps = {}, item = e.item, quality = e.q, open = function() ns:ShowHub("profs"); ask(ns._ShowRecipe, ns, g.id) end }
  -- (une fabrication de plus que le jour où tu l'as suivie : c'est fait)
  if e.item then
    local n = num(call("OwnedCount", e.item)) or 0
    g.had = num(g.had) and math.min(g.had, n) or n
    if n > g.had then o.done = true; o.steps[1] = { text = L("C'est fabriqué", "Crafted"), done = true } return o end
  end
  local known = call("RecipeKnown", e) and true or false
  local label = ask(ns.RecipeLineLabel, e.line) or L("Métier", "Profession")
  local rank = num((call("MyProfessionRanks") or {})[e.line])
  if not known and rank then
    if rank < (e.skill or 0) then o.steps[#o.steps + 1] = { text = label, cur = rank, need = e.skill } end
    local book = e.r and e.r.teach
    if book and (num(call("OwnedCount", book)) or 0) > 0 then o.steps[#o.steps + 1] = { text = L("Lis la recette : elle est dans tes sacs", "Read the recipe: it is in your bags") }
    else
      local t = call("RecipeTeacher", e) or call("RecipeTeacher", e, "v")
      o.steps[#o.steps + 1] = { text = t and string.format(L("Apprends-la chez %s", "Learn it from %s"), near(t)) or L("Trouve la recette", "Find the recipe"), at = spot(t) }
    end
  end
  local cost = 0
  for i = 1, #(e.reag or {}), 2 do
    local s = G.mat(e.reag[i], e.reag[i + 1])
    cost = cost + (s.cost or 0)
    o.steps[#o.steps + 1] = s
  end
  local tools = ask(ns.RecipeToolsText, e.spell)
  local makers = not rank and call("CraftListMakers", e)
  o.steps[#o.steps + 1] = { text = rank and L("Fabrique-la", "Craft it") or type(makers) == "table" and ns.isStr(makers[1]) and string.format(L("Fais-la fabriquer par %s (%s)", "Have %s craft it (%s)"), makers[1], label)
      or string.format(L("Fais-la fabriquer (%s)", "Have it crafted (%s)"), label),
    tip = ns.isStr(tools) and tools or nil }
  o.cost = cost > 0 and cost or nil
  o.reward = e.item and { item = e.item } or { text = name }
  o.story = string.format(L("Réunis les matières, puis fabrique : %s.", "Gather the materials, then craft: %s."), name)
  return o
end
