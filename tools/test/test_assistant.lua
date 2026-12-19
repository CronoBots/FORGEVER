-- Réglages guidés (Assistant.lua) : après la fenêtre de bienvenue d'une nouvelle installation, quelques écrans pour
-- choisir ses aides ; rien n'est coché d'avance, chaque case allume le vrai réglage ; Retour, Suivant, Terminer ;
-- aussi dans Réglages et par /wfo assistant ; jamais en combat
dofile("tools/test/wowmock.lua")
local fails = 0
local function check(label, ok, extra) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and extra ~= nil) and (" : " .. tostring(extra)) or "")); if not ok then fails = fails + 1 end end
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
ReloadUI = function() end
local setTex = rawget(MockFrame, "SetTexture")
MockFrame.SetTexture = function(self, t, ...) self._texture = t; if setTex then setTex(self, t, ...) end return self end
local function login(db)
  EVENT_FRAMES, TIMERS = {}, {}
  NEW_PLAYER = db == nil -- (nouvelle installation : tout coupé au départ)
  WFO_DB = db
  if FORGEVERSetupGuide then FORGEVERSetupGuide:Hide() end
  ns = LoadAddon("FORGEVER")
  FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
  return ns
end
local function win() return ns._SetupGuideWindow() end
local function shown() return win() and win()._shown or false end
local function rows() local out = {}; for _, r in ipairs(win().rows) do if r._shown ~= false then out[#out + 1] = r end end return out end
local function click(b) b._scripts.OnClick(b) end

-- Nouvelle installation : bienvenue, choix « Tout » (pas de rechargement) → les réglages guidés suivent
login(nil)
check("nouvelle installation : bienvenue", WFOWelcomeFrame and WFOWelcomeFrame._shown)
check("pas encore de réglages guidés", not shown())
ns:SetUsageMode("all"); RunTimers()
check("après le choix : réglages guidés ouverts, étape 1", shown() and tostring(win().step._text):find("1", 1, true) ~= nil, win() and win().step._text)
check("une seule fois : plus rien à ouvrir au prochain lancement", WFO_DB.setupGuideDue == nil)
local r1 = rows()
check("six aides sur l'écran, aucune cochée d'avance", #r1 == 6 and (function()
  for _, r in ipairs(r1) do if r.check._texture ~= "Interface\\Buttons\\UI-CheckBox-Up" then return false end end
  return true
end)(), #r1)
check("aucune aide allumée sans toi", ns:Confort("quickLoot") ~= true and ns:Confort("sellJunk") ~= true)
-- Cocher allume le vrai réglage ; décocher le recoupe
local quick = r1[1]
check("première aide : le butin plus rapide", quick.x and quick.x.key == "quickLoot", quick.x and quick.x.key)
click(quick)
check("cochée : réglage allumé", ns:Confort("quickLoot") == true and rows()[1].check._texture == "Interface\\Buttons\\UI-CheckBox-Check")
click(rows()[2])
check("deuxième cochée", ns:Confort("sellJunk") == true)
click(rows()[2])
check("décochée : réglage recoupé", ns:Confort("sellJunk") ~= true)
-- Navigation
check("étape 1 : pas de Retour", win().back._shown == false)
click(win().next)
check("Suivant : étape 2, quêtes et carte", tostring(win().title._text):find("Quêtes et carte", 1, true) ~= nil and win().back._shown ~= false, win().title._text)
click(win().back)
check("Retour : étape 1", tostring(win().title._text):find("Butin", 1, true) ~= nil)
for _ = 1, 4 do click(win().next) end
local keys = {}
for _, r in ipairs(rows()) do keys[#keys + 1] = r.x.key end
check("chasseur : le rappel du familier proposé", table.concat(keys, " "):find("petAlert", 1, true) ~= nil, table.concat(keys, " "))
click(win().next)
check("dernière étape : Terminer", tostring(win().next.text._text) == "Terminer")
SCREEN = {}
click(win().next)
check("Terminer : fermé, un mot à l'écran (une aide allumée)", not shown() and SCREEN[#SCREEN] and SCREEN[#SCREEN]:find("une aide allumée", 1, true) ~= nil, SCREEN[#SCREEN])

-- Ailleurs : Réglages, /wfo assistant ; pas en combat ; pas le familier pour un mage
local row = ns.ConfortRow("setupGuide")
check("Réglages › Général : « Réglages guidés »", row and row.kind == "action" and row.label == "Réglages guidés")
row.run(); check("le bouton l'ouvre", shown())
win():Hide()
SlashCmdList.WFOPTIMIZER("assistant"); check("/wfo assistant l'ouvre", shown())
win():Hide()
INCOMBAT = true
local realCombat = InCombatLockdown
InCombatLockdown = function() return true end
SCREEN = {}
ns:ShowSetupGuide()
check("en combat : pas de fenêtre, un mot à l'écran", not shown() and SCREEN[1] ~= nil)
InCombatLockdown = realCombat
PLAYER.class = "MAGE"
ns:ShowSetupGuide()
for _ = 1, 4 do click(win().next) end
keys = {}
for _, r in ipairs(rows()) do keys[#keys + 1] = r.x.key end
check("mage : pas de rappel du familier", table.concat(keys, " "):find("petAlert", 1, true) == nil, table.concat(keys, " "))
win():Hide()
PLAYER.class = "HUNTER"

-- Un choix qui recharge l'interface : les réglages guidés s'ouvrent après le rechargement, une fois
login(nil)
ns:SetUsageMode("guild"); RunTimers()
check("choix « Guilde » : rechargement demandé, pas encore de réglages guidés", not shown() and WFO_DB.setupGuideDue == true)
local db = WFO_DB
login(db); RunTimers()
check("après le rechargement : réglages guidés ouverts", shown())
win():Hide()
login(db); RunTimers()
check("lancement suivant : plus rien", not shown())

-- Un ancien joueur : rien ne s'ouvre tout seul
login({ usageMode = "all", notesSeen = "3.9.10" }); RunTimers()
check("ancien joueur : pas de réglages guidés tout seuls", not shown())

if fails > 0 then print("LUA ERROR " .. fails .. " échec(s)"); os.exit(1) end
print("RÉGLAGES GUIDÉS OK")
