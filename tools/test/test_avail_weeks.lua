-- Disponibilités au calendrier : une grille par semaine (7 jours × 6 créneaux de 3 h), ancienne grille reprise pour
-- la semaine en cours, semaines envoyées et reçues, versions sans calendrier ou à 3 créneaux comprises, liste des
-- membres sous la grille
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
check("6 créneaux de 3 h par jour", #ns.SLOTS == 6 and ns.AVAIL_N == 42 and ns.SLOT_HOURS[1] == "9 h – 12 h" and ns.SLOT_HOURS[6] == "0 h – 3 h")
-- Ancienne grille (3 créneaux : 14 h – 18 h, 18 h – 21 h, 21 h – 0 h) → après-midi, soirée, nuit
local OLD = "1" .. string.rep("0", 19) .. "1"
local NEW = ns.AvailUpgrade(OLD)
check("ancienne grille convertie : après-midi du lundi, nuit du dimanche", #NEW == 42 and NEW:sub(3, 3) == "1" and NEW:sub(41, 41) == "1"
  and select(2, NEW:gsub("1", "")) == 2 and ns.AvailDowngrade(NEW) == OLD)
local rec = ns:UpdateMyRecord()
rec.weeks = nil; rec.avail = "1" .. string.rep("0", 20)
rec = ns:UpdateMyRecord()
check("ancienne grille reprise pour la semaine en cours", rec.weeks[w0] == "001" .. string.rep("0", 39) and rec.avail == "1" .. string.rep("0", 20))
-- Grilles de 3 créneaux déjà enregistrées pour plusieurs semaines : converties
rec.weeks = { [w1] = "0001" .. string.rep("0", 17) }
rec = ns:UpdateMyRecord()
check("semaine enregistrée en 3 créneaux : convertie (mardi après-midi)", rec.weeks[w1] == string.rep("0", 8) .. "1" .. string.rep("0", 33))
rec.weeks = {}; rec = ns:UpdateMyRecord()
ns:ToggleAvail(5, w1)
check("case de la semaine prochaine : seulement cette semaine-là", ns:UpdateMyRecord().weeks[w1]:sub(5, 5) == "1" and ns.AvailOf(ns:UpdateMyRecord(), w0):sub(5, 5) == "0")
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
  ns.AvailOf(m, w0):sub(41, 41) == "0" and ns.AvailOf(m, w1):sub(15, 15) == "1")
local old = ns:GuildMembers()["Vieux-Hurlesang"]
check("ancienne version : sa grille vaut pour la semaine en cours seulement", ns.AvailOf(old, w0):sub(41, 41) == "1" and ns.AvailOf(old, w1) == string.rep("0", 42))
check("comptes par semaine", ns:GuildAvailability(w1)[15].n >= 1 and ns:GuildAvailability(w0)[41].n >= 1)

-- Membre 3.9.4 : semaines en 6 créneaux (26e champ), lues en priorité
local function P26(name, w23, w26)
  return "1~P~" .. table.concat({ name, "PRIEST", "Orc", 60, "Sacré", "H", "60.0", "80", "", "000000000",
    string.rep("0", 21), "", now, "3.9.4", "", "", "", "", "", "", "", "", w23, "", "", w26 }, "^")
end
table.insert(GUILD_ROSTER, { "Neuf-Hurlesang", "Membre", 3, 60, "", "", "", "", true, 0, "PRIEST" })
ns:OnGuildMessage("WFOG", P26("Neuf-Hurlesang", w0 .. ":" .. string.rep("0", 21), w0 .. ":1" .. string.rep("0", 41)), "GUILD", "Neuf-Hurlesang")
CLOCK = CLOCK + 30
local neuf = ns:GuildMembers()["Neuf-Hurlesang"]
check("6 créneaux reçus (lundi matin)", neuf and ns.AvailOf(neuf, w0):sub(1, 1) == "1" and ns:GuildAvailability(w0)[1].n == 1)

-- Envoi : ancienne grille (11e et 23e champs, 21 cases) pour les versions précédentes, nouvelle au 26e champ
ns:ToggleAvail(13, w0) -- mercredi matin (nouveau créneau, sans équivalent ancien)
ns:ToggleAvail(16, w0) -- mercredi soirée (= ancienne soirée, case 8)
SENT = {}
ns:GuildBroadcastMe(1); RunTimers()
local body
local parts = {}
for _, m in ipairs(SENT) do
  local kind, b = m[2]:match("^%d+~(%a)~(.*)$")
  if kind == "P" then body = b
  elseif kind == "M" then
    local id, i, n, chunk = b:match("^(%d+)~(%d+)~(%d+)~(.*)$")
    parts[id] = parts[id] or {}; parts[id][tonumber(i)] = chunk
    if tonumber(i) == tonumber(n) then
      local k, bb = table.concat(parts[id], "", 1, tonumber(n)):match("^(%a)~(.*)$")
      if k == "P" then body = bb end
    end
  end
end
local f = body and { strsplit("^", body) } or {}
check("fiche envoyée", body ~= nil)
check("11e champ : semaine en cours en 3 créneaux (soirée du mercredi)", f[11] == string.rep("0", 7) .. "1" .. string.rep("0", 13))
check("23e champ : 3 créneaux", f[23] and f[23]:find(w0 .. ":" .. string.rep("0", 7) .. "1" .. string.rep("0", 13), 1, true) ~= nil)
check("26e champ : 6 créneaux (matin et soirée du mercredi)", f[26] and f[26]:find(w0 .. ":" .. string.rep("0", 12) .. "1001" .. string.rep("0", 26), 1, true) ~= nil)

-- Liste sous la grille : meilleurs créneaux avec les noms, puis chaque membre avec ses créneaux
local res = ns:GuildAvailability(w0)
check("membres disponibles et membres sans créneau", #res.players >= 2 and res[1].who[1] and res[1].who[1].name == "Neuf-Hurlesang")
ns:ShowHub("guild")
local hub = WFOHubFrame
hub.gtab, hub.gEvView, hub.availWeek = "events", "avail", 0
ns:ShowHub("guild")
local list = ns._GuildTabList("avail")
local bestRow, head, meRow, neufRow
for _, d in ipairs(list) do
  if d.title and d.title:find("^Meilleur créneau n°1") then bestRow = d end
  if d.header == "Membres disponibles cette semaine" then head = d end
  if d.title == "Neuf" then neufRow = d end
  if d.title == "Drakotan" then meRow = d end
end
print("  meilleur :", bestRow and bestRow.title, "|", bestRow and bestRow.sub)
print("  membre :", meRow and meRow.sub)
check("meilleur créneau : les noms des membres, pas seulement le nombre", bestRow and bestRow.sub:find("Neuf", 1, true) ~= nil or (bestRow and bestRow.sub:find("Drakotan", 1, true) ~= nil))
check("en-tête « Membres disponibles cette semaine » avec le nombre", head and head.count == #res.players)
check("ligne d'un membre : rôle et créneaux jour par jour", meRow and meRow.sub:find("Mer matin, soirée", 1, true) ~= nil and meRow.right == "2 créneaux")
check("ligne de Neuf : lundi matin, 1 créneau, clic = sa fiche", neufRow and neufRow.sub:find("Lun matin", 1, true) ~= nil and neufRow.right == "1 créneau" and neufRow.onClick ~= nil)
local g = hub.grid
check("grille : 42 cases", g and g.cells[42] ~= nil and g.cells[43] == nil)
check("case du lundi matin : membre avec rôle dans l'infobulle", g.cells[1].names and g.cells[1].names:find("Neuf", 1, true) ~= nil)
if fails > 0 then print("LUA ERROR " .. fails .. " échec(s)") os.exit(1) else print("DISPONIBILITÉS OK") end
