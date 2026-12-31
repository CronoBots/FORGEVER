-- Records pour rire (RecordsPourRire.lua) : les compteurs du jeu (chutes, noyades, pierre de foyer…) partagés dans la
-- fiche de guilde, le classement de chacun, le titre du premier, la page. Coupé au départ : rien n'est lu ni partagé.
dofile("tools/test/test_drakotan.lua")
local fails = 0
local function check(label, ok, extra) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and extra ~= nil) and (" : " .. tostring(extra)) or "")); if not ok then fails = fails + 1 end end
FireEvent("PLAYER_LOGIN"); RunTimers(); RunTimers()
local FUN = ns.FUN_RECORDS
check("le module est chargé", FUN ~= nil and ns.FunShare ~= nil and ns.FunRanking ~= nil)
check("le réglage existe, coupé au départ", ns.ConfortRow("funRecords") ~= nil and ns:Confort("funRecords") == false)

-- 1) Les compteurs : ceux de la table du jeu (Forever, build 1.60.1.71619), sans doublon, chacun avec titre, nom, icône
local KNOWN = { [114] = 1, [112] = 1, [115] = 1, [113] = 1, [594] = 1, [60] = 1, [353] = 1, [349] = 1, [2277] = 1, [1042] = 1, [1066] = 1, [1047] = 1,
  [108] = 1, [1456] = 1, [347] = 1, [346] = 1, [344] = 1, [320] = 1, [1149] = 1, [94] = 1 }
local seen, bad = {}, {}
for i, f in ipairs(FUN) do
  if not KNOWN[f.id] or seen[f.id] then bad[#bad + 1] = "id " .. tostring(f.id) end
  seen[f.id] = true
  if not (f.title and f.title[1] ~= "" and f.title[2] ~= "" and f.name and f.name[1] ~= "" and f.name[2] ~= "") then bad[#bad + 1] = "textes " .. i end
  if not (f.item or f.spell or f.icon) then bad[#bad + 1] = "icône " .. i end
end
check("vingt compteurs du jeu, complets", #FUN == 20 and #bad == 0, table.concat(bad, ", "))
check("les quatre premiers gardent leur place (ordre des valeurs partagées)", FUN[1].id == 114 and FUN[2].id == 112 and FUN[3].id == 115 and FUN[4].id == 113)

-- 2) Lecture : le texte du jeu (« 1 234 », espace fine du client français, « -- »)
local STAT = { [114] = "12", [112] = "1\226\128\175234", [115] = "--", [353] = 87, [60] = "45", [1042] = "3" }
GetStatistic = function(id) return STAT[id] or "--" end
local NAMES = { [114] = "Morts des suites d’une chute" }
local realInfo = GetAchievementInfo
GetAchievementInfo = function(id) if NAMES[id] then return id, NAMES[id] end return id, nil end
local F = ns._FunRecords
check("valeur simple", F.value(114) == 12)
check("séparateur de milliers retiré", F.value(112) == 1234, F.value(112))
check("« -- » : zéro", F.value(115) == 0)
check("nombre donné tel quel", F.value(353) == 87)
check("nom : celui du jeu", F.label(FUN[1]) == "Morts des suites d’une chute")
check("nom : le nôtre quand le jeu n'en donne pas", F.label(FUN[2]) == "Morts par noyade", F.label(FUN[2]))

-- 3) Coupé : rien ne part ; allumé : les valeurs dans l'ordre
check("coupé : rien n'est partagé", ns.FunShare() == "")
ns:SetConfort("funRecords", true); RunTimers()
local s = ns.FunShare()
check("allumé : vingt valeurs, dans l'ordre", s:match("^12%.1234%.0%.0%.0%.45%.87%.") ~= nil and select(2, s:gsub("%.", "")) == 19, s)
local back = ns.ParseFunShare(s)
check("relu tel quel", back and #back == 20 and back[2] == 1234 and back[7] == 87)
check("texte douteux : refusé", ns.ParseFunShare("12.a.3") == nil and ns.ParseFunShare("") == nil and ns.ParseFunShare(nil) == nil and ns.ParseFunShare("12345678.1") == nil
  and ns.ParseFunShare(string.rep("1.", 300)) == nil)
check("plus de valeurs que prévu (version suivante) : lues quand même", #(ns.ParseFunShare(s .. ".5.6") or {}) == 22)

-- 4) La fiche de guilde porte le champ, et se relit chez un autre membre
ns:UpdateMyRecord()
local me = ns.GuildMe()
local rec = ns:MyChars()[me]
check("ta fiche porte tes compteurs", rec and rec.fun == s, rec and rec.fun)
-- (encodage et décodage : le 33e champ, à la suite des hauts faits)
local C = ns._GuildRecordCodec
local wire = C.encode(me, rec)
local fields = { strsplit("^", wire) }
check("fiche envoyée : 33 champs, les compteurs au dernier", #fields == 33 and fields[33] == s, #fields)
local nameBack, recBack = C.decode(wire)
check("fiche reçue : compteurs relus", nameBack ~= nil and recBack and recBack.fun == s, recBack and tostring(recBack.fun))
fields[33] = "12.<script>.3"
local _, recBad = C.decode(table.concat(fields, "^"))
check("fiche reçue avec un champ douteux : compteurs ignorés, le reste gardé", recBad and recBad.fun == nil and recBad.class == recBack.class)
fields[33] = nil
local _, recOld = C.decode(table.concat(fields, "^"))
check("fiche d'une version précédente (32 champs) : lue, sans compteurs", recOld and recOld.fun == nil and recOld.class == recBack.class)
local d = ns:GuildDB()
local others = {}; for name in pairs(ns:GuildRoster()) do if name ~= me then others[#others + 1] = name end end table.sort(others)
local ana, bob = others[1], others[2]
d.members[ana] = d.members[ana] or { class = "MAGE", t = time() }
d.members[bob] = d.members[bob] or { class = "ROGUE", t = time() }
d.members[ana].fun = "30.5.0.0.0.10.87"       -- (plus de chutes que toi ; autant de pierres de foyer)
d.members[bob].fun = "2.2000.1.0.0.0.0"       -- (plus de noyades que toi)
local r = ns.FunRanking(1)
check("chutes : Ana devant toi, puis Bob", #r == 3 and r[1].name == ana and r[1].v == 30 and r[2].name == me and r[2].me and r[3].name == bob, #r)
r = ns.FunRanking(2)
check("noyades : Bob devant toi ; Ana derrière", r[1].name == bob and r[2].name == me and r[3].name == ana)
r = ns.FunRanking(3)
check("feu et lave : Bob seul (les zéros n'y sont pas)", #r == 1 and r[1].name == bob)
check("compteur inconnu : liste vide", #ns.FunRanking(99) == 0)
local t = ns.FunTitles(ana)
check("Ana porte le titre des chutes, pas celui de la pierre de foyer (égalité)", #t == 1 and t[1][1] == "Testeur de gravité" and t[1][3] == 30, #t)
t = ns.FunTitles(me)
local mineT = {}; for _, x in ipairs(t) do mineT[#mineT + 1] = x[1] end
check("toi : le cimetière et les câlins", table.concat(mineT, " / ") == "Habitué du cimetière / Gros câlin", table.concat(mineT, " / "))
d.members[ana].fun = "n'importe quoi"
check("fiche illisible : ignorée", #ns.FunRanking(1) == 2)
d.members[ana].fun = "30.5.0.0.0.10.87"

-- 5) La page (chaque fiche lue une seule fois pour les vingt classements)
do
  local real, n = ns.ParseFunShare, 0
  ns.ParseFunShare = function(...) n = n + 1 return real(...) end
  ns:ShowHub("home"); n = 0
  ns._GuildTabs.fun()
  local members = 0; for _ in pairs(ns:GuildMembersAndMe()) do members = members + 1 end
  check("page : chaque fiche lue une fois, pas vingt", n <= members and n >= 1, n .. " pour " .. members)
  ns.ParseFunShare = real
end
ns:ShowHub("g:fun")
for _ = 1, 10 do if #TIMERS == 0 then break end RunTimers() end
local hub = WFOHubFrame
local heads, rows = {}, {}
for _, x in ipairs(hub.rows or {}) do
  if x._shown and x.data then
    if x.data.header then heads[#heads + 1] = x.data.header else rows[#rows + 1] = x.data end
  end
end
check("page : ouverte, à son nom", hub.gtab == "fun" and tostring(hub.pageTitle._text):find("Records pour rire", 1, true) ~= nil, tostring(hub.gtab) .. " / " .. tostring(hub.pageTitle._text))
check("page : un titre par compteur", heads[1] == "Les titres de la guilde" and #rows >= 1, heads[1])
local list = ns._GuildTabList("fun")
local by = {}
for _, x in ipairs(list) do if x.key then by[x.key] = x end end
check("page : vingt lignes", (function() local n = 0 for _ in pairs(by) do n = n + 1 end return n end)() == 20)
check("chutes : Ana en tête, ta place dite", by["fun:114"].title == "Testeur de gravité" and by["fun:114"].sub:find("30", 1, true) and by["fun:114"].sub:find("toi : 12", 1, true) and by["fun:114"].right == ns.ShortName(ana), by["fun:114"].sub)
check("cimetière : à toi", by["fun:60"].right == "À toi" and by["fun:60"].top == true, by["fun:60"].right)
check("pierre de foyer : égalité, personne ne porte le titre", by["fun:353"].sub:find("égalité", 1, true) ~= nil and not by["fun:353"].top, by["fun:353"].sub)
check("compteur sans personne", by["fun:94"].right == "—" and by["fun:94"].sub:find("personne pour l'instant", 1, true) ~= nil, by["fun:94"].sub)
check("infobulle : tout le classement", #by["fun:114"].tipLines == 4 and by["fun:114"].tipLines[3]:find("(toi)", 1, true) ~= nil, #by["fun:114"].tipLines)

-- 6) Coupé de nouveau : la fiche se vide, la page le dit
ns:SetConfort("funRecords", false); RunTimers()
check("coupé : la fiche se vide", ns:MyChars()[me].fun == "", tostring(ns:MyChars()[me].fun))
local l2, msg = ns._GuildTabList("fun")
check("coupé : la page dit comment l'allumer", #l2 == 0 and tostring(msg):find("Tes records pour rire", 1, true) ~= nil, msg)
print(fails == 0 and "RECORDS POUR RIRE : OK" or (fails .. " échec(s)"))
if fails > 0 then error(fails .. " échec(s)") end
