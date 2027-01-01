-- FORGEVER — Guilde : membres, sorties, accès, artisans, recharges, effort de guilde, banque
-- Pages de la fenêtre principale ; elles utilisent les outils de la fenêtre (Hub.lua) par son environnement
-- partagé.
local ADDON, ns = "FORGEVER", FORGEVER_NS -- (module Guilde : la table partagée de FORGEVER, Data.lua)
-- Partie « Guilde » : exécutée au démarrage seulement si le choix d'utilisation la comprend (Modules.lua)
ns.DeferModule("guild", function()
if not ns.HubEnv then return end
if setfenv then setfenv(1, ns.HubEnv) end

local GUILD_TABS = {}
ns._GuildTabs = GUILD_TABS -- (onglet « Carte » : HubGuildeMap.lua)

-- Filtres, tri et vue d'ensemble des membres (toute la liste de guilde du jeu, addon ou pas)
local LEVEL_BANDS = { { 60, 999, "Niveau 60" }, { 50, 59, "Niveaux 50 à 59" }, { 40, 49, "Niveaux 40 à 49" },
  { 20, 39, "Niveaux 20 à 39" }, { 1, 19, "Niveaux 1 à 19" } }
local CLASS_ORDER = { "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID" }
-- Tri des membres ; les deux derniers rangent la page autrement : un titre dépliant par classe, par spécialisation
local SORTS = { { "ilvl", "ILvl", "iLvl" }, { "level", "Niveau", "niveau" }, { "rank", "Rang", "rang" }, { "name", "Nom", "nom" },
  { "classes", "Classe", "classe" }, { "specs", "Spécialisation", "spécialisation" } }
-- Logo de l'addon, à côté du nom des membres qui l'ont
local ADDON_MARK = "Interface\\AddOns\\" .. ADDON .. "\\Media\\logo"
-- Addon à mettre à jour : le triangle « ! » des fenêtres d'alerte du jeu (GameDialogAlertTextureName de
-- Blizzard_StaticPopup_Game/GameDialog.lua, interface Forever), à côté du logo, plutôt que le numéro de version
local UPDATE_MARK = "Interface\\DialogFrame\\UI-Dialog-Icon-AlertNew"
ns.UPDATE_MARK = UPDATE_MARK
local RACE_NAMES = { Human = "Humain", Dwarf = "Nain", NightElf = "Elfe de la nuit", Gnome = "Gnome", Orc = "Orc",
  Scourge = "Mort-vivant", Tauren = "Tauren", Troll = "Troll", Skyborne = "Célestin" }
local function bandOf(level)
  level = level or 0
  for i, b in ipairs(LEVEL_BANDS) do if level >= b[1] and level <= b[2] then return i end end
  return #LEVEL_BANDS
end
local function filterLabel(f)
  if f.class then return className(f.class) end
  if f.band then return LEVEL_BANDS[f.band][3] end
  if f.rank then return f.rankName or ("rang " .. f.rank) end
  if f.online then return "en ligne" end
  return ""
end
local function passFilter(class, level, rankIndex)
  local f = hub.gFilter
  if not f then return true end
  if f.class and class ~= f.class then return false end
  if f.band and bandOf(level) ~= f.band then return false end
  if f.rank and rankIndex ~= f.rank then return false end
  return true
end
-- Métiers secondaires et de récolte (hors liste des métiers de fabrication)
local MINOR_PROFS = { ["Cuisine"] = true, ["Secourisme"] = true, ["Pêche"] = true, ["Crochetage"] = true }
local GATHER_PROFS = { ["Dépeçage"] = true, ["Herboristerie"] = true, ["Minage"] = true }
-- Liste vide : filtre trop strict, ou liste de la guilde pas encore lue par le jeu
local function guildEmpty()
  local any = false
  for _ in pairs(ns:GuildRoster() or {}) do any = true; break end
  if any and (hub.gRole or not hub.gAllLevels) then
    return "Aucun personnage ne correspond aux filtres. Choisis « Rôle : tous » ou affiche tous les niveaux."
  end
  return "La liste de la guilde n'est pas encore chargée : ouvre une fois la fenêtre de guilde du jeu (touche J)."
end
local function memberSort(a, b)
  -- En ligne en premier : seulement si c'est demandé (« Montrer : En ligne d'abord »)
  if ns.db and ns.db.gOnlineFirst and (a._on and 1 or 0) ~= (b._on and 1 or 0) then return a._on and true or false end
  local k = hub.gSort
  if k == "name" then return a._name < b._name end
  if k == "rank" then if a._rank ~= b._rank then return a._rank < b._rank end return a._name < b._name end
  if k == "level" then if a._lvl ~= b._lvl then return a._lvl > b._lvl end return a._name < b._name end
  if a._ilvl ~= b._ilvl then return a._ilvl > b._ilvl end
  if a._lvl ~= b._lvl then return a._lvl > b._lvl end
  return a._name < b._name
end
-- 3074 → « 3 074 »
local fmtInt = ns.BigNum
local function showMembers(filter)
  hub.gFilter, hub.gMember, hub.gtab = filter, false, "members"
  resetScroll()
  ns:ShowHub("guild")
end
-- Fiche d'un membre, depuis n'importe quelle page ; « ← Retour » ramène à la page d'où l'on vient
local function openSheet(name)
  if hub.gtab ~= "members" or not hub.gMember then hub.gBack = hub.gtab end
  hub.gtab, hub.gMember, hub.query = "members", name, nil
  resetScroll(); ns:ShowHub("guild")
end
ns._GuildOpenSheet = openSheet -- (page « Carte » : HubGuildeMap.lua)

-- Titre dépliant d'une liste, et son état
local function gOpen(key)
  hub.gOpenT = hub.gOpenT or {}
  if hub.gOpenT[key] == nil and hub.gSpecAll and key:find("^spec:") then return true end
  return hub.gOpenT[key] and true or false
end
local function groupRow(key, title, icon, color, sub, count, open, pct)
  return { key = key, title = title, titleColor = color, icon = icon, quality = 1, sub = sub,
    right = tostring(count) .. "  " .. (open and "|TInterface\\Buttons\\UI-MinusButton-Up:20:20|t" or "|TInterface\\Buttons\\UI-PlusButton-Up:20:20|t"),
    right2 = "", pct = pct, barColor = color,
    tip = open and "Clic : replier" or "Clic : déplier",
    onClick = function() hub.gOpenT = hub.gOpenT or {}; hub.gOpenT[key] = not open; ns:ShowHub("guild") end }
end

-- Prochaine sortie (non annulée, encore affichée 6 h après son début)
local function nextEvent()
  local e1
  for _, e in pairs((ns:GuildDB() or {}).events or {}) do
    if not e.cancel and (e.date or 0) > time() - 6 * 3600 and (not e1 or e.date < e1.date) then e1 = e end
  end
  return e1
end
ns._GuildNextEvent = nextEvent -- (tableau de bord : TableauBord.lua)
local function dayName(t) return ns.DAYS[(date("*t", t).wday + 5) % 7 + 1] end
-- Infobulle de chaque entrée du menu : ce qui s'y passe maintenant (gardé 5 s)
local navInfo = { at = -100, v = {} }
function ns._GuildNavInfo()
  local now = GetTime()
  if navInfo.guild == ns.GuildKey() and now - navInfo.at < 5 and now >= navInfo.at then return navInfo.v end
  local v = {}
  navInfo = { at = now, v = v, guild = ns.GuildKey() }
  if not ns.GuildKey() then return v end
  local memberOf, people, on, nP, nOn = {}, {}, {}, 0, 0
  for _, p in ipairs(ns.GuildPlayers and ns:GuildPlayers() or {}) do for _, n in ipairs(p.chars) do memberOf[n] = p.main end end
  for name, r in pairs(ns:GuildRoster()) do
    local who = memberOf[name] or name
    if not people[who] then people[who] = true; nP = nP + 1 end
    if r.online and not on[who] then on[who] = true; nOn = nOn + 1 end
  end
  if nP > 0 then
    v["g:overview"] = nOn .. " en ligne"
    v["g:members"] = nP .. (nP > 1 and " membres" or " membre")
  end
  local e = nextEvent()
  v["g:events"] = e and (dayName(e.date) .. " " .. ns.Date("%d/%m à %H:%M", e.date)) or "Rien de prévu"
  local seen, n = {}, 0
  for _, t in pairs(ns:ProfessionMembers()) do
    for _, m in ipairs(t) do
      local who = memberOf[m.name] or m.name
      if not seen[who] then seen[who] = true; n = n + 1 end
    end
  end
  if n > 0 then v["g:artisans"] = n .. (n > 1 and " artisans" or " artisan") end
  local gold = 0
  for _, c in pairs(ns:GBank().contents) do gold = math.max(gold, tonumber(c.money) or 0) end
  if gold > 0 then v["g:bank"] = ns.MoneyShort(gold) end
  return v
end

---------------------------------------------------------------------------
-- Chat de guilde, à droite de l'accueil : les messages, et une ligne pour écrire. Un message arrivé ne redessine que ce
-- panneau, jamais la page.
---------------------------------------------------------------------------
local showChat
do
local LINE_GAP, NAME_GAP, GROUP = 3, 9, 300 -- entre deux lignes, avant un nouveau nom ; même auteur en 5 min : un seul nom
local P, rows, atEnd = nil, {}, true
local chan = "g"
-- Replié (au départ) : une seule bande en bas de la page, avec le dernier message ; ouvert : le fil et la ligne pour écrire
local OPEN_H = 250
local function isOpen() return ns.db and ns.db.gChatOpen == true end
ns._GuildChatOpen = isOpen
local function num(v, d) return ns.isNum(v) and v or d end
local function dayText(t)
  local d = ns.Date("%d/%m/%Y", t)
  return d == ns.Date("%d/%m/%Y") and "Aujourd'hui" or d == ns.Date("%d/%m/%Y", time() - 86400) and "Hier" or dayName(t) .. " " .. ns.Date("%d/%m", t)
end
-- Ton prénom cité : la ligne ressort
local function names(text)
  local first = UnitName("player")
  if not ns.isStr(first) or #first < 3 then return false end
  local t, n = " " .. ns.Fold(text) .. " ", ns.Fold(first)
  return t:find("[^%w]" .. n:gsub("%p", "%%%0") .. "[^%w]") ~= nil
end
local function newLine(i)
  local r = CreateFrame("Frame", nil, P.child)
  r.hit = r:CreateTexture(nil, "BACKGROUND"); r.hit:SetTexture(WHITE); r.hit:SetPoint("TOPLEFT", -8, 1); r.hit:SetPoint("BOTTOMRIGHT", 0, -1)
  r.day = text(r, "GameFontHighlightSmall", 11); r.day:SetPoint("TOP"); r.day:SetJustifyH("CENTER")
  r.name = text(r, "GameFontNormal", 12, "bold"); r.name:SetJustifyH("LEFT")
  r.time = text(r, "GameFontHighlightSmall", 10); r.time:SetPoint("LEFT", r.name, "RIGHT", 8, 0)
  r.text = r:CreateFontString(nil, "OVERLAY", "GameFontHighlight"); setFont(r.text, "regular", 12); r.text:SetJustifyH("LEFT"); r.text:SetWordWrap(true)
  if r.text.SetNonSpaceWrap then r.text:SetNonSpaceWrap(true) end
  if r.text.SetSpacing then r.text:SetSpacing(2) end
  r.who = CreateFrame("Button", nil, r); r.who:SetPoint("TOPLEFT", r.name); r.who:SetPoint("BOTTOMRIGHT", r.name)
  r.who:SetScript("OnClick", function() if r.m and ns:GuildRoster()[r.m.who] then openSheet(r.m.who) end end)
  r.who:SetScript("OnEnter", function(self)
    if not (r.m and ns:GuildRoster()[r.m.who]) then return end
    GameTooltip:SetOwner(self, "ANCHOR_TOPLEFT"); ns.TrAdd(GameTooltip, "Clic : sa fiche", 1, 1, 1); GameTooltip:Show()
  end)
  r.who:SetScript("OnLeave", function() GameTooltip:Hide() end)
  -- Objets, recettes, quêtes… cités : infobulle au survol, clic comme dans la discussion du jeu
  if r.SetHyperlinksEnabled then pcall(r.SetHyperlinksEnabled, r, true) end
  pcall(r.SetScript, r, "OnHyperlinkEnter", function(self, link)
    if not (ns.isStr(link) and (link:find("^item") or link:find("^spell") or link:find("^enchant") or link:find("^quest"))) then return end
    GameTooltip:SetOwner(self, "ANCHOR_CURSOR"); pcall(GameTooltip.SetHyperlink, GameTooltip, link); GameTooltip:Show()
  end)
  pcall(r.SetScript, r, "OnHyperlinkLeave", function() GameTooltip:Hide() end)
  pcall(r.SetScript, r, "OnHyperlinkClick", function(_, link, full, button) if SetItemRef then pcall(SetItemRef, link, full, button) end end)
  rows[i] = r
  return r
end
local function bar()
  local over = math.max(0, num(P.child:GetHeight(), 0) - num(P.scroll:GetHeight(), 0))
  local h = num(P.scroll:GetHeight(), 0)
  P.thumb:SetShown(over > 1)
  if over > 1 then
    local th = math.max(24, h * h / (h + over))
    P.thumb:SetHeight(th); P.thumb:ClearAllPoints()
    P.thumb:SetPoint("TOPRIGHT", P.scroll, "TOPRIGHT", 8, -(h - th) * math.min(1, P.off / over))
  end
  if atEnd then P.more:Hide() end
  return over
end
local function goTo(off)
  local over = math.max(0, num(P.child:GetHeight(), 0) - num(P.scroll:GetHeight(), 0))
  P.off = math.max(0, math.min(over, off))
  atEnd = P.off >= over - 4
  P.scroll:SetVerticalScroll(P.off)
  if atEnd then ns:GuildChatRead(chan) end
  bar()
end
local function fill()
  local s, a = skin(), accent()
  local list = ns:GuildChatLines(chan)
  if not isOpen() then
    -- (replié : le dernier message sur la bande, rien d'autre à ranger)
    local m = list[#list]
    local c = m and classColor(m.class)
    P.peek:SetText(m and string.format("|cff%02x%02x%02x%s|r  %s", math.floor(c[1] * 255), math.floor(c[2] * 255), math.floor(c[3] * 255), ns.ShortName(m.who), (m.text:gsub("\n", " "))) or "")
    P.peek:SetTextColor(rgb(s.muted))
    return
  end
  local w = num(P.scroll:GetWidth(), 440)
  if w < 100 then w = 440 end
  P.child:SetWidth(w)
  -- Tu relis d'anciens messages : celui du haut reste à sa place, même quand un nouveau pousse le plus vieux dehors
  local keep, gap
  if not atEnd then
    for _, r in ipairs(rows) do if r:IsShown() and r.m and r.y + r.h > P.off then keep, gap = r.m, P.off - r.y break end end
  end
  local y, prev = 4, nil
  for i, m in ipairs(list) do
    local r = rows[i] or newLine(i)
    r.m = m
    local newDay = not prev or date("%Y%m%d", prev.t) ~= date("%Y%m%d", m.t)
    local head = newDay or prev.who ~= m.who or m.t - prev.t > GROUP
    local top = 0
    r.day:SetShown(newDay)
    if newDay then r.day:SetText(dayText(m.t)); r.day:SetTextColor(rgb(s.muted)); top = 22 end
    r.name:SetShown(head); r.time:SetShown(head); r.who:SetShown(head)
    if head then
      r.name:ClearAllPoints(); r.name:SetPoint("TOPLEFT", 0, -top)
      ns.SetShownText(r.name, ns.ShortName(m.who)); r.name:SetTextColor(rgb(classColor(m.class)))
      r.time:SetText(date("%H:%M", m.t)); r.time:SetTextColor(rgb(s.muted))
      top = top + 17
    end
    r.text:ClearAllPoints(); r.text:SetPoint("TOPLEFT", 0, -top); r.text:SetWidth(w - 4)
    local shown = m.text
    local f = C_ChatInfo and C_ChatInfo.ReplaceIconAndGroupExpressions
    if f then local ok, v = pcall(f, shown, false, true); if ok and ns.isStr(v) then shown = v end end
    r.text:SetText(shown); r.text:SetTextColor(rgb(s.text))
    local h = top + num(r.text:GetStringHeight(), 14)
    local cited = names(m.text)
    r.hit:SetShown(cited)
    if cited then r.hit:SetVertexColor(a[1], a[2], a[3], 0.1) end
    r.y, r.h = y + ((head and i > 1) and NAME_GAP or 0), h
    r:SetSize(w, h); r:ClearAllPoints(); r:SetPoint("TOPLEFT", P.child, "TOPLEFT", 0, -r.y)
    if keep and m.t == keep.t and m.who == keep.who and m.text == keep.text then P.off, keep = r.y + gap, nil end
    y = r.y + h + LINE_GAP
    r:Show()
    prev = m
  end
  for i = #list + 1, #rows do rows[i]:Hide() end
  P.child:SetHeight(math.max(10, y + 4))
  P.empty:SetShown(#list == 0)
  goTo(atEnd and 1e9 or P.off)
end
local function look()
  local s = skin()
  local open = isOpen()
  local unread = not open and (ns:GuildChatUnread("g") + (ns:GuildChatOfficer() and ns:GuildChatUnread("o") or 0)) or 0
  fillRow(P.head, { header = chan == "o" and "Chat des officiers" or "Chat de guilde", count = unread > 0 and unread or nil })
  local off = ns:GuildChatOfficer() and open
  if chan == "o" and not ns:GuildChatOfficer() then chan = "g" end
  P.scroll:SetShown(open); P.edit:SetShown(open); P.peek:SetShown(not open)
  if not open then P.thumb:Hide(); P.more:Hide(); P.empty:Hide() end
  P.fold:SetLabel(open and "▼" or "▲")
  for _, b in ipairs(P.tabs) do
    local n = ns:GuildChatUnread(b.ch)
    b:SetShown(off); b:SetLabel(b.name .. ((b.ch ~= chan and n > 0) and (" (" .. n .. ")") or "")); b:SetActive(b.ch == chan)
  end
  P.empty:SetTextColor(rgb(s.muted))
  P.edit.box:SetColors(s.panel, s.border); P.edit:SetTextColor(rgb(s.text)); P.edit.hint:SetTextColor(rgb(s.muted))
  P.edit.hint:SetText(chan == "o" and "Écrire aux officiers…" or "Écrire à la guilde…")
  P.edit.hint:SetShown(P.edit:GetText() == "")
  local a = accent()
  P.thumb:SetVertexColor(a[1], a[2], a[3], 0.55)
  P.more:Restyle()
end
local function build()
  P = CreateFrame("Frame", nil, hub.body)
  P.off, P.tabs = 0, {}
  P.head = makeRow(P); P.head:SetHeight(HEAD_ROW_H - 2); P.head:SetPoint("TOPLEFT"); P.head:SetPoint("TOPRIGHT")
  -- Replier / ouvrir : la flèche, ou un clic sur la bande
  local function toggle()
    ns.db.gChatOpen = not isOpen() or nil
    atEnd = true
    ns:ShowHub("guild")
  end
  ns._GuildChatToggle = toggle
  P.fold = makeButton(P, "▲", 28, 22, toggle, "seg")
  P.fold:SetPoint("TOPRIGHT", -6, -4)
  P.hit = CreateFrame("Button", nil, P); P.hit:SetPoint("TOPLEFT"); P.hit:SetPoint("TOPRIGHT", -40, 0); P.hit:SetHeight(HEAD_ROW_H - 2)
  P.hit:SetScript("OnClick", toggle)
  P.hit:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_TOPLEFT")
    ns.TrAdd(GameTooltip, isOpen() and "Clic : replier le chat" or "Clic : ouvrir le chat de guilde", 1, 1, 1); GameTooltip:Show()
  end)
  P.hit:SetScript("OnLeave", function() GameTooltip:Hide() end)
  P.peek = text(P, "GameFontHighlight", 12); P.peek:SetPoint("LEFT", P, "TOPLEFT", 190, -(HEAD_ROW_H - 2) / 2); P.peek:SetPoint("RIGHT", P, "TOPRIGHT", -46, 0)
  P.peek:SetJustifyH("LEFT"); P.peek:SetWordWrap(false)
  if P.fold.SetFrameLevel and P.head.GetFrameLevel then
    local lv = num(P.head:GetFrameLevel(), 1)
    P.hit:SetFrameLevel(lv + 2); P.fold:SetFrameLevel(lv + 3)
  end
  local x = -40
  for _, t in ipairs({ { "o", "Officiers", 92 }, { "g", "Guilde", 80 } }) do
    local b = makeButton(P, t[2], t[3], 22, function() chan, atEnd = t[1], true; ns:GuildChatLoad(chan); ns:GuildChatRead(chan); look(); fill() end, "seg")
    b.ch, b.name = t[1], t[2]
    b:SetPoint("TOPRIGHT", x, -4); x = x - t[3] - 4
    if b.SetFrameLevel and P.head.GetFrameLevel then b:SetFrameLevel((num(P.head:GetFrameLevel(), 1)) + 3) end
    P.tabs[#P.tabs + 1] = b
  end
  P.edit = CreateFrame("EditBox", nil, P)
  P.edit:SetHeight(30); P.edit:SetPoint("BOTTOMLEFT", 0, 0); P.edit:SetPoint("BOTTOMRIGHT", -4, 0)
  P.edit:SetAutoFocus(false); P.edit:SetMaxLetters(255); setFont(P.edit, "regular", 12); P.edit:SetTextInsets(10, 10, 0, 0); P.edit:SetJustifyH("LEFT")
  P.edit.box = box(P.edit, "BACKGROUND", 7)
  P.edit.hint = text(P.edit, "GameFontHighlight", 12); P.edit.hint:SetPoint("LEFT", 10, 0); P.edit.hint:SetJustifyH("LEFT")
  P.edit:SetScript("OnTextChanged", function(self) self.hint:SetShown(self:GetText() == "") end)
  P.edit:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
  -- Entrée : envoie et rend le clavier au jeu, comme la discussion du jeu ; texte gardé si le message n'est pas parti
  P.edit:SetScript("OnEnterPressed", function(self)
    local ok, why = ns:GuildChatSend(chan, self:GetText())
    if ok then self:SetText(""); atEnd = true end
    if why then ns.Notice(why) end
    self:ClearFocus()
  end)
  -- Maj + clic sur un objet pendant que tu écris ici : son lien arrive dans cette ligne
  local last, at
  local function insert(link)
    if not (ns.isStr(link) and P.edit:IsVisible() and P.edit:HasFocus()) then return end
    if link == last and at == GetTime() then return end
    last, at = link, GetTime()
    P.edit:Insert(link)
    return true
  end
  ns.GuildChatLink = insert
  if hooksecurefunc then
    if type(ChatFrameUtil) == "table" and ChatFrameUtil.InsertLink then hooksecurefunc(ChatFrameUtil, "InsertLink", insert) end
    if ChatEdit_InsertLink then hooksecurefunc("ChatEdit_InsertLink", insert) end
  end
  P.scroll = CreateFrame("ScrollFrame", nil, P)
  P.scroll:SetPoint("TOPLEFT", 4, -HEAD_ROW_H - 2); P.scroll:SetPoint("BOTTOMRIGHT", -14, 38)
  if P.scroll.SetClipsChildren then P.scroll:SetClipsChildren(true) end
  P.child = CreateFrame("Frame", nil, P.scroll); P.child:SetSize(440, 10); P.scroll:SetScrollChild(P.child)
  P.scroll:EnableMouseWheel(true)
  P.scroll:SetScript("OnMouseWheel", function(_, d) goTo(P.off - d * 48) end)
  P.thumb = P:CreateTexture(nil, "ARTWORK"); P.thumb:SetTexture(WHITE); P.thumb:SetWidth(4); P.thumb:Hide()
  P.empty = text(P, "GameFontHighlight", 12); P.empty:SetPoint("TOPLEFT", P.scroll, "TOPLEFT", 4, -8); P.empty:SetPoint("RIGHT", P.scroll, "RIGHT", -4, 0)
  P.empty:SetJustifyH("LEFT"); P.empty:SetText("Aucun message pour l'instant. Écris le premier !")
  P.more = makeButton(P, "Nouveaux messages", 150, 24, function() atEnd = true; goTo(1e9) end)
  P.more:SetPoint("BOTTOM", P.scroll, "BOTTOM", 0, 6); P.more:Hide()
  hub.craftViews.gchat = P -- (gardé affiché quand la page se redessine : la ligne en train d'être écrite garde le clavier)
end
local due = false
function ns._GuildChatHeight() return isOpen() and OPEN_H or HEAD_ROW_H end
function ns._GuildChatRows() return rows end -- (tests)
function ns._GuildChatNew(ch)
  if not P or not P:IsVisible() or due then return end
  due = true
  C_Timer.After(0.05, function()
    due = false
    if not P:IsVisible() then return end
    local before = atEnd
    look(); fill()
    if ch == chan and not before and isOpen() then P.more:Show() end
  end)
end
function showChat(top)
  if not P then build() end
  if not P:IsShown() then atEnd = true end
  -- En bas de la page, sur toute la largeur à gauche des membres ; au-dessus : les cartes et la liste
  local h = ns._GuildChatHeight()
  P:ClearAllPoints(); P:SetPoint("TOPLEFT", hub.body, "BOTTOMLEFT", 10, h); P:SetPoint("BOTTOMRIGHT", hub.body, "BOTTOMRIGHT", -ns._CONTACTS_W - 16, 0)
  hub.kept = P
  P:Show()
  ns._Well(P, -10, 6, 0, -5)
  ns._ShowContacts(P, top)
  if ns._ShowBoard then ns._ShowBoard(P, top - 88, ns._CONTACTS_W + 16) end
  ns:GuildChatLoad(chan)
  if isOpen() and atEnd then ns:GuildChatRead(chan) end
  look(); fill()
  -- (hauteurs des textes sûres une fois la police posée)
  C_Timer.After(0.2, function() if P:IsVisible() then fill() end end)
end
end

GUILD_TABS.overview = function()
  local roster = ns:GuildRoster()
  local members = ns:GuildMembers()
  local maxLvl = (GetMaxPlayerLevel and GetMaxPlayerLevel()) or 60
  local total, online, addon, atMax = 0, 0, 0, 0
  local byClass, byBand, byRank, rankNames, onClass = {}, {}, {}, {}, {}
  for name, r in pairs(roster) do
    total = total + 1
    if r.online then online = online + 1 end
    if members[name] then addon = addon + 1 end
    if (r.level or 0) >= maxLvl then atMax = atMax + 1 end
    if r.online and (hub.gAllLevels or (r.level or 0) >= maxLvl) then onClass[r.class or "?"] = (onClass[r.class or "?"] or 0) + 1 end
    if hub.gAllLevels or (r.level or 0) >= maxLvl then byClass[r.class or "?"] = (byClass[r.class or "?"] or 0) + 1 end
    local b = bandOf(r.level)
    byBand[b] = (byBand[b] or 0) + 1
    local ri = r.rankIndex or 0
    byRank[ri] = (byRank[ri] or 0) + 1
    rankNames[ri] = rankNames[ri] or r.rank
  end
  -- Message du jour de la guilde, dans la bande en haut de la page
  -- (lecture fermée par le jeu pendant un combat, un boss ou un match : le dernier message lu reste affiché)
  local motd = ns._GuildMotdSeen or ""
  if not ns.Restricted() and C_GuildInfo and C_GuildInfo.GetMOTD then
    local okM, m = pcall(C_GuildInfo.GetMOTD)
    if okM and ns.isStr(m) then motd = m; ns._GuildMotdSeen = m end
  end
  -- (sans couleurs, liens ni images : du texte simple, sur une ligne)
  for _, p in ipairs({ "|c%x%x%x%x%x%x%x%x", "|cn[^:]*:", "|r", "|H.-|h", "|h", "|T.-|t", "|A.-|a", "|" }) do motd = motd:gsub(p, "") end
  motd = motd:gsub("%s+", " "):gsub("^ ", ""):gsub(" $", "")
  -- (écrit par la guilde : jamais traduit)
  ns.SetShownText(hub.pageSub, motd ~= "" and ("|cffffd100" .. ns.Tr("Message du jour") .. "|r   " .. motd) or "")
  local top = motd ~= "" and -48 or -4
  -- Un membre = une personne : son principal et ses rerolls (connus par les fiches de l'addon) comptent une fois,
  -- comme sur la page Membres ; un personnage sans l'addon compte pour un membre
  local memberOf = {}
  for _, p in ipairs(ns.GuildPlayers and ns:GuildPlayers() or {}) do
    memberOf[p.main] = p.main
    for _, n in ipairs(p.chars) do memberOf[n] = p.main end
  end
  local people, peopleOn, people60, peopleAddon = {}, {}, {}, {}
  for name, r in pairs(roster) do
    local who = memberOf[name] or name
    people[who] = true
    if r.online then peopleOn[who] = true end
    if (r.level or 0) >= maxLvl then people60[who] = true end
    if members[name] then peopleAddon[who] = true end
  end
  local function count(t) local n = 0; for _ in pairs(t) do n = n + 1 end; return n end
  local nPeople, nOn, n60, nAddon = count(people), count(peopleOn), count(people60), count(peopleAddon)
  local list = {}
  if total == 0 then placeList(0); return list, "La liste de la guilde n'est pas encore chargée : ouvre une fois la fenêtre de guilde du jeu (touche J)." end
  local function pct(n) return nPeople > 0 and n / nPeople * 100 or 0 end
  showTiles({
    { tostring(nPeople), "Membres", "Interface\\Icons\\INV_Shirt_GuildTabard_01" },
    { tostring(nOn), "Membres en ligne", "Interface\\Icons\\Spell_Holy_PrayerOfSpirit", pct(nOn), { 0.35, 1, 0.45 } },
    { tostring(n60), "Membres au niveau " .. maxLvl, "Interface\\Icons\\Achievement_Level_60", pct(n60) },
    { tostring(nAddon), nAddon > 1 and "Membres avec l'addon" or "Membre avec l'addon", "Interface\\Icons\\INV_Misc_Book_09", pct(nAddon) },
  }, top, nil, ns._CONTACTS_W + 16)
  -- En haut, les tuiles puis les cartes du tableau de bord (TableauBord.lua) ; dessous, la liste ; en bas, le chat de
  -- guilde, repliable ; à droite, les membres (Contacts.lua)
  local board = ns._ShowBoard and (ns._BOARD_H + 14) or 0
  placeList(top - 94 - board)
  hub.scroll:SetPoint("BOTTOMRIGHT", hub.body, "BOTTOMRIGHT", -ns._CONTACTS_W - 16, ns._GuildChatHeight() + 16)
  showChat(top)
  -- Composition
  local classTotal = 0
  for _, n in pairs(byClass) do classTotal = classTotal + n end
  list[#list + 1] = { header = hub.gAllLevels and "Personnages · tous niveaux" or ("Personnages de niveau " .. maxLvl), count = classTotal }
  local order, known = {}, {}
  for _, c in ipairs(CLASS_ORDER) do known[c] = true; if byClass[c] then order[#order + 1] = c end end
  for c in pairs(byClass) do if not known[c] then order[#order + 1] = c end end
  for _, c in ipairs(order) do
    local n = byClass[c]
    local share = n / math.max(1, classTotal) * 100
    list[#list + 1] = { key = "ov:class:" .. c, title = className(c), titleColor = classColor(c), icon = classIcon(c), quality = 1,
      sub = (onClass[c] or 0) > 0 and (onClass[c] .. " en ligne") or "personne en ligne", right = tostring(n), right2 = string.format("%.0f %%", share),
      pct = share, barColor = classColor(c),
      onClick = function() showMembers({ class = c }) end, tip = "Clic : voir ces membres" }
  end
  -- Niveaux
  list[#list + 1] = { header = "Personnages par niveau", count = total }
  for i, b in ipairs(LEVEL_BANDS) do
    local n = byBand[i] or 0
    if n > 0 then
      list[#list + 1] = { key = "ov:band:" .. i, title = b[3], quality = 1, icon = "Interface\\Icons\\INV_Misc_PocketWatch_01",
        right = tostring(n), right2 = string.format("%.0f %%", n / total * 100), pct = n / total * 100,
        onClick = function() showMembers({ band = i }) end, tip = "Clic : voir ces membres" }
    end
  end
  -- Rangs
  local ranks = {}
  for ri in pairs(byRank) do ranks[#ranks + 1] = ri end
  table.sort(ranks)
  list[#list + 1] = { header = "Rangs", count = #ranks }
  for _, ri in ipairs(ranks) do
    local n = byRank[ri]
    list[#list + 1] = { key = "ov:rank:" .. ri, title = rankNames[ri] or ("Rang " .. ri), quality = 1, icon = "Interface\\Icons\\INV_Shirt_GuildTabard_01",
      sub = ri == 0 and "Maître de guilde" or nil, right = tostring(n), right2 = string.format("%.0f %%", n / total * 100),
      pct = n / total * 100, onClick = function() showMembers({ rank = ri, rankName = rankNames[ri] }) end, tip = "Clic : voir ces membres" }
  end
  return list
end

-- Fiche d'un membre, façon armurerie : équipement et enchantements, métiers, JcJ, harmonisations, autres personnages
local SHEET_SLOTS = { 1, 2, 3, 15, 5, 4, 19, 9, 10, 6, 7, 8, 11, 12, 13, 14, 16, 17, 18 }
local PROF_ICONS = { ["Minage"] = "Interface\\Icons\\Trade_Mining", ["Forge"] = "Interface\\Icons\\Trade_BlackSmithing",
  ["Couture"] = "Interface\\Icons\\Trade_Tailoring", ["Alchimie"] = "Interface\\Icons\\Trade_Alchemy",
  ["Ingénierie"] = "Interface\\Icons\\Trade_Engineering", ["Enchantement"] = "Interface\\Icons\\Trade_Engraving",
  ["Travail du cuir"] = "Interface\\Icons\\INV_Misc_ArmorKit_17", ["Herboristerie"] = "Interface\\Icons\\Spell_Nature_NatureTouchGrow",
  ["Dépeçage"] = "Interface\\Icons\\INV_Misc_Pelt_Wolf_01", ["Cuisine"] = "Interface\\Icons\\INV_Misc_Food_15",
  ["Secourisme"] = "Interface\\Icons\\Spell_Holy_SealOfSacrifice", ["Pêche"] = "Interface\\Icons\\Trade_Fishing",
  ["Crochetage"] = "Interface\\Icons\\Spell_Nature_MoonKey" }
-- Accès fait : fiche reçue (att) ou fiche d'un de tes personnages (détection + correction à la main)
local function attDone(m, key)
  if m.att then return m.att[key] and true or false end
  return ns.AttOf(m, key)
end

local function memberSheet(name)
  local roster = ns:GuildRoster()
  local r = roster[name] or {}
  local m = ns:MyChars()[name] or ns:GuildMembers()[name]
  local class = (m and m.class) or r.class
  local level = (m and m.level) or r.level
  local who = {}
  if level then who[#who + 1] = "Niveau " .. level end
  if m and m.race and m.race ~= "" then who[#who + 1] = RACE_NAMES[m.race] or m.race end
  who[#who + 1] = className(class)
  if m and ns.SpecLine(m) then who[#who + 1] = ns.SpecLine(m) end
  if r.rank then who[#who + 1] = r.rank end
  -- De quand date sa fiche (heure d'envoi par lui), et depuis quand il est absent, si le jeu le dit
  local mine = name == ns.GuildMe() or ns:MyChars()[name] ~= nil
  if m and not mine and (m.t or 0) > 0 then
    who[#who + 1] = "|cff9a9a9a" .. ns.FrEn("fiche du ", "sheet from ") .. ns.Date("%d/%m", m.t) .. (ns.isStr(m.ver) and m.ver ~= "" and (" · addon " .. m.ver) or "") .. "|r"
  end
  local okS, away = false, nil
  if r.level and not r.online and not mine and ns._ContactSince then okS, away = pcall(ns._ContactSince, r) end
  away = okS and ns.isStr(away) and ns.FrEn("Hors ligne depuis ", "Offline for ") .. away or ""
  hub.pageSub:SetText("Fiche de " .. ns.ShortName(name) .. " : équipement, métiers, PvP et harmonisations (partagés par l'addon).")
  local list = {}
  list[#list + 1] = { key = "sheet:" .. name, rawTitle = true, title = ns.ShortName(name), titleColor = classColor(class), icon = classIcon(class), quality = 1,
    sub = table.concat(who, " · "), right = (m and m.ilvl and m.ilvl > 0) and string.format("iLvl %.1f", m.ilvl) or "",
    right2 = (r.online and r.zone and r.zone ~= "") and r.zone or away, online = r.online and true or false, pct = m and m.pct }
  if not m then
    list[#list + 1] = { header = "Fiche" }
    list[#list + 1] = { title = "N'a pas encore l'addon", quality = 1, icon = "Interface\\Icons\\INV_Misc_QuestionMark",
      sub = ns.FrEn("Le jeu ne donne que son rang, son niveau, sa classe, sa zone, sa note et ses métiers.", "The game only gives rank, level, class, zone, note and professions.") }
    -- Ce que la liste de guilde du jeu dit déjà : métiers (niveau seulement s'il est connu, comme sur la page Membres), note
    local gdb = ns:GuildDB() or {}
    local gp, gs = (gdb.gameProfs or {})[name] or {}, (gdb.gameSpecs or {})[name] or {}
    if #gp > 0 then
      list[#list + 1] = { header = ns.FrEn("Métiers (liste du jeu)", "Professions (game list)"), count = #gp }
      for _, p in ipairs(gp) do
        local lv = tonumber(p.r) or 0
        list[#list + 1] = { title = p.n .. (gs[p.n] and ("  |cffffd100" .. gs[p.n] .. "|r") or ""), quality = 1, icon = PROF_ICONS[p.n] or "Interface\\Icons\\INV_Misc_Note_01",
          right = lv > 1 and tostring(lv) or "" }
      end
    end
    if ns.isStr(r.note) and r.note ~= "" then
      list[#list + 1] = { header = ns.FrEn("Note de guilde", "Guild note") }
      list[#list + 1] = { rawTitle = true, title = r.note, quality = 1, icon = "Interface\\Icons\\INV_Misc_Note_02" }
    end
    return list
  end
  -- Équipement
  local gear = ns.ParseGear(m.gear)
  local count = 0
  for _ in pairs(gear or {}) do count = count + 1 end
  local unread = gear and (count == 0 or m.ilvl == 0)
  list[#list + 1] = { header = "Équipement", count = gear and count or nil }
  if not gear then
    list[#list + 1] = { title = "Pas encore partagé", quality = 1, icon = "Interface\\Icons\\INV_Misc_QuestionMark",
      sub = "Ce membre doit mettre l'addon à jour pour partager son équipement." }
  elseif count == 0 then
    list[#list + 1] = { title = ns.FrEn("Pas encore lu", "Not read yet"), quality = 1, icon = "Interface\\Icons\\INV_Misc_QuestionMark",
      sub = ns.FrEn("Son équipement arrivera avec sa prochaine fiche.", "Their gear will come with their next sheet.") }
  else
    for _, slot in ipairs(SHEET_SLOTS) do
      local g = gear[slot]
      if g then
        local ench
        if g.ench > 0 then
          local e = ns.EnchantByEffect and ns.EnchantByEffect(g.ench, slot, "item:" .. g.id)
          ench = "|cff00ff00" .. (e and ns:EnchantName(e) or ("enchantement n° " .. g.ench)) .. "|r"
        elseif ns.SLOT_NAMES[slot] then
          local ok, can = pcall(ns.IsEnchantable, ns, slot, "item:" .. g.id)
          if ok and can then
            local okw, w = pcall(ns.EnchantSlotWord, ns, slot, "item:" .. g.id)
            ench = "|cffff4040sans " .. ((okw and w) or "enchantement") .. "|r"
          end
        end
        local okl, il = pcall(ns.GetItemLevel, "item:" .. g.id)
        list[#list + 1] = { id = g.id, hyper = "item:" .. g.id .. ":" .. g.ench, sub = slotLabel(slot) .. (ench and (" · " .. ench) or ""),
          right = (okl and il) and ("iLvl " .. il) or "" }
      end
    end
  end
  -- Métiers
  if m.profs and #m.profs > 0 then
    list[#list + 1] = { header = "Métiers", count = #m.profs }
    for _, p in ipairs(m.profs) do
      local n = 0
      local codes = m.recipes and m.recipes[p.n]
      if ns.isStr(codes) then for _ in codes:gmatch("[^,]+") do n = n + 1 end end
      list[#list + 1] = { title = p.n .. (ns.isStr(p.s) and ("  |cffffd100" .. p.s .. "|r") or ""), quality = 1, icon = PROF_ICONS[p.n] or "Interface\\Icons\\INV_Misc_Note_01",
        sub = n > 0 and (n .. (n > 1 and " recettes partagées" or " recette partagée")) or "",
        right = tostring(p.r or 0) .. ((p.m and p.m > 0) and (" / " .. p.m) or ""),
        pct = (p.m and p.m > 0) and ((p.r or 0) / p.m * 100) or nil }
    end
  end
  -- JcJ
  local hk, rank = (m.pvp or ""):match("^(%d+)%.(%d+)$")
  if hk then
    list[#list + 1] = { header = "PvP" }
    list[#list + 1] = { title = "Victoires honorables", quality = 1, icon = "Interface\\Icons\\" .. ns.PVP_ICON, right = fmtInt(tonumber(hk)) }
    local rk, rname, rnum = tonumber(rank), nil, nil
    if rk > 0 then
      rnum = math.min(14, rk)
      rname = ns:PvPRankTitle(rnum, (UnitFactionGroup and UnitFactionGroup("player")) == "Horde")
    end
    list[#list + 1] = { title = "Rang", quality = 1, badge = rnum or 0, horde = UnitFactionGroup and UnitFactionGroup("player") == "Horde",
      right = rk > 0 and (rname or "?") or "aucun", right2 = (rnum and rnum > 0) and ("rang " .. rnum) or "" }
    local w = ns.ParsePvPShare(m.pvpw)
    if w and w.points then
      list[#list + 1] = { title = "Points de rang", quality = 1, icon = "Interface\\Icons\\INV_Misc_Note_01", right = fmtInt(w.points),
        right2 = (w.gain and w.gain > 0) and ("+" .. fmtInt(w.gain) .. ns.FrEn(" cette semaine", " this week")) or "" }
    end
  end
  -- Harmonisations
  list[#list + 1] = { header = "Harmonisations" }
  -- (raid encore fermé sur Forever : dans un groupe replié, comme sur la page Accès aux raids qui ne les montre pas)
  local shut, shutDone = {}, 0
  for _, a in ipairs(ns.ATTUNEMENTS) do if ns.AttuneForMe(a) then
    local steps = ns:AttuneSteps(a)
    local total = steps and #steps or 0
    local st = (m.attStep and m.attStep[a.key]) or 0
    local done = attDone(m, a.key)
    local closed = ns:AttuneState(a.key) == "closed"
    if closed and done then shutDone = shutDone + 1 end
    local to = closed and shut or list
    to[#to + 1] = { title = a.name, quality = 1, indent = closed and 24 or nil, icon = attIcon(a), titleColor = done and { 0.3, 1, 0.4 } or nil,
      right = done and "|cff00ff00Fait|r" or ((st > 0 and total > 0) and (st .. " / " .. total) or "—"),
      pct = done and 100 or ((total > 0 and st > 0) and (st / total * 100) or nil) }
  end end
  if #shut > 0 then
    local open = gOpen("sheet:shut")
    list[#list + 1] = groupRow("sheet:shut", ns.FrEn("Pas encore ouverts sur Forever", "Not open on Forever yet"), "Interface\\Icons\\INV_Misc_PocketWatch_01", nil,
      shutDone > 0 and (shutDone .. ns.FrEn(shutDone > 1 and " déjà faits" or " déjà fait", " already done")) or "", #shut, open)
    if open then for _, x in ipairs(shut) do list[#list + 1] = x end end
  end
  -- Autres personnages du même joueur
  -- Tes propres personnages : le principal vient de tes réglages (ta copie locale n'a pas le champ « main »)
  local main = m.main or ((ns:MyChars()[name] and ns.db.mains and ns.db.mains[ns.GuildKey()]) or name)
  local alts, members = {}, ns:GuildMembers()
  for n, x in pairs(members) do
    if n ~= name and (n == main or (x.main or n) == main) then alts[#alts + 1] = n end
  end
  table.sort(alts)
  if #alts > 0 then
    list[#list + 1] = { header = "Autres personnages", count = #alts }
    for _, n in ipairs(alts) do
      local x = members[n]
      list[#list + 1] = { rawTitle = true, title = ns.ShortName(n) .. (n == main and "  |cffffd100(" .. ns.Tr("principal") .. ")|r" or ""), titleColor = classColor(x.class),
        icon = classIcon(x.class), quality = 1, sub = "Niveau " .. (x.level or "?") .. " · " .. className(x.class),
        right = x.ilvl and string.format("iLvl %.1f", x.ilvl) or "", onClick = function() openSheet(n) end }
    end
  end
  if m.note and m.note ~= "" then
    list[#list + 1] = { header = "Note" }
    list[#list + 1] = { title = m.note, quality = 1, icon = "Interface\\Icons\\INV_Misc_Note_02" }
  end
  return list
end

-- Versions de l'addon : comparaison « 3.9.2 » > « 3.9.1 » (morceaux numériques)
local function verParts(v) local t = {}; for d in tostring(v or ""):gmatch("%d+") do t[#t + 1] = tonumber(d) end; return t end
local function verNewer(a, b)
  local x, y = verParts(a), verParts(b)
  for i = 1, math.max(#x, #y) do
    local p, q = x[i] or 0, y[i] or 0
    if p ~= q then return p > q end
  end
  return false
end
ns._VerNewer = verNewer

-- Aperçu 3D : les joueurs connectés (avec l'addon) côte à côte dans un même cadre, leur familier derrière eux
-- (chasseur, démoniste) ; pas de zoom. Page « Aperçu » du menu Guilde (« Vitrine » jusqu'au 11/12/2026).
-- Scène de la cabine d'essayage du jeu (ns.SetSceneActor, Hub.lua). Le jeu ne dessine tel qu'il est (sexe, peau,
-- visage, cheveux, transmogrification) qu'un joueur proche : groupe ou raid, cible, nom affiché. Pour les autres,
-- un aperçu signalé : ton personnage dans sa race avec son équipement (même sexe que toi), ou un joueur proche de
-- sa race et de son sexe avec son équipement, ou un modèle du jeu habillé comme lui (11/12/2026) ; sinon son portrait de
-- race avec l'emblème de sa classe.
-- Tout le monde sur une seule page (demandé le 11/12/2026), sur une ou plusieurs rangées ; au-delà de 40, une page de plus.
-- Un personnage en 3D prend une place, un portrait 0,75 ; en plus, 0,6 pour un familier et 0,35 pour une arme à deux
-- mains, tenue en travers (demandé le 10/12/2026 : personne sur son voisin, familiers plus grands, derrière leur maître)
local SHOW_N, PET_W, FACE_W, LONG_W = 40, 0.6, 0.75, 0.35
-- Armes : celles de chacun, en main (demandé le 10/12/2026). L'arme à distance n'est pas portée en même temps.
local HANDS = { [16] = "MAINHANDSLOT", [17] = "SECONDARYHANDSLOT" }
local showN, bareN = 0, 0 -- connectés avec l'addon, et sans (sous-titre de l'onglet)
-- Comment montrer ce membre : "me", "unit" (son vrai personnage), "approx" (ta silhouette dans sa race), "borrow"
-- (un joueur proche de sa race et de son sexe), "figure" (un modèle du jeu), "other" (autre sexe que toi : ta silhouette
-- dans sa race) ou "portrait" ; puis l'unité dessinée et la race imposée
-- Modèle du jeu : accepte-t-il ses vêtements ? « nil » : pas encore vu ; la réponse du jeu est vérifiée la première fois
-- (proveFigure), le portrait reste affiché en attendant. Gardée pour l'analyse dans WFO_DB.figure3D.
local figureOK
local function showMode(name, rec)
  if name == ns.GuildMe() then return "me", "player" end
  local u = ns.LookUnitOf and ns.LookUnitOf(name)
  if u then return "unit", u end
  local raceID = ns.RaceIDOf and ns.RaceIDOf(rec.race)
  if not raceID or not ns.isStr(rec.gear) or rec.gear == "" then return "portrait" end
  local mySex = UnitSex and UnitSex("player") or 2
  local myRace = UnitRace and select(3, UnitRace("player"))
  -- (fiche d'avant 3.9.3 : sexe non transmis, compté comme le tien)
  if (rec.sex or mySex) == mySex then return "approx", "player", raceID ~= myRace and raceID or nil end
  local look = ns.LookAlike and ns.LookAlike(raceID, rec.sex)
  if look then return "borrow", look end
  -- (déjà vérifié avec cette version du jeu, une autre fois : réussi ou non)
  local seen = figureOK == nil and ns.db.figure3D
  if seen and seen.build == (GetBuildInfo and select(2, GetBuildInfo()) or nil) then figureOK = seen.ok and true or false end
  if figureOK ~= false and ns.STUDIO_BARE and ns.STUDIO_BARE[raceID] then return "figure", nil, raceID end
  -- Le jeu n'habille pas ses modèles (essai du 11/12/2026, version 71346 : aucune pièce sur 12) : sa race et sa tenue sur
  -- ta silhouette, comme l'essayage d'une autre race de la page Transmo (demandé le 11/12/2026) ; le sexe, aucune
  -- fonction du jeu ne le change
  return "other", "player", raceID ~= myRace and raceID or nil
end
-- (une seule fois par membre et par affichage : la liste des joueurs proches est longue à parcourir)
local modes = {}
local function modeOf(name, rec)
  local m = modes[name]
  if not m then m = { showMode(name, rec) }; modes[name] = m end
  return m[1], m[2], m[3]
end
-- Sa tenue sur le personnage de la scène (aperçus seulement) : son apparence portée, transmogrifications comprises,
-- remise comme la cabine d'essayage (SetItemTransmogInfo, arme principale avec son arme liée) ; fiche d'avant 3.9.5 :
-- ses objets équipés. Données pas encore reçues (résultat 3, Enum.ItemTryOnReason) : nouvel essai.
-- Emplacements qu'il laisse vides (tabard, chemise, seconde main…) : vidés un par un (UndressSlot), pour ne jamais garder
-- les tiens sur ta silhouette. still() : la case montre toujours ce membre (sinon, plus de nouvel essai).
local function wearGear(actor, rec, still, tries)
  local pending, worn = false, {}
  pcall(actor.Undress, actor)
  -- (la main qui reçoit la prochaine arme : remise à zéro, comme la boutique du jeu avant d'en montrer une)
  if actor.ResetNextHandSlot then pcall(actor.ResetNextHandSlot, actor) end
  local look = ns.RecordLook(rec)
  if look and actor.SetItemTransmogInfo and ItemUtil and ItemUtil.CreateItemTransmogInfo then
    for slot = 1, 19 do
      local l = look[slot]
      if l then
        worn[slot] = true
        local okI, info = pcall(ItemUtil.CreateItemTransmogInfo, l.a, l.s, l.i)
        if okI and info then
          -- (arme principale seule, sans arme liée : DressUpFrames.lua)
          if slot == 16 and l.s == 0 and info.ConfigureSecondaryForMainHand then pcall(info.ConfigureSecondaryForMainHand, info, false) end
          local ok, res = pcall(actor.SetItemTransmogInfo, actor, info, slot, true)
          if ok and res == 3 then pending = true end
        end
      end
    end
  else
    local gear = ns.ParseGear(rec.gear) or {}
    for slot = 1, 17 do
      local g = gear[slot]
      if g and g.id and g.id > 0 then
        worn[slot] = true
        if C_Item and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, g.id) end
        local ok, res = pcall(actor.TryOn, actor, "item:" .. g.id, HANDS[slot])
        if ok and res == 3 then pending = true end
      end
    end
    local t = gear[19]
    if t and t.id and t.id > 0 then worn[19] = true; pcall(actor.TryOn, actor, "item:" .. t.id) end
  end
  if actor.UndressSlot then
    for slot = 1, 19 do if not worn[slot] then pcall(actor.UndressSlot, actor, slot) end end
  end
  tries = tries or 0
  if pending and tries < 8 and C_Timer then -- (3 essais, 2,4 s : un membre restait sans tenue, capture du 01/01/2027)
    C_Timer.After(0.8, function() if still() then wearGear(actor, rec, still, tries + 1) end end)
  end
end
-- Une de tes armes dans ses mains, alors que ce n'est pas la sienne ?
local function holdsMine(actor, rec)
  local his = ns.RecordLook(rec)
  local mine = ns.ParseLook(ns.db.wornLook and ns.db.wornLook[ns.charKey or "?"])
  if not (his and mine and actor.GetItemTransmogInfo) then return false end
  for slot in pairs(HANDS) do
    local ok, info = pcall(actor.GetItemTransmogInfo, actor, slot)
    local a = ok and type(info) == "table" and info.appearanceID
    if ns.isNum(a) and a > 0 and mine[slot] and a == mine[slot].a and not (his[slot] and his[slot].a == a) then return true end
  end
  return false
end
-- Le modèle du jeu porte-t-il vraiment sa tenue ? Relu sur le personnage une fois chargé : au moins la moitié de ses pièces
local function proveFigure(actor, rec, still, tries)
  if figureOK ~= nil or not still() then return end
  local look, gear = ns.RecordLook(rec), ns.ParseGear(rec.gear) or {}
  local want, got = 0, 0
  local okL, loaded = pcall(actor.IsLoaded, actor)
  loaded = okL and loaded and true or false
  for slot = 1, 17 do
    local has = look and look[slot] and ns.isNum(look[slot].a) and look[slot].a > 0 or not look and gear[slot] and (gear[slot].id or 0) > 0
    if has and slot ~= 2 and (slot < 11 or slot > 14) then -- (cou, anneaux et bijoux ne se voient pas)
      want = want + 1
      local ok, info = pcall(actor.GetItemTransmogInfo, actor, slot)
      local a = ok and type(info) == "table" and info.appearanceID
      if ns.isNum(a) and a > 0 then got = got + 1 end
    end
  end
  local good = loaded and want > 0 and got * 2 >= want
  -- (tenue pas encore reçue du jeu : relue quelques fois)
  if not good and tries < 5 then C_Timer.After(1.2, function() proveFigure(actor, rec, still, tries + 1) end) return end
  figureOK = good
  ns.db.figure3D = { at = time(), build = GetBuildInfo and select(2, GetBuildInfo()) or nil, ok = good, loaded = loaded, want = want, got = got }
  if hub:IsShown() and hub.page == "guild" and (hub.gtab == "showcase" or hub.gtab == "pvp") then ns:ShowHub("guild") end
end
ns._FigureOK = function(v) figureOK = v end -- (tests)
local function dressCell(c, name, rec, mode, unit, raceID)
  -- (même membre, même façon, même équipement : rien à recharger ; le jeton d'un joueur proche peut changer)
  local key = mode .. "|" .. name .. "|" .. (rec.gear or "") .. "|" .. (rec.look or "")
  if c.dressKey == key and c.actor then return true end
  local file, sex
  if mode == "figure" then file, sex = rec.race, rec.sex
  elseif mode == "me" or mode == "approx" or mode == "other" then
    file, sex = rec.race or (UnitRace and select(2, UnitRace("player"))), UnitSex and UnitSex("player") or 2
  else
    file, sex = select(2, UnitRace(unit)), UnitSex(unit)
  end
  local preview = mode ~= "me" and mode ~= "unit"
  -- (le jeu réutilise ses personnages d'une case à l'autre : les essais en attente de l'ancien membre s'arrêtent)
  local token = {}
  c.dressToken = token
  local function still() return c.dressToken == token and c.actor ~= false end
  local function loaded(a) if c.actor == a and preview and still() then wearGear(a, rec, still) end end
  local actor
  if mode == "figure" then actor = ns.SetSceneFigure(c.ms, file, sex, raceID, loaded)
  else actor = ns.SetSceneActor(c.ms, unit, file, sex, raceID, loaded, preview) end
  c.actor = actor or false
  if not actor then c.dressKey = false; return false end
  c.dressKey = key
  if preview then
    wearGear(actor, rec, still)
    -- (contrôlé une fois le personnage chargé : jamais ton arme à la place de la sienne)
    if mode == "figure" then C_Timer.After(1.2, function() if c.actor == actor then proveFigure(actor, rec, still, 1) end end)
    else C_Timer.After(1.5, function() if still() and c.actor == actor and holdsMine(actor, rec) then wearGear(actor, rec, still) end end) end
  end
  if c.ms.wide and c.ms.wide > 1 then ns.WidenScene(c.ms, c.ms.wide) end
  return true
end
-- Portrait de sa race et de son sexe (icônes du jeu, GetRaceAtlas : SharedUtils.lua de Forever)
local function raceIcon(rec)
  if not (ns.isStr(rec.race) and GetRaceAtlas) then return nil end
  local ok, atlas = pcall(GetRaceAtlas, rec.race:lower(), rec.sex == 3 and "female" or "male")
  return ok and atlas or nil
end
-- (podium du classement JcJ : HubGuildePvp.lua)
ns._GuildFigure = { mode = showMode, dress = dressCell, face = raceIcon, proven = function() return figureOK == true end }
local SHOW_TIP = {
  unit = "Son vrai personnage, près de toi (groupe, cible ou nom affiché).",
  approx = "Aperçu : sa race et son équipement, sur ta silhouette. Son vrai visage s'affiche quand ce personnage est près de toi.",
  borrow = "Aperçu : sa race, son sexe et son équipement, sur un personnage proche. Son vrai visage s'affiche quand ce personnage est près de toi.",
  -- (fiche 3.9.5 et plus : son apparence portée, transmogrifications comprises)
  approxT = "Aperçu : sa race et sa tenue (transmogrifications comprises), sur ta silhouette. Son vrai visage s'affiche quand ce personnage est près de toi.",
  borrowT = "Aperçu : sa race, son sexe et sa tenue (transmogrifications comprises), sur un personnage proche. Son vrai visage s'affiche quand ce personnage est près de toi.",
  figure = "Aperçu : sa race, son sexe et son équipement, sur un modèle du jeu. Son vrai visage s'affiche quand ce personnage est près de toi.",
  figureT = "Aperçu : sa race, son sexe et sa tenue (transmogrifications comprises), sur un modèle du jeu. Son vrai visage s'affiche quand ce personnage est près de toi.",
  other = "Aperçu : sa race et son équipement, sur ta silhouette (le jeu ne sait pas changer le sexe d'un aperçu). Son vrai personnage s'affiche quand il est près de toi.",
  otherT = "Aperçu : sa race et sa tenue (transmogrifications comprises), sur ta silhouette (le jeu ne sait pas changer le sexe d'un aperçu). Son vrai personnage s'affiche quand il est près de toi.",
  portrait = "En 3D quand ce personnage est près de toi, ou quand un autre de sa race et de son sexe l'est (le jeu ne sait pas changer le sexe d'un aperçu).",
  bare = "Ce membre n'a pas FORGEVER : le jeu ne donne ni sa race ni sa tenue. Son personnage apparaît en 3D dès que l'addon est installé.",
}
-- Texte trop long pour sa colonne : police plus petite (jusqu'à 2 points de moins), puis coupé avec « … »
-- (police d'origine de chaque texte, gardée à part)
local FIT_BASE = setmetatable({}, { __mode = "k" })
local function fitText(fs, s, tw)
  local reg = allTexts[fs]
  FIT_BASE[fs] = FIT_BASE[fs] or (reg and { reg[1], reg[2] }) or nil
  local base = FIT_BASE[fs]
  for k = 0, 2 do
    if base then setFont(fs, base[1], base[2] - k); allTexts[fs] = { base[1], base[2] - k } end
    fs:SetText(s)
    local w = fs:GetStringWidth()
    if not (ns.isNum(w) and w > tw) then return end
  end
  local cut = s
  while #cut > 1 do
    cut = cut:gsub("[%z\1-\127\194-\244][\128-\191]*$", "")
    fs:SetText(cut .. "…")
    local w = fs:GetStringWidth()
    if not (ns.isNum(w) and w > tw) then return end
  end
end
ns._GuildFigure.fit = fitText
-- Familier derrière son maître (chasseur, démoniste) : son apparence gardée dans sa fiche (Pet.lua ; la tienne
-- aussi), dessinée comme la fenêtre de l'écurie de Forever la dessine (numéro d'affichage, jamais l'unité « pet »).
local PET_CLASSES = { HUNTER = true, WARLOCK = true }
local function petOf(rec)
  if not PET_CLASSES[rec.class or ""] then return nil end
  return type(rec.pet) == "table" and ns.isNum(rec.pet.d) and rec.pet or nil
end
-- Arme à deux mains équipée ? (le jeu connaît son emplacement sans charger l'objet)
local function twoHanded(rec)
  local g = (ns.ParseGear(rec.gear) or {})[16]
  if not (g and g.id and g.id > 0 and C_Item and C_Item.GetItemInfoInstant) then return false end
  local ok, _, _, _, loc = pcall(C_Item.GetItemInfoInstant, g.id)
  return ok and ns.TWOH_LOCS[loc or ""] or false
end
-- Place de son personnage sur la rangée, sans son familier : moins pour un portrait, plus pour une arme à deux mains
local function bodyOf(mode, rec)
  return mode == "portrait" and FACE_W or (twoHanded(rec) and 1 + LONG_W or 1)
end
local function showPages(who)
  local pages = {}
  for i, n in ipairs(who) do
    if (i - 1) % SHOW_N == 0 then pages[#pages + 1] = {} end
    table.insert(pages[#pages], n)
  end
  return pages
end
local function buildShowcase()
  local f = CreateFrame("Frame", nil, hub.body)
  f:SetPoint("TOPLEFT", hub.body, "TOPLEFT", 0, LIST_TOP); f:SetPoint("BOTTOMRIGHT", hub.body, "BOTTOMRIGHT", -2, 4)
  -- Un seul cadre pour toute la guilde : le décor de la cabine d'essayage (ta race) sur toute la largeur
  local stage = CreateFrame("Frame", nil, f)
  stage:SetPoint("TOPLEFT", 0, 0); stage:SetPoint("BOTTOMRIGHT", 0, 0)
  stage.bg = stage:CreateTexture(nil, "BACKGROUND"); stage.bg:SetAllPoints(); pcall(stage.bg.SetColorTexture, stage.bg, 1, 1, 1, 0.03)
  local SH = f:GetHeight(); if not (ns.isNum(SH) and SH > 100) then SH = 440 end
  stage.deco = raceBackdrop(stage, SH)
  -- (rien ne sort du cadre : une arme tendue au bord s'arrête avec lui)
  if stage.SetClipsChildren then pcall(stage.SetClipsChildren, stage, true) end
  f.stage = stage
  f.cells = {}
  -- (une case par membre, faite quand elle sert ; la scène du familier aussi)
  function f.cell(i)
    if f.cells[i] then return f.cells[i] end
    local c = CreateFrame("Button", nil, stage)
    c:SetFrameLevel(stage.deco:GetFrameLevel() + 4)
    c.line = c:CreateTexture(nil, "OVERLAY"); c.line:SetHeight(2)
    -- Sous ses pieds : une ombre, et un halo de la couleur de sa classe
    c.halo = c:CreateTexture(nil, "BACKGROUND", nil, 1); c.halo:SetTexture(MEDIA .. "glow")
    c.shade = c:CreateTexture(nil, "BACKGROUND", nil, 2); c.shade:SetTexture(MEDIA .. "glow"); c.shade:SetVertexColor(0, 0, 0, 0.8)
    -- Personnage, et son familier derrière lui : glisser pour tourner, clic pour sa fiche ; pas de zoom
    local function click() if c.who then openSheet(c.who) end end
    local function scene(lvl)
      local ms = ns.NewModelScene(c, click)
      if not ms then return false end
      ns.NoSceneZoom(ms)
      ms:SetFrameLevel(c:GetFrameLevel() + lvl)
      pcall(ms.HookScript, ms, "OnEnter", function() c:GetScript("OnEnter")(c) end)
      pcall(ms.HookScript, ms, "OnLeave", function() GameTooltip:Hide() end)
      return ms
    end
    -- (tous les familiers derrière tous les personnages)
    c.ms, c.pet = scene(2), false
    if c.ms then c.ms.wide = 1 end
    function c.needPet() if c.pet == false then c.pet = scene(1) or nil end return c.pet end
    c.actor, c.dressKey, c.who, c.zoneText, c.infoText, c.textW, c.msBottom, c.msH, c.feet = false, false, false, false, false, 0, 0, 0, 0
    c.petActor, c.petKey, c.petName = false, false, false
    -- Portrait (membre que le jeu ne peut pas montrer en 3D) : visage de sa race et emblème de sa classe
    c.top = CreateFrame("Frame", nil, c); c.top:SetAllPoints(); c.top:SetFrameLevel(c:GetFrameLevel() + 5)
    c.icon = c.top:CreateTexture(nil, "ARTWORK"); c.icon:SetSize(88, 88); c.icon:SetPoint("CENTER", 0, 30); c.icon:Hide()
    c.badge = c.top:CreateTexture(nil, "OVERLAY"); c.badge:SetSize(30, 30); c.badge:SetPoint("BOTTOMRIGHT", c.icon, "BOTTOMRIGHT", 8, -8); c.badge:Hide()
    c.note = text(c.top, "GameFontHighlightSmall", 10); c.note:SetPoint("TOP", c.icon, "BOTTOM", 0, -16)
    c.note:SetJustifyH("CENTER"); c.note:SetWordWrap(true); c.note:SetTextColor(0.55, 0.55, 0.6)
    -- « Approximatif » juste au-dessus de son nom : ce n'est pas son vrai visage
    c.flag = text(c.top, "GameFontHighlightSmall", 10); c.flag:SetTextColor(0.62, 0.62, 0.66)
    -- Nom, spé, niveau (d'objet), zone : une ligne chacun, sous le personnage (placés par layoutShowcase)
    c.name = text(c.top, "GameFontNormal", 13, "medium"); c.name:SetWordWrap(false)
    c.sub = text(c.top, "GameFontHighlightSmall", 11); c.sub:SetWordWrap(false)
    c.lvl = text(c.top, "GameFontHighlightSmall", 11); c.lvl:SetWordWrap(false); c.lvl:SetTextColor(0.78, 0.78, 0.82)
    c.zone = text(c.top, "GameFontHighlightSmall", 10); c.zone:SetWordWrap(false); c.zone:SetTextColor(0.55, 0.55, 0.6)
    c:SetScript("OnClick", function(self) if self.who and self.mode ~= "bare" then openSheet(self.who) end end)
    c:SetScript("OnEnter", function(self)
      if not self.who then return end
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
      GameTooltip:AddLine(ns.ShortName(self.who), 1, 1, 1)
      if self.infoText then ns.TrAdd(GameTooltip, self.infoText, 0.75, 0.75, 0.8) end
      if self.zoneText then GameTooltip:AddLine(self.zoneText, 0.75, 0.75, 0.8, true) end
      local tip = SHOW_TIP[(self.mode or "") .. (self.hasLook and "T" or "")] or SHOW_TIP[self.mode]
      if tip then ns.TrAdd(GameTooltip, tip, 0.75, 0.75, 0.8, true) end
      if self.petName then ns.TrAdd(GameTooltip, "Familier : " .. self.petName, 0.75, 0.75, 0.8) end
      if self.mode ~= "bare" then
        ns.TrAdd(GameTooltip, self.mode ~= "portrait" and "Clic : sa fiche · glisser : tourner" or "Clic : sa fiche", 0.55, 0.55, 0.6)
      end
      GameTooltip:Show()
    end)
    c:SetScript("OnLeave", function() GameTooltip:Hide() end)
    f.cells[i] = c
    return c
  end
  return f
end
-- Hauteur des lignes de texte sous un personnage (« Toi », nom, spé, niveau, zone), selon le nombre de rangées : moins de
-- lignes quand la place manque, l'infobulle les a toutes. h : place de ce texte en tout.
local LABELS = { { 66, 50, 35, 21, 8, h = 84 }, { 48, 33, 19, 6, h = 60 }, { 35, 20, 6, h = 47 } }
-- Rangées : les places (plan[i].w) dans l'ordre, sur lines rangées au plus, la plus longue aussi courte que possible
local function splitRows(plan, lines)
  local total, most = 0, 0
  for _, p in ipairs(plan) do total = total + p.w; most = math.max(most, p.w) end
  local cap = math.max(total / lines, most)
  while true do
    local rows, w, long = { {} }, 0, 0
    for i, p in ipairs(plan) do
      if #rows[#rows] > 0 and w + p.w > cap + 0.001 then rows[#rows + 1] = {}; w = 0 end
      table.insert(rows[#rows], i); w = w + p.w; long = math.max(long, w)
    end
    if #rows <= lines then return rows, long end
    cap = cap + 0.05
  end
end
-- Le nombre de rangées qui montre tout le monde le plus grand : sw, la largeur d'un personnage
local TALL = 0.28
local function arrange(plan, W, H)
  local best
  for lines = 1, math.min(5, math.max(1, #plan)) do
    local rows, long = splitRows(plan, lines)
    if #rows == lines then
      local t = LABELS[math.min(lines, #LABELS)]
      local u = (W - 36) / math.max(1, long)
      -- (au-dessus de la tête, de la place pour les épaulières et les armes : 1,5 fois sa largeur en tout, et TALL de plus
      -- pour la rangée du haut, que rien ne sépare du bord du cadre ; capture du 11/12/2026 : épaulières à 1,65)
      local sw = math.max(20, math.floor(math.min(239, (u - 6) * 0.98, (H - 8 - lines * (t.h + 6)) / (1.5 * lines + TALL))))
      if not best or sw > best.sw then
        best = { lines = lines, rows = rows, t = t, rowH = math.floor((H - 8 - sw * TALL) / lines), sw = sw, u = math.floor(math.min(330, u, sw * 1.6)) }
      end
    end
  end
  return best
end
ns._ShowcaseArrange = arrange
-- Tous dans le même cadre, sur les rangées d'arrange. plan[i] : { mode, pet, body }, body : la place de son personnage.
-- Mesuré sur les captures du 10/12/2026 : la caméra de la cabine d'essayage règle la taille du personnage sur la largeur
-- de la scène (sw, scène 2,4 fois plus haute que large) : les pieds à 20 % du bas, 1,34 sw de haut, épaulières comprises à
-- peu près sw de large. Une place fait donc au moins sw de large. La scène voit WIDE fois plus large (ns.WidenScene) pour
-- que les armes, leurs lueurs et les grandes épaulières ne soient pas coupées (à 1,7, une lueur l'était encore : capture du
-- 11/12/2026) ; la souris, elle, n'y est prise que dans la colonne.
local WIDE = 2.6
local function placeCell(f, c, p, g, x, y)
  local u, sw, feet = g.u, g.sw, g.t.h + 6
  local mh = math.floor(sw * 2.4)
  local bottom = feet - math.floor(mh * 0.2)
  local col = math.floor(u * p.body)
  c:ClearAllPoints(); c:SetSize(math.floor(u * p.w), feet + math.floor(mh * 0.62)); c:SetPoint("BOTTOMLEFT", f.stage, "BOTTOMLEFT", x, y)
  -- Arme à deux mains : le manche dépasse un peu à gauche, le fer davantage à droite
  local cx = math.floor(u * (p.body > 1 and 0.6 or p.body / 2))
  local tw = 2 * math.min(cx, col - cx) - 8
  for k, fs in ipairs({ c.flag, c.name, c.sub, c.lvl, c.zone }) do
    fs:SetShown(g.t[k] ~= nil)
    fs:ClearAllPoints(); fs:SetPoint("BOTTOM", c, "BOTTOMLEFT", cx, g.t[k] or 0); fs:SetWidth(tw); fs:SetJustifyH("CENTER")
  end
  c.line:ClearAllPoints(); c.line:SetPoint("BOTTOM", c, "BOTTOMLEFT", cx, 1); c.line:SetWidth(math.floor(tw * 0.7))
  c.note:SetWidth(tw - 4)
  c.halo:SetSize(math.floor(sw * 1.5), math.floor(sw * 0.5)); c.halo:ClearAllPoints(); c.halo:SetPoint("CENTER", c, "BOTTOMLEFT", cx, feet + 6)
  c.shade:SetSize(math.floor(sw * 0.95), math.floor(sw * 0.26)); c.shade:ClearAllPoints(); c.shade:SetPoint("CENTER", c, "BOTTOMLEFT", cx, feet + 6)
  if c.ms then
    local k = ns.WidenScene(c.ms, WIDE)
    local w, h = math.floor(sw * k), math.floor(mh * k)
    c.ms.wide = k
    c.ms:ClearAllPoints(); c.ms:SetPoint("CENTER", c, "BOTTOMLEFT", cx, bottom + math.floor(mh / 2)); c.ms:SetSize(w, h)
    local side = math.max(0, math.floor((w - tw) / 2))
    local out = (h - mh) / 2
    pcall(c.ms.SetHitRectInsets, c.ms, side, side, math.floor(out + mh * 0.16), math.floor(out + mh * 0.2))
  end
  -- Familier : scène carrée derrière son maître, à sa droite (dans la scène de l'écurie, il est centré, occupe 40 % de la
  -- largeur, les pattes à 20 % du bas : capture du 11/12/2026), un peu plus haut que lui : il est plus loin
  if p.pet and c.needPet() then
    local pw = math.floor(sw * 2.1)
    c.pet:ClearAllPoints(); c.pet:SetPoint("BOTTOM", c, "BOTTOMLEFT", cx + math.floor(sw * 0.65), feet - math.floor(pw * 0.2) + math.floor(sw * 0.07))
    c.pet:SetSize(pw, pw)
    pcall(c.pet.SetHitRectInsets, c.pet, math.floor(pw * 0.29), math.floor(pw * 0.29), math.floor(pw * 0.42), math.floor(pw * 0.18))
  end
  local big = math.floor(math.min(118, sw * 0.62))
  c.icon:SetSize(big, big); c.icon:ClearAllPoints(); c.icon:SetPoint("CENTER", c, "BOTTOMLEFT", cx, feet + math.floor(sw * 0.66))
  c.badge:SetSize(math.max(18, math.floor(big * 0.27)), math.max(18, math.floor(big * 0.27)))
  c.textW, c.msBottom, c.msH, c.msW, c.feet = tw, bottom, mh, sw, feet
end
local function layoutShowcase(f, plan)
  f:ClearAllPoints()
  f:SetPoint("TOPLEFT", hub.body, "TOPLEFT", 0, LIST_TOP); f:SetPoint("BOTTOMRIGHT", hub.body, "BOTTOMRIGHT", -2, 4)
  local W = f:GetWidth(); if not (ns.isNum(W) and W > 100) then W = BODY_W - 2 end
  local H = f:GetHeight(); if not (ns.isNum(H) and H > 100) then H = 480 end
  if f.stage.deco.fit then pcall(f.stage.deco.fit, W) end
  for _, p in ipairs(plan) do p.w = p.body + (p.pet and PET_W or 0) end
  local g = arrange(plan, W, H)
  f.lines = g.lines
  -- (la hauteur qui reste : le tiers sous la rangée, au lieu de tout au-dessus)
  local lift = math.floor(math.max(0, g.rowH - g.t.h - 6 - g.sw * 1.5) * 0.35)
  for r, row in ipairs(g.rows) do
    local long = 0
    for _, i in ipairs(row) do long = long + math.floor(g.u * plan[i].w) end
    local x = math.max(0, math.floor((W - long) / 2))
    for _, i in ipairs(row) do
      placeCell(f, f.cell(i), plan[i], g, x, 4 + lift + (g.lines - r) * g.rowH)
      x = x + math.floor(g.u * plan[i].w)
    end
  end
end
-- Joueurs connectés ayant l'addon (un personnage par joueur) : toi d'abord (11/12/2026 : « où suis-je ? »), puis ceux que
-- le jeu montre en 3D, puis les portraits ; dans chaque groupe, du plus haut iLvl au plus bas. Le groupe de chacun est
-- gardé tant que la page reste ouverte : un joueur qui passe près de toi ne déplace pas la rangée.
local function showcaseWho()
  local roster, members = ns:GuildRoster(), ns:GuildMembersAndMe()
  local who, known = {}, {}
  modes = {}
  for _, p in ipairs(ns:GuildPlayers()) do
    local head
    for _, n in ipairs({ p.main, unpack(p.chars or {}) }) do
      known[n] = true
      if not head and roster[n] and roster[n].online and members[n] then head = n end
    end
    if head then who[#who + 1] = head end
  end
  -- Connectés sans l'addon (aucune fiche de ce personnage ni de ses autres) : une carte simple après les autres, du plus
  -- haut niveau au plus bas (demandé le 11/12/2026 : « Zeolide ? », connecté mais absent de l'aperçu)
  -- (seulement sur demande depuis le 12/12/2026 : « Ne pas afficher les membres sans l'addon dans l'aperçu »)
  local bare = {}
  if ns:ConfortOn("showcaseBare") then
    for n, r in pairs(roster) do
      if r.online and not members[n] and not known[n] then bare[#bare + 1] = n end
    end
  end
  table.sort(bare, function(a, b)
    local x, y = roster[a].level or 0, roster[b].level or 0
    if x ~= y then return x > y end
    return a < b
  end)
  hub.showRank = hub.showRank or {}
  local rank = hub.showRank
  for _, n in ipairs(who) do
    local mode = not rank[n] and modeOf(n, members[n])
    if mode then rank[n] = mode == "me" and 1 or (mode == "portrait" or mode == "figure") and 3 or 2 end
  end
  table.sort(who, function(a, b)
    if rank[a] ~= rank[b] then return rank[a] < rank[b] end
    local x, y = members[a].ilvl or 0, members[b].ilvl or 0
    if x ~= y then return x > y end
    return a < b
  end)
  return who, roster, members, bare
end
-- Toute la vitrine dans l'ordre : ceux qui ont l'addon, puis les autres
local function showAll(who, bare)
  local all = {}
  for _, n in ipairs(who) do all[#all + 1] = n end
  for _, n in ipairs(bare or {}) do all[#all + 1] = n end
  return all
end
-- Familier de la case : dessiné tel qu'il est s'il est près de toi, sinon d'après son apparence ; même familier :
-- rien à recharger
local function dressPet(c, p)
  if not (p.pet and c.needPet()) then
    if c.pet then c.pet:Hide() end
    c.petActor, c.petKey = false, false
    return false
  end
  local key = "d:" .. p.look.d .. ":" .. tostring(p.look.s)
  if not (c.petKey == key and c.petActor) then
    local actor = ns.SetScenePet(c.pet, nil, p.look.d, p.look.s)
    c.petActor, c.petKey = actor or false, actor and key or false
  end
  c.pet:SetShown(c.petActor and true or false)
  return c.petActor and true or false
end
local function showShowcase()
  local who, roster, members, bare = showcaseWho()
  local all = showAll(who, bare)
  local pages = showPages(all)
  hub.gShowPage = math.min(math.max(1, hub.gShowPage or 1), math.max(1, #pages))
  if #all == 0 then return 0, 1 end
  hub.showcase = hub.showcase or buildShowcase()
  -- Façon de montrer chacun de la page, et son familier
  local plan = {}
  for i, n in ipairs(pages[hub.gShowPage] or {}) do
    if members[n] then
      local m = members[n]
      local mode, unit, raceID = modeOf(n, m)
      local look = petOf(m)
      plan[i] = { n = n, m = m, mode = mode, unit = unit, raceID = raceID, look = look, pet = look and true or false, body = bodyOf(mode, m) }
    else -- sans l'addon : ce que dit la liste de la guilde
      local r = roster[n] or {}
      plan[i] = { n = n, m = { class = r.class, level = r.level }, mode = "bare", pet = false, body = FACE_W }
    end
  end
  layoutShowcase(hub.showcase, plan)
  for i, c in ipairs(hub.showcase.cells) do
    local p = plan[i]
    if p then
      local n, m, mode = p.n, p.m, p.mode
      local r = roster[n] or {}
      local cc = classColor(m.class)
      if c.who ~= n then c.dressKey, c.petKey = false, false end
      c.who = n
      c.line:SetColorTexture(cc[1], cc[2], cc[3], 0.9)
      c.halo:SetVertexColor(cc[1], cc[2], cc[3], 0.4)
      -- Nom trop long pour la place : « Prénom N. » (le nom entier est dans l'infobulle)
      local full = ns.ShortName(n)
      c.name:SetText(full); c.name:SetTextColor(cc[1], cc[2], cc[3])
      local nw = c.name:GetStringWidth()
      local first, last = full:match("^(%S+)%s+(%S)")
      fitText(c.name, (ns.isNum(nw) and c.textW > 0 and nw > c.textW and first) and (first .. " " .. last .. ".") or full, c.textW)
      -- Spé sans sa variante entre parenthèses (« Assassinat (Mutilation) » → « Assassinat »)
      local spec = (mode ~= "bare" and ns.SpecOnly(m.spec)) or className(m.class)
      -- (parenthèse coupée par une ancienne fiche, « Assassinat (Mutilat » : retirée aussi)
      if ns.isStr(spec) then spec = spec:gsub("%s*%b()", ""):gsub("%s*%(.*$", "") end
      fitText(c.sub, spec or "", c.textW)
      -- (niveau seulement avant 60, sans « niv. » : « 49 · iLvl 45.2 »)
      if mode == "bare" then
        local lvl = ns.isNum(m.level) and string.format("Niveau %d", m.level) or ""
        fitText(c.lvl, lvl, c.textW)
        c.infoText = (spec or "") .. (lvl ~= "" and (" · " .. lvl) or "")
      else
        fitText(c.lvl, ns.Dec(string.format("%siLvl %.1f", (m.level or 60) < 60 and (m.level .. " · ") or "", m.ilvl or 0)), c.textW)
        c.infoText = (spec or "") .. " · " .. ns.Dec(string.format("iLvl %.1f", m.ilvl or 0))
      end
      c.zoneText = ns.isStr(r.zone) and r.zone ~= "" and r.zone or false
      fitText(c.zone, c.zoneText or "", c.textW)
      if mode ~= "portrait" and mode ~= "bare" and not (c.ms and dressCell(c, n, m, mode, p.unit, p.raceID)) then mode = "portrait" end
      c.mode = mode
      c.hasLook = ns.RecordLook(m) ~= nil
      -- Modèle du jeu jamais vérifié : il se prépare, invisible, derrière le portrait
      local wait = mode == "figure" and figureOK == nil
      if c.ms then c.ms:SetAlpha(wait and 0 or 1) end
      if mode == "bare" then
        -- Sans l'addon : l'emblème de sa classe, un peu effacé, et « Sans l'addon » au-dessus de son nom
        if c.ms then c.ms:Hide() end
        c.actor, c.dressKey = false, false
        c.icon:SetTexture(classIcon(m.class)); c.icon:SetAlpha(0.7); c.icon:Show(); c.badge:Hide()
        c.note:SetText(""); c.note:Hide()
        c.flag:SetText("Sans l'addon"); c.flag:SetTextColor(0.62, 0.62, 0.66)
        c.halo:Hide(); c.shade:Hide()
      elseif mode == "portrait" or wait then
        c.icon:SetAlpha(1)
        if c.ms then c.ms:SetShown(wait) end
        if not wait then c.actor, c.dressKey = false, false end
        local atlas = raceIcon(m)
        local shown = atlas and pcall(c.icon.SetAtlas, c.icon, atlas)
        if not shown then c.icon:SetTexture(classIcon(m.class)) end
        c.icon:Show()
        c.badge:SetTexture(classIcon(m.class)); c.badge:SetShown(shown and true or false)
        -- (court : l'infobulle dit le reste)
        c.note:SetText("En 3D à proximité"); c.note:SetShown(hub.showcase.lines == 1)
        c.flag:SetText("")
        c.halo:Hide(); c.shade:Hide()
      else
        c.icon:Hide(); c.badge:Hide(); c.note:Hide()
        c.ms:Show(); c.halo:Show(); c.shade:Show()
        c.flag:SetText(mode == "me" and "Toi" or mode ~= "unit" and "Approximatif" or "")
        if mode == "me" then c.flag:SetTextColor(rgb(accent())) else c.flag:SetTextColor(0.62, 0.62, 0.66) end
      end
      -- Son familier derrière lui (chasseur, démoniste)
      dressPet(c, p)
      c.petName = c.petActor and p.look and p.look.n or false
      if not ns.isStr(c.petName) then c.petName = false end
      c:Show()
    else
      c.who = false; c.actor, c.dressKey, c.petActor, c.petKey, c.petName = false, false, false, false, false
      if c.pet then c.pet:Hide() end
      c:Hide()
    end
  end
  hub.showcase:Show()
  return #all, #pages
end
ns._ShowcasePages = function() local who, _, _, bare = showcaseWho(); return showPages(showAll(who, bare)) end

-- Page « Aperçu 3D » : la guilde connectée, toute sur une page
GUILD_TABS.showcase = function()
  local n = showShowcase()
  if n == 0 then return {}, "Personne de connecté avec l'addon pour l'instant. Les membres apparaissent ici dès qu'ils se connectent." end
  -- Pas de liste sous les personnages : sa barre de défilement (poignée vide en haut à droite) est cachée
  ns._HideRows()
  hub.free:SetText(""); hub.scroll:Hide()
  return {}, "BOARD"
end
-- Un membre arrive près de toi (nom affiché, groupe, cible) : la vitrine ouverte le montre tel qu'il est
do
  local ev = CreateFrame("Frame")
  local queued = false
  -- (test dans le pcall : le jeu peut rendre une valeur secrète)
  local function isPlayer(u) return UnitIsPlayer(u) and true or false end
  ev:SetScript("OnEvent", function(_, e, unit)
    if queued or not (hub and hub:IsShown() and hub.page == "guild" and hub.gtab == "showcase") then return end
    -- Nom d'un PNJ : la vitrine ne montre que des joueurs, rien à refaire
    if e == "NAME_PLATE_UNIT_ADDED" and UnitIsPlayer then
      local ok, yes = pcall(isPlayer, unit)
      if not (ok and yes) then return end
    end
    queued = true
    C_Timer.After(1, function()
      queued = false
      if hub:IsShown() and hub.page == "guild" and hub.gtab == "showcase" then ns:ShowHub("guild") end
    end)
  end)
  for _, e in ipairs({ "NAME_PLATE_UNIT_ADDED", "GROUP_ROSTER_UPDATE", "PLAYER_TARGET_CHANGED" }) do pcall(ev.RegisterEvent, ev, e) end
end

-- Ce que montre le portrait d'un membre : race et sexe (sa fiche, sinon le jeu), niveau et spé, iLvl, grade
local function faceOf(name, rec, x)
  local race, sex = rec.race, rec.sex
  if not ns.isStr(race) then race, sex = ns.GuildFace(name) end
  local spec = rec.spec and (ns.SpecLine(rec) or ""):gsub("^MS : ", ""):gsub("%s*·%s*OS.*$", "") or ""
  if spec == "" then spec = className(rec.class) or "" end
  return { race = race, sex = sex, line = spec .. "  " .. (rec.level or "?"), ilvl = x[1], foot = x[2] or "" }
end
GUILD_TABS.members = function()
  if hub.gMember then return memberSheet(hub.gMember) end
  local list = {}
  -- Version la plus récente connue : la tienne, ou plus récente vue chez un membre
  -- (une version plus récente que la tienne ne compte que si au moins deux membres l'ont : une fiche bricolée ne marque pas toute la guilde « pas à jour »)
  local meta = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
  local latest = (meta and meta(ADDON, "Version")) or ""
  local seenVer = {}
  local members = ns:GuildMembers() -- lu une fois (la table est reconstruite à chaque appel)
  for _, x in pairs(members) do if ns.isStr(x.ver) and x.ver:match("^%d[%d.]*$") then seenVer[x.ver] = (seenVer[x.ver] or 0) + 1 end end
  for v, n in pairs(seenVer) do if n >= 2 and verNewer(v, latest) then latest = v end end
  local nOld = 0
  local roster = ns:GuildRoster()
  local q = hub.query and ns.Fold(hub.query) or ""
  local seen = {}
  -- Hors ligne masqués : bouton de la barre (gardé d'une session à l'autre) ou filtre « en ligne » de la vue d'ensemble
  local onlineOnly = (hub.gFilter and hub.gFilter.online) or (ns.db and ns.db.gHideOffline) or false
  -- Un joueur passe le filtre si l'un de ses personnages y correspond (classe, niveau, rang de la liste du jeu)
  local function charPass(n)
    local ro, m = roster[n] or {}, members[n] or {}
    if onlineOnly and not ro.online then return false end
    return passFilter(ro.class or m.class, ro.level or m.level, ro.rankIndex)
  end
  for _, p in ipairs(ns:GuildPlayers()) do
    local r = p.rec
    local rr = roster[p.main] or {}
    for _, n in ipairs(p.chars) do seen[n] = true end
    seen[p.main] = true
    local nameOk = q == "" or ns.Fold(p.main):find(q, 1, true)
    for _, n in ipairs(p.chars) do if q ~= "" and ns.Fold(n):find(q, 1, true) then nameOk = true end end
    local hit = charPass(p.main)
    for _, n in ipairs(p.chars) do hit = hit or charPass(n) end
    if nameOk and hit then
      -- Personnage en tête : celui qui est joué en ce moment (connecté), sinon le principal
      local head = roster[p.main] and roster[p.main].online and p.main or nil
      if not head then for _, n in ipairs(p.chars) do if roster[n] and roster[n].online then head = n; break end end end
      local online = head ~= nil
      head = head or p.main
      local hr = members[head] or r
      local hrr = roster[head] or rr
      -- Version du joueur : la plus récente parmi ses personnages (fiche la plus à jour)
      local pver = hr.ver or r.ver
      for _, n in ipairs(p.chars) do local v = (members[n] or {}).ver; if ns.isStr(v) and v:match("^%d") and (not pver or verNewer(v, pver)) then pver = v end end
      local old = ns.isStr(pver) and pver:match("^%d") and latest ~= "" and verNewer(latest, pver)
      if old then nOld = nOld + 1 end
      -- Métiers de fabrication seulement (récolte et métiers secondaires : sur la fiche), sans le niveau quand il est au maximum
      local profs = {}
      for _, pr in ipairs(hr.profs or {}) do
        if not GATHER_PROFS[pr.n] and not MINOR_PROFS[pr.n] then
          profs[#profs + 1] = pr.n .. ((tonumber(pr.r) or 0) < 300 and (" " .. pr.r) or "") .. (ns.isStr(pr.s) and (" (" .. pr.s .. ")") or "")
        end
      end
      -- Ligne courte et lisible : ce qui compte d'abord (niveau, spé, rôle), puis reroll, métiers, version
      local parts = {}
      parts[#parts + 1] = "Niv " .. (hr.level or "?")
      parts[#parts + 1] = (ns.SpecLine(hr) or className(hr.class)):gsub("^MS : ", "")
      parts[#parts + 1] = ns.RoleText(hr.role or "D")
      if head ~= p.main then parts[#parts + 1] = "|cff9a9a9areroll de " .. ns.ShortName(p.main) .. "|r" end
      local row = {
        rawTitle = true, title = ns.ShortName(head), titleColor = classColor(hr.class), icon = ns.SpecIcon(hr) or classIcon(hr.class),
        _parts = parts, _profs = profs, _old = old and pver or nil,
        sub = "",
        right = hr.ilvl and string.format("iLvl %.1f", hr.ilvl) or "—", right2 = hrr.rank or rr.rank or "",
        rightColor = hr.ilvl and "accent" or nil, right2Strong = true, mark = ADDON_MARK, mark2 = old and UPDATE_MARK or nil,
        online = online, offline = not online,
        pct = hr.pct, onClick = function() openSheet(head) end,
        who = faceOf(head, hr, { hr.ilvl and string.format("%.1f", hr.ilvl), hrr.rank or rr.rank }),
        _name = ns.ShortName(head), _ilvl = hr.ilvl or 0, _lvl = hr.level or 0, _rank = rr.rankIndex or 99, _on = online,
      }
      -- (un « nil » au milieu de la liste coupait ipairs : la version ne s'affichait pas sans note)
      local tip = { "|T" .. ADDON_MARK .. ":14:14|t A l'addon", "Rôle : " .. (ns.ROLES[hr.role or "D"] or ""), "Avancement de l'équipement : " .. string.format("%.0f %%", hr.pct or 0) }
      if r.note and r.note ~= "" then tip[#tip + 1] = "Note : " .. r.note end
      tip[#tip + 1] = (old and ("|T" .. UPDATE_MARK .. ":14:14|t ") or "") .. "Version de l'addon : " .. (pver or "?")
        .. (old and (" (la plus récente : " .. latest .. ")") or "")
      tip[#tip + 1] = "Clic : sa fiche (équipement, métiers, PvP, harmonisations)"
      row.tipLines = tip
      -- Ses autres personnages (le principal compris, s'il n'est pas en tête) : une ligne chacun, en retrait
      row._alts = {}
      local others = {}
      if head ~= p.main then others[#others + 1] = p.main end
      for _, n in ipairs(p.chars) do if n ~= head then others[#others + 1] = n end end
      -- Rerolls masqués (réglage de la barre) : sauf si la recherche vise l'un d'eux
      local wanted = q ~= "" and not ns.Fold(head):find(q, 1, true)
      local nAlts = 0
      if #others > 0 and not (ns.db and ns.db.gShowAlts) and not wanted then
        local names = {}
        for _, n in ipairs(others) do names[#names + 1] = ns.ShortName(n) .. (n == p.main and " (principal)" or "") end
        -- Nombre de rerolls (le principal, déjà nommé par « reroll de … », n'est pas compté)
        nAlts = #others - (head ~= p.main and 1 or 0)
        table.insert(row.tipLines, #row.tipLines, "Autres personnages : " .. table.concat(names, ", ") .. " (case « Rerolls » pour les afficher)")
        others = {}
      end
      for _, n in ipairs(others) do
        local m = members[n] or {}
        local ra = roster[n] or {}
        local role = n == p.main and "Personnage principal" or ("Reroll de " .. ns.ShortName(p.main))
        row._alts[#row._alts + 1] = { indent = 24, rawTitle = true, title = ns.ShortName(n), titleColor = classColor(m.class), icon = ns.SpecIcon(m) or classIcon(m.class),
          sub = string.format("%s · Niv %s · %s · %s", role, m.level or "?", ns.SpecLine(m) or className(m.class), ns.RoleText(m.role or "D")),
          right = m.ilvl and string.format("iLvl %.1f", m.ilvl) or "", right2 = ra.rank or "", rightColor = m.ilvl and "accent" or nil, right2Strong = true,
          online = false, offline = true, pct = m.pct, onClick = function() openSheet(n) end,
          who = faceOf(n, m, { m.ilvl and string.format("%.1f", m.ilvl), role }),
          tipLines = { role, "Version de l'addon : " .. (m.ver or "?"), "Clic : sa fiche" } }
      end
      if #row._profs > 0 then row._parts[#row._parts + 1] = table.concat(row._profs, ", ") end
      -- « +1 reroll » en fin de ligne (addon pas à jour : le triangle à côté du nom, la version dans l'infobulle)
      if nAlts > 0 then row._parts[#row._parts + 1] = "|cff9a9a9a+" .. nAlts .. " reroll" .. (nAlts > 1 and "s" or "") .. "|r" end
      row.sub = table.concat(row._parts, " · ")
      list[#list + 1] = row
    end
  end
  -- Membres sans l'addon (liste du jeu), dans la même liste
  local nAddon = #list
  local gdb = ns:GuildDB() or {}
  local gameProfs, gameSpecs = gdb.gameProfs or {}, gdb.gameSpecs or {}
  for name, r in pairs(roster) do
    if not seen[name] and (q == "" or ns.Fold(name):find(q, 1, true)) and passFilter(r.class, r.level, r.rankIndex) and not (onlineOnly and not r.online) then
      local gp = {}
      local gs = gameSpecs[name] or {}
      -- Métiers vus par le jeu : niveau seulement s'il est connu (le jeu donne souvent « 1 » pour un membre hors addon)
      for _, p in ipairs(gameProfs[name] or {}) do
        local lv = tonumber(p.r) or 0
        gp[#gp + 1] = p.n .. (lv > 1 and (" " .. lv) or "") .. (gs[p.n] and (" (" .. gs[p.n] .. ")") or "")
      end
      local wparts = {}
      wparts[#wparts + 1] = "Niv " .. (r.level or "?") .. " · " .. className(r.class)
      if #gp > 0 then wparts[#wparts + 1] = table.concat(gp, ", ") end
      list[#list + 1] = { rawTitle = true, title = ns.ShortName(name), titleColor = classColor(r.class), icon = classIcon(r.class),
        sub = table.concat(wparts, " · "),
        right = "—", right2 = r.rank or "", right2Strong = true, online = r.online and true or false, offline = not r.online,
        onClick = function() openSheet(name) end, tipLines = { "N'a pas l'addon", "Clic : sa fiche" },
        who = faceOf(name, r, { nil, r.rank }),
        _name = ns.ShortName(name), _ilvl = -1, _lvl = r.level or 0, _rank = r.rankIndex or 99, _on = r.online and true or false }
    end
  end
  table.sort(list, memberSort)
  local nShown, nOn = #list, 0
  for _, x in ipairs(list) do if x._on then nOn = nOn + 1 end end
  -- Rerolls insérés sous leur principal, après le tri
  do
    local out = {}
    for _, row in ipairs(list) do
      out[#out + 1] = row
      for _, a in ipairs(row._alts or {}) do out[#out + 1] = a end
    end
    list = out
  end
  -- Galerie : un portrait par personnage, sur le décor de sa race (HubScenes.lua) ; « Liste » : les lignes d'avant
  if not (ns.db and ns.db.gMembersList) and ns._Card then for _, row in ipairs(list) do row.cell, row.cellH = 6, 186 end end
  -- Sous-titre : combien en ligne, combien avec l'addon (son logo à côté du nom), combien à mettre à jour (sans numéros)
  if nShown > 0 then
    hub.pageSub:SetText(string.format("%d en ligne%s · |T%s:14:14|t %d avec l'addon%s. Clic : sa fiche.", nOn,
      onlineOnly and "" or (" sur " .. nShown), ADDON_MARK, nAddon,
      nOld > 0 and (" · |T" .. UPDATE_MARK .. ":14:14|t " .. nOld .. " à mettre à jour") or ""))
  end
  if hub.gFilter then
    local n = 0
    for _, x in ipairs(list) do if not x.header and not x.indent then n = n + 1 end end
    hub.pageSub:SetText(string.format("Filtre : %s · %d membre%s. Clic sur un membre : sa fiche.", filterLabel(hub.gFilter), n, n > 1 and "s" or ""))
  end
  return list, (hub.gFilter and "Aucun membre ne correspond à ce filtre.")
    or (((hub.query or "") ~= "") and ("Aucun membre ne correspond à « " .. hub.query .. " ».")
    or "La liste de la guilde n'est pas encore chargée : ouvre une fois la fenêtre de guilde du jeu (touche J).")
end

GUILD_TABS.avail = function()
  local res = showGrid()
  placeList(LIST_TOP - (ns.AVAIL_GRID_H or 200) - 8)
  local off = hub.availWeek or 0
  local key = ns.WeekKey(off)
  local start = ns.WeekStart(off)
  hub.pageSub:SetText(string.format("Semaine du %s au %s%s · clique sur les créneaux où tu es disponible. Chaque semaine est indépendante.",
    ns.Date("%d/%m", start), ns.Date("%d/%m", start + 6 * 86400), off == 0 and " (cette semaine)" or (off == 1 and " (semaine prochaine)" or "")))
  local NS = #ns.SLOTS
  local function dayOf(i) return math.floor((i - 1) / NS) + 1, (i - 1) % NS + 1 end
  -- Membres d'un créneau : rôle et nom en couleur de classe
  local function whoText(who, sep)
    local t = {}
    for _, w in ipairs(who) do t[#t + 1] = ns.RoleIcon(w.role, 12) .. " " .. ns.AvailName(w) end
    return table.concat(t, sep)
  end
  local best = {}
  for i = 1, ns.AVAIL_N do best[#best + 1] = { i = i, r = res[i] } end
  table.sort(best, function(a, b) if a.r.n ~= b.r.n then return a.r.n > b.r.n end return a.i < b.i end)
  local list = {}
  if #res.players == 0 then
    return list, "Personne n'a encore indiqué ses disponibilités pour cette semaine : clique sur les cases de la grille pour indiquer les tiennes."
  end
  -- Meilleurs créneaux : qui est là, pas seulement combien
  for k = 1, 3 do
    local b = best[k]
    if b and b.r.n > 0 then
      local day, slot = dayOf(b.i)
      list[#list + 1] = { title = "Meilleur créneau n°" .. k .. " : " .. ns.DAYS[day] .. " " .. ns.Date("%d/%m", start + (day - 1) * 86400) .. " " .. ns.SLOTS[slot]:lower() .. " (" .. ns.SLOT_HOURS[slot] .. ")",
        quality = 1, icon = "Interface\\Icons\\INV_Misc_PocketWatch_01",
        sub = whoText(b.r.who, "   "),
        right = tostring(b.r.n), right2 = string.format("%s%d %s%d %s%d", ns.RoleIcon("T", 12), b.r.T, ns.RoleIcon("H", 12), b.r.H, ns.RoleIcon("D", 12), b.r.D),
        tipLines = { string.format("%d membre%s : %d tank%s · %d soigneur%s · %d DPS", b.r.n, b.r.n > 1 and "s" or "", b.r.T, b.r.T > 1 and "s" or "", b.r.H, b.r.H > 1 and "s" or "", b.r.D),
          whoText(b.r.who, "\n") } }
    end
  end
  -- Liste des membres : chacun avec ses créneaux de la semaine, jour par jour
  list[#list + 1] = { header = "Membres disponibles cette semaine", count = #res.players }
  for _, w in ipairs(res.players) do
    local parts, lastDay = {}, nil
    for _, i in ipairs(w.slots) do
      local day, slot = dayOf(i)
      if day ~= lastDay then parts[#parts + 1] = ns.DAYS[day] .. " " .. ns.SLOTS[slot]:lower(); lastDay = day
      else parts[#parts] = parts[#parts] .. ", " .. ns.SLOTS[slot]:lower() end
    end
    local n = #w.slots
    list[#list + 1] = { key = "avail:" .. w.name, rawTitle = true, title = ns.ShortName(w.name), titleColor = classColor(w.class),
      icon = ns.SpecIcon(w.rec, w.class) or classIcon(w.class), quality = 1,
      sub = ns.RoleText(w.role, 12) .. "  ·  " .. table.concat(parts, " · "),
      right = n .. " créneau" .. (n > 1 and "x" or ""), onClick = function() openSheet(w.name) end, tip = "Clic : sa fiche" }
  end
  -- Membres avec l'addon qui n'ont rien coché cette semaine
  if #res.none > 0 then
    list[#list + 1] = { header = "Pas encore indiqué cette semaine", count = #res.none }
    for _, w in ipairs(res.none) do
      list[#list + 1] = { key = "avail:" .. w.name, rawTitle = true, title = ns.ShortName(w.name), titleColor = classColor(w.class),
        icon = ns.SpecIcon(w.rec, w.class) or classIcon(w.class), quality = 1, sub = ns.RoleText(w.role, 12) .. "  ·  aucun créneau coché",
        onClick = function() openSheet(w.name) end, tip = "Clic : sa fiche" }
    end
  end
  return list
end

-- La page de cet onglet est-elle à l'écran ? (d'autres pages et les tests lisent ces listes sans les montrer)
local function onTab(k) return hub.page == "guild" and hub.gtab == k end
GUILD_TABS.events = function()
  local d = ns:GuildDB()
  local list = {}
  local now = time()
  local myName = ns.GuildMe()
  local allMembers = ns:GuildMembersAndMe() -- une fois pour toute la page (pas à chaque inscription)
  local evs = {}
  local ask, answered, firstY = {}, 0, 0
  for _, e in pairs(d.events) do if not e.cancel and (e.date or 0) > now - 6 * 3600 then evs[#evs + 1] = e end end
  table.sort(evs, function(a, b) return a.date < b.date end)
  for _, e in ipairs(evs) do
    local c = { Y = 0, M = 0, N = 0 }
    local roles = { T = 0, H = 0, D = 0 }
    local names = { Y = {}, M = {}, N = {} }
    for who, s in pairs(e.signups or {}) do
      -- (une inscription abîmée, enregistrée par une ancienne version, est ignorée)
      if type(s) == "table" and c[s.st] then
        c[s.st] = c[s.st] + 1
        local role = roles[s.role or "D"] and (s.role or "D") or "D"
        if s.st == "Y" then roles[role] = roles[role] + 1 end
        local mm = allMembers[s.char or who]
        local msn = mm and (mm.ms or (mm.specs and mm.specs[1]))
        names[s.st][#names[s.st] + 1] = ns.RoleIcon(role) .. " " .. ns.ShortName(s.char or who) .. (msn and (" (MS " .. msn .. ")") or "")
      end
    end
    local mine = e.signups and e.signups[myName]
    if e == evs[1] then firstY = c.Y end
    if mine then answered = answered + 1
    else ask[#ask + 1] = { icon = "Interface\\Icons\\INV_Misc_Head_Dragon_01", title = e.raid, sub = dayName(e.date) .. " " .. ns.Date("%d/%m · %H:%M", e.date), right = ns.FrEn("Répondre", "Answer"), color = { 1, 0.82, 0.3 }, tip = "Clic : je viens", go = function() ns:GuildSignup(e.id, "Y") end } end
    local canCancel = ns:IsOfficer() or e.by == myName
    -- Jour en français (date("%a") donne « Sat ») : wday 1 = dimanche → ns.DAYS commence au lundi
    local day = ns.DAYS[(date("*t", e.date).wday + 5) % 7 + 1]
    list[#list + 1] = {
      title = e.raid .. " — " .. day .. " " .. ns.Date("%d/%m à %H:%M", e.date), quality = 4, icon = "Interface\\Icons\\INV_Misc_Head_Dragon_01",
      sub = string.format("par %s%s · |cff00ff00%d présent%s|r  %s %d  %s %d  %s %d · %d peut-être · %s", ns.ShortName(e.by),
        (e.note and e.note ~= "") and (" · " .. e.note) or "", c.Y, c.Y > 1 and "s" or "", ns.RoleIcon("T"), roles.T, ns.RoleIcon("H"), roles.H, ns.RoleIcon("D"), roles.D, c.M, ns.N(c.N, "absent", "absents")) .. (ns._RaidRes and ns._RaidRes.short(e) and " · |cffffd100" .. ns._RaidRes.short(e) .. "|r" or ""),
      right = mine and STATUS[mine.st] or "|cff999999Pas inscrit|r", right2 = "Clic : changer ma réponse",
      onClick = function() ns:GuildSignup(e.id, mine and NEXT_STATUS[mine.st] or "Y") end,
      -- Annulation envoyée à toute la guilde et sans retour possible : confirmation d'abord
      onRightClick = canCancel and function()
        ns.Ask({ text = "Annuler la sortie « " .. tostring(e.raid or "") .. " » pour toute la guilde ?", onAccept = function() ns:GuildCancelEvent(e.id) end })
      end or nil,
      tipLines = { "Présents : " .. (table.concat(names.Y, ", ") ~= "" and table.concat(names.Y, ", ") or "—"),
        "Peut-être : " .. (table.concat(names.M, ", ") ~= "" and table.concat(names.M, ", ") or "—"),
        "Absents : " .. (table.concat(names.N, ", ") ~= "" and table.concat(names.N, ", ") or "—"),
        canCancel and "|cffff8080Clic droit : annuler la sortie|r" or nil },
    }
  end
  local none = "Aucune sortie prévue." .. (ns:IsOfficer() and " Crée-en une avec le bouton « Nouvelle sortie »." or " Les officiers peuvent en créer.")
  -- Qui est encore libre cette semaine, raid par raid (fiches de guilde : Saves.lua). Clic : les noms
  local raids = ns.OpenRaids and ns:OpenRaids() or {}
  if onTab("events") then
    local e1 = evs[1]
    local left = e1 and (e1.date or 0) - now
    ns._Hero({ icon = "Interface\\Icons\\INV_Misc_Head_Dragon_01", over = ns.FrEn("Prochaine sortie", "Next outing"), title = e1 and e1.raid or "Aucune sortie prévue",
      line = e1 and dayName(e1.date) .. " " .. ns.Date("%d/%m · %H:%M", e1.date) .. (left > 0 and ns.FrEn(" · dans ", " · in ") .. ns.SpanText(left) or ns.FrEn(" · en cours", " · in progress")) or (ns:IsOfficer() and "Crée-en une avec le bouton « Nouvelle sortie »." or "Les officiers peuvent en créer."),
      stats = { { #evs, ns.FrEn("sorties prévues", "outings planned"), nil, ns.FrEn("sortie prévue", "outing planned") }, { e1 and firstY or "—", ns.FrEn("présents à la prochaine", "coming to the next one") }, { #evs > 0 and answered .. " / " .. #evs or "—", ns.FrEn("réponses données", "answers given") } },
      head = ns.FrEn("Ta réponse est attendue", "Your answer is awaited"), rows = ask, none = #evs > 0 and ns.FrEn("Tu as répondu à toutes les sorties.", "You answered every outing.") or ns.FrEn("Rien à répondre pour l'instant.", "Nothing to answer for now.") })
  end
  if #raids == 0 then return list, none end
  -- (la fiche du haut le dit déjà)
  if #list == 0 and not onTab("events") then list[1] = { title = "Aucune sortie prévue", quality = 1, icon = "Interface\\Icons\\INV_Misc_Head_Dragon_01", sub = none:gsub("^Aucune sortie prévue%. ", "") } end
  local roster = ns:GuildRoster()
  list[#list + 1] = { header = "Qui est encore libre cette semaine" }
  for _, r in ipairs(raids) do
    local free, did, unknown = {}, {}, 0
    for name, g in pairs(roster) do
      if (g.level or 0) >= 60 then
        local m = allMembers[name]
        local s, dunno = ns.MemberSave(m, r.map)
        if s then did[#did + 1] = { name = name, r = g, m = m, s = s } elseif dunno then unknown = unknown + 1 else free[#free + 1] = { name = name, r = g, m = m } end
      end
    end
    local key = "libre:" .. r.map
    local open = gOpen(key)
    local sub = "|cff4dff66" .. #free .. " libre" .. (#free > 1 and "s" or "") .. "|r" .. (#did > 0 and " · " .. #did .. " déjà fait" or "")
      .. (unknown > 0 and " · |cff9a9a9a" .. unknown .. " à confirmer|r" or "")
    local row = groupRow(key, ns.RaidName(r) .. " · " .. r.size .. " places", "Interface\\Icons\\INV_Misc_Head_Dragon_01", nil, sub, #free .. " / " .. r.size, open, math.min(100, #free / r.size * 100))
    row.tipLines = { open and "Clic : replier" or "Clic : voir qui", unknown > 0 and "À confirmer : sans l'addon, ou pas encore connectés avec cette version." or nil }
    list[#list + 1] = row
    if open then
      local function block(t, text, color)
        table.sort(t, function(p, q) if (p.r.online and 1 or 0) ~= (q.r.online and 1 or 0) then return p.r.online and true or false end return p.name < q.name end)
        for _, x in ipairs(t) do
          local role = x.m and ns.RoleIcon(x.m.role or "D") .. " " or ""
          list[#list + 1] = { indent = 24, key = key .. ":" .. x.name, rawTitle = true, title = ns.ShortName(x.name), titleColor = classColor(x.r.class), icon = ns.SpecIcon(x.m, x.r.class) or classIcon(x.r.class), quality = 1,
            sub = role .. text(x), right = x.m and x.m.ilvl and string.format("iLvl %.0f", x.m.ilvl) or "", right2 = x.r.rank or "", online = x.r.online and true or false, offline = not x.r.online,
            tip = "Clic : sa fiche", onClick = function() openSheet(x.name) end, rightColor = color }
        end
      end
      block(free, function() return "|cff4dff66Libre|r" end)
      block(did, function(x) return "|cffff7366Déjà fait|r" .. (x.s.k > 0 and " · " .. x.s.d .. " boss sur " .. x.s.k or "") .. " · libre dans " .. ns.SpanText(x.s.at - now) end)
    end
  end
  return list, none
end

-- Classe d'un membre (fiche de l'addon ou liste de guilde) ; members : fiches déjà lues (ns:GuildMembers())
local function memberClass(name, members)
  local m = members[name] or ns:MyChars()[name]
  if m and m.class then return m.class end
  local r = ns:GuildRoster()[name]
  return r and r.class
end

-- Listes dépliantes de la guilde : état ouvert / fermé par ligne (gardé tant que la fenêtre est ouverte)
-- « 2 tanks · 1 soin · 3 DPS » (rôles des fiches de l'addon), vide si aucun
local function rolesText(roles)
  local t = {}
  if roles.T > 0 then t[#t + 1] = ns.RoleIcon("T") .. " " .. roles.T end
  if roles.H > 0 then t[#t + 1] = ns.RoleIcon("H") .. " " .. roles.H end
  if roles.D > 0 then t[#t + 1] = ns.RoleIcon("D") .. " " .. roles.D end
  return table.concat(t, "   ")
end
local function setAllOpen(prefix, keys, v)
  hub.gOpenT = hub.gOpenT or {}
  for _, k in ipairs(keys) do hub.gOpenT[prefix .. k] = v end
end

-- Recettes d'un artisan pour un métier (codes « i123 » objet créé, « s456 » sort), filtrées par la recherche
-- Niveau de compétence de chaque recette (RecipesData : sort|compétence|objet créé…), par objet créé et par sort
local recipeSkill
local function skillOf(kind, id)
  if not recipeSkill then
    recipeSkill = { i = {}, s = {} }
    for _, rows in pairs(ns.RECIPES or {}) do
      for _, raw in ipairs(rows) do
        local sp, sk, item = raw:match("^(%d+)|(%d*)|(%d*)|")
        sk = tonumber(sk)
        if sk then
          if tonumber(sp) then recipeSkill.s[tonumber(sp)] = sk end
          if tonumber(item) then recipeSkill.i[tonumber(item)] = math.max(recipeSkill.i[tonumber(item)] or 0, sk) end
        end
      end
    end
  end
  return recipeSkill[kind] and recipeSkill[kind][id] or nil
end
-- Enchantements : emplacement enchanté, d'après le nom de la recette (français ou anglais), sinon d'après les
-- enchantements des fichiers du jeu (type d'emplacement, type d'arme : deux mains, bouclier, main gauche). Le nom
-- d'abord : dans ces fichiers, un même sort sert parfois à plusieurs enchantements (bracelets, bouclier, arme 2M).
local ENCH_CAT = { [1] = "Tête", [2] = "Cou", [3] = "Épaules", [4] = "Dos", [5] = "Torse", [6] = "Poignets", [7] = "Mains",
  [9] = "Jambes", [10] = "Pieds", [13] = "Arme", [14] = "Arme à distance" }
local ENCH_WEAPON = { [1] = "Arme à deux mains", [4] = "Arme à deux mains", [2] = "Bouclier", [5] = "Main gauche" }
local ENCH_WORDS = { -- (nom replié : minuscules, sans accents ; du plus précis au plus général)
  { "arme 2m", "Arme à deux mains" }, { "deux mains", "Arme à deux mains" }, { "2h weapon", "Arme à deux mains" },
  { "main gauche", "Main gauche" }, { "off-hand", "Main gauche" }, { "bouclier", "Bouclier" }, { "shield", "Bouclier" },
  { "bottes", "Pieds" }, { "boots", "Pieds" }, { "gants", "Mains" }, { "gloves", "Mains" }, { "bracelets", "Poignets" },
  { "brassards", "Poignets" }, { "bracer", "Poignets" }, { "cape", "Dos" }, { "cloak", "Dos" }, { "plastron", "Torse" },
  { "chest", "Torse" }, { "arme", "Arme" }, { "weapon", "Arme" },
}
local function enchantCategory(spell, name)
  local n = ns.Fold(name)
  if n:find("^ench") then
    for _, w in ipairs(ENCH_WORDS) do if n:find(w[1], 1, true) then return w[2] end end
  end
  local e = ns.EnchantBySpell and ns.EnchantBySpell(spell)
  if e then return (e.type == 13 and ENCH_WEAPON[e.weapon or 0]) or ENCH_CAT[e.type or 0] end
  return nil
end
-- Catégorie d'une recette, comme les titres de la fenêtre de métier du jeu : type d'objet (potions, élixirs…),
-- emplacement pour l'équipement (tête, torse…), type d'arme ; enchantements : emplacement enchanté (bottes, arme…)
local function recipeCategory(kind, id, name)
  if kind ~= "i" then
    local head = enchantCategory(id, name) or (ns.isStr(name) and name:match("^(.-)%s+%-%s+")) or nil
    return head or "Autres"
  end
  local GetInstant = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
  if not GetInstant then return "Autres" end
  local ok, _, itype, isub, loc, _, classID = pcall(GetInstant, id)
  if not ok then return "Autres" end
  if classID == 4 and ns.isStr(loc) and loc ~= "" and _G[loc] and loc ~= "INVTYPE_NON_EQUIP_IGNORE" then
    -- Armure : par emplacement, comme le jeu (Tête, Torse, Bouclier…)
    return _G[loc]
  end
  if ns.isStr(isub) and isub ~= "" and isub ~= itype then return isub end
  return ns.isStr(itype) and itype ~= "" and itype or "Autres"
end
ns._RecipeCategory = recipeCategory
-- Recette : son effet (enchantement : « +9 Agilité ») et le coût de ses composants (meilleur prix connu de chacun :
-- marchand, hôtel des ventes, fabrication). Renvoie l'effet court (pour la ligne), le coût (texte) et les lignes
-- de l'infobulle (effet, composants avec leur prix, coût total).
local function recipeExtras(kind, id)
  local bonus = ""
  if kind == "s" and ns.EnchantBySpell then
    local e = ns.EnchantBySpell(id)
    if e then local ok, t = pcall(ns.EnchantStatsText, ns, e); if ok and ns.isStr(t) then bonus = t end end
  end
  local tip, cost = {}, nil
  if bonus ~= "" then tip[#tip + 1] = "Effet : |cffffffff" .. bonus .. "|r" end
  local okC, c = pcall(ns.RecipeMatsCost, ns, kind == "s" and id or nil, kind == "i" and id or nil)
  if okC and c then
    if c.total > 0 then cost = ns.MoneyText(c.total) .. (c.missing > 0 and " +" or "") end
    tip[#tip + 1] = "Composants :"
    for _, l in ipairs(c.lines) do
      tip[#tip + 1] = "  " .. l.n .. " × " .. (itemName(l.id) or ("objet n° " .. l.id)) .. "  "
        .. (l.unit and ("|cffffffff" .. ns.MoneyText(l.unit * l.n) .. "|r") or "|cff9a9a9aprix inconnu|r")
    end
    if cost then
      tip[#tip + 1] = "Coût des composants : |cffffd100" .. ns.MoneyText(c.total) .. "|r" .. (c.missing > 0 and " |cff9a9a9a(sans les prix inconnus)|r" or "")
    else tip[#tip + 1] = "|cff9a9a9aCoût inconnu : prix des composants pas encore relevés (hôtel des ventes).|r" end
  end
  -- Composants en une ligne (« 3 × Essence de la terre, 1 × … »), et la recette à ouvrir d'un clic
  local e, mats = ns:RecipeByCode(kind .. id), {}
  for i = 1, e and #e.reag or 0, 2 do mats[#mats + 1] = e.reag[i + 1] .. " × " .. (itemName(e.reag[i]) or ("objet n° " .. e.reag[i])) end
  if e then tip[#tip + 1] = "Clic : voir la recette" end
  -- Effet long (description d'un effet spécial) : seulement dans l'infobulle
  return (#bonus <= 40) and bonus or "", cost, tip, table.concat(mats, ", "), e and e.spell
end

-- Recettes d'un artisan, rangées comme dans la fenêtre de métier : par catégorie (la plus avancée d'abord),
-- puis de la recette la plus haute à la plus basse. Titres de catégorie (header) entre les groupes.
local function recipeRows(codes, prof, q)
  local rows = {}
  q = ns.Fold(q or "")
  for code in tostring(codes or ""):gmatch("[^,]+") do
    local kind, id = code:sub(1, 1), tonumber(code:sub(2))
    if id then
      local name
      if kind == "i" then name = itemName(id)
      else
        local f = (C_Spell and C_Spell.GetSpellName) or GetSpellInfo
        if f then local ok, n = pcall(f, id); if ok and ns.isStr(n) then name = n end end
      end
      name = name or ("#" .. id)
      if q == "" or ns.Fold(name):find(q, 1, true) then
        local sk = skillOf(kind, id)
        local bonus, cost, tip, mats, spell = recipeExtras(kind, id)
        rows[#rows + 1] = { _bonus = bonus, _mats = mats, onClick = spell and function() ns:_ShowRecipe(spell) end or nil,
           id = kind == "i" and id or nil, spellID = kind ~= "i" and id or nil, noWish = true, title = kind ~= "i" and name or nil, quality = 1, _n = name,
          icon = kind ~= "i" and ((C_Spell and C_Spell.GetSpellTexture and C_Spell.GetSpellTexture(id)) or "Interface\\Icons\\Trade_Engraving") or nil,
          sub = prof .. (bonus ~= "" and (" · |cffffd100" .. bonus .. "|r") or ""), tipLines = tip,
          right = cost or (sk and ("|cff9a9a9a" .. sk .. "|r") or ""), right2 = cost and sk and ("compétence " .. sk) or nil,
          _sk = sk or 0, _cat = recipeCategory(kind, id, name) }
      end
    end
  end
  local groups, order = {}, {}
  for _, r in ipairs(rows) do
    local g = groups[r._cat]
    if not g then g = { name = r._cat, list = {}, top = 0 }; groups[r._cat] = g; order[#order + 1] = g end
    g.list[#g.list + 1] = r
    if r._sk > g.top then g.top = r._sk end
  end
  table.sort(order, function(a, b)
    if (a.name == "Autres") ~= (b.name == "Autres") then return b.name == "Autres" end
    if a.top ~= b.top then return a.top > b.top end
    return a.name < b.name
  end)
  local out = {}
  for _, g in ipairs(order) do
    table.sort(g.list, function(a, b) if a._sk ~= b._sk then return a._sk > b._sk end return a._n < b._n end)
    -- Un seul groupe : pas de titre inutile
    if #order > 1 then out[#out + 1] = { header = g.name, count = #g.list, _isCat = true } end
    for _, r in ipairs(g.list) do out[#out + 1] = r end
  end
  return out
end
ns._RecipeRows = recipeRows

GUILD_TABS.crafts = function()
  local q = hub.query or ""
  local list = {}
  if hub.gRecipes then
    local g = hub.gRecipes
    local rows = recipeRows(g.list, g.prof, q)
    local n = 0
    for _, r in ipairs(rows) do if not r.header then n = n + 1 end end
    if n > 0 then list[#list + 1] = { header = ns.ShortName(g.name) .. " · " .. g.prof, count = n } end
    for _, r in ipairs(rows) do list[#list + 1] = r end
    return list, q ~= "" and ("Aucune recette ne correspond à « " .. q .. " ».") or "Aucune recette connue pour ce métier."
  end
  if q == "" then
    -- Liste dépliante : un métier par ligne (clic : ses artisans), un artisan par ligne (clic : ses recettes)
    local byProf = {}
    for _, p in ipairs(ns:GuildProfessions()) do
      byProf[p.n] = byProf[p.n] or {}
      table.insert(byProf[p.n], p)
    end
    local profs = {}
    for prof in pairs(byProf) do profs[#profs + 1] = prof end
    local function tier(p) return MINOR_PROFS[p] and 3 or GATHER_PROFS[p] and 2 or 1 end
    table.sort(profs, function(a, b) if tier(a) ~= tier(b) then return tier(a) < tier(b) end return a < b end)
    local nMax, nAddon, gaps = 0, 0, {}
    local lastTier
    local members, roster = ns:GuildMembers(), ns:GuildRoster() -- lus une fois (tables reconstruites à chaque appel)
    for _, prof in ipairs(profs) do
      if tier(prof) ~= lastTier then
        lastTier = tier(prof)
        list[#list + 1] = { header = ({ "Métiers de fabrication", "Métiers de récolte", "Métiers secondaires" })[lastTier] }
      end
      local ws = byProf[prof]
      -- (à niveau égal, les connectés d'abord : c'est à eux qu'on peut demander)
      local function here(w) return w.name == ns.GuildMe() or (roster[w.name] or {}).online and true or false end
      table.sort(ws, function(a, b)
        if (a.r or 0) ~= (b.r or 0) then return (a.r or 0) > (b.r or 0) end
        if here(a) ~= here(b) then return here(a) end
        return a.name < b.name
      end)
      local maxed, known, specs, nOn = 0, 0, {}, 0
      local mostN, most = 0, {}
      for _, w in ipairs(ws) do
        if (w.r or 0) >= 300 then maxed = maxed + 1 end
        if here(w) then nOn = nOn + 1 end
        if (w.r or 0) > 1 then known = known + 1 end
        if ns.isStr(w.s) and w.s ~= "" then specs[w.s] = (specs[w.s] or 0) + 1 end
        local nr = 0
        if ns.isStr(w.recipes) then for _ in w.recipes:gmatch("[^,]+") do nr = nr + 1 end end
        if nr > mostN then mostN, most = nr, { w.name } elseif nr > 0 and nr == mostN then most[#most + 1] = w.name end
      end
      if maxed > 0 then nMax = nMax + 1
      elseif tier(prof) == 1 then
        gaps[#gaps + 1] = { icon = PROF_ICONS[prof], title = prof, sub = (ws[1].r or 0) > 1 and ns.FrEn("Le plus avancé : ", "Furthest along: ") .. ns.ShortName(ws[1].name) or ns.FrEn("Niveau pas encore connu", "Level not known yet"), right = (ws[1].r or 0) > 1 and ws[1].r .. " / 300" or "?",
          tip = "Clic : ses artisans", go = function() hub.gOpenT = hub.gOpenT or {}; hub.gOpenT["prof:" .. prof] = true; ns:ShowHub("guild") end }
      end
      if mostN > 0 then nAddon = nAddon + 1 end
      local sp = {}
      for k, n in pairs(specs) do sp[#sp + 1] = "|cffffd100" .. k .. "|r" .. (n > 1 and (" ×" .. n) or "") end
      table.sort(sp)
      -- Qui connaît le plus de recettes (ex aequo : deux noms, puis « +N ») ; sans recettes connues (récolte),
      -- le niveau le plus haut, seulement si personne n'est au maximum
      local top
      if mostN > 0 and not GATHER_PROFS[prof] then
        local names = {}
        for i = 1, math.min(2, #most) do names[i] = ns.ShortName(most[i]) end
        top = table.concat(names, ", ") .. (#most > 2 and (" +" .. (#most - 2)) or "") .. ns.FrEn(" : ", ": ") .. ns.N(mostN, ns.FrEn("recette", "recipe"), ns.FrEn("recettes", "recipes"))
      elseif maxed == 0 and ws[1] and (ws[1].r or 0) > 1 then
        top = "niveau le plus haut : " .. ns.ShortName(ws[1].name) .. " (" .. ws[1].r .. ")"
      end
      local parts = {}
      if maxed > 0 then parts[#parts + 1] = "|cff4dff66" .. maxed .. ns.FrEn(" au maximum", " at max skill") .. "|r" end
      if nOn > 0 then parts[#parts + 1] = "|cff4dff66" .. nOn .. ns.FrEn(" en ligne", " online") .. "|r" end
      if top then parts[#parts + 1] = top end
      if #sp > 0 then parts[#parts + 1] = table.concat(sp, ", ") end
      if known < #ws then parts[#parts + 1] = "|cff9a9a9aniveau connu : " .. known .. " / " .. #ws .. "|r" end
      local open = gOpen("prof:" .. prof)
      list[#list + 1] = groupRow("prof:" .. prof, prof, PROF_ICONS[prof] or "Interface\\Icons\\INV_Misc_Note_01", nil,
        table.concat(parts, " · "), #ws, open)
      if open then
        for _, w in ipairs(ws) do
          local n = 0
          if ns.isStr(w.recipes) then for _ in w.recipes:gmatch("[^,]+") do n = n + 1 end end
          local known = (w.r or 0) > 1
          local spec = ns.isStr(w.s) and w.s ~= "" and w.s or nil
          local rkey = "rec:" .. w.name .. ":" .. prof
          local ropen = gOpen(rkey)
          local info = {}
          if spec then info[#info + 1] = "|cffffd100" .. spec .. "|r" end
          if GATHER_PROFS[prof] or MINOR_PROFS[prof] then
            if not w.addon then info[#info + 1] = "|cff888888sans l'addon|r" end
          elseif n > 0 then info[#info + 1] = n .. " recette" .. (n > 1 and "s" or "") .. " · |cff9a9a9a" .. (ropen and "clic : replier" or "clic : voir") .. "|r"
          elseif w.addon and w.name == ns.GuildMe() then info[#info + 1] = "recettes pas encore lues · ouvre ta fenêtre de " .. prof .. " une fois"
          elseif w.addon then info[#info + 1] = "recettes pas encore lues"
          else info[#info + 1] = "|cff888888sans l'addon : recettes inconnues|r" end
          local cls = memberClass(w.name, members)
          list[#list + 1] = { key = rkey, indent = 24, rawTitle = true, title = ns.ShortName(w.name), titleColor = classColor(cls),
            icon = classIcon(cls), quality = 1, sub = table.concat(info, "  ·  "), online = here(w), offline = not here(w),
            right = known and tostring(w.r) or "?", rightColor = (w.r or 0) >= 300 and { 0.3, 1, 0.4 } or nil,
            pct = known and math.min(100, w.r / 3) or nil,
            tipLines = { n > 0 and "Clic : ses recettes" or "Clic : déplier", "Clic droit : sa fiche" },
            -- Clic : déplie sur place (ses recettes, ou pourquoi elles manquent) ; la liste ne bouge pas
            onClick = function() hub.gOpenT = hub.gOpenT or {}; hub.gOpenT[rkey] = not ropen; ns:ShowHub("guild") end,
            onRightClick = function() openSheet(w.name) end }
          if ropen and n > 0 then
            for _, r in ipairs(recipeRows(w.recipes, prof, "")) do
              if not r.header then
                r.indent = 48
                -- Ce que fait la recette et ses composants ; compétence à droite
                r.sub = (r._bonus ~= "" and ("|cffffd100" .. r._bonus .. "|r") or "") .. ((r._bonus ~= "" and r._mats ~= "") and " · " or "") .. r._mats
                r.right, r.right2 = r._sk > 0 and tostring(r._sk) or "", nil
              else r.header = "      " .. r.header end
              list[#list + 1] = r
            end
          elseif ropen then
            local why = not w.addon and "Pas d'addon : le jeu ne donne pas ses recettes."
              or (w.name == ns.GuildMe() and ("Ouvre une fois ta fenêtre de " .. prof .. " : tes recettes seront lues et partagées."))
              or ("Ses recettes de " .. prof .. " arriveront quand il ouvrira une fois sa fenêtre de métier.")
            list[#list + 1] = { indent = 48, title = why, quality = 1, noWish = true, icon = "Interface\\Icons\\INV_Misc_Note_01",
              sub = "Clic droit sur son nom : sa fiche", onRightClick = function() openSheet(w.name) end }
          end
        end
      end
    end
    -- Colonne de droite : les cooldowns des artisans (transmutation, étoffe lunaire, tamis à sel…), prêts en premier
    local cds, ready, total, soonest = ns:CooldownRows(2)
    local sub = string.format(ns.FrEn("Recharges des artisans avec l'addon : %d prête%s sur %d", "Crafter cooldowns (members with the addon): %d ready%s of %d"), ready, (ready > 1 and ns.LANG ~= "en") and "s" or "", total)
    if soonest and ns.CooldownShortWait then sub = sub .. " · prochain dans " .. ns.CooldownShortWait(soonest) end
    if total > 0 then hub.pageSub:SetText(sub .. ". Clic sur un métier : ses artisans ; sur un artisan : ses recettes.") end
    for _, r in ipairs(cds) do list[#list + 1] = r end
    if onTab("crafts") and #profs > 0 then
      table.sort(gaps, function(a, b) return a.title < b.title end)
      ns._Hero({ icon = "Interface\\Icons\\Trade_BlackSmithing", over = ns.FrEn("Les métiers de ta guilde", "Your guild's professions"), title = ns.N(#profs, ns.FrEn("métier pratiqué", "profession covered"), ns.FrEn("métiers pratiqués", "professions covered")),
        line = ns.FrEn("Clique sur un métier pour voir ses artisans", "Click a profession to see its crafters"), pct = nMax / #profs * 100,
        stats = { { nMax, ns.FrEn("avec un artisan au maximum", "with a maxed crafter") }, { nAddon, ns.FrEn("avec leurs recettes connues", "with known recipes") }, { total > 0 and ready .. " / " .. total or "—", ns.FrEn("fabrications prêtes", "cooldowns ready"), ready > 0 and { 0.35, 1, 0.45 } or nil } },
        -- (capture du 29/12/2026 : « Il manque un artisan au maximum » au-dessus de « Chaque métier … a son artisan »)
        head = #gaps > 0 and ns.FrEn("Il manque un artisan au maximum", "Missing a maxed crafter") or ns.FrEn("Artisans au maximum", "Maxed crafters"), rows = gaps, none = ns.FrEn("Chaque métier d'artisanat a son artisan au maximum.", "Every crafting profession has a maxed crafter.") })
    end
    return list, "Aucun métier connu pour l'instant. Les recettes d'un membre qui a l'addon sont lues quand il ouvre sa fenêtre de métier ; ouvre la fenêtre de guilde du jeu pour les autres."
  end
  for i, c in ipairs(ns:GuildCrafters(q)) do
    if i > 200 then break end
    local who = {}
    for _, n in ipairs(c.who) do who[#who + 1] = ns.ShortName(n) end
    -- Effet (enchantements) et coût des composants, comme dans la fenêtre de métier
    local bonus, cost, tip, _, spell = recipeExtras(c.kind, c.id)
    table.insert(tip, 1, "Peut le fabriquer : |cff4dff66" .. table.concat(who, ", ") .. "|r")
    local nWho = #c.who .. " artisan" .. (#c.who > 1 and "s" or "")
    list[#list + 1] = { id = c.kind == "i" and c.id or nil, spellID = c.kind ~= "i" and c.id or nil, noWish = true, title = c.kind ~= "i" and c.name or nil, quality = 1,
      icon = c.kind ~= "i" and ((C_Spell and C_Spell.GetSpellTexture and C_Spell.GetSpellTexture(c.id)) or "Interface\\Icons\\Trade_Engraving") or nil,
      sub = c.prof .. (bonus ~= "" and (" · |cffffd100" .. bonus .. "|r") or "") .. " · |cff4dff66" .. table.concat(who, ", ") .. "|r",
      onClick = spell and function() ns:_ShowRecipe(spell) end or nil,
      right = cost or nWho, right2 = cost and nWho or nil, tipLines = tip, tip = "Peut le fabriquer : " .. table.concat(who, ", ") }
  end
  return list, "Personne dans la guilde ne connaît une recette qui correspond à « " .. q .. " »."
end

-- Spécialisations de métier : métier → spécialisation → artisans
-- Spécialisations de combat (fiches de l'addon) : liste dépliante par classe et spécialisation
local ROLE_SHORT = { T = "Tank", H = "Soigneur", D = "DPS" }
local function memberRow(name, r, m, cls, extraSub)
  local sub = {}
  sub[#sub + 1] = "Niv " .. (r.level or "?")
  if m and ns.SpecLine(m) then sub[#sub + 1] = ns.SpecOnly(ns.SpecLine(m)) end
  if m and ROLE_SHORT[m.role or ""] then sub[#sub + 1] = ns.RoleText(m.role) end
  if extraSub then sub[#sub + 1] = extraSub end
  if not m then sub[#sub + 1] = "|cff888888sans l'addon|r" end
  if #sub == 0 then sub[1] = "|cff888888—|r" end
  return { key = "m:" .. name, indent = 24, rawTitle = true, title = ns.ShortName(name), titleColor = classColor(cls), icon = ns.SpecIcon(m, cls) or classIcon(cls), quality = 1,
    sub = table.concat(sub, " · "), right = (m and m.ilvl) and string.format("iLvl %.1f", m.ilvl) or "",
    right2 = r.rank or "", online = r.online and true or false, offline = not r.online,
    tip = "Clic : sa fiche", onClick = function() openSheet(name) end }
end
local function byOnline(a, b)
  if (a.r.online and 1 or 0) ~= (b.r.online and 1 or 0) then return a.r.online and true or false end
  if ((a.m and a.m.ilvl) or 0) ~= ((b.m and b.m.ilvl) or 0) then return ((a.m and a.m.ilvl) or 0) > ((b.m and b.m.ilvl) or 0) end
  if (a.r.level or 0) ~= (b.r.level or 0) then return (a.r.level or 0) > (b.r.level or 0) end
  return a.name < b.name
end

GUILD_TABS.specs = function()
  local roster, members = ns:GuildRoster(), ns:GuildMembersAndMe()
  local maxLvl = (GetMaxPlayerLevel and GetMaxPlayerLevel()) or 60
  local by, keys, unknown = {}, {}, {}
  for name, r in pairs(roster) do
    if hub.gAllLevels or (r.level or 0) >= maxLvl then
      local m = members[name]
      local spec = m and ns.isStr(m.spec) and ns.SpecOnly(m.spec) or nil
      local x = { name = name, r = r, m = m }
      if spec then
        local k = (r.class or "?") .. "|" .. spec
        if not by[k] then by[k] = { class = r.class, spec = spec, list = {} }; keys[#keys + 1] = k end
        table.insert(by[k].list, x)
      else unknown[#unknown + 1] = x end
    end
  end
  local rank = {}
  for i, c in ipairs(CLASS_ORDER) do rank[c] = i end
  table.sort(keys, function(a, b)
    local A, B = by[a], by[b]
    if (rank[A.class] or 99) ~= (rank[B.class] or 99) then return (rank[A.class] or 99) < (rank[B.class] or 99) end
    return A.spec < B.spec
  end)
  local list, lastClass = {}, nil
  for _, k in ipairs(keys) do
    local g = by[k]
    if g.class ~= lastClass then lastClass = g.class; list[#list + 1] = { header = className(g.class) } end
    table.sort(g.list, byOnline)
    local on, roles = 0, { T = 0, H = 0, D = 0 }
    for _, x in ipairs(g.list) do if x.r.online then on = on + 1 end; if roles[x.m.role or ""] then roles[x.m.role] = roles[x.m.role] + 1 end end
    local open = gOpen("spec:" .. k)
    list[#list + 1] = groupRow("spec:" .. k, g.spec, classIcon(g.class), classColor(g.class),
      string.format("%d personnage%s · %d en ligne%s", #g.list, #g.list > 1 and "s" or "", on, rolesText(roles) ~= "" and (" · " .. rolesText(roles)) or ""), #g.list, open)
    if open then for _, x in ipairs(g.list) do list[#list + 1] = memberRow(x.name, x.r, x.m, g.class) end end
  end
  if #unknown > 0 then
    table.sort(unknown, byOnline)
    list[#list + 1] = { header = "Sans l'addon" }
    local open = gOpen("spec:?")
    list[#list + 1] = groupRow("spec:?", "Spécialisation inconnue", "Interface\\Icons\\INV_Misc_QuestionMark", nil,
      "Le jeu ne donne pas la spécialisation des membres sans l'addon", #unknown, open)
    if open then for _, x in ipairs(unknown) do list[#list + 1] = memberRow(x.name, x.r, nil, x.r.class) end end
  end
  if onTab("specs") and #keys + #unknown > 0 then
    local roles, n, rare = { T = 0, H = 0, D = 0 }, 0, {}
    for _, k in ipairs(keys) do
      local g = by[k]
      n = n + #g.list
      for _, x in ipairs(g.list) do if roles[x.m.role or ""] then roles[x.m.role] = roles[x.m.role] + 1 end end
      rare[#rare + 1] = { _n = #g.list, icon = classIcon(g.class), title = g.spec, sub = className(g.class), right = tostring(#g.list), tip = "Clic : voir qui", go = function() hub.gOpenT = hub.gOpenT or {}; hub.gOpenT["spec:" .. k] = true; ns:ShowHub("guild") end }
    end
    table.sort(rare, function(a, b) if a._n ~= b._n then return a._n < b._n end return a.sub .. a.title < b.sub .. b.title end)
    ns._Hero({ icon = "Interface\\Icons\\INV_Misc_Book_11", over = ns.FrEn("Les spécialisations de ta guilde", "Your guild's specs"), title = ns.N(#keys, ns.FrEn("spécialisation jouée", "spec played"), ns.FrEn("spécialisations jouées", "specs played")),
      line = string.format(ns.FrEn("%d personnages sur %d ont une spécialisation connue", "%d characters out of %d have a known spec"), n, n + #unknown), pct = n / math.max(1, n + #unknown) * 100,
      stats = { { roles.T, "Tanks" }, { roles.H, ns.FrEn("soigneurs", "healers") }, { roles.D, "DPS" } },
      head = ns.FrEn("Les plus rares", "The rarest"), rows = rare, none = ns.FrEn("Seuls les membres qui ont l'addon donnent leur spécialisation.", "Only members with the addon share their spec.") })
  end
  return list, guildEmpty()
end

-- Classes : liste dépliante, une ligne par classe, les personnages en dessous (en ligne d'abord)
GUILD_TABS.classes = function()
  local roster, members = ns:GuildRoster(), ns:GuildMembersAndMe()
  local maxLvl = (GetMaxPlayerLevel and GetMaxPlayerLevel()) or 60
  local by = {}
  local roleF = hub.gRole
  for name, r in pairs(roster) do
    local m = members[name]
    if (hub.gAllLevels or (r.level or 0) >= maxLvl) and (not roleF or (m and (m.role or "D") == roleF)) then
      local c = r.class or "?"
      by[c] = by[c] or {}
      table.insert(by[c], { name = name, r = r, m = m })
    end
  end
  local order, known = {}, {}
  for _, c in ipairs(CLASS_ORDER) do known[c] = true; if by[c] then order[#order + 1] = c end end
  for c in pairs(by) do if not known[c] then order[#order + 1] = c end end
  local list = {}
  local total, biggest = 0, 1
  for _, l in pairs(by) do total = total + #l; biggest = math.max(biggest, #l) end
  for _, c in ipairs(order) do
    local l = by[c]
    table.sort(l, byOnline)
    local on, roles = 0, { T = 0, H = 0, D = 0 }
    for _, x in ipairs(l) do if x.r.online then on = on + 1 end; if x.m and roles[x.m.role or ""] then roles[x.m.role] = roles[x.m.role] + 1 end end
    local open = gOpen("class:" .. c)
    local rt = rolesText(roles)
    list[#list + 1] = groupRow("class:" .. c, className(c), classIcon(c), classColor(c),
      string.format("|cff4dff66%d en ligne|r%s · %.0f %% de la guilde", on, rt ~= "" and (" · " .. rt) or "", #l / math.max(1, total) * 100),
      #l, open, #l / math.max(1, biggest) * 100)
    if open then for _, x in ipairs(l) do list[#list + 1] = memberRow(x.name, x.r, x.m, c) end end
  end
  if onTab("classes") and total > 0 then
    local on, rare = 0, {}
    for _, c in ipairs(order) do
      for _, x in ipairs(by[c]) do if x.r.online then on = on + 1 end end
      rare[#rare + 1] = { _n = #by[c], icon = classIcon(c), title = className(c), sub = ns.FrEn("Peu nombreux dans la guilde", "Few of them in the guild"), right = tostring(#by[c]), tip = "Clic : voir qui",
        go = function() hub.gOpenT = hub.gOpenT or {}; hub.gOpenT["class:" .. c] = true; ns:ShowHub("guild") end }
    end
    table.sort(rare, function(a, b) if a._n ~= b._n then return a._n < b._n end return a.title < b.title end)
    ns._Hero({ icon = "Interface\\Icons\\INV_Shirt_GuildTabard_01", over = roleF and ns.RoleText(roleF) or ns.FrEn("Ta guilde", "Your guild"), title = ns.N(total, ns.FrEn("personnage", "character"), ns.FrEn("personnages", "characters")), pct = on / total * 100,
      line = string.format(ns.FrEn("%d en ligne", "%d online"), on), stats = { { #order, ns.FrEn("classes présentes", "classes present"), nil, ns.FrEn("classe présente", "class present") }, { biggest, ns.FrEn("dans la plus nombreuse", "in the largest one") }, { on, ns.FrEn("en ligne", "online"), on > 0 and { 0.35, 1, 0.45 } or nil } },
      head = ns.FrEn("Les classes les plus rares", "The rarest classes"), rows = rare })
  end
  return list, guildEmpty()
end

-- Équipement des membres : niveau d'objet, avancement, pièces sans enchantement
-- Pièces d'un membre sans enchantement utile : le nombre, son équipement lu (nil : pas partagé ou pas encore lu) et
-- « pas encore lu ». usefulBy : « emplacement:objet » → un bonus utile existe ? (gardé d'un membre à l'autre)
local function enchMissing(m, usefulBy)
  local gear = ns.ParseGear(m.gear)
  -- (liste vide ou niveau d'objet à 0 : l'équipement n'a pas encore été lu, ce n'est pas « tout est enchanté »)
  local unread = gear and (next(gear) == nil or m.ilvl == 0)
  if unread then gear = nil end
  local missing = 0
  for slot, g in pairs(gear or {}) do
    if g.ench == 0 and ns.SLOT_NAMES[slot] then
      local link = "item:" .. g.id
      local ok, can = pcall(ns.IsEnchantable, ns, slot, link)
      if ok and can then
        -- Comme pour toi : seulement s'il existe un bonus utile (pas les épaules à résistances). Arme à distance :
        -- une lunette est toujours utile (pas de calcul, il relirait les recettes de toute la guilde)
        local k = slot .. ":" .. g.id
        local useful = slot == 18 or usefulBy[k]
        if useful == nil then
          local okB, best, score = pcall(ns.BestEnchant, ns, slot, link)
          useful = not okB or (best ~= nil and (score or 0) > 0)
          usefulBy[k] = useful
        end
        if useful then missing = missing + 1 end
      end
    end
  end
  return missing, gear, unread
end
ns._GuildEnchMissing = enchMissing -- (tableau de bord : TableauBord.lua)

GUILD_TABS.gear = function()
  local list = {}
  local nEnch, nShared, rows = 0, 0, {} -- (la fiche en tête)
  -- « emplacement:objet » → bonus utile ? (plusieurs membres portent le même objet ; gardé pour cet affichage seulement :
  -- la réponse dépend de ta spé et de qui connaît les recettes)
  local usefulBy = {}
  local q = hub.query and ns.Fold(hub.query) or ""
  local maxLvl = (GetMaxPlayerLevel and GetMaxPlayerLevel()) or 60
  for name, m in pairs(ns:GuildMembers()) do
    if (hub.gGearAll or (m.level or 0) >= maxLvl) and (q == "" or ns.Fold(name):find(q, 1, true)) then
      local missing, gear, unread = enchMissing(m, usefulBy)
      if gear then
        nShared = nShared + 1
        if missing == 0 then nEnch = nEnch + 1
        else rows[#rows + 1] = { _k = missing, icon = classIcon(m.class), title = ns.ShortName(name), sub = ns.FrEn("pièces sans enchantement", "pieces without an enchant"), right = tostring(missing), color = { 1, 0.45, 0.4 },
          tip = "Clic : son équipement pièce par pièce", go = function() openSheet(name) end } end
      end
      -- (bien équipé, mais presque rien pour sa spé principale : il porte la tenue de l'autre ; « 2 % » ne disait rien)
      local odd = ns.isNum(m.pct) and m.pct < 25 and (m.ilvl or 0) >= 55
      list[#list + 1] = { rawTitle = true, title = ns.ShortName(name), titleColor = classColor(m.class), icon = classIcon(m.class), quality = 1,
        sub = string.format("%s%s%s", "Niv " .. (m.level or "?") .. " · ",
          ((ns.SpecLine(m) or m.spec or className(m.class)):gsub("^MS : ", "")),
          gear and (missing > 0 and string.format("  ·  |cffff6060%d pièce%s sans enchantement ni renfort|r", missing, missing > 1 and "s" or "") or "  ·  |cff59ff70tout est enchanté|r")
            or unread and "  ·  |cff888888" .. ns.FrEn("équipement pas encore lu", "gear not read yet") .. "|r" or "  ·  |cff888888équipement pas encore partagé|r"),
        right = m.ilvl and not unread and string.format("iLvl %.1f", m.ilvl) or "", right2 = unread and "" or odd and "Équipement d'une autre spé" or m.pct and string.format("%.0f %% de l'équipement idéal", m.pct) or "",
        pct = not odd and not unread and m.pct or nil, onClick = function() openSheet(name) end, tip = "Clic : son équipement pièce par pièce",
        _ilvl = m.ilvl or 0 }
    end
  end
  table.sort(list, function(a, b) if a._ilvl ~= b._ilvl then return a._ilvl > b._ilvl end return a.title < b.title end)
  if #list > 0 then
    local sum, nRead = 0, 0
    for _, x in ipairs(list) do if x._ilvl > 0 then sum, nRead = sum + x._ilvl, nRead + 1 end end
    nRead = math.max(1, nRead)
    if hub.page == "guild" and ns._GuildPageKey() == "g:gear" then
      table.sort(rows, function(a, b) if a._k ~= b._k then return a._k > b._k end return a.title < b.title end)
      ns._Hero({ icon = "Interface\\Icons\\INV_Chest_Plate06", over = ns.GuildKey() and GetGuildInfo and ns.isStr((GetGuildInfo("player"))) and (GetGuildInfo("player")) or "", title = ns.Dec(string.format(ns.FrEn("Niveau d'objet moyen : %.1f", "Average item level: %.1f"), sum / nRead)),
        pct = nShared > 0 and nEnch / nShared * 100 or nil, line = string.format(ns.FrEn(nEnch > 1 and "%d entièrement enchantés sur %d" or "%d entièrement enchanté sur %d", "%d fully enchanted out of %d"), nEnch, nShared),
        stats = { { #list, ns.FrEn("avec l'addon", "with the addon") }, { ns.Dec(string.format("%.1f", list[1]._ilvl)), ns.FrEn("le meilleur", "the best") }, { #rows, ns.FrEn("à enchanter", "to enchant"), #rows > 0 and { 1, 0.82, 0.3 } or nil } },
        head = ns.FrEn("À enchanter d'abord", "Enchant these first"), rows = rows, none = ns.FrEn("Tout le monde est enchanté.", "Everyone is enchanted.") })
    end
    table.insert(list, 1, { header = ns.Dec(string.format("%d personnage%s · iLvl moyen %.1f", #list, #list > 1 and "s" or "", sum / nRead)) })
  end
  return list, hub.gGearAll and "Aucun membre avec l'addon pour l'instant." or ("Aucun membre niveau " .. maxLvl .. " avec l'addon. « Niveau 60 seulement » : voir tous les niveaux.")
end

-- Accès (clés et harmonisations) : seulement ceux qu'on peut faire aujourd'hui (instance ouverte) et ceux
-- dont l'instance ouvre dans les 14 jours ; liste dépliante : qui l'a, qui est en cours, qui ne l'a pas
local function attState(key) return ns:AttuneState(key) end
GUILD_TABS.att = function()
  local list = {}
  local myRec = ns:UpdateMyRecord()
  local roster, members = ns:GuildRoster(), ns:GuildMembersAndMe()
  local myName = ns.GuildMe() -- une fois pour toute la page (pas pour chaque accès × chaque membre)
  local groups = { open = {}, soon = {} }
  local mineN, all, whole, rows = 0, 0, 0, {} -- (la fiche en tête)
  local someone = false -- un membre de niveau 55+ avec l'addon est connu
  for _, a in ipairs(ns.ATTUNEMENTS) do
    local st, date0 = attState(a.key)
    if groups[st] then table.insert(groups[st], { a = a, date = date0 }) end
  end
  local function block(entries, header)
    if #entries == 0 then return end
    list[#list + 1] = { header = header }
    for _, e in ipairs(entries) do
      local a = e.a
      local steps = ns:AttuneSteps(a)
      local total = steps and #steps or 0
      local done, going, missing, unknown = {}, {}, {}, 0
      for name, r in pairs(roster) do
        if (r.level or 0) >= 55 then
          local m = members[name]
          if not m then unknown = unknown + 1
          else
            local stp = (m.attStep and m.attStep[a.key]) or 0
            local mine = name == myName
            local has = (mine and myRec and ns.AttOf(myRec, a.key)) or (not mine and m.att and m.att[a.key])
            local x = { name = name, r = r, m = m, step = stp }
            if has then done[#done + 1] = x elseif stp > 0 and total > 0 then going[#going + 1] = x else missing[#missing + 1] = x end
          end
        end
      end
      local known = #done + #going + #missing
      local key = "att:" .. a.key
      local open = gOpen(key)
      local mine = ns.AttOf(myRec, a.key)
      if not e.date then
        all = all + 1
        if mine then mineN = mineN + 1 end
        someone = someone or known > 0
        if known > 0 and #done == known then whole = whole + 1
        elseif known > 0 then
          -- (nom court : la parenthèse passe en seconde ligne, la colonne est étroite)
          local short, where = ns.Tr(a.name):match("^(.-) %((.+)%)$")
          rows[#rows + 1] = { _k = #done / known, _n = #rows, icon = attIcon(a), title = short or ns.Tr(a.name), sub = where and (where .. " · " .. (known - #done) .. ns.FrEn(" sans l'accès", " without it")) or ns.N(known - #done, ns.FrEn("membre ne l'a pas encore", "member still needs it"), ns.FrEn("membres ne l'ont pas encore", "members still need it")), right = #done .. " / " .. known,
            tip = "Clic : voir qui l'a", go = function() hub.gOpenT = hub.gOpenT or {}; hub.gOpenT[key] = true; ns:ShowHub("guild") end }
        end
      end
      local myStep = (myRec.attStep and myRec.attStep[a.key]) or 0
      local me = mine and "|cff4dff66toi : fait|r" or ((myStep > 0 and total > 0) and ("|cffffd100toi : " .. myStep .. "/" .. total .. "|r") or "|cffff6060toi : à faire|r")
      local sub = me .. " · |cff4dff66" .. #done .. ns.FrEn(#done > 1 and " l'ont" or " l'a", #done == 1 and " has it" or " have it") .. "|r" .. (#going > 0 and (" · |cffffd100" .. #going .. " en cours|r") or "")
        .. (#missing > 0 and (" · " .. #missing .. " à faire") or "")
      if e.date then sub = "|cffffd100Ouvre le " .. e.date:gsub("^(%d+)-(%d+)-(%d+)$", "%3/%2") .. "|r · " .. sub end
      local row = groupRow(key, a.name, attIcon(a), mine and { 0.3, 1, 0.4 } or nil, sub, known > 0 and (#done .. " / " .. known) or "—", open,
        known > 0 and (#done / known * 100) or nil)
      row.onRightClick = function() ns:ToggleAttManual(a.key); ns:ShowHub("guild") end
      row.tipLines = { open and "Clic : replier" or "Clic : voir qui l'a", "Clic droit : corriger ton statut à la main" }
      list[#list + 1] = row
      if open then
        local function add(t, label, color)
          table.sort(t, function(p, q) if (p.r.online and 1 or 0) ~= (q.r.online and 1 or 0) then return p.r.online and true or false end return p.name < q.name end)
          for _, x in ipairs(t) do
            list[#list + 1] = { indent = 24, rawTitle = true, title = ns.ShortName(x.name), titleColor = classColor(x.r.class), icon = ns.SpecIcon(x.m, x.r.class) or classIcon(x.r.class), quality = 1,
              sub = label(x), right = "", right2 = x.r.rank or "", online = x.r.online and true or false, offline = not x.r.online,
              tip = "Clic : sa fiche", onClick = function() openSheet(x.name) end, rightColor = color }
          end
        end
        add(done, function() return "|cff4dff66✓ Fait|r" end)
        add(going, function(x) return "|cffffd100En cours : étape " .. x.step .. " / " .. total .. "|r" end)
        add(missing, function() return "|cffff6060Non commencé|r" end)
        if unknown > 0 then
          list[#list + 1] = { indent = 24, title = unknown .. " membre" .. (unknown > 1 and "s" or "") .. " niveau 55+ sans l'addon", quality = 1,
            icon = "Interface\\Icons\\INV_Misc_QuestionMark", sub = "|cff9a9a9aLe jeu ne partage pas les quêtes : état inconnu tant qu'ils n'ont pas l'addon|r" }
        end
      end
    end
  end
  block(groups.open, "Disponibles maintenant")
  block(groups.soon, "Ouvrent bientôt : prépare ton accès")
  if all > 0 and hub.page == "guild" and ns._GuildPageKey() == "g:att" then
    table.sort(rows, function(a, b) if a._k ~= b._k then return a._k > b._k end return a._n < b._n end)
    ns._Hero({ icon = "Interface\\Icons\\INV_Misc_Key_03", over = ns.FrEn("Clés et harmonisations", "Keys and attunements"), title = string.format(ns.FrEn("%d accès sur %d pour toi", "%d accesses out of %d for you"), mineN, all), pct = mineN / all * 100,
      line = ns.FrEn("Membres de niveau 55 et plus, avec l'addon", "Members level 55 and up, with the addon"),
      stats = { { mineN, ns.FrEn("à toi", "yours"), mineN > 0 and { 0.35, 1, 0.45 } or nil }, { whole, ns.FrEn("faits par tous", "done by all") }, { all - whole, ns.FrEn("à finir ensemble", "to finish together") } },
      head = ns.FrEn("Presque tout le monde l'a", "Almost everyone has it"), rows = rows, none = someone and ns.FrEn("Toute la guilde a tous les accès.", "The whole guild has every access.")
        or ns.FrEn("Aucun membre de niveau 55 ou plus avec l'addon pour l'instant.", "No member level 55 or up with the addon yet.") })
  end
  return list, "Aucune clé ni harmonisation n'est ouverte ou n'ouvre dans les 14 prochains jours."
end

GUILD_TABS.me = function()
  local rec = ns:UpdateMyRecord()
  local g = ns.GuildKey()
  local main = ns.db.mains and ns.db.mains[g]
  local list = {}
  for name, r in pairs(ns:MyChars()) do
    if r.guild == g then
      list[#list + 1] = { rawTitle = true, title = ns.ShortName(name) .. (name == main and "  |cffffd100(" .. ns.Tr("principal") .. ")|r" or "  |cff999999(" .. ns.Tr("reroll") .. ")|r"), titleColor = classColor(r.class),
        icon = ns.SpecIcon(r) or classIcon(r.class), sub = string.format("Niv %s · %s · %s", r.level or "?", (ns.SpecLine(r) or ""):gsub("^MS : ", ""), ns.RoleText(r.role or "D")),
        right = r.ilvl and string.format("iLvl %.1f", r.ilvl) or "—", right2 = r.t and ("vu le " .. ns.Date("%d/%m", r.t)) or "" }
    end
  end
  -- Spé principale / secondaire : clic pour passer à la suivante (secondaire : « aucune » possible)
  local _, myClass = UnitClass("player")
  local specsList = ns.CLASS_SPECS[myClass or ""] or {}
  local function nextOf(cur, allowNone)
    local opts = {}
    for _, x in ipairs(specsList) do opts[#opts + 1] = x end
    if allowNone then opts[#opts + 1] = false end
    for i, x in ipairs(opts) do if x == (cur or false) then return opts[i % #opts + 1] end end
    return opts[1]
  end
  list[#list + 1] = { title = "Spé principale (MS)", quality = 1, icon = ns.SpecIcon({ ms = rec.ms, class = rec.class }) or "Interface\\Icons\\Ability_Warrior_BattleShout",
    sub = (rec.msManual and "Choisie par toi" or "Lue dans tes talents") .. " · clic : changer · donne ton rôle, sert au butin et à la composition des raids",
    right = rec.ms and ("|cffffd100" .. rec.ms .. "|r") or "|cff9a9a9aà choisir|r", right2 = rec.ms and ns.RoleText(rec.role or "D") or nil,
    onClick = function() ns:SetMySpec("ms", nextOf(rec.ms, false)); ns:ShowHub("guild") end }
  -- (pas choisie : celle de ta double spé, que la guilde voit déjà)
  local os = rec.os or rec.dual and rec.specs and rec.specs[2] or nil
  if os == "" or os == rec.ms then os = nil end
  list[#list + 1] = { title = "Spé secondaire (OS)", quality = 1, icon = (os and ns.SpecIcon({ ms = os, class = rec.class })) or "Interface\\Icons\\Ability_Warrior_DefensiveStance",
    sub = (rec.dual and "Ta double spé" or "Pas de double spé") .. " · clic : changer (ou « aucune »)",
    right = os and ("|cffffd100" .. os .. "|r") or "|cff9a9a9aaucune|r", right2 = rec.os and ns.RoleText(rec.roleOS or "D") or nil,
    onClick = function() local n = nextOf(rec.os, true); ns:SetMySpec("os", n or nil); ns:ShowHub("guild") end }
  list[#list + 1] = { title = "Note pour la guilde", quality = 1, icon = "Interface\\Icons\\INV_Misc_Note_02", sub = rec.note and rec.note ~= "" and rec.note or "Aucune · clic : écrire une note",
    onClick = function() editPopup("WFO_GUILD_NOTE", "Ta note pour la guilde (60 caractères) :", function(t) ns:SetMyNote(t); ns:ShowHub("guild") end) end }
  -- Réglage des officiers : visible du maître de guilde et des officiers seulement
  if ns:CanSetOfficerRank() or ns:IsOfficer() then
  list[#list + 1] = { title = "Rang minimum des officiers", quality = 1, icon = "Interface\\Icons\\INV_Misc_Key_03",
    -- Réglé par le maître de guilde seul, et diffusé à toute la guilde
    sub = "Rangs 0 à " .. (ns:GuildDB().officerRank or 1) .. " : créent et annulent les sorties (0 = maître)."
      .. (ns:CanSetOfficerRank() and " Clic pour changer." or " Réglé par le maître de guilde."),
    right = tostring(ns:GuildDB().officerRank or 1),
    onClick = ns:CanSetOfficerRank() and function() ns:SetOfficerRank(((ns:GuildDB().officerRank or 1) + 1) % 4); ns:ShowHub("guild") end or nil }
  end
  -- Aussi partagé avec la guilde : ce qu'elle lit de toi ailleurs, chaque ligne ouvre sa page (24/12/2026 : la page
  -- s'arrêtait après quatre lignes)
  do
    local GREY = "|cff9a9a9a"
    list[#list + 1] = { header = ns._RecordShared() and ns.FrEn("Aussi partagé avec ta guilde", "Also shared with your guild") or ns.FrEn("Pas partagé en ce moment", "Not shared right now") }
    local t = {}
    for _, pr in ipairs(rec.profs or {}) do if ns.isStr(pr.n) then t[#t + 1] = ns.Tr(pr.n) .. " " .. (pr.r or 0) end end
    list[#list + 1] = { rawTitle = true, title = ns.FrEn("Tes métiers", "Your professions"), quality = 1, icon = "Interface\\Icons\\Trade_BlackSmithing",
      sub = #t > 0 and table.concat(t, " · ") or ns.FrEn("Aucun métier lu : ouvre ta fenêtre de métier une fois", "No profession read yet: open your profession window once"),
      right = GREY .. ns.FrEn("Artisans", "Crafters") .. " ›|r", onClick = function() ns:ShowHub("g:artisans") end }
    list[#list + 1] = { rawTitle = true, title = ns.FrEn("Ton équipement", "Your gear"), quality = 1, icon = "Interface\\Icons\\INV_Chest_Chain_05",
      sub = (rec.ilvl and ns.Dec(string.format(ns.FrEn("Niveau d'objet %.1f", "Item level %.1f"), rec.ilvl)) or ns.FrEn("Niveau d'objet pas encore lu", "Item level not read yet"))
        .. (tonumber(rec.pct) and string.format(ns.FrEn(" · %d %% du meilleur en PvE pour ta spé principale", " · %d%% of the PvE best for your main spec"), math.floor(rec.pct + 0.5)) or ""),
      right = GREY .. ns.FrEn("Équipement", "Gear") .. " ›|r", onClick = function() ns:ShowHub("g:gear") end }
    list[#list + 1] = { rawTitle = true, title = ns.FrEn("Tes accès aux raids", "Your raid accesses"), quality = 1, icon = "Interface\\Icons\\INV_Misc_Key_03",
      sub = ns.FrEn("Clés et harmonisations, lues dans tes quêtes et tes sacs", "Keys and attunements, read from your quests and bags"),
      right = GREY .. ns.FrEn("Accès aux raids", "Raid accesses") .. " ›|r", onClick = function() ns:ShowHub("g:att") end }
    local week = rec.weeks and ns.WeekKey and rec.weeks[ns.WeekKey(0)]
    local slots = ns.isStr(week) and select(2, week:gsub("1", "")) or 0
    list[#list + 1] = { rawTitle = true, title = ns.FrEn("Tes disponibilités", "Your availability"), quality = 1, icon = "Interface\\Icons\\INV_Misc_PocketWatch_01",
      sub = slots > 0 and ns.N(slots, ns.FrEn("créneau indiqué cette semaine", "slot given this week"), ns.FrEn("créneaux indiqués cette semaine", "slots given this week"))
        or ns.FrEn("Rien d'indiqué cette semaine", "Nothing given this week"),
      right = GREY .. ns.FrEn("Disponibilités", "Availability") .. " ›|r", onClick = function() ns:ShowHub("g:avail") end }
    -- Le reste de ce qui part (24/12/2026 : rien ne le disait) : le JcJ et la position ont leur page
    local hk, rk = (ns.isStr(rec.pvp) and rec.pvp or ""):match("^(%d+)%.(%d+)$")
    hk, rk = tonumber(hk) or 0, tonumber(rk) or 0
    if hk > 0 or rk > 0 then
      list[#list + 1] = { rawTitle = true, title = ns.FrEn("Ton PvP", "Your PvP"), quality = 1, icon = "Interface\\Icons\\" .. ns.PVP_ICON,
        sub = (rk > 0 and (ns.FrEn("Rang ", "Rank ") .. rk .. " · ") or "") .. ns.N(hk, ns.FrEn("victoire honorable", "honorable kill"), ns.FrEn("victoires honorables", "honorable kills")),
        right = ns.PageOn and ns.PageOn("g:pvp") and GREY .. ns.FrEn("Classement PvP", "PvP ranking") .. " ›|r" or nil, onClick = ns.PageOn and ns.PageOn("g:pvp") and function() ns:ShowHub("g:pvp") end or nil }
    end
    list[#list + 1] = { rawTitle = true, title = ns.FrEn("Ta position sur la carte", "Your position on the map"), quality = 1, icon = "Interface\\Icons\\INV_Misc_Map_01",
      sub = ns.opts and ns.opts.mapShare == false and ns.FrEn("Coupée : la guilde voit seulement ta zone", "Off: the guild only sees your zone")
        or ns.FrEn("Partagée quand tu joues", "Shared while you play"),
      right = GREY .. ns.FrEn("Carte", "Map") .. " ›|r", onClick = function() ns:ShowHub("g:map") end }
    if ns._RecordShared() then
      list[#list + 1] = { rawTitle = true, title = GREY .. ns.FrEn("Aussi dans ta fiche", "Also in your sheet") .. "|r", quality = 1, icon = "Interface\\Icons\\INV_Misc_Note_01",
        sub = ns.FrEn("Raids de la semaine, records de donjon, hauts faits, apparence, familier, fabrications en recharge", "Raids of the week, dungeon records, achievements, look, pet, crafts on cooldown") }
    end
  end
  if onTab("me") then
    -- La fiche : ce que la guilde voit de toi, et ce qui manque
    local rows, nMine = {}, 0
    for _, r in pairs(ns:MyChars()) do if r.guild == g then nMine = nMine + 1 end end
    if not rec.ms then rows[1] = { icon = "Interface\\Icons\\Ability_Warrior_BattleShout", title = "Spé principale (MS)", sub = ns.FrEn("Sert au butin et aux raids", "Used for loot and raids"), right = ns.FrEn("à choisir", "to choose"), color = { 1, 0.82, 0.3 }, go = function() ns:SetMySpec("ms", nextOf(rec.ms, false)); ns:ShowHub("guild") end } end
    if not (rec.note and rec.note ~= "") then rows[#rows + 1] = { icon = "Interface\\Icons\\INV_Misc_Note_02", title = "Note pour la guilde", sub = ns.FrEn("Soixante caractères pour te présenter", "Sixty characters about you"), right = ns.FrEn("à écrire", "to write"), color = { 1, 0.82, 0.3 }, go = function() editPopup("WFO_GUILD_NOTE", "Ta note pour la guilde (60 caractères) :", function(t) ns:SetMyNote(t); ns:ShowHub("guild") end) end } end
    ns._Hero({ icon = ns.SpecIcon(rec) or classIcon(rec.class), over = ns._RecordShared() and ns.FrEn("Ce que ta guilde voit de toi", "What your guild sees of you") or ns.FrEn("Fiche pas partagée en ce moment", "Sheet not shared right now"), title = ns.ShortName(ns.GuildMe()), line = ns.RoleText(rec.role or "D"),
      stats = { { rec.ilvl and ns.Dec(string.format("%.1f", rec.ilvl)) or "—", ns.FrEn("niveau d'objet", "item level") }, { nMine, ns.FrEn("personnages dans la guilde", "characters in the guild"), nil, ns.FrEn("personnage dans la guilde", "character in the guild") }, { os and ns.FrEn("Oui", "Yes") or ns.FrEn("Non", "No"), ns.FrEn("spé secondaire", "secondary spec") } },
      head = ns.FrEn("À compléter", "To fill in"), rows = rows, none = ns.FrEn("Ta fiche est complète.", "Your profile is complete.") })
  end
  return list
end

local BAG_ICON = "Interface\\Icons\\INV_Misc_Bag_10_Blue"
local BANK_NOT_SEEN = "La banque de guilde n'est pas encore vue : ouvre-la une fois au banquier de guilde."

-- Dernière mise à jour du contenu : quand et par qui (copie reçue d'un membre, ou lue par toi)
local function bankSeen(c)
  local by = c.who and ns.ShortName(c.who) or (ns.isStr(c.by) and (ns.ShortName(c.by) .. " (toi)")) or "toi"
  return "Mis à jour le " .. ns.Date("%d/%m à %H:%M", c.t or 0) .. " par " .. by
end

-- Banque de guilde en quadrillage (HubBank.lua), avec ses messages et son journal
local GUILD_GRID
local function showBankGrid(c, q)
  GUILD_GRID = GUILD_GRID or {
    title = "Banque de guilde", tabKey = "gbTab",
    notSeen = "Rangement pas encore connu : il s'affiche dès qu'un membre ouvre la banque de guilde avec la dernière version de l'addon.",
    hidden = "Cet onglet n'est pas visible pour le membre qui a ouvert la banque.",
    missing = "Contenu de cet onglet pas encore reçu : il arrive à la prochaine ouverture de la banque.",
    onMore = function() hub.gbView = "log"; resetScroll(); ns:ShowHub("guild") end,
    refresh = function()
      local c2 = ns:GBank().contents["Banque de guilde"]
      if c2 then showBankGrid(c2, hub.query and ns.Fold(hub.query) or "") end
    end,
  }
  local b = ns:GBank()
  GUILD_GRID.log = b.log or {}
  GUILD_GRID.logEmpty = b.logT and "Aucun dépôt ni retrait dans le journal de la banque."
    or "Pas encore lus : ils arrivent à la prochaine ouverture de la banque de guilde (journal du jeu)."
  ns.ShowItemGrid(c, q, GUILD_GRID)
end

-- Copie sans rangement (envoyée par une version plus ancienne de l'addon) : objets rangés par catégorie
local function bankByCategory(b, q, list)
  local merged = {}
  for src, c in pairs(b.contents) do
    for id, n in pairs(c.items or {}) do
      local m = merged[id] or { n = 0, where = {} }
      m.n = m.n + n; m.where[#m.where + 1] = src
      merged[id] = m
    end
    list[#list + 1] = { title = src, quality = 1, icon = "Interface\\Icons\\INV_Misc_Bag_10_Blue",
      sub = bankSeen(c)
        , tip = "Mise à jour à chaque ouverture de la banque par un membre qui a l'addon.", right = ns.MoneyText(c.money or 0) }
  end
  local ids = {}
  for id, m in pairs(merged) do
    local name = itemName(id) or ""
    if q == "" or ns.Fold(name):find(q, 1, true) then ids[#ids + 1] = { id = id, m = m, name = name } end
  end
  -- Rangé par catégorie, comme on cherche dans une banque : consommables, composants, recettes, équipement, divers ;
  -- dans chaque catégorie par ordre alphabétique. Sous-ligne : le type précis (Potion, Tissu, Plaques…).
  local CATS = {
    { key = "cons", label = "Consommables", classes = { [0] = true } },
    { key = "mat", label = "Composants d'artisanat", classes = { [7] = true, [5] = true, [3] = true } },
    { key = "rec", label = "Recettes et patrons", classes = { [9] = true } },
    { key = "gear", label = "Équipement", classes = { [2] = true, [4] = true } },
    { key = "quest", label = "Objets de quête", classes = { [12] = true } },
    { key = "misc", label = "Divers", classes = {} },
  }
  local GetInstant = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
  local byCat = {}
  for _, x in ipairs(ids) do
    local okI, _, _, isub, _, _, classID = false, nil, nil, nil, nil, nil, nil
    if GetInstant then okI, _, _, isub, _, _, classID = pcall(GetInstant, x.id) end
    local cat = "misc"
    if okI then for _, c in ipairs(CATS) do if c.classes[classID] then cat = c.key end end end
    x.subType = okI and ns.isStr(isub) and isub ~= "" and isub or nil
    byCat[cat] = byCat[cat] or {}
    table.insert(byCat[cat], x)
  end
  for _, c in ipairs(CATS) do
    local l = byCat[c.key]
    if l and #l > 0 then
      table.sort(l, function(a, d)
        if (a.name ~= "") ~= (d.name ~= "") then return a.name ~= "" end
        if a.name ~= d.name then return a.name < d.name end
        return a.id < d.id
      end)
      list[#list + 1] = { header = c.label, count = #l }
      for _, x in ipairs(l) do
        -- Provenance seulement si elle apprend quelque chose (pas « Banque de guilde » sur chaque ligne)
        local w = x.m.where or {}
        local only = #w == 1 and w[1] == "Banque de guilde"
        local where = (not only and #w > 0) and table.concat(w, ", ") or nil
        list[#list + 1] = { id = x.id, sub = (x.subType and where) and (x.subType .. " · " .. where) or x.subType or where, right = "×" .. x.m.n }
      end
    end
  end
  return list, BANK_NOT_SEEN
end

-- Banque de guilde : contenu (liste dans l'ordre des cases, ou quadrillage comme dans le jeu) et historique, en deux
-- parties : dépôts et retraits
-- Vue de la banque : quadrillage par défaut, ou la dernière disposition choisie (gardée d'une session à l'autre)
-- Rangement des cases inconnu (banque lue par une ancienne version de l'addon) : pas de quadrillage possible,
-- la liste est montrée à la place
local function bankHasLayout()
  local c = ns:GBank().contents["Banque de guilde"]
  return c and c.layout and #c.layout > 0 and true or false
end
local function bankView()
  local v = hub.gbView
  if v == "members" then v = "log" end -- (ancienne vue « Par membre », retirée)
  if v ~= "log" and v ~= "grid" and v ~= "list" then v = (ns.db and ns.db.gbLayout == "list") and "list" or "grid" end
  if v == "grid" and not bankHasLayout() then v = "list" end
  return v
end
ns._BankView = bankView

-- Journal : dépôts d'un côté ; retraits (objets, or, réparations, achats d'onglet) de l'autre ; les déplacements
-- d'un onglet à l'autre ne sont ni l'un ni l'autre
local function logPart(e)
  if e.kind == "deposit" or e.kind == "depositSummary" then return "dep" end
  if e.kind == "move" then return nil end
  return "wd"
end
local function bankPart() return hub.gbPart == "wd" and "wd" or "dep" end
local function logCounts(b)
  local n = { dep = 0, wd = 0 }
  for _, e in ipairs(b.log or {}) do local k = logPart(e); if k then n[k] = n[k] + 1 end end
  return n
end
-- Quand le journal a été lu, combien d'opérations de cette partie sont gardées, depuis quand
local function logInfoRow(b, part, n)
  local first
  for _, e in ipairs(b.log) do if logPart(e) == part then first = e.t; break end end
  local word = part == "wd" and "retrait" or "dépôt"
  return { title = "Journal de la banque", quality = 1, icon = "Interface\\Icons\\INV_Misc_Book_09",
    sub = (b.logT and ("Lu le " .. ns.Date("%d/%m à %H:%M", b.logT)) or "Lu à l'ouverture de la banque")
      .. " · " .. n .. " " .. word .. (n > 1 and "s" or "") .. (first and (" depuis le " .. ns.Date("%d/%m", first)) or ""),
    tip = { "Journal de la banque de guilde", "Lu à chaque ouverture de la banque de guilde. Le jeu ne garde que les 25 dernières opérations de chaque onglet : l'addon les conserve toutes." } }
end
local function logEmptyText(b, part)
  if not b.logT then
    return "Journal pas encore lu : ouvre la banque de guilde chez le banquier, l'addon lit son journal et le garde (le jeu ne conserve que les 25 dernières opérations de chaque onglet)."
  end
  return (part == "wd" and "Aucun retrait" or "Aucun dépôt") .. " dans le journal de la banque (lu le " .. ns.Date("%d/%m à %H:%M", b.logT) .. ")."
end

-- Sous-titre : pour le contenu, l'heure de la dernière mise à jour et qui l'a faite, toujours ; pour l'historique,
-- la partie montrée
local function bankSub()
  if bankView() == "log" then
    return bankPart() == "wd"
      and "Retraits (objets, or, réparations), du plus récent au plus ancien. Lus dans le journal du jeu à chaque ouverture de la banque."
      or "Dépôts (objets et or), du plus récent au plus ancien. Lus dans le journal du jeu à chaque ouverture de la banque."
  end
  local c = ns:GBank().contents["Banque de guilde"]
  if not c then return "Contenu de la banque de guilde. Tes sacs et ta banque personnelle restent privés." end
  return bankSeen(c) .. ". " .. (bankView() == "grid" and "Maj + clic sur un objet : lien." or "À chaque ouverture de la banque par un membre avec l'addon.")
end

GUILD_TABS.bank = function()
  local b = ns:GBank()
  local list = {}
  local q = hub.query and ns.Fold(hub.query) or ""
  local view = bankView()
  local c = b.contents["Banque de guilde"]
  if view == "grid" then
    if not c then return list, BANK_NOT_SEEN end
    showBankGrid(c, q)
    return nil, "BOARD"
  elseif view == "list" then
    if not (c and c.layout and #c.layout > 0) then
      if c then
        list[#list + 1] = { title = "Quadrillage pas encore disponible", quality = 0, icon = BAG_ICON,
          sub = "Il s'affiche dès qu'un membre ouvre la banque de guilde avec la dernière version de l'addon." }
      end
      return bankByCategory(b, q, list)
    end
    list[#list + 1] = { title = "Banque de guilde", quality = 1, icon = BAG_ICON, sub = bankSeen(c),
      tip = "Mise à jour à chaque ouverture de la banque par un membre qui a l'addon.", right = ns.MoneyText(c.money or 0) }
    ns.BankTabRows(c.layout, q, list, "Onglet que le membre qui a ouvert la banque ne peut pas voir",
      "Pas encore reçu : il arrive à la prochaine ouverture de la banque")
    return list, BANK_NOT_SEEN
  end
  -- Historique : dépôts ou retraits, jour par jour, le plus récent en haut. Heure approchée : le jeu donne
  -- « il y a N heures ».
  local part = bankPart()
  local names = {}
  for i, L in ipairs(c and c.layout or {}) do names[i] = L.name end
  local function tabLabel(t) return t and (names[t] or ("Onglet " .. t)) or nil end
  local today, yest = ns.Date("%d/%m/%Y"), ns.Date("%d/%m/%Y", time() - 86400)
  local lastDay, shown = nil, 0
  local n = logCounts(b)[part]
  if n > 0 then list[#list + 1] = logInfoRow(b, part, n) end
  if onTab("bank") and #b.log > 0 then
    -- La fiche : les mouvements des sept derniers jours, et qui dépose ou retire le plus
    local dep, out, by, gold = 0, 0, {}, 0
    for _, e in ipairs(b.log) do
      if (e.t or 0) > time() - 7 * 86400 then
        local p = logPart(e)
        if p == "dep" then dep = dep + 1 else out = out + 1 end
        if p == part and e.who then by[e.who] = (by[e.who] or 0) + 1; if e.money then gold = gold + e.money end end
      end
    end
    local rows = {}
    for w, k in pairs(by) do rows[#rows + 1] = { _n = k, icon = BAG_ICON, title = ns.ShortName(w), right = tostring(k), sub = part == "dep" and ns.FrEn("Dépôts en sept jours", "Deposits in seven days") or ns.FrEn("Retraits en sept jours", "Withdrawals in seven days"), tip = "Clic : sa fiche", go = function() openSheet(w) end } end
    table.sort(rows, function(x, y) if x._n ~= y._n then return x._n > y._n end return x.title < y.title end)
    ns._Hero({ icon = BAG_ICON, over = ns.FrEn("La banque, ces sept derniers jours", "The bank, over the last seven days"), title = part == "dep" and ns.N(dep, ns.FrEn("dépôt", "deposit"), ns.FrEn("dépôts", "deposits")) or ns.N(out, ns.FrEn("retrait", "withdrawal"), ns.FrEn("retraits", "withdrawals")),
      line = c and bankSeen(c) or "", stats = { { part == "dep" and out or dep, part == "dep" and ns.FrEn("retraits", "withdrawals") or ns.FrEn("dépôts", "deposits") }, { #rows, ns.FrEn("membres concernés", "members involved"), nil, ns.FrEn("membre concerné", "member involved") }, { gold > 0 and ns.MoneyShort(gold) or "—", part == "dep" and ns.FrEn("or déposé", "gold deposited") or ns.FrEn("or retiré", "gold withdrawn") } },
      head = part == "dep" and ns.FrEn("Ceux qui déposent le plus", "Top depositors") or ns.FrEn("Ceux qui retirent le plus", "Top withdrawers"), rows = rows, none = ns.FrEn("Rien ces sept derniers jours.", "Nothing over the last seven days.") })
  end
  for i = #b.log, 1, -1 do
    local e = b.log[i]
    local mine = logPart(e) == part
    -- (nom de l'objet demandé au jeu seulement s'il sert : recherche, ou ligne sans objet)
    local what
    if mine and (q ~= "" or not e.item) then
      what = e.money and ns.MoneyText(e.money) or ((e.item and (itemName(e.item) or ("objet " .. e.item)) or "?") .. " ×" .. (e.qty or 1))
    end
    if mine and (q == "" or ns.Fold((e.who or "") .. " " .. what):find(q, 1, true)) then
      local day = ns.Date("%d/%m/%Y", e.t or 0)
      if day ~= lastDay then
        lastDay = day
        list[#list + 1] = { header = day == today and "Aujourd'hui" or day == yest and "Hier" or ns.Date("%d/%m/%Y", e.t or 0) }
      end
      local dep = part == "dep"
      local where = (not e.money and #names > 1) and tabLabel(e.tab) or nil
      -- Genre seulement s'il apprend quelque chose (réparation, achat d'onglet), pas « Dépôt » sur chaque ligne
      local kind = (e.kind ~= "deposit" and e.kind ~= "depositSummary" and e.kind ~= "withdraw") and ns.GBANK_KINDS[e.kind] or nil
      list[#list + 1] = { id = e.item, title = (not e.item) and what or nil, quality = 1,
        icon = e.money and "Interface\\Icons\\INV_Misc_Coin_01" or nil,
        sub = ns.ShortName(e.who or "?") .. (kind and (" · " .. kind) or "") .. (where and (" · " .. where) or ""),
        right = (dep and "+" or "-") .. (e.money and ns.MoneyText(e.money) or ("×" .. (e.qty or 1))),
        rightColor = dep and { 0.3, 1, 0.4 } or { 1, 0.45, 0.45 },
        right2 = ns.AroundHour(e.t) }
      shown = shown + 1
      if shown >= 300 then break end
    end
  end
  return list, logEmptyText(b, part)
end

-- « Trier par : iLvl ▾ » ; classe et spécialisation : la page rangée par groupes dépliants
local function sortTool(i, cur)
  local list = SORTS
  ns._ToolChoice(i, "Trier par", list, cur or "ilvl", function(v)
    if v == "classes" or v == "specs" then hub.gtab, hub.gFilter = v, false else hub.gtab, hub.gSort = "members", v end
    resetScroll(); ns:ShowHub("guild")
  end)
end
PAGE_FUNCS.guild = function()
  hub.gtab = hub.gtab or "overview"
  if hub.gtab == "avail" then hub.gtab, hub.gEvView = "events", "avail" end
  local g = ns.GuildKey()
  -- Titre : la page ouverte
  local _, title = ns._GuildEntry(ns._GuildPageKey())
  local ranks = hub.gtab == "speed" or hub.gtab == "pvp" -- (classements : aussi tous les joueurs, même sans guilde)
  hub.pageTitle:SetText((g or ranks) and title or "Guilde")
  clearToolbar()
  if not g and not ranks then
    hub.toolFirst = true -- (pas de choix « Voir » : rien à montrer sans guilde)
    hub.pageSub:SetText("")
    showText("Tu n'es pas dans une guilde.\n\nL'espace guilde partage automatiquement, entre les membres qui ont l'addon : personnages et rerolls, classes, spés, rôles, iLvl, métiers et recettes, accès (clés, harmonisations), disponibilités et inscriptions aux sorties.")
    return
  end
  local x = 0
  local tab = hub.gtab
  if tab == "overview" then
    -- (vue d'ensemble : pas de barre d'outils)
  elseif tab == "members" and hub.gMember then
    -- Fiche d'un membre : « ← Retour », puis son nom
    hub.toolFirst = true
    hub.pageTitle:SetText(ns.ShortName(hub.gMember))
    toolButton(x + 1, "← Retour", 90, function()
      hub.gMember = false
      if hub.gBack and hub.gBack ~= "members" then hub.gtab = hub.gBack end
      hub.gBack = nil
      resetScroll(); ns:ShowHub("guild") end)
  elseif tab == "members" then
    -- Portraits, liste ou aperçu 3D : le choix « Voir » (HX.VIEWS). Puis qui montrer (gardé), les rerolls sous leur
    -- joueur, et le tri
    local hide, first = ns.db and ns.db.gHideOffline and true or false, ns.db and ns.db.gOnlineFirst and true or false
    ns._ToolChoice(x + 1, "Montrer", { { "all", "Tous" }, { "first", "En ligne d'abord" }, { "online", "En ligne" } }, hide and "online" or first and "first" or "all", function(v)
      ns.db.gHideOffline, ns.db.gOnlineFirst = v == "online", v == "first"
      resetScroll(); ns:ShowHub("guild")
    end)
    local showAlts = ns.db and ns.db.gShowAlts and true or false
    -- (« En ligne » montre chaque personnage connecté, rerolls compris : la case n'y change rien)
    if not hide then ns._ToolCheck(x + 2, "Rerolls", showAlts, function() ns.db.gShowAlts = not ns.db.gShowAlts; ns:ShowHub("guild") end) end
    local n = hide and x + 1 or x + 2
    if hub.gFilter then
      n = n + 1
      toolButton(n, "× " .. filterLabel(hub.gFilter), 90, function() hub.gFilter = false; resetScroll(); ns:ShowHub("guild") end)
    end
    sortTool(n + 1, hub.gSort)
  elseif tab == "crafts" and not hub.gRecipes and hub.gCraftView == "who" then
    -- Un seul bouton pour tout déplier ou tout replier, selon ce qui est ouvert
    local ks, any = {}, false
    for _, p in ipairs(ns:GuildProfessions()) do ks[#ks + 1] = p.n; any = any or gOpen("prof:" .. p.n) end
    toolButton(x + 1, any and "Tout replier" or "Tout déplier", 100, function()
      if any then hub.gOpenT = {} else setAllOpen("prof:", ks, true) end
      ns:ShowHub("guild") end)
  elseif tab == "crafts" and not hub.gRecipes then
    -- (recettes, favoris, liste de courses : HubMetiers.lua)
  elseif tab == "crafts" and hub.gRecipes then
    hub.toolFirst = true
    toolButton(x + 1, "← Retour aux artisans", 150, function() hub.gRecipes = false; hub.query = nil; resetScroll(); ns:ShowHub("guild") end)
  elseif tab == "gear" then
    ns._ToolCheck(x + 1, "Niveau " .. ((GetMaxPlayerLevel and GetMaxPlayerLevel()) or 60) .. " seulement", not hub.gGearAll, function() hub.gGearAll = not hub.gGearAll; ns:ShowHub("guild") end)
  elseif tab == "events" then
    if hub.gEvView == "avail" then
      -- Semaine affichée : celle-ci et les 3 suivantes, entre deux flèches
      local off = hub.availWeek or 0
      local start = ns.WeekStart(off)
      if off > 0 then
        toolButton(x + 1, "Reprendre la semaine d'avant", 180, function() ns:CopyAvailWeek(ns.WeekKey(off), ns.WeekKey(off - 1)) end)
        x = x + 1
      end
      toolButton(x + 1, "‹", 30, function() hub.availWeek = math.max(0, off - 1); ns:ShowHub("guild") end):SetUsable(off > 0)
      toolButton(x + 2, ns.Date("%d/%m", start) .. " – " .. ns.Date("%d/%m", start + 6 * 86400), 110, function() hub.availWeek = 0; ns:ShowHub("guild") end, nil, "ghost")
      toolButton(x + 3, "›", 30, function() hub.availWeek = math.min(ns.AVAIL_WEEKS - 1, off + 1); ns:ShowHub("guild") end):SetUsable(off < ns.AVAIL_WEEKS - 1)
    elseif hub.gEvView == "plan" and ns._RaidPlan then ns._RaidPlan.tools(x) -- (SoireeRaid.lua)
    elseif hub.gEvView == "res" and ns._RaidRes then ns._RaidRes.tools(x) -- (Reservations.lua)
    elseif hub.gEvView == "report" and ns._RaidReport and ns._RaidReport.tools then ns._RaidReport.tools(x) -- (CompteRendu.lua)
    else
      if ns._RaidRes and ns._RaidRes.any() then
        x = x + 1
        toolButton(x, "Réserver du butin", 140, function() hub.gEvView = "res"; resetScroll(); ns:ShowHub("guild") end)
      end
      if ns._RaidPlan and ns._RaidPlan.any() then
        x = x + 1
        toolButton(x, "Préparer le raid", 130, function() hub.gEvView = "plan"; resetScroll(); ns:ShowHub("guild") end)
      end
      if ns:IsOfficer() then toolButton(x + 1, "+ Nouvelle sortie", 120, function()
        editPopup("WFO_GUILD_EVENT", "Nouvelle sortie : raid, jour, heure, note\nEx. : MC samedi 21h Sur Discord · BWL 19/12 20h30", function(t) ns:GuildCreateEvent(t) end)
      end) end
    end
  elseif tab == "classes" or tab == "specs" then
    ns._ToolCheck(x + 1, "Niveau " .. ((GetMaxPlayerLevel and GetMaxPlayerLevel()) or 60) .. " seulement", not hub.gAllLevels,
      function() hub.gAllLevels = not hub.gAllLevels; ns:ShowHub("guild") end)
    -- Un seul bouton pour tout déplier ou tout replier, selon ce qui est ouvert
    local any = hub.gSpecAll and true or false
    for k, v in pairs(hub.gOpenT or {}) do if v and (k:find("^class:") or k:find("^spec:")) then any = true end end
    toolButton(x + 2, any and "Tout replier" or "Tout déplier", 100, function()
      if any then hub.gOpenT, hub.gSpecAll = {}, false
      elseif tab == "specs" then hub.gSpecAll = true
      else
        hub.gOpenT = hub.gOpenT or {}
        for _, c in ipairs(CLASS_ORDER) do hub.gOpenT["class:" .. c] = true end
        hub.gOpenT["class:?"] = true
      end
      ns:ShowHub("guild") end)
    local n = 2
    if tab == "classes" then
      n = 3
      ns._ToolChoice(x + 3, "Rôle", { { false, "Tous", "tous" }, { "T", "Tank" }, { "H", "Soigneur" }, { "D", "DPS" } }, hub.gRole or false, function(v)
        hub.gRole = v
        if v then hub.gOpenT = hub.gOpenT or {}; for _, c in ipairs(CLASS_ORDER) do hub.gOpenT["class:" .. c] = true end end
        ns:ShowHub("guild")
      end)
    end
    sortTool(x + n + 1, tab)
  elseif tab == "bank" then
    -- Contenu : « Quadrillage » (comme la fenêtre du jeu, par défaut) ou « Liste », choix retenu, puis l'accès aux
    -- dépôts et retraits ; historique : « ← Banque », puis « Dépôts » ou « Retraits »
    local cur = bankView()
    local content = cur == "grid" or cur == "list"
    if content then
      local canGrid = bankHasLayout()
      toolButton(x + 3, "Dépôts et retraits", 130, function() hub.gbView = "log"; resetScroll(); ns:ShowHub("guild") end)
      for i, v in ipairs({ { "grid", "Quadrillage" }, { "list", "Liste" } }) do
        local bt = toolButton(x + i, v[2], 90, function()
          hub.gbView = v[1]
          if ns.db then ns.db.gbLayout = (v[1] == "list") and "list" or nil end
          resetScroll(); ns:ShowHub("guild") end, cur == v[1], "seg")
        if v[1] == "grid" and not canGrid then bt:SetUsable(false) end
      end
    else
      local n, part = logCounts(ns:GBank()), bankPart()
      hub.toolFirst = true
      toolButton(x + 1, "← Banque", 90, function() hub.gbView = "content"; resetScroll(); ns:ShowHub("guild") end)
      x = x + 1
      for i, v in ipairs({ { "dep", "Dépôts" }, { "wd", "Retraits" } }) do
        toolButton(x + i, v[2] .. " (" .. n[v[1]] .. ")", 100, function()
          hub.gbPart = v[1]
          resetScroll(); ns:ShowHub("guild") end, part == v[1], "seg")
      end
    end
  elseif tab == "showcase" then
    local who, _, _, bare = showcaseWho()
    showN, bareN = #who, #bare
    local pages = math.max(1, #showPages(showAll(who, bare))) -- (une seule jusqu'à 40 connectés)
    if pages > 1 then
      local pg = math.min(hub.gShowPage or 1, pages)
      toolButton(x + 1, "‹", 30, function() hub.gShowPage = math.max(1, pg - 1); ns:ShowHub("guild") end):SetUsable(pg > 1)
      toolButton(x + 2, string.format("Page %d / %d", pg, pages), 84, function() end, nil, "ghost")
      toolButton(x + 3, "›", 30, function() hub.gShowPage = math.min(pages, pg + 1); ns:ShowHub("guild") end):SetUsable(pg < pages)
    end
  elseif ranks and ns.RankTools then
    ns.RankTools(x + 1)
  elseif tab == "me" then
    -- (rôle : plus de choix à la main, il suit la spé principale)
  end
  if tab == "crafts" and not hub.gRecipes and hub.gCraftView ~= "who" then
    -- Recettes, favoris, liste de courses (HubMetiers.lua)
    return ns:ShowCraftBook(hub.gCraftView == "shop" and "list" or (hub.gCraftView == "fav" and "fav" or "book"))
  elseif tab == "me" then
    hub.pageSub:SetText(not ns._RecordShared() and ns.FrEn("Ta fiche n'est pas partagée en ce moment (Réglages › « Ta fiche »). La guilde ne voit pas ce qui suit.",
      "Your sheet isn't shared right now (Settings › “Your sheet”). The guild doesn't see what follows.") or "Ta fiche partagée avec la guilde. Ton rôle suit ta spé principale (MS). Ton personnage principal est choisi seul : le premier arrivé au niveau 60.")
  else
    hub.pageSub:SetText(({ members = "Un membre par ligne, sous le personnage joué. Point vert : en ligne. Logo de l'addon : membre qui l'a. Clic : sa fiche.",
      events = hub.gEvView == "avail" and "Clique sur les cases pour indiquer quand tu es disponible. Les chiffres : membres disponibles et rôles."
        or hub.gEvView == "plan" and "Clic sur un membre : l'inviter. Clic droit : sa fiche. Les groupes suivent les rôles."
        or hub.gEvView == "res" and "Clique sur un objet pour le réserver. Quand il tombera, ton nom s'affichera chez ceux qui ont FORGEVER. Tout se ferme à l'heure du raid."
        or "Clic sur une sortie pour t'inscrire : Présent → Peut-être → Absent. Survol : qui vient.",
      specs = "Spécialisation de combat de chaque personnage (fiches de l'addon). Clic sur une spécialisation : ses personnages, en ligne d'abord.",
      crafts = hub.gRecipes and "Recettes connues. Tape un nom dans la recherche en haut pour filtrer."
        or "Clic sur un métier : ses artisans ; sur un artisan : ses recettes. Clic droit sur un artisan : sa fiche.",
      gear = "Niveau d'objet, avancement vers le meilleur et pièces à enchanter. Clic : son équipement.",
      att = "Clés et harmonisations. Clic : qui l'a, qui y travaille · clic droit : corriger ton statut.",
      pvp = "Chaque point de rang te fait avancer. Les trophées de la semaine se rejouent à chaque remise à zéro.",
      ach = "Tes hauts faits de FORGEVER et le classement de leurs points : ta guilde, puis tous ceux qui ont l'addon et que tu as croisés en groupe.",
      speed = "Meilleur temps de chacun, donjon par donjon, compté comme tu l'as choisi (Réglages › « Le temps part »). Survol : tout le classement.",
      classes = hub.gRole and "Membres ayant choisi ce rôle dans « Ma fiche ». Clic sur une classe : ses personnages."
        or "Personnages par classe. Clic sur une classe : ses personnages, en ligne d'abord.",
      showcase = showN > 0 and (showN .. (showN > 1 and " connectés avec l'addon" or " connecté avec l'addon")
        .. (bareN > 0 and (", " .. bareN .. " sans l'addon") or "")
        .. ". Près de toi, leur vrai visage ; sinon seulement leur tenue. Clic : sa fiche.") or "Les membres connectés avec l'addon, en 3D.",
      bank = bankSub() })[tab] or "")
  end
  if not GUILD_TABS[tab] then hub.gtab, tab = "overview", "overview" end
  local fn = (tab == "events" and hub.gEvView == "avail") and GUILD_TABS.avail or GUILD_TABS[tab]
  if tab == "events" and hub.gEvView == "plan" and ns._RaidPlan then fn = ns._RaidPlan.list
  elseif tab == "events" and hub.gEvView == "res" and ns._RaidRes then fn = ns._RaidRes.list
  elseif tab == "events" and hub.gEvView == "report" and ns._RaidReport and ns._RaidReport.list then fn = ns._RaidReport.list end
  local list, empty = fn()
  if empty ~= "BOARD" then showRows(list or {}, empty) end
end

-- (tests : liste d'un onglet de la guilde, sans l'afficher)
ns._GuildTabList = function(k) return (GUILD_TABS[k])() end
end)
