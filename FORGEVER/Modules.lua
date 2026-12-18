local ADDON, ns = ...

-- Parties de l'addon : « Mon personnage » (Tooltip, Overlays, AHTab, UI, HubPerso, DungeonWindow) et « Guilde »
-- (HubGuilde). Tout est dans ce dossier, mais une partie que le choix d'utilisation ne comprend pas n'est jamais
-- exécutée : chaque fichier confie son contenu à ns.DeferModule, lancé au démarrage (ADDON_LOADED, une fois les
-- réglages lus) par ns:RunModules. Changer de choix demande de recharger l'interface.

-- Fonctions des parties : remplacées par des fonctions vides tant que la partie n'est pas lancée (ou pas choisie)
local function noop() end
for _, k in ipairs({ "InitTooltip", "CheckNewLoot", "CheckQuestRewards", "ScheduleBagArrows", "UpdateBagArrows", "UpdateCharacterSheet",
  "RefreshUI", "AttachAHButton" }) do
  if not ns[k] then ns[k] = noop end
end
-- Fenêtres de « Mon personnage » demandées alors que cette partie n'est pas choisie : on le dit au lieu de ne rien faire
local function persoOff()
  ns.Notice("Cette fenêtre fait partie de « Mon personnage », qui n'est pas dans ton choix d'utilisation. Pour la changer : /wfo choix.")
end
for _, k in ipairs({ "ShowReport", "ToggleMain", "ToggleWeights" }) do
  if not ns[k] then ns[k] = persoOff end
end
ns.IsMainShown = ns.IsMainShown or function() return false end

local deferred = {}
-- Parties lancées pendant cette session (le choix enregistré peut changer avant le rechargement)
local running
local function start(fn)
  -- Une erreur dans une partie n'empêche pas les autres de se lancer (elle est notée comme les autres)
  local ok, err = pcall(fn)
  if not ok then
    local h = geterrorhandler and geterrorhandler()
    if h then pcall(h, err) end
  end
end
-- (un module de FORGEVER chargé après le démarrage, FORGEVER_JcJ…, se lance tout de suite si sa partie est choisie)
function ns.DeferModule(kind, fn)
  if running then if running[kind] then start(fn) end return end
  deferred[#deferred + 1] = { kind = kind, fn = fn }
end

function ns.PersoLoaded() return running and running.perso or false end
function ns.GuildLoaded() return running and running.guild or false end
function ns.SessionUsageMode() return running and running.mode or nil end

function ns:RunModules()
  if running then return end
  local mode = self.db and self.db.usageMode
  if mode ~= "gear" and mode ~= "guild" then mode = "all" end
  running = { mode = mode, perso = mode ~= "guild", guild = mode ~= "gear", any = true } -- any : commune aux deux (page Métiers)
  for _, d in ipairs(deferred) do
    if running[d.kind] then start(d.fn) end
  end
  deferred = {} -- (le code des parties non choisies est libéré)
end

---------------------------------------------------------------------------
-- Langue : celle du client du jeu (français sur un client français, anglais sinon), ou celle choisie dans
-- Réglages (ns.db.lang = "fr" / "en"). Appliquée au démarrage, avant tout affichage.
---------------------------------------------------------------------------
local OLD_ENGLISH = "WowForeverOptimizer_English"
-- Ancien module « Forever Optimizer · English » (avant 3.9.4) coché pour ce personnage ?
local function oldEnglishOn()
  local A = C_AddOns or {}
  local who = UnitName and UnitName("player")
  if A.GetAddOnEnableState then
    local ok, st = pcall(A.GetAddOnEnableState, OLD_ENGLISH, who)
    if ok and type(st) == "number" then return st > 0 end
  end
  if GetAddOnEnableState then
    local ok, st = pcall(GetAddOnEnableState, who, OLD_ENGLISH)
    if ok and type(st) == "number" then return st > 0 end
  end
  return false
end

function ns:LanguageChoice()
  local l = self.db and self.db.lang
  return (l == "fr" or l == "en") and l or "auto"
end
function ns.ClientLanguage() return (GetLocale and GetLocale() == "frFR") and "fr" or "en" end

function ns:ApplyLanguage()
  local db = self.db
  if db and db.lang == nil and not db.langV2 then
    -- Passage à 3.9.4 : qui avait coché l'ancien module anglais garde l'anglais
    db.langV2 = true
    if oldEnglishOn() then db.lang = "en" end
  end
  local choice = self:LanguageChoice()
  ns.SetLanguage(choice == "auto" and ns.ClientLanguage() or choice)
end

---------------------------------------------------------------------------
-- Anciens dossiers (avant 3.9.4) : « Mon personnage », « Guilde » et « English » étaient des dossiers à part.
-- S'ils sont restés installés, leur code ne fait plus rien (il cherche WFO_NS, que l'addon ne crée plus) ;
-- ils sont désactivés dans la liste des addons, avec une seule indication pour les supprimer.
---------------------------------------------------------------------------
ns.OLD_FOLDERS = { "WowForeverOptimizer_Perso", "WowForeverOptimizer_Guilde", OLD_ENGLISH }
function ns:RetireOldFolders()
  local A = C_AddOns or {}
  local info, disable = A.GetAddOnInfo or GetAddOnInfo, A.DisableAddOn or DisableAddOn
  if not info then return end
  local found = {}
  for _, name in ipairs(ns.OLD_FOLDERS) do
    local ok, n, _, _, _, reason = pcall(info, name)
    if ok and n and reason ~= "MISSING" then
      found[#found + 1] = name
      -- Sans nom de personnage : pour tous tes personnages
      if disable then pcall(disable, name) end
    end
  end
  if #found > 0 and self.db and not self.db.oldFoldersHint then
    self.db.oldFoldersHint = true
    ns.Print("Tout est maintenant dans un seul addon. Les anciens dossiers " .. table.concat(found, ", ")
      .. " ne servent plus : ils sont désactivés, tu peux les supprimer du dossier Interface\\AddOns.")
  end
end
