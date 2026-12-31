-- FORGEVER — page Réglages : cinq grands onglets en haut (ns.CONFORT_TABS), leurs sujets l'un sous l'autre, chacun avec
-- son nombre de réglages allumés ; un clic sur un sujet l'ouvre sur place (21/12/2026, choix « Sujets regroupés »).
-- Les réglages et leurs valeurs sont dans Confort.lua et les fichiers Confort*.lua ; ici, l'affichage, et les réglages de
-- la fenêtre elle-même (langue, thème, parties utilisées, boutons du menu) et de la guilde.
-- Des deux côtés de la fenêtre : « Mon personnage » et la guilde n'y voient que leurs sujets (ns.CONFORT_CATS, side).
local ADDON, ns = ...

ns.DeferModule("any", function()
if not ns.HubEnv then return end
if setfenv then setfenv(1, ns.HubEnv) end

local LIST_X = 0
local LIST_W = BODY_W - 14
local TOP = LIST_TOP
local AREA = BODY_H + TOP -- hauteur de la liste
local TOPIC_H, HEAD_H, ROW_H, GAP = 60, 40, 48, 4 -- sujet, titre d'un groupe, réglage, espace sous un sujet
local TEXT_X = 62 -- (bord gauche de tous les textes : l'interrupteur est devant son nom, pas à l'autre bout de la ligne)
local state = { cat = false, off = 0, list = {}, focus = false, shut = true, all = {}, opts = {}, kids = {} } -- shut : aucun sujet ouvert, l'onglet montre ses sujets
ns._ConfortPage = state -- (tests)
local draw

-- Une seule page de réglages pour toute la fenêtre (19/12/2026 : « les réglages à gauche, à droite, peu visibles ») :
-- les sujets du personnage et ceux de la guilde ensemble, chacun seulement si sa partie est utilisée
local function sideOn(s)
  if s == "guild" then return PAGE_FUNCS.guild ~= nil end
  return PAGE_FUNCS.home ~= nil and not (ns.GuildOnlyMode and ns.GuildOnlyMode())
end
local function side() return sideOn("perso") and "perso" or "guild" end
-- (un sujet sans réglage visible — module décoché, autre classe — n'apparaît pas)
local function catHasRows(key)
  if key == "decouvrir" then return true end
  for _, g in ipairs(ns.CONFORT_ROWS or {}) do
    if g.cat == key and (not g.side or sideOn(g.side)) then
      for _, r in ipairs(g.rows) do if not (r.hide and r.hide()) then return true end end
    end
  end
  return false
end
local function catShown(c) return (c.side == "all" or sideOn(c.side or "perso")) and catHasRows(c.key) end
-- Onglet d'un sujet, et ses sujets visibles
local function tabOf(key)
  for i, t in ipairs(ns.CONFORT_TABS) do for _, k in ipairs(t.cats) do if k == key then return i end end end
  return 1
end
local function tabCats(i)
  local out = {}
  for _, k in ipairs(ns.CONFORT_TABS[i].cats) do
    for _, c in ipairs(ns.CONFORT_CATS) do if c.key == k and catShown(c) then out[#out + 1] = c end end
  end
  return out
end
ns.ConfortCatHasRows = catHasRows -- (roue des pages : pas vers un sujet sans réglage visible, Hub.lua)

---------------------------------------------------------------------------
-- Général : apparence, parties de l'addon, messages
---------------------------------------------------------------------------
local LANGS = {}
for i, c in ipairs(ns.LANGUAGE_CHOICES or {}) do LANGS[i] = { c.key, c.label } end
ns.ConfortDefine("general", "Apparence", {
  { key = "lang", kind = "choice", options = LANGS, def = "auto", label = "Langue", desc = "Automatique : celle de ton jeu. Appliquée au rechargement de l'interface.",
    get = function() return ns.LanguageChoice and ns:LanguageChoice() or "auto" end, set = function(v) ns:SetLanguageChoice(v) end },
  -- (« Thème » retiré le 21/12/2026 : un seul habillage, la nuit bleue étoilée)
  { key = "accent", def = false, label = "Couleur de ta classe", desc = "Les titres et les boutons prennent la couleur de ta classe au lieu de celle du thème.",
    get = function() return ns.db.accent == "class" end, set = function(v) ns.db.accent = v and "class" or nil; ns:RebuildHub() end },
  { key = "fadeMoving", opt = "fadeMoving", label = "Fenêtre transparente en déplacement", desc = "Quand tu marches ou chevauches, la fenêtre s'efface pour te laisser suivre le jeu.",
    tip = "Même avec la souris dessus. Elle reste pleine à l'arrêt, en vol, en zeppelin et en bateau." },
  { key = "hubAlpha", kind = "choice", def = 100, label = "Opacité de la fenêtre", desc = "Pour voir un peu le jeu derrière.",
    options = { { 100, "100 %" }, { 95, "95 %" }, { 90, "90 %" }, { 85, "85 %" }, { 80, "80 %" }, { 70, "70 %" } },
    changed = function() local f = _G.WFOHubFrame; if f and f.RefreshAlpha then f.RefreshAlpha() end end },
  { key = "hubMotion", def = true, label = "Fenêtres animées", desc = "Fondu à l'ouverture, survols en douceur et barres qui se remplissent. Éteint : tout s'affiche d'un coup." },
  { key = "hubText", kind = "choice", def = 0, options = { { 0, "Normale" }, { 1, "Grande" }, { 2, "Très grande" } }, label = "Taille du texte",
    desc = "Le texte seul, sans agrandir la fenêtre.", changed = function() if ns._HubLook then ns._HubLook(true) end end },
  { key = "colorSigns", def = false, label = "Signes en plus des couleurs", desc = "▲ devant un gain, ▼ devant une perte, et une croix sur les objets de tes sacs marqués en rouge.",
    changed = function() if ns._SourceChanged then ns._SourceChanged() end; if ns._HubLook then ns._HubLook(true) end; if ns.ScheduleBagIcons then ns.ScheduleBagIcons() end end },
  { key = "hubHistory", def = true, label = "Boutons Précédent et Suivant", desc = "En haut à droite : revenir à la page d'avant, puis repartir.",
    changed = function() if ns._HubLook then ns._HubLook(true) end end },
  { key = "hubMouseNav", parent = "hubHistory", def = true, label = "Aussi avec les boutons latéraux de la souris", desc = "Souris sur la fenêtre, hors combat : le bouton arrière revient à la page d'avant, le bouton avant repart." },
  { key = "hubRecent", def = true, label = "Dernières pages à l'accueil", desc = "Dans le menu de gauche de l'accueil : les pages que tu viens d'ouvrir, et d'autres à voir.",
    changed = function() if ns._HubLook then ns._HubLook(true) end end },
  { key = "hubPins", def = true, label = "Pages épinglées", desc = "Une étoile à côté du titre : la page passe en tête des cartes de l'accueil. Cinq au plus.",
    changed = function() if ns._HubLook then ns._HubLook(true) end end },
  { key = "hubLastPage", def = false, label = "Rouvrir sur la dernière page", desc = "Après une reconnexion, la fenêtre reprend là où tu l'avais laissée." },
  { key = "hubReset", kind = "action", button = "Remettre", label = "Place et taille de la fenêtre", desc = "Au centre de l'écran, à 100 %.",
    run = function() if ns.ResetHubPlace then ns:ResetHubPlace() else ns.db.hubPos, ns.db.hubScale, ns.db.hubHeight = nil, nil, nil end end },
}, 10)

-- « Mon personnage » et « Guilde » : une partie coupée ne se lance pas du tout (Modules.lua). Choix enregistré tout de
-- suite, appliqué au rechargement de l'interface ; il en reste toujours une.
local function part(key, label, desc)
  local without = key == "perso" and "guild" or "gear" -- (mode où cette partie est coupée)
  local other = key == "perso" and "guild" or "perso"
  return { key = "module:" .. key, label = label, desc = desc,
    -- (Guilde : aussi son module FORGEVER_Guilde, coché dans la liste des addons du jeu)
    get = function()
      if (ns.db.usageMode or "all") == without then return false end
      if key == "guild" then local inst, on = ns.ModuleState("FORGEVER_Guilde"); if not (inst and on) then return false end end
      return true
    end,
    set = function(v)
      -- (Guilde sans son dossier installé : rien à allumer, audit du 19/12/2026)
      if v and key == "guild" and not ns.ModuleState("FORGEVER_Guilde") then
        ns.Notice("Le module Guilde n'est pas installé : ajoute le dossier FORGEVER_Guilde, puis relance le jeu.") return
      end
      local two = ns:Confort("module:" .. other)
      if not v and not two then ns.Notice("Il faut garder au moins une des deux parties : active l'autre avant de couper celle-ci.") return end
      ns:SetUsageMode((v and two) and "all" or ((v and key or other) == "perso" and "gear" or "guild"))
    end,
    note = function()
      local live = ns:UsageMode() ~= without
      if key == "guild" then live = live and ns.GuildSpaceLoaded() end
      if ns:Confort("module:" .. key) ~= live then return "|cffffd100au prochain rechargement de l'interface|r" end
    end }
end
-- Un module de FORGEVER (ns.MODULES, Modules.lua) : coché pour ce personnage, appliqué au rechargement ; absent du
-- dossier des addons : pas de ligne
-- (page : le sujet du menu que ce module apporte ; le même interrupteur le montre et l'éteint)
local function redrawNav()
  if not hub then return end
  ns._BuildNav(hub)
  ns:RebuildHub()
end
local function hidePage(k, off)
  ns.db.hiddenPages = ns.db.hiddenPages or {}
  ns.db.hiddenPages[k] = off or nil
end
local function moduleRow(m, page)
  return { key = "addon:" .. m.name, parent = "module:perso", label = m.label, desc = m.desc,
    hide = function() local inst = ns.ModuleState(m.name); return not inst end,
    get = function()
      local _, on = ns.ModuleState(m.name)
      if not on or (page and (ns.db.hiddenPages or {})[page]) then return false end
      return page ~= "achievements" or not ns.ConfortRow("achievements") or ns:Confort("achievements") == true
    end,
    set = function(v)
      if v and page then hidePage(page, false) end
      -- (hauts faits : leur réglage part avec, coupé au départ pour un nouveau joueur)
      if v and page == "achievements" and ns.ConfortRow("achievements") and ns:Confort("achievements") ~= true then ns:SetConfort("achievements", true) end
      ns.SetModuleEnabled(m.name, v)
      redrawNav()
      local _, _, loaded = ns.ModuleState(m.name)
      if loaded ~= (v and true or false) and ns.AskReload then ns.AskReload(ns.Tr(m.label) .. (v and ns.FrEn(" : allumé", ": on") or ns.FrEn(" : coupé", ": off"))) end
    end,
    note = function()
      local _, on, loaded = ns.ModuleState(m.name)
      if on ~= loaded then return "|cffffd100au prochain rechargement de l'interface|r" end
      -- (chargé : ce qu'il pèse, pour choisir ce qu'on garde — « alléger certaines parties », 26/12/2026)
      local kb = loaded and ns.ModuleWeight and ns.ModuleWeight(m.name)
      if ns.isNum(kb) and kb >= 50 then
        return "|cff8a8a8a" .. string.format(ns.FrEn("%s en mémoire", "%s in memory"), kb >= 1000 and string.format(ns.FrEn("%.1f Mo", "%.1f MB"), kb / 1024) or string.format(ns.FrEn("%d Ko", "%d KB"), kb)) .. "|r"
      end
    end }
end
-- Un sujet du menu sans module à lui : éteint, il quitte le menu, l'accueil et la recherche tout de suite
local function topicRow(k, side)
  local n = ns._NavView(k)
  return { key = "page:" .. k, parent = side or "module:perso", label = n.title or n[2], desc = n.desc or ns._NAV_DESC[k] or "", def = true,
    get = function() return not (ns.db.hiddenPages and ns.db.hiddenPages[k]) end,
    set = function(v) hidePage(k, not v); redrawNav() end }
end
-- Dans l'ordre du menu (21/12/2026, choix « Tout devient activable ») : un interrupteur par sujet, qu'il vienne d'un
-- module ou non ; puis les modules sans entrée à eux dans le menu
local TOPICS = { "gear", "upgrades", "transmog", "talents", "pets", "bags", "ah", "chars", "instances", "pvp", "profs", "cquests", "rares", "skull", "collection", "achievements", "heritage" }
local TOPIC_KEY = {} -- sujet du menu → clé de son interrupteur
local usedRows = { part("perso", "Mon personnage", "Tes pages et tes aides. Coupe ce qui ne te sert pas : ça quitte le menu, l'accueil et la recherche.") }
do
  local by, used = {}, {}
  for _, m in ipairs(ns.MODULES or {}) do by[m.name] = m end
  for _, k in ipairs(TOPICS) do
    local m = by[HX.PAGE_MODULE[k] or ""]
    local r = m and moduleRow(m, k) or topicRow(k)
    if m then used[m.name] = true end
    TOPIC_KEY[k] = r.key; usedRows[#usedRows + 1] = r
  end
  for _, m in ipairs(ns.MODULES or {}) do if not used[m.name] then usedRows[#usedRows + 1] = moduleRow(m) end end
end
usedRows[#usedRows + 1] = part("guild", "Guilde", "Membres, carte, sorties, artisans, banque de guilde, classements.")
-- (les sujets de la guilde aussi, sous son interrupteur ; « Guilde seulement » a les siens dans « Menu »)
if not ns.GuildOnlyMode() then
  for _, k in ipairs({ "g:overview", "g:events", "g:bank", "g:artisans", "g:speed" }) do
    local r = topicRow(k, "module:guild")
    TOPIC_KEY[k] = r.key; usedRows[#usedRows + 1] = r
  end
end
ns.ConfortDefine("general", "Ce que tu utilises", usedRows, 5) -- (en tête : le choix qui change le plus de choses)
local function notPerso() return not sideOn("perso") end
ns.ConfortDefine("general", "Messages", {
  { key = "updateNotes", opt = "updateNotes", label = "Nouveautés après une mise à jour", desc = "Une fenêtre montre ce qui change, à ta première connexion après une mise à jour." },
  { key = "importSay", label = "Réglages repris de ton ancien addon", desc = "Un mot à l'écran quand des réglages en sont repris.", def = false },
  { key = "shareErrors", opt = "shareErrors", label = "Envoyer les erreurs au développeur", desc = "Un court rapport technique, par le canal caché de la guilde. Rien d'autre, rien de visible." },
}, 30)
ns.ConfortDefine("classe", "Spé", {
  { key = "specMessages", opt = "specMessages", label = "Messages de spé", desc = "Un mot à l'écran quand ta spé est détectée, ou quand tes talents changent d'arbre.", hide = notPerso },
  { key = "talentPlanNext", label = "Talent à prendre", desc = "À chaque point de talent gagné, un mot à l'écran dit quel talent prendre : celui de ton plan, sinon celui du build que tu suis. Jamais en combat.", def = false },
})
-- Talent à prendre (24/12/2026 : ton plan, à chaque niveau ; 30/12/2026 : aussi le build suivi, à chaque point gagné) :
-- un mot à l'écran, coupé d'office ; rien dans la discussion, rien d'appris à ta place. Jamais en combat : le mot
-- attend la fin. Le calcul est celui de la page « Mes talents » (ns:NextTalentAdvice, TalentBuilds.lua).
do
  local waiting, soon = false, false
  local function say()
    soon = false
    if not ns:ConfortOn("talentPlanNext") then waiting = false; return end
    if InCombatLockdown and InCombatLockdown() then waiting = true; return end
    waiting = false
    local ok, adv = pcall(ns.NextTalentAdvice, ns, nil, nil, nil, nil, true)
    if not ok or type(adv) ~= "table" then return end
    if adv.plan then
      ns.Notice(string.format(ns.Tr("Ton plan de talents : %s (%s)."), adv.name, adv.tree))
    else
      ns.Notice(string.format(ns.FrEn("Talent à prendre : %s (%s).", "Talent to take: %s (%s)."), adv.name, adv.tree))
    end
  end
  ns._TalentAdviceWaiting = function() return waiting end -- (tests)
  ns.ConfortEvent("talentPlanNext", { "PLAYER_LEVEL_UP", "CHARACTER_POINTS_CHANGED", "PLAYER_REGEN_ENABLED" }, function(event, n)
    if event == "PLAYER_REGEN_ENABLED" then
      if waiting and not soon then soon = true; C_Timer.After(1, say) end
      return
    end
    -- (niveau 10 : premier point ; CHARACTER_POINTS_CHANGED : nombre de points gagnés, négatif quand on en place un)
    if event == "PLAYER_LEVEL_UP" and not (ns.isNum(n) and n >= 10) then return end
    if event == "CHARACTER_POINTS_CHANGED" and not (ns.isNum(n) and n > 0) then return end
    if soon then return end -- (les deux événements arrivent ensemble à un niveau : un seul mot)
    soon = true
    C_Timer.After(2, say)
  end)
end
-- Nouveautés de la version : coupées au départ, chacun allume ce qu'il veut (demandé le 12/12/2026 : « désactiver par
-- défaut les nouvelles fonctionnalités et le joueur activera s'il désire ») ; toutes d'un clic, pour essayer
ns.NEW_FEATURES = { "buffItems", "trainAll", "buyBack", "peche", "bagIlvl", "bagGreyJunk", "bagUnusable", "bagFade", "bagAltSame",
  "bagSetMark", "bagBoE", "profLearnTab", "gatherMap", "lmTrainers", "lmProfs", "lmRecipes", "lmBank", "lmHunter",
  "groupFinder", "rollWindow", "raidReserve", "listCraftDone", "listTip", "reagentTip", "levelWeights", "setBar", "setQuick", "charDetail", "crateTip", "useQuest",
  "useProf", "useAlt", "questShareSync", "returnBuff", "versionNotice",
  "rollMarks", "bossDrops", "questLeftTip", "ownBetter", "wfoDungeon", "prepWindow", "profileReceive", "ahChart", "ahFullScan",
  "lmRecipesMini", "hubPad", "tomeTip", "sellWhere", "useClass", "usePet", "destroyWarn", "bgHelper", "honorCap", "achievements", "threatBar", "drainPreview", "bagSectionsEdit", "bagSets", "homeClass" }
-- Allume une liste de réglages, et la fonction dont chacun dépend ; rend le
-- nombre allumé. Ceux d'une partie de l'addon que le joueur n'utilise pas (pas de ligne) sont laissés
-- (une option qui écrit toute seule dans la discussion ne s'allume jamais en lot : il faut la choisir, 24/12/2026)
ns.CHAT_OPTIONS = { bgRankSay = true }
function ns.ConfortAllOn(list)
  local n = 0
  local function on(k, depth)
    local r = ns.ConfortRow(k)
    if not r or depth > 4 or ns.CHAT_OPTIONS[k] then return end
    if r.parent then on(r.parent, depth + 1) end
    if ns:Confort(k) ~= true and ns:SetConfort(k, true) then n = n + 1 end
  end
  for _, k in ipairs(list or {}) do on(k, 0) end
  return n
end
local function allOn(list, done, none, doneOne)
  local n = ns.ConfortAllOn(list)
  ns.Notice(n > 0 and string.format((n == 1 and doneOne) or done, n) or none)
  if hub and hub:IsShown() then ns:RebuildHub() end
end
ns.ConfortDefine("general", "Allumer d'un clic", {
  { key = "newFeatures", kind = "action", button = "Tout allumer", label = "Les nouveautés de cette version",
    desc = "La plupart sont coupées au départ. Allume-les toutes d'un clic, puis coupe ce qui ne te sert pas.",
    run = function()
      allOn(ns.NEW_FEATURES, ns.FrEn("%d nouveautés allumées. Chacune se coupe dans Réglages.", "%d new features turned on. Each one can be turned off in Settings."),
        ns.FrEn("Toutes les nouveautés sont déjà allumées.", "All new features are already on."),
        ns.FrEn("%d nouveauté allumée. Elle se coupe dans Réglages.", "%d new feature turned on. It can be turned off in Settings."))
    end },
  { key = "setupGuide", kind = "action", button = "Ouvrir", label = "Réglages guidés",
    desc = "Quelques écrans pour choisir tes aides une à une.",
    run = function() if ns.ShowSetupGuide then ns:ShowSetupGuide() end end },
  { key = "suggestedAll", kind = "action", button = "Tout allumer", label = "Les fonctions conseillées",
    desc = "Infobulles, carte, quêtes, butin, alertes… tout ce que l'addon conseille, d'un clic. Chacune se coupe ensuite à part.",
    run = function()
      local list = {}
      for _, k in ipairs(ns.ON_BEFORE_3_10 or {}) do list[#list + 1] = k end
      for _, k in ipairs(ns.NEW_FEATURES) do list[#list + 1] = k end
      allOn(list, ns.FrEn("%d fonctions allumées. Chacune se coupe dans Réglages.", "%d features turned on. Each one can be turned off in Settings."),
        ns.FrEn("Tout est déjà allumé.", "Everything is already on."),
        ns.FrEn("%d fonction allumée. Elle se coupe dans Réglages.", "%d feature turned on. It can be turned off in Settings."))
    end },
}, 25)

---------------------------------------------------------------------------
-- Guilde
---------------------------------------------------------------------------
ns.ConfortDefine("guilde", "Ce que tu partages avec ta guilde", {
  { key = "recordShare", opt = "recordShare", label = "Ta fiche", desc = "Équipement, métiers et talents de tes personnages, vus par les membres qui ont l'addon.",
    tip = "Coupé : ta fiche est retirée chez eux ; tu vois toujours les leurs." },
  { key = "autoRecipes", opt = "autoRecipes", label = "Tes recettes", desc = "Lues quand tu ouvres ta fenêtre de métier, avec un rappel pour celles pas encore lues." },
  { key = "mapShare", opt = "mapShare", label = "Ta position sur la carte", desc = "Ta place sur la carte de la guilde (en donjon : son entrée).",
    tip = "Sans partage, la guilde voit seulement ta zone, comme dans la liste de guilde du jeu." },
  { key = "guildBankShare", opt = "guildBankShare", label = "La banque de guilde", desc = "Son contenu et son historique, quand tu ouvres la banque.",
    tip = "Ce que lisent les autres membres te parvient dans tous les cas.",
    more = { { key = "guildTabs", kind = "action", button = ns.FrEn("Onglets…", "Tabs…"), run = function() ns:ShowGuildTabChoice() end } } },
  { key = "ahShare", opt = "ahShare", label = "Les prix de l'hôtel des ventes", desc = "Ceux que tu lis : chacun a les prix les plus récents, même sans y passer.",
    tip = "Ce que lisent les autres membres te parvient dans tous les cas." },
}, 10)
ns.ConfortDefine("guilde", "Chez toi", {
  { key = "mapPins", opt = "mapPins", label = "Membres sur la carte du monde", desc = "Les membres en ligne, en points de la couleur de leur classe (touche M)." },
  { key = "cdAlertGuilde", opt = "cdAlert", hide = function() return sideOn("perso") end, --[[ (déjà dans Rappels) ]] label = "Annonce des temps de recharge", desc = "Un message quand l'arcanite, l'étoffe lunaire ou le tamis à sel est prêt.",
    more = { { key = "cdChoiceGuilde", kind = "action", button = "Choisir…", run = function() ns:ShowCooldownChoice() end } } },
  { key = "showcaseBare", label = "Aperçu 3D : aussi ceux sans l'addon", desc = "Les membres connectés qui n'ont pas l'addon, en carte simple après les autres.", def = false },
}, 20)

---------------------------------------------------------------------------
-- Menu : chacun garde les boutons qui lui servent (ns.db.hiddenPages)
---------------------------------------------------------------------------
local function menuRows(nav, skip)
  local rows = {}
  for _, n in ipairs(nav) do
    local k = n[1]
    if k and not skip[k] and not n.header then
      rows[#rows + 1] = { key = "page:" .. k, label = n.title or n[2], desc = n.desc or ns._NAV_DESC[k] or "", icon = n[3], def = true,
        hide = function() return nav == NAV and not PAGE_FUNCS[k] end,
        get = function() return not (ns.db.hiddenPages and ns.db.hiddenPages[k]) end,
        set = function(v)
          ns.db.hiddenPages = ns.db.hiddenPages or {}
          ns.db.hiddenPages[k] = (not v) or nil
          ns._BuildNav(hub)
          ns:RebuildHub()
        end }
      -- Les autres pages du même sujet (menu du titre) : chacune se masque aussi
      for i, v in ipairs(n.views or {}) do
        local vk = v[1]
        if vk ~= k and not skip[vk] then -- (la page du bouton a déjà sa ligne, où qu'elle soit dans le groupe)
          rows[#rows + 1] = { key = "page:" .. vk, parent = "page:" .. k, label = v[2], desc = v.desc or ns._NAV_DESC[vk] or "", icon = v[3], def = true,
            hide = function() return nav == NAV and not PAGE_FUNCS[vk] end,
            get = function() return not (ns.db.hiddenPages and ns.db.hiddenPages[vk]) end,
            set = function(on)
              ns.db.hiddenPages = ns.db.hiddenPages or {}
              ns.db.hiddenPages[vk] = (not on) or nil
              ns:RebuildHub()
            end }
        end
      end
    end
  end
  return rows
end
-- Les onglets d'un sujet : un groupe par sujet, seulement ceux des sujets allumés (l'interrupteur du sujet est dans
-- « Ce que tu utilises »)
local onlyGuild = ns.GuildOnlyMode()
local tabGroups = {}
local function tabRows(n)
  local rows = {}
  for _, v in ipairs(n.views or {}) do
    local vk = v[1]
    if vk ~= n[1] and vk ~= n[4] then
      rows[#rows + 1] = { key = "page:" .. vk, parent = TOPIC_KEY[n[1]], flat = true, label = v[2], desc = v.desc or ns._NAV_DESC[vk] or "", icon = v[3], def = true,
        -- (sujet éteint : ses onglets n'ont plus de ligne, et ne comptent plus dans « allumés »)
        hide = function() return not ns._ViewOk(vk) or HX.moduleOff(vk) or not ns.PageOn(n[1]) end,
        get = function() return not (ns.db.hiddenPages and ns.db.hiddenPages[vk]) end,
        set = function(on) hidePage(vk, not on); redrawNav() end }
    end
  end
  return rows
end
-- (relu quand un module ajoute son entrée, ns.AddHubSection : Hauts faits, Héritage ; audit du 19/12/2026)
function ns._PersoMenuRowsRefresh()
  if onlyGuild then return end
  for i, n in ipairs(NAV) do
    if n.views and #n.views > 1 then
      local g = tabGroups[n[1]]
      if g then ns.ConfortSetRows(g, tabRows(n))
      else g = ns.ConfortDefine("menu", n[2], tabRows(n), 10 + i); g.side = "perso"; tabGroups[n[1]] = g end
    end
  end
end
ns._PersoMenuRowsRefresh()
if onlyGuild then
  local guildMenuRows = ns.ConfortDefine("menu", "Boutons du menu Guilde", menuRows(GUILD_NAV, { settings = true, ["g:overview"] = true }))
  guildMenuRows.side = "guild"
  -- (une page ajoutée par un module, ns.AddGuildView : sa ligne aussi)
  function ns._GuildMenuRowsRefresh() ns.ConfortSetRows(guildMenuRows, menuRows(GUILD_NAV, { settings = true, ["g:overview"] = true })) end
end
-- Ordre des onglets du haut : un clic en met un en premier, juste après l'accueil ; « Ordre de départ » remet tout comme avant
local function orderMenu(anchor, guildMenu)
  local entries = { { "_reset", ns.FrEn("Ordre de départ", "Default order") } }
  for _, s in ipairs(HX.subjects()) do if s[1] ~= "home" then entries[#entries + 1] = { s[1], ns.Tr(s[2]) } end end
  ns._OpenChoiceMenu(anchor, entries, function(k)
    ns.NavMoveFirst(guildMenu, k ~= "_reset" and k or nil)
    ns._BuildNav(hub)
    ns:RebuildHub()
    orderMenu(anchor, guildMenu)
  end)
end
ns.ConfortDefine("menu", "Ordre du menu", {
  { key = "cohabFirst", label = "Cohabitation proposée pour un nouvel addon", desc = "Quand tu ouvres FORGEVER pour la première fois après l'arrivée d'un addon qui fait pareil qu'une de tes aides, la page Cohabitation s'ouvre. Une seule fois par addon.", def = true },
  { key = "safeStop", label = "Une aide en panne s'arrête seule", desc = "Après cinq erreurs de suite, l'aide fautive s'arrête jusqu'au prochain rechargement ; tout le reste continue.", def = true,
    note = function()
      local l = ns.ConfortStopped and ns.ConfortStopped() or {}
      if #l == 0 then return nil end
      local names = {}
      for _, x in ipairs(l) do local r = ns.ConfortRow(x.key); names[#names + 1] = r and r.label and ns.Tr(r.label) or tostring(x.key) end
      return ns.FrEn("Arrêtée jusqu'au rechargement : ", "Stopped until reload: ") .. table.concat(names, ", ")
    end },
  { key = "findNear", label = "Recherche qui pardonne une faute de frappe", desc = "Quand rien ne correspond, la recherche propose ce qui s'écrit presque pareil.", def = true },
  { key = "navOrderPerso", kind = "action", button = "Choisir…", label = "Ordre des onglets du haut", desc = "Clique un sujet pour le mettre en premier, juste après l'accueil.", run = function(self) orderMenu(self, false) end },
}, 5).side = "perso"
if onlyGuild then ns.ConfortDefine("menu", "Ordre du menu Guilde", {
  { key = "navOrderGuild", kind = "action", button = "Choisir…", label = "Ordre des onglets du haut", desc = "Clique un sujet pour le mettre en premier, juste après l'accueil.", run = function(self) orderMenu(self, true) end },
}).side = "guild" end
-- Anciens menus (une entrée par page, jusqu'au 10/12/2026) : un bouton qui réunit plusieurs pages ne disparaît que si
-- toutes l'étaient
local NEWER = { pvpshop = true, recipes = true, reals = true, plan = true, crates = true, craftsum = true, masters = true, camp = true, favor = true } -- (pages nées après l'ancien menu : personne n'a pu les y masquer)
local function hiddenPagesOnce()
  local db = ns.db
  if not db or db.hiddenPagesV2 then return end
  db.hiddenPagesV2 = true
  local h = db.hiddenPages
  if type(h) ~= "table" then return end
  for _, n in ipairs(NAV) do
    local all = true
    for _, v in ipairs(n.views or {}) do if not NEWER[v[1]] and not v[1]:find("^g:") and not h[v[1]] then all = false end end
    if n.views then
      if not all then h[n[1]] = nil end
      for _, v in ipairs(n.views) do if v[1] ~= n[1] and not v[1]:find("^g:") then h[v[1]] = nil end end
    end
  end
end
hiddenPagesOnce()
-- Guilde : « Dispos » et « Accès » ont rejoint « Raids » (11/12/2026), même règle ; « Ma fiche » n'est plus dans le menu
local function hiddenGuildOnce()
  local db = ns.db
  if not db or db.hiddenPagesV3 then return end
  db.hiddenPagesV3 = true
  local h = db.hiddenPages
  if type(h) ~= "table" then return end
  if not (h["g:avail"] and h["g:att"]) then h["g:events"] = nil end
  h["g:avail"], h["g:att"], h["g:me"] = nil, nil, nil
end
hiddenGuildOnce()
-- Modules (18/12/2026) : le bouton « Classements » s'appelle g:speed (le classement JcJ vient du module JcJ, décochable) ;
-- s'il était masqué ou déplacé, il le reste
local function rankingKeyOnce()
  local db = ns.db
  if not db or db.navRankingV1 then return end
  db.navRankingV1 = true
  local h = db.hiddenPages
  if type(h) == "table" and h["g:pvp"] then h["g:speed"] = true end
  local o = type(db.navOrder) == "table" and db.navOrder.guild
  if type(o) == "table" then for i, k in ipairs(o) do if k == "g:pvp" then o[i] = "g:speed" end end end
end
rankingKeyOnce()

---------------------------------------------------------------------------
-- Aide
---------------------------------------------------------------------------
local function info(key, label, desc, hide) return { key = key, kind = "info", label = label, desc = desc, hide = hide } end
ns.ConfortDefine("aide", "Les clics utiles", {
  info("help:mini", "Bouton FORGEVER de la minicarte", "Clic : la fenêtre · clic droit : ces réglages · glisser : déplacer"),
  info("help:sections", "Menu", "Un onglet en haut par sujet, ses pages à gauche. Seulement ce que tu as allumé dans Général › Ce que tu utilises. Un point doré : une nouveauté pas encore ouverte."),
  info("help:lists", "Dans les listes", "Clic droit : liste de souhaits · Maj + clic : lien dans le chat · Ctrl + clic : essayer sur ton perso · Alt + clic : liens Wowhead et JudgeHype · survol : infobulle de l'objet"),
  info("help:gear", "Roue en haut de la fenêtre", "Les réglages, ouverts sur ceux de la page affichée. Un autre clic te ramène à ta page."),
  info("help:sheet", "Fiche du personnage", "Alt + clic droit sur un emplacement : verrouiller / libérer"),
}, 10).side = "perso"
ns.ConfortDefine("aide", "Les clics utiles de la guilde", {
  info("help:gmini", "Bouton FORGEVER de la minicarte", "Clic : la fenêtre · clic droit : ces réglages · glisser : déplacer", function() return sideOn("perso") end),
  info("help:gtitle", "Menu", "Un onglet en haut par sujet, ses pages à gauche.", function() return sideOn("perso") end),
  info("help:gme", "Ma fiche", "Ma fiche : ton rôle, et ce que la guilde voit de toi."),
  info("help:avail", "Disponibilités", "Guilde › Prochains raids › Voir : Disponibilités : clique sur les créneaux de 3 h où tu es disponible ; dessous, qui est disponible et quand"),
  info("help:share", "Partage", "Fiches, recettes, disponibilités et banque de guilde passent par le canal caché de la guilde, entre membres qui ont l'addon"),
}, 10).side = "guild"
ns.ConfortDefine("aide", "D'où viennent les données", {
  info("help:data", "Objets, ensembles, enchantements", "Fichiers du jeu WoW Forever (via WoWSims Forever) · poids : " .. (ns.WEIGHTS_SOURCE or "") .. " · expertise : préréglages WoWSims Forever (2026-12-08)"),
  info("help:rank", "Classement des objets", "En tête de chaque emplacement, l'objet mis en premier par le plus grand nombre des 5 sources (WoWSims, Icy Veins, Wowhead, Method, Overgear). Variantes que les guides ne traitent pas : set simulé par WoWSims Forever. Ensuite, poids de stats. Listes relues le " .. (ns.BIS_SOURCES_READ or "?") .. "."),
  info("help:drops", "Chances de butin", "Relevés de Wowhead Forever. Sans relevé fiable, une chance de secours : celle de WoW Classic est alors écrite « (Classic) »."),
  info("help:disenchant", "Désenchantement", "Chances de WoW Classic, corrigées par tes propres désenchantements. Forever peut s'en écarter un peu."),
  info("help:vendor", "Prix des marchands", "Les fichiers du jeu WoW Forever, puis les prix que tu vois chez les marchands."),
  info("help:uses", "Quêtes et usages des objets", "Base de quêtes communautaire pour WoW Forever, les recettes et les fichiers du jeu."),
  info("help:tmog", "Transmogrification", "Sets d'objets des fichiers du jeu (WoWSims Forever), car la garde-robe de Forever ne montre que les apparences déjà collectées. Noms des sets et apparences collectées : le jeu. Règle du matériau (même type d'armure que la pièce portée) : method.gg, warcrafttavern.com"),
}, 20).side = "perso"
ns.ConfortDefine("aide", "FORGEVER", {
  info("help:creator", "Créé par", "Drakotan Hurlesang · guilde Emotionally Unstable · serveur PvE normal"),
  { key = "help:version", kind = "action", button = "Voir les nouveautés", label = "Version " .. ns._Version(), desc = "Ce qui a changé dans cette version.",
    run = function() if ns.ShowUpdateNotes then ns:ShowUpdateNotes() end end },
  { key = "help:bug", kind = "action", button = "Ouvrir", label = "Signaler un problème",
    desc = "Les erreurs de l'addon à copier, et le lien du Discord de FORGEVER pour les y coller. Rien n'est envoyé tout seul.",
    run = function() if ns.ShowBugReport then ns:ShowBugReport() end end },
  { key = "help:idea", kind = "action", button = "Écrire", label = "Une idée ?",
    desc = "Ce que tu aimerais voir dans FORGEVER : écris-le, copie-le et colle-le sur le Discord.",
    run = function() if ns.ShowIdea then ns:ShowIdea() end end },
  { key = "help:tour", kind = "action", button = "Voir", label = "Visite de la fenêtre", desc = "Quatre bulles pour savoir où tout se trouve.",
    run = function() if ns.ShowTour then ns:ShowTour() end end },
  { key = "help:discord", kind = "action", button = "Copier le lien", label = "Discord de FORGEVER",
    desc = "Aide, idées et annonces des nouvelles versions.", run = function() ns:ShowLink("discord") end },
  { key = "help:page", kind = "action", button = "Copier le lien", label = "Page de FORGEVER sur CurseForge",
    desc = "À donner à un ami, ou pour lire les notes de version.", run = function() ns:ShowLink("page") end },
  { key = "help:commands", kind = "action", button = "Afficher", label = "Commandes", desc = "Tout ce que tu peux taper après /wfo, dans la discussion.",
    run = function() local f = SlashCmdList and SlashCmdList.WFOPTIMIZER; if f then f("aide") end end },
}, 30)

---------------------------------------------------------------------------
-- Ce qu'on montre : un sujet, ou tout ce qui répond à la recherche
---------------------------------------------------------------------------
local function haystack(r, g, c)
  local t = { r.label or "", r.desc or "", g.title or "", c.label, c.words or "" }
  if ns.LANG == "en" then for i = 1, #t do t[i] = t[i] .. " " .. ns.Tr(t[i]) end end
  return ns.Fold(table.concat(t, " "))
end
-- Une option qui dépend d'une autre ne s'affiche que quand celle-ci est active
local function unfolded(r)
  local p, n = r.parent, 0
  while p and n < 5 do
    if not ns:Confort(p) then return false end
    local pr = ns.ConfortRow(p)
    p, n = pr and pr.parent, n + 1
  end
  return true
end
-- « À découvrir » : les aides les plus parlantes, par moment de jeu (les vraies lignes des Réglages : même interrupteur)
local DISCOVER = {
  { title = "En quête", keys = { "questMarks", "questAreas", "questItem", "questDropTip", "questReward", "arrow" } },
  { title = "Sacs, butin et marchands", keys = { "bagView", "bagArrows", "bagsFull", "quickLoot", "sellJunk", "autoRepair", "lootToast" } },
  { title = "Donjons et raids", keys = { "dungeonWindow", "bossAlert", "rollWho" } },
  { title = "Champs de bataille", keys = { "bgHelper", "bgStats", "bgLive" } },
  { title = "Équipement et infobulles", keys = { "tooltip", "charSheet", "itemCounts" } },
  { title = "Dans l'infobulle d'un objet", keys = { "useQuest", "useProf", "useSpecial" } },
  { title = "Rappels", keys = { "buffReminder", "trainerAlert", "petAlert" } },
  { title = "Écran et carte", keys = { "infoBar", "mapLandmarks", "cameraZoom", "chatHistory" } },
}
ns.DISCOVER = DISCOVER
local GUIDE_ROW = { key = "discover:guide", kind = "action", button = "Ouvrir", label = "Réglages guidés",
  desc = "Quelques écrans pour choisir tes aides une à une.", run = function() if ns.ShowSetupGuide then ns:ShowSetupGuide() end end }
local function discoverRows()
  local out = { GUIDE_ROW }
  for _, grp in ipairs(DISCOVER) do
    local first = true
    for _, k in ipairs(grp.keys) do
      local r = ns.ConfortRow and ns.ConfortRow(k)
      if r and r.label and not (r.hide and r.hide()) and (not r.parent or unfolded(r)) then
        if first then out[#out + 1] = { header = grp.title }; first = false end
        out[#out + 1] = r
      end
    end
  end
  return out
end
-- Recherche : quelques mots courants en plus de ceux des textes (« bg », « hv », « sac »…)
local ALSO = { bg = "champ bataille jcj", pvp = "champ bataille jcj", jcj = "champ bataille", hv = "hotel ventes", ah = "hotel ventes",
  sac = "sacs", bag = "sacs", quete = "quetes", quest = "quetes", buff = "buffs rappel", donjon = "donjons", raid = "donjons raids" }
ns._SearchAlso = ALSO
-- L'essentiel de chaque sujet (21/12/2026, « tout doit être facile à trouver et comprendre », choix « L'essentiel
-- d'abord ») : ce qu'un joueur cherche en premier ; le reste derrière « Plus de réglages ». Sujet absent : court, tout est
-- montré. Les réglages fins d'une aide allumée : derrière son bouton « Options ».
local ESSENTIAL = {
  general = { "module:perso", "module:guild", "lang", "accent", "setupGuide", "profile", "profileByClass" },
  combat = { "buffReminder", "threatBar", "drainPreview", "executeKill", "breathAlert", "hideErrors", "classColors", "trinketBar" },
  equip = { "bagArrows", "charSheet", "gearScore", "inspectGear", "setPrompt", "setBar", "durability" },
  infobulles = { "tooltip", "tooltipBis", "itemCounts", "npcLoot", "bossDrops", "tipMouse" },
  sacs = { "bagView", "bagIlvl", "bagGreyJunk", "bagsFull", "foodMenu" },
  butin = { "farm", "quickLoot", "autoRepair", "sellJunk", "restock", "destroyWarn", "lootToast" },
  metiers = { "disChain", "gatherMap", "cdAlert", "profLearnTab", "nodeGlow", "peche" },
  quetes = { "autoAccept", "autoTurnIn", "questDropTip", "questMarks", "questReward", "questXP", "questItem" },
  donjons = { "groupFinder", "dungeonWindow", "bossAlert", "rollMarks", "rollWindow", "prepWindow" },
  carte = { "questAreas", "arrow", "flightTimes", "mapLandmarks", "mapFog", "mapZoneLevel" },
  social = { "inviteOn", "duelOn", "autoSummon", "copyChat", "chatHistory" },
}
ns._ESSENTIAL = ESSENTIAL -- (tests)
local MAIN = {}
for cat, list in pairs(ESSENTIAL) do MAIN[cat] = {}; for _, k in ipairs(list) do MAIN[cat][k] = true end end
-- L'aide dont dépend cette ligne, nil si elle se montre toujours (parties de l'addon, pages du menu : leur
-- interrupteur est dans un autre sujet)
local function owner(r)
  local top = nil
  for _ = 1, 5 do
    if not r or not r.parent or r.flat or r.parent:find("^module:") or r.parent:find("^page:") then return top end
    r = ns.ConfortRow(r.parent); top = r
  end
  return top
end
-- Lignes d'un sujet sans recherche : l'essentiel, « Plus de réglages », puis le reste s'il est ouvert
local function shortRows(cat, c)
  local out, rest, on, n = {}, {}, 0, 0
  local main, blocks = MAIN[cat], {} -- (blocks : une aide et ses options, rangées ensuite dans l'ordre d'ESSENTIAL)
  wipe(state.kids)
  local last = {}
  for _, g in ipairs(ns.CONFORT_ROWS) do
    if g.cat == c.key and (not g.side or sideOn(g.side)) then
      for _, r in ipairs(g.rows) do
        if not (r.hide and r.hide()) and unfolded(r) then
          local o = owner(r)
          if o then state.kids[o.key] = (state.kids[o.key] or 0) + 1 end
          local root = o or r
          local first = not main or main[root.key] or (root.parent or ""):find("^module:") ~= nil
          if not first and not o then n = n + 1; if not r.kind and ns:Confort(r.key) == true then on = on + 1 end end
          do -- (26/12/2026, « toutes les options d'une catégorie visibles sans devoir déplier » : plus de bouton « Options »)
            local t = first and out or rest
            -- (titres de groupe : inutiles devant quelques lignes choisies)
            if (not main or not first) and last[t] ~= g.title then last[t] = g.title; t[#t + 1] = { header = g.title } end
            if main and first then
              local k = main[root.key] and root.key or root.parent
              blocks[k] = blocks[k] or {}; table.insert(blocks[k], r)
            else t[#t + 1] = r end
          end
        end
      end
    end
  end
  for _, k in ipairs(ESSENTIAL[cat] or {}) do for _, r in ipairs(blocks[k] or {}) do out[#out + 1] = r end end
  -- (le reste du sujet : à la suite, sous ses titres de groupe ; plus de ligne « Plus de réglages » à ouvrir)
  for _, x in ipairs(rest) do out[#out + 1] = x end
  return out
end
-- Lignes d'un sujet (ou de tous, avec une recherche) ; per : nombre de réglages trouvés dans chaque sujet
local function compute(cat, q)
  local out, per, words = {}, {}, {}
  for w in ns.Fold(q or ""):gmatch("%S+") do words[#words + 1] = w end
  local searching = #words > 0
  if not searching and cat == "decouvrir" then return discoverRows(), per end
  for _, c in ipairs(ns.CONFORT_CATS) do
    if catShown(c) and (searching or c.key == cat) then
      local last
      for _, g in ipairs(ns.CONFORT_ROWS) do
        if g.cat == c.key and (not g.side or sideOn(g.side)) then
          for _, r in ipairs(g.rows) do
            local ok = not (r.hide and r.hide())
            if ok and searching then
              local h = haystack(r, g, c)
              for _, w in ipairs(words) do
                if not h:find(w, 1, true) then
                  -- (mot courant : l'un de ses équivalents suffit)
                  local any = false
                  for alt in (ALSO[w] or ""):gmatch("%S+") do if h:find(alt, 1, true) then any = true end end
                  if not any then ok = false end
                end
              end
            elseif ok then ok = unfolded(r) end
            if ok then
              if last ~= g.title then
                last = g.title
                out[#out + 1] = { header = searching and (ns.Tr(c.label) .. "  ›  " .. ns.Tr(g.title)) or g.title }
              end
              out[#out + 1] = r
              per[c.key] = (per[c.key] or 0) + 1
            end
          end
        end
      end
    end
  end
  return out, per
end
ns._ConfortRows = compute
ns._SettingsShort = function(cat) for _, c in ipairs(ns.CONFORT_CATS) do if c.key == cat then return shortRows(cat, c) end end end -- (tests)
-- Tous les réglages de ce côté de la fenêtre, sujet par sujet (recherche unique, Recherche.lua)
function ns._EachSetting(fn)
  for _, c in ipairs(ns.CONFORT_CATS) do
    for _, g in ipairs(catShown(c) and ns.CONFORT_ROWS or {}) do
      if g.cat == c.key and (not g.side or sideOn(g.side)) then
        for _, r in ipairs(g.rows) do if r.label and not (r.hide and r.hide()) then fn(r, c) end end
      end
    end
  end
end

-- Réglages de départ : ce qui a été changé dans un sujet
local function eachChanged(cat, fn)
  for _, g in ipairs(ns.CONFORT_ROWS) do
    if g.cat == cat and (not g.side or sideOn(g.side)) then
      for _, r in ipairs(g.rows) do
        if not (r.hide and r.hide()) then
          local one = { r }
          for _, m in ipairs(r.more or {}) do one[#one + 1] = m end
          for _, x in ipairs(one) do
            local has, def = ns.ConfortDefault(x)
            if has and ns:Confort(x.key) ~= def then fn(x, def) end
          end
        end
      end
    end
  end
end
-- Aides allumées d'un sujet, et leur nombre en tout (leurs options ne comptent pas ; rien à compter dans l'aide)
local function counts(cat, each)
  local on, all = 0, 0
  local function add(r)
    if r and r.key and not r.kind and not owner(r) and not (r.hide and r.hide()) then
      all = all + 1
      if ns:Confort(r.key) == true and unfolded(r) then on = on + 1; if each then each(r) end end
    end
  end
  if cat == "decouvrir" then
    for _, grp in ipairs(DISCOVER) do for _, k in ipairs(grp.keys) do add(ns.ConfortRow(k)) end end
  else
    for _, g in ipairs(ns.CONFORT_ROWS) do if g.cat == cat and (not g.side or sideOn(g.side)) then for _, r in ipairs(g.rows) do add(r) end end end
  end
  return on, all
end
ns._ConfortCounts = counts
local function changed(cat) local n = 0; eachChanged(cat, function() n = n + 1 end); return n end
local function resetCat(cat)
  local todo = {}
  eachChanged(cat, function(x, def) todo[#todo + 1] = { x.key, def } end)
  for _, t in ipairs(todo) do ns:SetConfort(t[1], t[2]) end
  ns:ShowHub("settings")
end
ns._SettingsReset = resetCat -- (tests)
-- « Tout couper » (30/12/2026) : toutes les aides allumées du sujet d'un coup ; leurs options gardent leur valeur, et
-- « Réglages de départ » les rallume comme au premier jour
-- (seulement les aides : jamais une partie de l'addon, un module ni une page, ni ce que « Réglages de départ » ne rend
-- pas — noReset : réglages par classe, classement des joueurs)
local function helpersOn(cat)
  local l = {}
  counts(cat, function(r) if not (r.noReset or r.key:find("^module:") or r.key:find("^addon:") or r.key:find("^page:")) then l[#l + 1] = r.key end end)
  return l
end
local function offCat(cat)
  local todo = helpersOn(cat)
  for _, k in ipairs(todo) do ns:SetConfort(k, false) end
  ns:ShowHub("settings")
  return #todo
end
ns._SettingsAllOff = offCat -- (tests)

---------------------------------------------------------------------------
-- Réglages à droite d'une ligne
---------------------------------------------------------------------------
local function optionLabel(r, v)
  for _, o in ipairs(r.options or {}) do if o[1] == v then return o[2] end end
  return r.options and r.options[1] and r.options[1][2] or ""
end
-- Un des trois emplacements de la ligne : bouton (choix, action) ou zone de texte
local function widget(row, i)
  local w = row.ctl[i]
  if w then return w end
  w = { btn = makeButton(row, "", 100, 26, function(self)
    local r = row.ctl[i].r
    if not r then return end
    if r.kind == "action" then r.run(self); return end
    ns._OpenChoiceMenu(self, r.options, function(v) ns:SetConfort(r.key, v); draw() end, ns:Confort(r.key))
  end), r = false }
  local e = CreateFrame("EditBox", nil, row)
  e:SetSize(80, 26); e:SetAutoFocus(false); e:SetJustifyH("CENTER"); setFont(e, "medium", 12)
  e.box = box(e, "BACKGROUND", 6)
  e:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
  e:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
  -- L'option est retenue au début de la saisie : un clic ailleurs redessine la page avant la fin de la saisie
  e.item = false
  e:SetScript("OnEditFocusGained", function(self) self.item = row.ctl[i].r end)
  e:SetScript("OnEditFocusLost", function(self)
    local r = self.item
    self.item = false
    if not r then return end
    local t = strtrim(self:GetText() or "")
    if t == "" then t = r.def or "" end
    if t ~= ns:Confort(r.key) then ns:SetConfort(r.key, t) end
    if row.ctl[i].r == r then self:SetText(t) end
  end)
  w.edit = e
  row.ctl[i] = w
  return w
end
-- Pose un réglage à droite ; renvoie la place prise
local function place(row, i, r, right)
  local w = widget(row, i)
  w.r = r
  local f
  if r.kind == "text" then
    f = w.edit; w.btn:Hide()
    f:SetWidth(r.width or 80); f:SetMaxLetters(r.max or 20)
    if not f:HasFocus() then f:SetText(tostring(ns:Confort(r.key) or "")) end
    f.box:SetColors(skin().row, skin().border); f:SetTextColor(rgb(skin().text))
  else
    f = w.btn; w.edit:Hide()
    local t = r.kind == "action" and r.button or (ns.Tr(optionLabel(r, ns:Confort(r.key))) .. " ▾")
    f:SetLabel(t)
    local tw = f.text:GetStringWidth()
    f:SetWidth(math.max(r.width or 64, math.ceil((ns.isNum(tw) and tw or #t * 7) + (f.arrowW or 0) + 26)))
  end
  f:ClearAllPoints(); f:SetPoint("RIGHT", row, "RIGHT", -right, 0)
  if r.kind ~= "text" then f:Restyle() end
  f:Show()
  return f:GetWidth() + 8
end

local descRoom = setmetatable({}, { __mode = "k" }) -- (place de la description sur chaque ligne)
local function makeRow(v)
  local r = CreateFrame("Button", nil, v)
  r.box = box(r, "BACKGROUND", 6)
  r.icon = r:CreateTexture(nil, "ARTWORK"); r.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  r.name = text(r, "GameFontHighlight", 14, "medium"); r.name:SetWordWrap(false)
  r.desc = text(r, "GameFontHighlightSmall", 12); r.desc:SetWordWrap(false)
  r.body = text(r, "GameFontHighlightSmall", 12); r.body:SetWordWrap(true); r.body:SetPoint("TOPLEFT", TEXT_X, -28); r.body:SetSpacing(2)
  r.head = text(r, "GameFontNormal", 12, "bold"); r.head:SetPoint("BOTTOMLEFT", TEXT_X, 8); r.head:SetPoint("RIGHT", -12, 0); r.head:SetWordWrap(false)
  r.count = text(r, "GameFontHighlight", 12, "medium"); r.count:SetPoint("RIGHT", -44, 0); r.count:SetJustifyH("RIGHT")
  r.fold = text(r, "GameFontHighlight", 14, "bold"); r.fold:SetPoint("RIGHT", -16, 0); r.fold:SetJustifyH("RIGHT")
  r.line = r:CreateTexture(nil, "ARTWORK"); r.line:SetTexture(WHITE); r.line:SetHeight(1); r.line:SetPoint("BOTTOMLEFT", TEXT_X, 0); r.line:SetPoint("BOTTOMRIGHT", 0, 0)
  local sw = CreateFrame("Frame", nil, r); sw:SetSize(36, 20); sw:SetPoint("LEFT", 12, 0); sw.track, sw.knob = false, false
  r.switch = sw
  r.ctl, r.x, r.hover = {}, false, false
  -- (un sujet sur une carte, ses réglages à nu avec un filet entre eux ; plaque seulement au survol ou sur le réglage demandé)
  function r:Restyle()
    local s, x = skin(), self.x
    if not x or x.header then self.box:SetShown(false) return end
    if x.topic then self.box:SetColors(self.hover and s.hover or ns._Tones().card, s.border) return end
    local focus = state.focus == x.key
    if focus then self.box:SetColors(s.hover, accent())
    elseif self.hover and x.kind ~= "info" then self.box:SetColors(s.hover, nil, 0.6)
    else self.box:SetShown(false) end
  end
  r:SetScript("OnEnter", function(self)
    self.hover = true; self:Restyle()
    local x = self.x
    if not x or x.header or x.topic or x.kind == "info" then return end
    -- À gauche de la ligne, à sa hauteur, jamais sur les réglages (25/12/2026 : « il ne faut pas masquer les options des
    -- options » : l'infobulle et son aperçu descendaient sur les sous-options de la ligne survolée)
    GameTooltip:SetOwner(self, "ANCHOR_NONE")
    GameTooltip:ClearAllPoints(); GameTooltip:SetPoint("TOPRIGHT", self, "TOPLEFT", -6, 0)
    ns.TrAdd(GameTooltip, x.label, 1, 0.82, 0)
    if x.desc then ns.TrAdd(GameTooltip, x.desc, 1, 1, 1, true) end
    if x.tip then ns.TrAdd(GameTooltip, x.tip, 0.75, 0.75, 0.75, true) end
    local has, def = ns.ConfortDefault(x)
    if has and ns:Confort(x.key) ~= def then
      local was = x.kind == "choice" and optionLabel(x, def) or (x.kind == nil and (def and "activé" or "coupé")) or nil
      if was then ns.TrAdd(GameTooltip, "Au départ : " .. ns.Tr(was), 0.6, 0.7, 0.85) end
    end
    GameTooltip:Show()
    -- Ce que le réglage affiche dans le jeu, sous son infobulle (Apercus.lua)
    if ns.ShowPreview then pcall(ns.ShowPreview, x.key, GameTooltip) end
  end)
  r:SetScript("OnLeave", function(self) self.hover = false; self:Restyle(); GameTooltip:Hide(); if ns.HidePreview then ns.HidePreview() end end)
  r:SetScript("OnClick", function(self)
    local x = self.x
    if not x or x.header or (x.kind and not x.fold) then return end
    state.focus = false
    if x.fold then x.run() return end
    if x.topic then state.open(x.topic.key) return end
    ns:SetConfort(x.key, not ns:Confort(x.key))
    if PlaySound and SOUNDKIT and SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON then pcall(PlaySound, SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON) end
    draw()
  end)
  return r
end

-- Texte d'aide : toute sa longueur, sur plusieurs lignes
local function infoHeight(v, x)
  v.measure:SetText(x.desc)
  local h = v.measure:GetStringHeight()
  return 42 + math.max(14, ns.isNum(h) and math.ceil(h) or 14)
end
-- Description longue : la ligne s'agrandit pour l'afficher en entier (2 ou 3 lignes) au lieu de la couper
local DESC_LINE = 14
local descLines = setmetatable({}, { __mode = "k" })
local fill
local function linesOf(v, x)
  local note = x.note and x.note() or ""
  local sig = tostring(ns:Confort(x.key)) .. "|" .. note .. "|" .. (hub.query or "") .. "|" .. tostring(state.kids[x.key]) .. tostring(state.opts[x.key])
  local c = descLines[x]
  if c and c.sig == sig then return c.n end
  local probe = descRoom[v] or makeRow(v) -- (ligne cachée qui sert à mesurer)
  descRoom[v] = probe
  fill(probe, x, 0, ROW_H)
  probe:Hide()
  local need, room = probe.desc:GetUnboundedStringWidth(), descRoom[probe]
  local n = 1
  if ns.isNum(need) and ns.isNum(room) and room > 40 and need > room then n = math.min(3, math.ceil(need / room)) end
  descLines[x] = { sig = sig, n = n }
  return n
end
local function heightOf(v, x)
  if x.topic then return TOPIC_H + GAP end
  if x.header then return HEAD_H end
  if x.kind == "info" then return infoHeight(v, x) end
  return ROW_H + (linesOf(v, x) - 1) * DESC_LINE
end

fill = function(row, x, y, h)
  local s = skin()
  row.x = x
  local nest = (x.parent and not x.flat and (hub.query or "") == "") and 24 or 0
  row:ClearAllPoints(); row:SetPoint("TOPLEFT", LIST_X + nest, TOP - y); row:SetSize(LIST_W - nest, h - (x.topic and GAP or 0))
  for _, w in ipairs(row.ctl) do w.r = false; w.btn:Hide(); w.edit:Hide() end
  row.head:SetShown(x.header ~= nil); row.line:SetShown(not x.topic); row.line:SetVertexColor(rgb(s.border, x.header and 1 or 0.5))
  row.count:SetShown(x.topic ~= nil); row.fold:SetShown(x.topic ~= nil)
  row.icon:Hide(); row.body:Hide(); row.desc:Hide(); row.switch:Hide()
  if x.header then
    row.name:Hide()
    row.head:SetText(x.header); row.head:SetTextColor(rgb(s.muted))
    row:EnableMouse(false); row:Show(); row:Restyle()
    return
  end
  row:EnableMouse(true)
  setFont(row.name, x.topic and "bold" or "medium", x.topic and 15 or 14)
  row.icon:ClearAllPoints(); row.icon:SetPoint("LEFT", x.topic and 14 or TEXT_X, 0); row.icon:SetSize(x.topic and 34 or 28, x.topic and 34 or 28)
  row.name:ClearAllPoints(); row.name:SetText(x.topic and x.topic.label or x.label); row.name:SetTextColor(rgb(s.text)); row.name:Show()
  if x.topic then
    local on, all = counts(x.topic.key)
    row.icon:SetTexture(x.topic.icon); row.icon:Show()
    row.count:SetText(all > 0 and string.format(ns.FrEn(on > 1 and "%d sur %d allumés" or "%d sur %d allumé", "%d of %d on"), on, all) or "")
    row.count:SetTextColor(rgb(on > 0 and s.text or s.muted))
    row.fold:SetText(x.open and "–" or "+"); row.fold:SetTextColor(rgb(s.muted))
    row.name:SetPoint("TOPLEFT", TEXT_X, -11); row.name:SetPoint("RIGHT", row, "RIGHT", -190, 0)
    row.desc:ClearAllPoints(); row.desc:SetPoint("TOPLEFT", TEXT_X, -33); row.desc:SetPoint("RIGHT", row, "RIGHT", -190, 0); row.desc:SetWordWrap(false)
    row.desc:SetText(x.topic.desc); row.desc:SetTextColor(rgb(s.muted)); row.desc:Show()
    row:Show(); row:Restyle()
    return
  end
  if x.kind == "info" then
    row.name:SetPoint("TOPLEFT", TEXT_X, -8); row.name:SetPoint("RIGHT", row, "RIGHT", -12, 0)
    row.body:SetWidth(LIST_W - nest - TEXT_X - 14); row.body:SetText(x.desc); row.body:SetTextColor(rgb(s.muted)); row.body:Show()
    row:Show(); row:Restyle()
    return
  end
  local right, n = 12, 0
  local on = x.kind or ns:Confort(x.key)
  if not x.kind then setSwitch(row.switch, on and true or false) end
  if x.kind then n = 1; right = right + place(row, 1, x, right) end
  -- De droite à gauche : le premier réglage reste le plus à gauche. Coupée, l'option ne montre que son interrupteur
  local more = on and x.more or {}
  for i = #more, 1, -1 do
    n = n + 1
    right = right + place(row, n, more[i], right)
  end
  -- Réglages fins de cette aide : ouverts sur place, en dessous
  local kids = false -- (26/12/2026 : les options d'une aide allumée sont montrées sous elle, sans bouton)
  if kids then
    n = n + 1
    right = right + place(row, n, { kind = "action", key = "opts:" .. x.key, button = state.opts[x.key] and "Masquer les options" or string.format(ns.Tr("Options (%d)"), kids),
      run = function() state.opts[x.key] = not state.opts[x.key] or nil; draw() end }, right)
  end
  local left = TEXT_X
  if x.icon then row.icon:SetTexture(x.icon); row.icon:Show(); left = TEXT_X + 40 end
  row.name:SetPoint("TOPLEFT", left, -7); row.name:SetPoint("RIGHT", row, "RIGHT", -right - 6, 0)
  row.desc:ClearAllPoints(); row.desc:SetPoint("TOPLEFT", left, -26); row.desc:SetPoint("RIGHT", row, "RIGHT", -right - 6, 0)
  descRoom[row] = LIST_W - nest - left - right - 6
  row.desc:SetWordWrap(h > ROW_H)
  local note = x.note and x.note()
  local d = x.desc or ""
  if note then d = note .. " · " .. d end
  row.desc:SetText(d); row.desc:SetTextColor(rgb(s.muted)); row.desc:Show()
  row:Show(); row:Restyle()
end

---------------------------------------------------------------------------
-- Page
---------------------------------------------------------------------------
local navRow = {} -- les cinq parties, dans la liste de gauche
local function build()
  local v = CreateFrame("Frame", nil, hub.body)
  v:SetAllPoints(hub.body)
  v.nav, v.rows = navRow, {}
  v.measure = text(v, "GameFontHighlightSmall", 12); v.measure:SetWordWrap(true); v.measure:SetSpacing(2); v.measure:SetWidth(LIST_W - TEXT_X - 14); v.measure:SetAlpha(0)
  v.measure:SetPoint("TOPLEFT", LIST_X, TOP)
  v:EnableMouseWheel(true)
  v:SetScript("OnMouseWheel", function(_, d) state.off, state.focus = state.off - d * 2, false; if ns._CloseChoiceMenu then ns._CloseChoiceMenu() end; draw() end)
  v.bar = ns._HubSlimBar(v, AREA - 8, function(p) state.off = p; draw() end)
  v.bar:SetPoint("TOPRIGHT", v, "TOPLEFT", BODY_W, TOP - 4)
  v.none = text(v, "GameFontHighlight", 13); v.none:SetPoint("TOPLEFT", LIST_X + 4, TOP - 8); v.none:SetWidth(LIST_W - 30)
  return v
end
-- Ouvre un sujet sur place (celui d'avant se referme) ; déjà ouvert : le referme
function state.open(key)
  state.shut = state.cat == key and not state.shut
  state.cat, state.off = key, 0
  ns:ShowHub("settings")
end
function ns._SettingsRow()
  local out = {}
  for i, t in ipairs(ns.CONFORT_TABS) do
    local b, cats = navRow[i], tabCats(i)
    if not b then
      b = ns._PartButton("set:" .. i, t.label, t.icon, function(self)
        hub.query = nil
        state.cat, state.off, state.focus, state.shut = self.first, 0, false, true
        ns:ShowHub("settings")
      end)
      navRow[i] = b
    end
    b.first = cats[1] and cats[1].key
    if b.first then out[#out + 1] = b else b:Hide() end
  end
  return out
end
local function drawNav(per, q)
  for i in ipairs(ns.CONFORT_TABS) do
    local b, n = navRow[i], 0
    if b and b.first then
      for _, c in ipairs(tabCats(i)) do n = n + (per[c.key] or 0) end
      -- (recherche : le nombre de réglages trouvés dans chaque partie)
      local found = q ~= "" and n > 0
      b.badge.text:SetText(found and tostring(n) or ""); b.badge:SetWidth(n > 9 and 25 or 17); b.badge:SetShown(found)
      b:SetAlpha(q ~= "" and n == 0 and 0.45 or 1)
      b.active = q == "" and tabOf(state.cat) == i
      ns.StyleNavButton(b)
    end
  end
  ns._FitTopNav(hub.topNav)
end
draw = function()
  AREA = BODY_H + TOP
  if hub.settingsView then hub.settingsView.bar:SetLong(AREA - 8) end
  local v = hub and hub.settingsView
  if not v or not v:IsShown() then return end
  local q = hub.query or ""
  local list, per = {}, {}
  wipe(state.kids)
  if q ~= "" then list, per = compute(state.cat, q)
  else
    local cats = tabCats(tabOf(state.cat))
    if #cats == 1 then state.shut = false end
    for _, c in ipairs(cats) do
      local open = c.key == state.cat and not state.shut
      list[#list + 1] = { topic = c, open = open }
      if open then for _, x in ipairs(c.key == "decouvrir" and (compute(c.key, "")) or shortRows(c.key, c)) do list[#list + 1] = x end end
    end
  end
  state.list = list
  local hs = {}
  for i, x in ipairs(list) do hs[i] = heightOf(v, x) end
  -- Dernière position utile : tout ce qui suit tient dans la page
  local maxOff, sum = #list, 0
  while maxOff > 0 and sum + hs[maxOff] <= AREA do sum = sum + hs[maxOff]; maxOff = maxOff - 1 end
  -- Ligne demandée par un lien ou par la recherche : en vue, à peu près au milieu
  if state.focus and state.seek then
    for i, x in ipairs(list) do if x.key == state.focus then state.off = i - 5 end end
    state.seek = false
  end
  -- Sujet ouvert par un lien : son titre en haut
  if state.top then
    state.top = false
    for i, x in ipairs(list) do if x.topic and x.topic.key == state.cat then state.off = i - 1 end end
  end
  state.off = math.max(0, math.min(state.off, maxOff))
  local y, n = 0, 0
  for i = state.off + 1, #list do
    -- (un titre ne reste jamais seul en bas de la page)
    if y + hs[i] + (list[i].header and hs[i + 1] or 0) - GAP > AREA then break end
    n = n + 1
    v.rows[n] = v.rows[n] or makeRow(v)
    fill(v.rows[n], list[i], y, hs[i])
    y = y + hs[i]
  end
  for i = n + 1, #v.rows do v.rows[i].x = false; v.rows[i]:Hide() end
  v.bar:Set(state.off, n, maxOff + n)
  v.none:SetText(#list == 0 and "Aucun réglage ne correspond à « " .. q .. " »." or "")
  v.none:SetTextColor(rgb(skin().muted))
  drawNav(per, q)
  -- Compteur de la barre de recherche
  local found = 0
  for _, k in pairs(per) do found = found + k end
  hub.searchBox.count:SetText(q ~= "" and (found == 0 and "aucun résultat" or (found .. " résultat" .. (found > 1 and "s" or ""))) or "")
  -- « Réglages de départ », seulement quand il y a quelque chose à remettre
  clearToolbar()
  local nTool = 0
  local function catLabel()
    for _, c in ipairs(ns.CONFORT_CATS) do if c.key == state.cat then return ns.Tr(c.label) end end
    return ""
  end
  if q == "" and not state.shut and changed(state.cat) > 0 then
    nTool = nTool + 1
    toolButton(nTool, "Réglages de départ", 150, function()
      local label, cat = catLabel(), state.cat
      ns.Ask({ text = "|cff5cb0ffFORGEVER|r\n\nRemettre comme au départ tous les réglages de « " .. label .. " » ?",
        onAccept = function() resetCat(cat) end })
    end, nil, "ghost")
  end
  -- « Tout couper », seulement quand le sujet ouvert a une aide allumée
  if q == "" and not state.shut and state.cat ~= "decouvrir" and #helpersOn(state.cat) > 0 then
    nTool = nTool + 1
    toolButton(nTool, ns.FrEn("Tout couper", "Turn all off"), 110, function()
      local label, cat = catLabel(), state.cat
      ns.Ask({ text = "|cff5cb0ffFORGEVER|r\n\n" .. string.format(ns.FrEn("Couper toutes les aides de « %s » ? « Réglages de départ » les remet comme au premier jour.",
        "Turn off every helper of “%s”? “Default settings” brings them back as on day one."), label),
        onAccept = function() offCat(cat) end })
    end, nil, "ghost")
  end
  fitToolbar()
end

PAGE_FUNCS.settings = function()
  ns._HideRows()
  hub.free:SetText("")
  hub.scroll:Hide()
  clearToolbar()
  hub.pageTitle:SetText("Réglages")
  -- Sujet de l'autre côté de la fenêtre, ou première ouverture : le premier de celui-ci
  local cur
  for i = 1, #ns.CONFORT_TABS do for _, c in ipairs(tabCats(i)) do if not cur or c.key == state.cat then cur = c end end end
  if state.cat ~= cur.key then state.cat, state.off = cur.key, 0 end
  hub.pageSub:SetText((hub.query or "") ~= "" and "Résultats dans tous les réglages." or "Clique sur un sujet pour l'ouvrir. L'interrupteur allume ou coupe une aide tout de suite.")
  if (hub.query or "") ~= state.q then state.q, state.off = hub.query or "", 0 end
  hub.settingsView = hub.settingsView or build()
  hub.kept = hub.settingsView
  ns:ConfortRefresh()
  hub.settingsView:Show()
  draw()
end

-- Ouvre les réglages sur un sujet (« carte ») ou sur un réglage, qui s'affiche alors encadré
function ns:ShowSettings(what)
  local cat, focus, guildSide
  for _, c in ipairs(ns.CONFORT_CATS) do if c.key == what then cat, guildSide = c.key, c.side == "guild" end end
  for _, g in ipairs(ns.CONFORT_ROWS) do
    for _, r in ipairs(g.rows) do
      if not cat and r.key == what then
        -- Option repliée sous une autre qui est coupée : c'est celle-ci qu'on montre
        while r.parent and not unfolded(r) and ns.ConfortRow(r.parent) do r = ns.ConfortRow(r.parent) end
        -- (rangée dans les options d'une aide, ou sous « Plus de réglages » : ouvert)
        local o = owner(r)
        if o then state.opts[o.key] = true end
        if MAIN[g.cat] and not MAIN[g.cat][(o or r).key] then state.all[g.cat] = true end
        cat, focus, guildSide = g.cat, r.key, g.side == "guild" or g.cat == "guilde"
      end
    end
  end
  if cat then state.cat, state.off, state.focus, state.seek, state.shut, state.top = cat, 0, focus or false, focus ~= nil, false, focus == nil end
  if hub then hub.query = nil end
  state.q = ""
  ns:ShowHub(guildSide and "settings:guild" or "settings:perso")
end

---------------------------------------------------------------------------
-- Fenêtre d'une liste d'objets (« À vendre », réapprovisionnement, objets à ne jamais proposer…)
-- ns.CONFORT_LISTS[nom] = { title, hint, empty, ids(), add(id), remove(id), amount(id[, n]), spell }
-- (spell : la liste tient des sorts, pas des objets ; add absent : rien ne se dépose)
---------------------------------------------------------------------------
local LW, LROW, LN = 360, 34, 9
local win
local function dropped()
  if not GetCursorInfo then return end
  local kind, id = GetCursorInfo()
  if kind == "item" and ns.isNum(id) then ClearCursor(); return id end
end
local function drawList()
  local f, l = win, ns.CONFORT_LISTS[win.which]
  local ids = {}
  for id in pairs(l.ids()) do if type(id) == "number" then ids[#ids + 1] = id end end
  table.sort(ids)
  f.off = math.max(0, math.min(f.off, #ids - LN))
  f.title:SetText(l.title); f.hint:SetText(l.hint)
  f.none:SetText(#ids == 0 and l.empty or "")
  for i = 1, LN do
    local r, id = f.rows[i], ids[f.off + i]
    if id then
      if not r then
        r = CreateFrame("Button", nil, f); r:SetSize(LW - 36, LROW - 2); r:SetPoint("TOPLEFT", 14, -74 - (i - 1) * LROW)
        r.box = box(r, "BACKGROUND", 6)
        r.icon = r:CreateTexture(nil, "ARTWORK"); r.icon:SetSize(24, 24); r.icon:SetPoint("LEFT", 6, 0); r.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        r.del = makeButton(r, "×", 24, 22, function() ns.CONFORT_LISTS[win.which].remove(r.id); drawList() end, "ghost"); r.del:SetPoint("RIGHT", -4, 0)
        local e = CreateFrame("EditBox", nil, r); e:SetSize(52, 22); e:SetPoint("RIGHT", r.del, "LEFT", -6, 0)
        e:SetAutoFocus(false); e:SetNumeric(true); e:SetMaxLetters(4); e:SetJustifyH("CENTER"); setFont(e, "medium", 12); e.box = box(e, "BACKGROUND", 5)
        e:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
        e:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
        -- L'objet est retenu au début de la saisie : la ligne peut en montrer un autre entre-temps (défilement, retrait)
        e.item, e.list = false, false
        e:SetScript("OnEditFocusGained", function(self) self.item, self.list = r.id, win.which end)
        e:SetScript("OnEditFocusLost", function(self)
          local id, l2 = self.item, ns.CONFORT_LISTS[self.list or ""]
          self.item, self.list = false, false
          if id and l2 and l2.amount and l2.ids()[id] then l2.amount(id, tonumber(self:GetText()) or l2.amount(id)) end
          local cur = ns.CONFORT_LISTS[win.which]
          if r.id and cur.amount then self:SetText(tostring(cur.amount(r.id) or "")) end
        end)
        r.edit = e
        r.name = text(r, "GameFontHighlight", 12, "medium"); r.name:SetPoint("LEFT", r.icon, "RIGHT", 8, 0); r.name:SetWordWrap(false)
        r:SetScript("OnEnter", function(self)
          GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
          local l3 = ns.CONFORT_LISTS[win.which]
          if l3 and l3.spell then GameTooltip:SetSpellByID(self.id) else GameTooltip:SetHyperlink("item:" .. self.id) end
          GameTooltip:Show()
        end)
        r:SetScript("OnLeave", function() GameTooltip:Hide() end)
        r:SetScript("OnReceiveDrag", function() f:Receive() end)
        f.rows[i] = r
      end
      r.id = id
      local n, q
      if l.spell then n, q = ns:SpellLabel(id), 1 else n, q = itemName(id) end
      local c = ns.QTEXT[q or 1] or QCOLOR[1]
      r.icon:SetTexture(l.spell and ns:SpellIcon(id) or itemIcon(id)); r.name:SetText(n or ""); r.name:SetTextColor(c[1], c[2], c[3])
      r.box:SetColors(skin().row, skin().border)
      r.name:SetPoint("RIGHT", l.amount and r.edit or r.del, "LEFT", -6, 0)
      if l.amount then
        if not r.edit:HasFocus() then r.edit:SetText(tostring(l.amount(id) or "")) end
        r.edit.box:SetColors(skin().panel, skin().border); r.edit:SetTextColor(rgb(skin().text)); r.edit:Show()
      else r.edit:Hide() end
      r.del:Restyle(); r:Show()
    elseif r then r.id = nil; r:Hide() end
  end
end
function ns:ShowConfortList(which)
  if not ns.CONFORT_LISTS[which] then return end
  if win and win:IsShown() and win.which == which then win:Hide() return end
  if not win then
    local f = CreateFrame("Button", "FORGEVERConfortList", UIParent)
    f:SetSize(LW, 74 + LN * LROW + 12); f:SetPoint("CENTER", 260, 0); f:SetFrameStrata("FULLSCREEN_DIALOG"); f:EnableMouse(true)
    f.box = box(f, "BACKGROUND", 10)
    f:SetMovable(true); f:SetClampedToScreen(true); f:RegisterForDrag("LeftButton"); f:SetScript("OnDragStart", f.StartMoving); f:SetScript("OnDragStop", f.StopMovingOrSizing)
    f.title = text(f, "GameFontNormal", 14, "bold"); f.title:SetPoint("TOPLEFT", 14, -12)
    f.hint = text(f, "GameFontHighlightSmall", 11); f.hint:SetPoint("TOPLEFT", 14, -34); f.hint:SetWidth(LW - 28)
    f.none = text(f, "GameFontHighlight", 12); f.none:SetPoint("TOPLEFT", 16, -90); f.none:SetWidth(LW - 32)
    f.close = makeButton(f, "×", 26, 24, function() f:Hide() end, "ghost"); f.close:SetPoint("TOPRIGHT", -8, -8)
    f.rows, f.off = {}, 0
    f:EnableMouseWheel(true)
    f:SetScript("OnMouseWheel", function(_, d) f.off = f.off - d; drawList() end)
    function f:Receive()
      local id = dropped()
      local l4 = ns.CONFORT_LISTS[self.which]
      if id and l4.add then l4.add(id); drawList() end
    end
    f:SetScript("OnReceiveDrag", f.Receive)
    f:SetScript("OnClick", f.Receive)
    -- Échap ferme
    f:Hide()
    if UISpecialFrames then table.insert(UISpecialFrames, "FORGEVERConfortList") end
    win = f
  end
  win.which, win.off = which, 0
  win.box:SetColors(skin().panel, skin().border)
  win.title:SetTextColor(rgb(accent())); win.hint:SetTextColor(rgb(skin().muted)); win.none:SetTextColor(rgb(skin().muted))
  win.close:Restyle()
  win:Show()
  drawList()
end

end)
