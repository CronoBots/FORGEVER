-- FORGEVER — Mon personnage : les quêtes d'un donjon, dans sa fiche (Donjons › un donjon › Quêtes). À gauche, quoi faire :
-- à prendre avant d'entrer, déjà dans ton journal, plus tard, rendues. À droite, la quête choisie : qui la donne, où,
-- et sa place sur la carte. Données : Preparation.lua et Instances.lua.
local _, ns = ...
-- Partie « Mon personnage » : exécutée au démarrage seulement si le choix d'utilisation la comprend (Modules.lua)
ns.DeferModule("perso", function()
if not ns.HubEnv then return end
if setfenv then setfenv(1, ns.HubEnv) end

local QUEST, IN_LOG, DONE = "Interface\\GossipFrame\\AvailableQuestIcon", "Interface\\GossipFrame\\ActiveQuestIcon", "Interface\\RaidFrame\\ReadyCheck-Ready"
local GREEN, YELLOW, ORANGE, GREY = { 0.35, 1, 0.45 }, { 1, 0.82, 0 }, { 1, 0.6, 0.25 }, { 0.55, 0.58, 0.62 }
-- Parties de la liste, dans l'ordre : titre, état dit à droite, sa couleur, son icône, quête grisée
local PARTS = {
  { "take", "À prendre avant d'entrer", "À prendre", GREEN, QUEST },
  { "inside", "À prendre sur place", "À prendre dans le donjon", GREEN, QUEST },
  { "log", "Dans ton journal", "Dans ton journal", YELLOW, IN_LOG },
  { "later", "Plus tard", "Pas encore possible", ORANGE, QUEST, true },
  { "done", "Rendues", "Rendue", GREY, DONE, true },
  { "hidden", "Enlevées de la liste", "Enlevée de la liste", GREY, QUEST, true },
  { "never", "Pas pour ce personnage", "Pas pour ce personnage", GREY, QUEST, true },
}
local LEFT, GAP, ROW, HEAD = 430, 14, 44, 30

local function far(d)
  if not d then return nil end
  if d < 995 then return math.max(10, math.floor(d / 10 + 0.5) * 10) .. " m" end
  local km = string.format("%.1f km", d / 1000)
  return ns.LANG == "en" and km or (km:gsub("%.", ","))
end
local function join(sep, ...)
  local t = {}
  for i = 1, select("#", ...) do local v = select(i, ...); if v and v ~= "" then t[#t + 1] = v end end
  return table.concat(t, sep)
end
-- Récompense qui t'améliore le plus
local function reward(q)
  local best
  for _, it in ipairs(q.items or {}) do if it.wear and it.gain > 0.05 and (not best or it.gain > best.gain) then best = it end end
  return best and string.format("+%.0f %%", best.pct) or nil
end
local function giver(x) return x.giver and (x.object and x.giver or "chez " .. x.giver) or nil end
local function zoneOf(x)
  if x.at then return ns.UiMapName(x.at.map) end
  local z = x.zone or x.q.npcZone
  return z and ns.ZoneName and ns.ZoneName(z) or nil
end

-- Toutes les quêtes du donjon, chacune dans sa partie ; r : ce que dit ns:DungeonPrep
local function sorted(zid)
  local r, quests = ns:DungeonPrep(zid), ns:InstanceQuests(zid)
  local p, seen = { take = {}, inside = r.inside, log = r.log, later = r.later, hidden = r.hidden, done = {}, never = {} }, {}
  for _, x in ipairs(r.take) do p.take[#p.take + 1] = x end
  for _, x in ipairs(r.lost) do p.take[#p.take + 1] = x end -- (donneur sans place connue sur la carte : après les autres)
  for _, part in pairs(p) do for _, x in ipairs(part) do seen[x.qid] = true end end
  -- Quête qui commence par la même qu'une autre : dite avec elle, et quand même dans la liste
  local with = {}
  for _, k in ipairs({ "take", "inside" }) do for _, x in ipairs(p[k]) do for id in pairs(x.alsoId or {}) do with[id] = x end end end
  for _, q in ipairs(quests) do
    if not seen[q.qid] then
      local x = { qid = q.qid, name = q.name, q = q, level = q.level, items = q.items }
      local k = "never"
      if q.done then k = "done"
      elseif with[q.qid] then k = "later"; x.after = with[q.qid]
      -- (conditions des quêtes pas chargées : l'état donné par la base)
      elseif not ns._QuestLib then k = q.state == "log" and "log" or (q.state == "ok" and "take" or "later") end
      p[k][#p[k] + 1] = x
    end
  end
  return p, r, #quests
end
-- Pourquoi pas tout de suite
local function waits(x)
  if x.after then return "S'ouvre après « " .. (x.after.stepName or x.after.name) .. " »" end
  if type(x.req) == "number" then return "À partir du niveau " .. x.req end
  if not x.why and (x.q.req or 0) > (UnitLevel("player") or 60) then return "À partir du niveau " .. x.q.req end
  return x.why == "level" and "Une quête qui y mène demande un niveau plus haut" or "Une quête qui y mène n'est pas encore possible pour toi"
end
-- Une phrase : quoi faire maintenant pour ce donjon
local function advice(p, r)
  local n = #p.take + #p.inside
  if n > 0 then
    if #p.take == 0 then return "Entre : les quêtes qui restent se prennent dans le donjon." end
    return (#p.take == 1 and "Avant d'entrer, va chercher cette quête." or "Avant d'entrer, va chercher ces " .. #p.take .. " quêtes, la plus proche d'abord.")
      .. " Clique sur une quête pour la voir sur la carte."
  end
  for _, x in ipairs(p.log) do if x.onStep then return "Finis d'abord « " .. (x.stepName or x.name) .. " », elle est dans ton journal : la suite s'ouvre quand tu la rends." end end
  if #p.log > 0 then return "Tout est pris : tu peux y aller." end
  if #p.later > 0 then return "Rien à prendre pour l'instant : les autres quêtes s'ouvriront plus tard." end
  if #p.done > 0 then return "Tu as déjà fait toutes les quêtes de ce donjon." end
  return "Aucune quête de ce donjon n'est pour ton personnage."
end

local function questRow(v, i)
  local r = v.questRows[i]
  if r then return r end
  r = CreateFrame("Button", nil, v)
  r:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  r.bg = r:CreateTexture(nil, "BACKGROUND"); r.bg:SetAllPoints()
  r.bar = r:CreateTexture(nil, "ARTWORK"); r.bar:SetPoint("TOPLEFT"); r.bar:SetPoint("BOTTOMLEFT"); r.bar:SetWidth(3)
  r.rule = r:CreateTexture(nil, "ARTWORK"); r.rule:SetPoint("BOTTOMLEFT", 0, 1); r.rule:SetPoint("BOTTOMRIGHT", 0, 1); r.rule:SetHeight(1)
  r.icon = r:CreateTexture(nil, "ARTWORK", nil, 1); r.icon:SetSize(20, 20); r.icon:SetPoint("LEFT", 12, 0)
  r.right = text(r, "GameFontHighlightSmall", 11, "medium"); r.right:SetPoint("TOPRIGHT", -10, -8); r.right:SetJustifyH("RIGHT")
  r.right2 = text(r, "GameFontHighlightSmall", 11, "bold"); r.right2:SetPoint("BOTTOMRIGHT", -10, 7); r.right2:SetJustifyH("RIGHT")
  r.name = text(r, "GameFontHighlight", 13, "medium"); r.name:SetPoint("TOPLEFT", 42, -7); r.name:SetPoint("RIGHT", r, "RIGHT", -76, 0)
  r.sub = text(r, "GameFontHighlightSmall", 11); r.sub:SetPoint("TOPLEFT", r.name, "BOTTOMLEFT", 0, -3); r.sub:SetPoint("RIGHT", r, "RIGHT", -76, 0)
  r.head = text(r, "GameFontNormal", 12, "bold"); r.head:SetPoint("BOTTOMLEFT", 4, 7)
  r.count = text(r, "GameFontHighlightSmall", 11, "medium"); r.count:SetPoint("BOTTOMRIGHT", -8, 7); r.count:SetJustifyH("RIGHT")
  for _, t in ipairs({ r.name, r.sub }) do t:SetJustifyH("LEFT"); pcall(t.SetWordWrap, t, false) end
  r.x, r.part, r.sel = false, false, false
  r:SetScript("OnEnter", function(self)
    if not self.x then return end
    if not self.sel then pcall(self.bg.SetColorTexture, self.bg, rgb(skin().hover)) end
    local k = self.part[1]
    if k ~= "take" and k ~= "inside" and k ~= "later" and k ~= "hidden" or self.x.after then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    ns.TrAdd(GameTooltip, k == "hidden" and "Clic droit : la remettre dans la liste" or "Clic droit : l'enlever de la liste, si tu ne veux pas la faire", 0.75, 0.75, 0.75, true)
    GameTooltip:Show()
  end)
  r:SetScript("OnLeave", function(self)
    if self.x and not self.sel then pcall(self.bg.SetColorTexture, self.bg, rgb(skin().row)) end
    GameTooltip:Hide()
  end)
  r:SetScript("OnClick", function(self, button)
    local x = self.x
    if not x then return end
    if button == "RightButton" then
      local k = self.part[1]
      if k == "hidden" then ns:PrepHide(x.qid, false)
      elseif (k == "take" or k == "inside" or k == "later") and not x.after then ns:PrepHide(x.qid, true)
      else return end
      GameTooltip:Hide()
    else hub.instQuest = x.qid; hub.lootOff = 0 end
    ns:ShowHub("instances")
  end)
  v.questRows[i] = r
  return r
end

-- Dessine la page dans le cadre v de la fiche ; keep : filtre du butin ; rend la phrase d'en-tête
function ns._DrawInstQuests(v, zid, keep)
  local I = ns._InstParts
  I.clear(v)
  local p, prep, total = sorted(zid)
  local W = v:GetWidth(); if not (ns.isNum(W) and W > 100) then W = BODY_W end
  local H = v:GetHeight(); if not (ns.isNum(H) and H > 100) then H = 520 end
  H = H - 20 -- place pour l'indication de défilement
  local s, RX = skin(), LEFT + GAP
  v.leftW = RX
  if total == 0 then
    v.banner:Hide()
    v.empty:ClearAllPoints(); v.empty:SetPoint("TOPLEFT", v, "TOPLEFT", 4, -8)
    v.empty:SetText("Aucune quête connue dans ce donjon."); v.empty:Show(); v:Show()
    return nil
  end
  -- La liste à plat : un titre par partie, puis ses quêtes
  local list, sel, selPart, count = {}, nil, nil, 0
  for _, part in ipairs(PARTS) do
    local l = p[part[1]]
    if #l > 0 then
      list[#list + 1] = { part = part, n = #l, h = HEAD }
      for _, x in ipairs(l) do
        list[#list + 1] = { part = part, x = x, h = ROW }
        count = count + 1
        if not sel or x.qid == hub.instQuest then sel, selPart = x, part end
      end
    end
  end
  -- Défilement : jamais plus loin que la dernière quête
  local maxOff, left = #list, H
  while maxOff > 0 and left - list[maxOff].h >= 0 do left = left - list[maxOff].h; maxOff = maxOff - 1 end
  if hub.instReveal then
    hub.instReveal = false
    for i, e in ipairs(list) do if e.x and e.x == sel then hub.bossOff = i - 4 end end
  end
  hub.bossOff = math.max(0, math.min(hub.bossOff or 0, maxOff))
  v.maxOff.bossOff = maxOff
  v.redraw = function() ns._DrawInstQuests(v, zid, keep) end
  local y, n, shown, before = 0, 0, 0, 0
  for i = 1, hub.bossOff do if list[i].x then before = before + 1 end end
  for i = hub.bossOff + 1, #list do
    local e = list[i]
    if y + e.h > H then break end
    n = n + 1
    local r = questRow(v, n)
    r:ClearAllPoints(); r:SetSize(LEFT, e.h - (e.x and 3 or 0)); r:SetPoint("TOPLEFT", v, "TOPLEFT", 0, -y)
    y = y + e.h
    r.x, r.part, r.sel = e.x or false, e.part, e.x ~= nil and e.x == sel
    local x = e.x
    for _, k in ipairs({ "bg", "icon", "name", "sub", "right", "right2" }) do r[k]:SetShown(x ~= nil) end
    for _, k in ipairs({ "rule", "head", "count" }) do r[k]:SetShown(x == nil) end
    r.bar:SetShown(r.sel)
    if not x then
      r.head:SetText(e.part[2]); r.head:SetTextColor(rgb(accent()))
      r.count:SetText(tostring(e.n)); r.count:SetTextColor(rgb(s.muted))
      pcall(r.rule.SetColorTexture, r.rule, rgb(s.border))
    else
      shown = shown + 1
      local k, dim = e.part[1], e.part[6]
      r.icon:SetTexture(x.ready and DONE or e.part[5]); pcall(r.icon.SetDesaturated, r.icon, dim and k ~= "done" or false)
      r.name:SetText((k == "take" or k == "inside") and x.stepName or x.name)
      r.name:SetTextColor(rgb(r.sel and accent() or (dim and s.muted or s.text)))
      local sub
      if k == "take" or k == "inside" then
        sub = join("  ·  ", k == "take" and zoneOf(x) or nil, giver(x) or (k == "inside" and "un objet trouvé sur place la commence") or nil)
      elseif k == "log" then sub = x.ready and "Prête à rendre" or (x.onStep and "À finir d'abord : « " .. (x.stepName or x.name) .. " »" or nil)
      elseif k == "later" then sub = waits(x) end
      if not sub or sub == "" then sub = (x.level or 0) > 1 and "niveau " .. x.level or "" end
      r.sub:SetText(sub); r.sub:SetTextColor(rgb(x.ready and GREEN or s.muted))
      local away = k == "take" and x.at and not x.at.d and prep.here and prep.here.c and x.at.c and prep.here.c ~= x.at.c
      local dist = k == "take" and (x.at and far(x.at.d) or (away and "autre continent")) or nil
      local gain = k ~= "done" and k ~= "never" and reward(x.q) or nil
      r.right:SetText(dist or gain or ""); r.right:SetTextColor(rgb(dist and s.muted or GREEN))
      r.right2:SetText(dist and gain or ""); r.right2:SetTextColor(rgb(GREEN))
      pcall(r.bg.SetColorTexture, r.bg, rgb(r.sel and s.hover or s.row))
      pcall(r.bar.SetColorTexture, r.bar, rgb(accent()))
    end
    r:Show()
  end
  I.more(v, "left", 0, LEFT, shown, count, before + 1)

  -- La quête choisie : bandeau, sa place sur la carte, ce qu'il faut savoir, ses récompenses
  local b, q, k = v.banner, sel.q, selPart[1]
  b:ClearAllPoints(); b:SetPoint("TOPLEFT", v, "TOPLEFT", RX, 0); b:SetSize(W - RX, 82)
  I.art(b.art, zid, W - RX, 82)
  I.edge(b, s.border)
  b.portrait:SetTexture(sel.ready and DONE or selPart[5]); pcall(b.portrait.SetTexCoord, b.portrait, 0, 1, 0, 1)
  pcall(b.ring.SetVertexColor, b.ring, rgb(selPart[4]))
  local first = sel.stepName and (k == "take" or k == "inside")
  b.name:SetText(first and sel.stepName or sel.name); b.name:SetTextColor(1, 0.86, 0.45)
  local c, state = selPart[4], sel.ready and "Prête à rendre" or selPart[3]
  if sel.ready then c = GREEN end
  b.sub:SetText(string.format("|cff%02x%02x%02x%s|r%s", math.floor(c[1] * 255), math.floor(c[2] * 255), math.floor(c[3] * 255), state,
    (sel.level or 0) > 1 and "  ·  niveau " .. sel.level or ""))
  b.sub:SetTextColor(0.85, 0.88, 0.92)
  if not v.go then
    v.go = makeButton(b, "Voir sur la carte", 160, 32, function()
      local x = v.go.x
      if x and x.at then ns.GoTo(x.at.map, x.at.x, x.at.y, x.stepName or x.name, true) end
    end)
    v.go:SetPoint("RIGHT", b, "RIGHT", -14, 0); v.go.x = false
    v.go.tip = "Ouvre la carte et y pose un repère"
  end
  v.go.x = k == "take" and sel.at and sel or false
  v.go:SetShown(v.go.x ~= false); v.go:SetActive(true)
  b:Show()

  local lines = {}
  local function line(name, t) if t and t ~= "" then lines[#lines + 1] = "|cff9a9a9a" .. name .. "|r  " .. t end end
  if k == "take" then
    local d = sel.at and far(sel.at.d)
    line("Où la prendre", join("  ·  ", giver(sel), zoneOf(sel), d or nil, not sel.at and "pas de repère connu sur la carte" or nil))
  elseif k == "inside" then line("Où la prendre", join(", ", "dans le donjon", giver(sel) or "un objet trouvé sur place la commence"))
  elseif k == "log" then
    if sel.onStep then line("D'abord", "finis « " .. (sel.stepName or sel.name) .. " », elle est dans ton journal") end
  elseif k == "later" then line("Quand", waits(sel)) end
  if first then
    line("Pourquoi", "elle ouvre « " .. sel.name .. " », la quête du donjon" .. (sel.left > 2 and " (" .. sel.left .. " quêtes à la suite)" or ""))
  end
  if sel.also then line("Ouvre aussi", table.concat(sel.also, ", ")) end
  if k ~= "take" and k ~= "inside" and q.npcName then
    line("Donnée par", q.npcName .. (q.npcZone and ns.ZoneName and ns.ZoneName(q.npcZone) and "  (" .. ns.ZoneName(q.npcZone) .. ")" or ""))
  end
  if q.chain and q.step then
    local t = {}
    for _, ch in ipairs(q.chain) do t[#t + 1] = (ch.cur and "|cffffd100► " or (ch.done and "|cff59ff70✓ " or "|cff8a8f98")) .. ch.name .. "|r" end
    line("Suite de quêtes", string.format("étape %d sur %d", q.step, #q.chain))
    lines[#lines + 1] = table.concat(t, "  ›  ")
  end
  if ns.isStr(q.obj) then line(first and "Objectif dans le donjon" or "Objectif", q.obj) end
  v.qinfo:ClearAllPoints(); v.qinfo:SetPoint("TOPLEFT", v, "TOPLEFT", RX + 4, -96); v.qinfo:SetWidth(W - RX - 8)
  v.qinfo:SetText(table.concat(lines, "\n")); v.qinfo:SetTextColor(rgb(s.text)); v.qinfo:Show()
  local th = v.qinfo:GetStringHeight(); th = (ns.isNum(th) and th > 0) and th or (#lines * 18)
  local items, y0 = keep(q.items or {}), 96 + th + 18
  v.rewardHead = v.rewardHead or text(v, "GameFontNormal", 13, "bold")
  v.rewardHead:ClearAllPoints(); v.rewardHead:SetPoint("TOPLEFT", v, "TOPLEFT", RX + 4, -y0); v.rewardHead:SetTextColor(rgb(s.text))
  v.rewardHead:SetText(#items > 0 and (#items > 1 and "Récompenses" or "Récompense") or "|cff9a9a9aPas d'équipement en récompense|r"); v.rewardHead:Show()
  y0 = y0 + 24
  local gap, ch = 8, 50
  local cw = math.floor((W - RX - gap) / 2)
  for i = 1, math.min(#items, math.max(1, math.floor((H - y0 + gap) / (ch + gap))) * 2) do
    local cell = I.cell(v, i)
    cell:ClearAllPoints(); cell:SetSize(cw, ch)
    cell:SetPoint("TOPLEFT", v, "TOPLEFT", RX + ((i - 1) % 2) * (cw + gap), -y0 - math.floor((i - 1) / 2) * (ch + gap))
    I.fill(cell, items[i])
  end
  v:Show()
  return advice(p, prep)
end
end)
