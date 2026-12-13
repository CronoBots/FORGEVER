local ADDON, ns = ...

-- Détail de chaque personnage (page Persos › Mes personnages) : lieu, expérience et repos, équipement porté, réputations.
-- Gardé à la connexion, en changeant de zone, en entrant ou sortant d'une auberge, en gagnant un niveau, au plus une
-- fois par minute en gagnant de l'expérience, et à la déconnexion. Plus : cacher un personnage de la liste (jusqu'à sa
-- prochaine connexion ou pour toujours) et oublier un personnage supprimé (ses objets ne comptent plus nulle part).

ns.ConfortDefine("general", "Tes personnages", {
  { key = "charDetail", label = "Détail de tes personnages", desc = "Lieu, repos, or, réputations et équipement de chacun, sur la page Persos.", def = false },
})

local function more(key)
  if not (ns.db and (key or ns.charKey)) then return nil end
  ns.db.charMore = ns.db.charMore or {}
  key = key or ns.charKey
  local m = ns.db.charMore[key]
  if not m then m = {}; ns.db.charMore[key] = m end
  return m
end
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
  for _, t in ipairs({ "chars", "charMore", "inv", "history", "cds", "wish", "gearSets", "bank", "charsHidden", "gameStats" }) do
    if type(self.db[t]) == "table" then self.db[t][key] = nil end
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
for _, e in ipairs({ "PLAYER_ENTERING_WORLD", "ZONE_CHANGED_NEW_AREA", "PLAYER_UPDATE_RESTING", "PLAYER_LEVEL_UP", "PLAYER_XP_UPDATE", "PLAYER_LOGOUT" }) do
  pcall(f.RegisterEvent, f, e)
end
f:SetScript("OnEvent", function(_, e)
  if e == "PLAYER_ENTERING_WORLD" then
    -- Un personnage caché jusqu'à sa prochaine connexion revient
    local h = ns.db and ns.db.charsHidden
    if h and h[ns.charKey] == "login" then h[ns.charKey] = nil; if not next(h) then ns.db.charsHidden = nil end end
    if C_Timer then C_Timer.After(5, function() save(true) end) end
  elseif e == "PLAYER_XP_UPDATE" then save(false)
  elseif e == "PLAYER_LOGOUT" then
    local m = ns.db and ns.charKey and ns:ConfortOn("charDetail") and ns.db.charMore and ns.db.charMore[ns.charKey]
    if m and m.t then m.t = time() end
  else save(true) end
end)
