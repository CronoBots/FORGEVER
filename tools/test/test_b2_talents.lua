-- Lot B2 : talents. L'ordre des points du plan en petites icônes sous les arbres (niveau de chaque point au survol), et le
-- texte du rang suivant d'un talent dans son infobulle (ta classe : tes arbres ; une autre : l'aperçu d'arbre du jeu,
-- lu hors combat, une fois).
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Test" }
local fails = 0
local function check(label, ok, why) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why ~= nil) and (" · " .. tostring(why)) or "")); if not ok then fails = fails + 1 end end
local ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()

-- Le jeu : aperçu d'arbre du guerrier (un nœud : Frappe héroïque améliorée, sort 12282, 3 rangs)
local views, combat = 0, false
function InCombatLockdown() return combat end
Constants = Constants or {}; Constants.TraitConsts = { VIEW_TRAIT_CONFIG_ID = -3 }
function GetSpecializationInfoForClassID(classID, i) return classID == 1 and i == 1 and 71 or nil end
C_ClassTalents = C_ClassTalents or {}
C_ClassTalents.InitializeViewLoadout = function(spec, level) views = views + 1; assert(spec == 71 and level == 60) end
C_ClassTalents.ViewLoadout = function(entries) return true end
C_Traits = C_Traits or {}
C_Traits.GetConfigInfo = function(c) if c == -3 then return { treeIDs = { 9 } } end end
C_Traits.GetTreeNodes = function(t) return t == 9 and { 101 } or {} end
C_Traits.GetNodeInfo = function(c, id) if c == -3 and id == 101 then return { ID = 101, entryIDs = { 5001 } } end end
C_Traits.GetEntryInfo = function(c, e) if e == 5001 then return { definitionID = 7001 } end end
C_Traits.GetDefinitionInfo = function(d) if d == 7001 then return { spellID = 12282 } end end
C_Traits.GetTraitDescription = function(e, r) if e == 5001 then return "Coût de Frappe héroïque réduit de " .. r .. " point(s) de rage." end end

-- Plan du guerrier : 2 points dans Frappe héroïque améliorée, 1 dans Déviation
local W = ns.TalentClassTrees("WARRIOR")
local function find(name) for _, e in ipairs(W.all) do if e.en == name then return e end end end
local ihs, defl = find("Improved Heroic Strike"), find("Deflection")
ns.TalentPlanClear("WARRIOR")
ns:ShowHub("talents"); RunTimers()
local hub = WFOHubFrame
hub.talTab = "plan"; hub.talClass = "WARRIOR"
ns:ShowHub("talents"); RunTimers()
local g = hub.talGrid
check("plan vide : une phrase pour expliquer", g.orderBar and g.orderBar:IsShown() and g.orderBar.empty:GetText():find("ordre", 1, true), g.orderBar and g.orderBar.empty:GetText())
ns.TalentPlanAdd("WARRIOR", ihs.code); ns.TalentPlanAdd("WARRIOR", defl.code); ns.TalentPlanAdd("WARRIOR", ihs.code)
ns:ShowHub("talents"); RunTimers()
local icons = {}
for _, b in ipairs(g.orderBar.icons) do if b:IsShown() then icons[#icons + 1] = b end end
check("ordre des points : une icône par point", #icons == 3, #icons)
check("1er point : niveau 10, Frappe héroïque 1/3", icons[1].level == 10 and icons[1].tname == ihs.name and icons[1].rank == 1 and icons[1].max == 3)
check("3e point : niveau 12, Frappe héroïque 2/3", icons[3].level == 12 and icons[3].rank == 2, icons[3].rank)
local lines = {}
local realAdd = GameTooltip.AddLine
GameTooltip.AddLine = function(self, t) lines[#lines + 1] = tostring(t) end
icons[2]._scripts.OnEnter(icons[2])
check("survol d'un point : son niveau et le talent", table.concat(lines, " / "):find("Niveau 11", 1, true) and table.concat(lines, " / "):find("1/5", 1, true), table.concat(lines, " / "))

-- Rang suivant : survol de la case de Frappe héroïque (2 points prévus sur 3)
local b
for _, x in ipairs(g.buttons) do if x.e == ihs then b = x end end
combat = true
lines = {}
b._scripts.OnEnter(b)
check("en combat : l'aperçu du jeu n'est pas ouvert", views == 0 and not table.concat(lines, " / "):find("Rang suivant", 1, true))
combat = false
lines = {}
b._scripts.OnEnter(b)
local all = table.concat(lines, " / ")
check("rang suivant (3/3) et son texte", all:find("Rang suivant (3/3)", 1, true) and all:find("réduit de 3 point", 1, true), all)
lines = {}
b._scripts.OnEnter(b)
check("aperçu lu une seule fois", views == 1, views)
-- Au rang maximum : pas de rang suivant
ns.TalentPlanAdd("WARRIOR", ihs.code); ns:ShowHub("talents"); RunTimers()
for _, x in ipairs(g.buttons) do if x.e == ihs then b = x end end
lines = {}
b._scripts.OnEnter(b)
check("rang maximum : pas de rang suivant", not table.concat(lines, " / "):find("Rang suivant", 1, true))
-- Talent sans point : l'infobulle du sort montre déjà le rang 1
local defb
for _, x in ipairs(g.buttons) do if x.e and x.e.en == "Improved Rend" then defb = x end end
lines = {}
defb._scripts.OnEnter(defb)
check("aucun point : pas de rang suivant en double", not table.concat(lines, " / "):find("Rang suivant", 1, true))

-- Ta classe : l'entrée lue dans tes arbres
local e = { name = "Esprit de l'aigle", spell = 19168, entry = 6001, max = 5 }
C_Traits.GetTraitDescription = function(en, r) if en == 6001 then return "Chance " .. r * 2 .. " %" end end
check("ta classe : rang suivant par ton arbre", ns.TalentNextRankText(nil, e, 2) == "Chance 6 %", ns.TalentNextRankText(nil, e, 2))

-- Les autres pages de talents : pas d'ordre des points
local realTrees = ns.TalentTrees
ns.TalentTrees = function() return { { tab = 1, name = "Arbre", spent = 0, talents = { { tab = 1, index = 1, name = "x", tier = 1, column = 1, rank = 0, max = 1 } } } } end
hub.talTab = "trees"; ns:ShowHub("talents"); RunTimers()
ns.TalentTrees = realTrees
check("hors du plan : pas d'ordre des points", not (g.orderBar and g.orderBar:IsShown()))
GameTooltip.AddLine = realAdd

print(fails == 0 and "TALENTS B2 OK" or (fails .. " échec(s)"))
if fails > 0 then os.exit(1) end
