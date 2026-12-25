-- Audit du 25/12/2026, moteur de notation : tête de liste d'une seule main, main gauche d'un tank, listes par niveau notées
-- comme l'infobulle, variantes, ensembles enregistrés, équipement automatique, verrous, infobulle.
dofile("tools/test/wowmock.lua")
local fails = 0
local function check(label, ok) print((ok and "OK     " or "ÉCHEC  ") .. label); if not ok then fails = fails + 1 end end
local dual, COMBAT = true, false
function CanDualWield() return dual end
function InCombatLockdown() return COMBAT end
local ns
local function start(class, level)
  WFO_DB, EVENT_FRAMES, TIMERS, SCREEN = nil, {}, {}, {}
  for k in pairs(EQUIPPED) do EQUIPPED[k] = nil end
  BAGS = { [0] = {} }
  PLAYER = { class = class, level = level or 60, faction = "Horde", name = "Testeur" }
  ns = LoadAddon("FORGEVER")
  FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers(); RunTimers()
end
local function wear(t, bags)
  for k in pairs(EQUIPPED) do EQUIPPED[k] = nil end
  for k, v in pairs(t) do EQUIPPED[k] = v end
  BAGS = { [0] = bags or {} }
  ns:InvalidateCaches()
end
local function near(a, b) return math.abs((a or 0) - (b or 0)) < 0.01 end
local function intrinsic(id, key) return ns:ScoreItem("wfo:" .. id, { profileKey = key, intrinsic = true }) end

---------------------------------------------------------------------------
print("== moteur-01 : le choix « main gauche » des guides")
start("ROGUE")
local key = "ROGUE_COMBAT"
ns:SetOverride(key)
local AXE, FEL = 871, 12590 -- Flurry Axe (tête de la liste main gauche), Felstriker
check("(cas de départ) l'arme est en tête de la liste main gauche seulement",
  ns:IsRankBis(AXE, key) and ns.BIS_CONSENSUS[key].oh[1][1] == AXE and ns.BIS_CONSENSUS[key].mh[1][1] ~= AXE)
-- (main gauche déjà tenue par la meilleure arme possible : seule la main droite est en jeu)
local ohBest, obs
for id in pairs(ns.ITEMS_DB) do
  local d = ns.DBItem(id)
  if d.loc == "INVTYPE_WEAPON" and id ~= AXE and id ~= FEL and ns:CanWear(d) then
    local s = ns:ScoreItem("wfo:" .. id, { slot = 17, profileKey = key })
    if s and (not obs or s > obs) then ohBest, obs = id, s end
  end
end
wear({ [16] = LINK(FEL), [17] = LINK(ohBest) }, { LINK(AXE) })
local raw = intrinsic(AXE, key)
check("main droite : sa valeur propre, sans plancher", ns:ScoreItem("wfo:" .. AXE, { slot = 16, profileKey = key }) <= raw + 0.01)
check("classement « Une main » : reste une tête de liste", ns:SlotRank("wfo:" .. AXE, key) == 1)
check("main gauche : le plancher des guides reste", ns:BisFloor("wfo:" .. AXE, key, { slot = 17 }) ~= nil)
check("tête de la main droite : toujours première", ns:SlotRank("wfo:" .. ns.BIS_CONSENSUS[key].mh[1][1], key) == 1)
local moved = false
for _, c in ipairs(ns:ComputeBestSet(key).changes) do if c.target == 16 then moved = true end end
check("« Équiper le meilleur » garde l'arme de main droite", not moved)

---------------------------------------------------------------------------
print("== moteur-18 : main droite verrouillée")
ns:Locked()[16] = true
check("voleur : une arme à une main peut encore aller en main gauche", not ns:AllSlotsLocked("INVTYPE_WEAPON"))
check("arme de main droite seule : tout est verrouillé", ns:AllSlotsLocked("INVTYPE_WEAPONMAINHAND"))
dual = false
check("sans les deux armes : tout est verrouillé", ns:AllSlotsLocked("INVTYPE_WEAPON"))
dual = true
ns:Locked()[17] = true
check("les deux mains verrouillées : tout est verrouillé", ns:AllSlotsLocked("INVTYPE_WEAPON"))
ns:Locked()[16], ns:Locked()[17] = nil, nil

---------------------------------------------------------------------------
print("== moteur-04 : arcanes en points")
for _, e in ipairs(ns.EnchantList()) do
  if e.nameEN == "Arcanum of Rapidity" then check("Rapidité : 1 % de hâte", e.stats.HASTE == 10 and ns:EnchantStatsText(e):find("+1 %", 1, true) ~= nil) end
  if e.nameEN == "Arcanum of Protection" then check("Protection : 1 % d'esquive, comme sur les objets (12)", e.stats.DODGE == 12) end
end

---------------------------------------------------------------------------
print("== moteur-02 : tenu en main gauche, spé à bouclier")
start("PALADIN")
ns:SetOverride("PALADIN_PROT")
local held, shield, oneH
for id in pairs(ns.ITEMS_DB) do
  local d = ns.DBItem(id)
  if d.src ~= "" and ns:CanWear(d) then
    if d.loc == "INVTYPE_HOLDABLE" and (not held or id < held) then held = id end
    if d.loc == "INVTYPE_SHIELD" and (not shield or id < shield) then shield = id end
    if d.loc == "INVTYPE_WEAPON" and (not oneH or id < oneH) then oneH = id end
  end
end
wear({ [16] = LINK(oneH), [17] = LINK(shield) })
check("jamais comparé au bouclier porté", ns:CompareToEquipped("wfo:" .. held, "PALADIN_PROT") == nil)
check("un autre bouclier se compare toujours", ns:CompareToEquipped("wfo:12602", "PALADIN_PROT") ~= nil)

---------------------------------------------------------------------------
print("== moteur-03 : listes par niveau notées comme l'infobulle")
start("HUNTER")
local n, bad = 0, 0
for _, g in ipairs(ns:LevelTop("HUNTER", "HUNTER_MM", 51, 60)) do
  for i = 1, math.min(10, #g.list) do
    local x = g.list[i]
    local w = ns._WeightsAt("HUNTER_MM", 60, ns:GetWeights("HUNTER_MM", true)) or ns:GetWeights("HUNTER_MM", true)
    n = n + 1
    ns.PROFILES.HUNTER_MM.w, w = w, ns.PROFILES.HUNTER_MM.w
    ns.valGen = ns.valGen + 1
    if not near(x.s, intrinsic(x.d.id, "HUNTER_MM")) then bad = bad + 1; print("   écart", g.key, x.d.id, x.s, intrinsic(x.d.id, "HUNTER_MM")) end
    ns.PROFILES.HUNTER_MM.w = w
  end
end
check("mêmes notes que ScoreItem (" .. n .. " pièces)", n > 50 and bad == 0)
local w = ns:GetWeights("HUNTER_MM")
local bow, sword = ns.DBItem(2825), ns.DBItem(1728)
check("arme de mêlée d'un tireur : DPS au dixième", ns:StatsScore({ DPS = 50 }, "HUNTER_MM", w, sword) * 10 - ns:StatsScore({ DPS = 50 }, "HUNTER_MM", w, bow) < 0.01)
check("effet de l'arme à distance compté", ns:StatsScore({ PROC = 5 }, "HUNTER_MM", w, bow) > 0)
check("sans objet donné : comme avant (bonus d'ensemble, enchantements)", near(ns:StatsScore({ DPS = 50 }, "HUNTER_MM", w), 50 * w.DPS))

---------------------------------------------------------------------------
print("== moteur-06 : meilleure variante selon les poids demandés")
start("PRIEST")
key = ns:GetProfileKey()
local base = ns:GetWeights(key)
local w30 = ns._WeightsAt(key, 30, base)
local diff, same = 0, 0
for id in pairs(ns.VARIANT_ITEMS) do
  local a, b = ns:VariantBest(id, key), ns:VariantBest(id, key, w30)
  local c = ns:VariantBest(id, key)
  if a and b and a.list ~= b.list then diff = diff + 1 end
  if (a and a.list) ~= (c and c.list) then same = same + 1 end
end
check("d'autres poids donnent leur propre variante (" .. diff .. " objets)", diff > 0)
check("et ne changent pas celle de ta spé", same == 0)

---------------------------------------------------------------------------
print("== moteur-07 : adaptation au niveau faite une seule fois")
start("WARRIOR", 30)
ns.db.confort = ns.db.confort or {}
local function tops(on)
  ns.db.confort.levelWeights = on; ns:InvalidateCaches()
  local t = {}
  for _, g in ipairs(ns:LevelTop("WARRIOR", "WARRIOR_ARMS", 31, 40)) do for i = 1, math.min(5, #g.list) do t[#t + 1] = g.key .. g.list[i].d.id end end
  return table.concat(t, " ")
end
local off, on = tops(false), tops(true)
check("(l'option change bien tes poids)", ns:GetWeights("WARRIOR_ARMS").STA ~= ns:GetWeights("WARRIOR_ARMS", true).STA)
check("la liste 31-40 est la même, option allumée ou coupée", off == on and #on > 0)

---------------------------------------------------------------------------
print("== moteur-05 et 11 : ensembles enregistrés")
start("DRUID")
key = ns:GetProfileKey()
local function vlink(id, list, name) return "|cff1eff00|Hitem:" .. id .. "::::::::60::::1:" .. list .. ":::::|h[" .. name .. "]|h|r" end
local vs = ns.VariantsOf(8213)
local LA, LB = vlink(8213, vs[1].list, "Bottes A"), vlink(8213, vs[2].list, "Bottes B")
wear({ [8] = LA }); ns:SaveGearSet(key)
wear({ [8] = LINK(11822) }, { LB, LA })
local q = ns:GearSetPlan(key)
check("la bonne variante est prise, même rangée après l'autre", #q == 1 and q[1].link == LA)
wear({ [8] = LB }, { LA })
check("l'autre variante sur toi : l'ensemble n'est pas complet", not ns:GearSetWorn(key))
wear({ [8] = LA }, { LB })
check("la bonne sur toi : complet", ns:GearSetWorn(key))
wear({}, { LA, LB })
check("les deux variantes sont proposées pour une case", #ns:OwnedForSlot(8) == 2)
wear({ [8] = (LA:gsub("::::::::60:", "::::::::58:")) })
check("le niveau écrit dans le lien ne change pas la pièce", ns:GearSetWorn(key))
-- choix d'une arme à deux mains
local two, one, off2
for id in pairs(ns.ITEMS_DB) do
  local d = ns.DBItem(id)
  if d.src ~= "" and ns:CanWear(d) then
    if d.loc == "INVTYPE_2HWEAPON" and (not two or id < two) then two = id end
    if d.loc == "INVTYPE_WEAPON" and (not one or id < one) then one = id end
    if d.loc == "INVTYPE_HOLDABLE" and (not off2 or id < off2) then off2 = id end
  end
end
wear({ [16] = LINK(one), [17] = LINK(off2) }, { LINK(two) }); ns:SaveGearSet(key)
local function pick(slot, link)
  local open = ns._OpenChoiceMenu
  local clicked = false
  local function menu(_, entries, fn)
    if clicked then return end
    for _, e in ipairs(entries) do if e.link == link then clicked = true; fn(e[1]) return end end
  end
  ns.HubEnv.openChoiceMenu = menu
  ns:PickGearSetPiece(key, slot)
  ns.HubEnv.openChoiceMenu = open
  return clicked
end
check("(arme à deux mains choisie)", pick(16, LINK(two)))
check("la main gauche est retirée de l'ensemble", ns:GearSet(key).s[16] == LINK(two) and ns:GearSet(key).s[17] == nil)
wear({ [17] = LINK(off2) })
check("main gauche choisie ensuite : l'arme à deux mains s'en va", pick(17, LINK(off2)) and ns:GearSet(key).s[16] == nil and ns:GearSet(key).s[17] == LINK(off2))

---------------------------------------------------------------------------
print("== moteur-08 : deux anneaux identiques")
start("MAGE")
key = ns:GetProfileKey()
local ring, uniq, rs, us, weak
for id in pairs(ns.ITEMS_DB) do
  local d = ns.DBItem(id)
  if d.loc == "INVTYPE_FINGER" and ns:CanWear(d) and ns:IsOpen(d) and not ns.ITEM_LIMIT[id] and not ns.VARIANT_ITEMS[id] and not ns:IsRankBis(id, key) then
    local s = intrinsic(id, key) or 0
    if d.unique then if not us or s > us then uniq, us = id, s end
    else
      if not rs or s > rs then ring, rs = id, s end
      if s > 0.5 and s < 2 then weak = id end
    end
  end
end
wear({ [11] = LINK(weak), [12] = LINK(weak, "5") }, { LINK(ring), LINK(ring, "7") })
check("non unique : les deux sont proposés", #ns:ComputeBestSet().changes == 2)
wear({ [11] = LINK(weak), [12] = LINK(weak, "5") }, { LINK(uniq), LINK(uniq, "7") })
check("unique : un seul", #ns:ComputeBestSet().changes == 1)

---------------------------------------------------------------------------
print("== moteur-20 : bonus d'ensemble et pièces identiques")
local setRing, sid
for id, s in pairs(ns.ITEM_SET) do local d = ns.DBItem(id); if d and d.loc == "INVTYPE_FINGER" and (not setRing or id < setRing) then setRing, sid = id, s end end
if setRing then
  wear({ [11] = LINK(setRing), [12] = LINK(setRing, "5") })
  check("en retirer une laisse l'autre comptée", ns:EquippedSetCounts({ [11] = true })[sid] == 1)
  check("retirer les deux : zéro", ns:EquippedSetCounts({ [11] = true, [12] = true })[sid] == 0)
  check("en remettre une identique ne change rien", ns:SetDelta(LINK(setRing), { 11 }, key) == 0)
else check("(aucun anneau d'ensemble dans la base)", false) end

---------------------------------------------------------------------------
print("== moteur-12 : « Pré-raid » et butin de raid")
start("HUNTER")
ns:SetOverride("HUNTER_SV"); ns:SetBisMode("raid")
key = ns:GetProfileKey()
local wrong, ok = 0, 0
for _, list in pairs(ns.BIS_RAID[key]) do
  local id = list[1][1]
  if ns.IsRaidItem(ns.DBItem(id)) then for _, x in ipairs(ns:BisSpecs(id, "pre") or {}) do if x.key == key then wrong = wrong + 1 end end end
end
for id in pairs(ns.BIS_SETS[key]) do for _, x in ipairs(ns:BisSpecs(id, "pre") or {}) do if x.key == key then ok = ok + 1 end end end
check("aucun butin de raid dit « Pré-raid »", key == "HUNTER_SV" and wrong == 0)
check("le set simulé d'avant raid le reste", ok > 0)

---------------------------------------------------------------------------
print("== moteur-09 : équipement automatique, seulement le butin")
start("WARRIOR")
local CARROT, TRINKET, HELM = 11122, 13965, 12640
wear({ [13] = LINK(CARROT), [14] = LINK(11815), [16] = LINK(12940) }, { LINK(TRINKET) })
ns:CheckNewLoot() -- (ce que tu as déjà : noté, option encore coupée)
ns.opts.autoEquip = true
local put = {}
local held2
C_Container.PickupContainerItem = function(b, s) held2 = BAGS[b][s] end
function EquipCursorItem(slot) put[#put + 1] = ns.GetItemID(held2) .. ">" .. slot end
function ClearCursor() end
function GetCursorInfo() return nil end
BAGS[0][2] = LINK(HELM)
ns:InvalidateCaches("bags"); ns:CheckNewLoot()
for _ = 1, 12 do RunTimers() end
check("le heaume ramassé est mis", put[1] == HELM .. ">1")
check("le bijou rangé exprès reste dans le sac" .. " · " .. table.concat(put, " "), #put == 1)
check("rien ne reste en attente", next(ns._autoLoot or {}) == nil)
put = {}
ns:EquipBest()
for _ = 1, 12 do RunTimers() end
check("le bouton, lui, équipe tout", table.concat(put, " "):find(TRINKET .. ">", 1, true) ~= nil)

print("== moteur-21 : nouvel essai avec la même spé")
local seen = {}
local real = ns.ComputeBestSet
ns.ComputeBestSet = function(self, k) seen[#seen + 1] = tostring(k); return real(self, k) end
local busy = true
function SpellIsTargeting() return busy end
ns:EquipBest(true, 0, "WARRIOR_PROT")
busy = false
for _ = 1, 12 do RunTimers() end
check("la spé demandée est gardée", #seen >= 2 and seen[1] == "WARRIOR_PROT" and seen[2] == "WARRIOR_PROT")
ns.ComputeBestSet = real

---------------------------------------------------------------------------
print("== perf-utilisable-fige : ligne rouge en combat")
local G = C_TooltipInfo.GetBagItem
C_TooltipInfo.GetBagItem = function() local r = COMBAT; return { lines = { { leftText = "x", leftColor = { r = 1, g = r and 0.1 or 1, b = r and 0.1 or 1 } } } } end
wear({}, { LINK(12651) })
COMBAT = true
check("en combat : rouge, pas utilisable à cet instant", not ns:CanUseBagItem(0, 1, LINK(12651)) and #ns:ScanBags() == 0)
COMBAT = false
FireEvent("PLAYER_REGEN_ENABLED"); RunTimers()
check("après le combat : relu, utilisable", ns:CanUseBagItem(0, 1, LINK(12651)) and #ns:ScanBags() == 1)
C_TooltipInfo.GetBagItem = G

---------------------------------------------------------------------------
print("== moteur-15, 16 et objets-reglages-d1 : infobulle")
start("HUNTER")
local function tip(link)
  local t = { lines = {} }
  function t:GetItem() return "x", link end
  function t:AddLine(a) self.lines[#self.lines + 1] = tostring(a) end
  function t:AddDoubleLine(a, b) self.lines[#self.lines + 1] = tostring(a) .. "  " .. tostring(b) end
  function t:Show() end
  ns._OnTooltipItem(t)
  return table.concat(t.lines, "\n")
end
ns.opts.tooltip = true
local txt = tip(LINK(12640)) -- (heaume de plaques)
check("chasseur, plaques : dit que la classe ne le porte pas", txt:find("ta classe ne peut pas le porter", 1, true) ~= nil)
check("… sans gain ni rang", not txt:find("%%%)") and not txt:find("1er / ", 1, true))
-- deux pièces différentes de même note
local a, b
local byScore = {}
key = ns:GetProfileKey()
local ids = {}
for id in pairs(ns.ITEMS_DB) do ids[#ids + 1] = id end
table.sort(ids)
for _, id in ipairs(ids) do
  local d = ns.DBItem(id)
  if not a and d.loc == "INVTYPE_WAIST" and ns:CanWear(d) and not ns.VARIANT_ITEMS[id] and not ns:ItemSetID(LINK(id)) then
    local s = intrinsic(id, key)
    if s and s > 5 and not ns:IsRankBis(id, key) and not ns.DBItem(id).stats.HIT then
      local k = string.format("%.6f", s)
      if byScore[k] then a, b = byScore[k], id else byScore[k] = id end
    end
  end
end
wear({ [6] = LINK(a) })
check("(cas de départ) deux ceintures de même note", a and b and select(1, ns:CompareToEquipped(LINK(b))) == select(2, ns:CompareToEquipped(LINK(b))))
check("autre ceinture de même note : pas dite « portée »", not tip(LINK(b)):find("porté|r", 1, true))
check("la ceinture portée : toujours « porté »", tip(LINK(a)):find("porté|r", 1, true) ~= nil)
-- ensemble d'une autre spé changé : ligne refaite
local other
for _, k in ipairs(ns:ClassProfileKeys()) do if k ~= key and not other then other = k end end
ns.opts.setArrows = true
wear({ [5] = LINK(11195) }); ns:SaveGearSet(other)
wear({})
local best
for _, id in ipairs(ids) do local d = ns.DBItem(id); if d.loc == "INVTYPE_CHEST" and ns:CanWear(d) and (not best or intrinsic(id, other) > intrinsic(best, other)) and intrinsic(id, other) then best = id end end
ns:GearSet(other).s[5] = LINK(best); ns:_SetsTouched()
local cand
for _, id in ipairs(ids) do local d = ns.DBItem(id); if not cand and d.loc == "INVTYPE_CHEST" and ns:CanWear(d) and id ~= best and (intrinsic(id, other) or 0) > 20 then cand = id end end
ns.ItemLinkOrName = function() return "Objet" end -- (noms chargés : les lignes sont gardées, comme en jeu)
local before = tip(LINK(cand))
for _, id in ipairs(ids) do local d = ns.DBItem(id); if d.loc == "INVTYPE_CHEST" and ns:CanWear(d) and (intrinsic(id, other) or 0) > 0 and intrinsic(id, other) < 10 then ns:GearSet(other).s[5] = LINK(id); break end end
ns:_SetsTouched()
local after = tip(LINK(cand))
check("« Mieux pour ton ensemble » suit l'ensemble modifié", not before:find("Mieux pour ton ensemble", 1, true) and after:find("Mieux pour ton ensemble", 1, true) ~= nil)

print(fails == 0 and "TOUT EST BON" or (fails .. " ÉCHEC(S)"))
os.exit(fails == 0 and 0 or 1)
