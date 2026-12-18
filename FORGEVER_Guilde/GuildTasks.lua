local ADDON, ns = "FORGEVER", FORGEVER_NS -- (module Guilde : la table partagée de FORGEVER, Data.lua)

-- Effort de guilde : les officiers publient des tâches (farmer des plantes, trouver un patron rare, réunir des
-- composants…) avec un objectif ; chaque membre indique sa part. Partagé entre les membres qui ont l'addon.
-- Messages : « T » tâche (officiers) id^titre^objet^objectif^auteur^t^état ; « C » part d'un joueur id^quantité^t.
-- Les anciennes versions ignorent ces deux types.

local function now() return (GetServerTime and GetServerTime()) or time() end
local function esc(s) return (tostring(s or ""):gsub("[%^~\n|]", "")) end
local function me() return ns.GuildMe and ns.GuildMe() end
local function send(k, p) if ns._guildSend then ns._guildSend(k, p) end end

local function tasks(d)
  d.tasks = d.tasks or {}
  return d.tasks
end
function ns:GuildTasks()
  local d = self:GuildDB()
  return d and tasks(d) or {}
end

local function encode(t)
  return table.concat({ t.id, esc(t.title), t.item or 0, t.goal or 0, t.by or "", t.t or 0, t.state or 0 }, "^")
end

-- Objet d'une tâche : lien collé (maj-clic) ou nom d'objet connu du jeu
local function itemFrom(txt)
  local id = tonumber(txt:match("|Hitem:(%d+)"))
  if id then return id end
  local GetInstant = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
  for _, cand in ipairs({ txt, (txt:gsub("^%S+%s+", "")) }) do
    cand = cand:gsub("^%s+", ""):gsub("%s+$", "")
    if cand ~= "" and GetInstant then
      local ok, iid = pcall(GetInstant, cand)
      if ok and tonumber(iid) then return tonumber(iid) end
    end
  end
  return nil
end

-- « Farmer [Lotus noir] 40 » → titre, objet, objectif
function ns:ParseTaskText(txt)
  txt = tostring(txt or "")
  local goal = tonumber(txt:match("(%d+)%s*$"))
  local body = goal and txt:gsub("%s*%d+%s*$", "") or txt
  local item = itemFrom(body)
  -- Lien d'objet (anciens « |cffxxxxxx » et nouveaux « |cnIQ4: » codes couleur) : son nom seul
  local title = body:gsub("|H[^|]+|h%[(.-)%]|h", "%1"):gsub("|c[^|]-:", ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("%s+", " "):gsub("^%s+", ""):gsub("%s+$", "")
  if title == "" then return nil end
  return title:sub(1, 80), item, goal and math.max(1, math.min(99999, goal)) or 1
end

function ns:GuildCreateTask(txt)
  local d = self:GuildDB()
  if not d then ns.Notice("Tu n'es pas dans une guilde.") return end
  if not self:IsOfficer() then ns.Notice("Seuls les officiers peuvent créer une tâche.") return end
  local title, item, goal = self:ParseTaskText(txt)
  if not title then ns.Print("Exemple : Farmer [Lotus noir] 40 (maj-clic sur un objet pour le lier)") return end
  local id = string.format("%x%03d", now(), math.random(0, 999))
  local t = { id = id, title = title, item = item, goal = goal, by = me(), t = now(), state = 0, contrib = {} }
  tasks(d)[id] = t
  send("T", encode(t))
  ns.Notice("Tâche de guilde créée : " .. title .. " (" .. goal .. ").")
  self:RefreshHub("guild")
end

-- Officier : 1 = terminée, 2 = supprimée
function ns:GuildSetTaskState(id, state)
  local d = self:GuildDB()
  local t = d and tasks(d)[id]
  if not t or not self:IsOfficer() then return end
  t.state, t.t = state, math.max(now(), (t.t or 0) + 1)
  send("T", encode(t))
  self:RefreshHub("guild")
end

-- Ta part (quantité totale apportée, pas un ajout : le dernier envoi fait foi)
function ns:GuildSetContribution(id, n)
  local d = self:GuildDB()
  local t = d and tasks(d)[id]
  n = tonumber(n)
  if not t or not n then return end
  n = math.max(0, math.min(99999, math.floor(n)))
  local who = me()
  t.contrib = t.contrib or {}
  local tt = math.max(now(), ((t.contrib[who] or {}).t or 0) + 1)
  t.contrib[who] = { n = n, t = tt }
  send("C", id .. "^" .. n .. "^" .. tt)
  self:RefreshHub("guild")
end

function ns:TaskProgress(t)
  local sum, list = 0, {}
  for who, c in pairs(t.contrib or {}) do
    if type(c) == "table" and (c.n or 0) > 0 then sum = sum + c.n; list[#list + 1] = { who = who, n = c.n } end
  end
  table.sort(list, function(a, b) return a.n > b.n end)
  return sum, list
end

-- Réception (appelée par Guild.lua)
function ns:GuildTaskMessage(d, sender, kind, payload)
  local all = tasks(d)
  if kind == "T" then
    local f = { strsplit("^", payload) }
    local id, tt = f[1], tonumber(f[6]) or 0
    local title = ns.GuildClean and ns.GuildClean(f[2], 80) or f[2]
    if not id or id == "" or #id > 40 or not title or tt > now() + 600 then return end
    local t = all[id]
    -- Renvoyée par un officier : les autres n'ont plus besoin de la renvoyer à l'arrivant
    if self:IsOfficer(sender) and ns.GuildHeard then ns.GuildHeard("T", id, tt) end
    if t and (t.t or 0) >= tt then return end
    if not self:IsOfficer(sender) then return end
    t = t or { id = id, contrib = {} }
    local item, goal, state = tonumber(f[3]), tonumber(f[4]) or 1, tonumber(f[7]) or 0
    t.title, t.item, t.goal, t.by, t.t, t.state = title, (item and item > 0 and item < 10000000) and math.floor(item) or nil,
      math.max(1, math.min(99999, math.floor(goal))), ns.GuildClean and ns.GuildClean(f[5], 60) or f[5], tt, (state == 1 or state == 2) and state or 0
    all[id] = t
  elseif kind == "C" then
    local id, n, tt = strsplit("^", payload)
    local t = id and all[id]
    n, tt = tonumber(n), tonumber(tt) or 0
    if not t or not n or n < 0 or n > 99999 or tt > now() + 600 then return end
    t.contrib = t.contrib or {}
    local old = t.contrib[sender]
    if not old or (old.t or 0) <= tt then t.contrib[sender] = { n = math.floor(n), t = tt } end
  end
end

-- Quelqu'un arrive : officiers → tâches ouvertes (sauf celles qu'un autre officier vient de renvoyer,
-- depuis « since ») ; chacun → ses parts
function ns:GuildTasksResend(d, since)
  local mine = me()
  local officer = self:IsOfficer()
  local cut = now() - 30 * 86400
  for id, t in pairs(tasks(d)) do
    if (t.t or 0) > cut then
      if officer and (t.state or 0) == 0 and not (since and ns.GuildHeardSince and ns.GuildHeardSince("T", id, t.t, since)) then
        send("T", encode(t))
      end
      local c = t.contrib and t.contrib[mine]
      if c and (t.state or 0) == 0 then send("C", id .. "^" .. (c.n or 0) .. "^" .. (c.t or 0)) end
    end
  end
end
