-- Chez le marchand : les gris et la liste « À vendre », jamais un objet qu'une quête demande ou d'un de tes ensembles ; les
-- réparations, par la guilde d'abord. Un autre addon d'aide installé n'y change rien : FORGEVER le remplace. Et le repère.
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
local cost, limit, repairs = 0, 0, {}
function GetMoney() return 100000 end
function CanMerchantRepair() return true end
function GetRepairAllCost() return cost, cost > 0 end
function CanGuildBankRepair() return limit ~= 0 end
function GetGuildBankWithdrawMoney() return limit end
function RepairAllItems(guild) repairs[#repairs + 1] = guild and "guilde" or "moi"; cost = 0 end
ns = LoadAddon("FORGEVER")
-- (aides des quêtes coupées pour tout le monde depuis la 3.10.2, Confort.lua : testées telles qu'elles reviendront)
for k in pairs(ns.CONFORT_PAUSED) do ns.CONFORT_PAUSED[k] = nil end
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers(); RunTimers()
local fails = 0
local function check(label, ok, extra) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and extra ~= nil) and (" : " .. tostring(extra)) or "")); if not ok then fails = fails + 1 end end
local function said(from, what) for i = from + 1, #SCREEN do if SCREEN[i]:find(what, 1, true) then return true end end return false end

-- Sacs : gris, objet de la liste « À vendre », objet de quête gris
local bag, used = {}, {}
local function it(id, q) return { itemID = id, quality = q, stackCount = 1, hyperlink = LINK(id), isLocked = false } end
C_Container.GetContainerNumSlots = function(b) return b == 0 and 10 or 0 end
C_Container.GetContainerItemInfo = function(b, s) return b == 0 and bag[s] or nil end
C_Container.UseContainerItem = function(b, s) used[#used + 1] = bag[s] and bag[s].itemID; bag[s] = nil end
C_Item.GetItemInfo = function() return "Objet", nil, 0, 1, 1, "", "", 1, "", 0, 100 end
local questItem, questID
for id, q in pairs(ns.QUEST_ITEMS) do local n = tonumber(q:match("%d+")); if n and (not questItem or id < questItem) then questItem, questID = id, n end end
local ON = {}
C_QuestLog.IsOnQuest = function(q) return ON[q] or false end
local function visit()
  used, repairs = {}, {}
  bag = { it(101, 0), it(102, 2), it(questItem, 0), it(104, 1) }
  local n = #SCREEN
  FireEvent("MERCHANT_SHOW"); RunTimers(); RunTimers(); FireEvent("MERCHANT_CLOSED")
  table.sort(used)
  return table.concat(used, ","), n
end
local junkSet = { [102] = true }
ns.ConfortIsJunk = function(id) return junkSet[id] or false end
ns.opts.sellJunk, ns.opts.autoRepair = true, true

local r, n = visit()
check("les gris et la liste", r == table.concat((function() local t = { 101, 102, questItem }; table.sort(t); return t end)(), ","), r)
ON[questID] = true
r, n = visit(); check("objet demandé par une quête du journal : gardé, même gris", r == "101,102", r)
junkSet[questItem] = true
r, n = visit(); check("même dans la liste « À vendre » : gardé, et dit", r == "101,102" and said(n, "une de tes quêtes en a besoin"), r)
r, n = visit(); check("dit une seule fois", r == "101,102" and not said(n, "une de tes quêtes en a besoin"))
junkSet[questItem] = nil; ON[questID] = nil

-- Pièce d'un ensemble : gardée, même dans la liste, et dit
ns.InGearSet = function(_, id) return id == 102 end
r, n = visit(); check("pièce d'un ensemble : gardée, et dit", not r:find("102", 1, true) and said(n, "un de tes ensembles"), r)
ns.InGearSet = function() return false end

-- Réparations
cost, limit = 5000, 0; r, n = visit(); check("réparé avec ton or", repairs[1] == "moi" and #repairs == 1)
cost, limit = 5000, -1; r, n = visit(); check("fonds de la guilde d'abord, et dit", repairs[1] == "guilde" and said(n, "payée par la guilde"))

-- D'autres addons d'aide installés, avec les mêmes options : FORGEVER fait tout lui-même
Polestar = { Get = function() return true end, Hidden = function() return false end, API = { IsItemNeeded = function() return true end } }
OneForAllDB = { qol = { sellJunk = true, autoRepair = true, quickLoot = true, lootFeed = true } }
for _, a in ipairs({ "Polestar", "OneForAll", "Questie", "BlizzMove", "Syndicator" }) do LOADED_ADDONS[a] = true end
cost, limit = 5000, 0; r = visit()
check("les gris et la liste vendus, réparé", r == table.concat((function() local t = { 101, 102, questItem }; table.sort(t); return t end)(), ",") and repairs[1] == "moi", r)
local off = {}
for _, g in ipairs(ns.CONFORT_ROWS) do for _, x in ipairs(g.rows) do
  local v = ns:Confort(x.key)
  if x.key and not x.kind and v == true and not (x.parent and not ns:ConfortOn(x.parent)) and not ns:ConfortOn(x.key) then off[#off + 1] = x.key end
  local note = x.note and x.note()
  if note and (note:find("Déjà fait", 1, true) or note:find("OneForAll", 1, true) or note:find("Polestar", 1, true)) then off[#off + 1] = x.key .. " (note)" end
end end
check("aucune aide ne s'efface devant un autre addon", #off == 0, table.concat(off, ", "))
Polestar, OneForAllDB = nil, nil

-- Repère
local way
UiMapPoint = { CreateFromCoordinates = function(m, x, y) return { m, x, y } end }
C_Map.SetUserWaypoint = function(p) way = p end
C_SuperTrack = C_SuperTrack or {}; C_SuperTrack.SetSuperTrackedUserWaypoint = function() end
check("repère posé", ns.GoTo(1411, 42.5, 60) and way[1] == 1411 and way[2] == 0.425)
check("sans coordonnées : rien", ns.GoTo(1411, nil, nil) == false)
if fails > 0 then print("LUA ERROR " .. fails .. " échec(s)"); os.exit(1) end
