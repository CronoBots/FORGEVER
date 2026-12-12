-- Signaler un problème (RapportBug.lua) : les erreurs de FORGEVER à copier, avec la version, le jeu et le personnage
-- en tête, la plus récente d'abord ; le lien du Discord de FORGEVER à copier ; rien n'est envoyé ; aucun lien de dons
dofile("tools/test/wowmock.lua")
local fails = 0
local function check(label, ok, extra) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and extra ~= nil) and (" : " .. tostring(extra)) or "")); if not ok then fails = fails + 1 end end
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
GetBuildInfo = function() return "1.15.8", "65000", "Dec 1 2026", 11508 end
WFO_DB = { usageMode = "all", notesSeen = "3.9.10" }
ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers(); RunTimers()
local sent = #SENT
local chat = 0
SendChatMessage = function() chat = chat + 1 end

ns.db.errLog = {
  ["Guide.lua:12: attempt to index nil"] = { n = 3, t = 1000, v = "3.9.9", stack = "Guide.lua:12: in function <Guide.lua:10>\nHub.lua:40: in function x" },
  ["Hub.lua:99: bad argument"] = { n = 1, t = 2000, v = "3.9.10" },
}
local txt = ns.BugReportText()
check("en-tête : version de l'addon, du jeu, classe, niveau", txt:find("^FORGEVER ") and txt:find("1.15.8", 1, true) and txt:find("65000", 1, true)
  and txt:find("HUNTER", 1, true) and txt:find("60", 1, true), txt:match("^[^\n]*"))
check("deux erreurs notées", txt:find("Erreurs notées : 2", 1, true) ~= nil)
local a, b = txt:find("Hub.lua:99", 1, true), txt:find("Guide.lua:12: attempt", 1, true)
check("la plus récente d'abord, avec son nombre et sa version", a and b and a < b and txt:find("3× Guide.lua:12", 1, true) and txt:find("v3.9.9", 1, true))
check("pile courte sous l'erreur", txt:find("   Hub.lua:40: in function x", 1, true) ~= nil)

ns:ShowBugReport()
local w = ns._BugReportWindow()
check("fenêtre ouverte", w and w._shown)
check("le rapport dans la zone à copier", w.report:GetText() == txt)
check("le lien du Discord à copier", w.discord:GetText() == "https://discord.gg/K9qnddkSk6")
-- Ce qu'on tape dans les zones est annulé : le texte à copier reste le bon
w.discord:SetText("autre chose"); w.discord._scripts.OnTextChanged(w.discord, true)
check("lien : ce qu'on tape est annulé", w.discord:GetText() == "https://discord.gg/K9qnddkSk6")
w.report:SetText(""); w.report._scripts.OnTextChanged(w.report, true)
check("rapport : ce qu'on tape est annulé", w.report:GetText() == txt)
check("rien n'est envoyé", #SENT == sent and chat == 0)
-- Aucun lien de dons, nulle part dans le fichier
local src = io.open("FORGEVER/RapportBug.lua"):read("a"):lower()
local bad
for _, w in ipairs({ "paypal", "patreon", "ko%-fi", "buymeacoffee", "tipeee", "donat", "%f[%a]dons?%f[%A]", "%f[%a]tip%f[%A]" }) do if src:find(w) then bad = w end end
check("aucun lien de dons", bad == nil, bad)
w:Hide()

-- Sans erreur
ns.db.errLog = {}
check("sans erreur : une phrase claire", ns.BugReportText():find("Aucune erreur de FORGEVER notée", 1, true) ~= nil)

-- Les chemins pour l'ouvrir
SlashCmdList.WFOPTIMIZER("bug"); check("/wfo bug l'ouvre", w._shown)
w:Hide()
local row = ns.ConfortRow("help:bug")
check("Réglages › Aide : « Signaler un problème »", row and row.kind == "action")
row.run(); check("le bouton l'ouvre", w._shown)

-- En anglais (interface choisie en anglais : nouveau chargement)
EVENT_FRAMES, TIMERS = {}, {}
WFO_DB = { usageMode = "all", notesSeen = "3.9.10", lang = "en", langV2 = true }
ns = LoadAddon("FORGEVER"); FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
check("en anglais : « game », « No FORGEVER error »", ns.BugReportText():find("game", 1, true) and ns.BugReportText():find("No FORGEVER error", 1, true) ~= nil, ns.BugReportText())

if fails > 0 then print("LUA ERROR " .. fails .. " échec(s)"); os.exit(1) end
print("RAPPORT DE BUG OK")
