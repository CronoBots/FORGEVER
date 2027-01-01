local ADDON, ns = ...

-- Confort, « Alertes et suivis » : la course en donjon. Temps, expérience et or gagnés en haut de la fenêtre du donjon
-- (DungeonWindow.lua), heure de chaque boss, meilleur temps et historique. Idée étudiée dans OneForAll (GPL-3), écrite
-- pour FORGEVER. Rien n'est lu dans le journal de combat : les boss vaincus viennent de la fenêtre du donjon.

local RESUME, MAX_RUNS = 30 * 60, 50 -- une instance vide se réinitialise au bout d'une demi-heure ; courses gardées
-- Dernier boss de chaque donjon connu : il arrête le temps. Ailleurs (donjons propres à Forever), tous les boss de la base
local FINAL = {}
for _, id in ipairs({ 639, 3654, 4275, 4829, 1716, 7800, 4421, 4543, 6487, 3975, 3977, 7358, 2748, 7267, 12201, 5709, 9019, 9568, 10363,
  11492, 11486, 11501, 1853, 10812, 10440, 11520, 11502, 11583, 15727, 15990 }) do FINAL[id] = true end
function ns.IsFinalBoss(npc) return FINAL[npc] == true end

local cur -- course en cours, gardée par personnage : { key, zid, start, last, open, killed, xp, gold, deaths, partial, copy, done,
-- at (heure de la mort de chaque boss), before (boss tombés avant ton arrivée, dits par le groupe : leur heure, ou 0) }
local xpLast, xpMax, purse
local ticker

local function num(v) return ns.isNum(v) and v or nil end
local function now() return time() end
local function char() return ns.ConfortChar() end
-- Les choix de chacun à un jet, en une seule ligne une fois la course finie (e.a = « nom;CLASSE;choix;dé~… » au lieu d'une
-- petite table par joueur, e.all) : mesuré le 01/01/2027, 49 donjons prenaient 1 Mo de mémoire, presque tout ici
local function packRolls(list)
  for _, e in ipairs(type(list) == "table" and list or {}) do
    if type(e) == "table" and type(e.all) == "table" then
      local out = {}
      for _, p in ipairs(e.all) do
        if type(p) == "table" and ns.isStr(p.n) then out[#out + 1] = p.n:gsub("[;~]", "") .. ";" .. (ns.isStr(p.c) and p.c or "") .. ";" .. (num(p.s) or "") .. ";" .. (num(p.r) or "") end
      end
      e.a, e.all = #out > 0 and table.concat(out, "~") or nil, nil
    end
  end
  return list
end
local function choices(e)
  if type(e.all) == "table" then return e.all end
  local out = {}
  for n, c, s, r in tostring(e.a or ""):gmatch("([^;~]+);([^;~]*);([^;~]*);([^;~]*)") do out[#out + 1] = { n = n, c = c ~= "" and c or nil, s = tonumber(s), r = tonumber(r) } end
  return out
end
local packed -- (les courses d'avant, ou importées : rangées à la première lecture)
local function runs()
  local c = char()
  c.runs = c.runs or {}
  if packed ~= c.runs then
    for _, x in ipairs(c.runs) do if type(x) == "table" then packRolls(x.rolls) end end
    packed = c.runs
  end
  return c.runs
end
ns._RunChoices, ns._RunPack = choices, packRolls -- (tests)
local tidy = CreateFrame("Frame")
tidy:RegisterEvent("PLAYER_LOGIN")
tidy:SetScript("OnEvent", function(self) self:UnregisterAllEvents(); C_Timer.After(8, ns._RunTidy) end)
function ns._RunTidy()
  if not ns.db then return end
  pcall(runs)
  -- (tes autres personnages aussi : sinon leur sauvegarde restait lourde jusqu'à leur prochaine connexion)
  for _, c in pairs(type(ns.db.confortChar) == "table" and ns.db.confortChar or {}) do
    for _, x in ipairs(type(c) == "table" and type(c.runs) == "table" and c.runs or {}) do if type(x) == "table" then packRolls(x.rolls) end end
  end
end
-- Départ du temps (Réglages › « Le temps part ») : en entrant (comme avant), au premier ennemi vaincu ou au premier boss
local function startMode() local m = ns:Confort("runStart"); return (m == "kill" or m == "boss") and m or "entry" end
-- Records : un par façon de compter (un temps compté dès l'entrée ne se compare pas à un temps compté au premier boss),
-- avec l'heure de chaque boss dans la course du record (pour l'écart en direct)
local function bestOf(kind, mode)
  mode = mode or (cur and cur.mode) or startMode()
  local c, k = char(), kind .. (mode == "entry" and "" or ("_" .. mode))
  c[k] = type(c[k]) == "table" and c[k] or {}
  return c[k]
end
local function best(mode) return bestOf("runBest", mode) end
local function bestKills(mode) return bestOf("runBestKills", mode) end
local function clock(s)
  s = math.max(0, math.floor(s))
  local h, m = math.floor(s / 3600), math.floor(s / 60) % 60
  return h > 0 and string.format("%d:%02d:%02d", h, m, s % 60) or string.format("%d:%02d", m, s % 60)
end
local function count(t) local n = 0; for _ in pairs(t or {}) do n = n + 1 end return n end
-- Objets ramassés : leur valeur, comptée comme par le compteur de farm (ConfortFarm.lua). Demandé le 11/12/2026
local function loot(r)
  local none = { coin = 0, ah = 0, vendor = 0, total = 0, rows = {} }
  if not (r and r.items and next(r.items) and ns.LootWorth) then return none end
  local ok, c = pcall(ns.LootWorth, { coin = 0, items = r.items })
  return ok and type(c) == "table" and c or none
end
local function readPurse()
  xpLast, xpMax = num(UnitXP and UnitXP("player")), num(UnitXPMax and UnitXPMax("player"))
  purse = num(GetMoney and GetMoney())
end

-- Objets bleus et violets ramassés pendant la course (leur couleur dans le lien), 8 au plus
local QUALITY = { ["0070dd"] = 3, ["a335ee"] = 4, ["ff8000"] = 5 }
local function notable(r)
  local out = {}
  for _, x in pairs(r.items or {}) do
    local c = type(x) == "table" and ns.isStr(x.link) and x.link:match("|c%x%x(%x%x%x%x%x%x)")
    if c and QUALITY[c:lower()] and #out < 8 then out[#out + 1] = x.id end
  end
  table.sort(out)
  return #out > 0 and out or nil
end
-- Taille du groupe : 1 seul, sinon le nombre de joueurs (le plus grand vu pendant la course)
local function groupSize()
  local n = GetNumGroupMembers and GetNumGroupMembers() or 0
  return ns.isNum(n) and n > 1 and n or 1
end
-- Fin de la course : elle rejoint l'historique si elle a servi à quelque chose
local function finish(r)
  if ticker then ticker:Cancel(); ticker = nil end
  if not r or r.saved then return end
  r.open, r.saved = false, true
  local got = loot(r).total
  local kept = notable(r)
  -- Gain de chaque objet gardé, lu au moment où tu l'as ramassé (avant de le porter)
  local gains
  for _, id in ipairs(kept or {}) do local g = r.gains and num(r.gains[id]); if g then gains = gains or {}; gains[id] = g end end
  r.items = nil
  if count(r.killed) == 0 and (r.xp or 0) == 0 then return end
  local t = runs()
  local kills
  for npc, s in pairs(r.killed or {}) do kills = kills or {}; kills[npc] = s end
  table.insert(t, 1, { zid = r.zid, at = r.start, d = r.done or math.max(0, r.last - r.start), full = r.done ~= nil, record = r.record or nil,
    mode = r.mode ~= "entry" and r.mode or nil,
    boss = count(r.killed), xp = r.xp or 0, gold = (r.gold or 0) + got, loot = got > 0 and got or nil, deaths = r.deaths or 0,
    kills = kills, items = kept, gains = gains, group = r.group, drops = r.drops, rolls = r.rolls and #r.rolls > 0 and packRolls(r.rolls) or nil })
  while #t > MAX_RUNS do table.remove(t) end
end

local function run()
  if ticker or not cur or cur.done or cur.wait or not C_Timer.NewTicker then return end
  ticker = C_Timer.NewTicker(1, function()
    if ns.PaintRunFoot and ns:ConfortOn("dungeonRun") then ns.PaintRunFoot() end
  end)
end
-- Autres parties du même donjon (Stratholme vivante, puis mort-vivante), en attente : chacune a son temps, son or, ses boss
local function parts() local c = char(); c.runParts = type(c.runParts) == "table" and c.runParts or {}; return c.runParts end
local function partList()
  local out = {}
  for _, x in pairs(parts()) do if type(x) == "table" and x.start then out[#out + 1] = x end end
  table.sort(out, function(a, b) return a.start < b.start end)
  return out
end
local function finishAll(r)
  for _, x in ipairs(partList()) do finish(x) end
  char().runParts = nil
  finish(r)
end
local function start(key, zid, partial)
  local mode = startMode()
  cur = { key = key, zid = zid, start = now(), last = now(), open = true, killed = {}, xp = 0, gold = 0, items = {}, deaths = 0, partial = partial or nil,
    group = groupSize(), mode = mode, wait = mode ~= "entry" and mode or nil }
  char().run = cur
end
-- Le temps attendu part maintenant (premier ennemi vaincu, premier boss) : le départ est cette heure-là
local function go(at)
  if not (cur and cur.wait) then return end
  cur.wait = nil
  cur.start = at or now()
  run()
end

-- Passage d'une partie du donjon à l'autre : la course en cours attend, celle de l'autre partie commence ou reprend
-- (demandé le 11/12/2026 : « on a enchaîné sur la partie morte et ça a rien changé ? »)
function ns.RunWing(zid)
  if not (cur and zid) or cur.zid == zid then return end
  local p, t = parts(), now()
  -- Aucun boss vaincu jusqu'ici : la partie était mal devinée à l'entrée, le temps continue
  if not p[zid] and not next(cur.killed) then cur.zid = zid return end
  cur.last, cur.away = t, t
  p[cur.zid] = cur
  local r = p[zid]
  if type(r) == "table" then
    p[zid] = nil
    r.start, r.last, r.away = r.start + t - (r.away or t), t, nil
    cur = r
  else
    local copy = cur.copy
    start(cur.key, zid, true) -- (commencée en route : son temps ne vaut pas un record)
    cur.copy = copy
  end
  char().run = cur
  if cur.done then if ticker then ticker:Cancel(); ticker = nil end else run() end
end

-- Entrée, ou retour. sure : la partie est certaine (lieu reconnu). Quand la course reprend (interface rechargée, course au
-- cadavre), renvoie les boss déjà vaincus et la partie où elle en est
function ns.RunEnter(key, zid, sure)
  if not ns.db then return end
  if cur and cur.open and cur.key == key then ns.RunWing(zid) return end
  local r, again = char().run, false
  if type(r) == "table" and r.start and r.key == key and now() - (r.last or 0) < RESUME then
    if r.open then
      cur = r; cur.zid, cur.items = r.zid or zid, type(r.items) == "table" and r.items or {}
      readPurse(); run()
      if sure then ns.RunWing(zid) end
      local dead, all = {}, partList()
      all[#all + 1] = cur
      for _, x in ipairs(all) do
        for npc in pairs(x.killed or {}) do dead[npc] = true end
        for npc in pairs(x.before or {}) do dead[npc] = true end
      end
      return dead, cur.zid
    end
    again = count(r.killed) > 0 -- (sorti puis revenu : peut-être la même instance, son temps ne vaut pas un record)
  end
  finishAll(r)
  readPurse(); start(key, zid, again); run()
end
-- Sortie ; en fantôme, la course continue
function ns.RunLeave(ghost)
  if not cur then return end
  cur.last = now()
  if not ghost then finishAll(cur) elseif ticker then ticker:Cancel(); ticker = nil end
  cur = nil
end
-- Copie de l'instance (lue sur une créature) : vraie si ce n'est plus la même, la course repart alors de zéro
function ns.RunCopy(copy)
  if not cur then return false end
  local other = cur.copy and cur.copy ~= copy
  if other then local key, zid = cur.key, cur.zid; finishAll(cur); start(key, zid); run() end
  cur.copy = copy
  return other and true or false
end

local function allKilled(zid)
  local z = ns.InstanceIndex and ns:InstanceIndex()[zid]
  local n = 0
  for npc in pairs(z and z.bosses or {}) do
    -- (boss rare : pas toujours là ; boss de l'autre camp : amical pour toi ; ils n'empêchent pas de finir)
    if npc > 0 and not (ns.IsRareBoss and ns.IsRareBoss(npc)) and not (ns.BossOtherSide and ns.BossOtherSide(npc)) then
      if FINAL[npc] or not (cur.killed[npc] or cur.before and cur.before[npc]) then return false end -- (dernier boss connu : c'est lui qui décide)
      n = n + 1
    end
  end
  return n > 1
end
local function before(r, npc, at) r.before = r.before or {}; r.before[npc] = at or 0 end
local function killed(r, npc, at) r.killed[npc] = math.max(0, at - r.start); r.at = r.at or {}; r.at[npc] = at end
-- Boss vaincu. at : son heure, dite par le groupe (RunTold) ; nil : devant toi
function ns.RunBoss(npc, zid, at)
  if not cur then return end
  if zid and zid ~= cur.zid then
    local other = parts()[zid]
    -- (corps d'un boss de la partie déjà quittée, croisé après coup)
    if type(other) == "table" then if not other.killed[npc] then killed(other, npc, at or other.away or now()) end return end
    if at then before(cur, npc, at) return end -- (l'autre partie, où tu n'es pas encore allé)
    ns.RunWing(zid)
  end
  if cur.killed[npc] then return end
  if cur.wait then go(at or now()) end -- (personne n'a lancé le temps avant : il part avec ce boss)
  killed(cur, npc, at or now())
  cur.group = math.max(cur.group or 1, groupSize())
  local t = cur.killed[npc]
  cur.last = now()
  if cur.done or not (FINAL[npc] or allKilled(cur.zid)) then return end
  cur.done = t
  if ticker then ticker:Cancel(); ticker = nil end
  local old = best()[cur.zid]
  local name = ns.InstanceName and ns.InstanceName(cur.zid) or "Donjon"
  cur.prevBest = old
  if not cur.partial and (not old or t < old) then
    best()[cur.zid] = t; cur.record = old ~= nil
    local k = {}
    for n, s2 in pairs(cur.killed) do k[n] = s2 end
    bestKills()[cur.zid] = k
  end
  if not ns:ConfortOn("dungeonRun") then return end
  ns.NoticeAuto("runSay", name .. " : terminé en " .. clock(t) .. "." .. (cur.record and " C'est ton nouveau record !" or old and not cur.partial and " Ton record : " .. clock(old) .. "." or ""))
end
-- Boss vaincu sans toi. Tombé depuis ton entrée : compté à son heure ; avant : coché, mais ton temps ne vaut pas un record
function ns.RunTold(npc, zid, at)
  if not cur then return end
  local here = not zid or zid == cur.zid
  local r = here and cur or parts()[zid]
  if at and (type(r) ~= "table" or at >= r.start) then ns.RunBoss(npc, zid, at) return end
  before(type(r) == "table" and r or cur, npc, at)
  if here then cur.partial = true end
end
-- L'heure où il est tombé (nil : inconnue), et s'il l'était avant ton arrivée
local function each(fn)
  if not cur then return nil end
  for _, x in ipairs(partList()) do local v = fn(x); if v then return v end end
  return fn(cur)
end
function ns.RunBossAt(npc)
  return each(function(x)
    local b = num(x.before and x.before[npc])
    return num(x.at and x.at[npc]) or num(x.killed and x.killed[npc]) and x.start + x.killed[npc] or b and b > 0 and b or nil
  end)
end
function ns.RunBossBefore(npc) return each(function(x) return x.before and x.before[npc] ~= nil end) or false end
function ns.RunBossTime(npc)
  local t = cur and ns:ConfortOn("dungeonRun") and num(cur.killed[npc])
  if cur and not t and ns:ConfortOn("dungeonRun") then for _, x in ipairs(partList()) do t = t or num(x.killed and x.killed[npc]) end end
  return t and clock(t) or nil
end

-- Heure de chaque boss dans la course du record : gardée avec le record, sinon retrouvée dans l'historique
local function refKills(zid, rec)
  local k = bestKills()[zid]
  if k then return k end
  for _, x in ipairs(runs()) do
    if x.zid == zid and x.full and x.d == rec and (x.mode or "entry") == (cur.mode or "entry") then return x.kills end
  end
end
-- Écart avec le record (secondes, négatif : en avance). Pendant la course : au dernier boss vaincu, comparé à son heure
-- dans le record ; une fois le temps du record dépassé, le retard en direct. À la fin : l'écart final. nil : rien à comparer
function ns.RunDelta()
  if not cur or cur.partial or cur.wait then return nil end
  local rec = cur.done and cur.prevBest or not cur.done and best()[cur.zid]
  if not ns.isNum(rec) then return nil end
  if cur.done then return cur.done - rec end
  local t = now() - cur.start
  if t > rec then return t - rec end
  local ref = refKills(cur.zid, rec)
  local lastT, refT
  for npc, s2 in pairs(cur.killed) do
    if ref and ns.isNum(ref[npc]) and (not lastT or s2 > lastT) then lastT, refT = s2, ref[npc] end
  end
  return lastT and (lastT - refT) or nil
end
local function deltaText(d)
  return string.format("|cff%s%s%s|r", d <= 0 and "4dff66" or "ff5a4a", d <= 0 and "-" or "+", clock(math.abs(d)))
end

-- Ligne de la course dans la fenêtre du donjon : le temps, ce que tu as gagné, et vrai s'il est terminé ; nil : rien
function ns.RunText()
  if not cur or not ns:ConfortOn("dungeonRun") then return end
  -- Chacun se cache à part (Réglages › Donjons et raids) ; les trois cachés : plus de ligne
  local showTime, showXP, showGold = ns:ConfortOn("runTime"), ns:ConfortOn("runXP"), ns:ConfortOn("runGold")
  if not (showTime or showXP or showGold) then return end
  local right = {}
  if showXP and cur.xp > 0 then right[#right + 1] = "+" .. ns.BigNum(cur.xp) .. " XP" end
  local gain = showGold and cur.gold + loot(cur).total or 0
  if gain > 0 then right[#right + 1] = ns.MoneyShort(gain) end
  local d = showTime and ns:ConfortOn("runDelta") and ns.RunDelta()
  return showTime and (cur.wait and "0:00" or clock(cur.done or now() - cur.start)) .. (d and ("  " .. deltaText(d)) or "") or "", table.concat(right, " · "), cur.done ~= nil
end
-- Nouvelle course, à la main (instance réinitialisée sans en sortir…) : celle-ci rejoint l'historique, le temps repart
function ns.RunRestart()
  if not cur then return false end
  local key, zid = cur.key, cur.zid
  finishAll(cur)
  readPurse(); start(key, zid, false); run()
  return true
end
-- Son infobulle : { libellé, valeur } ou { phrase }
function ns.RunDetails()
  if not cur or not ns:ConfortOn("dungeonRun") then return end
  local old, out = best()[cur.zid], {}
  if cur.wait then out[1] = { cur.wait == "boss" and "Le temps part au premier boss" or "Le temps part au premier ennemi vaincu" }
  else out[1] = { cur.done and "Terminé en" or "Temps passé", clock(cur.done or now() - cur.start) } end
  if cur.record then out[#out + 1] = { "C'est ton nouveau record !" } elseif old and old ~= cur.done then out[#out + 1] = { "Ton record", clock(old) } end
  local d = ns:ConfortOn("runDelta") and ns.RunDelta()
  if d then out[#out + 1] = { "Écart avec ton record", deltaText(d) } end
  if cur.xp > 0 then out[#out + 1] = { "Expérience gagnée", "+" .. ns.BigNum(cur.xp) } end
  if cur.deaths > 0 then out[#out + 1] = { "Morts", tostring(cur.deaths) } end
  -- Autre partie du donjon, déjà faite
  for _, x in ipairs(partList()) do
    local gain = (x.gold or 0) + loot(x).total
    out[#out + 1] = { ns.InstanceName and ns.InstanceName(x.zid) or "Donjon", clock(x.done or (x.away or x.last) - x.start) .. (gain > 0 and " · " .. ns.MoneyShort(gain) or "") }
  end
  -- D'où vient l'or, puis ce que tu as ramassé de plus cher
  local c = loot(cur)
  if cur.gold + c.total > 0 then
    out[#out + 1] = { " " }
    out[#out + 1] = { "Or gagné", ns.MoneyShort(cur.gold + c.total), true }
    if cur.gold > 0 then out[#out + 1] = { "Pièces ramassées", ns.MoneyShort(cur.gold) } end
    if c.ah > 0 then out[#out + 1] = { "Objets, au prix de l'hôtel des ventes", ns.MoneyShort(c.ah) } end
    if c.vendor > 0 then out[#out + 1] = { "Objets, au prix du marchand", ns.MoneyShort(c.vendor) } end
  end
  return out, c.rows
end

-- Premier boss engagé (pour le départ « au premier boss ») : la cible ou le premier cadre de boss est un boss de ce donjon
local function npcOfUnit(u)
  local ok, g = pcall(UnitGUID, u)
  return ok and ns.isStr(g) and tonumber(g:match("^%a+%-%d+%-%d+%-%d+%-%d+%-(%d+)")) or nil
end
local function bossPulled()
  local z = ns.InstanceIndex and ns:InstanceIndex()[cur.zid]
  if not (z and z.bosses) then return false end
  for _, u in ipairs({ "boss1", "target" }) do
    local id = npcOfUnit(u)
    if id and id ~= 0 and z.bosses[id] then return true end
  end
  return false
end
local START = { PARTY_KILL = "kill", CHAT_MSG_COMBAT_XP_GAIN = "kill", ENCOUNTER_START = "boss", PLAYER_REGEN_DISABLED = "boss" }

local ev = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_XP_UPDATE", "PLAYER_MONEY", "PLAYER_DEAD", "PLAYER_LEAVING_WORLD", "CHAT_MSG_LOOT",
  "PARTY_KILL", "CHAT_MSG_COMBAT_XP_GAIN", "ENCOUNTER_START", "PLAYER_REGEN_DISABLED" }) do pcall(ev.RegisterEvent, ev, e) end
ev:SetScript("OnEvent", function(_, event, msg, who)
  if not cur then return end
  -- Départ attendu : premier ennemi vaincu par le groupe (ou de l'expérience gagnée d'un monstre), premier combat de boss
  local kind = START[event]
  if kind then
    if cur.wait == kind and (event ~= "PLAYER_REGEN_DISABLED" or bossPulled()) then go(); if ns.PaintRunFoot then ns.PaintRunFoot() end end
    return
  end
  cur.last = now()
  if event == "PLAYER_XP_UPDATE" then
    local xp, max = num(UnitXP("player")), num(UnitXPMax("player"))
    if xp and xpLast then
      local d = xp - xpLast
      if d < 0 then d = xp + (xpMax or xpLast) - xpLast end -- (niveau gagné : la barre est repartie de zéro)
      cur.xp = cur.xp + math.max(0, d)
    end
    xpLast, xpMax = xp, max
  elseif event == "PLAYER_MONEY" then
    local m = num(GetMoney())
    -- (vendu à un marchand pendant la course : ces objets sont déjà comptés)
    local shop = MerchantFrame and MerchantFrame:IsShown()
    if m and purse and m > purse and not shop then cur.gold = cur.gold + m - purse end
    purse = m
  elseif event == "CHAT_MSG_LOOT" then
    if ns.LootAdd and cur.items then pcall(ns.LootAdd, cur.items, msg) end
    pcall(ns.RunLootSeen, msg, who)
    pcall(ns.RunGainSeen, msg)
  elseif event == "PLAYER_DEAD" then cur.deaths = cur.deaths + 1 end
end)
-- Connecté hors d'un donjon : la course laissée ouverte à la déconnexion est rangée
ns.ConfortAtStart(function()
  C_Timer.After(5, function()
    local r = char().run
    if not cur and type(r) == "table" and r.open and not (IsInInstance and IsInInstance()) and not (UnitIsGhost and UnitIsGhost("player")) then finishAll(r) end
  end)
end)
ns.ConfortWhen("dungeonRun", function() if ns.RefreshDungeonWindow then ns:RefreshDungeonWindow() end end)
ns._Run = function() return cur, runs(), best() end -- (tests)

-- Butin d'un boss pendant la course, pour toi comme pour le groupe : l'objet vient du butin connu d'un boss de ce donjon
-- (la base des objets), on retient qui l'a eu. 6 objets par boss au plus.
local bossOfItem = {}
local function itemBoss(zid, id)
  local m = bossOfItem[zid]
  if not m then
    m = {}
    local z = ns.InstanceIndex and ns:InstanceIndex()[zid]
    for npc, ids in pairs(z and z.bosses or {}) do if npc > 0 then for _, i in ipairs(ids) do m[i] = npc end end end
    bossOfItem[zid] = m
  end
  return m[id]
end
function ns.RunLootSeen(msg, who)
  if not (cur and ns.isStr(msg)) then return end
  local id = tonumber(msg:match("|Hitem:(%d+)"))
  local npc = id and itemBoss(cur.zid, id)
  if not npc then return end
  local mine = ns.LootMessage and ns.LootMessage(msg)
  local name = mine and UnitName("player") or (ns.isStr(who) and who ~= "" and (who:gsub("%-.*$", ""))) or nil
  if not name then
    -- Sans l'auteur à part : son nom en tête du message du jeu (« X reçoit le butin : … »)
    for _, k in ipairs({ "LOOT_ITEM", "LOOT_ITEM_MULTIPLE" }) do
      local fmt = rawget(_G, k)
      local mid = ns.isStr(fmt) and fmt:match("^%%s(.-)%%s")
      if mid and mid ~= "" then
        local n = msg:match("^(.-)" .. mid:gsub("%p", "%%%0"))
        if n and n ~= "" then name = n:gsub("%-.*$", ""); break end
      end
    end
  end
  if not name then return end
  cur.drops = cur.drops or {}
  local l = cur.drops[npc] or {}
  cur.drops[npc] = l
  if #l < 6 then l[#l + 1] = name .. "|" .. id end
end
-- Objet bleu ou violet à toi : ce qu'il t'apporte (en %) par rapport à ce que tu portes, lu tout de suite
function ns.RunGainSeen(msg)
  if not cur then return end
  local id, link, _, color, kind = ns.LootMessage(msg)
  if not (id and kind == "loot") then return end
  -- Qualité : celle du jeu, sinon la couleur du message (ancienne « |cff… » ou nouvelle « |cnIQ4: »)
  local okQ, q = pcall(C_Item.GetItemQualityByID, id)
  q = okQ and num(q) or (color and QUALITY[color:sub(5):lower()]) or tonumber(msg:match("|cnIQ(%d)"))
  if not (q and q >= 3) then return end
  local ok, _, pct = pcall(ns.UpgradeGain, ns, link)
  if ok and num(pct) and pct > 0.05 then
    cur.gains = cur.gains or {}
    cur.gains[id] = math.floor(pct * 10 + 0.5) / 10
  end
end

-- Jets de butin pendant la course (l'historique de butin du jeu, C_LootHistory, comme ConfortJets.lua) : l'objet, le
-- gagnant et son dé, et le choix de chacun. Gardés avec la course, 30 objets au plus, 10 joueurs par objet
local ROLLS, PLAYERS = 30, 10
function ns.RunRollSeen(enc, key)
  if not (cur and C_LootHistory and num(enc) and num(key)) then return end
  local ok, i = pcall(function() return C_LootHistory.GetSortedInfoForDrop(enc, key) end)
  if not (ok and type(i) == "table" and ns.isStr(i.itemHyperlink)) then return end
  local w = type(i.winner) == "table" and ns.isStr(i.winner.playerName) and i.winner or nil
  if not (w or i.allPassed == true) then return end -- (pas encore fini)
  local k = enc .. ":" .. key
  cur.rolls = cur.rolls or {}
  for _, e in ipairs(cur.rolls) do if e.k == k then return end end
  if #cur.rolls >= ROLLS then return end
  local all = {}
  for _, p in ipairs(type(i.rollInfos) == "table" and i.rollInfos or {}) do
    if #all < PLAYERS and type(p) == "table" and ns.isStr(p.playerName) then
      all[#all + 1] = { n = p.playerName, c = ns.isStr(p.playerClass) and p.playerClass or nil, s = num(p.state), r = num(p.roll) }
    end
  end
  table.insert(cur.rolls, { k = k, l = i.itemHyperlink, w = w and w.playerName or nil, c = w and ns.isStr(w.playerClass) and w.playerClass or nil,
    s = w and num(w.state) or nil, r = w and num(w.roll) or nil, me = w and w.isSelf == true or nil, all = all })
end
ns.ConfortEvent({ "dungeonRun" }, { "LOOT_HISTORY_UPDATE_DROP", "LOOT_HISTORY_UPDATE_ENCOUNTER" }, function(event, enc, key)
  if not cur then return end
  if event == "LOOT_HISTORY_UPDATE_DROP" then ns.RunRollSeen(enc, key) return end
  local ok, list = pcall(function() return C_LootHistory.GetSortedDropsForEncounter(enc) end)
  for _, i in ipairs(ok and type(list) == "table" and list or {}) do if type(i) == "table" and num(i.lootListKey) then ns.RunRollSeen(enc, i.lootListKey) end end
end)

-- Ce qui est tombé d'un boss pendant la course en cours : { { who, id } }
function ns.RunDrops(npc)
  local out = {}
  local function add(r) for _, s in ipairs(r and r.drops and r.drops[npc] or {}) do local w, i = s:match("^(.-)|(%d+)$"); if w then out[#out + 1] = { who = w, id = tonumber(i) } end end end
  add(cur)
  for _, x in ipairs(partList()) do add(x) end
  return out
end
-- Tes passages dans une instance : nombre de courses finies, temps moyen, record
function ns.RunStats(zid)
  local n, sum = 0, 0
  for _, x in ipairs(runs()) do if x.zid == zid and x.full then n = n + 1; sum = sum + (x.d or 0) end end
  return n, n > 0 and sum / n or nil, best()[zid]
end
ns.RunClock = clock
-- Records partagés avec la guilde (classement de vitesse) : « zone.secondes.façon,… », façon = e (dès l'entrée),
-- k (au premier ennemi) ou b (au premier boss) ; seuls les donjons finis comptent (le record ne vient que d'eux)
local MODE_LETTER = { entry = "e", kill = "k", boss = "b" }
function ns.RunBestsString()
  local t = {}
  for mode, letter in pairs(MODE_LETTER) do
    for zid, s in pairs(best(mode)) do
      if type(zid) == "number" and type(s) == "number" and s >= 60 and s < 36000 then t[#t + 1] = zid .. "." .. math.floor(s) .. "." .. letter end
    end
  end
  table.sort(t)
  while #t > 60 do table.remove(t) end
  return table.concat(t, ",")
end
-- Lecture d'une liste reçue : { { zid, secondes, façon } }, bornée ; nil si elle ne se lit pas
local LETTER_MODE = { e = "entry", k = "kill", b = "boss" }
function ns.ParseRunBests(s)
  if type(s) ~= "string" or s == "" or #s > 1200 then return nil end
  local out = {}
  for z, sec, m in s:gmatch("(%d+)%.(%d+)%.([ekb])") do
    z, sec = tonumber(z), tonumber(sec)
    if z and sec and z < 1e6 and sec >= 60 and sec < 36000 and #out < 60 then out[#out + 1] = { zid = z, s = sec, mode = LETTER_MODE[m] } end
  end
  return #out > 0 and out or nil
end
-- Façon de compter choisie (Réglages › « Le temps part ») : le classement compare les temps comptés pareil
ns.RunStartMode = startMode
-- Classement de vitesse de la guilde : pour chaque donjon, le meilleur temps de chaque personnage (membres qui ont
-- l'addon et tes personnages), comptés de la même façon. → { { zid, name, list = { { name, s, class, me } } } }
-- all : tous les joueurs connus (ClassementJoueurs.lua), pas seulement la guilde
function ns:DungeonRanking(mode, all)
  mode = mode or startMode()
  local members = all and ns.WorldPlayers and ns.WorldPlayers() or self.GuildMembersAndMe and self:GuildMembersAndMe() or {}
  local mine = self.MyChars and self:MyChars() or {}
  local by = {}
  for name, rec in pairs(members) do
    rec = mine[name] or rec -- (tes personnages : ta fiche à jour, pas la copie gardée dans la liste de la guilde)
    if type(rec) == "table" then
      for _, e in ipairs(ns.ParseRunBests(rec.runs) or {}) do
        if e.mode == mode then
          local d = by[e.zid] or { zid = e.zid, list = {} }
          by[e.zid] = d
          d.list[#d.list + 1] = { name = name, s = e.s, class = rec.class, me = mine[name] ~= nil }
        end
      end
    end
  end
  local out = {}
  for zid, d in pairs(by) do
    table.sort(d.list, function(a, b) if a.s ~= b.s then return a.s < b.s end return a.name < b.name end)
    d.name = ns.InstanceName and ns.InstanceName(zid) or ("n° " .. zid)
    out[#out + 1] = d
  end
  table.sort(out, function(a, b) return a.name < b.name end)
  return out
end

---------------------------------------------------------------------------
-- Historique
---------------------------------------------------------------------------
local win, draw
-- Une course de l'historique répond à la recherche : le donjon, un de ses boss vaincus ou un objet obtenu
local function matches(x, q)
  if q == "" then return true end
  if ns.Fold(ns.InstanceName and ns.InstanceName(x.zid) or ""):find(q, 1, true) then return true end
  for npc in pairs(x.kills or {}) do if ns.Fold(ns.NpcName(npc) or ""):find(q, 1, true) then return true end end
  for _, id in ipairs(x.items or {}) do
    local n = C_Item and C_Item.GetItemNameByID and C_Item.GetItemNameByID(id)
    if ns.isStr(n) and ns.Fold(n):find(q, 1, true) then return true end
  end
  return false
end
-- Une course en entier : ses boss (clic : la page du boss), tes objets et ce qu'ils t'apportent, les jets de butin
local SKULL = "Interface\\TargetingFrame\\UI-RaidTargetingIcon_8"
local CHOICE = { [0] = "Besoin", [1] = "Besoin", [2] = "Transmo", [3] = "Cupidité", [5] = "Passe" }
local function itemIcon(id)
  local ok, t = pcall(function() return C_Item.GetItemIconByID(id) end)
  return ok and t or nil
end
local function classColor(c)
  local k = c and RAID_CLASS_COLORS and RAID_CLASS_COLORS[c]
  return k and string.format("|cff%02x%02x%02x", k.r * 255, k.g * 255, k.b * 255) or "|cffffffff"
end
local function gainText(p) return "|cff4dff60+" .. (ns.LANG == "en" and string.format("%.1f", p) or (string.format("%.1f", p):gsub("%.", ","))) .. " %|r" end
local function drawRun(x)
  local list = { { kind = "back" } }
  local order = {}
  for npc, t in pairs(x.kills or {}) do order[#order + 1] = { kind = "boss", npc = npc, s = t } end
  table.sort(order, function(a, b) return a.s < b.s end)
  for _, o in ipairs(order) do list[#list + 1] = o end
  for _, id in ipairs(x.items or {}) do list[#list + 1] = { kind = "item", id = id, pct = x.gains and x.gains[id] } end
  for _, e in ipairs(x.rolls or {}) do list[#list + 1] = { kind = "roll", e = e } end
  win:List(list, function(r, o)
    if o.kind == "back" then
      r:Fill(o, { icon = "Interface\\Icons\\INV_Misc_Book_09", name = "← Tous tes donjons", click = function() win.run = false; win.off = 0; draw() end })
    elseif o.kind == "boss" then
      r:Fill(o, { icon = SKULL, name = ns.NpcName(o.npc) or "Boss", info = clock(o.s), tip = "Clic : la page de ce boss",
        click = function() if ns._OpenInstance then win:Hide(); ns._OpenInstance(x.zid, "boss", o.npc) end end })
    elseif o.kind == "item" then
      local token = ns.IsTierToken and ns.IsTierToken(o.id)
      r:Fill(o, { icon = itemIcon(o.id), name = ns:ItemLinkOrName(o.id), info = o.pct and gainText(o.pct) or "", link = "item:" .. o.id,
        tip = token and "Clic : son ensemble" or o.pct and "Ce qu'il t'apportait quand tu l'as ramassé" or nil,
        click = token and function() win:Hide(); ns.OpenTokenSets(o.id) end or nil })
    else
      local e = o.e
      local id = tonumber(tostring(e.l):match("item:(%d+)"))
      local info = e.w and (classColor(e.c) .. e.w .. "|r" .. (e.r and " · " .. e.r or "")) or "Personne n'en voulait"
      local tip = {}
      for _, p in ipairs(choices(e)) do
        tip[#tip + 1] = classColor(p.c) .. p.n .. "|r : " .. (CHOICE[p.s or -1] or "Pas choisi") .. (p.r and " · " .. p.r or "")
      end
      local token = id and ns.IsTierToken and ns.IsTierToken(id)
      if token then tip[#tip + 1] = "Clic : son ensemble" end
      r:Fill(o, { icon = id and itemIcon(id), name = e.l, info = info, link = e.l, tip = #tip > 0 and table.concat(tip, "|n") or nil,
        click = token and function() win:Hide(); ns.OpenTokenSets(id) end or nil })
    end
  end)
  win.hint:SetText((ns.InstanceName and ns.InstanceName(x.zid) or ns.FrEn("Donjon", "Dungeon")) .. " · " .. ns.Date("%d/%m à %H:%M", x.at))
end
-- Totaux de tous tes passages notés (20/12/2026, « Oui » à la page de totaux, relecture avant suppression de l'ancien
-- journal des donjons) : passages, temps, or, expérience, morts, jets Besoin gagnés et perdus, puis chaque donjon avec
-- son nombre de passages, son meilleur temps et son temps moyen
function ns.RunTotals()
  local me = UnitName and UnitName("player")
  local t = { n = 0, full = 0, d = 0, gold = 0, xp = 0, deaths = 0, boss = 0, won = 0, lost = 0, items = 0, since = nil, zones = {} }
  local byZ = {}
  for _, x in ipairs(runs()) do
    t.n = t.n + 1
    if x.full then t.full = t.full + 1 end
    t.d, t.gold, t.xp = t.d + (x.d or 0), t.gold + (x.gold or 0), t.xp + (x.xp or 0)
    t.deaths, t.boss = t.deaths + (x.deaths or 0), t.boss + (x.boss or 0)
    t.items = t.items + #(x.items or {})
    if x.at and (not t.since or x.at < t.since) then t.since = x.at end
    -- Jets Besoin : les tiens (ton choix « Besoin » dans la liste des joueurs), gagnés si c'est toi qui l'as eu
    for _, e in ipairs(x.rolls or {}) do
      local mine
      for _, p in ipairs(choices(e)) do if p.n == me and (p.s == 0 or p.s == 1) then mine = true end end
      if mine then if e.w == me then t.won = t.won + 1 else t.lost = t.lost + 1 end end
    end
    local z = byZ[x.zid]
    if not z then z = { zid = x.zid, n = 0, full = 0, sum = 0, gold = 0 }; byZ[x.zid] = z; t.zones[#t.zones + 1] = z end
    z.n, z.gold = z.n + 1, z.gold + (x.gold or 0)
    if x.full and (x.d or 0) > 0 then
      z.full, z.sum = z.full + 1, z.sum + x.d
      if not z.best or x.d < z.best then z.best = x.d end
    end
  end
  for _, z in ipairs(t.zones) do
    z.avg = z.full > 0 and z.sum / z.full or nil
    local rec = best()[z.zid]
    if rec and (not z.best or rec < z.best) then z.best = rec end -- (record plus ancien que l'historique gardé)
  end
  table.sort(t.zones, function(a, b) if a.n ~= b.n then return a.n > b.n end return a.zid < b.zid end)
  return t
end
local function drawTotals()
  local t = ns.RunTotals()
  local list = { { kind = "back" }, { kind = "sum" } }
  if t.won + t.lost > 0 then list[#list + 1] = { kind = "rolls" } end
  for _, z in ipairs(t.zones) do list[#list + 1] = { kind = "zone", z = z } end
  win:List(list, function(r, o)
    if o.kind == "back" then
      r:Fill(o, { icon = "Interface\\Icons\\INV_Misc_Book_09", name = "← Tous tes donjons", click = function() win.totals = false; win.off = 0; draw() end })
    elseif o.kind == "sum" then
      local tip = string.format(ns.Tr("%d terminés jusqu'au bout"), t.full) .. "|n" .. ns.Tr("Boss vaincus") .. " : " .. t.boss
        .. "|n" .. ns.Tr("Expérience gagnée") .. " : " .. ns.BigNum(t.xp) .. "|n" .. ns.Tr("Morts") .. " : " .. t.deaths
        .. "|n" .. ns.Tr("Objets bleus ou mieux obtenus") .. " : " .. t.items
        .. (t.since and ("|n" .. ns.Tr("Depuis le") .. " " .. ns.Date("%d/%m", t.since)) or "")
      r:Fill(o, { icon = "Interface\\Icons\\INV_Misc_PocketWatch_02", name = string.format(ns.Tr(t.n > 1 and "%d passages" or "%d passage"), t.n),
        info = clock(t.d) .. " · " .. ns.MoneyShort(t.gold), tip = tip })
    elseif o.kind == "rolls" then
      r:Fill(o, { icon = "Interface\\Buttons\\UI-GroupLoot-Dice-Up", name = ns.Tr("Tes jets Besoin"),
        info = string.format(ns.Tr(t.won > 1 and "%d gagnés" or "%d gagné"), t.won) .. " · " .. string.format(ns.Tr(t.lost > 1 and "%d perdus" or "%d perdu"), t.lost),
        tip = string.format(ns.Tr("%.0f %% gagnés"), t.won / (t.won + t.lost) * 100) })
    else
      local z = o.z
      local info = { string.format(ns.Tr(z.n > 1 and "%d passages" or "%d passage"), z.n) }
      if z.best then info[#info + 1] = ns.Tr("record") .. " " .. clock(z.best) end
      local tip = z.avg and (ns.Tr("Temps moyen d'un donjon terminé") .. " : " .. clock(z.avg)) or ns.Tr("Jamais terminé jusqu'au bout")
      if z.gold > 0 then tip = tip .. "|n" .. ns.Tr("Or gagné") .. " : " .. ns.MoneyShort(z.gold) end
      r:Fill(o, { icon = "Interface\\Icons\\INV_Misc_Key_10", name = ns.InstanceName and ns.InstanceName(z.zid) or ("n° " .. z.zid),
        info = table.concat(info, " · "), tip = tip })
    end
  end)
  win.hint:SetText(ns.Tr("Tous tes passages notés, puis chaque donjon : le plus joué d'abord."))
end
function draw()
  if win.search then win.search:SetShown(not win.run and not win.totals) end
  if win.totalsBtn then win.totalsBtn:SetShown(not win.run and not win.totals) end
  if win.totals then drawTotals() return end
  if win.run then drawRun(win.run) return end
  win.hint:SetText("Passe la souris sur une ligne pour les détails, clique pour la course en entier.")
  local q = ns.Fold(win.q or "")
  local list = {}
  for _, x in ipairs(runs()) do if matches(x, q) then list[#list + 1] = x end end
  win:List(list, function(r, x)
    local name = ns.InstanceName and ns.InstanceName(x.zid) or "Donjon"
    local info = { clock(x.d) }
    if x.gold > 0 then info[#info + 1] = ns.MoneyShort(x.gold) end
    local tip = ns.Date("%d/%m à %H:%M", x.at) .. "|n" .. (x.full and "Donjon terminé" or "Quitté avant la fin") .. (x.record and " · nouveau record" or "")
    tip = tip .. "|n" .. ((x.group or 1) > 1 and ("En groupe (" .. x.group .. " joueurs)") or "Seul")
    tip = tip .. "|nBoss vaincus : " .. x.boss
    -- Heure de chaque boss depuis l'entrée, dans l'ordre
    local order = {}
    for npc, s in pairs(x.kills or {}) do order[#order + 1] = { npc = npc, s = s } end
    table.sort(order, function(a, b) return a.s < b.s end)
    for _, k in ipairs(order) do tip = tip .. "|n    " .. (ns.NpcName(k.npc) or "Boss") .. " : " .. clock(k.s) end
    if x.xp > 0 then tip = tip .. "|nExpérience gagnée : " .. ns.BigNum(x.xp) end
    if x.loot then tip = tip .. "|nObjets ramassés : " .. ns.MoneyShort(x.loot) end
    if x.items then
      local t = {}
      for _, id in ipairs(x.items) do t[#t + 1] = ns:ItemLinkOrName(id) .. (x.gains and x.gains[id] and " " .. gainText(x.gains[id]) or "") end
      tip = tip .. "|nObtenus : " .. table.concat(t, ", ")
    end
    -- Ce que les boss ont donné au groupe, et à qui
    local given = {}
    for npc, l in pairs(x.drops or {}) do
      for _, s in ipairs(l) do
        local w, i = s:match("^(.-)|(%d+)$")
        if w then given[#given + 1] = (ns.NpcName(npc) or "Boss") .. " : " .. ns:ItemLinkOrName(tonumber(i)) .. " → " .. w end
      end
    end
    if #given > 0 then table.sort(given); tip = tip .. "|nButin des boss :|n    " .. table.concat(given, "|n    ") end
    if x.deaths > 0 then tip = tip .. "|nMorts : " .. x.deaths end
    local n, avg, rec = ns.RunStats(x.zid)
    if n > 1 then tip = tip .. "|nCe donjon : " .. n .. " passages · moyenne " .. clock(avg) .. (rec and " · record " .. clock(rec) or "") end
    if x.rolls then tip = tip .. "|nJets de butin : " .. #x.rolls end
    r:Fill(x, { icon = x.full and "Interface\\Icons\\INV_Misc_Key_10" or "Interface\\Icons\\INV_Misc_Key_03", name = name, info = table.concat(info, " · "), tip = tip,
      click = function() win.run, win.off = x, 0; draw() end,
      drop = function() for i, y in ipairs(runs()) do if y == x then table.remove(runs(), i) break end end draw() end, dropTip = "Retirer de l'historique" })
  end, q ~= "" and "Aucune course ne correspond." or "Aucun donjon pour l'instant. Le prochain s'inscrira ici.")
end
function ns:ShowDungeonRuns()
  if win and win:IsShown() then win:Hide() return end
  if not win then
    win = ns.ToolWindow("FORGEVERDungeonRuns", "Tes derniers donjons", 460, 92, 9, function() draw() end)
    win.q = ""
    -- Recherche : un donjon, un boss vaincu, un objet obtenu
    if ns._SearchField then
      win.search = ns._SearchField(win, 432, "Chercher un donjon, un boss, un objet", function() return win:IsShown() end, function(q) win.q = q; win.off = 0; draw() end)
      win.search:SetPoint("TOPLEFT", 14, -54)
      win.search.Look()
    end
    -- Totaux de tous tes passages, à côté de la croix
    local E = ns.HubEnv
    if E and E.makeButton then
      win.totalsBtn = E.makeButton(win, ns.Tr("Totaux"), 70, 24, function() win.totals, win.off = true, 0; draw() end, "secondary")
      win.totalsBtn:SetPoint("TOPRIGHT", -40, -8)
    end
  end
  win.off, win.run, win.totals = 0, false, false
  win:Show(); draw()
end
