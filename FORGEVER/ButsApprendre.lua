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
  o.reward = {}
  for i = 1, math.min(3, #list) do o.reward[i] = { spell = list[i].id, text = spell(list[i].id) } end
  o.reward.more = math.max(0, #list - 3)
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
  o.reward = { spell = g.id, text = o.title, icon = o.icon }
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
  o.reward = { text = string.format(L("Ton plan au complet : %d points", "Your full plan: %d points"), #order) }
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
    if book and (num(call("OwnedCount", book)) or 0) > 0 then o.steps[#o.steps + 1] = G.fromBank(book) or { text = L("Lis la recette : elle est dans tes sacs", "Read the recipe: it is in your bags") }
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
  o.reward = e.item and { item = e.item } or { text = name, spell = g.id }
  o.story = string.format(L("Réunis les matières, puis fabrique : %s.", "Gather the materials, then craft: %s."), name)
  return o
end

---------------------------------------------------------------------------
-- Tout le reste de ce qui s'obtient dans FORGEVER (01/01/2027, « on peut suivre tout ce que l'on veut dans l'addon ?
-- Décider si on le veut ou pas ») : un donjon ou un raid, un accès, une monture ou une mascotte, le prochain rang PvP, les
-- livres de la bibliothèque. Chacun a son bouton « Suivre » sur sa page ; rien ne s'ajoute tout seul.
---------------------------------------------------------------------------
local I = "Interface\\Icons\\"
local function hub() return ns.HubEnv and ns.HubEnv.hub end
local function openAccess(key) if ns._OpenAccess then ns._OpenAccess(key) else ns:ShowHub("attune") end end
local function countOf(id) return num(call("OwnedCount", id)) or 0 end
local function money(need) return { text = string.format(L("Réunis %s", "Gather %s"), ns.MoneyText(need)), done = gold() >= need, tip = gold() < need and (L("Il te manque : ", "You are short of: ") .. ns.MoneyText(need - gold())) or nil } end
local function instName(zid) return ns.Tr(ask(ns.InstanceName, zid) or "?") end
local function goStep(zid)
  return { text = string.format(L("Va à : %s", "Go to: %s"), instName(zid)) .. (call("InstanceOpen", zid) == false and L(" (pas encore ouvert)", " (not open yet)") or ""),
    at = G.entrance(zid), done = G.inside(zid), zid = zid }
end
-- L'instance que dit un texte (« Cœur du Magma, sur Lucifron ») : celle dont le nom l'ouvre, le plus long d'abord
local zoneNames
local function zoneNamed(text)
  if not ns.isStr(text) then return nil end
  if not zoneNames or zoneNames.lang ~= ns.LANG then
    zoneNames = { lang = ns.LANG }
    for zid, i in pairs(ns.INSTANCE_INFO or {}) do
      if not i.dungeon then
        zoneNames[ns.Fold(i[4])] = zid
        local n = ask(ns.InstanceName, zid)
        if ns.isStr(n) then zoneNames[ns.Fold(n)] = zid end
      end
    end
  end
  local t, best, long = ns.Fold(text), nil, 0
  for name, zid in pairs(zoneNames) do
    if name ~= "lang" and #name > long and t:sub(1, #name) == name then best, long = zid, #name end
  end
  return best
end
G.zoneNamed = zoneNamed

-- Un donjon ou un raid : ce qu'il faut pour y entrer, du monde, y aller, et ses boss. Les boss vaincus depuis que tu le
-- suis sont retenus sur l'objectif (en une ou plusieurs fois) ; fini quand le dernier boss est tombé, ou tous les autres.
local prep = {} -- (les quêtes à prendre : relues toutes les vingt secondes, le calcul est long)
local function questsFor(zid)
  local t = GetTime and GetTime() or 0
  local k = prep[zid]
  if not k or t - k.t > 20 or t < k.t then
    local r = call("DungeonPrep", zid)
    k = { t = t, take = type(r) == "table" and r.take or {} }
    prep[zid] = k
  end
  return k.take
end
-- (une quête prise, rendue, abandonnée ou retirée de la liste : relue tout de suite)
function G.forgetPrep() prep = {} end
-- Suivi depuis l'onglet « Quêtes » d'un donjon (g.quests) : ses quêtes d'abord, l'une après l'autre. Celle où la flèche mène
-- le reste tant qu'elle est à prendre : une autre devenue plus proche en chemin ne fait pas demi-tour.
local aimed = {}
local function questStep(zid)
  local take = questsFor(zid)
  local q = take[1]
  for _, x in ipairs(take) do if x.step == aimed[zid] then q = x end end
  if q then
    aimed[zid] = q.step
    return { text = string.format(L("Prends la quête « %s »", "Take the quest “%s”"), tostring(q.stepName or q.name)), at = spot(q.at, q.giver or q.stepName or q.name),
      where = (q.giver and q.giver .. " · " or "") .. string.format(L("%d à prendre", "%d to take"), #take) }
  end
  local r = call("DungeonPrep", zid)
  for _, l in ipairs(type(r) == "table" and r.log or {}) do
    if l.onStep then
      local p = ask(ns.QuestObjectiveSpot, l.step)
      return { text = string.format(L("Finis d'abord « %s »", "Finish “%s” first"), tostring(l.stepName or l.name)), at = type(p) == "table" and spot(p, l.stepName or l.name) or nil,
        where = L("Elle est dans ton journal ; la suite vient après", "It is in your log; the rest comes after") }
    end
  end
end
function G.followQuests(zid)
  if not G.has("inst", zid) and not G.follow("inst", zid) then return false end
  local g = G.get("inst", zid)
  g.quests, aimed[zid] = true, nil
  G.forgetPrep()
  G.go(g, true)
  if ns.PrepWindowFollow then ns.PrepWindowFollow(zid) end -- (petite fenêtre, PrepWindow.lua)
  return true
end
local function bossesOf(zid)
  local index, out = call("InstanceIndex"), {}
  for npc in pairs(type(index) == "table" and index[zid] and index[zid].bosses or {}) do
    if npc > 0 and not ask(ns.IsRareBoss, npc) and not ask(ns.BossOtherSide, npc) then out[#out + 1] = npc end
  end
  table.sort(out, function(a, b)
    local x, y = num(ask(ns.BossTurn, a)) or 1e9, num(ask(ns.BossTurn, b)) or 1e9
    if x ~= y then return x < y end
    return a < b
  end)
  return out
end
function G.kinds.inst(g)
  local zid = g.id
  local i = ns.INSTANCE_INFO and ns.INSTANCE_INFO[zid]
  local raid = ask(ns.IsRaidInstance, zid) == true
  local o = { title = instName(zid), icon = raid and I .. "INV_Misc_Head_Dragon_01" or I .. "INV_Misc_Key_10", steps = {}, page = "instances",
    open = function() if ns._OpenInstance then ns._OpenInstance(zid, "boss") end end }
  local bosses, down, final = bossesOf(zid), 0, false
  for _, npc in ipairs(bosses) do
    if ask(ns._DungeonKilled, npc) == true then g.dead = g.dead or {}; g.dead[npc] = true end
    if g.dead and g.dead[npc] then down = down + 1; final = final or ask(ns.IsFinalBoss, npc) == true end
  end
  if final or #bosses > 0 and down == #bosses then
    o.done = true
    o.steps[1] = { text = raid and L("Raid terminé", "Raid cleared") or L("Donjon terminé", "Dungeon cleared"), done = true }
    return o
  end
  local all = {}
  local function add(s, page) if s then if not page then o.steps[#o.steps + 1] = s end; all[#all + 1] = s end end
  if i and level() < i[1] then add({ text = L("Niveau", "Level"), cur = level(), need = i[1] }) end
  -- L'accès et les clés obligatoires
  for _, r in ipairs(raid and ns.RAIDS or {}) do
    local lock = r.zid == zid and call("RaidLock", r.map)
    if type(lock) == "table" then
      local key = lock.a.key
      add({ text = string.format(L("Obtiens l'accès : %s", "Get the access: %s"), ns.Tr(lock.a.name)), cur = lock.done, need = lock.total, count = L("étapes", "steps"),
        tip = L("Il a sa propre suite de quêtes, page « Accès aux raids ».", "It has its own quest chain, on the “Raid access” page."),
        act = function() openAccess(key) end, actText = L("Clic : voir ses étapes", "Click: see its steps") })
    end
  end
  for _, k in ipairs(call("DungeonKeys", zid) or {}) do
    if k.need and not k.have then
      -- (une clé dont les morceaux se trouvent dans l'instance même n'empêche pas d'y aller ; une clé qui a sa suite de
      -- quêtes : un clic sur la page de l'objectif l'ouvre)
      local key
      for _, a in ipairs(ns.ATTUNEMENTS or {}) do for _, it in ipairs(a.items or {}) do if it == k.item then key = a.key end end end
      add({ text = string.format(L("Obtiens la clé : %s", "Get the key: %s"), (G.itemName(k.item))), cur = k.ph, need = k.pn, item = k.item, tip = k.text, quiet = k.pn and true or nil,
        act = key and function() openAccess(key) end or nil, actText = key and L("Clic : voir ses étapes", "Click: see its steps") or nil })
    end
  end
  -- Ses quêtes : l'une après l'autre si tu l'as demandé ; sinon dites, sans t'y envoyer d'office
  local first = g.quests and not G.inside(zid) and questStep(zid)
  if first then table.insert(o.steps, 1, first); table.insert(all, 1, first) end
  local take = not g.quests and questsFor(zid) or {}
  if #take > 0 then
    local q = take[1]
    add({ text = string.format(L("Quêtes à prendre avant : %d", "Quests to take first: %d"), #take), quiet = true, at = spot(q.at, q.giver or q.stepName or q.name),
      where = L("Si tu veux : ", "If you like: ") .. tostring(q.stepName or q.name) .. (q.giver and (" · " .. q.giver) or ""),
      tip = L("Toutes ses quêtes sont sur sa page, onglet « Quêtes ».", "All its quests are on its page, “Quests” tab.") }, true)
  end
  add(G.group(zid)); add(goStep(zid))
  if #bosses > 0 then
    local nextOne
    for _, npc in ipairs(bosses) do
      local dead = g.dead and g.dead[npc] or false
      local name = ask(ns.NpcName, npc) or "?"
      if not dead then nextOne = nextOne or name end
      all[#all + 1] = { text = string.format(L("Vaincs %s", "Defeat %s"), name), done = dead, boss = true }
    end
    o.steps[#o.steps + 1] = { text = L("Boss vaincus", "Bosses defeated"), cur = down, need = #bosses, where = nextOne and (L("Le prochain : ", "Next: ") .. nextOne) or nil }
  else add({ text = L("Bats tous ses boss", "Defeat all its bosses") }) end
  o.all = all
  local size = i and i[3] or 5
  if #bosses > 0 then o.reward = { text = string.format(L("Le butin de ses %d boss", "The loot of its %d bosses"), #bosses), icon = I .. "INV_Box_02" } end
  o.story = string.format(raid and L("Un raid pour %d joueurs. ", "A raid for %d players. ") or L("Un donjon pour %d joueurs. ", "A dungeon for %d players. "), size)
    .. L("Forme ton groupe, suis la flèche jusqu'à l'entrée, puis bats ses boss : les vaincus se cochent tout seuls.", "Form your group, follow the arrow to the entrance, then defeat its bosses: they get ticked off by themselves.")
  return o
end

-- Un accès de raid, une clé ou le set de donjon amélioré. L'étape du moment vient de ton journal ; des étapes faisables dans
-- n'importe quel ordre : la plus proche d'abord.
local function accessOf(key)
  for _, a in ipairs(ns.ATTUNEMENTS or {}) do if a.key == key then return a end end
  local set = ask(ns.DungeonSet)
  return type(set) == "table" and set.key == key and set or nil
end
-- Ce qu'il y a à faire pour une étape : { étapes, lieu }
local accessStep
function accessStep(x)
  local st, out = x.step, {}
  local name = ns.Tr(ask(ns.AttStepName, st) or "?")
  local zid = st.inst
  local function inside(z) out[#out + 1] = G.group(z); out[#out + 1] = goStep(z) end
  -- (un objet qui ne tombe qu'avec sa quête : la quête d'abord, et seulement elle)
  if st.quest and not G.onQuest(st.quest) then
    for _, a in ipairs(ns.ATTUNEMENTS) do for _, y in ipairs(call("AttuneSteps", a) or {}) do if y.q and y.q[1] == st.quest then return accessStep({ step = y }) end end end
  end
  if st.item then
    zid = zid or zoneNamed(st.z)
    if zid then inside(zid) end
    out[#out + 1] = { text = string.format(L("Obtiens : %s", "Get: %s"), name), item = st.item, at = st.go and { map = st.go[1], x = st.go[2], y = st.go[3], label = name } or nil, where = st.z and ns.Tr(st.z) or nil, tip = st.how and ns.Tr(st.how) or nil }
  elseif st.rep then
    local _, _, cur, max = ask(ns._FactionProgress, st.rep[1])
    out[#out + 1] = { text = name, cur = num(cur), need = num(cur) and num(max) or nil, where = st.z and ns.Tr(st.z) or nil, tip = st.how and ns.Tr(st.how) or nil }
  else
    local aq = ask(ns.AttuneQuest, st)
    for _, b in ipairs(st.bring or {}) do out[#out + 1] = G.mat(b[1], b[2]) end
    if st.po then out[#out + 1] = money(st.po * 10000) end
    local doing
    for _, q in ipairs(st.q or {}) do doing = doing or G.questSteps(q) end
    if doing then for _, s in ipairs(doing) do out[#out + 1] = s end
    else
      if aq and num(aq.req) and aq.req > level() then out[#out + 1] = { text = L("Niveau", "Level"), cur = level(), need = aq.req } end
      local from = aq and aq.s
      local at = st.go and { map = st.go[1], x = st.go[2], y = st.go[3], label = from and from.who or name } or from and not from.inst and spot(from, from.who or name) or nil
      -- (le donneur est dans une instance : il faut y entrer, donc un groupe)
      local z = not at and (st.q and G.questZone(st.q[1]) or from and from.inst and zoneNamed(from.inst) or zoneNamed(st.z)) or nil
      if z then inside(z) end
      out[#out + 1] = { text = string.format(L("Prends « %s »", "Take “%s”"), name) .. (from and ns.isStr(from.who) and (L(" : ", ": ") .. from.who) or ""), at = at,
        where = at and G.mapName(at.map) or st.z and ns.Tr(st.z) or nil, tip = aq and aq.obj or nil }
    end
  end
  return out
end
function G.kinds.att(g)
  local a = accessOf(g.id)
  local o = { title = a and ns.Tr(a.name) or L("Accès", "Access"), icon = I .. "INV_Misc_Key_03", steps = {}, page = "attune",
    open = function() openAccess(g.id) end }
  local p = a and call("AttuneProgress", a)
  if type(p) ~= "table" then o.steps[1] = { text = L("Pas pour ce personnage", "Not for this character") } return o end
  o.name = o.title
  -- (ce que tu as corrigé à la main sur la page des accès passe avant ce que l'addon a lu)
  local rec = (call("MyChars") or {})[ns.GuildMe and ns.GuildMe() or ns.charKey]
  local said = type(rec) == "table" and type(rec.attManual) == "table" and rec.attManual[a.key]
  if said == true or p.done and said ~= false then
    o.done = true
    o.steps[1] = { text = a.set and L("Ton set est amélioré", "Your set is upgraded") or L("Accès obtenu", "Access earned"), done = true }
    return o
  end
  if p.total == 0 or not p.next then o.steps[1] = { text = L("À obtenir en jeu", "To get in the game") } return o end
  o.title = o.name .. " · " .. p.count .. "/" .. p.total
  -- Les étapes faisables maintenant : la prochaine, et celles qui la suivent si l'ordre est libre
  local free = {}
  for i = p.next, #p.steps do
    local x = p.steps[i]
    if x.state ~= "done" and not x.step.opt then
      if #free > 0 and not (x.step.par and p.steps[p.next].step.par) then break end
      local c = { key = i, i = i, steps = accessStep(x) }
      for _, s in ipairs(c.steps) do if not s.done and s.at then c.at = s.at break end end
      free[#free + 1] = c
    end
  end
  local lead = free[G.near(g, free) or 1]
  for _, s in ipairs(lead.steps) do o.steps[#o.steps + 1] = s end
  o.all = {}
  for i, x in ipairs(p.steps) do
    if i == lead.i then for _, s in ipairs(lead.steps) do o.all[#o.all + 1] = s end
    elseif x.state == "done" or not x.step.opt then
      o.all[#o.all + 1] = { text = ns.Tr(ask(ns.AttStepName, x.step) or "?"), done = x.state == "done", where = x.step.z and ns.Tr(x.step.z) or nil }
    end
  end
  o.reward = { text = a.set and L("Ton set amélioré", "Your upgraded set") or o.name, icon = o.icon }
  o.story = (a.set and L("Tes pièces de donjon deviennent leur version améliorée. ", "Your dungeon pieces become their upgraded version. ")
    or a.kind == "key" and L("Une clé à obtenir. ", "A key to earn. ") or a.kind == "raid" and L("Sans cet accès, tu n'entres pas dans le raid. ", "Without this access, you cannot enter the raid. ") or "")
    .. string.format(L("Étape %d sur %d : la flèche suit la quête du moment.", "Step %d of %d: the arrow follows the current quest."), lead.i, p.total)
  return o
end

-- Une monture ou une mascotte (« m123 », « p45 ») : ce qu'elle demande, puis la façon la plus simple de l'avoir. Plusieurs
-- marchands : le plus proche.
local WAYS = { "s", "v", "q", "d", "c", "b", "g", "n" }
function G.kinds.coll(g)
  local kind, id = tostring(g.id):match("^(%a)(%d+)$")
  id = tonumber(id)
  local e, game = id and ask(ns.CollectionEntry, kind, id), id and ask(ns.CollectionGame, kind, id)
  local name = game and game.name or e and (ns.LANG == "en" and e.en or e.fr) or "?"
  local o = { title = name, icon = game and game.icon or e and e.item and ask((C_Item and C_Item.GetItemIconByID) or GetItemIcon, e.item)
      or I .. (kind == "m" and "Ability_Mount_RidingHorse" or "INV_Box_PetCarrier_01"), steps = {}, page = "collection",
    open = function() if ns._CollectionView then ns._CollectionView.kind, ns._CollectionView.open = kind, g.id end; ns:ShowHub("collection") end }
  if game and game.owned then o.done = true; o.steps[1] = { text = L("Elle est à toi", "It is yours"), done = true } return o end
  if e and e.item and countOf(e.item) > 0 then o.steps[1] = G.fromBank(e.item) or { text = L("Apprends-la : elle est dans tes sacs", "Learn it: it is in your bags"), item = e.item } return o end
  local row = { kind = kind, id = id, name = name, e = e, game = game }
  local by = {}
  for _, s in ipairs(ask(ns.CollectionSources, row) or {}) do
    if not s.other then by[s.kind] = by[s.kind] or {}; table.insert(by[s.kind], s) end
  end
  local how
  for _, k in ipairs(WAYS) do if by[k] then how = how or k end end
  local list = {}
  for i, s in ipairs(how and by[how] or {}) do list[i] = { key = s.text, s = s, at = s.x and (s.x > 0 or s.y > 0) and spot(s, s.name) or nil } end
  local pick = list[#list > 0 and G.near(g, list) or 1]
  local s, at = pick and pick.s, pick and pick.at
  if e and num(e.level) and e.level > level() then o.steps[1] = { text = L("Niveau", "Level"), cur = level(), need = e.level } end
  local rep = ask(ns.CollectionRep, row)
  if type(rep) == "table" and (how == "v" or how == "s" or not how) then
    G.repSteps(o.steps, rep.id, rep.need) -- (comment la monter : ButsSortes.lua)
  end
  if not s then o.steps[#o.steps + 1] = { text = L("Provenance pas encore connue", "Source not known yet"), tip = L("Ouvre le marchand qui la vend : l'addon retiendra où il est.", "Open the merchant who sells it: the addon will remember where.") }
  elseif how == "v" or how == "s" then
    local price = num(s.price) and s.price > 0 and s.price or e and num(e.price) and e.price > 0 and e.price or nil
    if price then o.steps[#o.steps + 1] = money(price); o.cost = price end
    o.steps[#o.steps + 1] = { text = string.format(L("Achète-la à %s", "Buy it from %s"), s.text), at = at }
  elseif how == "q" then
    for _, x in ipairs(G.questSteps(s.quest) or {}) do o.steps[#o.steps + 1] = x end
    if not G.onQuest(s.quest) then
      local giver, zone = ask(ns.QuestGiverAt, s.quest), G.questZone(s.quest)
      o.steps[#o.steps + 1] = { text = string.format(L("Prends la quête « %s »", "Take the quest “%s”"), s.text), at = spot(giver), where = type(giver) == "table" and near(giver) or nil }
      if zone then o.steps[#o.steps + 1] = G.group(zone) end
      o.steps[#o.steps + 1] = { text = L("Termine-la", "Complete it") }
    end
  elseif how == "d" then
    local zone = zoneNamed(s.place)
    if zone then o.steps[#o.steps + 1] = G.group(zone); o.steps[#o.steps + 1] = goStep(zone) end
    o.steps[#o.steps + 1] = { text = string.format(L("Butin de %s", "Loot from %s"), s.text) .. (s.chance and (" · " .. ns._CollectionPct(s.chance)) or ""), at = at }
  elseif how == "c" then o.steps[#o.steps + 1] = { text = string.format(L("Fais-la fabriquer (%s)", "Have it crafted (%s)"), s.text) }
  else o.steps[#o.steps + 1] = { text = how == "b" and (L("Dans : ", "Inside: ") .. s.text .. (s.chance and (" · " .. ns._CollectionPct(s.chance)) or "")) or s.text } end
  o.reward = e and e.item and { item = e.item } or { text = name }
  local where = ask(ns.CollectionWhere, row)
  o.story = (kind == "m" and L("Tu veux cette monture. ", "You want this mount. ") or L("Tu veux cette mascotte. ", "You want this pet. ")) .. (ns.isStr(where) and where .. "." or "")
  return o
end

-- Le prochain rang PvP : les points, et combien de parties il reste d'après celles que tu as déjà jouées
function G.kinds.rank(g)
  local want, st = g.id, ask(ns.PvPRankState)
  local horde = ask(UnitFactionGroup, "player") == "Horde"
  local name = call("PvPRankTitle", want, horde, true)
  local o = { title = L("Rang PvP ", "PvP rank ") .. want .. (ns.isStr(name) and name ~= "" and (" · " .. name) or ""), icon = I .. (horde and "INV_BannerPVP_01" or "INV_BannerPVP_02"), steps = {}, page = "pvp",
    open = function() if ns._PvpHome then ns._PvpHome() end; ns:ShowHub("pvp") end }
  local rank = num(call("PvPRank")) or 0
  if rank >= want then o.done = true; o.steps[1] = { text = L("Rang atteint", "Rank reached"), done = true } return o end
  if type(st) ~= "table" then o.steps[1] = { text = L("Rang PvP", "PvP rank"), cur = rank, need = want } return o end
  local from = num(call("PvPRankTotal", rank)) or 0
  local need = want == rank + 1 and st.max or (num(call("PvPRankTotal", want)) or 0) - from
  local left = math.max(0, need - st.cur)
  o.steps[1] = { text = L("Points de rang", "Rank points"), cur = st.cur, need = need }
  for _, x in ipairs(left > 0 and ask(ns.PvPRankNeeds, left) or {}) do
    if x.key == "w" and x.games then
      o.steps[2] = { text = string.format(L("Environ %s en champ de bataille", "About %s in battlegrounds"), ns.N(x.games, L("victoire", "win"), L("victoires", "wins"))), quiet = true,
        tip = string.format(L("D'après tes dernières parties : %d points par victoire. La vallée d'Alterac n'en rapporte aucun.", "From your latest games: %d points per win. Alterac Valley gives none."), x.pts) }
    end
  end
  if num(st.room) and st.room < left then
    o.steps[#o.steps + 1] = { text = st.room > 0 and string.format(L("Cette semaine : encore %s points possibles", "This week: %s more points possible"), ns.BigNum(st.room))
      or L("Plafond de la semaine atteint", "Weekly cap reached"), quiet = true, tip = L("Le reste s'ouvre à la remise à zéro de la semaine.", "The rest opens at the weekly reset.") }
  end
  o.reward = {}
  for i, x in ipairs(call("PvPRewards", want) or {}) do if i <= 3 and ns.isStr(x.text) then o.reward[i] = { text = ns.Tr(x.text), icon = x.icon } end end
  o.story = L("Les champs de bataille donnent des points de rang, plus encore pendant l'appel aux armes.", "Battlegrounds give rank points, even more during the call to arms.")
  return o
end
-- Le rang à suivre maintenant (nil : au maximum, ou pas encore lu par le jeu)
function G.nextRank()
  local st = ask(ns.PvPRankState)
  return type(st) == "table" and not st.top and st.rank + 1 or nil
end

-- Les livres de la bibliothèque : le plus proche d'abord, puis les rapporter
function G.kinds.books(g)
  local o = { title = L("Livres de bibliothèque", "Library books"), icon = I .. "INV_Misc_Book_09", steps = {}, page = "books" }
  local books, n = ask(ns.LibraryBooks)
  if type(books) ~= "table" or type(n) ~= "table" or #books == 0 then o.steps[1] = { text = L("Livres pas encore lus", "Books not read yet") } return o end
  o.name, o.title = o.title, o.title .. " · " .. n.done .. "/" .. #books
  if n.done == #books then o.done = true; o.steps[1] = { text = L("Tous les livres sont rapportés", "Every book is turned in"), done = true } return o end
  local who = ask(ns.Librarian)
  local carry, all, open = n.bag + n.bank, {}, {}
  for _, b in ipairs(books) do
    local zone = G.mapName(b.map)
    local s = { text = b.title, done = b.state ~= "todo", at = spot(b, b.title), any = true, where = ns.isStr(b.where) and b.where ~= "" and ((zone and zone .. " · " or "") .. b.where) or zone }
    all[#all + 1] = s
    if not s.done then open[#open + 1] = { key = b.title, at = s.at, s = s } end
  end
  table.sort(open, function(a, b) return G.way(a.at) < G.way(b.at) end)
  local back = carry > 0 and who and { text = string.format(L("Rapporte %s à %s", "Turn in %s to %s"), ns.N(carry, L("livre", "book"), L("livres", "books")), who.name or "?"), at = spot(who), where = G.mapName(who.map), any = true } or nil
  if back then table.insert(open, { key = "back", at = back.at, s = back }); table.insert(all, 1, back) end
  local lead = G.near(g, open)
  if lead then table.insert(open, 1, table.remove(open, lead)) end
  for i = 1, math.min(3, #open) do o.steps[i] = open[i].s end
  if #open > 3 then o.steps[4] = { text = string.format(L("et %d de plus", "and %d more"), #open - 3), quiet = true } end
  o.now, o.all = 1, all
  o.reward = { text = L("Un objet au choix à chaque palier", "An item of your choice at each tier"), icon = I .. "INV_Misc_Gift_02" }
  o.story = L("Trouve les livres dans le monde et rapporte-les au bibliothécaire de ta capitale : il t'offre un objet au choix à chaque palier.", "Find the books in the world and bring them to your capital's librarian: you get an item of your choice at each tier.")
  return o
end
