-- FORGEVER — Insigne de ton rang JcJ près de la minicarte (30/12/2026 : « j'aimerais pouvoir suivre les points de rank
-- pvp », « en passant la souris dessus indiquer combien de victoires/défaites il faut sur un bg (appel aux armes ou pas)
-- pour passer le rank suivant » ; 31/12/2026 : la barre retirée, « on peut remettre sous forme de l'icône de rank actuelle
-- avec les infos qu'il y avait », « à droite de la lettre de courrier »).
-- L'insigne de ton rang, à droite de la lettre du jeu. Au survol : tes points, ceux qui manquent, et le nombre de
-- victoires ou de défaites qu'il faut encore, hors appel aux armes et pendant.
-- Les points du rang : ceux du panneau JcJ du jeu (ns:PvPInfo, faction n° 2800). Les points d'une partie : ceux de tes
-- parties notées, sinon les chiffres relevés (ns.BGGamePoints, Parties.lua) ; un chiffre jamais vu n'est pas inventé.
local ADDON, ns = "FORGEVER", FORGEVER_NS
local FrEn = ns.FrEn
local function num(v) return ns.isNum(v) and v or nil end
local function int(v) return ns.BigNum and ns.BigNum(v) or tostring(v) end

local SIZE = 22
local badge

-- Où en est le rang : { rank, name, cur, max, left, top (rang maximum), room (points encore possibles cette semaine, nil :
-- pas de plafond connu) } ; nil tant que le jeu ne donne pas les points
local function state()
  -- (lu à la source, sans tout le reste de ns:PvPInfo : l'insigne se redessine à chaque point gagné)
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

local function gamesText(n, win)
  if win then return n .. " " .. (n > 1 and FrEn("victoires", "wins") or FrEn("victoire", "win")) end
  return n .. " " .. (n > 1 and FrEn("défaites", "losses") or FrEn("défaite", "loss"))
end
-- Les lignes de l'infobulle : { { texte, r, g, b }, … } (tests : ns._RankBadgeTip)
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
  add(FrEn("Clic : ouvrir la page JcJ", "Click: open the PvP page"), 0.6, 0.6, 0.6)
  return t
end
ns._RankBadgeTip = tipLines

-- Sa place : à droite de la lettre du jeu (même quand il n'y a pas de courrier) ; à défaut, le coin haut gauche de la carte
local function place(f)
  f:ClearAllPoints()
  local mail = ns.MailIconFrame and ns.MailIconFrame()
  local map = _G.Minimap
  f.host = false
  if mail and pcall(f.SetPoint, f, "LEFT", mail, "RIGHT", 4, 0) then f.host = mail
  elseif type(map) == "table" and pcall(f.SetPoint, f, "BOTTOMLEFT", map, "TOPLEFT", 40, 2) then f.host = map
  else f:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -180, -30) end
  -- (devant tout ce qui touche à la minicarte, comme la lettre)
  pcall(f.SetFrameStrata, f, "MEDIUM")
  local okL, lm = pcall(function() return map:GetFrameLevel() end)
  pcall(f.SetFrameLevel, f, (okL and num(lm) or 1) + 20)
end

local function build()
  local f = CreateFrame("Button", "FORGEVERRankBadge", type(_G.Minimap) == "table" and _G.Minimap or UIParent)
  f.host, f.st, f.rank = false, false, false
  f:SetSize(SIZE, SIZE)
  f:RegisterForClicks("LeftButtonUp")
  f.icon = f:CreateTexture(nil, "ARTWORK"); f.icon:SetAllPoints()
  f.glow = f:CreateTexture(nil, "HIGHLIGHT"); f.glow:SetAllPoints(); f.glow:SetTexture("Interface\\Buttons\\ButtonHilight-Square")
  if f.glow.SetBlendMode then f.glow:SetBlendMode("ADD") end
  f:SetScript("OnEnter", function(self)
    if not (self.st and GameTooltip) then return end
    GameTooltip:SetOwner(self, "ANCHOR_BOTTOMLEFT")
    for i, l in ipairs(tipLines(self.st)) do GameTooltip:AddLine(l[1], l[2], l[3], l[4], i > 1) end
    GameTooltip:Show()
  end)
  f:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
  f:SetScript("OnClick", function()
    if ns._PvpOpen and ns.PageOn and ns.PageOn("pvp") then ns:ShowHub("pvp") end
  end)
  return f
end

local function draw()
  local on = ns.ConfortOn and ns:ConfortOn("pvpRankIcon")
  local st = on and state() or nil
  if not st then
    if badge then badge.st = false; badge:Hide() end
    return
  end
  badge = badge or build()
  badge.st, badge.rank = st, st.rank
  place(badge)
  local okF, fac = pcall(UnitFactionGroup or function() end, "player")
  ns.PvPBadge(badge.icon, st.rank, okF and fac == "Horde")
  badge:Show()
  -- (souris déjà dessus : l'infobulle suit les points qui viennent de tomber)
  if GameTooltip and GameTooltip.IsOwned and GameTooltip:IsOwned(badge) then badge:GetScript("OnEnter")(badge) end
end
ns._RankBadge = function() return badge end -- (tests)
ns._RankBadgeDraw = draw

if ns.ConfortEvent then
  ns.ConfortEvent("pvpRankIcon", { "PLAYER_ENTERING_WORLD", "UPDATE_FACTION", "MAJOR_FACTION_RENOWN_LEVEL_CHANGED", "PLAYER_PVP_KILLS_CHANGED", "UPDATE_BATTLEFIELD_STATUS", "UPDATE_PENDING_MAIL" }, function() draw() end)
end
if ns.ConfortWhen then ns.ConfortWhen("pvpRankIcon", function() draw() end) end
