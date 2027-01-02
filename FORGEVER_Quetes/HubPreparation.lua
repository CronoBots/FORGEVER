-- FORGEVER — Mon personnage : les quêtes d'un donjon, dans sa fiche (Donjons › un donjon › Quêtes). À gauche, quoi faire :
-- à prendre avant d'entrer, déjà dans ton journal, plus tard, rendues. À droite, la quête choisie : qui la donne, où,
-- et sa place sur la carte. Données : Preparation.lua et Instances.lua.
local ADDON, ns = "FORGEVER", FORGEVER_NS -- (module Quêtes : la table partagée de FORGEVER, Data.lua)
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
  { "missed", "Manquées", "Plus possible", GREY, QUEST, true },
  { "gone", "Pas encore dans WoW Forever", "Pas encore dans WoW Forever", GREY, QUEST, true },
  { "never", "Pas pour ce personnage", "Pas pour ce personnage", GREY, QUEST, true },
}
local LEFT, GAP, ROW, HEAD = 430, 14, 44, 30

local function far(d) return ns.DistanceText(d) end -- (PlanMetier.lua)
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
  local r, quests = ns:DungeonPrep(zid), ns:InstanceQuests(zid, true)
  local p, seen = { take = {}, inside = r.inside, log = r.log, later = r.later, hidden = r.hidden, missed = r.missed or {}, gone = r.gone or {}, done = {}, never = {} }, {}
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
      if q.other or q.otherClass then k = "never"
      elseif q.done then k = "done"
      elseif with[q.qid] then k = "later"; x.after = with[q.qid]
      -- (conditions des quêtes pas chargées : l'état donné par la base)
      elseif not ns._QuestLib then k = q.state == "log" and "log" or (q.state == "ok" and "take" or "later") end
      p[k][#p[k] + 1] = x
    end
  end
  return p, r, #quests
end
-- Nom d'une quête (autre que celles du donjon) : celui du jeu, sinon celui de la base
local function questTitle(id)
  local L = ns._QuestLib
  return (L and L.questName(id)) or (ns.QuestTitle and ns.QuestTitle(id)) or ("n° " .. id)
end
-- Manquée : la quête qui l'a remplacée, faite ou prise
local function missedText(x)
  local L = ns._QuestLib
  local inLog = L and L.log.on[x.missedBy]
  return "« " .. questTitle(x.missedBy) .. " » " .. (inLog and "prise à la place" or "faite à la place")
end
-- Métier demandé : « Forge 270 », et où tu en es
local function profText(pr)
  local need = pr.name .. (pr.rank > 0 and (" " .. pr.rank) or "")
  if pr.ok then return need .. " |cff59ff70✓|r" end
  if pr.have then return ns.FrEn("Demande " .. need .. " (tu es à " .. pr.have .. ")", "Needs " .. need .. " (you are at " .. pr.have .. ")") end
  return ns.FrEn("Demande le métier " .. need, "Needs the profession " .. need)
end
-- Nom d'un objet en couleur de sa qualité
local function itemText(id)
  local name, q = itemName(id)
  local c = ns.QTEXT[q or 1] or QCOLOR[1]
  return string.format("|cff%02x%02x%02x%s|r", math.floor(c[1] * 255), math.floor(c[2] * 255), math.floor(c[3] * 255), name)
end
-- Quête qui commence par un objet trouvé sur place : son nom quand on le connaît (BossInfoData.lua)
local function startText(x)
  local e = ns.INST_QUEST_EXTRA and ns.INST_QUEST_EXTRA[x.step or x.qid]
  if e and e.start then return ns.FrEn("Commence avec ", "Starts with ") .. itemText(e.start[1]) end
  return "un objet trouvé sur place la commence"
end
-- Pourquoi pas tout de suite
local function waits(x)
  if x.after then return ns.FrEn("Après « ", "After « ") .. (x.after.stepName or x.after.name) .. " »" end -- (court : la ligne est étroite)
  if x.prof then return profText(x.prof) end
  if type(x.req) == "number" then return "À partir du niveau " .. x.req end
  if not x.why and (x.q.req or 0) > (UnitLevel("player") or 60) then return "À partir du niveau " .. x.q.req end
  return x.why == "level" and "Une quête qui y mène demande un niveau plus haut" or "Une quête qui y mène n'est pas encore possible pour toi"
end
-- Ton journal de quêtes : combien il en a, combien il peut en tenir (nil si le jeu ne le dit pas)
local function logRoom()
  local Q = C_QuestLog
  if not (Q and Q.GetNumQuestLogEntries and Q.GetInfo) then return nil end
  local okN, total = pcall(Q.GetNumQuestLogEntries)
  local n = 0
  for i = 1, (okN and ns.isNum(total)) and total or 0 do
    local ok, info = pcall(Q.GetInfo, i)
    if ok and type(info) == "table" and not info.isHeader and not info.isHidden then n = n + 1 end
  end
  local max
  if Q.GetMaxNumQuestsCanAccept then local ok, v = pcall(Q.GetMaxNumQuestsCanAccept); if ok and ns.isNum(v) and v > 0 then max = v end end
  max = max or (ns.isNum(rawget(_G, "MAX_QUESTS")) and MAX_QUESTS or nil)
  return n, max
end
ns._QuestLogRoom = logRoom
-- Où en est une quête de ton journal : ses objectifs, faits en vert ; first : le premier pas encore fait seulement
local function progress(qid, first)
  local ok, list = false, nil
  if C_QuestLog and C_QuestLog.GetQuestObjectives then ok, list = pcall(C_QuestLog.GetQuestObjectives, qid) end
  if not (ok and type(list) == "table") then return nil end
  local t = {}
  for _, o in ipairs(list) do
    if type(o) == "table" and ns.isStr(o.text) and o.text ~= "" then
      if first and not o.finished then return o.text end
      if not first then t[#t + 1] = (o.finished and "|cff59ff70" or "") .. o.text .. (o.finished and "|r" or "") end
    end
  end
  return not first and #t > 0 and table.concat(t, "  ·  ") or nil
end
local xpUntil = function(level) return ns.QuestXPUntil(level) end
-- Une phrase : quoi faire maintenant pour ce donjon
local function advice(p, r)
  local n = #p.take + #p.inside
  if n > 0 then
    if #p.take == 0 then return "Entre : les quêtes qui restent se prennent dans le donjon." end
    local had, max = logRoom()
    local room = ""
    if had and max then
      local free = max - had
      free = math.max(0, free)
      room = free < n and ns.FrEn(" Ton journal est presque plein : " .. free .. " place" .. (free > 1 and "s" or "") .. " pour " .. n .. " quêtes.",
          " Your quest log is almost full: " .. free .. " free slot" .. (free > 1 and "s" or "") .. " for " .. n .. " quests.")
        or ns.FrEn(" Journal : " .. had .. "/" .. max .. ".", " Quest log: " .. had .. "/" .. max .. ".")
    end
    return (#p.take == 1 and "Avant d'entrer, va chercher cette quête." or "Avant d'entrer, va chercher ces " .. #p.take .. " quêtes, la plus proche d'abord.")
      .. " Clique sur une quête pour la voir sur la carte." .. room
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
  -- Titre « Enlevées de la liste » : tout remettre d'un clic
  r.reset = makeButton(r, "Tout remettre", 110, 22, function() ns:PrepReset(); ns:ShowHub("instances") end)
  r.reset:SetPoint("BOTTOMRIGHT", -34, 3); r.reset.tip = "Remet dans la liste toutes les quêtes que tu en avais enlevées"; r.reset:Hide()
  for _, t in ipairs({ r.name, r.sub }) do t:SetJustifyH("LEFT"); pcall(t.SetWordWrap, t, false) end
  r.x, r.part, r.sel, r.subFull = false, false, false, false
  r:SetScript("OnEnter", function(self)
    if not self.x then return end
    if not self.sel then pcall(self.bg.SetColorTexture, self.bg, rgb(skin().hover)) end
    -- Infobulle : la quête, son niveau, où elle en est et pourquoi (le texte entier, la ligne le coupe), qui la donne
    local x, k = self.x, self.part[1]
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    ns.TrTip(GameTooltip, (k == "take" or k == "inside") and x.stepName or x.name, 1, 0.82, 0)
    local q = x.q or {}
    if (q.level or x.level or 0) > 1 then
      local lv, rq = q.level or x.level, q.req or 0
      GameTooltip:AddLine(rq > 0 and string.format(ns.FrEn("Niveau %d · à partir du niveau %d", "Level %d · from level %d"), lv, rq) or string.format(ns.FrEn("Niveau %d", "Level %d"), lv), 0.8, 0.8, 0.8)
    end
    ns.TrAdd(GameTooltip, self.part[3], rgb(self.part[4]))
    if self.subFull and self.subFull ~= "" then ns.TrAdd(GameTooltip, self.subFull, 1, 1, 1, true) end
    if k == "inside" then ns.TrAdd(GameTooltip, "Elle commence dans le donjon.", 0.8, 0.8, 0.8, true) end
    if k ~= "take" and k ~= "inside" and (x.giver or q.npcName) then
      local z = zoneOf(x)
      GameTooltip:AddLine(ns.FrEn("Donnée par ", "Given by ") .. (x.giver or q.npcName) .. (z and (" (" .. z .. ")") or ""), 0.8, 0.8, 0.8, true)
    end
    if (k == "take" or k == "inside" or k == "later" or k == "hidden") and not x.after then
      ns.TrAdd(GameTooltip, " ")
      ns.TrAdd(GameTooltip, k == "hidden" and "Clic droit : la remettre dans la liste" or "Clic droit : l'enlever de la liste, si tu ne veux pas la faire", 0.75, 0.75, 0.75, true)
    end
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

-- Étapes de la suite (8 au plus, autour de celle-ci) ; rend le bas de la dernière ligne
local CHAIN_MAX, CHAIN_H = 8, 22
local function chainRow(v, i)
  local r = v.chainRows[i]
  if r then return r end
  r = CreateFrame("Frame", nil, v)
  r.name = text(r, "GameFontHighlight", 12); r.name:SetPoint("LEFT", 4, 0); r.name:SetJustifyH("LEFT"); pcall(r.name.SetWordWrap, r.name, false)
  r.map = makeButton(r, "Carte", 64, 20, function()
    local at = r.map.at
    if at then ns.GoTo(at.map, at.x, at.y, at.label, true) end
  end)
  r.map:SetPoint("RIGHT", -70, 0)
  r.log = makeButton(r, "Journal", 64, 20, function()
    local id = r.log.qid
    if not id or ns.Restricted() then return end
    pcall(C_QuestLog.SetSelectedQuest, id)
    pcall(C_Map.OpenWorldMap, r.log.map or nil)
  end)
  r.log:SetPoint("RIGHT", 0, 0)
  r.name:SetPoint("RIGHT", r.map, "LEFT", -6, 0)
  -- Infobulle de l'étape : où elle en est, chez qui la prendre et à qui la rendre (lieux connus de la base)
  r.ch, r.inLog = false, false
  r:EnableMouse(true)
  r:SetScript("OnEnter", function(self)
    local ch = self.ch
    if not ch then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    ns.TrTip(GameTooltip, ch.name, 1, 0.82, 0)
    local state = ch.done and "Rendue" or (self.inLog and "Dans ton journal" or (ch.cur and "L'étape où tu en es" or "Pas encore prise"))
    ns.TrAdd(GameTooltip, state, 0.8, 0.8, 0.8)
    local g = ns.QuestGiverAt and ns.QuestGiverAt(ch.qid)
    if g then GameTooltip:AddLine(ns.FrEn("Prendre chez ", "Take from ") .. g.name .. " (" .. ns.UiMapName(g.map) .. ")", 1, 1, 1, true) end
    local t = ns.QuestTurnIn and ns.QuestTurnIn(ch.qid)
    if t then GameTooltip:AddLine(ns.FrEn("Rendre à ", "Turn in to ") .. (t.name or "?") .. " (" .. ns.UiMapName(t.map) .. ")", 1, 1, 1, true) end
    GameTooltip:Show()
  end)
  r:SetScript("OnLeave", function() GameTooltip:Hide() end)
  v.chainRows[i] = r
  return r
end
local function chainRows(v, q, x, y, w)
  local L = ns._QuestLib
  local first = math.max(1, math.min((q.step or 1) - 3, #q.chain - CHAIN_MAX + 1))
  local n = 0
  for i = first, math.min(#q.chain, first + CHAIN_MAX - 1) do
    local ch = q.chain[i]
    n = n + 1
    local r = chainRow(v, n)
    r:ClearAllPoints(); r:SetPoint("TOPLEFT", v, "TOPLEFT", x, -y - (n - 1) * CHAIN_H); r:SetSize(w, CHAIN_H - 2)
    local inLog = L and L.log.on[ch.qid] or false
    local mark = ch.cur and "|cffffd100► " or (ch.done and "|cff59ff70✓ " or (inLog and "|cffffd100• " or "|cff8a8f98· "))
    r.name:SetText(mark .. i .. ". " .. ch.name .. "|r")
    r.ch, r.inLog = ch, inLog
    -- Carte : là où la rendre (dans ton journal), sinon là où la prendre
    local at
    if not ch.done then
      local back = inLog and ns.QuestTurnIn and ns.QuestTurnIn(ch.qid)
      if back then at = { map = back.map, x = back.x, y = back.y, label = ns.FrEn("Rendre « ", "Turn in \"") .. ch.name .. ns.FrEn(" »", "\"") }
      elseif not inLog then
        local g = ns.QuestGiverAt and ns.QuestGiverAt(ch.qid)
        if g then at = { map = g.map, x = g.x, y = g.y, label = ch.name } end
      end
    end
    r.map.at = at or false
    r.map.tip = inLog and "Pose un repère là où la rendre et ouvre la carte" or "Pose un repère là où la prendre et ouvre la carte"
    r.map:SetShown(at ~= nil); r.map:SetActive(true)
    r.log.qid = inLog and C_QuestLog and C_QuestLog.SetSelectedQuest and ch.qid or false
    r.log.map = at and at.map or false
    r.log.tip = "Choisit cette étape dans ton journal et ouvre la carte"
    r.log:SetShown(r.log.qid ~= false); r.log:SetActive(true)
    r.name:SetTextColor(rgb(ch.cur and accent() or skin().text))
    r:Show()
  end
  for i = n + 1, #v.chainRows do v.chainRows[i]:Hide() end
  return y + n * CHAIN_H
end
-- Équipement que donnent les étapes suivantes de la suite, pas encore rendues : { d, wear, gain, pct, from = nom de l'étape }
local function laterRewards(q, keep)
  local out = {}
  if not (q.chain and q.step and ns.QuestRewardIds and ns.GearEntries) then return out end
  for i = q.step + 1, #q.chain do
    local ch = q.chain[i]
    if not ch.done then
      for _, x in ipairs(keep(ns:GearEntries(ns.QuestRewardIds(ch.qid)))) do x.from = ch.name; out[#out + 1] = x end
    end
  end
  return out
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
  -- (28/12/2026) comme la page d'un boss : l'image du donjon derrière toute la vue, deux panneaux dessus
  local bk = I.back(v, zid, W, H + 20)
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
    r.reset:SetShown(x == nil and e.part[1] == "hidden"); if r.reset:IsShown() then r.reset:SetActive(true) end
    r.bar:SetShown(r.sel)
    if not x then
      r.head:SetText(e.part[2]); r.head:SetTextColor(rgb(skin().text))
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
        sub = join("  ·  ", k == "take" and zoneOf(x) or nil, giver(x) or (k == "inside" and startText(x) or nil) or nil)
      elseif k == "log" then sub = x.ready and "Prête à rendre" or (x.onStep and "À finir d'abord : « " .. (x.stepName or x.name) .. " »" or progress(x.qid, true))
      elseif k == "never" and x.q and x.q.otherClass then sub = ns.QuestClassText(x.q) or ""
      elseif k == "never" and x.q and x.q.other then sub = x.q.fac == "A" and "Alliance seulement" or "Horde seulement"
      elseif k == "missed" then sub = missedText(x)
      elseif k == "gone" then sub = "Pas encore dans le jeu"
      elseif k == "later" then sub = waits(x) end
      if not sub or sub == "" then sub = (x.level or 0) > 1 and "niveau " .. x.level or "" end
      -- Réputation qui manque encore pour la prendre
      local rep = k ~= "done" and k ~= "never" and ns.QuestRepText and ns.QuestRepText(x.q)
      if rep then sub = (sub ~= "" and (sub .. "  ·  ") or "") .. "|cffff8000" .. rep .. "|r" end
      r.sub:SetText(sub); r.sub:SetTextColor(rgb(x.ready and GREEN or s.muted)); r.subFull = sub
      local away = k == "take" and x.at and not x.at.d and prep.here and prep.here.c and x.at.c and prep.here.c ~= x.at.c
      local dist = k == "take" and (x.at and far(x.at.d) or (away and "autre continent")) or nil
      local gain = k ~= "done" and k ~= "never" and k ~= "missed" and k ~= "gone" and reward(x.q) or nil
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
  b.art:Hide(); b.shade:Hide()
  I.edge(b, s.border, 0)
  I.panels(v, bk, { { 0, 0, LEFT }, { RX - 6, 0, W - RX + 6 } }, H + 20)
  b.portrait:SetTexture(sel.ready and DONE or selPart[5]); pcall(b.portrait.SetTexCoord, b.portrait, 0, 1, 0, 1)
  pcall(b.ring.SetVertexColor, b.ring, rgb(selPart[4]))
  local first = sel.stepName and (k == "take" or k == "inside")
  b.name:SetText(first and sel.stepName or sel.name); b.name:SetTextColor(1, 1, 1)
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
  -- Dans ton journal : le bouton mène là où la rendre ; « Journal » l'ouvre dans ton journal de quêtes
  local back = (k == "log" or k == "done") and ns.QuestTurnIn and ns.QuestTurnIn(sel.qid) or nil
  if k == "take" and sel.at then v.go.x = sel
  elseif k == "log" and back then v.go.x = { at = back, name = "Rendre « " .. sel.name .. " »" }
  else v.go.x = false end
  v.go.tip = k == "log" and "Ouvre la carte et pose un repère là où la rendre" or "Ouvre la carte et y pose un repère"
  v.go:SetShown(v.go.x ~= false); v.go:SetActive(true)
  if not v.journal then
    -- Seulement des fonctions du client : la quête choisie dans le journal, puis la carte (avec le journal) ouverte par le
    -- jeu lui-même. Le code de l'interface du jeu (QuestMapFrame_OpenToQuestDetails) n'est pas lancé par l'addon : il
    -- écrirait au nom de FORGEVER dans le journal, et les boutons protégés du journal seraient ensuite bloqués.
    v.journal = makeButton(b, "Journal", 90, 32, function()
      local id = v.journal.qid
      if not id or ns.Restricted() then return end
      pcall(C_QuestLog.SetSelectedQuest, id)
      pcall(C_Map.OpenWorldMap, v.journal.map or nil)
    end)
    v.journal.qid, v.journal.map = false, false
    v.journal.tip = "Choisit cette quête dans ton journal et ouvre la carte"
  end
  v.journal:ClearAllPoints()
  if v.go:IsShown() then v.journal:SetPoint("RIGHT", v.go, "LEFT", -8, 0) else v.journal:SetPoint("RIGHT", b, "RIGHT", -14, 0) end
  v.journal.qid = k == "log" and C_QuestLog and C_QuestLog.SetSelectedQuest and C_Map and C_Map.OpenWorldMap and sel.qid or false
  v.journal.map = back and back.map or false
  v.journal:SetShown(v.journal.qid ~= false); v.journal:SetActive(true)
  if not v.objective then
    v.objective = makeButton(b, "Objectif", 96, 32, function()
      local o = v.objective.spot
      if o then ns.GoTo(o.map, o.x, o.y, v.objective.label, true) end
    end)
    v.objective.spot = false
  end
  -- Dans ton journal, pas encore finie (elle, ou l'étape qui y mène) : là où se fait l'objectif, le plus proche de toi
  local doing = k == "log" and not sel.ready and (sel.onStep and sel.step or sel.qid) or nil
  local spot = doing and ns.QuestObjectiveSpot and ns.QuestObjectiveSpot(doing)
  v.objective.spot, v.objective.label = spot or false, sel.onStep and (sel.stepName or sel.name) or sel.name
  v.objective.tip = spot and spot.text and ("Pose un repère sur l'objectif le plus proche : " .. spot.text) or "Pose un repère sur l'objectif le plus proche et ouvre la carte"
  v.objective:ClearAllPoints()
  if v.journal:IsShown() then v.objective:SetPoint("RIGHT", v.journal, "LEFT", -8, 0)
  elseif v.go:IsShown() then v.objective:SetPoint("RIGHT", v.go, "LEFT", -8, 0)
  else v.objective:SetPoint("RIGHT", b, "RIGHT", -14, 0) end
  v.objective:SetShown(spot ~= nil and spot ~= false); v.objective:SetActive(true)
  -- À prendre : cibler le donneur quand tu es près de lui (il se cache parfois dans la foule d'une capitale)
  local tb = I.target(v)
  tb:ClearAllPoints()
  if v.go:IsShown() then tb:SetPoint("RIGHT", v.go, "LEFT", -8, 0) else tb:SetPoint("RIGHT", b, "RIGHT", -14, 0) end
  tb.who = (k == "take" or k == "inside") and sel.at and ns.QuestGiverClientName and ns.QuestGiverClientName(sel.at.who) or false
  tb.tip = I.markTip("giver")
  tb:SetShown(tb.who ~= false and tb.who ~= nil); tb:SetActive(true)
  local mp = I.mark(v)
  mp:ClearAllPoints(); mp:SetPoint("RIGHT", tb, "LEFT", -6, 0)
  mp:SetShown(tb:IsShown()); mp:SetActive(true)
  b:Show()

  local lines = {}
  local function line(name, t) if t and t ~= "" then lines[#lines + 1] = "|cff9a9a9a" .. name .. "|r  " .. t end end
  if k == "take" then
    local d = sel.at and far(sel.at.d)
    line("Où la prendre", join("  ·  ", giver(sel), zoneOf(sel), d or nil, not sel.at and "pas de repère connu sur la carte" or nil))
  elseif k == "inside" then line("Où la prendre", join(", ", "dans le donjon", giver(sel) or startText(sel)))
  elseif k == "log" then
    if sel.onStep then line("D'abord", "finis « " .. (sel.stepName or sel.name) .. " », elle est dans ton journal") end
  elseif k == "later" then line("Quand", waits(sel))
  elseif k == "missed" then line("Plus possible", missedText(sel))
  elseif k == "gone" then line("Pas encore", "cette quête n'est pas encore dans WoW Forever") end
  if first then
    line("Pourquoi", "elle ouvre « " .. sel.name .. " », la quête du donjon" .. (sel.left > 2 and " (" .. sel.left .. " quêtes à la suite)" or ""))
  end
  if sel.also then line("Ouvre aussi", table.concat(sel.also, ", ")) end
  if k ~= "take" and k ~= "inside" and q.npcName then
    line("Donnée par", q.npcName .. (q.npcZone and ns.ZoneName and ns.ZoneName(q.npcZone) and "  (" .. ns.ZoneName(q.npcZone) .. ")" or ""))
  end
  if q.fac then line("Camp", q.fac == "A" and "Alliance seulement" or "Horde seulement") end
  local extra = ns.INST_QUEST_EXTRA and ns.INST_QUEST_EXTRA[q.qid]
  local prof = ns.QuestProfNeed and ns.QuestProfNeed(q.qid)
  if prof then line("Métier", profText(prof)) end
  if extra and extra.start then
    local where = ns.LANG == "en" and extra.start[3] or extra.start[2]
    line("Commence avec", join("  ·  ", itemText(extra.start[1]), where ~= "" and where or nil))
  end
  if extra and extra.also then
    local t = {}
    for _, id in ipairs(extra.also) do t[#t + 1] = itemText(id) end
    line("Tu reçois aussi", table.concat(t, ", "))
  end
  local turnIn = ns.QuestTurnIn and ns.QuestTurnIn(q.qid)
  if turnIn and k ~= "done" then
    local where = ns.UiMapName and ns.UiMapName(turnIn.map)
    line("Où la rendre", join("  ·  ", turnIn.name, where))
  end
  if k == "log" and not sel.ready then line("Où tu en es", progress(q.qid)) end
  local value = ns.QuestValue and ns.QuestValueText and ns.QuestValueText(ns.QuestValue(q.qid, (q.level or 0) > 0 and q.level or nil))
  local upTo = xpUntil(q.level)
  if value or upTo then
    line("Rapporte", join("  ·  ", value, upTo and upTo < 60 and upTo >= (q.req or 1) and ("de l'expérience jusqu'au niveau " .. upTo) or nil))
  end
  ns.FullQuestChain(q)
  if k ~= "done" and k ~= "log" then
    local t = {}
    for _, id in ipairs(ns.QuestLeads(q.qid)) do t[#t + 1] = "« " .. (ns._QuestLib.questName(id) or "?") .. " »" end
    if #t > 0 then line("Peut commencer par", table.concat(t, ", ")) end
  end
  if q.chain and q.step then line("Suite de quêtes", string.format("étape %d sur %d", q.step, #q.chain)) end
  if ns.isStr(q.obj) then line(first and "Objectif dans le donjon" or "Objectif", q.obj) end
  local note = ns.INST_NOTES and ns.INST_NOTES[q.qid]
  if note then line("À savoir", ns.LANG == "en" and note[2] or note[1]) end
  if q.chain and q.step and q.chain[q.step + 1] then line("Ensuite", "« " .. q.chain[q.step + 1].name .. " »") end
  v.qinfo:ClearAllPoints(); v.qinfo:SetPoint("TOPLEFT", v, "TOPLEFT", RX + 4, -96); v.qinfo:SetWidth(W - RX - 8)
  v.qinfo:SetText(table.concat(lines, "\n")); v.qinfo:SetTextColor(rgb(s.text)); v.qinfo:Show()
  local th = v.qinfo:GetStringHeight(); th = (ns.isNum(th) and th > 0) and th or (#lines * 18)
  local items, y0 = keep(q.items or {}), 96 + th + 18
  -- Chaque étape de la suite : son état, « Carte » (où la prendre, ou où la rendre si elle est dans ton journal) et
  -- « Journal » (si elle y est)
  if q.chain and q.step then y0 = chainRows(v, q, RX + 4, y0 - 8, W - RX - 8) + 10 end
  v.rewardHead = v.rewardHead or text(v, "GameFontNormal", 13, "bold")
  v.rewardHead:ClearAllPoints(); v.rewardHead:SetPoint("TOPLEFT", v, "TOPLEFT", RX + 4, -y0); v.rewardHead:SetTextColor(rgb(s.text))
  v.rewardHead:SetText(#items > 0 and (#items > 1 and "Récompenses" or "Récompense") or "|cff9a9a9aPas d'équipement en récompense|r"); v.rewardHead:Show()
  y0 = y0 + 24
  local gap, ch = 8, 50
  local cw = math.floor((W - RX - gap) / 2)
  local nOwn = math.min(#items, math.max(1, math.floor((H - y0 + gap) / (ch + gap))) * 2)
  for i = 1, nOwn do
    local cell = I.cell(v, i)
    cell:ClearAllPoints(); cell:SetSize(cw, ch)
    cell:SetPoint("TOPLEFT", v, "TOPLEFT", RX + ((i - 1) % 2) * (cw + gap), -y0 - math.floor((i - 1) / 2) * (ch + gap))
    I.fill(cell, items[i])
  end
  -- Plus loin dans la suite : ce que donnent les étapes suivantes (pas encore rendues), s'il reste de la place
  local later = laterRewards(q, keep)
  y0 = y0 + math.ceil(nOwn / 2) * (ch + gap) + 6
  v.nextHead = v.nextHead or text(v, "GameFontNormal", 13, "bold")
  local room = math.floor((H - y0 - 24 + gap) / (ch + gap)) * 2
  if #later > 0 and room > 0 then
    v.nextHead:ClearAllPoints(); v.nextHead:SetPoint("TOPLEFT", v, "TOPLEFT", RX + 4, -y0); v.nextHead:SetTextColor(rgb(s.text))
    v.nextHead:SetText("Plus loin dans la suite"); v.nextHead:Show()
    y0 = y0 + 24
    for j = 1, math.min(#later, room) do
      local i = nOwn + j
      local cell = I.cell(v, i)
      cell:ClearAllPoints(); cell:SetSize(cw, ch)
      cell:SetPoint("TOPLEFT", v, "TOPLEFT", RX + ((j - 1) % 2) * (cw + gap), -y0 - math.floor((j - 1) / 2) * (ch + gap))
      I.fill(cell, later[j])
      -- (l'étape seule : avec l'emplacement et l'iLvl, déjà dans l'infobulle de l'objet, le texte était coupé)
      ns.SetShownText(cell.sub, ns.Tr("« " .. later[j].from .. " »"))
    end
  else v.nextHead:Hide() end
  v:Show()
  return advice(p, prep)
end
end)
