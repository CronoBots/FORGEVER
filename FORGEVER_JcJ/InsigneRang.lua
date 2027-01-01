-- FORGEVER — Insigne de ton rang JcJ au bord de la minicarte (30/12/2026 : « j'aimerais pouvoir suivre les points de rank
-- pvp », « en passant la souris dessus indiquer combien de victoires/défaites il faut sur un bg (appel aux armes ou pas)
-- pour passer le rank suivant » ; 31/12/2026 : la barre retirée, « on peut remettre sous forme de l'icône de rank
-- actuelle avec les infos qu'il y avait », puis « comme une icône d'addon autour de la minimap »).
-- Un bouton rond avec l'insigne de ton rang. Au survol : tes points, ceux qui manquent, et le nombre de victoires ou de
-- défaites qu'il faut encore, hors appel aux armes et pendant.
-- Les points du rang : ceux du panneau JcJ du jeu (ns:PvPInfo, faction n° 2800). Les points d'une partie : ceux de tes
-- parties notées, sinon les chiffres relevés (ns.BGGamePoints, Parties.lua) ; un chiffre jamais vu n'est pas inventé.
local ADDON, ns = "FORGEVER", FORGEVER_NS
local FrEn = ns.FrEn
local function num(v) return ns.isNum(v) and v or nil end
local function int(v) return ns.BigNum and ns.BigNum(v) or tostring(v) end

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
  add(FrEn("Clic : ouvrir la page PvP · glisser : déplacer", "Click: open the PvP page · drag: move"), 0.6, 0.6, 0.6)
  return t
end
ns._RankBadgeTip = tipLines

-- Un bouton rond au bord de la minicarte, comme ceux des autres addons (31/12/2026, « avoir le rank pvp comme une icône
-- d'addon autour de la minimap ») : le même anneau que le bouton de FORGEVER, déplaçable en le glissant, rangé avec les
-- autres par la barre des boutons, à la taille réglée pour nos boutons.
local DB_KEY, ANGLE = "minimapRank", 250
local function size(f)
  local s = (ns.Confort and tonumber(ns:Confort("minimapSize")) or 100) / 100
  if f.SetScale and s > 0 then f:SetScale(s) end
  ns.PlaceMinimapButton(f)
end
local function build()
  if not (type(_G.Minimap) == "table" and ns.MakeMinimapButton and ns.db) then return nil end
  if type(ns.db[DB_KEY]) ~= "table" then ns.db[DB_KEY] = { angle = ANGLE } end
  local f = ns.MakeMinimapButton("FORGEVERRankBadge", DB_KEY, ANGLE, "Interface\\PvPRankBadges\\PvPRank01", false) -- (sans masque rond : le jeu refuse de recadrer une image masquée, et l'insigne a déjà sa forme)
  f.st, f.rank = false, false
  f:SetScript("OnEnter", function(self)
    if not (self.st and GameTooltip) then return end
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    for i, l in ipairs(tipLines(self.st)) do GameTooltip:AddLine(l[1], l[2], l[3], l[4], i > 1) end
    GameTooltip:Show()
  end)
  f:SetScript("OnClick", function()
    if ns._PvpOpen and ns.PageOn and ns.PageOn("pvp") then ns:ShowHub("pvp") end
  end)
  ns.minimapRankButton = f -- (Minimap.lua et ConfortMinicarte.lua : taille et place au bord, avec nos autres boutons)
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
  if not badge then return end
  badge.st, badge.rank = st, st.rank
  local okF, fac = pcall(UnitFactionGroup or function() end, "player")
  ns.PvPBadge(badge.icon, st.rank, okF and fac == "Horde")
  size(badge)
  badge:Show()
  -- (souris déjà dessus : l'infobulle suit les points qui viennent de tomber)
  if GameTooltip and GameTooltip.IsOwned and GameTooltip:IsOwned(badge) then badge:GetScript("OnEnter")(badge) end
end
ns._RankBadge = function() return badge end -- (tests)
ns._RankBadgeDraw = draw

if ns.ConfortEvent then
  ns.ConfortEvent("pvpRankIcon", { "PLAYER_ENTERING_WORLD", "UPDATE_FACTION", "MAJOR_FACTION_RENOWN_LEVEL_CHANGED", "PLAYER_PVP_KILLS_CHANGED", "UPDATE_BATTLEFIELD_STATUS" }, function() draw() end)
end
if ns.ConfortWhen then ns.ConfortWhen("pvpRankIcon", function() draw() end) end
