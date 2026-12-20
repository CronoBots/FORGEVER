local ADDON, ns = ...

-- Temps de recharge des fabrications (transmutations, étoffe lunaire, tamis à sel…) : les tiens, ceux de tes
-- autres personnages et ceux de la guilde (membres qui ont l'addon). Les durées viennent du jeu lui-même
-- (temps de recharge du sort ou de l'objet), jamais d'un tableau écrit à la main.

-- Fabrications à temps de recharge connues (sort de la recette). Les transmutations partagent un seul temps : il n'est
-- suivi que pour l'arcanite (demandé le 11/12/2026 : un alchimiste qui ne sait faire que l'or sortait « prêt »).
ns.CD_SPELLS = {
  { key = "tr", spells = { 17187, 11479, 11480, 17559, 17560, 17561, 17562, 17563, 17564, 17565, 17566 }, label = "Arcanite" },
  { key = "moon", spells = { 18560 } }, -- Étoffe lunaire
  -- Étude assidue : avantage d'héritage qui fait monter ton métier le plus bas (23 h, lu sur le sort quand tu le connais)
  { key = "study", spells = { 1225469 } },
}
-- Objets dont l'utilisation a un temps de recharge
ns.CD_ITEMS = {
  { key = "salt", item = 15846 }, -- Tamis à sel
}

local function now() return time() end

-- Métier sans lequel un temps de recharge connu n'existe pas (transmutation : alchimie, étoffe lunaire : couture,
-- tamis à sel : travail du cuir). Sert à écarter les restes d'avant les clés au nom complet : les personnages d'un
-- même joueur qui ont le même prénom (« Orizine Taal », « Orizine Morka »…) partageaient une seule clé, et le premier
-- reconnecté a hérité des temps de recharge des autres (un chasseur mineur avec le tamis à sel d'un autre, « prêt »).
local NEED = { tr = "alch", moon = "tail", salt = "lw" }
local PROF = { ["Alchimie"] = "alch", Alchemy = "alch", ["Couture"] = "tail", Tailoring = "tail",
  ["Travail du cuir"] = "lw", Leatherworking = "lw", ["Forge"] = "bs", Blacksmithing = "bs",
  ["Enchantement"] = "ench", Enchanting = "ench", ["Ingénierie"] = "eng", Engineering = "eng",
  ["Herboristerie"] = "herb", Herbalism = "herb", ["Minage"] = "mine", Mining = "mine", ["Dépeçage"] = "skin", Skinning = "skin",
  ["Calligraphie"] = "insc", Inscription = "insc", ["Joaillerie"] = "jc", Jewelcrafting = "jc",
  ["Cuisine"] = "cook", Cooking = "cook", ["Secourisme"] = "fa", ["First Aid"] = "fa", ["Pêche"] = "fish", Fishing = "fish" }
-- Autres recettes à temps de recharge (lues dans la fenêtre de métier, clé « s » + sort) : leur métier d'après les
-- recettes connues de l'addon (RecipesData.lua, rangées par ligne de compétence du jeu)
local SKILL = { [171] = "alch", [197] = "tail", [165] = "lw", [164] = "bs", [333] = "ench", [202] = "eng", [182] = "herb",
  [186] = "mine", [393] = "skin", [773] = "insc", [755] = "jc", [185] = "cook", [129] = "fa", [356] = "fish" }
local recipeSkill
local function needOf(key)
  if NEED[key] then return NEED[key] end
  local sid = tonumber(tostring(key):match("^s(%d+)$"))
  if not sid then return nil end
  if not recipeSkill then
    recipeSkill = {}
    for line, list in pairs(ns.RECIPES or {}) do
      if SKILL[line] and type(list) == "table" then
        for _, row in ipairs(list) do
          local id = type(row) == "string" and tonumber(row:match("^(%d+)"))
          if id then recipeSkill[id] = SKILL[line] end
        end
      end
    end
  end
  return recipeSkill[sid]
end
-- Les recettes d'alchimie à temps de recharge partagent celui des transmutations (constaté en jeu le 09/12/2026 :
-- Transmutation : Feu élémentaire, une recette « Écaille… » et une transmutation propre à Forever affichaient le
-- même temps que la transmutation, chacune dans sa colonne). Une recette d'alchimie, ou toute recette dont
-- l'échéance tombe à la même minute que la transmutation, compte comme la transmutation. Rend une copie.
local SAME = 90
function ns.MergeCooldowns(list)
  if type(list) ~= "table" then return {} end
  local out, tr = {}, list.tr
  for k, c in pairs(list) do if type(c) == "table" then out[k] = c end end
  for k, c in pairs(list) do
    if type(c) == "table" and k ~= "tr" and tostring(k):match("^s%d+$") then
      local e = tonumber(c.e) or 0
      if needOf(k) == "alch" or (type(tr) == "table" and math.abs(e - (tonumber(tr.e) or 0)) <= SAME) then
        out[k] = nil
        local cur = out.tr
        if not cur or (tonumber(cur.e) or 0) < e then out.tr = { e = e, id = c.id or (cur and cur.id) } end
      end
    end
  end
  return out
end

-- Sait faire l'arcanite (sort 17187, alchimie 275, barre d'arcanite 12360) d'après une fiche { profs, recipes } :
-- true, false, ou nil si la fiche ne le dit pas (recettes jamais partagées, alchimie à 275 ou plus)
local ARCANITE, ARC_ITEM, ARC_SKILL = 17187, 12360, 275
function ns.KnowsArcanite(rec)
  if type(rec) ~= "table" then return nil end
  for prof, l in pairs(type(rec.recipes) == "table" and rec.recipes or {}) do
    if PROF[prof] == "alch" and ns.isStr(l) and l ~= "" then
      l = "," .. l .. ","
      if l:find(",i" .. ARC_ITEM .. ",", 1, true) or l:find(",s" .. ARCANITE .. ",", 1, true) then return true end
      -- (ta propre liste pas encore lue en entier : elle ne prouve rien)
      if type(rec.recipesOwn) ~= "table" or rec.recipesOwn[prof] then return false end
    end
  end
  for _, p in ipairs(type(rec.profs) == "table" and rec.profs or {}) do
    local r = type(p) == "table" and PROF[p.n] == "alch" and tonumber(p.r)
    if r and r > 0 and r < ARC_SKILL then return false end
  end
  return nil
end

-- false seulement si les métiers du personnage sont connus (au moins un nom reconnu) et qu'aucun ne convient, ou si sa
-- fiche (rec) dit qu'il ne sait pas faire l'arcanite ; métiers inconnus ou temps de recharge dont le métier n'est pas
-- connu : true
function ns.CooldownFits(key, profs, rec)
  if key == "tr" and ns.KnowsArcanite(rec) == false then return false end
  if type(profs) ~= "table" then return true end
  local need = needOf(key)
  if not need then return true end
  local known = false
  for _, p in ipairs(profs) do
    local k = type(p) == "table" and PROF[p.n]
    if k == need then return true end
    if k then known = true end
  end
  return not known
end

-- Métiers et fiche d'un de tes personnages (« Prénom Nom-Royaume » → sa fiche de guilde « Prénom Nom »)
local function ownProfs(key)
  local chars = ns.db and ns.db.gchars
  local name = tostring(key or ""):match("^(.-)%-[^%-]*$") or tostring(key or "")
  local r = type(chars) == "table" and chars[name]
  if type(r) ~= "table" then return nil, nil end
  return r.profs, r
end

-- Temps restant à partir du départ et de la durée donnés par le jeu. Une recharge commencée avant le dernier
-- redémarrage de l'ordinateur a un départ « dans le futur » : l'horloge du jeu (en millièmes de seconde, sur
-- 32 bits) a fait le tour, soit 49,7 jours d'écart. On le retire, et une valeur encore aberrante est ignorée.
local WRAP, MAX_CD = 4294967.296, 30 * 86400
local function remaining(start, dur)
  if not (ns.isNum(start) and ns.isNum(dur)) then return nil end
  if dur <= 2 or start <= 0 then return 0 end
  local t = GetTime()
  if start > t then start = start - WRAP end
  local rem = start + dur - t
  if rem > MAX_CD or rem > dur + 1 then return nil end
  return math.max(0, rem)
end
ns._CooldownRemaining = remaining

local function spellName(id)
  if C_Spell and C_Spell.GetSpellName then
    local ok, n = pcall(C_Spell.GetSpellName, id)
    if ok and ns.isStr(n) then return n end
  end
  if GetSpellInfo then
    local ok, n = pcall(GetSpellInfo, id)
    if ok and ns.isStr(n) then return n end
  end
  return nil
end

-- Sort connu : grimoire du client (C_SpellBook) ; IsPlayerSpell et IsSpellKnown n'en sont plus que des remplacements
-- provisoires de Blizzard, gardés en secours
local function knows(id)
  local S = C_SpellBook
  local ok, k
  if S and S.IsSpellKnown then ok, k = pcall(C_SpellBook.IsSpellKnown, id)
  elseif IsPlayerSpell then ok, k = pcall(IsPlayerSpell, id) end
  if ok and k == true then return true end
  local bank = Enum and Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Player
  if S and S.IsSpellInSpellBook and bank then ok, k = pcall(C_SpellBook.IsSpellInSpellBook, id, bank, false)
  elseif IsSpellKnown then ok, k = pcall(IsSpellKnown, id) end
  return ok and k == true
end

-- Temps restant (secondes) d'un sort, 0 si prêt, nil si inconnu ; le temps global (1,5 s) est ignoré
local function spellRemaining(id)
  local start, dur
  if C_Spell and C_Spell.GetSpellCooldown then
    local ok, info = pcall(C_Spell.GetSpellCooldown, id)
    if ok and type(info) == "table" then start, dur = info.startTime, info.duration end
  elseif GetSpellCooldown then
    local ok, a, b = pcall(GetSpellCooldown, id)
    if ok then start, dur = a, b end
  end
  return remaining(start, dur)
end

local function itemRemaining(id)
  local fn = (C_Container and C_Container.GetItemCooldown) or GetItemCooldown
  if not fn then return nil end
  local ok, start, dur = pcall(fn, id)
  if not ok then return nil end
  return remaining(start, dur)
end

local function hasItem(id)
  local fn = (C_Item and C_Item.GetItemCount) or GetItemCount
  if not fn then return false end
  local ok, n = pcall(fn, id, true)
  return ok and ns.isNum(n) and n > 0
end

local function store()
  ns.db.cds = ns.db.cds or {}
  ns.db.cds[ns.charKey] = ns.db.cds[ns.charKey] or {}
  return ns.db.cds[ns.charKey]
end

-- Note une recharge lue dans le jeu (rem : secondes restantes, 0 = prête). Celle qui vient de finir garde son échéance
-- jusqu'à son annonce « prêt » (puis 0 à la lecture suivante), et la même recharge relue à quelques secondes près garde
-- la marque « déjà annoncée ». Un 0 lu loin de l'échéance (recharge remise à zéro) n'annonce rien.
local function note(s, key, rem, id, item, name)
  local old = type(s[key]) == "table" and s[key] or nil
  local oe = old and tonumber(old.e) or 0
  local c = { e = rem > 0 and (now() + math.floor(rem)) or 0, id = id, item = item, n = name }
  if rem <= 0 then
    if oe > 0 and oe <= now() + SAME and not old.told then c.e = math.min(oe, now()) end
  elseif math.abs(c.e - oe) <= SAME then c.told = old and old.told end
  s[key] = c
end

-- Une recette ne compte que si sa recharge dure au moins une heure : boire une potion met aussi les recettes
-- d'alchimie (flacons, élixirs) en recharge quelques minutes, ce n'est pas une recharge de métier (signalé en jeu
-- le 20/12/2026 : « Flacon des Dieux très anciens : prêt » à chaque potion de mana). Les vraies durent un jour ou plus.
local MIN_CRAFT = 3600
ns._CooldownMinCraft = MIN_CRAFT -- (tests)
-- Même règle pour les sorts et objets suivis (tous de 23 h ou plus) : une recharge courte (potion, objet qui partage
-- son temps) est ignorée, sauf si c'est la fin d'une échéance déjà notée
local function shortLived(s, key, rem)
  if rem <= 0 or rem >= MIN_CRAFT then return false end
  local old = type(s[key]) == "table" and tonumber(s[key].e) or 0
  return math.abs(now() + rem - old) > SAME
end

-- Relit les temps de recharge du personnage connecté
function ns:ReadCooldowns()
  if not (self.db and self.charKey) then return end
  local s = store()
  -- Recettes notées par erreur après une potion (versions précédentes) : oubliées une fois pour tous les personnages,
  -- les vraies sont relues à la prochaine ouverture du métier
  if not self.db.cdPotionFix then
    self.db.cdPotionFix = true
    for _, list in pairs(self.db.cds or {}) do
      for k in pairs(type(list) == "table" and list or {}) do
        if tostring(k):match("^s%d+$") then list[k] = nil end
      end
    end
  end
  -- Échéances aberrantes notées par une version précédente (plus de 30 jours) : oubliées, relues ci-dessous ;
  -- temps de recharge d'un métier que ce personnage n'a pas (hérité d'un autre personnage) : oublié
  local profs, rec = ownProfs(self.charKey)
  -- (arcanite au grimoire : connue, même si la liste de recettes partagée est plus ancienne)
  if knows(ARCANITE) then rec = nil end
  for k, c in pairs(s) do
    if type(c) == "table" and ((c.e or 0) > now() + MAX_CD or not ns.CooldownFits(k, profs, rec)) then s[k] = nil end
  end
  for _, c in ipairs(ns.CD_SPELLS) do
    local known
    for _, id in ipairs(c.spells) do if knows(id) then known = id; break end end
    if known and ns.CooldownFits(c.key, nil, rec) then
      local rem = spellRemaining(known)
      if rem and not shortLived(s, c.key, rem) then note(s, c.key, rem, known) end
    end
  end
  for _, c in ipairs(ns.CD_ITEMS) do
    if hasItem(c.item) then
      local rem = itemRemaining(c.item)
      if rem and not shortLived(s, c.key, rem) then note(s, c.key, rem, nil, c.item) end
    end
  end
  -- Recettes à temps de recharge vues dans la fenêtre de métier (toutes, même hors de la liste ci-dessus).
  -- Forever : C_TradeSkillUI.GetRecipeCooldown(recette) = secondes restantes, isDayCooldown, charges, maxCharges
  -- (fenêtre des métiers de Blizzard, Blizzard_ProfessionsRecipeSchematicForm.lua) ; l'identifiant de la
  -- recette est celui de son sort.
  local T = C_TradeSkillUI
  if T and T.GetRecipeCooldown and T.GetRecipeInfo then
    for _, rid in ipairs(ns.RecipeIDs()) do
      local okC, rem, _, charges = pcall(T.GetRecipeCooldown, rid)
      if okC and ns.isNum(rem) and rem >= MIN_CRAFT and rem <= MAX_CD and not (ns.isNum(charges) and charges > 0) then
        local okI, ri = pcall(T.GetRecipeInfo, rid)
        local name = okI and type(ri) == "table" and ri.name
        local key = "s" .. rid
        for _, c in ipairs(ns.CD_SPELLS) do for _, id in ipairs(c.spells) do if id == rid then key = c.key end end end
        if ns.isStr(name) then note(s, key, rem, rid, nil, name) end
      end
    end
  end
  if GetNumTradeSkills and GetTradeSkillCooldown then
    local okN, n = pcall(GetNumTradeSkills)
    for i = 1, (okN and ns.isNum(n)) and n or 0 do
      local okC, rem = pcall(GetTradeSkillCooldown, i)
      if okC and ns.isNum(rem) and rem >= MIN_CRAFT and rem <= MAX_CD then
        local okI, name = pcall(GetTradeSkillInfo, i)
        local link = GetTradeSkillRecipeLink and select(2, pcall(GetTradeSkillRecipeLink, i))
        local sid = ns.isStr(link) and tonumber(link:match("enchant:(%d+)"))
        local key = sid and ("s" .. sid) or nil
        for _, c in ipairs(ns.CD_SPELLS) do for _, id in ipairs(c.spells) do if id == sid then key = c.key end end end
        if key and okI and ns.isStr(name) then note(s, key, rem, sid, nil, name) end
      end
    end
  end
  -- Recettes d'alchimie : une seule transmutation
  local merged = ns.MergeCooldowns(s)
  for k in pairs(s) do if not merged[k] then s[k] = nil end end
  if merged.tr and not (s.tr and math.abs((s.tr.e or 0) - merged.tr.e) <= SAME) then s.tr = merged.tr end
  if not ns.CooldownFits("tr", nil, rec) then s.tr = nil end -- (autre transmutation lue dans la fenêtre de métier)
  self:CheckCooldownsReady()
end

-- Nom affiché d'un temps de recharge
function ns:CooldownLabel(key, entry)
  for _, c in ipairs(ns.CD_SPELLS) do
    if c.key == key then return c.label or spellName(c.spells[1]) or key end
  end
  for _, c in ipairs(ns.CD_ITEMS) do
    if c.key == key then
      local n = ns.ItemLinkOrName and ns:ItemLinkOrName(c.item)
      return (ns.isStr(n) and n:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|H.-|h", ""):gsub("|h", "")) or "Objet"
    end
  end
  if entry and ns.isStr(entry.n) then return entry.n end
  local sid = tonumber(tostring(key):match("^s(%d+)$"))
  return (sid and spellName(sid)) or tostring(key)
end

-- Texte « prêt » ou « dans 1 j 4 h »
function ns:CooldownText(e)
  local rem = (e or 0) - now()
  if rem <= 0 then return "|cff40ff40prêt|r", true end
  local d, h, m = math.floor(rem / 86400), math.floor(rem % 86400 / 3600), math.floor(rem % 3600 / 60)
  if d > 0 then return string.format(ns.FrEn("dans %d j %d h", "in %d d %d h"), d, h), false end
  if h > 0 then return string.format("dans %d h %02d", h, m), false end
  return string.format("dans %d min", math.max(1, m)), false
end

-- Temps de recharge que le joueur ne veut plus entendre (Réglages › Alertes, « Choisir… ») : ni annonce, ni compte
-- sur la barre d'infos. Pour tous ses personnages, comme dans OneForAll (OneForAllDB.profCdOff). ns.db.cdOff[clé] = true
function ns.CooldownAnnounced(key)
  local off = ns.db and ns.db.cdOff
  return not (type(off) == "table" and off[key])
end

-- Un mot à l'écran quand un temps de recharge se termine (une fois), aussi pour tes autres personnages : le leur est
-- annoncé une semaine au plus après l'échéance, pour ne pas ressortir de vieilles recharges
local OLD = 7 * 86400
function ns:CheckCooldownsReady()
  if not (self.db and self.charKey) then return end
  store()
  for who, s in pairs(self.db.cds) do
    local mine = who == self.charKey
    local _, rec = ownProfs(who)
    for key, c in pairs(type(s) == "table" and s or {}) do
      if type(c) == "table" and (c.e or 0) > 0 and c.e <= now() and not c.told then
        c.told = true
        if (mine or ns.CooldownFits(key, nil, rec)) and ns.opts and ns.opts.cdAlert ~= false and (mine or c.e > now() - OLD)
          and ns.CooldownAnnounced(key) then
          local name = mine and UnitName and UnitName("player") or ns.ShortName(who)
          ns.Notice(self:CooldownLabel(key, c) .. (ns.isStr(name) and (" (" .. name .. ")") or "") .. " : |cff40ff40prêt|r.")
        end
      end
    end
  end
end

-- Partage avec la guilde : « clé:échéance,… » (20e champ de la fiche)
function ns:CooldownString()
  if not (self.db and self.db.cds and self.charKey) then return "" end
  local t = {}
  for key, c in pairs(self.db.cds[self.charKey] or {}) do
    if tostring(key):match("^[%a%d]+$") then t[#t + 1] = key .. ":" .. math.floor(c.e or 0) end
  end
  table.sort(t)
  return table.concat(t, ",")
end
function ns.ParseCooldownString(s)
  if not (ns.isStr(s) and #s <= 300) then return nil end
  local out = {}
  -- Échéance bornée : au plus 30 jours dans le futur (une valeur aberrante n'affiche pas une date impossible)
  local maxE = (time and time() or 0) + 30 * 86400
  for key, e in s:gmatch("([%a%d]+):(%d+)") do
    if #key <= 30 and #e <= 10 and tonumber(e) <= maxE then out[key] = { e = tonumber(e) } end
  end
  return next(out) and out or nil
end

-- Toutes les lignes : tes personnages puis la guilde, les prêts d'abord
function ns:AllCooldowns()
  local rows, seen = {}, {}
  -- Nom complet d'un de tes personnages (« Drakotan- » → « Drakotan Hurlesang ») d'après tes fiches de guilde
  local full = {}
  for n in pairs(self.MyChars and self:MyChars() or {}) do
    local f = tostring(n):match("^([^%- ]+)")
    if f and (not full[f] or #n > #full[f]) and not tostring(n):find("%-$") then full[f] = ns.ShortName and ns.ShortName(n) or n end
  end
  -- Prénom seul (« Drakotan Hurlesang », « Drakotan-Royaume » → « Drakotan »)
  local function first(n) return (tostring(n):match("^([^%- ]+)")) or tostring(n) end
  local short = ns.ShortName or function(n) return n end
  for char, list in pairs(self.db and self.db.cds or {}) do
    local f = first(char)
    -- Clé au nom complet (« Drakotan Hurlesang- ») : ce nom ; ancienne clé au prénom seul : le nom complet de tes fiches
    local name = tostring(char):find(" ", 1, true) and short(char) or (full[f] or f)
    local profs, rec = ownProfs(char)
    local gc = self.db and self.db.gchars
    local own = type(gc) == "table" and gc[tostring(char):match("^(.-)%-[^%-]*$") or char]
    local cls = type(own) == "table" and own.class or nil
    for key, c in pairs(ns.MergeCooldowns(list)) do
      if ns.CooldownFits(key, profs, rec) then
        rows[#rows + 1] = { who = name, mine = true, class = cls, profs = profs, rec = rec, key = key, e = c.e or 0, label = self:CooldownLabel(key, c) }
        seen[name .. key] = true
        seen[f .. key] = true
      end
    end
  end
  -- Tes personnages vus dans la guilde ne sont comptés qu'une fois ; un autre joueur qui a le même prénom qu'un de
  -- tes personnages garde ses lignes
  for name, m in pairs(self.GuildMembers and self:GuildMembers() or {}) do
    -- (la plupart des membres n'ont aucun temps de recharge : rien à comparer)
    if m.cds then
      local who = short(name)
      local mineChar = self.IsMyCharName and self:IsMyCharName(name, m.class)
      for key, c in pairs(ns.MergeCooldowns(m.cds)) do
        -- Fiche d'une version précédente : un temps de recharge d'un métier que ce personnage n'a pas n'est pas montré
        if not seen[who .. key] and not (mineChar and seen[first(name) .. key]) and ns.CooldownFits(key, m.profs, m) then
          rows[#rows + 1] = { who = who, class = m.class, profs = m.profs, rec = m, key = key, e = c.e or 0, label = self:CooldownLabel(key, c) }
        end
      end
    end
  end
  local t0 = now() -- une seule heure pour tout le tri : il doit rester cohérent si la seconde change
  table.sort(rows, function(a, b)
    local ar, br = a.e <= t0, b.e <= t0
    if ar ~= br then return ar end
    if a.e ~= b.e then return a.e < b.e end
    return a.who < b.who
  end)
  return rows
end

-- Choix des temps de recharge annoncés : l'arcanite, l'étoffe lunaire et le tamis à sel, plus ceux que tes personnages
-- ont déjà eus (lus dans la fenêtre de métier). Un clic sur la ligne coupe ou rend l'annonce.
local chooser
local function iconOf(key)
  for _, c in ipairs(ns.CD_SPELLS) do if c.key == key then return ns.SpellIcon and ns:SpellIcon(c.spells[1]) end end
  for _, c in ipairs(ns.CD_ITEMS) do
    if c.key == key then
      local ok, t = pcall(C_Item and C_Item.GetItemIconByID or GetItemIcon, c.item)
      return ok and t or nil
    end
  end
  local sid = tonumber(tostring(key):match("^s(%d+)$"))
  return sid and ns.SpellIcon and ns:SpellIcon(sid) or nil
end
function ns.CooldownChoices()
  local keys, list = {}, {}
  local function add(key, entry)
    if keys[key] then return end
    keys[key] = true
    list[#list + 1] = { key = key, label = ns:CooldownLabel(key, entry) }
  end
  for _, c in ipairs(ns.CD_SPELLS) do add(c.key) end
  for _, c in ipairs(ns.CD_ITEMS) do add(c.key) end
  for _, r in ipairs(ns:AllCooldowns()) do if r.mine then add(r.key, { n = r.label }) end end
  for key in pairs(type(ns.db and ns.db.cdOff) == "table" and ns.db.cdOff or {}) do add(key) end
  table.sort(list, function(a, b) return a.label < b.label end)
  return list
end
local function drawChooser()
  chooser:List(ns.CooldownChoices(), function(r, x)
    local on = ns.CooldownAnnounced(x.key)
    r:Fill(x, { check = on, icon = iconOf(x.key), name = x.label, click = function()
      ns.db.cdOff = ns.db.cdOff or {}
      ns.db.cdOff[x.key] = on or nil
      if not next(ns.db.cdOff) then ns.db.cdOff = nil end
      drawChooser() -- (la barre d'infos relit les recharges chaque seconde)
    end })
  end, "")
end
function ns:ShowCooldownChoice()
  if chooser and chooser:IsShown() then chooser:Hide() return end
  if not chooser then
    chooser = ns.ToolWindow("FORGEVERCooldownChoice", "Temps de recharge annoncés", 320, 60, 8, function() drawChooser() end)
    chooser.hint:SetText("Coche ceux que tu veux voir annoncés.")
  end
  chooser:Show(); drawChooser()
end

-- Lectures : connexion, sort lancé par toi (une transmutation, un objet utilisé), fenêtre de métier ; vérification
-- « prêt » chaque minute. Jamais en combat (aucune recharge d'artisanat ne s'y lance) : relu à la fin du combat.
-- (avant : à chaque temps de recharge global, soit toutes les 2 s en combat)
do
  local f = CreateFrame("Frame")
  for _, ev in ipairs({ "PLAYER_ENTERING_WORLD", "PLAYER_REGEN_ENABLED", "TRADE_SKILL_SHOW", "TRADE_SKILL_LIST_UPDATE", "TRADE_SKILL_UPDATE" }) do
    pcall(f.RegisterEvent, f, ev)
  end
  pcall(f.RegisterUnitEvent or f.RegisterEvent, f, "UNIT_SPELLCAST_SUCCEEDED", "player")
  local pending, dirty = false, false
  f:SetScript("OnEvent", function(_, e, unit)
    if e == "UNIT_SPELLCAST_SUCCEEDED" and unit ~= "player" then return end
    if InCombatLockdown and InCombatLockdown() then dirty = true; return end
    if e == "PLAYER_REGEN_ENABLED" then if not dirty then return end dirty = false end
    if pending or not ns.db then return end
    pending = true
    C_Timer.After(2, function() pending = false; pcall(ns.ReadCooldowns, ns) end)
  end)
  if C_Timer and C_Timer.NewTicker then
    C_Timer.NewTicker(60, function() if ns.db then pcall(ns.CheckCooldownsReady, ns) end end)
  end
end
