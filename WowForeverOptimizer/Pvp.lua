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
local function pvpCurrencies()
  local out = {}
  local C = C_CurrencyInfo
  if not (C and C.GetCurrencyListSize and C.GetCurrencyListInfo) then return out end
  local n = call(C.GetCurrencyListSize) or 0
  for i = 1, math.min(n, 200) do
    local info = call(C.GetCurrencyListInfo, i)
    if type(info) == "table" and not info.isHeader and ns.isStr(info.name) then
      local low = info.name:lower()
      for _, w in ipairs(CUR_WORDS) do
        if low:find(w, 1, true) then
          out[#out + 1] = { name = info.name, qty = num(info.quantity) or 0, max = num(info.maxQuantity), icon = info.iconFileID }
          break
        end
      end
    end
  end
  return out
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
  -- Mise au point : fonctions JcJ que le client expose (pour lire les points de rang dès qu'on connaît la bonne)
  if self.db and not self._pvpDiagDone then
    self._pvpDiagDone = true
    local keys = {}
    for _, tn in ipairs({ "C_PvP", "C_PvPRank", "C_PvpRank", "C_Honor", "C_PvPSeason" }) do
      local t = _G[tn]
      if type(t) == "table" then for k in pairs(t) do keys[#keys + 1] = tn .. "." .. tostring(k) end end
    end
    for k, v in pairs(_G) do
      if type(k) == "string" and type(v) == "function" and (k:find("PVPRank") or k:find("PvpRank") or k:find("RankPoint") or k:find("PVPLifetime") or k:find("Honor")) then keys[#keys + 1] = k end
    end
    table.sort(keys)
    self.db.pvpDiag = { t = time(), keys = table.concat(keys, ","), unitRank = tostring(call(UnitPVPRank, "player")), honorLevel = tostring(call(UnitHonorLevel, "player")),
      honor = tostring(call(UnitHonor, "player")) .. "/" .. tostring(call(UnitHonorMax, "player")),
      life = table.concat({ tostring(p.hk), tostring(p.highest) }, ",") }
  end
  -- Points de rang du rang en cours (comme le panneau JcJ du jeu : « 360 / 1050 ») et total de la saison
  local cur, max = num(call(UnitHonor, "player")), num(call(UnitHonorMax, "player"))
  if cur and max and max > 0 then
    p.rankCur, p.rankMax = cur, max
    p.rankPoints = (p.rank > 0 and ns.PVP_RANK_POINTS[p.rank] or 0) + cur
  end
  p.currencies = pvpCurrencies()
  -- Points de rang : monnaie dont le nom contient « rang »
  for _, c in ipairs(p.currencies) do
    local low = c.name:lower()
    if (low:find("rang", 1, true) or low:find("rank", 1, true)) and not p.rankCur then p.rankPoints = c.qty end
    if (low:find("honneur", 1, true) or low:find("honor", 1, true)) and not low:find("marque", 1, true) and not low:find("mark", 1, true) then p.honor = c.qty end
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
