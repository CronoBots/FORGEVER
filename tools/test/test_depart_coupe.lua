-- Départ d'un nouveau joueur : les boutons de la minicarte, le partage de sa fiche et les aides de ns.START_ON (accord
-- du 22/12/2026), tout le reste coupé ;
-- celui qui avait déjà l'addon garde ses réglages ; « Tout allumer » ; textes de réglages d'avant
dofile("tools/test/wowmock.lua")
NEW_PLAYER = true
ns = LoadAddon("FORGEVER")
local SAID = {}
local setText = MockFrame.SetText
MockFrame.SetText = function(self, t) SAID[#SAID + 1] = tostring(t); return setText(self, t) end
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
local fails = 0
local function check(label, ok, why) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why ~= nil) and (" · " .. tostring(why)) or "")); if not ok then fails = fails + 1 end end

-- Nouveau joueur
check("nouveau joueur : sauvegarde à jour, pas l'ancien départ", ns.db.optsV == 14 and ns.db.startOn == nil, ns.db.optsV)
check("rien de vendu ni réparé tout seul (anciennes reprises sautées)", ns.opts.sellJunk == false and ns.opts.autoRepair == false)
local START = {}
for _, k in ipairs(ns.START_ON) do START[k] = true end
local miss = {}
for _, k in ipairs(ns.START_ON) do if not ns.ConfortRow(k) or ns:Confort(k) ~= true then miss[#miss + 1] = k end end
check("les 25 aides conseillées : allumées d'office", #ns.START_ON == 25 and #miss == 0, table.concat(miss, " "))
for _, k in ipairs({ "sellJunk", "autoRepair", "autoEquip", "autoAccept", "autoTurnIn", "inviteOn", "mapShare", "guildBankShare",
    "recipesSay", "shareErrors", "bagView", "mmSquare", "infoBar", "threatBar", "moveWindows" }) do
  if START[k] or ns:Confort(k) == true then check("au choix du joueur : " .. k, false) end
end
local on = {}
-- (ahShare : rallumé pour tous le 25/12/2026, sur accord)
for _, k in ipairs(ns.ON_BEFORE_3_10) do if not START[k] and k ~= "ahShare" and ns.ConfortRow(k) and ns:Confort(k) == true then on[#on + 1] = k end end
check("les autres fonctions d'avant : coupées", #on == 0, table.concat(on, " "))
local nf = {}
for _, k in ipairs(ns.NEW_FEATURES) do if not START[k] and ns.ConfortRow(k) and ns:Confort(k) == true then nf[#nf + 1] = k end end
check("les autres nouveautés : coupées", #nf == 0, table.concat(nf, " "))
check("boutons de la minicarte et partage de la fiche : allumés", ns:Confort("minimapPerso") == true and ns.opts.minimap == true
  and ns.opts.minimapGuild == true and ns.opts.recordShare == true and ns:Confort("recordShare") == true)
-- Garde-fou : une fonction ajoutée plus tard doit partir coupée (sauf une sous-option, qui suit sa fonction, ou un
-- réglage du jeu)
local ALLOWED = { minimapPerso = true, minimapGuilde = true, minimapGuildeSeule = true, recordShare = true,
  ["module:perso"] = true, ["module:guild"] = true, manaAdjust = true, -- (calcul du score, rien à l'écran)
  scoreEffects = true, -- (calcul de la note : l'effet chiffré d'un objet compte ; accord du 24/12/2026, se coupe)
  tipOnePrice = true, -- (la ligne de prix du jeu remplacée par la nôtre : accord du 31/12/2026, se coupe)
  tabIcons = true, -- (portrait et icône de classe dans le menu : demandés le 01/01/2027, se coupent)
  homeLife = true, homePet = true, -- (l'accueil seulement : maquette validée le 01/01/2027, se coupent)
  goals = true, goalsWish = true, goalsLog = true, goalsSound = true, goalsHeritage = true, goalsPets = true, -- (objectifs suivis comme des quêtes : demandés le 31/12/2026 ; à l'écran dès qu'on suit quelque chose — à la première connexion, cinq pièces de la liste de souhaits au plus sont suivies d'office, dit dans les notes)
  rareFaces = true, -- (cibler un rare tout près : « oui, pour tous », 01/01/2027)
  questFaces = true, -- (visage des monstres de tes quêtes : « activé par défaut, seulement la zone en cours », demandé le 01/01/2027)
  cdNumbers = true, -- (décompte sur les recharges : allumé pour tous, accord du 01/01/2027, se coupe)
  arrowFlight = true, -- (point où descendre sur la carte des vols : demandé le 01/01/2027 ; rien tant que la flèche est coupée)
  arrowPathMini = true, -- (chemin sur la minicarte : demandé le 31/12/2026 ; rien tant que la flèche est coupée)
  bagBankToo = true, -- (les repères des sacs aussi dans la banque : rien tant qu'ils sont coupés)
  ahShare = true, ahShareWorld = true, -- (prix de l'hôtel des ventes partagés avec la guilde et avec tous les joueurs : accord du 25/12/2026, se coupent)
  settingsPreview = true, -- (aperçu au survol d'un réglage, dans la fenêtre des réglages seulement ; demandé le 25/12/2026)
  worldRank = true, -- (classement de tous les joueurs : records et rang JcJ partagés ; décidé le 23/12/2026, se coupe)
  dataCheck = true, -- (comparer avec le jeu : silencieux, rien d'envoyé ; accord du 22/12/2026)
  cohabFirst = true, -- (la page Cohabitation proposée une fois par addon en doublon, à l'ouverture de la fenêtre par le joueur ; lot du 30/12/2026)
  pvpRankIcon = true, -- (insigne de rang près de la minicarte : demandé par le joueur le 31/12/2026 ; rien tant que le jeu ne donne pas de points de rang)
  buffAsk = true, -- (buffs des autres joueurs : demandé par le joueur le 30/12/2026, sous « Rappel de tes buffs » ; rien sans groupe ni instance)
  safeStop = true, -- (une aide en panne s'arrête seule après cinq erreurs : une protection, rien de plus à l'écran ; lot du 30/12/2026)
  findNear = true, -- (la recherche de la grande fenêtre pardonne une faute de frappe : rien de plus à l'écran, lot du 30/12/2026)
  addTab = true, -- (le « + » du menu : dans la grande fenêtre, seulement s'il reste une fonction à ajouter ; 02/01/2027)
  hubHistory = true, hubPins = true, hubRecent = true, itemCompare = true, -- (boutons dans la grande fenêtre seulement, demandés le 22/12/2026)
  deLearn = true, -- (apprendre de ses désenchantements : silencieux, rien d'envoyé, rien de plus à l'écran ; accord du 24/12/2026)
  hubMotion = true, -- (allure de la grande fenêtre, demandée le 22/12/2026 : rien de plus à l'écran)
  mailIconSales = true, -- (tes ventes dans l'infobulle de la lettre du jeu : « on pour tout le monde », demandé le 29/12/2026)
  -- (01/01/2027, réglages passés en revue : ce qui agissait déjà sans interrupteur, ou caché sous une autre aide. Rien de
  -- neuf à l'écran : chacun peut maintenant se couper)
  tipPrices = true, tipCraft = true, wishTip = true, wishAlert = true, markSigns = true, bossShare = true, instanceLimit = true, accessShare = true, -- (accès dits au groupe : ne marche que si les autres répondent, rien à l'écran)
 
  petSound = true, bagsLowOnly = true, bagsAH = true, bagsUse = true,
  discoverTips = true } -- (proposer une aide au bon moment, une fois : rien n'est allumé sans clic ; demandé le 19/12/2026)
local extra = {}
for _, g in ipairs(ns.CONFORT_ROWS) do
  for _, r in ipairs(g.rows) do
    if r.key and not r.parent and not r.cvar and r.kind ~= "action" and r.kind ~= "choice" and r.key:sub(1, 5) ~= "page:"
        and not ALLOWED[r.key] and not START[r.key] and ns:Confort(r.key) == true then
      extra[#extra + 1] = r.key
    end
  end
end
check("aucune autre fonction allumée au départ", #extra == 0, table.concat(extra, " "))
check("« Réglages de départ » : les 25 aides reviennent, le reste coupé", select(2, ns.ConfortDefault(ns.ConfortRow("mapFog"))) == false
  and select(2, ns.ConfortDefault(ns.ConfortRow("tooltip"))) == true and select(2, ns.ConfortDefault(ns.ConfortRow("bossDrops"))) == true)
check("chacune se coupe, et le reste après une reconnexion", (function()
  ns:SetConfort("bossDrops", false); ns:SetConfort("tooltip", false); ns:InitDB()
  local ok = ns:Confort("bossDrops") == false and ns:Confort("tooltip") == false
  ns:SetConfort("bossDrops", true); ns:SetConfort("tooltip", true)
  return ok and ns.db.frozen310.bossDrops == nil
end)())
check("texte des réglages : les 25 aides y sont écrites", ns.SettingsText():find("c.bossDrops=b1", 1, true) and ns.SettingsText():find("o.tooltip=b1", 1, true))
check("la bienvenue le dit", (function()
  for _, t in ipairs(SAID) do if t:find("aides discrètes sont déjà allumées", 1, true) then return true end end
end)())

-- « Tout allumer » : les nouveautés (avec la fonction dont elles dépendent), puis les fonctions conseillées
-- (celles que les notes de la version nomment, chacune vraiment allumée ; sans notes, la liste d'avant)
ns.ConfortRow("newFeatures").run()
local still = {}
for _, k in ipairs(ns._NewKeys()) do if not ns:ConfortOn(k) then still[#still + 1] = k end end
check("nouveautés nommées par les notes : toutes allumées", #ns._NewKeys() > 0 and #still == 0, table.concat(still, " "))
local NOTES = ns.UPDATE_NOTES
ns.UPDATE_NOTES = {}
ns.ConfortRow("newFeatures").run()
ns.UPDATE_NOTES = NOTES
check("nouveautés allumées, avec la fonction dont elles dépendent", ns:ConfortOn("questShareSync") == true and ns:Confort("questShare") == true
  and ns:Confort("bagIlvl") == true)
ns:SetConfort("quickLoot", false)
ns.ConfortRow("suggestedAll").run()
local off = {}
for _, k in ipairs(ns.ON_BEFORE_3_10) do if ns.ConfortRow(k) and ns:Confort(k) ~= true then off[#off + 1] = k end end
check("fonctions conseillées : toutes allumées", #off == 0 and ns.opts.tooltip == true and ns:Confort("mapFog") == true, table.concat(off, " "))
check("chacune se coupe ensuite à part", ns:SetConfort("mapFog", false) and ns:Confort("mapFog") == false and ns:Confort("mapLandmarks") == true)

-- Nouveau joueur en « Guilde seulement », puis retour à « Tout » : ses aides reviennent
ReloadUI = function() end
WFO_DB = {}; ns:InitDB()
ns:SetUsageMode("guild")
check("nouveau joueur, guilde seulement : pas d'infobulle", ns.opts.tooltip == false and ns.opts.ahTab == false)
check("… ni aucune des autres aides", (function() for _, k in ipairs(ns.START_ON) do if k ~= "updateNotes" and ns:Confort(k) == true then return false end end return true end)())
ns:SetUsageMode("all")
check("… de retour à tout : ses aides, et rien d'autre", ns.opts.tooltip == true and ns.opts.ahTab == true and ns:Confort("bossDrops") == true and ns:Confort("durability") == true and ns.opts.sellJunk == false)
-- Joueur arrivé avec la 3.10 ou la 3.11 : rien ne s'allume tout seul
WFO_DB = { optsV = 14, opts = { tooltip = false }, confort = {} }
ns:InitDB()
local moved = {}
for _, k in ipairs(ns.START_ON) do if ns:Confort(k) == true then moved[#moved + 1] = k end end
check("déjà joueur en 3.11 : ses réglages ne bougent pas", #moved == 0 and ns.db.startNew == nil, table.concat(moved, " "))

-- Joueur qui avait l'addon (3.9.10) : ce qu'il avait reste, ce qu'il avait coupé aussi
WFO_DB = { optsV = 10, opts = { sellJunk = false, tooltip = true }, confort = { quickLoot = false } }
ns:InitDB()
check("ancien joueur : ce qui était allumé le reste", ns.opts.tooltip == true and ns.opts.bossAlert == true
  and ns:Confort("mapFog") == true and ns:Confort("arrow") == true and ns:Confort("restock") == true)
check("… et ce qu'il avait coupé reste coupé", ns.opts.sellJunk == false and ns:Confort("quickLoot") == false)
check("… les nouveautés restent coupées", ns:Confort("bagIlvl") == false and ns:Confort("groupFinder") == false)
check("… « Réglages de départ » : son ancien départ", select(2, ns.ConfortDefault(ns.ConfortRow("mapFog"))) == true
  and select(2, ns.ConfortDefault(ns.ConfortRow("tooltip"))) == true and select(2, ns.ConfortDefault(ns.ConfortRow("bagIlvl"))) == false)
check("… une seule fois : couper ensuite tient", (function()
  ns:SetConfort("mapFog", false); ns:InitDB(); return ns:Confort("mapFog") == false and ns.db.optsV == 14 and ns.db.startOn == true end)())
-- Ancien joueur qui avait OneForAll : ses choix là-bas passent encore devant ce qui a été gardé allumé
WFO_DB = { optsV = 10, opts = {} }
ns:InitDB()
check("gardé allumé : noté comme pas choisi", ns.db.frozen310 and ns.db.frozen310.cameraZoom == true and ns.db.frozen310.quickLoot == true)
ns:SetConfort("quickLoot", false)
check("changé par le joueur : devient son choix", ns.db.frozen310.quickLoot == nil and ns:Confort("quickLoot") == false)
-- Très ancien joueur : les reprises des anciennes versions passent encore (thème, vente des objets gris)
WFO_DB = { optsV = 1, opts = {} }
ns:InitDB()
check("très ancien joueur : anciennes reprises gardées", ns.db.skin == "polar" and ns.opts.sellJunk == true and ns.db.optsV == 14)
-- Changer d'utilisation : en revenant de « Guilde seulement », l'ancien joueur retrouve ses infobulles
ReloadUI = function() end
ns:SetUsageMode("guild")
check("guilde seulement : infobulles coupées", ns.opts.tooltip == false)
ns:SetUsageMode("all")
check("retour à tout : l'ancien joueur les retrouve", ns.opts.tooltip == true)

-- Textes de réglages : « FORGEVER2 » maintenant ; un texte d'avant garde le départ de l'ami
local text = ns.SettingsText()
check("texte des réglages : FORGEVER2", text:sub(1, 10) == "FORGEVER2;", text:sub(1, 12))
local old = ns.ParseSettings("FORGEVER1;c.quickLoot=b0")
check("texte d'avant : reconnu, un réglage", old and #old == 1 and old.before310 == true)
ns.ApplySettings(old)
check("… ce qu'il ne dit pas était allumé chez l'ami", ns:Confort("quickLoot") == false and ns:Confort("mapFog") == true and ns.opts.tooltip == true)
ns.ApplySettings(ns.ParseSettings("FORGEVER2;"))
check("texte d'aujourd'hui vide : tout coupé", ns:Confort("mapFog") == false and ns.opts.tooltip == false and ns.opts.recordShare == true)

if fails > 0 then print(fails .. " ÉCHEC(S)") else print("DÉPART COUPÉ OK") end
