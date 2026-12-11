-- Petite fenêtre en donjon : les boss de l'instance (ou de l'aile) et leur butin qui améliore ton équipement,
-- les boss déjà vaincus grisés, les récompenses de quête utiles en bas. Ouverte seule en entrant, déplaçable,
-- repliable ; réglage « Ouvrir la fenêtre du donjon en entrant » (aussi Maj + clic sur sa croix), commande /wfo donjon.
-- Réglage coupé : la fenêtre ne s'ouvre plus seule, mais boss vaincus et alertes avant un boss restent suivis.
local ADDON, ns = ...
-- Partie « Mon personnage » : exécutée au démarrage seulement si le choix d'utilisation la comprend (Modules.lua)
ns.DeferModule("perso", function()

local W, ROW, HEAD, TOP, PAD, MAX_ITEMS, MAX_BOSSES = 350, 21, 30, 52, 12, 3, 10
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
  local byMap = ns.InstanceByMap and ns.InstanceByMap()
  if byMap then return byMap, zone, iname end
  for id, info in pairs(ns.INSTANCE_INFO or {}) do
    if not info.dungeon then
      local zn = ns.RawZoneName and ns.RawZoneName(id)
      if (zn and (zn == zone or zn == iname)) or info[4] == zone or info[4] == iname then return id, zone, iname end
    end
  end
  -- Nom d'instance qui commence par celui de la zone (« Stratholme - Entrée de service »)
  for id, info in pairs(ns.INSTANCE_INFO or {}) do
    if not info.dungeon then
      local zn = ns.RawZoneName and ns.RawZoneName(id) or info[4]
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
-- Aile d'après la taille du groupe : plus de joueurs que la plus petite aile n'en admet (raid de 10 au Pic Rochenoire :
-- partie supérieure), l'aile la plus petite qui les accueille
local function wingBySize(parent)
  local list = ns.INSTANCE_WINGS and ns.INSTANCE_WINGS[parent]
  local n = GetNumGroupMembers and GetNumGroupMembers() or 0
  if not list or n <= 5 then return nil end
  local best
  for i, w in ipairs(list) do
    local size = ns.INSTANCE_INFO[w.zid] and ns.INSTANCE_INFO[w.zid][3] or 5
    if size >= n and (not best or size < best[2]) then best = { i, size } end
  end
  return best and best[1] or nil
end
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
-- Zone dont on lit le contenu : l'aile courante dans une zone à ailes, sinon l'instance elle-même
local function contentZone()
  local list = wings(state.parent)
  local w = list and (list[state.wing or 1] or list[1])
  return w and w.zid or state.parent
end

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
local function upgradesOf(items, today)
  today = today or ns.ContentToday()
  local out = {}
  for _, x in ipairs(items or {}) do
    if x.wear and x.gain > 0.05 and ns:IsOpen(x.d, today) then out[#out + 1] = x end
  end
  return out
end

-- Membres du groupe qui ont l'addon, et ce que cet objet leur apporterait
local function groupNeeds(id, group)
  local out = {}
  for _, g in ipairs(group) do
    local ok, gain, pct = pcall(ns.MemberUpgrade, ns, g.rec, id, g.gear, g.key)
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
  local bosses, quests = {}, {}
  local ok, groups = pcall(ns.InstanceContent, ns, zid)
  if not ok or type(groups) ~= "table" then groups = {} end
  local okG, group = pcall(ns.GroupMembersWithAddon, ns)
  if not okG or type(group) ~= "table" then group = {} end
  -- Équipement et spé de chaque membre, date du jour : lus une fois, pas pour chaque objet
  for _, g in ipairs(group) do g.gear, g.key = ns.ParseGear(g.rec.gear), ns.ProfileKeyOf(g.rec) end
  local today = ns.ContentToday()
  local forGroup = {} -- objets qui ne t'améliorent pas mais servent à d'autres du groupe
  for _, g in ipairs(groups) do
    if g.kind == "boss" then
      local ups = upgradesOf(g.items, today)
      for _, x in ipairs(ups) do x.group = groupNeeds(x.d.id, group) end
      if #group > 0 then
        local mine = {}
        for _, x in ipairs(ups) do mine[x.d.id] = true end
        for _, x in ipairs(g.items or {}) do
          if not mine[x.d.id] and ns:IsOpen(x.d, today) then
            local need = groupNeeds(x.d.id, group)
            if #need > 0 then forGroup[#forGroup + 1] = { d = x.d, npc = g.npc, group = need, best = need[1].gain } end
          end
        end
      end
      if #ups > 0 then bosses[#bosses + 1] = { npc = g.npc, name = g.name, ups = ups, best = ups[1].gain } end
    end
  end
  -- Quêtes de l'instance dont la récompense t'améliore : état (à prendre, en cours, préalable…) et donneur
  local okQ, qlist = pcall(ns.InstanceQuests, ns, zid)
  for _, q in ipairs(okQ and type(qlist) == "table" and qlist or {}) do
    if q.state ~= "done" then
      local ups = upgradesOf(q.items, today)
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
  return bosses, quests, forGroup, #group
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

---------------------------------------------------------------------------
-- Présentation : thème de la fenêtre principale (couleurs, police Inter, coins arrondis, ombre)
---------------------------------------------------------------------------
local T = ns.Theme
local function S() return T and T.skin() or { bg = { 0.1, 0.11, 0.12 }, header = { 0.12, 0.13, 0.14 }, panel = { 0.12, 0.13, 0.15 },
  hover = { 0.16, 0.17, 0.18 }, border = { 0.2, 0.21, 0.23 }, text = { 0.96, 0.97, 0.98 }, muted = { 0.62, 0.65, 0.69 } } end
local function ACC() return T and T.accent() or { 0.36, 0.69, 1 } end
local function hex(c) return string.format("%02x%02x%02x", math.floor(c[1] * 255 + 0.5), math.floor(c[2] * 255 + 0.5), math.floor(c[3] * 255 + 0.5)) end
local function fs(parent, kind, size, layer)
  local f = ns.TrFS(parent:CreateFontString(nil, layer or "OVERLAY", "GameFontHighlightSmall"))
  if T then T.font(f, kind, size) end
  f:SetJustifyH("LEFT"); f:SetWordWrap(false)
  return f
end
local GREEN = "4dff66"
local QUALITY = { [0] = { 0.62, 0.62, 0.62 }, { 1, 1, 1 }, { 0.12, 1, 0 }, { 0, 0.44, 0.87 }, { 0.64, 0.21, 0.93 }, { 1, 0.5, 0 } }

local function makeLine(parent)
  local b = CreateFrame("Button", nil, parent)
  b:SetHeight(ROW)
  b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  b.sel = b:CreateTexture(nil, "BACKGROUND"); b.sel:SetAllPoints(); b.sel:SetColorTexture(1, 1, 1, 0); b.sel:Hide()
  b.bar = b:CreateTexture(nil, "ARTWORK"); b.bar:SetWidth(2); b.bar:SetPoint("TOPLEFT", -PAD + 2, -2); b.bar:SetPoint("BOTTOMLEFT", -PAD + 2, 2); b.bar:Hide()
  b.edge = b:CreateTexture(nil, "ARTWORK"); b.edge:SetSize(18, 18); b.edge:SetColorTexture(1, 1, 1, 1)
  b.icon = b:CreateTexture(nil, "ARTWORK", nil, 1); b.icon:SetSize(16, 16); b.icon:SetPoint("LEFT", 0, 0); b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  b.edge:SetPoint("CENTER", b.icon, "CENTER")
  b.text = fs(b, "regular", 12); b.text:SetPoint("LEFT", b.icon, "RIGHT", 7, 0)
  b.right = fs(b, "medium", 12); b.right:SetPoint("RIGHT", 0, 0); b.right:SetJustifyH("RIGHT")
  b.text:SetPoint("RIGHT", b.right, "LEFT", -8, 0)
  b.hl = b:CreateTexture(nil, "HIGHLIGHT"); b.hl:SetPoint("TOPLEFT", -PAD + 4, 0); b.hl:SetPoint("BOTTOMRIGHT", PAD - 4, 0)
  b.hl:SetColorTexture(1, 1, 1, 0.05)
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
      if self.drop then
        ns.TrAdd(GameTooltip, string.format("Chance de butin : %s (Wowhead Forever, %s victoires relevées)", ns.ChanceText(self.drop), ns.BigNum(self.kills)), 0.8, 0.8, 0.8)
      end
      local okR, r, t, _, _, pair = pcall(ns.SlotRank, ns, "wfo:" .. self.id)
      if okR and r then ns.TrAdd(GameTooltip, string.format("Rang %d / %d de l'emplacement%s", r, t, pair and " (paire)" or ""), 0.8, 0.8, 0.8) end
      local why = ns.BisReason and ns:BisReason(self.id)
      if why then ns.TrAdd(GameTooltip, "En tête pour ta spé : " .. why, 1, 0.6, 0.24) end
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
    if IsModifiedClick and IsModifiedClick("CHATLINK") then ns.InsertLink(ns:ItemLinkOrName(self.id)) end
  end)
  return b
end

-- Petit bouton texte de l'en-tête (‹ › – ×) : discret, couleur du thème au survol
local function headBtn(parent, label, tip, onClick)
  local b = CreateFrame("Button", nil, parent)
  b:SetSize(20, 20)
  b.bg = b:CreateTexture(nil, "BACKGROUND"); b.bg:SetAllPoints(); b.bg:SetColorTexture(1, 1, 1, 0)
  b.t = fs(b, "medium", 14); b.t:SetPoint("CENTER", 0, 0); b.t:SetJustifyH("CENTER"); b.t:SetText(label)
  b:SetScript("OnClick", onClick)
  b:SetScript("OnEnter", function(self)
    self.bg:SetColorTexture(1, 1, 1, 0.08); local c = S().text; self.t:SetTextColor(c[1], c[2], c[3])
    GameTooltip:SetOwner(self, "ANCHOR_TOP"); ns.TrTip(GameTooltip, type(tip) == "function" and tip() or tip); GameTooltip:Show()
  end)
  b:SetScript("OnLeave", function(self) self.bg:SetColorTexture(1, 1, 1, 0); local m = S().muted; self.t:SetTextColor(m[1], m[2], m[3]); GameTooltip:Hide() end)
  return b
end

local function create()
  local f = CreateFrame("Frame", "WFODungeonFrame", UIParent)
  f:SetSize(W, 80)
  f:SetFrameStrata("MEDIUM")
  f:SetClampedToScreen(true)
  f:EnableMouse(true); f:SetMovable(true); f:RegisterForDrag("LeftButton")
  f:SetScript("OnDragStart", f.StartMoving)
  f:SetScript("OnDragStop", function(self) self:StopMovingOrSizing(); savePos() end)
  -- Cadre : fond et bordure arrondis du thème, ombre douce, bandeau d'en-tête
  if T then
    T.shadow(f)
    f.frame = T.box(f, "BACKGROUND", 8)
    f.headBg = f:CreateTexture(nil, "BACKGROUND", nil, 2)
    f.headBg:SetPoint("TOPLEFT", 1, -1); f.headBg:SetPoint("TOPRIGHT", -1, -1); f.headBg:SetHeight(TOP - 8)
    f.headBg:SetTexture(T.WHITE)
  end
  f.rule = f:CreateTexture(nil, "ARTWORK"); f.rule:SetHeight(1); f.rule:SetPoint("TOPLEFT", 1, -TOP + 7); f.rule:SetPoint("TOPRIGHT", -1, -TOP + 7)
  f.mark = f:CreateTexture(nil, "ARTWORK"); f.mark:SetSize(3, 16); f.mark:SetPoint("TOPLEFT", PAD, -11)
  local pos = ns.db and ns.db.dungeonWin
  if pos and pos.p then f:SetPoint(pos.p, UIParent, pos.rp or pos.p, pos.x or 0, pos.y or 0)
  else f:SetPoint("RIGHT", UIParent, "RIGHT", -240, 120) end

  f.title = fs(f, "bold", 14); f.title:SetPoint("TOPLEFT", PAD + 9, -11); f.title:SetPoint("RIGHT", -96, 0)
  f.sub = fs(f, "regular", 11); f.sub:SetPoint("TOPLEFT", f.title, "BOTTOMLEFT", 0, -3); f.sub:SetPoint("RIGHT", -PAD, 0)

  -- Fermer ; Maj + clic : ne plus l'ouvrir seule en entrant (réglage « Ouvrir la fenêtre du donjon en entrant »)
  local close = headBtn(f, "×", function()
    return ns:Opt("dungeonWindow") and "Fermer : elle revient à la prochaine instance (ou /wfo donjon). Maj + clic : ne plus l'ouvrir seule en entrant."
      or "Fermer. Elle ne s'ouvre plus seule en entrant : /wfo donjon pour l'ouvrir."
  end, function()
    state.closed = true; f:Hide()
    if ns:Opt("dungeonWindow") and IsShiftKeyDown and IsShiftKeyDown() then
      ns.opts.dungeonWindow = false
      ns.Notice("Fenêtre du donjon : elle ne s'ouvrira plus seule en entrant. /wfo donjon pour l'ouvrir ; Réglages › « Ouvrir la fenêtre du donjon en entrant » pour la remettre.")
    elseif ns:Opt("dungeonWindow") and ns.db and not ns.db.dungeonWinHint then
      -- Première fermeture : comment ne plus la voir s'ouvrir seule
      ns.db.dungeonWinHint = true
      ns.Notice("Fenêtre du donjon fermée : elle revient à la prochaine instance. Pour qu'elle ne s'ouvre plus seule : Maj + clic sur sa croix, ou Réglages › « Ouvrir la fenêtre du donjon en entrant ».")
    end
  end)
  close:SetPoint("TOPRIGHT", -8, -8)
  -- Replier / déplier (le titre reste)
  f.fold = headBtn(f, "–", function() return ns.db.dungeonWin and ns.db.dungeonWin.folded and "Déplier" or "Replier" end, function()
    ns.db.dungeonWin = ns.db.dungeonWin or {}
    ns.db.dungeonWin.folded = not ns.db.dungeonWin.folded
    ns:RefreshDungeonWindow()
  end)
  f.fold:SetPoint("RIGHT", close, "LEFT", -2, 0)
  -- Aile précédente / suivante (Stratholme vivante ou mort-vivante, Pic Rochenoire inférieur ou supérieur…)
  local function wingStep(dir)
    local list = wings(state.parent)
    if not list then return end
    state.wing = ((state.wing or 1) - 1 + dir) % #list + 1
    state.manual = true
    ns:RefreshDungeonWindow()
  end
  f.next = headBtn(f, "›", "Aile suivante", function() wingStep(1) end); f.next:SetPoint("RIGHT", f.fold, "LEFT", -2, 0)
  f.prev = headBtn(f, "‹", "Aile précédente", function() wingStep(-1) end); f.prev:SetPoint("RIGHT", f.next, "LEFT", 0, 0)
  f.btns = { close, f.fold, f.next, f.prev }

  -- Bas de la fenêtre : la course (ConfortCourse.lua), temps à gauche, gains à droite
  f.foot = fs(f, "medium", 12); f.foot:SetPoint("BOTTOMLEFT", PAD, 9); f.foot:SetJustifyH("LEFT")
  f.gain = fs(f, "regular", 11); f.gain:SetPoint("BOTTOMRIGHT", -PAD, 9); f.gain:SetJustifyH("RIGHT")
  f.lines = {}
  f:Hide()
  return f
end

-- Couleurs du thème courant (le joueur peut changer de thème à tout moment)
local function paint()
  local s, a = S(), ACC()
  if win.frame then win.frame:SetColors(s.bg, s.border, 0.97) end
  if win.headBg then win.headBg:SetVertexColor(s.header[1], s.header[2], s.header[3], 0.9) end
  win.rule:SetColorTexture(s.border[1], s.border[2], s.border[3], 1)
  win.mark:SetColorTexture(a[1], a[2], a[3], 1)
  win.title:SetTextColor(s.text[1], s.text[2], s.text[3])
  win.sub:SetTextColor(s.muted[1], s.muted[2], s.muted[3])
  win.foot:SetTextColor(s.text[1], s.text[2], s.text[3]); win.gain:SetTextColor(s.muted[1], s.muted[2], s.muted[3])
  for _, b in ipairs(win.btns) do b.t:SetTextColor(s.muted[1], s.muted[2], s.muted[3]) end
end

local function line(i)
  local b = win.lines[i]
  if not b then b = makeLine(win); win.lines[i] = b end
  b:ClearAllPoints()
  b:SetPoint("LEFT", win, "LEFT", PAD, 0); b:SetPoint("RIGHT", win, "RIGHT", -PAD, 0)
  b.id, b.entry, b.tipText, b.drop, b.kills, b.boss = nil, nil, false, false, false, false
  b:SetHeight(ROW); b.icon:SetSize(16, 16); pcall(b.icon.SetTexCoord, b.icon, 0.08, 0.92, 0.08, 0.92)
  pcall(b.icon.SetMask, b.icon, "")
  b.icon:SetAlpha(1) -- (à moitié transparente si la ligne a montré un boss vaincu)
  if b.icon.SetDesaturated then b.icon:SetDesaturated(false) end
  b.edge:Hide(); b.sel:Hide(); b.bar:Hide()
  if T then T.font(b.text, "regular", 12); T.font(b.right, "medium", 12) end
  local m = S().text; b.text:SetTextColor(m[1], m[2], m[3]); b.right:SetTextColor(m[1], m[2], m[3])
  b:Show()
  return b
end

-- npc : boss qui fait tomber l'objet, pour sa chance de butin (rien pour une récompense de quête)
local function itemLine(i, y, x, indent, npc)
  local b = line(i)
  b:SetPoint("TOP", win, "TOP", 0, -y)
  b.icon:Show(); b.icon:ClearAllPoints(); b.icon:SetPoint("LEFT", indent or 0, 0)
  local GetIcon = (C_Item and C_Item.GetItemIconByID) or GetItemIcon
  b.icon:SetTexture((GetIcon and GetIcon(x.d.id)) or "Interface\\Icons\\INV_Misc_QuestionMark")
  -- Liseré de la couleur de qualité autour de l'icône
  local q = QUALITY[x.d.q or 2] or QUALITY[2]
  b.edge:SetColorTexture(q[1], q[2], q[3], 0.9); b.edge:Show()
  local wish = ns.Wishlist and ns:Wishlist()[x.d.id]
  local bis = ns.IsRankBis and ns:IsRankBis(x.d.id)
  b.text:SetText(ns:ItemLinkOrName(x.d.id) .. (bis and ("  |cff" .. hex(ACC()) .. "BiS|r") or "") .. (wish and " |cffffd100★|r" or ""))
  local p, kills = nil, nil
  if npc and ns.DropChance then p, kills = ns.DropChance(npc, x.d.id) end
  local chance = p and ("|cff" .. hex(S().muted) .. ns.ChanceText(p) .. "|r") or nil
  if x.gain then b.right:SetText(string.format("|cff%s+%.1f|r", GREEN, x.gain) .. (chance and ("  " .. chance) or ""))
  else b.right:SetText(chance or "") end
  b.id, b.entry, b.drop, b.kills = x.d.id, x, p or false, kills or false
end

-- « aussi : Kern +5.1 · Sneezy +2.0 » (membres du groupe avec l'addon)
local function groupText(list, maxN)
  local parts = {}
  -- Prénom seul, sauf si deux joueurs du groupe ont le même : nom complet
  local firsts = {}
  for _, g in ipairs(list or {}) do
    local f = (ns.ShortName(g.name):gsub(" .*$", ""))
    firsts[f] = (firsts[f] or 0) + 1
  end
  for k, g in ipairs(list or {}) do
    if k > (maxN or 3) then parts[#parts + 1] = "+" .. (#list - k + 1); break end
    local cc = RAID_CLASS_COLORS and RAID_CLASS_COLORS[g.class or ""]
    local h = cc and string.format("%02x%02x%02x", cc.r * 255, cc.g * 255, cc.b * 255) or "ffffff"
    local f = (ns.ShortName(g.name):gsub(" .*$", ""))
    parts[#parts + 1] = string.format("|cff%s%s|r |cff%s+%.1f|r", h, firsts[f] > 1 and ns.ShortName(g.name) or f, GREEN, g.gain)
  end
  return table.concat(parts, "   ")
end
local function subLine(i, y, text, indent)
  local b = line(i)
  b:SetPoint("TOP", win, "TOP", 0, -y)
  b:SetHeight(15)
  b.icon:Hide()
  b.text:ClearAllPoints(); b.text:SetPoint("LEFT", indent or 23, 0); b.text:SetPoint("RIGHT", b.right, "LEFT", -6, 0)
  if T then T.font(b.text, "regular", 11) end
  local m = S().muted; b.text:SetTextColor(m[1], m[2], m[3])
  b.text:SetText(text); b.right:SetText("")
  return b
end

local function bossLine(i, y, npc, name, right, dead, current)
  local b = line(i)
  b:SetPoint("TOP", win, "TOP", 0, -y)
  b:SetHeight(HEAD); b.boss = npc
  b.icon:Show(); b.icon:ClearAllPoints(); b.icon:SetPoint("LEFT", 0, 0); b.icon:SetSize(HEAD - 4, HEAD - 4)
  pcall(b.icon.SetTexCoord, b.icon, 0, 1, 0, 1)
  if ns.SetBossPortrait then pcall(ns.SetBossPortrait, b.icon, npc) else b.icon:SetTexture("Interface\\Icons\\INV_Misc_Bone_Skull_02") end
  pcall(b.icon.SetMask, b.icon, "Interface\\CharacterFrame\\TempPortraitAlphaMask")
  if b.icon.SetDesaturated then b.icon:SetDesaturated(dead and true or false) end
  b.icon:SetAlpha(dead and 0.5 or 1)
  b.text:ClearAllPoints(); b.text:SetPoint("LEFT", b.icon, "RIGHT", 8, 0); b.text:SetPoint("RIGHT", b.right, "LEFT", -8, 0)
  if T then T.font(b.text, "medium", 13); T.font(b.right, "regular", 11) end
  local s, a = S(), ACC()
  local c = dead and s.muted or s.text
  b.text:SetTextColor(c[1], c[2], c[3]); b.right:SetTextColor(s.muted[1], s.muted[2], s.muted[3])
  b.text:SetText(name); b.right:SetText(right or "")
  -- Boss en cible avec une amélioration : ligne mise en avant
  if current and not dead then
    b.sel:SetColorTexture(a[1], a[2], a[3], 0.12); b.sel:Show()
    b.bar:SetColorTexture(a[1], a[2], a[3], 1); b.bar:Show()
  end
  return b
end

local function headLine(i, y, text, right, muted)
  local b = line(i)
  b:SetPoint("TOP", win, "TOP", 0, -y)
  b.icon:Hide()
  b.text:ClearAllPoints(); b.text:SetPoint("LEFT", 0, 0); b.text:SetPoint("RIGHT", b.right, "LEFT", -6, 0)
  if T then T.font(b.text, muted and "regular" or "medium", muted and 11 or 12); T.font(b.right, "regular", 11) end
  local s = S()
  local c = muted and s.muted or s.text
  b.text:SetTextColor(c[1], c[2], c[3]); b.right:SetTextColor(s.muted[1], s.muted[2], s.muted[3])
  b.text:SetText(text); b.right:SetText(right or "")
  return b
end
-- Titre de partie : texte discret et filet jusqu'au bord
local function section(i, y, text)
  local b = headLine(i, y, text, nil, true)
  b.text:SetPoint("RIGHT", b, "LEFT", 0, 0)
  b.text:ClearAllPoints(); b.text:SetPoint("LEFT", 0, 0)
  b.right:SetText("")
  b.bar:ClearAllPoints(); b.bar:SetHeight(1); b.bar:SetPoint("LEFT", b.text, "RIGHT", 8, 0); b.bar:SetPoint("RIGHT", 0, 0)
  local s = S(); b.bar:SetColorTexture(s.border[1], s.border[2], s.border[3], 1); b.bar:Show()
  return b
end

-- Seules ces deux lignes changent chaque seconde, pas la fenêtre. Vrai si la course est montrée
local function paintFoot()
  if not (win and win:IsShown()) then return false end
  local left, right
  if ns.RunText and not (ns.db.dungeonWin and ns.db.dungeonWin.folded) then left, right = ns.RunText() end
  win.foot:SetShown(left ~= nil); win.gain:SetShown(left ~= nil)
  if not left then return false end
  ns.SetShownText(win.foot, left); ns.SetShownText(win.gain, right)
  return true
end
ns.PaintRunFoot = paintFoot

function ns:RefreshDungeonWindow()
  if not win or not state.zid then return end
  -- Restaure l'ancrage du texte (les lignes d'objets le décalent après l'icône)
  for _, b in ipairs(win.lines) do
    b:Hide(); b.text:ClearAllPoints(); b.text:SetPoint("LEFT", b.icon, "RIGHT", 7, 0); b.text:SetPoint("RIGHT", b.right, "LEFT", -8, 0)
    b.bar:ClearAllPoints(); b.bar:SetWidth(2); b.bar:SetPoint("TOPLEFT", -PAD + 2, -2); b.bar:SetPoint("BOTTOMLEFT", -PAD + 2, 2)
  end
  paint()
  local list = wings(state.parent)
  state.zid = contentZone()
  local name = ns.InstanceName and ns.InstanceName(state.zid) or "Donjon"
  -- Titre sans l'abréviation (« Pic Rochenoire supérieur (UBRS) ») : il tient à côté des boutons
  win.title:SetText((tostring(name):gsub("%s*%b()%s*$", "")))
  win.prev:SetShown(list ~= nil); win.next:SetShown(list ~= nil)
  local folded = ns.db.dungeonWin and ns.db.dungeonWin.folded
  win.fold.t:SetText(folded and "+" or "–")
  local bosses, quests, forGroup, nGroup = build(state.zid)
  local nUp = 0
  for _, b in ipairs(bosses) do if not state.killed[b.npc] then nUp = nUp + 1 end end
  local acc = hex(ACC())
  -- Spé pour laquelle les gains sont calculés (celle de ce personnage, suivie quand elle change)
  local profile, pkey = ns:GetProfile()
  state.profileKey = pkey
  local spec = ns.SpecOnly and ns.SpecOnly(profile.name) or profile.name
  win.sub:SetText("|cffffffff" .. tostring(spec or "") .. "|r · " .. (#bosses == 0 and "aucune amélioration ici"
    or string.format("|cff%s%d|r ", acc, #bosses) .. ns.FrEn("boss avec une amélioration", #bosses > 1 and "bosses with an upgrade" or "boss with an upgrade")
      .. string.format("%s", nUp < #bosses and (" · " .. (#bosses - nUp) .. " vaincu" .. ((#bosses - nUp) > 1 and "s" or "")) or ""))
    .. (nGroup > 0 and string.format(" · %d du groupe avec l'addon", nGroup) or ""))
  local foot = paintFoot()
  if folded then win:SetHeight(TOP - 6); win.rule:Hide() return end
  win.rule:Show()
  local y, i = TOP + 2, 0
  for k, b in ipairs(bosses) do
    if k > MAX_BOSSES then break end
    local dead = state.killed[b.npc]
    local bname = ns.NpcName(b.npc) or "Monstres de l'instance"
    i = i + 1
    -- À droite : « Vaincu » seulement ; le nom du boss garde la place (le gain de chaque objet est en dessous)
    local at = dead and ns.RunBossTime and ns.RunBossTime(b.npc)
    local bl = bossLine(i, y, b.npc, bname, dead and "Vaincu" .. (at and " · " .. at or "") or "", dead, state.focus == b.npc)
    local any = ns.UpgradeChance and ns.UpgradeChance(b.npc, b.ups)
    if any then
      bl.tipText = { bname, string.format("Chance qu'il fasse tomber au moins une de tes améliorations : %s.", ns.ChanceText(any)),
        "Taux de butin relevés sur Wowhead Forever." }
    end
    y = y + HEAD
    if not dead then
      for j = 1, math.min(MAX_ITEMS, #b.ups) do
        local x = b.ups[j]
        i = i + 1; itemLine(i, y, x, 30, b.npc); y = y + ROW
        if x.group and #x.group > 0 then i = i + 1; subLine(i, y, "aussi :  " .. groupText(x.group), 53); y = y + 15 end
      end
      if #b.ups > MAX_ITEMS then i = i + 1; subLine(i, y, "+" .. ns.N(#b.ups - MAX_ITEMS, "autre objet", "autres objets"), 53); y = y + 15 end
    end
    y = y + 4
  end
  if #bosses > MAX_BOSSES then i = i + 1; headLine(i, y, ns.N(#bosses - MAX_BOSSES, "autre boss : page Donjons et raids", "autres boss : page Donjons et raids"), nil, true); y = y + ROW end
  -- Butin qui ne t'améliore pas mais sert à d'autres membres du groupe (aide au partage)
  if #forGroup > 0 then
    y = y + 6
    i = i + 1; section(i, y, "Utile au groupe"); y = y + ROW
    for k, x in ipairs(forGroup) do
      if k > 5 then i = i + 1; headLine(i, y, "+" .. ns.N(#forGroup - 5, "autre objet", "autres objets"), nil, true); y = y + ROW; break end
      i = i + 1; itemLine(i, y, x, 0, x.npc); y = y + ROW
      i = i + 1; subLine(i, y, groupText(x.group) .. "   · " .. (ns.NpcName(x.npc) or "monstres"), 23); y = y + 15
    end
  end
  if #quests > 0 then
    y = y + 6
    i = i + 1; section(i, y, "Quêtes de l'instance"); y = y + ROW
    local STATE = { log = "|cff" .. GREEN .. "en cours|r", ok = "|cffffd100à prendre|r", pre = "|cffff9a3cpréalable à faire|r", low = "niveau trop bas" }
    for k, q in ipairs(quests) do
      if k > 4 then break end
      local right = q.state == "log" and q.progress and ("|cff" .. GREEN .. q.progress .. "|r") or STATE[q.state] or ""
      i = i + 1
      local h = headLine(i, y, q.name, right)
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
        subLine(i, y, (q.state == "pre" and pre and ("Avant : " .. pre)
          or ("Donnée par " .. q.npcName .. (q.npcZone and ns.ZoneName and (" · " .. (ns.ZoneName(q.npcZone) or "")) or ""))), 0)
        y = y + 15
      end
      i = i + 1; itemLine(i, y, q.ups[1], 0); y = y + ROW
    end
  end
  win:SetHeight(y + 10 + (foot and 20 or 0))
end

---------------------------------------------------------------------------
-- Alerte avant un boss : en ciblant (ou survolant) un boss encore en vie, hors combat, qui peut faire tomber une
-- amélioration pour toi : bandeau en haut de l'écran avec l'objet et le gain, un son, et sa ligne mise en avant.
-- Une seule fois par boss et par instance. Réglage « Alerte avant un boss ».
---------------------------------------------------------------------------
local alert
local function makeAlert()
  local a = CreateFrame("Frame", "WFOBossAlert", UIParent)
  a:SetSize(380, 64); a:SetPoint("TOP", UIParent, "TOP", 0, -150); a:SetFrameStrata("HIGH")
  if T then T.shadow(a); a.frame = T.box(a, "BACKGROUND", 8) end
  a.bar = a:CreateTexture(nil, "ARTWORK"); a.bar:SetWidth(3); a.bar:SetPoint("TOPLEFT", 1, -10); a.bar:SetPoint("BOTTOMLEFT", 1, 10)
  a.edge = a:CreateTexture(nil, "ARTWORK"); a.edge:SetSize(42, 42); a.edge:SetPoint("LEFT", 14, 0)
  a.icon = a:CreateTexture(nil, "ARTWORK", nil, 1); a.icon:SetSize(40, 40); a.icon:SetPoint("CENTER", a.edge); a.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  a.kicker = fs(a, "medium", 11); a.kicker:SetPoint("TOPLEFT", a.edge, "TOPRIGHT", 12, -1); a.kicker:SetPoint("RIGHT", -14, 0)
  a.title = fs(a, "bold", 14); a.title:SetPoint("TOPLEFT", a.kicker, "BOTTOMLEFT", 0, -3); a.title:SetPoint("RIGHT", -14, 0)
  a.line = fs(a, "regular", 12); a.line:SetPoint("TOPLEFT", a.title, "BOTTOMLEFT", 0, -3); a.line:SetPoint("RIGHT", -14, 0)
  a:SetScript("OnUpdate", function(self, dt)
    self.t = (self.t or 0) + dt
    local left = (self.dur or 8) - self.t
    if left <= 0 then self:Hide() elseif left < 1 then self:SetAlpha(left) end
  end)
  a:Hide()
  return a
end
local function showAlert(boss)
  alert = alert or makeAlert()
  local s, ac, x = S(), ACC(), boss.ups[1]
  if alert.frame then alert.frame:SetColors(s.panel, ac, 0.98) end
  alert.bar:SetColorTexture(ac[1], ac[2], ac[3], 1)
  local q = QUALITY[x.d.q or 2] or QUALITY[2]
  alert.edge:SetColorTexture(q[1], q[2], q[3], 1)
  local GetIcon = (C_Item and C_Item.GetItemIconByID) or GetItemIcon
  alert.icon:SetTexture((GetIcon and GetIcon(x.d.id)) or "Interface\\Icons\\INV_Misc_QuestionMark")
  alert.kicker:SetTextColor(ac[1], ac[2], ac[3])
  alert.kicker:SetText(#boss.ups > 1 and string.format("Ce boss peut faire tomber %d améliorations pour toi", #boss.ups)
    or "Ce boss peut faire tomber une amélioration pour toi")
  alert.title:SetTextColor(s.text[1], s.text[2], s.text[3])
  alert.title:SetText(ns.NpcName(boss.npc) or "")
  alert.line:SetTextColor(s.text[1], s.text[2], s.text[3])
  local p = ns.DropChance and ns.DropChance(boss.npc, x.d.id)
  alert.line:SetText(ns:ItemLinkOrName(x.d.id) .. string.format("   |cff%s+%.1f|r", GREEN, x.gain)
    .. (p and string.format("  |cff%s%s de chance|r", hex(s.muted), ns.ChanceText(p)) or string.format("  |cff%s(+%.0f %%)|r", hex(s.muted), x.pct or 0)))
  alert.t, alert.dur = 0, 8
  alert:SetAlpha(1); alert:Show()
  if PlaySound then pcall(PlaySound, (SOUNDKIT and SOUNDKIT.RAID_WARNING) or 8959, "Master") end
end
state.alerted = state.alerted or {}
local function checkBossAlert(unit)
  if not state.parent or not ns:Opt("bossAlert") then return end
  if InCombatLockdown and InCombatLockdown() then return end
  local npc = npcOf(unit)
  if not npc or state.killed[npc] then return end
  -- Déjà signalé et déjà mis en avant : rien à refaire à chaque survol
  if state.alerted[npc] and state.focus == npc then return end
  -- Monstre ordinaire (presque tous les survols) : sortie immédiate, lue dans l'index (aucun score calculé)
  local okI, index = pcall(ns.InstanceIndex, ns)
  local z = okI and type(index) == "table" and index[state.zid]
  if not (z and z.bosses[npc]) then return end
  local okD, dead = pcall(UnitIsDead, unit)
  if okD and dead == true then return end
  -- Ses objets sont déjà triés par gain (InstanceContent, en cache) : pas besoin de refaire toute la fenêtre
  local okC, groups = pcall(ns.InstanceContent, ns, state.zid)
  local ups = {}
  for _, g in ipairs(okC and type(groups) == "table" and groups or {}) do
    if g.kind == "boss" and g.npc == npc then ups = upgradesOf(g.items); break end
  end
  if #ups == 0 then return end
  if state.focus ~= npc then state.focus = npc; if win and win:IsShown() then ns:RefreshDungeonWindow() end end
  if not state.alerted[npc] then state.alerted[npc] = true; showAlert({ npc = npc, ups = ups }) end
end
ns._DungeonBossAlert = checkBossAlert

-- Joueur en fantôme : il court vers son corps, l'instance n'est pas finie
local GHOST_KEEP = 30 * 60 -- une instance vide se réinitialise au bout d'une demi-heure
local function isGhost()
  if not UnitIsGhost then return false end
  local ok, g = pcall(UnitIsGhost, "player")
  return ok and not (issecretvalue and issecretvalue(g)) and g == true
end

-- Entrée et sortie d'instance, aile, boss vaincus
local function update(force)
  local parent, zone, iname = parentZone()
  if not parent then
    -- Vraie sortie (pas un changement de zone dehors). En fantôme : boss vaincus, alertes, aile et fermeture gardés
    if state.parent then
      local ghost = isGhost()
      if ns.RunLeave then pcall(ns.RunLeave, ghost) end
      if ghost then state.leftAt = GetTime()
      else
        state.killed, state.closed, state.manual, state.zone = {}, false, false, nil
        state.byHand, state.leftAt = false, nil
      end
    end
    state.zid, state.parent = nil, nil
    if win then win:Hide() end
    if force then ns.Print("Tu n'es pas dans un donjon connu de la base.") end
    return
  end
  -- Nouvelle instance : on repart de zéro (boss vaincus, fenêtre fermée, aile choisie)
  local key = parent .. ":" .. tostring(iname)
  local back = state.leftAt -- retour d'une course au cadavre
  state.leftAt = nil
  if state.zone ~= key or (back and GetTime() - back > GHOST_KEEP) then
    state.zone, state.killed, state.closed, state.manual = key, {}, false, false
    state.byHand = false
    state.alerted, state.focus = {}, nil
    state.copy, state.recheck = nil, false
    state.wing = wingFromText(parent, iname) or wingFromText(parent, GetSubZoneText and GetSubZoneText()) or wingBySize(parent) or 1
  elseif back then state.recheck = true end
  state.parent = parent
  state.zid = contentZone()
  if ns.RunEnter then
    -- (course reprise après /reload : les boss déjà vaincus le restent)
    local ok, kept = pcall(ns.RunEnter, key, state.zid)
    for npc in pairs(ok and type(kept) == "table" and kept or {}) do state.killed[npc] = true end
  end
  if force then state.closed, state.byHand = false, true end
  -- Pas d'ouverture seule en entrant (réglage coupé) : seulement sur demande, boss et alertes suivis quand même
  if not ns:Opt("dungeonWindow") and not state.byHand then
    if win then win:Hide() end
    pcall(ns.InstanceContent, ns, state.zid) -- liste et noms des boss préparés maintenant, pas au premier combat
    return
  end
  if state.closed then return end
  win = win or create()
  win:Show()
  ns:RefreshDungeonWindow()
end
ns.UpdateDungeonWindow = function(_, force) update(force) end
ns._DungeonState = state

-- Fenêtre à refaire : tout de suite si elle est affichée, à la fin du combat sinon (rien si elle est cachée :
-- elle se refait à l'ouverture)
local dirty = false
local function refreshSoon()
  dirty = true
  if not (InCombatLockdown and InCombatLockdown()) and win and win:IsShown() then dirty = false; ns:RefreshDungeonWindow() end
end

-- Retour d'une course au cadavre : si l'instance a été réinitialisée entre-temps, ses boss sont de nouveau en vie. Le
-- GUID d'une créature dit dans quelle copie de l'instance on est (5e partie) ; contrôlé une fois par retour.
local function checkCopy(unit)
  if state.copy and not state.recheck then return end
  local guid = ns.SafeGUID and ns.SafeGUID(unit)
  if not guid then return end
  local kind, _, _, _, copy = strsplit("-", guid)
  if kind ~= "Creature" or not copy then return end
  local other = state.recheck and state.copy and state.copy ~= copy
  if ns.RunCopy and ns.RunCopy(copy) then other = true end
  if ns.InstanceCopySeen then ns.InstanceCopySeen(copy) end
  state.copy, state.recheck = copy, false
  if other then
    state.killed, state.alerted, state.focus = {}, {}, nil
    refreshSoon()
  end
end

-- Boss ou monstre propre à une aile, vu (barre de vie), ciblé ou survolé : bascule sur son aile (sauf choix fait à
-- la main). Le Pic Rochenoire n'a qu'une carte pour ses deux parties : seuls ses occupants disent où l'on est.
local function checkUnit(unit)
  if not state.parent then return end
  checkCopy(unit)
  if state.manual then return end
  local list = wings(state.parent)
  local npc = list and npcOf(unit)
  if not npc then return end
  local wz = ns.WingOfCreature and ns.WingOfCreature(state.parent, npc)
  if not wz then return end
  for n, w in ipairs(list) do
    if w.zid == wz and state.wing ~= n then
      state.wing = n; state.zid = contentZone() -- suivie même sans fenêtre (alertes)
      refreshSoon()
    end
  end
end

-- Boss vaincus : fin de rencontre réussie (nom du boss) et boss mort en cible ou au survol.
-- (Pas de journal de combat : le jeu interdit aux addons de s'y abonner et bloque l'addon qui essaie.)
local function markKilled(npc)
  if not npc or state.killed[npc] then return end
  state.killed[npc] = true
  if ns.RunBoss then pcall(ns.RunBoss, npc, ns.WingOfCreature and ns.WingOfCreature(state.parent, npc) or state.zid) end
  refreshSoon()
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
  -- Toutes les ailes (index seul, aucun gain recalculé en plein combat)
  local index = ns.InstanceIndex and ns:InstanceIndex() or {}
  for _, w in ipairs(wings(state.parent) or { { zid = state.parent } }) do
    for npc in pairs(index[w.zid] and index[w.zid].bosses or {}) do
      local n = ns.NpcName(npc)
      if n and fold(n) == f then markKilled(npc) end
    end
  end
end
ns._DungeonKilledByName = killedByName

-- Spé changée (talents lus après l'entrée dans l'instance, double spé, choix dans la fenêtre de l'addon) : gains
-- recalculés pour la nouvelle spé, une fois les caches de l'addon remis à zéro (hors combat)
local function specChanged()
  if not (win and win:IsShown() and C_Timer) then return end
  C_Timer.After(1.5, function()
    if not (win and win:IsShown()) then return end
    if InCombatLockdown and InCombatLockdown() then dirty = true return end
    local _, key = ns:GetProfile()
    if key ~= state.profileKey then ns:RefreshDungeonWindow() end
  end)
end
ns._DungeonSpecChanged = specChanged

local ev = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_ENTERING_WORLD", "ZONE_CHANGED_NEW_AREA", "PLAYER_TARGET_CHANGED", "UPDATE_MOUSEOVER_UNIT",
  "ENCOUNTER_END", "BOSS_KILL", "PLAYER_EQUIPMENT_CHANGED", "PLAYER_REGEN_ENABLED", "PLAYER_TALENT_UPDATE",
  "CHARACTER_POINTS_CHANGED", "ACTIVE_TALENT_GROUP_CHANGED", "PLAYER_SPECIALIZATION_CHANGED", "NAME_PLATE_UNIT_ADDED" }) do
  pcall(ev.RegisterEvent, ev, e)
end
ev:SetScript("OnEvent", function(_, e, a1, a2, a3, a4, a5)
  if e == "PLAYER_TALENT_UPDATE" or e == "CHARACTER_POINTS_CHANGED" or e == "ACTIVE_TALENT_GROUP_CHANGED"
    or e == "PLAYER_SPECIALIZATION_CHANGED" then
    specChanged()
  elseif e == "PLAYER_ENTERING_WORLD" or e == "ZONE_CHANGED_NEW_AREA" then
    if C_Timer and C_Timer.After then C_Timer.After(2, function() pcall(update) end) else pcall(update) end
  elseif e == "PLAYER_TARGET_CHANGED" then pcall(checkUnit, "target"); pcall(deadUnit, "target"); pcall(checkBossAlert, "target")
  elseif e == "UPDATE_MOUSEOVER_UNIT" then pcall(checkUnit, "mouseover"); pcall(deadUnit, "mouseover"); pcall(checkBossAlert, "mouseover")
  elseif e == "NAME_PLATE_UNIT_ADDED" then if state.parent and ns.isStr(a1) then pcall(checkUnit, a1) end
  elseif e == "ENCOUNTER_END" then
    if a5 == 1 then
      local npc = ns.isNum(a1) and ns.ENCOUNTER_BOSS and ns.ENCOUNTER_BOSS[a1]
      if npc and state.parent then pcall(markKilled, npc) else pcall(killedByName, a2) end
    end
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
end)
