-- Fenêtre principale : pastille « HV » gardée, personnage 3D pas rechargé pour un nom d'objet, recherche annulée par
-- Échap / croix / fermeture / autre page, textes reposés une seule fois, détail sans chevauchement, croix à sa taille,
-- menu de la guilde surligné dès l'ouverture, poids en deux colonnes, portraits de boss réessayés et regroupés
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
local clock = 1000
function GetTime() return clock end

-- Simulateur complété : cadre montré à sa création, visible si ses parents le sont, police et position notées
local F, newFrame = MockFrame, MockFrame.new
local N = { font = 0, text = 0 }
function F.new(name) local f = newFrame(name); rawset(f, "_shown", true); return f end
local function child(self) local f = F.new(); rawset(f, "_parent", self); return f end
F.CreateFontString, F.CreateTexture = child, child
function CreateFrame(kind, name, parent)
  local f = F.new(name); rawset(f, "_kind", kind); rawset(f, "_parent", type(parent) == "table" and parent or nil)
  return f
end
function F:IsVisible()
  local x = self
  while x do if not x._shown then return false end; x = rawget(x, "_parent") end
  return true
end
function F:SetFont(_, size) N.font = N.font + 1; rawset(self, "_size", size); return true end
function F:SetText(t) N.text = N.text + 1; self._text = t end
function F:SetPoint(...) rawset(self, "_pt", { ... }) end
function F:SetSize(w, h) rawset(self, "_w", w); rawset(self, "_h", h) end
rawset(UIParent, "_shown", true)

EQUIPPED = { [1] = LINK(11925), [5] = LINK(11726), [16] = LINK(12940) }
ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers(); RunTimers()
local fails = 0
local function check(label, ok) print((ok and "OK     " or "ÉCHEC  ") .. label); if not ok then fails = fails + 1 end end

-- Première ouverture par le bouton « Guilde » : le menu montre où l'on est
ns:ShowHub("guild")
local hub = WFOHubFrame
check("guilde ouverte pour la première fois : « Vue d'ensemble » surlignée", hub.navButtons["g:overview"].bar:IsShown())
RunTimers()

-- Croix de fermeture : 20 points, aussi après la reprise des polices
check("croix de fermeture : toujours à 20 points", hub.headerButtons[1].text._size == 20)

-- Pied de fenêtre retiré
local oldLabel
for fs in pairs(ns.HubEnv.allTexts) do if fs._text == "Rapport détaillé" then oldLabel = true end end
check("plus de pied de fenêtre caché", not oldLabel and rawget(hub, "footerButtons") == nil)
local brand, oBrand = 0, ns._UpdateBrand
ns._UpdateBrand = function(...) brand = brand + 1; return oBrand(...) end
ns:ShowHub("home"); ns._UpdateBrand = oBrand
check("en-tête refait une seule fois par affichage (" .. brand .. ")", brand == 1 and hub.header.brand._text == "FORGEVER")

---------------------------------------------------------------------------
-- Pastille « Hôtel des ventes »
---------------------------------------------------------------------------
local d = ns:AHData()
local k = 0
for id, en in pairs(ns.ITEMS_NAME) do
  local x = ns.DBItem(id)
  if x and x.loc == "INVTYPE_HEAD" and ns:CanWear(x) and k < 40 then k = k + 1; d.prices[id] = { p = 100 + id, n = 1 } end
end
d.t = time() - 600
local calls, oUps = 0, ns.AHUpgrades
ns.AHUpgrades = function(...) calls = calls + 1; return oUps(...) end
local function badge() return hub.navButtons.ah.badge:IsShown() and hub.navButtons.ah.badge.text._text or "0" end
local function real() local n = #oUps(ns); return n > 99 and "99+" or tostring(n) end
ns:ShowHub("bags")
check("pastille HV : le bon nombre (" .. badge() .. ")", badge() == real() and badge() ~= "0")
calls = 0
ns:ShowHub("gear"); ns:ShowHub("bags"); FireEvent("BAG_UPDATE_DELAYED"); RunTimers()
check("clics et objet ramassé : améliorations en vente pas recalculées (" .. calls .. ")", calls == 0)
for _, what in ipairs({ "equip", "poids", "profil", "level" }) do
  calls = 0; ns:InvalidateCaches(what); ns:ShowHub("bags")
  check("« " .. what .. " » : pastille refaite, nombre juste", calls == 1 and badge() == real())
end
calls = 0; d.prices = {}; d.t = d.t + 60; ns:ShowHub("bags")
check("scan terminé : pastille refaite", calls == 1 and badge() == "0")
d.guild = { [11925] = { p = 5, t = time(), by = "X" } }; calls = 0; d.ahSyncT = time(); ns:ShowHub("bags")
check("prix de guilde reçus : pastille refaite", calls == 1)
calls = 0; clock = clock + 31; ns:ShowHub("bags")
check("30 s plus tard : pastille refaite", calls == 1)
for id in pairs(ns.ITEMS_NAME) do local x = ns.DBItem(id); if x and x.loc == "INVTYPE_HEAD" and ns:CanWear(x) and (x.req or 0) > 50 then d.prices[id] = { p = 9, n = 1 } end end
d.t = d.t + 60; ns:ShowHub("bags")
local before, oScan = badge(), ns.IsScanning
ns.IsScanning = function() return true end; d.prices = {}; ns:InvalidateCaches("bags"); ns:ShowHub("bags")
check("pendant un scan : dernier nombre gardé (" .. before .. ")", before ~= "0" and badge() == before)
ns.IsScanning = oScan
calls = 0; local best, oBest = 0, ns.ComputeBestSet
ns.ComputeBestSet = function(...) best = best + 1; return oBest(...) end
ns:InvalidateCaches("equip"); ns:ShowHub("g:overview")
check("côté guilde : compteurs du personnage pas calculés", calls == 0 and best == 0)
ns.ComputeBestSet, ns.AHUpgrades = oBest, oUps

---------------------------------------------------------------------------
-- Personnage en 3D
---------------------------------------------------------------------------
ns:ShowHub("gear"); RunTimers()
local model, log = hub.armory.model, {}
for _, m in ipairs({ "SetUnit", "RefreshCamera", "SetPortraitZoom", "SetFacing" }) do rawset(model, m, function() log[#log + 1] = m end) end
FireEvent("GET_ITEM_INFO_RECEIVED", 11925, true); RunTimers()
check("nom d'objet reçu : personnage 3D pas rechargé (" .. table.concat(log, " ") .. ")", #log == 0)
ns:ShowHub("gear")
check("page rouverte ou équipement changé : personnage reposé", log[1] == "SetUnit" and log[2] == "RefreshCamera")

-- Étoile « rien de mieux » : pas sur un emplacement que le classement n'a pas comparé
EQUIPPED[17] = LINK(12939); ns:InvalidateCaches("equip")
local oGame, oRank, skip = ns.BestInGame, ns.SlotRank, nil
ns.BestInGame = function() return { { group = { key = "oh", slots = { 17 } }, list = {}, skipped = skip } } end
ns.SlotRank = function() return 4, 80 end
ns:ShowHub("gear"); local s1 = hub.armory.slots[17].star:IsShown()
skip = true; ns:ShowHub("gear"); local s2 = hub.armory.slots[17].star:IsShown()
ns.SlotRank = function() return 1, 80 end
ns:ShowHub("gear"); local s3 = hub.armory.slots[17].star:IsShown()
check("étoile : comparé et rien de mieux → oui ; pas comparé → non ; 1er de son emplacement → oui", s1 and not s2 and s3)
ns.BestInGame, ns.SlotRank = oGame, oRank
EQUIPPED[17] = nil; ns:InvalidateCaches("equip")

---------------------------------------------------------------------------
-- Recherche : frappe, puis une autre action avant la fin de la pause
---------------------------------------------------------------------------
local sb = hub.searchBox
-- (comme en jeu : SetText prévient la case, sans « joueur »)
rawset(sb, "SetText", function(self, t) self._text = t; self._scripts.OnTextChanged(self, false) end)
local function typed(t) sb._text = t; sb._scripts.OnTextChanged(sb, true) end
local function start(page) ns:ShowHub("home"); ns:ShowHub(page or "lookup"); RunTimers() end
start(); typed("crown"); RunTimers()
check("frappe : la recherche part toute seule", hub.query == "crown" and hub.page == "lookup" and sb._text == "crown")
start(); typed("crown"); sb._scripts.OnEscapePressed(sb); RunTimers()
check("Échap juste après une lettre : texte et recherche restent effacés", sb._text == "" and (hub.query or "") == "")
start(); typed("crown"); sb.clear._scripts.OnClick(sb.clear); RunTimers()
check("croix d'effacement juste après une lettre : idem", sb._text == "" and (hub.query or "") == "")
start(); typed("crown"); hub:Hide(); RunTimers()
check("fenêtre fermée pendant la pause : elle reste fermée", not hub:IsShown())
start(); typed("crown"); ns:ShowHub("gear"); RunTimers()
check("autre page ouverte pendant la pause : on y reste", hub.page == "gear" and (hub.query or "") == "")
start(); typed("crown"); ns:ShowHub("g:overview"); RunTimers()
check("guilde ouverte pendant la pause : pas de recherche chez elle", hub.page == "guild" and hub.gtab == "overview" and (hub.query or "") == "")
start(); typed("crown"); ns:RefreshHub(); RunTimers()
check("page rafraîchie pendant la pause : la recherche aboutit", hub.query == "crown" and sb._text == "crown")

-- Résultats de la recherche : les mêmes qu'avec les noms repliés
hub.lookMine = false; start()
hub.query = "Crown"; hub.lookMine = false; ns:ShowHub("lookup")
local want, got = 0, 0
for id, en in pairs(ns.ITEMS_NAME) do if ns.Fold(en):find("crown", 1, true) and ns.DBItem(id) then want = want + 1 end end
for _, r in ipairs(hub.rows) do if r._shown and not r.isHead then got = got + 1 end end
check("recherche : " .. got .. " objets trouvés sur " .. want, want > 5 and got == math.min(120, want))

---------------------------------------------------------------------------
-- Textes reposés une seule fois
---------------------------------------------------------------------------
ns:ShowHub("upgrades"); RunTimers(); ns:ShowHub("upgrades")
N.font, N.text = 0, 0; RunTimers()
check("page déjà vue : aucun texte reposé (" .. N.font .. " polices, " .. N.text .. " textes)", N.font == 0 and N.text == 0)
ns:ShowHub("settings"); N.font = 0; RunTimers()
check("page nouvelle : ses textes sont reposés une fois", N.font > 0)
hub:Hide(); ns:ShowHub("upgrades"); N.font = 0; RunTimers()
check("fenêtre rouverte : textes reposés", N.font > 50)
local env, row = ns.HubEnv, hub.rows[2]
env.fillRow(row, { title = "A", right2 = "x" }); ns:ShowHub("upgrades"); RunTimers(); N.font = 0
env.fillRow(row, { title = "A", right2 = "x", right2Strong = true }); env.refreshFonts(true)
check("graisse changée : ce texte seul est reposé", N.font == 2 and env.allTexts[row.right2][1] == "medium" and env.allTexts[row.right2].ok)
local f0 = row.right2._size
check("taille gardée", f0 == 12) -- (21/12/2026 : textes plus grands)

---------------------------------------------------------------------------
-- Panneau de détail : le texte coupé de l'objet précédent ne fausse plus la hauteur du suivant
---------------------------------------------------------------------------
hub.detail.GetHeight = function() return 560 end
local function long(n) return string.rep(("x"):rep(40) .. "\n", n - 1) .. "x" end
local realH = F.GetStringHeight
function F:SetMaxLines(n) rawset(self, "_max", n) end
function F:GetStringHeight()
  local _, n = tostring(self._text or ""):gsub("\n", "")
  n = n + 1
  local max = rawget(self, "_max") or 0
  if max > 0 then n = math.min(n, max) end
  return n * 14
end
env.setDetail({ name = "A", lines = { { "Un", long(22), block = true }, { "Deux", long(30), block = true } } })
check("long texte : coupé à la place qui reste", (hub.detail.lines[2].v._max or 0) > 0)
env.setDetail({ name = "B", lines = { { "Un", "x", block = true }, { "Deux", long(12), block = true }, { "Trois", "x", block = true } } })
local l2, l3 = hub.detail.lines[2], hub.detail.lines[3]
check("objet suivant : « Trois » sous le texte entier de « Deux »", l3.k._pt[5] <= l2.v._pt[5] - 12 * 14 and l2.v._max == 0)
F.GetStringHeight = realH

---------------------------------------------------------------------------
-- Interrupteurs, couleur de classe, artisans
---------------------------------------------------------------------------
local r = env.makeRow(hub.content)
check("ligne de liste : pas d'interrupteur dessiné d'avance", r.switch.track == false and r.switch.knob == false)
env.fillRow(r, { title = "Option", toggle = true })
check("ligne de réglage : interrupteur dessiné et montré", type(r.switch.track) == "table" and type(r.switch.knob) == "table" and r.switch:IsShown())
env.fillRow(r, { title = "Objet", right = "1" })
check("ligne réutilisée pour un objet : interrupteur caché", not r.switch:IsShown())

local asked, oClass = 0, UnitClass
local theme = ns.Theme.accent()
ns.db.accent = "class"; ns.Theme.accent()
UnitClass = function(...) asked = asked + 1; return oClass(...) end
for _ = 1, 50 do ns.Theme.accent() end
check("couleur de classe : demandée une seule fois", asked == 0 and ns.Theme.accent()[1] == RAID_CLASS_COLORS.HUNTER.r)
UnitClass = oClass; ns.db.accent = nil
check("couleur du thème rétablie quand on quitte ce choix", ns.Theme.accent() == theme)
ns.db.skin = "gold"; check("thème changé : sa couleur tout de suite", ns.Theme.accent()[1] == 1); ns.db.skin = nil

local oMembers = ns.GuildMembers
ns.GuildMembers = function() return { ["Aa-X"] = { recipes = { lw = "i150451,i2" } }, ["Bb-X"] = { recipes = { lw = "i7,i15045" } }, ["Cc-X"] = { recipes = { bs = "i9" } } } end
local who = ns.HubCraftersOf(15045)
check("artisans : numéro exact seulement (" .. table.concat(who, ", ") .. ")", #who == 1 and who[1] == "Bb")
ns.GuildMembers = oMembers

---------------------------------------------------------------------------
-- Éditeur de poids : tout dans la fenêtre, au-dessus des boutons
---------------------------------------------------------------------------
ns:ToggleWeights()
local w = WFOWeightsFrame
local boxes, inside, seen, free = 0, true, {}, true
for _, eb in pairs(w.boxes) do
  boxes = boxes + 1
  local p = eb._pt
  local x, y = p[2], p[3]
  if p[1] ~= "TOPLEFT" or x < 0 or x + eb._w > w._w or y - eb._h < -(w._h - 14 - 24) then inside = false end
  if seen[x .. ":" .. y] then free = false end
  seen[x .. ":" .. y] = true
end
check("poids : " .. boxes .. " cases, toutes au-dessus des boutons et dans la fenêtre (" .. w._w .. " x " .. w._h .. ")",
  boxes == #ns.STAT_ORDER and inside and free and w._h < 700)
ns:ToggleWeights()

---------------------------------------------------------------------------
-- Portraits des boss
---------------------------------------------------------------------------
ns.db.displayIDs = { [101] = 0 } -- échec gardé par une ancienne version
hub:Hide()
local drawn, oDraw = 0, ns.RefreshDungeonWindow
ns.RefreshDungeonWindow = function() drawn = drawn + 1 end
WFODungeonFrame = F.new("WFODungeonFrame")
local look, pm, tick = 0, nil, nil
local oCreate = CreateFrame
CreateFrame = function(kind, ...)
  local f = oCreate(kind, ...)
  if kind == "PlayerModel" then pm = f; rawset(f, "GetDisplayInfo", function() return look end); rawset(f, "SetCreature", function(_, id) if id == 666 then error("inconnu") end end)
  elseif kind == "Frame" and pm and not tick then tick = f end
  return f
end
local tex = F.new()
ns.SetBossPortrait(tex, 101)
check("ancien échec enregistré : réessayé", pm ~= nil and pm:IsShown() and tick ~= nil)
tick._scripts.OnUpdate(tick, 3)
check("délai dépassé : modèle caché, rien d'écrit comme échec définitif", not pm:IsShown() and ns.db.displayIDs[101] == 0)
ns.SetBossPortrait(tex, 102); tick._scripts.OnUpdate(tick, 3)
check("nouveau délai dépassé : pas enregistré", ns.db.displayIDs[102] == nil)
ns.SetBossPortrait(tex, 102)
check("même session : pas redemandé en boucle", not pm:IsShown())
ns.SetBossPortrait(tex, 666)
check("créature refusée par le jeu : modèle caché", not pm:IsShown())
look = 5000
for npc = 201, 206 do ns.SetBossPortrait(tex, npc) end
for _ = 1, 20 do tick._scripts.OnUpdate(tick, 0.02) end
local now = drawn
RunTimers()
check("six portraits trouvés coup sur coup : fenêtre du donjon redessinée une fois (" .. drawn .. ")", now == 0 and drawn == 1 and ns.db.displayIDs[206] == 5000)
ns.SetBossPortrait(tex, 207); tick._scripts.OnUpdate(tick, 0.02); RunTimers()
check("portrait suivant : redessinée à nouveau", drawn == 2)
ns.RefreshDungeonWindow, CreateFrame = oDraw, oCreate

---------------------------------------------------------------------------
-- Fiche d'une instance : date d'ouverture gardée, les trois onglets s'affichent
---------------------------------------------------------------------------
local soon
for _, x in ipairs(ns:InstanceList()) do if not x.open and x.date then soon = x break end end
if soon then
  ns:ShowHub("instances"); hub.instSel = soon.zid
  for _, tab in ipairs({ "boss", "quests", "loot" }) do
    hub.instTab = tab; ns:ShowHub("instances")
    check("instance à venir, onglet « " .. tab .. " » : affichée, avec sa date", tostring(hub.pageSub._text):find(ns.OpenDateText(soon.date), 1, true) ~= nil
      and not tostring(hub.free._text):find("pas pu s'afficher", 1, true))
  end
end

if fails > 0 then print("LUA ERROR " .. fails .. " échec(s)") os.exit(1) else print("FENÊTRE OK") end
