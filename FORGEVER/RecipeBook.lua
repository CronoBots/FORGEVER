local ADDON, ns = ...

-- Livre des recettes : tout ce qu'on sait d'une recette de métier (effet, composants, paliers de couleur, où
-- l'apprendre, qui la connaît), les recettes favorites et la liste de courses des composants.
-- Données : RecipesData et RecipeDetailsData (fichiers du jeu) ; pour tes personnages et la guilde, les recettes lues
-- dans les fenêtres de métier. L'affichage est dans HubMetiers.lua et CraftTracker.lua.

-- Métiers, dans l'ordre du menu : ligne de compétence, nom (clé des fiches de la guilde), icône
ns.RECIPE_LINES = {
  { 171, "Alchimie", "Interface\\Icons\\Trade_Alchemy" },
  { 164, "Forge", "Interface\\Icons\\Trade_BlackSmithing" },
  { 333, "Enchantement", "Interface\\Icons\\Trade_Engraving" },
  { 202, "Ingénierie", "Interface\\Icons\\Trade_Engineering" },
  { 165, "Travail du cuir", "Interface\\Icons\\INV_Misc_ArmorKit_17" },
  { 197, "Couture", "Interface\\Icons\\Trade_Tailoring" },
  { 185, "Cuisine", "Interface\\Icons\\INV_Misc_Food_15" },
  { 129, "Secourisme", "Interface\\Icons\\Spell_Holy_SealOfSacrifice" },
  { 186, "Minage", "Interface\\Icons\\Trade_Mining" },
  { 182, "Herboristerie", "Interface\\Icons\\Spell_Nature_NatureTouchGrow" },
  { 393, "Dépeçage", "Interface\\Icons\\INV_Misc_Pelt_Wolf_01" },
  { 356, "Pêche", "Interface\\Icons\\Trade_Fishing" },
}
local LINE = {}
for _, l in ipairs(ns.RECIPE_LINES) do LINE[l[1]] = l end
function ns.RecipeLineName(line) return LINE[line] and LINE[line][2] or "" end
-- Nom à afficher dans la langue de l'addon (« Enchantement » seul se traduirait comme celui d'une arme : Enchant)
local LINE_EN = { [171] = "Alchemy", [164] = "Blacksmithing", [333] = "Enchanting", [202] = "Engineering", [165] = "Leatherworking", [197] = "Tailoring",
  [185] = "Cooking", [129] = "First Aid", [186] = "Mining", [182] = "Herbalism", [393] = "Skinning", [356] = "Fishing" }
function ns.RecipeLineLabel(line) return ns.LANG == "en" and LINE_EN[line] or ns.RecipeLineName(line) end
function ns.RecipeLineIcon(line) return LINE[line] and LINE[line][3] or "Interface\\Icons\\INV_Misc_Note_01" end
function ns.RecipeLineOf(prof)
  for _, l in ipairs(ns.RECIPE_LINES) do if l[2] == prof then return l[1] end end
end

---------------------------------------------------------------------------
-- Recettes d'un métier
---------------------------------------------------------------------------
-- Ligne brute de chaque sort (RecipeDetailsData), découpée seulement pour les métiers qu'on ouvre
local rawOf, lineOf
local function index()
  if rawOf then return end
  rawOf, lineOf = {}, {}
  for line, rows in pairs(ns.RECIPE_DETAILS or {}) do
    for _, raw in ipairs(rows) do
      local s = tonumber(raw:match("^%d+"))
      if s then rawOf[s], lineOf[s] = raw, line end
    end
  end
end

-- Recette : { spell, item (objet créé), skill, lvl, line, prof, cat, y, g, gr (jaune, vert, gris), made, reag, r }
-- reag : composants à plat { objet, nombre, objet, nombre… } ; r : sa fiche de Professions.lua (sources, coût…)
local books, bySpell = {}, {}
function ns:RecipeBook(line)
  local b = books[line]
  if b then return b end
  index()
  b = {}
  local fac = UnitFactionGroup and UnitFactionGroup("player")
  fac = fac == "Alliance" and "A" or (fac == "Horde" and "H" or nil)
  for _, r in ipairs(ns.ProfessionRecipes and ns.ProfessionRecipes(line) or {}) do
    -- (rangs de métier écartés : Compagnon, Expert… ne se fabriquent pas)
    if r.spell and not r.rank and (not r.side or not fac or r.side == fac) and not bySpell[r.spell] then
      local e = { spell = r.spell, item = r.creates, skill = r.skill or 0, lvl = r.level, line = line, prof = ns.RecipeLineName(line),
        cat = 0, y = 0, g = 0, gr = 0, made = 1, reag = {}, r = r }
      local cat, y, gr, made, reag = (rawOf[r.spell] or ""):match("^%d+|(%d+)|(%d+)|(%d+)|(%d+)|(.*)$")
      if cat then
        e.cat, e.y, e.gr, e.made = tonumber(cat), tonumber(y), tonumber(gr), tonumber(made)
        e.g = math.floor((e.y + e.gr) / 2)
        for id, n in reag:gmatch("(%d+):(%d+)") do e.reag[#e.reag + 1] = tonumber(id); e.reag[#e.reag + 1] = tonumber(n) end
      end
      b[#b + 1] = e
      bySpell[r.spell] = e
    end
  end
  -- (camp du personnage pas encore connu du jeu : pas gardé, refait au prochain appel)
  if fac then books[line] = b else for _, e in ipairs(b) do bySpell[e.spell] = nil end end
  return b
end

function ns:RecipeBySpell(spell)
  if not spell then return nil end
  if bySpell[spell] then return bySpell[spell] end
  index()
  if lineOf[spell] then self:RecipeBook(lineOf[spell]) end
  return bySpell[spell]
end
-- Recette d'un code des fiches de la guilde : « s456 » (sort) ou « i123 » (objet créé)
function ns:RecipeByCode(code)
  local kind, id = tostring(code or ""):match("^([is])(%d+)$")
  id = tonumber(id)
  if not id then return nil end
  return self:RecipeBySpell(kind == "s" and id or ns.RecipeSpellOfItem(id))
end

function ns:RecipeTitle(e)
  if e.name then return e.name end
  local n = ns:RecipeName(e.r)
  -- Nom officiel du sort : gardé ; texte de secours (nom pas encore reçu) : redemandé la prochaine fois
  if ns.isStr(n) and not n:find("^Recette %d") then e.name = n end
  return n
end
function ns:RecipeFold(e)
  if e.fold then return e.fold end
  local f = ns.Fold(self:RecipeTitle(e))
  if e.name then e.fold = f end
  return f
end
-- Texte où chercher une recette : son nom, son effet, ses composants et sa catégorie (sans accents ni majuscules)
function ns:RecipeHaystack(e)
  if e.hay then return e.hay end
  local t, full = { self:RecipeTitle(e), ns.RecipeCategory(e) }, e.name ~= nil
  for i = 1, #e.reag, 2 do
    local n = ns.CraftItemName(e.reag[i])
    if n:find("^objet n°") then full = false; n = ns.ITEMS_NAME and ns.ITEMS_NAME[e.reag[i]] or "" end
    t[#t + 1] = n
  end
  local s, isEffect = self:RecipeShort(e, true)
  if isEffect then t[#t + 1] = s end
  local h = ns.Fold(table.concat(t, " "))
  if full and (isEffect or e.item) then e.hay = h end
  return h
end
function ns.RecipeCategory(e) return (ns.RECIPE_CATS and ns.RECIPE_CATS[e.cat] or {})[1] or "Autres" end
function ns.RecipeCategoryOrder(e) return (ns.RECIPE_CATS and ns.RECIPE_CATS[e.cat] or {})[2] or 9999 end

function ns:RecipeIcon(e)
  local itemIcon = (C_Item and C_Item.GetItemIconByID) or GetItemIcon
  if e.item and itemIcon then
    local ok, t = pcall(itemIcon, e.item)
    if ok and t then return t end
  end
  if e.line == 333 and not e.item then return "Interface\\Icons\\Trade_Engraving" end
  return ns.SpellIcon and ns:SpellIcon(e.spell) or "Interface\\Icons\\INV_Misc_Note_01"
end

-- Couleur de la recette pour une compétence donnée : « red » (pas encore apprenable), « orange », « yellow », « green », « grey »
function ns.RecipeTier(e, rank)
  if not rank then return nil end
  if rank < (e.skill or 0) then return "red" end
  if (e.gr or 0) <= 0 then return nil end
  return rank < e.y and "orange" or rank < e.g and "yellow" or rank < e.gr and "green" or "grey"
end

---------------------------------------------------------------------------
-- Effet
---------------------------------------------------------------------------
-- Description officielle d'un sort, dans la langue du jeu ; nil tant que le jeu ne l'a pas (elle est alors demandée)
local function spellText(id, quiet)
  if not (id and C_Spell and C_Spell.GetSpellDescription) then return nil end
  local ok, t = pcall(C_Spell.GetSpellDescription, id)
  if ok and ns.isStr(t) and t ~= "" then return (t:gsub("\r", ""):gsub("\n+", " ")) end
  if not quiet and C_Spell.RequestLoadSpellData then pcall(C_Spell.RequestLoadSpellData, id) end
  return nil
end
-- Ce que fait la recette : l'enchantement posé, ou l'effet « Utiliser » de l'objet fabriqué. nil : rien à dire, ou
-- pas encore reçu du jeu (« quiet » : sans le demander, pour une recherche dans toutes les recettes)
function ns:RecipeEffect(e, quiet)
  if not e.item then return spellText(e.spell, quiet) end
  local f = C_Item and C_Item.GetItemSpell or GetItemSpell
  if not f then return nil end
  local ok, _, sid = pcall(f, e.item)
  if not (ok and ns.isNum(sid)) then return nil end
  return spellText(sid, quiet)
end
-- Effet officiel d'un enchantement, connu sans attendre le jeu (EnchantEffectsData.lua)
local function enchantText(spell)
  local t = ns.ENCHANT_EFFECTS and ns.ENCHANT_EFFECTS[spell]
  return t and t:match(ns.LANG == "en" and "|(.*)$" or "^([^|]*)") or nil
end
-- Version courte pour une ligne de liste : « +9 Agilité », sinon l'effet, sinon la catégorie
function ns:RecipeShort(e, quiet)
  if not e.item and ns.EnchantBySpell then
    if e.short == nil then
      local ench = ns.EnchantBySpell(e.spell)
      local ok, t = pcall(ns.EnchantStatsText, ns, ench)
      e.short = ench and ok and ns.isStr(t) and t ~= "" and t or false
    end
    if e.short then return e.short, true end
  end
  local own = not e.item and enchantText(e.spell)
  if own and own:find("%d") then return own, true end
  -- Sans chiffre (« Arme impie ») : la description du jeu en dit plus, dès qu'elle est là
  local t = self:RecipeEffect(e, quiet) or own
  if t then return t, true end
  return ns.RecipeCategory(e), false
end

---------------------------------------------------------------------------
-- Qui la connaît
---------------------------------------------------------------------------
-- Recettes de la guilde : { [code] = { noms } }. Refait seulement quand une liste de recettes a changé.
local gIndex, gLists = {}, {}
function ns:GuildRecipeIndex()
  if not self.GuildMembersAndMe then return gIndex end
  local ok, members = pcall(self.GuildMembersAndMe, self)
  if not ok then return gIndex end
  local same, n = true, 0
  for name, m in pairs(members) do
    for prof, l in pairs(type(m.recipes) == "table" and m.recipes or {}) do
      n = n + 1
      if gLists[name .. "\1" .. prof] ~= l then same = false end
    end
  end
  if same and n == gLists.n then return gIndex end
  gIndex, gLists = {}, { n = n }
  for name, m in pairs(members) do
    for prof, l in pairs(type(m.recipes) == "table" and m.recipes or {}) do
      gLists[name .. "\1" .. prof] = l
      -- (codes « i123 » / « s456 » seulement : la liste vient d'un autre joueur)
      for code in tostring(l):gmatch("[is]%d+") do
        local t = gIndex[code]
        if not t then t = {}; gIndex[code] = t end
        t[#t + 1] = name
      end
    end
  end
  return gIndex
end
-- Membres de la guilde (toi et tes personnages compris) qui savent la faire
local NONE = {}
function ns:RecipeKnowers(e, idx)
  idx = idx or self:GuildRecipeIndex()
  local a, b = idx["s" .. e.spell], e.item and idx["i" .. e.item]
  if not (a and b) then return a or b or NONE end
  local out, seen = {}, {}
  for _, t in ipairs({ a, b }) do for _, n in ipairs(t) do if not seen[n] then seen[n] = true; out[#out + 1] = n end end end
  return out
end

-- Tes métiers : { [ligne] = compétence } (celui que tu joues)
function ns:MyProfessionRanks()
  local out = {}
  for _, p in ipairs(self:MyProfessions()) do out[p.skillLine] = p.rank end
  return out
end
-- Recettes que ton personnage connaît : sort appris, ou recette vue dans ta fenêtre de métier
local myLists, mySet = {}, {}
local function myCodes()
  local rec = ns.MyChars and ns.GuildMe and ns:MyChars()[ns.GuildMe()]
  local lists = rec and rec.recipes or {}
  local same, n = true, 0
  for k, v in pairs(lists) do n = n + 1; if myLists[k] ~= v then same = false end end
  if same and myLists[1] == n then return mySet end
  myLists, mySet = { n }, {}
  for k, v in pairs(lists) do
    myLists[k] = v
    for code in tostring(v):gmatch("[is]%d+") do mySet[code] = true end
  end
  return mySet
end
function ns:RecipeKnown(e, ranks)
  if not (ranks or self:MyProfessionRanks())[e.line] then return false end
  if e.r and e.r.auto then return true end
  local set = myCodes()
  if set["s" .. e.spell] or (e.item and set["i" .. e.item]) then return true end
  return ns.TrainerKnown and ns.TrainerKnown(e.spell) or false
end
-- Tes autres personnages qui la connaissent (recettes lues à leur fenêtre de métier)
function ns:RecipeAlts(e)
  local c = self.db and self.db.crafts and (self.db.crafts["s" .. e.spell] or (e.item and self.db.crafts[e.item]))
  local out = {}
  for who in pairs(c and c.by or {}) do if who ~= ns.charKey then out[#out + 1] = ns.ShortName and ns.ShortName(who) or who end end
  table.sort(out)
  return out
end
-- Combien tu peux en faire tout de suite avec tes sacs et ta banque (nombre de fabrications)
function ns:RecipeCraftable(e)
  local most
  for i = 1, #e.reag, 2 do
    local n = math.floor(self:OwnedCount(e.reag[i]) / math.max(1, e.reag[i + 1]))
    if not most or n < most then most = n end
    if most == 0 then return 0 end
  end
  return most or 0
end

---------------------------------------------------------------------------
-- Où l'apprendre : lignes { titre, texte, way = maître à marquer sur la carte }
---------------------------------------------------------------------------
function ns:RecipeSources(e)
  local r, out = e.r, {}
  if not r then return out end
  local src = r.src or ""
  local fac = UnitFactionGroup and UnitFactionGroup("player")
  fac = fac == "Alliance" and "A" or (fac == "Horde" and "H" or nil)
  local function has(c) return src:find(c, 1, true) ~= nil end
  if r.auto then out[#out + 1] = { "Apprise", "avec le métier" } end
  if has("t") then
    local req = ns.RecipeSpec and self:RecipeSpec(e.spell, e.prof)
    local ok, list = pcall(self.RecipeTeachers, self, r, e.prof, req)
    local t = ok and list and list[1]
    local cost = (r.cost or 0) > 0 and (" · " .. ns.MoneyText(r.cost)) or ""
    if t then out[#out + 1] = { "Maître", t.name .. " · " .. self:TrainerPlace(t) .. cost, way = t }
    else out[#out + 1] = { "Maître", "maître de métier" .. cost } end
    if req then out[#out + 1] = { "Spécialisation", req } end
  end
  if has("v") or #r.vendors > 0 then
    local t, seen = {}, {}
    for _, v in ipairs(r.vendors) do
      if not v.fac or not fac or v.fac == fac then
        local zones = {}
        for a in tostring(v.areas):gmatch("%-?%d+") do local z = ns.ZoneName(a); if z then zones[#zones + 1] = z end end
        local n = ns.NpcName(v.npc) or "Vendeur"
        local line = n .. (#zones > 0 and (" (" .. table.concat(zones, ", ") .. ")") or "")
        if not seen[line] then seen[line] = true; t[#t + 1] = line end
      end
    end
    if #t > 0 then out[#out + 1] = { "Vendeur", table.concat(t, ", ", 1, math.min(3, #t)) .. (#t > 3 and "…" or "") }
    elseif #r.vendors > 0 then out[#out + 1] = { "Vendeur", "pas de vendeur connu pour ton camp" }
    else out[#out + 1] = { "Vendeur", "marchand de recettes" } end
  end
  if has("q") then
    local t = {}
    for _, q in ipairs(r.quests) do
      if not q.fac or not fac or q.fac == fac then
        local n = ns.QuestTitle and ns.QuestTitle(q.id)
        local z = q.area and ns.ZoneName(q.area)
        t[#t + 1] = (ns.isStr(n) and n or "quête") .. (z and (" (" .. z .. ")") or "")
      end
    end
    out[#out + 1] = { "Quête", #t > 0 and (table.concat(t, ", ", 1, math.min(2, #t)) .. (#t > 2 and "…" or "")) or "récompense de quête" }
  end
  if has("d") then out[#out + 1] = { "Butin", "monstres et boss" } end
  if has("w") then out[#out + 1] = { "Butin", "dans le monde" } end
  if has("f") then out[#out + 1] = { "Pêche", "bancs de poissons" } end
  if has("c") then out[#out + 1] = { "Conteneur", "caisses et coffres" } end
  local rep = self:RecipeRep(r)
  if rep then out[#out + 1] = { "Réputation", rep } end
  if r.favor then out[#out + 1] = { "Faveur", tostring(r.favor) } end
  return out
end

---------------------------------------------------------------------------
-- Favoris (communs à tous tes personnages)
---------------------------------------------------------------------------
function ns:RecipeFavorite(e) return self.db and self.db.favRecipes and self.db.favRecipes[e.spell] or false end
function ns:ToggleRecipeFavorite(e)
  if not self.db then return end
  self.db.favRecipes = self.db.favRecipes or {}
  self.db.favRecipes[e.spell] = (not self.db.favRecipes[e.spell]) or nil
end

---------------------------------------------------------------------------
-- Liste de courses : des fabrications choisies { s = sort, n = nombre }, et le total de leurs composants
---------------------------------------------------------------------------
local MAX_N = 999
local function craftList()
  ns.db.craftList = type(ns.db.craftList) == "table" and ns.db.craftList or {}
  return ns.db.craftList
end
ns.craftListGen = 0 -- change à chaque modification (fenêtre de suivi)
local function touched() ns.craftListGen = ns.craftListGen + 1; if ns.UpdateCraftTracker then pcall(ns.UpdateCraftTracker, ns) end end

function ns:CraftList() return self.db and craftList() or {} end
function ns:CraftListGet(spell)
  for _, x in ipairs(self:CraftList()) do if x.s == spell then return x.n end end
  return 0
end
-- 0 : retirée de la liste
function ns:CraftListSet(spell, n)
  if not (self.db and spell) then return end
  n = math.max(0, math.min(MAX_N, math.floor(tonumber(n) or 0)))
  local l = craftList()
  for i, x in ipairs(l) do
    if x.s == spell then
      if n == 0 then table.remove(l, i) else x.n = n end
      return touched()
    end
  end
  if n > 0 then l[#l + 1] = { s = spell, n = n }; touched() end
end
function ns:CraftListAdd(spell, n) self:CraftListSet(spell, self:CraftListGet(spell) + (tonumber(n) or 1)) end
function ns:CraftListClear() if self.db then self.db.craftList = {}; touched() end end

-- Ce que tu possèdes d'un objet : sur ce personnage (sacs et banque, en direct) et sur tes autres personnages
function ns:OwnedEverywhere(id)
  local mine, others = self:OwnedCount(id), 0
  for _, c in ipairs(self.ItemCounts and self:ItemCounts(id) or {}) do
    if c.who ~= ns.charKey then others = others + c.bags + c.bank end
  end
  return mine, others
end

-- Total : { mats = { { id, need, have, others, miss, unit, src } }, cost (ce qu'il reste à acheter), unknown, missing }
-- Les composants qui manquent d'abord, puis par nombre
function ns:CraftListTotals(list)
  local need, order = {}, {}
  for _, x in ipairs(list or self:CraftList()) do
    local e = self:RecipeBySpell(x.s)
    for i = 1, e and #e.reag or 0, 2 do
      local id = e.reag[i]
      if not need[id] then need[id] = 0; order[#order + 1] = id end
      need[id] = need[id] + e.reag[i + 1] * x.n
    end
  end
  local out = { mats = {}, cost = 0, unknown = 0, missing = 0 }
  for _, id in ipairs(order) do
    local mine, others = self:OwnedEverywhere(id)
    local m = { id = id, need = need[id], have = mine, others = others, miss = math.max(0, need[id] - mine - others) }
    local c = self:ItemCost(id)
    m.unit, m.src = c.unit, c.src
    if m.miss > 0 then
      out.missing = out.missing + 1
      if m.unit then out.cost = out.cost + m.unit * m.miss else out.unknown = out.unknown + 1 end
    end
    out.mats[#out.mats + 1] = m
  end
  table.sort(out.mats, function(a, b)
    if (a.miss > 0) ~= (b.miss > 0) then return a.miss > 0 end
    if a.miss ~= b.miss then return a.miss > b.miss end
    if a.need ~= b.need then return a.need > b.need end
    return a.id < b.id
  end)
  return out
end

local function plainName(id)
  local n = ns.CraftItemName and ns.CraftItemName(id)
  return ns.isStr(n) and n or ("objet n° " .. id)
end
-- Texte à copier (Discord…) : les fabrications, puis les composants et ce qu'il en manque
function ns:CraftListText()
  local T = ns.Tr or function(s) return s end
  local out = { T("Fabrications") }
  for _, x in ipairs(self:CraftList()) do
    local e = self:RecipeBySpell(x.s)
    if e then out[#out + 1] = "- " .. x.n .. " x " .. self:RecipeTitle(e) end
  end
  out[#out + 1] = ""
  out[#out + 1] = T("Composants")
  for _, m in ipairs(self:CraftListTotals().mats) do
    out[#out + 1] = "- " .. m.need .. " x " .. plainName(m.id) .. (m.miss == 0 and (" (" .. T("complet") .. ")") or (m.miss < m.need and (" (" .. T("manque") .. " " .. m.miss .. ")") or ""))
  end
  return table.concat(out, "\n")
end
-- Messages de discussion (255 caractères au plus chacun) : ce qu'il faut pour fabriquer la liste
function ns:CraftListMessages()
  local T = ns.Tr or function(s) return s end
  local crafts = {}
  for _, x in ipairs(self:CraftList()) do
    local e = self:RecipeBySpell(x.s)
    if e then crafts[#crafts + 1] = x.n .. " x " .. self:RecipeTitle(e) end
  end
  local mats = {}
  for _, m in ipairs(self:CraftListTotals().mats) do mats[#mats + 1] = m.need .. " x " .. plainName(m.id) end
  local out = {}
  local function add(head, parts)
    local line = head
    for i, p in ipairs(parts) do
      local sep = (line == head or line == "") and (line ~= "" and " " or "") or ", "
      if #line + #sep + #p > 240 then out[#out + 1] = line; line = p else line = line .. sep .. p end
      if i == #parts then out[#out + 1] = line end
    end
  end
  add(T("À fabriquer") .. " :", crafts)
  add(T("Composants") .. " :", mats)
  return out
end
-- Envoi à ta demande seulement (clic) : guilde, groupe ou chuchotement
function ns:SendCraftList(channel, target)
  local lock = C_ChatInfo and C_ChatInfo.InChatMessagingLockdown
  if lock then
    local ok, v = pcall(lock)
    if ok and v == true then ns.Print("Le jeu bloque les messages pour le moment : réessaie après le combat.") return false end
  end
  local send = (C_ChatInfo and C_ChatInfo.SendChatMessage) or SendChatMessage
  local msgs = self:CraftListMessages()
  if not send or #msgs == 0 then return false end
  if #msgs > 8 then
    ns.Print("Liste trop longue pour la discussion : utilise « Copier ».")
    return false
  end
  for _, m in ipairs(msgs) do pcall(send, m, channel, nil, target) end
  return true
end
