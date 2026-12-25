local ADDON, ns = "FORGEVER", FORGEVER_NS

-- La banque rangée comme le sac (23/12/2026, « j'aimerais que la banque personnelle puisse être triée de la même manière
-- que le sac ») : dans la fenêtre de banque du jeu, à la place de ses cases, tous les onglets réunis avec les rubriques du
-- sac (même ordre, mêmes objets rangés à la main, mêmes prix). Le reste de la fenêtre est celui du jeu : recherche, sacs de
-- banque, achat, banque du bataillon. Rien n'est déplacé dans la banque : seul l'affichage change.
-- Les cases sont celles du jeu (ContainerFrameItemButtonTemplate), comme dans SacsRubriques.lua : l'identifiant du cadre
-- porteur est le numéro de l'onglet (Enum.BagIndex.CharacterBankTab_1…), un clic droit reprend l'objet.
local SIZE, GAP, HEAD, SEP, PAD = 37, 4, 17, 16, 6
local B = ns._BagParts
local view, child, holders, pool, heads = nil, nil, {}, {}, {}

local function on() return ns:ConfortOn("bagView") and ns:ConfortOn("bankView") end
local function inCombat() return InCombatLockdown and InCombatLockdown() end
local function panel() return BankPanel or (BankFrame and BankFrame.BankPanel) end
local function shown(f) return type(f) == "table" and f.IsShown and f:IsShown() == true end
local function n(v) return ns.isNum(v) and v or nil end

-- Onglets de la banque affichée (la tienne ou celle du bataillon) ; nil : rien d'acheté, ou banque fermée par le jeu
local function tabs()
  local bp = panel()
  if not shown(bp) or shown(rawget(bp, "PurchasePrompt")) or shown(rawget(bp, "LockPrompt")) then return nil end
  if not (C_Bank and C_Bank.FetchPurchasedBankTabData) then return nil end
  -- (la banque choisie, seulement lue sur la fenêtre du jeu : aucune de ses fonctions n'est appelée)
  local kind = n(rawget(bp, "bankType")) or (Enum and Enum.BankType and Enum.BankType.Character) or 0
  local ok, data = pcall(C_Bank.FetchPurchasedBankTabData, kind)
  if not ok or type(data) ~= "table" then return nil end
  local out = {}
  for _, d in ipairs(data) do if type(d) == "table" and n(d.ID) then out[#out + 1] = d.ID end end
  return #out > 0 and out or nil
end

local function button(bag, slot)
  pool[bag] = pool[bag] or {}
  local b = pool[bag][slot]
  if b then return b end
  if not holders[bag] then
    local h = CreateFrame("Frame", nil, child); h:SetAllPoints(child); h:SetID(bag); holders[bag] = h
  end
  local ok, made = pcall(CreateFrame, "ItemButton", nil, holders[bag], "ContainerFrameItemButtonTemplate")
  if not ok then return nil end
  made:SetID(slot); made:SetSize(SIZE, SIZE)
  pool[bag][slot] = made
  return made
end
local function each(fn)
  for bag, list in pairs(pool) do for slot, b in pairs(list) do if b:IsShown() then fn(b, bag, slot) end end end
end
function ns.BankViewShown() return view ~= nil and view:IsShown() end
function ns.BankViewEach(fn) if ns.BankViewShown() then each(fn) end end

local function scrollTo(v)
  local max = math.max(0, (child.h or 0) - (view.h or 0))
  view.off = math.max(0, math.min(max, v))
  view.scroll:SetVerticalScroll(view.off)
  view.thumb:SetShown(max > 0)
  if max > 0 then
    local h = math.max(24, view.h * view.h / child.h)
    view.thumb:SetHeight(h); view.thumb:ClearAllPoints()
    view.thumb:SetPoint("TOPRIGHT", view, "TOPRIGHT", -1, -(view.h - h) * view.off / max)
  end
end
local function create()
  view = CreateFrame("Frame", nil, BankFrame); view:Hide()
  view:EnableMouse(true) -- (les cases du jeu, dessous, ne reçoivent plus la souris)
  view:SetFrameLevel((n(BankFrame:GetFrameLevel()) or 1) + 30)
  view.bg = view:CreateTexture(nil, "BACKGROUND"); view.bg:SetAllPoints(); view.bg:SetColorTexture(0.055, 0.05, 0.045, 1)
  view.scroll = CreateFrame("ScrollFrame", nil, view)
  view.scroll:SetPoint("TOPLEFT", PAD, -PAD); view.scroll:SetPoint("BOTTOMRIGHT", -PAD, PAD)
  child = CreateFrame("Frame", nil, view.scroll); child:SetSize(10, 10)
  view.scroll:SetScrollChild(child)
  view.thumb = view:CreateTexture(nil, "OVERLAY"); view.thumb:SetWidth(3); view.thumb:SetColorTexture(1, 0.82, 0, 0.55)
  view.off = 0
  view:EnableMouseWheel(true)
  view:SetScript("OnMouseWheel", function(_, d) scrollTo(view.off - d * (SIZE + GAP) * 2) end)
  -- (pas « ns._BankView » : c'est la fonction de la page Banque de guilde, que ce nom écrasait — erreur à l'ouverture de la page)
  ns._BankSortedView = view -- (tests)
end
-- La place des cases du jeu : du haut de sa première case jusqu'au-dessus des sacs de banque
local function place()
  local bp, l, r, t = panel(), nil, nil, nil
  pcall(function()
    for b in bp:EnumerateValidItems() do
      local bl, br, bt = n(b:GetLeft()), n(b:GetRight()), n(b:GetTop())
      if bl and br and bt then l = math.min(l or bl, bl); r = math.max(r or br, br); t = math.max(t or bt, bt) end
    end
  end)
  local fl, fr, ft, fb = n(BankFrame:GetLeft()), n(BankFrame:GetRight()), n(BankFrame:GetTop()), n(BankFrame:GetBottom())
  local left, right, top = 12, 12, 62
  if l and fl and fr and ft and r - l > 200 then
    left, right, top = math.max(6, l - fl - PAD), math.max(6, fr - r - PAD), math.max(30, ft - t - PAD)
  end
  view:ClearAllPoints()
  view:SetPoint("TOPLEFT", BankFrame, "TOPLEFT", left, -top)
  view:SetPoint("BOTTOMRIGHT", BankFrame, "BOTTOMRIGHT", -right, 112)
  local W = (fl and fr and fr - fl or 480) - left - right - PAD * 2
  view.h = math.max(100, (ft and fb and ft - fb or 460) - top - 112 - PAD * 2)
  return math.max(200, W)
end

-- Mêmes cases réunies que dans le sac (stackKey de SacsRubriques.lua) : un objet qui s'empile par son numéro ; une pièce
-- d'équipement seulement avec le même lien (« de l'Ours » et « du Singe » ont le même numéro)
local stacks = {}
local function stackKey(x)
  if x.id == 0 then return 0 end
  if stacks[x.id] == nil then
    local ok, max = pcall(function() return C_Item.GetItemMaxStackSizeByID(x.id) end)
    if ok and ns.isNum(max) then stacks[x.id] = max > 1 end -- (objet pas encore connu du jeu : redemandé)
  end
  if stacks[x.id] or x.n > 1 then return x.id end
  return ns.isStr(x.link) and x.link or x.id
end
local function layout()
  local list = on() and tabs()
  if not list then if view then view:Hide() end return end
  if not view then create() end
  local W = place()
  local cols = math.max(4, math.floor((W + GAP) / (SIZE + GAP)))
  local groups, secs = {}, ns._BagSections()
  for _, o in ipairs(secs) do groups[o[1]] = {} end
  wipe(ns._BankMerged)
  local open, free, void = {}, {}, nil
  for _, bag in ipairs(list) do
    open[bag] = true
    local ok, size = pcall(C_Container.GetContainerNumSlots, bag)
    size = ok and n(size) or 0
    -- (sac de banque spécial, herbes ou âmes : une place ordinaire est proposée d'abord)
    local okF, _, family = pcall(C_Container.GetContainerNumFreeSlots, bag)
    local plain = not (okF and n(family) and family ~= 0)
    for slot = 1, size do
      local okI, has = pcall(C_Container.GetContainerItemInfo, bag, slot)
      has = okI and type(has) == "table"
      -- (place vide : aucune case à fabriquer, une seule les représente toutes)
      if not has then
        free[#free + 1] = { bag, slot }
        if not void or plain and not void.plain then void = { bag = bag, slot = slot, plain = plain } end
        if pool[bag] and pool[bag][slot] then pool[bag][slot]:Hide() end
      end
      local b = has and button(bag, slot)
      if b then
        local info, q = B.paint(b, bag, slot)
        local cat, why = ns.BagCategory(info, q)
        local price = B.price(b, info, cat)
        cat = B.placed(cat, info and info.itemID)
        local g = groups[cat] or groups.other
        g[#g + 1] = { b = b, q = info and info.quality or -1, id = info and info.itemID or 0, bag = bag, slot = slot, price = price, n = info and info.stackCount or 1, link = info and info.hyperlink }
        B.done(b, info, why)
      end
    end
    for slot, b in pairs(pool[bag] or {}) do if slot > size then b:Hide() end end
  end
  for bag, l in pairs(pool) do if not open[bag] then for _, b in pairs(l) do b:Hide() end end end
  local vb = void and button(void.bag, void.slot)
  if vb then
    ns._BankMerged[vb] = { id = 0, slots = free }
    B.paint(vb, void.bag, void.slot); B.price(vb, nil, "free")
    groups.free[1] = { b = vb, q = -1, id = 0, bag = void.bag, slot = void.slot, price = 0, n = #free }
  end
  for _, h in ipairs(heads) do h:Hide() end
  local stackOn = ns:ConfortOn("bagStack")
  local y, x0, high, k = 0, 0, 0, 0
  for _, o in ipairs(secs) do
    local l = groups[o[1]]
    if #l > 0 then
      local isFree, slots, total = o[1] == "free", o[1] == "free" and #free or #l, 0
      for _, x in ipairs(l) do total = total + x.price end
      if not isFree then
        table.sort(l, o[1]:find("^set%-") and B.bySet or function(a, c)
          if a.q ~= c.q then return a.q > c.q end
          if a.id ~= c.id then return a.id < c.id end
          if a.bag ~= c.bag then return a.bag < c.bag end
          return a.slot < c.slot
        end)
      end
      -- Une case par objet, le nombre total dessus
      if stackOn and not isFree then
        local out, by = {}, {}
        for _, x in ipairs(l) do
          local key = stackKey(x)
          local keep = by[key]
          if keep then
            keep.m.slots[#keep.m.slots + 1] = { x.bag, x.slot }; keep.n = keep.n + x.n; keep.price = keep.price + x.price
            x.b:Hide()
          else x.m = { id = x.id, slots = { { x.bag, x.slot } } }; out[#out + 1] = x; by[key] = x end
        end
        for _, x in ipairs(out) do
          if #x.m.slots > 1 then
            ns._BankMerged[x.b] = x.m
            pcall(SetItemButtonCount, x.b, x.n); B.priceText(x.b, x.price)
          end
        end
        l = out
      end
      k = k + 1
      local h = heads[k]
      if not h then
        h = ns.ConfortText and ns.ConfortText(child, "bold", 12) or child:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        h:SetTextColor(1, 0.82, 0); heads[k] = h
      end
      local name = o.custom and o[2] or ns.Tr(o[2])
      local money = total > 0 and ns.MoneyShort and ns.MoneyShort(total) or nil
      h:SetText(name .. " |cff8c8c8c" .. slots .. "|r" .. (money and ("  |cffd0d0d0" .. money .. "|r") or "")); h:Show()
      -- Petites rubriques côte à côte, comme dans le sac
      local letters = #((name .. " " .. slots):gsub("[\128-\191]", "")) * 7.5 + (money and 60 or 0)
      local w = math.max(math.min(#l, cols) * (SIZE + GAP) - GAP, math.ceil(letters), n(h:GetStringWidth()) or 0)
      if x0 > 0 and x0 + SEP + w > W then y, x0, high = y + high + 5, 0, 0 end
      local x = x0 > 0 and x0 + SEP or 0
      h:ClearAllPoints(); h:SetPoint("TOPLEFT", child, "TOPLEFT", x, -y)
      for i, it in ipairs(l) do
        it.b:ClearAllPoints()
        it.b:SetPoint("TOPLEFT", child, "TOPLEFT", x + ((i - 1) % cols) * (SIZE + GAP), -(y + HEAD + math.floor((i - 1) / cols) * (SIZE + GAP)))
        it.b:Show()
      end
      x0, high = x + w, math.max(high, HEAD + math.ceil(#l / cols) * (SIZE + GAP))
    end
  end
  child.h = y + high + 2
  child:SetSize(W, math.max(10, child.h))
  view:Show()
  scrollTo(view.off)
  ns._BankViewGroups = groups -- (tests)
  if ns.ScheduleBagIcons then ns.ScheduleBagIcons() end
end
ns._BankViewLayout = layout -- (tests)

local pending, dirty = false, false
local function refresh()
  if inCombat() then dirty = true; if ns.BankViewShown() then each(B.paint) end return end
  layout()
end
local function soon()
  if pending then return end
  pending = true
  C_Timer.After(0.05, function() pending = false; refresh() end)
end
local ev = CreateFrame("Frame")
ev:SetScript("OnEvent", function(_, e, a1, a2)
  if e == "PLAYER_REGEN_ENABLED" then if dirty then dirty = false; soon() end return end
  if e == "ITEM_LOCK_CHANGED" then
    local b = n(a1) and n(a2) and pool[a1] and pool[a1][a2]
    if b then if b:IsShown() then B.paint(b, a1, a2) end else each(B.paint) end
    return
  end
  if e == "INVENTORY_SEARCH_UPDATE" then each(B.paint) return end
  soon()
end)
local EVENTS = { "BAG_UPDATE_DELAYED", "PLAYERBANKSLOTS_CHANGED", "PLAYER_ACCOUNT_BANK_TAB_SLOTS_CHANGED", "BANK_TABS_CHANGED",
  "ITEM_LOCK_CHANGED", "INVENTORY_SEARCH_UPDATE", "PLAYER_REGEN_ENABLED" }
local hooked = false
local function hook()
  local bp = panel()
  if hooked or not (bp and bp.HookScript and BankFrame) then return end
  hooked = true
  -- (écoutés seulement banque ouverte)
  local function open()
    if not on() then return end
    for _, e in ipairs(EVENTS) do pcall(ev.RegisterEvent, ev, e) end
    soon()
  end
  bp:HookScript("OnShow", open)
  bp:HookScript("OnHide", function() ev:UnregisterAllEvents(); if view then view:Hide(); view.off = 0 end end)
  if hooksecurefunc and bp.GenerateItemSlotsForSelectedTab then
    pcall(hooksecurefunc, bp, "GenerateItemSlotsForSelectedTab", function() if on() then soon() end end)
  end
  if shown(bp) then open() end
end
ns.ConfortWhen({ "bagView", "bankView" }, function()
  if on() then hook(); if hooked and shown(panel()) then for _, e in ipairs(EVENTS) do pcall(ev.RegisterEvent, ev, e) end; soon() end
  else ev:UnregisterAllEvents(); if view then view:Hide() end end
end)
ns.ConfortWhen({ "bagStack", "bagSets", "bagSectionsEdit" }, function() if ns.BankViewShown() then soon() end end)
