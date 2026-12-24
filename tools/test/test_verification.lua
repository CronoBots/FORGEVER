-- Vérifier avec le jeu (Verification.lua) : butin, marchand, quête, objet et bête vus en jeu comparés aux données ; ce qui
-- concorde est « vu par toi », ce qui diffère va dans le rapport ; coupé, rien n'est noté ; rien n'est envoyé ;
-- « Pourquoi cet objet ? » et « D'où vient l'info » sur la fiche d'un objet ; plan du jour
dofile("tools/test/wowmock.lua")
local fails = 0
local function check(l, ok, v) print((ok and "OK     " or "ÉCHEC  ") .. l .. ((not ok and v ~= nil) and ("  → " .. tostring(v)) or "")); if not ok then fails = fails + 1 end end
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
WFO_DB = { optsV = 10, usageMode = "all" }
local clock = 0
debugprofilestop = function() clock = clock + 5 return clock end
ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()

-- Un butin de boss connu, un butin du monde, un objet de quête, un butin sans boss connu
local boss, quest, vendor, unknown
for id in pairs(ns.ITEMS_DB) do
  local t, _, b = ns.ParseSource(ns.DBItem(id).src)
  b = tonumber(b)
  if t == "d" and b and b > 0 and (not boss or id < boss) then boss = id end
  if t == "d" and b == -1 and (not unknown or id < unknown) then unknown = id end
  if t == "q" and b and (not quest or id < quest) then quest = id end
  if t == "v" and b and (not vendor or id < vendor) then vendor = id end
end
local function src(id) local _, _, b = ns.ParseSource(ns.DBItem(id).src) return tonumber(b) end
local LOOT, GUIDS = {}, {}
GetNumLootItems = function() return #LOOT end
GetLootSlotLink = function(i) return "|Hitem:" .. LOOT[i] .. "::::|h[x]|h" end
GetLootSourceInfo = function(i) return GUIDS[i], 1 end
local serial = 0
local function drop(id, npc) serial = serial + 1; LOOT, GUIDS = { id }, { "Creature-0-1-2-3-" .. npc .. "-000" .. serial }; FireEvent("LOOT_OPENED") end
local sent = #SENT

check("allumé d'office", ns:ConfortOn("dataCheck") == true)
ns:SetConfort("dataCheck", false)
drop(boss, src(boss))
check("coupé : rien n'est noté", ns.CheckOf(boss) == nil and ns.CheckText(boss) == "")
ns:SetConfort("dataCheck", true)
drop(boss, src(boss))
check("butin vu sur le bon boss : confirmé", ns.CheckOf(boss) == "ok" and ns.CheckText(boss):find("vu par toi", 1, true) ~= nil, ns.CheckText(boss))
FireEvent("LOOT_OPENED")
check("le même corps rouvert ne compte qu'une fois", ns.db.checked.loot[boss].n == 1, ns.db.checked.loot[boss].n)
drop(boss, 999001)
check("vu aussi ailleurs : reste confirmé", ns.CheckOf(boss) == "ok")
drop(quest, 999002)
local st, kind, x = ns.CheckOf(quest)
check("objet de quête ramassé sur un monstre : différence", st == "other" and kind == "loot" and x == 999002)
if unknown then
  drop(unknown, 999003)
  ns.db.npcNames = ns.db.npcNames or {}; ns.db.npcNames[999003] = "Boss appris"
  check("boss inconnu : appris en jeu, écrit dans la source", ns:SourceText(ns.DBItem(unknown)):find("Boss appris", 1, true) ~= nil, ns:SourceText(ns.DBItem(unknown)))
else print("(plus aucun butin sans boss)") end

-- Quête : la bonne, puis une autre
GetQuestID = function() return src(quest) end
GetNumQuestChoices, GetNumQuestRewards = function() return 1 end, function() return 0 end
GetQuestItemLink = function() return "|Hitem:" .. quest .. "::::|h[x]|h" end
FireEvent("QUEST_COMPLETE")
check("récompense de la bonne quête : confirmée", ns.CheckOf(quest) == "ok")

-- Marchand
if vendor then
  local guid = ns.SafeGUID
  ns.SafeGUID = function(u) if u == "npc" then return "Creature-0-1-2-3-" .. src(vendor) .. "-0001" end return guid(u) end
  GetMerchantNumItems = function() return 1 end
  GetMerchantItemLink = function() return "|Hitem:" .. vendor .. "::::|h[x]|h" end
  FireEvent("MERCHANT_SHOW")
  check("vendu par le bon marchand : confirmé", ns.CheckOf(vendor) == "ok")
  ns.SafeGUID = guid
end

-- Niveau d'objet différent dans le jeu
local info = C_Item.GetItemInfo
local other = next(ns.ITEMS_DB, boss)
C_Item.GetItemInfo = function(i) if i == other then local q = ns.DBItem(i) return "x", "l", 3, q.ilvl + 5, q.req end return info(i) end
ns._CheckItem(other)
local list, good = ns.CheckReport()
local lvl = false
for _, l in ipairs(list) do lvl = lvl or l:find("iLvl|req", 1, true) end
check("autre niveau d'objet dans le jeu : dans le rapport", lvl)
check("rapport : confirmés comptés", good >= 2, good)
C_Item.GetItemInfo = info

-- Bête sauvage : inconnue, puis connue à son niveau
local U = {}
local guid = ns.SafeGUID
ns.SafeGUID = function(u) if u == "target" and U.npc then return "Creature-0-1-2-3-" .. U.npc .. "-0001" end return guid(u) end
UnitPlayerControlled = function() return U.pet or false end
UnitCreatureFamily = function() return U.fam end
local ul = UnitLevel
UnitLevel = function(u) if u == "target" then return U.lvl end return ul(u) end
U = { npc = 999100, fam = "Loup", lvl = 33 }; ns._CheckBeast("target")
check("bête inconnue : notée avec son niveau", (ns.db.checked.beast[999100] or {}).lo == 33 and ns.db.checked.beast[999100].new)
U = { npc = 999101, fam = "Loup", lvl = 33, pet = true }; ns._CheckBeast("target")
check("familier d'un joueur : pas noté", ns.db.checked.beast[999101] == nil)
U = { npc = 30, fam = "Araignée", lvl = 5 }; ns._CheckBeast("target")
check("bête connue, à son niveau : rien à noter", ns.db.checked.beast[30] == nil)
U = { npc = 30, fam = "Araignée", lvl = 9 }; ns._CheckBeast("target")
check("bête connue, autre niveau : noté", (ns.db.checked.beast[30] or {}).hi == 9)
UnitLevel = ul

ns:ShowHub("home"); RunTimers()
local txt = ns.BugReportText()
check("le rapport dit ce qui diffère et la vitesse", txt:find("Comparé au jeu", 1, true) and txt:find("beast 999100", 1, true) and txt:find("Vitesse : ", 1, true) and txt:find("home", 1, true), txt)
local leak = false
for i = sent + 1, #SENT do local m = tostring(SENT[i][2]); leak = leak or m:find("99900", 1, true) or m:find("999100", 1, true) end
check("rien n'est envoyé", not leak)

-- Fiche d'un objet : pourquoi, et d'où vient l'info
local up
for _, r in ipairs(ns:BestInGame(3)) do if r.list[1] and not up then up = r.list[1].d.id end end
local why = up and ns.WhyText(up)
check("pourquoi cet objet : une phrase", why and (why:find("surtout ", 1, true) or why:find("Conseillé", 1, true)) and not why:find("nil"), why)
check("d'où vient l'info", up and ns.ProofText(up):find("Fichiers du jeu, version 1.60", 1, true) ~= nil, up and ns.ProofText(up))
print(why); print(ns.ProofText(up)); print(ns.ProofText(boss))

-- Plan du jour
local e = ns._BestDungeon()
check("donjon du jour : ouvert, avec des améliorations", e and e.n >= 1 and ns:InstanceOpen(e.zone) ~= false and not ns.IsRaidInstance(e.zone), e and e.zone)
local plan = ns._HomeTodo()
check("plan du jour : huit lignes au plus, chacune mène quelque part", #plan >= 1 and #plan <= 8)
for _, p in ipairs(plan) do print("   " .. p.title .. " | " .. tostring(p.sub) .. " | " .. tostring(p.right)) end
-- Version affichée : la plus récente des données, pas celle des seuls poids (24/12/2026)
do
  local w, e = ns.WEIGHTS_SOURCE, ns.ITEM_EFFECTS_BUILD
  ns.WEIGHTS_SOURCE, ns.ITEM_EFFECTS_BUILD = "x — build 1.60.1.100 (2026-01-01)", "1.60.1.250"
  check("version des données : la plus récente", ns.DataBuild() == "1.60.1.250", ns.DataBuild())
  ns.ITEM_EFFECTS_BUILD = nil
  check("version des données : celle des poids à défaut", ns.DataBuild() == "1.60.1.100", ns.DataBuild())
  ns.WEIGHTS_SOURCE, ns.ITEM_EFFECTS_BUILD = w, e
  check("version des données : écrite aujourd'hui", ns.isStr(ns.DataBuild()) and ns.DataBuild():find("^%d+%.%d+%.%d+%.%d+$") ~= nil, ns.DataBuild())
end
if fails > 0 then print("LUA ERROR " .. fails) os.exit(1) end
print("VERIFICATION OK")
