-- FORGEVER — Guilde : le tableau de bord de la vue d'ensemble (27/12/2026, « le module de guilde doit être un vrai
-- dashboard professionnel »). Trois cartes sous les tuiles : la prochaine sortie (qui vient, par rôle), l'état de la
-- guilde pour le raid (rôles, niveau d'objet, enchantements, accès) et ce qu'il faut surveiller (une ligne par
-- point, un clic ouvre la page qui le règle).
--   * ns.GuildBoard() : les chiffres, sans rien dessiner (tests, et les autres pages) ;
--   * ns._ShowBoard(parent, top, right) : les cartes, enfants du chat de guilde (montrées et cachées avec lui).
-- Rien n'est envoyé ni écrit : la page lit les fiches partagées par les membres et la liste de guilde du jeu.
local ADDON, ns = "FORGEVER", FORGEVER_NS -- (module Guilde : la table partagée de FORGEVER, Data.lua)
ns.DeferModule("guild", function()
if not ns.HubEnv then return end
if setfenv then setfenv(1, ns.HubEnv) end

local FrEn = ns.FrEn
local AWAY_DAYS = 30 -- absent « depuis longtemps » : un mois
local GOOD, WARN, BAD, CALM = { 0.35, 1, 0.45 }, { 1, 0.82, 0.3 }, { 1, 0.45, 0.4 }, { 0.62, 0.82, 1 }
ns._BOARD_H = 170

---------------------------------------------------------------------------
-- Les chiffres
---------------------------------------------------------------------------
local function maxLevel() return (GetMaxPlayerLevel and GetMaxPlayerLevel()) or 60 end
local function plural(n, one, many) return n > 1 and many or one end

-- Jours depuis sa dernière connexion (0 en ligne, nil si le jeu ne le dit pas)
function ns.GuildAwayDays(r)
  if type(r) ~= "table" then return nil end
  if r.online then return 0 end
  local y, m, d, h
  if type(r.last) == "table" then y, m, d, h = r.last[1], r.last[2], r.last[3], r.last[4]
  elseif r.idx and GetGuildRosterLastOnline and GetGuildRosterInfo then
    -- (la liste a pu être retriée depuis sa lecture : le nom est vérifié)
    local okN, n = pcall(GetGuildRosterInfo, r.idx)
    if not okN or not ns.isStr(n) or n ~= r.raw then return nil end
    local ok, a, b, c, e = pcall(GetGuildRosterLastOnline, r.idx)
    if ok then y, m, d, h = a, b, c, e end
  end
  if not (ns.isNum(y) or ns.isNum(m) or ns.isNum(d) or ns.isNum(h)) then return nil end
  local function v(x) return ns.isNum(x) and x or 0 end
  return v(y) * 365 + v(m) * 30 + v(d) + v(h) / 24
end

-- Version de l'addon la plus récente vue : la tienne, ou celle qu'au moins deux membres ont déjà
local function latestVersion(members)
  local meta = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
  local mine = (meta and meta(ADDON, "Version")) or ""
  local latest, seen = mine, {}
  for _, x in pairs(members) do if ns.isStr(x.ver) and x.ver:match("^%d[%d.]*$") then seen[x.ver] = (seen[x.ver] or 0) + 1 end end
  for ver, n in pairs(seen) do if n >= 2 and ns._VerNewer(ver, latest) then latest = ver end end
  return latest, mine
end

-- Nom court d'un accès de raid : « Onyxia », « Cœur du Magma »
local function accessName(a)
  local n = ns.Tr and ns.Tr(a.name) or a.name
  return n:match("%((.-)%)") or n:gsub("^Harmonisation %S+ ", ""):gsub("^Attunement to the ", ""):gsub("^Attunement to ", "")
end
ns._BoardAccessName = accessName

-- Enchantements manquants d'un membre, gardés tant que son équipement ne change pas
local enchSeen, usefulBy = {}, {}
local function enchOf(name, m)
  local c = enchSeen[name]
  if c and c.gear == m.gear and c.ilvl == m.ilvl then return c.missing, c.read end
  local missing, gear = ns._GuildEnchMissing(m, usefulBy)
  enchSeen[name] = { gear = m.gear, ilvl = m.ilvl, missing = missing, read = gear ~= nil }
  return missing, gear ~= nil
end

local function hasAccess(m, key) return (m.att and m.att[key]) or (not m.att and ns.AttOf(m, key)) or false end

function ns.GuildBoard()
  local maxLvl = maxLevel()
  local roster, members, me = ns:GuildRoster(), ns:GuildMembersAndMe(), ns.GuildMe()
  local B = { alerts = {} }
  local function alert(level, txt, go, tip) B.alerts[#B.alerts + 1] = { level = level, text = txt, go = go, tip = tip } end

  -- Prochaine sortie : les inscrits par rôle, ceux à qui il manque l'accès
  local e = ns._GuildNextEvent and ns._GuildNextEvent()
  if e then
    local raid, access = ns.RaidOfText(e.raid)
    local N = { e = e, raid = e.raid, date = e.date or 0, left = (e.date or 0) - time(), yes = 0, maybe = 0, no = 0,
      roles = { T = 0, H = 0, D = 0 }, noAccess = 0, access = access }
    for who, s in pairs(e.signups or {}) do
      if type(s) == "table" then
        if s.st == "Y" then
          local char = ns.isStr(s.char) and s.char or who
          local m = members[char]
          local role = ns.ROLES[s.role or ""] and s.role or (m and ns.CharRole(m)) or "D"
          N.yes, N.roles[role] = N.yes + 1, N.roles[role] + 1
          if access and m and not hasAccess(m, access) then N.noAccess = N.noAccess + 1 end
        elseif s.st == "M" then N.maybe = N.maybe + 1
        elseif s.st == "N" then N.no = N.no + 1 end
      end
    end
    local mine = e.signups and e.signups[me]
    N.mine = type(mine) == "table" and mine.st or nil
    B.next = N
    if not N.mine and N.left > 0 then
      alert("warn", string.format(FrEn("Pas encore répondu pour %s", "No answer yet for %s"), e.raid), "g:events")
    end
    if N.noAccess > 0 then
      alert("bad", string.format(FrEn(plural(N.noAccess, "%d inscrit sans l'accès au raid", "%d inscrits sans l'accès au raid"),
        plural(N.noAccess, "%d signed up without raid access", "%d signed up without raid access")), N.noAccess), "g:att")
    end
  elseif ns:IsOfficer() then
    alert("info", FrEn("Aucune sortie prévue : crée-la", "No raid planned: create one"), "g:events")
  end

  -- Prêts pour le raid : une personne compte une fois, par son meilleur personnage au niveau maximum
  local R = { n = 0, roles = { T = 0, H = 0, D = 0 }, ilvl = 0, nIlvl = 0, read = 0, ench = 0, toEnchant = 0, access = {} }
  local raids = {}
  for _, a in ipairs(ns.ATTUNEMENTS or {}) do
    if a.kind == "raid" and ns:AttuneState(a.key) == "open" then raids[#raids + 1] = { key = a.key, name = accessName(a), have = 0 } end
  end
  local memberOf = {}
  for _, p in ipairs(ns.GuildPlayers and ns:GuildPlayers() or {}) do
    memberOf[p.main] = p.main
    for _, n in ipairs(p.chars) do memberOf[n] = p.main end
    local best, rec
    for _, n in ipairs({ p.main, unpack(p.chars) }) do
      local m = members[n]
      if m and (m.level or 0) >= maxLvl and (not rec or (m.ilvl or 0) > (rec.ilvl or 0)) then best, rec = n, m end
    end
    if rec then
      R.n = R.n + 1
      local role = ns.CharRole(rec)
      R.roles[role] = (R.roles[role] or 0) + 1
      if ns.isNum(rec.ilvl) and rec.ilvl > 0 then R.ilvl, R.nIlvl = R.ilvl + rec.ilvl, R.nIlvl + 1 end
      local missing, read = enchOf(best, rec)
      if read then
        R.read = R.read + 1
        if missing == 0 then R.ench = R.ench + 1 else R.toEnchant = R.toEnchant + 1 end
      end
      for _, x in ipairs(raids) do if hasAccess(rec, x.key) then x.have = x.have + 1 end end
    end
  end
  R.ilvl = R.nIlvl > 0 and R.ilvl / R.nIlvl or nil
  R.access = raids
  B.ready = R
  if R.toEnchant > 0 then
    alert("warn", string.format(FrEn(plural(R.toEnchant, "%d membre à enchanter", "%d membres à enchanter"),
      plural(R.toEnchant, "%d member to enchant", "%d members to enchant")), R.toEnchant), "g:gear")
  end

  -- Addon à mettre à jour
  local latest, mine = latestVersion(members)
  local old, seenMain = 0, {}
  for name, m in pairs(members) do
    local who = memberOf[name] or name
    if not seenMain[who] and name ~= me and ns.isStr(m.ver) and m.ver:match("^%d[%d.]*$") and ns._VerNewer(latest, m.ver) then
      seenMain[who] = true; old = old + 1
    end
  end
  B.latest, B.oldAddon = latest, old
  if mine ~= "" and ns._VerNewer(latest, mine) then
    alert("bad", string.format(FrEn("Ton addon est à mettre à jour (%s)", "Your addon needs an update (%s)"), latest), nil,
      FrEn("Mets l'addon à jour : la guilde partage déjà une version plus récente.", "Update the addon: the guild already shares a newer version."))
  end
  if old > 0 then
    alert("info", string.format(FrEn(plural(old, "%d addon à mettre à jour", "%d addons à mettre à jour"),
      plural(old, "%d addon to update", "%d addons to update")), old), "g:members")
  end

  -- Absents depuis longtemps (officiers) : une personne l'est quand aucun de ses personnages n'est venu
  if ns:IsOfficer() then
    local seenAt = {}
    for name, r in pairs(roster) do
      local who = memberOf[name] or name
      local d = ns.GuildAwayDays(r)
      if d == nil then seenAt[who] = 0 -- (inconnu : jamais compté absent)
      elseif seenAt[who] == nil or d < seenAt[who] then seenAt[who] = d end
    end
    local away = 0
    for _, d in pairs(seenAt) do if d >= AWAY_DAYS then away = away + 1 end end
    B.away = away
    if away > 0 then
      alert("info", string.format(FrEn(plural(away, "%d absent depuis plus d'un mois", "%d absents depuis plus d'un mois"),
        plural(away, "%d away for over a month", "%d away for over a month")), away), "g:members")
    end
  end
  return B
end

-- « dans 2 j 4 h », « dans 35 min », « en cours »
local function leftText(s)
  if s <= 0 then return FrEn("en cours", "under way") end
  local d, h, m = math.floor(s / 86400), math.floor(s % 86400 / 3600), math.floor(s % 3600 / 60)
  local t = d > 0 and (d .. FrEn(" j ", " d ") .. h .. " h") or h > 0 and (h .. " h " .. m .. " min") or (math.max(1, m) .. " min")
  return FrEn("dans ", "in ") .. t
end
ns._BoardLeft = leftText
local function rolesText(r)
  return ns.RoleIcon("T", 14) .. " " .. (r.T or 0) .. "    " .. ns.RoleIcon("H", 14) .. " " .. (r.H or 0) .. "    " .. ns.RoleIcon("D", 14) .. " " .. (r.D or 0)
end
local MINE = { Y = { "Tu viens", "You are coming", GOOD }, M = { "Tu viens peut-être", "You may come", WARN },
  N = { "Tu ne viens pas", "You are not coming", BAD } }

-- Les trois cartes : { title, big, lines = { { text, right, color, go, tip } }, go, tip }
function ns.GuildBoardCards()
  local B = ns.GuildBoard()
  local maxLvl = maxLevel()
  local cards = {}
  -- 1. Prochaine sortie
  local c = { title = FrEn("Prochaine sortie", "Next raid"), lines = {}, go = "g:events", tip = FrEn("Clic : les raids et les inscriptions", "Click: raids and sign-ups") }
  local N = B.next
  if N then
    c.big = N.raid
    local day = ns.DAYS[(date("*t", N.date).wday + 5) % 7 + 1]
    c.lines[1] = { text = (ns.Tr and ns.Tr(day) or day) .. date(FrEn(" %d/%m à %H:%M", " %d/%m at %H:%M"), N.date), right = leftText(N.left), color = N.left < 86400 and WARN or nil }
    c.lines[2] = { text = rolesText(N.roles), right = string.format(FrEn(plural(N.yes, "%d présent", "%d présents"), "%d coming"), N.yes) }
    if N.maybe + N.no > 0 then
      c.lines[#c.lines + 1] = { text = string.format(FrEn("%d peut-être · %d absents", "%d maybe · %d absent"), N.maybe, N.no), muted = true }
    end
    local mine = MINE[N.mine or ""]
    c.lines[#c.lines + 1] = { text = mine and FrEn(mine[1], mine[2]) or FrEn("Tu n'as pas répondu", "You have not answered"), color = mine and mine[3] or WARN, dot = true }
  else
    c.big = FrEn("Aucune sortie prévue", "No raid planned")
    c.go = ns:IsOfficer() and "g:events" or "g:avail"
    c.lines[1] = { text = ns:IsOfficer() and FrEn("Crée la prochaine dans « Prochains raids ».", "Create the next one in “Upcoming raids”.")
      or FrEn("Indique tes disponibilités : les officiers s'en servent pour choisir le soir.", "Give your availability: officers use it to pick the night."), muted = true, wrap = true }
    c.tip = ns:IsOfficer() and c.tip or FrEn("Clic : tes disponibilités", "Click: your availability")
  end
  cards[1] = c
  -- 2. Prêts pour le raid
  local R = B.ready
  c = { title = string.format(FrEn("Prêts pour le raid · niveau %d", "Raid-ready · level %d"), maxLvl), lines = {}, go = "g:gear",
    tip = FrEn("Membres au niveau maximum qui ont l'addon, un personnage par joueur. Clic : l'équipement de la guilde",
      "Max-level members with the addon, one character per player. Click: the guild's gear") }
  if R.n > 0 then
    c.big = rolesText(R.roles)
    c.lines[1] = { text = FrEn("Niveau d'objet moyen", "Average item level"), right = R.ilvl and string.format("%.1f", R.ilvl) or "—" }
    c.lines[2] = { text = FrEn("Entièrement enchantés", "Fully enchanted"), right = R.read > 0 and (R.ench .. " / " .. R.read) or "—",
      pct = R.read > 0 and R.ench / R.read * 100 or nil, color = R.read > 0 and R.ench == R.read and GOOD or nil }
    for i = 1, math.min(3, #R.access) do
      local x = R.access[i]
      c.lines[#c.lines + 1] = { text = x.name, right = x.have .. " / " .. R.n, pct = x.have / R.n * 100, color = x.have == R.n and GOOD or nil }
    end
  else
    c.big = FrEn("Pas encore de fiche", "No sheet yet")
    c.lines[1] = { text = string.format(FrEn("Aucun membre de niveau %d n'a encore partagé sa fiche avec l'addon.", "No level %d member has shared a sheet with the addon yet."), maxLvl), muted = true, wrap = true }
  end
  cards[2] = c
  -- 3. À surveiller
  c = { title = FrEn("À surveiller", "Watch list"), lines = {} }
  local COLOR = { bad = BAD, warn = WARN, info = CALM }
  for i, a in ipairs(B.alerts) do
    if i > 6 then break end
    c.lines[i] = { text = a.text, color = COLOR[a.level], dot = true, go = a.go, tip = a.tip or (a.go and FrEn("Clic : ouvrir la page", "Click: open the page")), plain = true }
  end
  if #c.lines == 0 then c.lines[1] = { text = FrEn("Rien à signaler : tout est en ordre.", "Nothing to report: all is in order."), color = GOOD, dot = true, plain = true } end
  cards[3] = c
  return cards, B
end

---------------------------------------------------------------------------
-- Les cartes
---------------------------------------------------------------------------
local F
local LINE_H, MAX_LINES = 21, 6

local function newLine(card)
  local l = CreateFrame("Button", nil, card)
  l:SetHeight(LINE_H)
  l.hover = l:CreateTexture(nil, "BACKGROUND"); l.hover:SetTexture(WHITE); l.hover:SetPoint("TOPLEFT", -6, 0); l.hover:SetPoint("BOTTOMRIGHT", 6, 0); l.hover:Hide()
  l.dot = l:CreateTexture(nil, "ARTWORK"); l.dot:SetTexture(MEDIA .. "circle"); l.dot:SetSize(7, 7); l.dot:SetPoint("LEFT", 1, 0)
  l.left = text(l, "GameFontHighlight", 12); l.left:SetJustifyH("LEFT"); l.left:SetWordWrap(false)
  l.right = text(l, "GameFontHighlight", 12, "medium"); l.right:SetPoint("RIGHT", 0, 0); l.right:SetJustifyH("RIGHT")
  l.track = l:CreateTexture(nil, "BORDER"); l.track:SetTexture(WHITE); l.track:SetHeight(2); l.track:SetPoint("BOTTOMLEFT", 0, 0); l.track:SetPoint("BOTTOMRIGHT", 0, 0)
  l.bar = l:CreateTexture(nil, "ARTWORK"); l.bar:SetTexture(WHITE); l.bar:SetHeight(2); l.bar:SetPoint("BOTTOMLEFT", 0, 0)
  l:SetScript("OnEnter", function(self)
    local d = self.d
    if not d then return end
    if d.go then self.hover:SetVertexColor(rgb(skin().hover, 0.7)); self.hover:Show() end
    if d.tip or self.cut then
      GameTooltip:SetOwner(self, "ANCHOR_TOP")
      if self.cut then GameTooltip:AddLine(d.text, 1, 1, 1, true) end
      if d.tip then GameTooltip:AddLine(d.tip, 0.7, 0.75, 0.85, true) end
      GameTooltip:Show()
    end
  end)
  l:SetScript("OnLeave", function(self) self.hover:Hide(); GameTooltip:Hide() end)
  l:SetScript("OnClick", function(self)
    local go = (self.d and self.d.go) or card.d and card.d.go
    if go then ns:ShowHub(go) end
  end)
  return l
end

local function newCard(i)
  local c = CreateFrame("Button", nil, F)
  c.box = box(c, "BACKGROUND", 8)
  c.edge = c:CreateTexture(nil, "BORDER"); c.edge:SetTexture(WHITE); c.edge:SetSize(3, 14); c.edge:SetPoint("TOPLEFT", 12, -11)
  c.title = text(c, "GameFontHighlightSmall", 11, "medium"); c.title:SetPoint("TOPLEFT", 21, -11); c.title:SetPoint("RIGHT", -12, 0); c.title:SetJustifyH("LEFT"); c.title:SetWordWrap(false)
  c.big = text(c, "GameFontNormalLarge", 17, "bold"); c.big:SetPoint("TOPLEFT", 12, -34); c.big:SetPoint("RIGHT", -12, 0); c.big:SetJustifyH("LEFT"); c.big:SetWordWrap(false)
  c.glow = c:CreateTexture(nil, "BACKGROUND", nil, 3); c.glow:SetTexture(WHITE); c.glow:SetAllPoints(); c.glow:Hide()
  c.lines = {}
  c:SetScript("OnEnter", function(self)
    local d = self.d
    if not (d and d.go) then return end
    self.glow:SetVertexColor(rgb(skin().hover, 0.35)); self.glow:Show()
    if d.tip then GameTooltip:SetOwner(self, "ANCHOR_TOP"); GameTooltip:AddLine(d.tip, 1, 1, 1, true); GameTooltip:Show() end
  end)
  c:SetScript("OnLeave", function(self) self.glow:Hide(); GameTooltip:Hide() end)
  c:SetScript("OnClick", function(self) if self.d and self.d.go then ns:ShowHub(self.d.go) end end)
  F.cards[i] = c
  return c
end

local function fillCard(c, d, w)
  local s, a = skin(), accent()
  c.d = d
  c.box:SetColors(ns._Tones().well, s.border)
  c.edge:SetVertexColor(rgb(a))
  ns.SetShownText(c.title, (d.title or ""):upper()); c.title:SetTextColor(rgb(s.muted))
  c.big:SetShown(d.big ~= nil)
  if d.big then ns.SetShownText(c.big, d.big); c.big:SetTextColor(rgb(s.text)) end
  local y = d.big and -62 or -36
  for i = 1, MAX_LINES do
    local x = d.lines[i]
    local l = c.lines[i]
    if x and y - LINE_H >= -(ns._BOARD_H - 4) then
      if not l then l = newLine(c); c.lines[i] = l end
      l.d = x
      l:ClearAllPoints(); l:SetPoint("TOPLEFT", 12, y); l:SetPoint("RIGHT", -12, 0)
      l:SetHeight(x.wrap and LINE_H * 3 or LINE_H)
      l.dot:SetShown(x.dot and true or false)
      local col = x.color or (x.muted and s.muted) or s.text
      if x.dot then l.dot:SetVertexColor(rgb(col)) end
      l.left:ClearAllPoints()
      l.left:SetPoint(x.wrap and "TOPLEFT" or "LEFT", x.dot and 14 or 0, 0)
      l.left:SetPoint("RIGHT", x.right and -64 or 0, 0)
      l.left:SetWordWrap(x.wrap and true or false)
      -- (texte sur plusieurs lignes : de l'air entre elles, elles se touchaient — capture du 27/12/2026)
      if l.left.SetSpacing then l.left:SetSpacing(x.wrap and 5 or 0) end
      ns.SetShownText(l.left, x.text)
      -- (ligne d'alerte : le texte reste clair, la pastille porte la couleur)
      l.left:SetTextColor(rgb((x.plain or x.right) and (x.muted and s.muted or s.text) or col))
      l.right:SetShown(x.right ~= nil)
      if x.right then ns.SetShownText(l.right, x.right); l.right:SetTextColor(rgb(x.color or s.text)) end
      local bar = ns.isNum(x.pct)
      l.track:SetShown(bar); l.bar:SetShown(bar)
      if bar then
        l.track:SetVertexColor(rgb(s.border, 0.6))
        l.bar:SetVertexColor(rgb(x.color or a))
        l.bar:SetWidth(math.max(2, math.min(1, x.pct / 100) * (w - 24)))
      end
      -- Texte coupé : l'infobulle le donne en entier
      local tw = l.left.GetStringWidth and l.left:GetStringWidth()
      l.cut = not x.wrap and ns.isNum(tw) and tw > w - 24 - (x.dot and 14 or 0) - (x.right and 64 or 0) or false
      l:EnableMouse((x.go or x.tip or l.cut or d.go) and true or false)
      l:Show()
      y = y - (x.wrap and LINE_H * 3 or LINE_H)
    elseif l then l.d = false; l:Hide() end
  end
  c:EnableMouse(d.go and true or false)
end

-- Les cartes, sous « top », entre le bord gauche de la page et « right »
function ns._ShowBoard(parent, top, right)
  if not F then F = CreateFrame("Frame", nil, parent); F.cards = {}; ns._BoardFrame = F end
  F:ClearAllPoints()
  F:SetPoint("TOPLEFT", hub.body, "TOPLEFT", 0, top); F:SetPoint("TOPRIGHT", hub.body, "TOPRIGHT", -right, top)
  F:SetHeight(ns._BOARD_H)
  local cards = ns.GuildBoardCards()
  local w = (BODY_W - right - 2 * 12) / #cards
  for i, d in ipairs(cards) do
    local c = F.cards[i] or newCard(i)
    c:ClearAllPoints(); c:SetSize(w, ns._BOARD_H); c:SetPoint("TOPLEFT", F, "TOPLEFT", (i - 1) * (w + 12), 0)
    fillCard(c, d, w)
    c:Show()
  end
  F:Show()
end
end)
