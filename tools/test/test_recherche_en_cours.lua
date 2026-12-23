-- Cadre de recherche en cours (23/12/2026 : « remplacer l'œil de recherche par un cadre plus professionnel ») : files de
-- champ de bataille, donjon, groupe annoncé et candidatures ; l'œil du jeu, invisible, sur « Gérer », puis rendu
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Test" }
WFO_DB = { optsV = 14, opts = {}, usageMode = "all", confort = { bgStats = true, bgLive = true } }
NOW = 1000
function GetTime() return NOW end
local fails = 0
local function check(label, ok, why) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why ~= nil) and (" · " .. tostring(why)) or "")); if not ok then fails = fails + 1 end end
-- L'œil du jeu
local eye = CreateFrame("Frame"); local P = { { "CENTER", "mini", "CENTER", -68, -68 } }
rawset(eye, "GetNumPoints", function() return #P end); rawset(eye, "GetPoint", function(_, i) return unpack(P[i or 1] or {}) end)
rawset(eye, "ClearAllPoints", function() P = {} end); rawset(eye, "SetPoint", function(_, ...) P[#P + 1] = { ... } end)
rawset(eye, "SetAllPoints", function(_, r) P = { { "ALL", r } } end)
rawset(eye, "SetAlpha", function(s, a) rawset(s, "_a", a) end); rawset(eye, "IsVisible", function() return true end)
QueueStatusButton = eye
local Q = {}
GetMaxBattlefieldID = function() return 2 end
GetBattlefieldStatus = function(i) local q = Q[i]; if q then return q.s, q.n, 0, false, q.pause end return "none" end
GetBattlefieldTimeWaited = function(i) return Q[i] and Q[i].w or 0 end
GetBattlefieldEstimatedWaitTime = function(i) return Q[i] and Q[i].e or 0 end
GetBattlefieldPortExpiration = function() return 75 end
local ENTRY, APPS, APPL = false, {}, 0
C_LFGList = C_LFGList or {}
C_LFGList.HasActiveEntryInfo = function() return ENTRY end
C_LFGList.GetActiveEntryInfo = function() return { activityIDs = { 796, 797 } } end
C_LFGList.GetNumApplicants = function() return APPL, APPL end
C_LFGList.GetApplications = function() return APPS end
C_LFGList.GetApplicationInfo = function(id) return id, id == 9 and "invited" or "applied" end
C_LFGList.GetSearchResultInfo = function() return { activityIDs = { 800 } } end
C_LFGList.GetActivityFullName = function(id) return "Activité " .. id end
local INST = "none"; IsInInstance = function() return INST ~= "none", INST end
local ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
check("coupé au départ, mais gardé chez qui avait le compteur de file", ns.ConfortRow("queueCard").def == false and ns:ConfortOn("queueCard"))
check("bilan de fin de partie : retiré", ns.ConfortRow("bgRecap") == nil and ns._BGRecap == nil)
local win = ns._QueueCard()
check("rien en cours : pas de cadre", win == nil or not win:IsShown())
Q[1] = { s = "queued", n = "Îles des Sombrelances", w = 338000, e = 1680000 }
FireEvent("UPDATE_BATTLEFIELD_STATUS", 1); win = ns._QueueCard()
local r = win.rows[1]
check("en file : nom, temps passé, attente estimée", win:IsShown() and win.title:GetText() == "Recherche en cours" and r.name:GetText() == "Îles des Sombrelances"
  and r.time:GetText() == "5:38" and r.status:GetText() == "Attente estimée : 28 min", r.status:GetText())
check("barre : la part de l'attente passée", r.part and math.abs(r.part - 338 / 1680) < 0.01, r.part)
check("l'œil : invisible, posé sur « Gérer »", eye._a == 0 and P[1][1] == "ALL" and P[1][2] == win.manage and win.manage:IsShown())
Q[1].w = 1800000; ns._QueueCard()
check("plus long que prévu : dit, barre pleine", r.status:GetText() == "Plus long que prévu (28 min)" and r.part == 1, r.status:GetText())
Q[1].e = 0; ns._QueueCard(); check("attente que le jeu ne donne pas", r.status:GetText() == "Attente estimée inconnue" and not r.part, r.status:GetText())
Q[1].pause = true; ns._QueueCard(); check("en pause", r.status:GetText() == "En pause"); Q[1].pause = nil
-- Plusieurs à la fois, la réponse attendue d'abord
Q[2] = { s = "confirm", n = "Bassin d'Arathi" }; ENTRY, APPL, APPS = true, 2, { 8, 9 }
ns._QueueCard()
local t = {}; for _, x in ipairs(win.rows) do if x:IsShown() then t[#t + 1] = x.name:GetText() .. " : " .. x.status:GetText() end end
t = table.concat(t, " | ")
check("cinq recherches, celles à répondre en tête", win.title:GetText() == "5 recherches en cours" and win.rows[1].name:GetText() == "Bassin d'Arathi" and win.rows[1].status:GetText() == "Ta place est prête"
  and win.rows[1].time:GetText() == "1:15" and win.rows[5].status:GetText() == "Candidature envoyée", t)
check("groupe annoncé : activité et candidats", t:find("Activité 796 +1 : Groupe annoncé · 2 candidats", 1, true) ~= nil, t)
check("invitation reçue", t:find("Activité 800 : Invitation reçue", 1, true) ~= nil, t)
-- Donjon
Q, ENTRY, APPS = {}, false, {}
NUM_LE_LFG_CATEGORYS = 1; local MODE = "queued"; GetLFGMode = function() return MODE end
GetLFGQueueStats = function() return true, 0, 1, 0, 2, 1, 1, 3, 1, 1, "Mortemines", 0, 0, 0, 0, 600, NOW - 60 end
ns._QueueCard(); check("donjon : nom, temps, attente", win.rows[1].name:GetText() == "Mortemines" and win.rows[1].time:GetText() == "1:00" and win.rows[1].status:GetText() == "Attente estimée : 10 min", win.rows[1].time:GetText())
check("les autres lignes partent", not win.rows[2]:IsShown() and not (win.lines[1] and win.lines[1]:IsShown()))
MODE = "proposal"; ns._QueueCard(); check("groupe trouvé", win.rows[1].status:GetText() == "Groupe trouvé")
-- Mode Édition, champ de bataille, fin, fermeture : l'œil revient à sa place
EditModeManagerFrame = CreateFrame("Frame"); EditModeManagerFrame:Show(); ns._QueueCard()
local function back() return eye._a == 1 and P[1] and P[1][1] == "CENTER" and P[1][4] == -68 end
check("Mode Édition : l'œil est rendu", back()); EditModeManagerFrame:Hide(); ns._QueueCard(); check("ensuite, de nouveau « Gérer »", eye._a == 0)
INST = "pvp"; ns._QueueCard(); check("en champ de bataille : pas de cadre, l'œil est rendu", not win:IsShown() and back()); INST = "none"
ns._QueueCard(); MODE = nil; ns._QueueCard(); check("plus de recherche : cadre parti, l'œil est rendu", not win:IsShown() and back())
MODE = "queued"; ns._QueueCard(); ns:SetConfort("queueCard", false); check("option coupée : pareil", not win:IsShown() and back())
if fails > 0 then error(fails .. " échec(s)") end
print("RECHERCHE EN COURS OK")
