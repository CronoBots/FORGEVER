-- Réservations de butin en raid : choisir, rendre, échanger avec la guilde, fermer à l'heure, dire à qui l'objet revient
dofile("tools/test/test_drakotan.lua")
local fails = 0
local function check(label, ok, extra) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and extra ~= nil) and (" : " .. tostring(extra)) or "")); if not ok then fails = fails + 1 end end
FireEvent("PLAYER_LOGIN"); RunTimers(); RunTimers()
for _, k in ipairs({ "raidReserve" }) do ns:SetConfort(k, true) end; RunTimers() -- (nouveautés, coupées au départ)
local T = GetTime(); GetTime = function() return T end
local notes = {}; local realNotice = ns.Notice; ns.Notice = function(t) notes[#notes + 1] = ns.Tr(t) end
local sent = {}; local realSend = ns._guildSend; ns._guildSend = function(k, p) sent[#sent + 1] = k .. "~" .. p; return realSend(k, p) end
ns:GuildCreateEvent("MC samedi 21h Sur Discord")
local d = ns:GuildDB(); local id, e = next(d.events)
e.date = time() + 5 * 3600
local me = ns.GuildMe()
local others = {}; for n in pairs(ns:GuildRoster()) do if n ~= me then others[#others + 1] = n end end table.sort(others)
local ana, bob = others[1], others[2]
e.signups = { [me] = { st = "Y", role = "D", char = me, t = 1 }, [ana] = { st = "Y", role = "H", char = ana, t = 1 } }

local r = ns.ResRaid(e)
check("raid reconnu, butin connu", r and r.zid == 2717)
check("sortie libre : pas de réservation", ns.ResRaid({ raid = "Sortie libre" }) == nil)
local boss, items = nil, {}
for _, g in ipairs(ns:InstanceContent(2717)) do if g.kind == "boss" then for _, x in ipairs(g.items) do items[#items + 1] = x.d.id end end end
table.sort(items)
local A, B, C, D4 = items[1], items[2], items[3], items[4]
check("deux réservations par défaut", ns.ResLimit(e) == 2)
check("réserver", ns:ReserveLoot(id, A) and ns.Reservations(e)[A][1] == me)
check("envoyé à la guilde", sent[#sent]:find("^B~" .. id .. "%^" .. A .. "%^%d+$") ~= nil, sent[#sent])
ns:ReserveLoot(id, B)
check("une troisième : refusée avec un mot", ns:ReserveLoot(id, C) == false and notes[#notes]:find("2") ~= nil, notes[#notes])
check("rendre", ns:ReserveLoot(id, A) and ns.Reservations(e)[A] == nil and ns.Reservations(e)[B] ~= nil)
C_Item.DoesItemExistByID = function(i) return i == 18262 end
check("un objet inconnu du jeu : refusé", ns:ReserveLoot(id, 19019999) == false)
check("une recette réservée par son lien", ns:ReserveLoot(id, 18262) and ns.Reservations(e)[18262][1] == me)
local rec; for _, x in ipairs(ns._RaidRes.list()) do if x.id == 18262 then rec = x end end
check("elle a sa ligne", rec ~= nil); ns:ReserveLoot(id, 18262)

-- Reçu des autres
local function from(who, t, l) return ns:OnGuildMessage("WFOGUILD", "", "GUILD", who) end
local function recv(who, l, t) ns:GuildReserveMessage(d, who, id .. "^" .. l .. "^" .. t) end
recv(ana, B .. "," .. C, time())
check("celles d'un membre", #ns.Reservations(e)[B] == 2 and ns.Reservations(e)[C][1] == ana)
recv(ana, A .. "", time() - 100)
check("une plus ancienne n'écrase rien", ns.Reservations(e)[A] == nil)
recv(ana, "x;1", time() + 1); recv(ana, A .. "", time() + 5000)
check("texte abîmé ou heure impossible : ignoré", ns.Reservations(e)[A] == nil)
recv(bob, A .. "," .. B .. "," .. C .. "," .. D4, time())
check("au plus la limite, même si on en reçoit plus", ns.Reservations(e)[A][1] == bob and ns.Reservations(e)[C][2] == nil and ns.Reservations(e)[D4] == nil)
recv(bob, "", time() + 2); check("tout rendre", ns.Reservations(e)[A] == nil)
ns:SetReserveLimit(id, 1)
check("limite à une : la première de chacun", ns.ResLimit(e) == 1 and ns.Reservations(e)[C] == nil and ns.Reservations(e)[B] ~= nil)
check("limite envoyée avec la sortie", sent[#sent]:find("^E~") and sent[#sent]:find("%^1$") and true, sent[#sent])
check("une seule permise : la nouvelle remplace l'ancienne", ns:ReserveLoot(id, C) and #ns.Reservations(e)[C] == 1 and #ns.Reservations(e)[B] == 1)
ns:SetReserveLimit(id, 0); check("aucune : fermé", ns.ResClosed(e) and ns:ReserveLoot(id, A) == false)
ns:SetReserveLimit(id, 2)
-- La limite revient d'un autre officier, et une vieille version n'en dit rien
local enc = ns._encodeEvent(e); check("sortie encodée en huit champs", select(2, enc:gsub("%^", "")) == 7, enc)

-- La page
ns:ShowHub("guild"); local hub = WFOHubFrame
hub.gtab, hub.gEvView = "events", "list"; ns:ShowHub("guild")
local function btn(t) for _, b in ipairs(hub.toolButtons) do if b:IsShown() and b.text._text == t then return b end end end
check("bouton « Réserver du butin »", btn("Réserver du butin") ~= nil)
local function rows() local t = {}; for _, x in ipairs(hub.rows) do if x:IsShown() and x.data then t[#t + 1] = x.data end end return t end
check("la ligne de la sortie compte les réservations", rows()[1].sub:find("2 réservations de butin", 1, true) ~= nil, rows()[1].sub)
btn("Réserver du butin"):GetScript("OnClick")(btn("Réserver du butin")); RunTimers()
check("page ouverte, titre de la sortie", hub.gEvView == "res" and hub.pageTitle._text:find("^MC · ") ~= nil, hub.pageTitle._text)
check("tuiles : la tienne sur deux", ns._HeroFrame.title._text == "Tes réservations : 1 / 2", ns._HeroFrame.title._text)
local list = ns._RaidRes.list()
check("tes réservations d'abord", list[1].header == "Tes réservations" and list[2].id == C)
local n1 = #list; hub.gResAll = true; local all = ns._RaidRes.list()
check("« Pour moi » : moins d'objets que tout le raid", #all > n1, #all .. "/" .. n1)
local rowB; for _, x in ipairs(all) do if x.id == B then rowB = x end end
check("le nom de qui a réservé", rowB and rowB.sub:find(ns.ShortName(ana), 1, true) ~= nil, rowB and rowB.sub)
rowB.onClick(); check("un clic réserve", #ns.Reservations(e)[B] == 2)
hub.gResView = "who"; local who = ns._RaidRes.list()
check("par membre : qui a réservé, puis les autres", who[1].header == "Ont réservé" and who[1].count == 2, who[1].header .. who[1].count)
hub.gResView = "items"

-- En raid : l'infobulle, le cadavre, le jet
check("avant la soirée : l'objet dit pour quelle sortie", select(3, ns.ReservedBy(B)) == false)
local inRaid = false
local realInfo = GetInstanceInfo
GetInstanceInfo = function() if inRaid then return "Cœur du Magma", "raid", 9, "", 40, 0, false, 409 end return realInfo() end
e.date = time() + 3600; inRaid = true; ns._ResLive()
local l, _, playing = ns.ReservedBy(B)
check("pendant le raid : c'est la sortie qui se joue", playing and #l == 2)
local function link(i) return "|cffa335ee|Hitem:" .. i .. "::::::::60:::::|h[Objet " .. i .. "]|h|r" end
local lines = {}
local tip = { AddLine = function(_, t) lines[#lines + 1] = t end, AddDoubleLine = function(_, a, b) lines[#lines + 1] = a .. " / " .. b end }
for _, fn in ipairs(ns.TOOLTIP_EXTRA) do pcall(fn, tip, B, link(B), function() end) end
local txt = table.concat(lines, "\n")
check("infobulle : réservé par toi et lui", txt:find("Réservé par", 1, true) and txt:find("toi", 1, true) and txt:find(ns.ShortName(ana), 1, true) and true, txt)
check("le jet : la phrase", (ns.ReservedRoll(link(B)) or ""):find("Besoin conseillé") ~= nil, ns.ReservedRoll(link(B)))
check("rien pour un objet libre", ns.ReservedRoll(link(D4)) == nil)
GetNumLootItems = function() return 2 end
GetLootSlotLink = function(i) return i == 1 and link(B) or link(D4) end
notes = {}; FireEvent("LOOT_OPENED"); FireEvent("LOOT_OPENED")
check("cadavre ouvert : un mot, une seule fois", #notes == 1 and notes[1]:find("Objet " .. B, 1, true) ~= nil, table.concat(notes, "|"))
inRaid = false; T = T + 60; ns._ResLive()
-- Fermées à l'heure
e.date = time() - 60; hub.gResView = "items"
check("à l'heure du raid : fermées", ns.ResClosed(e) and ns:ReserveLoot(id, A) == false)
recv(ana, A .. "", time()); check("notée après l'heure : refusée", ns.Reservations(e)[A] == nil)
list = ns._RaidRes.list(); check("la page reste lisible, sans clic", list[2] and list[2].onClick == nil)
-- Redites à l'arrivée d'un membre
sent = {}; ns:GuildReserveResend(d); check("redites à un arrivant pendant la soirée", #sent == 1 and sent[1]:find("^B~") ~= nil, #sent)
-- Réglage coupé
ns:SetConfort("raidReserve", false); check("réglage coupé : rien à l'infobulle", ns.ReservedBy(B) == nil)
print(fails == 0 and "OK     réservations de butin" or ("ÉCHEC  " .. fails))
