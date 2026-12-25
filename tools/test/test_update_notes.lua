-- Fenêtre des nouveautés (WhatsNew.lua) : une seule fois par version, à la première connexion après une mise à
-- jour, dans la langue de l'interface, avec tout ce qui a changé depuis la version qu'avait le joueur ; rien à une
-- nouvelle installation (la bienvenue s'ouvre) ; /wfo notes la rouvre ; un réglage l'empêche de s'ouvrir seule.
dofile("tools/test/wowmock.lua")
local fails = 0
local function check(label, ok) print((ok and "OK     " or "ÉCHEC  ") .. label); if not ok then fails = fails + 1 end end
VERSION = "3.9.5"
C_AddOns.GetAddOnMetadata = function(_, k) if k == "Version" then return VERSION end end

-- Une connexion : sauvegarde donnée, addon chargé à neuf, minuteries jouées
-- L'addon garde les quatre dernières versions : la 3.9.5, et une plus ancienne sans points forts, sont ajoutées ici pour les essais
local V395 = dofile("tools/test/notes_395.lua")
local OLD = { v = "3.9.4", fr = { { g = 1, t = "Après cette mise à jour, quitte et relance complètement le jeu", d = "La liste des fichiers a changé." },
  { g = 2, t = "Un seul addon", d = "Tout est réuni en un seul dossier." }, { g = 4, t = "Infobulle des PNJ", d = "Plus d'erreurs en combat." } },
  en = { { g = 1, t = "After this update, fully exit and restart the game", d = "The file list changed." },
  { g = 2, t = "One single addon", d = "Everything is now one folder." }, { g = 4, t = "NPC tooltips", d = "No more errors in combat." } } }
local function login(db)
  EVENT_FRAMES, TIMERS = {}, {}
  WFO_DB = db
  if WFOUpdateNotesFrame then WFOUpdateNotesFrame:Hide() end
  if WFOWelcomeFrame then WFOWelcomeFrame:Hide() end
  ns = LoadAddon("FORGEVER"); ns._NoRestartCheck = true -- (versions anciennes simulées : pas la question « relance le jeu »)
  do
    local has = {}
    for _, n in ipairs(ns.UPDATE_NOTES) do has[n.v] = true end
    for _, n in ipairs({ V395, OLD }) do if not has[n.v] then ns.UPDATE_NOTES[#ns.UPDATE_NOTES + 1] = n end end
  end
  FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
  return ns
end
local function shown() return WFOUpdateNotesFrame and WFOUpdateNotesFrame._shown or false end
-- Texte visible de la fenêtre : textes des cadres affichés (cartes, lignes, bandeau) et intitulés affichés
local function text()
  local f, out = WFOUpdateNotesFrame, {}
  for _, e in ipairs(f.texts) do
    local vis = (e.owner == f.content) and e.fs._shown ~= false or (e.owner ~= f.content and e.owner._shown ~= false)
    if vis and e.fs._text then out[#out + 1] = tostring(e.fs._text) end
  end
  return table.concat(out, "\n")
end
-- Clic sur une des lignes repliées (« autres changements », « corrections »)
local function unfold(key) local t = WFOUpdateNotesFrame.toggles[key]; t._scripts.OnClick(t) end

local ns = login(nil)
check("nouvelle installation : bienvenue, pas de nouveautés", WFOWelcomeFrame and WFOWelcomeFrame._shown and not shown())
check("nouvelle installation : version notée", WFO_DB.notesSeen == "3.9.5")

ns = login({ usageMode = "all", notesSeen = "3.9.4" })
check("mise à jour 3.9.4 → 3.9.5 : fenêtre ouverte", shown())
check("titre et version", tostring(WFOUpdateNotesFrame.title._text) == "Quoi de neuf" and tostring(WFOUpdateNotesFrame.sub._text):find("FORGEVER", 1, true)
  and tostring(WFOUpdateNotesFrame.sub._text):find("3.9.5", 1, true))
local fr = text()
check("en haut, ce qu'il faut faire", fr:find("quitte et relance complètement le jeu", 1, true) and WFOUpdateNotesFrame.banner._shown ~= false)
local d = WFOUpdateNotesFrame.data
check("points forts : 6 cartes, titre court et une phrase", #d.cards == 6 and fr:find("Les points forts", 1, true)
  and fr:find("Carte de la guilde", 1, true) and fr:find("Tes guildiens en ligne sur la carte", 1, true) and fr:find("Objets reçus à l'écran", 1, true))
check("cartes : logo de l'addon ou icône du jeu", d.cards[1].i == "logo" and d.cards[2].i == "INV_Misc_Map_01")
check("épuré : pas les longs paragraphes", not fr:find("la carte d'Azeroth (ou d'un continent)", 1, true) and not fr:find("Spés coupées", 1, true)
  and not fr:find("Menu plus clair", 1, true))
check("le reste replié sur deux lignes", fr:find(#d.more .. " autres changements", 1, true) and fr:find(#d.fixes .. " corrections", 1, true) and #d.fixes >= 3)
unfold("fixes")
fr = text()
check("« corrections » dépliée : un titre par ligne", fr:find("Spés coupées", 1, true) and fr:find("Cooldowns sur le bon personnage", 1, true)
  and not fr:find("Menu plus clair", 1, true))
unfold("more")
fr = text()
check("« autres changements » dépliée", fr:find("Menu plus clair", 1, true))
unfold("fixes")
check("repliée de nouveau", not text():find("Spés coupées", 1, true))
local row
for _, r in ipairs(WFOUpdateNotesFrame.rows) do if r._shown ~= false and r.item and r.item.t:find("Menu plus clair", 1, true) then row = r end end
GameTooltip.lines = nil
row._scripts.OnEnter(row)
check("détail au survol d'une ligne", row and row.item.d:find("onglets", 1, true) ~= nil)
check("pas les notes de la 3.9.4 (déjà vues)", not fr:find("Un seul addon", 1, true))
check("version vue notée", WFO_DB.notesSeen == "3.9.5")

-- Police encore en chargement à l'ouverture (vu en jeu : cartes et bandeau vides) : police et texte reposés un
-- instant après l'affichage, comme la fenêtre principale
local P = getmetatable(UIParent)
local setText, setFont = rawget(P, "SetText"), rawget(P, "SetFont")
rawset(P, "SetText", function(self, t) self._text = t; local l = rawget(self, "_log") or {}; l[#l + 1] = t; rawset(self, "_log", l) end)
rawset(P, "SetFont", function(self) rawset(self, "_fonts", (rawget(self, "_fonts") or 0) + 1); return true end)
ns = login({ usageMode = "all", notesSeen = "3.9.4" })
local F = WFOUpdateNotesFrame
local function redrawn(fs, want)
  local log = rawget(fs, "_log") or {}
  for i = 1, #log - 1 do if log[i] == " " and log[i + 1] == want then return true end end
  return false
end
local c1 = F.cards[1]
check("titre et phrase des cartes reposés après l'affichage (police rechargée)", redrawn(c1.title, c1.item.c or c1.item.t)
  and redrawn(c1.short, c1.item.s) and (rawget(c1.title, "_fonts") or 0) >= 2)
check("bandeau « Important » reposé aussi", redrawn(F.banner.title, F.data.important[1].t))
check("textes toujours là après le rafraîchissement", text():find("Carte de la guilde", 1, true) ~= nil and tostring(c1.short._text) == c1.item.s)
rawset(P, "SetText", setText); rawset(P, "SetFont", setFont)
F:Hide()

ns = login(WFO_DB)
check("connexion suivante : plus de fenêtre", not shown())

ns = login({ usageMode = "all", notesSeen = "3.9.3", lang = "en" })
local en = text()
check("depuis 3.9.3, en anglais : points forts de la 3.9.5, le reste replié", en:find("New name: FORGEVER", 1, true) and en:find("Guild map", 1, true)
  and en:find("Highlights", 1, true) and en:find("more changes", 1, true) and en:find("fixes", 1, true) and not en:find("One single addon", 1, true))
check("un seul « Important » (le plus récent)", #WFOUpdateNotesFrame.data.important == 1 and en:find("a new folder", 1, true))
unfold("more")
en = text()
check("dépliée : les changements de la 3.9.4 aussi", en:find("One single addon", 1, true) ~= nil)
check("anglais : pas de notes françaises", not en:find("Nouveau nom", 1, true) and not en:find("Nouveautés", 1, true) and not en:find("Les points forts", 1, true))
check("anglais : « depuis ta version » traduit", tostring(WFOUpdateNotesFrame.sub._text):find("Since your version 3.9.3", 1, true))

ns = login({ usageMode = "all" })
check("joueur d'avant la fenêtre (rien de noté) : notes de la version installée", shown() and text():find("Nouveau nom", 1, true))
-- Anciennes notes sans points forts : la liste des changements est ouverte d'elle-même
local n394
for _, n in ipairs(ns.UPDATE_NOTES) do if n.v == "3.9.4" then n394 = n end end
ns:ShowUpdateNotes({ n394 })
check("notes sans points forts (3.9.4) : liste ouverte, rien de vide", #WFOUpdateNotesFrame.data.cards == 0 and text():find("Un seul addon", 1, true) ~= nil)
WFOUpdateNotesFrame:Hide()

ns = login({ usageMode = "all", notesSeen = "3.9.4", opts = { updateNotes = false } })
check("réglage coupé : pas de fenêtre, version notée quand même", not shown() and WFO_DB.notesSeen == "3.9.5")
SlashCmdList.WFOPTIMIZER("notes")
check("/wfo notes : la fenêtre s'ouvre quand même (notes les plus récentes)", shown()
  and tostring(WFOUpdateNotesFrame.sub._text):find(ns.UPDATE_NOTES[1].v, 1, true) ~= nil)
WFOUpdateNotesFrame:Hide()
SlashCmdList.WFOPTIMIZER("nouveautés")
check("/wfo nouveautés aussi", shown())

VERSION = "3.9.4"
ns = login({ usageMode = "all", notesSeen = "3.9.5" })
check("retour à une version plus ancienne : rien, version notée", not shown() and WFO_DB.notesSeen == "3.9.4")
SlashCmdList.WFOPTIMIZER("notes")
check("/wfo notes avant la publication (.toc 3.9.4) : les notes à venir, « depuis ta version 3.9.4 »", shown()
  and tostring(WFOUpdateNotesFrame.sub._text):find(ns.UPDATE_NOTES[1].v, 1, true) and tostring(WFOUpdateNotesFrame.sub._text):find("3.9.4", 1, true)
  and #WFOUpdateNotesFrame.data.cards == 6)
WFOUpdateNotesFrame:Hide()

-- 3.9.7 (correctifs, sans points forts) : depuis la 3.9.5, la liste courte ouverte d'elle-même ; depuis la 3.9.4
-- (la plupart des joueurs), les points forts de la 3.9.5, son conseil « Important », puis les correctifs de la 3.9.7
VERSION = "3.9.7"
ns = login({ usageMode = "all", notesSeen = "3.9.5" })
local t96 = text()
check("3.9.5 → 3.9.7 : fenêtre ouverte, pas de cartes, changements et corrections ouverts", shown() and #WFOUpdateNotesFrame.data.cards == 0
  and t96:find("Membres à mettre à jour", 1, true) and t96:find("Fenêtre des nouveautés", 1, true)
  and t96:find("Cadres du personnage, du familier et de la cible", 1, true))
check("3.9.5 → 3.9.7 : pas de « quitte et relance » (rien à faire)", #WFOUpdateNotesFrame.data.important == 0)
check("3.9.7 : plus de carte « Portraits 3D » nulle part", not t96:find("Portraits 3D", 1, true))
WFOUpdateNotesFrame:Hide()
ns = login({ usageMode = "all", notesSeen = "3.9.4" })
local d94 = WFOUpdateNotesFrame.data
local cardsTxt = {}
for _, c in ipairs(d94.cards) do cardsTxt[#cardsTxt + 1] = c.c or c.t end
cardsTxt = table.concat(cardsTxt, " | ")
check("3.9.4 → 3.9.7 : les 6 points forts de la 3.9.5, sans les portraits 3D", #d94.cards == 6 and cardsTxt:find("Vitrine 3D", 1, true)
  and not cardsTxt:find("Portraits 3D", 1, true))
check("3.9.4 → 3.9.7 : « quitte et relance » de la 3.9.5 gardé, sous-titre 3.9.7 depuis 3.9.4", #d94.important == 1
  and tostring(WFOUpdateNotesFrame.sub._text):find("3.9.7", 1, true) and tostring(WFOUpdateNotesFrame.sub._text):find("3.9.4", 1, true))
WFOUpdateNotesFrame:Hide()

-- 3.9.8 : depuis la 3.9.7, ses six points forts et « quitte et relance » (nouveaux fichiers) ; depuis la 3.9.4, les siens
-- passent avant ceux de la 3.9.5
VERSION = "3.9.8"
for _, from in ipairs({ "3.9.7", "3.9.4" }) do
  ns = login({ usageMode = "all", notesSeen = from })
  local d, t = WFOUpdateNotesFrame.data, {}
  for _, c in ipairs(d.cards) do t[#t + 1] = c.c or c.t end
  t = table.concat(t, " | ")
  check(from .. " → 3.9.8 : six points forts, ceux de la 3.9.8", shown() and #d.cards == 6 and t:find("Métiers refaits", 1, true) == 1
    and t:find("Une seule recherche", 1, true) and not t:find("Vitrine 3D", 1, true))
  check(from .. " → 3.9.8 : un seul conseil « quitte et relance »", #d.important == 1 and d.important[1].d:find("nouveaux fichiers", 1, true) ~= nil)
  WFOUpdateNotesFrame:Hide()
end

-- 3.9.9 : depuis la 3.9.8, ses six points forts et rien à relancer (aucun nouveau fichier) ; depuis la 3.9.7, le conseil
-- « quitte et relance » de la 3.9.8 reste
VERSION = "3.9.9"
for _, from in ipairs({ "3.9.8", "3.9.7" }) do
  ns = login({ usageMode = "all", notesSeen = from })
  local d, t = WFOUpdateNotesFrame.data, {}
  for _, c in ipairs(d.cards) do t[#t + 1] = c.c or c.t end
  t = table.concat(t, " | ")
  check(from .. " → 3.9.9 : six points forts, ceux de la 3.9.9", shown() and #d.cards == 6 and t:find("Tout acheter", 1, true) == 1
    and t:find("Chat de guilde", 1, true) and t:find("Discussion tranquille", 1, true) and not t:find("Métiers refaits", 1, true))
  check(from .. " → 3.9.9 : « quitte et relance » seulement si la 3.9.8 a été sautée", #d.important == (from == "3.9.8" and 0 or 1))
  WFOUpdateNotesFrame:Hide()
end

-- 3.9.10 : elle vient après la 3.9.9 (dix, pas un), ses six points forts d'abord ; elle avait de nouveaux fichiers :
-- « quitte et relance » (ajouté après coup à ses notes)
VERSION = "3.9.10"
ns = login({ usageMode = "all", notesSeen = "3.9.9" })
do
  local d, t = WFOUpdateNotesFrame.data, {}
  for _, c in ipairs(d.cards) do t[#t + 1] = c.c or c.t end
  t = table.concat(t, " | ")
  check("3.9.9 → 3.9.10 : six points forts, ceux de la 3.9.10", shown() and #d.cards == 6 and t:find("Une flèche vers ta quête", 1, true) == 1
    and t:find("Les nouveaux raids", 1, true) and not t:find("Tout acheter", 1, true))
  check("3.9.9 → 3.9.10 : quitte et relance (nouveaux fichiers)", #d.important == 1 and d.important[1].d:find("nouveaux fichiers", 1, true) ~= nil)
  WFOUpdateNotesFrame:Hide()
end

-- 3.10.0 : ses six points forts, et « quitte et relance » (nouveaux fichiers)
VERSION = "3.10.0"
ns = login({ usageMode = "all", notesSeen = "3.9.10" })
do
  local d, t = WFOUpdateNotesFrame.data, {}
  for _, c in ipairs(d.cards) do t[#t + 1] = c.c or c.t end
  t = table.concat(t, " | ")
  check("3.9.10 → 3.10.0 : six points forts, ceux de la 3.10.0", shown() and #d.cards == 6 and t:find("Talents pour toutes les classes", 1, true) == 1
    and t:find("Hôtel des ventes", 1, true) and not t:find("Une flèche vers ta quête", 1, true), t)
  check("3.9.10 → 3.10.0 : quitte et relance", #d.important == 1 and d.important[1].d:find("nouveaux fichiers", 1, true) ~= nil)
  WFOUpdateNotesFrame:Hide()
end
ns = login({ usageMode = "all", notesSeen = "3.10.0" })
check("3.10.0 déjà vue : rien ne s'ouvre", not shown())

-- Nouveaux fichiers depuis la version publiée d'avant (son étiquette git) : les notes de la version du .toc disent de
-- quitter et relancer le jeu (oublié pour la 3.9.10)
do
  local function lines(txt)
    local set = {}
    for l in (txt or ""):gmatch("[^\r\n]+") do if l:match("%.lua$") or l:match("%.xml$") then set[l] = true end end
    return set
  end
  local cur = io.open("FORGEVER/FORGEVER.toc"):read("a")
  local curV = cur:match("## Version: *([%d%.]+)")
  -- (« nul » sous Linux serait un vrai fichier, au nom refusé par Windows)
  local vide = package.config:sub(1, 1) == "\\" and "nul" or "/dev/null"
  -- (publication en cours, release.yml : l'étiquette de cette version peut déjà exister sans qu'elle soit publiée)
  local aPublier = os.getenv("VERSION_A_PUBLIER") == "1"
  local tags = io.popen("git tag --list \"v*\" --sort=-v:refname 2>" .. vide)
  local prev, published = nil, false
  for tg in (tags and tags:read("a") or ""):gmatch("[^\r\n]+") do
    -- (version du .toc déjà publiée : les fichiers ajoutés depuis iront dans la suivante, vérifiés quand elle sera prête)
    if tg == "v" .. curV and not aPublier then published = true end
    if tg ~= "v" .. curV and not prev then prev = not published and tg or false end
  end
  if tags then tags:close() end
  local old = prev and io.popen("git show " .. prev .. ":FORGEVER/FORGEVER.toc 2>" .. vide)
  local oldTxt = old and old:read("a") or ""
  if old then old:close() end
  if oldTxt ~= "" then
    local was, added = lines(oldTxt), 0
    for f in pairs(lines(cur)) do if not was[f] then added = added + 1 end end
    local imp = false
    for _, n in ipairs(ns.UPDATE_NOTES or {}) do
      if n.v == curV then for _, x in ipairs(n.fr or {}) do if x.g == 1 and tostring(x.d or ""):find("nouveaux fichiers", 1, true) then imp = true end end end
    end
    check("nouveaux fichiers depuis " .. prev .. " (" .. added .. ") : « quitte et relance » dans les notes de la " .. curV, added == 0 or imp)
  else
    print(published and ("(version " .. curV .. " déjà publiée : les fichiers ajoutés seront vérifiés avec la suivante)") or "(pas d'étiquette git lisible : comparaison du .toc sautée)")
  end
end

-- Les notes de la version du .toc sont dans l'addon (elles sont générées depuis les journaux : notes.py lua --check)
local toc = io.open("FORGEVER/FORGEVER.toc"):read("a")
local tv = toc:match("## Version: *([%d%.]+)")
local has = false
for _, n in ipairs(ns.UPDATE_NOTES or {}) do if n.v == tv and #(n.fr or {}) > 0 and #(n.en or {}) > 0 then has = true end end
check("notes en jeu pour la version du .toc (" .. tostring(tv) .. "), en français et en anglais", has)
ns:ShowHub("settings")
local _, keys = SettingsShown(ns)
check("réglage « Nouveautés après une mise à jour » dans les réglages", keys.updateNotes ~= nil)
WFOHubFrame.versionButton._scripts.OnClick(WFOHubFrame.versionButton)
check("clic sur le numéro de version : les nouveautés", shown())
if fails > 0 then print("LUA ERROR " .. fails .. " échec(s)") os.exit(1) else print("OK fenêtre des nouveautés") end
