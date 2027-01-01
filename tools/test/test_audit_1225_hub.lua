-- Relecture du 25/12/2026 : accueil (sacs spéciaux, bas niveau, raids pas encore lus), essayage d'une main gauche avec une
-- arme à deux mains, fiche d'un objet (preuve, « Unique - Équipé »), ensembles, transmogrification, métiers, Réaux, zoom de la carte
dofile("tools/test/wowmock.lua")
PLAYER = { class = "WARRIOR", level = 60, faction = "Horde", name = "Essai", surname = "Hurlesang" }
WFO_DB = { optsV = 10, usageMode = "all" }
local fails = 0
local function check(l, ok, v) print((ok and "OK     " or "ÉCHEC  ") .. l .. (ok and "" or "  → " .. tostring(v))); if not ok then fails = fails + 1 end end
ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
local function row(key, l) for _, d in ipairs(l) do if d.key == key then return d end end end

-- La carte du monde : son canevas et son échelle
local function hook(t, k, f) local o = t[k]; t[k] = function(...) o(...); f(...) end end
hooksecurefunc = hooksecurefunc or hook
local SCALE = 1
local canvas = CreateFrame("Frame"); canvas:SetSize(1000, 600)
WorldMapFrame = CreateFrame("Frame"); WorldMapFrame.ScrollContainer = { Child = canvas }
function WorldMapFrame:GetMapID() return 1433 end
function WorldMapFrame:GetCanvasScale() return SCALE end
function WorldMapFrame:OnMapChanged() end
function WorldMapFrame:OnCanvasScaleChanged() end

-- 1) Zoom de la carte : rien n'est refait, les points changent de taille
do
  local draws = 0
  local o = ns.MapDots(function(put) draws = draws + 1; put({}, 50, 50, { 1, 1, 1 }, 20) end, function() end, function() return true end)
  WorldMapFrame:Show(); canvas.GetWidth = function() return 1000 end; canvas.GetHeight = function() return 600 end
  o:Hook(); o:Draw()
  local d = o:Shown()[1]
  local w; d.SetSize = function(_, x) w = x end
  SCALE = 2
  for _ = 1, 10 do WorldMapFrame:OnCanvasScaleChanged() end
  check("dix images de zoom : aucun nouveau dessin, point à la bonne taille", draws == 1 and w == 10, draws .. " / " .. tostring(w))
  WorldMapFrame:OnMapChanged()
  check("autre carte : points refaits", draws == 2, draws)
end

-- 2) Source d'une ligne étroite : la chance ou la réputation d'abord
do
  local keep = ns.SourceText
  local function line(src, s) ns.SourceText = function() return s end; local r = ns.SourceLine({ src = src }); ns.SourceText = keep; return r end
  check("donjon", line("d:1:2:1", "Donjon : Baron (Stratholme) · 15 % de chance") == "15 % de chance · Baron (Stratholme)")
  check("vendeur", line("v:1:2", "Vendeur : Gael (Zone) · Faction exalté") == "Faction exalté · Vendeur : Gael (Zone)")
  check("sans chance connue : inchangé", line("d:1:2:1", "Donjon : Baron (Stratholme)") == "Donjon : Baron (Stratholme)")
  check("quête : inchangé", line("q:1:2", "Quête : A · B") == "Quête : A · B")
end

-- 4) Sacs pleins, carquois libre
do
  local free = { [4] = { 12, 1 } }
  C_Container.GetContainerNumFreeSlots = function(b) local x = free[b] or { 0, 0 }; return x[1], x[2] end
  ns:ShowHub("home"); RunTimers()
  local t = row("todo:bags", ns._HomeTodo())
  check("carquois libre, sacs pleins : « Sacs presque pleins »", t ~= nil and t.right:find("^0 "), t and t.right)
  free[0] = { 9, 0 }
  check("sac ordinaire libre : rien à dire", row("todo:bags", ns._HomeTodo()) == nil)
end

-- 5) Raids : pas encore lus, ni faits ni à faire ; lus, à faire partout
do
  ns.db.saves = {}
  local todo, locked, unread = ns:RaidsToDo()
  check("pas encore lus : aucun raid annoncé", #todo == 0 and unread > 0, #todo .. " / " .. unread)
  check("accueil : pas de ligne « raids à faire »", row("todo:raid", ns._HomeTodo()) == nil)
  for _, c in ipairs(ns._HomeCards()) do check("carte « " .. c.title .. " » : pas « Raids tous faits »", c.value ~= "Raids tous faits") end
  ns.db.chars = ns.db.chars or {}; ns.db.chars[ns.charKey] = ns.db.chars[ns.charKey] or { class = "WARRIOR", level = 60 }
  local v, seen = ns:CharView(ns.charKey), false
  for _, r in ipairs(v.raids) do if r.st == "unknown" then seen = r.lock and r.lock.a.name == "lecture en cours…" end end
  check("Mes persos : « lecture en cours… » pour toi", seen)
  check("aucune tâche « Accès à finir » inventée", (function() for _, t in ipairs(ns:CharTasks(v)) do if t.sub == "lecture en cours…" then return false end end return true end)())
  ns.db.saves[ns.charKey] = { t = time(), l = {} }
  local after, l2, u2 = ns:RaidsToDo()
  check("lus : le compte de l'accueil et de Mes persos est le même", u2 == 0 and #after == unread and ns:CharView(ns.charKey).raidTodo == #after, #after)
end

-- 6) Main gauche essayée, arme à deux mains portée : l'arme est retirée du calcul
do
  local by = ns:RankIndex().byLoc
  local two, shield = by.INVTYPE_2HWEAPON and by.INVTYPE_2HWEAPON[1], by.INVTYPE_SHIELD and by.INVTYPE_SHIELD[1]
  two, shield = two and two.id, shield and shield.id
  check("objets trouvés dans la base", two and shield, tostring(two) .. " " .. tostring(shield))
  local realE, realS = ns.Equipped, ns.GetItemStatTable
  ns.Equipped = function() return { links = { [16] = "wfo:" .. two }, sets = {} } end
  ns.GetItemStatTable = function(_, l) return l == "wfo:" .. two and { STA = 30, STR = 20 } or { STA = 15 } end
  ns.db.gearPlan = { [ns.charKey] = { [17] = shield } }
  local d = ns._PlanDelta()
  check("bouclier : Endurance -15, Force -20", d.STA == -15 and d.STR == -20, tostring(d.STA) .. " " .. tostring(d.STR))
  ns.db.gearPlan = nil
  ns.Equipped, ns.GetItemStatTable = realE, realS
end

-- 7) Classes de Talents › Planifier : la tienne d'abord, ordre strict
do
  local cmp, sort = nil, table.sort
  table.sort = function(t, f) cmp = f; return sort(t, f) end
  local l = ns.TalentPlanClasses(); table.sort = sort
  check("ta classe d'abord, jamais avant elle-même", l[1] == "WARRIOR" and cmp("WARRIOR", "WARRIOR") == false and cmp("WARRIOR", "MAGE") == true)
end

-- 8) Recettes : « Avant » une seule fois, un nom de quête une seule fois
do
  local e = ns:RecipeBySpell(1229432)
  local n, twice = 0, false
  for _, x in ipairs(e and ns:RecipeSources(e) or {}) do
    if x[1] == "Avant" then
      n = n + 1
      local names = {}
      for q in x[2]:gmatch("«(.-)»") do twice = twice or names[q]; names[q] = true end
    end
  end
  check("Tente du camp : une ligne « Avant », sans répétition", e and n == 1 and not twice, n)
  local beta = false
  for _, rows in pairs(ns.CAMPING) do for _, r in ipairs(rows) do if r:find("bêta", 1, true) or r:find("beta", 1, true) then beta = true end end end
  check("campement : plus un mot de la bêta", not beta)
end

-- 9) Réaux : trois boss, puis combien d'autres
do
  local real = ns.RealDungeons
  local left = {}
  for i = 1, 11 do left[i] = { name = "Boss" .. i, gives = 1 } end
  ns.RealDungeons = function() return { { zid = 2057, name = "Scholomance", n = 11, left = left, done = {} } } end
  ns:ShowHub("reals"); RunTimers()
  local sub
  for _, r in ipairs(WFOHubFrame.rows or {}) do if r.data and r.data.key == "reeld:2057" then sub = r.data.sub end end
  if WFOHubFrame.rows then check("liste courte", sub == "Reste 11 boss : Boss1, Boss2, Boss3 et 8 autres", sub) end
  local h = ns._HeroFrame.side.rows[1].x
  check("fiche du haut : un boss et 10 autres", h and h.sub == "Boss1 et 10 autres", h and h.sub)
  ns.RealDungeons = real
end

-- 10) Ensembles : pas d'armes du rang 14 dans « Par où commencer » sans rang
do
  local real = ns.PvPRank
  ns.PvPRank = function() return 0 end
  ns:ShowHub("sets"); RunTimers()
  local bad
  for _, r in ipairs(ns._HeroFrame.side.rows) do if r.x and tostring(r.x.sub):find("rang 14", 1, true) then bad = r.x.title end end
  check("« Par où commencer » sans rang : rien du rang 14", not bad, bad)
  ns.PvPRank = real
end

-- 11) Fiche d'un objet : la preuve avant les listes « En tête… », et la famille « Unique - Équipé »
do
  local a, b
  local fam = {}
  for id, c in pairs(ns.ITEM_LIMIT) do
    local d = ns.DBItem(id)
    if d and d.loc == "INVTYPE_FINGER" then fam[c] = fam[c] or {}; table.insert(fam[c], id) end
  end
  for _, l in pairs(fam) do if #l > 1 then a, b = l[1], l[2] break end end
  check("deux anneaux d'une même famille", a and b)
  local realE = ns.Equipped
  ns.Equipped = function() return { links = { [11] = "item:" .. b }, sets = {} } end
  local info = ns._HubItemDetail({ id = a })
  ns.Equipped = realE
  if info then
    local at = {}
    for i, l in ipairs(info.lines) do at[l[1]] = at[l[1]] or i end
    check("« Pas ensemble » est dit", at["Pas ensemble"] ~= nil)
    local top = at["En tête avant raid"] or at["En tête avec le raid"] or at["En tête pour"]
    check("la preuve est avant les listes", at["D'où vient l'info"] and top and at["D'où vient l'info"] < top, tostring(at["D'où vient l'info"]) .. " / " .. tostring(top))
  else check("fiche lisible par le test", false) end
end

-- 12) Monter son métier : arrêté par les prix, pas « Objectif atteint »
do
  local realM, realP = ns.MyProfessions, ns.SkillPlan
  local plan = { to = 245, cost = 0, learn = 0, unpriced = 0, crafts = 1, gap = 245, steps = {} }
  ns.MyProfessions = function() return { { name = "Couture", rank = 245, max = 300, skillLine = 197, icon = 1 } } end
  ns.SkillPlan = function() return plan end
  local h = ns._HeroFrame
  ns:OpenPlanPage(197); RunTimers()
  check("prix manquants : le plan le dit", h.line._text == "Plan arrêté à 245 : il manque des prix" and h.side.none._text:find("Lis les prix", 1, true), h.line._text .. " / " .. tostring(h.side.none._text))
  plan.gap, plan.blocked = nil, { rank = 300, level = 35, at = 245 }
  ns:ShowHub("home"); ns:OpenPlanPage(197); RunTimers()
  check("rang fermé par le niveau : le plan le dit", h.line._text:find("Ton niveau", 1, true) == 1, h.line._text)
  ns.MyProfessions, ns.SkillPlan = realM, realP
end

-- 13) Transmogrification : emplacement vide, ni ✗ ni « 0 / 6 au bon matériau » ; la règle dit d'où elle vient
do
  local realL = GetInventoryItemLink
  GetInventoryItemLink = function() end
  ns:ShowHub("transmog"); RunTimers()
  local v, counts, key = WFOHubFrame.tmogView, false, nil
  for _, r in ipairs(WFOHubFrame.rows) do
    if r._shown and r.data and tostring(r.data.key):find("^tmog:") then key = key or r; counts = counts or tostring(r.data.right2):find("au bon matériau", 1, true) end
  end
  check("rien de porté : pas de « 0 / 6 au bon matériau »", key and not counts)
  if key and key.data.onClick then key.data.onClick(); RunTimers() end
  local n, bad = 0, 0
  for _, b in ipairs(v.pieces) do if b.piece then n = n + 1; if (b.mat._text or "") ~= "" then bad = bad + 1 end end end
  check("rien de porté : aucune case marquée ✗", n > 0 and bad == 0, n .. " / " .. bad)
  local said = {}
  local realA = GameTooltip.AddLine
  GameTooltip.AddLine = function(_, t) said[#said + 1] = tostring(t) end
  v.legendHit._scripts.OnEnter(v.legendHit)
  GameTooltip.AddLine = realA
  check("survol de la légende : règle d'après les guides", table.concat(said, " "):find("d'après les guides", 1, true))
  GetInventoryItemLink = realL
end

-- 3) Bas niveau, rien de porté : ni « avant raid », ni « 100 % », ni « Bravo »
do
  PLAYER.level, EQUIPPED = 1, {}
  local realE, realP = ns.Equipped, ns.Progress
  ns.Equipped = function() return { links = {}, sets = {} } end
  ns.Progress = function() return { score = 0, best = 0, pct = 100, ilvl = 0, slotsBest = 0, slotsTotal = 0 } end
  ns:InvalidateCaches()
  ns:ShowHub("home"); RunTimers()
  local v = WFOHubFrame.homeView
  check("rien de porté : pas de niveau d'objet, donc pas de « 100 % »", (ns._CombatStats()[1] or {}).key ~= "ilvl" and v:IsShown())
  ns.Progress = function() return { score = 1, best = 4, pct = 25, ilvl = 5 } end
  local part = ns._CombatStats()[1].tip[1][1]
  check("part : à ton niveau, pas « avant raid »", part:find("à ton niveau", 1, true) and not part:find("raid", 1, true), part)
  ns.Progress = function() return { score = 0, best = 0, pct = 100, ilvl = 0, slotsBest = 0, slotsTotal = 0 } end
  for _, d in ipairs(ns._HomeStats()) do
    if d.key == "stat:upgrades" then check("rien de mieux connu : pas de « tu portes le meilleur »", d.sub:find("à ton niveau", 1, true) ~= nil, d.sub) end
  end
  for _, c in ipairs(ns._HomeCards()) do if c.page == "gear" then check("carte « M'équiper » : pas de part", not c.value:find("%%"), c.value) end end
  ns:ShowHub("sets"); RunTimers()
  local from, bonus
  for _, r in ipairs(WFOHubFrame.rows) do
    if r.data then
      if tostring(r.data.sub):find("dès le niveau", 1, true) then from = true end
      if tostring(r.data.right2):find("^bonus à 2") then bonus = true end
    end
  end
  check("ensembles : niveau et paliers dits sur la ligne", from and bonus)
  ns.Equipped, ns.Progress = realE, realP
end

if fails > 0 then print("LUA ERROR " .. fails) os.exit(1) end
print("AUDIT HUB OK")
