-- Audit du 25/12/2026, combat et confort : recherche de groupe, bouton « Cibler », objet de quête, remerciements, drains,
-- rappel de buffs, jets de butin, désenchanter, points de la carte, noms des touches, piles de la banque.
dofile("tools/test/wowmock.lua")
PLAYER = { class = "MAGE", level = 60, faction = "Horde", name = "Drakotan" }
NEW_PLAYER = true
NOW = 1000
function GetTime() return NOW end
COMBAT = false
InCombatLockdown = function() return COMBAT end
hooksecurefunc = function(a, b, c)
  if type(a) == "string" then local old = _G[a]; _G[a] = function(...) local r = old(...); b(...); return r end
  else local old = a[b]; a[b] = function(...) local r = old(...); c(...); return r end end
end
local F = MockFrame
function F:SetAttribute(k, v) assert(not COMBAT, "attribut changé en combat"); rawset(self, "_attr", rawget(self, "_attr") or {}); self._attr[k] = v end
function F:GetAttribute(k) local a = rawget(self, "_attr"); return a and a[k] end
function F:GetLeft() return 100 end
function F:GetTop() return 500 end
function F:GetBottom() return 450 end
function F:GetWidth() return 236 end
function F:GetHeight() return 48 end
function F:IsMouseOver() return false end
-- Comme en jeu : un cadre inscrit pour une seule unité ne reçoit pas les autres
local UNITS = setmetatable({}, { __mode = "k" })
function F:RegisterUnitEvent(e, ...) self:RegisterEvent(e); UNITS[self] = UNITS[self] or {}; UNITS[self][e] = { ... } end
local realFire = FireEvent
function FireEvent(e, unit, ...)
  local cut = {}
  for f, l in pairs(UNITS) do
    local ok = not l[e]
    for _, u in ipairs(l[e] or {}) do if u == unit then ok = true end end
    if not ok and f._events[e] then cut[#cut + 1] = f; f._events[e] = nil end
  end
  realFire(e, unit, ...)
  for _, f in ipairs(cut) do f._events[e] = true end
end
local TICK = {}
C_Timer.NewTicker = function(_, fn) local t = { fn = fn }; function t:Cancel() self.off = true end TICK[#TICK + 1] = t; return t end
local function pass(s)
  local stop = NOW + s
  while true do
    local best
    for i, t in ipairs(TIMERS) do if t.t <= stop and (not best or t.t < TIMERS[best].t) then best = i end end
    if not best then break end
    local t = table.remove(TIMERS, best)
    NOW = math.max(NOW, t.t); t.fn()
  end
  NOW = stop
end
local SPELLS = { [168] = "Armure de givre", [1459] = "Intelligence des Arcanes" }
C_Spell = C_Spell or {}
C_Spell.GetSpellName = function(id) return SPELLS[id] end
C_Spell.GetSpellSubtext = function() return "Rang 1" end
C_Spell.GetSpellTexture = function() return 1 end
Enum.SpellBookSpellBank = { Player = 0, Pet = 1 }
local BOOK = { 168, 1459 }
C_SpellBook = { GetNumSpellBookSkillLines = function() return 1 end, GetSpellBookSkillLineInfo = function() return { itemIndexOffset = 0, numSpellBookItems = #BOOK } end,
  GetSpellBookItemInfo = function(i, bank) local id = bank ~= 1 and BOOK[i]; return id and { name = SPELLS[id], subName = "Rang 1", spellID = id } or nil end,
  HasPetSpells = function() return 0 end, IsSpellKnown = function() return false end }
C_Minimap = { GetNumTrackingTypes = function() return 0 end }
UnitIsDeadOrGhost = function() return DEAD or false end
UnitOnTaxi = function() return false end
local SECRET = setmetatable({}, {})
issecretvalue = function(v) return rawequal(v, SECRET) end
local AURAS = {}
C_UnitAuras = { GetAuraDataByIndex = function(u, i) return (AURAS[u] or {})[i] end }
local INSIDE = false
IsInInstance = function() return INSIDE, INSIDE and "pvp" or "none" end

ns = LoadAddon("FORGEVER")
local fails = 0
local function check(label, ok, why) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why ~= nil) and (" · " .. tostring(why)) or "")); if not ok then fails = fails + 1 end end
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); pass(5)
local SAID = {}
ns.Notice = function(m) SAID[#SAID + 1] = m end

-- Noms des touches, toutes les aides coupées
for _, b in ipairs({ "FORGEVERPecheMode", "FORGEVERObjetQuete", "FORGEVERBijou1", "FORGEVERBijou2" }) do
  check("touche nommée, aide coupée : " .. b, type(_G["BINDING_NAME_CLICK " .. b .. ":LeftButton"]) == "string")
end

-- Chercher un groupe : une recherche refusée se dit
C_LFGList = C_LFGList or {}
C_LFGList.GetActivityInfoTable = function() return { categoryID = 2 } end
local got
C_LFGList.Search = function(...) got = { n = select("#", ...), ... } end
LFGBrowseFrame = CreateFrame("Frame", "LFGBrowseFrame"); LFGBrowseFrame:Show()
check("recherche : les activités à la septième place, nombres avant", ns.SearchGroupFor(1584) and got and got[1] == 2 and got[2] == 0 and got[3] == 0 and type(got[7]) == "table" and #SAID == 0)
C_LFGList.Search = function() error("refusé") end
check("recherche refusée : le joueur le sait", ns.SearchGroupFor(1584) == false and #SAID == 1, #SAID)

-- Bouton « Cibler » : caché quand le combat commence
local owner = CreateFrame("Button")
ns.TargetOver(owner, "Hogger")
local tb = ns._TargetButton()
check("cibler : posé", tb and tb:IsShown())
FireEvent("PLAYER_REGEN_DISABLED")
check("cibler : plus de zone invisible en combat", not tb:IsShown() and tb.owner == false)

-- Point de la carte créé en combat : la carte garde ses clics
do
  local clicks = {}
  function F:SetMouseClickEnabled(v) clicks[#clicks + 1] = v end
  WorldMapFrame = CreateFrame("Frame"); WorldMapFrame.ScrollContainer = { Child = CreateFrame("Frame") }
  WorldMapFrame.GetMapID = function() return 1411 end; WorldMapFrame.GetCanvasScale = function() return 1 end; WorldMapFrame:Show()
  COMBAT = true
  local o = ns.MapDots(function(put) put({}, 50, 50, { 1, 1, 1 }, 10) end, function() end, function() return true end)
  o:Hook(); o:Draw()
  check("point créé en combat : sans les clics", clicks[1] == false and #clicks >= 1, #clicks)
  COMBAT = false; WorldMapFrame:Hide(); F.SetMouseClickEnabled = nil
end
FireEvent("PLAYER_REGEN_ENABLED"); pass(1)

-- Objet de quête glissé quand le combat commence : lâché tout de suite
do
  C_QuestLog.GetTitleForQuestID = function() return "Quête" end
  C_QuestLog.GetNumQuestLogEntries = function() return 1 end
  C_QuestLog.GetQuestIDForLogIndex = function() return 12 end
  C_QuestLog.GetLogIndexForQuestID = function() return 1 end
  C_QuestLog.IsComplete = function() return false end
  C_QuestLog.GetDistanceSqToQuest = function() return 400, true end
  GetQuestLogSpecialItemInfo = function() return "|cffffffff|Hitem:502::::|h[Objet]|h|r", 1, 0, false end
  GetQuestLogSpecialItemCooldown = function() return 0, 0, 1 end
  ns:SetConfort("questItem", true); FireEvent("QUEST_LOG_UPDATE"); pass(1)
  local b = ns._Aides.button()
  local stops = 0
  if b then
    rawset(b, "StopMovingOrSizing", function() assert(not COMBAT, "déplacement arrêté en combat"); stops = stops + 1 end)
    rawset(b, "GetPoint", function() return "CENTER", nil, "CENTER", 7, 8 end)
    b:GetScript("OnDragStart")(b); FireEvent("PLAYER_REGEN_DISABLED"); COMBAT = true
    b:GetScript("OnDragStop")(b)
  end
  check("objet de quête : lâché au début du combat, place gardée", b and stops == 1 and not b.moving and ns.db.confortPos.objetQuete[3] == 7, stops)
  COMBAT = false; FireEvent("PLAYER_REGEN_ENABLED"); ns:SetConfort("questItem", false); pass(1)
end

-- Remerciement : le combat commence dans la seconde
do
  local emotes = {}
  C_ChatInfo = C_ChatInfo or {}; C_ChatInfo.PerformEmote = function(e, who) emotes[#emotes + 1] = who end
  UnitNameFromGUID = function() return "Godan" end
  C_UnitAuras.GetAuraCasterGUID = function() return "Player-1-0002" end
  ns:SetConfort("thanksBuff", true); pass(10)
  local function buff() FireEvent("UNIT_AURA", "player", { addedAuras = { { auraInstanceID = 1, duration = 1800, expirationTime = NOW + 1800, isHelpful = true, name = "Bénédiction" } } }) end
  buff(); COMBAT = true; pass(20)
  check("merci : rien en combat", #emotes == 0, #emotes)
  COMBAT = false; pass(4)
  check("merci : dit après le combat, une fois", #emotes == 1 and emotes[1] == "Godan", #emotes)
  NOW = NOW + 400; buff(); COMBAT = true; pass(400)
  COMBAT = false; pass(10)
  check("merci : abandonné après un très long combat", #emotes == 1, #emotes)
  buff(); pass(2)
  check("… et le buff suivant est remercié", #emotes == 2, #emotes)
  ns:SetConfort("thanksBuff", false)
end

-- Drains : le débuff arrive après le lancer
do
  local HB = CreateFrame("StatusBar"); rawset(HB, "GetStatusBarTexture", function() return CreateFrame("Frame") end)
  local PLATE = CreateFrame("Frame"); rawset(PLATE, "UnitFrame", { healthBar = HB }); rawset(PLATE, "unitToken", "nameplate1")
  C_NamePlate = { GetNamePlateForUnit = function(u) return (u == "nameplate1" or u == "target") and PLATE or nil end, GetNamePlates = function() return {} end }
  UnitHealthMax = function() return 3000 end
  UnitHealth = function() return 3000 end
  UnitCanAttack = function() return true end
  local looks = ns._DrainLooks
  AURAS.nameplate1 = { { spellId = 13555, expirationTime = NOW + 15 } }
  FireEvent("UNIT_AURA", "nameplate1")
  check("drains coupés : rien", next(looks) == nil)
  AURAS.nameplate1 = nil
  ns:SetConfort("drainPreview", true)
  FireEvent("UNIT_SPELLCAST_SUCCEEDED", "player", "x", 13555)
  check("sort en vol : rien encore", next(looks) == nil)
  AURAS.nameplate1 = { { spellId = 13555, expirationTime = NOW + 15 } }
  FireEvent("UNIT_AURA", "nameplate1")
  check("débuff posé sur la barre de nom : l'aperçu vient", looks.nameplate1 ~= nil)
  FireEvent("UNIT_AURA", SECRET); FireEvent("UNIT_AURA", "raid1")
  AURAS.nameplate1 = nil; FireEvent("UNIT_AURA", "nameplate1")
  check("débuff retiré : l'aperçu part", looks.nameplate1 == nil)
  ns:SetConfort("drainPreview", false)
  AURAS.nameplate1 = { { spellId = 13555, expirationTime = NOW + 15 } }; FireEvent("UNIT_AURA", "nameplate1")
  check("option éteinte : plus écouté", next(looks) == nil)
end

-- Rappel de buffs
local cards, secures = ns._BuffCards()
local function shown() local n = 0; for _, c in ipairs(cards) do if c:IsShown() then n = n + 1 end end return n end
local HIDDEN = { { name = SECRET, expirationTime = SECRET, duration = SECRET } }
local function both() return { { name = "Intelligence des Arcanes", expirationTime = NOW + 1500, duration = 1800 }, { name = "Armure de givre", expirationTime = NOW + 1500, duration = 1800 } } end
ns:SetConfort("buffSleepCities", false); ns:SetConfort("buffItems", false)
INSIDE = true
AURAS.player = both(); ns:SetConfort("buffReminder", true); pass(2)
check("buffs posés : aucune carte", shown() == 0, shown())
-- Mort en champ de bataille, noms cachés : le jeu dit absent, à raison
local HAVE = { [168] = true, [1459] = true }
C_UnitAuras.GetPlayerAuraBySpellID = function(id) return HAVE[id] and { spellId = SECRET } or nil end
AURAS.player = HIDDEN; FireEvent("UNIT_AURA", "player"); pass(1)
check("noms cachés : rien de dit manquant", shown() == 0, shown())
HAVE = {}; DEAD = true; FireEvent("PLAYER_DEAD"); pass(1)
DEAD = false; FireEvent("PLAYER_ALIVE"); FireEvent("PLAYER_UNGHOST"); pass(1)
check("ressuscité sans buff, noms cachés : deux cartes", shown() == 2 and not ns._BuffLookup.lies(), shown())
HAVE[168] = true; FireEvent("UNIT_SPELLCAST_SUCCEEDED", "player", "g0", 168); pass(1)
check("armure relancée : une carte", shown() == 1, shown())
ns._BuffLookup.lies(true); AURAS.player = both(); FireEvent("UNIT_AURA", "player"); pass(1)
check("liste de nouveau lisible : le jeu est recru", not ns._BuffLookup.lies() and shown() == 0, shown())
-- Sort donné à un allié, en combat
C_UnitAuras.GetPlayerAuraBySpellID = nil
AURAS.player = { both()[2] }; FireEvent("UNIT_AURA", "player"); pass(1)
check("intelligence absente : une carte", shown() == 1, shown())
local oldName = UnitName
UnitName = function(u) if u == "party1" then return "Aline", "Dupont" elseif u == "player" or u == nil then return oldName(u) end end
FireEvent("PLAYER_REGEN_DISABLED"); COMBAT = true; AURAS.player = HIDDEN
FireEvent("UNIT_SPELLCAST_SENT", "player", "Aline", "g1", 1459); FireEvent("UNIT_SPELLCAST_SUCCEEDED", "player", "g1", 1459); pass(1.5)
check("donnée à un allié : la carte reste", shown() == 1, shown())
FireEvent("UNIT_SPELLCAST_SENT", "player", "Drakotan", "g2", 1459); FireEvent("UNIT_SPELLCAST_SUCCEEDED", "player", "g2", 1459); pass(1.5)
check("lancée sur soi : la carte part", shown() == 0, shown())
UnitName = oldName
COMBAT = false; AURAS.player = {}; FireEvent("PLAYER_REGEN_ENABLED"); pass(2)
-- Coupé en plein combat
FireEvent("PLAYER_REGEN_DISABLED"); COMBAT = true; pass(1)
check("en combat : boutons prêts", secures[1] and secures[1]:IsShown())
ns:SetConfort("buffReminder", false); pass(1)
COMBAT = false; FireEvent("PLAYER_REGEN_ENABLED"); pass(1)
local left = 0; for _, b in pairs(secures) do if b:IsShown() then left = left + 1 end end
check("coupé en combat : plus aucun bouton après", left == 0 and shown() == 0, left)
INSIDE = false

-- Jets de butin
do
  local D, INFO = {}, {}
  C_LootHistory = { GetSortedInfoForDrop = function(e, k) return D[e .. ":" .. k] end, GetLootHistoryTime = function() return NOW end, GetSortedDropsForEncounter = function() return {} end }
  C_Item.GetItemInfo = function(l) local id = tonumber(l) or tonumber(tostring(l):match("item:(%d+)")); if INFO[id] then return INFO[id], l, 3, 60, 1, "", "", 1, "", 1, 500, 15, 0 end end
  ns.AHValue = function() return nil end
  ns.VendorSellPrice = function(_, id) return INFO[id] and 500 or nil end
  ns.UpgradeGain = function() return nil end
  ns:SetConfort("rollWindow", true); pass(1)
  local function link(id, name) return "|cff0070dd|Hitem:" .. id .. "::::::::60:::::|h[" .. (name or id) .. "]|h|r" end
  local function drop(id, won, name) D["7:1"] = { lootListKey = 1, itemHyperlink = link(id, name), startTime = START, duration = 60, rollInfos = {}, winner = won and { playerName = "Libre", playerClass = "MAGE", state = 0, roll = 50 } or nil }; FireEvent("LOOT_HISTORY_UPDATE_DROP", 7, 1) end
  local function past() return #select(3, ns._Rolls.drops()) end
  START = NOW; drop(990001)
  local w = WFOLieux_jets
  check("objet pas chargé : pas de valeur", w and w.rows[1].worth._text == "", w and w.rows[1].worth._text)
  INFO[990001] = "Truc"; ns._Rolls.draw()
  check("objet chargé : sa valeur vient", (w.rows[1].worth._text or "") ~= "", w.rows[1].worth._text)
  drop(990001, true); local n0 = past()
  drop(990001, true, "Truc")
  check("nom du lien arrivé après : même jet, un seul résultat", past() == n0, past())
  NOW = NOW + 3600; ns._Rolls.draw(); START = NOW; drop(990002)
  check("même numéro, autre objet : la fenêtre revient", w:IsShown())
  drop(990002, true)
  check("… et son gagnant est gardé", past() == n0 + 1, past())
  NOW = NOW + 3600; ns._Rolls.draw(); START = NOW; drop(990002, true)
  check("même objet, donjon refait : gardé aussi", past() == n0 + 2, past())
  drop(990002, true); check("… une seule fois", past() == n0 + 2, past())
  ns:SetConfort("rollWindow", false)
end

-- Désenchanter : compétence trop basse
do
  SPELL_FAILED_CANT_BE_DISENCHANTED, SPELL_FAILED_CANT_BE_DISENCHANTED_SKILL = "jamais", "trop bas"
  local rank = 100
  ns.MyProfessions = function() return { { name = "Enchantement", skillLine = 333, rank = rank, max = 300 } } end
  ns.KeptItem = function() return false end
  ns.ClassProfileKeys = function() return {} end
  ns.DisenchantOf = function() return 1000 end
  ns.VendorSellPrice = function() return 1 end
  C_Container.GetContainerNumSlots = function(b) return b == 0 and 1 or 0 end
  C_Container.GetContainerItemInfo = function(b, s) return b == 0 and s == 1 and { itemID = 990010, hyperlink = "|Hitem:990010|h[Bottes]|h", quality = 2, stackCount = 1, iconFileID = 1, isBound = true } or nil end
  ns:DisenchantToggle(true); pass(1)
  check("désenchanter : proposé", #ns:DisenchantList() == 1)
  FireEvent("UI_ERROR_MESSAGE", 1, "trop bas"); pass(1)
  check("trop bas : laissé de côté", #ns:DisenchantList() == 0)
  rank = 101
  check("un point gagné : proposé de nouveau", #ns:DisenchantList() == 1)
  ns._DisenchantUpdate(); FireEvent("UI_ERROR_MESSAGE", 1, "jamais"); pass(1); rank = 102
  check("jamais désenchantable : ne revient pas", #ns:DisenchantList() == 0)
  ns:DisenchantToggle(false)
end

-- Banque : « de l'Ours » et « du Singe » restent deux cases, les vraies piles sont réunies
do
  local BANK = { { 991, 2, "|Hitem:991:::::::101|h[Cape de l'Ours]|h", 1, 4 }, { 991, 2, "|Hitem:991:::::::202|h[Cape du Singe]|h", 1, 4 }, { 992, 1, "|Hitem:992|h[Lin]|h", 20, 7 }, { 992, 1, "|Hitem:992|h[Lin]|h", 1, 7 } }
  C_Container.GetContainerNumSlots = function(b) return b == 6 and 4 or 0 end
  C_Container.GetContainerNumFreeSlots = function() return 0, 0 end
  C_Container.GetContainerItemQuestInfo = function() return {} end
  C_Container.GetContainerItemInfo = function(b, s) local x = b == 6 and BANK[s]; return x and { itemID = x[1], quality = x[2], iconFileID = 1, stackCount = x[4], hyperlink = x[3] } or nil end
  C_Item.GetItemInfoInstant = function(id) return id, "", "", "", 1, id == 991 and 4 or 7 end
  C_Item.GetItemMaxStackSizeByID = function(id) return id == 992 and 20 or 1 end
  C_Bank = { FetchPurchasedBankTabData = function() return { { ID = 6 } } end }
  BankFrame = CreateFrame("Frame", "BankFrame", UIParent)
  BankPanel = CreateFrame("Frame", "BankPanel", BankFrame); BankFrame.BankPanel = BankPanel
  BankFrame.GetActiveBankType = function() return 0 end
  BankPanel.PurchasePrompt, BankPanel.LockPrompt = nil, nil
  BankPanel.EnumerateValidItems = function() return function() end end
  BankPanel.GenerateItemSlotsForSelectedTab = function() end
  BankFrame:Hide(); BankPanel:Hide()
  ns:SetConfort("bagView", true); ns:SetConfort("bagStack", true); pass(1)
  FireEvent("BANKFRAME_OPENED"); BankFrame:Show(); BankPanel:Show(); pass(1); ns._BankViewLayout()
  local cape, lin = 0, 0
  ns.BankViewEach(function(_, bag, slot) if BANK[slot] and bag == 6 then if BANK[slot][1] == 991 then cape = cape + 1 else lin = lin + 1 end end end)
  check("banque : deux suffixes, deux cases ; une pile de lin", cape == 2 and lin == 1, cape .. " / " .. lin)
end

print(fails == 0 and "TOUT EST OK" or (fails .. " ÉCHEC(S)"))
if fails > 0 then os.exit(1) end
