-- Reprise des données de l'ancien addon (ImportOneForAll.lua) : chaque donnée de OneForAll arrive là où FORGEVER la lit,
-- rien de ce que FORGEVER a déjà n'est remplacé, une seule fois, un seul message à l'écran, et rien sans OneForAll.
-- Toutes les valeurs sont inventées.
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan", surname = "Testeur" }
local ME = "Drakotan Testeur-Hurlesang"
local T = os.time()
local fails = 0
local function check(label, ok, why) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why ~= nil) and (" · " .. tostring(why)) or "")); if not ok then fails = fails + 1 end end
local ERRORS = {}
geterrorhandler = function() return function(e) ERRORS[#ERRORS + 1] = tostring(e) end end
UnitExists = function() return false end
-- Réglages du jeu : l'ancien addon a déjà allumé les étincelles et reculé la caméra
local CV = { outlineModeShowLootEffectWhenDisabled = "1", cameraDistanceMaxZoomFactor = "4" }
C_CVar = C_CVar or {}
C_CVar.GetCVar = function(k) return CV[k] end
C_CVar.SetCVar = function(k, v) CV[k] = tostring(v); return true end

-- Grimoire du chasseur (rappels de buffs) et noms des sorts
SPELLS = { [19506] = { "Aura de précision" }, [13165] = { "Aspect du faucon" }, [99999] = { "Sort maison" } }
C_Spell = { GetSpellName = function(id) return SPELLS[id] and SPELLS[id][1] end, GetSpellSubtext = function() return nil end, GetSpellTexture = function() return 1 end }
BOOK = { 19506, 13165, 99999 }
Enum = Enum or {}
Enum.SpellBookSpellBank = { Player = 0, Pet = 1 }
C_SpellBook = { GetNumSpellBookSkillLines = function() return 1 end, GetSpellBookSkillLineInfo = function() return { itemIndexOffset = 0, numSpellBookItems = #BOOK } end,
  GetSpellBookItemInfo = function(i, bank) local id = bank ~= 1 and BOOK[i]; return id and { name = SPELLS[id][1], spellID = id } or nil end,
  HasPetSpells = function() return 0 end, IsSpellKnown = function() return false end }

-- Arbres de talents du jeu : nœud = 1000 × classe + numéro du talent ; le jeu donne le sort de chaque nœud
-- Ta classe (chasseur) : ta configuration 77 ; une autre classe : seulement dans l'aperçu d'arbre, une fois préparé
local VIEWED, VIEWS = nil, {}
Constants = Constants or {}
Constants.TraitConsts = { VIEW_TRAIT_CONFIG_ID = -3 }
GetSpecializationInfoForClassID = function(cls, i) return cls * 100 + i end
C_ClassTalents = { GetActiveConfigID = function() return 77 end,
  InitializeViewLoadout = function(spec, level) VIEWED = math.floor(spec / 100); VIEWS[#VIEWS + 1] = VIEWED end,
  ViewLoadout = function() return true end }
C_Traits = {
  GetNodeInfo = function(config, node)
    local cls = math.floor(node / 1000)
    if (config == 77 and cls == 3) or (config == -3 and cls == VIEWED) then return { ID = node, entryIDs = { node + 100000 } } end
  end,
  GetEntryInfo = function(_, entry) return { definitionID = entry + 100000 } end,
  GetDefinitionInfo = function(def)
    local node = def - 200000
    local cls, code = math.floor(node / 1000), node % 1000
    for _, d in pairs(WFO_NS.TALENT_CLASSES) do if d.id == cls then local r = d.t[code]; return r and { spellID = r[5] } or nil end end
  end,
}
local function node(cls, code) return cls * 1000 + code end

-- Sauvegarde de FORGEVER avant la reprise : ce qui y est déjà doit rester tel quel
WFO_DB = { optsV = 11, -- (joueur arrivé après la 3.10 : tout coupé au départ)
  confortChar = { [ME] = {
    never = { [1002] = true }, buffs = { [13165] = 30 }, petLearned = { [17254] = true }, petFamilies = { Wolf = "Ancien" },
    vols = { known = { [25] = true }, seen = {} },
    runs = { { zid = 1581, at = T - 20000, d = 800, full = true, boss = 5, xp = 0, gold = 0, deaths = 0 } }, runBest = { [1581] = 800 },
  } },
  gearSets = { [ME] = { ["n:Pêche"] = { s = { [16] = "item:6256" }, t = 1 } } },
  weightProfiles = { Tank = { w = { STA = 9 }, class = "WARRIOR", t = 1 } },
  reals = { gives = { [3333] = 1 }, none = {}, costs = { [5002] = 25 }, days = {} },
  syncVendor = { [4540] = "20~~" },
  confortVols = { t = { ["80>77"] = 88 }, k = 1, v = 2 },
  confortBar = { keep = { Ancien = true } },
  chars = { ["Vieux-Hurlesang"] = { class = "WARRIOR", level = 58, t = 5 } },
  crafts = { [5997] = { n = "Fiole", p = "Alchimie", m = 1, r = { [1] = 1 }, t = T, by = { ["Vieux-Hurlesang"] = true } } },
  talentPlanner = { WARRIOR = { cur = 1, [1] = { order = { 1 } } } },
}

-- OneForAll : un champ de chaque sorte
OneForAllDB = {
  profiles = { Default = { qol = { autoRepair = true } }, Raid = { qol = { autoRepair = false, sellJunk = true, infoBarPinned = true } }, [5] = { qol = {} } },
  versionNotice = nil, newsPopup = false, profileReceive = true,
  guildGames = { stats = { ["Drakotan Testeur-Hurlesang"] = { deathroll = { w = 3, l = 2, d = 0, gw = 500 }, ttt = { w = 1, l = 0, d = 1 } },
    ["Autre-Hurlesang"] = { highlow = { w = 9 } } }, pos = { "TOPLEFT", "BOTTOMLEFT", 120, 640 } },
  ahScan = { ["Hurlesang-Horde"] = { t = T - 3600, fixed = { [2589] = 15, [2592] = 120 }, var = { ["item:1:2"] = 5 } } },
  dungeonBrowse = { collapsed = { ["10"] = true, r40 = true }, hiddenBrackets = { ["50"] = true } }, collapsedSets = { l45 = true, bizarre = true },
  bossInfo = { [99901] = { level = 33, ctype = "Humanoïde", displayID = 5 }, [639] = { level = 1 } }, questPrepPos = { "TOP", "TOP", 10, -20 },
  merchantLimited = { [2320] = true, [2321] = "u" }, trainerFees = { Alchemy = { [2330] = 50 } }, craftMode = { [2840] = "craft", [2841] = "buy" },
  skillUp = { target = { Alchemy = 225, Bizarre = 10 }, skip = { Alchemy = { [7183] = true } }, noAlts = true, noOwn = true, profitFilter = { minS = 45 }, vendor = false },
  craftNoAlts = true, recipeShowOffline = true, recipeKnowFilter = "both", minimapAngle = 95, window = { scale = 0.85, alpha = 0.83 }, language = "enUS",
  qol = { infoBarItems = { "gold", "clock", "#pin", "profcd", "inconnu", "blz:spellbook" }, infoBarEdge = "BOTTOM", infoBarColor = { r = 0.17, g = 0.05, b = 0.05 }, autoRepair = true, sellJunk = false, lootFeed = true, mmHide = true, guildMap = false, windowPos = { MerchantFrame = { 100, 600 } }, windowScale = { MerchantFrame = 1.2 }, lootFeedPos = { 300, 40 },
    buffPopupPos = { 500, 700 }, flightPos = { 960, 900 }, nodeGlowCVars = { SoftTargetInteract = "0", SoftTargetInteractRange = false }, cameraZoom = true, cameraOrig = "1.9", bagSlots = true, mapFade = true, questSparkles = true, chatFont = 16, bagsNever = { [1003] = true }, bagsIgnore = { [1004] = true },
    lowRankKeep = { [1005] = true }, mmKeep = { LibDBIcon10_Foo = true }, mmOrder = { "LibDBIcon10_Bar", "LibDBIcon10_Foo" } },
  petAlertIgnore = { Cower = true, Growl = true },
  chars = {
    ["Player-1-MOI"] = { name = "Drakotan", full = "Drakotan Testeur", realm = "Hurlesang", class = "HUNTER", lv = 60, bank = { [2589] = 20 }, bankAt = T - 100,
      wish = { [252605] = true } },
    ["Player-1-ALT"] = { name = "Orizine", full = "Orizine Taal", realm = "Hurlesang", class = "MAGE", lv = 42, xp = 100, xpMax = 1000, rested = 50,
      resting = true, zone = "Orgrimmar", seen = T - 86400, faction = "Horde", gear = { [1] = "item:1234:0:0" },
      rep = { { n = "Orgrimmar", id = 76, st = 6, v = 100, m = 1000 } }, bags = { [2589] = 5 }, bank = { [4306] = 40 }, bankAt = T - 90000,
      wish = { [19019] = true } },
    ["Player-1-OLD"] = { name = "Vieux", realm = "Hurlesang", class = "WARRIOR", lv = 60, wish = { [18832] = true }, zone = "Stratholme", seen = T - 500,
      bank = { [14047] = 10 }, bankAt = T - 600, profs = { { "Mining", 300, 300 }, { "Blacksmithing", 290, 300 } } },
    ["Player-1-BAD"] = "pas une table",
  },
  infoGold = { ["Player-1-ALT"] = { 123456, "MAGE", name = "Orizine" } },
  whoHidden = { ["Player-1-OLD"] = "perm" },
  profCdOff = { transmute = true, [19566] = true, [1234] = true },
  profCD = {
    ["Player-1-ALT"] = { cds = { transmute = T + 3600, [18560] = T - 10, [19566] = T + 7200, [11479] = T + 100 }, name = "Orizine", realm = "Hurlesang",
      names = { transmute = 17187 } },
    ["Player-1-SANS"] = { cds = { transmute = T + 50 }, name = "Sansarc", realm = "Hurlesang", names = { transmute = 17559 } },
  },
  altRecipes = { ["Player-1-ALT"] = { name = "Orizine", realm = "Hurlesang", Alchemy = { [17187] = true, [7183] = true }, Bogus = { [1] = true } },
    ["Player-1-MOI"] = { name = "Drakotan", Alchemy = { [7837] = true } } },
  talentPlans = { [3] = { ranks = { [node(3, 1)] = 5, [node(3, 4)] = 2 }, entries = {}, order = { node(3, 1), node(3, 1), node(3, 1), node(3, 1), node(3, 1), node(3, 4), node(3, 4) } },
    [1] = { ranks = { [node(1, 1)] = 3 }, entries = {} } },
  talentPresets = { [3] = {
    { ranks = { [node(3, 1)] = 5, [node(3, 4)] = 2 }, entries = {}, order = { node(3, 1), node(3, 1), node(3, 1), node(3, 1), node(3, 1), node(3, 4), node(3, 4) } },
    { ranks = { [node(3, 4)] = 1, [node(3, 2)] = 5 }, entries = {} } } }, -- (ancienne forme : sans ordre)
  flightTimes = { ["Cabestan, Tarides>La Croisée, Tarides"] = 61.27, ["Cabestan, Tarides>Camp Taurajo, Tarides"] = 99, ["Inconnu, Nulle part>Cabestan, Tarides"] = 50 },
  merchantPrices = { [159] = 25, [4540] = 30 },
  reals = { bosses = { [1111] = 2, [2222] = 0, [3333] = 5 }, costs = { [5001] = 10, [5002] = 20 } },
  recipeFavorites = { Alchemy = { [7183] = true } },
  craftList = { { "Alchemy", s = 7837, n = 5 }, { "Alchemy", s = 7183, n = 10 }, "bizarre" },
  favorCalcWant = 900, favorCalcNoOwn = true,
}
local TAXI_MAP, TAXI_FEW -- (cartes des maîtres de vol : choisies plus bas, d'après les données de FORGEVER)
OneForAllCharDB = {
  profile = "Raid", chatFontOrig = { [1] = 13, [3] = 15 },
  skillUpPrep = { Alchemy = { [3371] = "buy" } },
  restock = { [2455] = 5 },
  junkList = { [1001] = true, [1002] = true },
  wishlist = { [5555] = true },
  buffReminders = { ["Aura de précision"] = 120, ["Aspect du faucon"] = 300, ["Sort maison"] = 60, ["Huile de sorcier@mh"] = 30, ["Élixir de force"] = 45, Bizarre = "x" },
  buffWhere = { ["Aura de précision"] = 6, ["Aspect du faucon"] = 15, ["Huile de sorcier@mh"] = 4 },
  buffSpecs = { ["Aura de précision"] = 1, ["Aspect du faucon"] = 7 },
  buffIDs = { ["Aura de précision"] = 19506, ["Aspect du faucon"] = 13165, ["Sort maison"] = 99999, ["Huile de sorcier@mh"] = "i3829", ["Élixir de force"] = "i2454" },
  gearSets = { { name = "Résistance feu", icon = "Interface\\Icons\\Spell_Fire_Fire", items = { [1] = "item:1234:0:0", [5] = "item:5678", [4] = "item:99", [6] = false } },
    { name = "Pêche", items = { [16] = "item:7777" } }, { name = "Vide", items = {} }, "bizarre",
    { name = "Précision", specs = { s2 = true }, items = { [1] = "item:4444" } } },
  gearSpec = "custom", gvOther = { s1 = true },
  gearProfiles = { { name = "Esquive", w = { dodge = 24, sta = 1.5, sp = 0.5, shit = 3, hit = 5, dpsmelee = 3, speed = 9 } }, { name = "Actif" }, { name = "Tank", w = { sta = 1 } } },
  gearProfile = 2, gearCustom = { agi = 2, crit = 20 },
  runs = {
    { key = "deadmines", t0 = T - 5000, ts = T - 4990, clk = true, t1 = T - 4000, done = true, kills = { ["Edwin VanCleef"] = 950, ["Inconnu"] = 10 },
      xp = 1200, gold = 345, deaths = 1, loot = { 10399 }, items = { [10399] = 1, [2589] = 4 }, mates = "Ami,Copain", rolls = { { id = 10399, winner = "Ami", link = "|Hitem:10399|h[Bottes]|h", p = { { n = "Ami", c = "MAGE", k = "need", r = 87 }, { n = "Moi", k = "greed", r = 42 }, { n = "Copain", k = "pass" } } } } },
    { key = "strat", t0 = T - 9000, t1 = T - 8000, done = true, kills = { ["Baron Rivendare"] = 900, ["Ramstein the Gorger"] = 500 } },
    { key = "sfk", t0 = T - 100, open = true, kills = { ["Arugal"] = 5 } },
    { key = "inconnu", t0 = T - 300, t1 = T - 200, kills = { X = 1 } },
    { key = "deadmines", t0 = T - 20000 + 60, t1 = T - 19000, done = true, kills = { ["Edwin VanCleef"] = 700 } },
    "bizarre",
  },
  taxi = { known = {}, seen = { [1] = true } },
  manualDone = { [203755] = true },
  petAbilities = { Bite = { [1] = true, [3] = true }, Inconnue = { [1] = true }, Growl = { [2] = true } },
  demonKnown = { [7799] = true, [6358] = true },
  attuneItems = { [12382] = true, [99999] = true },
  stablePets = { { name = "Griffou", family = "Cat" }, { name = "Loupiot", family = "Wolf" }, { name = "X", family = "Licorne" } },
  reals = { got = { [1111] = 2 }, reset = os.time() + 3600 },
  questPrepSkip = { deadmines = { [214] = true } },
  cheapMax = 7, cheapGold = true,
}
local oldGUID = UnitGUID
UnitGUID = function(u) if u == "player" then return "Player-1-MOI" end return oldGUID(u) end
local OFA = true
C_AddOns = C_AddOns or {}
local oldLoaded = C_AddOns.IsAddOnLoaded
C_AddOns.IsAddOnLoaded = function(n) if n == "OneForAll" then return OFA end return oldLoaded and oldLoaded(n) end

ns = LoadAddon("FORGEVER")
-- Maîtres de vol : une carte où ton camp en a plusieurs, apprise en entier ; une autre où il en manque
do
  local per = {}
  for _, v in ipairs(ns.LIEUX.vols) do if v[5]:find("H", 1, true) and not v[9] then per[v[2]] = (per[v[2]] or 0) + 1 end end
  TAXI_MAP = 1413
  for map, n in pairs(per) do if map ~= TAXI_MAP and n >= 2 and (not TAXI_FEW or map < TAXI_FEW) then TAXI_FEW = map end end
  for i = 1, per[TAXI_MAP] do OneForAllCharDB.taxi.known[TAXI_MAP .. ":Maître " .. i] = true end
  OneForAllCharDB.taxi.known[TAXI_FEW .. ":Maître seul"] = true
end
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
check("clé du personnage au nom complet", ns.charKey == ME, ns.charKey)
check("aucune erreur pendant la reprise", #ERRORS == 0, ERRORS[1])
local c = ns.ConfortChar()
check("marques de reprise posées (compte et personnage)", ns.db.ofaImport and ns.db.ofaImport.alts and c.ofaImport and c.ofaImport.runs)

-- Un seul message, à l'écran
local msgs = {}
for _, m in ipairs(SCREEN) do if m:find("courses de donjon", 1, true) then msgs[#msgs + 1] = m end end
check("un seul message de reprise à l'écran", #msgs == 1, #msgs)
local all = 0
for _, m in ipairs(SCREEN) do if m:find("ton ancien addon", 1, true) then all = all + 1 end end
check("réapprovisionnement (reprise de Confort.lua) dans ce même message", all == 1 and msgs[1] and msgs[1]:find("5×", 1, true), msgs[1])
check("le message ne nomme pas l'autre addon", msgs[1] and msgs[1]:find("ton ancien addon", 1, true) and not msgs[1]:find("OneForAll", 1, true), msgs[1])
check("rien dans la discussion", #CHAT == 0, CHAT[1])

-- Réglages : seulement ceux allumés là-bas
check("réglage allumé là-bas : réparer", ns.opts.autoRepair == true and ns:ConfortOn("autoRepair"))
check("réglage allumé là-bas : objets reçus à l'écran", ns.opts.lootToast == true)
check("réglage éteint là-bas : reste éteint", ns.opts.sellJunk == false)
check("réglage jamais touché là-bas : sa valeur de départ là-bas (allumé)", ns.opts.ahTab == true and ns.opts.tooltip == true)
check("valeur des objets là-bas : aussi les flèches des sacs, des récompenses et des autres spés", ns.opts.bagArrows == true and ns.opts.questReward == true and ns.opts.setArrows == true)
check("fenêtre de ses donjons (allumée au départ là-bas) : fenêtre du donjon", ns.opts.dungeonWindow == true)
check("carte de guilde coupée là-bas : ni membres ni position", ns.opts.mapPins ~= true and ns.opts.mapShare ~= true)
check("bouton caché sur la minicarte là-bas : caché ici", ns.opts.minimap == false)
check("caméra : la valeur du jeu d'avant l'ancien addon est gardée", ns.db.cameraOld == "1.9", ns.db.cameraOld)
check("étincelles : couper l'option rendra « 0 »", ns.db.confortSpark == "0", ns.db.confortSpark)
check("places libres du sac et carte transparente : les réglages du jeu allumés", CV.displayFreeBagSlots == "1" and CV.mapFade == "1", tostring(CV.displayFreeBagSlots) .. tostring(CV.mapFade))
check("rappels d'huile et d'élixirs : le clic les utilise, et partout comme là-bas", ns:Confort("buffItems") == true and ns:Confort("buffInst") == false)
check("taille du texte : celle du jeu d'avant l'ancien addon", c.chatFont and c.chatFont[1] == 13 and c.chatFont[3] == 15, c.chatFont and c.chatFont[1])
local cw = ns.db.confortWin or { pos = {}, scale = {} }
check("fenêtres du jeu déplacées et agrandies : même place, même taille", cw.pos.MerchantFrame and cw.pos.MerchantFrame[1] == 120 and cw.pos.MerchantFrame[2] == 720 and cw.scale.MerchantFrame == 1.2, cw.pos.MerchantFrame and cw.pos.MerchantFrame[1])
check("objets reçus, cartes des buffs, minuteur de vol : à leur place", ns.db.lootToastPos and ns.db.lootToastPos[1] == 170 and ns.db.buffCards and ns.db.buffCards.x == 500 and ns.db.confortPos.vol and ns.db.confortPos.vol[3] == 960)
check("bouton de la minicarte à la place du sien, fenêtre à sa taille", ns.db.minimap.angle == 95 and ns.db.hubScale == 0.85, ns.db.minimap.angle)
check("opacité de la fenêtre : la plus proche (85 %)", ns:Confort("hubAlpha") == 85, ns:Confort("hubAlpha"))
check("filtre des recettes (toi ou ta guilde) : le même des deux côtés", ns.db.craftBook.perso.filter == "mineguild" and ns.db.craftBook.guild.filter == "mineguild" and ns.db.craftBook.perso.v == 2)
check("langue choisie là-bas (anglais sur un jeu français)", ns.db.lang == "en", ns.db.lang)
local vm, vi = ns.db.charMore["Vieux-Hurlesang"], ns.db.inv["Vieux-Hurlesang"]
check("personnage déjà connu : son détail, ses métiers et sa banque, s'ils manquaient", vm and vm.zone == "Stratholme" and vm.profs and vm.profs[1].n == "Mining" and vm.profs[2].r == 290
  and vi and vi.bank and vi.bank[14047] == 10 and ns.db.chars["Vieux-Hurlesang"].t == 5, vm and vm.zone)
local vc = ns.db.confortChar["Vieux-Hurlesang"] or {}
check("listes du compte : aussi pour tes autres personnages", vc.never and vc.never[1003] and vc.bagsNoOpen and vc.bagsNoOpen[1004] and vc.keepRank and vc.keepRank[1005])

-- Listes d'objets
check("à vendre repris", ns.ConfortIsJunk(1001))
check("objet déjà « à garder » ici : n'est pas mis à vendre", ns.ConfortIsKept(1002) and not ns.ConfortIsJunk(1002))
check("« ne jamais proposer » → à garder", ns.ConfortIsKept(1003))
check("butin qui n'ouvre pas les sacs pleins", (c.bagsNoOpen or {})[1004] == true)
check("rang de sort gardé", (c.keepRank or {})[1005] == true)
check("ancienne liste de souhaits du personnage", ns:Wishlist()[5555] == true)

-- Rappels de buffs
check("buff reconnu : délai repris", c.buffs[19506] == 120, c.buffs[19506])
check("délai déjà choisi ici : gardé", c.buffs[13165] == 30, c.buffs[13165])
check("sort que FORGEVER ne propose pas : ajouté", c.buffsExtra[99999] == true and c.buffs.x99999 == 60)
FireEvent("SPELLS_CHANGED")
local hasExtra = false
for _, e in ipairs(ns._BuffEntries()) do if e.key == "x99999" then hasExtra = true end end
check("… et FORGEVER le surveille", hasExtra)
check("huile sur l'arme principale", c.buffs.main == 30 and c.buffPick.main == 3829)
check("élixir : sa famille", c.buffs["e:STR"] == 30 and c.buffPick["e:STR"] == 2454)
check("buff : lieux repris (donjon et raid)", c.buffWhere[19506] == 6, c.buffWhere[19506])
check("buff rappelé partout : rien à garder", c.buffWhere[13165] == nil)
check("huile : seulement en raid", c.buffWhere.main == 4, c.buffWhere.main)
check("buff : spé reprise", c.buffSpecs[19506] == 1, c.buffSpecs[19506])
check("toutes les spés : rien à garder", c.buffSpecs[13165] == nil)
check("plan : stock limité et prix du maître", ns.db.vendorLimited[2320] == true and ns.db.vendorLimited[2321] == "u" and ns.db.trainerCost[2330] == 50)
check("plan : intermédiaire à fabriquer soi-même", ns.db.craftListMake[2840] == true and ns.db.craftListMake[2841] == nil)
check("plan : sans tes autres personnages", ns:Confort("planAlts") == false)
check("plan : tes propres composants comptent dans le coût", ns:Confort("planOwnFree") == false)
check("plan : pas de recettes de marchand, celles de l'hôtel des ventes oui", ns:Confort("planBookVendor") == false and ns:Confort("planBookAH") == true)
check("liste de courses : sans tes autres personnages", ns:Confort("listCount") == "char")
check("recettes de la guilde : membres hors ligne aussi", ns.db.craftOffline == true)
check("lueur des nœuds : réglage du jeu d'avant gardé", ns.db.confortGlowVars and ns.db.confortGlowVars.SoftTargetInteract == "0" and ns.db.confortGlowVars.SoftTargetInteractRange == nil)
check("bénéfice minimum : 45 pa → le choix le plus proche (50 pa)", ns:Confort("profitMin") == 5000, ns:Confort("profitMin"))
check("plan : objectif, recette écartée, acheter tout fait", ns.PlanTargets()[171] == 225 and ns.PlanIgnored()[7183] == true and ns.PlanPrep()[3371] == "buy")
check("profils : repris sous leur nom, avec leurs réglages", ns.db.profiles and ns.db.profiles.Raid and ns.db.profiles.Raid.c.infoBarPinned == true
  and ns.db.profiles.Raid.o.sellJunk == true and ns.db.profiles.Raid.o.autoRepair == false and ns.db.profiles.Default == nil and ns.db.profiles[5] == nil)
check("profil du personnage : pris à la prochaine connexion", ns.db.profileOf and ns.db.profileOf[ME] == "Raid", ns.db.profileOf and ns.db.profileOf[ME])
check("ses options en place remises après la conversion", OneForAllDB.qol and OneForAllDB.qol.infoBarItems ~= nil)
check("version plus récente (allumée là-bas sans y toucher), réglages reçus d'un joueur", ns:Confort("versionNotice") == true and ns:Confort("profileReceive") == true)
check("nouveautés coupées là-bas : rien d'allumé ici", ns.opts.updateNotes ~= true)
check("barre d'infos : éléments et ordre", ns.db.toolBar.order and ns.db.toolBar.order[1] == "gold" and ns.db.toolBar.order[2] == "time"
  and ns.db.toolBar.order[3] == "cooldowns" and ns.db.toolBar.order[4] == "w_spells" and #ns.db.toolBar.order == 4 and ns.db.toolBar.items.bags == false and ns.db.toolBar.items.gold == true)
check("barre d'infos : en bas de l'écran comme là-bas", ns.db.toolBar.pos and ns.db.toolBar.pos[2] < -100, ns.db.toolBar.pos and ns.db.toolBar.pos[2])
check("barre d'infos : couleur la plus proche (bordeaux)", ns:Confort("infoBarColor") == "wine", ns:Confort("infoBarColor"))
local gs = ns.db.gameStats and ns.db.gameStats[ME]
check("jeux : tes parties (sans les mises), pas celles des autres", gs and gs.by.D and gs.by.D.w == 3 and gs.by.D.n == 5 and gs.by.M and gs.by.M.d == 1 and gs.by.H == nil)
check("jeux : place de la fenêtre", ns.db.jeuxPos and ns.db.jeuxPos.l == 120 and ns.db.jeuxPos.t == 640)
check("faveur : objectif et « sans mes caisses »", c.favorGoal == 900 and c.favorNoOwn == true and c.favorBonus == nil)
local ah = ns:AHData(true)
check("hôtel des ventes : prix du dernier scan, avec son heure", ah.prices[2589] and ah.prices[2589].p == 15 and ah.t == T - 3600)
check("recharges tues reprises", ns.db.cdOff and ns.db.cdOff.tr and ns.db.cdOff.salt and ns.db.cdOff.s1234 and not ns.db.cdOff.moon)

-- Ensembles et poids
local sets = {}
for _, x in ipairs(ns:GearSets()) do sets[x.name] = x end
local fire = sets["Résistance feu"]
check("ensemble : son icône reprise", ns:GearSetIcon(fire.key) == "Interface\\Icons\\Spell_Fire_Fire", ns:GearSetIcon(fire.key))
check("ensemble à ton nom repris", fire and fire.free and fire.set.s[1] == "item:1234:0:0" and fire.set.s[5] == "item:5678")
check("chemise et case vide laissées", fire and fire.set.s[4] == nil and fire.set.s[6] == nil)
check("ensemble du même nom déjà ici : gardé", sets["Pêche"] and sets["Pêche"].set.s[16] == "item:6256")
check("ensemble vide : pas repris", not sets["Vide"])
local wp = ns:WeightProfiles()
check("poids : esquive par 1 % → par point", wp.Esquive and wp.Esquive.w.DODGE == 2 and wp.Esquive.w.STA == 1.5, wp.Esquive and wp.Esquive.w.DODGE)
check("poids : sorts, toucher, arme", wp.Esquive and wp.Esquive.w.SP == 0.5 and wp.Esquive.w.SPDMG == 0.5 and wp.Esquive.w.HIT == 5 and wp.Esquive.w.DPS == 3)
check("poids du profil actif (gardés à part là-bas)", wp.Actif and wp.Actif.w.AGI == 2 and wp.Actif.w.CRIT == 20 and wp.Actif.class == "HUNTER")
check("poids du même nom déjà ici : gardés", wp.Tank.w.STA == 9 and wp.Tank.class == "WARRIOR")
local prec = sets["Précision"]
check("ensemble lié à une spé là-bas : l'ensemble de cette spé, sous son nom", prec and not prec.free and prec.key == ns:ClassProfileKeys()[2] and prec.set.s[1] == "item:4444", prec and prec.key)
local myKey = ns:GetProfileKey()
check("ses poids choisis là-bas : ceux de ta spé ici", ns.db.weights[myKey] and ns.db.weights[myKey].AGI == 2, myKey)
local hid = ns.ConfortChar().tipSpecsHidden or {}
check("autres spés dans l'infobulle : celle choisie là-bas", ns.opts.tooltipSpecs == true and not hid[ns:ClassProfileKeys()[1]] and hid[ns:ClassProfileKeys()[3]])

-- Donjons
local _, runs, best = ns._Run()
check("courses reprises (en cours, inconnue et doublon écartés)", #runs == 3, #runs)
check("historique du plus récent au plus ancien", runs[1].at > runs[2].at and runs[2].at > runs[3].at)
local dm = runs[1]
check("course : donjon, durée depuis le premier mort", dm.zid == 1581 and dm.d == 990 and dm.full == true, dm.d)
check("course : boss reconnu par son nom", dm.kills and dm.kills[639] == 950 and dm.boss == 2)
check("course : or, expérience, morts, groupe", dm.gold == 345 and dm.xp == 1200 and dm.deaths == 1 and dm.group == 3)
local first = ns:InstanceIndex()[1581].bosses[639][1]
check("course : butin des jets rangé sous son boss", dm.drops and dm.drops[639] and dm.drops[639][1] == "Ami|10399")
local q = ns.DBItem(10399) and ns.DBItem(10399).q or 0
check("course : objets notables", q >= 3 and (dm.items and dm.items[1] == 10399) or (q < 3 and dm.items == nil), q)
local ud = ns.INSTANCE_WINGS[2017][2].zid
check("ancienne course de Stratholme : partie mort-vivante", runs[2].zid == ud and runs[2].kills and runs[2].kills[10440] == 900)
check("record déjà meilleur ici : gardé", best[1581] == 800)
check("course : jets de butin pour son historique", dm.rolls and dm.rolls[1].w == "Ami" and dm.rolls[1].s == 0 and dm.rolls[1].r == 87
  and #dm.rolls[1].all == 3 and dm.rolls[1].all[2].s == 3 and dm.rolls[1].all[3].s == 5, dm.rolls and dm.rolls[1].w)
check("record repris : l'heure de ses boss aussi (écart au record)", c.runBestKills and c.runBestKills[ud] and c.runBestKills[ud][10440] == 900)
check("liste des donjons : tranches repliées et masquées", ns.db.instFold.b0 and ns.db.instFold.b10 and ns.db.instFold.r40 and ns.db.instHidden.b50 and not ns.db.instFold.b20)
check("liste des donjons : la vue en liste de là-bas", ns.db.instLayout == "list")
check("livres : ensemble replié", ns.db.bookSetsFold[3] == true and ns.db.bookSetsFold[1] == nil)
check("boss appris en jeu là-bas", ns.db.bossInfo and ns.db.bossInfo[99901] and ns.db.bossInfo[99901].lvl == 33 and ns.db.bossInfo[99901].typ == "Humanoïde")
check("fenêtre de préparation : sa place", ns.db.prepWinPos and ns.db.prepWinPos[3] == 10 and ns.db.prepWinPos[4] == -20)
check("record d'un donjon sans record : repris", best[ud] == 1000, best[ud])
local n, avg = ns.RunStats(1581)
check("FORGEVER compte les deux courses du donjon", n == 2 and avg == 895, n)
check("donjon de chaque clé connue", ns._OfaDungeon("smlib") == ns.INSTANCE_WINGS[796][2].zid and ns._OfaDungeon("ubrs") == ns.INSTANCE_WINGS[1583][2].zid
  and ns._OfaDungeon("dmn") == ns.INSTANCE_WINGS[2557][3].zid and ns._OfaDungeon("onyxia") == 2159)
local missing = {}
for _, k in ipairs({ "hall", "rfc", "lordaeron", "deadmines", "wc", "sfk", "bfd", "excavation", "stockade", "dalaran", "gnomeregan", "rfk", "drowned", "rfd",
  "kroldok", "uldaman", "zf", "maraudon", "alcaz", "st", "brd", "blackmaw", "scholo", "shapers", "barrow", "hyjal", "onyxia", "smgy", "smlib", "smarm",
  "smcath", "dme", "dmw", "dmn", "lbrs", "ubrs", "stratlive", "stratud" }) do
  local z = ns._OfaDungeon(k)
  if not (z and (ns.INSTANCE_INFO[z] or ns.INSTANCES[z])) then missing[#missing + 1] = k end
end
check("les 38 donjons de l'ancien addon existent ici", #missing == 0, table.concat(missing, ","))

-- Vols
local known = c.vols.known
check("carte des vols apprise en entier : ses maîtres de vol", known[80] and known[25] and known[77])
local fewOk = true
for _, v in ipairs(ns.LIEUX.vols) do if v[2] == TAXI_FEW and known[v[1]] then fewOk = false end end
check("carte apprise en partie : rien de deviné", fewOk)
check("continent jamais marqué « vu » par la reprise", next(c.vols.seen) == nil)
local vt = ns.db.confortVols.t
check("durée de vol entre deux maîtres connus", vt["80>25"] == 61.3, vt["80>25"])
check("durée déjà mesurée ici : gardée", vt["80>77"] == 88)

-- Livres, familiers, préparation, Réaux, budget, banque
check("livre marqué rapporté", (c.booksMarked or {})[79092] == true)
if ns.LibraryBooks then
  local state
  for _, b in ipairs((ns.LibraryBooks())) do if b.q == 79092 then state = b.state end end
  check("… et la page des livres le montre", state == "done", state)
end
check("techniques du familier : rangs connus", ns.PetSpellKnown(17263) and ns.PetSpellKnown(17254) and not c.petLearned[17262] and not c.petLearned[17264])
check("techniques du maître des familiers : rangs connus", c.petLearned[14922] and not c.petLearned[1853])
check("clés d'accès eues là-bas : elles comptent encore", c.keysHad and c.keysHad[12382] and not c.keysHad[99999])
local strat
for _, a in ipairs(ns.ATTUNEMENTS) do if a.key == "strat" then strat = a end end
check("clé eue : l'accès est obtenu, même sans la clé dans les sacs", strat and ns:AttuneProgress(strat).done)
check("grimoires du démoniste : ceux que ton démon connaissait (pas succube ni incube, relus à l'invocation)", c.tomesLearned and c.tomesLearned["tome:16302:Imp"] and not c.tomesLearned["tome:16321:Imp"])
local fams = ns.PetFamiliesOwned()
check("familiers de l'écurie : famille reprise, celle déjà connue gardée", fams.Cat == "Griffou" and fams.Wolf == "Ancien" and fams.Licorne == nil)
check("techniques sans alerte", ns.PetAlertIgnored("Growl") and ns.PetAlertIgnored("Cower") and ns.db.petAlertIgnore.Growl == "toi")
check("écurie : liste des familiers reprise", c.petStable and #c.petStable == 2 and c.petStable[1].name == "Griffou")
check("quête enlevée de la préparation", ns.db.prepHide[ME][214] == true)
check("Réaux : boss qui en donne", ns:RealGives(1111) == 2)
check("Réaux : déjà su ici, gardé", ns:RealGives(3333) == 1)
check("Réaux : boss sans", ns.db.reals.none[2222] == 1)
check("Réaux : prix", ns.db.reals.costs[5001] == 10 and ns.db.reals.costs[5002] == 25)
check("Réaux reçus aujourd'hui", ns:RealGot(1111) == 2)
check("budget de l'hôtel des ventes : montant exact", ns.db.ahBudget == 7, ns.db.ahBudget)
local bankSeen = false
for _, x in ipairs(ns:ItemCounts(2589)) do if x.who == ME and x.bank == 20 then bankSeen = true end end
check("banque jamais vue ici : contenu repris", bankSeen)

-- Métiers
check("prix de marchand", ns:VendorPrice(159) == 25 and ns:VendorPrice(4540) == 20)
check("recette favorite", ns:RecipeFavorite({ spell = 7183 }))
check("liste de courses : objets → fabrications", ns:CraftListGet(7837) == 3, ns:CraftListGet(7837))
check("liste de courses : déjà là, gardée", ns:CraftListGet(7183) == 10) -- (reprise : 10 objets, 1 par fabrication)

-- Autres personnages
local ALT = "Orizine Taal-Hurlesang"
local a = ns.db.chars[ALT]
check("autre personnage : sa fiche", a and a.class == "MAGE" and a.level == 42)
local inv = ns.db.inv[ALT]
check("autre personnage : or, sacs, banque", inv and inv.money == 123456 and inv.bags[2589] == 5 and inv.bank[4306] == 40 and inv.faction == "Horde")
local m = ns.CharDetail(ALT)
check("autre personnage : lieu, repos, équipement, réputation", m and m.zone == "Orgrimmar" and m.resting and m.gear[1] == "item:1234:0:0" and m.reps[76] == 6)
local counts = 0
for _, x in ipairs(ns:ItemCounts(2589)) do if x.who == ALT then counts = x.bags end end
check("ses objets comptent dans les infobulles", counts == 5)
check("personnage déjà connu ici : fiche gardée (sa banque, jamais lue ici, est reprise)", ns.db.chars["Vieux-Hurlesang"].level == 58)
check("souhaits des autres personnages", ns.db.wish[ALT][19019] and ns.db.wish["Vieux-Hurlesang"][18832])
check("pas de fiche « autre personnage » pour toi", not ns.db.chars["Drakotan Testeur-Hurlesang"] or ns.db.chars[ME].class == "HUNTER")
check("personnage caché pour toujours", ns.CharHidden("Vieux-Hurlesang") == "perm")
check("nom de famille retenu", ns.db.surnames["Player-1-ALT"] == "Taal")
local cd = ns.db.cds[ALT]
check("recharges : arcanite, étoffe lunaire prête, tamis à sel", cd and cd.tr.e == T + 3600 and cd.moon.e == 0 and cd.salt.item == 15846 and cd.salt.e == T + 7200)
check("recharges : autre transmutation pas reprise", cd and cd.s11479 == nil)
check("recharges : transmutation sans arcanite pas reprise", not (ns.db.cds["Sansarc-Hurlesang"] or {}).tr)
local alts = ns:RecipeAlts(ns:RecipeBySpell(17187))
check("recette d'un autre personnage : qui la connaît", alts[1] and alts[1]:find("Orizine", 1, true), alts[1])
check("recette déjà lue ici : composants gardés, nom ajouté", ns.db.crafts[5997].r[1] == 1 and ns.db.crafts[5997].by[ALT] and ns.db.crafts[5997].by["Vieux-Hurlesang"])
check("recettes du personnage joué : lues dans le jeu, pas reprises", not (ns.db.crafts[6371] and ns.db.crafts[6371].by[ME]))

-- Minicarte
check("boutons laissés sur la minicarte", ns.db.confortBar.keep.LibDBIcon10_Foo and ns.db.confortBar.keep.Ancien)
check("ordre des boutons", ns.db.mmOrder and ns.db.mmOrder[1] == "LibDBIcon10_Bar" and #ns.db.mmOrder == 2)

-- Talents
local H = ns.db.talentPlanner.HUNTER
local function codes(p) return table.concat(p and p.order or {}, ",") end
check("plan de talents 1 : dans l'ordre des clics", codes(H[1]) == "1,1,1,1,1,4,4", codes(H[1]))
check("plan de talents 2 (sans ordre) : rangée par rangée", codes(H[2]) == "2,2,2,2,2,4", codes(H[2]))
check("plan choisi inchangé", ns.TalentPlanSlot("HUNTER") == 1)
local W = ns.db.talentPlanner.WARRIOR
check("plan déjà fait ici : gardé, l'autre plan rempli", codes(W[1]) == "1" and codes(W[2]) == "1,1,1", codes(W[2]))
check("autre classe : lue dans l'aperçu d'arbre du jeu", VIEWS[1] == 1, VIEWS[1])

-- Une seule fois : ce que tu retires ensuite ne revient pas
local before = #SCREEN
ns.ConfortMark(1001)
c.buffs[19506] = nil
runs[1].gone = true
ns.ImportOneForAll()
check("deuxième passage : rien de repris", not ns.ConfortIsJunk(1001) and c.buffs[19506] == nil and #runs == 3)
check("deuxième passage : pas de message", #SCREEN == before)

-- Sans OneForAll : rien
OFA = false
ns.db.ofaImport, c.ofaImport = nil, nil
ns.ImportOneForAll()
check("sans OneForAll : rien n'est lu", ns.db.ofaImport == nil and c.ofaImport == nil and not ns.ConfortIsJunk(1001))

-- Sauvegarde étrange (anciennes versions) : pas d'erreur
OFA = true
OneForAllDB = { qol = "x", chars = { a = 1, b = { name = 5 } }, profCD = { g = { cds = "x" } }, altRecipes = { g = { name = "Z", Alchemy = "x" } }, talentPlans = { [3] = "x" },
  talentPresets = { [3] = { "x", { ranks = "y" } } }, flightTimes = { [1] = "x", ["a>b"] = {} }, reals = { bosses = { x = "y" } }, craftList = { { s = "x" } },
  recipeFavorites = { x = 1 }, merchantPrices = { x = {} }, petAlertIgnore = { [1] = true }, whoHidden = { b = "perm" } }
OneForAllCharDB = { runs = { { key = 5 }, { key = "deadmines", t0 = "x" }, { key = "deadmines", t0 = 1, kills = "x", xp = "y" } }, buffReminders = { [1] = {} },
  gearSets = { x = { items = "y" } }, gearProfiles = { "x", { w = "y" } }, taxi = { known = "x" }, petAbilities = { Bite = "x" }, stablePets = { 1 },
  reals = { reset = "x" }, questPrepSkip = { a = "b" }, cheapMax = "x", junkList = { x = true }, manualDone = "x", wishlist = { "x" } }
ns.db.ofaImport, c.ofaImport = nil, nil
ERRORS = {}
ns.ImportOneForAll()
check("sauvegarde étrange : aucune erreur", #ERRORS == 0, ERRORS[1])

-- Interface en anglais : chaque morceau du message (et le nom des poids) a son anglais dans Locale.lua
local env = {}
loadfile("FORGEVER/Locale.lua", "t", env)()
local EN = env.WFO_LOCALE.phrases
local src = io.open("FORGEVER/ImportOneForAll.lua", "r"):read("a")
local untranslated, seen = {}, 0
local function need(fr) seen = seen + 1; if not EN[fr] then untranslated[#untranslated + 1] = fr end end
for one, many in src:gmatch('note%(%w+, "([^"]+)", "([^"]+)"%)') do need(one); need(many) end
for what in src:gmatch('noteIf%([^\n]-, "([^"]+)"%)') do need(what) end
for fr in src:gmatch('ns%.Tr%("([^"]+)"%)') do need(fr) end
check("anglais : tous les textes de la reprise (" .. seen .. ")", seen > 40 and #untranslated == 0, table.concat(untranslated, " / "))

print(fails == 0 and "Tout est bon." or (fails .. " échec(s)."))
os.exit(fails == 0 and 0 or 1)
