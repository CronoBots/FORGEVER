local ADDON, ns = "FORGEVER", FORGEVER_NS -- (module Hauts faits : la table partagée de FORGEVER, Data.lua)

-- Hauts faits de FORGEVER (demandés le 15/12/2026, puis le 19/12/2026 : « l'ancien système de haut fait que les
-- joueurs adoraient collectionner ») : la collection d'origine de WoW (Général, Quêtes, Exploration, JcJ, Donjons et
-- raids, Métiers, Réputation, Tours de force), recréée pour Forever (HautsFaitsData.lua, écrit par
-- tools/gen_hauts_faits.py), plus quelques étapes FORGEVER. Comptés surtout avec les statistiques que le serveur garde
-- (quêtes achevées, boss tués, victoires…) : ce qui est déjà fait compte tout de suite. Annoncés par un message dessiné
-- comme celui du jeu (AchievementAlertFrameTemplate, Blizzard_FrameXML/Mainline/AlertFrameSystems.xml, branche
-- forever : mêmes dessins, mêmes places, même durée), et deux classements : la guilde (31e et 32e champs de la fiche) et
-- les joueurs de l'addon croisés en groupe ou en champ de bataille (messages d'addon invisibles « WFOH », sur le canal du
-- groupe). Tout est coupé tant que l'option l'est. Les défis du jeu (Héritage) ont leur module : FORGEVER_Heritage.

ns.ConfortDefine("hautsfaits", "Hauts faits", {
  { key = "achievements", label = "Hauts faits", desc = "La collection d'origine de WoW (niveaux, quêtes, exploration, donjons, JcJ, métiers, réputations…), annoncée comme dans le jeu, avec un classement de la guilde et des joueurs de l'addon croisés.", def = false },
  { key = "achTab", parent = "achievements", label = "Onglet sur ta fiche de personnage", desc = "Sous « Statistiques », à droite de la fenêtre de ton personnage : tes hauts faits s'ouvrent dans cette fenêtre, comme dans le jeu d'origine.", def = true },
  { key = "achLinks", parent = "achievements", label = "Liens dans la discussion", desc = "Maj + clic sur un haut fait : son nom dans ta discussion. Ceux que les autres écrivent deviennent des liens : un clic montre ce qu'il demande et où tu en es.", def = true },
  { key = "achTrack", parent = "achievements", label = "Suivi à l'écran", desc = "Coche « Suivre » sur un haut fait à faire : où tu en es reste à l'écran, dans une petite fenêtre que tu peux déplacer. Jusqu'à 10.", def = true },
  { key = "achShare", parent = "achievements", label = "Échanger tes points en groupe", desc = "Tes points de hauts faits envoyés aux joueurs de l'addon de ton groupe ou de ton champ de bataille, et les leurs gardés pour le classement.", def = true },
})

local function on() return ns.ConfortOn and ns:ConfortOn("achievements") end
local function maxProf(n)
  local r = {}
  for _, p in ipairs(ns.MyProfessions and ns:MyProfessions() or {}) do r[#r + 1] = p.rank or 0 end
  table.sort(r, function(a, b) return a > b end)
  return r[n or 1] or 0
end
local function money() return (GetMoney and GetMoney() or 0) / 10000 end
local function hk() if not GetPVPLifetimeStats then return 0 end local ok, v = pcall(GetPVPLifetimeStats) return ok and ns.isNum(v) and v or 0 end
local function bgWins()
  local s = ns.db and ns.db.bgStats and ns.db.bgStats[ns.charKey]
  local w = 0
  for _, b in ipairs({ s and s.maps or {}, s and s.callMaps or {} }) do for _, m in pairs(b) do if type(m) == "table" then w = w + (m.w or 0) end end end
  return w
end
-- Donjons finis : différents (records, toutes façons de compter) et le plus rapide (seulement les temps pris dès
-- l'entrée : au premier ennemi ou au premier boss, le temps ne couvre pas tout le donjon, audit du 19/12/2026)
local function dungeons()
  local c = ns.ConfortChar and ns.ConfortChar() or {}
  local seen, n, fast = {}, 0, nil
  for _, k in ipairs({ "runBest", "runBest_kill", "runBest_boss" }) do
    for zid, s in pairs(type(c[k]) == "table" and c[k] or {}) do
      if ns.isNum(s) then
        if not seen[zid] then seen[zid], n = true, n + 1 end
        if k == "runBest" and (not fast or s < fast) then fast = s end
      end
    end
  end
  return n, fast
end
local attCache, attAt = nil, -1e9
local function att()
  local t = GetTime and GetTime() or 0
  if not attCache or t - attAt > 300 then attAt = t; attCache = ns.DetectAttunements and select(1, ns:DetectAttunements()) or {} end
  return attCache
end

-- La liste : id (jamais changé : il est gardé dans la sauvegarde), nom, ce qu'il faut faire, icône, points, test, et
-- l'avancement (valeur, but) quand il se compte
local I = "Interface\\Icons\\"
local LIST = {}
-- (nom et description : en français et en anglais, choisis selon la langue du jeu)
local function add(id, name, desc, icon, points, test, prog)
  LIST[#LIST + 1] = { id = id, cat = "forgever", n = name, name = ns.FrEn(name[1], name[2]), desc = ns.FrEn(desc[1], desc[2]), icon = I .. icon, points = points, test = test, prog = prog }
end
add("prof300x2", { "Double artisan", "Double artisan" }, { "Monter deux métiers à 300.", "Raise two professions to 300." }, "Trade_Engineering", 25, function() return maxProf(2) >= 300 end, function() return maxProf(2), 300 end)
for _, l in ipairs({ { 100, { "Bourse garnie", "Full purse" }, 10 }, { 1000, { "Fortune", "Fortune" }, 25 } }) do
  add("gold" .. l[1], l[2], { "Avoir " .. l[1] .. " pièces d'or sur toi.", "Carry " .. l[1] .. " gold." }, "INV_Misc_Coin_02", l[3], function() return money() >= l[1] end, function() return math.floor(money()), l[1] end)
end
for _, l in ipairs({ { 1, { "Première victoire", "First victory" }, 10 }, { 50, { "Vétéran des champs de bataille", "Battleground veteran" }, 10 },
  { 250, { "Maître des champs de bataille", "Battleground master" }, 25 } }) do
  add("bg" .. l[1], l[2], l[1] == 1 and { "Gagner un champ de bataille (parties notées par FORGEVER).", "Win a battleground (games noted by FORGEVER)." }
    or { "Gagner " .. l[1] .. " champs de bataille (parties notées par FORGEVER).", "Win " .. l[1] .. " battlegrounds (games noted by FORGEVER)." },
    "INV_Jewelry_TrinketPVP_02", l[3], function() return bgWins() >= l[1] end, function() return bgWins(), l[1] end)
end
for _, l in ipairs({ { 1, { "Premier donjon", "First dungeon" }, 10 }, { 10, { "Explorateur", "Explorer" }, 10 }, { 20, { "Grand explorateur", "Great explorer" }, 25 } }) do
  add("dung" .. l[1], l[2], l[1] == 1 and { "Finir un donjon.", "Finish a dungeon." } or { "Finir " .. l[1] .. " donjons différents.", "Finish " .. l[1] .. " different dungeons." }, "INV_Misc_Head_Dragon_01", l[3],
    function() return (dungeons()) >= l[1] end, function() return (dungeons()), l[1] end)
end
add("fast20", { "Contre la montre", "Against the clock" }, { "Finir un donjon en moins de 20 minutes.", "Finish a dungeon in under 20 minutes." }, "INV_Misc_PocketWatch_01", 10, function() local _, f = dungeons() return f ~= nil and f < 1200 end)
add("keys", { "Porte-clés", "Key ring" }, { "Avoir toutes les clés des donjons.", "Hold every dungeon key." }, "INV_Misc_Key_03", 25, function()
  local a, any = att(), false
  for _, x in ipairs(ns.ATTUNEMENTS or {}) do if x.kind == "key" then any = true; if not a[x.key] then return false end end end
  return any
end)
for _, x in ipairs(ns.ATTUNEMENTS or {}) do
  if x.kind == "raid" then add("att_" .. x.key, { x.name, ns.Tr(x.name) }, { "Obtenir l'accès : " .. x.name .. ".", "Get access: " .. ns.Tr(x.name) .. "." }, "Spell_Holy_ChampionsBond", 10, function() return att()[x.key] == true end) end
end

---------------------------------------------------------------------------
-- Collection d'origine (HautsFaitsData.lua) : chaque haut fait se teste selon son genre (t)
---------------------------------------------------------------------------
local function call(fn, ...) if type(fn) ~= "function" then return nil end local r = { pcall(fn, ...) }; if r[1] then return select(2, unpack(r)) end end
-- Valeur d'une statistique du serveur : le jeu la donne en texte (« 1 234 », « 12 |T…GoldIcon|t 3 |T…SilverIcon|t… »,
-- « -- » quand rien) ; les sommes d'argent sont rendues en pièces de cuivre
function ns.StatValue(id)
  local v = call(rawget(_G, "GetStatistic"), id)
  if type(v) == "number" then return v end
  local s = tostring(v or "")
  if s:find("Icon", 1, true) or s:find("|T", 1, true) then
    local total = 0
    -- (séparateurs de milliers : espace, point, virgule, espace insécable U+00A0 et espace fine U+202F du client
    -- français, retirées en entier : « 1 234 » se lisait 234 avec l'espace fine, 24/12/2026)
    s = s:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("\226\128\175", ""):gsub("\194\160", ""):gsub("[%s%.,]", "")
    for n, kind in s:gmatch("(%d+)|T[^|]-(%a+)Icon") do
      n = tonumber(n) or 0
      if kind:find("Gold") then total = total + n * 10000 elseif kind:find("Silver") then total = total + n * 100 else total = total + n end
    end
    return total
  end
  return tonumber((s:gsub("[^%d]", ""))) or 0
end
local function exalted(f)
  local R = rawget(_G, "C_Reputation")
  if R and R.GetFactionDataByID then
    local d = call(R.GetFactionDataByID, f)
    if type(d) == "table" and ns.isNum(d.reaction) then return d.reaction >= 8 end
  end
  local _, _, standing = call(rawget(_G, "GetFactionInfoByID"), f)
  return ns.isNum(standing) and standing >= 8
end
-- Haut fait du jeu obtenu par ce personnage (obtenu sur un autre personnage : pas encore, comme la fenêtre du jeu)
local function gameDone(id)
  local _, _, _, completed, _, _, _, _, _, _, _, _, byMe = call(rawget(_G, "GetAchievementInfo"), id)
  return completed and byMe ~= false and true or false
end
-- Rangs JcJ : haut fait caché du jeu « Masqué : Rang N » (rang déjà atteint), sinon le rang actuel
local RANK_ACH = { 64053, 64054, 64048, 64055, 64056, 64057, 64051, 64058, 64059, 64052, 64060, 64061, 64062, 64063 }
local function rankDone(r)
  if (ns.PvPRank and ns:PvPRank() or 0) >= r then return true end
  for i = r, 14 do if gameDone(RANK_ACH[i]) then return true end end
  return false
end
local function hkCount()
  return math.max(hk(), ns.StatValue(588))
end
local function encDone(list)
  local c = ns.ConfortChar and ns.ConfortChar() or {}
  local e = type(c.achEnc) == "table" and c.achEnc or {}
  for _, id in ipairs(list) do if e[id] then return true end end
  return false
end
local function owns(a)
  local C = rawget(_G, "C_Item")
  for _, i in ipairs(a.i or {}) do
    local n = C and C.GetItemCount and call(C.GetItemCount, i, true)
    if ns.isNum(n) and n > 0 then return true end
  end
  local S = rawget(_G, "C_SpellBook")
  for _, sp in ipairs(a.sp or {}) do if S and S.IsSpellKnown and call(S.IsSpellKnown, sp) then return true end end
  return false
end
local BY = {}
local TEST, PROG = {}, {}
TEST.lvl = function(a) return (UnitLevel and UnitLevel("player") or 0) >= a.v end
PROG.lvl = function(a) return UnitLevel and UnitLevel("player") or 0, a.v end
TEST.money = function(a) return ns.StatValue(a.s) >= a.v * 10000 end
PROG.money = function(a) return math.floor(ns.StatValue(a.s) / 10000), a.v end
TEST.stat = function(a) return ns.StatValue(a.s) >= a.v end
PROG.stat = function(a) if a.v > 1 then return ns.StatValue(a.s), a.v end end
TEST.hk = function(a) return hkCount() >= a.v end
PROG.hk = function(a) if a.v > 1 then return hkCount(), a.v end end
TEST.prof = function(a) return maxProf(1) >= a.v end
PROG.prof = function(a) return maxProf(1), a.v end
TEST.quest = function(a)
  local Q = rawget(_G, "C_QuestLog")
  for _, q in ipairs(a.q) do if not (Q and Q.IsQuestFlaggedCompleted and call(Q.IsQuestFlaggedCompleted, q)) then return false end end
  return true
end
TEST.game = function(a) return gameDone(a.g) end
PROG.game = function(a)
  local n = call(rawget(_G, "GetAchievementNumCriteria"), a.g) or 0
  if n == 0 then return nil end
  local d = 0
  for i = 1, n do local _, _, ok = call(rawget(_G, "GetAchievementCriteriaInfo"), a.g, i); if ok then d = d + 1 end end
  return d, n
end
local function doneId(id)
  local c = ns.ConfortChar and ns.ConfortChar() or {}
  if type(c.ach) == "table" and c.ach[id] then return true end
  local b = BY[id]
  return b and TEST[b.t] and TEST[b.t](b) or false
end
TEST.all = function(a) for _, id in ipairs(a.ids) do if not doneId(id) then return false end end return #a.ids > 0 end
PROG.all = function(a) local d = 0; for _, id in ipairs(a.ids) do if doneId(id) then d = d + 1 end end return d, #a.ids end
TEST.rep = function(a) return exalted(a.f) end
TEST.reps = function(a) for _, f in ipairs(a.f) do if not exalted(f) then return false end end return true end
PROG.reps = function(a) local d = 0; for _, f in ipairs(a.f) do if exalted(f) then d = d + 1 end end return d, #a.f end
TEST.item = owns
TEST.rank = function(a) return rankDone(a.v) end
PROG.rank = function(a) return math.min(ns.PvPRank and ns:PvPRank() or 0, a.v), a.v end
TEST.enc = function(a) return encDone(a.e) end
TEST.tabard = function() return call(rawget(_G, "GetInventoryItemID"), "player", 19) ~= nil end

-- Montré à ce camp ? (fac : 0 Horde, 1 Alliance)
-- Pas encore sur Forever (audit du 19/12/2026) : faction notée « pas encore dans Forever » dans les réputations, ou raid
-- dont l'ouverture n'est pas passée. Montré « à venir », hors du total tant que personne ne peut l'obtenir.
local SOON_ZONE = { [686] = 2717, [685] = 2677, [688] = 1977, [689] = 3429, [687] = 3428, [880] = 1977, [881] = 1977,
  [428] = 2717, [429] = 2717, [425] = 3456 }
local closedRep
function ns.AchSoon(a)
  if type(a) ~= "table" then return false end
  if a.f then
    if not closedRep then
      closedRep = {}
      for _, r in ipairs(ns.REP_CATALOG or {}) do if r.st == 0 then closedRep[r.id] = true end end
    end
    if closedRep[a.f] then return true end
  end
  -- Étapes « accès d'un raid » : raid pas encore ouvert sur Forever (vu en jeu le 23/12/2026 : Cœur du Magma, Aile noire, Naxxramas)
  local raid = type(a.id) == "string" and a.id:match("^att_(.+)$")
  if raid and ns.AttuneState then
    local ok, st = pcall(ns.AttuneState, ns, raid)
    if ok and st ~= "open" then return true end
  end
  local z = SOON_ZONE[a.id]
  if z and ns.InstanceOpen then
    local ok, open = pcall(ns.InstanceOpen, ns, z)
    if ok and open == false then return true end
  end
  return false
end
function ns.AchForMe(a)
  if a.fac == nil then return true end
  local f = UnitFactionGroup and UnitFactionGroup("player")
  if f ~= "Horde" and f ~= "Alliance" then return true end
  return (a.fac == 0) == (f == "Horde")
end
for _, d in ipairs(ns.ACH_DATA or {}) do
  local a = { id = d.id, cat = d.cat, sub = d.sub, name = ns.FrEn(d.n[1], d.n[2]), desc = ns.FrEn(d.d[1], d.d[2]), icon = d.icon, points = d.pts,
    fac = d.fac, t = d.t, v = d.v, s = d.s, g = d.g, f = d.f, q = d.q, e = d.e, i = d.i, sp = d.sp, ids = d.ids }
  local tf, pf = TEST[d.t], PROG[d.t]
  if tf then
    a.test = function() return tf(a) end
    if pf then a.prog = function() return pf(a) end end
    BY[a.id] = a
    LIST[#LIST + 1] = a
  end
end
ns.ACH_BY_ID = BY

-- Fin de rencontre réussie : notée pour ce personnage (raids que le serveur ne compte pas encore)
do
  local ef = CreateFrame("Frame")
  pcall(ef.RegisterEvent, ef, "ENCOUNTER_END")
  ef:SetScript("OnEvent", function(_, _, encounterID, _, _, _, success)
    if success ~= 1 or not ns.isNum(encounterID) or not on() then return end
    local c = ns.ConfortChar and ns.ConfortChar()
    if not c then return end
    c.achEnc = type(c.achEnc) == "table" and c.achEnc or {}
    c.achEnc[encounterID] = c.achEnc[encounterID] or time()
    if C_Timer and C_Timer.After then C_Timer.After(2, function() pcall(ns.AchievementCheck) end) end
  end)
end
ns.ACHIEVEMENTS = LIST

local function state()
  local c = ns.ConfortChar and ns.ConfortChar()
  if not c then return nil end
  c.ach = type(c.ach) == "table" and c.ach or {}
  return c
end
-- Tes points et le nombre de hauts faits obtenus (ce personnage)
function ns.AchievementTotals()
  local c = state()
  local p, n = 0, 0
  local all = 0
  for _, a in ipairs(LIST) do
    local earned = c and c.ach[a.id]
    if ns.AchForMe(a) and (earned or not ns.AchSoon(a)) then
      all = all + 1
      if earned then p, n = p + a.points, n + 1 end
    end
  end
  return p, n, all
end
-- Ce que partage la fiche de guilde : « points.nombre » ; vide sans l'option
function ns.AchievementShare()
  if not on() then return "" end
  local p, n = ns.AchievementTotals()
  return p .. "." .. n
end
function ns.ParseAchievementShare(s)
  local p, n = tostring(s or ""):match("^(%d+)%.(%d+)$")
  p, n = tonumber(p), tonumber(n)
  if not (p and n and p <= 5000 and n <= 500) then return nil end
  return p, n
end

---------------------------------------------------------------------------
-- Le message, dessiné comme celui du jeu
---------------------------------------------------------------------------
local alert, queue = nil, {}
local function art(tex, name) if ns.GameArt then return ns.GameArt(tex, name) end return false end
local function build()
  local f = CreateFrame("Button", "FORGEVERAchievementAlert", UIParent)
  f:SetSize(300, 101)
  f:SetPoint("BOTTOM", UIParent, "BOTTOM", 0, 128)
  f:SetFrameStrata("DIALOG")
  f:Hide()
  local function atlasSize(t) if t.GetAtlas and t:GetAtlas() and C_Texture and C_Texture.GetAtlasInfo then local i = C_Texture.GetAtlasInfo(t:GetAtlas()); if i and i.width then t:SetSize(i.width, i.height) end end end
  f.Background = f:CreateTexture(nil, "BACKGROUND")
  f.Background:SetPoint("CENTER")
  if art(f.Background, "ui-achievement-alert-background") then atlasSize(f.Background)
  else
    -- (sans le dessin du jeu : le cadre des bulles d'aide, sombre et bordé)
    f.Background:Hide()
    f.box = CreateFrame("Frame", nil, f, BackdropTemplateMixin and "TooltipBackdropTemplate" or nil)
    f.box:SetAllPoints(); f.box:SetFrameLevel(f:GetFrameLevel())
  end
  f.Unlocked = f:CreateFontString(nil, "ARTWORK", "GameFontBlackTiny")
  f.Unlocked:SetSize(200, 12); f.Unlocked:SetPoint("TOP", 7, -23)
  f.Unlocked:SetText(ACHIEVEMENT_UNLOCKED or ns.Tr("Haut fait obtenu"))
  if not f.Background:IsShown() then f.Unlocked:SetTextColor(1, 0.82, 0) end
  f.Name = f:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
  f.Name:SetSize(155, 36); f.Name:SetPoint("TOP", f.Unlocked, "BOTTOM"); f.Name:SetJustifyH("CENTER"); f.Name:SetJustifyV("MIDDLE")
  if f.Name.SetMaxLines then f.Name:SetMaxLines(2) end
  f.Icon = CreateFrame("Frame", nil, f)
  f.Icon:SetSize(78, 75); f.Icon:SetPoint("TOPLEFT", -4, -15)
  f.Icon.Bling = f.Icon:CreateTexture(nil, "BORDER"); f.Icon.Bling:SetPoint("CENTER", -1, 1); f.Icon.Bling:Hide()
  f.Icon.Texture = f.Icon:CreateTexture(nil, "ARTWORK"); f.Icon.Texture:SetSize(52, 52); f.Icon.Texture:SetPoint("CENTER")
  f.Icon.Overlay = f.Icon:CreateTexture(nil, "OVERLAY"); f.Icon.Overlay:SetPoint("CENTER", -1, 1)
  if art(f.Icon.Overlay, "ui-achievement-iconframe") then atlasSize(f.Icon.Overlay) end
  f.Shield = CreateFrame("Frame", nil, f)
  f.Shield:SetSize(64, 64); f.Shield:SetPoint("TOPRIGHT", -8, -15)
  f.Shield.Icon = f.Shield:CreateTexture(nil, "BACKGROUND"); f.Shield.Icon:SetPoint("TOPRIGHT", 1, -6)
  if art(f.Shield.Icon, "ui-achievement-shield-1") or art(f.Shield.Icon, "ui-achievement-shield-2") then atlasSize(f.Shield.Icon) end
  f.Shield.Points = f.Shield:CreateFontString(nil, "OVERLAY", "GameFontNormal"); f.Shield.Points:SetPoint("CENTER", 2, -2)
  f.glow = f:CreateTexture(nil, "OVERLAY"); f.glow:SetPoint("CENTER"); f.glow:SetBlendMode("ADD"); f.glow:Hide()
  -- (noms de l'annonce du jeu, AlertFrameSystems.xml)
  if art(f.glow, "ui-achievement-alert-glow-glow") or art(f.glow, "ui-achievement-glow-glow") then atlasSize(f.glow) end
  f.glow:Hide()
  f.shine = f:CreateTexture(nil, "OVERLAY"); f.shine:SetPoint("BOTTOMLEFT", 0, 8); f.shine:SetBlendMode("ADD")
  if art(f.shine, "ui-achievement-alert-glow-shine") or art(f.shine, "ui-achievement-glow-shine") then atlasSize(f.shine) end
  f.shine:Hide()
  -- Animations du jeu : apparition en 0,2 s ; éclat puis reflet qui traverse ; disparition après 4,05 s, en 1,5 s
  if f.CreateAnimationGroup then
    f.animIn = f:CreateAnimationGroup()
    local a = f.animIn:CreateAnimation("Alpha"); a:SetFromAlpha(0); a:SetToAlpha(1); a:SetDuration(0.2)
    f.out = f:CreateAnimationGroup()
    local o = f.out:CreateAnimation("Alpha"); o:SetStartDelay(4.05); o:SetFromAlpha(1); o:SetToAlpha(0); o:SetDuration(1.5)
    f.out:SetScript("OnFinished", function() f:Hide() end)
    f.glowA = f.glow:CreateAnimationGroup()
    local g1 = f.glowA:CreateAnimation("Alpha"); g1:SetFromAlpha(0); g1:SetToAlpha(1); g1:SetDuration(0.2); g1:SetOrder(1)
    local g2 = f.glowA:CreateAnimation("Alpha"); g2:SetFromAlpha(1); g2:SetToAlpha(0); g2:SetDuration(0.5); g2:SetOrder(2)
    f.glowA:SetScript("OnFinished", function() f.glow:Hide() end)
    f.shineA = f.shine:CreateAnimationGroup()
    local s1 = f.shineA:CreateAnimation("Alpha"); s1:SetFromAlpha(0); s1:SetToAlpha(1); s1:SetDuration(0.2); s1:SetOrder(1)
    local s2 = f.shineA:CreateAnimation("Translation"); s2:SetOffset(240, 0); s2:SetDuration(0.85); s2:SetOrder(2)
    local s3 = f.shineA:CreateAnimation("Alpha"); s3:SetStartDelay(0.35); s3:SetFromAlpha(1); s3:SetToAlpha(0); s3:SetDuration(0.5); s3:SetOrder(2)
    f.shineA:SetScript("OnFinished", function() f.shine:Hide() end)
  end
  f:SetScript("OnHide", function() if #queue > 0 and C_Timer and C_Timer.After then C_Timer.After(0.3, ns._AchievementNext) end end)
  -- Clic : la page des hauts faits ; survol : ce qu'il fallait faire, et le message reste
  f:SetScript("OnClick", function() f:Hide(); if ns.ShowHub then ns:ShowHub("ach:summary") end end)
  f:SetScript("OnEnter", function(self)
    if self.out then self.out:Stop(); self:SetAlpha(1) end
    if GameTooltip and self.a then
      GameTooltip:SetOwner(self, "ANCHOR_TOP"); GameTooltip:AddLine(self.a.name, 1, 0.82, 0)
      GameTooltip:AddLine(self.a.desc, 1, 1, 1, true); GameTooltip:Show()
    end
  end)
  f:SetScript("OnLeave", function(self) if GameTooltip then GameTooltip:Hide() end; if self.out then self.out:Play() end end)
  return f
end
function ns._AchievementNext()
  if alert and alert:IsShown() then return end
  local a = table.remove(queue, 1)
  if not a then return end
  alert = alert or build()
  alert.a = a
  alert.Name:SetText(a.name)
  alert.Icon.Texture:SetTexture(a.icon)
  alert.Shield.Points:SetText(a.points)
  alert:SetAlpha(1); alert:Show()
  if alert.animIn then alert.animIn:Play() end
  if alert.out then alert.out:Play() end
  if alert.glowA and alert.glow:GetTexture() then alert.glow:Show(); alert.glowA:Play() end
  if alert.shineA and alert.shine:GetTexture() then alert.shine:Show(); alert.shineA:Play() end
  -- (le son du jeu pour un haut fait obtenu)
  if PlaySound then pcall(PlaySound, 12891, "Master") end
end
ns._AchievementAlert = function() return alert end -- (tests)

---------------------------------------------------------------------------
-- Suivi : relu au chargement, à certains événements et toutes les 30 s hors combat. La première fois, ce qui est déjà
-- fait est noté sans message (comme les hauts faits d'avant leur arrivée dans le jeu).
---------------------------------------------------------------------------
local lastCheck = -1e9 -- (heure de la dernière relecture : celle des 30 s ne la refait pas juste derrière un événement)
function ns.AchievementCheck(silent)
  if not on() then if ns.AchTrackRefresh then pcall(ns.AchTrackRefresh) end return 0 end
  local c = state()
  if not c then return 0 end
  lastCheck = GetTime and GetTime() or 0
  -- (première fois, ou nouvelle liste : la collection d'origine depuis le 19/12/2026 : ce qui est déjà fait est noté
  -- sans message)
  local first = not c.achInit or c.achV ~= 2
  local got = 0
  for _, a in ipairs(LIST) do
    if not c.ach[a.id] and ns.AchForMe(a) then
      local ok, done = pcall(a.test)
      if ok and done then
        -- (déjà fait à la première fois : date du jeu pour ses hauts faits, sinon aujourd'hui)
        local when = time()
        if first and a.t == "game" and a.g then
          local _, _, _, _, mo, dy, yr = call(rawget(_G, "GetAchievementInfo"), a.g)
          if ns.isNum(mo) and ns.isNum(dy) and ns.isNum(yr) then
            local okT, t = pcall(time, { year = yr < 100 and 2000 + yr or yr, month = mo, day = dy, hour = 12 })
            if okT and ns.isNum(t) then when = t end
          end
        end
        c.ach[a.id] = when
        got = got + 1
        if not (first or silent) then queue[#queue + 1] = a end
      end
    end
  end
  c.achInit, c.achV = true, 2
  if #queue > 0 then ns._AchievementNext() end
  if ns.AchTrackRefresh then pcall(ns.AchTrackRefresh) end
  if got > 0 and not first and ns.AchievementShared then ns.AchievementShared() end
  return got
end
do
  local ev, last = CreateFrame("Frame"), -1e9
  for _, e in ipairs({ "PLAYER_LOGIN", "PLAYER_LEVEL_UP", "SKILL_LINES_CHANGED", "PLAYER_PVP_KILLS_CHANGED", "PLAYER_MONEY", "PLAYER_REGEN_ENABLED" }) do pcall(ev.RegisterEvent, ev, e) end
  ev:SetScript("OnEvent", function(_, e)
    if e == "PLAYER_LOGIN" then
      if C_Timer and C_Timer.NewTicker then
        C_Timer.After(8, function() pcall(ns.AchievementCheck) end)
        -- (un événement vient de tout relire, fin de combat, argent reçu… : rien à refaire avant la fois suivante)
        C_Timer.NewTicker(30, function()
          if (GetTime and GetTime() or 0) - lastCheck < 20 and on() then return end
          if not (InCombatLockdown and InCombatLockdown()) then pcall(ns.AchievementCheck) end
        end)
      end
      return
    end
    local t = GetTime and GetTime() or 0
    if t - last < 2 then return end
    last = t
    if C_Timer and C_Timer.After then C_Timer.After(1, function() pcall(ns.AchievementCheck) end) else pcall(ns.AchievementCheck) end
  end)
end

---------------------------------------------------------------------------
-- Joueurs de l'addon croisés : « 1~P~points~nombre~classe » sur le canal du groupe, en le rejoignant ou quand il change
-- (au plus une fois toutes les 2 minutes par canal). Gardés 30 jours, 300 au plus.
---------------------------------------------------------------------------
local HPREFIX, SEEN_DAYS, SEEN_MAX = "WFOH", 30, 300
local lastSent = {}
local function channel() return ns.GroupChannel() end -- (Commun.lua)
local function shareOn() return on() and ns:ConfortOn("achShare") end
function ns.AchievementSendGroup(force)
  local ch = channel()
  if not (shareOn() and ch and C_ChatInfo and C_ChatInfo.SendAddonMessage) then return false end
  local t = GetTime and GetTime() or 0
  if not force and t - (lastSent[ch] or -1e9) < 120 then return false end
  lastSent[ch] = t
  local p, n = ns.AchievementTotals()
  local class; if UnitClass then class = select(2, UnitClass("player")) end
  pcall(C_ChatInfo.SendAddonMessage, HPREFIX, "1~P~" .. p .. "~" .. n .. "~" .. (class or ""), ch)
  return true
end
local renamed = false
local function seen()
  ns.db.achSeen = type(ns.db.achSeen) == "table" and ns.db.achSeen or {}
  -- (une fois par session : les fiches gardées sous « Prénom Nom- » prennent le nom complet, la plus récente reste)
  if not renamed and ns.GuildFullName then
    renamed = true
    local s, move = ns.db.achSeen, {}
    for k in pairs(s) do if type(k) == "string" and k:sub(-1) == "-" then move[#move + 1] = k end end
    for _, k in ipairs(move) do
      local full, v = ns.GuildFullName(k), s[k]
      s[k] = nil
      if full and full ~= "" and type(v) == "table" then
        local old = s[full]
        if type(old) ~= "table" or (tonumber(v.t) or 0) >= (tonumber(old.t) or 0) then s[full] = v end
      end
    end
  end
  return ns.db.achSeen
end
ns._AchSeenRenameAgain = function() renamed = false end -- (tests)
function ns.AchievementGroupMessage(text, ch, sender)
  if not shareOn() then return nil end
  if ch ~= "PARTY" and ch ~= "RAID" and ch ~= "INSTANCE_CHAT" then return nil end
  local p, n, class = tostring(text):match("^1~P~(%d+)~(%d+)~(%u*)$")
  p, n = tonumber(p), tonumber(n)
  local name = ns.GuildClean and ns.GuildClean(sender, 60) or nil
  if not (p and n and p <= 5000 and n <= 500 and name) then return nil end
  -- (nom complet de Forever « Prénom Nom- » : même clé que la fiche de guilde du joueur, sinon il était classé deux fois)
  if ns.GuildFullName then name = ns.GuildFullName(name)
  elseif not name:find("-", 1, true) and GetNormalizedRealmName then name = name .. "-" .. (GetNormalizedRealmName() or "") end
  if not (ns.isStr(name) and name ~= "") then return nil end
  local s = seen()
  s[name] = { p = p, n = n, class = (RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]) and class or nil, t = time() }
  -- (les plus anciens partent en premier)
  local cut, list = time() - SEEN_DAYS * 86400, {}
  for k, v in pairs(s) do if type(v) ~= "table" or (v.t or 0) < cut then s[k] = nil else list[#list + 1] = k end end
  if #list > SEEN_MAX then
    table.sort(list, function(a, b) return s[a].t < s[b].t end)
    for i = 1, #list - SEEN_MAX do s[list[i]] = nil end
  end
  return name
end
-- Nouveau haut fait : la fiche de guilde est renvoyée, et le groupe prévenu
function ns.AchievementShared()
  if ns.UpdateMyRecord then pcall(ns.UpdateMyRecord, ns) end
  pcall(ns.AchievementSendGroup, true)
end
do
  local gev, waiting = CreateFrame("Frame"), false
  for _, e in ipairs({ "GROUP_JOINED", "GROUP_ROSTER_UPDATE", "CHAT_MSG_ADDON" }) do pcall(gev.RegisterEvent, gev, e) end
  gev:SetScript("OnEvent", function(_, e, prefix, text, ch, sender)
    if e ~= "CHAT_MSG_ADDON" then
      if not waiting and shareOn() and C_Timer and C_Timer.After then
        waiting = true
        C_Timer.After(4, function() waiting = false; pcall(ns.AchievementSendGroup) end)
      end
      return
    end
    if prefix ~= HPREFIX or not (ns.isStr(text) and ns.isStr(ch) and ns.isStr(sender)) then return end
    pcall(ns.AchievementGroupMessage, text, ch, sender)
  end)
  if C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix then pcall(C_ChatInfo.RegisterAddonMessagePrefix, HPREFIX) end
end

-- Classements : { { name, p, n, class, me, guild } }, du plus de points au moins. « guild » : la guilde seulement ;
-- sinon tous les joueurs de l'addon connus (guilde, croisés, tes personnages).
function ns:AchievementRanking(guildOnly)
  local mine = self.MyChars and self:MyChars() or {}
  local by = {}
  local function put(name, p, n, class, from)
    if not (name and p) then return end
    local x = by[name]
    if not x or p > x.p then by[name] = { name = name, p = p, n = n, class = class, me = mine[name] ~= nil, guild = from == "g" or (x and x.guild) } end
    if from == "g" then by[name].guild = true end
  end
  for name, rec in pairs(self.GuildMembersAndMe and self:GuildMembersAndMe() or {}) do
    rec = mine[name] or rec
    if type(rec) == "table" then local p, n = ns.ParseAchievementShare(rec.ach); put(name, p, n, rec.class, "g") end
  end
  local me = self.GuildMe and self.GuildMe()
  if me then local p, n = ns.AchievementTotals(); local class; if UnitClass then class = select(2, UnitClass("player")) end; put(me, p, n, class, IsInGuild and IsInGuild() and "g" or nil) end
  -- (tes personnages, croisés sous une ancienne écriture de leur nom : déjà comptés)
  local own = {}
  local function bare(name) return (tostring(name):gsub("%-.*$", "")) end
  for name in pairs(mine) do own[bare(name)] = true end
  if me then own[bare(me)] = true end
  if not guildOnly then for name, v in pairs(type(ns.db.achSeen) == "table" and ns.db.achSeen or {}) do if by[name] or not own[bare(name)] then put(name, v.p, v.n, v.class) end end end
  local out = {}
  -- (tes autres personnages : dans la guilde, oui ; pas parmi les joueurs croisés)
  for _, x in pairs(by) do if guildOnly and x.guild or not guildOnly and (not x.me or x.name == me) then out[#out + 1] = x end end
  table.sort(out, function(a, b) if a.p ~= b.p then return a.p > b.p end return a.name < b.name end)
  return out
end

---------------------------------------------------------------------------
-- Ce qu'un haut fait demande (fenêtre et suivi à l'écran) : { name, done, icon } ; méta : hauts faits demandés
---------------------------------------------------------------------------
local function factionName(f)
  local R = rawget(_G, "C_Reputation")
  if R and R.GetFactionDataByID then
    local ok, d = pcall(R.GetFactionDataByID, f)
    if ok and type(d) == "table" and ns.isStr(d.name) then return d.name, ns.isNum(d.reaction) and d.reaction >= 8 end
  end
  local fn = rawget(_G, "GetFactionInfoByID")
  if fn then
    local ok, name, _, standing = pcall(fn, f)
    if ok and ns.isStr(name) then return name, ns.isNum(standing) and standing >= 8 end
  end
end
function ns.AchCriteria(a)
  local out, meta = {}, false
  local c = ns.ConfortChar and ns.ConfortChar() or {}
  local g = type(c.ach) == "table" and c.ach or {}
  if a.t == "all" and type(a.ids) == "table" then
    meta = true
    for _, id in ipairs(a.ids) do
      local b = BY[id]
      if b then
        local ok, d = pcall(b.test)
        out[#out + 1] = { name = b.name, done = g[id] ~= nil or (ok and d == true), icon = b.icon }
      end
    end
  elseif a.t == "reps" and type(a.f) == "table" then
    for _, f in ipairs(a.f) do local n, ex = factionName(f); if n then out[#out + 1] = { name = n, done = ex and true or false } end end
  elseif a.t == "quest" and type(a.q) == "table" and #a.q > 1 then
    local Q = rawget(_G, "C_QuestLog")
    for _, q in ipairs(a.q) do
      local title = Q and Q.GetTitleForQuestID and call(Q.GetTitleForQuestID, q)
      local d = Q and Q.IsQuestFlaggedCompleted and call(Q.IsQuestFlaggedCompleted, q)
      out[#out + 1] = { name = (ns.isStr(title) and title ~= "" and title) or (ns.FrEn("Quête ", "Quest ") .. q), done = d == true }
    end
  elseif a.t == "game" and a.g then
    local n = call(rawget(_G, "GetAchievementNumCriteria"), a.g)
    for i = 1, (ns.isNum(n) and n or 0) do
      local name, _, done = call(rawget(_G, "GetAchievementCriteriaInfo"), a.g, i)
      if ns.isStr(name) and name ~= "" then out[#out + 1] = { name = name, done = done and true or false } end
    end
  end
  return out, meta
end

---------------------------------------------------------------------------
-- Liens dans la discussion (demandés le 19/12/2026) : Maj + clic sur un haut fait écrit « [Haut fait : Nom] » dans ta
-- discussion (le jeu refuse d'envoyer un faux lien, le texte part en clair) ; chez les joueurs de l'addon, ce texte
-- devient un lien jaune comme ceux du jeu (lien « addon: », lu seulement chez soi) : un clic montre ce qu'il demande et
-- où tu en es, Maj + clic le renvoie.
---------------------------------------------------------------------------
local function linksOn() return on() and ns:ConfortOn("achLinks") end
local NAMES -- nom (en minuscules, sans accents) → { ids }, français et anglais
local function names()
  if NAMES then return NAMES end
  NAMES = {}
  local function put(n, id)
    if not ns.isStr(n) or n == "" then return end
    local k = ns.Fold(n)
    NAMES[k] = NAMES[k] or {}
    for _, x in ipairs(NAMES[k]) do if x == id then return end end
    table.insert(NAMES[k], id)
  end
  for _, d in ipairs(ns.ACH_DATA or {}) do put(d.n[1], d.id); put(d.n[2], d.id) end
  for _, a in ipairs(LIST) do put(a.name, a.id); if a.n then put(a.n[1], a.id); put(a.n[2], a.id) end end
  return NAMES
end
function ns.AchLinkText(a) return string.format(ns.FrEn("[Haut fait : %s]", "[Achievement: %s]"), a.name) end
function ns.ShareAchievement(a)
  if type(a) ~= "table" then return false end
  local text = ns.AchLinkText(a)
  if not (ns.InsertLink and ns.InsertLink(text)) then if ns.OpenChat then ns.OpenChat(text) end end
  return true
end
-- « [Haut fait : Nom] » ou « [Achievement: Name] » → lien jaune (texte d'un message reçu)
function ns.AchLinkify(msg)
  if not ns.isStr(msg) or not msg:find("[", 1, true) then return nil end
  local changed = false
  local out = msg:gsub("%[([^%]|]-)%]", function(inner)
    local n = inner:match("^Haut fait%s*:%s*(.-)%s*$") or inner:match("^Achievement%s*:%s*(.-)%s*$")
    if not n then return nil end
    local ids = names()[ns.Fold(n)]
    local a = ids and BY[ids[1]] or nil
    if not a then for _, x in ipairs(LIST) do if ids and x.id == ids[1] then a = x end end end
    if not a then return nil end
    changed = true
    return "|cffffff00|Haddon:FORGEVER:ach:" .. tostring(a.id) .. "|h[" .. a.name .. "]|h|r"
  end)
  return changed and out or nil
end
local function byId(id)
  local n = tonumber(id)
  if n and BY[n] then return BY[n] end
  for _, a in ipairs(LIST) do if tostring(a.id) == tostring(id) then return a end end
end
-- Fiche d'un haut fait (bulle du jeu pour les liens) : nom, ce qu'il faut faire, points, où tu en es ; une série de
-- même nom (« Le fric, c'est chic » ×5) : chaque palier
function ns.AchTooltip(tt, a)
  local c = ns.ConfortChar and ns.ConfortChar() or {}
  local g = type(c.ach) == "table" and c.ach or {}
  tt:AddLine(a.name, 1, 0.82, 0)
  local same = {}
  for _, x in ipairs(LIST) do if x.name == a.name and ns.AchForMe(x) then same[#same + 1] = x end end
  if #same < 2 then same = { a } end
  for _, x in ipairs(same) do
    tt:AddLine(x.desc, 1, 1, 1, true)
    local when = g[x.id]
    if when then tt:AddDoubleLine(string.format(ns.FrEn("%d points", "%d points"), x.points), date(ns.FrEn("Obtenu le %d/%m/%Y", "Earned %m/%d/%Y"), when), 1, 0.82, 0, 0.35, 1, 0.45)
    else
      local v, goal
      if x.prog then local ok, a1, a2 = pcall(x.prog); if ok and ns.isNum(a1) and ns.isNum(a2) then v, goal = math.min(a1, a2), a2 end end
      tt:AddDoubleLine(string.format(ns.FrEn("%d points", "%d points"), x.points),
        (ns.AchSoon(x) and ns.FrEn("À venir sur Forever", "Coming to Forever")) or (v and goal > 1 and (ns.NumOrDash(v) .. " / " .. ns.NumOrDash(goal))) or ns.FrEn("À faire", "To do"),
        1, 0.82, 0, 0.6, 0.6, 0.6)
    end
  end
  if a.t ~= nil and #same == 1 then
    local list = ns.AchCriteria(a)
    for i = 1, math.min(12, #list) do
      local x = list[i]
      if x.done then tt:AddLine("|TInterface\\AchievementFrame\\UI-Achievement-Criteria-Check:14:14:0:0:32:16:0:20:0:16|t " .. x.name, 1, 1, 1)
      else tt:AddLine("- " .. x.name, 0.55, 0.55, 0.55) end
    end
  end
end
local function showLink(id)
  local a = byId(id)
  local tt = rawget(_G, "ItemRefTooltip")
  if not (a and tt) then return end
  if not tt:IsShown() then tt:SetOwner(UIParent, "ANCHOR_PRESERVE") end
  tt:ClearLines()
  ns.AchTooltip(tt, a)
  tt:Show()
end
ns._AchShowLink = showLink -- (tests)
do
  local EVENTS = { "CHAT_MSG_SAY", "CHAT_MSG_YELL", "CHAT_MSG_GUILD", "CHAT_MSG_OFFICER", "CHAT_MSG_PARTY", "CHAT_MSG_PARTY_LEADER",
    "CHAT_MSG_RAID", "CHAT_MSG_RAID_LEADER", "CHAT_MSG_INSTANCE_CHAT", "CHAT_MSG_INSTANCE_CHAT_LEADER", "CHAT_MSG_WHISPER",
    "CHAT_MSG_WHISPER_INFORM", "CHAT_MSG_CHANNEL" }
  local function filter(_, _, msg, ...)
    if not linksOn() then return false end
    local ok, new = pcall(ns.AchLinkify, msg)
    if ok and new then return false, new, ... end
    return false
  end
  ns._AchChatFilter = filter -- (tests)
  local add = (type(ChatFrameUtil) == "table" and ChatFrameUtil.AddMessageEventFilter) or rawget(_G, "ChatFrame_AddMessageEventFilter")
  if type(add) == "function" then for _, e in ipairs(EVENTS) do pcall(add, e, filter) end end
  -- Clic sur le lien (le jeu passe les liens « addon: » par SetItemRef)
  local function onLink(_, link, text, button)
    if not ns.isStr(link) then return end
    local id = link:match("^addon:FORGEVER:ach:(.+)$")
    if not id then return end
    local a = byId(id)
    if a and IsShiftKeyDown and IsShiftKeyDown() then ns.ShareAchievement(a) return end
    showLink(id)
  end
  ns._AchOnLink = onLink -- (tests)
  -- (suivi du jeu après son propre traitement, rien d'écrit chez lui : hooksecurefunc)
  if hooksecurefunc and rawget(_G, "SetItemRef") then hooksecurefunc("SetItemRef", function(link, text, button) pcall(onLink, nil, link, text, button) end) end
end

---------------------------------------------------------------------------
-- Suivi à l'écran (demandé le 19/12/2026) : « Suivre » sur un haut fait à faire (10 au plus, comme le jeu) ; une petite
-- fenêtre au look des bulles du jeu montre où tu en es. Clic : la fenêtre des hauts faits ; clic droit : ne plus suivre ;
-- glisser le titre : déplacer. Un haut fait obtenu quitte le suivi.
---------------------------------------------------------------------------
local TRACK_MAX = 10
local function trackOn() return on() and ns:ConfortOn("achTrack") end
local function tracked()
  local c = state()
  if not c then return {} end
  c.achTrack = type(c.achTrack) == "table" and c.achTrack or {}
  return c.achTrack
end
function ns.AchIsTracked(id) for _, x in ipairs(tracked()) do if x == id then return true end end return false end
function ns.AchTrack(id, want)
  local t = tracked()
  for i = #t, 1, -1 do if t[i] == id then table.remove(t, i) end end
  if want then
    if #t >= TRACK_MAX then
      if ns.Notice then ns.Notice(string.format(ns.FrEn("Tu suis déjà %d hauts faits : arrête d'en suivre un avant.", "You already track %d achievements: stop tracking one first."), TRACK_MAX)) end
      if ns.AchTrackRefresh then ns.AchTrackRefresh() end
      return false
    end
    t[#t + 1] = id
  end
  if ns.AchTrackRefresh then ns.AchTrackRefresh() end
  return true
end
local tracker
local function buildTracker()
  local f = CreateFrame("Frame", "FORGEVERAchievementTracker", UIParent, BackdropTemplateMixin and "TooltipBackdropTemplate" or nil)
  f:SetSize(240, 40)
  f:SetFrameStrata("MEDIUM")
  f:SetClampedToScreen(true)
  f:SetMovable(true)
  local pos = type(ns.db.achTrackPos) == "table" and ns.db.achTrackPos or nil
  if pos and ns.isNum(pos.x) and ns.isNum(pos.y) then f:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", pos.x, pos.y)
  else f:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -60, -320) end
  f.title = CreateFrame("Button", nil, f)
  f.title:SetPoint("TOPLEFT", 8, -6); f.title:SetPoint("TOPRIGHT", -8, -6); f.title:SetHeight(16)
  f.title.text = f.title:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  f.title.text:SetPoint("LEFT"); f.title.text:SetText(ns.FrEn("Hauts faits suivis", "Tracked achievements"))
  f.title:RegisterForDrag("LeftButton")
  f.title:SetScript("OnDragStart", function() f:StartMoving() end)
  f.title:SetScript("OnDragStop", function()
    f:StopMovingOrSizing()
    local l, t = f:GetLeft(), f:GetTop()
    if ns.isNum(l) and ns.isNum(t) then ns.db.achTrackPos = { x = math.floor(l + 0.5), y = math.floor(t + 0.5) } end
  end)
  f.title:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    GameTooltip:AddLine(ns.FrEn("Hauts faits suivis", "Tracked achievements"), 1, 0.82, 0)
    GameTooltip:AddLine(ns.FrEn("Glisser : déplacer. Clic sur un haut fait : la fenêtre des hauts faits ; clic droit : ne plus le suivre.", "Drag: move. Click an achievement: the achievements window; right-click: stop tracking it."), 1, 1, 1, true)
    GameTooltip:Show()
  end)
  f.title:SetScript("OnLeave", function() GameTooltip:Hide() end)
  f.entries = {}
  return f
end
local function trackEntry(i)
  local e = tracker.entries[i]
  if not e then
    e = CreateFrame("Button", nil, tracker)
    e:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    e.name = e:CreateFontString(nil, "OVERLAY", "GameFontNormal"); e.name:SetPoint("TOPLEFT"); e.name:SetPoint("TOPRIGHT"); e.name:SetJustifyH("LEFT")
    e.lines = e:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"); e.lines:SetPoint("TOPLEFT", e.name, "BOTTOMLEFT", 8, -2)
    e.lines:SetPoint("RIGHT"); e.lines:SetJustifyH("LEFT")
    e:SetScript("OnClick", function(self, button)
      if button == "RightButton" then ns.AchTrack(self.a.id, false) return end
      if ns.ShowAchievement then ns.ShowAchievement(self.a) end
    end)
    e:SetScript("OnEnter", function(self) GameTooltip:SetOwner(self, "ANCHOR_LEFT"); ns.AchTooltip(GameTooltip, self.a); GameTooltip:Show() end)
    e:SetScript("OnLeave", function() GameTooltip:Hide() end)
    tracker.entries[i] = e
  end
  return e
end
function ns.AchTrackRefresh()
  -- (coupé : rien de créé dans la sauvegarde)
  if not trackOn() then if tracker then tracker:Hide() end return end
  local c = state()
  local list = {}
  if c then
    local t = tracked()
    for i = #t, 1, -1 do
      local a = byId(t[i])
      -- (obtenu ou disparu de la liste : plus suivi)
      if not a or c.ach[a.id] then table.remove(t, i) end
    end
    for _, id in ipairs(t) do list[#list + 1] = byId(id) end
  end
  if #list == 0 then if tracker then tracker:Hide() end return end
  tracker = tracker or buildTracker()
  local y = -26
  for i, a in ipairs(list) do
    local e = trackEntry(i)
    e.a = a
    e.name:SetText(a.name)
    local lines = {}
    local crit = ns.AchCriteria(a)
    if #crit > 0 then
      local n = 0
      for _, x in ipairs(crit) do
        if not x.done then
          n = n + 1
          if n <= 4 then lines[#lines + 1] = "- " .. x.name end
        end
      end
      if n > 4 then lines[#lines + 1] = string.format(ns.FrEn("… et %d autres", "… and %d more"), n - 4) end
    else
      local v, goal
      if a.prog then local ok, a1, a2 = pcall(a.prog); if ok and ns.isNum(a1) and ns.isNum(a2) then v, goal = math.min(a1, a2), a2 end end
      lines[#lines + 1] = (v and goal and goal > 1) and ("- " .. ns.NumOrDash(v) .. " / " .. ns.NumOrDash(goal)) or ("- " .. (a.desc or ""))
    end
    e.lines:SetText(table.concat(lines, "\n"))
    local h = 14 + #lines * 12 + 4
    e:ClearAllPoints(); e:SetPoint("TOPLEFT", tracker, "TOPLEFT", 10, y); e:SetPoint("RIGHT", tracker, "RIGHT", -10, 0); e:SetHeight(h)
    e:Show()
    y = y - h - 4
  end
  for i = #list + 1, #tracker.entries do tracker.entries[i]:Hide() end
  tracker:SetHeight(-y + 6)
  tracker:Show()
end
ns._AchTracker = function() return tracker end -- (tests)

---------------------------------------------------------------------------
-- Onglet sur la fiche de personnage du jeu (21/12/2026, « remettre les hauts faits là où ils étaient dans le jeu officiel »)
---------------------------------------------------------------------------
-- Sous le dernier onglet du jeu (Statistiques, l'autre moitié de la fenêtre des hauts faits d'origine), avec le modèle même de
-- ces onglets : CharacterFrame.ModeTabs.Tabs (Blizzard_UIPanels_Game/Camelot/CharacterFrame.xml), LargeSideTabButtonTemplate
-- (SharedUIPanelTemplates.xml, branche forever). Rien n'est écrit dans la fenêtre du jeu.
local charTab
local function toggle()
  if ns.AchCharToggle then ns.AchCharToggle(charTab) return end -- (dans la fenêtre même : HubHautsFaits.lua)
  local h = WFOHubFrame
  if type(h) == "table" and h:IsShown() and h.page == "achievements" then h:Hide() else ns:ShowHub("achievements") end
end
local function placeTab()
  local m = type(CharacterFrame) == "table" and CharacterFrame.ModeTabs
  if not charTab or type(m) ~= "table" then return end
  local last
  for _, t in ipairs(type(m.Tabs) == "table" and m.Tabs or {}) do if t:IsShown() then last = t end end
  charTab:ClearAllPoints()
  if last then charTab:SetPoint("TOPLEFT", last, "BOTTOMLEFT", 0, -2) else charTab:SetPoint("TOPLEFT", m, "TOPLEFT") end
end
local function makeTab()
  local m = type(CharacterFrame) == "table" and CharacterFrame.ModeTabs
  if type(m) ~= "table" then return end
  if not charTab then
    local ok, b = pcall(CreateFrame, "Frame", nil, m, "LargeSideTabButtonTemplate")
    if not (ok and type(b) == "table" and type(b.Icon) == "table" and b.SetCustomOnMouseUpHandler) then return end
    charTab = b
    b.Icon:SetTexture(I .. "Achievement_Level_60")
    b:SetFillToInterior(true); b:SetChecked(false)
    b.tooltipText = ns.Tr("Hauts faits")
    b:SetCustomOnMouseUpHandler(function(_, button, inside) if button == "LeftButton" and inside then toggle() end end)
    CharacterFrame:HookScript("OnShow", function() if charTab:IsShown() then C_Timer.After(0, placeTab) end end)
    ns._AchCharTab = b -- (tests)
  end
  placeTab(); charTab:Show()
end
ns.ConfortWhen("achTab", function(yes)
  if yes then ns.ConfortCalm("achTab", function() if ns:ConfortOn("achTab") then makeTab() end end)
  elseif charTab then charTab:Hide(); if ns.AchCharClose then ns.AchCharClose() end end
end)
