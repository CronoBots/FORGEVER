-- Les autres langues du jeu (30/12/2026, grand chantier, point 8) : allemand, espagnol, portugais, russe. Un texte
-- français entier traduit s'affiche dans la langue ; tout le reste s'affiche en anglais, jamais dans un mélange ; un
-- texte déjà traduit n'est jamais repris par le moteur français → anglais ; pluriel russe à trois formes.
dofile("tools/test/wowmock.lua")
local LOC = LANGUE_LOC or os.getenv("LANGUE_LOC") or "esES"
GetLocale = function() return LOC end
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
NEW_PLAYER = true
ns = LoadAddon("FORGEVER")
local fails = 0
local function check(l, ok, v) print((ok and "OK     " or "ÉCHEC  ") .. l .. (ok and "" or "  → " .. tostring(v))); if not ok then fails = fails + 1 end end
check("aucune langue lue avant le choix", WFO_LOCALES == nil and #LOADED_ON_DEMAND == 0)
for _, c in ipairs({ "de", "es", "pt", "ru" }) do C_AddOns.LoadAddOn("FORGEVER_Lang_" .. c) end
check("les quatre modules de langue remplissent leur table", type(WFO_LOCALES) == "table" and WFO_LOCALES.de and WFO_LOCALES.es and WFO_LOCALES.pt and WFO_LOCALES.ru)
-- Textes d'essai, posés avant le choix de la langue (les vraies traductions sont contrôlées par tools/i18n/langues.py)
local T = { es = WFO_LOCALES.es, ru = WFO_LOCALES.ru }
T.es["Réglages"] = "Ajustes de prueba"
T.es["Ouvrir le sac"] = "Abrir la bolsa"           -- « la » existe aussi en français : jamais retraduit
T.es["Chasseur"] = "Cazador"
T.es["Dos d'essai"] = "dos"                         -- « dos » : mot des deux langues
T.es["%d sur %d"] = "%d de %d"
T.es["Texte d'essai FrEn"] = "Texto de prueba"
T.es["Liste d'essai"] = "Lista de prueba"
T.es["rang d'essai"] = "rango de prueba"
for _, k in ipairs({ "niveau", "Niveau", "niveau %d", "Niveau %d", "Hôtel des ventes", "hôtel des ventes" }) do T.es[k] = nil end -- (restent sans traduction pour l'essai)
WFO_LOCALES.mx = { ["Réglages"] = "Configuración de prueba" }
T.ru["objet d'essai"] = "предмет"
T.ru["objets d'essai"] = "предмета¦предметов"
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()

if LOC == "esES" or LOC == "esMX" then
  check("client espagnol : base anglaise, langue « es »", ns.LANG == "en" and ns.LANG2 == "es", tostring(ns.LANG) .. "/" .. tostring(ns.LANG2))
  check("les tables sont libérées après le choix", WFO_LOCALES == nil)
  check("texte entier traduit", ns.Tr("Réglages") == (LOC == "esMX" and "Configuración de prueba" or "Ajustes de prueba"), ns.Tr("Réglages"))
  check("texte pas traduit : en anglais", ns.Tr("Zzz · niveau 12") == "Zzz · level 12", ns.Tr("Zzz · niveau 12"))
  check("ns.FrEn : la langue si le français entier est traduit, sinon l'anglais",
    ns.FrEn("Texte d'essai FrEn", "Test text") == "Texto de prueba" and ns.FrEn("Pas traduit du tout", "Not translated") == "Not translated")
  check("texte déjà traduit : rendu tel quel", ns.Tr("Abrir la bolsa") == "Abrir la bolsa" and ns.Tr("Ajustes de prueba") == "Ajustes de prueba", ns.Tr("Abrir la bolsa"))
  -- Un assemblage qui contient un morceau déjà traduit : ses mots (« la ») ne sont pas repris par le moteur
  local glued = ns.Tr("12 · Abrir la bolsa (3)")
  check("morceau traduit dans un assemblage : ses mots ne sont pas retraduits", glued == "12 · Abrir la bolsa (3)", glued)
  check("français collé à un morceau traduit : le français passe en anglais, le morceau reste", ns.Tr("Niveau 12 · Cazador") == "Level 12 · Cazador", ns.Tr("Niveau 12 · Cazador"))
  check("un mot des deux langues, dans un texte tout français, reste traduit en anglais", ns.Tr("dos · 12") == "back · 12", ns.Tr("dos · 12"))
  check("le même mot à côté d'un morceau traduit : laissé tel quel", ns.Tr("dos · Cazador") == "dos · Cazador", ns.Tr("dos · Cazador"))
  check("un assemblage français sans traduction passe en anglais", ns.Tr("Niveau 12") == "Level 12", ns.Tr("Niveau 12"))
  -- Textes assemblés : découpés à leurs séparateurs, chaque morceau connu en entier ; sinon tout en anglais
  check("assemblé « titre : valeur » : les deux morceaux traduits, deux-points sans espace", ns.Tr("Liste d'essai : Chasseur") == "Lista de prueba: Cazador", ns.Tr("Liste d'essai : Chasseur"))
  check("assemblé avec un nombre après le texte", ns.Tr("Chasseur · rang d'essai 12") == "Cazador · rango de prueba 12", ns.Tr("Chasseur · rang d'essai 12"))
  check("assemblé avec une parenthèse", ns.Tr("Chasseur (rang d'essai 3)") == "Cazador (rango de prueba 3)", ns.Tr("Chasseur (rang d'essai 3)"))
  check("texte à nombres connu (« %d sur %d »)", ns.Tr("2 sur 5") == "2 de 5", ns.Tr("2 sur 5"))
  check("début de ligne en majuscule", ns.Tr("Rang d'essai 4") == "Rango de prueba 4", ns.Tr("Rang d'essai 4"))
  check("couleurs gardées autour des morceaux", ns.Tr("|cffffd100Liste d'essai : Chasseur|r") == "|cffffd100Lista de prueba: Cazador|r", ns.Tr("|cffffd100Liste d'essai : Chasseur|r"))
  check("un nom propre entre les morceaux est gardé", ns.Tr("Liste d'essai : Brennos") == "Lista de prueba: Brennos", ns.Tr("Liste d'essai : Brennos"))
  check("un seul morceau sans traduction : tout en anglais, jamais un mélange", ns.Tr("Hôtel des ventes · Liste d'essai") == "Auction House · List d'essai" or not ns.Tr("Hôtel des ventes · Liste d'essai"):find("Lista", 1, true), ns.Tr("Hôtel des ventes · Liste d'essai"))
  check("chiffres collés à un mot : pas un nombre", ns._Assemble("Zone12 sur 5") == nil)
  check("le format garde ses %d", string.format(ns.Tr("%d sur %d"), 2, 5) == "2 de 5")
  check("zéro : pluriel, comme en anglais", ns.N(0, "objeto", "objetos") == "0 objetos" and ns.N(1, "objeto", "objetos") == "1 objeto")
  check("réglage Langue : allemand, espagnol, portugais proposés ; pas l'italien ; le russe seulement sur un jeu en russe", (function()
    local has = {}
    for _, c in ipairs(ns.LANGUAGE_CHOICES) do has[c.key] = c.label end
    return has.de == "Deutsch" and has.es == "Español" and has.pt == "Português" and has.ru == nil and has.it == nil and has.auto and has.fr and has.en
  end)())
  ns.db.lang = "ru"
  check("russe gardé d'un autre jeu : retour à la langue du jeu", ns:LanguageChoice() == "auto")
  ns.db.lang = nil
  check("automatique : la langue du jeu", ns:LanguageChoice() == "auto" and ns.ClientLanguage() == "es")
  ns:ShowHub("home"); RunTimers()
  check("l'addon s'ouvre dans cette langue", WFOHubFrame and WFOHubFrame:IsShown())
elseif LOC == "ruRU" then
  check("client russe : langue « ru », et le russe est proposé", ns.LANG == "en" and ns.LANG2 == "ru" and (function()
    for _, c in ipairs(ns.LANGUAGE_CHOICES) do if c.key == "ru" then return true end end
  end)())
  local one, many = ns.FrEn("objet d'essai", "test item"), ns.FrEn("objets d'essai", "test items")
  local got = {}
  for _, n in ipairs({ 1, 2, 4, 5, 11, 12, 14, 21, 22, 25, 101, 111, 0 }) do got[#got + 1] = ns.N(n, one, many) end
  check("pluriel russe : 1, 2 à 4, 5 et plus, 11 à 14", table.concat(got, ",") ==
    "1 предмет,2 предмета,4 предмета,5 предметов,11 предметов,12 предметов,14 предметов,21 предмет,22 предмета,25 предметов,101 предмет,111 предметов,0 предметов", table.concat(got, ","))
elseif LOC == "itIT" then
  check("client italien (le jeu n'en a pas) : anglais", ns.LANG == "en" and ns.LANG2 == nil and ns.ClientLanguage() == "en")
elseif LOC == "frFR" then
  check("client français : rien ne change", ns.LANG == "fr" and ns.LANG2 == nil and ns.Tr("Réglages") == "Réglages" and ns.FrEn("Texte d'essai FrEn", "x") == "Texte d'essai FrEn")
elseif LOC == "enUS" then
  check("client anglais : rien ne change", ns.LANG == "en" and ns.LANG2 == nil and ns.Tr("Réglages") == "Settings" and ns.FrEn("Texte d'essai FrEn", "x") == "x", ns.Tr("Réglages"))
end
print(fails == 0 and ("LANGUES OK " .. LOC) or ("ÉCHEC : " .. fails))
if fails > 0 then os.exit(1) end
