local ADDON, ns = "FORGEVER", FORGEVER_NS -- (module Monstres : la table partagée de FORGEVER, Data.lua)

-- Macro du crâne (23/12/2026 : « un filtre sur un/des monstres quand on est dans une certaine zone pour avoir une macro qui
-- cible ce monstre et qui lui met un crâne sur la tête »). Tu choisis des monstres zone par zone ; une macro du compte,
-- posée sur ta barre, suit la zone où tu es. L'addon ne cible et ne marque rien lui-même : il n'écrit que le texte de la
-- macro, hors combat ; c'est ton appui qui agit, une fois par appui.
-- Commandes du jeu (SlashCommands.lua, branche forever) : « /targetexact » garde la cible si le monstre n'est pas là ;
-- « /tm !8 » pose le crâne sans l'enlever s'il y est déjà.
-- 24/12/2026, « la macro ne doit pas cibler une cible morte » : « /targetexact » prend aussi un cadavre. Chaque ligne ne
-- cherche donc que si tu n'as pas de cible ou si elle est morte ([noexists][dead]) : le premier choix est écrit en
-- premier, un cadavre laisse sa chance au choix suivant, et s'il ne reste qu'un mort la cible est rendue vide.

local ICON, TAIL = "INV_Misc_Bone_HumanSkull_01", "/tm [exists,nodead] !8"
local MAX = 255 -- longueur d'une macro du jeu
local late = false -- à réécrire à la fin du combat

ns.ConfortDefine("combat", "Macro du crâne", {
  { key = "skullMacro", label = "Macro du crâne", desc = "Un bouton pour ta barre d'action : un appui cible le monstre choisi pour la zone où tu es et lui met un crâne. Tes monstres se choisissent dans Progression › Monstres à marquer.", def = false },
})

local function calm() return not (InCombatLockdown and InCombatLockdown()) end
local function secret(v) return issecretvalue ~= nil and issecretvalue(v) == true end
local function str(v) return not secret(v) and type(v) == "string" and v ~= "" and v or nil end
local function store()
  ns.db.skullMobs = type(ns.db.skullMobs) == "table" and ns.db.skullMobs or {}
  return ns.db.skullMobs
end

-- La zone où tu es : la carte de la zone (une grotte compte pour sa zone), ou l'instance. Renvoie clé, nom
function ns.SkullZone()
  local ok, inside = pcall(IsInInstance or function() end)
  if ok and inside == true and GetInstanceInfo then
    local ok2, name, _, _, _, _, _, _, id = pcall(GetInstanceInfo)
    if ok2 and str(name) and ns.isNum(id) then return "i" .. id, name end
  end
  local ok3, map = pcall(C_Map and C_Map.GetBestMapForUnit or function() end, "player")
  if not (ok3 and not secret(map) and ns.isNum(map)) then return nil end
  for _ = 1, 5 do
    local ok4, i = pcall(C_Map.GetMapInfo or function() end, map)
    if not (ok4 and type(i) == "table" and ns.isNum(i.mapType) and i.mapType > 3 and ns.isNum(i.parentMapID) and i.parentMapID > 0) then break end
    map = i.parentMapID
  end
  return map, ns.UiMapName(map)
end
function ns.SkullList(key)
  local z = key ~= nil and store()[key]
  return z and z.list or {}
end

-- Le texte de la macro : du premier choix au dernier ; ce qui ne tient pas saute, en commençant par le dernier choix
local HEAD, DEAD = "/cleartarget\n", "/cleartarget [dead]\n"
local function body(list)
  if #list == 0 then return TAIL end -- (aucun monstre ici : le crâne sur ta cible)
  local out, size = {}, #HEAD + #DEAD + #TAIL
  for _, n in ipairs(list) do
    local line = "/targetexact [noexists][dead] " .. n .. "\n"
    if size + #line > MAX then break end
    size = size + #line
    out[#out + 1] = line
  end
  return HEAD .. table.concat(out) .. DEAD .. TAIL, #out
end
ns.SkullBody = body
local function macroIndex()
  if not (GetNumMacros and GetMacroInfo) then return nil end
  for i = 1, GetNumMacros() or 0 do
    local ok, _, _, text = pcall(GetMacroInfo, i)
    if ok and str(text) and text:find(TAIL, 1, true) then return i, text end
  end
end
function ns.SkullHasMacro() return macroIndex() ~= nil end
local function write()
  if not calm() then late = true; return end
  late = false
  local i, old = macroIndex()
  if not (i and EditMacro) then return end
  local text = body(ns:ConfortOn("skullMacro") and ns.SkullList((ns.SkullZone())) or {})
  if text ~= old then pcall(EditMacro, i, nil, nil, text) end
end
ns._SkullWrite = write -- (tests)

local function redraw()
  local h = WFOHubFrame
  if h and h:IsShown() and h.page == "skull" then ns:ShowHub("skull") end
end
local function clean(n)
  n = str(n)
  n = n and n:gsub("[\r\n|;%[%]]", ""):gsub("^%s+", ""):gsub("%s+$", "")
  return n and n ~= "" and #n <= 80 and n or nil
end
-- Ajoute un monstre à une zone (celle où tu es sans clé) ; first : en premier choix
function ns.SkullAdd(name, key, zone, first)
  name = clean(name)
  if key == nil then key, zone = ns.SkullZone() end
  if not (name and key) then return false end
  local all = store()
  local z = all[key] or { list = {} }
  all[key] = z
  z.name = zone or z.name
  for i, n in ipairs(z.list) do if n == name then table.remove(z.list, i) if not first then first = i == 1 end break end end
  if first then table.insert(z.list, 1, name) else z.list[#z.list + 1] = name end
  write(); redraw()
  return true
end
function ns.SkullRemove(name, key)
  local z = store()[key]
  if not z then return end
  for i, n in ipairs(z.list) do if n == name then table.remove(z.list, i) break end end
  if #z.list == 0 then store()[key] = nil end
  write(); redraw()
end
function ns.SkullHas(name, key)
  for _, n in ipairs(ns.SkullList(key)) do if n == name then return true end end
  return false
end
-- Ta cible : un monstre seulement (ni joueur, ni familier de joueur)
function ns.SkullTarget()
  local function ask(f) local ok, v = pcall(f or function() end, "target"); if ok and not secret(v) then return v end end
  if not ask(UnitExists) or ask(UnitIsPlayer) == true or ask(UnitPlayerControlled) == true then return nil end
  return clean(ask(UnitName))
end
function ns.SkullAddTarget()
  local name = ns.SkullTarget()
  if not name then ns.Notice("Cible d'abord un monstre."); return false end
  local ok = ns.SkullAdd(name)
  if ok then ns.Notice(string.format(ns.FrEn("%s : ajouté pour cette zone.", "%s: added for this zone."), name)) end
  return ok
end
-- Le bouton : la macro créée une fois, prise sur la souris pour la poser sur la barre
function ns.SkullButton()
  if not calm() then ns.Notice("Pas en combat : réessaie juste après."); return end
  ns:SetConfort("skullMacro", true)
  local i = macroIndex()
  if not i and CreateMacro then
    if (GetNumMacros() or 0) >= (rawget(_G, "MAX_ACCOUNT_MACROS") or 120) then ns.Notice("Tes macros sont au complet : supprimes-en une d'abord."); return end
    pcall(CreateMacro, ns.FrEn("Crâne", "Skull"), ICON, (body(ns.SkullList((ns.SkullZone())))), nil)
    i = macroIndex()
  end
  if not (i and PickupMacro) then return end
  write(); PickupMacro(i); redraw()
  ns.Notice("Le bouton « Crâne » est sur ta souris : pose-le sur ta barre d'action.")
end
function ns.SkullCommand(rest)
  rest = clean(rest)
  if rest then
    if ns.SkullAdd(rest) then ns.Notice(string.format(ns.FrEn("%s : ajouté pour cette zone.", "%s: added for this zone."), rest)) end
  elseif ns.SkullTarget() then ns.SkullAddTarget()
  else ns:ShowHub("skull") end
end

ns.ConfortWhen("skullMacro", function() write() end)
ns.ConfortEvent("skullMacro", { "ZONE_CHANGED_NEW_AREA", "PLAYER_ENTERING_WORLD", "PLAYER_REGEN_ENABLED" }, function(event)
  if event == "PLAYER_REGEN_ENABLED" then if late then write() end return end
  write()
  -- (la carte de la nouvelle zone arrive parfois un instant après l'événement)
  if C_Timer and C_Timer.After then C_Timer.After(2, function() if ns:ConfortOn("skullMacro") then write(); redraw() end end) end
end)

---------------------------------------------------------------------------
-- Les monstres à proposer (24/12/2026 : « ça ne prend que les rares, pas les autres monstres de la zone ? »)
--   • autour de toi : ceux dont la barre de nom est à l'écran, et ta cible ;
--   • de la zone : MonstresZoneData.lua (clients français et anglais), plus ceux que tu y as croisés.
-- Un monstre croisé donne son vrai nom : s'il diffère de celui des données (monstre renommé), c'est lui qui est proposé,
-- car la macro cible par le nom exact.
---------------------------------------------------------------------------
local SEEN_MAX = 150 -- monstres gardés par zone
local function ask(f, ...)
  if type(f) ~= "function" then return nil end
  local ok, v = pcall(f, ...)
  if ok and not secret(v) then return v end
end
local FLAGS = { elite = "e", rareelite = "er", rare = "r", worldboss = "b" }
-- Ce qu'on sait d'une unité si c'est un monstre que tu peux attaquer : { name, lo, hi, flag, id }
local function mobOf(unit)
  if ask(UnitExists, unit) ~= true or ask(UnitIsPlayer, unit) == true or ask(UnitPlayerControlled, unit) == true then return nil end
  if ask(UnitCanAttack, "player", unit) ~= true or ask(UnitIsDead, unit) == true then return nil end
  local name = clean(ask(UnitName, unit))
  if not name then return nil end
  local lvl = ask(UnitLevel, unit)
  lvl = ns.isNum(lvl) and lvl > 0 and lvl or 0
  local g = ns.SafeGUID(unit)
  local kind, id
  if g then kind, id = g:match("^(%a+)%-%d+%-%d+%-%d+%-%d+%-(%d+)%-") end
  if kind and kind ~= "Creature" and kind ~= "Vehicle" then return nil end -- (familiers et gardiens de joueurs)
  return { name = name, lo = lvl, hi = lvl, flag = FLAGS[ask(UnitClassification, unit) or ""] or "", id = tonumber(id) }
end
local function seenStore()
  ns.db.skullSeen = type(ns.db.skullSeen) == "table" and ns.db.skullSeen or {}
  return ns.db.skullSeen
end
-- Noms vrais des monstres dont les données ont un autre nom : [numéro] = nom
local function trueNames()
  ns.db.skullNames = type(ns.db.skullNames) == "table" and ns.db.skullNames or {}
  return ns.db.skullNames
end

-- Les monstres de la zone d'après les données : { { name, lo, hi, flag, ids }… }, par niveau ; rien pour une autre langue
local zoneCache = {}
local function nameField()
  local l = ask(GetLocale)
  if l == "frFR" then return 2 end
  if l == "enUS" or l == "enGB" or l == nil then return 1 end
  return nil
end
function ns.ZoneMobs(map)
  if zoneCache[map] then return zoneCache[map] end
  local out, text, field = {}, type(ns.ZONE_MOBS) == "table" and ns.ZONE_MOBS[map], nameField()
  if type(text) == "string" and field then
    local names = trueNames()
    for line in text:gmatch("[^\n]+") do
      local en, fr, lo, hi, flag, ids, face = line:match("^([^|]*)|([^|]*)|(%d+)|(%d+)|([^|]*)|([%d,]*)|?(%d*)$")
      if en then
        local m = { name = field == 2 and fr ~= "" and fr or en, lo = tonumber(lo), hi = tonumber(hi), flag = flag, ids = {},
          disp = tonumber(face) } -- (son apparence, pour le portrait de la liste)
        for id in ids:gmatch("%d+") do
          id = tonumber(id)
          m.ids[#m.ids + 1] = id
          if names[id] then m.name = names[id] end
        end
        out[#out + 1] = m
      end
    end
  end
  zoneCache[map] = out
  return out
end

-- Retient un monstre croisé dans la zone où tu es
local function remember(m)
  local key = ns.SkullZone()
  if not (m and key) then return end
  local all = seenStore()
  local z = all[key] or {}
  all[key] = z
  local old = z[m.name]
  local t = ask(time) or 0
  if old then
    if m.lo > 0 then old.lo = old.lo > 0 and math.min(old.lo, m.lo) or m.lo; old.hi = math.max(old.hi, m.hi) end
    if #m.flag > #old.flag then old.flag = m.flag end
    old.id, old.t = m.id or old.id, t
  else
    z[m.name] = { lo = m.lo, hi = m.hi, flag = m.flag, id = m.id, t = t }
    local n, first, firstT = 0, nil, nil
    for k, v in pairs(z) do
      n = n + 1
      if k ~= m.name and (not firstT or (v.t or 0) < firstT) then first, firstT = k, v.t or 0 end
    end
    if n > SEEN_MAX and first then z[first] = nil end -- (le plus ancien s'en va)
  end
  -- Le nom des données n'est pas le vrai : le vrai le remplace
  if m.id and ns.isNum(key) then
    for _, d in ipairs(ns.ZoneMobs(key)) do
      for _, id in ipairs(d.ids) do
        if id == m.id and d.name ~= m.name then trueNames()[id] = m.name; d.name = m.name end
      end
    end
  end
end
ns._SkullRemember = remember -- (tests)

-- Autour de toi, maintenant : ta cible puis les barres de nom à l'écran, sans doublon ; retenus au passage
function ns.SkullAround()
  local out, got = {}, {}
  local units = { "target" }
  for _, p in ipairs(ask(C_NamePlate and C_NamePlate.GetNamePlates) or {}) do
    local u = ns.PlateUnit and ns.PlateUnit(p)
    if u then units[#units + 1] = u end
  end
  for _, u in ipairs(units) do
    local m = mobOf(u)
    if m then
      remember(m)
      local o = got[m.name]
      if o then
        if m.lo > 0 then o.lo = o.lo > 0 and math.min(o.lo, m.lo) or m.lo; o.hi = math.max(o.hi, m.hi) end
      else got[m.name] = m; out[#out + 1] = m end
    end
  end
  return out
end
-- Tous les monstres de la zone : les données, puis ceux que tu y as croisés et qu'elles n'ont pas ; par niveau, puis par nom
function ns.SkullZoneMobs(key)
  local out, got = {}, {}
  if ns.isNum(key) then
    for _, m in ipairs(ns.ZoneMobs(key)) do
      if not got[m.name] then got[m.name] = true; out[#out + 1] = m end
    end
  end
  for name, v in pairs(key ~= nil and seenStore()[key] or {}) do
    if not got[name] and type(v) == "table" then
      got[name] = true
      out[#out + 1] = { name = name, lo = ns.isNum(v.lo) and v.lo or 0, hi = ns.isNum(v.hi) and v.hi or 0, flag = ns.isStr(v.flag) and v.flag or "", seen = true }
    end
  end
  table.sort(out, function(a, b)
    if a.lo ~= b.lo then return a.lo < b.lo end
    return ns.Fold(a.name) < ns.Fold(b.name)
  end)
  return out
end
function ns.SkullLevelText(m)
  local l = m.lo == 0 and "?" or m.hi > m.lo and m.lo .. "-" .. m.hi or tostring(m.lo)
  local kind = m.flag == "b" and ns.FrEn("boss", "boss") or m.flag == "er" and ns.FrEn("rare élite", "rare elite") or m.flag == "r" and ns.FrEn("rare", "rare") or m.flag == "e" and ns.FrEn("élite", "elite")
  return string.format(ns.FrEn("Niveau %s", "Level %s"), l) .. (kind and " · " .. kind or "")
end
-- Les monstres que tu croises sont retenus tant que la macro sert ; la page ouverte lit aussi ce qui t'entoure
ns.ConfortEvent("skullMacro", { "NAME_PLATE_UNIT_ADDED", "PLAYER_TARGET_CHANGED" }, function(event, unit)
  if event == "PLAYER_TARGET_CHANGED" then unit = "target" end
  if secret(unit) or type(unit) ~= "string" then return end
  remember(mobOf(unit))
  if event == "PLAYER_TARGET_CHANGED" then redraw() end -- (page ouverte : ta nouvelle cible vient en tête de « Autour de toi »)
end)
