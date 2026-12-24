-- FORGEVER — Comparer deux objets côte à côte (22/12/2026). « Comparer », dans le détail d'un objet : une fenêtre le met à
-- côté de ta pièce portée ; « Comparer » sur un autre objet pendant qu'elle est ouverte le met à la place. Pour chaque
-- caractéristique, la plus forte est en doré avec une flèche ; en bas, celui des deux qui l'emporte pour ta spé.
local _, ns = ...
if not ns.HubEnv then return end
if setfenv then setfenv(1, ns.HubEnv) end

ns.ConfortDefine("equip", "Ton équipement", {
  { key = "itemCompare", def = true, label = "Comparer deux objets", desc = "Un bouton « Comparer » dans le détail d'un objet : les deux côte à côte, avec le gagnant pour ta spé.",
    changed = function() if hub and hub:IsShown() then ns:RebuildHub() end end },
})

local W, LABEL, COL, ROWH = 580, 156, 196, 22
local GOLD = { 1, 0.82, 0.25 }
local ORDER = { "DPS", "PROC", "SPEED", "ARMOR", "STR", "AGI", "STA", "INT", "SPI", "AP", "RAP", "FAP", "SP", "SPDMG", "HEAL", "HIT", "RHIT", "CRIT", "PCRIT",
  "SCRIT", "RCRIT", "HASTE", "EXP",
  "MP5", "HP5", "HP", "DEF", "DODGE", "PARRY", "BLOCK", "BLOCKVAL", "SPARC", "SPFIRE", "SPFROST", "SPHOLY", "SPNAT", "SPSHA", "SPEN" }
local win, A, B

-- Emplacements d'un objet qui s'équipe (nil : rien à comparer)
local function slotsFor(link)
  local loc = ns.GetEquipLoc(link)
  if not loc or ns.IsExcludedLoc(loc) then return nil end
  if ns.LOC_SLOTS[loc] then return ns.LOC_SLOTS[loc] end
  if ns.TWOH_LOCS[loc] or ns.MH_LOCS[loc] then return { 16 } end
  if ns.OH_LOCS[loc] then return { 17 } end
end
-- Score pour ta spé, compté comme dans les améliorations
local function scoreOf(link)
  local ok, n = pcall(ns.CompareToEquipped, ns, link)
  return ok and ns.isNum(n) and n or nil
end
-- Ta pièce au même emplacement ; deux possibles (anneaux, bijoux) : la plus faible
local function wornFor(link)
  local best, low
  for _, sl in ipairs(slotsFor(link) or {}) do
    local l = ns:Equipped().links[sl]
    if l and l ~= link then
      local s = scoreOf(l) or 0
      if not low or s < low then best, low = l, s end
    end
  end
  return best
end
-- Lignes à montrer : { nom, valeur de A, valeur de B, texte de A, texte de B, sens (1 : le plus grand gagne, 0 : sans avis) }
local function statRows(a, b)
  local sa, sb, out = ns:GetItemStatTable(a) or {}, b and ns:GetItemStatTable(b) or {}, {}
  for _, k in ipairs(ORDER) do
    local x, y = sa[k], sb[k]
    x, y = ns.isNum(x) and x or 0, ns.isNum(y) and y or 0
    if x ~= 0 or y ~= 0 then
      local label, f = ns.Tr(ns.SCHOOL_LABELS[k] or ns.STAT_LABELS[k] or k), "%g"
      local base = ns.SCHOOL_STATS[k] and ns.SCHOOL_STATS[k][1] or k
      if ns.PERCENT_STATS[base] then
        -- (gardé en points dans les données : montré en pour cent)
        local per = ns:RatingPerPercent(base)
        if not (ns.isNum(per) and per > 0) then per = 1 end
        x, y, f = x / per, y / per, "%.1f %%"
        label = label:gsub("%s*%(.-%)$", "")
      else x, y = math.floor(x * 10 + 0.5) / 10, math.floor(y * 10 + 0.5) / 10 end
      out[#out + 1] = { label, x, y, x ~= 0 and string.format(f, x) or "–", y ~= 0 and string.format(f, y) or "–", k ~= "SPEED" and 1 or 0 }
    end
  end
  return out
end
ns._CompareRows = statRows -- (tests)

local function column(i)
  local c = { x = 16 + LABEL + (i - 1) * COL }
  c.ib = win:CreateTexture(nil, "ARTWORK", nil, 1); c.ib:SetTexture(ns.Theme.WHITE); c.ib:SetSize(42, 42); c.ib:SetPoint("TOPLEFT", c.x, -66)
  c.ic = win:CreateTexture(nil, "ARTWORK", nil, 2); c.ic:SetSize(38, 38); c.ic:SetPoint("CENTER", c.ib); c.ic:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  c.name = text(win, "GameFontNormal", 13, "bold"); c.name:SetPoint("TOPLEFT", c.ib, "TOPRIGHT", 8, 0); c.name:SetWidth(COL - 62); c.name:SetWordWrap(true)
  if c.name.SetMaxLines then c.name:SetMaxLines(2) end
  c.sub = text(win, "GameFontHighlightSmall", 12); c.sub:SetPoint("TOPLEFT", c.ib, "BOTTOMLEFT", 0, -6); c.sub:SetWidth(COL - 14); c.sub:SetWordWrap(false)
  c.src = text(win, "GameFontHighlightSmall", 12); c.src:SetWidth(COL - 14); c.src:SetWordWrap(true)
  if c.src.SetMaxLines then c.src:SetMaxLines(3) end
  -- L'infobulle du jeu au survol de l'icône
  c.hit = CreateFrame("Frame", nil, win); c.hit:SetAllPoints(c.ib); c.hit:EnableMouse(true)
  c.hit:SetScript("OnEnter", function(self)
    local id = c.link and ns.GetItemID(c.link)
    if not id then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    pcall(GameTooltip.SetHyperlink, GameTooltip, c.link:find("item:", 1, true) and c.link or "item:" .. id); GameTooltip:Show()
  end)
  c.hit:SetScript("OnLeave", function() GameTooltip:Hide() end)
  return c
end
local function build()
  win = ns.ToolWindow("FORGEVERCompare", "Comparer", W, 60, 0, function() end)
  win.hint:SetText("Clique sur « Comparer » d'un autre objet pour le mettre à droite.")
  win.cols, win.lines = { column(1), column(2) }, {}
  win.srcLabel = text(win, "GameFontHighlightSmall", 12); win.srcLabel:SetText("Où le trouver")
  win.verdict = text(win, "GameFontNormal", 14, "bold"); win.verdict:SetWidth(W - 32); win.verdict:SetWordWrap(true)
end
local function line(i)
  local l = win.lines[i]
  if not l then
    l = { bg = win:CreateTexture(nil, "BORDER"), k = text(win, "GameFontHighlight", 12) }
    l.bg:SetTexture(ns.Theme.WHITE); l.bg:SetHeight(ROWH)
    l.k:SetWidth(LABEL - 8); l.k:SetWordWrap(false)
    for c = 1, 2 do l[c] = text(win, "GameFontHighlight", 13, "medium") end
    win.lines[i] = l
  end
  return l
end

local function draw()
  if not (win and win:IsShown() and A) then return end
  win:List({}, function() end)
  local s = skin()
  local links, scores = { A, B }, { scoreOf(A), B and scoreOf(B) or nil }
  local names = {}
  for i, c in ipairs(win.cols) do
    local l = links[i]
    c.link = l or false
    for _, x in ipairs({ c.ib, c.ic, c.sub, c.src, c.hit }) do x:SetShown(l ~= nil) end
    if l then
      local id = ns.GetItemID(l)
      local n, q = itemName(id, l)
      local d = ns.DBItem(id)
      names[i] = n
      local qc = ns.QTEXT[q or 1] or ns.QTEXT[1]
      c.ib:SetVertexColor(qc[1], qc[2], qc[3], 1); c.ic:SetTexture(itemIcon(id, l))
      c.name:SetText(n or ""); c.name:SetTextColor(qc[1], qc[2], qc[3])
      local worn = false
      for _, w in pairs(ns:Equipped().links) do if w == l then worn = true end end
      local il = ns.GetItemLevel(l) or (d and d.ilvl)
      local sub = { ns.isNum(il) and il > 0 and "iLvl " .. il or nil }
      if worn then sub[#sub + 1] = ns.Tr("porté") elseif d and d.req and d.req > 1 then sub[#sub + 1] = ns.FrEn("niveau ", "level ") .. d.req end
      c.sub:SetText(table.concat(sub, " · ")); c.sub:SetTextColor(rgb(s.muted))
      c.src:SetText(d and ns:SourceText(d) or "Source inconnue"); c.src:SetTextColor(rgb(s.muted))
    else
      c.name:SetText("Rien de porté ici"); c.name:SetTextColor(rgb(s.muted))
    end
  end
  local rows = statRows(A, B)
  if scores[1] or scores[2] then
    local x, y = scores[1] or 0, scores[2] or 0
    table.insert(rows, 1, { "Score pour ta spé", x, y, scores[1] and string.format("%.1f", x) or "–", scores[2] and string.format("%.1f", y) or "–", 1 })
  end
  local y = -140
  for i, r in ipairs(rows) do
    local l = line(i)
    l.bg:ClearAllPoints(); l.bg:SetPoint("TOPLEFT", 10, y); l.bg:SetPoint("TOPRIGHT", -10, y); l.bg:SetVertexColor(1, 1, 1, i % 2 == 1 and 0.05 or 0); l.bg:Show()
    l.k:ClearAllPoints(); l.k:SetPoint("LEFT", l.bg, "LEFT", 8, 0); l.k:SetText(r[1]); l.k:SetTextColor(rgb(s.muted)); l.k:Show()
    for c = 1, 2 do
      local mine, other = r[1 + c], r[4 - c]
      local wins = r[6] == 1 and links[2] and mine > other + 0.001
      l[c]:ClearAllPoints(); l[c]:SetPoint("LEFT", l.bg, "LEFT", win.cols[c].x - 10, 0)
      l[c]:SetText((wins and "▲ " or "") .. ((c == 1 or links[2]) and r[3 + c] or "")); l[c]:SetTextColor(rgb(wins and GOLD or s.text)); l[c]:Show()
    end
    y = y - ROWH
  end
  for i = #rows + 1, #win.lines do local l = win.lines[i]; l.bg:Hide(); l.k:Hide(); l[1]:Hide(); l[2]:Hide() end
  -- Où le trouver, puis le verdict
  y = y - 10
  win.srcLabel:ClearAllPoints(); win.srcLabel:SetPoint("TOPLEFT", 18, y); win.srcLabel:SetTextColor(rgb(s.muted))
  local tall = 16
  for _, c in ipairs(win.cols) do
    c.src:ClearAllPoints(); c.src:SetPoint("TOPLEFT", c.x, y)
    local h = c.link and c.src:GetStringHeight()
    if ns.isNum(h) then tall = math.max(tall, math.min(h, 48)) end
  end
  y = y - tall - 14
  local t, col = "", s.text
  if not B then t = ns.FrEn("Tu ne portes rien à cet emplacement.", "You wear nothing in this slot.")
  elseif not (scores[1] and scores[2]) then t = ns.FrEn("Un des deux n'a pas de score pour ta spé.", "One of them has no score for your spec.")
  elseif math.abs(scores[1] - scores[2]) < 0.05 then t = ns.FrEn("Les deux se valent pour ta spé.", "Both are equal for your spec.")
  else
    local k = scores[1] > scores[2] and 1 or 2
    local lo, hi = scores[3 - k], scores[k]
    t = string.format(ns.FrEn("Pour ta spé : %s l'emporte", "For your spec: %s wins"), names[k] or "?")
      .. (lo > 0 and string.format(" (+%.0f %%)", (hi - lo) / lo * 100) or "")
    col = GOLD
  end
  win.verdict:ClearAllPoints(); win.verdict:SetPoint("TOPLEFT", 18, y); win.verdict:SetText(t); win.verdict:SetTextColor(rgb(col))
  local vh = win.verdict:GetStringHeight()
  win:SetHeight(-y + (ns.isNum(vh) and vh > 0 and vh or 18) + 18)
end

-- Met un objet dans la comparaison (lien du jeu, ou « wfo:numéro »)
function ns:CompareItem(link)
  if not (link and slotsFor(link)) then return false end
  if win and win:IsShown() and A and link ~= A then B = link
  else A = link; B = wornFor(link) end
  if not win then build() end
  win:Show(); draw()
  -- (noms et caractéristiques que le jeu charge encore)
  for _, d in ipairs({ 0.5, 2 }) do C_Timer.After(d, draw) end
  return true
end
ns._CompareWindow = function() return win, A, B end -- (tests)

---------------------------------------------------------------------------
-- Le bouton, en haut à droite du détail d'un objet
---------------------------------------------------------------------------
local btn
local setD, showD = setDetail, showDetail
setDetail = function(info)
  if btn then btn:Hide() end
  return setD(info)
end
showDetail = function(d)
  showD(d)
  local id = d and (d.id or (d.link and ns.GetItemID(d.link)))
  local link = d and (d.link or (id and "wfo:" .. id))
  if not (link and ns:ConfortOn("itemCompare") and slotsFor(link)) then return end
  if not btn then
    btn = makeButton(hub.detail, "Comparer", 84, 18, nil, "ghost"); btn:SetPoint("TOPRIGHT", -6, -3)
    btn.tip = "Côte à côte avec ta pièce, ou avec l'objet déjà ouvert"
  end
  btn:SetScript("OnClick", function() ns:CompareItem(link) end)
  btn:Restyle(); btn:Show()
end
ns._CompareButton = function() return btn end -- (tests)
