-- Suivre une capture comme une quête (Captures.lua) : étapes, objectif à l'écran, flèche, capture reconnue, page « Mes captures ».
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
local fails = 0
local function check(label, ok, why) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why ~= nil) and (" · " .. tostring(why)) or "")); if not ok then fails = fails + 1 end end
local NOW, CLOCK = 1766400000, 100
GetServerTime = function() return NOW end
GetTime = function() return CLOCK end
C_Spell = C_Spell or {}; C_Spell.GetSpellName = function() return nil end
UNITS = { player = { level = 60 }, pet = { family = "Félin", name = "Hurlesang", level = 60, guid = "Pet-0-4440-1-30-2850-0100123456" } }
UNITS.pet.guid = "Pet-0-4440-1-30-5828-0100123456"
UnitLevel = function(u) return UNITS[u] and UNITS[u].level or 0 end
UnitGUID = function(u) return UNITS[u] and UNITS[u].guid end
UnitName = function(u) if u == "player" then return PLAYER.name end return UNITS[u] and UNITS[u].name end
UnitExists = function(u) return UNITS[u] ~= nil end
UnitIsDead = function() return false end
UnitCreatureFamily = function(u) return UNITS[u] and UNITS[u].family end
UnitPlayerControlled = function() return false end
IsInInstance = function() return false end
local MAP = 1413
C_Map.GetBestMapForUnit = function() return MAP end
C_Map.GetPlayerMapPosition = function() return { x = 0.62, y = 0.33 } end
C_Map.GetMapInfo = function(m) return { name = "Carte " .. m } end
local bag = {}
C_Item.GetItemCount = function(i) return bag[i] or 0 end
local cast
UnitChannelInfo = function() if cast then return "Apprivoise une bête", nil, nil, CLOCK * 1000, cast * 1000 end end
local ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); FireEvent("PLAYER_ENTERING_WORLD"); RunTimers()
ns.TrainerKnown = function() return false end
local pins, notices = {}, {}
ns.GoTo = function(map, x, y, name) pins[#pins + 1] = { map = map, x = x, y = y, name = name }; ns.GoLabel = { map = map, x = x, y = y }; return true end
ns.Notice = function(t) notices[#notices + 1] = tostring(t) end
local G = ns.Goals
local GAP = 2850 -- Brèchedent, Terres ingrates (1418), niveau 37
local function steps(id) local o = {}; for i, s in ipairs(ns.PetCapture(ns.PetBeast(id)).steps) do o[i] = (s.done and "+" or "-") .. s.text end return table.concat(o, " | ") end

check("réglage sous « Tes objectifs », allumé", ns.ConfortRow("goalsPets") and ns.ConfortRow("goalsPets").parent == "goals" and ns.PetCaptureShown())
-- Étapes
local r = ns.PetCapture(ns.PetBeast(GAP))
check("Brèchedent : écurie, voyage, trouver, apprivoiser", #r.steps == 4 and not r.done, steps(GAP))
check("… l'écurie d'abord, avec le maître le plus proche de ton camp", r.steps[1].text:find("Hurlesang", 1, true) and not r.steps[1].done and r.steps[1].at and ns.SERVICES and true)
do
  local s, ok = r.steps[1].at, false
  for _, row in ipairs(ns.SERVICES.ecurie) do local m, x, y, f = row:match("^(%d+)|([%d.]+)|([%d.]+)|(%u+)"); if tonumber(m) == s.map and tonumber(x) == s.x and tonumber(y) == s.y and f:find("H", 1, true) then ok = true end end
  check("… un vrai maître des écuries de la Horde", ok, s.label)
end
check("… le voyage : sa zone, pas encore faite", r.steps[2].at.map == 1418 and not r.steps[2].done and r.steps[2].sub:find("3", 1, true), r.steps[2].sub)
check("… la trouver : au même endroit que le voyage", r.steps[3].at == r.steps[2].at or r.steps[3].at.x == r.steps[2].at.x)
UNITS.pet = nil
check("sans familier : l'étape est faite", ns.PetCapture(ns.PetBeast(GAP)).steps[1].done)
MAP = 1418; check("dans sa zone : le voyage est fait", ns.PetCapture(ns.PetBeast(GAP)).steps[2].done, steps(GAP)); MAP = 1413
UNITS.player.level = 20
check("trop haute : ton niveau d'abord, compté", ns.PetCapture(ns.PetBeast(GAP)).steps[1].need == 37 and ns.PetCapture(ns.PetBeast(GAP)).steps[1].cur == 20)
UNITS.player.level = 60
check("à faire venir : ses propres étapes", steps(268231):find("Ramasse la figurine", 1, true) and steps(268231):find("Clique dessus", 1, true), steps(268231))
bag[276909] = 1; check("… l'objet dans le sac : la suite", steps(268231):find("+Ramasse la figurine", 1, true) and steps(268231):find("-Va à la lanterne", 1, true), steps(268231)); bag[276909] = nil
PLAYER.faction = "Alliance"; check("quête de l'autre camp : dit tout de suite", ns.PetCapture(ns.PetBeast(10882)).steps[1].text:find("Horde", 1, true)); PLAYER.faction = "Horde"
do -- Toutes les bêtes : des étapes, et toujours la dernière
  local bad
  for _, b in ipairs(ns.PetBeasts()) do
    local ok, c = pcall(ns.PetCapture, b)
    if not ok or #c.steps < 2 or not c.steps[#c.steps].tame then bad = b.en .. " " .. tostring(c) end
    for _, s in ipairs(ok and c.steps or {}) do if s.text == "" or s.text:find("%f[%a]nil%f[%A]") or s.at and not (s.at.map and s.at.x > 0 and s.at.x < 100) then bad = b.en .. " : " .. s.text end end
  end
  check("les " .. #ns.PetBeasts() .. " bêtes ont leurs étapes", bad == nil, bad)
end

-- Suivre : la fiche, l'écran, la flèche
ns._PetOpenFamily("Cat", GAP)
local sheet = ns._PetSheet
check("fiche : « Suivre la capture »", sheet.b.id == GAP and sheet.fav.text:GetText() == "Suivre la capture", sheet.fav.text:GetText())
sheet.fav._scripts.OnClick(sheet.fav)
check("un clic : suivie, et sous les quêtes", ns.PetFollows()[GAP] and G.has("pet", GAP) and sheet.fav.text:GetText() == "Ne plus suivre")
local g = G.list()[#G.list()]
check("l'objectif : « Apprivoiser … » et son étape", G.visible(g) and G.steps(g).title:find("^Apprivoiser ") and G.steps(g).now == 2, G.steps(g).now)
G.go(g)
check("la flèche vers sa zone", pins[#pins].map == 1418, pins[#pins] and pins[#pins].map)
-- Vue par toi : l'étape dit où
UNITS.target = { guid = "Creature-0-4440-1-30-2850-0000123456", name = "Brèchedent" }; MAP = 1418
FireEvent("PLAYER_TARGET_CHANGED"); RunTimers()
check("vue vivante : l'endroit où tu l'as vue", ns.PetCapture(ns.PetBeast(GAP)).steps[3].at.x == 62 and steps(GAP):find("vivante", 1, true), steps(GAP))

-- Page « Mes captures »
G.open(g); RunTimers()
local hub = WFOHubFrame
local function row(k) for _, d in ipairs(hub.list) do if d.key == k then return d end end end
check("un clic droit ouvre ses étapes", hub.page == "pets" and hub.pageTitle._text == "Mes captures" and row("cap:" .. GAP) and row("capstep:1") and row("capstep:food"), hub.pageTitle._text)
check("… cochées ou à faire", row("capstep:1").icon:find("Ready", 1, true) and row("capstep:3").icon:find("Waiting", 1, true) and row("capstep:3").onClick)
local n = #pins; row("capstep:3").onClick(); check("… un clic y mène", #pins == n + 1)
row("capstep:4").onClick(); check("… et les conseils sont à un clic", ns._PetsView.view == "guide")

-- Capture coupée, puis réussie
local function try(id, spell) UNITS.target = { guid = "Creature-0-4440-1-30-" .. id .. "-0000123456", name = "x" }; cast = CLOCK + 20; FireEvent("UNIT_SPELLCAST_CHANNEL_START", "player", "c", spell or 1515) end
try(GAP); CLOCK = CLOCK + 5; FireEvent("UNIT_SPELLCAST_CHANNEL_STOP", "player", "c", 1515)
UNITS.pet = { family = "Félin", name = "Hurlesang", level = 60 }; FireEvent("UNIT_PET", "player"); RunTimers()
check("sort coupé, puis ton ancien félin : pas une capture", not ns.PetTamed(GAP)); UNITS.pet = nil
try(GAP, 75); CLOCK = CLOCK + 20; UNITS.pet = { family = "Félin", name = "x", level = 40 }; FireEvent("UNIT_PET", "player"); RunTimers()
check("un autre sort : rien", not ns.PetTamed(GAP)); UNITS.pet = nil
try(GAP); CLOCK = CLOCK + 20; FireEvent("UNIT_SPELLCAST_CHANNEL_STOP", "player", "c", 1515)
UNITS.pet = { family = "Loup", name = "x", level = 40 }; FireEvent("UNIT_PET", "player"); RunTimers()
check("familier d'une autre famille : pas elle", not ns.PetTamed(GAP))
UNITS.pet = { family = "Félin", name = "Félin", level = 40 }; FireEvent("UNIT_PET", "player"); RunTimers()
check("capture reconnue, avec sa date", ns.PetTamed(GAP) ~= nil and g.done ~= nil and G.steps(g).done, steps(GAP))
check("… elle n'est plus cherchée", not ns.PetFollows()[GAP] and not ns._PetTrackOn())
ns._PetsView.view, ns._PetsView.kind = "beast", "fav"; ns:ShowHub("pets"); PickChoice(hub.toolButtons[1], "Réussies")
check("page : dans « Réussies »", row("tamed:" .. GAP) and row("tamed:" .. GAP).line:find("apprivoisée le", 1, true))
ns.PetCaptureToggle(GAP); check("suivie de nouveau aussitôt : des étapes neuves à l'écran", G.has("pet", GAP) and not G.steps(ns.PetGoal(GAP)).done and ns.PetFollows()[GAP])
ns.PetCaptureToggle(GAP); G.changed()
check("rangée à la prochaine connexion, toujours notée", not G.has("pet", GAP) and ns.PetTamed(GAP))

-- Retirer l'objectif de l'écran cesse de la suivre ; l'inverse aussi
UNITS.pet = nil
ns.PetCaptureToggle(5828); check("suivie", G.has("pet", 5828) and ns.PetFollows()[5828])
G.remove("pet", 5828); check("retirée de l'écran : plus suivie", not ns.PetFollows()[5828])
ns.PetCaptureToggle(5828); ns.PetCaptureToggle(5828); check("« Ne plus suivre » la retire de l'écran", not G.has("pet", 5828) and not ns.PetFollows()[5828])
-- Une bête déjà eue peut être cherchée à nouveau
ns.PetCaptureToggle(GAP); check("à nouveau : l'objectif repart", G.has("pet", GAP) and ns.PetCapture(ns.PetBeast(GAP)).steps[2] ~= nil)
ns.PetCaptureToggle(GAP); check("… et changer d'avis garde la capture notée", ns.PetTamed(GAP) ~= nil and ns.PetCapture(ns.PetBeast(GAP)).done)

-- Coupé : la bête reste sur la carte, rien à l'écran
ns:SetConfort("goalsPets", false); RunTimers()
ns.PetCaptureToggle(5828)
check("réglage coupé : suivie sur la carte, pas à l'écran", ns.PetFollows()[5828] and not G.has("pet", 5828))
ns:SetConfort("goalsPets", true); RunTimers()
check("rallumé : ses étapes reviennent à l'écran", G.has("pet", 5828))
-- Affichage coupé : la capture est notée quand même
ns:SetConfort("goalsPets", false); ns.PetCaptureToggle(5828); ns.PetCaptureToggle(5828); G.remove("pet", 5828); ns.PetFollow(5828, true)
try(5828); CLOCK = CLOCK + 20; UNITS.pet = { family = "Félin", name = "x", level = 23 }; FireEvent("UNIT_PET", "player"); RunTimers()
check("réglage coupé : capture notée quand même", ns.PetTamed(5828) ~= nil and not ns.PetFollows()[5828])
UNITS.pet = nil; ns:SetConfort("goalsPets", true); RunTimers()
-- Le nom de la famille dans chaque langue du jeu (noms du client)
for w, fam in pairs({ Katze = "Cat", ["Кошка"] = "Cat", Gato = "Cat", Felino = "Cat", Windnatter = "Wind Serpent", ["Ave de Rapina"] = "Bird of Prey", ["Carroñero"] = "Carrion Bird", ["Bär"] = "Bear", Zancaalta = "Tallstrider" }) do
  UNITS.pet = { family = w, name = "x", level = 40 }
  local p = ns.PetStableList()[1]
  check("famille « " .. w .. " »", p and p.out and p.family == fam, p and p.family)
end
UNITS.pet = { family = "Inconnue", name = "Truc", level = 40 }
check("famille inconnue : le familier gêne quand même", steps(7434):find("-Laisse Truc", 1, true) and ns.PetInTheWay() == "Truc", steps(7434))
UNITS.pet = nil
-- Renvoyé : il compte encore, l'étape de l'écurie reste à faire
ns.ConfortChar().petStable = { { name = "Hurlesang", level = 60, family = "Cat", active = true }, { name = "Prophétie", level = 60, family = "Wolf" } }
check("renvoyé, encore actif : à laisser à l'écurie", steps(7434):find("-Laisse Hurlesang", 1, true) ~= nil, steps(7434))
ns.ConfortChar().petStable[1].active = nil
check("rangé : l'étape est faite", steps(7434):find("+Pars sans", 1, true) ~= nil, steps(7434))
-- Avant le niveau 10
UNITS.player.level = 6
local low; for _, b in ipairs(ns.PetBeasts()) do if b.lo <= 5 and b.lo > 0 and not b.call then low = b break end end
check("niveau 6 : il faut le niveau 10", ns.PetCapture(low).steps[1].need == 10 and ns.PetReady(low)[1]:find("10", 1, true)); UNITS.player.level = 60
-- Chaque chasseur suit les siennes
do
  ns.PetCaptureToggle(7434); local me = ns.charKey
  ns.charKey = "Autre Chasseur-"; check("un autre chasseur : pas ses bêtes à lui", not ns.PetFollows()[7434]); ns.PetFollow(7434, true); ns.PetFollow(7434, false)
  ns.charKey = me; check("… et il n'arrête pas les miennes", ns.PetFollows()[7434] and G.has("pet", 7434))
  ns.PetCaptureToggle(7434)
end
-- La liste d'objectifs est pleine : la page le dit, et propose de mettre les étapes à l'écran
ns.PetFollow(7434, true); ns._PetShowCaptures(7434)
check("sans objectif : une ligne pour mettre ses étapes à l'écran", row("capstep:show") and not hub.pageSub._text:find("aussi sous tes quêtes", 1, true), hub.pageSub._text)
row("capstep:show").onClick(); check("… un clic suffit", G.has("pet", 7434) and not row("capstep:show") and hub.pageSub._text:find("aussi sous tes quêtes", 1, true))
ns.PetCaptureToggle(7434)
-- Une bête conseillée, ou choisie dans « Qui la porte », reste celle de la fiche
do
  local bad
  for _, b in ipairs(ns.PetBeasts()) do ns._PetOpenFamily(b.fam, b.id); if ns._PetSheet.b.id ~= b.id then bad = (bad or "") .. " " .. b.en end end
  check("ouvrir la famille sur une bête : sa fiche, pour toutes", bad == nil, bad and bad:sub(1, 200))
end
ns.PetFollow(5828, true); if not G.has("pet", 5828) then G.add("pet", 5828) end
-- Pas chasseur : rien
PLAYER.class = "WARRIOR"; check("autre classe : rien à l'écran", not G.visible({ kind = "pet", id = 5828 })); PLAYER.class = "HUNTER"
if fails > 0 then error(fails .. " échec(s)") end
