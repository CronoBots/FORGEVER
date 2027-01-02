local _, ns = ...

-- Le guide de métier à l'écran (plan : PlanMetier.lua) : une petite fenêtre dit quoi faire maintenant, avec ce qu'il te faut et
-- un bouton pour le faire. Elle avance toute seule avec ta compétence.
--   * le plan suivi est gardé tel quel : les composants achetés servent, même si les prix bougent ; « Refaire » le recalcule ;
--   * rien ne se fabrique, ne s'achète ni ne s'apprend sans un clic de ta part.
local W, PAD, TOP, ROW, MAX = 320, 11, 92, 20, 8
local HOW = { ah = "HV", vendor = "marchand", gather = "à récolter", made = "à fabriquer", craft = "à fabriquer" }
local RANK = { Apprentice = { "Apprenti", "Apprentice" }, Journeyman = { "Compagnon", "Journeyman" }, Expert = { "Expert", "Expert" }, Artisan = { "Artisan", "Artisan" } }
local STATION = { anvil = { "près d'une enclume", "next to an anvil" }, forge = { "près d'une forge", "next to a forge" }, fire = { "près d'un feu", "next to a fire" },
  rare = { "à un atelier particulier", "at a special workstation" } }
local BOOK = "Interface\\Icons\\INV_Misc_Book_11"
local win

local function num(v) return ns.isNum(v) and v or nil end
local function ask(f, ...)
  if type(f) ~= "function" then return nil end
  local ok, a, b, c = pcall(f, ...)
  if ok then return a, b, c end
end
local function L(t) return ns.FrEn(t[1], t[2]) end
local function saved()
  local p = ns.ConfortChar().planGuide
  return type(p) == "table" and num(p.line) and type(p.steps) == "table" and p or nil
end
ns.PlanFollowed = saved
local function skill(line)
  for _, p in ipairs(ns:MyProfessions()) do if p.skillLine == line then return p.rank, p.max end end
  return 0, 0
end
local function itemIcon(id) return ask((C_Item and C_Item.GetItemIconByID) or GetItemIcon, id) or "Interface\\Icons\\INV_Misc_QuestionMark" end
local function mapName(map)
  local i = ask(C_Map and C_Map.GetMapInfo, map)
  return type(i) == "table" and ns.isStr(i.name) and i.name or "?"
end
local function levelsOf(map)
  local lo, hi
  if ns.ZoneLevels then lo, hi = ns.ZoneLevels(map) end
  return lo and ns.FrEn("niveaux " .. lo .. " à " .. hi, "levels " .. lo .. " to " .. hi) or nil
end
local function place(t) return t.name .. " · " .. mapName(t.map) end
-- Le marchand ouvert le vend : acheter ce qui manque, d'un clic (ConfortBase.lua)
local function buyButton(id, n)
  if not (ns.MerchantSlot and ns.MerchantSlot(id)) or n < 1 then return nil end
  return { ns.FrEn("Acheter " .. n .. " au marchand", "Buy " .. n .. " from the merchant"), function() ns.MerchantBuy(id, n) end }
end
-- (place : le lieu, pour l'objectif du bloc à l'écran — ButsSortes.lua)
local function guide(t) return { "M'y emmener", function() ns.GoTo(t.map, t.x, t.y, t.name, true) end, place = { map = t.map, x = t.x, y = t.y, label = t.name } } end
-- (le plan suivi est aussi un objectif ; again : l'étape a changé sans que le plan change, l'objectif est relu)
local function goalSync(again)
  local G = ns.Goals
  if not G then return end
  if G.sync then pcall(G.sync) end
  if again and G.refresh then pcall(G.refresh) end
end
-- PNJ qui n'apprennent leurs recettes qu'après leurs quêtes (potions décolorées : l'Enfant bizarre, l'apothicaire Renferrel ;
-- ProfessionFees.lua de OneForAll et Wowhead Forever) : leurs quêtes, dans l'ordre
local TEACHER_QUESTS = { [249713] = { 92109, 92110 }, [1937] = { 428, 429, 430, 91920 } }
-- Les quêtes de ce PNJ que ce personnage n'a pas encore faites, par leur nom ; nil : aucune
local function questsFirst(t)
  local done = C_QuestLog and C_QuestLog.IsQuestFlaggedCompleted
  local left = {}
  for _, q in ipairs(TEACHER_QUESTS[tonumber(t.id) or 0] or {}) do
    if not (done and ask(done, q)) then left[#left + 1] = ns.QuestTitle and ns.QuestTitle(q) or tostring(q) end
  end
  return #left > 0 and table.concat(left, ", ") or nil
end

---------------------------------------------------------------------------
-- Fabriquer : ta fenêtre de métier s'ouvre au premier clic, la fabrication part au suivant
---------------------------------------------------------------------------
local function windowOpen(line)
  local T = C_TradeSkillUI
  if not (T and ask(T.IsTradeSkillReady)) then return false end
  local i = ask(T.GetBaseProfessionInfo)
  return type(i) == "table" and i.professionID == line
end
ns.TradeSkillOpenFor = windowOpen -- (liste de courses, HubMetiers.lua)
-- « Fabriquer n » s'arrête à la fin de l'étape : dès que ta compétence atteint stopAt, la suite de la série est annulée
-- (C_TradeSkillUI.StopRecipeRepeat, comme le bouton Annuler de la fenêtre du jeu) ; rien d'autre n'est lancé
local watch, series = CreateFrame("Frame"), nil -- (series : { line, stop } de la série en cours)
watch:SetScript("OnEvent", function(self, event)
  local w = series
  if not w or event == "TRADE_SKILL_CLOSE" then series = nil; self:UnregisterAllEvents(); return end
  local rank = 0
  for _, p in ipairs(ns:MyProfessions()) do if p.skillLine == w.line then rank = p.rank end end
  if rank >= w.stop then
    series = nil; self:UnregisterAllEvents()
    local left = num(ask(C_TradeSkillUI and C_TradeSkillUI.GetRemainingRecasts)) or 1
    if left > 0 then
      ask(C_TradeSkillUI and C_TradeSkillUI.StopRecipeRepeat)
      ns.Notice("Étape finie : fabrication arrêtée.")
    end
  end
end)
local function craftUntil(e, n, stopAt)
  ask(C_TradeSkillUI.CraftRecipe, e.spell, n)
  if stopAt and n > 1 then
    series = { line = e.line, stop = stopAt }
    pcall(watch.RegisterEvent, watch, "SKILL_LINES_CHANGED"); pcall(watch.RegisterEvent, watch, "TRADE_SKILL_CLOSE")
  end
end
ns._PlanCraftWatch = watch -- (tests)
local function craftButton(e, n, stopAt)
  if not windowOpen(e.line) then
    return { ns.FrEn("Ouvrir " .. ns.RecipeLineLabel(e.line), "Open " .. ns.RecipeLineLabel(e.line)), function()
      if InCombatLockdown and InCombatLockdown() then return end
      ask(C_TradeSkillUI and C_TradeSkillUI.OpenTradeSkill, e.line)
    end }
  end
  if not e.item then return { "Montrer la recette", function() ask(C_TradeSkillUI.OpenRecipe, e.spell) end, "Choisis ensuite la pièce à enchanter : une des tiennes suffit, autant de fois qu'il faut." } end
  return { ns.FrEn("Fabriquer " .. n, "Craft " .. n), function() craftUntil(e, n, stopAt) end, stopAt and n > 1 and "S'arrête tout seul à la fin de l'étape." or nil }
end

---------------------------------------------------------------------------
-- Ce qu'il y a à faire maintenant
---------------------------------------------------------------------------
-- Ce que tu as, mais à la banque : le dire, et y guider (a : l'action à compléter)
local function atBank(a, id, text)
  if id and ns:OwnedCount(id, true) > 0 then return nil end
  a.sub = text
  local b = ns.NearestService and ns.NearestService("banque")
  if b then a.button = guide({ map = b.map, x = b.x, y = b.y, name = ns.Tr("Banque") }) end
  return a
end
-- { icon, title, sub, mats = { { id, need, have, src } }, button = { texte, action, aide }, done }
local function rankAction(line, r)
  local n, lvl = RANK[r.rank] or { r.rank, r.rank }, num(ask(UnitLevel, "player")) or 1
  if (r.level or 0) > lvl then
    return { icon = "Interface\\Icons\\INV_Misc_PocketWatch_01", title = ns.FrEn("Rang " .. n[1] .. " au niveau " .. r.level, n[2] .. " rank at level " .. r.level), sub = "Ton personnage est encore trop bas pour l'apprendre." }
  end
  local a = { icon = BOOK, title = r.rank == "Apprentice" and ns.FrEn("Apprends le métier : " .. ns.RecipeLineLabel(line), "Learn " .. ns.RecipeLineLabel(line)) or ns.FrEn("Apprends le rang " .. n[1], "Learn the " .. n[2] .. " rank") }
  if r.book and ns:OwnedCount(r.book) > 0 then if atBank(a, r.book, "Le livre est à la banque : prends-le.") then return a end a.sub = "Le livre est dans tes sacs : lis-le."; return a end
  local t = ns:RankTeacher(line, r.cap)
  if t then a.sub = (r.quest and ns.Tr("Quête de") .. " " or "") .. place(t); a.button = guide(t) else a.sub = "Chez le maître du métier" end
  if r.book then a.sub = ns.FrEn("Livre « ", "Book \"") .. ns.CraftItemName(r.book) .. ns.FrEn(" » · ", "\" · ") .. a.sub end
  return a
end
-- Composants d'une recette pour n fabrications ; made : celui que ton métier fabrique et qui manque encore, avec ses matières
local function materials(p, e, n)
  local mats, all, made = {}, true, nil
  for i = 1, #e.reag, 2 do
    local id = e.reag[i]
    local m = { id = id, need = e.reag[i + 1] * n, have = ns:OwnedCount(id), src = p.src[id] }
    if m.have < m.need then
      all = false
      local r = m.src == "made" and p.makes[id] and ns:RecipeBySpell(p.makes[id])
      if r and not made and ns:RecipeCraftable(r, true) > 0 then made = { e = r, n = math.ceil((m.need - m.have) / math.max(1, r.made)) } end
    end
    mats[#mats + 1] = m
  end
  return mats, all, made
end
local function bankHas(mats)
  for _, m in ipairs(mats) do if ns:OwnedCount(m.id, true) < m.need then return true end end
end
local function craftAction(p, st, rank)
  local e = ns:RecipeBySpell(st.spell)
  if not e then return nil end
  local name = ns:RecipeTitle(e)
  if not ns:RecipeKnown(e) then
    local a = { icon = ns:RecipeIcon(e), title = ns.FrEn("Apprends : ", "Learn: ") .. name }
    local book = e.r and e.r.teach
    if book and ns:OwnedCount(book) > 0 then if atBank(a, book, "Elle est à la banque : prends-la.") then return a end a.sub = "Elle est dans tes sacs : lis-la."; return a end
    local t = ns:RecipeTeacher(e, st.how)
    if t then
      a.sub, a.button = place(t), guide(t)
      local q = questsFirst(t)
      if q then a.sub = a.sub .. " · " .. ns.FrEn("après ses quêtes : ", "after their quests: ") .. q end
    elseif st.how == "ah" and book then
      a.sub = "À acheter à l'hôtel des ventes"
      a.button = { "Chercher à l'HV", function() ns:SearchAH(book) end }
    else a.sub = "Chez le maître du métier" end
    return a
  end
  local n = 1
  if not st.tool then
    -- Ce qui reste de l'étape : en moyenne, plus sa part de la marge « 9 fois sur 10 » du plan
    local avg, v = ns.SkillUpCrafts(e, math.max(rank, st.from), st.to)
    local _, full = ns.SkillUpCrafts(e, st.from, st.to)
    n = math.max(1, math.ceil(avg + (st.extra or 0) * (full > 0 and v / full or 0) - 0.001))
  end
  local mats, all, made = materials(p, e, n)
  local ready = math.min(n, ns:RecipeCraftable(e, true))
  local a = { icon = ns:RecipeIcon(e), title = n .. " × " .. name, mats = mats }
  local where = STATION[ns.RecipeNeeds(e.spell)]
  a.sub = (st.tool and ns.Tr("L'outil de la suite") or ns.FrEn("jusqu'à " .. st.to, "up to " .. st.to)) .. (where and " · " .. L(where) or "")
  -- Chance qu'une fabrication fasse monter ta compétence, maintenant
  local ch = not st.tool and ns.SkillUpChance(e, rank) or 1
  if ch > 0 and ch < 0.995 then a.sub = a.sub .. " · " .. ns.FrEn(math.floor(ch * 100 + 0.5) .. " % de chance", math.floor(ch * 100 + 0.5) .. "% chance") end
  if made and ready < 1 then
    local can = math.min(made.n, ns:RecipeCraftable(made.e, true))
    a.sub = ns.FrEn("D'abord : ", "First: ") .. made.n .. " × " .. ns:RecipeTitle(made.e)
    a.button = craftButton(made.e, can)
  elseif ready >= 1 then a.button = craftButton(e, ready, not st.tool and st.to or nil)
  elseif all and bankHas(mats) then atBank(a, nil, "Des matières sont à la banque : prends-les."); a.bank = true
  else
    -- Rien à fabriquer encore : le premier composant qui manque
    for _, m in ipairs(mats) do
      if m.have < m.need and not a.button then
        local shop = m.src ~= "gather" and buyButton(m.id, m.need - m.have)
        if shop then a.button = shop
        elseif m.src == "gather" and ns.GatherShow and ns.GatherFind(m.id) then a.button = { "Voir où le récolter", function() ns.GatherShow(nil, m.id) end }
        elseif m.src ~= "gather" and m.src ~= "vendor" and ns:IsAHOpen() then a.button = { "Chercher à l'HV", function() ns:SearchAH(m.id) end } end
      end
    end
  end
  a.short = not all
  return a
end
local function gatherAction(st)
  local z = st.zones[1].map
  if st.beast then
    local b = st.beast
    return { icon = "Interface\\Icons\\INV_Misc_Pelt_Wolf_01", title = ns.FrEn("Dépèce : ", "Skin: ") .. b.name, sub = mapName(z) .. " · " .. ns.FrEn("niveaux " .. b.lo .. " à " .. b.hi, "levels " .. b.lo .. " to " .. b.hi),
      button = guide({ map = b.map, x = b.x, y = b.y, name = b.name }) }
  end
  if st.water then
    local names = {}
    for i, v in ipairs(st.zones) do names[i] = mapName(v.map) end
    return { icon = "Interface\\Icons\\Trade_Fishing", title = ns.FrEn("Pêche jusqu'à " .. st.to, "Fish up to " .. st.to), sub = table.concat(names, ", "),
      button = { ns.FishHolding() and "Ranger ma canne" or "Sortir ma canne", function() ns:FishToggle() end } }
  end
  local names = {}
  for i, k in ipairs(st.nodes) do names[i] = ns.FrEn(ns.NODES[k][5], ns.NODES[k][4]) end
  local lv = levelsOf(z)
  return { icon = itemIcon(ns.NODES[st.nodes[1]][3]), title = table.concat(names, ", "), sub = mapName(z) .. (lv and " · " .. lv or "") .. " · " .. ns.FrEn("jusqu'à " .. st.to, "up to " .. st.to),
    button = { "Voir la carte", function() ns.GatherShow(z, nil, st.nodes) end } }
end
-- L'étape en cours : action, et la suivante en une ligne
local function current()
  local p = saved()
  if not p then return nil end
  local rank, max = skill(p.line)
  if rank >= p.to then return { icon = ns.RecipeLineIcon(p.line), title = "Objectif atteint, bravo !", sub = ns.FrEn(ns.RecipeLineLabel(p.line) .. " à " .. rank, ns.RecipeLineLabel(p.line) .. " at " .. rank), done = true }, p, rank, max end
  local act, nextOne, left, at = nil, nil, 0, nil
  for i, st in ipairs(p.steps) do
    local todo
    if st.kind == "rank" then todo = max < st.cap
    elseif st.kind == "tool" then todo = not ns.HasTool(st.id)
    elseif st.tool then local e = ns:RecipeBySpell(st.spell); todo = e and not ns.HasTool(e.item)
    else todo = rank < st.to end
    if todo and type(p.skip) == "table" and p.skip[i] then todo = false end -- (passée à la main)
    if todo and not act and st.kind == "rank" and rank < st.at then break end -- (rien à fabriquer d'ici là : la récolte)
    if todo then
      local part = st.kind == "craft" and not st.tool and st.to > st.from and (st.to - math.max(rank, st.from)) / (st.to - st.from) or 1
      left = left + (st.cost or 0) * part + (st.kind == "craft" and st.learn and st.learn > 0 and not ns:RecipeKnown(ns:RecipeBySpell(st.spell) or {}) and st.learn or 0)
      if not act then
        if st.kind == "rank" then act = rankAction(p.line, st)
        elseif st.kind == "tool" then
          act = { icon = itemIcon(st.id), title = ns.FrEn("Il te faut : ", "You need: ") .. ns.CraftItemName(st.id), mats = { { id = st.id, need = 1, have = 0, src = st.how or "ah" } } }
          act.sub = st.how == "vendor" and "Chez un marchand de fournitures" or "À acheter à l'hôtel des ventes"
          act.button = buyButton(st.id, 1) or (st.how ~= "vendor" and { "Chercher à l'HV", function() ns:SearchAH(st.id) end } or nil)
        else act = craftAction(p, st, rank) end
        if act and st.kind ~= "rank" then at = i end
      elseif not nextOne then
        if st.kind == "rank" then
          local n = RANK[st.rank] or { st.rank, st.rank }
          nextOne = (rank >= st.from and ns.FrEn("Tu peux déjà apprendre le rang ", "You can already learn the rank: ") or ns.FrEn("Ensuite : rang ", "Next: rank ")) .. L(n)
        elseif st.spell then local e = ns:RecipeBySpell(st.spell); nextOne = e and ns.FrEn("Ensuite : ", "Next: ") .. ns:RecipeTitle(e) end
      end
    end
  end
  if not act then -- (récolte : le bon endroit du moment)
    local g = ns:GatherPlan(p.line, rank, max, p.to)
    for _, st in ipairs(g.steps) do
      if not act then act = st.kind == "rank" and rankAction(p.line, st) or gatherAction(st)
      elseif not nextOne then nextOne = ns.FrEn("Ensuite : ", "Next: ") .. (st.kind == "rank" and ns.FrEn("rang ", "rank ") .. L(RANK[st.rank]) or gatherAction(st).title) end
    end
    nextOne = nextOne or ns.GatherReach(p.line, rank) -- (dépecer jusqu'au niveau N, l'herbe ou le filon le plus haut)
  end
  act = act or { icon = ns.RecipeLineIcon(p.line), title = "Il manque des prix pour continuer", sub = "Lis-les à l'hôtel des ventes, puis refais le plan." }
  act.next, act.left, act.step = nextOne, left, at
  return act, p, rank, max
end
ns._PlanNow = current -- (tests)

---------------------------------------------------------------------------
-- La fenêtre
---------------------------------------------------------------------------
local paint
local function textButton(parent, w)
  local b = CreateFrame("Button", nil, parent)
  b:SetSize(w, 24); b.act = false
  b.box = ns.Theme.box(b, "BACKGROUND", 5)
  b.text = ns.ConfortText(b, "medium", 13); b.text:SetPoint("CENTER"); b.text:SetJustifyH("CENTER")
  function b:Draw(main)
    local s, a = ns.Theme.skin(), ns.Theme.accent()
    self.box:SetColors(self.hover and s.hover or s.row or s.bg, (self.hover or main) and a or s.border)
    local c = main and a or s.text
    self.text:SetTextColor(c[1], c[2], c[3])
  end
  b.hover = false
  b:SetScript("OnEnter", function(self)
    self.hover = true; self:Draw(self.main)
    if self.tip then GameTooltip:SetOwner(self, "ANCHOR_BOTTOM"); ns.TrAdd(GameTooltip, self.tip, 1, 1, 1, true); GameTooltip:Show() end
  end)
  b:SetScript("OnLeave", function(self) self.hover = false; self:Draw(self.main); GameTooltip:Hide() end)
  b:SetScript("OnClick", function(self) if self.act then self.act(); C_Timer.After(0.3, function() paint() end) end end)
  b.main, b.tip = false, false
  return b
end
local function row(i)
  local r = win.rows[i]
  if r then return r end
  r = CreateFrame("Button", nil, win)
  r:SetHeight(ROW); r:SetPoint("TOPLEFT", PAD, -TOP - (i - 1) * ROW); r:SetPoint("TOPRIGHT", -PAD, -TOP - (i - 1) * ROW)
  r.icon = r:CreateTexture(nil, "ARTWORK"); r.icon:SetSize(16, 16); r.icon:SetPoint("LEFT"); r.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  r.count = ns.ConfortText(r, "medium", 12); r.count:SetPoint("RIGHT"); r.count:SetJustifyH("RIGHT")
  r.how = ns.ConfortText(r, "regular", 11); r.how:SetPoint("RIGHT", r.count, "LEFT", -8, 0); r.how:SetJustifyH("RIGHT")
  r.name = ns.ConfortText(r, "regular", 12); r.name:SetPoint("LEFT", r.icon, "RIGHT", 7, 0); r.name:SetPoint("RIGHT", r.how, "LEFT", -6, 0); r.name:SetJustifyH("LEFT"); r.name:SetWordWrap(false)
  r.m = false
  r:SetScript("OnEnter", function(self)
    if not self.m then return end
    GameTooltip:SetOwner(self, "ANCHOR_LEFT"); pcall(GameTooltip.SetHyperlink, GameTooltip, "item:" .. self.m.id)
    local p = saved()
    local u = p and p.unit[self.m.id]
    if u and u > 0 then ns.TrAdd(GameTooltip, ns.FrEn("À l'unité : ", "Each: ") .. ns.MoneyText(u), 0.8, 0.8, 0.85) end
    local short = self.m.need - self.m.have
    local _, others = ns:PlanOwned(self.m.id)
    if short > 0 and others > 0 then ns.TrAdd(GameTooltip, ns.FrEn("Sur tes autres personnages : " .. others, "On your other characters: " .. others), 0.6, 0.85, 1) end
    local where = ns.ReagentWhere and ns.ReagentWhere(self.m.id, 3)
    for _, l in ipairs(where or {}) do GameTooltip:AddDoubleLine(l[1], l[2], 1, 0.82, 0, 1, 1, 1) end
    if short > 0 and self.m.src ~= "gather" and ns.MerchantSlot and ns.MerchantSlot(self.m.id) then ns.TrAdd(GameTooltip, ns.FrEn("Clic : acheter les " .. short .. " qui manquent", "Click: buy the " .. short .. " missing"), 1, 0.82, 0)
    elseif self.m.src == "gather" and ns.GatherFind and ns.GatherFind(self.m.id) then ns.TrAdd(GameTooltip, "Clic : voir où le récolter", 1, 0.82, 0)
    elseif ns:IsAHOpen() then ns.TrAdd(GameTooltip, "Clic : le chercher à l'hôtel des ventes", 1, 0.82, 0)
    elseif where and where[1].way then ns.TrAdd(GameTooltip, "Clic : repère sur la carte", 1, 0.82, 0) end
    GameTooltip:Show()
  end)
  r:SetScript("OnLeave", function() GameTooltip:Hide() end)
  r:SetScript("OnClick", function(self)
    if not self.m then return end
    local short = self.m.need - self.m.have
    if short > 0 and self.m.src ~= "gather" and ns.MerchantSlot and ns.MerchantSlot(self.m.id) then ns.MerchantBuy(self.m.id, short); C_Timer.After(0.6, function() paint() end)
    elseif self.m.src == "gather" and ns.GatherFind and ns.GatherFind(self.m.id) then ns.GatherShow(nil, self.m.id) elseif ns:IsAHOpen() then ns:SearchAH(self.m.id)
    elseif ns.ReagentGo then ns.ReagentGo(self.m.id) end
  end)
  win.rows[i] = r
  return r
end
local function build()
  local w = ns.ConfortWindow("metier", W, 120, 0, function() ns:PlanGuideStop() end, { "RIGHT", -60, 40 })
  local fs = ns.ConfortText
  w.title:SetText(" ")
  local function bar(layer, width)
    local t = w:CreateTexture(nil, layer)
    t:SetTexture("Interface\\Buttons\\WHITE8x8"); t:SetPoint("TOPLEFT", PAD, -31); t:SetSize(width, 3)
    return t
  end
  bar("BORDER", W - 2 * PAD):SetVertexColor(1, 1, 1, 0.1)
  w.bar = bar("ARTWORK", 1)
  w.icon = w:CreateTexture(nil, "ARTWORK"); w.icon:SetSize(36, 36); w.icon:SetPoint("TOPLEFT", PAD, -45); w.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  w.what = fs(w, "bold", 14); w.what:SetPoint("TOPLEFT", w.icon, "TOPRIGHT", 9, -2); w.what:SetPoint("RIGHT", w, "RIGHT", -PAD, 0); w.what:SetJustifyH("LEFT"); w.what:SetWordWrap(false)
  w.sub = fs(w, "regular", 12); w.sub:SetPoint("BOTTOMLEFT", w.icon, "BOTTOMRIGHT", 9, 2); w.sub:SetPoint("RIGHT", w, "RIGHT", -PAD, 0); w.sub:SetJustifyH("LEFT"); w.sub:SetWordWrap(false)
  w.rows = {}
  w.go = textButton(w, W - 2 * PAD - 30)
  w.plan = ns.ConfortIconButton(w, "plan", 24)
  w.plan:SetScript("OnClick", function() ns:PlanGuidePage() end)
  w.plan.Tip = function(b) GameTooltip:SetOwner(b, "ANCHOR_BOTTOM"); ns.TrAdd(GameTooltip, "Voir tout le plan", 1, 0.82, 0); GameTooltip:Show() end
  -- Passer l'étape (déjà faite autrement, recette pas voulue…) : « Refaire » sur la page du plan la ramène
  w.skip = ns.ConfortIconButton(w, "lecture", 24)
  w.skip:SetScript("OnClick", function() ns:PlanGuideSkip() end)
  w.skip.Tip = function(b)
    GameTooltip:SetOwner(b, "ANCHOR_BOTTOM"); ns.TrAdd(GameTooltip, "Passer cette étape", 1, 0.82, 0)
    ns.TrAdd(GameTooltip, "Le guide passe à la suivante. « Refaire » sur la page du plan la ramène.", 1, 1, 1, true); GameTooltip:Show()
  end
  w.next = fs(w, "regular", 12); w.next:SetJustifyH("LEFT"); w.next:SetWordWrap(false)
  -- Un texte trop long pour la fenêtre se lit en entier au survol
  w:HookScript("OnEnter", function(self)
    if not (self.what:IsTruncated() or self.sub:IsTruncated()) then return end
    GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
    GameTooltip:AddLine(self.what:GetText() or " ", 1, 0.82, 0, true); GameTooltip:AddLine(self.sub:GetText() or " ", 1, 1, 1, true)
    GameTooltip:Show()
  end)
  w:HookScript("OnLeave", function() GameTooltip:Hide() end)
  return w
end
function paint()
  local p = saved()
  if not (p and p.on) then if win then win:Hide() end return end
  local a, _, rank = current()
  if not a then win:Hide() return end
  win = win or build()
  local w, s, c = win, ns.Theme.skin(), ns.Theme.accent()
  w:Paint()
  ns.SetShownText(w.title, ns.RecipeLineLabel(p.line) .. "  |cffffffff" .. rank .. "|r |cff9d9d9d/ " .. p.to .. "|r")
  ns.SetShownText(w.right, (a.left or 0) >= 1 and "≈ " .. ns.MoneyShort(a.left) or "")
  w.right:SetTextColor(s.muted[1], s.muted[2], s.muted[3])
  w.bar:SetVertexColor(c[1], c[2], c[3]); w.bar:SetWidth(math.max(1, (W - 2 * PAD) * math.min(1, rank / p.to)))
  w.icon:SetTexture(a.icon)
  ns.SetShownText(w.what, ns.Tr(a.title)); w.what:SetTextColor(s.text[1], s.text[2], s.text[3])
  ns.SetShownText(w.sub, ns.Tr(a.sub or "")); w.sub:SetTextColor(s.muted[1], s.muted[2], s.muted[3])
  local n = 0
  for _, m in ipairs(a.mats or {}) do
    if n < MAX then
      n = n + 1
      local r = row(n)
      r.m = m
      r.icon:SetTexture(itemIcon(m.id)); ns.SetShownText(r.name, ns.CraftItemName(m.id)); r.name:SetTextColor(s.text[1], s.text[2], s.text[3])
      ns.SetShownText(r.count, math.min(m.have, 9999) .. " / " .. m.need)
      local ok = m.have >= m.need
      if ok then r.count:SetTextColor(0.35, 1, 0.45) else r.count:SetTextColor(1, 0.5, 0.42) end
      r.how:SetText(not ok and HOW[m.src or ""] or ""); r.how:SetTextColor(s.muted[1], s.muted[2], s.muted[3])
      r:Show()
    end
  end
  for i = n + 1, #w.rows do w.rows[i].m = false; w.rows[i]:Hide() end
  local y = TOP + n * ROW + (n > 0 and 6 or 0)
  local b = a.button
  w.go:SetShown(b ~= nil); w.go.main = true
  w.go:ClearAllPoints(); w.go:SetPoint("TOPLEFT", PAD, -y)
  w.plan:ClearAllPoints(); w.plan:SetPoint("TOPRIGHT", -PAD, -y); w.plan:Paint()
  w.skip:SetShown(a.step ~= nil); w.skip:ClearAllPoints(); w.skip:SetPoint("RIGHT", w.plan, "LEFT", -4, 0); w.skip:Paint()
  w.go:SetWidth(W - 2 * PAD - (a.step and 58 or 30))
  if b then w.go.act, w.go.tip = b[2], b[3] or false; w.go.text:SetText(b[1]); w.go:Draw(true) else w.go.act = false end
  w.next:ClearAllPoints()
  w.next:SetPoint("TOPLEFT", PAD, -(b and y + 31 or y + 5)); w.next:SetPoint("RIGHT", w, "RIGHT", b and -PAD or -PAD - (a.step and 60 or 32), 0)
  ns.SetShownText(w.next, a.next or ""); w.next:SetTextColor(s.muted[1], s.muted[2], s.muted[3])
  w:SetHeight(y + (b and 24 or 24) + ((a.next and b) and 24 or 0) + PAD)
  w:Show()
end
ns._PlanGuidePaint, ns._PlanGuideWin = paint, function() return win end -- (tests)

-- Sacs, compétence, recettes, fenêtre de métier, hôtel des ventes : redessinée, au plus trois fois par seconde
local ev, soon = CreateFrame("Frame"), false
local EVENTS = { "SKILL_LINES_CHANGED", "BAG_UPDATE_DELAYED", "NEW_RECIPE_LEARNED", "TRADE_SKILL_SHOW", "TRADE_SKILL_CLOSE", "TRADE_SKILL_LIST_UPDATE", "AUCTION_HOUSE_SHOW", "AUCTION_HOUSE_CLOSED",
  "PLAYER_LEVEL_UP", "ZONE_CHANGED_NEW_AREA", "GET_ITEM_INFO_RECEIVED", "MERCHANT_SHOW", "MERCHANT_CLOSED" }
ev:SetScript("OnEvent", function()
  if soon then return end
  soon = true
  C_Timer.After(0.35, function() soon = false; paint() end)
end)
local function listen(on) for _, e in ipairs(EVENTS) do if on then pcall(ev.RegisterEvent, ev, e) else pcall(ev.UnregisterEvent, ev, e) end end end

-- Suivre ce plan ; plan : déjà calculé par la page
function ns:PlanGuideStart(line, to, plan)
  local rank, max = skill(line)
  plan = plan or self:ProfessionPath(line, rank, max, to)
  local p = ns.PlanFreeze(plan, to, self:PlanMode())
  p.on = true
  ns.ConfortChar().planGuide = p
  listen(true); paint()
  goalSync(true) -- (même métier, but plus loin : l'objectif déjà atteint reprend)
end
function ns:PlanGuideSkip()
  local p = saved()
  local a = p and current()
  if not (a and a.step) then return false end
  p.skip = type(p.skip) == "table" and p.skip or {}
  p.skip[a.step] = true
  paint()
  goalSync(true)
  return true
end
-- Page du plan : marquer une étape faite à la main (ou la remettre à faire) ; le guide la passe
function ns:PlanGuideMark(i, on)
  local p = saved()
  if not (p and p.steps[i]) then return false end
  p.skip = type(p.skip) == "table" and p.skip or {}
  p.skip[i] = on and true or nil
  paint()
  goalSync(true)
  return true
end
function ns:PlanGuideStop()
  local p = saved()
  if p then p.on = nil end
  listen(false); paint()
  goalSync()
  if self.RefreshHub then pcall(self.RefreshHub, self, "profs") end
end
function ns:PlanGuidePage()
  local p = saved()
  if p and self.OpenPlanPage then self:OpenPlanPage(p.line) end
end
-- /wfo metier : montre ou cache le guide ; aucun plan suivi : la page pour en choisir un
function ns:PlanGuideToggle()
  local p = saved()
  if not p then if self.OpenPlanPage then self:OpenPlanPage() end return end
  if p.on then return self:PlanGuideStop() end
  p.on = true; listen(true); paint()
  goalSync(true)
end
ns.ConfortAtStart(function()
  local p = saved()
  if p and p.on then listen(true); C_Timer.After(3, paint) end
end)
ns._PlanCraftAction = craftAction -- (tests)
