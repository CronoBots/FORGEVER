local ADDON, ns = ...

-- Sacs rangés par usage (18/12/2026, demandé : « que les items soient séparés selon leur utilisation ») : une fenêtre
-- pour tous tes sacs, une rubrique par usage, dans un ordre logique (19/12/2026 : pierre de foyer à part, munitions,
-- métiers avec outils et objets à temps de recharge, marques d'honneur ; objets de quêtes finies dans Inutile ; prix
-- du marchand sur les objets inutiles, de l'HV sur l'artisanat ; roue des réglages des sacs). Réglages › Cadres › Icônes des sacs, coupé au départ : coupé, les sacs du jeu restent tels quels.
-- Les cases sont celles du jeu (modèle ContainerFrameItemButtonTemplate des fenêtres de sacs de Blizzard,
-- Blizzard_UIPanels_Game/Mainline/ContainerFrame.lua, branche forever) : clic gauche, clic droit, glisser, Maj + clic
-- pour couper une pile, vente chez le marchand… exactement comme dans les sacs du jeu, aucune action faite par l'addon.
-- Chaque case est posée sur un cadre porteur dont l'identifiant est le numéro du sac (le jeu lit le sac sur le parent :
-- rien n'est écrit dans les attributs des cases). Les rubriques se refont hors combat ; en combat, chaque case garde sa
-- place et montre ce qu'elle contient (un butin ramassé apparaît dans les places libres jusqu'à la fin du combat).

-- (12 colonnes, titres serrés : plus large et bien moins haute, 19/12/2026 : « optimise encore, plus professionnel »)
local SIZE, GAP, COLS, PAD, HEAD = 37, 4, 12, 10, 17
local SEP, INNER = 16, COLS * (SIZE + GAP) - GAP -- (écart entre deux rubriques d'une ligne, largeur utile)
-- Ordre (19/12/2026 : « consommables près de la PdF, équipement juste au-dessus des places libres et artisanat juste
-- au-dessus ») : en haut ce qui sert tout de suite, puis quêtes et JcJ, l'inutile à vendre, et en bas ce qu'on range
local ORDER = {
  { "hearth", "PdF" }, { "cons", "Consommables" }, { "prof", "Métiers" },
  { "quest", "Quêtes" }, { "marks", "JcJ" }, { "other", "Autres" }, { "junk", "Inutile" },
  { "craft", "Artisanat" }, { "equip", "Équipement lié" }, { "boe", "Lié quand équipé" }, { "free", "Places libres" },
  { "ammo", "Munitions" }, -- (tout en bas, 19/12/2026 : « les munitions doivent être tout en dessous »)
}
-- Rubriques dont chaque objet montre son prix de revente (et la rubrique le total)
local PRICED = { junk = true, craft = true }
ns.BAG_VIEW_ORDER = ORDER -- (tests)

local function bags()
  local last = NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS or 4
  local out = {}
  for b = 0, last do out[#out + 1] = b end
  return out
end
local function on() return ns.ConfortOn and ns:ConfortOn("bagView") end
local function inCombat() return InCombatLockdown and InCombatLockdown() end

-- Usage d'un objet d'après ce que le jeu dit de lui (classe d'objet, objet de quête, qualité) et tes marques
-- « à garder » / « à vendre » (Alt + clic droit)
-- Classes d'objets du jeu : 0 consommable, 1 sac, 2 arme, 3 gemme, 4 armure, 5 composant, 6 projectile, 7 artisanat,
-- 8 amélioration, 9 recette, 11 carquois, 12 quête, 13 clé, 15 divers, 16 glyphe
local CLASS = { [0] = "cons", [6] = "ammo", [2] = "equip", [4] = "equip", [3] = "craft", [5] = "craft", [7] = "craft",
  [8] = "craft", [9] = "craft", [16] = "craft", [12] = "quest" }
-- Pierre de foyer ; marques d'honneur des champs de bataille (Goulet, Arathi, Alterac) ; outils de métier et objets à temps
-- de recharge des artisans (numéros des objets du jeu, Wowhead Forever)
local HEARTH = { [6948] = true }
-- JcJ (19/12/2026 : « JcJ doit reprendre le fanion et toutes les marques ») : marques d'honneur de tous les champs de
-- bataille (Goulet, Arathi, Alterac, îles des Sombrelances) et étendards de bataille (numéros d'ItemSparse, client Forever)
local MARKS = { [19322] = true, [20558] = true, [20559] = true, [20560] = true, [274895] = true,
  [18606] = true, [18607] = true, [19045] = true, [19046] = true, [279972] = true, [279973] = true }
local PROF = {
  [2901] = true, [7005] = true, [5956] = true, [6219] = true, [10498] = true, [4471] = true, -- pioche, couteau à dépecer, marteau de forgeron, clé plate, micro-ajusteur, silex
  [6218] = true, [6339] = true, [11130] = true, [11145] = true, [16207] = true, -- bâtonnets runiques d'enchanteur
  [6256] = true, [6365] = true, [6366] = true, [6367] = true, [12225] = true, [19022] = true, [19970] = true, -- cannes à pêche
  [9149] = true, [15846] = true, -- pierre philosophale (transmutations), salière (temps de recharge)
}
local function named(info, fr, en)
  local n = type(info.itemName) == "string" and info.itemName or nil
  return n ~= nil and (n:find(fr, 1, true) ~= nil or n:find(en, 1, true) ~= nil)
end
local classOf = {} -- (classe d'objet par numéro, lue une fois)
function ns.BagCategory(info, quest)
  if type(info) ~= "table" or not info.itemID then return "free" end
  local id = info.itemID
  local kept = ns.ConfortIsKept and ns.ConfortIsKept(id)
  if HEARTH[id] then return "hearth" end
  if not kept and ((ns.ConfortIsJunk and ns.ConfortIsJunk(id)) or info.quality == 0) then return "junk" end
  -- (avant les quêtes : les marques servent aux quêtes de leur champ de bataille, celles d'Arathi y partaient)
  if MARKS[id] or named(info, "Marque d'honneur", "Mark of Honor") or named(info, "Marque d’honneur", "Mark of Honor") then return "marks" end
  if type(quest) == "table" and quest.questID then return "quest" end -- (objet qui commence une quête)
  -- Commissions d'artisan (19/12/2026 : « doivent être considérées comme objets de quête ») : 183 objets du client
  -- Forever, tous « Commission d'… » / « …'s Writ » (ItemSparse)
  if named(info, "Commission d", "'s Writ") then return "quest" end
  local classID = classOf[id]
  if classID == nil and C_Item and C_Item.GetItemInfoInstant then
    local ok, _, _, _, _, _, c = pcall(C_Item.GetItemInfoInstant, id)
    classID = ok and c or false
    classOf[id] = classID
  end
  -- Objet d'une quête finie ou abandonnée : inutile (mêmes gardes que la liste des objets de quête oubliés : objet de
  -- quête ou invendable, pas verrouillé ; un objet qui se vend peut servir à autre chose)
  if not kept and not info.isLocked and (classID == 12 or info.hasNoValue) and ns.QuestLeftover and ns.QuestLeftover(id) then return "junk", "done" end
  if type(quest) == "table" and quest.isQuestItem then return "quest" end
  if PROF[id] then return "prof" end
  local cat = CLASS[classID or -1] or "other"
  -- Équipement en deux (19/12/2026 : « les objets liés au personnage et ceux liés quand équipés, possibles de revendre ») :
  -- pas encore lié, il peut se vendre à l'HV ou s'échanger
  if cat == "equip" and info.isBound == false then return "boe" end
  return cat
end

-- Prix de revente d'une case (pile entière), 0 si invendable ou pas encore connu du jeu
local function sellPrice(info)
  if not info or info.hasNoValue or not (C_Item and C_Item.GetItemInfo) then return 0 end
  local ok, p = pcall(function() return select(11, C_Item.GetItemInfo(info.itemID)) end)
  return (ok and ns.isNum(p) and p or 0) * (info.stackCount or 1)
end
-- Prix montré (19/12/2026 : « celui du marchand pour les objets inutiles et de l'HV pour le reste ») : l'inutile au prix
-- du marchand ; l'artisanat à ce qu'il vaut vraiment à l'HV (rien tant que l'HV n'en a pas vu)
local function shownPrice(info, cat)
  if cat == "junk" then return sellPrice(info) end
  if not (info and ns.AHValue) then return 0 end
  local ok, p = pcall(ns.AHValue, ns, info.itemID, info.hyperlink)
  return (ok and ns.isNum(p) and p > 0) and math.floor(p * (info.stackCount or 1)) or 0
end
ns._BagSellPrice = sellPrice -- (tests)
-- Indice du prix : la plus grande pièce seulement (« 3 » et une pièce d'or), pour tenir sur la case
local COINS = { { 10000, "Interface\\MoneyFrame\\UI-GoldIcon" }, { 100, "Interface\\MoneyFrame\\UI-SilverIcon" }, { 1, "Interface\\MoneyFrame\\UI-CopperIcon" } }
function ns.BagPriceHint(copper)
  if not ns.isNum(copper) or copper <= 0 then return "" end
  for _, c in ipairs(COINS) do
    if copper >= c[1] then return math.floor(copper / c[1]) .. "|T" .. c[2] .. ":0|t" end
  end
  return ""
end

local win, holders, pool, heads = nil, {}, {}, {}
local priceText, priceID, doneID = {}, {}, {} -- (prix affiché, objet qu'il concerne, objet de quête finie, par case)
-- Case qui en représente plusieurs (piles identiques réunies, places libres en une case) : { id = objet ou 0, slots }
local merged = {}
local function mergedCount(m)
  local n = 0
  for _, t in ipairs(m.slots) do
    local ok, i = pcall(C_Container.GetContainerItemInfo, t[1], t[2])
    i = ok and type(i) == "table" and i or nil
    if m.id == 0 then if not i then n = n + 1 end
    elseif i and i.itemID == m.id then n = n + (i.stackCount or 1) end
  end
  return n
end
ns._BagPriceText = priceText -- (tests)
local function holder(bag)
  local h = holders[bag]
  if not h then h = CreateFrame("Frame", nil, win); h:SetAllPoints(win); h:SetID(bag); holders[bag] = h end
  return h
end
-- Une case du jeu par emplacement de sac, créée une fois
local function button(bag, slot)
  pool[bag] = pool[bag] or {}
  local b = pool[bag][slot]
  if not b then
    local ok, made = pcall(CreateFrame, "ItemButton", nil, holder(bag), "ContainerFrameItemButtonTemplate")
    if not ok then return nil end
    b = made
    b:SetID(slot)
    b:SetSize(SIZE, SIZE)
    pool[bag][slot] = b
  end
  return b
end
local function each(fn)
  for bag, list in pairs(pool) do
    for slot, b in pairs(list) do if b:IsShown() then fn(b, bag, slot) end end
  end
end
-- Pour les marques et flèches des sacs (Overlays.lua, ConfortSacsIcones.lua) : aussi sur nos cases
function ns.BagViewEach(fn) if win and win:IsShown() then each(fn) end end

-- Pièce de camelote du jeu affichée sur la case (chez le marchand, coin en haut à gauche)
local function junkShown(b)
  local j = b.JunkIcon
  return type(j) == "table" and j.IsShown and j:IsShown() and true or false
end
-- Contenu d'une case, comme les sacs du jeu le dessinent (ContainerFrameMixin:UpdateItems)
-- Place vide d'un sac spécial (carquois, sac d'herbes…) : l'icône de ce sac, pâle, dans la case (19/12/2026 : « comment
-- montrer que ces places sont réservées à d'autres objets ? »)
local reserved, resTex = {}, {} -- (icône du sac spécial, par sac ; texture posée sur la case)
local function markReserved(b, bag, empty)
  local icon = empty and reserved[bag] or nil
  if icon and not resTex[b] then
    resTex[b] = b:CreateTexture(nil, "ARTWORK", nil, 1)
    resTex[b]:SetPoint("TOPLEFT", 6, -6); resTex[b]:SetPoint("BOTTOMRIGHT", -6, 6)
    pcall(resTex[b].SetDesaturated, resTex[b], true); resTex[b]:SetAlpha(0.45)
  end
  if resTex[b] then
    if icon then resTex[b]:SetTexture(icon) end
    resTex[b]:SetShown(icon and true or false)
  end
end
ns._BagReserved = function(b) return resTex[b] and resTex[b]:IsShown() and true or false end -- (tests)
-- Temps de recharge d'une case (20/12/2026 : « le tamis à sel reste bloqué sur 3 jours, il reste bien moins ») : quand
-- l'ordinateur est allumé depuis longtemps, le compteur du jeu est reparti de zéro et il donne un début de recharge dans
-- le futur ; le décompte de la case restait alors sur la durée entière. Remis en place comme ailleurs (ConfortBarre.lua)
local WRAP = 2 ^ 32 / 1000
local function fixCooldown(b, bag, slot)
  local cd = rawget(b, "Cooldown") or (b.GetName and b:GetName() and _G[b:GetName() .. "Cooldown"])
  if type(cd) ~= "table" or not (cd.SetCooldown and C_Container and C_Container.GetContainerItemCooldown and GetTime) then return end
  local ok, start, dur, enable = pcall(C_Container.GetContainerItemCooldown, bag, slot)
  if not (ok and ns.isNum(start) and ns.isNum(dur) and dur > 0) then return end
  local now = GetTime()
  if start > now and start - WRAP + dur > now and enable ~= 0 then pcall(cd.SetCooldown, cd, start - WRAP, dur) end
end
ns._BagFixCooldown = fixCooldown -- (tests)
local function paint(b, bag, slot)
  local okI, info = pcall(C_Container.GetContainerItemInfo, bag, slot)
  info = okI and type(info) == "table" and info or nil
  markReserved(b, bag, info == nil)
  local okQ, q = pcall(C_Container.GetContainerItemQuestInfo, bag, slot)
  q = okQ and type(q) == "table" and q or {}
  local tex = info and info.iconFileID
  pcall(function()
    if ClearItemButtonOverlay then ClearItemButtonOverlay(b) end
    b:SetHasItem(tex)
    b:SetItemButtonTexture(tex)
    b:SyncAppearanceWithHasItem()
    SetItemButtonQuality(b, info and info.quality, info and info.hyperlink, false, info and info.isBound)
    local m = merged[b]
    SetItemButtonCount(b, (m and ((info and info.itemID) or 0) == m.id) and mergedCount(m) or (info and info.stackCount))
    SetItemButtonDesaturated(b, (info and info.isLocked) or (info and doneID[b] == info.itemID))
    b:UpdateQuestItem(q.isQuestItem, q.questID, q.isActive)
    b:UpdateNewItem(info and info.quality)
    b:UpdateJunkItem(info and info.quality, info and info.hasNoValue)
    b:UpdateCooldown(tex)
    fixCooldown(b, bag, slot)
    b:SetReadable(info and info.isReadable)
    if b.SetMatchesSearch then b:SetMatchesSearch(not (info and info.isFiltered)) end
    if GameTooltip and GameTooltip.GetOwner then b:CheckUpdateTooltip(GameTooltip:GetOwner()) end
  end)
  -- Prix : seulement pour l'objet qu'il concerne (en combat, la case peut changer d'objet sans que les rubriques soient
  -- refaites) ; décalé quand la pièce de camelote du jeu occupe le coin (chez le marchand)
  local pt = priceText[b]
  if pt then
    if not (info and info.itemID == priceID[b]) then pt:Hide()
    else
      local junk = junkShown(b)
      pt:ClearAllPoints(); pt:SetPoint("TOPLEFT", junk and 15 or 2, -2)
    end
  end
  return info, q
end

local function header(i)
  local h = heads[i]
  if not h then
    h = ns.ConfortText and ns.ConfortText(win, "bold", 12) or win:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    h:SetTextColor(1, 0.82, 0) -- (titres en or, comme les fenêtres du jeu)
    heads[i] = h
  end
  return h
end

-- Rubriques refaites : chaque case va dans celle de son contenu, triée par qualité puis objet
local laidOut = false
local function layout()
  if not win then return end
  local groups = {}
  for _, o in ipairs(ORDER) do groups[o[1]] = {} end
  local free = 0
  merged = {}
  local stackOn, freeOne = ns:ConfortOn("bagStack"), ns:ConfortOn("bagFreeOne")
  for _, bag in ipairs(bags()) do
    local ok, n = pcall(C_Container.GetContainerNumSlots, bag)
    n = ok and n or 0
    -- Sac spécial (carquois, giberne, sac d'herbes…) : ses places vides ne prennent que son genre d'objet, le jeu ne
    -- les compte pas comme libres (19/12/2026 : « 37 places libres, 35 sur mon sac ») ; montrées avec ce qu'elles
    -- prennent
    local okF, _, family = pcall(C_Container.GetContainerNumFreeSlots, bag)
    family = okF and ns.isNum(family) and family or 0
    local special = family ~= 0 and (family % 4 ~= 0 and "ammo" or family == 4 and "other" or "prof") or nil
    reserved[bag] = nil
    if special and bag > 0 and GetInventoryItemTexture and C_Container.ContainerIDToInventoryID then
      local okT, icon = pcall(function() return GetInventoryItemTexture("player", C_Container.ContainerIDToInventoryID(bag)) end)
      reserved[bag] = okT and icon or nil
    end
    for slot = 1, n do
      local b = button(bag, slot)
      if b then
        local info, q = paint(b, bag, slot)
        local cat, why = ns.BagCategory(info, q)
        if cat == "free" and special then cat = special end
        if cat == "free" then free = free + 1 end
        local price = PRICED[cat] and shownPrice(info, cat) or 0
        local g = groups[cat]
        g[#g + 1] = { b = b, q = info and info.quality or -1, id = info and info.itemID or 0, bag = bag, slot = slot, price = price, done = why == "done", n = info and info.stackCount or 1 }
        -- Prix de revente en haut à gauche de la case (le nombre de la pile reste en bas à droite)
        if price > 0 and not priceText[b] then
          priceText[b] = ns.ConfortText and ns.ConfortText(b, "bold", 10) or b:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
          priceText[b]:SetShadowOffset(1, -1)
        end
        priceID[b] = price > 0 and info and info.itemID or nil
        if priceText[b] then
          local junk = junkShown(b)
          priceText[b]:ClearAllPoints(); priceText[b]:SetPoint("TOPLEFT", junk and 15 or 2, -2)
          priceText[b]:SetText(ns.BagPriceHint(price)); priceText[b]:SetShown(price > 0)
        end
        -- Objet d'une quête finie : grisé, reconnaissable dans Inutile (et dégrisé s'il ne l'est plus)
        doneID[b] = why == "done" and info and info.itemID or nil
        pcall(SetItemButtonDesaturated, b, doneID[b] ~= nil or (info and info.isLocked) or false)
      end
    end
    -- Sac retiré ou plus petit : ses cases en trop sont cachées
    for slot, b in pairs(pool[bag] or {}) do if slot > n then b:Hide() end end
  end
  for bag, list in pairs(pool) do
    local still = false
    for _, x in ipairs(bags()) do if x == bag then still = true end end
    if not still then for _, b in pairs(list) do b:Hide() end end
  end
  local y, hi = -34, 0
  local shelfX, shelfH = 0, 0 -- (ligne de rubriques en cours : largeur prise, hauteur)
  for _, h in ipairs(heads) do h:Hide() end
  for i, o in ipairs(ORDER) do
    local list = groups[o[1]]
    if #list > 0 then
      if o[1] ~= "free" then
        table.sort(list, function(a, c)
          if a.q ~= c.q then return a.q > c.q end
          if a.id ~= c.id then return a.id < c.id end
          if a.bag ~= c.bag then return a.bag < c.bag end
          return a.slot < c.slot
        end)
      end
      local h = header(i)
      h:ClearAllPoints(); h:SetPoint("TOPLEFT", win, "TOPLEFT", PAD, y)
      local total, slots = 0, 0
      for _, x in ipairs(list) do if x.id ~= 0 or o[1] == "free" then slots = slots + 1 end end
      for _, x in ipairs(list) do total = total + (x.price or 0) end
      -- Plus compact (19/12/2026, « optimise ») : une case par objet, le nombre total dessus (14 piles de flèches : une
      -- case) ; les places libres en une seule case, leur nombre dessus (on y lâche un objet comme dans une place libre)
      if o[1] == "free" and freeOne then
        local m = { id = 0, slots = {} }
        for k, x in ipairs(list) do m.slots[#m.slots + 1] = { x.bag, x.slot }; if k > 1 then x.b:Hide() end end
        merged[list[1].b] = m; pcall(SetItemButtonCount, list[1].b, #list)
        list = { list[1] }
      elseif o[1] ~= "free" and stackOn then
        local out, by = {}, {}
        for _, x in ipairs(list) do
          local keep = x.id ~= 0 and by[x.id]
          if keep then
            keep.m.slots[#keep.m.slots + 1] = { x.bag, x.slot }; keep.price = keep.price + (x.price or 0); keep.total = keep.total + x.n
            x.b:Hide()
          else
            x.m, x.total = { id = x.id, slots = { { x.bag, x.slot } } }, x.n
            out[#out + 1] = x; by[x.id] = x
          end
        end
        for _, x in ipairs(out) do
          if #x.m.slots > 1 then
            merged[x.b] = x.m; pcall(SetItemButtonCount, x.b, x.total)
            if priceText[x.b] and x.price > 0 then priceText[x.b]:SetText(ns.BagPriceHint(x.price)) end
          end
        end
        list = out
      end
      h:SetText(ns.Tr(o[2]) .. " |cff8c8c8c" .. slots .. "|r" .. (total > 0 and ("  |cffd0d0d0" .. (ns.MoneyShort and ns.MoneyShort(total) or tostring(total)) .. "|r") or "")); h:Show()
      -- Petites rubriques côte à côte sur une même ligne (19/12/2026 : « mettre sur la même ligne les petits groupes ») :
      -- chacune prend la largeur de ses cases, ou de son titre s'il est plus long
      local cols = math.min(#list, COLS)
      -- (largeur du titre : le jeu la donne parfois trop courte juste après le texte posé, les titres se superposaient,
      -- 20/12/2026 ; au moins ce que ses lettres et ses pièces prennent)
      local tw = h.GetStringWidth and h:GetStringWidth() or 0
      local plain = (h:GetText() or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
      local icons = 0
      plain = plain:gsub("|T.-|t", function() icons = icons + 1; return "" end)
      local guess = (#plain:gsub("[\128-\191]", "")) * 7.5 + icons * 14
      tw = math.max(ns.isNum(tw) and tw or 0, guess)
      local w = math.max(cols * (SIZE + GAP) - GAP, ns.isNum(tw) and math.ceil(tw) or 0)
      local rows = math.ceil(#list / COLS)
      if shelfX > 0 and shelfX + SEP + w > INNER then y, shelfX, shelfH = y - shelfH - 5, 0, 0 end
      local x = shelfX > 0 and shelfX + SEP or 0
      h:ClearAllPoints(); h:SetPoint("TOPLEFT", win, "TOPLEFT", PAD + x, y)
      for n, it in ipairs(list) do
        local col, row = (n - 1) % COLS, math.floor((n - 1) / COLS)
        it.b:ClearAllPoints()
        it.b:SetPoint("TOPLEFT", win, "TOPLEFT", PAD + x + col * (SIZE + GAP), y - HEAD - row * (SIZE + GAP))
        it.b:Show()
      end
      shelfX, shelfH = x + w, math.max(shelfH, HEAD + rows * (SIZE + GAP))
      hi = i
    end
  end
  y = y - shelfH - 5
  win:SetHeight(-y + 26)
  -- Trop haute pour l'écran (sacs pleins, beaucoup de rubriques) : réduite pour tenir
  local avail = UIParent and UIParent.GetHeight and UIParent:GetHeight()
  if ns.isNum(avail) and avail > 200 then win:SetScale(math.min(1, (avail - 60) / (-y + 26))) end
  win.right:SetText(string.format(ns.Tr(free > 1 and "%d places libres" or "%d place libre"), free))
  if win.money and GetMoney then
    local m = GetMoney()
    win.money:SetText(ns.MoneyShort and ns.MoneyShort(m) or tostring(m))
  end
  laidOut = true
  ns._BagViewGroups = groups -- (tests)
  if ns.ScheduleBagIcons then ns.ScheduleBagIcons() end
  if ns.ScheduleBagArrows then ns:ScheduleBagArrows() end
end
ns._BagViewLayout = layout -- (tests)
ns._BagMerged = function(b) return merged[b] and mergedCount(merged[b]) end -- (tests)

-- En combat : contenu des cases redessiné sur place ; rubriques refaites à la fin du combat
local dirty = false
local function refresh()
  if not (win and win:IsShown()) then return end
  if inCombat() then dirty = true; each(paint); return end
  layout()
end
local pending = false
local function refreshSoon()
  if pending then return end
  pending = true
  C_Timer.After(0.05, function() pending = false; refresh() end)
end

-- Fenêtres de sacs du jeu (sacs 0 à 4 et sacs réunis) : cachées tant que la nôtre les remplace ; la banque reste au jeu
local function gameBagFrames(fn)
  pcall(function()
    if ContainerFrameUtil_EnumerateContainerFrames then
      for _, f in ContainerFrameUtil_EnumerateContainerFrames() do fn(f) end
    end
  end)
  if ContainerFrameCombinedBags then fn(ContainerFrameCombinedBags) end
end
local function isMineBag(f)
  if f == ContainerFrameCombinedBags then return true end
  local ok, id = pcall(f.GetID, f)
  local last = NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS or 4
  return ok and ns.isNum(id) and id >= 0 and id <= last
end
local function hideGame() gameBagFrames(function(f) if f:IsShown() and isMineBag(f) then f:Hide() end end) end

local EVENTS = { "BAG_UPDATE_DELAYED", "ITEM_LOCK_CHANGED", "BAG_UPDATE_COOLDOWN", "QUEST_ACCEPTED", "QUEST_REMOVED",
  "MERCHANT_SHOW", "MERCHANT_CLOSED", "PLAYER_MONEY", "INVENTORY_SEARCH_UPDATE", "PLAYER_REGEN_ENABLED", "BAG_CONTAINER_UPDATE" }
local function create()
  win = ns.ConfortWindow("Sacs", PAD * 2 + COLS * (SIZE + GAP) - GAP, 200, -120, function() win:Hide() end,
    { "BOTTOMRIGHT", -80, 120 })
  win:SetFrameStrata("HIGH")
  win.title:SetText(ns.Tr("Sacs"))
  win.money = ns.ConfortText and ns.ConfortText(win, "medium", 12) or win:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  win.money:SetPoint("BOTTOMRIGHT", -10, 8)
  -- Roue : Réglages › Sacs (19/12/2026 : « bouton option sur le sac pour directement arriver aux options des sacs »)
  local g = CreateFrame("Button", nil, win); g:SetSize(18, 18); g:SetPoint("TOPRIGHT", -30, -6)
  g.ic = g:CreateTexture(nil, "ARTWORK"); g.ic:SetAllPoints(); g.ic:SetTexture("Interface\\Icons\\INV_Misc_Gear_01"); g.ic:SetTexCoord(0.08, 0.92, 0.08, 0.92); g.ic:SetAlpha(0.75)
  g:SetScript("OnEnter", function(self) self.ic:SetAlpha(1); GameTooltip:SetOwner(self, "ANCHOR_BOTTOM"); ns.TrAdd(GameTooltip, "Réglages des sacs", 1, 0.82, 0); GameTooltip:Show() end)
  g:SetScript("OnLeave", function(self) self.ic:SetAlpha(0.75); GameTooltip:Hide() end)
  g:SetScript("OnClick", function() if ns.ShowSettings then ns:ShowSettings("sacs") end end)
  win.gear = g
  win.right:ClearAllPoints(); win.right:SetPoint("TOPRIGHT", -54, -8); win.right:SetJustifyH("RIGHT")
  if win.Paint then win:Paint() end
  local ev = CreateFrame("Frame", nil, win)
  ev:SetScript("OnEvent", function(_, e, a1, a2)
    if e == "PLAYER_REGEN_ENABLED" then if dirty then dirty = false; refreshSoon() end return end
    -- Petits changements : seulement ce qui bouge (une case verrouillée, les temps de recharge, l'or)
    if e == "ITEM_LOCK_CHANGED" then
      local b = ns.isNum(a1) and ns.isNum(a2) and pool[a1] and pool[a1][a2]
      if b then if b:IsShown() then paint(b, a1, a2) end else each(paint) end
      return
    end
    if e == "BAG_UPDATE_COOLDOWN" then each(function(b, bag, slot) pcall(b.UpdateCooldown, b, true); fixCooldown(b, bag, slot) end) return end
    if e == "PLAYER_MONEY" then
      if win.money and GetMoney then local m = GetMoney(); win.money:SetText(ns.MoneyShort and ns.MoneyShort(m) or tostring(m)) end
      return
    end
    if e == "INVENTORY_SEARCH_UPDATE" or e == "MERCHANT_SHOW" or e == "MERCHANT_CLOSED" then each(paint); return end
    refreshSoon()
  end)
  -- Événements écoutés seulement fenêtre ouverte
  win:HookScript("OnShow", function() for _, e in ipairs(EVENTS) do pcall(ev.RegisterEvent, ev, e) end; refresh() end)
  win:HookScript("OnHide", function() ev:UnregisterAllEvents() end)
  if type(UISpecialFrames) == "table" then table.insert(UISpecialFrames, win:GetName()) end -- (Échap la ferme)
end

-- Ouverture : quand le jeu ouvre ses sacs (touche B, Maj + B, marchand, banque…), la nôtre s'ouvre à leur place.
-- Basculer (B) quand la nôtre est déjà ouverte la ferme.
local wasShown -- état de notre fenêtre au début d'une ouverture demandée au jeu
local function gameOpened()
  if not on() then return end
  if not win then create() end
  -- Première ouverture en plein combat : les rubriques ne peuvent pas se faire, les sacs du jeu restent ouverts
  if inCombat() and not laidOut then return end
  if wasShown == nil then wasShown = win:IsShown(); C_Timer.After(0, function() wasShown = nil end) end
  hideGame()
  win:Show()
end
local function toggled()
  if not on() then return end
  if wasShown then hideGame(); if win then win:Hide() end end
  wasShown = nil
end
local hooked = false
local function hookGame()
  if hooked then return end
  hooked = true
  gameBagFrames(function(f) if f.HookScript then f:HookScript("OnShow", function(self) if isMineBag(self) then gameOpened() end end) end end)
  if hooksecurefunc then
    for _, n in ipairs({ "ToggleAllBags", "ToggleBackpack", "ToggleBag" }) do
      if type(_G[n]) == "function" then hooksecurefunc(n, toggled) end
    end
    if type(CloseAllBags) == "function" then hooksecurefunc("CloseAllBags", function() if win and on() then win:Hide() end end) end
  end
end
-- Cases du jeu créées d'avance, quelques-unes par image après la connexion (19/12/2026 : « à l'ouverture du sac il y a une
-- seconde de blocage ») : la première ouverture n'a plus une centaine de cases à fabriquer d'un coup.
local warmed = false
local function prewarm()
  if warmed or not on() then return end
  warmed = true
  if not win then create() end
  local todo = {}
  for _, bag in ipairs(bags()) do
    local ok, n = pcall(C_Container.GetContainerNumSlots, bag)
    for slot = 1, (ok and n or 0) do todo[#todo + 1] = { bag, slot } end
  end
  local i = 0
  local function step()
    if inCombat() then C_Timer.After(1, step) return end
    for _ = 1, 12 do
      i = i + 1
      local t = todo[i]
      if not t then if not laidOut and not (win and win:IsShown()) then layout(); win:Hide() end return end
      if not (pool[t[1]] and pool[t[1]][t[2]]) then local b = button(t[1], t[2]); if b then b:Hide() end end
    end
    C_Timer.After(0, step)
  end
  step()
end
ns._BagViewPrewarm = prewarm -- (tests)
ns.ConfortWhen("bagView", function(active)
  if active then hookGame(); C_Timer.After(3, prewarm)
  elseif win then win:Hide() end
end)
ns.ConfortWhen({ "bagStack", "bagFreeOne" }, function() if win and win:IsShown() then refresh() end end)
function ns.BagViewShown() return win ~= nil and win:IsShown() end
function ns.BagViewOpen() gameOpened() end -- (tests)
