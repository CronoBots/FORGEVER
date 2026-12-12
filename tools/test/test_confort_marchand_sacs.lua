-- Lot D2 (options de confort, comme OneForAll) : taille du texte de la discussion de 10 à 24, réparation suspendue par
-- Maj et prévenue quand l'or manque, places libres en rouge à 2 places ou moins (sac à dos et barre d'infos), et
-- « Maj + Alt + clic droit » pour marquer un objet des sacs.
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
NOW = 1000
function GetTime() return NOW end
SHIFT, ALT, CTRL, COMBAT = false, false, false, false
IsShiftKeyDown = function() return SHIFT end
IsAltKeyDown = function() return ALT end
IsControlKeyDown = function() return CTRL end
InCombatLockdown = function() return COMBAT end
local CVARS = { displayFreeBagSlots = "0" }
C_CVar = { GetCVar = function(n) return CVARS[n] end, GetCVarBool = function(n) return CVARS[n] == "1" end, SetCVar = function(n, v) CVARS[n] = tostring(v) return true end }
HandleModifiedItemClick = function() end
hooksecurefunc = function(a, b, c)
  if type(a) == "string" then local old = _G[a]; _G[a] = function(...) local r = old(...); b(...); return r end
  else local old = a[b]; a[b] = function(...) local r = old(...); c(...); return r end end
end
-- Marchand
local money, cost, repairs = 100000, 5000, {}
function GetMoney() return money end
function CanMerchantRepair() return true end
function GetRepairAllCost() return cost, cost > 0 end
function CanGuildBankRepair() return false end
function RepairAllItems(guild) repairs[#repairs + 1] = guild and "guilde" or "moi"; cost = 0 end
-- Sac à dos du jeu : son nombre de places libres, que le jeu réécrit
local FREE = 10
C_Container.GetContainerNumFreeSlots = function(b) if b == 0 then return FREE, 0 end return 0, 0 end
C_Container.GetContainerNumSlots = function(b) return b == 0 and 16 or 0 end
MainMenuBarBackpackButton = CreateFrame("Button", "MainMenuBarBackpackButton")
local count = CreateFrame("Frame")
count._color = { 1, 1, 1 }
function count:SetTextColor(r, g, b) self._color = { r, g, b } end
function count:GetTextColor() return self._color[1], self._color[2], self._color[3] end
rawset(MainMenuBarBackpackButton, "Count", count)
function MainMenuBarBackpackButton:UpdateFreeSlots() count:SetText("(" .. FREE .. ")") end

ns = LoadAddon("FORGEVER")
local fails = 0
local function check(label, ok, why) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why ~= nil) and (" · " .. tostring(why)) or "")); if not ok then fails = fails + 1 end end
local function said(from, what) for i = from + 1, #SCREEN do if SCREEN[i]:find(what, 1, true) then return true end end return false end
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); FireEvent("PLAYER_ENTERING_WORLD"); RunTimers(); RunTimers()

---------------------------------------------------------------------------
-- Taille du texte de la discussion : toutes de 10 à 24
---------------------------------------------------------------------------
local row, sizes = ns.ConfortRow("chatFont"), {}
for _, o in ipairs(row.options) do if o[1] then sizes[o[1]] = true end end
local all = true
for s = 10, 24 do all = all and sizes[s] == true end
check("taille de la discussion : de 10 à 24, et « Du jeu »", all and sizes[0] and not sizes[9] and not sizes[25])
-- Une taille reprise de OneForAll (11, 17, 19, 21…) existe maintenant dans la liste
local chat1 = CreateFrame("Frame", "ChatFrame1")
local got
function chat1:GetFont() return "Fonts\\FRIZQT__.TTF", 14, "" end
function chat1:SetFont(_, size) got = size end
NUM_CHAT_WINDOWS = 1
ns:SetConfort("chatFont", 21)
check("taille 21 posée sur la fenêtre", got == 21, got)
ns:SetConfort("chatFont", 0)
check("« Du jeu » : sa taille revient", got == 14, got)

---------------------------------------------------------------------------
-- Réparation automatique : Maj la suspend, l'or qui manque est dit à l'écran
---------------------------------------------------------------------------
ns.opts.sellJunk = false
ns.opts.autoRepair = true
local function visit()
  repairs = {}
  local n = #SCREEN
  FireEvent("MERCHANT_SHOW"); RunTimers(); FireEvent("MERCHANT_CLOSED")
  return table.concat(repairs, ","), n
end
cost = 5000
local r, n = visit()
check("réparé, annoncé", r == "moi" and said(n, "Réparation : "))
cost, SHIFT = 5000, true
r, n = visit()
check("Maj maintenu : pas de réparation cette fois", r == "" and not said(n, "Réparation"))
SHIFT = false
cost, money = 5000, 1200
r, n = visit()
check("pas assez d'or : rien de réparé, un mot à l'écran", r == "" and said(n, "Pas assez d'or pour réparer"))
check("aucun message dans la discussion", #CHAT == 0, #CHAT)
money = 100000

---------------------------------------------------------------------------
-- Places libres : en rouge à 2 places ou moins
---------------------------------------------------------------------------
ns:SetConfort("bagSlots", true); RunTimers()
check("option du jeu posée", CVARS.displayFreeBagSlots == "1")
FREE = 3; MainMenuBarBackpackButton:UpdateFreeSlots()
check("3 places : couleur du jeu", count._color[1] == 1 and count._color[2] == 1)
FREE = 2; MainMenuBarBackpackButton:UpdateFreeSlots()
check("2 places : en rouge", count._color[1] == 1 and count._color[2] < 0.5, count._color[2])
FREE = 0; FireEvent("BAG_UPDATE_DELAYED"); RunTimers()
check("sacs pleins : toujours rouge", count._color[2] < 0.5)
FREE = 8; FireEvent("BAG_UPDATE_DELAYED"); RunTimers()
check("de la place à nouveau : couleur du jeu", count._color[2] == 1)
FREE = 1; FireEvent("BAG_UPDATE_DELAYED"); RunTimers()
ns:SetConfort("bagSlots", false); RunTimers()
check("option coupée : la couleur du jeu revient", count._color[2] == 1 and CVARS.displayFreeBagSlots == "0")
-- Barre d'infos : même seuil
local bagsItem
for _, d in ipairs(ns._InfoBarItems) do if d.key == "bags" then bagsItem = d end end
FREE = 3; check("barre d'infos : 3 places en blanc", not bagsItem.text():find("ff6b61"), bagsItem.text())
FREE = 2; check("barre d'infos : 2 places en rouge", bagsItem.text():find("ff6b61") ~= nil, bagsItem.text())

---------------------------------------------------------------------------
-- Marquer un objet : Maj + Alt + clic droit au choix
---------------------------------------------------------------------------
local JUNK = 2589
C_Item.GetItemCount = function(id) return id == JUNK and 5 or 0 end
GetMouseButtonClicked = function() return "RightButton" end
local LINK = "|cffffffff|Hitem:2589::::::::60:::::|h[Étoffe de lin]|h|r"
local keys = {}
for _, o in ipairs(ns.ConfortRow("junkKey").options) do keys[o[1]] = o[2] end
check("Maj + Alt + clic droit proposé", keys["shift-alt-right"] == "Maj + Alt + clic droit")
ns.opts.sellJunk = true; ns:SetConfort("sellJunk", true)
SHIFT, ALT = true, true; HandleModifiedItemClick(LINK); SHIFT, ALT = false, false
check("réglage d'origine (Alt + clic droit) : Maj + Alt ne marque rien", not ns.ConfortIsJunk(JUNK))
ns:SetConfort("junkKey", "shift-alt-right")
ALT = true; HandleModifiedItemClick(LINK); ALT = false
check("Maj + Alt choisi : Alt seul ne marque rien", not ns.ConfortIsJunk(JUNK))
SHIFT, ALT = true, true; HandleModifiedItemClick(LINK)
check("Maj + Alt + clic droit : à vendre", ns.ConfortIsJunk(JUNK))
HandleModifiedItemClick(LINK)
check("encore une fois : à garder", not ns.ConfortIsJunk(JUNK) and ns.ConfortIsKept(JUNK))
HandleModifiedItemClick(LINK); SHIFT, ALT = false, false
check("une troisième : plus de marque", not ns.ConfortIsJunk(JUNK) and not ns.ConfortIsKept(JUNK))
CTRL, SHIFT, ALT = true, true, true; HandleModifiedItemClick(LINK); CTRL, SHIFT, ALT = false, false, false
check("Ctrl en plus : rien (les touches doivent être exactement celles-là)", not ns.ConfortIsJunk(JUNK))

print(fails == 0 and "TOUT VA BIEN" or (fails .. " échec(s)"))
os.exit(fails == 0 and 0 or 1)
