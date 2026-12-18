local ADDON, ns = ...

-- Confort, « Butin et marchands » : place à faire quand un butin ne rentre plus dans les sacs, objets de quête oubliés.
-- Comportement étudié dans OneForAll (GPL-3), écrit pour FORGEVER. Rien n'est jamais jeté tout seul : un clic par objet,
-- deux pour un objet qui n'est pas gris, et la case est relue juste avant (même objet, même nombre).

ns.ConfortDefine("butin", "Sacs pleins", {
  { key = "bagsFull", label = "Faire de la place quand les sacs sont pleins", desc = "Un butin ne rentre pas : les objets les moins chers de tes sacs sont proposés, tu choisis quoi jeter.", def = false, ofa = "bagsFull" },
  { key = "bagsLowOnly", parent = "bagsFull", label = "Seulement les objets gris et blancs", desc = "Les objets verts et mieux ne sont jamais proposés.", def = true, ofa = "bagsLowOnly" },
  { key = "bagsAH", parent = "bagsFull", label = "Au prix de l'hôtel des ventes", desc = "Un objet qui s'y vend cher n'est pas pris pour un objet de peu de valeur.", def = true, ofa = "bagsAH", ofaDef = true },
  { key = "bagsNoOpen", parent = "bagsFull", kind = "action", button = "Liste…", label = "Ne s'ouvre jamais pour", desc = "Un butin de cette liste n'ouvre pas la fenêtre. Par exemple les fragments d'âme.",
    run = function() ns:ShowConfortList("noOpen") end },
  { key = "questLeft", kind = "action", button = "Voir…", label = "Objets de quête oubliés", desc = "Ceux de tes sacs dont les quêtes sont terminées ou abandonnées. Tu choisis lesquels jeter.", run = function() ns:ShowQuestLeftovers() end },
})

local function str(v) return ns.isStr(v) and v ~= "" and v or nil end
local function num(v) return ns.isNum(v) and v or nil end
local function now() return GetTime and GetTime() or 0 end
local function itemID(link) local l = str(link); return l and tonumber(l:match("item:(%d+)")) or nil end

---------------------------------------------------------------------------
-- Ce qu'on a le droit de proposer
---------------------------------------------------------------------------
-- Outils et objets de peu de valeur dont on ne se sépare pas : couteau à dépecer, pioche, marteau, clé plate, micro-
-- ajusteur, briquets, bâtonnets d'enchantement (bruts et runiques), cannes à pêche, pierre de foyer, outils de voleur
local TOOLS = {}
for _, id in ipairs({ 7005, 2901, 5956, 6219, 10498, 9149, 4471, 5060, 6948, 6218, 6339, 11130, 11145, 16207, 6217, 6338, 11128, 11144, 16206,
  6256, 6365, 6366, 6367, 12225, 19022, 19970 }) do TOOLS[id] = true end
local QUEST, RECIPE, KEY, WEAPON, FISHING = 12, 9, 13, 2, 20

local function details(link)
  local f = (C_Item and C_Item.GetItemInfo) or GetItemInfo
  local ok, name, _, quality, _, _, _, _, _, _, icon, sell, class, sub, _, _, set = pcall(f or function() end, link)
  if not (ok and str(name) and num(class)) then return nil end -- (pas encore connu du jeu : jamais proposé)
  return { name = name, quality = num(quality) or 1, icon = icon, sell = num(sell) or 0, class = class, sub = num(sub), set = num(set) }
end
local function isQuest(bag, slot, id, class)
  local f = C_Container and C_Container.GetContainerItemQuestInfo
  local ok, q = pcall(f or function() end, bag, slot)
  if ok and type(q) == "table" and (q.isQuestItem or q.questID) then return true, q.questID end
  return class == QUEST or (ns.QUEST_ITEMS or {})[id] ~= nil
end
-- Valeur d'un objet : prix du marchand, ou de l'hôtel des ventes s'il peut y être vendu et rapporte plus
local function worth(id, d, bound, link)
  local ah = ns:Confort("bagsAH") and not bound and d.quality > 0 and num(ns:AHPrice(id, link)) or 0
  if ah > d.sell then return ah, true end
  return d.sell, false
end
local function candidates()
  local out, sets, wish, special = {}, ns:EquipmentSetItemIDs(), ns:Wishlist() or {}, {}
  local top = ns:Confort("bagsLowOnly") and 1 or 3
  ns.ConfortEachBagSlot(function(i, bag, slot)
    if special[bag] == nil then
      -- (carquois, sac de métier : s'y défaire d'un objet ne fait pas de place pour le reste)
      local _, family = C_Container.GetContainerNumFreeSlots(bag)
      special[bag] = num(family) and family ~= 0 or false
    end
    local id = num(i.itemID) or itemID(i.hyperlink)
    if special[bag] or not id or i.isLocked or i.hasNoValue or TOOLS[id] or sets[id] or wish[id] then return end
    local d = details(i.hyperlink or id)
    if not d or d.sell <= 0 or d.quality > top or (d.quality >= 3 and i.isBound ~= false) then return end
    if d.class == RECIPE or d.class == KEY or (d.class == WEAPON and d.sub == FISHING) or (d.set and d.set > 0) then return end
    if isQuest(bag, slot, id, d.class) or ns.KeptItem(id) then return end
    -- Encore utile (composant de tes sorts, ton métier, ta caisse, une quête…) : jamais proposé ; un usage plus
    -- lointain (métier d'un autre personnage, familier) est dit sur la ligne
    local why = ns.ItemReasons and ns.ItemReasons(id) or {}
    for _, r in ipairs(why) do if r[2] then return end end
    local one, ah = worth(id, d, i.isBound, str(i.hyperlink))
    local n = num(i.stackCount) or 1
    out[#out + 1] = { id = id, bag = bag, slot = slot, n = n, value = one * n, ah = ah, d = d, link = str(i.hyperlink), why = why[1] and why[1][1] }
  end)
  table.sort(out, function(a, b)
    if a.value ~= b.value then return a.value < b.value end
    if a.bag ~= b.bag then return a.bag < b.bag end
    return a.slot < b.slot
  end)
  return out
end
ns._BagCandidates = candidates -- (tests)

-- Butin resté dans la fenêtre : { slot, id, n, value, name }, le plus cher d'abord
-- Butins qui n'ouvrent jamais la fenêtre (Réglages › Sacs pleins › Ne s'ouvre jamais pour)
local function noOpen() local c = ns.ConfortChar(); c.bagsNoOpen = c.bagsNoOpen or {}; return c.bagsNoOpen end
ns.CONFORT_LISTS = ns.CONFORT_LISTS or {}
ns.CONFORT_LISTS.noOpen = { title = "Ne s'ouvre jamais pour", hint = "Ces butins n'ouvrent pas la fenêtre « Tes sacs sont pleins ».",
  empty = "Aucun objet. Dépose ici un objet de tes sacs, par exemple un fragment d'âme.",
  ids = function() return noOpen() end, add = function(id) noOpen()[id] = true end, remove = function(id) noOpen()[id] = nil end }
local function waiting()
  local out, skip = {}, noOpen()
  for i = 1, num(GetNumLootItems and GetNumLootItems()) or 0 do
    local link = GetLootSlotLink and str(GetLootSlotLink(i))
    local id = itemID(link)
    if id and not skip[id] then
      local _, name, n = GetLootSlotInfo(i)
      local d = details(link)
      n = num(n) or 1
      out[#out + 1] = { slot = i, id = id, n = n, name = d and d.name or str(name) or "?", value = d and worth(id, d, false) * n or 0, quest = d and d.class == QUEST }
    end
  end
  table.sort(out, function(a, b) return a.value > b.value end)
  return out
end

---------------------------------------------------------------------------
-- Jeter un objet : seulement depuis un clic
---------------------------------------------------------------------------
local sure = {} -- objet cliqué une première fois : la même ligne redemande (« Sûr ? »)
local function askTwice(x, redraw)
  if sure.x == x and now() - sure.at < 5 then sure.x = nil return true end
  sure.x, sure.at = x, now()
  redraw()
  C_Timer.After(5.1, function() if sure.x == x then sure.x = nil; redraw() end end)
  return false
end
local function throwAway(x)
  if ns.Restricted() then ns.Notice("Attends la fin du combat.") return false end
  local i = C_Container.GetContainerItemInfo(x.bag, x.slot)
  if not i or i.isLocked or (num(i.itemID) or itemID(i.hyperlink)) ~= x.id or (num(i.stackCount) or 1) ~= x.n then return false end
  if GetCursorInfo() then ClearCursor() end
  C_Container.PickupContainerItem(x.bag, x.slot)
  local kind, id = GetCursorInfo()
  if kind ~= "item" or id ~= x.id then ClearCursor() return false end
  DeleteCursorItem()
  return true
end

---------------------------------------------------------------------------
-- Sacs pleins
---------------------------------------------------------------------------
local win, drawFull, items
local again = false -- un objet vient d'être jeté : le butin est repris dès que la place est libre
function drawFull()
  if not win then return end
  local loot = waiting()
  items = candidates()
  local hint = loot[1] and "À ramasser : " .. loot[1].name .. (loot[1].n > 1 and " x" .. loot[1].n or "")
    .. (loot[1].value > 0 and " (" .. ns.MoneyShort(loot[1].value) .. ")" or "") .. (#loot > 1 and " et " .. (#loot - 1) .. " de plus" or "") .. "." or ""
  if loot[1] and not loot[1].quest and items[1] and loot[1].value <= items[1].value then hint = hint .. " Il vaut moins que tes objets : tu peux le laisser." end
  win.hint:SetText(hint)
  local E = ns.HubEnv
  win:List(items, function(r, x)
    r:Fill(x, { icon = x.d.icon, name = x.d.name .. (x.n > 1 and " x" .. x.n or ""), color = E.QCOLOR[x.d.quality], link = x.link or "item:" .. x.id,
      info = ns.MoneyShort(x.value) .. (x.ah and " HV" or "") .. (x.why and " · |cff9a9a9a" .. x.why .. "|r" or ""), button = sure.x == x and "Sûr ?" or "Jeter",
      act = function()
        if x.d.quality > 0 and not askTwice(x, function() if win:IsShown() then r.btn.text:SetText(sure.x == x and "Sûr ?" or "Jeter") end end) then return end
        if throwAway(x) then again = true else drawFull() end
      end,
      drop = function() ns.ConfortMark(x.id, "keep"); drawFull() end, dropTip = "Le garder, ne plus le proposer" })
  end, "Rien à proposer : tes objets sont précieux, liés à une quête ou sans prix.")
end
local function showFull()
  if #waiting() == 0 then return end
  if not win then
    win = ns.ToolWindow("FORGEVERBagsFull", "Tes sacs sont pleins", 420, 78, 5, function() drawFull() end)
    win.moved = false
    win:HookScript("OnDragStart", function(self) self.moved = true end)
  end
  -- À côté du butin, tant que le joueur ne l'a pas posée ailleurs
  if not win.moved and type(LootFrame) == "table" and LootFrame:IsShown() then
    win:ClearAllPoints(); win:SetPoint("TOPLEFT", LootFrame, "TOPRIGHT", 12, 0)
  end
  win:Show(); drawFull()
end
ns._BagsFull = function() return win, items end -- (tests)

local pending = false
ns.ConfortEvent("bagsFull", "UI_ERROR_MESSAGE", function(_, a, b)
  local m = str(b) or str(a)
  if not m or pending then return end
  if m ~= rawget(_G, "ERR_INV_FULL") and m ~= rawget(_G, "ERR_LOOT_NO_SPACE") and m ~= rawget(_G, "ERR_BAG_FULL") then return end
  pending = true
  C_Timer.After(0.1, function() pending = false; showFull() end)
end)
ns.ConfortEvent("bagsFull", "BAG_UPDATE_DELAYED", function()
  if not (win and win:IsShown()) then return end
  if again then
    again = false
    -- Le plus cher d'abord ; ce qui ne rentre toujours pas refait le message du jeu, et la fenêtre revient
    for _, l in ipairs(waiting()) do LootSlot(l.slot) end
    C_Timer.After(0.4, function() if win:IsShown() then if #waiting() == 0 then win:Hide() else drawFull() end end end)
  else drawFull() end
end)
ns.ConfortEvent("bagsFull", "LOOT_CLOSED", function() again = false; if win then win:Hide() end end)
ns.ConfortWhen("bagsFull", function(on)
  if on and ns.ItemUsesWarm then ns.ItemUsesWarm() end
  if not on and win then win:Hide() end
end)

---------------------------------------------------------------------------
-- Objets de quête oubliés : toutes les quêtes qui les demandent sont rendues ou abandonnées, aucune n'est dans le journal
---------------------------------------------------------------------------
-- Quêtes abandonnées de ce personnage, retenues tant que l'option de l'infobulle est allumée : une quête qui quitte le
-- journal sans être rendue (QUEST_REMOVED sans QUEST_TURNED_IN, et pas notée faite par le jeu un instant après).
-- Reprise : elle sort de la liste (QUEST_ACCEPTED).
local function abandoned() local c = ns.ConfortChar(); c.abandoned = c.abandoned or {}; return c.abandoned end
local turned = {}
local function questDone(q)
  local Q = C_QuestLog
  local ok, v = pcall(Q and Q.IsQuestFlaggedCompleted or function() end, q)
  return ok and v == true
end
local function onQuest(q)
  local Q = C_QuestLog
  local ok, v = pcall(Q and Q.IsOnQuest or function() end, q)
  return ok and v == true
end
ns.ConfortEvent({ "questLeftTip" }, { "QUEST_TURNED_IN", "QUEST_REMOVED", "QUEST_ACCEPTED" }, function(event, a, b)
  -- (QUEST_ACCEPTED : le numéro de la quête, seul ou après sa place dans le journal selon le client)
  local q = event == "QUEST_ACCEPTED" and (num(b) or num(a)) or num(a)
  if not q then return end
  if event == "QUEST_TURNED_IN" then turned[q] = true
  elseif event == "QUEST_ACCEPTED" then abandoned()[q] = nil; turned[q] = nil
  else
    C_Timer.After(2, function()
      if turned[q] or questDone(q) or onQuest(q) then turned[q] = nil return end
      abandoned()[q] = true
    end)
  end
end)
local function leftover(id)
  local quests = (ns.QUEST_ITEMS or {})[id]
  local Q = C_QuestLog
  if not (quests and Q and Q.IsQuestFlaggedCompleted) then return false end
  local gave = abandoned()
  for q in quests:gmatch("%d+") do
    q = tonumber(q)
    if not (questDone(q) or gave[q]) then return false end
    if onQuest(q) then return false end
  end
  return true
end
-- Objet de quête à jeter : ses quêtes sont finies ou abandonnées (ligne de l'infobulle, ConfortInfobulles.lua)
function ns.QuestLeftover(id) return id ~= nil and leftover(id) end
local function leftovers()
  local out = {}
  ns.ConfortEachBagSlot(function(i, bag, slot)
    local id = num(i.itemID) or itemID(i.hyperlink)
    if not id or i.isLocked or ns.ConfortIsKept(id) or not leftover(id) then return end
    local d = details(i.hyperlink or id)
    if not d then return end
    -- Objet vendu ou échangé librement : il peut servir à autre chose. Objet qui donne une quête : gardé
    local quest, starts = isQuest(bag, slot, id, d.class)
    if starts or not (quest and (d.class == QUEST or d.sell == 0)) then return end
    out[#out + 1] = { id = id, bag = bag, slot = slot, n = num(i.stackCount) or 1, d = d, link = str(i.hyperlink) }
  end)
  table.sort(out, function(a, b) return a.d.name < b.d.name end)
  return out
end
ns._QuestLeftovers = leftovers -- (tests)
local left, drawLeft
function drawLeft()
  left:List(leftovers(), function(r, x)
    r:Fill(x, { icon = x.d.icon, name = x.d.name .. (x.n > 1 and " x" .. x.n or ""), link = x.link or "item:" .. x.id, button = "Jeter",
      act = function()
        if not askTwice(x, function() if left:IsShown() then r.btn.text:SetText(sure.x == x and "Sûr ?" or "Jeter") end end) then return end
        throwAway(x)
        C_Timer.After(0.5, function() if left:IsShown() then drawLeft() end end)
      end,
      drop = function() ns.ConfortMark(x.id, "keep"); drawLeft() end, dropTip = "Le garder, ne plus le proposer" })
  end, "Aucun objet de quête oublié dans tes sacs.")
end
function ns:ShowQuestLeftovers()
  if left and left:IsShown() then left:Hide() return end
  if not left then
    left = ns.ToolWindow("FORGEVERQuestLeftovers", "Objets de quête oubliés", 420, 74, 8, function() drawLeft() end)
    left.hint:SetText("Leurs quêtes sont terminées ou abandonnées. Un objet jeté est perdu : garde-le en cas de doute.")
  end
  left:Show(); drawLeft()
end
