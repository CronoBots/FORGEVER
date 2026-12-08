local ADDON, ns = ...

-- Code de guilde : preuve d'appartenance à la guilde pour le site (connexion automatique du synchroniseur).
-- Un officier tire au hasard deux codes : celui des membres part sur le canal caché de la guilde (« Y », que seuls
-- les membres reçoivent), celui des officiers sur le canal des officiers (« Z »). Quand un membre quitte la guilde
-- (ou en est renvoyé), un officier en tire de nouveaux : l'ancien membre ne peut plus se connecter au site.
-- Le synchroniseur lit le code dans la sauvegarde de l'addon (syncGuildKey) ; rien n'est affiché en jeu.
-- Seuls des messages d'addon sont échangés (canaux GUILD et OFFICER) : aucune action protégée.

local M_LEN, O_LEN = 20, 24 -- longueurs des codes (lettres minuscules et chiffres)
local HIST = 5              -- codes précédents gardés (le site peut ne pas encore connaître le dernier)
local REGIONS = { [1] = "us", [2] = "kr", [3] = "eu", [4] = "tw", [5] = "cn" }

local function now() return (GetServerTime and GetServerTime()) or time() end

local ALPHA = "abcdefghijklmnopqrstuvwxyz0123456789"
local function draw(n)
  local out = {}
  for i = 1, n do local k = math.random(1, #ALPHA); out[i] = ALPHA:sub(k, k) end
  return table.concat(out)
end
local function valid(s, n) return ns.isStr(s) and #s == n and s:match("^[a-z0-9]+$") ~= nil end

-- Membres de la guilde (noms complets) si la liste du jeu est complète, sinon nil
local function rosterNames()
  local r = ns:GuildRoster()
  if not (ns.GuildRosterComplete and ns.GuildRosterComplete()) then return nil end
  local out, n = {}, 0
  for name in pairs(r) do out[name] = true; n = n + 1 end
  return n > 0 and out or nil
end

-- Officier : la liste de la guilde au moment du code (pour repérer ensuite les départs)
local function snapshot(d)
  local names = rosterNames()
  if names and d.gkey then d.gkey.roster = names; d.gkey.shrinkAt = nil end
end

-- Adopte un code plus récent que le nôtre (à égalité d'heure, le plus grand gagne : tout le monde garde le même).
-- « o » : code des officiers (nil s'il n'est pas connu). Renvoie true si le code a changé.
local function adopt(d, t, m, o)
  local k = d.gkey
  if k and k.t then
    if t < k.t or (t == k.t and m < k.m) then return false end
    if t == k.t and m == k.m then
      if o and k.o ~= o and not k.o then k.o = o; return true end
      return false
    end
    local h = k.hist or {}
    table.insert(h, 1, { t = k.t, m = k.m, o = k.o })
    while #h > HIST do table.remove(h) end
    d.gkey = { t = t, m = m, o = o, hist = h, roster = k.roster }
  else
    d.gkey = { t = t, m = m, o = o, hist = {} }
  end
  return true
end
ns._GuildKeyAdopt = adopt

-- Envoi du code : membres sur le canal de la guilde, officiers sur le canal des officiers
local function broadcast(d)
  local k = d.gkey
  if not (k and k.t and k.m and ns._guildSend) then return end
  ns._guildSend("Y", k.t .. "^" .. k.m)
  if k.o then ns._guildSend("Z", k.t .. "^" .. k.m .. "^" .. k.o, "OFFICER") end
  ns.GuildHeard("Y", "key", k.t)
end

local function newKey(d, why)
  local t = math.max(now(), ((d.gkey and d.gkey.t) or 0) + 1)
  adopt(d, t, draw(M_LEN), draw(O_LEN))
  snapshot(d)
  broadcast(d)
  if why == "leave" then
    ns.Print("Un membre a quitté la guilde : nouveau code de guilde créé. Son accès au site sera coupé à ta prochaine synchronisation.")
  end
end

-- Message reçu : « Y » t^code des membres (canal de la guilde), « Z » t^code des membres^code des officiers (canal
-- des officiers). Accepté seulement d'un officier de la guilde.
function ns:GuildKeyMessage(d, sender, kind, payload, channel)
  if not self:IsOfficer(sender) then return end
  local t, m, o = strsplit("^", payload)
  t = tonumber(t)
  if not t or t <= 0 or t ~= math.floor(t) or t > math.max(time(), now()) + 600 or not valid(m, M_LEN) then return end
  if kind == "Z" then
    if channel ~= "OFFICER" or not valid(o, O_LEN) then return end
  else
    o = nil
  end
  self.GuildHeard("Y", "key", t)
  -- Officier : le départ qui a fait changer le code est déjà pris en compte
  if adopt(d, t, m, o) and self:IsOfficer() then snapshot(d) end
end

-- Quelqu'un vient d'arriver (« Q ») : un officier lui renvoie le code, sauf si un autre l'a déjà fait
function ns:GuildKeyResend(d, since)
  local k = d and d.gkey
  if not (k and k.t and self:IsOfficer()) then return end
  if self.GuildHeardSince("Y", "key", k.t, since) then return end
  broadcast(d)
end

-- Place de cet officier parmi les officiers en ligne qui ont l'addon (rang, puis nom) : chacun attend son tour
-- avant de renouveler le code, pour qu'un seul le fasse
local function turn(d)
  local r, mine, list = ns:GuildRoster(), ns.GuildMe(), {}
  for name, x in pairs(r) do
    if x.online and ns:IsOfficer(name) and (name == mine or (d.members[name] and d.members[name].ver)) then
      list[#list + 1] = { name = name, rank = x.rankIndex or 9 }
    end
  end
  table.sort(list, function(a, b) if a.rank ~= b.rank then return a.rank < b.rank end return a.name < b.name end)
  for i, x in ipairs(list) do if x.name == mine then return i - 1 end end
  return #list
end

-- Départs depuis le dernier code (officier, liste complète) : nouveau code après son tour d'attente.
-- Une liste soudain réduite de plus de moitié (lecture incomplète du jeu) n'est crue qu'au bout de 10 minutes.
local pending = false
function ns:GuildKeyCheck()
  local d = self.db and self:GuildDB()
  if not d or pending or not self:IsOfficer() then return end
  local names = rosterNames()
  local k = d.gkey
  if not (names and k and k.t) then return end
  if not k.roster then k.roster = names; return end
  local gone, before = 0, 0
  for name in pairs(k.roster) do before = before + 1; if not names[name] then gone = gone + 1 end end
  -- Personne n'est parti : les arrivées sont ajoutées
  if gone == 0 then k.roster = names; k.shrinkAt = nil; return end
  if gone * 2 > before then
    k.shrinkAt = k.shrinkAt or time()
    if time() - k.shrinkAt < 600 then return end
  end
  pending = true
  local t0 = k.t
  C_Timer.After(3 + turn(d) * 20 + math.random() * 5, function()
    pending = false
    if self:GuildDB() ~= d or not self:IsOfficer() then return end
    -- Un autre officier l'a déjà renouvelé entre-temps
    if not d.gkey or d.gkey.t ~= t0 then return end
    newKey(d, "leave")
  end)
end

-- Premier code : un officier sans code, après avoir laissé aux autres officiers le temps de lui envoyer le leur
function ns:GuildKeyFirst()
  local d = self.db and self:GuildDB()
  if not d or (d.gkey and d.gkey.t) or not self:IsOfficer() or not rosterNames() then return end
  newKey(d, "first")
end

-- Ligne lue par le synchroniseur : WFOK1|guilde|région|heure|code membres|code officiers|t:m:o,…|liste (officiers)
function ns:GuildKeyLine()
  local d = self:GuildDB()
  local k = d and d.gkey
  local g = GetGuildInfo and GetGuildInfo("player")
  if not (k and k.t and valid(k.m, M_LEN) and ns.isStr(g)) then return nil end
  local okR, reg = pcall(GetCurrentRegion or function() return 0 end)
  local hist = {}
  for _, h in ipairs(k.hist or {}) do
    if h.t and valid(h.m, M_LEN) then hist[#hist + 1] = h.t .. ":" .. h.m .. ":" .. (valid(h.o, O_LEN) and h.o or "") end
  end
  local roster = ""
  if valid(k.o, O_LEN) and self:IsOfficer() then
    local names = rosterNames()
    if names then
      local l = {}
      for n in pairs(names) do l[#l + 1] = (n:gsub("[|,\"\\]", "")) end
      table.sort(l)
      roster = table.concat(l, ",")
    end
  end
  return table.concat({ "WFOK1", (g:gsub("[|\"\\]", "")), REGIONS[okR and reg or 0] or "", k.t, k.m,
    valid(k.o, O_LEN) and k.o or "", table.concat(hist, ","), roster }, "|")
end

-- Départ annoncé par le jeu (« X a quitté la guilde », « X a été renvoyé… ») : liste redemandée puis vérifiée
local function pattern(fmt)
  if not ns.isStr(fmt) then return nil end
  local p = fmt:gsub("%%%d*%$?s", "\001"):gsub("[%(%)%.%%%+%-%*%?%[%]%^%$]", "%%%0"):gsub("\001", ".+")
  return "^" .. p .. "$"
end
local LEAVE = { pattern(_G.ERR_GUILD_LEAVE_S), pattern(_G.ERR_GUILD_REMOVE_SS) }
ns._GuildKeyLeavePatterns = LEAVE

local lastCheck = -1e9
local function later(delay) C_Timer.After(delay, function() lastCheck = GetTime(); pcall(ns.GuildKeyCheck, ns) end) end
function ns:GuildKeyEvent(event, msg)
  if not (self.db and IsInGuild and IsInGuild()) then return end
  if event == "CHAT_MSG_SYSTEM" then
    if not ns.isStr(msg) then return end
    for _, p in ipairs(LEAVE) do
      if msg:match(p) then
        if C_GuildInfo and C_GuildInfo.GuildRoster then pcall(C_GuildInfo.GuildRoster) elseif GuildRoster then pcall(GuildRoster) end
        later(4)
        return
      end
    end
  elseif event == "GUILD_ROSTER_UPDATE" and GetTime() - lastCheck > 30 then
    lastCheck = GetTime()
    later(2)
  end
end

function ns:GuildKeyInit()
  -- Le premier code n'est tiré qu'après les réponses des autres officiers à notre arrivée
  C_Timer.After(40, function() pcall(ns.GuildKeyFirst, ns) end)
  C_Timer.After(50, function() pcall(ns.GuildKeyCheck, ns) end)
end

local f = CreateFrame("Frame")
for _, ev in ipairs({ "CHAT_MSG_SYSTEM", "GUILD_ROSTER_UPDATE" }) do pcall(f.RegisterEvent, f, ev) end
f:SetScript("OnEvent", function(_, event, msg) pcall(ns.GuildKeyEvent, ns, event, msg) end)
