local ADDON, ns = ...

-- Détail de chaque personnage (page Persos › Mes personnages) : lieu, expérience et repos, équipement porté, réputations.
-- Gardé à la connexion, en changeant de zone, en entrant ou sortant d'une auberge, en gagnant un niveau, au plus une
-- fois par minute en gagnant de l'expérience, et à la déconnexion. Plus : cacher un personnage de la liste (jusqu'à sa
-- prochaine connexion ou pour toujours) et oublier un personnage supprimé (ses objets ne comptent plus nulle part).

ns.ConfortDefine("general", "Tes personnages", {
  { key = "charDetail", label = "Détail de tes personnages", desc = "Lieu, repos, or, réputations et équipement de chacun, sur la page Persos.", def = false },
  { key = "charWealth", parent = "charDetail", label = "Temps de jeu et valeur des sacs", desc = "Sur la fiche de chacun : le temps passé en jeu, ce que valent ses sacs et sa banque, et ses objets les plus chers.", def = true },
})

local function more(key)
  if not (ns.db and (key or ns.charKey)) then return nil end
  ns.db.charMore = ns.db.charMore or {}
  key = key or ns.charKey
  local m = ns.db.charMore[key]
  if not m then m = {}; ns.db.charMore[key] = m end
  return m
end
ns._CharMore = more
function ns.CharDetail(key)
  local t = ns.db and ns.db.charMore
  return t and t[key] or nil
end

function ns:SaveCharDetail()
  local m = more()
  if not m then return end
  m.level = UnitLevel("player")
  m.xp, m.xpMax = UnitXP and UnitXP("player") or 0, UnitXPMax and UnitXPMax("player") or 0
  m.rested = GetXPExhaustion and GetXPExhaustion() or 0
  m.resting = IsResting and IsResting() and true or false
  local z = GetRealZoneText and GetRealZoneText()
  if ns.isStr(z) and z ~= "" then m.zone = z end
  local s = GetSubZoneText and GetSubZoneText()
  m.sub = ns.isStr(s) and s ~= "" and s ~= z and s or nil
  local g = {}
  for slot = 1, 19 do
    local l = GetInventoryItemLink and GetInventoryItemLink("player", slot)
    if ns.isStr(l) then g[slot] = l end
  end
  m.gear = g
  local r = {}
  for _, f in ipairs(ns.REP_CATALOG or {}) do
    local st = self.FactionStanding and self:FactionStanding(f.id)
    if st and st ~= 4 then r[f.id] = st end
  end
  m.reps = r
  m.t = time()
end

---------------------------------------------------------------------------
-- Temps de jeu (30/12/2026) : demandé au jeu une fois par connexion, sans rien écrire dans la discussion (la réponse du
-- jeu y est d'habitude affichée : les fenêtres de discussion ne l'écoutent pas le temps de notre demande). Une demande
-- du joueur lui-même (/played) s'affiche comme toujours, et sa réponse est notée aussi.
---------------------------------------------------------------------------
local asking, muted = false, {}
local function unmute()
  for f in pairs(muted) do pcall(f.RegisterEvent, f, "TIME_PLAYED_MSG") end
  muted = {}
end
-- (la fiche du personnage, ou l'accueil et la page Statistiques : Statistiques.lua)
local function wantPlayed()
  return ns.db and ns.charKey and ((ns:ConfortOn("charDetail") and ns:ConfortOn("charWealth")) or ns:ConfortOn("homeLife")) and true or false
end
function ns.AskPlayed()
  if asking or type(RequestTimePlayed) ~= "function" then return false end
  if not wantPlayed() then return false end
  asking = true
  for i = 1, tonumber(NUM_CHAT_WINDOWS) or 10 do
    local f = _G["ChatFrame" .. i]
    if type(f) == "table" and type(f.IsEventRegistered) == "function" then
      local ok, on = pcall(f.IsEventRegistered, f, "TIME_PLAYED_MSG")
      if ok and on and pcall(f.UnregisterEvent, f, "TIME_PLAYED_MSG") then muted[f] = true end
    end
  end
  if not pcall(RequestTimePlayed) then asking = false; unmute() return false end
  -- (pas de réponse : la discussion écoute de nouveau, quoi qu'il arrive)
  if C_Timer and C_Timer.After then C_Timer.After(10, function() if asking then asking = false; unmute() end end) end
  return true
end
-- Pages ouvertes (accueil, Statistiques) : une seule demande par session, et au plus une par minute si le jeu se tait
local known, askedAt = false, nil
function ns._PlayedWant()
  local now = GetTime and GetTime() or 0
  if known or (askedAt and now - askedAt < 60) then return false end
  if not ns.AskPlayed() then return false end
  askedAt = now
  return true
end
function ns._PlayedAnswer(total, level)
  local mine = asking
  if asking then
    asking = false
    -- (après la distribution de l'événement : les fenêtres de discussion ne reçoivent pas celui-ci)
    if C_Timer and C_Timer.After then C_Timer.After(0, unmute) else unmute() end
  end
  if not wantPlayed() then return mine end
  if not (ns.isNum(total) and total >= 0) then return mine end
  known = true
  local m = more()
  m.played, m.playedLvl, m.playedAt = math.floor(total), ns.isNum(level) and math.floor(level) or nil, time()
  if ns.RefreshHubSoon then ns:RefreshHubSoon("home") end
  return mine
end
-- Temps de jeu d'une fiche : total et à ce niveau, en secondes. Toi, en ligne : le temps passé depuis la réponse compte
-- (avant la réponse de cette session, playedAt est celui d'avant : le temps hors ligne ne se compte pas).
function ns.PlayedNow(m, me, now)
  if not (type(m) == "table" and ns.isNum(m.played)) then return nil end
  local add = me and known and ns.isNum(m.playedAt) and math.max(0, (now or time()) - m.playedAt) or 0
  return m.played + add, ns.isNum(m.playedLvl) and (m.playedLvl + add) or nil
end

---------------------------------------------------------------------------
-- Ce que valent ses sacs et sa banque : chaque objet au prix habituel de l'hôtel des ventes quand il est connu, sinon au
-- prix du marchand. Un exemplaire lié ne se vend pas à l'hôtel des ventes : prix du marchand (31/12/2026). { total, n, top = { { id, count, each, value, ah } } (cinq au plus), ah = part comptée à l'HV }
---------------------------------------------------------------------------
local worthCache = {}
function ns.CharWealth(key)
  local inv = ns.db and type(ns.db.inv) == "table" and ns.db.inv[key or ns.charKey or ""]
  if type(inv) ~= "table" then return nil end
  local c = worthCache[key or ns.charKey]
  local now = GetTime and GetTime() or 0
  if c and c.gen == ns.gen and c.t0 == inv.t and now - c.at < 20 then return c.v end
  -- (relevé d'avant, sans les liens : armes et armures comptées comme liées, jamais trop haut)
  local function gear(id)
    local ok, _, _, _, _, _, class = pcall(C_Item and C_Item.GetItemInfoInstant or function() end, id)
    return ok and (class == 2 or class == 4)
  end
  local counts, tied = {}, {}
  for _, p in ipairs({ { inv.bags, inv.boundBags }, { inv.bank, inv.boundBank } }) do
    for id, n in pairs(type(p[1]) == "table" and p[1] or {}) do
      if ns.isNum(id) and ns.isNum(n) and n > 0 then
        local b
        if type(p[2]) == "table" then b = ns.isNum(p[2][id]) and math.min(n, p[2][id]) or 0 else b = gear(id) and n or 0 end
        if n > b then counts[id] = (counts[id] or 0) + n - b end
        if b > 0 then tied[id] = (tied[id] or 0) + b end
      end
    end
  end
  local v = { total = 0, n = 0, ah = 0, top = {} }
  local all = {}
  local seen = {}
  local function add(id, n, lied)
    local okA, ahp = not lied, nil
    if okA then okA, ahp = pcall(ns.AHValue, ns, id) end
    local each, ah = okA and ns.isNum(ahp) and ahp > 0 and ahp or nil, true
    if not each then
      local okV, sell = pcall(ns.VendorSellPrice, ns, id)
      each, ah = okV and ns.isNum(sell) and sell > 0 and sell or nil, false
    end
    if each then
      local value = math.floor(each * n + 0.5)
      v.total, v.n = v.total + value, v.n + (seen[id] and 0 or 1)
      seen[id] = true
      if ah then v.ah = v.ah + value end
      all[#all + 1] = { id = id, count = n, each = each, value = value, ah = ah }
    end
  end
  for id, n in pairs(counts) do add(id, n, false) end
  for id, n in pairs(tied) do add(id, n, true) end
  table.sort(all, function(a, b) if a.value ~= b.value then return a.value > b.value end if a.id ~= b.id then return a.id < b.id end return a.ah and not b.ah end)
  for i = 1, math.min(5, #all) do v.top[i] = all[i] end
  worthCache[key or ns.charKey] = { v = v, gen = ns.gen, t0 = inv.t, at = now }
  return v
end

-- Repos estimé d'un personnage hors ligne : 5 % d'un niveau toutes les 8 heures à l'auberge (le quart ailleurs),
-- 150 % d'un niveau au plus. nil au niveau maximum ou sans relevé.
function ns.RestedNow(m, now)
  if not (m and ns.isNum(m.xpMax) and m.xpMax > 0) then return nil end
  local max = (GetMaxPlayerLevel and GetMaxPlayerLevel()) or 60
  if (m.level or 0) >= max then return nil end
  local r = m.rested or 0
  local hours = math.max(0, ((now or time()) - (m.t or now or time())) / 3600)
  r = r + hours / 8 * 0.05 * m.xpMax * (m.resting and 1 or 0.25)
  return math.min(r, m.xpMax * 1.5)
end

---------------------------------------------------------------------------
-- Vue d'un personnage, et ce qu'il lui reste à faire (page « Mes personnages », 23/12/2026) : tout vient de ce que
-- l'addon garde déjà de lui (fiche, sacs, courrier, ventes, recharges, raids). Rien n'est deviné : pas lu, pas montré.
---------------------------------------------------------------------------
-- Fiche d'un personnage : { key, name, me, level, class, race, sex, rec, more, inv, money, cds, raids, sales, mail, seen }
function ns:CharView(key, cds)
  local c = self.db and self.db.chars and self.db.chars[key]
  if not c then return nil end
  local short = tostring(key):match("^(.-)%-[^%-]*$") or tostring(key)
  local rec = self.MyChars and self:MyChars()[short]
  rec = type(rec) == "table" and rec or nil
  local me = key == self.charKey
  local v = { key = key, c = c, rec = rec, me = me, name = ns.ShortName(key), class = c.class, more = ns.CharDetail(key), level = me and UnitLevel("player") or c.level or 0 }
  v.race, v.sex = rec and rec.race, rec and rec.sex
  v.inv = self.db.inv and self.db.inv[key]
  v.money = me and GetMoney and ns.isNum(GetMoney()) and GetMoney() or v.inv and ns.isNum(v.inv.money) and v.inv.money or nil
  v.seen = math.max(c.t or 0, v.more and v.more.t or 0, v.inv and v.inv.t or 0)
  -- Recharges de ses métiers : prêtes d'abord, puis la plus proche
  v.cds = {}
  for _, r in ipairs(cds or {}) do
    if r.mine and r.who == v.name then
      local lb = tostring(r.label or r.key):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|H.-|h", ""):gsub("|h", "")
      local txt, ready = self:CooldownText(r.e)
      v.cds[#v.cds + 1] = { name = lb:match("%[(.-)%]") or lb, key = r.key, e = r.e or 0, ready = ready and true or false, text = txt }
    end
  end
  table.sort(v.cds, function(a, b) if a.ready ~= b.ready then return a.ready end if a.e ~= b.e then return a.e < b.e end return a.name < b.name end)
  -- Raids de la semaine : fait, commencé, accès à finir, libre, ou pas encore lu
  v.raids, v.raidDone, v.raidTodo = {}, 0, 0
  if v.level >= 60 then
    for _, r in ipairs(self:OpenRaids()) do
      local s, unknown = self:SaveOf(key, r)
      local lock = not s and self:RaidLockOf(key, rec, r.map) or nil
      local st = s and ((s.k == 0 or s.d >= s.k) and "done" or "started") or lock and "lock" or unknown and "unknown" or "free"
      if st == "done" then v.raidDone = v.raidDone + 1 elseif st == "free" or st == "started" then v.raidTodo = v.raidTodo + 1 end
      -- (toi, avant la réponse du jeu : la page dit « lecture en cours », pas « connecte-le une fois »)
      if st == "unknown" and me then lock = { a = { name = ns.FrEn("lecture en cours…", "reading…") }, done = 0, total = 0 } end
      v.raids[#v.raids + 1] = { r = r, st = st, save = s, lock = lock }
    end
  end
  v.sales = self.SalesPending and self:SalesPending(key) or nil
  v.mail = 0
  for _, n in pairs(v.inv and type(v.inv.mail) == "table" and v.inv.mail or {}) do v.mail = v.mail + (ns.isNum(n) and n or 1) end
  return v
end

local GOOD, GOLD, BLUE = { 0.35, 1, 0.45 }, { 1, 0.82, 0.3 }, { 0.55, 0.72, 1 }
-- Ce qu'il lui reste à faire, le plus pressé d'abord : { icon, title, sub, right, color, page }
function ns:CharTasks(v)
  local out = {}
  local function add(t) out[#out + 1] = t end
  local I = "Interface\\Icons\\"
  local s = v.sales
  if s and (s.here > 0 or s.late) then
    add({ kind = "gold", icon = I .. "INV_Letter_15", title = ns.FrEn("Or à prendre au courrier", "Gold waiting in the mail"), sub = ns.FrEn("tes ventes à l'hôtel des ventes", "from your auction sales"),
      right = s.here > 0 and ns.MoneyShort(s.here) or "", color = GOLD })
  end
  local names = {}
  for _, c in ipairs(v.cds) do if c.ready then names[#names + 1] = c.name end end
  if #names > 0 then
    add({ kind = "cd", icon = I .. "Trade_Alchemy", title = ns.N(#names, ns.FrEn("recharge prête", "cooldown ready"), ns.FrEn("recharges prêtes", "cooldowns ready")), sub = table.concat(names, ", "),
      right = ns.FrEn("Prêt", "Ready"), color = GOOD, page = "profs" })
  end
  names = {}
  local lock
  for _, r in ipairs(v.raids) do
    if r.st == "free" or r.st == "started" then names[#names + 1] = ns.RaidName(r.r) or "?" elseif r.st == "lock" then lock = lock or r end
  end
  if #names > 0 then
    add({ kind = "raid", icon = I .. "INV_Misc_Head_Dragon_01", title = ns.N(#names, "raid à faire", "raids à faire"), sub = table.concat(names, ", "),
      right = v.raidDone .. " / " .. #v.raids, color = GOLD, page = "saves" })
  end
  if lock then
    add({ kind = "lock", icon = I .. "INV_Misc_Key_10", title = ns.FrEn("Accès à finir", "Access to finish"), sub = ns.Tr(lock.lock.a.name), right = lock.lock.total > 0 and (lock.lock.done .. " / " .. lock.lock.total) or "",
      color = GOLD, page = "attune", att = lock.lock.a.key })
  end
  if v.mail > 0 then
    add({ kind = "mail", icon = I .. "INV_Letter_15", title = ns.N(v.mail, ns.FrEn("objet au courrier", "item in the mail"), ns.FrEn("objets au courrier", "items in the mail")), sub = ns.FrEn("à la dernière boîte aux lettres ouverte", "when the mailbox was last opened"), color = BLUE })
  end
  local m = v.more
  if v.level < 60 then
    local rest = m and (v.me and (m.rested or 0) or ns.RestedNow(m)) or 0
    local pct = m and ns.isNum(m.xpMax) and m.xpMax > 0 and rest and rest > 0 and math.floor(rest / m.xpMax * 100 + 0.5) or 0
    add({ kind = "level", icon = I .. "INV_Misc_PocketWatch_01", title = string.format(ns.FrEn("Monter au niveau %d", "Reach level %d"), v.level + 1),
      sub = pct > 0 and string.format(ns.FrEn("repos : %d %% d'un niveau", "rested: %d%% of a level"), pct) or ns.FrEn("sans repos", "no rested bonus"), right = m and ns.isNum(m.xpMax) and m.xpMax > 0 and math.floor((m.xp or 0) / m.xpMax * 100) .. " %" or "", color = BLUE })
  end
  add({ kind = "gear", icon = I .. "INV_Chest_Plate06", title = v.me and ns.FrEn("Améliorer ton équipement", "Improve your gear") or ns.FrEn("Améliorer son équipement", "Improve their gear"), sub = ns.FrEn("les pièces qui comptent le plus pour la spé", "the pieces that matter most for the spec"),
    right = v.level >= 60 and ns.isNum(v.c.pct) and string.format("%.0f %%", v.pct or v.c.pct) or "", color = GOLD, page = "upgrades" })
  return out
end
-- « à l'instant », « il y a 3 h », « il y a 5 jours »
function ns.AgoText(t)
  if not ns.isNum(t) or t <= 0 then return ns.FrEn("jamais lu", "never read") end
  local s = math.max(0, time() - t)
  if s < 120 then return ns.FrEn("à l'instant", "just now") end
  if s >= 2 * 86400 then local d = math.floor(s / 86400); return string.format(ns.FrEn("il y a %d jours", "%d days ago"), d) end
  if s >= 86400 then return ns.FrEn("hier", "yesterday") end
  if s >= 3600 then return string.format(ns.FrEn("il y a %d h", "%d h ago"), math.floor(s / 3600)) end
  return string.format(ns.FrEn("il y a %d min", "%d min ago"), math.floor(s / 60))
end

---------------------------------------------------------------------------
-- Cacher, oublier
---------------------------------------------------------------------------
function ns.CharHidden(key)
  local h = ns.db and ns.db.charsHidden
  return h and h[key] or nil
end
-- mode : « login » (revient à sa prochaine connexion) ou « perm » (pour toujours) ; nil : réafficher
function ns.HideChar(key, mode)
  if not (ns.db and key) or key == ns.charKey then return end
  ns.db.charsHidden = ns.db.charsHidden or {}
  ns.db.charsHidden[key] = mode
  if not next(ns.db.charsHidden) then ns.db.charsHidden = nil end
end
-- Un personnage supprimé : tout ce que l'addon gardait de lui (il revient s'il se connecte de nouveau)
function ns:ForgetChar(key)
  if not (self.db and key) or key == self.charKey then return end
  for _, t in ipairs({ "chars", "charMore", "inv", "history", "cds", "wish", "gearSets", "bank", "charsHidden", "saves", "lastIn", "confortChar",
    "bgStats", "itemsOff", "sourcesOff", "wornLook", "profileOf", "enchantWish", "prepHide", "goldSkip", "homeStars", "goals", "goalsSeeded", "repWatch" }) do
    if type(self.db[t]) == "table" then self.db[t][key] = nil end
  end
  -- Ses recettes : il n'est plus nommé parmi ceux qui savent les faire
  for _, c in pairs(type(self.db.crafts) == "table" and self.db.crafts or {}) do
    if type(c) == "table" and type(c.by) == "table" then c.by[key] = nil end
  end
  -- Sa fiche de personnage (rangée sous « Prénom Nom », sans le royaume) : plus proposé nulle part, « Pour » compris
  local name = tostring(key):match("^(.-)%-[^%-]*$")
  if type(self.db.gchars) == "table" then
    self.db.gchars[key] = nil
    if name and name ~= "" then self.db.gchars[name] = nil end
  end
  self.gen = (self.gen or 0) + 1
end

---------------------------------------------------------------------------
-- Événements
---------------------------------------------------------------------------
local last = 0
local function save(force)
  if not (ns.db and ns.charKey) or not ns:ConfortOn("charDetail") then return end
  local now = GetTime and GetTime() or 0
  if not force and now - last < 60 then return end
  last = now
  pcall(ns.SaveCharDetail, ns)
end
ns._SaveCharDetailThrottled = save -- (tests)
local f = CreateFrame("Frame")
-- À la déconnexion même, le client de Forever répond 0 d'expérience sur 0, aucun repos, et « pas à l'auberge » : tout est
-- relu quand tu demandes à partir (Déconnexion, Quitter : la valeur est encore juste), et PLAYER_LOGOUT ne note que l'heure
for _, fn in ipairs({ "Logout", "Quit", "ForceQuit" }) do
  if hooksecurefunc and type(_G[fn]) == "function" then hooksecurefunc(fn, function() save(true) end) end
end
local askedPlayed = false
for _, e in ipairs({ "PLAYER_ENTERING_WORLD", "ZONE_CHANGED_NEW_AREA", "PLAYER_UPDATE_RESTING", "PLAYER_LEVEL_UP", "PLAYER_XP_UPDATE", "PLAYER_LOGOUT", "TIME_PLAYED_MSG" }) do
  pcall(f.RegisterEvent, f, e)
end
f:SetScript("OnEvent", function(_, e, a1, a2)
  if e == "TIME_PLAYED_MSG" then ns._PlayedAnswer(a1, a2) return end
  if e == "PLAYER_ENTERING_WORLD" then
    -- (temps de jeu : une demande par connexion, un peu après le reste)
    if not askedPlayed and C_Timer then C_Timer.After(8, function() if not askedPlayed then askedPlayed = known or ns.AskPlayed() end end) end
    -- Un personnage caché jusqu'à sa prochaine connexion revient
    local h = ns.db and ns.db.charsHidden
    if h and h[ns.charKey] == "login" then h[ns.charKey] = nil; if not next(h) then ns.db.charsHidden = nil end end
    if C_Timer then C_Timer.After(5, function() save(true) end) end
  elseif e == "PLAYER_XP_UPDATE" then save(false)
  elseif e == "PLAYER_LOGOUT" then
    local m = ns.db and ns.charKey and ns:ConfortOn("charDetail") and ns.db.charMore and ns.db.charMore[ns.charKey]
    if m and m.t then m.t = time() end
    -- (temps de jeu : ce qui s'est passé depuis la réponse du jeu est ajouté avant de partir)
    if known and m and ns.isNum(m.played) and ns.isNum(m.playedAt) then
      local add = math.max(0, time() - m.playedAt)
      m.played, m.playedAt = m.played + add, time()
      if ns.isNum(m.playedLvl) then m.playedLvl = m.playedLvl + add end
    end
  else save(true) end
end)
