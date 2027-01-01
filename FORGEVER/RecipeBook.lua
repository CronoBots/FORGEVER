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
-- Fenêtre fermée depuis une minute : les livres sont rendus à la mémoire (0,9 Mo), redressés au besoin. Une recette encore
-- tenue ailleurs (plan de métier, suivi à l'écran) reste la même : left ne la garde pas, mais la retrouve.
local left = setmetatable({}, { __mode = "v" })
ns.OnHubRest(function()
  for s, e in pairs(bySpell) do left[s] = e end
  books, bySpell = {}, {}
end)
-- Composants lus dans la fenêtre du métier (Crafting.lua) : Forever change parfois une recette, le jeu a raison sur nos
-- données. L'ordre de nos données est gardé pour les composants qui restent, les nouveaux à la suite.
local function fromGame(e)
  local d = ns.db and ns.db.crafts
  if type(d) ~= "table" then return end
  local r = d["s" .. e.spell]
  if not r and e.item then
    local x = d[e.item]
    if x and ns.RecipeSpellOfItem and ns.RecipeSpellOfItem(e.item, x) == e.spell then r = x end
  end
  if not (type(r) == "table" and type(r.r) == "table" and next(r.r)) then return end
  local flat, used, rest = {}, {}, {}
  for i = 1, #e.reag, 2 do
    local id = e.reag[i]
    if ns.isNum(r.r[id]) and r.r[id] > 0 then flat[#flat + 1] = id; flat[#flat + 1] = r.r[id]; used[id] = true end
  end
  for id, n in pairs(r.r) do if not used[id] and ns.isNum(id) and ns.isNum(n) and n > 0 then rest[#rest + 1] = id end end
  table.sort(rest)
  for _, id in ipairs(rest) do flat[#flat + 1] = id; flat[#flat + 1] = r.r[id] end
  e.reag, e.fromGame = flat, true
  if ns.isNum(r.m) and r.m >= 1 then e.made = r.m end
end
-- Une recette vient d'être lue dans la fenêtre du métier : clé de Crafting.lua (objet créé, ou « s<sort> »)
function ns.RecipeReadFromGame(key)
  local spell = type(key) == "string" and tonumber(key:match("^s(%d+)$"))
  if not spell and ns.isNum(key) and ns.RecipeSpellOfItem then
    local d = ns.db and ns.db.crafts
    spell = ns.RecipeSpellOfItem(key, d and d[key])
  end
  local e = spell and (bySpell[spell] or left[spell])
  if e then fromGame(e) end
end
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
      local e = left[r.spell]
      if not (e and e.line == line) then e = { spell = r.spell, item = r.creates, skill = r.skill or 0, lvl = r.level, line = line, prof = ns.RecipeLineName(line),
        cat = 0, y = 0, g = 0, gr = 0, made = 1, reag = {}, r = r } end
      local cat, y, gr, made, reag = (rawOf[r.spell] or ""):match("^%d+|(%d+)|(%d+)|(%d+)|(%d+)|(.*)$")
      if cat then
        e.cat, e.y, e.gr, e.made = tonumber(cat), tonumber(y), tonumber(gr), tonumber(made)
        e.g = math.floor((e.y + e.gr) / 2)
        e.reag = {}
        for id, n in reag:gmatch("(%d+):(%d+)") do e.reag[#e.reag + 1] = tonumber(id); e.reag[#e.reag + 1] = tonumber(n) end
      end
      fromGame(e)
      b[#b + 1] = e
      bySpell[r.spell] = e
    end
  end
  -- (camp du personnage pas encore connu du jeu : pas gardé, refait au prochain appel)
  if fac then books[line] = b else for _, e in ipairs(b) do bySpell[e.spell] = nil end end
  return b
end

-- Métier d'une recette (son numéro de sort), sans dresser le livre
function ns.RecipeLineOfSpell(spell) index(); return lineOf[spell] end
function ns:RecipeBySpell(spell)
  if not spell then return nil end
  local e = bySpell[spell] or left[spell]
  if e then return e end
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

-- Vraie image du jeu (134400 et « QuestionMark » : le « ? » d'une image inconnue)
local function realIcon(get, id)
  if not (get and id) then return nil end
  local ok, t = pcall(get, id)
  if not ok or t == nil or t == 0 or t == 134400 or t == "" or (ns.isStr(t) and t:find("QuestionMark", 1, true)) then return nil end
  return t
end
-- Image d'une recette (demandé le 10/12/2026 : les vraies) : celle de l'objet créé ; sans objet (enchantements), celle
-- de son sort, la même que dans la fenêtre de métier du jeu. Jamais de « ? » : en dernier secours, celle du métier
function ns:RecipeIcon(e)
  if e.icon then return e.icon end
  local own = realIcon((C_Item and C_Item.GetItemIconByID) or GetItemIcon, e.item)
  local t = own or realIcon((C_Spell and C_Spell.GetSpellTexture) or GetSpellTexture, e.spell)
  if own or not e.item then e.icon = t end -- (image de l'objet pas encore donnée par le jeu : redemandée)
  return t or ns.RecipeLineIcon(e.line)
end
-- Contrôle (/wfo verif) : nombre de recettes et de composants affichés, et ceux dont le jeu n'a pas donné l'image
function ns:CheckRecipeIcons()
  local n, seen, bad = 0, {}, {}
  for _, l in ipairs(ns.RECIPE_LINES) do
    for _, e in ipairs(self:RecipeBook(l[1])) do
      n = n + 1
      self:RecipeIcon(e)
      if not e.icon then bad[#bad + 1] = "s" .. e.spell end
      for i = 1, #e.reag, 2 do
        local id = e.reag[i]
        if not seen[id] then
          seen[id] = true; n = n + 1
          if not realIcon((C_Item and C_Item.GetItemIconByID) or GetItemIcon, id) then bad[#bad + 1] = "i" .. id end
        end
      end
    end
  end
  return n, bad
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
-- Seulement les listes d'un métier que le membre a (sa fiche, ou l'annuaire des métiers du jeu) : les artisans d'une
-- recette sont toujours parmi les membres comptés pour ce métier (15/12/2026 : 8 artisans pour 5 enchanteurs, une
-- vieille liste lue dans la fenêtre d'un autre)
local gIndex, gLists = {}, {}
local function hasProf(m, name, prof, game)
  local mine, theirs = type(m.profs) == "table" and m.profs or {}, type(game[name]) == "table" and game[name] or {}
  -- Métiers inconnus (ni fiche ni annuaire) : rien pour contredire la liste, elle compte
  if #mine == 0 and #theirs == 0 then return true end
  for _, p in ipairs(mine) do if p.n == prof then return true end end
  for _, p in ipairs(theirs) do if p.n == prof then return true end end
  return false
end
-- Ce membre a-t-il ce métier ? Partout où l'on cherche qui sait faire une recette
function ns:MemberHasProf(name, m, prof)
  local d = self.GuildDB and self:GuildDB()
  return hasProf(type(m) == "table" and m or {}, name, prof, d and type(d.gameProfs) == "table" and d.gameProfs or {})
end
-- Listes reprises de ton ancien addon (ImportOneForAll.lua, ns.db.ofaGuildRecipes[guilde][« Prénom Nom »]) : seulement
-- pour un membre encore dans la liste de la guilde, un métier dont FORGEVER n'a pas de liste à lui, et 30 jours au plus
local OFA_DAYS = 30 * 86400
local function ofaLists(self, members, out)
  local all = type(self.db.ofaGuildRecipes) == "table" and self.db.ofaGuildRecipes or nil
  local g = all and IsInGuild and IsInGuild() and GetGuildInfo and GetGuildInfo("player")
  local o = g and type(all[g]) == "table" and all[g]
  if not o or not self.GuildRoster then return end
  local okR, roster = pcall(self.GuildRoster, self)
  if not okR or type(roster) ~= "table" then return end
  local full = {}
  for n in pairs(roster) do full[tostring(n):gsub("%-[^%-]*$", "")] = n end
  local now = time()
  for short, rec in pairs(o) do
    local name = full[short]
    if name and type(rec) == "table" and type(rec.r) == "table" and now - (tonumber(rec.t) or 0) < OFA_DAYS then
      local m = members[name]
      local mine = m and type(m.recipes) == "table" and m.recipes or {}
      for prof, l in pairs(rec.r) do
        if mine[prof] == nil then out[#out + 1] = { name, prof, l, m or {} } end
      end
    end
  end
end
function ns:GuildRecipeIndex()
  if not self.GuildMembersAndMe then return gIndex end
  local ok, members = pcall(self.GuildMembersAndMe, self)
  if not ok then return gIndex end
  local d = self.GuildDB and self:GuildDB()
  local game = d and type(d.gameProfs) == "table" and d.gameProfs or {}
  -- Toutes les listes comptées : { nom, métier, liste, fiche }
  local lists = {}
  for name, m in pairs(members) do
    for prof, l in pairs(type(m.recipes) == "table" and m.recipes or {}) do lists[#lists + 1] = { name, prof, l, m } end
  end
  pcall(ofaLists, self, members, lists)
  local same, n = true, 0
  for _, e in ipairs(lists) do
    if hasProf(e[4], e[1], e[2], game) then
      n = n + 1
      if gLists[e[1] .. "\1" .. e[2]] ~= e[3] then same = false end
    end
  end
  if same and n == gLists.n then return gIndex end
  gIndex, gLists = {}, { n = n }
  for _, e in ipairs(lists) do
    local name, prof, l = e[1], e[2], e[3]
    if hasProf(e[4], name, prof, game) then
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
-- Membres par métier : { [nom du métier] = { { name, rank } } }, le plus avancé d'abord
function ns:ProfessionMembers()
  local out, seen = {}, {}
  local ok, list = pcall(self.GuildProfessions or function() return {} end, self)
  for _, p in ipairs(ok and list or {}) do
    local key = tostring(p.name) .. "\1" .. tostring(p.n)
    if not seen[key] then
      seen[key] = true
      local t = out[p.n]
      if not t then t = {}; out[p.n] = t end
      t[#t + 1] = { name = p.name, rank = tonumber(p.r) or 0 }
    end
  end
  for _, t in pairs(out) do table.sort(t, function(a, b) if a.rank ~= b.rank then return a.rank > b.rank end return a.name < b.name end) end
  return out
end
-- Membres assez avancés pour l'apprendre dès maintenant, quand personne ne la connaît : { noms courts }
function ns:RecipeLearners(e, members)
  local out = {}
  for _, m in ipairs((members or self:ProfessionMembers())[e.prof] or {}) do
    if m.rank > 0 and m.rank >= (e.skill or 0) then out[#out + 1] = { name = ns.ShortName(m.name), rank = m.rank } end
  end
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
-- Combien tu peux en faire avec tes sacs et ta banque (nombre de fabrications). « bags » : tes sacs seulement, ce que le
-- jeu laisse vraiment fabriquer maintenant (les boutons « Fabriquer »)
function ns:RecipeCraftable(e, bags)
  local most
  for i = 1, #e.reag, 2 do
    local n = math.floor(self:OwnedCount(e.reag[i], bags) / math.max(1, e.reag[i + 1]))
    if not most or n < most then most = n end
    if most == 0 then return 0 end
  end
  return most or 0
end

---------------------------------------------------------------------------
-- Où l'apprendre : lignes { titre, texte, way = maître, vendeur ou créature à marquer sur la carte }
---------------------------------------------------------------------------
-- PNJ d'une recette (RecipeSourcesData.lua) : { name, place, map, x, y } ; nil : inconnu
local npcs = {}
local function placeName(area, map)
  area = tonumber(area)
  local n = area and (ns.INSTANCE_INFO and ns.INSTANCE_INFO[area] and ns.InstanceName and ns.InstanceName(area) or ns.ZoneName(area))
  if not n and map and C_Map and C_Map.GetMapInfo then
    local ok, mi = pcall(C_Map.GetMapInfo, map)
    n = ok and type(mi) == "table" and ns.isStr(mi.name) and mi.name or nil
  end
  return n
end
local FAIRE = { [14846] = true, [14847] = true }
function ns.RecipeNpc(id)
  id = tonumber(id)
  local raw = id and (ns.REAGENT_NPCS and ns.REAGENT_NPCS[id] or ns.RECIPE_NPCS and ns.RECIPE_NPCS[id] -- (composants : ComposantsData.lua, avec le camp des vendeurs)
    or ns.REP_NPCS and ns.REP_NPCS[id]) -- (guide des réputations : ReputationsOuData.lua)
  if not raw then return nil end
  local n = npcs[id]
  if not n then
    local fr, en, area, map, x, y, side = raw:match("^([^|]*)|([^|]*)|([^|]*)|?([^|]*)|?([^|]*)|?([^|]*)|?([^|]*)$")
    n = { id = id, fr = fr ~= "" and fr ~= "?" and fr or en, en = en, ask = fr == "?", area = tonumber(area), map = tonumber(map), x = tonumber(x), y = tonumber(y),
      side = side ~= "" and side or nil }
    npcs[id] = n
  end
  -- Nom français inconnu de ces données : demandé au jeu, une fois
  if n.ask and ns.LANG ~= "en" and ns.ResolveNpcNames then n.ask = false; pcall(ns.ResolveNpcNames, ns, { id }) end
  local learned = ns.db and ns.db.npcNames and ns.db.npcNames[id]
  n.name = ns.LANG == "en" and n.en or learned or n.fr
  n.place = placeName(n.area, n.map)
  n.side = n.side or ns.NpcCamp and ns.NpcCamp(id) or nil
  -- Foire de Sombrelune : ces données la placent en Elwynn ; le mois où elle est à Mulgore, sa place n'est pas connue.
  -- La Horde n'est donc jamais envoyée en Elwynn.
  if FAIRE[id] then
    n.place = ns.FrEn("Foire de Sombrelune", "Darkmoon Faire")
    if n.x0 == nil then n.x0, n.y0, n.map0 = n.x, n.y, n.map end
    local horde = ns.MySide and ns.MySide() == "H"
    n.x, n.y, n.map = not horde and n.x0 or nil, not horde and n.y0 or nil, not horde and n.map0 or nil
  end
  return n
end
-- Herbes et filons (RecoltesData.lua) : { métier, compétence, zones = { { map, n } } }, les zones les plus fournies d'abord
local gatherOf = {}
function ns.GatherZones(id)
  if gatherOf[id] ~= nil then return gatherOf[id] or nil end
  local res = false
  for i, n in ipairs(ns.NODES or {}) do
    if n[3] == id then
      res = res or { line = n[1], skill = n[2], zones = {} }
      res.skill = math.min(res.skill, n[2])
      for map, l in pairs(ns.NODE_SPOTS or {}) do
        if l[i] then
          local c = #ns.NodePoints(map, i)
          if c >= 8 then res.zones[#res.zones + 1] = { map = map, n = c, node = i } end
        end
      end
    end
  end
  if res then table.sort(res.zones, function(a, b) if a.n ~= b.n then return a.n > b.n end return a.map < b.map end) end
  gatherOf[id] = res
  return res or nil
end
-- Désenchantement (ConfortCadresData.lua) : quels objets donnent ce composant, par qualité et niveau d'objet ; nil : aucun
function ns.DisenchantSources(id)
  local parts = {}
  local function span(lo, hi) return hi >= 999 and ns.FrEn(lo .. " et plus", lo .. " and up") or ns.FrEn(lo .. " à " .. hi, lo .. " to " .. hi) end
  -- Verts : armures et armes à part quand elles ne donnent pas la même chose (sur Forever, de 21 à 30, une arme donne
  -- l'essence de magie supérieure et jamais l'essence astrale ; avant le 24/12/2026 la ligne disait « verts » pour tout)
  local lo, a, b = 5, nil, nil
  local wa, wb
  for _, g in ipairs(ns.DISENCHANT_GREEN or {}) do
    local wEss = (ns.DISENCHANT_WEAPON_ESSENCE or {})[g[1]] or g[5]
    if g[2] == id or g[5] == id or g[8] == id then a = a or lo; b = g[1] end
    if g[2] == id or wEss == id or g[8] == id then wa = wa or lo; wb = g[1] end
    lo = g[1] + 1
  end
  if a and a == wa and b == wb then parts[#parts + 1] = ns.FrEn("verts (niveau ", "green (level ") .. span(a, b) .. ")"
  else
    local t = {}
    if wa then t[#t + 1] = ns.FrEn("armes vertes (niveau ", "green weapons (level ") .. span(wa, wb) .. ")" end
    if a then t[#t + 1] = ns.FrEn("armures vertes (niveau ", "green armour (level ") .. span(a, b) .. ")" end
    if #t > 0 then parts[#parts + 1] = table.concat(t, ", ") end
  end
  for q, name in pairs({ [3] = { "bleus", "blue" }, [4] = { "épiques", "epic" } }) do
    lo, a, b = q == 3 and 21 or 5, nil, nil
    for _, g in ipairs(ns.DISENCHANT_HIGH and ns.DISENCHANT_HIGH[q] or {}) do
      -- (palier mal connu, épiques sous 40 : pas annoncé comme une source)
      if not g.unsure then for k = 2, #g do if g[k][1] == id then a = a or lo; b = g[1] end end end
      lo = g[1] + 1
    end
    -- (WoW Forever : les bleus sous 21 donnent poussière et essence, les épiques dès 56 parfois de grands éclats)
    for _, g in ipairs(q == 3 and ns.DISENCHANT_RARE_LOW or q == 4 and ns.DISENCHANT_EPIC_HIGH or {}) do
      for _, row in ipairs({ g[2], g[3] }) do
        for _, p in ipairs(row) do
          if p[1] == id then
            local from = q == 3 and (g[1] == 15 and 5 or 16) or (g[1] == 60 and 56 or 61)
            a = math.min(a or from, from); b = math.max(b or g[1], g[1])
          end
        end
      end
    end
    if a then parts[q] = ns.FrEn(name[1] .. " (niveau ", name[2] .. " (level ") .. span(a, b) .. ")" end
  end
  local out = {}
  for _, k in ipairs({ 1, 3, 4 }) do if parts[k] then out[#out + 1] = parts[k] end end
  return #out > 0 and ns.FrEn("objets ", "items: ") .. table.concat(out, ", ") or nil
end
-- Où trouver un composant (ComposantsData.lua) : lignes { titre, texte, way = repère, gather = herbe ou filon }, au plus
-- max ; all : tout afficher. Les marchands de ton camp seulement, et les créatures, du plus près au plus loin (distance
-- réelle, sur ton continent) ; « stock limité » quand le marchand n'en a que quelques-uns ; une créature de donjon mène
-- à l'entrée du donjon. Puis les herbes et filons (zones) et le désenchantement.
function ns.ReagentWhere(id, max, all)
  local raw = id and (ns.REAGENT_WHERE and ns.REAGENT_WHERE[id] or ns.REP_WHERE and ns.REP_WHERE[id]) -- (apports des réputations : ReputationsOuData.lua)
  local gather = id and ns.GatherZones(id)
  local dis = id and ns.DisenchantSources(id)
  if not (raw or gather or dis) then return nil end
  max = all and 60 or max or 4
  local fac = UnitFactionGroup and UnitFactionGroup("player")
  fac = fac == "Alliance" and "A" or fac == "Horde" and "H" or nil
  local here = C_Map and C_Map.GetBestMapForUnit and select(2, pcall(C_Map.GetBestMapForUnit, "player"))
  local out = {}
  local function line(title, n, extra)
    local at = n.map and n.x
    local inst = n.area and ns.INSTANCE_INFO and ns.INSTANCE_INFO[n.area]
    local dist = n.dist and ns.DistanceText(n.dist)
    local l = { title, n.name .. (n.place and (" · " .. n.place) or "") .. (inst and at and " (" .. ns.Tr("entrée") .. ")" or "")
      .. (at and string.format(" (%.0f, %.0f)", n.x, n.y) or "") .. (dist and " · " .. dist or "") .. (extra or "") }
    if at then l.way = { name = inst and n.place and (n.place .. " (" .. ns.Tr("entrée") .. ")") or n.name, sub = title, zone = n.area, map = n.map, x = n.x, y = n.y } end
    out[#out + 1] = l
  end
  for part in tostring(raw or ""):gmatch("[^;]+") do
    local kind, total, list = part:match("^(%a)(%d*):(.+)$")
    total = tonumber(total)
    if kind == "v" or kind == "d" or kind == "k" then
      local t = {}
      for x in list:gmatch("%d+") do
        local n = ns.RecipeNpc(x)
        -- (un marchand de l'autre camp ne te vend rien ; une créature du tien ne se tue pas)
        if n and not (fac and n.side and (kind == "v") == (n.side ~= fac)) then
          n.dist = n.map and n.x and ns.DistanceTo and ns.DistanceTo(n.map, n.x, n.y) or nil
          t[#t + 1] = n
        end
      end
      -- Le plus près d'abord : distance réelle, sinon ta carte avant les autres
      table.sort(t, function(a, b)
        if (a.dist ~= nil) ~= (b.dist ~= nil) then return a.dist ~= nil end
        if a.dist and b.dist and a.dist ~= b.dist then return a.dist < b.dist end
        local ha, hb = a.map == here, b.map == here
        if ha ~= hb then return ha end
        return a.id < b.id
      end)
      local title = kind == "v" and ns.Tr("Marchand") or kind == "d" and ns.Tr("Butin") or ns.Tr("Dépeçage")
      local limit = kind == "v" and ns.VendorLimited(id) and " · " .. ns.Tr("stock limité") or nil
      local room = all and #t or 2
      for i = 1, math.min(room, #t) do if #out < max then line(title, t[i], limit) end end
      local rest = math.max(#t, total or 0) - math.min(room, #t)
      if rest > 0 and #out < max then out[#out + 1] = { "", ns.FrEn("et " .. rest .. " autres", "and " .. rest .. " more"), more = true } end
    elseif kind == "f" and #out < max then
      local names = {}
      for m in list:gmatch("%d+") do
        local ok, mi = pcall(C_Map.GetMapInfo, tonumber(m))
        if ok and type(mi) == "table" and ns.isStr(mi.name) then names[#names + 1] = mi.name end
      end
      if #names > 0 then out[#out + 1] = { ns.Tr("Pêche"), table.concat(names, ", ") } end
    elseif kind == "c" and #out < max then
      out[#out + 1] = { ns.Tr("Dans"), ns.CraftItemName(tonumber(list)) }
    end
  end
  -- Herbe ou filon : les zones les plus fournies (clic : la carte avec les points)
  if gather and #gather.zones > 0 and #out < max then
    local names, room = {}, all and #gather.zones or 3
    for i = 1, math.min(room, #gather.zones) do
      local ok, mi = pcall(C_Map.GetMapInfo, gather.zones[i].map)
      if ok and type(mi) == "table" and ns.isStr(mi.name) then names[#names + 1] = mi.name end
    end
    local rest = #gather.zones - math.min(room, #gather.zones)
    if #names > 0 then
      out[#out + 1] = { ns.RecipeLineLabel(gather.line), ns.FrEn("compétence " .. gather.skill, "skill " .. gather.skill) .. " · " .. table.concat(names, ", ")
        .. (rest > 0 and ns.FrEn(" et " .. rest .. " autres", " and " .. rest .. " more") or ""), gather = gather, more = rest > 0 or nil }
    end
  end
  if dis and #out < max then out[#out + 1] = { ns.Tr("Désenchantement"), dis } end
  -- Le titre n'est écrit que sur la première ligne de chaque sorte
  local title
  for _, l in ipairs(out) do if l[1] == title then l[1] = "" elseif l[1] ~= "" then title = l[1] end end
  return #out > 0 and out or nil
end
-- Il y a plus à voir que ce qui est montré (« et N autres ») : « Tout afficher » sert
function ns.ReagentWhereMore(lines)
  for _, l in ipairs(lines or {}) do if l.more then return true end end
  return false
end
-- Le premier endroit où aller (avec sa position) : repère et carte
function ns.ReagentGo(id)
  for _, l in ipairs(ns.ReagentWhere(id, 8) or {}) do
    if l.way then ns.GoTo(l.way.map, l.way.x, l.way.y, l.way.name, true) return true end
    if l.gather and ns.GatherShow then ns.GatherShow(l.gather.zones[1].map, nil, { l.gather.zones[1].node }) return true end
  end
  return false
end
-- Recette qu'apprend un objet (patron, plans, formule… tombés en donjon ou vendus) : son sort, ou nil
local scrollOf
function ns.RecipeSpellOfScroll(item)
  if not item then return nil end
  if not scrollOf then
    scrollOf = {}
    for _, rows in pairs(ns.RECIPES or {}) do
      for _, raw in ipairs(rows) do
        local sp, teach = raw:match("^(%d+)|%d*|%d*|(%d+)|")
        if sp and not scrollOf[tonumber(teach)] then scrollOf[tonumber(teach)] = tonumber(sp) end
      end
    end
  end
  return scrollOf[item]
end
-- Outils et atelier d'une recette (PlanMetierData.lua, lu par ns.RecipeNeeds) : « Marteau de forgeron (tu l'as) · près d'une
-- enclume » ; 2e valeur : il te manque un outil
local PLACE = { anvil = { "près d'une enclume", "next to an anvil" }, forge = { "près d'une forge", "next to a forge" },
  fire = { "près d'un feu", "next to a fire" }, rare = { "à un atelier particulier", "at a special workstation" } }
function ns.RecipeToolsText(spell)
  if not ns.RecipeNeeds then return nil end
  local at, tools = ns.RecipeNeeds(spell)
  local parts, missing = {}, false
  for _, id in ipairs(tools or {}) do
    local have = ns.HasTool(id)
    parts[#parts + 1] = ns.CraftItemName(id) .. (have and " |cff40ff40" .. ns.Tr("(tu l'as)") .. "|r" or " |cffff6060" .. ns.Tr("(il te manque)") .. "|r")
    if not have then missing = true end
  end
  if PLACE[at] then parts[#parts + 1] = ns.FrEn(PLACE[at][1], PLACE[at][2]) end
  if #parts == 0 then return nil end
  return table.concat(parts, " · "), missing
end
-- Objets de campement (CampementData.lua) : { { line, prof, rows = { { item, skill, spell, effect, e (recette), known } } } },
-- tes métiers d'abord
function ns:CampingObjects()
  local fac = UnitFactionGroup and UnitFactionGroup("player")
  local ranks = self:MyProfessionRanks()
  local out = {}
  for line, rows in pairs(ns.CAMPING or {}) do
    local g = { line = line, prof = ns.RecipeLineName(line), mine = ranks[line] ~= nil, rank = ranks[line], rows = {} }
    for _, raw in ipairs(rows) do
      local item, itemA, skill, spell, fr, en = raw:match("^(%d+)|(%d*)|(%d+)|(%d*)|([^|]*)|(.*)$")
      if item then
        local e = tonumber(spell) and self:RecipeBySpell(tonumber(spell))
        g.rows[#g.rows + 1] = { item = fac == "Alliance" and tonumber(itemA) or tonumber(item), skill = tonumber(skill), spell = tonumber(spell),
          effect = fr ~= "" and ns.FrEn(fr, en) or en, e = e, known = e and self:RecipeKnown(e, ranks) or false }
      end
    end
    out[#out + 1] = g
  end
  table.sort(out, function(a, b) if a.mine ~= b.mine then return a.mine end return (a.prof or "") < (b.prof or "") end)
  return out
end
-- Lignes d'une liste de PNJ : ceux d'un donjon regroupés (« A, B · Les Mortemines »), les autres chacun sur la sienne
-- avec leur position. list : { { title, npc } }
local function npcLines(out, list, max)
  local shown, last = 0, nil
  for _, x in ipairs(list) do
    local n = x[2]
    local at = n.map and n.x
    if last and not at and last.key == (n.place or "?") .. x[1] and last.n < 3 then
      last.n = last.n + 1
      last.names = last.names .. ", " .. n.name
      last.line[2] = last.names .. (n.place and (" · " .. n.place) or "")
      shown = shown + 1
    elseif #out < max then
      local line = { x[1], n.name .. (n.place and (" · " .. n.place) or "") .. (at and string.format(" (%.0f, %.0f)", n.x, n.y) or "") }
      if at then line.way = { name = n.name, sub = x[1], zone = n.area, map = n.map, x = n.x, y = n.y } end
      out[#out + 1] = line
      last = not at and { key = (n.place or "?") .. x[1], n = 1, names = n.name, line = line } or nil
      shown = shown + 1
    end
  end
  -- Le titre n'est écrit que sur la première ligne de chaque sorte
  local title
  for _, l in ipairs(out) do if l[1] == title then l[1] = "" else title = l[1] end end
  return shown
end
-- Recette qui tombe dans le monde (RecipeWorldData.lua) : « monstres de niveau 45 à 60 », et sa zone quand elle n'en a
-- qu'une ou deux ; nil : niveau inconnu
local function worldLevels(spell)
  local raw = ns.RECIPE_WORLD and ns.RECIPE_WORLD[spell]
  local out = {}
  for one in tostring(raw or ""):gmatch("[^,]+") do
    local area, a, b = one:match("^(%d+):(%d+)%-(%d+)$")
    if not area then a, b = one:match("^(%d+)%-(%d+)$") end
    local p = area and placeName(area)
    if a then
      local lv = a .. (a ~= b and ns.FrEn(" à ", "–") .. b or "")
      out[#out + 1] = (#out == 0 and ns.FrEn("monstres de niveau " .. lv, "level " .. lv .. " monsters") or ns.FrEn("niveau ", "level ") .. lv)
        .. (p and " · " .. p or "")
    end
  end
  return #out > 0 and table.concat(out, ", ") or nil
end
-- Créatures qui la donnent : lignes, nombre connu
local function dropLines(e)
  local total, rest = tostring(ns.RECIPE_DROPS and ns.RECIPE_DROPS[e.spell] or ""):match("^(%d+)|(.+)$")
  if not total then return nil end
  total = tonumber(total)
  local list, out = {}, {}
  for kind, id in rest:gmatch("([bz]?)(%d+)") do
    if kind == "z" then
      local p = placeName(id)
      if p then list[#list + 1] = { "Butin", { name = "monstres", place = p } } end
    else
      local n = (not ns.NpcKillable or ns.NpcKillable(id)) and ns.RecipeNpc(id)
      if n then list[#list + 1] = { kind == "b" and "Boss" or "Butin", n } end
    end
  end
  if #list == 0 then return nil end
  local shown = npcLines(out, list, total > 40 and 4 or 5)
  if total > 40 then
    local lv = worldLevels(e.spell)
    table.insert(out, 1, { "Butin", "rare, sur " .. (lv and "les " .. lv or "beaucoup de monstres") .. " (" .. total .. " connus), par exemple :" })
  elseif total > shown then
    local more = total - shown
    out[#out + 1] = { "", "et " .. more .. (more > 1 and " autres créatures" or " autre créature") }
  end
  return out, total, list
end
local function myFaction()
  local fac = UnitFactionGroup and UnitFactionGroup("player")
  return fac == "Alliance" and "A" or (fac == "Horde" and "H" or nil)
end

-- Recette qu'on peut obtenir aujourd'hui sur WoW Forever : au moins une source connue et ouverte. Écartées : les restes
-- d'anciennes saisons dans les fichiers du jeu (aucune source), ce qui vient d'un raid sans date d'ouverture et les
-- objets des prochaines mises à jour (ils reviennent d'eux-mêmes à l'ouverture : Instances.lua, ItemsData.lua).
-- r : fiche de Professions.lua ; gardé pour la journée
local REP_RAID = { [270] = 1977 } -- tribu Zandalar : réputation gagnée à Zul'Gurub
local function shutZone(area) return area and ns.InstanceOpen and ns:InstanceOpen(area) == false or false end
local function openToday(r, today)
  local need = ns.RECIPE_NEEDS and ns.RECIPE_NEEDS[r.spell]
  if need and shutZone(need) then return false end
  local d = r.creates and ns.DBItem and ns.DBItem(r.creates)
  if d and not ns:IsOpen(d, today) then return false end
  if r.rep and #r.rep > 0 then
    local any
    for _, x in ipairs(r.rep) do any = any or not shutZone(REP_RAID[x.id]) end
    if not any then return false end
  end
  if r.auto or r.favor or (r.src or ""):find("[^d]") or #(r.vendors or {}) > 0 then return true end
  if ns.RECIPE_FROM and ns.RECIPE_FROM[r.spell] then return true end
  for kind, id in tostring(ns.RECIPE_DROPS and ns.RECIPE_DROPS[r.spell] or ""):gsub("^%d+|", ""):gmatch("([bz]?)(%d+)") do
    local n = kind ~= "z" and ns.RecipeNpc(id)
    if not shutZone(kind == "z" and tonumber(id) or n and n.area) then return true end
  end
  return false
end
function ns:RecipeOpen(r)
  local today = ns.ContentToday()
  if r.openDay ~= today then r.openDay, r.open = today, openToday(r, today) end
  -- Son livre vu à l'hôtel des ventes : la preuve qu'on la trouve
  return r.open or (r.teach and self.AHPrice and self:AHPrice(r.teach) and true) or false
end
-- À montrer : disponible, ou déjà connue par toi, un de tes personnages ou la guilde
function ns:RecipeShown(e, mine, who)
  return self:RecipeOpen(e.r) or mine or #who > 0 or #self:RecipeAlts(e) > 0
end

-- Vendeurs de ton camp : { { "Vendeur", pnj } }
local function vendorList(r)
  local fac, list, seen = myFaction(), {}, {}
  for _, v in ipairs(r.vendors or {}) do
    if (not v.fac or not fac or v.fac == fac) and not seen[v.npc] then
      seen[v.npc] = true
      local n = ns.RecipeNpc(v.npc)
      local area = tostring(v.areas):match("%-?%d+")
      if not n then n = { name = ns.NpcName(v.npc) or "Vendeur", place = area and ns.ZoneName(area) }
      elseif not n.place and area then n.place = ns.ZoneName(area) end
      list[#list + 1] = { "Vendeur", n }
    end
  end
  return list
end
-- Donneur d'une quête de recette : { name, sub, map, x, y } (RecipeQuestGiversData.lua, sinon les donneurs de la carte)
function ns.RecipeQuestGiver(qid)
  local raw = ns.RECIPE_QUEST_GIVERS and ns.RECIPE_QUEST_GIVERS[tonumber(qid) or 0]
  if raw then
    local kind, id, en, map, x, y = raw:match("^(%a)|(%d+)|([^|]*)|(%d+)|([%d.]+)|([%d.]+)$")
    if kind then
      local name = kind == "n" and ns.NpcName and ns.NpcName(tonumber(id)) or nil
      return { name = ns.isStr(name) and name or en, sub = ns.Tr("quête"), map = tonumber(map), x = tonumber(x), y = tonumber(y) }
    end
  end
  return ns.QuestGiverAt and ns.QuestGiverAt(qid) or nil
end
-- Numéros de ton camp dans « 12920:H,12939:A » (sans lettre : les deux camps)
local function mineOf(list)
  local fac, out = myFaction(), {}
  for id, f in list:gmatch("(%d+):?(%a?)") do if f == "" or not fac or f == fac then out[#out + 1] = tonumber(id) end end
  return out
end
-- Contenant, objet à ramasser, fabrication, maître, quête… : { titre, texte, way } ; nil : rien de tel
local function otherLine(e)
  local kind, rest = tostring(ns.RECIPE_FROM and ns.RECIPE_FROM[e.spell] or ""):match("^(%a)|?(.*)$")
  if kind == "c" then
    local fr, en = rest:match("^([^|]*)|(.*)$")
    return { "Contenant", ns.LANG == "en" and en or fr }
  elseif kind == "o" then return { "À ramasser", placeName(rest) or "dans le monde" }
  elseif kind == "m" then
    local x = ns:RecipeBySpell(tonumber(rest))
    return { "Fabrication", "se fabrique en " .. (x and ns.RecipeLineLabel(x.line) or "Ingénierie") }
  elseif kind == "s" then return { "Apprise", "avec le métier" }
  elseif kind == "t" then
    local n, l = ns.RecipeNpc(mineOf(rest)[1]), {}
    if n then npcLines(l, { { "Maître", n } }, 1) end
    return l[1] or { "Maître", "maître de métier" }
  elseif kind == "q" then
    local n = ns.QuestTitle and ns.QuestTitle(mineOf(rest)[1])
    return { "Quête", ns.isStr(n) and n or "récompense de quête" }
  elseif kind == "n" then
    local name, area = rest:match("^([^|]*)|(.*)$")
    local p = placeName(area)
    return { "Butin", name .. (p and (" · " .. p) or "") }
  elseif kind == "w" then
    local lv = worldLevels(e.spell)
    return { "Butin", "rare, sur " .. (lv and "les " .. lv or "plusieurs créatures") }
  end
end
-- Texte de la fenêtre de métier du jeu pour une recette pas encore apprise, quand nos données n'en disent rien
local function gameSource(e)
  local f = C_TradeSkillUI and C_TradeSkillUI.GetRecipeSourceText
  local ok, t = pcall(f or function() end, e.spell)
  if not (ok and ns.isStr(t)) then return nil end
  t = t:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|n", " · "):gsub("%s*\n%s*", " · "):gsub("[ ·]+$", "")
  return t ~= "" and t or nil
end
-- Son livre a déjà été vu à l'hôtel des ventes
local function seenAtAH(r) return r.teach and ns.AHPrice and ns:AHPrice(r.teach) and true or false end
-- Vendeur ou quête réservés à l'autre camp : { titre, texte } ; un ami ou l'hôtel des ventes peuvent aider
local function otherSide(r)
  local fac = myFaction()
  if not fac then return nil end
  local side = "côté " .. (fac == "H" and "Alliance" or "Horde")
  for _, v in ipairs(r.vendors or {}) do
    if v.fac and v.fac ~= fac then
      local n, area = ns.RecipeNpc(v.npc), tostring(v.areas):match("%-?%d+")
      local place = n and n.place or area and ns.ZoneName(area)
      return { "Vendeur", side .. " : " .. (n and n.name or ns.NpcName(v.npc) or "marchand") .. (place and " · " .. place or "") }
    end
  end
  for _, q in ipairs(r.quests or {}) do
    if q.fac and q.fac ~= fac then
      local n = ns.QuestTitle and ns.QuestTitle(q.id)
      return { "Quête", side .. (ns.isStr(n) and " : " .. n or "") }
    end
  end
end
-- En quelques mots, pour une ligne de liste : « Maître de métier · 5 pa », « Boss : Edwin VanCleef »
function ns:RecipeShortSource(e)
  local r = e.r or {}
  local src = r.src or ""
  local function has(c) return src:find(c, 1, true) ~= nil end
  if r.auto then return "Apprise avec le métier" end
  if has("t") then return "Maître de métier" .. ((r.cost or 0) > 0 and (" · " .. ns.MoneyText(r.cost)) or "") end
  if has("v") or #(r.vendors or {}) > 0 then
    local v = vendorList(r)[1]
    if v then return "Vendeur : " .. v[2].name .. (v[2].place and (" · " .. v[2].place) or "") end
    if #(r.vendors or {}) == 0 then return "Vendeur de recettes" end
  end
  if has("q") then
    local fac, mine = myFaction(), #(r.quests or {}) == 0
    for _, q in ipairs(r.quests or {}) do
      local ok = not q.fac or not fac or q.fac == fac
      local n = ok and ns.QuestTitle and ns.QuestTitle(q.id)
      if ns.isStr(n) then return "Quête : " .. n end
      mine = mine or ok
    end
    if mine then return "Récompense de quête" end
  end
  local _, total, list = dropLines(e)
  local lv = worldLevels(e.spell)
  if list then
    local x = list[1]
    if x[1] == "Butin" and total > 40 then return "Butin rare" .. (lv and " : " .. lv or "") end
    return x[1] .. " : " .. x[2].name .. (x[2].place and (" · " .. x[2].place) or "")
  end
  local o = otherLine(e)
  if o then return o[1] .. " : " .. o[2] end
  if lv then return "Butin rare : " .. lv end
  local side = otherSide(r)
  if side then return side[1] .. " " .. side[2] end
  if has("d") or has("w") then return "Butin" end
  if has("f") then return "Pêche" end
  if has("c") then return "Contenant" end
  if r.favor then return "Faveur des marchands" end
  return gameSource(e) or seenAtAH(r) and "Vue à l'hôtel des ventes" or "Source pas encore connue"
end
function ns:RecipeSources(e)
  local r, out = e.r, {}
  if not r then return out end
  local src = r.src or ""
  local fac = myFaction()
  local function has(c) return src:find(c, 1, true) ~= nil end
  local function addAll(l) for _, x in ipairs(l) do out[#out + 1] = x end end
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
    local t, l = vendorList(r), {}
    if #t > 0 then
      local more = #t - npcLines(l, t, 4)
      if more > 0 then l[#l + 1] = { "", "et " .. more .. (more > 1 and " autres vendeurs" or " autre vendeur") } end
      addAll(l)
    elseif #r.vendors > 0 then out[#out + 1] = otherSide(r) or { "Vendeur", "pas de vendeur connu pour ton camp" }
    else out[#out + 1] = { "Vendeur", "marchand de recettes" } end
  end
  if has("q") then
    local t, giver = {}, nil
    for _, q in ipairs(r.quests) do
      if not q.fac or not fac or q.fac == fac then
        local n = ns.QuestTitle and ns.QuestTitle(q.id)
        local z = q.area and ns.ZoneName(q.area)
        t[#t + 1] = (ns.isStr(n) and n or "quête") .. (q.level and (" (niveau " .. q.level .. ")") or "") .. (z and (" · " .. z) or "")
        -- Qui la donne, et où (repère sur la carte au clic)
        giver = giver or ns.RecipeQuestGiver(q.id)
      end
    end
    local side = #t == 0 and #r.quests > 0 and otherSide({ quests = r.quests })
    -- (capture du 29/12/2026, Tente du camp : deux quêtes à la suite sur deux lignes collées, coupées n'importe où ;
    -- une quête par ligne)
    out[#out + 1] = side or { "Quête", #t > 0 and (table.concat(t, "\n", 1, math.min(2, #t)) .. (#t > 2 and "…" or "")) or "récompense de quête" }
    if giver and not side then
      local z = ns.ServiceMapName and ns.ServiceMapName(giver.map)
      out[#out + 1] = { "Donnée par", giver.name .. (z and z ~= "?" and (" · " .. z) or ""), way = giver }
    end
  end
  -- Quêtes à finir avant (What's Training 12.1.0) : celle qui apprend la recette, ou celle qui ouvre la vente
  local before = {}
  local function qName(id)
    local n = ns.QuestTitle and ns.QuestTitle(id)
    if ns.isStr(n) and n:find(tostring(id), 1, true) then n = nil end -- (« Quête n° … » : titre pas encore connu)
    return "« " .. (ns.isStr(n) and n or (ns.RECIPE_QUEST_REQ_NAMES and ns.RECIPE_QUEST_REQ_NAMES[id]) or ns.Tr("quête") .. " " .. id) .. " »"
  end
  local function done(id)
    local ok, v = pcall((C_QuestLog and C_QuestLog.IsQuestFlaggedCompleted) or function() end, id)
    return ok and v == true
  end
  for _, q in ipairs(r.quests) do
    local req = ns.RECIPE_QUEST_REQ and ns.RECIPE_QUEST_REQ[q.id]
    if req and (not q.fac or not fac or q.fac == fac) and not done(q.id) then
      for kind, list in req:gmatch("(%a):([^;]+)") do
        local ids, missing = {}, {}
        -- (une quête par race, toutes du même nom : le nom une seule fois)
        local seen = {}
        local function miss(id) local n = qName(id); if not seen[n] then seen[n] = true; missing[#missing + 1] = n end end
        for id in list:gmatch("%d+") do ids[#ids + 1] = tonumber(id) end
        if kind == "a" then for _, id in ipairs(ids) do if not done(id) then miss(id) end end
        elseif kind == "o" then
          local any = false
          for _, id in ipairs(ids) do any = any or done(id) end
          if not any then for _, id in ipairs(ids) do miss(id) end end
        elseif kind == "s" then
          local sp = ids[1] and ns:SpellLabel(ids[1])
          if sp and not (IsPlayerSpell and IsPlayerSpell(ids[1])) then before[#before + 1] = sp end
        end
        if #missing > 0 then before[#before + 1] = table.concat(missing, kind == "o" and (" " .. ns.Tr("ou") .. " ") or ", ") end
      end
    end
  end
  local vq = ns.RECIPE_VENDOR_QUEST and ns.RECIPE_VENDOR_QUEST[e.spell]
  if vq and not done(vq) then before[#before + 1] = qName(vq) .. " " .. ns.Tr("(pour que le vendeur la propose)") end
  local told = {}
  for _, t in ipairs(before) do if not told[t] then told[t] = true; out[#out + 1] = { "Avant", t } end end
  local l, o = dropLines(e), otherLine(e)
  if l then addAll(l) elseif has("d") and not o and not worldLevels(e.spell) then out[#out + 1] = { "Butin", gameSource(e) or "monstres et boss" } end
  if o and not (o[1] == "Apprise" and r.auto) then out[#out + 1] = o end
  if not l and not o and worldLevels(e.spell) then out[#out + 1] = { "Butin", "rare, sur les " .. worldLevels(e.spell) }
  elseif has("w") and not o then out[#out + 1] = { "Butin", "dans le monde" } end
  if has("f") then out[#out + 1] = { "Pêche", "bancs de poissons" } end
  if has("c") and not o then out[#out + 1] = { "Contenant", "caisses et coffres" } end
  local rep = self:RecipeRep(r)
  if rep then out[#out + 1] = { "Réputation", rep } end
  if r.favor then out[#out + 1] = { "Faveur", tostring(r.favor) } end
  if #out == 0 then out[1] = { "Source", gameSource(e) or seenAtAH(r) and "vue à l'hôtel des ventes" or "pas encore connue sur Forever" } end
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
  if ns.RefreshRecipeMini then ns.RefreshRecipeMini() end
  if ns.RefreshRecipeFavWin then ns.RefreshRecipeFavWin() end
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

-- Ce que tu possèdes d'un objet : sur ce personnage (sacs et banque, en direct) et sur tes autres personnages.
-- La liste de courses compte au choix (Réglages › Liste de courses) : tout, ce personnage, ou ses sacs seulement.
function ns:OwnedEverywhere(id)
  local how = self.Confort and self:Confort("listCount") or "all"
  local mine, others = self:OwnedCount(id), 0
  if how == "bags" or how == "bagsAlts" then
    local GetCount = (C_Item and C_Item.GetItemCount) or GetItemCount
    local ok, n = pcall(GetCount or function() end, id, false)
    mine = ok and ns.isNum(n) and n or 0
    if how == "bags" then return mine, 0 end
  end
  if how == "char" then return mine, 0 end
  -- « bagsAlts » : les sacs de chacun, sans aucune banque
  for _, c in ipairs(self.ItemCounts and self:ItemCounts(id) or {}) do
    if c.who ~= ns.charKey then others = others + c.bags + (how == "bagsAlts" and 0 or c.bank) end
  end
  return mine, others
end

-- Composants que tu fabriques toi-même (case « fabriquer moi-même » de la liste de courses) : leurs matières prennent leur
-- place, en arbre. Pour le compte : { [objet] = true }
function ns:CraftListMakeSet()
  if not self.db then return {} end
  self.db.craftListMake = type(self.db.craftListMake) == "table" and self.db.craftListMake or {}
  return self.db.craftListMake
end
function ns:CraftListSetMake(id, on)
  self:CraftListMakeSet()[id] = on and true or nil
  touched()
end
-- La recette qui fabrique cet objet ; nil : aucune
function ns:CraftListMaker(id)
  local spell = ns.RecipeSpellOfItem(id)
  local e = spell and self:RecipeBySpell(spell)
  return e and #e.reag > 0 and e or nil
end
-- Qui peut le fabriquer : toi, tes autres personnages, puis ta guilde (noms courts)
function ns:CraftListMakers(e)
  local out = {}
  if self:RecipeKnown(e) then out[1] = ns.Tr("toi") end
  for _, n in ipairs(self:RecipeAlts(e)) do out[#out + 1] = n end
  local me = ns.GuildMe and ns.GuildMe()
  for _, n in ipairs(self:RecipeKnowers(e)) do
    local mine = n == me or (self.IsMyCharName and self:IsMyCharName(n))
    if not mine then out[#out + 1] = ns.ShortName and ns.ShortName(n) or n end
  end
  return out
end
-- Ce que tu as dans tes sacs seulement (le reste de « have » est dans ta banque)
local function inBags(id)
  local GetCount = (C_Item and C_Item.GetItemCount) or GetItemCount
  local ok, n = pcall(GetCount or function() end, id, false)
  return ok and ns.isNum(n) and n or 0
end

-- Total : { mats = { { id, need, have, bank, others, miss, unit, src, depth, maker, make, craft } }, cost (ce qu'il reste à
-- acheter), unknown, missing, by = { [objet] = total }, flat = { les mêmes totaux, un par objet } }. Les composants qui manquent d'abord, puis par nombre ; sous un
-- composant que tu fabriques toi-même, ses matières (arbre, cinq étages au plus, jamais un objet dans sa propre branche).
-- Ce que tu as déjà sert une fois : un objet présent à deux endroits de l'arbre n'est pas compté deux fois.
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
  local out = { mats = {}, cost = 0, unknown = 0, missing = 0, by = {}, flat = {} }
  local makeSet, pool, path = self:CraftListMakeSet(), {}, {}
  local function node(id, n, depth)
    local p = pool[id]
    if not p then local mine, others = self:OwnedEverywhere(id); p = { mine, others, mine - math.min(mine, inBags(id)) }; pool[id] = p end
    local have = math.min(p[1], n); p[1] = p[1] - have
    local others = math.min(p[2], n - have); p[2] = p[2] - others
    local bank = math.min(p[3], have); p[3] = p[3] - bank
    local m = { id = id, need = n, have = have, bank = bank, others = others, miss = n - have - others, depth = depth, kids = {} }
    local e = self:CraftListMaker(id)
    if e then m.maker, m.make = e, makeSet[id] and true or false end
    if m.miss > 0 and m.make and depth < 5 and not path[id] then
      m.craft = m.miss
      path[id] = true
      local times = math.ceil(m.miss / math.max(1, e.made or 1))
      for i = 1, #e.reag, 2 do m.kids[#m.kids + 1] = node(e.reag[i], e.reag[i + 1] * times, depth + 1) end
      path[id] = nil
      m.miss = 0 -- (fabriqué : ce qui manque, ce sont ses matières)
    end
    local c = self:ItemCost(id)
    m.unit, m.src = c.unit, c.src
    if m.miss > 0 and m.unit then out.cost = out.cost + m.unit * m.miss end
    local b = out.by[id]
    if b then b.need, b.have, b.others, b.miss = b.need + m.need, b.have + m.have, b.others + m.others, b.miss + m.miss
    else b = { id = id, need = m.need, have = m.have, others = m.others, miss = m.miss, unit = m.unit }; out.by[id] = b; out.flat[#out.flat + 1] = b end
    return m
  end
  local top = {}
  for _, id in ipairs(order) do top[#top + 1] = node(id, need[id], 0) end
  local function lacks(m) return m.miss > 0 or (m.craft and true) or false end
  table.sort(top, function(a, b)
    if lacks(a) ~= lacks(b) then return lacks(a) end
    if a.miss ~= b.miss then return a.miss > b.miss end
    if a.need ~= b.need then return a.need > b.need end
    return a.id < b.id
  end)
  local function flat(m) out.mats[#out.mats + 1] = m; for _, k in ipairs(m.kids) do flat(k) end end
  for _, m in ipairs(top) do flat(m) end
  -- Composants à trouver : chacun une fois
  for _, b in ipairs(out.flat) do
    if b.miss > 0 then out.missing = out.missing + 1; if not b.unit then out.unknown = out.unknown + 1 end end
  end
  return out
end

-- Le même total, gardé deux secondes (infobulles : relues à chaque survol)
local kept = { gen = -1, t = -1e9 }
function ns:CraftListTotalsSoon()
  local now = GetTime and GetTime() or 0
  if kept.tot and kept.gen == ns.craftListGen and now - kept.t < 2 and now >= kept.t then return kept.tot end
  kept.tot, kept.gen, kept.t = self:CraftListTotals(), ns.craftListGen, now
  return kept.tot
end
-- Ce qui manque et que tu sais fabriquer toi-même (barres à fondre, étoffes…) : { { spell, n, e, item } }
function ns:CraftListMakeable(tot)
  local out = {}
  for _, m in ipairs((tot or self:CraftListTotals()).mats) do
    local spell = m.miss > 0 and not m.make and ns.RecipeSpellOfItem(m.id)
    local e = spell and self:RecipeBySpell(spell)
    if e and self:RecipeKnown(e) and self:CraftListGet(spell) == 0 then
      out[#out + 1] = { spell = spell, e = e, item = m.id, n = math.ceil(m.miss / math.max(1, e.made or 1)) }
    end
  end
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
    local note = m.craft and (" (" .. T("je le fabrique") .. ")") or m.miss == 0 and (" (" .. T("complet") .. ")") or (m.miss < m.need and (" (" .. T("manque") .. " " .. m.miss .. ")") or "")
    out[#out + 1] = string.rep("  ", m.depth or 0) .. "- " .. m.need .. " x " .. plainName(m.id) .. note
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
  if ns.Restricted() then ns.Notice("Le jeu bloque les messages pour le moment : réessaie après le combat.") return false end
  local send = (C_ChatInfo and C_ChatInfo.SendChatMessage) or SendChatMessage
  local msgs = self:CraftListMessages()
  if not send or #msgs == 0 then return false end
  if #msgs > 8 then
    ns.Notice("Liste trop longue pour la discussion : utilise « Copier ».")
    return false
  end
  for _, m in ipairs(msgs) do pcall(send, m, channel, nil, target) end
  return true
end
