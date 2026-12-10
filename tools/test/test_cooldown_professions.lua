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
ns:ShowHub("g:cds")
local cdb = WFOHubFrame.navButtons["g:artisans"]
check("pastille : seul le tamis de Gondar Jin est prêt", cdb and cdb.badge.text:GetText() == "1")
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
