-- Bouton de cible des quêtes du journal (18/12/2026, QuetesCible.lua) : le monstre à tuer ou le porteur de l'objet, sa
-- chance, un clic qui le cible (macro du bouton sécurisé), le clic droit pour le suivant ; rien changé en combat.
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 10, faction = "Horde", name = "Drakotan" }
NEW_PLAYER = true
COMBAT = false
InCombatLockdown = function() return COMBAT end
local LOG = { { questID = 789, title = "Piqûre de scorpide" }, { questID = 788, title = "Cortège de cendres" } }
local OBJ = {
  [789] = { { type = "item", text = "Queue de scorpide : 3/10", finished = false, numFulfilled = 3, numRequired = 10 } },
  [788] = { { type = "monster", text = "Tigre des savanes tué : 2/5", finished = false, numFulfilled = 2, numRequired = 5 } },
}
C_QuestLog = C_QuestLog or {}
C_QuestLog.GetNumQuestLogEntries = function() return #LOG end
C_QuestLog.GetInfo = function(i) return LOG[i] end
C_QuestLog.GetQuestObjectives = function(q) return OBJ[q] end
C_QuestLog.IsComplete = function() return false end
C_Item = C_Item or {}
C_Item.GetItemNameByID = function(id) if id == 4862 then return "Queue de scorpide" end end
C_Item.GetItemIconByID = function() return 134321 end
local NAMES = { [3124] = "Scorpide ouvrier", [3281] = "Scorpide guerrier" }
local TAXI, SUPER = false, nil
UnitOnTaxi = function() return TAXI end
C_SuperTrack = { GetSuperTrackedQuestID = function() return SUPER end }
local plates = {}
C_NamePlate = { GetNamePlates = function() return plates end, GetNamePlateForUnit = function() end }
local UNITS = {}
UnitName = function(u) if UNITS[u] then return UNITS[u] end return "Drakotan" end
UnitIsDead = function() return false end
MockFrame.SetAttribute = function(s, k, v) assert(not COMBAT, "attribut changé en combat"); local a = rawget(s, "_attr") or {}; s._attr = a; a[k] = v end
MockFrame.GetAttribute = function(s, k) local a = rawget(s, "_attr"); return a and a[k] end
ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
ns._ClientNpcName = function(id) return NAMES[id] end
local fails = 0
local function check(label, ok, why) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why ~= nil) and (" · " .. tostring(why)) or "")); if not ok then fails = fails + 1 end end
local C = ns._Cible

check("nom dans un objectif à tuer (français)", ns._QuestKillName("Sanglier tacheté tué : 3/8") == "Sanglier tacheté")
check("nom dans un objectif à tuer (anglais)", ns._QuestKillName("Mottled Boar slain: 3/8") == "Mottled Boar" and ns._QuestKillName("3/8 Mottled Boar slain") == "Mottled Boar")
check("autre phrase : rien (on ne cible que ce qu'on sait nommer)", ns._QuestKillName("Péon réveillé : 1/5") == nil)

check("coupé au départ : pas de bouton", ns:ConfortOn("questTarget") == false and C.button() == nil)
ns:SetConfort("questTarget", true); RunTimers()
local b = C.button()
check("allumé : bouton montré", b and b._shown)
local L = C.list()
check("trois cibles : les deux porteurs et le monstre à tuer", #L == 3, #L)
check("le porteur le plus généreux d'abord, avec sa chance", L[1].name == "Scorpide guerrier" or L[1].name == "Scorpide ouvrier")
check("texte : objet, progression et chance", (b.info._text or ""):find("^Queue de scorpide 3/10 · ≈ %d+ %%$"), b.info._text)
check("clic : macro qui cible ce monstre", (b:GetAttribute("macrotext1") or ""):find("/targetexact " .. L[1].name, 1, true) and b:GetAttribute("type1") == "macro")
-- Quête suivie à l'écran : passe devant
SUPER = 788; ns._Cible.draw()
check("quête suivie d'abord", C.list()[1].name == "Tigre des savanes" and (b.info._text or ""):find("2/5"), b.info._text)
check("monstre à tuer : macro", (b:GetAttribute("macrotext1") or ""):find("/targetexact Tigre des savanes", 1, true))
-- Clic droit : le suivant ; en combat rien ne change
local f = b:GetScript("PostClick")
f(b, "RightButton")
check("clic droit : le suivant", C.pick() == 2 and (b:GetAttribute("macrotext1") or ""):find(C.list()[2].name, 1, true))
COMBAT = true; f(b, "RightButton"); check("en combat : garde sa cible", C.pick() == 2); COMBAT = false
-- Un monstre en vue passe devant tout, et le bouton brille
plates = { { namePlateUnitToken = "nameplate1" } }; UNITS.nameplate1 = "Scorpide ouvrier"
ns._Cible.draw()
check("monstre en vue : choisi et halo", C.list()[1].name == "Scorpide ouvrier" and b.glow._shown)
plates = {}
-- Objectif fini : sa cible part
OBJ[789][1].finished = true; ns._Cible.draw()
check("objectif fini : plus ses porteurs", #C.list() == 1 and C.list()[1].name == "Tigre des savanes")
OBJ[788][1].finished = true; ns._Cible.draw()
check("plus rien à faire : bouton caché", not b._shown)
OBJ[788][1].finished = false
TAXI = true; ns._Cible.draw(); check("en vol : caché", not b._shown); TAXI = false
ns:SetConfort("questTarget", false); RunTimers(); check("option coupée : caché", not b._shown)
print(fails == 0 and "OK bouton de cible" or ("ÉCHEC " .. fails))
if fails > 0 then os.exit(1) end
