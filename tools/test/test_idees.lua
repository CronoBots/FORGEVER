-- « Une idée ? » (Idees.lua) : écrire, copier avec la version, rien d'envoyé tout seul ; dans la guilde du créateur, au
-- clic, l'idée part en morceaux et arrive entière ; le brouillon est gardé
dofile("tools/test/wowmock.lua")
local fails = 0
local function check(l, ok, v) print((ok and "OK     " or "ÉCHEC  ") .. l .. ((not ok and v ~= nil) and ("  → " .. tostring(v)) or "")); if not ok then fails = fails + 1 end end
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Test" }
WFO_DB = { optsV = 10, usageMode = "all" }
ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
local out = {}
ns._guildSend = function(k, p) out[#out + 1] = { k, p } end
IsInGuild = function() return true end
local ROSTER = { "Quelqu'un Autre-Royaume" }
GetNumGuildMembers = function() return #ROSTER end
GetGuildRosterInfo = function(i) return ROSTER[i] end

SlashCmdList.WFOPTIMIZER("idee")
local w = ns._IdeaWindow()
check("/wfo idee l'ouvre", w and w._shown)
check("créateur pas dans la guilde : pas de bouton d'envoi", not w.send:IsShown())
ns._IdeaCopy()
check("vide : demandé d'écrire", (w.state._text or ""):find("Écris d'abord", 1, true) ~= nil, w.state._text)
w.idea:SetText("Une carte des pêcheurs"); w.idea._scripts.OnTextChanged(w.idea, true)
check("brouillon gardé", ns.db.ideaDraft == "Une carte des pêcheurs")
ns._IdeaCopy()
local t = w.idea:GetText()
check("texte prêt : idée, version, classe, sans le nom du personnage", t:find("^Une carte des pêcheurs") and t:find("— FORGEVER ", 1, true) and t:find("HUNTER 60", 1, true) and not t:find("Test", 1, true), t)
ns._IdeaCopy()
check("préparé deux fois : la version une seule fois", select(2, w.idea:GetText():gsub("— FORGEVER", "")) == 1)
check("rien n'est envoyé", #out == 0 and not ns:SendIdea("essai"))

ROSTER[2] = "Drakotan Hurlesang"
ns:ShowIdea()
check("créateur dans la guilde : le bouton est là", w.send:IsShown())
local long = ("Idée très détaillée, avec des accents éàü ^ et des signes | ~ gênants. "):rep(12)
w.idea:SetText(long); w.send._scripts.OnClick(w.send)
check("envoyée en morceaux courts", #out >= 3 and #out <= 5, #out)
local ok = true
for _, m in ipairs(out) do ok = ok and m[1] == "X" and #m[2] <= 200 end
check("chaque morceau tient dans un message", ok)
for i = #out, 1, -1 do ns:GuildErrorMessage("Ami-Royaume", out[i][2]) end
local got = ns.db.ideasIn and ns.db.ideasIn[1]
check("reçue entière, même dans le désordre", got and got.who == "Ami-Royaume" and #got.text >= 590 and got.text:find("accents éàü", 1, true) ~= nil and not got.text:find("[|~]"), got and got.text)
for i = 1, #out do ns:GuildErrorMessage("Ami-Royaume", out[i][2]) end
check("reçue deux fois : gardée une fois", #ns.db.ideasIn == 1)
ns:GuildErrorMessage("Ami-Royaume", "I^1^9^2^x"); ns:GuildErrorMessage("Ami-Royaume", "I^")
check("message abîmé : ignoré", #ns.db.ideasIn == 1 and not (ns.db.errReports and next(ns.db.errReports)))
check("lisible", ns.IdeasReceivedText():find("Ami-Royaume", 1, true) ~= nil)
-- Liens de l'addon et du Discord, à copier
for cmd, want in pairs({ discord = "https://discord.gg/K9qnddkSk6", page = "https://www.curseforge.com/wow/addons/forgever" }) do
  SlashCmdList.WFOPTIMIZER(cmd)
  check("/wfo " .. cmd .. " : le lien à copier", WFOExportFrame:IsShown() and WFOExportFrame.eb:GetText() == want, WFOExportFrame.eb:GetText())
  WFOExportFrame:Hide(); ns.ConfortRow("help:" .. cmd).run()
  check("Réglages › Aide : le même", WFOExportFrame:IsShown() and WFOExportFrame.eb:GetText() == want)
end
-- Créateur : liste des addons du jeu (tous les dossiers), infobulle, Aide
local okA = true
for _, m in ipairs({ "FORGEVER", "FORGEVER_JcJ", "FORGEVER_HV", "FORGEVER_Guilde", "FORGEVER_HautsFaits", "FORGEVER_Heritage", "FORGEVER_Quetes", "FORGEVER_Familiers" }) do
  local h = io.open(m .. "/" .. m .. ".toc"); okA = okA and h:read("a"):find("## Author: Drakotan Hurlesang", 1, true) ~= nil; h:close()
end
check("créateur dans la liste des addons", okA)
check("créé par Drakotan Hurlesang", ns.AuthorText() == "Créé par Drakotan Hurlesang" and ns.ConfortRow("help:creator") ~= nil)
ns:ShowHub("home"); RunTimers()
local said, add = "", ns.TrAdd
ns.TrAdd = function(tt, t, ...) said = said .. tostring(t) .. "|"; return add(tt, t, ...) end
local logo = WFOHubFrame.header and WFOHubFrame.header.who
if logo then logo._scripts.OnEnter(logo) end
ns.TrAdd = add
check("au survol du logo", logo and said:find("Créé par Drakotan Hurlesang", 1, true) ~= nil, said)
if fails > 0 then print("LUA ERROR " .. fails) os.exit(1) end
print("IDEES OK")
