-- FORGEVER — Guilde : les réservations de butin. Avant la soirée, chacun choisit un ou deux objets du raid ; quand l'un
-- d'eux tombe, tout le monde voit qui l'a réservé et à qui il sert le plus.
--   * rangées dans la sortie de guilde (Guild.lua, message « B ») : chacun n'écrit que les siennes ;
--   * fermées à l'heure du raid : plus rien ne change une fois la soirée commencée ;
--   * affichage seulement : l'addon ne distribue rien, n'écrit rien dans le chat et ne lance aucun dé.
local ADDON, ns = "FORGEVER", FORGEVER_NS -- (module Guilde : la table partagée de FORGEVER, Data.lua)
local KEY, DEF, MAX, AFTER, SOON = "raidReserve", 2, 3, 10 * 3600, 7 * 86400
local function now() return ns.ServerNow() end
local function me() return ns.GuildMe() end
local gen = 0 -- une réservation a changé : listes à refaire
local function changed() gen = gen + 1 end

-- Raid de la sortie, si son butin est connu
function ns.ResRaid(e)
  local r = type(e) == "table" and ns.RaidOfText(e.raid)
  local z = r and r.zid and ns:InstanceIndex()[r.zid]
  return z and next(z.bosses) and r or nil
end
-- Réservations permises à chacun (réglées par un officier) : 0 = pas de réservation
function ns.ResLimit(e) local n = tonumber(e.sr); return n and math.max(0, math.min(MAX, math.floor(n))) or DEF end
function ns.ResClosed(e) return e.cancel or ns.ResLimit(e) == 0 or (e.date or 0) <= now() end

-- Objets de ce raid qui tombent sur un boss ou un monstre : { [objet] = boss }
local drops = {}
local function dropsOf(r)
  local c = drops[r.zid]
  if not c then
    c = {}
    for npc, ids in pairs(ns:InstanceIndex()[r.zid].bosses) do for _, id in ipairs(ids) do c[id] = c[id] or npc end end
    drops[r.zid] = c
  end
  return c
end
-- Réservations d'une sortie : objet → noms, nom → objets (au plus ce que l'officier permet)
local seen = setmetatable({}, { __mode = "k" })
function ns.Reservations(e)
  local lim = ns.ResLimit(e)
  local c = seen[e]
  if c and c.gen == gen and c.lim == lim and c.raid == e.raid then return c.items, c.who, c.n end
  c = { gen = gen, lim = lim, raid = e.raid, items = {}, who = {}, n = 0 }
  for name, x in pairs(type(e.res) == "table" and e.res or {}) do
    if type(x) == "table" and ns.isStr(x.l) then
      local l = {}
      for id in x.l:gmatch("%d+") do
        id = tonumber(id)
        if #l < lim and id and id > 0 and id < 10000000 then
          l[#l + 1] = id
          c.items[id] = c.items[id] or {}
          table.insert(c.items[id], name)
        end
      end
      if #l > 0 then c.who[name] = l; c.n = c.n + 1 end
    end
  end
  for _, l in pairs(c.items) do table.sort(l) end
  seen[e] = c
  return c.items, c.who, c.n
end

---------------------------------------------------------------------------
-- Échanges avec la guilde : « sortie^objets^heure », seulement les siennes
---------------------------------------------------------------------------
local function push(e)
  local x = e.res and e.res[me()]
  if x and ns._guildSend then ns._guildSend("B", e.id .. "^" .. (x.l or "") .. "^" .. (x.t or 0)) end
end
-- Vrai si on était connecté quand les réservations de cette sortie ont fermé (retenu dans la sortie : un /reload en
-- plein raid n'y change rien)
local since = now()
local function shutSeen(e)
  if (e.date or 0) > now() then e.resShut = nil return false end
  if since < (e.date or 0) then e.resShut = true end
  return e.resShut == true
end
do
  local f = CreateFrame("Frame")
  pcall(f.RegisterEvent, f, "PLAYER_LOGOUT")
  f:SetScript("OnEvent", function()
    local d = ns.db and ns:GuildDB()
    for _, e in pairs(d and d.events or {}) do shutSeen(e) end
  end)
end
function ns:GuildReserveMessage(d, sender, payload)
  local id, l, t = strsplit("^", payload)
  local e = id and d.events[id]
  t = tonumber(t)
  -- (notée après l'heure du raid : trop tard)
  if not (e and t) or t > now() + 600 or t > (e.date or 0) or #(l or "") > 60 or (l or ""):find("[^%d,]") then return end
  e.res = type(e.res) == "table" and e.res or {}
  local old = e.res[sender]
  if old and (old.t or 0) >= t then return end
  -- Déjà fermées sous nos yeux : l'heure écrite par l'envoyeur ne suffit pas (antidatée, elle changeait une réservation
  -- pendant le raid). Connecté après l'heure du raid, on prend encore ce que les autres renvoient ;
  -- celle d'un raideur en retard, jamais reçue ici, est prise aussi
  if old and shutSeen(e) then return end
  e.res[sender] = { l = l or "", t = t }
  changed()
end
-- À l'arrivée d'un membre, et à la tienne : celles des sorties à venir, et de celle qui se joue
function ns:GuildReserveResend(d)
  for _, e in pairs(d.events) do if not e.cancel and (e.date or 0) > now() - AFTER then push(e) end end
end
-- Réserver, ou rendre. Faux si c'est fermé ou si tu as déjà tout réservé
function ns:ReserveLoot(eventId, item)
  local d = self:GuildDB()
  local e = d and d.events[eventId]
  if not e then return false end
  if ns.ResClosed(e) then ns.Notice("Les réservations sont fermées pour cette sortie.") return false end
  local r = ns.ResRaid(e)
  if not r then return false end
  -- (recette, monture… : absente de la base, elle se réserve par son lien si le jeu la connaît)
  if not dropsOf(r)[item] then
    local ok, there = pcall(C_Item and C_Item.DoesItemExistByID or function() end, item)
    if not (ok and there == true) then ns.Notice("Cet objet n'est pas reconnu.") return false end
  end
  local _, who = ns.Reservations(e)
  local l, lim, had = {}, ns.ResLimit(e), false
  for _, id in ipairs(who[me()] or {}) do if id == item then had = true else l[#l + 1] = id end end
  if not had then
    if #l >= lim then
      if lim > 1 then ns.Notice(ns.FrEn("Tes " .. lim .. " réservations sont prises : clique sur l'une d'elles pour la rendre.", "You've used your " .. lim .. " reserves: click one of them to take it back.")) return false end
      l = {} -- une seule permise : la nouvelle remplace l'ancienne
    end
    l[#l + 1] = item
  end
  e.res = type(e.res) == "table" and e.res or {}
  local old = e.res[me()]
  e.res[me()] = { l = table.concat(l, ","), t = math.max(now(), (old and old.t or 0) + 1) }
  changed()
  push(e)
  self:RefreshHub("guild")
  return true
end
function ns:SetReserveLimit(eventId, n)
  local d = self:GuildDB()
  local e = d and d.events[eventId]
  if not e or not (self:IsOfficer() or e.by == me()) then return end
  e.sr = math.max(0, math.min(MAX, math.floor(tonumber(n) or DEF)))
  e.t = math.max(time(), (e.t or 0) + 1)
  changed()
  ns._guildSend("E", ns._encodeEvent(e))
  self:RefreshHub("guild")
end

---------------------------------------------------------------------------
-- Quelle sortie ? Dans un raid, la sienne ; ailleurs, la plus proche de la semaine
---------------------------------------------------------------------------
local function raidMap()
  local ok, _, kind, _, _, _, _, _, map = pcall(GetInstanceInfo or function() end)
  return ok and kind == "raid" and ns.isNum(map) and map or nil
end
function ns:ResEvents()
  local d, out, t = self:GuildDB(), {}, now()
  for _, e in pairs(d and d.events or {}) do
    if type(e) == "table" and not e.cancel and (e.date or 0) > t - AFTER and (e.date or 0) < t + 28 * 86400 and ns.ResRaid(e) then out[#out + 1] = e end
  end
  table.sort(out, function(a, b) if a.date ~= b.date then return a.date < b.date end return a.id < b.id end)
  return out
end
-- Sortie qui se joue : même raid que la carte où tu es, à l'heure dite (trois heures d'avance au plus)
local live = { at = -100 }
local function liveEvent()
  if live.gen == gen and GetTime() - live.at < 5 and GetTime() >= live.at then return live.e end
  local map, best = raidMap(), nil
  if map then
    for _, e in ipairs(ns:ResEvents()) do if ns.ResRaid(e).map == map and e.date < now() + 3 * 3600 then best = e end end
  end
  live = { at = GetTime(), gen = gen, e = best }
  return best
end
ns._ResLive = function() live.at = -100; return liveEvent() end -- (tests)
-- Qui a réservé cet objet : noms, sortie, « se joue maintenant »
function ns.ReservedBy(id)
  if not ns:ConfortOn(KEY) or not ns.GuildKey() then return nil end
  local e = liveEvent()
  if e then local l = ns.Reservations(e)[id]; return l, e, true end
  if raidMap() then return nil end
  for _, x in ipairs(ns:ResEvents()) do
    local l = (x.date or 0) < now() + SOON and ns.Reservations(x)[id]
    if l then return l, x, false end
  end
end

---------------------------------------------------------------------------
-- À qui sert-il le plus ? D'après l'équipement que chacun partage : ton groupe, sinon les inscrits
---------------------------------------------------------------------------
local best = {}
function ns.BestFor(id, e, group)
  local k = id .. (group and "g" or e and e.id or "")
  local c = best[k]
  if c and c.gen == gen and GetTime() - c.at < 15 and GetTime() >= c.at then return c.l end
  local all, list, l = ns:GuildMembersAndMe(), {}, {}
  if group then
    list[me()] = all[me()]
    for _, g in ipairs(ns:GroupMembersWithAddon()) do list[g.name] = g.rec end
  else
    for who, s in pairs(e and e.signups or {}) do
      if type(s) == "table" and (s.st == "Y" or s.st == "M") then local n = ns.isStr(s.char) and s.char or who; list[n] = all[n] end
    end
    for n in pairs(e and type(e.res) == "table" and e.res or {}) do list[n] = all[n] end
  end
  for n, rec in pairs(list) do
    local ok, gain, pct = pcall(ns.MemberUpgrade, ns, rec, id)
    if ok and gain then l[#l + 1] = { name = n, class = rec.class, gain = gain, pct = pct } end
  end
  table.sort(l, function(a, b) if a.gain ~= b.gain then return a.gain > b.gain end return a.name < b.name end)
  best[k] = { gen = gen, at = GetTime(), l = l }
  return l
end

local classHex = ns.ClassHex
local function classOf(name)
  local g = ns:GuildRoster()[name]
  local m = not (g and g.class) and (ns:GuildMembers() or {})[name]
  return g and g.class or m and m.class or name == me() and select(2, UnitClass("player")) or nil
end
-- Noms en couleur de classe, toi d'abord
function ns.ResNames(l, max)
  local t, more = {}, 0
  for i = 1, 2 do
    for _, n in ipairs(l) do
      if (n == me()) == (i == 1) then
        if #t < (max or 6) then t[#t + 1] = "|cff" .. classHex(classOf(n)) .. (n == me() and ns.Tr("toi") or ns.ShortName(n)) .. "|r" else more = more + 1 end
      end
    end
  end
  return table.concat(t, ", ") .. (more > 0 and " +" .. more or "")
end
local function dayText(t) return ns.Tr(ns.DAYS[(date("*t", t).wday + 5) % 7 + 1]) .. " " .. date("%d/%m", t) end

-- Infobulle des objets (Tooltip.lua) : qui l'a réservé ; pendant le raid, à qui il sert le plus
table.insert(ns.TOOLTIP_EXTRA, function(tip, id, _, head)
  local l, e, playing = ns.ReservedBy(id)
  if l then
    head()
    ns.TrAdd2(tip, "|cffffd100" .. ns.Tr("Réservé par") .. "|r " .. ns.ResNames(l), playing and " " or "|cff9a9a9a" .. e.raid .. " · " .. dayText(e.date) .. "|r", 1, 1, 1, 1, 1, 1)
  end
  if not playing or not (IsInGroup and IsInGroup()) then return end
  local r = ns.ResRaid(e)
  if not (r and dropsOf(r)[id]) then return end
  local t = {}
  for i, x in ipairs(ns.BestFor(id, e, true)) do
    if i > 3 then break end
    t[i] = string.format("|cff%s%s|r |cff1eff00+%.1f|r", classHex(x.class), x.name == me() and ns.Tr("toi") or ns.ShortName(x.name), x.gain)
  end
  if #t > 0 then head(); ns.TrAdd(tip, "|cffffd100" .. ns.Tr("Sert le plus à") .. "|r " .. table.concat(t, ", "), 1, 1, 1, true) end
end)

-- Cadavre ouvert pendant le raid : un mot pour chaque objet réservé, une seule fois
local told = {}
ns.ConfortEvent({ KEY }, { "LOOT_READY", "LOOT_OPENED" }, function() -- (dès que le butin est connu : ramassé d'un coup, il n'est déjà plus là à l'ouverture)
  if not (GetNumLootItems and GetLootSlotLink and liveEvent()) then return end
  for i = 1, GetNumLootItems() or 0 do
    local ok, link = pcall(GetLootSlotLink, i)
    local id = ok and ns.isStr(link) and tonumber(link:match("item:(%d+)"))
    local l = id and ns.ReservedBy(id)
    if l and not (told[id] and GetTime() - told[id] < 600) then
      told[id] = GetTime()
      ns.NoticeAuto("reserveSay", link .. ns.FrEn(" : réservé par ", ": reserved by ") .. ns.ResNames(l, 4))
    end
  end
end)
-- Un jet commence (Extras.lua) : la phrase à dire si l'objet est réservé, sinon rien
function ns.ReservedRoll(link)
  local id = ns.isStr(link) and tonumber(link:match("item:(%d+)"))
  local l, _, playing = ns.ReservedBy(id or 0)
  if not (l and playing) then return nil end
  for _, n in ipairs(l) do
    if n == me() then return #l == 1 and ns.FrEn("Tu l'as réservé : Besoin conseillé.", "You reserved it: Need advised.")
      or ns.FrEn("Réservé par ", "Reserved by ") .. ns.ResNames(l, 4) .. ns.FrEn(" : Besoin conseillé.", ": Need advised.") end
  end
  return ns.FrEn("Réservé par ", "Reserved by ") .. ns.ResNames(l, 4) .. "."
end

-- Raid dans la journée, la guilde réserve, et toi pas encore : un mot, une fois par sortie
ns.ConfortAtStart(function()
  C_Timer.After(60, function()
    if not (ns:ConfortOn(KEY) and ns.GuildKey()) then return end
    for _, e in ipairs(ns:ResEvents()) do
      local s = e.signups and e.signups[me()]
      local _, who, n = ns.Reservations(e)
      if not ns.ResClosed(e) and e.date - now() < 86400 and s and s.st == "Y" and n > 0 and not who[me()] then
        local c = ns.ConfortChar()
        if c.resTold ~= e.id then
          c.resTold = e.id
          ns.NoticeAuto("reserveSay", ns.FrEn(e.raid .. " à " .. date("%H:%M", e.date) .. " : tu n'as encore rien réservé. Guilde › Prochains raids › Réserver du butin.",
            e.raid .. " at " .. date("%H:%M", e.date) .. ": you haven't reserved anything yet. Guild › Upcoming raids › Reserve loot."))
        end
        return
      end
    end
  end)
end)

---------------------------------------------------------------------------
-- La page : « Prochains raids », puis « Réserver du butin »
---------------------------------------------------------------------------
ns.DeferModule("guild", function()
if not ns.HubEnv then return end
if setfenv then setfenv(1, ns.HubEnv) end
local GREEN_T, RED_T, GREY_T = { 0.35, 1, 0.45 }, { 1, 0.45, 0.4 }, { 0.6, 0.6, 0.6 }
local function current()
  local l = ns:ResEvents()
  for _, e in ipairs(l) do if e.id == hub.gResId then return e, l end end
  for _, e in ipairs(l) do if not ns.ResClosed(e) then return e, l end end
  return l[1], l
end
local function reload() resetScroll(); ns:ShowHub("guild") end
ns._RaidRes = { current = current }
function ns._RaidRes.any() return #ns:ResEvents() > 0 end

-- Boutons à droite du titre
function ns._RaidRes.tools(x)
  local e, l = current()
  hub.toolFirst = true
  toolButton(x + 1, "← Retour", 90, function() hub.gEvView = "list"; reload() end)
  if not e then return end
  hub.pageTitle:SetText(e.raid .. " · " .. ns.Tr(ns.DAYS[(date("*t", e.date).wday + 5) % 7 + 1]) .. " " .. date(#l > 1 and "%d/%m" or ns.FrEn("%d/%m à %H:%M", "%d/%m at %H:%M"), e.date)) -- (deux sorties : le choix prend la place de l'heure)
  local n = x + 2
  if #l > 1 then
    local choices = {}
    for _, v in ipairs(l) do choices[#choices + 1] = { v.id, v.raid .. " · " .. dayText(v.date) } end
    ns._ToolChoice(n, "Sortie", choices, e.id, function(v) hub.gResId = v; reload() end)
    n = n + 1
  end
  local byMember = hub.gResView == "who"
  toolButton(n, "Objets", 80, function() hub.gResView = "items"; reload() end, not byMember, "seg")
  toolButton(n + 1, "Membres", 80, function() hub.gResView = "who"; reload() end, byMember, "seg")
  n = n + 2
  if not byMember then
    ns._ToolCheck(n, "Pour moi", not hub.gResAll, function() hub.gResAll = not hub.gResAll; reload() end).tip = "Seulement les objets qui améliorent ta spé"
    n = n + 1
    if not ns.ResClosed(e) then
      toolButton(n, "+ Autre objet", 110, function()
        editPopup("WFO_GUILD_RES", "Recette, monture, tout ce qui n'est pas dans la liste :\nmaj-clic sur l'objet, ou son numéro", function(t)
          local id = tonumber((t or ""):match("item:(%d+)") or (t or ""):match("^%s*(%d+)%s*$"))
          if id then ns:ReserveLoot(e.id, id) else ns.Notice("Cet objet n'est pas reconnu.") end
        end)
      end)
      n = n + 1
    end
  end
  if ns:IsOfficer() or e.by == ns.GuildMe() then
    ns._ToolChoice(n, "Par membre", { { 1, "1" }, { 2, "2" }, { 3, "3" }, { 0, "Aucune" } }, ns.ResLimit(e), function(v) ns:SetReserveLimit(e.id, v) end)
  end
end

local function itemTitle(id)
  local f = (C_Item and C_Item.GetItemNameByID) or function() end
  local ok, name = pcall(f, id)
  return ok and ns.isStr(name) and name ~= "" and name or (ns.KeptItemName and ns.KeptItemName(id)) or (ns.ITEMS_NAME and ns.ITEMS_NAME[id]) or ""
end
local function itemRow(e, x, boss, l, shut)
  local id, mine = x.d.id, false
  for _, n in ipairs(l or {}) do if n == ns.GuildMe() then mine = true end end
  local tip = {}
  if l then tip[1] = "|cffffd100" .. ns.Tr("Réservé par") .. "|r " .. ns.ResNames(l, 12) end
  local top = {}
  if l then
    for i, b in ipairs(ns.BestFor(id, e)) do
      if i > 4 then break end
      top[i] = string.format("|cff%s%s|r |cff1eff00+%.1f|r", classHex(b.class), b.name == ns.GuildMe() and ns.Tr("toi") or ns.ShortName(b.name), b.gain)
    end
    if #top > 0 then tip[#tip + 1] = "|cffffd100" .. ns.Tr("Sert le plus à") .. "|r " .. table.concat(top, ", ") end
  end
  if not shut then tip[#tip + 1] = mine and "Clic : rendre ta réservation" or "Clic : le réserver" end
  local good = x.wear and x.gain > 0.05
  return { key = "res:" .. id .. (boss and "" or ":m"), id = id, noWish = true,
    sub = l and ns.Tr("Réservé par") .. " " .. ns.ResNames(l, 5) or (x.d.ilvl and "iLvl " .. x.d.ilvl or "") .. (x.wear and "" or " · |cff999999" .. ns.Tr("autre classe") .. "|r"),
    right = good and string.format("+%.1f", x.gain) or "", rightColor = good and { 0.12, 1, 0.2 } or nil,
    right2 = mine and "|cffffd100" .. ns.Tr("Réservé") .. "|r" or (l and "" or (shut and "" or "|cff8a8f99" .. ns.Tr("Réserver") .. "|r")),
    tipLines = tip, onClick = not shut and function() ns:ReserveLoot(e.id, id) end or nil }
end
-- Objet que la base ne range pas dans ce raid (recette, monture…) : réservé par son lien
local function otherRow(e, id, l, shut, mine)
  return itemRow(e, { d = ns.DBItem(id) or { id = id }, wear = true, gain = 0 }, mine and nil or "?", l, shut)
end
local function members(e, who)
  local all, roster, list, names = ns:GuildMembersAndMe(), ns:GuildRoster(), {}, {}
  for k, s in pairs(e.signups or {}) do
    if type(s) == "table" and (s.st == "Y" or s.st == "M") then local n = ns.isStr(s.char) and s.char or k; names[n] = s.st end
  end
  for n in pairs(who) do names[n] = names[n] or "?" end
  local with, without = {}, {}
  for n in pairs(names) do local t = who[n] and with or without; t[#t + 1] = n end
  table.sort(with); table.sort(without)
  local function add(title, l, text)
    if #l == 0 then return end
    list[#list + 1] = { header = title, count = #l }
    for _, n in ipairs(l) do
      local m, g = all[n], roster[n] or {}
      local class = g.class or m and m.class
      list[#list + 1] = { key = "resm:" .. n, rawTitle = true, title = ns.ShortName(n), titleColor = classColor(class), quality = 1, icon = ns.SpecIcon(m, class) or classIcon(class),
        online = g.online and true or n == ns.GuildMe(), offline = not g.online and n ~= ns.GuildMe(), sub = text(n), right2 = names[n] == "M" and "Peut-être" or names[n] == "?" and "Pas inscrit" or "",
        tip = "Clic : sa fiche", onClick = function() ns._GuildOpenSheet(n) end }
    end
  end
  add("Ont réservé", with, function(n) local t = {}; for i, id in ipairs(who[n]) do t[i] = ns:ItemLinkOrName(id) end return table.concat(t, "  ") end)
  add("Rien réservé", without, function() return "Inscrit, sans réservation pour l'instant." end)
  return list
end
function ns._RaidRes.list()
  local e = current()
  if not e then return {}, "Aucun raid prévu dont le butin est connu." end
  local items, who, nWho = ns.Reservations(e)
  local lim, shut = ns.ResLimit(e), ns.ResClosed(e)
  local mine, nItems, coming = who[ns.GuildMe()] or {}, 0, 0
  for _ in pairs(items) do nItems = nItems + 1 end
  for _, s in pairs(e.signups or {}) do if type(s) == "table" and s.st == "Y" then coming = coming + 1 end end
  local left = (e.date or 0) - ns.ServerNow()
  local miss, seen = {}, {}
  for k, s in pairs(e.signups or {}) do
    local n = type(s) == "table" and s.st == "Y" and (ns.isStr(s.char) and s.char or k)
    if n and not who[n] and not seen[n] then
      seen[n] = true
      local g = ns:GuildRoster()[n] or {}
      miss[#miss + 1] = { icon = classIcon(g.class), title = n == ns.GuildMe() and ns.Tr("toi") or ns.ShortName(n), sub = ns.FrEn("Présent, sans réservation", "Coming, no reservation"), tip = "Clic : sa fiche", go = function() ns._GuildOpenSheet(n) end }
    end
  end
  table.sort(miss, function(a, b) return a.title < b.title end)
  ns._Hero({ icon = "Interface\\Icons\\INV_Misc_Bag_10_Green", over = tostring(e.raid or ""), title = ns.FrEn("Tes réservations : ", "Your reservations: ") .. #mine .. " / " .. lim, pct = lim > 0 and #mine / lim * 100 or nil,
    line = lim == 0 and ns.FrEn("Aucune réservation pour cette sortie", "No reservations for this outing") or shut and ns.FrEn("Les réservations sont fermées", "Reservations are closed") or ns.FrEn("Fermeture dans ", "Closing in ") .. ns.SpanText(left),
    stats = { { coming > 0 and nWho .. " / " .. math.max(coming, nWho) or nWho, ns.FrEn("membres ont réservé", "members reserved") }, { nItems, ns.FrEn("objets réservés", "items reserved") } },
    head = ns.FrEn("N'ont rien réservé", "Reserved nothing"), rows = miss, none = ns.FrEn("Tous les présents ont réservé.", "Everyone coming has reserved.") })
  if hub.gResView == "who" then return members(e, who), "Personne n'est encore inscrit." end
  local list, q = {}, hub.query and ns.Fold(hub.query) or ""
  local entry, groups = {}, {}
  for _, g in ipairs(ns:InstanceContent(ns.ResRaid(e).zid)) do
    if g.kind == "boss" then
      local keep = {}
      for _, x in ipairs(g.items) do
        entry[x.d.id] = x
        if (hub.gResAll or (x.wear and x.gain > 0.05)) and (q == "" or ns.Fold(itemTitle(x.d.id)):find(q, 1, true)) then keep[#keep + 1] = x end
      end
      if #keep > 0 then groups[#groups + 1] = { g.name, keep } end
    end
  end
  if #mine > 0 then
    list[1] = { header = "Tes réservations", count = #mine .. " / " .. lim }
    for _, id in ipairs(mine) do list[#list + 1] = entry[id] and itemRow(e, entry[id], nil, items[id], shut) or otherRow(e, id, items[id], shut, true) end
  end
  for _, g in ipairs(groups) do
    list[#list + 1] = { header = g[1], count = #g[2] }
    for _, x in ipairs(g[2]) do list[#list + 1] = itemRow(e, x, g[1], items[x.d.id], shut) end
  end
  -- Réservés par leur lien
  local extra = {}
  for id in pairs(items) do if not entry[id] and (q == "" or ns.Fold(itemTitle(id)):find(q, 1, true)) then extra[#extra + 1] = id end end
  table.sort(extra)
  if #extra > 0 then list[#list + 1] = { header = "Autres objets réservés", count = #extra } end
  for _, id in ipairs(extra) do list[#list + 1] = otherRow(e, id, items[id], shut) end
  return list, q ~= "" and "Aucun objet de ce nom dans ce raid." or "Rien dans ce raid n'améliore ta spé. Décoche « Pour moi » pour tout voir."
end
-- Ligne d'une sortie : ses réservations en deux mots
function ns._RaidRes.short(e)
  if not ns.ResRaid(e) or ns.ResLimit(e) == 0 then return nil end
  local n = select(3, ns.Reservations(e))
  if n == 0 then return nil end
  return ns.N(n, "réservation de butin", "réservations de butin")
end
end)
