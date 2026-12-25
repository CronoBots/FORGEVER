-- Rapports d'erreurs : envoyés une fois par version, reçus et gardés sans rien afficher ; actions bloquées des
-- autres addons ignorées, les nôtres signalées
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
local sent = {}
-- (depuis le 25/12/2026, un rapport ne part que si le développeur est dans la guilde)
table.insert(GUILD_ROSTER, { "Drakotan Hurlesang-", "Membre", 3, 60, "", "", "", "", false, 0, "MAGE" })
ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
local fails = 0
local function check(label, ok) print((ok and "OK     " or "ÉCHEC  ") .. label); if not ok then fails = fails + 1 end end
local realSend = ns._guildSend
ns._guildSend = function(k, p) sent[#sent + 1] = k .. "~" .. p end
ns:ReportError("E", "Guide.lua:1: boom", "Guide.lua:1: boom", "FORGEVER/Guide.lua:1")
ns:ReportError("E", "Guide.lua:1: boom", "Guide.lua:1: boom", "")
check("une erreur n'est envoyée qu'une fois", #sent == 1 and sent[1]:find("^X~E%^") ~= nil)
ns.opts.shareErrors = false
ns:ReportError("E", "autre", "autre", "")
check("réglage coupé : rien n'est envoyé", #sent == 1)
ns.opts.shareErrors = true
-- Réception
ns:OnGuildMessage("WFOG", "1~X~E^3.9.1^HubPerso.lua:12: attempt to index nil|cffff0000^WowForeverOptimizer_Perso/HubPerso.lua:12", "GUILD", "Membre-Hurlesang")
ns:OnGuildMessage("WFOG", "1~X~E^3.9.1^HubPerso.lua:12: attempt to index nil|cffff0000^x", "GUILD", "Membre-Hurlesang")
ns:OnGuildMessage("WFOG", "1~X~Z^3.9.1^bidon^x", "GUILD", "Membre-Hurlesang")
local list = ns:GuildErrorReports()
check("rapport reçu, gardé une fois avec son compte, type inconnu refusé", #list == 1 and list[1].n == 2 and not list[1].msg:find("|", 1, true))
-- Actions bloquées
local printed = {}
local origPrint = ns.Notice
ns.Notice = function(m) printed[#printed + 1] = m end
FireEvent("ADDON_ACTION_BLOCKED", "OpenMap", "PerformEmote()")
check("action bloquée d'un autre addon : ni message ni rapport", #printed == 0 and #sent == 1)
FireEvent("ADDON_ACTION_BLOCKED", "FORGEVER", "SetRaidTarget()")
FireEvent("ADDON_ACTION_BLOCKED", "FORGEVER", "SetRaidTarget()")
check("action bloquée de cet addon : un message et un rapport", #printed == 1 and #sent == 2 and sent[2]:find("^X~B%^") ~= nil)
FireEvent("ADDON_ACTION_BLOCKED", "FORGEVER_JcJ", "Essai()")
check("action bloquée d'un module : notée aussi", ns.db.blockedOurs["JcJ · Essai()"] ~= nil)
ns.Notice = origPrint
ns._guildSend = realSend
if fails > 0 then print("LUA ERROR " .. fails .. " échec(s)") end
