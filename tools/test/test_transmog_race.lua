-- Transmogrification : aperçu du set dans une autre race, ou sur ta cible (autre race et autre sexe).
-- Comme la cabine d'essayage de Forever (interface de Blizzard pour Forever, DressUpFrames.lua : scène 596) et
-- l'aperçu de changement de race de la boutique (SetModelByUnit("player", …, customRaceID)) ; ta propre race garde
-- l'ancien modèle (DressUpModel), inchangé. Le jeu ne change pas le sexe de ton personnage : « Ta cible » le permet.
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
local NAMES = { "Humain", "Orc", "Nain", "Elfe de la nuit", "Mort-vivant", "Tauren", "Gnome", "Troll" }
local FILES = { "Human", "Orc", "Dwarf", "NightElf", "Scourge", "Tauren", "Gnome", "Troll" }
C_CreatureInfo = { GetRaceInfo = function(id) return { raceName = NAMES[id], clientFileString = FILES[id], raceID = id } end }
local ATLAS = {}
function GetRaceAtlas(race, gender) ATLAS[#ATLAS + 1] = race .. "-" .. gender; return "raceicon-" .. race .. "-" .. gender end
function UnitSex(u) return u == "target" and 3 or 2 end
local TARGET = false
function UnitIsPlayer(u) return u == "target" and TARGET end
local ur = UnitRace
function UnitRace(u) if u == "target" then return "Elfe de la nuit", "NightElf", 4 end return "Orc", "Orc", 2 end

ns = LoadAddon("WowForeverOptimizer")
FireEvent("ADDON_LOADED", "WowForeverOptimizer"); FireEvent("PLAYER_LOGIN"); RunTimers()
ns:ShowHub("transmog")
local view = WFOHubFrame.tmogView
check("cadre du personnage affiché", view and view._shown)
local set = view and ns.TransmogSets()[1]
check("un set est choisi", set and WFOHubFrame.tmogSel == set.id)
local nPieces = set and #set.pieces or 0

-- 1) Rangée des races : 8 races puis ta cible ; la tienne (Orc) sélectionnée
local rb = view.races or {}
check("9 icônes : les 8 races puis « Ta cible »", #rb == 9 and rb[9].id == "target" and rb[5].id == 2)
check("icônes des races du jeu, au sexe de ton personnage (" .. table.concat(ATLAS, ",") .. ")",
  #ATLAS == 8 and ATLAS[1] == "human-male" and ATLAS[6] == "scourge-male" and ATLAS[4] == "gnome-male")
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
check("infobulle d'une race : son nom, le set sur ton personnage, même sexe", lines[1] == "Tauren"
  and table.concat(lines, "\n"):find("Ton personnage dans cette race", 1, true) ~= nil
  and table.concat(lines, "\n"):find("Même sexe", 1, true) ~= nil)
lines = {}
rb[5]:GetScript("OnEnter")(rb[5])
check("infobulle de ta race : « Ta race »", lines[1] == "Orc" and lines[2] == "Ta race")

-- 4) Retour à ta race : l'ancien modèle, comme avant
LOG = {}
rb[5]:GetScript("OnClick")(rb[5])
check("ta race : modèle de ta race affiché, scène cachée", view.model._shown and not view.scene._shown and not view.actor)
check("ta race : personnage rechargé et set essayé dessus", LOG[1] == "unit:player" and LOG[2] == "undress")
check("décor de ta race", view.bg and view.bg.race == "Orc")

-- 5) Ta cible : sans joueur ciblé, un message et rien ne change ; avec un joueur, sa race et son sexe
local tgt = rb[9]
local nChat = #CHAT
tgt:GetScript("OnClick")(tgt)
check("cible sans joueur : message, rien ne change", #CHAT == nChat + 1 and CHAT[#CHAT]:find("Cible d'abord un joueur", 1, true) ~= nil and selected() == "2")
TARGET = true
ACTOR_LOG, SCENE_LOG = {}, {}
tgt:GetScript("OnClick")(tgt)
mdl = nil
for _, a in ipairs(ACTOR_LOG) do if a[1] == "model" then mdl = a end end
check("cible : le set sur le joueur ciblé (SetModelByUnit(\"target\"), sans race imposée)", mdl and mdl[2] == "target" and mdl[8] == nil)
check("cible : personnage de la scène à sa race et son sexe (elfe de la nuit, femme)", SCENE_LOG[2] and SCENE_LOG[2][4] == "NightElf" and SCENE_LOG[2][5] == 3)
check("« Ta cible » sélectionnée", selected() == "target")

-- 6) Scène indisponible : retour à ta race, prévenu une fois
actorOK = false
nChat = #CHAT
rb[1]:GetScript("OnClick")(rb[1])
check("scène indisponible : ta race, modèle affiché, un message", selected() == "2" and view.model._shown and #CHAT == nChat + 1
  and CHAT[#CHAT]:find("n'a pas pu s'afficher", 1, true) ~= nil)
rb[3]:GetScript("OnClick")(rb[3])
check("prévenu une seule fois", #CHAT == nChat + 1)

if fails > 0 then print("LUA ERROR " .. fails .. " échec(s)") os.exit(1) else print("APERÇU AUTRE RACE OK") end
