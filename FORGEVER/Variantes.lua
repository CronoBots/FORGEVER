local _, ns = ...

---------------------------------------------------------------------------
-- Variantes des objets à enchantement aléatoire (« de la chouette », « de l'ours »…), 23/12/2026.
-- Données : VariantesData.lua (tables du jeu, contrôlées sur Wowhead Forever). Une variante donne, par caractéristique,
-- une part du budget de l'objet ; le budget dépend du niveau d'objet, de la qualité et de l'emplacement.
--   • un objet à variante porté, en sac ou en vente est noté avec ses vraies caractéristiques (avant : son armure seule,
--     la variante était cherchée à l'ancien endroit du lien) ;
--   • un objet à variante de la base (à aller chercher) est noté avec sa meilleure variante pour la spé demandée.
---------------------------------------------------------------------------
local isNum, isStr = ns.isNum, ns.isStr

-- Emplacement → colonne du budget
local COL = { INVTYPE_HEAD = 0, INVTYPE_CHEST = 0, INVTYPE_ROBE = 0, INVTYPE_LEGS = 0, INVTYPE_2HWEAPON = 0,
  INVTYPE_SHOULDER = 1, INVTYPE_WAIST = 1, INVTYPE_FEET = 1, INVTYPE_HAND = 1, INVTYPE_TRINKET = 1,
  INVTYPE_NECK = 2, INVTYPE_WRIST = 2, INVTYPE_FINGER = 2, INVTYPE_CLOAK = 2, INVTYPE_SHIELD = 2, INVTYPE_HOLDABLE = 2,
  INVTYPE_WEAPON = 3, INVTYPE_WEAPONMAINHAND = 3, INVTYPE_WEAPONOFFHAND = 3,
  INVTYPE_RANGED = 4, INVTYPE_RANGEDRIGHT = 4, INVTYPE_THROWN = 4, INVTYPE_RELIC = 4 }

local budgets = {} -- qualité * 10 + colonne → { budget par niveau d'objet }
local function budget(ilvl, q, loc)
  local col = COL[loc or ""]
  if not col or not isNum(ilvl) or not isNum(q) then return nil end
  local k = q * 10 + col
  local row = budgets[k]
  if row == nil then
    row = false
    local raw = ns.VARIANT_BUDGET and ns.VARIANT_BUDGET[k]
    if isStr(raw) then
      row = {}
      for v in raw:gmatch("[^,]+") do row[#row + 1] = tonumber(v) or 0 end
    end
    budgets[k] = row
  end
  local b = row and row[ilvl]
  return b and b > 0 and b or nil
end
ns._VariantBudget = budget -- (tests)

local trees = {} -- arbre → { { list, name, parts = { CLÉ = part } } }
-- Les variantes possibles d'un objet (nil : il n'en a pas)
function ns.VariantsOf(id)
  local tree = ns.VARIANT_ITEMS and ns.VARIANT_ITEMS[id]
  if not tree then return nil end
  local t = trees[tree]
  if t == nil then
    t = {}
    for list, name, parts in tostring((ns.VARIANT_TREES or {})[tree] or ""):gmatch("(%d+):(%d+):([^;]+)") do
      local v = { list = tonumber(list), name = tonumber(name), parts = {} }
      for k, p in parts:gmatch("(%u[%u%d]*)=(%d+)") do v.parts[k] = tonumber(p) end
      t[#t + 1] = v
    end
    trees[tree] = t
  end
  return #t > 0 and t or nil
end

-- Niveau d'objet, qualité et emplacement : la base d'abord, sinon le jeu (objet déjà chargé)
local function facts(id)
  local d = ns.DBItem and ns.DBItem(id)
  if d and d.ilvl and d.q and d.loc then return d.ilvl, d.q, d.loc end
  local GetInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo
  if not GetInfo then return nil end
  local ok, _, _, q, ilvl, _, _, _, _, loc = pcall(GetInfo, id)
  if ok and isNum(q) and isNum(ilvl) and isStr(loc) then return ilvl, q, loc end
  return nil
end

local statCache = {} -- "objet:liste" → { CLÉ = valeur }
-- Ce qu'une variante ajoute à cet objet ; nil si la variante ou le budget ne sont pas connus (alors : lire sur le jeu)
function ns.VariantStats(id, list)
  if not isNum(id) or not isNum(list) then return nil end
  local ck = id .. ":" .. list
  local hit = statCache[ck]
  if hit then return hit end
  local vs = ns.VariantsOf(id)
  if not vs then return nil end
  local b = budget(facts(id))
  if not b then return nil end
  for _, v in ipairs(vs) do
    if v.list == list then
      local t = {}
      for k, part in pairs(v.parts) do
        local val = math.floor(part * b / 10000 + 0.5)
        if val > 0 then t[k] = val end
      end
      statCache[ck] = t
      return t
    end
  end
  return nil
end

-- Le lien d'un objet : sa variante (numéro de liste), et vrai s'il porte des bonus. Écriture du client de Forever :
-- item:objet:enchantement:4 gemmes:suffixe:unique:niveau:spé:modificateurs:contexte:nombre de bonus:bonus…
function ns.VariantOfLink(link, id)
  local s = isStr(link) and link:match("item:([%d%-:]+)")
  if not s then return nil, false end
  local f = {}
  for x in (s .. ":"):gmatch("([^:]*):") do f[#f + 1] = tonumber(x) or 0 end
  local n = f[13] or 0
  if n <= 0 or n > 16 then return nil, false end
  local vs = ns.VariantsOf(id or f[1])
  if vs then
    for i = 14, 13 + n do
      for _, v in ipairs(vs) do if v.list == f[i] then return v.list, true end end
    end
  end
  return nil, true
end

-- Le lien que le jeu comprend pour cette variante (infobulle, nom complet)
function ns.VariantLink(id, list)
  return "item:" .. id .. "::::::::::::1:" .. list
end

-- Nom de la variante dans la langue de l'interface (« de la chouette »)
function ns.VariantName(name)
  local raw = ns.VARIANT_NAMES and ns.VARIANT_NAMES[name]
  if not isStr(raw) then return nil end
  local en, fr = raw:match("^([^|]*)|(.*)$")
  return ns.LANG == "en" and en or fr
end

-- La meilleure variante d'un objet de la base pour une spé : { list, name, stats, merged, score, count }.
-- merged : les caractéristiques de l'objet avec cette variante. nil si l'objet n'a pas de variante, ou si aucune ne compte
-- pour cette spé (l'objet garde alors ses caractéristiques de base).
-- w : poids voulus (autre niveau, JcJ) ; un résultat est gardé pour les poids qui l'ont donné, jamais resservi pour d'autres.
local best, bestGen = setmetatable({}, { __mode = "k" }), nil
function ns:VariantBest(id, key, w)
  if not isNum(id) or not (ns.VARIANT_ITEMS and ns.VARIANT_ITEMS[id]) then return nil end
  key = key or self:GetProfileKey()
  if bestGen ~= self.valGen then best = setmetatable({}, { __mode = "k" }); bestGen = self.valGen end
  w = w or self:GetWeights(key)
  local kept = best[w]
  if not kept then kept = {}; best[w] = kept end
  local ck = id .. "\1" .. key
  local hit = kept[ck]
  if hit ~= nil then return hit or nil end
  local vs, d = ns.VariantsOf(id), ns.DBItem and ns.DBItem(id)
  local res = false
  if vs and d then
    local top, topScore, topStats
    -- (24/12/2026) le budget lu une fois, et la note de chaque variante sans table de plus : seule la gagnante en
    -- reçoit une (ns.VariantStats). Avant, chaque variante relisait toute la liste : 27 ms pour un seul emplacement.
    local bud = budget(facts(id))
    if bud then
      for _, v in ipairs(vs) do
        local sc = 0
        for k, part in pairs(v.parts) do
          local wk = w[k]
          if wk and wk ~= 0 then
            local val = math.floor(part * bud / 10000 + 0.5)
            if val > 0 then sc = sc + wk * val end
          end
        end
        -- (à score égal : la première des tables, toujours la même)
        if sc > 0 and (not topScore or sc > topScore) then top, topScore = v, sc end
      end
      topStats = top and ns.VariantStats(id, top.list)
      if not topStats then top = nil end
    end
    if top then
      local merged = {}
      for k, val in pairs(d.stats) do merged[k] = val end
      for k, val in pairs(topStats) do merged[k] = (merged[k] or 0) + val end
      res = { list = top.list, name = top.name, stats = topStats, merged = merged, score = topScore, count = #vs }
    end
  end
  kept[ck] = res
  return res or nil
end

-- Pour une ligne de la fenêtre : le lien de la meilleure variante et son nom, s'il y en a une
function ns:VariantRow(id, key)
  local ok, b = pcall(self.VariantBest, self, id, key)
  if not ok or not b then return nil end
  return ns.VariantLink(id, b.list), ns.VariantName(b.name), b
end

-- Contrôle en jeu (WFO_DB.checked) : une variante vue sur toi ou dans tes sacs, comparée à ce que le jeu en dit.
-- Rien n'est affiché ; un écart est noté une fois par objet et par variante, pour la prochaine relecture des données.
local seen = {}
local PRIMARY = { STR = true, AGI = true, STA = true, INT = true, SPI = true }
function ns.VariantCheck(link)
  local id = isStr(link) and tonumber(link:match("item:(%d+)"))
  local list = id and ns.VariantOfLink(link, id)
  if not list or seen[id .. ":" .. list] then return nil end
  local mine = ns.VariantStats(id, list)
  local GetStats = (C_Item and C_Item.GetItemStats) or GetItemStats
  if not mine or not GetStats then return nil end
  local ok, raw = pcall(GetStats, link)
  if not ok or type(raw) ~= "table" or next(raw) == nil then return nil end
  seen[id .. ":" .. list] = true
  local d, game = ns.DBItem and ns.DBItem(id), {}
  for k, v in pairs(raw) do
    local stat = ns.STAT_KEYS and ns.STAT_KEYS[k]
    if stat and isNum(v) then game[stat] = (game[stat] or 0) + v end
  end
  local diff
  for k, v in pairs(mine) do
    -- (résistances et vie rendue : hors des caractéristiques que l'addon lit sur le jeu)
    -- (… et ce que le jeu ne nomme pas comme nous, sauf les cinq caractéristiques de base : pas de faux écart)
    if not k:find("^RES") and k ~= "HP5" and (game[k] ~= nil or PRIMARY[k]) then
      local want = v + ((d and d.stats[k]) or 0)
      if game[k] ~= want then diff = (diff and diff .. "," or "") .. k .. "=" .. want .. "/" .. tostring(game[k]) end
    end
  end
  local db = ns.db
  if db then
    db.checked = db.checked or {}
    local c = db.checked.variants or { ok = 0, bad = {} }
    db.checked.variants = c
    if diff then c.bad[id .. ":" .. list] = diff else c.ok = (c.ok or 0) + 1 end
  end
  return diff == nil, diff
end
