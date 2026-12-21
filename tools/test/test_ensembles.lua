-- Ensembles d'équipement par spé : retenus, remis d'un clic (bagues et armes comprises), suite après un combat, flèche bleue
-- des sacs, changement de spé retenu et proposé, pièces jamais vendues
dofile("tools/test/wowmock.lua")
CLOCK = 1000
function GetTime() return CLOCK end
local CLIENT_STATS, INSTANT = {}, {}
C_Item = C_Item or {}
local KEYS = { AGI = "ITEM_MOD_AGILITY_SHORT", STR = "ITEM_MOD_STRENGTH_SHORT", INT = "ITEM_MOD_INTELLECT_SHORT", STA = "ITEM_MOD_STAMINA_SHORT" }
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers(); RunTimers()
local fails = 0
local function check(label, ok, extra) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and extra ~= nil) and (" : " .. tostring(extra)) or "")); if not ok then fails = fails + 1 end end
local function chat(text) for _, m in ipairs(SCREEN) do if tostring(m):find(text, 1, true) then return true end end return false end

-- Objets de la base, portables par un chasseur : les meilleurs de chaque emplacement
local byLoc = {}
for id in pairs(ns.ITEMS_DB) do
  local d = ns.DBItem(id)
  if d and ns:CanWear(d, 60) and ns:IsOpen(d) and d.q >= 3 then byLoc[d.loc] = byLoc[d.loc] or {}; table.insert(byLoc[d.loc], id) end
end
local KEY = "HUNTER_MM"
for _, l in pairs(byLoc) do
  table.sort(l, function(a, b)
    local x, y = ns:ScoreItem(LINK(a), { profileKey = KEY, intrinsic = true }) or 0, ns:ScoreItem(LINK(b), { profileKey = KEY, intrinsic = true }) or 0
    if x ~= y then return x > y end return a < b end)
end
local function L(loc, i, ench) return LINK(byLoc[loc][i], ench) end

-- Curseur et emplacements du jeu
local cursor
function ClearCursor() cursor = nil end
function CursorHasItem() return cursor ~= nil end
function GetCursorInfo() if cursor then return "item", ns.GetItemID(cursor.link) end end
function SpellIsTargeting() return false end
C_Container.PickupContainerItem = function(b, s) if BAGS[b][s] then cursor = { link = BAGS[b][s], bag = b, slot = s } end end
function PickupInventoryItem(s) if EQUIPPED[s] then cursor = { link = EQUIPPED[s], from = s } end end
local function moved() ns:InvalidateCaches("equip"); ns:InvalidateCaches("bags") end
function EquipCursorItem(t)
  if not cursor then return end
  local old = EQUIPPED[t]
  EQUIPPED[t] = cursor.link
  if cursor.from then EQUIPPED[cursor.from] = old else BAGS[cursor.bag][cursor.slot] = old end
  cursor = nil; moved()
end

-- Deux équipements
local A = { [1] = L("INVTYPE_HEAD", 1), [5] = L("INVTYPE_CHEST", 1) or L("INVTYPE_ROBE", 1), [11] = L("INVTYPE_FINGER", 1), [12] = L("INVTYPE_FINGER", 2), [13] = L("INVTYPE_TRINKET", 1), [16] = L("INVTYPE_2HWEAPON", 1) }
local B = { [1] = L("INVTYPE_HEAD", 20), [5] = L("INVTYPE_CHEST", 20), [11] = L("INVTYPE_FINGER", 20), [12] = L("INVTYPE_FINGER", 1), [13] = L("INVTYPE_TRINKET", 1), [16] = L("INVTYPE_2HWEAPON", 5) }
for s, l in pairs(A) do EQUIPPED[s] = l end
moved()
ns:SetOverride(KEY)
check("rien d'enregistré", ns:GearSet(KEY) == nil and #ns:GearSets() >= 3)
ns:SaveEquipmentSet()
check("enregistré pour ma spé", ns:GearSet(KEY) and ns:GearSet(KEY).s[1] == A[1] and ns:GearSetWorn(KEY) and chat("enregistré."))

-- On porte autre chose ; A est dans les sacs. La bague commune est passée dans l'autre emplacement
local i = 0
BAGS[0] = {}
for s in pairs(A) do EQUIPPED[s] = nil end
for s, l in pairs(B) do EQUIPPED[s] = l end
for s, l in pairs(A) do if s ~= 11 and s ~= 13 then i = i + 1; BAGS[0][i] = l end end
moved()
local queue, missing, ok, total = ns:GearSetPlan(KEY)
check("reste à changer : tête, torse, une bague, arme", #queue == 4 and #missing == 0 and ok == 2 and total == 6, #queue .. " " .. #missing .. " " .. ok .. "/" .. total)
SCREEN = {}
ns:WearGearSet(KEY); RunTimers()
check("remis d'un clic", EQUIPPED[1] == A[1] and EQUIPPED[5] == A[5] and EQUIPPED[16] == A[16] and ns:GearSetWorn(KEY) and chat("4 pièces changées"), table.concat(SCREEN, " / "))
check("les deux bagues, sans en perdre une", (EQUIPPED[11] == A[11] and EQUIPPED[12] == A[12]) or (EQUIPPED[11] == A[12] and EQUIPPED[12] == A[11]))
SCREEN = {}; ns:WearGearSet(KEY); RunTimers(); check("déjà porté : dit", chat("Tu portes déjà"))
-- Lien changé par le niveau ou la spé du personnage : la même pièce
EQUIPPED[1] = A[1]:gsub(":60:", ":60:253"); moved(); check("même pièce malgré un lien différent", ns:GearSetWorn(KEY))
EQUIPPED[1] = A[1]; moved()

-- Pièce à la banque
EQUIPPED[1] = B[1]; for s = 1, 16 do if BAGS[0][s] == B[1] then BAGS[0][s] = nil end end
moved(); SCREEN = {}
local _, miss = ns:GearSetPlan(KEY); check("pièce absente : signalée", #miss == 1 and miss[1] == A[1])
ns:WearGearSet(KEY); RunTimers(); check("et nommée au joueur", chat("Introuvable dans tes sacs"))
BAGS[0][10] = A[1]; moved()

-- Combat : gardé pour après
local combat = true
InCombatLockdown = function() return combat end
SCREEN = {}; ns:WearGearSet(KEY); RunTimers(); check("en combat : rien ne bouge, c'est dit", EQUIPPED[1] == B[1] and chat("sera mis juste après"))
combat = false; FireEvent("PLAYER_REGEN_ENABLED"); RunTimers(); RunTimers(); check("fin du combat : mis tout seul", EQUIPPED[1] == A[1])
FireEvent("PLAYER_REGEN_ENABLED"); SCREEN = {}; RunTimers(); check("une seule fois", #SCREEN == 0)

-- Emplacement verrouillé : laissé
EQUIPPED[1] = B[1]; BAGS[0][10] = A[1]; moved()
ns:Locked()[1] = true; local q1 = ns:GearSetPlan(KEY); check("emplacement verrouillé : laissé tel quel", #q1 == 0)
ns:Locked()[1] = nil

-- Une meilleure pièce portée dans ma spé prend sa place dans l'ensemble ; une moins bonne, non
ns:SaveGearSet(KEY); check("enregistré avec la tête moins bonne", ns:GearSet(KEY).s[1] == B[1])
EQUIPPED[1] = A[1]; moved(); ns:FreshenGearSet(); check("meilleure tête : l'ensemble suit", ns:GearSet(KEY).s[1] == A[1])
EQUIPPED[1] = B[1]; moved(); ns:FreshenGearSet(); check("moins bonne : l'ensemble garde la meilleure", ns:GearSet(KEY).s[1] == A[1])

-- Flèche bleue : améliore l'ensemble d'une autre spé
local OTHER = "HUNTER_BM"
EQUIPPED[1] = A[1]; moved()
ns:ForgetGearSet(KEY); ns.db.gearSets[ns.charKey][OTHER] = { s = { [1] = B[1], [5] = A[5] }, t = 1 }; ns:_SetsTouched()
local k, d, pct = ns:OtherSetGain(A[1]); check("meilleure que la pièce de l'autre spé", k == OTHER and d > 0 and pct > 0, tostring(k))
check("déjà dans l'ensemble : pas de flèche", ns:OtherSetGain(B[1]) == nil and ns:OtherSetGain(A[5]) == nil)
check("ma propre spé n'est pas concernée", (function() ns:SetOverride(OTHER); local r = ns:OtherSetGain(A[1]); ns:SetOverride(KEY); return r == nil end)())
local seen
local cf = MockFrame.new("ContainerFrame1"); cf._id = 0; cf.size = 1; cf._shown = true
local b = MockFrame.new("ContainerFrame1Item1"); b._id = 1
local t = b:CreateTexture(); rawset(t, "SetVertexColor", function(_, r, g, bl) seen = (r < 0.5 and bl == 1) and "bleue" or (bl == 0 and "jaune" or "verte") end); rawset(t, "SetDesaturated", function() end); rawset(t, "wfoLighter", false); rawset(b, "WFOArrow", t)
BAGS[0] = { A[1] }; EQUIPPED[1] = A[1]; moved()
ns:UpdateBagArrows(); check("flèche bleue dans le sac", t._shown and seen == "bleue", tostring(seen))
ns.opts.setArrows = false; ns:UpdateBagArrows(); check("option coupée : plus de flèche", not t._shown); ns.opts.setArrows = true

-- Jamais vendu
check("pièce d'un ensemble : protégée de la vente", ns.KeptItem(ns.GetItemID(B[1])) == "ensemble" and ns:EquipmentSetItemIDs()[ns.GetItemID(B[1])])

-- Changement de spé : l'équipement quitté est retenu, celui de la nouvelle est proposé
ns.db.gearSets[ns.charKey] = {}; ns:_SetsTouched(); ns:SetOverride(nil)
local key, group = "HUNTER_MM", 1
ns.DetectProfileKey = function(self) self._detectedByPoints = true; self._detectedTree = key == "HUNTER_MM" and 2 or 1; return key end
C_SpecializationInfo = C_SpecializationInfo or {}; C_SpecializationInfo.GetActiveSpecGroup = function() return group end
local function swap(k2, g2) key, group = k2, g2; ns:InvalidateCaches("profil"); FireEvent("ACTIVE_TALENT_GROUP_CHANGED"); RunTimers() end
ns:InvalidateCaches("profil"); ns._SetsChanged()
for s in pairs(EQUIPPED) do EQUIPPED[s] = nil end
for s, l in pairs(A) do EQUIPPED[s] = l end
BAGS[0] = {}; i = 0; for s, l in pairs(B) do if s ~= 12 and s ~= 13 then i = i + 1; BAGS[0][i] = l end end
moved()
swap("HUNTER_BM", 2)
check("spé quittée : son équipement est retenu", ns:GearSet("HUNTER_MM") and ns:GearSet("HUNTER_MM").auto and ns:GearSet("HUNTER_MM").s[1] == A[1])
check("première fois dans l'autre spé : rien à proposer", not (ns._SetPrompt and ns._SetPrompt:IsShown()))
swap("HUNTER_MM", 1)
check("revenu sans avoir changé d'équipement : pas retenu pour l'autre", ns:GearSet("HUNTER_BM") == nil)
swap("HUNTER_BM", 2)
for s in pairs(EQUIPPED) do EQUIPPED[s] = nil end
for s, l in pairs(B) do EQUIPPED[s] = l end
BAGS[0] = {}; i = 0; for s, l in pairs(A) do if s ~= 11 and s ~= 13 then i = i + 1; BAGS[0][i] = l end end
moved()
local realAfter = C_Timer.After
C_Timer.After = function(sec, fn) if sec < 20 then realAfter(sec, fn) end end -- (la proposition ne se referme pas ici)
swap("HUNTER_MM", 1)
C_Timer.After = realAfter
check("de retour : l'autre équipement retenu, le mien proposé", ns:GearSet("HUNTER_BM") and ns._SetPrompt and ns._SetPrompt:IsShown() and ns._SetPrompt.key == "HUNTER_MM", ns._SetPrompt and ns._SetPrompt.key)
if ns._SetPrompt then ns._SetPrompt.go._scripts.OnClick(ns._SetPrompt.go); RunTimers(); check("un clic : mis", ns:GearSetWorn("HUNTER_MM") and not ns._SetPrompt:IsShown()) end

-- Page Équipement : menu et résumé
ns:ShowHub("gear"); RunTimers()
check("résumé : une ligne par ensemble", #ns:GearSetLines() == 2, #ns:GearSetLines())
local btn = WFOHubFrame.toolButtons[1]
SCREEN = {}
local okPick, errPick = pcall(PickChoice, btn, "Survie")
RunTimers(); check("menu : une spé sans ensemble, le meilleur des sacs", okPick, errPick)
for n, fn in pairs(SlashCmdList) do if tostring(n):find("W") or tostring(n):find("F") then pcall(fn, "ensemble bêtes") end end
RunTimers(); check("/wfo ensemble bêtes : mis", ns:GearSetWorn("HUNTER_BM"), table.concat(SCREEN, " / "))

-- Pièce que l'addon ne sait pas chiffrer (effet sans statistiques) : jamais remplacée dans un ensemble enregistré à la main
ns.db.gearSets[ns.charKey] = {}; ns:_SetsTouched(); ns:SetOverride(KEY)
local effet, chiffre
for _, id in ipairs(byLoc.INVTYPE_TRINKET) do
  local v = ns:ScoreItem(LINK(id), { profileKey = KEY, intrinsic = true }) or 0
  if v <= 0 then effet = effet or LINK(id) else chiffre = chiffre or LINK(id) end
end
for s in pairs(EQUIPPED) do EQUIPPED[s] = nil end
EQUIPPED[1], EQUIPPED[13], EQUIPPED[14] = A[1], effet, nil; moved(); ns:SaveGearSet(KEY)
ns.db.gearSets[ns.charKey][KEY].s[14] = effet
EQUIPPED[13] = chiffre; moved(); ns:FreshenGearSet()
check("bijou à effet : gardé dans l'ensemble", ns:GearSet(KEY).s[13] == effet and ns:GearSet(KEY).s[14] == effet)
ns:SetOverride("HUNTER_BM"); check("et pas de flèche bleue contre lui", ns:OtherSetGain(chiffre) == nil); ns:SetOverride(KEY)

-- Deux clics de suite sur deux ensembles : le dernier l'emporte, entier
for s in pairs(EQUIPPED) do EQUIPPED[s] = nil end
BAGS[0] = {}
local slots = { [1] = "INVTYPE_HEAD", [3] = "INVTYPE_SHOULDER", [9] = "INVTYPE_WRIST", [10] = "INVTYPE_HAND", [6] = "INVTYPE_WAIST", [7] = "INVTYPE_LEGS", [8] = "INVTYPE_FEET" }
local X, Y = {}, {}
for s, loc in pairs(slots) do X[s], Y[s] = L(loc, 3), L(loc, 4) end
for s, l in pairs(X) do EQUIPPED[s] = l end; moved(); ns:SaveGearSet("HUNTER_MM")
for s, l in pairs(Y) do EQUIPPED[s] = l end; moved(); ns:SaveGearSet("HUNTER_BM")
i = 0; for _, l in pairs(X) do i = i + 1; BAGS[0][i] = l end; moved()
SCREEN = {}; ns:WearGearSet("HUNTER_MM"); C_Timer.After(0.4, function() ns:WearGearSet("HUNTER_BM") end); RunTimers()
check("deux clics de suite : le dernier ensemble, entier, annoncé une fois", ns:GearSetWorn("HUNTER_BM") and #SCREEN == 1, table.concat(SCREEN, " / "))

-- Équipement changé juste après le changement de spé : c'est celui d'avant qui est retenu
ns.db.gearSets[ns.charKey]["HUNTER_MM"] = nil; ns:SetOverride(nil)
for s in pairs(slots) do EQUIPPED[s] = X[s] end
BAGS[0] = {}; i = 0; for _, l in pairs(Y) do i = i + 1; BAGS[0][i] = l end; moved()
key, group = "HUNTER_MM", 1; ns:InvalidateCaches("profil"); ns._SetsChanged()
key, group = "HUNTER_BM", 2; ns:InvalidateCaches("profil"); FireEvent("ACTIVE_TALENT_GROUP_CHANGED")
C_Timer.After(1.5, function() ns:WearGearSet("HUNTER_BM") end); RunTimers()
local kept, n = ns:GearSet("HUNTER_MM"), 0
for s in pairs(slots) do if kept and kept.s[s] == X[s] then n = n + 1 end end
check("l'équipement de la spé quittée est retenu entier", n == 7, n)
-- Rubrique du sac à toi (21/12/2026, « remettre directement tout mon stuff pvp ») : tout mis d'un clic, puis la tenue d'avant
do
  for s in pairs(EQUIPPED) do EQUIPPED[s] = nil end
  local pve = { [1] = L("INVTYPE_HEAD", 5), [6] = L("INVTYPE_WAIST", 5), [8] = L("INVTYPE_FEET", 5), [11] = L("INVTYPE_FINGER", 5), [12] = L("INVTYPE_FINGER", 6), [16] = L("INVTYPE_2HWEAPON", 6) }
  local pvp = { [1] = L("INVTYPE_HEAD", 9), [8] = L("INVTYPE_FEET", 9), [11] = L("INVTYPE_FINGER", 9), [12] = L("INVTYPE_FINGER", 10), [16] = L("INVTYPE_2HWEAPON", 9) }
  for s, l in pairs(pve) do EQUIPPED[s] = l end
  -- (les bottes JcJ déjà aux pieds)
  EQUIPPED[8] = pvp[8]
  BAGS[0] = { pvp[1], pvp[11], pvp[12], pvp[16], pve[8] }; moved()
  local mineIds = {}
  for _, l in pairs(pvp) do mineIds[ns.GetItemID(l)] = true end
  local function inside(id) return mineIds[id] == true end
  local function wears(set) for s, l in pairs(set) do local e = EQUIPPED[s]; if s == 11 or s == 12 then if EQUIPPED[11] ~= l and EQUIPPED[12] ~= l then return false, s end elseif e ~= l then return false, s end end return true end
  local count = #ns:GearSets()
  check("rubrique : « Mettre »", ns:SectionGear("c1", inside) == "wear")
  SCREEN = {}
  local wasCombat = InCombatLockdown; InCombatLockdown = function() return true end
  ns:WearSection("c1", "Équipement PVP", inside); RunTimers()
  check("en combat : rien ne bouge, ce sera après", EQUIPPED[1] == pve[1] and chat("sera mis juste après"))
  ns:SectionGear("c1", inside) -- (le sac se refait entre-temps)
  InCombatLockdown = wasCombat; FireEvent("PLAYER_REGEN_ENABLED"); RunTimers()
  local okW, at = wears(pvp)
  check("tout l'équipement JcJ mis, le reste gardé", okW and EQUIPPED[6] == pve[6], at)
  check("le nom de la rubrique est dit", chat("Équipement PVP"), table.concat(SCREEN, " / "))
  check("rubrique : « Remettre »", ns:SectionGear("c1", inside) == "back")
  check("les ensembles cachés ne sont pas dans la liste", #ns:GearSets() == count)
  check("la tenue d'avant n'est jamais vendue", ns:InGearSet(ns.GetItemID(pve[1])))
  ns:WearSection("c1", "Équipement PVP", inside); RunTimers()
  check("tenue d'avant remise", EQUIPPED[1] == pve[1] and EQUIPPED[16] == pve[16] and (EQUIPPED[11] == pve[11] or EQUIPPED[12] == pve[11]) and (EQUIPPED[11] == pve[12] or EQUIPPED[12] == pve[12]), table.concat(SCREEN, " / "))
  check("de nouveau « Mettre », rien d'autre retenu", ns:SectionGear("c1", inside) == "wear" and ns:GearSet("b:c1") == nil)
  check("rubrique sans équipement : pas de bouton", ns:SectionGear("c2", function() return false end) == nil)
end
if fails > 0 then print("LUA ERROR " .. fails .. " échec(s)"); os.exit(1) end
