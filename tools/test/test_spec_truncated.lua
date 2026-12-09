-- Spés coupées : jusqu'à la 3.9.4, une fiche reçue gardait 30 octets de spé ; « Chasseur – Maîtrise des bêtes »
-- (33 octets : lettres accentuées et tiret long comptent double ou triple) arrivait en « Maîtrise des bê », et
-- « Voleur – Assassinat (Mutilation) » en « Assassinat (Mutilat » (cas réels, vitrine 3D du 9/12/2026).
dofile("tools/test/test_drakotan.lua")
local fails = 0
local function check(label, ok) print((ok and "OK     " or "ÉCHEC  ") .. label); if not ok then fails = fails + 1 end end
local fix = ns._FixSpec

check("arbre de la classe", fix("Chasseur – Maîtrise des bê", { class = "HUNTER" }) == "Chasseur – Maîtrise des bêtes")
check("spé principale reçue en entier", fix("Voleur – Assassinat (Mutilat", { class = "ROGUE", ms = "Assassinat (Mutilation)" }) == "Voleur – Assassinat (Mutilation)")
check("spé entière : inchangée", fix("Chasseur – Maîtrise des bêtes", { class = "HUNTER" }) == "Chasseur – Maîtrise des bêtes")
check("anglais : inchangé", fix("Hunter – Beast Mastery", { class = "HUNTER" }) == "Hunter – Beast Mastery")
check("rien qui corresponde : inchangée", fix("Voleur – Assassinat (Mutilat", { class = "ROGUE" }) == "Voleur – Assassinat (Mutilat")

-- Coupe d'un texte reçu : jamais au milieu d'une lettre accentuée
local clean = ns.GuildClean
check("coupé avant « î » incomplet", clean("Chasseur – Maîtrise des bêtes", 16) == "Chasseur – Ma")
check("« î » entier gardé", clean("Chasseur – Maîtrise des bêtes", 17) == "Chasseur – Maî")
check("texte court : inchangé", clean("Survie", 60) == "Survie")

-- Fiches gardées d'avant : complétées à la première lecture de la guilde dans la session
local g
for k in pairs(ns.db.guild or {}) do g = k end
if g then
  local saved = ns.db.guild[g]
  ns.db.guild[g] = { events = {}, officerRank = 1, members = {
    ["Orizine Morka"] = { class = "HUNTER", spec = "Chasseur – Maîtrise des bê" },
    ["Kusanagi Motoko"] = { class = "ROGUE", spec = "Voleur – Assassinat (Mutilat", ms = "Assassinat (Mutilation)",
      dual = 1, specs = { "Assassinat (Mutilat", "Combat" } } } }
  local d = ns:GuildDB()
  check("fiche gardée : chasseur complété", d.members["Orizine Morka"].spec == "Chasseur – Maîtrise des bêtes")
  check("fiche gardée : voleur complété", d.members["Kusanagi Motoko"].spec == "Voleur – Assassinat (Mutilation)")
  check("double spé complétée", d.members["Kusanagi Motoko"].specs[1] == "Assassinat (Mutilation)")
  ns.db.guild[g] = saved
else
  check("guilde de la fiche de test", false)
end
if fails > 0 then print("LUA ERROR " .. fails .. " échec(s)") os.exit(1) else print("OK spés coupées complétées") end
