-- Un seul addon (3.9.4) : « Mon personnage », « Guilde » et les textes anglais sont dans le dossier WowForeverOptimizer.
--  - le .toc charge tous les fichiers du dossier, textes anglais avant Core.lua, sans dépendance à un autre dossier ;
--  - la partie que le choix d'utilisation ne comprend pas ne tourne pas du tout (Guilde seulement : rien de
--    « Mon personnage » ; Mon personnage : rien de la guilde) ; une erreur dans une partie n'arrête pas les autres ;
--  - langue : celle du jeu (client français → français, sinon anglais), ou celle choisie dans Réglages › Langue ;
--    en français, les textes anglais sont libérés ; qui avait coché l'ancien module English garde l'anglais ;
--  - anciens dossiers encore installés (avant 3.9.4) : désactivés pour tous les personnages, un seul message.
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
local fails = 0
local function check(label, ok) print((ok and "OK     " or "ÉCHEC  ") .. label); if not ok then fails = fails + 1 end end
local function has(t, s) for _, l in ipairs(t) do if tostring(l):find(s, 1, true) then return true end end return false end

-- Démarrage du jeu : réglages enregistrés, langue du client, dossiers installés et cochés
local REAL_LOCALE = GetLocale
local function boot(db, locale, installed, enabled, before)
  EVENT_FRAMES, CHAT, ADDON_STATE = {}, {}, {}
  WFO_DB = db
  GetLocale = locale and function() return locale end or REAL_LOCALE
  INSTALLED_ADDONS = installed or { WowForeverOptimizer = true }
  ENABLED_ADDONS = enabled
  local n = LoadAddon("WowForeverOptimizer")
  if before then before(n) end
  FireEvent("ADDON_LOADED", "WowForeverOptimizer"); FireEvent("PLAYER_LOGIN"); RunTimers()
  return n
end

-- 1) Le dossier et son .toc
local toc, order = {}, {}
for line in io.lines("WowForeverOptimizer/WowForeverOptimizer.toc") do
  if line:match("%.lua$") then toc[line] = true; order[#order + 1] = line end
  check(".toc : aucune dépendance à un autre dossier (" .. line .. ")", not line:match("^## *%a*Dep"))
end
local win = package.config:sub(1, 1) == "\\"
local p = io.popen(win and 'dir /b "WowForeverOptimizer\\*.lua"' or "ls WowForeverOptimizer")
local missing, n = {}, 0
for f in p:lines() do
  f = f:gsub("\r", "")
  if f:match("%.lua$") then n = n + 1; if not toc[f] then missing[#missing + 1] = f end end
end
p:close()
check(n .. " fichiers .lua, tous chargés par le .toc" .. (#missing > 0 and (" (manque : " .. table.concat(missing, ", ") .. ")") or ""),
  n > 40 and #missing == 0)
local pos = {}
for i, f in ipairs(order) do pos[f] = i end
check("textes anglais (Locale, QuestNames) chargés avant Core.lua", pos["Locale.lua"] and pos["QuestNames.lua"]
  and pos["Locale.lua"] < pos["Core.lua"] and pos["QuestNames.lua"] < pos["Core.lua"])
check("parties Mon personnage et Guilde chargées après la base (Modules.lua)", pos["Tooltip.lua"] > pos["Modules.lua"]
  and pos["HubGuilde.lua"] > pos["Modules.lua"] and pos["HubPerso.lua"] > pos["Hub.lua"])
local d = io.open("WowForeverOptimizer_Perso/WowForeverOptimizer_Perso.toc")
check("plus de dossier WowForeverOptimizer_Perso dans le dépôt", d == nil)
if d then d:close() end
-- Les anciens dossiers encore installés cherchent WFO_NS pour s'accrocher : l'addon ne le crée plus
local bad = {}
for _, f in ipairs(order) do
  for l in io.lines("WowForeverOptimizer/" .. f) do
    if l:gsub("%-%-.*$", ""):find("WFO_NS%s*=") then bad[#bad + 1] = f end
  end
end
check("WFO_NS jamais créé (anciens dossiers inertes)" .. (#bad > 0 and (" : " .. table.concat(bad, ", ")) or ""), #bad == 0)

-- 2) Tout (premier lancement)
local ns = boot(nil)
check("Tout : les deux parties tournent", ns.PersoLoaded() and ns.GuildLoaded() and ns:UsageMode() == "all")
check("Tout : fenêtre du donjon et listes de la guilde présentes", ns.UpdateDungeonWindow ~= nil and ns._GuildTabList ~= nil)
check("français sur un client sans langue imitée (tests)", ns.LANG == "fr")

-- 3) Guilde seulement : rien de « Mon personnage »
ns = boot({ usageMode = "guild" })
check("Guilde seulement : « Mon personnage » ne tourne pas", not ns.PersoLoaded() and ns.GuildLoaded() and ns:UsageMode() == "guild")
check("Guilde seulement : ni fenêtre du donjon ni onglet HV", ns.UpdateDungeonWindow == nil and ns.AHOnOpen ~= nil)
CHAT = {}
ns:ShowReport()
check("Guilde seulement : une fenêtre de « Mon personnage » demandée → explication, pas d'erreur",
  has(CHAT, "fait partie de « Mon personnage »"))
check("Guilde seulement : listes de la guilde présentes", ns._GuildTabList ~= nil)

-- 4) Mon personnage : rien de la guilde
ns = boot({ usageMode = "gear" })
check("Mon personnage : la partie Guilde ne tourne pas", ns.PersoLoaded() and not ns.GuildLoaded() and ns._GuildTabList == nil)
check("Mon personnage : fenêtre du donjon présente", ns.UpdateDungeonWindow ~= nil)
-- Nouveau choix : enregistré, appliqué au rechargement (la session garde le sien)
LAST_POPUP = nil
ns:SetUsageMode("guild")
check("nouveau choix : enregistré, rechargement proposé, session inchangée",
  WFO_DB.usageMode == "guild" and LAST_POPUP == "WFO_USAGE_RELOAD" and ns:UsageMode() == "gear" and not ns.GuildLoaded())
check("aucun dossier activé ni désactivé", next(ADDON_STATE) == nil)

-- 5) Une erreur dans une partie n'empêche pas les autres de tourner
local after = false
ns = boot({}, nil, nil, nil, function(n)
  n.DeferModule("perso", function() error("panne simulée") end)
  n.DeferModule("guild", function() after = true end)
end)
check("erreur dans une partie : la suivante tourne quand même", after and ns.PersoLoaded())

-- 6) Langue
ns = boot({}, "enUS")
check("client anglais : interface en anglais", ns.LANG == "en" and ns.Tr("Hôtel des ventes") == "Auction House")
check("noms anglais des quêtes disponibles", type(ns.QUEST_NAMES_EN) == "table" and ns.QUEST_NAMES_EN[2] ~= nil)
check("textes chargés puis rangés (plus de variable globale)", WFO_LOCALE == nil)
ns = boot({}, "frFR")
check("client français : interface en français, textes anglais libérés",
  ns.LANG == "fr" and ns.Tr("Hôtel des ventes") == "Hôtel des ventes" and ns.QUEST_NAMES_EN == nil and WFO_LOCALE == nil)
ns = boot({ lang = "fr", langV2 = true }, "enUS")
check("Réglages › Langue « Français » sur un client anglais : français", ns.LANG == "fr")
ns = boot({ lang = "en", langV2 = true }, "frFR")
check("Réglages › Langue « English » sur un client français : anglais", ns.LANG == "en")
-- Ancien module English coché (avant 3.9.4) : l'anglais reste, une seule fois (ensuite, le réglage compte)
ns = boot({}, "frFR", nil, { WowForeverOptimizer_English = true })
check("ancien module English coché : l'anglais est gardé", ns.LANG == "en" and WFO_DB.lang == "en" and WFO_DB.langV2)
ns = boot({ langV2 = true }, "frFR", nil, { WowForeverOptimizer_English = true })
check("déjà passé à 3.9.4 : l'ancien module ne décide plus", ns.LANG == "fr" and WFO_DB.lang == nil)

-- 7) Réglages › Langue
ns = boot({}, "frFR")
ns:ShowHub("settings")
local head, rows = false, {}
for _, r in ipairs(WFOHubFrame.rows) do
  if r._shown and r.isHead and tostring(r.head._text) == "Langue" then head = true end
  if r._shown and r.data and r.data.key and r.data.key:find("^lang:") then rows[r.data.key] = r end
end
check("Réglages : section « Langue » (Automatique, Français, English)", head and rows["lang:auto"] and rows["lang:fr"] and rows["lang:en"])
check("Automatique coché par défaut, langue du jeu indiquée", rows["lang:auto"] and rows["lang:auto"].data.toggle
  and tostring(rows["lang:auto"].data.sub):find("ton jeu : français", 1, true) ~= nil)
LAST_POPUP = nil
rows["lang:en"].data.onClick()
check("English choisi : enregistré, rechargement proposé", WFO_DB.lang == "en" and LAST_POPUP == "WFO_USAGE_RELOAD")
LAST_POPUP = nil
ns:SetLanguageChoice("auto")
check("retour à Automatique (client français, interface déjà en français) : pas de rechargement", WFO_DB.lang == nil and LAST_POPUP == nil)
ns:SetLanguageChoice("fr")
check("Français choisi sur un client français : enregistré, rien à recharger", WFO_DB.lang == "fr" and LAST_POPUP == nil)
-- Plus d'aide « coche le module English » dans les réglages
local src = io.open("WowForeverOptimizer/Hub.lua"):read("a")
check("plus de renvoi au module « Forever Optimizer · English »", not src:find("Forever Optimizer · English", 1, true))

-- 8) Anciens dossiers restés dans Interface\AddOns
local OLD = { WowForeverOptimizer = true, WowForeverOptimizer_Perso = true, WowForeverOptimizer_Guilde = true, WowForeverOptimizer_English = true }
ns = boot({ usageV2 = true }, nil, OLD, { WowForeverOptimizer_Perso = true, WowForeverOptimizer_Guilde = true })
local s = ADDON_STATE
check("anciens dossiers désactivés pour tous les personnages",
  s.WowForeverOptimizer_Perso and s.WowForeverOptimizer_Perso.on == false and s.WowForeverOptimizer_Perso.char == nil
  and s.WowForeverOptimizer_Guilde and s.WowForeverOptimizer_Guilde.on == false
  and s.WowForeverOptimizer_English and s.WowForeverOptimizer_English.on == false and s.WowForeverOptimizer == nil)
check("un message : tout est dans un seul addon, anciens dossiers à supprimer", has(CHAT, "Tout est maintenant dans un seul addon"))
check("ancien réglage « usageV2 » retiré", WFO_DB.usageV2 == nil)
ns = boot(WFO_DB, nil, OLD)
check("connexion suivante : plus de message", not has(CHAT, "Tout est maintenant dans un seul addon"))
ns = boot({}, nil, { WowForeverOptimizer = true })
check("anciens dossiers absents : rien à faire, aucun message",
  next(ADDON_STATE) == nil and not has(CHAT, "Tout est maintenant dans un seul addon"))

if fails > 0 then print("LUA ERROR " .. fails .. " échec(s)") os.exit(1) end
print("UN SEUL ADDON OK")
