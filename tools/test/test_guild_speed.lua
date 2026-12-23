-- Classement de vitesse des donjons dans la guilde (demandé le 18/12/2026) : tes records partagés dans ta fiche
-- (31e champ), ceux des membres qui ont l'addon lus, un classement par donjon compté de la même façon.
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
CLOCK = 1000
function GetTime() return CLOCK end
local fails = 0
local function check(label, ok, why) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why ~= nil) and (" · " .. tostring(why)) or "")); if not ok then fails = fails + 1 end end
local function clean(t) return (tostring(t or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
ns.InstanceName = function(z) return ({ [1] = "Profondeurs de Rochenoire", [2] = "Hache-tripes" })[z] or ("Donjon " .. z) end

-- 1) Ce que ta fiche partage
local c = ns.ConfortChar()
c.runBest = { [1] = 1925, [2] = 2710, [3] = 30 } -- (30 s : trop court, pas un vrai donjon)
c.runBest_boss = { [2] = 2400 }
check("tes records : par donjon et façon de compter, temps absurdes écartés", ns.RunBestsString() == "1.1925.e,2.2400.b,2.2710.e", ns.RunBestsString())
-- 2) Lecture de ce qu'envoient les autres
local P = ns.ParseRunBests
check("lecture", P("1.1700.e,2.3000.b") and #P("1.1700.e,2.3000.b") == 2 and P("1.1700.e,2.3000.b")[2].mode == "boss")
check("refusé : texte faux ou temps absurde", P("abc") == nil and P("1.10.e") == nil and P("1.99999.e") == nil and P(("9"):rep(1300)) == nil)

-- 3) Une guilde : deux membres avec l'addon
local function msg(name, class, runs)
  local f = { name, class, "Orc", 60, "Spé", "D", "60.0", "80", "", "000000000", string.rep("0", 21), "", time(), "3.10.4", "", "", "",
    "", "", "", "", "", "", "2", "", "", "", "", "", "", runs }
  return "1~P~" .. table.concat(f, "^")
end
for _, m in ipairs({ { "Orizine-Hurlesang", "MAGE", "1.1700.e,2.2900.e" }, { "Akka-Hurlesang", "WARRIOR", "1.2100.e,2.2000.b" } }) do
  table.insert(GUILD_ROSTER, { m[1], "Membre", 3, 60, "", "", "", "", true, 0, m[2] })
  ns:OnGuildMessage("WFOG", msg(m[1], m[2], m[3]), "GUILD", m[1]); CLOCK = CLOCK + 30
end
ns:UpdateMyRecord()
local R = ns:DungeonRanking("entry")
local brd = R[2]
check("deux donjons classés, par nom", #R == 2 and brd.name == "Profondeurs de Rochenoire" and R[1].name == "Hache-tripes")
local function names(d) local t = {}; for _, x in ipairs(d.list) do t[#t + 1] = ns.FirstName(x.name) .. "=" .. x.s end return table.concat(t, " ") end
check("Rochenoire : Orizine, toi, Akka", names(brd) == "Orizine=1700 Drakotan=1925 Akka=2100", names(brd))
check("toi reconnu", brd.list[2].me and not brd.list[1].me)
check("Hache-tripes compté dès l'entrée : le temps d'Akka au premier boss n'y est pas", names(R[1]) == "Drakotan=2710 Orizine=2900", names(R[2]))
check("compté au premier boss : un autre classement", names(ns:DungeonRanking("boss")[1]) == "Akka=2000 Drakotan=2400", names(ns:DungeonRanking("boss")[1]))

-- 4) La page
ns:ShowHub("g:speed"); RunTimers()
local rows = {}
for _, r in ipairs(WFOHubFrame.rows) do if r._shown and not r.isHead then rows[#rows + 1] = { name = clean(r.name._text), sub = clean(r.sub._text), right = clean(r.right._text), right2 = clean(r.right2._text) } end end
local b = rows[2]
check("page : un donjon par ligne, podium et record", b and b.name == "Profondeurs de Rochenoire" and b.sub:find("1. Orizine 28:20", 1, true) and b.right == "28:20", b and (b.sub .. " | " .. b.right))
check("page : ta place", b and b.right2 == "Toi : 32:05 (2e / 3)", b and b.right2)
local hub = WFOHubFrame
check("menu : dans « Classements »", hub.navButtons["g:speed"].bar:IsShown() and clean(hub.pageTitle._text):find("Vitesse des donjons", 1, true) ~= nil, clean(hub.pageTitle._text))
do
  local at, free, dup = nil, 0, false
  for i, d in ipairs(hub.list) do if d.header == "Record à prendre" then at = i elseif at and tostring(d.key):find("^speed:") then free = free + 1; dup = dup or d.title == "Profondeurs de Rochenoire" end end
  check("donjons sans temps : proposés, sans ceux déjà classés (" .. free .. ")", at and free > 0 and not dup and hub.list[at].count == free, free)
end
print(fails == 0 and "OK" or "")
if fails > 0 then error(fails .. " échec(s)") end
