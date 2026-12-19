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
-- Section « Hauts faits » de la fenêtre (demandé le 19/12/2026 : « comme la fenêtre des hauts faits du jeu, avec les
-- faits et les pas faits, les disponibles et les terminés ») : un menu par catégorie, un résumé (points, avancement de
-- chaque catégorie, derniers obtenus), et dans chaque catégorie les hauts faits obtenus en couleur avec leur date, les
-- autres en gris avec leur avancement. Filtre : tous, obtenus, à faire.
---------------------------------------------------------------------------
local I = "Interface\\Icons\\"
local CATS = {
  { "ach:summary", "Résumé", I .. "Achievement_Level_60" },
  { "ach:lvl", "Niveaux", I .. "Achievement_Level_40", match = { "^lvl" } },
  { "ach:prof", "Métiers", I .. "Trade_BlackSmithing", match = { "^prof" } },
  { "ach:gold", "Fortune", I .. "INV_Misc_Coin_02", match = { "^gold" } },
  { "ach:pvp", "JcJ", I .. "INV_BannerPVP_02", match = { "^hk", "^rank", "^bg" } },
  { "ach:dung", "Donjons et raids", I .. "INV_Misc_Head_Dragon_01", match = { "^dung", "^fast", "^keys", "^att_" } },
  { "ach:rank", "Classements", I .. "INV_Misc_Trophy_03" },
  { "settings", "Réglages", I .. "INV_Misc_Gear_01", pin = true },
}
ns.ACH_CATS = CATS
local function catOf(a)
  for _, c in ipairs(CATS) do
    for _, m in ipairs(c.match or {}) do if a.id:find(m) then return c end end
  end
  return CATS[2]
end
ns.AchievementCategory = catOf
if ns.AddHubSection then
  ns.AddHubSection({ key = "ach", label = "Hauts faits", icon = I .. "Achievement_Level_60", page = "achievements", prefix = "ach:", nav = CATS })
end

ns.DeferModule("any", function()
if not ns.HubEnv then return end
if setfenv then setfenv(1, ns.HubEnv) end
local FrEn = ns.FrEn
local GOLD, GREY = { 1, 0.82, 0.3 }, { 0.55, 0.55, 0.55 }
local int, ordinal, colored = ns.NumOrDash, ns.Ordinal, ns.ClassColoredName
local filter = "all" -- tous · obtenus · à faire

local function got() local c = ns.ConfortChar() or {}; return type(c.ach) == "table" and c.ach or {} end
local function progress(a)
  if not a.prog then return nil end
  local ok, v, goal = pcall(a.prog)
  if ok and ns.isNum(v) and ns.isNum(goal) and goal > 0 then return math.min(v, goal), goal end
end
-- Une ligne façon fenêtre du jeu : obtenu en or avec sa date ; pas encore en gris, avec sa barre d'avancement
local function row(a, when)
  local v, goal = progress(a)
  local sub = a.desc
  if not when and v then sub = sub .. "  ·  " .. int(v) .. " / " .. int(goal) end
  return { title = a.name, titleColor = when and GOLD or GREY, quality = 1, noWish = true, icon = a.icon, sub = sub,
    right = a.points .. " pts", rightColor = when and GOLD or GREY,
    right2 = when and date(FrEn("obtenu le %d/%m/%Y", "earned %m/%d/%Y"), when) or (v and string.format("%d %%", math.floor(v / goal * 100)) or FrEn("à faire", "to do")),
    pct = not when and v and v > 0 and (v / goal * 100) or nil, barColor = { 1, 0.82, 0.3 }, offline = not when or nil }
end

local function summary(list)
  local p, n, total = ns.AchievementTotals()
  local g = got()
  list[#list + 1] = { header = FrEn("Avancement", "Progress") }
  list[#list + 1] = { title = string.format(FrEn("%d points", "%d points"), p), titleColor = GOLD, quality = 1, noWish = true, icon = I .. "Achievement_Level_60",
    sub = string.format(FrEn("%d hauts faits obtenus sur %d", "%d of %d achievements earned"), n, total), right = string.format("%d %%", total > 0 and math.floor(n / total * 100) or 0),
    pct = total > 0 and n / total * 100 or nil, barColor = GOLD }
  for _, c in ipairs(CATS) do
    if c.match then
      local have, all = 0, 0
      for _, a in ipairs(ns.ACHIEVEMENTS or {}) do if catOf(a) == c then all = all + 1; if g[a.id] then have = have + 1 end end end
      if all > 0 then
        list[#list + 1] = { title = ns.Tr(c[2]), quality = 1, noWish = true, icon = c[3], sub = have .. " / " .. all, right = string.format("%d %%", math.floor(have / all * 100)),
          pct = have > 0 and have / all * 100 or nil, barColor = GOLD, onClick = function() ns:ShowHub(c[1]) end }
      end
    end
  end
  -- Derniers obtenus
  local recent = {}
  for _, a in ipairs(ns.ACHIEVEMENTS or {}) do if g[a.id] then recent[#recent + 1] = a end end
  table.sort(recent, function(x, y) return g[x.id] > g[y.id] end)
  if #recent > 0 then
    list[#list + 1] = { header = FrEn("Derniers obtenus", "Recently earned") }
    for i = 1, math.min(5, #recent) do list[#list + 1] = row(recent[i], g[recent[i].id]) end
  end
  -- Les plus proches
  local near = {}
  for _, a in ipairs(ns.ACHIEVEMENTS or {}) do
    if not g[a.id] then local v, goal = progress(a); if v and v > 0 then near[#near + 1] = { a = a, r = v / goal } end end
  end
  table.sort(near, function(x, y) return x.r > y.r end)
  if #near > 0 then
    list[#list + 1] = { header = FrEn("Presque obtenus", "Almost there") }
    for i = 1, math.min(5, #near) do list[#list + 1] = row(near[i].a) end
  end
end

PAGE_FUNCS.achievements = function()
  clearToolbar()
  local view = hub.secView or "ach:summary"
  local cat
  for _, c in ipairs(CATS) do if c[1] == view then cat = c end end
  cat = cat or CATS[1]
  hub.pageTitle:SetText(cat[1] == "ach:summary" and "Hauts faits" or cat[2])
  local list = {}
  if not (ns.ConfortOn and ns:ConfortOn("achievements")) then
    hub.pageSub:SetText(FrEn("Des étapes à atteindre, annoncées comme les hauts faits du jeu.", "Milestones to reach, announced like the game's achievements."))
    toolButton(1, "Allumer les hauts faits", 170, function() ns:SetConfort("achievements", true); ns:ShowHub("achievements") end, nil, "primary")
    showRows({}, FrEn("Les hauts faits sont coupés. Allume-les : ce que tu as déjà fait est noté tout de suite, la suite s'annonce comme dans le jeu.",
      "Achievements are off. Turn them on: what you already did is noted at once, the rest pops up like in the game."))
    return
  end
  local p, n, total = ns.AchievementTotals()
  if cat[1] == "ach:summary" then
    hub.pageSub:SetText(string.format(FrEn("%d points · %d hauts faits sur %d. Choisis une catégorie dans le menu.", "%d points · %d of %d achievements. Pick a category in the menu."), p, n, total))
    summary(list)
    showRows(list)
    return
  end
  if cat[1] == "ach:rank" then
    hub.pageSub:SetText(FrEn("Ta guilde, et les joueurs de l'addon croisés en groupe ou en champ de bataille.", "Your guild, and the addon players you met in groups or battlegrounds."))
    local function ranks(header, rows)
      list[#list + 1] = { header = header }
      for i, x in ipairs(rows) do
        if i <= 15 or x.me then
          list[#list + 1] = { title = i .. ". " .. colored(x), quality = 1, noWish = true, icon = I .. "Achievement_Level_60",
            sub = string.format(FrEn("%d hauts faits", "%d achievements"), x.n or 0), right = int(x.p) .. " pts", rightColor = i == 1 and GOLD or nil }
        end
      end
    end
    if ns.AchievementRanking then ranks(FrEn("Classement de la guilde", "Guild ranking"), ns:AchievementRanking(true)); ranks(FrEn("Joueurs de l'addon croisés", "Addon players you met"), ns:AchievementRanking(false)) end
    showRows(list, FrEn("Personne à classer pour l'instant.", "Nobody to rank yet."))
    return
  end
  -- Une catégorie : filtre, puis obtenus et à faire
  ns._ToolChoice(1, "Afficher", { { "all", FrEn("Tous", "All") }, { "done", FrEn("Obtenus", "Earned") }, { "todo", FrEn("À faire", "To do") } }, filter,
    function(v) filter = v; resetScroll(); ns:ShowHub(cat[1]) end)
  local g, done, todo = got(), {}, {}
  for _, a in ipairs(ns.ACHIEVEMENTS or {}) do
    if catOf(a) == cat then if g[a.id] then done[#done + 1] = a else todo[#todo + 1] = a end end
  end
  table.sort(done, function(x, y) return g[x.id] > g[y.id] end)
  hub.pageSub:SetText(string.format(FrEn("%d obtenus sur %d dans cette catégorie.", "%d of %d earned in this category."), #done, #done + #todo))
  if filter ~= "done" and #todo > 0 then
    list[#list + 1] = { header = FrEn("À faire", "To do"), count = #todo }
    for _, a in ipairs(todo) do list[#list + 1] = row(a) end
  end
  if filter ~= "todo" and #done > 0 then
    list[#list + 1] = { header = FrEn("Obtenus", "Earned"), count = #done }
    for _, a in ipairs(done) do list[#list + 1] = row(a, g[a.id]) end
  end
  showRows(list, FrEn("Rien ici avec ce filtre.", "Nothing here with this filter."))
end
end)
