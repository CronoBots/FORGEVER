-- Historique repris de l'ancien journal des donjons (20/12/2026, « Historique et combats ») : ses passages absents de
-- FORGEVER rejoignent l'historique une fois par personnage, tant qu'il est chargé ; les combats qu'il a vus et que
-- FORGEVER ne connaissait pas (garde Fengus, Mugg, Ashka, Tisserand…) sont reconnus.
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
LOADED_ADDONS = { ForeverDungeonJournal = true }
local T0 = 1794000000
ForeverDungeonJournalCharacterDB = { runLog = { nextID = 4, runs = {
  { id = 1, dungeon = "Scholomance", created = T0, finalKill = T0 + 3600, lastSeen = T0 + 3700, closed = true, completed = true,
    money = 5000, itemValue = 20000, deaths = 2, otherXP = 100, party = { ["A-x"] = "MAGE", ["B-x"] = "PRIEST", ["Drakotan-Hurlesang"] = "HUNTER" },
    kills = { { t = T0 + 60, m = "Squelette", x = 80 }, { t = T0 + 1200, b = "Rattlegore", m = "Rattlegore", x = 300,
      loot = { { id = 18686, w = "Drakotan", link = "|cnIQ3:|Hitem:18686::::|h[x]|h|r" } } },
      { t = T0 + 3600, b = "Darkmaster Gandling", m = "Darkmaster Gandling", x = 400 } },
    needs = { { id = 18686, roll = 77, res = "won", link = "|cnIQ3:|Hitem:18686::::|h[x]|h|r" }, { id = 13951, roll = 12, res = "lost", link = "|cnIQ4:|Hitem:13951::::|h[y]|h|r" } } },
  -- déjà notée par FORGEVER (même donjon, même moment) : pas en double
  { id = 2, dungeon = "Scholomance", created = T0 + 90000, finalKill = T0 + 93000, closed = true, completed = true, kills = { { t = T0 + 91000, b = "Rattlegore", x = 300 } } },
  -- encore ouverte chez lui : pas reprise
  { id = 3, dungeon = "Scholomance", created = T0 + 200000, kills = { { t = T0 + 200100, b = "Rattlegore", x = 300 } } },
} } }
local ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER")
local fails = 0
local function check(label, ok, why) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why ~= nil) and (" · " .. tostring(why)) or "")); if not ok then fails = fails + 1 end end
local c = ns.ConfortChar()
c.runs = { { zid = 2057, at = T0 + 90100, d = 2800, full = true, boss = 1, xp = 300, gold = 0, deaths = 0 } }
FireEvent("PLAYER_LOGIN"); RunTimers()
local runs = ns.ConfortChar().runs
check("un passage repris, le doublon et la course ouverte laissés", #runs == 2, #runs)
local x
for _, r in ipairs(runs) do if r.at == T0 then x = r end end
check("donjon, heure, durée, terminé", x and x.zid == 2057 and x.d == 3600 and x.full == true, x and x.zid)
check("boss et leur heure", x and x.kills and x.kills[1853] == 3600 and x.boss == 2, x and x.kills and x.kills[1853])
check("expérience (monstres + le reste), or et butin, morts, groupe", x and x.xp == 880 and x.gold == 25000 and x.loot == 20000 and x.deaths == 2 and x.group == 3, x and x.xp)
check("jets Besoin : gagné à ton nom, perdu sans gagnant", x and #x.rolls == 2 and x.rolls[1].w == "Drakotan" and x.rolls[2].w == nil and x.rolls[1].r == 77)
check("qui a eu quoi sur le boss", x and x.drops and next(x.drops) ~= nil)
check("objets bleus et mieux gardés", x and x.items and x.items[1] == 18686, x and x.items and x.items[1])
check("record du donjon repris", ns.ConfortChar().runBest[2057] ~= nil)
check("une seule fois par personnage", ns.ConfortChar().journalImport == true)
local n = #runs
ns.ImportJournal()
check("relancé : rien en double", #ns.ConfortChar().runs == n)
check("noms des donjons : les 36 de l'ancien journal", (function() local k = 0 for _ in pairs(ns._JOURNAL_KEY) do k = k + 1 end return k end)() >= 35)
check("noms de groupe ou en français reconnus", ns._JournalBoss(2017 and ns._RunZidOf("stratud"), "Échine-de-pierre") == 10809
  and ns._JournalBoss(1477, "Morphaz & Hazzas") == 5719 and ns._JournalBoss(1337, "The Lost Dwarves") == 6906)
check("boss sans butin propre reconnus (le Voracien, Vitrix)", ns._JournalBoss(2057, "The Ravenian") == 10507 and ns._JournalBoss(16667, "Vitrix") == 272561)
-- Combats que FORGEVER ne connaissait pas
local E = ns.ENCOUNTER_BOSS
check("garde Fengus, dame Illucia Barov, le Voracien", E[364] == 14321 and E[2806] == 10502 and E[2812] == 10507)
check("Morphaz et Hazzas, Tisserand", E[3586] == 5719 and ns.ENCOUNTER_ALSO[3586][1] == 5722 and E[3587] == 5720)
check("suzerain Mugg, dresseuse Ashka, Serre-neigeuse, Vitrix", E[3451] == 258968 and E[3453] == 259281 and E[3597] == 262297 and E[3600] == 272561)
if fails > 0 then error(fails .. " échec(s)") end
print("REPRISE DU JOURNAL OK")
