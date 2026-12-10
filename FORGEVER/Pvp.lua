local ADDON, ns = ...

-- JcJ de WoW Forever : rang, points de rang, victoires honorables, monnaies (honneur, marques),
-- réputations des champs de bataille et récompenses débloquées par rang.
-- Paliers des rangs et récompenses : annonce Blizzard « PvP » de WoW Forever et guide Icy Veins (rangs 1 à 14).

-- Points de rang cumulés nécessaires pour chaque rang
ns.PVP_RANK_POINTS = { 750, 1650, 2700, 3900, 5250, 6750, 8400, 10200, 12150, 14250, 16600, 19100, 21750, 24750 }
-- Ce que chaque rang permet d'acheter
ns.PVP_RANK_REWARDS = {
  "Tabard de faction", "Bijou JcJ", "Cape de faction", "Collier de faction", "Potions de soins et de mana de combat", "Tabard d'élite", "Étendard de bataille",
  "Sceau épique : poignets et ceinture", "Sceau épique : bottes", "Sceau épique : gants", "Montures",
  "Sceau épique : jambes et épaules", "Sceau épique : torse et tête", "Armes épiques",
}
-- Réputations des champs de bataille (Horde, Alliance)
local BG_REPS = {
  { "Vallée d'Alterac", 729, 730 },
  { "Goulet des Chanteguerres", 889, 890 },
  { "Bassin Arathi", 510, 509 },
}
-- Titres français des rangs (Horde, Alliance)
local TITLES_H = { "Éclaireur", "Grunt", "Sergent", "Sergent-chef", "Adjudant", "Garde de pierre", "Garde de sang",
  "Légionnaire", "Centurion", "Champion", "Lieutenant-général", "Général", "Seigneur de guerre", "Grand seigneur de guerre" }
local TITLES_A = { "Soldat", "Caporal", "Sergent", "Sergent-chef", "Sergent-major", "Chevalier", "Chevalier-lieutenant",
  "Chevalier-capitaine", "Chevalier-champion", "Lieutenant-commandant", "Commandant", "Maréchal", "Grand maréchal", "Connétable" }
function ns:PvPRankTitle(r, horde)
  if not (r and r > 0) then return nil end
  return (horde and TITLES_H or TITLES_A)[r]
end
local REP = { "Haï", "Hostile", "Inamical", "Neutre", "Amical", "Honoré", "Révéré", "Exalté" }

local function call(fn, ...)
  if not fn then return nil end
  local r = { pcall(fn, ...) }
  if not r[1] then return nil end
  return select(2, unpack(r))
end
local function num(v) return ns.isNum(v) and v or nil end

-- Monnaies JcJ connues du client (nom contenant honneur, rang, marque, sceau…)
local CUR_WORDS = { "honneur", "honor", "rang", "rank", "marque", "mark", "sceau", "seal", "conquête", "conquest" }
local function isPvpCurrency(info)
  if type(info) ~= "table" or info.isHeader or not ns.isStr(info.name) then return false end
  local low = info.name:lower()
  for _, w in ipairs(CUR_WORDS) do if low:find(w, 1, true) then return true end end
  return false
end
local function isHonor(name)
  local low = name:lower()
  return (low:find("honneur", 1, true) or low:find("honor", 1, true)) and not low:find("marque", 1, true) and not low:find("mark", 1, true)
end
local function pvpCurrencies()
  local out, names, seen = {}, {}, {}
  local C = C_CurrencyInfo
  if not (C and C.GetCurrencyListSize and C.GetCurrencyListInfo) then return out end
  -- Le jeu ne liste pas les monnaies d'une catégorie repliée dans son onglet Monnaies : le numéro de celles qu'on a vues
  -- est gardé, pour les lire directement (sans déplier la liste du joueur)
  local known = ns.db and ns.db.pvpCurIds or {}
  local function add(info, id)
    out[#out + 1] = { name = info.name, qty = num(info.quantity) or 0, max = num(info.maxQuantity), icon = info.iconFileID }
    names[info.name] = true
    if ns.isNum(id) then
      seen[id] = true
      if ns.db and not known[id] then known[id] = true; ns.db.pvpCurIds = known end
    end
  end
  local n = call(C.GetCurrencyListSize) or 0
  for i = 1, math.min(n, 200) do
    local info = call(C.GetCurrencyListInfo, i)
    if isPvpCurrency(info) then add(info, info.currencyID) end
  end
  if not C.GetCurrencyInfo then return out end
  local ids = {}
  for id in pairs(known) do if not seen[id] then ids[#ids + 1] = id end end
  table.sort(ids)
  for _, id in ipairs(ids) do
    local info = call(C.GetCurrencyInfo, id)
    if isPvpCurrency(info) and not names[info.name] then add(info, id) end
  end
  -- Honneur jamais vu dans la liste : lu sous les numéros que le client connaît, si ce personnage en a
  for name in pairs(names) do if isHonor(name) then return out end end
  if type(Constants) == "table" and type(Constants.CurrencyConsts) == "table" then
    for _, k in ipairs({ "CLASSIC_HONOR_CURRENCY_ID", "HONOR_CURRENCY_ID" }) do
      local id = Constants.CurrencyConsts[k]
      local info = ns.isNum(id) and call(C.GetCurrencyInfo, id)
      if isPvpCurrency(info) and isHonor(info.name) and (num(info.quantity) or 0) > 0 then add(info, id); break end
    end
  end
  return out
end

-- Points de rang cumulés pour atteindre le rang r : ceux du jeu (même calcul que son panneau JcJ), sinon la table
function ns:PvPRankTotal(r)
  if not (ns.isNum(r) and r > 0) then return 0 end
  r = math.min(14, math.floor(r))
  local MF = C_MajorFactions
  return num(MF and call(MF.GetTotalReputationForRenownLevel, ns.PVP_RANK_FACTION, r)) or ns.PVP_RANK_POINTS[r]
end

function ns:PvPInfo()
  local p = { rank = self:PvPRank() }
  local fac = UnitFactionGroup and call(UnitFactionGroup, "player")
  p.horde = fac == "Horde"
  p.rankName = self:PvPRankTitle(p.rank, p.horde)
  p.progress = num(call(GetPVPRankProgress))
  p.hk, p.highest = call(GetPVPLifetimeStats)
  p.hk, p.highest = num(p.hk), num(p.highest)
  p.sessHK, p.sessHonor = call(GetPVPSessionStats)
  p.yHK, p.yDK, p.yHonor = call(GetPVPYesterdayStats)
  p.wHK, p.wHonor = call(GetPVPThisWeekStats)
  p.lwHK, p.lwDK, p.lwHonor, p.lwRank = call(GetPVPLastWeekStats)
  -- Points de rang du rang en cours (comme le panneau JcJ du jeu : « 360 / 1050 »), total de la saison et plafond
  -- de la semaine (faction n° 2800, voir ns:PvPProgression)
  local info = self:PvPProgression()
  if info then
    p.rankCur, p.rankMax = num(info.renownReputationEarned) or 0, num(info.renownLevelThreshold) or 0 -- (0 : rang maximum)
    p.seasonMax, p.weekRank = num(info.maxLevel), num(info.currentWeekProgressiveMaxLevel)
    p.rankPoints = self:PvPRankTotal(p.rank) + p.rankCur
    -- Plafond de la semaine en points (« Progression de rang totale : 2010 / 12150 » du jeu) et sa hausse depuis
    -- la semaine dernière (« Augmentation du plafond cette semaine : 1950 »)
    if p.weekRank and p.weekRank > 0 then
      p.weekPoints = self:PvPRankTotal(p.weekRank)
      local prev = num(info.previousWeekProgressiveMaxLevel)
      local raise = prev and p.weekPoints - self:PvPRankTotal(prev)
      if raise and raise > 0 then p.weekRaise = raise end
    end
  end
  p.currencies = pvpCurrencies()
  -- Points de rang : monnaie dont le nom contient « rang »
  for _, c in ipairs(p.currencies) do
    local low = c.name:lower()
    if (low:find("rang", 1, true) or low:find("rank", 1, true)) and not p.rankCur then p.rankPoints = c.qty end
    if isHonor(c.name) then p.honor = c.qty end
  end
  p.reps = {}
  for _, r in ipairs(BG_REPS) do
    local id = p.horde and r[2] or r[3]
    local st = self.FactionStanding and self:FactionStanding(id)
    p.reps[#p.reps + 1] = { name = r[1], id = id, standing = st, label = st and REP[st] }
  end
  return p
end

-- Classement JcJ de la guilde (membres qui ont l'addon : victoires honorables et rang)
function ns:GuildPvP()
  local out = {}
  for name, m in pairs(self.GuildMembers and self:GuildMembers() or {}) do
    local hk, rank = (m.pvp or ""):match("^(%d+)%.(%d+)$")
    if hk then
      local r = tonumber(rank) or 0
      out[#out + 1] = { name = name, hk = tonumber(hk) or 0, rank = math.min(14, r), class = m.class }
    end
  end
  table.sort(out, function(a, b) if a.rank ~= b.rank then return a.rank > b.rank end return a.hk > b.hk end)
  return out
end
