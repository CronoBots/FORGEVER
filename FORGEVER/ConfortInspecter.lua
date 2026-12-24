local ADDON, ns = ...

-- Inspection d'un joueur (23/12/2026, « Oui go professionnel et qualité ») : quand tu inspectes quelqu'un, une petite fenêtre
-- posée contre celle du jeu dit à quel point son équipement est proche du meilleur pour sa spé, pièce par pièce.
-- La spé vient de ses talents quand le jeu les donne (l'arbre où il a le plus de points) ; sinon c'est celle que son
-- équipement sert le mieux, et la fenêtre le dit. Le classement est celui de la liste que tu suis (avant raid, raid, JcJ).
-- Lecture seule : l'addon ne demande aucune inspection lui-même, il lit celle que tu ouvres.

ns.ConfortDefine("equip", "Inspection", {
  { key = "inspectGear", label = "L'équipement d'un joueur inspecté", desc = "Quand tu inspectes un joueur : à quel point son équipement est proche du meilleur pour sa spé, pièce par pièce, à côté de la fenêtre du jeu.", def = false },
})

local ORDER = { 1, 2, 3, 15, 5, 9, 10, 6, 7, 8, 11, 12, 13, 14, 16, 17, 18 }
local NEEDED = { [1] = true, [2] = true, [3] = true, [15] = true, [5] = true, [9] = true, [10] = true, [6] = true, [7] = true, [8] = true,
  [11] = true, [12] = true, [13] = true, [14] = true, [16] = true }
local PAIRS = { [11] = 12, [13] = 14 }
local function slotName(s)
  local fr = { "Tête", "Cou", "Épaules", nil, "Torse", "Taille", "Jambes", "Pieds", "Poignets", "Mains", "Anneau", "Anneau", "Bijou", "Bijou",
    "Dos", "Main droite", "Main gauche", "Distance" }
  local en = { "Head", "Neck", "Shoulders", nil, "Chest", "Waist", "Legs", "Feet", "Wrists", "Hands", "Ring", "Ring", "Trinket", "Trinket",
    "Back", "Main hand", "Off hand", "Ranged" }
  return ns.FrEn(fr[s], en[s]) or ""
end
local function secret(v) return issecretvalue ~= nil and issecretvalue(v) == true end
local function call(fn, ...)
  if not fn then return nil end
  local ok, a, b = pcall(fn, ...)
  if ok and not secret(a) then return a, b end
end

-- Bilan d'un équipement pour une spé. links[emplacement] = lien.
-- Renvoie { key, pct (0-100), rows = { { slot, link, pct, rank, total, best } … }, pending } ; pending : une pièce que le jeu
-- n'a pas encore chargée (à relire). Anneaux et bijoux : le meilleur des deux se compare au 1er, l'autre au 2e.
function ns.InspectReport(links, key)
  local tops = {}
  for _, g in ipairs(ns:SlotTop(2, key)) do tops[g.key] = g.items end
  local score, pending = {}, false
  for _, s in ipairs(ORDER) do
    if links[s] then
      score[s] = ns:RankScore(links[s], key)
      if score[s] == nil then pending = true end
    end
  end
  local second = {} -- (la moins bonne des deux pièces d'une paire)
  for a, b in pairs(PAIRS) do
    if score[a] and score[b] then second[score[a] < score[b] and a or b] = true end
  end
  local rows, sum, n = {}, 0, 0
  for _, s in ipairs(ORDER) do
    local link = links[s]
    local row = { slot = s, link = link }
    if link then
      local list = tops[ns:RankGroupKey(link) or ""]
      local ref = list and ((second[s] and list[2]) or list[1])
      if score[s] and ref and ref.score > 0 then
        row.pct = math.max(0, math.min(100, math.floor(score[s] / ref.score * 100 + 0.5)))
        row.best = list[1].id
        local ok, rank, total = pcall(ns.SlotRank, ns, link, key)
        if ok and ns.isNum(rank) then row.rank, row.total = rank, total end
        if row.pct >= 100 and second[s] ~= true then row.rank = row.rank or 1 end
        sum, n = sum + row.pct, n + 1
      end
    elseif NEEDED[s] then
      row.pct = 0
      sum, n = sum, n + 1
    end
    if link or NEEDED[s] then rows[#rows + 1] = row end
  end
  return { key = key, pct = n > 0 and math.floor(sum / n) or 0, rows = rows, pending = pending }
end

-- La spé que cet équipement sert le mieux, parmi celles de la classe
function ns.InspectGuessKey(links, class)
  local best, bestPct
  for _, key in ipairs(ns.PROFILE_ORDER or {}) do
    local p = ns.PROFILES[key]
    if p and p.class == class then
      local ok, r = pcall(ns.InspectReport, links, key)
      if ok and r and (not bestPct or r.pct > bestPct) then best, bestPct = key, r.pct end
    end
  end
  return best
end

-- Les talents du joueur inspecté : l'arbre où il a le plus de points (1 à 3) et la répartition « 31/20/0 », ou nil quand
-- le jeu ne les donne pas. Trois arbres côte à côte, séparés par les deux plus grands écarts (comme Talents.lua).
function ns.InspectTalentTab(unit)
  local T = C_Traits
  if not (T and T.GetTreeNodes and T.GetNodeInfo) then return nil end
  if T.HasValidInspectData and call(T.HasValidInspectData) ~= true then return nil end
  local cfg = Constants and Constants.TraitConsts and Constants.TraitConsts.INSPECT_TRAIT_CONFIG_ID or -1
  local ci = T.GetConfigInfo and call(T.GetConfigInfo, cfg)
  local trees = type(ci) == "table" and type(ci.treeIDs) == "table" and #ci.treeIDs > 0 and ci.treeIDs or nil
  if not trees and C_SpecializationInfo and C_ClassTalents then
    local spec = call(C_SpecializationInfo.GetInspectSpecialization, unit)
    local tid = ns.isNum(spec) and spec > 0 and call(C_ClassTalents.GetTraitTreeForSpec, spec)
    if ns.isNum(tid) then trees = { tid } end
  end
  if not trees then return nil end
  local nodes = {}
  for _, tid in ipairs(trees) do
    for _, id in ipairs(call(T.GetTreeNodes, tid) or {}) do
      local ni = call(T.GetNodeInfo, cfg, id)
      if type(ni) == "table" and ns.isNum(ni.posX) and ni.ID ~= 0 and ni.isVisible ~= false then
        local r = ni.activeRank or ni.currentRank
        nodes[#nodes + 1] = { x = ni.posX, rank = ns.isNum(r) and r or 0 }
      end
    end
  end
  if #nodes < 3 then return nil end
  table.sort(nodes, function(a, b) return a.x < b.x end)
  -- Position aberrante des données de Forever (un zéro de trop : 102800 au lieu de 10280), ramenée comme dans
  -- Talents.lua : sinon elle crée un faux arbre et la répartition, donc la spé jugée, est fausse (24/12/2026)
  local med = nodes[math.ceil(#nodes / 2)].x
  for _, nd in ipairs(nodes) do
    local guard = 0
    while med > 0 and nd.x > med * 4 and guard < 3 do nd.x = nd.x / 10; guard = guard + 1 end
  end
  table.sort(nodes, function(a, b) return a.x < b.x end)
  local gaps = {}
  for i = 2, #nodes do
    local dx = nodes[i].x - nodes[i - 1].x
    if dx > 0 then gaps[#gaps + 1] = { i = i, dx = dx } end
  end
  table.sort(gaps, function(a, b) return a.dx > b.dx end)
  if #gaps < 2 then return nil end
  local cut = { [gaps[1].i] = true, [gaps[2].i] = true }
  local pts, tab = { 0, 0, 0 }, 1
  for i, nd in ipairs(nodes) do
    if cut[i] then tab = tab + 1 end
    pts[tab] = pts[tab] + nd.rank
  end
  local bestTab, bestPts = nil, 0
  for i = 1, 3 do if pts[i] > bestPts then bestTab, bestPts = i, pts[i] end end
  if not bestTab then return nil end
  return bestTab, table.concat(pts, "/")
end

-- Les talents du joueur inspecté, rangés comme un plan de talents (24/12/2026) : gardés le temps de la session pour la
-- page Talents (« Reprendre les talents de… »). Rien n'est gardé quand le jeu ne les donne pas ou qu'aucun point n'est lu.
local lastSeen
function ns.InspectedTalents() return lastSeen end
function ns.InspectTalentsKeep(unit, class, name)
  local T = C_Traits
  if not (T and ns.TraitTrees and ns.TalentRanksByCode and ns.isStr(class) and ns.isStr(name)) then return nil end
  if T.HasValidInspectData and call(T.HasValidInspectData) ~= true then return nil end
  local cfg = Constants and Constants.TraitConsts and Constants.TraitConsts.INSPECT_TRAIT_CONFIG_ID or -1
  local ids
  if C_SpecializationInfo and C_ClassTalents then
    local spec = call(C_SpecializationInfo.GetInspectSpecialization, unit)
    local tid = ns.isNum(spec) and spec > 0 and call(C_ClassTalents.GetTraitTreeForSpec, spec)
    if ns.isNum(tid) then ids = { tid } end
  end
  local ok, client = pcall(ns.TraitTrees, ns, cfg, ids)
  local ranks = ok and ns.TalentRanksByCode(class, client) or nil
  if type(ranks) ~= "table" or next(ranks) == nil then return nil end
  lastSeen = { token = class, name = name, ranks = ranks }
  return lastSeen
end

-- Ce que porte le joueur inspecté. Renvoie links, et true si une pièce n'est pas encore lisible.
local function wornBy(unit)
  local links, pending = {}, false
  for _, s in ipairs(ORDER) do
    local l = call(GetInventoryItemLink, unit, s)
    if ns.isStr(l) and l ~= "" then links[s] = l
    elseif ns.isNum(call(GetInventoryItemID, unit, s)) then pending = true end
  end
  return links, pending
end

-- Tout ce que la fenêtre montre, pour un joueur : nil s'il n'y a rien à dire
function ns.InspectSummary(unit)
  if not (call(UnitExists, unit) and call(UnitIsPlayer, unit)) then return nil end
  local _, class = UnitClass(unit)
  if secret(class) or not (ns.isStr(class) and ns.CLASSES[class]) then return nil end
  local links, pending = wornBy(unit)
  if next(links) == nil then return nil, pending end
  local key, split, guessed
  local tab, pts = ns.InspectTalentTab(unit)
  if tab and ns.CLASSES[class].tabs[tab] then key, split = ns.CLASSES[class].tabs[tab], pts end
  if not key then key, guessed = ns.InspectGuessKey(links, class), true end
  if not key then return nil, pending end
  local r = ns.InspectReport(links, key)
  r.pending = r.pending or pending
  r.class, r.split, r.guessed = class, split, guessed
  r.name = call(UnitName, unit)
  if split and ns.isStr(r.name) then pcall(ns.InspectTalentsKeep, unit, class, r.name) end
  r.level = call(UnitLevel, unit)
  r.gs = ns.GearScoreOn() and ns.GearScoreOf(links, class) or nil
  return r, r.pending
end

---------------------------------------------------------------------------
-- La fenêtre, contre celle du jeu
---------------------------------------------------------------------------
local W, ROW, TOP = 300, 17, 74
local panel, tries = nil, 0
local function tone(pct) return pct >= 95 and "ffd100" or pct >= 75 and "40e060" or pct >= 50 and "ffffff" or "ff6b61" end
local function rowTip(self)
  local r = self.row
  if not (r and GameTooltip) then return end
  GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
  local shown = false
  if r.link then shown = pcall(GameTooltip.SetHyperlink, GameTooltip, r.link) end
  if not shown then GameTooltip:SetText(slotName(r.slot)) end
  if r.best and r.pct and r.pct < 100 then
    local name = ns.KeptItemName and ns.KeptItemName(r.best)
    if ns.isStr(name) then
      GameTooltip:AddLine(" ")
      GameTooltip:AddLine(ns.FrEn("Le meilleur ici : ", "Best here: ") .. name, 1, 0.82, 0)
    end
  end
  GameTooltip:Show()
end
local function build()
  local f = CreateFrame("Frame", "FORGEVERInspect", UIParent, "TooltipBackdropTemplate")
  if ns.Theme and ns.Theme.panel then ns.Theme.panel(f) end
  f:SetSize(W, 200); f:SetFrameStrata("HIGH"); f:EnableMouse(true)
  local function fs(font) return f:CreateFontString(nil, "OVERLAY", font) end
  f.title = fs("GameFontNormalLarge"); f.title:SetPoint("TOPLEFT", 12, -10); f.title:SetWidth(W - 24); f.title:SetJustifyH("LEFT")
  f.sub = fs("GameFontHighlightSmall"); f.sub:SetPoint("TOPLEFT", 12, -30); f.sub:SetWidth(W - 24); f.sub:SetJustifyH("LEFT")
  f.total = fs("GameFontNormal"); f.total:SetPoint("TOPLEFT", 12, -48); f.total:SetWidth(W - 24); f.total:SetJustifyH("LEFT")
  f.note = fs("GameFontDisableSmall"); f.note:SetWidth(W - 24); f.note:SetJustifyH("LEFT")
  f.rows = {}
  for i = 1, #ORDER do
    local b = CreateFrame("Button", nil, f)
    b:SetSize(W - 20, ROW); b:SetPoint("TOPLEFT", 10, -TOP - (i - 1) * ROW)
    b.left = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"); b.left:SetPoint("LEFT", 2, 0); b.left:SetWidth(W - 90); b.left:SetJustifyH("LEFT")
    if b.left.SetWordWrap then b.left:SetWordWrap(false) end
    b.right = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"); b.right:SetPoint("RIGHT", -2, 0); b.right:SetJustifyH("RIGHT")
    b:SetScript("OnEnter", rowTip)
    b:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    f.rows[i] = b
  end
  f:Hide()
  return f
end
local function rankText(r)
  if not r.link then return "|cff808080" .. ns.FrEn("vide", "empty") .. "|r" end
  if not r.pct then return "|cff808080–|r" end
  local c = tone(r.pct)
  if r.rank == 1 and r.pct >= 100 then return "|cff" .. c .. ns.FrEn("le meilleur", "the best") .. "|r" end
  return "|cff" .. c .. r.pct .. " %|r"
end
local function paint(r)
  panel = panel or build()
  local f = panel
  local name = ns.isStr(r.name) and r.name or ""
  f.title:SetText("|cff" .. (ns.ClassHex and ns.ClassHex(r.class) or "ffffff") .. name .. "|r")
  local spec = ns.SpecShortName(r.key)
  if r.split then spec = spec .. "  " .. r.split
  elseif r.guessed then spec = spec .. ns.FrEn("  (d'après son équipement)", "  (from their gear)") end
  f.sub:SetText(spec)
  local total = ns.FrEn("Proche du meilleur : ", "Close to the best: ") .. "|cff" .. tone(r.pct) .. r.pct .. " %|r"
  if r.gs then total = total .. "    " .. ns.GearScoreText(r.gs) end
  f.total:SetText(total)
  for i, b in ipairs(f.rows) do
    local row = r.rows[i]
    b.row = row
    if row then
      b.left:SetText("|cffa0a0a0" .. slotName(row.slot) .. "|r  " .. (row.link or ""))
      b.right:SetText(rankText(row))
      b:Show()
    else b:Hide() end
  end
  local mode = ns.GearModeName and ns.GearModeName(ns:BisMode()) or ""
  local note = ns.FrEn("Comparé à ta liste suivie : ", "Compared with the list you follow: ") .. tostring(mode)
  if ns.isNum(r.level) and r.level < 60 then note = note .. ns.FrEn(" · listes faites pour le niveau 60", " · lists made for level 60") end
  f.note:ClearAllPoints(); f.note:SetPoint("TOPLEFT", 12, -TOP - #r.rows * ROW - 6)
  f.note:SetText(note)
  f:SetHeight(TOP + #r.rows * ROW + 30)
  local host = _G.InspectFrame
  f:ClearAllPoints()
  if host then f:SetParent(host); f:SetPoint("TOPLEFT", host, "TOPRIGHT", 2, -14) else f:SetPoint("CENTER", UIParent, "CENTER", 260, 40) end
  f:Show()
end

-- La fenêtre du jeu se charge à la première inspection : accrochée dès qu'elle existe, pour suivre son ouverture
local hooked = false
local refresh
local function hook()
  local host = _G.InspectFrame
  if hooked or not (host and host.HookScript) then return end
  hooked = true
  host:HookScript("OnShow", function() if ns:ConfortOn("inspectGear") then refresh() end end)
end
local function unitShown()
  local host = _G.InspectFrame
  if not (host and host.IsShown and host:IsShown()) then return nil end
  local u = host.unit
  return ns.isStr(u) and u or "target"
end
refresh = function()
  hook()
  if not ns:ConfortOn("inspectGear") then if panel then panel:Hide() end return end
  local unit = unitShown()
  if not unit then if panel then panel:Hide() end return end
  local ok, r, pending = pcall(ns.InspectSummary, unit)
  if ok and r then paint(r) elseif panel and not (ok and pending) then panel:Hide() end
  -- Pièces pas encore chargées par le jeu : relues un peu plus tard, quelques fois seulement
  if ok and pending and tries < 6 and C_Timer and C_Timer.After then
    tries = tries + 1
    C_Timer.After(0.5, function() if unitShown() then refresh() end end)
  end
end
ns._InspectRefresh = refresh

ns.ConfortEvent("inspectGear", { "INSPECT_READY", "PLAYER_TARGET_CHANGED" }, function(event)
  if event == "INSPECT_READY" then
    tries = 0; refresh()
    -- Le jeu n'ouvre parfois sa fenêtre qu'après ce signal : un second regard juste après
    if not unitShown() and C_Timer and C_Timer.After then C_Timer.After(0.2, function() if unitShown() then refresh() end end) end
  elseif panel and not unitShown() then panel:Hide() end
end)
ns.ConfortWhen("inspectGear", function(on) if not on and panel then panel:Hide() elseif on then tries = 0; refresh() end end)
