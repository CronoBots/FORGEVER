-- Sacs et banque : plus de tri ; ta banque lue onglet par onglet comme sur Forever (sacs 6 à 14, pas le trousseau
-- de clés -1), gardée case par case, montrée comme la banque de guilde (quadrillage, liste, historique des dépôts et
-- retraits notés par l'addon), pour chacun de tes personnages ; jamais envoyée aux autres joueurs
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
local fails = 0
local function check(label, ok) print((ok and "OK     " or "ÉCHEC  ") .. label); if not ok then fails = fails + 1 end end

-- Banque de Forever : onglet 1 (sac 6, 28 cases) et un sac de banque (sac 7, 16 cases) ; trousseau (-1) avec une clé
Enum.BagIndex = { Keyring = -1, Backpack = 0, ReagentBag = 5, CharacterBankTab_1 = 6 }
Enum.BankType = { Character = 0, Account = 2 }
local OPEN = false
local SIZES = { [-1] = 4, [6] = 28, [7] = 16 }
local BANKC = {
  [6] = { [1] = { 13446, 5 }, [2] = { 13446, 5 }, [9] = { 12202, 20 } },
  [7] = { [3] = { 2589, 12 } },
  [-1] = { [1] = { 7146, 1 } },
}
C_Bank = { FetchPurchasedBankTabData = function(bt)
  if not OPEN or bt ~= 0 then return {} end
  return { { ID = 6, name = "", icon = 0, bankType = bt }, { ID = 7, name = "", icon = 133633, bankType = bt } }
end }
local numSlots, slotInfo = C_Container.GetContainerNumSlots, C_Container.GetContainerItemInfo
C_Container.GetContainerNumSlots = function(b)
  if SIZES[b] then return (b == -1 or OPEN) and SIZES[b] or 0 end
  return numSlots(b)
end
C_Container.GetContainerItemInfo = function(b, s)
  if BANKC[b] then local x = BANKC[b][s]; return x and { itemID = x[1], stackCount = x[2] } or nil end
  return slotInfo(b, s)
end

-- 1) Plus de tri des sacs ni de la banque
check("plus de fonction de tri des sacs ni de la banque", ns.SortBags == nil and ns.SortBank == nil)
ns:ShowHub("bags")
local hub = WFOHubFrame
local function labels()
  local t = {}
  for i = 1, 8 do local b = hub.toolButtons[i]; if b and b:IsShown() then t[#t + 1] = b.text:GetText() end end
  return table.concat(t, "|")
end
print("  barre :", labels())
check("barre : Personnages, Banque, Historique ; plus de « Trier »", labels() == "Personnages|Banque|Historique")

-- 2) Ouverture de la banque : onglets lus, case par case ; trousseau pas compté
OPEN = true
FireEvent("BANKFRAME_OPENED"); RunTimers()
local r = ns:MyInventory()
local L = r.bankLayout
check("onglets de la banque lus (28 et 16 cases)", L and #L == 2 and L[1].size == 28 and L[2].size == 16)
check("cases gardées (« id:quantité »)", L and L[1].slots[1] == "13446:5" and L[1].slots[9] == "12202:20" and L[2].slots[3] == "2589:12")
check("noms des onglets sans nom du jeu : « Banque », « Sac de banque 1 » ; icône du jeu gardée",
  L and L[1].name == "Banque" and L[2].name == "Sac de banque 1" and L[2].icon == 133633 and L[1].icon == nil)
check("quantités : 10 potions, 12 tissus ; la clé du trousseau n'est pas dans la banque",
  r.bank[13446] == 10 and r.bank[2589] == 12 and r.bank[7146] == nil)
check("place : 4 cases prises sur 44", r.bankSize == 44 and r.bankFree == 40)
check("première lecture : rien de noté dans l'historique", #(r.bankLog or {}) == 0)

-- 3) Dépôt de 3 potions, retrait des 12 tissus : notés
BANKC[6][4] = { 13446, 3 }
BANKC[7][3] = nil
FireEvent("BAG_UPDATE_DELAYED"); RunTimers()
local log = r.bankLog or {}
local dep, wd
for _, e in ipairs(log) do
  if e.kind == "deposit" and e.item == 13446 then dep = e.qty end
  if e.kind == "withdraw" and e.item == 2589 then wd = e.qty end
end
check("dépôt noté (potion ×3)", dep == 3)
check("retrait noté (tissu ×12)", wd == 12)
check("rien d'autre de noté (déplacements et objets restés : rien)", #log == 2)

-- 4) Banque fermée : la copie gardée ne bouge plus (elle paraîtrait vide)
OPEN = false
FireEvent("BANKFRAME_CLOSED"); FireEvent("BAG_UPDATE_DELAYED"); RunTimers()
check("banque fermée : copie gardée", r.bankSize == 44 and r.bank[13446] == 13 and #r.bankLog == 2)

-- 5) Quadrillage, comme la banque de guilde
ns:ShowHub("bags")
hub.toolButtons[2]:GetScript("OnClick")(hub.toolButtons[2])
-- (depuis le 09/12/2026 : rangée par type par défaut ; « Comme en jeu » garde le quadrillage)
check("« Banque » : par type par défaut", hub.bagView == "type" and hub.typeGrid and hub.typeGrid:IsShown())
print("  barre :", labels())
check("barre : Par type, Comme en jeu et Liste", labels() == "Personnages|Banque|Historique|Par type|Comme en jeu|Liste")
hub.toolButtons[5]:GetScript("OnClick")(hub.toolButtons[5])
local g = hub.bankGrid
check("« Comme en jeu » : quadrillage", hub.bagView == "grid" and g and g:IsShown() and not hub.typeGrid:IsShown())
local function shownCells()
  local n = 0
  for _, c in ipairs(g.cells) do if c:IsShown() then n = n + 1 end end
  return n
end
check("onglet 1 : « Banque », 28 cases, 4 prises, sans or", g.title:GetText() == "Banque" and shownCells() == 28
  and g.info:GetText() == "4/28 cases")
check("case 1 : la potion, quantité 5", g.cells[1].id == 13446 and g.cells[1].count:GetText() == "5")
local tabs = 0
for _, t in ipairs(g.tabs) do if t:IsShown() then tabs = tabs + 1 end end
check("deux onglets sur le côté", tabs == 2)
check("derniers mouvements : sans ton nom sur chaque ligne", g.recent[1]:GetText() ~= nil
  and not g.recent[1]:GetText():find("Drakotan", 1, true) and g.more:IsShown())
g.tabs[2]:GetScript("OnClick")(g.tabs[2])
check("onglet 2 : « Sac de banque 1 », 16 cases", hub.pbTab == 2 and g.title:GetText() == "Sac de banque 1" and shownCells() == 16)
check("onglet de la guilde pas touché", (hub.gbTab or 1) == 1)

-- 6) Liste
hub.toolButtons[6]:GetScript("OnClick")(hub.toolButtons[6])
local rows = {}
for _, row in ipairs(hub.rows) do if row:IsShown() and row.data then rows[#rows + 1] = row.data end end
local pot, meat
for _, d in ipairs(rows) do
  if d.id == 13446 then pot = d.right end
  if d.id == 12202 then meat = d.right end
end
check("liste : la potion sur une ligne (×13, 3 piles), la viande ×20", hub.bagView == "list" and pot == "×13" and meat == "×20"
  and not g:IsShown())
check("vue retenue (liste)", ns.db.pbLayout == "list")

-- 7) Historique : dépôts, retraits
hub.toolButtons[3]:GetScript("OnClick")(hub.toolButtons[3])
print("  barre :", labels())
check("historique : Dépôts (1), Retraits (1)", labels() == "Personnages|Banque|Historique|Dépôts (1)|Retraits (1)")
local function firstItemRow()
  for _, row in ipairs(hub.rows) do if row:IsShown() and row.data and row.data.id then return row.data end end
end
local d = firstItemRow()
check("dépôt : potion +×3", d and d.id == 13446 and d.right == "+×3")
hub.toolButtons[5]:GetScript("OnClick")(hub.toolButtons[5])
d = firstItemRow()
check("retrait : tissu -×12", d and d.id == 2589 and d.right == "-×12")

-- 8) Un autre de tes personnages : sa banque, depuis la liste des personnages ou le bouton de la barre
ns:Inventories()["Thrallia-Hurlesang"] = { class = "SHAMAN", money = 100, bank = { [2589] = 7 }, bankSize = 28, bankFree = 27,
  bankT = time(), bankLayout = { { name = "Banque", size = 28, slots = { [1] = "2589:7" } } } }
hub.bagView = "grid"; hub.pbTab = 1
ns:ShowHub("bags")
local sw = hub.toolButtons[7]
check("bouton « Personnage : … › » quand plusieurs banques sont connues", sw and sw:IsShown() and sw.text:GetText():find("Personnage :", 1, true) ~= nil)
sw:GetScript("OnClick")(sw)
check("personnage suivant : sa banque", hub.pbWho == "Thrallia-Hurlesang" and g.cells[1].id == 2589)
hub.toolButtons[1]:GetScript("OnClick")(hub.toolButtons[1])
local thr
for _, row in ipairs(hub.rows) do if row:IsShown() and row.data and row.data.key == "char:Thrallia-Hurlesang" then thr = row end end
hub.pbWho = nil
check("liste des personnages : clic sur l'un d'eux", thr and thr.data.onClick ~= nil)
thr.data.onClick()
check("… ouvre sa banque", hub.pbWho == "Thrallia-Hurlesang" and hub.bagView == "list")

-- 9) Jamais partagée : aucun message de l'addon ne contient la banque (fiche de guilde envoyée comprise)
if ns.GuildBroadcastMe then pcall(ns.GuildBroadcastMe, ns, 0) end
RunTimers()
local leak = false
for _, m in ipairs(SENT) do
  local msg = tostring(m[2])
  if msg:find("13446:", 1, true) or msg:find("2589", 1, true) or msg:find("12202", 1, true) then leak = true end
end
print("  messages envoyés :", #SENT)
check("aucun message envoyé ne contient la banque", not leak)

print(fails == 0 and "BANQUE PERSONNELLE OK" or (fails .. " échec(s)"))
if fails > 0 then error("LUA ERROR " .. fails .. " échec(s)") end
