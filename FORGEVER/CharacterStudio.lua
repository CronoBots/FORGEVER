-- Atelier de personnage, prototype d'essai (/wfo atelier) : un personnage 3D de chaque race et des deux sexes, sans
-- unité du jeu. Tout se passe dans une scène 3D de cette fenêtre : ton personnage n'est jamais modifié, et le
-- visualiseur actuel (Transmogrification, vitrine de la guilde) reste tel quel.
--
-- Ce que dit le code de l'interface de Forever 1.60.1 (Gethe/wow-ui-source, branche forever ; même texte dans
-- reckhou/WoWBlzCode, dossier Forever) :
-- - ModelScene:GetPlayerActor(nom, forme, race, sexe) (Blizzard_SharedXML/ModelSceneMixin.lua) choisit seulement
--   le personnage de la scène par son étiquette (« orc-female », puis « orc », puis « player ») : il porte la place,
--   l'angle et l'échelle prévus pour cette race (ApplyFromModelSceneActorInfo), sans aucun modèle.
-- - Modèle d'un personnage de scène (FrameAPIModelSceneFrameActorBaseDocumentation.lua) : SetModelByUnit (une vraie
--   unité, ici toi, avec customRaceID pour la race), SetPlayerModelFromGlues (écran des personnages),
--   SetModelByCreatureDisplayID(numéro, useActivePlayerCustomizations), SetModelByFileID / SetModelByPath (fichier
--   brut). Habillage : TryOn, Undress (FrameAPIModelSceneFrameActorDocumentation.lua).
-- - Numéros d'affichage du client Forever 1.60.1.71346 (tables du jeu, wago.tools, produit « wowf ») :
--   ChrRaceXChrModel + ChrModel.DisplayID = modèle de base de chaque race et sexe ; CreatureDisplayInfo dont
--   l'apparence (CreatureDisplayInfoExtra) n'a aucun objet (NPCModelItemSlotDisplayInfo) = un personnage sans
--   équipement par race et sexe (série 139629-139654).
-- L'essai dit en jeu ce que le moteur accepte vraiment : modèle chargé, objets essayés, déshabillage.
local ADDON, ns = ...

local SCENE = 596 -- cabine d'essayage de Forever (DressUpFrames.lua : DRESS_UP_FRAME_MODEL_SCENE_ID)
-- [race] = { homme, femme } ; races 1 à 8 de Forever (ChrRaces)
ns.STUDIO_BASE = {
  { 57899, 56658 }, { 51894, 53762 }, { 49242, 53768 }, { 54918, 54439 },
  { 54041, 56327 }, { 55077, 56316 }, { 51877, 53291 }, { 59071, 59223 },
}
ns.STUDIO_BARE = {
  { 139629, 139630 }, { 139647, 139648 }, { 139632, 139633 }, { 139636, 139638 },
  { 139649, 139650 }, { 139651, 139652 }, { 139639, 139642 }, { 139653, 139654 },
}
-- Façons de donner un modèle au personnage de la scène (glues : écran des personnages, essayé par le test complet)
ns.STUDIO_MODES = {
  { key = "unit", label = "Ton personnage (autre race)" },
  { key = "base", label = "Modèle de base" },
  { key = "basePerso", label = "Base avec ton apparence" },
  { key = "bare", label = "Sans équipement" },
}
local RACE_FILES = { "Human", "Orc", "Dwarf", "NightElf", "Scourge", "Tauren", "Gnome", "Troll" }

local function raceName(id)
  local ok, info = false, nil
  if C_CreatureInfo and C_CreatureInfo.GetRaceInfo then ok, info = pcall(C_CreatureInfo.GetRaceInfo, id) end
  return (ok and type(info) == "table" and info.raceName) or RACE_FILES[id]
end
local function playerSex() -- 1 homme, 2 femme (UnitSex : 2 homme, 3 femme)
  return (UnitSex and UnitSex("player") == 3) and 2 or 1
end

-- Personnage de la scène pour cette race (1 à 8), ce sexe (1 homme, 2 femme) et cette façon ; onLoaded(actor) quand
-- le jeu a fini de le charger. Rend le personnage, ou nil et la raison (scene, actor, error, refused).
function ns.StudioShow(ms, raceID, sex, mode, onLoaded)
  if not (ms and RACE_FILES[raceID]) then return nil, "actor" end
  pcall(ms.ClearScene, ms); pcall(ms.ReleaseAllActors, ms)
  if not pcall(ms.TransitionToModelSceneID, ms, SCENE, CAMERA_TRANSITION_TYPE_IMMEDIATE, CAMERA_MODIFICATION_TYPE_DISCARD, true) then
    return nil, "scene"
  end
  -- Ton personnage garde ton sexe : la place prévue est celle de ton sexe
  local frameSex = (mode == "unit" or mode == "glues") and playerSex() or sex
  local okA, actor = pcall(ms.GetPlayerActor, ms, nil, nil, RACE_FILES[raceID], frameSex == 1 and 2 or 3)
  if not okA or type(actor) ~= "table" then return nil, "actor" end
  if onLoaded and actor.SetOnModelLoadedCallback then
    pcall(actor.SetOnModelLoadedCallback, actor, function() onLoaded(actor) end)
  end
  local ok, res
  if mode == "unit" then
    ok, res = pcall(actor.SetModelByUnit, actor, "player", false, true, false, true, false, raceID)
  elseif mode == "glues" then
    ok, res = pcall(actor.SetPlayerModelFromGlues, actor, nil, false, true, false, true, raceID)
  else
    local id = (mode == "bare" and ns.STUDIO_BARE or ns.STUDIO_BASE)[raceID][sex]
    ok, res = pcall(actor.SetModelByCreatureDisplayID, actor, id, mode == "basePerso")
  end
  if not ok then return nil, "error" end
  if res == false then return nil, "refused" end
  return actor
end

-- Essaie tes objets équipés sur le personnage de la scène : nombre d'objets, nombre acceptés (résultat 0 ou rien),
-- résultats bruts (Enum.ItemTryOnReason ; 3 = données pas encore reçues)
function ns.StudioTryOn(actor)
  local n, okN, codes = 0, 0, {}
  if not (actor and GetInventoryItemLink) then return n, okN, codes end
  for slot = 1, 19 do
    local link = GetInventoryItemLink("player", slot)
    if link then
      n = n + 1
      local ok, res = pcall(actor.TryOn, actor, link)
      local code = ok and (res or 0) or "erreur"
      codes[#codes + 1] = code
      if code == 0 then okN = okN + 1 end
    end
  end
  return n, okN, codes
end

-- Fenêtre d'essai
local studio
local function button(parent, label, w, onClick)
  local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
  b:SetSize(w, 20); b:SetText(ns.Tr(label)); b:SetScript("OnClick", onClick)
  if ns.Theme and ns.Theme.button then ns.Theme.button(b) end
  return b
end

local function refresh()
  local f = studio
  for id, b in ipairs(f.raceButtons) do if id == f.race then b:LockHighlight() else b:UnlockHighlight() end end
  for s, b in ipairs(f.sexButtons) do if s == f.sex then b:LockHighlight() else b:UnlockHighlight() end end
  for _, b in ipairs(f.modeButtons) do if b.mode == f.mode then b:LockHighlight() else b:UnlockHighlight() end end
  local label
  for _, m in ipairs(ns.STUDIO_MODES) do if m.key == f.mode then label = m.label end end
  local sexText = f.mode == "unit" and ns.Tr("ton sexe") or ns.Tr(f.sex == 1 and "Homme" or "Femme")
  local head = raceName(f.race) .. " · " .. sexText .. " · " .. ns.Tr(label or "")
  f.status:SetText(head .. " : " .. ns.Tr("modèle en chargement…"))
  local function loaded(a)
    local ok, file = pcall(a.GetModelFileID, a)
    f.status:SetText(head .. " : " .. ns.Tr("modèle chargé") .. " (" .. tostring(ok and file or "?") .. ")")
  end
  local actor, why = ns.StudioShow(f.scene, f.race, f.sex, f.mode, function(a) if f.actor == a then loaded(a) end end)
  f.actor = actor or false
  if not actor then f.status:SetText(head .. " : " .. ns.Tr("modèle refusé par le jeu") .. " (" .. tostring(why) .. ")"); return end
  -- Déjà chargé (modèle en mémoire) : le rappel a pu passer avant
  local okL, isLoaded = pcall(actor.IsLoaded, actor)
  if okL and isLoaded then loaded(actor) end
end

-- Test complet : chaque race, chaque sexe, chaque façon, plus l'écran des personnages ; résultats gardés dans la
-- sauvegarde (WFO_DB.studioProbe) pour l'analyse
local function runAll()
  local f = studio
  if f.running then return end
  local list = {}
  for race = 1, 8 do
    list[#list + 1] = { race, playerSex(), "unit" }
    for sex = 1, 2 do
      for _, mode in ipairs({ "base", "basePerso", "bare" }) do list[#list + 1] = { race, sex, mode } end
    end
  end
  list[#list + 1] = { 1, playerSex(), "glues" }
  local rows, i = {}, 0
  f.running = true
  local function finish()
    f.running = false
    local loaded, tried, accepted = 0, 0, 0
    for _, r in ipairs(rows) do
      if r.loaded then loaded = loaded + 1 end
      tried, accepted = tried + (r.tryN or 0), accepted + (r.tryOK or 0)
    end
    if ns.db then
      ns.db.studioProbe = { at = time and time() or 0, build = GetBuildInfo and select(2, GetBuildInfo()) or nil, rows = rows }
    end
    ns.Print("Test de l'atelier terminé.")
    ns.Print(string.format(ns.Tr("Modèles chargés : %d/%d. Objets acceptés : %d/%d."), loaded, #rows, accepted, tried))
    ns.Print("Résultats gardés : fais /reload pour me les transmettre.")
    refresh()
  end
  local function step()
    i = i + 1
    local c = list[i]
    if not c or not f:IsShown() then return finish() end
    local r = { race = c[1], sex = c[2], mode = c[3] }
    rows[#rows + 1] = r
    f.status:SetText(string.format(ns.Tr("Test %d/%d…"), i, #list))
    local actor, why = ns.StudioShow(f.scene, c[1], c[2], c[3])
    f.actor = actor or false
    r.set, r.why = actor and true or false, why
    if not actor then return C_Timer.After(0.2, step) end
    -- Chargé : le jeu le dit (IsLoaded), au plus 3 secondes d'attente
    local waited = 0
    local function check()
      local okL, isLoaded = pcall(actor.IsLoaded, actor)
      if (okL and isLoaded) or waited >= 3 then
        r.loaded = okL and isLoaded or false
        local okF, file = pcall(actor.GetModelFileID, actor)
        r.file = okF and file or nil
        r.tryN, r.tryOK, r.codes = ns.StudioTryOn(actor)
        r.undress = pcall(actor.Undress, actor)
        return C_Timer.After(0.3, step)
      end
      waited = waited + 0.2
      C_Timer.After(0.2, check)
    end
    check()
  end
  step()
end

ns.StudioRunAll = function() if studio then runAll() end end

function ns:ShowCharacterStudio()
  if not studio then
    local f = CreateFrame("Frame", "WFOCharacterStudio", UIParent, "BasicFrameTemplateWithInset")
    studio = f
    f:SetSize(560, 520); f:SetPoint("CENTER"); f:SetFrameStrata("DIALOG")
    f:SetMovable(true); f:EnableMouse(true); f:RegisterForDrag("LeftButton"); f:SetClampedToScreen(true)
    f:SetScript("OnDragStart", f.StartMoving); f:SetScript("OnDragStop", f.StopMovingOrSizing)
    tinsert(UISpecialFrames, "WFOCharacterStudio")
    local t = f.TitleText or f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    if not f.TitleText then t:SetPoint("TOP", 0, -5) end
    t:SetText(ns.Tr("Atelier de personnage (essai)"))
    if ns.Theme and ns.Theme.window then ns.Theme.window(f, t) end -- (style Battle.net)
    f.race, f.sex, f.mode, f.actor, f.running = 2, playerSex(), "base", false, false
    -- Colonne de gauche : race, sexe, façon, actions
    local y = -32
    f.raceButtons = {}
    for id = 1, 8 do
      local b = button(f, raceName(id), 150, function() f.race = id; refresh() end)
      b:SetPoint("TOPLEFT", 14, y); y = y - 22
      f.raceButtons[id] = b
    end
    y = y - 8
    f.sexButtons = {}
    for s, label in ipairs({ "Homme", "Femme" }) do
      local b = button(f, label, 74, function() f.sex = s; refresh() end)
      b:SetPoint("TOPLEFT", 14 + (s - 1) * 76, y)
      f.sexButtons[s] = b
    end
    y = y - 30
    f.modeButtons = {}
    for _, m in ipairs(ns.STUDIO_MODES) do
      local b = button(f, m.label, 150, function() f.mode = m.key; refresh() end)
      b.mode = m.key
      b:SetPoint("TOPLEFT", 14, y); y = y - 22
      f.modeButtons[#f.modeButtons + 1] = b
    end
    y = y - 8
    local tryB = button(f, "Essayer ton équipement", 150, function()
      local n, okN, codes = ns.StudioTryOn(f.actor)
      ns.Print(string.format(ns.Tr("Objets acceptés : %d/%d (codes : %s)."), okN, n, table.concat(codes, ", ")))
    end)
    tryB:SetPoint("TOPLEFT", 14, y); y = y - 22
    local undressB = button(f, "Déshabiller", 150, function()
      local ok = f.actor and pcall(f.actor.Undress, f.actor)
      ns.Print(ns.Tr(ok and "Déshabillage accepté." or "Déshabillage refusé."))
    end)
    undressB:SetPoint("TOPLEFT", 14, y); y = y - 30
    local allB = button(f, "Test complet", 150, runAll)
    allB:SetPoint("TOPLEFT", 14, y)
    -- Scène : glisser pour tourner, molette pour zoomer (caméra de la cabine d'essayage)
    f.scene = ns.NewModelScene and ns.NewModelScene(f) or CreateFrame("ModelScene", nil, f, "ModelSceneMixinTemplate")
    f.scene:SetPoint("TOPLEFT", 176, -30); f.scene:SetPoint("BOTTOMRIGHT", -12, 34)
    f.status = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.status:SetPoint("BOTTOMLEFT", 14, 12); f.status:SetPoint("BOTTOMRIGHT", -12, 12); f.status:SetJustifyH("LEFT")
  end
  studio:Show()
  refresh()
end
