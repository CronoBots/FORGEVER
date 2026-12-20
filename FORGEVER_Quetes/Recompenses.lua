local ADDON, ns = "FORGEVER", FORGEVER_NS -- (module Quêtes : la table partagée de FORGEVER, Data.lua)

-- FORGEVER — Ce que rapporte une quête (expérience, argent, objets, réputations) et si elle vaut le détour pour toi.
-- Données : RecompensesData.lua (QuestieDB Forever, GPL-3.0). Pour les quêtes de ton journal, les chiffres du jeu.
-- L'argent n'est dans aucune base : il est retenu quand le jeu le montre (fenêtre d'une quête, journal).
-- Demandé le 11/12/2026 : « indiquer quelle quête rapporte combien d'argent, d'objets, de réputation, et ce qui est
-- intéressant à faire ou non ».

local floor, max, min, tonumber = math.floor, math.max, math.min, tonumber
local function num(v) return ns.isNum(v) and v or nil end
local function ask(f, ...)
  if type(f) ~= "function" then return nil end
  local ok, a = pcall(f, ...)
  if ok then return a end
end
-- Dans un calcul en arrière-plan (la tournée, Chemins.lua) : rend la main au jeu quand l'image a assez duré.
-- Ailleurs (une infobulle), ne fait rien. (Jamais appelé sous un pcall : Lua 5.1 ne sait pas y faire une pause.)
local function breathe() local C = ns.Chemins; if C and C.breathe then C.breathe() end end

---------------------------------------------------------------------------
-- Lecture de la base, quête par quête (gardée)
---------------------------------------------------------------------------
local entries, buckets = {}, {}
local function entry(id)
  local e = entries[id]
  if e ~= nil then return e or nil end
  local b = floor(id / 256)
  local s = buckets[b]
  if not s then
    local raw = ns.QUEST_REWARDS and ns.QUEST_REWARDS[b]
    s = type(raw) == "string" and (";" .. raw) or ""
    buckets[b] = s
  end
  local lvl, lead, xp, reps, items = s:match(";" .. id .. ":(%d+)(%+?):(%d+):([^:;]*):([^;]*)")
  -- Objets de Forever que QuestieDB ne connaît pas encore (RecompensesForever.lua) : en plus, ou la ligne entière
  local plus = ns.QUEST_REWARDS_PLUS and ns.QUEST_REWARDS_PLUS[id]
  local pLvl, pXp, pReps, pItems
  if type(plus) == "string" then pLvl, pXp, pReps, pItems = plus:match("^(%d+):(%d+):([^:]*):(.*)$") end
  if not lvl then
    if not pLvl then entries[id] = false; return nil end
    lvl, lead, xp, reps, items = pLvl, "", pXp, pReps, ""
  end
  e = { lvl = tonumber(lvl), leads = lead == "+", xp = tonumber(xp) or 0, reps = {}, items = {} }
  for f, p in reps:gmatch("(%d+)=(%-?%d+)") do e.reps[#e.reps + 1] = { fac = tonumber(f), pts = tonumber(p) } end
  local seen = {}
  for i in (items .. "," .. (pItems or "")):gmatch("%d+") do
    i = tonumber(i)
    if not seen[i] then seen[i] = true; e.items[#e.items + 1] = i end
  end
  entries[id] = e
  return e
end

-- Objets donnés par une quête (au choix ou en plus, QuestieDB) : { id, … }
function ns.QuestRewardIds(id)
  local e = entry(tonumber(id) or 0)
  return e and e.items or {}
end

---------------------------------------------------------------------------
-- Expérience pour toi : moins si la quête est en dessous de ton niveau (règle de Classic : pleine jusqu'à 5 niveaux
-- d'écart, puis 80, 60, 40, 20 et 10 %), rien au niveau maximum. Arrondie comme le jeu l'affiche.
---------------------------------------------------------------------------
local function maxLevel()
  return num(ask(GetMaxLevelForPlayerExpansion)) or num(ask(GetMaxPlayerLevel)) or 60
end
local function rounded(x)
  local step = x <= 100 and 5 or x <= 500 and 10 or x <= 1000 and 25 or 50
  return floor(x / step + 0.5) * step
end
function ns.QuestXPFor(qLevel, base, level)
  level = level or num(ask(UnitLevel, "player")) or 1
  if level >= maxLevel() or not num(base) or base <= 0 then return 0 end
  if not num(qLevel) or qLevel <= 0 then qLevel = level end
  local f = min(10, max(1, 2 * (qLevel - level) + 20)) / 10
  return f >= 1 and base or rounded(base * f)
end

---------------------------------------------------------------------------
-- Argent : retenu quand le jeu le montre
---------------------------------------------------------------------------
local function moneyDB()
  ns.db.questMoney = ns.db.questMoney or {}
  return ns.db.questMoney
end
local function learnMoney(id, copper)
  id, copper = num(id), num(copper)
  if id and id > 0 and copper and copper >= 0 and ns.db then moneyDB()[id] = copper end
end
local function seenQuest()
  local id = num(ask(GetQuestID))
  if id and id > 0 then learnMoney(id, ask(GetRewardMoney)) end
end
ns.ConfortEvent("questValue", "QUEST_DETAIL", seenQuest)
ns.ConfortEvent("questValue", "QUEST_COMPLETE", seenQuest)

---------------------------------------------------------------------------
-- Réputations qui t'apportent quelque chose : celles dont l'intendant vend une amélioration que tu peux porter et pas
-- encore acheter (RepReqsData.lua). Refait quand ton équipement, ta spé ou ton niveau change.
---------------------------------------------------------------------------
local useful = {}
local function usefulFactions(level)
  if useful.gen == ns.valGen and useful.level == level then return useful.set end
  local set, n = {}, 0
  for item, req in pairs(ns.REP_REQS or {}) do
    n = n + 1
    if n % 16 == 0 then breathe() end
    local d = ns.DBItem(item)
    if d and d.loc and ns:CanWear(d) then
      local need = 0
      for _, lvl in tostring(req):gmatch("(%d+):(%d+)") do need = max(need, tonumber(lvl) or 0) end
      local diff = ns:UpgradeGain("wfo:" .. item)
      if diff and diff > 0.05 then
        for f in tostring(req):gmatch("(%d+):%d+") do
          f = tonumber(f)
          set[f] = set[f] or {}
          set[f][#set[f] + 1] = { item = item, need = need }
        end
      end
    end
  end
  useful.gen, useful.level, useful.set = ns.valGen, level, set
  return set
end
-- Cette réputation te rapproche-t-elle d'une amélioration ? (l'objet, s'il y en a une)
local function repHelps(fac, level)
  local list = usefulFactions(level)[fac]
  if not list then return nil end
  local standing = ns:FactionStanding(fac) or 4
  if standing >= 8 then return nil end
  for _, x in ipairs(list) do if standing < x.need then return x.item end end
  return nil
end

---------------------------------------------------------------------------
-- La valeur d'une quête pour toi
---------------------------------------------------------------------------
-- { xp, money, items (nombre), best = { id, gain, pct }, reps = { { fac, pts, name, helps } }, leads, tier, why }
-- tier : « top » (un objet qui t'améliore, une réputation qui te rapproche d'une amélioration, ou beaucoup
-- d'expérience pour ton niveau), « low » (presque rien : très peu d'expérience, ni objet ni réputation utiles, et elle
-- n'ouvre aucune suite) ou « ok ». nil : quête inconnue de la base.
local TOP_XP, LOW_XP = 1.2, 0.35
-- Un objet que tu peux porter : son lien (« wfo:… » pour la base de l'addon, sinon celui du jeu) ; pending : le jeu
-- ne le connaît pas encore (demandé : la quête sera revue au prochain passage)
local function wearable(item)
  local d = ns.DBItem(item)
  if d then return ns:CanWear(d) and ("wfo:" .. item) or nil end
  local GetInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo
  if not GetInfo then return nil end
  local ok, _, link, _, _, minLevel, _, _, _, loc, _, _, cls, sub = pcall(GetInfo, item)
  if not (ok and ns.isStr(link)) then
    if C_Item and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, item) end
    return nil, true
  end
  if not ns.isStr(loc) or loc == "" or loc == "INVTYPE_NON_EQUIP_IGNORE" or not ns.LOC_SLOTS or not ns.LOC_SLOTS[loc] then return nil end
  if not ns:CanWear({ req = num(minLevel) or 0, mask = 0, fac = 0, cls = num(cls) or 0, sub = num(sub) or 0, loc = loc }) then return nil end
  return link
end
local memo, memoGen = {}, nil
function ns.QuestValue(id, qLevel)
  id = num(id)
  if not id then return nil end
  local e = entry(id)
  if not e then return nil end
  local level = num(ask(UnitLevel, "player")) or 1
  local gen = level .. ":" .. tostring(ns.valGen) .. ":" .. tostring(useful.rep or 0)
  if memoGen ~= gen then wipe(memo); memoGen = gen end
  local v = memo[id]
  if v then return v end
  local top = level >= maxLevel()
  if not num(qLevel) or qLevel <= 0 then qLevel = e.lvl > 0 and e.lvl or level end
  v = { id = id, leads = e.leads, items = #e.items, reps = {} }
  -- Dans ton journal : les chiffres du jeu
  local inLog = C_QuestLog and C_QuestLog.GetLogIndexForQuestID and num(ask(C_QuestLog.GetLogIndexForQuestID, id))
  local gameXP = inLog and num(ask(GetQuestLogRewardXP, id))
  v.xp = gameXP or ns.QuestXPFor(qLevel, e.xp, level)
  -- (0 dans la base : expérience pas encore relevée, pas « aucune »)
  local knownXP = gameXP ~= nil or e.xp > 0
  if inLog then learnMoney(id, ask(GetQuestLogRewardMoney, id)) end
  -- Objets : le meilleur pour toi
  local pending = false
  for _, item in ipairs(e.items) do
    breathe()
    local link, wait = wearable(item)
    pending = pending or wait
    local diff, pct
    if link then diff, pct = ns:UpgradeGain(link) end
    if diff and diff > 0.05 and (not v.best or diff > v.best.gain) then v.best = { id = item, gain = diff, pct = pct or 0 } end
  end
  local helps
  for _, r in ipairs(e.reps) do
    local h = r.pts > 0 and repHelps(r.fac, level) or nil
    helps = helps or h
    v.reps[#v.reps + 1] = { fac = r.fac, pts = r.pts, name = ns.FactionName(r.fac), helps = h }
  end
  local ref = ns.QUEST_XP_REF and ns.QUEST_XP_REF[min(max(level, 1), 60)] or 0
  if v.best then v.tier, v.why = "top", "item"
  elseif helps then v.tier, v.why = "top", "rep"
  elseif not top and ref > 0 and v.xp >= TOP_XP * ref then v.tier, v.why = "top", "xp"
  elseif e.leads then v.tier = "ok"
  elseif not top and knownXP and v.xp < LOW_XP * ref then v.tier, v.why = "low", "xp"
  elseif top and qLevel < level - 8 then v.tier, v.why = "low", "grey"
  else v.tier = "ok" end
  if not pending then memo[id] = v end
  return v
end
-- Une réputation a bougé : les verdicts sont refaits
ns.ConfortEvent("questValue", "UPDATE_FACTION", function() useful.rep = (useful.rep or 0) + 1 end)

---------------------------------------------------------------------------
-- Texte : une étoile (celle des marques de raid : les polices du jeu n'ont pas « ★ ») ou « peu utile » après le nom,
-- puis une ligne courte des récompenses
---------------------------------------------------------------------------
ns.QUEST_STAR = "|TInterface\\TargetingFrame\\UI-RaidTargetingIcon_1:0|t"
function ns.QuestValueMark(v)
  if not v then return "" end
  if v.tier == "top" then return " " .. ns.QUEST_STAR end
  if v.tier == "low" then return " |cff9d9d9d(" .. ns.FrEn("peu utile", "not worth it") .. ")|r" end
  return ""
end
function ns.QuestValueText(v)
  if not v then return nil end
  local parts = {}
  if v.xp and v.xp > 0 then parts[#parts + 1] = ns.BigNum(v.xp) .. " XP" end
  -- (l'argent est relu à chaque fois : appris pendant que le verdict est gardé)
  local money = ns.db and ns.db.questMoney and ns.db.questMoney[v.id]
  if money and money > 0 and ns.MoneyShort then parts[#parts + 1] = ns.MoneyShort(money) end
  local shown = 0
  for _, r in ipairs(v.reps) do
    if r.name and shown < 2 then
      shown = shown + 1
      local t = r.name .. " " .. (r.pts > 0 and "+" or "") .. ns.BigNum(r.pts)
      parts[#parts + 1] = r.helps and ("|cff00ff00" .. t .. "|r") or t
    end
  end
  if v.best then
    parts[#parts + 1] = ns:ItemLinkOrName(v.best.id) .. string.format(" |cff00ff00+%.0f %%|r", v.best.pct)
  elseif v.items > 0 then
    parts[#parts + 1] = v.items == 1 and ns.FrEn("1 objet", "1 item") or string.format(ns.FrEn("%d objets", "%d items"), v.items)
  end
  if #parts == 0 then return nil end
  return table.concat(parts, " · ")
end
-- Lignes d'infobulle sous le nom d'une quête (rien si l'option est coupée ou la quête inconnue)
function ns.QuestValueLine(tip, id, qLevel, indent)
  if not ns:ConfortOn("questValue") then return 0 end
  local text = ns.QuestValueText(ns.QuestValue(id, qLevel))
  if not text then return 0 end
  tip:AddLine((indent or "      ") .. text, 0.72, 0.74, 0.78, true)
  return 1
end
ns._QuestValue = { entry = entry, useful = function() return usefulFactions(num(ask(UnitLevel, "player")) or 1) end } -- (tests)
