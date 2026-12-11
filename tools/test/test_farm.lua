-- Compteur de farm (ConfortFarm.lua) : il ne compte que ton butin, à son vrai prix, pendant qu'il tourne ; il s'allume et
-- se coupe par une macro posée sur la barre d'action, reprend après un /reload et ne touche à aucune macro en combat.
dofile("tools/test/wowmock.lua")
NOW = 1000
function GetTime() return NOW end
local CLOCK = 1796900000
time = function() return CLOCK + math.floor(NOW) end
local COMBAT, PURSE, ZONE = false, 50000, "Maleterres de l'est"
InCombatLockdown = function() return COMBAT end
GetMoney = function() return PURSE end
GetRealZoneText = function() return ZONE end
-- numéro → nom, qualité, prix du marchand, lien (0 : libre, 1 : lié quand ramassé)
local ITEMS = { [12811] = { "Orbe de piété", 2, 0, 0 }, [7909] = { "Aigue-marine", 1, 900, 0 }, [4583] = { "Fourrure sale", 0, 2500, 0 },
  [16670] = { "Bottes liées", 3, 8000, 1 }, [777] = { "Objet pas encore connu", 1, 100, 0, true },
  [10375] = { "Protège-bras imprégnés en plaques", 2, 6000, 2, nil, 4 }, [15222] = { "Épée verte", 2, 7000, 2, nil, 2 },
  [2763] = { "Dague blanche", 1, 400, 0, nil, 2 }, [12939] = { "Lame rare", 3, 9000, 2, nil, 2 } }
C_Item.GetItemInfo = function(id)
  id = tonumber(id) or tonumber(tostring(id):match("item:(%d+)")); local x = ITEMS[id]
  if not x or x[5] then return nil end
  return x[1], nil, x[2], 1, 1, "", "", 20, "", 1, x[3], x[6] or 7, 0, x[4]
end
GetItemInfo = C_Item.GetItemInfo
-- Macros du compte
local MACROS, HAND, EDITS = { { "Soin", 1, "/cast Soin" } }, nil, 0
GetNumMacros = function() return #MACROS, 0 end
GetMacroInfo = function(i) local m = MACROS[i]; if m then return m[1], m[2], m[3] end end
CreateMacro = function(n, icon, body) assert(not COMBAT, "CreateMacro en combat"); MACROS[#MACROS + 1] = { n, icon, body }; return #MACROS end
EditMacro = function(i, n, icon, body) assert(not COMBAT, "EditMacro en combat"); EDITS = EDITS + 1; local m = MACROS[i]; m[1], m[2], m[3] = n or m[1], icon or m[2], body or m[3]; return i end
PickupMacro = function(i) HAND = i end
local TIP = {}
GameTooltip.SetOwner = function() TIP = {} end
GameTooltip.AddLine = function(_, t) TIP[#TIP + 1] = tostring(t) end
GameTooltip.AddDoubleLine = function(_, a, b) TIP[#TIP + 1] = a .. " = " .. b end

local ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); FireEvent("PLAYER_ENTERING_WORLD", true, false); RunTimers()
local fails = 0
local function check(name, ok, got) if not ok then fails = fails + 1; print("ÉCHEC  " .. name .. (got ~= nil and " · " .. tostring(got) or "")) end end
local SCREEN = {}
ns.Notice = function(m, x) SCREEN[#SCREEN + 1] = tostring(m == ns and x or m) end
local AH = { [12811] = 60000, [7909] = 5000, [4583] = 90000, [16670] = 500000 }
ns.AHValue = function(_, id) return AH[id] end
local F = ns._Farm
local function loot(id, n, fmt) FireEvent("CHAT_MSG_LOOT", string.format(fmt or "Vous recevez le butin : %s.", "|cffffffff|Hitem:" .. id .. "::::::::60:::::|h[" .. ITEMS[id][1] .. "]|h|r" .. (n and "x" .. n or ""))) end
local function pass(s) for _ = 1, s do NOW = NOW + 1; F.step() end end
local function plain(t) return (tostring(t):gsub("|T.-GoldIcon.-|t", "po"):gsub("|T.-SilverIcon.-|t", "pa"):gsub("|T.-CopperIcon.-|t", "pc")) end

check("au départ : rien à l'écran, rien d'écouté", F.get() == nil and select(2, F.get()) == nil)
loot(7909); check("éteint : rien n'est compté", F.get() == nil)

-- Bouton de la barre d'action
ns:FarmButton()
check("bouton : une macro du compte, sur la souris", MACROS[2] and MACROS[2][3] == "/wfo farm" and HAND == 2 and MACROS[2][2] == "INV_Misc_Coin_04", MACROS[2] and MACROS[2][2])
ns:FarmButton(); check("redemandé : la même macro", #MACROS == 2 and HAND == 2)

SlashCmdList.WFOPTIMIZER("farm")
local f, w = F.get()
check("/wfo farm : compteur allumé, fenêtre à l'écran", f and w and w:IsShown() and w.title._text == "Farm")
check("l'image du bouton change", MACROS[2][2] == "INV_Misc_Coin_02" and MACROS[2][3] == "/wfo farm" and MACROS[1][2] == 1, MACROS[2][2])
check("réglages : la ligne dit « Arrêter »", ns.ConfortRow("farm").button == "Arrêter")

loot(12811, 2); loot(7909); loot(4583); loot(16670)
local c = F.count(f)
check("objets vendables : prix de l'hôtel des ventes, 5 % en moins", c.ah == math.floor(60000 * 2 * 0.95 + 0.5) + math.floor(5000 * 0.95 + 0.5), c.ah)
check("objet gris et objet lié : prix du marchand", c.vendor == 2500 + 8000, c.vendor)
loot(7909, 3, "Vous recevez l'objet : %s."); loot(7909, 1, "Vous créez : %s."); loot(7909, 1, "Gondar Jin reçoit le butin : %s.")
check("achat, courrier, fabrication, butin d'un autre : pas comptés", F.count(f).total == c.total)
AH[7909] = 800; F.known["x"] = nil; for k in pairs(F.known) do F.known[k] = nil end
check("marchand plus cher que l'hôtel des ventes : le marchand", F.count(f).vendor == 2500 + 8000 + 900)
AH[7909] = nil; for k in pairs(F.known) do F.known[k] = nil end
check("jamais vu à l'hôtel des ventes : marchand, et c'est dit", F.count(f).unknown == 1 and F.count(f).vendor == 2500 + 8000 + 900)
AH[7909] = 5000; for k in pairs(F.known) do F.known[k] = nil end

-- Équipement blanc ou vert : le marchand, même s'il est plus cher à l'hôtel des ventes ; le bleu et les composants verts
-- gardent leur prix à l'hôtel des ventes
do
  AH[10375], AH[2763], AH[12939] = 19998, 3000, 400000
  local items = {}
  for _, id in ipairs({ 10375, 15222, 2763 }) do items[id] = { id = id, link = "item:" .. id, n = 1 } end
  local g = F.count({ coin = 0, items = items })
  check("armes et armures blanches ou vertes : prix du marchand", g.vendor == 6000 + 7000 + 400 and g.ah == 0, g.vendor .. " / " .. g.ah)
  check("… et pas signalées sans prix", g.unknown == 0, g.unknown)
  g = F.count({ coin = 0, items = { { id = 12939, link = "item:12939", n = 1 }, { id = 12811, link = "item:12811", n = 1 } } })
  check("arme bleue et orbe verte : prix de l'hôtel des ventes", g.vendor == 0 and g.ah == 400000 * 0.95 + 60000 * 0.95, g.ah)
end

-- Pièces : le message et la bourse, dans les deux ordres ; une vente ne compte pas
FireEvent("CHAT_MSG_MONEY", "Vous ramassez 3 pièces d'argent"); PURSE = PURSE + 300; FireEvent("PLAYER_MONEY")
check("pièces ramassées (message d'abord)", f.coin == 300, f.coin)
NOW = NOW + 5
PURSE = PURSE + 100; FireEvent("PLAYER_MONEY"); PURSE = PURSE + 50; FireEvent("PLAYER_MONEY"); FireEvent("CHAT_MSG_MONEY", "…"); FireEvent("CHAT_MSG_MONEY", "…")
check("deux cadavres d'un coup (bourse d'abord)", f.coin == 450, f.coin)
NOW = NOW + 5
PURSE = PURSE + 90000; FireEvent("PLAYER_MONEY"); NOW = NOW + 5
PURSE = PURSE - 2000; FireEvent("PLAYER_MONEY"); FireEvent("CHAT_MSG_MONEY", "…")
check("vente au marchand et dépense : pas comptées", f.coin == 450, f.coin)

-- Temps et or par heure
local t0 = f.t
pass(30); check("première minute : pas d'or par heure inventé", f.t < 60 and w.speed._text == "… po/h", w.speed._text)
pass(3600 - math.floor(f.t)); F.step()
local total = F.count(f).total
check("une heure : l'or par heure est le total", math.abs(f.t - 3600) <= 1 and w.speed._text == string.format("%d po/h", math.floor(total / 10000 + 0.5)), w.speed._text)
check("total affiché", plain(w.total._text):find("^12 ?po") ~= nil, plain(w.total._text))
check("détail : trois lignes", plain(w.rows.coin.val._text) == "4 pa 50 pc" or plain(w.rows.coin.val._text) == "4pa 50pc", plain(w.rows.coin.val._text))
check("durée", w.right._text == "1:00:00" or w.right._text == "59:59", w.right._text)
check("15 po par heure, 3,4 po, 45 pa", F.speed(150000, 3600) == "15 po/h" and F.speed(17000, 1800) == "3,4 po/h" and F.speed(4500, 3600) == "45 pa/h")
w._scripts.OnEnter(w)
check("infobulle : objets du plus cher au moins cher", TIP[2] and TIP[2]:find("Orbe de piété", 1, true) and TIP[2]:find("x2", 1, true), TIP[2])

-- Objet que le jeu ne connaît pas encore
loot(777); check("objet pas encore connu : compté dès que le jeu le connaît", F.count(f).total == total)
ITEMS[777][5] = nil; check("… prix retrouvé", F.count(f).total == total + 100, F.count(f).total - total)

-- Pause
w.pause._scripts.OnClick(w.pause); local t1, v1 = f.t, F.count(f).total
pass(100); loot(12811); PURSE = PURSE + 700; FireEvent("PLAYER_MONEY"); FireEvent("CHAT_MSG_MONEY", "…")
check("en pause : ni le temps ni le butin", f.t == t1 and F.count(f).total == v1 and w.right._text == "En pause", w.right._text)
w.pause._scripts.OnClick(w.pause); pass(10)
check("reprise", f.t > t1 and f.t <= t1 + 11 and not f.paused)
FireEvent("CHAT_MSG_MONEY", "…"); check("reprise : l'or de la pause n'arrive pas après coup", f.coin == 450, f.coin)

-- En combat : le compteur s'arrête, la macro attend la fin du combat
COMBAT = true; local e0 = EDITS
SlashCmdList.WFOPTIMIZER("farm")
check("coupé en combat : fenêtre fermée, macro pas touchée", F.get() == nil and not w:IsShown() and EDITS == e0)
check("résultat dit une fois à l'écran", #SCREEN >= 1 and SCREEN[#SCREEN]:find("Farm terminé", 1, true) and SCREEN[#SCREEN]:find("po/h", 1, true), SCREEN[#SCREEN])
ns:FarmButton(); check("bouton demandé en combat : refusé avec un mot", SCREEN[#SCREEN]:find("Pas en combat", 1, true), SCREEN[#SCREEN])
COMBAT = false; FireEvent("PLAYER_REGEN_ENABLED")
check("combat fini : l'image du bouton suit", MACROS[2][2] == "INV_Misc_Coin_04")
local old = ns.ConfortChar().farms
check("farm gardé avec sa zone", old and #old == 1 and old[1].zone == ZONE and old[1].v == v1, old and old[1] and old[1].v)

-- Nouveau farm : de zéro ; puis un /reload, puis une longue déconnexion
ns:FarmToggle(); check("rallumé : on repart de zéro", F.get().t == 0 and F.count(F.get()).total == 0)
loot(12811); pass(90)
local kept = ns.ConfortChar().farm
check("farm en cours noté avec le personnage", kept == F.get() and kept.at)
ns:FarmToggle(); local n = #ns.ConfortChar().farms
kept.at = time() - 20; ns.ConfortChar().farm = kept
FireEvent("PLAYER_ENTERING_WORLD", false, true); RunTimers()
check("/reload : le farm reprend où il en était", F.get() == kept and w:IsShown() and math.floor(kept.t) >= 90)
ns:FarmToggle()
kept.at = time() - 86400; ns.ConfortChar().farm = kept; local said = #SCREEN
FireEvent("PLAYER_ENTERING_WORLD", true, false); RunTimers()
check("le lendemain : fini et gardé, sans rien afficher", F.get() == nil and not w:IsShown() and ns.ConfortChar().farm == nil and #SCREEN == said)
for _ = 1, 15 do ns:FarmToggle(); loot(4583); pass(61); ns:FarmToggle() end
check("dix farms gardés au plus", #ns.ConfortChar().farms == 10)
local m = #ns.ConfortChar().farms; ns:FarmToggle(); ns:FarmToggle()
check("allumé puis coupé aussitôt : rien de gardé, rien de dit", #ns.ConfortChar().farms == m and SCREEN[#SCREEN]:find("Farm terminé", 1, true))

-- Macros au complet
MACROS = {}; for i = 1, 120 do MACROS[i] = { "M" .. i, 1, "/dance" } end; HAND = nil
ns:FarmButton(); check("macros au complet : dit, rien de créé", #MACROS == 120 and HAND == nil and SCREEN[#SCREEN]:find("au complet", 1, true))

print(fails == 0 and "OK compteur de farm" or (fails .. " ÉCHEC(S)"))
os.exit(fails == 0 and 0 or 1)
