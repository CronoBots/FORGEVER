-- Objets : style d'armes de la spé, ambidextrie, base lue sans tout garder en mémoire, butin vraiment ramassé, conseil de
-- quête écrit une fois, toucher utile dans l'infobulle, prix des marchands à l'unité, onglets de la banque, équipement
-- automatique qui respecte la souris du joueur
dofile("tools/test/wowmock.lua")
local fails = 0
local function check(label, ok) print((ok and "OK     " or "ÉCHEC  ") .. label); if not ok then fails = fails + 1 end end
local clock = 1000
function GetTime() return clock end
local dual = true
function CanDualWield() return dual end
-- Addon rechargé pour un autre personnage (sauvegarde neuve, ou celle donnée)
local ns
local function start(class, level, faction, db)
  WFO_DB, EVENT_FRAMES, TIMERS, SCREEN = db, {}, {}, {}
  for k in pairs(EQUIPPED) do EQUIPPED[k] = nil end
  BAGS = { [0] = {} }
  PLAYER = { class = class, level = level, faction = faction or "Horde", name = "Testeur" }
  ns = LoadAddon("FORGEVER")
  FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers(); RunTimers()
  SCREEN = {}
end
local function chat(text)
  local n = 0
  for _, m in ipairs(SCREEN) do if tostring(m):find(text, 1, true) then n = n + 1 end end
  return n
end
-- Objets hors base (stats lues sur le « client »)
local KEYS = { STR = "ITEM_MOD_STRENGTH_SHORT", AGI = "ITEM_MOD_AGILITY_SHORT", HIT = "ITEM_MOD_HIT_RATING_SHORT", DPS = "ITEM_MOD_DAMAGE_PER_SECOND_SHORT" }
local nextID = 980000
local function item(loc, stats)
  nextID = nextID + 1
  INSTANT[nextID] = loc
  local raw = {}
  for k, v in pairs(stats or {}) do raw[KEYS[k]] = v end
  CLIENT_STATS[nextID] = raw
  return LINK(nextID), nextID
end
-- Premier objet de la base (par numéro) d'un emplacement, portable et sorti
local function dbItem(loc)
  local best
  for id in pairs(ns.ITEMS_DB) do
    local d = ns.DBItem(id)
    if d.loc == loc and d.src ~= "" and d.req >= 50 and ns:CanWear(d) and ns:IsOpen(d) and (ns:ScoreItem("wfo:" .. id, { intrinsic = true }) or 0) > 0
      and (not best or id < best) then best = id end
  end
  return best
end

---------------------------------------------------------------------------
-- 1) Style d'armes de la spé dans « À aller chercher en jeu »
---------------------------------------------------------------------------
local function group(key)
  for _, r in ipairs(ns:BestInGame(500)) do if r.group.key == key then return r end end
end
local function only(list, test)
  for _, x in ipairs(list) do if not test(x.d.loc) then return false end end
  return true
end
local function notTwo(loc) return not ns.TWOH_LOCS[loc] end
for _, c in ipairs({ { "PALADIN", "PALADIN_PROT", "Alliance" }, { "WARRIOR", "WARRIOR_PROT", "Horde" } }) do
  start(c[1], 60, c[3]); ns:SetOverride(c[2])
  EQUIPPED[16], EQUIPPED[17] = LINK(dbItem("INVTYPE_WEAPON")), LINK(dbItem("INVTYPE_SHIELD")); ns:InvalidateCaches()
  local mh, oh = group("mh"), group("oh")
  check(c[2] .. " avec bouclier : jamais d'arme à deux mains, la main gauche reste au bouclier", #mh.list > 0 and only(mh.list, notTwo)
    and #oh.list > 0 and only(oh.list, function(l) return l == "INVTYPE_SHIELD" end))
end
EQUIPPED[16], EQUIPPED[17] = LINK(dbItem("INVTYPE_2HWEAPON")), nil; ns:InvalidateCaches()
check("WARRIOR_PROT avec une arme à deux mains portée : des armes proposées quand même", #group("mh").list > 0)
ns:SetOverride("WARRIOR_ARMS")
EQUIPPED[16], EQUIPPED[17] = LINK(dbItem("INVTYPE_WEAPON")), LINK(dbItem("INVTYPE_SHIELD")); ns:InvalidateCaches()
local mh, oh = group("mh"), group("oh")
check("WARRIOR_ARMS avec une arme à une main : seulement des armes à deux mains, main gauche non comparée",
  #mh.list > 0 and only(mh.list, function(l) return ns.TWOH_LOCS[l] end) and #oh.list == 0 and oh.skipped == true)
-- Fiche du personnage : pas d'étoile sur le bouclier que la recherche ne compare pas
CharacterFrame = MockFrame.new("CharacterFrame"); CharacterFrame:Show()
MockFrame.new("CharacterSecondaryHandSlot")
ns:UpdateCharacterSheet()
check("fiche : pas d'étoile « rien de mieux » sur une main gauche non comparée", not CharacterSecondaryHandSlot.WFOStar:IsShown())
CharacterFrame:Hide()
ns:SetOverride("WARRIOR_FURY"); ns:InvalidateCaches()
check("WARRIOR_FURY : deux armes à une main", only(group("mh").list, notTwo) and #group("oh").list > 0
  and only(group("oh").list, function(l) return l == "INVTYPE_WEAPON" or l == "INVTYPE_WEAPONOFFHAND" end))
dual = false; ns:InvalidateCaches()
local two = false
for _, x in ipairs(group("mh").list) do if ns.TWOH_LOCS[x.d.loc] then two = true end end
check("WARRIOR_FURY sans l'ambidextrie : les armes à deux mains restent proposées", two)

---------------------------------------------------------------------------
-- 2) Classement au niveau maximum : le même avant et après l'ambidextrie
---------------------------------------------------------------------------
local function offHands() return #(ns:RankIndex().byLoc.INVTYPE_WEAPONOFFHAND or {}) end
local function ohTop()
  local t = {}
  for _, g in ipairs(ns:SlotTop(400)) do if g.key == "oh" then for _, x in ipairs(g.items) do t[#t + 1] = string.format("%.3f", x.score) end end end
  return table.concat(t, " ")
end
start("WARRIOR", 12); ns:SetOverride("WARRIOR_FURY")
local n0, top0 = offHands(), ohTop()
check("guerrier niveau 12 : les armes de main gauche sont classées (" .. n0 .. "), mais pas encore portables", n0 >= 6
  and not ns:CanWear(ns.DBItem(12939)) and ns:UpgradeGain("wfo:12939") == nil)
dual = true
check("ambidextrie apprise sans changer de niveau : même classement", offHands() == n0 and ohTop() == top0)
dual = false
start("ROGUE", 9)
check("voleur niveau 9 : armes de main gauche classées", offHands() >= 6)
start("MAGE", 60); check("mage : jamais d'arme de main gauche", offHands() == 0)
dual = true

---------------------------------------------------------------------------
-- 3) Base d'objets : lecture d'un coup, instances et dates repérées sur les lignes brutes
---------------------------------------------------------------------------
local rows, bad = 0, 0
for _, raw in pairs(ns.ITEMS_DB) do rows = rows + 1; if select(2, raw:gsub("|", "")) ~= 14 then bad = bad + 1 end end
check("base : 15 champs sur chacune des " .. rows .. " lignes", rows > 5000 and bad == 0)
local function listOf(fn) local t = {}; fn(t); table.sort(t); return table.concat(t, ",") end
local reads, realDB = 0, ns.DBItem
ns.DBItem = function(id) reads = reads + 1; return realDB(id) end
local idx = ns:InstanceIndex()
ns.DBItem = realDB
check("instances : rangées sans lire ni garder une seule fiche (" .. reads .. ")", reads == 0)
do
  local zones, objets = 0, 0
  for _, z in pairs(idx) do zones = zones + 1; objets = objets + #z.ids end
  check("instances : " .. zones .. " zones, " .. objets .. " objets rangés", zones > 25 and objets > 1500)
  -- Préparé au fil des images après la connexion : le même rangement
  local warm = {}
  for id, raw in pairs(ns.ITEMS_DB) do ns._InstanceWarm.add(warm, id, raw) end
  local same = 0
  for zid, z in pairs(idx) do if warm[zid] and #warm[zid].ids == #z.ids and warm[zid].date == z.date and warm[zid].open == z.open then same = same + 1 end end
  check("instances préparées à la connexion : les mêmes", same == zones)
end
-- Pénalités lues dans les fichiers du jeu : une stat négative reste négative, et compte contre l'objet
do
  local d = ns.DBItem(278239)
  check("pénalité : Endurance -20 sur l'objet 278239", d and d.stats.STA == -20)
  local n = 0
  for _, raw in pairs(ns.ITEMS_DB) do if raw:find("=-", 1, true) then n = n + 1 end end
  check("pénalités : " .. n .. " objets", n >= 15)
end
-- Bonus d'ensemble lus dans les fichiers du jeu et ses correctifs du 11/12/2026
do
  local function bonus(set, n, stat)
    for _, b in ipairs(ns.SETS[set] and ns.SETS[set].b or {}) do if b[1] == n then return b[2][stat] end end
  end
  check("bonus d'ensemble complétés", bonus(122, 2, "HIT") == 5 and bonus(123, 5, "CRIT") == 21 and bonus(124, 5, "EXP") == 20
    and bonus(1968, 6, "SPHOLY") == 29 and bonus(261, 3, "CRIT") == 14)
end
-- Butin des monstres des raids de la phase 1 (sans boss) : rangé sous « Monstres de l'instance »
do
  local z, h = idx[16871], idx[16597]
  check("profondeurs des Saisons : butin des monstres", z and z.bosses[0] and #z.bosses[0] == 3)
  check("sommet d'Hyjal : butin des monstres", h and h.bosses[0] and #h.bosses[0] == 6)
end
local ref = {}
for id in pairs(ns.ITEMS_DB) do
  local d = ns.DBItem(id)
  local t, a, b = ns.ParseSource(ns.InstanceSource(id, d.src)) -- (« zone 0 » : son instance, Instances.lua)
  local z = tonumber(a)
  if z and (t == "d" or t == "q") and (ns.INSTANCES[z] or ns.INSTANCE_INFO[z]) then
    local w = ns.WingOf(z, t, b) or z
    local key = tonumber(b) or 0
    -- (monstre nommé hors du chemin des boss relevé : avec les monstres de l'instance)
    if t == "d" and key > 0 then
      local paths, inPath = 0, false
      for pz, list in pairs(ns.BOSS_PATH) do
        if pz == w or ns.WingParent(pz) == w and pz ~= w then
          paths = paths + 1
          for _, n in ipairs(list) do if n == key then inPath = true end end
        end
      end
      if paths > 0 and not inPath then key = 0 end
    end
    ref[#ref + 1] = ns.WingParent(w) .. ":" .. t .. ":" .. key .. ":" .. id
  end
end
table.sort(ref)
local seen = {}
local got = listOf(function(t)
  for zid, z in pairs(idx) do
    for _, k in ipairs({ { "d", z.bosses }, { "q", z.quests } }) do
      for key, ids in pairs(k[2]) do for _, id in ipairs(ids) do
        local s = ns.WingParent(zid) .. ":" .. k[1] .. ":" .. key .. ":" .. id
        if not seen[s] then seen[s] = true; t[#t + 1] = s end -- (un objet peut être rangé dans plusieurs ailes)
      end end
    end
  end
end)
check("instances : même contenu que la lecture complète (" .. #ref .. " objets)", #ref > 1500 and got == table.concat(ref, ","))
local same, dated = true, 0
for _, class in ipairs({ "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID" }) do
  PLAYER.class = class; ns:InvalidateCaches(); ns._upcoming = nil
  local today = ns.ContentToday()
  local a = listOf(function(t) for _, x in ipairs(ns:UpcomingItems()) do t[#t + 1] = x.d.id end end)
  local b = listOf(function(t) for id in pairs(ns.ITEMS_DB) do local d = ns.DBItem(id)
    if d.date and d.date > today and d.loc and d.src ~= "" and ns:CanWear(d, 60) then t[#t + 1] = id; dated = dated + 1 end end end)
  if a ~= b then same = false; print("  écart : " .. class) end
end
check("objets à venir : mêmes listes pour les 9 classes", same and dated > 0)
local openOk = true
for _, x in ipairs(ns:InstanceList()) do
  local o, when = ns:InstanceOpen(x.zid)
  if (o and true or false) ~= (x.open and true or false) or when ~= x.date then openOk = false end
end
check("ouverture d'une instance : même réponse que la liste, nil si inconnue", openOk and ns:InstanceOpen(1) == nil
  and ns:InstanceOpen(2159, "2026-12-01") == false and select(2, ns:InstanceOpen(2159, "2026-12-01")) == "2026-12-09"
  and ns:InstanceOpen(2159, "2026-12-09") == true)
local i = ns.ItemInfo("wfo:12939")
check("objet de la base : la fiche sert de réponse", i == ns.DBItem(12939) and i.db == i and i.id == 12939 and ns.GetEnchantID("wfo:12939") == 0)

---------------------------------------------------------------------------
-- 4) Équipement des membres : relu quand la fiche change, lu une fois sinon
---------------------------------------------------------------------------
start("WARRIOR", 60)
local parses, realParse = 0, ns.ParseGear
ns.ParseGear = function(s) parses = parses + 1; return realParse(s) end
local rec = { class = "WARRIOR", spec = ns.PROFILES.WARRIOR_ARMS.name, level = 60, gear = "11726.0" }
local ids = {}
for _, l in pairs(ns:WearableIndex().byLoc) do for _, d in ipairs(l) do if #ids < 80 then ids[#ids + 1] = d.id end end end
for _, id in ipairs(ids) do ns:MemberUpgrade(rec, id) end
check("membre : équipement lu une fois pour " .. #ids .. " objets", parses == 1)
local id = dbItem("INVTYPE_HEAD")
rec.gear = ""; local g0 = ns:MemberUpgrade(rec, id)
rec.gear = id .. ".0"; local g1 = ns:MemberUpgrade(rec, id)
rec.gear = "0.0"; local g2 = ns:MemberUpgrade(rec, id)
check("membre : fiche changée, réponse refaite", g0 == nil and g1 == nil and (g2 or 0) > 0)
check("membre : rien d'ajouté à sa fiche", rec.key == nil and rec.parsed == nil)
ns.ParseGear = realParse

---------------------------------------------------------------------------
-- 5) Butin ramassé : seulement ce qui entre vraiment
---------------------------------------------------------------------------
local function bags(...) BAGS = { [0] = { ... } }; ns:InvalidateCaches("equip"); ns:InvalidateCaches("bags"); SCREEN = {}; ns:CheckNewLoot() end
local strong, weak = item("INVTYPE_HEAD", { STR = 50 }), item("INVTYPE_HEAD", { STR = 10 })
EQUIPPED[1] = strong; bags(weak)
EQUIPPED[1] = weak; bags(strong)
check("pièce remplacée par une plus faible : pas « ramassée »", chat("ramassée") == 0)
EQUIPPED[1] = nil; bags(strong, weak)
check("pièce retirée : pas « ramassée »", chat("ramassée") == 0)
EQUIPPED[1] = weak; bags(strong); bags(strong, (item("INVTYPE_CHEST", { STR = 30 })))
check("vrai butin : annoncé une fois", chat("ramassée") == 1)
local _, up = item("INVTYPE_LEGS", { STR = 40 })
local function real(lvl, spec) return string.format("|cff0070dd|Hitem:%d::::::::%d:%d|h[Objet]|h|r", up, lvl, spec) end
bags(strong, real(20, 1485)); bags(strong, real(21, 1485)); local lvlMsg = chat("ramassée"); bags(strong, real(21, 71))
check("passage de niveau ou de spé : l'objet déjà en sac n'est pas « ramassé »", lvlMsg == 0 and chat("ramassée") == 0)
bags(strong, real(21, 71), real(21, 71))
check("deuxième exemplaire identique : annoncé", chat("ramassée") == 1)
-- Objets non équipables : aucune infobulle lue, la liste de souhaits les suit quand même
local tips, realTip = 0, C_TooltipInfo.GetBagItem
C_TooltipInfo.GetBagItem = function(...) tips = tips + 1; return realTip(...) end
local junk = {}
for k = 1, 16 do junk[k] = LINK(970000 + k) end
ns:Wishlist()[970003] = true
bags(table.unpack(junk))
check("16 composants ramassés : aucune infobulle lue (" .. tips .. ")", tips == 0)
check("composant de la liste de souhaits : signalé", chat("Liste de souhaits") == 1)
ROLL_LINK = LINK(970001); SCREEN = {}; ns:AdviseRoll(1)
INSTANT[970020] = "INVTYPE_BAG"; ROLL_LINK = LINK(970020); ns:AdviseRoll(1)
check("jet de dés sur un composant ou un sac : aucun conseil", #SCREEN == 0)
ROLL_LINK = strong; EQUIPPED[1] = weak; ns:InvalidateCaches("equip"); ns:AdviseRoll(1)
check("jet de dés sur une amélioration : conseil donné", chat("Jet :") == 1)

-- « Inutilisable » relu : maniement ou métier appris depuis
local red = true
C_TooltipInfo.GetBagItem = function() return { lines = red and { { leftColor = { r = 1, g = 0.1, b = 0.1 } } } or {} } end
local pole = item("INVTYPE_HEAD", { STR = 60 })
bags(pole)
local before = #ns:ScanBags()
red = false; FireEvent("SKILL_LINES_CHANGED"); ns:InvalidateCaches("bags")
check("objet devenu utilisable : pris en compte au changement de sacs suivant", before == 0 and #ns:ScanBags() == 1)
C_TooltipInfo.GetBagItem = realTip

---------------------------------------------------------------------------
-- 6) Récompense de quête : un seul conseil par quête
---------------------------------------------------------------------------
start("WARRIOR", 60)
QuestFrame = MockFrame.new("QuestFrame")
local good, poor = item("INVTYPE_HEAD", { STR = 50 }), item("INVTYPE_HEAD", {})
local realInfo = C_Item.GetItemInfo
C_Item.GetItemInfo = function() return "x", "x", 3, 60, 55, "a", "b", 1, "", 1, 500 end
function GetNumQuestChoices() return 2 end
QUEST_CHOICES = { poor, nil }
ns:CheckQuestRewards()
check("récompense pas encore chargée : aucun conseil trop tôt", #SCREEN == 0)
QUEST_CHOICES = { poor, good }
for _ = 1, 3 do ns:CheckQuestRewards() end
check("trois mises à jour de la fenêtre : un seul conseil", chat("Récompense conseillée") == 1 and #SCREEN == 1)
for _, fn in ipairs(QuestFrame._hooks.OnHide) do fn(QuestFrame) end
ns:CheckQuestRewards()
check("fenêtre rouverte : conseil redonné", chat("Récompense conseillée") == 2)
C_Item.GetItemInfo = realInfo

---------------------------------------------------------------------------
-- 7) Infobulle : toucher utile compté contre la pièce vraiment remplacée
---------------------------------------------------------------------------
function GetCombatRating() return 80 end
function GetCombatRatingBonus(cr) if cr == CR_HIT then return 8 else return 80 / 14 end end -- 10 points = 1 %
start("ROGUE", 60)
-- (plafond simple de 8 % : la tranche des coups blancs à deux armes, ajoutée le 24/12/2026, a son test dans
-- test_analyse_notation.lua)
ns.db.caps.dw = 0; ns:InvalidateCaches("equip")
local function hitLine(link)
  local tip = { _link = link, t = {} }
  function tip:AddLine(x) self.t[#self.t + 1] = tostring(x) end
  function tip:AddDoubleLine(a) self.t[#self.t + 1] = tostring(a) end
  ns._OnTooltipItem(tip)
  for _, x in ipairs(tip.t) do if x:find("Toucher :", 1, true) then return (x:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end end
  return "(pas de ligne)"
end
local function wear(t) for k in pairs(EQUIPPED) do EQUIPPED[k] = nil end; for k, v in pairs(t) do EQUIPPED[k] = v end; ns:InvalidateCaches() end
local torso = item("INVTYPE_CHEST", { HIT = 70 })
wear({ [5] = torso, [16] = (item("INVTYPE_WEAPON", { DPS = 40, HIT = 10 })), [17] = (item("INVTYPE_WEAPON", { DPS = 40 })) })
local l = hitLine((item("INVTYPE_WEAPON", { DPS = 60, HIT = 10 })))
check("arme au plafond, celle remplacée a du toucher : utile (" .. l .. ")", l == "Toucher : 1.0 % utile")
local ringHit, ringLow = item("INVTYPE_FINGER", { AGI = 1, HIT = 10 }), item("INVTYPE_FINGER", { AGI = 30 })
wear({ [5] = torso, [11] = ringLow, [12] = ringHit })
l = hitLine((item("INVTYPE_FINGER", { AGI = 20, HIT = 10 })))
check("anneau 12 remplacé : son toucher est rendu (" .. l .. ")", l == "Toucher : 1.0 % utile")
wear({ [5] = torso, [11] = (item("INVTYPE_FINGER", { AGI = 30, HIT = 10 })), [12] = (item("INVTYPE_FINGER", { AGI = 5 })) })
l = hitLine((item("INVTYPE_FINGER", { AGI = 20, HIT = 10 })))
check("anneau 11 gardé : toucher de trop (" .. l .. ")", l == "Toucher : 0.0 % utile sur 1.0 %")

---------------------------------------------------------------------------
-- 8) Marchand : prix à l'unité, dans toutes les langues, anciens prix effacés une fois
---------------------------------------------------------------------------
start("MAGE", 60, "Horde", { optsV = 9, syncVendor = { [8925] = "2500~~" } })
check("ancienne sauvegarde : prix par lot effacés", ns.db.syncVendor == nil and ns:VendorPrice(8925) == 500) -- (prix de base du jeu, à l'unité)
local shop = { { 8925, 2500, 5, 0 }, { 2321, 100, 1, 0 }, { 2515, 45, 200, 0 }, { 20558, 0, 1, 1 }, { 18600, 500, 1, 1 }, { 4291, 500, nil, 0 } }
function GetMerchantNumItems() return #shop end
function GetMerchantItemLink(k) return LINK(shop[k][1]) end
function GetMerchantItemCostInfo(k) return shop[k][4] end
C_MerchantFrame = { GetItemInfo = function(k) return { price = shop[k][2], stackCount = shop[k][3] } end }
for _, loc in ipairs({ "enUS", "frFR" }) do
  GetLocale = function() return loc end
  ns.db.syncVendor = { [18600] = "77~~" }
  ns:ScanMerchant()
  check("marchand (" .. loc .. ") : fiole 5 par 5 à 500 l'unité, fil 100, flèche au moins 1", ns:VendorPrice(8925) == 500
    and ns:VendorPrice(2321) == 100 and ns:VendorPrice(2515) == 1 and ns:VendorPrice(4291) == 500)
  check("marchand (" .. loc .. ") : objet payé en monnaies pas noté, prix en or connu gardé", ns:VendorPrice(20558) == nil and ns:VendorPrice(18600) == 77)
end
GetLocale, C_MerchantFrame = nil, nil
local kept = WFO_DB
start("MAGE", 60, "Horde", kept)
check("connexion suivante : prix gardés", ns:VendorPrice(8925) == 500)

---------------------------------------------------------------------------
-- 9) Banque : tous les onglets, jamais le trousseau, jamais effacée par une lecture vide ; rafale regroupée
---------------------------------------------------------------------------
start("WARRIOR", 60)
local helm = item("INVTYPE_HEAD", { STR = 50 })
local bankSize, content, scans = 4, {}, 0
for b = 6, 14 do content[b] = { [1] = helm } end
content[-1], content[5] = { [1] = helm }, { [1] = helm }
local slots0, info0 = C_Container.GetContainerNumSlots, C_Container.GetContainerItemInfo
C_Container.GetContainerNumSlots = function(b) if content[b] then return bankSize end return slots0(b) end
C_Container.GetContainerItemInfo = function(b, s)
  if b == 6 and s == 1 then scans = scans + 1 end
  if content[b] then local x = content[b][s]; return x and { hyperlink = x, stackCount = 1 } or nil end
  return info0(b, s)
end
ns:ScanBank()
check("banque : les 9 onglets lus, ni trousseau ni composants", #ns.db.bank[ns.charKey] == 9 and #ns:BankUpgrades() == 9)
bankSize = 0; ns:ScanBank(); bankSize = 4
check("banque pas encore lisible : liste gardée", #ns.db.bank[ns.charKey] == 9)
FireEvent("BANKFRAME_OPENED"); RunTimers(); scans = 0
for _ = 1, 20 do FireEvent("BAG_UPDATE_DELAYED"); FireEvent("PLAYERBANKSLOTS_CHANGED") end
RunTimers()
check("20 dépôts d'affilée : une lecture de la banque (" .. scans .. ")", scans == 1)
FireEvent("BAG_UPDATE_DELAYED"); FireEvent("BANKFRAME_CLOSED"); RunTimers(); scans = 0
FireEvent("BANKFRAME_OPENED"); RunTimers()
check("fermée pendant l'attente, puis rouverte : relue (" .. scans .. ")", scans >= 1)
FireEvent("BANKFRAME_CLOSED"); RunTimers()
local bagReads = 0
C_Container.GetContainerNumSlots = function(b) bagReads = bagReads + 1; return slots0(b) end
function GetMoney() return 4242 end
FireEvent("PLAYER_MONEY"); RunTimers()
check("or gagné : noté sans relire les sacs", ns:MyInventory().money == 4242 and bagReads == 0)
C_Container.GetContainerNumSlots, C_Container.GetContainerItemInfo = slots0, info0

---------------------------------------------------------------------------
-- 10) Équiper les améliorations : la souris du joueur d'abord, et seulement ce qui est vraiment équipé est compté
---------------------------------------------------------------------------
start("WARRIOR", 60)
local cursor, popup, refuse, locked, spell, dropped, picked = nil, false, false, false, false, 0, 0
local newHead, newID = item("INVTYPE_HEAD", { STR = 50 })
local oldHead = item("INVTYPE_HEAD", { STR = 5 })
function ClearCursor() if cursor == "joueur" then dropped = dropped + 1 end cursor, popup = nil, false end
function CursorHasItem() return cursor ~= nil end
function GetCursorInfo() if cursor == "joueur" then return "item", 1 elseif cursor then return "item", cursor end end
function SpellIsTargeting() return spell end
function StaticPopup_Visible(w) return w == "EQUIP_BIND_TRADEABLE" and popup end
C_Container.PickupContainerItem = function(b, s) picked = picked + 1; if not locked then cursor = newID end end
local function worn() EQUIPPED[1] = newHead; BAGS[0][1] = oldHead; cursor, popup = nil, false; ns:InvalidateCaches() end
local confirm = false
function EquipCursorItem() if refuse then return elseif confirm then popup = true else worn() end end
C_Container.GetContainerItemInfo = function(b, s) local x = BAGS[b] and BAGS[b][s]; return x and { hyperlink = x, isBound = true, isLocked = locked } or nil end
local function scene()
  EQUIPPED[1] = oldHead; BAGS = { [0] = { newHead } }
  cursor, popup, refuse, locked, spell, confirm, dropped, picked, SCREEN, TIMERS = nil, false, false, false, false, false, 0, 0, {}, {}
  ns.opts.autoEquip = true; ns:InvalidateCaches()
end
local function after(sec, fn) C_Timer.After(sec, fn) end
scene(); ns:EquipBest(true); RunTimers()
check("équipement automatique : équipé et compté", EQUIPPED[1] == newHead and chat("1 objet équipé") == 1)
scene(); cursor = "joueur"; after(2.5, function() cursor = nil end); ns:EquipBest(true); RunTimers()
check("objet tenu à la souris : jamais lâché, équipé ensuite", dropped == 0 and EQUIPPED[1] == newHead and chat("objet équipé") == 1)
scene(); cursor = "joueur"; ns:EquipBest(true); RunTimers()
check("souris jamais libérée : abandon en silence", dropped == 0 and EQUIPPED[1] == oldHead and #SCREEN == 0)
scene(); locked = true; after(1.5, function() locked = false end); ns:EquipBest(true); RunTimers()
check("objet bloqué par le serveur : nouvel essai, compté une fois", EQUIPPED[1] == newHead and chat("1 objet équipé") == 1 and #SCREEN == 1)
scene(); refuse = true; ns:EquipBest(true); RunTimers()
check("équipement refusé : souris vidée, rien d'annoncé", cursor == nil and EQUIPPED[1] == oldHead and #SCREEN == 0)
scene(); spell = true; ns:EquipBest(); RunTimers()
check("sort en attente d'une cible : l'objet n'est pas touché, même au clic", picked == 0)
scene(); confirm = true; after(3, worn); ns:EquipBest(true); RunTimers()
check("confirmation du jeu : laissée ouverte jusqu'à la réponse, puis comptée", EQUIPPED[1] == newHead and chat("1 objet équipé") == 1)
scene(); confirm = true; after(3, function() popup = false end); ns:EquipBest(true); RunTimers()
check("confirmation refusée : rien d'annoncé, souris vidée", cursor == nil and EQUIPPED[1] == oldHead and #SCREEN == 0)
scene(); ns:BestInGame(1); ns:SlotTop(1)
local ranks = ns._slotRanks
EquipCursorItem = function() EQUIPPED[1] = newHead; BAGS[0][1] = oldHead; cursor = nil end
ns:EquipBest(); RunTimers()
check("après l'équipement : classements gardés, équipement et sacs relus", ns._slotRanks == ranks and ns:Equipped().links[1] == newHead
  and ns:ScanBags()[1].link == oldHead)

print(fails == 0 and "OBJETS OK" or ("LUA ERROR " .. fails .. " échec(s)"))
if fails > 0 then os.exit(1) end
