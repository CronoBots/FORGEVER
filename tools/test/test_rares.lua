-- Module « Rares » (23/12/2026) : rares de chaque zone et leur butin, alerte quand l'un d'eux est proche, coffres sur la carte ;
-- tout est coupé au départ ; ce que le jeu dit « rare » et que les données n'ont pas est retenu tout seul.
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 25, faction = "Horde", name = "Drakotan" }
local fails = 0
local function check(label, ok, why) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why ~= nil) and (" · " .. tostring(why)) or "")); if not ok then fails = fails + 1 end end
local NOW = 1766400000
GetServerTime = function() return NOW end
UNITS = { player = { level = 25 } }
UnitLevel = function(u) return UNITS[u] and UNITS[u].level or 0 end
UnitGUID = function(u) return UNITS[u] and UNITS[u].guid end
UnitName = function(u) if u == "player" then return PLAYER.name end return UNITS[u] and UNITS[u].name end
UnitExists = function(u) return UNITS[u] ~= nil end
UnitIsDead = function(u) return UNITS[u] and UNITS[u].dead or false end
UnitCreatureFamily = function(u) return UNITS[u] and UNITS[u].family end
UnitPlayerControlled = function(u) return UNITS[u] and UNITS[u].tamed or false end
IsInInstance = function() return false end
C_Map.GetBestMapForUnit = function() return 1413 end
C_Map.GetPlayerMapPosition = function() return { x = 0.62, y = 0.33 } end
C_Map.GetMapInfo = function(m) return { name = "Carte " .. m } end
-- Carte du monde
local child = CreateFrame("Frame"); child.GetWidth = function() return 1000 end; child.GetHeight = function() return 700 end
WorldMapFrame = CreateFrame("Frame"); WorldMapFrame.ScrollContainer = { Child = child }
local shownMap = 1413
WorldMapFrame.GetMapID = function() return shownMap end; WorldMapFrame.OnMapChanged = function() end; WorldMapFrame.GetCanvasScale = function() return 1 end
WorldMapFrame:Show()
hooksecurefunc = hooksecurefunc or function(t, k, f) local o = t[k]; t[k] = function(...) o(...); f(...) end end
local ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); FireEvent("PLAYER_ENTERING_WORLD"); RunTimers()
local pins = {}
local pins, notices = {}, {}
ns.GoTo = function(map, x, y, name) pins[#pins + 1] = { map = map, x = x, y = y, name = name }; return true end
ns.Notice = function(t) notices[#notices + 1] = tostring(t) end
C_Map.OpenWorldMap = function() end
UnitClassification = function(u) return UNITS[u] and UNITS[u].class or "normal" end
UnitIsTapDenied = function(u) return UNITS[u] and UNITS[u].tapped or false end
local function guid(id, n) return "Creature-0-4440-1-30-" .. id .. "-00001234" .. (n or "56") end
local function rowsOf(key) local n = 0; for _, d in ipairs(WFOHubFrame.list or {}) do if d.key and d.key:find(key, 1, true) == 1 then n = n + 1 end end return n end
local function find(fn) for _, d in ipairs(WFOHubFrame.list or {}) do if fn(d) then return d end end end

-- Données
local all = ns.RareList()
check("plus de 300 rares", #all > 300, #all)
local bad
for _, r in ipairs(all) do
  if not (r.name and r.lo > 0 and r.hi >= r.lo and #r.places > 0) then bad = r.id end
  for _, p in ipairs(r.places) do for _, s in ipairs(p.pts) do if s[1] <= 0 or s[1] > 100 or s[2] <= 0 or s[2] > 100 then bad = r.id end end end
end
check("chacun a un nom, un niveau et un lieu sur la carte", bad == nil, bad)
local chests = 0
for m in pairs(ns.RARE_CHESTS) do for _, c in ipairs(ns.RareChests(m)) do chests = chests + #c.pts; if not c.name then bad = m end end end
check("des centaines d'endroits à coffre, tous nommés", chests > 400 and not bad, chests)

-- Rien d'allumé au départ, sauf le ciblage d'un rare tout près
check("cibler un rare tout près : allumé au départ", ns:ConfortOn("rareFaces") == true and ns._RareOn() == true)
ns:SetConfort("rareFaces", false); RunTimers()
check("tout coupé au départ", not ns:ConfortOn("rareAlert") and not ns:ConfortOn("rareDots") and not ns:ConfortOn("rareChests") and ns._RareOn() == false and #ns._RareDots() == 0)
local vis = ns.RareOf(462) or all[20]
local zone = 1413
local r
for _, x in ipairs(all) do if x.lo <= 25 and x.lo > 10 and #x.loot > 0 then for _, p in ipairs(x.places) do if p.map == zone then r = x end end end end
check("un rare des Tarides avec du butin", r ~= nil)
UNITS.nameplate1 = { guid = guid(r.id), name = r.name, level = r.lo, class = "rare" }
FireEvent("NAME_PLATE_UNIT_ADDED", "nameplate1")
check("coupé : il passe sans rien", ns.RareSeen(r.id) == nil and ns._RareCard() == nil)

-- « Cibler un rare tout près » : seul, sans l'alerte ni les cibles de quêtes
do
  local F, goto_ = ns._QuestFaces, ns.GoTo
  C_NamePlate = C_NamePlate or {}
  local old, plates = C_NamePlate.GetNamePlates, { { namePlateUnitToken = "nameplate1" } }
  C_NamePlate.GetNamePlates = function() return plates end
  ns.DistanceTo = function() return 20 end
  MockFrame.SetAttribute = function(s, k, v) local t = rawget(s, "_attr") or {}; s._attr = t; t[k] = v end
  MockFrame.GetAttribute = function(s, k) local t = rawget(s, "_attr"); return t and t[k] end
  check("coupé : rien à l'écran", ns:ConfortOn("rareFaces") == false and (F.box() == nil or not F.box()._shown))
  ns:SetConfort("questFaces", false); ns:SetConfort("rareFaces", true)
  check("allumé : l'addon regarde les rares", ns._RareOn() == true)
  FireEvent("NAME_PLATE_UNIT_ADDED", "nameplate1"); F.draw()
  local b = F.rows()[1]
  check("le rare en vue a sa ligne", b and b._shown and b.t.rare and b.t.names[1] == r.name and b.t.near == "nameplate1")
  check("un clic le cible et pose le signe", b:GetAttribute("macrotext1"):find("/targetexact " .. r.name, 1, true) and b:GetAttribute("macrotext1"):find("[harm,nodead]", 1, true), b:GetAttribute("macrotext1"))
  check("pas de carte d'alerte : seulement le bloc", ns._RareCard() == nil)
  UNITS.nameplate1.tapped = true; F.draw(); check("attaqué par un autre : déjà pris", F.rows()[1].t.taken == true and not F.rows()[1].t.near)
  UNITS.nameplate1.tapped = nil; plates = {}; F.draw(); check("barre de nom cachée : il reste un moment", F.rows()[1]._shown and not F.rows()[1].t.near)
  ns.DistanceTo = function() return 400 end; F.draw(); check("laissé loin derrière : il s'en va", not F.rows()[1]._shown)
  ns.DistanceTo = function() return 20 end; FireEvent("NAME_PLATE_UNIT_ADDED", "nameplate1"); NOW = NOW + 61; F.draw(); check("plus vu depuis une minute : il s'en va", not F.rows()[1]._shown)
  FireEvent("NAME_PLATE_UNIT_ADDED", "nameplate1"); F.draw(); check("revu : de retour", F.rows()[1]._shown)
  FireEvent("UNIT_DIED", UNITS.nameplate1.guid); F.draw(); check("mort : sa ligne s'efface", not F.rows()[1]._shown)
  plates = { { namePlateUnitToken = "nameplate1" } }; UNITS.nameplate1.tamed = true; F.draw(); check("familier d'un joueur : jamais", not F.rows()[1]._shown); UNITS.nameplate1.tamed = nil
  IsInInstance = function() return true, "party" end; F.draw(); check("en donjon : rien", not F.rows()[1]._shown); IsInInstance = function() return false end
  ns:SetConfort("rareFaces", false); RunTimers(); check("coupé : rien", not F.rows()[1]._shown and ns._RareOn() == false)
  ns:SetConfort("questFaces", true); C_NamePlate.GetNamePlates = old; ns.db.rareSeen = nil
end
-- Alerte
ns:SetConfort("rareAlert", true); RunTimers()
check("allumé : l'addon regarde", ns._RareOn() == true)
FireEvent("NAME_PLATE_UNIT_ADDED", "nameplate1")
local card = ns._RareCard()
check("sa carte, avec son nom", card and card.title:GetText() == r.name, card and card.title:GetText())
-- (28/12/2026, « pour la détection du rare j'aimerais aussi le modèle 3D affiché à l'écran »)
check("le rare en 3D sur la carte, à la place du portrait rond", ns:Confort("rare3d") == true and card.big == true and card.stage._shown and card.model ~= false and not card.face._shown and not card.ring._shown)
-- (29/12/2026, capture de Rikane : « modèle 3D sans fond avec son nom en dessous », choix « Modèle + nom + boutons »)
local first, size = {}, {}
do
  -- (le faux jeu ne garde ni ancrages ni tailles : on relève le premier ancrage posé après chaque remise à zéro)
  for _, k in ipairs({ "title", "sub", "target" }) do
    local f = card[k]
    rawset(f, "ClearAllPoints", function() first[k] = nil end)
    rawset(f, "SetPoint", function(_, ...) if not first[k] then first[k] = { ... } end end)
  end
  rawset(card.title, "SetJustifyH", function(_, v) first.justify = v end)
  rawset(card, "SetSize", function(_, w, h) size.w, size.h = w, h end)
  ns._RareShowCard(r, "nameplate1")
  local tp, sp, bp = first.title, first.sub, first.target
  check("3D : plus de carte ni de carré sombre derrière le modèle", not card.back:IsShown() and rawget(card.stage, "bg") == nil)
  check("3D : le nom sous le modèle, au centre", tp[1] == "TOP" and tp[2] == card.stage and tp[3] == "BOTTOM" and first.justify == "CENTER", tostring(tp[1]) .. " " .. tostring(tp[3]))
  check("3D : la ligne de niveau sous le nom, les boutons en bas", sp[1] == "TOP" and sp[2] == card.title and bp[1] == "BOTTOMLEFT" and bp[3] == "BOTTOM")
  check("3D : la fenêtre tient le modèle, les textes et les boutons", size.h >= 150 + 70 and size.w == 270, size.h)
end
ns:SetConfort("rare3d", false); ns._RareShowCard(r, "nameplate1")
check("« Le rare en 3D » coupé : le portrait rond revient", card.big == false and not card.stage._shown and card.face._shown)
do
  local tp = first.title
  check("… avec sa carte sombre et le texte à droite du portrait", card.back:IsShown() and tp[1] == "TOPLEFT" and tp[2] == card.ring and first.justify == "LEFT" and size.w == 340 and size.h == 96)
end
ns:SetConfort("rare3d", true); ns._RareShowCard(r, "nameplate1")
check("… rallumé : le modèle revient", card.big == true and card.stage._shown)
check("retenu : vivant, ici", ns.RareSeen(r.id) and ns.RareSeen(r.id).map == zone and not ns.RareSeen(r.id).dead)
check("la carte est là", card:IsShown())
ns:SetConfort("rareAlert", false); check("alerte coupée : la carte s'en va tout de suite", not card:IsShown()); ns:SetConfort("rareAlert", true)
card:Hide(); FireEvent("NAME_PLATE_UNIT_ADDED", "nameplate1")
check("une seule alerte par quart d'heure", not card:IsShown())
-- Tué
UNITS.target = UNITS.nameplate1; FireEvent("PLAYER_TARGET_CHANGED"); FireEvent("UNIT_DIED", guid(r.id))
check("tué par toi : compté", ns.RareKills(r.id) and ns.RareKills(r.id).n == 1)
check("et son retour estimé", r.back == nil or ns.RareReturnText(r, ns.RareSeen(r.id)) ~= nil)
FireEvent("UNIT_DIED", guid(r.id))
check("une mort, un seul compte", ns.RareKills(r.id).n == 1)
UNITS.target = { guid = guid(r.id, "99"), name = r.name, level = r.lo, class = "rare", tapped = true }
FireEvent("PLAYER_TARGET_CHANGED"); FireEvent("UNIT_DIED", guid(r.id, "99"))
check("tué par un autre : pas compté", ns.RareKills(r.id).n == 1)
UNITS.target = nil
-- « Seulement ceux jamais tués »
NOW = NOW + 1000; ns:SetConfort("rareNew", true); card:Hide()
FireEvent("NAME_PLATE_UNIT_ADDED", "nameplate1"); check("jamais tués seulement : pas d'alerte pour lui", not card:IsShown())
ns:SetConfort("rareNew", false)
-- Butin ramassé
GetNumLootItems = function() return 1 end; GetLootSourceInfo = function() return guid(r.id) end; GetLootSlotLink = function() return "|cff1eff00|Hitem:2589::|h[Lin]|h|r" end
local info = C_Item.GetItemInfo; C_Item.GetItemInfo = function() return "Lin", "x", 2 end
FireEvent("LOOT_OPENED"); FireEvent("LOOT_OPENED")
C_Item.GetItemInfo = info
local own; for _, l in ipairs(ns.RareLoot(r)) do if l.id == 2589 then own = l.own end end
check("butin ramassé : ajouté à sa fiche, une fois par corps", own == 1, own)

-- Un rare absent des données : le jeu le dit, il est retenu ; un familier ou un monstre normal, non
UNITS.nameplate2 = { guid = guid(999001), name = "Vieux Croc", level = 22, class = "rareelite" }
FireEvent("NAME_PLATE_UNIT_ADDED", "nameplate2")
local new = ns.RareOf(999001)
check("retenu tout seul, élite, avec son lieu", new and new.elite and new.places[1].map == zone and ns.db.rareLearn[999001] ~= nil)
UNITS.nameplate3 = { guid = guid(999002), name = "Loup", level = 22, class = "normal" }; FireEvent("NAME_PLATE_UNIT_ADDED", "nameplate3")
UNITS.nameplate4 = { guid = guid(999003), name = "Croc-Blanc", level = 22, class = "rare", tamed = true }; FireEvent("NAME_PLATE_UNIT_ADDED", "nameplate4")
check("ni un monstre normal, ni le familier d'un joueur", ns.RareOf(999002) == nil and ns.RareOf(999003) == nil)

-- Une seule carte quand la traque des Familiers prévient déjà
local beast
for _, x in ipairs(all) do local b = ns.PetBeast(x.id); if b and b.rare then beast = x end end
ns:SetConfort("petTrack", true); RunTimers(); card:Hide()
UNITS.nameplate5 = { guid = guid(beast.id), name = beast.name, level = beast.lo, class = "rare" }; FireEvent("NAME_PLATE_UNIT_ADDED", "nameplate5")
check("bête déjà annoncée par les Familiers : pas deux cartes", not card:IsShown())
ns:SetConfort("petTrack", false)
-- En instance : rien
IsInInstance = function() return true end
UNITS.nameplate6 = { guid = guid(all[5].id), name = all[5].name, level = 10, class = "rare" }; FireEvent("NAME_PLATE_UNIT_ADDED", "nameplate6")
check("rien en instance", ns.RareSeen(all[5].id) == nil)
IsInInstance = function() return false end

-- Points sur la carte
ns:SetConfort("rareDots", true); RunTimers()
local n = #ns._RareDots(); check("les rares de la zone sur la carte", n > 20, n)
ns:SetConfort("rareChests", true); RunTimers()
check("et les coffres", #ns._RareDots() > n + 10, #ns._RareDots())
-- L'image dans le point (28/12/2026, « avoir l'image des rares et des icônes de trésors »)
do
  local function count() local c = {}; for _, d in ipairs(ns._RareDots()) do local k = (d.data.chest and "chest_" or d.data.minor and "minor_" or "rare_") .. (d.kind or "nil"); c[k] = (c[k] or 0) + 1 end return c end
  local c = count()
  check("apparence inconnue du jeu : une icône dans un anneau, jamais un point vide", (c.rare_icon or 0) + (c.minor_nil or 0) == n and (c.rare_icon or 0) > 5 and (c.chest_icon or 0) > 10 and not c.rare_nil and not c.chest_nil, tostring(c.rare_icon))
  local d1; for _, d in ipairs(ns._RareDots()) do if d.data.r then d1 = d break end end
  check("… anneau et fond montrés, plus de point au centre", d1.ring._shown and d1.back._shown and d1.icon._shown and not d1.core._shown)
  -- Le jeu sait dessiner les portraits et son coffre
  local asked = {}
  SetPortraitTextureFromCreatureDisplayID = function(tex, id) asked[#asked + 1] = id; tex._portrait = id end
  local art0 = ns.GameArt
  ns.GameArt = function(tex, name) tex._atlas = name; tex._shown = true; return name == "VignetteLoot" end
  for _, d in ipairs(ns._RareDots()) do d.artKey = false end
  WorldMapFrame:OnMapChanged()
  c = count()
  check("portrait du rare, coffre du jeu", (c.rare_portrait or 0) > 5 and (c.rare_portrait or 0) + (c.rare_icon or 0) + (c.minor_nil or 0) == n and (c.chest_drawing or 0) > 10 and not c.chest_icon and not c.rare_nil, tostring(c.rare_portrait) .. " / " .. tostring(c.chest_drawing))
  local p, ch
  for _, d in ipairs(ns._RareDots()) do if d.data.r then p = p or d else ch = ch or d end end
  check("… le portrait est celui de ce rare", p.pic._shown and p.pic._portrait == p.data.r.disp and p.data.r.disp > 0 and p.ring._shown)
  check("… le coffre : son dessin seul, sans anneau", ch.icon._atlas == "VignetteLoot" and not ch.ring._shown and not ch.core._shown)
  -- Un seul portrait par rare et par carte (28/12/2026, « sans avoir plein de fois la même icône »)
  local faces, minors, many = {}, {}, nil
  for _, d in ipairs(ns._RareDots()) do
    if d.data.r and not d.data.seen then -- (là où tu l'as vu en dernier : un repère de plus, à part)
      local id = d.data.r.id
      if d.data.minor then minors[id] = (minors[id] or 0) + 1 else faces[id] = (faces[id] or 0) + 1 end
    end
  end
  local once = true
  for id, k in pairs(faces) do once = once and k == 1 end
  for id, k in pairs(minors) do once = once and faces[id] == 1; many = id end
  check("un seul portrait par rare, ses autres endroits en petits points", once and many ~= nil and (c.minor_nil or 0) >= 1, tostring(c.minor_nil))
  local head, small = nil, {}
  for _, d in ipairs(ns._RareDots()) do if d.data.r and d.data.r.id == many then if d.data.minor then small[#small + 1] = d else head = d end end end
  check("… les petits points sont plus petits et sans image", small[1].size < head.size / 2 and not small[1].ring._shown and small[1].core._shown)
  head._scripts.OnEnter(head)
  local lit = true; for _, d in ipairs(small) do lit = lit and d.boost > 1 end
  local other; for _, d in ipairs(ns._RareDots()) do if d.data.r and d.data.r.id ~= many then other = d break end end
  check("survol du portrait : ses petits points grossissent, pas ceux des autres", lit and other.boost == 1 and head.boost > 1)
  head._scripts.OnLeave(head)
  lit = false; for _, d in ipairs(small) do lit = lit or d.boost ~= 1 end
  check("… et reviennent à leur taille", not lit and head.boost == 1)
  check("le milieu : l'endroit le plus près du centre", ns.MapMiddle({ { 10, 10 }, { 50, 52 }, { 90, 90 } }) == 2 and ns.MapMiddle({ { 3, 4 } }) == 1 and ns.MapMiddle({}) == nil)
  local before = #asked
  WorldMapFrame:OnMapChanged()
  check("carte redessinée : les portraits ne sont pas redemandés", #asked == before, #asked - before)
  SetPortraitTextureFromCreatureDisplayID, ns.GameArt = nil, art0
  for _, d in ipairs(ns._RareDots()) do d.artKey = false end
  WorldMapFrame:OnMapChanged()
end
for _, d in ipairs(ns._RareDots()) do d._scripts.OnEnter(d) end
-- Carte d'un seul tenant à l'écran (27/12/2026, « rares, poissons, coffres n'apparaissent pas ») : la carte du jeu
-- dessous n'est plus la zone ; les points de la zone au centre de sa vue se posent à leur place, au-dessus de son dessin
do
  local zone, full = WorldMapFrame:GetMapID(), #ns._RareDots()
  local centre, heard = zone, {}
  OpenMapAPI = {
    IsStitched = function() return true end,
    GetView = function() return 0.5, 0.5, 4 end,
    MapAt = function() return centre end,
    WorldFromMap = function(m, x, y) if m == zone then return x / 2, y / 2 end end,
    MapFromWorld = function(m, u, v) return u + 1, v end,
    ArtTopLevel = function() return 5000 end,
    RegisterCallback = function(owner, event, fn) heard[#heard + 1] = { event, fn } end,
  }
  local keepHere, keepMap = C_Map.GetBestMapForUnit, WorldMapFrame.GetMapID
  C_Map.GetBestMapForUnit = function() return 99998 end
  WorldMapFrame.GetMapID = function() return 99999 end -- (la carte hôte : pas une zone)
  WorldMapFrame:OnMapChanged(); RunTimers()
  local dots = ns._RareDots()
  check("carte d'un seul tenant : les points de la zone au centre de sa vue", #dots == full and full > 30, #dots .. " / " .. full)
  local lv = dots[1] and dots[1]:GetParent() and dots[1]:GetParent()._level
  check("… au-dessus du dessin de cette carte", lv == nil or lv >= 5001, lv)
  centre = 99997 -- (une zone sans rare ni coffre)
  for _, h in ipairs(heard) do if h[1] == "OpenMap_ViewChanged" then h[2]() end end
  check("sa vue glisse ailleurs : les points suivent", #ns._RareDots() == 0, #ns._RareDots())
  C_Map.GetBestMapForUnit = function() return zone end
  WorldMapFrame:OnMapChanged(); RunTimers()
  check("la zone où tu es s'ajoute à celle du centre", #ns._RareDots() == full, #ns._RareDots())
  OpenMapAPI.WorldFromMap = function() error("changé") end
  check("interface de cette carte qui échoue : pas d'erreur, aucun point mal placé", pcall(function() WorldMapFrame:OnMapChanged() end) and #ns._RareDots() == 0, #ns._RareDots())
  OpenMapAPI = nil
  C_Map.GetBestMapForUnit, WorldMapFrame.GetMapID = keepHere, keepMap
  WorldMapFrame:OnMapChanged(); RunTimers()
  check("sans elle : comme avant", #ns._RareDots() == full, #ns._RareDots())
end
ns:SetConfort("rareDots", false); ns:SetConfort("rareChests", false); RunTimers()
check("coupés : plus un point", #ns._RareDots() == 0, #ns._RareDots())

-- La page
ns:ShowHub("rares"); local hub, S = WFOHubFrame, ns._RaresView
check("page ouverte, sur ta zone", hub.page == "rares" and hub.list and rowsOf("rare:") > 5, rowsOf("rare:"))
check("quatre commandes au plus", not (hub.toolButtons[5] and hub.toolButtons[5]:IsShown()))
check("les coffres de la zone aussi", rowsOf("chest:") > 0)
local d = find(function(x) return x.key == "rare:" .. r.id end)
check("sa carte dit qu'il est tué", d and d.kill and d.state:find("tué", 1, true) or d and d.state:find("vu", 1, true))
d.onClick(); check("sa fiche : butin et lieux", rowsOf("rloot:") > 0 and rowsOf("rplace:") > 0)
find(function(x) return x.key and x.key:find("^rplace:") end).onClick()
check("un clic pose un repère", #pins == 1 and pins[1].map ~= nil)
S.show = "todo"; S.open = nil; ns:ShowHub("rares"); check("jamais tués : il n'y est plus", not find(function(x) return x.key == "rare:" .. r.id end))
S.show = "good"; ns:ShowHub("rares"); local ok = true; for _, x in ipairs(hub.list) do if x.rare and not x.useful then ok = false end end; check("butin utile : seulement ceux-là", ok)
S.show = "all"; hub.query = r.name; ns:ShowHub("rares"); check("recherche par nom, partout", find(function(x) return x.key == "rare:" .. r.id end) ~= nil)
hub.query = "zzzz"; ns:ShowHub("rares"); check("recherche sans réponse : une phrase, pas d'erreur", hub.list and rowsOf("rare:") == 0)
hub.query = nil
-- Sa ronde sur la carte (26/12/2026, Trajets.lua) : une ligne dans la fiche d'un rare qui patrouille
do
  local patrol, still
  for _, x in ipairs(ns.RareList()) do
    if ns.MobHasPath(x.id) then patrol = patrol or x else still = still or x end
  end
  check("des rares patrouillent, d'autres non", patrol ~= nil and still ~= nil)
  local function sheet(x)
    hub.query = nil; S.show = "all"; S.open = x.id
    if S.zone ~= nil then S.zone = "all" end
    ns:ShowHub("rares")
    return find(function(d) return d.key == "rpath:" .. x.id end), find(function(d) return d.key == "rare:" .. x.id end)
  end
  local row, head = sheet(patrol)
  if head then
    check("fiche d'un rare qui patrouille : « Voir sa ronde sur la carte »", row and row.title == "Voir sa ronde sur la carte", row and row.title)
    row.onClick()
    check("un clic : sa ronde est tracée", ns.PathShown("rare:" .. patrol.id))
    row = sheet(patrol)
    check("… la ligne propose de l'effacer", row and row.title == "Effacer sa ronde de la carte")
    row.onClick()
    check("second clic : effacée", not ns.PathShown("rare:" .. patrol.id))
    local none, h2 = sheet(still)
    check("rare qui ne patrouille pas : pas de ligne", none == nil)
  else
    check("fiche du rare qui patrouille affichée", false, patrol.id)
  end
  S.open = nil
end
-- Chaque zone et chaque niveau, sans erreur
local maps = {}
for _, x in ipairs(all) do for _, p in ipairs(x.places) do maps[p.map] = true end end
local before = #(ns.db.errLog or {})
for m in pairs(maps) do S.zone = m; ns:ShowHub("rares"); if not (hub.list and rowsOf("rare:") > 0) then check("zone " .. m, false) end end
for _, l in ipairs({ 1, 15, 40, 60 }) do UNITS.player.level = l; S.zone = "lvl"; S.open = nil; ns:ShowHub("rares"); if not (hub.list and rowsOf("rare:") > 0) then check("niveau " .. l, false) end end
check("toutes les zones et tous les niveaux, sans erreur", #(ns.db.errLog or {}) == before, ns.db.errLog and ns.db.errLog[1] and tostring(ns.db.errLog[1].m or ns.db.errLog[1]))
UNITS.player.level = 25
-- Depuis l'alerte
C_Map.GetBestMapForUnit = function() return 1429 end
ns.ShowRare(r.id); check("« Voir sa fiche » : sa zone, sa fiche ouverte", hub.page == "rares" and S.open == r.id and rowsOf("rplace:") > 0)
-- Reconnexion : réglages, rares tués et croisés sont toujours là (l'ancien ménage de la sauvegarde ne les touche pas)
ns:SetConfort("rareAlert", true)
WFOHubFrame = nil
local ns2 = LoadAddon("FORGEVER"); FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
check("à la connexion suivante, tout est gardé", ns2:ConfortOn("rareAlert") == true and ns2.RareKills(r.id) and ns2.RareOf(999001) ~= nil and ns2.RareSeen(r.id) ~= nil)
if fails > 0 then error(fails .. " échec(s)") end
print("RARES OK")
