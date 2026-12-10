-- Banque de guilde : journal lu à l'ouverture (une demande à la fois, une fois la liste des onglets connue),
-- onglets pas encore reçus gardés, historique jour par jour, bilan par membre cliquable, derniers mouvements sous
-- le quadrillage, infobulle des lignes près du pointeur
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
function GetTime() return NOW end
ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
local fails = 0
local function check(label, ok) print((ok and "OK     " or "ÉCHEC  ") .. label); if not ok then fails = fails + 1 end end

-- Banque du jeu simulée : la liste des onglets n'arrive qu'un instant après l'ouverture ; le contenu d'un onglet
-- et son journal ne sont connus qu'après leur demande
local BANK = {
  { name = "Consommables", icon = 134400, slots = { [1] = { 13446, 5 }, [2] = { 13446, 5 } } },
  { name = "Composants", icon = 134401, slots = { [1] = { 12202, 20 } } },
}
local TABS_KNOWN, ASKED, ASKED_AT, LOGS_ASKED = false, {}, {}, {}
function GetNumGuildBankTabs() return TABS_KNOWN and #BANK or 0 end
function GetGuildBankTabInfo(tab) local t = BANK[tab]; return t.name, t.icon, true end
function GetCurrentGuildBankTab() return 1 end
function GetGuildBankItemLink(tab, slot)
  if not (ASKED[tab] or tab == 1) then return nil end
  local s = BANK[tab].slots[slot]
  return s and ("|cffffffff|Hitem:" .. s[1] .. "::::::::60:::::|h[x]|h|r") or nil
end
function GetGuildBankItemInfo(tab, slot) local s = BANK[tab].slots[slot]; if s then return 133000, s[2] end end
function GetGuildBankMoney() return 2010508 end
local CALLS = {}
function QueryGuildBankTab(tab) ASKED[tab] = true; CALLS[#CALLS + 1] = "tab" .. tab; ASKED_AT[#CALLS] = NOW end
function QueryGuildBankLog(tab) LOGS_ASKED[tab] = true; CALLS[#CALLS + 1] = "log" .. tab; ASKED_AT[#CALLS] = NOW end
-- Journal du jeu : onglet 1 (2 opérations), onglet 2 (1), or (2)
local LOG = {
  [1] = { { "deposit", "Drakotan", 13446, 5, nil, nil, 0, 0, 0, 2 }, { "withdraw", "Thrallia", 13446, 2, nil, nil, 0, 0, 0, 1 } },
  [2] = { { "deposit", "Thrallia", 12202, 20, nil, nil, 0, 0, 1, 0 } },
}
local MONEY = { { "deposit", "Drakotan", 50000, 0, 0, 0, 3 }, { "repair", "Thrallia", 12000, 0, 0, 0, 1 } }
function GetNumGuildBankTransactions(tab) return LOGS_ASKED[tab] and #(LOG[tab] or {}) or 0 end
function GetGuildBankTransaction(tab, i)
  local e = LOG[tab][i]
  return e[1], e[2], "|cffffffff|Hitem:" .. e[3] .. "::::::::60:::::|h[x]|h|r", e[4], e[5], e[6], e[7], e[8], e[9], e[10]
end
function GetNumGuildBankMoneyTransactions() return LOGS_ASKED[9] and #MONEY or 0 end
function GetGuildBankMoneyTransaction(i) return unpack(MONEY[i]) end
local NAMES = { [13446] = "Potion de soins majeure", [12202] = "Viande de tigre" }
C_Item.GetItemInfo = function(id)
  local n = NAMES[tonumber(id)]
  if n then return n, "|cffffffff|Hitem:" .. id .. "::::::::60:::::|h[" .. n .. "]|h|r", 1 end
end

-- Contenu déjà connu de l'onglet 2 (ouverture précédente)
ns:GBank().contents["Banque de guilde"] = { items = { [12202] = 20 }, money = 1, t = time() - 3600,
  layout = { { name = "Consommables", slots = {} }, { name = "Composants", slots = { [1] = "12202:20" } } } }

-- 1) Ouverture (ancien événement) : rien tant que la liste des onglets n'est pas arrivée, puis une demande à la fois
FireEvent("GUILDBANKFRAME_OPENED")
local t0 = NOW
NOW = NOW + 1.2; TABS_KNOWN = true
RunTimers()
print("  demandes :", table.concat(CALLS, " "))
check("contenu des onglets, journaux des onglets, puis journal de l'or", table.concat(CALLS, " ") == "tab1 tab2 log1 log2 log9")
local spaced = true
for i = 2, #CALLS do if ASKED_AT[i] - ASKED_AT[i - 1] < 0.5 then spaced = false end end
check("une demande à la fois (espacées)", spaced)
local b = ns:GBank()
check("journal lu : 3 opérations d'objets et 2 d'or", #b.log == 5 and b.logT ~= nil)
local c = b.contents["Banque de guilde"]
check("onglet 2 relu après sa demande", c.layout[2].slots[1] == "12202:20" and c.items[13446] == 10)

-- 2) Onglet pas encore reçu pendant une lecture : son dernier contenu est gardé
FireEvent("GUILDBANKFRAME_CLOSED")
ASKED = {}
ns:ReadGuildBankContents()
c = b.contents["Banque de guilde"]
check("onglet pas encore reçu : dernier contenu gardé", c.layout[2].slots[1] == "12202:20" and c.items[12202] == 20)

-- 3) Ouverture par le gestionnaire d'interactions (banquier de guilde = 10) ; relecture sans doublon
CALLS = {}
FireEvent("PLAYER_INTERACTION_MANAGER_FRAME_SHOW", 8)
RunTimers()
check("autre interaction (banquier) : rien demandé", #CALLS == 0)
FireEvent("PLAYER_INTERACTION_MANAGER_FRAME_SHOW", 10)
RunTimers()
check("banquier de guilde : demandes envoyées", table.concat(CALLS, " ") == "tab1 tab2 log1 log2 log9")
check("journal relu : pas de doublon", #b.log == 5)
FireEvent("PLAYER_INTERACTION_MANAGER_FRAME_HIDE", 10)
CALLS = {}
RunTimers()
check("banque fermée : plus aucune demande", #CALLS == 0)

-- 4) Historique : ligne d'info, jour par jour, opérations colorées
ns:ShowHub("guild")
local hub = WFOHubFrame
hub.gtab, hub.gbView, hub.gbPart, hub.query = "bank", "log", "dep", nil
local list = ns._GuildTabList("bank")
check("en tête : le journal (lu le…, nombre de dépôts)", list[1].title == "Journal de la banque" and list[1].sub:find("3 dépôts", 1, true) ~= nil)
local heads = {}
for _, d in ipairs(list) do if d.header then heads[#heads + 1] = d.header end end
print("  jours :", table.concat(heads, " | "))
check("regroupé par jour, le plus récent d'abord", heads[1] == "Aujourd'hui" or heads[1] == "Hier")
local function signs(l)
  local s = {}
  for _, d in ipairs(l) do if d.right and d.title ~= "Journal de la banque" then s[d.right:sub(1, 1)] = true end end
  return s
end
local dep, wd, repair
for _, d in ipairs(list) do if d.id == 13446 and d.right == "+×5" then dep = d end end
check("dépôts : que des dépôts (signe +)", signs(list)["+"] and not signs(list)["-"])
hub.gbPart = "wd"
local wdList = ns._GuildTabList("bank")
for _, d in ipairs(wdList) do
  if d.id == 13446 and d.right == "-×2" then wd = d end
  if d.sub and d.sub:find("Réparation", 1, true) then repair = d end
end
check("retraits : que des retraits (signe -), réparation comprise", signs(wdList)["-"] and not signs(wdList)["+"] and repair ~= nil
  and wdList[1].sub:find("2 retraits", 1, true) ~= nil)
check("dépôt et retrait : signe, couleur et heure approchée", dep and wd and dep.rightColor[2] > 0.9 and wd.rightColor[1] > 0.9
  and dep.right2:find("^vers %d+ h$") ~= nil)
check("un seul onglet nommé ou plusieurs : l'onglet est indiqué", dep.sub:find("Consommables", 1, true) ~= nil)
check("pas de « Dépôt » / « Retrait » répété sur chaque ligne", not dep.sub:find("Dépôt", 1, true) and not wd.sub:find("Retrait", 1, true))

-- 5) Deux onglets seulement (« Contenu », « Historique ») ; l'historique en deux parties : dépôts et retraits
hub.gbPart = "dep"
ns:ShowHub("guild")
local function tb(label)
  for _, bt in ipairs(hub.toolButtons) do if bt:IsShown() and bt.text:GetText() == label then return bt end end
end
local function tab(label)
  for _, bt in ipairs(hub.groupTabs.buttons) do if bt:IsShown() and bt.text:GetText() == label then return bt end end
end
check("onglets « Contenu » et « Historique », plus de « Par membre »", tab("Contenu") and tab("Historique") and tab("Historique").active
  and tab("Par membre") == nil and tb("Par membre") == nil)
check("parties « Dépôts (3) » et « Retraits (2) », dépôts en cours", tb("Dépôts (3)") and tb("Retraits (2)") and tb("Dépôts (3)").active
  and tb("Dépôts (3)").style == "secondary")
tb("Retraits (2)"):GetScript("OnClick")(tb("Retraits (2)"))
check("clic sur « Retraits » : retraits affichés", hub.gbPart == "wd" and hub.pageSub:GetText():find("^Retraits") ~= nil)
hub.gbView = "members"
check("ancienne vue « Par membre » : historique", ns._BankView() == "log")

-- 6) Quadrillage : un seul onglet → pas de bouton d'onglet ; cases occupées ; derniers mouvements
c = b.contents["Banque de guilde"]
c.layout[2] = nil
hub.gbView, hub.gbTab = "grid", 1
ns:ShowHub("guild")
local g = hub.bankGrid
check("un seul onglet : pas de bouton d'onglet (il ressemblait à un objet)", not g.tabs[1]:IsShown())
check("cases occupées dans l'en-tête", g.info:GetText():find("^2/98 cases") ~= nil)
print("  dernier mouvement :", g.recent[1]:GetText(), "/", g.recent[1].sub:GetText())
-- (mouvement d'il y a une heure : « Hier » quand le test tourne juste après minuit)
local sub = g.recent[1].sub:GetText()
local recentDay = (sub:find("Aujourd'hui vers", 1, true) or sub:find("Hier vers", 1, true)) ~= nil
check("derniers mouvements sur la colonne foncée de la page", hub.decor.wellOn == true)
check("derniers mouvements à droite du quadrillage : quoi, puis qui et quand", recentDay and g.side ~= nil and g.more == false
  and sub:find("Thrallia", 1, true) ~= nil and sub:find("Réparation", 1, true) ~= nil)
tab("Historique"):GetScript("OnClick")(tab("Historique"))
check("onglet « Historique » : l'historique", hub.gbView == "log" and not g:IsShown())

-- 7) Infobulle d'une ligne : posée près du pointeur, pas au bout de la ligne
local anchor
GameTooltip.SetOwner = function(_, _, a) anchor = a end
hub.gbView = "log"
ns:ShowHub("guild")
local row
for _, r in ipairs(hub.rows) do if r:IsShown() and r.data and r.data.id then row = r break end end
row.iconHit:GetScript("OnEnter")(row.iconHit)
-- (« ANCHOR_PRESERVE » : position choisie par l'addon, que le jeu ne déplace pas pour ses comparaisons)
check("infobulle des lignes : placée près du pointeur", anchor == "ANCHOR_PRESERVE")

-- 8) Menu de la guilde : « Banque », et « Cooldown » parmi les onglets de « Métiers » ; pas de boutons sur l'accueil
check("menu : « Banque »", hub.navButtons["g:bank"].label:GetText() == "Banque" and hub.navButtons["g:cds"] == nil)
hub.gtab = "overview"
ns:ShowHub("guild")
local shown = 0
for _, bt in ipairs(hub.toolButtons) do if bt:IsShown() then shown = shown + 1 end end
check("vue d'ensemble : ni « Niveau 60 seulement » ni « Exporter »", shown == 0)
ns:ShowHub("g:cds")
check("« Cooldown » : un onglet de « Métiers »", tab("Cooldown") ~= nil and tab("Cooldown").active)
shown = 0
for _, bt in ipairs(hub.toolButtons) do if bt:IsShown() then shown = shown + 1 end end
check("cooldowns : pas de boutons déplier / replier", shown == 0)

if fails > 0 then print("LUA ERROR " .. fails .. " échec(s)") os.exit(1) else print("JOURNAL BANQUE OK") end
