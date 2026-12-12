-- Fenêtre du donjon (lot A2) : les réglages de la fenêtre de course de OneForAll sont repris une fois en passant à FORGEVER
dofile("tools/test/wowmock.lua")
PLAYER = { class = "PALADIN", level = 60, faction = "Horde", name = "Test" }
ns = LoadAddon("FORGEVER")
local fails = 0
local function check(label, ok, why) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why ~= nil) and (" · " .. tostring(why)) or "")); if not ok then fails = fails + 1 end end
OneForAllDB = { qol = {}, runTracker = { grid = false, gridPer = 5, maxVisible = 7, picture = false, scale = 1.37, questsFolded = false,
  hideTime = false, hideXP = true, locked = true } }
C_AddOns = C_AddOns or {}
local oldLoaded = C_AddOns.IsAddOnLoaded
C_AddOns.IsAddOnLoaded = function(n) if n == "OneForAll" then return true end return oldLoaded and oldLoaded(n) end
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
check("boss en liste (sa grille coupée)", ns:Confort("dwBossList") == true)
check("5 portraits par rangée", ns:Confort("dwBossPerRow") == 5, ns:Confort("dwBossPerRow"))
check("7 boss montrés : le choix le plus proche, 8", ns:Confort("dwBossMax") == 8, ns:Confort("dwBossMax"))
check("pas d'image de fond", ns:Confort("dwPicture") == false)
check("taille 1,37 : 140 %", ns:Confort("dwScale") == 140, ns:Confort("dwScale"))
check("quêtes dépliées : toutes les quêtes du donjon", ns:Confort("dwAllQuests") == true)
check("temps montré, expérience cachée", ns:Confort("runTime") == true and ns:Confort("runXP") == false)
check("or : pas de réglage chez lui, gardé", ns:Confort("runGold") == true)
check("verrouillée", ns:Confort("dwLock") == true)
print(fails == 0 and "REPRISE DE LA FENÊTRE DE COURSE OK" or (fails .. " ÉCHEC(S)"))
os.exit(fails == 0 and 0 or 1)
