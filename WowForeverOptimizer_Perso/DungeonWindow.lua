-- (module « Mon personnage » : utilise l'espace de l'addon principal)
-- Petite fenêtre en donjon : les boss de l'instance (ou de l'aile) et leur butin qui améliore ton équipement,
-- les boss déjà vaincus grisés, les récompenses de quête utiles en bas. Ouverte seule en entrant, déplaçable,
-- repliable ; réglage « Fenêtre du donjon », commande /wfo donjon.
local ADDON, ns = "WowForeverOptimizer", WFO_NS
if not ns then return end

local W, ROW, HEAD, MAX_ITEMS, MAX_BOSSES = 320, 18, 24, 3, 10
local win
local state = { zid = nil, parent = nil, wing = nil, manual = false, killed = {}, closed = false, zone = nil }

---------------------------------------------------------------------------
-- Où suis-je ? zone de l'instance (nom donné par le jeu), puis aile
---------------------------------------------------------------------------
local function fold(s) return (ns.Fold and ns.Fold(s)) or tostring(s or ""):lower() end

local function parentZone()
  if not (IsInInstance and IsInInstance()) then return nil end
  local zone = GetRealZoneText and GetRealZoneText() or ""
  local iname = GetInstanceInfo and select(1, GetInstanceInfo()) or ""
  for id, info in pairs(ns.INSTANCE_INFO or {}) do
    if not info.dungeon then
      local zn = ns.ZoneName and ns.ZoneName(id)
      if (zn and (zn == zone or zn == iname)) or info[4] == zone or info[4] == iname then return id, zone, iname end
    end
  end
  -- Nom d'instance qui commence par celui de la zone (« Stratholme - Entrée de service »)
  for id, info in pairs(ns.INSTANCE_INFO or {}) do
    if not info.dungeon then
      local zn = ns.ZoneName and ns.ZoneName(id) or info[4]
      if ns.isStr(zn) and zn ~= "" and ns.isStr(iname) and fold(iname):find(fold(zn), 1, true) == 1 then return id, zone, iname end
    end
  end
  return nil, zone, iname
end

-- Mots qui désignent une aile dans le nom d'instance ou de sous-zone (français et anglais), mots entiers
local WING_WORDS = {
  [2017] = { { "vivant", "vivante", "principale", "main", "live", "living", "écarlate", "scarlet" }, { "service", "mort", "morts", "undead", "dead", "ud" } },
  [1583] = { { "inférieur", "lower", "lbrs" }, { "supérieur", "upper", "ubrs" } },
  [2557] = { { "est", "east" }, { "ouest", "west" }, { "nord", "north" } },
  [796] = { { "cimetière", "graveyard" }, { "bibliothèque", "library" }, { "armurerie", "armory" }, { "cathédrale", "cathedral" } },
}
local function wingFromText(parent, text)
  local list = WING_WORDS[parent]
  if not list or not ns.isStr(text) then return nil end
  local words = {}
  for w in fold(text):gmatch("[%w\128-\255]+") do words[w] = true end
  for n, keys in ipairs(list) do
    for _, k in ipairs(keys) do if words[fold(k)] then return n end end
  end
  return nil
end

local function wings(parent) return ns.INSTANCE_WINGS and ns.INSTANCE_WINGS[parent] end

-- PNJ d'une unité (cible, survol) : sert à reconnaître l'aile et les boss
local function npcOf(unit)
  local guid = ns.SafeGUID and ns.SafeGUID(unit)
  if not ns.isStr(guid) then return nil end
  local kind, _, _, _, _, id = strsplit("-", guid)
  if kind == "Creature" or kind == "Vehicle" then return tonumber(id) end
  return nil
end

---------------------------------------------------------------------------
-- Contenu : boss avec leurs améliorations, puis quêtes
---------------------------------------------------------------------------
local function upgradesOf(items)
  local out = {}
  for _, x in ipairs(items or {}) do
    if x.wear and x.gain > 0.05 and ns:IsOpen(x.d) then out[#out + 1] = x end
  end
  return out
end

-- Membres du groupe qui ont l'addon, et ce que cet objet leur apporterait
local function groupNeeds(id, group)
  local out = {}
  for _, g in ipairs(group) do
    local ok, gain, pct = pcall(ns.MemberUpgrade, ns, g.rec, id)
    if ok and gain then out[#out + 1] = { name = g.name, class = g.rec.class, gain = gain, pct = pct } end
  end
  table.sort(out, function(a, b) return a.gain > b.gain end)
  return out
end

-- Avancement d'une quête du journal : « 1/5 » (premier objectif pas encore fait), ou « à rendre »
local function questProgress(qid)
  if not (C_QuestLog and C_QuestLog.GetQuestObjectives) then return nil end
  local ok, objs = pcall(C_QuestLog.GetQuestObjectives, qid)
  if not ok or type(objs) ~= "table" or #objs == 0 then return nil end
  local all = true
  for _, o in ipairs(objs) do
    if type(o) == "table" and not o.finished then
      all = false
      if ns.isNum(o.numFulfilled) and ns.isNum(o.numRequired) and o.numRequired > 0 then
        return string.format("%d/%d", o.numFulfilled, o.numRequired)
      end
    end
  end
  return all and "à rendre" or nil
end

local function build(zid)
  local bosses, quests, nothing = {}, {}, 0
  local ok, groups = pcall(ns.InstanceContent, ns, zid)
  if not ok or type(groups) ~= "table" then groups = {} end
  local okG, group = pcall(ns.GroupMembersWithAddon, ns)
  if not okG or type(group) ~= "table" then group = {} end
  local forGroup = {} -- objets qui ne t'améliorent pas mais servent à d'autres du groupe
  for _, g in ipairs(groups) do
    if g.kind == "boss" then
      local ups = upgradesOf(g.items)
      for _, x in ipairs(ups) do x.group = groupNeeds(x.d.id, group) end
      if #group > 0 then
        local mine = {}
        for _, x in ipairs(ups) do mine[x.d.id] = true end
        for _, x in ipairs(g.items or {}) do
          if not mine[x.d.id] and ns:IsOpen(x.d) then
            local need = groupNeeds(x.d.id, group)
            if #need > 0 then forGroup[#forGroup + 1] = { d = x.d, npc = g.npc, group = need, best = need[1].gain } end
          end
        end
      end
      if #ups > 0 then bosses[#bosses + 1] = { npc = g.npc, name = g.name, ups = ups, best = ups[1].gain }
      elseif ns.NpcName(g.npc) then nothing = nothing + 1 end
    end
  end
  -- Quêtes de l'instance dont la récompense t'améliore : état (à prendre, en cours, préalable…) et donneur
  local okQ, qlist = pcall(ns.InstanceQuests, ns, zid)
  for _, q in ipairs(okQ and type(qlist) == "table" and qlist or {}) do
    if q.state ~= "done" then
      local ups = upgradesOf(q.items)
      if #ups > 0 then
        q.ups, q.best = ups, ups[1].gain
        if q.state == "log" then q.progress = questProgress(q.qid) end
        quests[#quests + 1] = q
      end
    end
  end
  -- Le plus gros gain d'abord ; monstres de l'instance à la fin
  table.sort(bosses, function(a, b)
    local ta, tb = ns.NpcName(a.npc) == nil, ns.NpcName(b.npc) == nil
    if ta ~= tb then return tb end
    return a.best > b.best
  end)
  local order = { log = 1, ok = 2, pre = 3, low = 4 }
  table.sort(quests, function(a, b)
    if (order[a.state] or 9) ~= (order[b.state] or 9) then return (order[a.state] or 9) < (order[b.state] or 9) end
    return a.best > b.best
  end)
  table.sort(forGroup, function(a, b) return a.best > b.best end)
  return bosses, quests, nothing, forGroup, #group
end

---------------------------------------------------------------------------
-- Fenêtre
---------------------------------------------------------------------------
local function savePos()
  if not (win and ns.db) then return end
  local p, _, rp, x, y = win:GetPoint(1)
  ns.db.dungeonWin = ns.db.dungeonWin or {}
  ns.db.dungeonWin.p, ns.db.dungeonWin.rp, ns.db.dungeonWin.x, ns.db.dungeonWin.y = p, rp, x, y
end

local function makeLine(parent)
  local b = CreateFrame("Button", nil, parent)
  b:SetHeight(ROW)
  b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  b.icon = b:CreateTexture(nil, "ARTWORK"); b.icon:SetSize(14, 14); b.icon:SetPoint("LEFT", 0, 0); b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  b.text = ns.TrFS(b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")); b.text:SetPoint("LEFT", b.icon, "RIGHT", 5, 0)
  b.text:SetJustifyH("LEFT"); b.text:SetWordWrap(false)
  b.right = ns.TrFS(b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")); b.right:SetPoint("RIGHT", 0, 0); b.right:SetJustifyH("RIGHT")
  b.text:SetPoint("RIGHT", b.right, "LEFT", -6, 0)
  b.hl = b:CreateTexture(nil, "HIGHLIGHT"); b.hl:SetAllPoints(); b.hl:SetColorTexture(1, 1, 1, 0.06)
  b:SetScript("OnEnter", function(self)
    if self.tipText then
      GameTooltip:SetOwner(self, "ANCHOR_LEFT"); ns.TrTip(GameTooltip, self.tipText[1], 1, 1, 1)
      for k = 2, #self.tipText do ns.TrAdd(GameTooltip, self.tipText[k], 0.8, 0.8, 0.8, true) end
      GameTooltip:Show(); return
    end
    if not self.id then return end
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    local okL = pcall(GameTooltip.SetHyperlink, GameTooltip, "item:" .. self.id)
    if not okL then ns.TrTip(GameTooltip, ns:ItemLinkOrName(self.id)) end
    local x = self.entry
    if x then
      ns.TrAdd(GameTooltip, " ")
      if x.gain then ns.TrAdd(GameTooltip, string.format("Pour toi : |cff40ff40+%.1f|r (+%.0f %%) %s", x.gain, x.pct or 0, ns:GetProfile().name or ""), 1, 0.82, 0) end
      local okR, r, t, _, _, pair = pcall(ns.SlotRank, ns, "wfo:" .. self.id)
      if okR and r then ns.TrAdd(GameTooltip, string.format("Rang %d / %d de l'emplacement%s", r, t, pair and " (paire)" or ""), 0.8, 0.8, 0.8) end
      if ns.IsSimBis and ns:IsSimBis(self.id) then ns.TrAdd(GameTooltip, "Dans le set WoWSims de ta spé", 1, 0.6, 0.24) end
      for _, g in ipairs(x.group or {}) do
        local cc = RAID_CLASS_COLORS and RAID_CLASS_COLORS[g.class or ""]
        ns.TrAdd2(GameTooltip, ns.ShortName(g.name), string.format("+%.1f (+%.0f %%)", g.gain, g.pct or 0),
          cc and cc.r or 1, cc and cc.g or 1, cc and cc.b or 1, 0.25, 1, 0.25)
      end
    end
    ns.TrAdd(GameTooltip, "|cff9a9a9aMaj+clic : lier · clic droit : liste de souhaits|r")
    GameTooltip:Show()
    -- Comparaison avec ce que tu portes (Maj enfoncée ou réglage « toujours comparer » du jeu)
    if GameTooltip_ShowCompareItem then pcall(GameTooltip_ShowCompareItem, GameTooltip) end
  end)
  b:SetScript("OnLeave", function() GameTooltip:Hide(); if ShoppingTooltip1 then ShoppingTooltip1:Hide() end; if ShoppingTooltip2 then ShoppingTooltip2:Hide() end end)
  b:SetScript("OnClick", function(self, button)
    if not self.id then return end
    if button == "RightButton" and ns.ToggleWish then ns:ToggleWish(self.id); ns:RefreshDungeonWindow() return end
    if IsModifiedClick and IsModifiedClick("CHATLINK") and ChatEdit_InsertLink then ChatEdit_InsertLink(ns:ItemLinkOrName(self.id)) end
  end)
  return b
end

local function create()
  local f = CreateFrame("Frame", "WFODungeonFrame", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
  f:SetSize(W, 80)
  f:SetFrameStrata("MEDIUM")
  f:SetClampedToScreen(true)
  f:EnableMouse(true); f:SetMovable(true); f:RegisterForDrag("LeftButton")
  f:SetScript("OnDragStart", f.StartMoving)
  f:SetScript("OnDragStop", function(self) self:StopMovingOrSizing(); savePos() end)
  if f.SetBackdrop then
    f:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\Buttons\\WHITE8x8", edgeSize = 1 })
    f:SetBackdropColor(0.05, 0.06, 0.09, 0.9); f:SetBackdropBorderColor(0.36, 0.69, 1, 0.45)
  end
  local pos = ns.db and ns.db.dungeonWin
  if pos and pos.p then f:SetPoint(pos.p, UIParent, pos.rp or pos.p, pos.x or 0, pos.y or 0)
  else f:SetPoint("RIGHT", UIParent, "RIGHT", -240, 120) end

  f.title = ns.TrFS(f:CreateFontString(nil, "OVERLAY", "GameFontNormal"))
  f.title:SetPoint("TOPLEFT", 10, -8); f.title:SetPoint("RIGHT", -64, 0); f.title:SetJustifyH("LEFT"); f.title:SetWordWrap(false)
  f.sub = ns.TrFS(f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall"))
  f.sub:SetPoint("TOPLEFT", f.title, "BOTTOMLEFT", 0, -2); f.sub:SetPoint("RIGHT", -10, 0); f.sub:SetJustifyH("LEFT"); f.sub:SetWordWrap(false)

  local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
  close:SetSize(22, 22); close:SetPoint("TOPRIGHT", -2, -2)
  close:SetScript("OnClick", function() state.closed = true; f:Hide() end)
  -- Replier / déplier (le titre reste)
  local fold = CreateFrame("Button", nil, f)
  fold:SetSize(16, 16); fold:SetPoint("RIGHT", close, "LEFT", -2, 0)
  fold.t = ns.TrFS(fold:CreateFontString(nil, "OVERLAY", "GameFontHighlight")); fold.t:SetPoint("CENTER")
  fold:SetScript("OnClick", function()
    ns.db.dungeonWin = ns.db.dungeonWin or {}
    ns.db.dungeonWin.folded = not ns.db.dungeonWin.folded
    ns:RefreshDungeonWindow()
  end)
  fold:SetScript("OnEnter", function(self) GameTooltip:SetOwner(self, "ANCHOR_TOP"); ns.TrTip(GameTooltip, ns.db.dungeonWin and ns.db.dungeonWin.folded and "Déplier" or "Replier"); GameTooltip:Show() end)
  fold:SetScript("OnLeave", function() GameTooltip:Hide() end)
  f.fold = fold
  -- Aile précédente / suivante (Stratholme vivante ou mort-vivante, Pic Rochenoire inférieur ou supérieur…)
  local function wingBtn(label, dir)
    local b = CreateFrame("Button", nil, f)
    b:SetSize(16, 16)
    b.t = ns.TrFS(b:CreateFontString(nil, "OVERLAY", "GameFontHighlight")); b.t:SetPoint("CENTER"); b.t:SetText(label)
    b:SetScript("OnClick", function()
      local list = wings(state.parent)
      if not list then return end
      state.wing = ((state.wing or 1) - 1 + dir) % #list + 1
      state.manual = true
      ns:RefreshDungeonWindow()
    end)
    b:SetScript("OnEnter", function(self) GameTooltip:SetOwner(self, "ANCHOR_TOP"); ns.TrTip(GameTooltip, dir > 0 and "Aile suivante" or "Aile précédente"); GameTooltip:Show() end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return b
  end
  f.next = wingBtn("›", 1); f.next:SetPoint("RIGHT", fold, "LEFT", -2, 0)
  f.prev = wingBtn("‹", -1); f.prev:SetPoint("RIGHT", f.next, "LEFT", 0, 0)

  f.lines = {}
  f:Hide()
  return f
end

local function line(i)
  local b = win.lines[i]
  if not b then b = makeLine(win); win.lines[i] = b end
  b:ClearAllPoints()
  b:SetPoint("LEFT", win, "LEFT", 10, 0); b:SetPoint("RIGHT", win, "RIGHT", -10, 0)
  b.id, b.entry, b.tipText = nil, nil, nil
  b:SetHeight(ROW); b.icon:SetSize(14, 14); pcall(b.icon.SetTexCoord, b.icon, 0.08, 0.92, 0.08, 0.92)
  b:Show()
  return b
end

local function itemLine(i, y, x, indent)
  local b = line(i)
  b:SetPoint("TOP", win, "TOP", 0, -y)
  b.icon:Show(); b.icon:ClearAllPoints(); b.icon:SetPoint("LEFT", indent or 12, 0)
  local GetIcon = (C_Item and C_Item.GetItemIconByID) or GetItemIcon
  b.icon:SetTexture((GetIcon and GetIcon(x.d.id)) or "Interface\\Icons\\INV_Misc_QuestionMark")
  local wish = ns.Wishlist and ns:Wishlist()[x.d.id]
  local bis = ns.IsSimBis and ns:IsSimBis(x.d.id)
  b.text:SetText(ns:ItemLinkOrName(x.d.id) .. (bis and " |cffff9a3cBiS|r" or "") .. (wish and " |cffffd100★|r" or ""))
  if x.gain then b.right:SetText(string.format("|cff40ff40+%.1f|r |cff9a9a9a(+%.0f %%)|r", x.gain, x.pct or 0))
  else b.right:SetText("") end
  b.id, b.entry = x.d.id, x
end

-- « aussi pour : Kern +5.1 · Sneezy +2.0 » (membres du groupe avec l'addon)
local function groupText(list, maxN)
  local parts = {}
  for k, g in ipairs(list or {}) do
    if k > (maxN or 3) then parts[#parts + 1] = "+" .. (#list - k + 1); break end
    local cc = RAID_CLASS_COLORS and RAID_CLASS_COLORS[g.class or ""]
    local hex = cc and string.format("%02x%02x%02x", cc.r * 255, cc.g * 255, cc.b * 255) or "ffffff"
    parts[#parts + 1] = string.format("|cff%s%s|r |cff40ff40+%.1f|r", hex, (ns.ShortName(g.name):gsub(" .*$", "")), g.gain)
  end
  return table.concat(parts, "  ")
end
local function subLine(i, y, text, indent)
  local b = line(i)
  b:SetPoint("TOP", win, "TOP", 0, -y)
  b:SetHeight(14)
  b.icon:Hide()
  b.text:ClearAllPoints(); b.text:SetPoint("LEFT", indent or 31, 0); b.text:SetPoint("RIGHT", b.right, "LEFT", -6, 0)
  b.text:SetText(text); b.right:SetText("")
  return b
end

local function bossLine(i, y, npc, text, right, dead)
  local b = line(i)
  b:SetPoint("TOP", win, "TOP", 0, -y)
  b:SetHeight(HEAD)
  b.icon:Show(); b.icon:ClearAllPoints(); b.icon:SetPoint("LEFT", 0, 0); b.icon:SetSize(HEAD - 2, HEAD - 2)
  if ns.SetBossPortrait then pcall(ns.SetBossPortrait, b.icon, npc) else b.icon:SetTexture("Interface\\Icons\\INV_Misc_Bone_Skull_02") end
  if b.icon.SetDesaturated then b.icon:SetDesaturated(dead and true or false) end
  b.text:ClearAllPoints(); b.text:SetPoint("LEFT", b.icon, "RIGHT", 6, 0); b.text:SetPoint("RIGHT", b.right, "LEFT", -6, 0)
  b.text:SetText(text); b.right:SetText(right or "")
  return b
end

local function headLine(i, y, text, right)
  local b = line(i)
  b:SetPoint("TOP", win, "TOP", 0, -y)
  b.icon:Hide()
  b.text:ClearAllPoints(); b.text:SetPoint("LEFT", 0, 0); b.text:SetPoint("RIGHT", b.right, "LEFT", -6, 0)
  b.text:SetText(text); b.right:SetText(right or "")
  return b
end

function ns:RefreshDungeonWindow()
  if not win or not state.zid then return end
  -- Restaure l'ancrage du texte (les lignes d'objets le décalent après l'icône)
  for _, b in ipairs(win.lines) do b:Hide(); b.text:ClearAllPoints(); b.text:SetPoint("LEFT", b.icon, "RIGHT", 5, 0); b.text:SetPoint("RIGHT", b.right, "LEFT", -6, 0) end
  local list = wings(state.parent)
  if list then state.zid = list[state.wing or 1].zid end
  local name = ns.InstanceName and ns.InstanceName(state.zid) or "Donjon"
  win.title:SetText("|cff5cb0ff" .. name .. "|r")
  win.prev:SetShown(list ~= nil); win.next:SetShown(list ~= nil)
  local folded = ns.db.dungeonWin and ns.db.dungeonWin.folded
  win.fold.t:SetText(folded and "+" or "–")
  local bosses, quests, nothing, forGroup, nGroup = build(state.zid)
  local nUp = 0
  for _, b in ipairs(bosses) do if not state.killed[b.npc] then nUp = nUp + 1 end end
  win.sub:SetText((#bosses == 0 and "Aucune amélioration pour ta spé ici"
    or string.format("%d boss %s une amélioration pour ta spé%s", #bosses, #bosses > 1 and "ont" or "a",
      nUp < #bosses and (" · " .. (#bosses - nUp) .. " vaincu" .. ((#bosses - nUp) > 1 and "s" or "")) or ""))
    .. (nGroup > 0 and string.format(" · %d du groupe avec l'addon", nGroup) or ""))
  if folded then win:SetHeight(42) return end
  local y, i = 44, 0
  for k, b in ipairs(bosses) do
    if k > MAX_BOSSES then break end
    local dead = state.killed[b.npc]
    local bname = ns.NpcName(b.npc) or "Monstres de l'instance"
    i = i + 1
    bossLine(i, y, b.npc, (dead and "|cff7a7a7a" or "|cffffd100") .. bname .. "|r" .. (dead and " |cff7a7a7a· vaincu|r" or ""),
      #b.ups > MAX_ITEMS and ("|cff9a9a9a+" .. (#b.ups - MAX_ITEMS) .. " autres|r") or "", dead)
    y = y + HEAD
    if not dead then
      for j = 1, math.min(MAX_ITEMS, #b.ups) do
        local x = b.ups[j]
        i = i + 1; itemLine(i, y, x, 28); y = y + ROW
        if x.group and #x.group > 0 then i = i + 1; subLine(i, y, "|cff9a9a9aaussi :|r " .. groupText(x.group), 47); y = y + 14 end
      end
    end
    y = y + 2
  end
  if #bosses > MAX_BOSSES then i = i + 1; headLine(i, y, "|cff9a9a9a" .. (#bosses - MAX_BOSSES) .. " autres boss : page Donjons et raids|r"); y = y + ROW end
  if nothing > 0 then i = i + 1; headLine(i, y, string.format("|cff7a7a7a%d boss sans amélioration pour toi|r", nothing)); y = y + ROW end
  -- Butin qui ne t'améliore pas mais sert à d'autres membres du groupe (aide au partage)
  if #forGroup > 0 then
    y = y + 4
    i = i + 1; headLine(i, y, "|cff5cb0ffUtile au groupe|r"); y = y + ROW
    for k, x in ipairs(forGroup) do
      if k > 5 then i = i + 1; headLine(i, y, "|cff9a9a9a+" .. (#forGroup - 5) .. " autres objets|r"); y = y + ROW; break end
      i = i + 1; itemLine(i, y, x, 12); y = y + ROW
      i = i + 1; subLine(i, y, groupText(x.group) .. "  |cff7a7a7a· " .. (ns.NpcName(x.npc) or "monstres") .. "|r", 31); y = y + 14
    end
  end
  if #quests > 0 then
    y = y + 4
    i = i + 1; headLine(i, y, "|cff5cb0ffQuêtes de l'instance|r"); y = y + ROW
    local STATE = { log = "|cff40ff40en cours|r", ok = "|cffffd100à prendre|r", pre = "|cffff9a3cpréalable à faire|r", low = "|cff9a9a9aniveau trop bas|r" }
    for k, q in ipairs(quests) do
      if k > 4 then break end
      local right = q.state == "log" and q.progress and ("|cff40ff40" .. q.progress .. "|r") or STATE[q.state] or ""
      i = i + 1
      local h = headLine(i, y, "|cffd0d0d0" .. q.name .. "|r", right)
      local tip = { q.name }
      if q.obj and q.obj ~= "" then tip[#tip + 1] = q.obj end
      if q.npcName then tip[#tip + 1] = "Donnée par " .. q.npcName .. (q.npcZone and ns.ZoneName and (" (" .. (ns.ZoneName(q.npcZone) or "?") .. ")") or "") end
      for _, pq in ipairs(q.preNames or {}) do if not pq.done then tip[#tip + 1] = "Préalable : " .. pq.name end end
      h.tipText = tip
      y = y + ROW
      if q.state ~= "log" and q.npcName then
        i = i + 1
        local pre
        for _, pq in ipairs(q.preNames or {}) do if not pq.done and not pre then pre = pq.name end end
        subLine(i, y, "|cff9a9a9a" .. (q.state == "pre" and pre and ("Avant : " .. pre)
          or ("Donnée par " .. q.npcName .. (q.npcZone and ns.ZoneName and (" · " .. (ns.ZoneName(q.npcZone) or "")) or ""))) .. "|r", 12)
        y = y + 14
      end
      i = i + 1; itemLine(i, y, q.ups[1], 12); y = y + ROW
    end
  end
  win:SetHeight(y + 8)
end

-- Entrée et sortie d'instance, aile, boss vaincus
local function update(force)
  if not ns:Opt("dungeonWindow") and not force then if win then win:Hide() end return end
  local parent, zone, iname = parentZone()
  if not parent then
    state.zid, state.parent, state.killed, state.closed, state.manual, state.zone = nil, nil, {}, false, false, nil
    if win then win:Hide() end
    if force then ns.Print("Tu n'es pas dans un donjon connu de la base.") end
    return
  end
  -- Nouvelle instance : on repart de zéro (boss vaincus, fenêtre fermée, aile choisie)
  local key = parent .. ":" .. tostring(iname)
  if state.zone ~= key then
    state.zone, state.parent, state.killed, state.closed, state.manual = key, parent, {}, false, false
    state.wing = wingFromText(parent, iname) or wingFromText(parent, GetSubZoneText and GetSubZoneText()) or 1
  end
  state.zid = parent
  if force then state.closed = false end
  if state.closed then return end
  win = win or create()
  win:Show()
  ns:RefreshDungeonWindow()
end
ns.UpdateDungeonWindow = function(_, force) update(force) end
ns._DungeonState = state

-- Boss reconnu à la cible ou au survol : bascule sur son aile (sauf choix fait à la main)
local function checkUnit(unit)
  if not state.parent or state.manual then return end
  local list = wings(state.parent)
  local npc = list and npcOf(unit)
  if not npc then return end
  local wz = ns.WingOf and ns.WingOf(state.parent, "d", npc)
  if not wz then return end
  for n, w in ipairs(list) do
    if w.zid == wz and state.wing ~= n then state.wing = n; ns:RefreshDungeonWindow() end
  end
end

-- Boss vaincus : fin de rencontre réussie (nom du boss) et boss mort en cible ou au survol.
-- (Pas de journal de combat : le jeu interdit aux addons de s'y abonner et bloque l'addon qui essaie.)
local dirty = false
local function markKilled(npc)
  if not npc or state.killed[npc] then return end
  state.killed[npc] = true
  dirty = true
  if not (InCombatLockdown and InCombatLockdown()) and win and win:IsShown() then dirty = false; ns:RefreshDungeonWindow() end
end
local function deadUnit(unit)
  if not state.parent or not (UnitExists and UnitExists(unit)) then return end
  local ok, dead = pcall(UnitIsDead, unit)
  if ok and dead == true then
    local npc = npcOf(unit)
    if npc and ns.NpcName(npc) then markKilled(npc) end
  end
end
local function killedByName(name)
  if not state.parent or not ns.isStr(name) then return end
  local f = fold(name)
  for _, g in ipairs((ns.InstanceContent and ns:InstanceContent(state.zid)) or {}) do
    if g.kind == "boss" and g.npc and ns.NpcName(g.npc) and fold(ns.NpcName(g.npc)) == f then markKilled(g.npc) end
  end
end
ns._DungeonKilledByName = killedByName

local ev = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_ENTERING_WORLD", "ZONE_CHANGED_NEW_AREA", "PLAYER_TARGET_CHANGED", "UPDATE_MOUSEOVER_UNIT",
  "ENCOUNTER_END", "BOSS_KILL", "PLAYER_EQUIPMENT_CHANGED", "PLAYER_REGEN_ENABLED" }) do pcall(ev.RegisterEvent, ev, e) end
ev:SetScript("OnEvent", function(_, e, a1, a2, a3, a4, a5)
  if e == "PLAYER_ENTERING_WORLD" or e == "ZONE_CHANGED_NEW_AREA" then
    if C_Timer and C_Timer.After then C_Timer.After(2, function() pcall(update) end) else pcall(update) end
  elseif e == "PLAYER_TARGET_CHANGED" then pcall(checkUnit, "target"); pcall(deadUnit, "target")
  elseif e == "UPDATE_MOUSEOVER_UNIT" then pcall(checkUnit, "mouseover"); pcall(deadUnit, "mouseover")
  elseif e == "ENCOUNTER_END" then if a5 == 1 then pcall(killedByName, a2) end
  elseif e == "BOSS_KILL" then pcall(killedByName, a2)
  elseif e == "PLAYER_EQUIPMENT_CHANGED" then
    dirty = true
    if not (InCombatLockdown and InCombatLockdown()) and win and win:IsShown() and C_Timer then
      C_Timer.After(1, function() if dirty then dirty = false; ns:RefreshDungeonWindow() end end)
    end
  elseif e == "PLAYER_REGEN_ENABLED" then
    pcall(deadUnit, "target")
    if dirty and win and win:IsShown() then dirty = false; ns:RefreshDungeonWindow() end
  end
end)
