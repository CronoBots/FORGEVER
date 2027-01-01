local _, ns = ...

-- Fiche d'un objet (24/12/2026) : tout ce que FORGEVER sait d'un objet, que tu l'aies ou non, équipement ou pas :
-- à quoi il sert (quêtes, métiers, sorts, caisses), d'où il vient, qui en a, ce qu'il vaut, ta note et ta marque.
-- Ouverte par une touche sur l'objet survolé, ou par /wfo objet <nom, lien ou numéro>.
-- La fiche réunit les lignes de l'infobulle, toutes options comprises et sans version courte : rien n'y est inventé.
-- Notes : une par objet, pour tout le compte, écrite dans la fiche et rappelée en bas de l'infobulle.

ns.ConfortDefine("infobulles", "Fiche et notes", {
  { key = "wishTip", label = "Étoile sur tes souhaits", desc = "Dans l'infobulle d'un objet de ta liste de souhaits.", def = true },
  { key = "noteTip", label = "Ta note et tes listes dans l'infobulle", desc = "La note que tu as écrite sur un objet et les listes où tu l'as mis, rappelées en bas de son infobulle.", def = false },
  { key = "sheetOpen", kind = "action", button = "Ouvrir…", label = "Fiche d'un objet", desc = "Tout ce que l'addon sait d'un objet. Une touche l'ouvre sur l'objet survolé : Options du jeu, Raccourcis, FORGEVER.",
    run = function() ns:ShowItemSheet() end },
})

-- Options que la fiche montre toujours, même éteintes dans l'infobulle
ns.SHEET_KEYS = { useQuest = true, useProf = true, useProfFull = true, useSkill = true, useClass = true, usePet = true, useTool = true, useFood = true, useSpecial = true,
  useAlt = true, useNone = true, crateTip = true, recipeTip = true }

-- Coupe un texte à n octets sans casser une lettre accentuée
function ns._CutText(s, n)
  if #s <= n then return s end
  while n > 0 and (s:byte(n + 1) or 0) >= 128 and (s:byte(n + 1) or 0) < 192 do n = n - 1 end
  return s:sub(1, n)
end

---------------------------------------------------------------------------
-- Notes
---------------------------------------------------------------------------
local function notes()
  if not ns.db then return {} end
  if type(ns.db.itemNotes) ~= "table" then ns.db.itemNotes = {} end
  return ns.db.itemNotes
end
function ns.ItemNote(id) local n = notes()[tonumber(id) or 0]; return ns.isStr(n) and n ~= "" and n or nil end
function ns.SetItemNote(id, text)
  id = tonumber(id)
  if not id then return end
  text = ns.isStr(text) and text:gsub("|", ""):gsub("^%s+", ""):gsub("%s+$", "") or ""
  text = ns._CutText(text, 200)
  notes()[id] = text ~= "" and text or nil
  -- (ta première note allume son rappel dans l'infobulle, une fois : c'est pour la relire que tu l'écris ; éteint
  -- ensuite par toi, il le reste)
  if text ~= "" and ns.db and not ns.db.noteTipSet then
    ns.db.noteTipSet = true
    if not ns:ConfortOn("noteTip") then ns:SetConfort("noteTip", true) end
  end
end

---------------------------------------------------------------------------
-- Listes personnelles (24/12/2026) : autant de listes nommées que tu veux (douze au plus), pour tout le compte ; un
-- objet peut être sur plusieurs. Une liste naît avec son premier objet et s'en va avec le dernier.
---------------------------------------------------------------------------
ns.LISTS_MAX = 12
local function lists()
  if not ns.db then return {} end
  if type(ns.db.itemLists) ~= "table" then ns.db.itemLists = {} end
  return ns.db.itemLists
end
local function listName(name)
  name = ns.isStr(name) and name:gsub("|", ""):gsub("%s+", " "):gsub("^ ", ""):gsub(" $", "") or ""
  return ns._CutText(name, 28)
end
local fold -- (défini plus bas)
local function listAt(name)
  local q = fold(name)
  for i, l in ipairs(lists()) do if fold(l.name) == q then return l, i end end
end
-- Tes listes, dans l'ordre où tu les as créées : { name, items = { [objet] = true } }
function ns.ItemLists() return lists() end
function ns.ItemListsOf(id)
  id = tonumber(id)
  local out = {}
  for _, l in ipairs(lists()) do if id and l.items[id] then out[#out + 1] = l.name end end
  return out
end
-- on : true l'y met, false l'en retire, nil bascule. Rend true, ou false et pourquoi (« name », « full »)
function ns.ItemListSet(id, name, on)
  id, name = tonumber(id), listName(name)
  if not id or name == "" then return false, "name" end
  local l, i = listAt(name)
  if on == nil then on = not (l and l.items[id]) end
  if on then
    if not l then
      if #lists() >= ns.LISTS_MAX then return false, "full" end
      l = { name = name, items = {} }
      table.insert(lists(), l)
    end
    l.items[id] = true
  elseif l then
    l.items[id] = nil
    if next(l.items) == nil then table.remove(lists(), i) end
  end
  return true
end
-- Renommer une liste (rend false si le nom est vide ou déjà pris) ; l'effacer
function ns.ItemListRename(old, new)
  new = listName(new)
  local l = listAt(listName(old))
  if not l or new == "" then return false end
  local other = listAt(new)
  if other and other ~= l then return false end
  l.name = new
  return true, new
end
function ns.ItemListDelete(name)
  local _, i = listAt(listName(name))
  if i then table.remove(lists(), i) return true end
  return false
end

table.insert(ns.TOOLTIP_EXTRA, function(tip, id, _, head)
  if ns._sheetAll or not id or not ns:ConfortOn("noteTip") then return end
  local n = ns.ItemNote(id)
  if n then head(); tip:AddLine("|cffffd100" .. ns.FrEn("Note", "Note") .. " :|r |cffffffff" .. n .. "|r", 1, 1, 1, true) end
  local on = ns.ItemListsOf(id)
  if #on > 0 then head(); tip:AddLine("|cffffd100" .. ns.FrEn(#on > 1 and "Listes" or "Liste", #on > 1 and "Lists" or "List") .. " :|r |cffffffff" .. table.concat(on, ", ") .. "|r", 1, 1, 1, true) end
end)

---------------------------------------------------------------------------
-- Trouver un objet par son nom (nos noms français et anglais), son lien ou son numéro
---------------------------------------------------------------------------
-- Minuscules et sans accents (« Étoffe », « étoffe » et « Etoffe » — c'est ainsi que le jeu l'écrit — se trouvent
-- tous en tapant l'un ou l'autre) ; l'apostrophe courbe vaut la droite
local FOLD = { ["à"] = "a", ["â"] = "a", ["ä"] = "a", ["ç"] = "c", ["é"] = "e", ["è"] = "e", ["ê"] = "e", ["ë"] = "e", ["î"] = "i", ["ï"] = "i",
  ["ô"] = "o", ["ö"] = "o", ["ù"] = "u", ["û"] = "u", ["ü"] = "u", ["ÿ"] = "y", ["ñ"] = "n" }
fold = function(s)
  s = s:lower():gsub("\195([\128-\158])", function(c) local b = c:byte(); return b ~= 151 and "\195" .. string.char(b + 32) or nil end)
  s = s:gsub("\195[\160-\191]", FOLD):gsub("\226\128\153", "'"):gsub("\197\147", "oe"):gsub("\197\146", "oe")
  return s
end
ns._FoldName = fold -- (tests)
local function scan(all, q, found)
  if not ns.isStr(all) then return end
  local low = fold(all)
  local at = 1
  while #found < 40 do
    local s = low:find(q, at, true)
    if not s then break end
    local ls = s
    while ls > 1 and low:byte(ls - 1) ~= 10 do ls = ls - 1 end
    local le = low:find("\n", s, true) or (#low + 1)
    local id, names = low:sub(ls, le - 1):match("^(%d+)=(.*)$")
    if id then found[#found + 1] = { id = tonumber(id), names = names } end
    at = le + 1
  end
end
-- Le numéro de l'objet, ou nil ; et combien d'objets portent ce nom ou le contiennent
function ns.FindItem(text)
  if not ns.isStr(text) then return nil, 0 end
  text = text:gsub("^%s+", ""):gsub("%s+$", "")
  local id = tonumber(text:match("^%d+$")) or tonumber(text:match("item:(%d+)"))
  if id then return id, 1 end
  local q = fold(text)
  if #q < 3 then return nil, 0 end
  local found = {}
  scan(ns.OBJETS_NOMS, q, found)
  scan(ns.ITEMS_NAME_FR, q, found)
  local best, rank
  for _, f in ipairs(found) do
    local r = 3
    for name in (f.names .. "|"):gmatch("([^|]*)|") do
      if name == q then r = 1 elseif r > 2 and name:sub(1, #q) == q then r = 2 end
    end
    f.rank = r
    -- (le nom exact d'abord, puis celui qui commence ainsi, puis le plus court)
    if not best or r < rank or (r == rank and #f.names < #best.names) then best, rank = f, r end
  end
  return best and best.id or nil, #found, rank, found
end
-- Tous les objets dont le nom contient ce texte (40 au plus), sans doublon : le nom exact d'abord, puis ceux qui
-- commencent ainsi, puis les autres, les plus courts d'abord. { { id, rank }, … }
function ns.FindItems(text)
  local _, _, _, found = ns.FindItem(text)
  local out, seen = {}, {}
  for _, f in ipairs(found or {}) do
    if not seen[f.id] then seen[f.id] = true; out[#out + 1] = { id = f.id, rank = f.rank or 3, len = #f.names } end
  end
  table.sort(out, function(a, b)
    if a.rank ~= b.rank then return a.rank < b.rank end
    if a.len ~= b.len then return a.len < b.len end
    return a.id < b.id
  end)
  return out
end

---------------------------------------------------------------------------
-- Les lignes de la fiche : celles de l'infobulle, toutes options comprises
---------------------------------------------------------------------------
-- Nombre de victoires relevées derrière la chance écrite par ns:SourceText (même boss, même jeton), ou nil
function ns.ItemDropKills(id)
  local ok, n = pcall(function()
    local info = ns.ItemInfo("item:" .. id)
    local d = info and info.db
    if not (d and ns.isStr(d.src)) then return nil end
    local t, _, npc = ns.ParseSource(d.src)
    if t ~= "d" then return nil end
    if npc == "-1" and ns.LearnedBoss then npc = ns.LearnedBoss(d.id) or npc end
    local p, kills = ns.DropChance(npc, ns.TOKEN_ITEMS and ns.TOKEN_ITEMS[d.id] or d.id)
    return p and kills
  end)
  return ok and ns.isNum(n) and n or nil
end
local function strip(s) return (tostring(s or ""):gsub("^%s+", "")) end
function ns.ItemSheetLines(id)
  id = tonumber(id)
  local out = {}
  if not id then return out end
  local okI, name, link = pcall(function() return C_Item.GetItemInfo(id) end)
  link = okI and ns.isStr(link) and link or ("item:" .. id)
  local C = {}
  function C:AddLine(t) out[#out + 1] = { tostring(t or "") } end
  function C:AddDoubleLine(a, b) out[#out + 1] = { tostring(a or ""), tostring(b or "") } end
  function C:GetItem() return okI and name or nil, link end
  function C:NumLines() return #out end
  ns._sheetAll = true
  pcall(ns._OnTooltipItem, C)
  ns._sheetAll = false
  -- (sans la ligne vide ni le titre « FORGEVER » de l'infobulle)
  local clean = {}
  for _, l in ipairs(out) do
    local a = strip(l[1])
    if not (l[2] == nil and (a == "" or a:gsub("|T.-|t%s*", ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "") == "FORGEVER")) then clean[#clean + 1] = l end
  end
  -- Sur combien de victoires repose la chance de butin d'un boss (fiche seulement ; la chance de Classic est déjà dite)
  local kills = ns.ItemDropKills(id)
  if kills then clean[#clean + 1] = { "|cff9a9a9a" .. string.format(ns.FrEn("Chance de butin : %s victoires relevées (Wowhead Forever)", "Drop chance: %s recorded kills (Wowhead Forever)"), ns.BigNum(kills)) .. "|r" } end
  -- D'où il vient (24/12/2026) : la recette qui le fabrique, puis marchands, butin, dépeçage, pêche, récolte et
  -- désenchantement — nos propres données, les mêmes que la page des métiers
  local from = ns.ItemFrom(id)
  if #from > 0 then
    clean[#clean + 1] = { "|cffffd100" .. ns.FrEn("D'où il vient", "Where it comes from") .. "|r" }
    -- (une ligne entière chacune : un nom, un lieu et une distance ne tiennent pas dans la moitié droite)
    for _, l in ipairs(from) do clean[#clean + 1] = { "   " .. (l[1] ~= "" and "|cff9a9a9a" .. l[1] .. " :|r " or "   ") .. "|cffffffff" .. l[2] .. "|r" } end
  end
  return clean
end
-- { { titre, texte }, … } : huit lignes au plus
function ns.ItemFrom(id)
  id = tonumber(id)
  local out = {}
  if not id then return out end
  local okR, e = pcall(function() return ns.RecipeSpellOfItem and ns.RecipeSpellOfItem(id) and ns:RecipeByCode("i" .. id) end)
  if okR and type(e) == "table" and e.line then
    out[#out + 1] = { ns.FrEn("Fabriqué", "Crafted"), ns.RecipeLineLabel(e.line) .. ((e.skill or 0) > 0 and " (" .. e.skill .. ")" or "") }
  end
  local okW, where = pcall(function() return ns.ReagentWhere and ns.ReagentWhere(id, 7) end)
  for _, l in ipairs(okW and type(where) == "table" and where or {}) do
    if #out >= 8 then break end
    if ns.isStr(l[2]) and l[2] ~= "" then out[#out + 1] = { ns.isStr(l[1]) and l[1] or "", l[2] } end
  end
  -- (vendu par un marchand, d'après ce que tu as vu ou nos prix de base, quand rien d'autre ne le dit)
  local hasVendor = false
  for _, l in ipairs(out) do if l[1] == ns.Tr("Marchand") then hasVendor = true end end
  if not hasVendor and #out < 8 then
    local okV, price = pcall(function() return ns:VendorPrice(id) end)
    if okV and ns.isNum(price) and price > 0 then
      out[#out + 1] = { ns.Tr("Marchand"), ns.MoneyShort(price) .. (ns.VendorLimited and ns.VendorLimited(id) and " · " .. ns.Tr("stock limité") or "") }
    end
  end
  return out
end

---------------------------------------------------------------------------
-- Fenêtre
---------------------------------------------------------------------------
local win, shown
local LINES, W = 16, 440
local function mark(id) return ns.ConfortIsKept and ns.ConfortIsKept(id) and "keep" or ns.ConfortIsJunk and ns.ConfortIsJunk(id) and "junk" or nil end
-- Largeur des deux colonnes d'une ligne : la moitié gauche prend ce que la droite laisse, et l'inverse ; à défaut 45 et 55 %
local function wide(fs)
  local f = fs.GetUnboundedStringWidth or fs.GetStringWidth
  local ok, w = pcall(f, fs)
  return ok and ns.isNum(w) and w > 0 and w + 2 or nil
end
local function columns(left, right)
  local all = W - 28
  local l, r = wide(left), wide(right)
  if l and r then
    if r <= all * 0.55 then return all - r - 6, r end
    if l <= all * 0.45 then return l, all - l - 6 end
  end
  return all * 0.45, all * 0.55
end
local function draw()
  if not (win and shown) then return end
  local E = ns.HubEnv
  local id = shown
  local okI, name, _, quality, _, _, _, _, _, _, icon = pcall(function() return C_Item.GetItemInfo(id) end)
  name = okI and ns.isStr(name) and name or (ns.KeptItemName and ns.KeptItemName(id)) or ("#" .. id)
  win.box:SetColors(E.skin().panel, E.skin().border)
  win.icon:SetTexture(okI and icon or "Interface\\Icons\\INV_Misc_QuestionMark")
  win.title:SetText(name)
  local col = E.QCOLOR[okI and ns.isNum(quality) and quality or 1] or E.skin().text
  win.title:SetTextColor(col[1], col[2], col[3])
  -- Sous le nom : combien tu en as, dans tes sacs et à la banque
  local okB, bags = pcall(function() return C_Item.GetItemCount(id) end)
  local okA, all = pcall(function() return C_Item.GetItemCount(id, true) end)
  bags = okB and ns.isNum(bags) and bags or 0
  local bank = math.max(0, (okA and ns.isNum(all) and all or bags) - bags)
  local sub = {}
  if bags > 0 then sub[#sub + 1] = string.format(ns.FrEn("Sacs : %d", "Bags: %d"), bags) end
  if bank > 0 then sub[#sub + 1] = string.format(ns.FrEn("Banque : %d", "Bank: %d"), bank) end
  win.sub:SetText(table.concat(sub, "  ·  ")); win.sub:SetTextColor(E.rgb(E.skin().muted))
  win.title:ClearAllPoints(); win.title:SetPoint("LEFT", win.icon, "RIGHT", 10, #sub > 0 and 7 or 0)
  -- (les lignes refont toute l'infobulle et cherchent d'où vient l'objet : la molette reprend celles déjà calculées ;
  -- tout autre affichage — une marque, une liste, l'objet enfin chargé — les refait)
  local lines = win.wheel == true and win.linesOf == id and type(win.lines) == "table" and win.lines or nil
  if not lines then lines = ns.ItemSheetLines(id); win.lines, win.linesOf = lines, id end
  win.wheel = false
  win.off = math.max(0, math.min(win.off, #lines - LINES))
  for i = 1, LINES do
    local l = lines[win.off + i]
    win.left[i]:SetText(l and l[1] or ""); win.right[i]:SetText(l and l[2] or "")
    local lw, rw = W - 28, (W - 28) * 0.55
    if l and l[2] then lw, rw = columns(win.left[i], win.right[i]) end
    win.left[i]:SetWidth(lw); win.right[i]:SetWidth(rw)
  end
  win.none:SetText(#lines == 0 and ns.FrEn("Rien de connu sur cet objet pour l'instant.", "Nothing known about this item yet.") or "")
  win.none:SetTextColor(E.rgb(E.skin().muted))
  win.more:SetText(#lines > LINES and string.format(ns.FrEn("Molette : %d lignes de plus", "Wheel: %d more lines"), #lines - LINES) or "")
  win.more:SetTextColor(E.rgb(E.skin().muted))
  if not win.note:HasFocus() then win.note:SetText(ns.ItemNote(id) or "") end
  win.note:SetTextColor(E.rgb(E.skin().text)); win.noteBox:SetColors(E.skin().panel, E.skin().border)
  win.noteLabel:SetTextColor(E.rgb(E.skin().muted))
  local m = mark(id)
  win.keep.text:SetText((m == "keep" and "|cff59ff73" or "") .. ns.FrEn("À garder", "Keep") .. (m == "keep" and " ✓|r" or "")); win.keep:Restyle()
  win.sell.text:SetText((m == "junk" and "|cffffd100" or "") .. ns.FrEn("À vendre", "Sell") .. (m == "junk" and " ✓|r" or "")); win.sell:Restyle()
  local mine = ns.ItemListsOf(id)
  win.lists.text:SetText(ns.FrEn("Listes", "Lists") .. (#mine > 0 and (" (" .. #mine .. ")") or "")); win.lists:Restyle()
  -- Volet des listes : une ligne par liste (cochée si l'objet y est), puis de quoi en créer une
  local P = win.panel
  if P:IsShown() then
    P.box:SetColors(E.skin().panel, E.skin().border)
    local all = ns.ItemLists()
    for i = 1, ns.LISTS_MAX do
      local b, l = P.rows[i], all[i]
      if l then
        local n = 0
        for _ in pairs(l.items) do n = n + 1 end
        b.name = l.name
        b.text:SetText((l.items[id] and "|cff59ff73✓|r " or "    ") .. l.name .. " |cff9a9a9a(" .. n .. ")|r"); b:Restyle(); b:Show()
      else b.name = nil; b:Hide() end
    end
    P.newLabel:ClearAllPoints(); P.newLabel:SetPoint("TOPLEFT", 10, -12 - #all * 26)
    P.newLabel:SetText(#all >= ns.LISTS_MAX and ns.FrEn("Douze listes : c'est le maximum.", "Twelve lists: that is the most.") or ns.FrEn("Nouvelle liste (Entrée)", "New list (Enter)"))
    P.newLabel:SetTextColor(E.rgb(E.skin().muted))
    P.new:SetShown(#all < ns.LISTS_MAX); P.newBox:SetColors(E.skin().panel, E.skin().border); P.new:SetTextColor(E.rgb(E.skin().text))
    P:SetHeight(24 + #all * 26 + (#all < ns.LISTS_MAX and 50 or 22))
  end
  win.close:Restyle()
end
local function build()
  local E = ns.HubEnv
  local f = CreateFrame("Frame", "FORGEVERFicheObjet", UIParent)
  f:SetSize(W, 78 + LINES * 16 + 74); f:SetPoint("CENTER", 0, 40); f:SetFrameStrata("DIALOG"); f:SetClampedToScreen(true)
  f:EnableMouse(true); f:SetMovable(true); f:RegisterForDrag("LeftButton")
  f:SetScript("OnDragStart", f.StartMoving); f:SetScript("OnDragStop", f.StopMovingOrSizing)
  if f.SetToplevel then f:SetToplevel(true) end
  E.shadow(f); f.box = E.box(f, "BACKGROUND", 10)
  f.icon = f:CreateTexture(nil, "ARTWORK"); f.icon:SetSize(32, 32); f.icon:SetPoint("TOPLEFT", 14, -12)
  if f.icon.SetTexCoord then f.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93) end
  f.title = E.text(f, "GameFontNormal", 15, "bold"); f.title:SetPoint("LEFT", f.icon, "RIGHT", 10, 0); f.title:SetWidth(W - 110); f.title:SetJustifyH("LEFT")
  f.title:SetWordWrap(false)
  f.sub = E.text(f, "GameFontHighlightSmall", 11); f.sub:SetPoint("TOPLEFT", f.title, "BOTTOMLEFT", 0, -3)
  f.close = E.makeButton(f, "×", 26, 24, function() f:Hide() end, "ghost"); f.close:SetPoint("TOPRIGHT", -8, -8)
  f.left, f.right, f.off = {}, {}, 0
  for i = 1, LINES do
    local l = E.text(f, "GameFontHighlightSmall", 12); l:SetPoint("TOPLEFT", 14, -54 - (i - 1) * 16); l:SetJustifyH("LEFT"); l:SetWordWrap(false)
    local r = E.text(f, "GameFontHighlightSmall", 12); r:SetPoint("TOPRIGHT", -14, -54 - (i - 1) * 16); r:SetJustifyH("RIGHT"); r:SetWordWrap(false)
    r:SetWidth((W - 28) * 0.55)
    f.left[i], f.right[i] = l, r
  end
  f.none = E.text(f, "GameFontHighlight", 12); f.none:SetPoint("TOPLEFT", 14, -58); f.none:SetWidth(W - 28); f.none:SetJustifyH("LEFT")
  f.more = E.text(f, "GameFontHighlightSmall", 11); f.more:SetPoint("BOTTOMRIGHT", -14, 70)
  f.noteLabel = E.text(f, "GameFontHighlightSmall", 11); f.noteLabel:SetPoint("BOTTOMLEFT", 14, 70); f.noteLabel:SetText(ns.FrEn("Ta note", "Your note"))
  local eb = CreateFrame("EditBox", nil, f)
  eb:SetSize(W - 28, 26); eb:SetPoint("BOTTOMLEFT", 14, 40); eb:SetAutoFocus(false); eb:SetMaxLetters(200)
  if eb.SetFontObject then eb:SetFontObject("GameFontHighlightSmall") end
  eb:SetTextInsets(8, 8, 0, 0)
  f.noteBox = E.box(eb, "BACKGROUND", 6)
  local function save() if shown then ns.SetItemNote(shown, eb:GetText()) end end
  eb:SetScript("OnEnterPressed", function(self) save(); self:ClearFocus() end)
  eb:SetScript("OnEscapePressed", function(self) self:SetText(shown and ns.ItemNote(shown) or ""); self:ClearFocus() end)
  eb:SetScript("OnEditFocusLost", save)
  f.note = eb
  local function toggle(kind)
    if not shown then return end
    ns.ConfortMark(shown, mark(shown) ~= kind and kind or nil)
    draw()
  end
  f.keep = E.makeButton(f, "", 130, 24, function() toggle("keep") end); f.keep:SetPoint("BOTTOMLEFT", 14, 10)
  f.sell = E.makeButton(f, "", 130, 24, function() toggle("junk") end); f.sell:SetPoint("LEFT", f.keep, "RIGHT", 8, 0)
  -- Listes personnelles : un volet à droite de la fiche
  local P = CreateFrame("Frame", nil, f)
  P:SetSize(230, 80); P:SetPoint("BOTTOMLEFT", f, "BOTTOMRIGHT", 4, 0); P:EnableMouse(true)
  E.shadow(P); P.box = E.box(P, "BACKGROUND", 10)
  P.rows = {}
  for i = 1, ns.LISTS_MAX do
    local b
    b = E.makeButton(P, "", 210, 22, function()
      if shown and b.name then ns.ItemListSet(shown, b.name); draw(); if ns.RefreshItemReview then ns.RefreshItemReview() end end
    end, "ghost")
    b:SetPoint("TOPLEFT", 10, -10 - (i - 1) * 26)
    if b.text.SetJustifyH then b.text:ClearAllPoints(); b.text:SetPoint("LEFT", 8, 0); b.text:SetJustifyH("LEFT") end
    P.rows[i] = b
  end
  P.newLabel = E.text(P, "GameFontHighlightSmall", 11)
  local nb = CreateFrame("EditBox", nil, P)
  nb:SetSize(210, 24); nb:SetPoint("TOPLEFT", P.newLabel, "BOTTOMLEFT", 0, -4); nb:SetAutoFocus(false); nb:SetMaxLetters(24)
  if nb.SetFontObject then nb:SetFontObject("GameFontHighlightSmall") end
  nb:SetTextInsets(8, 8, 0, 0)
  P.newBox = E.box(nb, "BACKGROUND", 6)
  nb:SetScript("OnEnterPressed", function(self)
    if shown then
      local ok = ns.ItemListSet(shown, self:GetText(), true)
      if ok then self:SetText("") end
    end
    self:ClearFocus(); draw(); if ns.RefreshItemReview then ns.RefreshItemReview() end
  end)
  nb:SetScript("OnEscapePressed", function(self) self:SetText(""); self:ClearFocus() end)
  P.new = nb
  P:Hide()
  f.panel = P
  f.lists = E.makeButton(f, "", 130, 24, function() P:SetShown(not P:IsShown()); draw() end); f.lists:SetPoint("LEFT", f.sell, "RIGHT", 8, 0)
  f:EnableMouseWheel(true)
  f:SetScript("OnMouseWheel", function(self, d) self.off = self.off - d * 3; self.wheel = true; draw() end)
  f:SetScript("OnHide", function() if shown and eb:HasFocus() then save(); eb:ClearFocus() end end)
  f:Hide()
  if UISpecialFrames then table.insert(UISpecialFrames, "FORGEVERFicheObjet") end
  return f
end
ns._ItemSheet = function() return win, shown end -- (tests)

-- Plusieurs objets portent ce nom : la liste, un clic ouvre la fiche
local found, foundList
local function drawFound()
  if not found then return end
  local E = ns.HubEnv
  found:List(foundList or {}, function(r, x)
    local ok, name, _, quality, _, _, _, _, _, _, icon = pcall(function() return C_Item.GetItemInfo(x.id) end)
    name = ok and ns.isStr(name) and name or (ns.CraftItemName and ns.CraftItemName(x.id)) or ("#" .. x.id)
    local have = 0
    pcall(function() have = C_Item.GetItemCount(x.id, true) or 0 end)
    r:Fill(x, { icon = ok and icon or nil, name = name, color = E.QCOLOR[ok and ns.isNum(quality) and quality or 1], link = "item:" .. x.id,
      info = ns.isNum(have) and have > 0 and string.format(ns.FrEn("tu en as %d", "you have %d"), have) or "",
      click = function() ns:ShowItemSheet(tostring(x.id)) end })
  end, ns.FrEn("Aucun objet de ce nom.", "No item by that name."))
end
ns._ItemFound = function() return found, foundList end -- (tests)
local function showFound(text, list)
  if not found then found = ns.ToolWindow("FORGEVERObjetsTrouves", "Objets trouvés", 400, 58, 12, function() drawFound() end) end
  foundList = list
  found.off = 0
  found.title:SetText(ns.FrEn("Objets trouvés", "Items found"))
  found.hint:SetText(string.format(ns.FrEn("%d objets pour « %s ». Clique celui que tu cherches.", "%d items for “%s”. Click the one you want."), #list, text)
    .. (#list >= 40 and " " .. ns.FrEn("Écris un nom plus long pour en voir moins.", "Type a longer name to see fewer.") or ""))
  for _, x in ipairs(list) do if C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, x.id) end end
  found:Show(); drawFound()
  -- (noms pas encore chargés par le jeu : relus un instant après)
  C_Timer.After(0.6, function() if found:IsShown() and foundList == list then drawFound() end end)
end

-- what : numéro, lien ou nom ; sans rien, l'objet survolé
function ns:ShowItemSheet(what)
  local id, n
  if what == nil or what == "" then
    local ok, _, link = pcall(function() return GameTooltip:GetItem() end)
    id = ok and ns.isStr(link) and tonumber(link:match("item:(%d+)")) or nil
    if not id then ns.Notice(ns.FrEn("Survole un objet, ou écris /wfo objet suivi de son nom.", "Hover an item, or type /wfo item followed by its name.")) return end
  else
    local rank
    id, n, rank = ns.FindItem(what)
    if not id then ns.Notice(ns.FrEn("Aucun objet de ce nom.", "No item by that name.")) return end
    -- (plusieurs objets et aucun ne porte exactement ce nom : la liste, tu choisis)
    if (n or 0) > 1 and rank ~= 1 then
      local list = ns.FindItems(what)
      if #list > 1 then showFound(tostring(what):gsub("^%s+", ""):gsub("%s+$", ""), list) return end
    end
  end
  if win and win:IsShown() and shown == id and (what == nil or what == "") then win:Hide() return end -- (même touche, même objet : fermée)
  if not win then win = build() end
  shown = id; win.off = 0
  if ns.ItemUsesWarm then ns.ItemUsesWarm() end
  if C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, id) end
  win:Show(); draw()
  -- (objet pas encore chargé par le jeu : nom et lignes relus un instant après)
  C_Timer.After(0.6, function() if win:IsShown() and shown == id then draw() end end)
  return id
end
_G["BINDING_NAME_FORGEVER_ITEM"] = ns.FrEn("Fiche de l'objet survolé", "Sheet of the hovered item")
