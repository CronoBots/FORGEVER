-- FORGEVER — Mon personnage : page « Réaux de Terremine » (données : Reals.lua)
local _, ns = ...
-- Partie « Mon personnage » : exécutée au démarrage seulement si le choix d'utilisation la comprend (Modules.lua)
ns.DeferModule("perso", function()
if not ns.HubEnv then return end
if setfenv then setfenv(1, ns.HubEnv) end
local GREEN_T, GOLD_T = { 0.35, 1, 0.45 }, { 1, 0.82, 0.3 }
local COIN, BOX = "Interface\\Icons\\INV_Misc_Coin_04", "Interface\\Icons\\INV_Crate_01"

local function names(list)
  local out = {}
  -- (boss que le jeu n'a pas encore nommé : laissé de côté, son nom vient au prochain passage)
  for _, b in ipairs(list) do if b.name then out[#out + 1] = b.name .. (b.rare and " " .. ns.RareMark(12) or "") .. (b.gives > 1 and " (" .. b.gives .. ")" or "") end end
  return out
end
-- Les max premiers noms, puis « et 8 autres » (la liste entière est au survol et dans la fiche du donjon)
local function someNames(list, max)
  local n = names(list)
  local more = #list - max
  if #n <= max or more <= 1 then return table.concat(n, ", ") end
  return table.concat(n, ", ", 1, max) .. string.format(ns.FrEn(" et %d autres", " and %d more"), more)
end
-- Quête de la semaine : dans ton journal, rendue, ou à prendre
local function weekly(list)
  local rows = {}
  for _, q in ipairs(ns.REAL_QUESTS) do
    local id = q[1]
    local on = C_QuestLog and C_QuestLog.IsOnQuest and C_QuestLog.IsOnQuest(id)
    local done = C_QuestLog and C_QuestLog.IsQuestFlaggedCompleted and C_QuestLog.IsQuestFlaggedCompleted(id)
    if on or done then
      local who = {}
      for _, npc in ipairs(q[2]) do who[#who + 1] = ns.NpcName(npc) or "?" end
      rows[#rows + 1] = { key = "reelq:" .. id, title = C_QuestLog.GetTitleForQuestID and C_QuestLog.GetTitleForQuestID(id) or "Quête de la semaine", quality = 1, icon = "Interface\\Icons\\INV_Misc_Note_01",
        sub = table.concat(who, " · "), right = on and "En cours" or "Fait", rightColor = on and GOLD_T or GREEN_T, right2 = "" }
    end
  end
  if #rows == 0 then
    rows[1] = { key = "reelq", title = "Une quête par semaine chez Pix Xizzix", quality = 1, icon = "Interface\\Icons\\INV_Misc_Note_01",
      sub = "Un objet de trois boss de donjon contre une bourse. À prendre à Baie-du-Butin.", right = "À prendre", rightColor = GOLD_T, right2 = "" }
  end
  list[#list + 1] = { header = "Quête de la semaine" }
  for _, r in ipairs(rows) do list[#list + 1] = r end
end

PAGE_FUNCS.reals = function()
  clearToolbar()
  local have, max, _, icon = ns:RealCount()
  icon = icon or COIN
  hub.pageTitle:SetText("Réaux de Terremine")
  local reset = ns:RealReset()
  hub.pageSub:SetText("Un par boss de donjon et par jour, au niveau 60." .. (reset and " Remise à zéro dans " .. ns.SpanText(reset - ns.ServerNow()) .. "." or ""))
  toolButton(1, "Aller chez Pix Xizzix", 150, function() ns.GoTo(1434, 28.4, 75.8, "Pix Xizzix", true) end).tip = "Pose un repère à Baie-du-Butin et ouvre la carte"
  ns._ToolCheck(2, "Pour moi", hub.realAll ~= true, function() hub.realAll = hub.realAll ~= true; ns:ShowHub("reals") end).tip = "Seulement les objets qui améliorent ta spé"
  local dungeons, shop = ns:RealDungeons(), ns:RealShop()
  local left, done = 0, 0
  for _, d in ipairs(dungeons) do left = left + d.n; for _, b in ipairs(d.done) do done = done + b.got end end

  -- Ce que tu vises : la meilleure amélioration, celle à portée d'abord dans la liste
  local best
  for _, x in ipairs(shop) do if x.gain and x.gain > 0.05 and not best then best = x end end
  local rows = {}
  for _, d in ipairs(dungeons) do
    if #d.left > 0 and #rows < 3 then
      rows[#rows + 1] = { icon = "Interface\\Icons\\INV_Misc_Key_10", title = d.name, sub = someNames(d.left, 1), right = "+" .. d.n, tip = "Clic : ses boss et leur butin",
        go = function() hub.instSel, hub.instTab, hub.instBoss = d.zid, "boss", false; resetScroll(); ns:ShowHub("instances") end }
    end
  end
  -- (nom pas encore donné par le jeu : la page se redessine quand il arrive ; 24/12/2026, « Howler's Furs » restait en anglais)
  local bestName, _, bestLink = false, nil, nil
  if best then bestName, _, bestLink = itemName(best.id); if not bestLink then ns._heroWait = "reals" end end
  ns._Hero({ icon = icon, over = ns.FrEn("Ta bourse", "Your purse"), title = (max and have .. " / " .. max or tostring(have)) .. " " .. ns.FrEn("Réaux", "Reals"), pct = max and have / max * 100 or nil,
    line = best and (ns.Tr("Ta meilleure amélioration") .. " : " .. (bestName or "?")) or ns.Tr("Rien de mieux que ton équipement"),
    todo = best and (have >= best.cost and ns.FrEn("tu peux l'acheter", "you can buy it") or string.format(ns.FrEn("encore %d", "%d to go"), best.cost - have)) or "",
    stats = { { done, "Reçus aujourd'hui" }, { left, "Encore possibles aujourd'hui", left > 0 and GOLD_T or nil }, { best and best.cost or "—", ns.FrEn("Prix de ta cible", "Price of your target") } },
    head = ns.FrEn("Où en gagner aujourd'hui", "Where to earn some today"), rows = rows, none = ns.FrEn("Tous les boss d'aujourd'hui t'ont donné leur Réal.", "Every boss already gave you today's Real.") })

  local list = {}
  if max and have >= max * 0.9 then
    list[#list + 1] = { title = have >= max and "Ta bourse est pleine" or "Ta bourse est presque pleine", titleColor = GOLD_T, quality = 1, icon = icon, sub = "Au-delà de " .. max .. ", les Réaux des boss sont perdus : pense à les dépenser." }
  end
  -- Les objets
  local rest = 0
  local mine = {}
  for _, x in ipairs(shop) do
    if hub.realAll == true or (x.gain and x.gain > 0.05) then
      local ok = have >= x.cost
      local e = { id = x.id, key = "reel:" .. x.id, right = (x.seen and "" or "≈ ") .. x.cost, rightColor = ok and GREEN_T or nil,
        sub = ok and "|cff59ff73Tu peux l'acheter|r" or "Encore " .. ns.N(x.cost - have, "Réal", "Réaux"), pct = math.min(100, have / x.cost * 100), right2 = "" }
      if x.gain and x.gain > 0.05 then e.right2 = ns.Dec(string.format("|cff1eff00+%.1f|r", x.gain)) end
      mine[#mine + 1] = e
    else rest = rest + 1 end
  end
  list[#list + 1] = { header = hub.realAll == true and "Tout ce que vend Pix Xizzix" or "Ce qui t'améliore chez Pix Xizzix", count = #mine }
  for _, e in ipairs(mine) do list[#list + 1] = e end
  if #mine == 0 then
    list[#list + 1] = { title = "Rien de mieux que ton équipement", quality = 1, icon = BOX, sub = "Il vend aussi des recettes de flacons et des composants : décoche « Pour moi » pour tout voir." }
  end

  -- Les donjons, ceux qui en donnent encore le plus d'abord
  list[#list + 1] = { header = "Aujourd'hui, par donjon", count = ns.N(left, "Réal possible", "Réaux possibles") }
  for _, d in ipairs(dungeons) do
    local total, tip = #d.left + #d.done, {}
    for _, b in ipairs(d.left) do if b.name then tip[#tip + 1] = b.name .. (b.rare and " " .. ns.RareMark(12) or "") end end
    for _, b in ipairs(d.done) do if b.name then tip[#tip + 1] = "|cff59ff73" .. b.name .. " +" .. b.got .. "|r" end end
    list[#list + 1] = { key = "reeld:" .. d.zid, title = d.name, quality = 1, icon = "Interface\\Icons\\INV_Misc_Key_10",
      sub = #d.left > 0 and (#names(d.left) > 0 and string.format(ns.FrEn("Reste %s : ", "%s left: "), ns.N(#d.left, "boss", ns.FrEn("boss", "bosses"))) .. someNames(d.left, 3) or ns.N(#d.left, "boss", "boss")) or "Tous ses boss t'ont déjà donné leur Réal.",
      right = #d.left > 0 and d.n .. "" or "Fait", rightColor = #d.left == 0 and GREEN_T or nil, right2 = #d.done > 0 and #d.left > 0 and #d.done .. " / " .. total or "",
      pct = #d.done > 0 and #d.done / total * 100 or nil, tipLines = tip, tip = "Clic : ses boss et leur butin",
      onClick = function() hub.instSel, hub.instTab, hub.instBoss = d.zid, "boss", false; resetScroll(); ns:ShowHub("instances") end }
  end
  weekly(list)
  showRows(list)
end
end)
