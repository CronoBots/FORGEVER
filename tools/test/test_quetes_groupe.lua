-- Quêtes du groupe au survol d'un monstre (30/12/2026) : ce que tu dis au groupe, ce qu'il te dit, l'infobulle
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 12, faction = "Horde", name = "Test" }
ns = LoadAddon("FORGEVER")

local fails = 0
local function check(l, ok, v) print((ok and "OK     " or "ÉCHEC  ") .. l .. ((not ok and v ~= nil) and (" · " .. tostring(v)) or "")); if not ok then fails = fails + 1 end end

-- Données : la quête 364 demande deux monstres (1501, 1502) ; la quête 789 un objet porté par des monstres
check("monstres à tuer de la base", ns.QUEST_KILLS and ns.QUEST_KILLS[364] == "1501;1502", ns.QUEST_KILLS and ns.QUEST_KILLS[364])
local item, carrier = ns.CONFORT_QUEST_DROPS[789]:match("^(%d+):(%d+)")
item, carrier = tonumber(item), tonumber(carrier)
local ITEM_NAME = "Queue de scorpide"
C_Item = C_Item or {}
C_Item.GetItemNameByID = function(id) if id == item then return ITEM_NAME end return nil end

-- Le jeu
local LOG, OBJ, GROUPED, RAID, NOW, FIGHT, SENT = {}, {}, true, false, 100, false, {}
C_QuestLog = C_QuestLog or {}
C_QuestLog.GetNumQuestLogEntries = function() return #LOG end
C_QuestLog.GetInfo = function(i) return LOG[i] end
C_QuestLog.GetQuestObjectives = function(id) return OBJ[id] or {} end
C_QuestLog.IsComplete = function() return false end
C_QuestLog.ReadyForTurnIn = function() return false end
IsInGroup = function() return GROUPED end
IsInRaid = function() return RAID end
GetNumSubgroupMembers = function() return GROUPED and 2 or 0 end
local oldName = UnitName
UnitName = function(u) if u == "party1" then return "Godan", "Hurlesang" elseif u == "party2" then return "Mira", "" end return oldName(u) end
UnitIsConnected = function() return true end
UnitClass = function(u) if u == "party1" then return "Mage", "MAGE", 8 end return "Chasseur", "HUNTER", 3 end
GetTime = function() return NOW end
InCombatLockdown = function() return FIGHT end
C_ChatInfo = { RegisterAddonMessagePrefix = function() end,
  SendAddonMessage = function(prefix, msg, chan) assert(#msg <= 255, "message trop long " .. #msg); if prefix == "WFOQ" then SENT[#SENT + 1] = { prefix, msg, chan } end end }
Enum.TooltipDataLineType = { QuestTitle = 17, QuestObjective = 8, QuestPlayer = 18 }
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
local function logNow() FireEvent("QUEST_LOG_UPDATE"); RunTimers() end
local function later(s) NOW = NOW + (s or 11) end
local function tipOn(npc, game, data)
  local t = { _lines = {} }
  t.GetName = function() return "GroupTip" end
  local count = #(game or {})
  t.NumLines = function() return count end
  for i = 1, 30 do _G["GroupTipTextLeft" .. i] = nil end
  for i, s in ipairs(game or {}) do _G["GroupTipTextLeft" .. i] = { _text = s, GetText = function(f) return f._text end, SetText = function(f, v) f._text = v end } end
  -- (comme dans le jeu : une ligne ajoutée se lit ensuite dans l'infobulle)
  t.AddLine = function(b, l)
    b._lines[#b._lines + 1] = l
    count = count + 1
    _G["GroupTipTextLeft" .. count] = { _text = l, GetText = function(f) return f._text end, SetText = function(f, v) f._text = v end }
  end
  t.Show = function() end
  data = data or {}
  data.guid = "Creature-0-1-2-3-" .. npc .. "-0000000001"
  ns._QuestGroupTip(t, data)
  return t._lines
end

LOG = { { questID = 364, title = "Les Décérébrés" }, { questID = 789, title = "Dards de scorpide" } }
OBJ[364] = { { type = "monster", text = "Zombie décérébré tué : 3/8", numFulfilled = 3, numRequired = 8 },
             { type = "monster", text = "Zombie misérable tué : 8/8", numFulfilled = 8, numRequired = 8, finished = true } }
OBJ[789] = { { type = "item", text = "2/8 " .. ITEM_NAME, numFulfilled = 2, numRequired = 8 } }

-- Réglage coupé au départ : rien n'est dit, rien n'est écouté
check("réglage présent, coupé au départ", ns.ConfortRow("questGroupTip") ~= nil and ns:ConfortOn("questGroupTip") == false)
FireEvent("GROUP_ROSTER_UPDATE"); logNow()
FireEvent("CHAT_MSG_ADDON", "WFOQ", "1~P~0~364:k1.5.8", "PARTY", "Godan-Forever"); RunTimers()
check("réglage coupé : aucun message, rien retenu", #SENT == 0 and next(ns._QuestGroupPeers()) == nil, #SENT)
check("réglage coupé : rien dans l'infobulle", #tipOn(1501) == 0)

-- Ton état
local st = ns._QuestGroupState()
check("ton état : objectifs à tuer par rang, objets par numéro", #st == 2 and st[1] == "364:k1.3.8;k2.8.8" and st[2] == "789:i" .. item .. ".2.8", table.concat(st, " | "))
OBJ[364][3] = { type = "monster", text = "Autre : 0/1", numFulfilled = 0, numRequired = 1 }
check("autant d'objectifs à tuer que dans la base, sinon rien de dit", ns._QuestGroupState()[1] ~= "364:k1.3.8;k2.8.8;k3.0.1" and not ns._QuestGroupState()[1]:find("^364"))
OBJ[364][3] = nil

-- Allumé dans un groupe : ton état part une fois, en demandant celui des autres
ns:SetConfort("questGroupTip", true); RunTimers()
check("allumé : un message, qui demande l'état des autres", #SENT == 1 and SENT[1][1] == "WFOQ" and SENT[1][3] == "PARTY" and SENT[1][2] == "1~P~2~364:k1.3.8;k2.8.8,789:i" .. item .. ".2.8", SENT[1] and SENT[1][2])
-- Personne n'écoute : ta progression qui change ne dit rien
later(); OBJ[364][1].numFulfilled = 4; logNow()
check("personne n'écoute : pas de message quand tu avances", #SENT == 1, #SENT)

-- Un membre répond
FireEvent("CHAT_MSG_ADDON", "WFOQ", "1~P~0~364:k1.5.8;k2.2.8,789:i" .. item .. ".8.8", "PARTY", "Godan-Forever"); RunTimers()
local peers = ns._QuestGroupPeers()
check("état d'un membre retenu sous son nom", peers["Godan Hurlesang"] and #peers["Godan Hurlesang"].list == 3)
check("sa réponse ne relance pas d'envoi", #SENT == 1, #SENT)
FireEvent("CHAT_MSG_ADDON", "WFOQ", "1~P~0~364:k1.9.9", "PARTY", "Inconnu-Forever")
FireEvent("CHAT_MSG_ADDON", "WFOQ", "1~P~0~364:k1.9.9", "PARTY", "Test-Forever")
FireEvent("CHAT_MSG_ADDON", "AUTRE", "1~P~0~364:k1.9.9", "PARTY", "Mira-Forever")
FireEvent("CHAT_MSG_ADDON", "WFOQ", "1~P~0~n'importe quoi;;k.,:", "PARTY", "Mira-Forever")
RunTimers()
check("hors groupe, toi-même, autre préfixe : ignorés ; charabia : rien de retenu", peers["Inconnu"] == nil and peers["Test"] == nil and peers["Mira"] ~= nil and #peers["Mira"].list == 0)
-- Quelqu'un écoute : ta progression part, mais dix secondes au moins après le dernier envoi
later(); OBJ[364][1].numFulfilled = 5; logNow()
check("quelqu'un écoute : ton avancée est dite", #SENT == 2 and SENT[2][2] == "1~P~0~364:k1.5.8;k2.8.8,789:i" .. item .. ".2.8", SENT[2] and SENT[2][2])
logNow()
check("rien de changé : rien de redit", #SENT == 2, #SENT)
-- En combat : attendu, dit à la fin
later(); FIGHT = true; OBJ[364][1].numFulfilled = 6; logNow()
check("en combat : pas de message", #SENT == 2, #SENT)
FIGHT = false; FireEvent("PLAYER_REGEN_ENABLED"); RunTimers()
check("combat fini : l'avancée part", #SENT == 3 and SENT[3][2]:find("k1.6.8", 1, true) ~= nil, SENT[3] and SENT[3][2])
-- Pendant un boss : attendu jusqu'à la fin de la rencontre
later(); FireEvent("ENCOUNTER_START", 1); OBJ[364][1].numFulfilled = 7; logNow()
FireEvent("PLAYER_REGEN_ENABLED"); RunTimers()
check("pendant un boss : pas de message", #SENT == 3, #SENT)
FireEvent("ENCOUNTER_END", 1); RunTimers()
check("boss fini : l'avancée part", #SENT == 4 and SENT[4][2]:find("k1.7.8", 1, true) ~= nil, #SENT)
-- Un membre qui demande ton état (il vient d'allumer l'aide) le reçoit, même inchangé
later(); FireEvent("CHAT_MSG_ADDON", "WFOQ", "1~P~2~", "PARTY", "Mira-Forever"); RunTimers()
check("demande d'un membre : ton état repart", #SENT == 5 and SENT[5][2]:sub(1, 6) == "1~P~0~", #SENT)

-- L'infobulle
local l = tipOn(1501, { "Zombie décérébré", "Les Décérébrés", "Zombie décérébré tué : 7/8" })
check("monstre à tuer : le membre sous la quête déjà nommée par le jeu, sans répéter le titre", #l == 1 and l[1]:find("Godan", 1, true) and l[1]:find("5/8", 1, true) and not l[1]:find("Les Décérébrés", 1, true), table.concat(l, " | "))
check("son nom à la couleur de sa classe", l[1]:find("|cff", 1, true) ~= nil)
l = tipOn(1502)
check("autre objectif de la même quête : son chiffre à lui", #l == 2 and l[1] == "Les Décérébrés" and l[2]:find("2/8", 1, true), table.concat(l, " | "))
ns:SetConfort("questDropTip", true)
l = tipOn(carrier)
check("objet à ramasser, aide des objets allumée : elle écrit ta ligne, ici seulement le membre", #l == 2 and l[1] == "Dards de scorpide" and l[2]:find("Godan", 1, true), table.concat(l, " | "))
l = tipOn(carrier, { "Scorpide", "Dards de scorpide", "  " .. ITEM_NAME .. " : 2/8" })
check("… sous la quête qu'elle a déjà nommée", #l == 1 and l[1]:find("Godan", 1, true), table.concat(l, " | "))
ns:SetConfort("questDropTip", false)
l = tipOn(carrier)
check("objet à ramasser : ta ligne (le même calcul que l'aide des objets), puis le membre qui a fini", #l == 3 and l[1] == "Dards de scorpide" and l[2]:find("2/8", 1, true) and l[3]:find("Godan", 1, true) and l[3]:find(ITEM_NAME, 1, true) and l[3]:find("terminé", 1, true), table.concat(l, " | "))
check("monstre sans quête : rien", #tipOn(99999) == 0)
-- Ce que le jeu écrit déjà sous le nom du membre n'est pas répété
local T = Enum.TooltipDataLineType
l = tipOn(1501, { "Zombie décérébré" }, { lines = { { type = T.QuestTitle, leftText = "Les Décérébrés" }, { type = T.QuestPlayer, leftText = "Godan" }, { type = T.QuestObjective, leftText = "Zombie décérébré tué : 5/8" } } })
check("le jeu cite déjà ce membre : pas de doublon", #l == 0, table.concat(l, " | "))
-- En donjon, le jeu cache l'identifiant du monstre : rien
local t = { _lines = {}, AddLine = function(b, x) b._lines[#b._lines + 1] = x end }
ns._QuestGroupTip(t, {})
check("identifiant caché : rien, sans erreur", #t._lines == 0)
-- En anglais
ns.LANG = "en"
l = tipOn(carrier)
check("en anglais : « done »", l[#l]:find("done", 1, true) ~= nil, l[#l])
ns.LANG = "fr"

-- Un long journal : plusieurs messages, chacun sous la limite du jeu
local keepLog, keepObj = LOG, OBJ
LOG, OBJ = {}, {}
local n = 0
for q, raw in pairs(ns.QUEST_KILLS) do
  if n < 25 and not raw:find(";", 1, true) then
    n = n + 1
    LOG[n] = { questID = q, title = "Q" .. q }
    OBJ[q] = { { type = "monster", text = "x", numFulfilled = 10, numRequired = 20 } }
  end
end
later(); local before = #SENT; logNow()
local parts, all = #SENT - before, ""
for i = before + 1, #SENT do all = all .. SENT[i][2] end
check("long journal : en plusieurs messages (début puis suite), quatre au plus", parts >= 2 and parts <= 4 and SENT[before + 1][2]:sub(1, 6) == "1~P~0~" and SENT[before + 2][2]:sub(1, 6) == "1~P~1~", parts)
ns._QuestGroupHeard(SENT[before + 1][2], "Godan-Forever"); ns._QuestGroupHeard(SENT[before + 2][2], "Godan-Forever")
check("début puis suite : le début remplace, la suite s'ajoute", #peers["Godan Hurlesang"].list > 10 and #peers["Godan Hurlesang"].list <= 60, #peers["Godan Hurlesang"].list)
LOG, OBJ = keepLog, keepObj

-- Un membre s'en va : oublié ; un nouveau arrive : ton état repart
local realCount = GetNumSubgroupMembers
GetNumSubgroupMembers = function() return 1 end
later(); before = #SENT; FireEvent("GROUP_ROSTER_UPDATE"); RunTimers()
check("membre parti : oublié, sans message", peers["Mira"] == nil and peers["Godan Hurlesang"] ~= nil and #SENT == before, #SENT - before)
GetNumSubgroupMembers = realCount
later(); FireEvent("GROUP_ROSTER_UPDATE"); RunTimers()
check("membre arrivé : ton état repart", #SENT == before + 1, #SENT - before)
-- En raid : rien
RAID = true; later(); before = #SENT; FireEvent("GROUP_ROSTER_UPDATE"); logNow()
check("en raid : tout est oublié, rien n'est dit", next(ns._QuestGroupPeers()) == nil and #SENT == before)
RAID = false; later(); FireEvent("GROUP_ROSTER_UPDATE"); RunTimers()
ns._QuestGroupHeard("1~P~0~364:k1.5.8", "Godan-Forever")
-- Groupe quitté : rien n'est gardé
GROUPED = false; before = #SENT; FireEvent("GROUP_ROSTER_UPDATE"); RunTimers()
check("groupe quitté : rien n'est gardé", next(ns._QuestGroupPeers()) == nil and #SENT == before)
check("rien dans les sauvegardes", (function() for k in pairs(WFO_DB or {}) do if tostring(k):lower():find("group") and tostring(k):lower():find("quest") then return false end end return true end)())
-- Aide coupée dans un groupe : les autres oublient ton état (un message vide)
GROUPED = true; later(); FireEvent("GROUP_ROSTER_UPDATE"); RunTimers()
ns._QuestGroupHeard("1~P~0~364:k1.5.8", "Godan-Forever")
before = #SENT; ns:SetConfort("questGroupTip", false); RunTimers()
check("aide coupée : un message vide, et tout est oublié", #SENT == before + 1 and SENT[#SENT][2] == "1~P~0~" and next(ns._QuestGroupPeers()) == nil, SENT[#SENT][2])
ns._QuestGroupHeard("1~P~0~", "Godan-Forever")
print(fails == 0 and "QUÊTES DU GROUPE OK" or (fails .. " échec(s)"))
