-- Banque de guilde : rangement de chaque onglet (case par case) lu, partagé avec la guilde, puis affiché en liste
-- (ordre des cases du jeu) ou en quadrillage (disposition de la fenêtre du jeu : 7 colonnes de 14 cases).
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
function GetTime() return NOW end
ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()

local fails = 0
local function check(label, ok) print((ok and "OK     " or "ÉCHEC  ") .. label); if not ok then fails = fails + 1 end end
-- Messages envoyés sur le canal de la guilde, recollés s'ils sont en plusieurs morceaux
local function sent()
  local out, parts = {}, {}
  for _, m in ipairs(SENT) do
    local kind, body = m[2]:match("^%d+~(%a)~(.*)$")
    if kind == "M" then
      local id, i, n, chunk = body:match("^(%d+)~(%d+)~(%d+)~(.*)$")
      i, n = tonumber(i), tonumber(n)
      parts[id] = parts[id] or {}
      parts[id][i] = chunk
      if i == n then
        local k, b = table.concat(parts[id], "", 1, n):match("^(%a)~(.*)$")
        out[#out + 1] = { k, b }; parts[id] = nil
      end
    elseif kind then out[#out + 1] = { kind, body } end
  end
  return out
end
local function count(list, kind) local n = 0 for _, m in ipairs(list) do if m[1] == kind then n = n + 1 end end return n end
local function from(who, kind, payload) ns:OnGuildMessage("WFOG", "1~" .. kind .. "~" .. payload, "GUILD", who) end

-- Banque du jeu simulée : onglet 1 visible, onglet 2 réservé aux officiers
local BANK = {
  { name = "Tissus", icon = 134400, view = true,
    slots = { [1] = { 2589, 20 }, [2] = { 13444, 5 }, [8] = { 2589, 20 }, [15] = { 14047, 12 }, [98] = { 12345, 1 } } },
  { name = "Officiers", icon = 134401, view = false, slots = { [1] = { 999, 1 } } },
}
function GetNumGuildBankTabs() return #BANK end
function GetGuildBankTabInfo(tab) local t = BANK[tab]; return t.name, t.icon, t.view end
function GetGuildBankItemLink(tab, slot)
  local s = BANK[tab].slots[slot]
  return s and ("|cffffffff|Hitem:" .. s[1] .. "::::::::60:::::|h[x]|h|r") or nil
end
function GetGuildBankItemInfo(tab, slot) local s = BANK[tab].slots[slot]; if s then return 133000, s[2] end end
function GetGuildBankMoney() return 123456 end
local NAMES = { [2589] = { "Étoffe de lin", 1 }, [13444] = { "Potion de mana majeure", 1 }, [14047] = { "Étoffe runique", 1 },
  [12345] = { "Plastron du test", 4 } }
C_Item.GetItemInfo = function(id)
  local n = NAMES[tonumber(id)]
  if n then return n[1], "|cffffffff|Hitem:" .. id .. "::::::::60:::::|h[" .. n[1] .. "]|h|r", n[2] end
end
local CLS = { [13444] = { 0, "Potion" }, [2589] = { 7, "Tissu" }, [14047] = { 7, "Tissu" }, [12345] = { 4, "Plaques" } }
local realInstant = C_Item.GetItemInfoInstant
C_Item.GetItemInfoInstant = function(id) local c = CLS[id]; if c then return id, "Type", c[2], "", "", c[1] end return realInstant(id) end

-- 1) Lecture : chaque case de chaque onglet visible
SENT = {}
ns:ReadGuildBankContents()
local c = ns:GBank().contents["Banque de guilde"]
local L1, L2 = c.layout and c.layout[1], c.layout and c.layout[2]
check("onglet 1 : nom, icône et cases", L1 and L1.name == "Tissus" and L1.icon == 134400 and L1.slots[1] == "2589:20"
  and L1.slots[8] == "2589:20" and L1.slots[15] == "14047:12" and L1.slots[98] == "12345:1" and L1.slots[3] == nil)
check("onglet non visible : marqué, rien lu", L2 and L2.hidden and next(L2.slots) == nil)
check("total par objet inchangé", c.items[2589] == 40 and c.items[999] == nil and c.money == 123456)
check("heure de la copie annoncée dans la demande « Q »", ns:GuildBankKnownTime() == math.floor(c.t))

-- 2) Partage : contenu (« K », lu par les anciennes versions) puis un « G » par onglet
RunTimers()
local out = sent()
local G = {}
for _, m in ipairs(out) do if m[1] == "G" then G[#G + 1] = m[2] end end
check("contenu partagé : 1 « K » et 2 « G »", count(out, "K") == 1 and #G == 2)
local t = math.floor(c.t)
check("onglet 1 encodé case par case", G[1] == "1^2^" .. t .. "^Tissus^134400^1.2589.20,2.13444.5,8.2589.20,15.14047.12,98.12345.1")
check("onglet non visible encodé « x »", G[2] == "2^2^" .. t .. "^Officiers^134401^x")
local tabMsgs = G

-- 3) Arrivée d'un membre : rien renvoyé s'il a déjà cette copie, tout sinon
NOW = NOW + 40; SENT = {}
from("Thrallia-Hurlesang", "Q", "2^" .. t); RunTimers()
out = sent()
check("arrivant qui a déjà la banque : rien renvoyé", count(out, "K") == 0 and count(out, "G") == 0)
NOW = NOW + 40; SENT = {}
from("Thrallia-Hurlesang", "Q", "2^" .. (t - 3600)); RunTimers()
out = sent()
check("arrivant avec une copie plus ancienne : contenu et rangement renvoyés", count(out, "K") == 1 and count(out, "G") == 2)

-- 4) Réception chez un autre membre
local mine = c
ns:GBank().contents["Banque de guilde"] = nil
local t2 = t + 30
from("Garrosh-Hurlesang", "G", "1^2^" .. t2 .. "^Tissus^134400^1.2589.20")
check("rangement sans le contenu de même heure : ignoré", ns:GBank().contents["Banque de guilde"] == nil)
from("Garrosh-Hurlesang", "K", t2 .. "^500^2589:40,14047:12")
from("Garrosh-Hurlesang", "G", "2^2^" .. t2 .. "^Officiers^^x")
local r = ns:GBank().contents["Banque de guilde"]
check("onglet encore absent : vide en attendant, numérotation gardée", r.layout and r.layout[1] and r.layout[1].missing and r.layout[2].hidden)
check("onglet manquant : la copie sera redemandée à la prochaine connexion", ns:GuildBankKnownTime() == 0)
from("Garrosh-Hurlesang", "G", "1^2^" .. t2 .. "^Tissus^134400^1.2589.20,8.2589.20,99.2589.1,15.0.3,15.14047.12")
check("onglet reçu : cases gardées, case 99 et objet 0 refusés", r.layout[1].slots[1] == "2589:20" and r.layout[1].slots[8] == "2589:20"
  and r.layout[1].slots[15] == "14047:12" and r.layout[1].slots[99] == nil and not r.layout[1].missing)
check("rangement complet : heure de la copie annoncée", ns:GuildBankKnownTime() == t2)
from("Garrosh-Hurlesang", "G", "1^2^" .. (t2 - 5) .. "^Autre^1^3.2589.1")
check("rangement d'une autre heure : ignoré", r.layout[1].name == "Tissus" and r.layout[1].slots[3] == nil)
from("Garrosh-Hurlesang", "G", "3^2^" .. t2 .. "^Trop^1^1.2589.1")
from("Garrosh-Hurlesang", "G", "1^9^" .. t2 .. "^Trop^1^1.2589.1")
check("onglet hors limites : ignoré", #r.layout == 2 and r.layout[1].name == "Tissus")
check("copie d'un autre : pas renvoyée par nous", (function() SENT = {}; ns:GuildBankResend(); return #SENT == 0 end)())
ns:GBank().contents["Banque de guilde"] = mine

-- 5) Disposition de la fenêtre du jeu : case → colonne, côté, ligne
local function pos(s) return table.concat({ ns._BankCellPos(s) }, ",") end
check("cases 1 à 7 : colonne 1 à gauche, de haut en bas", pos(1) == "1,0,0" and pos(7) == "1,0,6")
check("cases 8 à 14 : colonne 1 à droite", pos(8) == "1,1,0" and pos(14) == "1,1,6")
check("case 15 : colonne 2 ; case 98 : dernière colonne, en bas à droite", pos(15) == "2,0,0" and pos(98) == "7,1,6")

-- 6) Liste : onglet par onglet, dans l'ordre des cases, un même objet regroupé à sa première case
ns:ShowHub("guild")
local hub = WFOHubFrame
hub.gtab, hub.gbView, hub.query = "bank", "list", nil
local list = ns._GuildTabList("bank")
local ids = {}
for _, d in ipairs(list) do if d.id then ids[#ids + 1] = d.id end end
print("  mise à jour :", list[1].sub)
check("première ligne : la banque (mise à jour : quand et par qui, or)", list[1].title == "Banque de guilde"
  and list[1].sub:find("^Mis à jour le %d%d/%d%d à %d%d:%d%d par ") ~= nil)
ns:ShowHub("guild")
check("sous-titre : toujours la dernière mise à jour et qui", hub.pageSub:GetText():find("Mis à jour le", 1, true) ~= nil
  and hub.pageSub:GetText():find(" par ", 1, true) ~= nil)
check("titre de l'onglet avec son nombre d'objets", list[2].header == "Tissus" and list[2].count == 4)
check("ordre des cases du jeu", table.concat(ids, ",") == "2589,13444,14047,12345")
check("objet en deux piles : total et nombre de piles", list[3].right == "×40" and list[3].sub == "Tissu · 2 piles")
check("onglet non visible : signalé", list[7].header == "Officiers" and list[8].title:find("ne peut pas voir", 1, true) ~= nil)
hub.query = "etoffe"
list = ns._GuildTabList("bank"); ids = {}
for _, d in ipairs(list) do if d.id then ids[#ids + 1] = d.id end end
check("recherche : seulement les objets trouvés, onglet vide masqué", table.concat(ids, ",") == "2589,14047" and list[#list].id == 14047)
hub.query = nil
hub.gbView, ns.db.gbLayout = "content", "list"
check("« Contenu » avec la liste choisie : vue en liste", ns._GuildTabList("bank")[2].header == "Tissus")
ns.db.gbLayout = nil

-- 7) Quadrillage : chaque objet dans sa case, onglets à droite
hub.gbView, hub.gbTab = "grid", 1
ns:ShowHub("guild")
local g = hub.bankGrid
check("quadrillage affiché à la place de la liste", g and g:IsShown() and not hub.scroll:IsShown())
check("objets dans leurs cases", g.cells[1].id == 2589 and g.cells[8].id == 2589 and g.cells[15].id == 14047 and g.cells[98].id == 12345 and rawget(g.cells[3], "id") == nil)
check("quantité affichée sur la case", g.cells[1].count:GetText() == "20" and g.cells[98].count:GetText() == "")
check("un bouton par onglet", g.tabs[1]:IsShown() and g.tabs[2]:IsShown() and not g.tabs[3]:IsShown())
check("nom de l'onglet en titre", g.title:GetText() == "Tissus")
NAMES[2589][2] = 2
ns:RefreshHubItems()
check("objets chargés par le jeu : quadrillage redessiné", g:IsShown() and g.cells[1].id == 2589)
g.tabs[2]:GetScript("OnClick")(g.tabs[2])
check("onglet non visible : message, cases masquées", hub.gbTab == 2 and g.msg:GetText():find("pas visible", 1, true) ~= nil and not g.cells[1]:IsShown())
hub.gbTab = 7
ns:ShowHub("guild")
check("onglet disparu : retour au dernier", hub.gbTab == 2)
local saved = c.layout
c.layout = nil
hub.gbTab = 1
ns:ShowHub("guild")
local fb = ns._GuildTabList("bank")
check("copie sans rangement (ancienne version) : liste à la place du quadrillage, avec une note",
  not g:IsShown() and hub.scroll:IsShown() and fb and fb[1].title == "Quadrillage pas encore disponible")
c.layout = saved
hub.gbView = "log"
ns:ShowHub("guild")
check("autre vue : quadrillage masqué, liste revenue", not g:IsShown() and hub.scroll:IsShown())
hub.gbView = "grid"
ns:ShowHub("settings")
check("autre page : quadrillage masqué", not g:IsShown())

-- 8) Vue par défaut : quadrillage ; choix « Quadrillage » / « Liste » encadré, bien visible, et retenu
local function btn(label)
  for _, l in ipairs({ hub.toolButtons, hub.groupTabs.buttons }) do -- (outils à droite, onglets à gauche)
    for _, b in ipairs(l) do if b:IsShown() and b.text:GetText() == label then return b end end
  end
end
hub.gbView, hub.gbTab, ns.db.gbLayout = "content", 1, nil
ns:ShowHub("guild")
check("par défaut : quadrillage", g:IsShown() and not hub.scroll:IsShown())
local bq, bl, bc = btn("Quadrillage"), btn("Liste"), btn("Contenu")
check("boutons « Quadrillage » et « Liste » encadrés (pas de simples onglets), quadrillage en cours",
  bq and bl and bq.style == "secondary" and bl.style == "secondary" and bq.active and not bl.active)
check("onglet « Contenu » actif, à côté de « Historique » (plus de « Par membre »)", bc and bc.active and btn("Historique") and btn("Par membre") == nil)
check("quadrillage : la mise à jour est dans le sous-titre", hub.pageSub:GetText():find("^Mis à jour le") ~= nil)
bl:GetScript("OnClick")(bl)
check("clic sur « Liste » : liste affichée, choix retenu", not g:IsShown() and hub.scroll:IsShown() and ns.db.gbLayout == "list")
hub.gbView = "content"
ns:ShowHub("guild")
check("réouverture : la liste choisie reste", not g:IsShown() and btn("Liste").active)
btn("Historique"):GetScript("OnClick")(btn("Historique"))
check("historique : pas de choix de disposition", hub.gbView == "log" and btn("Quadrillage") == nil)
btn("Contenu"):GetScript("OnClick")(btn("Contenu"))
check("retour au contenu : dernière disposition (liste)", not g:IsShown() and btn("Liste").active)
btn("Quadrillage"):GetScript("OnClick")(btn("Quadrillage"))
check("clic sur « Quadrillage » : quadrillage, redevenu le choix par défaut", g:IsShown() and ns.db.gbLayout == nil)

if fails > 0 then print("LUA ERROR " .. fails .. " échec(s)") else print("RANGEMENT OK") end
