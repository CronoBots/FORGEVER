local ADDON, ns = ...

-- Confort, « Alertes et suivis » : techniques de familier à apprendre autour de toi (chasseur), et lignes vers les
-- rappels que l'addon avait déjà (Options.lua). Comportement étudié dans OneForAll (GPL-3), écrit pour FORGEVER.
-- Bêtes, rangs et sorts : ConfortFamilierData.lua.

local function notHunter() return not ns:IsHunter() end
ns.ConfortDefine("alertes", "Chasseur", {
  { key = "petTeach", label = "Bêtes qui enseignent une technique", desc = "Te prévient quand une bête proche connaît un rang que ton familier peut apprendre.", def = false, hide = notHunter },
  { key = "petTeachLower", parent = "petTeach", label = "Tous les rangs qui te manquent", desc = "Aussi ceux en dessous de ton meilleur rang, et les techniques peu utiles.", def = false, ofa = "petAlertLower", hide = notHunter },
  { key = "petAlert", opt = "petAlert", label = "Rappel pour nourrir le familier", desc = "Une petite icône quand il a faim, en instance ou en combat dans le monde. Hors combat, un clic le nourrit avec ce que tu as dans tes sacs.", hide = notHunter },
})
ns.ConfortDefine("alertes", "Sorts et métiers", {
  { key = "cdAlert", opt = "cdAlert", label = "Annonce des temps de recharge", desc = "Un message quand l'arcanite, l'étoffe lunaire ou le tamis à sel est prêt, aussi sur tes autres personnages.",
    more = { { key = "cdChoice", kind = "action", button = "Choisir…", run = function() ns:ShowCooldownChoice() end } } },
  { key = "trainerAlert", opt = "trainerAlert", label = "Rappel des sorts à apprendre", desc = "En gagnant un niveau, la liste de ce que ton maître peut t'enseigner." },
  { key = "trainerCity", label = "Réduction chez les maîtres", desc = "La ville comptée dans les prix : la meilleure pour ta réputation, aucune, ou celle où tu vas apprendre.", kind = "choice", def = "auto",
    options = { { "auto", "La meilleure (automatique)" }, { "none", "Aucune réduction" },
      { 72, "Hurlevent" }, { 47, "Forgefer" }, { 69, "Darnassus" }, { 54, "Gnomeregan" },
      { 76, "Orgrimmar" }, { 81, "Les Pitons-du-Tonnerre" }, { 68, "Fossoyeuse" }, { 530, "Trolls Sombrelance" } } },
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
ns.ConfortDefine("donjons", "Champs de bataille", {
  { key = "bgStats", label = "Noter chaque champ de bataille", desc = "Durée, victoire, honneur, points de rang, marques, réputation et attente de chaque partie. La page JcJ montre lequel rapporte le plus.", def = false },
  { key = "bgLive", parent = "bgStats", label = "Compteur pendant la file et la partie", desc = "Une petite fenêtre : en file, le temps d'attente en français ; en partie, la durée et ce que tu as déjà gagné.", def = false },
  { key = "bgWeekly", parent = "bgStats", label = "Quêtes de la semaine", desc = "L'appel aux armes, compté dans le champ de bataille le plus rentable et rappelé, et les quêtes Field of Honor de Gadgetzan.", def = false },
  { key = "honorCap", label = "Honneur près du plafond", desc = "Un avertissement à l'écran quand ton honneur approche du plafond : au-delà, ce que tu gagnes est perdu.", def = false },
  { key = "bgHelper", label = "Aide pendant la partie", desc = "Une petite fenêtre : bases attaquées et le temps avant leur prise, drapeaux et score avec la fin estimée.", def = false },
  { key = "bgHelperBases", parent = "bgHelper", label = "Bases et tours attaquées", desc = "Le temps qui reste avant la prise, si personne ne la défend (Arathi, Alterac).", def = true },
  { key = "bgHelperFlags", parent = "bgHelper", label = "Drapeaux", desc = "Hors de leur base depuis combien de temps, et qui les porte quand le jeu l'annonce (Goulet des Chanteguerres).", def = true },
  { key = "bgHelperScore", parent = "bgHelper", label = "Score et fin estimée", desc = "Les points de chaque camp, ce qui leur manque, et qui gagnera au rythme des bases tenues.", def = true },
  { key = "bgHelperTeams", parent = "bgHelper", label = "Équipes", desc = "Joueurs, soigneurs, classes, rang moyen, totaux et objectifs de chaque camp, d'après le tableau des scores.", def = true },
  { key = "bgHelperThreat", parent = "bgHelper", label = "Joueurs à surveiller", desc = "Le soigneur adverse qui soigne le plus et l'adversaire qui a le plus de coups fatals.", def = true },
  { key = "bgHelperMe", parent = "bgHelper", label = "Ta partie", desc = "Tes coups fatals, victoires, morts, honneur, dégâts et soins, et ta place dans ton camp.", def = true },
})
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
  { key = "dwGroupLoot", parent = "dungeonWindow", label = "Le butin pour le groupe", def = true, changed = foot,
    desc = "Ce qui sert aux autres membres du groupe qui ont l'addon, sur les boss et sur les monstres." },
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
  -- Signe que pose « Cibler » (Commun.lua) : celui d'avant, le crâne, au départ
  { key = "targetMark", kind = "choice", label = "Signe posé par « Cibler »", def = 8,
    desc = "Sur un boss ou un donneur de quête qui n'a pas encore de signe, en cliquant « Cibler ». Jamais en combat.",
    options = { { 8, "Crâne" }, { 7, "Croix" }, { 6, "Carré" }, { 5, "Lune" }, { 4, "Triangle" }, { 3, "Losange" }, { 2, "Cercle" }, { 1, "Étoile" }, { 0, "Aucun signe" } } },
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
-- Écurie ouverte : familles et familiers (nom, niveau, famille), l'actif d'abord. c.petStable = { { name, level, family, active } }
local function stable()
  local c, S, found, pets = ns.ConfortChar(), C_StableInfo, {}, {}
  for i, f in ipairs({ S and S.GetActivePetList or false, S and S.GetStabledPetList or false }) do
    local ok, list = pcall(f or function() end)
    for _, p in pairs(ok and type(list) == "table" and list or {}) do
      local k = type(p) == "table" and family(p.familyName)
      if k then
        found[k] = str(p.name) or p.familyName
        pets[#pets + 1] = { name = str(p.name) or p.familyName, level = num(p.level), family = k, active = i == 1 or nil }
      end
    end
  end
  -- (écurie illisible loin de son maître : la dernière lue reste)
  if next(found) then c.petFamilies, c.petStable = found, pets end
end
local myFamilies
function ns.PetFamiliesOwned() return myFamilies() end
-- Tes familiers (page Familiers) : ceux de la dernière visite à l'écurie, le familier présent mis à jour (niveau)
function ns.PetStableList()
  local out, here = {}, nil
  if UnitExists and UnitExists("pet") and UnitCreatureFamily then
    local k = family(UnitCreatureFamily("pet"))
    if k then here = { name = str((UnitName("pet"))) or UnitCreatureFamily("pet"), level = num(UnitLevel("pet")), family = k, active = true, out = true } end
  end
  if here then out[1] = here end
  for _, p in ipairs(ns.ConfortChar().petStable or {}) do
    if not (here and p.name == here.name and p.family == here.family) then
      out[#out + 1] = { name = p.name, level = p.level, family = p.family, active = p.active }
    end
  end
  return out
end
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
-- Coupée par toi (page Familiers, bouton de l'alerte) : jamais d'alerte, même avec « Tous les rangs qui te manquent »
function ns.SetPetAlertIgnored(key, on)
  if not ns.db then return end
  ns.PetAlertIgnored(key)
  ns.db.petAlertIgnore[key] = on and "toi" or nil
end
local function ignoredByYou(key) return ns.PetAlertIgnored(key) and ns.db.petAlertIgnore[key] == "toi" end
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
local function cardButton(c, label, w)
  local b = ns.TrFS(CreateFrame("Button", nil, c, "UIPanelButtonTemplate"))
  b:SetSize(w, 20); b:SetText(label)
  return b
end
local function newCard()
  local T = ns.Theme
  local c = CreateFrame("Button", "FORGEVERPetTeach", UIParent)
  c:SetSize(330, 80); c:SetFrameStrata("MEDIUM"); c:SetClampedToScreen(true); c:SetMovable(true)
  local p = ns.db.petTeachPos
  if p then c:SetPoint(p.p, UIParent, p.rp, p.x, p.y) else c:SetPoint("TOP", UIParent, "TOP", 0, -110) end
  T.shadow(c); c.box = T.box(c, "BACKGROUND", 8)
  c.icon = c:CreateTexture(nil, "ARTWORK"); c.icon:SetSize(34, 34); c.icon:SetPoint("TOPLEFT", 9, -9); c.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  local function fs(kind, size)
    local t = ns.TrFS(c:CreateFontString(nil, "OVERLAY", "GameFontHighlight"))
    T.font(t, kind, size); t:SetJustifyH("LEFT"); t:SetWordWrap(false); t:SetPoint("RIGHT", -10, 0)
    return t
  end
  c.title = fs("bold", 13); c.title:SetPoint("TOPLEFT", c.icon, "TOPRIGHT", 10, -2)
  c.sub = fs("regular", 11); c.sub:SetPoint("TOPLEFT", c.title, "BOTTOMLEFT", 0, -4)
  -- « Cibler » : le bouton sécurisé du jeu posé dessus au survol (hors combat), ton clic cible la bête, sans marque
  c.target = cardButton(c, "Cibler", 80); c.target:SetPoint("BOTTOMLEFT", 52, 9)
  c.target:SetScript("OnEnter", function(self) if c.who then ns.TargetOver(self, c.who, nil, true) end end)
  c.target:SetScript("OnClick", function() if InCombatLockdown() then ns.Notice("En combat, le jeu ne permet pas de cibler d'un clic.") end end)
  -- « Ignorer cette technique » : plus jamais d'alerte pour elle (à remettre sur la page Familiers)
  c.ignore = cardButton(c, "Ignorer cette technique", 170); c.ignore:SetPoint("LEFT", c.target, "RIGHT", 6, 0)
  c.ignore:SetScript("OnClick", function()
    if not c.key then return end
    ns.SetPetAlertIgnored(c.key, true)
    ns.Notice(string.format(ns.FrEn("%s : plus d'alerte. Tu peux la remettre dans Persos › Familiers.", "%s: no more alerts. You can turn it back on in Characters › Pets."), c.spell or c.key))
    c:Hide()
  end)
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
-- who : la bête à cibler ; key, spell : la technique (nom anglais, nom du jeu) pour « Ignorer »
local function showCard(title, sub, icon, who, key, spell)
  card = card or newCard()
  card.who, card.key, card.spell = who, key, spell
  local s, a = ns.Theme.skin(), ns.Theme.accent()
  card.box:SetColors(s.bg, a, 0.95); card.title:SetTextColor(a[1], a[2], a[3]); card.sub:SetTextColor(s.text[1], s.text[2], s.text[3])
  card.icon:SetTexture(icon); card.title:SetText(title); card.sub:SetText(sub)
  card:Show()
  if PlaySound and SOUNDKIT and SOUNDKIT.IG_QUEST_LOG_OPEN then pcall(PlaySound, SOUNDKIT.IG_QUEST_LOG_OPEN) end
  hideTurn = hideTurn + 1
  local mine = hideTurn
  -- Partie après dix secondes, pas sous la souris (le temps de cliquer un bouton)
  local function later() if mine == hideTurn then if card:IsMouseOver() == true then C_Timer.After(2, later) else card:Hide() end end end
  C_Timer.After(10, later)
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
    if who and not ignoredByYou(a.key) and (all or not ns.PetAlertIgnored(a.key)) then
      local mine = bestRank(a)
      if (rank > mine or (all and not knows(a, rank))) and (not best or rank > best.rank) then best = { a = a, rank = rank, mine = mine, who = who } end
    end
  end
  if not best then return end
  local name = C_Spell and C_Spell.GetSpellName and str(C_Spell.GetSpellName(best.a.spells[best.rank])) or best.a.key
  local has = petRank(name)
  if has == best.rank or (best.rank > best.mine and has > best.rank) or rodInBags() then return end
  told[npc] = now()
  local beast = str((UnitName(unit)))
  showCard((beast or "Cette bête") .. " enseigne " .. name .. " (rang " .. best.rank .. ")",
    (best.mine > 0 and "Ton rang : " .. best.mine or "Technique inconnue pour toi") .. " · Pour : " .. best.who, best.a.icon, beast, best.a.key, name)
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

---------------------------------------------------------------------------
-- Fenêtre « Dressage des bêtes » (ouverte par le joueur) : chaque technique et chaque rang qu'elle liste est connu.
-- Lecture seule ; les rangs s'ajoutent (un rang appris ne s'oublie pas). Noms du jeu rapprochés des sorts des rangs.
---------------------------------------------------------------------------
local BEAST_TRAINING = 5149 -- (sort « Dressage des bêtes » : son nom est celui de la fenêtre, dans la langue du jeu)
local function spellName(id)
  if not (id and id > 0 and C_Spell and C_Spell.GetSpellName) then return nil end
  local ok, n = pcall(C_Spell.GetSpellName, id)
  return ok and str(n) or nil
end
local rankIds -- [nom de la technique] = { sort du rang 1, du rang 2… } (noms du jeu et anglais)
local function techniques()
  if rankIds then return rankIds end
  rankIds = {}
  for _, a in ipairs(ns.PET_ABILITIES or {}) do
    local ids = {}
    for i, r in ipairs(a.r or {}) do ids[i] = r[4] end
    rankIds[ns.Fold(a[1])] = ids
    for _, id in ipairs(ids) do
      local n = spellName(id)
      if n then rankIds[ns.Fold(n)] = ids end
    end
  end
  return rankIds
end
local function trainingOpen()
  if not (GetCraftDisplaySkillLine and GetNumCrafts and GetCraftInfo) then return false end
  local ok, line = pcall(GetCraftDisplaySkillLine)
  line = ok and str(line) or nil
  return line ~= nil and (line == spellName(BEAST_TRAINING) or line == "Beast Training" or line == "Dressage des bêtes")
end
local function scanTraining()
  if not trainingOpen() then return 0 end
  local ok, n = pcall(GetNumCrafts)
  local db, found = learned(), 0
  for i = 1, ok and num(n) or 0 do
    local ok2, name, sub, kind = pcall(GetCraftInfo, i)
    local ids = ok2 and str(name) and kind ~= "header" and techniques()[ns.Fold(name)]
    if ids then
      local id = ids[tonumber((str(sub) or ""):match("%d+")) or 1]
      if id and id > 0 then db[id] = true; found = found + 1 end
    end
  end
  ns.ConfortChar().petTrainingRead = found > 0 or nil
  return found
end
ns._PetScanTraining = scanTraining -- (tests)

-- Événements à part (pas ConfortEvent) : seul un chasseur les écoute
local ON = { NAME_PLATE_UNIT_ADDED = look, CHAT_MSG_SYSTEM = onLearned, PLAYER_TARGET_CHANGED = function() look("target") end,
  UPDATE_MOUSEOVER_UNIT = function() look("mouseover") end }
local ev = CreateFrame("Frame")
ev:SetScript("OnEvent", function(_, event, arg) ON[event](arg) end)
ns.ConfortWhen("petTeach", function(on)
  on = on and ns:IsHunter()
  for e in pairs(ON) do if on then pcall(ev.RegisterEvent, ev, e) else ev:UnregisterEvent(e) end end
  if not on and card then card:Hide() end
end)
-- Écurie et dressage des bêtes ouverts par toi : lus pour la page Familiers et l'alerte (rien d'autre ne change)
local READ = { PET_STABLE_SHOW = stable, PET_STABLE_UPDATE = stable, PET_STABLE_CLOSED = stable, CRAFT_SHOW = scanTraining, CRAFT_UPDATE = scanTraining }
local reader = CreateFrame("Frame")
reader:RegisterEvent("PLAYER_LOGIN")
reader:SetScript("OnEvent", function(self, event)
  if event == "PLAYER_LOGIN" then
    if not ns:IsHunter() then self:UnregisterAllEvents() return end
    for e in pairs(READ) do pcall(self.RegisterEvent, self, e) end
    C_Timer.After(5, stable)
    return
  end
  pcall(READ[event])
end)

---------------------------------------------------------------------------
do -- (variables à part : rien ne se mêle au reste du fichier)
-- Aide pendant un champ de bataille (Réglages › Donjons et raids › « Aide pendant la partie ») : une petite fenêtre
-- avec les bases attaquées et le temps avant leur prise, les drapeaux, et le score avec la fin estimée.
-- Lecture seule de ce que le jeu affiche déjà : points de la carte (C_AreaPoiInfo), barre du haut de l'écran
-- (C_UIWidgetManager), drapeaux de la carte (C_PvP.GetBattlefieldFlagPosition) et annonces du champ de bataille.
-- Jamais le journal de combat, aucune action du joueur faite à sa place.
--
-- Durée avant la prise d'une base attaquée, si personne ne la défend. Le jeu la donne parfois lui-même
-- (GetAreaPOISecondsLeft) : elle prime alors. Sinon, valeur de départ puis durée réellement vue en partie, retenue et
-- qui la remplace peu à peu. Alterac : 5 minutes avant le patch 2.3.0, 4 minutes ensuite (warcraft.wiki.gg, page
-- « Alterac Valley », historique des patchs) ; Forever suit le jeu d'origine, d'où 5. Arathi : 1 minute, valeur
-- d'origine qu'aucune source lue ne confirme (relevé du 18/12/2026) : la durée vue en partie la corrige.
-- Le rythme de points par base n'est pas pris dans une table : celle du wiki date d'après le jeu d'origine (victoire à
-- 1 500 et non 2 000). Il est mesuré en partie, depuis la dernière base prise ou défendue.

local function num(v) return ns.isNum(v) and v or nil end
local function str(v) return ns.isStr(v) and v or nil end
local function now() return GetTime and GetTime() or 0 end
local DEFAULT_DUR = { [529] = 60, [30] = 300 } -- (numéro d'instance : bassin d'Arathi, vallée d'Alterac)
local FALLBACK_DUR = 60

local function on(key) return ns.ConfortOn and ns:ConfortOn("bgHelper") and (not key or ns:ConfortOn(key)) end
local function inBattleground()
  local ok, name, kind, _, _, _, _, _, map = pcall(GetInstanceInfo)
  if ok and kind == "pvp" then return true, num(map) or 0, str(name) end
  return false
end
-- Ce qui a été appris en jouant, par champ de bataille : états d'une base (attaquée ou tenue) et durée réelle d'une prise
local function learned(map)
  ns.db.bgLearn = type(ns.db.bgLearn) == "table" and ns.db.bgLearn or {}
  local l = ns.db.bgLearn[map]
  if type(l) ~= "table" then l = { contested = {}, owned = {}, sum = 0, n = 0 }; ns.db.bgLearn[map] = l end
  return l
end
local function duration(map)
  local l = learned(map)
  if (l.n or 0) >= 2 then return l.sum / l.n end
  return DEFAULT_DUR[map] or FALLBACK_DUR
end

---------------------------------------------------------------------------
-- Bases : un changement de dessin d'un point de la carte = une base attaquée, défendue ou prise
---------------------------------------------------------------------------
local game -- partie en cours : { map, uiMap, name, nodes = {}, flags = {}, carrier = {}, score = {}, started }
local function sigOf(p)
  return tostring(p.atlasName or "") .. "#" .. tostring(p.textureIndex or "")
end
local function scanNodes(t)
  local C = C_AreaPoiInfo
  if not (C and C.GetAreaPOIForMap and C.GetAreaPOIInfo and game.uiMap) then return end
  local ok, ids = pcall(C.GetAreaPOIForMap, game.uiMap)
  if not ok or type(ids) ~= "table" then return end
  local L, dur = learned(game.map), duration(game.map)
  for _, id in ipairs(ids) do
    local ok2, p = pcall(C.GetAreaPOIInfo, game.uiMap, id)
    if ok2 and type(p) == "table" and str(p.name) then
      local sig = sigOf(p)
      local left
      if C.GetAreaPOISecondsLeft then
        local ok3, s = pcall(C.GetAreaPOISecondsLeft, id)
        left = ok3 and num(s) and s > 0 and s or nil
      end
      local n = game.nodes[id]
      if not n then
        -- Vue pour la première fois : tenue ou neutre, sauf si le jeu donne un temps
        n = { name = p.name, sig = sig, t = t, ends = left and t + left or false, exact = left ~= nil }
        game.nodes[id] = n
        if not left and game.fresh then L.owned[sig] = true end
      elseif sig ~= n.sig then
        local was, since = n.sig, t - n.t
        local contested
        if left then contested = true
        elseif n.ends and math.abs(since - dur) <= 8 then
          -- Fin du temps : la base est prise (durée réelle retenue)
          contested = false
          L.contested[was] = true; L.owned[sig] = true
          game.controlAt = t
          L.sum, L.n = (L.sum or 0) + since, (L.n or 0) + 1
          if L.n > 20 then L.sum, L.n = L.sum / L.n * 20, 20 end
        elseif n.ends and sig == n.prev then contested = false; L.owned[sig] = true; game.controlAt = t -- (revenue à l'état d'avant : défendue)
        elseif L.owned[sig] then contested = false
        else contested = true end
        if contested then L.contested[sig] = true end
        n.prev, n.sig, n.t = was, sig, t
        n.ends = contested and (left and t + left or t + dur) or false
        n.exact = left ~= nil
      elseif left then
        n.ends, n.exact = t + left, true
      end
      n.name = p.name
      n.seen = t
    end
  end
  game.fresh = false
end

---------------------------------------------------------------------------
-- Drapeaux : sur la carte quand ils ont quitté leur base ; le porteur, d'après l'annonce du champ de bataille
---------------------------------------------------------------------------
local function flagSide(tex)
  local s = tostring(tex or ""):lower()
  if s:find("alliance") then return "Alliance" end
  if s:find("horde") then return "Horde" end
end
local function scanFlags(t)
  local count = rawget(_G, "GetNumBattlefieldFlagPositions")
  local pos = C_PvP and C_PvP.GetBattlefieldFlagPosition
  if not (count and pos and game.uiMap) then return end
  local ok, n = pcall(count)
  n = ok and num(n) or 0
  local out = {}
  for i = 1, n do
    local ok2, x, _, tex = pcall(pos, i, game.uiMap)
    if ok2 and num(x) then out[flagSide(tex) or ("#" .. i)] = true end
  end
  for side in pairs(out) do game.flags[side] = game.flags[side] or t end
  for side in pairs(game.flags) do if not out[side] then game.flags[side] = nil; game.carrier[side] = nil end end
end
-- « Le drapeau de la Horde a été ramassé par X ! » / « The Horde flag was picked up by X! »
local function onAnnounce(msg)
  if not game or not str(msg) or (issecretvalue and issecretvalue(msg)) then return end
  local low = msg:lower()
  local side = low:find("horde") and "Horde" or low:find("alliance") and "Alliance" or nil
  if not side then return end
  local who = msg:match("ramassé par (.-)%s*!") or msg:match("picked up by (.-)%s*!")
  if who then game.carrier[side] = who; game.flags[side] = game.flags[side] or now(); return end
  if low:find("capturé") or low:find("captured") or low:find("renvoyé") or low:find("returned") or low:find("replacé") then
    game.carrier[side] = nil
  elseif low:find("lâché") or low:find("dropped") then
    game.carrier[side] = false
  end
end

---------------------------------------------------------------------------
-- Score : la barre du haut de l'écran (Alliance à gauche, Horde à droite) ; la fin estimée au rythme de la dernière minute
---------------------------------------------------------------------------
local function readScore()
  local W = C_UIWidgetManager
  if not (W and W.GetTopCenterWidgetSetID and W.GetAllWidgetsBySetID) then return end
  local ok, set = pcall(W.GetTopCenterWidgetSetID)
  if not ok or not num(set) then return end
  local ok2, list = pcall(W.GetAllWidgetsBySetID, set)
  if not ok2 or type(list) ~= "table" then return end
  local vals = {}
  for _, w in ipairs(list) do
    local id = type(w) == "table" and num(w.widgetID)
    if id then
      local d = W.GetDoubleStatusBarWidgetVisualizationInfo and select(2, pcall(W.GetDoubleStatusBarWidgetVisualizationInfo, id))
      if type(d) == "table" and num(d.leftBarValue) and num(d.rightBarValue) then
        return d.leftBarValue, d.rightBarValue, num(d.leftBarMax) or num(d.rightBarMax)
      end
      local i = W.GetIconAndTextWidgetVisualizationInfo and select(2, pcall(W.GetIconAndTextWidgetVisualizationInfo, id))
      local text = type(i) == "table" and str(i.text)
      if text and not (issecretvalue and issecretvalue(text)) then
        local v, m = text:match("(%d+)%s*/%s*(%d+)")
        if v then vals[#vals + 1] = { tonumber(v), tonumber(m) } end
      end
    end
  end
  if #vals >= 2 then return vals[1][1], vals[2][1], vals[1][2] end
end
local WINDOW = 120
local function scanScore(t)
  local a, h, max = readScore()
  if not a then game.score.a = nil return end
  local s = game.score
  s.a, s.h, s.max = a, h, max
  s.hist = s.hist or {}
  local last = s.hist[#s.hist]
  if not last or last.a ~= a or last.h ~= h then s.hist[#s.hist + 1] = { t = t, a = a, h = h } end
  while #s.hist > 2 and t - s.hist[2].t > WINDOW do table.remove(s.hist, 1) end
end
-- Secondes avant que chaque camp atteigne le maximum, au rythme vu ; nil si personne n'avance
local function eta(t)
  local s = game.score
  if not (s.a and s.max and s.max >= 100 and s.hist and #s.hist >= 2) then return nil end
  -- Rythme depuis la dernière base prise ou défendue (les points suivent les bases tenues), sinon sur 2 minutes
  local first = s.hist[1]
  local since = game.controlAt
  if since then
    for _, e in ipairs(s.hist) do if e.t >= since then if s.hist[#s.hist].t - e.t >= 6 then first = e end break end end
  end
  local span = t - first.t
  if span < 6 then return nil end
  local ra, rh = (s.a - first.a) / span, (s.h - first.h) / span
  local ea = ra > 0 and (s.max - s.a) / ra or nil
  local eh = rh > 0 and (s.max - s.h) / rh or nil
  return ea, eh
end

---------------------------------------------------------------------------
-- Équipes : le tableau des scores du jeu (C_PvP.GetScoreInfo, faction 0 = Horde, 1 = Alliance) donne chaque joueur,
-- sa classe, son rang (colonne des insignes, honorLevel : PVPMatchTable.lua de l'interface de Forever) et, quand le jeu
-- le sait, son rôle ; sans rang dans le tableau, le titre des joueurs croisés (UnitPVPName : « Centurion Drakotan »). Soigneur : rôle donné par le jeu, sinon spécialisation de soin, sinon
-- (marqué « ~ ») une classe qui soigne et dont les soins dépassent de loin les dégâts.
---------------------------------------------------------------------------
local HEAL_SPEC = { ["sacré"] = true, ["restauration"] = true, ["discipline"] = true, holy = true, restoration = true, discipline = true }
-- Joueurs par camp (BattlemasterList.db2, build 1.60.1.71542) : Alterac 40, Goulet 10, Arathi 15, Sombrelances 15
local TEAM_SIZE = { [30] = 40, [489] = 10, [529] = 15, [2997] = 15 }
local HEAL_CLASS = { PRIEST = true, DRUID = true, PALADIN = true, SHAMAN = true }
local EN_H = { "Scout", "Grunt", "Sergeant", "Senior Sergeant", "First Sergeant", "Stone Guard", "Blood Guard", "Legionnaire",
  "Centurion", "Champion", "Lieutenant General", "General", "Warlord", "High Warlord" }
local EN_A = { "Private", "Corporal", "Sergeant", "Master Sergeant", "Sergeant Major", "Knight", "Knight-Lieutenant",
  "Knight-Captain", "Knight-Champion", "Lieutenant Commander", "Commander", "Marshal", "Field Marshal", "Grand Marshal" }
local function safe(v) if v == nil or (issecretvalue and issecretvalue(v)) then return nil end return v end
local titleRank
local function rankOfTitle(title)
  if not titleRank then
    titleRank = {}
    for r = 1, 14 do
      for _, horde in ipairs({ true, false }) do
        local t = ns.PvPRankTitle and ns:PvPRankTitle(r, horde)
        if str(t) then titleRank[t:lower()] = r end
        for _, sex in ipairs({ 2, 3 }) do
          local ok, x = pcall(GetText or function() end, "PVP_RANK_" .. (r + 4) .. "_" .. (horde and 0 or 1), sex)
          if ok and str(x) and not x:find("PVP_RANK", 1, true) then titleRank[x:lower()] = r end
        end
      end
      titleRank[EN_H[r]:lower()], titleRank[EN_A[r]:lower()] = r, r
    end
  end
  return titleRank[title:lower()]
end
local UNITS = { "target", "focus", "mouseover" }
for i = 1, 40 do UNITS[#UNITS + 1] = "raid" .. i; UNITS[#UNITS + 1] = "nameplate" .. i end
local function call(fn, ...) if not fn then return nil end local ok, a, b = pcall(fn, ...); if ok then return safe(a), safe(b) end end
local function scanRanks()
  for _, u in ipairs(UNITS) do
    if call(UnitExists, u) and call(UnitIsPlayer, u) then
      local pvp, name = str(call(UnitPVPName, u)), str(call(UnitName, u))
      if pvp and name and not game.ranks[name] then
        local a, b = pvp:find(name, 1, true)
        local title = a and strtrim((pvp:sub(1, a - 1) .. " " .. pvp:sub(b + 1))) or nil
        if title == "" then game.ranks[name] = 0 elseif title then game.ranks[name] = rankOfTitle(title) end
      end
    end
  end
end
local function scanTeams(t)
  if t - (game.askedAt or -99) >= 10 then game.askedAt = t; call(rawget(_G, "RequestBattlefieldScoreData")) end
  local count, get = rawget(_G, "GetNumBattlefieldScores"), C_PvP and C_PvP.GetScoreInfo
  if not (count and get) then return end
  scanRanks()
  local n = num(call(count)) or 0
  local function team() return { n = 0, heal = 0, class = {}, rs = 0, rn = 0, kb = 0, deaths = 0, dmg = 0, hp = 0, stats = {}, rows = {} } end
  local teams = { [0] = team(), [1] = team() }
  local myName = str(call(UnitName, "player"))
  game.me = nil
  for i = 1, n do
    local ok, sc = pcall(get, i)
    local T = ok and type(sc) == "table" and teams[safe(sc.faction) or -1]
    if T then
      T.n = T.n + 1
      -- Totaux du camp et objectifs (colonnes propres à chaque champ de bataille : bases, drapeaux, tours…)
      local kb, deaths, dmg, hp = num(safe(sc.killingBlows)), num(safe(sc.deaths)), num(safe(sc.damageDone)), num(safe(sc.healingDone))
      T.kb, T.deaths, T.dmg, T.hp = T.kb + (kb or 0), T.deaths + (deaths or 0), T.dmg + (dmg or 0), T.hp + (hp or 0)
      if type(sc.stats) == "table" then
        for _, st in ipairs(sc.stats) do
          local sn, sv = type(st) == "table" and str(safe(st.name)), type(st) == "table" and num(safe(st.pvpStatValue))
          if sn and sn ~= "" and sv then
            local e = T.stats[sn]
            if not e then e = { name = sn, v = 0, o = num(safe(st.orderIndex)) or 99 }; T.stats[sn] = e end
            e.v = e.v + sv
          end
        end
      end
      local row = { name = str(safe(sc.name)), class = str(safe(sc.classToken)), kb = kb, deaths = deaths, dmg = dmg, hp = hp,
        hk = num(safe(sc.honorableKills)), honor = num(safe(sc.honorGained)) }
      T.rows[#T.rows + 1] = row
      if myName and row.name and row.name:match("^[^%-]+") == myName then game.me = row; row.fac = safe(sc.faction) end
      local c = str(safe(sc.classToken))
      if c then T.class[c] = (T.class[c] or 0) + 1 end
      local spec = str(safe(sc.talentSpec))
      local heal, hd, dd = safe(sc.roleAssigned) == 4 or (spec and HEAL_SPEC[spec:lower()]), num(safe(sc.healingDone)), num(safe(sc.damageDone))
      if not heal and c and HEAL_CLASS[c] and hd and dd and hd > 3000 and hd > 2 * dd then heal = true; T.guess = true end
      if heal then T.heal = T.heal + 1; row.healer = true end
      local hl = num(safe(sc.honorLevel))
      row.hl = hl and hl >= 0 and hl <= 14 and hl or nil
    end
  end
  -- Rang : la première colonne du tableau (honorLevel), si elle donne bien le rang (ta ligne comparée à ton rang
  -- connu, faction n° 2800) ; sinon le titre lu au-dessus des joueurs croisés. Toi : ton rang connu.
  local mine = ns.PvPRank and select(2, pcall(ns.PvPRank, ns))
  mine = num(mine)
  if game.me and mine and game.hlTrusted == nil and game.me.hl ~= nil then game.hlTrusted = game.me.hl == mine end
  for _, fac in ipairs({ 0, 1 }) do
    local T = teams[fac]
    for _, row in ipairs(T.rows) do
      local r
      if row == game.me and mine then r = mine
      elseif row.hl and game.hlTrusted ~= false then r = row.hl
      else r = row.name and game.ranks[row.name:match("^[^%-]+")] end
      if r then T.rs, T.rn = T.rs + r, T.rn + 1 end
    end
  end
  game.teams = n > 0 and teams or nil
  -- Ta place dans ton camp (dégâts, soins) et les joueurs adverses à surveiller (plus de soins, plus de coups fatals)
  local me = game.me
  if me and teams[me.fac] then
    local function place(key)
      if not me[key] or me[key] <= 0 then return nil end
      local k = 1
      for _, r in ipairs(teams[me.fac].rows) do if r ~= me and (r[key] or 0) > me[key] then k = k + 1 end end
      return k
    end
    me.dmgPlace, me.hpPlace = place("dmg"), place("hp")
  end
  local myFac = me and me.fac
  if myFac == nil then local f = call(UnitFactionGroup, "player"); myFac = f == "Horde" and 0 or f == "Alliance" and 1 or nil end
  local foe = myFac and teams[1 - myFac]
  game.threat = nil
  if foe then
    local healer, killer
    for _, r in ipairs(foe.rows) do
      if r.healer and (r.hp or 0) > 0 and (not healer or r.hp > healer.hp) then healer = r end
      if (r.kb or 0) > 0 and (not killer or r.kb > killer.kb) then killer = r end
    end
    game.threat = (healer or killer) and { healer = healer, killer = killer } or nil
  end
end
-- Nombre court : « 950 », « 45,2 k », « 1,3 M »
local function short(v)
  v = v or 0
  local t
  if v < 1000 then return tostring(math.floor(v + 0.5)) end
  if v < 1e6 then t = string.format("%.1f k", v / 1000) else t = string.format("%.1f M", v / 1e6) end
  t = t:gsub("%.0 ", " ")
  return ns.LANG == "en" and t or (t:gsub("%.", ","))
end
local function coloredName(r)
  local col = r.class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[r.class]
  local nm = (r.name or "?"):match("^[^%-]+")
  local cls = r.class and LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[r.class]
  return (col and col.colorStr and ("|c" .. col.colorStr .. nm .. "|r") or nm) .. (cls and (" (" .. cls .. ")") or "")
end
local function ordinal(k) return ns.LANG == "en" and (k == 1 and "1st" or k == 2 and "2nd" or k == 3 and "3rd" or (k .. "th")) or (k == 1 and "1er" or (k .. "e")) end
local function classList(T)
  local list = {}
  for c, k in pairs(T.class) do list[#list + 1] = { c, k } end
  table.sort(list, function(x, y) return x[2] > y[2] or (x[2] == y[2] and x[1] < y[1]) end)
  local out = {}
  for _, x in ipairs(list) do
    local col = RAID_CLASS_COLORS and RAID_CLASS_COLORS[x[1]]
    local nm = (LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[x[1]]) or x[1]
    out[#out + 1] = (col and col.colorStr and ("|c" .. col.colorStr .. nm .. "|r") or nm) .. " " .. x[2]
  end
  return table.concat(out, "  ·  ")
end
local function decimal(v)
  local t = string.format("%.1f", v)
  return ns.LANG == "en" and t or (t:gsub("%.", ","))
end

---------------------------------------------------------------------------
-- Fenêtre
---------------------------------------------------------------------------
local win, tick, closed
local ROW = 18
local function clock(s)
  s = math.max(0, math.floor(s + 0.5))
  return string.format("%d:%02d", math.floor(s / 60), s % 60)
end
local function build()
  local w = ns.ConfortWindow("champ", 330, 60, 0, function() closed = true; if win then win:Hide() end end, { "TOP", 0, -236 })
  w.rows = {}
  return w
end
local function row(i)
  local r = win.rows[i]
  if not r then
    r = { l = ns.ConfortText(win, "regular", 12), r = ns.ConfortText(win, "regular", 12) }
    win.rows[i] = r
  end
  return r
end
local SIDE = { Alliance = { 0.35, 0.6, 1 }, Horde = { 1, 0.3, 0.3 } }
local function lines(t)
  local out = {}
  if on("bgHelperBases") then
    local list = {}
    for _, n in pairs(game.nodes) do if n.ends and n.ends - t > -3 then list[#list + 1] = n end end
    table.sort(list, function(x, y) return x.ends < y.ends end)
    for _, n in ipairs(list) do
      local left = n.ends - t
      out[#out + 1] = { n.name .. " " .. ns.Tr("attaquée"), (n.exact and "" or "~") .. clock(left),
        left <= 10 and { 1, 0.3, 0.3 } or { 1, 0.82, 0 } }
    end
  end
  if on("bgHelperFlags") then
    for _, side in ipairs({ "Alliance", "Horde" }) do
      local since = game.flags[side]
      if since then
        local who = game.carrier[side]
        local what = who and (ns.Tr("porté par") .. " " .. who) or who == false and ns.Tr("au sol") or ns.Tr("hors de sa base")
        out[#out + 1] = { ns.Tr(side == "Alliance" and "Drapeau de l'Alliance" or "Drapeau de la Horde") .. " : " .. what, clock(t - since), SIDE[side] }
      end
    end
  end
  if on("bgHelperScore") and game.score.a then
    local s = game.score
    out[#out + 1] = { "Alliance " .. s.a .. (s.max and ("/" .. s.max) or "") .. "  ·  Horde " .. s.h .. (s.max and ("/" .. s.max) or ""), "" }
    if s.max then
      out[#out + 1] = { ns.Tr("Il manque :") .. " Alliance " .. math.max(0, s.max - s.a) .. "  ·  Horde " .. math.max(0, s.max - s.h), "" }
    end
    local ea, eh = eta(t)
    if ea or eh then
      local winner, left = (ea and (not eh or ea < eh)) and "Alliance" or "Horde", math.min(ea or math.huge, eh or math.huge)
      out[#out + 1] = { ns.Tr("À ce rythme :") .. " " .. ns.Tr(winner == "Alliance" and "l'Alliance gagne" or "la Horde gagne"), "~" .. clock(left), SIDE[winner] }
    end
  end
  if on("bgHelperTeams") and game.teams then
    for _, fac in ipairs({ 1, 0 }) do
      local T, side = game.teams[fac], fac == 1 and "Alliance" or "Horde"
      if T.n > 0 then
        local healers = (T.guess and "~" or "") .. ns.N(T.heal, ns.Tr("soigneur"), ns.Tr("soigneurs"))
        local size = TEAM_SIZE[game.map]
        out[#out + 1] = { side .. " : " .. (size and (T.n .. "/" .. size .. " " .. ns.Tr(size > 1 and "joueurs" or "joueur")) or ns.N(T.n, ns.Tr("joueur"), ns.Tr("joueurs"))) .. "  ·  " .. healers,
          T.rn > 0 and (ns.Tr("rang") .. " " .. decimal(T.rs / T.rn)) or "", SIDE[side] }
        out[#out + 1] = { classList(T), "", nil, true }
        local tot = string.format(ns.Tr("%d coups fatals · %d morts · dégâts %s · soins %s"), T.kb, T.deaths, short(T.dmg), short(T.hp))
        local obj = {}
        for _, e in pairs(T.stats) do obj[#obj + 1] = e end
        table.sort(obj, function(x, y) return x.o < y.o end)
        for _, e in ipairs(obj) do tot = tot .. "  ·  " .. e.name .. " " .. e.v end
        out[#out + 1] = { tot, "", nil, true }
      end
    end
  end
  if on("bgHelperThreat") and game.threat then
    local h, k = game.threat.healer, game.threat.killer
    if h then out[#out + 1] = { ns.Tr("Soigneur adverse :") .. " " .. coloredName(h), short(h.hp), { 0.4, 1, 0.4 } } end
    if k then out[#out + 1] = { ns.Tr("Plus dangereux :") .. " " .. coloredName(k), ns.N(k.kb, ns.Tr("coup fatal"), ns.Tr("coups fatals")), { 1, 0.3, 0.3 } } end
  end
  if on("bgHelperMe") and game.me then
    local m = game.me
    out[#out + 1] = { string.format(ns.Tr("Toi : %d coups fatals · %d victoires honorables · %d morts"), m.kb or 0, m.hk or 0, m.deaths or 0),
      m.honor and m.honor > 0 and ("+" .. ns.BigNum(m.honor)) or "", { 1, 0.82, 0 } }
    local parts = {}
    if m.dmg and m.dmg > 0 then parts[#parts + 1] = ns.Tr("dégâts") .. " " .. short(m.dmg) .. (m.dmgPlace and (" (" .. ordinal(m.dmgPlace) .. ")") or "") end
    if m.hp and m.hp > 0 then parts[#parts + 1] = ns.Tr("soins") .. " " .. short(m.hp) .. (m.hpPlace and (" (" .. ordinal(m.hpPlace) .. ")") or "") end
    if #parts > 0 then out[#out + 1] = { table.concat(parts, "  ·  ") .. "  " .. ns.Tr("dans ton camp"), "", nil, true } end
  end
  return out
end
local function draw()
  local inside, map, name = inBattleground()
  if not (inside and on()) then
    game, closed = nil, false
    if win then win:Hide() end
    if tick then tick:Cancel(); tick = nil end
    return
  end
  local t = now()
  if not game or game.map ~= map then
    local uiMap = C_Map and C_Map.GetBestMapForUnit and select(2, pcall(C_Map.GetBestMapForUnit, "player"))
    game = { map = map, uiMap = num(uiMap), name = name, nodes = {}, flags = {}, carrier = {}, score = {}, fresh = true }
    closed = false
  end
  if not game.uiMap and C_Map and C_Map.GetBestMapForUnit then
    local ok, m = pcall(C_Map.GetBestMapForUnit, "player"); game.uiMap = ok and num(m) or nil
  end
  if on("bgHelperBases") then scanNodes(t) end
  if on("bgHelperFlags") then scanFlags(t) end
  if on("bgHelperScore") then scanScore(t) end
  if on("bgHelperTeams") or on("bgHelperMe") or on("bgHelperThreat") then game.ranks = game.ranks or {}; scanTeams(t) end
  if not tick then tick = C_Timer.NewTicker(0.5, draw) end
  local list = lines(t)
  if closed or #list == 0 then if win then win:Hide() end return end
  win = win or build()
  win:Paint()
  win.title:SetText(game.name or ns.Tr("Champ de bataille"))
  -- Durée de la partie, donnée par le jeu
  local dur = num(call(C_PvP and C_PvP.GetActiveMatchDuration))
  win.right:SetText(dur and dur > 0 and clock(dur) or "")
  local y = -32
  for i, x in ipairs(list) do
    local r = row(i)
    r.l:ClearAllPoints(); r.r:ClearAllPoints()
    r.l:SetPoint("TOPLEFT", 10, y); r.r:SetPoint("TOPRIGHT", -10, y); r.r:SetJustifyH("RIGHT")
    -- (ligne longue, liste des classes : sur toute la largeur et sur plusieurs lignes)
    r.l:SetPoint("RIGHT", win, "RIGHT", x[4] and -10 or -84, 0); r.l:SetWordWrap(x[4] and true or false)
    r.l:SetText(x[1]); r.r:SetText(x[2])
    local c = x[3] or { 1, 1, 1 }
    r.l:SetTextColor(1, 1, 1); r.r:SetTextColor(c[1], c[2], c[3])
    if x[3] and x[2] == "" then r.l:SetTextColor(c[1], c[2], c[3]) end
    if x[4] then r.l:SetTextColor(0.85, 0.85, 0.85) end
    r.l:Show(); r.r:Show()
    local h = x[4] and r.l:GetStringHeight()
    y = y - math.max(ROW, (ns.isNum(h) and h + 4) or ROW)
  end
  for i = #list + 1, #win.rows do win.rows[i].l:Hide(); win.rows[i].r:Hide() end
  win:SetHeight(8 - y)
  win:Show()
end
ns._BGHelper = { draw = function() draw(); return win end, game = function() return game end, announce = onAnnounce } -- (tests)

local f = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_ENTERING_WORLD", "ZONE_CHANGED_NEW_AREA", "AREA_POIS_UPDATED", "UPDATE_UI_WIDGET",
  "CHAT_MSG_BG_SYSTEM_ALLIANCE", "CHAT_MSG_BG_SYSTEM_HORDE", "CHAT_MSG_BG_SYSTEM_NEUTRAL", "UPDATE_BATTLEFIELD_SCORE" }) do pcall(f.RegisterEvent, f, e) end
f:SetScript("OnEvent", function(_, event, msg)
  if event:find("^CHAT_MSG_BG_SYSTEM") then
    if not on("bgHelperFlags") then return end
    onAnnounce(msg)
  elseif (event == "AREA_POIS_UPDATED" or event == "UPDATE_UI_WIDGET" or event == "UPDATE_BATTLEFIELD_SCORE") and not game then
    return
  end
  draw()
end)
if ns.ConfortWhen then ns.ConfortWhen({ "bgHelper", "bgHelperBases", "bgHelperFlags", "bgHelperScore", "bgHelperTeams", "bgHelperThreat", "bgHelperMe" }, function() draw() end) end
end
