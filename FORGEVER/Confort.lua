local ADDON, ns = ...

-- Réglages de l'addon et petites aides de jeu, chacune avec son interrupteur (page « Réglages », HubConfort.lua).
-- Ce fichier est le moteur : liste des options, valeurs, événements. Les aides elles-mêmes sont dans les fichiers
-- Confort*.lua ; chacune déclare ses options avec ns.ConfortDefine et ne travaille que si son option est active.
-- Liste des aides demandée le 10/12/2026 d'après la page « Quality of Life » de OneForAll (voir NOTICE.md).
-- Confort et Réglages réunis en une page (demandé le 10/12/2026) : une option est à un seul endroit, dans son sujet.
--
-- Règles de toutes les aides : rien en combat qui touche une fenêtre protégée, aucune action à la place du joueur sans
-- une option qu'il a activée lui-même, Maj maintenu suspend les automatismes, aucune valeur « secrète » lue.

-- Sujets de la page Réglages, dans l'ordre. side : « guild » (côté guilde), « all » (des deux côtés), sinon « Mon
-- personnage » ; gap : un trait au-dessus ; words : autres mots pour la recherche
ns.CONFORT_CATS = {
  -- (en tête : ce que l'addon sait faire, par moment de jeu ; demandé le 19/12/2026 : « les options sont trop cachées »)
  { key = "decouvrir", label = "À découvrir", icon = "Interface\\Icons\\INV_Misc_Spyglass_02", desc = "Les aides les plus utiles, rangées par moment de jeu. Allume ce qui te tente : tout se règle ensuite dans son sujet." },
  { key = "general", side = "all", label = "Général", icon = "Interface\\Icons\\INV_Misc_Gear_01", desc = "Langue, apparence et parties de l'addon." },
  { key = "combat", gap = true, label = "Combat", icon = "Interface\\Icons\\Ability_DualWield", desc = "Menace, buffs, barres d'action, cadres de vie, survie." },
  { key = "equip", label = "Équipement", icon = "Interface\\Icons\\INV_Chest_Plate06", desc = "Flèches dans tes sacs, fiche du personnage, équipement de chaque spé, usure." },
  { key = "infobulles", label = "Infobulles", icon = "Interface\\Icons\\INV_Scroll_03", desc = "Ce que l'addon ajoute ou retire dans les infobulles du jeu." },
  { key = "sacs", label = "Sacs", icon = "Interface\\Icons\\INV_Misc_Bag_08", desc = "Sacs réunis, icônes sur les objets, sacs pleins." },
  { key = "butin", label = "Butin et marchands", icon = "Interface\\Icons\\INV_Misc_Bag_10", desc = "Ramasser plus vite, vendre, réparer, se réapprovisionner." },
  { key = "metiers", label = "Métiers et récolte", icon = "Interface\\Icons\\Trade_BlackSmithing", desc = "Recettes à monter, recharges, courses, récolte, pêche, désenchantement." },
  { key = "hv", label = "Hôtel des ventes", icon = "Interface\\Icons\\INV_Misc_Coin_02", desc = "Prix, ventes et achats à l'hôtel des ventes." },
  { key = "quetes", label = "Quêtes", icon = "Interface\\Icons\\INV_Misc_Note_01", desc = "Prendre et rendre les quêtes, repères sur les monstres." },
  { key = "donjons", label = "Donjons et raids", icon = "Interface\\Icons\\INV_Misc_Key_10", desc = "La petite fenêtre du donjon, l'alerte avant un boss, les jets de butin." },
  { key = "jcj", words = "jcj pvp", label = "Champs de bataille", icon = "Interface\\Icons\\INV_BannerPVP_02", desc = "L'aide pendant la partie, le suivi de tes parties, l'honneur." },
  { key = "hautsfaits", label = "Hauts faits", icon = "Interface\\Icons\\Achievement_Level_60", desc = "Les hauts faits d'origine, tes étapes FORGEVER et leurs annonces." },
  { key = "classe", label = "Ta classe", icon = "Interface\\Icons\\INV_Misc_Book_09", desc = "Ton maître de classe, ta spé, et ton familier si tu en as un." },
  { key = "carte", label = "Carte et voyages", icon = "Interface\\Icons\\INV_Misc_Map_01", desc = "Entrées des donjons, quêtes sur la carte, vols, bateaux et zeppelins." },
  { key = "minicarte", words = "minimap", label = "Minicarte", icon = "Interface\\Icons\\INV_Misc_PocketWatch_01", desc = "Ses boutons, sa forme et sa place." },
  { key = "cadres", label = "Interface du jeu", icon = "Interface\\Icons\\INV_Misc_EngGizmos_30", desc = "Barre d'infos, caméra, fenêtres du jeu et de FORGEVER, manette." },
  { key = "social", label = "Groupe et discussion", icon = "Interface\\Icons\\INV_Letter_15", desc = "Invitations, duels, invocations, fenêtre de discussion." },
  { key = "guilde", side = "guild", label = "Guilde", icon = "Interface\\Icons\\INV_Shirt_GuildTabard_01", desc = "Ce que tu partages avec ta guilde, et ce qu'elle t'annonce." },
  { key = "menu", side = "all", gap = true, label = "Menu", icon = "Interface\\Icons\\INV_Misc_Note_02", desc = "L'ordre des onglets du haut, et les pages de chaque sujet." },
  { key = "aide", side = "all", label = "Aide", icon = "Interface\\Icons\\INV_Misc_QuestionMark", desc = "Les boutons, les clics, les commandes et l'origine des données." },
}

-- Les cinq onglets de la page Réglages, chacun avec ses sujets dans l'ordre (21/12/2026, choix « Sujets regroupés »)
ns.CONFORT_TABS = {
  { label = "Général", icon = "Interface\\Icons\\INV_Misc_Gear_01", cats = { "decouvrir", "general", "cadres", "menu", "aide" } },
  { label = "Combat", icon = "Interface\\Icons\\Ability_DualWield", cats = { "combat", "classe", "donjons", "jcj" } },
  { label = "Objets", icon = "Interface\\Icons\\INV_Misc_Bag_08", cats = { "equip", "infobulles", "sacs", "butin", "metiers", "hv" } },
  { label = "Monde", icon = "Interface\\Icons\\INV_Misc_Map_01", cats = { "quetes", "carte", "minicarte", "hautsfaits" } },
  { label = "Social", icon = "Interface\\Icons\\INV_Letter_15", cats = { "social", "guilde" } },
}

-- Une option : { key, label, desc, def, kind, … }
--   kind : nil = interrupteur · "choice" (options = { { valeur, texte }, … }) · "slider" (min, max, step, unit)
--          · "text" (max) · "action" (button, run) · "info" (texte d'aide, sans réglage)
--   def : valeur de départ · opt : clé d'une option de ns.opts déjà présente dans l'addon (même réglage, deux pages)
--   cvar : réglage du jeu lui-même (lu et écrit chez lui) · get, set : valeur tenue ailleurs (thème, langue…)
--   parent : option dont celle-ci dépend (en retrait, affichée seulement quand l'autre est active)
--   more : réglages à droite de la ligne (mêmes champs) · ofa : nom de l'option équivalente de OneForAll
--   note : fonction qui renvoie une remarque ajoutée à la description
-- order : place du groupe dans son sujet (50 sans précision, puis l'ordre d'arrivée)
-- Réglage qui ne sert qu'à certaines classes : hide = ns.ClassHide("HUNTER", …) ; la ligne n'est pas montrée aux autres,
-- la valeur reste gardée pour tes autres personnages
function ns.ClassHide(...)
  local mine = {}
  for _, c in ipairs({ ... }) do mine[c] = true end
  return function() local c = select(2, UnitClass("player")); return c ~= nil and not mine[c] end
end
local LIST, BY_KEY = {}, {}
ns.CONFORT_ROWS = LIST
local SAY_WAIT, sayPlace = {}, nil -- (« Un mot à l'écran », plus bas)
function ns.ConfortDefine(cat, group, rows, order)
  -- Même sujet, même titre : un seul groupe (chaque fichier y ajoute ses lignes, à la suite)
  local g
  for _, o in ipairs(LIST) do if o.cat == cat and o.title == group then g = o break end end
  if g then
    for _, r in ipairs(rows) do g.rows[#g.rows + 1] = r end
    -- (la place demandée la plus haute l'emporte)
    if order and order * 1000 < g.order then
      g.order = order * 1000
      for i, o in ipairs(LIST) do if o == g then table.remove(LIST, i) break end end
      local at = #LIST + 1
      while at > 1 and LIST[at - 1].order > g.order do at = at - 1 end
      table.insert(LIST, at, g)
    end
  else
    g = { cat = cat, title = group, rows = rows, order = (order or 50) * 1000 + #LIST }
    local at = #LIST + 1
    while at > 1 and LIST[at - 1].order > g.order do at = at - 1 end
    table.insert(LIST, at, g)
  end
  for _, r in ipairs(rows) do
    if r.key then BY_KEY[r.key] = r end
    for _, m in ipairs(r.more or {}) do if m.key then BY_KEY[m.key] = m; m.owner = r.key end end
  end
  for i = #SAY_WAIT, 1, -1 do
    local w = SAY_WAIT[i]
    if BY_KEY[w[1]] and sayPlace(w[1], w[2]) then table.remove(SAY_WAIT, i) end
  end
  return g
end
function ns.ConfortRow(key) return BY_KEY[key] end
-- « Un mot à l'écran » sous une aide qui agit toute seule (20/12/2026 : « il faut des options pour tout, mais ça doit
-- bien être dans sa partie, intuitif et pro ») : coupé d'office, posé juste sous l'aide qu'il accompagne ; une aide
-- définie plus tard (module) le reçoit à sa définition.
sayPlace = function(parent, row)
  for _, g in ipairs(LIST) do
    for i, r in ipairs(g.rows) do
      if r.key == parent then
        local at = i + 1
        while g.rows[at] and g.rows[at].parent == parent do at = at + 1 end -- (après ses autres réglages)
        table.insert(g.rows, at, row); BY_KEY[row.key] = row
        return true
      end
    end
  end
end
function ns.ConfortSay(parent, key, desc)
  local row = { key = key, parent = parent, label = "Un mot à l'écran", desc = desc, def = false }
  if not sayPlace(parent, row) then SAY_WAIT[#SAY_WAIT + 1] = { parent, row } end
end
-- Lignes d'un groupe refaites (menu de la guilde : un module y a ajouté une page)
function ns.ConfortSetRows(g, rows)
  g.rows = rows
  for _, r in ipairs(rows) do if r.key then BY_KEY[r.key] = r end end
end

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
    if r.get then return r.get() end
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

-- FORGEVER remplace les autres addons d'aide : chaque option travaille, qu'un autre soit installé ou non (demandé le
-- 10/12/2026). OneForAll n'est lu qu'une fois, pour reprendre tes réglages en passant à FORGEVER (importOneForAll).
local function ofaLoaded()
  local f = (C_AddOns and C_AddOns.IsAddOnLoaded) or IsAddOnLoaded
  local ok, v = pcall(f or function() end, "OneForAll")
  return ok and v and type(OneForAllDB) == "table"
end
local function ofaValue(r)
  if not (r and r.ofa) then return nil end
  -- « runTracker.rollsNoGreen » : réglage rangé ailleurs que dans ses options (ici, la fenêtre de ses donjons)
  local q = type(OneForAllDB) == "table" and OneForAllDB or nil
  local path = r.ofa:find(".", 1, true) and r.ofa or "qol." .. r.ofa
  for part in path:gmatch("[^.]+") do if type(q) == "table" then q = q[part] else q = nil end end -- (false gardé)
  local v = q
  if v == nil then v = r.ofaDef end
  return v
end
-- Réglages FORGEVER d'une copie des options de OneForAll (un de ses profils : OneForAllDB.profiles[nom].qol), comme la
-- reprise ci-dessous les lit. Les conversions qui lisent elles-mêmes ses options (fromOfa) voient celles du profil le
-- temps du calcul ; ses options en place sont remises tout de suite, même en cas d'erreur.
function ns._OfaProfileConfort(qol)
  local out = {}
  if type(qol) ~= "table" or type(OneForAllDB) ~= "table" then return out end
  local live = OneForAllDB.qol
  OneForAllDB.qol = qol
  pcall(function()
    for key, r in pairs(BY_KEY) do
      if r.ofa and not r.opt and not r.cvar and not r.ofa:find(".", 1, true) then
        local v = ofaValue(r)
        if r.fromOfa then v = r.fromOfa(v) end
        if v ~= nil and (type(v) == type(r.def) or r.def == nil) then out[key] = v end
      end
    end
  end)
  OneForAllDB.qol = live
  return out
end
-- L'aide doit-elle travailler ? (option active, et son option mère aussi)
function ns:ConfortOn(key)
  if ns._sheetAll and ns.SHEET_KEYS and ns.SHEET_KEYS[key] then return true end -- (fiche d'un objet : tout est montré)
  if ns.Yielded and ns.Yielded(key) then return false end -- (Cohabitation.lua : un autre addon s'en occupe, au choix du joueur)
  local v = self:Confort(key)
  if not v or v == 0 or v == "off" then return false end
  local r = BY_KEY[key]
  if r and r.parent and not self:ConfortOn(r.parent) then return false end
  return true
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
-- Effets et sorts : toutes les aides n'écoutent que les tiens. Écoutés pour toi seul (en raid, UNIT_AURA arrive des
-- centaines de fois par seconde pour les autres joueurs et les barres de vie)
local playerFrame = CreateFrame("Frame")
local function playerOnly(event) return event == "UNIT_AURA" or event:find("^UNIT_SPELLCAST_") ~= nil end
local function register(event, on)
  -- Un événement inconnu du client lève une erreur : l'aide reste simplement sans lui
  local f = frame
  if playerOnly(event) and playerFrame.RegisterUnitEvent then f = playerFrame end
  if not on then pcall(f.UnregisterEvent, f, event)
  elseif f == playerFrame then pcall(f.RegisterUnitEvent, f, event, "player")
  else pcall(f.RegisterEvent, f, event) end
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
-- Une aide en panne s'arrête seule (30/12/2026) : cinq erreurs de suite sur le même événement, et cette réaction-là n'est
-- plus appelée jusqu'au prochain rechargement. Le reste de l'addon continue ; un appel réussi remet le compte à zéro.
-- Rien n'est écrit dans la discussion : la panne est notée avec les erreurs, et dite dans Réglages › Aide.
local STOP_AFTER = 5
local stopped = {}
local function stopOn() return not (ns.ConfortRow and ns.ConfortRow("safeStop") and ns:Confort("safeStop") == false) end
local function dispatch(_, event, ...)
  local list = subs[event]
  if not list then return end
  for _, s in ipairs(list) do
    if s.on and not s.dead then
      local ok, err = pcall(s.fn, event, ...)
      if ok then s.errs = nil
      else
        report(err)
        s.errs = (s.errs or 0) + 1
        if s.errs >= STOP_AFTER and stopOn() then
          s.dead = true
          local key = type(s.keys) == "table" and s.keys[1] or s.keys
          stopped[#stopped + 1] = { key = key, event = event }
          if ns.LogError then pcall(ns.LogError, ns, "aide arrêtée après " .. STOP_AFTER .. " erreurs : " .. tostring(key) .. " (" .. event .. ")", "") end
        end
      end
    end
  end
end
-- Aides arrêtées depuis le chargement : { { key, event } }
function ns.ConfortStopped() return stopped end
frame:SetScript("OnEvent", dispatch)
playerFrame:SetScript("OnEvent", dispatch)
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

-- Un réglage vient de changer de sens sans changer de valeur (Cohabitation.lua) : événements et réactions relus
function ns.ConfortRecheck() if started then sync(); notify() end end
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
  if ns.db and ns.db.frozen310 then ns.db.frozen310[key] = nil end -- (désormais un choix du joueur)
  if r and r.set then
    r.set(v)
    return true
  elseif r and r.opt then
    ns.opts[r.opt] = v and true or false
    if ns.OptionsChanged then ns.OptionsChanged() end
  elseif r and r.cvar then
    local want = v and true or false
    if r.inverse then want = not want end
    if InCombatLockdown and InCombatLockdown() and not r.cvarCombat then
      ns.Notice("Ce réglage du jeu se change hors combat.")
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
-- Pour qui avait l'addon avant la 3.10, le départ reste l'ancien : ce qui était allumé (Core.lua, ns.ON_BEFORE_3_10)
-- ; pour un nouveau joueur, les quelques aides de ns.START_ON
local oldOn = ns.StartsOn
-- Valeur de départ : false si ce réglage n'en a pas à lui (réglage du jeu, choix d'utilisation…)
-- (noReset : un choix que « Réglages de départ » ne touche pas, comme le profil du personnage)
function ns.ConfortDefault(r)
  if r.cvar or r.kind == "action" or r.kind == "info" or r.noReset or not r.key then return false end
  if r.opt then return true, ((ns.DEFAULT_OPTS or {})[r.opt] or oldOn(r.opt)) and true or false end
  if r.get and r.def == nil then return false end
  if oldOn(r.key) then return true, true end
  return true, r.def
end
-- Relit tout (autre addon réglé entre-temps, page ouverte)
function ns:ConfortRefresh()
  if not started then return end
  sync(); notify(nil)
end

---------------------------------------------------------------------------
-- Démarrage : à la connexion, quand les réglages sont chargés
---------------------------------------------------------------------------
-- Réglages de OneForAll repris une fois par option : celui qui passe d'un addon à l'autre retrouve ses choix
local function importOneForAll()
  if not ofaLoaded() then return end
  local db, s = ns.db, store()
  db.confortSeen = db.confortSeen or {}
  local fz = db.frozen310 or {} -- (gardés allumés à la 3.10 sans que le joueur l'ait choisi : Core.lua, ns:InitDB)
  local n = 0
  for key, r in pairs(BY_KEY) do
    if r.ofa and not r.opt and not r.cvar and not db.confortSeen[key] then
      db.confortSeen[key] = true
      local v = ofaValue(r)
      if r.fromOfa then v = r.fromOfa(v) end
      if v ~= nil and (s[key] == nil or fz[key]) and (type(v) == type(r.def) or r.def == nil) then
        local base = fz[key] and s[key] or r.def
        if v ~= base then s[key] = v; n = n + 1 end
        fz[key] = nil
      end
    end
  end
  return n
end
-- Réglages de What's Training repris une fois par option (18/12/2026), comme ceux de OneForAll : « wt » rend la
-- valeur FORGEVER d'après ses variables sauvegardées (WT_…), ou nil. Lus seulement s'il est encore chargé.
local function importWhatsTraining()
  if WT_ProfessionIcon == nil and WT_SpellbookIcon == nil and WT_HideProfessionTab == nil and WT_ProfessionTabPosition == nil then return end
  local db, s = ns.db, store()
  db.confortSeenWT = db.confortSeenWT or {}
  for key, r in pairs(BY_KEY) do
    if r.wt and not db.confortSeenWT[key] then
      db.confortSeenWT[key] = true
      local ok, v = pcall(r.wt)
      if ok and v ~= nil and s[key] == nil then s[key] = v end
    end
  end
end
-- Données de ce personnage dans OneForAll, reprises une fois par personnage (12/12/2026) : sa liste de
-- réapprovisionnement (OneForAllCharDB.restock, quantité à garder) et sa liste de souhaits (OneForAllDB.chars[GUID].wish).
-- La reprise des réglages ci-dessus ne lit que ceux du compte. Rien n'est écrasé : ce qui est déjà ici reste.
local function importOneForAllChar()
  if not ofaLoaded() then return end
  local c = ns.ConfortChar()
  if c.ofaCharSeen then return end
  c.ofaCharSeen = true
  local got = {}
  local cdb = type(OneForAllCharDB) == "table" and OneForAllCharDB or nil
  if cdb and type(cdb.restock) == "table" then
    c.restock = c.restock or {}
    for id, want in pairs(cdb.restock) do
      id, want = tonumber(id), tonumber(want)
      if id and want and want > 0 and c.restock[id] == nil then
        c.restock[id] = want
        got[#got + 1] = want .. "× " .. (ns.ItemLinkOrName and ns:ItemLinkOrName(id) or ("objet " .. id))
      end
    end
  end
  local ok, guid = pcall(UnitGUID or function() end, "player")
  local me = ok and ns.isStr(guid) and type(OneForAllDB.chars) == "table" and OneForAllDB.chars[guid] or nil
  if type(me) == "table" and type(me.wish) == "table" and ns.Wishlist then
    local w, n = ns:Wishlist(), 0
    for id, on in pairs(me.wish) do
      id = tonumber(id)
      if id and on and not w[id] then w[id] = true; n = n + 1 end
    end
    if n > 0 then got[#got + 1] = ns.FrEn(n .. " objet(s) de ta liste de souhaits", n .. " item(s) of your wishlist") end
  end
  -- (le message part avec le reste de la reprise, ImportOneForAll.lua : un seul message à l'écran)
  if #got == 0 then return end
  if ns.ImportOneForAll then ns._ofaGot = got
  elseif ns.Notice then ns.NoticeAuto("importSay", ns.Tr("Repris de ton ancien addon : ") .. table.concat(got, ", ")) end
end

-- fn() une fois, au démarrage, que l'option soit active ou non (remise en ordre)
local atStart = {}
ns._ConfortAtStart = atStart -- (tests)
function ns.ConfortAtStart(fn) atStart[#atStart + 1] = fn end

function ns:ConfortStart()
  if started or not (ns.PersoLoaded and ns.PersoLoaded()) then return end
  pcall(importOneForAll)
  pcall(importOneForAllChar)
  pcall(importWhatsTraining)
  if ns.CohabStart then local ok, err = pcall(ns.CohabStart); if not ok then report(err) end end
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

-- Un mot à l'écran, sous chaque aide qui agit toute seule (coupé d'office)
ns.ConfortSay("autoSummon", "summonSay", "Qui t'a invoqué, et où.")
ns.ConfortSay("autoRes", "resSay", "Qui t'a ressuscité.")
ns.ConfortSay("autoRepair", "repairSay", "Le prix de la réparation, et qui l'a payée.")
ns.ConfortSay("sellJunk", "sellSay", "Ce que la vente a rapporté, et les objets gardés pour une quête ou un ensemble.")
ns.ConfortSay("restock", "restockSay", "Ce qui vient d'être racheté.")
ns.ConfortSay("autoTurnIn", "turnInSay", "Une quête laissée à rendre à la main parce qu'elle prend tes marques d'honneur.")
ns.ConfortSay("inviteOn", "inviteSay", "Qui t'a invité dans son groupe.")
ns.ConfortSay("duelOn", "duelSay", "Qui t'a demandé en duel.")
ns.ConfortSay("dungeonRun", "runSay", "Ton temps à la fin du donjon, et ton record.")
ns.ConfortSay("listCraftDone", "listDoneSay", "Quand une recette de ta liste de courses est toute fabriquée.")
ns.ConfortSay("autoRecipes", "recipesSay", "Un rappel, au plus une fois par jour, d'ouvrir les métiers que la guilde ne voit pas encore.")
ns.ConfortSay("raidReserve", "reserveSay", "Qui a réservé un objet qui tombe, et un rappel le jour du raid si tu n'as rien réservé.")
ns.ConfortSay("shareErrors", "blockedSay", "Quand le jeu bloque une action de l'addon.")
