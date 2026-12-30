-- FORGEVER — Barre des points de rang JcJ (30/12/2026 : « j'aimerais pouvoir suivre les points de rank pvp comme une
-- barre de réputation », « et en passant la souris dessus indiquer combien de victoires/défaites il faut sur un bg (appel
-- aux armes ou pas) pour passer le rank suivant »).
-- Une fine barre à l'écran, comme celle d'une réputation suivie : « Rang 12 · Général — 1300 / 2650 ». Au survol : les
-- points qui manquent, et le nombre de victoires ou de défaites qu'il faut encore, hors appel aux armes et pendant.
-- Les points du rang : ceux du panneau JcJ du jeu (ns:PvPInfo, faction n° 2800). Les points d'une partie : ceux de tes
-- parties notées, sinon les chiffres relevés (ns.BGGamePoints, Parties.lua) ; un chiffre jamais vu n'est pas inventé.
-- Posée au-dessus des barres de suivi du jeu ; elle se déplace à la souris, un clic droit la remet à sa place.
local ADDON, ns = "FORGEVER", FORGEVER_NS
local FrEn = ns.FrEn
local function num(v) return ns.isNum(v) and v or nil end
local function int(v) return ns.BigNum and ns.BigNum(v) or tostring(v) end

local W, H = 560, 13
local COLOR = { 0.86, 0.42, 0.1 } -- (l'orange de l'honneur : ni le vert d'une réputation, ni le violet de l'expérience)
local bar

-- Où en est le rang : { rank, name, cur, max, left, top (rang maximum), room (points encore possibles cette semaine, nil :
-- pas de plafond connu) } ; nil tant que le jeu ne donne pas les points
local function state()
  -- (lu à la source, sans tout le reste de ns:PvPInfo : la barre se redessine à chaque point gagné)
  local info = ns.PvPProgression and ns:PvPProgression()
  local rank = info and num(ns:PvPRank())
  if not rank then return nil end
  local okF, fac = pcall(UnitFactionGroup or function() end, "player")
  local okN, name = pcall(ns.PvPRankTitle, ns, rank, okF and fac == "Horde", true)
  local st = { rank = rank, name = okN and ns.isStr(name) and name ~= "" and name or nil,
    cur = num(info.renownReputationEarned) or 0, max = num(info.renownLevelThreshold) or 0 }
  st.top = st.max <= 0 -- (0 : rang maximum)
  st.left = st.top and 0 or math.max(0, st.max - st.cur)
  local week = num(info.currentWeekProgressiveMaxLevel)
  if week and week > 0 then st.room = math.max(0, ns:PvPRankTotal(week) - (ns:PvPRankTotal(rank) + st.cur)) end
  return st
end
ns.PvPRankState = state

-- Parties qu'il faut encore pour le rang suivant : { { key, call, win, pts, games (nil : chiffre jamais vu) } × 4 }
local function needs(left)
  local g = ns.BGGamePoints and ns.BGGamePoints() or {}
  local out = {}
  for _, k in ipairs({ "w", "l", "wc", "lc" }) do
    local pts = num(g[k])
    out[#out + 1] = { key = k, call = k == "wc" or k == "lc", win = k == "w" or k == "wc", pts = pts,
      games = pts and pts > 0 and math.ceil(left / pts) or nil }
  end
  return out
end
ns.PvPRankNeeds = needs

local function label(st)
  local who = FrEn("Rang ", "Rank ") .. st.rank .. (st.name and " · " .. st.name or "")
  if st.top then return who .. "  —  " .. FrEn("rang maximum", "highest rank") end
  return who .. "  —  " .. st.cur .. " / " .. st.max -- (écrit comme le panneau JcJ du jeu : « 1300 / 2650 »)
end
local function gamesText(n, win)
  if win then return n .. " " .. (n > 1 and FrEn("victoires", "wins") or FrEn("victoire", "win")) end
  return n .. " " .. (n > 1 and FrEn("défaites", "losses") or FrEn("défaite", "loss"))
end
-- Les lignes de l'infobulle : { { texte, r, g, b }, … } (tests : ns._RankBarTip)
local function tipLines(st)
  local t = {}
  local function add(s, r, g, b) t[#t + 1] = { s, r or 1, g or 1, b or 1 } end
  add(FrEn("Rang ", "Rank ") .. st.rank .. (st.name and " · " .. st.name or ""), 1, 0.82, 0)
  if st.top then
    add(FrEn("Rang maximum atteint.", "Highest rank reached."))
    return t
  end
  add(FrEn("Points de rang : ", "Rank points: ") .. int(st.cur) .. " / " .. int(st.max))
  add(string.format(FrEn("Encore %s points pour le rang %d.", "%s points to go for rank %d."), int(st.left), st.rank + 1), 0.4, 1, 0.4)
  if st.left > 0 then
    local n = needs(st.left)
    for _, call in ipairs({ false, true }) do
      add(" ")
      add(call and FrEn("Pendant l'appel aux armes", "During the call to arms") or FrEn("Sur un champ de bataille, hors appel aux armes", "In a battleground, outside the call to arms"), 1, 0.82, 0)
      for _, x in ipairs(n) do
        if x.call == call then
          if x.games then add("  " .. gamesText(x.games, x.win) .. "  |cff9d9d9d(" .. x.pts .. FrEn(" points chacune", " points each") .. ")|r")
          else add("  " .. (x.win and FrEn("Victoire", "Win") or FrEn("Défaite", "Loss")) .. FrEn(" : points pas encore relevés", ": points not seen yet"), 0.62, 0.62, 0.62) end
        end
      end
    end
    add(" ")
    add(FrEn("La vallée d'Alterac ne rapporte aucun point de rang.", "Alterac Valley gives no rank points."), 0.62, 0.62, 0.62)
    if st.room and st.room < st.left then
      add(st.room > 0 and string.format(FrEn("Plafond de la semaine : encore %s points possibles d'ici la remise à zéro.", "Weekly cap: %s more points possible before the reset."), int(st.room))
        or FrEn("Plafond de la semaine atteint : plus aucun point d'ici la remise à zéro.", "Weekly cap reached: no more points before the reset."), 1, 0.65, 0.3)
    end
  end
  add(" ")
  add(FrEn("Clic : ouvrir la page JcJ · glisser : déplacer · clic droit : remettre à sa place", "Click: open the PvP page · drag: move · right-click: back to its place"), 0.6, 0.6, 0.6)
  return t
end
ns._RankBarTip = tipLines

-- Sa place : celle choisie à la souris, sinon juste au-dessus des barres de suivi du jeu (expérience, réputation)
local function place(f)
  f:ClearAllPoints()
  local pos = ns.db and ns.db.rankBarPos
  if type(pos) == "table" and num(pos[1]) and num(pos[2]) then
    f:SetSize(W, H)
    pcall(f.SetFrameStrata, f, "MEDIUM"); pcall(f.SetFrameLevel, f, 20)
    f:SetPoint("CENTER", UIParent, "BOTTOMLEFT", pos[1], pos[2])
    f.host = false
    return
  end
  -- (31/12/2026, captures : choix « dans l'emplacement du bas ») l'emplacement des barres de suivi du jeu : dedans quand
  -- le jeu n'y montre aucune barre, juste au-dessus quand il en montre une (l'emplacement du dessus est alors libre)
  local function busy(c)
    local bars = rawget(c, "bars")
    if type(bars) ~= "table" then return true end
    for _, b in pairs(bars) do if type(b) == "table" and b.IsShown and b:IsShown() then return true end end
    return false
  end
  local host, inside
  for _, name in ipairs({ "MainStatusTrackingBarContainer", "SecondaryStatusTrackingBarContainer" }) do
    local c = _G[name]
    if type(c) == "table" and c.IsShown and c:IsShown() then
      if not host and not busy(c) then host, inside = c, true
      elseif not inside then host = c end
    end
  end
  -- (31/12/2026, captures : la barre n'est toujours pas dans la bande) relevé des barres de suivi du jeu, lu dans la
  -- sauvegarde pour la caler sur leurs vraies places ; rien n'est montré au joueur
  if ns.db then
    local pr = { ui = { num(UIParent:GetWidth()) or 0, num(UIParent:GetHeight()) or 0 }, zone = (IsInInstance and select(2, IsInInstance())) or "" }
    for _, name in ipairs({ "MainStatusTrackingBarContainer", "SecondaryStatusTrackingBarContainer", "StatusTrackingBarManager", "MainMenuBar", "MainActionBar", "MultiBarBottomLeft", "MultiBarBottomRight" }) do
      local c = _G[name]
      if type(c) == "table" and c.GetRect then
        local ok, l, bt, w, h = pcall(c.GetRect, c)
        local e = { shown = c.IsShown and c:IsShown() and true or false, rect = ok and { num(l) or -1, num(bt) or -1, num(w) or -1, num(h) or -1 } or false,
          scale = c.GetEffectiveScale and num(c:GetEffectiveScale()) or -1, strata = c.GetFrameStrata and c:GetFrameStrata() or "", level = c.GetFrameLevel and num(c:GetFrameLevel()) or -1,
          idx = tostring(rawget(c, "shownBarIndex")), bars = {} }
        local bars = rawget(c, "bars")
        if type(bars) == "table" then
          for k, bar in pairs(bars) do
            if type(bar) == "table" and bar.IsShown then
              local okB, bl, bb, bw, bh = pcall(bar.GetRect, bar)
              e.bars[#e.bars + 1] = { k = tostring(k), shown = bar:IsShown() and true or false, rect = okB and { num(bl) or -1, num(bb) or -1, num(bw) or -1, num(bh) or -1 } or false }
            end
          end
        end
        pr[name] = e
      end
    end
    ns.db.rankBarProbe = ns.db.rankBarProbe or {}
    ns.db.rankBarProbe[pr.zone == "pvp" and "bg" or "world"] = pr
  end
  local hw = host and num(host:GetWidth())
  f:SetSize(hw and hw > 100 and hw or W, H)
  f.host = host or false
  -- (30/12/2026, capture : la barre passait sous le décor de la barre d'action du jeu, remplissage invisible et texte à
  -- moitié caché) dessinée au-dessus de ce décor, comme les barres de suivi du jeu
  local lvl = host and num(host:GetFrameLevel()) or 0
  pcall(f.SetFrameStrata, f, host and ns.isStr(host:GetFrameStrata()) and host:GetFrameStrata() ~= "" and host:GetFrameStrata() or "MEDIUM")
  pcall(f.SetFrameLevel, f, math.min(9000, lvl + 20))
  f.inside = inside or false
  local ok = host and (inside and pcall(f.SetPoint, f, "CENTER", host, "CENTER", 0, 0) or not inside and pcall(f.SetPoint, f, "BOTTOM", host, "TOP", 0, 2))
  if not ok then f:SetPoint("BOTTOM", UIParent, "BOTTOM", 0, 40) end
end

local function build()
  local f = CreateFrame("Button", "FORGEVERRankBar", UIParent)
  f.host, f.st, f.moving, f.inside = false, false, false, false
  f:SetFrameStrata("MEDIUM"); f:SetSize(W, H)
  f:SetMovable(true); f:SetClampedToScreen(true)
  f:RegisterForClicks("LeftButtonUp", "RightButtonUp"); f:RegisterForDrag("LeftButton")
  -- (un liseré noir, puis le fond sombre : la barre du jeu sans son cadre doré, lisible sur tout décor)
  f.edge = f:CreateTexture(nil, "BACKGROUND", nil, 0); f.edge:SetPoint("TOPLEFT", -1, 1); f.edge:SetPoint("BOTTOMRIGHT", 1, -1); f.edge:SetColorTexture(0, 0, 0, 0.9)
  f.bg = f:CreateTexture(nil, "BACKGROUND", nil, 1); f.bg:SetAllPoints(); f.bg:SetColorTexture(0.08, 0.06, 0.05, 0.85)
  f.sb = CreateFrame("StatusBar", nil, f)
  f.sb:SetAllPoints()
  f.sb:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
  f.sb:SetStatusBarColor(COLOR[1], COLOR[2], COLOR[3])
  f.sb:SetMinMaxValues(0, 1); f.sb:SetValue(0)
  if f.sb.EnableMouse then f.sb:EnableMouse(false) end
  f.t = f.sb:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  f.t:SetPoint("CENTER", 0, 0)
  pcall(f.t.SetShadowOffset, f.t, 1, -1)
  f:SetScript("OnEnter", function(self)
    if not (self.st and GameTooltip) then return end
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    for i, l in ipairs(tipLines(self.st)) do GameTooltip:AddLine(l[1], l[2], l[3], l[4], i > 1) end
    GameTooltip:Show()
  end)
  f:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
  f:SetScript("OnDragStart", function(self) self.moving = true; self:StartMoving() end)
  f:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    self.moving = false
    local x, y = self:GetCenter()
    if ns.db and num(x) and num(y) then ns.db.rankBarPos = { math.floor(x + 0.5), math.floor(y + 0.5) } end
    place(self)
  end)
  f:SetScript("OnClick", function(self, button)
    if button == "RightButton" then
      if ns.db then ns.db.rankBarPos = nil end
      place(self)
    elseif ns._PvpOpen and ns.PageOn and ns.PageOn("pvp") then
      ns:ShowHub("pvp")
    end
  end)
  return f
end

local function draw()
  local on = ns.ConfortOn and ns:ConfortOn("pvpRankBar")
  local st = on and state() or nil
  if not st then
    if bar then bar.st = false; bar:Hide() end
    return
  end
  bar = bar or build()
  bar.st = st
  if not bar.moving then place(bar) end
  bar.sb:SetMinMaxValues(0, st.top and 1 or math.max(1, st.max))
  bar.sb:SetValue(st.top and 1 or math.min(st.cur, st.max))
  bar.t:SetText(label(st))
  bar:Show()
  -- (souris déjà dessus : l'infobulle suit les points qui viennent de tomber)
  if GameTooltip and GameTooltip.IsOwned and GameTooltip:IsOwned(bar) then bar:GetScript("OnEnter")(bar) end
end
ns._RankBar = function() return bar end -- (tests)
ns._RankBarDraw = draw

if ns.ConfortEvent then
  ns.ConfortEvent("pvpRankBar", { "PLAYER_ENTERING_WORLD", "UPDATE_FACTION", "MAJOR_FACTION_RENOWN_LEVEL_CHANGED", "PLAYER_PVP_KILLS_CHANGED", "UPDATE_BATTLEFIELD_STATUS" }, function() draw() end)
end
if ns.ConfortWhen then ns.ConfortWhen("pvpRankBar", function() draw() end) end
