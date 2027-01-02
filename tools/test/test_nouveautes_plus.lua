-- Fenêtre des nouveautés (12/12/2026) : les anciennes versions se relisent (« Autres versions »), et chaque point fort
-- qui donne une page a son bouton « Ouvrir » vers la fonction (page, onglet de la guilde ou réglage)
dofile("tools/test/wowmock.lua")
local fails = 0
local function check(label, ok, extra) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and extra ~= nil) and (" : " .. tostring(extra)) or "")); if not ok then fails = fails + 1 end end
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
VERSION = "3.16.0"
C_AddOns.GetAddOnMetadata = function(_, k) if k == "Version" then return VERSION end end
WFO_DB = { usageMode = "all", notesSeen = "3.10.3" }
ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers(); RunTimers()

-- Les notes gardées : plus que les quatre dernières versions
local vs = {}
for _, n in ipairs(ns.UPDATE_NOTES) do vs[#vs + 1] = n.v end
check("anciennes versions gardées dans l'addon (3.9.4 comprise)", #vs >= 6 and table.concat(vs, " "):find("3.9.4", 1, true) ~= nil, table.concat(vs, " "))
-- Le fichier en jeu est à jour avec les journaux
-- (« NUL » sous Linux serait un vrai fichier, au nom refusé par Windows)
local vide = package.config:sub(1, 1) == "\\" and "NUL" or "/dev/null"
local ok = os.execute("python -X utf8 tools/notes/notes.py lua --check > " .. vide .. " 2>&1") or os.execute("python3 -X utf8 tools/notes/notes.py lua --check > " .. vide .. " 2>&1")
check("UpdateNotes.lua à jour (notes.py lua --check)", ok == true or ok == 0)

-- Les pages des points forts
local n = 0
for _, note in ipairs(ns.UPDATE_NOTES) do for _, it in ipairs(note.fr) do if it.o then n = n + 1 end end end
check("des points forts donnent leur page", n >= 20, n)
check("page du jeu : ouvre la page", ns._NotesOpener("ah") ~= nil and ns._NotesOpener("g:map") ~= nil and ns._NotesOpener("settings:perso") ~= nil)
check("réglage : ouvre le réglage", ns._NotesOpener("set:arrow") ~= nil)
check("page ou réglage inconnu : pas de bouton", ns._NotesOpener("pasunepage") == nil and ns._NotesOpener("set:pasunreglage") == nil and ns._NotesOpener(nil) == nil)
PLAYER.class = "MAGE"
check("réglage qui ne concerne pas ce personnage (familier d'un mage) : pas de bouton", ns._NotesOpener("set:petAlert") == nil)
PLAYER.class = "HUNTER"

-- La fenêtre : bouton « Ouvrir » sur les cartes, et il ouvre la fonction
SlashCmdList.WFOPTIMIZER("notes")
local f = WFOUpdateNotesFrame
check("fenêtre ouverte sur ta version (3.16.0)", f._shown and f.shownV == "3.16.0", f.shownV)
local function notesOf(v) for _, n in ipairs(ns.UPDATE_NOTES) do if n.v == v then return n end end end
do
  -- (la 3.14.0 : les courses d'enchantement et la quête du libram ouvrent la page Équipement, le rappel son réglage)
  local go = {}
  -- (la 3.16.0 : tes fonctions et les accès aux raids ouvrent leur page ; « Un seul bouton » n'en a pas)
  for _, c in ipairs(f.cards) do if c._shown ~= false and c.item and c.item.o and c.openBtn.go ~= false then go[c.item.o] = (go[c.item.o] or 0) + 1 end end
  check("3.16.0 : trois points forts, deux boutons Ouvrir", #f.data.cards == 3 and go["features"] and go["attune"], #f.data.cards)
  ns:ShowUpdateNotes({ notesOf("3.15.2") })
  go = {}
  -- (la 3.15.2 : chemin sur la carte, menu, familiers, liste BiS, cibles et objectifs ouvrent leur page ou leur réglage)
  for _, c in ipairs(f.cards) do if c._shown ~= false and c.item and c.item.o and c.openBtn.go ~= false then go[c.item.o] = (go[c.item.o] or 0) + 1 end end
  local seen = ""
  for k in pairs(go) do seen = seen .. " " .. k end
  check("3.15.2 : six points forts, boutons Ouvrir", #f.data.cards == 6 and go["set:arrowPath"] and go["home"] and go["pets"] and go["gear"] and go["set:questFaces"] and go["set:goals"], #f.data.cards .. seen)
  ns:ShowUpdateNotes({ notesOf("3.15.1") })
  go = {}
  -- (la 3.15.1 : le tableau de bord de la guilde, l'onglet BiS et les donjons ouvrent leur page)
  for _, c in ipairs(f.cards) do if c._shown ~= false and c.item and c.item.o and c.openBtn.go ~= false then go[c.item.o] = (go[c.item.o] or 0) + 1 end end
  check("3.15.1 : trois points forts, boutons Ouvrir", #f.data.cards == 3 and go["guild"] and go["gear"] and go["instances"], #f.data.cards)
  ns:ShowUpdateNotes({ notesOf("3.15.0") })
  go = {}
  -- (la 3.15.0 : Où trouver, montures et mascottes, rondes, réputations et accueil ouvrent leur page)
  for _, c in ipairs(f.cards) do if c._shown ~= false and c.item and c.item.o and c.openBtn.go ~= false then go[c.item.o] = (go[c.item.o] or 0) + 1 end end
  check("3.15.0 : cinq points forts, boutons Ouvrir", #f.data.cards == 5 and go["find"] and go["collection"] and go["skull"] and go["reps"] and go["home"], #f.data.cards)
  ns:ShowUpdateNotes({ notesOf("3.14.0") })
  go = {}
  for _, c in ipairs(f.cards) do if c._shown ~= false and c.item and c.item.o and c.openBtn.go ~= false then go[c.item.o] = (go[c.item.o] or 0) + 1 end end
  check("3.14.0 : trois points forts, boutons Ouvrir", #f.data.cards == 3 and go["gear"] == 2 and go["set:ahShopHint"] == 1)
  -- (la 3.13.0 : BiS, rares, sacs pleins, « Tes objets », infobulle et macro du crâne ouvrent leur page ou leur réglage)
  ns:ShowUpdateNotes({ notesOf("3.13.0") })
  go = {}
  for _, c in ipairs(f.cards) do if c._shown ~= false and c.item and c.item.o and c.openBtn.go ~= false then go[c.item.o] = true end end
  check("3.13.0 : six points forts, boutons Ouvrir", #f.data.cards == 6 and go["gear"] and go["rares"] and go["set:bagsFull"] and go["set:reviewOpen"] and go["set:useQuest"] and go["set:skullMacro"])
end
-- (la 3.10.0 : la tournée de quêtes, retirée depuis, n'a plus de bouton Ouvrir)
ns:ShowUpdateNotes({ notesOf("3.10.0") })
do
  local tour
  for _, c in ipairs(f.cards) do if c._shown ~= false and c.item and c.item.o == "set:questTour" then tour = c end end
  check("3.10.0 : carte de la tournée de quêtes sans bouton Ouvrir", tour and (tour.openBtn._shown == false or tour.openBtn.go == false), tour and tostring(tour.openBtn.go))
end
-- (les cartes de la 3.10.1 : chacune ouvre son réglage, coupé au départ)
ns:ShowUpdateNotes({ notesOf("3.10.1") })
do
  local chart
  for _, c in ipairs(f.cards) do if c._shown ~= false and c.item and c.item.o == "set:ahChart" then chart = c end end
  check("3.10.1 : carte du graphique des prix, bouton Ouvrir", chart and chart.openBtn.go ~= false)
  if chart then chart.openBtn._scripts.OnClick(chart.openBtn); RunTimers() end
  check("Ouvrir : le réglage du graphique s'affiche", WFOHubFrame and WFOHubFrame.page == "settings" and ns._ConfortPage.focus == "ahChart", tostring(ns._ConfortPage.focus))
end
-- (la carte de la 3.10.3 : le gain sur les jets, sous « Étoile et flèche sur les jets »)
ns:ShowUpdateNotes({ notesOf("3.10.3") })
do
  local who
  for _, c in ipairs(f.cards) do if c._shown ~= false and c.item and c.item.o == "set:rollWho" then who = c end end
  check("3.10.3 : carte du gain sur les jets, bouton Ouvrir", who and who.openBtn.go ~= false)
  if who then who.openBtn._scripts.OnClick(who.openBtn); RunTimers() end
  -- (sous-option d'un réglage coupé au départ : la page montre son réglage parent, à allumer d'abord)
  local foc = ns._ConfortPage.focus
  check("Ouvrir : le réglage du gain s'affiche", WFOHubFrame and WFOHubFrame.page == "settings" and (foc == "rollWho" or foc == "rollMarks"), tostring(foc))
end
-- (les cartes de la 3.9.10 : un réglage et un onglet de la guilde)
local N3910
for _, n in ipairs(ns.UPDATE_NOTES) do if n.v == "3.9.10" then N3910 = n end end
ns:ShowUpdateNotes({ N3910 })
local first = f.cards[1]
check("carte « Une flèche vers ta quête » : bouton Ouvrir", first.item.c == "Une flèche vers ta quête" and first.openBtn._shown ~= false and first.openBtn.go ~= false)
first.openBtn._scripts.OnClick(first.openBtn); RunTimers()
check("Ouvrir : la fenêtre se ferme, le réglage de la flèche s'affiche", not f._shown and WFOHubFrame and WFOHubFrame.page == "settings" and ns._ConfortPage.focus == "arrow",
  tostring(WFOHubFrame and WFOHubFrame.page) .. " " .. tostring(ns._ConfortPage.focus))
ns:ShowUpdateNotes({ N3910 })
local pvp
for _, c in ipairs(f.cards) do if c._shown ~= false and c.item and c.item.o == "g:pvp" then pvp = c end end
check("carte du classement PvP : bouton Ouvrir", pvp and pvp.openBtn.go ~= false)
if pvp then pvp.openBtn._scripts.OnClick(pvp.openBtn); RunTimers() end
check("Ouvrir : l'onglet PvP de la guilde", WFOHubFrame.page == "guild" and WFOHubFrame.gtab == "pvp", tostring(WFOHubFrame.gtab))

-- « Autres versions » : la liste des versions parues, et une ancienne se relit
SlashCmdList.WFOPTIMIZER("notes")
check("bouton « Autres versions » visible", f.versions._shown ~= false)
local picked, entries
local real = ns._OpenChoiceMenu
ns._OpenChoiceMenu = function(anchor, list, onPick, cur) entries, picked = list, onPick end
f.versions._scripts.OnClick(f.versions)
check("liste : chaque version gardée, la tienne marquée", entries and #entries == #vs and entries[1][2]:find("3.16.0", 1, true) and entries[1][2]:find("la tienne", 1, true) ~= nil,
  entries and entries[1][2])
picked("3.9.8"); RunTimers()
check("version choisie : ses notes seules", f._shown and f.shownV == "3.9.8" and tostring(f.sub._text):find("3.9.8", 1, true) and not tostring(f.sub._text):find("Depuis", 1, true),
  tostring(f.sub._text))
local titles = {}
for _, c in ipairs(f.data.cards) do titles[#titles + 1] = c.c or c.t end
check("ses points forts", table.concat(titles, "|"):find("Métiers refaits", 1, true) ~= nil, table.concat(titles, "|"))
ns._OpenChoiceMenu = nil
f.versions._scripts.OnClick(f.versions)
check("sans liste déroulante : la version d'avant", f.shownV == "3.9.7", f.shownV)
ns._OpenChoiceMenu = real

-- En anglais : mêmes pages
ns.LANG = "en"
ns:ShowUpdateNotes({ N3910 })
check("en anglais : la carte garde sa page", f.cards[1].item.o == "set:arrow" and f.cards[1].openBtn.go ~= false)
ns.LANG = "fr"

if fails > 0 then print("LUA ERROR " .. fails .. " échec(s)"); os.exit(1) end
print("NOUVEAUTÉS PLUS OK")
