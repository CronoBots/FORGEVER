local ADDON, ns = ...

-- Banque de guilde : contenu et journal des dépôts / retraits.
--  * Banque de guilde du jeu (si le client l'a) : contenu des onglets et journaux du jeu, relus à chaque ouverture.
--    Le jeu ne garde que les 25 dernières opérations par onglet : l'addon les conserve toutes.
--  * Rien d'autre : les sacs et la banque personnelle des joueurs ne sont jamais lus ni partagés (seule la banque
--    de guilde du jeu est commune). L'ancien « personnage banque » (3.8) est retiré.
-- Tout est envoyé au site par le synchroniseur (onglet Guilde > Banque).

local MAX_LOG = 4000
local KINDS = { deposit = "Dépôt", withdraw = "Retrait", move = "Déplacement", repair = "Réparation",
  withdrawForTab = "Retrait", buyTab = "Achat d'onglet", depositSummary = "Dépôt" }
ns.GBANK_KINDS = KINDS

local function realmKey()
  local g = IsInGuild and IsInGuild() and GetGuildInfo and GetGuildInfo("player")
  return g or "?"
end

function ns:GBank()
  self.db.gbank = self.db.gbank or {}
  local g = realmKey()
  local b = self.db.gbank[g]
  if not b then b = { log = {}, contents = {} }; self.db.gbank[g] = b end
  return b
end

local function itemIdOf(link)
  return ns.isStr(link) and tonumber(link:match("item:(%d+)")) or nil
end

local function addLog(e)
  local b = ns:GBank()
  e.t = e.t or time()
  table.insert(b.log, e)
  while #b.log > MAX_LOG do table.remove(b.log, 1) end
end

-- Combien la banque de guilde (toutes sources) en contient
function ns:GuildBankCount(id)
  if not (self.db and IsInGuild and IsInGuild()) then return 0 end
  local n = 0
  for _, c in pairs(self:GBank().contents) do n = n + ((c.items or {})[id] or 0) end
  return n
end

---------------------------------------------------------------------------
-- Banque de guilde du jeu
---------------------------------------------------------------------------
local function hasGuildBank() return GetNumGuildBankTabs and GetGuildBankItemLink and true or false end
ns.HasGuildBank = hasGuildBank

-- Heure approximative d'une ligne du journal du jeu (il donne « il y a N ans/mois/jours/heures »)
local function agoToTime(y, m, d, h)
  local secs = (((tonumber(y) or 0) * 365 + (tonumber(m) or 0) * 30 + (tonumber(d) or 0)) * 24 + (tonumber(h) or 0)) * 3600
  return math.floor((time() - secs) / 3600) * 3600
end

-- Fusion d'une lecture du journal du jeu : seules les lignes nouvelles sont ajoutées. Une même opération peut
-- dériver d'une heure entre deux lectures ; deux opérations identiques dans la même heure restent deux lignes.
local function mergeGameLog(entries)
  local b = ns:GBank()
  local have = {}
  for _, e in ipairs(b.log) do
    if e.via == "jeu" then
      local k = e.base .. "@" .. e.t
      have[k] = (have[k] or 0) + 1
    end
  end
  local added = 0
  for _, e in ipairs(entries) do
    local found
    for _, dt in ipairs({ 0, -3600, 3600 }) do
      local k = e.base .. "@" .. (e.t + dt)
      if (have[k] or 0) > 0 then have[k] = have[k] - 1; found = true; break end
    end
    if not found then addLog(e); added = added + 1 end
  end
  if added > 0 then table.sort(b.log, function(x, y) return (x.t or 0) < (y.t or 0) end) end
  return added
end

function ns:ReadGuildBankLogs()
  if not hasGuildBank() then return end
  local entries = {}
  local tabs = GetNumGuildBankTabs() or 0
  for tab = 1, tabs do
    for i = 1, (GetNumGuildBankTransactions and GetNumGuildBankTransactions(tab)) or 0 do
      local ok, kind, who, link, count, tab1, tab2, y, m, d, h = pcall(GetGuildBankTransaction, tab, i)
      if ok and kind then
        local id = itemIdOf(link)
        local e = { kind = kind, who = who or "?", item = id, qty = tonumber(count) or 1, tab = tab1 or tab,
          tab2 = tab2, via = "jeu", t = agoToTime(y, m, d, h) }
        e.base = table.concat({ kind, e.who, id or 0, e.qty, e.tab or 0, tab2 or 0 }, ":")
        entries[#entries + 1] = e
      end
    end
  end
  for i = 1, (GetNumGuildBankMoneyTransactions and GetNumGuildBankMoneyTransactions()) or 0 do
    local ok, kind, who, amount, y, m, d, h = pcall(GetGuildBankMoneyTransaction, i)
    if ok and kind then
      local e = { kind = kind, who = who or "?", money = tonumber(amount) or 0, via = "jeu", t = agoToTime(y, m, d, h) }
      e.base = table.concat({ kind, e.who, "or", e.money }, ":")
      entries[#entries + 1] = e
    end
  end
  return mergeGameLog(entries)
end

function ns:ReadGuildBankContents()
  if not hasGuildBank() then return end
  local items = {}
  local tabs = GetNumGuildBankTabs() or 0
  local names = {}
  for tab = 1, tabs do
    local okT, name, _, viewable = pcall(GetGuildBankTabInfo, tab)
    names[tab] = okT and name or ("Onglet " .. tab)
    if not okT or viewable ~= false then
      for slot = 1, (MAX_GUILDBANK_SLOTS_PER_TAB or 98) do
        local link = GetGuildBankItemLink(tab, slot)
        local id = itemIdOf(link)
        if id then
          local _, count = GetGuildBankItemInfo(tab, slot)
          items[id] = (items[id] or 0) + (tonumber(count) or 1)
        end
      end
    end
  end
  local b = self:GBank()
  b.contents["Banque de guilde"] = { items = items, money = GetGuildBankMoney and GetGuildBankMoney() or 0, t = time(), tabs = names }
  -- Partagé avec la guilde : chacun voit le contenu vu en dernier par n'importe quel membre
  self:ShareGuildBank()
end

---------------------------------------------------------------------------
-- Partage du contenu entre membres (canal caché de la guilde) : t^or^id:n,id:n,…
-- Chacun garde la copie la plus récente, avec le nom de celui qui l'a vue.
---------------------------------------------------------------------------
local MAX_IDS = 700
local shareTimer, lastShared = false, 0
local function encodeContents(c)
  local parts = {}
  for id, n in pairs(c.items or {}) do
    if #parts >= MAX_IDS then break end
    parts[#parts + 1] = id .. ":" .. n
  end
  table.sort(parts)
  return math.floor(c.t or 0) .. "^" .. math.floor(c.money or 0) .. "^" .. table.concat(parts, ",")
end
-- Envoi groupé : quelques secondes après la dernière modification, au plus une fois par minute
function ns:ShareGuildBank()
  if not (ns._guildSend and IsInGuild and IsInGuild()) or shareTimer then return end
  shareTimer = true
  local wait = math.max(5, lastShared + 60 - GetTime())
  C_Timer.After(wait, function()
    shareTimer, lastShared = false, GetTime()
    local c = ns:GBank().contents["Banque de guilde"]
    if c and not c.who then ns._guildSend("K", encodeContents(c)) end
  end)
end
-- Quelqu'un arrive : on lui renvoie le contenu, seulement si on l'a vu soi-même depuis moins de 7 jours
function ns:GuildBankResend()
  local c = self:GBank().contents["Banque de guilde"]
  if c and not c.who and (c.t or 0) > time() - 7 * 86400 and ns._guildSend then ns._guildSend("K", encodeContents(c)) end
end
-- Réception : gardée si plus récente que la nôtre ; objets et quantités vérifiés
function ns:GuildBankMessage(sender, payload)
  local t, money, list = strsplit("^", payload)
  t, money = tonumber(t), tonumber(money)
  if not (t and money and list) or t > time() + 600 or t < time() - 60 * 86400 or money < 0 or money > 1e12 then return end
  local b = self:GBank()
  local cur = b.contents["Banque de guilde"]
  if cur and (cur.t or 0) >= t then return end
  local items, n = {}, 0
  for id, c in list:gmatch("(%d+):(%d+)") do
    id, c = tonumber(id), tonumber(c)
    n = n + 1
    if n > MAX_IDS then break end
    if id > 0 and id < 10000000 and c > 0 and c < 1000000 then items[id] = c end
  end
  b.contents["Banque de guilde"] = { items = items, money = math.floor(money), t = t, who = ns.GuildClean and ns.GuildClean(sender, 60) or sender }
end

function ns:QueryGuildBank()
  if not hasGuildBank() then return end
  for tab = 1, (GetNumGuildBankTabs() or 0) do
    if QueryGuildBankTab then pcall(QueryGuildBankTab, tab) end
    if QueryGuildBankLog then pcall(QueryGuildBankLog, tab) end
  end
  if QueryGuildBankLog then pcall(QueryGuildBankLog, (MAX_GUILDBANK_TABS or 8) + 1) end -- journal de l'or
end

---------------------------------------------------------------------------
-- Personnage « banque » de la guilde
---------------------------------------------------------------------------
function ns:IsBankAlt() return false end
function ns:ToggleBankAlt() end
function ns:UpdateBankAltContents() end

-- Courrier : ce que l'on retire d'un message (objet ou or) est un dépôt de l'expéditeur
local function hookMail()
  local function fromInbox(index, attach)
    if not ns.db or not ns:IsBankAlt() or not GetInboxHeaderInfo then return end
    local _, _, sender, _, money = GetInboxHeaderInfo(index)
    if attach then
      local link = GetInboxItemLink and GetInboxItemLink(index, attach)
      local _, _, _, count = GetInboxItem(index, attach)
      local id = itemIdOf(link)
      if id then addLog({ kind = "deposit", who = sender or "?", item = id, qty = tonumber(count) or 1, via = "courrier" }) end
    elseif (money or 0) > 0 then
      addLog({ kind = "deposit", who = sender or "?", money = money, via = "courrier" })
    end
  end
  if TakeInboxItem then hooksecurefunc("TakeInboxItem", function(i, a) pcall(fromInbox, i, a) end) end
  if TakeInboxMoney then hooksecurefunc("TakeInboxMoney", function(i) pcall(fromInbox, i, nil) end) end
  if AutoLootMailItem then
    -- Tout prendre : simple écoute après l'appel (jamais de remplacement d'une fonction du jeu, qui « contaminerait »
    -- l'interface de Blizzard) ; le serveur retire le message après coup, il est encore lisible à cet instant
    hooksecurefunc("AutoLootMailItem", function(i)
      pcall(function()
        for a = 1, (ATTACHMENTS_MAX_RECEIVE or 16) do if GetInboxItemLink(i, a) then fromInbox(i, a) end end
        fromInbox(i, nil)
      end)
    end)
  end
  -- Envoi : retrait au profit du destinataire
  if SendMail then
    hooksecurefunc("SendMail", function(to)
      if not ns.db or not ns:IsBankAlt() then return end
      pcall(function()
        for a = 1, (ATTACHMENTS_MAX_SEND or 12) do
          local link = GetSendMailItemLink and GetSendMailItemLink(a)
          local id = itemIdOf(link)
          if id then
            local _, _, _, count = GetSendMailItem(a)
            addLog({ kind = "withdraw", who = to or "?", item = id, qty = tonumber(count) or 1, via = "courrier" })
          end
        end
        local m = GetSendMailMoney and GetSendMailMoney() or 0
        if m > 0 then addLog({ kind = "withdraw", who = to or "?", money = m, via = "courrier" }) end
      end)
    end)
  end
end

-- Échange : noté à la fin de l'échange (objets et or des deux côtés)
local trade
local function snapTrade()
  if not (ns.db and ns:IsBankAlt()) then trade = nil; return end
  local t = { who = UnitName("NPC") or "?", give = {}, get = {} }
  for i = 1, (MAX_TRADABLE_ITEMS or 6) do
    local l1 = GetTradePlayerItemLink and GetTradePlayerItemLink(i)
    local l2 = GetTradeTargetItemLink and GetTradeTargetItemLink(i)
    if itemIdOf(l1) then t.give[#t.give + 1] = { itemIdOf(l1), select(3, GetTradePlayerItemInfo(i)) or 1 } end
    if itemIdOf(l2) then t.get[#t.get + 1] = { itemIdOf(l2), select(3, GetTradeTargetItemInfo(i)) or 1 } end
  end
  t.giveMoney = tonumber(GetPlayerTradeMoney and GetPlayerTradeMoney()) or 0
  t.getMoney = tonumber(GetTargetTradeMoney and GetTargetTradeMoney()) or 0
  trade = t
end
local function commitTrade()
  local t = trade
  trade = nil
  if not t then return end
  for _, x in ipairs(t.get) do addLog({ kind = "deposit", who = t.who, item = x[1], qty = tonumber(x[2]) or 1, via = "échange" }) end
  for _, x in ipairs(t.give) do addLog({ kind = "withdraw", who = t.who, item = x[1], qty = tonumber(x[2]) or 1, via = "échange" }) end
  if t.getMoney > 0 then addLog({ kind = "deposit", who = t.who, money = t.getMoney, via = "échange" }) end
  if t.giveMoney > 0 then addLog({ kind = "withdraw", who = t.who, money = t.giveMoney, via = "échange" }) end
end

---------------------------------------------------------------------------
-- Historique pour l'affichage et le site
---------------------------------------------------------------------------
-- Bilan par membre : { who, depItems, wdItems, depMoney, wdMoney }
function ns:GuildBankTotals()
  local by = {}
  for _, e in ipairs(self:GBank().log) do
    local w = e.who or "?"
    local r = by[w] or { who = w, depItems = 0, wdItems = 0, depMoney = 0, wdMoney = 0, last = 0 }
    local dep = e.kind == "deposit" or e.kind == "depositSummary"
    local wd = e.kind == "withdraw" or e.kind == "repair" or e.kind == "withdrawForTab"
    if e.money then
      if dep then r.depMoney = r.depMoney + e.money elseif wd then r.wdMoney = r.wdMoney + e.money end
    elseif dep then r.depItems = r.depItems + (e.qty or 1) elseif wd then r.wdItems = r.wdItems + (e.qty or 1) end
    r.last = math.max(r.last, e.t or 0)
    by[w] = r
  end
  local out = {}
  for _, r in pairs(by) do out[#out + 1] = r end
  table.sort(out, function(a, b) return (a.depItems + a.depMoney / 10000) > (b.depItems + b.depMoney / 10000) end)
  return out
end

-- Texte pour le synchroniseur : WFOB1|guilde|heure|langue ; C;source;heure;or;id:n,… ; L;heure;qui;type;objet;qté;or;onglet;via
function ns:GuildBankExport()
  if not (IsInGuild and IsInGuild()) then return nil end
  local b = self:GBank()
  if #b.log == 0 and next(b.contents) == nil then return nil end
  local function clean(s) return (tostring(s or ""):gsub("[;|\r\n\"\\%^]", " ")) end
  local lines = { "WFOB1|" .. clean(realmKey()) .. "|" .. time() .. "|" .. (GetLocale and GetLocale() or "") }
  for src, c in pairs(b.contents) do
    local parts = {}
    for id, n in pairs(c.items or {}) do parts[#parts + 1] = id .. ":" .. n end
    lines[#lines + 1] = table.concat({ "C", clean(src), c.t or 0, c.money or 0, table.concat(parts, ",") }, ";")
  end
  local from = math.max(1, #b.log - 1500)
  local used = {}
  for _, c in pairs(b.contents) do for id in pairs(c.items or {}) do used[id] = true end end
  for i = from, #b.log do
    local e = b.log[i]
    if e.item then used[e.item] = true end
    lines[#lines + 1] = table.concat({ "L", e.t or 0, clean(e.who), clean(e.kind), e.item or "", e.qty or "", e.money or "",
      e.tab or "", clean(e.via) }, ";")
  end
  -- Noms et qualité des objets (le site ne connaît que l'équipement) : N;id:qualité:nom
  local GetInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo
  for id in pairs(used) do
    local ok, name, _, q = pcall(GetInfo, id)
    if ok and ns.isStr(name) and name ~= "" then
      lines[#lines + 1] = "N;" .. id .. ":" .. (tonumber(q) or 1) .. ":" .. clean(name):gsub("[:,]", " ")
    end
  end
  return table.concat(lines, "^^")
end

function ns:InitGuildBank()
  -- Contenus et opérations venant d'un personnage (ancien « personnage banque ») : effacés, seule la banque
  -- de guilde du jeu reste
  for _, b in pairs(self.db.gbank or {}) do
    for src in pairs(b.contents or {}) do if src ~= "Banque de guilde" then b.contents[src] = nil end end
    for i = #(b.log or {}), 1, -1 do local e = b.log[i]; if e.via == "courrier" or e.via == "échange" or e.via == "echange" then table.remove(b.log, i) end end
  end
  self.db.bankAlts = nil
  local f = CreateFrame("Frame")
  for _, ev in ipairs({ "GUILDBANKFRAME_OPENED", "GUILDBANKBAGSLOTS_CHANGED", "GUILDBANKLOG_UPDATE", "GUILDBANK_UPDATE_MONEY",
    "TRADE_ACCEPT_UPDATE", "TRADE_CLOSED", "UI_INFO_MESSAGE", "BAG_UPDATE_DELAYED", "PLAYER_MONEY", "GUILD_ROSTER_UPDATE" }) do
    pcall(f.RegisterEvent, f, ev)
  end
  local busy = false
  f:SetScript("OnEvent", function(_, event, a1, a2)
    if not ns.db then return end
    if event == "GUILDBANKFRAME_OPENED" then
      ns:QueryGuildBank()
    elseif event == "GUILDBANKBAGSLOTS_CHANGED" or event == "GUILDBANK_UPDATE_MONEY" then
      if not busy then busy = true; C_Timer.After(0.5, function() busy = false; pcall(ns.ReadGuildBankContents, ns) end) end
    elseif event == "GUILDBANKLOG_UPDATE" then
      pcall(ns.ReadGuildBankLogs, ns)
    elseif event == "TRADE_ACCEPT_UPDATE" then
      if a1 == 1 or a2 == 1 then pcall(snapTrade) end
    elseif event == "UI_INFO_MESSAGE" then
      local msg = type(a2) == "string" and a2 or a1
      if ERR_TRADE_COMPLETE and msg == ERR_TRADE_COMPLETE then pcall(commitTrade) end
    elseif event == "TRADE_CLOSED" then
      C_Timer.After(1, function() trade = nil end)
    else
      C_Timer.After(1.5, function() pcall(ns.UpdateBankAltContents, ns) end)
    end
  end)
end
