-- Pages de la guilde : Équipement (un calcul par objet), Artisans, Membres et banque (rien de relu pour chaque ligne),
-- Vitrine 3D (tenue d'un autre membre, noms des PNJ), Carte (positions en rafale), recettes de la guilde gardées,
-- sous-titre des recharges
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
CLOCK = 1000
function GetTime() return CLOCK end
local fails = 0
local function check(label, ok) print((ok and "OK     " or "ÉCHEC  ") .. label); if not ok then fails = fails + 1 end end

-- Joueurs proches, et personnages de la vitrine : une scène redonne toujours le même (comme la réserve du jeu)
local NAMES = { "Humain", "Orc", "Nain", "Elfe de la nuit", "Mort-vivant", "Tauren", "Gnome", "Troll" }
local FILES = { "Human", "Orc", "Dwarf", "NightElf", "Scourge", "Tauren", "Gnome", "Troll" }
local UNITS = {}
function UnitSex(u) if u and UNITS[u] then return UNITS[u].sex end return 2 end
function UnitRace(u) if u and UNITS[u] then local x = UNITS[u]; return NAMES[x.race], FILES[x.race], x.race end return "Orc", "Orc", 2 end
function UnitExists(u) return u == "player" or UNITS[u] ~= nil end
function UnitIsPlayer(u)
  if u == "nameplate9" then error("valeur secrète") end
  return u == "player" or UNITS[u] ~= nil
end
function UnitIsVisible() return true end
function UnitIsUnit(a, b) return a == b end
local un = UnitName
function UnitName(u) if u and UNITS[u] then return UNITS[u].name end return un(u) end
CAMERA_TRANSITION_TYPE_IMMEDIATE, CAMERA_MODIFICATION_TYPE_DISCARD = 1, 1
MockFrame.TransitionToModelSceneID = function(self, id) self.sceneID = id end
MockFrame.GetPlayerActor = function(self, _, _, file, sex)
  local a = rawget(self, "_pooled") or {}
  rawset(self, "_pooled", a)
  a.file, a.sex, a.log = file, sex, {}
  a.SetModelByUnit = function(me, ...) me.model = { ... }; return true end
  a.Undress = function(me) me.log[#me.log + 1] = "undress" end
  a.UndressSlot = function() end
  -- (objet 1001 : données jamais reçues, le jeu demande de réessayer)
  a.TryOn = function(me, x) me.log[#me.log + 1] = x; return x == "item:1001" and 3 or 0 end
  a.SetOnModelLoadedCallback = function(me, fn) me.loaded = fn end
  return a
end

ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
local now = time()
local function P(name, class, race, sex, gear, ilvl)
  return "1~P~" .. table.concat({ name, class, race, 60, "Spé", "D", ilvl or "60.0", "80", "", "000000000",
    string.rep("0", 21), "", now, "3.9.4", "", "", gear or "", "", "", "", "", "", "-", sex }, "^")
end
local function arrive(name, class, online)
  table.insert(GUILD_ROSTER, { name .. "-Hurlesang", "Membre", 3, 60, "", "Orgrimmar", "", "", online, 0, class })
end
local shows = 0
local showHub = ns.ShowHub
ns.ShowHub = function(...) shows = shows + 1; return showHub(...) end

-- 1) Vitrine 3D : un membre dont les objets ne sont pas chargés laisse sa case à un autre avant le nouvel essai
arrive("Tauri", "WARRIOR", true); arrive("Grom", "WARRIOR", true)
ns:OnGuildMessage("WFOG", P("Tauri-Hurlesang", "WARRIOR", "Tauren", "2", "1001.0,1002.0", "80.0"), "GUILD", "Tauri-Hurlesang")
ns:OnGuildMessage("WFOG", P("Grom-Hurlesang", "WARRIOR", "Orc", "2", "2001.0,2002.0", "70.0"), "GUILD", "Grom-Hurlesang")
CLOCK = CLOCK + 30
ns:ShowHub("g:showcase")
local W = WFOHubFrame
local function cell(n) for _, c in ipairs(W.showcase.cells) do if c.who == n .. "-Hurlesang" then return c end end end
local place = cell("Tauri")
RunTimers()
check("objets pas encore chargés : nouveaux essais sur le même membre",
  select(2, table.concat(place.actor.log, ","):gsub("item:1001", "")) > 1 and cell("Tauri") == place)
place.dressKey = false; ns:ShowHub("guild") -- (rhabillé : de nouveaux essais partent)
ns:OnGuildMessage("WFOG", P("Grom-Hurlesang", "WARRIOR", "Orc", "2", "2001.0,2002.0", "90.0"), "GUILD", "Grom-Hurlesang")
ns:ShowHub("guild")
check("Grom passe devant : il prend la case de Tauri", cell("Grom") == place)
place.actor.log = {}
RunTimers()
check("la case de Grom ne reçoit pas la tenue de Tauri", not table.concat(place.actor.log, ","):find("item:100", 1, true))

-- 2) Vitrine 3D : le nom d'un PNJ ne refait pas la page, celui d'un joueur la refait une fois
shows = 0
for i = 10, 19 do FireEvent("NAME_PLATE_UNIT_ADDED", "nameplate" .. i); RunTimers() end
check("10 noms de PNJ : page pas refaite", shows == 0)
FireEvent("NAME_PLATE_UNIT_ADDED", "nameplate9"); RunTimers()
check("unité que le jeu refuse de tester : ni erreur ni page refaite", shows == 0)
UNITS.nameplate2 = { race = 5, sex = 3, name = "Passante" }
FireEvent("NAME_PLATE_UNIT_ADDED", "nameplate2"); FireEvent("NAME_PLATE_UNIT_ADDED", "nameplate2"); RunTimers()
check("nom d'un joueur : page refaite une fois", shows == 1)
FireEvent("PLAYER_TARGET_CHANGED"); RunTimers()
check("changement de cible : page refaite", shows == 2)

-- 3) Équipement : un seul calcul par objet et par emplacement, aucun pour l'arme à distance, même compte qu'avant
INSTANT[990018], INSTANT[990003] = "INVTYPE_RANGED", "INVTYPE_SHOULDER"
local d = ns:GuildDB()
for i = 1, 12 do
  arrive("Garde" .. i, "WARRIOR", false)
  local g = {}
  for s = 1, 19 do g[s] = "" end
  g[1], g[5], g[16], g[18] = "11925.0", "11726.0", "12940.2646", "990018.0"
  d.members["Garde" .. i .. "-Hurlesang"] = { class = "WARRIOR", level = 60, ilvl = 50, pct = 50, seen = now, t = now, role = "D",
    ver = "3.9.5", gear = table.concat(g, ","), recipes = { Forge = "s" .. (900000 + i) }, profs = { { n = "Forge", r = 300 } } }
end
d.members["Garde12-Hurlesang"].class = nil -- (classe donnée par la liste de guilde seulement)
CLOCK = CLOCK + 30
ns:ShowHub("g:gear")
local best, calls, members = ns.BestEnchant, {}, 0
local useful = true
ns.BestEnchant = function(self, slot, link)
  calls[slot .. link] = (calls[slot .. link] or 0) + 1; calls[slot] = (calls[slot] or 0) + 1
  if useful == "erreur" then error("x") end
  return useful and { effect = 1 } or nil, useful and 5 or 0
end
local function missing()
  for _, r in ipairs(ns._GuildTabList("gear")) do if r.title == "Garde3" then return tonumber(r.sub:match("|cffff6060(%d+) pièce")) or 0 end end
end
local n = missing()
local most = 0
for k, v in pairs(calls) do if type(k) == "string" then most = math.max(most, v) end end
check("12 membres avec le même équipement : un calcul par objet (" .. most .. ")", most == 1)
check("arme à distance : aucun calcul, sa lunette comptée (" .. tostring(n) .. " pièces)", calls[18] == nil and n == 3)
useful = false
check("affichage suivant : réponse recalculée (bonus inutiles : la lunette seulement)", missing() == 1)
useful = "erreur"
check("calcul impossible : pièce comptée, comme avant", missing() == 3)
ns.BestEnchant = best

-- 4) Artisans dépliés : fiches lues un nombre fixe de fois ; classe de la liste de guilde si la fiche ne l'a pas
local gm = ns.GuildMembers
ns.GuildMembers = function(...) members = members + 1; return gm(...) end
W.gOpenT = { ["prof:Forge"] = true }
local rows = ns._GuildTabList("crafts")
local artisans, noClass = 0, nil
for _, r in ipairs(rows) do
  if tostring(r.key):find("^rec:Garde") then artisans = artisans + 1; if r.title == "Garde12" then noClass = r end end
end
check("12 artisans affichés, fiches lues " .. members .. " fois", artisans == 12 and members <= 4)
check("fiche sans classe : icône de la classe donnée par la liste de guilde", noClass and tostring(noClass.icon):find("Warrior") ~= nil)

-- 5) Membres : recherche d'un reroll masqué, et métiers vus par le jeu pour un membre sans l'addon
d.members["Garde1-Hurlesang"].main = "Garde2-Hurlesang"
d.gameProfs = { ["Sansaddon-Hurlesang"] = { { n = "Forge", r = 250 } } }
d.gameSpecs = { ["Sansaddon-Hurlesang"] = { Forge = "Fabricant d'armes" } }
members = 0
local dbCalls, gdb = 0, ns.GuildDB
for i = 1, 30 do arrive("Absent" .. i, "MAGE", false) end
CLOCK = CLOCK + 30
ns.GuildDB = function(...) dbCalls = dbCalls + 1; return gdb(...) end
W.query = false
local all = ns._GuildTabList("members")
check("membres sans l'addon : données de guilde lues un nombre fixe de fois (" .. dbCalls .. ")", dbCalls < 20)
ns.GuildDB, ns.GuildMembers = gdb, gm
local sans
for _, r in ipairs(all) do if r.title == "Sansaddon" then sans = r end end
check("membre sans l'addon : métier, niveau et spécialité", sans and sans.sub:find("Forge 250 (Fabricant d'armes)", 1, true) ~= nil)
W.query = "garde1-"
local found = ns._GuildTabList("members")
check("recherche d'un reroll : son joueur, et le reroll affiché", found[1] and found[1].title == "Garde2" and found[2] and found[2].title == "Garde1")
W.query = false

-- 6) Historique de la banque : le jeu n'est interrogé que pour les lignes qui en ont besoin
local names, asked = { [13446] = "Potion de soins majeure" }, 0
C_Item.GetItemInfo = function(id) asked = asked + 1; return names[tonumber(id)], nil, 1 end
GetItemInfo = C_Item.GetItemInfo
local b = ns:GBank()
b.log = {}
for i = 1, 60 do b.log[i] = { kind = "deposit", who = "Grom-Hurlesang", item = 500000 + i, qty = 1, t = now - 7200 + i } end
b.log[61] = { kind = "withdraw", who = "Tauri-Hurlesang", item = 13446, qty = 2, t = now - 60 }
b.log[62] = { kind = "withdrawMoney", who = "Tauri-Hurlesang", money = 12345, t = now - 30 }
W.gtab, W.gbView, W.gbPart = "bank", "log", "wd"
asked = 0
local log = ns._GuildTabList("bank")
check("retraits : aucun nom d'objet demandé pour les 60 dépôts (" .. asked .. ")", asked == 0)
local potion, gold
for _, r in ipairs(log) do if r.id == 13446 then potion = r end; if r.title == ns.MoneyText(12345) then gold = r end end
check("retraits : l'objet et l'or sont dans la liste", potion and gold)
W.query = "potion"
local hit = 0
for _, r in ipairs(ns._GuildTabList("bank")) do if r.id then hit = hit + 1 end end
check("recherche par nom d'objet : trouvé", hit == 1)
W.query = false

-- 7) Carte : 20 positions reçues d'un coup, un seul redessin ; onglet fermé : rien
C_Map.GetMapInfo = function(id) return id == 947 and { mapID = 947, name = "Azeroth", mapType = 1, parentMapID = 0 } or nil end
C_Map.GetFallbackWorldMapID = function() return 947 end
C_Map.GetMapChildrenInfo = function() return {} end
C_Map.GetMapArtLayers = function() return { { layerWidth = 1002, layerHeight = 668, tileWidth = 256, tileHeight = 256 } } end
C_Map.GetMapArtLayerTextures = function() return { 1, 2, 3 } end
ns:ShowHub("g:map"); RunTimers()
local draws, gmap = 0, ns.GuildMapMembers
ns.GuildMapMembers = function(...) draws = draws + 1; return gmap(...) end
local function burst() for i = 1, 20 do ns:OnGuildMessage("WFOG", "1~L~947^" .. (1000 + i) .. "^5000^o^", "GUILD", "Grom-Hurlesang") end end
burst()
local at0 = draws
RunTimers()
check("20 positions en rafale : un seul redessin (" .. at0 .. " tout de suite, " .. draws .. " en tout)", W.gtab == "map" and at0 == 0 and draws == 1)
burst(); RunTimers()
check("rafale suivante : redessinée aussi", draws == 2)
ns:ShowHub("g:members"); draws = 0
burst(); RunTimers()
check("onglet fermé : pas de redessin", draws == 0)
ns.GuildMapMembers = gmap
-- Clic sur un point de la carte : sa fiche, et « ← Retour » y ramène (même fonction que les autres onglets)
ns:ShowHub("g:map")
for _, dot in ipairs(W.gmap.dots) do if dot._shown and dot.member.name:find("^Grom") then dot._scripts.OnClick(dot); break end end
check("fiche ouverte depuis la carte : retour vers la carte", W.gtab == "members" and W.gMember == "Grom-Hurlesang" and W.gBack == "map")
W.gMember = false

-- 8) Qui sait le faire : codes entiers seulement, liste changée relue, liste découpée une seule fois
local e, r
for _, x in ipairs(ns.EnchantList()) do
  local y = ns.EnchantRecipe(x)
  if y and y.spell and not (ns.TrainerKnown and ns.TrainerKnown(y.spell)) then e, r = x, y; break end
end
local g5 = d.members["Garde5-Hurlesang"]
-- (enchanteur : une liste ne compte que pour un métier que le membre a, 15/12/2026)
g5.profs = { { n = "Forge", r = 300 }, { n = "Enchantement", r = 300 } }
local function guildKnows() return tostring((ns:EnchantHowTo(e))):find("Garde5", 1, true) ~= nil end
g5.recipes = { Enchantement = "s" .. r.spell .. "9,i7" }
check("code plus long : pas confondu", not guildKnows())
g5.recipes = { Enchantement = "i7,s" .. r.spell }
check("liste changée : relue, la guilde sait le faire", guildKnows())
collectgarbage(); collectgarbage()
check("après le ramasse-miettes : même réponse", guildKnows())
local lua, n2 = string.gmatch, 0
string.gmatch = function(s, p) if p == "[^,]+" then n2 = n2 + 1 end return lua(s, p) end
collectgarbage("stop"); guildKnows(); n2 = 0; guildKnows(); collectgarbage("restart")
string.gmatch = lua
check("listes de recettes : pas redécoupées (" .. n2 .. ")", n2 == 0)

-- 9) Artisans (et leurs recharges) : le sous-titre de la page d'avant n'est pas reposé (il serait traduit une deuxième fois)
ns:ShowHub("g:gear")
local old, posed = W.pageSub:GetText(), {}
local set = W.pageSub.SetText
W.pageSub.SetText = function(self, t) posed[#posed + 1] = t; return set(self, t) end
ns:ShowHub("g:cds")
local again = false
for _, t in ipairs(posed) do if t == old then again = true end end
check("artisans : sous-titre d'avant pas reposé, le sien affiché", not again and W.pageSub:GetText() ~= old and W.pageSub:GetText() ~= "", W.pageSub:GetText())
W.pageSub.SetText = nil

-- Ma fiche : la suite « Aussi partagé avec ta guilde », chaque ligne ouvre sa page (24/12/2026)
do
  local h = WFOHubFrame
  ns:ShowHub("g:me"); RunTimers()
  local at, rows = nil, {}
  for i, d in ipairs(h.list) do if d.header == "Aussi partagé avec ta guilde" then at = i elseif at then rows[#rows + 1] = d end end
  check("ma fiche : le bloc partagé, quatre lignes, la position et le reste", at ~= nil and #rows >= 6, #rows)
  local ok = true
  for i, d in ipairs(rows) do if i < #rows and type(d.onClick) ~= "function" or not ns.isStr(d.sub) or d.sub == "" then ok = false end end
  check("ma fiche : chaque ligne dit quelque chose et se clique (sauf la dernière, qui résume le reste)", ok)
  if rows[4] then rows[4].onClick(); RunTimers(); check("ma fiche : disponibilités d'un clic", ns._GuildPageKey() == "g:avail", ns._GuildPageKey()) end
end
if fails > 0 then print("LUA ERROR " .. fails .. " échec(s)") os.exit(1) else print("PAGES DE LA GUILDE OK") end
