local ADDON, ns = ...

-- Maître de classe : sorts à apprendre maintenant et aux prochains niveaux, avec leur coût.
-- Données : TrainerData.lua (addon « What's Training? », version Forever, licence MIT).
-- Un sort est « à apprendre » s'il est de ton niveau ou en dessous, pas encore connu, et si ses prérequis
-- (rang précédent, talent, faction, race) sont remplis.

-- Techniques de familier (chasseur) : apprises chez le dresseur de familiers, pas chez le maître de classe.
-- Liste : « What's Training? » (Camelot/HunterPets.lua, licence MIT). Connues : lues dans la fenêtre du dresseur
-- (dans Forever, elle liste les techniques déjà apprises) et dans le message « Vous avez appris… ».
ns.PET_ABILITY = {}
for _, id in ipairs({ 4187, 24545, 4188, 24549, 4189, 24550, 24493, 23992, 24446, 14917, 24492, 24488, 4190, 24551, 24497, 24439, 24447, 4191, 14918, 24552, 24502, 24505, 4192, 24553, 24500, 24444, 24448, 14919, 24503, 24506, 4193, 24554, 4194, 24555, 24501, 24445, 24449, 14920, 24504, 24507, 5041, 24629, 5042, 14921, 24630 }) do ns.PET_ABILITY[id] = true end

local function petKnownDB()
  if not ns.db then return {} end
  ns.db.petKnown = ns.db.petKnown or {}
  local k = ns.charKey or "?"
  ns.db.petKnown[k] = ns.db.petKnown[k] or {}
  return ns.db.petKnown[k]
end
function ns:PetAbilityKnown(id) return petKnownDB()[id] == true end
function ns:PetTrainerSeen() return petKnownDB()._seen end

local parsed = {}
local function entries(class)
  if parsed[class] then return parsed[class] end
  local out = {}
  for row in ((ns.TRAINER or {})[class] or ""):gmatch("[^;]+") do
    local lvl, id, cost, req, talent, fac, race, sk = row:match("^(%d+)|(%d+)|(%d+)|([^|]*)|([^|]*)|([^|]*)|([^|]*)|?([^|]*)$")
    if lvl then
      local reqs = {}
      for r in req:gmatch("%d+") do reqs[#reqs + 1] = tonumber(r) end
      out[#out + 1] = { lvl = tonumber(lvl), id = tonumber(id), cost = tonumber(cost), req = reqs,
        talent = tonumber(talent), fac = fac ~= "" and fac or nil, race = tonumber(race) }
      local skill, need = (sk or ""):match("^(%d+):(%d+)$")
      if skill then out[#out].skill, out[#out].skillLvl = tonumber(skill), tonumber(need) end
    end
  end
  parsed[class] = out
  return out
end
ns.TrainerEntries = entries -- (sorts d'une autre classe : page Sorts à apprendre)

-- Niveau d'une compétence demandée par un sort (Poisons du voleur, What's Training 12.1.0) : la ligne de la fenêtre
-- Compétences porte le nom du sort qui l'apprend ; 0 si elle n'est pas apprise
function ns.TrainerSkillRank(skill)
  local spell = ns.TRAINER_SKILL_SPELL and ns.TRAINER_SKILL_SPELL[skill]
  local name = spell and C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(spell)
  if not ns.isStr(name) then return nil end
  for _, s in ipairs(ns.SkillLines()) do if s.name == name and not s.header then return s.rank end end
  return 0
end

-- Connu du jeu (grimoire du joueur)
local function rawKnown(id)
  if IsPlayerSpell then local ok, v = pcall(IsPlayerSpell, id); if ok and v then return true end end
  if IsSpellKnown then local ok, v = pcall(IsSpellKnown, id); if ok and v then return true end end
  local B = C_SpellBook
  if B and B.IsSpellKnown then local ok, v = pcall(B.IsSpellKnown, id); if ok and v then return true end end
  if B and B.IsSpellInSpellBook then
    local bank = Enum and Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Player or 0
    local ok, v = pcall(B.IsSpellInSpellBook, id, bank, false); if ok and v then return true end
  end
  return false
end
-- Rangs qui remplacent les précédents (guerrier, voleur, druide, paladin : TrainerExtraData.lua) : le jeu oublie l'ancien
-- rang quand tu apprends le suivant ; un rang dépassé compte donc comme connu
local chainOf
local function chains()
  if chainOf then return chainOf end
  chainOf = {}
  local _, class = UnitClass("player")
  for _, l in ipairs((ns.TRAINER_OVERRIDES or {})[class or ""] or {}) do
    for i, id in ipairs(l) do chainOf[id] = { list = l, at = i } end
  end
  return chainOf
end
local function known(id)
  if not id then return true end
  if ns.PET_ABILITY[id] and petKnownDB()[id] then return true end
  if rawKnown(id) then return true end
  local c = chains()[id]
  if c then for i = c.at + 1, #c.list do if rawKnown(c.list[i]) then return true end end end
  return false
end
ns.TrainerKnown = known

function ns:SpellLabel(id)
  local name = (C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(id)) or (GetSpellInfo and GetSpellInfo(id)) or ("Sort " .. id)
  local rank = (C_Spell and C_Spell.GetSpellSubtext and C_Spell.GetSpellSubtext(id)) or (GetSpellSubtext and GetSpellSubtext(id))
  return name, (ns.isStr(rank) and rank ~= "") and rank or nil
end

function ns:SpellIcon(id)
  local t = (C_Spell and C_Spell.GetSpellTexture and C_Spell.GetSpellTexture(id)) or (GetSpellTexture and GetSpellTexture(id))
  return t or "Interface\\Icons\\INV_Misc_QuestionMark"
end

---------------------------------------------------------------------------
-- Sorts et recettes ignorés (clic droit sur les pages) : par personnage, tous les rangs d'un même sort ensemble. Ils
-- sortent des listes, du prix total, des rappels et du bouton « Tout apprendre ».
---------------------------------------------------------------------------
local function ignoreDB()
  if not (ns.db and ns.ConfortChar) then return {} end
  local c = ns.ConfortChar()
  c.trainerIgnore = c.trainerIgnore or {}
  return c.trainerIgnore
end
function ns.TrainerIgnored(id) return id ~= nil and ignoreDB()[id] == true end
local function baseName(id) local n = ns.SpellLabel and (ns:SpellLabel(id)) or nil; return n end
-- Plusieurs d'un coup (titre d'une section de recettes) : un seul rafraîchissement
function ns.TrainerSetIgnored(ids, on)
  local db = ignoreDB()
  for _, id in ipairs(ids) do db[id] = on and true or nil end
  if ns.RefreshHub then pcall(ns.RefreshHub, ns) end
end
-- onlyThis : ce rang seulement (Maj + clic droit), comme « ignorer ce rang » de What's Training
function ns.TrainerToggleIgnore(id, onlyThis)
  if not id then return end
  local db, on = ignoreDB(), not ns.TrainerIgnored(id)
  local _, class = UnitClass("player")
  local name = not onlyThis and type(id) == "number" and baseName(id)
  db[id] = on or nil
  if name then
    for _, e in ipairs(entries(class)) do if baseName(e.id) == name then db[e.id] = on or nil end end
  end
  if ns.RefreshHub then pcall(ns.RefreshHub, ns) end
  return on
end

---------------------------------------------------------------------------
-- Prix chez le maître : réduction de Forever (What's Training, Pricing.lua) : 10 % à Honoré ou mieux avec la ville du
-- maître ; la meilleure ville compte. Pas de réduction du grade 3 en JcJ sur Forever : What's Training 12.1.0 la réserve
-- à Classic Era (Pricing.lua, hasPvpRankDiscount), après relevé des prix sur Forever (1.60.1.70205)
---------------------------------------------------------------------------
local function factionPct(fid, mySide)
  local F = ns.TRAINER_FACTIONS
  local f = F and F.factions and F.factions[fid]
  if not f or f.noRep then return 0 end
  local pct, name, standing = 0, nil, nil
  if C_Reputation and C_Reputation.GetFactionDataByID then
    local ok, d = pcall(C_Reputation.GetFactionDataByID, fid)
    if ok and type(d) == "table" then name, standing = d.name, d.reaction end
  end
  if ns.isNum(standing) and standing >= 6 then pct = 10 end
  return pct, name
end
-- role : la classe (« HUNTER »…) ou « PET » (dresseur de familiers) ; rend le pourcentage et la ville qui le donne
-- Réglage « Réduction chez les maîtres » (comme What's Training) : la meilleure ville (auto), aucune, ou une ville
-- précise (rien si ses maîtres n'enseignent pas ce rôle)
local function cityChoice() return ns.Confort and ns:Confort("trainerCity") or "auto" end
function ns:TrainerDiscount(role)
  local fac = UnitFactionGroup and UnitFactionGroup("player")
  local side = fac == "Alliance" and 1 or (fac == "Horde" and 2 or nil)
  local roles = ns.TRAINER_FACTIONS and ns.TRAINER_FACTIONS.roles or {}
  local mode = cityChoice()
  if mode == "none" then return 0, nil end
  local best, from = 0, nil
  for _, fid in ipairs(roles[role or ""] and roles[role][fac or ""] or {}) do
    if mode == "auto" or tonumber(mode) == fid then
      local p, n = factionPct(fid, side)
      if p > best or (tonumber(mode) == fid and not from) then best, from = p, n end
    end
  end
  return best, from
end
-- Prix d'un sort dans chaque ville qui l'enseigne (infobulle) : { nom, pourcentage, prix }
function ns:TrainerCityPrices(role, cost)
  local fac = UnitFactionGroup and UnitFactionGroup("player")
  local side = fac == "Alliance" and 1 or (fac == "Horde" and 2 or nil)
  local F = ns.TRAINER_FACTIONS or {}
  local out = {}
  for _, fid in ipairs(F.roles and F.roles[role or ""] and F.roles[role][fac or ""] or {}) do
    local f = F.factions and F.factions[fid]
    if f and f.city then
      local p, n = factionPct(fid, side)
      local name = n
      if not ns.isStr(name) and C_Reputation and C_Reputation.GetFactionDataByID then
        local ok, d = pcall(C_Reputation.GetFactionDataByID, fid)
        name = ok and type(d) == "table" and d.name or nil
      end
      if ns.isStr(name) then out[#out + 1] = { name, p, p > 0 and math.floor((cost * (100 - p) + 50) / 100) or cost } end
    end
  end
  table.sort(out, function(a, b) if a[3] ~= b[3] then return a[3] < b[3] end return a[1] < b[1] end)
  return out
end
-- Maître d'armes (PNJ) : réduction de sa ville
function ns:TrainerNpcDiscount(npc)
  local F = ns.TRAINER_FACTIONS
  local fid = F and F.npcs and F.npcs[npc]
  if not fid then return 0 end
  local fac = UnitFactionGroup and UnitFactionGroup("player")
  return factionPct(fid, fac == "Alliance" and 1 or (fac == "Horde" and 2 or nil))
end
local function priced(cost, pct) return pct > 0 and math.floor((cost * (100 - pct) + 50) / 100) or cost end
ns._TrainerPriced = priced -- (tests)

---------------------------------------------------------------------------
-- Grimoires du démoniste (TrainerExtraData.lua) : appris si le démon présent connaît le sort, ou si tu l'as marqué
-- toi-même (clic sur la ligne)
---------------------------------------------------------------------------
local function tomeDB()
  if not (ns.db and ns.ConfortChar) then return {} end
  local c = ns.ConfortChar()
  c.tomesLearned = c.tomesLearned or {}
  return c.tomesLearned
end
local tomes
local function tomeList()
  if tomes then return tomes end
  tomes = {}
  for _, row in ipairs(ns.WARLOCK_TOMES or {}) do
    local lvl, item, cost, fam, spell = row:match("^(%d+)|(%d+)|(%d+)|(%a+)|(%d*)$")
    if lvl then
      tomes[#tomes + 1] = { key = "tome:" .. item .. ":" .. fam, lvl = tonumber(lvl), item = tonumber(item), cost = tonumber(cost),
        family = fam, spell = tonumber(spell), tome = true }
    end
  end
  return tomes
end
ns.TomeList = tomeList
function ns.TomeLearned(t) return t and tomeDB()[t.key] and true or false end
function ns.TomeToggle(t)
  if not t then return end
  tomeDB()[t.key] = (not ns.TomeLearned(t)) or nil
  if ns.RefreshHub then pcall(ns.RefreshHub, ns) end
end
-- Grimoires d'un objet (infobulle : ConfortUsages.lua)
local tomeByItem
function ns.TomesOfItem(item)
  if not tomeByItem then
    tomeByItem = {}
    for _, t in ipairs(tomeList()) do tomeByItem[t.item] = tomeByItem[t.item] or {}; table.insert(tomeByItem[t.item], t) end
  end
  return tomeByItem[item]
end
-- Démon présent : chaque grimoire dont il connaît le sort est noté comme appris (règle de What's Training). Succube et
-- incube lisent le même grimoire : la succube est la créature 1863, tout autre démon qui connaît ce sort est l'incube.
local SUCCUBUS = 1863
function ns:ScanDemonSpells()
  local _, class = UnitClass("player")
  local B = C_SpellBook
  if class ~= "WARLOCK" or not (B and B.IsSpellInSpellBook and UnitExists and UnitExists("pet")) then return end
  local guid = UnitGUID and UnitGUID("pet")
  if issecretvalue and issecretvalue(guid) then return end
  local npc = type(guid) == "string" and tonumber((select(6, strsplit("-", guid)))) or nil
  local bank = Enum and Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Pet or 1
  local db, changed = tomeDB(), false
  for _, t in ipairs(tomeList()) do
    if t.spell and not db[t.key] then
      local ok, v = pcall(B.IsSpellInSpellBook, t.spell, bank, false)
      local sayaad = t.family == "Succubus" or t.family == "Incubus"
      if ok and v and (not sayaad or (t.family == "Succubus") == (npc == SUCCUBUS)) then db[t.key], changed = true, true end
    end
  end
  return changed
end
do
  local f = CreateFrame("Frame")
  f:RegisterEvent("PLAYER_LOGIN")
  f:SetScript("OnEvent", function(self, event, unit)
    if event == "PLAYER_LOGIN" then
      local _, class = UnitClass("player")
      if class ~= "WARLOCK" then self:UnregisterAllEvents() return end
      for _, ev in ipairs({ "UNIT_PET", "PET_BAR_UPDATE" }) do pcall(self.RegisterEvent, self, ev) end
    elseif event == "UNIT_PET" and unit ~= "player" then return end
    if self.wait then return end
    self.wait = true
    C_Timer.After(1, function() self.wait = false; pcall(ns.ScanDemonSpells, ns) end)
  end)
end

---------------------------------------------------------------------------
-- Tout ce que le maître (et le reste) peut encore t'apprendre
--   now : maintenant · soon : dans les « ahead » prochains niveaux · later : plus tard · blocked : de ton niveau, mais
--   un talent ou le rang précédent manque (_why, aussi noté sur les sorts à venir qui demandent un talent)
--   pet / petLater : techniques de familier, maintenant et bientôt (plus loin : later) · quests : sorts appris par
--   une quête de classe · tomes : grimoires du démoniste · known : déjà appris (spent : leur prix) · ignored
--   cost : prix de « now » avec ta réduction (base : sans) · pct, from : réduction et ville qui la donne
---------------------------------------------------------------------------
function ns:TrainerPlan(ahead)
  ahead = ahead or 6
  local _, class = UnitClass("player")
  local level = UnitLevel("player") or 1
  local _, _, raceID = UnitRace("player")
  local fac = UnitFactionGroup and UnitFactionGroup("player")
  fac = fac == "Alliance" and "A" or (fac == "Horde" and "H" or nil)
  local pct, from = self:TrainerDiscount(class)
  local petPct = self:TrainerDiscount("PET")
  local P = { now = {}, soon = {}, later = {}, blocked = {}, pet = {}, petLater = {}, quests = {}, tomes = {}, known = {}, ignored = {},
    cost = 0, base = 0, spent = 0, petCost = 0, pct = pct, from = from, petPct = petPct, tomesKnown = 0 }
  local all = entries(class)
  local learnable = {}
  -- Deux passes : un rang peut dépendre d'un rang du même niveau qui sera appris en même temps
  for _, e in ipairs(all) do
    e._fits = (not e.fac or e.fac == fac) and (not e.race or e.race == raceID)
    e._known = e._fits and known(e.id)
    if e._fits and not e._known and e.lvl <= level and not (e.talent and not known(e.talent)) then learnable[e.id] = true end
  end
  for _, e in ipairs(all) do
    e._why = nil
    if not e._fits then -- (autre camp ou autre race)
    elseif e._known then
      P.known[#P.known + 1] = e; P.spent = P.spent + e.cost
    elseif ns.TrainerIgnored(e.id) then
      P.ignored[#P.ignored + 1] = e
    else
      local reqOk, missing = true, nil
      for _, r in ipairs(e.req) do if not known(r) and not learnable[r] then reqOk, missing = false, r end end
      if e.talent and not known(e.talent) then e._why = { "talent", e.talent } end
      if not e._why and e.skill then
        local rank = ns.TrainerSkillRank(e.skill)
        if rank and rank < e.skillLvl then e._why = { "skill", e.skill, e.skillLvl } end
      end
      if ns.PET_ABILITY[e.id] then
        if e.lvl <= level and reqOk then P.pet[#P.pet + 1] = e; P.petCost = P.petCost + priced(e.cost, petPct)
        elseif e.lvl <= level + ahead then P.petLater[#P.petLater + 1] = e
        else P.later[#P.later + 1] = e end
      elseif e._why and e.lvl <= level then
        P.blocked[#P.blocked + 1] = e
      elseif e.lvl <= level then
        if reqOk then
          P.now[#P.now + 1] = e; P.cost = P.cost + priced(e.cost, pct); P.base = P.base + e.cost
        else
          e._why = { "rank", missing }
          P.blocked[#P.blocked + 1] = e
        end
      elseif e.lvl <= level + ahead then P.soon[#P.soon + 1] = e
      else P.later[#P.later + 1] = e end
    end
  end
  -- Sorts appris par une quête de classe (ta race)
  for id, rows in pairs((ns.TRAINER_QUESTS or {})[class or ""] or {}) do
    if not known(id) then
      for _, row in ipairs(rows) do
        local races, lvl, areas, quests = row:match("^([^|]*)|(%d+)|([^|]*)|([^|]*)$")
        local mine = false
        for r in (races or ""):gmatch("%d+") do if tonumber(r) == raceID then mine = true end end
        if mine then
          local q = { id = id, lvl = tonumber(lvl), areas = {}, quests = {}, quest = true }
          for a in areas:gmatch("%d+") do q.areas[#q.areas + 1] = tonumber(a) end
          for x in quests:gmatch("%d+") do q.quests[#q.quests + 1] = tonumber(x) end
          if ns.TrainerIgnored(id) then P.ignored[#P.ignored + 1] = q else P.quests[#P.quests + 1] = q end
          break
        end
      end
    end
  end
  -- Grimoires (démoniste)
  if class == "WARLOCK" then
    for _, t in ipairs(tomeList()) do
      if ns.TomeLearned(t) then P.tomesKnown = P.tomesKnown + 1
      elseif ns.TrainerIgnored(t.key) then P.ignored[#P.ignored + 1] = t
      else P.tomes[#P.tomes + 1] = t end
    end
  end
  local function byLevel(a, b) if a.lvl ~= b.lvl then return a.lvl < b.lvl end return tostring(a.id or a.key) < tostring(b.id or b.key) end
  for _, k in ipairs({ "now", "soon", "later", "blocked", "pet", "petLater", "quests", "tomes", "known", "ignored" }) do table.sort(P[k], byLevel) end
  return P
end

-- now : à apprendre maintenant ; soon : aux prochains niveaux (jusqu'à +ahead) ; prix avec ta réduction
function ns:TrainerList(ahead)
  local P = self:TrainerPlan(ahead or 4)
  return P.now, P.soon, P.cost, P.pet, P.petCost, P
end
ns.TrainerPriced = priced

-- Dresseur de familiers ouvert : chaque technique listée est connue
function ns:ReadPetTrainer()
  if not (C_Trainer and C_Trainer.GetTrainerType and Enum and Enum.TrainerType and C_TooltipInfo and C_TooltipInfo.GetTrainerService) then return end
  local okT, kind = pcall(C_Trainer.GetTrainerType)
  if not (okT and kind == Enum.TrainerType.Pet) then return end
  local d = petKnownDB()
  for i = 1, (GetNumTrainerServices and GetNumTrainerServices()) or 0 do
    local ok, tip = pcall(C_TooltipInfo.GetTrainerService, i)
    if ok and type(tip) == "table" and tonumber(tip.id) then d[tonumber(tip.id)] = true end
  end
  d._seen = time()
end

-- « Vous avez appris : [lien] » : une technique de familier apprise
function ns:OnLearnMessage(msg)
  if type(msg) ~= "string" then return end
  if issecretvalue and issecretvalue(msg) then return end
  local id = tonumber(msg:match("|Hspell:(%d+)"))
  if id and ns.PET_ABILITY[id] then petKnownDB()[id] = true end
end

-- Au passage de niveau : rappel à l'écran
function ns:TrainerLevelUp()
  if self.opts and self.opts.trainerAlert == false then return end
  C_Timer.After(2, function()
    local now, _, cost = ns:TrainerList(0)
    if #now > 0 then
      ns.NoticeAuto(string.format("|cffffd100Maître de classe|r : %d sort%s à apprendre (%s). Détail : /wfo maitre",
        #now, #now > 1 and "s" or "", ns.MoneyText(cost)))
    end
  end)
end
