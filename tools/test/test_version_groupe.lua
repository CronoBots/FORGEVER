-- Version plus récente vue dans le groupe ou le raid (12/12/2026) : question en rejoignant un groupe, réponse d'un
-- membre qui a plus récent, un mot à l'écran une seule fois ; rien sans l'option ; une version d'essai jamais annoncée
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Test" }
ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
local fails = 0
local function check(label, ok, why) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why ~= nil) and (" · " .. tostring(why)) or "")); if not ok then fails = fails + 1 end end
local notices = {}
ns.Notice = function(t) notices[#notices + 1] = tostring(t) end
local MINE = "3.10.0"
C_AddOns.GetAddOnMetadata = function(_, k) if k == "Version" then return MINE end end
local CLOCK = 1000
GetTime = function() return CLOCK end
local function sent(prefix) local out = {}; for _, s in ipairs(SENT) do if s[1] == prefix then out[#out + 1] = s end end return out end

-- Option coupée : rien n'est envoyé, rien n'est dit
GROUP = "PARTY"
IsInGroup = function() return GROUP ~= nil end
IsInRaid = function() return GROUP == "RAID" end
SENT = {}
FireEvent("GROUP_JOINED"); RunTimers()
check("option coupée : aucune question au groupe", #sent("WFOV") == 0)
FireEvent("CHAT_MSG_ADDON", "WFOV", "V~9.0.0", "PARTY", "Ami")
check("option coupée : rien à l'écran", #notices == 0)

ns:SetConfort("versionNotice", true)
check("option dans les réglages, coupée au départ", ns.ConfortRow("versionNotice").def == false)
-- En rejoignant un groupe : une question, une seule pour une rafale de changements
SENT = {}
FireEvent("GROUP_JOINED"); FireEvent("GROUP_ROSTER_UPDATE"); FireEvent("GROUP_ROSTER_UPDATE"); RunTimers()
local q = sent("WFOV")
check("groupe rejoint : une question avec ta version", #q == 1 and q[1][2] == "Q~3.10.0" and q[1][3] == "PARTY", q[1] and q[1][2])
FireEvent("GROUP_ROSTER_UPDATE"); RunTimers()
check("pas plus d'une fois par minute", #sent("WFOV") == 1)
CLOCK = CLOCK + 61; GROUP = "RAID"
FireEvent("GROUP_ROSTER_UPDATE"); RunTimers()
q = sent("WFOV")
check("raid : la question part sur le canal du raid", #q == 2 and q[2][3] == "RAID", q[2] and q[2][3])

-- Un membre plus ancien demande : on répond (une fois), sauf si un autre l'a déjà fait
SENT = {}
FireEvent("CHAT_MSG_ADDON", "WFOV", "Q~3.9.10", "RAID", "Ancien"); RunTimers()
q = sent("WFOV")
check("question d'une version plus ancienne : réponse avec la nôtre", #q == 1 and q[1][2] == "V~3.10.0" and q[1][3] == "RAID", q[1] and q[1][2])
FireEvent("CHAT_MSG_ADDON", "WFOV", "Q~3.9.10", "RAID", "Autre"); RunTimers()
check("une seule réponse par minute", #sent("WFOV") == 1)
CLOCK = CLOCK + 61; SENT = {}
FireEvent("CHAT_MSG_ADDON", "WFOV", "V~3.10.0", "RAID", "Rapide")
FireEvent("CHAT_MSG_ADDON", "WFOV", "Q~3.9.10", "RAID", "Ancien"); RunTimers()
check("un autre a déjà répondu : on se tait", #sent("WFOV") == 0)
check("toujours rien à l'écran (même version ou plus ancienne)", #notices == 0, notices[1])

-- Versions qui ne comptent pas
FireEvent("CHAT_MSG_ADDON", "WFOV", "V~3.11.0-beta", "RAID", "Testeur")
check("version d'essai : pas annoncée", #notices == 0)
FireEvent("CHAT_MSG_ADDON", "WFOV", "V~9.0.0", "WHISPER", "Inconnu")
check("hors du groupe : ignoré", #notices == 0)
FireEvent("CHAT_MSG_ADDON", "AUTRE", "V~9.0.0", "RAID", "Membre")
check("autre addon : ignoré", #notices == 0)

-- Un membre a plus récent : un mot à l'écran, une seule fois
FireEvent("CHAT_MSG_ADDON", "WFOV", "V~3.11.0", "RAID", "Membre")
check("plus récent dans le raid : un mot à l'écran", #notices == 1 and notices[1]:find("3.11.0", 1, true) ~= nil, notices[1])
FireEvent("CHAT_MSG_ADDON", "WFOV", "V~3.12.0", "RAID", "Membre")
check("dit une seule fois", #notices == 1)
SENT = {}; CLOCK = CLOCK + 120
FireEvent("GROUP_ROSTER_UPDATE"); RunTimers()
check("une fois dit : plus de question", #sent("WFOV") == 0)
-- La question d'un membre peut elle-même porter une version plus récente
ns._VersionReset(); notices = {}
FireEvent("CHAT_MSG_ADDON", "WFOV", "Q~3.10.1", "PARTY", "Membre")
check("question d'une version plus récente : annoncée aussi", #notices == 1 and notices[1]:find("3.10.1", 1, true) ~= nil, notices[1])
-- Valeur « secrète » pendant un boss : ignorée sans erreur
ns._VersionReset(); notices = {}
issecretvalue = function(v) return v == "SECRET" end
FireEvent("CHAT_MSG_ADDON", "WFOV", "SECRET", "RAID", "Membre")
check("message illisible : ignoré", #notices == 0)
issecretvalue = nil
-- La guilde : toujours deux membres
ns.GuildMembers = function() return { a = { ver = "3.11.0" }, b = { ver = "3.11.0" } } end
check("guilde : deux membres suffisent toujours", ns:CheckNewerVersion() == "3.11.0" and #notices == 1)

if fails > 0 then print("LUA ERROR " .. fails .. " échec(s)"); os.exit(1) end
print("VERSION GROUPE OK")
