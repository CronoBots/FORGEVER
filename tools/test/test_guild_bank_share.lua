-- Banque de guilde partagée : la copie la plus récente vue par un membre est gardée, avec son nom
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
ns = LoadAddon("WowForeverOptimizer")
FireEvent("ADDON_LOADED", "WowForeverOptimizer"); FireEvent("PLAYER_LOGIN"); RunTimers()
local fails = 0
local function check(label, ok) print((ok and "OK     " or "ÉCHEC  ") .. label); if not ok then fails = fails + 1 end end
local now = time()
local b = ns:GBank()
b.contents["Banque de guilde"] = { items = { [2589] = 20 }, money = 100, t = now - 3600 }
ns:OnGuildMessage("WFOG", "1~K~" .. (now - 60) .. "^5000^2589:40,14047:12", "GUILD", "Membre-Hurlesang")
local c = b.contents["Banque de guilde"]
check("copie plus récente d'un membre : gardée avec son nom", c.items[14047] == 12 and c.items[2589] == 40 and c.money == 5000 and c.who == "Membre-Hurlesang")
ns:OnGuildMessage("WFOG", "1~K~" .. (now - 7200) .. "^1^2589:1", "GUILD", "Autre-Hurlesang")
check("copie plus ancienne : ignorée", b.contents["Banque de guilde"].who == "Membre-Hurlesang")
ns:OnGuildMessage("WFOG", "1~K~" .. (now + 99999) .. "^1^2589:1", "GUILD", "Autre-Hurlesang")
ns:OnGuildMessage("WFOG", "1~K~abc^x^zz", "GUILD", "Autre-Hurlesang")
check("date dans le futur ou message malformé : ignorés", b.contents["Banque de guilde"].who == "Membre-Hurlesang")
local sent = {}
local real = ns._guildSend
ns._guildSend = function(k, p) sent[#sent + 1] = k .. "~" .. p end
ns:GuildBankResend()
check("copie reçue d'un autre : pas renvoyée par nous", #sent == 0)
b.contents["Banque de guilde"] = { items = { [2589] = 3 }, money = 7, t = now }
ns:GuildBankResend()
check("notre propre copie récente : renvoyée", #sent == 1 and sent[1]:find("^K~%d+%^7%^2589:3$") ~= nil)
ns._guildSend = real
if fails > 0 then print("LUA ERROR " .. fails .. " échec(s)") end
