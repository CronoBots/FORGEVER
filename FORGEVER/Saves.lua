local _, ns = ...

-- Raids de la semaine : ceux que chacun de tes personnages a déjà faits (liste du jeu, GetSavedInstanceInfo), la remise à
-- zéro, et les donjons visités dans la dernière heure. La guilde voit qui est encore libre (fiche de guilde, Guild.lua).
--   * remise à zéro de tous les raids le même jour chaque semaine, le mercredi à 5 h en Europe
--     (worldofwarcraft.blizzard.com/news/24320506) : l'heure exacte est demandée au jeu, jamais calculée ici ;
--   * cinq entrées par heure au plus dans un même donjon (correctif du 20/11/2026, news.blizzard.com/article/24315281).
-- Raids : numéros de carte et noms de la table Map du client Forever (wago.tools, build 1.60.1.71346).

local HOUR_MAX, HOUR, WEEK = 5, 3600, 7 * 86400
ns.RAIDS = {
  { map = 3052, zid = 16871, size = 10, boss = 8, date = "2026-12-09" },
  { map = 2981, zid = 16597, size = 20, boss = 13, date = "2026-12-09" },
  { map = 249, zid = 2159, size = 40, boss = 1 },
  { map = 409, zid = 2717, size = 40 }, { map = 469, zid = 2677, size = 40 }, { map = 309, zid = 1977, size = 20 },
  { map = 509, zid = 3429, size = 20 }, { map = 531, zid = 3428, size = 40 }, { map = 533, zid = 3456, size = 40 },
}
local function num(v) return ns.isNum(v) and v or nil end
local function now() return (GetServerTime and GetServerTime()) or time() end
ns.ServerNow = now

-- Raids ouverts aujourd'hui, avec leur nom dans la langue du jeu
function ns:OpenRaids()
  local out, today = {}, ns.ContentToday()
  for _, r in ipairs(ns.RAIDS) do
    local open
    if r.zid then open = ns:InstanceOpen(r.zid, today) else open = r.date <= today end
    if open then out[#out + 1] = r end
  end
  return out
end
function ns.RaidName(r)
  if r.zid then return ns.InstanceName(r.zid) end
  return r.name
end

-- « 5 j 3 h », « 3 h 12 », « 12 min »
function ns.SpanText(s)
  s = math.max(0, math.floor(tonumber(s) or 0))
  local d, h, m = math.floor(s / 86400), math.floor(s / 3600) % 24, math.floor(s / 60) % 60
  if d > 0 then return d .. ns.FrEn(" j", " d") .. (h > 0 and " " .. h .. " h" or "") end
  if h > 0 then return h .. " h" .. (m > 0 and string.format(" %02d", m) or "") end
  return math.max(1, m) .. " min"
end

---------------------------------------------------------------------------
-- Quel raid ? Le texte d'une sortie est libre (« MC », « Onyxia », « AQ40 »…) ; le raid, puis l'accès demandé
---------------------------------------------------------------------------
-- { numéro de carte (ns.RAIDS), accès demandé (ns.ATTUNEMENTS), mots qui le désignent }
local NAMES = {
  { 409, "mc", "mc", "coeur du magma", "molten core", "magma" },
  { 469, "bwl", "bwl", "aile noire", "blackwing" },
  { 249, "ony", "ony", "onyxia" },
  { 533, "naxx", "naxx", "naxxramas" },
  { 309, nil, "zg", "zul'gurub", "zul gurub" },
  { 509, nil, "aq20", "ruines", "ruins" },
  { 531, nil, "aq40", "aq", "ahn'qiraj" },
  { 2981, nil, "hyjal" },
  { 3052, nil, "saisons", "barrow", "barrows" },
}
-- L'accès demandé par un raid (clé de ns.ATTUNEMENTS), nil : aucun
function ns.RaidAccessOf(map) for _, n in ipairs(NAMES) do if n[1] == map then return n[2] end end end
-- Accès qu'il te manque encore pour entrer dans ce raid : { a, done, total } (nil : rien à faire avant)
function ns:RaidLock(map)
  local key = ns.RaidAccessOf(map)
  if not key or self:AttuneState(key) ~= "open" then return nil end
  for _, a in ipairs(ns.ATTUNEMENTS or {}) do
    if a.key == key then
      local p = self:AttuneProgress(a)
      if p.done or ns.AttOf(self:UpdateMyRecord(), key) then return nil end
      return { a = a, done = p.count or 0, total = p.total or 0 }
    end
  end
end
-- Le même pour un autre de tes personnages, d'après sa fiche (sans l'avancée) ; pas de fiche : on ne sait pas, nil
function ns:RaidLockOf(char, rec, map)
  if char == self.charKey then return self:RaidLock(map) end
  local key = ns.RaidAccessOf(map)
  if not key or type(rec) ~= "table" or self:AttuneState(key) ~= "open" or ns.AttOf(rec, key) then return nil end
  for _, a in ipairs(ns.ATTUNEMENTS or {}) do if a.key == key then return { a = a, done = 0, total = 0 } end end
end
-- Raids que tu peux faire cette semaine : ouverts, pas encore faits, accès obtenu. Rend la liste, combien attendent un accès, et combien ne
-- sont pas encore lus (à la connexion, avant la réponse du jeu : ni faits, ni à faire)
function ns:RaidsToDo()
  local out, locked, unread = {}, 0, 0
  for _, r in ipairs(self:OpenRaids()) do
    local s, unknown = self:SaveOf(self.charKey, r)
    if not s then
      if self:RaidLock(r.map) then locked = locked + 1 elseif unknown then unread = unread + 1 else out[#out + 1] = r end
    end
  end
  return out, locked, unread
end
function ns.RaidOfText(txt)
  local t = " " .. ns.Fold(txt or ""):gsub("[’`]", "'") .. " "
  for _, n in ipairs(NAMES) do
    for i = 3, #n do
      local s, e = t:find(n[i], 1, true)
      -- (sigle : mot entier ; nom : n'importe où)
      if s and (#n[i] > 4 or (t:sub(s - 1, s - 1):match("[^%w]") and t:sub(e + 1, e + 1):match("[^%w]"))) then
        for _, r in ipairs(ns.RAIDS) do if r.map == n[1] then return r, n[2] end end
      end
    end
  end
  return nil
end

---------------------------------------------------------------------------
-- Sauvegardes de chaque personnage
---------------------------------------------------------------------------
local function store() ns.db.saves = ns.db.saves or {}; return ns.db.saves end
local function same(a, b)
  if not a or #a ~= #b then return false end
  for i, x in ipairs(a) do
    local y = b[i]
    if x.m ~= y.m or x.n ~= y.n or x.d ~= y.d or math.abs(x.at - y.at) > 120 then return false end
  end
  return true
end
-- Relit la liste du jeu ; renvoie true si quelque chose a changé
function ns:ReadSaves()
  if not (self.db and self.charKey and GetNumSavedInstances and GetSavedInstanceInfo) then return false end
  local ok, n = pcall(GetNumSavedInstances)
  if not ok or not num(n) then return false end
  local list, t = {}, now()
  for i = 1, n do
    local okI, name, _, reset, _, locked, extended, _, isRaid, size, _, total, done, _, map = pcall(GetSavedInstanceInfo, i)
    if okI and ns.isStr(name) and num(reset) and reset > 0 and (locked or extended) then
      list[#list + 1] = { n = name, m = num(map) or 0, at = math.floor((t + reset) / 60 + 0.5) * 60, raid = isRaid and true or false,
        size = num(size) or 0, d = num(done) or 0, k = num(total) or 0 }
    end
  end
  table.sort(list, function(a, b) if a.m ~= b.m then return a.m < b.m end return a.n < b.n end)
  local s = store()
  local old = s[self.charKey]
  local changed = not (old and same(old.l, list))
  s[self.charKey] = { t = t, l = list }
  return changed
end
-- Sauvegarde encore valable de ce personnage pour ce raid ; nil : libre. Deuxième valeur : jamais lu (état inconnu).
function ns:SaveOf(key, r)
  local s = store()[key]
  if not s then return nil, true end
  for _, x in ipairs(s.l) do
    if x.at > now() and (x.m == r.map or (x.m == 0 and x.raid and (x.n == ns.RaidName(r) or x.n == ns.Tr(ns.RaidName(r))))) then return x end
  end
  return nil, false
end
-- Prochaine remise à zéro : celle d'une sauvegarde en cours, sinon celle que donne le jeu ; nil si aucune n'est connue
function ns:RaidReset()
  local t = now()
  for _, s in pairs(store()) do
    for _, x in ipairs(s.l) do if x.raid and x.at > t and x.at - t <= WEEK + 3600 then return x.at end end
  end
  local f = C_DateAndTime and C_DateAndTime.GetSecondsUntilWeeklyReset
  local ok, s = pcall(f or function() end)
  if ok and num(s) and s > 0 and s <= WEEK then return math.floor((t + s) / 60 + 0.5) * 60 end
  return nil
end
-- « mercredi 16/12 à 05:00 »
local DAY = { "dimanche", "lundi", "mardi", "mercredi", "jeudi", "vendredi", "samedi" }
function ns.ResetText(at) return DAY[date("*t", at).wday] .. " " .. ns.Date("%d/%m à %H:%M", at) end

-- Fiche de guilde : « carte.fin.vaincus.total,… » (fin en minutes) ; « - » : aucune sauvegarde (28e champ suivant : le 29e)
function ns.EncodeSaves(saves)
  if type(saves) ~= "table" then return "" end
  local t = {}
  for map, x in pairs(saves) do
    if x.at > now() and #t < 12 then t[#t + 1] = string.format("%d.%d.%d.%d", map, math.floor(x.at / 60), x.d or 0, x.k or 0) end
  end
  table.sort(t)
  return #t > 0 and table.concat(t, ",") or "-"
end
function ns.DecodeSaves(s)
  if not ns.isStr(s) or s == "" or #s > 400 then return nil end
  local out, t, n = {}, now(), 0
  if s == "-" then return out end
  for map, at, d, k in s:gmatch("(%d+)%.(%d+)%.(%d+)%.(%d+)") do
    map, at, d, k = tonumber(map), tonumber(at) * 60, tonumber(d), tonumber(k)
    -- (date impossible ou nombre de boss absurde : message abîmé ou forgé)
    if map > 0 and map < 1e5 and at > t and at < t + WEEK + 7200 and d <= 40 and k <= 40 and n < 12 then out[map] = { at = at, d = d, k = k }; n = n + 1 end
  end
  return out
end
-- Les raids faits par ce personnage, pour sa fiche de guilde ; nil s'ils n'ont pas encore été lus
function ns:MySaves()
  local s = self.charKey and store()[self.charKey]
  if not s then return nil end
  local out = {}
  for _, x in ipairs(s.l) do if x.raid and x.m > 0 and x.at > now() then out[x.m] = { at = x.at, d = x.d, k = x.k } end end
  return out
end
-- Un membre de la guilde a-t-il déjà fait ce raid ? sauvegarde ; nil, false : libre ; nil, true : on ne sait pas
function ns.MemberSave(m, map)
  if not (m and type(m.saves) == "table") then return nil, true end
  local x = m.saves[map]
  if x and x.at > now() then return x, false end
  return nil, false
end

---------------------------------------------------------------------------
-- Donjons de la dernière heure : une entrée = une copie de l'instance. Revenir dans la même ne compte pas ; on la reconnaît
-- à l'absence de réinitialisation, puis au numéro de copie lu sur la première créature vue (DungeonWindow.lua).
---------------------------------------------------------------------------
local function entries()
  ns.db.entries = ns.db.entries or {}
  local t, l = now(), ns.db.entries
  for i = #l, 1, -1 do if t - (l[i].at or 0) >= HOUR or l[i].at > t + 60 then table.remove(l, i) end end
  return l
end
local inside -- { m, n, at, e = entrée, unsure = peut-être une nouvelle copie }
-- Dernière copie de chaque personnage, gardée au-delà de l'heure : y revenir du cimetière n'est pas une nouvelle entrée
local BACK = 1800 -- (une instance laissée vide se remet à zéro toute seule au bout d'une demi-heure)
local function lastIn() ns.db.lastIn = ns.db.lastIn or {}; return ns.db.lastIn end
local function add(m, n, at, copy)
  local l = entries()
  local e = { m = m, n = n, at = at, w = ns.charKey, c = copy }
  l[#l + 1] = e
  local same_, first = 0, nil
  for _, x in ipairs(l) do if x.m == m then same_ = same_ + 1; first = math.min(first or x.at, x.at) end end
  if same_ == HOUR_MAX and ns:ConfortOn("instanceLimit") then
    ns.Notice(string.format("%s : %d entrées en une heure, le maximum permis par le jeu. La suivante sera possible à %s.", n, HOUR_MAX, date("%H:%M", first + HOUR)))
  end
  return e
end
local function enter()
  local ok, isIn, kind = pcall(IsInInstance or function() end)
  if not (ok and isIn and (kind == "party" or kind == "raid")) then
    inside = nil
    local l = lastIn()[ns.charKey]
    if l and not l.out then l.out = now() end
    return
  end
  local okI, name, _, _, _, _, _, _, map = pcall(GetInstanceInfo or function() end)
  if not (okI and ns.isStr(name) and num(map)) then return end
  if inside and inside.m == map then return end
  local last
  for _, e in ipairs(entries()) do if e.m == map and e.w == ns.charKey then last = e end end
  local l = lastIn()[ns.charKey]
  if not last and l and l.e.m == map and l.e.c and now() - (l.out or now()) < BACK then last = l.e end
  if last and not last.r then inside = { m = map, n = name, at = now(), e = last, unsure = true }
  else inside = { m = map, n = name, at = now(), e = add(map, name, now()) } end
  lastIn()[ns.charKey] = { e = inside.e }
  ns:RefreshHubSoon("saves")
end
-- Numéro de la copie où l'on est, lu sur une créature
function ns.InstanceCopySeen(copy)
  if not (inside and copy) then return end
  if not inside.e.c then inside.e.c = copy
  elseif inside.e.c ~= copy then
    inside.e = add(inside.m, inside.n, inside.unsure and inside.at or now(), copy)
    lastIn()[ns.charKey] = { e = inside.e }
    ns:RefreshHubSoon("saves")
  end
  inside.unsure = false
end
-- « Le Gouffre de Ragefeu a été réinitialisé. » : la prochaine entrée est une nouvelle instance
local function wasReset(msg)
  if type(msg) ~= "string" or (issecretvalue and issecretvalue(msg)) then return end
  local pat = rawget(_G, "INSTANCE_RESET_SUCCESS")
  if type(pat) ~= "string" then return end
  local function mark(e) if not e.r and msg == pat:gsub("%%s", (e.n:gsub("%%", "%%%%"))) then e.r = true end end
  for _, e in ipairs(entries()) do mark(e) end
  for _, l in pairs(lastIn()) do mark(l.e) end
end
-- { { m, n, count, at = heure où une place se libère }, … } : les donjons de la dernière heure, le plus visité d'abord
function ns:HourEntries()
  local by, out = {}, {}
  for _, e in ipairs(entries()) do
    local x = by[e.m]
    if not x then x = { m = e.m, n = e.n, count = 0, who = {} }; by[e.m] = x; out[#out + 1] = x end
    x.count = x.count + 1
    x.free = math.min(x.free or math.huge, e.at + HOUR)
    x.last = math.max(x.last or 0, e.at)
    if e.w and not x.who[e.w] then x.who[e.w] = true; x.who[#x.who + 1] = e.w end
  end
  table.sort(out, function(a, b) if a.count ~= b.count then return a.count > b.count end return a.last > b.last end)
  return out, HOUR_MAX
end

---------------------------------------------------------------------------
-- Lecture : à la connexion, après chaque boss, et quand la page s'ouvre
---------------------------------------------------------------------------
local asked = 0
function ns:AskSaves()
  if not RequestRaidInfo or now() - asked < 5 then return end
  asked = now()
  pcall(RequestRaidInfo)
end
local f = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_ENTERING_WORLD", "UPDATE_INSTANCE_INFO", "ENCOUNTER_END", "CHAT_MSG_SYSTEM" }) do pcall(f.RegisterEvent, f, e) end
f:SetScript("OnEvent", function(_, event, msg)
  if not (ns.db and ns.charKey) then return end
  if event == "CHAT_MSG_SYSTEM" then if ns.db.lastIn then wasReset(msg) end
  elseif event == "UPDATE_INSTANCE_INFO" then
    if ns:ReadSaves() then
      for _, page in ipairs({ "saves", "home", "chars" }) do ns:RefreshHubSoon(page) end -- (seule la page affichée se redessine)
      if ns.RecordSoon then ns:RecordSoon(10) end -- la guilde le sait aussi (envois regroupés : RecordSoon)
    end
  elseif event == "ENCOUNTER_END" then C_Timer.After(4, function() ns:AskSaves() end)
  else
    C_Timer.After(1, function() if ns.db then enter() end end)
    C_Timer.After(6, function() ns:AskSaves() end)
  end
end)
ns._SavesFrame = f -- (tests)
