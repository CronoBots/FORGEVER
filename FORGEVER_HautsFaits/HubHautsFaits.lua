-- FORGEVER — Hauts faits : la page de la guilde (Classements › Hauts faits) ; données : HautsFaits.lua, même module.
-- Sans le module Guilde, pas de page (le message s'affiche quand même).
local ADDON, ns = "FORGEVER", FORGEVER_NS -- (module Hauts faits : la table partagée de FORGEVER, Data.lua)
if ns.AddGuildView then ns.AddGuildView("g:speed", { "g:ach", "Hauts faits", "Interface\\Icons\\Achievement_Level_60", desc = "Tes hauts faits, la guilde et les joueurs de l'addon croisés" }) end
ns.DeferModule("guild", function()
if not ns.HubEnv then return end
if setfenv then setfenv(1, ns.HubEnv) end
local GUILD_TABS = ns._GuildTabs
if not GUILD_TABS then return end
local FrEn = ns.FrEn
local GOLD, GREEN = { 1, 0.82, 0.3 }, { 0.35, 1, 0.45 }
local int, ordinal, colored = ns.NumOrDash, ns.Ordinal, ns.ClassColoredName -- (Commun.lua)
-- Hauts faits (HautsFaits.lua) : tes points, ceux de la guilde, puis tous les joueurs de l'addon croisés ; ensuite
-- chaque haut fait, obtenus d'abord, avec l'avancement de ceux qui se comptent
local function rankRows(list, rows)
  local myPlace
  for i, x in ipairs(rows) do if x.me and not myPlace then myPlace = i end end
  for i, x in ipairs(rows) do
    if i <= 10 or x.me then
      list[#list + 1] = { title = i .. ". " .. colored(x), quality = 1, noWish = true, icon = "Interface\\Icons\\Achievement_Level_60",
        sub = string.format(FrEn("%d hauts faits", "%d achievements"), x.n or 0), right = int(x.p) .. " pts",
        rightColor = i == 1 and GOLD or (x.me and GREEN or nil) }
    end
  end
  return myPlace
end
GUILD_TABS.ach = function()
  local list = {}
  if not (ns.ConfortOn and ns:ConfortOn("achievements")) then
    return {}, FrEn("Les hauts faits sont coupés. Allume-les dans Réglages › Alertes › Hauts faits : tes étapes déjà faites sont notées tout de suite, les suivantes s'annoncent comme dans le jeu.",
      "Achievements are off. Turn them on in Settings › Alerts › Achievements: what you already did is noted at once, the next ones pop up like in the game.")
  end
  local p, n, total = ns.AchievementTotals()
  local guild = ns:AchievementRanking(true)
  local all = ns:AchievementRanking(false)
  list[#list + 1] = { header = FrEn("Classement de la guilde", "Guild ranking") }
  local gp = rankRows(list, guild)
  list[#list + 1] = { header = FrEn("Joueurs de l'addon croisés", "Addon players you met") }
  local ap = rankRows(list, all)
  list[#list + 1] = { header = string.format(FrEn("Tes hauts faits : %d / %d · %d points", "Your achievements: %d / %d · %d points"), n, total, p) }
  local c = ns.ConfortChar() or {}
  local got = type(c.ach) == "table" and c.ach or {}
  local order = {}
  local at = {}
  for i, a in ipairs(ns.ACHIEVEMENTS or {}) do order[#order + 1] = a; at[a] = i end
  -- (obtenus d'abord, puis l'ordre de la liste)
  table.sort(order, function(a, b)
    local x, y = got[a.id] and 1 or 0, got[b.id] and 1 or 0
    if x ~= y then return x > y end
    return at[a] < at[b]
  end)
  for _, a in ipairs(order) do
    local when = got[a.id]
    local sub = a.desc
    if not when and a.prog then
      local ok, v, goal = pcall(a.prog)
      if ok and ns.isNum(v) and ns.isNum(goal) then sub = sub .. "  ·  " .. int(math.min(v, goal)) .. " / " .. int(goal) end
    end
    list[#list + 1] = { title = a.name, quality = when and 1 or 0, noWish = true, icon = a.icon, sub = sub, right = a.points .. " pts",
      right2 = when and date(FrEn("obtenu le %d/%m/%Y", "earned %m/%d/%Y"), when) or nil, rightColor = when and GOLD or { 0.5, 0.5, 0.5 }, dim = not when or nil }
  end
  hub.pageSub:SetText(string.format(FrEn("Tu es %s dans ta guilde et %s parmi les %d joueurs de l'addon que tu connais.", "You are %s in your guild and %s among the %d addon players you know."),
    gp and ordinal(gp) or "-", ap and ordinal(ap) or "-", #all))
  return list
end
end)

---------------------------------------------------------------------------
-- Section « Hauts faits » de la fenêtre (demandée le 19/12/2026 : « comme la fenêtre des hauts faits du jeu, avec
-- les faits et les pas faits, les disponibles et les terminés », puis « ce ne sont pas tous ceux qui existaient »).
-- Ce sont ceux du jeu : Forever a ses propres hauts faits (dans le jeu : « Défis hérités », fenêtre du système Legacy),
-- lus par les fonctions classiques du jeu, comme le fait sa propre fenêtre (Blizzard_LegacySystem, interface de
-- Forever) : GetCategoryList, GetCategoryInfo, GetCategoryNumAchievements, GetAchievementInfo, critères, statistiques.
-- Liste de référence : table Achievement du client (wago.tools, produit wowf, build 1.60.1.71542) : exploration de
-- chaque zone, métiers, classes, donjons, raids, rangs et réputations JcJ. Les étapes de FORGEVER restent en plus, dans
-- leur catégorie. Menu : résumé, une entrée par grande catégorie du jeu, statistiques, étapes FORGEVER, classements.
---------------------------------------------------------------------------
local I = "Interface\\Icons\\"
local NAV = {}
ns.ACH_NAV = NAV
local function gameOn() return type(rawget(_G, "GetCategoryList")) == "function" and type(rawget(_G, "GetAchievementInfo")) == "function" end
local function call(fn, ...) if type(fn) ~= "function" then return nil end local r = { pcall(fn, ...) }; if r[1] then return select(2, unpack(r)) end end
local function catInfo(id) local name, parent = call(rawget(_G, "GetCategoryInfo"), id); return name, parent end
-- Grandes catégories du jeu (sans parent), dans son ordre ; seulement celles qui ont des hauts faits visibles
local function topCats()
  local out = {}
  if not gameOn() then return out end
  local list = call(GetCategoryList)
  if type(list) ~= "table" then return out end
  local has = {}
  for _, id in ipairs(list) do
    local n = call(rawget(_G, "GetCategoryNumAchievements"), id)
    if ns.isNum(n) and n > 0 then
      local cur, guard = id, 0
      while cur and cur ~= -1 and guard < 8 do
        has[cur] = true
        local _, p = catInfo(cur)
        cur, guard = p, guard + 1
      end
    end
  end
  for _, id in ipairs(list) do
    local name, parent = catInfo(id)
    if has[id] and (parent == -1 or parent == nil) and ns.isStr(name) then out[#out + 1] = { id = id, name = name } end
  end
  return out
end
ns.AchTopCategories = topCats
-- Icône d'une catégorie : celle de son premier haut fait
local function catIcon(id)
  local list = call(GetCategoryList) or {}
  local ids = { id }
  for _, c in ipairs(list) do local _, p = catInfo(c); if p == id then ids[#ids + 1] = c end end
  for _, c in ipairs(ids) do
    local _, _, _, _, _, _, _, _, _, icon = call(GetAchievementInfo, c, 1)
    if icon then return icon end
  end
  return I .. "Achievement_Level_60"
end
local function refreshNav()
  for i = #NAV, 1, -1 do NAV[i] = nil end
  NAV[#NAV + 1] = { "ach:summary", "Hauts faits", I .. "Achievement_Level_60" }
  for _, c in ipairs(topCats()) do NAV[#NAV + 1] = { "ach:cat:" .. c.id, c.name, catIcon(c.id), title = c.name } end
  if type(rawget(_G, "GetStatisticsCategoryList")) == "function" then NAV[#NAV + 1] = { "ach:stats", "Statistiques", I .. "INV_Misc_Note_01" } end
  NAV[#NAV + 1] = { "ach:forgever", "Étapes FORGEVER", I .. "Achievement_Level_60" }
  NAV[#NAV + 1] = { "ach:rank", "Classements", I .. "INV_Misc_Trophy_03" }
end
refreshNav()
if ns.AddHubSection then
  -- (une entrée du menu du personnage, ses catégories dans le titre de la page, 19/12/2026)
  ns.AddHubSection({ key = "ach", label = "Hauts faits", icon = I .. "Achievement_Level_60", page = "achievements", prefix = "ach:", nav = NAV, refresh = refreshNav,
    inPerso = true, first = "ach:summary", desc = "Ceux du jeu, faits et à faire" })
end

ns.DeferModule("any", function()
if not ns.HubEnv then return end
if setfenv then setfenv(1, ns.HubEnv) end
local FrEn = ns.FrEn
local GOLD, GREY, GREEN = { 1, 0.82, 0.3 }, { 0.55, 0.55, 0.55 }, { 0.35, 1, 0.45 }
local int, colored = ns.NumOrDash, ns.ClassColoredName
local filter = "all" -- tous · obtenus · à faire
local open = {}      -- hauts faits dépliés (leurs critères)

---------------------------------------------------------------------------
-- Hauts faits du jeu
---------------------------------------------------------------------------
-- Points hérités d'un haut fait (ce que montre la fenêtre du jeu à la place des points)
local function legacyPoints(id)
  local C, K = rawget(_G, "C_Traits"), rawget(_G, "Constants")
  local cur = K and K.LegacyConsts and K.LegacyConsts.LEGACY_POINTS_TRAIT_CURRENCY_ID
  if not (C and C.GetTraitCurrencyForAchievement and cur) then return nil end
  local v = call(C.GetTraitCurrencyForAchievement, cur, id)
  return ns.isNum(v) and v > 0 and v or nil
end
-- Ceux que le jeu montre (les cachés, « Masqué : … », restent cachés), comme sa fenêtre
local function visibleSet()
  local n = call(rawget(_G, "GetNumFilteredAchievements"))
  if not (ns.isNum(n) and n > 0 and rawget(_G, "GetFilteredAchievementID")) then return nil end
  local s = {}
  for i = 1, n do local id = call(GetFilteredAchievementID, i); if id then s[id] = true end end
  return s
end
-- Un haut fait : obtenu par ce personnage (comme la fenêtre du jeu : obtenu sur un autre personnage = pas encore)
local function info(cat, i)
  local id, name, points, completed, month, day, year, desc, flags, icon, reward, isGuild, byMe = call(GetAchievementInfo, cat, i)
  if not id then return nil end
  local done = completed and (byMe ~= false)
  return { id = id, name = name, desc = desc or "", icon = icon, done = done, other = completed and byMe == false,
    date = done and ns.isNum(day) and ns.isNum(month) and ns.isNum(year) and string.format("%02d/%02d/%d", day, month, year < 100 and 2000 + year or year) or nil,
    points = legacyPoints(id) or (ns.isNum(points) and points > 0 and points or nil), reward = reward }
end
-- Avancement : barre (un seul critère qui se compte) ou nombre de critères faits
local function progress(id)
  local n = call(rawget(_G, "GetAchievementNumCriteria"), id) or 0
  if n == 0 then return nil end
  local doneN, crit = 0, {}
  for i = 1, n do
    local s, _, ok, q, req, _, fl = call(GetAchievementCriteriaInfo, id, i)
    crit[i] = { s = s, ok = ok, q = q, req = req, bar = ns.isNum(fl) and fl % 2 == 1 }
    if ok then doneN = doneN + 1 end
  end
  if n == 1 and crit[1].bar and ns.isNum(crit[1].q) and ns.isNum(crit[1].req) and crit[1].req > 0 then return crit[1].q, crit[1].req, crit end
  return doneN, n, crit
end
local function catAll(cat, vis)
  local out = {}
  local n = call(rawget(_G, "GetCategoryNumAchievements"), cat, true) or 0
  for i = 1, n do
    local a = info(cat, i)
    if a and (not vis or vis[a.id] or a.done) then out[#out + 1] = a end
  end
  return out
end
local function children(id)
  local out = {}
  for _, c in ipairs(call(GetCategoryList) or {}) do local _, p = catInfo(c); if p == id then out[#out + 1] = c end end
  return out
end
local function matches(a, q) return q == "" or ns.Fold(a.name or ""):find(q, 1, true) or ns.Fold(a.desc or ""):find(q, 1, true) end

local function achRow(a, list)
  local v, goal, crit
  if not a.done then v, goal, crit = progress(a.id) end
  local sub = a.desc
  if a.other then sub = sub .. "  ·  " .. FrEn("obtenu sur un autre personnage", "earned on another character") end
  local key = a.id
  list[#list + 1] = { title = a.name, titleColor = a.done and GOLD or GREY, quality = 1, noWish = true, icon = a.icon, sub = sub,
    right = a.points and ("+" .. a.points) or "", rightColor = a.done and GOLD or GREY,
    right2 = a.done and (FrEn("obtenu le ", "earned ") .. (a.date or "")) or (v and goal and (goal > 1 and (int(v) .. " / " .. int(goal)) or FrEn("à faire", "to do")) or FrEn("à faire", "to do")),
    pct = (not a.done and v and goal and goal > 0 and v > 0) and (v / goal * 100) or nil, barColor = GOLD, offline = not a.done or nil,
    onClick = function() open[key] = not open[key] or nil; ns:ShowHub(hub.secView) end,
    tip = a.reward and a.reward ~= "" and a.reward or nil }
  -- Déplié : ses critères, cochés ou non (comme la fiche du haut fait dans le jeu)
  if open[key] then
    if not crit then _, _, crit = progress(a.id) end
    for _, c in ipairs(crit or {}) do
      if ns.isStr(c.s) and c.s ~= "" then
        list[#list + 1] = { title = (c.ok and "|cff59ff73✓|r " or "") .. c.s, titleColor = c.ok and GREEN or GREY, quality = 1, noWish = true, indent = 26,
          icon = c.ok and "Interface\\RaidFrame\\ReadyCheck-Ready" or "Interface\\RaidFrame\\ReadyCheck-Waiting",
          right2 = (c.bar or (ns.isNum(c.req) and c.req > 1)) and ns.isNum(c.q) and (int(c.q) .. " / " .. int(c.req)) or nil }
      end
    end
  end
end

local function gameCategory(cat, list, q)
  local vis = visibleSet()
  local doneN, all = 0, 0
  local function section(id, title)
    local items = catAll(id, vis)
    local todo, done = {}, {}
    for _, a in ipairs(items) do
      all = all + 1
      if a.done then doneN = doneN + 1 end
      if matches(a, q) then if a.done then done[#done + 1] = a else todo[#todo + 1] = a end end
    end
    local show = {}
    if filter ~= "done" then for _, a in ipairs(todo) do show[#show + 1] = a end end
    if filter ~= "todo" then for _, a in ipairs(done) do show[#show + 1] = a end end
    if #show > 0 then
      if title then list[#list + 1] = { header = title, count = #done .. " / " .. (#todo + #done), fold = "ach" .. id } end
      if not (title and ns.HubFolded and ns.HubFolded("ach" .. id)) then for _, a in ipairs(show) do achRow(a, list) end end
    end
  end
  section(cat, nil)
  local function walk(id, depth)
    for _, c in ipairs(children(id)) do
      local name = catInfo(c)
      section(c, name)
      if depth < 3 then walk(c, depth + 1) end
    end
  end
  walk(cat, 1)
  return doneN, all
end

local function totals()
  local vis = visibleSet()
  local doneN, all, pts, per = 0, 0, 0, {}
  local function count(id, top)
    for _, a in ipairs(catAll(id, vis)) do
      all = all + 1; per[top].all = per[top].all + 1
      if a.done then doneN = doneN + 1; per[top].done = per[top].done + 1; pts = pts + (a.points or 0) end
    end
    for _, c in ipairs(children(id)) do count(c, top) end
  end
  for _, c in ipairs(topCats()) do per[c.id] = { done = 0, all = 0, name = c.name }; count(c.id, c.id) end
  return doneN, all, pts, per
end

local function summary(list)
  local doneN, all, pts, per = totals()
  list[#list + 1] = { header = FrEn("Avancement", "Progress") }
  list[#list + 1] = { title = string.format(FrEn("%d hauts faits obtenus sur %d", "%d of %d achievements earned"), doneN, all), titleColor = GOLD, quality = 1, noWish = true,
    icon = I .. "Achievement_Level_60", sub = pts > 0 and string.format(FrEn("%d points hérités", "%d legacy points"), pts) or nil,
    right = string.format("%d %%", all > 0 and math.floor(doneN / all * 100) or 0), pct = all > 0 and doneN / all * 100 or nil, barColor = GOLD }
  for _, c in ipairs(topCats()) do
    local p = per[c.id]
    if p and p.all > 0 then
      list[#list + 1] = { title = c.name, quality = 1, noWish = true, icon = catIcon(c.id), sub = p.done .. " / " .. p.all,
        right = string.format("%d %%", math.floor(p.done / p.all * 100)), pct = p.done > 0 and p.done / p.all * 100 or nil, barColor = GOLD,
        onClick = function() ns:ShowHub("ach:cat:" .. c.id) end }
    end
  end
  -- Derniers obtenus (donnés par le jeu)
  local recent = { call(rawget(_G, "GetLatestCompletedAchievements")) }
  local shown = 0
  for _, id in ipairs(recent) do
    if ns.isNum(id) then
      local _, name, _, done, m, d, y, desc, _, icon = call(GetAchievementInfo, id)
      if name then
        if shown == 0 then list[#list + 1] = { header = FrEn("Derniers obtenus", "Recently earned") } end
        shown = shown + 1
        list[#list + 1] = { title = name, titleColor = GOLD, quality = 1, noWish = true, icon = icon, sub = desc,
          right2 = ns.isNum(d) and (FrEn("obtenu le ", "earned ") .. string.format("%02d/%02d/%d", d, m, y < 100 and 2000 + y or y)) or nil, right = legacyPoints(id) and ("+" .. legacyPoints(id)) or "", rightColor = GOLD }
      end
    end
  end
end

local function statistics(list, q)
  local cats = call(rawget(_G, "GetStatisticsCategoryList"))
  if type(cats) ~= "table" then return end
  for _, cat in ipairs(cats) do
    local n = call(rawget(_G, "GetCategoryNumAchievements"), cat) or 0
    local rows = {}
    for i = 1, n do
      local id, name = call(GetAchievementInfo, cat, i)
      if id and ns.isStr(name) and (q == "" or ns.Fold(name):find(q, 1, true)) then
        local v = call(rawget(_G, "GetStatistic"), id)
        rows[#rows + 1] = { title = name, quality = 1, noWish = true, icon = I .. "INV_Misc_Note_01", right = (v == nil or v == "" or v == "--") and "0" or tostring(v) }
      end
    end
    if #rows > 0 then
      local title, parent = catInfo(cat)
      local pname = parent and parent ~= -1 and catInfo(parent)
      list[#list + 1] = { header = (pname and pname ~= "" and title ~= pname) and (pname .. " › " .. title) or title, count = #rows, fold = "achst" .. cat }
      if not ns.HubFolded("achst" .. cat) then for _, r in ipairs(rows) do list[#list + 1] = r end end
    end
  end
end

---------------------------------------------------------------------------
-- Étapes de FORGEVER (annoncées comme les hauts faits du jeu, partagées dans la guilde)
---------------------------------------------------------------------------
local function got() local c = ns.ConfortChar() or {}; return type(c.ach) == "table" and c.ach or {} end
local function ourProgress(a)
  if not a.prog then return nil end
  local ok, v, goal = pcall(a.prog)
  if ok and ns.isNum(v) and ns.isNum(goal) and goal > 0 then return math.min(v, goal), goal end
end
local function ourRow(a, when)
  local v, goal = ourProgress(a)
  return { title = a.name, titleColor = when and GOLD or GREY, quality = 1, noWish = true, icon = a.icon, sub = a.desc,
    right = a.points .. " pts", rightColor = when and GOLD or GREY,
    right2 = when and date(FrEn("obtenu le %d/%m/%Y", "earned %m/%d/%Y"), when) or (v and (int(v) .. " / " .. int(goal)) or FrEn("à faire", "to do")),
    pct = not when and v and v > 0 and (v / goal * 100) or nil, barColor = GOLD, offline = not when or nil }
end

PAGE_FUNCS.achievements = function()
  clearToolbar()
  pcall(refreshNav) -- (catégories du jeu, pour le titre de la page)
  local view = hub.secView or "ach:summary"
  local q = hub.query and ns.Fold(hub.query) or ""
  local list = {}
  local filterTool = function(i)
    ns._ToolChoice(i, "Afficher", { { "all", FrEn("Tous", "All") }, { "done", FrEn("Obtenus", "Earned") }, { "todo", FrEn("À faire", "To do") } }, filter,
      function(v) filter = v; resetScroll(); ns:ShowHub(view) end)
  end
  local catId = tonumber(view:match("^ach:cat:(%-?%d+)$") or "")
  if catId then
    local name = catInfo(catId)
    hub.pageTitle:SetText(name or "Hauts faits")
    filterTool(1)
    local doneN, all = gameCategory(catId, list, q)
    hub.pageSub:SetText(string.format(FrEn("%d obtenus sur %d. Clique sur un haut fait pour voir ce qu'il demande.", "%d of %d earned. Click an achievement to see what it needs."), doneN, all))
    showRows(list, FrEn("Rien ici avec ce filtre.", "Nothing here with this filter."))
    return
  end
  if view == "ach:stats" then
    hub.pageTitle:SetText("Statistiques")
    hub.pageSub:SetText(FrEn("Les chiffres que le jeu garde pour ton personnage.", "The numbers the game keeps for your character."))
    statistics(list, q)
    showRows(list, FrEn("Aucune statistique.", "No statistics."))
    return
  end
  if view == "ach:rank" then
    hub.pageTitle:SetText("Classements")
    hub.pageSub:SetText(FrEn("Points des étapes FORGEVER : ta guilde, et les joueurs de l'addon croisés en groupe ou en champ de bataille.", "FORGEVER milestone points: your guild, and the addon players you met in groups or battlegrounds."))
    local function ranks(header, rows)
      list[#list + 1] = { header = header }
      for i, x in ipairs(rows) do
        if i <= 15 or x.me then
          list[#list + 1] = { title = i .. ". " .. colored(x), quality = 1, noWish = true, icon = I .. "Achievement_Level_60",
            sub = string.format(FrEn("%d étapes", "%d milestones"), x.n or 0), right = int(x.p) .. " pts", rightColor = i == 1 and GOLD or nil }
        end
      end
    end
    if ns.AchievementRanking and ns:ConfortOn("achievements") then ranks(FrEn("Classement de la guilde", "Guild ranking"), ns:AchievementRanking(true)); ranks(FrEn("Joueurs de l'addon croisés", "Addon players you met"), ns:AchievementRanking(false)) end
    showRows(list, ns:ConfortOn("achievements") and FrEn("Personne à classer pour l'instant.", "Nobody to rank yet.") or FrEn("Allume les étapes FORGEVER pour voir les classements.", "Turn on FORGEVER milestones to see rankings."))
    return
  end
  if view == "ach:forgever" then
    hub.pageTitle:SetText("Étapes FORGEVER")
    if not ns:ConfortOn("achievements") then
      hub.pageSub:SetText(FrEn("Des étapes en plus de celles du jeu, annoncées comme ses hauts faits et partagées dans ta guilde.", "Milestones on top of the game's, announced like its achievements and shared with your guild."))
      toolButton(1, "Allumer les étapes", 160, function() ns:SetConfort("achievements", true); ns:ShowHub("ach:forgever") end, nil, "primary")
      showRows({}, FrEn("Les étapes FORGEVER sont coupées. Allume-les : ce que tu as déjà fait est noté tout de suite.", "FORGEVER milestones are off. Turn them on: what you already did is noted at once."))
      return
    end
    filterTool(1)
    local p, n, total = ns.AchievementTotals()
    hub.pageSub:SetText(string.format(FrEn("%d points · %d étapes sur %d.", "%d points · %d of %d milestones."), p, n, total))
    local g, done, todo = got(), {}, {}
    for _, a in ipairs(ns.ACHIEVEMENTS or {}) do
      if q == "" or ns.Fold(a.name):find(q, 1, true) then if g[a.id] then done[#done + 1] = a else todo[#todo + 1] = a end end
    end
    table.sort(done, function(x, y) return g[x.id] > g[y.id] end)
    if filter ~= "done" and #todo > 0 then list[#list + 1] = { header = FrEn("À faire", "To do"), count = #todo }; for _, a in ipairs(todo) do list[#list + 1] = ourRow(a) end end
    if filter ~= "todo" and #done > 0 then list[#list + 1] = { header = FrEn("Obtenues", "Earned"), count = #done }; for _, a in ipairs(done) do list[#list + 1] = ourRow(a, g[a.id]) end end
    showRows(list, FrEn("Rien ici avec ce filtre.", "Nothing here with this filter."))
    return
  end
  -- Résumé
  hub.pageTitle:SetText("Hauts faits")
  if not gameOn() then
    hub.pageSub:SetText(FrEn("Le jeu ne donne pas ses hauts faits ici.", "The game doesn't share its achievements here."))
    showRows({}, FrEn("Le jeu ne donne pas ses hauts faits pour l'instant. Les étapes FORGEVER restent dans le menu.", "The game doesn't share its achievements right now. FORGEVER milestones stay in the menu."))
    return
  end
  hub.pageSub:SetText(FrEn("Les hauts faits du jeu, par catégorie dans le menu. Ceux obtenus en or avec leur date, les autres en gris avec leur avancement.",
    "The game's achievements, by category in the menu. Earned ones in gold with their date, the rest in grey with their progress."))
  summary(list)
  showRows(list)
end
end)
