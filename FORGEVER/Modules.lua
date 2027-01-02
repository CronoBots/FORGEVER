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
-- Partie guilde : choisie, et son module (FORGEVER_Guilde) chargé
function ns.GuildLoaded() return (running and running.guild and ns.GuildSpaceLoaded()) or false end

---------------------------------------------------------------------------
-- Modules de FORGEVER : addons à part, rangés sous lui dans la liste du jeu. Réglages › Ce que tu utilises les coche
-- et décoche pour ce personnage (fonctions du jeu, comme sa liste des addons) ; appliqué au rechargement.
---------------------------------------------------------------------------
ns.MODULES = {
  { name = "FORGEVER_JcJ", label = "PvP", desc = "Champs de bataille notés, aide pendant la partie, page PvP." },
  { name = "FORGEVER_HV", label = "Hôtel des ventes", desc = "L'onglet FORGEVER dans l'hôtel des ventes, les prix partagés de la guilde." },
  { name = "FORGEVER_Quetes", label = "Quêtes et réputations", desc = "Tes objectifs sur la carte, quêtes des donjons et de classe, récompenses, et comment monter chaque réputation." },
  { name = "FORGEVER_HautsFaits", label = "Hauts faits", desc = "La collection d'origine de WoW recréée pour Forever, annoncée comme dans le jeu, et son classement." },
  { name = "FORGEVER_Heritage", label = "Héritage", desc = "Les défis Héritage du jeu et leurs points, avec un guide d'évolution complet." },
  { name = "FORGEVER_Sacs", label = "Sacs", desc = "Sacs et banque rangés par usage, repères sur les objets, quoi faire quand les sacs sont pleins, la fenêtre « Tes objets »." },
  { name = "FORGEVER_Bis", label = "BiS", desc = "Le classement des guides pour l'onglet « Liste BiS » de la page Équipement : avant raid, avec le raid et en PvP." },
  { name = "FORGEVER_Rares", label = "Rares", desc = "Les monstres rares de chaque zone et leur butin, une alerte quand l'un d'eux est proche, les coffres sur la carte." },
  { name = "FORGEVER_Monstres", label = "Monstres", desc = "Les monstres à marquer de chaque zone, leurs rondes sur la carte et la minicarte, et où trouver un ingrédient." },
  { name = "FORGEVER_Familiers", label = "Familiers", desc = "Pour les chasseurs : familles, techniques à apprendre, bêtes à apprivoiser, repas du familier." },
}
local function who() return UnitName and UnitName("player") or nil end
-- installed, enabled (coché pour ce personnage), loaded (chargé dans cette session)
function ns.ModuleState(name)
  local A = C_AddOns or {}
  local installed = false
  if A.DoesAddOnExist then
    local ok, e = pcall(A.DoesAddOnExist, name)
    installed = ok and e and true or false
  elseif A.GetAddOnInfo then
    local ok, n, _, _, _, reason = pcall(A.GetAddOnInfo, name)
    installed = ok and n ~= nil and reason ~= "MISSING"
  end
  local enabled = false
  if A.GetAddOnEnableState then
    local ok, st = pcall(A.GetAddOnEnableState, name, who())
    enabled = ok and type(st) == "number" and st > 0
  end
  local loaded = false
  if A.IsAddOnLoaded then local ok, l = pcall(A.IsAddOnLoaded, name); loaded = ok and l and true or false end
  return installed, enabled, loaded
end
function ns.GuildSpaceLoaded() local _, _, loaded = ns.ModuleState("FORGEVER_Guilde"); return loaded end
-- (all : pour tous les personnages, pas seulement celui-ci)
function ns.SetModuleEnabled(name, on, all)
  local A = C_AddOns or {}
  local fn = on and A.EnableAddOn or A.DisableAddOn
  if fn then pcall(fn, name, not all and who() or nil) end
  if A.SaveAddOns then pcall(A.SaveAddOns) end
end
function ns.SessionUsageMode() return running and running.mode or nil end
-- Module qui ne sert qu'à une classe (Familiers : les chasseurs), décoché tout seul pour un personnage d'une autre
-- classe (26/12/2026 : « alléger certaines parties » — un mégaoctet de familles et de bêtes chargé pour rien chez huit
-- classes sur neuf). Une seule fois par personnage : qui le recoche ensuite le garde. Appliqué à la connexion suivante,
-- sans rien demander.
local CLASS_ONLY = { FORGEVER_Familiers = "HUNTER" }
function ns:AutoModules()
  local db = self.db
  if type(db) ~= "table" or not UnitClass then return end
  local okC, _, class = pcall(UnitClass, "player")
  local me = who()
  if not (okC and ns.isStr(class) and ns.isStr(me)) then return end
  local okR, realm = pcall(GetRealmName or function() return "" end)
  me = me .. "-" .. (okR and ns.isStr(realm) and realm or "")
  -- Choix fait à la bienvenue (Fonctions.lua) : un personnage jamais vu le suit, une seule fois
  if type(db.startOff) == "table" then
    db.startSeen = type(db.startSeen) == "table" and db.startSeen or {}
    if not db.startSeen[me] then
      db.startSeen[me] = true
      for name in pairs(db.startOff) do if select(2, ns.ModuleState(name)) then ns.SetModuleEnabled(name, false) end end
    end
  end
  for name, only in pairs(CLASS_ONLY) do
    local _, on = ns.ModuleState(name)
    db.autoOff = type(db.autoOff) == "table" and db.autoOff or {}
    local done = type(db.autoOff[name]) == "table" and db.autoOff[name] or {}
    db.autoOff[name] = done
    if class ~= only and on and not done[me] then
      done[me] = true
      ns.SetModuleEnabled(name, false)
    elseif class == only then
      done[me] = nil
    end
  end
end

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
  if l == "ru" and not (GetLocale and GetLocale() == "ruRU") then return "auto" end -- (pas de cyrillique dans ce jeu)
  return (l == "fr" or l == "en" or (ns.OTHER_LANGS and ns.OTHER_LANGS[l])) and l or "auto"
end
-- (allemand, espagnol d'Espagne ou du Mexique, portugais, russe : la langue du jeu ; toute autre : anglais)
local CLIENT_LANG = { frFR = "fr", deDE = "de", esES = "es", esMX = "es", ptBR = "pt", ruRU = "ru" }
function ns.ClientLanguage() return CLIENT_LANG[GetLocale and GetLocale() or ""] or "en" end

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

-- Mémoire prise par FORGEVER et chacun de ses modules chargés (/wfo verif) : { { label, Ko }, … }, le total en dernier.
-- Le jeu ne la recompte que sur demande (UpdateAddOnMemoryUsage, pour tous les addons : seulement à la commande).
-- Ce que pèse un module chargé, en Ko, pour Réglages › Ce que tu utilises : relevé une fois par session (le jeu
-- recompte alors tous les addons : pas à chaque dessin de la page)
local weights
function ns.ModuleWeight(name)
  if weights == nil then
    weights = {}
    local ok, rep = pcall(ns.MemoryReport)
    for _, r in ipairs(ok and type(rep) == "table" and rep or {}) do if r.name then weights[r.name] = r[2] end end
  end
  return weights[name]
end
function ns.MemoryReport()
  local upd, get = UpdateAddOnMemoryUsage, GetAddOnMemoryUsage
  if not (upd and get) then return nil end
  pcall(upd)
  local out, total = {}, 0
  local parts = { { "FORGEVER", "FORGEVER" }, { "FORGEVER_Guilde", "Guilde" } }
  for _, m in ipairs(ns.MODULES) do parts[#parts + 1] = { m.name, m.label } end
  if ns.LANG2 then parts[#parts + 1] = { "FORGEVER_Lang_" .. ns.LANG2, "Langue" } end
  for _, p in ipairs(parts) do
    local loaded = p[1] == "FORGEVER" or select(3, ns.ModuleState(p[1]))
    local ok, kb = pcall(get, p[1])
    if loaded and ok and ns.isNum(kb) and kb > 0 then out[#out + 1] = { p[2], kb, name = p[1] }; total = total + kb end
  end
  out[#out + 1] = { "Total", total }
  return out
end
