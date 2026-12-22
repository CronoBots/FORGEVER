-- Nouveau nom de dossier (3.9.5) : FORGEVER au lieu de WowForeverOptimizer. Le jeu range la sauvegarde sous le nom du
-- dossier : à la première connexion sous FORGEVER (pas encore de FORGEVER.lua), l'addon charge une fois le petit
-- dossier WowForeverOptimizer (sans code, chargé à la demande) pour reprendre l'ancienne sauvegarde ; ensuite plus jamais.
dofile("tools/test/wowmock.lua")
local fails = 0
local function check(label, ok) print((ok and "OK     " or "ÉCHEC  ") .. label); if not ok then fails = fails + 1 end end
local function read(p) local f = assert(io.open(p, "rb")); local s = f:read("*a"); f:close(); return s end
local function field(toc, k) return toc:match("\n## " .. k .. ": *([^\r\n]*)") end

-- Les deux dossiers du paquet
local main, old = read("FORGEVER/FORGEVER.toc"), read("WowForeverOptimizer/WowForeverOptimizer.toc")
check("même version dans les deux dossiers", field(main, "Version") and field(main, "Version") == field(old, "Version"))
check("même version du jeu dans les deux dossiers", field(main, "Interface") == field(old, "Interface"))
check("FORGEVER : sauvegarde WFO_DB, logo dans son dossier", field(main, "SavedVariables") == "WFO_DB"
  and field(main, "IconTexture") == "Interface\\AddOns\\FORGEVER\\Media\\logo")
check("ancien dossier : chargé à la demande, déclare l'ancienne sauvegarde", field(old, "LoadOnDemand") == "1"
  and field(old, "SavedVariables") == "WFO_DB")
local code = read("WowForeverOptimizer/Sauvegarde.lua"):gsub("%-%-[^\n]*", ""):gsub("%s", "")
check("ancien dossier : aucun code", code == "")
local lua = {}
for line in old:gmatch("[^\r\n]+") do if not line:match("^##") then lua[#lua + 1] = line end end
check("ancien dossier : un seul fichier, sans code", #lua == 1 and lua[1] == "Sauvegarde.lua")
local pkg = read(".pkgmeta")
check("paquet : FORGEVER-vX.Y.Z.zip avec les deux dossiers", pkg:find("\npackage%-as: FORGEVER") ~= nil
  and pkg:find("FORGEVER/FORGEVER: FORGEVER", 1, true) ~= nil
  and pkg:find("FORGEVER/WowForeverOptimizer: WowForeverOptimizer", 1, true) ~= nil)
check("publication : version lue dans FORGEVER/FORGEVER.toc", read(".github/workflows/release.yml"):find("FORGEVER/FORGEVER.toc", 1, true) ~= nil)
local wf = read(".github/workflows/release.yml")
check("publication : une par jour, sauf case « forcer » cochée au lancement manuel (jamais sur un push)",
  wf:find("force_today:", 1, true) ~= nil and wf:find("default: false", 1, true) ~= nil
  and wf:find('[ "$GITHUB_EVENT_NAME" = "workflow_dispatch" ] && [ "$FORCE_TODAY" = "true" ]', 1, true) ~= nil)
check("publication : étiquette forcée seulement par la ligne « Publication forcée : » datée du jour",
  wf:find('[ "$GITHUB_REF_TYPE" = "tag" ] && git log -1 --format=%B "$GITHUB_SHA"', 1, true) ~= nil
  and wf:find('grep -qxF "Publication forcée : $today"', 1, true) ~= nil)
check("publication : zip court FORGEVER-vX.Y.Z.zip, affiché vX.Y.Z (sans « -forever »)",
  read(".github/workflows/release.yml"):find([[args: '-n "{package-name}-{project-version}:{project-version}"']], 1, true) ~= nil)
-- Aucun chemin d'image vers l'ancien dossier
local bad = {}
for line in io.lines("FORGEVER/FORGEVER.toc") do
  if line:match("%.lua$") then
    local s = read("FORGEVER/" .. line)
    if s:find("AddOns\\\\WowForeverOptimizer", 1, true) then bad[#bad + 1] = line end
  end
end
check("aucun chemin vers Interface\\AddOns\\WowForeverOptimizer (" .. table.concat(bad, ", ") .. ")", #bad == 0)

-- Une connexion : l'ancien dossier imité (LoadAddOn lit sa sauvegarde dans WFO_DB). Vraie première connexion : pas de
-- sauvegarde imitée par wowmock
NEW_PLAYER = true
local calls
local function login(db, oldFile, state)
  EVENT_FRAMES, TIMERS = {}, {}
  calls = {}
  WFO_DB = db
  C_AddOns.LoadAddOn = function(n)
    calls[#calls + 1] = n
    if n ~= "WowForeverOptimizer" then return false, "MISSING" end
    if oldFile == nil then return false, "MISSING" end
    if state == "off" then return false, "DISABLED" end
    WFO_DB = oldFile
    return true
  end
  C_AddOns.EnableAddOn = function(n) if n == "WowForeverOptimizer" then state = "on" end end
  local ns = LoadAddon("FORGEVER")
  FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
  return ns
end

-- 1. Première connexion sous FORGEVER : l'ancienne sauvegarde est reprise
local old1 = { usageMode = "both", opts = { minimap = false }, gchars = { ["Drakotan Hurlesang"] = { class = "HUNTER" } } }
local ns = login(nil, old1)
check("1re connexion : ancien dossier chargé une fois", #calls == 1 and calls[1] == "WowForeverOptimizer")
check("1re connexion : réglages et données repris", ns.db == old1 and ns.db.usageMode == "both"
  and ns.db.opts.minimap == false and ns.db.gchars["Drakotan Hurlesang"] ~= nil and ns.oldSaveLoaded == true)
check("1re connexion : ancien joueur, ce qui était allumé au départ le reste", ns.db.startOn == true and ns.opts.tooltip == true)

-- 2. Connexions suivantes : FORGEVER.lua existe, l'ancien dossier n'est plus chargé
local saved = { usageMode = "perso", opts = {} }
ns = login(saved, old1)
check("connexion suivante : ancien dossier pas chargé", #calls == 0 and ns.db == saved and ns.db.usageMode == "perso")

-- 3. Nouvelle installation (aucune ancienne sauvegarde) : sauvegarde neuve
ns = login(nil, nil)
check("nouvelle installation : sauvegarde neuve", type(ns.db) == "table" and ns.db.usageMode == nil and ns.oldSaveLoaded == false)
check("nouvelle installation : le départ des nouveaux joueurs", ns.db.startOn == nil and ns.db.startNew == true and ns.opts.tooltip == true and ns.opts.sellJunk == false and ns.opts.minimap == true)

-- 4. Ancien dossier décoché dans la liste des addons : coché le temps de reprendre la sauvegarde
local old2 = { usageMode = "guild", opts = {} }
ns = login(nil, old2, "off")
check("ancien dossier décoché : sauvegarde reprise quand même", #calls == 2 and ns.db == old2 and ns.db.usageMode == "guild")

-- 5. Erreurs : nos fichiers reconnus sous le nouveau nom comme sous l'ancien
ns = login({ usageMode = "both", opts = {} })
check("pile d'appels : fichier et ligne sous FORGEVER", ns.OurFileLine("Interface/AddOns/FORGEVER/Mana.lua:42: in function") == "FORGEVER/Mana.lua:42")
check("pile d'appels : ancien nom encore reconnu", ns.OurFileLine("Interface/AddOns/WowForeverOptimizer/Hub.lua:7: in function") == "WowForeverOptimizer/Hub.lua:7")

if fails > 0 then error(fails .. " échec(s)") end
print("OK nouveau nom de dossier et reprise de l'ancienne sauvegarde")
