-- FORGEVER — Guilde : la soirée de raid. Pour l'officier qui prépare une sortie : qui vient, qui est connecté, à qui il
-- manque l'accès, les groupes rangés par rôle. Un clic invite ceux qui ont dit oui ; un autre range le raid.
--   * C_PartyInfo.InviteUnit, ConvertToRaid, SetRaidSubgroup et SwapRaidSubgroup : les fonctions des fenêtres du jeu
--     (Blizzard_UnitPopup, Blizzard_RaidUI). Elles ne partent que d'un clic, jamais toutes seules ;
--   * un groupe ne compte que cinq joueurs : seul, on invite d'abord quatre membres ; dès que l'un d'eux accepte, un
--     nouveau clic passe le groupe en raid et invite tous les autres.
local _, ns = ...
ns.DeferModule("guild", function()
if not ns.HubEnv then return end
if setfenv then setfenv(1, ns.HubEnv) end

---------------------------------------------------------------------------
-- Quel raid ? Le texte de la sortie est libre (« MC », « Onyxia », « AQ40 »…)
---------------------------------------------------------------------------
-- { numéro de carte (ns.RAIDS), accès demandé (ns.ATTUNEMENTS), mots qui le désignent }
local NAMES = {
  { 409, "mc", "mc", "coeur du magma", "molten core", "magma" },
  { 469, "bwl", "bwl", "aile noire", "blackwing" },
  { 249, "ony", "ony", "onyxia" },
  { 533, "naxx", "naxx", "naxxramas" },
  { 309, nil, "zg", "zul'gurub", "zul gurub" },
  { 509, nil, "aq20", "ruines", "ruins" },
  { 531, nil, "aq40", "aq", "ahn'qiraj" },
  { 2981, nil, "hyjal" },
  { 3052, nil, "saisons", "barrow", "barrows" },
}
local function raidOf(txt)
  local t = " " .. ns.Fold(txt or ""):gsub("[’`]", "'") .. " "
  for _, n in ipairs(NAMES) do
    for i = 3, #n do
      local s, e = t:find(n[i], 1, true)
      -- (sigle : mot entier ; nom : n'importe où)
      if s and (#n[i] > 4 or (t:sub(s - 1, s - 1):match("[^%w]") and t:sub(e + 1, e + 1):match("[^%w]"))) then
        for _, r in ipairs(ns.RAIDS) do if r.map == n[1] then return r, n[2] end end
      end
    end
  end
  return nil
end
ns._RaidOf = raidOf -- (tests)

---------------------------------------------------------------------------
-- Qui vient : inscrits, et joueurs déjà dans le raid
---------------------------------------------------------------------------
-- Membres de ton groupe : nom complet → { i = place dans le raid, g = sous-groupe, unit }
local function groupMembers()
  local out, raid = {}, IsInRaid and IsInRaid()
  if not (IsInGroup and IsInGroup()) then return out, 0 end
  local n = 0
  for i = 1, raid and 40 or 4 do
    local u = (raid and "raid" or "party") .. i
    if UnitExists(u) then
      local ok, first, last = pcall(UnitName, u)
      if ok and ns.isStr(first) then
        local full = ns.GuildFullName((ns.isStr(last) and last ~= "" and not first:find(" ", 1, true)) and first .. " " .. last or first)
        local sub, class
        if raid then
          local okR, _, _, g, _, _, file = pcall(GetRaidRosterInfo, i)
          sub, class = okR and ns.isNum(g) and g or nil, okR and ns.isStr(file) and file or nil
        else class = select(2, UnitClass(u)) end
        out[full] = { i = i, g = sub, unit = u, class = class }
        n = n + 1
      end
    end
  end
  if not raid then out[ns.GuildMe()] = { i = 0, unit = "player", class = select(2, UnitClass("player")) }; n = n + 1 end
  return out, n
end
local function leads()
  if not (IsInGroup and IsInGroup()) then return true end
  return (UnitIsGroupLeader and UnitIsGroupLeader("player")) or (IsInRaid and IsInRaid() and UnitIsGroupAssistant and UnitIsGroupAssistant("player")) or false
end
local invited = {} -- [nom] = heure de l'invitation
local function sameFull(name, other) return name == other or (name and other and name:gsub("%-.*$", "") == other:gsub("%-.*$", "")) end

-- Autre personnage connecté du même joueur : son nom, ou nil
local function otherOnline(name, roster, members)
  local m = members[name]
  local main = m and m.main or name
  for n, x in pairs(members) do
    if n ~= name and (n == main or (x.main or n) == main) and roster[n] and roster[n].online then return n end
  end
end
local MELEE = { WARRIOR = true, ROGUE = true, PALADIN = true }
local MELEE_SPEC = { ["Amélioration"] = true, ["Combat farouche"] = true }
-- Place dans les groupes : tank, soigneur, mêlée, chasseur, lanceur
local function seatOf(role, class, m)
  if role == "T" or role == "H" then return role end
  if class == "HUNTER" then return "P" end
  local spec = m and (m.ms or (type(m.specs) == "table" and m.specs[1]) or ns.SpecOnly(m.spec))
  if MELEE[class or ""] or MELEE_SPEC[spec or ""] then return "M" end
  return "C"
end
local function people(e)
  local roster, members, inGroup = ns:GuildRoster(), ns:GuildMembersAndMe(), (groupMembers())
  local raid, access = raidOf(e.raid)
  local out, by = { Y = {}, M = {}, N = {} }, {}
  local function add(name, st, role, class)
    local g, m = roster[name] or {}, members[name]
    class = class or g.class or (m and m.class)
    role = ns.ROLES[role or ""] and role or (m and ns.CharRole(m)) or "D"
    local p = { name = name, st = st, role = role, class = class, m = m, online = g.online or name == ns.GuildMe() or false, seat = seatOf(role, class, m) }
    for n, x in pairs(inGroup) do if sameFull(n, name) then p.group = x; p.online = true; x.used = true end end
    if not p.online then p.alt = otherOnline(name, roster, members) end
    if access and m and not (m.att and m.att[access] or (not m.att and ns.AttOf(m, access))) then p.noAccess = true end
    if raid and m then p.saved = ns.MemberSave(m, raid.map) end
    by[name] = p
    local l = out[st]
    l[#l + 1] = p
  end
  for who, s in pairs(e.signups or {}) do
    if type(s) == "table" and out[s.st] then add(ns.isStr(s.char) and s.char or who, s.st, s.role) end
  end
  -- Dans le raid sans s'être inscrit
  for n, x in pairs(inGroup) do if not x.used and not by[n] then add(n, "Y", nil, x.class); by[n].guest = true end end
  for _, l in pairs(out) do table.sort(l, function(a, b) return a.name < b.name end) end
  return out, raid, access
end

---------------------------------------------------------------------------
-- Groupes : les tanks ensemble, la mêlée ensemble, les lanceurs de sorts ensemble, et un soigneur par groupe tant qu'il y
-- en a. Les chamans soigneurs vont d'abord avec la mêlée (leurs totems y servent le plus), les autres avec les lanceurs.
---------------------------------------------------------------------------
local ORDER = { T = 1, M = 2, P = 3, C = 4 }
local function makeGroups(list)
  local n = math.min(8, math.max(1, math.ceil(#list / 5)))
  local groups, heal, rest = {}, {}, {}
  for i = 1, n do groups[i] = {} end
  for _, p in ipairs(list) do local t = p.seat == "H" and heal or rest; t[#t + 1] = p end
  table.sort(rest, function(a, b)
    if a.seat ~= b.seat then return ORDER[a.seat] < ORDER[b.seat] end
    if a.class ~= b.class then return (a.class or "") < (b.class or "") end
    return a.name < b.name
  end)
  table.sort(heal, function(a, b)
    local x, y = a.class == "SHAMAN", b.class == "SHAMAN"
    if x ~= y then return x end
    return a.name < b.name
  end)
  -- Un soigneur par groupe ; ceux en plus remplissent les derniers groupes
  local extra = {}
  for i, p in ipairs(heal) do if i <= n then groups[i][1] = p else extra[#extra + 1] = p end end
  local at = 1
  for _, l in ipairs({ rest, extra }) do
    for _, p in ipairs(l) do
      while groups[at] and #groups[at] >= 5 do at = at + 1 end
      if not groups[at] then break end -- (plus de quarante inscrits)
      table.insert(groups[at], p)
    end
  end
  return groups
end
ns._RaidGroups = makeGroups -- (tests)

-- Ranger le raid : un déplacement à la fois, le suivant quand le jeu a confirmé. Lancé d'un clic, arrêté par un combat.
local sorting
local mover = CreateFrame("Frame")
local function stop(msg)
  sorting = nil
  mover:UnregisterEvent("GROUP_ROSTER_UPDATE")
  if msg then ns.Notice(msg) end
  ns:RefreshHub("guild")
end
local step
step = function()
  if not sorting then return end
  if InCombatLockdown and InCombatLockdown() then return stop("Rangement des groupes arrêté : un combat commence.") end
  if not (IsInRaid and IsInRaid() and leads()) then return stop() end
  sorting.left = sorting.left - 1
  -- (le jeu annonce chaque déplacement ; s'il n'annonce rien, on regarde quand même)
  local turn = sorting.left
  C_Timer.After(1.5, function() if sorting and sorting.left == turn then step() end end)
  if sorting.left <= 0 then return stop("Les groupes ne sont pas tous rangés. Reclique pour finir.") end
  local now, size, want = groupMembers(), {}, {}
  for n, x in pairs(now) do
    size[x.g or 0] = (size[x.g or 0] or 0) + 1
    for name, g in pairs(sorting.want) do if sameFull(name, n) then want[n] = g end end
  end
  for n, x in pairs(now) do
    local g = want[n]
    if g and x.g and x.g ~= g then
      if (size[g] or 0) < 5 then pcall(SetRaidSubgroup, x.i, g) return end
      for o, y in pairs(now) do
        if y.g == g and want[o] ~= g then pcall(SwapRaidSubgroup, x.i, y.i) return end
      end
    end
  end
  stop("Les groupes sont rangés.")
end
ns._RaidSortStep = step -- (tests)
mover:SetScript("OnEvent", function()
  if sorting and not sorting.wait then sorting.wait = true; C_Timer.After(0.2, function() if sorting then sorting.wait = nil; step() end end) end
end)
local function sortRaid(groups)
  if not (IsInRaid and IsInRaid()) then ns.Notice("Les groupes se rangent une fois en raid.") return end
  if not leads() then ns.Notice("Seuls le chef du raid et ses assistants peuvent déplacer les joueurs.") return end
  if InCombatLockdown and InCombatLockdown() then ns.Notice("Attends la fin du combat pour ranger les groupes.") return end
  local want = {}
  for i, g in ipairs(groups) do for _, p in ipairs(g) do want[p.name] = i end end
  sorting = { want = want, left = 120 }
  mover:RegisterEvent("GROUP_ROSTER_UPDATE")
  step()
end

---------------------------------------------------------------------------
-- Invitations : toujours après un clic
---------------------------------------------------------------------------
local function rawName(name) local g = ns:GuildRoster()[name]; return (g and g.raw) or ns.ShortName(name) end
local function invite(name)
  local f = (C_PartyInfo and C_PartyInfo.InviteUnit) or InviteUnit
  if f and pcall(f, rawName(name)) then invited[name] = GetTime(); return true end
  return false
end
local function waitingFor(p) return invited[p.name] and GetTime() - invited[p.name] < 60 and not p.group end
local function toInvite(list)
  local out = {}
  for _, p in ipairs(list) do if p.online and not p.group and not waitingFor(p) and p.name ~= ns.GuildMe() then out[#out + 1] = p end end
  return out
end
local pending -- invitations à envoyer dès que le groupe est devenu un raid
local conv = CreateFrame("Frame")
local function sendAll(list)
  local n = 0
  for _, p in ipairs(list) do if invite(p.name) then n = n + 1 end end
  return n
end
local function inviteAll(list)
  if not leads() then ns.Notice("Seuls le chef du groupe et ses assistants peuvent inviter.") return end
  local todo = toInvite(list)
  if #todo == 0 then ns.Notice("Tous les inscrits connectés sont déjà invités.") return end
  local _, size = groupMembers()
  size = math.max(1, size)
  if (IsInRaid and IsInRaid()) or size + #todo <= 5 then
    ns.Notice(ns.N(sendAll(todo), "invitation envoyée.", "invitations envoyées."))
  elseif size >= 2 then
    if not (UnitIsGroupLeader and UnitIsGroupLeader("player")) then ns.Notice("Seul le chef du groupe peut le passer en raid.") return end
    pending = todo
    conv:RegisterEvent("GROUP_ROSTER_UPDATE")
    pcall(C_PartyInfo.ConvertToRaid)
    C_Timer.After(5, function() pending = nil end) -- (le jeu n'a pas répondu : rien ne part plus tard par surprise)
  else
    for i = #todo, 5, -1 do table.remove(todo, i) end
    sendAll(todo)
    ns.Notice("Les quatre premiers sont invités. Dès que l'un d'eux accepte, reclique : le groupe passera en raid et les autres seront invités.")
  end
  ns:RefreshHub("guild")
end
conv:SetScript("OnEvent", function(self)
  if not pending then self:UnregisterEvent("GROUP_ROSTER_UPDATE") return end
  if not (IsInRaid and IsInRaid()) then return end
  local todo = pending
  pending = nil
  self:UnregisterEvent("GROUP_ROSTER_UPDATE")
  ns.Notice(ns.N(sendAll(todo), "invitation envoyée.", "invitations envoyées."))
  ns:RefreshHub("guild")
end)

---------------------------------------------------------------------------
-- La page : « Prochains raids », puis « Préparer »
---------------------------------------------------------------------------
local function canPrepare(e) return ns:IsOfficer() or e.by == ns.GuildMe() end
local function upcoming()
  local d, out = ns:GuildDB(), {}
  for _, e in pairs(d and d.events or {}) do if not e.cancel and (e.date or 0) > time() - 6 * 3600 and canPrepare(e) then out[#out + 1] = e end end
  table.sort(out, function(a, b) if a.date ~= b.date then return a.date < b.date end return a.id < b.id end)
  return out
end
local function dayText(t) return ns.DAYS[(date("*t", t).wday + 5) % 7 + 1] .. " " .. date("%d/%m à %H:%M", t) end
local function current()
  local l = upcoming()
  for _, e in ipairs(l) do if e.id == hub.gPlanId then return e, l end end
  return l[1], l
end
local GREEN_T, RED_T, GOLD_T = { 0.35, 1, 0.45 }, { 1, 0.45, 0.4 }, { 1, 0.82, 0.3 }
local function memberLine(p, list)
  local state, color = "Hors ligne", { 0.6, 0.6, 0.6 }
  if p.group then state, color = "Dans le groupe", GREEN_T
  elseif waitingFor(p) then state, color = "Invité", GOLD_T
  elseif p.online then state, color = "En ligne", { 0.9, 0.9, 0.9 }
  elseif p.alt then state, color = "Joue " .. ns.ShortName(p.alt), GOLD_T end
  local warn = {}
  if p.noAccess then warn[#warn + 1] = "|cffff7366Sans l'accès|r" end
  if p.saved then warn[#warn + 1] = "|cffff7366Raid déjà fait|r" end
  if p.guest then warn[#warn + 1] = "Pas inscrit" end
  local spec = p.m and (p.m.ms or (type(p.m.specs) == "table" and p.m.specs[1]) or ns.SpecOnly(p.m.spec)) or nil
  local can = p.online and not p.group and p.name ~= ns.GuildMe()
  list[#list + 1] = { key = "plan:" .. p.name, title = ns.ShortName(p.name), titleColor = classColor(p.class), quality = 1,
    icon = ns.SpecIcon(p.m, p.class) or classIcon(p.class), online = p.online, offline = not p.online,
    sub = ns.RoleText(p.role, 12) .. (ns.isStr(spec) and spec ~= "" and " · " .. spec or "") .. (p.m and ns.isNum(p.m.ilvl) and string.format(" · iLvl %.0f", p.m.ilvl) or ""),
    right = state, rightColor = color, right2 = table.concat(warn, " · "),
    tipLines = { can and "Clic : l'inviter" or (p.alt and "Clic : lui écrire") or nil, "Clic droit : sa fiche" },
    onClick = function()
      if can then
        if leads() then invite(p.name); ns:RefreshHub("guild") else ns.Notice("Seuls le chef du groupe et ses assistants peuvent inviter.") end
      elseif p.alt then ns.WhisperReady(rawName(p.alt), "") end
    end,
    onRightClick = function() ns._GuildOpenSheet(p.name) end }
end
local function groupTitle(i, g)
  local n = {}
  for _, p in ipairs(g) do n[p.seat] = (n[p.seat] or 0) + 1 end
  local best, kind = 0, nil
  for _, k in ipairs({ "T", "M", "P", "C" }) do if (n[k] or 0) > best then best, kind = n[k], k end end
  return "Groupe " .. i .. (kind and " · " .. ({ T = "Tanks", M = "Mêlée", P = "Chasseurs", C = "Lanceurs de sorts" })[kind] or "")
end

ns._RaidPlan = {}
-- Boutons à droite du titre
function ns._RaidPlan.tools(x)
  local e, l = current()
  hub.toolFirst = true
  toolButton(x + 1, "← Retour", 90, function() hub.gEvView = "list"; resetScroll(); ns:ShowHub("guild") end)
  if not e then return end
  hub.pageTitle:SetText(e.raid .. " · " .. dayText(e.date))
  local who = people(e)
  local n = x + 2
  if #l > 1 then
    local choices = {}
    for _, v in ipairs(l) do choices[#choices + 1] = { v.id, v.raid .. " · " .. dayText(v.date) } end
    ns._ToolChoice(n, "Sortie", choices, e.id, function(v) hub.gPlanId = v; resetScroll(); ns:ShowHub("guild") end)
    n = n + 1
  end
  local todo = #toInvite(who.Y)
  toolButton(n, todo > 0 and "Inviter (" .. todo .. ")" or "Inviter", 110, function() inviteAll(who.Y) end, nil, "primary"):SetUsable(todo > 0)
  toolButton(n + 1, sorting and "Rangement…" or "Ranger les groupes", 140, function() if not sorting then sortRaid(makeGroups(who.Y)) end end):SetUsable(IsInRaid and IsInRaid() and true or false)
end
function ns._RaidPlan.list()
  local e = current()
  if not e then return {}, "Aucune sortie à préparer. Crée-en une depuis « Prochains raids »." end
  local who, raid, access = people(e)
  local roles, online, miss, saved = { T = 0, H = 0, D = 0 }, 0, 0, 0
  for _, p in ipairs(who.Y) do
    roles[p.role] = (roles[p.role] or 0) + 1
    if p.online then online = online + 1 end
    if p.noAccess then miss = miss + 1 end
    if p.saved then saved = saved + 1 end
  end
  local size = raid and raid.size
  showTiles({
    { size and #who.Y .. " / " .. size or tostring(#who.Y), "Présents", "Interface\\Icons\\Achievement_Character_Orc_Male", size and #who.Y / size * 100 or nil },
    { roles.T .. " · " .. roles.H .. " · " .. roles.D, "Tanks · soigneurs · DPS", "Interface\\Icons\\INV_Shield_06" },
    { tostring(online), "Connectés", "Interface\\Icons\\Spell_Holy_PrayerOfHealing", #who.Y > 0 and online / #who.Y * 100 or nil },
    access and { tostring(miss), "Sans l'accès", "Interface\\Icons\\INV_Misc_Key_03", nil, miss > 0 and RED_T or GREEN_T }
      or { tostring(saved), "Raid déjà fait cette semaine", "Interface\\Icons\\INV_Misc_Head_Dragon_01", nil, saved > 0 and RED_T or GREEN_T },
  })
  placeList(LIST_TOP - 88)
  local list = {}
  for i, g in ipairs(makeGroups(who.Y)) do
    if #g > 0 then
      list[#list + 1] = { header = groupTitle(i, g), count = #g .. " / 5" }
      for _, p in ipairs(g) do memberLine(p, list) end
    end
  end
  if #who.Y > 40 then list[#list + 1] = { title = "Plus de quarante inscrits", quality = 1, icon = "Interface\\Icons\\INV_Misc_QuestionMark", sub = "Les suivants n'ont pas de place dans les groupes." } end
  for _, b in ipairs({ { "M", "Peut-être" }, { "N", "Absents" } }) do
    if #who[b[1]] > 0 then
      list[#list + 1] = { header = b[2], count = #who[b[1]] }
      for _, p in ipairs(who[b[1]]) do memberLine(p, list) end
    end
  end
  if #list == 0 then list[1] = { title = "Personne n'est encore inscrit", quality = 1, icon = "Interface\\Icons\\INV_Misc_Note_01", sub = "Chacun répond depuis « Prochains raids »." } end
  return list
end
-- Une sortie que tu peux préparer ?
function ns._RaidPlan.any() return #upcoming() > 0 end
ns._RaidPlan.people, ns._RaidPlan.current, ns._RaidPlan.inviteAll, ns._RaidPlan.sort = people, current, inviteAll, sortRaid -- (tests)

-- La page suit le groupe : quelqu'un accepte, quelqu'un part
local ev = CreateFrame("Frame")
ev:RegisterEvent("GROUP_ROSTER_UPDATE")
ev:SetScript("OnEvent", function()
  if hub and hub:IsShown() and hub.page == "guild" and hub.gtab == "events" and hub.gEvView == "plan" and ns.RefreshHubSoon then ns:RefreshHubSoon("guild") end
end)
end)
