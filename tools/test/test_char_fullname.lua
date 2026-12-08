-- Forever : prénom ET nom de famille. UnitName rend le nom de famille en second (warcraft.wiki.gg, API UnitName,
-- forever 1.60.1) : la clé de chaque personnage devient « Prénom Nom- », ses données gardées au prénom seul suivent
-- (une fois), le nom de famille est retenu pour ce personnage, et la fenêtre, la guilde et l'export l'affichent.
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan", surname = "Hurlesang" }
function GetTime() return NOW end
-- Forever : pas de royaume (la liste de la guilde donne « Prénom Nom- »)
GetRealmName = function() return "" end
GetNormalizedRealmName = function() return "" end
local GUID = "Player-1-0000ABCD"
local realGUID = UnitGUID
UnitGUID = function(u) if u == "player" then return GUID end return realGUID(u) end
local OLD, OLD2 = "Drakotan-", "Drakotan-#2"
local NEW = "Drakotan Hurlesang-"
-- Sauvegarde d'avant : données de ce personnage et d'un reroll rangées au prénom seul
WFO_DB = {
  inv = { [OLD] = { money = 1234, bags = { [2589] = 3 } }, ["Zork-"] = { money = 5 } },
  cds = { [OLD] = { transmute = { e = 99 } } },
  history = { [OLD] = { { t = 1 } } },
  wish = { [OLD] = { [15045] = true } },
  override = { [OLD] = "HUNTER_MM", [OLD2] = "HUNTER_SV" },
  talentPlan = { [OLD] = { ["1:1"] = 5 } },
  chars = { [OLD] = { class = "HUNTER", level = 60 } },
  crafts = { [15045] = { n = "Armure", p = "Travail du cuir", by = { [OLD] = true, ["Zork-"] = true } } },
  gchars = { ["Drakotan Hurlesang"] = { class = "HUNTER" } },
}
ns = LoadAddon("WowForeverOptimizer")
FireEvent("ADDON_LOADED", "WowForeverOptimizer"); FireEvent("PLAYER_LOGIN"); RunTimers()
local fails = 0
local function check(label, ok) print((ok and "OK     " or "ÉCHEC  ") .. label); if not ok then fails = fails + 1 end end
local db = ns.db

print("  clé :", ns.charKey)
check("clé au nom complet", ns.charKey == NEW)
check("nom complet lu", ns:PlayerFullName() == "Drakotan Hurlesang")
check("sacs et or suivent", db.inv[NEW] and db.inv[NEW].money == 1234 and db.inv[OLD] == nil)
check("cooldowns, historique, liste d'envies suivent", db.cds[NEW] and db.history[NEW] and db.wish[NEW] and db.cds[OLD] == nil)
check("choix de spé des deux jeux de talents suivent", db.override[NEW] == "HUNTER_MM" and db.override[NEW .. "#2"] == "HUNTER_SV"
  and db.override[OLD] == nil and db.override[OLD2] == nil)
check("plan de talents suit", ns:TalentPlan()["1:1"] == 5)
check("« Mes personnages » : une seule entrée, au nom complet", db.chars[NEW] ~= nil and db.chars[OLD] == nil)
check("artisan d'une recette : suit", db.crafts[15045].by[NEW] and db.crafts[15045].by[OLD] == nil)
check("reroll pas encore reconnecté : ses données restent à lui", db.inv["Zork-"].money == 5 and db.crafts[15045].by["Zork-"])
check("fiches de guilde (déjà au nom complet) : intactes", db.gchars["Drakotan Hurlesang"] ~= nil)

-- Nom dans la guilde et l'export, même hors guilde (plus besoin de la liste de la guilde)
check("nom pour la guilde : prénom + nom", ns.GuildMe() == "Drakotan Hurlesang")
ns:WriteSync()
local syncKey
for k in pairs(db.syncChars) do syncKey = k end
check("export vers le site : au nom complet", syncKey == "Drakotan Hurlesang" and db.syncChars[syncKey]:find("|Drakotan Hurlesang|", 1, true) ~= nil)
local who = table.concat(ns.HubCraftersOf(15045), ",")
print("  artisans :", who)
check("artisans : toi (pas ton nom en double), ton reroll", (","..who..","):find(",toi,", 1, true) and (","..who..","):find(",Zork,", 1, true) and not who:find("Drakotan", 1, true))

-- Fenêtre : nom complet en haut
ns:ShowHub()
check("fenêtre : nom complet affiché", tostring(WFOHubFrame.subtitle:GetText()):find("Drakotan Hurlesang", 1, true) ~= nil)

-- Nom de famille pas rendu à une connexion : retenu pour ce personnage, la clé ne change pas
PLAYER.surname = nil
ns.charKey = nil
ns:RefreshCharKey()
check("nom de famille absent : retenu (même clé)", ns.charKey == NEW and db.inv[NEW] ~= nil)
PLAYER.surname = "Hurlesang"

-- Une deuxième migration ne refait rien (données déjà au nom complet gardées)
db.inv[OLD] = { money = 1 }
ns:MigrateCharKey(OLD, NEW)
check("déjà au nom complet : gardé, l'ancienne entrée retirée", db.inv[NEW].money == 1234 and db.inv[OLD] == nil)

-- Nom de famille arrivé seulement à la connexion (pas au chargement) : les données suivent aussi
db.surnames = nil
PLAYER.surname = nil
ns.charKey = nil
ns:RefreshCharKey()
check("chargement sans nom de famille : clé au prénom", ns.charKey == OLD)
db.inv[ns.charKey] = { money = 77 }
PLAYER.surname = "Hurlesang"
ns:RefreshCharKey()
check("nom de famille reçu ensuite : clé et données passent au nom complet", ns.charKey == NEW and db.inv[OLD] == nil)

if fails > 0 then print("LUA ERROR " .. fails .. " échec(s)") os.exit(1) else print("NOM COMPLET OK") end
