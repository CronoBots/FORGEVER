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
  LIST[#LIST + 1] = { id = id, cat = "forgever", name = ns.FrEn(name[1], name[2]), desc = ns.FrEn(desc[1], desc[2]), icon = I .. icon, points = points, test = test, prog = prog }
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
    s = s:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("[%s%.,\194\160]", "")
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
function ns.AchievementCheck(silent)
  if not on() then return 0 end
  local c = state()
  if not c then return 0 end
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
        C_Timer.NewTicker(30, function() if not (InCombatLockdown and InCombatLockdown()) then pcall(ns.AchievementCheck) end end)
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
local function seen()
  ns.db.achSeen = type(ns.db.achSeen) == "table" and ns.db.achSeen or {}
  return ns.db.achSeen
end
function ns.AchievementGroupMessage(text, ch, sender)
  if not shareOn() then return nil end
  if ch ~= "PARTY" and ch ~= "RAID" and ch ~= "INSTANCE_CHAT" then return nil end
  local p, n, class = tostring(text):match("^1~P~(%d+)~(%d+)~(%u*)$")
  p, n = tonumber(p), tonumber(n)
  local name = ns.GuildClean and ns.GuildClean(sender, 60) or nil
  if not (p and n and p <= 5000 and n <= 500 and name) then return nil end
  if not name:find("-", 1, true) and GetNormalizedRealmName then name = name .. "-" .. (GetNormalizedRealmName() or "") end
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
  if not guildOnly then for name, v in pairs(type(ns.db.achSeen) == "table" and ns.db.achSeen or {}) do put(name, v.p, v.n, v.class) end end
  local out = {}
  for _, x in pairs(by) do if not guildOnly or x.guild then out[#out + 1] = x end end
  table.sort(out, function(a, b) if a.p ~= b.p then return a.p > b.p end return a.name < b.name end)
  return out
end
