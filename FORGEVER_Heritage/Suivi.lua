local ADDON, ns = "FORGEVER", FORGEVER_NS

-- FORGEVER — Suivre un défi d'héritage comme une quête (01/01/2027 : « il faut aussi un guide et suivi pour récupérer
-- chacun des points d'héritage »).
--
-- Ici : les étapes d'un défi, d'après ce que le jeu dit de ses critères, et le lieu de chacune quand il est connu.
-- Elles servent deux fois : sous le défi déplié dans le guide (Heritage.lua) et, suivies, sous les quêtes du jeu
-- (sorte d'objectif « her », moteur Buts.lua : la flèche, le son, l'avancement sont les siens).
--   · exploration : les lieux à découvrir, le plus proche d'abord (places : LieuxData.lua) ;
--   · donjons et raids : l'entrée, puis les boss qui restent ;
--   · métiers, classes, rangs, réputations : où tu en es, et le maître du rang suivant quand il bloque ;
--   · aventure : la suite de quêtes des ensembles de donjon (SetDonjon.lua), le Champ d'honneur.
-- Rien d'inventé : un critère sans lieu connu n'a pas de repère.

local G = ns.Goals
if not G then return end

local function L(fr, en) return ns.FrEn(fr, en) end
local function num(v) return ns.isNum(v) and v or nil end
local function ask(f, ...)
  if type(f) ~= "function" then return nil end
  local r = { pcall(f, ...) }
  if r[1] then return select(2, unpack(r, 1, 14)) end
end
local function call(name, ...) return ask(ns[name], ns, ...) end
local function game(name, ...) return ask(rawget(_G, name), ...) end

ns.ConfortDefine("cadres", "Objectifs à l'écran", {
  { key = "goalsHeritage", parent = "goals", label = "Suivre un défi d'héritage", desc = "Dans le guide d'évolution, « Suivre à l'écran » met un défi sous tes quêtes, avec ses étapes et la flèche vers la suivante.", def = true },
  { key = "goalsZone", parent = "goalsHeritage", label = "Proposer d'explorer la zone où tu es", desc = "Il te manque des lieux dans la zone où tu arrives : une ligne sous tes quêtes propose de les suivre, et y reste tant que tu es dans la zone. Sa croix : plus jamais pour cette zone.", def = true },
  { key = "goalsZoneMap", parent = "goalsHeritage", label = "Bouton « Explorer » sur la carte", desc = "Sur la carte du monde, à côté des boutons FORGEVER : les lieux qui te manquent dans la zone affichée, et un clic pour les suivre.", def = true },
})

---------------------------------------------------------------------------
-- Ce que le jeu dit d'un défi
---------------------------------------------------------------------------
local EXPLORE, ACHIEVEMENT = 43, 8 -- (genres de critère : découvrir un lieu, accomplir un haut fait)
local function info(id)
  local aid, name, points, done, _, _, _, desc, _, icon, reward = game("GetAchievementInfo", id)
  if not aid then return nil end
  return { id = aid, name = ns.isStr(name) and name or "?", done = done and true or false, desc = ns.isStr(desc) and desc or "", icon = icon,
    points = ns._LegacyPoints and ns._LegacyPoints(id) or nil, reward = reward }
end
local function criteria(id)
  local out, done = {}, 0
  for i = 1, num(game("GetAchievementNumCriteria", id)) or 0 do
    local s, kind, ok, q, req, _, _, asset, _, cid = game("GetAchievementCriteriaInfo", id, i)
    out[i] = { name = ns.isStr(s) and s ~= "" and s or nil, kind = num(kind), ok = ok and true or false, q = num(q), req = num(req), asset = num(asset), id = num(cid) }
    if ok then done = done + 1 end
  end
  return out, done
end
-- Lieux d'un défi d'exploration : { map, [critère] = { x, y } }
local read = {}
local function places(id)
  local p = read[id]
  if p == nil then
    local raw = ns.HER_PLACES and ns.HER_PLACES[id]
    p = false
    if raw then
      p = { map = tonumber(raw:match("^(%d+)")) }
      for c, x, y in raw:gmatch("(%d+):([%d.]+),([%d.]+)") do p[tonumber(c)] = { tonumber(x), tonumber(y) } end
    end
    read[id] = p
  end
  return p or nil
end
local function zoneLevels(map) local lo, hi = ask(ns.ZoneLevels, map); return num(lo), num(hi) end
local function level() return num(game("UnitLevel", "player")) or 1 end
local function faction() return game("UnitFactionGroup", "player") == "Horde" and "Horde" or "Alliance" end

---------------------------------------------------------------------------
-- Les étapes, par genre. Chacune rend { steps, count = « 7/14 », rest = étapes non montrées }
---------------------------------------------------------------------------
local aim = {} -- [défi] = critère visé : gardé tant qu'il reste à faire, la flèche ne saute pas d'un lieu à l'autre
local function rank(list, id)
  -- Le visé d'abord (sinon le plus proche de toi), les autres du plus près au plus loin de lui
  local first
  for _, x in ipairs(list) do if aim[id] == x.key then first = x end end
  if not first then
    local best
    for _, x in ipairs(list) do
      local d = x.at and num(ask(ns.DistanceTo, x.at.map, x.at.x, x.at.y))
      if d and (not best or d < best) then first, best = x, d end
    end
    first = first or list[1]
    aim[id] = first and first.key or nil
  end
  if not first then return end
  for i, x in ipairs(list) do
    x.n = i
    x.d = x == first and -1 or x.at and first.at and x.at.map == first.at.map and (x.at.x - first.at.x) ^ 2 * 2.25 + (x.at.y - first.at.y) ^ 2 or 1e9
  end -- (une carte est une fois et demie plus large que haute)
  table.sort(list, function(a, b) if a.d ~= b.d then return a.d < b.d end return a.n < b.n end)
end
local function explore(id, crit)
  local p, list = places(id), {}
  for _, c in ipairs(crit) do
    if not c.ok and c.name then
      local at = p and c.id and p[c.id]
      list[#list + 1] = { key = c.id or c.name, text = string.format(L("Découvre %s", "Discover %s"), c.name), place = c.name, at = at and { map = p.map, x = at[1], y = at[2], label = c.name } or nil }
    end
  end
  rank(list, id)
  return list
end
-- Un défi fait d'autres défis (toutes les zones d'un continent, les deux continents) : la zone à finir maintenant
local function leaves(crit, out, depth)
  for _, c in ipairs(crit) do
    if not c.ok and c.kind == ACHIEVEMENT and c.asset and depth < 4 then
      local a = info(c.asset)
      if a and not a.done then
        local sub, done = criteria(a.id)
        if sub[1] and sub[1].kind == ACHIEVEMENT then leaves(sub, out, depth + 1)
        elseif #sub > 0 then out[#out + 1] = { a = a, crit = sub, done = done, name = c.name or a.name } end
      end
    end
  end
  return out
end
-- Zones de départ : celles de l'autre camp viennent en dernier (le défi les demande, mais pas d'abord)
local START = { [1426] = "Alliance", [1429] = "Alliance", [1438] = "Alliance", [1411] = "Horde", [1412] = "Horde", [1420] = "Horde" }
-- À niveau égal, la zone la plus proche : un lieu connu de la zone (autre continent ou position inconnue : rien)
local function near(p)
  for c, pt in pairs(p or {}) do
    if c ~= "map" then
      local d = num(ask(ns.DistanceTo, p.map, pt[1], pt[2]))
      return d and 0.5 + 2 * math.max(0, 1 - d / 12000) or 0
    end
  end
  return 0
end
local function zones(id, crit)
  local all, here, lvl = leaves(crit, {}, 0), num(ask(C_Map and C_Map.GetBestMapForUnit, "player")), level()
  local best, bs
  -- (la flèche mène déjà à ce défi : les zones traversées en chemin ne la détournent pas)
  local g = ns.Goals and ns.Goals.guided and ns.Goals.guided()
  local led = g and g.kind == "her" and g.id == id or false
  for i, z in ipairs(all) do
    local p = places(z.a.id)
    local lo = p and zoneLevels(p.map) or 1
    -- (celle déjà visée, sinon celle où tu es, sinon la plus avancée à ton niveau)
    local s = (aim[id] == z.a.id and 1000 or 0) + (p and p.map == here and 100 or 0) + (lo <= lvl + 2 and 10 or 0) + z.done / #z.crit - i / 1000 + near(p) - (p and START[p.map] and START[p.map] ~= faction() and 5 or 0)
    if p and p.map == here and aim[id] ~= z.a.id and not led then s = s + 2000 end -- (tu as changé de zone : on finit celle-ci)
    if not bs or s > bs then best, bs = z, s end
  end
  if not best then return {}, 0 end
  aim[id] = best.a.id
  local steps = { { text = best.name, cur = best.done, need = #best.crit, count = L("lieux", "places"), head = true } }
  for _, s in ipairs(explore(best.a.id, best.crit)) do steps[#steps + 1] = s end
  return steps, #all
end

local function instanceOf(c)
  local z = c.id and ns.HER_DUNGEONS and ns.HER_DUNGEONS[c.id]
  if type(z) == "table" then z = z[faction() == "Horde" and 1 or 2] end
  return z
end
ns._HerInstance = instanceOf
local function entrance(zid)
  return G.entrance(zid)
end
local function notOpen(zid) return call("InstanceOpen", zid) == false and L(" (pas encore ouvert)", " (not open yet)") or "" end
local function dungeons(crit)
  local list, lvl = {}, level()
  for i, c in ipairs(crit) do
    if not c.ok then
      local zid = instanceOf(c)
      local d = zid and ns.INSTANCE_INFO and ns.INSTANCE_INFO[zid]
      local name = c.name or zid and ask(ns.InstanceName, zid) or "?"
      local shut = zid and notOpen(zid) or ""
      list[#list + 1] = { text = string.format(L("Termine %s", "Finish %s"), name) .. (d and string.format(L(" (niv. %d-%d)", " (lvl %d-%d)"), d[1], d[2]) or "") .. shut,
        at = zid and entrance(zid) or nil, zid = zid, late = (shut ~= "" and 2 or 0) + (d and d[1] > lvl and 1 or 0), lo = d and d[1] or 99, n = i }
    end
  end
  -- Ceux qu'on peut faire à ton niveau d'abord, du plus facile au plus dur
  table.sort(list, function(a, b) if a.late ~= b.late then return a.late < b.late end if a.lo ~= b.lo then return a.lo < b.lo end return a.n < b.n end)
  local group = list[1] and list[1].zid and G.group(list[1].zid)
  if group then table.insert(list, 1, group) end
  return list
end
local function raid(id, crit)
  local zid = ns.HER_RAIDS[id]
  local d = ns.INSTANCE_INFO and ns.INSTANCE_INFO[zid]
  local name = ns.Tr(ask(ns.InstanceName, zid) or "?")
  local list = {}
  if level() < (d and d[1] or 60) then list[1] = { text = L("Niveau", "Level"), cur = level(), need = d and d[1] or 60 } end
  local here = ask(ns.InstanceByMap)
  list[#list + 1] = G.group(zid)
  list[#list + 1] = { text = string.format(L("Va à : %s", "Go to: %s"), name) .. (d and string.format(L(" (raid à %d)", " (%d-player raid)"), d[3]) or "") .. notOpen(zid),
    at = entrance(zid), done = here ~= nil and here == zid, zid = zid }
  for _, c in ipairs(crit) do
    if not c.ok and c.name then list[#list + 1] = { text = string.format(L("Vaincs %s", "Defeat %s"), c.name), boss = true } end
  end
  return list
end

local CLASS_CAT = { [15577] = "DRUID", [15578] = "HUNTER", [15579] = "MAGE", [15580] = "PALADIN", [15581] = "PRIEST", [15582] = "ROGUE",
  [15583] = "SHAMAN", [15584] = "WARLOCK", [15585] = "WARRIOR" }
-- Métiers : numéro de la ligne de compétence du jeu (GetProfessionInfo)
local PROF_CAT = { [15587] = 171, [15588] = 164, [15589] = 333, [15590] = 202, [15591] = 165, [15592] = 197 }
-- Réputations des champs de bataille (défis 62046…62049 et 64026…64029) : Horde, Alliance
local BG_REP = { [62046] = { 729, 730 }, [64026] = { 729, 730 }, [62047] = { 510, 509 }, [64027] = { 510, 509 },
  [62048] = { 889, 890 }, [64028] = { 889, 890 }, [62049] = { 2798, 2799 }, [64029] = { 2798, 2799 } }
local RANK = { [62041] = 3, [62042] = 7, [62043] = 10, [62044] = 13, [62045] = 14, [64021] = 3, [64022] = 7, [64023] = 10, [64024] = 13, [64025] = 14 }
local WEEK = { [63340] = 4, [63341] = 7, [63342] = 10, [64031] = 4, [64032] = 7, [64033] = 10 }
local VALTHALAK = { [62054] = true, [64014] = true }
ns.HER_CLASS_CAT, ns.HER_PROF_CAT, ns.HER_BG_REP = CLASS_CAT, PROF_CAT, BG_REP
local function category(id) return num(game("GetAchievementCategory", id)) end
local function wanted(a, crit, fallback) -- (le nombre demandé : celui du critère, sinon celui du texte)
  local r = crit[1] and #crit == 1 and crit[1].req
  return r and r > 1 and r or tonumber(a.desc:match("(%d+)")) or fallback
end

local function class(a, crit, cls)
  local need = wanted(a, crit, 60)
  local cname = ((LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[cls]) or cls):lower()
  local _, mine = game("UnitClass", "player")
  local best
  for name, r in pairs(call("MyChars") or {}) do
    if name ~= ns.charKey and type(r) == "table" and r.class == cls and num(r.level) and (not best or r.level > best.level) then best = { name = ask(ns.FirstName, name) or name, level = r.level } end
  end
  -- (toi, sauf si un autre de tes personnages de cette classe est plus haut)
  if mine == cls and not (best and best.level > level()) then return { { text = L("Niveau", "Level"), cur = math.min(level(), need), need = need } } end
  if not best then return { { text = string.format(L("Crée un personnage %s", "Create a %s"), cname) }, { text = string.format(L("Monte-le au niveau %d", "Level it to %d"), need) } } end
  return { { text = string.format(L("Joue %s, ton %s", "Play %s, your %s"), best.name, cname), cur = math.min(best.level, need), need = need, count = L("niveaux", "levels") } }
end
-- Le maître le plus proche qui mène au-delà de ta compétence
local function teacher(skillLine, rankNow, cap)
  local prof = ask(ns.RecipeLineName, skillLine)
  local best, bs
  for _, t in ipairs(prof and call("ProfTrainers", prof) or {}) do
    if not t.spec and num(t.map) and num(t.x) and num(t.y) and (t.cap or 0) > cap and (num(ask(ns.TrainerMinSkill, t)) or 0) <= rankNow then
      local s = num(ask(ns.DistanceTo, t.map, t.x, t.y)) or 1e9
      if not bs or s < bs then best, bs = t, s end
    end
  end
  return best and { map = best.map, x = best.x, y = best.y, label = best.name } or nil
end
local function craft(a, crit, skillLine)
  local need = wanted(a, crit, 300)
  local label = ask(ns.RecipeLineLabel, skillLine) or L("Métier", "Profession")
  local p
  for _, x in ipairs(call("MyProfessions") or {}) do if x.skillLine == skillLine then p = x end end
  if not p then
    local at = teacher(skillLine, 0, 0)
    return { { text = string.format(at and L("Apprends le métier chez %s", "Learn the profession from %s") or L("Apprends le métier chez un maître", "Learn the profession from a trainer"), at and at.label or ""), at = at },
      { text = label, cur = 0, need = need } }
  end
  local list = {}
  -- Compétence au plafond du rang : le rang suivant s'apprend chez un maître
  if p.max > 0 and p.max < need and p.rank >= p.max - 25 then
    local at = teacher(skillLine, p.rank, p.max)
    if at then list[1] = { text = string.format(L("Apprends le rang suivant chez %s", "Learn the next rank from %s"), at.label), at = at } end
  end
  local skill = { text = label, cur = math.min(p.rank, need), need = need }
  if p.rank >= p.max then list[#list + 1] = skill else table.insert(list, 1, skill) end
  return list
end
local function pvpRank(need)
  local r = num(call("PvPRank")) or 0
  return { { text = L("Rang", "Rank"), cur = math.min(r, need), need = need },
    { text = L("Gagne des champs de bataille (Alterac ne donne pas de rang)", "Win battlegrounds (Alterac gives no rank)") } }
end
local function rep(pair, crit)
  local fid = pair[faction() == "Horde" and 1 or 2]
  local st, name, cur, max = ask(ns._FactionProgress, fid)
  local c
  for _, x in ipairs(crit) do if x.asset == fid then c = x end end
  local label = num(st) and _G["FACTION_STANDING_LABEL" .. st]
  local list = { { text = (ns.isStr(name) and name or ask(ns.FactionName, fid) or L("Réputation", "Reputation")) .. (ns.isStr(label) and (" · " .. label) or ""),
    cur = num(cur), need = num(cur) and num(max) or nil } }
  -- (total que le jeu compte, de Neutre à Exalté)
  if c and c.q and c.req and c.req > 1 then list[2] = { text = L("Jusqu'à Exalté", "To Exalted"), cur = math.max(0, math.min(c.q, c.req)), need = c.req } end
  list[#list + 1] = { text = L("Joue ce champ de bataille : chaque partie compte, une victoire davantage", "Play this battleground: every game counts, a win counts more") }
  return list
end
local WEEK1 = 96911 -- (quête « Champ d'honneur : semaine N » : 96911 + N ; donneur : Wizzik Dustfizz, à Gadgetzan)
local function weeks(need)
  local Q, done, on = C_QuestLog, 0, nil
  for i = 1, need do
    if ask(Q and Q.IsQuestFlaggedCompleted, WEEK1 + i) == true then done = done + 1
    elseif not on and ask(Q and Q.IsOnQuest, WEEK1 + i) == true then on = i end
  end
  local at = { map = 1446, x = 51.9, y = 27.2, label = "Wizzik Dustfizz" }
  local list = {}
  if level() < 60 then list[1] = { text = L("Niveau", "Level"), cur = level(), need = 60 } end
  if on then
    local ready = ask(Q and Q.IsComplete, WEEK1 + on) == true
    list[#list + 1] = { text = string.format(L("Termine la quête de la semaine %d", "Complete the week %d quest"), on), done = ready }
    list[#list + 1] = { text = L("Rends-la à Wizzik Dustfizz, à Gadgetzan", "Turn it in to Wizzik Dustfizz in Gadgetzan"), at = at }
  else
    list[#list + 1] = { text = string.format(L("Prends la quête de la semaine %d chez Wizzik Dustfizz, à Gadgetzan", "Take the week %d quest from Wizzik Dustfizz in Gadgetzan"), math.min(done + 1, need)), at = at }
  end
  list[#list + 1] = { text = L("Semaines terminées", "Weeks completed"), cur = done, need = need }
  return list, done .. "/" .. need
end
local function valthalak()
  local set = ask(ns.DungeonSet)
  local p = type(set) == "table" and call("AttuneProgress", set)
  if type(p) ~= "table" or type(p.steps) ~= "table" then return nil end
  local list = {}
  if level() < 58 then list[1] = { text = L("Niveau", "Level"), cur = level(), need = 58 } end
  local x = p.next and p.steps[p.next]
  if not x then return list, p.count .. "/" .. p.total end
  local st = x.step
  local go = type(st.go) == "table" and { map = st.go[1], x = st.go[2], y = st.go[3], label = ns.Tr(st.z or st.t) } or nil
  list[#list + 1] = { text = string.format(x.state == "log" and L("En cours : « %s »", "In progress: “%s”") or L("Prends « %s »", "Take “%s”"), ns.Tr(st.t))
    .. (st.z and (" · " .. ns.Tr(st.z)) or ""), at = go }
  for _, b in ipairs(st.bring or {}) do
    local have = num(call("OwnedCount", b[1])) or 0
    list[#list + 1] = { text = (G.itemName(b[1])), cur = math.min(have, b[2]), need = b[2], done = have >= b[2], item = b[1] }
  end
  if st.po then list[#list + 1] = { text = string.format(L("Prévois %s", "Bring %s"), ask(ns.MoneyText, st.po * 10000) or (st.po .. L(" po", "g"))), done = (num(game("GetMoney")) or 0) >= st.po * 10000 } end
  local after = p.steps[p.next + 1]
  if after then list[#list + 1] = { text = string.format(L("Ensuite : « %s »", "Next: “%s”"), ns.Tr(after.step.t)) } end
  return list, p.count .. "/" .. p.total
end

-- Le défi entier : { a, steps, count, left } ; nil si le jeu ne le connaît pas
function ns.HerSteps(id, cat)
  local a = info(id)
  if not a then return nil end
  local out = { a = a, steps = {} }
  if a.done then return out end
  local crit, done = criteria(id)
  cat = cat or category(id)
  local first = crit[1] and crit[1].kind
  if #crit > 1 then out.count = done .. "/" .. #crit end
  if VALTHALAK[id] then
    local s, c = valthalak()
    if s then out.steps, out.count = s, c end
  elseif WEEK[id] then out.steps, out.count = weeks(WEEK[id])
  elseif RANK[id] then out.steps = pvpRank(RANK[id])
  elseif BG_REP[id] then out.steps, out.count = rep(BG_REP[id], crit), nil
  elseif ns.HER_RAIDS and ns.HER_RAIDS[id] then out.steps = raid(id, crit)
  elseif places(id) or first == EXPLORE then out.steps = explore(id, crit)
  elseif first == ACHIEVEMENT then
    local n
    out.steps, n = zones(id, crit)
    out.count = nil
    out.zones = n
  elseif CLASS_CAT[cat] then out.steps = class(a, crit, CLASS_CAT[cat])
  elseif PROF_CAT[cat] then out.steps = craft(a, crit, PROF_CAT[cat])
  elseif crit[1] and instanceOf(crit[1]) or crit[2] and instanceOf(crit[2]) then out.steps = dungeons(crit) end
  if #out.steps == 0 then
    for _, c in ipairs(crit) do
      if not c.ok and c.name then out.steps[#out.steps + 1] = { text = c.name, cur = c.req and c.req > 1 and c.q or nil, need = c.req and c.req > 1 and c.req or nil } end
    end
  end
  if #out.steps == 0 then out.steps[1] = { text = a.desc ~= "" and a.desc or a.name } end
  return out
end

---------------------------------------------------------------------------
-- Suivi à l'écran
---------------------------------------------------------------------------
local SHOWN = 4 -- étapes montrées sous un défi ; le reste est compté
function G.kinds.her(g)
  local r = ns.HerSteps(g.id)
  if not r then return { title = L("Défi d'héritage", "Legacy challenge"), icon = "Interface\\Icons\\Achievement_Level_60", steps = { { text = L("Le jeu ne donne pas ce défi pour l'instant", "The game doesn't share this challenge right now") } }, page = "her:guide" } end
  local o = { name = r.a.name, title = r.a.name .. (r.count and (" · " .. r.count) or ""), icon = r.a.icon, steps = {}, page = "her:guide",
    open = function() if ns.HerUnfold then ns.HerUnfold(g.id) end; ns:ShowHub("her:guide") end }
  if r.a.done then
    o.done, o.title = true, r.a.name
    o.steps[1] = { text = L("Défi obtenu", "Challenge earned"), done = true }
    return o
  end
  for i, s in ipairs(r.steps) do
    if i <= SHOWN then o.steps[i] = s end
  end
  o.all = r.steps
  if ns.isStr(r.a.desc) and r.a.desc ~= "" then o.story = r.a.desc end
  o.reward = {}
  if r.a.points then o.reward[1] = { text = ns.N(r.a.points, L("point d'héritage", "Legacy point"), L("points d'héritage", "Legacy points")), icon = r.a.icon } end
  if ns.isStr(r.a.reward) and r.a.reward ~= "" then table.insert(o.reward, { text = r.a.reward, icon = r.a.icon }) end
  local rest = #r.steps - SHOWN
  if rest > 0 then o.steps[SHOWN + 1] = { text = rest == 1 and L("et 1 autre ensuite", "and 1 more after that") or string.format(L("et %d autres ensuite", "and %d more after that"), rest), more = true } end
  return o
end
G.shown = G.shown or {}
function G.shown.her() return ns:ConfortOn("goalsHeritage") end
function ns.HerCanFollow() return G.on() and ns:ConfortOn("goalsHeritage") end
function ns.HerFollowed(id) return G.has("her", id) end
-- Un clic : suivre, ou ne plus suivre
function ns.HerToggle(id)
  if G.has("her", id) then
    local name = (info(id) or {}).name or ""
    G.remove("her", id)
    ns.Notice(string.format(L("%s : tu ne le suis plus.", "%s: no longer tracked."), name), true)
    return false
  end
  aim[id] = nil
  return G.follow("her", id)
end
ns._HerForget = function() aim = {} end -- (tests)

---------------------------------------------------------------------------
-- Explorer une zone (01/01/2027 : « pour les découvertes de zone, existe-t-il un guidage aussi ? », puis « oui, et
-- proposer pour la zone en cours ») : la case des Hauts faits, le bouton de la carte et la proposition de la zone où tu
-- es suivent tous le même défi d'exploration, par le chemin des autres objectifs.
---------------------------------------------------------------------------
local byMap
local function zoneDare(map)
  if not byMap then
    byMap = {}
    for id, raw in pairs(ns.HER_PLACES or {}) do byMap[tonumber(raw:match("^(%d+)")) or 0] = id end
  end
  return num(map) and byMap[map] or nil
end
-- Ce qu'il reste à découvrir : { id, name, icon, done, all, left = noms } ; nil si tout est fait ou hors de nos zones
function ns.HerZone(map)
  local id = zoneDare(map)
  local a = id and info(id)
  if not a or a.done then return nil end
  local crit, done = criteria(id)
  if #crit == 0 or done >= #crit then return nil end
  local left = {}
  for _, c in ipairs(crit) do if not c.ok and c.name then left[#left + 1] = c.name end end
  return { id = id, name = a.name, icon = a.icon, done = done, all = #crit, left = left }
end
-- Un haut fait d'exploration de la collection d'origine : le défi du jeu qui lui répond (zone, ou continent entier)
local LAND = { [42] = 62353, [43] = 62355 }
function ns.HerForAch(a)
  if not ns.HerCanFollow() or type(a) ~= "table" then return nil end
  local id = LAND[a.id] or a.g
  if not id or not (LAND[a.id] or places(id)) then return nil end
  local i = info(id)
  return i and not i.done and id or nil
end
local function hasPin() return C_Map and C_Map.HasUserWaypoint and ask(C_Map.HasUserWaypoint) == true or false end
local function myMap() return num(ask(C_Map and C_Map.GetBestMapForUnit, "player")) end
-- Suivre une zone d'un clic ; la flèche part aussi si tu y es déjà et qu'elle ne te mène nulle part d'autre
function ns.HerExplore(id, on)
  local g = G.get("her", id)
  if not on then if g then G.trackSay(g, false) end return false end
  if not G.has("her", id) then aim[id] = nil; if not G.follow("her", id) then return false end end
  g = G.get("her", id)
  local p = places(id)
  if g and p and p.map == myMap() and not hasPin() then G.go(g) end
  return true
end

-- La proposition : une ligne sous tes quêtes, à l'arrivée dans une zone ; jusqu'à ta réponse
-- (01/01/2027, « au Berceau-de-l'Hiver, ça ne m'a pas proposé d'explorer les manquantes » : elle attendait six secondes SANS
-- combat, jamais atteintes quand on enchaîne les monstres, et s'effaçait au bout d'une minute. Elle paraît maintenant même
-- en combat, et reste jusqu'à ta réponse ou ton départ.)
local STAY = 4 -- secondes dans la zone avant de proposer
local asked, offer, turn = {}, nil, 0
local function refused() local c = ns.ConfortChar(); return type(c.exploreNo) == "table" and c.exploreNo or {} end
local function never(id) local c = ns.ConfortChar(); if type(c.exploreNo) ~= "table" then c.exploreNo = {} end; c.exploreNo[id] = true end
-- (partie sans réponse parce que tu changes de zone : reproposée à ton retour)
local function clearOffer(away) if offer and away then asked[offer.map] = nil end if offer then offer = nil; if G.redraw then G.redraw() end end end
-- Un défi plus large déjà suivi (« Exploration de Kalimdor ») mène déjà à cette zone
local function covered(id)
  for _, g in ipairs(G.list()) do
    if g.kind == "her" and not G.isOff(g) and not g.done and not places(g.id) then
      for _, z in ipairs(leaves((criteria(g.id)), {}, 0)) do if z.a.id == id then return true end end
    end
  end
  return false
end
local function yes(name, ...) return game(name, ...) == true end
local function busy() return yes("UnitOnTaxi", "player") or yes("UnitIsDeadOrGhost", "player") end
local function propose()
  local map = myMap()
  if offer and offer.map ~= map then clearOffer(true) end
  if offer or not map or asked[map] or not ns.HerCanFollow() or not ns:ConfortOn("goalsZone") then return end
  if yes("IsInInstance") or busy() then return end -- (repris à la fin du vol, ou une fois revenu à la vie)
  local z = ns.HerZone(map)
  if not z or refused()[z.id] then return end
  -- (trop haut pour toi : pas d'invitation à t'y perdre)
  local lo = zoneLevels(map)
  if lo and lo > level() + 3 then return end
  if G.get("her", z.id) then never(z.id) return end -- (déjà choisi une fois : à toi de voir ensuite)
  if covered(z.id) or G.room() <= 0 then return end
  asked[map] = true
  z.map = map
  offer = z
  if G.redraw then G.redraw() end
end
local function arrive()
  turn = turn + 1
  local mine = turn
  if offer and offer.map ~= myMap() then clearOffer(true) end
  if C_Timer and C_Timer.After then C_Timer.After(STAY, function() if mine == turn then propose() end end) end
end
-- Ce que le bloc à l'écran dessine (ButsEcran.lua) ; rien à proposer : nil
function G.offer()
  if not offer then return nil end
  if not (ns.HerCanFollow() and ns:ConfortOn("goalsZone")) or G.has("her", offer.id) then offer = nil return nil end
  local z = offer
  local n = #z.left
  return { icon = z.icon, title = z.name .. " · " .. z.done .. "/" .. z.all,
    text = n == 1 and L("1 lieu à découvrir ici", "1 place to discover here") .. "\n" .. L("Clic : le suivre", "Click: track it") or string.format(L("%d lieux à découvrir ici", "%d places to discover here"), n) .. "\n" .. L("Clic : les suivre", "Click: track them"),
    left = z.left,
    yes = function() offer = nil; never(z.id); ns.HerExplore(z.id, true); if G.redraw then G.redraw() end end,
    no = function() never(z.id); clearOffer() end }
end
ns.ConfortEvent("goalsZone", { "ZONE_CHANGED_NEW_AREA", "PLAYER_ENTERING_WORLD", "PLAYER_CONTROL_GAINED", "PLAYER_UNGHOST", "PLAYER_ALIVE", "ZONE_CHANGED", "ZONE_CHANGED_INDOORS" }, function(event)
  -- (sorti d'une grotte ou d'un tunnel, la carte de la zone n'arrive qu'après : chaque lieu traversé redonne sa chance)
  if event ~= "ZONE_CHANGED_NEW_AREA" and event ~= "PLAYER_ENTERING_WORLD" then local m = myMap(); if offer and offer.map == m or not m or asked[m] or not zoneDare(m) then return end end
  arrive()
end)
-- (un lieu découvert pendant que la ligne est là : son compte suit)
ns.ConfortEvent("goalsZone", { "CRITERIA_EARNED", "ACHIEVEMENT_EARNED", "MAP_EXPLORATION_UPDATED" }, function()
  if not offer then return end
  local z = ns.HerZone(offer.map)
  if not z then clearOffer() return end
  offer.done, offer.left = z.done, z.left
  if G.redraw then G.redraw() end
end)
ns.ConfortWhen({ "goals", "goalsHeritage", "goalsZone" }, function() if ns.HerCanFollow() and ns:ConfortOn("goalsZone") then arrive() else clearOffer() end end)

-- Le bouton de la carte : la zone affichée (sur la carte d'un seul tenant, celle au centre de la vue)
local button
local function shownMap()
  local B = ns.MapBridge
  if B and B.on() then return B.viewMap() end
  return num(ask(WorldMapFrame.GetMapID, WorldMapFrame))
end
local function mapOn() return ns.HerCanFollow() and ns:ConfortOn("goalsZoneMap") end
local function mapTip(self)
  local z = self.zone
  if not z then return end
  GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
  GameTooltip:SetText(z.name .. " · " .. z.done .. "/" .. z.all, 1, 0.82, 0)
  GameTooltip:AddLine(L("À découvrir :", "To discover:"), 0.8, 0.8, 0.85)
  for i, n in ipairs(z.left) do if i <= 10 then GameTooltip:AddLine("- " .. n, 1, 1, 1) end end
  if #z.left > 10 then GameTooltip:AddLine(string.format(L("et %d de plus", "and %d more"), #z.left - 10), 0.6, 0.6, 0.6) end
  GameTooltip:AddLine(G.has("her", z.id) and L("Clic : ne plus suivre", "Click: stop tracking") or L("Clic : suivre ces lieux, la flèche passe de l'un à l'autre", "Click: track these places, the arrow goes from one to the next"), 0.6, 0.6, 0.6, true)
  GameTooltip:Show()
end
local function placeButton()
  button:ClearAllPoints()
  for _, b in ipairs({ ns._GatherButton or false, ns._MapButton or false }) do
    if b and b:IsShown() then button:SetPoint("LEFT", b, "RIGHT", 6, 0) return end
  end
  button:SetPoint("TOPLEFT", WorldMapFrame.ScrollContainer, "TOPLEFT", 8, -8)
end
local function drawButton()
  if not (WorldMapFrame and WorldMapFrame.ScrollContainer and WorldMapFrame:IsShown()) then return end
  local z = mapOn() and ns.HerZone(shownMap()) or nil
  if not z then if button then button:Hide(); button.zone = false end return end
  if not button then
    local DOT = "Interface\\AddOns\\FORGEVER\\Media\\circle"
    button = CreateFrame("Button", "FORGEVERExplorer", WorldMapFrame.ScrollContainer)
    button:SetSize(26, 26); button:SetFrameStrata("HIGH"); button:SetFrameLevel(510)
    button.back = button:CreateTexture(nil, "BACKGROUND"); button.back:SetAllPoints(); button.back:SetTexture(DOT)
    button.tex = button:CreateTexture(nil, "ARTWORK"); button.tex:SetPoint("TOPLEFT", 2, -2); button.tex:SetPoint("BOTTOMRIGHT", -2, 2)
    button.tex:SetTexture("Interface\\Icons\\INV_Misc_Spyglass_03"); button.tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    pcall(function()
      local m = button:CreateMaskTexture()
      m:SetTexture(DOT, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE"); m:SetAllPoints(button.tex); button.tex:AddMaskTexture(m)
    end)
    button.hl = button:CreateTexture(nil, "HIGHLIGHT"); button.hl:SetAllPoints(); button.hl:SetTexture(DOT); button.hl:SetVertexColor(1, 1, 1, 0.2)
    button:SetScript("OnClick", function(self)
      local q = self.zone
      if not q then return end
      ns.HerExplore(q.id, not G.has("her", q.id))
      drawButton()
      if self:IsShown() and self.zone then mapTip(self) end
    end)
    button:SetScript("OnEnter", mapTip)
    button:SetScript("OnLeave", function() GameTooltip:Hide() end)
    ns._ExploreButton = button -- (le bouton FORGEVER ne se range pas dessous)
  end
  button.zone = z
  -- (suivie : anneau doré vif ; sinon discret)
  if G.has("her", z.id) then button.back:SetVertexColor(1, 0.82, 0) else button.back:SetVertexColor(0.45, 0.4, 0.3) end
  placeButton()
  button:Show()
end
local hooked = false
local function hookMap()
  if hooked or not (WorldMapFrame and WorldMapFrame.ScrollContainer) then return end
  hooked = true
  WorldMapFrame:HookScript("OnShow", function()
    drawButton()
    -- (les deux autres boutons se rangent un instant après l'ouverture)
    if mapOn() and C_Timer and C_Timer.After then C_Timer.After(0.3, drawButton) end
  end)
  hooksecurefunc(WorldMapFrame, "OnMapChanged", drawButton)
  local B = ns.MapBridge
  if B then
    B.onChange(drawButton)
    -- (sa vue glisse : redessiné seulement quand la zone du centre change)
    local last
    B.onView(function()
      if not (WorldMapFrame:IsShown() and mapOn()) then return end
      local m = B.viewMap()
      if m ~= last then last = m; drawButton() end
    end)
  end
  G.onChange(drawButton)
end
ns.ConfortWhen({ "goals", "goalsHeritage", "goalsZoneMap" }, function() if mapOn() then hookMap() end; drawButton() end)
ns.ConfortEvent("goalsZoneMap", "ADDON_LOADED", function(_, name) if name == "Blizzard_WorldMap" then hookMap() end end)
ns.ConfortEvent("goalsZoneMap", { "CRITERIA_EARNED", "ACHIEVEMENT_EARNED" }, drawButton)
ns._HerZoneTest = { propose = propose, offer = function() return offer end, button = function() return button end, draw = drawButton, map = zoneDare,
  reset = function() asked, offer = {}, nil end } -- (tests)

ns.ConfortEvent("goalsHeritage", { "ACHIEVEMENT_EARNED", "CRITERIA_EARNED", "MAP_EXPLORATION_UPDATED", "PLAYER_LEVEL_UP", "SKILL_LINES_CHANGED", "BOSS_KILL" }, function(event)
  for _, g in ipairs(G.list()) do if g.kind == "her" then G.soon(event) return end end
end)
ns.ConfortWhen("goalsHeritage", function() G.changed() end)
