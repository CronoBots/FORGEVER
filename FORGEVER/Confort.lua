local ADDON, ns = ...

-- Confort : petites aides de jeu, chacune avec son interrupteur (page « Confort », HubConfort.lua).
-- Ce fichier est le moteur : liste des options, valeurs, événements. Les aides elles-mêmes sont dans les fichiers
-- Confort*.lua ; chacune déclare ses options avec ns.ConfortDefine et ne travaille que si son option est active.
-- Liste des aides demandée le 10/12/2026 d'après la page « Quality of Life » de OneForAll (voir NOTICE.md).
--
-- Règles de toutes les aides : rien en combat qui touche une fenêtre protégée, aucune action à la place du joueur sans
-- une option qu'il a activée lui-même, Maj maintenu suspend les automatismes, aucune valeur « secrète » lue.

ns.CONFORT_CATS = {
  { key = "butin", label = "Butin et marchands", icon = "Interface\\Icons\\INV_Misc_Bag_10", desc = "Ramasser plus vite, vendre, réparer, se réapprovisionner." },
  { key = "quetes", label = "Quêtes", icon = "Interface\\Icons\\INV_Misc_Note_01", desc = "Prendre et rendre les quêtes, repères sur les monstres." },
  { key = "infobulles", label = "Infobulles", icon = "Interface\\Icons\\INV_Scroll_03", desc = "Ce que l'addon ajoute ou retire dans les infobulles du jeu." },
  { key = "carte", label = "Carte du monde", icon = "Interface\\Icons\\INV_Misc_Map_01", desc = "Entrées des donjons, trajets, quêtes et guilde sur la carte." },
  { key = "minicarte", label = "Minicarte", icon = "Interface\\Icons\\INV_Misc_PocketWatch_01", desc = "Boutons des addons et forme de la minicarte." },
  { key = "cadres", label = "Interface et cadres", icon = "Interface\\Icons\\INV_Misc_Gear_01", desc = "Fenêtres du jeu, sacs, couleurs de classe." },
  { key = "social", label = "Social et discussion", icon = "Interface\\Icons\\INV_Letter_15", desc = "Invitations, remerciements, fenêtre de discussion." },
  { key = "alertes", label = "Alertes et suivis", icon = "Interface\\Icons\\INV_Misc_Bell_01", desc = "Usure, recharges, bateaux, livres et techniques de familier." },
  { key = "outils", label = "Outils", icon = "Interface\\Icons\\Trade_Engineering", desc = "Barre d'infos, rappels de buffs, sacs pleins, jeux de guilde." },
}

-- Une option : { key, label, desc, def, kind, … }
--   kind : nil = interrupteur · "choice" (options = { { valeur, texte }, … }) · "slider" (min, max, step, unit)
--          · "text" (max) · "action" (button, run)
--   def : valeur de départ · opt : clé d'une option de ns.opts déjà présente dans l'addon (même réglage, deux pages)
--   cvar : réglage du jeu lui-même (lu et écrit chez lui) · parent : option dont celle-ci dépend (en retrait, grisée)
--   more : réglages à droite de la ligne (mêmes champs) · ofa : nom de l'option équivalente de OneForAll
--   both : reste active même si OneForAll l'est aussi · note : fonction qui renvoie une remarque ajoutée à la description
local LIST, BY_KEY = {}, {}
ns.CONFORT_ROWS = LIST
function ns.ConfortDefine(cat, group, rows)
  local g = { cat = cat, title = group, rows = rows }
  LIST[#LIST + 1] = g
  for _, r in ipairs(rows) do
    if r.key then BY_KEY[r.key] = r end
    for _, m in ipairs(r.more or {}) do if m.key then BY_KEY[m.key] = m; m.owner = r.key end end
  end
  return g
end
function ns.ConfortRow(key) return BY_KEY[key] end

---------------------------------------------------------------------------
-- Valeurs
---------------------------------------------------------------------------
local function store()
  local db = ns.db
  if not db then return {} end
  db.confort = db.confort or {}
  return db.confort
end
-- Données propres au personnage (listes d'objets, rappels de buffs…)
function ns.ConfortChar()
  local db = ns.db
  if not db then return {} end
  db.confortChar = db.confortChar or {}
  local k = ns.charKey or "?"
  db.confortChar[k] = db.confortChar[k] or {}
  return db.confortChar[k]
end
local function cvarOn(name)
  local f = (C_CVar and C_CVar.GetCVarBool) or GetCVarBool
  local ok, v = pcall(f or function() end, name)
  return ok and v and true or false
end
function ns.ConfortSetCVar(name, v)
  local f = (C_CVar and C_CVar.SetCVar) or SetCVar
  return f and pcall(f, name, v) or false
end
function ns.ConfortGetCVar(name)
  local f = (C_CVar and C_CVar.GetCVar) or GetCVar
  local ok, v = pcall(f or function() end, name)
  return ok and v or nil
end

-- Valeur réglée par le joueur (celle de départ s'il n'a rien choisi)
function ns:Confort(key)
  local r = BY_KEY[key]
  if r then
    if r.opt then return ns.opts and ns.opts[r.opt] or false end
    if r.cvar then
      local on = cvarOn(r.cvar)
      if r.inverse then return not on end
      return on
    end
  end
  local v = store()[key]
  if v == nil and r then v = r.def end
  return v
end

-- OneForAll installé à côté et même aide déjà active chez lui : la nôtre attend, rien n'est fait deux fois
local function ofaLoaded()
  local f = (C_AddOns and C_AddOns.IsAddOnLoaded) or IsAddOnLoaded
  local ok, v = pcall(f or function() end, "OneForAll")
  return ok and v and type(OneForAllDB) == "table"
end
local function ofaValue(r)
  if not (r and r.ofa) then return nil end
  local q = type(OneForAllDB) == "table" and OneForAllDB.qol
  local v = type(q) == "table" and q[r.ofa]
  if v == nil then v = r.ofaDef end
  return v
end
function ns:ConfortElsewhere(key)
  local r = BY_KEY[key]
  if not (r and r.ofa) or r.opt or r.cvar or r.both or not ofaLoaded() then return false end
  local v = ofaValue(r)
  return (v and v ~= 0 and v ~= "off") and true or false
end
-- L'aide doit-elle travailler ? (option active, son option mère aussi, et pas déjà faite par OneForAll)
function ns:ConfortOn(key)
  local v = self:Confort(key)
  if not v or v == 0 or v == "off" then return false end
  local r = BY_KEY[key]
  if r and r.parent and not self:ConfortOn(r.parent) then return false end
  return not self:ConfortElsewhere(key)
end
-- Maj maintenu : les automatismes laissent la main
function ns.ConfortPaused() return IsShiftKeyDown and IsShiftKeyDown() and true or false end

---------------------------------------------------------------------------
-- Événements et réactions aux réglages
---------------------------------------------------------------------------
local frame = CreateFrame("Frame")
local subs, watchers, started = {}, {}, false
local function report(err)
  local h = geterrorhandler and geterrorhandler()
  if h then pcall(h, err) end
end
local function keysOn(keys)
  if type(keys) == "string" then return ns:ConfortOn(keys) end
  for _, k in ipairs(keys) do if ns:ConfortOn(k) then return true end end
  return false
end
local function register(event, on)
  -- Un événement inconnu du client lève une erreur : l'aide reste simplement sans lui
  if on then pcall(frame.RegisterEvent, frame, event) else pcall(frame.UnregisterEvent, frame, event) end
end
local function sync()
  for event, list in pairs(subs) do
    local any = false
    for _, s in ipairs(list) do s.on = keysOn(s.keys); any = any or s.on end
    if any ~= (list.registered or false) then list.registered = any; register(event, any) end
  end
end
-- fn(event, …) appelé seulement tant qu'une des options est active ; l'événement n'est écouté qu'à ce moment-là
function ns.ConfortEvent(keys, events, fn)
  if type(events) == "string" then events = { events } end
  for _, e in ipairs(events) do
    subs[e] = subs[e] or {}
    table.insert(subs[e], { keys = keys, fn = fn, on = false })
  end
  if started then sync() end
end
frame:SetScript("OnEvent", function(_, event, ...)
  local list = subs[event]
  if not list then return end
  for _, s in ipairs(list) do
    if s.on then
      local ok, err = pcall(s.fn, event, ...)
      if not ok then report(err) end
    end
  end
end)
ns._ConfortFrame = frame -- (tests)

-- fn(active, valeur) : appelé au démarrage si l'option est active, puis à chaque changement
function ns.ConfortWhen(keys, fn)
  if type(keys) == "string" then keys = { keys } end
  local w = { keys = keys, fn = fn, last = false }
  watchers[#watchers + 1] = w
  if started then
    local on = keysOn(keys)
    if on then w.last = true; local ok, err = pcall(fn, true, ns:Confort(keys[1])); if not ok then report(err) end end
  end
end
local function notify(changed)
  for _, w in ipairs(watchers) do
    local on, mine = keysOn(w.keys), false
    for _, k in ipairs(w.keys) do
      local r = BY_KEY[k]
      -- (changed absent : simple relecture, rien à relancer)
      if changed and (k == changed or (r and r.parent == changed)) then mine = true end
    end
    if on ~= w.last or (mine and (on or w.last)) then
      w.last = on
      local ok, err = pcall(w.fn, on, ns:Confort(w.keys[1]))
      if not ok then report(err) end
    end
  end
end

-- À faire hors combat : tout de suite, sinon à la fin du combat (une seule fois par nom)
local waiting = {}
local calm = CreateFrame("Frame")
calm:SetScript("OnEvent", function(self)
  self:UnregisterEvent("PLAYER_REGEN_ENABLED")
  local todo = waiting
  waiting = {}
  for _, fn in pairs(todo) do local ok, err = pcall(fn); if not ok then report(err) end end
end)
function ns.ConfortCalm(name, fn)
  if InCombatLockdown and InCombatLockdown() then
    waiting[name] = fn
    calm:RegisterEvent("PLAYER_REGEN_ENABLED")
    return false
  end
  fn()
  return true
end

function ns:SetConfort(key, v)
  local r = BY_KEY[key]
  if r and r.opt then
    ns.opts[r.opt] = v and true or false
    if ns.OptionsChanged then ns.OptionsChanged() end
  elseif r and r.cvar then
    local want = v and true or false
    if r.inverse then want = not want end
    if InCombatLockdown and InCombatLockdown() and not r.cvarCombat then
      ns.Print("Ce réglage du jeu se change hors combat.")
      return false
    end
    ns.ConfortSetCVar(r.cvar, want and "1" or "0")
  else
    store()[key] = v
  end
  if started then sync(); notify(key) end
  if r and r.changed then local ok, err = pcall(r.changed, v); if not ok then report(err) end end
  return true
end
-- Relit tout (OneForAll réglé entre-temps, page ouverte)
function ns:ConfortRefresh()
  if not started then return end
  sync(); notify(nil)
end

---------------------------------------------------------------------------
-- Démarrage : à la connexion, quand les réglages et les autres addons sont chargés
---------------------------------------------------------------------------
-- Réglages de OneForAll repris une fois par option : celui qui passe d'un addon à l'autre retrouve ses choix
local function importOneForAll()
  if not ofaLoaded() then return end
  local db, s = ns.db, store()
  db.confortSeen = db.confortSeen or {}
  local n = 0
  for key, r in pairs(BY_KEY) do
    if r.ofa and not r.opt and not r.cvar and not db.confortSeen[key] then
      db.confortSeen[key] = true
      local v = ofaValue(r)
      if r.fromOfa then v = r.fromOfa(v) end
      if v ~= nil and s[key] == nil and (type(v) == type(r.def) or r.def == nil) then
        if v ~= r.def then s[key] = v; n = n + 1 end
      end
    end
  end
  return n
end

-- fn() une fois, au démarrage, que l'option soit active ou non (remise en ordre)
local atStart = {}
ns._ConfortAtStart = atStart -- (tests)
function ns.ConfortAtStart(fn) atStart[#atStart + 1] = fn end

function ns:ConfortStart()
  if started or not (ns.PersoLoaded and ns.PersoLoaded()) then return end
  pcall(importOneForAll)
  started = true
  sync()
  for _, w in ipairs(watchers) do
    local on = keysOn(w.keys)
    w.last = on
    if on then local ok, err = pcall(w.fn, true, ns:Confort(w.keys[1])); if not ok then report(err) end end
  end
  for _, fn in ipairs(atStart) do local ok, err = pcall(fn); if not ok then report(err) end end
end
local boot = CreateFrame("Frame")
boot:RegisterEvent("PLAYER_LOGIN")
boot:SetScript("OnEvent", function(self)
  self:UnregisterEvent("PLAYER_LOGIN")
  -- Un instant plus tard : les réglages de tous les addons sont lus, la connexion n'est pas alourdie
  C_Timer.After(1, function() ns:ConfortStart() end)
end)
