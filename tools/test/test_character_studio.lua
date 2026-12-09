-- Atelier de personnage (prototype d'essai, /wfo atelier) : personnage de la scène 596 de chaque race et des deux
-- sexes sans unité (SetModelByCreatureDisplayID, numéros des tables ChrModel et CreatureDisplayInfo du client
-- Forever 1.60.1.71346), ton personnage dans une autre race (SetModelByUnit("player", …, race)), essai de ton
-- équipement (TryOn), déshabillage (Undress), test complet gardé dans la sauvegarde. Le visualiseur actuel n'est pas
-- touché : rien n'est appelé avant /wfo atelier.
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
local fails = 0
local function check(label, ok) print((ok and "OK     " or "ÉCHEC  ") .. label); if not ok then fails = fails + 1 end end

local LOG = {}
local loadedCB
local ACTOR = {
  SetModelByUnit = function(_, ...) LOG[#LOG + 1] = { "unit", ... }; return true end,
  SetModelByCreatureDisplayID = function(_, ...) LOG[#LOG + 1] = { "display", ... }; return true end,
  -- Hors de l'écran des personnages, le jeu refuse (simulé ici)
  SetPlayerModelFromGlues = function(_, ...) LOG[#LOG + 1] = { "glues", ... }; return false end,
  SetOnModelLoadedCallback = function(_, fn) loadedCB = fn end,
  IsLoaded = function() return true end,
  GetModelFileID = function() return 1234 end,
  TryOn = function(_, link) LOG[#LOG + 1] = { "try", link }; return 0 end,
  Undress = function() LOG[#LOG + 1] = { "undress" } end,
}
local SCENE_LOG = {}
MockFrame.TransitionToModelSceneID = function(_, ...) SCENE_LOG[#SCENE_LOG + 1] = { "scene", ... } end
MockFrame.GetPlayerActor = function(_, ...) SCENE_LOG[#SCENE_LOG + 1] = { "actor", ... }; return ACTOR end
CAMERA_TRANSITION_TYPE_IMMEDIATE, CAMERA_MODIFICATION_TYPE_DISCARD = 1, 1
function UnitSex() return 2 end
function GetBuildInfo() return "1.60.1", "71346", "Dec 9 2026", 16001 end
EQUIPPED[1] = "|cffa335ee|Hitem:16939::::::::60:::::|h[Heaume]|h|r"
EQUIPPED[5] = "|cffa335ee|Hitem:16942::::::::60:::::|h[Torse]|h|r"

ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
check("rien de 3D avant /wfo atelier (le visualiseur actuel n'est pas touché)", #SCENE_LOG == 0 and #LOG == 0 and not WFOCharacterStudio)

-- 1) Numéros du client : un modèle de base et un personnage sans équipement pour les 8 races et les 2 sexes
local n, distinct = 0, {}
for race = 1, 8 do
  for sex = 1, 2 do
    for _, t in ipairs({ ns.STUDIO_BASE, ns.STUDIO_BARE }) do
      local id = t[race] and t[race][sex]
      if type(id) == "number" then n = n + 1; distinct[id] = true end
    end
  end
end
local nd = 0 for _ in pairs(distinct) do nd = nd + 1 end
check("32 numéros d'affichage, tous différents (8 races × 2 sexes × base et sans équipement)", n == 32 and nd == 32)
check("Orc : base 51894 / 53762 (ChrModel 3 et 4), sans équipement 139647 / 139648",
  ns.STUDIO_BASE[2][1] == 51894 and ns.STUDIO_BASE[2][2] == 53762 and ns.STUDIO_BARE[2][1] == 139647 and ns.STUDIO_BARE[2][2] == 139648)

-- 2) /wfo atelier : fenêtre, Orc de base au sexe de ton personnage (homme ici)
SlashCmdList.WFOPTIMIZER("atelier")
local f = WFOCharacterStudio
check("/wfo atelier ouvre la fenêtre de l'atelier", f and f._shown)
check("/wfo studio aussi (commande anglaise)", (function() f:Hide(); SlashCmdList.WFOPTIMIZER("studio"); return f._shown end)())
local sc, ac = SCENE_LOG[1] or {}, SCENE_LOG[2] or {}
check("scène 596 de la cabine d'essayage", sc[1] == "scene" and sc[2] == 596 and sc[5] == true)
check("place prévue pour un orc masculin (GetPlayerActor(nil, nil, \"Orc\", 2))", ac[1] == "actor" and ac[2] == nil and ac[4] == "Orc" and ac[5] == 2)
local last = LOG[#LOG] or {}
check("modèle de base sans unité : SetModelByCreatureDisplayID(51894, false)", last[1] == "display" and last[2] == 51894 and last[3] == false)
check("aucune unité utilisée", (function() for _, l in ipairs(LOG) do if l[1] == "unit" then return false end end return true end)())
check("état affiché : modèle chargé, avec son fichier", f.status:GetText():find("modèle chargé (1234)", 1, true) ~= nil)

-- 3) Femme, Tauren, chaque façon
local function click(b) b:GetScript("OnClick")(b) end
LOG, SCENE_LOG = {}, {}
click(f.sexButtons[2])
last = LOG[#LOG] or {}
check("Femme : SetModelByCreatureDisplayID(53762) et place d'une orc (sexe 3)", last[2] == 53762 and (SCENE_LOG[2] or {})[5] == 3)
click(f.raceButtons[6])
last = LOG[#LOG] or {}
check("Tauren femme : 56316", last[1] == "display" and last[2] == 56316)
local byKey = {}
for _, b in ipairs(f.modeButtons) do byKey[b.mode] = b end
click(byKey.bare)
last = LOG[#LOG] or {}
check("Sans équipement : 139652", last[1] == "display" and last[2] == 139652 and last[3] == false)
click(byKey.basePerso)
last = LOG[#LOG] or {}
check("Base avec ton apparence : SetModelByCreatureDisplayID(56316, true)", last[1] == "display" and last[2] == 56316 and last[3] == true)
LOG, SCENE_LOG = {}, {}
click(byKey.unit)
last = LOG[#LOG] or {}
check("Ton personnage : SetModelByUnit(\"player\", …, race 6), comme le visualiseur actuel",
  last[1] == "unit" and last[2] == "player" and last[3] == false and last[4] == true and last[5] == false and last[6] == true and last[7] == false and last[8] == 6)
check("ton personnage garde ton sexe : place d'un tauren masculin", (SCENE_LOG[2] or {})[4] == "Tauren" and (SCENE_LOG[2] or {})[5] == 2)

-- 4) Essai de ton équipement (TryOn avec le lien de chaque objet porté)
LOG = {}
local nn, okN = ns.StudioTryOn(ACTOR)
local tried = {}
for _, l in ipairs(LOG) do if l[1] == "try" then tried[#tried + 1] = l[2] end end
check("tes 2 objets équipés essayés avec leur lien, 2 acceptés", nn == 2 and okN == 2 and #tried == 2 and tried[2]:find("item:16942", 1, true) ~= nil)
check("sans personnage : rien n'est essayé", (ns.StudioTryOn(false)) == 0)

-- 5) Modèle refusé par le jeu : état affiché, pas d'erreur
ACTOR.SetModelByCreatureDisplayID = function() return false end
click(byKey.bare)
check("modèle refusé : dit dans la fenêtre", f.status:GetText():find("modèle refusé par le jeu (refused)", 1, true) ~= nil and f.actor == false)
ACTOR.SetModelByCreatureDisplayID = function() error("boum") end
click(byKey.base)
check("erreur du jeu retenue (pcall) : dit dans la fenêtre", f.status:GetText():find("(error)", 1, true) ~= nil)
ACTOR.SetModelByCreatureDisplayID = function(_, ...) LOG[#LOG + 1] = { "display", ... }; return true end

-- 6) Test complet : 8 races (ton personnage), 8 races × 2 sexes × 3 façons sans unité, écran des personnages ;
-- résultats gardés dans la sauvegarde
CHAT = {}
ns.db.studioProbe = nil
ns.StudioRunAll()
for _ = 1, 40 do RunTimers() end
local probe = ns.db.studioProbe
check("test complet lancé et terminé", probe ~= nil and probe.build == "71346")
local rows = probe and probe.rows or {}
check("57 essais : 8 « ton personnage », 48 sans unité, 1 écran des personnages", #rows == 57)
local units, displays, glues, loaded = 0, 0, 0, 0
for _, r in ipairs(rows) do
  if r.mode == "unit" then units = units + 1 elseif r.mode == "glues" then glues = glues + 1 else displays = displays + 1 end
  if r.loaded then loaded = loaded + 1 end
end
check("répartition 8 / 48 / 1", units == 8 and displays == 48 and glues == 1)
local g = rows[57] or {}
check("écran des personnages refusé en jeu : noté (refused), sans essai", g.mode == "glues" and g.set == false and g.why == "refused" and g.tryN == nil)
check("chaque modèle chargé : fichier et essais notés", loaded == 56 and rows[2].file == 1234 and rows[2].tryN == 2 and rows[2].tryOK == 2 and rows[2].undress == true)
local said = table.concat(CHAT, "\n")
check("bilan dans la discussion : 56/57 modèles, objets 112/112, /reload", said:find("Modèles chargés : 56/57. Objets acceptés : 112/112.", 1, true) ~= nil and said:find("/reload", 1, true) ~= nil)

-- 7) Anglais : textes de l'atelier traduits
WFO_DB = { lang = "en" }
ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
check("titre traduit", ns.Tr("Atelier de personnage (essai)") == "Character studio (test)")
check("bilan traduit", ns.Tr("Modèles chargés : %d/%d. Objets acceptés : %d/%d.") == "Models loaded: %d/%d. Items accepted: %d/%d.")

if fails > 0 then error(fails .. " échec(s)") end
