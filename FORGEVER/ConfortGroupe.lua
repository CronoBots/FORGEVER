local ADDON, ns = ...

-- Confort : recherche de groupe triée et filtrée, dans la fenêtre du jeu (onglet « Parcourir »).
-- Une rangée de filtres (rôle, classe, niveau, donjons qui t'améliorent) et notre liste, posées PAR-DESSUS celle du jeu :
--   * rien n'est écrit dans la liste, les choix ni les boutons de Blizzard ; on lit seulement ses résultats ;
--   * aucune recherche, aucune invitation, aucun message ne part sans un clic ; le message préparé attend ta touche Entrée ;
--   * un clic rend la liste du jeu.
-- Source des fonctions : interface du client Forever (Blizzard_GroupFinder_VanillaStyle/Blizzard_LFGVanilla_Browse.lua).

ns.ConfortDefine("donjons", "Recherche de groupe", {
  { key = "groupFinder", label = "Recherche de groupe filtrée", desc = "Dans la fenêtre du jeu : filtre par rôle, classe et niveau. Ta guilde et tes amis d'abord, les donjons qui t'améliorent signalés.", def = false,
    tip = "Un bouton en haut de la liste rend celle du jeu." },
}, 40)

-- Annonce → instance de FORGEVER. Source : table GroupFinderActivity du client Forever (wago.tools, produit wowf), 11/12/2026.
local ACT = { [796] = 718, [797] = 2057, [798] = 2437, [799] = 1581, [800] = 209, [801] = 719, [802] = 717, [803] = 721, [804] = 491, [805] = 9007961,
  [806] = 722, [807] = 1337, [808] = 1176, [809] = 2100, [810] = 1477, [811] = 1584, [812] = 9015831, [813] = 9025571, [814] = 9025572, [815] = 9025573,
  [816] = 9020171, [827] = 9007963, [828] = 9007964, [829] = 9007962, [836] = 1977, [837] = 9015832, [838] = 2159, [839] = 2717, [840] = 2677, [841] = 3456,
  [842] = 3429, [843] = 3428, [1603] = 9020172, [1612] = 2159, [1613] = 2717, [1614] = 3428, [1615] = 3429, [1981] = 16732, [1982] = 16611, [1983] = 16544,
  [1984] = 16919, [1978] = 16667, [1979] = 16554, [1980] = 16620, [1985] = 16550, [1986] = 16842 }
ns._GroupActivities = ACT -- (tests)

local MEDIA = "Interface\\AddOns\\" .. ADDON .. "\\Media\\"
local WHITE = "Interface\\Buttons\\WHITE8x8"
local ROLES = { { "T", "TANK", "tank", "groupfinder-icon-role-large-tank", "Tanks", "les joueurs qui tankent, les groupes qui cherchent un tank" },
  { "H", "HEALER", "healer", "groupfinder-icon-role-large-heal", "Soigneurs", "les joueurs qui soignent, les groupes qui cherchent un soigneur" },
  { "D", "DAMAGER", "dps", "groupfinder-icon-role-large-dps", "DPS", "les joueurs DPS, les groupes qui en cherchent un" } }
local ROW, HEAD, NEAR = 42, 22, 5
local view -- { bar, list, rows… }, construit à la première ouverture
local pick, filter = nil, { role = {}, class = {} }
ns._GroupFilter = filter -- (tests)

local function num(v) return ns.isNum(v) and v or nil end
local function str(v) return ns.isStr(v) and v ~= "" and v or nil end
local function ask(f, ...)
  if type(f) ~= "function" then return nil end
  local ok, a, b, c = pcall(f, ...)
  if ok then return a, b, c end
end
local function browse() return rawget(_G, "LFGBrowseFrame") end
local function on() return ns:ConfortOn("groupFinder") and not (ns.db and ns.db.groupGameList) end
local function classColor(c)
  local k = RAID_CLASS_COLORS and RAID_CLASS_COLORS[c or ""]
  if k then return k.r, k.g, k.b end
  return 1, 0.82, 0
end
local function className(c) return (LOCALIZED_CLASS_NAMES_MALE or {})[c or ""] or c or "?" end

---------------------------------------------------------------------------
-- Ce que disent les annonces
---------------------------------------------------------------------------
-- Améliorations par instance, calculées une seule fois par version de ton équipement
local function upsOf(zid)
  for _, i in ipairs(ns:InstanceList()) do if i.zid == zid then return i.ups, i.best end end
  return 0, 0
end
local function read(id)
  local info = ask(C_LFGList.GetSearchResultInfo, id)
  if type(info) ~= "table" then return nil end
  local leader, n = str(info.leaderName), num(info.numMembers)
  if not (leader and n) then return nil, true end -- (caché par le jeu en ce moment : sa liste reste affichée ; à voir avant tout le reste)
  if info.isDelisted then return nil end
  local e = { id = id, leader = leader, n = n, solo = n <= 1, self = info.hasSelf and true or false, comment = str(info.comment), age = num(info.age) or 0,
    guild = (num(info.numGuildMates) or 0) > 0, friend = (num(info.numCharFriends) or 0) + (num(info.numBNetFriends) or 0) > 0, beginner = info.newPlayerFriendly and true or false,
    role = {}, want = {}, acts = {}, ups = 0, size = 5, members = {} }
  for i = 1, math.min(n, 40) do
    local m = ask(C_LFGList.GetSearchResultPlayerInfo, id, i)
    if type(m) == "table" then
      local r = type(m.lfgRoles) == "table" and m.lfgRoles or {}
      local who = { name = str(m.name), level = num(m.level), class = str(m.classFilename), as = str(m.assignedRole), lead = m.isLeader and true or false, roles = { T = r.tank, H = r.healer, D = r.dps } }
      e.members[#e.members + 1] = who
      if who.lead or i == 1 then e.class, e.level = who.class, who.level; if e.solo then for k, v in pairs(who.roles) do e.role[k] = v and true or nil end end end
    end
  end
  local counts = ask(C_LFGList.GetSearchResultMemberCounts, id)
  if type(counts) == "table" and not e.solo then
    for _, r in ipairs(ROLES) do e.want[r[1]] = math.max(0, num(counts[r[2] .. "_REMAINING"]) or 0) end
  end
  for _, a in ipairs(type(info.activityIDs) == "table" and info.activityIDs or {}) do
    local t = ask(C_LFGList.GetActivityInfoTable, a)
    if type(t) == "table" then
      local ups = ACT[a] and upsOf(ACT[a]) or 0
      e.size = math.max(e.size, num(t.maxNumPlayers) or 5)
      e.acts[#e.acts + 1] = { id = a, name = str(t.shortName) or str(t.fullName) or "?", ups = ups, lo = num(t.minLevel) or 0, hi = num(t.maxLevelSuggestion) or 0 }
      e.ups = math.max(e.ups, ups)
    end
  end
  table.sort(e.acts, function(x, y) if x.ups ~= y.ups then return x.ups > y.ups end if x.lo ~= y.lo then return x.lo > y.lo end return x.id < y.id end)
  return e
end
local function any(t) return next(t) ~= nil end
local function filtered() return any(filter.role) or any(filter.class) or filter.level or filter.ups end
local function keep(e)
  if e.self then return true end
  if any(filter.role) then
    local ok = false
    for r in pairs(filter.role) do if e.solo and e.role[r] or not e.solo and (e.want[r] or 0) > 0 then ok = true end end
    if not ok then return false end
  end
  if any(filter.class) and not (e.solo and filter.class[e.class or ""]) then return false end
  if filter.level and math.abs((e.level or 0) - (num(ask(UnitLevel, "player")) or 0)) > NEAR then return false end
  return not filter.ups or e.ups > 0
end
-- Ton rôle : celui que tu as coché dans la recherche de groupe du jeu, sinon celui de ta spécialisation
local function myRoles()
  local r = ask(C_LFGListRoles and C_LFGListRoles.GetRoles)
  if type(r) == "table" and (r.tank or r.healer or r.dps) then return { T = r.tank or nil, H = r.healer or nil, D = r.dps or nil } end
  return { D = true }
end
-- Annonces à montrer : { { title, n } | annonce, … }, gardées, en tout ; nil : laisser la liste du jeu
local function results()
  if not C_LFGList then return nil end
  local f = browse()
  local ids = f and f.results -- (déjà dans l'ordre du jeu)
  if type(ids) ~= "table" or #ids == 0 then ids = select(2, ask(C_LFGList.GetFilteredSearchResults)) end
  if type(ids) ~= "table" or #ids == 0 then return nil end
  local groups, solos, all, kept, mine = {}, {}, 0, 0, myRoles()
  for order, id in ipairs(ids) do
    local e, hidden = read(id)
    if hidden then return nil end
    if e then
      all = all + 1
      if keep(e) then
        kept = kept + 1
        e.order = order
        for r in pairs(mine) do if (e.want[r] or 0) > 0 then e.fits = true end end
        table.insert(e.solo and solos or groups, e)
      end
    end
  end
  if all == 0 then return nil end
  local function rank(a, b)
    if a.self ~= b.self then return a.self end
    if a.guild ~= b.guild then return a.guild end
    if a.friend ~= b.friend then return a.friend end
    if (a.fits or false) ~= (b.fits or false) then return a.fits or false end
    if (a.ups > 0) ~= (b.ups > 0) then return a.ups > 0 end
    return a.order < b.order -- (puis l'ordre du jeu : places, taille, ancienneté)
  end
  table.sort(groups, rank); table.sort(solos, rank)
  local out = {}
  local function section(title, list)
    if #list == 0 then return end
    out[#out + 1] = { title = title, n = #list }
    for _, e in ipairs(list) do out[#out + 1] = e end
  end
  local grouped = IsInGroup and IsInGroup()
  if grouped then section("Joueurs", solos); section("Groupes", groups) else section("Groupes", groups); section("Joueurs", solos) end
  return out, kept, all
end
ns._GroupResults = results -- (tests)

---------------------------------------------------------------------------
-- Écrire, inviter, demander à venir : un clic, une action
---------------------------------------------------------------------------
local function write(e)
  local act = e.acts[1] and e.acts[1].name or nil
  local what
  if e.solo then
    what = act and ns.FrEn("Salut ! On monte un groupe pour " .. act .. ", ça te dit ?", "Hi! We're putting a group together for " .. act .. ", want to join?") or ns.FrEn("Salut ! Ça te dit de grouper ?", "Hi! Want to group up?")
  else
    local r, mine = { T = { "tank", "tank" }, H = { "soigneur", "healer" }, D = { "DPS", "DPS" } }, myRoles()
    local as = mine.T and (e.want.T or 0) > 0 and r.T or mine.H and (e.want.H or 0) > 0 and r.H or mine.D and r.D or mine.T and r.T or r.H
    local lv = num(ask(UnitLevel, "player")) or 1
    what = ns.FrEn("Salut ! " .. as[1] .. " niveau " .. lv .. (act and " pour " .. act or "") .. ", il reste une place ?", "Hi! Level " .. lv .. " " .. as[2] .. (act and " for " .. act or "") .. ", any room left?")
  end
  ns.WhisperReady(e.leader, what)
end
local function canInvite()
  return not (IsInGroup and IsInGroup()) or ask(UnitIsGroupLeader, "player") or ask(UnitIsGroupAssistant, "player") or false
end
local function join(e)
  local P = C_PartyInfo or {}
  if e.solo then if canInvite() then ask(P.InviteUnit, e.leader); ns.Notice(ns.FrEn("Invitation envoyée à " .. e.leader .. ".", "Invitation sent to " .. e.leader .. "."), true) end
  else ask(P.RequestInviteFromUnit, e.leader); ns.Notice(ns.FrEn("Demande envoyée à " .. e.leader .. ".", "Request sent to " .. e.leader .. "."), true) end
end

---------------------------------------------------------------------------
-- La fenêtre
---------------------------------------------------------------------------
local paint
local function later(s) C_Timer.After(s or 0.1, function() paint() end) end
local function tipText(owner, title, text)
  GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
  ns.TrAdd(GameTooltip, title, 1, 0.82, 0)
  if text then ns.TrAdd(GameTooltip, text, 0.85, 0.85, 0.9, true) end
  GameTooltip:Show()
end
-- Petite case de filtre : allumée quand elle est choisie, éteinte quand d'autres le sont
local function chip(x, w, tip, text, isOn, others, click)
  local b = CreateFrame("Button", nil, view.bar)
  b:SetSize(w or 22, 22); b:SetPoint("LEFT", x, 0)
  b.back = b:CreateTexture(nil, "BACKGROUND"); b.back:SetPoint("TOPLEFT", -1, 1); b.back:SetPoint("BOTTOMRIGHT", 1, -1); b.back:SetTexture(WHITE)
  b.tex = b:CreateTexture(nil, "ARTWORK"); b.tex:SetAllPoints()
  b:SetScript("OnClick", function() click(); pick = nil; view.scroll = 0; paint() end)
  b:SetScript("OnEnter", function(self) tipText(self, tip, text) end)
  b:SetScript("OnLeave", function() GameTooltip:Hide() end)
  function b:Draw()
    local lit, dim = isOn(), others()
    self.back:SetVertexColor(1, 0.82, 0, lit and 1 or 0)
    self.tex:SetDesaturated(not lit and dim); self:SetAlpha(lit and 1 or dim and 0.4 or 0.85)
  end
  view.chips[#view.chips + 1] = b
  return b
end
local function label(parent, size) local t = ns.GameText(parent, "regular", size); t:SetShadowOffset(1, -1); return t end
local function ageText(s)
  local m = math.floor(s / 60)
  return m < 1 and ns.FrEn("à l'instant", "just now") or m < 60 and ns.FrEn("depuis " .. m .. " min", m .. " min ago") or ns.FrEn("depuis " .. math.floor(m / 60) .. " h", math.floor(m / 60) .. " h ago")
end
local ROLE_NAME = { TANK = "T", HEALER = "H", DAMAGER = "D" }
local function rowTip(self)
  local e = self.e
  if not e then return end
  self.hl:Show()
  GameTooltip:SetOwner(self, "ANCHOR_RIGHT", 10, 0)
  local r, g, b = classColor(e.class)
  GameTooltip:AddLine(e.leader, r, g, b)
  if e.solo then GameTooltip:AddLine((e.level and ns.FrEn("Niveau ", "Level ") .. e.level .. " · " or "") .. className(e.class), 1, 1, 1) else GameTooltip:AddLine(e.n .. " / " .. e.size, 1, 1, 1) end
  if e.comment then GameTooltip:AddLine(e.comment, 0.8, 0.9, 1, true) end
  for i, a in ipairs(e.acts) do
    if i > 10 then GameTooltip:AddLine("+ " .. (#e.acts - 10), 0.6, 0.6, 0.65) break end
    local lv = a.hi > 0 and "  |cff9d9d9d" .. a.lo .. (a.hi ~= a.lo and "-" .. a.hi or "") .. "|r" or ""
    if a.ups > 0 then GameTooltip:AddDoubleLine(a.name .. lv, ns.N(a.ups, "amélioration pour toi", "améliorations pour toi"), 1, 1, 1, 1, 0.82, 0) else GameTooltip:AddLine(a.name .. lv, 1, 1, 1) end
  end
  if not e.solo then
    GameTooltip:AddLine(" ")
    for _, m in ipairs(e.members) do
      local cr, cg, cb = classColor(m.class)
      local role = ROLE_NAME[m.as or ""]
      GameTooltip:AddDoubleLine((m.level and m.level .. "  " or "") .. (m.name or className(m.class)), role and ns.RoleIcon(role, 14) or "", cr, cg, cb, 1, 1, 1)
    end
  end
  GameTooltip:AddLine(ns.FrEn("Annonce ", "Listed ") .. ageText(e.age), 0.6, 0.6, 0.65)
  if not e.self then ns.TrAdd(GameTooltip, "Double-clic : lui écrire", 1, 0.82, 0) end
  GameTooltip:Show()
end
local function makeRow(i)
  local r = CreateFrame("Button", nil, view.content)
  r:SetHeight(ROW)
  r.bg = r:CreateTexture(nil, "BACKGROUND"); r.bg:SetPoint("TOPLEFT", 0, -1); r.bg:SetPoint("BOTTOMRIGHT", 0, 1); r.bg:SetTexture(WHITE)
  r.hl = r:CreateTexture(nil, "BORDER"); r.hl:SetAllPoints(r.bg); r.hl:SetTexture(WHITE); r.hl:SetVertexColor(1, 0.82, 0, 0.1); r.hl:Hide()
  r.edge = r:CreateTexture(nil, "ARTWORK"); r.edge:SetTexture(WHITE); r.edge:SetWidth(2); r.edge:SetPoint("TOPLEFT", r.bg); r.edge:SetPoint("BOTTOMLEFT", r.bg)
  r.icon = r:CreateTexture(nil, "ARTWORK"); r.icon:SetSize(28, 28); r.icon:SetPoint("LEFT", 9, 0)
  r.side = label(r, 12); r.side:SetPoint("TOPRIGHT", -9, -7); r.side:SetJustifyH("RIGHT")
  r.low = label(r, 11); r.low:SetPoint("BOTTOMRIGHT", -9, 7); r.low:SetJustifyH("RIGHT")
  r.name = label(r, 13); r.name:SetPoint("TOPLEFT", r.icon, "TOPRIGHT", 8, 1); r.name:SetPoint("RIGHT", r.side, "LEFT", -6, 0)
  r.sub = label(r, 11); r.sub:SetPoint("BOTTOMLEFT", r.icon, "BOTTOMRIGHT", 8, 0); r.sub:SetPoint("RIGHT", r.low, "LEFT", -6, 0)
  r.head = label(r, 12); r.head:SetPoint("LEFT", 4, -2)
  r.e = false
  r:SetScript("OnEnter", rowTip)
  r:SetScript("OnLeave", function(self) self.hl:Hide(); GameTooltip:Hide() end)
  r:SetScript("OnClick", function(self)
    if not self.e or self.e.self then return end
    pick = pick ~= self.e.id and self.e.id or nil
    paint()
  end)
  r:SetScript("OnDoubleClick", function(self) if self.e and not self.e.self then pick = self.e.id; write(self.e); paint() end end)
  view.rows[i] = r
  return r
end
local function drawRow(r, e, y)
  r:ClearAllPoints(); r:SetPoint("TOPLEFT", 0, -y); r:SetPoint("RIGHT", view.content, "RIGHT", 0, 0)
  local head = e.title ~= nil
  r:SetHeight(head and HEAD or ROW); r:EnableMouse(not head)
  r.e = not head and e or false
  for _, k in ipairs({ "bg", "icon", "name", "sub", "side", "low", "edge" }) do r[k]:SetShown(not head) end
  r.head:SetShown(head); r.hl:Hide()
  if head then r.head:SetText(ns.Tr(e.title) .. "  |cff9d9d9d" .. e.n .. "|r"); r.head:SetTextColor(1, 0.82, 0); r:Show() return end
  local chosen = pick == e.id
  r.bg:SetVertexColor(chosen and 0.24 or 0, chosen and 0.19 or 0, chosen and 0.06 or 0, chosen and 0.85 or 0.45)
  local mark = e.guild and { 0.25, 1, 0.25 } or e.friend and { 0.3, 0.7, 1 } or e.ups > 0 and { 1, 0.82, 0 } or nil
  r.edge:SetShown(mark ~= nil); if mark then r.edge:SetVertexColor(mark[1], mark[2], mark[3]) end
  if not (e.class and ns.GameArt(r.icon, "groupfinder-icon-class-" .. e.class:lower())) then
    r.icon:SetTexture("Interface\\Icons\\INV_Misc_GroupLooking"); r.icon:Show()
  end
  local extra = e.solo and (e.level and "  |cffffffff" .. e.level .. "|r" or "") or "  |cffffffff" .. e.n .. "/" .. e.size .. "|r"
  if e.self then extra = extra .. "  |cff9d9d9d" .. ns.FrEn("ton annonce", "your listing") .. "|r" end
  ns.SetShownText(r.name, e.leader .. extra); r.name:SetTextColor(classColor(e.class))
  local acts = {}
  for i = 1, math.min(2, #e.acts) do acts[i] = e.acts[i].name end
  local text = table.concat(acts, ", ") .. (#e.acts > 2 and " +" .. (#e.acts - 2) or "")
  ns.SetShownText(r.sub, text ~= "" and text or e.comment or ""); r.sub:SetTextColor(0.75, 0.75, 0.8)
  local roles = ""
  for _, x in ipairs(ROLES) do
    if e.solo and e.role[x[1]] then roles = roles .. " " .. ns.RoleIcon(x[1], 16)
    elseif not e.solo and (e.want[x[1]] or 0) > 0 then roles = roles .. "  " .. e.want[x[1]] .. " " .. ns.RoleIcon(x[1], 16) end
  end
  if not e.solo and roles ~= "" then roles = "|cff9d9d9d" .. ns.FrEn("cherche", "needs") .. "|r" .. roles end
  ns.SetShownText(r.side, roles); r.side:SetTextColor(1, 1, 1)
  local low = e.ups > 0 and "|T" .. MEDIA .. "mark_star:12:12:0:0:32:32:0:32:0:32:255:209:0|t |cffffd100" .. ns.Tr(ns.N(e.ups, "amélioration", "améliorations")) .. "|r" or ""
  if e.guild or e.friend then low = (e.guild and "|cff40ff40" .. ns.FrEn("guilde", "guild") .. "|r" or "|cff4db3ff" .. ns.FrEn("ami", "friend") .. "|r") .. (low ~= "" and "  " .. low or "") end
  ns.SetShownText(r.low, low)
  r:Show()
end
local function button(parent, w)
  local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
  b:SetSize(w, 28)
  return b
end
local function able(b, yes) if yes then b:Enable() else b:Disable() end end
local function build()
  local f = browse()
  view = { rows = {}, chips = {}, scroll = 0 }
  local level = (f.ScrollBox and num(f.ScrollBox:GetFrameLevel()) or num(f:GetFrameLevel()) or 1) + 30
  -- Filtres, dans la bande libre sous les menus du jeu
  view.bar = CreateFrame("Frame", nil, f); view.bar:SetPoint("TOPLEFT", 12, -83); view.bar:SetPoint("TOPRIGHT", -12, -83); view.bar:SetHeight(24); view.bar:SetFrameLevel(level + 5)
  local x = 0
  local function noRole() return any(filter.role) end
  local function noClass() return any(filter.class) end
  for _, r in ipairs(ROLES) do
    local b = chip(x, 22, r[5], ns.FrEn("Montre ", "Shows ") .. ns.Tr(r[6]) .. ".", function() return filter.role[r[1]] end, noRole, function() filter.role[r[1]] = not filter.role[r[1]] or nil end)
    ns.GameArt(b.tex, r[4]); x = x + 25
  end
  x = x + 8
  for _, c in ipairs(CLASS_SORT_ORDER or {}) do
    if c ~= "DEATHKNIGHT" and c ~= "MONK" and c ~= "DEMONHUNTER" and c ~= "EVOKER" then
      local b = chip(x, 22, className(c), "Seulement les joueurs de cette classe. Plusieurs classes à la fois : clique sur chacune.", function() return filter.class[c] end, noClass, function() filter.class[c] = not filter.class[c] or nil end)
      ns.GameArt(b.tex, "groupfinder-icon-class-" .. c:lower()); x = x + 25
    end
  end
  x = x + 8
  local lv = chip(x, 30, "Proches de ton niveau", "À 5 niveaux près du tien.", function() return filter.level end, function() return false end, function() filter.level = not filter.level or nil end)
  lv.tex:SetTexture(WHITE); lv.tex:SetVertexColor(0.1, 0.1, 0.12, 0.95)
  lv.t = label(lv, 12); lv.t:SetPoint("CENTER"); lv.t:SetText("±5"); lv.t:SetTextColor(1, 1, 1); x = x + 33
  local up = chip(x, 22, "Donjons qui t'améliorent", "Seulement les annonces pour un donjon où tu peux encore gagner mieux que ce que tu portes.", function() return filter.ups end, function() return false end, function() filter.ups = not filter.ups or nil end)
  up.tex:SetTexture(WHITE); up.tex:SetVertexColor(0.1, 0.1, 0.12, 0.95)
  up.star = up:CreateTexture(nil, "OVERLAY"); up.star:SetSize(15, 15); up.star:SetPoint("CENTER"); up.star:SetTexture(MEDIA .. "mark_star"); up.star:SetVertexColor(1, 0.82, 0)
  -- À droite : rendre la liste du jeu, ou reprendre la nôtre
  view.swap = CreateFrame("Button", nil, f); view.swap:SetSize(22, 22); view.swap:SetPoint("RIGHT", view.bar, "RIGHT", 0, 0); view.swap:SetFrameLevel(level + 6)
  view.swap.tex = view.swap:CreateTexture(nil, "ARTWORK"); view.swap.tex:SetPoint("TOPLEFT", 2, -2); view.swap.tex:SetPoint("BOTTOMRIGHT", -2, 2); view.swap.tex:SetTexture(MEDIA .. "logo")
  view.swap:SetScript("OnClick", function() ns.db.groupGameList = not ns.db.groupGameList or nil; pick = nil; paint() end)
  view.swap:SetScript("OnEnter", function(self) tipText(self, ns.db.groupGameList and "Liste triée de FORGEVER" or "Liste du jeu", "Clic : passer de l'une à l'autre.") end)
  view.swap:SetScript("OnLeave", function() GameTooltip:Hide() end)
  -- Notre liste, par-dessus celle du jeu
  local l = CreateFrame("Frame", nil, f); view.list = l
  l:SetPoint("TOPLEFT", 5, -109); l:SetPoint("BOTTOMRIGHT", -5, 62); l:SetFrameLevel(level); l:EnableMouse(true)
  l.back = l:CreateTexture(nil, "BACKGROUND"); l.back:SetAllPoints(); l.back:SetTexture(WHITE); l.back:SetVertexColor(0.055, 0.05, 0.05, 1)
  l.art = l:CreateTexture(nil, "BORDER"); l.art:SetAllPoints(); ns.GameArt(l.art, "groupfinder-background")
  view.clip = CreateFrame("ScrollFrame", nil, l); view.clip:SetPoint("TOPLEFT", 3, -2); view.clip:SetPoint("BOTTOMRIGHT", -9, 2)
  view.content = CreateFrame("Frame", nil, view.clip); view.content:SetSize(430, 10); view.clip:SetScrollChild(view.content)
  view.thumb = l:CreateTexture(nil, "OVERLAY"); view.thumb:SetTexture(WHITE); view.thumb:SetVertexColor(1, 0.82, 0, 0.55); view.thumb:SetWidth(3)
  l:EnableMouseWheel(true)
  l:SetScript("OnMouseWheel", function(_, d) view.scroll = view.scroll - d * ROW * 2; paint(true) end)
  view.none = label(l, 13); view.none:SetPoint("TOP", 0, -50); view.none:SetWidth(330); view.none:SetJustifyH("CENTER"); view.none:SetWordWrap(true)
  view.all = button(l, 130); view.all:SetPoint("TOP", view.none, "BOTTOM", 0, -12); view.all:SetText(ns.Tr("Tout montrer"))
  view.all:SetScript("OnClick", function() ns.GroupFilterReset() end)
  -- Nos boutons, à la place de ceux du jeu (qui agissent sur sa liste à lui)
  view.foot = CreateFrame("Frame", nil, f); view.foot:SetPoint("BOTTOMLEFT", 5, 6); view.foot:SetPoint("BOTTOMRIGHT", -5, 6); view.foot:SetHeight(50); view.foot:SetFrameLevel(level + 4); view.foot:EnableMouse(true)
  view.foot.back = view.foot:CreateTexture(nil, "BACKGROUND"); view.foot.back:SetAllPoints(); view.foot.back:SetTexture(WHITE); view.foot.back:SetVertexColor(0.055, 0.05, 0.05, 1)
  view.say = button(view.foot, 130); view.say:SetPoint("LEFT", 14, 0); view.say:SetText(ns.Tr("Lui écrire"))
  view.go = button(view.foot, 160); view.go:SetPoint("RIGHT", -14, 0)
  view.count = label(view.foot, 11); view.count:SetPoint("LEFT", view.say, "RIGHT", 6, 0); view.count:SetPoint("RIGHT", view.go, "LEFT", -6, 0); view.count:SetJustifyH("CENTER"); view.count:SetTextColor(0.7, 0.7, 0.72)
  view.say:SetScript("OnClick", function() if view.chosen then write(view.chosen) end end)
  view.go:SetScript("OnClick", function() if view.chosen then join(view.chosen) end end)
  for _, k in ipairs({ "bar", "list", "foot" }) do view[k]:Hide() end -- (montrés une fois les annonces lues)
end
function ns.GroupFilterReset()
  filter.role, filter.class, filter.level, filter.ups = {}, {}, nil, nil
  if view then view.scroll = 0 end
  paint()
end

function paint(onlyScroll)
  local f = browse()
  if not (f and f:IsShown()) then return end
  if not ns:ConfortOn("groupFinder") then if view then for _, k in ipairs({ "bar", "list", "foot", "swap" }) do view[k]:Hide() end end return end
  if not view then build() end
  local list, kept, all
  if on() and not f.searching then
    if onlyScroll and view.data then list, kept, all = view.data, view.kept, view.total else list, kept, all = results() end
  end
  view.data, view.kept, view.total = list, kept, all
  view.swap:Show(); view.swap:SetAlpha(on() and 1 or 0.5); view.swap.tex:SetDesaturated(not on())
  view.bar:SetShown(on())
  view.list:SetShown(list ~= nil); view.foot:SetShown(list ~= nil)
  for _, c in ipairs(view.chips) do c:Draw() end
  if not list then return end
  local h = num(view.clip:GetHeight()) or 360
  local w = num(view.clip:GetWidth()); if w and w > 50 then view.content:SetWidth(w) end
  local full, y = 0, 0
  for _, e in ipairs(list) do full = full + (e.title and HEAD or ROW) end
  view.scroll = math.max(0, math.min(view.scroll, full - h))
  view.chosen = nil
  for i, e in ipairs(list) do
    local r = view.rows[i] or makeRow(i)
    drawRow(r, e, y); y = y + (e.title and HEAD or ROW)
    if e.id and e.id == pick then view.chosen = e end
  end
  for i = #list + 1, #view.rows do view.rows[i]:Hide(); view.rows[i].e = false end
  view.content:SetHeight(math.max(1, full)); view.clip:SetVerticalScroll(view.scroll)
  local long = full > h
  view.thumb:SetShown(long)
  if long then local th = math.max(24, h * h / full); view.thumb:SetHeight(th); view.thumb:ClearAllPoints(); view.thumb:SetPoint("TOPRIGHT", -3, -2 - (h - th) * view.scroll / (full - h)) end
  view.none:SetShown(kept == 0); view.all:SetShown(kept == 0)
  if kept == 0 then view.none:SetText(ns.FrEn("Aucune annonce ne correspond à tes filtres : " .. ns.N(all, "est cachée", "sont cachées") .. ".", "No listing matches your filters: " .. all .. " hidden.")); view.none:SetTextColor(0.85, 0.85, 0.88) end
  view.count:SetText(filtered() and kept > 0 and kept .. " / " .. all or "")
  local e = view.chosen
  able(view.say, e ~= nil)
  able(view.go, e ~= nil and (not e.solo or canInvite()) and (e.solo or not (IsInGroup and IsInGroup())))
  view.go:SetText(ns.Tr(e and not e.solo and "Demander à venir" or "Inviter"))
end
ns._GroupPaint, ns._GroupView = paint, function() return view end -- (tests)

---------------------------------------------------------------------------
-- Branchements : la fenêtre du jeu se charge à la première ouverture
---------------------------------------------------------------------------
local hooked = false
local function hook()
  local f = browse()
  if hooked or not f or type(f.UpdateResults) ~= "function" then return end
  hooked = true
  f:HookScript("OnShow", function() later(0) end)
  hooksecurefunc(f, "UpdateResults", function() if view then view.scroll = 0 end later(0) end)
end
ns.ConfortEvent("groupFinder", "ADDON_LOADED", function(_, name) if name == "Blizzard_GroupFinder_VanillaStyle" then hook(); later(0) end end)
local wait = false
ns.ConfortEvent("groupFinder", { "LFG_LIST_SEARCH_RESULT_UPDATED", "GROUP_ROSTER_UPDATE" }, function()
  local f = browse()
  if wait or not (f and f:IsShown()) then return end
  wait = true
  C_Timer.After(0.5, function() wait = false; paint() end)
end)
ns.ConfortWhen("groupFinder", function(active) if active then hook() end; paint() end)

-- Fiche d'un donjon, bouton « Groupe › Chercher un groupe » (relecture avant suppression de l'ancien journal des donjons,
-- 20/12/2026) : cherche ce donjon dans la recherche de groupe du jeu. Fenêtre déjà ouverte : tout de suite ; sinon dès que
-- le joueur l'ouvre (touche I). FORGEVER n'ouvre pas la fenêtre du jeu lui-même (son code écrirait au nom de l'addon et
-- pourrait bloquer ensuite une action protégée) ; rien n'est inscrit ni envoyé, créer une annonce reste au joueur.
function ns.GroupActivitiesOf(zid)
  local out = {}
  for act, z in pairs(ACT) do if z == zid then out[#out + 1] = act end end
  table.sort(out)
  return out
end
local pendingZid, pendingAt, showHooked
local PENDING_FOR = 60 -- (secondes : une demande plus vieille est oubliée, la fenêtre ouverte plus tard ne cherche rien)
local function searchNow(zid)
  if ns.Restricted() then return false end
  local acts = ns.GroupActivitiesOf(zid)
  local info = acts[1] and ask(C_LFGList.GetActivityInfoTable, acts[1])
  local cat = type(info) == "table" and info.categoryID
  if not (cat and C_LFGList.Search) then return false end
  -- (ordre du jeu : catégorie, deux filtres en nombres, langues, autre camp, filtre avancé, puis les activités voulues)
  return (pcall(C_LFGList.Search, cat, 0, 0, nil, false, nil, acts))
end
-- La recherche n'a pas pu partir : le joueur le sait, au lieu d'attendre des résultats
local function searchOrSay(zid)
  if searchNow(zid) then return true end
  ns.Notice(ns.FrEn("La recherche n'a pas pu partir : choisis le donjon dans la fenêtre du jeu.", "The search could not start: pick the dungeon in the game window."))
  return false
end
local function hookShow()
  local f = browse()
  if showHooked or not f then return end
  showHooked = true
  f:HookScript("OnShow", function()
    local z = pendingZid
    if z and pendingAt and GetTime() - pendingAt > PENDING_FOR then z = nil end
    pendingZid, pendingAt = nil, nil
    if z then C_Timer.After(0.2, function() searchOrSay(z) end) end
  end)
end
function ns.SearchGroupFor(zid)
  if ns.Restricted() then ns.Notice("Pas pendant un combat.") return false end
  if #ns.GroupActivitiesOf(zid) == 0 then return false end
  local f = browse()
  if f and f:IsShown() then return searchOrSay(zid) end
  pendingZid, pendingAt = zid, GetTime()
  hookShow()
  ns.Notice(string.format(ns.Tr("Ouvre la recherche de groupe du jeu (touche %s) : elle cherchera %s."),
    (GetBindingKey and GetBindingKey("TOGGLELFGPARENT")) or "I", ns.InstanceName(zid)))
  return true
end
local loader = CreateFrame("Frame")
loader:RegisterEvent("ADDON_LOADED")
loader:SetScript("OnEvent", function(_, _, name) if name == "Blizzard_GroupFinder_VanillaStyle" and pendingZid then hookShow() end end)
