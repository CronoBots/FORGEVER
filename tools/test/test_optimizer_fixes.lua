-- Corrections de l'optimiseur : objets à vendre, anneaux verrouillés, toucher des armes, équipement automatique,
-- verrouillage, récompenses de quête, jets de dés, options, noms de sets.
dofile("tools/test/wowmock.lua")
PLAYER = { class = "WARRIOR", level = 60, faction = "Alliance", name = "Testeur" }
local ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()

-- Toucher actuel : 8 % (plafond de mêlée par défaut), 10 points = 1 %
function GetCombatRating() return 80 end
function GetCombatRatingBonus(id) if id == CR_HIT then return 8 else return 80 / 14 end end
-- Le jeu compte 8 % de toucher en tout (équipement compris) : l'addon n'additionne jamais le bonus de combat en plus
function GetHitModifier() return 8 end

local fails = 0
local function check(cond, label)
  print((cond and "OK     " or "ÉCHEC  ") .. label)
  if not cond then fails = fails + 1 end
end

-- Objets hors base (stats lues sur le « client »)
local KEYS = { STR = "ITEM_MOD_STRENGTH_SHORT", STA = "ITEM_MOD_STAMINA_SHORT", HIT = "ITEM_MOD_HIT_RATING_SHORT",
  DPS = "ITEM_MOD_DAMAGE_PER_SECOND_SHORT", ARMOR = "RESISTANCE0_NAME" }
local nextID = 990000
local function item(loc, stats)
  nextID = nextID + 1
  INSTANT[nextID] = loc
  local raw = {}
  for k, v in pairs(stats) do raw[KEYS[k]] = v end
  CLIENT_STATS[nextID] = raw
  return LINK(nextID), nextID
end

local function setup(equipped, bags)
  for k in pairs(EQUIPPED) do EQUIPPED[k] = nil end
  for k, v in pairs(equipped) do EQUIPPED[k] = v end
  BAGS = { [0] = {} }
  for i, l in ipairs(bags) do BAGS[0][i] = l end
  ns:InvalidateCaches()
end

local function lock(...)
  local t = ns:Locked()
  for k in pairs(t) do t[k] = nil end
  for _, s in ipairs({ ... }) do t[s] = true end
  ns:InvalidateCaches("equip")
end

local function chatHas(text)
  for _, m in ipairs(SCREEN) do if m:find(text, 1, true) then return true end end
  return false
end

---------------------------------------------------------------------------
-- 1) Objets à vendre : armes et boucliers jamais proposés
---------------------------------------------------------------------------
local twoH = item("INVTYPE_2HWEAPON", { STR = 30, DPS = 60 })
local chest = item("INVTYPE_CHEST", { STR = 20 })
local oneH = item("INVTYPE_WEAPON", { STR = 3, DPS = 30 })
local shield = item("INVTYPE_SHIELD", { STA = 5, ARMOR = 1500 })
local badChest = item("INVTYPE_CHEST", { STR = 1 })
setup({ [16] = twoH, [5] = chest }, { oneH, shield, badChest })
local junk = {}
for _, it in ipairs(ns:JunkItems()) do junk[it.link] = true end
check(not junk[oneH] and not junk[shield], "arme à une main + bouclier liés, arme à deux mains portée : pas « à vendre »")
check(junk[badChest] == true, "torse lié moins bon pour toutes les spés : toujours « à vendre »")

---------------------------------------------------------------------------
-- 2) Paires d'anneaux : emplacement verrouillé ou vide
---------------------------------------------------------------------------
local ringL = item("INVTYPE_FINGER", { STR = 1 })
local ringR = item("INVTYPE_FINGER", { STR = 10 })
local ringX = item("INVTYPE_FINGER", { STR = 20 })
local ringY = item("INVTYPE_FINGER", { STR = 15 })
local ringZ = item("INVTYPE_FINGER", { STR = 5 })
setup({ [11] = ringL, [12] = ringR }, { ringX }); lock(11)
local res = ns:ComputeBestSet()
check(#res.changes == 1 and res.changes[1].target == 12 and res.changes[1].link == ringX,
  "anneau 11 verrouillé : le meilleur anneau des sacs remplace celui du 12")
setup({ [11] = ringL, [12] = ringR }, { ringY, ringX }); lock(11)
res = ns:ComputeBestSet()
check(#res.changes == 1 and res.changes[1].target == 12 and res.changes[1].link == ringX,
  "anneau 11 verrouillé, deux anneaux en sac : un seul changement, le meilleur")
setup({ [12] = ringR }, { ringZ }); lock()
res = ns:ComputeBestSet()
check(#res.changes == 1 and res.changes[1].target == 11 and res.changes[1].oldScore == 0,
  "emplacement 11 vide : un anneau moins bon que celui du 12 y est proposé")

---------------------------------------------------------------------------
-- 3) Toucher des armes : pas compté deux fois au-delà du plafond
---------------------------------------------------------------------------
-- (plafond simple de 8 % : la tranche des coups blancs à deux armes, ajoutée le 24/12/2026, a son test dans
-- test_analyse_notation.lua)
ns.db.caps.dw = 0; ns:InvalidateCaches("equip")
local A = item("INVTYPE_WEAPON", { STR = 10, DPS = 40 })
local B = item("INVTYPE_WEAPON", { STR = 10, DPS = 40, HIT = 20 })
local C = item("INVTYPE_WEAPON", { STR = 10, DPS = 40, HIT = 20 })
local D = item("INVTYPE_WEAPON", { STR = 15, DPS = 40, HIT = 20 })
setup({ [16] = A, [17] = B }, { C })
res = ns:ComputeBestSet()
check(#res.changes == 0, "au plafond : une arme qui n'ajoute que du toucher n'est pas proposée")
setup({ [16] = A, [17] = B }, { D })
res = ns:ComputeBestSet()
local want = 5 * ns:GetWeights().STR
check(#res.changes == 1 and math.abs(res.gain - want) < 0.01,
  string.format("gain d'arme = la Force en plus seulement (%.1f attendu, %.1f obtenu)", want, res.gain))

---------------------------------------------------------------------------
-- 4) Équipement automatique sans l'alerte de butin
---------------------------------------------------------------------------
setup({ [5] = chest }, {})
ns:CheckNewLoot() -- état connu des sacs
ns.opts.lootAlert, ns.opts.autoEquip = false, true
local goodChest = item("INVTYPE_CHEST", { STR = 40 })
BAGS[0][1] = goodChest; ns:InvalidateCaches("bags")
local equipCalls, realEquip = 0, ns.EquipBest
ns.EquipBest = function() equipCalls = equipCalls + 1 end
SCREEN = {}
ns:CheckNewLoot(); RunTimers()
ns.EquipBest = realEquip
check(equipCalls == 1, "équipement automatique lancé alors que l'alerte de butin est coupée")
check(not chatHas("ramassée"), "aucune alerte affichée (option coupée)")
ns.opts.lootAlert, ns.opts.autoEquip = true, false

---------------------------------------------------------------------------
-- 5) Butin encore inutilisable : liste de souhaits, puis pas de fausse alerte après le passage de niveau
---------------------------------------------------------------------------
local wish, wishID = item("INVTYPE_HEAD", { STR = 50 })
setup({}, {}); ns:CheckNewLoot()
ns:Wishlist()[wishID] = true
local realTip = C_TooltipInfo.GetBagItem
C_TooltipInfo.GetBagItem = function() return { lines = { { leftColor = { r = 1, g = 0.13, b = 0.13 } } } } end
BAGS[0][1] = wish; ns:InvalidateCaches("bags"); SCREEN = {}
ns:CheckNewLoot()
check(chatHas("Liste de souhaits") and not chatHas("ramassée"), "objet souhaité encore trop haut niveau : signalé, sans alerte d'amélioration")
C_TooltipInfo.GetBagItem = realTip
ns:InvalidateCaches("level")
BAGS[0][2] = LINK(989999); ns:InvalidateCaches("bags"); SCREEN = {} -- objet non équipable ramassé
ns:CheckNewLoot()
check(not chatHas("ramassée"), "devenu utilisable au niveau suivant : pas « ramassé » au changement de sacs suivant")

---------------------------------------------------------------------------
-- 6) Verrouillage respecté
---------------------------------------------------------------------------
setup({}, {})
lock(16)
check(ns:AllSlotsLocked("INVTYPE_2HWEAPON") and ns:AllSlotsLocked("INVTYPE_WEAPONMAINHAND") and not ns:AllSlotsLocked("INVTYPE_SHIELD"),
  "main droite verrouillée : deux mains et main droite bloquées, bouclier libre")
lock(11)
check(not ns:AllSlotsLocked("INVTYPE_FINGER"), "un seul anneau verrouillé : l'autre emplacement reste libre")
lock(11, 12)
check(ns:AllSlotsLocked("INVTYPE_FINGER"), "deux anneaux verrouillés : rien à proposer")
setup({ [5] = chest }, {}); lock(5)
check(not ns:IsUpgrade(goodChest), "torse verrouillé : pas de flèche d'amélioration")
lock()
check(ns:IsUpgrade(goodChest), "torse libre : flèche d'amélioration")

---------------------------------------------------------------------------
-- 7) Récompense de quête inutilisable et jet de dés
---------------------------------------------------------------------------
local plate = item("INVTYPE_CHEST", { STR = 60 })
local mail = item("INVTYPE_CHEST", { STR = 30 })
setup({ [5] = chest }, {})
QUEST_CHOICES = { plate, mail }
function GetQuestItemInfo(_, i) return "Objet", "", 1, 3, i ~= 1 end -- la 1re n'est pas utilisable
SCREEN = {}
ns:CheckQuestRewards()
check(chatHas("Récompense conseillée") and chatHas(mail) and not chatHas(plate), "récompense inutilisable jamais conseillée")
GetQuestItemInfo = nil
QUEST_CHOICES = {}

C_TooltipInfo.GetLootRollItem = function() return { lines = { { leftColor = { r = 1, g = 0.1, b = 0.1 } } } } end
ROLL_LINK = plate
SCREEN = {}
ns:AdviseRoll(1)
check(#SCREEN == 0, "jet de dés : objet hors base inutilisable (ligne rouge), rien à dire")
C_TooltipInfo.GetLootRollItem = nil

---------------------------------------------------------------------------
-- 8) Zone : un anneau déjà porté n'est pas proposé
---------------------------------------------------------------------------
local zoneRing
for _, d in ipairs(ns:WearableIndex().byLoc.INVTYPE_FINGER or {}) do
  if (d.src or ""):match("^[dqv]:2557:") and (ns:ScoreItem("wfo:" .. d.id) or 0) > 1 then zoneRing = d; break end
end
if zoneRing then
  setup({ [11] = LINK(zoneRing.id), [12] = item("INVTYPE_FINGER", { STA = 1 }) }, {})
  local listed = false
  for _, x in ipairs(ns:ZoneUpgrades(500)) do if x.d.id == zoneRing.id then listed = true end end
  check(not listed, "zone : l'anneau porté n'est pas proposé contre l'autre anneau")
else
  print("(pas d'anneau de la zone 2557 dans la base : test de zone sauté)")
end

---------------------------------------------------------------------------
-- 9) Fenêtre d'options de secours : comme dans le jeu, un cadre est visible à sa création
---------------------------------------------------------------------------
local realShow, realCreate = MockFrame.Show, CreateFrame
MockFrame.Show = function(self)
  local was = self._shown
  self._shown = true
  if not was and self._scripts.OnShow then self._scripts.OnShow(self) end
end
CreateFrame = function(...) local f = realCreate(...); f._shown = true; return f end
ns.settingsCategory = nil
ns.opts.tooltip = true
local calledSettings = false
Settings = Settings or {}
local realOpen = Settings.OpenToCategory
Settings.OpenToCategory = function() calledSettings = true end
ns:OpenOptions()
Settings.OpenToCategory = realOpen
CreateFrame, MockFrame.Show = realCreate, realShow
-- Réglages : la page de la fenêtre de l'addon, jamais le panneau protégé du jeu (« Action bloquée » dans Forever)
check(not calledSettings and WFOHubFrame and WFOHubFrame.page == "settings", "réglages : page de l'addon, sans Settings.OpenToCategory")

---------------------------------------------------------------------------
-- 10) Noms de sets d'équipement : distincts dans chaque classe, 16 lettres au plus
---------------------------------------------------------------------------
local created
C_EquipmentSet.CreateEquipmentSet = function(name) created = name end
local byClass, okNames = {}, true
for _, key in ipairs(ns.PROFILE_ORDER) do
  ns:SetOverride(key)
  created = nil
  ns:SaveEquipmentSet()
  local cls = ns.PROFILES[key].class or "AUCUNE"
  byClass[cls] = byClass[cls] or {}
  local letters = created and (#created - select(2, created:gsub("[\128-\191]", ""))) or 99
  if not created or byClass[cls][created] or letters > 16 then
    okNames = false
    print("   nom en double ou trop long : " .. key .. " -> " .. tostring(created))
  end
  if created then byClass[cls][created] = true end
end
ns:SetOverride(nil)
check(okNames, "noms de sets distincts par spé dans chaque classe")

if fails > 0 then error(fails .. " échec(s)") end
print("Tous les contrôles sont passés.")
