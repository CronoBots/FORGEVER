-- Transmogrification : aperçu du set dans une autre race (vérifié en jeu pour les 8 races), et sur l'autre sexe.
-- Comme la cabine d'essayage de Forever (interface de Blizzard pour Forever, DressUpFrames.lua : scène 596) et
-- l'aperçu de changement de race de la boutique (SetModelByUnit("player", …, customRaceID)) ; ta propre race garde
-- l'ancien modèle (DressUpModel), inchangé. Autre sexe : un vrai joueur proche (cible, groupe, nom affiché).
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
local fails = 0
local function check(label, ok) print((ok and "OK     " or "ÉCHEC  ") .. label); if not ok then fails = fails + 1 end end

-- Modèle de ta race (DressUpModel) et personnage de la scène
local LOG = {}
MockFrame.SetUnit = function(self, u) LOG[#LOG + 1] = "unit:" .. u end
MockFrame.Undress = function(self) LOG[#LOG + 1] = "undress" end
MockFrame.TryOn = function(self, x) LOG[#LOG + 1] = "try:" .. tostring(x); return 0 end
local ACTOR_LOG, SCENE_LOG = {}, {}
local ACTOR = {
  SetModelByUnit = function(_, ...) ACTOR_LOG[#ACTOR_LOG + 1] = { "model", ... }; return true end,
  Undress = function() ACTOR_LOG[#ACTOR_LOG + 1] = { "undress" } end,
  TryOn = function(_, x) ACTOR_LOG[#ACTOR_LOG + 1] = { "try", x }; return 0 end,
  SetOnModelLoadedCallback = function(self, fn) ACTOR_LOG[#ACTOR_LOG + 1] = { "callback" }; self.loaded = fn end,
}
local actorOK = true
MockFrame.TransitionToModelSceneID = function(self, ...) SCENE_LOG[#SCENE_LOG + 1] = { "scene", ... } end
MockFrame.GetPlayerActor = function(self, ...) SCENE_LOG[#SCENE_LOG + 1] = { "actor", ... }; return actorOK and ACTOR or nil end
CAMERA_TRANSITION_TYPE_IMMEDIATE, CAMERA_MODIFICATION_TYPE_DISCARD = 1, 1
-- Races du jeu (C_CreatureInfo.GetRaceInfo) et leurs icônes (GetRaceAtlas, SharedUtils.lua de Forever)
local NAMES = { "Humain", "Orc", "Nain", "Elfe de la nuit", "Mort-vivant", "Tauren", "Gnome", "Troll", [95] = "Célestin", [96] = "Célestin" }
local FILES = { "Human", "Orc", "Dwarf", "NightElf", "Scourge", "Tauren", "Gnome", "Troll", [95] = "Skyborne", [96] = "Skyborne" }
C_CreatureInfo = { GetRaceInfo = function(id) return { raceName = NAMES[id], clientFileString = FILES[id], raceID = id } end }
local ATLAS_SET = {}
MockFrame.SetAtlas = function(self, a) ATLAS_SET[a or ""] = true; return true end
local ATLAS = {}
function GetRaceAtlas(race, gender) ATLAS[#ATLAS + 1] = race .. "-" .. gender; return "raceicon-" .. race .. "-" .. gender end
-- Joueurs proches : unité -> { race, sexe, nom }
local UNITS = {}
function UnitSex(u) if u and UNITS[u] then return UNITS[u].sex end return 2 end
function UnitRace(u) if u and UNITS[u] then local x = UNITS[u]; return NAMES[x.race], FILES[x.race], x.race end return "Orc", "Orc", 2 end
function UnitExists(u) return u == "player" or UNITS[u] ~= nil end
function UnitIsPlayer(u) return u == "player" or UNITS[u] ~= nil end
function UnitIsVisible() return true end
function UnitIsUnit(a, b) return a == b end
local un = UnitName
function UnitName(u) if u and UNITS[u] then return UNITS[u].name end return un(u) end

ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
ns:ShowHub("transmog")
local view = WFOHubFrame.tmogView
check("cadre du personnage affiché", view and view._shown)
local set = view and ns.TransmogSets()[1]
check("un set est choisi", set and WFOHubFrame.tmogSel == set.id)
local nPieces = set and #set.pieces or 0

-- 1) Rangée des races : les 8 races et les Célestins de ton camp (Horde : 96) ; la tienne (Orc) sélectionnée
local rb = view.races or {}
check("9 icônes : les 8 races et les Célestins, sans « Ta cible »", #rb == 9 and rb[5].id == 2 and rb[8].id == 8 and rb[9].id == 96)
check("icône des Célestins : celle du jeu, au sexe de ton personnage", ATLAS_SET["raceicon-skyborne-male-c60"])
check("icônes des races du jeu, au sexe de ton personnage (" .. table.concat(ATLAS, ",", 1, 8) .. ")",
  ATLAS[1] == "human-male" and ATLAS[6] == "scourge-male" and ATLAS[4] == "gnome-male" and ATLAS[8] == "troll-male")
check("bouton « Autre sexe » : ta race à l'autre sexe (orc-female)", ATLAS[#ATLAS] == "orc-female" and view.sexButton ~= nil)
local function selected() local t = {} for _, b in ipairs(rb) do if b.sel._shown then t[#t + 1] = tostring(b.id) end end return table.concat(t, ",") end
check("ta race sélectionnée au départ (Orc)", selected() == "2")
check("modèle de ta race affiché, pas de scène", view.model._shown and not view.scene)

-- 2) Clic sur Tauren : scène de la cabine d'essayage, ton personnage en tauren, le set essayé dessus
local tauren
for _, b in ipairs(rb) do if b.id == 6 then tauren = b end end
LOG, ACTOR_LOG, SCENE_LOG = {}, {}, {}
tauren:GetScript("OnClick")(tauren)
local sc, ac = SCENE_LOG[1] or {}, SCENE_LOG[2] or {}
check("scène 596 de la cabine d'essayage du jeu", sc[1] == "scene" and sc[2] == 596 and sc[5] == true)
check("personnage de la scène pour la race tauren et ton sexe", ac[1] == "actor" and ac[2] == nil and ac[4] == "Tauren" and ac[5] == 2)
local mdl
for _, a in ipairs(ACTOR_LOG) do if a[1] == "model" then mdl = a end end
check("SetModelByUnit(\"player\", …, race 6) comme l'aperçu de la boutique",
  mdl and mdl[2] == "player" and mdl[3] == false and mdl[4] == true and mdl[5] == false and mdl[6] == true and mdl[7] == false and mdl[8] == 6)
local tried = 0
for _, a in ipairs(ACTOR_LOG) do if a[1] == "try" then tried = tried + 1 end end
check("set seul : déshabillé puis les " .. nPieces .. " pièces essayées sur le personnage de la scène",
  ACTOR_LOG[3] and ACTOR_LOG[3][1] == "undress" and tried == nPieces)
check("modèle de ta race caché, scène affichée", not view.model._shown and view.scene and view.scene._shown)
check("Tauren sélectionné", selected() == "6")
check("décor de la race tauren", view.bg and view.bg.race == "Tauren")
check("aucun essai sur l'ancien modèle", #LOG == 0)
-- Personnage chargé en différé : le set est reposé
ACTOR_LOG = {}
if ACTOR.loaded then ACTOR.loaded() end
tried = 0
for _, a in ipairs(ACTOR_LOG) do if a[1] == "try" then tried = tried + 1 end end
check("modèle chargé : set reposé", tried == nPieces)
-- Avec mon équipement : pas déshabillé
ACTOR_LOG = {}
view.gear:GetScript("OnClick")(view.gear)
local und = false
for _, a in ipairs(ACTOR_LOG) do if a[1] == "undress" then und = true end end
check("« Avec mon équipement » : le set par-dessus, sans déshabiller", not und and #ACTOR_LOG > 0)
view.alone:GetScript("OnClick")(view.alone)

-- 3) Infobulles
local lines = {}
GameTooltip.AddLine = function(_, t) lines[#lines + 1] = t end
tauren:GetScript("OnEnter")(tauren)
check("infobulle d'une race : son nom, le set sur ton personnage", lines[1] == "Tauren"
  and lines[2] == "Ton personnage dans cette race, avec le set." and #lines == 2)
lines = {}
rb[5]:GetScript("OnEnter")(rb[5])
check("infobulle de ta race : « Ta race »", lines[1] == "Orc" and lines[2] == "Ta race")

-- 4) Retour à ta race : l'ancien modèle, comme avant
LOG = {}
rb[5]:GetScript("OnClick")(rb[5])
check("ta race : modèle de ta race affiché, scène cachée", view.model._shown and not view.scene._shown and not view.actor)
check("ta race : personnage rechargé et set essayé dessus", LOG[1] == "unit:player" and LOG[2] == "undress")
check("décor de ta race", view.bg and view.bg.race == "Orc")

-- 5) Chacune des 8 races : SetModelByUnit avec son numéro, personnage de la scène à sa race
local allOK = true
for _, b in ipairs(rb) do
  if b.id ~= 2 then
    ACTOR_LOG, SCENE_LOG = {}, {}
    b:GetScript("OnClick")(b)
    mdl = nil
    for _, a in ipairs(ACTOR_LOG) do if a[1] == "model" then mdl = a end end
    if not (mdl and mdl[2] == "player" and mdl[8] == b.id and SCENE_LOG[2] and SCENE_LOG[2][4] == FILES[b.id] and selected() == tostring(b.id)) then
      allOK = false; print("   race " .. b.id .. " : mauvais appel")
    end
  end
end
check("les 8 autres races : chacune son numéro et sa scène", allOK)
rb[5]:GetScript("OnClick")(rb[5])

-- 7) Autre sexe : un vrai joueur proche de cette race et de l'autre sexe, sinon un message et ton sexe
local sx = view.sexButton
local function lastModel() local r; for _, a in ipairs(ACTOR_LOG) do if a[1] == "model" then r = a end end return r end
ACTOR_LOG, SCENE_LOG = {}, {}
local nC = #SCREEN
sx:GetScript("OnClick")(sx)
check("autre sexe, personne autour : message (race en fin), ton sexe, ton modèle", #SCREEN == nC + 1
  and SCREEN[#SCREEN]:find("Aucun personnage féminin de cette race près de toi", 1, true) ~= nil and SCREEN[#SCREEN]:find("(Orc)", 1, true) ~= nil
  and not view.otherSex and view.model._shown and not sx.sel._shown)
UNITS.nameplate3 = { race = 2, sex = 3, name = "Mira" }
UNITS.nameplate5 = { race = 2, sex = 2, name = "Grom" }
ACTOR_LOG, SCENE_LOG = {}, {}
sx:GetScript("OnClick")(sx)
local mdl2 = lastModel()
check("autre sexe : le joueur proche orc femme (nom affiché), sans race imposée", mdl2 and mdl2[2] == "nameplate3" and mdl2[8] == nil)
check("autre sexe : personnage de la scène orc, femme", SCENE_LOG[2] and SCENE_LOG[2][4] == "Orc" and SCENE_LOG[2][5] == 3)
local tries = 0
for _, a in ipairs(ACTOR_LOG) do if a[1] == "try" then tries = tries + 1 end end
check("autre sexe : déshabillé puis le set essayé sur ce joueur", ACTOR_LOG[3] and ACTOR_LOG[3][1] == "undress" and tries == nPieces)
check("autre sexe : bouton sélectionné, icônes des races à l'autre sexe", view.otherSex and sx.sel._shown and ATLAS[#ATLAS - 1] == "troll-female")
lines = {}
sx:GetScript("OnEnter")(sx)
check("infobulle « Autre sexe » : vrai joueur, nom du joueur affiché", lines[1] == "Autre sexe" and table.concat(lines, "\n"):find("Joueur affiché : Mira", 1, true) ~= nil)
-- Autre race avec l'autre sexe : personne → message, ta silhouette dans cette race
nC = #SCREEN
ACTOR_LOG, SCENE_LOG = {}, {}
rb[7]:GetScript("OnClick")(rb[7])
mdl2 = lastModel()
check("tauren femme absente : message (Tauren), ton personnage tauren", #SCREEN == nC + 1 and SCREEN[#SCREEN]:find("(Tauren)", 1, true) ~= nil
  and mdl2 and mdl2[2] == "player" and mdl2[8] == 6 and not view.otherSex)
UNITS.target = { race = 6, sex = 3, name = "Nala" }
ACTOR_LOG, SCENE_LOG = {}, {}
sx:GetScript("OnClick")(sx)
mdl2 = lastModel()
check("ta cible tauren femme : choisie en premier", mdl2 and mdl2[2] == "target" and SCENE_LOG[2][4] == "Tauren" and SCENE_LOG[2][5] == 3)
ACTOR_LOG, SCENE_LOG = {}, {}
sx:GetScript("OnClick")(sx)
mdl2 = lastModel()
check("autre sexe désactivé : ton personnage tauren", mdl2 and mdl2[2] == "player" and mdl2[8] == 6 and not view.otherSex)
UNITS = {}
rb[5]:GetScript("OnClick")(rb[5])

-- 6) Scène indisponible : retour à ta race, prévenu une fois
actorOK = false
local nChat = #SCREEN
rb[1]:GetScript("OnClick")(rb[1])
check("scène indisponible : ta race, modèle affiché, un message", selected() == "2" and view.model._shown and #SCREEN == nChat + 1
  and SCREEN[#SCREEN]:find("n'a pas pu s'afficher", 1, true) ~= nil)
rb[3]:GetScript("OnClick")(rb[3])
check("prévenu une seule fois", #SCREEN == nChat + 1)

if fails > 0 then print("LUA ERROR " .. fails .. " échec(s)") os.exit(1) else print("APERÇU AUTRE RACE OK") end
