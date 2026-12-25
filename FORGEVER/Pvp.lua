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
  -- (déjà achetée, portée ou non : plus proposée, 23/12/2026)
  local function fresh(l)
    local out = {}
    for _, g in ipairs(l) do if not (ns.PvPOwned and ns.PvPOwned(g.d.id)) then out[#out + 1] = g end end
    return out
  end
  if c and c.gen == self.valGen and c.idx == idx and c.key == key then return fresh(c.list) end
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
  return fresh(list)
end
local REP = { "Détesté", "Hostile", "Inamical", "Neutre", "Amical", "Honoré", "Révéré", "Exalté" }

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
local function isHonor(name) return ns.IsHonorName(name) end -- (Commun.lua)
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
  p.wHK = num(p.wHK) or self:PvPWeekKills()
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
-- Victoires honorables de la semaine : GetPVPThisWeekStats ne répond pas dans Forever (relevé en jeu, 21/12/2026) ; comptées
-- depuis ton total à vie, gardé au premier passage de la semaine
function ns:PvPWeekKills()
  local life, e = num((call(GetPVPLifetimeStats))), weekEnd()
  if not (life and e and self.db and ns.charKey) then return nil end
  self.db.pvpWeekHK = type(self.db.pvpWeekHK) == "table" and self.db.pvpWeekHK or {}
  local b = self.db.pvpWeekHK[ns.charKey]
  -- (total à vie lu à 0 pendant le chargement : pas de départ faux)
  if life <= 0 then return nil end
  if type(b) ~= "table" or not num(b.e) or not num(b.hk) or math.abs(b.e - e) > 7200 or life < b.hk then b = { e = e, hk = life }; self.db.pvpWeekHK[ns.charKey] = b end
  -- (premier passage au milieu de la semaine : celles de la session en font partie ; vu en jeu le 21/12/2026, 122 dans la
  -- session et 19 dans la semaine)
  local sess = num((call(GetPVPSessionStats)))
  if sess and sess <= life and life - b.hk < sess then b.hk = life - sess end
  return life - b.hk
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
  hk = num(hk) or self:PvPWeekKills()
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
-- → { name, icon, left (secondes qui restent), next = les deux suivants, dans l'ordre, sure = annoncé par le jeu (sinon
-- déduit de la ronde ; les suivants le sont toujours) }
function ns:CallToArms()
  local now, names = callFromList()
  local k, rest = callFromCalendar()
  local reset = num(call(C_DateAndTime and C_DateAndTime.GetSecondsUntilWeeklyReset))
  if reset and (reset <= 0 or reset > WEEK) then reset = nil end
  local sure = (now or k) and true or false
  if not (now or k) then
    local t = GetServerTime and num(GetServerTime()) or time()
    -- (la remise à zéro tombe le mardi ou le mercredi selon la région : au plus près du mardi de la table)
    local n = reset and math.floor((t + reset - CALL_START) / WEEK + 0.5) - 1 or math.floor((t - CALL_START) / WEEK)
    k = n % 3 + 1
  elseif now and now ~= k then k, rest = now, nil end
  local function one(i) local c = CALLS[(i - 1) % 3 + 1]; return { name = names[(i - 1) % 3 + 1] or (ns.LANG == "en" and c.en or c.fr), icon = c.icon, map = c.map } end
  local c = one(k)
  c.left, c.next, c.sure = rest or reset, { one(k + 1), one(k + 2) }, sure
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
-- all : tous les joueurs connus (ClassementJoueurs.lua), pas seulement la guilde
function ns:GuildPvP(all)
  local out = {}
  if not all and not (self.GuildKey and self.GuildKey()) then return out end
  local mine, myRec = self.GuildMe and self.GuildMe(), nil
  for name, m in pairs(all and ns.WorldPlayers and ns.WorldPlayers() or self.GuildMembersAndMe and self:GuildMembersAndMe() or {}) do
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
      out[#out + 1] = { name = name, me = name == mine, hk = hk, rank = r, class = m.class, rec = m, world = m.world, known = known, points = pts, unsure = r == 0 and not known and hk > 0,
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
ev:SetScript("OnEvent", function(_, e)
  if e == "MAJOR_FACTION_RENOWN_LEVEL_CHANGED" and ns._SourceChanged then ns._SourceChanged() end -- (infobulles : « tu es rang 11 » à refaire)
  if ns.db and ns.PvPChanged then ns:PvPChanged() end
end)
-- (champs de bataille notés, compteur, quêtes de la semaine : module FORGEVER_JcJ, Parties.lua)
