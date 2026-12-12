-- Recherche de groupe triée et filtrée (ConfortGroupe.lua) : lecture des annonces, filtres, ordre, boutons, et rien d'écrit dans
-- les tables ni les boutons du jeu
dofile("tools/test/test_drakotan.lua")
local fails = 0
local function check(label, ok, extra) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and extra ~= nil) and (" : " .. tostring(extra)) or "")); if not ok then fails = fails + 1 end end
FireEvent("PLAYER_LOGIN"); RunTimers(); RunTimers()
for _, k in ipairs({ "groupFinder" }) do ns:SetConfort(k, true) end; RunTimers() -- (nouveautés, coupées au départ)
UnitLevel = function() return 24 end
local GROUPED = false
IsInGroup = function() return GROUPED end
UnitIsGroupLeader = function() return true end
CLASS_SORT_ORDER = { "WARRIOR", "PALADIN", "PRIEST", "SHAMAN", "DRUID", "ROGUE", "MAGE", "WARLOCK", "HUNTER" }
local function P(name, class, level, roles, role) return { name = name, classFilename = class, level = level, assignedRole = role or "DAMAGER", lfgRoles = { tank = roles:find("T") ~= nil, healer = roles:find("H") ~= nil, dps = roles:find("D") ~= nil } } end
local R = {
  [1] = { acts = { 799 }, who = { P("Ana", "PRIEST", 23, "H") }, age = 300 },
  [2] = { acts = { 799, 802 }, who = { P("Bob", "WARRIOR", 25, "TD"), P("Cyd", "MAGE", 24, "D"), P("Dan", "MAGE", 24, "D") }, age = 60, rem = { 0, 1, 1 }, comment = "besoin d'un soigneur" },
  [3] = { acts = { 798 }, who = { P("Eve", "WARRIOR", 14, "T") }, age = 900 },
  [4] = { acts = { 802 }, who = { P("Fay", "HUNTER", 26, "D") }, age = 10, guild = 1 },
  [5] = { acts = { 809 }, who = { P("Gus", "DRUID", 48, "THD"), P("Hal", "ROGUE", 47, "D") }, age = 20, rem = { 1, 0, 2 } },
  [6] = { acts = { 799 }, who = { P("Parti", "MAGE", 24, "D") }, age = 20, gone = true },
}
local ORDER = { 5, 2, 1, 3, 4, 6 }
C_LFGList = C_LFGList or {}
C_LFGList.GetFilteredSearchResults = function() return #ORDER, ORDER end
C_LFGList.GetSearchResultInfo = function(id)
  local r = R[id]; if not r then return nil end
  return { activityIDs = r.acts, leaderName = r.secret and SECRET or r.who[1].name, numMembers = #r.who, isDelisted = r.gone or false, hasSelf = r.mine or false, age = r.age, comment = r.comment or "", numGuildMates = r.guild or 0, numCharFriends = 0, numBNetFriends = 0 }
end
C_LFGList.GetSearchResultPlayerInfo = function(id, i) local w = R[id].who[i]; w.isLeader = i == 1; return w end
C_LFGList.GetSearchResultMemberCounts = function(id) local m = R[id].rem or { 1, 1, 3 }; return { TANK_REMAINING = m[1], HEALER_REMAINING = m[2], DAMAGER_REMAINING = m[3] } end
local ACTS = { [799] = { "Les Mortemines", 17, 26 }, [802] = { "La Prison", 24, 32 }, [798] = { "Gouffre de Ragefeu", 13, 18 }, [809] = { "Maraudon", 46, 55 } }
C_LFGList.GetActivityInfoTable = function(a) local t = ACTS[a]; return { shortName = t[1], fullName = t[1], minLevel = t[2], maxLevelSuggestion = t[3], maxNumPlayers = 5 } end
C_LFGListRoles = { GetRoles = function() return { tank = false, healer = true, dps = false } end }
function ns:InstanceList() return { { zid = 1581, ups = 3 }, { zid = 2437, ups = 0 }, { zid = 2100, ups = 1 } } end

-- Les annonces sont reliées aux donjons de l'addon
local missing = 0
for _, zid in pairs(ns._GroupActivities) do if not ns.INSTANCE_INFO[zid] and not ns.INSTANCES[zid] then missing = missing + 1 end end
check("chaque annonce de donjon ou de raid mène à une instance connue", missing == 0, missing)

local function names(list) local t = {}; for _, e in ipairs(list or {}) do t[#t + 1] = e.title and "[" .. e.title .. "]" or e.leader end return table.concat(t, " ") end
local list, kept, all = ns._GroupResults()
check("annonces retirées : oubliées", all == 5 and kept == 5, kept .. "/" .. tostring(all))
check("groupes d'abord quand tu es sans groupe ; ta place libre, puis ta guilde en tête des joueurs", names(list) == "[Groupes] Bob Gus [Joueurs] Fay Ana Eve", names(list))
GROUPED = true
check("en groupe : les joueurs d'abord", names((ns._GroupResults())):find("^%[Joueurs%]"), names((ns._GroupResults()))); GROUPED = false
local F = ns._GroupFilter
F.role.H = true
check("rôle soigneur : qui soigne, et les groupes qui en cherchent un", names((ns._GroupResults())) == "[Groupes] Bob [Joueurs] Ana", names((ns._GroupResults())))
F.role = { T = true }
check("rôle tank", names((ns._GroupResults())) == "[Groupes] Gus [Joueurs] Eve", names((ns._GroupResults())))
F.role, F.class = {}, { PRIEST = true, HUNTER = true }
check("classes : seulement des joueurs", names((ns._GroupResults())) == "[Joueurs] Fay Ana", names((ns._GroupResults())))
F.class, F.level = {}, true
check("proches de ton niveau", names((ns._GroupResults())) == "[Groupes] Bob [Joueurs] Fay Ana", names((ns._GroupResults())))
F.level, F.ups = nil, true
check("donjons qui t'améliorent", names((ns._GroupResults())) == "[Groupes] Bob Gus [Joueurs] Ana", names((ns._GroupResults())))
F.ups = nil
check("le donjon qui t'améliore est nommé en premier", (function() for _, e in ipairs((ns._GroupResults())) do if e.leader == "Bob" then return e.acts[1].name == "Les Mortemines" and e.ups == 3 end end end)())

-- La fenêtre du jeu
hooksecurefunc = function(t, n, f) local o = t[n]; t[n] = function(...) local r = { o(...) }; f(...); return unpack(r) end end
unpack = unpack or table.unpack
LFGParentFrame = CreateFrame("Frame", "LFGParentFrame", UIParent); LFGParentFrame:SetSize(458, 535)
LFGBrowseFrame = CreateFrame("Frame", "LFGBrowseFrame", LFGParentFrame); LFGBrowseFrame:SetSize(458, 535)
LFGBrowseFrame.ScrollBox = CreateFrame("Frame", nil, LFGBrowseFrame)
LFGBrowseFrame.results, LFGBrowseFrame.searching = { 4, 3, 1, 2, 5, 6 }, false -- (l'ordre choisi par le jeu)
LFGParentFrame:Show(); LFGBrowseFrame:Show()
function LFGBrowseFrame:UpdateResults() end
local before = LFGBrowseFrame.UpdateResults
check("avant le chargement : rien", ns._GroupView() == nil)
FireEvent("ADDON_LOADED", "Blizzard_GroupFinder_VanillaStyle"); RunTimers()
local v = ns._GroupView()
check("liste posée dans la fenêtre du jeu", v and v.list._shown and v.bar._shown and #v.chips == 14, v and #v.chips)
check("la liste du jeu n'est pas touchée", table.concat(LFGBrowseFrame.results, " ") == "4 3 1 2 5 6" and #ORDER == 6)
check("à égalité, l'ordre du jeu", names((ns._GroupResults())) == "[Groupes] Bob Gus [Joueurs] Fay Ana Eve", names((ns._GroupResults())))
R[1].acts, R[3].acts = { 798 }, { 798 }
check("à égalité, l'ordre du jeu et non celui du serveur", names((ns._GroupResults())) == "[Groupes] Bob Gus [Joueurs] Fay Eve Ana", names((ns._GroupResults())))
R[1].acts = { 799 }
local function shown() local n = 0; for _, r in ipairs(v.rows) do if r._shown and r.e then n = n + 1 end end return n end
check("cinq annonces affichées", shown() == 5, shown())
local row; for _, r in ipairs(v.rows) do if r.e and r.e.leader == "Bob" then row = r end end
check("places cherchées, améliorations", row.side._text:find("cherche") and row.low._text:find("3 améliorations") and row.name._text:find("3/5"), row.side._text .. " / " .. row.low._text)
row:GetScript("OnEnter")(row)
check("au survol : membres et commentaire", pcall(row:GetScript("OnEnter"), row)); row:GetScript("OnLeave")(row)
-- Boutons
local SAID, INV, ASK
ns.WhisperReady = function(who, text) SAID = { who, text } return true end
C_PartyInfo = C_PartyInfo or {}
C_PartyInfo.InviteUnit = function(n) INV = n end
C_PartyInfo.RequestInviteFromUnit = function(n) ASK = n end
check("rien de choisi : boutons éteints", v.chosen == nil)
row:GetScript("OnClick")(row)
check("un groupe choisi : demander à venir", v.chosen and v.chosen.leader == "Bob" and v.go._text == "Demander à venir" and not SAID and not ASK, v.go._text)
v.go:GetScript("OnClick")(v.go); check("la demande part au clic, au chef du groupe", ASK == "Bob" and not INV)
v.say:GetScript("OnClick")(v.say)
check("message préparé, avec ton rôle et le donjon", SAID and SAID[1] == "Bob" and SAID[2]:find("soigneur niveau 24") and SAID[2]:find("Les Mortemines"), SAID and SAID[2])
local solo; for _, r in ipairs(v.rows) do if r.e and r.e.leader == "Ana" then solo = r end end
solo:GetScript("OnClick")(solo); v.go:GetScript("OnClick")(v.go)
check("un joueur choisi : l'inviter", INV == "Ana" and v.go._text == "Inviter")
-- Filtres par les cases
v.chips[2]:GetScript("OnClick")(v.chips[2])
check("case Soigneurs : la liste se réduit", shown() == 2 and F.role.H, shown())
check("compteur « 2 / 5 »", v.count._text == "2 / 5", v.count._text)
F.class.WARLOCK = true; ns._GroupPaint()
check("aucune annonce : le dire, et proposer de tout montrer", v.none._shown and v.none._text:find("5 sont cachées") and v.all._shown, v.none._text)
v.all:GetScript("OnClick")(v.all); check("tout montrer", shown() == 5 and not next(F.role))
-- La liste du jeu revient d'un clic
v.swap:GetScript("OnClick")(v.swap); check("liste du jeu rendue", not v.list._shown and not v.foot._shown and not v.bar._shown and v.swap._shown)
v.swap:GetScript("OnClick")(v.swap); check("et la nôtre reprise", v.list._shown)
LFGBrowseFrame.searching = true; ns._GroupPaint(); check("pendant la recherche : l'attente du jeu se voit", not v.list._shown); LFGBrowseFrame.searching = false
R[2].secret = true; SECRET = setmetatable({}, {}); ns._GroupPaint()
check("noms cachés par le jeu : sa liste reste", not v.list._shown); R[2].secret = nil
ORDER, LFGBrowseFrame.results = {}, {}; ns._GroupPaint(); check("aucun résultat : l'affichage du jeu", not v.list._shown); ORDER = { 1, 2 }
ns:SetConfort("groupFinder", false); check("option coupée : plus rien", not v.list._shown and not v.swap._shown and not v.bar._shown)
ns:SetConfort("groupFinder", true); check("option remise", v.list._shown)
local j = 0; for m in pairs(ns.db.errLog or {}) do j = j + 1; print("   ", m) end
check("aucune erreur au journal", j == 0, j)
print(fails == 0 and "OK     recherche de groupe" or ("ÉCHEC  " .. fails))
if fails > 0 then os.exit(1) end
