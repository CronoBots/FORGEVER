-- Infobulle des monstres (23/12/2026) : la chance de butin sur chaque pièce utile, et dans un donjon le butin que tous
-- ses monstres peuvent faire tomber, pour ceux qui n'ont pas de butin à eux.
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


local function hover(guid)
  local lines = {}
  local tip = setmetatable({}, { __index = { AddLine = function(_, l) lines[#lines + 1] = l end, GetUnit = function() return "Nom", "mouseover" end } })
  local ok = pcall(UNIT_POSTCALL, tip, { guid = guid })
  return ok, lines
end
local function guidOf(npc) return "Creature-0-1-2-3-" .. tostring(npc) .. "-0000" end
ns.opts.npcLoot = true

-- 1. La chance de butin sur chaque ligne, quand elle est connue
local npc, item
for id, list in pairs(ns.NPC_LOOT) do
  local ups = ns:UpgradesAmong(list)
  if #ups > 0 and ns.DropChance(id, ups[1].d.id) then npc, item = id, ups[1].d.id break end
end
check("un monstre fait tomber une amélioration dont la chance est connue", npc ~= nil)
local ok, lines = hover(guidOf(npc))
check("son butin utile, avec la chance de la première pièce", ok and lines[1] and lines[1]:find("Butin utile pour toi", 1, true) and lines[2] and lines[2]:find(ns.ChanceText(ns.DropChance(npc, item)), 1, true) ~= nil)

-- 2. Monstre ordinaire d'un donjon : ce que tous les monstres de l'endroit peuvent faire tomber
local zone
for id, raw in pairs(ns.ITEMS_DB) do
  local z = tonumber(raw:match("|d:(%d+):0:%d+$"))
  if z and #ns:UpgradesAmong(ns._ZoneLoot(z)) > 0 then zone = z break end
end
check("un donjon dont les monstres font tomber une amélioration", zone ~= nil)
local NOBODY = 987654 -- (aucun butin à lui)
check("… ce monstre n'a pas de butin à lui", ns.NPC_LOOT[NOBODY] == nil)
ns.HereInstance = function() return nil end
ok, lines = hover(guidOf(NOBODY)); check("dehors : rien", ok and #lines == 0)
ns.HereInstance = function() return zone end
ok, lines = hover(guidOf(NOBODY))
check("dans le donjon : le butin des monstres d'ici", ok and lines[1] and lines[1]:find("Butin des monstres d'ici", 1, true) ~= nil and #lines >= 2 and #lines <= 4)
check("… sans chance inventée", not lines[2]:find("cffb0b0b0", 1, true))
ok, lines = hover(guidOf(npc)); check("un monstre qui a son butin garde le sien, même en donjon", ok and lines[1]:find("Butin utile pour toi", 1, true) ~= nil)
UnitCanAttack = function() return false end
ok, lines = hover(guidOf(NOBODY)); check("un PNJ ami dans le donjon : rien", ok and #lines == 0)
ok, lines = hover(guidOf(npc)); check("… mais un PNJ qui a son butin le montre toujours", ok and #lines >= 2)
UnitCanAttack = function() return true end
ns.HereInstance = function() error("panne") end
ok, lines = hover(guidOf(NOBODY)); check("lecture du donjon en panne : aucune erreur, rien", ok and #lines == 0)
ns.HereInstance = function() return zone end; ns.opts.npcLoot = false
ok, lines = hover(guidOf(NOBODY)); check("option coupée : rien", ok and #lines == 0)
if fails > 0 then print("LUA ERROR " .. fails .. " échec(s)") os.exit(1) else print("TOUT OK") end
