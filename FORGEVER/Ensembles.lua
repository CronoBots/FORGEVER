-- FORGEVER — Ensembles d'équipement par spécialisation : ce que tu portes est retenu pour chaque spé, un clic le remet
-- (hors combat), et une flèche bleue marque dans tes sacs ce qui améliore l'ensemble d'une autre spé.
--   * retenus à la main (page Équipement, /wfo sauver), ou seuls quand tu quittes une spé : `auto` ;
--   * un ensemble suit tes progrès : une pièce meilleure pour sa spé, portée dans cette spé, y remplace l'ancienne ;
--     retenu à la main, rien d'autre ne le change tout seul ;
--   * sans ensemble retenu, « Mettre » équipe le meilleur de tes sacs pour cette spé.
local _, ns = ...

local SLOTS = { 1, 2, 3, 15, 5, 9, 10, 6, 7, 8, 11, 12, 13, 14, 16, 17, 18 }
local PAIR = { [11] = 12, [12] = 11, [13] = 14, [14] = 13 }
local STEP = 0.15 -- pause entre deux pièces : chacune va dans son emplacement, le jeu n'attend que la réponse du serveur

local function store()
  ns.db.gearSets = ns.db.gearSets or {}
  ns.db.gearSets[ns.charKey] = ns.db.gearSets[ns.charKey] or {}
  return ns.db.gearSets[ns.charKey]
end
-- Objet, enchantement, suffixe et variante (« de l'aigle », Variantes.lua) d'un lien : le reste (niveau, spé du
-- personnage) change sans que la pièce change
local sigs, sigN = {}, 0 -- (gardées par lien : la lecture d'une variante parcourt tout le lien)
local function readSig(link)
  local id, ench, suffix = tostring(link):match("item:(%d+):(%-?%d*):[^:]*:[^:]*:[^:]*:[^:]*:(%-?%d*)")
  if not id then id = tostring(link):match("item:(%d+)") end
  if not id then return nil end
  return id .. ":" .. (ench ~= "" and ench ~= "0" and ench or "") .. ":" .. (suffix ~= "" and suffix ~= "0" and suffix or "")
    .. ":" .. (ns.VariantOfLink and ns.VariantOfLink(link, tonumber(id)) or "")
end
local function sig(link)
  if link == nil then return nil end
  local s = sigs[link]
  if s == nil then
    if sigN >= 1000 then sigs, sigN = {}, 0 end
    s = readSig(link) or false
    sigs[link], sigN = s, sigN + 1
  end
  return s or nil
end
local function same(a, b) return a ~= nil and b ~= nil and (a == b or sig(a) == sig(b)) end
local function sameItem(a, b) return a ~= nil and b ~= nil and ns.GetItemID(a) == ns.GetItemID(b) end

function ns:GearSet(key) return self.charKey and store()[key] or nil end
-- Nom et icône choisis pour un ensemble (sinon : le nom de la spé, et l'icône de sa pièce de torse, de tête ou d'arme)
local DEFAULT_ICON = "Interface\\Icons\\INV_Chest_Plate06"
function ns:GearSetName(key)
  local set = self:GearSet(key)
  return set and ns.isStr(set.name) and set.name ~= "" and set.name or ns.SpecShortName(key)
end
local function itemIcon(link)
  local id = link and ns.GetItemID(link)
  local f = C_Item and C_Item.GetItemIconByID
  if not (id and f) then return nil end
  local ok, ic = pcall(f, id)
  return ok and ic or nil
end
function ns:GearSetIcon(key)
  local set = self:GearSet(key)
  if not set then return DEFAULT_ICON end
  if set.icon then return set.icon end
  for _, slot in ipairs({ 5, 1, 16, 3, 18 }) do
    local ic = itemIcon(set.s[slot])
    if ic then return ic end
  end
  return DEFAULT_ICON
end
ns._GearItemIcon = itemIcon
-- Nouveau nom (24 lettres au plus) ; un ensemble à ton nom change de clé : la nouvelle est rendue
function ns:RenameGearSet(key, name)
  local set = self:GearSet(key)
  name = tostring(name or ""):gsub("^%s+", ""):gsub("%s+$", ""):sub(1, 24)
  if not set then return key end
  if key:sub(1, 2) == "n:" then
    if name == "" or "n:" .. name == key then return key end
    if store()["n:" .. name] then ns.Notice(ns.FrEn("Un ensemble porte déjà ce nom.", "A set already has that name.")) return key end
    store()["n:" .. name], store()[key] = set, nil
    set.name, key = nil, "n:" .. name
  else
    set.name = (name ~= "" and name ~= ns.SpecShortName(key)) and name or nil
  end
  self:_SetsTouched()
  return key
end
function ns:SetGearSetIcon(key, icon)
  local set = self:GearSet(key)
  if not set then return end
  set.icon = icon
  self:_SetsTouched()
end
-- Spés de la classe, avec leur ensemble s'il y en a un
-- puis les ensembles à ton nom (résistances, pêche…), par ordre alphabétique : clé « n:Nom »
function ns:GearSets()
  local out, mine = {}, self:GetProfileKey()
  for _, key in ipairs(self:ClassProfileKeys()) do
    out[#out + 1] = { key = key, name = self:GearSetName(key), set = store()[key], mine = key == mine }
  end
  local free = {}
  for key, set in pairs(self.charKey and store() or {}) do
    if type(key) == "string" and key:sub(1, 2) == "n:" then free[#free + 1] = { key = key, name = self:GearSetName(key), set = set, free = true } end
  end
  table.sort(free, function(a, b) return a.name < b.name end)
  for _, x in ipairs(free) do out[#out + 1] = x end
  return out
end
-- Nouvel ensemble à ton nom : ce que tu portes, sous le nom choisi (gardé aussi dans le gestionnaire d'équipement du jeu)
function ns:AskNewGearSet()
  ns.Ask{ text = ns.FrEn("Nom du nouvel ensemble (ce que tu portes) :", "Name of the new set (what you wear):"), edit = "", max = 24,
    accept = ns.FrEn("Enregistrer", "Save"), cancel = ns.FrEn("Annuler", "Cancel"),
    onAccept = function(t)
      t = tostring(t or ""):gsub("^%s+", ""):gsub("%s+$", "")
      if t == "" then return end
      if ns.SaveEquipmentSet then ns:SaveEquipmentSet("n:" .. t) else ns:SaveGearSet("n:" .. t) end
    end }
end

-- Retient ce qui est porté pour cette spé (links : ce qui l'était, lu plus tôt)
function ns:SaveGearSet(key, auto, links)
  key = key or self:GetProfileKey()
  local e, s, n = links or self:Equipped().links, {}, 0
  for _, slot in ipairs(SLOTS) do if e[slot] then s[slot] = e[slot]; n = n + 1 end end
  if n == 0 then return false end
  local old = store()[key] -- (son nom et son icône restent)
  store()[key] = { s = s, t = time(), auto = auto and true or nil, name = old and old.name, icon = old and old.icon }
  self:_SetsTouched()
  return true
end
function ns:_SetsTouched()
  if ns._SetBarSoon then ns._SetBarSoon() end
  self._setGen = (self._setGen or 0) + 1
  self.gen = self.gen + 1 -- (infobulles)
  if self.ScheduleBagArrows then self:ScheduleBagArrows() end
  self:RefreshHubSoon("gear")
end
function ns:ForgetGearSet(key)
  store()[key] = nil
  self:_SetsTouched()
end

-- Ce qu'il faut faire pour porter cet ensemble : file d'objets à poser, pièces introuvables, pièces déjà en place
function ns:GearSetPlan(key)
  local set = self:GearSet(key)
  if not set then return nil end
  local e = self:Equipped().links
  local queue, missing, ok, total = {}, {}, 0, 0
  local usedBag, usedSlot = {}, {}
  -- Déjà en place (bagues et bijoux : dans l'un ou l'autre des deux emplacements)
  local todo = {}
  for pass = 1, 2 do
    for _, slot in ipairs(SLOTS) do
      local want = set.s[slot]
      if want and not self:IsLocked(slot) and (pass == 1 or todo[slot]) then
        if pass == 1 then
          total = total + 1
          if same(e[slot], want) then ok = ok + 1; usedSlot[slot] = true else todo[slot] = true end
        elseif PAIR[slot] and not usedSlot[PAIR[slot]] and same(e[PAIR[slot]], want) then
          ok = ok + 1; usedSlot[PAIR[slot]] = true; todo[slot] = PAIR[slot]
        end
      end
    end
  end
  for slot, v in pairs(todo) do if type(v) == "number" then todo[slot] = nil end end
  local bags = self:ScanBags()
  local function take(want, test)
    for _, it in ipairs(bags) do
      if not usedBag[it.id] and test(it.link, want) then usedBag[it.id] = true; return it end
    end
  end
  for _, slot in ipairs(SLOTS) do
    if todo[slot] then
      local want, to = set.s[slot], usedSlot[slot] and PAIR[slot] or slot
      local it = take(want, rawequal) or take(want, same)
      local worn = not it and sameItem(e[slot], want) -- (réenchanté depuis, en le portant)
      if not it and not worn then it = take(want, sameItem) end
      if it then queue[#queue + 1] = { link = it.link, bag = it.bag, bagSlot = it.bagSlot, target = to } -- (bague : sa voisine est restée là, elle prend l'autre place)
      elseif worn then ok = ok + 1
      else
        -- Arme passée d'une main à l'autre
        local from = (slot == 16 and 17) or (slot == 17 and 16) or nil
        if from and self:IsLocked(from) and sameItem(e[from], want) then total = total - 1 -- (gardée dans l'autre main par le joueur)
        elseif from and not usedSlot[from] and sameItem(e[from], want) then
          usedSlot[from] = true
          -- (l'échange met les deux armes en place d'un coup)
          if not (slot == 17 and queue[#queue] and queue[#queue].from) then queue[#queue + 1] = { link = e[from], from = from, target = slot } end
        else missing[#missing + 1] = want end
      end
    end
  end
  return queue, missing, ok, total
end
-- Cet ensemble est-il porté ? (aucune pièce à poser ni manquante)
function ns:GearSetWorn(key)
  local q, miss = self:GearSetPlan(key)
  return q ~= nil and #q == 0 and #miss == 0
end

-- Met l'ensemble d'une spé. En combat : gardé, et mis dès la fin. La file finie, ce qui est porté est relu : une arme qui
-- change de main pendant que sa place est prise par une autre se pose au tour suivant (PASSES tours au plus).
local after
local PASSES = 3
function ns:WearGearSet(key, resumed)
  local name = self:GearSetName(key)
  if InCombatLockdown() then
    after = { key = key, t = GetTime() }
    ns.Notice("En combat : « " .. name .. " » sera mis juste après.")
    return
  end
  if self:_EquipStop(function() ns:WearGearSet(key, resumed) end) then return end
  -- Réglages › Ton équipement : l'ensemble d'une autre spé mis à la main, les scores suivent cette spé
  -- (sans message de plus : celui de l'ensemble suffit, et la page Équipement montre la spé choisie)
  if not resumed and ns.PROFILES[key] and key ~= self:GetProfileKey() and ns.ConfortOn and ns:ConfortOn("setSpec") and self.SetOverride then
    self:SetOverride(key)
    if self.RefreshHub then pcall(self.RefreshHub, self) end
  end
  if not self:GearSet(key) then return self:EquipBest(false, 0, key) end
  local queue, missing = self:GearSetPlan(key)
  local function lack()
    if #missing == 0 then return "" end
    return " Introuvable" .. (#missing > 1 and "s" or "") .. " dans tes sacs : " .. table.concat(missing, ", ") .. "."
  end
  if #queue == 0 then
    if not resumed then ns.Notice((#missing == 0 and ("Tu portes déjà l'ensemble « " .. name .. " ».") or ("Ensemble « " .. name .. " ».")) .. lack()) end
    return
  end
  local all, pass = 0, 1
  local function ended(n, why)
    all = all + n
    ns:InvalidateCaches("equip"); ns:InvalidateCaches("bags")
    if not why and n > 0 and pass < PASSES and ns:GearSet(key) then
      local q, m = ns:GearSetPlan(key)
      missing = m
      if #q > 0 then pass = pass + 1; return ns:_EquipQueue(q, { step = STEP, done = ended }) end
    end
    n = all
    if ns.RefreshUI then ns:RefreshUI() end
    ns:RefreshHubSoon("gear")
    if why == "combat" then
      after = { key = key, t = GetTime() }
      ns.Notice("Combat : la suite de « " .. name .. " » sera mise juste après.")
      return
    end
    ns.Notice(string.format("Ensemble « %s » : %d pièce%s changée%s.", name, n, n > 1 and "s" or "", n > 1 and "s" or "") .. lack())
  end
  self:_EquipQueue(queue, { step = STEP, done = ended })
end

-- Tenue d'une rubrique du sac (21/12/2026, « remettre directement tout mon stuff pvp ») : toutes ses pièces d'un clic, puis
-- celles d'avant. Deux ensembles cachés par rubrique, absents des listes d'ensembles : « w:clé » ce qu'elle contient,
-- « b:clé » ce qu'elle a remplacé (jamais vendu, comme les autres ensembles). inside(id) : cet objet y est-il rangé ?
local function sectionSet(self, inside)
  local by = {}
  local function add(link)
    local id = link and ns.GetItemID(link)
    local loc = id and inside(id) and ns.GetEquipLoc(link)
    if not loc then return end
    local slots = ns.LOC_SLOTS[loc]
    local k = slots and slots[1] or ns.TWOH_LOCS[loc] and "two" or ns.OH_LOCS[loc] and "off" or ns.MH_LOCS[loc] and "main"
    if k then by[k] = by[k] or {}; table.insert(by[k], { link = link, l = ns.GetItemLevel(link) or 0, id = id, one = loc == "INVTYPE_WEAPON" }) end
  end
  for _, slot in ipairs(SLOTS) do add(self:Equipped().links[slot]) end
  for _, it in ipairs(self:ScanBags()) do add(it.link) end
  for _, list in pairs(by) do table.sort(list, function(a, b) if a.l ~= b.l then return a.l > b.l end return a.id < b.id end) end
  local s = {}
  for k, list in pairs(by) do
    if ns.isNum(k) then
      s[k] = list[1].link
      if PAIR[k] and list[2] then s[PAIR[k]] = list[2].link end
    end
  end
  -- Armes : la meilleure à deux mains, ou une arme et ce qui va dans l'autre main
  local two, main, off = by.two and by.two[1], by.main or {}, by.off and by.off[1]
  if two and (not main[1] or two.l > main[1].l) then s[16] = two.link
  else
    s[16] = main[1] and main[1].link
    if off then s[17] = off.link
    elseif main[2] and main[2].one and self:CanDW() then s[17] = main[2].link end
  end
  return next(s) and s or nil
end
-- "wear" : des pièces de la rubrique sont à mettre ; "back" : elles sont portées, celles d'avant peuvent revenir ; nil : rien à faire
function ns:SectionGear(key, inside)
  if not self.charKey then return nil end
  local w, b = "w:" .. key, "b:" .. key
  local s = sectionSet(self, inside)
  store()[w] = s and { s = s, t = time(), name = store()[w] and store()[w].name } or nil
  if not s then store()[b] = nil return nil end
  local queue = self:GearSetPlan(w)
  if #queue > 0 then
    if store()[b] and store()[b].used and self:GearSetWorn(b) then store()[b] = nil end -- (tenue d'avant remise : plus rien à retenir)
    return "wear"
  end
  return store()[b] and "back" or nil
end
function ns:WearSection(key, name, inside)
  local what = self:SectionGear(key, inside)
  local w, b = "w:" .. key, "b:" .. key
  if what == "back" then store()[b].used = true; self:WearGearSet(b) return what end
  if what ~= "wear" then return nil end
  local s, e, old = store()[w].s, self:Equipped().links, store()[b] and store()[b].s or {}
  local before = {}
  local function keep(slot)
    local l = e[slot]
    if l and not inside(ns.GetItemID(l)) then before[slot] = l else before[slot] = old[slot] end
  end
  for slot in pairs(s) do
    keep(slot)
    if PAIR[slot] then keep(PAIR[slot]) end
    if slot == 16 then keep(17) elseif slot == 17 then keep(16) end
  end
  store()[w].name = name
  store()[b] = next(before) and { s = before, t = time(), name = ns.FrEn("Tenue d'avant", "Previous gear") } or nil
  self:_SetsTouched()
  self:WearGearSet(w)
  return what
end

-- Maj + clic droit sur une pièce de tes sacs (Réglages › Ton équipement) : mise, puis retenue dans l'ensemble de ta spé
-- (only : seulement mise). Anneau ou bijou : à la place du moins bon des deux. Rien en combat.
local function bagSpot(link, bag0, slot0)
  if bag0 and slot0 then
    local l = C_Container.GetContainerItemLink(bag0, slot0)
    if l and sameItem(l, link) then return bag0, slot0, l end
    return nil
  end
  for bag = 0, 4 do
    for slot = 1, (C_Container.GetContainerNumSlots(bag) or 0) do
      local l = C_Container.GetContainerItemLink(bag, slot)
      if l and (l == link or sameItem(l, link)) then return bag, slot, l end
    end
  end
end
function ns:QuickSetAdd(link, bag0, slot0, only)
  local loc = link and ns.GetEquipLoc(link)
  if not loc then return false end
  local bag, bagSlot, l = bagSpot(link, bag0, slot0)
  if not bag then return false end
  if InCombatLockdown() then ns.Notice("Pas en combat : réessaie juste après.") return true end
  local target
  local slots = ns.LOC_SLOTS[loc]
  if slots and #slots == 1 then target = slots[1]
  elseif slots then
    local e, key = self:Equipped().links, self:GetProfileKey()
    local a = e[slots[1]] and (self:ScoreItem(e[slots[1]], { slot = slots[1], profileKey = key, intrinsic = true }) or 0) or -1
    local b = e[slots[2]] and (self:ScoreItem(e[slots[2]], { slot = slots[2], profileKey = key, intrinsic = true }) or 0) or -1
    target = (b < a) and slots[2] or slots[1]
  elseif ns.MH_LOCS[loc] or ns.TWOH_LOCS[loc] then target = 16
  elseif ns.OH_LOCS[loc] then target = 17 end
  if not target then return false end
  local key = self:GetProfileKey()
  self:_EquipQueue({ { link = l, bag = bag, bagSlot = bagSlot, target = target } }, { step = STEP, done = function(n)
    ns:InvalidateCaches("equip"); ns:InvalidateCaches("bags")
    if (n or 0) < 1 then return end
    if only then return end
    local set = store()[key]
    if set then
      set.s[target] = l
      if target == 16 and ns.TWOH_LOCS[loc] then set.s[17] = nil end
      set.auto = nil
      self:_SetsTouched()
    else self:SaveGearSet(key) end
    ns.Notice(l .. " : mis, et retenu dans l'ensemble « " .. ns:GearSetName(key) .. " ».")
  end })
  return true
end
if type(HandleModifiedItemClick) == "function" then
  hooksecurefunc("HandleModifiedItemClick", function(link)
    if not (ns.db and ns.charKey and ns.ConfortOn and ns:ConfortOn("setQuick")) then return end
    if not (IsShiftKeyDown() and not IsAltKeyDown() and not IsControlKeyDown()) then return end
    if not (GetMouseButtonClicked and GetMouseButtonClicked() == "RightButton") then return end
    -- Seulement un objet de tes sacs (pas une ligne du marchand ou du butin pour un objet que tu as aussi)
    local foci = GetMouseFoci and GetMouseFoci()
    local f = type(foci) == "table" and foci[1] or nil
    local bag = f and f.GetBagID and f:GetBagID()
    local slot = f and f.GetID and f:GetID()
    if not (ns.isNum(bag) and bag >= 0 and bag <= 4 and ns.isNum(slot)) then return end
    if type(link) == "string" and link:find("|Hitem:") then ns:QuickSetAsk(link, bag, slot, f) end
  end)
end

-- Objets de tous les ensembles retenus par ce personnage : jamais vendus ni proposés à la vente
local ids, idsGen
function ns:InGearSet(id)
  if not (self.db and self.charKey and self.db.gearSets) then return false end
  if idsGen ~= (self._setGen or 0) or not ids then
    ids, idsGen = {}, self._setGen or 0
    for _, set in pairs(store()) do for _, link in pairs(set.s) do local i = ns.GetItemID(link); if i then ids[i] = true end end end
  end
  return ids[tonumber(id) or 0] or false
end

---------------------------------------------------------------------------
-- Cet objet améliore-t-il l'ensemble d'une autre spé ? Comparé à la pièce de l'ensemble, pas à ce qui est porté.
-- Le toucher n'est pas plafonné ici : le plafond dépend de l'équipement porté, qui n'est pas celui de cette spé.
---------------------------------------------------------------------------
-- Une pièce de l'ensemble que l'addon ne sait pas chiffrer n'est jamais dite moins bonne : effet sans statistiques (score
-- nul, objet inhabituel ou mieux), ou statistiques que le jeu n'a pas encore chargées. 4e valeur : vrai si à relire plus tard.
local function gainFor(key, set, link, loc)
  local s = set.s
  local unread, opaque = false, false
  local function sc(l, slot)
    if not l then return 0 end
    local v = ns:ScoreItem(l, { slot = slot, profileKey = key, intrinsic = true })
    if l ~= link then
      if not v then unread = true
      elseif v <= 0 then
        local d = ns.DBItem(ns.GetItemID(l))
        if not d or (d.q or 0) >= 2 then opaque = true end
      end
    end
    return v or 0
  end
  for _, l in pairs(s) do if sameItem(l, link) then return nil end end
  local old, new, at
  local slots = ns.LOC_SLOTS[loc]
  local mhLoc, style = s[16] and ns.GetEquipLoc(s[16]), (ns.PROFILES[key] or {}).weapons
  if slots and #slots == 1 then at = { slots[1] }; old, new = sc(s[slots[1]], slots[1]), sc(link, slots[1])
  elseif slots and #slots == 2 then
    -- (bagues, bijoux : la plus faible des deux que l'on sait chiffrer)
    local a = sc(s[slots[1]], slots[1]); local skipA = opaque
    opaque = false
    local b = sc(s[slots[2]], slots[2]); local skipB = opaque
    opaque = skipA and skipB
    local second = not skipB and (skipA or b < a)
    at = { second and slots[2] or slots[1] }; old, new = second and b or a, sc(link, slots[1])
  elseif ns.TWOH_LOCS[loc] then
    if style == "dw" or style == "shield" then return nil end
    at = { 16, 17 }; old, new = sc(s[16], 16) + sc(s[17], 17), sc(link, 16)
  elseif ns.OH_LOCS[loc] then
    if (mhLoc and ns.TWOH_LOCS[mhLoc]) or style == "2h" or (style == "shield" and loc ~= "INVTYPE_SHIELD") or (style == "dw" and loc ~= "INVTYPE_WEAPONOFFHAND") then return nil end
    if loc == "INVTYPE_WEAPONOFFHAND" and not ns:CanDW() then return nil end
    at = { 17 }; old, new = sc(s[17], 17), sc(link, 17)
  elseif ns.MH_LOCS[loc] then
    if (mhLoc and ns.TWOH_LOCS[mhLoc]) or style == "2h" then return nil end
    at = { 16 }; old, new = sc(s[16], 16), sc(link, 16)
    if loc == "INVTYPE_WEAPON" and style == "dw" and s[17] and ns:CanDW() then
      local o2, n2 = sc(s[17], 17), sc(link, 17)
      if n2 - o2 > new - old then at, old, new = { 17 }, o2, n2 end
    end
  else return nil end
  if unread or opaque then return nil, nil, nil, unread end
  -- Bonus d'ensemble (« Tenue du tigre »…) : comptés avec les pièces de cette spé
  local e, seen = { links = s, sets = {}, setOf = {} }, {}
  for slot, l in pairs(s) do
    local sid, id = ns:ItemSetID(l), ns.GetItemID(l) or 0
    if sid then
      e.setOf[slot] = sid
      if not seen[id] then seen[id] = true; e.sets[sid] = (e.sets[sid] or 0) + 1 end
    end
  end
  local keep = ns._equipped
  ns._equipped = e
  local ok, d = pcall(ns.SetDelta, ns, link, at, key)
  ns._equipped = keep
  local diff = new + (ok and d or 0) - old
  if new <= 0 or diff <= 0.05 then return nil end
  return diff, ns:GainPct(diff, old, key), #at == 1 and at[1] or nil
end
-- Gain (en %) qu'apporterait cet objet à l'ensemble de cette clé ; nil si aucun
function ns:SetGainPct(key, link)
  local set, loc = self:GearSet(key), link and ns.GetEquipLoc(link)
  if not (set and loc) then return nil end
  local d, pct = gainFor(key, set, link, loc)
  return d and pct or nil
end
-- Garde une pièce dans un ensemble sans la mettre : à la place de la moins bonne des deux (anneaux, bijoux) ; une arme à
-- deux mains libère la main gauche
function ns:QuickSetKeep(key, link)
  local set, loc = self:GearSet(key), link and ns.GetEquipLoc(link)
  if not (set and loc) then return false end
  for _, l in pairs(set.s) do
    if sameItem(l, link) then ns.Notice(string.format(ns.FrEn("%s est déjà dans l'ensemble « %s ».", "%s is already in the set “%s”."), link, self:GearSetName(key))) return false end
  end
  local _, _, at = gainFor(key, set, link, loc)
  local slots = ns.LOC_SLOTS[loc]
  if not at then
    if slots then at = (#slots == 2 and set.s[slots[1]] and not set.s[slots[2]]) and slots[2] or slots[1]
    elseif ns.OH_LOCS[loc] then at = 17 else at = 16 end
  end
  set.s[at] = link
  if at == 16 and ns.TWOH_LOCS[loc] then set.s[17] = nil end
  set.auto = nil
  self:_SetsTouched()
  ns.Notice(string.format(ns.FrEn("%s : gardé dans l'ensemble « %s ».", "%s: kept in the set “%s”."), link, self:GearSetName(key)))
  return true
end
-- Maj + clic droit : d'abord une question, sous la pièce. La mettre et la garder dans l'ensemble de ta spé, seulement la
-- mettre, ou la garder (sans la mettre) pour un autre ensemble, avec ce qu'elle lui apporte ; « elle sera liée à toi »
-- quand elle ne l'est pas encore. Le jeu demande lui-même de confirmer la liaison quand elle est mise.
function ns:QuickSetAsk(link, bag, slot, anchor)
  if not (link and ns.GetEquipLoc(link)) then return false end
  if not (ns._OpenChoiceMenu and anchor) then return self:QuickSetAdd(link, bag, slot) end
  if InCombatLockdown() then ns.Notice("Pas en combat : réessaie juste après.") return true end
  local info = C_Container.GetContainerItemInfo(bag, slot)
  local ok, _, _, _, _, _, _, _, _, _, _, _, _, _, bind = pcall((C_Item and C_Item.GetItemInfo) or GetItemInfo, link)
  local entries = { { header = ns.FrEn("Que faire de cette pièce ?", "What to do with this piece?") } }
  if not (info and info.isBound) and ok and bind == 2 then
    entries[#entries + 1] = { header = "|cffff9a40" .. ns.FrEn("Elle sera liée à toi dès que tu la mets.", "It will be bound to you once you wear it.") .. "|r" }
  end
  local mine = self:GetProfileKey()
  entries[#entries + 1] = { "wear", string.format(ns.FrEn("La mettre et la garder dans « %s »", "Wear it and keep it in “%s”"), self:GearSetName(mine)) }
  entries[#entries + 1] = { "only", ns.FrEn("Seulement la mettre", "Just wear it") }
  local others = {}
  for _, x in ipairs(self:GearSets()) do
    if x.set and x.key ~= mine then
      local g = self:SetGainPct(x.key, link)
      others[#others + 1] = { "keep:" .. x.key, x.name .. (g and string.format("  |cff4dff66+%.0f %%|r", g) or ""), icon = self:GearSetIcon(x.key) }
    end
  end
  if #others > 0 then
    entries[#entries + 1] = { header = ns.FrEn("La garder, sans la mettre, pour", "Keep it, without wearing it, for") }
    for _, e in ipairs(others) do entries[#entries + 1] = e end
  end
  ns._OpenChoiceMenu(anchor, entries, function(v)
    if v == "wear" then ns:QuickSetAdd(link, bag, slot)
    elseif v == "only" then ns:QuickSetAdd(link, bag, slot, true)
    else
      local key = v:match("^keep:(.+)$")
      if key then ns:QuickSetKeep(key, link) end
    end
  end)
  return true
end

-- Pièces que tu as pour cet emplacement, hors celles portées : sacs, et banque (vue à ta dernière visite), avec leur score
-- pour ta spé ; la meilleure d'abord
function ns:OwnedForSlot(slot)
  local key, out, seen = self:GetProfileKey(), {}, {}
  local function fits(loc)
    if slot == 16 then return ns.MH_LOCS[loc] or ns.TWOH_LOCS[loc] end
    if slot == 17 then return ns.OH_LOCS[loc] or (loc == "INVTYPE_WEAPON" and ns:CanDW()) end
    for _, s in ipairs(ns.LOC_SLOTS[loc] or {}) do if s == slot then return true end end
  end
  local function add(link, where)
    local loc = ns.GetEquipLoc(link)
    local id = ns.GetItemID(link)
    local k = sig(link) or id -- (deux variantes d'un même objet : deux pièces différentes)
    if not (loc and id and fits(loc)) or seen[k] then return end
    local i = ns.ItemInfo(link)
    if i and i.db and not self:CanWear(i.db) then return end
    seen[k] = true
    out[#out + 1] = { link = link, where = where, score = self:ScoreItem(link, { slot = slot, profileKey = key, intrinsic = true }) or 0 }
  end
  for _, it in ipairs(self:ScanBags()) do add(it.link, "bags") end
  for _, l in ipairs(((self.db or {}).bank or {})[self.charKey or ""] or {}) do add(l, "bank") end
  table.sort(out, function(a, b) return a.score > b.score end)
  return out
end

-- « Tu possèdes mieux » : une pièce de tes sacs ou de ta banque meilleure pour ta spé que cet objet (pour un anneau ou un
-- bijou : deux meilleurs, portés compris). Rien quand seule la pièce portée est meilleure : l'infobulle le dit déjà.
local obCache, obGen = {}, nil
function ns:OwnBetter(link)
  if not (self.db and self.charKey and ns.isStr(link)) then return nil end
  local loc = ns.GetEquipLoc(link)
  local slots = loc and ns.LOC_SLOTS[loc]
  if not slots then return nil end -- (armes : le maniement compte, pas seulement le score)
  if obGen ~= self.gen then obCache, obGen = {}, self.gen end
  local c = obCache[link]
  if c ~= nil then return c or nil end
  local key, slot, res = self:GetProfileKey(), slots[1], false
  local mine = self:ScoreItem(link, { slot = slot, profileKey = key, intrinsic = true })
  if mine and mine > 0 then
    local id, best, n = ns.GetItemID(link), nil, 0
    local function try(l, where)
      if not l or ns.GetItemID(l) == id then return end
      local lc = ns.GetEquipLoc(l)
      local ls = lc and ns.LOC_SLOTS[lc]
      if not (ls and ls[1] == slot) then return end
      local v = self:ScoreItem(l, { slot = slot, profileKey = key, intrinsic = true })
      if v and v > mine * 1.02 + 0.05 then
        n = n + 1
        if where ~= "worn" and (not best or v > best.v) then best = { link = l, where = where, v = v } end
      end
    end
    local e = self:Equipped().links
    for _, s in ipairs(slots) do try(e[s], "worn") end
    for _, it in ipairs(self:ScanBags()) do try(it.link, "bags") end
    for _, l in ipairs((self.db.bank or {})[self.charKey] or {}) do try(l, "bank") end
    if best and n >= #slots then res = best end
  end
  obCache[link] = res
  return res or nil
end

-- Ta spé : une pièce portée meilleure que celle de son ensemble y prend sa place (armes : même maniement seulement)
function ns:FreshenGearSet()
  local key = self:GetProfileKey()
  local set = self:GearSet(key)
  if not set then return end
  local touched = false
  for _, slot in ipairs(SLOTS) do
    local link = self:Equipped().links[slot]
    local loc = link and ns.GetEquipLoc(link)
    if loc and self:GetItemStatTable(link) then
      local d, _, at = gainFor(key, set, link, loc)
      if d and at and (at < 16 or at == 18 or not set.s[at] or ns.GetEquipLoc(set.s[at]) == loc) then set.s[at] = link; touched = true end
    end
  end
  if touched then self:_SetsTouched() end
end
-- Spé (autre que la tienne) que cet objet améliore le plus : clé, gain, pourcentage ; nil si aucune
local cache, cacheGen = {}, nil
function ns:OtherSetGain(link)
  if not (self.charKey and self.db and self.db.gearSets and self.db.gearSets[self.charKey]) then return nil end
  local loc = ns.GetEquipLoc(link)
  if not loc or self:AllSlotsLocked(loc) then return nil end
  local gen = tostring(self.valGen) .. ":" .. (self._setGen or 0)
  if cacheGen ~= gen then cache, cacheGen = {}, gen end
  local c = cache[link]
  if c == nil then
    local mine, bk, bd, bp = self:GetProfileKey(), nil, nil, nil
    local ready, again = self:GetItemStatTable(link) ~= nil, false
    for key, set in pairs(store()) do
      if ready and key ~= mine and ns.PROFILES[key] then
        local d, p, _, unread = gainFor(key, set, link, loc)
        if unread then again = true end
        if d and (not bp or p > bp or (p == bp and key < bk)) then bk, bd, bp = key, d, p end
      end
    end
    c = bk and { bk, bd, bp } or false
    if ready and not again then cache[link] = c end
  end
  if c then return c[1], c[2], c[3] end
end

---------------------------------------------------------------------------
-- Changement de spé : ce que tu portais est retenu pour la spé quittée, et l'ensemble de la nouvelle est proposé
---------------------------------------------------------------------------
-- Arbre de talents, et non la spé : en Fureur, elle suit aussi les armes portées sans qu'un talent ait changé
local last -- { group, key, tree, sure }
local function look()
  local key = ns:GetProfileKey()
  return { group = ns:TalentGroupKey(), key = key, tree = ns._detectedTree, sure = ns._detectedByPoints and true or false }
end
-- Équipement au premier message du changement : il peut être remplacé avant que les talents soient tous lus
local snap -- { links, t }
local function holds(links, set)
  for slot, want in pairs(set.s) do
    if not ns:IsLocked(slot) and not sameItem(links[slot], want) and not (PAIR[slot] and sameItem(links[PAIR[slot]], want)) then return false end
  end
  return true
end
local function changed()
  if not (ns.db and ns.charKey and ns.ShowSetPrompt) then return end
  local cur = look()
  if not cur.sure then return end
  local old, links = last, snap and snap.links or ns:Equipped().links
  last, snap = cur, nil
  if not (old and old.key ~= cur.key and (old.group ~= cur.group or old.tree ~= cur.tree)) then return end
  -- Retenu seulement si ce n'est pas simplement l'équipement d'une autre spé gardé sur toi
  local s = store()[old.key]
  if not s or s.auto then
    local other = false
    for key, set in pairs(store()) do if key ~= old.key and holds(links, set) then other = true end end
    if not other then ns:SaveGearSet(old.key, true, links) end
  end
  if ns:Opt("setPrompt") and ns:GearSet(cur.key) and not ns:GearSetWorn(cur.key) and ns.ShowSetPrompt then ns:ShowSetPrompt(cur.key) end
end
local token, fresh = 0, false
local f = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_ENTERING_WORLD", "ACTIVE_TALENT_GROUP_CHANGED", "PLAYER_SPECIALIZATION_CHANGED", "PLAYER_TALENT_UPDATE", "PLAYER_REGEN_ENABLED", "PLAYER_EQUIPMENT_CHANGED" }) do pcall(f.RegisterEvent, f, e) end
f:SetScript("OnEvent", function(_, event)
  if not (ns.db and ns.charKey) then return end
  if event == "PLAYER_REGEN_ENABLED" then
    local a = after
    after = nil
    if a and GetTime() - a.t < 300 then C_Timer.After(0.5, function() ns:WearGearSet(a.key, true) end) end
    return
  end
  if event == "PLAYER_EQUIPMENT_CHANGED" then
    if fresh or not ns.ShowSetPrompt then return end
    fresh = true
    C_Timer.After(2, function()
      fresh = false
      -- (changement de spé en cours de lecture : l'équipement porté est encore celui de l'autre)
      local c = look()
      if last and c.sure and c.group == last.group and c.tree == last.tree then last = c end -- (Fureur : deux armes ou deux mains)
      if last and last.key == c.key then ns:FreshenGearSet() end
      ns:RefreshHubSoon("gear")
    end)
    return
  end
  -- (les talents arrivent en plusieurs messages : attendre que tout soit là)
  token = token + 1
  local t = token
  if event ~= "PLAYER_ENTERING_WORLD" and not (snap and GetTime() - snap.t < 30) then
    snap = { links = {}, t = GetTime() }
    for slot, link in pairs(ns:Equipped().links) do snap.links[slot] = link end
  end
  C_Timer.After(event == "PLAYER_ENTERING_WORLD" and 5 or 2.5, function()
    if t ~= token then return end
    if event == "PLAYER_ENTERING_WORLD" and not last then local c = look(); if c.sure then last = c end return end
    changed()
  end)
end)
ns._SetsChanged = changed -- (tests)

---------------------------------------------------------------------------
-- Proposition à l'écran, et menu de la page Équipement
---------------------------------------------------------------------------
ns.DeferModule("perso", function()
if not ns.HubEnv then return end
if setfenv then setfenv(1, ns.HubEnv) end
local P, shown
function ns:ShowSetPrompt(key)
  local queue = ns:GearSetPlan(key)
  if not queue or #queue == 0 then return end
  if InCombatLockdown() then return end
  if not P then
    P = CreateFrame("Frame", "WFOSetPrompt", UIParent)
    P:SetFrameStrata("DIALOG"); P:SetSize(370, 58); P:SetPoint("TOP", 0, -150); P:EnableMouse(true)
    P.box = box(P, "BACKGROUND", 10)
    P.icon = P:CreateTexture(nil, "ARTWORK"); P.icon:SetSize(34, 34); P.icon:SetPoint("LEFT", 12, 0); P.icon:SetTexture("Interface\\Icons\\INV_Chest_Plate06")
    P.title = text(P, "GameFontNormal", 13, "bold"); P.title:SetPoint("TOPLEFT", 56, -13); P.title:SetPoint("RIGHT", P, "RIGHT", -134, 0); P.title:SetWordWrap(false); P.title:SetJustifyH("LEFT")
    P.sub = text(P, "GameFontHighlightSmall", 11); P.sub:SetPoint("TOPLEFT", P.title, "BOTTOMLEFT", 0, -3)
    P.close = makeButton(P, "×", 24, 24, function() P:Hide() end, "ghost"); P.close:SetPoint("RIGHT", -8, 0)
    P.go = makeButton(P, "Mettre", 84, 30, function() P:Hide(); ns:WearGearSet(P.key) end, "primary"); P.go:SetPoint("RIGHT", P.close, "LEFT", -4, 0)
    P:RegisterEvent("PLAYER_REGEN_DISABLED")
    P:SetScript("OnEvent", function() P:Hide() end)
    ns._SetPrompt = P
  end
  local s = skin()
  P.key = key
  P.box:SetColors(s.panel, accent())
  P.icon:SetTexture(ns:GearSetIcon(key))
  P.title:SetText(ns:GearSetName(key)); P.title:SetTextColor(rgb(s.text))
  P.sub:SetText("Équipement : " .. #queue .. (#queue > 1 and " pièces à changer" or " pièce à changer")); P.sub:SetTextColor(rgb(s.muted))
  P.go:Restyle(); P.close:Restyle()
  P:Show()
  shown = (shown or 0) + 1
  local t = shown
  C_Timer.After(25, function() if t == shown then P:Hide() end end)
end

-- Page Équipement : « Ensembles ▾ » : une seule colonne. D'abord ce qu'on fait tous les jours (mettre un ensemble) ; le reste
-- s'ouvre à la place, avec un retour (23/12/2026 : chaque action répétait tous les ensembles, le menu sortait de l'écran).
local SUB = {
  { "save", "Enregistrer ce que je porte", "Save what I'm wearing", "Enregistrer ce que tu portes pour", true },
  { "pieces", "Voir les pièces", "See the pieces", "Pièces de l'ensemble" },
  { "edit", "Changer le nom ou l'icône", "Change the name or icon", "Nom et icône" },
  { "cmp", "Comparer dans l'infobulle", "Compare in the tooltip", "Comparer dans l'infobulle à" },
  { "drop", "Oublier un ensemble", "Forget a set", "Oublier" },
}
function ns._GearSetMenu(anchor, what)
  local entries, sets, saved = {}, ns:GearSets(), 0
  for _, x in ipairs(sets) do if x.set then saved = saved + 1 end end
  if not what then
    entries[1] = { header = "Mettre l'équipement de" }
    for _, x in ipairs(sets) do
      local worn = x.set and ns:GearSetWorn(x.key)
      if x.set then entries[#entries + 1] = { "wear:" .. x.key, x.name .. (worn and "  |cff4dff66✓ porté|r" or ""), on = worn, icon = ns:GearSetIcon(x.key) } end
    end
    if saved < #sets then
      if saved > 0 then entries[#entries + 1] = { header = ns.FrEn("Le meilleur de tes sacs pour", "The best from your bags for") }
      else entries[1] = { header = ns.FrEn("Mettre le meilleur de tes sacs pour", "Equip the best from your bags for") } end
      for _, x in ipairs(sets) do if not x.set then entries[#entries + 1] = { "wear:" .. x.key, x.name } end end
    end
    entries[#entries + 1] = { header = ns.FrEn("Tes ensembles", "Your sets") }
    entries[#entries + 1] = { "new:x", ns.FrEn("Nouvel ensemble (raid, JcJ…)", "New set (raid, PvP…)") }
    for _, m in ipairs(SUB) do if m[5] or saved > 0 then entries[#entries + 1] = { "menu:" .. m[1], ns.FrEn(m[2], m[3]) .. "  |cff9a9a9a›|r" } end end
  else
    for _, m in ipairs(SUB) do if m[1] == what then entries[1] = { header = m[4] } end end
    local cmp = ns:CompareSetKey()
    if what == "cmp" then entries[#entries + 1] = { "cmp:-", ns.FrEn("Aucun ensemble", "No set"), on = not cmp } end
    for _, x in ipairs(sets) do
      if x.set or what == "save" then
        entries[#entries + 1] = { what .. ":" .. x.key, x.name .. (what == "save" and x.set and "  |cff9a9a9aremplacer|r" or ""), on = what == "cmp" and cmp == x.key or nil, icon = x.set and ns:GearSetIcon(x.key) or nil }
      end
    end
    if what == "save" then entries[#entries + 1] = { "new:x", ns.FrEn("Nouvel ensemble à ton nom…", "New set with your own name…") } end
    entries[#entries + 1] = { "back:x", "|cff9a9a9a‹|r " .. ns.FrEn("Retour", "Back") }
  end
  openChoiceMenu(anchor, entries, function(v)
    local act, key = v:match("^(%a+):(.+)$")
    if act == "menu" then ns._GearSetMenu(anchor, key)
    elseif act == "back" then ns._GearSetMenu(anchor)
    elseif act == "wear" then ns:WearGearSet(key)
    elseif act == "new" then ns:AskNewGearSet()
    elseif act == "edit" then ns:EditGearSet(key)
    elseif act == "pieces" then ns:EditGearSetPieces(key, anchor)
    elseif act == "save" then ns:SaveEquipmentSet(key)
    elseif act == "cmp" then ns:SetCompareSet(key ~= "-" and key or nil)
    else local nm = ns:GearSetName(key); ns:ForgetGearSet(key); ns.Notice("Ensemble « " .. nm .. " » oublié.") end
  end)
end
-- Ensemble auquel l'infobulle compare les objets, pour ce personnage (nil : aucun)
function ns:CompareSetKey()
  local c = self.db and self.charKey and type(self.db.compareSet) == "table" and self.db.compareSet[self.charKey]
  return c and self:GearSet(c) and c or nil
end
function ns:SetCompareSet(key)
  if not (self.db and self.charKey) then return end
  self.db.compareSet = type(self.db.compareSet) == "table" and self.db.compareSet or {}
  self.db.compareSet[self.charKey] = key
end
-- Écart de score d'un objet avec la pièce de l'ensemble au même emplacement (anneaux, bijoux : la plus faible des deux)
function ns:CompareToSet(link, key)
  local set = key and self:GearSet(key)
  local slots = set and ns.LOC_SLOTS[ns.GetEquipLoc(link) or ""]
  if not slots then return nil end
  -- (chaque pièce avec son propre toucher et sa propre expertise, pour la spé de l'ensemble ; l'objet comparé prend la
  -- place de la plus faible)
  local old, oldLink
  for _, sl in ipairs(slots) do
    local l = set.s[sl]
    local v = l and (self:ScoreItem(l, { slot = sl, profileKey = key, replacedHit = self:HitOf(l), replacedExp = self:ExpOf(l) }) or 0) or 0
    if not old or v < old then old, oldLink = v, l end
  end
  local new = self:ScoreItem(link, { slot = slots[1], profileKey = key, replacedHit = self:HitOf(oldLink), replacedExp = self:ExpOf(oldLink) })
  if not new then return nil end
  return new - (old or 0)
end
table.insert(ns.TOOLTIP_EXTRA, function(tip, _, link, head)
  local key = ns:CompareSetKey()
  if not (key and ns.isStr(link)) then return end
  local ok, d = pcall(ns.CompareToSet, ns, link, key)
  if not (ok and d) or math.abs(d) < 0.05 then return end
  head()
  tip:AddDoubleLine(string.format(ns.FrEn("Contre « %s »", "Against “%s”"), ns:GearSetName(key)), string.format("%+.1f", d), 1, 0.82, 0, d > 0 and 0.3 or 1, d > 0 and 1 or 0.4, d > 0 and 0.4 or 0.4)
end)
-- Où est une pièce de l'ensemble : « worn » (portée), « bags », « bank » (vue à ta dernière visite), sinon nil (introuvable)
function ns:GearSetPieceWhere(link)
  if not link then return nil end
  for _, l in pairs(self:Equipped().links or {}) do if same(l, link) then return "worn" end end
  for _, it in ipairs(self:ScanBags()) do if same(it.link, link) then return "bags" end end
  for _, l in ipairs(((self.db or {}).bank or {})[self.charKey or ""] or {}) do if same(l, link) then return "bank" end end
  return nil
end
local WHERE_C = { worn = { "4dff66", "portée" }, bags = { "ffd100", "dans tes sacs" }, bank = { "ff6060", "à la banque" }, none = { "ff6060", "introuvable" } }
local function whereText(w) local c = WHERE_C[w or "none"]; return c and ("|cff" .. c[1] .. ns.Tr(c[2]) .. "|r") or "" end
-- Les pièces d'un ensemble, emplacement par emplacement, avec l'endroit où chacune se trouve ; une case choisie : une pièce
-- que tu possèdes (sans la porter), ou la vider
function ns:EditGearSetPieces(key, anchor)
  local set = self:GearSet(key)
  if not set then return end
  local entries = { { header = string.format(ns.FrEn("« %s » : clique une case", "“%s”: click a slot"), self:GearSetName(key)) } }
  for _, slot in ipairs(SLOTS) do
    local link = set.s[slot]
    local w = link and self:GearSetPieceWhere(link)
    local label = ns.Tr(ns.SLOT_NAMES[slot] or tostring(slot)) .. " : " .. (link and (tostring(link) .. "  " .. whereText(w)) or ("|cff9a9a9a" .. ns.Tr("vide") .. "|r"))
    entries[#entries + 1] = { "slot:" .. slot, label, icon = link and itemIcon(link) or nil }
  end
  openChoiceMenu(anchor, entries, function(v)
    local slot = tonumber(v:match("^slot:(%d+)$") or "")
    if slot then self:PickGearSetPiece(key, slot, anchor) end
  end)
end
function ns:PickGearSetPiece(key, slot, anchor)
  local set = self:GearSet(key)
  if not set then return end
  local entries = { { header = ns.Tr(ns.SLOT_NAMES[slot] or tostring(slot)) } }
  local seen, n = {}, 0
  local cur = self:Equipped().links[slot]
  local function add(link, where)
    local id = ns.GetItemID(link)
    local k = id and sig(link) or id
    if not id or seen[k] then return end
    seen[k] = true; n = n + 1
    entries[#entries + 1] = { "pick:" .. n, tostring(link) .. "  " .. whereText(where), icon = itemIcon(link), on = same(set.s[slot], link), link = link }
  end
  if cur then add(cur, "worn") end
  for _, o in ipairs(self:OwnedForSlot(slot)) do add(o.link, o.where) end
  if set.s[slot] then entries[#entries + 1] = { "clear:x", "|cffff8080" .. ns.FrEn("Vider cette case", "Empty this slot") .. "|r" } end
  if n == 0 and not set.s[slot] then entries[#entries + 1] = { header = ns.FrEn("Aucune pièce pour cette case", "No piece for this slot") } end
  openChoiceMenu(anchor, entries, function(v)
    if v == "clear:x" then set.s[slot] = nil
    else
      local i = tonumber(v:match("^pick:(%d+)$") or "")
      for _, e in ipairs(entries) do if e[1] == v and e.link then
        set.s[slot] = e.link
        -- (une arme à deux mains et une main gauche ne se portent pas ensemble : la dernière choisie reste)
        if slot == 16 and ns.TWOH_LOCS[ns.GetEquipLoc(e.link) or ""] then set.s[17] = nil
        elseif slot == 17 and set.s[16] and ns.TWOH_LOCS[ns.GetEquipLoc(set.s[16]) or ""] then set.s[16] = nil end
      end end
      if not i then return end
    end
    set.auto = nil -- (choisi à la main : rien ne le change plus tout seul)
    self:_SetsTouched()
    self:EditGearSetPieces(key, anchor)
  end)
end
-- Nom (24 lettres au plus) et icône d'un ensemble
function ns:EditGearSet(key)
  if not ns:GearSet(key) then return end
  ns.Ask{ text = ns.FrEn("Nom de l'ensemble :", "Name of the set:"), edit = ns:GearSetName(key), max = 24,
    accept = ns.FrEn("Enregistrer", "Save"), alt = ns.FrEn("Icône…", "Icon…"), cancel = ns.FrEn("Annuler", "Cancel"),
    onAccept = function(t) ns:RenameGearSet(key, t) end,
    onAlt = function(t) ns:PickGearSetIcon(ns:RenameGearSet(key, t)) end }
end
-- Icônes proposées : celles des pièces de l'ensemble, puis des icônes du jeu pour chaque usage (résistances, pêche,
-- JcJ, monture…)
local ICON_DIR = "Interface\\Icons\\"
local ICONS = { "INV_Chest_Plate06", "INV_Helmet_03", "INV_Sword_04", "INV_Axe_09", "INV_Mace_01", "INV_Staff_08",
  "INV_Weapon_Bow_07", "INV_Shield_06", "INV_Misc_Gear_01", "INV_Misc_Bag_08", "Ability_Warrior_DefensiveStance",
  "Ability_Warrior_BattleShout", "Ability_DualWield", "Ability_Rogue_Eviscerate", "Ability_Hunter_RunningShot",
  "Spell_Holy_HolyBolt", "Spell_Nature_HealingTouch", "Spell_Shadow_ShadowBolt", "Spell_Fire_FireBolt02",
  "Spell_Frost_FrostBolt02", "Spell_Fire_SealOfFire", "Spell_Frost_WizardMark", "Spell_Nature_ProtectionformNature",
  "Spell_Shadow_AntiShadow", "Spell_Holy_SealOfWisdom", "Trade_Fishing", "Trade_Mining", "Trade_Herbalism",
  "INV_BannerPVP_01", "INV_BannerPVP_02", "Ability_Mount_RidingHorse", "INV_Misc_Head_Dragon_01" }
local picker
function ns:PickGearSetIcon(key)
  local set = ns:GearSet(key)
  if not set then return end
  if not picker then
    picker = CreateFrame("Frame", "WFOSetIconPicker", UIParent, "TooltipBackdropTemplate")
    if ns.Theme and ns.Theme.panel then ns.Theme.panel(picker) end -- (style Battle.net)
    picker:SetFrameStrata("FULLSCREEN_DIALOG"); picker:SetToplevel(true); picker:EnableMouse(true); picker:SetClampedToScreen(true)
    picker:SetPoint("TOP", UIParent, "TOP", 0, -160)
    picker.title = picker:CreateFontString(nil, "OVERLAY", "GameFontNormal"); picker.title:SetPoint("TOP", 0, -14)
    picker.close = makeButton(picker, "×", 22, 22, function() picker:Hide() end, "ghost"); picker.close:SetPoint("TOPRIGHT", -6, -6)
    picker.buttons = {}
    tinsert(UISpecialFrames, "WFOSetIconPicker")
    ns._SetIconPicker = picker
  end
  -- (pièces de l'ensemble d'abord, chaque icône une seule fois)
  local list, have = {}, {}
  for _, slot in ipairs(SLOTS) do
    local ic = ns._GearItemIcon(set.s[slot])
    if ic and not have[ic] then have[ic] = true; table.insert(list, ic) end
  end
  for i = 1, #ICONS do
    local path = ICON_DIR .. ICONS[i]
    if not have[path] then have[path] = true; table.insert(list, path) end
  end
  local COLS, SIZE = 10, 34
  for i, ic in ipairs(list) do
    local b = picker.buttons[i]
    if not b then
      b = CreateFrame("Button", nil, picker)
      b:SetSize(SIZE - 2, SIZE - 2)
      b.tex = b:CreateTexture(nil, "ARTWORK"); b.tex:SetAllPoints()
      b.hl = b:CreateTexture(nil, "HIGHLIGHT"); b.hl:SetAllPoints(); pcall(b.hl.SetColorTexture, b.hl, 1, 1, 1, 0.25)
      picker.buttons[i] = b
    end
    b:ClearAllPoints(); b:SetPoint("TOPLEFT", 14 + ((i - 1) % COLS) * SIZE, -38 - math.floor((i - 1) / COLS) * SIZE)
    b.tex:SetTexture(ic)
    b:SetScript("OnClick", function() picker:Hide(); ns:SetGearSetIcon(key, ic) end)
    b:Show()
  end
  for i = #list + 1, #picker.buttons do picker.buttons[i]:Hide() end
  picker.title:SetText(string.format(ns.FrEn("Icône de « %s »", "Icon of “%s”"), ns:GearSetName(key)))
  picker:SetSize(28 + COLS * SIZE, 52 + math.ceil(#list / COLS) * SIZE)
  picker:Show()
  return list
end

-- Une ligne par ensemble retenu, pour le résumé de la page Équipement
function ns:GearSetLines()
  local t = {}
  for _, x in ipairs(self:GearSets()) do
    if x.set then
      local queue, missing = self:GearSetPlan(x.key)
      local gs = ns.GearScoreOn() and type(x.set.s) == "table" and ns.GearScoreOf(x.set.s, select(2, UnitClass("player")))
      t[#t + 1] = x.name .. (gs and (" (" .. ns.GearScoreText(gs) .. ")") or "") .. " : " .. ((#queue == 0 and #missing == 0) and "|cff4dff66porté|r"
        or (#missing > 0 and "|cffff9a40" .. #missing .. " introuvable" .. (#missing > 1 and "s" or "") .. "|r" or "|cffffd100" .. #queue .. " à changer|r"))
    end
  end
  return t
end
end)

---------------------------------------------------------------------------
-- Barre d'ensembles (23/12/2026, « ne pas devoir à chaque fois les remplacer une par une, de raid à JcJ ») : une case par
-- ensemble enregistré, un clic le met ; « + » enregistre ce que tu portes sous un nouveau nom. Rien n'est sécurisé ici :
-- en combat, WearGearSet garde la demande et la fait à la fin.
---------------------------------------------------------------------------
local SETB, SGAP = 34, 4
local setBar
local function setBarDrop()
  if not (setBar and setBar.moving) then return end
  setBar.moving = false; setBar:StopMovingOrSizing()
  local p, _, rp, x, y = setBar:GetPoint()
  ns.db.confortPos = ns.db.confortPos or {}
  ns.db.confortPos.ensembles = { p, rp, x, y }
end
local function setBarButton(i)
  local b = CreateFrame("Button", nil, setBar)
  b.x = false
  b:SetSize(SETB, SETB); b:SetPoint("LEFT", (i - 1) * (SETB + SGAP), 0)
  b.icon = b:CreateTexture(nil, "ARTWORK"); b.icon:SetPoint("TOPLEFT", 2, -2); b.icon:SetPoint("BOTTOMRIGHT", -2, 2); b.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  b.frame = b:CreateTexture(nil, "OVERLAY"); b.frame:SetPoint("TOPLEFT", 0, 0); b.frame:SetPoint("BOTTOMRIGHT", 1, -1); b.frame:SetAtlas("UI-HUD-ActionBar-IconFrame")
  b.hover = b:CreateTexture(nil, "HIGHLIGHT"); b.hover:SetAllPoints(b.frame); b.hover:SetAtlas("UI-HUD-ActionBar-IconFrame-Mouseover")
  b.worn = b:CreateTexture(nil, "OVERLAY", nil, 2); b.worn:SetSize(16, 16); b.worn:SetPoint("BOTTOMRIGHT", 3, -3); b.worn:SetTexture("Interface\\RaidFrame\\ReadyCheck-Ready")
  b:RegisterForClicks("LeftButtonUp", "RightButtonUp"); b:RegisterForDrag("LeftButton")
  b:SetScript("OnDragStart", function() GameTooltip:Hide(); setBar.moving = true; setBar:StartMoving() end)
  b:SetScript("OnDragStop", setBarDrop)
  b:SetScript("OnClick", function(self, btn)
    local x = self.x
    if not x then return end
    if not x.key then ns:AskNewGearSet() return end
    if btn ~= "RightButton" then ns:WearGearSet(x.key) return end
    if not ns._OpenChoiceMenu then return end
    GameTooltip:Hide()
    ns._OpenChoiceMenu(self, { { header = x.name }, { "save", ns.FrEn("Enregistrer ce que je porte", "Save what I'm wearing") }, { "edit", ns.FrEn("Changer le nom ou l'icône", "Change the name or icon") },
      { "drop", ns.FrEn("Oublier cet ensemble", "Forget this set") } }, function(v)
      if v == "save" then ns:SaveEquipmentSet(x.key) elseif v == "edit" then if ns.EditGearSet then ns:EditGearSet(x.key) end else ns:ForgetGearSet(x.key) end
    end)
  end)
  b:SetScript("OnEnter", function(self)
    if not self.x or setBar.moving then return end
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    if self.x.key then
      GameTooltip:SetText(self.x.name, 1, 0.82, 0)
      if self.x.worn then GameTooltip:AddLine(ns.FrEn("Porté en ce moment", "Worn right now"), 0.35, 1, 0.45) end
      GameTooltip:AddLine(ns.FrEn("Clic : le mettre. Clic droit : le modifier.", "Click: equip it. Right-click: edit it."), 0.7, 0.72, 0.78)
    else
      GameTooltip:SetText(ns.FrEn("Nouvel ensemble", "New set"), 1, 0.82, 0)
      GameTooltip:AddLine(ns.FrEn("Enregistre ce que tu portes sous le nom que tu veux.", "Saves what you are wearing under any name you like."), 1, 1, 1, true)
    end
    GameTooltip:AddLine(ns.FrEn("Glisser : déplacer la barre.", "Drag: move the bar."), 0.7, 0.72, 0.78)
    GameTooltip:Show()
  end)
  b:SetScript("OnLeave", function() GameTooltip:Hide() end)
  setBar.b[i] = b
  return b
end
local function setBarDraw()
  if not (ns.db and ns.charKey and ns.ConfortOn and ns:ConfortOn("setBar")) then if setBar then setBar:Hide() end return end
  if not setBar then
    setBar = CreateFrame("Frame", "FORGEVEREnsembles", UIParent)
    setBar.b, setBar.moving = {}, false
    setBar:SetFrameStrata("MEDIUM"); setBar:SetClampedToScreen(true); setBar:SetMovable(true)
    local p = ns.db.confortPos and ns.db.confortPos.ensembles
    if type(p) == "table" and p[1] then setBar:SetPoint(p[1], UIParent, p[2] or p[1], p[3] or 0, p[4] or 0) else setBar:SetPoint("CENTER", UIParent, "CENTER", 280, -190) end
  end
  local n = 0
  local function put(x)
    n = n + 1
    local b = setBar.b[n] or setBarButton(n)
    b.x = x; b.icon:SetTexture(x.icon); b.worn:SetShown(x.worn and true or false); b:Show()
  end
  for _, x in ipairs(ns:GearSets()) do if x.set then put({ key = x.key, name = x.name, icon = ns:GearSetIcon(x.key), worn = ns:GearSetWorn(x.key) }) end end
  put({ icon = "Interface\\Buttons\\UI-PlusButton-Up" })
  for i = n + 1, #setBar.b do setBar.b[i].x = false; setBar.b[i]:Hide() end
  setBar:SetSize(n * (SETB + SGAP) - SGAP, SETB); setBar:Show()
end
local barDue = false
function ns._SetBarSoon()
  if barDue or not (ns.db and ns.ConfortOn and ns:ConfortOn("setBar")) then return end
  barDue = true
  C_Timer.After(0.4, function() barDue = false; setBarDraw() end)
end
ns.ConfortWhen("setBar", setBarDraw)
ns.ConfortEvent("setBar", { "PLAYER_EQUIPMENT_CHANGED", "PLAYER_ENTERING_WORLD" }, function() ns._SetBarSoon() end)
ns._SetBarDraw = setBarDraw -- (tests)
