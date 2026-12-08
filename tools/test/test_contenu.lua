-- Donjons et raids, objets à venir, monstres rares, sacs de tous les personnages, banque de guilde
dofile("tools/test/test_drakotan.lua")
local function clean(s) return (tostring(s or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|H.-|h", ""):gsub("|h", "")) end
local function check(cond, msg) if cond then print("ok   " .. msg) else print("ÉCHEC " .. msg) end end

-- Données : les objets de la prochaine mise à jour sont dans la base, fermés
local later, open = 0, 0
for id in pairs(ns.ITEMS_DB) do local d = ns.DBItem(id); if d.date == ns.LATER_DATE then later = later + 1 elseif not d.date then open = open + 1 end end
check(later > 500 and open > 6000, "base : " .. open .. " objets ouverts, " .. later .. " à venir")
for _, x in ipairs(ns:AllUpgrades()) do if x.d.date == ns.LATER_DATE then print("ÉCHEC objet à venir proposé comme amélioration : " .. x.d.id) break end end
-- Raids : ouverture à heure précise (10/12 à 0 h 01 à Paris), affichée dans le fuseau de l'ordinateur
check(ns.OpenDateText("2026-12-09") == "dès le " .. os.date("%d/%m/%Y", ns.OPEN_AT["2026-12-09"].at)
  and ns.OpenDateText("2027-01-15") == "dès le 15/01/2027" and ns.OpenDateText(ns.LATER_DATE):find("non annoncée"), "textes de date")

-- Instances
local list = ns:InstanceList()
local strat, mc
for _, x in ipairs(list) do if x.zid == ns.INSTANCE_WINGS[2017][2].zid then strat = x end; if x.zid == 2717 then mc = x end end
check(strat and strat.open and strat.min == 58 and strat.count > 50, "Stratholme : ouvert, niv. 58, " .. (strat and strat.count or 0) .. " objets, " .. (strat and strat.ups or 0) .. " améliorations")
check(mc and not mc.open and mc.date == ns.LATER_DATE, "Cœur du Magma : à venir")
local groups = ns:InstanceContent(ns.INSTANCE_WINGS[2017][2].zid)
local bosses, quests = 0, 0
for _, g in ipairs(groups) do if g.kind == "boss" then bosses = bosses + 1 else quests = quests + 1 end end
check(bosses >= 5, "Stratholme : " .. bosses .. " boss, " .. quests .. " quêtes")
-- Pages
for _, p in ipairs({ "instances", "upcoming", "rares", "bags" }) do
  local ok, err = pcall(ns.ShowHub, ns, p)
  local n = 0
  for _, r in ipairs(WFOHubFrame.rows or {}) do if r._shown and not r.isHead then n = n + 1 end end
  check(ok and not clean(WFOHubFrame.free._text):find("Erreur"), ("page %s : %d lignes %s"):format(p, n, clean(WFOHubFrame.free._text):sub(1, 80)))
end
-- Clic sur une instance → son contenu
ns:ShowHub("instances")
local row
for _, r in ipairs(WFOHubFrame.rows) do if r._shown and not r.isHead and r.data.onClick then row = r break end end
if row then
  row._scripts.OnClick(row, "LeftButton")
  local n = 0
  for _, r in ipairs(WFOHubFrame.rows) do if r._shown and not r.isHead then n = n + 1 end end
  check(n > 0, "contenu de " .. clean(WFOHubFrame.pageTitle._text) .. " : " .. n .. " boss")
end

-- Monstre rare : alerte, journal, partage avec la guilde ; jamais de crâne posé par l'addon (fonction protégée)
UnitExists = function() return true end
UnitClassification = function() return "rare" end
UnitCanAttack = function() return true end
UnitIsDead = function() return false end
UnitIsPlayer = function() return false end
MOUSE_GUID = "Creature-0-0-0-0-10376-0000"
local marked
GetRaidTargetIndex = function() return nil end
SetRaidTarget = function(_, i) marked = i end
IsInGuild = function() return true end
local sent
C_ChatInfo = C_ChatInfo or {}
C_ChatInfo.SendAddonMessage = function(p, m, c) sent = { p, m, c } end
CHAT = {}
ns:CheckRareUnit("mouseover")
check(marked == nil, "aucun crâne posé par l'addon (SetRaidTarget protégée)")
check(sent and sent[1] == "WFOR" and sent[3] == "GUILD", "alerte envoyée à la guilde")
local log = ns:RareLog()
check(log[10376] and log[10376].n == 1, "rare noté dans le journal")
ns:CheckRareUnit("mouseover")
check(log[10376].n == 1, "pas de deuxième alerte dans les 5 minutes")
ns:OnRareMessage("WFOR", "1^9999^Grand rare^1423^45.2^60.1", "GUILD", "Ami-Hurlesang")
check(log[9999] and log[9999].by == "Ami", "alerte reçue d'un membre : " .. tostring(log[9999] and log[9999].name))

-- Inventaires : sacs du personnage, quantités par personnage
ns:ScanInventory()
local inv = ns:MyInventory()
local any = next(inv.bags or {})
check(any ~= nil, "sacs du personnage lus")
local counts = ns:ItemCounts(any)
check(#counts == 1 and counts[1].bags >= 1, "quantité de l'objet " .. tostring(any) .. " sur le personnage")

-- Banque de guilde du jeu : journal fusionné sans doublons
GetNumGuildBankTabs = function() return 1 end
GetGuildBankItemLink = function(tab, slot) if slot == 1 then return LINK(12345) end end
GetGuildBankItemInfo = function() return nil, 5 end
GetGuildBankTabInfo = function() return "Consommables", nil, true end
GetGuildBankMoney = function() return 1234567 end
GetGuildInfo = function() return "Les Testeurs" end
local TX = { { "deposit", "Ami", LINK(12345), 5, 1, nil, 0, 0, 0, 2 }, { "withdraw", "Bob", LINK(12345), 2, 1, nil, 0, 0, 0, 1 } }
GetNumGuildBankTransactions = function() return #TX end
GetGuildBankTransaction = function(_, i) return table.unpack(TX[i]) end
GetNumGuildBankMoneyTransactions = function() return 1 end
GetGuildBankMoneyTransaction = function() return "deposit", "Ami", 50000, 0, 0, 1, 0 end
ns:ReadGuildBankContents()
ns:ReadGuildBankLogs()
ns:ReadGuildBankLogs()
local b = ns:GBank()
check(#b.log == 3, "journal : 3 opérations après deux lectures (" .. #b.log .. ")")
TX[3] = { "deposit", "Carl", LINK(777), 1, 1, nil, 0, 0, 0, 0 }
ns:ReadGuildBankLogs()
check(#b.log == 4, "nouvelle opération ajoutée seule")
check(ns:GuildBankCount(12345) == 5, "contenu : 5 objets dans la banque")
local tot = ns:GuildBankTotals()
check(tot[1].who == "Ami" and tot[1].depItems == 5 and tot[1].depMoney == 50000, "bilan : Ami a déposé 5 objets et 5 po")
local ex = ns:GuildBankExport()
check(ex and ex:match("^WFOB1|Les Testeurs|") and ex:find("C;Banque de guilde;") and select(2, ex:gsub("%^%^L;", "")) == 4, "export pour le site")
ns:WriteSync()
check(WFO_DB.syncBank and WFO_DB.syncBank:match("^WFOB1"), "synchronisation : banque écrite")
-- Onglet Banque de la guilde
ns:ShowHub("guild")
WFOHubFrame.gtab = "bank"
for _, v in ipairs({ "log", "content", "members" }) do
  WFOHubFrame.gbView = v
  local ok = pcall(ns.ShowHub, ns, "guild")
  local n = 0
  for _, r in ipairs(WFOHubFrame.rows or {}) do if r._shown and not r.isHead then n = n + 1 end end
  check(ok and n > 0 and not clean(WFOHubFrame.free._text):find("Erreur"), "guilde > banque > " .. v .. " : " .. n .. " lignes")
end
-- Prix avec les pièces du jeu ; meilleur achat pour un budget
check(ns.MoneyText(1234567):find("UI%-GoldIcon") and ns.MoneyText(1234567):find("^123") and ns.MoneyText(50):find("^50"), "prix avec les pièces : " .. ns.MoneyText(1234567))
local data = ns:AHData()
data.prices = { [22673] = { p = 900000, n = 1 }, [13340] = { p = 3000000, n = 2 } }
data.t = time()
local plan, used, gain = ns:AHBudgetPlan(1000000)
check(used <= 1000000, ("budget 100 po : %d objet(s), %s dépensés, +%.1f"):format(#plan, ns.MoneyText(used), gain))
ns.db.ahBudget = 100
local ok = pcall(ns.ShowHub, ns, "ah")
check(ok and not clean(WFOHubFrame.free._text):find("Erreur"), "page HV avec budget : " .. clean(WFOHubFrame.rows[1] and WFOHubFrame.rows[1].head._text or ""))
-- Fiche d'instance façon journal : onglets Boss, Quêtes, Butin ; clic sur un boss
WFOHubFrame.instSel = ns.INSTANCE_WINGS[2017][2].zid; WFOHubFrame.instTab = "boss"; WFOHubFrame.instBoss = false; WFOHubFrame.instMine = false
for _, tab in ipairs({ "loot" }) do
  WFOHubFrame.instTab = tab
  local ok = pcall(ns.ShowHub, ns, "instances")
  local n = 0
  for _, r in ipairs(WFOHubFrame.rows or {}) do if r._shown and not r.isHead then n = n + 1 end end
  check(ok and n > 0 and not clean(WFOHubFrame.free._text):find("Erreur"), "Stratholme > " .. tab .. " : " .. n .. " lignes")
end
-- Onglet Quêtes : journal
WFOHubFrame.instTab = "quests"; ns:ShowHub("instances")
local qn = 0
for _, r in ipairs(WFOHubFrame.instView.questRows) do if r._shown then qn = qn + 1 end end
check(qn > 0, "Stratholme > quêtes : " .. qn .. " quêtes")
-- Onglet Boss : journal (boss à gauche, butin à droite) ; clic sur un boss
WFOHubFrame.instTab = "boss"; ns:ShowHub("instances")
local v = WFOHubFrame.instView
local brow
for _, r in ipairs(v.bossRows) do if r._shown and not r.sel then brow = r break end end
check(brow ~= nil, "Stratholme > boss : liste des boss")
brow._scripts.OnClick(brow, "LeftButton")
local loot = 0
for _, c in ipairs(v.loot) do if c._shown then loot = loot + 1 end end
check(WFOHubFrame.instBoss == brow.npc and loot > 0, "clic sur un boss : son butin (" .. loot .. " objets)")
-- Nom d'un boss appris en jeu
ns.db.npcNames = { [10558] = "Chanteloge Forresten" }
check(ns.NpcName(10558) == "Chanteloge Forresten", "nom de PNJ appris en jeu")
-- Historique des prix : 4 jours à 100 po puis 70 po aujourd'hui → bonne affaire de 30 %
do
  local data = ns:AHData()
  local today = math.floor(time() / 86400)
  -- Une amélioration réelle pour ce personnage (la liste dépend des sets WoWSims et de l'équipement porté)
  local up = (ns:AllUpgrades()[1] or {}).d
  local DID = up and up.id or 22673
  data.hist = { [DID] = (today - 3) .. ":1000000," .. (today - 2) .. ":1000000," .. (today - 1) .. ":1000000" }
  data.prices = { [DID] = { p = 700000, n = 1 } }
  local deal, avg = ns:AHDeal(DID, 700000)
  check(deal and math.floor(deal + 0.5) == 30 and avg == 1000000, "bonne affaire : -" .. tostring(deal and math.floor(deal)) .. " % sous la moyenne")
  ns.db.ahDeals = true; ns.db.ahBudget = 0
  local ok = pcall(ns.ShowHub, ns, "ah")
  local txt = ""
  for _, r in ipairs(WFOHubFrame.rows) do if r._shown and not r.isHead then txt = txt .. clean(r.sub._text) end end
  check(ok and txt:find("Bonne affaire"), "page HV : filtre bonnes affaires")
  ns.db.ahDeals = false
end
-- Chef de faction amical (Thrall) : jamais signalé ni marqué
UnitCanAttack = function() return false end
UnitClassification = function() return "worldboss" end
local marked = false
SetRaidTarget = function() marked = true end
GetRaidTargetIndex = function() return nil end
UnitGUID = function() return "Creature-0-0-0-0-4949-0" end
ns:CheckRareUnit("target")
assert(not marked, "Thrall marqué à tort")
print("OK boss amical ignoré")
