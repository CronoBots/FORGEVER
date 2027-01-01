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

---------------------------------------------------------------------------
-- Rang JcJ moyen de ton groupe (01/01/2027, « en groupe ou raid, est-ce possible de savoir le rank moyen ? »), en petit
-- au-dessus des cadres de groupe du jeu ; au survol, le rang de chacun. Trois sources, de la plus sûre à la moins sûre :
--   1. l'inspection du jeu (NotifyInspect puis GetInspectHonorData, 7e valeur : le rang que montre la page PvP de la
--      fenêtre « Inspecter », Camelot/InspectPVPFrame.lua). Un joueur à la fois, hors combat, jamais pendant que toi ou un
--      autre addon inspectez quelqu'un ;
--   2. la fiche qu'un joueur de FORGEVER partage (classement des joueurs, guilde) ;
--   3. le titre affiché (« Centurion Untel »).
-- Un rang inconnu reste inconnu : il ne compte jamais pour zéro, et la ligne dit sur combien de joueurs elle est calculée.
---------------------------------------------------------------------------
local GAP, AGAIN, TRIES, OLD = 3, 60, 4, 3600 -- (s entre deux demandes ; avant de redemander le même ; essais ; rang à relire)
local seenRank, asks = {}, {} -- { [guid] = { r, at } } ; { [guid] = { n, at } }
local line, pending, loop = nil, false, nil
local cur -- la demande en cours, la nôtre ou celle d'un autre : { guid, at, ready, honor, muddled }
local lastSig = ""
local function safe(v) if v == nil or (issecretvalue and issecretvalue(v)) then return nil end return v end
local function ask(fn, ...) if type(fn) ~= "function" then return nil end local ok, a, b = pcall(fn, ...); if ok then return safe(a), safe(b) end end
local function str(v) return ns.isStr(v) and v ~= "" and v or nil end
local function clock() return GetTime and GetTime() or 0 end
local function rankOk(r) r = num(r); return r and r >= 0 and r <= 14 and r == math.floor(r) and r or nil end
local function wanted()
  if not (ns.ConfortOn and ns:ConfortOn("groupRank")) or not ask(IsInGroup) then return false end
  local _, kind = ask(IsInInstance)
  return kind ~= "pvp" -- (en champ de bataille, le rang moyen de chaque camp est déjà à côté de son logo)
end
local function units()
  local out = {}
  if ask(IsInRaid) then for i = 1, 40 do if ask(UnitExists, "raid" .. i) then out[#out + 1] = "raid" .. i end end
  else out[1] = "player"; for i = 1, 4 do if ask(UnitExists, "party" .. i) then out[#out + 1] = "party" .. i end end end
  return out
end
-- Le rang qu'une fiche partagée donne à ce joueur (« victoires.rang »)
local function sharedRank(full)
  local key = ns.GuildFullName and ns.GuildFullName(full) or full
  local w = ns.db and type(ns.db.world) == "table" and ns.db.world[key]
  local pvp = type(w) == "table" and w.pvp
  if not pvp and ns.GuildMembers then
    local ok, list = pcall(ns.GuildMembers, ns)
    local m = ok and type(list) == "table" and list[key]
    pvp = type(m) == "table" and m.pvp
  end
  return ns.isStr(pvp) and rankOk(tonumber(pvp:match("^%d+%.(%d+)$"))) or nil
end
-- { { unit, guid, name, class, rank (nil : inconnu) }, … }, moyenne, nombre de rangs connus
local function team()
  local out, sum, n = {}, 0, 0
  for _, u in ipairs(units()) do
    local first, last = ask(UnitName, u)
    local name = str(first) and (str(last) and first .. " " .. last or first) or nil
    local guid, mine = str(ask(UnitGUID, u)), ask(UnitIsUnit, u, "player") == true or u == "player"
    local _, class = ask(UnitClass, u)
    local r
    if mine then r = rankOk(ns:PvPRank())
    else
      local s = guid and seenRank[guid]
      r = s and s.r
      -- (un titre ou une fiche plus haute que le rang lu tout à l'heure : il vient de monter)
      for _, v in ipairs({ name and sharedRank(name) or -1, ns.PvPTitleRank and ns.PvPTitleRank(u) or -1 }) do
        if v >= 0 and (not r or v > r) then r = v end
      end
    end
    out[#out + 1] = { unit = u, guid = guid, name = name or "?", class = class, rank = r, mine = mine }
    if r then sum, n = sum + r, n + 1 end
  end
  return out, n > 0 and sum / n or nil, n
end
ns._GroupRank = team -- (tests)

-- L'inspection : ce que le jeu a répondu pour le dernier joueur demandé
local function readHonor(sure)
  if not (cur and cur.ready and not cur.done) then return end
  local ok, a, _, _, _, hk, _, r = pcall(GetInspectHonorData)
  if not ok then return end
  r = rankOk(safe(r))
  local sig = tostring(safe(a)) .. "|" .. tostring(safe(hk)) .. "|" .. tostring(r)
  -- (sans le signal du jeu, un zéro ou les chiffres du joueur d'avant ne prouvent rien)
  if not r or not sure and (r == 0 or sig == lastSig) then return end
  cur.done, lastSig = true, sig
  seenRank[cur.guid] = { r = r, at = clock() }
  return true
end
local draw
local function soon()
  if pending then return end
  pending = true
  C_Timer.After(0.4, function() pending = false; draw() end)
end
local function noteAsk(unit)
  local guid = str(ask(UnitGUID, unit))
  -- (deux demandes qui se chevauchent : la réponse de la première pourrait passer pour celle de la seconde)
  local muddled = cur ~= nil and not cur.done and cur.guid ~= guid and clock() - cur.at < 2
  cur = guid and { guid = guid, at = clock(), muddled = muddled } or nil
end
local hooked = false
local function busy()
  local f = rawget(_G, "InspectFrame")
  return ask(InCombatLockdown) == true or ask(UnitIsDeadOrGhost, "player") == true or type(f) == "table" and f.IsShown ~= nil and ask(f.IsShown, f) == true
    or cur ~= nil and clock() - cur.at < GAP - 0.1
end
-- Demande le rang d'un joueur encore inconnu ; rend ce qu'il reste à savoir : "now" (on vient de demander, ou il en reste à
-- portée), "later" (trop loin, ou déjà essayé), nil (tout est lu)
local function askOne(list)
  if type(NotifyInspect) ~= "function" or type(GetInspectHonorData) ~= "function" then return nil end
  local left
  for _, x in ipairs(list) do
    local s, a = x.guid and seenRank[x.guid], x.guid and asks[x.guid]
    if x.guid and not x.mine and not (s and clock() - s.at < OLD) and not (a and a.n >= TRIES) then
      left = left or "later"
      if not (a and clock() - a.at < AGAIN) and ask(UnitIsConnected, x.unit) and ask(UnitIsVisible, x.unit) and ask(CanInspect, x.unit) then
        if busy() then return "now" end
        asks[x.guid] = { n = (a and a.n or 0) + 1, at = clock() }
        pcall(NotifyInspect, x.unit)
        if not (cur and cur.guid == x.guid) then noteAsk(x.unit) end
        return "now"
      end
    end
  end
  return left
end

-- À l'écran
local function place()
  local p = ns.db.confortPos and ns.db.confortPos.rangGroupe
  line:ClearAllPoints()
  if type(p) == "table" and p[1] then line:SetPoint(p[1], UIParent, p[2] or p[1], p[3] or 0, p[4] or 0) return end
  for _, n in ipairs(ask(IsInRaid) and { "CompactRaidFrameContainer" } or { "CompactPartyFrame", "PartyFrame" }) do
    local f = rawget(_G, n)
    if type(f) == "table" and f.IsShown and ask(f.IsShown, f) and pcall(line.SetPoint, line, "BOTTOMLEFT", f, "TOPLEFT", 0, 3) then return end
  end
  line:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 24, -190) -- (cadres de groupe d'un autre addon, ou cachés)
end
local function tipOf(self)
  local list, avg, n = team()
  table.sort(list, function(a, b) if (a.rank or -1) ~= (b.rank or -1) then return (a.rank or -1) > (b.rank or -1) end return a.name < b.name end)
  local okF, fac = pcall(UnitFactionGroup or function() end, "player")
  GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
  GameTooltip:AddLine(FrEn("Rang PvP de ton groupe", "Your group's PvP rank"), 1, 0.82, 0)
  if avg then GameTooltip:AddLine(string.format(FrEn("Moyenne %.1f, sur %d joueurs connus.", "Average %.1f, from %d known players."), avg, n), 1, 1, 1) end
  for _, x in ipairs(list) do
    if x.rank then
      local t = x.rank > 0 and ns:PvPRankTitle(x.rank, okF and fac == "Horde") or nil
      GameTooltip:AddDoubleLine("|cff" .. ns.ClassHex(x.class) .. x.name .. "|r", x.rank > 0 and ((t and ns.Tr(t) .. "  " or "") .. "|cffffd100" .. x.rank .. "|r") or FrEn("sans rang", "unranked"), 1, 1, 1, 0.8, 0.8, 0.8)
    end
  end
  if n < #list then
    GameTooltip:AddLine(" ")
    GameTooltip:AddLine(FrEn("Rang pas encore lu : ", "Rank not read yet: ") .. (#list - n), 1, 0.65, 0.3)
    GameTooltip:AddLine(FrEn("Il se lit hors combat, quand le joueur est près de toi.", "It is read out of combat, when the player is near you."), 0.7, 0.72, 0.78, true)
  end
  GameTooltip:AddLine(" ")
  ns.TrAdd(GameTooltip, "Glisser : déplacer", 0.7, 0.72, 0.78)
  GameTooltip:AddLine(FrEn("Clic droit : remettre à sa place de départ", "Right-click: back to its starting place"), 0.7, 0.72, 0.78)
  GameTooltip:Show()
end
local function buildLine()
  local f = CreateFrame("Frame", "FORGEVERRangGroupe", UIParent)
  f:SetSize(120, 18); f:SetFrameStrata("MEDIUM"); f:SetClampedToScreen(true); f:SetMovable(true); f:EnableMouse(true); f:RegisterForDrag("LeftButton")
  f.moving = false
  f.icon = f:CreateTexture(nil, "ARTWORK"); f.icon:SetSize(16, 16); f.icon:SetPoint("LEFT")
  f.text = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall"); f.text:SetPoint("LEFT", f.icon, "RIGHT", 4, 0)
  f:SetScript("OnEnter", tipOf)
  f:SetScript("OnLeave", function() GameTooltip:Hide() end)
  f:SetScript("OnDragStart", function(self) GameTooltip:Hide(); self:StartMoving(); self.moving = true end)
  f:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing(); self.moving = false
    local x, y = ask(self.GetLeft, self), ask(self.GetTop, self)
    if num(x) and num(y) then ns.db.confortPos = ns.db.confortPos or {}; ns.db.confortPos.rangGroupe = { "TOPLEFT", "BOTTOMLEFT", x, y }; place() end
  end)
  f:SetScript("OnMouseUp", function(self, mouse)
    if mouse ~= "RightButton" or self.moving then return end
    if ns.db.confortPos then ns.db.confortPos.rangGroupe = nil end
    place()
  end)
  f:Hide()
  return f
end
local function again(s)
  if loop then return end
  loop = C_Timer.NewTimer(s, function() loop = nil; draw() end)
end
draw = function()
  if not wanted() then
    if loop then loop:Cancel(); loop = nil end
    if line then line:Hide() end
    return
  end
  if not hooked and hooksecurefunc and type(NotifyInspect) == "function" then hooked = true; hooksecurefunc("NotifyInspect", noteAsk) end
  local list, avg, n = team()
  local left = askOne(list)
  if left then again(left == "now" and GAP or 15) end
  -- (un seul rang connu, le tien : ce n'est pas une moyenne)
  if not avg or n < 2 then if line then line:Hide() end return end
  line = line or buildLine()
  local okF, fac = pcall(UnitFactionGroup or function() end, "player")
  ns.PvPBadge(line.icon, math.floor(avg + 0.5), okF and fac == "Horde")
  line.text:SetText(FrEn("Rang moyen ", "Average rank ") .. "|cffffffff" .. string.format("%.1f", avg) .. "|r" .. (n < #list and "  |cff9d9d9d" .. n .. "/" .. #list .. "|r" or ""))
  line:SetWidth(22 + math.max(60, math.ceil(num(ask(line.text.GetStringWidth, line.text)) or 100)))
  if not line.moving then place() end
  line:Show()
  if GameTooltip and GameTooltip.IsOwned and ask(GameTooltip.IsOwned, GameTooltip, line) == true then tipOf(line) end
end
ns._GroupRankDraw = draw
ns._GroupRankLine = function() return line end

if ns.ConfortEvent then
  ns.ConfortEvent("groupRank", { "GROUP_ROSTER_UPDATE", "PLAYER_ENTERING_WORLD", "PLAYER_REGEN_ENABLED" }, function() soon() end)
  ns.ConfortEvent("groupRank", { "INSPECT_READY", "INSPECT_HONOR_UPDATE" }, function(event, guid)
    if not cur or cur.done or cur.muddled then return end
    if event == "INSPECT_READY" then
      if safe(guid) ~= cur.guid then return end
      cur.ready = true
      if cur.honor then if readHonor(true) then soon() end return end
      local mine = cur
      C_Timer.After(1, function() if cur == mine and wanted() and readHonor(false) then soon() end end)
    else
      cur.honor = true
      if readHonor(true) then soon() end
    end
  end)
end
if ns.ConfortWhen then ns.ConfortWhen("groupRank", function() draw() end) end
