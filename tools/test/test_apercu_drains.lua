-- Aperçu des drains sur la barre de vie des monstres (23/12/2026)
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Test" }
local oCF = CreateFrame
CreateFrame = function(kind, ...)
  local f = oCF(kind, ...)
  if kind == "StatusBar" then
    rawset(f, "SetValue", function(s, v) rawset(s, "_v", v) end)
    rawset(f, "SetMinMaxValues", function(s, lo, m) rawset(s, "_min", lo); rawset(s, "_max", m) end)
    local t = oCF("Frame"); rawset(f, "GetStatusBarTexture", function() return t end)
  end
  return f
end
local ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
local fails = 0
local function check(l, ok, v) print((ok and "OK     " or "ÉCHEC  ") .. l .. (v ~= nil and ("  · " .. tostring(v)) or "")); if not ok then fails = fails + 1 end end
local now = 1000
GetTime = function() return now end
-- (la vérification répétée du jeu : appelée à la main)
local tick
C_Timer.NewTicker = function(_, fn) tick = fn; return { Cancel = function() tick = nil end } end
local HB = CreateFrame("StatusBar")
local PLATE = CreateFrame("Frame"); rawset(PLATE, "UnitFrame", { healthBar = HB }); rawset(PLATE, "unitToken", "nameplate1")
C_NamePlate = { GetNamePlateForUnit = function(u) return (u == "nameplate1" or u == "target") and PLATE or nil end, GetNamePlates = function() return { PLATE } end }
TargetFrame = nil
-- Vie cachée par le jeu : la moindre comparaison serait une erreur
local boom = function() error("valeur secrète lue") end
local SECRET = setmetatable({}, { __lt = boom, __le = boom, __add = boom, __sub = boom, __mul = boom, __div = boom })
issecretvalue = function(v) return rawequal(v, SECRET) end
UnitHealthMax = function() return SECRET end
UnitHealth = function() return SECRET end -- (donnée telle quelle à une barre du jeu ; la lire serait une erreur)
UnitPowerMax = function() return 3000 end
UnitPower = function() return SECRET end
UnitCanAttack = function() return true end
local AURAS = {}
C_UnitAuras = C_UnitAuras or {}
C_UnitAuras.GetAuraDataByIndex = function(_, i) return AURAS[i] end
local DESC = {}
C_Spell = C_Spell or {}
C_Spell.GetSpellDescription = function(id) return DESC[id] end
local looks = ns._DrainLooks
AURAS[1] = { spellId = 13555, expirationTime = now + 15 }
FireEvent("UNIT_AURA", "nameplate1")
check("option coupée d'office : rien", ns.ConfortRow("drainPreview").def == false and next(looks) == nil)
ns:SetConfort("drainPreview", true)
FireEvent("UNIT_AURA", "nameplate1")
local l = looks.nameplate1
check("Morsure de serpent : 5 coups de 100 à venir, vie jamais lue", l and l.hp and l.hp._v == 500 and rawequal(l.hp._max, SECRET) and l.hp.clip:IsShown(), l and l.hp and l.hp._v)
-- Le crâne : coupé d'office ; allumé, le jeu compare la vie du monstre à tes dégâts à venir, sans qu'elle soit lue
check("crâne coupé d'office", ns.ConfortRow("drainKill").def == false and l.kill and not l.kill.clip:IsShown())
ns:SetConfort("drainKill", true); l = looks.nameplate1
check("crâne : barre graduée de 0 à la vie du monstre (donnée sans être lue), remplie de tes dégâts à venir", l.kill.clip:IsShown() and l.kill._min == 0 and rawequal(l.kill._max, SECRET) and l.kill._v == 500, l.kill._v)
now = 1007; tick()
check("… suit tes dégâts restants", looks.nameplate1.kill._v == 300, looks.nameplate1.kill._v)
check("7 secondes après : 3 coups", looks.nameplate1.hp._v == 300, looks.nameplate1.hp._v)
DESC[13555] = "Pique la cible et lui inflige 610 points de dégâts de Nature en 15 s."
tick(); check("force lue dans la description (talents compris)", looks.nameplate1.hp._v == 366, looks.nameplate1.hp._v)
DESC[14280] = "Draine 1 108 points de mana en 8 s."
check("morsure de vipère : 277 par coup", ns._DrainTick(14280, ns.DRAINS[14280][1]) == 277, ns._DrainTick(14280, ns.DRAINS[14280][1]))
-- Mana : une fine barre sous la vie
AURAS[1] = { spellId = 14280, expirationTime = now + 8 }
FireEvent("UNIT_AURA", "nameplate1"); l = looks.nameplate1
check("drain de mana : barre bleue et sa part à venir", l.bar and l.bar:IsShown() and rawequal(l.bar._v, SECRET) and l.mp and l.mp._v == 1108 and not l.hp.clip:IsShown(), l.mp and l.mp._v)
AURAS[1] = nil; FireEvent("UNIT_AURA", "nameplate1")
check("plus de drain : tout retiré", looks.nameplate1 == nil and not l.bar:IsShown() and not l.mp.clip:IsShown())
check("… le crâne aussi (un drain de mana ne tue pas)", not l.kill.clip:IsShown())
-- Débuffs cachés par le jeu : le sort que tu viens de lancer fait foi
AURAS[1] = { spellId = SECRET, expirationTime = SECRET }
FireEvent("UNIT_AURA", "nameplate1"); check("débuff caché, rien lancé : rien d'inventé", looks.nameplate1 == nil)
DESC[13555] = nil; FireEvent("UNIT_SPELLCAST_SUCCEEDED", "player", "x", 13555)
check("débuff caché : d'après ton sort", looks.nameplate1 and looks.nameplate1.hp._v == 500, looks.nameplate1 and looks.nameplate1.hp._v)
now = now + 16; tick(); check("terminé : retiré, plus de vérification", looks.nameplate1 == nil and tick == nil)
-- Deux monstres, débuffs cachés : chacun garde le sien quand tu changes de cible, ou quand sa barre de nom s'en va un instant
local HB2 = CreateFrame("StatusBar")
local PLATE2 = CreateFrame("Frame"); rawset(PLATE2, "UnitFrame", { healthBar = HB2 }); rawset(PLATE2, "unitToken", "nameplate2")
local THB = CreateFrame("StatusBar"); TargetFrame = CreateFrame("Frame"); rawset(TargetFrame, "healthbar", THB)
local plates, aim = { nameplate1 = PLATE, nameplate2 = PLATE2 }, "nameplate1"
C_NamePlate.GetNamePlateForUnit = function(u) return plates[u == "target" and aim or u] end
for _, hidden in ipairs({ false, true }) do -- (GUID lisible, puis caché lui aussi)
  local how = hidden and " (GUID caché)" or ""
  UnitGUID = function(u) if hidden then return SECRET end u = u == "target" and aim or u; return "Creature-0-0-0-0-1-" .. u end
  aim = "nameplate1"; FireEvent("PLAYER_TARGET_CHANGED"); FireEvent("UNIT_SPELLCAST_SUCCEEDED", "player", "x", 13555)
  check("sur la barre de nom et le cadre de la cible" .. how, looks.nameplate1 and looks.nameplate1.hp._v == 500 and looks.target and looks.target.hp._v == 500)
  aim = "nameplate2"; FireEvent("PLAYER_TARGET_CHANGED")
  check("autre cible : rien sur elle, l'autre garde le sien" .. how, looks.target == nil and looks.nameplate2 == nil and looks.nameplate1 and looks.nameplate1.hp._v == 500)
  aim = "nameplate1"; FireEvent("PLAYER_TARGET_CHANGED"); check("retour sur la première : retrouvé" .. how, looks.target and looks.target.hp._v == 500)
  if not hidden then
    FireEvent("NAME_PLATE_UNIT_REMOVED", "nameplate1"); FireEvent("NAME_PLATE_UNIT_ADDED", "nameplate1")
    check("barre de nom revenue : retrouvé", looks.nameplate1 and looks.nameplate1.hp._v == 500)
  end
  now = now + 16; tick(); check("fini : tout retiré" .. how, next(looks) == nil)
end
C_NamePlate.GetNamePlateForUnit = function(u) return (u == "nameplate1" or u == "target") and PLATE or nil end; TargetFrame = nil; UnitGUID = function() return nil end
-- Coup de grâce : seulement si le jeu donne sa force
AURAS[1] = { spellId = 11275, expirationTime = now + 6 }; FireEvent("UNIT_AURA", "nameplate1")
check("Rupture sans sa force : rien", looks.nameplate1 == nil)
AURAS[1].points = { 113 }; FireEvent("UNIT_AURA", "nameplate1")
check("Rupture, force donnée par le jeu", looks.nameplate1 and looks.nameplate1.hp._v == 339, looks.nameplate1 and looks.nameplate1.hp._v)
FireEvent("NAME_PLATE_UNIT_REMOVED", "nameplate1"); check("barre partie : retiré", looks.nameplate1 == nil)
-- Coups mesurés (23/12/2026) : les dégâts que le jeu annonce sur le monstre remplacent l'estimation, avec prudence
AURAS[1] = nil; FireEvent("UNIT_AURA", "nameplate1")
local function v() return looks.nameplate1 and looks.nameplate1.hp._v end
FireEvent("UNIT_SPELLCAST_SUCCEEDED", "player", "x", 13555)
AURAS[1] = { spellId = 13555, expirationTime = now + 15 }; FireEvent("UNIT_AURA", "nameplate1")
check("mesure : au départ, l'estimation (5 coups de 100)", v() == 500, v())
now = now + 1; FireEvent("UNIT_COMBAT", "nameplate1", "WOUND", "", 130, 8); now = now + 2
FireEvent("UNIT_COMBAT", "nameplate1", "WOUND", "CRITICAL", 130, 8)
FireEvent("UNIT_COMBAT", "nameplate1", "WOUND", "", 130, 1)
FireEvent("UNIT_COMBAT", "nameplate1", "WOUND", "", 900, 8)
IsInGroup = function() return true end
FireEvent("UNIT_COMBAT", "nameplate1", "WOUND", "", 130, 8); FireEvent("UNIT_COMBAT", "nameplate1", "WOUND", "", 130, 8)
IsInGroup = function() return false end
now = now + 3; FireEvent("UNIT_COMBAT", "nameplate1", "WOUND", "", 130, 8); tick()
check("… un coup hors du rythme, critique, physique, démesuré ou reçu en groupe ne compte pas ; un seul coup ne suffit pas", v() == 300, v())
now = now + 3; FireEvent("UNIT_COMBAT", "nameplate1", "WOUND", "", 132, 8); tick()
check("… deux coups d'accord (130 et 132) : les 2 coups restants valent 131", v() == 262, v())
FireEvent("UNIT_COMBAT", "nameplate1", "WOUND", "", SECRET, 8)
check("… un montant caché par le jeu : ignoré, sans erreur", v() == 262, v())
FireEvent("UNIT_SPELLCAST_SUCCEEDED", "player", "x", 13555); AURAS[1].expirationTime = now + 15; FireEvent("UNIT_AURA", "nameplate1")
check("… relancé sur le même monstre : la mesure reste (5 coups de 131)", v() == 655, v())
FireEvent("NAME_PLATE_UNIT_REMOVED", "nameplate1"); AURAS[1] = nil
-- Sort résisté ou monstre insensible : quand le jeu cache les débuffs, ton lancer ne compte plus
FireEvent("NAME_PLATE_UNIT_ADDED", "nameplate1")
C_UnitAuras.GetAuraDataByIndex = function() error("caché") end
FireEvent("UNIT_SPELLCAST_SUCCEEDED", "player", "x", 13555)
check("débuffs cachés : ton lancer fait foi (même monstre : coups de 131)", v() == 655, v())
FireEvent("UNIT_COMBAT", "nameplate1", "RESIST", "", 0, 8)
check("… le jeu annonce « résisté » juste après : plus rien à attendre", looks.nameplate1 == nil)
FireEvent("UNIT_SPELLCAST_SUCCEEDED", "player", "x", 13555); now = now + 2
FireEvent("UNIT_COMBAT", "nameplate1", "IMMUNE", "", 0, 8)
check("… « insensible » deux secondes plus tard : ce n'est pas ce sort-là, il reste", v() == 655, v())
C_UnitAuras.GetAuraDataByIndex = function(_, i) return AURAS[i] end
FireEvent("NAME_PLATE_UNIT_REMOVED", "nameplate1")
-- Malédiction d'agonie : quatre coups faibles, quatre moyens, quatre forts
local ag = ns.DRAINS[980][1]
check("agonie : les données donnent 12 coups", ag[5] / ag[4] == 12 and ns._DrainShapes[980] ~= nil)
check("… entière : 12 fois le coup moyen", ns._DrainLeft(0, 24, ag, 10, 980) == 120)
check("… après les quatre premiers coups : il en reste plus que la part égale (100 et non 80)", ns._DrainLeft(8, 24, ag, 10, 980) == 100)
check("… les quatre derniers : 60", ns._DrainLeft(16, 24, ag, 10, 980) == 60)
check("… un autre sort : coups égaux", ns._DrainLeft(16, 24, ag, 10, 13555) == 40)
FireEvent("UNIT_AURA", "nameplate1"); ns:SetConfort("drainPreview", false)
check("option coupée : tout retiré", next(looks) == nil and tick == nil)
if fails > 0 then print("LUA ERROR " .. fails .. " échec(s)") end
