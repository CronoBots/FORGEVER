local ADDON, ns = ...

-- Planificateur de talents de toutes les classes (page Talents › Planifier). Les arbres viennent de
-- TalentClassesData.lua (talentsforever.com, CC BY 4.0) ; noms, icônes et descriptions des talents : ceux du jeu, par
-- leur sort. Comportement étudié dans OneForAll (GPL-3), écrit ici pour FORGEVER.
--  * Deux plans par classe, gardés pour le compte. Un plan est la suite des points dans l'ordre des clics : le niveau
--    où chaque point se prend en découle (le premier au niveau 10).
--  * Règles du jeu : 51 points, 5 points par rangée dans l'arbre, prérequis au rang maximum. Chaque étape de la suite
--    doit les respecter (on ne retire pas un point dont d'autres dépendent).
--  * Codes de build : liens de talentsforever.com, de wowforevertalents.com et de Wowhead (talent-calc), et notre
--    texte « FORGEVER2:… » (un chiffre par talent, dans l'ordre arbre, rangée, colonne ; arbres séparés par « - » ; puis
--    l'ordre des points : pour chacun, le numéro de l'arbre et la lettre du talent). L'ancien « FORGEVER1:… », sans
--    ordre, se lit toujours. Le format des liens Wowhead est celui de son calculateur Classic (chiffres par arbre) :
--    le site refuse les lectures automatiques, il n'a pas pu être relu pour Forever (24/12/2026).
--  * Rien n'est jamais appris dans le jeu : le plan sert de modèle.

local MAX_POINTS = 51
local QUESTION = "Interface\\Icons\\INV_Misc_QuestionMark"
local cache = {}

local function spellName(id)
  local ok, n = pcall(C_Spell and C_Spell.GetSpellName or GetSpellInfo or function() end, id)
  return ok and ns.isStr(n) and n or nil
end
local function spellIcon(id)
  local ok, t = pcall(C_Spell and C_Spell.GetSpellTexture or GetSpellTexture or function() end, id)
  return ok and t or nil
end
local function both(s)
  local fr, en = tostring(s):match("^(.-)|(.*)$")
  return fr and ns.FrEn(fr, en) or s
end

-- Classes, la tienne d'abord : { { token, nom } }
function ns.TalentPlanClasses()
  local _, mine = UnitClass("player")
  local out = {}
  for token in pairs(ns.TALENT_CLASSES or {}) do out[#out + 1] = token end
  table.sort(out, function(a, b)
    if a == mine then return b ~= mine elseif b == mine then return false end
    return (ns.TALENT_CLASSES[a].id or 0) < (ns.TALENT_CLASSES[b].id or 0)
  end)
  return out
end

-- Arbres d'une classe, au format de la grille des talents : { { tab, name, icon, spent, talents = { e } }, all = { [code] = e } }
-- e : { tab, index, code, tier, column, max, spell, name, icon, rank, prereq = { tier, column }, pre = e }
function ns.TalentClassTrees(token)
  local d = ns.TALENT_CLASSES and ns.TALENT_CLASSES[token]
  if not d then return nil end
  local trees = cache[token]
  if not trees then
    trees = { all = {} }
    for i = 1, 3 do trees[i] = { tab = i, name = both(d.trees[i] or ("Arbre " .. i)), spent = 0, talents = {} } end
    for k, r in ipairs(d.t) do
      local e = { tab = r[1], index = k, code = k, tier = r[2], column = r[3], max = r[4], spell = r[5] > 0 and r[5] or nil, en = r[6], rank = 0 }
      trees.all[k] = e
      table.insert(trees[r[1]].talents, e)
    end
    for k, r in ipairs(d.t) do
      local p = r[7] > 0 and trees.all[r[7]]
      if p then trees.all[k].pre = p; trees.all[k].prereq = { tier = p.tier, column = p.column } end
    end
    cache[token] = trees
  end
  -- Noms et icônes du jeu (relus tant qu'il ne les a pas donnés)
  for _, e in ipairs(trees.all) do
    if not e.named then
      local n = e.spell and spellName(e.spell)
      e.name, e.icon, e.named = n or e.en, e.spell and spellIcon(e.spell) or QUESTION, n ~= nil
    end
  end
  for i = 1, 3 do
    local last = trees[i].talents[#trees[i].talents]
    trees[i].icon = last and last.icon or QUESTION
  end
  return trees
end

---------------------------------------------------------------------------
-- Plans : ns.db.talentPlanner[classe] = { cur = 1 | 2, [1] = { order = { code… } }, [2] = … }
---------------------------------------------------------------------------
local function store()
  ns.db.talentPlanner = ns.db.talentPlanner or {}
  return ns.db.talentPlanner
end
function ns.TalentPlanSlot(token, set)
  local s = store()
  s[token] = s[token] or { cur = 1 }
  if set == 1 or set == 2 then s[token].cur = set end
  return s[token].cur or 1
end
local upkeep
function ns.TalentPlanOf(token, slot)
  local s = store()
  s[token] = s[token] or { cur = 1 }
  slot = slot or s[token].cur or 1
  s[token][slot] = s[token][slot] or { order = {} }
  upkeep(token, s[token][slot])
  return s[token][slot], slot
end
local function ranksOf(order, upto)
  local r = {}
  for i = 1, math.min(upto or #order, #order) do local k = order[i]; r[k] = (r[k] or 0) + 1 end
  return r
end
ns.TalentPlanRanks = function(plan) return ranksOf(plan.order) end
-- Points par arbre : { a, b, c }
function ns.TalentPlanSplit(token, ranks)
  local trees, out = ns.TalentClassTrees(token), { 0, 0, 0 }
  for code, n in pairs(ranks) do local e = trees and trees.all[code]; if e then out[e.tab] = out[e.tab] + n end end
  return out
end
-- Les rangs respectent-ils les règles ? false, raison, talent fautif
local function check(trees, r)
  for _, e in ipairs(trees.all) do
    local n = r[e.code] or 0
    if n > 0 then
      if n > e.max then return false, "max", e end
      local below = 0
      for _, o in ipairs(trees[e.tab].talents) do if o.tier < e.tier then below = below + (r[o.code] or 0) end end
      if below < (e.tier - 1) * 5 then return false, "tier", e end
      if e.pre and (r[e.pre.code] or 0) < e.pre.max then return false, "pre", e end
    end
  end
  return true
end
-- Toute la suite (chaque étape) est-elle possible ?
local function orderOK(trees, order)
  if #order > MAX_POINTS then return false end
  local r = {}
  for _, k in ipairs(order) do
    if not trees.all[k] then return false end
    r[k] = (r[k] or 0) + 1
    if not check(trees, r) then return false end
  end
  return true
end
---------------------------------------------------------------------------
-- Un plan enregistré reste lisible quand le jeu change ses arbres (24/12/2026)
--  * Chaque point est aussi gardé par sa case (« arbre:rangée:colonne », plan.at) : si une mise à jour ajoute, retire
--    ou déplace un talent, les numéros de la liste générée se décalent, mais les cases retrouvent les bons talents.
--  * Un point devenu impossible (rang maximum réduit : Volonté de fer 5 → 3 ; case disparue) est retiré, les autres
--    restent, dans l'ordre. Avant, un tel plan ne se modifiait plus du tout.
--  * plan.fixed : nombre de points retirés, que la page dit une fois (ns.TalentPlanFixed).
---------------------------------------------------------------------------
local function posOf(e) return e.tab .. ":" .. e.tier .. ":" .. e.column end
local function sync(token, plan)
  local trees = ns.TalentClassTrees(token)
  if not trees then return end
  local at = {}
  for i, k in ipairs(plan.order) do local e = trees.all[k]; at[i] = e and posOf(e) or "" end
  plan.at = at
end
local seenPlan = setmetatable({}, { __mode = "k" })
upkeep = function(token, plan)
  if seenPlan[plan] then return end
  local trees = ns.TalentClassTrees(token)
  if not trees then return end
  seenPlan[plan] = true
  if type(plan.order) ~= "table" then plan.order = {} end
  local order, lost = plan.order, 0
  -- Cases gardées : elles font foi sur les numéros
  if type(plan.at) == "table" and #plan.at == #order and #order > 0 then
    local byPos = {}
    for _, e in ipairs(trees.all) do byPos[posOf(e)] = e.code end
    local fresh, moved = {}, false
    for i, p in ipairs(plan.at) do
      local k = byPos[p]
      if k ~= order[i] then moved = true end
      if k then fresh[#fresh + 1] = k else lost = lost + 1 end
    end
    if moved then order = fresh end
  end
  -- Règles : chaque point rejoué, celui que les arbres d'aujourd'hui refusent est retiré
  if not orderOK(trees, order) then
    local r, kept = {}, {}
    for _, k in ipairs(order) do
      local ok = trees.all[k] ~= nil and #kept < MAX_POINTS
      if ok then
        r[k] = (r[k] or 0) + 1
        if not check(trees, r) then ok = false; r[k] = r[k] > 1 and r[k] - 1 or nil end
      end
      if ok then kept[#kept + 1] = k else lost = lost + 1 end
    end
    order = kept
  end
  plan.order = order
  if lost > 0 then plan.fixed = (ns.isNum(plan.fixed) and plan.fixed or 0) + lost end
  sync(token, plan)
end
-- Points retirés d'un plan par une mise à jour du jeu : le nombre, une seule fois (la page le dit), sinon nil
function ns.TalentPlanFixed(token, slot)
  local plan = ns.TalentPlanOf(token, slot)
  local n = plan.fixed
  plan.fixed = nil
  return ns.isNum(n) and n > 0 and n or nil
end
local function whyText(why, e)
  if why == "pre" then return string.format(ns.FrEn("Il faut d'abord %s au rang maximum.", "First put %s at its maximum rank."), e.pre.name)
  elseif why == "tier" then return string.format(ns.FrEn("Il faut %d points plus haut dans cet arbre.", "You need %d points higher in this tree."), (e.tier - 1) * 5)
  elseif why == "max" then return ns.FrEn("Ce talent est déjà au rang maximum.", "This talent is already at its maximum rank.") end
end
-- Un point de plus (clic) : true, ou false et la raison
function ns.TalentPlanAdd(token, code)
  local trees, plan = ns.TalentClassTrees(token), ns.TalentPlanOf(token)
  local e = trees and trees.all[code]
  if not e then return false end
  if #plan.order >= MAX_POINTS then return false, ns.FrEn("Les 51 points sont placés.", "All 51 points are placed.") end
  local r = ranksOf(plan.order)
  if (r[code] or 0) >= e.max then return false, whyText("max", e) end
  r[code] = (r[code] or 0) + 1
  local ok, why, bad = check(trees, r)
  if not ok then return false, whyText(why, bad) end
  plan.order[#plan.order + 1] = code
  sync(token, plan)
  return true
end
-- Un point de moins (clic droit) : le dernier pris dans ce talent, si rien n'en dépend
function ns.TalentPlanRemove(token, code)
  local trees, plan = ns.TalentClassTrees(token), ns.TalentPlanOf(token)
  for i = #plan.order, 1, -1 do
    if plan.order[i] == code then
      local copy = {}
      for j, k in ipairs(plan.order) do if j ~= i then copy[#copy + 1] = k end end
      if not orderOK(trees, copy) then
        return false, ns.FrEn("D'autres points en dépendent : retire-les d'abord.", "Other points depend on it: remove them first.")
      end
      table.remove(plan.order, i)
      sync(token, plan)
      return true
    end
  end
  return false
end
function ns.TalentPlanClear(token)
  local plan = ns.TalentPlanOf(token)
  plan.order = {}
  sync(token, plan)
end
-- Niveaux de chaque talent : { [e] = { premier, dernier } } (1er point au niveau 10)
function ns.TalentPlanLevels(token)
  local trees, plan, out = ns.TalentClassTrees(token), ns.TalentPlanOf(token), {}
  for i, k in ipairs(plan.order) do
    local e = trees.all[k]
    if e then
      local o = out[e]
      if o then o[2] = i + 9 else out[e] = { i + 9, i + 9 } end
    end
  end
  return out
end

---------------------------------------------------------------------------
-- Codes de build
---------------------------------------------------------------------------
-- Talents d'un arbre dans l'ordre des codes (rangée, colonne)
local function codeList(trees, tab)
  local list = {}
  for _, e in ipairs(trees.all) do if e.tab == tab then list[#list + 1] = e end end
  table.sort(list, function(a, b) if a.tier ~= b.tier then return a.tier < b.tier end return a.column < b.column end)
  return list
end
function ns.TalentPlanCode(token)
  local trees, plan = ns.TalentClassTrees(token), ns.TalentPlanOf(token)
  if not trees then return nil end
  local r, parts, sums = ranksOf(plan.order), {}, {}
  for tab = 1, 3 do
    local d, n = {}, 0
    for k, e in ipairs(codeList(trees, tab)) do d[k] = tostring(r[e.code] or 0); n = n + (r[e.code] or 0) end
    parts[tab] = (table.concat(d):gsub("0+$", "")); sums[tab] = n
  end
  -- L'ordre des points (24/12/2026) : arbre (1 à 3) et lettre du talent dans son arbre, point après point
  local at, seq = {}, {}
  for tab = 1, 3 do for k, e in ipairs(codeList(trees, tab)) do at[e.code] = tab .. string.char(96 + k) end end
  for i, c in ipairs(plan.order) do seq[i] = at[c] or "" end
  return string.format("FORGEVER2:%s:%d/%d/%d:%s:%s", token, sums[1], sums[2], sums[3], table.concat(parts, "-"), table.concat(seq))
end
-- Texte collé → classe, { [code] = rang }, et l'ordre des points quand le texte le donne ; ou nil, raison
function ns.TalentParseBuild(text)
  text = ns.isStr(text) and text:gsub("%s", "") or ""
  local token, codes, seq
  local own = text:match("^FORGEVER1:(.+)$") or text:match("^OFA1:(.+)$")
  local own2 = text:match("^FORGEVER2:(.+)$")
  if own2 then
    local parts = {}
    for p in (own2 .. ":"):gmatch("([^:]*):") do parts[#parts + 1] = p end
    token, codes, seq = parts[1], parts[3], parts[4]
  elseif own then
    local parts = {}
    for p in (own .. ":"):gmatch("([^:]*):") do parts[#parts + 1] = p end
    token, codes = parts[1], parts[#parts]
  elseif text:lower():find("wowhead.com", 1, true) and text:lower():find("talent-calc/", 1, true) then
    token, codes = text:lower():match("talent%-calc/(%a+)/([%d%-]+)")
  elseif text:lower():find("wowforevertalents", 1, true) then
    token = text:lower():match("wowforevertalents%.com/(%a+)")
    codes = text:match("[?&][tT]=([%w%-]+)")
    codes = codes and codes:gsub("^%a+", "")
  elseif text:lower():find("talentsforever", 1, true) then
    token, codes = text:lower():match("talentsforever%.com/(%a+)/%d+/([%w%-]+)")
  else
    return nil, ns.FrEn("Colle un lien de talentsforever.com, de wowforevertalents.com ou de Wowhead, ou un texte de build de FORGEVER.",
      "Paste a talentsforever.com, wowforevertalents.com or Wowhead link, or a FORGEVER build text.")
  end
  token = token and token:upper()
  local trees = token and ns.TalentClassTrees(token)
  if not trees then return nil, ns.FrEn("Classe inconnue dans ce build.", "Unknown class in this build.") end
  if not codes then return nil, ns.FrEn("Aucun talent dans ce build.", "No talents in this build.") end
  local parts = {}
  for p in (codes .. "-"):gmatch("([^%-]*)%-") do parts[#parts + 1] = p end
  local ranks, total = {}, 0
  local wrong = ns.FrEn("Ce build ne correspond pas aux arbres actuels (autre version du jeu ?).", "This build does not fit the current trees (another game version?).")
  for tab = 1, 3 do
    local digits, list = parts[tab] or "", codeList(trees, tab)
    if not digits:match("^%d*$") then return nil, ns.FrEn("Format de build inconnu.", "Unknown build format.") end
    if #digits > #list then return nil, wrong end
    for k = 1, #digits do
      local n = tonumber(digits:sub(k, k))
      if n > list[k].max then return nil, wrong end
      if n > 0 then ranks[list[k].code] = n; total = total + n end
    end
  end
  if total > MAX_POINTS then return nil, ns.FrEn("Ce build a plus de 51 points.", "This build has more than 51 points.") end
  -- (un build vide effaçait le plan ouvert en disant « Build importé », 24/12/2026)
  if total == 0 then return nil, ns.FrEn("Aucun talent dans ce build.", "No talents in this build.") end
  if not check(trees, ranks) then return nil, wrong end
  -- L'ordre des points, s'il est donné et qu'il dit bien ces rangs ; sinon il est refait (arbre par arbre)
  local order
  if ns.isStr(seq) and seq ~= "" then
    local lists, got = { codeList(trees, 1), codeList(trees, 2), codeList(trees, 3) }, {}
    order = {}
    for tab, letter in seq:gmatch("([1-3])(%l)") do
      local e = lists[tonumber(tab)][letter:byte() - 96]
      if not e then order = nil break end
      order[#order + 1] = e.code; got[e.code] = (got[e.code] or 0) + 1
    end
    if order and #order * 2 ~= #seq then order = nil end
    if order then
      for c, n in pairs(ranks) do if got[c] ~= n then order = nil break end end
      if order then for c in pairs(got) do if not ranks[c] then order = nil break end end end
    end
  end
  return token, ranks, order
end
-- Rangs → suite de points possible : arbre par arbre, rangée par rangée
local function orderFrom(trees, ranks)
  local order = {}
  for tab = 1, 3 do
    for _, e in ipairs(codeList(trees, tab)) do
      for _ = 1, ranks[e.code] or 0 do order[#order + 1] = e.code end
    end
  end
  return order
end
-- Remplace le plan ouvert par ces rangs : true, ou false et la raison
function ns.TalentPlanSet(token, ranks, given)
  local trees = ns.TalentClassTrees(token)
  if not trees then return false end
  -- (l'ordre du build importé est gardé quand il respecte les règles ; sinon arbre par arbre)
  local order = type(given) == "table" and orderOK(trees, given) and given or orderFrom(trees, ranks)
  if not orderOK(trees, order) then return false, ns.FrEn("Ce build ne respecte pas les règles des talents.", "This build breaks the talent rules.") end
  local plan = ns.TalentPlanOf(token)
  plan.order = order
  sync(token, plan)
  return true
end
-- Tes talents appris (ta classe), rangés comme le plan : { [code] = rang }, ou nil si l'arbre du jeu ne correspond pas
function ns.TalentMineByCode(token)
  local _, mine = UnitClass("player")
  if token ~= mine or not ns.TalentTrees then return nil end
  return ns.TalentRanksByCode(token, ns:TalentTrees())
end
-- Des arbres lus dans le jeu (les tiens, ou ceux d'un joueur inspecté), rangés comme le plan
function ns.TalentRanksByCode(token, client)
  local trees = ns.TalentClassTrees(token)
  if not trees or type(client) ~= "table" or #client == 0 then return nil end
  local out, found = {}, 0
  for ti = 1, 3 do
    for _, c in ipairs(client[ti] and client[ti].talents or {}) do
      local cell
      for _, e in ipairs(trees[ti].talents) do
        if e.tier == c.tier and e.column == c.column then
          cell = e
          found = found + 1
          if (c.rank or 0) > 0 then out[e.code] = c.rank end
        end
      end
      -- Des points dans une case que nos arbres n'ont pas, ou plus de rangs qu'ils n'en connaissent : l'arbre du jeu
      -- n'est pas celui de nos données (mise à jour, colonne décalée). Rien n'est rendu plutôt que des rangs faux
      -- (avant le 24/12/2026 ces points disparaissaient sans rien dire).
      if (c.rank or 0) > 0 and (not cell or c.rank > cell.max) then return nil, "partial" end
    end
  end
  if found == 0 then return nil end
  return out
end

---------------------------------------------------------------------------
-- Prochain point de ton plan (24/12/2026) : le premier point du plan que tu n'as pas encore appris, dans l'ordre où tu
-- l'as construit. Renvoie le talent, le niveau prévu pour ce point et le nom de son arbre ; nil sans plan, plan fini,
-- ou si l'arbre du jeu ne se lit pas. « mine » : { [code] = rang } (tests), sinon tes talents appris.
---------------------------------------------------------------------------
function ns.TalentPlanNext(token, mine)
  local trees = token and ns.TalentClassTrees(token)
  if not trees then return nil end
  mine = mine or ns.TalentMineByCode(token)
  if type(mine) ~= "table" then return nil end
  local seen = {}
  for i, k in ipairs(ns.TalentPlanOf(token).order) do
    seen[k] = (seen[k] or 0) + 1
    local e = trees.all[k]
    if e and seen[k] > (mine[k] or 0) then return e, i + 9, trees[e.tab] and trees[e.tab].name end
  end
end
-- (le mot à l'écran à chaque niveau : HubConfort.lua, option « Prochain point de ton plan »)
