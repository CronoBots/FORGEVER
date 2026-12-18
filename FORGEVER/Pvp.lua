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
  { bg = 1157, day = 1840, fr = "Îles des Sombrelances", en = "Darkspear Islands", icon = 462827 },
  { bg = 3, day = 1841, fr = "Bassin Arathi", en = "Arathi Basin", icon = "Interface\\Icons\\INV_Jewelry_Amulet_07" },
  { bg = 2, day = 1842, fr = "Goulet des Chanteguerres", en = "Warsong Gulch", icon = "Interface\\Icons\\INV_Misc_Rune_07" },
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
  local function one(i) local c = CALLS[(i - 1) % 3 + 1]; return { name = names[(i - 1) % 3 + 1] or (ns.LANG == "en" and c.en or c.fr), icon = c.icon } end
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
local function call(f, ...)
  if type(f) ~= "function" then return nil end
  local r = table.pack(pcall(f, ...))
  if not r[1] then return nil end
  return table.unpack(r, 2, r.n)
end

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

local function store()
  if not (ns.db and ns.charKey) then return nil end
  ns.db.bgStats = ns.db.bgStats or {}
  local s = ns.db.bgStats[ns.charKey]
  if type(s) ~= "table" then s = { maps = {}, last = {} }; ns.db.bgStats[ns.charKey] = s end
  s.maps, s.last = s.maps or {}, s.last or {}
  return s
end

local cur = nil -- partie en cours : { map, name, t0, h0, hk, p0, done, won }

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
  local s = store()
  if not s then return end
  local m = s.maps[c.map]
  if type(m) ~= "table" then m = { n = 0, w = 0, sec = 0, honor = 0, hn = 0, pts = 0, pn = 0 }; s.maps[c.map] = m end
  m.name = c.name or m.name
  m.n, m.sec = m.n + 1, m.sec + sec
  if c.won then m.w = m.w + 1 end
  -- (temps et gains comptés seulement sur les parties où le gain a pu être lu)
  if honor then m.honor, m.hn, m.hsec = m.honor + honor, m.hn + 1, (m.hsec or 0) + sec end
  if pts then m.pts, m.pn, m.psec = m.pts + pts, m.pn + 1, (m.psec or 0) + sec end
  table.insert(s.last, 1, { map = c.map, t = time(), sec = math.floor(sec + 0.5), won = c.won, honor = honor, pts = pts })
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
      cur = { map = map, name = name, t0 = now, h0 = h0, hk = hk, p0 = pointsNow() }
    end
  elseif cur then
    finish(now)
  end
end

-- Fin de la partie : vainqueur connu, le temps d'attente avant de sortir n'est plus compté
local function over()
  if not cur or cur.done then return end
  local w = call(GetBattlefieldWinner)
  if not num(w) then return end
  local fac = call(UnitFactionGroup, "player")
  cur.won = (w == 0 and fac == "Horde") or (w == 1 and fac == "Alliance")
  cur.done = GetTime and GetTime() or nil
end

local f = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_ENTERING_WORLD", "ZONE_CHANGED_NEW_AREA", "UPDATE_BATTLEFIELD_STATUS", "PVP_MATCH_COMPLETE",
  "UPDATE_BATTLEFIELD_SCORE" }) do pcall(f.RegisterEvent, f, e) end
f:SetScript("OnEvent", function(_, event)
  if event == "PLAYER_ENTERING_WORLD" or event == "ZONE_CHANGED_NEW_AREA" then look()
  elseif cur then over() end
end)

-- Pour la page JcJ : un champ de bataille par ligne, le plus rentable d'abord.
-- { map, name, n, w, winPct, min (durée moyenne), honorH, ptsH (par heure, nil si jamais lu), best = "honor"/"pts" }
function ns:BGStats()
  local s = store()
  local out = {}
  if not s then return out end
  for map, m in pairs(s.maps) do
    if type(m) == "table" and (m.n or 0) > 0 then
      local x = { map = map, name = m.name or ("n° " .. map), n = m.n, w = m.w or 0, winPct = (m.w or 0) / m.n * 100,
        min = m.sec / m.n / 60 }
      if (m.hn or 0) > 0 and (m.hsec or 0) > 0 then x.honorH = m.honor / m.hsec * 3600; x.honorGame = m.honor / m.hn end
      if (m.pn or 0) > 0 and (m.psec or 0) > 0 then x.ptsH = m.pts / m.psec * 3600; x.ptsGame = m.pts / m.pn end
      out[#out + 1] = x
    end
  end
  table.sort(out, function(a, b)
    local ah, bh = a.honorH or -1, b.honorH or -1
    if ah ~= bh then return ah > bh end
    return a.n > b.n
  end)
  local bh, bp
  for _, x in ipairs(out) do
    if x.honorH and (not bh or x.honorH > bh.honorH) then bh = x end
    if x.ptsH and (not bp or x.ptsH > bp.ptsH) then bp = x end
  end
  if bh then bh.bestHonor = true end
  if bp then bp.bestPts = true end
  return out, s.last
end
function ns:BGStatsClear()
  if ns.db and ns.db.bgStats and ns.charKey then ns.db.bgStats[ns.charKey] = nil end
  cur = nil
end
-- (tests)
ns._BGLook, ns._BGOver = look, over
end
