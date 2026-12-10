-- Temps de recharge en tableau : une ligne par personnage, trois colonnes (transmutation, étoffe lunaire, tamis à
-- sel), case « Prêt », temps restant ou « — » ; tes personnages d'abord, puis ceux qui ont le plus de prêts.
dofile("tools/test/test_drakotan.lua")
local fails = 0
local function check(label, ok) print((ok and "OK     " or "ÉCHEC  ") .. label); if not ok then fails = fails + 1 end end
local now = time()
-- (heure figée : affichée la seconde d'après, la page dirait « 4 h 59 min » au lieu de « 5 h 00 min »)
local realTime = time
time = function(t) if t then return realTime(t) end return now end

-- Toi : transmutation prête (alchimiste) ; la guilde : Orizine Taal (tamis en recharge, transmutation prête),
-- Gondar Jin (tamis prêt), Lunelle Couture (étoffe lunaire en recharge)
IsPlayerSpell = function(id) return id == 17187 end
C_Spell = C_Spell or {}
C_Spell.GetSpellCooldown = function() return { startTime = 0, duration = 0 } end
C_Item = C_Item or {}; C_Item.GetItemCount = function() return 0 end
local name = ns.charKey:match("^(.-)%-[^%-]*$")
ns.db.gchars[name] = ns.db.gchars[name] or {}
ns.db.gchars[name].profs = { { n = "Alchimie" } }
ns.db.gchars[name].class = ns.db.gchars[name].class or "HUNTER"
local d = ns:GuildDB()
d.members["Orizine Taal"] = { class = "DRUID", profs = { { n = "Travail du cuir" }, { n = "Alchimie" } },
  cds = { salt = { e = now + 2 * 86400 + 3600 }, tr = { e = 0 } } }
d.members["Gondar Jin"] = { class = "WARRIOR", profs = { { n = "Travail du cuir" } }, cds = { salt = { e = now - 60 } } }
d.members["Lunelle Couture"] = { class = "MAGE", profs = { { n = "Couture" }, { n = "Alchimie" } }, cds = { moon = { e = now + 5 * 3600 } } }
-- Orizine Taal est le reroll d'Orizine Morka (principal sans cooldown)
d.members["Orizine Taal"].main = "Orizine Morka"
d.members["Orizine Morka"] = { class = "HUNTER", profs = { { n = "Ingénierie" } } }
local realMembers = ns.GuildMembers
ns.GuildMembers = function() return d.members end

local list, ready, total, soonest = ns:CooldownTable()
local head = list[1]
check("en-tête : trois colonnes avec l'icône du métier", head and head.header and head.cols and #head.cols == 3
  and head.cols[1].text == "Transmutation" and head.cols[2].text == "Étoffe lunaire" and head.cols[3].text == "Tamis à sel"
  and tostring(head.cols[1].icon):find("Alchemy", 1, true) and tostring(head.cols[3].icon):find("LeatherWorking", 1, true))
local rowOf = {}
for i = 2, #list do rowOf[list[i].title] = list[i] end
local me = list[2]
check("ton personnage en premier, « Prêt » en pastille", me and me.sub == "ton personnage" and me.cols[1].text == "Prêt" and me.cols[1].pill ~= nil)
local taal = rowOf["Orizine Taal"]
check("Orizine Taal : transmutation prête, tamis dans 2 j, pas couturier : case vide", taal and taal.cols[1].text == "Prêt"
  and tostring(taal.cols[3].text) == "2 j 1 h" and taal.cols[2].text == "")
check("Gondar Jin : tamis prêt seulement", rowOf["Gondar Jin"] and rowOf["Gondar Jin"].cols[3].text == "Prêt" and rowOf["Gondar Jin"].cols[1].text == "")
-- A le métier mais aucun temps connu : « — »
check("métier sans temps connu : « — »", rowOf["Lunelle Couture"].cols[1].text == "—" and me.cols[2].text == "")
check("Lunelle : étoffe lunaire « 5 h 00 min »", rowOf["Lunelle Couture"] and rowOf["Lunelle Couture"].cols[2].text == "5 h 00 min")
check("classe : icône et couleur", taal.icon:find("Druid", 1, true) ~= nil and type(taal.titleColor) == "table")
-- Rerolls (demandé le 10/12/2026) : ligne au nom du reroll, avec son principal dessous et dans l'infobulle
check("reroll : son nom en titre, « reroll de Orizine Morka » dessous", taal.title == "Orizine Taal" and taal.sub == "reroll de Orizine Morka"
  and taal.main == "Orizine Morka" and taal.tipLines[1] == "Reroll de Orizine Morka")
check("principal sans cooldown : pas de ligne vide ; un non-reroll n'a pas de mention", rowOf["Orizine Morka"] == nil
  and rowOf["Gondar Jin"].sub == nil and rowOf["Gondar Jin"].main == nil)
check("infobulle : date du tamis", table.concat(taal.tipLines, "\n"):find("Tamis à sel : prêt le", 1, true) ~= nil)
-- Ordre : toi, puis le plus de prêts (Orizine Taal, Gondar Jin), puis la recharge la plus proche (Lunelle)
check("ordre : toi, Orizine Taal, Gondar Jin, Lunelle", list[3].title == "Orizine Taal" and list[4].title == "Gondar Jin" and list[5].title == "Lunelle Couture")
check("compte : 3 prêts sur 5", ready == 3 and total == 5)
-- Lecture d'un coup d'œil (demandé le 09/12/2026) : bientôt prêt (moins de 12 h) en or, plus tard en gris clair
local lc, tc = rowOf["Lunelle Couture"].cols[2].color, taal.cols[3].color
check("bientôt prêt (5 h) en or, dans 2 jours en gris clair", lc and lc[1] == 1 and lc[2] > 0.8 and lc[3] == 0
  and tc and tc[3] > 0.7 and tc[1] < 0.9)
check("prochain prêt de la guilde : l'étoffe de Lunelle", soonest == now + 5 * 3600)
check("« 2 j » plutôt que « 2 j 0 h »", ns.CooldownShortWait(now + 2 * 86400 + 120) == "2 j")

-- Page Artisans de la guilde : les recharges dans la colonne de droite, rangées par métier, les prêtes en premier
ns:ShowHub("g:cds")
local heads, taal, taalSub, col2, sec = {}, {}, nil, true, nil
for _, r in ipairs(WFOHubFrame.rows) do
  local d = r._shown and r.data
  if d and d.col == 2 then
    if d.header then sec = d.header; heads[#heads + 1] = d.header .. (d.count and (" (" .. d.count .. ")") or "")
    elseif d.title == "Orizine Taal" then taal[sec] = d.right; taalSub = d.sub end
  end
end
print("  recharges :", table.concat(heads, " | "))
check("page : une section par recharge, avec le nombre de prêts", table.concat(heads, " | "):find("Transmutation (", 1, true) ~= nil and table.concat(heads, " | "):find("Tamis à sel", 1, true) ~= nil)
check("page : sous-titre avec le prochain prêt", tostring(WFOHubFrame.pageSub._text):find("prochain dans 5 h 00 min", 1, true) ~= nil)
check("page : recharges d'Orizine Taal", taal["Transmutation"] == "Prêt" and taal["Tamis à sel"] == "2 j 1 h" and taal["Étoffe lunaire"] == nil)
check("page : « reroll de Orizine Morka » sous le nom d'Orizine Taal", tostring(taalSub):lower():find("reroll de orizine morka", 1, true) ~= nil)
ns:ShowHub("g:members")
local stray = false
for _, r in ipairs(WFOHubFrame.rows) do if r._shown and r.data and r.data.col == 2 then stray = true end end
check("autre page : plus de colonnes", not stray)

-- Recettes d'alchimie qui partagent la transmutation (constaté le 09/12/2026 : Kusunagi Motoko, trois colonnes de
-- plus au même « 1 j 2 h ») : une seule colonne « Transmutation » ; une autre recette, à une autre heure, garde la sienne
local tr = now + 86400 + 7200
d.members["Kusunagi Motoko"] = { class = "PALADIN", profs = { { n = "Alchimie" }, { n = "Forge" } },
  cds = { tr = { e = tr }, s25146 = { e = tr }, s22430 = { e = tr + 20 }, s1317279 = { e = tr } } }
list = ns:CooldownTable()
rowOf = {}
for _, r in ipairs(list) do if r.title then rowOf[r.title] = r end end
check("alchimie : une seule colonne de transmutation (" .. #list[1].cols .. " colonnes)", #list[1].cols == 3
  and rowOf["Kusunagi Motoko"] and rowOf["Kusunagi Motoko"].cols[1].text == "1 j 2 h")
local m = ns.MergeCooldowns({ tr = { e = tr }, s25146 = { e = tr }, s1317279 = { e = tr + 30 }, s99999 = { e = tr + 7200 }, moon = { e = 5 } })
check("fusion : transmutations réunies, autre recette et étoffe gardées", m.tr and m.tr.e == tr + 30 and not m.s25146 and not m.s1317279
  and m.s99999 and m.moon)
m = ns.MergeCooldowns({ s25146 = { e = tr, id = 25146 } })
check("transmutation seule (recette d'alchimie) : colonne Transmutation", m.tr and m.tr.e == tr and not m.s25146)
d.members["Kusunagi Motoko"].cds.s99999 = { e = tr + 7200 }
list = ns:CooldownTable()
check("autre recette à temps de recharge : sa colonne en plus", #list[1].cols == 4)
ns.GuildMembers = realMembers

if fails > 0 then print("LUA ERROR " .. fails .. " échec(s)") os.exit(1) else print("OK tableau des temps de recharge") end
