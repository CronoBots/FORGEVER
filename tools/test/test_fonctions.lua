-- « Tes fonctions » (Fonctions.lua, 02/01/2027) : une carte par module. Bienvenue d'une nouvelle installation en un seul
-- écran, sans réglages guidés derrière ; rien ne change avant le bouton du bas ; un seul rechargement ; « Guilde
-- seulement » ; « + » au bout du menu tant qu'il reste une fonction à ajouter ; un module coupé quitte menu et réglages.
dofile("tools/test/wowmock.lua")
local fails = 0
local function check(label, ok, extra) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and extra ~= nil) and (" : " .. tostring(extra)) or "")); if not ok then fails = fails + 1 end end
PLAYER = { class = "WARRIOR", level = 20, faction = "Horde", name = "Drakotan" }
local RELOADS = 0
ReloadUI = function() RELOADS = RELOADS + 1 end
-- Connexion ; keep : l'état de la liste des addons reste, et les modules décochés ne se chargent pas (vrai rechargement)
local function login(db, keep)
  EVENT_FRAMES, TIMERS, SCREEN, LAST_ASK = {}, {}, {}, nil
  if not keep then ADDON_STATE = {} end
  MODULES_OFF = {}
  for n, s in pairs(ADDON_STATE) do if not s.on then MODULES_OFF[n] = true end end
  NEW_PLAYER, WFO_DB, WFOHubFrame, WFOWelcomeFrame = db == nil, db, nil, nil
  ns = LoadAddon("FORGEVER")
  FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
end
local function shown() return WFOWelcomeFrame ~= nil and WFOWelcomeFrame._shown == true end
local function card(name) for _, b in ipairs(WFOWelcomeFrame.cards) do if b._shown ~= false and b.card.name == "FORGEVER_" .. name then return b end end end
local function click(b) b._scripts.OnClick(b, "LeftButton") end
local function off(name) local s = ADDON_STATE["FORGEVER_" .. name]; return s ~= nil and s.on == false end
-- (Familiers se décoche tout seul chez un guerrier : Modules.lua)
local function untouched() for n in pairs(ADDON_STATE) do if n ~= "FORGEVER_Familiers" then return false end end return true end
local function okText() return WFOWelcomeFrame.ok.text:GetText() end
local function tabs() local t = {}; for _, b in ipairs(WFOHubFrame.tabRow) do t[b.subject[1]] = true end return t end

for _, faction in ipairs({ "Horde", "Alliance" }) do
  PLAYER.faction = faction
  login(nil)
  check(faction .. " : bienvenue d'une nouvelle installation", shown() and WFOWelcomeFrame.title:GetText() == "Bienvenue dans FORGEVER", shown() and WFOWelcomeFrame.title:GetText())
  check("… une carte par module, sans Familiers pour un guerrier", card("Guilde") and card("HV") and not card("Familiers"))
  check("… l'essentiel choisi d'avance : il faudra recharger", okText() == "Recharger et appliquer", okText())
  click(WFOWelcomeFrame.all)
  check("… rien à recharger si on garde tout", okText() == "C'est parti", okText())
  click(card("HV")); click(card("JcJ")); click(card("Guilde"))
  check("… rien ne change avant le bouton", untouched() and WFO_DB.usageMode == nil and okText() == "Recharger et appliquer", okText())
  local before = RELOADS
  click(WFOWelcomeFrame.ok)
  check("… un seul rechargement pour trois cartes, sans autre question", RELOADS == before + 1 and LAST_ASK == nil and not shown())
  check("… les trois modules décochés, le choix enregistré", off("HV") and off("JcJ") and off("Guilde") and not off("Quetes") and WFO_DB.usageMode == "gear", WFO_DB.usageMode)
  local db = WFO_DB
  login(db, true)
  check("… après le rechargement : plus de fenêtre, ni réglages guidés", not shown() and not (ns._SetupGuideWindow() and ns._SetupGuideWindow()._shown))
  db.tourDone = true
  ns:ShowHub("home"); RunTimers()
  local t = tabs()
  check("… HV, PvP et Guilde ont quitté le menu", t.gear and t.dungeons and not t.auction and not t.pvp and not t.guild)
  check("… et les réglages PvP", ns.ConfortCatHasRows("jcj") == false)
  check("… le « + » est au bout du menu", WFOHubFrame.addTab and WFOHubFrame.addTab._shown == true)
  click(WFOHubFrame.addTab)
  check("« + » : tes fonctions, dans leur état", shown() and WFOWelcomeFrame.title:GetText() == "Tes fonctions" and okText() == "Terminer", okText())
  click(WFOWelcomeFrame.all)
  check("« Tout » : il faudra recharger", okText() == "Recharger et appliquer")
  before = RELOADS
  click(WFOWelcomeFrame.ok)
  check("… tout est recoché, en un rechargement", not off("HV") and not off("JcJ") and not off("Guilde") and WFO_DB.usageMode == "all" and RELOADS == before + 1)
  login(db, true); ns:ShowHub("home"); RunTimers()
  check("… tout est revenu, plus de « + »", tabs().auction and tabs().pvp and tabs().guild and ns.FeaturesLeft() == 0
    and not (WFOHubFrame.addTab and WFOHubFrame.addTab._shown), ns.FeaturesLeft())
end

-- Fermée sans choisir : tout reste, et elle ne revient pas
login(nil)
WFOWelcomeFrame:Hide()
check("fermée sans choisir : rien de coupé, ne revient pas", untouched() and WFO_DB.usageMode == "all", WFO_DB.usageMode)
-- Tout garder : pas de rechargement, un mot pour commencer
login(nil)
local n = RELOADS
click(WFOWelcomeFrame.all); click(WFOWelcomeFrame.ok)
check("« C'est parti » : pas de rechargement, un mot à l'écran", RELOADS == n and not shown() and tostring(SCREEN[#SCREEN]):find("C'est prêt", 1, true) ~= nil, SCREEN[#SCREEN])

-- Essentiel, sans rien toucher : Quêtes, Sacs et BiS ; ses autres personnages suivent, une seule fois
login(nil)
n = RELOADS
click(WFOWelcomeFrame.ok)
check("essentiel : trois modules gardés, les autres coupés pour tous ses personnages, un rechargement", RELOADS == n + 1 and WFO_DB.usageMode == "gear"
  and not off("Quetes") and not off("Sacs") and not off("Bis") and off("HV") and off("JcJ") and off("Guilde") and off("Rares") and off("Monstres") and off("HautsFaits") and off("Heritage"))
check("… HV : coupé sans nom de personnage", ADDON_STATE.FORGEVER_HV.char == nil)
local edb = WFO_DB
login(edb, true); edb.tourDone = true; ns:ShowHub("home"); RunTimers()
local et = tabs()
check("… menu : accueil, équipement, classe, PvE, métiers", et.home and et.gear and et.class and et.dungeons and et.crafts and not et.auction and not et.pvp and not et.guild)
check("… et le « + » pour le reste (7 à ajouter)", WFOHubFrame.addTab and WFOHubFrame.addTab._shown == true and ns.FeaturesLeft() == 7, ns.FeaturesLeft())
PLAYER.name = "Nouvelet"
login(edb) -- (personnage créé après : le jeu lui coche tout)
check("personnage créé ensuite : même choix", off("HV") and off("Guilde") and not off("Quetes") and ADDON_STATE.FORGEVER_HV.char == "Nouvelet")
ns.SetModuleEnabled("FORGEVER_HV", true)
login(edb, true)
check("… ce qu'il rallume reste allumé", not off("HV"))
ns:ShowWelcome(); click(WFOWelcomeFrame.all); click(WFOWelcomeFrame.ok)
check("… le choix suivant vaut pour les prochains personnages", next(edb.startOff) == nil)
PLAYER.name = "Drakotan"
PLAYER.class = "HUNTER"; login(nil); click(WFOWelcomeFrame.ok)
check("chasseur : ses familiers font partie de l'essentiel", not off("Familiers") and off("HV"))
PLAYER.class = "WARRIOR"

-- Guilde seulement, puis retour à un seul module
login(nil)
click(WFOWelcomeFrame.guild); click(WFOWelcomeFrame.ok)
check("« Guilde seulement » : le choix, sans décocher les modules", WFO_DB.usageMode == "guild" and untouched())
local db = WFO_DB
login(db, true); ns:ShowHub("guild"); RunTimers()
check("… pas de « + » chez qui ne veut que la guilde", not WFOHubFrame.addTab or WFOHubFrame.addTab._shown ~= true)
ns:ShowWelcome()
check("… la fenêtre le montre : la guilde seule allumée", shown() and okText() == "Terminer", okText())
click(card("Quetes")); click(WFOWelcomeFrame.ok)
check("… les quêtes ajoutées : le reste est vraiment coupé", WFO_DB.usageMode == "all" and not off("Quetes") and off("HV") and off("Sacs") and not off("Guilde"), WFO_DB.usageMode)

-- Un ancien joueur : rien ne s'ouvre, rien ne change ; page masquée mais module chargé : rien à recharger
login({ usageMode = "all", notesSeen = "3.15.2", hiddenPages = { ah = true }, setupGuideDue = true })
check("ancien joueur : rien ne s'ouvre ni ne se coupe, l'ancienne demande est oubliée", untouched() and not shown() and WFO_DB.setupGuideDue == nil)
ns:ShowWelcome()
check("page masquée : carte éteinte, rien à recharger", okText() == "Terminer", okText())
click(card("HV"))
check("… rallumée sans recharger", okText() == "Terminer", okText())
n = RELOADS
click(WFOWelcomeFrame.ok)
check("… la page revient tout de suite", RELOADS == n and ns.PageOn("ah") == true and not (WFO_DB.hiddenPages or {}).ah)

-- Chasseur : Familiers ; combat ; module absent ; bouton « + » coupé dans Réglages
PLAYER.class = "HUNTER"
login({ usageMode = "all" }); ns:ShowWelcome()
check("chasseur : la carte Familiers", card("Familiers") ~= nil)
WFOWelcomeFrame:Hide()
local real = InCombatLockdown
InCombatLockdown = function() return true end
SCREEN = {}; ns:ShowWelcome()
check("en combat : pas de fenêtre, un mot", not shown() and SCREEN[1] ~= nil)
InCombatLockdown = real
INSTALLED_ADDONS.FORGEVER_Rares = nil
ns:ShowWelcome(); check("module pas installé : pas de carte", not card("Rares")); WFOWelcomeFrame:Hide()
INSTALLED_ADDONS.FORGEVER_Rares = true
ns.SetModuleEnabled("FORGEVER_HV", false); ns:ShowHub("home"); RunTimers()
check("HV coupé : « + » là", WFOHubFrame.addTab and WFOHubFrame.addTab._shown == true)
ns:SetConfort("addTab", false); ns:ShowHub("home"); RunTimers()
check("… sauf si le joueur le retire", WFOHubFrame.addTab._shown ~= true)
-- Chaque module a sa carte
local seen = {}
for _, c in ipairs(ns._FEATURE_CARDS) do seen[c.name] = true end
for _, m in ipairs(FORGEVER_MODULES) do check("carte de " .. m, seen[m]) end

if fails > 0 then print("LUA ERROR " .. fails .. " échec(s)"); os.exit(1) end
print("TES FONCTIONS OK")
