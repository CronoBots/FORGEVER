-- Lot A1 (revue OneForAll, 12/12/2026) : historique des donjons — une course en entier d'un clic : ses boss (clic : la page
-- du boss), tes objets avec ce qu'ils t'apportaient en %, les jets de butin du groupe (qui a pris quoi, avec quel dé)
dofile("tools/test/wowmock.lua")
PLAYER = { class = "PALADIN", level = 50, faction = "Horde", name = "Test" }
local NOW = 1000000
time = function(t) return t and os.time(t) or NOW end
local realDate = date or os.date
date = function(f, t) return (realDate)(f, t or NOW) end
UnitXP = function() return 1000 end; UnitXPMax = function() return 50000 end; GetMoney = function() return 5000 end
UnitIsGhost = function() return false end
INSIDE, ZONE, INAME = false, "Maleterres de l'est", ""
IsInInstance = function() return INSIDE, INSIDE and "party" or "none" end
GetRealZoneText = function() return ZONE end
GetInstanceInfo = function() return INAME, "party", 1 end
GetSubZoneText = function() return "" end
InCombatLockdown = function() return false end
ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
local fails = 0
local function check(label, ok, why) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why ~= nil) and (" · " .. tostring(why)) or "")); if not ok then fails = fails + 1 end end
local clean = function(s) return (tostring(s or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", "")) end
ns.Notice = function() end
local function enter() INSIDE, ZONE, INAME = true, "Stratholme", "Stratholme - Entrée de service"; ns:UpdateDungeonWindow() end
local function leave() INSIDE, ZONE, INAME = false, "Maleterres de l'est", ""; FireEvent("PLAYER_LEAVING_WORLD"); ns:UpdateDungeonWindow() end
local BARON, BARTH = 10440, 10435
local UD = 9020172
local function kill(id) ns._DungeonKilledByName(ns.NpcName(id)) end
ns:SetConfort("dungeonWindow", true); ns:SetConfort("dungeonRun", true); RunTimers()

-- Gain de l'objet au ramassage : 12,34 % → 12,3
local GAIN = {}
ns.UpgradeGain = function(_, link) local id = tonumber(tostring(link):match("item:(%d+)")); local p = GAIN[id]; if p then return 10, p, "torse" end end
-- Jets de butin du groupe (l'historique de butin du jeu)
local D = {}
local function P(n, c, s, r, me) return { playerName = n, playerClass = c, state = s, roll = r, isSelf = me } end
C_LootHistory = { GetSortedInfoForDrop = function(e, k) return D[e .. ":" .. k] end, GetLootHistoryTime = function() return 0 end,
  GetSortedDropsForEncounter = function(e) local t = {}; for key, d in pairs(D) do if key:match("^" .. e .. ":") then t[#t + 1] = d end end return t end }

NOW = NOW + 100; enter()
local loots = ns:InstanceIndex()[UD].bosses[BARON]
local epic, other = loots[1], loots[2]
GAIN[epic] = 12.34
NOW = NOW + 120; kill(BARTH)
NOW = NOW + 200; kill(BARON)
FireEvent("CHAT_MSG_LOOT", "Vous recevez le butin : |cffa335ee|Hitem:" .. epic .. "::::::::60:::::|h[Épique]|h|r.", "Test")
local cur = ns._Run()
check("au ramassage : le gain gardé (arrondi)", cur.gains and cur.gains[epic] == 12.3, cur.gains and cur.gains[epic])
-- Un jet en cours n'est pas gardé ; fini, il l'est une fois
local link2 = "|cff0070dd|Hitem:" .. other .. "::::::::60:::::|h[Bleu]|h|r"
D["7:1"] = { lootListKey = 1, itemHyperlink = link2, rollInfos = { P("Brindille", "MAGE", 0), P("Test", "PALADIN", 4, nil, true) } }
FireEvent("LOOT_HISTORY_UPDATE_DROP", 7, 1)
check("jet en cours : pas encore gardé", not (cur.rolls and #cur.rolls > 0))
D["7:1"].rollInfos = { P("Brindille", "MAGE", 0, 87), P("Test", "PALADIN", 3, 41, true) }
D["7:1"].winner = P("Brindille", "MAGE", 0, 87)
FireEvent("LOOT_HISTORY_UPDATE_DROP", 7, 1)
FireEvent("LOOT_HISTORY_UPDATE_ENCOUNTER", 7)
check("jet fini : gardé une fois, avec le gagnant et son dé", cur.rolls and #cur.rolls == 1 and cur.rolls[1].w == "Brindille" and cur.rolls[1].r == 87 and #cur.rolls[1].all == 2,
  cur.rolls and #cur.rolls)
D["7:2"] = { lootListKey = 2, itemHyperlink = "|cff1eff00|Hitem:2934::::::::60:::::|h[Vert]|h|r", allPassed = true, rollInfos = { P("Brindille", "MAGE", 5), P("Test", "PALADIN", 5, nil, true) } }
FireEvent("LOOT_HISTORY_UPDATE_ENCOUNTER", 7)
check("personne n'en veut : gardé aussi", #cur.rolls == 2 and cur.rolls[2].w == nil)
leave()
local _, runs = ns._Run()
local last = runs[1]
check("historique : le gain de l'objet et les jets restent", last.gains and last.gains[epic] == 12.3 and last.rolls and #last.rolls == 2)

-- Hors d'une course : rien n'est gardé
D["9:1"] = { lootListKey = 1, itemHyperlink = link2, winner = P("Brindille", "MAGE", 0, 50), rollInfos = { P("Brindille", "MAGE", 0, 50) } }
FireEvent("LOOT_HISTORY_UPDATE_DROP", 9, 1)
check("hors donjon : aucun jet gardé", #last.rolls == 2)

-- Fenêtre de l'historique : survol, puis clic sur la course
ns:ShowDungeonRuns()
local w = FORGEVERDungeonRuns
check("survol : le gain de l'objet et le nombre de jets", w.rows[1].tip:find("+12,3 %", 1, true) and w.rows[1].tip:find("Jets de butin : 2", 1, true), w.rows[1].tip)
w.rows[1]:GetScript("OnClick")(w.rows[1])
check("clic : la course en entier", w.run == last and clean(w.rows[1].name._text):find("Tous tes donjons", 1, true), w.rows[1].name._text)
check("… la recherche se cache", not w.search._shown)
local boss, item, rolls = {}, {}, {}
for _, r in ipairs(w.rows) do
  if r._shown and r.x then
    if r.x.kind == "boss" then boss[#boss + 1] = r elseif r.x.kind == "item" then item[#item + 1] = r elseif r.x.kind == "roll" then rolls[#rolls + 1] = r end
  end
end
check("ses boss, dans l'ordre, avec leur heure", #boss == 2 and boss[1].x.npc == BARTH and clean(boss[2].info._text) == "5:20", #boss > 1 and boss[2].info._text)
check("ton objet et ce qu'il t'apportait", #item == 1 and clean(item[1].info._text) == "+12,3 %", item[1] and item[1].info._text)
check("les jets : gagnant et dé", #rolls == 2 and clean(rolls[1].info._text) == "Brindille · 87" and clean(rolls[2].info._text):find("Personne", 1, true), rolls[1] and rolls[1].info._text)
check("survol d'un jet : le choix et le dé de chacun", rolls[1] and rolls[1].tip:find("Brindille|r : Besoin · 87", 1, true) and rolls[1].tip:find("Test|r : Cupidité · 41", 1, true), rolls[1] and rolls[1].tip)
-- Une course finie garde ses jets sur une ligne, sans rien perdre (01/01/2027 : 1 Mo de mémoire pour 49 donjons)
local e = { l = "item:1", all = { { n = "Blanche Écume", c = "WARRIOR", s = 0, r = 87 }, { n = "Test", s = 3 }, { n = "Sans choix", c = "MAGE" } } }
ns._RunPack({ e })
local c = ns._RunChoices(e)
check("jets rangés puis relus à l'identique", e.all == nil and type(e.a) == "string" and #c == 3 and c[1].n == "Blanche Écume" and c[1].c == "WARRIOR" and c[1].s == 0 and c[1].r == 87
  and c[2].c == nil and c[2].s == 3 and c[2].r == nil and c[3].s == nil and c[3].c == "MAGE", e.a)
ns._RunPack({ e }); check("rangé deux fois : pareil", #ns._RunChoices(e) == 3)
check("un jet sans liste : rien", #ns._RunChoices({}) == 0)
-- Clic sur un boss : sa page
local opened
local realOpen = ns._OpenInstance
ns._OpenInstance = function(zid, tab, npc) opened = { zid, tab, npc } end
boss[2]:GetScript("OnClick")(boss[2])
check("clic sur un boss : sa page dans le donjon", opened and opened[1] == UD and opened[2] == "boss" and opened[3] == BARON, opened and table.concat(opened, " "))
ns._OpenInstance = realOpen
-- Retour à la liste
ns:ShowDungeonRuns(); ns:ShowDungeonRuns()
check("rouverte : la liste", not w.run and w.search._shown and not clean(w.rows[1].name._text):find("Tous tes donjons", 1, true))
w.rows[1]:GetScript("OnClick")(w.rows[1]); w.rows[1]:GetScript("OnClick")(w.rows[1])
check("« Tous tes donjons » : retour à la liste", not w.run)

-- Les donjons de tes autres personnages : rangés aussi à la connexion
do
  local r = { n = "X", all = { { n = "Aa", c = "MAGE", s = 1, r = 42 }, { n = "Bb", c = "ROGUE", s = 0 } } }
  ns.db.confortChar["Autre Perso-Forever"] = { runs = { { rolls = { r } } } }
  FireEvent("PLAYER_LOGIN"); RunTimers()
  if r.all then ns._RunTidy() end -- (l'événement de connexion ne sert qu'une fois)
  check("autre personnage : ses jets rangés, rien de perdu", r.all == nil and #ns._RunChoices(r) == 2 and ns._RunChoices(r)[1].r == 42)
end

print(fails == 0 and "TOUT EST BON" or (fails .. " échec(s)"))
os.exit(fails == 0 and 0 or 1)
