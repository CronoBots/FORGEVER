-- Coup de grâce qui tue (23/12/2026) : l'icône de ton coup de grâce quand il suffirait à finir ta cible ; la vie n'est jamais lue
dofile("tools/test/wowmock.lua")
PLAYER = { class = "WARRIOR", level = 60, faction = "Horde", name = "Test" }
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
local function check(l, ok, v) print((ok and "OK     " or "ÉCHEC  ") .. l .. ((not ok and v ~= nil) and ("  · " .. tostring(v)) or "")); if not ok then fails = fails + 1 end end
local now = 1000
GetTime = function() return now end
local tick
C_Timer.NewTicker = function(_, fn) tick = fn; return { Cancel = function() tick = nil end } end
local HB = CreateFrame("StatusBar")
local PLATE = CreateFrame("Frame"); rawset(PLATE, "UnitFrame", { healthBar = HB }); rawset(PLATE, "unitToken", "nameplate1")
C_NamePlate = { GetNamePlateForUnit = function(u) return (u == "nameplate1" or u == "target") and PLATE or nil end, GetNamePlates = function() return { PLATE } end }
TargetFrame = nil
local boom = function() error("valeur secrète lue") end
local SECRET = setmetatable({}, { __lt = boom, __le = boom, __add = boom, __sub = boom, __mul = boom, __div = boom })
issecretvalue = function(v) return rawequal(v, SECRET) end
UnitHealth = function() return SECRET end
local TARGET, ATTACK = true, true
UnitExists = function(u) return u == "target" and TARGET end
UnitCanAttack = function() return ATTACK end
UnitIsDeadOrGhost = function() return false end
local KNOWN, DESC, USABLE = {}, {}, nil
C_SpellBook = C_SpellBook or {}; C_SpellBook.IsSpellKnown = function(id) return KNOWN[id] == true end
C_Spell = C_Spell or {}
C_Spell.GetSpellDescription = function(id) return DESC[id] end
C_Spell.GetSpellTexture = function(id) return "icone" .. id end
C_Spell.IsSpellUsable = function() return USABLE end
local m = function() return ns._ExecMarks[HB] end

-- Lecture d'une description
local r, top = ns._ExecNumbers("Inflige 474 à 522 points de dégâts du Sacré. Utilisable sur les ennemis à 20% de vie ou moins.")
check("fourchette française : le plus petit nombre", r[1] == 474 and top == 20, tostring(r[1]) .. "/" .. tostring(top))
r, top = ns._ExecNumbers("Attempt to finish off a wounded foe, causing 600 damage and converting each extra point of rage into 15 additional damage. Only usable on enemies that have less than 20% health.")
check("nombre seul (Exécution) : le plus grand", #r == 0 and top == 600, top)
r = ns._ExecNumbers("1 point  : 204-236 damage 2 points: 354-386 damage 3 points: 504-536 damage 4 points: 654-686 damage 5 points: 804-836 damage")
check("coup de grâce à points : cinq fourchettes, dans l'ordre", #r == 5 and r[1] == 204 and r[5] == 804, #r)
r, top = ns._ExecNumbers("Inflige 1 474 à 1 522 points de dégâts.")
check("milliers séparés par une espace : lus entiers", r[1] == 1474, r[1])

r = ns._ExecNumbers("Deals 100 damage 474 to 522 after 3 sec.")
check("un nombre seul juste avant la fourchette ne la cache pas", #r == 1 and r[1] == 474, r[1])
r, top = ns._ExecNumbers("Dure 20 à 30 sec. Inflige 500 points de dégâts.")
check("« 20 à 30 sec » compte comme fourchette, le nombre seul reste lu", top == 500, top)

-- Guerrier : Exécution
check("option coupée d'office", ns.ConfortRow("executeKill").def == false and m() == nil)
KNOWN[5308], KNOWN[20662] = true, true
DESC[5308] = "Causing 125 damage and converting each extra point of rage into 3 additional damage. Less than 20% health."
DESC[20662] = "Causing 600 damage and converting each extra point of rage into 15 additional damage. Less than 20% health."
ns:SetConfort("executeKill", true)
check("allumée : la barre graduée de 0 à la vie de la cible (jamais lue)", m() and m().clip:IsShown() and m()._min == 0 and rawequal(m()._max, SECRET))
check("… remplie du rang le plus fort, compté bas (600 × 0,6 pour l'armure)", m()._v == 360, m() and m()._v)
check("… suivie tant que tu as une cible", tick ~= nil)
USABLE = false; tick()
check("le jeu dit le sort inutilisable (cible au-dessus de 20 %) : rien", not m().clip:IsShown())
USABLE = true; tick()
check("utilisable : de retour", m().clip:IsShown())
-- Apprendre de tes vrais coups
FireEvent("UNIT_SPELLCAST_SUCCEEDED", "player", "x", 20662)
FireEvent("UNIT_COMBAT", "target", "WOUND", "CRITICAL", 900, 1); tick()
check("coup critique : rien n'est appris", m()._v == 360, m()._v)
FireEvent("UNIT_SPELLCAST_SUCCEEDED", "player", "x", 20662)
FireEvent("UNIT_COMBAT", "target", "WOUND", "", 450, 1); tick()
check("ton coup a fait 450 pour 600 annoncés : la part devient 0,75", m()._v == 450, m()._v)
FireEvent("UNIT_SPELLCAST_SUCCEEDED", "player", "x", 20662)
FireEvent("UNIT_COMBAT", "target", "WOUND", "", 1500, 1); tick()
check("coup gonflé par la rage : jamais plus que la description, la part monte doucement", m()._v > 450 and m()._v <= 600, m()._v)
local before = m()._v
FireEvent("UNIT_SPELLCAST_SUCCEEDED", "player", "x", 20662)
FireEvent("UNIT_COMBAT", "target", "WOUND", "", 200, 8); FireEvent("UNIT_COMBAT", "nameplate1", "WOUND", "", 200, 1); tick()
check("dégâts d'un sort (pas un coup physique), ou sur un autre monstre : ce n'est pas ton Exécution", m()._v == before, m()._v)
now = now + 5
FireEvent("UNIT_SPELLCAST_SUCCEEDED", "player", "x", 20662); now = now + 2
FireEvent("UNIT_COMBAT", "target", "WOUND", "", 100, 1); tick()
check("dégâts arrivés deux secondes après : ce n'est pas ce coup", m()._v == before, m()._v)
FireEvent("UNIT_COMBAT", "target", "WOUND", "", SECRET, 1)
FireEvent("UNIT_SPELLCAST_SUCCEEDED", "player", "x", 20662); FireEvent("UNIT_COMBAT", "target", "WOUND", "", SECRET, 1); tick()
check("montant caché par le jeu : ignoré, sans erreur", m()._v == before)
check("la part est gardée pour ce personnage", ns.db.execRatio[20662] ~= nil and ns.db.execRatio[20662] <= 1)
-- Cible
ATTACK = false; FireEvent("PLAYER_TARGET_CHANGED")
check("cible amie : rien, et plus de suivi", not m().clip:IsShown() and tick == nil)
ATTACK = true; TARGET = false; FireEvent("PLAYER_TARGET_CHANGED")
check("pas de cible : rien", not m().clip:IsShown() and tick == nil)
TARGET = true; FireEvent("PLAYER_TARGET_CHANGED")
check("nouvelle cible : de retour", m().clip:IsShown())
-- Description illisible : rien plutôt qu'un nombre inventé
DESC[5308], DESC[20662] = nil, SECRET; FireEvent("SPELLS_CHANGED")
check("description cachée ou absente : rien", not m().clip:IsShown())
ns:SetConfort("executeKill", false)
check("option coupée : tout retiré", not m().clip:IsShown() and tick == nil)

-- Chaque classe a ses sorts, tous connus des tables du jeu
local n = 0
for class, def in pairs(ns._Executes) do n = n + 1; if #def.ids == 0 then fails = fails + 1; print("ÉCHEC  " .. class .. " sans sort") end end
check("six classes à coup de grâce", n == 6)
print(fails == 0 and "TOUT OK" or (fails .. " ÉCHEC(S)")); os.exit(fails == 0 and 0 or 1)
