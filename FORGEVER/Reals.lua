local _, ns = ...

-- Réaux de Terremine : la monnaie des boss de donjon (niveau 55 et plus), une fois par boss et par jour, à dépenser chez
-- Pix Xizzix à Baie-du-Butin. Ici : combien tu en as, quels boss t'en ont déjà donné aujourd'hui, et ce que chacun donne.
--   * monnaie 3469 et son plafond : table CurrencyTypes du client Forever (wago.tools), lus dans le jeu ;
--   * boss : ceux que Wowhead Forever donne pour l'objet 226404 (quête 83934), et ceux des deux donjons de Forever. Les
--     guides ne sont pas d'accord sur tous : l'addon retient ce que tes boss donnent vraiment (combien, ou jamais rien) ;
--   * remise à zéro : celle des quêtes du jour, demandée au jeu (C_DateAndTime) ;
--   * prix : lus chez le marchand à ta première visite ; avant, ceux des guides (Wowhead, forg.gg, 21/11/2026).
local CUR, ITEM, SELLER = 3469, 226404, 227853
ns.REAL_CURRENCY, ns.REAL_SELLER = CUR, SELLER
local GIVERS = {}
for n in ([[1853 5709 5710 8983 9016 9017 9019 9033 9056 9156 9196 9236 9237 9502 9537 9568 9816 9938 10220 10268 10363 10429 10430
  10432 10433 10435 10436 10437 10438 10439 10440 10502 10503 10504 10505 10506 10507 10508 10516 10584 10596 10808 10811 10812
  10901 10997 11032 11058 11143 11261 11486 11487 11488 11489 11490 11492 11496 11501 11622 13280 14327 14354]]):gmatch("%d+") do GIVERS[tonumber(n)] = true end
local ALL_BOSSES = { [16554] = true, [16667] = true } -- (Repaire des Noiregueules, Terrasse du Façonneur : tous leurs boss)
-- Quêtes de la semaine de Pix Xizzix, et les boss qui donnent leurs objets
ns.REAL_QUESTS = { { 96075, { 10363, 9568, 9019 } }, { 96076, { 11492, 11486, 11501 } }, { 96088, { 5709, 247234, 261809 } } }

local function now() return ns.ServerNow() end
local function store()
  local db = ns.db
  if not db then return nil end
  db.reals = db.reals or { gives = {}, none = {}, costs = {}, days = {} }
  return db.reals
end
-- Journée de ce personnage : vidée à la remise à zéro des quêtes du jour
local function day()
  local s = store()
  if not (s and ns.charKey) then return nil end
  local d = s.days[ns.charKey]
  if not d or now() >= (d.reset or 0) then
    local left = C_DateAndTime and C_DateAndTime.GetSecondsUntilDailyReset and C_DateAndTime.GetSecondsUntilDailyReset()
    d = { reset = now() + (ns.isNum(left) and left > 0 and left or 86400), got = {} }
    s.days[ns.charKey] = d
  end
  return d
end
function ns:RealReset() local d = day(); return d and d.reset end

-- Combien tu en as, et le plafond du jeu
function ns:RealCount()
  local ok, i = pcall(function() return C_CurrencyInfo.GetCurrencyInfo(CUR) end)
  i = ok and type(i) == "table" and i or {}
  return ns.isNum(i.quantity) and i.quantity or 0, ns.isNum(i.maxQuantity) and i.maxQuantity > 0 and i.maxQuantity or nil, ns.isStr(i.name) and i.name or nil, i.iconFileID
end

-- Ce boss en donne ? Renvoie combien, et vrai si on l'a vu en donner. nil : non (raid, petit boss, jamais rien eu)
function ns:RealGives(npc, zid)
  local s = store()
  if not s or npc == 0 then return nil end -- (0 : butin des monstres de l'instance, pas un boss)
  if s.gives[npc] then return s.gives[npc], true end
  if (s.none[npc] or 0) >= 2 then return nil end
  if GIVERS[npc] or (zid and ALL_BOSSES[ns.WingParent(zid)] and not ns.IsRareBoss(npc)) then return 1, false end
end
function ns:RealGot(npc) local d = day(); return d and d.got[npc] end

-- Donjons qui en donnent : { zid, name, left = {boss…}, done = {boss…}, sure = nombre de Réaux encore possibles }
function ns:RealDungeons()
  local out = {}
  for zid, z in pairs(self:InstanceIndex()) do
    if not ns.IsRaidInstance(zid) and (self:InstanceOpen(zid)) then
      local x = { zid = zid, name = ns.InstanceName(zid), left = {}, done = {}, n = 0 }
      for npc in pairs(z.bosses) do
        local g = self:RealGives(npc, zid)
        if g then
          local b = { npc = npc, name = ns.NpcName(npc) or "?", gives = g, rare = ns.IsRareBoss(npc), got = self:RealGot(npc) }
          if b.got then x.done[#x.done + 1] = b else x.left[#x.left + 1] = b; if not b.rare then x.n = x.n + g end end
        end
      end
      local by = function(a, b) local x, y = ns.BossTurn(a.npc) or 1e6 + a.npc, ns.BossTurn(b.npc) or 1e6 + b.npc; if x ~= y then return x < y end return a.npc < b.npc end
      table.sort(x.left, by); table.sort(x.done, by)
      if #x.left + #x.done > 0 then out[#out + 1] = x end
    end
  end
  table.sort(out, function(a, b) if a.n ~= b.n then return a.n > b.n end return a.name < b.name end)
  return out
end

local PRICE = { INVTYPE_WAIST = 100, INVTYPE_TRINKET = 125, INVTYPE_FINGER = 75, INVTYPE_CLOAK = 75, INVTYPE_RELIC = 50 }
-- Prix d'un objet du marchand : le vrai s'il a été vu, sinon celui des guides (2e valeur : vrai = lu chez lui)
function ns:RealCost(id)
  local s = store()
  if s and s.costs[id] then return s.costs[id], true end
  local d = ns.DBItem(id)
  if not d or not tostring(d.src):find(":" .. SELLER, 1, true) then return nil end
  local c = PRICE[d.loc or ""]
  if c then return c, false end
end
-- Tout ce qu'il vend : { id, cost, seen, gain }
function ns:RealShop()
  local s, out, has = store(), {}, {}
  local function add(id)
    if has[id] then return end
    has[id] = true
    local cost, seen = self:RealCost(id)
    if cost then
      local d = ns.DBItem(id)
      local gain = d and d.loc and self:CanWear(d, self:PlayerInfo().level) and self:UpgradeGain("wfo:" .. id) or nil
      out[#out + 1] = { id = id, cost = cost, seen = seen, gain = gain }
    end
  end
  for id in pairs(s and s.costs or {}) do add(id) end
  for id, raw in pairs(ns.ITEMS_DB or {}) do if type(raw) == "string" and raw:find(":" .. SELLER, 1, true) then add(id) end end
  table.sort(out, function(a, b)
    local ga, gb = a.gain or -1e9, b.gain or -1e9
    if ga ~= gb then return ga > gb end
    if a.cost ~= b.cost then return a.cost > b.cost end
    return a.id < b.id
  end)
  return out
end

---------------------------------------------------------------------------
-- Suivi : le corps fouillé dit quel boss a donné combien ; sinon le compteur du jeu, pour le dernier boss vaincu
---------------------------------------------------------------------------
local last, seen = nil, {} -- last = { npc, t } : dernier boss vaincu ou fouillé ; seen : corps déjà comptés
local function bossNpc(guid)
  local npc = ns.isStr(guid) and tonumber(guid:match("^%a+%-%d+%-%d+%-%d+%-%d+%-(%d+)%-"))
  return npc
end
local function gave(npc, n)
  local s, d = store(), day()
  if not (s and d and npc) then return end
  n = math.max(1, tonumber(n) or 1)
  s.gives[npc], s.none[npc] = math.max(s.gives[npc] or 0, n), nil
  if not d.got[npc] then
    d.got[npc] = n
    ns:RefreshHubSoon("reals")
    if ns.DungeonWindowSoon then ns.DungeonWindowSoon() end
  end
end
ns._RealGave = gave
local function isReal(i)
  local ok, _, _, n, cur = pcall(GetLootSlotInfo, i)
  if ok and ns.isNum(cur) and cur == CUR then return ns.isNum(n) and n or 1 end
  local okL, link = pcall(GetLootSlotLink, i)
  if okL and ns.isStr(link) and (link:find("item:" .. ITEM, 1, true) or link:find("currency:" .. CUR, 1, true)) then return ok and ns.isNum(n) and n or 1 end
end
local function looted()
  if not (GetNumLootItems and GetLootSlotInfo and IsInInstance and IsInInstance()) then return end
  local corpses, found = {}, false
  for i = 1, GetNumLootItems() or 0 do
    local ok, guid = false, nil
    if GetLootSourceInfo then ok, guid = pcall(GetLootSourceInfo, i) end
    guid = ok and ns.isStr(guid) and guid or nil
    local npc = guid and bossNpc(guid)
    if npc then corpses[guid] = npc end
    local n = isReal(i)
    if n then found = true; gave(npc or (last and now() - last.t < 180 and last.npc), n) end
  end
  -- Un boss attendu qui n'en donne pas (et pas déjà donné aujourd'hui) : retenu ; deux fois, il quitte la liste
  local s, _, size = store(), IsInInstance()
  for guid, npc in pairs(corpses) do
    if not seen[guid] then
      seen[guid] = true
      if GIVERS[npc] or s.gives[npc] then last = { npc = npc, t = now() } end
      local count, max = ns:RealCount()
      if not found and size == "party" and not s.gives[npc] and GIVERS[npc] and not ns:RealGot(npc) and not (max and count >= max)
        and (UnitLevel("player") or 0) >= 60 then
        C_Timer.After(3, function() if not s.gives[npc] then s.none[npc] = (s.none[npc] or 0) + 1 end end) -- (le compteur du jeu a le temps de répondre)
      end
    end
  end
end

-- Chez le marchand : ses vrais prix
local function merchant()
  if not (GetMerchantItemCostInfo and GetMerchantItemCostItem and GetMerchantItemLink and GetMerchantNumItems) then return end
  local s = store()
  for i = 1, s and GetMerchantNumItems() or 0 do
    local link = GetMerchantItemLink(i)
    local id = ns.isStr(link) and tonumber(link:match("item:(%d+)"))
    if id and (GetMerchantItemCostInfo(i) or 0) == 1 then
      local ok, _, n, cost = pcall(GetMerchantItemCostItem, i, 1)
      if ok and ns.isNum(n) and n > 0 and ns.isStr(cost) and (cost:find("item:" .. ITEM, 1, true) or cost:find("currency:" .. CUR, 1, true)) then s.costs[id] = n end
    end
  end
end

local f = CreateFrame("Frame")
for _, e in ipairs({ "LOOT_READY", "LOOT_OPENED", "ENCOUNTER_END", "CURRENCY_DISPLAY_UPDATE", "MERCHANT_SHOW", "MERCHANT_UPDATE" }) do pcall(f.RegisterEvent, f, e) end
f:SetScript("OnEvent", function(_, e, a, _, c, _, won)
  if not (ns.db and ns.charKey) then return end
  if e == "ENCOUNTER_END" then
    local npc = ns.isNum(a) and won == 1 and ns.ENCOUNTER_BOSS and ns.ENCOUNTER_BOSS[a]
    if npc then last = { npc = npc, t = now() } end
  elseif e == "CURRENCY_DISPLAY_UPDATE" then
    if not (ns.isNum(a) and a == CUR) then return end
    -- Reçu sans corps fouillé (coffre, butin ramassé par le groupe) : il vient du dernier boss
    if ns.isNum(c) and c > 0 and last and now() - last.t < 180 and IsInInstance and IsInInstance() and not ns:RealGot(last.npc) then gave(last.npc, c) end
    ns:RefreshHubSoon("reals")
  elseif e:find("^MERCHANT") then pcall(merchant)
  else pcall(looted) end
end)
