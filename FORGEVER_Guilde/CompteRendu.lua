-- FORGEVER — Guilde : le compte rendu d'une soirée de raid (30/12/2026 : « fais tout cela, mais vraiment pro »).
-- Pendant un raid, l'addon note ce qu'il voit : chaque combat de boss (vaincu ou raté, l'heure, la durée), les objets
-- épiques reçus et par qui, et qui était dans le raid à chaque combat. La page « Comptes rendus » (Guilde › Raids,
-- choix « Voir ») le relit soirée par soirée, avec un texte prêt à coller ailleurs.
--   * ENCOUNTER_START / ENCOUNTER_END : le début et la fin de chaque combat, donnés par le jeu ;
--   * CHAT_MSG_LOOT : « X reçoit le butin : … », lu avec les phrases du jeu (pas les jets de dés, pas les récompenses) ;
--   * une soirée = un même raid, sans trou de plus de quatre heures. Les douze dernières sont gardées.
-- Seule la présence dans le raid pendant les combats est notée, jamais les heures de connexion de la guilde.
-- Rien n'est envoyé ni écrit dans la discussion. Coupé au départ (Réglages › Guilde › Chez toi).
local ADDON, ns = "FORGEVER", FORGEVER_NS -- (module Guilde : la table partagée de FORGEVER, Data.lua)
local KEY, KEEP, GAP, MAX_TRIES, MAX_LOOT = "raidReport", 12, 4 * 3600, 150, 250
local FrEn = ns.FrEn

ns.ConfortDefine("guilde", "Chez toi", {
  { key = KEY, label = "Compte rendu des soirées de raid",
    desc = "Boss vaincus ou ratés, butin, présence de chacun : à relire dans Guilde › Raids, avec un texte prêt à coller.", def = false },
}, 20)

---------------------------------------------------------------------------
-- Ce qui est noté
---------------------------------------------------------------------------
local function store()
  local d = ns.GuildDB and ns:GuildDB()
  if type(d) ~= "table" then return nil end
  if type(d.nights) ~= "table" then d.nights = {} end
  return d.nights, d
end
-- Dans un raid, en groupe de raid ?
local function inRaid()
  if not (IsInRaid and IsInRaid()) then return false end
  local ok, inside, kind = pcall(IsInInstance)
  return (ok and inside and kind == "raid") and true or false
end
local function zoneName()
  local ok, name = pcall(GetInstanceInfo)
  if ok and ns.isStr(name) and name ~= "" then return name end
  local okZ, z = pcall(GetRealZoneText)
  return (okZ and ns.isStr(z) and z ~= "") and z or "?"
end
-- La soirée en cours dans ce raid ; make : l'ouvrir s'il n'y en a pas
local function night(make)
  local l = store()
  if not l then return nil end
  local zone, now = zoneName(), time()
  local n = l[#l]
  if n and n.zone == zone and now - (n.t1 or n.t0 or 0) < GAP then return n end
  if not make then return nil end
  n = { t0 = now, t1 = now, zone = zone, tries = {}, loot = {}, who = {} }
  l[#l + 1] = n
  while #l > KEEP do table.remove(l, 1) end
  return n
end
-- Qui est dans le raid : { c = classe, n = combats où il était là, f = vu la première fois, l = la dernière }
-- (Forever : UnitName rend le prénom puis le nom)
local function seeRaid(n, fight)
  local now = time()
  for i = 1, 40 do
    local u = "raid" .. i
    local ok, exists = pcall(UnitExists, u)
    if ok and exists then
      local okN, first, sur = pcall(UnitName, u)
      if okN and ns.isStr(first) and first ~= "" and first ~= UNKNOWNOBJECT then
        local name = (ns.isStr(sur) and sur ~= "") and (first .. " " .. sur) or first
        local w = n.who[name]
        if not w then
          local okC, _, class = pcall(UnitClass, u)
          w = { c = okC and ns.isStr(class) and class or nil, n = 0, f = now }
          n.who[name] = w
        end
        w.l = now
        if fight then w.n = (w.n or 0) + 1 end
      end
    end
  end
end

-- Début et fin d'un combat de boss
local pull = {}
local function fightStart(id)
  if not (inRaid() and id ~= nil) then return end
  pull[id] = time()
  local n = night(true)
  if n then seeRaid(n); n.t1 = time() end
end
local function fightEnd(id, name, won)
  if not (inRaid() and ns.isStr(name) and name ~= "") then return false end
  local n = night(true)
  if not n then return false end
  local now = time()
  local last = n.tries[#n.tries]
  if last and last.id == id and now - (last.t or 0) < 5 then return false end -- (la même fin dite deux fois)
  local d = id ~= nil and pull[id] and now - pull[id] or nil
  if id ~= nil then pull[id] = nil end
  if #n.tries < MAX_TRIES then
    n.tries[#n.tries + 1] = { id = id, a = name, t = now, d = (d and d > 0 and d < 7200) and d or nil, ok = won and true or nil }
    seeRaid(n, true)
  end
  n.t1 = now
  return true
end

-- « X reçoit le butin : objet. » : la phrase du jeu (LOOT_ITEM, LOOT_ITEM_MULTIPLE) changée en motif ; nil sinon
local others
local function lootPatterns()
  if others then return others end
  others = {}
  local function add(fmt)
    if not (ns.isStr(fmt) and fmt:find("%%")) then return end
    local p = fmt:gsub("[%^%$%(%)%.%[%]%*%+%-%?]", "%%%0")
    p = p:gsub("%%%d%%%$s", "\1"):gsub("%%s", "\1"):gsub("%%%d%%%$d", "%%d+"):gsub("%%d", "%%d+")
    local first = true
    p = p:gsub("\1", function() if first then first = false return "(.-)" end return ".+" end)
    others[#others + 1] = "^" .. p .. "$"
  end
  add(rawget(_G, "LOOT_ITEM_MULTIPLE")); add(rawget(_G, "LOOT_ITEM"))
  if #others == 0 then add("%s reçoit le butin : %sx%d."); add("%s reçoit le butin : %s."); add("%s receives loot: %sx%d."); add("%s receives loot: %s.") end
  return others
end
local function receiver(msg)
  for _, p in ipairs(lootPatterns()) do
    local who = msg:match(p)
    if who and who ~= "" then return who end
  end
end
local EPIC = { a335ee = 4, ff8000 = 5, e6cc80 = 6 }
local function qualityOf(id, msg)
  local okQ, q = pcall(C_Item.GetItemQualityByID, id)
  if okQ and ns.isNum(q) then return q end
  local hex = msg:match("|c%x%x(%x%x%x%x%x%x)|Hitem")
  return (hex and EPIC[hex:lower()]) or tonumber(msg:match("|cnIQ(%d+)")) or 0
end
-- Le nom d'un joueur du raid, tel que la soirée le connaît (le message du jeu ne donne parfois que le prénom)
local function known(n, name)
  name = tostring(name)
  if n.who[name] then return name end -- (nom de famille avec un trait d'union : entier d'abord)
  for full in pairs(n.who) do if full:sub(1, #name + 1) == name .. " " and name:find("-", 1, true) then return full end end
  name = name:gsub("%-[^%-]*$", "")
  if n.who[name] then return name end
  local found
  for full in pairs(n.who) do
    if full:sub(1, #name + 1) == name .. " " then
      if found then return name end -- (deux prénoms pareils : on garde ce que le jeu a dit)
      found = full
    end
  end
  return found or name
end
local function lootSeen(msg)
  if not (ns.isStr(msg) and inRaid()) then return false end
  local id = tonumber(msg:match("|Hitem:(%d+)"))
  if not id then return false end
  local who
  local _, _, _, _, kind = ns.LootMessage(msg)
  if kind == "loot" then
    local okN, first, sur = pcall(UnitName, "player")
    who = okN and ns.isStr(first) and ((ns.isStr(sur) and sur ~= "") and (first .. " " .. sur) or first) or nil
  elseif not kind then who = receiver(msg) end
  if not who then return false end
  if qualityOf(id, msg) < 4 then return false end
  local n = night(true)
  if not n or #n.loot >= MAX_LOOT then return false end
  local now = time()
  -- (avant le premier boss, la soirée ne connaît encore personne : le raid est lu, sinon « Bois-Clair » serait coupé)
  if not n.who[who] then seeRaid(n) end
  who = known(n, who)
  local last
  for i = #n.tries, 1, -1 do if n.tries[i].ok then last = n.tries[i] break end end
  n.loot[#n.loot + 1] = { w = who, i = id, name = msg:match("|h%[(.-)%]|h"), t = now,
    l = msg:match("(|c.-|Hitem:.-|h.-|h|r)"), b = (last and now - last.t < 600) and last.a or nil }
  n.t1 = now
  return true
end

ns.ConfortEvent(KEY, { "ENCOUNTER_START", "ENCOUNTER_END", "CHAT_MSG_LOOT" }, function(event, a, b, _, _, e)
  if event == "ENCOUNTER_START" then fightStart(a)
  elseif event == "ENCOUNTER_END" then fightEnd(a, b, e == 1 or e == true)
  else lootSeen(a) end
end)

---------------------------------------------------------------------------
-- Ce qu'on en lit
---------------------------------------------------------------------------
-- Les soirées où il s'est passé quelque chose, la plus récente d'abord
local function nights()
  local out = {}
  for _, n in ipairs(store() or {}) do
    if type(n) == "table" and type(n.tries) == "table" and type(n.loot) == "table" and type(n.who) == "table" and (#n.tries > 0 or #n.loot > 0) then
      table.insert(out, 1, n)
    end
  end
  return out
end
-- Les boss dans l'ordre où ils ont été tentés : { a, tries, fails (avant la victoire), t et d (de la victoire), ok }
local function bosses(n)
  local out, by = {}, {}
  for _, t in ipairs(n.tries) do
    local k = t.id or t.a
    local b = by[k]
    if not b then b = { a = t.a, tries = 0, fails = 0 }; by[k] = b; out[#out + 1] = b end
    b.tries = b.tries + 1
    if t.ok then if not b.ok then b.ok, b.t, b.d = true, t.t, t.d end
    elseif not b.ok then b.fails = b.fails + 1; b.last = t.t end
  end
  local kills, fails = 0, 0
  for _, b in ipairs(out) do if b.ok then kills = kills + 1 end end
  for _, t in ipairs(n.tries) do if not t.ok then fails = fails + 1 end end
  return out, kills, fails
end
-- Les joueurs, les plus présents d'abord : { name, c, n, f, l, all (là à chaque combat) }
local function people(n)
  local out, total = {}, #n.tries
  for name, w in pairs(n.who) do
    if type(w) == "table" then out[#out + 1] = { name = name, c = w.c, n = w.n or 0, f = w.f, l = w.l, all = total == 0 or (w.n or 0) >= total } end
  end
  table.sort(out, function(x, y) if x.n ~= y.n then return x.n > y.n end return x.name < y.name end)
  return out, total
end
-- La sortie de guilde de ce soir-là (même raid, à six heures près), et ses inscrits « présent » qu'on n'a pas vus
local function outing(n)
  local _, d = store()
  local here = ns.RaidOfText and ns.RaidOfText(n.zone)
  if not (d and type(d.events) == "table" and here) then return nil end
  local best
  for _, e in pairs(d.events) do
    if type(e) == "table" and not e.cancel and ns.isNum(e.date) and math.abs(e.date - n.t0) < 6 * 3600 and ns.RaidOfText(e.raid) == here then
      if not best or math.abs(e.date - n.t0) < math.abs(best.date - n.t0) then best = e end
    end
  end
  if not best then return nil end
  local missing = {}
  for key, s in pairs(type(best.signups) == "table" and best.signups or {}) do
    if type(s) == "table" and s.st == "Y" then
      local a, b = ns.ShortName(key), ns.ShortName(s.char or key)
      if not (n.who[a] or n.who[b]) then missing[#missing + 1] = { name = b, key = key } end
    end
  end
  table.sort(missing, function(x, y) return x.name < y.name end)
  return best, missing
end

local function hour(t) return date("%H:%M", t) end
local function span(s)
  s = math.floor(s or 0)
  if s < 60 then return s .. " s" end
  return string.format("%d min %02d", math.floor(s / 60), s % 60)
end
local function dayLine(n)
  local day = ns.Tr(ns.DAYS[(date("*t", n.t0).wday + 5) % 7 + 1]) .. " " .. ns.Date("%d/%m", n.t0)
  local a, b = hour(n.t0), hour(n.t1 or n.t0)
  return day .. ", " .. (a == b and a or (a .. FrEn(" à ", " to ") .. b))
end
local function triesText(k) return ns.N(k, FrEn("essai raté", "failed try"), FrEn("essais ratés", "failed tries")) end

-- Le texte à coller (le gras « ** » et les listes « - » sont ceux des messageries)
local function report(n)
  local L = {}
  local function put(s) L[#L + 1] = s end
  local bs, kills, fails = bosses(n)
  put("**" .. n.zone .. "** · " .. dayLine(n))
  if #bs > 0 then
    put("**" .. FrEn("Boss", "Bosses") .. "** : " .. ns.N(kills, FrEn("vaincu", "defeated"), FrEn("vaincus", "defeated")) .. (fails > 0 and (", " .. triesText(fails)) or ""))
    for _, b in ipairs(bs) do
      if b.ok then
        local more = {}
        if b.d then more[#more + 1] = span(b.d) end
        if b.fails > 0 then more[#more + 1] = FrEn("après ", "after ") .. triesText(b.fails) end
        put("- " .. hour(b.t) .. " " .. b.a .. (#more > 0 and (" (" .. table.concat(more, ", ") .. ")") or ""))
      else
        put("- " .. FrEn("Non vaincu : ", "Not defeated: ") .. b.a .. " (" .. ns.N(b.tries, FrEn("essai", "try"), FrEn("essais", "tries")) .. ")")
      end
    end
  end
  if #n.loot > 0 then
    put("**" .. FrEn("Butin", "Loot") .. "**")
    for _, x in ipairs(n.loot) do put("- " .. (x.name or ("#" .. tostring(x.i))) .. " : " .. x.w) end
  end
  local who, total = people(n)
  if #who > 0 then
    put("**" .. FrEn("Présence", "Attendance") .. "** : " .. ns.N(#who, FrEn("joueur", "player"), FrEn("joueurs", "players")))
    local full, part = {}, {}
    for _, p in ipairs(who) do
      if p.all then full[#full + 1] = p.name else part[#part + 1] = p.name .. " (" .. p.n .. "/" .. total .. ")" end
    end
    table.sort(full)
    if #full > 0 then put("- " .. (#part > 0 and FrEn("À tous les combats : ", "At every fight: ") or "") .. table.concat(full, ", ")) end
    if #part > 0 then put("- " .. FrEn("En partie : ", "Part of it: ") .. table.concat(part, ", ")) end
  end
  local e, missing = outing(n)
  if e and #missing > 0 then
    local names = {}
    for _, m in ipairs(missing) do names[#names + 1] = m.name end
    put("- " .. FrEn("Inscrits, pas vus : ", "Signed up, not seen: ") .. table.concat(names, ", "))
  end
  return table.concat(L, "\n")
end

local function forget(n)
  local l = store()
  for i, x in ipairs(l or {}) do if x == n then table.remove(l, i) return true end end
  return false
end

ns._RaidReport = { nights = nights, bosses = bosses, people = people, outing = outing, text = report, forget = forget,
  fightStart = fightStart, fightEnd = fightEnd, lootSeen = lootSeen, receiver = receiver, any = function() return #nights() > 0 end } -- (page et tests)

---------------------------------------------------------------------------
-- La page : Guilde › Raids, choix « Voir » › Comptes rendus
---------------------------------------------------------------------------
ns.DeferModule("guild", function()
if not ns.HubEnv then return end
if setfenv then setfenv(1, ns.HubEnv) end
local R = ns._RaidReport
local DRAGON, DOWN = "Interface\\Icons\\INV_Misc_Head_Dragon_01", "Interface\\Icons\\Ability_Rogue_FeignDeath"

local function current()
  local l = R.nights()
  for _, n in ipairs(l) do if n.t0 == hub.gReportId then return n, l end end
  return l[1], l
end
local function reload() resetScroll(); ns:ShowHub("g:report") end

function R.tools(x)
  local n, l = current()
  if not ns:ConfortOn(KEY) then
    toolButton(x + 1, FrEn("Allumer le compte rendu", "Turn the report on"), 190, function() ns:SetConfort(KEY, true); reload() end, nil, "primary")
    if not n then return end
    x = x + 1
  end
  if not n then return end
  if #l > 1 then
    local choices = {}
    for _, v in ipairs(l) do choices[#choices + 1] = { v.t0, v.zone .. " · " .. ns.Date("%d/%m", v.t0) } end
    x = x + 1
    ns._ToolChoice(x, FrEn("Soirée", "Night"), choices, n.t0, function(v) hub.gReportId = v; reload() end)
  end
  toolButton(x + 1, FrEn("Copier le texte", "Copy the text"), 130, function()
    ns:ShowText(FrEn("Compte rendu", "Report") .. " · " .. n.zone, FrEn("Ctrl+C pour copier, puis colle-le où tu veux.", "Ctrl+C to copy, then paste it wherever you like."), R.text(n))
  end, nil, "primary")
  toolButton(x + 2, FrEn("Effacer", "Delete"), 80, function()
    ns.Ask({ text = FrEn("Effacer le compte rendu de cette soirée ?", "Delete this night's report?"), onAccept = function() R.forget(n); hub.gReportId = nil; reload() end })
  end)
end

function R.list()
  local n = current()
  hub.pageSub:SetText(FrEn("Ce que ton addon a vu pendant le raid. Rien n'est envoyé d'ici.", "What your addon saw during the raid. Nothing is sent from here."))
  if not n then
    return {}, ns:ConfortOn(KEY)
      and FrEn("Aucune soirée pour l'instant.\n\nLe compte rendu s'écrit tout seul pendant ton prochain raid : boss, butin et présence.",
        "No night yet.\n\nThe report writes itself during your next raid: bosses, loot and attendance.")
      or FrEn("Le compte rendu est coupé.\n\nAllumé, il note pendant tes raids les boss vaincus ou ratés, le butin et la présence de chacun.",
        "The report is off.\n\nOnce on, it notes during your raids the bosses defeated or failed, the loot and everyone's attendance.")
  end
  local bs, kills, fails = R.bosses(n)
  local who, total = R.people(n)
  local e, missing = R.outing(n)
  local rows = {}
  for i = 1, math.min(3, #(missing or {})) do
    local m = missing[i]
    local full = ns:GuildRoster()[m.key] and m.key or nil
    rows[i] = { icon = full and classIcon(ns:GuildRoster()[full].class) or "Interface\\Icons\\INV_Misc_QuestionMark", title = m.name,
      sub = FrEn("Inscrit présent, pas vu dans le raid", "Signed up, not seen in the raid"), tip = full and "Clic : sa fiche" or nil,
      go = full and function() ns._GuildOpenSheet(full) end or nil }
  end
  ns._Hero({ icon = DRAGON, over = dayLine(n), title = n.zone, pct = #bs > 0 and kills / #bs * 100 or nil,
    line = ns.N(#who, FrEn("joueur", "player"), FrEn("joueurs", "players")) .. " · " .. ns.N(total, FrEn("combat de boss", "boss fight"), FrEn("combats de boss", "boss fights")),
    stats = { { kills, FrEn("boss vaincus", "bosses defeated"), kills > 0 and GREEN_T or nil, FrEn("boss vaincu", "boss defeated") },
      { fails, FrEn("essais ratés", "failed tries"), fails > 0 and RED_T or nil, FrEn("essai raté", "failed try") },
      { #n.loot, FrEn("objets épiques", "epic items"), nil, FrEn("objet épique", "epic item") } },
    head = e and (#missing > 0 and FrEn("Inscrits, pas vus", "Signed up, not seen") .. (#missing > 3 and (" (" .. #missing .. ")") or "") or FrEn("Sortie de guilde", "Guild event"))
      or FrEn("Sortie de guilde", "Guild event"),
    rows = rows, none = e and FrEn("Tous les inscrits étaient là.", "Everyone who signed up was there.") or FrEn("Pas de sortie de guilde ce soir-là.", "No guild event that night.") })

  local list = {}
  if #bs > 0 then
    list[#list + 1] = { header = FrEn("Boss", "Bosses"), count = kills .. " / " .. #bs }
    for i, b in ipairs(bs) do
      local sub
      if b.ok then
        sub = FrEn("Vaincu", "Defeated") .. (b.d and (FrEn(" en ", " in ") .. span(b.d)) or "") .. (b.fails > 0 and (" · " .. FrEn("après ", "after ") .. triesText(b.fails)) or "")
      else sub = FrEn("Non vaincu", "Not defeated") .. " · " .. ns.N(b.tries, FrEn("essai", "try"), FrEn("essais", "tries")) end
      list[#list + 1] = { key = "rr:b" .. i, rawTitle = true, title = b.a, quality = 1, icon = b.ok and DRAGON or DOWN, sub = sub,
        right = hour(b.ok and b.t or b.last or n.t0), color = b.ok and GREEN_T or RED_T }
    end
  end
  if #n.loot > 0 then
    list[#list + 1] = { header = FrEn("Butin", "Loot"), count = #n.loot }
    for i, x in ipairs(n.loot) do
      local w = n.who[x.w]
      list[#list + 1] = { key = "rr:l" .. i, id = x.i, link = x.l, noWish = true, rawSub = true,
        sub = (w and w.c and ("|cff" .. ns.ClassHex(w.c)) or "") .. x.w .. (w and w.c and "|r" or "") .. (x.b and (" · " .. x.b) or ""), right = hour(x.t) }
    end
  end
  if #who > 0 then
    list[#list + 1] = { header = FrEn("Présence", "Attendance"), count = #who }
    local roster = ns:GuildRoster()
    for i, p in ipairs(who) do
      local full = ns.GuildFullName and ns.GuildFullName(p.name)
      full = full and roster[full] and full or nil
      local pct = total > 0 and math.floor(math.min(1, p.n / total) * 100 + 0.5) or 100
      list[#list + 1] = { key = "rr:p" .. p.name, rawTitle = true, title = p.name, titleColor = p.c and classColor(p.c) or nil, quality = 1,
        icon = p.c and classIcon(p.c) or "Interface\\Icons\\INV_Misc_QuestionMark",
        sub = (total > 0 and (p.all and FrEn("À tous les combats", "At every fight") or string.format(FrEn("%d combats sur %d", "%d fights out of %d"), p.n, total)) or FrEn("Dans le raid", "In the raid"))
          .. ((p.f and p.l) and (" · " .. hour(p.f) .. FrEn(" à ", " to ") .. hour(p.l)) or ""),
        right = pct .. " %", rightColor = p.all and GREEN_T or (pct < 50 and RED_T or GOLD_T),
        onClick = full and function() ns._GuildOpenSheet(full) end or nil, tip = full and "Clic : sa fiche" or nil }
    end
  end
  return list
end
end)
