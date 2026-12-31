-- Compte rendu de soirée de raid (CompteRendu.lua) : boss vaincus et ratés avec l'heure, butin épique reçu et par qui,
-- présence de chacun, inscrits pas vus, texte à coller, page « Comptes rendus ». Coupé au départ : rien n'est noté.
dofile("tools/test/test_drakotan.lua")
local fails = 0
local function check(label, ok, extra) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and extra ~= nil) and (" : " .. tostring(extra)) or "")); if not ok then fails = fails + 1 end end
FireEvent("PLAYER_LOGIN"); RunTimers(); RunTimers()
local SAID = 0
local realSend = SendChatMessage; SendChatMessage = function(...) SAID = SAID + 1 end
local NOW = 1798660800 + 20 * 3600 -- (un soir, 20 h)
local realTime = time
time = function(t) if t then return realTime(t) end return NOW end
local R = ns._RaidReport
check("le module est chargé", R ~= nil and R.tools ~= nil and R.list ~= nil)
check("le réglage existe, coupé au départ", ns.ConfortRow("raidReport") ~= nil and ns:Confort("raidReport") == false)

-- Le raid : toi, deux membres de la guilde, un invité
local me1, me2 = UnitName("player")
local meName = (me2 and me2 ~= "") and (me1 .. " " .. me2) or me1
local UNIT = { raid1 = { me1, me2, "HUNTER" }, raid2 = { "Thrallia", nil, "SHAMAN" }, raid3 = { "Invité", "Dailleurs", "MAGE" } }
local rU, rN, rC = UnitExists, UnitName, UnitClass
UnitExists = function(u) if UNIT[u] ~= nil then return true end if tostring(u):find("^raid") then return false end return rU(u) end
UnitName = function(u) local x = UNIT[u]; if x then return x[1], x[2] end return rN(u) end
UnitClass = function(u) local x = UNIT[u]; if x then return x[3], x[3] end return rC(u) end
local RAID, INSIDE, ZONE = true, true, "Cœur du Magma"
IsInRaid = function() return RAID end
IsInInstance = function() return INSIDE, INSIDE and "raid" or "none" end
GetInstanceInfo = function() return ZONE end
C_Item = C_Item or {}
local QUAL = { [16800] = 4, [17182] = 5, [11370] = 2 }
C_Item.GetItemQualityByID = function(id) return QUAL[id] end
LOOT_ITEM = "%s reçoit le butin : %s."; LOOT_ITEM_MULTIPLE = "%s reçoit le butin : %sx%d."
local function link(id, name, hex) return "|cff" .. hex .. "|Hitem:" .. id .. "::::::::60:::::|h[" .. name .. "]|h|r" end
local function nightsOf() return ns:GuildDB().nights or {} end

-- 1) Coupé : rien n'est noté
FireEvent("ENCOUNTER_START", 663, "Lucifron", 9, 40)
FireEvent("ENCOUNTER_END", 663, "Lucifron", 9, 40, 1)
FireEvent("CHAT_MSG_LOOT", "Thrallia reçoit le butin : " .. link(16800, "Bottes d'arcaniste", "a335ee") .. ".", "Thrallia")
check("coupé : rien n'est noté", #nightsOf() == 0 and not R.any())
ns:SetConfort("raidReport", true); RunTimers()

-- 2) Hors raid (donjon à cinq, ou groupe de raid dehors) : rien
RAID = false; FireEvent("ENCOUNTER_END", 1, "Un boss de donjon", 1, 5, 1); RAID = true
INSIDE = false; FireEvent("ENCOUNTER_END", 2, "Un boss dehors", 9, 40, 1); INSIDE = true
check("hors raid : rien", not R.any())

-- 2 bis) Un combat sans numéro : aucune erreur (le jeu peut le taire)
FireEvent("ENCOUNTER_END", nil, "Inconnu", 9, 40, 1)
check("fin de combat sans numéro : le combat est noté", R.nights()[1] and #R.nights()[1].tries == 1 and R.nights()[1].tries[1].a == "Inconnu", #R.nights())
ns:GuildDB().nights = nil
-- (un objet épique avant le premier boss, pour un nom de famille à trait d'union)
UNIT.raid4 = { "Anya", "Bois-Clair", "MAGE" }
FireEvent("CHAT_MSG_LOOT", "Anya Bois-Clair reçoit le butin : " .. link(16800, "Bottes d'arcaniste", "a335ee") .. ".", "Anya")
check("butin avant le premier boss : le nom entier, sans combat compté", R.nights()[1] and R.nights()[1].loot[1].w == "Anya Bois-Clair" and R.nights()[1].who["Anya Bois-Clair"].n == 0, R.nights()[1] and R.nights()[1].loot[1] and R.nights()[1].loot[1].w)
UNIT.raid4 = nil
ns:GuildDB().nights = nil

-- 3) Une soirée : Lucifron vaincu, Magmadar raté puis vaincu, Ragnaros raté deux fois
FireEvent("ENCOUNTER_START", 663, "Lucifron", 9, 40); NOW = NOW + 134
FireEvent("ENCOUNTER_END", 663, "Lucifron", 9, 40, 1)
FireEvent("ENCOUNTER_END", 663, "Lucifron", 9, 40, 1) -- (dit deux fois : compté une fois)
NOW = NOW + 30
FireEvent("CHAT_MSG_LOOT", "Thrallia reçoit le butin : " .. link(16800, "Bottes d'arcaniste", "a335ee") .. ".", "Thrallia")
FireEvent("CHAT_MSG_LOOT", "Vous recevez le butin : " .. link(17182, "Sulfuras", "ff8000") .. ".", "")
FireEvent("CHAT_MSG_LOOT", "Invité reçoit le butin : " .. link(11370, "Minerai de sombrefer", "1eff00") .. "x4.", "Invité") -- (pas épique)
FireEvent("CHAT_MSG_LOOT", "Thrallia a choisi Besoin pour : " .. link(16800, "Bottes d'arcaniste", "a335ee"), "Thrallia") -- (un jet, pas un objet reçu)
NOW = NOW + 600
UNIT.raid3 = nil -- (l'invité s'en va)
FireEvent("ENCOUNTER_START", 664, "Magmadar", 9, 40); NOW = NOW + 90
FireEvent("ENCOUNTER_END", 664, "Magmadar", 9, 40, 0); NOW = NOW + 300
FireEvent("ENCOUNTER_START", 664, "Magmadar", 9, 40); NOW = NOW + 182
FireEvent("ENCOUNTER_END", 664, "Magmadar", 9, 40, 1); NOW = NOW + 1200
FireEvent("ENCOUNTER_START", 672, "Ragnaros", 9, 40); NOW = NOW + 200
FireEvent("ENCOUNTER_END", 672, "Ragnaros", 9, 40, 0); NOW = NOW + 300
FireEvent("ENCOUNTER_END", 672, "Ragnaros", 9, 40, 0) -- (sans le début : pas de durée)
local l = R.nights()
local n = l[1]
do -- (nom de famille avec un trait d'union : jamais coupé comme un royaume)
  n.who["Anya Bois-Clair"] = { c = "MAGE", n = 1 }
  NOW = NOW + 1; local k = #n.loot
  FireEvent("CHAT_MSG_LOOT", "Anya Bois-Clair reçoit le butin : " .. link(16800, "Bottes d'arcaniste", "a335ee") .. ".", "Anya")
  check("butin d'un joueur au nom composé : son nom entier", n.loot[k + 1] and n.loot[k + 1].w == "Anya Bois-Clair", n.loot[k + 1] and n.loot[k + 1].w)
  n.loot[k + 1] = nil; n.who["Anya Bois-Clair"] = nil
end
check("une soirée, dans le bon raid", #l == 1 and n.zone == "Cœur du Magma", #l)
local bs, kills, wipes = R.bosses(n)
check("trois boss, deux vaincus, trois essais ratés", #bs == 3 and kills == 2 and wipes == 3, #bs .. "/" .. kills .. "/" .. wipes)
check("Lucifron : vaincu en 2 min 14, du premier coup", bs[1].a == "Lucifron" and bs[1].ok and bs[1].d == 134 and bs[1].fails == 0 and bs[1].tries == 1, bs[1].d)
check("Magmadar : vaincu après un essai raté", bs[2].ok and bs[2].fails == 1 and bs[2].d == 182, bs[2].fails)
check("Ragnaros : pas vaincu, deux essais", not bs[3].ok and bs[3].tries == 2)
check("butin : les deux épiques, pas le reste ni le jet de dés", #n.loot == 2 and n.loot[1].i == 16800 and n.loot[2].i == 17182, #n.loot)
check("… reçus par qui, et sur quel boss", n.loot[1].w == "Thrallia" and n.loot[2].w == meName and n.loot[1].b == "Lucifron", n.loot[2].w)
check("… le nom et le lien de l'objet gardés", n.loot[1].name == "Bottes d'arcaniste" and n.loot[1].l == link(16800, "Bottes d'arcaniste", "a335ee"), n.loot[1].l)
local who, total = R.people(n)
local by = {}; for _, p in ipairs(who) do by[p.name] = p end
check("présence : trois joueurs, cinq combats", #who == 3 and total == 5, #who .. "/" .. total)
check("… toi et Thrallia à tous les combats", by[meName] and by[meName].all and by["Thrallia"].all and by["Thrallia"].c == "SHAMAN", by[meName] and by[meName].n)
check("… l'invité à un seul", by["Invité Dailleurs"] and by["Invité Dailleurs"].n == 1 and not by["Invité Dailleurs"].all, by["Invité Dailleurs"] and by["Invité Dailleurs"].n)
check("… les plus présents d'abord", who[#who].name == "Invité Dailleurs")

-- 4) Le prénom seul du message du jeu retrouve le joueur du raid
UNIT.raid3 = { "Invité", "Dailleurs", "MAGE" }
NOW = NOW + 400
FireEvent("ENCOUNTER_END", 672, "Ragnaros", 9, 40, 0)
FireEvent("CHAT_MSG_LOOT", "Invité-Royaume reçoit le butin : " .. link(16800, "Bottes d'arcaniste", "a335ee") .. ".", "Invité-Royaume")
check("prénom seul : rattaché au joueur du raid", n.loot[3] and n.loot[3].w == "Invité Dailleurs", n.loot[3] and n.loot[3].w)
check("… plus de boss vaincu depuis dix minutes : sans boss", n.loot[3].b == nil)

-- 5) La sortie de guilde de ce soir-là : les inscrits pas vus
ns:GuildCreateEvent("MC samedi 21h Sur Discord")
local d = ns:GuildDB(); local id, e = next(d.events)
e.date = n.t0 + 600
local meKey = ns.GuildMe()
local others = {}; for name in pairs(ns:GuildRoster()) do if name ~= meKey and ns.ShortName(name) ~= "Thrallia" then others[#others + 1] = name end end table.sort(others)
local ghost = others[1]
e.signups = { [meKey] = { st = "Y", char = meKey, t = 1 }, [ghost] = { st = "Y", char = ghost, t = 1 }, [others[2]] = { st = "N", char = others[2], t = 1 } }
local ev, missing = R.outing(n)
check("sortie de guilde retrouvée", ev == e)
check("un inscrit pas vu, pas celui qui a dit non ni toi", #missing == 1 and missing[1].key == ghost, #missing)
e.date = n.t0 + 8 * 3600; check("sortie d'un autre soir : pas rapprochée", R.outing(n) == nil); e.date = n.t0 + 600

-- 6) Le texte à coller
local txt = R.text(n)
check("texte : le raid et le jour", txt:find("**Cœur du Magma**", 1, true) ~= nil, txt)
check("texte : les boss", txt:find("**Boss** : 2 vaincus, 4 essais ratés", 1, true) and txt:find("Lucifron (2 min 14)", 1, true) and txt:find("Magmadar (3 min 02, après 1 essai raté)", 1, true)
  and txt:find("- Non vaincu : Ragnaros (3 essais)", 1, true), txt)
check("texte : le butin", txt:find("- Bottes d'arcaniste : Thrallia", 1, true) and txt:find("- Sulfuras : " .. meName, 1, true), txt)
check("texte : la présence", txt:find("**Présence** : 3 joueurs", 1, true) and txt:find("En partie : Invité Dailleurs (2/6)", 1, true) and txt:find("Inscrits, pas vus : " .. ns.ShortName(ghost), 1, true), txt)
check("texte : pas de couleur ni de lien du jeu", not txt:find("|c", 1, true) and not txt:find("|H", 1, true))

-- 7) Un autre raid, ou plus de quatre heures après : une autre soirée
NOW = NOW + 5 * 3600
FireEvent("ENCOUNTER_END", 663, "Lucifron", 9, 40, 1)
check("plus de quatre heures après : une nouvelle soirée", #R.nights() == 2)
ZONE = "Repaire de l'Aile noire"
FireEvent("ENCOUNTER_END", 610, "Tranchetripes", 9, 40, 1)
check("un autre raid : une autre soirée, la plus récente d'abord", #R.nights() == 3 and R.nights()[1].zone == "Repaire de l'Aile noire")
-- (une soirée ouverte par un début de combat sans suite n'est pas montrée)
NOW = NOW + 5 * 3600; FireEvent("ENCOUNTER_START", 611, "Vaelastrasz", 9, 40)
check("combat commencé sans fin : pas encore une soirée", #R.nights() == 3)

-- 8) La page
ns:ShowHub("g:report")
for _ = 1, 10 do if #TIMERS == 0 then break end RunTimers() end
local hub = WFOHubFrame
local heads, rows = {}, {}
for _, r in ipairs(hub.rows or {}) do
  if r._shown and r.data then
    if r.data.header then heads[#heads + 1] = r.data.header else rows[#rows + 1] = r.data end
  end
end
check("page : ouverte sur les comptes rendus", hub.gtab == "events" and hub.gEvView == "report" and ns._GuildPageKey() == "g:report", tostring(hub.gEvView))
check("page : titre", tostring(hub.pageTitle._text):find("Comptes rendus", 1, true) ~= nil, hub.pageTitle._text)
check("page : boss et présence de la dernière soirée", table.concat(heads, " / ") == "Boss / Présence" and #rows >= 2, table.concat(heads, " / "))
-- (la première soirée, choisie)
local first
for _, x in ipairs(R.nights()) do if x == n then first = x end end
check("la première soirée est encore là", first ~= nil)
if first then
  hub.gReportId = first.t0
  local list = R.list()
  local hs = {}
  for _, x in ipairs(list) do if x.header then hs[#hs + 1] = x.header .. "=" .. tostring(x.count) end end
  check("soirée choisie : boss, butin, présence", table.concat(hs, " / ") == "Boss=2 / 3 / Butin=3 / Présence=3", table.concat(hs, " / "))
  local item
  for _, x in ipairs(list) do if x.id == 17182 then item = x end end
  check("ligne d'objet : qui l'a reçu", item and item.sub:find(meName, 1, true) ~= nil and item.link ~= nil, item and item.sub)
  -- 9) Effacer
  check("effacer une soirée", R.forget(first) and (function() for _, x in ipairs(R.nights()) do if x == first then return false end end return true end)())
end
for i = 1, 14 do NOW = NOW + 5 * 3600; FireEvent("ENCOUNTER_END", 611, "Vaelastrasz", 9, 40, 1) end
check("douze soirées gardées au plus", #nightsOf() == 12, #nightsOf())
-- 10) En anglais
ns.LANG = "en"
local en = R.text(R.nights()[1])
check("en anglais", en:find("**Bosses** : 1 defeated", 1, true) ~= nil and en:find("**Attendance**", 1, true) ~= nil, en)
ns.LANG = "fr"
check("rien n'a été envoyé dans la discussion", SAID == 0, SAID)
print(fails == 0 and "COMPTE RENDU DE RAID : OK" or (fails .. " échec(s)"))
if fails > 0 then error(fails .. " échec(s)") end
