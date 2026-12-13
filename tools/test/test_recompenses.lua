-- Ce que rapporte une quête (Recompenses.lua) : expérience selon ton niveau, argent retenu quand le jeu le montre,
-- réputations (en vert celles qui te rapprochent d'une amélioration), objet qui t'améliore, et le verdict : étoile,
-- normal ou « peu utile ». Puis : dans l'infobulle d'un PNJ, et la tournée qui laisse de côté les quêtes peu utiles.
dofile("tools/test/wowmock.lua")
PLAYER = { class = "WARRIOR", level = 6, faction = "Horde", name = "Grosbras" }
function UnitRace() return "Orc", "Orc", 2 end
function UnitClass() return "Guerrier", "WARRIOR", 1 end
GetMaxLevelForPlayerExpansion = function() return 60 end
local STAND = {}
C_Reputation = { GetFactionDataByID = function(id) return { name = "Faction " .. id, reaction = STAND[id] or 4 } end }
local QID, MONEY = 0, 0
GetQuestID = function() return QID end
GetRewardMoney = function() return MONEY end
local LOG = {}
C_QuestLog = C_QuestLog or {}
C_QuestLog.GetLogIndexForQuestID = function(id) return LOG[id] end
GetQuestLogRewardXP = function(id) return LOG[id] and 465 or 0 end
GetQuestLogRewardMoney = function(id) return LOG[id] and 95 or 0 end
local TIP = {}
local tip = { AddLine = function(_, t) TIP[#TIP + 1] = tostring(t) end }
ns = LoadAddon("FORGEVER")
-- (aides des quêtes coupées pour tout le monde depuis la 3.10.2, Confort.lua : testées telles qu'elles reviendront)
for k in pairs(ns.CONFORT_PAUSED) do ns.CONFORT_PAUSED[k] = nil end
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
for _, k in ipairs({ "questValue" }) do ns:SetConfort(k, true) end; RunTimers() -- (nouveautés, coupées au départ)
local fails = 0
local function check(label, ok, extra)
  print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and extra ~= nil) and (" : " .. tostring(extra)) or "")); if not ok then fails = fails + 1 end
end
local function fresh() ns.valGen = ns.valGen + 1 end -- (comme un changement d'équipement : verdicts refaits)

---------------------------------------------------------------------------
-- La base
---------------------------------------------------------------------------
local e = ns._QuestValue.entry(790)
check("Sarkoth (790) : niveau 5, 450 XP, Orgrimmar et Sombrelance +100, ouvre une suite",
  e and e.lvl == 5 and e.xp == 450 and e.leads and #e.reps == 2 and e.reps[1].fac == 76 and e.reps[1].pts == 100 and #e.items == 0)
e = ns._QuestValue.entry(836)
check("réputation qui baisse lue avec son signe", e and e.reps[2].fac == 87 and e.reps[2].pts == -750)
check("quête absente de la base : rien", ns._QuestValue.entry(999999) == nil and ns.QuestValue(999999) == nil)
check("pas de faux numéro (90 n'est pas la fin de 790)", ns._QuestValue.entry(90) == nil or ns._QuestValue.entry(90).xp ~= 450)
check("expérience de référence pour chaque niveau, qui ne baisse jamais", #ns.QUEST_XP_REF == 60 and (function()
  for i = 2, 60 do if ns.QUEST_XP_REF[i] < ns.QUEST_XP_REF[i - 1] then return false end end return true end)())

---------------------------------------------------------------------------
-- Expérience selon ton niveau
---------------------------------------------------------------------------
check("pleine jusqu'à 5 niveaux d'écart", ns.QuestXPFor(5, 450, 6) == 450 and ns.QuestXPFor(5, 450, 10) == 450)
check("6 niveaux : 80 %, arrondie comme le jeu", ns.QuestXPFor(5, 450, 11) == 360, ns.QuestXPFor(5, 450, 11))
check("10 niveaux et plus : 10 %", ns.QuestXPFor(5, 450, 15) == 45 and ns.QuestXPFor(5, 450, 30) == 45, ns.QuestXPFor(5, 450, 15))
check("au niveau maximum : rien", ns.QuestXPFor(58, 6200, 60) == 0)
check("quête qui suit ton niveau : pleine", ns.QuestXPFor(-1, 900, 30) == 900)

---------------------------------------------------------------------------
-- Verdicts
---------------------------------------------------------------------------
local v = ns.QuestValue(794)
check("beaucoup d'expérience pour ton niveau (670 contre 450) : étoile", v and v.tier == "top" and v.xp == 670, v and v.tier)
v = ns.QuestValue(790)
check("expérience habituelle : normale", v and v.tier == "ok" and v.xp == 450, v and v.tier)
v = ns.QuestValue(4641)
check("40 XP, réputation qui ne t'apporte rien, pas de suite : peu utile", v and v.tier == "low" and v.why == "xp", v and v.tier)
check("… dit après le nom", ns.QuestValueMark(v):find("peu utile") ~= nil)
v = ns.QuestValue(1499)
check("peu d'expérience mais elle ouvre une suite : jamais « peu utile »", v and v.tier ~= "low", v and v.tier)
v = ns.QuestValue(828)
check("même chose à 90 XP avec une suite", v and v.tier ~= "low", v and v.tier)
v = ns.QuestValue(813)
check("expérience pas encore relevée (0 dans la base) : jamais « peu utile », et pas de « 0 XP »", v and v.tier ~= "low" and not (ns.QuestValueText(v) or ""):find("0 XP", 1, true), v and v.tier)

-- Objet qui t'améliore (personnage sans équipement : toute pièce portable l'améliore) : 5730, armes de la base de l'addon
PLAYER.level = 16; fresh()
v = ns.QuestValue(5730)
local itemId = v and v.best and v.best.id
check("une récompense que tu peux porter et qui t'améliore : étoile, et l'objet est montré", v and v.tier == "top" and v.why == "item" and itemId ~= nil, v and v.tier)
check("… avec son gain", (ns.QuestValueText(v) or ""):find("%+%d+ %%") ~= nil, ns.QuestValueText(v))
-- Objet que l'addon ne connaît pas : le jeu dit s'il se porte ; pas encore chargé : demandé, revu ensuite
local ASKED = {}
C_Item = C_Item or {}
C_Item.RequestLoadItemDataByID = function(id) ASKED[id] = true end
local KNOWN = false
C_Item.GetItemInfo = function(id)
  if id ~= 4914 or not KNOWN then return nil end
  return "Gants", "|cffffffff|Hitem:4914::::::::|h[Gants]|h|r", 1, 5, 1, "Armure", "Cuir", 1, "INVTYPE_HAND", 0, 10, 4, 2
end
PLAYER.level = 6; fresh()
v = ns.QuestValue(788)
check("objet pas encore chargé par le jeu : demandé", ASKED[4914] and not v.best)
local gain = ns.UpgradeGain
ns.UpgradeGain = function(self, link) if tostring(link):find("item:4914", 1, true) then return 3, 25 end return gain(self, link) end
KNOWN = true
v = ns.QuestValue(788)
check("… arrivé : lu dans le jeu, porté par un guerrier, il t'améliore", v.best and v.best.id == 4914 and v.tier == "top", v.tier)
ns.UpgradeGain = gain; C_Item.GetItemInfo = nil; fresh()

-- Réputation utile : l'intendant vend une amélioration que tu ne peux pas encore acheter
local saved = ns.REP_REQS
ns.REP_REQS = { [itemId or 0] = "76:6" }
fresh()
v = ns.QuestValue(4641)
check("réputation d'Orgrimmar qui te rapproche d'une amélioration (honoré) : étoile", v and v.tier == "top" and v.why == "rep", v and v.tier)
check("… la réputation en vert dans le texte", (ns.QuestValueText(v) or ""):find("|cff00ff00Faction 76 %+50|r") ~= nil, ns.QuestValueText(v))
STAND[76] = 6; FireEvent("UPDATE_FACTION")
v = ns.QuestValue(4641)
check("déjà honoré : la réputation ne t'apporte plus rien, de nouveau peu utile", v and v.tier == "low", v and v.tier)
STAND[76] = nil; ns.REP_REQS = saved; FireEvent("UPDATE_FACTION")

---------------------------------------------------------------------------
-- Argent : retenu quand le jeu le montre ; dans ton journal, les chiffres du jeu
---------------------------------------------------------------------------
check("argent pas encore vu : rien d'inventé", not (ns.QuestValueText(ns.QuestValue(805)) or ""):find("Copper", 1, true))
QID, MONEY = 805, 1234; FireEvent("QUEST_DETAIL")
check("argent vu dans la fenêtre de la quête : retenu", ns.db.questMoney and ns.db.questMoney[805] == 1234)
local text = ns.QuestValueText(ns.QuestValue(805))
check("… et montré avec l'expérience et les réputations", text and text:find("225 XP", 1, true) and text:find("12", 1, true) and text:find("Faction 76 +50", 1, true), text)
LOG[790] = 3; fresh()
v = ns.QuestValue(790)
check("dans ton journal : l'expérience et l'argent du jeu", v.xp == 465 and ns.db.questMoney[790] == 95 and (ns.QuestValueText(v) or ""):find("465 XP", 1, true), v.xp)
LOG[790] = nil; fresh()
PLAYER.level = 60; fresh()
v = ns.QuestValue(4641)
check("au niveau maximum : plus d'expérience, une quête grise est peu utile", v.xp == 0 and v.tier == "low" and v.why == "grey", v.tier)
PLAYER.level = 6; fresh()

---------------------------------------------------------------------------
-- Infobulle d'un PNJ : étoile ou « peu utile » après le nom, puis ce que rapporte la quête
---------------------------------------------------------------------------
TIP = {}
ns.QuestValueLine(tip, 794)
check("ligne des récompenses : expérience et réputations", TIP[1] and TIP[1]:find("670 XP", 1, true) and TIP[1]:find("Faction 76 +200", 1, true), TIP[1])
check("étoile : la marque de raid du jeu (les polices n'ont pas « ★ »)", ns.QuestValueMark(ns.QuestValue(794)):find("UI%-RaidTargetingIcon_1") ~= nil)
ns:SetConfort("questValue", false); TIP = {}
check("option coupée : rien", ns.QuestValueLine(tip, 794) == 0 and #TIP == 0)
ns:SetConfort("questValue", true)
-- Le PNJ qui donne « Ta place dans le monde » (4641), au Val des épreuves
C_Map = C_Map or {}
C_Map.GetBestMapForUnit = function() return 1411 end
local npc
for _, g in ipairs((ns._QuestLib and ns._QuestLib.mapData(1411) or {}).starts or {}) do
  for _, q in ipairs(g.quests) do if q.id == 4641 then npc = tonumber(tostring(g.who):match("%d+")) end end
end
if npc and ns._ConfortNpcTip then
  TIP = {}
  ns._ConfortNpcTip(tip, { guid = "Creature-0-0-0-0-" .. npc .. "-0" })
  local all = table.concat(TIP, "\n")
  check("infobulle du PNJ : la quête, « peu utile », puis ses 40 XP", all:find("peu utile", 1, true) and all:find("40 XP", 1, true), all)
else
  check("PNJ de « Ta place dans le monde » trouvé", false, npc)
end

print(fails == 0 and "\nTOUT EST BON" or ("\n" .. fails .. " ÉCHEC(S)"))
os.exit(fails == 0 and 0 or 1)
