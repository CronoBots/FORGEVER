-- Objets reçus à l'écran (demandé le 09/12/2026) : chaque objet reçu s'affiche un instant à droite du personnage avec
-- son prix de revente, en fondu en remontant ; tes objets seulement ; option de confort « lootToast »
dofile("tools/test/test_drakotan.lua")
local fails = 0
local function check(label, ok) print((ok and "OK     " or "ÉCHEC  ") .. label); if not ok then fails = fails + 1 end end
local function plain(x) return (tostring(x):gsub("|T.-|t", ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end

local LIN = "|cffffffff|Hitem:2589::::::::60:::::|h[Étoffe de lin]|h|r"
local FIL = "|cffffffff|Hitem:2320::::::::60:::::|h[Bobine de fil grossier]|h|r"

-- 1) Messages du jeu
local id, link, n = ns._LootParse("Vous recevez le butin : " .. LIN .. "x3.")
check("butin x3 : objet et nombre", id == 2589 and n == 3 and link == LIN)
id, link, n = ns._LootParse("Vous recevez l'objet : " .. FIL)
check("objet reçu (achat, sans point final) : compté", id == 2320 and n == 1)
check("création : comptée", ns._LootParse("Vous créez : " .. FIL .. ".") == 2320)
check("anglais : compté", ns._LootParse("You receive loot: " .. LIN .. "x2.") == 2589)
check("objet d'un autre joueur : ignoré", ns._LootParse("Gondar Jin reçoit le butin : " .. LIN .. ".") == nil)
check("jet de dés : ignoré", ns._LootParse("Vous avez choisi Cupidité pour : " .. LIN) == nil)
check("message sans objet : ignoré", ns._LootParse("Vous recevez le butin : 3 pièces d'argent.") == nil)

-- 2) Affichage
local clock = 100
GetTime = function() return clock end
local realSell, realAH = ns.VendorSellPrice, ns.AHPrice
local SELL = { [2589] = 13, [2320] = 2 }
ns.VendorSellPrice = function(_, i) return SELL[i] end
ns.AHPrice = function() return nil end
ns.opts.lootToast = true
FireEvent("CHAT_MSG_LOOT", "Vous recevez le butin : " .. LIN .. "x3.", "Drakotan Hurlesang")
local act = ns._LootToasts()
local t = act[1]
check("une ligne à l'écran", #act == 1 and t and t:IsShown())
check("« +Étoffe de lin x3 », sans crochets", t and plain(t.name:GetText()) == "+Étoffe de lin x3")
check("prix de revente des trois (39 pc)", t and plain(t.price:GetText()) == "39")
for _, x in ipairs(act) do rawset(x, "SetAlpha", function(self, a) rawset(self, "_a", a) end) end
ns._LootToastStep(nil, 0.05)
check("apparition en fondu", rawget(t, "_a") == 0)
clock = clock + 1.5; ns._LootToastStep(nil, 1)
local y1 = t.ty
check("pleinement visible, en train de monter", rawget(t, "_a") == 1 and y1 > 0)
-- Un 2e objet : en dessous, le 1er glisse au-dessus
FireEvent("CHAT_MSG_LOOT", "Vous recevez l'objet : " .. FIL, "Drakotan Hurlesang")
act = ns._LootToasts()
rawset(act[2], "SetAlpha", function(self, a) rawset(self, "_a", a) end)
clock = clock + 0.5; ns._LootToastStep(nil, 1)
check("deux lignes, la plus ancienne au-dessus", #act == 2 and act[1] == t and t.ty > act[2].ty + 15)
clock = clock + 1.0; ns._LootToastStep(nil, 0.1) -- 3 s après son arrivée
check("disparition en fondu", rawget(t, "_a") < 0.5 and rawget(t, "_a") >= 0)
clock = clock + 2; ns._LootToastStep(nil, 0.1)
check("puis plus rien à l'écran", #ns._LootToasts() == 0 and not t:IsShown())
-- Prix bien meilleur à l'HV : ce prix-là, marqué « HV »
ns.AHPriceInfo = function(_, i) return i == 2589 and 1500 or nil end
local t2 = ns:ShowLootToast(2589, LIN, 2)
check("meilleur prix à l'HV : « 30 pa HV »", t2 and plain(t2.price:GetText()):find("^30%s+HV$") ~= nil)
-- Autre joueur, option coupée : rien
local before = #ns._LootToasts()
FireEvent("CHAT_MSG_LOOT", "Gondar Jin reçoit le butin : " .. LIN .. ".", "Gondar Jin")
check("objet d'un autre joueur : pas de ligne", #ns._LootToasts() == before)
ns.opts.lootToast = false
FireEvent("CHAT_MSG_LOOT", "Vous recevez le butin : " .. LIN .. ".", "Drakotan Hurlesang")
check("option coupée : pas de ligne", #ns._LootToasts() == before)
ns.opts.lootToast = true
-- Six lignes au plus
for _ = 1, 9 do ns:ShowLootToast(2320, FIL, 1) end
check("six lignes au plus à l'écran", #ns._LootToasts() == 6)
check("réglage : section Butin, coupé au départ", ns.DEFAULT_OPTS.lootToast == false)
-- 25/12/2026 : coupé une fois pour tous, y compris chez qui l'avait depuis avant la 3.10 ; rallumé ensuite, il le reste
check("plus dans ce que « Tout allumer » rallume", (function() for _, k in ipairs(ns.ON_BEFORE_3_10) do if k == "lootToast" then return false end end return true end)())
check("coupé une fois chez qui l'avait allumé, puis son choix est gardé", (function()
  local keep = WFO_DB
  WFO_DB = { optsV = 14, opts = { lootToast = true } }; ns:InitDB()
  local off = ns.opts.lootToast == false
  ns.opts.lootToast = true; ns:InitDB()
  local kept = ns.opts.lootToast == true
  WFO_DB = { optsV = 9, opts = {} }; ns:InitDB()
  local old = ns.opts.lootToast == false
  WFO_DB = keep; ns:InitDB()
  return off and kept and old
end)())

ns.VendorSellPrice, ns.AHPrice = realSell, realAH
if fails > 0 then print("LUA ERROR " .. fails .. " échec(s)") os.exit(1) else print("OK objets reçus à l'écran") end
