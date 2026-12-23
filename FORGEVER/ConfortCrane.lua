local ADDON, ns = ...

-- Macro du crâne (23/12/2026 : « un filtre sur un/des monstres quand on est dans une certaine zone pour avoir une macro qui
-- cible ce monstre et qui lui met un crâne sur la tête »). Tu choisis des monstres zone par zone ; une macro du compte,
-- posée sur ta barre, suit la zone où tu es. L'addon ne cible et ne marque rien lui-même : il n'écrit que le texte de la
-- macro, hors combat ; c'est ton appui qui agit, une fois par appui.
-- Commandes du jeu (SlashCommands.lua, branche forever) : « /targetexact » garde la cible si le monstre n'est pas là, donc le
-- premier choix est écrit en dernier ; « /tm !8 » pose le crâne sans l'enlever s'il y est déjà.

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

-- Le texte de la macro : du dernier choix au premier ; ce qui ne tient pas saute, en commençant par le dernier choix
local function body(list)
  if #list == 0 then return TAIL end -- (aucun monstre ici : le crâne sur ta cible)
  local out, size = {}, #"/cleartarget\n" + #TAIL
  for _, n in ipairs(list) do
    local line = "/targetexact " .. n .. "\n"
    if size + #line > MAX then break end
    size = size + #line
    table.insert(out, 1, line)
  end
  return "/cleartarget\n" .. table.concat(out) .. TAIL, #out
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
