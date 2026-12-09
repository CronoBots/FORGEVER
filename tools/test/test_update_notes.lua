-- Fenêtre des nouveautés (WhatsNew.lua) : une seule fois par version, à la première connexion après une mise à
-- jour, dans la langue de l'interface, avec tout ce qui a changé depuis la version qu'avait le joueur ; rien à une
-- nouvelle installation (la bienvenue s'ouvre) ; /wfo notes la rouvre ; un réglage l'empêche de s'ouvrir seule.
dofile("tools/test/wowmock.lua")
local fails = 0
local function check(label, ok) print((ok and "OK     " or "ÉCHEC  ") .. label); if not ok then fails = fails + 1 end end
VERSION = "3.9.5"
C_AddOns.GetAddOnMetadata = function(_, k) if k == "Version" then return VERSION end end

-- Une connexion : sauvegarde donnée, addon chargé à neuf, minuteries jouées
local function login(db)
  EVENT_FRAMES, TIMERS = {}, {}
  WFO_DB = db
  if WFOUpdateNotesFrame then WFOUpdateNotesFrame:Hide() end
  if WFOWelcomeFrame then WFOWelcomeFrame:Hide() end
  ns = LoadAddon("WowForeverOptimizer")
  FireEvent("ADDON_LOADED", "WowForeverOptimizer"); FireEvent("PLAYER_LOGIN"); RunTimers()
  return ns
end
local function shown() return WFOUpdateNotesFrame and WFOUpdateNotesFrame._shown or false end
local function text()
  local t = {}
  for _, p in ipairs(WFOUpdateNotesFrame.pool) do if p.text._shown ~= false then t[#t + 1] = tostring(p.text._text) end end
  return table.concat(t, "\n")
end

local ns = login(nil)
check("nouvelle installation : bienvenue, pas de nouveautés", WFOWelcomeFrame and WFOWelcomeFrame._shown and not shown())
check("nouvelle installation : version notée", WFO_DB.notesSeen == "3.9.5")

ns = login({ usageMode = "all", notesSeen = "3.9.4" })
check("mise à jour 3.9.4 → 3.9.5 : fenêtre ouverte", shown())
check("titre et version", tostring(WFOUpdateNotesFrame.title._text):find("FORGEVER", 1, true) and tostring(WFOUpdateNotesFrame.sub._text):find("3.9.5", 1, true))
local fr = text()
check("notes françaises de la 3.9.5 (groupes et puces)", fr:find("Nouveautés", 1, true) and fr:find("Nouveau nom : FORGEVER", 1, true) and fr:find("Corrections", 1, true))
check("pas les notes de la 3.9.4 (déjà vues)", not fr:find("Version 3.9.4", 1, true))
check("version vue notée", WFO_DB.notesSeen == "3.9.5")

ns = login(WFO_DB)
check("connexion suivante : plus de fenêtre", not shown())

ns = login({ usageMode = "all", notesSeen = "3.9.3", lang = "en" })
local en = text()
check("depuis 3.9.3, en anglais : 3.9.5 puis 3.9.4", en:find("Version 3.9.5", 1, true) and en:find("Version 3.9.4", 1, true)
  and en:find("New name: FORGEVER", 1, true) and en:find("One single addon", 1, true) and en:find("Version 3.9.5", 1, true) < en:find("Version 3.9.4", 1, true))
check("anglais : pas de notes françaises", not en:find("Nouveau nom", 1, true) and not en:find("Nouveautés", 1, true))
check("anglais : « depuis ta version » traduit", tostring(WFOUpdateNotesFrame.sub._text):find("Since your version 3.9.3", 1, true))

ns = login({ usageMode = "all" })
check("joueur d'avant la fenêtre (rien de noté) : notes de la version installée", shown() and text():find("Nouveau nom", 1, true))

ns = login({ usageMode = "all", notesSeen = "3.9.4", opts = { updateNotes = false } })
check("réglage coupé : pas de fenêtre, version notée quand même", not shown() and WFO_DB.notesSeen == "3.9.5")
SlashCmdList.WFOPTIMIZER("notes")
check("/wfo notes : la fenêtre s'ouvre quand même", shown() and text():find("Nouveau nom", 1, true))
WFOUpdateNotesFrame:Hide()
SlashCmdList.WFOPTIMIZER("nouveautés")
check("/wfo nouveautés aussi", shown())

VERSION = "3.9.4"
ns = login({ usageMode = "all", notesSeen = "3.9.5" })
check("retour à une version plus ancienne : rien, version notée", not shown() and WFO_DB.notesSeen == "3.9.4")

-- Les notes de la version du .toc sont dans l'addon (elles sont générées depuis les journaux : notes.py lua --check)
local toc = io.open("WowForeverOptimizer/WowForeverOptimizer.toc"):read("a")
local tv = toc:match("## Version: *([%d%.]+)")
local has = false
for _, n in ipairs(ns.UPDATE_NOTES or {}) do if n.v == tv and #(n.fr or {}) > 0 and #(n.en or {}) > 0 then has = true end end
check("notes en jeu pour la version du .toc (" .. tostring(tv) .. "), en français et en anglais", has)
ns:ShowHub("settings")
local keys = {}
for _, r in ipairs(WFOHubFrame.rows) do if r._shown and not r.isHead and r.data and r.data.key then keys[r.data.key] = r.data end end
check("réglage « Nouveautés après une mise à jour » dans les réglages", keys["opt:updateNotes"] ~= nil)
WFOHubFrame.versionButton._scripts.OnClick(WFOHubFrame.versionButton)
check("clic sur le numéro de version : les nouveautés", shown())
if fails > 0 then print("LUA ERROR " .. fails .. " échec(s)") os.exit(1) else print("OK fenêtre des nouveautés") end
