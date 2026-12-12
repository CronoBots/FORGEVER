-- Objet donné par une quête : la suite de quêtes qui y mène (faites, dans le journal, à prendre) dans son détail, et un
-- repère chez qui donne la prochaine quête à prendre
dofile("tools/test/wowmock.lua")
PLAYER = { class = "WARRIOR", level = 60, faction = "Alliance", name = "Drakotan" }
local DONE, LOG = {}, {}
C_QuestLog.GetAllCompletedQuestIDs = function() local t = {}; for id in pairs(DONE) do t[#t + 1] = id end; if #t == 0 then t[1] = 1 end return t end
C_QuestLog.GetNumQuestLogEntries = function() return #LOG end
C_QuestLog.GetInfo = function(i) return LOG[i] and { questID = LOG[i], title = "Q" .. LOG[i], isHeader = false } or nil end
C_QuestLog.IsQuestFlaggedCompleted = function(id) return DONE[id] or false end
C_QuestLog.IsOnQuest = function(id) for _, q in ipairs(LOG) do if q == id then return true end end return false end
local ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
local fails = 0
local function check(label, ok, why) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why ~= nil) and (" · " .. tostring(why)) or "")); if not ok then fails = fails + 1 end end

-- Objet 2041 : récompense de « La Confrérie défias » (quête 166), suite de 7 quêtes en Marche de l'Ouest
local c = ns:QuestChain(166)
check("suite : 7 étapes, de la 65 à la 166", c and #c.steps == 7 and c.steps[1].id == 65 and c.steps[7].id == 166, c and #c.steps)
check("rien de fait : la première à prendre, chez Gryan Stoutmantle", c.next == 65 and c.giver and c.giver.map == 1436 and c.giver.name:find("Gryan", 1, true) ~= nil, c.giver and c.giver.name)
-- Deux étapes faites, la troisième dans le journal : rien à prendre
DONE[65], DONE[132] = true, true
LOG = { c.steps[3].id }
c = ns:QuestChain(166)
check("faites et dans le journal", c.steps[1].state == "done" and c.steps[2].state == "done" and c.steps[3].state == "log" and c.steps[4].state == "todo")
check("étape dans le journal : pas de repère", c.next == nil and c.giver == nil)
-- Troisième rendue : la quatrième à prendre
DONE[c.steps[3].id] = true; LOG = {}
c = ns:QuestChain(166)
check("la suivante à prendre", c.next == c.steps[4].id and c.giver ~= nil, c.next)

-- Détail de l'objet (pages Améliorations, liste de souhaits…) : la suite, et le repère à la place du lien dans le chat
local info = ns._HubItemDetail({ id = 2041 })
local block
for _, l in ipairs(info.lines) do if tostring(l[1]):find("Suite de quêtes", 1, true) then block = l[2] end end
check("bloc « Suite de quêtes · 7 étapes »", block ~= nil and info.lines[#info.lines] and true)
check("faites en vert, la prochaine en blanc", block and block:find("✓", 1, true) and block:find("•", 1, true) and true, block)
check("bouton : repère chez le donneur", info.secondary and info.secondary[1]:find("Repère", 1, true) ~= nil, info.secondary and info.secondary[1])
local went
local GO = ns.GoTo; ns.GoTo = function(m, x, y, label) went = { m, x, y, label }; return true end
info.secondary[2](); ns.GoTo = GO
check("clic : repère sur la carte", went and went[1] == c.giver.map and went[2] == c.giver.x)
-- Suite finie : le lien dans le chat revient
DONE[166] = true
for _, s in ipairs(c.steps) do DONE[s.id] = true end
info = ns._HubItemDetail({ id = 2041, link = LINK(2041) })
check("suite finie : pas de repère, le lien dans le chat", info.secondary and info.secondary[1] == "Lien dans le chat", info.secondary and info.secondary[1])
-- Objet qui ne vient pas d'une quête : rien de plus
info = ns._HubItemDetail({ id = 19019 })
local any = false
for _, l in ipairs(info.lines) do if tostring(l[1]):find("Suite de quêtes", 1, true) then any = true end end
check("objet de boss : pas de suite", not any)
print(fails == 0 and "SUITE DE QUÊTES D'UN OBJET OK" or (fails .. " ÉCHEC(S)"))
os.exit(fails == 0 and 0 or 1)
