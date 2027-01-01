-- FORGEVER — page Métiers, commune à « Mon personnage » et à la guilde : les métiers à gauche, les recettes au milieu,
-- tout ce qu'on sait de la recette choisie à droite (effet, composants, où l'apprendre, qui la connaît dans la
-- guilde), et la liste de courses. Présentation demandée le 10/12/2026 d'après la page Métiers de OneForAll ;
-- données et calculs : RecipeBook.lua. Recettes rangées comme dans la fenêtre de métier du jeu (demande du 10/12/2026) :
-- les connues, puis les autres, chaque fois par catégorie ; « les connues » : les tiennes, ou celles de la guilde.
local ADDON, ns = ...

ns.DeferModule("any", function()
if not ns.HubEnv then return end
if setfenv then setfenv(1, ns.HubEnv) end

-- Largeurs : les métiers, les recettes, la recette choisie ; liste de courses : les fabrications, les composants
local LEFT_W, NAV_X = 184, 198
local MID_X, MID_W, RIGHT_X, RIGHT_W
local CRAFT_W = 530
local MAT_X = CRAFT_W + 18
local MAT_W = BODY_W - MAT_X
local VIEW_H, ROWS_N -- hauteur de la page, recettes affichées
-- « Mon personnage » : les métiers sont dans la liste de gauche de la fenêtre (21/12/2026), la page prend leur place
local function measure()
  local g = hub.side == "guild"
  MID_X, MID_W = g and NAV_X or 0, g and 446 or 600
  RIGHT_X = MID_X + MID_W + 18
  RIGHT_W = BODY_W - RIGHT_X - 10
  VIEW_H = BODY_H + LIST_TOP
  ROWS_N = math.floor((VIEW_H - 70) / 40)
end
local ROW, ROWS_TOP = 40, -38
local MISS_RGB = { 1, 0.42, 0.38 }
local TIER_RGB = { red = { 0.85, 0.25, 0.2 }, orange = { 1, 0.5, 0.2 }, yellow = { 1, 0.86, 0.1 }, green = { 0.25, 0.75, 0.25 }, grey = { 0.45, 0.45, 0.45 } }

---------------------------------------------------------------------------
-- État de la page, un par côté de la fenêtre (mémorisé d'une session à l'autre : métier, filtre et tri)
---------------------------------------------------------------------------
local function side() return hub.side == "guild" and "guild" or "perso" end
local function pageName() return side() == "guild" and "guild" or "profs" end
local LIVE = { perso = { off = 0 }, guild = { off = 0 } }
local function saved()
  ns.db.craftBook = ns.db.craftBook or {}
  local s = side()
  local t = ns.db.craftBook[s] or {}
  ns.db.craftBook[s] = t
  -- (rangement du jeu et toutes les recettes par défaut depuis le 10/12/2026 : anciens choix oubliés une fois)
  if t.v ~= 2 then t.v, t.sort, t.filter = 2, nil, nil end
  t.shut = t.shut or {} -- catégories repliées
  return t
end
-- Recherche de la page : la sienne, des deux côtés ; celle de l'en-tête cherche partout (Recherche.lua)
local function query() return hub.cbQuery or "" end
local function setQuery(q)
  hub.cbQuery = q
  local v = hub.craftViews[side()]
  if v then v.search.wait = false end
end
local function again() ns:ShowHub(pageName()) end
-- Vue de la page : « book », « fav », « list » (liste de courses), puis selon le côté « learn », « cost » ou « who »
local GUILD_TAB = { book = "list", list = "shop" }
local function setTab(k)
  if side() == "guild" then hub.gtab, hub.gCraftView, hub.gRecipes = "crafts", GUILD_TAB[k] or k, false
  else hub.profTab = k end
end

-- Métier affiché : le dernier choisi, sinon ton premier métier (l'Enchantement du côté de la guilde)
local function currentLine()
  local s = saved()
  if s.line then return s.line end
  if side() == "perso" then
    local p = ns:MyProfessions()[1]
    if p and ns.RecipeLineName(p.skillLine) ~= "" then return p.skillLine end
  end
  return 333
end
local FILTERS = { { "all", "Toutes les recettes" }, { "guild", "Connues dans la guilde" }, { "mine", "Que tu connais" }, { "mineguild", "Que tu connais, ou ta guilde" }, { "new", "Que tu ne connais pas" },
  { "make", "Que tu peux fabriquer tout de suite" }, { "nobody", "Que personne ne connaît dans la guilde" } }
local SORTS = { { "cat", "Comme dans le jeu" }, { "skill", "Par niveau de compétence" }, { "name", "Par nom" } }
local function filterOf() return saved().filter or "all" end

---------------------------------------------------------------------------
-- Recettes à afficher
---------------------------------------------------------------------------
local function words(q)
  local out = {}
  for w in ns.Fold(q or ""):gmatch("%S+") do out[#out + 1] = w end
  return out
end
local function matches(e, ws)
  local h = ns:RecipeHaystack(e)
  for _, w in ipairs(ws) do if not h:find(w, 1, true) then return false end end
  return true
end
-- Couleur d'un nom sur le fond foncé de la page : les bleus sombres (chaman, objet rare) sont éclaircis
local function readable(c)
  if not c then return c end
  local l = 0.3 * c[1] + 0.59 * c[2] + 0.11 * c[3]
  if l >= 0.45 then return c end
  return { c[1] + (1 - c[1]) * 0.35, c[2] + (1 - c[2]) * 0.35, c[3] + (1 - c[3]) * 0.35 }
end

local LINE_ORDER = {}
for i, l in ipairs(ns.RECIPE_LINES) do LINE_ORDER[l[1]] = i end
-- Rangement de la fenêtre de métier du jeu (Blizzard_Professions.lua, SortRootData et SortCategoryData) : les
-- recettes connues puis les autres ; catégories dans leur ordre officiel ; dans une catégorie, la plus difficile
-- d'abord (seuil « gris »), puis le niveau d'objet, puis le nom. Titres et séparateur sont des lignes de la liste.
local function gameOrder(rows, fold, shut)
  local guild = side() == "guild"
  for _, x in ipairs(rows) do
    local e = x.e
    x.g = (guild and x.who > 0 or not guild and x.mine) and 1 or 2
    x.l, x.c = LINE_ORDER[e.line] or 99, ns.RecipeCategoryOrder(e)
    x.t = (e.gr or 0) > 0 and e.gr or e.skill or 0
    local d = e.item and ns.DBItem(e.item)
    x.i = d and d.ilvl or 0
  end
  table.sort(rows, function(a, b)
    if a.g ~= b.g then return a.g < b.g end
    if a.l ~= b.l then return a.l < b.l end
    if a.c ~= b.c then return a.c < b.c end
    if a.e.cat ~= b.e.cat then return a.e.cat < b.e.cat end
    if a.t ~= b.t then return a.t > b.t end
    if a.i ~= b.i then return a.i > b.i end
    if fold[a] ~= fold[b] then return fold[a] < fold[b] end
    return a.e.spell < b.e.spell
  end)
  local many = #rows > 0 and rows[1].l ~= rows[#rows].l
  for i = 2, #rows do if rows[i].l ~= rows[1].l then many = true break end end
  local out, head, last, div = {}, nil, nil, nil
  local some = rows[1] and rows[1].g == 1 -- (métier pas appris : tout est à apprendre, le titre ne séparait rien)
  for _, x in ipairs(rows) do
    if x.g == 2 and some and not div then
      div = { divider = guild and "Pas encore connues dans la guilde" or "Pas encore apprises", n = 0 }
      out[#out + 1] = div
    end
    if div then div.n = div.n + 1 end
    local key = x.g .. ":" .. x.e.line .. ":" .. x.e.cat
    if key ~= last then
      last = key
      head = { header = (many and (ns.RecipeLineLabel(x.e.line) .. " · ") or "") .. ns.RecipeCategory(x.e), n = 0, key = key, shut = shut and shut[key] or false, known = x.g == 1 }
      out[#out + 1] = head
    end
    head.n = head.n + 1
    if not head.shut then out[#out + 1] = x end
  end
  return out
end

-- Liste filtrée et triée : { rows = { { e, mine, who, names } | { header, n, key } | { divider, n } }, count, total, known, guild, wide }
-- « wide » : rien dans ce métier, les résultats viennent de tous les métiers ; shut : catégories repliées
local function passes(e, filter, mine, who)
  if filter == "guild" then return #who > 0
  elseif filter == "mine" then return mine
  elseif filter == "mineguild" then return mine or #who > 0
  elseif filter == "new" then return not mine
  elseif filter == "nobody" then return #who == 0
  elseif filter == "make" then return mine and ns:RecipeCraftable(e) > 0 end
  return true
end
-- Pendant une recherche : combien de recettes trouvées dans chaque métier (0 : en tout)
local function hitsOf(q, filter)
  local ws = words(q)
  if #ws == 0 then return nil end
  local idx, ranks = ns:GuildRecipeIndex(), ns:MyProfessionRanks()
  local out = { [0] = 0 }
  for _, l in ipairs(ns.RECIPE_LINES) do
    local n = 0
    for _, e in ipairs(ns:RecipeBook(l[1])) do
      if matches(e, ws) then
        local mine, who = ns:RecipeKnown(e, ranks), ns:RecipeKnowers(e, idx)
        if ns:RecipeShown(e, mine, who) and passes(e, filter, mine, who) then n = n + 1 end
      end
    end
    out[l[1]], out[0] = n, out[0] + n
  end
  return out
end
local function compute(line, filter, sort, q, favOnly, shut)
  local idx, ranks = ns:GuildRecipeIndex(), ns:MyProfessionRanks()
  local ws = words(q)
  local out = { rows = {}, total = 0, known = 0, guild = 0 }
  local function scan(l)
    for _, e in ipairs(ns:RecipeBook(l)) do
      local mine = ns:RecipeKnown(e, ranks)
      local who = ns:RecipeKnowers(e, idx)
      -- (celles qu'on ne peut pas encore obtenir sur Forever ne sont ni montrées ni comptées)
      local shown = ns:RecipeShown(e, mine, who)
      if shown then out.total = out.total + 1 end
      if mine then out.known = out.known + 1 end
      if #who > 0 then out.guild = out.guild + 1 end
      local ok
      if favOnly then ok = ns:RecipeFavorite(e)
      else ok = shown and passes(e, filter, mine, who) end
      if ok and (#ws == 0 or matches(e, ws)) then out.rows[#out.rows + 1] = { e = e, mine = mine, who = #who, names = who } end
    end
  end
  local function scanAll() for _, l in ipairs(ns.RECIPE_LINES) do scan(l[1]) end end
  if line == 0 or favOnly then scanAll() else scan(line) end
  if #out.rows == 0 and #ws > 0 and line ~= 0 and not favOnly then
    local t, k, g = out.total, out.known, out.guild
    scanAll()
    out.total, out.known, out.guild, out.wide = t, k, g, #out.rows > 0
  end
  local fold = {}
  for _, x in ipairs(out.rows) do fold[x] = ns:RecipeFold(x.e) end
  out.count = #out.rows
  if sort == "cat" then
    -- (pendant une recherche, rien n'est replié)
    out.rows = gameOrder(out.rows, fold, #ws == 0 and shut or nil)
  else
    table.sort(out.rows, function(a, b)
      if sort ~= "name" and a.e.skill ~= b.e.skill then return a.e.skill < b.e.skill end
      if fold[a] ~= fold[b] then return fold[a] < fold[b] end
      return a.e.spell < b.e.spell
    end)
  end
  return out
end
ns._CraftBookRows = compute -- (tests)

---------------------------------------------------------------------------
-- Morceaux d'interface
---------------------------------------------------------------------------
local function icon(parent, size)
  local t = parent:CreateTexture(nil, "ARTWORK")
  t:SetSize(size, size); t:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  return t
end
local function mark(parent, file, size, color)
  local t = parent:CreateTexture(nil, "OVERLAY")
  t:SetTexture(MEDIA .. "mark_" .. file); t:SetSize(size, size)
  if color then t:SetVertexColor(rgb(color)) end
  return t
end
-- Barre de défilement fine : clic ou glissé ; move(position) est appelé avec la nouvelle position
local function slimBar(parent, h, move)
  local b = CreateFrame("Button", nil, parent)
  b:SetSize(10, h)
  b.thumb = b:CreateTexture(nil, "ARTWORK"); b.thumb:SetTexture(WHITE); b.thumb:SetWidth(4)
  b.off, b.seen, b.total, b.th = 0, 1, 1, 24
  function b:SetLong(v) if v ~= h then h = v; self:SetHeight(v) end end
  function b:Set(off, seen, total)
    self.off, self.seen, self.total = off, seen, total
    if total <= seen then self:Hide() return end
    self.th = math.max(24, h * seen / total)
    self.thumb:SetHeight(self.th)
    self.thumb:ClearAllPoints(); self.thumb:SetPoint("TOP", 0, -(h - self.th) * off / (total - seen))
    self.thumb:SetVertexColor(rgb(accent(), 0.6))
    self:Show()
  end
  local function follow(self)
    local _, cy = GetCursorPosition()
    local top, sc = self:GetTop(), self:GetEffectiveScale()
    if not (ns.isNum(cy) and ns.isNum(top) and ns.isNum(sc) and sc > 0) then return end
    local k = (top - cy / sc - self.th / 2) / math.max(1, h - self.th)
    local v = math.floor(math.max(0, math.min(1, k)) * (self.total - self.seen) + 0.5)
    if v ~= self.off then move(v) end
  end
  b:SetScript("OnMouseDown", function(self) follow(self); self:SetScript("OnUpdate", follow) end)
  b:SetScript("OnMouseUp", function(self) self:SetScript("OnUpdate", nil) end)
  b:SetScript("OnHide", function(self) self:SetScript("OnUpdate", nil) end)
  b:Hide()
  return b
end
-- Encadré titré du panneau de droite
local function panel(parent, title)
  local p = CreateFrame("Frame", nil, parent)
  p:SetWidth(RIGHT_W)
  p.box = box(p, "BACKGROUND", 8)
  p.title = text(p, "GameFontNormal", 15, "bold"); p.title:SetPoint("TOPLEFT", 12, -10); p.title:SetText(title)
  p.right = text(p, "GameFontHighlightSmall", 11); p.right:SetPoint("TOPRIGHT", -12, -12); p.right:SetJustifyH("RIGHT")
  function p:Restyle(border)
    self.box:SetColors(skin().panel, border or skin().border)
    self.title:SetTextColor(rgb(skin().text)); self.right:SetTextColor(rgb(skin().muted))
  end
  return p
end
local function quantityBox(parent, w, onSet)
  local e = CreateFrame("EditBox", nil, parent)
  e:SetSize(w, 24); e:SetAutoFocus(false); e:SetMaxLetters(3); e:SetNumeric(true); e:SetJustifyH("CENTER")
  setFont(e, "medium", 12)
  e.box = box(e, "BACKGROUND", 6)
  e:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
  e:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
  e:SetScript("OnEditFocusLost", function(self) onSet(math.max(1, tonumber(self:GetText()) or 1)) end)
  function e:Restyle() self.box:SetColors(skin().row, skin().border); self:SetTextColor(rgb(skin().text)) end
  return e
end

-- Infobulle d'un objet ou d'un sort, avec des lignes de l'addon en plus
local function tip(owner, item, spell, lines)
  GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
  if item then GameTooltip:SetHyperlink("item:" .. item)
  elseif spell and GameTooltip.SetSpellByID then GameTooltip:SetSpellByID(spell) end
  for _, l in ipairs(lines or {}) do ns.TrAdd(GameTooltip, l, 0.75, 0.75, 0.75, true) end
  GameTooltip:Show()
end
local function hideTip() GameTooltip:Hide() end

-- Nom affiché d'une recette et sa couleur (celle de l'objet fabriqué). Dans la liste, « Enchantement de brassards
-- (Agilité excellente) » devient « Brassards (Agilité excellente) » : le début est le même pour toutes.
local function nameOf(e, short)
  local n, q = ns:RecipeTitle(e), 1
  if e.item then
    local _, iq = itemName(e.item)
    q = iq or 1
  elseif short then
    local s = n:gsub("^Ench%. ", "Enchantement "):gsub("^Enchantement de la ", ""):gsub("^Enchantement d[eu]s? ", ""):gsub("^Enchantement d'", ""):gsub("^Enchantement d’", ""):gsub("^Enchant ", "")
    n = ns.CapFirst(s)
  end
  return n, ns.QTEXT[q] or QCOLOR[1]
end
local function recipeLink(e)
  if e.item then local _, _, l = itemName(e.item); return l end
  local f = (C_Spell and C_Spell.GetSpellLink) or GetSpellLink
  local ok, l = pcall(f or function() end, e.spell)
  return ok and ns.isStr(l) and l or nil
end

-- Niveau demandé pour se servir de l'objet fabriqué ; nil : aucun, ou pas encore connu
local function useLevel(e)
  if not e.item then return nil end
  local d = ns.DBItem(e.item)
  local n = d and d.req
  if not n then
    local f = (C_Item and C_Item.GetItemInfo) or GetItemInfo
    local ok, _, _, _, _, lvl = pcall(f or function() end, e.item)
    n = ok and ns.isNum(lvl) and lvl or nil
  end
  return n and n > 1 and n or nil
end

---------------------------------------------------------------------------
-- Colonne de gauche : les métiers
---------------------------------------------------------------------------
-- Bouton d'une colonne de menu : icône, nom, nombre à droite (aussi utilisé par la page Réglages)
local function sideButton(parent)
  local b = CreateFrame("Button", nil, parent)
  b:SetSize(LEFT_W, 30)
  b.box = box(b, "BACKGROUND", 6)
  b.bar = b:CreateTexture(nil, "ARTWORK"); b.bar:SetTexture(WHITE); b.bar:SetWidth(3)
  b.bar:SetPoint("TOPLEFT", 0, -6); b.bar:SetPoint("BOTTOMLEFT", 0, 6)
  b.icon = icon(b, 20); b.icon:SetPoint("LEFT", 9, 0)
  b.num = text(b, "GameFontHighlightSmall", 11); b.num:SetPoint("RIGHT", -8, 0); b.num:SetJustifyH("RIGHT")
  b.name = text(b, "GameFontHighlight", 12, "medium"); b.name:SetPoint("LEFT", b.icon, "RIGHT", 8, 0); b.name:SetPoint("RIGHT", b.num, "LEFT", -4, 0)
  b.name:SetWordWrap(false)
  b.hover, b.on, b.tip, b.pill, b.sub = false, false, false, false, false
  function b:Restyle()
    local s, a = skin(), accent()
    if self.on then self.box:SetColors(s.hover, a) elseif self.hover then self.box:SetColors(s.hover) else self.box:SetShown(false) end
    self.bar:SetVertexColor(rgb(a)); if self.on then self.bar:Show() else self.bar:Hide() end
    self.name:SetTextColor(rgb(self.on and a or s.text)); self.num:SetTextColor(rgb(s.muted))
    if self.pill then self.pill:SetColors(self.on and s.row or s.hover, s.border); self.num:SetTextColor(rgb(s.text)) end
    if self.sub then self.sub:SetTextColor(rgb(s.muted)) end
  end
  b:SetScript("OnEnter", function(self)
    self.hover = true; self:Restyle()
    if not self.tip then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    for i, l in ipairs(type(self.tip) == "table" and self.tip or { self.tip }) do
      local c = i == 1 and 1 or 0.75
      ns.TrAdd(GameTooltip, l, c, c, c, true)
    end
    GameTooltip:Show()
  end)
  b:SetScript("OnLeave", function(self) self.hover = false; self:Restyle(); hideTip() end)
  return b
end
ns._HubSideButton, ns._HubSlimBar = sideButton, slimBar
-- Métier : sa compétence sous son nom (les tiens), le nombre de membres qui l'ont dans une pastille à droite
local function navButton(v, i)
  local b = v.nav[i]
  if b then return b end
  b = sideButton(v.left)
  b.count = CreateFrame("Frame", nil, b); b.count:SetSize(24, 18); b.count:SetPoint("RIGHT", -6, 0)
  b.pill = box(b.count, "ARTWORK", 8)
  b.num:SetParent(b.count); b.num:ClearAllPoints(); b.num:SetPoint("CENTER", 0, 0); b.num:SetJustifyH("CENTER")
  b.sub = text(b, "GameFontHighlightSmall", 10)
  v.nav[i] = b
  return b
end
-- onlyMine : « plan » : les tiens, puis les autres (« Monter son métier ») ; true : seulement tes métiers (« À apprendre », « Coûts de fabrication ») ; hits : pendant une recherche, les
-- recettes trouvées par métier, à la place du nombre de membres
local function drawNav(v, line, onPick, onlyMine, hits)
  for _, b in ipairs(v.nav) do b:Hide() end
  v.navSep:Hide()
  local ranks, guild = {}, side() == "guild"
  for _, p in ipairs(ns:MyProfessions()) do ranks[p.skillLine] = p end
  local workers = IsInGuild and IsInGuild() and ns:ProfessionMembers() or {}
  local n, y = 0, 0
  local function add(l, name, tex, p, tipText, num)
    n = n + 1
    local b = navButton(v, n)
    local who = l > 0 and workers[ns.RecipeLineName(l)] or nil
    local h = p and 38 or 30
    b:ClearAllPoints(); b:SetPoint("TOPLEFT", 0, -y); b:SetHeight(h); y = y + h + 2
    b.icon:SetTexture(tex); b.name:SetText(name)
    if hits and l >= 0 then num = hits[l] or 0 elseif who and not onlyMine then num = #who end
    b:SetAlpha(hits and l > 0 and num == 0 and 0.45 or 1)
    b.num:SetText(num and tostring(num) or "")
    if num then b.count:SetWidth(num > 99 and 32 or 24); b.count:Show() else b.count:Hide() end
    b.name:ClearAllPoints(); b.name:SetPoint("LEFT", b.icon, "RIGHT", 8, p and 7 or 0)
    if num then b.name:SetPoint("RIGHT", b.count, "LEFT", -4, p and 7 or 0) else b.name:SetPoint("RIGHT", b, "RIGHT", -6, p and 7 or 0) end
    b.sub:ClearAllPoints(); b.sub:SetPoint("TOPLEFT", b.name, "BOTTOMLEFT", 0, -2); b.sub:SetText(p and (p.rank .. " / " .. p.max) or "")
    local t = {}
    if tipText then t[1] = tipText end
    if hits and l >= 0 then t[#t + 1] = num == 0 and "Aucune recette trouvée" or (num .. (num > 1 and " recettes trouvées" or " recette trouvée")) end
    if who then
      t[#t + 1] = #who .. (#who > 1 and " membres de ta guilde ont ce métier" or " membre de ta guilde a ce métier")
      for i, m in ipairs(who) do
        if i > 12 then t[#t + 1] = "et " .. (#who - 12) .. " de plus" break end
        t[#t + 1] = ns.ShortName(m.name) .. (m.rank > 0 and (" · " .. m.rank) or "")
      end
    elseif l > 0 and IsInGuild and IsInGuild() then t[#t + 1] = "Aucun membre connu avec ce métier" end
    b.on, b.hover, b.tip = line == l, false, #t > 0 and t or false
    b:SetScript("OnClick", function() onPick(l) end)
    b:Restyle(); b:Show()
  end
  -- Ce que veut dire le nombre, au bas de la colonne
  local note = hits and "Le nombre : recettes trouvées." or IsInGuild and IsInGuild() and "Le nombre : membres de ta guilde qui ont ce métier." or ""
  v.navNote:SetText(onlyMine and "" or note); v.navNote:SetTextColor(rgb(skin().muted))
  if not onlyMine then
    add(0, "Tous", "Interface\\Icons\\INV_Misc_Book_09", nil, "Les recettes de tous les métiers")
    local n = 0
    for _ in pairs(ns.db.favRecipes or {}) do n = n + 1 end
    add(-1, "Favoris", "Interface\\Icons\\Spell_Holy_HolyBolt", nil, "Tes recettes favorites : clic sur l'étoile d'une recette pour l'ajouter", n)
  end
  if onlyMine == "plan" then add(0, "Comparer", "Interface\\Icons\\INV_Misc_Coin_01", nil, "Ce que coûte chaque métier jusqu'à 300") end
  if not guild then
    for _, l in ipairs(ns.RECIPE_LINES) do
      local p = ranks[l[1]]
      if p then add(l[1], ns.RecipeLineLabel(l[1]), l[3], p, ns.RecipeLineLabel(l[1]) .. " " .. p.rank .. "/" .. p.max) end
    end
    -- Voleur : le crochetage, sa compétence et son guide (« Monter son métier »)
    local lr, lm
    if onlyMine == "plan" and ns.LockpickSkill then lr, lm = ns.LockpickSkill() end
    if lr then add(ns.LOCKPICK, ns.Tr("Crochetage"), ns.LOCKPICK_ICON, { rank = lr, max = lm }, ns.Tr("Crochetage") .. " " .. lr .. "/" .. lm) end
    if onlyMine == true then return end
    if n > (onlyMine == "cost" and 0 or 1) then
      v.navSep:ClearAllPoints(); v.navSep:SetPoint("TOPLEFT", 8, -y - 4); v.navSep:SetPoint("TOPRIGHT", v.left, "TOPRIGHT", -8, -y - 4)
      v.navSep:SetVertexColor(rgb(skin().border, 0.9)); v.navSep:Show(); y = y + 9
    end
  end
  for _, l in ipairs(ns.RECIPE_LINES) do
    -- (« Coûts et bénéfices » : tous les métiers qui fabriquent quelque chose ; un métier de récolte n'a rien à chiffrer)
    if (guild or not ranks[l[1]]) and (onlyMine ~= "cost" or #ns:RecipeBook(l[1]) > 0) then
      add(l[1], ns.RecipeLineLabel(l[1]), l[3], nil, not guild and (ns.RecipeLineLabel(l[1]) .. " : pas appris sur ce personnage") or nil)
    end
  end
end

---------------------------------------------------------------------------
-- Colonne du milieu : recherche, filtre et recettes
---------------------------------------------------------------------------
local drawRows, drawDetail, showRecipe

local function makeRecipeRow(v, i)
  local r = CreateFrame("Button", nil, v.mid)
  r:SetSize(MID_W - 12, ROW - 3)
  r:SetPoint("TOPLEFT", 0, ROWS_TOP - (i - 1) * ROW)
  r.box = box(r, "BACKGROUND", 6)
  r.sep = r:CreateTexture(nil, "BORDER"); r.sep:SetTexture(WHITE); r.sep:SetHeight(1); r.sep:SetPoint("BOTTOMLEFT", 2, -2); r.sep:SetPoint("BOTTOMRIGHT", -2, -2)
  r.bar = r:CreateTexture(nil, "ARTWORK"); r.bar:SetTexture(WHITE); r.bar:SetWidth(3)
  r.bar:SetPoint("TOPLEFT", 2, -6); r.bar:SetPoint("BOTTOMLEFT", 2, 6)
  r.icon = icon(r, 28); r.icon:SetPoint("LEFT", 9, 0)
  -- À droite : la compétence demandée, et dessous qui sait la faire (toi, combien d'artisans de la guilde)
  r.skill = text(r, "GameFontHighlight", 12, "medium"); r.skill:SetPoint("TOPRIGHT", -10, -5); r.skill:SetJustifyH("RIGHT"); r.skill:SetWidth(30)
  r.who = text(r, "GameFontHighlightSmall", 11); r.who:SetPoint("BOTTOMRIGHT", -10, 5); r.who:SetJustifyH("RIGHT"); r.who:SetWordWrap(false)
  r.name = text(r, "GameFontHighlight", 13, "medium"); r.name:SetPoint("TOPLEFT", r.icon, "TOPRIGHT", 8, 1); r.name:SetPoint("RIGHT", r.skill, "LEFT", -6, 0)
  r.name:SetWordWrap(false)
  r.sub = text(r, "GameFontHighlightSmall", 11); r.sub:SetPoint("TOPLEFT", r.name, "BOTTOMLEFT", 0, -2); r.sub:SetPoint("RIGHT", r.who, "LEFT", -8, 0)
  r.sub:SetWordWrap(false)
  r.head = text(r, "GameFontNormal", 13, "bold"); r.head:SetPoint("BOTTOMLEFT", 4, 7); r.head:SetPoint("RIGHT", -4, 0); r.head:SetWordWrap(false)
  r.hover, r.x = false, false
  function r:Restyle()
    local s, a = skin(), accent()
    self.sep:SetVertexColor(rgb(s.border, 0.5)); self.sep:SetShown(self.x and not self.x.divider and true or false)
    if self.x and self.x.divider then self.box:SetColors(s.panel, s.border) return end
    if self.x and self.x.header and self.hover then self.box:SetColors(s.hover) return end
    if not self.x or self.x.header then self.box:SetShown(false) return end
    local on = LIVE[side()].sel == self.x.e.spell
    if on then self.box:SetColors(s.hover, a) elseif self.hover then self.box:SetColors(s.hover, nil, 0.6) else self.box:SetShown(false) end
  end
  r:SetScript("OnEnter", function(self)
    self.hover = true; self:Restyle()
    if self.x and self.x.e then
      local lines = { ns._RecipeWhoLine(self.x) }
      local rank = self.x.mine and ns:MyProfessionRanks()[self.x.e.line]
      local ch = rank and ns.SkillUpChance and ns.SkillUpChance(self.x.e, rank) or 0
      if ch > 0 then lines[#lines + 1] = ns.FrEn("Chance de gagner un point : " .. math.floor(ch * 100 + 0.5) .. " %", "Chance of a skill point: " .. math.floor(ch * 100 + 0.5) .. "%") end
      lines[#lines + 1] = "Clic : détails et composants · Maj + clic : lien dans la discussion"
      lines[#lines + 1] = "Clic droit : ajouter à la liste de courses"
      tip(self, self.x.e.item, self.x.e.spell, lines)
    end
  end)
  r:SetScript("OnLeave", function(self) self.hover = false; self:Restyle(); hideTip() end)
  r:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  r:SetScript("OnClick", function(self, btn)
    -- Titre d'une catégorie : replier ou déplier
    if self.x and self.x.header then
      local shut = saved().shut
      shut[self.x.key] = (not shut[self.x.key]) or nil
      return again()
    end
    local e = self.x and self.x.e
    if not e then return end
    if btn == "RightButton" then
      ns:CraftListAdd(e.spell, 1)
      ns.Notice(ns:RecipeTitle(e) .. " : ajouté à ta liste de courses.")
      return again()
    end
    if IsModifiedClick and IsModifiedClick("CHATLINK") then return linkInChat(recipeLink(e)) end
    LIVE[side()].sel = e.spell
    v.right.scroll = 0
    for _, o in ipairs(v.rows) do o:Restyle() end
    drawDetail(v)
  end)
  return r
end

-- Qui sait la faire : toi (ou un de tes personnages), les artisans de la guilde, et ceux qui sont en ligne
local function makers(x, roster)
  local me, chars = ns.GuildMe(), ns:MyChars()
  local you, on, off = x.mine, {}, {}
  for _, n in ipairs(x.names) do
    if n == me or chars[n] then you = true
    else local t = roster[n] and roster[n].online and on or off; t[#t + 1] = ns.ShortName(n) end
  end
  return you, on, off
end
-- En toutes lettres, sans image à deviner : « Toi », « 4 artisans », « Toi + 3 » ; en vert si quelqu'un peut la faire
-- maintenant (toi, ou un artisan en ligne), en gris sinon
local function whoText(x, roster)
  local you, on, off = makers(x, roster)
  local n = #on + #off
  local t = you and ("Toi" .. (n > 0 and (" + " .. n) or "")) or n > 0 and (n .. (n > 1 and " artisans" or " artisan")) or ""
  return t, you or #on > 0
end
ns._RecipeWhoText = whoText
-- Pour l'infobulle : leurs noms, ceux en ligne d'abord
function ns._RecipeWhoLine(x)
  local _, on, off = makers(x, ns:GuildRoster())
  if #on + #off == 0 then return nil end
  table.sort(on); table.sort(off)
  local t = {}
  for _, n in ipairs(on) do t[#t + 1] = "|cff5cd973" .. n .. "|r" end
  for _, n in ipairs(off) do t[#t + 1] = n end
  local more = #t - 6
  return (#on > 0 and "Dans ta guilde (en vert : en ligne) : " or "Dans ta guilde (hors ligne) : ") .. table.concat(t, ", ", 1, math.min(6, #t)) .. (more > 0 and (" + " .. more) or "")
end

-- Sous le nom : ce que fait la recette ; puis un artisan qui la connaît, ou où la trouver si personne ne l'a
local function subOf(x, roster)
  local e = x.e
  local t, isEffect = ns:RecipeShort(e)
  -- (nourriture : « Vous devez rester assis… » prenait toute la ligne, le bonus était coupé)
  if isEffect then
    local cut = t:gsub("Vous devez rester assis[^%.]*%.%s*", ""):gsub("Must remain seated[^%.]*%.%s*", "")
    if cut:find("%S") then t = cut end
  end
  local lvl = useLevel(e)
  local out = {}
  if isEffect then out[1] = t end
  if lvl then out[#out + 1] = (isEffect and "|cff8a8a8a" or "") .. "niv. " .. lvl .. (isEffect and "|r" or "") end
  local tail
  if x.who > 0 then
    if not isEffect then
      -- (un membre connecté d'abord)
      local one = x.names[1]
      for _, n in ipairs(x.names) do if roster[n] and roster[n].online then one = n break end end
      tail = ns.ShortName(one)
    end
  elseif not x.mine then tail = ns:RecipeShortSource(e)
  elseif not isEffect then tail = t end
  if tail then out[#out + 1] = isEffect and ("|cff8a8a8a" .. tail .. "|r") or tail end
  return table.concat(out, " · "), isEffect
end

drawRows = function(v)
  local st = LIVE[side()]
  local rows = st.data.rows
  st.off = math.max(0, math.min(st.off or 0, #rows - ROWS_N))
  local ranks, roster = ns:MyProfessionRanks(), ns:GuildRoster()
  for i = 1, ROWS_N do
    local r = v.rows[i]
    if not r then r = makeRecipeRow(v, i); v.rows[i] = r end
    local x = rows[st.off + i]
    r.x = x or false
    if not x then r:Hide()
    else
      local s, isHead = skin(), x.e == nil
      for _, k in ipairs({ "icon", "name", "sub", "skill", "bar", "who" }) do if isHead then r[k]:Hide() else r[k]:Show() end end
      r.name:SetAlpha(1)
      if x.divider then r.head:SetText("  " .. x.divider .. "  |cff8a8a8a" .. x.n .. "|r"); r.head:SetTextColor(rgb(s.text)); r.head:Show()
      elseif isHead then
        -- (les catégories des recettes pas encore connues sont en gris, comme dans le jeu)
        r.head:SetText((x.shut and "|TInterface\\Buttons\\UI-PlusButton-Up:16:16|t  " or "|TInterface\\Buttons\\UI-MinusButton-Up:16:16|t  ") .. x.header .. "  |cff8a8a8a" .. x.n .. "|r")
        r.head:SetTextColor(rgb(x.known and s.text or s.muted)); r.head:Show()
      else
        r.head:Hide()
        local e = x.e
        local n, c = nameOf(e, true)
        -- Recette à toi : combien tu peux en faire avec tes sacs, comme le « (3) » de la fenêtre du jeu
        local can = x.mine and ns:RecipeCraftable(e, true) or 0
        r.icon:SetTexture(ns:RecipeIcon(e))
        r.name:SetText(n .. (can > 0 and "  |cffffffff(" .. can .. ")|r" or "")); r.name:SetTextColor(rgb(c))
        r.name:SetAlpha(not x.mine and x.who == 0 and 0.75 or 1) -- (l'image, elle, reste en pleine couleur)
        local t, isEffect = subOf(x, roster)
        -- Ta chance de gagner un point en la faisant, et la spécialisation qu'elle demande
        local rank = x.mine and ranks[e.line]
        local ch = rank and ns.SkillUpChance and ns.SkillUpChance(e, rank) or 0
        local tierNow = rank and ns.RecipeTier(e, rank)
        if ch > 0 then
          local col = TIER_RGB[tierNow or ""] or TIER_RGB.yellow
          t = string.format("|cff%02x%02x%02x%d %%|r", math.floor(col[1] * 255), math.floor(col[2] * 255), math.floor(col[3] * 255), math.floor(ch * 100 + 0.5)) .. (t ~= "" and " · " .. t or "")
        end
        local spec = ns.PROF_SPECS and ns.PROF_SPECS[e.prof or ""] and ns:RecipeSpec(e.spell, e.prof)
        if spec then t = t .. (t ~= "" and " · " or "") .. "|cffffd100" .. spec .. "|r" end
        r.sub:SetText(t)
        if isEffect then r.sub:SetTextColor(rgb(accent(), 0.95)) else r.sub:SetTextColor(rgb(s.muted)) end
        r.skill:SetText(e.skill > 0 and e.skill or "–"); r.skill:SetTextColor(rgb(s.text))
        local tier = ns.RecipeTier(e, ranks[e.line])
        if tier then r.bar:SetVertexColor(rgb(TIER_RGB[tier])) else r.bar:Hide() end
        local wt, now = whoText(x, roster)
        r.who:SetText(wt)
        if now then r.who:SetTextColor(0.36, 0.85, 0.45) else r.who:SetTextColor(rgb(s.muted)) end
      end
      r:Show(); r:Restyle()
    end
  end
  for i = ROWS_N + 1, #v.rows do v.rows[i].x = false; v.rows[i]:Hide() end
  v.midBar:Set(st.off, ROWS_N, #rows)
end

-- Ouvre une recette (composant cliqué, ligne d'un artisan, liste de courses) : son métier, elle, visible dans la liste
showRecipe = function(spell)
  local e = ns:RecipeBySpell(spell)
  if not e then return end
  local st, s = LIVE[side()], saved()
  s.line, st.sel, st.reveal = e.line, spell, true
  setQuery("")
  if hub.craftView then hub.craftView.right.scroll = 0 end
  setTab("book")
  again()
end
ns._ShowRecipe = function(_, spell) showRecipe(spell) end
-- Page de la liste de courses, depuis la petite fenêtre de suivi
function ns:OpenCraftList()
  if not hub then self:ShowHub() end
  local p = PAGE_FUNCS.profs and not ns.GuildOnlyMode() and "profs" or (PAGE_FUNCS.guild and "guild") or "profs"
  if p == "guild" then hub.side, hub.gtab, hub.gCraftView, hub.gRecipes = "guild", "crafts", "shop", false else hub.profTab = "list" end
  self:ShowHub(p)
end

---------------------------------------------------------------------------
-- Colonne de droite : la recette choisie
---------------------------------------------------------------------------
-- Ligne « titre : texte » de l'encadré Détails
local function detailLine(d, i)
  local l = d.lines[i]
  if l then return l end
  l = CreateFrame("Button", nil, d.info)
  l:SetWidth(RIGHT_W - 24)
  l.k = text(l, "GameFontHighlightSmall", 12); l.k:SetPoint("TOPLEFT", 0, 0); l.k:SetWidth(80)
  l.v = text(l, "GameFontHighlightSmall", 12); l.v:SetPoint("TOPLEFT", 84, 0); l.v:SetWidth(RIGHT_W - 24 - 84); l.v:SetJustifyV("TOP")
  if l.v.SetSpacing then l.v:SetSpacing(3) end -- (une valeur sur plusieurs lignes respire)
  l.way = false
  l:SetScript("OnEnter", function(self)
    if not self.way then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); ns.TrAdd(GameTooltip, "Clic : placer un repère sur la carte", 1, 1, 1); GameTooltip:Show()
  end)
  l:SetScript("OnLeave", hideTip)
  l:SetScript("OnClick", function(self) if self.way then ns:TrainerWaypoint(self.way) end end)
  d.lines[i] = l
  return l
end
local function compTip(self)
  local id = self.id
  if not id then return end
  local lines = {}
  for _, c in ipairs(ns:ItemCounts(id)) do
    if c.who ~= ns.charKey and c.bags + c.bank > 0 then lines[#lines + 1] = ns.ShortName(c.who) .. " : " .. (c.bags + c.bank) end
  end
  local gb = ns.GuildBankCount and ns:GuildBankCount(id)
  if ns.isNum(gb) and gb > 0 then lines[#lines + 1] = "Banque de guilde : " .. gb end
  -- Où le trouver (ComposantsData.lua) ; Maj enfoncée : tout ; Alt + clic : repère sur le premier endroit
  local all = IsShiftKeyDown and IsShiftKeyDown() and true or false
  local where = ns.ReagentWhere and ns.ReagentWhere(id, 4, all)
  for _, l in ipairs(where or {}) do lines[#lines + 1] = (l[1] ~= "" and "|cffffd100" .. l[1] .. "|r  " or "      ") .. l[2] end
  if not all and ns.ReagentWhereMore(where) then lines[#lines + 1] = "Maj : tout afficher" end
  if self.buyN and ns.MerchantSlot and ns.MerchantSlot(id) then lines[#lines + 1] = ns.FrEn("Clic : acheter les " .. self.buyN .. " qui manquent au marchand", "Click: buy the " .. self.buyN .. " missing from the merchant")
  elseif self.recipe then lines[#lines + 1] = "Clic : voir sa recette" elseif ns:IsAHOpen() then lines[#lines + 1] = "Clic : le chercher à l'hôtel des ventes" end
  if self.recipe and ns:IsAHOpen() then lines[#lines + 1] = "Clic droit : le chercher à l'hôtel des ventes" end
  if where then for _, l in ipairs(where) do if l.way then lines[#lines + 1] = "Alt + clic : repère sur la carte" break end end end
  lines[#lines + 1] = "Maj + clic : lien dans la discussion"
  tip(self, id, nil, lines)
end
local function compClick(self, btn)
  if IsModifiedClick and IsModifiedClick("CHATLINK") then return ns.ShareItem(self.id) end
  if IsAltKeyDown and IsAltKeyDown() and ns.ReagentGo and ns.ReagentGo(self.id) then return end
  -- Liste de courses, marchand ouvert qui le vend : acheter ce qui manque, sur ce clic seulement
  if btn ~= "RightButton" and self.buyN and ns.MerchantSlot and ns.MerchantSlot(self.id) then
    ns.MerchantBuy(self.id, self.buyN)
    C_Timer.After(1, function() if ns._DrawCraftList then ns._DrawCraftList() end end)
    return
  end
  if self.recipe and btn ~= "RightButton" then return showRecipe(self.recipe) end
  ns:SearchAH(self.id)
end
-- Ligne d'un composant (panneau de droite et liste de courses)
local function componentRow(parent, w, h)
  local r = CreateFrame("Button", nil, parent)
  r:SetSize(w, h)
  r.box = box(r, "BACKGROUND", 5)
  r.icon = icon(r, h - 8); r.icon:SetPoint("LEFT", 5, 0)
  r.num = text(r, "GameFontHighlight", 12, "medium"); r.num:SetPoint("RIGHT", -9, 0); r.num:SetJustifyH("RIGHT")
  r.name = text(r, "GameFontHighlight", 12); r.name:SetPoint("LEFT", r.icon, "RIGHT", 8, 0); r.name:SetPoint("RIGHT", r.num, "LEFT", -8, 0)
  r.name:SetWordWrap(false)
  r.hover, r.id, r.recipe = false, false, false
  function r:Restyle() self.box:SetColors(self.hover and skin().hover or skin().row, skin().border) end
  -- Maj enfoncée ou relâchée pendant le survol : l'infobulle se refait (« Tout afficher »)
  r:SetScript("OnEnter", function(self) self.hover = true; self:Restyle(); compTip(self); pcall(self.RegisterEvent, self, "MODIFIER_STATE_CHANGED") end)
  r:SetScript("OnLeave", function(self) self.hover = false; self:Restyle(); hideTip(); pcall(self.UnregisterEvent, self, "MODIFIER_STATE_CHANGED") end)
  r:SetScript("OnEvent", function(self) if self.hover then compTip(self) end end)
  r:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  r:SetScript("OnClick", compClick)
  return r
end
local function fillComponent(r, id, have, need)
  local n, q = itemName(id)
  local spell = ns.RecipeSpellOfItem(id)
  r.id, r.recipe, r.buyN = id, spell and ns:RecipeBySpell(spell) and spell or false, false
  r.icon:SetTexture(itemIcon(id))
  r.name:SetText(n .. (r.recipe and "  |cff8a8a8a›|r" or "")); r.name:SetTextColor(rgb(ns.QTEXT[q] or QCOLOR[1]))
  r.num:SetText((have >= need and "|cff4dff66" or "|cffff6b61") .. have .. "|r / " .. need)
  r.num:SetTextColor(rgb(skin().text))
  r:Restyle(); r:Show()
end

-- Chuchoter à un artisan : la discussion s'ouvre avec le message prêt, c'est toi qui l'envoies (Entrée)
local function whisper(full, e)
  local who = ns.ShortName(full)
  local ask = ns.Tr("Salut ! Tu peux me fabriquer :") .. " " .. (recipeLink(e) or ns:RecipeTitle(e)) .. " ?"
  ns.WhisperReady(who, ask)
end
local function memberRow(d, i)
  local m = d.members[i]
  if m then return m end
  m = CreateFrame("Frame", nil, d.guild)
  m:SetSize(RIGHT_W - 24, 26)
  m.say = makeButton(m, "Chuchoter", 82, 22, nil, "secondary"); m.say:SetPoint("RIGHT", 0, 0)
  m.name = text(m, "GameFontHighlight", 12); m.name:SetPoint("LEFT", 0, 0); m.name:SetPoint("RIGHT", m.say, "LEFT", -6, 0); m.name:SetWordWrap(false)
  d.members[i] = m
  return m
end

-- Description d'un objet telle que le jeu l'écrit (son infobulle, sans le nom) ; nil : pas encore reçue
local SKIP = {}
for _, k in ipairs({ "SellPrice", "Blank", "Separator" }) do
  local id = Enum and Enum.TooltipDataLineType and Enum.TooltipDataLineType[k]
  if id then SKIP[id] = true end
end
local function gameText(item)
  local f = C_TooltipInfo and (C_TooltipInfo.GetItemByID or C_TooltipInfo.GetHyperlink)
  local ok, data = pcall(f or function() end, C_TooltipInfo and C_TooltipInfo.GetItemByID and item or ("item:" .. item))
  if not (ok and type(data) == "table" and type(data.lines) == "table") then return nil end
  local out = {}
  for i, l in ipairs(data.lines) do
    if i > 1 and type(l) == "table" and not SKIP[l.type or false] then
      if l.leftText == nil and TooltipUtil and TooltipUtil.SurfaceArgs then pcall(TooltipUtil.SurfaceArgs, l) end
      local a, b = l.leftText, l.rightText
      if ns.isStr(a) and a:gsub("%s", "") ~= "" and a ~= RETRIEVING_ITEM_INFO then
        local c = type(l.leftColor) == "table" and l.leftColor
        if c and ns.isNum(c.r) and ns.isNum(c.g) and ns.isNum(c.b) and not a:find("|c", 1, true) and (c.r < 0.95 or c.g < 0.95 or c.b < 0.95) then
          a = string.format("|cff%02x%02x%02x%s|r", math.floor(c.r * 255 + 0.5), math.floor(c.g * 255 + 0.5), math.floor(c.b * 255 + 0.5), a)
        end
        out[#out + 1] = a .. (ns.isStr(b) and b ~= "" and (" · " .. b) or "")
        if #out == 16 then break end
      end
    end
  end
  return #out > 0 and table.concat(out, "\n") or nil
end

-- Ce que fait la recette : la description du jeu (effet de l'enchantement, infobulle de l'objet) ; à défaut, ce que
-- l'addon en sait. Pour une pièce d'équipement, le gain pour ta spé en plus.
local function effectText(e)
  local out = {}
  local d = e.item and ns.DBItem(e.item)
  local game = e.item and gameText(e.item)
  if game then
    out[1] = game
    if d and d.loc and ns.PersoLoaded() then
      local okG, gain, pct = pcall(ns.RecipeGain, ns, e.r)
      if okG and gain then out[2] = string.format("|cff4dff66+%.1f pour ta spé (+%.0f %%)|r", gain, pct or 0) end
    end
    return table.concat(out, "\n")
  end
  local use = not (d and d.loc) and useLevel(e)
  if d and d.loc then
    local slot = WEAPON_LOC_NAMES[d.loc] or (slotsOf(d.loc) and ns.SLOT_NAMES[slotsOf(d.loc)[1]])
    out[#out + 1] = (slot and (slot .. " · ") or "") .. "niveau d'objet " .. d.ilvl .. (d.req > 1 and (" · niveau " .. d.req .. " requis") or "")
    local ok, st = pcall(ns.EnchantStatsText, ns, { stats = d.stats })
    if ok and ns.isStr(st) and st ~= "" then out[#out + 1] = st end
    if ns.PersoLoaded() then
      local okG, gain, pct = pcall(ns.RecipeGain, ns, e.r)
      if okG and gain then out[#out + 1] = string.format("|cff4dff66+%.1f pour ta spé (+%.0f %%)|r", gain, pct or 0) end
    end
  end
  local short = not e.item and ns:RecipeShort(e)
  if short and short ~= ns.RecipeCategory(e) then out[#out + 1] = "|cff4dff66" .. short .. "|r" end
  local full = ns:RecipeEffect(e)
  if full and full ~= short then out[#out + 1] = full end
  if use then out[#out + 1] = "Niveau " .. use .. " requis" end
  return table.concat(out, "\n")
end

local function buildDetailPanel(v)
  local d = CreateFrame("Frame", nil, v)
  d:SetPoint("TOPLEFT", RIGHT_X, 0); d:SetSize(BODY_W - RIGHT_X, VIEW_H)
  d.scroll = 0
  local sf = CreateFrame("ScrollFrame", nil, d)
  sf:SetPoint("TOPLEFT", 0, 0); sf:SetSize(RIGHT_W, VIEW_H)
  local c = CreateFrame("Frame", nil, sf); c:SetSize(RIGHT_W, 10)
  sf:SetScrollChild(c)
  d.sf, d.c, d.h = sf, c, 0
  function d:Scroll(y)
    self.scroll = math.max(0, math.min(y, self.h - VIEW_H))
    if self.sf.SetVerticalScroll then self.sf:SetVerticalScroll(self.scroll) end
    self.bar:Set(self.scroll, VIEW_H, self.h)
  end
  d.sf = sf
  d.bar = slimBar(d, VIEW_H - 8, function(y) d:Scroll(y) end); d.bar:SetPoint("TOPRIGHT", 2, -4)
  d:EnableMouseWheel(true)
  d:SetScript("OnMouseWheel", function(self, delta) self:Scroll(self.scroll - delta * 50) end)

  -- Bandeau : icône (infobulle complète au survol), nom, catégorie, étoile des favoris
  local hb = CreateFrame("Button", nil, c); hb:SetSize(44, 44); hb:SetPoint("TOPLEFT", 0, 0)
  hb.tex = icon(hb, 44); hb.tex:SetAllPoints()
  hb:SetScript("OnEnter", function(self) if d.e then tip(self, d.e.item, d.e.spell) end end)
  hb:SetScript("OnLeave", hideTip)
  hb:SetScript("OnClick", function() if d.e and IsModifiedClick and IsModifiedClick("CHATLINK") then linkInChat(recipeLink(d.e)) end end)
  d.icon = hb
  d.star = CreateFrame("Button", nil, c); d.star:SetSize(30, 30); d.star:SetPoint("TOPRIGHT", -2, -6)
  d.star.tex = mark(d.star, "star", 22); d.star.tex:SetPoint("CENTER")
  d.star:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    ns.TrAdd(GameTooltip, d.e and ns:RecipeFavorite(d.e) and "Retirer des favoris" or "Ajouter aux favoris", 1, 1, 1); GameTooltip:Show()
  end)
  d.star:SetScript("OnLeave", hideTip)
  d.star:SetScript("OnClick", function() if d.e then ns:ToggleRecipeFavorite(d.e); hideTip(); again() end end)
  d.name = text(c, "GameFontNormalLarge", 16, "bold"); d.name:SetPoint("TOPLEFT", 54, -3); d.name:SetWidth(RIGHT_W - 54 - 38)
  if d.name.SetMaxLines then d.name:SetMaxLines(2) end
  d.cat = text(c, "GameFontHighlightSmall", 11); d.cat:SetPoint("TOPLEFT", d.name, "BOTTOMLEFT", 0, -5); d.cat:SetWidth(RIGHT_W - 54 - 38)

  -- Dans l'ordre : ce que ça fait, ce qu'il faut, qui peut la faire, comment l'obtenir
  d.info = panel(c, "Comment l'obtenir"); d.lines = {}
  d.effect = panel(c, "Description"); d.effect.body = text(d.effect, "GameFontHighlight", 12); d.effect.body:SetPoint("TOPLEFT", 12, -32); d.effect.body:SetWidth(RIGHT_W - 24)
  if d.effect.body.SetSpacing then d.effect.body:SetSpacing(3) end
  d.comps = panel(c, "Composants"); d.compRows = {}
  d.guild = panel(c, "Dans ta guilde"); d.members = {}
  d.guild.note = text(d.guild, "GameFontHighlightSmall", 12); d.guild.note:SetWidth(RIGHT_W - 24); pcall(d.guild.note.SetSpacing, d.guild.note, 3) -- (lignes aérées : elles se touchaient, 24/12/2026)
  d.guild.off = makeButton(d.guild, "", 120, 22, function() ns.db.craftOffline = not ns.db.craftOffline; drawDetail(v) end, "ghost")
  d.guild.off:SetPoint("TOPRIGHT", -6, -6)

  -- Quantité et ajout à la liste de courses
  local q = CreateFrame("Frame", nil, d.comps); q:SetSize(RIGHT_W - 24, 26)
  d.qty = 1
  q.edit = quantityBox(q, 40, function(n) d.qty = math.min(999, n); q.edit:SetText(d.qty) end)
  q.less = makeButton(q, "−", 24, 24, function() q.edit:ClearFocus(); d.qty = math.max(1, d.qty - 1); q.edit:SetText(d.qty) end)
  q.more = makeButton(q, "+", 24, 24, function() q.edit:ClearFocus(); d.qty = math.min(999, d.qty + 1); q.edit:SetText(d.qty) end)
  q.less:SetPoint("LEFT", 0, 0); q.edit:SetPoint("LEFT", q.less, "RIGHT", 4, 0); q.more:SetPoint("LEFT", q.edit, "RIGHT", 4, 0)
  q.add = makeButton(q, "+ Liste de courses", 124, 24, function()
    if q.edit.HasFocus and q.edit:HasFocus() == true then q.edit:ClearFocus() end
    if d.e then ns:CraftListAdd(d.e.spell, d.qty); d.qty = 1; again() end
  end, "primary")
  q.add:SetPoint("LEFT", q.more, "RIGHT", 10, 0)
  q.note = text(q, "GameFontHighlightSmall", 11); q.note:SetPoint("LEFT", q.add, "RIGHT", 8, 0)
  d.q = q
  return d
end

drawDetail = function(v)
  local d = v.right
  local st = LIVE[side()]
  local e = st.sel and ns:RecipeBySpell(st.sel)
  if not e then d:Hide() return end
  if d.e ~= e then d.qty = 1 end
  d.e = e
  local s, a = skin(), accent()
  local ranks = ns:MyProfessionRanks()
  local who, mine = ns:RecipeKnowers(e), ns:RecipeKnown(e, ranks)
  -- Bandeau
  local n, col = nameOf(e)
  d.icon.tex:SetTexture(ns:RecipeIcon(e))
  d.name:SetText(n); d.name:SetTextColor(rgb(e.item and col or s.text))
  d.cat:SetText(ns.RecipeLineLabel(e.line) .. " · " .. ns.RecipeCategory(e) .. (mine and " · |cff4dff66Tu la connais|r" or ""))
  d.cat:SetTextColor(rgb(s.muted))
  if ns:RecipeFavorite(e) then d.star.tex:SetVertexColor(1, 0.82, 0.15) else d.star.tex:SetVertexColor(0.4, 0.42, 0.46) end
  local function strH(fs, min) local h = fs:GetStringHeight(); return math.max(min, ns.isNum(h) and h > 0 and h or min) end
  local y = math.max(48, 3 + strH(d.name, 16) + 5 + strH(d.cat, 12)) + 10

  -- Comment l'obtenir (posé après les autres encadrés, plus bas)
  local lines = {}
  lines[#lines + 1] = { "Compétence", e.skill > 0 and (e.skill .. " pour l'apprendre") or "connue d'office" }
  -- (couleur de la recette dans la fenêtre de métier : tes chances de gagner un point en la fabriquant)
  if e.gr > 0 then
    local t = {}
    if e.y < e.g then t[#t + 1] = "|cffffdb1ajaune à " .. e.y .. "|r" end
    if e.g < e.gr then t[#t + 1] = "|cff40bf40verte à " .. e.g .. "|r" end
    t[#t + 1] = (e.gr <= e.skill) and "|cff9a9a9ane fait gagner aucun point|r" or ("|cff9a9a9agrise à " .. e.gr .. " (plus de point)|r")
    lines[#lines + 1] = { ns.FrEn("Points", "Skill-ups"), table.concat(t, " · ") }
  end
  if (e.lvl or 0) > 0 then lines[#lines + 1] = { "Ton niveau", "niveau " .. e.lvl .. " requis" } end
  local tools = ns.RecipeToolsText and ns.RecipeToolsText(e.spell)
  if tools then lines[#lines + 1] = { "Il faut", tools } end
  for _, x in ipairs(ns:RecipeSources(e)) do lines[#lines + 1] = x end
  local alts = ns:RecipeAlts(e)
  if #alts > 0 then lines[#lines + 1] = { "Tes persos", table.concat(alts, ", ") } end
  for _, l in ipairs(d.lines) do l:Hide() end
  local iy = 32
  for i, x in ipairs(lines) do
    local l = detailLine(d, i)
    l.way = x.way or false
    l.k:SetText(x[1]); l.v:SetText(x[2] .. (x.way and "  |cff8a8a8a›|r" or ""))
    l.k:SetTextColor(rgb(s.muted)); l.v:SetTextColor(rgb(s.text))
    local h = strH(l.v, 14)
    l:SetHeight(h); l:ClearAllPoints(); l:SetPoint("TOPLEFT", 12, -iy); l:Show()
    iy = iy + h + 6
  end

  -- Description
  local eff = effectText(e)
  if eff ~= "" then
    d.effect:Restyle(); d.effect.body:SetText(eff); d.effect.body:SetTextColor(rgb(s.text))
    local h = 32 + strH(d.effect.body, 14) + 12
    d.effect:SetHeight(h); d.effect:ClearAllPoints(); d.effect:SetPoint("TOPLEFT", 0, -y); d.effect:Show()
    y = y + h + 10
  else d.effect:Hide() end

  -- Composants
  for _, r in ipairs(d.compRows) do r:Hide() end
  if #e.reag > 0 then
    local total, unknown, cy, k = 0, 0, 32, 0
    for i = 1, #e.reag, 2 do
      k = k + 1
      local id, need = e.reag[i], e.reag[i + 1]
      local r = d.compRows[k]
      if not r then r = componentRow(d.comps, RIGHT_W - 20, 30); d.compRows[k] = r end
      r:ClearAllPoints(); r:SetPoint("TOPLEFT", 10, -cy); cy = cy + 33
      fillComponent(r, id, ns:OwnedCount(id), need)
      local u = ns:ItemCost(id).unit
      if u then total = total + u * need else unknown = unknown + 1 end
    end
    d.comps:Restyle()
    d.comps.title:SetText(e.made > 1 and ("Composants pour " .. e.made) or "Composants")
    -- Bénéfice : vente à l'hôtel des ventes (commission et dépôt déduits) moins le coût des composants
    local profit
    local sale = e.item and unknown == 0 and total > 0 and ns:AHPrice(e.item)
    if sale then
      local net = (sale * (1 - ns.AHCutRate()) - (ns:AHDepositFor(e.item) or 0)) * math.max(1, e.made or 1)
      local g = math.floor(net - total + 0.5)
      profit = "  ·  " .. (g >= 0 and ("|cff4dff66" .. ns.FrEn("bénéfice", "profit") .. " " .. ns.MoneyText(g) .. "|r") or ("|cffff6666" .. ns.FrEn("perte", "loss") .. " " .. ns.MoneyText(-g) .. "|r"))
    end
    d.comps.right:SetText((total > 0 and ((unknown > 0 and "au moins " or "environ ") .. ns.MoneyText(math.floor(total + 0.5))) or "prix inconnus") .. (profit or ""))
    local q = d.q
    q:ClearAllPoints(); q:SetPoint("TOPLEFT", 12, -cy - 5)
    q.edit:Restyle(); q.less:Restyle(); q.more:Restyle(); q.add:Restyle()
    q.edit:SetText(d.qty)
    local inList, can = ns:CraftListGet(e.spell), ns:RecipeCraftable(e)
    q.note:SetText(inList > 0 and (inList .. " dans ta liste") or can > 0 and ("de quoi en faire |cff4dff66" .. can .. "|r") or "")
    q.note:SetTextColor(rgb(s.muted))
    d.comps:SetHeight(cy + 40); d.comps:ClearAllPoints(); d.comps:SetPoint("TOPLEFT", 0, -y); d.comps:Show()
    y = y + cy + 40 + 10
  else d.comps:Hide() end

  -- Membres de la guilde qui la connaissent : connectés d'abord
  for _, m in ipairs(d.members) do m:Hide() end
  if IsInGuild and IsInGuild() then
    local g = d.guild
    local roster, me = ns:GuildRoster(), ns.GuildMe()
    local chars = ns:MyChars()
    local on, off = {}, {}
    for _, name in ipairs(who) do
      local r = roster[name]
      local x = { name = name, r = r or {}, me = name == me or chars[name] ~= nil }
      if (r and r.online) or name == me then on[#on + 1] = x else off[#off + 1] = x end
    end
    local function byName(l, b) return l.name < b.name end
    table.sort(on, byName); table.sort(off, byName)
    local showOff = ns.db.craftOffline and true or false
    g.title:SetText("Dans ta guilde" .. (#who > 0 and (" (" .. #who .. ")") or ""))
    g.off.text:SetText(showOff and "Masquer hors ligne" or "Afficher hors ligne")
    if #off > 0 then g.off:Show(); g.off:Restyle() else g.off:Hide() end
    local gy, k = 34, 0
    local function put(x, online)
      k = k + 1
      if k > 30 then return end
      local m = memberRow(d, k)
      local members = ns:GuildMembersAndMe()
      local class = x.r.class or (members[x.name] and members[x.name].class)
      local lvl = x.r.level or (members[x.name] and members[x.name].level)
      m.name:SetText(ns.ShortName(x.name) .. "|cff9a9a9a" .. (x.me and " (toi)" or "") .. (lvl and (" · niv. " .. lvl) or "")
        .. (online and ns.isStr(x.r.zone) and x.r.zone ~= "" and (" · " .. x.r.zone) or "") .. "|r")
      m.name:SetTextColor(rgb(readable(classColor(class)) or s.text))
      m:SetAlpha(online and 1 or 0.55)
      if online and not x.me then
        m.say:SetScript("OnClick", function() whisper(x.name, e) end); m.say:Restyle(); m.say:Show()
      else m.say:Hide() end
      m:ClearAllPoints(); m:SetPoint("TOPLEFT", 12, -gy); m:Show(); gy = gy + 27
    end
    for _, x in ipairs(on) do put(x, true) end
    if showOff then for _, x in ipairs(off) do put(x, false) end end
    local note
    if #who == 0 then
      note = mine and ns.FrEn("Personne d'autre dans la guilde ne l'a encore partagée.", "Nobody else in the guild has shared it yet.") or "Personne ne la connaît encore."
      local able = ns:RecipeLearners(e)
      if #able > 0 then
        local t = {}
        for i = 1, math.min(4, #able) do t[i] = able[i].name .. " (" .. able[i].rank .. ")" end
        note = note .. "\nAssez avancé pour l'apprendre : " .. table.concat(t, ", ") .. (#able > 4 and (" + " .. (#able - 4)) or "")
      end
      note = note .. "\nLes recettes d'un membre arrivent quand il ouvre sa fenêtre de métier avec l'addon."
    elseif not showOff and #off > 0 then note = (#on == 0 and "Personne en ligne · " or "+ ") .. #off .. " hors ligne" end
    g.note:SetText(note or ""); g.note:SetTextColor(rgb(s.muted))
    if note then
      g.note:ClearAllPoints(); g.note:SetPoint("TOPLEFT", 12, -gy)
      gy = gy + strH(g.note, 14) + 6
    end
    g:Restyle(#on > 0 and { 0.2, 0.5, 0.27 } or nil) -- (bord vert : quelqu'un peut la faire maintenant)
    g:SetHeight(gy + 8); g:ClearAllPoints(); g:SetPoint("TOPLEFT", 0, -y); g:Show()
    y = y + gy + 8 + 10
  else d.guild:Hide() end

  d.info:Restyle(); d.info:SetHeight(iy + 6); d.info:ClearAllPoints(); d.info:SetPoint("TOPLEFT", 0, -y)
  y = y + iy + 6 + 10

  d.h = y
  d.c:SetHeight(math.max(10, y))
  d:Show()
  d:Scroll(d.scroll or 0)
end

---------------------------------------------------------------------------
-- Liste de courses
---------------------------------------------------------------------------
local LIST_N, LIST_ROW = 11, 44

-- Bouton d'une ligne de la liste de courses : « Fabriquer N » (fenêtre du métier ouverte, de quoi le faire), sinon
-- « Ouvrir » (recette à toi, métier fermé) ; caché sinon. Un clic = un lancement, jamais en combat.
local function goButton(parent)
  local g = makeButton(parent, "", 96, 22, function(self)
    if InCombatLockdown and InCombatLockdown() then return end
    local e, T = self.e, C_TradeSkillUI
    if not (e and T) then return end
    if self.n then pcall(T.CraftRecipe, e.spell, self.n)
    else pcall(T.OpenTradeSkill, e.line) end
    C_Timer.After(1, function() if ns._DrawCraftList then ns._DrawCraftList() end end)
  end, "secondary")
  g.e, g.n = false, false
  return g
end
-- e : la recette ; want : combien en fabriquer au plus. Rend vrai si le bouton est montré.
local function setGo(g, e, want)
  g.e, g.n = e or false, false
  if not (e and want and want > 0 and ns:RecipeKnown(e)) then g:Hide() return false end
  if ns.TradeSkillOpenFor and ns.TradeSkillOpenFor(e.line) then
    local can = math.min(want, ns:RecipeCraftable(e, true))
    if can <= 0 then g:Hide() return false end
    g.n = can
    g:SetLabel(ns.FrEn("Fabriquer " .. can, "Craft " .. can)); g.tip = ns.FrEn("Lance " .. can .. " fabrication" .. (can > 1 and "s" or ""), "Starts " .. can .. " craft" .. (can > 1 and "s" or ""))
  else
    g:SetLabel(ns.FrEn("Ouvrir", "Open")); g.tip = ns.FrEn("Ouvre " .. ns.RecipeLineLabel(e.line) .. " pour le fabriquer", "Opens " .. ns.RecipeLineLabel(e.line) .. " to craft it")
  end
  g:Restyle(); g:Show()
  return true
end

local function craftRow(l, i)
  local r = CreateFrame("Button", nil, l)
  r:SetSize(CRAFT_W - 12, LIST_ROW - 4); r:SetPoint("TOPLEFT", 0, -62 - (i - 1) * LIST_ROW)
  r.box = box(r, "BACKGROUND", 6)
  r.icon = icon(r, 28); r.icon:SetPoint("LEFT", 7, 0)
  r.del = makeButton(r, "×", 24, 24, function() if r.spell then ns:CraftListSet(r.spell, 0); again() end end, "ghost"); r.del:SetPoint("RIGHT", -4, 0)
  r.del.tip = "Retirer de la liste"
  r.more = makeButton(r, "+", 24, 24, function() if r.spell then ns:CraftListAdd(r.spell, 1); again() end end); r.more:SetPoint("RIGHT", r.del, "LEFT", -2, 0)
  -- La recette est retenue au début de la saisie : la ligne peut en montrer une autre entre-temps (défilement, retrait)
  r.edit = quantityBox(r, 38, function(n)
    local spell = r.edit.spell
    r.edit.spell = false
    local had = spell and ns:CraftListGet(spell) or 0
    if had > 0 and n ~= had then ns:CraftListSet(spell, n) end
    again()
  end)
  r.edit.spell = false
  r.edit:SetScript("OnEditFocusGained", function(self) self.spell = r.spell end)
  r.edit:SetPoint("RIGHT", r.more, "LEFT", -4, 0)
  r.less = makeButton(r, "−", 24, 24, function() if r.spell then ns:CraftListAdd(r.spell, -1); again() end end); r.less:SetPoint("RIGHT", r.edit, "LEFT", -4, 0)
  r.go = goButton(r); r.go:SetPoint("RIGHT", r.less, "LEFT", -8, 0)
  r.name = text(r, "GameFontHighlight", 12, "medium"); r.name:SetPoint("TOPLEFT", r.icon, "TOPRIGHT", 8, 0); r.name:SetWordWrap(false)
  r.sub = text(r, "GameFontHighlightSmall", 11); r.sub:SetPoint("TOPLEFT", r.name, "BOTTOMLEFT", 0, -2); r.sub:SetWordWrap(false)
  -- Le nom va jusqu'au bouton « Fabriquer » quand il est là, sinon jusqu'aux boutons de quantité
  function r:Fit(go)
    local to = go and self.go or self.less
    self.name:SetPoint("RIGHT", to, "LEFT", -8, 0); self.sub:SetPoint("RIGHT", to, "LEFT", -8, 0)
  end
  r:Fit(false)
  r.hover, r.spell = false, false
  function r:Restyle() self.box:SetColors(self.hover and skin().hover or skin().row, skin().border) end
  r:SetScript("OnEnter", function(self)
    self.hover = true; self:Restyle()
    if self.e then tip(self, self.e.item, self.e.spell, self.canMake and { "Clic : voir la recette", ns.FrEn("Clic droit : en fabriquer " .. self.canMake, "Right-click: craft " .. self.canMake) } or { "Clic : voir la recette" }) end
  end)
  r:SetScript("OnLeave", function(self) self.hover = false; self:Restyle(); hideTip() end)
  -- Clic droit, fenêtre du métier ouverte et composants réunis : la fabrication part (un clic = un lancement)
  r:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  r:SetScript("OnClick", function(self, btn)
    if btn == "RightButton" and self.canMake and self.spell then
      if not (InCombatLockdown and InCombatLockdown()) then pcall(C_TradeSkillUI.CraftRecipe, self.spell, self.canMake) end
      return
    end
    if self.spell then showRecipe(self.spell) end
  end)
  r.e, r.canMake = false, false
  return r
end

-- Envoi de la liste : toujours à ta demande, un choix dans le menu = un envoi
local function sendMenu(anchor)
  local entries = {}
  if IsInGuild and IsInGuild() then entries[#entries + 1] = { "GUILD", "À la guilde" } end
  if IsInRaid and IsInRaid() == true then entries[#entries + 1] = { "RAID", "Au raid" }
  elseif IsInGroup and IsInGroup() == true then entries[#entries + 1] = { "PARTY", "Au groupe" } end
  -- Joueur ciblé : prénom et nom (deuxième valeur de UnitName sur Forever)
  local full
  if UnitExists and UnitExists("target") and UnitIsPlayer and UnitIsPlayer("target") and not ns.IsMe("target") then
    local first, last = UnitName("target")
    if ns.isStr(first) and first ~= "" then full = (ns.isStr(last) and last ~= "") and (first .. " " .. last) or first end
  end
  if full then entries[#entries + 1] = { "WHISPER", "En privé à " .. full } end
  if #entries == 0 then return ns.Notice("Personne à qui l'envoyer : rejoins un groupe ou cible un joueur.") end
  ns._OpenChoiceMenu(anchor, entries, function(ch) ns:SendCraftList(ch, ch == "WHISPER" and full or nil) end)
end

local function buildList(v)
  local l = CreateFrame("Frame", nil, v); l:SetAllPoints(v)
  l.crafts, l.mats = {}, {}
  l.sum = text(l, "GameFontHighlight", 13, "medium"); l.sum:SetPoint("TOPLEFT", 0, -7)
  l.clear = makeButton(l, "Vider", 70, 26, function()
    if l.armed then l.armed = false; ns:CraftListClear(); again()
    else
      l.armed = true; l.clear.text:SetText("Confirmer ?")
      C_Timer.After(4, function() if l.armed then l.armed = false; l.clear.text:SetText("Vider") end end)
    end
  end)
  l.armed = false
  l.clear:SetPoint("TOPRIGHT", 0, 0)
  l.send = makeButton(l, "Envoyer…", 84, 26, function(self) sendMenu(self) end); l.send:SetPoint("RIGHT", l.clear, "LEFT", -6, 0)
  l.send.tip = "Envoie la liste et ses composants dans la discussion"
  l.copy = makeButton(l, "Copier", 74, 26, function()
    ns:ShowText("Liste de courses", "Ctrl+C pour copier, puis colle où tu veux (Discord, notes…)", ns:CraftListText())
  end); l.copy:SetPoint("RIGHT", l.send, "LEFT", -6, 0)
  l.track = makeButton(l, "Suivi à l'écran", 110, 26, function() if ns.ToggleCraftTracker then ns:ToggleCraftTracker(); again() end end); l.track:SetPoint("RIGHT", l.copy, "LEFT", -6, 0)
  l.track.tip = "Petite fenêtre avec les composants qui manquent, mise à jour quand tu en ramasses"
  l.subs = makeButton(l, "+ Ce que je sais faire", 150, 26, function()
    for _, x in ipairs(l.subs.list or {}) do ns:CraftListAdd(x.spell, x.n) end
    again()
  end, "secondary")
  l.subs:SetPoint("RIGHT", l.track, "LEFT", -6, 0); l.subs.list = {}
  l.subs.tip = "Les composants qui manquent et que tu sais fabriquer (barres à fondre, étoffes…) : leur recette rejoint la liste, avec ses matières"
  l.hCraft = text(l, "GameFontNormal", 13, "bold"); l.hCraft:SetPoint("TOPLEFT", 0, -40); l.hCraft:SetText("À fabriquer")
  l.hMat = text(l, "GameFontNormal", 13, "bold"); l.hMat:SetPoint("TOPLEFT", MAT_X, -40); l.hMat:SetText("Composants")
  l.empty = text(l, "GameFontHighlight", 13); l.empty:SetPoint("TOPLEFT", 0, -34); l.empty:SetWidth(BODY_W - 60)
  if l.empty.SetSpacing then l.empty:SetSpacing(4) end
  l.offC, l.offM = 0, 0
  l.barC = slimBar(l, LIST_N * LIST_ROW, function(y) l.offC = y; ns._DrawCraftList() end); l.barC:SetPoint("TOPLEFT", CRAFT_W - 10, -62)
  l.barM = slimBar(l, LIST_N * LIST_ROW, function(y) l.offM = y; ns._DrawCraftList() end); l.barM:SetPoint("TOPLEFT", BODY_W - 8, -62)
  function l:Tall() self.barC:SetLong(LIST_N * LIST_ROW); self.barM:SetLong(LIST_N * LIST_ROW) end
  l:EnableMouseWheel(true)
  l:SetScript("OnMouseWheel", function(self, delta)
    local x, sc, left = (GetCursorPosition()), self:GetEffectiveScale(), self:GetLeft()
    local onMats = ns.isNum(x) and ns.isNum(sc) and sc > 0 and ns.isNum(left) and (x / sc - left) > MAT_X - 8
    if onMats then self.offM = self.offM - delta else self.offC = self.offC - delta end
    ns._DrawCraftList()
  end)
  return l
end

local MAT_ROW = 40
local MAT_N = math.floor(LIST_N * LIST_ROW / MAT_ROW)
local function drawList(v)
  local l = v.list
  -- (autant de lignes que la hauteur de la fenêtre en montre)
  LIST_N = math.max(5, math.floor((VIEW_H - 108) / LIST_ROW)); MAT_N = math.floor(LIST_N * LIST_ROW / MAT_ROW)
  l:Tall()
  for i = LIST_N + 1, #l.crafts do l.crafts[i]:Hide() end
  for i = MAT_N + 1, #l.mats do l.mats[i]:Hide() end
  local s, a = skin(), accent()
  local list, idx = {}, ns:GuildRecipeIndex()
  for _, x in ipairs(ns:CraftList()) do
    local e = ns:RecipeBySpell(x.s)
    if e then list[#list + 1] = { e = e, n = x.n } end
  end
  local tot = ns:CraftListTotals()
  local has = #list > 0
  -- Ce qui manque et que tu sais faire toi-même (barres à fondre…) : ses matières, et un bouton pour l'ajouter à la liste
  local makeable, make = ns:CraftListMakeable(tot), {}
  for _, x in ipairs(makeable) do
    local parts = {}
    for i = 1, #x.e.reag, 2 do parts[#parts + 1] = x.e.reag[i + 1] * x.n .. " × " .. (itemName(x.e.reag[i])) end
    make[x.item] = table.concat(parts, ", ")
  end
  l.subs:SetShown(has and #makeable > 0); l.subs.list = makeable
  if l.subs:IsShown() then l.subs:Restyle() end
  for _, b in ipairs({ l.clear, l.send, l.copy, l.hCraft, l.hMat }) do if has then b:Show() else b:Hide() end end
  for _, b in ipairs({ l.clear, l.send, l.copy, l.track }) do b:Restyle() end
  if has and ns.ToggleCraftTracker then l.track:Show(); l.track:SetActive(ns.CraftTrackerShown and ns:CraftTrackerShown()) else l.track:Hide() end
  l.hCraft:SetTextColor(rgb(s.text)); l.hMat:SetTextColor(rgb(s.text)); l.empty:SetTextColor(rgb(s.muted)); l.sum:SetTextColor(rgb(s.text))
  if not has then
    l.sum:SetText("Ta liste de courses est vide.")
    l.empty:SetText("Choisis une recette dans « Recettes », règle la quantité et clique sur « + Liste de courses » (ou clic droit sur une recette).\n\nTu verras ici le total des composants pour toutes tes fabrications, ce que tu as déjà et ce qu'il te manque. Tu peux ensuite envoyer la liste à ta guilde.")
    l.empty:Show()
  else
    l.empty:Hide()
    local cost = tot.cost > 0 and (" · à acheter : " .. (tot.unknown > 0 and "au moins " or "environ ") .. ns.MoneyText(math.floor(tot.cost + 0.5))) or ""
    l.sum:SetText(tot.missing == 0 and "|cff4dff66Tu as tous les composants.|r"
      or (tot.missing .. " composant" .. (tot.missing > 1 and "s" or "") .. " à trouver sur " .. #tot.mats .. cost))
  end
  l.offC = math.max(0, math.min(l.offC, #list - LIST_N)); l.offM = math.max(0, math.min(l.offM, #tot.mats - MAT_N))
  local roster = ns:GuildRoster()
  for i = 1, LIST_N do
    local x, r = list[l.offC + i], l.crafts[i]
    if x and not r then r = craftRow(l, i); l.crafts[i] = r end
    if x then
      local e = x.e
      local n, c = nameOf(e)
      r.e, r.spell = e, e.spell
      r.icon:SetTexture(ns:RecipeIcon(e)); r.name:SetText(n); r.name:SetTextColor(rgb(c))
      -- Qui peut la faire : toi, sinon les artisans de la guilde (en ligne d'abord)
      local on, off = {}, {}
      for _, w in ipairs(ns:RecipeKnowers(e, idx)) do
        local t = (roster[w] and roster[w].online or w == ns.GuildMe()) and on or off
        t[#t + 1] = ns.ShortName(w)
      end
      table.sort(on); table.sort(off)
      local names = {}
      for _, w in ipairs(on) do names[#names + 1] = "|cff4dff66" .. w .. "|r" end
      for _, w in ipairs(off) do names[#names + 1] = w end
      r.sub:SetText(#names > 0 and ("Par " .. table.concat(names, ", ", 1, math.min(4, #names)) .. (#names > 4 and (" +" .. (#names - 4)) or ""))
        or (ns:RecipeKnown(e) and "Tu la connais" or (ns.RecipeLineLabel(e.line) .. " · artisan inconnu")))
      -- Fenêtre du métier ouverte et de quoi la faire : clic droit pour fabriquer
      local can = ns.TradeSkillOpenFor and ns.TradeSkillOpenFor(e.line) and math.min(x.n, ns:RecipeCraftable(e, true)) or 0
      r.canMake = can > 0 and can or false
      if r.canMake then r.sub:SetText("|cff4dff66" .. ns.FrEn("Prête : clic droit pour en fabriquer " .. can, "Ready: right-click to craft " .. can) .. "|r") end
      r:Fit(setGo(r.go, e, x.n))
      r.sub:SetTextColor(rgb(s.muted))
      if not (r.edit.HasFocus and r.edit:HasFocus() == true) then r.edit:SetText(x.n) end
      r.edit:Restyle(); r.less:Restyle(); r.more:Restyle(); r.del:Restyle()
      r:Show(); r:Restyle()
    elseif r then r.spell, r.e, r.canMake = false, false, false; r:Hide() end
  end
  for i = 1, MAT_N do
    local m, r = tot.mats[l.offM + i], l.mats[i]
    if m and not r then
      r = componentRow(l, MAT_W - 12, MAT_ROW - 4); r:SetPoint("TOPLEFT", MAT_X, -62 - (i - 1) * MAT_ROW)
      r.name:ClearAllPoints(); r.name:SetPoint("TOPLEFT", r.icon, "TOPRIGHT", 8, 1); r.name:SetPoint("RIGHT", r.num, "LEFT", -8, 0)
      r.sub = text(r, "GameFontHighlightSmall", 11); r.sub:SetPoint("TOPLEFT", r.name, "BOTTOMLEFT", 0, -2); r.sub:SetWordWrap(false)
      -- Case « moi-même » : ce composant, tu le fabriques ; ses matières rejoignent la liste, en dessous
      r.mk = makeButton(r, "", 104, 22, function(self)
        if self.id then ns:CraftListSetMake(self.id, not self.on); if ns._DrawCraftList then ns._DrawCraftList() end end
      end, "ghost")
      r.mk:SetPoint("RIGHT", r.num, "LEFT", -10, 0)
      r.mk.tip = "Coche : tu le fabriques toi-même, ses matières rejoignent la liste"
      r.go = goButton(r); r.go:SetPoint("RIGHT", r.mk, "LEFT", -6, 0)
      l.mats[i] = r
    end
    if m then
      fillComponent(r, m.id, m.have + m.others, m.need)
      if m.craft then r.num:SetText("|cffffd100" .. (m.have + m.others) .. "|r / " .. m.need) end
      -- Arbre : les matières d'un composant que tu fabriques, en retrait sous lui
      r.icon:ClearAllPoints(); r.icon:SetPoint("LEFT", 5 + math.min(4, m.depth or 0) * 18, 0)
      r.buyN = m.miss > 0 and m.miss or false
      local t = {}
      if m.miss > 0 then t[1] = "il en manque " .. m.miss .. (m.unit and (" · " .. ns.MoneyText(math.floor(m.unit * m.miss + 0.5))) or "") end
      if m.miss > 0 and ns.MerchantSlot and ns.MerchantSlot(m.id) then t[1] = "|cff4dff66" .. ns.FrEn("le marchand en vend : clic pour acheter " .. m.miss, "the merchant sells it: click to buy " .. m.miss) .. "|r" end
      if m.craft then t[1] = "|cffffd100" .. ns.FrEn("tu en fabriques " .. m.craft, "you craft " .. m.craft) .. "|r" end
      if make[m.id] then t[#t + 1] = ns.FrEn("tu sais le faire : ", "you can make it: ") .. make[m.id] end
      if (m.bank or 0) > 0 then t[#t + 1] = ns.FrEn("dont " .. m.bank .. " en banque", m.bank .. " of them in your bank") end
      if m.others > 0 then t[#t + 1] = m.others .. " sur tes autres personnages" end
      local gb = ns.GuildBankCount and ns:GuildBankCount(m.id)
      if ns.isNum(gb) and gb > 0 then t[#t + 1] = gb .. " en banque de guilde" end
      -- Qui peut le fabriquer : toi, tes autres personnages, ta guilde
      local who = m.maker and ns:CraftListMakers(m.maker) or {}
      if #who > 0 then t[#t + 1] = ns.FrEn("par ", "by ") .. table.concat(who, ", ", 1, math.min(3, #who)) .. (#who > 3 and (" +" .. (#who - 3)) or "") end
      r.sub:SetText(#t > 0 and table.concat(t, " · ") or "complet"); r.sub:SetTextColor(rgb(s.muted))
      -- (une recette déjà dans « À fabriquer » : ses matières y sont déjà comptées, pas de case)
      local box = m.maker and ns:CraftListGet(m.maker.spell) == 0
      r.mk.id, r.mk.on = box and m.id or false, m.make and true or false
      if box then r.mk:SetLabel(ns._CheckBox(m.make) .. ns.Tr("moi-même")); r.mk:Restyle(); r.mk:Show() else r.mk:Hide() end
      local go = m.make and m.craft and setGo(r.go, m.maker, math.ceil(m.craft / math.max(1, m.maker.made or 1)))
      if not go then r.go:Hide() end
      local to = go and r.go or box and r.mk or r.num
      r.name:SetPoint("RIGHT", to, "LEFT", -8, 0); r.sub:SetPoint("RIGHT", to, "LEFT", -8, 0)
    elseif r then r:Hide() end
  end
  l.barC:Set(l.offC, LIST_N, #list); l.barM:Set(l.offM, MAT_N, #tot.mats)
end
ns._DrawCraftList = function() if hub and hub.craftView and hub.craftView.list:IsShown() then drawList(hub.craftView) end end -- (fenêtre pas encore ouverte : rien à redessiner)

---------------------------------------------------------------------------
-- La page
---------------------------------------------------------------------------
local function buildView()
  local v = CreateFrame("Frame", nil, hub.body)
  v:SetPoint("TOPLEFT", hub.body, "TOPLEFT", 0, LIST_TOP); v:SetSize(BODY_W, VIEW_H)
  v.left = CreateFrame("Frame", nil, v); v.left:SetPoint("TOPLEFT", 0, 12); v.left:SetSize(LEFT_W, VIEW_H)
  v.nav = {}
  v.navNote = text(v.left, "GameFontHighlightSmall", 10); v.navNote:SetPoint("BOTTOMLEFT", 8, 24); v.navNote:SetWidth(LEFT_W - 14)
  v.navSep = v.left:CreateTexture(nil, "ARTWORK"); v.navSep:SetTexture(WHITE); v.navSep:SetHeight(1)
  v.mid = CreateFrame("Frame", nil, v); v.mid:SetPoint("TOPLEFT", MID_X, 0); v.mid:SetSize(MID_W, VIEW_H)
  v.rows = {}
  v.mid:EnableMouseWheel(true)
  v.mid:SetScript("OnMouseWheel", function(_, delta) local st = LIVE[side()]; st.off = (st.off or 0) - delta * 2; drawRows(v) end)
  v.midBar = slimBar(v.mid, ROWS_N * ROW - 4, function(y) LIVE[side()].off = y; drawRows(v) end); v.midBar:SetPoint("TOPRIGHT", 1, ROWS_TOP)
  -- Recherche dans les recettes : nom, effet ou composant
  local sb = ns._SearchField(v.mid, MID_W - 12 - 96, "Nom, effet ou composant…", function() return v.mid:IsShown() end,
    function(q) setQuery(q); LIVE[side()].off = 0; again() end)
  sb:SetPoint("TOPLEFT", 0, 0)
  v.search = sb
  v.filter = makeButton(v.mid, "Filtrer ▾", 88, 28, function(self)
    local s = saved()
    local entries = { { header = "Afficher" } }
    for _, f in ipairs(FILTERS) do entries[#entries + 1] = { f[1], f[2], on = filterOf() == f[1] } end
    entries[#entries + 1] = { header = "Trier" }
    for _, f in ipairs(SORTS) do entries[#entries + 1] = { "sort:" .. f[1], f[2], on = (s.sort or "cat") == f[1] } end
    ns._OpenChoiceMenu(self, entries, function(k)
      local so = k:match("^sort:(.+)$")
      if so then s.sort = so else s.filter = k end
      LIVE[side()].off = 0
      again()
    end)
  end)
  v.filter:SetPoint("TOPRIGHT", -12, 0)
  v.legend = CreateFrame("Frame", nil, v.mid); v.legend:SetPoint("BOTTOMLEFT", 0, 0); v.legend:SetSize(MID_W, 16)
  v.legend.a = text(v.legend, "GameFontHighlightSmall", 11); v.legend.a:SetPoint("LEFT", 2, 0)
  v.legend.a:SetText("À droite : compétence demandée, puis qui sait la faire (|cff5cd973en vert|r : disponible)")
  v.none = text(v.mid, "GameFontHighlight", 12); v.none:SetPoint("TOPLEFT", 4, ROWS_TOP - 8); v.none:SetWidth(MID_W - 24)
  if v.none.SetSpacing then v.none:SetSpacing(4) end
  v.right = buildDetailPanel(v)
  v.list = buildList(v)
  return v
end

local function view(parts)
  local k = side()
  measure()
  hub.craftViews[k] = hub.craftViews[k] or buildView()
  hub.craftView = hub.craftViews[k]
  local v = hub.craftView
  hub.kept = v
  if v:GetHeight() ~= VIEW_H then
    v:SetHeight(VIEW_H); v.left:SetHeight(VIEW_H); v.mid:SetHeight(VIEW_H); v.right:SetHeight(VIEW_H); v.right.sf:SetHeight(VIEW_H)
    v.right.bar:SetLong(VIEW_H - 8); v.midBar:SetLong(ROWS_N * ROW - 4)
  end
  for _, k in ipairs({ "left", "mid", "right", "list" }) do if parts[k] then v[k]:Show() else v[k]:Hide() end end
  -- Les métiers sur une colonne foncée de toute la hauteur, le sous-titre à sa droite
  if parts.left then ns._Well(v.left, -6, 6, 6, -17); hub.subX = NAV_X + 2 end
  v:Show()
  return v
end

-- Métiers à gauche d'une page en liste (« À apprendre », « Coûts de fabrication ») : la liste commence à leur droite.
-- all : true, tous les métiers avec « Comparer » (« Monter son métier ») ; "cost", les tiens puis les autres qui
-- fabriquent quelque chose (31/12/2026, « pour tous les métiers les bénéfices »)
function ns:CraftSideNav(line, onPick, all)
  local v = view({ left = true })
  drawNav(v, line, onPick, all == "cost" and "cost" or all and "plan" or true)
  hub.scroll:SetPoint("TOPLEFT", hub.body, "TOPLEFT", NAV_X, LIST_TOP)
  return NAV_X
end

-- Les métiers dans la liste de gauche de la fenêtre, sous « Recettes » : les tiens d'abord
function ns._CraftOpen(line)
  local was = hub.side
  hub.side = "perso"
  local s, st = saved(), LIVE.perso
  s.line, st.off, st.sel = line, 0, nil
  if rawget(hub, "craftOthers") == false then hub.craftOthers = nil end -- (replié à la main : se rouvre si le métier choisi y est)
  hub.cbQuery = false
  if hub.craftViews.perso then hub.craftViews.perso.right.scroll = 0 end
  hub.side = was
  ns:ShowHub("recipes")
end
function ns._CraftAll() ns._CraftOpen(0) end
local SECONDARY_LINE = { [185] = true, [129] = true, [356] = true } -- cuisine, secourisme, pêche
function ns._CraftLines()
  local mine, rank, out = {}, {}, {}
  for _, p in ipairs(ns:MyProfessions()) do mine[p.skillLine] = true; rank[p.skillLine] = (p.rank or 0) > 0 and tostring(p.rank) or nil end
  local here = hub.page == "profs" and (hub.profTab or "book") == "book" and currentLine()
  -- Trois groupes : tes métiers principaux, les métiers secondaires (les trois, appris ou non), puis les autres, repliés
  -- sur une seule ligne (01/01/2027) ; un clic la déplie, et elle s'ouvre d'elle-même quand l'un d'eux est affiché
  local function group(pass, l)
    if SECONDARY_LINE[l[1]] then return pass == 2 end
    return pass == (mine[l[1]] and 1 or 3)
  end
  local others, inside = {}, false
  for pass = 1, 3 do
    for _, l in ipairs(ns.RECIPE_LINES) do
      if group(pass, l) then
        local t = pass == 3 and others or out
        t[#t + 1] = { key = tostring(l[1]), name = ns.RecipeLineLabel(l[1]), icon = l[3], on = here == l[1], group = pass, note = rank[l[1]], click = function() ns._CraftOpen(l[1]) end }
        inside = inside or (pass == 3 and here == l[1])
      end
    end
  end
  if #others > 0 then
    -- (ni ouvert ni fermé à la main : ouvert quand le métier affiché en fait partie)
    local open = rawget(hub, "craftOthers")
    if open == nil then open = inside end
    out[#out + 1] = { key = "more", group = 3, note = open and "–" or "+", name = #others > 1 and string.format(ns.FrEn("Les %d autres métiers", "The other %d professions"), #others) or ns.FrEn("L'autre métier", "The other profession"),
      icon = "Interface\\Icons\\INV_Misc_Note_01", on = inside and not open, click = function() hub.craftOthers = not open; HX.fillNav(hub); ns._FitTopNav(hub.topNav); for _, b in pairs(hub.navButtons) do ns.StyleNavButton(b) end end }
    if open then for _, x in ipairs(others) do out[#out + 1] = x end end
  end
  return out
end

-- Titre de la page : l'icône du métier à gauche de son nom ; sans icône, le titre à sa place habituelle
function ns._CraftTitle(tex)
  local t = hub.lineIcon
  if not t then
    if not tex then return end
    t = icon(hub.body, 28); hub.lineIcon = t
  end
  t:ClearAllPoints(); t:SetPoint("TOPLEFT", hub.body, "TOPLEFT", 2, -1)
  if tex then t:SetTexture(tex); t:Show() else t:Hide() end
  hub.titleX = tex and 38 or 0
end
-- Liste de courses vide : de quoi la remplir (choisir une recette, le plan d'un métier, ce qui rapporte à la revente)
local function shopStart()
  local list = { { header = ns.FrEn("Par où commencer", "Where to start") } }
  list[2] = { key = "shop:book", title = ns.FrEn("Choisir une recette", "Pick a recipe"), quality = 1, noWish = true, icon = "Interface\\Icons\\INV_Misc_Book_09",
    sub = ns.FrEn("Règle la quantité, puis « + Liste de courses » (ou clic droit sur la recette)", "Set the quantity, then “+ Shopping list” (or right-click the recipe)"), onClick = function() setTab("book"); again() end }
  local mine = {}
  for _, p in ipairs(ns:MyProfessions()) do
    mine[ns.Fold(p.name or "")] = true
    mine[ns.Fold(ns.DataProfName(p) or "")] = true -- (les recettes lues sont rangées par nom français)
    if p.skillLine and not ns.GATHERING[p.skillLine] and #ns:SkillTargets(p.skillLine, p.rank, p.max) > 0 then
      list[#list + 1] = { key = "shop:plan" .. p.skillLine, title = ns.FrEn("Monter ton métier : ", "Level your profession: ") .. ns.RecipeLineLabel(p.skillLine), quality = 1, noWish = true, icon = ns.RecipeLineIcon(p.skillLine), right = p.rank .. " / 300",
        sub = ns.FrEn("Son plan met tous ses composants dans ta liste d'un clic", "Its plan puts every reagent in your list in one click"), onClick = function() hub.profTab, hub.planLine = "plan", p.skillLine; resetScroll(); again() end }
    end
  end
  local pays, least = {}, ns.ProfitMin()
  for key, r in pairs(ns:CraftDB()) do
    if r.p and mine[ns.Fold(r.p)] and ns.CraftKnown(r) then
      local e = type(key) == "number" and ns:RecipeBySpell(ns.RecipeSpellOfItem(key) or 0) or ns:RecipeBySpell(tonumber(tostring(key):match("^s(%d+)$")) or 0)
      local c = e and ns:RecipeCost(key)
      if c and c.missing == 0 and (c.margin or -1) >= least then pays[#pays + 1] = { e = e, c = c } end
    end
  end
  table.sort(pays, function(a, b) if a.c.margin ~= b.c.margin then return a.c.margin > b.c.margin end return a.e.spell < b.e.spell end)
  if #pays > 0 then
    list[#list + 1] = { header = "À fabriquer pour revendre", count = math.min(8, #pays) }
    for i = 1, math.min(8, #pays) do
      local e, c = pays[i].e, pays[i].c
      local n, col = nameOf(e)
      list[#list + 1] = { key = "shop:pay" .. e.spell, title = n, titleColor = col, quality = 1, noWish = true, icon = ns:RecipeIcon(e), sub = ns.FrEn("Composants : ", "Reagents: ") .. ns.MoneyText(math.floor(c.total + 0.5)),
        right = "+" .. ns.MoneyShort(math.floor(c.margin + 0.5)), rightColor = { 0.35, 1, 0.45 }, right2 = ns.FrEn("de bénéfice", "profit"), tip = ns.FrEn("Clic : une fabrication dans ta liste de courses", "Click: one craft into your shopping list"),
        onClick = function() ns:CraftListAdd(e.spell, 1); again() end }
    end
  end
  return list
end
-- tab : « book » (recettes), « fav » (favoris) ou « list » (liste de courses)
function ns:ShowCraftBook(tab)
  ns._HideRows()
  hub.free:SetText("")
  hub.scroll:Hide()
  if tab == "list" then
    if side() ~= "guild" then hub.pageTitle:SetText("Liste de courses") end
    if side() ~= "guild" and #ns:CraftList() == 0 then
      if hub.craftView then hub.craftView:Hide() end
      hub.pageSub:SetText(ns.FrEn("Ta liste de courses est vide. Ajoute des fabrications : l'addon additionne les composants et te dit ce qu'il manque.",
        "Your shopping list is empty. Add crafts: the addon adds up the reagents and tells you what is missing."))
      hub.scroll:Show(); placeList(LIST_TOP); showRows(shopStart())
      return
    end
    drawList(view({ list = true }))
    hub.pageSub:SetText("Ajoute des fabrications : l'addon additionne les composants et te dit ce qu'il manque.")
    return
  end
  local v = view({ left = side() == "guild", mid = true, right = true })
  local st, s = LIVE[side()], saved()
  local line, q, fav = currentLine(), query(), tab == "fav"
  local hits = hitsOf(q, filterOf())
  drawNav(v, fav and -1 or line, function(l)
    if l >= 0 then s.line = l end
    st.off, st.sel = 0, nil
    v.right.scroll = 0
    if l < 0 or fav then setQuery("") end -- (d'un métier à l'autre, la recherche reste)
    setTab(l < 0 and "fav" or "book")
    again()
  end, false, not fav and hits or nil)
  if side() ~= "guild" then
    toolButton(1, "Favoris", 100, function() setTab(fav and "book" or "fav"); again() end, fav).tip = "Tes recettes favorites : clic sur l'étoile d'une recette pour l'ajouter"
  end
  local f, sort = filterOf(), s.sort or "cat"
  -- Recette demandée (composant cliqué…) : sa catégorie est dépliée
  if st.reveal then
    local e = ns:RecipeBySpell(st.sel)
    if e then for g = 1, 2 do s.shut[g .. ":" .. e.line .. ":" .. e.cat] = nil end end
  end
  st.data = compute(line, f, sort, q, fav, s.shut)
  -- Recette demandée (composant cliqué…) que le filtre cache : le filtre passe à « toutes »
  if st.reveal and not fav then
    local seen
    for _, x in ipairs(st.data.rows) do if x.e and x.e.spell == st.sel then seen = true end end
    if not seen then s.filter = "all"; f = "all"; st.data = compute(line, f, sort, q, fav, s.shut) end
  end
  -- Recette choisie absente de la liste : la première la remplace
  local at, first
  for i, x in ipairs(st.data.rows) do
    if x.e then
      first = first or x.e.spell
      if x.e.spell == st.sel then at = i end
    end
  end
  if not at then st.sel = first; v.right.scroll = 0 end
  if not at and st.sel == nil then st.off = 0 end
  if st.reveal and at and (at <= (st.off or 0) or at > (st.off or 0) + ROWS_N) then st.off = math.max(0, at - 4) end
  st.reveal = nil
  v.search.Put(q)
  v.filter:SetActive(f ~= "all"); v.filter:Restyle()
  if fav then v.filter:Hide() else v.filter:Show() end
  v.legend.a:SetTextColor(rgb(skin().muted))
  -- Sous-titre : métier, niveau, nombre de recettes
  local d = st.data
  local name = line == 0 and "Tous les métiers" or ns.RecipeLineLabel(line)
  local rank
  for _, p in ipairs(self:MyProfessions()) do if p.skillLine == line then rank = p.rank .. "/" .. p.max end end
  if not fav then
    local tex = "Interface\\Icons\\INV_Misc_Book_09"
    for _, l in ipairs(ns.RECIPE_LINES) do if l[1] == line then tex = l[3] end end
    local label = ""
    for _, x in ipairs(FILTERS) do if x[1] == f then label = x[2] end end
    hub.pageTitle:SetText(name .. " · " .. label)
    ns._CraftTitle(tex)
  end
  if line == 356 and not fav and rank and side() == "perso" then
    toolButton(2, ns.FishHolding() and "Ranger ma canne" or "Sortir ma canne", 130, function() ns:FishToggle(); C_Timer.After(1.2, again) end)
  end
  if fav then
    hub.pageTitle:SetText("Recettes favorites"); ns._CraftTitle("Interface\\Icons\\Spell_Holy_HolyBolt")
    hub.pageSub:SetText("Tes recettes favorites : clic sur l'étoile d'une recette pour l'ajouter ou la retirer.")
  elseif d.wide then hub.pageSub:SetText("Rien en " .. name .. " : résultats dans tous les métiers.")
  elseif q ~= "" then
    hub.pageSub:SetText(d.count .. (d.count > 1 and " recettes" or " recette") .. " pour « " .. q .. " »"
      .. (line ~= 0 and hits and hits[0] > d.count and (" · " .. hits[0] .. " dans tous les métiers") or ""))
  else
    hub.pageSub:SetText((rank and ("Compétence " .. rank .. " · ") or (side() == "perso" and line ~= 0 and "Pas appris sur ce personnage · " or "")) .. d.total .. " recettes"
      .. (side() == "perso" and d.known > 0 and (" · " .. ns.N(d.known, "connue", "connues")) or "") .. (d.guild > 0 and (" · " .. ns.N(d.guild, "connue dans la guilde", "connues dans la guilde")) or ""))
  end
  -- Rien à montrer : dire pourquoi
  local none = ""
  if #d.rows == 0 then
    if fav then none = q ~= "" and "Aucun favori ne correspond." or "Aucun favori pour l'instant."
    elseif q ~= "" then none = "Aucune recette ne correspond à « " .. q .. " »." .. (f ~= "all" and "\n\nLe filtre « " .. (function() for _, x in ipairs(FILTERS) do if x[1] == f then return x[2] end end end)() .. " » est actif." or "")
    elseif f == "guild" then none = "Aucune recette connue dans la guilde pour ce métier.\n\nElles arrivent quand un membre qui a l'addon ouvre sa fenêtre de métier. « Filtrer » montre toutes les recettes."
    elseif f == "mine" or f == "make" then none = "Aucune recette. Ouvre une fois ta fenêtre de métier pour que l'addon lise tes recettes."
    else none = "Aucune recette avec ce filtre." end
  end
  v.none:SetText(none); v.none:SetTextColor(rgb(skin().muted))
  drawRows(v)
  drawDetail(v)
end

-- Noms et descriptions arrivés du jeu : seules les lignes affichées sont reposées (au plus une fois par 0,3 s)
local pending = false
function ns:RefreshCraftBook()
  local v = hub and hub.craftView
  if pending or not (v and hub:IsShown() and v:IsShown()) then return end
  pending = true
  C_Timer.After(0.3, function()
    pending = false
    if not (hub:IsShown() and v:IsShown()) then return end
    if v.list:IsShown() then drawList(v)
    elseif v.mid:IsShown() and LIVE[side()].data then drawRows(v); drawDetail(v) end
  end)
end
local ev = CreateFrame("Frame")
pcall(ev.RegisterEvent, ev, "SPELL_DATA_LOAD_RESULT")
ev:RegisterEvent("BAG_UPDATE_DELAYED")
ev:SetScript("OnEvent", function() ns:RefreshCraftBook() end)
end)
