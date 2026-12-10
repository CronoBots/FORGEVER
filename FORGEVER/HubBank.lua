-- FORGEVER — Quadrillage d'une banque : la banque de guilde (Guilde › Banque de guilde) et la banque de tes
-- personnages (Sacs et banque). Cases comme dans le jeu, onglets sur le côté, derniers mouvements en dessous (à droite
-- du côté de la guilde, dont la page est plus large) ; et la liste onglet par onglet. Utilisé par les deux parties de l'addon (chacune peut être désactivée).
-- Pages de la fenêtre principale ; elles utilisent les outils de la fenêtre (Hub.lua) par son environnement partagé.
local _, ns = ...
if not ns.HubEnv then return end
if setfenv then setfenv(1, ns.HubEnv) end

-- Quadrillage, comme la fenêtre de la banque de guilde du jeu (Blizzard_GuildBankUI) : 7 colonnes de 14 cases ; dans
-- une colonne, cases 1 à 7 de haut en bas à gauche, 8 à 14 à droite. Onglets à droite, comme dans le jeu.
local BAG_ICON = "Interface\\Icons\\INV_Misc_Bag_10_Blue"
local GB_CELL, GB_VGAP, GB_SUB, GB_GROUP, GB_TOP, GB_TAB = 40, 5, 6, 12, 30, 34
local GB_W = 7 * (2 * GB_CELL + GB_SUB) + 6 * GB_GROUP
local GB_BIG, GB_RECENT = 44, 13 -- côté guilde : cases plus grandes, derniers mouvements montrés
-- Case (1 à 98) → colonne (1 à 7), côté (0 : gauche, 1 : droite) et ligne (0 à 6)
local function bankCellPos(slot)
  local g = math.ceil(slot / 14)
  local idx = slot - (g - 1) * 14
  return g, idx > 7 and 1 or 0, (idx - 1) % 7
end
ns._BankCellPos = bankCellPos
local function slotItem(L, slot)
  local v = L and not L.hidden and L.slots and L.slots[slot]
  local id, cnt = nil, nil
  if ns.isStr(v) then id, cnt = v:match("^(%d+):(%d+)$") end
  return tonumber(id), tonumber(cnt)
end

-- Une case d'objet : icône, quantité, infobulle de l'objet, Maj + clic : lien
local function makeCell(parent)
  local c = CreateFrame("Button", nil, parent)
  c:SetSize(GB_CELL, GB_CELL)
  c.box = box(c, "BACKGROUND", 4)
  c.icon = c:CreateTexture(nil, "ARTWORK"); c.icon:SetPoint("TOPLEFT", 2, -2); c.icon:SetPoint("BOTTOMRIGHT", -2, 2)
  c.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  c.count = text(c, "GameFontHighlightSmall", 11, "bold"); c.count:SetPoint("BOTTOMRIGHT", -3, 3); c.count:SetWidth(GB_CELL - 4)
  c.count:SetJustifyH("RIGHT")
  c:SetScript("OnEnter", function(self)
    if not self.id then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetHyperlink("item:" .. self.id)
    if (self.cnt or 1) > 1 then ns.TrAdd(GameTooltip, "Quantité : " .. self.cnt, 1, 1, 1) end
    ns.TrAdd(GameTooltip, "Maj + clic : lien", 0.5, 0.5, 0.5)
    GameTooltip:Show()
  end)
  c:SetScript("OnLeave", function() GameTooltip:Hide() end)
  c:SetScript("OnClick", function(self)
    if self.id and IsModifiedClick and IsModifiedClick("CHATLINK") then
      local _, _, link = itemName(self.id)
      linkInChat(link)
    end
  end)
  return c
end

-- Banque de tes personnages rangée par type d'objet (demandé le 09/12/2026) : tous les onglets réunis, un même objet
-- dans une seule case avec le total de ses piles. Groupes dans cet ordre, d'après la classe de l'objet
-- (GetItemInfoInstant, Enum.ItemClass : 0 consommable, 1 sac, 2 arme, 3 gemme, 4 armure, 5 réactif, 6 projectile,
-- 7 artisanat, 8 amélioration, 9 recette, 11 carquois, 12 quête, 15 divers, 19 métier).
local TYPE_GROUPS = {
  { "Équipement", { 2, 4 } },
  { "Consommables", { 0, 8 } },
  { "Composants", { 5, 7, 19 } },
  { "Gemmes", { 3 } },
  { "Recettes", { 9 } },
  { "Sacs et munitions", { 1, 6, 11 } },
  { "Objets de quête", { 12 } },
  { "Divers", {} },
}
local GROUP_OF = {}
for i, g in ipairs(TYPE_GROUPS) do for _, c in ipairs(g[2]) do GROUP_OF[c] = i end end

-- { { label, items = { { id, n (total), stacks, name, quality, kind (sous-type) } } } }, groupes vides absents ; dans
-- un groupe : par emplacement (équipement), sous-type, qualité (la meilleure d'abord), puis nom
function ns.BankByType(layout, q)
  q = q or ""
  local GetInstant = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
  local by = {}
  for _, L in ipairs(layout or {}) do
    if not L.hidden and not L.missing then
      local size = (ns.isNum(L.size) and L.size > 0) and L.size or (ns.GBANK_SLOTS or 98)
      for slot = 1, size do
        local id, cnt = slotItem(L, slot)
        if id then
          local r = by[id]
          if not r then r = { id = id, n = 0, stacks = 0 }; by[id] = r end
          r.n, r.stacks = r.n + (cnt or 1), r.stacks + 1
        end
      end
    end
  end
  local groups = {}
  for id, r in pairs(by) do
    local name, quality = itemName(id)
    if q == "" or ns.Fold(name or ""):find(q, 1, true) then
      local cls, sub, loc, kind = 15, 0, "", nil
      if GetInstant then
        local ok, _, _, isub, eloc, _, c, sc = pcall(GetInstant, id)
        if ok then
          cls = ns.isNum(c) and c or cls; sub = ns.isNum(sc) and sc or 0
          loc = ns.isStr(eloc) and eloc or ""; kind = ns.isStr(isub) and isub ~= "" and isub or nil
        end
      end
      local gi = GROUP_OF[cls] or #TYPE_GROUPS
      r.name, r.quality, r.sub, r.loc, r.kind = name or "", ns.isNum(quality) and quality or 1, sub, loc, kind
      groups[gi] = groups[gi] or {}
      local g = groups[gi]
      g[#g + 1] = r
    end
  end
  local out = {}
  for gi, g in ipairs(TYPE_GROUPS) do
    local items = groups[gi]
    if items then
      table.sort(items, function(a, b)
        if a.loc ~= b.loc then return a.loc < b.loc end
        if a.sub ~= b.sub then return a.sub < b.sub end
        if a.quality ~= b.quality then return a.quality > b.quality end
        if a.name ~= b.name then return a.name < b.name end
        return a.id < b.id
      end)
      out[#out + 1] = { label = g[1], items = items }
    end
  end
  return out
end

-- Vue « Par type » : un titre par groupe (avec son nombre d'objets), puis ses objets en cases, ligne après ligne ;
-- dans la liste défilante de la fenêtre. La recherche ne garde que les objets trouvés.
local TG_GAP, TG_HEAD = 6, 28
function showBankByType(layout, q, emptyText)
  for _, r in ipairs(hub.rows) do r:Hide() end
  if hub.bankGrid then hub.bankGrid:Hide() end
  hub.free:SetText(""); hub.scroll:Show()
  local content = hub.content
  local width = hub.scroll:GetWidth()
  if not (ns.isNum(width) and width > 0) then width = BODY_W - 16 end
  content:SetWidth(width)
  local f = hub.typeGrid
  if not f then
    f = CreateFrame("Frame", nil, content); f:SetPoint("TOPLEFT", 0, 0)
    f.heads, f.cells = {}, {}
    hub.typeGrid = f
  end
  f:SetWidth(width)
  local s, a = skin(), accent()
  local perRow = math.max(1, math.floor((width - 4 + TG_GAP) / (GB_CELL + TG_GAP)))
  local groups = ns.BankByType(layout, q)
  local y, ci, hits = 0, 0, 0
  for gi, g in ipairs(groups) do
    local h = f.heads[gi]
    if not h then
      h = CreateFrame("Frame", nil, f); h:SetHeight(TG_HEAD)
      h.label = text(h, "GameFontNormal", 13, "bold"); h.label:SetPoint("BOTTOMLEFT", 2, 7)
      h.count = text(h, "GameFontHighlightSmall", 11); h.count:SetPoint("LEFT", h.label, "RIGHT", 8, 0)
      h.line = h:CreateTexture(nil, "ARTWORK"); h.line:SetTexture(WHITE); h.line:SetHeight(1)
      h.line:SetPoint("BOTTOMLEFT", 0, 1); h.line:SetPoint("BOTTOMRIGHT", 0, 1)
      f.heads[gi] = h
    end
    h:ClearAllPoints(); h:SetPoint("TOPLEFT", 0, -y); h:SetPoint("RIGHT", f, "RIGHT", 0, 0)
    h.label:SetText(g.label); h.label:SetTextColor(rgb(a))
    h.count:SetText(tostring(#g.items)); h.count:SetTextColor(rgb(s.muted))
    h.line:SetVertexColor(rgb(s.border, 0.8))
    h:Show()
    y = y + TG_HEAD + 8
    for k, it in ipairs(g.items) do
      ci = ci + 1
      local c = f.cells[ci]
      if not c then c = makeCell(f); f.cells[ci] = c end
      local col, row = (k - 1) % perRow, math.floor((k - 1) / perRow)
      c:ClearAllPoints(); c:SetPoint("TOPLEFT", col * (GB_CELL + TG_GAP), -(y + row * (GB_CELL + TG_GAP)))
      c.id, c.cnt = it.id, it.n
      c.icon:SetTexture(itemIcon(it.id)); c.icon:SetAlpha(1); c.icon:Show()
      c.count:SetText(it.n > 1 and tostring(it.n) or ""); c.count:SetAlpha(1)
      local qc = it.quality >= 2 and QCOLOR[it.quality]
      c.box:SetColors(s.panel, qc or s.border)
      c:Show()
    end
    hits = hits + #g.items
    y = y + math.ceil(#g.items / perRow) * (GB_CELL + TG_GAP) + 12
  end
  for i = #groups + 1, #f.heads do f.heads[i]:Hide() end
  for i = ci + 1, #f.cells do f.cells[i]:Hide() end
  f:SetHeight(math.max(10, y)); f:Show()
  content:SetHeight(math.max(10, y))
  if #groups == 0 and emptyText then hub.free:SetText(emptyText); hub.free:SetTextColor(rgb(s.muted)) end
  local sb = hub.searchBox
  if sb and sb.count then
    sb.count:SetText(q ~= "" and (hits == 0 and "aucun résultat" or (hits .. " résultat" .. (hits > 1 and "s" or ""))) or "")
  end
end

-- Liste de la banque rangée par type : un titre par groupe, une ligne par objet (sous-type, piles, total)
function bankTypeRows(layout, q, list)
  for _, g in ipairs(ns.BankByType(layout, q)) do
    list[#list + 1] = { header = g.label, count = #g.items }
    for _, it in ipairs(g.items) do
      local sub = it.kind
      if it.stacks > 1 then sub = (sub and (sub .. " · ") or "") .. it.stacks .. " piles" end
      list[#list + 1] = { id = it.id, sub = sub, right = "×" .. it.n }
    end
  end
  return list
end

local function buildBankGrid(wide)
  local GB_CELL = wide and GB_BIG or GB_CELL
  local GB_W = 7 * (2 * GB_CELL + GB_SUB) + 6 * GB_GROUP
  local f = CreateFrame("Frame", nil, hub.body)
  f.wide, f.side = wide, false
  f:SetPoint("TOPLEFT", 0, LIST_TOP); f:SetPoint("BOTTOMRIGHT", hub.body, "BOTTOMRIGHT", wide and 0 or -16, 0)
  f.title = text(f, "GameFontNormal", 14, "bold"); f.title:SetPoint("TOPLEFT", 2, -4); f.title:SetWidth(300); f.title:SetWordWrap(false)
  f.info = text(f, "GameFontHighlightSmall", 11); f.info:SetPoint("TOPRIGHT", f, "TOPLEFT", GB_W, -6); f.info:SetWidth(GB_W - 310)
  f.info:SetJustifyH("RIGHT"); f.info:SetWordWrap(false)
  f.msg = text(f, "GameFontHighlight", 12); f.msg:SetPoint("TOPLEFT", 2, -GB_TOP - 8); f.msg:SetWidth(GB_W - 4)
  f.cells, f.tabs = {}, {}
  for s = 1, ns.GBANK_SLOTS or 98 do
    local g, side, row = bankCellPos(s)
    local c = makeCell(f); c:SetSize(GB_CELL, GB_CELL)
    c:SetPoint("TOPLEFT", (g - 1) * (2 * GB_CELL + GB_SUB + GB_GROUP) + side * (GB_CELL + GB_SUB), -GB_TOP - row * (GB_CELL + GB_VGAP))
    f.cells[s] = c
  end
  for i = 1, 8 do
    local t = CreateFrame("Button", nil, f)
    t:SetSize(GB_TAB, GB_TAB)
    t:SetPoint("TOPLEFT", GB_W + 12, -GB_TOP - (i - 1) * (GB_TAB + 5))
    t.box = box(t, "BACKGROUND", 5)
    t.icon = t:CreateTexture(nil, "ARTWORK"); t.icon:SetPoint("TOPLEFT", 3, -3); t.icon:SetPoint("BOTTOMRIGHT", -3, 3)
    t.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    t:SetScript("OnEnter", function(self)
      if not self.L then return end
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
      ns.TrAdd(GameTooltip, self.L.name or "", 1, 1, 1)
      if self.L.hidden then ns.TrAdd(GameTooltip, "Onglet que le membre qui a ouvert la banque ne peut pas voir", 0.75, 0.75, 0.75, true)
      elseif self.L.missing then ns.TrAdd(GameTooltip, "Pas encore reçu : il arrive à la prochaine ouverture de la banque", 0.75, 0.75, 0.75, true) end
      GameTooltip:Show()
    end)
    t:SetScript("OnLeave", function() GameTooltip:Hide() end)
    -- (onglet retenu à part pour chaque banque : banque de guilde, banque de tes personnages)
    t:SetScript("OnClick", function(self)
      local src = hub.bankGridSrc
      hub[(src and src.tabKey) or "gbTab"] = self.idx
      ns:ShowHub(hub.page)
    end)
    f.tabs[i] = t
  end
  -- Côté guilde : les derniers mouvements dans un cadre à droite, deux lignes chacun (tout l'historique : son onglet)
  if wide then
    local p = CreateFrame("Frame", nil, f)
    p:SetPoint("TOPLEFT", GB_W + 12 + GB_TAB + 18, 0); p:SetPoint("BOTTOMRIGHT", 0, 0)
    f.side = p -- (posé sur la colonne foncée de la page : ns._Well)
    f.recentTitle = text(p, "GameFontNormal", 13, "bold"); f.recentTitle:SetPoint("TOPLEFT", 12, -10); f.recentTitle:SetPoint("RIGHT", -12, 0)
    f.recentTitle:SetWordWrap(false)
    f.recent = {}
    for i = 1, GB_RECENT do
      local l = text(p, "GameFontHighlightSmall", 12); l:SetPoint("TOPLEFT", 12, -36 - (i - 1) * 39); l:SetPoint("RIGHT", -12, 0)
      l:SetWordWrap(false)
      l.sub = text(p, "GameFontHighlightSmall", 11); l.sub:SetPoint("TOPLEFT", l, "BOTTOMLEFT", 0, -3); l.sub:SetPoint("RIGHT", p, "RIGHT", -12, 0)
      l.sub:SetWordWrap(false)
      f.recent[i] = l
    end
    f.more = false
    return f
  end
  -- Sous le quadrillage : les derniers mouvements (journal du jeu) et un accès à tout l'historique
  local y = GB_TOP + 7 * (GB_CELL + GB_VGAP) + 10
  f.recentTitle = text(f, "GameFontNormal", 13, "bold"); f.recentTitle:SetPoint("TOPLEFT", 2, -y)
  f.recentTitle:SetWidth(300); f.recentTitle:SetWordWrap(false)
  f.recent = {}
  for i = 1, 4 do
    local l = text(f, "GameFontHighlightSmall", 12); l:SetPoint("TOPLEFT", 2, -y - 4 - i * 19)
    l:SetWidth(GB_W - 4); l:SetWordWrap(false)
    l.sub = false -- (une seule ligne par mouvement)
    f.recent[i] = l
  end
  f.more = flatButton(f, "Tout l'historique ›", 140, 24, function()
    local src = hub.bankGridSrc
    if src and src.onMore then src.onMore() end
  end)
  f.more:SetPoint("TOPRIGHT", f, "TOPLEFT", GB_W, -y + 4)
  return f
end

-- Une opération du journal en une ligne : « Aujourd'hui vers 15 h · Drakotan · Dépôt · Potion ×5 » (sans le nom pour
-- ta propre banque) ; two : en deux lignes, l'objet puis qui et quand
local function logLine(e, noWho, two)
  local day = date("%d/%m/%Y", e.t or 0)
  local when = (day == date("%d/%m/%Y") and "Aujourd'hui") or (day == date("%d/%m/%Y", time() - 86400) and "Hier")
    or date("%d/%m", e.t or 0)
  local dep = e.kind == "deposit" or e.kind == "depositSummary"
  local what = e.money and ns.MoneyText(e.money) or ((e.item and (itemName(e.item) or ("objet " .. e.item)) or "?") .. " ×" .. (e.qty or 1))
  local col = (e.kind == "move") and "|cffbfbfbf" or (dep and "|cff4dff66" or "|cffff7373")
  if two then
    return what, col .. (ns.GBANK_KINDS[e.kind] or e.kind or "?") .. "|r  ·  " .. ns.ShortName(e.who or "?") .. "  ·  " .. when .. " vers " .. date("%H", e.t or 0) .. " h"
  end
  return "|cff9a9a9a" .. when .. " vers " .. date("%H", e.t or 0) .. " h|r  ·  " .. (noWho and "" or (ns.ShortName(e.who or "?") .. "  ·  "))
    .. col .. (ns.GBANK_KINDS[e.kind] or e.kind or "?") .. "|r  ·  " .. what
end

-- Affiche l'onglet choisi : chaque objet dans sa case ; la recherche estompe les autres.
-- c : { layout = { { name, icon, size, slots = { [case] = "id:quantité" }, hidden, missing }, … }, money }
-- src : ce qui change d'une banque à l'autre : title, tabKey (onglet retenu), notSeen, hidden, missing (messages),
-- log et logEmpty (derniers mouvements), noLog (pas de bloc « Derniers mouvements » : banque d'un personnage),
-- noWho, onMore (« Tout l'historique »), refresh (objets reçus du jeu)
function showItemGrid(c, q, src)
  -- (un quadrillage par côté : celui de la guilde est plus grand)
  local wide = hub.side == "guild"
  hub.bankGrids[wide] = hub.bankGrids[wide] or buildBankGrid(wide)
  hub.bankGrid = hub.bankGrids[wide]
  hub.bankGridSrc = src
  local f, s, a = hub.bankGrid, skin(), accent()
  for _, r in ipairs(hub.rows) do r:Hide() end
  hub.free:SetText(""); hub.scroll:Hide()
  local layout = c.layout or {}
  local n = math.min(#layout, #f.tabs)
  local key = src.tabKey or "gbTab"
  hub[key] = math.max(1, math.min(hub[key] or 1, math.max(1, n)))
  local cur = hub[key]
  local L = layout[cur]
  -- Boutons d'onglet seulement s'il y en a plusieurs (un seul onglet : le bouton ressemblait à un objet)
  for i, t in ipairs(f.tabs) do
    local T = (n > 1 and i <= n) and layout[i] or nil
    t.L, t.idx = T, i
    if T then
      local ic = T.icon
      -- (onglet de banque sans icône choisie : le jeu donne un point d'interrogation rouge, un sac à la place)
      if ic == 134400 or (ns.isStr(ic) and ic:find("QuestionMark", 1, true)) then ic = nil end
      t.icon:SetTexture(ic or BAG_ICON)
      t.icon:SetDesaturated((T.hidden or T.missing) and true or false)
      t.box:SetColors(s.panel, i == cur and a or s.border)
      t:Show()
    else t:Hide() end
  end
  local open = L and not L.hidden and not L.missing
  -- (onglet plus petit que le quadrillage : un sac de ta banque, par exemple)
  local size = math.min(#f.cells, (L and ns.isNum(L.size) and L.size > 0) and L.size or #f.cells)
  local used = 0
  if open then for slot = 1, size do if slotItem(L, slot) then used = used + 1 end end end
  f.title:SetText((L and ns.isStr(L.name) and L.name ~= "" and L.name) or src.title or ""); f.title:SetTextColor(rgb(a))
  -- (or de la banque : la banque de guilde en a, celle d'un personnage non)
  local info = {}
  if open then info[#info + 1] = used .. "/" .. size .. " cases" end
  if c.money then info[#info + 1] = ns.MoneyText(c.money) end
  f.info:SetText(table.concat(info, " · "))
  f.info:SetTextColor(rgb(s.muted))
  local hits = 0
  for slot, cell in ipairs(f.cells) do
    local id, cnt = slotItem(open and L or nil, slot)
    cell.id, cell.cnt = id, cnt
    if id then
      local name, quality = itemName(id)
      local hit = q == "" or (name ~= nil and ns.Fold(name):find(q, 1, true) ~= nil)
      if hit then hits = hits + 1 end
      cell.icon:SetTexture(itemIcon(id)); cell.icon:SetAlpha(hit and 1 or 0.15); cell.icon:Show()
      cell.count:SetText((cnt and cnt > 1) and tostring(cnt) or ""); cell.count:SetAlpha(hit and 1 or 0.3)
      local qc = quality and quality >= 2 and QCOLOR[quality]
      cell.box:SetColors(s.panel, (hit and qc) or s.border)
    else
      cell.icon:Hide(); cell.count:SetText("")
      cell.box:SetColors(s.panel, s.border, 0.55)
    end
    cell:SetShown((open and slot <= size) and true or false)
  end
  local msg = ""
  if not L then msg = src.notSeen or ""
  elseif L.hidden then msg = src.hidden or ""
  elseif L.missing then msg = src.missing or "" end
  f.msg:SetText(msg); f.msg:SetTextColor(rgb(s.muted))
  -- Derniers mouvements (tous onglets), du plus récent au plus ancien
  local log = src.log or {}
  f.recentTitle:SetText(src.noLog and "" or "Derniers mouvements"); f.recentTitle:SetTextColor(rgb(a))
  for i, l in ipairs(f.recent) do
    local e = not src.noLog and log[#log - i + 1]
    if l.sub then l.sub:SetText(""); l.sub:SetTextColor(rgb(s.muted)) end
    l:SetWordWrap(false)
    if e and f.wide then
      local what, who = logLine(e, false, true)
      l:SetText(what); l.sub:SetText(who); l:SetTextColor(rgb(s.text))
    elseif e then l:SetText(logLine(e, src.noWho)); l:SetTextColor(rgb(s.text or { 1, 1, 1 }))
    elseif i == 1 and not src.noLog then
      l:SetWordWrap(f.wide and true or false)
      l:SetText(src.logEmpty or "")
      l:SetTextColor(rgb(s.muted))
    else l:SetText("") end
  end
  if f.more then f.more:SetShown(not src.noLog and #log > 0) end
  if f.side then ns._Well(f.side, 0, 0, 0, 0) end
  local sb = hub.searchBox
  if sb and sb.count then
    sb.count:SetText(q ~= "" and (hits == 0 and "aucun résultat" or (hits .. " résultat" .. (hits > 1 and "s" or ""))) or "")
  end
  f:Show()
end

-- Objets reçus du jeu (noms, icônes) : la banque montrée est redessinée
ns._RefreshBankGrid = function()
  local src = hub.bankGridSrc
  if src and src.refresh then src.refresh() end
end

-- Liste d'une banque, onglet par onglet, dans l'ordre des cases du jeu (colonne par colonne) ; un même objet sur une
-- seule ligne, à la place de sa première case, avec le total de ses piles
function bankTabRows(layout, q, list, hiddenText, missingText)
  local GetInstant = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
  for _, L in ipairs(layout or {}) do
    local rows, seen = {}, {}
    local size = (ns.isNum(L.size) and L.size > 0) and L.size or (ns.GBANK_SLOTS or 98)
    for slot = 1, size do
      local id, cnt = slotItem(L, slot)
      if id then
        local r = seen[id]
        if r == nil then
          local name = itemName(id) or ""
          r = (q == "" or ns.Fold(name):find(q, 1, true)) and { id = id, n = 0, stacks = 0 } or false
          seen[id] = r
          if r then rows[#rows + 1] = r end
        end
        if r then r.n = r.n + (cnt or 1); r.stacks = r.stacks + 1 end
      end
    end
    if #rows > 0 or (q == "" and (L.hidden or L.missing)) then
      list[#list + 1] = { header = L.name, count = #rows }
      if L.hidden or L.missing then
        list[#list + 1] = { title = L.hidden and hiddenText or missingText, quality = 0, icon = L.icon or BAG_ICON }
      end
      for _, r in ipairs(rows) do
        local sub
        if GetInstant then
          local okI, _, _, isub = pcall(GetInstant, r.id)
          sub = okI and ns.isStr(isub) and isub ~= "" and isub or nil
        end
        if r.stacks > 1 then sub = (sub and (sub .. " · ") or "") .. r.stacks .. " piles" end
        list[#list + 1] = { id = r.id, sub = sub, right = "×" .. r.n }
      end
    end
  end
  return list
end
