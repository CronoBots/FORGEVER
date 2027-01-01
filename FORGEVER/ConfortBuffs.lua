local ADDON, ns = ...

-- Confort, « Outils » : rappel de buffs et rangs dépassés dans les barres d'action.
-- Comportements étudiés dans OneForAll (GPL-3), écrits pour FORGEVER. L'addon ne lance jamais un sort : un clic du
-- joueur sur la carte passe par un bouton sécurisé du jeu, préparé hors combat. À l'entrée en combat, ceux des buffs qui
-- manquent déjà restent cliquables jusqu'à la fin (21/12/2026 : « si l'on clique dessus ça l'active ? »).

local SIZES = ns.CONFORT_SIZES
ns.ConfortDefine("combat", "Buffs", {
  { key = "buffReminder", label = "Rappel de tes buffs", desc = "Une petite icône quand un buff manque ou va finir, en instance ou en combat dans le monde. Un clic dessus relance le sort, même en combat s'il manquait déjà au début.", def = false, ofa = "buffReminder",
    more = { { key = "buffChoice", kind = "action", button = "Choisir…", run = function() ns:ShowBuffChoice() end } } },
  { key = "buffItems", parent = "buffReminder", label = "Nourriture, élixirs et huiles de tes sacs", desc = "Ceux qui servent à ta spécialisation. Un clic sur la carte les utilise.", def = false },
  { key = "buffInst", parent = "buffReminder", label = "Les consommables seulement en donjon et en raid", desc = "Ailleurs, aucune carte pour ta nourriture et tes élixirs.", def = true },
  { key = "buffAsk", parent = "buffReminder", label = "Buffs des autres joueurs", desc = "En donjon et en raid : une carte quand un buff utile à ta classe manque et qu'un joueur du groupe peut le lancer. Un clic lui envoie un petit message privé.", def = true },
  { key = "buffSleepCities", parent = "buffReminder", label = "Pas dans les capitales", desc = "Aucune carte tant que tu es en ville.", def = true, ofa = "buffSleepCities" },
  { key = "buffFlash", parent = "buffReminder", label = "Cartes qui brillent", desc = "Une lueur douce pour les remarquer.", def = true, ofa = "buffFlash", ofaDef = true },
  { key = "buffIconOnly", parent = "buffReminder", label = "Icônes seules", desc = "Plus discret : l'icône et le temps restant, sans le nom.", def = false, ofa = "buffIconOnly" },
  { key = "buffSnooze", parent = "buffReminder", label = "Bouton « Zz » sur chaque carte", desc = "Un clic : plus de carte pour ce buff jusqu'à ce que tu le relances. Le clic droit fait pareil.", def = false },
  { key = "buffScale", parent = "buffReminder", label = "Taille des cartes", desc = "Glisse une carte pour toutes les déplacer, clic droit pour l'ignorer.", kind = "choice", options = SIZES, def = 100, ofa = "buffScale", fromOfa = ns.ConfortNearest(SIZES),
    more = { { key = "buffTest", kind = "action", button = "Essayer", run = function() ns:TestBuffCards() end } } },
})
ns.ConfortDefine("combat", "Barres d'action", {
  { key = "lowRank", label = "Sorts de rang dépassé", desc = "À la connexion, en gagnant un niveau et après une visite chez ton maître, te propose de mettre le nouveau rang dans tes barres et tes clics sur les cadres. Liste : /wfo rangs.", def = false, ofa = "lowRank", ofaDef = true,
    more = { { key = "lowRankCheck", kind = "action", button = "Vérifier", run = function() ns:CheckLowRanks(true) end },
      { key = "lowRankKept", kind = "action", button = "Rangs gardés…", run = function() ns:ShowConfortList("ranks") end } } },
})

local function str(v) return ns.isStr(v) and v ~= "" and v or nil end
local function num(v) return ns.isNum(v) and v or nil end
local function now() return GetTime and GetTime() or 0 end
local function calm() return not (InCombatLockdown and InCombatLockdown()) end

local names = {}
local function spellName(id)
  if not names[id] then
    local ok, n = pcall(C_Spell and C_Spell.GetSpellName or function() end, id)
    names[id] = ok and str(n) or nil
  end
  return names[id]
end
-- Grimoire : nom → { rang le plus haut, numéro du sort }. Relu quand il change.
local book, listed
local function rankOf(id, sub)
  if not str(sub) and C_Spell and C_Spell.GetSpellSubtext then local ok, t = pcall(C_Spell.GetSpellSubtext, id); sub = ok and t or nil end
  return str(sub) and tonumber(sub:match("(%d+)")) or nil
end
local function spellbook()
  if book then return book end
  local B, found = C_SpellBook, {}
  if not (B and B.GetNumSpellBookSkillLines and B.GetSpellBookSkillLineInfo and B.GetSpellBookItemInfo) then return found end
  local bank = Enum and Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Player or 0
  for line = 1, B.GetNumSpellBookSkillLines() or 0 do
    local li = B.GetSpellBookSkillLineInfo(line)
    local from = li and num(li.itemIndexOffset) or 0
    for i = from + 1, from + (li and num(li.numSpellBookItems) or 0) do
      local ok, it = pcall(B.GetSpellBookItemInfo, i, bank)
      local id = ok and type(it) == "table" and (num(it.spellID) or num(it.actionID))
      local name = id and (str(it.name) or spellName(id))
      if name then
        local rank, old = rankOf(id, it.subName), found[name]
        if not old or (rank or 0) > (old.rank or 0) then found[name] = { rank = rank, id = id } end
      end
    end
  end
  if next(found) then book, listed = found, nil end -- (grimoire pas encore prêt à la connexion : relu la prochaine fois)
  return found
end

---------------------------------------------------------------------------
-- Buffs proposés, par classe. cast : sorts possibles, le premier connu sert (numéro du rang 1, le nom vient du jeu) ·
-- same : autres buffs qui comptent aussi (version de groupe, autre armure…) · on : surveillé au départ
---------------------------------------------------------------------------
local ARMOR = { 168, 7302, 6117 }
local ASPECTS = { 13165, 13163, 13161, 20043, 5118, 13159 }
local AURAS = { 465, 7294, 19746, 19876, 19888, 19891, 20218 }
-- Pierres de soins, des mineures aux majeures (et celles des talents) : l'une suffit
local STONES = { 5512, 19004, 19005, 5511, 19006, 19007, 5509, 19008, 19009, 5510, 19010, 19011, 9421, 19012, 19013 }
-- bag : ce que le sort met dans tes sacs (pierre, gemme) ; en avoir une suffit
local BUFFS = {
  MAGE = { { cast = { 7302, 168 }, same = ARMOR, on = true }, { cast = { 6117 }, same = ARMOR }, { cast = { 1459 }, same = { 23028 }, on = true },
    { cast = { 11426 } }, { cast = { 1463 } }, { cast = { 604 }, same = { 1008 } }, { cast = { 1008 }, same = { 604 } },
    { cast = { 10054, 10053, 3552, 759 }, bag = { 8008, 8007, 5513, 5514 } } }, -- (gemme de mana)
  PRIEST = { { cast = { 1243 }, same = { 21562 }, on = true }, { cast = { 588 }, on = true }, { cast = { 14752 }, same = { 27681 }, on = true },
    { cast = { 976 }, same = { 27683 } }, { cast = { 6346 } } },
  DRUID = { { cast = { 1126 }, same = { 21849 }, on = true }, { cast = { 467 } }, { cast = { 16864 }, on = true } },
  PALADIN = { { cast = { 19740 }, same = { 25782 } }, { cast = { 19742 }, same = { 25894 } }, { cast = { 20217 }, same = { 25898 } },
    { cast = { 20911 }, same = { 25899 } }, { cast = { 25780 } }, { cast = { 465 }, same = AURAS, on = true }, { cast = { 7294 }, same = AURAS } },
  SHAMAN = { { cast = { 324 }, on = true }, { cast = { 8232 }, weapon = 16 }, { cast = { 8024 }, weapon = 16 }, { cast = { 8033 }, weapon = 16 }, { cast = { 8017 }, weapon = 16 } },
  WARLOCK = { { cast = { 706, 687 }, same = { 687, 706 }, on = true }, { cast = { 19028 } }, { cast = { 6229 } },
    { cast = { 6201 }, bag = STONES, on = true }, { cast = { 693, 20752, 20755, 20756, 20757 }, bag = { 5232, 16892, 16893, 16895, 16896 } } }, -- (pierre de soins ; pierre d'âme)
  WARRIOR = { { cast = { 6673 }, on = true } },
  HUNTER = { { cast = { 19506 }, on = true }, { cast = { 13165 }, same = ASPECTS } },
  ROGUE = {},
}
-- Buffs des autres joueurs (30/12/2026, « en raid ou donjon, si un des buffs utiles pour la classe jouée n'est pas actif,
-- avoir un rappel pour demander au joueur qui peut le faire ») : by = la classe qui le lance · ids : sa version simple
-- et sa version de groupe (rang 1, le nom vient du jeu) · on : classes pour qui il est surveillé au départ · off :
-- classes à qui il est seulement proposé · bless : une bénédiction (un paladin n'en pose qu'une par joueur).
-- Numéros lus dans les données de Forever (SpellName, 30/12/2026) ; les bénédictions de salut, de lumière et du
-- sanctuaire n'y existent pas : pas proposées.
local EVERY = { "WARRIOR", "ROGUE", "HUNTER", "MAGE", "PRIEST", "WARLOCK", "DRUID", "PALADIN", "SHAMAN" }
local MANA = { "MAGE", "PRIEST", "WARLOCK", "DRUID", "PALADIN", "SHAMAN", "HUNTER" }
local ASK = {
  { by = "PRIEST", ids = { 1243, 21562 }, on = EVERY },                                        -- Mot de pouvoir : Robustesse, Prière de robustesse
  { by = "DRUID", ids = { 1126, 21849 }, on = EVERY },                                         -- Marque du fauve, Don du fauve
  { by = "MAGE", ids = { 1459, 23028 }, on = { "PRIEST", "WARLOCK", "DRUID", "PALADIN", "SHAMAN", "HUNTER" } }, -- Intelligence des Arcanes, Illumination des Arcanes
  { by = "PALADIN", ids = { 19740, 25782 }, bless = true, on = { "WARRIOR", "ROGUE", "HUNTER" }, off = { "DRUID", "SHAMAN" } }, -- Bénédiction de puissance
  { by = "PALADIN", ids = { 19742, 25894 }, bless = true, on = { "PRIEST", "MAGE", "WARLOCK", "DRUID", "SHAMAN" }, off = { "HUNTER" } }, -- Bénédiction de sagesse
  { by = "PALADIN", ids = { 20217, 25898 }, bless = true, on = EVERY },                        -- Bénédiction des rois (talent)
  { by = "PRIEST", ids = { 14752, 27681 }, off = MANA },                                       -- Esprit divin, Prière d'esprit (talent)
  { by = "PRIEST", ids = { 976, 27683 }, off = EVERY },                                        -- Protection contre l'ombre
  { by = "DRUID", ids = { 467 }, off = EVERY },                                                -- Épines
}
for _, e in ipairs(ASK) do e.key = "ask:" .. e.ids[1]; e.ask = e.by end
local function isAsk(key) return type(key) == "string" and key:sub(1, 4) == "ask:" end
local function among(list, class) for _, c in ipairs(list or {}) do if c == class then return true end end return false end
-- Ceux qui concernent ta classe (jamais ceux que ta classe lance elle-même : ils sont dans tes propres buffs)
local askList, askClass
local function askEntries()
  local _, class = UnitClass("player")
  if askList and askClass == class then return askList end
  local out = {}
  for _, e in ipairs(ASK) do
    if e.by ~= class and (among(e.on, class) or among(e.off, class)) then
      out[#out + 1] = { key = e.key, ask = e.by, ids = e.ids, bless = e.bless, on = among(e.on, class) }
    end
  end
  askList, askClass = out, class
  return out
end
ns._BuffAskEntries = askEntries -- (tests)
-- Pour tout le monde : pistage des ressources (l'un des trois suffit) et enchantement temporaire des armes (huile,
-- pierre, poison) ; celui-ci se pose depuis les sacs, sa carte ne fait que prévenir
local TRACK = { 2383, 2580, 2481 }
local COMMON = { { cast = { 2383 }, track = true }, { cast = { 2580 }, track = true }, { cast = { 2481 }, track = true },
  { key = "main", weapon = 16, label = "Arme principale : huile, pierre ou poison", icon = "INV_Potion_100" },
  { key = "off", weapon = 17, label = "Arme secondaire : huile, pierre ou poison", icon = "INV_Potion_100" } }
for _, t in pairs(BUFFS) do for _, e in ipairs(t) do e.key = e.cast[1] end end
for _, e in ipairs(COMMON) do e.key = e.key or e.cast[1] end

-- Sort à lancer pour cette ligne : numéro et nom, nil si le personnage n'en connaît aucun
local function castOf(e)
  local known = spellbook()
  for _, id in ipairs(e.cast or {}) do
    local n = spellName(id)
    if n and known[n] then return known[n].id, n end
  end
end
-- (pour les autres fichiers : ConfortRendre.lua, ConfortBijoux.lua)
function ns.KnownSpell(ids) return castOf({ cast = ids }) end
ns.SpellNameOf = spellName
-- Sorts ajoutés par le joueur (glissés depuis son grimoire dans la fenêtre de choix)
local function extra() local c = ns.ConfortChar(); c.buffsExtra = c.buffsExtra or {}; return c.buffsExtra end
local function entries()
  if listed and book then return listed end
  local _, class = UnitClass("player")
  local out, have = {}, {}
  for _, list in ipairs({ BUFFS[class] or {}, COMMON }) do
    for _, e in ipairs(list) do if not e.cast or castOf(e) then out[#out + 1] = e; if e.cast then have[spellName(e.cast[1]) or e.key] = true end end end
  end
  for id in pairs(extra()) do
    local n = type(id) == "number" and spellName(id)
    if n and not have[n] then
      local e = { cast = { id }, key = "x" .. id, on = true, custom = true }
      if castOf(e) then out[#out + 1] = e; have[n] = true end
    end
  end
  listed = out -- (refaite avec le grimoire)
  return out
end
ns._BuffEntries = entries -- (tests)

-- Surveillés par ce personnage : [clé] = secondes avant la fin, false : non
local WARN = { 0, 30, 60, 120, 300 }
local function list()
  local c = ns.ConfortChar()
  c.buffs = c.buffs or {}
  return c.buffs
end
local function warnOf(e)
  local v = list()[e.key]
  if v == nil then return (e.on or e.auto) and 60 or nil end
  return v or nil
end

-- Où et pour quelle spé te prévenir, buff par buff (comme OneForAll). Pour ce personnage :
--   c.buffWhere[clé] = 1 dans le monde + 2 en donjon + 4 en raid + 8 en JcJ (champs de bataille, arènes) ; absent : partout
--   c.buffSpecs[clé] = 1, 2, 4 : les trois arbres de talents de la classe, dans l'ordre du jeu ; absent : toutes les spés
-- Une case au moins reste cochée. Clés : celles de c.buffs (numéro du sort, « main » / « off », famille de consommable).
local PLACES = { { 1, "Dans le monde" }, { 2, "En donjon" }, { 4, "En raid" }, { 8, "En PvP" } }
local PLACE_OF = { party = 2, scenario = 2, raid = 4, pvp = 8, arena = 8 }
local ALL_PLACES, ALL_SPECS = 15, 7
local TREE_BIT = { 1, 2, 4 }
local function has(mask, b) return math.floor(mask / b) % 2 == 1 end
local function filters(kind) local c = ns.ConfortChar(); c[kind] = c[kind] or {}; return c[kind] end
-- Situation du moment : un des quatre lieux, et l'arbre de ta spé (nil si l'addon ne la connaît pas encore)
local function here()
  local ok, inside, kind = pcall(IsInInstance)
  local place = ok and inside and PLACE_OF[kind] or 1
  local key = ns.GetProfileKey and ns:GetProfileKey()
  local tree = key and ns._TreeOfKey and ns._TreeOfKey(key)
  return place, num(tree) and TREE_BIT[tree] or nil
end
-- (les buffs des autres : en donjon et en raid au départ, pas « partout »)
local function allPlaces(key) return isAsk(key) and 6 or ALL_PLACES end
local function fits(key, place, tree)
  local w, s = filters("buffWhere")[key], filters("buffSpecs")[key]
  if w == nil and isAsk(key) then w = 6 end
  if num(w) and not has(w, place) then return false end
  if num(s) and tree and not has(s, tree) then return false end
  return true
end
-- Texte du bouton : « Partout », « En donjon + en raid », « Partout · Sacré »
local function specNames()
  local _, class = UnitClass("player")
  return ns.CLASS_SPECS and ns.CLASS_SPECS[class or ""] or {}, class
end
local function filterText(key)
  local w, s = filters("buffWhere")[key], filters("buffSpecs")[key]
  if w == nil and isAsk(key) then w = 6 end
  local t = {}
  if num(w) then for _, p in ipairs(PLACES) do if has(w, p[1]) then t[#t + 1] = ns.Tr(p[2]) end end end
  local out = #t > 0 and table.concat(t, " + ") or ns.Tr("Partout")
  if num(s) then
    local names, specs = specNames(), {}
    for i = 1, 3 do if has(s, TREE_BIT[i]) and names[i] then specs[#specs + 1] = ns.Tr(names[i]) end end
    if #specs > 0 then out = out .. " · " .. table.concat(specs, ", ") end
  end
  return out
end
-- Coche ou décoche un lieu (« w4 ») ou une spé (« s2 ») ; jamais la dernière ; tout coché : plus rien de noté
local function toggleFilter(key, pick)
  local kind, b = pick:sub(1, 1), tonumber(pick:sub(2))
  if not b then return end
  local t, all = filters(kind == "w" and "buffWhere" or "buffSpecs"), kind == "w" and allPlaces(key) or ALL_SPECS
  local mask = num(t[key]) or all
  local new = has(mask, b) and mask - b or mask + b
  if new == 0 then return end
  t[key] = new ~= all and new or nil
end
ns._BuffFilter = { fits = fits, here = here, toggle = toggleFilter, text = filterText } -- (tests)

---------------------------------------------------------------------------
-- Consommables des sacs (données : ConsommablesData.lua) : plats, élixirs, flacons, huiles, pierres et poisons. Une carte
-- par famille (deux élixirs d'Agilité ne s'ajoutent pas) : le meilleur pour ta spécialisation, ou celui que tu as coché.
---------------------------------------------------------------------------
local FAMILY = { SPFIRE = "SPDMG", SPFROST = "SPDMG", SPHOLY = "SPDMG", SPNAT = "SPDMG", SPSHA = "SPDMG", SPARC = "SPDMG", RAP = "AP" }
local all -- [numéro d'objet] = { id, kind, spell, stats = { { clé, valeur } }, req, mask, fam }
local same = {} -- [famille] = sorts de cette famille
local function consumables()
  if all then return all end
  all = {}
  for id, row in pairs(ns.CONSUMABLES or {}) do
    local kind, spell, stats, req, mask = row:match("^(%l)|(%d+)|([^|]*)|(%d+)|(%d+)$")
    if kind then
      local c = { id = id, kind = kind, spell = tonumber(spell), stats = {}, req = tonumber(req), mask = tonumber(mask) }
      for k, v in stats:gmatch("(%u[%u%d]*)=([%d.]+)") do c.stats[#c.stats + 1] = { k, tonumber(v) } end
      local first = c.stats[1] and c.stats[1][1]
      c.fam = kind == "f" and "food" or kind == "l" and "flask" or kind == "e" and "e:" .. (FAMILY[first] or first or "?") or nil
      if c.fam then same[c.fam] = same[c.fam] or {}; table.insert(same[c.fam], c.spell) end
      all[id] = c
    end
  end
  return all
end
-- Ce qu'apporte un consommable à ta spécialisation (0 : rien). Une huile ou une pierre vaut par les dégâts de l'arme.
local function worth(c)
  local key = ns.GetProfileKey and ns:GetProfileKey()
  local w, p = ns:GetWeights(key), ns.PROFILES[key or ""]
  local s = 0
  for _, x in ipairs(c.stats) do
    if x[1] == "WDMG" then s = s + (p and p.dps == "melee" and x[2] * 5.8 or 0) else s = s + (w[x[1]] or 0) * x[2] end
    if x[1] == "STA" and c.kind == "f" then s = s + 0.01 * x[2] end -- (un plat d'Endurance vaut mieux que rien)
  end
  return s
end
local bagList -- consommables des sacs : { c = …, n = combien }, relus quand les sacs changent
local function inBags()
  if bagList then return bagList end
  local C, by, data = C_Container, {}, consumables()
  bagList = {}
  if not (C and C.GetContainerNumSlots and C.GetContainerItemID) then return bagList end
  local level, _, class = UnitLevel("player") or 1, UnitClass("player")
  for bag = 0, NUM_BAG_SLOTS or 4 do
    for slot = 1, num(C.GetContainerNumSlots(bag)) or 0 do
      local id = C.GetContainerItemID(bag, slot)
      local c = num(id) and data[id]
      if c and c.req <= level and (c.kind ~= "p" or class == "ROGUE") then
        local i = C.GetContainerItemInfo and C.GetContainerItemInfo(bag, slot)
        local n = type(i) == "table" and num(i.stackCount) or 1
        if by[id] then by[id].n = by[id].n + n
        else by[id] = { c = c, n = n }; bagList[#bagList + 1] = by[id] end
      end
    end
  end
  return bagList
end
local function weaponKind(slot)
  local id = GetInventoryItemID and GetInventoryItemID("player", slot)
  if not (id and C_Item and C_Item.GetItemInfoInstant) then return end
  local ok, _, _, _, _, _, class, sub = pcall(C_Item.GetItemInfoInstant, id)
  if ok then return num(class), num(sub) end
end
local function picks()
  local c = ns.ConfortChar()
  c.buffPick = c.buffPick or {}
  return c.buffPick
end
-- Candidats d'une famille (ou d'une main), le choix du joueur d'abord, puis le plus utile
local function candidates(key, slot)
  local out, pick = {}, picks()[key]
  local class, sub
  if slot then class, sub = weaponKind(slot) end
  for _, x in ipairs(inBags()) do
    local c = x.c
    local ok
    if slot then ok = (c.kind == "w" or c.kind == "p") and class == 2 and (c.mask == 0 or math.floor(c.mask / 2 ^ (sub or 0)) % 2 == 1)
    else ok = c.fam == key end
    if ok then out[#out + 1] = { c = c, n = x.n, worth = worth(c) } end
  end
  table.sort(out, function(a, b)
    if (a.c.id == pick) ~= (b.c.id == pick) then return a.c.id == pick end
    if (a.c.kind == "p") ~= (b.c.kind == "p") then return a.c.kind == "p" end
    if a.worth ~= b.worth then return a.worth > b.worth end
    if a.c.req ~= b.c.req then return a.c.req > b.c.req end
    return a.c.id < b.c.id
  end)
  return out
end
local function itemName(id) return C_Item and C_Item.GetItemNameByID and str(C_Item.GetItemNameByID(id)) or ns.CraftItemName(id) end
local function inDungeon()
  local ok, inside, kind = pcall(IsInInstance)
  return ok and inside and (kind == "party" or kind == "raid") or false
end
-- Lignes surveillées : les sorts (entries), puis les consommables présents dans les sacs. everything : pour la fenêtre de choix
local function withItems(everything)
  local out = {}
  local wanted = ns:ConfortOn("buffItems")
  local here = everything or inDungeon() or not ns:ConfortOn("buffInst")
  for _, e in ipairs(entries()) do
    if e.weapon and not e.cast then
      local l = wanted and candidates(e.key, e.weapon) or {}
      local best = l[1]
      out[#out + 1] = setmetatable({ item = best and best.c or false, left = best and best.n or 0, list = l, auto = here and best and (best.worth > 0 or best.c.kind == "p") or false }, { __index = e })
    else out[#out + 1] = e end
  end
  if wanted and here then
    local seen = {}
    for _, x in ipairs(inBags()) do
      local fam = x.c.fam
      if fam and not seen[fam] then
        seen[fam] = true
        local l = candidates(fam)
        out[#out + 1] = { key = fam, item = l[1].c, left = l[1].n, list = l, same = same[fam], auto = l[1].worth > 0 }
      end
    end
  end
  return out
end
ns._BuffItems = function() bagList = nil; return withItems(true) end -- (tests)
-- « +20 Force · +2 % critique »
local function gives(c)
  local t = {}
  for _, x in ipairs(c.stats) do
    if #t < 2 and x[1] ~= "RAP" then
      local v = string.format("%g", x[2])
      t[#t + 1] = x[1] == "CRIT" and ns.FrEn("+" .. v .. " % critique", "+" .. v .. "% crit") or x[1] == "HIT" and ns.FrEn("+" .. v .. " % toucher", "+" .. v .. "% hit")
        or x[1] == "WDMG" and "+" .. v .. " " .. ns.Tr("dégâts de l'arme") or "+" .. v .. " " .. ns.Tr(ns.STAT_LABELS[x[1]] or x[1])
    end
  end
  return table.concat(t, ", ")
end

---------------------------------------------------------------------------
-- Temps restant d'un buff : math.huge (présent, sans fin ou fin illisible), secondes, ou nil (absent). En combat, le
-- jeu peut taire le nom des buffs : on garde alors ce qu'on savait, sans jamais deviner qu'il manque.
---------------------------------------------------------------------------
local last = {} -- [clé] = { exp = heure de fin ou nil, dur = durée }
local gone = {} -- [clé] = true : buff lu absent (jeu lisible), pas relancé depuis
local diagSeen = {} -- (dernière raison notée, par buff)
local function readAuras()
  local map, blind = {}, false
  local get = C_UnitAuras and C_UnitAuras.GetAuraDataByIndex
  if not get then return map, true end
  for i = 1, 60 do
    local ok, a = pcall(get, "player", i, "HELPFUL")
    if not ok then blind = true; break end
    if not a then break end
    -- Nom ou durée tenus secrets par le jeu (combat, champ de bataille) : on ne peut rien lire, donc rien dire qu'il
    -- manque (18/12/2026 : « buff manquant » alors qu'il était là)
    local secret = issecretvalue and (issecretvalue(a.name) or issecretvalue(a.expirationTime) or issecretvalue(a.duration))
    local n = not secret and str(a.name)
    if n then map[n] = { exp = num(a.expirationTime), dur = num(a.duration), by = str(a.sourceUnit) and ns.SafeGUID(a.sourceUnit) or nil } else blind = true end
    -- Numéro du sort encore lisible : le buff est reconnu même nom caché
    local sid = a.spellId
    if not (issecretvalue and issecretvalue(sid)) and num(sid) then map["#" .. sid] = map["#" .. sid] or { exp = n and num(a.expirationTime) or nil } end
  end
  return map, blind
end
-- Noms cachés (combat, champ de bataille) : le jeu dit encore si TU as ce buff, sort par sort (18/12/2026 : « il faut
-- qu'il soit visible si pas actif »). true = présent, false = absent, nil = on ne sait pas. Si le jeu répond « absent »
-- pour un buff qu'on sait encore actif, on ne le croit plus (aucun faux rappel) jusqu'à ce que la liste redevienne lisible.
local lookupLies = false
-- Son « absent » ne vaut que s'il a déjà répondu « présent » pour un de tes buffs depuis que les noms sont cachés : en
-- champ de bataille, il peut répondre « absent » pour tout (19/12/2026 : Aura de précision dite manquante, active depuis
-- 30 minutes). Remis à zéro dès que la liste des buffs redevient lisible.
local lookupWorks = false
local function hasById(ids)
  local f = C_UnitAuras and C_UnitAuras.GetPlayerAuraBySpellID
  if not f or lookupLies then return nil end
  local asked = false
  for _, id in ipairs(ids) do
    local ok, a = pcall(f, id)
    if not ok then return nil end
    asked = true
    if a ~= nil then return true end
  end
  if asked then return false end
end
ns._BuffLookup = { has = hasById, lies = function(v) if v ~= nil then lookupLies = v end return lookupLies end,
  works = function(v) if v ~= nil then lookupWorks = v end return lookupWorks end } -- (tests)
local function tracked()
  local M = C_Minimap
  if not (M and M.GetNumTrackingTypes and M.GetTrackingInfo) then return true end
  for i = 1, num(M.GetNumTrackingTypes()) or 0 do
    local t = M.GetTrackingInfo(i)
    if type(t) == "table" and t.active == true then
      for _, id in ipairs(TRACK) do if t.spellID == id or (str(t.name) and t.name == spellName(id)) then return true end end
      -- Un autre pistage choisi (bêtes, humanoïdes… d'un chasseur ou d'un druide) : le jeu n'en garde qu'un, rien à rappeler
      if t.type == "spell" or num(t.spellID) then return true end
    end
  end
  return false
end
-- Enchantement temporaire d'une arme (le jeu compte en millisecondes) ; main sans arme : rien à rappeler
local function weaponLeft(slot)
  local f = C_Item and C_Item.GetWeaponEnchantInfo
  if not (f and GetInventoryItemID and GetInventoryItemID("player", slot)) then return math.huge end
  local class = weaponKind(slot)
  if class and class ~= 2 then return math.huge end -- (bouclier, objet tenu en main gauche)
  local ok, all = pcall(f, slot == 17 and 1 or 0) -- Enum.WeaponSlot : 0 main principale, 1 main secondaire
  if not ok or type(all) ~= "table" then return math.huge end
  for _, x in ipairs(all) do
    if issecretvalue and (issecretvalue(x.hasEnchant) or issecretvalue(x.enchantType)) then return math.huge end
    if x.hasEnchant and x.enchantType ~= 1 then return num(x.timeLeft) and x.timeLeft > 0 and x.timeLeft / 1000 or math.huge end -- (1 : permanent)
  end
end
ns._WeaponLeft = weaponLeft -- (accueil : poison ou enchantement d'arme)
-- Tous les rangs d'un sort (même nom chez les maîtres de toutes les classes) : le jeu ne retrouve un buff par son
-- numéro que pour le rang posé, et c'est souvent un rang plus haut que le premier (Aura de précision rang 3…)
local rankIndex
local function withRanks(ids)
  if not rankIndex then
    rankIndex = {}
    for class in pairs(ns.TRAINER or {}) do
      for _, t in ipairs(ns.TrainerEntries and ns.TrainerEntries(class) or {}) do
        local n = spellName(t.id)
        if n then rankIndex[n] = rankIndex[n] or {}; table.insert(rankIndex[n], t.id) end
      end
    end
  end
  local out, seen = {}, {}
  for _, id in ipairs(ids) do
    if not seen[id] then seen[id] = true; out[#out + 1] = id end
    for _, r in ipairs(rankIndex[spellName(id) or ""] or {}) do if not seen[r] then seen[r] = true; out[#out + 1] = r end end
  end
  return out
end
ns._BuffRanks = withRanks -- (tests)
local function remaining(e, map, blind)
  if e.track then return tracked() and math.huge or nil end
  if e.weapon then return weaponLeft(e.weapon) end
  if e.bag then
    local f = C_Item and C_Item.GetItemCount
    for _, id in ipairs(e.bag) do local ok, n = pcall(f or function() end, id); if not ok or not ns.isNum(n) or n > 0 then return math.huge end end
    return nil
  end
  local a
  local all = {}
  for _, ids in ipairs({ e.cast or e.ids or {}, e.same or {} }) do
    for _, id in ipairs(ids) do local n = spellName(id); a = a or (n and map[n]) or map["#" .. id]; all[#all + 1] = id end
  end
  if not a and blind then
    local has = hasById(withRanks(all))
    local l = last[e.key]
    -- (le jeu dit « absent » pour un buff vu encore actif juste avant, sans fin ou pas encore fini : on ne le croit plus)
    if has == false and l and (not l.exp or l.exp > now() + 3) then lookupLies = true; has = nil end
    if has == false and not lookupWorks then has = nil end
    if has == true then a = { }; gone[e.key] = nil elseif has == false then last[e.key] = nil; return nil end
    -- (le jeu ne dit rien : un buff vu absent juste avant le combat l'est encore, tant que tu ne l'as pas relancé ;
    -- 19/12/2026 : carte montrée seulement les deux secondes d'après combat, quand le jeu redevient lisible)
    if has == nil and not l and gone[e.key] then return nil end
  end
  if a then
    -- (heure de fin illisible : celle qu'on connaissait sert encore)
    gone[e.key] = nil
    if a.exp then last[e.key] = { exp = a.exp > 0 and a.exp or nil, dur = a.dur and a.dur > 0 and a.dur or nil } end
  elseif not blind then
    last[e.key], gone[e.key] = nil, true
    return nil
  end
  local l = last[e.key]
  if not (l and l.exp) then return math.huge end
  return l.exp > now() and l.exp - now() or nil, l.dur
end

---------------------------------------------------------------------------
-- Cartes
---------------------------------------------------------------------------
local MAX, CW, CH, GAP, ICON = 6, 236, 48, 6, 34
local holder
local cards, secures, snoozed = {}, {}, {}
local busy = {} -- [clé] = jusqu'à quand : on vient de cliquer, le buff arrive (dix secondes pour un repas)
local pins = nil -- en combat : [place] = clé du buff dont le bouton est resté prêt ; sa carte garde cette place
local active, pending, turn, testUntil, ticker = false, false, 0, 0, nil
local check, sync
local auraMoved = false -- tes buffs ont changé depuis la dernière fois que leurs noms étaient lisibles

local function clock(s) return s >= 60 and string.format("%d:%02d", math.floor(s / 60), math.floor(s % 60)) or tostring(math.ceil(s)) end
-- Buffs des autres : qui, dans ton groupe, peut lancer quoi. Un joueur : { unit, first (prénom), full (pour lui écrire),
-- score } ; connecté, de préférence vivant et à portée de vue. Jamais toi.
-- (réponse du jeu, ou rien s'il la cache : en instance, une valeur secrète testée par un addon lève une erreur, et plus
-- aucune carte, même les tiennes, ne se mettait à jour)
local function told(f, ...)
  if not f then return nil end
  local ok, v = pcall(f, ...)
  if not ok or (issecretvalue and issecretvalue(v)) then return nil end
  return v
end
-- Le groupe lu une seule fois : [classe] = joueurs, le mieux placé d'abord ; need : les classes qui intéressent
local function givers(need)
  local n, unit = 0, nil
  if IsInRaid and IsInRaid() then n, unit = 40, "raid" elseif IsInGroup and IsInGroup() then n, unit = 4, "party" end
  local by = {}
  for i = 1, n do
    local u = unit .. i
    local okC, _, cl = pcall(UnitClass, u)
    cl = okC and str(cl)
    if cl and need[cl] and not ns.IsMe(u) and told(UnitIsUnit, u, "player") ~= true and told(UnitIsConnected, u) ~= false then
      local okN, first, last = pcall(UnitName, u)
      if okN and str(first) then
        local score = (told(UnitIsDeadOrGhost, u) and 0 or 2) + (told(UnitIsVisible, u) == false and 0 or 1)
        by[cl] = by[cl] or {}
        table.insert(by[cl], { unit = u, i = i, first = first, full = str(last) and (first .. " " .. last) or first, score = score })
      end
    end
  end
  for _, l in pairs(by) do table.sort(l, function(a, b) if a.score ~= b.score then return a.score > b.score end return a.i < b.i end) end
  return by
end
local function askGiver(class, count) -- (tests)
  local l = givers({ [class] = true })[class] or {}
  if count then return #l end
  return l[1]
end
local askSent = {} -- [clé] = { à qui, quand } : pas deux fois de suite au même joueur
-- Clic sur la carte : un petit message privé au joueur qui peut le lancer. Jamais sans ton clic.
local function askFor(card)
  local e = card and card.e
  local who = e and e.ask and e.who
  if not who then return false end
  if ns.Restricted and ns.Restricted() then ns.Notice("Le jeu bloque les messages pour le moment : réessaie après le combat.") return false end
  local l = askSent[e.key]
  if l and l.to == who.full and now() - l.t < 60 then ns.Notice(ns.FrEn("Déjà demandé à " .. who.first .. " : laisse-lui un instant.", "Already asked " .. who.first .. ": give them a moment."), true) return false end
  local send = (C_ChatInfo and C_ChatInfo.SendChatMessage) or SendChatMessage
  local name = spellName(e.ids[1])
  if not (send and name) then return false end
  local ok = pcall(send, ns.FrEn(name .. " stp ? Merci !", name .. " please? Thanks!"), "WHISPER", nil, who.full)
  if not ok then return false end
  askSent[e.key] = { to = who.full, t = now() }
  busy[e.key] = now() + 45 -- (le temps qu'il le lance : la carte se range, et revient s'il manque toujours)
  ns.Notice(ns.FrEn("Demandé à " .. who.first .. " : " .. name, "Asked " .. who.first .. ": " .. name), true)
  check()
  return true
end
-- Ce qu'il faut demander maintenant : { { e = buff (e.who : à qui), left = 0, ask = true }, … }. missing(e) : true il
-- manque, false il est là, nil on ne sait pas ou on vient de le demander. Le groupe n'est lu que si un buff manque.
-- Bénédictions : un paladin n'en pose qu'une sur toi ; avec deux paladins, deux sont attendues, chacune demandée à un
-- paladin différent. La préférée passe d'abord. Celle qu'on vient de demander occupe déjà son paladin.
local function askDue(place, tree, warnOf, missing, from)
  local out = {}
  if not ns:ConfortOn("buffAsk") or not ((IsInRaid and IsInRaid()) or (IsInGroup and IsInGroup())) then return out end
  local lack, bless, need = {}, {}, {}
  local have, waiting = {}, {}
  for _, e in ipairs(askEntries()) do
    if warnOf(e) and fits(e.key, place, tree) then
      if e.bless then
        bless[#bless + 1] = e
        if (busy[e.key] or 0) > now() then waiting[#waiting + 1] = e; missing(e)
        else
          local m = missing(e)
          if m == false then have[#have + 1] = e elseif m then lack[#lack + 1] = e; need[e.ask] = true end
        end
      elseif missing(e) then out[#out + 1] = { e = e, left = 0, ask = true }; need[e.ask] = true end
    end
  end
  if next(need) == nil then return out end
  local by = givers(need)
  for i = #out, 1, -1 do
    local e = out[i].e
    e.who = by[e.ask] and by[e.ask][1]
    if not e.who then table.remove(out, i) end
  end
  if #lack > 0 then
    local first = ns.ConfortChar().buffAskFirst
    table.sort(lack, function(a, b) if (a.key == first) ~= (b.key == first) then return a.key == first end return a.ids[1] < b.ids[1] end)
    -- (libres : ni celui à qui on vient d'écrire, ni celui qui a déjà posé la sienne quand le jeu dit qui)
    -- (used : bénédictions qui occupent un paladin joignable ; celle d'un paladin parti ou déconnecté n'en occupe aucun)
    local taken, free, all, used = {}, {}, by.PALADIN or {}, 0
    for _, e in ipairs(waiting) do
      local l, here = askSent[e.key], false
      for _, w in ipairs(all) do if l and w.full == l.to then taken[w.full], here = true, true end end
      if here or not l then used = used + 1 end
    end
    for _, e in ipairs(have) do
      local g, here, unsure = from(e), false, false
      for _, w in ipairs(all) do
        local wg = ns.SafeGUID(w.unit)
        if g and wg == g then taken[w.full], here = true, true elseif not wg then unsure = true end
      end
      if here or not g or unsure then used = used + 1 end
    end
    for _, w in ipairs(all) do if not taken[w.full] then free[#free + 1] = w end end
    local left = #all - used
    for i = 1, math.min(left, #lack, #free) do
      lack[i].who = free[i]
      out[#out + 1] = { e = lack[i], left = 0, ask = true }
    end
  end
  return out
end
ns._BuffAsk = { giver = askGiver, send = askFor, sent = askSent } -- (tests)
local function paint(c)
  if c.e and c.e.ask then
    local who = c.e.who and c.e.who.first or "?"
    ns.SetShownText(c.sub, ns.FrEn("Clic : demander à " .. who, "Click: ask " .. who)); c.time:SetText("?"); c.bar:Hide()
    return
  end
  local left = c.exp and c.exp - now() or 0
  if left > 0 then
    c.sub:SetText("Temps restant : " .. clock(left)); c.time:SetText(clock(left))
    c.bar:SetWidth(math.max(1, (CW - 20) * math.min(1, left / (c.dur or 60)))); c.bar:Show()
  else
    c.sub:SetText(c.e and c.e.track and "Pistage éteint" or c.e and c.e.item and ns.FrEn("Il t'en reste " .. c.e.left, c.e.left .. " left") or "Buff manquant"); c.time:SetText("!"); c.bar:Hide()
  end
end
local function savePlace()
  holder:StopMovingOrSizing()
  local p, _, rp, x, y = holder:GetPoint()
  if str(p) and num(x) and num(y) then ns.db.buffCards = { p = p, rp = str(rp) or p, x = x, y = y } end
  sync()
end
-- Clic droit : on n'en parle plus jusqu'à ce que le buff revienne
local function ignore(c) if c.e then snoozed[c.e.key] = true; check() end end
local function wire(f, card)
  f:RegisterForDrag("LeftButton")
  f:SetScript("OnDragStart", function() if calm() then holder:StartMoving() end end) -- (en combat, le bouton ne peut pas suivre)
  f:SetScript("OnDragStop", savePlace)
  f:SetScript("OnEnter", function(self)
    if not card:IsShown() then return end -- (en combat, buff revenu : le bouton est encore là, sans carte)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    local item = card.e and card.e.item
    if item then pcall(GameTooltip.SetHyperlink, GameTooltip, "item:" .. item.id) else ns.TrAdd(GameTooltip, card.label or "", 1, 0.82, 0) end
    local ask = card.e and card.e.ask and card.e.who
    if ask then
      GameTooltip:AddLine(ns.FrEn("Un clic envoie un message privé à " .. ask.full .. ".", "A click sends " .. ask.full .. " a private message."), 1, 1, 1, true)
      ns.TrAdd(GameTooltip, "Clic droit : ignorer · Glisser : déplacer", 0.75, 0.75, 0.75, true)
      GameTooltip:Show()
      return
    end
    ns.TrAdd(GameTooltip, f == card and "Clic droit : ignorer · Glisser : déplacer" or item and "Clic : l'utiliser · Clic droit : ignorer · Glisser : déplacer" or "Clic : lancer · Clic droit : ignorer · Glisser : déplacer", 0.75, 0.75, 0.75, true)
    GameTooltip:Show()
  end)
  f:SetScript("OnLeave", function() GameTooltip:Hide() end)
end
local function newCard(i)
  local T = ns.Theme
  if not holder then
    holder = CreateFrame("Frame", "FORGEVERBuffCards", UIParent)
    holder:SetSize(CW, CH); holder:SetFrameStrata("MEDIUM"); holder:SetClampedToScreen(true); holder:SetMovable(true)
    local p = ns.db.buffCards
    if p then holder:SetPoint(p.p, UIParent, p.rp, p.x, p.y) else holder:SetPoint("TOP", UIParent, "TOP", 0, -170) end
  end
  -- Le cadre des infobulles du jeu, comme la fenêtre du vol (demandé le 13/12/2026), avec le nom du buff (20/12/2026 :
  -- « avec le texte et dans un style de cadre comme ceux des trajets aériens ») ; la lueur reste autour de l'icône
  local c = CreateFrame("Button", nil, holder)
  c.e, c.exp, c.dur, c.label = false, false, false, false
  local x = CreateFrame("Frame", nil, c, "TooltipBackdropTemplate")
  x:SetAllPoints(); x:EnableMouse(false)
  c.glow = x:CreateTexture(nil, "ARTWORK", nil, -2); c.glow:SetTexture(T.WHITE); c.glow:SetBlendMode("ADD")
  c.pulse = c.glow:CreateAnimationGroup(); c.pulse:SetLooping("BOUNCE")
  local a = c.pulse:CreateAnimation("Alpha"); a:SetFromAlpha(0); a:SetToAlpha(1); a:SetDuration(0.9); a:SetSmoothing("IN_OUT")
  c.icon = x:CreateTexture(nil, "ARTWORK"); c.icon:SetSize(ICON, ICON); c.icon:SetPoint("LEFT", 7, 0); c.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  c.glow:SetPoint("TOPLEFT", c.icon, -4, 4); c.glow:SetPoint("BOTTOMRIGHT", c.icon, 4, -4)
  c.frame = x:CreateTexture(nil, "OVERLAY"); c.frame:SetPoint("TOPLEFT", c.icon, -2, 2); c.frame:SetPoint("BOTTOMRIGHT", c.icon, 3, -3)
  c.frame:SetAtlas("UI-HUD-ActionBar-IconFrame")
  local function fs(kind, size)
    if ns.GameText then return ns.GameText(x, kind, size) end
    local t = ns.TrFS(x:CreateFontString(nil, "OVERLAY", "GameFontHighlight")); T.font(t, kind, size); t:SetWordWrap(false); return t
  end
  c.name = fs("bold", 14); c.name:SetPoint("TOPLEFT", c.icon, "TOPRIGHT", 9, -1); c.name:SetPoint("RIGHT", -10, 0); c.name:SetJustifyH("LEFT")
  c.sub = fs("medium", 12); c.sub:SetPoint("TOPLEFT", c.name, "BOTTOMLEFT", 0, -3); c.sub:SetJustifyH("LEFT")
  c.time = x:CreateFontString(nil, "OVERLAY", "NumberFontNormal"); c.time:SetPoint("CENTER", c.icon, "CENTER", 0, 0)
  c.bar = x:CreateTexture(nil, "OVERLAY"); c.bar:SetTexture(T.WHITE); c.bar:SetHeight(2); c.bar:SetPoint("BOTTOMLEFT", 10, 5)
  c:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  -- (clic gauche : seulement pour un buff à demander ; les sorts et les objets passent par le bouton sécurisé posé dessus)
  c:SetScript("OnClick", function(self, btn) if btn == "LeftButton" then if self.e and self.e.ask then askFor(self) end else ignore(self) end end)
  -- « Zz » : au-dessus du bouton sécurisé posé sur la carte (strate plus haute), jamais protégé lui-même
  c.zz = CreateFrame("Button", nil, c); c.zz:SetSize(18, 14); c.zz:SetPoint("TOPRIGHT", -3, -3); c.zz:SetFrameStrata("DIALOG")
  c.zz.t = c.zz:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall"); c.zz.t:SetPoint("CENTER"); c.zz.t:SetText("Zz")
  c.zz:SetScript("OnClick", function() ignore(c) end)
  c.zz:SetScript("OnEnter", function(self) GameTooltip:SetOwner(self, "ANCHOR_TOP"); ns.TrAdd(GameTooltip, "Reporter jusqu'à ce que tu le relances", 1, 1, 1); GameTooltip:Show() end)
  c.zz:SetScript("OnLeave", function() GameTooltip:Hide() end)
  wire(c, c)
  cards[i] = c
  return c
end
local function place(c, i)
  local T, only = ns.Theme, ns:Confort("buffIconOnly")
  local s, a = T.skin(), T.accent()
  c:SetSize(only and ICON + 12 or CW, only and ICON + 12 or CH)
  c:ClearAllPoints()
  if i == 1 then c:SetPoint("TOPLEFT") elseif only then c:SetPoint("LEFT", cards[i - 1], "RIGHT", GAP, 0) else c:SetPoint("TOPLEFT", cards[i - 1], "BOTTOMLEFT", 0, -GAP) end
  c.icon:ClearAllPoints(); if only then c.icon:SetPoint("CENTER") else c.icon:SetPoint("LEFT", 8, 0) end
  c.name:SetShown(not only); c.sub:SetShown(not only); c.time:SetShown(only and true or false); c.bar:SetAlpha(only and 0 or 1)
  c.name:SetTextColor(a[1], a[2], a[3]); c.sub:SetTextColor(s.text[1], s.text[2], s.text[3]); c.bar:SetVertexColor(a[1], a[2], a[3])
  c.glow:SetVertexColor(a[1], a[2], a[3], 0.28)
  c.zz:SetShown(ns:ConfortOn("buffSnooze") and true or false)
  if ns:Confort("buffFlash") then c.glow:Show(); c.pulse:Play() else c.pulse:Stop(); c.glow:Hide() end
end

-- Boutons sécurisés : posés sur l'écran à la place des cartes, jamais accrochés à elles (une carte liée à un bouton
-- sécurisé deviendrait protégée et ne pourrait plus se cacher en combat). Créés, réglés, montrés et cachés hors combat ;
-- à l'instant où le combat commence, le jeu le permet encore une dernière fois.
function sync()
  if not calm() then return end
  for i = 1, MAX do
    local c, b = cards[i], secures[i]
    local _, name
    if c and c:IsShown() and c.e and c.e.cast then _, name = castOf(c.e) end
    local item = c and c:IsShown() and c.e and c.e.item
    if item then name = "item:" .. item.id end
    local x, y = c and c:GetLeft(), c and c:GetTop()
    if active and name and num(x) and num(y) then
      if not b then
        b = CreateFrame("Button", "FORGEVERBuffCast" .. i, UIParent, "SecureActionButtonTemplate")
        b:SetFrameStrata("HIGH"); b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        b:SetAttribute("useOnKeyDown", false) -- (au relâchement : glisser la carte ne lance rien)
        b:SetAttribute("unit", "player")
        b:SetScript("PostClick", function(_, btn)
          if btn == "RightButton" then return ignore(c) end
          if c.e and c.e.item then busy[c.e.key] = now() + (c.e.item.kind == "f" and 14 or 5); check() end
        end)
        wire(b, c)
        secures[i] = b
      end
      b:SetScale(holder:GetScale()); b:SetSize(c:GetWidth(), c:GetHeight())
      b:ClearAllPoints(); b:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x, y)
      -- Un sort par son nom : le jeu prend le rang le plus haut. Un objet du sac ; une huile va droit sur l'arme de la carte.
      b:SetAttribute("type1", item and "item" or "spell")
      b:SetAttribute("spell", not item and name or nil); b:SetAttribute("item", item and name or nil)
      b:SetAttribute("target-slot", item and c.e.weapon or nil)
      b:Show()
    elseif b then b:Hide() end
  end
end

local function capital()
  local id = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
  for _ = 1, 4 do
    if not num(id) then return false end
    if id >= 1453 and id <= 1458 then return true end -- Hurlevent, Orgrimmar, Forgefer, les Pitons, Darnassus, Fossoyeuse
    local m = C_Map.GetMapInfo and C_Map.GetMapInfo(id)
    id = m and m.parentMapID
  end
  return false
end
-- Seulement en instance (donjon, raid, JcJ), ou en combat dans le monde : jamais au calme dehors (demandé le 13/12/2026).
-- fighting : du début à la fin d'un combat (au tout premier instant, le jeu ne le dit pas encore) ; dehors, elles restent
-- encore six secondes après (monstres qui s'enchaînent, et le temps de cliquer)
local AFTER = 6
local fighting, ended, bagsLater = false, -math.huge, false
local function inside() local ok, i = pcall(IsInInstance); return ok and i == true end
local function quiet()
  if not (inside() or fighting or not calm() or now() - ended < AFTER) then return true end
  if UnitIsDeadOrGhost and UnitIsDeadOrGhost("player") then return true end
  if UnitOnTaxi and UnitOnTaxi("player") then return true end
  return ns:Confort("buffSleepCities") and capital()
end

-- Un seul regard à la fois, et le prochain juste au moment utile : quand un buff entre dans son délai d'alerte
local function later(s)
  turn = turn + 1
  local mine = turn
  C_Timer.After(math.max(0.2, s), function() if mine == turn then check() end end)
end
function check()
  pending = false
  local due, nextIn = {}, nil
  if active and not quiet() then
    local map, blind = readAuras()
    if not blind then lookupWorks, lookupLies, auraMoved = false, false, false
    elseif not lookupWorks then
      for _, e in ipairs(entries()) do
        if e.cast and not e.track then
          local ids = {}
          for _, l in ipairs({ e.cast, e.same or {} }) do for _, id in ipairs(l) do ids[#ids + 1] = id end end
          if hasById(withRanks(ids)) == true then lookupWorks = true break end
        end
      end
    end
    local place, tree = here()
    for _, e in ipairs(withItems()) do
      local warn = warnOf(e)
      if warn and not fits(e.key, place, tree) then warn = nil end -- (pas ici, ou pas pour cette spé : choix du joueur)
      local wait = busy[e.key] and busy[e.key] - now() or 0
      if warn and wait > 0 then nextIn = math.min(nextIn or math.huge, wait)
      elseif warn then
        local left, dur = remaining(e, map, blind)
        if dur then warn = math.min(warn, dur / 2) end -- (buff court : jamais d'alerte dès qu'il est posé)
        if left and left > warn then
          snoozed[e.key] = nil
          if left < math.huge then nextIn = math.min(nextIn or math.huge, left - warn) end
        elseif not snoozed[e.key] then
          due[#due + 1] = { e = e, left = left or 0, dur = dur }
          -- (noms cachés : pourquoi la carte est montrée, gardé dans la sauvegarde pour comprendre un faux rappel)
          if not blind then diagSeen[e.key] = nil elseif not left and not e.weapon and not e.track then
            local g = ns.db and type(ns.db) == "table" and ns.db
            if g then
              g.buffDiag = type(g.buffDiag) == "table" and g.buffDiag or {}
              local l = last[e.key]
              local sig = string.format("%s lookup=%s lies=%s gone=%s last=%s", tostring(e.key), tostring(lookupWorks), tostring(lookupLies),
                tostring(gone[e.key] and true or false), l and (l.exp and "fini" or "sans fin") or "rien")
              if diagSeen[e.key] ~= sig then
                diagSeen[e.key] = sig
                table.insert(g.buffDiag, (date and date("%d/%m %H:%M:%S ") or "") .. sig)
                while #g.buffDiag > 12 do table.remove(g.buffDiag, 1) end
              end
            end
          end
        end
      end
    end
    -- Buffs des autres joueurs : seulement en groupe, et seulement ceux qui manquent
    do
      local function missing(e)
        local wait = busy[e.key] and busy[e.key] - now() or 0
        if wait > 0 then nextIn = math.min(nextIn or math.huge, wait) return nil end
        local left = remaining(e, map, blind)
        if left then snoozed[e.key] = nil return false end
        if blind and not gone[e.key] then return nil end -- (noms cachés et jamais vu absent : on ne sait pas, donc rien)
        -- (noms cachés, le jeu ne répond pas sort par sort, et tes buffs ont changé depuis : on l'a peut-être posé)
        if blind and not lookupWorks and auraMoved then return nil end
        return not snoozed[e.key]
      end
      local function from(e)
        for _, id in ipairs(e.ids) do local n = spellName(id); local a = n and map[n]; if a and a.by then return a.by end end
      end
      -- (une erreur ici ne doit jamais figer les rappels de tes propres buffs)
      local ok, l = pcall(askDue, place, tree, warnOf, missing, from)
      if ok then for _, d in ipairs(l) do due[#due + 1] = d end elseif ns.LogError then pcall(ns.LogError, ns, l) end
    end
    -- (les tiens d'abord, ceux à demander ensuite)
    table.sort(due, function(a, b) if (a.ask or false) ~= (b.ask or false) then return not a.ask end return a.left < b.left end)
    -- (dehors, juste après un combat : un dernier regard à la fin de ces six secondes, pour ranger)
    if not inside() and not fighting and calm() then nextIn = math.min(nextIn or math.huge, math.max(0, AFTER - (now() - ended))) end
    -- En combat, une carte dont le bouton est prêt reste à sa place ; les autres prennent les places libres
    if pins then
      local out, rest = {}, {}
      for _, d in ipairs(due) do
        local at
        for i, k in pairs(pins) do if k == d.e.key then at = i end end
        if at then out[at] = d else rest[#rest + 1] = d end
      end
      local i = 0
      for _, d in ipairs(rest) do repeat i = i + 1 until not pins[i]; out[i] = d end
      due = out
    end
  elseif active and calm() then
    -- Dehors, hors combat : rien à montrer, mais les buffs lus maintenant servent dès le combat, où le jeu cache leurs
    -- noms (19/12/2026 : Aura de précision dite manquante en combat alors qu'active ; rien n'avait été lu avant)
    local map, blind = readAuras()
    if not blind then lookupWorks, lookupLies = false, false; for _, e in ipairs(entries()) do if e.cast then remaining(e, map, false) end end end
  end
  if not ns:ConfortOn("buffReminder") then due = {} end
  if next(due) == nil and now() < testUntil then due[1] = { left = 45, dur = 60, test = true } end
  local timed = false
  for i = 1, MAX do
    local d, c = due[i], cards[i]
    if d then
      c = c or newCard(i)
      local id, name
      if d.test then name = "Exemple de buff" elseif d.e.ask then id, name = d.e.ids[1], spellName(d.e.ids[1]) elseif d.e.cast then id, name = castOf(d.e) elseif d.e.item then name = itemName(d.e.item.id) else name = d.e.label end
      c.e, c.exp, c.dur, c.label = d.e or false, d.left > 0 and now() + d.left or false, d.dur or false, name
      c.icon:SetTexture(d.e and d.e.item and C_Item.GetItemIconByID(d.e.item.id) or id and ns:SpellIcon(id) or "Interface\\Icons\\" .. (d.e and d.e.icon or "Spell_Holy_WordFortitude"))
      c.name:SetText(name or "")
      if not c:IsShown() then place(c, i) end
      paint(c); c:Show()
      timed = timed or d.left > 0
    elseif c then c:Hide() end
  end
  if holder then holder:SetShown(next(due) ~= nil) end
  if timed and not ticker then
    ticker = C_Timer.NewTicker(1, function()
      for _, c in ipairs(cards) do if c:IsShown() and c.exp then paint(c) end end
    end)
  elseif not timed and ticker then ticker:Cancel(); ticker = nil end
  sync()
  if nextIn then later(nextIn + 0.1) end
end
local function soon()
  if pending then return end
  pending = true
  C_Timer.After(calm() and 0.3 or 1, check) -- (les buffs changent sans cesse en combat : un regard par seconde suffit)
end
ns._CheckBuffs = check
ns._BuffCards = function() return cards, secures, holder end -- (tests)

-- Grimoire changé : relu à la prochaine demande, même quand le rappel est éteint (ConfortRendre.lua s'en sert aussi)
local learned = CreateFrame("Frame")
learned:RegisterEvent("SPELLS_CHANGED")
learned:SetScript("OnEvent", function() book, listed = nil, nil end)
-- La mort enlève tes buffs : ce qu'on savait d'eux ne vaut plus. Sans ça, noms cachés (champ de bataille), le jeu les disait
-- absents à raison, on croyait qu'il se trompait, et plus aucune carte ne venait.
local function died()
  for k in pairs(last) do last[k] = nil end
  for _, e in ipairs(entries()) do if e.cast and not e.track and not e.weapon then gone[e.key] = true end end
end
-- Sort lancé sur un allié (son nom est donné au départ du lancer) : ton propre buff n'a pas changé
local sentTo, sentN = {}, 0 -- [identifiant du lancer] = nom visé
local function first(n) return str(n) and n:match("^([^%- ]+)") or nil end -- (sans le royaume ni le nom de famille)
local function onAlly(guid)
  local to = str(guid) and first(sentTo[guid])
  if not to or to == first(UnitName("player")) then return false end
  for _, u in ipairs({ "target", "mouseover", "focus" }) do
    if first(UnitName(u)) == to and UnitIsFriend and UnitIsFriend("player", u) == true then return true end
  end
  local n, unit = 4, "party"
  if IsInRaid and IsInRaid() then n, unit = 40, "raid" end
  for i = 1, n do if first(UnitName(unit .. i)) == to then return true end end
  return false
end
-- Événements à part (pas ConfortEvent) : ceux des buffs ne sont demandés que pour le joueur
local ev = CreateFrame("Frame")
ev:SetScript("OnEvent", function(_, event, unit, guid, spell)
  if not active then return end
  if event == "UNIT_SPELLCAST_SENT" then -- (ici : unité, nom visé, identifiant du lancer)
    if sentN >= 20 then sentTo, sentN = {}, 0 end
    if str(guid) and str(spell) then sentTo[spell] = guid; sentN = sentN + 1 end
    return
  end
  if event == "PLAYER_REGEN_DISABLED" then
    fighting = true
    if holder then holder:StopMovingOrSizing() end
    -- (dernier instant où un bouton peut être préparé : les buffs qui manquent maintenant se relancent d'un clic en combat ;
    -- la nourriture, elle, ne se mange pas en combat)
    pins = nil; check(); pins = {}
    for i, b in pairs(secures) do
      local c = cards[i]
      if b:IsShown() and c and c:IsShown() and c.e and not (c.e.item and c.e.item.kind == "f") then pins[i] = c.e.key elseif calm() then b:Hide() end
    end
  elseif event == "PLAYER_REGEN_ENABLED" then
    fighting, ended, pins = false, now(), nil
    if bagsLater then bagsLater, bagList = false, nil end
    if not inside() then C_Timer.After(AFTER + 0.1, function() if active then check() end end) end -- (dehors : rangées après)
  elseif event == "SPELLS_CHANGED" then book = nil
  elseif event == "UNIT_AURA" then auraMoved = true
  elseif event == "PLAYER_DEAD" then died()
  elseif event == "PLAYER_ENTERING_WORLD" then lookupLies = false
  elseif event == "BAG_UPDATE_DELAYED" then
    if not calm() then bagsLater = true return end -- (en combat, rien à utiliser : les cartes gardent les sacs d'avant, relus à la fin)
    bagList = nil
  elseif event == "UNIT_SPELLCAST_SUCCEEDED" then
    -- Relancé (peut-être pendant que les buffs sont illisibles : combat, champ de bataille même au calme) : la durée
    -- connue repart de zéro
    local name = num(spell) and not onAlly(guid) and spellName(spell)
    for _, e in ipairs(name and entries() or {}) do
      local l = last[e.key]
      if e.cast and select(2, castOf(e)) == name then
        gone[e.key] = nil
        if l and l.dur then l.exp = now() + l.dur end
      end
    end
  end
  soon()
end)
ns.ConfortWhen({ "buffReminder", "buffAsk", "buffSleepCities", "buffFlash", "buffIconOnly", "buffScale", "buffItems", "buffInst", "buffSnooze" }, function(on)
  active = on
  if ev.UnregisterAllEvents then ev:UnregisterAllEvents() end
  if on then
    for _, e in ipairs({ "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "PLAYER_DEAD", "PLAYER_ALIVE", "PLAYER_UNGHOST", "PLAYER_ENTERING_WORLD",
      "ZONE_CHANGED_NEW_AREA", "SPELLS_CHANGED", "MINIMAP_UPDATE_TRACKING", "WEAPON_ENCHANT_CHANGED", "BAG_UPDATE_DELAYED",
      "ACTIVE_TALENT_GROUP_CHANGED", "CHARACTER_POINTS_CHANGED", "GROUP_ROSTER_UPDATE" }) do pcall(ev.RegisterEvent, ev, e) end -- (spé changée : rappels pour celle-ci)
    for _, e in ipairs({ "UNIT_AURA", "UNIT_SPELLCAST_SENT", "UNIT_SPELLCAST_SUCCEEDED", "UNIT_INVENTORY_CHANGED" }) do pcall(ev.RegisterUnitEvent, ev, e, "player") end
  end
  for _, c in ipairs(cards) do c:Hide() end -- (reposées avec les nouveaux réglages)
  local shown = ns:ConfortOn("buffReminder") -- (sinon, seule la lueur des barres est demandée : ConfortLueur.lua)
  if shown and not holder then newCard(1):Hide() end
  if holder then holder:SetScale((tonumber(ns:Confort("buffScale")) or 100) / 100) end
  if on then C_Timer.After(1, check) end
  if not shown and holder then check() end
  -- (coupé en plein combat : les boutons ne peuvent être cachés qu'à la fin, et plus rien d'autre ne l'écoute)
  if not on then ns.ConfortCalm("buffCartes", function() if not active then fighting, pins = false, nil; sync() end end) end
end)
function ns:TestBuffCards()
  if not self:ConfortOn("buffReminder") then ns.Notice("Active d'abord le rappel de tes buffs.") return end
  testUntil = now() + 10
  check()
  C_Timer.After(10.1, check)
end

-- Choix des buffs : une ligne par buff connu, le bouton règle le moment de l'alerte
local choice, drawChoice
local function delayText(s) return s == 0 and "À la fin" or s < 60 and s .. " s avant" or string.format("%d min avant", s / 60) end
-- Une ligne par sort ; une par consommable des sacs (cocher l'autre plat le remplace)
local function choiceRows()
  local out = {}
  for _, e in ipairs(withItems(true)) do
    if e.list and #e.list > 0 then
      for i, x in ipairs(e.list) do out[#out + 1] = { e = e, x = x, first = i == 1 } end
    else out[#out + 1] = { e = e, first = true } end
  end
  if ns:ConfortOn("buffAsk") then for _, e in ipairs(askEntries()) do out[#out + 1] = { e = e, first = true } end end
  return out
end
function drawChoice()
  choice:List(choiceRows(), function(r, row)
    local e, x = row.e, row.x
    local warn = row.first and warnOf(e) or nil
    if e.ask then
      -- Un buff à demander : coché ou non, où et pour quelle spé ; une bénédiction peut être la préférée
      local sid = e.ids[1]
      local first = ns.ConfortChar().buffAskFirst == e.key
      local class = type(LOCALIZED_CLASS_NAMES_MALE) == "table" and LOCALIZED_CLASS_NAMES_MALE[e.ask] or e.ask
      r:Fill(row, { check = warn ~= nil, icon = ns:SpellIcon(sid), name = spellName(sid) or "?", link = "spell:" .. sid,
        info = ns.FrEn("À demander : ", "To ask for: ") .. tostring(class),
        tip = "Une carte en donjon et en raid quand il manque et qu'un joueur du groupe peut le lancer. Un clic lui écrit.",
        button = warn and e.bless and (first and ns.FrEn("Préférée", "Favourite") or ns.FrEn("En second", "Second")) or nil,
        button2 = warn and filterText(e.key) or nil, tip2 = "Où et pour quelle spé te prévenir",
        act2 = function(_, anchor) ns:ChooseBuffFilter(e.key, anchor) end,
        act = function() ns.ConfortChar().buffAskFirst = not first and e.key or nil; drawChoice(); soon() end,
        click = function()
          list()[e.key] = not warn and 60 or false
          snoozed[e.key], busy[e.key] = nil, nil
          drawChoice(); soon()
        end })
      return
    end
    local id, name = castOf(e)
    if x then name = (e.weapon and ns.Tr(e.weapon == 17 and "Arme secondaire" or "Arme principale") .. ns.FrEn(" : ", ": ") or "") .. itemName(x.c.id) end
    r:Fill(row, { check = warn ~= nil, icon = x and C_Item.GetItemIconByID(x.c.id) or id and ns:SpellIcon(id) or "Interface\\Icons\\" .. (e.icon or "INV_Misc_QuestionMark"), name = name or e.label,
      link = x and "item:" .. x.c.id or id and "spell:" .. id or nil, tip = not (e.cast or x) and "Rien dans tes sacs pour cette arme : la carte te prévient seulement." or nil,
      info = x and not warn and gives(x.c) or nil, button = warn and delayText(warn) or nil,
      button2 = warn and filterText(e.key) or nil, tip2 = "Où et pour quelle spé te prévenir",
      act2 = function(_, anchor) ns:ChooseBuffFilter(e.key, anchor) end,
      act = function()
        local at = 1
        for i, w in ipairs(WARN) do if w == warn then at = i end end
        list()[e.key] = WARN[at % #WARN + 1]
        drawChoice(); soon()
      end,
      click = function()
        if x then picks()[e.key] = x.c.id end
        list()[e.key] = not warn and 60 or false
        snoozed[e.key], busy[e.key] = nil, nil
        drawChoice(); soon()
      end,
      drop = e.custom and function()
        extra()[e.cast[1]] = nil; list()[e.key] = nil; listed = nil
        drawChoice(); soon()
      end or nil, dropTip = e.custom and "Retirer ce sort de la liste" or nil })
  end, "Ton personnage ne connaît encore aucun buff à surveiller.")
end
-- Liste des lieux et des spés d'un buff : un clic coche ou décoche, la liste reste ouverte
function ns:ChooseBuffFilter(key, anchor)
  local w, s = num(filters("buffWhere")[key]) or allPlaces(key), num(filters("buffSpecs")[key]) or ALL_SPECS
  local entries = { { header = ns.Tr("Où te prévenir") } }
  for _, p in ipairs(PLACES) do entries[#entries + 1] = { "w" .. p[1], ns.Tr(p[2]), on = has(w, p[1]) } end
  local names, class = specNames()
  if #names > 0 then
    entries[#entries + 1] = { column = true }
    entries[#entries + 1] = { header = ns.Tr("Pour quelle spé") }
    for i = 1, 3 do
      local icon = ns.SpecIcon and ns.SpecIcon({ ms = names[i] }, class)
      entries[#entries + 1] = { "s" .. TREE_BIT[i], (icon and ("|T" .. icon .. ":14:14|t ") or "") .. ns.Tr(names[i]), on = has(s, TREE_BIT[i]) }
    end
  end
  ns._OpenChoiceMenu(anchor, entries, function(pick)
    toggleFilter(key, pick)
    if choice and choice:IsShown() then drawChoice() end
    soon()
    ns:ChooseBuffFilter(key, anchor)
  end)
end
function ns:ShowBuffChoice()
  if choice and choice:IsShown() then choice:Hide() return end
  if not choice then
    choice = ns.ToolWindow("FORGEVERBuffChoice", "Buffs à surveiller", 560, 74, 10, function() drawChoice() end)
    choice.hint:SetText("Pour ce personnage. Coche un buff, puis choisis à droite où et quand te prévenir. Un autre sort : glisse-le de ton grimoire sur ce titre.")
    -- Un sort du grimoire déposé sur la fenêtre : ajouté à la liste
    local function take()
      if not GetCursorInfo then return end
      local kind, a, b, c = GetCursorInfo()
      if kind ~= "spell" then return end
      local id = num(c) -- (spell, place dans le grimoire, grimoire, numéro du sort)
      ClearCursor()
      if not (id and spellName(id)) then return end
      extra()[id] = true; listed = nil
      ns.Notice(spellName(id) .. " : ajouté à tes buffs surveillés.")
      drawChoice(); soon()
    end
    choice:SetScript("OnReceiveDrag", take)
    choice:SetScript("OnMouseUp", take)
  end
  book, bagList = nil, nil
  choice:Show(); drawChoice()
end

---------------------------------------------------------------------------
-- Rangs dépassés dans les barres : comparés au grimoire après une visite chez le maître, jamais en combat
---------------------------------------------------------------------------
-- Sort d'une case : GetActionInfo ne donne que le premier rang, l'infobulle de la case dit lequel est vraiment posé
local function slotSpell(slot)
  if not GetActionInfo then return end
  local kind, id = GetActionInfo(slot)
  if kind ~= "spell" then return end
  if C_TooltipInfo and C_TooltipInfo.GetAction then
    local ok, t = pcall(C_TooltipInfo.GetAction, slot)
    local spell = Enum and Enum.TooltipDataType and Enum.TooltipDataType.Spell or 1
    if ok and type(t) == "table" and t.type == spell and num(t.id) then return t.id end
  end
  return num(id)
end
local function keep()
  local c = ns.ConfortChar()
  c.keepRank = c.keepRank or {}
  return c.keepRank
end
-- Clics sur les cadres (options du jeu, « Lancer d'un clic ») : les sorts liés à un bouton de la souris
local function clickBinds()
  local CB = C_ClickBindings
  if not (CB and CB.GetProfileInfo) then return {} end
  local ok, list = pcall(CB.GetProfileInfo)
  return ok and type(list) == "table" and list or {}
end
local function bindIsSpell(b)
  local spell = Enum and Enum.ClickBindingType and Enum.ClickBindingType.Spell or 1
  return type(b) == "table" and b.type == spell and num(b.actionID) ~= nil
end
-- Où est une case : barres comme le jeu les nomme (barre 1 à 8, de posture, de la manette)
local function slotPlace(slot)
  if slot > 180 then return string.format(ns.FrEn("manette, case %d", "gamepad, slot %d"), slot) end
  if slot >= 145 then return string.format(ns.FrEn("barre %d", "bar %d"), 6 + math.floor((slot - 145) / 12)) end
  if slot >= 73 then return string.format(ns.FrEn("barre de posture %d", "stance bar %d"), 1 + math.floor((slot - 73) / 12)) end
  if slot >= 13 and slot <= 24 then return ns.FrEn("barre 1, page 2", "bar 1, page 2") end
  local bar = ({ [3] = 4, [4] = 5, [5] = 3, [6] = 2 })[math.ceil(slot / 12)] or 1
  return string.format(ns.FrEn("barre %d", "bar %d"), bar)
end
local function placesOf(x)
  local seen, out = {}, {}
  for _, slot in ipairs(x.slots) do
    local p = slotPlace(slot)
    if not seen[p] then seen[p] = true; out[#out + 1] = p end
  end
  if x.binds and #x.binds > 0 then out[#out + 1] = ns.FrEn("clic sur les cadres", "click casting") end
  return table.concat(out, ", ")
end
ns._LowRankPlace = slotPlace -- (tests)
local function lowRanks()
  local out, by, known = {}, {}, spellbook()
  local function add(id, where, what)
    local name = id and spellName(id)
    local best = name and known[name]
    local rank = best and rankOf(id)
    if rank and best.rank and best.rank > rank and not keep()[id] then
      local x = by[id]
      if not x then x = { id = id, name = name, rank = rank, to = best.id, best = best.rank, slots = {}, binds = {} }; by[id] = x; out[#out + 1] = x end
      table.insert(x[where], what)
    end
  end
  -- Avec la manette, ses barres vont jusqu'à la case 240
  local last = tostring(ns.ConfortGetCVar and ns.ConfortGetCVar("GamePadEnable") or "0") == "1" and 240 or 180
  for slot = 1, last do
    -- (121 à 144 : barres remplacées par le jeu, véhicules et formes spéciales)
    local id = (slot <= 120 or slot > 144) and slotSpell(slot)
    if id then add(id, "slots", slot) end
  end
  for i, b in ipairs(clickBinds()) do if bindIsSpell(b) then add(b.actionID, "binds", i) end end
  return out
end
ns._LowRanks = lowRanks -- (tests)
-- Liste écrite en réponse à /wfo rangs : chaque sort, son rang, le meilleur, et où il est
function ns:LowRankLines()
  book = nil
  local list, out = lowRanks(), {}
  for _, x in ipairs(list) do
    out[#out + 1] = string.format(ns.FrEn("%s : rang %d, tu connais le rang %d · %s", "%s: rank %d, you know rank %d · %s"), x.name, x.rank, x.best, placesOf(x))
  end
  if #out == 0 then out[1] = ns.Tr("Tes barres ont déjà les meilleurs rangs de tes sorts.") end
  return out
end
-- Rangs que tu as choisi de garder : la liste, pour en reprendre un (il sera de nouveau proposé)
ns.CONFORT_LISTS = ns.CONFORT_LISTS or {}
ns.CONFORT_LISTS.ranks = { spell = true, title = "Rangs gardés", hint = "Ces sorts ne te sont plus proposés au nouveau rang. × : de nouveau proposé.",
  empty = "Aucun rang gardé. Dans la fenêtre des sorts de rang dépassé, « Garder ce rang » l'ajoute ici.",
  ids = function() return keep() end, remove = function(id) keep()[id] = nil end }

local rankWin, drawRanks, found
local shown = {} -- déjà proposés pendant cette connexion
local function replace(x)
  if not calm() or ns.Restricted() then ns.Notice("Attends la fin du combat pour changer tes barres.") return false end
  if GetCursorInfo and GetCursorInfo() then ClearCursor() end
  for _, slot in ipairs(x.slots) do
    if slotSpell(slot) == x.id then -- (case changée entre-temps : laissée)
      C_Spell.PickupSpell(x.to)
      if GetCursorInfo() == "spell" then PlaceAction(slot) end
      ClearCursor() -- l'ancien rang est resté sur le curseur
    end
  end
  -- Clics sur les cadres : le profil du jeu relu, le nouveau rang mis à la place de l'ancien, sur ton clic
  if x.binds and #x.binds > 0 and C_ClickBindings and C_ClickBindings.SetProfileByInfo then
    local list, changed = clickBinds(), false
    for _, b in ipairs(list) do if bindIsSpell(b) and b.actionID == x.id then b.actionID, changed = x.to, true end end
    if changed then pcall(C_ClickBindings.SetProfileByInfo, list) end
  end
  return true
end
local function without(x)
  for i, y in ipairs(found) do if y == x then table.remove(found, i) break end end
  if #found == 0 then rankWin:Hide() else drawRanks() end
end
function drawRanks()
  rankWin:List(found, function(r, x)
    r:Fill(x, { icon = ns:SpellIcon(x.to), name = x.name, info = "Rang " .. x.rank .. " → " .. x.best, link = "spell:" .. x.to,
      tip = ns.FrEn("Dans : ", "In: ") .. placesOf(x),
      button = "Remplacer", act = function() if replace(x) then without(x) end end,
      drop = function() keep()[x.id] = true; without(x) end, dropTip = "Garder ce rang, ne plus demander" })
  end, nil, 40)
  rankWin.all:Restyle()
end
-- only : à la connexion, seulement les sorts vus aux deux lectures (le grimoire et les barres arrivent peu à peu)
function ns:CheckLowRanks(asked, only)
  if asked then book = nil end
  if not calm() then if asked then ns.Notice("Attends la fin du combat pour changer tes barres.") end return end
  local list, fresh = lowRanks(), false
  if only then
    local kept = {}
    for _, x in ipairs(list) do if only[x.id .. ">" .. x.to] then kept[#kept + 1] = x end end
    list = kept
  end
  for _, x in ipairs(list) do
    local k = x.id .. ">" .. x.to
    if not shown[k] then shown[k], fresh = true, true end
  end
  if #list == 0 then
    if asked then ns.Notice("Tes barres ont déjà les meilleurs rangs de tes sorts.") end
    return
  end
  if not (fresh or asked) then return end
  if not rankWin then
    rankWin = ns.ToolWindow("FORGEVERLowRanks", "De meilleurs rangs pour tes barres", 440, 74, 8, function() drawRanks() end)
    rankWin.hint:SetText("Ces sorts de tes barres existent à un rang plus élevé. La croix garde le rang actuel.")
    rankWin.all = ns.HubEnv.makeButton(rankWin, "Tout remplacer", 130, 26, function()
      for _, x in ipairs(found) do if not replace(x) then return end end
      rankWin:Hide()
    end, "primary")
    rankWin.all:SetPoint("BOTTOMRIGHT", -14, 12)
  end
  found = list
  rankWin:Show(); drawRanks()
end

local trainerOpen, waiting = false, false
local function checkSoon()
  if waiting then return end
  waiting = true
  C_Timer.After(1.5, function()
    waiting = false
    if not trainerOpen then book = nil; ns.ConfortCalm("lowRank", function() if ns:ConfortOn("lowRank") then ns:CheckLowRanks() end end) end
  end)
end
ns.ConfortEvent("lowRank", { "TRAINER_SHOW", "TRAINER_CLOSED", "LEARNED_SPELL_IN_SKILL_LINE", "PLAYER_LEVEL_UP" }, function(event)
  -- Pendant la visite, les sorts s'achètent un à un : une seule fenêtre, en partant
  if event == "TRAINER_SHOW" then trainerOpen = true return end
  if event == "TRAINER_CLOSED" then trainerOpen = false end
  checkSoon()
end)
-- À la connexion (ou en allumant l'option) : une lecture après 8 s, une autre après 12 s ; seuls les sorts vus aux deux
-- sont proposés (barres et grimoire encore incomplets juste après l'écran de chargement)
local loginTurn = 0
ns.ConfortWhen("lowRank", function(on)
  loginTurn = loginTurn + 1
  if not on then return end
  local mine = loginTurn
  C_Timer.After(8, function()
    if mine ~= loginTurn or not ns:ConfortOn("lowRank") then return end
    book = nil
    local first = {}
    for _, x in ipairs(lowRanks()) do first[x.id .. ">" .. x.to] = true end
    if not next(first) then return end
    C_Timer.After(4, function()
      if mine ~= loginTurn or not ns:ConfortOn("lowRank") then return end
      book = nil
      ns.ConfortCalm("lowRank", function() if ns:ConfortOn("lowRank") then ns:CheckLowRanks(false, first) end end)
    end)
  end)
end)
