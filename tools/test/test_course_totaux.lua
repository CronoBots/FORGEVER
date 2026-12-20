-- Historique des donjons : page de totaux (20/12/2026, « Oui ») : passages, temps, or, expérience, morts, jets Besoin
-- gagnés et perdus, puis chaque donjon (le plus joué d'abord) avec son record et son temps moyen.
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
local ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
local fails = 0
local function check(label, ok, why) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why ~= nil) and (" · " .. tostring(why)) or "")); if not ok then fails = fails + 1 end end
local function clean(s) return (tostring(s or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
local c = ns.ConfortChar()
local function roll(winner, mine) return { l = "item:1", w = winner, all = { { n = "Drakotan", s = mine }, { n = "Autre", s = 0 } } } end
c.runs = {
  { zid = 2057, at = 3000, d = 3600, full = true, boss = 10, xp = 1000, gold = 5000, deaths = 1, items = { 1, 2 }, rolls = { roll("Drakotan", 0), roll("Autre", 0), roll("Autre", 3) } },
  { zid = 2057, at = 2000, d = 3000, full = true, boss = 10, xp = 800, gold = 3000, deaths = 0 },
  { zid = 1584, at = 1000, d = 1200, full = false, boss = 3, xp = 500, gold = 1000, deaths = 2, rolls = { roll("Drakotan", 1) } },
}
c.runBest = { [2057] = 2900 }
local t = ns.RunTotals()
check("passages, terminés, temps", t.n == 3 and t.full == 2 and t.d == 7800)
check("or, expérience, morts, boss, objets", t.gold == 9000 and t.xp == 2300 and t.deaths == 3 and t.boss == 23 and t.items == 2)
check("jets Besoin : 2 gagnés, 1 perdu (la cupidité ne compte pas)", t.won == 2 and t.lost == 1, t.won .. "/" .. t.lost)
check("le plus joué d'abord", t.zones[1].zid == 2057 and t.zones[1].n == 2)
check("record : le plus court (même plus ancien que l'historique), moyenne des terminés", t.zones[1].best == 2900 and t.zones[1].avg == 3300)
check("jamais terminé : pas de record", t.zones[2].best == nil and t.zones[2].avg == nil)
check("depuis le premier passage", t.since == 1000)
-- Fenêtre : bouton Totaux, puis la page
ns:ShowDungeonRuns(); local w = FORGEVERDungeonRuns
check("bouton Totaux à côté de la croix", w.totalsBtn and w.totalsBtn._shown)
w.totalsBtn:GetScript("OnClick")(w.totalsBtn)
check("page des totaux : retour, puis le total", w.totals and clean(w.rows[1].name._text):find("Tous tes donjons", 1, true) and clean(w.rows[2].name._text) == "3 passages", clean(w.rows[2].name._text))
check("temps et or sur la ligne du total", clean(w.rows[2].info._text):find("2:10:00", 1, true) ~= nil, clean(w.rows[2].info._text))
check("tes jets Besoin", clean(w.rows[3].info._text) == "2 gagnés · 1 perdu", clean(w.rows[3].info._text))
check("chaque donjon, avec son record", clean(w.rows[4].info._text):find("record 48:20", 1, true) ~= nil, clean(w.rows[4].info._text))
check("recherche et bouton cachés", not w.search._shown and not w.totalsBtn._shown)
w.rows[1]:GetScript("OnClick")(w.rows[1])
check("retour : la liste des passages", not w.totals and w.totalsBtn._shown)
if fails > 0 then error(fails .. " échec(s)") end
print("TOTAUX DES DONJONS OK")
