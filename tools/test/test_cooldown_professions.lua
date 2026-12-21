-- Temps de recharge hérités : avant les clés au nom complet, les personnages d'un même joueur au même prénom
-- (« Orizine Taal », « Orizine Morka », « Orizine Gorka ») partageaient une clé, et le premier reconnecté a gardé les
-- temps de recharge des autres. Cas réel (sauvegarde du 9/12/2026) : Orizine Morka, chasseur mineur ingénieur,
-- montrait un tamis à sel « prêt » alors qu'Orizine Taal (travail du cuir) venait de l'utiliser.
dofile("tools/test/test_drakotan.lua")
local fails = 0
local function check(label, ok) print((ok and "OK     " or "ÉCHEC  ") .. label); if not ok then fails = fails + 1 end end
local now = time()

check("métier présent", ns.CooldownFits("salt", { { n = "Travail du cuir" }, { n = "Alchimie" } }))
check("métier absent", not ns.CooldownFits("salt", { { n = "Minage" }, { n = "Ingénierie" } }))
check("métiers en anglais", ns.CooldownFits("moon", { { n = "Tailoring" } }) and not ns.CooldownFits("tr", { { n = "Tailoring" } }))
check("métiers inconnus : gardé", ns.CooldownFits("salt", nil) and ns.CooldownFits("salt", {}) and ns.CooldownFits("salt", { { n = "Lederverarbeitung" } }))
check("recette inconnue de l'addon : gardée", ns.CooldownFits("s12345", { { n = "Minage" } }))
-- Recette d'alchimie connue de l'addon (lue dans la fenêtre de métier) : seulement chez un alchimiste
local alch = tonumber(ns.RECIPES[171][1]:match("^(%d+)"))
check("recette d'alchimie : pas chez un mineur", not ns.CooldownFits("s" .. alch, { { n = "Minage" } }))
check("recette d'alchimie : chez un alchimiste", ns.CooldownFits("s" .. alch, { { n = "Alchemy" } }))

-- Côté guilde (fiches d'une version précédente, encore avec les restes)
local d = ns:GuildDB()
d.members["Orizine Taal"] = { class = "DRUID", profs = { { n = "Travail du cuir" }, { n = "Alchimie" } },
  cds = { salt = { e = now + 2 * 86400 }, tr = { e = now + 3600 } } }
d.members["Orizine Morka"] = { class = "HUNTER", profs = { { n = "Minage" }, { n = "Ingénierie" }, { n = "Secourisme" } },
  cds = { salt = { e = now - 3600 }, tr = { e = now + 3600 }, moon = { e = now + 86400 } } }
d.members["Gondar Jin"] = { class = "WARRIOR", cds = { salt = { e = now - 60 } } } -- métiers pas encore connus
-- Membres de la liste de la guilde (la liste du jeu simulée ne les contient pas)
local realMembers = ns.GuildMembers
ns.GuildMembers = function() return d.members end
local rows = ns:AllCooldowns()
local got = {}
for _, r in ipairs(rows) do got[r.who .. ":" .. r.key] = r end
check("Orizine Taal : tamis en recharge", got["Orizine Taal:salt"] and got["Orizine Taal:salt"].e > now)
check("Orizine Taal : transmutation", got["Orizine Taal:tr"] ~= nil)
check("Orizine Morka : plus de tamis « prêt » ni de transmutation ou d'étoffe", not got["Orizine Morka:salt"] and not got["Orizine Morka:tr"] and not got["Orizine Morka:moon"])
check("métiers inconnus : la ligne reste", got["Gondar Jin:salt"] ~= nil)
-- Arcanite seulement (11/12/2026, Schmooze : « ça dit que je suis prêt mais pas pour l'arcanite, j'ai juste or ») : les
-- transmutations partagent un temps de recharge, il n'est montré que pour ceux qui savent faire l'arcanite
local function arc(rec) return ns.KnowsArcanite(rec) end
check("arcanite : recette dans la liste partagée", arc({ recipes = { ["Alchimie"] = "i12360,i13444" } }) == true and arc({ recipes = { Alchemy = "s17187" } }) == true)
check("arcanite : liste sans elle", arc({ recipes = { ["Alchimie"] = "i3577,i123600" }, profs = { { n = "Alchimie", r = 300 } } }) == false)
check("arcanite : alchimie sous 275, recettes inconnues", arc({ profs = { { n = "Alchimie", r = 262 } } }) == false)
check("arcanite : rien ne le dit", arc({ profs = { { n = "Alchimie", r = 290 } } }) == nil and arc(nil) == nil)
check("arcanite : ta liste pas encore lue en entier", arc({ recipes = { ["Alchimie"] = "i3577" }, recipesOwn = {}, profs = { { n = "Alchimie", r = 290 } } }) == nil)
d.members["Schmooze Innervate"] = { class = "DRUID", profs = { { n = "Alchimie", r = 268, m = 300 } }, recipes = { ["Alchimie"] = "i3577,i6149" }, cds = { tr = { e = now - 60 }, s17559 = { e = now - 60 } } }
d.members["Tani Côt"] = { class = "DRUID", profs = { { n = "Alchimie", r = 300, m = 300 } }, recipes = { ["Alchimie"] = "i12360,i3577" }, cds = { tr = { e = now - 60 } } }
got = {}
for _, r in ipairs(ns:AllCooldowns()) do got[r.who .. ":" .. r.key] = r end
check("Schmooze, or seulement : plus « prêt »", got["Schmooze Innervate:tr"] == nil and got["Schmooze Innervate:s17559"] == nil)
check("Tani, arcanite connue : prêt", got["Tani Côt:tr"] ~= nil and got["Tani Côt:tr"].label == "Arcanite")
d.members["Schmooze Innervate"], d.members["Tani Côt"] = nil, nil
ns:ShowHub("g:cds")
local tab -- (21/12/2026, menu par sujet : le compte est sur l'onglet « Artisans » de Métiers)
for _, b in ipairs(WFOHubFrame.viewButtons) do if b._shown and b.key == "g:artisans" then tab = b.text._text end end
check("onglet Artisans : seul le tamis de Gondar Jin est prêt", tab and tab:find("1|r$") ~= nil)
ns.GuildMembers = realMembers

-- Tes personnages : les restes sont oubliés à la lecture (pas de tamis ni d'étoffe chez un personnage qui n'a pas
-- le métier), et ne partent plus dans ta fiche
local s = ns.db.cds[ns.charKey]
for k in pairs(s) do s[k] = nil end
s.salt, s.moon = { e = 0 }, { e = now + 86400 }
local name = ns.charKey:match("^(.-)%-[^%-]*$")
ns.db.gchars[name] = ns.db.gchars[name] or {}
local savedProfs = ns.db.gchars[name].profs
ns.db.gchars[name].profs = { { n = "Minage" }, { n = "Forge" } }
C_Item = C_Item or {}; C_Item.GetItemCount = function() return 0 end
ns:ReadCooldowns()
check("restes oubliés à la lecture", s.salt == nil and s.moon == nil)
check("plus dans la fiche partagée", not tostring(ns:CooldownString()):find("salt", 1, true))
ns.db.gchars[name].profs = { { n = "Travail du cuir" } }
s.salt = { e = now + 86400 }
ns:ReadCooldowns()
check("avec le métier : gardé", s.salt ~= nil)
ns.db.gchars[name].profs = savedProfs

if fails > 0 then print("LUA ERROR " .. fails .. " échec(s)") os.exit(1) else print("OK temps de recharge selon le métier") end
