-- Espace guilde : messages malformés ou forgés, débit, rang des officiers, jour d'une sortie, membres partis
-- (noms fictifs). Lancement depuis la racine du dépôt.
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
-- Horloge pilotée par le test (cache de la liste de la guilde, débit, envois incomplets)
CLOCK = 1000
function GetTime() return CLOCK end
-- Délais demandés aux minuteries (le banc les exécute tout de suite)
DELAYS = {}
local origAfter = C_Timer.After
C_Timer.After = function(d, fn) DELAYS[#DELAYS + 1] = d; origAfter(d, fn) end
table.insert(GUILD_ROSTER, { "Maitre-Hurlesang", "Maître", 0, 60, "", "", "", "", true, 0, "WARRIOR" })
table.insert(GUILD_ROSTER, { "Usurpateur-Hurlesang", "Membre", 3, 60, "", "", "", "", true, 0, "ROGUE" })
ns = LoadAddon("WowForeverOptimizer")
FireEvent("ADDON_LOADED", "WowForeverOptimizer"); FireEvent("PLAYER_LOGIN"); RunTimers()

local fails = 0
local function check(label, ok)
  print((ok and "OK     " or "ÉCHEC  ") .. label)
  if not ok then fails = fails + 1 end
end
local function tick(s) CLOCK = CLOCK + (s or 10) end -- fait aussi relire la liste de la guilde (cache de 5 s)
-- Message reçu : renvoie vrai s'il n'a provoqué aucune erreur
local function msg(sender, text) return pcall(ns.OnGuildMessage, ns, "WFOG", text, "GUILD", sender) end
local now = os.time()
-- Fiche : nom^classe^race^niv^spé^rôle^ilvl^pct^principal^accès^dispo^note^t^version^métiers
local function P(name, class, main, t, avail)
  return "1~P~" .. table.concat({ name, class, "Orc", 60, "Spé", "D", "60.0", "80", main or "", "000000000",
    avail or string.rep("0", 21), "", t, "3.2.1", "Forge:300:300" }, "^")
end

-- Vu par Thrallia (rang 3), base de guilde vide
PLAYER.name = "Thrallia"
ns.db.guild = nil
tick()
local d = ns:GuildDB()

-- 1. Morceaux malformés : aucune erreur, et un ancien envoi incomplet ne se mélange pas au suivant
local ok = msg("Drakotan-Hurlesang", "1~M~7~1~2~P~vieux")
ok = msg("Drakotan-Hurlesang", "1~M~7~5~2~zzz") and ok
ok = msg("Drakotan-Hurlesang", "1~M~7~0~2~zzz") and ok
ok = msg("Drakotan-Hurlesang", "1~M~8~1~0~zzz") and ok
ok = msg("Drakotan-Hurlesang", "1~M~9~1~99~zzz") and ok
ok = msg("Drakotan-Hurlesang", "1~Z~inconnu") and ok
check("morceaux malformés (i > n, i = 0, n = 0, n > 60) et type inconnu : aucune erreur", ok)
tick(31)
local body = P("Drakotan-Hurlesang", "HUNTER", nil, now):sub(3)
msg("Drakotan-Hurlesang", "1~M~7~2~2~" .. body:sub(101))
msg("Drakotan-Hurlesang", "1~M~7~1~2~" .. body:sub(1, 100))
local m = d.members["Drakotan-Hurlesang"]
check("même numéro après 30 s : l'ancien morceau est oublié, la fiche arrive entière", m and m.class == "HUNTER" and m.by == "Drakotan-Hurlesang")

-- 2. Usurpation : X se déclare reroll de Drakotan, puis publie une fiche « Drakotan » datée dans le futur
msg("Usurpateur-Hurlesang", P("Usurpateur-Hurlesang", "ROGUE", "Drakotan-Hurlesang", now))
msg("Usurpateur-Hurlesang", P("Drakotan-Hurlesang", "MAGE", "Drakotan-Hurlesang", now + 300))
m = d.members["Drakotan-Hurlesang"]
check("fiche d'un autre membre usurpée : refusée", m.class == "HUNTER" and m.by == "Drakotan-Hurlesang")
msg("Usurpateur-Hurlesang", P("Usurpateur-Hurlesang", "ROGUE", nil, now + 99999))
check("fiche datée dans le futur : refusée", (d.members["Usurpateur-Hurlesang"].t or 0) == now)
msg("Usurpateur-Hurlesang", P("Sansaddon-Hurlesang", "ROGUE", "Usurpateur-Hurlesang", now + 500))
msg("Sansaddon-Hurlesang", P("Sansaddon-Hurlesang", "MAGE", nil, now))
m = d.members["Sansaddon-Hurlesang"]
check("le personnage remplace lui-même une fiche publiée par un autre, même plus récente", m.class == "MAGE" and m.by == "Sansaddon-Hurlesang")
msg("Drakotan-Hurlesang", P("Drakotan-Hurlesang", "HUNTER", nil, now + 10))
check("mise à jour normale de sa propre fiche : acceptée", d.members["Drakotan-Hurlesang"].t == now + 10)

-- 3. Inscriptions : statut, rôle, personnage contrôlés
msg("Drakotan-Hurlesang", "1~E~ev1^MC^" .. (now + 86400) .. "^Drakotan-Hurlesang^Sur Discord^" .. now .. "^0")
local e = d.events.ev1
check("sortie d'un officier reçue", e ~= nil)
msg("Usurpateur-Hurlesang", "1~S~ev1")
msg("Usurpateur-Hurlesang", "1~S~ev1^Z^D^Usurpateur-Hurlesang^5")
msg("Usurpateur-Hurlesang", "1~S~ev1^Y^X^Usurpateur-Hurlesang^5")
check("inscription sans statut, statut ou rôle inconnu : refusée", not (e.signups and e.signups["Usurpateur-Hurlesang"]))
msg("Usurpateur-Hurlesang", "1~S~ev1^Y^D^Drakotan-Hurlesang^5")
check("inscription au nom d'un autre personnage : refusée", not (e.signups and e.signups["Usurpateur-Hurlesang"]))
msg("Usurpateur-Hurlesang", "1~S~ev1^Y^T^Usurpateur-Hurlesang^6")
check("inscription valide : acceptée", e.signups["Usurpateur-Hurlesang"] and e.signups["Usurpateur-Hurlesang"].st == "Y")

-- 4. Recettes : codes « i123 » / « s456 » et métier connu seulement
msg("Drakotan-Hurlesang", "1~R~Drakotan-Hurlesang^Forge^iabc,s")
msg("Drakotan-Hurlesang", "1~R~Drakotan-Hurlesang^Bidouille^i15001")
m = d.members["Drakotan-Hurlesang"]
check("recette malformée ou métier inconnu : refusés", m.recipes.Forge == nil and m.recipes.Bidouille == nil)
msg("Drakotan-Hurlesang", "1~R~Drakotan-Hurlesang^Forge^i15001,s2660")
check("recettes valides : acceptées", m.recipes.Forge == "i15001,s2660")
m.recipes["Couture"] = "i1,x9,s" -- donnée abîmée déjà enregistrée
local okc, list = pcall(ns.GuildCrafters, ns, "FÔRGE")
check("recherche de métier sans erreur, sans accents ni majuscules", okc and #list == 2)

-- 5. Rang des officiers : seulement du maître de guilde (rang 0)
tick()
msg("Drakotan-Hurlesang", "1~O~3^" .. now)
check("rang des officiers envoyé par un officier (rang 1) : refusé", (d.officerRank or 1) == 1)
msg("Maitre-Hurlesang", "1~O~2^" .. now)
check("rang des officiers envoyé par le maître de guilde : accepté", d.officerRank == 2)
msg("Maitre-Hurlesang", "1~O~4^" .. (now - 100))
check("rang plus ancien : ignoré", d.officerRank == 2)
check("Thrallia (rang 3) ne peut pas le régler", not ns:CanSetOfficerRank() and not ns:SetOfficerRank(3) and d.officerRank == 2)
PLAYER.name = "Maitre"; tick()
SENT = {}
local set = ns:SetOfficerRank(3); RunTimers()
local sentO = false
for _, s in ipairs(SENT) do if s[2]:match("^1~O~3%^%d+$") then sentO = true end end
check("le maître de guilde le règle et le diffuse", ns:CanSetOfficerRank() and set and d.officerRank == 3 and sentO)
PLAYER.name = "Thrallia"; tick()

-- 6. Jour d'une sortie : mots entiers, premier jour cité
local raid, when, note = ns:ParseEventText("MC vendredi 21h merci d'être à l'heure")
local t = os.date("*t", when)
check("« vendredi … merci » : vendredi 21 h, note intacte", t.wday == 6 and t.hour == 21 and note == "merci d'être à l'heure")
raid, when, note = ns:ParseEventText("ZG samedi 20h30 venez nombreux")
t = os.date("*t", when)
check("« samedi … venez » : samedi 20 h 30", t.wday == 7 and t.hour == 20 and t.min == 30 and note == "venez nombreux")
raid, when, note = ns:ParseEventText("Ony mer 19h")
check("« mer » seul : mercredi", os.date("*t", when).wday == 4 and note == "")

-- 7. Disponibilités changées depuis un reroll ; un faux reroll ne les change pas
local avail17 = string.rep("0", 16) .. "1" .. string.rep("0", 4)
msg("Drakotan-Hurlesang", P("Petithrall-Hurlesang", "WARRIOR", "Drakotan-Hurlesang", now))
msg("Petithrall-Hurlesang", P("Petithrall-Hurlesang", "WARRIOR", "Drakotan-Hurlesang", now + 20, avail17))
msg("Usurpateur-Hurlesang", P("Usurpateur-Hurlesang", "ROGUE", "Drakotan-Hurlesang", now + 30, "1" .. string.rep("0", 20)))
local res = ns:GuildAvailability()
-- (grilles d'avant 3.9.4 : case 17 = samedi 18 h – 21 h → case 34 ; case 1 = lundi 14 h – 18 h → case 3)
check("dispo cochée depuis le reroll : comptée pour le joueur", res[34].n == 1 and res[34].names[1] == "Drakotan")
check("dispo d'un reroll non confirmé par le principal : ignorée", res[3].n == 0)

-- 8. Membres partis : ignorés (liste de la guilde complète), supprimés après 30 jours
d.members["Parti-Hurlesang"] = { class = "MAGE", level = 60, seen = time() - 40 * 86400, t = 1 }
d.members["Absent-Hurlesang"] = { class = "MAGE", level = 60, seen = time() - 86400, t = 1 }
local names = {}
for _, p in ipairs(ns:GuildPlayers()) do names[p.main] = true end
check("membres partis absents de la liste des joueurs", not names["Parti-Hurlesang"] and not names["Absent-Hurlesang"])
check("parti depuis 40 jours : supprimé ; depuis 1 jour : gardé", d.members["Parti-Hurlesang"] == nil and d.members["Absent-Hurlesang"] ~= nil)

-- 9. Débit : rafale de 8, puis 1 par seconde ; refus du client = nouvel essai 1 s plus tard, sans perte
tick(100)
SENT, DELAYS = {}, {}
local refused = 1
C_ChatInfo.SendAddonMessage = function(prefix, text, chan)
  if refused > 0 and text:find("~S~m3", 1, true) then refused = refused - 1; return 3 end -- AddonMessageThrottle
  SENT[#SENT + 1] = { prefix, text, chan }
  return 0
end
for i = 1, 12 do ns._guildSend("S", "m" .. i) end
RunTimers(); RunTimers()
local order = {}
for _, s in ipairs(SENT) do order[#order + 1] = s[2]:match("~S~(m%d+)$") end
local long = 0
for _, dl in ipairs(DELAYS) do if dl >= 0.75 then long = long + 1 end end
check("12 messages envoyés dans l'ordre malgré un refus du client", #order == 12 and order[3] == "m3" and order[12] == "m12")
check("après la rafale, attentes d'au moins 0,75 s (" .. long .. ")", long >= 4)

print(fails == 0 and "Tous les contrôles sont passés." or (fails .. " contrôle(s) en échec."))
