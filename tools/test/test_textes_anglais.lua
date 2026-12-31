-- Phrases assemblées avec un nombre ou un mot à double sens (audit du 11/12/2026) : justes en français, traduites en entier
-- en anglais. Les autres contrôles ne lisent que les pages ouvertes ; ici, les messages et les infobulles.
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
WFO_DB = { lang = "en" }
ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
local fails = 0
local function check(label, got, want) local ok = got == want; print((ok and "OK     " or "ÉCHEC  ") .. label .. (ok and "" or " · " .. tostring(got))); if not ok then fails = fails + 1 end end
local N, T = ns.N, ns.Tr
check("objets gris vendus", T(N(3, "objet gris vendu", "objets gris vendus") .. " : 5"), "3 gray items sold: 5")
check("objets équipés", T(N(1, "objet équipé", "objets équipés") .. "."), "1 item equipped.")
check("objets liés", T(N(2, "objet lié quand équipé : équipe-le toi-même pour confirmer.", "objets liés quand équipés : équipe-les toi-même pour confirmer.")), "2 Bind on Equip items: equip them yourself to confirm.")
-- Phrases déjà en anglais redonnées à ns.Tr (ns.Notice, infobulles) : elles sortent entières. « place » y devenait
-- « space » (31/12/2026 : « The game could not space the pin. »)
for _, en in ipairs({ "No known location for this step: right-click to open its page.", "The game could not set the pin.", "Sets a pin and starts the arrow." }) do
  check("anglais intact : " .. en, T(en), en)
end
check("objectifs : un seul autre artisan", " or " .. N(1, ns.FrEn("autre", "other"), ns.FrEn("autres", "others")), " or 1 other")
check("objectifs : enchantements suivis", N(1, ns.FrEn("enchantement suivi", "enchant tracked"), ns.FrEn("enchantements suivis", "enchants tracked")), "1 enchant tracked")
do
  local G = ns.Goals
  local said
  local real = ns.Notice
  ns.Notice = function(m) said = T(tostring(m)) end
  G.go({ kind = "item", id = 4988 }, false)
  ns.Notice = real
  check("objectif sans lieu : le mot à l'écran, en anglais entier", said, "No known location for this step: right-click to open its page.")
end
check("sacs presque pleins", T("Sacs presque pleins (" .. N(0, "place libre", "places libres") .. ")"), "Bags almost full (0 free slots)")
check("repas du familier", T("Clic droit : pas maintenant · Glisser : déplacer"), "Right-click: not now · Drag: move")
check("boss rare, nombre d'objets", T("Boss rare · 3 objets"), "Rare boss · 3 items")
check("techniques de familier", T(N(2, "technique de familier chez le dresseur de familiers", "techniques de familier chez le dresseur de familiers")), "2 pet abilities at the pet trainer")
check("métier", T("Enchantement 260"), "Enchanting 260")
check("durée", T("libre dans " .. ns.SpanText(4 * 86400 + 15 * 3600)), "free in 4 d 15 h")
check("recharge", T((ns:CooldownText(time() + 4 * 86400 + 3700))), "in 4 d 1 h")
check("améliorations", T(N(3, "amélioration", "améliorations")), "3 upgrades")
check("emplacements", T(N(2, "emplacement à améliorer en jeu", "emplacements à améliorer en jeu")), "2 slots to upgrade in game")
check("sans enchantement", T(N(1, "emplacement sans enchantement, renfort, arcanum ni lunette", "")), "1 slot without enchant, armor kit, arcanum or scope")
check("points de talent", T("À prendre : " .. N(2, "point", "points")), "To take: 2 points")
check("banque", T("Journal de la banque de guilde"), "Guild bank log")
check("banque : heure", T(ns.AroundHour(os.time({ year = 2026, month = 12, day = 11, hour = 8 }))), "around 08:00")
check("hôtel des ventes", T(N(0, "objet à vendre à l'HV", "objets à vendre à l'HV")), "0 items to sell on the AH")
check("réputation", T("inconnue"), "unknown")
check("absents", T(N(2, "absent", "absents")), "2 absent")
check("autres objets", T("+" .. N(1, "autre objet", "autres objets")), "+1 more item")
check("grand nombre", ns.BigNum(10271) .. " / " .. ns.BigNum(980) .. " / " .. ns.BigNum(1234567), "10,271 / 980 / 1,234,567")
check("places gagnées : jamais « space »", T("+1 spot"), "+1 spot")
check("chance de butin", T("Donjon : X · " .. ns.ChanceText(4.46) .. " de chance"), "Dungeon: X · 4.5% chance")
check("erreurs", T(N(1, "erreur notée", "erreurs notées") .. ", gardées pour la correction (aucune n'a gêné le jeu)."), "1 error recorded, kept for a fix (none disturbed the game).")
for _, s in ipairs({ ns.FrEn("Armes", "Weapons"), ns.FrEn("Boss", "Bosses") }) do check("mot à double sens : " .. s, T(s), s) end
-- Zones : sans la parenthèse du client, mais comparées au nom exact du jeu
C_Map.GetAreaInfo = function(id) return id == 139 and "Maleterres de l'est (Eastern Plaguelands)" or "Zone" .. id end
check("zone montrée", ns.ZoneName(139), "Maleterres de l'est")
check("zone comparée", ns.RawZoneName(139), "Maleterres de l'est (Eastern Plaguelands)")
-- En français
ns.LANG = "fr"
check("zéro au singulier", N(0, "place libre", "places libres"), "0 place libre")
check("virgule", ns.ChanceText(4.46), "4,5 %")
check("grand nombre en français", ns.BigNum(10271), "10 271")
C_QuestLog.GetTitleForQuestID = function() return nil end
ns.CONFORT_QUEST_NAMES_FR = "\n0=\n2=La griffe de Serres-tranchantes\n" -- (chargés sur un client français seulement)
check("quête : titre de la base en attendant le jeu", ns.QuestTitle(2), "La griffe de Serres-tranchantes")
check("quête inconnue", ns.QuestTitle(99999999), "Quête n° 99999999")
print(fails == 0 and "=== TEXTES OK ===" or ("=== " .. fails .. " ÉCHECS ==="))
if fails > 0 then os.exit(1) end
