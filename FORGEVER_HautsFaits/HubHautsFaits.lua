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
    return {}, FrEn("Les hauts faits sont coupés. Allume-les dans Réglages › Hauts faits : ceux déjà faits sont notés tout de suite, les suivants s'annoncent comme dans le jeu.",
      "Achievements are off. Turn them on in Settings › Achievements: what you already did is noted at once, the next ones pop up like in the game.")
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
  for i, a in ipairs(ns.ACHIEVEMENTS or {}) do if not ns.AchForMe or ns.AchForMe(a) then order[#order + 1] = a; at[a] = i end end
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
-- Section « Hauts faits » de la fenêtre, dans le menu du personnage : la collection d'origine de WoW recréée par
-- FORGEVER (HautsFaitsData.lua, demandée le 19/12/2026 : « l'ancien système de haut fait que les joueurs adoraient
-- collectionner »), rangée comme la fenêtre d'origine : résumé, une entrée par catégorie, étapes FORGEVER, classements.
-- Les défis du jeu (Héritage) sont dans leur module, FORGEVER_Heritage.
---------------------------------------------------------------------------
local I = "Interface\\Icons\\"
local CAT_ICON = { general = "Achievement_Level_60", quetes = "Achievement_Quests_Completed_08", exploration = "Achievement_Zone_EasternKingdoms_01",
  jcj = "Achievement_BG_winWSG", donjons = "Achievement_Boss_Onyxia", metiers = "INV_Misc_Note_01", reputation = "Achievement_Reputation_01",
  exploits = "Achievement_PVP_A_14" }
local NAV = {
  { "ach:summary", "Hauts faits", I .. "Achievement_Level_60" },
}
for _, c in ipairs(ns.ACH_CATS or {}) do
  NAV[#NAV + 1] = { "ach:cat:" .. c.key, ns.FrEn(c.n[1], c.n[2]), I .. (CAT_ICON[c.key] or "Achievement_Level_60") }
end
NAV[#NAV + 1] = { "ach:forgever", "Étapes FORGEVER", I .. "INV_Misc_PocketWatch_01" }
NAV[#NAV + 1] = { "ach:rank", "Classements", I .. "INV_Misc_Trophy_03" }
ns.ACH_NAV = NAV
if ns.AddHubSection then
  ns.AddHubSection({ key = "ach", label = "Hauts faits", icon = I .. "Achievement_Level_60", page = "achievements", prefix = "ach:", nav = NAV,
    inPerso = true, first = "ach:summary", desc = "La collection d'origine, faits et à faire" })
end

ns.DeferModule("any", function()
if not ns.HubEnv then return end
if setfenv then setfenv(1, ns.HubEnv) end
local FrEn = ns.FrEn
local GOLD, GREY = { 1, 0.82, 0.3 }, { 0.55, 0.55, 0.55 }
local int, colored = ns.NumOrDash, ns.ClassColoredName
local filter = "all" -- tous · obtenus · à faire
-- Sous-parties d'une catégorie, dans l'ordre de la fenêtre d'origine
local SUBS = {
  jcj = { { nil, nil }, { "av", { "Vallée d'Alterac", "Alterac Valley" } }, { "ab", { "Bassin Arathi", "Arathi Basin" } },
    { "wsg", { "Goulet des Chanteguerres", "Warsong Gulch" } }, { "ds", { "Îles des Sombrelances", "Darkspear Islands" } } },
  exploration = { { nil, nil }, { "ek", { "Royaumes de l'Est", "Eastern Kingdoms" } }, { "kal", { "Kalimdor", "Kalimdor" } } },
  donjons = { { "donjon", { "Donjons", "Dungeons" } }, { "raid", { "Raids", "Raids" } } },
  metiers = { { nil, nil }, { "cuisine", { "Cuisine", "Cooking" } }, { "peche", { "Pêche", "Fishing" } }, { "secourisme", { "Secourisme", "First Aid" } } },
  exploits = { { nil, nil }, { "rang", { "Titres JcJ", "PvP titles" } } },
}
local function got() local c = ns.ConfortChar() or {}; return type(c.ach) == "table" and c.ach or {} end
local function prog(a)
  if not a.prog then return nil end
  local ok, v, goal = pcall(a.prog)
  if ok and ns.isNum(v) and ns.isNum(goal) and goal > 0 then return math.min(v, goal), goal end
end
local function row(a, when)
  local v, goal
  if not when then v, goal = prog(a) end
  return { title = a.name, titleColor = when and GOLD or GREY, quality = 1, noWish = true, icon = a.icon, sub = a.desc,
    right = a.points > 0 and (a.points .. " pts") or "", rightColor = when and GOLD or GREY,
    right2 = when and date(FrEn("obtenu le %d/%m/%Y", "earned %m/%d/%Y"), when) or (ns.AchSoon and ns.AchSoon(a) and FrEn("à venir sur Forever", "coming to Forever")) or (v and goal > 1 and (int(v) .. " / " .. int(goal)) or FrEn("à faire", "to do")),
    pct = not when and v and v > 0 and goal > 1 and (v / goal * 100) or nil, barColor = GOLD, offline = not when or nil }
end
local function inCat(key)
  local out = {}
  for _, a in ipairs(ns.ACHIEVEMENTS or {}) do if a.cat == key and ns.AchForMe(a) then out[#out + 1] = a end end
  return out
end
-- Comptés : sans ceux qui ne sont pas encore sur Forever (sauf déjà obtenus)
local function counted(items, g)
  local d, all = 0, 0
  for _, a in ipairs(items) do
    if g[a.id] then d, all = d + 1, all + 1 elseif not (ns.AchSoon and ns.AchSoon(a)) then all = all + 1 end
  end
  return d, all
end
local function matches(a, q) return q == "" or ns.Fold(a.name):find(q, 1, true) or ns.Fold(a.desc or ""):find(q, 1, true) end
-- Liste d'une catégorie : à faire d'abord (dans l'ordre de la collection), puis obtenus (les plus récents d'abord)
local function catRows(key, list, q)
  local g, items = got(), inCat(key)
  local doneN, allN = counted(items, g)
  local function section(sub, title)
    local todo, done = {}, {}
    for _, a in ipairs(items) do
      if a.sub == sub and matches(a, q) then if g[a.id] then done[#done + 1] = a else todo[#todo + 1] = a end end
    end
    table.sort(done, function(x, y) return g[x.id] > g[y.id] end)
    local show = {}
    if filter ~= "done" then for _, a in ipairs(todo) do show[#show + 1] = row(a) end end
    if filter ~= "todo" then for _, a in ipairs(done) do show[#show + 1] = row(a, g[a.id]) end end
    if #show == 0 then return end
    local fold = "achc" .. key .. (sub or "")
    if title then list[#list + 1] = { header = FrEn(title[1], title[2]), count = #done .. " / " .. (#todo + #done), fold = fold } end
    if not (title and ns.HubFolded and ns.HubFolded(fold)) then for _, r in ipairs(show) do list[#list + 1] = r end end
  end
  for _, s in ipairs(SUBS[key] or { { nil, nil } }) do section(s[1], s[2]) end
  return doneN, allN
end
local function off()
  hub.pageSub:SetText(FrEn("La collection d'origine de WoW, suivie par FORGEVER : ce que tu as déjà fait compte tout de suite.", "WoW's original collection, tracked by FORGEVER: what you already did counts at once."))
  toolButton(1, "Allumer les hauts faits", 180, function() ns:SetConfort("achievements", true); pcall(ns.AchievementCheck, true); ns:ShowHub(hub.secView or "ach:summary") end, nil, "primary")
  showRows({}, FrEn("Les hauts faits sont coupés. Allume-les : ce que tu as déjà fait est noté tout de suite, les suivants s'annoncent comme dans le jeu.",
    "Achievements are off. Turn them on: what you already did is noted at once, the next ones pop up like in the game."))
end

PAGE_FUNCS.achievements = function()
  clearToolbar()
  local view = hub.secView or "ach:summary"
  local q = hub.query and ns.Fold(hub.query) or ""
  local list = {}
  local on = ns:ConfortOn("achievements")
  local filterTool = function(i)
    ns._ToolChoice(i, "Afficher", { { "all", FrEn("Tous", "All") }, { "done", FrEn("Obtenus", "Earned") }, { "todo", FrEn("À faire", "To do") } }, filter,
      function(v) filter = v; resetScroll(); ns:ShowHub(view) end)
  end
  local key = view:match("^ach:cat:(%a+)$")
  if key then
    local name
    for _, c in ipairs(ns.ACH_CATS or {}) do if c.key == key then name = FrEn(c.n[1], c.n[2]) end end
    hub.pageTitle:SetText(name or "Hauts faits")
    if not on then return off() end
    filterTool(1)
    local doneN, all = catRows(key, list, q)
    hub.pageSub:SetText(string.format(FrEn((doneN or 0) > 1 and "%d obtenus sur %d." or "%d obtenu sur %d.", "%d of %d earned."), doneN or 0, all or 0))
    showRows(list, FrEn("Rien ici avec ce filtre.", "Nothing here with this filter."))
    return
  end
  if view == "ach:forgever" then
    hub.pageTitle:SetText("Étapes FORGEVER")
    if not on then return off() end
    filterTool(1)
    hub.pageSub:SetText(FrEn("Des étapes en plus de la collection d'origine : donjons, clés, accès aux raids, champs de bataille, or.", "Milestones on top of the original collection: dungeons, keys, raid access, battlegrounds, gold."))
    local doneN, all = catRows("forgever", list, q)
    showRows(list, FrEn("Rien ici avec ce filtre.", "Nothing here with this filter."))
    return
  end
  if view == "ach:rank" then
    hub.pageTitle:SetText("Classements")
    hub.pageSub:SetText(FrEn("Points de hauts faits : ta guilde, et les joueurs de l'addon croisés en groupe ou en champ de bataille.", "Achievement points: your guild, and the addon players you met in groups or battlegrounds."))
    if not on then return off() end
    local function ranks(header, rows)
      list[#list + 1] = { header = header }
      for i, x in ipairs(rows) do
        if i <= 15 or x.me then
          list[#list + 1] = { title = i .. ". " .. colored(x), quality = 1, noWish = true, icon = I .. "Achievement_Level_60",
            sub = string.format(FrEn("%d hauts faits", "%d achievements"), x.n or 0), right = int(x.p) .. " pts", rightColor = i == 1 and GOLD or nil }
        end
      end
    end
    ranks(FrEn("Classement de la guilde", "Guild ranking"), ns:AchievementRanking(true))
    ranks(FrEn("Joueurs de l'addon croisés", "Addon players you met"), ns:AchievementRanking(false))
    showRows(list, FrEn("Personne à classer pour l'instant.", "Nobody to rank yet."))
    return
  end
  -- Résumé : points, avancement par catégorie, derniers obtenus
  hub.pageTitle:SetText("Hauts faits")
  if not on then return off() end
  local p, n, total = ns.AchievementTotals()
  hub.pageSub:SetText(FrEn("La collection d'origine de WoW, par catégorie dans le menu. Ceux obtenus en or avec leur date, les autres en gris avec leur avancement.",
    "WoW's original collection, by category in the menu. Earned ones in gold with their date, the rest in grey with their progress."))
  list[#list + 1] = { header = FrEn("Avancement", "Progress") }
  list[#list + 1] = { title = string.format(FrEn(n > 1 and "%d hauts faits obtenus sur %d" or "%d haut fait obtenu sur %d", "%d of %d achievements earned"), n, total), titleColor = GOLD, quality = 1, noWish = true,
    icon = I .. "Achievement_Level_60", sub = string.format(FrEn("%d points", "%d points"), p), right = string.format("%d %%", total > 0 and math.floor(n / total * 100) or 0),
    pct = total > 0 and n / total * 100 or nil, barColor = GOLD }
  local g = got()
  local cats = {}
  for _, c in ipairs(ns.ACH_CATS or {}) do cats[#cats + 1] = { key = c.key, name = FrEn(c.n[1], c.n[2]) } end
  cats[#cats + 1] = { key = "forgever", name = "Étapes FORGEVER", view = "ach:forgever" }
  for _, c in ipairs(cats) do
    local d, n = counted(inCat(c.key), g)
    if n > 0 then
      list[#list + 1] = { title = c.name, quality = 1, noWish = true, icon = I .. (CAT_ICON[c.key] or "INV_Misc_PocketWatch_01"), sub = d .. " / " .. n,
        right = string.format("%d %%", math.floor(d / n * 100)), pct = d > 0 and d / n * 100 or nil, barColor = GOLD,
        onClick = function() ns:ShowHub(c.view or ("ach:cat:" .. c.key)) end }
    end
  end
  local recent = {}
  for _, a in ipairs(ns.ACHIEVEMENTS or {}) do if g[a.id] and ns.AchForMe(a) then recent[#recent + 1] = a end end
  table.sort(recent, function(x, y) return g[x.id] > g[y.id] end)
  if #recent > 0 then list[#list + 1] = { header = FrEn("Derniers obtenus", "Recently earned") } end
  for i = 1, math.min(8, #recent) do list[#list + 1] = row(recent[i], g[recent[i].id]) end
  showRows(list)
end
end)
