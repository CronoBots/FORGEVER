-- Rang JcJ moyen du groupe (01/01/2027, « est-ce possible de savoir le rank moyen de mon groupe ou raid ? ») : l'inspection du
-- jeu d'abord, puis la fiche partagée, puis le titre ; un rang inconnu ne compte jamais pour zéro.
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Test" }
local now = 1000
GetTime = function() return now end
local HOOKS = {}
hooksecurefunc = function(a, b, c) if type(a) == "string" then HOOKS[a] = b end end
C_MajorFactions = C_MajorFactions or {}
C_MajorFactions.GetMajorFactionProgressionInfo = function() return { renownLevel = 8, renownReputationEarned = 1, renownLevelThreshold = 10 } end
-- Un faux groupe : { nom, famille, rang réel, titre, visible }
local P, RAID, GROUP, PVP, COMBAT, WINDOW = { { "Test", "Un", 8 } }, false, false, nil, false, false
local function who(u)
  if u == "player" then return not RAID and P[1] or P[1] end
  local r, n = tostring(u):match("^(raid)(%d+)$"); if r then return RAID and P[tonumber(n)] or nil end
  local p, m = tostring(u):match("^(party)(%d)$"); if p then return not RAID and P[tonumber(m) + 1] or nil end
end
IsInRaid = function() return RAID end
IsInGroup = function() return GROUP end
IsInInstance = function() return PVP ~= nil, PVP or "none" end
InCombatLockdown = function() return COMBAT end
UnitExists = function(u) return who(u) ~= nil end
UnitName = function(u) local p = who(u); if p then return p[1], p[2] end end
UnitGUID = function(u) local p = who(u); return p and "G-" .. p[1] or nil end
UnitIsUnit = function(a, b) return who(a) ~= nil and who(a) == who(b) end
UnitClass = function(u) return "Guerrier", "WARRIOR" end
UnitIsConnected = function(u) return who(u) ~= nil end
UnitIsVisible = function(u) local p = who(u); return p ~= nil and p[5] ~= false end
CanInspect = function() return true end
UnitIsDeadOrGhost = function() return false end
UnitPVPName = function(u) local p = who(u); return p and ((p[4] and p[4] .. " " or "") .. p[1] .. " " .. p[2]) or nil end
InspectFrame = { IsShown = function() return WINDOW end }
local asked, answer = {}, nil
NotifyInspect = function(u) local p = who(u); asked[#asked + 1] = p[1]; answer = p; if HOOKS.NotifyInspect then HOOKS.NotifyInspect(u) end end
GetInspectHonorData = function() return 1, 2, 3, 4, 50, 6, answer and answer[3] or 0, 0, 0 end

C_Timer.NewTimer = C_Timer.NewTimer or function(d, fn) local t = {}; function t.Cancel(x) x.off = true end; C_Timer.After(d, function() if not t.off then fn() end end); return t end
ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
local fails = 0
local function check(label, ok, why) if not ok then fails = fails + 1; print("ÉCHEC  " .. label .. (why ~= nil and (" · " .. tostring(why)) or "")) end end
local function clean(x) return (tostring(x or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
-- Le jeu répond à la dernière demande (signal : honor = false, sans le signal du rang)
local function reply(honor)
  local g = "G-" .. asked[#asked]
  FireEvent("INSPECT_READY", g)
  if honor ~= false then FireEvent("INSPECT_HONOR_UPDATE") end
end
local function text() local l = ns._GroupRankLine(); return l and l:IsShown() and clean(l.text:GetText()) or nil end

check("réglage éteint au départ, dans PvP", ns.ConfortRow("groupRank") ~= nil and not ns:ConfortOn("groupRank"))
P = { { "Test", "Un", 8 }, { "Ana", "Bel", 12, nil }, { "Cyr", "Dol", 0, nil }, { "Eve", "Fox", 9, "Centurion", false } }
GROUP = true
ns._GroupRankDraw(); check("éteint : rien à l'écran, personne n'est inspecté", text() == nil and #asked == 0)

ns:SetConfort("groupRank", true)
-- 1. Seul le titre d'Eve est connu, et ton rang : (8 + 9) / 2, les deux autres ne comptent pas pour zéro
check("moyenne sur les seuls rangs connus, et sur combien", text() == "Rang moyen 8.5  2/4", text())
check("un seul joueur demandé à la fois", #asked == 1 and asked[1] == "Ana", table.concat(asked, ","))
ns._GroupRankDraw(); ns._GroupRankDraw()
check("redessinée : pas de nouvelle demande tout de suite", #asked == 1, #asked)
-- 2. La réponse : Ana 12, puis Cyr, vraiment sans rang
reply(); now = now + 4; ns._GroupRankDraw()
check("rang lu dans l'inspection", text() == "Rang moyen 9.7  3/4", text())
check("puis le suivant", #asked == 2 and asked[2] == "Cyr", table.concat(asked, ","))
reply(); now = now + 4; ns._GroupRankDraw()
check("sans rang, dit par le jeu : compte pour zéro, tous connus", text() == "Rang moyen 7.2" or text() == "Rang moyen 7.3", text())
check("Eve, hors de vue, n'est pas demandée", #asked == 2, table.concat(asked, ","))
P[4][5] = true; now = now + 4; ns._GroupRankDraw()
check("Eve arrive : son vrai rang est lu aussi", asked[3] == "Eve"); reply()
-- 3. L'infobulle
do
  local said = {}
  local al, ad = GameTooltip.AddLine, GameTooltip.AddDoubleLine
  GameTooltip.AddLine = function(_, t) said[#said + 1] = clean(t) end
  GameTooltip.AddDoubleLine = function(_, a, b) said[#said + 1] = clean(a) .. " = " .. clean(b) end
  ns._GroupRankLine():GetScript("OnEnter")(ns._GroupRankLine())
  local s = table.concat(said, "\n")
  check("infobulle : du plus haut rang au plus bas", s:find("Ana Bel = .-12.-Eve Fox = .-9.-Test Un = .-8.-Cyr Dol = sans rang") ~= nil, s)
  check("tout est lu : aucune ligne « pas encore lu »", not s:find("pas encore lu", 1, true))
  GameTooltip.AddLine, GameTooltip.AddDoubleLine = al, ad
end
-- 4. Jamais en combat, ni pendant que tu inspectes quelqu'un
P[5] = { "Gus", "Hal", 5 }; now = now + 10
COMBAT = true; ns._GroupRankDraw(); check("en combat : aucune demande", #asked == 3)
COMBAT, WINDOW = false, true; now = now + 10; ns._GroupRankDraw(); check("fenêtre « Inspecter » ouverte : aucune demande", #asked == 3)
WINDOW = false; now = now + 10; ns._GroupRankDraw(); check("ensuite, si", #asked == 4 and asked[4] == "Gus")
-- 5. Réponse pour quelqu'un d'autre, ou sans preuve : rien n'est retenu
FireEvent("INSPECT_READY", "G-Autre"); FireEvent("INSPECT_HONOR_UPDATE")
ns._GroupRankDraw(); check("réponse d'un autre joueur : ignorée", text():find("4/5", 1, true) ~= nil, text())
-- 6. Demande d'un autre addon juste par-dessus la nôtre : la réponse est douteuse, on la laisse
now = now + 61; ns._GroupRankDraw(); check("redemandé une minute plus tard", asked[5] == "Gus", table.concat(asked, ","))
now = now + 1; NotifyInspect("party1"); reply(); ns._GroupRankDraw()
check("deux demandes mêlées : rien n'est retenu pour Gus", text():find("4/5", 1, true) ~= nil, text())
-- 7. Sans le signal du rang : un rang positif et différent du dernier lu suffit, une seconde après
now = now + 61; ns._GroupRankDraw(); check("encore demandé", asked[#asked] == "Gus"); reply(false); RunTimers()
check("sans le signal du jeu : rang positif retenu", text() and not text():find("/", 1, true), text())
-- 8. La fiche partagée par un joueur de FORGEVER, et un rang qui monte
P[5] = { "Ivy", "Jon", 3, nil, false }
ns.db.world = ns.db.world or {}; ns.db.world[ns.GuildFullName("Ivy Jon")] = { t = 1, vt = 1, pvp = "400.11" }
local list = ns._GroupRank()
check("fiche partagée lue", list[5].rank == 11, list[5].rank)
P[2][4] = "Général"; list = ns._GroupRank()
check("titre du même rang : rien ne change", list[2].rank == 12, list[2].rank)
P[3][4] = "Éclaireur"; list = ns._GroupRank()
check("titre plus haut que le rang lu : il vient de monter", list[3].rank == 1, list[3].rank)
P[3][4] = "Explorateur"; list = ns._GroupRank()
check("un titre sans rapport avec le PvP ne dit rien", list[3].rank == 0, list[3].rank)
-- 9. Valeurs impossibles ou secrètes
P[5] = { "Kim", "Lou", 240 }; now = now + 100; ns._GroupRankDraw(); reply(); list = ns._GroupRank()
check("niveau d'honneur de la version moderne (240) : refusé", list[5].rank == nil, list[5].rank)
-- 10. En raid de 40, et au-dessus des cadres du jeu
RAID = true; P = { P[1] }
for i = 2, 40 do P[i] = { "Raid" .. i, "X", i % 15, nil } end
CompactRaidFrameContainer = CreateFrame("Frame", nil, UIParent); CompactRaidFrameContainer:Show()
local before, t0 = #asked, os.clock()
for _ = 1, 45 do now = now + 4; ns._GroupRankDraw(); if #asked > before then before = #asked; reply() end end
check("raid de 40 : tout le monde est lu, un par un", text() and not text():find("/", 1, true), text())
local sum = 8; for i = 2, 40 do sum = sum + i % 15 end
check("et la moyenne est juste", text() == string.format("Rang moyen %.1f", sum / 40), text())
check("45 dessins en raid de 40 : rapide", os.clock() - t0 < 1, os.clock() - t0)
local rel; do local l = ns._GroupRankLine(); l.SetPoint = function(_, _, r) rel = r end; ns._GroupRankDraw() end; check("posée au-dessus des cadres de raid du jeu", rel == CompactRaidFrameContainer)
-- 11. Champ de bataille, groupe quitté, option coupée
PVP = "pvp"; ns._GroupRankDraw(); check("champ de bataille : cachée (le rang y est déjà à côté des logos)", text() == nil)
PVP = nil; ns._GroupRankDraw(); check("sortie : revenue", text() ~= nil)
GROUP = false; ns._GroupRankDraw(); check("groupe quitté : cachée", text() == nil)
GROUP = true; ns:SetConfort("groupRank", false); check("coupée : cachée", text() == nil)
print(fails == 0 and "RANG DU GROUPE : OK" or ("RANG DU GROUPE : " .. fails .. " défaut(s)"))
if fails > 0 then os.exit(1) end
