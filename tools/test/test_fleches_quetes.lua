-- Flèches des récompenses de quête (Overlays.lua) : une flèche sur CHAQUE récompense qui t'améliore, au choix ou donnée
-- d'office, dans la fenêtre de la quête comme dans le journal (fenêtre de la carte), jamais sur ce que tu ne peux pas
-- porter ; la récompense conseillée garde la sienne ; option coupée : aucune flèche.
dofile("tools/test/wowmock.lua")
PLAYER = { class = "WARRIOR", level = 60, faction = "Horde", name = "Test" }
hooksecurefunc = function(a, b, c)
  if type(a) == "string" then local old = _G[a]; _G[a] = function(...) local r = old(...); b(...); return r end
  else local old = a[b]; a[b] = function(...) local r = old(...); c(...); return r end end
end
QuestInfo_Display = function() end
ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
local fails = 0
local function check(label, ok, why) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why ~= nil) and (" · " .. tostring(why)) or "")); if not ok then fails = fails + 1 end end

local function cadre()
  local f = CreateFrame("Frame")
  f.IsVisible = function(s) return s._shown end
  return f
end
-- Six objets équipables : 1 à 3 au choix, 4 et 5 donnés d'office, 6 une monnaie (pas un objet)
for i = 1, 6 do INSTANT[9100 + i] = "INVTYPE_HEAD" end
local UP = { [9101] = true, [9103] = true, [9104] = true }
ns.IsUpgrade = function(_, link) return UP[tonumber(link:match("item:(%d+)"))] or false end
local function buttons(f)
  f.RewardButtons = {}
  local kinds = { "choice", "choice", "choice", "reward", "reward", "reward" }
  for i = 1, 6 do
    local b = cadre(); b.type = kinds[i]; b.objectType = i == 6 and "currency" or "item"
    b._id = i <= 3 and i or i - 3
    b:Show(); f.RewardButtons[i] = b
  end
  f:Show()
end
QuestInfoFrame = { questLog = false }
QuestInfoRewardsFrame = cadre(); buttons(QuestInfoRewardsFrame)
MapQuestInfoRewardsFrame = cadre(); buttons(MapQuestInfoRewardsFrame)
-- Fenêtre de la quête : liens du PNJ ; journal : liens du journal
GetQuestItemLink = function(kind, i) return LINK(9100 + (kind == "choice" and i or i + 3)) end
GetQuestLogItemLink = function(kind, i) return LINK(9100 + (kind == "choice" and i or i + 3)) end
local USABLE = {}
GetQuestItemInfo = function(kind, i) local id = 9100 + (kind == "choice" and i or i + 3); return "Objet", 1, 1, 3, not USABLE[id] end
GetQuestLogChoiceInfo = function(i) return "Objet", 1, 1, 3, not USABLE[9100 + i] end
GetQuestLogRewardInfo = function(i) return "Objet", 1, 1, 3, not USABLE[9103 + i] end

local function arrows(f)
  local out = {}
  for i, b in ipairs(f.RewardButtons) do if b.WFOArrow and b.WFOArrow._shown then out[#out + 1] = i end end
  return table.concat(out, ",")
end
ns.opts.questReward = true
ns._HookQuestRewards()
MapQuestInfoRewardsFrame:Hide()
QuestInfo_Display(); RunTimers()
check("fenêtre de la quête : chaque amélioration, au choix et d'office", arrows(QuestInfoRewardsFrame) == "1,3,4", arrows(QuestInfoRewardsFrame))
check("carte cachée : rien dessus", arrows(MapQuestInfoRewardsFrame) == "")
USABLE[9103] = true
QuestInfo_Display(); RunTimers()
check("récompense que tu ne peux pas porter : pas de flèche", arrows(QuestInfoRewardsFrame) == "1,4", arrows(QuestInfoRewardsFrame))
USABLE[9103] = nil
-- Journal (fenêtre de la carte) : ses propres fonctions
QuestInfoRewardsFrame:Hide(); MapQuestInfoRewardsFrame:Show(); QuestInfoFrame.questLog = true
local asked = 0
local logLink = GetQuestLogItemLink
GetQuestLogItemLink = function(...) asked = asked + 1; return logLink(...) end
UP[9105] = true
QuestInfo_Display(); RunTimers()
check("journal : chaque amélioration aussi", arrows(MapQuestInfoRewardsFrame) == "1,3,4,5", arrows(MapQuestInfoRewardsFrame))
check("journal : liens lus dans le journal", asked >= 5, asked)
check("fenêtre de la quête cachée : ses flèches s'en vont", arrows(QuestInfoRewardsFrame) == "")
UP[9105] = nil
-- Conseil de CheckQuestRewards : le choix le plus cher garde sa flèche quand rien n'améliore
QuestInfoFrame.questLog = false; MapQuestInfoRewardsFrame:Hide(); QuestInfoRewardsFrame:Show()
QuestInfoFrame.rewardsFrame = QuestInfoRewardsFrame
UP = {}
QUEST_CHOICES = { LINK(9101), LINK(9102), LINK(9103) }
local realInfo = C_Item.GetItemInfo
C_Item.GetItemInfo = function(link) local id = tonumber(link:match("item:(%d+)")); return "x", link, 2, 60, 55, "", "", 1, "", 1, id == 9102 and 900 or 100 end
ns.UpgradeGain = function() return nil end
ns:CheckQuestRewards(); RunTimers()
check("rien n'améliore : la plus chère garde sa flèche", arrows(QuestInfoRewardsFrame) == "2", arrows(QuestInfoRewardsFrame))
QuestInfo_Display(); RunTimers()
check("… même après que le jeu a rempli la fenêtre", arrows(QuestInfoRewardsFrame) == "2", arrows(QuestInfoRewardsFrame))
C_Item.GetItemInfo = realInfo
-- Option coupée : plus aucune flèche
UP = { [9101] = true }
ns.opts.questReward = false
ns:CheckQuestRewards(); QuestInfo_Display(); RunTimers()
check("option coupée : aucune flèche", arrows(QuestInfoRewardsFrame) == "", arrows(QuestInfoRewardsFrame))
print(fails == 0 and "FLÈCHES DES QUÊTES OK" or (fails .. " ÉCHEC(S)"))
os.exit(fails == 0 and 0 or 1)
