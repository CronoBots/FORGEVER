dofile("tools/test/wowmock.lua")
ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER")
FireEvent("PLAYER_LOGIN")
RunTimers()
-- Équipement : pour chaque emplacement, un objet portable de niveau requis ~40 (dans la base)
local want = { [1]="INVTYPE_HEAD",[2]="INVTYPE_NECK",[3]="INVTYPE_SHOULDER",[15]="INVTYPE_CLOAK",[5]="INVTYPE_CHEST",[9]="INVTYPE_WRIST",[10]="INVTYPE_HAND",[6]="INVTYPE_WAIST",[7]="INVTYPE_LEGS",[8]="INVTYPE_FEET",[11]="INVTYPE_FINGER",[12]="INVTYPE_FINGER",[13]="INVTYPE_TRINKET",[14]="INVTYPE_TRINKET",[16]="INVTYPE_2HWEAPON",[18]="INVTYPE_RANGEDRIGHT" }
local used = {}
local ids = {}
for id in pairs(ns.ITEMS_DB) do ids[#ids+1] = id end
table.sort(ids)
for slot, loc in pairs(want) do
  for _, id in ipairs(ids) do
    local d = ns.DBItem(id)
    if d.loc == loc and d.req >= 38 and d.req <= 42 and ns:CanWear(d) and not used[id] then used[id] = true; EQUIPPED[slot] = LINK(id); break end
  end
end
-- Sacs : deux objets niveau 55-58
local n = 0
for _, id in ipairs(ids) do
  local d = ns.DBItem(id)
  if d.req >= 55 and d.req <= 58 and ns:CanWear(d) and (d.loc == "INVTYPE_LEGS" or d.loc == "INVTYPE_FINGER") and n < 3 then n = n + 1; BAGS[0][n] = LINK(id) end
end
FireEvent("PLAYER_EQUIPMENT_CHANGED"); FireEvent("BAG_UPDATE_DELAYED"); RunTimers()

local t0 = os.clock()
local report = ns:BuildReport()
local t1 = os.clock()
print(("Rapport : %.1f ms (1re fois, base de %d objets)"):format((t1-t0)*1000, ns.ITEMS_COUNT))
t0 = os.clock(); ns:BuildReport(); print(("Rapport : %.2f ms (en cache)"):format((os.clock()-t0)*1000))
print((report:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|H.-|h", ""):gsub("|h", "")))
-- Infobulle : 10 000 rafraîchissements
local tip = setmetatable({ _link = BAGS[0][1], lines = 0 }, { __index = { AddLine = function(s) s.lines = s.lines + 1 end } })
t0 = os.clock()
for i = 1, 10000 do TOOLTIP_POSTCALLS[1](tip) end
print(("Infobulle : %.4f ms par affichage (%d lignes)"):format((os.clock()-t0)*1000/10000, tip.lines/10000))
-- Sans cache (ancien comportement) : comparaison complète à chaque fois
t0 = os.clock()
for i = 1, 2000 do ns:InvalidateCaches("equip"); ns:CompareToEquipped(BAGS[0][1]) end
print(("Comparaison sans cache : %.4f ms"):format((os.clock()-t0)*1000/2000))
-- Quête
QUEST_CHOICES = { BAGS[0][1], BAGS[0][2] }
ns:CheckQuestRewards()
-- Butin
BAGS[0][5] = BAGS[0][3]
FireEvent("BAG_UPDATE_DELAYED"); RunTimers()
for _, m in ipairs(CHAT) do print("CHAT", (m:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""))) end
-- Commandes
SlashCmdList.WFOPTIMIZER("chercher"); SlashCmdList.WFOPTIMIZER("vendre"); SlashCmdList.WFOPTIMIZER("options"); SlashCmdList.WFOPTIMIZER("")
print("chat lines", #CHAT)
-- Repères : sacs et fiche du personnage
local cf = MockFrame.new("ContainerFrame1"); cf._id = 0; cf.size = 16; cf._shown = true
for j = 1, 16 do local b = MockFrame.new("ContainerFrame1Item" .. j); b._id = j end
CharacterFrame = MockFrame.new("CharacterFrame"); CharacterFrame._shown = true
for _, n in ipairs({"CharacterHeadSlot","CharacterLegsSlot","CharacterMainHandSlot"}) do MockFrame.new(n) end
PaperDollFrame = MockFrame.new()
ns:UpdateBagArrows()
print("flèche sac 1 :", ContainerFrame1Item1.WFOArrow and ContainerFrame1Item1.WFOArrow._shown, "sac 2 :", ContainerFrame1Item2.WFOArrow and ContainerFrame1Item2.WFOArrow._shown)
ns:UpdateCharacterSheet()
print("fiche tête case d'enchantement :", rawget(CharacterHeadSlot, "WFOEnchBox") and CharacterHeadSlot.WFOEnchBox._shown, "moyenne :", ns.avgText._text)
local t0 = os.clock(); for i = 1, 200 do ns:UpdateBagArrows() end; print(("Flèches des sacs : %.3f ms par mise à jour"):format((os.clock()-t0)*1000/200))
print("verrou tête :", CharacterHeadSlot.WFOLock._shown)
CHAT = {}
ns:ToggleLock(7)
print("rapport après verrou jambes contient Jambes ?", ns:BuildReport():find("Jambes : |c") ~= nil)
SlashCmdList.WFOPTIMIZER("zone"); SlashCmdList.WFOPTIMIZER("pawn"); SlashCmdList.WFOPTIMIZER("sauver")
SlashCmdList.WFOPTIMIZER('import ( Pawn: v1: "Test": Agility=2.5, HitRating=1.2, Ap=1 )')
ROLL_LINK = BAGS[0][2]; FireEvent("START_LOOT_ROLL", 1)
ns:InitMinimap(); WFOMinimapButton._scripts.OnEnter(WFOMinimapButton)
print("vendre (8309 protégé par set) :", #ns:JunkItems())
for _, m in ipairs(CHAT) do print("CHAT", (m:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|H.-|h", ""):gsub("|h", ""))) end
assert(report:find("%S"), "ÉCHEC rapport vide")
assert(tip.lines > 0, "ÉCHEC infobulle vide")
assert(CharacterHeadSlot.WFOEnchBox and CharacterHeadSlot.WFOEnchBox._shown, "ÉCHEC repère d'enchantement de la tête")
assert(not ns:BuildReport():find("Jambes : |c"), "ÉCHEC emplacement verrouillé encore conseillé")
print("OK chasseur : rapport, infobulle, repères, verrou")
