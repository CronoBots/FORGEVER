local ADDON, ns = ...

-- Maître de métier : pour chacun de tes métiers, les recettes à apprendre maintenant chez le maître (et leur coût),
-- le rang suivant, ce qui arrive aux prochains points de compétence, et les recettes à trouver ailleurs (vendeurs,
-- quêtes, butin, réputation) avec leurs zones. Les recettes qui fabriquent une amélioration pour ta spé sont signalées.
-- Données : RecipesData.lua (addon « What's Training? », version Forever, licence MIT).

local SOURCE_FR = { t = "maître", v = "vendeur", q = "quête", d = "butin", r = "réputation", w = "monde", f = "pêche", c = "conteneur",
  p = "vol à la tire", x = "fabriquée" }
local STANDING_FR = { [4] = "neutre", [5] = "amical", [6] = "honoré", [7] = "révéré", [8] = "exalté" }
local RANK_FR = { Apprentice = "Apprenti", Journeyman = "Compagnon", Expert = "Expert", Artisan = "Artisan", Master = "Maître" }
ns.PROF_SOURCE_FR = SOURCE_FR

local parsed = {}
local function split(s, sep)
  local t = {}
  for x in ((s or "") .. sep):gmatch("(.-)" .. sep:gsub("%p", "%%%0")) do t[#t + 1] = x end
  return t
end

local NONE = {} -- liste vide commune : jamais modifiée
local function recipes(skillLine)
  if parsed[skillLine] then return parsed[skillLine] end
  local out = {}
  for _, raw in ipairs((ns.RECIPES or {})[skillLine] or {}) do
    local f = split(raw, "|")
    local r = { spell = tonumber(f[1]), skill = tonumber(f[2]) or 0, creates = tonumber(f[3]), teach = tonumber(f[4]),
      src = f[5] or "", cost = tonumber(f[6]), level = tonumber(f[7]), rank = f[8] ~= "" and f[8] or nil,
      bound = f[9] == "1", side = f[10] ~= "" and f[10] or nil, favor = tonumber(f[12]), auto = f[15] == "1",
      rep = {}, vendors = {}, quests = {} }
    for p in (f[11] or ""):gmatch("[^,]+") do
      local fid, st = p:match("^(%d+):(%d+)$")
      if fid then r.rep[#r.rep + 1] = { id = tonumber(fid), standing = tonumber(st) } end
    end
    for p in (f[13] or ""):gmatch("[^,]+") do
      local npc, areas, fac = p:match("^(%d*):([^:]*):(%a?)$")
      if npc then r.vendors[#r.vendors + 1] = { npc = tonumber(npc), areas = areas, fac = fac ~= "" and fac or nil } end
    end
    for p in (f[14] or ""):gmatch("[^,]+") do
      local id, area, fac, lvl = p:match("^(%d+):([^:]*):(%a?):(%d*)$")
      if id then r.quests[#r.quests + 1] = { id = tonumber(id), area = tonumber(area), fac = fac ~= "" and fac or nil, level = tonumber(lvl) } end
    end
    -- Recette que seule une faction peut obtenir (rien que des marchands et des quêtes de cette faction) : retirée des
    -- recettes à apprendre de l'autre, comme What's Training le fait par défaut (26 recettes de l'Alliance, 20 de la
    -- Horde) ; le livre de recettes la garde, avec « côté Alliance » ou « côté Horde »
    if not r.side and r.src ~= "" and not r.src:find("[^vq]") then
      local only, open = nil, (r.src:find("v", 1, true) and #r.vendors == 0) or (r.src:find("q", 1, true) and #r.quests == 0)
      for _, l in ipairs({ r.vendors, r.quests }) do
        for _, x in ipairs(l) do
          if not x.fac or (only and only ~= x.fac) then open = true else only = x.fac end
        end
      end
      if only and not open then r.onlySide = only end
    end
    if #r.rep == 0 then r.rep = NONE end
    if #r.vendors == 0 then r.vendors = NONE end
    if #r.quests == 0 then r.quests = NONE end
    out[#out + 1] = r
  end
  parsed[skillLine] = out
  return out
end
ns.ProfessionRecipes = recipes

-- Tes métiers : { name, rank, max, skillLine, icon }
function ns:MyProfessions()
  local out = {}
  if not (GetProfessions and GetProfessionInfo) then return out end
  local ok0, a, b, c, d, e, f = pcall(GetProfessions)
  if not ok0 then return out end
  for _, p in ipairs({ a or false, b or false, c or false, d or false, e or false, f or false }) do
    if p then
      local ok, name, icon, rank, max, _, _, skillLine = pcall(GetProfessionInfo, p)
      if ok and name and skillLine and ns.RECIPES and ns.RECIPES[skillLine] then
        out[#out + 1] = { name = name, icon = icon, rank = rank or 0, max = max or 0, skillLine = skillLine }
      end
    end
  end
  return out
end

-- Nom français d'un métier, celui des données (« Leatherworking » du client anglais : « Travail du cuir »)
function ns.DataProfName(p)
  local n = ns.RecipeLineName and ns.RecipeLineName(p.skillLine) or ""
  return n ~= "" and n or p.name
end

-- Recettes qu'un maître n'enseigne qu'à un camp (What's Training? 12.1.1, MIT, Crafting/RecipeSources/Index.lua,
-- « sourceSides ») : ailes de busard (4094) chez Slagg pour la Horde, fer en or et mithril en vrai-argent (11479, 11480)
-- chez les maîtres des mineurs de l'Alliance
local TRAINER_SIDE = { [4094] = "H", [11479] = "A", [11480] = "A" }
ns.TRAINER_SIDE = TRAINER_SIDE
local function myFaction()
  local f = UnitFactionGroup and UnitFactionGroup("player")
  return f == "Alliance" and "A" or (f == "Horde" and "H" or nil)
end

local function isKnown(r)
  if r.auto then return true end
  return ns.TrainerKnown and ns.TrainerKnown(r.spell) or false
end

-- Zones (noms dans la langue du jeu) où acheter ou obtenir la recette, pour ta faction
local function areaName(id)
  id = tonumber(id)
  if not id or id <= 0 then return nil end
  return ns.ZoneName and ns.ZoneName(id) or nil
end
function ns:RecipeWhere(r)
  local fac, seen, out = myFaction(), {}, {}
  local function add(a) local n = areaName(a); if n and not seen[n] then seen[n] = true; out[#out + 1] = n end end
  for _, v in ipairs(r.vendors) do
    if not v.fac or v.fac == fac then for a in tostring(v.areas):gmatch("%-?%d+") do add(a) end end
  end
  for _, q in ipairs(r.quests) do if not q.fac or q.fac == fac then add(q.area) end end
  return out
end

-- Emplacement de l'objet fabriqué : nil ou "" = tous ; "jewel", "weapon", "other" ; sinon INVTYPE_…
local WEAPON = { INVTYPE_WEAPON = true, INVTYPE_WEAPONMAINHAND = true, INVTYPE_WEAPONOFFHAND = true, INVTYPE_2HWEAPON = true,
  INVTYPE_SHIELD = true, INVTYPE_HOLDABLE = true, INVTYPE_RANGED = true, INVTYPE_RANGEDRIGHT = true, INVTYPE_THROWN = true, INVTYPE_RELIC = true }
local JEWEL = { INVTYPE_NECK = true, INVTYPE_FINGER = true, INVTYPE_TRINKET = true }
function ns.RecipeSlotIs(r, slot)
  if not slot or slot == "" then return true end
  local d = r.creates and ns.DBItem and ns.DBItem(r.creates)
  local loc = d and d.loc
  if not loc and r.creates and C_Item and C_Item.GetItemInfoInstant then
    local ok, _, _, _, l = pcall(C_Item.GetItemInfoInstant, r.creates)
    if ok and ns.isStr(l) and l ~= "" then loc = l end
  end
  if loc == "INVTYPE_ROBE" then loc = "INVTYPE_CHEST" end
  if slot == "weapon" then return WEAPON[loc] or false end
  if slot == "jewel" then return JEWEL[loc] or false end
  if slot == "other" then return not loc or not (WEAPON[loc] or JEWEL[loc] or loc:find("^INVTYPE_")) end
  return loc == slot
end
-- Toutes les recettes de faveur d'un métier, de ton camp, connues comprises : { { r, known }, … } (page Métiers, source
-- « Faveur des marchands » : les connues y sont marquées)
function ns:FavorRecipes(p)
  local fac, out = myFaction(), {}
  for _, r in ipairs(recipes(p.skillLine)) do
    if r.favor and (not r.side or not fac or r.side == fac) and not (r.onlySide and fac and r.onlySide ~= fac) then
      out[#out + 1] = { r = r, known = isKnown(r) and true or false }
    end
  end
  return out
end
-- Marchands qui vendent ces recettes, de ton camp : { id, name, place, map, x, y, count }, ceux de ta carte d'abord
function ns.RecipeVendorsOf(rows)
  local fac, by, out = myFaction(), {}, {}
  for _, r in ipairs(rows or {}) do
    for _, v in ipairs(r.vendors or {}) do
      if v.npc and (not v.fac or not fac or v.fac == fac) then
        local e = by[v.npc]
        if not e then
          local n = ns.RecipeNpc and ns.RecipeNpc(v.npc)
          if n and n.side and fac and n.side ~= fac then e = false
          else
            e = { id = v.npc, name = n and n.name or ("PNJ " .. v.npc), place = n and n.place or nil,
              map = n and n.map, x = n and n.x, y = n and n.y, count = 0 }
            out[#out + 1] = e
          end
          by[v.npc] = e
        end
        if e then e.count = e.count + 1 end
      end
    end
  end
  local here = C_Map and C_Map.GetBestMapForUnit and select(2, pcall(C_Map.GetBestMapForUnit, "player"))
  table.sort(out, function(a, b)
    local ha, hb = a.map == here, b.map == here
    if ha ~= hb then return ha end
    if a.count ~= b.count then return a.count > b.count end
    return a.name < b.name
  end)
  return out
end

function ns:RecipeName(r)
  local name = r.spell and ((C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(r.spell)) or (GetSpellInfo and GetSpellInfo(r.spell)))
  if (not ns.isStr(name) or name == "") and r.creates then
    local GetInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo
    local ok, n = pcall(GetInfo, r.creates)
    if ok and ns.isStr(n) then name = n end
  end
  if r.rank then return (RANK_FR[r.rank] or r.rank) .. (ns.isStr(name) and (" (" .. name .. ")") or "") end
  return ns.isStr(name) and name or ("Recette " .. (r.spell or "?"))
end

-- Réputation requise : texte et « remplie ? »
function ns:RecipeRep(r)
  if #r.rep == 0 then return nil, true end
  local parts, ok = {}, false
  local fac = myFaction()
  for _, x in ipairs(r.rep) do
    local name = ns.FactionName(x.id) or ("faction " .. x.id)
    local cur = ns.FactionStanding and ns:FactionStanding(x.id)
    if cur and cur >= x.standing then ok = true end
    parts[#parts + 1] = name .. " " .. (STANDING_FR[x.standing] or ("niveau " .. x.standing))
  end
  return table.concat(parts, " ou "), ok
end

-- Gain pour ta spé si la recette fabrique un objet de la base (amélioration)
function ns:RecipeGain(r)
  if not (r.creates and ns.DBItem) then return nil end
  local d = ns.DBItem(r.creates)
  if not d or not self:CanWear(d) then return nil end
  local diff, pct = self:UpgradeGain("wfo:" .. r.creates)
  if diff and diff > 0.05 then return diff, pct end
  return nil
end

-- Recettes que tu ne connais pas et qui sont en vente (24/12/2026) : celles de tes métiers, à ta portée (compétence
-- atteinte ou dans les 25 prochains points), dont le patron a un prix lu depuis moins d'un jour à l'hôtel des ventes et
-- que tu n'as pas déjà dans tes sacs ou ta banque. { id (le patron), spell, prof, skill, ready, price, gain }, ce que tu
-- peux apprendre tout de suite d'abord, puis ce qui t'améliore, puis le moins cher.
function ns:RecipesOnSale()
  -- (la page se redessine souvent : le même résultat sert cinq secondes, et jusqu'à la prochaine lecture des prix)
  local stamp = tostring((self.AHData and (self:AHData() or {}).t) or 0)
  local c = self._ros
  if c and c.stamp == stamp and (GetTime and GetTime() or 0) - c.at < 5 then return c.out end
  local out, seen, now = {}, {}, time()
  for _, p in ipairs(self:MyProfessions() or {}) do
    local ok, plan = pcall(self.ProfessionPlan, self, p, 25)
    if ok and type(plan) == "table" then
      for _, k in ipairs({ "elsewhere", "otherSide", "now", "soon" }) do
        for _, r in ipairs(plan[k] or {}) do
          if ns.isNum(r.teach) and not seen[r.teach] then
            seen[r.teach] = true
            -- (en vente à la dernière lecture, pas « dernier prix connu » : une recette partie n'est plus annoncée)
            local price, t = self:AHOnSaleNow(r.teach)
            if ns.isNum(price) and price > 0 and ns.isNum(t) and now - t < 86400 and (self:OwnedCount(r.teach) or 0) == 0 then
              out[#out + 1] = { id = r.teach, spell = r.spell, prof = p.name, skill = r.skill or 0, ready = (r.skill or 0) <= (p.rank or 0),
                price = price, gain = self:RecipeGain(r) or 0 }
            end
          end
        end
      end
    end
  end
  table.sort(out, function(a, b)
    if a.ready ~= b.ready then return a.ready end
    if a.gain ~= b.gain then return a.gain > b.gain end
    if a.price ~= b.price then return a.price < b.price end
    return a.id < b.id
  end)
  self._ros = { stamp = stamp, at = GetTime and GetTime() or 0, out = out }
  return out
end

-- Classement des recettes d'un métier
-- now : maître, compétence et niveau atteints ; ranks : rang suivant ; soon : maître, dans les 25 prochains points ;
-- elsewhere : autres sources, compétence atteinte (ou dans les 25 prochains points)
-- « light » (rappel) : seuls « now » (sans ordre) et « costNow » sont valables, le reste n'est pas calculé
function ns:ProfessionPlan(p, ahead, light)
  ahead = ahead or 25
  local level, fac = UnitLevel("player") or 1, myFaction()
  -- ignored : recettes ignorées (clic droit) ; otherSide : recettes que seul l'autre camp trouve (vendeur, quête) ;
  -- on peut les acheter à l'hôtel des ventes
  local res = { now = {}, ranks = {}, soon = {}, elsewhere = {}, locked = {}, ignored = {}, otherSide = {}, costNow = 0, known = 0, total = 0 }
  -- (maîtres et spécialisations sont rangés par nom français : lu par la ligne de compétence, dans toutes les langues)
  local prof = p.prof or ns.DataProfName(p)
  local mySpec = self:ProfessionSpec(prof) or self:InferProfessionSpec(prof, p.skillLine)
  res.spec = mySpec
  local blockedList, trainers = self:TrainerBlocked(), self:ProfTrainers(prof)
  local myMap = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
  for _, r in ipairs(recipes(p.skillLine)) do
    local other = r.onlySide and fac and r.onlySide ~= fac
    if other then
      if not light and r.skill <= p.rank + ahead and not isKnown(r) and self:RecipeOpen(r) then
        r._why = (r.onlySide == "A" and "côté Alliance" or "côté Horde") .. " : hôtel des ventes ou un ami"
        res.otherSide[#res.otherSide + 1] = r
      end
    elseif (not r.side or r.side == fac)
      and not (light and (r.rank or r.skill > p.rank or (r.level or 0) > level or not r.src:find("t", 1, true)))
      and (r.rank or isKnown(r) or self:RecipeOpen(r)) then
      res.total = res.total + 1
      if isKnown(r) then
        res.known = res.known + 1
      elseif r.spell and ns.TrainerIgnored and ns.TrainerIgnored(r.spell) then
        r._why = nil
        res.ignored[#res.ignored + 1] = r
      else
        r._why = nil -- recettes gardées en mémoire : le motif d'un calcul précédent ne doit pas rester
        -- (maître d'un seul camp : l'autre camp l'apprend ailleurs, chez le marchand ou par quête)
        local trainer = r.src:find("t", 1, true) ~= nil and not (TRAINER_SIDE[r.spell] and fac and TRAINER_SIDE[r.spell] ~= fac)
        local skillOk, levelOk = r.skill <= p.rank, (r.level or 0) <= level
        local req = self:RecipeSpec(r.spell, prof)
        local _, repOk = self:RecipeRep(r)
        local blocked = blockedList[r.spell]
        if blocked and r.skill <= p.rank + ahead and not (req and req == mySpec) then
          r._why = "le maître ne te l'enseigne pas : " .. blocked
          res.locked[#res.locked + 1] = r
        elseif req and req ~= mySpec and r.skill <= p.rank + ahead then
          r._why = "réservé à la spécialisation " .. req .. (mySpec and "" or " (tu n'en as pas)")
          res.locked[#res.locked + 1] = r
        elseif trainer and not repOk and r.skill <= p.rank + ahead then
          r._why = "réputation insuffisante"
          res.locked[#res.locked + 1] = r
        elseif r.rank then
          -- Rang déjà atteint si ton maximum de compétence est déjà celui que donne ce rang
          local cap = ({ Apprentice = 75, Journeyman = 150, Expert = 225, Artisan = 300, Master = 375 })[r.rank] or 0
          if p.max < cap and r.skill <= p.rank + ahead then res.ranks[#res.ranks + 1] = r end
        elseif trainer and skillOk and levelOk then
          local tl, sure, gm = self:RecipeTeachers(r, prof, req, trainers, myMap)
          r._teachers, r._sure = tl, sure
          if #tl == 0 then
            -- Tous les maîtres possibles visités, aucun ne la propose
            r._why = gm and "réservée à un maître de spécialisation qui ne te l'enseigne pas" or "aucun maître visité ne la propose"
            res.locked[#res.locked + 1] = r
          else
            if gm and not sure and not req then r._why = "pas chez les maîtres ordinaires : maître de spécialisation" end
            res.now[#res.now + 1] = r
            res.costNow = res.costNow + (r.cost or 0)
          end
        elseif trainer and r.skill <= p.rank + ahead then
          res.soon[#res.soon + 1] = r
        -- (source donnée seulement par les fiches « où la trouver » : butin des Profondeurs des Saisons, quêtes d'Hyjal…)
        elseif not trainer and (r.src ~= "" or tostring(ns.RECIPE_FROM and ns.RECIPE_FROM[r.spell] or "s"):sub(1, 1) ~= "s"
          or (ns.RECIPE_DROPS and ns.RECIPE_DROPS[r.spell]))
          and r.skill <= p.rank + ahead then
          res.elsewhere[#res.elsewhere + 1] = r
        end
      end
    end
  end
  if light then return res end
  local function bySkill(a, b) if a.skill ~= b.skill then return a.skill < b.skill end return (a.spell or 0) < (b.spell or 0) end
  for _, k in ipairs({ "now", "ranks", "soon", "locked", "ignored", "otherSide" }) do table.sort(res[k], bySkill) end
  -- Ailleurs : d'abord ce qui fabrique une amélioration pour toi, puis par compétence décroissante (le plus utile)
  for _, r in ipairs(res.elsewhere) do r._g = self:RecipeGain(r) or 0 end
  table.sort(res.elsewhere, function(a, b)
    if a._g ~= b._g then return a._g > b._g end
    if a.skill ~= b.skill then return a.skill > b.skill end
    return (a.spell or 0) < (b.spell or 0)
  end)
  return res
end

-- Rappel quand une compétence monte : nouvelles recettes chez le maître
local lastNow = {}
function ns:CheckProfessionTrainer()
  if not (self.db and self:Opt("trainerAlert") and self:ConfortOn("trainerProf")) then return end
  for _, p in ipairs(self:MyProfessions()) do
    local plan = self:ProfessionPlan(p, 0, true)
    local n = #plan.now
    if lastNow[p.skillLine] and n > lastNow[p.skillLine] then
      ns.Notice(string.format("%s : %d recette%s à apprendre chez le maître (%s). /wfo metiers",
        p.name, n, n > 1 and "s" or "", ns.MoneyText(plan.costNow)) .. "")
    end
    lastNow[p.skillLine] = n
  end
end

function ns:InitProfessions()
  -- « Aucune spécialisation » notée par les versions précédentes, peut-être avant que le texte du sort soit reçu :
  -- relue une fois (voir ns:RecipeSpec)
  if self.db and not self.db.recipeSpecV then
    for spell, id in pairs(self.db.recipeSpecReq or {}) do if id == 0 then self.db.recipeSpecReq[spell] = nil end end
    self.db.recipeSpecV = 1
  end
  local f = CreateFrame("Frame")
  -- (recette apprise : le compte du rappel redescend, sinon les nouvelles recettes du point suivant ne sont pas annoncées)
  for _, ev in ipairs({ "SKILL_LINES_CHANGED", "NEW_RECIPE_LEARNED", "PLAYER_LEVEL_UP" }) do pcall(f.RegisterEvent, f, ev) end
  local pending = false
  -- Jamais en combat (les compétences d'arme et de défense y montent souvent) : une seule fois à la sortie
  local function run()
    if InCombatLockdown and InCombatLockdown() then f:RegisterEvent("PLAYER_REGEN_ENABLED") return end
    pending = false
    pcall(ns.CheckProfessionTrainer, ns)
    if ns.RefreshHub then ns:RefreshHub("profs") end
  end
  f:SetScript("OnEvent", function(_, ev)
    if ev == "PLAYER_REGEN_ENABLED" then f:UnregisterEvent(ev); C_Timer.After(1, run) return end
    if pending then return end
    pending = true
    C_Timer.After(1, run)
  end)
  C_Timer.After(5, function() pcall(ns.CheckProfessionTrainer, ns) end)
end

-- Spécialisation de métier (apprise par un sort : ce sort est connu ou non). Nom officiel du jeu quand il existe.
ns.PROF_SPECS = {
  ["Travail du cuir"] = { { 10656, "Écailles de dragon" }, { 10658, "Élémentaire" }, { 10660, "Tribal" } },
  ["Forge"] = { { 17039, "Forgeron d'épées" }, { 17040, "Forgeron de marteaux" }, { 17041, "Forgeron de haches" },
    { 9787, "Fabricant d'armes" }, { 9788, "Fabricant d'armures" } },
  ["Ingénierie"] = { { 20219, "Gnome" }, { 20220, "Gnome" }, { 20222, "Gobelin" }, { 20221, "Gobelin" } },
}
-- Recettes enseignées uniquement par le maître d'une spécialisation (Requiert … dans le jeu officiel)
-- clé : sort de la recette ; valeur : sort de la spécialisation
ns.SPEC_RECIPES = {
  [10619] = 10656, [10650] = 10656,   -- Gantelets / Cuirasse en écailles de dragon : Écailles de dragon
  [10630] = 10658, [10632] = 10658,   -- Gantelets de la mer, Casque de feu : Élémentaire
  [10621] = 10660, [10647] = 10660,   -- Heaume tête-de-loup, Cuirasse à plumes : Tribal
  [24655] = 10656, [24654] = 10656,   -- Gantelets en écailles de dragon vert, Jambières en écailles de dragon bleu : Écailles de dragon
}
local function knows(id)
  for _, fn in ipairs({ IsPlayerSpell, IsSpellKnown }) do
    if fn then local ok, k = pcall(fn, id); if ok and k == true then return true end end
  end
  return false
end
-- Nom court de la spécialisation du personnage pour ce métier, ou nil
function ns:ProfessionSpec(profName)
  for _, s in ipairs(ns.PROF_SPECS[profName or ""] or {}) do
    if knows(s[1]) then return s[2], s[1] end
  end
  return nil
end


-- Spécialisation exigée par une recette : lue dans l'infobulle officielle du sort (« Requiert Travail du cuir tribal »),
-- gardée en mémoire. Renvoie le nom court de la spécialisation (Tribal…) ou nil.
-- « Aucune » (0) n'est enregistrée que si la lecture est complète ; sinon elle est refaite à la prochaine session.
local specNameCache = {}
local specTried = {}
local trainerCache
local function specSpellName(id)
  if specNameCache[id] == nil then
    local ok, n = pcall(function() return (C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(id)) or (GetSpellInfo and GetSpellInfo(id)) end)
    specNameCache[id] = (ok and ns.isStr(n) and n ~= "") and n or false
  end
  return specNameCache[id] or nil
end
function ns:RecipeSpec(spell, prof)
  local specs = ns.PROF_SPECS[prof or ""]
  if not (specs and spell and self.db) then return nil end
  self.db.recipeSpecReq = self.db.recipeSpecReq or {}
  -- (liste fixe d'abord : What's Training en relève 118, sans attendre que l'infobulle du sort soit chargée)
  local c = ns.SPEC_RECIPES[spell] or (ns.RECIPE_SPEC and ns.RECIPE_SPEC[spell]) or self.db.recipeSpecReq[spell]
  if c == nil and not specTried[spell] then
    c = 0
    local full = true -- texte du sort reçu, noms des spécialisations connus
    if C_Spell and C_Spell.IsSpellDataCached then
      local okC, v = pcall(C_Spell.IsSpellDataCached, spell)
      full = not okC or v == true
    end
    if C_TooltipInfo and C_TooltipInfo.GetSpellByID then
      local ok, data = pcall(C_TooltipInfo.GetSpellByID, spell)
      if ok and type(data) == "table" and type(data.lines) == "table" and #data.lines > 0 then
        local txt = {}
        for _, l in ipairs(data.lines) do if ns.isStr(l.leftText) then txt[#txt + 1] = l.leftText end end
        txt = table.concat(txt, "\n")
        for _, sp in ipairs(specs) do
          local n = specSpellName(sp[1])
          if not n then full = false
          elseif txt:find(n, 1, true) then c = sp[1]; break end
        end
        if c ~= 0 or full then self.db.recipeSpecReq[spell] = c
        else
          specTried[spell] = true
          if C_Spell and C_Spell.RequestLoadSpellData then pcall(C_Spell.RequestLoadSpellData, spell) end
        end
      end
    end
  end
  if c and c ~= 0 then
    for _, sp in ipairs(specs) do if sp[1] == c then return sp[2] end end
  end
  return nil
end

-- Spécialisation déduite des recettes que tu connais (si le sort de spécialisation n'est pas reconnu par le jeu)
function ns:InferProfessionSpec(prof, skillLine)
  if not ns.PROF_SPECS[prof or ""] then return nil end
  for _, r in ipairs(recipes(skillLine)) do
    if isKnown(r) then
      local s = self:RecipeSpec(r.spell, prof)
      if s then return s end
    end
  end
  return nil
end

-- Maître de métier ouvert : ce qu'il enseigne et ce qu'il refuse, lu dans la fenêtre du jeu.
-- Recettes que le maître refuse à CE personnage (réputation, spécialisation…), avec la raison : propres à chaque
-- personnage (l'ancienne liste commune à tout le compte, mélangée entre personnages, est abandonnée)
function ns:TrainerBlocked()
  if not (self.db and self.charKey) then return {} end
  self.db.trainerBlocked = nil
  self.db.trainerBlockedBy = self.db.trainerBlockedBy or {}
  local t = self.db.trainerBlockedBy[self.charKey]
  if not t then t = {}; self.db.trainerBlockedBy[self.charKey] = t end
  return t
end

-- Chaque recette « indisponible » alors que ta compétence suffit est bloquée (spécialisation ou autre condition) ;
-- la raison est la ligne rouge « Requiert … » de l'infobulle officielle du maître.
function ns:ReadProfessionTrainer()
  if not (GetNumTrainerServices and GetTrainerServiceInfo) then return end
  local diag = { t = time(), step = "début" }
  self.db.trainerDiag = diag
  self.db.recipeSpecReq = self.db.recipeSpecReq or {}
  local blockedList = self:TrainerBlocked()
  self.db.trainerOffers = self.db.trainerOffers or {}
  self.db.trainerCost = type(self.db.trainerCost) == "table" and self.db.trainerCost or {}
  -- Quel maître ? identifiant du PNJ, sinon son nom (les deux viennent de la base des maîtres de métier)
  local npc, tname
  do
    local okG, g = pcall(UnitGUID, "npc")
    if okG and ns.isStr(g) then local kindG, _, _, _, _, id = strsplit("-", g); if kindG == "Creature" then npc = tonumber(id) end end
    local okN, n = pcall(UnitName, "npc")
    if okN and ns.isStr(n) then tname = n end
  end
  self:ProfTrainers("") -- remplit le cache
  local trainer
  for _, list in pairs(trainerCache or {}) do
    for _, t in ipairs(list) do
      if (npc and t.id == npc) or (not npc and tname and t.name == tname) then trainer = t end
    end
  end
  if not trainer and tname then
    for _, list in pairs(trainerCache or {}) do for _, t in ipairs(list) do if t.name == tname then trainer = t end end end
  end
  diag.npc, diag.name, diag.found = npc, tname, trainer and trainer.id or false
  if not trainer then diag.step = "pas un maître de métier connu"; return end -- maître de classe, de monte…
  local specNames = {}
  for _, specs in pairs(ns.PROF_SPECS) do
    for _, sp in ipairs(specs) do
      local n = specSpellName(sp[1])
      if n then specNames[#specNames + 1] = { n = n, id = sp[1] } end
    end
  end
  local hasTip = C_TooltipInfo and C_TooltipInfo.GetTrainerService
  local offers = { t = time(), s = {}, n = {}, part = {} }
  -- Le filtre de la fenêtre cache des recettes : une absence ne compte que si tout était montré (full), ou, pour ce
  -- personnage et ce qu'il ne connaît pas, si seules les recettes déjà connues étaient masquées (part)
  local function shown(kind)
    if not GetTrainerServiceTypeFilter then return false end
    local okF, v = pcall(GetTrainerServiceTypeFilter, kind)
    return okF and (v == true or v == 1)
  end
  if shown("available") and shown("unavailable") then
    if shown("used") then offers.full = true elseif self.charKey then offers.part[self.charKey] = true end
  end
  local total, avail = 0, 0
  local okC, n = pcall(GetNumTrainerServices)
  for i = 1, (okC and tonumber(n)) or 0 do
    local okI, sname, kind = pcall(GetTrainerServiceInfo, i) -- (nom, état, icône, niveau, sous-texte)
    if okI and ns.isStr(sname) and kind ~= "header" then
      offers.n[sname] = kind
      total = total + 1
      if kind == "available" then avail = avail + 1 end
    end
    local okT, tip = false, nil
    if hasTip then okT, tip = pcall(C_TooltipInfo.GetTrainerService, i) end
    local id = okT and type(tip) == "table" and tonumber(tip.id)
    if id then
      -- Prix demandé par ce maître (remise de réputation comprise) : le plan pour monter un métier le reprend
      local okP, cost = pcall(GetTrainerServiceCost or function() end, i)
      if okP and ns.isNum(cost) and cost >= 0 then self.db.trainerCost[id] = cost end
      local reason
      for _, l in ipairs(type(tip.lines) == "table" and tip.lines or {}) do
        local t = ns.isStr(l.leftText) and l.leftText or ""
        for _, sp in ipairs(specNames) do
          if t:find(sp.n, 1, true) then self.db.recipeSpecReq[id] = sp.id; reason = t end
        end
        local c = l.leftColor
        local red = type(c) == "table" and ns.isNum(c.r) and c.r > 0.9 and (c.g or 1) < 0.3
        if red and not reason and t:find("^Requi") and not t:find("%d") then reason = t end
      end
      if okI and ns.isStr(kind) then offers.s[id] = kind end
      if okI and kind == "unavailable" and reason then blockedList[id] = reason
      elseif okI and (kind == "available" or kind == "used") then blockedList[id] = nil end
    end
  end
  diag.total, diag.avail, diag.step = total, avail, "lu"
  if total > 0 then
    -- Ce que le maître propose : réuni avec ce qu'il a montré à tes autres personnages (le filtre de la fenêtre du
    -- maître peut cacher des recettes à l'un et pas à l'autre)
    local old = self.db.trainerOffers[trainer.id]
    if type(old) == "table" then
      for k, v in pairs(old.s or {}) do if offers.s[k] == nil then offers.s[k] = v end end
      for k, v in pairs(old.n or {}) do if offers.n[k] == nil then offers.n[k] = v end end
      offers.full = offers.full or old.full
      for k in pairs(old.part or {}) do offers.part[k] = true end
    end
    self.db.trainerOffers[trainer.id] = offers
  end
  if self.RefreshHub then pcall(self.RefreshHub, self, "profs") end
end

-- Maîtres de métier (TrainersData.lua) : { id, name, sub, prof, cap, spec, fac, zone, map, x, y }
function ns:ProfTrainers(prof)
  if not trainerCache then
    trainerCache = {}
    for id, str in pairs(ns.PROF_TRAINERS or {}) do
      local f = {}
      for v in (str .. "|"):gmatch("([^|]*)|") do f[#f + 1] = v end
      local x, y = (f[9] or ""):match("([%d.]+),([%d.]+)")
      local t = { id = id, name = f[1], sub = f[2], prof = f[3], cap = tonumber(f[4]) or 0, spec = f[5] ~= "" and f[5] or nil,
        fac = f[6], zone = tonumber(f[7]), map = tonumber(f[8]), x = tonumber(x), y = tonumber(y) }
      trainerCache[t.prof] = trainerCache[t.prof] or {}
      table.insert(trainerCache[t.prof], t)
    end
  end
  local fac = myFaction()
  local out = {}
  for _, t in ipairs(trainerCache[prof or ""] or {}) do
    if t.fac == "AH" or t.fac == "" or t.fac == fac then out[#out + 1] = t end
  end
  return out
end
-- Le maître le plus proche de toi pour chaque métier (sans spécialisation, et qui t'ouvre sa fenêtre à ta compétence) :
-- { { prof, t, dist } }, tes métiers d'abord, puis les autres par nom ; dist : mètres, nil si autre continent
function ns:NearestTrainers()
  self:ProfTrainers("")
  local mine, out = {}, {}
  for _, p in ipairs(self:MyProfessions()) do local n = ns.RecipeLineName and ns.RecipeLineName(p.skillLine); if n then mine[n] = p.rank or 0 end end
  local here = C_Map and C_Map.GetBestMapForUnit and select(2, pcall(C_Map.GetBestMapForUnit, "player"))
  for prof in pairs(trainerCache or {}) do
    local best, bd, bs
    for _, t in ipairs(self:ProfTrainers(prof)) do
      if not t.spec and t.map and t.x and ns.TrainerMinSkill(t) <= (mine[prof] or 0) then
        local d = ns.DistanceTo and ns.DistanceTo(t.map, t.x, t.y)
        local score = d or (t.map == here and 5e8) or 1e9
        if not bs or score < bs or (score == bs and t.cap > best.cap) then best, bd, bs = t, d, score end
      end
    end
    if best then out[#out + 1] = { prof = prof, t = best, dist = bd, mine = mine[prof] ~= nil } end
  end
  table.sort(out, function(a, b) if a.mine ~= b.mine then return a.mine end return a.prof < b.prof end)
  return out
end
-- À partir de quelle compétence ce maître t'ouvre sa fenêtre (TrainerMinData.lua ; un maître qui enseigne Artisan : dès 200).
-- Les maîtres de récolte et de pêche apprennent tout à tout le monde.
local GATHER = { ["Minage"] = true, ["Herboristerie"] = true, ["Dépeçage"] = true, ["Pêche"] = true }
function ns.TrainerMinSkill(t)
  if not t or GATHER[t.prof or ""] then return 0 end
  return (ns.TRAINER_MIN and ns.TRAINER_MIN[t.id]) or ((t.cap or 0) >= 300 and 200) or 0
end
-- Ta compétence actuelle dans ce métier (nom français des données), 0 si tu ne l'as pas
local function mySkillIn(prof)
  for _, p in ipairs(ns:MyProfessions()) do
    if ns.RecipeLineName and ns.RecipeLineName(p.skillLine) == prof then return p.rank or 0 end
  end
  return 0
end
function ns:TrainerPlace(t)
  local z = t.zone and ns.ZoneName and ns.ZoneName(t.zone)
  if not ns.isStr(z) and t.map and C_Map and C_Map.GetMapInfo then
    local ok, mi = pcall(C_Map.GetMapInfo, t.map); if ok and type(mi) == "table" then z = mi.name end
  end
  return (z or "?") .. ((t.x and t.y) and string.format(" (%.1f, %.1f)", t.x, t.y) or "")
end
function ns:TrainerWaypoint(t)
  if not (t and t.map and t.x and ns.GoTo(t.map, t.x, t.y, t.name)) then return end
  ns.Notice(string.format("Repère placé : %s (%s), %s.", t.name, t.sub or "", ns:TrainerPlace(t)))
end

-- Maîtres qui enseignent une recette : ceux déjà visités qui la proposent ; sinon ceux dont le rang suffit et la
-- spécialisation correspond, moins ceux déjà visités qui ne la proposaient pas. Le plus proche (ta carte) d'abord.
-- « trainers », « myMap » : déjà lus par l'appelant quand il demande toute une liste de recettes
function ns:RecipeTeachers(r, prof, req, trainers, myMap)
  local offers = self.db and self.db.trainerOffers or {}
  local sn
  if r.spell and C_Spell and C_Spell.GetSpellName then
    local ok, n = pcall(C_Spell.GetSpellName, r.spell)
    if ok and ns.isStr(n) then sn = n end
  end
  local function offered(o) return o and ((o.s and o.s[r.spell]) or (sn and o.n and o.n[sn])) end
  -- Maître précis donné par les sources de la recette (docteurs de terrain pour les bandages en tissu runique,
  -- ingénieurs de Long-guet et Gadgetzan) : lui seul l'enseigne, pas les maîtres ordinaires du métier
  local from = ns.RECIPE_FROM and ns.RECIPE_FROM[r.spell]
  local only = type(from) == "string" and from:match("^t|(.+)$")
  if only and ns.RecipeNpc then
    local fac, out = myFaction(), {}
    for id, f in only:gmatch("(%d+):?(%a?)") do
      local n = (f == "" or not fac or f == fac) and ns.RecipeNpc(id)
      if n then out[#out + 1] = { id = n.id, name = n.name, prof = prof, cap = r.skill, zone = n.area, map = n.map, x = n.x, y = n.y } end
    end
    if #out > 0 then return out, true, false end
  end
  trainers = trainers or self:ProfTrainers(prof)
  -- Un maître ordinaire de rang suffisant, visité, ne l'a pas dans sa liste : c'est une recette de maître de spécialisation
  local genericMiss = false
  -- (visite dont le filtre cachait des recettes : l'absence ne prouve rien, comme si le maître n'avait pas été vu)
  local mineToo = not isKnown(r)
  local function complete(o) return o and (o.full or (mineToo and o.part and self.charKey and o.part[self.charKey])) end
  for _, t in ipairs(trainers) do
    local o = offers[t.id]
    if complete(o) and not t.spec and t.cap >= r.skill and not offered(o) then genericMiss = true end
  end
  local list, sure = {}, {}
  for _, t in ipairs(trainers) do
    local o = offers[t.id]
    if offered(o) then sure[#sure + 1] = t
    elseif not complete(o) and t.cap >= r.skill then
      if req then
        if t.spec == req then list[#list + 1] = t end
      elseif genericMiss then
        if t.spec then list[#list + 1] = t end
      elseif not t.spec then list[#list + 1] = t end
    end
  end
  if #sure > 0 then return sure, true, genericMiss end
  -- Un maître d'un rang plus haut te renvoie tant que ta compétence est trop basse (Una refuse à 115, elle ouvre à 125) :
  -- ceux-là seulement si aucun autre ne convient
  local skill, open = math.max(r.skill or 0, mySkillIn(prof)), {}
  for _, t in ipairs(list) do if ns.TrainerMinSkill(t) <= skill then open[#open + 1] = t end end
  if #open > 0 then list = open end
  myMap = myMap or (C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player"))
  table.sort(list, function(a, b)
    local am, bm = a.map == myMap, b.map == myMap
    if am ~= bm then return am end
    if a.cap ~= b.cap then return a.cap < b.cap end
    return a.name < b.name
  end)
  return list, false, genericMiss
end

do
  local tf = CreateFrame("Frame")
  pcall(tf.RegisterEvent, tf, "TRAINER_SHOW")
  pcall(tf.RegisterEvent, tf, "TRAINER_UPDATE")
  -- Une seule lecture par rafale d'événements (filtre, sélection…)
  local pending = false
  tf:SetScript("OnEvent", function()
    if pending then return end
    pending = true
    C_Timer.After(0.4, function() pending = false; if ns.db then pcall(ns.ReadProfessionTrainer, ns) end end)
  end)
end
