-- Lot A1 (revue OneForAll, 12/12/2026) : le signe que pose « Cibler » se choisit parmi les huit du jeu (ou aucun) ; il est
-- posé par la macro du bouton sécurisé, sur le clic du joueur, jamais par l'addon lui-même
dofile("tools/test/test_drakotan.lua")
local fails = 0
local function check(label, ok, why) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why ~= nil) and (" · " .. tostring(why)) or "")); if not ok then fails = fails + 1 end end
local function clean(s) return (tostring(s or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", "")) end
MockFrame.SetAttribute = function(s, k, val) assert(not InCombatLockdown(), "attribut changé en combat : " .. k); if not rawget(s, "_attr") then s._attr = {} end s._attr[k] = val end
MockFrame.GetAttribute = function(s, k) return rawget(s, "_attr") and s._attr[k] or nil end
local marked = 0
SetRaidTarget = function() marked = marked + 1 end

-- Réglage
local row = ns.ConfortRow("targetMark")
check("réglage « Signe posé par « Cibler » » dans Donjons", row and row.kind == "choice" and #row.options == 9 and row.def == 8)
check("au départ : le crâne (comme avant)", ns.TargetMark() == 8)
check("macro : cible vidée, PNJ ciblé, crâne s'il n'a pas de signe", ns.TargetMacro("Arugal") == "/cleartarget\n/targetexact Arugal\n/cleartarget [dead]\n/targetmarker ~8", ns.TargetMacro("Arugal"))
SLASH_TARGET_MARKER1, SLASH_TARGET_MARKER2 = "/tm", "/marqueur"
check("commande du jeu lue (pas « /tm », souvent prise par un autre addon)", ns.TargetMacro("Arugal"):find("/marqueur ~8", 1, true) ~= nil or ns.TargetMacro("Arugal"):find("/targetmarker ~8", 1, true) ~= nil)
ns:SetConfort("targetMark", 1)
check("étoile choisie", ns.TargetMark() == 1 and ns.TargetMacro("Arugal"):find(" ~1$") ~= nil, ns.TargetMacro("Arugal"))
ns:SetConfort("targetMark", 0)
check("aucun signe : la cible seule, comme un simple /targetexact", ns.TargetMacro("Arugal") == "/targetexact Arugal\n/cleartarget [dead]")

-- Page d'un boss : le choix à côté de « Cibler », et l'infobulle qui montre le signe
ns:SetConfort("targetMark", 8)
ns:ShowHub("home")
local hub = WFOHubFrame
hub.instSel = 209; hub.instTab = "boss"; ns:ShowHub("instances")
local v = hub.instView
local tb, mp = v.target, v.markPick
check("bouton du signe à côté de « Cibler »", mp and mp._shown and tb and tb._shown)
check("… il montre le crâne", mp.text._text:find("UI%-RaidTargetingIcon_8") ~= nil, mp.text._text)
check("« Cibler » : l'infobulle montre le signe", type(tb.tip) == "string" and tb.tip:find("UI-RaidTargetingIcon_8", 1, true) ~= nil and tb.tip:find("Pas en combat", 1, true) ~= nil, tb.tip)
mp:GetScript("OnClick")(mp, "LeftButton")
check("un clic : le signe suivant (croix)", ns.TargetMark() == 7 and v.markPick.text._text:find("UI%-RaidTargetingIcon_7") ~= nil)
for _ = 1, 7 do mp:GetScript("OnClick")(mp, "LeftButton") end
check("… après l'étoile : aucun signe", ns.TargetMark() == 0 and clean(tb.tip) == "Cible ce boss, s'il est près de toi. Pas en combat : le jeu l'interdit.", tb.tip)
mp:GetScript("OnClick")(mp, "LeftButton")
check("… puis de nouveau le crâne", ns.TargetMark() == 8)

-- Le bouton sécurisé : la macro porte le signe ; le clic ne pose rien lui-même
for _, f in ipairs({ "GetLeft", "GetBottom", "GetWidth", "GetHeight" }) do tb[f] = function() return 50 end end
tb.GetEffectiveScale = function() return 1 end
ns:SetConfort("targetMark", 5)
check("survol : le bouton sécurisé se pose", ns.TargetOver(tb, tb.who) == true)
local sb = ns._TargetButton()
check("… sa macro pose la lune", sb:GetAttribute("macrotext1") == ns.TargetMacro(tb.who) and sb:GetAttribute("macrotext1"):find("~5$") ~= nil, sb:GetAttribute("macrotext1"))
UnitExists = function() return true end
UnitName = function() return tb.who end
GetRaidTargetIndex = function() return nil end
sb:GetScript("PostClick")(sb, "LeftButton")
check("après le clic : l'addon n'appelle pas lui-même la pose du signe", marked == 0)
-- Fenêtre du donjon : Alt + clic, même signe
local head = CreateFrame("Button")
for _, f in ipairs({ "GetLeft", "GetBottom", "GetWidth", "GetHeight" }) do head[f] = function() return 20 end end
head.GetEffectiveScale = function() return 1 end
ns.TargetOver(head, "Arugal", "alt")
check("Alt + clic : même macro", sb:GetAttribute("alt-macrotext1") == ns.TargetMacro("Arugal"))
ns.TargetOver(head, "Loup des bois", nil, true)
check("bête à apprivoiser (noMark) : cibler sans signe", sb:GetAttribute("macrotext1") == "/targetexact Loup des bois\n/cleartarget [dead]", sb:GetAttribute("macrotext1"))
-- Quêtes : le donneur, même choix
hub.instTab = "quests"; ns:ShowHub("instances")
check("quêtes : l'infobulle de « Cibler » dit le signe", type(v.target.tip) == "string" and (v.target.tip:find("UI-RaidTargetingIcon_5", 1, true) ~= nil or not v.target._shown))
-- Rien dans le code n'appelle SetRaidTarget
local f = io.open("FORGEVER/Commun.lua", "rb"); local src = f:read("*a"); f:close()
check("Commun.lua n'appelle plus SetRaidTarget", not src:find("SetRaidTarget", 1, true))
print(fails == 0 and "TOUT EST BON" or (fails .. " échec(s)"))
