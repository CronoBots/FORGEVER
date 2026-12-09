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
    local lvl, id, cost, req, talent, fac, race = row:match("^(%d+)|(%d+)|(%d+)|([^|]*)|([^|]*)|([^|]*)|([^|]*)$")
    if lvl then
      local reqs = {}
      for r in req:gmatch("%d+") do reqs[#reqs + 1] = tonumber(r) end
      out[#out + 1] = { lvl = tonumber(lvl), id = tonumber(id), cost = tonumber(cost), req = reqs,
        talent = tonumber(talent), fac = fac ~= "" and fac or nil, race = tonumber(race) }
    end
  end
  parsed[class] = out
  return out
end

local function known(id)
  if ns.PET_ABILITY[id] and petKnownDB()[id] then return true end
  if not id then return true end
  if IsPlayerSpell then local ok, v = pcall(IsPlayerSpell, id); if ok and v then return true end end
  if IsSpellKnown then local ok, v = pcall(IsSpellKnown, id); if ok and v then return true end end
  if C_SpellBook and C_SpellBook.IsSpellKnown then local ok, v = pcall(C_SpellBook.IsSpellKnown, id); if ok and v then return true end end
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

-- now : à apprendre maintenant ; soon : aux prochains niveaux (jusqu'à +ahead)
function ns:TrainerList(ahead)
  local _, class = UnitClass("player")
  local level = UnitLevel("player") or 1
  local _, _, raceID = UnitRace("player")
  local fac = UnitFactionGroup and UnitFactionGroup("player")
  fac = fac == "Alliance" and "A" or (fac == "Horde" and "H" or nil)
  local all = entries(class)
  local learnable = {}
  local now, soon, costNow = {}, {}, 0
  local petNow, petCost = {}, 0
  -- Deux passes : un rang peut dépendre d'un rang du même niveau qui sera appris en même temps
  for _, e in ipairs(all) do
    local ok = (not e.fac or e.fac == fac) and (not e.race or e.race == raceID)
    if ok and e.talent and not known(e.talent) then ok = false end
    if ok and not known(e.id) then e._ok = true else e._ok = false end
    if e._ok and e.lvl <= level then learnable[e.id] = true end
  end
  for _, e in ipairs(all) do
    if e._ok then
      local reqOk = true
      for _, r in ipairs(e.req) do if not known(r) and not learnable[r] then reqOk = false end end
      if ns.PET_ABILITY[e.id] then
        if e.lvl <= level and reqOk then petNow[#petNow + 1] = e; petCost = petCost + e.cost end
      elseif e.lvl <= level then
        if reqOk then now[#now + 1] = e; costNow = costNow + e.cost end
      elseif e.lvl <= level + (ahead or 4) then
        soon[#soon + 1] = e
      end
    end
  end
  table.sort(now, function(a, b) if a.lvl ~= b.lvl then return a.lvl < b.lvl end return a.id < b.id end)
  table.sort(soon, function(a, b) if a.lvl ~= b.lvl then return a.lvl < b.lvl end return a.id < b.id end)
  table.sort(petNow, function(a, b) if a.lvl ~= b.lvl then return a.lvl < b.lvl end return a.id < b.id end)
  return now, soon, costNow, petNow, petCost
end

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

-- Au passage de niveau : rappel dans le chat
function ns:TrainerLevelUp()
  if self.opts and self.opts.trainerAlert == false then return end
  C_Timer.After(2, function()
    local now, _, cost = ns:TrainerList(0)
    if #now > 0 then
      ns.Print(string.format("|cffffd100Maître de classe|r : %d sort%s à apprendre (%s). Détail : /wfo maitre",
        #now, #now > 1 and "s" or "", ns.MoneyText(cost)))
    end
  end)
end
