-- FORGEVER — Guilde : la colonne des membres, à droite de la vue d'ensemble (21/12/2026, « pour l'onglet guilde avoir les
-- membres en ligne sur la droite comme ceci », liste de contacts de Battle.net en modèle) : toi en tête, une recherche,
-- puis les préférés, les membres en ligne et les autres, en groupes repliables. Portrait rond de la classe et pastille
-- d'état : vert en ligne, orange absent, rouge occupé, anneau gris hors ligne.
-- Clic : la fiche · clic droit : chuchoter, inviter, préféré. Rien n'est envoyé sans un clic du joueur.
local ADDON, ns = "FORGEVER", FORGEVER_NS
ns.DeferModule("guild", function()
if not ns.HubEnv then return end
if setfenv then setfenv(1, ns.HubEnv) end

local COL, ROW, GROUP_H, HEAD = 272, 46, 34, 104
ns._CONTACTS_W = COL
local GREEN, AWAY, BUSY = { 0.25, 0.85, 0.35 }, { 1, 0.65, 0.15 }, { 0.9, 0.22, 0.2 }
local NAME_ON = { 0.62, 0.82, 1 } -- (bleu clair des contacts connectés)
local C, off, query = nil, 0, ""
local draw

local function favs() ns.db.gFavs = type(ns.db.gFavs) == "table" and ns.db.gFavs or {}; return ns.db.gFavs end
-- Groupes repliés (les membres hors ligne le sont au départ : la colonne est là pour ceux qui jouent)
local function folded(k) local f = ns.db.gFold; if type(f) == "table" and f[k] ~= nil then return f[k] end return k == "off" end
local function fold(k) ns.db.gFold = type(ns.db.gFold) == "table" and ns.db.gFold or {}; ns.db.gFold[k] = not folded(k) end

-- « Hors ligne depuis 3 mois » : le jeu donne années, mois, jours, heures
local function since(r)
  local y, m, d, h = nil, nil, nil, nil
  if r.last then y, m, d, h = r.last[1], r.last[2], r.last[3], r.last[4]
  elseif r.idx and GetGuildRosterLastOnline and GetGuildRosterInfo then
    -- (la liste a pu être retriée depuis sa lecture : le nom est vérifié)
    local okN, n = pcall(GetGuildRosterInfo, r.idx)
    if not okN or not ns.isStr(n) or n ~= r.raw then return nil end
    local ok, a, b, c, e = pcall(GetGuildRosterLastOnline, r.idx)
    if ok then y, m, d, h = a, b, c, e end
  end
  local function say(n, one, many) return n .. " " .. (n > 1 and many or one) end
  if ns.isNum(y) and y > 0 then return say(y, ns.FrEn("an", "year"), ns.FrEn("ans", "years")) end
  if ns.isNum(m) and m > 0 then return say(m, ns.FrEn("mois", "month"), ns.FrEn("mois", "months")) end
  if ns.isNum(d) and d > 0 then return say(d, ns.FrEn("jour", "day"), ns.FrEn("jours", "days")) end
  if ns.isNum(h) and h > 0 then return say(h, ns.FrEn("heure", "hour"), ns.FrEn("heures", "hours")) end
  if ns.isNum(h) then return ns.FrEn("moins d'1 h", "less than an hour") end -- (« d'une heure » dépassait de la colonne)
end
ns._ContactSince = since -- (tests)

-- Ce qui est montré : { group, n, on } ou { name, r }
local function compute()
  local roster, fav, me = ns:GuildRoster(), favs(), ns.GuildMe()
  local g = { fav = {}, on = {}, off = {} }
  local favOn, q = 0, ns.Fold(query)
  -- Hors ligne : une ligne par membre, son principal, comme le compte de la page (en cherchant : tous ses personnages)
  local alts = {}
  for _, p in ipairs(q == "" and ns.GuildPlayers and ns:GuildPlayers() or {}) do
    local here = p.main == me or (roster[p.main] or {}).online
    for _, n in ipairs(p.chars) do if n == me or (roster[n] or {}).online then here = true end end
    if here then alts[p.main] = true end
    for _, n in ipairs(p.chars) do if here or roster[p.main] then alts[n] = true end end
  end
  for name, r in pairs(roster) do
    if name ~= me and (q == "" or ns.Fold(name):find(q, 1, true) or ns.Fold(r.zone or ""):find(q, 1, true)) then
      local x = { name = name, r = r }
      if fav[name] then g.fav[#g.fav + 1] = x; if r.online then favOn = favOn + 1 end
      elseif r.online then g.on[#g.on + 1] = x elseif not alts[name] then g.off[#g.off + 1] = x end
    end
  end
  local function order(a, b)
    if (a.r.online and 1 or 0) ~= (b.r.online and 1 or 0) then return a.r.online and true or false end
    return a.name < b.name
  end
  local out = {}
  for _, k in ipairs({ "fav", "on", "off" }) do
    local l = g[k]
    if #l > 0 or (k == "on" and q == "") then
      table.sort(l, order)
      -- (une recherche ouvre tous les groupes)
      local shut = q == "" and folded(k)
      out[#out + 1] = { group = k, n = #l, on = k == "fav" and favOn or nil, shut = shut }
      if not shut then for _, x in ipairs(l) do out[#out + 1] = x end end
    end
  end
  return out
end
ns._ContactRows = compute -- (tests)

local function portrait(p, size)
  local f = CreateFrame("Frame", nil, p); f:SetSize(size, size)
  f.face = f:CreateTexture(nil, "ARTWORK"); f.face:SetAllPoints(); f.face:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  ns.RoundIcon(f.face, f) -- (jamais SetMask sur une icône recadrée : rayures, 22/12/2026)
  local d = math.floor(size * 0.38)
  f.rim = f:CreateTexture(nil, "OVERLAY", nil, 1); f.rim:SetTexture(MEDIA .. "circle"); f.rim:SetSize(d + 5, d + 5); f.rim:SetPoint("CENTER", f, "BOTTOMRIGHT", -d / 2 + 2, d / 2 - 2)
  f.dot = f:CreateTexture(nil, "OVERLAY", nil, 2); f.dot:SetTexture(MEDIA .. "circle"); f.dot:SetSize(d, d); f.dot:SetPoint("CENTER", f.rim)
  f.hole = f:CreateTexture(nil, "OVERLAY", nil, 3); f.hole:SetTexture(MEDIA .. "circle"); f.hole:SetSize(d - 4, d - 4); f.hole:SetPoint("CENTER", f.rim)
  function f:Set(icon, r)
    self.face:SetTexture(icon); self.face:SetDesaturated(not r.online); self.face:SetAlpha(r.online and 1 or 0.55)
    local w = ns._Tones().well
    self.rim:SetVertexColor(w[1], w[2], w[3], 1); self.hole:SetVertexColor(w[1], w[2], w[3], 1); self.hole:SetShown(not r.online)
    local c = not r.online and { 0.45, 0.48, 0.55 } or r.status == 1 and AWAY or r.status == 2 and BUSY or GREEN
    self.dot:SetVertexColor(c[1], c[2], c[3], 1)
  end
  return f
end
local function stateText(r)
  if not r.online then local t = since(r); return t and ns.FrEn("Hors ligne depuis " .. t, "Offline for " .. t) or ns.FrEn("Hors ligne", "Offline") end
  local z = ns.isStr(r.zone) and r.zone ~= "" and ns.NoParen(r.zone) or nil -- (sans le nom anglais que Forever ajoute)
  local st = r.status == 1 and ns.FrEn("Absent", "Away") or r.status == 2 and ns.FrEn("Occupé", "Busy") or nil
  if st then return st .. (z and " · " .. z or "") end
  return z or ns.FrEn("En ligne", "Online")
end
ns._ContactState = stateText -- (tests)

local function setFav(name) local f = favs(); f[name] = not f[name] or nil; draw() end
local function menu(row)
  local x = row.x
  if not x or x.group then return end
  local e = { { header = ns.ShortName(x.name) } }
  if x.r.online then
    e[#e + 1] = { "tell", "Chuchoter" }
    if C_PartyInfo and C_PartyInfo.InviteUnit then e[#e + 1] = { "invite", "Inviter dans ton groupe" } end
  end
  e[#e + 1] = { "sheet", "Voir sa fiche" }
  e[#e + 1] = { "fav", favs()[x.name] and "Retirer des préférés" or "Ajouter aux préférés" }
  ns._OpenChoiceMenu(row, e, function(k)
    if k == "tell" then ns.WhisperReady(x.r.raw or x.name, "")
    elseif k == "invite" then pcall(C_PartyInfo.InviteUnit, x.r.raw or x.name)
    elseif k == "sheet" then ns._GuildOpenSheet(x.name)
    else setFav(x.name) end
  end)
end

local function newRow()
  local b = CreateFrame("Button", nil, C)
  b.x, b.hover = false, false
  b.bg = b:CreateTexture(nil, "BACKGROUND"); b.bg:SetAllPoints(); b.bg:SetTexture(WHITE); b.bg:Hide()
  b.pic = portrait(b, 34); b.pic:SetPoint("LEFT", 12, 0)
  b.name = text(b, "GameFontHighlight", 13, "medium"); b.name:SetPoint("TOPLEFT", 56, -7); b.name:SetPoint("RIGHT", -34, 0); b.name:SetJustifyH("LEFT"); b.name:SetWordWrap(false)
  b.sub = text(b, "GameFontHighlightSmall", 12); b.sub:SetPoint("TOPLEFT", 56, -25); b.sub:SetPoint("RIGHT", -12, 0); b.sub:SetJustifyH("LEFT"); b.sub:SetWordWrap(false)
  b.head = text(b, "GameFontHighlight", 13, "medium"); b.head:SetPoint("LEFT", 28, 0); b.head:SetJustifyH("LEFT")
  b.arrow = text(b, "GameFontHighlightSmall", 8); b.arrow:SetPoint("LEFT", 12, 0)
  b.star = CreateFrame("Button", nil, b); b.star:SetSize(22, 22); b.star:SetPoint("TOPRIGHT", -8, -3)
  b.star.tex = b.star:CreateTexture(nil, "ARTWORK"); b.star.tex:SetSize(18, 18); b.star.tex:SetPoint("CENTER")
  if not (b.star.tex.SetAtlas and pcall(b.star.tex.SetAtlas, b.star.tex, "PetJournal-FavoritesIcon")) then b.star.tex:SetTexture("Interface\\Common\\ReputationStar"); b.star.tex:SetTexCoord(0, 0.5, 0, 0.5) end
  function b:Look()
    local x = self.x
    if not x then return end
    self.bg:SetShown(self.hover); self.bg:SetVertexColor(rgb(skin().hover, 0.7))
    local fav = not x.group and favs()[x.name]
    self.star:SetShown(not x.group and (fav or self.hover) and true or false)
    self.star.tex:SetDesaturated(not fav); self.star.tex:SetAlpha(fav and 1 or 0.55)
  end
  local function enter()
    b.hover = true; b:Look()
    local x = b.x
    if not x or x.group then return end
    local m = ns:GuildMembers()[x.name]
    GameTooltip:SetOwner(b, "ANCHOR_LEFT")
    GameTooltip:AddLine(ns.ShortName(x.name), rgb(classColor(x.r.class)))
    GameTooltip:AddLine(ns.FrEn("Niv ", "Lvl ") .. (x.r.level or "?") .. " · " .. ((m and ns.SpecLine(m)) or className(x.r.class)) .. ((m and m.ilvl) and string.format(" · iLvl %.1f", m.ilvl) or ""), 1, 1, 1)
    local main
    for _, p in ipairs(ns.GuildPlayers and ns:GuildPlayers() or {}) do for _, n in ipairs(p.chars) do if n == x.name and p.main ~= n then main = p.main end end end
    if main then GameTooltip:AddLine(ns.FrEn("Reroll de ", "Alt of ") .. ns.ShortName(main), 0.75, 0.75, 0.75) end
    if not m then ns.TrAdd(GameTooltip, "Sans l'addon", 0.6, 0.6, 0.6) end
    if ns.isStr(x.r.rank) then GameTooltip:AddLine(x.r.rank, 0.7, 0.75, 0.85) end
    if ns.isStr(x.r.note) and x.r.note ~= "" then GameTooltip:AddLine(x.r.note, 1, 0.82, 0, true) end
    ns.TrAdd(GameTooltip, "Clic : sa fiche · clic droit : chuchoter, inviter", 0.6, 0.6, 0.6)
    GameTooltip:Show()
  end
  local function leave() b.hover = false; b:Look(); GameTooltip:Hide() end
  b:SetScript("OnEnter", enter); b:SetScript("OnLeave", leave)
  b.star:SetScript("OnEnter", enter); b.star:SetScript("OnLeave", leave)
  b.star:SetScript("OnClick", function() if b.x and b.x.name then setFav(b.x.name) end end)
  b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  b:SetScript("OnClick", function(self, btn)
    local x = self.x
    if not x then return end
    if x.group then fold(x.group); draw()
    elseif btn == "RightButton" then menu(self)
    else ns._GuildOpenSheet(x.name) end
  end)
  C.rows[#C.rows + 1] = b
  return b
end

local GROUP_NAME = { fav = "Contacts préférés", on = "En ligne", off = "Hors ligne" }
draw = function()
  local s = skin()
  if ns._CloseChoiceMenu then ns._CloseChoiceMenu() end
  C.box:SetColors(ns._Tones().well, s.border)
  -- Toi
  local me = ns.GuildMe()
  local r = ns:GuildRoster()[me or ""] or {}
  local _, class = UnitClass("player")
  local mine = { online = true, status = r.status, zone = r.zone }
  C.me.pic:Set(classIcon(class), mine)
  ns.SetShownText(C.me.name, ns.ShortName(me or "")); C.me.name:SetTextColor(rgb(NAME_ON))
  ns.SetShownText(C.me.sub, r.status == 1 and ns.FrEn("Absent", "Away") or r.status == 2 and ns.FrEn("Occupé", "Busy") or ns.isStr(r.rank) and r.rank or ns.FrEn("En ligne", "Online"))
  C.me.sub:SetTextColor(rgb(s.text))
  C.find.Put(query)
  -- La liste : seulement les lignes à l'écran
  local list = compute()
  local h = C:GetHeight()
  local room = (ns.isNum(h) and h > 200 and h or BODY_H - 60) - HEAD - 8
  local function high(x) return x.group and GROUP_H or ROW end
  local last, sum = #list, 0
  while last > 0 and sum + high(list[last]) <= room do sum = sum + high(list[last]); last = last - 1 end
  off = math.max(0, math.min(off, last))
  local y, n = 0, 0
  for i = off + 1, #list do
    local x = list[i]
    if y + high(x) > room then break end
    n = n + 1
    local b = C.rows[n] or newRow()
    b.x = x
    b:ClearAllPoints(); b:SetPoint("TOPLEFT", 1, -HEAD - y); b:SetSize(COL - 10, high(x)); y = y + high(x)
    local g = x.group
    b.pic:SetShown(not g); b.name:SetShown(not g); b.sub:SetShown(not g); b.head:SetShown(g ~= nil); b.arrow:SetShown(g ~= nil)
    if g then
      b.arrow:SetText(x.shut and "►" or "▼"); b.arrow:SetTextColor(rgb(s.muted))
      ns.SetShownText(b.head, ns.Tr(GROUP_NAME[g]) .. " - " .. (x.on and x.on .. "/" or "") .. x.n); b.head:SetTextColor(rgb(s.text))
    else
      b.pic:Set(classIcon(x.r.class), x.r)
      ns.SetShownText(b.name, ns.ShortName(x.name)); b.name:SetTextColor(rgb(x.r.online and NAME_ON or s.muted))
      ns.SetShownText(b.sub, stateText(x.r)); b.sub:SetTextColor(rgb(x.r.online and s.text or s.muted, x.r.online and 1 or 0.8))
    end
    b:Look(); b:Show()
  end
  for i = n + 1, #C.rows do C.rows[i].x = false; C.rows[i]:Hide() end
  C.bar:SetLong(room); C.bar:Set(off, n, last + n)
  local none = query ~= "" and #list == 0
  C.none:SetShown(none); C.none:SetTextColor(rgb(s.muted))
end

local function build(parent)
  C = CreateFrame("Frame", nil, parent) -- (enfant du chat de guilde : montré et caché avec lui)
  C.rows = {}
  C:SetWidth(COL)
  C.box = box(C, "BACKGROUND", 8)
  C.me = CreateFrame("Button", nil, C); C.me:SetPoint("TOPLEFT", 1, -1); C.me:SetPoint("TOPRIGHT", -1, -1); C.me:SetHeight(58)
  C.me.pic = portrait(C.me, 40); C.me.pic:SetPoint("LEFT", 12, -1)
  C.me.name = text(C.me, "GameFontHighlight", 15, "medium"); C.me.name:SetPoint("TOPLEFT", 62, -11); C.me.name:SetPoint("RIGHT", -10, 0); C.me.name:SetJustifyH("LEFT"); C.me.name:SetWordWrap(false)
  C.me.sub = text(C.me, "GameFontHighlightSmall", 12); C.me.sub:SetPoint("TOPLEFT", 62, -31); C.me.sub:SetPoint("RIGHT", -10, 0); C.me.sub:SetJustifyH("LEFT"); C.me.sub:SetWordWrap(false)
  C.me:SetScript("OnClick", function() ns:ShowHub("g:me") end)
  C.me:SetScript("OnEnter", function(self) GameTooltip:SetOwner(self, "ANCHOR_LEFT"); ns.TrAdd(GameTooltip, "Clic : ta fiche", 1, 1, 1); GameTooltip:Show() end)
  C.me:SetScript("OnLeave", function() GameTooltip:Hide() end)
  C.find = ns._SearchField(C, COL - 24, "Chercher un membre", function() return C:IsVisible() end, function(q) query, off = strtrim(q or ""), 0; draw() end)
  C.find:SetPoint("TOPLEFT", 12, -64)
  C.none = text(C, "GameFontHighlight", 12); C.none:SetPoint("TOPLEFT", 14, -HEAD - 8); C.none:SetText("Aucun membre à ce nom."); C.none:Hide()
  C.bar = ns._HubSlimBar(C, 100, function(p) off = p; draw() end)
  C.bar:SetPoint("TOPRIGHT", -3, -HEAD)
  C:EnableMouseWheel(true)
  C:SetScript("OnMouseWheel", function(_, d) off = off - d * 2; draw() end)
  ns._ContactsFrame = C -- (tests)
end
-- La colonne, au bord droit de la page, sous « top »
function ns._ShowContacts(parent, top)
  if not C then build(parent) end
  C:ClearAllPoints(); C:SetPoint("TOPRIGHT", hub.body, "TOPRIGHT", 0, top); C:SetPoint("BOTTOMRIGHT", hub.body, "BOTTOMRIGHT", 0, 0)
  C:Show(); draw()
end
end)
