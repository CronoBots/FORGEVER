local _, ns = ...

-- « À quoi sert cet objet ? » : dans son infobulle, la quête qui le demande (prise, à prendre, ou plus tard), les métiers
-- qui s'en servent et lequel de tes personnages les a, celui qu'il améliorerait, et la caisse qu'il remplit.
-- Données : UsagesData.lua (quêtes), recettes de l'addon, fiches de tes personnages. Rien n'est affirmé quand on ne sait
-- pas : un objet sans usage connu n'a simplement pas de ligne.

ns.ConfortDefine("infobulles", "À quoi sert cet objet", {
  { key = "useQuest", label = "Les quêtes qui le demandent", desc = "Celle de ton journal, sinon celles que tu pourras faire. Les quêtes déjà rendues n'y sont plus.", def = false },
  { key = "useProf", label = "Les métiers qui s'en servent", desc = "En vert, les tiens. Le nom de ton autre personnage quand c'est lui qui a le métier. Garde Maj enfoncé pour le nom des recettes de ton métier.", def = false },
  { key = "useProfFull", parent = "useProf", label = "Une ligne par métier", desc = "Chaque métier sur sa ligne, avec son icône et le nombre de recettes qui s'en servent. Éteint : tout tient sur une ligne.", def = false },
  { key = "useSkill", parent = "useProf", label = "Ce qui fait encore monter ton métier", desc = "Pour tes métiers : combien de recettes donnent encore des points avec cet objet, à apprendre, ou à partir de quelle compétence.", def = false },
  { key = "useCap", label = "Trois lignes au plus", desc = "Sous un objet, les trois premiers usages seulement. Garde Maj enfoncé pour voir les autres.", def = false },
  { key = "useNone", label = "Dire quand un objet ne sert à rien", desc = "« Aucun usage trouvé pour toi » sous un objet qui ne sert à aucune quête, aucun métier, aucun sort. Jamais dit d'un objet que l'addon ne connaît pas assez.", def = false },
  { key = "useAlt", label = "Celui de tes personnages qu'il améliore", desc = "Pour un objet qui n'est pas lié, d'après l'équipement vu à leur dernière connexion. S'il est encore trop bas, le niveau où il pourra le porter est dit.", def = false },
  { key = "useClass", label = "Composants et outils de sorts", desc = "En vert ceux de tes sorts, sinon la classe qui s'en sert : poudre des arcanes, ankh, fragment d'âme…", def = false },
  { key = "useTool", label = "Outils de métier et objets de campement", desc = "Sous un outil, les métiers qui en ont besoin et pour combien de recettes. Sous un objet de campement, ce qu'il apporte.", def = false },
  { key = "useSpecial", label = "Coffrets, montures, pièces à assembler, monnaies", desc = "Le crochetage qu'un coffret demande et si tu peux l'ouvrir, ce qui s'ouvre, une monture ou un compagnon déjà appris ou non, l'objet qui lance une quête, les pièces qui s'assemblent et celles qu'il te manque, ce qu'un marchand peut prendre en paiement, et ce qu'ouvre une clé ou un objet d'accès connu.", def = false },
  { key = "useFood", label = "Ce qu'un repas, une potion ou un parchemin t'apporte vraiment", desc = "La part de ta vie ou de ton mana qu'un repas, une potion ou un bandage rend ; ce qu'un parchemin ou un élixir ajoute à tes caractéristiques. Dit aussi quand il rend du mana dont tu ne te sers pas.", def = false },
  { key = "usePet", label = "La nourriture de ton familier", desc = "Ce que ton familier mange, dès qu'il est avec toi.", def = false, hide = function() local _, c = UnitClass("player"); return c ~= "HUNTER" end },
}, 15)
ns.ConfortDefine("butin", "Avant de jeter", {
  { key = "destroyWarn", label = "Prévenir avant de détruire un objet utile", desc = "Quand tu détruis un objet, une petite note dit à quoi il sert encore : quête, métier, sort, caisse, familier.", def = false },
})

-- Objets que la quête elle-même te donne (pas un monstre) : absents des données des monstres, vus dans le journal du jeu
-- (quêtes 5526, 4771, 5282, 4024) ; ajoutés sans rien écraser
for item, q in pairs({ [18539] = "5526", [12368] = "4771", [13289] = "5282", [11231] = "4024" }) do
  ns.QUEST_ITEMS = ns.QUEST_ITEMS or {}
  if not ns.QUEST_ITEMS[item] then ns.QUEST_ITEMS[item] = q end
end
-- (ton nom, gardé une demi-seconde : demandé pour chaque case des sacs et chacun de tes personnages, et le retrouver peut
-- parcourir toute la liste de la guilde)
local meName, meAt = nil, -1e9
local function me()
  local t = GetTime()
  if meName and t - meAt < 0.5 and t >= meAt then return meName end
  meName, meAt = ns.GuildMe and ns.GuildMe() or ns.charKey, t
  return meName
end
-- Un autre de tes personnages ne compte que s'il peut recevoir l'objet : même camp que toi (relecture du 24/12/2026).
-- Camp inconnu (pas reconnecté depuis longtemps) : compté.
local function sameSide(name)
  local ok, inv = pcall(function() return ns:Inventories()[name] end)
  local f = ok and type(inv) == "table" and inv.faction or nil
  local my = UnitFactionGroup and UnitFactionGroup("player")
  return not f or not my or f == my
end
ns._SameSide = sameSide -- (tests)
-- Maj enfoncée (ou la fiche d'objet, qui montre tout) : le détail
local function more() return ns._sheetAll or (IsShiftKeyDown and IsShiftKeyDown()) and true or false end
local function line(tip, left, right) tip:AddDoubleLine("|cffffd100" .. ns.Tr(left) .. "|r", right, 1, 1, 1, 1, 1, 1) end

---------------------------------------------------------------------------
-- Quêtes
---------------------------------------------------------------------------
local readAt = -1e9
-- { { id, état = « on », « open » ou « later », rep }, … } : celle de ton journal d'abord
function ns.ItemQuests(id)
  local raw, lib = (ns.ITEM_QUESTS or {})[id], ns._QuestLib
  if not raw then return {} end
  if not lib then
    -- (module Quêtes décoché : le journal du jeu dit au moins si une de tes quêtes le demande)
    local on, f = {}, C_QuestLog and C_QuestLog.IsOnQuest
    for q in raw:gmatch("%d+") do
      q = tonumber(q)
      local ok, v = pcall(f or function() end, q)
      if ok and not (issecretvalue and issecretvalue(v)) and v == true then on[#on + 1] = { id = q, state = "on", rep = false } end
    end
    return on
  end
  local now = GetTime()
  if now - readAt > 5 or now < readAt then readAt = now; lib.refresh() end -- (le journal, relu au plus toutes les 5 secondes)
  local out = {}
  for q, rep in raw:gmatch("(%d+)(r?)") do
    q = tonumber(q)
    local state
    if lib.log.on[q] then state = "on"
    elseif lib.log.done[q] and rep == "" then state = nil
    else
      local info = lib.questInfo(q)
      if info then
        if lib.available(info, true) then state = "open"
        else local why = lib.whyNot(info); state = (why == "level" or why == "before") and "later" or nil end
        if lib.log.done[q] and state then state = "open" end -- (à refaire autant qu'on veut)
      end
    end
    if state then out[#out + 1] = { id = q, state = state, rep = rep ~= "" } end
  end
  local RANK = { on = 1, open = 2, later = 3 }
  table.sort(out, function(a, b) if a.state ~= b.state then return RANK[a.state] < RANK[b.state] end return a.id < b.id end)
  return out
end
-- « [35] » devant le nom d'une quête, à la couleur de sa difficulté pour toi (rouge, orange, jaune, vert, gris) ;
-- rien pour une quête qui suit ton niveau ou dont on ignore le niveau
function ns.QuestLevelTag(q)
  local lib = ns._QuestLib
  local info = lib and lib.questInfo(q)
  local ql = info and info.lvl
  if not (ns.isNum(ql) and ql > 0) then return "" end
  local okL, me = pcall(UnitLevel, "player")
  me = okL and ns.isNum(me) and me or 1
  -- (niveau en dessous duquel une quête ne rapporte plus d'expérience)
  local grey = me <= 5 and 0 or me <= 39 and me - math.floor(me / 10) - 5 or me <= 59 and me - math.floor(me / 5) - 1 or me - 9
  local col = ql >= me + 5 and "ff3333" or ql >= me + 3 and "ff8040" or ql >= me - 2 and "ffff00" or ql > grey and "40c040" or "808080"
  return "|cff" .. col .. "[" .. ql .. "]|r "
end
local function questLine(tip, id, head)
  if (ns.QUEST_ITEMS or {})[id] then return end -- (objet de quête : ConfortQuetes.lua donne déjà sa quête et combien il en manque)
  local l = ns.ItemQuests(id)
  local q = l[1]
  if not q then return end
  local name = ns._QuestLib and ns._QuestLib.questName(q.id) -- (module Quêtes décoché : pas de ligne)
  if not ns.isStr(name) then return end
  head()
  local color = q.state == "on" and "|cff59ff73" or q.state == "open" and "|cffffffff" or "|cff9a9a9a"
  -- (24/12/2026) prête à rendre, répétable, et ce qui manque pour une quête « plus tard »
  local lib = ns._QuestLib
  local all = more() -- (lu ici : plus bas, « more » est le texte ajouté à la ligne)
  local ready = q.state == "on" and lib.log.complete and lib.log.complete[q.id]
  local more = ""
  if q.rep and q.state ~= "later" then more = " |cff66ccff" .. ns.FrEn("répétable", "repeatable") .. "|r" end
  if q.state == "later" then
    local info = lib.questInfo(q.id)
    local okL, lvl = pcall(UnitLevel, "player")
    if info and ns.isNum(info.req) and okL and ns.isNum(lvl) and info.req > lvl then more = " |cffff5555" .. string.format(ns.FrEn("niveau %d", "level %d"), info.req) .. "|r"
    else more = " |cff9a9a9a" .. ns.FrEn("après une autre quête", "after another quest") .. "|r" end
  end
  -- (Maj enfoncée ou fiche de l'objet : toutes les quêtes, une par ligne — huit au plus dans l'infobulle)
  line(tip, ready and "Quête prête à rendre" or q.state == "on" and "Pour ta quête" or q.state == "open" and "Pour une quête à prendre" or "Pour une quête, plus tard",
    color .. name .. "|r" .. more .. (not all and #l > 1 and " |cff9a9a9a+" .. (#l - 1) .. "|r" or ""))
  if not all then return end
  local cap = ns._sheetAll and 30 or 8
  for i = 2, #l do
    if i > cap then tip:AddLine("   |cff9a9a9a" .. string.format(ns.FrEn("et %d autres quêtes", "and %d more quests"), #l - cap) .. "|r") break end
    local o = l[i]
    local n = lib.questName(o.id)
    if ns.isStr(n) then
      local c = o.state == "on" and "|cff59ff73" or o.state == "open" and "|cffffffff" or "|cff9a9a9a"
      local right = o.state == "on" and ns.FrEn("dans ton journal", "in your log") or o.state == "open" and ns.FrEn("à prendre", "to take") or ns.FrEn("plus tard", "later")
      n = ns.QuestLevelTag(o.id) .. c .. n
      if o.state == "later" then
        local info = lib.questInfo(o.id)
        local okL, lvl = pcall(UnitLevel, "player")
        if info and ns.isNum(info.req) and okL and ns.isNum(lvl) and info.req > lvl then right = string.format(ns.FrEn("niveau %d", "level %d"), info.req) end
      end
      if o.rep and o.state ~= "later" then right = right .. " · " .. ns.FrEn("répétable", "repeatable") end
      tip:AddDoubleLine("   " .. n .. "|r", c .. right .. "|r", 1, 1, 1, 1, 1, 1)
    end
  end
end

---------------------------------------------------------------------------
-- Métiers : objet → { [métier] = nombre de recettes }, dressé un métier à la fois après la connexion
---------------------------------------------------------------------------
-- (lu dans les lignes de données : le livre des métiers, 4 Mo, n'est fait qu'à l'ouverture de sa page)
local uses, built = {}, 0
local detail = {} -- objet → { [métier] = { sort, compétence pour l'apprendre, jaune à, gris à, sort, … } } (à plat : peu de mémoire)
local function buildNext()
  built = built + 1
  local l = ns.RECIPE_LINES[built]
  if not l then
    -- (tout est lu : ce qui était affiché ou retenu sans les métiers est refait)
    if ns._PurposesReset then ns._PurposesReset() end
    if ns._ReviewPlanReset then ns._ReviewPlanReset() end
    if ns.RefreshMakeRoom then pcall(ns.RefreshMakeRoom) end
    if ns.RefreshItemReview then pcall(ns.RefreshItemReview) end
    return
  end
  local line, reag = l[1], {}
  for _, raw in ipairs((ns.RECIPE_DETAILS or {})[line] or {}) do
    local s, list = raw:match("^(%d+)|.*|([^|]*)$")
    if s then reag[s] = list end
  end
  local tiers = {}
  for _, raw in ipairs((ns.RECIPE_DETAILS or {})[line] or {}) do
    local s, y, gr = raw:match("^(%d+)|[^|]*|(%d*)|(%d*)|")
    if s then tiers[s] = { tonumber(y) or 0, tonumber(gr) or 0 } end
  end
  local fac = UnitFactionGroup and UnitFactionGroup("player")
  fac = fac == "Alliance" and "A" or (fac == "Horde" and "H" or nil)
  for _, raw in ipairs((ns.RECIPES or {})[line] or {}) do
    -- sort | … | rang (8e champ) | … | camp (10e) : ni les rangs de métier, ni les recettes de l'autre camp
    local s, need, rank, side = raw:match("^(%d+)|([^|]*)|[^|]*|[^|]*|[^|]*|[^|]*|[^|]*|([^|]*)|[^|]*|([^|]*)|")
    if s and rank == "" and (side == "" or not fac or side == fac) and reag[s] then
      local tr = tiers[s] or { 0, 0 }
      for id in reag[s]:gmatch("(%d+):%d+") do
        id = tonumber(id)
        local u = uses[id]
        if not u then u = {}; uses[id] = u end
        u[line] = (u[line] or 0) + 1
        local d = detail[id]
        if not d then d = {}; detail[id] = d end
        local t = d[line]
        if not t then t = {}; d[line] = t end
        local k = #t
        t[k + 1], t[k + 2], t[k + 3], t[k + 4] = tonumber(s), tonumber(need) or 0, tr[1], tr[2]
      end
      reag[s] = nil
    end
  end
  C_Timer.After(0.2, buildNext)
end
ns._ItemUses = uses -- (tests)
function ns.ItemUsesReady() return built > #ns.RECIPE_LINES end
-- Composant d'une recette, quel que soit le métier : cherché dans les lignes de données, sans attendre leur lecture
local reagent = {}
function ns.IsReagent(id)
  id = tonumber(id)
  if not id then return false end
  if reagent[id] == nil then
    reagent[id] = false
    for _, rows in pairs(ns.RECIPE_DETAILS or {}) do
      for _, raw in ipairs(rows) do
        local list = raw:match("|([^|]*)$")
        if list and ("," .. list):find("%D" .. id .. ":") then reagent[id] = true return true end
      end
    end
  end
  return reagent[id]
end
ns.ConfortWhen("useProf", function(on) if on and built == 0 then C_Timer.After(4, function() if built == 0 then buildNext() end end) end end)
ns.ConfortWhen("useNone", function(on) if on and built == 0 then C_Timer.After(4, function() if built == 0 then buildNext() end end) end end)
-- Métiers de tes personnages : [métier] = { toi = vrai, qui = { noms } }
local function mine()
  local t = {}
  for _, p in ipairs(ns:MyProfessions() or {}) do t[p.skillLine] = { you = true, who = {} } end
  for name, rec in pairs(ns:MyChars()) do
    if name ~= me() and sameSide(name) then
      for _, p in ipairs(type(rec.profs) == "table" and rec.profs or {}) do
        local l = ns.RecipeLineOf(p.n)
        if l then t[l] = t[l] or { who = {} }; table.insert(t[l].who, ns.ShortName(name)) end
      end
    end
  end
  for _, x in pairs(t) do table.sort(x.who) end
  return t
end
-- { { métier, n recettes, you, who }, … } : les tiens, puis ceux de tes personnages, puis les autres
function ns.ItemProfessions(id)
  local u = uses[id]
  if not u then return {} end
  local have, out = mine(), {}
  for l, n in pairs(u) do local h = have[l]; out[#out + 1] = { line = l, n = n, you = h and h.you or false, who = h and h.who or {} } end
  local function rank(x) return x.you and 1 or #x.who > 0 and 2 or 3 end
  table.sort(out, function(a, b) if rank(a) ~= rank(b) then return rank(a) < rank(b) end if a.n ~= b.n then return a.n > b.n end return a.line < b.line end)
  return out
end
-- Ce que cet objet fait encore pour un de TES métiers (24/12/2026) : { up = recettes connues qui donnent des points,
-- best = « orange », « yellow » ou « green », grey = connues qui n'en donnent plus, learn = à apprendre dès maintenant
-- et qui en donneraient, later = la plus petite compétence qui ouvre une recette de plus }
function ns.ItemSkillUse(id, line, rank)
  local t = detail[id] and detail[id][line]
  rank = rank or (ns:MyProfessionRanks() or {})[line]
  if not (t and ns.isNum(rank)) then return nil end
  local out = { up = 0, grey = 0, learn = 0 }
  local ORDER = { orange = 1, yellow = 2, green = 3 }
  local ranks = { [line] = rank }
  for i = 1, #t, 4 do
    local spell, need, y, gr = t[i], t[i + 1], t[i + 2], t[i + 3]
    local g = math.floor((y + gr) / 2)
    local tier = gr > 0 and (rank < y and "orange" or rank < g and "yellow" or rank < gr and "green" or "grey") or nil
    local ok, e = pcall(ns.RecipeBySpell, ns, spell)
    local known = ok and e and ns:RecipeKnown(e, ranks) or false
    if known then
      if tier and tier ~= "grey" then
        out.up = out.up + 1
        if not out.best or ORDER[tier] < ORDER[out.best] then out.best = tier end
      else out.grey = out.grey + 1 end
    elseif need > rank then
      if not out.later or need < out.later then out.later = need end
    elseif tier ~= "grey" then out.learn = out.learn + 1 end
  end
  return out
end
local TIER_HEX = { orange = "|cffff8040", yellow = "|cffffff00", green = "|cff40bf40" }
-- La phrase courte : « 3 donnent des points », « 2 à apprendre », « dès 250 », « plus de point »
local function skillText(s)
  if not s then return nil end
  if s.up > 0 then return TIER_HEX[s.best] .. ns.N(s.up, ns.FrEn("donne des points", "gives skill"), ns.FrEn("donnent des points", "give skill")) .. "|r" end
  if s.learn > 0 then return "|cff66ccff" .. ns.N(s.learn, ns.FrEn("recette à apprendre", "recipe to learn"), ns.FrEn("recettes à apprendre", "recipes to learn")) .. "|r" end
  if s.later then return "|cffff5555" .. string.format(ns.FrEn("dès %d de compétence", "from skill %d"), s.later) .. "|r" end
  if s.grey > 0 then return "|cff9a9a9a" .. ns.FrEn("plus de point à gagner", "no more skill to gain") .. "|r" end
end
ns._SkillText = skillText -- (tests)
-- Les recettes de TON métier qui se servent de l'objet, une par une (Maj enfoncée) : { name, state, need } ; state :
-- « orange », « yellow », « green » (connue, donne des points), « grey » (connue, n'en donne plus), « learn » (à
-- apprendre dès maintenant), « later » (dès « need » de compétence). Celles qui donnent des points d'abord.
function ns.ItemRecipes(id, line, rank)
  local t = detail[id] and detail[id][line]
  rank = rank or (ns:MyProfessionRanks() or {})[line]
  local out = {}
  if not (t and ns.isNum(rank)) then return out end
  local ranks = { [line] = rank }
  local ORDER = { orange = 1, yellow = 2, green = 3, learn = 4, later = 5, grey = 6 }
  for i = 1, #t, 4 do
    local spell, need, y, gr = t[i], t[i + 1], t[i + 2], t[i + 3]
    local g = math.floor((y + gr) / 2)
    local tier = gr > 0 and (rank < y and "orange" or rank < g and "yellow" or rank < gr and "green" or "grey") or "grey"
    local ok, e = pcall(ns.RecipeBySpell, ns, spell)
    if ok and e then
      local known = ns:RecipeKnown(e, ranks) or false
      local okN, name = pcall(ns.RecipeName, ns, e)
      if okN and ns.isStr(name) then
        out[#out + 1] = { name = name, need = need, state = known and tier or (need > rank and "later" or "learn") }
      end
    end
  end
  table.sort(out, function(a, b)
    if ORDER[a.state] ~= ORDER[b.state] then return ORDER[a.state] < ORDER[b.state] end
    if a.need ~= b.need then return a.need > b.need end
    return a.name < b.name
  end)
  return out
end
local STATE_HEX = { orange = "|cffff8040", yellow = "|cffffff00", green = "|cff40bf40", grey = "|cff9a9a9a", learn = "|cff66ccff", later = "|cffff5555" }
local function recipeLines(tip, id, l)
  local shown = 0
  for _, x in ipairs(l) do
    if x.you then
      local list = ns.ItemRecipes(id, x.line)
      for i, r in ipairs(list) do
        if shown >= (ns._sheetAll and 20 or 5) then
          tip:AddLine("   |cff9a9a9a" .. string.format(ns.FrEn("et %d autres recettes", "and %d more recipes"), #list - i + 1) .. "|r")
          return
        end
        shown = shown + 1
        local right = r.state == "learn" and ns.FrEn("à apprendre", "to learn") or r.state == "later" and string.format(ns.FrEn("dès %d", "from %d"), r.need)
          or r.state == "grey" and ns.FrEn("plus de point", "no skill") or ns.FrEn("donne des points", "gives skill")
        tip:AddDoubleLine("   " .. STATE_HEX[r.state] .. r.name .. "|r", STATE_HEX[r.state] .. right .. "|r", 1, 1, 1, 1, 1, 1)
      end
    end
  end
end
local function profLine(tip, id, head)
  local l = ns.ItemProfessions(id)
  if #l == 0 then return end
  local skill = ns:ConfortOn("useSkill")
  -- (31/12/2026 : « Couture +3 » cachait trois métiers sur une ligne courte — tous les métiers tant que la ligne reste
  -- raisonnable, 80 caractères ; au-delà, « +N » comme avant, jamais avant le troisième)
  local t, len = {}, 0
  for i, x in ipairs(l) do
    local name = ns.RecipeLineLabel(x.line)
    local extra = #name + (x.you and 0 or (#x.who > 0 and #x.who[1] + 6 or 0)) + 2
    if i > 3 and len + extra > 80 then t[#t] = t[#t] .. " |cff9a9a9a+" .. (#l - i + 1) .. "|r" break end
    len = len + extra
    local st = skill and x.you and skillText(ns.ItemSkillUse(id, x.line))
    t[i] = x.you and "|cff59ff73" .. name .. "|r" .. (st and " (" .. st .. ")" or "") or #x.who > 0 and "|cffffffff" .. name .. " (" .. x.who[1] .. (#x.who > 1 and " +" .. (#x.who - 1) or "") .. ")|r" or "|cff9a9a9a" .. name .. "|r"
  end
  head()
  -- (au choix : une ligne par métier, avec son icône et le nombre de recettes ; demande du 24/12/2026)
  if ns:ConfortOn("useProfFull") then
    for i, x in ipairs(l) do
      if i > 4 then tip:AddLine("|cff9a9a9a" .. (#l == 5 and ns.FrEn("et 1 autre métier", "and 1 more profession") or string.format(ns.FrEn("et %d autres métiers", "and %d more professions"), #l - 4)) .. "|r") break end
      local color = x.you and "|cff59ff73" or #x.who > 0 and "|cffffffff" or "|cff9a9a9a"
      local who = not x.you and #x.who > 0 and " (" .. x.who[1] .. (#x.who > 1 and " +" .. (#x.who - 1) or "") .. ")" or ""
      local st = skill and x.you and skillText(ns.ItemSkillUse(id, x.line))
      tip:AddDoubleLine("|T" .. ns.RecipeLineIcon(x.line) .. ":14:14:0:0:64:64:5:59:5:59|t " .. color .. ns.RecipeLineLabel(x.line) .. who .. "|r",
        st or (color .. ns.N(x.n, ns.FrEn("recette", "recipe"), ns.FrEn("recettes", "recipes")) .. "|r"), 1, 1, 1, 1, 1, 1)
    end
    if more() then recipeLines(tip, id, l) end
    return
  end
  line(tip, "Sert en", table.concat(t, ", "))
  if more() then recipeLines(tip, id, l) end
end

---------------------------------------------------------------------------
-- Tes autres personnages, et ce que tu portes sur toi à remplir
---------------------------------------------------------------------------
-- { name, class, gain, from } ; from : le niveau à partir duquel il pourra le porter (encore trop bas aujourd'hui :
-- le gain est alors compté sur ce qu'il porte maintenant). Ceux qui peuvent déjà le porter passent devant.
function ns.ItemAlts(id)
  local out = {}
  local d = ns.DBItem and ns.DBItem(id)
  local req = d and ns.isNum(d.req) and d.req or 0
  for name, rec in pairs(ns:MyChars()) do
    if name ~= me() and sameSide(name) and type(rec) == "table" then
      local ok, gain = pcall(ns.MemberUpgrade, ns, rec, id)
      local from
      if not (ok and ns.isNum(gain)) and ns.isNum(rec.level) and req > rec.level then
        -- (trop bas pour l'instant : le même calcul, comme s'il avait le niveau demandé ; sa fiche n'est pas changée)
        local level = rec.level
        rec.level = req
        ok, gain = pcall(ns.MemberUpgrade, ns, rec, id)
        rec.level = level
        from = req
      end
      if ok and ns.isNum(gain) then out[#out + 1] = { name = name, class = rec.class, gain = gain, from = from } end
    end
  end
  table.sort(out, function(a, b)
    if (a.from ~= nil) ~= (b.from ~= nil) then return a.from == nil end
    if a.gain ~= b.gain then return a.gain > b.gain end
    return a.name < b.name
  end)
  return out
end
local function altLine(tip, id, head, bound)
  if bound then return end
  local t = {}
  for i, x in ipairs(ns.ItemAlts(id)) do
    if i > 2 then break end
    t[i] = string.format("|cff%s%s|r |cff1eff00+%.1f|r", ns.ClassHex(x.class), ns.ShortName(x.name), x.gain)
      .. (x.from and (" |cff9d9d9d(" .. ns.FrEn("au niveau ", "at level ") .. x.from .. ")|r") or "")
  end
  if #t > 0 then head(); line(tip, "Améliore aussi", table.concat(t, ", ")) end
end
local function crateLine(tip, id, head)
  if not ns:ConfortOn("crateTip") or not ns.CratesWanting then return end
  local crate, writ = ns.CratesWanting(id)
  if crate then head(); line(tip, "Remplit ta caisse", crate.n .. " × " .. ns.CrateName(crate.crate)) end
  if writ then head(); line(tip, "Pour ta commission d'artisan", writ.n .. " · +" .. writ.rep .. " " .. ns.Tr("de réputation")) end
end

---------------------------------------------------------------------------
-- Composants et outils des sorts de classe (Classic : ce que le grimoire demande en sac)
---------------------------------------------------------------------------
local REAGENT, TOOL = "r", "t"
local CLASS_ITEMS = {
  MAGE = { [17020] = REAGENT, [17031] = REAGENT, [17032] = REAGENT, [17056] = REAGENT },
  PRIEST = { [17056] = REAGENT, [17028] = REAGENT, [17029] = REAGENT },
  PALADIN = { [17033] = REAGENT, [21177] = REAGENT },
  DRUID = { [17026] = REAGENT, [17021] = REAGENT, [17034] = REAGENT, [17035] = REAGENT, [17036] = REAGENT, [17037] = REAGENT, [17038] = REAGENT },
  SHAMAN = { [17030] = REAGENT, [17057] = REAGENT, [17058] = REAGENT, [5175] = TOOL, [5176] = TOOL, [5177] = TOOL, [5178] = TOOL },
  ROGUE = { [5140] = REAGENT, [5530] = REAGENT, [2928] = REAGENT, [2930] = REAGENT, [5173] = REAGENT, [8923] = REAGENT, [8924] = REAGENT,
    [3371] = REAGENT, [3372] = REAGENT, [8925] = REAGENT },
  WARLOCK = { [6265] = REAGENT, [5565] = REAGENT, [16583] = REAGENT },
}
ns.CLASS_ITEMS = CLASS_ITEMS
local CLASS_FR = { MAGE = "mage", PRIEST = "prêtre", PALADIN = "paladin", DRUID = "druide", SHAMAN = "chaman", ROGUE = "voleur", WARLOCK = "démoniste" }
local function myClass() local _, c = UnitClass("player"); return c end
-- Ce que l'objet est pour ta classe : « r » composant, « t » outil, ou nil ; et les autres classes qui s'en servent
function ns.ClassItem(id)
  local mine = CLASS_ITEMS[myClass() or ""]
  local others = {}
  for c, t in pairs(CLASS_ITEMS) do if c ~= myClass() and t[id] then others[#others + 1] = c end end
  table.sort(others)
  return mine and mine[id], others
end
local function petEats(id)
  local f = C_PetInfo and C_PetInfo.CanPetEatItem
  if not f or not (UnitExists and UnitExists("pet")) then return false end
  local ok, v = pcall(f, id)
  return ok and v == true and not (issecretvalue and issecretvalue(v))
end
ns.PetEats = petEats

---------------------------------------------------------------------------
-- Pourquoi garder cet objet : { { texte, fort } , … } ; fort = ne jamais le proposer à jeter sans le dire.
-- Sert à l'avertissement avant de détruire, à la carte « Tes sacs sont pleins » et au rachat chez le marchand.
---------------------------------------------------------------------------
function ns.ItemReasons(id)
  id = tonumber(id)
  local out = {}
  if not id then return out end
  local function add(t, strong) out[#out + 1] = { ns.Tr(t), strong and true or false } end
  local kept = ns.KeptItem(id)
  if kept == "garder" then add("Tu l'as marqué « à garder »", true)
  elseif kept == "ensemble" then add("Dans un de tes ensembles d'équipement", true)
  elseif kept == "quest" then add("Une quête de ton journal le demande", true) end
  if ns.Wishlist then local w = ns:Wishlist() or {}; if w[id] then add("Dans ta liste de souhaits", true) end end
  local q = kept ~= "quest" and ns.ItemQuests(id)[1]
  if q and ns._QuestLib then
    local name = ns._QuestLib.questName(q.id)
    -- (nom pas encore donné par le jeu : pas de numéro)
    if ns.isStr(name) and name:find("^Quête n°") then
      out[#out + 1] = { q.state == "on" and ns.Tr("Une quête de ton journal le demande") or ns.FrEn("Une quête le demande", "A quest asks for it"), q.state ~= "later" }
    elseif ns.isStr(name) then out[#out + 1] = { string.format(ns.Tr(q.state == "on" and "Pour ta quête « %s »" or "Pour la quête « %s »"), name), q.state ~= "later" } end
  elseif q then add("Une quête de ton journal le demande", true) end
  local kind, others = ns.ClassItem(id)
  if kind then add(kind == TOOL and "Outil de tes sorts" or "Composant de tes sorts", true)
  elseif others[1] then out[#out + 1] = { string.format(ns.Tr("Composant de sort (%s)"), ns.Tr(CLASS_FR[others[1]] or others[1])), false } end
  for _, x in ipairs(ns.ItemProfessions(id)) do
    if x.you then out[#out + 1] = { string.format(ns.Tr("Sert à ton métier : %s"), ns.RecipeLineLabel(x.line)), true, "prof" }; break end
    if x.who[1] then out[#out + 1] = { string.format(ns.Tr("Sert à %s (%s)"), ns.RecipeLineLabel(x.line), x.who[1]), false }; break end
  end
  local crate = ns.CratesWanting and ns.CratesWanting(id)
  if crate then out[#out + 1] = { string.format(ns.Tr("Remplit ta caisse : %s"), ns.CrateName(crate.crate)), true }
  elseif ns.CrateGood and ns.CrateGood(id) then add("Demandé par une caisse de commerce", false) end
  if petEats(id) then add("Ton familier le mange", false) end
  for _, x in ipairs(ns.ToolProfessions(id)) do
    if x.you then out[#out + 1] = { string.format(ns.Tr("Outil de ton métier : %s"), ns.RecipeLineLabel(x.line)), true }; break end
  end
  -- Une pièce d'un assemblage à plusieurs pièces (carte de Sombrelune, fragment de carte) ; une monnaie de marchand
  local set = ns.ItemCombine(id)
  if set and #set.parts > 1 then add("Une pièce à assembler avec d'autres", true) end
  if ns.ItemIsCurrency(id) then add("Un marchand peut le prendre en paiement") end
  -- Une clé, un objet d'accès ou d'invocation
  local known = ns.ItemKnown(id)
  if known then add(known == "k" and "Une clé : elle ouvre quelque chose" or known == "a" and "Il donne accès à un lieu" or "Il fait venir un boss", true) end
  -- Ce qui s'ouvre, une monture ou un compagnon pas encore appris, l'objet d'une quête pas encore faite
  local code, n = ns.ItemSpecial(id)
  if code == "L" then
    local rank = ns.LockpickSkill and ns.LockpickSkill()
    out[#out + 1] = { rank and rank >= (n or 0) and ns.FrEn("Coffret verrouillé : tu peux l'ouvrir", "Locked box: you can open it")
      or string.format(ns.FrEn("Coffret verrouillé : Crochetage %d", "Locked box: Lockpicking %d"), n or 0), true }
  elseif code == "K" or code == "O" then out[#out + 1] = { ns.FrEn("S'ouvre : regarde ce qu'il contient", "Can be opened: look inside first"), true }
  elseif (code == "M" or code == "C") and not (n and ns._KnownSpell(n)) then add(code == "M" and "Une monture que tu n'as pas apprise" or "Un compagnon que tu n'as pas appris", true)
  elseif code == "Q" and ns._QuestLib and n and not (ns._QuestLib.log.done and ns._QuestLib.log.done[n]) then out[#out + 1] = { ns.FrEn("Lance une quête pas encore faite", "Starts a quest not done yet"), true } end
  -- (un autre de tes personnages s'en sert pour ses sorts)
  for name, rec in pairs(ns:MyChars()) do
    if name ~= me() and sameSide(name) and rec.class and CLASS_ITEMS[rec.class] and CLASS_ITEMS[rec.class][id] and rec.class ~= myClass() then
      out[#out + 1] = { string.format(ns.Tr("Sert aux sorts de %s"), ns.ShortName(name)), false }; break
    end
  end
  return out
end
-- À quoi sert surtout l'objet, pour le signe sur les cases du sac (24/12/2026) : « quest », « prof » (et le métier),
-- « open », « none » ou rien. Retenu vingt secondes par objet : les sacs se redessinent souvent.
local purposes, purposeAt = {}, 0
ns._PurposesReset = function() purposes = {} end
function ns.ItemPurpose(id)
  id = tonumber(id)
  if not id then return nil end
  local now = GetTime()
  if now - purposeAt > 20 or now < purposeAt then purposes, purposeAt = {}, now end
  local p = purposes[id]
  if p == nil then
    p = false
    local okC, _, _, _, _, _, class = pcall(C_Item.GetItemInfoInstant, id)
    if okC and class ~= 2 and class ~= 4 then -- (armes et armures : elles ont déjà leurs flèches et leur niveau)
      local kept = ns.KeptItem(id)
      local q = ns.ItemQuests(id)[1]
      local code = ns.ItemSpecial(id)
      -- (la quête de ton journal d'abord, puis ce qui s'ouvre, ton métier, et seulement après une quête à prendre)
      if kept == "quest" or (ns.QUEST_ITEMS or {})[id] or (q and q.state == "on") then p = { "quest" }
      elseif code == "L" or code == "K" or code == "O" then p = { "open" }
      else
        for _, x in ipairs(ns.ItemProfessions(id)) do if x.you then p = { "prof", x.line }; break end end
        if not p then for _, x in ipairs(ns.ToolProfessions(id)) do if x.you then p = { "prof", x.line }; break end end end
        if not p and q and q.state == "open" then p = { "quest" } end
        if not p and ns.ItemNoUse(id) == true then p = { "none" } end
      end
    end
    purposes[id] = p
  end
  if p then return p[1], p[2] end
end
function ns.ItemStrongReason(id) for _, r in ipairs(ns.ItemReasons(id)) do if r[2] then return r[1] end end end
-- (les métiers se lisent un à un après la connexion : lancé aussi pour les avertissements)
function ns.ItemUsesWarm() if built == 0 then C_Timer.After(4, function() if built == 0 then buildNext() end end) end end

-- Objets particuliers (ObjetsSpeciauxData.lua) : « L » coffret verrouillé, « K » s'ouvre avec une clé, « O » s'ouvre,
-- « M » monture, « C » compagnon, « Q » lance une quête ; et le nombre qui va avec (crochetage, clé, sort, quête)
local special = {}
function ns.ItemSpecial(id)
  id = tonumber(id)
  if not id then return nil end
  local k = special[id]
  if k == nil then
    local code, n = (ns.ITEM_SPECIAL or ""):match(" " .. id .. "(%u)(%d*) ")
    k = code and { code, tonumber(n) } or false
    special[id] = k
  end
  if k then return k[1], k[2] end
end
local function knownSpell(spell)
  local ok, v = pcall(function() return C_SpellBook and C_SpellBook.IsSpellKnown and C_SpellBook.IsSpellKnown(spell) end)
  if ok and v == true then return true end
  ok, v = pcall(function() return IsPlayerSpell and IsPlayerSpell(spell) end)
  if ok and v == true then return true end
  -- (une monture apprise peut n'être que dans la collection du jeu, pas dans le grimoire)
  ok, v = pcall(function()
    local M = C_MountJournal
    local mount = M and M.GetMountFromSpell and M.GetMountFromSpell(spell)
    return mount and M.GetMountInfoByID and (select(11, M.GetMountInfoByID(mount))) or false
  end)
  return ok and not (issecretvalue and issecretvalue(v)) and v == true
end
ns._KnownSpell = knownSpell
-- Clés et objets d'accès : ce qu'on en sait (ObjetsConnusData.lua, écrit à la main), sinon la ligne générale des
-- clés (ObjetsSpeciauxData.lua, tiré des tables du jeu). Rend la sorte (« k », « a », « s ») et le texte, ou nil.
local keyIds = {}
function ns.ItemKnown(id)
  id = tonumber(id)
  if not id then return nil end
  local k = (ns.ITEM_KNOWN or {})[id]
  if k then return k[1], ns.LANG == "en" and k[3] or k[2] end
  local is = keyIds[id]
  if is == nil then is = (ns.ITEM_KEYS or ""):find(" " .. id .. " ", 1, true) ~= nil; keyIds[id] = is end
  if is then return "k", nil end
end
local KNOWN_TITLE = { k = "Clé", a = "Accès", s = "Fait venir un boss" }
local function knownLine(tip, id, head)
  local kind, text = ns.ItemKnown(id)
  if not kind then return end
  head()
  if text then tip:AddLine("|cffffd100" .. ns.Tr(KNOWN_TITLE[kind]) .. " :|r |cffffffff" .. text .. "|r", 1, 1, 1, true)
  else line(tip, "Clé", "|cffffffff" .. ns.FrEn("ouvre quelque chose : garde-la", "opens something: keep it") .. "|r") end
end
local function specialLine(tip, id, head)
  knownLine(tip, id, head)
  local code, n = ns.ItemSpecial(id)
  if not code then return end
  if code == "L" then
    local rank = ns.LockpickSkill and ns.LockpickSkill()
    local need = string.format(ns.FrEn("Crochetage %d", "Lockpicking %d"), n or 0)
    local right
    if rank and rank >= (n or 0) then right = "|cff59ff73" .. ns.FrEn("tu peux l'ouvrir", "you can open it") .. " (" .. need .. ")|r"
    elseif rank then right = "|cffff5555" .. need .. " " .. string.format(ns.FrEn("(tu as %d)", "(you have %d)"), rank) .. "|r"
    else right = "|cff9a9a9a" .. ns.FrEn("un voleur", "a rogue") .. ", " .. need .. "|r" end
    head(); line(tip, "Coffret verrouillé", right)
  elseif code == "K" then
    head(); line(tip, "S'ouvre avec", "|cffffffff" .. ((ns.KeptItemName and ns.KeptItemName(n)) or ("#" .. tostring(n))) .. "|r")
  elseif code == "O" then
    head(); line(tip, "S'ouvre", "|cffffffff" .. ns.FrEn("ce qu'il contient peut servir", "what is inside may be useful") .. "|r")
  elseif code == "M" or code == "C" then
    local known = n and knownSpell(n)
    head(); line(tip, code == "M" and "Monture" or "Compagnon", known and "|cff9a9a9a" .. ns.FrEn("déjà appris", "already known") .. "|r" or "|cff59ff73" .. ns.FrEn("pas encore appris", "not learned yet") .. "|r")
  elseif code == "Q" and not (ns.QUEST_ITEMS or {})[id] then
    local lib = ns._QuestLib
    local name = lib and n and lib.questName(n)
    if not lib then return end
    -- (nom pas encore donné par le jeu : pas de numéro, qui ne dit rien au joueur)
    if not ns.isStr(name) or name:find("^Quête n°") then name = "" end
    local done = lib.log and lib.log.done and lib.log.done[n]
    local on = lib.log and lib.log.on and lib.log.on[n]
    head(); line(tip, "Lance une quête", (done and "|cff9a9a9a" or on and "|cff59ff73" or "|cffffffff") .. name .. "|r"
      .. (done and (name ~= "" and " " or "") .. "|cff9a9a9a" .. ns.FrEn("déjà faite", "already done") .. "|r" or ""))
  end
end

-- Ce qui s'assemble (ObjetsSpeciauxData.lua : cartes de Sombrelune, fragments de carte, essences…) et ce qu'un
-- marchand peut prendre en paiement. Une « pièce » : l'unique composant d'un assemblage, ou un composant qui n'est
-- pas un simple matériau d'artisanat (les barres d'acier d'une lame à reforger n'en sont pas).
local pieceOf
function ns.ItemCombine(id)
  id = tonumber(id)
  if not id then return nil end
  if not pieceOf then
    pieceOf = {}
    local f = C_Item and C_Item.GetItemInfoInstant or GetItemInfoInstant
    for res, list in (ns.ITEM_COMBINE or ""):gmatch("(%d+)=([^;]+)") do
      local set = { result = tonumber(res), parts = {} }
      for p, n in list:gmatch("(%d+)%*(%d+)") do set.parts[#set.parts + 1] = { tonumber(p), tonumber(n) } end
      for _, p in ipairs(set.parts) do
        local ok, _, _, _, _, _, class = pcall(f or function() end, p[1])
        if (#set.parts == 1 or not (ok and class == 7)) and not pieceOf[p[1]] then pieceOf[p[1]] = set end
      end
    end
  end
  return pieceOf[id]
end
ns._CombineReset = function() pieceOf = nil end -- (tests)
function ns.ItemIsCurrency(id)
  id = tonumber(id)
  return id ~= nil and (ns.ITEM_CURRENCY or ""):find(" " .. id .. " ", 1, true) ~= nil
end
local function itemName(id)
  local ok, name = pcall(function() return C_Item.GetItemInfo(id) end)
  if ok and ns.isStr(name) then return name end
  if C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, id) end -- (connu au prochain survol)
  return ns.KeptItemName and ns.KeptItemName(id) or nil
end
local function have(id)
  local ok, n = pcall(function() return C_Item.GetItemCount(id, true) end)
  return ok and ns.isNum(n) and n or 0
end
local function combineLine(tip, id, head)
  local set = ns.ItemCombine(id)
  if set then
    local name = itemName(set.result)
    local t
    if #set.parts == 1 then
      local need, got = set.parts[1][2], have(id)
      t = got >= need and "|cff59ff73" .. string.format(ns.FrEn("il en faut %d, tu les as", "takes %d, you have them"), need) .. "|r"
        or "|cffffffff" .. string.format(ns.FrEn("il en faut %d, tu en as %d", "takes %d, you have %d"), need, got) .. "|r"
    else
      local got, missing = 0, {}
      for _, p in ipairs(set.parts) do
        if have(p[1]) >= p[2] then got = got + 1 else missing[#missing + 1] = itemName(p[1]) or false end
      end
      if got == #set.parts then t = "|cff59ff73" .. ns.FrEn("tu as tout : utilise une pièce", "you have it all: use a piece") .. "|r"
      else
        t = "|cffffffff" .. string.format(ns.FrEn("%d sur %d", "%d of %d"), got, #set.parts) .. "|r"
        local named = #missing <= 3
        for _, m in ipairs(missing) do if not m then named = false end end
        if named then t = t .. " |cff9a9a9a· " .. ns.FrEn("manque", "missing") .. " : " .. table.concat(missing, ", ") .. "|r" end
      end
    end
    head(); line(tip, "S'assemble", (name and "|cffffd100" .. name .. "|r · " or "") .. t)
  end
  if ns.ItemIsCurrency(id) then
    head(); line(tip, ns.FrEn("Paiement", "Payment"), "|cffffffff" .. ns.FrEn("un marchand peut en demander", "a vendor may ask for it") .. "|r")
  end
end

-- Outil de métier (24/12/2026) : outil → { [métier] = nombre de recettes qui le demandent }, dressé au premier survol
local toolOf
function ns.ToolProfessions(id)
  if not toolOf then
    toolOf = {}
    for _, n in ipairs(ns.PLAN_NEEDS or {}) do
      if type(n[2]) == "table" and #n[2] > 0 then
        for s in n[3]:gmatch("%d+") do
          local l = ns.RecipeLineOfSpell(tonumber(s))
          if l then
            for _, tool in ipairs(n[2]) do
              toolOf[tool] = toolOf[tool] or {}
              toolOf[tool][l] = (toolOf[tool][l] or 0) + 1
            end
          end
        end
      end
    end
  end
  local out = {}
  local ranks = ns:MyProfessionRanks() or {}
  for l, n in pairs(toolOf[id] or {}) do out[#out + 1] = { line = l, n = n, you = ranks[l] ~= nil } end
  table.sort(out, function(a, b) if a.you ~= b.you then return a.you end if a.n ~= b.n then return a.n > b.n end return a.line < b.line end)
  return out
end
-- Objet de campement : objet → { métier, effet }
local campOf
function ns.CampItem(id)
  if not campOf then
    campOf = {}
    for l, rows in pairs(ns.CAMPING or {}) do
      for _, raw in ipairs(rows) do
        local a, b, _, _, fr, en = raw:match("^(%d*)|(%d*)|(%d*)|(%d*)|([^|]*)|(.*)$")
        for _, it in ipairs({ tonumber(a), tonumber(b) }) do campOf[it] = { line = l, fr = fr, en = en } end
      end
    end
  end
  return campOf[id]
end
local function toolLine(tip, id, head)
  local l = ns.ToolProfessions(id)
  if #l > 0 then
    local t = {}
    for i, x in ipairs(l) do
      if i > 3 then break end
      t[i] = (x.you and "|cff59ff73" or "|cff9a9a9a") .. ns.RecipeLineLabel(x.line) .. " (" .. x.n .. ")|r"
    end
    head(); line(tip, "Outil de", table.concat(t, ", "))
  end
  local c = ns.CampItem(id)
  if c then
    head(); line(tip, "Campement", ((ns:MyProfessionRanks() or {})[c.line] and "|cff59ff73" or "|cff9a9a9a") .. ns.RecipeLineLabel(c.line) .. "|r")
    tip:AddLine("|cffffffff" .. ns.FrEn(c.fr, c.en) .. "|r", 1, 1, 1, true)
  end
end
-- Repas : la part de ta vie et de ton mana qu'il rend
-- Potions, bandages, parchemins, élixirs (ConsoData.lua, tables du jeu) : « P » vie et mana rendus d'un coup, « B »
-- vie rendue et secondes, « S » ce qui est ajouté et minutes
local conso = {}
function ns.ItemConso(id)
  id = tonumber(id)
  if not id then return nil end
  local k = conso[id]
  if k == nil then
    local code, rest = (ns.CONSO or ""):match(" " .. id .. "(%u)([^ ]*) ")
    k = false
    if code == "P" or code == "B" then
      local a, b = rest:match("^(%d+),(%d+)$")
      if a then k = { code, tonumber(a), tonumber(b) } end
    elseif code == "S" or code == "W" then
      local list, min = rest:match("^(.-),(%d+)$")
      if list then
        local stats = {}
        for l, n in list:gmatch("(%l)(%d+)") do stats[#stats + 1] = { l, tonumber(n) } end
        k = { code, stats, tonumber(min) }
      end
    end
    conso[id] = k
  end
  if k then return k[1], k[2], k[3] end
end
local STAT = { s = { 1, "Force", "Strength" }, a = { 2, "Agilité", "Agility" }, e = { 3, "Endurance", "Stamina" }, i = { 4, "Intelligence", "Intellect" }, p = { 5, "Esprit", "Spirit" } }
-- (bonus des repas « bien nourri » qui ne sont pas des caractéristiques : dits tels quels, sans part)
local OTHER = { d = { "aux dégâts des sorts", "spell damage" }, g = { "aux soins", "healing" }, k = { "puissance d'attaque", "attack power" },
  m = { "mana toutes les 5 s", "mana per 5 s" }, v = { "vie toutes les 5 s", "health per 5 s" }, c = { "% de critique", "% crit" } }
local function buffLine(tip, head, stats, minutes, label)
  local t = {}
  for _, s in ipairs(stats) do
    local l, n = s[1], s[2]
    local name, have
    if STAT[l] then
      name = ns.FrEn(STAT[l][2], STAT[l][3])
      local ok, _, eff = pcall(UnitStat, "player", STAT[l][1])
      have = ok and ns.isNum(eff) and eff or nil
    elseif l == "r" then
      name = ns.FrEn("armure", "armor")
      local ok, _, eff = pcall(UnitArmor, "player")
      have = ok and ns.isNum(eff) and eff or nil
    elseif l == "h" then
      name = ns.FrEn("vie", "health")
      local ok, max = pcall(UnitHealthMax, "player")
      have = ok and ns.isNum(max) and max or nil
    elseif l == "t" then name = ns.FrEn("à toutes tes caractéristiques", "to all your stats")
    elseif OTHER[l] then name = ns.FrEn(OTHER[l][1], OTHER[l][2]) end
    if name then
      local share = ""
      if have and have > 0 then
        local p = math.floor(n / have * 100 + 0.5)
        share = " " .. (p >= 5 and "|cff59ff73" or p >= 2 and "|cffffff00" or "|cff9a9a9a") .. "(" .. (p < 1 and "< 1" or p) .. " %)|r"
      end
      t[#t + 1] = "|cffffffff+" .. n .. " " .. name .. "|r" .. share
    end
  end
  if #t == 0 then return end
  local long = minutes >= 60 and (minutes % 60 == 0 and math.floor(minutes / 60) .. " h" or string.format("%d h %02d", math.floor(minutes / 60), minutes % 60)) or (minutes .. " min")
  head(); line(tip, label or "T'apporte", table.concat(t, ", ") .. " |cff9a9a9a· " .. long .. "|r")
end
-- Un repas ou une potion dépassés pour toi (24/12/2026) : un repas qui rend moins du quart de ta vie (et de ton mana,
-- si tu t'en sers), une potion moins du dixième. Jamais un repas « bien nourri », ni un bandage. Faux dans le doute.
function ns.ItemOutgrown(id)
  id = tonumber(id)
  if not id then return false end
  local kind, a, b = ns.ItemConso(id)
  if kind == "W" or kind == "B" or kind == "S" then return false end
  local f, floor = nil, 0.25
  if kind == "P" then f, floor = { hp = a, mp = b }, 0.10
  else f = ns.FoodOf and ns.FoodOf(id) end
  if type(f) ~= "table" then return false end
  local okH, hpMax = pcall(UnitHealthMax, "player")
  local okM, mpMax = pcall(UnitPowerMax, "player", 0)
  if not (okH and ns.isNum(hpMax) and hpMax > 0) then return false end
  -- (la réserve de mana, pas la ressource du moment : un druide en ours ou en félin garde son mana)
  if not (okM and ns.isNum(mpMax)) then return false end
  local mana = mpMax > 0
  local best
  if (f.hp or 0) > 0 then best = f.hp / hpMax end
  if (f.mp or 0) > 0 and mana then best = math.max(best or 0, f.mp / mpMax) end
  if best == nil then return (f.mp or 0) > 0 end -- (du mana seulement, et tu ne t'en sers pas)
  return best < floor
end
local function foodLine(tip, id, head)
  local f = ns.FoodOf and ns.FoodOf(id)
  local after = ""
  local kind, a, b = ns.ItemConso(id)
  if not f then
    if kind == "S" then return buffLine(tip, head, a, b) end
    if kind == "P" then f = { hp = a, mp = b }
    elseif kind == "B" then f = { hp = a, mp = 0 }; after = " " .. string.format(ns.FrEn("en %d s", "in %d s"), b) end
  end
  if not f then
    if kind == "W" then buffLine(tip, head, a, b, "Bien nourri") end
    return
  end
  if ns.ItemOutgrown(id) then after = after .. " |cff9a9a9a· " .. ns.FrEn("dépassé pour toi", "outgrown") .. "|r" end
  local okH, hpMax = pcall(UnitHealthMax, "player")
  local okM, mpMax = pcall(UnitPowerMax, "player", 0)
  local mana = okM and ns.isNum(mpMax) and mpMax > 0
  local t = {}
  local function part(v, max) local p = math.floor(v / max * 100 + 0.5); return (p >= 60 and "|cff59ff73" or p >= 30 and "|cffffff00" or "|cffff5555") .. math.min(p, 100) .. " %|r" end
  if f.hp > 0 and okH and ns.isNum(hpMax) and hpMax > 0 then t[#t + 1] = part(f.hp, hpMax) .. " " .. ns.FrEn("de ta vie", "of your health") end
  if f.mp > 0 then
    if mana then t[#t + 1] = part(f.mp, mpMax) .. " " .. ns.FrEn("de ton mana", "of your mana")
    elseif f.hp == 0 then t[#t + 1] = "|cff9a9a9a" .. ns.FrEn("du mana, dont tu ne te sers pas", "mana, which you do not use") .. "|r" end
  end
  if #t > 0 then head(); line(tip, "Te rend", table.concat(t, ", ") .. after) end
  if kind == "W" then buffLine(tip, head, a, b, "Bien nourri") end
end

-- « Aucun usage trouvé pour toi » (24/12/2026) : seulement quand on peut l'affirmer. Il faut que les métiers soient
-- tous lus et les quêtes connues (module Quêtes), que l'objet soit un simple objet (ni équipement, ni consommable, ni
-- sac, ni recette, ni clé, ni munition, ni objet de quête, ni rien qui s'ouvre ou s'utilise) et qu'il ne soit pas propre à Forever
-- (nos quêtes viennent surtout de Classic). Renvoie vrai, ou faux avec la raison (tests).
local PLAIN = { [7] = true, [15] = true } -- artisanat, divers
function ns.ItemNoUse(id, link)
  id = tonumber(id)
  if not id then return false, "id" end
  if built <= #ns.RECIPE_LINES then return false, "métiers" end
  if not (ns._QuestLib and ns.ITEM_QUESTS) then return false, "quêtes" end
  local f = C_Item and C_Item.GetItemInfoInstant or GetItemInfoInstant
  local ok, _, _, _, _, _, class = pcall(f or function() end, id)
  if not ok or not PLAIN[class] then return false, "classe" end
  if (ns.QUEST_ITEMS or {})[id] or (ns.ITEM_QUESTS or {})[id] then return false, "quête" end
  local okS, spell = pcall(function() return C_Item.GetItemSpell and C_Item.GetItemSpell(id) end)
  if okS and spell then return false, "s'utilise" end
  if #ns.ItemReasons(id) > 0 or uses[id] then return false, "usage" end
  if #ns.ToolProfessions(id) > 0 or ns.CampItem(id) then return false, "usage" end
  if ns.ItemSpecial(id) or ns.ItemCombine(id) or ns.ItemIsCurrency(id) then return false, "usage" end
  if ns.CrateGood and ns.CrateGood(id) then return false, "usage" end
  -- (objet ajouté par Forever, sans usage connu de nous : nos quêtes viennent surtout de Classic, on ne peut pas
  -- affirmer qu'il ne sert à rien — l'infobulle dit « usage inconnu »)
  if id >= 200000 then return false, "inconnu" end
  return true
end
local function noneLine(tip, id, head, link)
  local none, why = ns.ItemNoUse(id, link)
  if none then
    head()
    tip:AddLine("|cff9a9a9a" .. ns.FrEn("Aucun usage trouvé pour toi", "No use found for you") .. "|r")
  elseif why == "inconnu" then
    head()
    tip:AddLine("|cffffd100" .. ns.FrEn("Usage inconnu : mieux vaut le garder", "Unknown use: better keep it") .. "|r")
  end
end

local function classLine(tip, id, head)
  local kind, others = ns.ClassItem(id)
  if kind then head(); line(tip, kind == TOOL and "Outil de" or "Composant de", "|cff59ff73" .. ns.Tr("tes sorts") .. "|r")
  elseif others[1] then
    local t = {}
    for i, c in ipairs(others) do t[i] = ns.Tr(CLASS_FR[c] or c) end
    head(); line(tip, "Composant de sort", "|cff9a9a9a" .. table.concat(t, ", ") .. "|r")
  end
end
local function petLine(tip, id, head)
  if petEats(id) then head(); line(tip, "Familier", "|cff59ff73" .. ns.Tr("Ton familier le mange") .. "|r") end
end
local function goodLine(tip, id, head)
  if not ns:ConfortOn("crateTip") or not ns.CrateGood or (ns.CratesWanting and ns.CratesWanting(id)) then return end
  local g = ns.CrateGood(id)
  if g then head(); line(tip, "Demandé par", g.n .. " × " .. ns.CrateName(g.crate)) end
end

-- « Trois lignes au plus » : les lignes d'usage passent par un compteur ; au-delà de trois, elles sont retenues et une
-- dernière ligne dit combien il en reste. Maj enfoncée : tout est montré.
local CAP = 3
local function capped(tip)
  local n = 0
  local c = { hidden = 0 }
  function c:AddLine(...) n = n + 1; if n <= CAP then tip:AddLine(...) else self.hidden = self.hidden + 1 end end
  function c:AddDoubleLine(...) n = n + 1; if n <= CAP then tip:AddDoubleLine(...) else self.hidden = self.hidden + 1 end end
  return c
end
-- Le jeu refait l'infobulle plusieurs fois par seconde tant que la souris reste sur l'objet : les mêmes lignes sont
-- rejouées pendant une seconde au plus au lieu d'être recalculées (25/12/2026). Oubliées dès que tes sacs, ton équipement
-- ou tes réglages changent, ou que Maj est enfoncée ou relâchée.
local kept = {}
local function replay(tip, head)
  for _, l in ipairs(kept.lines) do
    if l == true then head() else tip[l[1]](tip, unpack(l, 2, l.n)) end
  end
end
table.insert(ns.TOOLTIP_EXTRA, function(shown, id, _, showHead, bound)
  if not id then return end
  local key = id .. (more() and "m" or "") .. (bound and "b" or "") .. "|" .. tostring(ns.gen) .. "|" .. tostring(ns.valGen) .. "|" .. tostring(ns.ItemUsesReady())
  if kept.key == key and GetTime() - kept.at < 1 and GetTime() >= kept.at then return replay(shown, showHead) end
  kept.key, kept.at, kept.lines = false, GetTime(), {}
  local rec = kept.lines
  local real = {
    AddLine = function(_, ...) rec[#rec + 1] = { "AddLine", n = select("#", ...) + 1, ... }; shown:AddLine(...) end,
    AddDoubleLine = function(_, ...) rec[#rec + 1] = { "AddDoubleLine", n = select("#", ...) + 1, ... }; shown:AddDoubleLine(...) end,
  }
  local function head() rec[#rec + 1] = true; showHead() end
  local tip = real
  if ns:ConfortOn("useCap") and not more() then tip = capped(real) end
  if ns:ConfortOn("useQuest") then questLine(tip, id, head) end
  if ns:ConfortOn("useProf") then profLine(tip, id, head) end
  if ns:ConfortOn("useClass") then classLine(tip, id, head) end
  if ns:ConfortOn("usePet") then petLine(tip, id, head) end
  if ns:ConfortOn("useTool") then toolLine(tip, id, head) end
  if ns:ConfortOn("useSpecial") then specialLine(tip, id, head); combineLine(tip, id, head) end
  if ns:ConfortOn("useFood") then foodLine(tip, id, head) end
  if ns:ConfortOn("useAlt") then altLine(tip, id, head, bound) end
  crateLine(tip, id, head)
  goodLine(tip, id, head)
  if ns:ConfortOn("useNone") then noneLine(tip, id, head) end
  if tip ~= real and tip.hidden > 0 then
    real:AddLine("|cff9a9a9a" .. string.format(ns.FrEn("Maj : %d de plus", "Shift: %d more"), tip.hidden) .. "|r")
  end
  kept.key = key
end)

-- Infobulle d'un grimoire (démoniste), comme What's Training chez le marchand : le sort qu'il enseigne à quel démon,
-- déjà appris, ignoré ou à apprendre
local DEMON_FR = { Imp = "Diablotin", Voidwalker = "Marcheur du Vide", Succubus = "Succube", Incubus = "Incube", Felhunter = "Chasseur corrompu" }
local function notWarlock() local _, c = UnitClass("player"); return c ~= "WARLOCK" end
ns.ConfortDefine("infobulles", "Grimoires du démoniste", {
  { key = "tomeTip", label = "Appris ou non par tes démons", desc = "Dans l'infobulle d'un grimoire, chez le marchand comme dans tes sacs : le sort qu'il enseigne, et si ton démon le connaît déjà.", def = false, hide = notWarlock },
})
table.insert(ns.TOOLTIP_EXTRA, function(tip, id, _, head)
  if not id or notWarlock() or not (ns.ConfortOn and ns:ConfortOn("tomeTip")) then return end
  for _, t in ipairs(ns.TomesOfItem(id) or {}) do
    local spell = t.spell and ns:SpellLabel(t.spell)
    local state = ns.TomeLearned(t) and "|cff40ff40" .. ns.Tr("déjà appris") .. "|r"
      or (ns.TrainerIgnored(t.key) and "|cff808080" .. ns.Tr("ignoré") .. "|r")
      or ((UnitLevel("player") or 0) >= t.lvl and "|cffffd100" .. ns.Tr("à apprendre") .. "|r" or ns.Tr("niveau") .. " " .. t.lvl)
    head()
    tip:AddDoubleLine("|cffffd100" .. ns.Tr(DEMON_FR[t.family] or t.family) .. "|r" .. (spell and (" · " .. spell) or ""), state, 1, 1, 1, 1, 1, 1)
  end
end)

---------------------------------------------------------------------------
-- Avant de détruire (18/12/2026, ce que Keep or Toss ajoutait) : le jeu demande « Détruire ? », une note à côté dit à
-- quoi l'objet sert encore. La fenêtre du jeu n'est pas touchée : la note est à part, posée sous elle.
---------------------------------------------------------------------------
local note, noteFor
local function popupShown()
  for i = 1, 4 do
    local p = _G["StaticPopup" .. i]
    if type(p) == "table" and p.IsShown and p:IsShown() and type(p.which) == "string" and p.which:find("^DELETE") then return p end
  end
end
local function hideNote() if note then note:Hide() end; noteFor = nil end
local function showNote(id)
  local why = ns.ItemReasons(id)
  if #why == 0 then hideNote() return end
  if not note then
    note = CreateFrame("Frame", "FORGEVERDestroyNote", UIParent, "TooltipBackdropTemplate")
    if ns.Theme and ns.Theme.panel then ns.Theme.panel(note) end -- (style Battle.net)
    note:SetFrameStrata("DIALOG"); note:SetSize(320, 40)
    note.title = ns.TrFS(note:CreateFontString(nil, "OVERLAY", "GameFontNormal")); note.title:SetPoint("TOPLEFT", 12, -10); note.title:SetPoint("RIGHT", -12, 0)
    note.title:SetJustifyH("LEFT")
    note.body = note:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"); note.body:SetPoint("TOPLEFT", note.title, "BOTTOMLEFT", 0, -4)
    note.body:SetPoint("RIGHT", -12, 0); note.body:SetJustifyH("LEFT"); note.body:SetWordWrap(true)
    local wait = 0
    note:SetScript("OnUpdate", function(_, e)
      wait = wait + e
      if wait < 0.2 then return end
      wait = 0
      local kind, cur = GetCursorInfo()
      if not popupShown() or kind ~= "item" or cur ~= noteFor then hideNote() end
    end)
  end
  note.title:SetText("Cet objet sert encore")
  local t = {}
  for i, r in ipairs(why) do t[i] = (r[2] and "|cffff7f3f• " or "|cffbbbbbb• ") .. r[1] .. "|r" end
  note.body:SetText(table.concat(t, "\n"))
  note:SetHeight(30 + (note.body:GetStringHeight() or (#t * 14)))
  note:ClearAllPoints()
  local p = popupShown()
  if p then note:SetPoint("TOP", p, "BOTTOM", 0, -4) else note:SetPoint("TOP", UIParent, "TOP", 0, -260) end
  noteFor = id
  note:Show()
end
ns._DestroyNote = function() return note, noteFor end -- (tests)
ns.ConfortEvent("destroyWarn", "DELETE_ITEM_CONFIRM", function()
  local kind, id = GetCursorInfo()
  if kind ~= "item" or not ns.isNum(id) then return end
  -- (la fenêtre du jeu s'ouvre juste après l'événement)
  C_Timer.After(0, function() showNote(id) end)
end)
ns.ConfortWhen("destroyWarn", function(on) if on then ns.ItemUsesWarm() else hideNote() end end)
