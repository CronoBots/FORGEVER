local ADDON, ns = ...

-- Confort, « Alertes et suivis » : techniques de familier à apprendre autour de toi (chasseur), et lignes vers les
-- rappels que l'addon avait déjà (Options.lua). Comportement étudié dans OneForAll (GPL-3), écrit pour FORGEVER.
-- Bêtes, rangs et sorts : ConfortFamilierData.lua.

local function notHunter() return not ns:IsHunter() end
ns.ConfortDefine("alertes", "Chasseur", {
  { key = "petTeach", label = "Bêtes qui enseignent une technique", desc = "Te prévient quand une bête proche connaît un rang que ton familier peut apprendre.", def = false, hide = notHunter },
  { key = "petTeachLower", parent = "petTeach", label = "Tous les rangs qui te manquent", desc = "Aussi ceux en dessous de ton meilleur rang, et les techniques peu utiles.", def = false, ofa = "petAlertLower", hide = notHunter },
  { key = "petAlert", opt = "petAlert", label = "Rappel pour nourrir le familier", desc = "Une petite carte quand il a faim : un clic le nourrit avec ce que tu as dans tes sacs.", hide = notHunter },
})
ns.ConfortDefine("alertes", "Sorts et métiers", {
  { key = "cdAlert", opt = "cdAlert", label = "Annonce des temps de recharge", desc = "Un message quand l'arcanite, l'étoffe lunaire ou le tamis à sel est prêt, aussi sur tes autres personnages." },
  { key = "trainerAlert", opt = "trainerAlert", label = "Rappel des sorts à apprendre", desc = "En gagnant un niveau, la liste de ce que ton maître peut t'enseigner." },
  { key = "trainAll", label = "Bouton « Tout apprendre »", desc = "Chez un maître de classe ou de métier : tout ce que tu peux apprendre d'un coup, après avoir vu le prix.", def = false },
})
-- Fenêtre du donjon (DungeonWindow.lua) : sa taille, son opacité, verrouillée ou non ; ce que montre la ligne de la course
local function look() if ns.DungeonWindowLook then ns.DungeonWindowLook() end end
local function foot() if ns.RefreshDungeonWindow then ns:RefreshDungeonWindow() end end
-- Tailles proposées (125 : gardée pour ceux qui l'avaient choisie) ; un réglage repris de OneForAll va à la plus proche
local SCALES = { 60, 70, 80, 90, 100, 110, 120, 125, 130, 140, 150, 160, 170, 180, 190, 200 }
local scaleOpts = {}
for _, v in ipairs(SCALES) do scaleOpts[#scaleOpts + 1] = { v, v .. " %" } end
local function nearest(list, v)
  if not ns.isNum(v) then return nil end
  local best
  for _, x in ipairs(list) do if not best or math.abs(x - v) < math.abs(best - v) then best = x end end
  return best
end
ns.DW_SCALES = SCALES
local BOSS_MAX = { 3, 5, 8, 10, 15, 20 }
-- Réglage « caché » de OneForAll (hideTime…) : ici, « montré »
local function shownInOfa(v) if v == nil then return nil end return not v end
local function bossMaxOpts() local o = { { 0, "Tous" } }; for _, v in ipairs(BOSS_MAX) do o[#o + 1] = { v, tostring(v) } end return o end
ns.ConfortDefine("donjons", "Dans l'instance", {
  { key = "dungeonWindow", opt = "dungeonWindow", label = "Ouvrir la fenêtre du donjon en entrant", desc = "Une petite fenêtre avec les boss et le butin qui t'améliore." },
  { key = "dwLock", parent = "dungeonWindow", label = "Fenêtre du donjon verrouillée", desc = "Elle ne bouge plus quand tu la glisses, et sa taille non plus.", def = false, changed = look, ofa = "runTracker.locked" },
  { key = "dwScale", parent = "dungeonWindow", kind = "choice", label = "Taille de la fenêtre du donjon", desc = "Aussi en tirant son coin en bas à droite.", def = 100, changed = look,
    options = scaleOpts, ofa = "runTracker.scale", fromOfa = function(v) return ns.isNum(v) and nearest(SCALES, v * 100) or nil end },
  { key = "dwAlpha", parent = "dungeonWindow", kind = "choice", label = "Opacité de la fenêtre du donjon", def = 100, changed = look,
    options = { { 100, "100 %" }, { 90, "90 %" }, { 80, "80 %" }, { 70, "70 %" }, { 60, "60 %" } } },
  { key = "dwPicture", parent = "dungeonWindow", label = "Image du donjon en fond", desc = "Son illustration, assombrie, derrière le titre et le temps.", def = false, changed = foot,
    ofa = "runTracker.picture", ofaDef = true },
  { key = "dwBossList", parent = "dungeonWindow", label = "Boss en liste", desc = "Une ligne par boss avec son nom et l'heure où il est tombé, au lieu des portraits.", def = false, changed = foot,
    ofa = "runTracker.grid", fromOfa = function(v) if v == nil then return nil end return v == false end },
  { key = "dwBossPerRow", parent = "dungeonWindow", kind = "choice", label = "Portraits des boss par rangée", desc = "Moins par rangée : des portraits plus grands.", def = 9, changed = foot,
    options = { { 4, "4" }, { 5, "5" }, { 6, "6" }, { 7, "7" }, { 8, "8" }, { 9, "9" } }, ofa = "runTracker.gridPer", fromOfa = function(v) return ns.isNum(v) and nearest({ 4, 5, 6, 7, 8, 9 }, v) or nil end },
  { key = "dwBossMax", parent = "dungeonWindow", kind = "choice", label = "Boss montrés", desc = "Ceux qui restent d'abord ; les autres derrière un « + ».", def = 0, changed = foot,
    options = bossMaxOpts(), ofa = "runTracker.maxVisible", fromOfa = function(v) return ns.isNum(v) and nearest(BOSS_MAX, v) or nil end },
  { key = "dwAllQuests", parent = "dungeonWindow", label = "Toutes les quêtes du donjon", desc = "Pas seulement celles de ton journal ou qui t'améliorent, avec le compte de celles prises ou rendues.", def = false, changed = foot,
    ofa = "runTracker.questsFolded", fromOfa = function(v) if v == nil then return nil end return v == false end },
  { key = "dungeonRun", parent = "dungeonWindow", label = "Temps, expérience et or du donjon", desc = "En haut de la fenêtre du donjon. Survole la ligne pour voir ton record, clique pour tes derniers donjons, clic droit pour une nouvelle course.", def = true, ofa = "runTracker",
    more = { { key = "dungeonRuns", kind = "action", button = "Historique…", run = function() ns:ShowDungeonRuns() end } } },
  { key = "runTime", parent = "dungeonRun", label = "Le temps", def = true, changed = foot, ofa = "runTracker.hideTime", fromOfa = shownInOfa },
  { key = "runDelta", parent = "runTime", label = "Écart avec ton record", desc = "En direct pendant la course : en vert ton avance, en rouge ton retard.", def = true, changed = foot },
  { key = "runStart", parent = "runTime", kind = "choice", label = "Le temps part", desc = "Pour la prochaine course. Chaque façon de compter a son record.", def = "entry", changed = foot,
    options = { { "entry", "En entrant" }, { "kill", "Au premier ennemi vaincu" }, { "boss", "Au premier boss" } } },
  { key = "runXP", parent = "dungeonRun", label = "L'expérience gagnée", def = true, changed = foot, ofa = "runTracker.hideXP", fromOfa = shownInOfa },
  { key = "runGold", parent = "dungeonRun", label = "L'or et le butin", def = true, changed = foot, ofa = "runTracker.hideGold", fromOfa = shownInOfa },
  { key = "wfoDungeon", label = "Dans un donjon, /wfo ouvre sa fiche", desc = "La commande /wfo et la touche de FORGEVER ouvrent directement la fiche du donjon où tu es : boss, butin et quêtes.", def = false },
  { key = "bossAlert", opt = "bossAlert", label = "Alerte avant un boss", desc = "Un bandeau et un son en ciblant un boss qui peut te donner une amélioration." },
})

local function str(v) return ns.isStr(v) and v ~= "" and v or nil end
local function num(v) return ns.isNum(v) and v or nil end
local function now() return GetTime and GetTime() or 0 end

---------------------------------------------------------------------------
-- Familles de tes familiers (l'actif et ceux de l'écurie), gardées par personnage
---------------------------------------------------------------------------
-- Le jeu donne la famille dans sa langue : retrouvée par son nom français ou anglais
local FAMILY = {}
for en, fr in pairs({ Bat = "Chauve-souris", Bear = "Ours", ["Bird of Prey"] = "Oiseau de proie", Boar = "Sanglier", ["Carrion Bird"] = "Charognard",
  Cat = "Félin", ["Core Hound"] = "Chien du Magma", Crab = "Crabe", Crocolisk = "Crocilisque", Fox = "Renard", Gorilla = "Gorille", Hyena = "Hyène",
  Raptor = "Raptor", Scorpid = "Scorpide", Spider = "Araignée", Tallstrider = "Haut-trotteur", Turtle = "Tortue", ["Wind Serpent"] = "Serpent des vents", Wolf = "Loup" }) do
  FAMILY[ns.Fold(fr)], FAMILY[ns.Fold(en)] = en, en
end
local function family(name) return str(name) and FAMILY[ns.Fold(name)] or nil end
local function stable()
  local c, S, found = ns.ConfortChar(), C_StableInfo, {}
  for _, f in ipairs({ S and S.GetActivePetList or false, S and S.GetStabledPetList or false }) do
    local ok, list = pcall(f or function() end)
    for _, p in pairs(ok and type(list) == "table" and list or {}) do
      local k = type(p) == "table" and family(p.familyName)
      if k then found[k] = str(p.name) or p.familyName end
    end
  end
  if next(found) then c.petFamilies = found end -- (écurie illisible loin de son maître : la dernière lue reste)
end
local myFamilies
function ns.PetFamiliesOwned() return myFamilies() end
function myFamilies()
  local out = {}
  for k, n in pairs(ns.ConfortChar().petFamilies or {}) do out[k] = n end
  if UnitExists("pet") and UnitCreatureFamily then
    local fam = UnitCreatureFamily("pet")
    local k = family(fam)
    if k then out[k] = str((UnitName("pet"))) or fam end
  end
  return out
end

---------------------------------------------------------------------------
-- Ce que le chasseur et son familier connaissent
---------------------------------------------------------------------------
local ABILITY = {} -- [n] = { key, icon, all, fams = {}, spells = { sort de chaque rang } }
local function ability(n)
  local a, d = ABILITY[n], ns.PET_TEACH and ns.PET_TEACH[n]
  if a or not d then return a end
  a = { key = d[1], icon = "Interface\\Icons\\" .. d[2], all = d[3] == "*", fams = {}, spells = {} }
  for f in d[3]:gmatch("[^,]+") do a.fams[f] = true end
  for id in d[4]:gmatch("%d+") do a.spells[#a.spells + 1] = tonumber(id) end
  ABILITY[n] = a
  return a
end
local function learned()
  local c = ns.ConfortChar()
  c.petLearned = c.petLearned or {}
  return c.petLearned
end
local function knows(a, rank)
  local id = a.spells[rank]
  return id and (learned()[id] or ns.TrainerKnown(id)) and true or false
end
local function bestRank(a)
  for r = #a.spells, 1, -1 do if knows(a, r) then return r end end
  return 0
end
-- Page Persos › Familiers : un rang connu (appris, vu chez le maître, ou marqué à la main), marquer un rang soi-même
function ns.PetSpellKnown(id) return id and (learned()[id] or ns.TrainerKnown(id)) and true or false end
function ns.PetMarkSpell(id, on) if id then learned()[id] = on and true or nil end end
-- Techniques sans alerte (choisies sur la page Familiers) : Dérobade au départ, presque personne ne l'entraîne
function ns.PetAlertIgnored(key)
  local db = ns.db
  if not db then return key == "Cower" end
  if not db.petAlertIgnore then db.petAlertIgnore = { Cower = true } end
  return db.petAlertIgnore[key] and true or false
end
function ns.SetPetAlertIgnored(key, on)
  if not ns.db then return end
  ns.PetAlertIgnored(key)
  ns.db.petAlertIgnore[key] = on and true or nil
end
-- Rang que le familier actif utilise déjà : il te l'apprendra tout seul
local function petRank(name)
  local B = C_SpellBook
  if not (B and B.HasPetSpells and B.GetSpellBookItemInfo) then return 0 end
  local ok, n = pcall(B.HasPetSpells)
  local bank = Enum and Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Pet or 1
  for i = 1, ok and num(n) or 0 do
    local ok2, it = pcall(B.GetSpellBookItemInfo, i, bank)
    if ok2 and type(it) == "table" and str(it.name) == name then return tonumber((str(it.subName) or ""):match("%d+")) or 1 end
  end
  return 0
end

---------------------------------------------------------------------------
-- Alerte : une petite carte, dix secondes
---------------------------------------------------------------------------
local card, hideTurn = nil, 0
local pausedUntil = 0
local function newCard()
  local T = ns.Theme
  local c = CreateFrame("Button", "FORGEVERPetTeach", UIParent)
  c:SetSize(330, 52); c:SetFrameStrata("MEDIUM"); c:SetClampedToScreen(true); c:SetMovable(true)
  local p = ns.db.petTeachPos
  if p then c:SetPoint(p.p, UIParent, p.rp, p.x, p.y) else c:SetPoint("TOP", UIParent, "TOP", 0, -110) end
  T.shadow(c); c.box = T.box(c, "BACKGROUND", 8)
  c.icon = c:CreateTexture(nil, "ARTWORK"); c.icon:SetSize(34, 34); c.icon:SetPoint("LEFT", 9, 0); c.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  local function fs(kind, size)
    local t = ns.TrFS(c:CreateFontString(nil, "OVERLAY", "GameFontHighlight"))
    T.font(t, kind, size); t:SetJustifyH("LEFT"); t:SetWordWrap(false); t:SetPoint("RIGHT", -10, 0)
    return t
  end
  c.title = fs("bold", 13); c.title:SetPoint("TOPLEFT", c.icon, "TOPRIGHT", 10, -2)
  c.sub = fs("regular", 11); c.sub:SetPoint("TOPLEFT", c.title, "BOTTOMLEFT", 0, -4)
  c:RegisterForClicks("LeftButtonUp", "RightButtonUp"); c:RegisterForDrag("LeftButton")
  c:SetScript("OnDragStart", c.StartMoving)
  c:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    local pt, _, rp, x, y = self:GetPoint()
    if str(pt) and num(x) and num(y) then ns.db.petTeachPos = { p = pt, rp = str(rp) or pt, x = x, y = y } end
  end)
  c:SetScript("OnClick", function(self, btn)
    if btn == "RightButton" then
      pausedUntil = now() + 900
      ns.Notice("Techniques de familier : plus d'alerte pendant 15 minutes.")
    end
    self:Hide()
  end)
  c:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
    ns.TrAdd(GameTooltip, "Clic : fermer · Clic droit : pause de 15 minutes · Glisser : déplacer", 0.75, 0.75, 0.75, true)
    GameTooltip:Show()
  end)
  c:SetScript("OnLeave", function() GameTooltip:Hide() end)
  return c
end
local function showCard(title, sub, icon)
  card = card or newCard()
  local s, a = ns.Theme.skin(), ns.Theme.accent()
  card.box:SetColors(s.bg, a, 0.95); card.title:SetTextColor(a[1], a[2], a[3]); card.sub:SetTextColor(s.text[1], s.text[2], s.text[3])
  card.icon:SetTexture(icon); card.title:SetText(title); card.sub:SetText(sub)
  card:Show()
  if PlaySound and SOUNDKIT and SOUNDKIT.IG_QUEST_LOG_OPEN then pcall(PlaySound, SOUNDKIT.IG_QUEST_LOG_OPEN) end
  hideTurn = hideTurn + 1
  local mine = hideTurn
  C_Timer.After(10, function() if mine == hideTurn then card:Hide() end end)
end
ns._PetTeachCard = function() return card end -- (tests)

-- Quête d'apprivoisement du niveau 10 : avec sa baguette dans les sacs, le familier est prêté, pas de conseil
local RODS = { 15908, 15911, 15913, 15914, 15915, 15916, 15917, 15919, 15920, 15921, 15922, 15923 }
local function rodInBags()
  for _, id in ipairs(RODS) do if ns.ConfortItemCount(id) > 0 then return true end end
  return false
end
local told = {} -- [bête] = heure : une alerte par sorte de bête et par quart d'heure
local function look(unit)
  -- Numéro de la bête, quand le jeu le donne (jamais dans certains lieux). Presque toujours, on s'arrête ici
  local guid = ns.SafeGUID(unit)
  local npc = guid and tonumber(guid:match("^Creature%-.-%-(%d+)%-%x+$"))
  local teaches = npc and ns.PET_TEACHERS and ns.PET_TEACHERS[npc]
  if not teaches or now() < pausedUntil or (told[npc] and now() - told[npc] < 900) then return end
  if IsInInstance() then return end
  local me, its = num(UnitLevel("player")), num(UnitLevel(unit))
  if not me or me < 10 or (its and its > me) or (UnitIsDead and UnitIsDead(unit)) then return end
  local fams = myFamilies()
  if not next(fams) then return end
  local all, best = ns:Confort("petTeachLower"), nil
  for n, rank in teaches:gmatch("(%d+):(%d+)") do
    local a = ability(tonumber(n))
    rank = tonumber(rank)
    local who
    for k, pet in pairs(fams) do
      if a and (a.all or a.fams[k]) then who = who and who .. ", " .. pet or pet end
    end
    -- (techniques sans alerte, Dérobade au départ : seulement avec « Tous les rangs qui te manquent »)
    if who and (all or not ns.PetAlertIgnored(a.key)) then
      local mine = bestRank(a)
      if (rank > mine or (all and not knows(a, rank))) and (not best or rank > best.rank) then best = { a = a, rank = rank, mine = mine, who = who } end
    end
  end
  if not best then return end
  local name = C_Spell and C_Spell.GetSpellName and str(C_Spell.GetSpellName(best.a.spells[best.rank])) or best.a.key
  local has = petRank(name)
  if has == best.rank or (best.rank > best.mine and has > best.rank) or rodInBags() then return end
  told[npc] = now()
  showCard((str((UnitName(unit))) or "Cette bête") .. " enseigne " .. name .. " (rang " .. best.rank .. ")",
    (best.mine > 0 and "Ton rang : " .. best.mine or "Technique inconnue pour toi") .. " · Pour : " .. best.who, best.a.icon)
end
ns._PetTeachLook = look -- (tests)

-- « Vous avez appris… : [technique] » : le sort du lien est noté, au cas où le grimoire ne le dirait pas
local function onLearned(msg)
  local id = str(msg) and tonumber(msg:match("|Hspell:(%d+)"))
  if not id then return end
  for n = 1, #(ns.PET_TEACH or {}) do
    for _, s in ipairs(ability(n).spells) do if s == id then learned()[id] = true return end end
  end
end
-- Événements à part (pas ConfortEvent) : seul un chasseur les écoute
local ON = { NAME_PLATE_UNIT_ADDED = look, CHAT_MSG_SYSTEM = onLearned, PLAYER_TARGET_CHANGED = function() look("target") end,
  UPDATE_MOUSEOVER_UNIT = function() look("mouseover") end, PET_STABLE_SHOW = stable, PET_STABLE_UPDATE = stable, PET_STABLE_CLOSED = stable }
local ev = CreateFrame("Frame")
ev:SetScript("OnEvent", function(_, event, arg) ON[event](arg) end)
ns.ConfortWhen("petTeach", function(on)
  on = on and ns:IsHunter()
  for e in pairs(ON) do if on then pcall(ev.RegisterEvent, ev, e) else ev:UnregisterEvent(e) end end
  if on then C_Timer.After(5, stable) elseif card then card:Hide() end
end)
