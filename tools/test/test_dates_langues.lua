-- Dates et pluriels dans chaque langue du jeu (31/12/2026, seconde vérification) : jour/mois partout, mois/jour seulement
-- en anglais ; « à » dans la langue ; pluriel russe à trois formes. LANGUE_LOC choisit le client.
dofile("tools/test/wowmock.lua")
local LOC = LANGUE_LOC or os.getenv("LANGUE_LOC") or "ruRU"
GetLocale = function() return LOC end
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
NEW_PLAYER = true
ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
local fails = 0
local function check(l, ok, v) print((ok and "OK     " or "ÉCHEC  ") .. LOC .. " · " .. l .. (ok and "" or "  → " .. tostring(v))); if not ok then fails = fails + 1 end end
local T = os.time({ year = 2026, month = 12, day = 31, hour = 14, min = 5 })
local WANT = { frFR = { "31/12 à 14:05", "le 31/12 à 14:05", "31/12/2026", "Prix lus le 31/12 à 14:05" }, enUS = { "12/31 at 14:05", "on 12/31 at 14:05", "12/31/2026", "Prices read on 12/31 at 14:05" },
  deDE = { "31.12. um 14:05", "am 31.12. um 14:05", "31.12.2026", "Preise gelesen am 31.12. um 14:05" }, esES = { "31/12 a las 14:05", "el 31/12 a las 14:05", "31/12/2026", "Precios leídos el 31/12 a las 14:05" },
  ptBR = { "31/12 às 14:05", "em 31/12 às 14:05", "31/12/2026", "Preços lidos em 31/12 às 14:05" }, ruRU = { "31.12 в 14:05", "31.12 в 14:05", "31.12.2026", "Цены просканированы 31.12 в 14:05" } }
local w = WANT[LOC]
check("date et heure", ns.Date("%d/%m à %H:%M", T) == w[1], ns.Date("%d/%m à %H:%M", T))
check("… précédée de « le »", ns.Date("le %d/%m à %H:%M", T) == w[2], ns.Date("le %d/%m à %H:%M", T))
check("date entière", ns.Date("%d/%m/%Y", T) == w[3], ns.Date("%d/%m/%Y", T))
check("dans une phrase déjà composée", ns.Tr("Prix lus le " .. ns.Date("%d/%m à %H:%M", T)) == w[4], ns.Tr("Prix lus le " .. ns.Date("%d/%m à %H:%M", T)))
for i = 1, 3 do check("rien n'est retraduit deux fois (" .. i .. ")", ns.Tr(w[i]) == w[i], ns.Tr(w[i])) end
if ns.LANG2 then check("texte sans traduction : jamais la date américaine", ns.FrEn("zz inconnu %d/%m", "zz unknown %m/%d") == "zz unknown %d/%m") end
if LOC == "ruRU" then
  for _, x in ipairs({ { 1, "1 предмет" }, { 2, "2 предмета" }, { 4, "4 предмета" }, { 5, "5 предметов" }, { 11, "11 предметов" }, { 12, "12 предметов" }, { 21, "21 предмет" }, { 22, "22 предмета" }, { 0, "0 предметов" } }) do
    check("« objet(s) » : " .. x[2], ns.N(x[1], "objet", "objets") == x[2] and ns.N(x[1], ns.FrEn("objet", "item"), ns.FrEn("objets", "items")) == x[2], ns.N(x[1], "objet", "objets"))
  end
  check("le mot seul garde sa forme", ns.Tr("objets") == "предметы" and not ns.FrEn("objets", "items"):find("¦", 1, true), ns.Tr("objets"))
  check("le nombre et son mot affichés tels quels", ns.Tr(ns.N(3, "recette", "recettes")) == "3 рецепта", ns.Tr(ns.N(3, "recette", "recettes")))
end
-- Où est l'objet : chaque lieu dans la langue
if ns.LANG2 then
  for _, k in ipairs({ "sacs", "banque", "courrier", "HV", "porté", "Possédé" }) do check("« " .. k .. " » traduit", ns.FrEn(k, "?") ~= "?") end
  check("« 12 en vente » dans la langue", string.format(ns.FrEn("%d en vente", "%d for sale"), 12):find("for sale", 1, true) == nil)
end
if fails > 0 then error(fails .. " échec(s)") end
print("DATES ET PLURIELS " .. LOC .. " OK")
