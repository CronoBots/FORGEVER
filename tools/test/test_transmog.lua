-- Mon personnage › Transmogrification : les sets de la garde-robe du jeu essayés sur le personnage en 3D.
--  - les sets de tous les types d'armure que ta classe peut porter (pas seulement ceux de ta classe), de ton camp,
--    de WoW Forever (pas des extensions suivantes), sans les pièces réservées à une autre classe ;
--  - regroupés par type d'armure, du plus lourd au plus léger, avec un choix par type ;
--  - règle du matériau : chaque pièce dit si tu portes le même type d'armure à son emplacement (✗ sinon) ;
--  - pièces dans l'ordre tête → pieds, apparences collectées comptées (« 1 / 2 ») ;
--  - clic sur un set : le personnage du cadre l'essaie (déshabillé d'abord en « Set seul », par-dessus ton
--    équipement sinon), nouvel essai quand le jeu n'a pas encore l'objet ;
--  - filtres Tous / Collectés / À collecter, recherche par nom ;
--  - sans garde-robe dans le jeu : un message.
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
local fails = 0
local function check(label, ok) print((ok and "OK     " or "ÉCHEC  ") .. label); if not ok then fails = fails + 1 end end
local function clean(s) return (tostring(s or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end

-- Garde-robe imitée. Objets de la base de l'addon : 16674-16681 Beaststalker (mailles, toutes classes),
-- 22416 plaques du guerrier, 16518 mailles du chaman, 1486 tunique en tissu, 1489 tunique en cuir.
-- 9000x : objets absents de la base (type d'armure donné par le jeu)
local SETS = {
  { setID = 1, name = "Armure de traqueur des bêtes", label = "Ensemble de donjon 1", classMask = 0x4, expansionID = 0, uiOrder = 2 },
  { setID = 2, name = "Harnois de puissance", label = "Raid", classMask = 0x1, expansionID = 0 },                 -- plaques
  { setID = 3, name = "Armure du gangrecoeur", label = "Raid", classMask = 0x4, expansionID = 1 },                -- extension suivante
  { setID = 4, name = "Set caché", classMask = 0x4, expansionID = 0, hiddenUntilCollected = true, collected = false },
  { setID = 5, name = "Tenue de Hurlevent", classMask = 0, expansionID = 0, requiredFaction = "Alliance" },      -- autre camp
  { setID = 6, name = "Atours du chasseur", label = "Ensemble de donjon 1", classMask = 0x4 + 0x1, expansionID = 0, uiOrder = 1 },
  { setID = 7, name = "Set du chaman", classMask = 0x40, expansionID = 0 },                                     -- réservé au chaman
  { setID = 8, name = "Robe de mage", classMask = 0x80, expansionID = 0, requiredFaction = "" },               -- tissu, deux camps
  { setID = 9, name = "Cuir du voleur", classMask = 0x8, expansionID = 0 },                                     -- cuir, toutes classes
  { setID = 10, name = "Tier inconnu du mage", classMask = 0x80, expansionID = 0 },                             -- hors base, une classe
  { setID = 11, name = "Set inconnu du chasseur", classMask = 0x4, expansionID = 0 },                           -- hors base, mailles
  { setID = 12, name = "Tenue de tissu", classMask = 0x10 + 0x80 + 0x100, expansionID = 0 },                    -- hors base, tissu
  { setID = 13, name = "Tenue de forgeron", classMask = 0x1 + 0x2, expansionID = 0 },                           -- artisanat, mailles
}
local PRIMARY = {
  [1] = { { appearanceID = 101, collected = true }, { appearanceID = 102, collected = false } },
  [6] = { { appearanceID = 201, collected = true }, { appearanceID = 202, collected = true } },
  [3] = { { appearanceID = 301 } }, [2] = { { appearanceID = 401 } }, [5] = { { appearanceID = 501 } }, [7] = { { appearanceID = 701 } },
  [8] = { { appearanceID = 801 } }, [9] = { { appearanceID = 901 }, { appearanceID = 902 } }, [10] = { { appearanceID = 1001 } },
  [11] = { { appearanceID = 1101 } }, [12] = { { appearanceID = 1201 } }, [13] = { { appearanceID = 1301 } },
}
-- 101 : bottes (16675), 102 : casque (16677) → le casque d'abord ; 201 : tunique (16674), 202 : gants (16676)
local SOURCES = { [101] = 16675, [102] = 16677, [201] = 16674, [202] = 16676, [301] = 16678, [401] = 22416, [501] = 16680,
  [701] = 16518, [801] = 1486, [901] = 1489, [902] = 20152, [1001] = 90001, [1101] = 90002, [1201] = 90003, [1301] = 2870 }
-- 20152 : ceinture en cuir de la réputation des Profanateurs (Horde) ; 2870 : plastron en mailles de forge
C_TransmogSets = {
  GetAllSets = function() return SETS end,
  GetSetPrimaryAppearances = function(id) return PRIMARY[id] or {} end,
}
C_TransmogCollection = {
  GetSourceInfo = function(src)
    return SOURCES[src] and { sourceID = src, itemID = SOURCES[src], quality = 3, sourceType = src == 1201 and 4 or nil } or nil
  end,
  -- Butin connu du jeu pour une pièce hors base
  GetAppearanceSourceDrops = function(src) if src == 1101 then return { { encounter = "Ragnaros", instance = "Cœur du Magma" } } end return {} end,
}
TRANSMOG_SOURCE_4 = "Butin dans le monde"
-- Objets hors base : emplacement, classe et sous-classe d'objet donnés par le jeu
local GAME = { [90001] = { "INVTYPE_CHEST", 4, 1 }, [90002] = { "INVTYPE_HEAD", 4, 3 }, [90003] = { "INVTYPE_LEGS", 4, 1 } }
local baseInstant = GetItemInfoInstant
GetItemInfoInstant = function(x)
  local id, a, b, loc = baseInstant(x)
  local g = GAME[id]
  if g then return id, a, b, g[1], nil, g[2], g[3] end
  return id, a, b, loc
end
-- Ce que porte le personnage : rien sur la tête, tunique en tissu, gants et bottes en mailles
EQUIPPED[5], EQUIPPED[10], EQUIPPED[8] = "item:1486", "item:16676", "item:16675"

-- Modèle 3D : ce qu'on lui demande
local LOG = {}
local PENDING = {}
MockFrame.SetUnit = function(self, u) LOG[#LOG + 1] = "unit:" .. u end
MockFrame.Undress = function(self) LOG[#LOG + 1] = "undress" end
MockFrame.TryOn = function(self, x)
  LOG[#LOG + 1] = "try:" .. tostring(x)
  if PENDING[x] then PENDING[x] = nil; return 3 end
  return 0
end
local function tries() local t = {} for _, l in ipairs(LOG) do if l:find("^try:") then t[#t + 1] = l:sub(5) end end return table.concat(t, ",") end

ns = LoadAddon("WowForeverOptimizer")
FireEvent("ADDON_LOADED", "WowForeverOptimizer"); FireEvent("PLAYER_LOGIN"); RunTimers()

-- 1) Sets proposés : types d'armure portables, pas les pièces d'une autre classe
local sets = ns.TransmogSets()
local ids, byId = {}, {}
for _, s in ipairs(sets) do ids[#ids + 1] = s.id; byId[s.id] = s end
check("sets des armures portables (mailles, cuir, tissu), du plus lourd au plus léger : 6,1,11,13,9,8,12 (" .. table.concat(ids, ",") .. ")",
  table.concat(ids, ",") == "6,1,11,13,9,8,12")
check("plaques écartées (le chasseur n'en porte pas), pièces du chaman écartées", not byId[2] and not byId[7])
check("set d'une autre classe aux pièces libres gardé (robe de mage en tissu, camp « »), tier d'une autre classe hors base écarté",
  byId[8] ~= nil and not byId[10])
check("type d'armure : base de l'addon (cuir) et jeu (mailles hors base)", byId[9].armor == 2 and byId[11].armor == 3 and byId[12].armor == 1)
local s1 = byId[1]
check("pièces de la tête aux pieds : casque puis bottes", s1.pieces[1].itemID == 16677 and s1.pieces[2].itemID == 16675)
check("apparences collectées : 1 / 2", s1.have == 1 and s1.total == 2)
local keys = {}
for _, k in ipairs(ns.NavPageKeys()) do keys[k] = true end
check("menu : page « Transmogrification »", keys.transmog)

-- 2) Page : groupes par type, choix des types, matériau
local function scan()
  local rows, heads = {}, {}
  for _, r in ipairs(WFOHubFrame.rows) do
    if r._shown and r.isHead then heads[#heads + 1] = clean(r.head._text) end
    if r._shown and not r.isHead and r.data then rows[r.data.key] = r end
  end
  return rows, heads
end
ns:ShowHub("transmog")
check("page affichée", WFOHubFrame.page == "transmog" and clean(WFOHubFrame.pageTitle._text) == "Transmogrification")
local rows, heads = scan()
check("groupes : « Mailles · Ensemble de donjon 1 », « Mailles », « Cuir », « Tissu » (" .. table.concat(heads, " | ") .. ")",
  heads[1] == "Mailles · Ensemble de donjon 1" and heads[2] == "Mailles" and heads[3] == "Cuir" and heads[4] == "Tissu")
local tb = WFOHubFrame.toolButtons
check("choix par type : Tous les types, Mailles, Cuir, Tissu", tb[4] and clean(tb[4].text._text) == "Tous les types"
  and clean(tb[5].text._text) == "Mailles" and clean(tb[6].text._text) == "Cuir" and clean(tb[7].text._text) == "Tissu")
local row = rows["tmog:1"]
check("ligne du set : nom, « 1 / 2 », commencé", row and clean(row.name._text) == "Armure de traqueur des bêtes" and row.data.right == "1 / 2"
  and clean(row.data.sub):find("commencé", 1, true) ~= nil)
check("set complet : « collecté »", rows["tmog:6"] and clean(rows["tmog:6"].data.sub):find("collecté", 1, true) ~= nil)
check("matériau du set à droite : « matériau 1 / 2 » (rien sur la tête)", clean(row.data.right2) == "matériau 1 / 2")
check("tunique en tissu portée : la robe de mage est au « bon matériau »", rows["tmog:8"] and clean(rows["tmog:8"].data.right2) == "bon matériau")
check("comment l'obtenir, sur la ligne : donjon (" .. clean(row.data.sub) .. ")", clean(row.data.sub):find("^Donjon") ~= nil)
check("artisanat : « Artisanat : Forge »", rows["tmog:13"] and clean(rows["tmog:13"].data.sub):find("Artisanat : Forge", 1, true) ~= nil)
check("vendeur de réputation : « Réputation » (" .. clean(rows["tmog:9"].data.sub) .. ")", clean(rows["tmog:9"].data.sub):find("Réputation", 1, true) ~= nil)
check("pièce hors base : butin d'après le jeu (« Butin : Cœur du Magma »)", clean(rows["tmog:11"].data.sub):find("Butin : Cœur du Magma", 1, true) ~= nil)
check("pièce hors base : type de source du jeu (« Butin dans le monde »)", clean(rows["tmog:12"].data.sub):find("Butin dans le monde", 1, true) ~= nil)
local function tipOf(r) local t = r.data.tipLines; if type(t) == "function" then t = t() end return clean(table.concat(t or {}, "\n")) end
check("infobulle d'un set fabriqué : compétence et recette (« compétence 120 · recette : maître »)",
  tipOf(rows["tmog:13"]):find("compétence 120 · recette : maître", 1, true) ~= nil and tipOf(rows["tmog:13"]):find("Comment l'obtenir :", 1, true) ~= nil)
check("infobulle du set : « ✗ rien d'équipé » sur le casque, « ✗ tu portes du tissu » sur la tunique",
  tipOf(row):find("✗ rien d'équipé", 1, true) ~= nil and tipOf(rows["tmog:6"]):find("✗ tu portes du tissu", 1, true) ~= nil)
local view = WFOHubFrame.tmogView
check("cadre du personnage affiché", view and view._shown)
check("sans set choisi : invitation à choisir", clean(view.sub._text):find("Choisis un set", 1, true) ~= nil)

-- 3) Essayer un set
LOG = {}
row.data.onClick()
check("clic : personnage déshabillé puis set essayé (sources 102, 101)", LOG[1] == "unit:player" and LOG[2] == "undress" and tries() == "102,101")
check("cadre : nom du set, « 1 / 2 apparences collectées », le matériau et comment l'obtenir", clean(view.title._text) == "Armure de traqueur des bêtes"
  and clean(view.sub._text):find("1 / 2 apparences collectées", 1, true) ~= nil
  and clean(view.sub._text):find("1 / 2 emplacements au bon matériau", 1, true) ~= nil
  and clean(view.sub._text):find("Donjon", 1, true) ~= nil)
check("pièces sous le personnage : 2, la non collectée en gris", view.pieces[1]._shown and view.pieces[2]._shown and not view.pieces[3]._shown
  and view.pieces[1].piece.itemID == 16677 and view.pieces[1].piece.have == false)
check("casque : ✗ (pas de mailles sur la tête) ; bottes : pas de ✗", clean(view.pieces[1].mat._text) == "✗" and clean(view.pieces[2].mat._text) == "")
local TT = {}
GameTooltip.AddLine = function(self, t) TT[#TT + 1] = clean(t) end
view.pieces[1]._scripts.OnEnter(view.pieces[1])
local tt = table.concat(TT, "\n")
check("infobulle du casque : « Mauvais matériau : il faut porter des mailles à cet emplacement » et « (rien d'équipé) »",
  tt:find("Mauvais matériau : il faut porter des mailles à cet emplacement", 1, true) ~= nil and tt:find("(rien d'équipé)", 1, true) ~= nil)
check("infobulle du casque : « Comment l'obtenir : Donjon : … »", tt:find("Comment l'obtenir : Donjon :", 1, true) ~= nil)
TT = {}
view.pieces[2]._scripts.OnEnter(view.pieces[2])
check("infobulle des bottes : « Bon matériau : tu portes des mailles à cet emplacement »",
  table.concat(TT, "\n"):find("Bon matériau : tu portes des mailles à cet emplacement", 1, true) ~= nil)
-- Avec ton équipement : pas déshabillé
LOG = {}
view.alone._scripts.OnClick(view.alone)
check("« Avec mon équipement » : set essayé par-dessus, sans déshabiller", ns.db.tmogAlone == false and not table.concat(LOG, ","):find("undress", 1, true)
  and tries() == "102,101" and clean(view.alone.text._text) == "Avec mon équipement")
view.alone._scripts.OnClick(view.alone)
check("retour à « Set seul »", ns.db.tmogAlone == true and clean(view.alone.text._text) == "Set seul")
-- Objet pas encore reçu du serveur : nouvel essai
LOG = {}; PENDING[101] = true
row.data.onClick()
check("objet en attente : essai refait", tries() == "102,101")
LOG = {}
RunTimers()
check("nouvel essai après un instant", tries() == "102,101")

-- 4) Équipement changé : matériaux relus
EQUIPPED[1] = "item:16677"
FireEvent("PLAYER_EQUIPMENT_CHANGED", 1); RunTimers()
rows = scan()
check("casque en mailles mis : le set passe au « bon matériau »", rows["tmog:1"] and clean(rows["tmog:1"].data.right2) == "bon matériau")

-- 5) Filtres, types et recherche
WFOHubFrame.tmogFilter = "done"; ns:ShowHub("transmog")
local function count() local n = 0 for _, r in ipairs(WFOHubFrame.rows) do if r._shown and not r.isHead and r.data and r.data.key then n = n + 1 end end return n end
check("filtre « Collectés » : seulement le set complet", count() == 1)
WFOHubFrame.tmogFilter = "all"; tb[6]._scripts.OnClick(tb[6])
rows = scan()
check("choix « Cuir » : seulement le set en cuir", WFOHubFrame.tmogType == 2 and count() == 1 and rows["tmog:9"] ~= nil)
tb[4]._scripts.OnClick(tb[4])
WFOHubFrame.query = "traqueur"; ns:ShowHub("transmog")
check("« Tous les types » puis recherche « traqueur » : un set", not WFOHubFrame.tmogType and count() == 1)
WFOHubFrame.query = "forge"; ns:ShowHub("transmog")
rows = scan()
check("recherche « forge » : le set fabriqué par un forgeron", count() == 1 and rows["tmog:13"] ~= nil)
WFOHubFrame.query = ""
-- Avant le niveau 40 : mailles signalées
PLAYER.level = 30; ns.InvalidateTransmog(); ns:ShowHub("transmog")
local _, h30 = scan()
check("niveau 30 : « Mailles (dès le niveau 40) · Ensemble de donjon 1 »", h30[1] == "Mailles (dès le niveau 40) · Ensemble de donjon 1")
PLAYER.level = 60; ns.InvalidateTransmog()
ns:ShowHub("gear")
check("autre page : cadre du personnage de la transmogrification caché", not view._shown)

-- 6) Garde-robe qui ne répond pas comme prévu
local full = C_TransmogSets
C_TransmogSets = { GetAllSets = function() return {} end, GetBaseSets = function() return SETS end,
  GetSetPrimaryAppearances = full.GetSetPrimaryAppearances }
ns.InvalidateTransmog()
check("« tous les sets » vide : les sets de base sont lus", #ns.TransmogSets() == 7)
C_TransmogSets = { GetAllSets = function() return { SETS[2] } end, GetSetPrimaryAppearances = full.GetSetPrimaryAppearances }
ns.InvalidateTransmog(); ns:ShowHub("transmog")
local free = clean(WFOHubFrame.free._text)
check("aucun set : message et ce qui a été lu à chaque étape, sans le personnage",
  free:find("Aucun set d'un type d'armure", 1, true) ~= nil and free:find("· sets : 1", 1, true) ~= nil
  and free:find("· d'un type d'armure que tu peux porter : 0", 1, true) ~= nil and not view._shown)
C_TransmogSets = full
ns:ShowHub("transmog")
check("liste vide non gardée : les sets reviennent quand le jeu les donne", #ns.TransmogSets() == 7 and view._shown)

-- 7) Sans garde-robe dans le jeu
C_TransmogSets = nil; ns.InvalidateTransmog()
ns:ShowHub("transmog")
check("sans garde-robe : message", clean(WFOHubFrame.free._text):find("garde%-robe") ~= nil)

-- 8) Anglais
EVENT_FRAMES, WFO_DB = {}, { lang = "en", langV2 = true }
local en = LoadAddon("WowForeverOptimizer")
FireEvent("ADDON_LOADED", "WowForeverOptimizer"); FireEvent("PLAYER_LOGIN"); RunTimers()
check("anglais : textes de la page", en.LANG == "en" and en.Tr("Set seul") == "Set only" and en.Tr("Avec mon équipement") == "With my gear"
  and en.Tr("À collecter") == "To collect" and en.Tr("Rechercher un set") == "Search a set"
  and en.Tr("1 / 2 apparences collectées") == "1 / 2 appearances collected")
check("anglais : matériau", en.Tr("Mauvais matériau : il faut porter du cuir à cet emplacement") == "Wrong material: you must wear leather in this slot"
  and en.Tr("Bon matériau : tu portes des plaques à cet emplacement") == "Right material: you wear plate in this slot"
  and en.Tr("1 / 2 emplacements au bon matériau") == "1 / 2 slots in the right material"
  and en.Tr("Mailles (dès le niveau 40)") == "Mail (from level 40)" and en.Tr("(rien d'équipé)") == "(nothing equipped)"
  and en.Tr("Travail du cuir") == "Leatherworking")
check("anglais : comment l'obtenir", en.Tr("Comment l'obtenir :") == "How to get it:" and en.Tr("Rechercher un set ou un lieu") == "Search a set or a place"
  and en.Tr("· de ton camp : 3") == "· of your faction: 3")

if fails > 0 then print("LUA ERROR " .. fails .. " échec(s)") os.exit(1) end
print("TRANSMOGRIFICATION OK")
