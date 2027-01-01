local _, ns = ...

-- Confort, « Butin du groupe » : fenêtre des jets de butin du groupe. Pour chaque objet joué : ce qu'il te rapporte, qui a
-- pris besoin, cupidité ou passé, les dés, et le gagnant. Elle s'ouvre quand un jet commence et se range toute seule ; les
-- derniers résultats restent consultables. Affichage seulement : les boutons de jet sont ceux du jeu, et le choix le tien.
-- Source : l'historique de butin du jeu (C_LootHistory, documenté ; LootHistory.lua de Blizzard pour l'état des jets).
local KEY, KEEP, AFTER, MAX = "rollWindow", 40, 12, 6
local NEED, OFF, MOG, GREED, NONE, PASS = 0, 1, 2, 3, 4, 5
local ORDER = { [NEED] = 1, [OFF] = 2, [MOG] = 3, [GREED] = 4, [PASS] = 5, [NONE] = 6 }
local ART = { [NEED] = "lootroll-icon-need", [OFF] = "lootroll-icon-need", [MOG] = "lootroll-icon-transmog", [GREED] = "lootroll-icon-greed", [PASS] = "lootroll-icon-pass" }
local WORD = { [NEED] = "Besoin", [OFF] = "Besoin", [MOG] = "Transmo", [GREED] = "Cupidité", [PASS] = "Passe", [NONE] = "Pas encore choisi" }
local drops, win, manual, off, hover = {}, nil, false, 0, false
local function now() return GetTime and GetTime() or 0 end
local function str(v) return ns.isStr(v) and v ~= "" and v or nil end
local function num(v) return ns.isNum(v) and v or nil end
local function color(class) local c = class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]; return c and string.format("%02x%02x%02x", c.r * 255, c.g * 255, c.b * 255) or "ffffff" end
local function who(r) return "|cff" .. color(r.class) .. r.name .. "|r" end
local function art(state, size) return ART[state] and string.format("|A:%s:%d:%d|a", ART[state], size, size) or "" end
local function past() local c = ns.ConfortChar(); c.rolls = c.rolls or {}; return c.rolls end
-- Qualité d'un objet joué : celle du jeu, sinon la couleur de son lien (|cnIQ2: ou |cff1eff00 : vert)
local QCOL = { ["9d9d9d"] = 0, ffffff = 1, ["1eff00"] = 2, ["0070dd"] = 3, a335ee = 4, ff8000 = 5 }
local function quality(link)
  local GetInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo
  local ok, _, _, q = pcall(GetInfo, link)
  if ok and num(q) then return q end
  local iq = tostring(link):match("|cnIQ(%d)")
  if iq then return tonumber(iq) end
  local c = tostring(link):match("|c%x%x(%x%x%x%x%x%x)")
  return c and QCOL[c:lower()]
end
-- « Sans les objets verts » : seulement les objets bleus et mieux (verts, blancs et gris laissés de côté)
local function wanted(link)
  if not ns:ConfortOn("rollNoGreen") then return true end
  local q = quality(link)
  return not (q and q <= 2)
end

-- Ce que l'objet vaut pour toi : gain de ta spé, sinon ce qu'il se vend
local function compute(d)
  d.worth = false
  local i = ns.ItemInfo and ns.ItemInfo(d.link)
  local id = i and i.id or tonumber(d.link:match("item:(%d+)"))
  -- Objet de ta liste de souhaits : une étoile devant
  local star = (id and ns.Wishlist and ns:Wishlist()[id]) and "|cffffd100★|r " or ""
  if star ~= "" then
    local ok, gain = pcall(ns.UpgradeGain, ns, d.link)
    d.gain = ok and gain and gain > 0.05 and gain or d.gain
    d.worth = star .. (d.gain and string.format("|cff1eff00+%.1f|r", d.gain) or "|cffffd100souhait|r")
    return d.worth
  end
  if i and i.loc and (ns.LOC_SLOTS[i.loc] or ns.MH_LOCS[i.loc] or ns.OH_LOCS[i.loc] or ns.TWOH_LOCS[i.loc]) and not (i.db and not ns:CanWear(i.db)) then
    local ok, gain = pcall(ns.UpgradeGain, ns, d.link)
    if ok and gain and gain > 0.05 then d.gain, d.worth = gain, string.format("|cff1eff00+%.1f|r", gain); return d.worth end
  end
  local ok, v = pcall(function() return ns:AHValue(id, d.link) or ns:VendorSellPrice(id) end)
  if ok and num(v) and v > 0 then d.worth = ns.MoneyShort(v) end
  return d.worth
end
local function worth(d)
  if d.worth ~= nil then return d.worth end
  local v = compute(d)
  -- (objet pas encore chargé par le jeu : la valeur est refaite au dessin suivant, au lieu de rester vide pour tout le jet)
  local ok, name = pcall((C_Item and C_Item.GetItemInfo) or GetItemInfo, d.link)
  if not (ok and name) then d.worth = nil end
  return v
end

-- Un jet lu dans le jeu
-- L'objet du lien, sans son nom (le nom peut arriver plus tard)
local function body(link) return tostring(link):match("item:[%-%d:]+") or link end
local function read(enc, key)
  local ok, i = pcall(function() return C_LootHistory.GetSortedInfoForDrop(enc, key) end)
  if not (ok and type(i) == "table" and str(i.itemHyperlink)) then return end
  local id = enc .. ":" .. key
  local d = drops[id]
  -- Même numéro repris pour un autre objet, ou pour un jet lancé après la fin du précédent (donjon refait) : une fiche neuve
  local start = num(i.startTime)
  if d and (body(d.link) ~= body(i.itemHyperlink) or d.done and start and d.start and d.len and start > d.start + d.len) then d = nil end
  d = d or { id = id, at = now(), link = i.itemHyperlink }
  drops[id] = d
  if d.link ~= i.itemHyperlink then d.link, d.worth, d.gain = i.itemHyperlink, nil, nil end
  d.rolls, d.n, d.start, d.len = {}, {}, num(i.startTime), num(i.duration)
  local waiting = 0
  for _, r in ipairs(type(i.rollInfos) == "table" and i.rollInfos or {}) do
    local st = num(r.state) or NONE
    if str(r.playerName) then d.rolls[#d.rolls + 1] = { name = r.playerName, class = str(r.playerClass), state = st, roll = num(r.roll), me = r.isSelf == true } end
    d.n[st == OFF and NEED or st] = (d.n[st == OFF and NEED or st] or 0) + 1
    if st == NONE then waiting = waiting + 1 end
  end
  table.sort(d.rolls, function(a, b)
    if ORDER[a.state] ~= ORDER[b.state] then return (ORDER[a.state] or 9) < (ORDER[b.state] or 9) end
    if (a.roll or -1) ~= (b.roll or -1) then return (a.roll or -1) > (b.roll or -1) end
    return a.name < b.name
  end)
  d.waiting = waiting
  local w = type(i.winner) == "table" and i.winner or nil
  d.winner = w and str(w.playerName) and { name = w.playerName, class = str(w.playerClass), state = num(w.state) or NEED, roll = num(w.roll), me = w.isSelf == true } or nil
  d.passed = i.allPassed == true
  if (d.winner or d.passed) and not d.done then
    d.done = now()
    if d.winner then
      table.insert(past(), 1, { l = d.link, w = d.winner.name, c = d.winner.class, s = d.winner.state, r = d.winner.roll, me = d.winner.me or nil, t = ns.ServerNow(),
        z = str(GetRealZoneText and GetRealZoneText()) })
      while #past() > KEEP do table.remove(past()) end
    end
  end
  return d
end

---------------------------------------------------------------------------
-- La fenêtre
---------------------------------------------------------------------------
local ROW, W = 40, 318
local draw
local function tip(r)
  local d = r.d
  if not d then return end
  GameTooltip:SetOwner(r, "ANCHOR_RIGHT", 6, 0)
  if not pcall(GameTooltip.SetHyperlink, GameTooltip, d.link) then GameTooltip:SetText(d.link) end
  local id = tonumber(tostring(d.link):match("item:(%d+)"))
  if id and ns.IsTierToken and ns.IsTierToken(id) then ns.TrAdd(GameTooltip, "Clic : son ensemble", 1, 0.82, 0) end
  if d.rolls and #d.rolls > 0 then
    GameTooltip:AddLine(" ")
    for _, x in ipairs(d.rolls) do GameTooltip:AddDoubleLine(art(x.state, 14) .. " " .. who(x), x.roll and tostring(x.roll) or ns.Tr(WORD[x.state] or ""), 1, 1, 1, 0.85, 0.85, 0.85) end
  elseif d.when then GameTooltip:AddLine(" "); GameTooltip:AddLine(d.when, 0.7, 0.72, 0.78) end
  GameTooltip:Show()
end
local function makeRow(w, i)
  local r = CreateFrame("Button", nil, w)
  r:SetSize(W - 16, ROW); r:SetPoint("TOPLEFT", 8, -30 - (i - 1) * ROW); r:RegisterForClicks("LeftButtonUp")
  r.d = false
  r.hl = r:CreateTexture(nil, "BACKGROUND"); r.hl:SetAllPoints(); r.hl:SetColorTexture(1, 1, 1, 0.07); r.hl:Hide()
  r.mine = r:CreateTexture(nil, "BACKGROUND", nil, -1); r.mine:SetAllPoints(); r.mine:SetColorTexture(0.12, 1, 0, 0.10); r.mine:Hide()
  r.edge = r:CreateTexture(nil, "ARTWORK"); r.edge:SetSize(32, 32); r.edge:SetPoint("LEFT", 3, 0); r.edge:SetTexture("Interface\\Buttons\\WHITE8x8")
  r.icon = r:CreateTexture(nil, "ARTWORK", nil, 1); r.icon:SetSize(30, 30); r.icon:SetPoint("CENTER", r.edge); r.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  r.worth = ns.ConfortText(r, "bold", 12); r.worth:SetPoint("TOPRIGHT", -4, -5); r.worth:SetJustifyH("RIGHT")
  r.name = ns.ConfortText(r, "medium", 13); r.name:SetPoint("TOPLEFT", r.edge, "TOPRIGHT", 8, 0); r.name:SetPoint("RIGHT", r.worth, "LEFT", -8, 0)
  r.side = ns.ConfortText(r, "medium", 12); r.side:SetPoint("BOTTOMRIGHT", -4, 6); r.side:SetJustifyH("RIGHT")
  r.sub = ns.ConfortText(r, "regular", 12); r.sub:SetPoint("BOTTOMLEFT", r.edge, "BOTTOMRIGHT", 8, 1); r.sub:SetPoint("RIGHT", r.side, "LEFT", -8, 0)
  r.bar = r:CreateTexture(nil, "ARTWORK"); r.bar:SetTexture("Interface\\Buttons\\WHITE8x8"); r.bar:SetHeight(2); r.bar:SetPoint("BOTTOMLEFT", r.edge, "BOTTOMRIGHT", 8, -3); r.bar:Hide()
  r:SetScript("OnEnter", function(self) hover = true; self.hl:Show(); tip(self) end)
  r:SetScript("OnLeave", function(self) hover = false; self.hl:Hide(); GameTooltip:Hide() end)
  r:SetScript("OnClick", function(self) -- comme partout dans le jeu : Maj pour le lier, Ctrl pour l'essayer
    if not self.d then return end
    -- Jeton de palier : clic simple, son ensemble (Jetons.lua)
    local id = tonumber(tostring(self.d.link):match("item:(%d+)"))
    local plain = not ((IsShiftKeyDown and IsShiftKeyDown()) or (IsControlKeyDown and IsControlKeyDown()) or (IsAltKeyDown and IsAltKeyDown()))
    if plain and id and ns.IsTierToken and ns.IsTierToken(id) then ns.OpenTokenSets(id) return end
    if HandleModifiedItemClick then pcall(HandleModifiedItemClick, self.d.link) end
  end)
  return r
end
local function close() manual, off = false, 0; for _, d in pairs(drops) do d.hide = true end; if win then win:Hide() end end

-- Accrochée à la fenêtre du donjon (DungeonWindow.lua), comme dans OneForAll où les jets pendent sous le suivi de ses
-- donjons : dessous, au-dessus, à droite ou à gauche, du côté opposé s'il n'y a pas la place à l'écran. Fenêtre du
-- donjon fermée : la place où tu l'as mise. La glisser près d'un bord de la fenêtre du donjon l'y accroche (26 points),
-- ailleurs elle reste où tu la poses.
local DOCK = { bottom = { "TOP", "BOTTOM", 0, -2 }, top = { "BOTTOM", "TOP", 0, 2 }, right = { "TOPLEFT", "TOPRIGHT", 2, 0 }, left = { "TOPRIGHT", "TOPLEFT", -2, 0 } }
local FLIP = { bottom = "top", top = "bottom", right = "left", left = "right" }
local SNAP = 26
local dockedTo -- « côté » où la fenêtre est accrochée en ce moment, ou false (sa place libre)
local function dungeonFrame()
  local d = rawget(_G, "WFODungeonFrame")
  return type(d) == "table" and d.IsShown and d:IsShown() and d or nil
end
-- Bords d'un cadre en points d'écran (les deux fenêtres n'ont pas la même taille réglée)
local function edges(f)
  local s = num(f:GetEffectiveScale())
  if not s or s <= 0 then s = 1 end
  local l, r, t, b = num(f:GetLeft()), num(f:GetRight()), num(f:GetTop()), num(f:GetBottom())
  if not (l and r and t and b) then return nil end
  return l * s, r * s, t * s, b * s
end
-- Le côté voulu, ou l'opposé quand la fenêtre des jets sortirait de l'écran
local function roomFor(w, d, side)
  local dl, dr, dt, db = edges(d)
  local sw, sh = num(UIParent:GetWidth()), num(UIParent:GetHeight())
  local us = num(UIParent:GetEffectiveScale()) or 1
  local ws = num(w:GetEffectiveScale()) or 1
  local ww, wh = (num(w:GetWidth()) or 0) * ws, (num(w:GetHeight()) or 0) * ws
  if not (dl and sw and sh) then return side end
  sw, sh = sw * us, sh * us
  local fits = { bottom = db - wh >= 0, top = dt + wh <= sh, right = dr + ww <= sw, left = dl - ww >= 0 }
  if fits[side] == false and fits[FLIP[side]] then return FLIP[side] end
  return side
end
local function freePlace(w)
  local p = ns.db.confortPos and ns.db.confortPos.jets
  w:ClearAllPoints()
  if type(p) == "table" and p[1] then w:SetPoint(p[1], UIParent, p[2] or p[1], p[3] or 0, p[4] or 0)
  else w:SetPoint("RIGHT", UIParent, "RIGHT", -260, 60) end
end
-- Appelée à chaque dessin (4 fois par seconde fenêtre ouverte) : ne bouge la fenêtre que si sa place change
local function place(w)
  local want = ns:Confort("rollDock")
  local d = DOCK[want] and dungeonFrame()
  local side = d and roomFor(w, d, want) or false
  if side == dockedTo then return end
  dockedTo = side
  if not side then freePlace(w) return end
  local a = DOCK[side]
  w:ClearAllPoints(); w:SetPoint(a[1], d, a[2], a[3], a[4])
end
-- Lâchée près d'un bord de la fenêtre du donjon : accrochée de ce côté ; ailleurs : libre, à cet endroit (déjà noté par
-- la fenêtre elle-même)
local function dropped(w)
  local d = dungeonFrame()
  local side, best
  if d then
    local wl, wr, wt, wb = edges(w)
    local dl, dr, dt, db = edges(d)
    if wl and dl then
      local gap = SNAP * (num(UIParent:GetEffectiveScale()) or 1)
      local across = wr > dl and wl < dr -- (l'une au-dessus de l'autre)
      local along = wt > db and wb < dt -- (côte à côte)
      local tries = { bottom = across and math.abs(wt - db), top = across and math.abs(wb - dt), right = along and math.abs(wl - dr), left = along and math.abs(wr - dl) }
      for s, dist in pairs(tries) do if dist and dist <= gap and (not best or dist < best) then side, best = s, dist end end
    end
  end
  dockedTo = nil
  ns:SetConfort("rollDock", side or "free")
  place(w)
end
local function build()
  local w = ns.ConfortWindow("jets", W, 80, 0, close, { "RIGHT", -260, 60 })
  dockedTo = false
  w:HookScript("OnDragStop", dropped)
  w.title:SetText("Jets de butin"); w.rows = {}
  w.none = ns.ConfortText(w, "regular", 12); w.none:SetPoint("TOPLEFT", 12, -38); w.none:SetText("Aucun jet pour l'instant. Les prochains s'afficheront ici.")
  w:EnableMouseWheel(true)
  w:SetScript("OnMouseWheel", function(_, dir) if manual then off = math.max(0, off - dir); draw() end end)
  w:SetScript("OnUpdate", function(self, e)
    self.wait = (tonumber(self.wait) or 0) + e
    -- (fenêtre ouverte à la demande, ou résultats gardés « jusqu'à la fermeture », sans jet en cours : rien ne bouge
    -- d'un quart de seconde à l'autre, elle est relue toutes les 2 s ; un jet qui arrive la redessine tout de suite)
    if self.wait >= (self.still and 2 or 0.25) then self.wait = 0; draw() end
  end)
  return w
end
-- Les objets à montrer : ceux qu'on joue et les derniers joués ; à la demande, les derniers résultats gardés aussi
local function items()
  local out, t = {}, now()
  local after = tonumber(ns:Confort("rollDelay")) or AFTER -- (au choix, Réglages › Butin du groupe)
  local never = after <= 0 -- (« jamais » : les résultats restent jusqu'à ce que tu fermes la fenêtre)
  for _, d in pairs(drops) do
    if (manual or (not d.hide and (hover or not d.done or never or t - d.done < after) and (never or t - d.at < 600))) and wanted(d.link) then out[#out + 1] = d end
  end
  table.sort(out, function(a, b) if a.at ~= b.at then return a.at > b.at end return a.id < b.id end)
  if manual then
    local live = {}
    for _, d in ipairs(out) do if d.winner then live[d.link .. d.winner.name] = true end end
    for _, p in ipairs(past()) do
      if str(p.l) and not live[p.l .. tostring(p.w)] and wanted(p.l) then
        out[#out + 1] = { link = p.l, winner = { name = p.w, class = p.c, state = p.s, roll = p.r, me = p.me }, done = 0, n = {}, rolls = {}, when = (p.z and p.z .. " · " or "") .. ns.Date("%d/%m %H:%M", p.t) }
      end
    end
  end
  return out
end
local function fill(r, d)
  r.d = d
  local GetInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo
  local ok, name, _, q = pcall(GetInfo, d.link)
  local GetIcon = (C_Item and C_Item.GetItemIconByID) or GetItemIcon
  local okI, icon = pcall(GetIcon, tonumber(d.link:match("item:(%d+)")) or 0)
  r.icon:SetTexture(okI and icon or "Interface\\Icons\\INV_Misc_QuestionMark")
  local c = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[ok and num(q) or 1] or { r = 1, g = 1, b = 1 }
  r.edge:SetVertexColor(c.r, c.g, c.b); r.name:SetTextColor(c.r, c.g, c.b)
  ns.SetShownText(r.name, ok and str(name) or d.link:match("%[(.-)%]") or "…")
  ns.SetShownText(r.worth, worth(d) or ""); r.worth:SetTextColor(0.85, 0.85, 0.85)
  r.mine:SetShown(d.winner ~= nil and d.winner.me == true)
  r.sub:SetTextColor(0.75, 0.77, 0.82); r.side:SetTextColor(0.75, 0.77, 0.82)
  local w = d.winner
  if w then
    ns.SetShownText(r.sub, w.me and "|cff1eff00" .. ns.Tr("Il est pour toi") .. "|r" or who(w))
    ns.SetShownText(r.side, art(w.state, 14) .. (w.roll and " " .. w.roll or ""))
  elseif d.passed then r.sub:SetText("Personne n'en veut"); ns.SetShownText(r.side, "")
  else
    local t = {}
    for _, st in ipairs({ NEED, MOG, GREED, PASS }) do if (d.n[st] or 0) > 0 then t[#t + 1] = art(st, 14) .. " " .. d.n[st] end end
    -- Réservé pour ce raid (Reservations.lua, module Guilde : absent s'il est décoché) : les noms d'abord
    local l, playing
    if ns.ReservedBy and ns.ResNames then l, _, playing = ns.ReservedBy(tonumber(d.link:match("item:(%d+)")) or 0) end
    local res = l and playing and "|cffffd100" .. ns.Tr("Réservé par") .. "|r " .. ns.ResNames(l, 2) or nil
    ns.SetShownText(r.sub, res and res .. (#t > 0 and "   " .. table.concat(t, "  ") or "") or #t > 0 and table.concat(t, "   ") or ns.Tr("Personne n'a encore choisi"))
    ns.SetShownText(r.side, d.waiting > 0 and ns.FrEn("encore " .. d.waiting, d.waiting .. " to go") or "")
  end
  -- Temps qui reste pour choisir
  local left
  if not d.done and d.start and d.len and d.len > 0 and C_LootHistory.GetLootHistoryTime then
    local okT, t = pcall(C_LootHistory.GetLootHistoryTime)
    left = okT and num(t) and 1 - (t - d.start) / d.len
  end
  r.bar:SetShown(left ~= nil and left ~= false and left > 0)
  if left and left > 0 then r.bar:SetWidth(math.max(1, (W - 66) * math.min(1, left))); r.bar:SetVertexColor(left < 0.25 and 1 or 0.95, left < 0.25 and 0.35 or 0.78, 0.2, 0.9) end
  r:Show()
end
draw = function()
  local list = items()
  if #list == 0 and not manual then if win then win:Hide() end return end
  win = win or build()
  off = math.max(0, math.min(off, #list - MAX))
  win:Paint()
  for i = 1, MAX do
    local d = list[off + i]
    if d then win.rows[i] = win.rows[i] or makeRow(win, i); fill(win.rows[i], d) elseif win.rows[i] then win.rows[i]:Hide(); win.rows[i].d = false end
  end
  local live = 0
  for _, d in ipairs(list) do if not d.done then live = live + 1 end end
  win.still = live == 0 and (manual or (tonumber(ns:Confort("rollDelay")) or AFTER) <= 0) or false
  win.right:SetText(live > 0 and ns.N(live, "en cours", "en cours") or "")
  win.none:SetShown(#list == 0)
  win:SetHeight(36 + math.max(1, math.min(#list, MAX)) * ROW)
  place(win)
  win:Show()
end

ns.ConfortEvent({ KEY }, { "LOOT_HISTORY_UPDATE_DROP", "LOOT_HISTORY_UPDATE_ENCOUNTER", "LOOT_HISTORY_CLEAR_HISTORY" }, function(event, enc, key)
  if not C_LootHistory then return end
  if event == "LOOT_HISTORY_CLEAR_HISTORY" then drops = {}
  elseif event == "LOOT_HISTORY_UPDATE_DROP" then
    if not (num(enc) and num(key)) then return end
    if not read(enc, key) then return end
  else
    local ok, list = pcall(function() return C_LootHistory.GetSortedDropsForEncounter(enc) end)
    for _, i in ipairs(ok and type(list) == "table" and list or {}) do if num(i.lootListKey) then read(enc, i.lootListKey) end end
  end
  draw()
end)
ns.ConfortWhen(KEY, function(on) if on == false or not ns:ConfortOn(KEY) then close() end end)
ns.ConfortWhen("rollNoGreen", function() if win and win:IsShown() then draw() end end)

---------------------------------------------------------------------------
-- Fenêtre de jet du jeu (Besoin / Cupidité) : une étoile sur un objet de ta liste de souhaits, une flèche sur une
-- amélioration pour ta spé. Affichage seulement : rien n'est écrit sur ses cadres (marques gardées ici), le jet reste
-- le tien. Cadres GroupLootFrame1 à 4 du jeu ; frame.rollID est posé avant leur affichage (GroupLootFrame.lua).
---------------------------------------------------------------------------
local rollMarks = setmetatable({}, { __mode = "k" }) -- cadre du jeu → { star, arrow, id }
local function rollLink(id)
  if GetLootRollItemLink then
    local ok, l = pcall(GetLootRollItemLink, id)
    if ok and str(l) then return l end
  end
  if C_TooltipInfo and C_TooltipInfo.GetLootRollItem then
    local ok, d = pcall(C_TooltipInfo.GetLootRollItem, id)
    if ok and type(d) == "table" and str(d.hyperlink) then return d.hyperlink end
  end
end
-- Amélioration pour ta spé, et objet que tu peux porter (même règle que le conseil aux jets, Extras.lua)
local function rollUpgrade(id, link)
  if not (ns.IsUpgrade and ns.GetEquipLoc) then return false end
  local i = ns.ItemInfo and ns.ItemInfo(link)
  local loc = (i and i.loc) or ns.GetEquipLoc(link)
  if not (loc and (ns.LOC_SLOTS[loc] or ns.MH_LOCS[loc] or ns.OH_LOCS[loc] or ns.TWOH_LOCS[loc])) then return false end
  if i and i.db and not ns:CanWear(i.db) then return false end
  if ns.CanUseRollItem and not ns:CanUseRollItem(id) then return false end
  local ok, up = pcall(ns.IsUpgrade, ns, link)
  return ok and up and true or false
end
local function rollArt(tex, atlas, file)
  if not (ns.GameArt and ns.GameArt(tex, atlas)) then tex:SetTexture(file); tex:Show() end
end
-- Ce que l'objet apporte : à toi (si c'est une amélioration), et à chaque membre du groupe qui a l'addon (d'après
-- l'équipement qu'il partage, comme dans la fenêtre du donjon). Le plus gros gain d'abord
local function whoNeeds(id, link, up)
  local out = {}
  local itemID = tonumber(link:match("item:(%d+)"))
  if up then
    local ok, gain = pcall(ns.UpgradeGain, ns, link)
    if ok and num(gain) and gain > 0.05 then out[#out + 1] = { me = true, gain = gain } end
  end
  local okG, group = pcall(ns.GroupMembersWithAddon, ns)
  for _, g in ipairs(itemID and okG and type(group) == "table" and group or {}) do
    local ok, gain = pcall(ns.MemberUpgrade, ns, g.rec, itemID)
    if ok and num(gain) then out[#out + 1] = { name = g.name, class = g.rec and g.rec.class, gain = gain } end
  end
  table.sort(out, function(a, b) return a.gain > b.gain end)
  return out
end
local WHO_MAX = 4
local function whoText(list)
  local parts, firsts = {}, {}
  local function first(g) return ((ns.ShortName and ns.ShortName(g.name) or g.name):gsub(" .*$", "")) end
  for _, g in ipairs(list) do if not g.me then firsts[first(g)] = (firsts[first(g)] or 0) + 1 end end
  for k, g in ipairs(list) do
    if k > WHO_MAX then parts[#parts + 1] = "|cff9d9d9d+" .. (#list - k + 1) .. "|r" break end
    local name = g.me and "|cffffd100" .. ns.FrEn("Toi", "You") .. "|r"
      or "|cff" .. color(g.class) .. (firsts[first(g)] > 1 and (ns.ShortName and ns.ShortName(g.name) or g.name) or first(g)) .. "|r"
    parts[#parts + 1] = name .. string.format(" |cff33dd55+%.1f|r", g.gain)
  end
  return table.concat(parts, "   ")
end
-- La bande au-dessus de la fenêtre du jet (demandé le 14/12/2026 : « optimiser le cadre avec les jets de besoin
-- cupidité ») : le cadre des infobulles du jeu, posé sur elle et caché avec elle. Le jeu laisse 33 points entre deux jets
-- (100 réservés pour une fenêtre de 67 : GroupLootContainer_Update) : la bande y tient sans rien recouvrir
local function showWho(frame, m, list)
  if #list == 0 or not ns:ConfortOn("rollWho") then if m.who then m.who:Hide() end return end
  if not m.who then
    local w = CreateFrame("Frame", nil, frame, "TooltipBackdropTemplate")
    if ns.Theme and ns.Theme.panel then ns.Theme.panel(w) end -- (style Battle.net)
    w:SetHeight(24); w:EnableMouse(false)
    w:SetPoint("BOTTOM", frame, "TOP", 0, 5) -- (au-dessus de sa bordure, 4 points plus large que le cadre)
    w.text = ns.TrFS(w:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"))
    w.text:SetPoint("CENTER", 0, 0); w.text:SetWordWrap(false)
    m.who = w
  end
  ns.SetShownText(m.who.text, whoText(list))
  local tw = m.who.text:GetStringWidth()
  m.who:SetWidth(math.max(80, math.min(277, (num(tw) or 200) + 20)))
  m.who:Show()
end
local function makeMarks(frame)
  local icon = frame.IconFrame or frame
  local m = {}
  m.star = icon:CreateTexture(nil, "OVERLAY", nil, 7)
  m.star:SetSize(18, 18); m.star:SetPoint("TOPLEFT", icon, "TOPLEFT", -6, 6)
  m.arrow = icon:CreateTexture(nil, "OVERLAY", nil, 7)
  m.arrow:SetSize(18, 18); m.arrow:SetPoint("BOTTOMRIGHT", icon, "BOTTOMRIGHT", 5, -5)
  rollArt(m.star, "PetJournal-FavoritesIcon", "Interface\\Common\\FavoritesIcon")
  rollArt(m.arrow, "bags-greenarrow", "Interface\\Buttons\\UI-MicroStream-Green")
  m.star:Hide(); m.arrow:Hide()
  rollMarks[frame] = m
  return m
end
local markRoll
markRoll = function(frame, again)
  local m = rollMarks[frame]
  local id = ns:ConfortOn("rollMarks") and frame:IsShown() and num(frame.rollID) or nil
  local link = id and rollLink(id)
  local itemID = link and tonumber(link:match("item:(%d+)"))
  local wish = itemID and ns.Wishlist and ns:Wishlist()[itemID] and true or false
  local up = link and rollUpgrade(id, link) or false
  local who = link and ns:ConfortOn("rollWho") and whoNeeds(id, link, up) or {}
  if #who > 0 then m = m or makeMarks(frame) end
  if m then showWho(frame, m, who) end
  if not (wish or up) then
    if m then m.star:Hide(); m.arrow:Hide() end
    -- Objet pas encore connu du client : un seul nouvel essai, s'il s'agit toujours du même jet
    if link and not again and ns.GetItemStatTable and not ns:GetItemStatTable(link) then
      C_Timer.After(0.6, function() if frame.rollID == id then markRoll(frame, true) end end)
    end
    return
  end
  m = m or makeMarks(frame)
  m.star:SetShown(wish); m.arrow:SetShown(up)
end
local rollHooked = false
local function rollFrames()
  local out = {}
  for i = 1, (NUM_GROUP_LOOT_FRAMES or 4) do
    local f = _G["GroupLootFrame" .. i]
    if f and f.HookScript then out[#out + 1] = f end
  end
  return out
end
ns.ConfortWhen({ "rollMarks", "rollWho" }, function(on)
  if on and not rollHooked then
    rollHooked = true
    for _, f in ipairs(rollFrames()) do f:HookScript("OnShow", function(self) markRoll(self) end) end
  end
  for _, f in ipairs(rollFrames()) do markRoll(f) end
end)
ns._RollMarks = rollMarks -- (tests)

-- À la demande : /wfo jets, ou depuis les réglages
function ns:ShowRolls()
  if manual and win and win:IsShown() then close() return end
  manual, off = true, 0
  draw()
end
ns.ConfortDefine("donjons", "Butin du groupe", {
  { key = "rollAdvice", opt = "rollAdvice", label = "Conseil aux jets de butin", desc = "Un mot à l'écran quand l'objet à jouer est une amélioration pour toi." },
  { key = "rollMarks", label = "Étoile et flèche sur les jets", def = false, ofa = "gearValue", ofaDef = true,
    desc = "Sur la fenêtre où tu choisis Besoin ou Cupidité : une étoile pour un objet de ta liste de souhaits, une flèche pour une amélioration." },
  { key = "rollWho", parent = "rollMarks", label = "Le gain, et à qui d'autre il sert", def = true,
    desc = "Au-dessus de la fenêtre du jet : ce que l'objet t'apporte, et aux membres du groupe qui ont l'addon, du plus gros gain au plus petit." },
  { key = KEY, label = "Jets de butin du groupe", def = false, ofa = "runTracker.rollsOn", -- (son module des jets allumé)
    desc = "Qui a pris besoin ou cupidité, les dés, le gagnant, et ce que l'objet t'apporte. La fenêtre se range toute seule.",
    more = { { key = "rollShow", kind = "action", button = "Derniers résultats…", run = function() ns:ShowRolls() end } } },
  { key = "rollNoGreen", parent = KEY, label = "Sans les objets verts", desc = "Seulement les objets bleus et mieux.", def = false,
    ofa = "runTracker.rollsNoGreen" },
  { key = "rollDelay", parent = KEY, kind = "choice", label = "Se range après", desc = "Le temps qu'un résultat reste affiché une fois le jet fini.", def = AFTER,
    options = { { 8, "8 secondes" }, { 12, "12 secondes" }, { 20, "20 secondes" }, { 30, "30 secondes" }, { 0, "Jamais" } },
    -- (reprise : runTracker.rollsHide, de 0 à 30 s, 10 au départ ; 0 = jamais ; sinon le choix le plus proche, le plus long à égalité)
    ofa = "runTracker.rollsHide", ofaDef = 10, fromOfa = function(v)
      v = tonumber(v); if not v then return nil end
      if v <= 0 then return 0 end
      local best
      for _, o in ipairs({ 30, 20, 12, 8 }) do if not best or math.abs(o - v) < math.abs(best - v) then best = o end end
      return best
    end },
  -- (reprise : OneForAllDB.runTracker.dock.rolls = { to = "tracker" ou un autre module, side = "B" / "T" / "R" / "L" },
  -- to absent = libre ; accrochée à ses quêtes, qui sont ici dans la fenêtre du donjon : du même côté)
  { key = "rollDock", parent = KEY, kind = "choice", label = "Accrochée à la fenêtre du donjon", desc = "Quand elle est ouverte. Glisse-la près d'un de ses bords pour l'y accrocher.", def = "free",
    options = { { "free", "Non, là où je la mets" }, { "bottom", "Dessous" }, { "top", "Au-dessus" }, { "right", "À droite" }, { "left", "À gauche" } },
    ofa = "runTracker.dock.rolls", changed = function() dockedTo = nil; if win and win:IsShown() then place(win) end end,
    fromOfa = function(v)
      if type(v) ~= "table" then return nil end
      if not v.to then return "free" end
      return ({ B = "bottom", T = "top", R = "right", L = "left" })[v.side] or "bottom"
    end },
  { key = "raidReserve", hide = function() return ns.Reservations == nil end, label = "Réservations de butin en raid", def = false,
    desc = "Qui a réservé l'objet, dans son infobulle et quand il tombe. Réserver : Guilde › Prochains raids." },
})
ns._Rolls = { drops = function() return drops, win, past() end, draw = function() draw() end, close = close } -- (tests)
