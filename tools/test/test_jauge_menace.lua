-- Jauge de menace sous la barre de vie des monstres (20/12/2026) : ta part de la menace, verte, orange dès 80 %, rouge
-- quand le monstre est sur toi ; rien sur un monstre qui ne t'a pas dans sa liste, ni option coupée
dofile("tools/test/wowmock.lua")
PLAYER = { class = "WARRIOR", level = 60, faction = "Horde", name = "Test" }
local made = {}
local oldCreate = CreateFrame
CreateFrame = function(kind, ...)
  local f = oldCreate(kind, ...)
  if kind == "StatusBar" then
    made[#made + 1] = f
    rawset(f, "SetValue", function(s, v) rawset(s, "_v", v) end)
    rawset(f, "SetStatusBarTexture", function(s, t) rawset(s, "_file", t) end)
    rawset(f, "SetStatusBarColor", function(s, r, g, b) rawset(s, "_c", { r, g, b }) end)
  end
  return f
end
local setPoint = MockFrame.SetPoint
MockFrame.SetPoint = function(self, ...) rawset(self, "_at", { ... }); if setPoint then return setPoint(self, ...) end end
local ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
local fails = 0
local function check(label, ok, why) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why ~= nil) and (" · " .. tostring(why)) or "")); if not ok then fails = fails + 1 end end
local HB = CreateFrame("StatusBar")
rawset(HB, "GetStatusBarTexture", function() return { GetTexture = function() return 7777777 end } end) -- (planche de dessins du jeu)
local PLATE = CreateFrame("Frame"); rawset(PLATE, "UnitFrame", { healthBar = HB }); rawset(PLATE, "unitToken", "nameplate1")
C_NamePlate = { GetNamePlateForUnit = function(u) return u == "nameplate1" and PLATE or nil end, GetNamePlates = function() return { PLATE } end }
local THREAT = { false, 1, 40 }
UnitCanAttack = function() return true end
UnitDetailedThreatSituation = function() return THREAT[1], THREAT[2], THREAT[3] end
local bars = ns._ThreatBars
FireEvent("UNIT_THREAT_LIST_UPDATE", "nameplate1")
check("option coupée d'office : aucune jauge", ns.ConfortRow("threatBar").def == false and bars.nameplate1 == nil)
check("rangée dans Réglages › Combat, avec les nouveautés à allumer d'un clic", ns.ConfortRow("threatBar") ~= nil and (function() for _, k in ipairs(ns.NEW_FEATURES) do if k == "threatBar" then return true end end end)())
MINE = true; UnitIsUnit = function() return MINE end
local PET = false; IsInGroup = function() return false end; UnitExists = function(u) return u == "pet" and PET end
ns:SetConfort("threatBar", true); FireEvent("UNIT_THREAT_LIST_UPDATE", "nameplate1")
check("seul et sans familier : pas de jauge", bars.nameplate1 == nil)
PET = true
FireEvent("UNIT_THREAT_LIST_UPDATE", "nameplate1")
local b = bars.nameplate1
check("allumée : une jauge sous la barre de vie", b ~= nil and b:IsShown())
check("texture lisse, jamais la planche de dessins de la barre de vie", b and b._file == "Interface\\TargetingFrame\\UI-StatusBar", b and b._file)
check("le % sous la barre, au milieu", b and b.pct._at and b.pct._at[1] == "TOP" and b.pct._at[2] == b and b.pct._at[3] == "BOTTOM" and b.pct._at[4] == 0)
check("40 % : pâle, sans chiffre", b and b._v == 40 and b._c[3] > 0.9 and not b.pct:IsShown())
THREAT[3] = 68; FireEvent("UNIT_THREAT_LIST_UPDATE", "nameplate1"); b = bars.nameplate1
check("68 % sur ta cible : jaune, avec le chiffre", b._c[2] > 0.8 and b._c[3] < 0.5 and b.pct:IsShown() and b.pct:GetText() == "68%", b.pct:GetText())
MINE = false; FireEvent("UNIT_THREAT_LIST_UPDATE", "nameplate1"); check("un autre monstre : sans chiffre", not bars.nameplate1.pct:IsShown()); MINE = true
THREAT[3] = 85; FireEvent("UNIT_THREAT_LIST_UPDATE", "nameplate1"); b = bars.nameplate1
check("85 % : orange", b and b._c[1] == 1 and b._c[2] == 0.6)
THREAT[1], THREAT[3] = true, 100; FireEvent("UNIT_THREAT_LIST_UPDATE", "target"); b = bars.nameplate1
check("sur toi (la cible relue) : rouge", b and b._c[1] > 0.9 and b._c[2] < 0.3)
THREAT[1], THREAT[3] = nil, nil; FireEvent("UNIT_THREAT_LIST_UPDATE", "nameplate1")
check("plus dans sa liste de menace : jauge retirée", bars.nameplate1 == nil)
THREAT[3] = 50; FireEvent("NAME_PLATE_UNIT_ADDED", "nameplate1"); FireEvent("NAME_PLATE_UNIT_REMOVED", "nameplate1")
check("barre de nom partie : jauge retirée", bars.nameplate1 == nil)
-- (22/12/2026) Menace cachée par le jeu en combat : affichée sans être lue (une comparaison ferait une erreur)
local SECRET, STATUS = setmetatable({}, { __lt = function() error("valeur secrète comparée") end, __le = function() error("valeur secrète comparée") end }), 1
issecretvalue = function(v) return rawequal(v, SECRET) end
UnitThreatSituation = function() return STATUS end
THREAT[1], THREAT[3] = SECRET, SECRET; FireEvent("UNIT_THREAT_LIST_UPDATE", "nameplate1"); b = bars.nameplate1
check("menace cachée : la barre la montre quand même, orange d'après l'état", b and b:IsShown() and rawequal(b._v, SECRET) and b._c[1] == 1)
STATUS = 3; FireEvent("UNIT_THREAT_LIST_UPDATE", "nameplate1")
check("le monstre est sur toi : rouge", bars.nameplate1 and bars.nameplate1._c[1] > 0.9 and bars.nameplate1._c[2] < 0.3)
STATUS = SECRET; FireEvent("UNIT_THREAT_LIST_UPDATE", "nameplate1")
check("état caché aussi : couleur neutre, aucune erreur", bars.nameplate1 and bars.nameplate1._c[3] > 0.9)
THREAT[1], THREAT[3] = nil, nil; FireEvent("UNIT_THREAT_LIST_UPDATE", "nameplate1")
check("plus de menace : jauge retirée", bars.nameplate1 == nil)
THREAT[3] = 50
FireEvent("NAME_PLATE_UNIT_ADDED", "nameplate1"); ns:SetConfort("threatBar", false)
check("option coupée : tout retiré", next(bars) == nil)
-- Joueurs et familiers de joueurs : jamais de jauge, même quand le jeu cache la valeur (capture « 0 % » en champ de bataille)
ns:SetConfort("threatBar", true); THREAT[1], THREAT[3] = SECRET, SECRET; STATUS = 1
local WHO, OWNED = true, true; UnitIsPlayer = function() return WHO end; UnitPlayerControlled = function() return OWNED end
FireEvent("UNIT_THREAT_LIST_UPDATE", "nameplate1"); check("un joueur : pas de jauge", bars.nameplate1 == nil)
WHO = false; FireEvent("UNIT_THREAT_LIST_UPDATE", "nameplate1"); check("le familier d'un joueur : pas de jauge", bars.nameplate1 == nil)
WHO, OWNED = SECRET, SECRET; IsInInstance = function() return true, "pvp" end
FireEvent("UNIT_THREAT_LIST_UPDATE", "nameplate1"); check("réponse cachée en champ de bataille : pas de jauge", bars.nameplate1 == nil)
WHO, OWNED = false, false; FireEvent("UNIT_THREAT_LIST_UPDATE", "nameplate1"); check("un monstre : la jauge", bars.nameplate1 ~= nil)
STATUS = nil; FireEvent("UNIT_THREAT_LIST_UPDATE", "nameplate1"); check("hors de sa liste de menace : pas de « 0 % »", bars.nameplate1 == nil)
ns:SetConfort("threatBar", false)
-- Tank : les couleurs s'inversent
ns.GetProfileKey = function() return "WARRIOR_PROT" end
ns:SetConfort("threatBar", true); THREAT[1], THREAT[3] = true, 100; FireEvent("UNIT_THREAT_LIST_UPDATE", "nameplate1"); b = bars.nameplate1
check("tank, le monstre est sur lui : verte", b and b._c[2] > 0.7 and b._c[1] < 0.5)
THREAT[1], THREAT[3] = false, 40; FireEvent("UNIT_THREAT_LIST_UPDATE", "nameplate1"); b = bars.nameplate1
check("tank, le monstre lui échappe : rouge", b and b._c[1] > 0.9 and b._c[2] < 0.3)
if fails > 0 then error(fails .. " échec(s)") end
print("JAUGE DE MENACE OK")
