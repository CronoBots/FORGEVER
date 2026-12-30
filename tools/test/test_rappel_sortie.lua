-- Rappel avant une sortie de guilde (RappelSortie.lua) : un quart d'heure avant une sortie où tu as répondu « Je viens »
-- ou « Peut-être », un mot à l'écran et un son, une seule fois ; rien si le réglage est coupé (comme au départ).
dofile("tools/test/test_drakotan.lua")
local fails = 0
local function check(label, ok, extra) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and extra ~= nil) and (" : " .. tostring(extra)) or "")); if not ok then fails = fails + 1 end end
FireEvent("PLAYER_LOGIN"); RunTimers(); RunTimers()
local notes = {}; ns.Notice = function(t) notes[#notes + 1] = ns.Tr(t) end
local RING = 0
SOUNDKIT = SOUNDKIT or {}; SOUNDKIT.RAID_WARNING = 8959
PlaySound = function(id) if id == 8959 then RING = RING + 1 end end
local R = ns._EventRemind
check("le module est chargé", R ~= nil)
check("le réglage existe, coupé au départ", ns.ConfortRow("guildEventRemind") ~= nil and ns:Confort("guildEventRemind") == false)
ns:GuildCreateEvent("MC samedi 21h Sur Discord")
notes = {}
local d = ns:GuildDB(); local id, e = next(d.events)
local me = ns.GuildMe()
e.date = time() + 14 * 60
e.signups = { [me] = { st = "Y", role = "D", char = me, t = 1 } }
-- 1) Coupé : rien
check("coupé : aucun rappel", R.check() == 0 and #notes == 0 and RING == 0)
ns:SetConfort("guildEventRemind", true)
-- 2) Dans le quart d'heure : un mot et un son, une seule fois
check("un rappel", R.check() == 1 and #notes == 1 and RING == 1, #notes)
check("… avec le raid et le temps qui reste", notes[1]:find(e.raid, 1, true) and notes[1]:find("14 min"), notes[1])
check("… une seule fois", R.check() == 0 and #notes == 1 and RING == 1, #notes)
-- 3) Déplacée par un officier : rappelée de nouveau à sa nouvelle heure
e.date = time() + 3600; check("déplacée à dans une heure : pas encore", R.check() == 0)
e.date = time() + 10 * 60; check("… puis rappelée à sa nouvelle heure", R.check() == 1 and notes[2]:find("10 min"), notes[2])
-- 4) Trop tôt, déjà commencée, annulée, « Non », sans réponse : rien
local function again(date, st, cancel)
  ns.ConfortChar().eventTold = {}
  e.date, e.cancel = date, cancel
  e.signups = st and { [me] = { st = st, role = "D", char = me, t = 1 } } or {}
  return R.check()
end
check("plus d'un quart d'heure avant : rien", again(time() + 16 * 60, "Y") == 0)
check("déjà commencée : rien", again(time() - 60, "Y") == 0)
check("annulée : rien", again(time() + 5 * 60, "Y", true) == 0)
check("tu as répondu non : rien", again(time() + 5 * 60, "N") == 0)
check("pas de réponse : rien", again(time() + 5 * 60, nil) == 0)
-- 5) « Peut-être » : rappelé, et le mot le dit
notes = {}
check("peut-être : rappelé", again(time() + 5 * 60, "M") == 1 and notes[1]:find("Peut%-être"), notes[1])
-- 6) Dans la dernière minute : « c'est l'heure »
notes = {}
check("dernière minute : c'est l'heure", again(time() + 40, "Y") == 1 and notes[1]:find("c'est l'heure"), notes[1])
-- 7) Deux sorties dans le quart d'heure : deux mots, un seul son, la plus proche d'abord
ns:GuildCreateEvent("BWL dimanche 21h")
local e2
for k, v in pairs(d.events) do if k ~= id then e2 = v end end
e2.date = time() + 4 * 60; e2.signups = { [me] = { st = "Y", role = "D", char = me, t = 1 } }
notes = {}; RING = 0
check("deux sorties : deux mots, un son", again(time() + 9 * 60, "Y") == 2 and #notes == 2 and RING == 1, #notes .. " / " .. RING)
check("… la plus proche d'abord", notes[1]:find("4 min") and notes[2]:find("9 min"), notes[1])
-- 8) Les vieux rappels s'oublient
ns.ConfortChar().eventTold = { vieux = time() - 2 * 86400, recent = time() - 60 }
R.check()
check("un rappel de plus d'un jour est oublié", ns.ConfortChar().eventTold.vieux == nil and ns.ConfortChar().eventTold.recent ~= nil)
-- 9) En anglais
ns.LANG = "en"; notes = {}
again(time() + 5 * 60, "Y")
check("en anglais", table.concat(notes, " | "):find("starting in 5 min") ~= nil, table.concat(notes, " | "))
ns.LANG = "fr"
print(fails == 0 and "RAPPEL DE SORTIE : OK" or (fails .. " échec(s)"))
if fails > 0 then error(fails .. " échec(s)") end
