-- Marchand : réparation payée par la guilde (maître de guilde compris, vérifiée avant d'être annoncée) et objets gris
-- vendus par petits groupes, jamais en combat ni marchand fermé, annoncés seulement s'ils sont vraiment partis
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
local fight, money, cost, limit, guildPays, repairs = false, 100000, 5000, 0, true, {}
function InCombatLockdown() return fight end
function GetMoney() return money end
function CanMerchantRepair() return true end
function GetRepairAllCost() return cost, cost > 0 end
function CanGuildBankRepair() return true end
function GetGuildBankWithdrawMoney() return limit end
function RepairAllItems(guild) repairs[#repairs + 1] = guild and "guilde" or "moi"; if not guild or guildPays then cost = 0 end end
ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers(); RunTimers()
local fails = 0
local function check(label, ok) print((ok and "OK     " or "ÉCHEC  ") .. label); if not ok then fails = fails + 1 end end
local function said(from, what) for i = from + 1, #SCREEN do if SCREEN[i]:find(what, 1, true) then return true end end return false end
local function visit(c, l, pays)
  cost, limit, guildPays, repairs = c, l, pays, {}
  local n = #SCREEN
  FireEvent("MERCHANT_SHOW"); RunTimers(); FireEvent("MERCHANT_CLOSED")
  return table.concat(repairs, ","), n
end
ns.opts.sellJunk = false
local r, n = visit(5000, -1, true)
check("maître de guilde (plafond négatif) : la guilde paie", r == "guilde" and said(n, "payée par la guilde"))
r, n = visit(5000, 9000, false)
check("banque vide : tu paies, sans message trompeur", r == "guilde,moi" and not said(n, "payée par la guilde") and said(n, "Réparation : "))
r = visit(5000, 100, true); check("plafond trop bas : tu paies", r == "moi")
ns.opts.autoRepair = false

-- Objets gris
ns.opts.sellJunk = true
local bag, used, works = {}, {}, true
local function fill(k) bag, used = {}, {}; for i = 1, k do bag[i] = { itemID = 7000 + i, quality = 0, stackCount = 2, hyperlink = LINK(7000 + i), isLocked = false } end end
C_Container.GetContainerNumSlots = function(b) return b == 0 and 30 or 0 end
C_Container.GetContainerItemInfo = function(b, s) return b == 0 and bag[s] or nil end
C_Container.UseContainerItem = function(b, s) used[#used + 1] = s; if works then bag[s] = nil end end
C_Item.GetItemInfo = function() return "Gris", nil, 0, 1, 1, "", "", 1, "", 0, 100 end
fill(20); n = #SCREEN
FireEvent("MERCHANT_SHOW"); check("huit à la fois (" .. #used .. ")", #used == 8)
RunTimers(); check("vingt objets vendus", #used == 20 and said(n, "20 objet(s) gris"))
FireEvent("MERCHANT_CLOSED")
fill(20); FireEvent("MERCHANT_SHOW"); FireEvent("MERCHANT_CLOSED"); RunTimers()
check("marchand fermé : plus aucune vente (" .. #used .. ")", #used == 8)
fill(5); fight = true; n = #SCREEN; FireEvent("MERCHANT_SHOW"); RunTimers()
check("en combat : aucune vente", #used == 0 and not said(n, "gris"))
fight = false; FireEvent("PLAYER_REGEN_ENABLED"); RunTimers()
check("fin du combat, marchand ouvert : vendus", #used == 5); FireEvent("MERCHANT_CLOSED")
fill(3); works = false; n = #SCREEN; FireEvent("MERCHANT_SHOW"); RunTimers(); FireEvent("MERCHANT_CLOSED")
check("vente refusée par le jeu : rien d'annoncé", #used == 3 and not said(n, "gris"))
works = true; fill(3); bag[1].isLocked = true; bag[2].quality = 2
FireEvent("MERCHANT_SHOW"); RunTimers(); FireEvent("MERCHANT_CLOSED")
check("objet verrouillé ou de qualité : jamais touché", #used == 1 and used[1] == 3)
fill(12); FireEvent("MERCHANT_SHOW"); bag[10] = { itemID = 1, quality = 4, stackCount = 1 }; RunTimers(); FireEvent("MERCHANT_CLOSED")
local touched = false; for _, s in ipairs(used) do if s == 10 then touched = true end end
check("case changée entre-temps : laissée", not touched)
if fails > 0 then print("LUA ERROR " .. fails .. " échec(s)"); os.exit(1) end
