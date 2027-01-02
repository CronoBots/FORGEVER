-- FORGEVER — Mon personnage : page « Mes enchantements » (Équipement › Mes enchantements).
-- 26/12/2026, « ajouter dans Équipement un bouton dans la liste, style "Mes enchantements", avec ce qui est conseillé pour
-- chaque pièce d'armure et les ingrédients : plus facile que de cliquer comme actuellement dans le personnage », forme
-- choisie « Une ligne par pièce ». Chaque pièce portée : l'enchantement conseillé, ce qu'il apporte, ce qui est posé, ses
-- composants avec ce que tu as déjà, leur prix, et qui peut le poser ; en haut, ce qu'il reste à acheter en tout et le
-- bouton qui met tout dans la liste de courses. Rien de nouveau n'est calculé ici : le conseil (ns:EnchantAdvice,
-- ns:EnchantPick), les composants (ns:EnchantNeeds) et les artisans (ns:EnchantMakers) sont ceux de la page Équipement.
local _, ns = ...
-- Partie « Mon personnage » : exécutée au démarrage seulement si le choix d'utilisation la comprend (Modules.lua)
ns.DeferModule("perso", function()
if not ns.HubEnv then return end
if setfenv then setfenv(1, ns.HubEnv) end
local GREEN_T, GOLD_T, RED_T, GREY_T = { 0.35, 1, 0.45 }, { 1, 0.82, 0.3 }, { 1, 0.42, 0.42 }, { 0.6, 0.6, 0.62 }
local ENCH = "Interface\\Icons\\Trade_Engraving"
local COIN, NOTE, FRIEND = "Interface\\Icons\\INV_Misc_Coin_02", "Interface\\Icons\\INV_Misc_Note_01", "Interface\\Icons\\INV_Misc_GroupLooking"

local function nameOf(id)
  local ok, n = pcall(function() return C_Item and C_Item.GetItemNameByID and C_Item.GetItemNameByID(id) end)
  return ok and ns.isStr(n) and n ~= "" and n or nil
end
-- (27/12/2026, « main droite alors que j'ai une arme à deux mains ? » : l'arme à deux mains porte son nom)
local function slotName(slot, link)
  if slot == 16 and link then
    local ok, loc = pcall(ns.GetEquipLoc, link)
    if ok and loc and ns.TWOH_LOCS[loc] then return ns.FrEn("Deux mains", "Two-handed") end
  end
  return ns.Tr(slotLabel(slot))
end

-- Chaque pièce portée qui peut recevoir un bonus : le conseil de la page Équipement, ce qu'il faut réunir, qui peut le poser
local function pieces()
  local out = {}
  local ok, adv = pcall(ns.EnchantAdvice, ns)
  for _, x in ipairs(ok and adv or {}) do
    local e = { x = x, slot = x.slot, link = x.link, todo = x.status == "missing" or x.status == "better" }
    if e.todo then
      local okP, pick = pcall(ns.EnchantPick, ns, x)
      e.pick = okP and pick or nil
      if e.pick then
        local okN, need = pcall(ns.EnchantNeeds, ns, e.pick)
        e.need = okN and need or { rows = {}, all = false, cost = 0, unknown = 0, gather = 0 }
        local okM, makers = pcall(ns.EnchantMakers, ns, e.pick)
        e.makers = okM and type(makers) == "table" and makers or {}
        local okS, spell = pcall(ns.EnchantRecipeSpell, ns, e.pick)
        e.spell = okS and spell or nil
      else e.todo = false end
    end
    -- (rien de posé et rien d'utile à poser : la pièce n'a pas sa place ici)
    if e.todo or x.status == "ok" or x.status == "proc" then out[#out + 1] = e end
  end
  return out
end
ns._EnchantPieces = pieces -- (tests)

-- Ce qu'il reste à acheter pour tout poser : les composants de toutes les pièces comptés ensemble (deux enchantements
-- qui veulent la même poussière ne comptent pas deux fois ce que tu as), l'or des quêtes compris ; unknown : sans prix
local function shopping(list)
  local want, order, gold = {}, {}, 0
  for _, e in ipairs(list) do
    if e.todo then
      for _, r in ipairs(e.need.rows) do
        if not r.bound then
          if not want[r.id] then want[r.id] = 0; order[#order + 1] = r.id end
          want[r.id] = want[r.id] + r.n
        end
      end
      if e.need.quest and not e.need.all then gold = gold + (e.need.quest.gold or 0) end
    end
  end
  local cost, unknown, lacking = gold, 0, 0
  for _, id in ipairs(order) do
    local miss = want[id] - ns:OwnedCount(id)
    if miss > 0 then
      lacking = lacking + 1
      local unit = ns:AHPrice(id) or ns:VendorPrice(id)
      if unit then cost = cost + unit * miss else unknown = unknown + 1 end
    end
  end
  return cost, unknown, lacking
end
ns._EnchantShopping = function() return shopping(pieces()) end -- (tests)

-- Ce que coûte encore une pièce, en un mot
local function costText(need)
  if need.all then return ns.FrEn("Tu as tout", "You have it all"), GREEN_T end
  if need.cost > 0 then return (need.unknown > 0 and "≥ " or "") .. ns.MoneyText(need.cost), nil end
  if need.gather > 0 then return ns.FrEn("À trouver", "To find"), GOLD_T end
  if need.unknown > 0 then return ns.FrEn("Prix inconnu", "Price unknown"), GREY_T end
  return "", nil
end
-- Message privé prêt pour l'artisan : ce qu'il te manque encore, ou « j'ai les composants » (rien ne part sans Entrée)
local function askText(e)
  local lacking, unnamed = {}, false
  for _, r in ipairs(e.need.rows) do
    if r.have < r.n then
      local nm = nameOf(r.id)
      if nm then lacking[#lacking + 1] = (r.n - r.have) .. " × " .. nm else unnamed = true end
    end
  end
  if unnamed and #lacking == 0 then lacking[1] = ns.FrEn("des composants", "some materials") end
  return ns:EnchantAskText(e.pick, lacking)
end

PAGE_FUNCS.enchants = function()
  clearToolbar()
  hub.pageTitle:SetText("Mes enchantements")
  -- Pour qui ces conseils sont faits : ta spé et la liste que tu suis (27/12/2026, « les enchantements conseillés
  -- s'adaptent-ils à la spécialisation désirée ? ») — avant, il fallait le deviner.
  local prof = ns.PROFILES[ns:GetProfileKey()]
  local mode = ns.BisMode and ns:BisMode() or "pre"
  local listName = ns.Tr(mode == "pvp" and "PvP" or mode == "raid" and "Avec le raid" or "Avant raid")
  hub.pageSub:SetText((prof and prof.name and (ns.FrEn("Conseils pour ", "Advice for ") .. ns.Tr(prof.name) .. ns.FrEn(", liste ", ", list: ") .. listName .. ". ") or "")
    .. ns.FrEn("Le meilleur bonus pour chaque pièce que tu portes, ce qu'il faut pour le poser, et qui peut le faire.",
    "The best bonus for each piece you wear, what it takes, and who can do it."))
  local all = pieces()
  local miss, better, good = {}, {}, {}
  for _, e in ipairs(all) do
    local t = not e.todo and good or e.x.status == "missing" and miss or better
    t[#t + 1] = e
  end
  local cost, unknown, lacking = shopping(all)
  local todo = #miss + #better
  if todo > 0 then
    toolButton(1, ns.FrEn("Tout dans mes courses", "All to my shopping list"), 190, function() ns:EnchantsShop(); ns:RefreshHub() end).tip =
      "Met les composants de tous ces enchantements dans ta liste de courses."
  end
  toolButton(2, ns.FrEn("Voir mon équipement", "See my gear"), 170, function() ns:ShowHub("gear") end)
  -- (31/12/2026) ces enchantements suivis comme des quêtes, sous les quêtes du jeu (ButsSortes.lua)
  local G = ns.Goals
  if todo > 0 and G and G.enchTodo and G.on() then
    local slots = G.enchTodo()
    if #slots > 0 then
      local on = G.hasAll("ench", slots)
      toolButton(3, on and ns.FrEn("Ne plus suivre", "Stop tracking") or ns.FrEn("Suivre", "Track"), 150, function()
        local n, full = G.followMany("ench", slots, not on)
        local wait = full > 0 and string.format(ns.FrEn("%s : la liste est pleine (%d objectifs).", "%s: the list is full (%d goals)."),
          ns.N(full, ns.FrEn("enchantement attendra", "enchant will wait"), ns.FrEn("enchantements attendront", "enchants will wait")), G.MAX) or nil
        ns.Notice(on and ns.FrEn("Ces enchantements ne sont plus suivis.", "These enchants are no longer tracked.")
          or n > 0 and (string.format(ns.FrEn("%s à l'écran, sous tes quêtes.", "%s on screen, under your quests."),
            ns.N(n, ns.FrEn("enchantement suivi", "enchant tracked"), ns.FrEn("enchantements suivis", "enchants tracked"))) .. (wait and (" " .. wait) or ""))
          or wait or ns.FrEn("Rien de plus à suivre.", "Nothing more to track."))
        ns:RefreshHub()
      end).tip = ns.FrEn("Chaque enchantement à poser devient un objectif sous tes quêtes : ses matières, puis qui le pose.", "Each enchant to put on becomes a goal under your quests: its materials, then who puts it on.")
    end
  end

  -- En haut : où tu en es, ce qu'il reste à acheter, et par quoi commencer (ce que tu peux déjà faire poser)
  local rows = {}
  local first = {}
  for _, e in ipairs(miss) do first[#first + 1] = e end
  for _, e in ipairs(better) do first[#first + 1] = e end
  table.sort(first, function(a, b)
    if a.need.all ~= b.need.all then return a.need.all end
    if (a.x.status == "missing") ~= (b.x.status == "missing") then return a.x.status == "missing" end
    return a.slot < b.slot
  end)
  for i = 1, math.min(3, #first) do
    local e = first[i]
    local txt, col = costText(e.need)
    rows[i] = { icon = ns._EnchantIcon and ns._EnchantIcon(e.pick) or ENCH, title = slotName(e.slot, e.link), sub = ns:EnchantName(e.pick), right = txt, color = col,
      tip = "Clic : la pièce dans Équipement", go = function() ns:ShowHub("gear") end }
  end
  ns._Hero({ icon = ENCH, over = ns.FrEn("Tes enchantements", "Your enchants"),
    title = string.format(ns.FrEn(#good > 1 and "%d pièces sur %d au mieux" or "%d pièce sur %d au mieux", "%d of %d pieces at their best"), #good, #all),
    line = todo == 0 and ns.Tr("Rien à poser : tout est au mieux.")
      or ns.N(#miss, ns.FrEn("pièce sans bonus", "piece without a bonus"), ns.FrEn("pièces sans bonus", "pieces without a bonus")) .. " · "
        .. ns.N(#better, ns.FrEn("à améliorer", "to improve"), ns.FrEn("à améliorer", "to improve")),
    todo = todo > 0 and (lacking == 0 and ns.FrEn("Tu as tous les composants", "You have every material")
      or cost > 0 and (ns.FrEn("Reste à acheter : ", "Left to buy: ") .. (unknown > 0 and "≥ " or "") .. ns.MoneyText(cost))
      or ns.FrEn("Composants à réunir", "Materials to gather")) or "",
    pct = #all > 0 and #good / #all * 100 or nil,
    stats = { { #miss, "À poser", #miss > 0 and RED_T or nil }, { #better, "À améliorer", #better > 0 and GOLD_T or nil }, { #good, "Au mieux", GREEN_T } },
    head = ns.FrEn("Par où commencer", "Where to start"), rows = rows, none = ns.FrEn("Toutes tes pièces ont leur meilleur bonus.", "Every piece has its best bonus.") })

  local list = {}
  local function piece(e)
    local x, pick, need = e.x, e.pick, e.need
    local txt, col = costText(need)
    local st = ns:EnchantStatsText(pick) or ""
    local now = x.status == "missing" and ns.FrEn("rien de posé", "nothing on it")
      or (ns.FrEn("à la place de ", "instead of ") .. (x.cur and ns:EnchantName(x.cur) or ns.FrEn("ton bonus actuel", "your current bonus")))
    list[#list + 1] = { key = "ench:" .. e.slot, title = slotName(e.slot, e.link) .. " · " .. ns:EnchantName(pick), rawTitle = true, quality = 1,
      icon = ns._EnchantIcon and ns._EnchantIcon(pick) or ENCH, sub = (st ~= "" and (st .. " · ") or "") .. now, right = txt, rightColor = col, right2 = "",
      tip = "Clic : la pièce dans Équipement", onClick = function() ns:ShowHub("gear") end }
    -- Ses composants : ce que tu as, ce que coûte ce qui manque
    for _, r in ipairs(need.rows) do
      local unit = not r.bound and (ns:AHPrice(r.id) or ns:VendorPrice(r.id)) or nil
      local lack = r.n - r.have
      list[#list + 1] = { id = r.id, key = "enchm:" .. e.slot .. ":" .. r.id, indent = 18,
        sub = r.have .. " / " .. r.n .. (ns.isStr(r.how) and r.how ~= "" and (" · " .. r.how) or ""),
        right = lack <= 0 and "✓" or r.bound and ns.FrEn("à trouver", "to find") or unit and ns.MoneyText(unit * lack) or ns.FrEn("prix inconnu", "price unknown"),
        rightColor = lack <= 0 and GREEN_T or r.bound and GOLD_T or not unit and GREY_T or nil, right2 = "" }
    end
    if need.quest and (need.quest.gold or 0) > 0 and not need.all then
      list[#list + 1] = { key = "enchg:" .. e.slot, indent = 18, title = ns.FrEn("Or demandé par le PNJ de la quête", "Gold asked by the quest NPC"), quality = 1, rawTitle = true,
        icon = COIN, sub = "", right = ns.MoneyText(need.quest.gold), right2 = "" }
    end
    -- Qui peut le poser : les artisans de ta guilde (un clic prépare le message), sinon comment l'avoir
    if #e.makers > 0 then
      for i = 1, math.min(3, #e.makers) do
        local m = e.makers[i]
        list[#list + 1] = { key = "enchw:" .. e.slot .. ":" .. m.name, indent = 18, title = m.name, quality = 1, rawTitle = true, icon = FRIEND,
          sub = ns.FrEn("Sait le poser", "Can do it") .. (#e.makers > 3 and i == 3 and string.format(ns.FrEn(" · et %d autres", " · and %d more"), #e.makers - 3) or ""),
          right = m.online and ns.FrEn("en ligne", "online") or ns.FrEn("hors ligne", "offline"), rightColor = m.online and GREEN_T or GREY_T, right2 = "",
          tip = "Clic : un message privé tout prêt, à envoyer avec Entrée",
          onClick = function() ns.WhisperReady(m.raw, askText(e)) end }
      end
    else
      local okH, how = pcall(ns.EnchantHowTo, ns, pick)
      if okH and ns.isStr(how) and how ~= "" then
        -- (la phrase est longue : entière dans l'infobulle de la ligne)
        local plain = how:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
        list[#list + 1] = { key = "ench?:" .. e.slot, indent = 18, title = ns.FrEn("Comment l'avoir", "How to get it"), quality = 1, rawTitle = true, icon = NOTE,
          sub = plain, right = "", right2 = "", tip = plain }
      end
    end
  end
  if #miss > 0 then
    list[#list + 1] = { header = "À poser", count = #miss }
    for _, e in ipairs(miss) do piece(e) end
  end
  if #better > 0 then
    list[#list + 1] = { header = "À améliorer", count = #better }
    for _, e in ipairs(better) do piece(e) end
  end
  if #good > 0 then
    list[#list + 1] = { header = "Au mieux", count = #good }
    for _, e in ipairs(good) do
      local x = e.x
      local st = x.cur and ns:EnchantStatsText(x.cur) or ""
      list[#list + 1] = { key = "ench:" .. e.slot, title = slotName(e.slot, e.link) .. " · " .. (x.cur and ns:EnchantName(x.cur) or ns.Tr("Bonus appliqué")), rawTitle = true, quality = 1,
        icon = ns._EnchantIcon and ns._EnchantIcon(x.cur) or ENCH, sub = x.later and (ns.FrEn("le meilleur que tu peux avoir · plus rare : ", "the best you can get · rarer: ") .. ns:EnchantName(x.later)) or st, titleColor = GREY_T,
        right = x.top and ns.FrEn("★ le meilleur", "★ the best") or "✓", rightColor = GREEN_T, right2 = "" }
    end
  end
  if #all == 0 then
    list[1] = { title = ns.FrEn("Aucune pièce à enchanter pour l'instant", "No piece to enchant for now"), quality = 1, rawTitle = true, icon = ENCH,
      sub = ns.FrEn("Équipe-toi : les bonus conseillés s'afficheront ici.", "Gear up: the suggested bonuses will show here.") }
  end
  showRows(list)
end

end)
