-- Corrections de l'audit du 8 décembre 2026 : ouverture des raids à heure précise, alertes de rares reçues de la
-- guilde, classements après un changement de poids, réputation selon le camp, heures « am/pm », ns:Print en méthode.
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
function GetTime() return NOW end
ns = LoadAddon("WowForeverOptimizer")
FireEvent("ADDON_LOADED", "WowForeverOptimizer"); FireEvent("PLAYER_LOGIN"); RunTimers()

local fails = 0
local function check(label, ok) print((ok and "OK     " or "ÉCHEC  ") .. label); if not ok then fails = fails + 1 end end

-- 1) Raids : 10 décembre 2026 à 0 h 01 heure de Paris = 9 décembre 23 h 01 UTC (news.blizzard.com/fr-fr/article/24320506)
local AT = ns.OPEN_AT["2026-12-09"].at
check("heure d'ouverture : 9 décembre 23 h 01 UTC", os.date("!%Y-%m-%d %H:%M", AT) == "2026-12-09 23:01")
check("à Paris : 10 décembre 0 h 01", os.date("!%Y-%m-%d %H:%M", AT + 3600) == "2026-12-10 00:01")
local realTime, realDate = time, date
local function at(t)
  time = function(x) if x then return realTime(x) end return t end
  date = function(f, x) return realDate(f, x or t) end
end
local raid = { date = "2026-12-09" }
at(AT - 20 * 3600); check("9 décembre au matin : pas encore ouvert", not ns:IsOpen(raid))
at(AT - 60); check("une minute avant : pas encore ouvert", not ns:IsOpen(raid) and ns.ContentToday() < "2026-12-09")
at(AT + 60); check("une minute après : ouvert, quel que soit le fuseau", ns:IsOpen(raid) and ns.ContentToday() >= "2026-12-09")
at(AT + 3 * 86400); check("trois jours après : ouvert", ns:IsOpen(raid))
time, date = realTime, realDate
check("date affichée : jour de l'ouverture dans le fuseau du joueur", ns.OpenDateText(raid) == "dès le " .. os.date("%d/%m/%Y", AT))
check("autre date : inchangée", ns.OpenDateText({ date = "2027-01-15" }) == "dès le 15/01/2027")
check("nom officiel : Profondeurs des Saisons", ns.ANNOUNCED_RAIDS[1].name == "Profondeurs des Saisons")

-- 2) Alertes de rares reçues : texte nettoyé, classe connue, position bornée, 3 alertes par membre au plus
ns:OnRareMessage("WFOR", "1^900001^|cffff0000Faux|r nom^bizarre^0^50^150", "GUILD", "Autre-Hurlesang")
local r = ns:RareLog()[900001]
check("alerte reçue enregistrée", r ~= nil)
check("nom sans codes d'affichage", r and not r.name:find("|", 1, true))
check("classe inconnue → rare", r and r.cls == "rare")
check("position hors carte ignorée", r and r.x == 50 and r.y == nil)
for i = 2, 6 do ns:OnRareMessage("WFOR", "1^90000" .. i .. "^Rare " .. i .. "^rareelite^0^10^10", "GUILD", "Autre-Hurlesang") end
local n = 0
for i = 1, 6 do if ns:RareLog()[900000 + i] then n = n + 1 end end
check("3 alertes au plus par membre en peu de temps (" .. n .. ")", n == 3)
ns:OnRareMessage("WFOR", "1^900007^Rare 7^rare^0^10^10", "GUILD", "Encore-Hurlesang")
check("un autre membre peut encore alerter", ns:RareLog()[900007] ~= nil)

-- 3) Classements par emplacement : oubliés quand les poids, le profil ou le niveau changent
for _, what in ipairs({ "poids", "profil", "level" }) do
  ns._slotRanks = { wv = "x" }
  ns:InvalidateCaches(what)
  check("classements recalculés après « " .. what .. " »", ns._slotRanks == nil)
end

-- 4) Réputation exigée : faction du camp du joueur (Loup-de-givre / Chanteguerres pour la Horde)
local rq = ns:RepRequirement(17348)
check("Horde : faction de la Horde (" .. tostring(rq and rq.id) .. ")", rq and (rq.id == 729 or rq.id == 889))
PLAYER.faction = "Alliance"
rq = ns:RepRequirement(17348)
check("Alliance : faction de l'Alliance (" .. tostring(rq and rq.id) .. ")", rq and (rq.id == 730 or rq.id == 890))
PLAYER.faction = "Horde"

-- 5) Heures « am/pm » : seulement en fin de mot
local _, t1, note1 = ns:ParseEventText("MC samedi 21h avec 10 amis")
check("« 10 amis » n'est pas une heure", os.date("*t", t1).hour == 21 and note1 == "avec 10 amis")
local _, t2, note2 = ns:ParseEventText("Ony 9pm")
check("9pm → 21 h", os.date("*t", t2).hour == 21 and note2 == "")
local _, t3 = ns:ParseEventText("BWL 10:30 am")
check("10:30 am → 10 h 30", os.date("*t", t3).hour == 10 and os.date("*t", t3).min == 30)

-- 6) ns:Print appelé en méthode : le texte, pas « table: … »
CHAT = {}
ns:Print("Bonjour")
check("ns:Print(texte) affiche le texte", CHAT[1] and CHAT[1]:find("Bonjour", 1, true) and not CHAT[1]:find("table:", 1, true))

if fails > 0 then print("LUA ERROR " .. fails .. " échec(s)") else print("AUDIT OK") end
