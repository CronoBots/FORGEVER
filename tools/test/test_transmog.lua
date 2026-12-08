-- Mon personnage › Transmogrification : les sets de la garde-robe du jeu essayés sur le personnage en 3D.
--  - seuls les sets de ta classe et de ton camp, de WoW Forever (pas des extensions suivantes), visibles ;
--  - pièces dans l'ordre tête → pieds, apparences collectées comptées (« 1 / 2 ») ;
--  - clic sur un set : le personnage du cadre l'essaie (déshabillé d'abord en « Set seul », par-dessus ton
--    équipement sinon), nouvel essai quand le jeu n'a pas encore l'objet ;
--  - filtres Tous / Collectés / À collecter, recherche par nom ;
--  - sans garde-robe dans le jeu : un message ; en Guilde seulement : pas de page.
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
local fails = 0
local function check(label, ok) print((ok and "OK     " or "ÉCHEC  ") .. label); if not ok then fails = fails + 1 end end
local function clean(s) return (tostring(s or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end

-- Garde-robe imitée : sources 100+ = Beaststalker (chasseur), 200+ = autres
local SETS = {
  { setID = 1, name = "Armure de traqueur des bêtes", label = "Ensemble de donjon 1", classMask = 0x4, expansionID = 0, uiOrder = 2 },
  { setID = 2, name = "Harnois de puissance", label = "Raid", classMask = 0x1, expansionID = 0 },             -- guerrier
  { setID = 3, name = "Armure du gangrecoeur", label = "Raid", classMask = 0x4, expansionID = 1 },            -- extension suivante
  { setID = 4, name = "Set caché", classMask = 0x4, expansionID = 0, hiddenUntilCollected = true, collected = false },
  { setID = 5, name = "Tenue de Hurlevent", classMask = 0, expansionID = 0, requiredFaction = "Alliance" },  -- autre camp
  { setID = 6, name = "Atours du chasseur", label = "Ensemble de donjon 1", classMask = 0x4 + 0x1, expansionID = 0, uiOrder = 1 },
  { setID = 7, name = "Set invisible", classMask = 0x4, expansionID = 0 },
}
local PRIMARY = {
  [1] = { { appearanceID = 101, collected = true }, { appearanceID = 102, collected = false } },
  [6] = { { appearanceID = 201, collected = true }, { appearanceID = 202, collected = true } },
  [3] = { { appearanceID = 301 } }, [2] = { { appearanceID = 401 } }, [5] = { { appearanceID = 501 } }, [7] = { { appearanceID = 701 } },
}
-- 101 : bottes (16675), 102 : casque (16677) → le casque d'abord ; 201 : tunique (16674), 202 : gants (16676)
local SOURCES = { [101] = 16675, [102] = 16677, [201] = 16674, [202] = 16676, [301] = 16678, [401] = 16679, [501] = 16680, [701] = 16681 }
C_TransmogSets = {
  GetAllSets = function() return SETS end,
  GetSetPrimaryAppearances = function(id) return PRIMARY[id] or {} end,
  IsSetVisible = function(id) return id ~= 7 end,
}
C_TransmogCollection = { GetSourceInfo = function(src) return SOURCES[src] and { sourceID = src, itemID = SOURCES[src], quality = 3 } or nil end }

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

-- 1) Sets proposés
local sets = ns.TransmogSets()
local ids = {}
for _, s in ipairs(sets) do ids[#ids + 1] = s.id end
check("sets de ta classe et de ton camp, de Forever, visibles : 6 et 1 (" .. table.concat(ids, ",") .. ")",
  #sets == 2 and sets[1].id == 6 and sets[2].id == 1)
local s1 = sets[2]
check("pièces de la tête aux pieds : casque puis bottes", s1.pieces[1].itemID == 16677 and s1.pieces[2].itemID == 16675)
check("apparences collectées : 1 / 2", s1.have == 1 and s1.total == 2)
local keys = {}
for _, k in ipairs(ns.NavPageKeys()) do keys[k] = true end
check("menu : page « Transmogrification »", keys.transmog)

-- 2) Page : liste et personnage
ns:ShowHub("transmog")
check("page affichée", WFOHubFrame.page == "transmog" and clean(WFOHubFrame.pageTitle._text) == "Transmogrification")
local rows, heads = {}, {}
for _, r in ipairs(WFOHubFrame.rows) do
  if r._shown and r.isHead then heads[#heads + 1] = clean(r.head._text) end
  if r._shown and not r.isHead and r.data then rows[r.data.key] = r end
end
check("titre de groupe « Ensemble de donjon 1 »", heads[1] == "Ensemble de donjon 1")
local row = rows["tmog:1"]
check("ligne du set : nom, « 1 / 2 », commencé", row and clean(row.name._text) == "Armure de traqueur des bêtes" and row.data.right == "1 / 2"
  and clean(row.data.sub):find("commencé", 1, true) ~= nil)
check("set complet : « collecté »", rows["tmog:6"] and clean(rows["tmog:6"].data.sub):find("collecté", 1, true) ~= nil)
local view = WFOHubFrame.tmogView
check("cadre du personnage affiché", view and view._shown)
check("sans set choisi : invitation à choisir", clean(view.sub._text):find("Choisis un set", 1, true) ~= nil)

-- 3) Essayer un set
LOG = {}
row.data.onClick()
check("clic : personnage déshabillé puis set essayé (sources 102, 101)", LOG[1] == "unit:player" and LOG[2] == "undress" and tries() == "102,101")
check("cadre : nom du set et « 1 / 2 apparences collectées »", clean(view.title._text) == "Armure de traqueur des bêtes"
  and clean(view.sub._text):find("1 / 2 apparences collectées", 1, true) ~= nil)
check("pièces sous le personnage : 2, la non collectée en gris", view.pieces[1]._shown and view.pieces[2]._shown and not view.pieces[3]._shown
  and view.pieces[1].piece.itemID == 16677 and view.pieces[1].piece.have == false)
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

-- 4) Filtres et recherche
WFOHubFrame.tmogFilter = "done"; ns:ShowHub("transmog")
local n = 0
for _, r in ipairs(WFOHubFrame.rows) do if r._shown and not r.isHead and r.data and r.data.key then n = n + 1 end end
check("filtre « Collectés » : seulement le set complet", n == 1)
WFOHubFrame.tmogFilter = "all"; WFOHubFrame.query = "traqueur"; ns:ShowHub("transmog")
n = 0
for _, r in ipairs(WFOHubFrame.rows) do if r._shown and not r.isHead and r.data and r.data.key then n = n + 1 end end
check("recherche « traqueur » : un set", n == 1)
ns:ShowHub("gear")
check("autre page : cadre du personnage de la transmogrification caché", not view._shown)

-- 5) Sans garde-robe dans le jeu
C_TransmogSets = nil; ns.InvalidateTransmog()
ns:ShowHub("transmog")
check("sans garde-robe : message", clean(WFOHubFrame.free._text):find("garde%-robe") ~= nil)

-- 6) Anglais
EVENT_FRAMES, WFO_DB = {}, { lang = "en", langV2 = true }
local en = LoadAddon("WowForeverOptimizer")
FireEvent("ADDON_LOADED", "WowForeverOptimizer"); FireEvent("PLAYER_LOGIN"); RunTimers()
check("anglais : textes de la page", en.LANG == "en" and en.Tr("Set seul") == "Set only" and en.Tr("Avec mon équipement") == "With my gear"
  and en.Tr("À collecter") == "To collect" and en.Tr("Rechercher un set") == "Search a set"
  and en.Tr("1 / 2 apparences collectées") == "1 / 2 appearances collected")

if fails > 0 then print("LUA ERROR " .. fails .. " échec(s)") os.exit(1) end
print("TRANSMOGRIFICATION OK")
