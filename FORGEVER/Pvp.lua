local ADDON, ns = ...

-- JcJ de WoW Forever : rang, points de rang, victoires honorables, monnaies (honneur, marques),
-- réputations des champs de bataille et récompenses débloquées par rang.
-- Paliers des rangs et récompenses : annonce Blizzard « PvP » de WoW Forever, guide JcJ Wowhead (16/12/2026) et
-- courbe n° 103650 des tables du jeu (faction 2800, wago.tools, build 1.60.1.71542 : 750, 900… 3 000 par rang).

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
  { "Îles des Sombrelances", 2798, 2799 }, -- (Raiders sombrelances, Corps expéditionnaire de Theramore : Faction.db2)
}
-- Titres français des rangs (Horde, Alliance)
local TITLES_H = { "Éclaireur", "Grunt", "Sergent", "Sergent-chef", "Adjudant", "Garde de pierre", "Garde de sang",
  "Légionnaire", "Centurion", "Champion", "Lieutenant-général", "Général", "Seigneur de guerre", "Grand seigneur de guerre" }
local TITLES_A = { "Soldat", "Caporal", "Sergent", "Sergent-chef", "Sergent-major", "Chevalier", "Chevalier-lieutenant",
  "Chevalier-capitaine", "Chevalier-champion", "Lieutenant-commandant", "Commandant", "Maréchal", "Grand maréchal", "Connétable" }
-- Textes du jeu utilisables tels quels : le jeu et l'addon parlent la même langue
local function sameLang()
  local l = GetLocale and GetLocale()
  return (ns.LANG == "fr" and l == "frFR") or (ns.LANG == "en" and (l == "enUS" or l == "enGB"))
end
-- Titre d'un rang : celui du jeu (mêmes textes que son panneau JcJ, PVP_RANK_5_0 = rang 1 de la Horde), sinon la table.
-- mine : ton personnage (titre au féminin s'il existe)
function ns:PvPRankTitle(r, horde, mine)
  if not (r and r > 0) then return nil end
  if GetText and sameLang() then
    local sex = mine and UnitSex and UnitSex("player") or nil
    local ok, t = pcall(GetText, "PVP_RANK_" .. (r + 4) .. "_" .. (horde and 0 or 1), sex)
    if ok and ns.isStr(t) and t ~= "" and not t:find("PVP_RANK", 1, true) then return t end
  end
  return (horde and TITLES_H or TITLES_A)[r]
end

-- Dessins du panneau « Honneur et rangs » du jeu (Camelot/PVPRankFrame.lua) : insignes des 14 rangs, anneau, médaillon
local ART = "UI-Character-Info-Honor-"
-- Nom précédé de son grade, comme le jeu l'affiche (« Garde de pierre Drakotan ») ; le nom seul sans rang (demandé le 18/12/2026)
function ns:PvPRankedName(name, rank, horde)
  local short = ns.ShortName and ns.ShortName(name) or name
  local t = ns.isNum(rank) and rank > 0 and self:PvPRankTitle(rank, horde) or nil
  return t and (ns.Tr(t) .. " " .. short) or short
end
function ns.PvPArt(tex, name)
  local get = C_Texture and C_Texture.GetAtlasInfo
  local ok, has = false, nil
  if get and tex.SetAtlas then ok, has = pcall(get, ART .. name) end
  if not (ok and has) then return false end
  return (pcall(tex.SetAtlas, tex, ART .. name))
end
-- Dessins du jeu que l'interface de Forever n'utilise pas elle-même : le client les trouve par leur nom (relevé en jeu le
-- 11/12/2026, db.gameArt). Par prudence, à défaut du nom, le même dessin est pris dans son fichier ; sinon il reste caché, et
-- la page se débrouille sans lui. { fichier, sa taille, sa découpe en pixels }
local FRONT, BOARD, MEDALS = "Interface\\PVPFrame\\ScoreboardBackgroundWarfronts", "Interface\\PVPFrame\\Scoreboard", "Interface\\Challenges\\ChallengeModeMedals"
local SHEETS = {
  ["scoreboard-background-warfronts-horde"] = { FRONT .. "Horde", 1024, 1024, 1, 1023, 1, 603 },
  ["scoreboard-background-warfronts-alliance"] = { FRONT .. "Alliance", 1024, 1024, 1, 1023, 1, 603 },
  ["scoreboard-horde-header"] = { BOARD, 1024, 2048, 1, 416, 467, 586 },
  ["scoreboard-alliance-header"] = { BOARD, 1024, 2048, 609, 908, 588, 722 },
  ["scoreboard-charactermodels-shadow"] = { BOARD, 1024, 2048, 736, 901, 467, 529 },
  ["challenges-medal-gold"] = { MEDALS, 512, 512, 223, 443, 1, 221 },
  ["challenges-medal-silver"] = { MEDALS, 512, 512, 1, 221, 223, 443 },
  ["challenges-medal-bronze"] = { MEDALS, 512, 512, 1, 221, 1, 221 },
}
-- ns.db.gameArt : ce que le client a répondu, dessin par dessin (relu dans la sauvegarde, jamais montré)
-- (les dessins employés ailleurs, et quelques-uns qui pourraient l'être, sont vérifiés en même temps)
local OTHERS = { "UI-HUD-UnitFrame-Target-PortraitOn-Boss-Rare-Star", "UI-HUD-ActionBar-IconFrame", "UI-PetMad", "UI-PetNeutral", "UI-LFG-ReadyMark",
  "bags-greenarrow", "dressingroom-background-hunter", "pvpqueue-bg-horde", "pvpqueue-bg-alliance", "honorsystem-prestige-laurel" }
local function noteArt(name, how)
  if not ns.db then return end
  if not ns.db.gameArt then
    ns.db.gameArt = {}
    local get = C_Texture and C_Texture.GetAtlasInfo
    for _, n in ipairs(get and OTHERS or {}) do
      local ok, has = pcall(get, n)
      ns.db.gameArt[n] = ok and has and "nom" or "absent"
    end
  end
  ns.db.gameArt[name] = how
end
function ns.GameArt(tex, name)
  local get = C_Texture and C_Texture.GetAtlasInfo
  local ok, has = false, nil
  if get and tex.SetAtlas then ok, has = pcall(get, name) end
  local done = (ok and has and pcall(tex.SetAtlas, tex, name)) and "nom" or nil
  local s = not done and SHEETS[name]
  if s then
    local read, found = pcall(tex.SetTexture, tex, s[1])
    if read and found == true then
      tex:SetTexCoord(s[4] / s[2], s[5] / s[2], s[6] / s[3], s[7] / s[3])
      done = "fichier"
    else tex:SetTexture(nil) end
  end
  noteArt(name, done or "absent")
  tex:SetShown(done ~= nil)
  return done ~= nil
end

-- Insigne d'un rang (0 : emblème du camp) ; sinon l'ancien petit insigne du jeu
function ns.PvPBadge(tex, rank, horde)
  rank = math.max(0, math.min(14, math.floor(ns.isNum(rank) and rank or 0)))
  if ns.PvPArt(tex, "Icon-" .. (rank > 0 and rank or (horde and "Horde" or "Alliance"))) then return true end
  tex:SetTexture(rank > 0 and string.format("Interface\\PvPRankBadges\\PvPRank%02d", rank) or ("Interface\\Icons\\INV_BannerPVP_0" .. (horde and "1" or "2")))
  tex:SetTexCoord(0, 1, 0, 1)
  return false
end

-- Récompenses d'un rang : { icon, text }, celles du jeu (textes dans sa langue), sinon la table
local REWARD_ICONS = { "INV_Shirt_GuildTabard_01", "INV_Jewelry_TrinketPVP_02", "INV_Misc_Cape_20", "INV_Jewelry_Necklace_17", "INV_Potion_54",
  "INV_Shirt_GuildTabard_01", "INV_BannerPVP_01", "INV_Bracer_13", "INV_Boots_Plate_04", "INV_Gauntlets_29", "Ability_Mount_WhiteDireWolf",
  "INV_Shoulder_29", "INV_Chest_Plate16", "INV_Sword_39" }
function ns:PvPRewards(r)
  local out, icon = {}, nil
  local MF = C_MajorFactions
  local ok, L = false, nil
  if MF and MF.GetRenownRewardsForLevel then ok, L = pcall(MF.GetRenownRewardsForLevel, ns.PVP_RANK_FACTION, r) end
  for _, x in ipairs(ok and type(L) == "table" and L or {}) do
    local t = ns.isStr(x.description) and x.description ~= "" and x.description or (ns.isStr(x.name) and x.name ~= "" and x.name) or nil
    icon = icon or x.icon
    if t and sameLang() then out[#out + 1] = { icon = x.icon, text = t, order = ns.isNum(x.uiOrder) and x.uiOrder or 0 } end
  end
  table.sort(out, function(a, b) return a.order < b.order end)
  if #out == 0 and ns.PVP_RANK_REWARDS[r] then
    out[1] = { icon = icon or "Interface\\Icons\\" .. REWARD_ICONS[r], text = ns.PVP_RANK_REWARDS[r] }
  end
  return out
end

-- Pièces JcJ soumises à un rang et meilleures que ce que tu portes, par rang puis par gain : { d, gain, pct, rank }
function ns:PvPGear()
  local idx, key = self:RankIndex(), self:GetProfileKey()
  local c = self._pvpGear
  if c and c.gen == self.valGen and c.idx == idx and c.key == key then return c.list end
  local list, worn = {}, {}
  for _, l in pairs(self:Equipped().links) do local id = ns.GetItemID(l); if id then worn[id] = true end end
  for _, items in pairs(idx.byLoc) do
    for _, d in ipairs(items) do
      local need = self:PvPRankRequired(d)
      if need > 0 and not worn[d.id] then
        local gain, pct = self:UpgradeGain("wfo:" .. d.id, key)
        if gain and gain > 0.05 then list[#list + 1] = { d = d, gain = gain, pct = pct, rank = need } end
      end
    end
  end
  table.sort(list, function(a, b)
    if a.rank ~= b.rank then return a.rank < b.rank end
    if a.gain ~= b.gain then return a.gain > b.gain end
    return a.d.id < b.d.id
  end)
  self._pvpGear = { gen = self.valGen, idx = idx, key = key, list = list }
  return list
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

-- Plafond d'honneur : celui que donne le jeu, sinon 25 000 (CurrencyTypes.db2 n° 1792 « Honor Points », MaxQty 25000,
-- build 1.60.1.71542 ; relevé aussi en jeu par le joueur le 18/12/2026 ; le guide Icy Veins dit 15 000, dépassé)
ns.HONOR_CAP = 25000
function ns:PvPInfo()
  local p = { rank = self:PvPRank() }
  local fac = UnitFactionGroup and call(UnitFactionGroup, "player")
  p.horde = fac == "Horde"
  p.rankName = self:PvPRankTitle(p.rank, p.horde, true)
  -- Saison en cours et temps avant sa fin (0 : pas annoncée)
  p.season = num(call(GetCurrentArenaSeason))
  p.seasonLeft = num(C_SeasonInfo and call(C_SeasonInfo.GetTimeUntilCurrentPVPSeasonEnd))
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
    if isHonor(c.name) then p.honor, p.honorMax = c.qty, (c.max and c.max > 0) and c.max or nil end
  end
  p.honorMax = p.honorMax or ns.HONOR_CAP
  p.reps = {}
  for _, r in ipairs(BG_REPS) do
    local id = p.horde and r[2] or r[3]
    local st = self.FactionStanding and self:FactionStanding(id)
    p.reps[#p.reps + 1] = { name = r[1], id = id, standing = st, label = st and REP[st] }
  end
  return p
end

---------------------------------------------------------------------------
-- Classement JcJ de la guilde
---------------------------------------------------------------------------
-- Fin de la semaine (remise à zéro du jeu), arrondie à l'heure : la même pour toute la guilde ; nil si le jeu ne la dit pas
local function weekEnd()
  local s = C_DateAndTime and num(call(C_DateAndTime.GetSecondsUntilWeeklyReset))
  if not (s and s > 0 and s <= 7 * 86400 + 3600) then return nil end
  return math.floor((time() + s) / 3600 + 0.5) * 3600
end
-- Ce que ta fiche de guilde dit de ton JcJ : « points de rang.gagnés cette semaine.victoires.honneur.fin de la semaine »
-- (vide : pas encore lu). Les points du début de la semaine sont gardés dans la fiche du personnage (rec.pvpBase).
function ns:PvPShare(rec)
  local info, e = self:PvPProgression(), weekEnd()
  local pts, gain = nil, nil
  if info then pts = math.floor(self:PvPRankTotal(self:PvPRank()) + (num(info.renownReputationEarned) or 0)) end
  if pts and e then
    local b = type(rec.pvpBase) == "table" and ns.isNum(rec.pvpBase.e) and ns.isNum(rec.pvpBase.p) and rec.pvpBase or nil
    local season = num(call(GetCurrentArenaSeason)) or 0
    -- Moins de points que la dernière fois dans la même saison : le jeu n'a pas fini de charger, on ne compte pas
    if not (b and b.s == season and pts < (b.l or 0)) then
      if not b or b.s ~= season or math.abs(b.e - e) > 7200 then b = { e = e, p = pts, s = season }; rec.pvpBase = b end
      b.l = pts
      gain = pts - b.p
    end
  end
  local hk, honor = call(GetPVPThisWeekStats)
  return string.format("%s.%s.%.0f.%.0f.%.0f", pts and string.format("%.0f", pts) or "", gain and string.format("%.0f", gain) or "",
    math.max(0, num(hk) or 0), math.max(0, num(honor) or 0), e or 0)
end
---------------------------------------------------------------------------
-- Appel aux armes : le champ de bataille à l'honneur, un autre chaque semaine (demandé le 11/12/2026).
-- Le jeu d'abord : sa liste des champs de bataille (C_PvP.GetBattlegroundInfo, isHoliday), puis son agenda, dont
-- l'événement porte le numéro de la fête. S'il ne dit rien, la ronde de ses tables (Holidays.db2 1840 à 1842, build
-- 1.60.1.71309) : trois semaines qui se répètent depuis le mardi 21/04/2026.
---------------------------------------------------------------------------
local WEEK, CALL_START = 7 * 86400, 1776758400 -- (21/04/2026 08:00 UTC)
local CALLS = {
  -- (map : numéro d'instance, BattlemasterListXMap.db2)
  { bg = 1157, day = 1840, map = 2997, fr = "Îles des Sombrelances", en = "Darkspear Islands", icon = 462827 },
  { bg = 3, day = 1841, map = 529, fr = "Bassin Arathi", en = "Arathi Basin", icon = "Interface\\Icons\\INV_Jewelry_Amulet_07" },
  { bg = 2, day = 1842, map = 489, fr = "Goulet des Chanteguerres", en = "Warsong Gulch", icon = "Interface\\Icons\\INV_Misc_Rune_07" },
}
local function callBy(field, v) for i, c in ipairs(CALLS) do if c[field] == v then return i end end end
-- Liste des champs de bataille du jeu : le nom de chacun, dans sa langue, et celui de la semaine s'il le dit
local function callFromList()
  local names, now = {}, nil
  local get = C_PvP and C_PvP.GetBattlegroundInfo
  for i = 1, 20 do
    local x = call(get, i)
    if type(x) ~= "table" then break end
    local k = callBy("bg", num(x.battlegroundID))
    if k then
      if sameLang() and ns.isStr(x.name) and x.name ~= "" then names[k] = x.name end
      if not (issecretvalue and issecretvalue(x.isHoliday)) and x.isHoliday == true then now = now or k end
    end
  end
  return now, names
end
-- Agenda du jeu, aujourd'hui : le jour où l'un finit, l'autre commence (les heures départagent). Pendant un boss, le jeu
-- cache ses réponses aux addons (GetDayEvent : SecretInChatMessagingLockdown) : num les écarte, et la ronde prend le relais.
local function callFromCalendar()
  local K = C_Calendar
  local today, month = call(C_DateAndTime and C_DateAndTime.GetCurrentCalendarTime), call(K and K.GetMonthInfo, 0)
  if not (type(today) == "table" and type(month) == "table" and num(today.year) and num(month.year)) then return nil end
  local function at(t)
    if type(t) ~= "table" then return nil end
    local y, m, d, h, n = num(t.year), num(t.month), num(t.monthDay), num(t.hour), num(t.minute)
    return y and m and d and h and time({ year = y, month = m, day = d, hour = h, min = n or 0 }) or nil
  end
  if not (num(today.month) and num(month.month) and num(today.monthDay)) then return nil end
  local off, here = (today.year - month.year) * 12 + today.month - month.month, at(today)
  for i = 1, num(call(K.GetNumDayEvents, off, today.monthDay)) or 0 do
    local x = call(K.GetDayEvent, off, today.monthDay, i)
    local id = type(x) == "table" and x.eventID
    local k = (ns.isNum(id) or ns.isStr(id)) and callBy("day", tonumber(id))
    local from, to = k and at(x.startTime), k and at(x.endTime)
    if k and here and from and to and here >= from and here < to and to - from < 10 * 86400 then return k, to - here end
  end
end
-- → { name, icon, left (secondes qui restent), next = les deux suivants, dans l'ordre }
function ns:CallToArms()
  local now, names = callFromList()
  local k, rest = callFromCalendar()
  local reset = num(call(C_DateAndTime and C_DateAndTime.GetSecondsUntilWeeklyReset))
  if reset and (reset <= 0 or reset > WEEK) then reset = nil end
  if not (now or k) then
    local t = GetServerTime and num(GetServerTime()) or time()
    -- (la remise à zéro tombe le mardi ou le mercredi selon la région : au plus près du mardi de la table)
    local n = reset and math.floor((t + reset - CALL_START) / WEEK + 0.5) - 1 or math.floor((t - CALL_START) / WEEK)
    k = n % 3 + 1
  elseif now and now ~= k then k, rest = now, nil end
  local function one(i) local c = CALLS[(i - 1) % 3 + 1]; return { name = names[(i - 1) % 3 + 1] or (ns.LANG == "en" and c.en or c.fr), icon = c.icon, map = c.map } end
  local c = one(k)
  c.left, c.next = rest or reset, { one(k + 1), one(k + 2) }
  return c
end

-- Lecture : { points, gain, hk, honor } ; gain, hk et honor : nil si cette semaine est déjà finie. nil : texte illisible
function ns.ParsePvPShare(s)
  if not ns.isStr(s) or #s > 48 then return nil end
  local p, g, hk, ho, e = s:match("^(%d*)%.(%d*)%.(%d+)%.(%d+)%.(%d+)$")
  p, g, hk, ho, e = tonumber(p), tonumber(g), tonumber(hk), tonumber(ho), tonumber(e)
  if not e or (p or 0) > 1e6 or (g or 0) > (p or 0) or hk > 1e5 or ho > 1e8 or e > 4e9 then return nil end
  local now = time()
  local fresh = e > now and e - now <= 8 * 86400
  return { points = p, gain = fresh and g or nil, hk = fresh and hk or nil, honor = fresh and ho or nil }
end

-- Les membres qui ont l'addon, du plus haut au plus bas : points de rang, puis victoires. Fiche sans points (version
-- d'avant) : placée au début de son rang (known = false). up : places gagnées depuis le début de la semaine.
-- unsure : des victoires, mais aucun rang reçu. Une version d'avant l'envoie parfois avant que le jeu l'ait chargé : la page
-- montre alors les victoires, sans prétendre « sans rang ».
local function byPoints(field)
  return function(a, b)
    if a[field] ~= b[field] then return a[field] > b[field] end
    if a.hk ~= b.hk then return a.hk > b.hk end
    return a.name < b.name
  end
end
function ns:GuildPvP()
  local out = {}
  if not (self.GuildKey and self.GuildKey()) then return out end
  local mine, myRec = self.GuildMe and self.GuildMe(), nil
  for name, m in pairs(self.GuildMembersAndMe and self:GuildMembersAndMe() or {}) do
    local pvp, share = m.pvp, m.pvpw
    if name == mine and self.MyChars then
      -- (toi : lu dans le jeu, sans attendre le prochain envoi)
      myRec = self:MyChars()[name]
      if myRec and self._MyPvP then pvp, share = self._MyPvP(), self:PvPShare(myRec) end
    end
    local hk, rank = (ns.isStr(pvp) and pvp or ""):match("^(%d+)%.(%d+)$")
    if hk then
      local r, w = math.min(14, tonumber(rank) or 0), ns.ParsePvPShare(share) or {}
      local base = self:PvPRankTotal(r)
      -- (des points qui ne vont pas avec le rang : le rang seul compte)
      local top = r < 14 and self:PvPRankTotal(r + 1) or math.huge
      local known = w.points ~= nil and w.points >= base and w.points <= top
      local pts = known and w.points or base
      hk = tonumber(hk) or 0
      out[#out + 1] = { name = name, me = name == mine, hk = hk, rank = r, class = m.class, rec = m, known = known, points = pts, unsure = r == 0 and not known and hk > 0,
        gain = known and w.gain or nil, wHK = w.hk, wHonor = w.honor, start = pts - (known and w.gain or 0) }
    end
  end
  table.sort(out, byPoints("start"))
  for i, x in ipairs(out) do x.was = i end
  table.sort(out, byPoints("points"))
  for i, x in ipairs(out) do x.place = i; x.up = x.was - i end
  return out
end
-- Trophées : celui qui tient chacun en ce moment (who = nil : personne encore)
function ns:PvPTrophies(list)
  local T = { { key = "gain", field = "gain" }, { key = "kills", field = "wHK" }, { key = "life", field = "hk" }, { key = "climb", field = "up" } }
  for _, t in ipairs(T) do
    for _, x in ipairs(list) do
      local v = x[t.field]
      if v and v > 0 and v > (t.value or 0) then t.who, t.value = x, v end
    end
  end
  return T
end
-- Des points ou des victoires gagnés, ou un champ de bataille quitté : la guilde le saura (regroupé, Guild.lua)
local ev = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_PVP_KILLS_CHANGED", "UPDATE_FACTION", "MAJOR_FACTION_RENOWN_LEVEL_CHANGED", "PLAYER_ENTERING_WORLD" }) do pcall(ev.RegisterEvent, ev, e) end
ev:SetScript("OnEvent", function() if ns.db and ns.PvPChanged then ns:PvPChanged() end end)

---------------------------------------------------------------------------
do -- (variables à part : rien ne se mêle au reste du fichier)
-- Champs de bataille (demandé le 18/12/2026) : chaque partie est notée (durée, victoire, honneur et points de rang
-- gagnés) pour savoir lequel rapporte le plus à l'heure. Option « Noter chaque champ de bataille » (Réglages ›
-- Donjons), éteinte au départ. Lecture seule : rien n'est cliqué ni écrit à ta place, aucun message.
-- Honneur : la monnaie du jeu, sinon l'honneur du jour (GetPVPSessionStats) ; points de rang : faction n° 2800
-- (ns:PvPProgression). Vainqueur : GetBattlefieldWinner (0 = Horde, 1 = Alliance).

local function num(v) return type(v) == "number" and v or nil end
-- (Lua 5.1 du jeu : ni table.pack ni table.unpack)
local function after(ok, ...) if not ok then return nil end return ... end
local function call(f, ...)
  if type(f) ~= "function" then return nil end
  return after(pcall(f, ...))
end

local PTS_WIN, PTS_LOSS = 150, 35 -- points de rang d'une partie (voir ns:BGStats)
local MIN_GAME = 60   -- secondes : en dessous, ce n'était pas une partie (sortie aussitôt entré)
local KEEP_LAST = 20  -- dernières parties gardées en détail

-- Honneur et points de rang du moment ; nil si le jeu ne les donne pas encore
local function honorNow()
  local p = ns.PvPInfo and select(2, pcall(ns.PvPInfo, ns))
  if type(p) == "table" and num(p.honor) then return p.honor, "c" end
  local _, h = call(GetPVPSessionStats)
  if num(h) then return h, "s" end
  return nil
end
local function pointsNow()
  local info = ns.PvPProgression and ns:PvPProgression()
  if not info then return nil end
  return (ns:PvPRankTotal(ns:PvPRank()) or 0) + (num(info.renownReputationEarned) or 0)
end

-- Marques (monnaies JcJ qui ne sont ni l'honneur ni le rang) et réputation des champs de bataille, en points bruts
local function marksNow()
  local p = ns.PvPInfo and select(2, pcall(ns.PvPInfo, ns))
  if type(p) ~= "table" then return nil, nil end
  local marks
  for _, c in ipairs(p.currencies or {}) do
    local low = c.name:lower()
    -- (« Marque d'honneur du goulet » est une marque : seul l'honneur lui-même est écarté, avec les points de rang)
    if not (isHonor(c.name) or low:find("rang", 1, true) or low:find("rank", 1, true)) then
      marks = (marks or 0) + (num(c.qty) or 0)
    end
  end
  local rep
  for _, r in ipairs(p.reps or {}) do
    local d = C_Reputation and call(C_Reputation.GetFactionDataByID, r.id)
    if type(d) == "table" and num(d.currentStanding) then rep = (rep or 0) + d.currentStanding end
  end
  return marks, rep
end

local function store()
  if not (ns.db and ns.charKey) then return nil end
  ns.db.bgStats = ns.db.bgStats or {}
  local s = ns.db.bgStats[ns.charKey]
  if type(s) ~= "table" then s = { maps = {}, last = {} }; ns.db.bgStats[ns.charKey] = s end
  s.maps, s.last, s.days, s.wait = s.maps or {}, s.last or {}, s.days or {}, s.wait or {}
  s.callMaps = s.callMaps or {} -- (parties jouées pendant l'appel aux armes : récompenses différentes, comptées à part)
  return s
end

local cur = nil -- partie en cours : { map, name, t0, h0, hk, p0, done, won, me }

-- Ta ligne du tableau des scores (C_PvP.GetScoreInfo) : coups fatals, victoires honorables, morts, dégâts, soins
local function sv(v) if v == nil or (issecretvalue and issecretvalue(v)) then return nil end return v end
local function myScore()
  local get, me = C_PvP and C_PvP.GetScoreInfo, call(UnitName, "player")
  if not (get and ns.isStr(me)) then return nil end
  for i = 1, num(call(GetNumBattlefieldScores)) or 0 do
    local sc = call(get, i)
    local nm = type(sc) == "table" and sv(sc.name)
    if ns.isStr(nm) and nm:match("^[^%-]+") == me then
      return { kb = num(sv(sc.killingBlows)), hk = num(sv(sc.honorableKills)), deaths = num(sv(sc.deaths)),
        dmg = num(sv(sc.damageDone)), heal = num(sv(sc.healingDone)) }
    end
  end
end
local SCORE_KEYS = { "kb", "hk", "deaths", "dmg", "heal" }

local function inBattleground()
  local name, kind, _, _, _, _, _, map = call(GetInstanceInfo)
  if kind == "pvp" then return true, num(map) or 0, name end
  return false
end

local function finish(now)
  local c = cur
  cur = nil
  if not c then return end
  local t1 = c.done or now
  local sec = t1 - c.t0
  if sec < MIN_GAME then return end
  local h1, hk = honorNow()
  local p1 = pointsNow()
  -- (honneur lu de deux façons différentes, ou remis à zéro entre-temps : pas compté plutôt que faux)
  local honor = (c.h0 and h1 and hk == c.hk and h1 >= c.h0) and (h1 - c.h0) or nil
  local pts = (c.p0 and p1 and p1 >= c.p0) and (p1 - c.p0) or nil
  local mk1, rp1 = marksNow()
  local marks = (c.m0 and mk1 and mk1 >= c.m0) and (mk1 - c.m0) or nil
  local rep = (c.r0 and rp1 and rp1 >= c.r0) and (rp1 - c.r0) or nil
  local s = store()
  if not s then return end
  local bucket = c.call and s.callMaps or s.maps
  local m = bucket[c.map]
  if type(m) ~= "table" then m = { n = 0, w = 0, sec = 0, honor = 0, hn = 0, pts = 0, pn = 0 }; bucket[c.map] = m end
  m.name = c.name or m.name
  m.n, m.sec = m.n + 1, m.sec + sec
  if c.won then m.w = m.w + 1 end
  -- (temps et gains comptés seulement sur les parties où le gain a pu être lu)
  if honor then m.honor, m.hn, m.hsec = m.honor + honor, m.hn + 1, (m.hsec or 0) + sec end
  if pts then m.pts, m.pn, m.psec = m.pts + pts, m.pn + 1, (m.psec or 0) + sec end
  if marks then m.marks, m.mn = (m.marks or 0) + marks, (m.mn or 0) + 1 end
  if rep then m.rep, m.rn, m.rsec = (m.rep or 0) + rep, (m.rn or 0) + 1, (m.rsec or 0) + sec end
  -- Tes chiffres de la partie : totaux (moyennes sur la page) et records
  local me = c.me
  if me then
    s.tot = s.tot or { n = 0 }
    s.best = s.best or {}
    s.tot.n = s.tot.n + 1
    for _, k in ipairs(SCORE_KEYS) do
      local v = me[k]
      if v then
        s.tot[k] = (s.tot[k] or 0) + v
        if k ~= "deaths" and v > 0 and (not s.best[k] or v > s.best[k].v) then s.best[k] = { v = v, map = c.name, t = time() } end
      end
    end
  end
  -- Parties du jour (gardées deux semaines) : aujourd'hui et cette semaine sur la page
  local day = date("%Y-%m-%d")
  local d = s.days[day] or { n = 0, w = 0, honor = 0 }
  d.n, d.w, d.honor = d.n + 1, d.w + (c.won and 1 or 0), d.honor + (honor or 0)
  s.days[day] = d
  local old = date("%Y-%m-%d", time() - 14 * 86400)
  for k in pairs(s.days) do if k < old then s.days[k] = nil end end
  table.insert(s.last, 1, { map = c.map, t = time(), sec = math.floor(sec + 0.5), won = c.won, call = c.call, honor = honor, pts = pts, marks = marks, rep = rep,
    kb = me and me.kb, hk = me and me.hk, deaths = me and me.deaths, dmg = me and me.dmg, heal = me and me.heal })
  while #s.last > KEEP_LAST do table.remove(s.last) end
  if ns.RefreshHub then pcall(ns.RefreshHub, ns, "pvp") end
end

local function look()
  if not (ns.ConfortOn and ns:ConfortOn("bgStats")) then cur = nil return end
  local now = GetTime and GetTime() or 0
  local inside, map, name = inBattleground()
  if inside then
    if cur and cur.map ~= map then finish(now) end
    if not cur then
      local h0, hk = honorNow()
      local m0, r0 = marksNow()
      -- Appel aux armes : plus d'honneur et de réputation, mêmes points de rang (guide JcJ Wowhead du 16/12/2026)
      local ca = ns.CallToArms and select(2, pcall(ns.CallToArms, ns))
      cur = { map = map, name = name, t0 = now, h0 = h0, hk = hk, p0 = pointsNow(), m0 = m0, r0 = r0,
        call = type(ca) == "table" and ca.map == map or nil }
    end
  elseif cur then
    finish(now)
  end
end

-- Fin de la partie : vainqueur connu, le temps d'attente avant de sortir n'est plus compté
local function over()
  if not cur or cur.done then return end
  cur.me = myScore() or cur.me
  local w = call(GetBattlefieldWinner)
  if not num(w) then return end
  local fac = call(UnitFactionGroup, "player")
  cur.won = (w == 0 and fac == "Horde") or (w == 1 and fac == "Alliance")
  cur.done = GetTime and GetTime() or nil
end

-- File d'attente (18/12/2026 : « le timer est indiqué en VO mais sans temps ») : le temps passé en file, noté pour chaque
-- champ de bataille quand la place est proposée. Le jeu : GetBattlefieldStatus, GetBattlefieldTimeWaited (millisecondes),
-- GetBattlefieldEstimatedWaitTime (millisecondes, 0 : il ne sait pas)
local queued = {} -- [case de file] = { name, t }
local function queues()
  local out = {}
  for i = 1, num(call(GetMaxBattlefieldID)) or 0 do
    local status, name = call(GetBattlefieldStatus, i)
    if status == "queued" and ns.isStr(name) and name ~= "" then
      local waited, est = num(call(GetBattlefieldTimeWaited, i)), num(call(GetBattlefieldEstimatedWaitTime, i))
      out[#out + 1] = { i = i, name = name, waited = waited and waited / 1000 or nil, est = est and est > 0 and est / 1000 or nil }
    end
  end
  return out
end
local function readQueues()
  if not (ns.ConfortOn and ns:ConfortOn("bgStats")) then queued = {} return end
  for i = 1, num(call(GetMaxBattlefieldID)) or 0 do
    local status, name = call(GetBattlefieldStatus, i)
    if status == "queued" and ns.isStr(name) then
      queued[i] = queued[i] or { name = name, t = time() }
    elseif status == "confirm" and queued[i] then
      local q, waited = queued[i], num(call(GetBattlefieldTimeWaited, i))
      local sec = waited and waited / 1000 or (time() - q.t)
      queued[i] = nil
      local st = store()
      if st and sec >= 0 and sec < 6 * 3600 then
        local w = st.wait[q.name] or { n = 0, sec = 0 }
        w.n, w.sec = w.n + 1, w.sec + sec
        st.wait[q.name] = w
      end
    elseif status ~= "queued" then queued[i] = nil end
  end
end

-- Quête de la semaine (« Appel aux armes ») : cherchée dans ton journal par son nom, son numéro gardé une fois vue ; son
-- honneur compte dans le champ de bataille de la semaine. Rien n'est accepté ni rendu à ta place.
local WEEKLY_WORDS = { "appel aux armes", "call to arms" }
local function weeklyStore() local st = store(); if st then st.weekly = type(st.weekly) == "table" and st.weekly or {} end return st and st.weekly end
function ns:BGWeekly()
  if not (ns.ConfortOn and ns:ConfortOn("bgStats") and ns:ConfortOn("bgWeekly")) then return nil end
  local w = weeklyStore()
  if not w then return nil end
  local Q = C_QuestLog
  local out = { bg = ns.CallToArms and ns:CallToArms().name }
  for i = 1, num(Q and call(Q.GetNumQuestLogEntries)) or 0 do
    local info = call(Q.GetInfo, i)
    local title = type(info) == "table" and not info.isHeader and ns.isStr(info.title) and info.title:lower()
    if title then
      for _, word in ipairs(WEEKLY_WORDS) do
        if title:find(word, 1, true) and num(info.questID) then
          out.qid, out.title, out.taken = info.questID, info.title, true
          out.ready = call(Q.IsComplete, info.questID) == true
          local h = num(call(GetQuestLogRewardHonor, info.questID))
          if h and h > 0 then out.honor = h end
          w.qid, w.title, w.honor, w.week = info.questID, info.title, out.honor or w.honor, ns.WeekKey and ns.WeekKey() or w.week
        end
      end
    end
  end
  if not out.taken and num(w.qid) then
    out.qid, out.title, out.honor = w.qid, w.title, w.honor
    out.done = Q and call(Q.IsQuestFlaggedCompleted, w.qid) == true
  end
  return out
end
-- Quêtes « Field of Honor » (« Season's Journey ») : une par semaine de la saison, niveau 60, chez Wizzik Dustfizz à
-- Gadgetzan, 300 d'honneur et 500 (semaines 1 à 3) ou 750 points de rang ; une semaine manquée se rattrape (guide JcJ
-- Wowhead du 16/12/2026, guide JcJ Icy Veins).
-- Reconnues dans ton journal par leur nom ; leur numéro est gardé une fois vues, pour savoir lesquelles sont faites.
local FOH_WORDS = { "field of honor", "champ d'honneur", "champs d'honneur" }
function ns:FieldOfHonor()
  if not (ns.ConfortOn and ns:ConfortOn("bgStats") and ns:ConfortOn("bgWeekly")) then return nil end
  local st = store()
  if not st then return nil end
  st.foh = type(st.foh) == "table" and st.foh or {}
  local Q = C_QuestLog
  local out = { list = {} }
  for i = 1, num(Q and call(Q.GetNumQuestLogEntries)) or 0 do
    local info = call(Q.GetInfo, i)
    local title = type(info) == "table" and not info.isHeader and ns.isStr(info.title) and info.title
    if title and num(info.questID) then
      for _, word in ipairs(FOH_WORDS) do
        if title:lower():find(word, 1, true) then
          st.foh[info.questID] = title
          out.list[#out.list + 1] = { qid = info.questID, title = title, ready = call(Q.IsComplete, info.questID) == true }
          break
        end
      end
    end
  end
  out.done = 0
  for qid in pairs(st.foh) do if Q and call(Q.IsQuestFlaggedCompleted, qid) == true then out.done = out.done + 1 end end
  return out
end
-- Rappels à l'écran (jamais dans la discussion) : prête à rendre ; ou, en entrant dans le champ de bataille de la
-- semaine, pas prise
local wasReady = false
local function weeklyNotice(entering, bgName)
  local q = ns:BGWeekly()
  if not q then wasReady = false return end
  if q.ready and not wasReady and ns.Notice then ns.Notice(ns.Tr("Quête de la semaine prête à rendre :") .. " " .. (q.title or "")) end
  wasReady = q.ready == true
  if entering and not q.taken and not q.done and q.bg and bgName and bgName:lower() == q.bg:lower() and ns.Notice then
    ns.Notice(ns.Tr("Quête de la semaine pas encore prise :") .. " " .. q.bg)
  end
end

-- Compteur à l'écran (option « Compteur pendant la file et la partie ») : en file, l'attente ; en partie, la durée et
-- les gains depuis l'entrée. Lecture seule, une fois par seconde.
local live, liveTick, liveClosed
local function clock(s)
  s = math.max(0, math.floor(s))
  local h, m = math.floor(s / 3600), math.floor(s % 3600 / 60)
  return h > 0 and string.format("%d:%02d:%02d", h, m, s % 60) or string.format("%d:%02d", m, s % 60)
end
local function plus(v) return v and v > 0 and ("+" .. ns.BigNum(math.floor(v + 0.5))) or "+0" end
local function buildLive()
  local w = ns.ConfortWindow("jcj", 250, 74, 0, function() liveClosed = true; if live then live:Hide() end end, { "TOP", 0, -150 })
  local fs = ns.ConfortText
  w.l1 = fs(w, "regular", 12); w.l1:SetPoint("TOPLEFT", 10, -32); w.l1:SetPoint("TOPRIGHT", -10, -32); w.l1:SetJustifyH("LEFT")
  w.l2 = fs(w, "regular", 12); w.l2:SetPoint("TOPLEFT", 10, -50); w.l2:SetPoint("TOPRIGHT", -10, -50); w.l2:SetJustifyH("LEFT")
  return w
end
local function drawLive()
  local on = ns.ConfortOn and ns:ConfortOn("bgStats") and ns:ConfortOn("bgLive")
  local qs = on and not cur and queues() or {}
  if not on or (not cur and #qs == 0) then
    liveClosed = false; if live then live:Hide() end
    if liveTick then liveTick:Cancel(); liveTick = nil end
    return
  end
  live = live or buildLive()
  if liveClosed then return end
  live:Paint()
  local st = store()
  if cur then
    local now = GetTime and GetTime() or 0
    local h1, hk = honorNow()
    local p1 = pointsNow()
    local mk1, rp1 = marksNow()
    live.title:SetText((cur.name or ns.Tr("Champ de bataille")) .. (cur.call and (" · " .. ns.Tr("appel aux armes")) or ""))
    live.right:SetText(clock((cur.done or now) - cur.t0))
    live.l1:SetText(ns.Tr("Honneur") .. " " .. plus(cur.h0 and h1 and hk == cur.hk and h1 - cur.h0) .. "  ·  " .. ns.Tr("Rang") .. " " .. plus(cur.p0 and p1 and p1 - cur.p0))
    local d = st and st.days[date("%Y-%m-%d")]
    live.l2:SetText(ns.Tr("Marques") .. " " .. plus(cur.m0 and mk1 and mk1 - cur.m0) .. "  ·  " .. ns.Tr("Réputation") .. " " .. plus(cur.r0 and rp1 and rp1 - cur.r0)
      .. (d and ("  ·  " .. string.format(ns.Tr("aujourd'hui %d/%d"), d.w, d.n)) or ""))
  else
    local q = qs[1]
    live.title:SetText(ns.Tr("En file :") .. " " .. q.name)
    live.right:SetText(clock(q.waited or (queued[q.i] and time() - queued[q.i].t) or 0))
    live.l1:SetText(ns.Tr("Attente estimée :") .. " " .. (q.est and ("~" .. math.max(1, math.floor(q.est / 60 + 0.5)) .. " min") or ns.Tr("le jeu ne la donne pas")))
    local w = st and st.wait[q.name]
    live.l2:SetText(w and w.n > 0 and (ns.Tr("Attente moyenne notée :") .. " " .. math.max(1, math.floor(w.sec / w.n / 60 + 0.5)) .. " min") or ns.Tr("Première attente notée pour ce champ de bataille"))
  end
  live:Show()
  if not liveTick then liveTick = C_Timer.NewTicker(1, drawLive) end
end
ns._BGLive = function() drawLive(); return live end -- (tests)

-- Honneur près du plafond (option « Honneur près du plafond ») : un avertissement à l'écran en passant les 90 %, de
-- nouveau seulement après être redescendu en dessous
local capWarned = false
local function honorCapCheck()
  if not (ns.ConfortOn and ns:ConfortOn("honorCap")) then return end
  local p = ns.PvPInfo and select(2, pcall(ns.PvPInfo, ns))
  if type(p) ~= "table" or not (num(p.honor) and num(p.honorMax)) then return end
  local near = p.honor >= p.honorMax * 0.9
  if near and not capWarned and ns.Notice then
    ns.Notice(string.format(ns.Tr("Honneur presque au plafond : %s / %s. Dépense-le, sinon ce que tu gagnes sera perdu."),
      ns.BigNum(p.honor), ns.BigNum(p.honorMax)))
  end
  capWarned = near
end
ns._HonorCapCheck = honorCapCheck -- (tests)
local f = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_ENTERING_WORLD", "ZONE_CHANGED_NEW_AREA", "UPDATE_BATTLEFIELD_STATUS", "PVP_MATCH_COMPLETE", "CURRENCY_DISPLAY_UPDATE",
  "UPDATE_BATTLEFIELD_SCORE", "QUEST_LOG_UPDATE" }) do pcall(f.RegisterEvent, f, e) end
f:SetScript("OnEvent", function(_, event)
  if event == "CURRENCY_DISPLAY_UPDATE" then honorCapCheck() return end
  if event == "QUEST_LOG_UPDATE" then
    if ns.ConfortOn and ns:ConfortOn("bgWeekly") then weeklyNotice(false) end
    return
  end
  if event == "PLAYER_ENTERING_WORLD" or event == "ZONE_CHANGED_NEW_AREA" then
    local was = cur
    look()
    if cur and not was then weeklyNotice(true, cur.name) end
  else
    if event == "UPDATE_BATTLEFIELD_STATUS" then readQueues() end
    if cur then over() end
  end
  drawLive()
end)
if ns.ConfortWhen then ns.ConfortWhen({ "bgStats", "bgLive" }, function() drawLive() end) end

-- Pour la page JcJ : un champ de bataille par ligne, le plus rentable d'abord.
-- { map, name, n, w, winPct, min (durée moyenne), honorH, ptsH (par heure, nil si jamais lu), best = "honor"/"pts" }
function ns:BGStats()
  local s = store()
  local out = {}
  if not s then return out end
  local ca = ns.CallToArms and select(2, pcall(ns.CallToArms, ns))
  local callMap = type(ca) == "table" and ca.map or nil
  for _, src in ipairs({ { s.maps, false }, { s.callMaps or {}, true } }) do
  for map, m in pairs(src[1]) do
    if type(m) == "table" and (m.n or 0) > 0 then
      local x = { map = map, name = m.name or ("n° " .. map), n = m.n, w = m.w or 0, winPct = (m.w or 0) / m.n * 100,
        min = m.sec / m.n / 60, call = src[2] or nil, callWeek = map == callMap or nil }
      if (m.hn or 0) > 0 and (m.hsec or 0) > 0 then x.honorH = m.honor / m.hsec * 3600; x.honorGame = m.honor / m.hn end
      if (m.pn or 0) > 0 and (m.psec or 0) > 0 then x.ptsH = m.pts / m.psec * 3600; x.ptsGame = m.pts / m.pn end
      if (m.mn or 0) > 0 then x.marksGame = m.marks / m.mn end
      if (m.rn or 0) > 0 and (m.rsec or 0) > 0 then x.repH = m.rep / m.rsec * 3600 end
      local wt = s.wait[x.name]
      if type(wt) == "table" and (wt.n or 0) > 0 then x.waitMin = wt.sec / wt.n / 60 end
      x.repGame = (m.rn or 0) > 0 and m.rep / m.rn or nil
      -- Attendu par partie (guide JcJ Wowhead du 16/12/2026, confirmé par une victoire notée à 150 points) : 150 points
      -- de rang par victoire, 35 par défaite, aucun dans la vallée d'Alterac ; 3 marques par victoire, 1 par défaite
      local wr = x.winPct / 100
      x.ptsExp = map == 30 and 0 or wr * PTS_WIN + (1 - wr) * PTS_LOSS
      x.marksExp = wr * 3 + (1 - wr) * 1
      -- Par heure, file comprise : chaque partie compte aussi le temps passé en file avant elle
      local w = (x.waitMin or 0) * 60
      if (m.hn or 0) > 0 and (m.hsec or 0) > 0 then x.honorHQ = m.honor / (m.hsec + w * m.hn) * 3600 end
      if (m.pn or 0) > 0 and (m.psec or 0) > 0 then x.ptsHQ = m.pts / (m.psec + w * m.pn) * 3600 end
      if x.marksGame then x.marksHQ = x.marksGame * 3600 / (m.sec / m.n + w) end
      x.cycleMin = x.min + w / 60
      if x.cycleMin > 0 then x.ptsExpH = x.ptsExp * 60 / x.cycleMin end
      if not x.marksGame then x.marksGame, x.marksGuess = x.marksExp, true end
      out[#out + 1] = x
    end
  end
  end
  -- Ce que rapporte chaque champ de bataille cette semaine : celui de l'appel aux armes avec ses parties d'appel (sans
  -- elles, ses parties ordinaires), les autres avec leurs parties ordinaires
  local callSeen = {}
  for _, x in ipairs(out) do if x.call then callSeen[x.map] = true end end
  for _, x in ipairs(out) do
    if x.callWeek then x.current = x.call or not callSeen[x.map] or nil else x.current = not x.call or nil end
  end
  -- Quête de la semaine pas encore rendue : sa prochaine partie rapporte aussi l'honneur de la quête
  local q = ns.BGWeekly and ns:BGWeekly()
  if q and q.bg and q.honor and not q.done then
    for _, x in ipairs(out) do
      if x.current and x.name:lower() == q.bg:lower() and x.honorGame and x.min > 0 then
        x.weeklyHonor = q.honor
        x.honorH = (x.honorGame + q.honor) / (x.min / 60)
      end
    end
  end
  for _, x in ipairs(out) do
    if x.weeklyHonor and x.cycleMin > 0 then x.honorHQ = (x.honorGame + x.weeklyHonor) * 60 / x.cycleMin end
  end
  table.sort(out, function(a, b)
    if (a.current or false) ~= (b.current or false) then return a.current or false end
    local ah, bh = a.honorHQ or a.honorH or -1, b.honorHQ or b.honorH or -1
    if ah ~= bh then return ah > bh end
    return a.n > b.n
  end)
  local bh, bp
  for _, x in ipairs(out) do
    local hx, px = x.current and (x.honorHQ or x.honorH), x.current and (x.ptsHQ or x.ptsH)
    if hx and (not bh or hx > (bh.honorHQ or bh.honorH)) then bh = x end
    if px and (not bp or px > (bp.ptsHQ or bp.ptsH)) then bp = x end
  end
  if bh then bh.bestHonor = true end
  if bp then bp.bestPts = true end
  return out, s.last
end
-- Tes chiffres par partie : moyennes ({ n, kb, hk, deaths, dmg, heal }), records ({ [clé] = { v, map, t } }) et
-- dernières parties
function ns:BGMine()
  local s = store()
  if not (s and s.tot and (s.tot.n or 0) > 0) then return nil end
  local avg = { n = s.tot.n }
  for _, k in ipairs(SCORE_KEYS) do avg[k] = (s.tot[k] or 0) / s.tot.n end
  return avg, s.best or {}, s.last
end
-- Parties d'aujourd'hui et de cette semaine (lundi au dimanche) : { n, w, honor }
function ns:BGDays()
  local s = store()
  local today, week = { n = 0, w = 0, honor = 0 }, { n = 0, w = 0, honor = 0 }
  if not s then return today, week end
  local t = date("*t")
  local monday = date("%Y-%m-%d", time() - ((t.wday + 5) % 7) * 86400)
  local key = date("%Y-%m-%d")
  for k, d in pairs(s.days) do
    if type(d) == "table" and k >= monday then
      week.n, week.w, week.honor = week.n + (d.n or 0), week.w + (d.w or 0), week.honor + (d.honor or 0)
      if k == key then today.n, today.w, today.honor = d.n or 0, d.w or 0, d.honor or 0 end
    end
  end
  return today, week
end
function ns:BGStatsClear()
  if ns.db and ns.db.bgStats and ns.charKey then ns.db.bgStats[ns.charKey] = nil end
  cur = nil
end
-- (tests)
ns._BGLook, ns._BGOver = look, over
end
