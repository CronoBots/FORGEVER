-- Infobulle des PNJ (butin utile pour toi) et valeurs secrètes du jeu.
-- En jeu (3.9.1 et avant) : « Guide.lua:438: bad argument #1 to '?' (Usage: local result = UnitGUID(unit).
-- Secret values are only allowed during untainted execution for this argument.) », des centaines de fois : la
-- fonction appelée par l'infobulle passait à UnitGUID une unité secrète (survol en combat).
-- Ici : UnitGUID refuse une valeur secrète comme le client, et l'infobulle ne doit jamais lever d'erreur.
dofile("tools/test/wowmock.lua")

-- Valeurs secrètes : des chaînes marquées, que issecretvalue reconnaît (comme le client Forever)
SECRETS = {}
function issecretvalue(v) return v ~= nil and SECRETS[v] == true end
local SECRET_ERR = "bad argument #1 to '?' (Usage: local result = UnitGUID(unit). Secret values are only allowed during untainted execution for this argument.)"
local secretCalls = 0
function UnitGUID(unit)
  if issecretvalue(unit) then secretCalls = secretCalls + 1; error(SECRET_ERR, 2) end
  return MOUSE_GUID
end
-- Fonctions d'infobulle notées avec leur sorte (le banc de test les mélange)
local UNIT_POSTCALL
TooltipDataProcessor.AddTooltipPostCall = function(kind, fn)
  table.insert(TOOLTIP_POSTCALLS, fn)
  if kind == Enum.TooltipDataType.Unit then
    local before = UNIT_POSTCALL -- (plusieurs modules complètent la même infobulle)
    UNIT_POSTCALL = before and function(...) before(...); fn(...) end or fn
  end
end

ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
-- Équipement de niveau ~40 : les objets des PNJ de haut niveau sont des améliorations
local want = { [1]="INVTYPE_HEAD",[2]="INVTYPE_NECK",[3]="INVTYPE_SHOULDER",[15]="INVTYPE_CLOAK",[5]="INVTYPE_CHEST",[9]="INVTYPE_WRIST",[10]="INVTYPE_HAND",[6]="INVTYPE_WAIST",[7]="INVTYPE_LEGS",[8]="INVTYPE_FEET",[11]="INVTYPE_FINGER",[12]="INVTYPE_FINGER",[13]="INVTYPE_TRINKET",[14]="INVTYPE_TRINKET",[16]="INVTYPE_2HWEAPON",[18]="INVTYPE_RANGEDRIGHT" }
local ids, used = {}, {}
for id in pairs(ns.ITEMS_DB) do ids[#ids + 1] = id end
table.sort(ids)
for slot, loc in pairs(want) do
  for _, id in ipairs(ids) do
    local d = ns.DBItem(id)
    if d.loc == loc and d.req >= 38 and d.req <= 42 and ns:CanWear(d) and not used[id] then used[id] = true; EQUIPPED[slot] = LINK(id); break end
  end
end
FireEvent("PLAYER_EQUIPMENT_CHANGED"); RunTimers()

local fails = 0
local function check(label, ok) print((ok and "OK     " or "ÉCHEC  ") .. label); if not ok then fails = fails + 1 end end

check("fonction d'infobulle des unités enregistrée", type(UNIT_POSTCALL) == "function")
local npc
for id in pairs(ns.NPC_LOOT) do if #ns:UpgradesAmong(ns.NPC_LOOT[id]) > 0 then npc = id break end end
check("un PNJ fait tomber une amélioration", npc ~= nil)
local GUID = "Creature-0-1-2-3-" .. tostring(npc) .. "-0000"

-- Survol : infobulle avec l'unité donnée par GetUnit et les données passées par le jeu
local function hover(unit, data)
  local lines = {}
  local tip = setmetatable({}, { __index = {
    AddLine = function(_, l) lines[#lines + 1] = l end,
    GetUnit = function() return "Nom", unit end } })
  local ok, err = pcall(UNIT_POSTCALL, tip, data)
  return ok, err, lines
end
local function useful(lines) return lines[1] ~= nil and lines[1]:find("Butin utile pour toi", 1, true) ~= nil end

-- 1. Valeurs lisibles : la fonction marche, par les données de l'infobulle ou par l'unité
MOUSE_GUID = GUID
local ok, err, lines = hover("mouseover", { guid = GUID })
check("GUID lisible dans les données : butin affiché", ok and useful(lines))
ok, err, lines = hover("mouseover", nil)
check("sans données, unité lisible : butin affiché (UnitGUID)", ok and useful(lines))

-- 2. Unité secrète (survol en combat) : jamais d'erreur, jamais UnitGUID sur la valeur secrète
SECRETS["secret-mouseover"] = true
secretCalls = 0
ok, err, lines = hover("secret-mouseover", nil)
check("unité secrète sans données : pas d'erreur, rien ajouté", ok and #lines == 0)
check("unité secrète : UnitGUID jamais appelé avec elle", secretCalls == 0)
ok, err, lines = hover("secret-mouseover", { guid = GUID })
check("unité secrète mais GUID lisible dans les données : butin affiché", ok and useful(lines))

-- 3. GUID secret (dans les données et renvoyé par UnitGUID) : rien, sans erreur
local SECRET_GUID = "Creature-0-9-9-9-" .. tostring(npc) .. "-9999"
SECRETS[SECRET_GUID] = true
MOUSE_GUID = SECRET_GUID
ok, err, lines = hover("mouseover", { guid = SECRET_GUID })
check("GUID secret dans les données et par UnitGUID : pas d'erreur, rien ajouté", ok and #lines == 0)
ok, err, lines = hover("secret-mouseover", { guid = SECRET_GUID })
check("unité et GUID secrets : pas d'erreur, rien ajouté", ok and #lines == 0)
check("SafeGUID : unité secrète → nil, sans appeler UnitGUID", ns.SafeGUID("secret-mouseover") == nil and secretCalls == 0)
check("SafeGUID : GUID secret → nil", ns.SafeGUID("mouseover") == nil)
MOUSE_GUID = GUID
check("SafeGUID : unité lisible → son GUID", ns.SafeGUID("mouseover") == GUID)

-- 4. Même si UnitGUID lève une erreur (client plus strict), l'infobulle n'en lève aucune
local strict = UnitGUID
UnitGUID = function() error(SECRET_ERR, 2) end
ok, err, lines = hover("mouseover", nil)
check("UnitGUID qui refuse tout : pas d'erreur, rien ajouté", ok and #lines == 0)
UnitGUID = strict

-- 5. Imprévu dans la fonction : noté dans le journal de l'addon, l'infobulle du jeu continue
local upgrades = ns.UpgradesAmong
ns.UpgradesAmong = function() error("panne de test") end
ns.db.errLog = {}
ok, err, lines = hover("mouseover", { guid = GUID })
ns.UpgradesAmong = upgrades
local logged = false
for msg in pairs(ns.db.errLog) do if msg:find("panne de test", 1, true) then logged = true end end
check("erreur imprévue : aucune remontée au jeu", ok)
check("erreur imprévue : notée dans le journal (/wfo erreurs)", logged)

-- 6. Option « butin des PNJ » coupée : rien, même avec un GUID lisible
ns.opts.npcLoot = false
ok, err, lines = hover("mouseover", { guid = GUID })
check("option coupée : rien ajouté", ok and #lines == 0)
ns.opts.npcLoot = true

if fails > 0 then print("LUA ERROR " .. fails .. " échec(s)") os.exit(1) else print("INFOBULLE SECRÈTE OK") end
