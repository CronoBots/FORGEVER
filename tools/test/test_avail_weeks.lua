-- Disponibilités au calendrier : une grille par semaine, ancienne grille reprise pour la semaine en cours,
-- semaines envoyées et reçues, version sans calendrier comprise
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
CLOCK = 1000
function GetTime() return CLOCK end
ns = LoadAddon("WowForeverOptimizer")
FireEvent("ADDON_LOADED", "WowForeverOptimizer"); FireEvent("PLAYER_LOGIN"); RunTimers()
local fails = 0
local function check(label, ok) print((ok and "OK     " or "ÉCHEC  ") .. label); if not ok then fails = fails + 1 end end
local w0, w1, w2 = ns.WeekKey(0), ns.WeekKey(1), ns.WeekKey(2)
check("lundis successifs à 7 jours d'écart", ns.WeekStart(1) - ns.WeekStart(0) >= 6.9 * 86400 and ns.WeekStart(1) - ns.WeekStart(0) <= 7.1 * 86400
  and date("*t", ns.WeekStart(0)).wday == 2)
local rec = ns:UpdateMyRecord()
rec.weeks = nil; rec.avail = "1" .. string.rep("0", 20)
rec = ns:UpdateMyRecord()
check("ancienne grille reprise pour la semaine en cours", rec.weeks[w0] == "1" .. string.rep("0", 20) and rec.avail == rec.weeks[w0])
ns:ToggleAvail(5, w1)
check("case de la semaine prochaine : seulement cette semaine-là", ns:UpdateMyRecord().weeks[w1]:sub(5, 5) == "1" and ns:UpdateMyRecord().weeks[w0]:sub(5, 5) == "0")
ns:CopyAvailWeek(w2, w1)
check("reprendre la semaine d'avant", ns:UpdateMyRecord().weeks[w2] == ns:UpdateMyRecord().weeks[w1])
-- Réception : membre avec calendrier, membre d'une ancienne version
local now = time()
local function P(name, extra)
  return "1~P~" .. table.concat({ name, "MAGE", "Orc", 60, "Feu", "D", "60.0", "80", "", "000000000",
    string.rep("0", 20) .. "1", "", now, "3.9.2", "", "", "", "", "", "", "", "", extra or "" }, "^")
end
table.insert(GUILD_ROSTER, { "Cal-Hurlesang", "Membre", 3, 60, "", "", "", "", true, 0, "MAGE" })
table.insert(GUILD_ROSTER, { "Vieux-Hurlesang", "Membre", 3, 60, "", "", "", "", true, 0, "MAGE" })
ns:OnGuildMessage("WFOG", P("Cal-Hurlesang", w1 .. ":" .. string.rep("0", 6) .. "1" .. string.rep("0", 14) .. ",1999-01-04:" .. string.rep("1", 21)), "GUILD", "Cal-Hurlesang")
ns:OnGuildMessage("WFOG", P("Vieux-Hurlesang"), "GUILD", "Vieux-Hurlesang")
CLOCK = CLOCK + 30 -- relit la liste de la guilde (cache de 5 s)
local m = ns:GuildMembers()["Cal-Hurlesang"]
check("semaines reçues, semaine passée ignorée", m and m.weeks and m.weeks[w1] and not m.weeks["1999-01-04"])
check("membre avec calendrier : rien cette semaine, sa case la semaine prochaine",
  ns.AvailOf(m, w0):sub(21, 21) == "0" and ns.AvailOf(m, w1):sub(7, 7) == "1")
local old = ns:GuildMembers()["Vieux-Hurlesang"]
check("ancienne version : sa grille vaut pour la semaine en cours seulement", ns.AvailOf(old, w0):sub(21, 21) == "1" and ns.AvailOf(old, w1) == string.rep("0", 21))
check("comptes par semaine", ns:GuildAvailability(w1)[7].n >= 1 and ns:GuildAvailability(w0)[21].n >= 1)
if fails > 0 then print("LUA ERROR " .. fails .. " échec(s)") end
