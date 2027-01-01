local ADDON, ns = "FORGEVER", FORGEVER_NS -- (module Héritage : la table partagée de FORGEVER, Data.lua)

---------------------------------------------------------------------------
-- FORGEVER — Héritage : les défis du jeu (« Défis hérités », système Legacy de Forever) et leurs points, gardés tels
-- quels (19/12/2026 : « garder les points d'héritage mais faire un guide d'évolution pour aider à obtenir les points,
-- complet »). Lus par les fonctions du jeu, comme sa propre fenêtre (Blizzard_LegacySystem, interface de Forever) :
-- GetCategoryList, GetCategoryInfo, GetCategoryNumAchievements, GetAchievementInfo, critères, statistiques ; points d'un
-- défi : C_Traits.GetTraitCurrencyForAchievement ; parcours : C_MajorFactions (faction 2802). Liste de référence : table
-- Achievement du client (wago.tools, produit wowf, build 1.60.1.71542) : exploration de chaque zone, classes, métiers,
-- donjons, raids, aventure, rangs et réputations JcJ, Champ d'honneur. Menu : résumé, guide d'évolution, une entrée par
-- grande catégorie du jeu, statistiques. La collection d'origine est dans le module Hauts faits.
---------------------------------------------------------------------------
local I = "Interface\\Icons\\"
local NAV = {}
ns.HER_NAV = NAV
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
ns.HerTopCategories = topCats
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
  NAV[#NAV + 1] = { "her:summary", "Héritage", I .. "Achievement_Level_60" }
  NAV[#NAV + 1] = { "her:guide", "Guide d'évolution", I .. "INV_Misc_Map_01" }
  for _, c in ipairs(topCats()) do NAV[#NAV + 1] = { "her:cat:" .. c.id, (c.name == "Joueur contre Joueur" or c.name == "Player vs. Player") and ns.FrEn("PvP", "PvP") or c.name, catIcon(c.id), title = (c.name == "Joueur contre Joueur" or c.name == "Player vs. Player") and "PvP" or c.name } end
  -- (les statistiques : une seule page, HubStatistiques.lua)
end
refreshNav()
if ns.AddHubSection then
  -- (une entrée du menu du personnage, ses catégories dans le titre de la page, 19/12/2026)
  ns.AddHubSection({ key = "her", label = "Héritage", icon = I .. "INV_Crown_01", page = "heritage", prefix = "her:", nav = NAV, refresh = refreshNav,
    inPerso = true, first = "her:summary", desc = "Les défis du jeu et leur guide" })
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
ns._LegacyPoints = legacyPoints
-- Un haut fait : les points d'héritage valent pour tout le compte (audit du 19/12/2026) : obtenu sur un autre personnage
-- = obtenu, avec une mention
local function info(cat, i)
  local id, name, points, completed, month, day, year, desc, flags, icon, reward, isGuild, byMe = call(GetAchievementInfo, cat, i)
  if not id then return nil end
  local done = completed and true or false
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
-- Ceux que la fenêtre du jeu montre (sans « tout inclure » : les cachés restent cachés)
local function catAll(cat)
  local out = {}
  local n = call(rawget(_G, "GetCategoryNumAchievements"), cat) or 0
  for i = 1, n do
    local a = info(cat, i)
    if a then out[#out + 1] = a end
  end
  return out
end
local function children(id)
  local out = {}
  for _, c in ipairs(call(GetCategoryList) or {}) do local _, p = catInfo(c); if p == id then out[#out + 1] = c end end
  return out
end
local function matches(a, q) return q == "" or ns.Fold(a.name or ""):find(q, 1, true) or ns.Fold(a.desc or ""):find(q, 1, true) end

local function missing(crit)
  local out = {}
  for _, c in ipairs(crit or {}) do if not c.ok and ns.isStr(c.s) and c.s ~= "" then out[#out + 1] = c.s end end
  return out
end
local function short(names, n)
  if #names <= n then return table.concat(names, ", ") end
  local t = {}
  for i = 1, n do t[i] = names[i] end
  -- (« … et 1 autres », capture du 29/12/2026 : au singulier quand il n'en reste qu'un)
  local more = #names - n
  return table.concat(t, ", ") .. (more == 1 and FrEn(" et 1 autre", " and 1 more") or string.format(FrEn(" et %d autres", " and %d more"), more))
end
ns._HeritageShort = short -- (tests)

-- Un lieu : le repère du jeu et la flèche
local function goTo(at)
  if not ns:ConfortOn("arrow") then ns:SetConfort("arrow", true) end
  if ns.GoTo(at.map, at.x, at.y, at.label, nil, true) then ns.Notice(string.format(FrEn("En route : %s.", "On your way: %s."), at.label or "?"), true) end
end
-- Nom d'un donjon ou d'un raid dans un défi : sa page s'ouvre d'un clic
local function openInstance(zid) hub.instSel, hub.instTab, hub.instBoss = zid, "boss", false; ns:ShowHub("instances") end
local instOf
local function goInstance(name)
  if not (ns.InstanceList and ns.PageOn("instances")) then return nil end
  if not instOf then
    instOf = {}
    for _, x in ipairs(ns:InstanceList()) do if ns.isStr(x.name) then instOf[ns.Fold(x.name)] = x.zid end end
  end
  -- (le jeu écrit « Monastère Écarlate : cimetière » et « Haches-Tripes – Est », nos ailes « Monastère écarlate – Cimetière »)
  local key = ns.Fold((tostring(name):gsub("\194\160", " ")))
  local zid = instOf[key] or instOf[(key:gsub("%s*:%s*", " – "):gsub("haches%-tripes", "hache-tripes"):gsub("tripes%s*–%s*", "tripes – "))]
  return zid and function() openInstance(zid) end or nil
end
-- Défis « être exalté » des champs de bataille : où en est ta réputation
local PVP_REP = { { "alterac", { 729, 730 } }, { "arathi", { 510, 509 } }, { "chanteguerre", { 889, 890 } }, { "warsong", { 889, 890 } }, { "sombrelance", { 2798, 2799 } }, { "darkspear", { 2798, 2799 } } }
local function repText(a)
  local t = ns.Fold((a.name or "") .. " " .. (a.desc or ""))
  if not (t:find("exalt", 1, true) and ns.RepStatus and ns.REP_CATALOG) then return nil end
  local side = UnitFactionGroup and UnitFactionGroup("player") == "Alliance" and 2 or 1
  for _, x in ipairs(PVP_REP) do
    if t:find(x[1], 1, true) then
      for _, f in ipairs(ns.REP_CATALOG) do
        if f.id == x[2][side] then
          local st, _, cur, max = ns:RepStatus(f)
          local label = st and ns.REP_RANKS and ns.REP_RANKS[st] and ns.Tr(ns.REP_RANKS[st])
          return label and label .. (cur and (max or 0) > 0 and " · " .. int(cur) .. " / " .. int(max) or "") or nil
        end
      end
    end
  end
end
ns._HerRepText = repText -- (tests)
local followRow -- (plus bas : « Suivre à l'écran »)
local few = false -- (quatre défis au plus dans la catégorie : ceux qui restent à faire sont dépliés)
local function achRow(a, list)
  local v, goal, crit
  if not a.done then v, goal, crit = progress(a.id) end
  local sub = a.desc
  -- Commencé : ce qui reste, à la place de « Terminer les donjons listés ci-dessous »
  local rest = v and goal and goal > 1 and v > 0 and missing(crit) or {}
  if #rest > 0 then sub = FrEn("Reste : ", "Left: ") .. short(rest, 4) end
  local standing = not a.done and repText(a) or nil
  if standing then sub = sub .. "  ·  |cffffd133" .. FrEn("tu es ", "you are ") .. standing .. "|r" end
  if a.other then sub = sub .. "  ·  " .. FrEn("obtenu sur un autre personnage", "earned on another character") end
  local key = a.id
  local shown = open[key]
  if shown == nil then shown = few and not a.done end
  list[#list + 1] = { title = a.name, titleColor = a.done and GOLD or GREY, quality = 1, noWish = true, icon = a.icon, sub = sub,
    right = a.points and ("+" .. a.points) or "", rightColor = a.done and GOLD or GREY,
    right2 = a.done and (FrEn("obtenu le ", "earned ") .. (a.date or "")) or (v and goal and (goal > 1 and (int(v) .. " / " .. int(goal)) or FrEn("à faire", "to do")) or FrEn("à faire", "to do")),
    pct = (not a.done and v and goal and goal > 0 and v > 0) and (v / goal * 100) or nil, barColor = GOLD, offline = not a.done or nil,
    onClick = function() open[key] = not shown; ns:ShowHub(hub.secView) end,
    tip = a.reward and a.reward ~= "" and a.reward or nil }
  -- Déplié : ses critères, cochés ou non (comme la fiche du haut fait dans le jeu)
  if shown then
    if not crit then _, _, crit = progress(a.id) end
    followRow(list, a)
    -- (un lieu à découvrir : un clic y mène)
    local at = {}
    local r = not a.done and ns.HER_PLACES and ns.HER_PLACES[a.id] and ns.HerSteps and ns.HerSteps(a.id)
    for _, s in ipairs(r and r.steps or {}) do if s.place then at[s.place] = s.at end end
    for _, c in ipairs(crit or {}) do
      if ns.isStr(c.s) and c.s ~= "" and c.s ~= a.name then
        local go = not c.ok and goInstance(c.s) or nil
        local lieu = not c.ok and at[c.s] or nil
        list[#list + 1] = { title = (c.ok and "|cff59ff73✓|r " or "") .. c.s, titleColor = c.ok and GREEN or GREY, quality = 1, noWish = true, indent = 26,
          icon = c.ok and "Interface\\RaidFrame\\ReadyCheck-Ready" or (go or lieu) and "Interface\\Icons\\INV_Misc_Map_01" or "Interface\\Icons\\INV_Misc_Note_01",
          onClick = go or lieu and function() goTo(lieu) end or nil, tip = go and "Clic : boss et butin" or lieu and FrEn("Clic : la flèche t'y mène", "Click: the arrow takes you there") or nil,
          right2 = go and ns.Tr("Afficher ›") or lieu and FrEn("M'y emmener ›", "Take me there ›") or (c.bar or (ns.isNum(c.req) and c.req > 1)) and ns.isNum(c.q) and (int(c.q) .. " / " .. int(c.req)) or nil }
      end
    end
  end
end

local function gameCategory(cat, list, q)
  local doneN, all = 0, 0
  local function section(id, title)
    local items = catAll(id)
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
      if title then list[#list + 1] = { header = title, count = #done .. " / " .. (#todo + #done), fold = "her" .. id } end
      if not (title and ns.HubFolded and ns.HubFolded("her" .. id)) then for _, a in ipairs(show) do achRow(a, list) end end
    end
  end
  local function count(id) local n = #catAll(id); for _, c in ipairs(children(id)) do n = n + count(c) end return n end
  few = count(cat) <= 4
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
  local doneN, all, pts, per = 0, 0, 0, {}
  local function count(id, top)
    for _, a in ipairs(catAll(id)) do
      all = all + 1; per[top].all = per[top].all + 1
      if a.done then doneN = doneN + 1; per[top].done = per[top].done + 1; pts = pts + (a.points or 0) end
    end
    for _, c in ipairs(children(id)) do count(c, top) end
  end
  for _, c in ipairs(topCats()) do per[c.id] = { done = 0, all = 0, name = c.name }; count(c.id, c.id) end
  return doneN, all, pts, per
end

-- (pour l'accueil : défis obtenus, défis en tout, points obtenus, points qui restent)
function ns.HeritageTotals()
  local doneN, all, pts = totals()
  local left = 0
  local function rest(id)
    for _, a in ipairs(catAll(id)) do if not a.done then left = left + (a.points or 0) end end
    for _, c in ipairs(children(id)) do rest(c) end
  end
  for _, c in ipairs(topCats()) do rest(c.id) end
  return doneN, all, pts, left
end

local function summary(list)
  local doneN, all, pts, per = totals()
  list[#list + 1] = { header = FrEn("Avancement", "Progress") }
  for _, c in ipairs(topCats()) do
    local p = per[c.id]
    if p and p.all > 0 then
      list[#list + 1] = { title = c.name, quality = 1, noWish = true, icon = catIcon(c.id), sub = p.done == p.all and FrEn("Tout est obtenu", "All earned") or ns.N(p.all - p.done, FrEn("défi à faire", "challenge to do"), FrEn("défis à faire", "challenges to do")),
        right = p.done .. " / " .. p.all, right2 = string.format("%d %%", math.floor(p.done / p.all * 100)), pct = p.done > 0 and p.done / p.all * 100 or nil, barColor = GOLD,
        onClick = function() ns:ShowHub("her:cat:" .. c.id) end }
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

---------------------------------------------------------------------------
-- Guide d'évolution (demandé le 19/12/2026 : « faire un guide d'évolution pour aider à obtenir les points, complet ») :
-- chaque défi pas encore obtenu, avec ses points, où tu en es et quoi faire. Rangé par catégorie, les plus proches
-- d'abord ; clic : le détail (ce qui manque, les conseils). Catégories : constantes du jeu (LegacyConsts,
-- Blizzard_APIDocumentationGenerated/LegacyConstantsDocumentation.lua) et table Achievement_Category du client
-- (wago.tools, wowf 1.60.1.71542).
---------------------------------------------------------------------------
local CLASS_CAT, PROF_CAT, BG_REP = ns.HER_CLASS_CAT or {}, ns.HER_PROF_CAT or {}, ns.HER_BG_REP or {} -- (Suivi.lua)
local EXPLO = { [14777] = true, [14778] = true }
local KIND_OF = { [15593] = "dung", [15594] = "raid", [15596] = "adv", [15597] = "rank", [15598] = "rep", [15620] = "season" }
local REACTION = { FrEn("Détesté", "Hated"), FrEn("Hostile", "Hostile"), FrEn("Inamical", "Unfriendly"), FrEn("Neutre", "Neutral"),
  FrEn("Amical", "Friendly"), FrEn("Honoré", "Honored"), FrEn("Révéré", "Revered"), FrEn("Exalté", "Exalted") }

-- Niveaux d'une zone, d'après son nom dans le défi (cartes des deux continents du jeu)
local zoneMaps
local function zoneLevels(achName)
  if not zoneMaps then
    zoneMaps = {}
    local M = rawget(_G, "C_Map")
    for _, cont in ipairs({ 1414, 1415 }) do
      local kids = M and M.GetMapChildrenInfo and call(M.GetMapChildrenInfo, cont, 3) or {}
      for _, k in ipairs(type(kids) == "table" and kids or {}) do if ns.isStr(k.name) then zoneMaps[#zoneMaps + 1] = { f = ns.Fold(k.name), id = k.mapID } end end
    end
    table.sort(zoneMaps, function(a, b) return #a.f > #b.f end)
  end
  local f = ns.Fold(achName or "")
  for _, z in ipairs(zoneMaps) do
    if f:find(z.f, 1, true) and ns.ZoneLevels then return ns.ZoneLevels(z.id) end
  end
end
-- Donjon de FORGEVER (niveaux, joueurs) d'après son nom
local function instanceInfo(name)
  local f = ns.Fold(name or ""):gsub("^l[ae'’] ?", ""):gsub("^les ", "")
  for _, d in pairs(ns.INSTANCE_INFO or {}) do
    local g = ns.Fold(ns.Tr(d[4]) or d[4]):gsub("^l[ae'’] ?", ""):gsub("^les ", "")
    if g == f or ns.Fold(d[4]):gsub("^l[ae'’] ?", ""):gsub("^les ", "") == f then return d end
  end
end
local function myChars(class)
  local best
  for name, r in pairs(ns.MyChars and ns:MyChars() or {}) do
    if type(r) == "table" and r.class == class and ns.isNum(r.level) and (not best or r.level > best.level) then best = { name = ns.FirstName(name), level = r.level } end
  end
  return best
end
local function myProf(skillLine)
  for _, p in ipairs(ns.MyProfessions and ns:MyProfessions() or {}) do if p.skillLine == skillLine then return p end end
end
local function repText(f)
  local R = rawget(_G, "C_Reputation")
  local d = R and R.GetFactionDataByID and call(R.GetFactionDataByID, f)
  if type(d) ~= "table" or not ns.isNum(d.reaction) then return nil end
  local txt = REACTION[d.reaction] or ""
  if ns.isNum(d.currentStanding) and ns.isNum(d.currentReactionThreshold) and ns.isNum(d.nextReactionThreshold) and d.nextReactionThreshold > d.currentReactionThreshold then
    txt = txt .. string.format(" · %s / %s", int(d.currentStanding - d.currentReactionThreshold), int(d.nextReactionThreshold - d.currentReactionThreshold))
  end
  return (d.name and (d.name .. " : ") or "") .. txt, d.reaction
end

-- Les catégories dont la ligne courte se suffit : pas besoin des étapes de Suivi.lua
local function line_known(cat) return EXPLO[cat] or CLASS_CAT[cat] or PROF_CAT[cat] or (KIND_OF[cat] and KIND_OF[cat] ~= "adv") end

-- Ce qu'il faut faire pour un défi : ligne courte, conseils (dépliés), avancement 0…1
local function howTo(a, cat, crit, v, goal)
  local tips, line, brief = {}, nil, nil -- (brief : sans les noms, pour la fiche étroite du haut)
  local ratio = (v and goal and goal > 0) and math.min(1, v / goal) or 0
  local miss = missing(crit)
  if EXPLO[cat] then
    local lo, hi = zoneLevels(a.name)
    line = (lo and string.format(FrEn("Zone de niveau %s · ", "Level %s zone · "), lo == hi and lo or (lo .. "-" .. hi)) or "")
      .. (#miss > 0 and (ns.N(#miss, "lieu à découvrir", "lieux à découvrir") .. " : " .. short(miss, 3)) or FrEn("Parcours la zone pour lever le voile de la carte.", "Travel the zone to lift the map's veil."))
    if #miss > 0 then brief = ns.N(#miss, "lieu à découvrir", "lieux à découvrir") end
    tips[#tips + 1] = FrEn("Un lieu se découvre en y passant : la carte du monde montre les parties encore voilées.", "A place is found by going there: the world map shows the parts still veiled.")
  elseif CLASS_CAT[cat] then
    local cls = CLASS_CAT[cat]
    local need = tonumber((a.desc or ""):match("(%d+)")) or 60
    local b = myChars(cls)
    local cname = ((LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[cls]) or cls):lower()
    if b then
      ratio = math.min(1, b.level / need)
      line = string.format(FrEn("%s, ton %s, est niveau %d sur %d.", "%s, your %s, is level %d of %d."), b.name, cname, b.level, need)
    else
      line = string.format(FrEn("Crée un personnage %s et monte-le au niveau %d.", "Create a %s and level it to %d."), cname, need)
    end
    tips[#tips + 1] = FrEn("Compte pour tout ton compte : un seul personnage de cette classe suffit, la première fois qu'il atteint ce niveau.", "Counts for your whole account: one character of this class is enough, the first time it reaches this level.")
  elseif PROF_CAT[cat] then
    local need = tonumber((a.desc or ""):match("(%d+)")) or 300
    local p = myProf(PROF_CAT[cat])
    if p then
      ratio = math.min(1, p.rank / need)
      line = string.format(FrEn("%s : %d / %d.", "%s: %d / %d."), p.name, p.rank, need)
    elseif v and goal and v > 0 then
      line = string.format(FrEn("Meilleur niveau sur ton compte : %d / %d.", "Best level on your account: %d / %d."), v, goal)
    else
      line = FrEn("Apprends ce métier chez un maître de ton camp, puis monte-le.", "Learn this profession from a trainer of your faction, then raise it.")
    end
    if need >= 300 then tips[#tips + 1] = FrEn("De 225 à 300 : le rang d'artisan s'apprend chez un maître artisan, à partir du niveau 35.", "225 to 300: the Artisan rank is learned from an artisan trainer, from level 35.")
    elseif need >= 225 then tips[#tips + 1] = FrEn("De 150 à 225 : le rang d'expert s'apprend chez un maître, à partir du niveau 20.", "150 to 225: the Expert rank is learned from a trainer, from level 20.") end
    if ns.PlanGuideToggle then tips[#tips + 1] = FrEn("Ton guide de métier (Alt + clic sur le bouton de la minicarte) donne quoi fabriquer à chaque palier.", "Your profession guide (Alt + click the minimap button) tells what to craft at each step.") end
  elseif KIND_OF[cat] == "dung" or KIND_OF[cat] == "raid" then
    local parts = {}
    for _, m in ipairs(miss) do
      local d = instanceInfo(m)
      parts[#parts + 1] = d and string.format("%s (%d-%d)", m, d[1], d[2]) or m
    end
    line = #parts > 0 and (FrEn("Reste : ", "Left: ") .. short(parts, 3)) or a.desc
    if KIND_OF[cat] == "raid" then tips[#tips + 1] = FrEn("Les accès aux raids et leurs quêtes sont dans le guide (Ctrl + clic sur le bouton de la minicarte).", "Raid access and its quests are in the guide (Ctrl + click the minimap button).") end
  elseif KIND_OF[cat] == "rank" then
    local r = ns.PvPRank and ns:PvPRank() or 0
    local need = tonumber((a.name or ""):match("(%d+)")) or 14
    ratio = math.min(1, r / need)
    line = string.format(FrEn("Ton rang : %d sur %d.", "Your rank: %d of %d."), r, need)
    tips[#tips + 1] = FrEn("Chaque victoire en champ de bataille donne 150 points de rang, une défaite 35 ; la vallée d'Alterac n'en donne pas.",
      "Each battleground win gives 150 rank points, a loss 35; Alterac Valley gives none.")
    tips[#tips + 1] = FrEn("La page PvP montre ta progression de la semaine.", "The PvP page shows your week's progress.")
  elseif KIND_OF[cat] == "rep" then
    local pair = BG_REP[a.id]
    local horde = UnitFactionGroup and UnitFactionGroup("player") == "Horde"
    local f = pair and (horde and pair[1] or pair[2])
    local txt, reaction = nil, nil
    if f then txt, reaction = repText(f) end
    if reaction then ratio = math.min(1, (reaction - 4) / 4) end
    line = txt or a.desc
    tips[#tips + 1] = FrEn("Chaque partie de ce champ de bataille rapporte de la réputation auprès de ta faction, davantage en gagnant.", "Each game of this battleground earns reputation with your faction, more when you win.")
  elseif KIND_OF[cat] == "season" then
    line = #miss > 0 and (FrEn("Reste : ", "Left: ") .. short(miss, 2)) or a.desc
    tips[#tips + 1] = FrEn("Quêtes de la semaine du Champ d'honneur : Wizzik Dustfizz, à Gadgetzan, au niveau 60.", "Field of Honor weekly quests: Wizzik Dustfizz in Gadgetzan, at level 60.")
  else
    line = #miss > 0 and (FrEn("Étape suivante : ", "Next step: ") .. miss[1]) or a.desc
  end
  -- (un défi fait d'autres défis : la zone du moment ; la suite de quêtes de Valthalak : son étape)
  local r = not line_known(cat) and ns.HerSteps and ns.HerSteps(a.id, cat)
  if r and r.zones and r.zones > 0 and r.steps[1] then
    local s = r.steps[1]
    line = ns.N(r.zones, FrEn("zone à finir", "zone to finish"), FrEn("zones à finir", "zones to finish")) .. FrEn(" · maintenant : ", " · now: ") .. string.format("%s (%d/%d)", s.text, s.cur or 0, s.need or 0)
    brief = ns.N(r.zones, FrEn("zone à finir", "zone to finish"), FrEn("zones à finir", "zones to finish"))
  elseif r and r.count and (a.id == 62054 or a.id == 64014) then
    local now = r.steps[1] and r.steps[1].need and r.steps[2] or r.steps[1]
    local d, n = r.count:match("(%d+)/(%d+)")
    line = string.format(FrEn("Suite de quêtes, %s étapes sur %s", "Quest chain, %s of %s steps"), d or "0", n or "0") .. (now and (" · " .. now.text) or "")
    ratio = tonumber(n or 0) > 0 and tonumber(d) / tonumber(n) or ratio
  end
  return line, tips, ratio, brief
end

local guideOpen = {}
function ns.HerUnfold(id) guideOpen[id] = true end -- (clic droit sur l'objectif à l'écran : le défi déplié dans le guide)
-- Tous les défis à faire, rangés par catégorie : { catégorie = { name, items } }, l'ordre, les points à gagner, leur nombre,
-- et les plus avancés toutes catégories confondues (cinq au plus)
local function gather(q)
  local groups, gain, left = {}, 0, 0
  local function collect(id, top, topName)
    for _, a in ipairs(catAll(id)) do
      if not a.done and matches(a, q) then
        local v, goal, crit = progress(a.id)
        local line, tips, ratio, brief = howTo(a, id, crit, v, goal)
        local g = groups[top] or { name = topName, items = {} }
        groups[top] = g
        g.items[#g.items + 1] = { a = a, cat = id, line = line, brief = brief, tips = tips, ratio = ratio or 0 }
        gain, left = gain + (a.points or 0), left + 1
      end
    end
    for _, c in ipairs(children(id)) do collect(c, top, topName) end
  end
  local order = {}
  for _, c in ipairs(topCats()) do order[#order + 1] = c.id; collect(c.id, c.id, c.name) end
  local best = {}
  for _, g in pairs(groups) do for _, it in ipairs(g.items) do if it.ratio > 0 and it.ratio < 1 then best[#best + 1] = it end end end
  table.sort(best, function(x, y) if x.ratio ~= y.ratio then return x.ratio > y.ratio end return x.a.id < y.a.id end)
  while #best > 5 do table.remove(best) end
  return groups, order, gain, left, best
end
-- Sous un défi déplié : le suivre à l'écran, puis ses étapes (Suivi.lua). Un clic sur une étape qui a un lieu y mène.
function followRow(list, a)
  if a.done or not (ns.HerCanFollow and ns.HerCanFollow()) then return end
  local on = ns.HerFollowed(a.id)
  list[#list + 1] = { title = on and FrEn("Ne plus suivre à l'écran", "Stop tracking on screen") or FrEn("Suivre à l'écran, sous tes quêtes", "Track on screen, under your quests"),
    titleColor = GOLD, quality = 1, noWish = true, indent = 26, icon = on and "Interface\\RaidFrame\\ReadyCheck-Ready" or "Interface\\Icons\\INV_Misc_Map_01",
    tip = on and FrEn("Clic : le retirer de tes objectifs", "Click: remove it from your goals") or FrEn("Ses étapes s'affichent sous tes quêtes ; un clic dessus lance la flèche.", "Its steps show under your quests; click them to start the arrow."),
    onClick = function() ns.HerToggle(a.id); ns:ShowHub(hub.secView) end }
end
local STEPS_MAX = 12
local function stepRows(list, id, cat)
  local r = ns.HerSteps and ns.HerSteps(id, cat)
  if not r then return end
  for i, s in ipairs(r.steps) do
    if i > STEPS_MAX then
      list[#list + 1] = { title = string.format(FrEn("et %d de plus", "and %d more"), #r.steps - STEPS_MAX), titleColor = GREY, quality = 1, noWish = true, indent = 26, icon = "Interface\\Icons\\INV_Misc_Note_01" }
      break
    end
    local inst = s.zid and ns.PageOn("instances")
    list[#list + 1] = { title = s.text, titleColor = s.done and GREEN or nil, quality = 1, noWish = true, indent = 26,
      icon = s.done and "Interface\\RaidFrame\\ReadyCheck-Ready" or (s.at or inst) and "Interface\\Icons\\INV_Misc_Map_01" or "Interface\\Icons\\INV_Misc_Note_01",
      right = s.need and (int(s.cur or 0) .. " / " .. int(s.need)) or nil, right2 = s.at and FrEn("M'y emmener ›", "Take me there ›") or nil,
      tip = s.at and (FrEn("Clic : la flèche t'y mène", "Click: the arrow takes you there") .. (inst and FrEn(" · clic droit : boss et butin", " · right-click: bosses and loot") or "")) or inst and "Clic : boss et butin" or nil,
      onClick = s.at and function() goTo(s.at) end or inst and function() openInstance(s.zid) end or nil,
      onRightClick = s.at and inst and function() openInstance(s.zid) end or nil }
  end
end
local function guideRow(list, it)
  local a, key = it.a, it.a.id
  list[#list + 1] = { title = a.name, quality = 1, noWish = true, icon = a.icon, sub = it.line,
    right = a.points and ("+" .. a.points) or "", rightColor = GOLD, right2 = it.ratio > 0 and string.format("%d %%", math.floor(it.ratio * 100)) or FrEn("à faire", "to do"),
    pct = it.ratio > 0 and it.ratio * 100 or nil, barColor = GOLD,
    onClick = function() guideOpen[key] = not guideOpen[key] or nil; ns:ShowHub("her:guide") end }
  if guideOpen[key] then
    followRow(list, a)
    stepRows(list, a.id, it.cat)
    for _, t in ipairs(it.tips) do list[#list + 1] = { title = t, quality = 1, noWish = true, indent = 26, titleColor = GREY, icon = "Interface\\RaidFrame\\ReadyCheck-Waiting" } end
  end
end
local function guide(list, q)
  local groups, order, gain, left, best = gather(q)
  -- (les mieux avancés étaient noyés sous vingt-quatre personnages à créer)
  local top5 = {}
  if #best > 0 then
    list[#list + 1] = { header = FrEn("Les plus proches de la fin", "Closest to done"), count = #best }
    for _, it in ipairs(best) do top5[it] = true; guideRow(list, it) end
  end
  for _, top in ipairs(order) do
    local g = groups[top]
    if g then
      for i = #g.items, 1, -1 do if top5[g.items[i]] then table.remove(g.items, i) end end -- (déjà en tête)
    end
    if g and #g.items > 0 then
      table.sort(g.items, function(x, y) if x.ratio ~= y.ratio then return x.ratio > y.ratio end if (x.a.points or 0) ~= (y.a.points or 0) then return (x.a.points or 0) < (y.a.points or 0) end return x.a.id < y.a.id end)
      local pts = 0
      for _, it in ipairs(g.items) do pts = pts + (it.a.points or 0) end
      local fold = "herg" .. top
      list[#list + 1] = { header = g.name, count = ns.N(#g.items, "défi", "défis") .. (pts > 0 and string.format(FrEn(" · %d points", " · %d points"), pts) or ""), fold = fold }
      if not ns.HubFolded(fold) then
        for _, it in ipairs(g.items) do guideRow(list, it) end
      end
    end
  end
  return left, gain, best
end

-- Parcours Héritage : tes points (niveau de la faction du parcours), le total possible, les prochaines récompenses
local function track(list, head)
  local MF, TR, K = rawget(_G, "C_MajorFactions"), rawget(_G, "C_Traits"), rawget(_G, "Constants")
  local fid = K and K.LegacyConsts and K.LegacyConsts.LEGACY_REWARD_TRACK_FACTION_ID or 2802
  local cur = MF and MF.GetCurrentRenownLevel and call(MF.GetCurrentRenownLevel, fid)
  if not ns.isNum(cur) then return end
  local cid = K and K.LegacyConsts and K.LegacyConsts.LEGACY_POINTS_TRAIT_CURRENCY_ID or 4225
  local max = TR and TR.GetMaxAvailableTraitCurrency and call(TR.GetMaxAvailableTraitCurrency, cid, false)
  local of = ns.isNum(max) and max > 0 and (cur .. " / " .. max) or tostring(cur)
  head.title = string.format(FrEn((cur > 1 or of ~= tostring(cur)) and "%s points d'héritage" or "%s point d'héritage", "%s legacy points"), of)
  head.pct = ns.isNum(max) and max > 0 and math.min(100, cur / max * 100) or nil
  local levels = MF.GetRenownLevels and call(MF.GetRenownLevels, fid)
  local shown = 0
  for _, l in ipairs(type(levels) == "table" and levels or {}) do
    if shown < 3 and ns.isNum(l.level) and l.level > cur then
      local rewards = MF.GetRenownRewardsForLevel and call(MF.GetRenownRewardsForLevel, fid, l.level)
      for _, r in ipairs(type(rewards) == "table" and rewards or {}) do
        local name = r.name or (r.itemID and C_Item and C_Item.GetItemInfo and (C_Item.GetItemInfo(r.itemID)))
        if ns.isStr(name) and shown < 3 then
          if shown == 0 then
            list[#list + 1] = { header = FrEn("Prochaines récompenses", "Next rewards") }
            head.line, head.todo = FrEn("Prochaine récompense : ", "Next reward: ") .. name, string.format(FrEn("encore %d", "%d to go"), l.level - cur)
          end
          shown = shown + 1
          list[#list + 1] = { title = name, quality = 1, noWish = true, icon = r.icon or I .. "INV_Misc_Gift_01",
            sub = string.format(FrEn("Récompense à %d points (encore %d)", "Reward at %d points (%d to go)"), l.level, l.level - cur) }
        end
      end
    end
  end
end

PAGE_FUNCS.heritage = function()
  clearToolbar()
  pcall(refreshNav) -- (catégories du jeu, pour le titre de la page)
  local view = hub.secView or "her:summary"
  local q = hub.query and ns.Fold(hub.query) or ""
  local list = {}
  local filterTool = function(i)
    ns._ToolChoice(i, "Afficher", { { "all", FrEn("Tous", "All") }, { "done", FrEn("Obtenus", "Earned") }, { "todo", FrEn("À faire", "To do") } }, filter,
      function(v) filter = v; resetScroll(); ns:ShowHub(view) end)
  end
  local catId = tonumber(view:match("^her:cat:(%-?%d+)$") or "")
  if catId then
    local name = catInfo(catId)
    hub.pageTitle:SetText(name or "Héritage")
    filterTool(1)
    local doneN, all = gameCategory(catId, list, q)
    hub.pageSub:SetText(string.format(FrEn("Obtenus : %d sur %d. Clique sur un défi pour voir ce qu'il demande.", "Earned: %d of %d. Click a challenge to see what it needs."), doneN, all))
    showRows(list, FrEn("Rien ici avec ce filtre.", "Nothing here with this filter."))
    return
  end
  if not gameOn() then
    hub.pageTitle:SetText("Héritage")
    hub.pageSub:SetText(FrEn("Le jeu ne donne pas ses défis ici.", "The game doesn't share its challenges here."))
    showRows({}, FrEn("Le jeu ne donne pas ses défis pour l'instant.", "The game doesn't share its challenges right now."))
    return
  end
  if view == "her:guide" then
    hub.pageTitle:SetText("Guide d'évolution")
    local left, gain, best = guide(list, q)
    -- Suivre d'un clic les défis les plus avancés
    if best and best[1] and ns.HerCanFollow and ns.HerCanFollow() then
      local ids = {}
      for i = 1, math.min(3, #best) do ids[i] = best[i].a.id end
      local on = ns.Goals.hasAll("her", ids)
      toolButton(1, on and FrEn("Ne plus suivre les plus proches", "Stop tracking the closest") or FrEn("Suivre les plus proches", "Track the closest ones"), 220, function()
        local n, full = ns.Goals.followMany("her", ids, not on)
        ns.Notice(on and FrEn("Ces défis ne sont plus suivis.", "These challenges are no longer tracked.")
          or n > 0 and string.format(FrEn("%s à l'écran, sous tes quêtes.", "%s on screen, under your quests."), ns.N(n, FrEn("défi suivi", "challenge tracked"), FrEn("défis suivis", "challenges tracked")))
          or full > 0 and string.format(FrEn("Tu suis déjà %d objectifs : retires-en un d'abord.", "You already track %d goals: remove one first."), ns.Goals.MAX) or FrEn("Rien de plus à suivre.", "Nothing more to track."))
        ns:ShowHub("her:guide")
      end).tip = FrEn("Les trois défis les plus près de la fin deviennent des objectifs sous tes quêtes, avec leurs étapes et la flèche.", "The three challenges closest to done become goals under your quests, with their steps and the arrow.")
    end
    hub.pageSub:SetText(ns.LANG == "en" and string.format("%d challenges to do, %d legacy points to earn. Closest first; click a challenge for details.", left, gain)
      or (ns.N(left, "défi à faire", "défis à faire") .. ", " .. ns.N(gain, "point d'héritage à gagner", "points d'héritage à gagner") .. ". Les plus proches d'abord ; clique sur un défi pour le détail."))
    showRows(list, FrEn("Tous les défis sont faits. Bravo !", "Every challenge is done. Well done!"))
    return
  end
  -- Résumé
  hub.pageTitle:SetText("Héritage")
  hub.pageSub:SetText(FrEn("Les défis du jeu, par catégorie dans le menu. Ceux obtenus en or avec leur date, les autres en gris avec leur avancement.",
    "The game's challenges, by category in the menu. Earned ones in gold with their date, the rest in grey with their progress."))
  local doneN, all, pts = totals()
  local head = {}
  pcall(track, list, head)
  local _, _, gain, left, best = gather("")
  local rows = {}
  for i = 1, math.min(3, #best) do
    local it = best[i]
    rows[i] = { icon = it.a.icon, title = it.a.name, sub = it.brief or it.line, right = string.format("%d %%", math.floor(it.ratio * 100)), color = GOLD, tip = FrEn("Clic : le détail dans le guide d'évolution", "Click: details in the progression guide"),
      go = function() guideOpen[it.a.id] = true; ns:ShowHub("her:guide") end }
  end
  ns._Hero({ icon = I .. "Achievement_Level_60", over = FrEn("Parcours Héritage", "Legacy track"),
    title = head.title or string.format(FrEn(doneN > 1 and "%d défis obtenus sur %d" or "%d défi obtenu sur %d", "%d of %d challenges earned"), doneN, all),
    pct = head.pct or all > 0 and doneN / all * 100 or nil, line = head.line or "", todo = head.todo or "",
    stats = { { doneN .. " / " .. all, FrEn("défis obtenus", "challenges earned") }, { left, FrEn("à faire", "to do") }, { gain, FrEn("points à gagner", "points to earn") } },
    head = FrEn("Les plus proches de la fin", "Closest to done"), rows = rows, none = FrEn("Tes défis commencés s'afficheront ici.", "The challenges you started will show up here.") })
  summary(list)
  showRows(list)
end
end)
