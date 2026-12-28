-- Chat de guilde sur l'accueil de la guilde (demande du 11/12/2026) : l'historique du jeu et ce qui a été entendu ici
-- réunis sans doublon, un message ne part que si tu le valides, les officiers ont leur canal.
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
local fails = 0
local function check(label, ok) print((ok and "OK     " or "ÉCHEC  ") .. label); if not ok then fails = fails + 1 end end
local SAID = {}
C_ChatInfo = C_ChatInfo or {}
C_ChatInfo.SendChatMessage = function(m, c) SAID[#SAID + 1] = { m, c } end
C_ChatInfo.InChatMessagingLockdown = function() return LOCKED or false end
C_GuildInfo = C_GuildInfo or {}
C_GuildInfo.CanSpeakInGuildChat = function() return MUTE ~= true end
C_GuildInfo.IsGuildOfficer = function() return OFFICER or false end
IsGuildLeader = function() return false end
ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN")
for _ = 1, 30 do if #TIMERS == 0 then break end RunTimers() end

local function hear(event, text, who) FireEvent(event, text, who, "", "", "", "", 0, 0, "", 0, 1, "Player-1-1"); RunTimers() end
hear("CHAT_MSG_GUILD", "Bonsoir tout le monde", "Thrallia-Hurlesang")
hear("CHAT_MSG_GUILD", "Drakotan, tu viens à MC ?", "Thrallia-Hurlesang")
local l = ns:GuildChatLines("g")
check("messages entendus : gardés dans l'ordre, avec leur auteur", #l == 2 and l[1].text == "Bonsoir tout le monde" and l[2].who:find("Thrallia", 1, true))
check("non lus comptés", ns:GuildChatUnread("g") == 2 and ns:GuildChatUnread("o") == 0)
-- Valeur masquée par le jeu (combat de boss) : ignorée, sans erreur
hear("CHAT_MSG_GUILD", nil, "Thrallia-Hurlesang")
check("message masqué par le jeu : ignoré", #ns:GuildChatLines("g") == 2)

-- L'historique du jeu s'y ajoute : un message déjà entendu n'apparaît qu'une fois
local now = l[2].t
local function msg(t, who, text, gone) return { messageId = { epoch = t * 1e6, position = 1 }, author = { name = who }, content = text, destroyed = gone or false } end
local HIST = { msg(now - 7200, "Bob-Hurlesang", "Qui a une pierre de foyer ?"), msg(now - 3600, "Bob-Hurlesang", "effacé", true), msg(now, "Thrallia-Hurlesang", "Drakotan, tu viens à MC ?") }
local asked = 0
C_Club = {
  GetGuildClubId = function() return 42 end,
  GetStreams = function() return { { streamId = 1, streamType = 1 }, { streamId = 2, streamType = 2 } } end,
  GetMessageRanges = function(_, s) return s == 1 and { { oldestMessageId = HIST[1].messageId, newestMessageId = HIST[#HIST].messageId } } or {} end,
  GetMessagesBefore = function() return HIST end,
  RequestMoreMessagesBefore = function() asked = asked + 1 return false end,
}
l = ns:GuildChatLines("g")
local n = 0
for _, m in ipairs(l) do if m.text:find("tu viens à MC", 1, true) then n = n + 1 end end
check("deux messages de la même personne à la suite : les deux restent, dans l'ordre", #l == 3 and l[2].text ~= l[3].text)
check("historique du jeu joint, sans doublon ni message effacé", n == 1 and l[1].text == "Qui a une pierre de foyer ?" and not (function() for _, m in ipairs(l) do if m.text == "effacé" then return true end end end)())

-- Accueil de la guilde : le chat est affiché, écrire et envoyer
ns:ShowHub("guild"); WFOHubFrame.gtab = "overview"; ns:ShowHub("guild"); RunTimers()
local P = WFOHubFrame.craftViews and WFOHubFrame.craftViews.gchat
-- (27/12/2026 : replié au départ, en bas de la page ; la bande montre le dernier message et compte les non lus)
check("replié au départ : le dernier message sur la bande, rien de marqué lu", type(P) == "table" and P:IsShown() and not P.scroll:IsShown()
  and tostring(P.peek._text):find("Thrallia", 1, true) ~= nil and tostring(P.peek._text):find(ns:GuildChatLines("g")[3].text, 1, true) ~= nil and ns:GuildChatUnread("g") > 0)
ns._GuildChatToggle(); RunTimers()
check("accueil de la guilde : le chat y est", type(P) == "table" and P:IsShown() and not P.empty:IsShown())
check("affiché : plus rien de non lu", ns:GuildChatUnread("g") == 0)
check("historique demandé au jeu une seule fois", asked == 1)
P.edit:SetText("J'arrive !"); P.edit._scripts.OnEnterPressed(P.edit)
check("Entrée : le message part à la guilde, la ligne se vide", #SAID == 1 and SAID[1][1] == "J'arrive !" and SAID[1][2] == "GUILD" and P.edit:GetText() == "")
P.edit:SetText("   "); P.edit._scripts.OnEnterPressed(P.edit)
check("ligne vide : rien ne part", #SAID == 1)
SCREEN = {}
P.edit:SetText("/danse"); P.edit._scripts.OnEnterPressed(P.edit)
check("commande : refusée, expliquée, texte gardé", #SAID == 1 and SCREEN[1] and SCREEN[1]:find("commandes", 1, true) and P.edit:GetText() == "/danse")
MUTE = true; P.edit:SetText("Coucou"); P.edit._scripts.OnEnterPressed(P.edit); MUTE = false
check("rang sans droit d'écrire : dit", #SAID == 1 and SCREEN[2] and SCREEN[2]:find("rang", 1, true) ~= nil)
LOCKED = true; P.edit._scripts.OnEnterPressed(P.edit)
check("messages bloqués par le jeu : rien n'est tenté", #SAID == 1 and SCREEN[3] and SCREEN[3]:find("combat", 1, true) ~= nil)
check("messages bloqués : l'historique du jeu n'est pas lu", #ns:GuildChatLines("g") == 2)
LOCKED = false
P.edit:SetText("")

-- Officiers
check("pas officier : un seul canal, pas de boutons", not P.tabs[1]:IsShown())
OFFICER = true
hear("CHAT_MSG_OFFICER", "On recrute ?", "Bob-Hurlesang"); RunTimers()
check("officier : les deux canaux, avec ses messages non lus", P.tabs[1]:IsShown() and P.tabs[1].text._text == "Officiers (1)")
P.tabs[1]._scripts.OnClick(P.tabs[1]); RunTimers()
P.edit:SetText("Oui"); P.edit._scripts.OnEnterPressed(P.edit)
check("le message part aux officiers, pas à la guilde", #SAID == 2 and SAID[2][2] == "OFFICER" and ns:GuildChatUnread("o") == 0)
OFFICER = false
hear("CHAT_MSG_GUILD", "encore là ?", "Thrallia-Hurlesang"); RunTimers()
check("plus officier : retour au chat de guilde", not P.tabs[1]:IsShown() and P.head ~= nil)
-- Relire d'anciens messages : celui du haut ne bouge pas quand un nouveau pousse le plus vieux dehors
do
  for i = 1, 140 do HIST[i] = msg(now + i * 400, "Bob-Hurlesang", "vieux " .. i) end
  ns:GuildDB().chat.g = {}
  C_Club.GetMessagesBefore = function() local out = {} for i = math.max(1, #HIST - 119), #HIST do out[#out + 1] = HIST[i] end return out end
  P.scroll.GetHeight = function() return 300 end
  local tall = 10
  P.child.SetHeight = function(_, h) tall = h end
  P.child.GetHeight = function() return tall end
  ns._GuildChatNew("g"); RunTimers()
  P.scroll._scripts.OnMouseWheel(P.scroll, 20); RunTimers()
  local function top()
    local off = P.off
    for _, r in ipairs(ns._GuildChatRows()) do if r._shown ~= false and r.m and r.y + r.h > off then return r.m.text, off - r.y end end
  end
  local t1, g1 = top()
  for i = 141, 145 do HIST[i] = msg(now + i * 400, "Bob-Hurlesang", "vieux " .. i) end
  ns._GuildChatNew("g"); RunTimers()
  local t2, g2 = top()
  check("relecture : le message du haut reste à sa place (" .. tostring(t1) .. " / " .. tostring(t2) .. ")", t1 ~= nil and t1 == t2 and math.abs(g1 - g2) < 0.01)
  check("relecture : « Nouveaux messages » le signale", P.more:IsShown())
end
-- Pas plus de 80 messages gardés
for i = 1, 100 do hear("CHAT_MSG_GUILD", "m" .. i, "Thrallia-Hurlesang") end
check("80 messages gardés au plus", #ns:GuildDB().chat.g == 80)
print(fails == 0 and "=== CHAT DE GUILDE OK ===" or ("=== " .. fails .. " ÉCHECS ==="))
if fails > 0 then os.exit(1) end
