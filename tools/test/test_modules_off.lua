-- Modules de FORGEVER (18/12/2026) : JcJ, Hôtel des ventes et Guilde sont des addons à part, décochables dans la liste
-- du jeu. Décoché, un module ne charge rien : FORGEVER démarre, ses pages s'ouvrent, l'hôtel des ventes, les jets de
-- butin et les messages de la guilde passent sans erreur ; les entrées du module disparaissent.
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
local fails = 0
local function check(label, ok, why) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why ~= nil) and (" · " .. tostring(why)) or "")); if not ok then fails = fails + 1 end end
local ERR = {}
geterrorhandler = function() return function(e) ERR[#ERR + 1] = tostring(e) end end
local function session(off)
  MODULES_OFF = off
  WFO_DB, ERR, EVENT_FRAMES = nil, {}, {}
  WFOHubFrame, WFOAuctionPanel, WFOAuctionTab = nil, nil, nil
  ns = LoadAddon("FORGEVER")
  local logged = {}
  local log = ns.LogError
  ns.LogError = function(self, msg, ...) logged[#logged + 1] = tostring(msg); if log then return log(self, msg, ...) end end
  FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
  local function try(label, fn) local ok, e = pcall(fn); if not ok then ERR[#ERR + 1] = label .. " : " .. tostring(e) end end
  for _, page in ipairs({ "pets", "rares", "cquests", "instances", "home", "pvp", "guild", "g:members", "g:events", "g:pvp", "g:speed", "g:ach", "g:map", "settings:perso", "settings:guild" }) do
    try(page, function() ns:ShowHub(page); RunTimers() end)
  end
  AuctionHouseFrame = MockFrame.new("AuctionHouseFrame"); AuctionHouseFrame._shown = true
  try("hôtel des ventes", function() FireEvent("AUCTION_HOUSE_SHOW"); RunTimers(); FireEvent("AUCTION_HOUSE_CLOSED"); RunTimers() end)
  try("message de guilde", function() ns:OnGuildMessage("WFOG", "1~H~d^1^2589.1a.0", "GUILD", "Orizine-Hurlesang"); RunTimers() end)
  try("donjon, onglet Quêtes", function() WFOHubFrame.instSel = 1581; WFOHubFrame.instTab = "quests"; ns:ShowHub("instances"); RunTimers() end)
  try("infobulle d'objet", function() if ns.ItemUsageLines then ns.ItemUsageLines(2589) end end)
  -- Sacs (module à part depuis le 25/12/2026) : la page Banque, les commandes, le marchand et un sac qui change
  try("page Banque", function() ns:ShowHub("bank"); RunTimers() end)
  try("commandes des sacs", function() for _, c in ipairs({ "objets", "place", "sacs" }) do SlashCmdList.WFOPTIMIZER(c) end RunTimers() end)
  try("marchand et sacs", function() FireEvent("MERCHANT_SHOW"); FireEvent("BAG_UPDATE", 0); FireEvent("BAG_UPDATE_DELAYED"); FireEvent("MERCHANT_CLOSED"); RunTimers() end)
  try("sacs pleins", function() FireEvent("UI_ERROR_MESSAGE", 0, ERR_INV_FULL or "Inventaire plein."); RunTimers() end)
  try("champ de bataille", function() FireEvent("UPDATE_BATTLEFIELD_STATUS", 1); FireEvent("PLAYER_ENTERING_WORLD"); RunTimers() end)
  for _, e in ipairs(logged) do ERR[#ERR + 1] = "noté : " .. e end
  return ns
end
for _, case in ipairs({ { "tous cochés", nil }, { "JcJ décoché", { FORGEVER_JcJ = true } }, { "Hôtel des ventes décoché", { FORGEVER_HV = true } },
  { "Guilde décoché", { FORGEVER_Guilde = true } }, { "Hauts faits décoché", { FORGEVER_HautsFaits = true } }, { "Héritage décoché", { FORGEVER_Heritage = true } },
  { "Quêtes décoché", { FORGEVER_Quetes = true } }, { "Familiers décoché", { FORGEVER_Familiers = true } }, { "Rares décoché", { FORGEVER_Rares = true } }, { "Monstres décoché", { FORGEVER_Monstres = true } }, { "BiS décoché", { FORGEVER_Bis = true } }, { "Sacs décoché", { FORGEVER_Sacs = true } },
  { "tous décochés", { FORGEVER_JcJ = true, FORGEVER_HV = true, FORGEVER_Guilde = true, FORGEVER_HautsFaits = true, FORGEVER_Heritage = true, FORGEVER_Quetes = true, FORGEVER_Familiers = true, FORGEVER_Rares = true, FORGEVER_Monstres = true, FORGEVER_Bis = true, FORGEVER_Sacs = true } } }) do
  local n = session(case[2])
  check(case[1] .. " : aucune erreur", #ERR == 0, table.concat(ERR, " | "))
  local off = case[2] or {}
  check(case[1] .. " : page JcJ là seulement avec son module", (n._Pvp ~= nil) == not off.FORGEVER_JcJ)
  check(case[1] .. " : onglet de l'hôtel des ventes là seulement avec son module", (WFOAuctionTab ~= nil) == not off.FORGEVER_HV)
  check(case[1] .. " : espace guilde là seulement avec son module", (n._GuildTabs ~= nil) == not off.FORGEVER_Guilde)
  check(case[1] .. " : hauts faits (et leur réglage) là seulement avec leur module", (n.ACHIEVEMENTS ~= nil) == not off.FORGEVER_HautsFaits
    and (n.ConfortRow("achievements") ~= nil) == not off.FORGEVER_HautsFaits)
  check(case[1] .. " : Héritage (défis du jeu, guide) là seulement avec son module", (n.HER_NAV ~= nil) == not off.FORGEVER_Heritage)
  check(case[1] .. " : quêtes (carte, donjons, classe) là seulement avec leur module", (n._QuestLib ~= nil) == not off.FORGEVER_Quetes
    and (n._DrawInstQuests ~= nil) == not off.FORGEVER_Quetes and (n.ConfortRow("questMarks") ~= nil) == not off.FORGEVER_Quetes)
  check(case[1] .. " : familiers (page, réglages Chasseur, alerte) là seulement avec leur module", (n.PET_FAMILIES ~= nil) == not off.FORGEVER_Familiers
    and (n.ConfortRow("petTeach") ~= nil) == not off.FORGEVER_Familiers and (n._PetTeachCard ~= nil) == not off.FORGEVER_Familiers)
  check(case[1] .. " : BiS (page, calcul) là seulement avec son module", (n.BisBoard ~= nil) == not off.FORGEVER_Bis and (n.PageOn("bis") == true) == not off.FORGEVER_Bis)
  check(case[1] .. " : sacs (rangement, sacs pleins, « Tes objets ») là seulement avec leur module", (n.BagViewEach ~= nil) == not off.FORGEVER_Sacs
    and (n.ConfortRow("bagView") ~= nil) == not off.FORGEVER_Sacs and (n.ConfortRow("bagsFull") ~= nil) == not off.FORGEVER_Sacs
    and (n.ShowItemReview ~= nil) == not off.FORGEVER_Sacs)
  check(case[1] .. " : la page Banque range avec les mêmes rubriques, module Sacs ou non", n.BagSectionOf ~= nil and n.BagRules ~= nil
    and n.BagSectionOf(6948, "Pierre de foyer", 1) == "hearth" and #n._BagSections() >= 10)
  check(case[1] .. " : monstres (à marquer, rondes, où trouver) là seulement avec leur module", (n.ZoneMobs ~= nil) == not off.FORGEVER_Monstres
    and (n.PathToggle ~= nil) == not off.FORGEVER_Monstres and (n.FindZones ~= nil) == not off.FORGEVER_Monstres
    and (n.PageOn("skull") == true) == not off.FORGEVER_Monstres and (n.PageOn("find") == true) == not off.FORGEVER_Monstres)
  check(case[1] .. " : rares (page, alerte) là seulement avec leur module", (n.RareList ~= nil) == not off.FORGEVER_Rares and (n.ConfortRow("rareAlert") ~= nil) == not off.FORGEVER_Rares)
  -- Réglages › Ce que tu utilises : chaque module, coché s'il est chargé ; bouton Guilde de la minimap avec son module
  local rowsOk = true
  for _, m in ipairs(n.MODULES) do
    local r = n.ConfortRow("addon:" .. m.name)
    -- (hauts faits : leur interrupteur suit aussi leur réglage, coupé au départ)
    if m.name == "FORGEVER_HautsFaits" and n.ConfortRow("achievements") then n:SetConfort("achievements", true) end
    if not (r and r.get() == not off[m.name] and r.parent == "module:perso") then rowsOk = false end
  end
  check(case[1] .. " : Réglages › Ce que tu utilises, un interrupteur par module, dans son état", rowsOk)
  check(case[1] .. " : partie Guilde et bouton de la minimap seulement avec le module Guilde",
    n:Confort("module:guild") == not off.FORGEVER_Guilde and n.GuildLoaded() == not off.FORGEVER_Guilde
    and (n.minimapGuildButton == nil or n.minimapGuildButton:IsShown() == (not off.FORGEVER_Guilde and n:Opt("minimapGuild") and true or false)))
  check(case[1] .. " : lien des notes vers le classement JcJ seulement avec JcJ et Guilde", (n._NotesOpener("g:pvp") ~= nil) == (not off.FORGEVER_JcJ and not off.FORGEVER_Guilde))
  check(case[1] .. " : page des hauts faits seulement avec Guilde et Hauts faits", ((n._GuildTabs or {}).ach ~= nil) == (not off.FORGEVER_HautsFaits and not off.FORGEVER_Guilde))
end
MODULES_OFF = nil
-- Chargement : aucun fichier de FORGEVER ne cherche ce qu'un module définit (le module est chargé après lui : la
-- valeur serait toujours absente dans le jeu). Ce que chaque module définit est relevé dans ses fichiers.
local defs = {}
for _, m in ipairs(FORGEVER_MODULES) do
  for line in io.lines(m .. "/" .. m .. ".toc") do
    if line:match("%.lua$") then
      for l in io.lines(m .. "/" .. line) do
        local k = l:match("^function ns[.:]([%w_]+)") or l:match("^ns%.([%w_]+)%s*=") or l:match("^%s*ns%.([%w_]+)%s*=")
        if k then defs[k] = m end
      end
    end
  end
end
LOAD_READS, WFO_DB, EVENT_FRAMES = {}, nil, {}
LoadAddon("FORGEVER")
local early = {}
for _, r in ipairs(LOAD_READS) do if defs[r.key] then early[#early + 1] = r.file .. " lit ns." .. r.key .. " (" .. defs[r.key] .. ")" end end
LOAD_READS = nil
check("au chargement, rien de lu dans un module pas encore chargé", #early == 0, table.concat(early, " | "))
-- Couper un module dans Réglages : décoché pour ce personnage, appliqué au rechargement (note sur la ligne)
local n = session(nil)
local r = n.ConfortRow("addon:FORGEVER_Quetes")
r.set(false)
check("module coupé dans Réglages : décoché pour ce personnage, « au prochain rechargement »", ADDON_STATE.FORGEVER_Quetes and ADDON_STATE.FORGEVER_Quetes.on == false
  and ADDON_STATE.FORGEVER_Quetes.char == "Drakotan" and r.get() == false and tostring(r.note()):find("rechargement", 1, true) ~= nil)
r.set(true)
check("recoché : plus de note", r.get() == true and r.note() == nil)
-- « Mon personnage » seulement (bienvenue ou Réglages) : le module Guilde suit, une seule chose à choisir
n:SetUsageMode("gear")
check("Mon personnage seulement : module Guilde décoché avec", ADDON_STATE.FORGEVER_Guilde ~= nil and ADDON_STATE.FORGEVER_Guilde.on == false)
n:SetUsageMode("all")
check("Tout : module Guilde recoché", ADDON_STATE.FORGEVER_Guilde ~= nil and ADDON_STATE.FORGEVER_Guilde.on == true)
-- Module absent du dossier des addons : pas de ligne
INSTALLED_ADDONS.FORGEVER_Familiers = nil
check("module pas installé : pas de ligne", n.ConfortRow("addon:FORGEVER_Familiers").hide() == true)
INSTALLED_ADDONS.FORGEVER_Familiers = true
ADDON_STATE = {}
-- Classements : la page du bouton (vitesse des donjons) en premier, puis JcJ et hauts faits
local order = {}
for _, e in ipairs(n.NavOrdered(true)) do
  if e[1] == "ranks" then for _, k in ipairs(e[4]) do order[#order + 1] = k end end
end
check("Classements : vitesse des donjons, puis JcJ, puis hauts faits", table.concat(order, " ") == "g:speed g:pvp g:ach", table.concat(order, " "))
-- Module d'une seule classe (26/12/2026, « alléger certaines parties ») : Familiers décoché tout seul chez un personnage
-- qui n'est pas chasseur, une seule fois ; jamais chez un chasseur
ADDON_STATE = {}
local hunter = session(nil)
check("chasseur : le module Familiers reste coché", ADDON_STATE.FORGEVER_Familiers == nil)
PLAYER = { class = "MAGE", level = 60, faction = "Horde", name = "Magette" }
ADDON_STATE = {}
local mage = session(nil)
check("mage : Familiers décoché pour ce personnage, sans erreur", ADDON_STATE.FORGEVER_Familiers ~= nil and ADDON_STATE.FORGEVER_Familiers.on == false
  and ADDON_STATE.FORGEVER_Familiers.char == "Magette" and #ERR == 0, table.concat(ERR, " | "))
check("… les autres modules ne sont pas touchés", ADDON_STATE.FORGEVER_Rares == nil and ADDON_STATE.FORGEVER_Quetes == nil and ADDON_STATE.FORGEVER_Guilde == nil)
local kept = WFO_DB
mage.SetModuleEnabled("FORGEVER_Familiers", true) -- (le joueur le recoche)
ADDON_STATE = {}
mage:AutoModules()
check("… recoché par le joueur : plus jamais décoché à sa place", ADDON_STATE.FORGEVER_Familiers == nil and type(kept.autoOff) == "table")
check("réglages abîmés ou jeu muet : pas d'erreur", pcall(function()
  mage.db.autoOff = "x"; mage:AutoModules(); mage.db.autoOff = { FORGEVER_Familiers = 3 }; mage:AutoModules()
  local u = UnitClass; UnitClass = function() error("refusé") end; mage:AutoModules(); UnitClass = u
end))
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
ADDON_STATE = {}
-- Ce que pèse un module chargé, sur sa ligne des réglages
UpdateAddOnMemoryUsage = function() end
GetAddOnMemoryUsage = function(a) return a == "FORGEVER_Quetes" and 2600 or a == "FORGEVER_Bis" and 65 or a == "FORGEVER_Rares" and 20 or 0 end
local w = session(nil)
check("réglages : le poids d'un module chargé sur sa ligne (Mo, Ko ; rien si minuscule)", tostring(w.ConfortRow("addon:FORGEVER_Quetes").note()):find("2.5 Mo en mémoire", 1, true) ~= nil
  and tostring(w.ConfortRow("addon:FORGEVER_Bis").note()):find("65 Ko en mémoire", 1, true) ~= nil and w.ConfortRow("addon:FORGEVER_Rares").note() == nil,
  tostring(w.ConfortRow("addon:FORGEVER_Quetes").note()))
UpdateAddOnMemoryUsage, GetAddOnMemoryUsage = nil, nil
ADDON_STATE = {}
-- Le zip de CurseForge emporte chaque module
local pkg = io.open(".pkgmeta"):read("a")
for _, m in ipairs(FORGEVER_MODULES) do check(m .. " dans le zip (.pkgmeta)", pkg:find("FORGEVER/" .. m .. ": " .. m, 1, true) ~= nil) end
print(fails == 0 and "OK" or "")
if fails > 0 then error(fails .. " échec(s)") end
