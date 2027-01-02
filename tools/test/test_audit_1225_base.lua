-- Relecture du 25/12/2026, lot « base » : textes de réglages mal formés, personnage oublié, reprise des profils, journal
-- d'erreurs, langue des noms de PNJ, sauvegarde abîmée, zones de quêtes et rares sur la carte, textes anglais
dofile("tools/test/wowmock.lua")
local fails = 0
local function check(l, ok, v) print((ok and "OK     " or "ÉCHEC  ") .. l .. (ok and "" or "  → " .. tostring(v))); if not ok then fails = fails + 1 end end
PLAYER = { class = "WARRIOR", level = 25, faction = "Alliance", name = "Essai", surname = "Hurlesang" }
local LOC = "enUS"
GetLocale = function() return LOC end
local function hook(t, k, f) local o = t[k]; t[k] = function(...) o(...); f(...) end end
hooksecurefunc = hooksecurefunc or hook
-- La carte du monde et la place du joueur
local MAP, HERE = 1413, 1413
local child = CreateFrame("Frame"); child.GetWidth = function() return 1000 end; child.GetHeight = function() return 660 end
WorldMapFrame = CreateFrame("Frame"); WorldMapFrame.ScrollContainer = CreateFrame("Frame"); WorldMapFrame.ScrollContainer.Child = child
WorldMapFrame.GetChildren = function() end; WorldMapFrame.ScrollContainer.GetChildren = function() end
WorldMapFrame.GetMapID = function() return MAP end; WorldMapFrame.GetCanvasScale = function() return 1 end
WorldMapFrame.OnMapChanged = function() end
IsInInstance = function() return false end
C_Map.GetBestMapForUnit = function() return HERE end
C_Map.GetPlayerMapPosition = function() return { x = 0.62, y = 0.33 } end
C_Map.GetMapInfo = function(m) return { name = "Map " .. m } end
C_QuestLog = C_QuestLog or {}
C_QuestLog.GetNumQuestLogEntries = function() return 1 end
C_QuestLog.GetInfo = function() return { questID = 788, title = "Cutting Teeth" } end
C_QuestLog.GetQuestObjectives = function() return { { type = "monster", text = "2/5", finished = false } } end
C_QuestLog.IsComplete = function() return false end
C_QuestLog.GetQuestWatchType = function() return 0 end

-- Sauvegarde abîmée : ces clés seules sont oubliées
WFO_DB = { optsV = "14", usageMode = "all", caps = 3, opts = "x", confort = true, ah = 1, minimap = { angle = "x" }, minimapGuild = 5, errLog = { ["Vieux.lua:1"] = { n = 2, t = time() } },
  chars = { ["Ancien-R"] = { class = "MAGE", level = 9 } } }
OneForAllDB = { profiles = { Banque = { qol = { gearValue = false, guildMap = false } } } }; OneForAllCharDB = {}
local loaded0 = C_AddOns and C_AddOns.IsAddOnLoaded
C_AddOns = C_AddOns or {}; C_AddOns.IsAddOnLoaded = function(n) if n == "OneForAll" then return true, true end return loaded0 and loaded0(n) or false end
ns = LoadAddon("FORGEVER")
-- Erreur pendant le chargement, avant la sauvegarde
ns:LogError("Tot.lua:7: panne"); ns:LogError("Vieux.lua:1")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
check("sauvegarde abîmée : l'addon démarre, le reste est gardé", ns.db ~= nil and type(ns.opts) == "table" and ns.minimapButton ~= nil and ns.db.chars["Ancien-R"] ~= nil)
check("erreur du chargement dans le journal", ns.db.errLog["Tot.lua:7: panne"] ~= nil and ns._errBuffer == nil)
check("erreur déjà notée : comptes ajoutés", ns.db.errLog["Vieux.lua:1"].n == 3, ns.db.errLog["Vieux.lua:1"].n)

-- Texte de réglages : valeurs du mauvais type refusées, les bonnes gardées
do
  local function lay(s) local l = ns.ParseSettings("FORGEVER2;" .. s); return l and l.layout end
  check("angle en texte refusé", lay("l.minimap=t{sangle:sx}") == nil)
  check("angle en nombre gardé", (lay("l.minimap=t{sangle:n12}") or { minimap = {} }).minimap.angle == 12)
  check("place inconnue refusée", lay("l.hubPos=t{n1:sOUPS,n2:sCENTER,n3:n1,n4:n2}") == nil and lay("l.hubPos=t{n1:sCENTER}") == nil)
  check("barre et fenêtres abîmées refusées", lay("l.toolBar=t{sitems:n1}") == nil and lay("l.confortPos=t{sfleche:t{}}") == nil and lay("l.confortWin=t{sscale:{sx:sy}}") == nil)
  check("réglage du mauvais type refusé", #ns.ParseSettings("FORGEVER2;c.quickLoot=sx;c.buffScale=b1") == 0)
  check("réglages du bon type gardés", #ns.ParseSettings("FORGEVER2;c.quickLoot=b1;c.buffScale=n120") == 2)
  -- Tout ce que l'addon écrit lui-même est relu
  local keep = {}
  for k, v in pairs({ hubPos = { "CENTER", "CENTER", 1, 2 }, toolBar = { items = { gold = true }, pos = { 1, 2 }, order = { "gold" } }, confortPos = { vol = { "CENTER", "BOTTOMLEFT", 3, 4 } },
    confortWin = { pos = { X = { 1, 2 } }, scale = { X = 1.2 } }, dungeonWin = { folded = true }, lootToastPos = { 1, 2 }, petTeachPos = { p = "TOP", rp = "TOP", x = 0, y = 1 },
    minimapBar = { angle = 180 }, navOrder = { tabs = { "gear" } }, mmOrder = { "a" }, hiddenPages = { pvp = true } }) do keep[k] = ns.db[k]; ns.db[k] = v end
  local l, n = ns.ParseSettings(ns.SettingsText()).layout, 0
  for _, k in ipairs({ "hubPos", "toolBar", "confortPos", "confortWin", "dungeonWin", "lootToastPos", "petTeachPos", "minimapBar", "navOrder", "mmOrder", "hiddenPages" }) do
    if l and l[k] then n = n + 1 end; ns.db[k] = keep[k]
  end
  check("disposition écrite par l'addon : toute relue", n == 11, n)
  -- Un choix d'un autre type que le départ, mais proposé par l'addon, passe (la ville des maîtres : « auto », ou un numéro)
  local city
  for _, o in ipairs(ns.ConfortRow("trainerCity").options) do if type(o[1]) == "number" then city = city or o[1] end end
  check("choix proposé d'un autre type gardé", city and #ns.ParseSettings("FORGEVER2;c.trainerCity=n" .. city) == 1 and #ns.ParseSettings("FORGEVER2;c.trainerCity=n987654") == 0, city)
end

-- Personnage oublié
do
  local k = "Vieux Perso-"
  ns.db.crafts = { [2459] = { by = { [k] = true, [ns.charKey] = true }, t = time() } }
  for _, t in ipairs({ "saves", "confortChar", "bgStats", "wornLook", "goldSkip" }) do ns.db[t] = type(ns.db[t]) == "table" and ns.db[t] or {}; ns.db[t][k] = {} end
  ns:ForgetChar(k)
  check("oublié : ni artisan, ni raids, ni réglages", not ns.db.crafts[2459].by[k] and not ns.db.saves[k] and not ns.db.confortChar[k] and not ns.db.bgStats[k] and not ns.db.wornLook[k] and not ns.db.goldSkip[k])
  check("les autres artisans restent", ns.db.crafts[2459].by[ns.charKey] == true)
end

-- Noms de PNJ appris dans une autre langue
do
  ns.db.npcNames = { [14321] = "Nom Français" }; ns.db.npcLoc = "frFR"
  check("client anglais : nom anglais pour cibler", ns.NpcClientName(14321) == ns.ITEMS_NPC[14321], ns.NpcClientName(14321))
  LOC = "deDE"; ns:InitNpcNames()
  check("client allemand : noms français oubliés", ns.db.npcNames == nil and ns.db.npcLoc == "deDE")
  ns.db.npcNames = { [14321] = "Deutsch" }; ns:InitNpcNames()
  check("même langue : gardés", ns.NpcClientName(14321) == "Deutsch")
  LOC = "enUS"
end

-- Anglais : touches, noms d'objets, bouton de tri, clé de Dalaran
do
  local left = {}
  for k, v in pairs(_G) do if type(k) == "string" and k:find("^BINDING_NAME_") and k:find("FORGEVER") and type(v) == "string" and (v:find("[\195]") or v:find("Sacs") or v:find("Manger") or v:find("Fiche") or v:find("Tes ")) then left[#left + 1] = v end end
  check("touches en anglais", ns.LANG == "en" and #left == 0 and BINDING_NAME_FORGEVER_BAGS == "Bags and bank" and BINDING_NAME_FORGEVER_REVIEW == "Your items, by what to do with them", table.concat(left, " / "))
  local st = {}
  for _, a in ipairs(ns.ATTUNEMENTS or {}) do if a.key == "dalkey" then for _, side in pairs(a.steps) do for _, s in ipairs(side) do st[#st + 1] = ns.Tr(ns.AttStepName(s)) .. " | " .. ns.Tr(s.z) end end end end
  local all = table.concat(st, "\n")
  check("clé de Dalaran en anglais", #st == 7 and all:find("An Alarming Request | Hillsbrad Foothills (Emissary Jacques)", 1, true) and all:find("Heart of Disruption", 1, true) and all:find("Silverpine Forest, in front of the Dalaran sewers", 1, true) and not all:find("[\195]"), all)
  check("jets gagnés en anglais", ns.Tr("%.0f %% gagnés") == "%.0f%% won")
  ns:ShowItemReview(); RunTimers()
  local t = ns._ItemReview().sort.text:GetText()
  check("bouton de tri", t and t:find("^Sort: "), t)
  -- Une ligne d'objet : le nom tel quel
  local id = 17068
  local get = C_Item.GetItemInfo
  C_Item.GetItemInfo = function(x) if x == 19323 then return "The Unstoppable Force", "|cffa335ee|Hitem:19323|h[The Unstoppable Force]|h|r", 4 end return get(x) end
  ns:ShowHub("wish")
  ns.db.wish = ns.db.wish or {}; ns:Wishlist()[19323] = true
  ns:ShowHub("home"); ns:ShowHub("wish"); RunTimers()
  local seen
  for _, r in ipairs(WFOHubFrame.rows or {}) do local x = r.name and r.name.GetText and r.name:GetText(); if type(x) == "string" and x:find("Unstoppable", 1, true) then seen = x end end
  check("nom d'objet pas retraduit", seen and seen:find("The Unstoppable Force", 1, true), seen)
end

-- Reprise d'un profil de OneForAll : une option qui en règle plusieurs
do
  local o = ns.db.profiles and ns.db.profiles.Banque and ns.db.profiles.Banque.o or {}
  check("profil repris : valeur des objets et carte de guilde coupées", o.tooltip == false and o.bagArrows == false and o.questReward == false and o.setArrows == false and o.mapPins == false and o.mapShare == false, o.mapShare)
end

-- Zones de quêtes : les clics vont à la carte
do
  local made = CreateFrame
  local clicks = {}
  CreateFrame = function(...) local f = made(...); f.SetMouseClickEnabled = function(self, v) clicks[self] = v end; return f end
  MAP = 1411; WorldMapFrame:Show(); ns:SetConfort("questAreas", true); RunTimers(); ns._QuestAreasDraw()
  local n = #ns._QuestAreasPins
  local ok = n > 0
  for _, p in ipairs(ns._QuestAreasPins) do if clicks[p] ~= false then ok = false end end
  check("zones d'objectifs : survol seulement", ok, n)
  ns:SetConfort("questAreas", false); CreateFrame = made; MAP = 1413
end

-- Rares
do
  local r
  for _, x in ipairs(ns.RareList()) do for _, p in ipairs(x.places) do if p.map == 1413 and #p.pts > 0 then r = r or x end end end
  ns.GoTo = function() return true end
  HERE = 1457; ns._RaresView.zone = nil; ns:ShowHub("rares"); RunTimers()
  check("page ouverte en ville : le choix « Ta zone » reste", ns._RaresView.zone == nil, ns._RaresView.zone)
  HERE = 1413; ns:ShowHub("rares")
  local n = 0; for _, d in ipairs(WFOHubFrame.list or {}) do if d.rare then for _, p in ipairs(d.rare.places) do if p.map == 1413 then n = n + 1 end end end end
  check("de retour en zone : ses rares", n > 0, n)
  -- Points coupés : le rare montré s'efface
  ns:SetConfort("rareDots", true); RunTimers(); ns.GoRare(r)
  local on = #ns._RareDots()
  ns:SetConfort("rareDots", false); RunTimers()
  check("points coupés : plus rien sur la carte", on > 0 and #ns._RareDots() == 0, on .. " / " .. #ns._RareDots())
  ns.GoRare(r)
  check("« Voir sur la carte » marche encore, points coupés", #ns._RareDots() > 0)
  -- Marque de la minicarte
  ns:SetConfort("rareDots", true); RunTimers()
  local pos = { x = 0.7, y = 0.5 }
  C_VignetteInfo = { GetVignettes = function() return { "v1" } end, GetVignetteInfo = function() return { objectGUID = "Creature-0-4440-1-30-" .. r.id .. "-0000123456" } end, GetVignettePosition = function() return pos end }
  FireEvent("VIGNETTES_UPDATED")
  local s = ns.RareSeen(r.id)
  check("rare signalé : à la place de la marque", s and s.map == 1413 and s.x == 70 and s.y == 50, s and (tostring(s.x) .. "," .. tostring(s.y)))
  pos = nil; NOW = (NOW or 0) + 100; local t0 = GetServerTime; GetServerTime = function() return (t0 and t0() or time()) + 100 end
  FireEvent("VIGNETTES_UPDATED"); s = ns.RareSeen(r.id)
  check("place de la marque inconnue : la tienne", s and s.x == 62 and s.y == 33, s and s.x)
end
print(fails == 0 and "OK relecture : base" or ("ÉCHEC " .. fails))
if fails > 0 then os.exit(1) end
