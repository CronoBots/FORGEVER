-- FORGEVER — Chasseur (sorti de ConfortFamilier.lua le 18/12/2026, module FORGEVER_Familiers) : réglages « Chasseur »,
-- techniques de familier à apprendre autour de toi, familles de tes familiers (écurie). Comportement étudié dans OneForAll
-- (GPL-3), écrit pour FORGEVER. Bêtes, rangs et sorts : ConfortFamilierData.lua.
local ADDON, ns = "FORGEVER", FORGEVER_NS -- (module Familiers : la table partagée de FORGEVER, Data.lua)

local function notHunter() return not ns:IsHunter() end
ns.ConfortDefine("classe", "Familier", {
  { key = "petTeach", label = "Bêtes qui enseignent une technique", desc = "Te prévient quand une bête proche connaît un rang que ton familier peut apprendre.", def = false, hide = notHunter,
    ofa = ".petTeachAlerts", ofaDef = true }, -- (OneForAllDB.petTeachAlerts, allumé là-bas tant qu'on ne l'a pas coupé)
  { key = "petTeachLower", parent = "petTeach", label = "Tous les rangs qui te manquent", desc = "Aussi ceux en dessous de ton meilleur rang, et les techniques peu utiles.", def = false, ofa = "petAlertLower", hide = notHunter },
  { key = "petTrack", label = "Traque des bêtes rares", desc = "Une petite carte quand une bête rare à apprivoiser est près de toi, et la dernière fois que tu l'as vue. Les bêtes que tu suis le font toujours.", def = false, hide = notHunter },
  { key = "petSound", label = "Un son avec ces petites cartes", desc = "Quand une bête rare, ou une bête qui enseigne une technique, est près de toi.", def = true, hide = notHunter },
  { key = "petDots", label = "Bêtes rares sur la carte", desc = "Des points lumineux sur la carte du monde, partout où une bête rare peut apparaître. Les bêtes que tu suis y sont toujours.", def = false, hide = notHunter },
  { key = "petTip", label = "Fiche des bêtes au survol", desc = "Sous la souris : le temps entre deux attaques d'une bête à apprivoiser et les rangs qu'elle enseigne, connus ou non.", def = false, hide = notHunter },
  { key = "petAlert", opt = "petAlert", label = "Rappel pour nourrir le familier", desc = "Une petite icône quand il a faim, en instance ou en combat dans le monde. Hors combat, un clic le nourrit avec ce que tu as dans tes sacs.", hide = notHunter },
})

local function str(v) return ns.isStr(v) and v ~= "" and v or nil end
local function num(v) return ns.isNum(v) and v or nil end
local function now() return GetTime and GetTime() or 0 end

---------------------------------------------------------------------------
-- Familles de tes familiers (l'actif et ceux de l'écurie), gardées par personnage
---------------------------------------------------------------------------
-- Le jeu donne la famille dans sa langue : retrouvée par son nom dans chacune (CreatureFamily du client de Forever, 01/01/2027)
local FAMILY = {}
for en, fr in pairs({ Bat = "Chauve-souris", Bear = "Ours", ["Bird of Prey"] = "Oiseau de proie", Boar = "Sanglier", ["Carrion Bird"] = "Charognard",
  Cat = "Félin", ["Core Hound"] = "Chien du Magma", Crab = "Crabe", Crocolisk = "Crocilisque", Fox = "Renard", Gorilla = "Gorille", Hyena = "Hyène",
  Raptor = "Raptor", Scorpid = "Scorpide", Spider = "Araignée", Tallstrider = "Haut-trotteur", Turtle = "Tortue", ["Wind Serpent"] = "Serpent des vents", Wolf = "Loup" }) do
  FAMILY[ns.Fold(fr)], FAMILY[ns.Fold(en)] = en, en
end
for en, l in pairs({
  ["Wolf"] = "Lobo|Волк", ["Cat"] = "Katze|Felino|Gato|Кошка", ["Spider"] = "Spinne|Araña|Aranha|Паук",
  ["Bear"] = "Bär|Oso|Urso|Медведь", ["Boar"] = "Eber|Jabalí|Javali|Вепрь", ["Crocolisk"] = "Krokilisk|Crocolisco|Кроколиск",
  ["Carrion Bird"] = "Aasvogel|Carroñero|Ave Carniceira|Падальщик", ["Crab"] = "Krebs|Cangrejo|Caranguejo|Краб", ["Gorilla"] = "Gorila|Горилла",
  ["Raptor"] = "Ящер", ["Tallstrider"] = "Weitschreiter|Zancudo|Zancaalta|Moa|Долгоног", ["Scorpid"] = "Skorpid|Escórpido|Escorpídeo|Скорпид",
  ["Turtle"] = "Schildkröte|Tortuga|Tartaruga|Черепаха", ["Bat"] = "Fledermaus|Murciélago|Morcego|Летучая мышь", ["Hyena"] = "Hyäne|Hiena|Гиена",
  ["Bird of Prey"] = "Raubvogel|Ave rapaz|Ave de Rapina|Сова", ["Wind Serpent"] = "Windnatter|Serpiente alada|Serpente Alada|Крылатый змей", ["Core Hound"] = "Kernhund|Can del Núcleo|Cão-magma|Гончая недр",
  ["Fox"] = "Fuchs|Zorro|Raposa|Лиса" }) do
  for w in l:gmatch("[^|]+") do FAMILY[ns.Fold(w)] = en end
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
    local k = family((UnitCreatureFamily("pet")))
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
-- Le familier qui empêche d'apprivoiser : celui qui est avec toi, sinon celui que tu as renvoyé (actif à l'écurie : il
-- compte encore). → son nom, présent ou non
function ns.PetInTheWay()
  if UnitExists and UnitExists("pet") then return str((UnitName("pet"))) or ns.FrEn("ton familier", "your pet"), true end
  for _, p in ipairs(ns.ConfortChar().petStable or {}) do if p.active then return p.name, false end end
end
-- (abandonné loin de l'écurie : la liste lue là-bas le croirait encore à toi)
if hooksecurefunc and C_PetInfo and type(C_PetInfo.PetAbandon) == "function" then
  hooksecurefunc(C_PetInfo, "PetAbandon", function()
    local l = ns.ConfortChar().petStable or {}
    for i = #l, 1, -1 do if l[i].active then table.remove(l, i) end end
  end)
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

-- Livre du familier présent : [nom de technique] = rang ; nil quand il n'est pas là ou que le jeu ne le dit pas
function ns.PetBook()
  local B = C_SpellBook
  if not (B and B.HasPetSpells and B.GetSpellBookItemInfo and UnitExists and UnitExists("pet")) then return nil end
  local ok, n = pcall(B.HasPetSpells)
  n = ok and num(n) or 0
  if n == 0 then return nil end
  local bank, out = Enum and Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Pet or 1, {}
  for i = 1, n do
    local ok2, it = pcall(B.GetSpellBookItemInfo, i, bank)
    if ok2 and type(it) == "table" and str(it.name) then out[it.name] = math.max(out[it.name] or 0, tonumber((str(it.subName) or ""):match("%d+")) or 1) end
  end
  return out
end

---------------------------------------------------------------------------
-- Alerte : une petite carte, dix secondes
---------------------------------------------------------------------------
local card, hideTurn = nil, 0
local pausedUntil = 0
local function cardButton(c, label, w)
  local b = ns.TrFS(CreateFrame("Button", nil, c, "UIPanelButtonTemplate"))
  b:SetSize(w, 20); b:SetText(label)
  if ns.Theme and ns.Theme.button then ns.Theme.button(b) end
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
    ns.Notice(string.format(ns.FrEn("%s : plus d'alerte. Tu peux la remettre dans Familiers › Techniques et rangs.", "%s: no more alerts. You can turn it back on in Pets › Abilities and ranks."), c.spell or c.key))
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
    if btn == "RightButton" and self.key then
      pausedUntil = now() + 900
      ns.Notice("Techniques de familier : plus d'alerte pendant 15 minutes.")
    end
    self:Hide()
  end)
  c:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
    ns.TrAdd(GameTooltip, self.key and "Clic : fermer · Clic droit : pause de 15 minutes · Glisser : déplacer" or "Clic : fermer · Glisser : déplacer", 0.75, 0.75, 0.75, true)
    GameTooltip:Show()
  end)
  c:SetScript("OnLeave", function() GameTooltip:Hide() end)
  return c
end
-- who : la bête à cibler ; key, spell : la technique (nom anglais, nom du jeu) pour « Ignorer »
local function showCard(title, sub, icon, who, key, spell)
  card = card or newCard()
  card.who, card.key, card.spell = who, key, spell
  card.ignore:SetShown(key ~= nil)
  local s, a = ns.Theme.skin(), ns.Theme.accent()
  card.box:SetColors(s.bg, a, 0.95); card.title:SetTextColor(a[1], a[2], a[3]); card.sub:SetTextColor(s.text[1], s.text[2], s.text[3])
  card.icon:SetTexture(icon); card.title:SetText(title); card.sub:SetText(sub)
  card:Show()
  if ns:ConfortOn("petSound") and PlaySound and SOUNDKIT and SOUNDKIT.IG_QUEST_LOG_OPEN then pcall(PlaySound, SOUNDKIT.IG_QUEST_LOG_OPEN) end
  hideTurn = hideTurn + 1
  local mine = hideTurn
  -- Partie après dix secondes, pas sous la souris (le temps de cliquer un bouton)
  local function later() if mine == hideTurn then if card:IsMouseOver() == true then C_Timer.After(2, later) else card:Hide() end end end
  C_Timer.After(10, later)
end
ns._PetShowCard = showCard -- (traque des bêtes : FamilierTraque.lua)
ns._PetTeachCard = function() return card end -- (tests)

-- Quête d'apprivoisement du niveau 10 : avec sa baguette dans les sacs, le familier est prêté, pas de conseil
local RODS = { 15908, 15911, 15913, 15914, 15915, 15916, 15917, 15919, 15920, 15921, 15922, 15923 }
local function rodInBags()
  for _, id in ipairs(RODS) do if ns.ConfortItemCount(id) > 0 then return true end end
  return false
end
local function topRank(key)
  for _, a in ipairs(ns.PET_ABILITIES or {}) do if a[1] == key then return ns.PetTopRank(a) end end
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
      -- (seulement le plus haut rang possible à ton niveau, 22/12/2026)
      if ((rank > mine and rank == topRank(a.key)) or (all and not knows(a, rank))) and (not best or rank > best.rank) then best = { a = a, rank = rank, mine = mine, who = who } end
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
