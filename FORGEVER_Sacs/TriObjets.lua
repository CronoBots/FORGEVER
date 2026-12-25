local ADDON, ns = "FORGEVER", FORGEVER_NS

-- « Tes objets » (24/12/2026) : tout ce que tu portes (et, au choix, ta banque telle qu'elle était à ta dernière
-- visite), rangé par ce qu'il y a à en faire : tes listes, les quêtes, ton métier, ce qui s'ouvre, l'équipement, ce
-- que tu gardes, le reste, ce qui ne sert à rien, ce qui est à vendre ; puis les objets notés que tu n'as plus.
-- Un clic sur une ligne ouvre sa fiche (FicheObjet.lua) ; un clic sur un titre replie le groupe ; un clic droit sur
-- le titre d'une de tes listes la renomme (nom vidé : la liste est supprimée).
-- Ouverte par /wfo tri, par Réglages, ou par une touche.

ns.ConfortDefine("infobulles", "Fiche et notes", {
  { key = "reviewOpen", kind = "action", button = "Ouvrir…", label = "Tes objets, par ce qu'il y a à en faire", desc = "Tes listes, les quêtes, ton métier, ce qui s'ouvre, ce qui ne sert à rien. Un clic sur un objet ouvre sa fiche.",
    run = function() ns:ShowItemReview() end },
})

local ROWS, W, RH = 18, 520, 20
local clearing -- (marques à retirer : premier clic droit donné, { kind, n, at })
local win
local GROUPS = { -- (dans l'ordre d'affichage, après tes listes)
  { "quest", "Quêtes" }, { "prof", "Ton métier" }, { "open", "À ouvrir" }, { "gear", "Équipement" }, { "keep", "À garder" },
  { "rest", "Le reste" }, { "none", "Aucun usage trouvé" }, { "sell", "À vendre" },
}
local function state()
  if not ns.db then return {} end
  if type(ns.db.review) ~= "table" then ns.db.review = { fold = {} } end
  if type(ns.db.review.fold) ~= "table" then ns.db.review.fold = {} end
  return ns.db.review
end

-- Le dernier de tes sacs (avec celui des composants quand le jeu en a un, comme SacsRubriques.lua)
local function lastBag() return NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS or 4 end
-- Ce que tu portes : objet → { n, quality } ; avec la banque : la copie gardée à ta dernière visite
local function owned(withBank)
  local out = {}
  -- (« only » : la banque seule, d'après ta dernière visite)
  for bag = 0, withBank == "only" and -1 or lastBag() do
    local okN, n = pcall(C_Container.GetContainerNumSlots, bag)
    for slot = 1, okN and ns.isNum(n) and n or 0 do
      local ok, info = pcall(C_Container.GetContainerItemInfo, bag, slot)
      if ok and type(info) == "table" and ns.isNum(info.itemID) then
        local o = out[info.itemID]
        if not o then o = { n = 0, quality = info.quality }; out[info.itemID] = o end
        o.n = o.n + (ns.isNum(info.stackCount) and info.stackCount or 1)
      end
    end
  end
  if withBank and ns.MyInventory then
    local ok, r = pcall(ns.MyInventory, ns)
    for id, n in pairs(ok and type(r) == "table" and type(r.bank) == "table" and r.bank or {}) do
      if ns.isNum(id) and ns.isNum(n) then
        local o = out[id]
        if not o then o = { n = 0 }; out[id] = o end
        o.n, o.bank = o.n + n, (o.bank or 0) + n
      end
    end
  end
  return out
end

-- Ce qui est entré dans tes sacs depuis ta connexion : objet → moment (rien de gardé d'une session à l'autre). Le premier
-- passage ne marque rien : tout ce que tu avais déjà est « ancien ». Un objet parti puis revenu est de nouveau récent.
local gotAt, seeded = {}, false
local function noteBags()
  local have = {}
  for bag = 0, lastBag() do
    local okN, n = pcall(C_Container.GetContainerNumSlots, bag)
    n = okN and ns.isNum(n) and n or 0
    -- (un seul appel protégé par sac, pas un par case : ce relevé tourne à chaque mouvement dans tes sacs)
    pcall(function()
      for slot = 1, n do
        local id = C_Container.GetContainerItemID(bag, slot)
        if id then have[id] = true end
      end
    end)
  end
  local now = GetTime and GetTime() or 0
  for id in pairs(have) do if gotAt[id] == nil then gotAt[id] = seeded and now or 0 end end
  for id in pairs(gotAt) do if not have[id] then gotAt[id] = nil end end
  seeded = true
end
ns._ReviewNoteBags = noteBags -- (tests)
do
  local f, pending = CreateFrame("Frame"), false
  f:RegisterEvent("PLAYER_LOGIN"); f:RegisterEvent("BAG_UPDATE_DELAYED")
  f:SetScript("OnEvent", function(self, event)
    if event == "PLAYER_REGEN_ENABLED" then self:UnregisterEvent(event) end
    if pending then return end
    -- (en combat, fenêtre fermée : un seul relevé, à la fin du combat)
    if seeded and InCombatLockdown and InCombatLockdown() and not (win and win:IsShown()) then self:RegisterEvent("PLAYER_REGEN_ENABLED") return end
    pending = true
    C_Timer.After(1, function() pending = false; pcall(noteBags) end)
  end)
end

-- Le groupe d'un objet que tu portes
local function verdict(id, o)
  if ns.ConfortIsKept and ns.ConfortIsKept(id) then return "keep" end
  if (ns.ConfortIsJunk and ns.ConfortIsJunk(id)) or o.quality == 0 then return "sell" end
  local ok, _, _, _, _, _, class = pcall(C_Item.GetItemInfoInstant, id)
  if ok and (class == 2 or class == 4) then return "gear" end
  local okP, p = pcall(ns.ItemPurpose, id)
  p = okP and p or nil
  return (p == "quest" or p == "prof" or p == "open" or p == "none") and p or "rest"
end
local function nameOf(id)
  local ok, name, _, quality = pcall(function() return C_Item.GetItemInfo(id) end)
  if ok and ns.isStr(name) then return name, quality end
  return (ns.KeptItemName and ns.KeptItemName(id)) or ("#" .. id), nil
end

-- La raison d'un objet, retenue le temps d'un affichage : la liste la demande pour la recherche puis pour chaque
-- ligne montrée, et chaque lettre tapée refait la liste (vidée au début de ns.ItemReviewRows)
local whyMemo = {}
local function why(id)
  local t = whyMemo[id]
  if t ~= nil then return t end
  local note = ns.ItemNote(id)
  if note then t = "|cffffd100" .. note .. "|r"
  else
    local ok, r = pcall(ns.ItemReasons, id)
    local first = ok and type(r) == "table" and r[1]
    t = first and first[1] or ""
  end
  whyMemo[id] = t
  return t
end
-- Ce que vaut une unité : le marchand, ou le dernier prix vu à l'hôtel des ventes s'il est plus haut
local function unitPrice(id)
  local ok, _, _, _, _, _, _, _, _, _, _, sell = pcall(function() return C_Item.GetItemInfo(id) end)
  local v = ok and ns.isNum(sell) and sell or 0
  local okA, a = pcall(function() return ns.AHPrice and ns:AHPrice(id) end)
  if okA and ns.isNum(a) and a > v then v = a end
  return v
end
-- Tris : ce qui compte le plus (qualité), nom, prix de la pile, nombre
ns.REVIEW_SORTS = { "quality", "name", "price", "count", "ilvl", "recent" }
local SORT_NAME = { quality = { "Qualité", "Quality" }, name = { "Nom", "Name" }, price = { "Prix", "Price" }, count = { "Nombre", "Count" },
  ilvl = { "Niveau d'objet", "Item level" }, recent = { "Récent", "Recent" } }
-- Ce qu'on montre : tout, ou seulement une marque
ns.REVIEW_SHOWS = { "all", "keep", "junk", "none", "plan" }
local SHOW_NAME = { all = { "tout", "all" }, keep = { "à garder", "keep" }, junk = { "à vendre", "sell" }, none = { "sans marque", "no mark" },
  plan = { "plan de place", "room plan" } }
-- Vue « plan de place » : tes sacs rangés dans l'ordre où « Sacs pleins » proposerait de s'en défaire, puis ce qu'il
-- ne propose jamais, avec la raison sur chaque ligne
local PLAN_GROUPS = { { "plan1", "Partirait en premier", "Would go first" }, { "plan2", "Seulement s'il le faut", "Only if needed" },
  { "plan3", "En dernier recours", "Last resort" } }
-- (le plan relit chaque case de tes sacs et tout ce qu'on sait de chaque objet : gardé une demi-seconde, le temps que
-- la recherche se tape et que la molette tourne)
local planAt, planMemo = -1e9, nil
local function bagPlan()
  local now = GetTime and GetTime() or 0
  if planMemo and now - planAt < 0.5 and now >= planAt then return true, planMemo end
  local ok, plan = pcall(ns.BagPlan)
  if ok and type(plan) == "table" then planAt, planMemo = now, plan end
  return ok, plan
end
ns._ReviewPlanReset = function() planMemo = nil end
local function planRows(q, searching)
  local rows = {}
  local ok, plan = bagPlan()
  if not (ok and type(plan) == "table") then return rows end
  local fold = state().fold
  local function push(key, title, items)
    if #items == 0 then return end
    local folded = not searching and fold[key] and true or false
    rows[#rows + 1] = { head = true, key = key, title = title, n = #items, folded = folded }
    if not folded then for _, it in ipairs(items) do rows[#rows + 1] = it end end
  end
  local function match(name, why) return not searching or ns._FoldName(name):find(q, 1, true) or ns._FoldName((tostring(why or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""))):find(q, 1, true) end
  local by = { {}, {}, {} }
  for i, g in ipairs(plan.go) do
    local name, qual = nameOf(g.id)
    if match(name, g.why) then
      local t = by[g.level]
      t[#t + 1] = { id = g.id, n = g.n, name = name, quality = qual or 1, order = i,
        extra = (g.free and "|cff9a9a9a" .. ns.FrEn("sans valeur", "worthless") .. "|r" or "|cffffffff" .. ns.MoneyShort(g.value) .. "|r") .. (g.why and "  " .. g.why or "") }
    end
  end
  -- (dans l'ordre du plan : le moins cher d'abord, comme la fenêtre « Sacs pleins »)
  for i, g in ipairs(PLAN_GROUPS) do push(g[1], ns.FrEn(g[2], g[3]), by[i]) end
  local never = {}
  for id, why in pairs(plan.kept) do
    local name, qual = nameOf(id)
    if match(name, why) then
      local okC, n = pcall(function() return C_Item.GetItemCount(id) end)
      never[#never + 1] = { id = id, n = okC and ns.isNum(n) and n or 1, name = name, quality = qual or 1, extra = why }
    end
  end
  table.sort(never, function(a, b) if a.extra ~= b.extra then return a.extra < b.extra end if a.name ~= b.name then return a.name < b.name end return a.id < b.id end)
  push("plan0", ns.FrEn("Jamais proposé", "Never offered"), never)
  return rows
end
local function itemLevel(id)
  local ok, _, _, _, lvl = pcall(function() return C_Item.GetItemInfo(id) end)
  return ok and ns.isNum(lvl) and lvl or 0
end
local function plain(s) return (tostring(s or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end

-- Ce que les quêtes de ton journal demandent encore (24/12/2026) : { [objet] = { have, need, quest } }. Les objets
-- viennent de nos données de quêtes, le compte de l'objectif du jeu qui porte le nom de l'objet ; un objectif déjà
-- rempli, ou sans compte lisible, n'est pas listé.
local needAt, needMemo = -1e9, {}
-- quête → objets qu'elle demande, dressé une fois (nos données de quêtes ne changent pas en cours de jeu) : sans lui,
-- chaque relecture parcourait toutes les quêtes connues pour les quelques-unes de ton journal
local byQuest
local function questItems()
  if byQuest then return byQuest end
  byQuest = {}
  for _, src in ipairs({ ns.ITEM_QUESTS, ns.QUEST_ITEMS }) do
    for id, raw in pairs(type(src) == "table" and src or {}) do
      if ns.isNum(id) then
        for q in tostring(raw):gmatch("%d+") do
          q = tonumber(q)
          local t = byQuest[q]
          if not t then t = {}; byQuest[q] = t end
          t[#t + 1] = id
        end
      end
    end
  end
  return byQuest
end
function ns.QuestNeeds()
  local now = GetTime and GetTime() or 0
  if now - needAt < 5 and now >= needAt then return needMemo end
  needAt, needMemo = now, {}
  local lib = ns._QuestLib
  if not (lib and lib.log and type(lib.log.on) == "table" and type(ns.ITEM_QUESTS) == "table" and C_QuestLog and C_QuestLog.GetQuestObjectives) then return needMemo end
  pcall(lib.refresh)
  local goals = {} -- quête → { [nom d'objet en minuscules] = { have, need } }
  for q in pairs(lib.log.on) do
    local ok, list = pcall(C_QuestLog.GetQuestObjectives, q)
    local t = {}
    for _, o in ipairs(ok and type(list) == "table" and list or {}) do
      if type(o) == "table" and o.type == "item" and ns.isNum(o.numRequired) and ns.isNum(o.numFulfilled) and o.numFulfilled < o.numRequired and ns.isStr(o.text) then
        t[#t + 1] = { text = o.text:lower(), have = o.numFulfilled, need = o.numRequired }
      end
    end
    if #t > 0 then goals[q] = t end
  end
  if next(goals) == nil then return needMemo end
  local function match(id, q)
    local t = goals[q]
    if not t or needMemo[id] then return end
    local okN, name = pcall(function() return C_Item.GetItemInfo(id) end)
    name = okN and ns.isStr(name) and name:lower() or nil
    -- (l'objectif qui commence par le nom de l'objet d'abord : « Griffe » ne prend pas celui de « Griffe acérée »)
    local hit
    for _, o in ipairs(name and t or {}) do
      if o.text:sub(1, #name) == name and not o.text:sub(#name + 1, #name + 1):find("[%a\128-\255]") then hit = o break end
    end
    if not hit then for _, o in ipairs(name and t or {}) do if o.text:find(name, 1, true) then hit = o break end end end
    if hit then
      local okQ, qn = pcall(lib.questName, q)
      needMemo[id] = { have = hit.have, need = hit.need, quest = okQ and ns.isStr(qn) and qn or nil }
    end
  end
  local index = questItems()
  for q in pairs(goals) do
    for _, id in ipairs(index[q] or {}) do match(id, q) end
  end
  return needMemo
end
ns._QuestNeedsReset = function() needAt = -1e9; byQuest = nil end -- (tests)

-- Les lignes à afficher : { head = true, key, title, n } ou { id, n, bank, name, quality, price }
-- query : texte cherché dans le nom, ta note, la raison et le nom de la liste (sans majuscules ni accents)
function ns.ItemReviewRows(withBank, query, sort, show)
  whyMemo = {}
  local have = owned(withBank)
  local fold = state().fold
  local rows = {}
  local q = ns.isStr(query) and ns._FoldName(query:gsub("^%s+", ""):gsub("%s+$", "")) or ""
  local searching = q ~= ""
  sort = SORT_NAME[sort] and sort or "quality"
  show = SHOW_NAME[show] and show or "all"
  if show == "plan" then return planRows(q, searching) end
  local function shown(id)
    if show == "all" then return true end
    local kept, junk = ns.ConfortIsKept and ns.ConfortIsKept(id), ns.ConfortIsJunk and ns.ConfortIsJunk(id)
    if show == "keep" then return kept elseif show == "junk" then return junk end
    return not kept and not junk
  end
  local function group(key, title, ids, extra)
    if #ids == 0 then return end
    local whole = searching and key:sub(1, 5) == "list:" and ns._FoldName(title):find(q, 1, true) ~= nil -- (le nom de la liste : toute la liste)
    local items = {}
    for _, id in ipairs(ids) do
      local name, qual = nameOf(id)
      local o = have[id]
      if shown(id) and (not searching or whole or ns._FoldName(name):find(q, 1, true) or ns._FoldName(plain(why(id))):find(q, 1, true)) then
        local n = o and o.n or 0
        items[#items + 1] = { id = id, n = n, bank = o and o.bank, name = name, quality = (o and o.quality) or qual or 1,
          price = sort == "price" and unitPrice(id) * math.max(n, 1) or nil, extra = extra and extra[id] or nil,
          ilvl = sort == "ilvl" and itemLevel(id) or nil, at = sort == "recent" and (gotAt[id] or 0) or nil }
      end
    end
    if #items == 0 then return end
    table.sort(items, function(a, b)
      if not extra and (a.n > 0) ~= (b.n > 0) then return a.n > 0 end -- (ce que tu as d'abord)
      if sort == "price" and a.price ~= b.price then return a.price > b.price end
      if sort == "count" and a.n ~= b.n then return a.n > b.n end
      if sort == "ilvl" and a.ilvl ~= b.ilvl then return a.ilvl > b.ilvl end
      if sort == "recent" and a.at ~= b.at then return a.at > b.at end
      if sort == "quality" and a.quality ~= b.quality then return a.quality > b.quality end
      if a.name ~= b.name then return a.name < b.name end
      return a.id < b.id
    end)
    -- (pendant une recherche, rien n'est replié : on voit ce qu'on cherche)
    local folded = not searching and fold[key] and true or false
    rows[#rows + 1] = { head = true, key = key, title = title, n = #items, folded = folded }
    if not folded then for _, it in ipairs(items) do rows[#rows + 1] = it end end
  end
  -- Ce que tes quêtes demandent encore, tout en haut : « 3 / 8 » et le nom de la quête
  do
    local ok, needs = pcall(ns.QuestNeeds)
    local ids, extra = {}, {}
    for id, x in pairs(ok and type(needs) == "table" and needs or {}) do
      ids[#ids + 1] = id
      extra[id] = "|cffffffff" .. x.have .. " / " .. x.need .. "|r" .. (x.quest and "  " .. x.quest or "")
    end
    group("need", ns.FrEn("Tes quêtes demandent encore", "Your quests still need"), ids, extra)
  end
  -- Tes listes : tout ce que tu y as mis, que tu l'aies sur toi ou non
  local listed = {}
  for _, l in ipairs(ns.ItemLists()) do
    local ids = {}
    for id in pairs(l.items) do ids[#ids + 1] = id; listed[id] = true end
    group("list:" .. l.name, l.name, ids)
  end
  -- Puis ce que tu portes, par ce qu'il y a à en faire (ce qui est déjà dans une liste n'est pas redit)
  local by = {}
  for id, o in pairs(have) do
    if not listed[id] then
      local v = verdict(id, o)
      by[v] = by[v] or {}
      by[v][#by[v] + 1] = id
    end
  end
  for _, g in ipairs(GROUPS) do group(g[1], ns.Tr(g[2]), by[g[1]] or {}) end
  -- Enfin les objets notés que tu n'as plus sur toi
  local noted = {}
  for id in pairs(ns.db and type(ns.db.itemNotes) == "table" and ns.db.itemNotes or {}) do
    if ns.isNum(id) and not have[id] and not listed[id] then noted[#noted + 1] = id end
  end
  group("noted", ns.FrEn("Notés, pas sur toi", "Noted, not on you"), noted)
  return rows
end

local function draw()
  if not (win and win:IsShown()) then return end
  local E = ns.HubEnv
  local S = E.skin()
  win.box:SetColors(S.panel, S.border)
  win.title:SetTextColor(E.rgb(S.text))
  local query = win.search:GetText()
  if not ns.isStr(query) then query = "" end
  if state().sort == "recent" and not seeded then pcall(noteBags) end
  local rows = ns.ItemReviewRows(state().bank, query, state().sort, state().show)
  win.data = rows
  win.off = math.max(0, math.min(win.off, #rows - ROWS))
  for i = 1, ROWS do
    local b, r = win.rows[i], rows[win.off + i]
    b.row = r
    if not r then b:Hide()
    else
      b:Show()
      if r.head then
        b.icon:Hide(); b.right:SetText("")
        b.name:ClearAllPoints(); b.name:SetPoint("LEFT", 2, 0); b.name:SetWidth(W - 40)
        b.name:SetText((r.folded and "+ " or "– ") .. r.title .. "  |cff9a9a9a" .. r.n .. "|r")
        b.name:SetTextColor(1, 0.82, 0)
      else
        local ok, icon = pcall(function() return C_Item.GetItemIconByID(r.id) end)
        b.icon:SetTexture(ok and icon or "Interface\\Icons\\INV_Misc_QuestionMark"); b.icon:Show()
        if b.icon.SetDesaturated then b.icon:SetDesaturated(r.n == 0) end
        b.name:ClearAllPoints(); b.name:SetPoint("LEFT", b.icon, "RIGHT", 6, 0); b.name:SetWidth(230)
        local count = r.n > 1 and (" |cffffffff×" .. r.n .. "|r") or ""
        -- (ta marque, d'un signe : ✓ vert « à garder », pièce dorée « à vendre »)
        local badge = (ns.ConfortIsKept and ns.ConfortIsKept(r.id)) and " |cff59ff73✓|r" or (ns.ConfortIsJunk and ns.ConfortIsJunk(r.id)) and " |TInterface\\MoneyFrame\\UI-GoldIcon:11:11|t" or ""
        b.name:SetText(r.name .. count .. badge)
        local col = r.n == 0 and S.muted or E.QCOLOR[r.quality] or S.text
        b.name:SetTextColor(col[1], col[2], col[3])
        local where = not r.extra and r.n == 0 and ns.FrEn("pas sur toi", "not on you") or (r.bank and r.bank >= r.n) and ns.FrEn("en banque", "in the bank") or nil
        local t = r.extra or why(r.id)
        if r.price and r.price > 0 then t = ns.MoneyShort(r.price) .. (t ~= "" and "  " or "") .. t end
        if r.ilvl and r.ilvl > 1 then t = "|cffffffff" .. string.format(ns.FrEn("niv. %d", "lvl %d"), r.ilvl) .. "|r" .. (t ~= "" and "  " or "") .. t end
        if r.at and r.at > 0 then t = "|cff59ff73" .. ns.FrEn("nouveau", "new") .. "|r" .. (t ~= "" and "  " or "") .. t end
        b.right:SetText(where and ("|cff9a9a9a" .. where .. "|r" .. (t ~= "" and "  " or "")) .. t or t)
        b.right:SetTextColor(E.rgb(S.muted))
      end
    end
  end
  local showing = SHOW_NAME[state().show] and state().show or "all"
  win.none:SetText(#rows == 0 and (query:gsub("%s", "") ~= "" and ns.FrEn("Rien ne correspond à ta recherche.", "Nothing matches your search.")
    or showing ~= "all" and ns.FrEn("Aucun objet avec ce choix.", "No item with this choice.") or ns.FrEn("Tes sacs sont vides.", "Your bags are empty.")) or "")
  -- Remplissage des sacs, à côté du titre
  local used, total = 0, 0
  for bag = 0, lastBag() do
    local okN, n = pcall(C_Container.GetContainerNumSlots, bag)
    local okF, free = pcall(C_Container.GetContainerNumFreeSlots, bag)
    if okN and ns.isNum(n) and n > 0 then total = total + n; used = used + n - (okF and ns.isNum(free) and free or 0) end
  end
  win.fill:SetText(total > 0 and string.format(ns.FrEn("Sacs %d / %d", "Bags %d / %d"), used, total) or "")
  if total > 0 and used >= total then win.fill:SetTextColor(1, 0.35, 0.35) else win.fill:SetTextColor(E.rgb(S.muted)) end
  win.none:SetTextColor(E.rgb(S.muted))
  local renaming = win.rename:IsShown()
  local armed = clearing and GetTime() - clearing.at < 5 and clearing or nil
  win.more:SetText(armed and string.format(ns.FrEn("Clic droit encore : retirer ces %d marques", "Right-click again: remove these %d marks"), armed.n) or renaming and ns.FrEn("Entrée : renommer · vide : supprimer la liste · Échap : annuler", "Enter: rename · empty: delete the list · Esc: cancel") or #rows > ROWS and string.format(ns.FrEn("Molette : %d sur %d", "Wheel: %d of %d"), math.min(win.off + ROWS, #rows), #rows) or "")
  win.more:SetTextColor(E.rgb(S.muted))
  local wb = state().bank
  win.bank.text:SetText(wb == "only" and ns.FrEn("Où : banque", "Where: bank") or wb and ns.FrEn("Où : sacs et banque", "Where: bags and bank") or ns.FrEn("Où : sacs", "Where: bags")); win.bank:Restyle()
  local sn = SORT_NAME[state().sort] or SORT_NAME.quality
  ns.SetShownText(win.sort.text, ns.FrEn("Tri : ", "Sort: ") .. ns.FrEn(sn[1], sn[2])); win.sort:Restyle()
  local vn = SHOW_NAME[showing]
  win.show.text:SetText((showing ~= "all" and "|cffffd100" or "") .. ns.FrEn("Voir : ", "Show: ") .. ns.FrEn(vn[1], vn[2]) .. (showing ~= "all" and "|r" or "")); win.show:Restyle()
  win.searchBox:SetColors(S.panel, S.border); win.search:SetTextColor(E.rgb(S.text))
  win.searchHint:SetTextColor(E.rgb(S.muted)); win.searchHint:SetShown(query == "" and not win.search:HasFocus())
  win.close:Restyle()
end
function ns.RefreshItemReview() draw() end

local function build()
  local E = ns.HubEnv
  local f = CreateFrame("Frame", "FORGEVERTesObjets", UIParent)
  f:SetSize(W, 52 + ROWS * RH + 60); f:SetPoint("CENTER", -260, 30); f:SetFrameStrata("DIALOG"); f:SetClampedToScreen(true)
  f:EnableMouse(true); f:SetMovable(true); f:RegisterForDrag("LeftButton")
  f:SetScript("OnDragStart", f.StartMoving); f:SetScript("OnDragStop", f.StopMovingOrSizing)
  if f.SetToplevel then f:SetToplevel(true) end
  E.shadow(f); f.box = E.box(f, "BACKGROUND", 10)
  f.title = E.text(f, "GameFontNormal", 15, "bold"); f.title:SetPoint("TOPLEFT", 14, -14); f.title:SetText(ns.FrEn("Tes objets", "Your items"))
  f.fill = E.text(f, "GameFontHighlightSmall", 11); f.fill:SetPoint("BOTTOMLEFT", f.title, "BOTTOMRIGHT", 10, 1)
  f.close = E.makeButton(f, "×", 26, 24, function() f:Hide() end, "ghost"); f.close:SetPoint("TOPRIGHT", -8, -8)
  -- Recherche : le nom, ta note, la raison, ou le nom d'une de tes listes
  local sb = CreateFrame("EditBox", nil, f)
  sb:SetSize(220, 24); sb:SetPoint("TOPRIGHT", -42, -9); sb:SetAutoFocus(false); sb:SetMaxLetters(40)
  if sb.SetFontObject then sb:SetFontObject("GameFontHighlightSmall") end
  sb:SetTextInsets(8, 8, 0, 0)
  f.searchBox = E.box(sb, "BACKGROUND", 6)
  f.searchHint = E.text(sb, "GameFontHighlightSmall", 11); f.searchHint:SetPoint("LEFT", 8, 0); f.searchHint:SetText(ns.FrEn("Chercher…", "Search…"))
  sb:SetScript("OnTextChanged", function() f.off = 0; if f:IsShown() and f.sort then ns.RefreshItemReview() end end)
  sb:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
  sb:SetScript("OnEscapePressed", function(self) self:SetText(""); self:ClearFocus(); ns.RefreshItemReview() end)
  sb:SetScript("OnEditFocusGained", function() f.searchHint:Hide() end)
  sb:SetScript("OnEditFocusLost", function() ns.RefreshItemReview() end)
  f.search = sb
  f.rows, f.off = {}, 0
  for i = 1, ROWS do
    local b = CreateFrame("Button", nil, f)
    b:SetSize(W - 28, RH); b:SetPoint("TOPLEFT", 14, -44 - (i - 1) * RH)
    b.icon = b:CreateTexture(nil, "ARTWORK"); b.icon:SetSize(16, 16); b.icon:SetPoint("LEFT", 12, 0)
    if b.icon.SetTexCoord then b.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93) end
    b.name = E.text(b, "GameFontHighlightSmall", 12); b.name:SetJustifyH("LEFT"); b.name:SetWordWrap(false)
    b.right = E.text(b, "GameFontHighlightSmall", 11); b.right:SetPoint("RIGHT", -2, 0); b.right:SetWidth(W - 28 - 270); b.right:SetJustifyH("RIGHT"); b.right:SetWordWrap(false)
    local hl = b:CreateTexture(nil, "HIGHLIGHT"); hl:SetAllPoints(); hl:SetColorTexture(1, 1, 1, 0.06)
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    b:SetScript("OnClick", function(self, button)
      local r = self.row
      if type(r) ~= "table" then return end
      if r.head and button == "RightButton" then
        -- (une de tes listes : son nom s'écrit sur place)
        local old = r.key:match("^list:(.+)$")
        -- (« À garder » et « À vendre » : deux clics droits retirent toutes les marques de cette sorte)
        local kind = r.key == "keep" and "keep" or r.key == "sell" and "junk" or nil
        if kind then
          local ids = ns.ConfortMarked(kind)
          local c = clearing
          if c and c.kind == kind and c.at and GetTime() - c.at < 5 then
            for _, id in ipairs(ids) do ns.ConfortMark(id, nil) end
            clearing = nil
          elseif #ids > 0 then
            clearing = { kind = kind, n = #ids, at = GetTime() }
            C_Timer.After(5.1, function() if win and win:IsShown() then draw() end end) -- (la demande s'efface d'elle-même)
          else clearing = nil end
          draw()
          return
        end
        if not old then return end
        local e = f.rename
        e.old = old
        e:ClearAllPoints(); e:SetPoint("LEFT", self, "LEFT", 0, 0); e:SetText(old); e:Show(); e:SetFocus()
        if e.HighlightText then e:HighlightText() end
        draw()
      elseif r.head then
        local fold = state().fold
        fold[r.key] = not fold[r.key] or nil
        draw()
      elseif button == "RightButton" then
        -- (clic droit : ta marque tourne — à garder, à vendre, plus de marque)
        local kept = ns.ConfortIsKept and ns.ConfortIsKept(r.id)
        local junk = ns.ConfortIsJunk and ns.ConfortIsJunk(r.id)
        ns.ConfortMark(r.id, (not kept and not junk) and "keep" or kept and "junk" or nil)
        planMemo = nil
        draw()
      elseif IsShiftKeyDown and IsShiftKeyDown() then
        if ns.ShareItem then ns.ShareItem(r.id) end -- (Maj + clic : son lien dans la discussion)
      else ns:ShowItemSheet(tostring(r.id)) end
    end)
    b:SetScript("OnEnter", function(self)
      local r = self.row
      if type(r) == "table" and r.head and GameTooltip and (r.key == "keep" or r.key == "sell" or r.key:sub(1, 5) == "list:") then
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine(r.key:sub(1, 5) == "list:" and ns.FrEn("Clic droit : renommer ou supprimer la liste", "Right-click: rename or delete the list")
          or ns.FrEn("Deux clics droits : retirer toutes ces marques", "Two right-clicks: remove all these marks"), 0.8, 0.8, 0.8)
        GameTooltip:Show()
        return
      end
      if not (type(r) == "table" and r.id and GameTooltip) then return end
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
      local ok = pcall(GameTooltip.SetHyperlink, GameTooltip, "item:" .. r.id)
      if ok then
        GameTooltip:AddLine(" ")
        -- (la raison en entier : sur la ligne, un texte long est coupé)
        local full = r.extra or why(r.id)
        if full ~= "" then GameTooltip:AddLine(full, 0.8, 0.8, 0.8, true) end
        GameTooltip:AddLine(ns.FrEn("Clic : sa fiche · Clic droit : à garder, à vendre, sans marque", "Click: its sheet · Right-click: keep, sell, no mark"), 0.6, 0.6, 0.6)
        GameTooltip:AddLine(ns.FrEn("Maj + clic : son lien dans la discussion", "Shift-click: its link in chat"), 0.6, 0.6, 0.6)
        GameTooltip:Show()
      end
    end)
    b:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    f.rows[i] = b
  end
  local e = CreateFrame("EditBox", nil, f)
  e:SetSize(240, RH); e:SetAutoFocus(false); e:SetMaxLetters(24); e:SetFrameLevel((f:GetFrameLevel() or 1) + 10)
  if e.SetFontObject then e:SetFontObject("GameFontHighlightSmall") end
  e:SetTextInsets(6, 6, 0, 0)
  e.box = E.box(e, "BACKGROUND", 6)
  local function done(apply)
    if apply and e.old then
      local name = e:GetText() or ""
      if name:gsub("%s", "") == "" then
        ns.ItemListDelete(e.old); state().fold["list:" .. e.old] = nil
      else
        local ok, new = ns.ItemListRename(e.old, name)
        if ok then -- (repliée, elle le reste sous son nouveau nom)
          local fold = state().fold
          local was = fold["list:" .. e.old]
          fold["list:" .. e.old] = nil
          fold["list:" .. new] = was
        else
          ns.Notice(ns.FrEn("Une autre liste porte déjà ce nom.", "Another list already has that name."))
        end
      end
    end
    e.old = nil
    e:ClearFocus(); e:Hide(); draw()
  end
  e:SetScript("OnEnterPressed", function() done(true) end)
  e:SetScript("OnEscapePressed", function() done(false) end)
  e:Hide()
  f.rename = e
  f.none = E.text(f, "GameFontHighlight", 12); f.none:SetPoint("TOPLEFT", 14, -48)
  f.more = E.text(f, "GameFontHighlightSmall", 11); f.more:SetPoint("BOTTOMRIGHT", -14, 40) -- (sur sa ligne, au-dessus des boutons)
  -- (tes sacs, tes sacs et ta banque, ta banque seule — d'après ta dernière visite)
  f.bank = E.makeButton(f, "", 150, 24, function()
    local s = state()
    if s.bank == "only" then s.bank = nil elseif s.bank then s.bank = "only" else s.bank = true end
    f.off = 0; draw()
  end)
  f.bank:SetPoint("BOTTOMLEFT", 14, 10)
  f.sort = E.makeButton(f, "", 140, 24, function()
    local s = state()
    local at = 1
    for i, k in ipairs(ns.REVIEW_SORTS) do if k == s.sort then at = i end end
    s.sort = ns.REVIEW_SORTS[at % #ns.REVIEW_SORTS + 1]
    f.off = 0; draw()
  end)
  f.sort:SetPoint("LEFT", f.bank, "RIGHT", 8, 0)
  -- (tout, ou une seule marque)
  f.show = E.makeButton(f, "", W - 28 - 150 - 140 - 16, 24, function()
    local s = state()
    local at = 1
    for i, k in ipairs(ns.REVIEW_SHOWS) do if k == s.show then at = i end end
    local nxt = ns.REVIEW_SHOWS[at % #ns.REVIEW_SHOWS + 1]
    s.show = nxt ~= "all" and nxt or nil
    f.off = 0; draw()
  end)
  f.show:SetPoint("LEFT", f.sort, "RIGHT", 8, 0)
  f:EnableMouseWheel(true)
  f:SetScript("OnMouseWheel", function(self, d) if self.rename:IsShown() then return end; self.off = self.off - d * 3; draw() end)
  -- (les sacs changent : la liste suit, tant que la fenêtre est ouverte)
  local pending = false
  f:SetScript("OnEvent", function()
    if pending or not f:IsShown() then return end
    pending = true
    C_Timer.After(0.3, function() pending = false; draw() end)
  end)
  f:SetScript("OnShow", function(self) self:RegisterEvent("BAG_UPDATE_DELAYED") end)
  f:SetScript("OnHide", function(self) self:UnregisterEvent("BAG_UPDATE_DELAYED") end)
  f:Hide()
  if UISpecialFrames then table.insert(UISpecialFrames, "FORGEVERTesObjets") end
  return f
end
ns._ItemReview = function() return win end -- (tests)

function ns:ShowItemReview()
  if win and win:IsShown() then win:Hide() return end -- (même touche : fermée)
  if not win then win = build() end
  if ns.ItemUsesWarm then ns.ItemUsesWarm() end
  win.off = 0
  win:Show(); draw()
  -- (relu un instant après ; et de nouveau quand tes métiers sont tous lus, voir buildNext dans ConfortUsages.lua)
  C_Timer.After(1, function() if win:IsShown() then draw() end end)
end
_G["BINDING_NAME_FORGEVER_REVIEW"] = ns.FrEn("Tes objets, par ce qu'il y a à en faire", "Your items, by what to do with them")
