local ADDON, ns = ...

-- Guide des améliorations par source : donjons et raids (par boss), quêtes, réputations, vendeurs et artisanat.
-- Plus : butin utile dans l'infobulle des PNJ, résumé en entrant dans un donjon, récompenses à l'acceptation d'une quête.

local REP_NAMES = { [4] = "neutre", [5] = "amical", [6] = "honoré", [7] = "révéré", [8] = "exalté" }
ns.REP_LABELS = REP_NAMES

local function gainText(x)
  return string.format("|cff00ff00+%.1f (+%.0f %%)|r", x.gain, x.pct)
end

-- Toutes les améliorations disponibles en jeu pour la spé (mises en cache jusqu'au prochain changement)
function ns:AllUpgrades(key)
  key = key or self:GetProfileKey()
  local c = self._allUp
  local idx = self:WearableIndex()
  if c and c.gen == self.valGen and c.idx == idx and c.key == key then return c.list end
  local list = {}
  local worn = {}
  for _, l in pairs(self:Equipped().links) do local id = ns.GetItemID(l); if id then worn[id] = true end end
  for _, items in pairs(idx.byLoc) do
    for _, d in ipairs(items) do
      if not worn[d.id] then
        local diff, pct, where = self:UpgradeGain("wfo:" .. d.id, key)
        if diff and diff > 0.05 then list[#list + 1] = { d = d, gain = diff, pct = pct, where = where } end
      end
    end
  end
  table.sort(list, function(a, b) return a.gain > b.gain end)
  self._allUp = { gen = self.valGen, idx = idx, key = key, list = list }
  return list
end

-- Améliorations parmi une liste d'identifiants (butin d'un PNJ…)
function ns:UpgradesAmong(ids, max)
  local out = {}
  for id in tostring(ids or ""):gmatch("%d+") do
    local d = ns.DBItem(tonumber(id))
    if d and self:CanWear(d) and self:IsOpen(d) and (not self.PvPOk or self:PvPOk(d)) then
      local diff, pct = self:UpgradeGain("wfo:" .. d.id)
      if diff and diff > 0.05 then out[#out + 1] = { d = d, gain = diff, pct = pct } end
    end
  end
  table.sort(out, function(a, b) return a.gain > b.gain end)
  while #out > (max or 3) do table.remove(out) end
  return out
end

-- Niveau de réputation, nom et progression dans le niveau (ex. 3500 / 12000)
local function factionStanding(id)
  -- Client moderne : C_Reputation (niveau = reaction, progression entre deux seuils)
  if C_Reputation and C_Reputation.GetFactionDataByID then
    local ok, f = pcall(C_Reputation.GetFactionDataByID, id)
    if ok and type(f) == "table" and ns.isNum(f.reaction) then
      local cur, max
      if ns.isNum(f.currentStanding) and ns.isNum(f.currentReactionThreshold) and ns.isNum(f.nextReactionThreshold)
        and f.nextReactionThreshold > f.currentReactionThreshold then
        cur, max = f.currentStanding - f.currentReactionThreshold, f.nextReactionThreshold - f.currentReactionThreshold
      end
      return f.reaction, f.name, cur, max
    end
  end
  if not GetFactionInfoByID then return nil end
  local ok, name, _, standing, bmin, bmax, bval = pcall(GetFactionInfoByID, id)
  if ok and ns.isNum(standing) then
    local cur, max
    if ns.isNum(bmin) and ns.isNum(bmax) and ns.isNum(bval) and bmax > bmin then cur, max = bval - bmin, bmax - bmin end
    return standing, name, cur, max
  end
  return nil
end
ns._FactionProgress = factionStanding -- (page Réputations)

---------------------------------------------------------------------------
-- Métiers du joueur : identifiant de métier (fichiers du jeu) -> niveau de compétence
---------------------------------------------------------------------------
local PROF_IDS = { ["Alchimie"] = 1, ["Forge"] = 2, ["Enchantement"] = 3, ["Ingénierie"] = 4, ["Herboristerie"] = 5,
  ["Calligraphie"] = 6, ["Travail du cuir"] = 8, ["Minage"] = 9, ["Dépeçage"] = 10, ["Couture"] = 11,
  Alchemy = 1, Blacksmithing = 2, Enchanting = 3, Engineering = 4, Herbalism = 5, Inscription = 6,
  Leatherworking = 8, Mining = 9, Skinning = 10, Tailoring = 11 }
local PROF_FR = { [1] = "Alchimie", [2] = "Forge", [3] = "Enchantement", [4] = "Ingénierie", [6] = "Calligraphie",
  [8] = "Travail du cuir", [9] = "Minage", [11] = "Couture" }

function ns:PlayerProfessions()
  local out = {}
  if GetProfessions and GetProfessionInfo then
    -- Les deux métiers principaux : l'un ou l'autre peut manquer (pas d'ipairs sur une liste à trous)
    local r = { pcall(GetProfessions) }
    for i = 2, 3 do
      if r[1] and r[i] then
        local ok2, name, _, rank, maxRank = pcall(GetProfessionInfo, r[i])
        if ok2 and PROF_IDS[name] then out[PROF_IDS[name]] = { rank = rank, max = maxRank } end
      end
    end
  end
  if next(out) == nil then
    for _, s in ipairs(ns.SkillLines()) do
      if not s.header and PROF_IDS[s.name] then out[PROF_IDS[s.name]] = { rank = s.rank, max = s.max } end
    end
  end
  return out
end

local function knowsSpell(id)
  id = tonumber(id) or 0
  if id <= 0 then return nil end
  if IsPlayerSpell then local ok, v = pcall(IsPlayerSpell, id); if ok and v ~= nil then return v and true or false end end
  if IsSpellKnown then local ok, v = pcall(IsSpellKnown, id); if ok then return v and true or false end end
  return nil
end

---------------------------------------------------------------------------
-- Progression : score porté, score possible en jeu, historique jour après jour
---------------------------------------------------------------------------
-- key : spé pour laquelle compter (par défaut la spé active)
function ns:EquippedScore(key)
  key = key or self:GetProfileKey()
  local e = self:Equipped()
  local s = 0
  for slot = 1, 18 do
    local l = e.links[slot]
    if l then s = s + (self:ScoreItem(l, { slot = slot, replacedHit = self:HitOf(l), replacedExp = self:ExpOf(l), profileKey = key }) or 0) end
  end
  for sid, n in pairs(e.sets) do s = s + self:SetBonusValue(sid, n, key) end
  return s
end

-- key : spé pour laquelle mesurer l'avancement (par défaut la spé active ; la fiche de guilde passe la spé principale)
-- all : contre tout ce qui existe, butin de raid compris (fiche de guilde, historique : même mesure pour tous, quel que
-- soit ton choix) ; sinon contre le choix suivi (avant raid, raid ou JcJ)
function ns:Progress(key, all) return ns._CommonMeasure(all, ns._Progress, self, key, all) end
function ns:_Progress(key, all)
  key = key or self:GetProfileKey()
  local cur = self:EquippedScore(key)
  local gain, slotsTotal, slotsBest = 0, 0, 0
  local res = self:BestInGame(1, key, all)
  -- Meilleure main droite à deux mains : la main gauche n'est plus portée, son gain ne s'ajoute pas
  local mhTwoH = false
  for _, r in ipairs(res) do
    if r.group.key == "mh" and r.list[1] and ns.TWOH_LOCS[r.list[1].d.loc or ""] then mhTwoH = true end
  end
  for _, r in ipairs(res) do
    -- Emplacements verrouillés et main gauche sans objet possible : ni comptés « au meilleur », ni ajoutés au maximum
    if not r.skipped and not (r.group.key == "oh" and mhTwoH) then
      local n = #r.group.slots
      slotsTotal = slotsTotal + n
      if r.list[1] then gain = gain + r.list[1].gain else slotsBest = slotsBest + n end
    end
  end
  local best = cur + gain
  return { score = cur, best = best, pct = best > 0 and (cur / best * 100) or 100, slotsBest = slotsBest,
    slotsTotal = slotsTotal, ilvl = self:AverageItemLevel() }
end

-- Une entrée par jour (la dernière valeur du jour), 60 jours gardés
function ns:RecordProgress()
  if not self.db then return end
  self.db.history = self.db.history or {}
  local h = self.db.history[self.charKey]
  if not h then h = {}; self.db.history[self.charKey] = h end
  local ok, p = pcall(self.Progress, self, nil, true)
  if not ok then return end
  local today = date("%Y-%m-%d")
  local last = h[#h]
  -- Choix JcJ : l'historique garde ta dernière mesure JcE (les deux ne se comparent pas)
  if self:BisMode() == "pvp" and last and last.pct then p.score, p.pct = last.score or p.score, last.pct end
  local entry = { d = today, ilvl = math.floor(p.ilvl * 10 + 0.5) / 10, score = math.floor(p.score + 0.5),
    pct = math.floor(p.pct + 0.5), lvl = UnitLevel("player") }
  if last and last.d == today then h[#h] = entry else h[#h + 1] = entry end
  while #h > 60 do table.remove(h, 1) end
  -- Résumé du personnage (page « Personnages »)
  self.db.chars = self.db.chars or {}
  local _, class = UnitClass("player")
  self.db.chars[self.charKey] = { class = class, level = UnitLevel("player"), spec = self:GetProfile().name,
    ilvl = entry.ilvl, score = entry.score, pct = entry.pct, t = time(), gs = ns.MyGearScore and self:MyGearScore() or nil }
end

---------------------------------------------------------------------------
-- Contenu du guide, par onglet
---------------------------------------------------------------------------
local function groupBy(list, keyFn)
  local groups, order = {}, {}
  for _, x in ipairs(list) do
    local k, label = keyFn(x)
    if k then
      local g = groups[k]
      if not g then g = { label = label, items = {}, best = 0 }; groups[k] = g; order[#order + 1] = g end
      g.items[#g.items + 1] = x
      if x.gain > g.best then g.best = x.gain end
    end
  end
  table.sort(order, function(a, b) return a.best > b.best end)
  return order
end

function ns:GuideText(tab)
  local all = self:AllUpgrades()
  local lines = {}
  local function add(l) lines[#lines + 1] = l end
  local function itemLine(x, extra)
    add(string.format("    %s  %s%s", self:ItemLinkOrName(x.d.id), gainText(x), extra or ""))
  end

  if tab == "dungeon" or tab == "raid" then
    local want = tab == "raid" and 2 or 1
    local zones = groupBy(all, function(x)
      local t, z = ns.ParseSource(x.d.src)
      local zid = tonumber(z)
      if t == "d" and zid and ns.INSTANCES and ns.INSTANCES[zid] == want then
        return zid, ns.ZoneName(zid) or ("Zone " .. zid)
      end
    end)
    if #zones == 0 then add("|cffaaaaaaAucune amélioration dans les " .. (want == 2 and "raids" or "donjons") .. " ouverts.|r") end
    -- Contenu annoncé : améliorations disponibles à une date à venir
    local soon = {}
    for id in pairs(ns.DatedItems()) do
      local d = ns.DBItem(id)
      if d and d.date and not self:IsOpen(d) and self:CanWear(d) then
        local t, z = ns.ParseSource(d.src)
        local zid = tonumber(z)
        local isRaid = (t == "d" and zid and ns.INSTANCES and ns.INSTANCES[zid] == 2) or t == "r"
        if (want == 2) == (isRaid and true or false) then
          local diff, pct = self:UpgradeGain("wfo:" .. id)
          if diff and diff > 0.05 then soon[#soon + 1] = { d = d, gain = diff, pct = pct } end
        end
      end
    end
    if #soon > 0 then
      table.sort(soon, function(a, b) return a.gain > b.gain end)
      add(" ")
      add("|cffffd100Bientôt|r |cffaaaaaa(contenu annoncé)|r")
      for i = 1, math.min(8, #soon) do
        local x = soon[i]
        itemLine(x, string.format("  |cffaaaaaa%s — %s|r", ns.OpenDateText(x.d), self:SourceText(x.d)))
      end
    end
    for _, z in ipairs(zones) do
      add(string.format("|cffffd100%s|r  |cffaaaaaa%s|r", z.label, ns.N(#z.items, "amélioration", "améliorations")))
      local bosses = groupBy(z.items, function(x)
        local _, _, npc = ns.ParseSource(x.d.src)
        local n = tonumber(npc) or 0
        return n, ns.NpcName(n) or "Monstres de l'instance"
      end)
      for _, b in ipairs(bosses) do
        add("  |cffffffff" .. b.label .. "|r")
        for i = 1, math.min(3, #b.items) do itemLine(b.items[i]) end
      end
    end
  elseif tab == "quest" then
    local quests = groupBy(all, function(x)
      local t, z, q = ns.ParseSource(x.d.src)
      if t == "q" then
        local title = ns.QuestTitle and ns.QuestTitle(tonumber(q) or 0, nil)
        if title and title:find("^Quête n° ") then title = nil end
        local zn = ns.ZoneName(z)
        return q, (title or ("Quête n° " .. q)) .. (zn and (" |cffaaaaaa— " .. zn .. "|r") or "")
      end
    end)
    if #quests == 0 then add("|cffaaaaaaAucune quête ne donne d'amélioration à ton niveau.|r") end
    for i = 1, math.min(25, #quests) do
      local g = quests[i]
      add("|cffffd100" .. g.label .. "|r")
      for j = 1, math.min(2, #g.items) do itemLine(g.items[j]) end
    end
  elseif tab == "rep" then
    local reps = groupBy(all, function(x)
      local t, f = ns.ParseSource(x.d.src)
      if t == "r" then
        local _, name = factionStanding(tonumber(f) or 0)
        return f, name or ("Faction " .. f)
      end
    end)
    if #reps == 0 then add("|cffaaaaaaAucune récompense de réputation n'améliore ton équipement.|r") end
    for _, g in ipairs(reps) do
      local _, fid = ns.ParseSource(g.items[1].d.src)
      local standing, _, cur, max = factionStanding(tonumber(fid) or 0)
      local prog = ""
      if standing then
        prog = " |cffaaaaaa(" .. (REP_NAMES[standing] or standing) .. (cur and string.format(" %d / %d", cur, max) or "") .. ")|r"
      end
      add("|cffffd100" .. g.label .. "|r" .. prog)
      for j = 1, math.min(4, #g.items) do
        local x = g.items[j]
        local _, _, lvl = ns.ParseSource(x.d.src)
        local need = tonumber(lvl) or 0
        local ok = standing and standing >= need
        itemLine(x, "  " .. (ok and "|cff00ff00disponible|r" or ("|cffff8800il te faut " .. (REP_NAMES[need] or need) .. "|r")))
      end
    end
  elseif tab == "craft" then
    local mine = self:PlayerProfessions()
    local profs = groupBy(all, function(x)
      local t, pid = ns.ParseSource(x.d.src)
      if t == "c" then
        local id = tonumber(pid) or 0
        local m = mine[id]
        return id, (PROF_FR[id] or ("Métier " .. id)) ..
          (m and string.format(" |cff00ff00(ton métier : %d / %d)|r", m.rank or 0, m.max or 0) or " |cffaaaaaa(pas ton métier : à faire fabriquer ou à l'hôtel des ventes si lié quand équipé)|r")
      end
    end)
    -- tes métiers d'abord (« (ton métier », pas « (pas ton métier »)
    table.sort(profs, function(a, b)
      local ma, mb = a.label:find("(ton métier", 1, true) ~= nil, b.label:find("(ton métier", 1, true) ~= nil
      if ma ~= mb then return ma end
      return a.best > b.best
    end)
    if #profs == 0 then add("|cffaaaaaaAucun objet fabriqué n'améliore ton équipement.|r") end
    for _, g in ipairs(profs) do
      add("|cffffd100" .. g.label .. "|r")
      for j = 1, math.min(6, #g.items) do
        local x = g.items[j]
        local _, _, spell = ns.ParseSource(x.d.src)
        local known = knowsSpell(spell)
        local tag = known == true and "  |cff00ff00recette connue|r" or (known == false and "  |cffff8800recette à apprendre|r" or "")
        itemLine(x, tag)
      end
    end
  elseif tab == "progress" then
    local p = self:Progress()
    local profile = self:GetProfile()
    add("|cffffd100" .. profile.name .. "|r  niveau " .. (UnitLevel("player") or "?"))
    add(string.format("Score porté : |cffffffff%.0f|r  ·  meilleur possible en jeu : |cff00ff00%.0f|r", p.score, p.best))
    add(string.format("Avancement : |cffffffff%.0f %%|r du meilleur possible", p.pct))
    add(string.format("Emplacements déjà au meilleur objet disponible : %d / %d", p.slotsBest, p.slotsTotal))
    add(string.format("iLvl moyen : %.1f  ·  rien d'appliqué (enchantement, renfort, arcanum, lunette) : %d", p.ilvl, #self:MissingEnchants()))
    -- prochains objectifs : les plus gros gains, toutes sources confondues
    add(" ")
    add("|cffffd100Prochains objectifs|r")
    for i = 1, math.min(6, #all) do
      local x = all[i]
      itemLine(x, "  |cffaaaaaa" .. self:SourceText(x.d) .. "|r")
    end
    local h = self.db.history and self.db.history[self.charKey] or {}
    if #h > 0 then
      add(" ")
      add("|cffffd100Historique|r |cffaaaaaa(une ligne par jour)|r")
      for i = #h, math.max(1, #h - 14), -1 do
        local e = h[i]
        local prev = h[i - 1]
        local delta = prev and (e.score - prev.score) or 0
        add(string.format("  %s  niv. %s  iLvl %.1f  score %d%s  (%d %%)", e.d, e.lvl or "?", e.ilvl, e.score,
          delta ~= 0 and string.format(" |cff%s%+d|r", delta > 0 and "00ff00" or "ff4040", delta) or "", e.pct or 0))
      end
    end
  else -- vendeurs, JcJ, monde
    local other = groupBy(all, function(x)
      local t = ns.ParseSource(x.d.src)
      if t == "v" then return "v", "Vendeurs"
      elseif t == "p" then return "p", "PvP"
      elseif t == "d" then
        local _, z = ns.ParseSource(x.d.src)
        if not (ns.INSTANCES and ns.INSTANCES[tonumber(z) or 0]) then return "w", "Butin en monde extérieur" end
      end
    end)
    if #other == 0 then add("|cffaaaaaaRien d'autre à signaler.|r") end
    for _, g in ipairs(other) do
      add("|cffffd100" .. g.label .. "|r")
      for j = 1, math.min(8, #g.items) do
        local x = g.items[j]
        itemLine(x, "  |cffaaaaaa" .. self:SourceText(x.d) .. "|r")
      end
    end
  end
  return table.concat(lines, "\n")
end

---------------------------------------------------------------------------
-- Fenêtre du guide
---------------------------------------------------------------------------
local TABS = { { "progress", "Progression", 86 }, { "dungeon", "Donjons", 76 }, { "raid", "Raids", 54 }, { "quest", "Quêtes", 62 },
  { "rep", "Réputations", 90 }, { "craft", "Métiers", 86 }, { "other", "Autres", 54 } } -- (largeurs : 532 en tout avec les écarts, la fenêtre moins ses marges)
local guide

-- Texte de l'onglet affiché ; note s'il manquait un nom d'objet, et l'état de l'équipement pour lequel il est fait
local function fillGuide()
  ns._unloadedName = nil
  local ok, str = pcall(ns.GuideText, ns, guide.current)
  guide.missing = ns._unloadedName == true
  guide.valGen, guide.gen = ns.valGen, ns.gen
  guide.text:SetText(ok and str or ("|cffff4040Erreur :|r " .. tostring(str)))
  guide.content:SetHeight(guide.text:GetStringHeight() + 10)
end

function ns:ShowGuide(tab)
  if not guide then
    local f = CreateFrame("Frame", "WFOGuideFrame", UIParent, "BasicFrameTemplateWithInset")
    f:SetSize(560, 560)
    f:SetPoint("CENTER", 40, 0)
    f:SetFrameStrata("HIGH")
    f:SetToplevel(true) -- au-dessus de la fenêtre principale (même couche) quand on clique dessus
    f:SetMovable(true); f:EnableMouse(true); f:RegisterForDrag("LeftButton"); f:SetClampedToScreen(true)
    f:SetScript("OnDragStart", f.StartMoving); f:SetScript("OnDragStop", f.StopMovingOrSizing)
    tinsert(UISpecialFrames, "WFOGuideFrame")
    local t = ns.TrFS(f.TitleText or f:CreateFontString(nil, "OVERLAY", "GameFontHighlight"))
    if not f.TitleText then t:SetPoint("TOP", 0, -5) end
    t:SetText("Guide des améliorations — quêtes, donjons, butin, récompenses")
    if ns.Theme and ns.Theme.window then ns.Theme.window(f, t) end -- (style Battle.net)
    local prev
    f.tabs = {}
    for _, def in ipairs(TABS) do
      local b = ns.TrFS(CreateFrame("Button", nil, f, "UIPanelButtonTemplate"))
      b:SetSize(def[3], 22)
      if prev then b:SetPoint("LEFT", prev, "RIGHT", 4, 0) else b:SetPoint("TOPLEFT", 14, -30) end
      b:SetText(def[2])
      if ns.Theme and ns.Theme.tab then ns.Theme.tab(b) end
      b:SetScript("OnClick", function() ns:ShowGuide(def[1]) end)
      f.tabs[def[1]] = b
      prev = b
    end
    local sf = CreateFrame("ScrollFrame", nil, f, "UIPanelScrollFrameTemplate")
    sf:SetPoint("TOPLEFT", 14, -60)
    sf:SetPoint("BOTTOMRIGHT", -34, 14)
    if ns.Theme and ns.Theme.scroll then ns.Theme.scroll(sf) end
    local content = CreateFrame("Frame", nil, sf)
    content:SetSize(500, 10)
    sf:SetScrollChild(content)
    local text = ns.TrFS(content:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"))
    text:SetPoint("TOPLEFT", 2, -2)
    text:SetWidth(496)
    text:SetJustifyH("LEFT"); text:SetJustifyV("TOP")
    text:SetSpacing(3)
    f.text, f.content = text, content
    guide = f
  end
  guide.current = tab or guide.current or "progress"
  for k, b in pairs(guide.tabs) do
    if rawget(b, "SetOpen") then b:SetOpen(k == guide.current) end
  end
  fillGuide()
  guide:Show()
  guide:Raise()
end

-- Événements du jeu (équipement, sacs, noms d'objets reçus…) : refait seulement si le texte peut changer, et sans
-- repasser devant les autres fenêtres
local namesPending = false
function ns:RefreshGuide()
  if not (guide and guide:IsShown()) then return end
  -- Objet ramassé : seules les réputations (objets rendus) et les recettes apprises peuvent bouger
  local bags = guide.gen ~= self.gen and (guide.current == "rep" or guide.current == "craft")
  if bags or guide.valGen ~= self.valGen then fillGuide() return end
  -- Noms d'objets qui manquaient : ils arrivent par rafales, un seul passage pour toutes
  if not guide.missing or namesPending then return end
  namesPending = true
  C_Timer.After(0.8, function()
    namesPending = false
    if guide:IsShown() and guide.missing then fillGuide() end
  end)
end

function ns:IsGuideShown() return guide ~= nil and guide:IsShown() end

---------------------------------------------------------------------------
-- Infobulle des PNJ : leur butin utile pour toi
---------------------------------------------------------------------------
local function npcIdFromGUID(guid)
  if not ns.isStr(guid) then return nil end
  local kind, _, _, _, _, id = strsplit("-", guid)
  if kind == "Creature" or kind == "Vehicle" then return tonumber(id) end
  return nil
end

-- Appelée par le jeu dans un appel sécurisé : en combat, l'unité (ou son GUID) peut être une valeur secrète,
-- que le code d'un addon ne doit jamais passer à UnitGUID (erreur « Secret values are only allowed during
-- untainted execution »). Le GUID des données de l'infobulle sert d'abord, s'il est lisible ; sinon l'unité,
-- seulement si elle n'est pas secrète ; sinon rien.
-- Butin que tous les monstres d'un donjon ou d'un raid peuvent faire tomber (source « d:zone:0 » : aucun monstre précis) :
-- [zone] = "objet,objet…", dressé une fois (23/12/2026 : le butin utile aussi sur les monstres ordinaires d'un donjon)
local zoneLoot
local function lootOfZone(zid)
  if not zoneLoot then
    local t = {}
    for id, raw in pairs(ns.ITEMS_DB or {}) do
      local z = type(raw) == "string" and raw:match("|d:(%d+):0:%d+$")
      if z then z = tonumber(z); t[z] = t[z] and (t[z] .. "," .. id) or tostring(id) end
    end
    zoneLoot = t
  end
  return zid and zoneLoot[zid] or nil
end
ns._ZoneLoot = lootOfZone -- (tests)
local function OnTooltipUnit(tooltip, data)
  if not ns.opts or not ns.opts.npcLoot or not ns.NPC_LOOT then return end
  local guid = type(data) == "table" and data.guid
  local unit
  if tooltip and tooltip.GetUnit then local ok, _, u = pcall(tooltip.GetUnit, tooltip); if ok then unit = u end end
  if not ns.isStr(guid) then guid = ns.SafeGUID(unit) end
  local id = npcIdFromGUID(guid)
  if not id then return end
  local loot = ns.NPC_LOOT[id]
  -- Monstre sans butin à lui, dans un donjon ou un raid : ce que tous les monstres de l'endroit peuvent faire tomber
  local shared = false
  -- (pas sur un PNJ ami, quand le jeu laisse le savoir ; dehors, ce butin « de zone » n'est pas montré : rien ne dit quels
  -- monstres le portent)
  local friend = false
  if not loot and ns.isStr(unit) and not (issecretvalue and issecretvalue(unit)) and UnitCanAttack then
    local okA, can = pcall(UnitCanAttack, "player", unit)
    friend = okA and not (issecretvalue and issecretvalue(can)) and can == false
  end
  if not loot and not friend and ns.HereInstance then
    local ok, zid = pcall(ns.HereInstance)
    loot = ok and lootOfZone(zid) or nil
    shared = loot ~= nil
  end
  if not loot then return end
  local ups = ns:UpgradesAmong(loot, 3)
  if #ups == 0 then return end
  ns.TrAdd(tooltip, shared and "|cff33ccffButin des monstres d'ici, utile pour toi :|r" or "|cff33ccffButin utile pour toi :|r")
  for _, x in ipairs(ups) do
    -- La chance qu'il tombe, quand elle est connue (monstre précis seulement)
    local p, est
    if not shared and ns.DropChance then local _; p, _, est = ns.DropChance(id, x.d.id) end
    local chance = p and ("  |cffb0b0b0" .. ns.ChanceText(p) .. (est == "classic" and " (Classic)" or "") .. "|r") or ""
    ns.TrAdd(tooltip, "  " .. ns:ItemLinkOrName(x.d.id) .. "  " .. gainText(x) .. chance)
  end
end

function ns:InitGuide()
  if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType and Enum.TooltipDataType.Unit then
    -- Jamais d'erreur dans l'infobulle du jeu : un imprévu est seulement noté dans le journal de l'addon (/wfo erreurs)
    TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Unit, function(tooltip, data)
      local ok, err = pcall(OnTooltipUnit, tooltip, data)
      if not ok and ns.LogError then pcall(ns.LogError, ns, err) end
    end)
  elseif GameTooltip then
    GameTooltip:HookScript("OnTooltipSetUnit", OnTooltipUnit)
  end
end

---------------------------------------------------------------------------
-- /wfo donjon sans la fenêtre du donjon (partie Mon personnage coupée) : améliorations boss par boss, dans la
-- discussion, sur demande seulement. Plus rien d'automatique en entrant (demandé le 10/12/2026 : la discussion était
-- envahie ; la fenêtre du donjon, ouverte en entrant, montre les mêmes boss et leur butin).
---------------------------------------------------------------------------
function ns:InstanceSummary()
  if not ns.INSTANCES then return end
  local zone = GetRealZoneText and GetRealZoneText() or ""
  local zid = ns.InstanceByMap and ns.InstanceByMap()
  for id in pairs(zid and {} or ns.INSTANCES) do
    if ns.RawZoneName(id) == zone then zid = id; break end
  end
  if not zid then ns.Print("Tu n'es pas dans un donjon connu de la base.") return end
  local found = {}
  for _, x in ipairs(self:AllUpgrades()) do
    local t, z, npc = ns.ParseSource(x.d.src)
    if t == "d" and tonumber(z) == zid then
      local n = tonumber(npc) or 0
      if not found[n] then found[n] = x; found[#found + 1] = n end
    end
  end
  if #found == 0 then
    ns.Print(zone .. " : aucune amélioration pour toi ici.")
    return
  end
  ns.Print(string.format("%s : %d boss %s une amélioration pour toi", zone, #found, #found > 1 and "ont" or "a"))
  for i = 1, math.min(8, #found) do
    local n = found[i]
    local x = found[n]
    ns.Print(string.format("  %s : %s %s", ns.NpcName(n) or "Monstres", self:ItemLinkOrName(x.d.id), gainText(x)))
  end
end

---------------------------------------------------------------------------
-- Quête proposée : les récompenses (au choix et fixes) qui t'améliorent
---------------------------------------------------------------------------
function ns:CheckQuestOffer()
  if not self:Opt("questReward") then return end
  local found = {}
  for _, kind in ipairs({ "choice", "reward" }) do
    local n = (kind == "choice" and GetNumQuestChoices and GetNumQuestChoices()) or (kind == "reward" and GetNumQuestRewards and GetNumQuestRewards()) or 0
    for i = 1, n do
      local link = GetQuestItemLink and GetQuestItemLink(kind, i)
      -- Récompense inutilisable (classe, arme, niveau) : jamais annoncée comme amélioration
      local usable = true
      if GetQuestItemInfo then
        local ok, _, _, _, _, u = pcall(GetQuestItemInfo, kind, i)
        if ok and u == false then usable = false end
      end
      local id = usable and ns.isStr(link) and ns.GetItemID(link)
      local d = id and ns.DBItem(id)
      if d and not self:CanWear(d) then usable = false end
      if usable and ns.isStr(link) then
        local diff, pct = self:UpgradeGain(link)
        if diff and diff > 0.05 then found[#found + 1] = string.format("%s |cff00ff00+%.1f (+%.0f %%)|r", link, diff, pct) end
      end
    end
  end
  if #found > 0 and ns:ConfortOn("questRewardSay") then ns.Notice("|cffffd100Cette quête donne une amélioration :|r " .. table.concat(found, ", ")) end
end
