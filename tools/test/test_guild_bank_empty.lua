-- Banque de guilde « vide » (0/98 cases) : le contenu connu n'est plus effacé par une lecture de cases vides
--  * messages de contenu du jeu reçus loin du banquier : la banque n'est pas considérée ouverte, rien n'est relu ;
--  * banque ouverte, onglet demandé mais pas encore reçu (cases vides) : dernier contenu gardé ;
--  * réponse du jeu (GUILDBANKBAGSLOTS_CHANGED) : le contenu lu est le bon, même vide ;
--  * case occupée sans lien d'objet : numéro de l'objet lu dans l'infobulle de la case (C_TooltipInfo.GetGuildBankItem).
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
function GetTime() return NOW end
ns = LoadAddon("WowForeverOptimizer")
FireEvent("ADDON_LOADED", "WowForeverOptimizer"); FireEvent("PLAYER_LOGIN"); RunTimers()
local fails = 0
local function check(label, ok) print((ok and "OK     " or "ÉCHEC  ") .. label); if not ok then fails = fails + 1 end end

-- Banque du jeu simulée : cases connues seulement quand SERVED (réponse du serveur reçue)
local SERVED, NOLINK = false, false
local BANK = { [1] = { 12202, 16 }, [2] = { 7910, 2 }, [9] = { 11178, 4 } }
function GetNumGuildBankTabs() return 1 end
function GetGuildBankTabInfo(tab) return "", 134400, true end
function GetCurrentGuildBankTab() return 1 end
function GetGuildBankItemLink(tab, slot)
  local s = SERVED and not NOLINK and BANK[slot]
  return s and ("|cffffffff|Hitem:" .. s[1] .. "::::::::60:::::|h[x]|h|r") or nil
end
function GetGuildBankItemInfo(tab, slot) local s = SERVED and BANK[slot]; if s then return 133000, s[2] end end
function GetGuildBankMoney() return 2040508 end
function GetNumGuildBankTransactions() return 0 end
function GetNumGuildBankMoneyTransactions() return 0 end
local CALLS = {}
function QueryGuildBankTab(tab) CALLS[#CALLS + 1] = "tab" .. tab end
function QueryGuildBankLog(tab) CALLS[#CALLS + 1] = "log" .. tab end
C_TooltipInfo = C_TooltipInfo or {}
C_TooltipInfo.GetGuildBankItem = function(tab, slot) local s = SERVED and BANK[slot]; if s then return { id = s[1] } end end

-- Contenu connu (vu par un membre)
local function setKnown()
  ns:GBank().contents["Banque de guilde"] = { items = { [12202] = 16 }, money = 1, t = time() - 3600, tabs = { "Composants" },
    layout = { { name = "Composants", slots = { [1] = "12202:16" } } } }
end
setKnown()
local function content() return ns:GBank().contents["Banque de guilde"] end

-- 1) Loin du banquier : le jeu envoie des messages de contenu, cases vides
FireEvent("GUILDBANK_UPDATE_TABS"); FireEvent("GUILDBANKBAGSLOTS_CHANGED"); RunTimers()
check("loin du banquier : pas de demande au jeu", #CALLS == 0)
check("loin du banquier : dernier contenu gardé (pas « 0/98 cases »)", content().layout[1].slots[1] == "12202:16" and content().items[12202] == 16)

-- 2) Banquier : banque ouverte, onglet demandé, pas encore de réponse (cases vides)
FireEvent("PLAYER_INTERACTION_MANAGER_FRAME_SHOW", 10); RunTimers()
check("banquier : onglet et journaux demandés", table.concat(CALLS, " ") == "tab1 log1 log9")
check("pas encore de réponse : dernier contenu et nom de l'onglet gardés", content().layout[1].slots[1] == "12202:16"
  and content().layout[1].name == "Composants")
local d = ns.db.gbankDiag
check("diagnostic gardé : banque ouverte, cases lues, événements", d and d.open == true and d.read[1] == "0/0/0" and #d.ev >= 1)

-- 3) Réponse du jeu : les vraies cases
SERVED = true
FireEvent("GUILDBANKBAGSLOTS_CHANGED"); RunTimers()
local c = content()
check("réponse du jeu : 3 cases lues", c.layout[1].slots[1] == "12202:16" and c.layout[1].slots[2] == "7910:2"
  and c.layout[1].slots[9] == "11178:4" and c.items[7910] == 2)
check("diagnostic : 3 cases occupées, 3 liens, 3 objets", ns.db.gbankDiag.read[1] == "3/3/3")

-- 4) Objets sans lien (pas encore chargés par le jeu) : numéro lu dans l'infobulle de la case
NOLINK = true
ns:ReadGuildBankContents()
c = content()
check("sans lien : objets lus par l'infobulle de la case", c.layout[1].slots[2] == "7910:2" and ns.db.gbankDiag.read[1] == "3/0/3")
NOLINK = false

-- 5) Banque vraiment vidée : la réponse du jeu fait foi
BANK = {}
FireEvent("GUILDBANKBAGSLOTS_CHANGED"); RunTimers()
check("banque vidée (réponse du jeu) : vide", next(content().layout[1].slots) == nil)
FireEvent("PLAYER_INTERACTION_MANAGER_FRAME_HIDE", 10); RunTimers()

-- 6) Fenêtre de la banque du jeu affichée sans événement d'ouverture : la banque compte comme ouverte
BANK = { [1] = { 12202, 16 } }
setKnown()
CALLS = {}
GuildBankFrame = MockFrame.new("GuildBankFrame"); GuildBankFrame:Show()
FireEvent("GUILDBANKBAGSLOTS_CHANGED"); RunTimers()
check("fenêtre du jeu affichée : demandes envoyées", CALLS[1] == "tab1")
GuildBankFrame:Hide()

if fails > 0 then print("LUA ERROR " .. fails .. " échec(s)") os.exit(1) else print("BANQUE VIDE OK") end
