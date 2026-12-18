local ADDON, ns = "FORGEVER", FORGEVER_NS -- (module Quêtes : la table partagée de FORGEVER, Data.lua)

-- Bouton de cible (18/12/2026, demandé : « un bouton qui affiche la cible de ma quête et sa chance de drop ; un clic
-- sélectionne la créature ») : pour les objectifs pas finis des quêtes de ton journal, le monstre à tuer ou celui qui porte
-- l'objet demandé (ConfortQuetesData.lua, chances : ConfortButinQuetesData.lua, QuestieDB). Bouton sécurisé du jeu : un
-- clic de ta part lance « /targetexact nom », comme une macro que tu aurais écrite ; l'addon ne cible jamais seul.
-- Changé seulement hors combat (règle du jeu) ; pendant un combat il garde sa cible.

local function str(v) return type(v) == "string" and v ~= "" and v or nil end
local function num(v) return type(v) == "number" and v or nil end
local function ask(fn, ...) if type(fn) ~= "function" then return nil end local ok, a = pcall(fn, ...); if ok then return a end end
local function secret(v) return issecretvalue and v ~= nil and issecretvalue(v) end

local MAX_PER_ITEM = 30 -- porteurs lus au plus pour un objet
local KILL_ICON = "Interface\\Icons\\INV_Sword_04"

-- Nom du monstre dans un objectif « à tuer » : « Sanglier tacheté tué : 3/8 », « Mottled Boar slain: 3/8 » ; nil si la
-- phrase dit autre chose (aider, défendre…) : on ne cible que ce qu'on est sûr de nommer
local function killName(text)
  text = str(text)
  if not text then return nil end
  text = text:gsub("%s*:%s*%d+%s*/%s*%d+%s*$", ""):gsub("^%d+%s*/%s*%d+%s+", "")
  local name, word = text:match("^(.-)%s+(%S+)$")
  if not name or name == "" then return nil end
  local w = word:lower()
  if w:sub(1, 4) == "tué" or w == "slain" or w == "killed" then return name end
  return nil
end
ns._QuestKillName = killName -- (tests)

-- Nom d'un PNJ dans la langue du jeu : connu, sinon demandé au client (il répond parfois après coup)
local asked = {}
local function npcName(id)
  local n = ns.NpcClientName and ns.NpcClientName(id)
  if n then return n end
  if asked[id] ~= nil then return asked[id] or nil end
  n = ns._ClientNpcName and ns._ClientNpcName(id)
  asked[id] = n or false
  if not n then C_Timer.After(3, function() if asked[id] == false then asked[id] = nil end end) end
  return n
end

-- Où tu es sur la carte, et la place la plus proche d'un objectif (pour ranger : le plus proche d'abord)
local function here()
  local m = num(ask(C_Map and C_Map.GetBestMapForUnit, "player"))
  local p = m and ask(C_Map.GetPlayerMapPosition, m, "player")
  if type(p) ~= "table" then return m end
  local x, y
  if p.GetXY then x, y = p:GetXY() else x, y = p.x, p.y end
  if num(x) and num(y) and not secret(x) then return m, x * 100, y * 100 end
  return m
end
local function nearest(spots, quest, key, x, y)
  local best
  for _, p in ipairs(x and spots and spots[quest] and spots[quest][key] or {}) do
    local d = (p.x - x) ^ 2 + (p.y - y) ^ 2
    if not best or d < best then best = d end
  end
  return best
end

-- Monstres proches : ceux dont une barre de nom est à l'écran (vivants)
local function seen()
  local out = {}
  for _, plate in ipairs(ask(C_NamePlate and C_NamePlate.GetNamePlates) or {}) do
    local unit = plate.namePlateUnitToken or plate.unitToken
    local n = unit and UnitName(unit)
    if str(n) and not secret(n) and not (UnitIsDead and UnitIsDead(unit)) then out[n] = true end
  end
  return out
end

-- Les cibles possibles, la meilleure d'abord : { name, npc, quest, title, item, chance, progress, kill }
function ns.QuestTargets()
  local Q, out = C_QuestLog, {}
  if not (Q and Q.GetNumQuestLogEntries and Q.GetInfo and Q.GetQuestObjectives) then return out end
  local map, x, y = here()
  local spots = map and ns._QuestSpots and ns._QuestSpots(map)
  local near = seen()
  local super = num(ask(C_SuperTrack and C_SuperTrack.GetSuperTrackedQuestID))
  local drops, chance = ns.CONFORT_QUEST_DROPS or {}, ns._QuestDropChance
  for i = 1, num(ask(Q.GetNumQuestLogEntries)) or 0 do
    local info = ask(Q.GetInfo, i)
    local q = type(info) == "table" and not info.isHeader and num(info.questID)
    if q and not (Q.IsComplete and ask(Q.IsComplete, q)) then
      local title = str(info.title) or ("#" .. q)
      local rank = { m = 0, i = 0 }
      for _, o in ipairs(ask(Q.GetQuestObjectives, q) or {}) do
        local text = type(o) == "table" and str(o.text)
        local progress = text and ((num(o.numFulfilled) or 0) .. "/" .. (num(o.numRequired) or 0))
        if text and o.type == "monster" then
          rank.m = rank.m + 1
          local name = not o.finished and killName(text)
          if name then
            out[#out + 1] = { name = name, quest = q, title = title, progress = progress, kill = true,
              far = nearest(spots, q, "m" .. rank.m, x, y) }
          end
        elseif text and o.type == "item" then
          rank.i = rank.i + 1
          if not o.finished then
            -- Les porteurs de l'objet demandé par cet objectif, les plus généreux d'abord
            for item, list in (drops[q] or ""):gmatch("(%d+):([%d,%-]+)") do
              item = tonumber(item)
              local iname = str(ask(C_Item and C_Item.GetItemNameByID, item))
              if not iname or text:find(iname, 1, true) then
                local mobs, best, n = {}, 0, 0
                for a, b in (list .. ","):gmatch("(%d+)%-?(%d*),") do
                  a, b = tonumber(a), tonumber(b) or tonumber(a)
                  for npc = a, math.min(b, a + MAX_PER_ITEM) do
                    n = n + 1
                    if n > MAX_PER_ITEM then break end
                    local p = chance and chance(item, npc)
                    mobs[#mobs + 1] = { npc = npc, chance = p }
                    best = math.max(best, p or 0)
                  end
                end
                local far = nearest(spots, q, "i" .. rank.i, x, y)
                for _, m in ipairs(mobs) do
                  -- (ceux qui le donnent trois fois moins souvent que le meilleur sont laissés de côté)
                  local name = not (m.chance and m.chance < best / 3) and npcName(m.npc)
                  if name then
                    out[#out + 1] = { name = name, npc = m.npc, quest = q, title = title, item = item, iname = iname,
                      chance = m.chance, progress = progress, far = far }
                  end
                end
              end
            end
          end
        end
      end
    end
  end
  -- Un monstre en vue d'abord, puis la quête suivie à l'écran, puis le plus proche, puis la meilleure chance
  for _, t in ipairs(out) do t.near = near[t.name] or false; t.super = t.quest == super end
  table.sort(out, function(a, b)
    if a.near ~= b.near then return a.near end
    if a.super ~= b.super then return a.super end
    if (a.far ~= nil) ~= (b.far ~= nil) then return a.far ~= nil end
    if a.far and b.far and a.far ~= b.far then return a.far < b.far end
    if (a.chance or 0) ~= (b.chance or 0) then return (a.chance or 0) > (b.chance or 0) end
    return a.name < b.name
  end)
  -- Un même monstre une seule fois
  local seenName, list = {}, {}
  for _, t in ipairs(out) do if not seenName[t.name] then seenName[t.name] = true; list[#list + 1] = t end end
  return list
end

---------------------------------------------------------------------------
-- Le bouton
---------------------------------------------------------------------------
local button, list, pick = nil, {}, 1
local nextOne -- (plus bas)
local manual = nil -- monstre choisi au clic droit : gardé tant qu'il reste à faire
local function calm() return not (InCombatLockdown and InCombatLockdown()) end
local function detail(t)
  if not t then return "" end
  if t.kill then return ns.Tr("À tuer") .. " · " .. t.progress end
  local s = (t.iname or ns.Tr("Objet de quête")) .. " " .. t.progress
  if t.chance and ns._QuestChanceText then s = s .. " · " .. ns._QuestChanceText(t.chance) end
  return s
end
local function place()
  local p = ns.db.confortPos and ns.db.confortPos.cibleQuete
  button:ClearAllPoints()
  if type(p) == "table" and p[1] then button:SetPoint(p[1], UIParent, p[2] or p[1], p[3] or 0, p[4] or 0)
  else button:SetPoint("CENTER", UIParent, "CENTER", 260, -120) end
end
local function tip(self)
  local t = list[pick]
  if not t then return end
  GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
  GameTooltip:AddLine(t.name, 1, 0.82, 0)
  GameTooltip:AddLine(t.title, 1, 1, 1, true)
  GameTooltip:AddLine(detail(t), 0.85, 0.85, 0.85, true)
  -- Les suivants (clic droit)
  local shown = 0
  for i = 1, #list do
    local k = (pick + i - 1) % #list + 1
    if k ~= pick and shown < 6 then
      shown = shown + 1
      if shown == 1 then GameTooltip:AddLine(" ") ; GameTooltip:AddLine(ns.Tr("Ensuite"), 1, 0.82, 0) end
      GameTooltip:AddDoubleLine(list[k].name, detail(list[k]), 1, 1, 1, 0.7, 0.72, 0.78)
    end
  end
  ns.TrAdd(GameTooltip, "Clic : cibler. Clic droit : le suivant. Glisser : déplacer.", 0.7, 0.72, 0.78)
  GameTooltip:Show()
end
local function build()
  local b = CreateFrame("Button", "FORGEVERCibleQuete", UIParent, "SecureActionButtonTemplate")
  b.moving = false
  b:SetSize(44, 44); b:SetFrameStrata("MEDIUM"); b:SetClampedToScreen(true); b:Hide()
  b:RegisterForClicks("LeftButtonUp", "RightButtonUp"); b:SetAttribute("useOnKeyDown", false)
  b:SetAttribute("type1", "macro")
  -- (l'allure d'un bouton de tes barres d'action, le nom et la progression à côté)
  b.icon = b:CreateTexture(nil, "ARTWORK"); b.icon:SetPoint("TOPLEFT", 2, -2); b.icon:SetPoint("BOTTOMRIGHT", -2, 2); b.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  b.frame = b:CreateTexture(nil, "OVERLAY"); b.frame:SetPoint("TOPLEFT", 0, 0); b.frame:SetPoint("BOTTOMRIGHT", 1, -1); b.frame:SetAtlas("UI-HUD-ActionBar-IconFrame")
  b.hover = b:CreateTexture(nil, "HIGHLIGHT"); b.hover:SetAllPoints(b.frame); b.hover:SetAtlas("UI-HUD-ActionBar-IconFrame-Mouseover")
  -- Halo quand le monstre est en vue (une barre de nom à l'écran)
  b.glow = b:CreateTexture(nil, "BACKGROUND"); b.glow:SetTexture("Interface\\AddOns\\FORGEVER\\Media\\glow"); b.glow:SetBlendMode("ADD")
  b.glow:SetPoint("TOPLEFT", -14, 14); b.glow:SetPoint("BOTTOMRIGHT", 14, -14); b.glow:SetVertexColor(1, 0.82, 0.1, 0.9); b.glow:Hide()
  b.name = b:CreateFontString(nil, "OVERLAY", "GameFontNormal"); b.name:SetPoint("TOPLEFT", b, "TOPRIGHT", 6, -4); b.name:SetJustifyH("LEFT"); b.name:SetWidth(200)
  b.info = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"); b.info:SetPoint("TOPLEFT", b.name, "BOTTOMLEFT", 0, -3); b.info:SetJustifyH("LEFT"); b.info:SetWidth(200)
  b.more = b:CreateFontString(nil, "OVERLAY", "NumberFontNormal"); b.more:SetPoint("BOTTOMRIGHT", -4, 4)
  b:SetMovable(true); b:RegisterForDrag("LeftButton")
  b:SetScript("OnDragStart", function(self) if calm() then self:StartMoving(); self.moving = true end end)
  b:SetScript("OnDragStop", function(self)
    if not self.moving then return end
    self.moving = false
    self:StopMovingOrSizing()
    local p, _, rp, x, y = self:GetPoint()
    ns.db.confortPos = ns.db.confortPos or {}
    ns.db.confortPos.cibleQuete = { p, rp, x, y }
  end)
  b:SetScript("OnEnter", tip)
  b:SetScript("OnLeave", function() GameTooltip:Hide() end)
  b:SetScript("PostClick", function(self, mouse) nextOne(self, mouse) end)
  return b
end
local function paint()
  local t = list[pick]
  if not (button and t) then return end
  button:SetAttribute("macrotext1", ns.TargetMacro(t.name))
  button.icon:SetTexture(not t.kill and t.item and ask(C_Item.GetItemIconByID, t.item) or KILL_ICON)
  button.name:SetText(t.name)
  button.info:SetText(detail(t))
  button.more:SetText(#list > 1 and ("+" .. (#list - 1)) or "")
  button.glow:SetShown(t.near and true or false)
  if GameTooltip:IsOwned(button) then tip(button) end
end
local function draw()
  local onTaxi = UnitOnTaxi and UnitOnTaxi("player")
  list = (ns:ConfortOn("questTarget") and not onTaxi) and ns.QuestTargets() or {}
  if #list == 0 then if button then button:Hide() end return end
  if not button then button = build() end
  -- Celui que tu as choisi au clic droit reste choisi tant qu'il est dans la liste (sauf un autre en vue)
  pick = 1
  for i, t in ipairs(list) do if t.name == manual then pick = i end end
  if list[1].near and not list[pick].near then pick = 1 end
  if not button.moving and not button:IsShown() then place() end
  paint()
  button:Show()
end
local soon = false
local function refresh()
  if soon then return end
  soon = true
  C_Timer.After(0.4, function() soon = false; ns.ConfortCalm("questTarget", draw) end)
end
-- Clic droit : le suivant (hors combat ; en combat le bouton garde sa cible)
function nextOne(self, mouse)
  if mouse ~= "RightButton" or not calm() or #list < 2 then return end
  pick = pick % #list + 1
  manual = list[pick].name
  paint()
end
ns.ConfortEvent("questTarget", { "QUEST_LOG_UPDATE", "SUPER_TRACKING_CHANGED", "ZONE_CHANGED_NEW_AREA", "PLAYER_ENTERING_WORLD",
  "NAME_PLATE_UNIT_ADDED", "NAME_PLATE_UNIT_REMOVED", "PLAYER_CONTROL_GAINED", "PLAYER_CONTROL_LOST" }, refresh)
ns.ConfortWhen("questTarget", function(on)
  _G["BINDING_NAME_CLICK FORGEVERCibleQuete:LeftButton"] = ns.FrEn("Cibler le monstre de ta quête", "Target your quest's monster")
  refresh()
end)
ns._Cible = { button = function() return button end, list = function() return list end, pick = function() return pick end, draw = draw } -- (tests)
