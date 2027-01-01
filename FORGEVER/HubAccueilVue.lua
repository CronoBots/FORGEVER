-- FORGEVER — Mon personnage : l'accueil, la page (01/01/2027, maquette « accueil avec statistiques » validée).
-- À gauche : ton personnage sans décor ni pièces d'équipement (elles sont dans Équipement), ton familier à côté, ton titre,
-- ton nom et ta guilde écrits comme au-dessus de ta tête dans le jeu, tes caractéristiques, tes statistiques de jeu, puis
-- ton or, tes munitions et la guilde en ligne. À droite : « À faire maintenant » (un plan avec ses étapes, trois choses à
-- régler, toute la liste d'un clic) et « Tes progrès » (une carte par sujet allumé). En bas, six raccourcis : tes pages
-- épinglées d'abord. Un sujet coupé n'a pas de carte, les autres prennent sa place.
-- Ce que la page montre : HubAccueil.lua (à faire, chiffres) et Statistiques.lua (statistiques de jeu).
local _, ns = ...
ns.DeferModule("perso", function()
if not ns.HubEnv then return end
if setfenv then setfenv(1, ns.HubEnv) end
local FrEn = ns.FrEn
local GAP, PAD_IN = 10, 14
local ICON, CHECK = "Interface\\Icons\\", "Interface\\RaidFrame\\ReadyCheck-Ready"
local GOLD, WARN, GOOD, BAD = { 1, 0.82, 0.2 }, { 1, 0.62, 0.3 }, { 0.36, 0.9, 0.48 }, { 1, 0.42, 0.38 }
local NAMEPLATE = { 0.384, 0.369, 1 } -- (le nom d'un joueur de ton camp, dans le jeu)
local HEAD, TILE_H, CLASS_H, STAT_H = 40, 50, 46, 39
local RANKS = 14
local function try(fn, ...) local ok, a, b, c = pcall(fn, ...); if ok then return a, b, c end end
local function open(page) return ns.PageOn(page) and function() ns:ShowHub(page) end or nil end
local function refresh() if hub and hub.page == "home" and hub.IsShown and hub:IsShown() then ns:ShowHub("home") end end

ns.ConfortDefine("carte", "Sur l'accueil", {
  { key = "homePet", label = "Ton familier à côté de toi", desc = "Sur l'accueil : le familier du chasseur ou le démon du démoniste, en 3D à côté de ton personnage, avec son nom.", def = true,
    hide = function() local _, c = UnitClass("player"); return c ~= "HUNTER" and c ~= "WARLOCK" end, changed = refresh },
})

---------------------------------------------------------------------------
-- Ton nom, comme au-dessus de ta tête : titre actif, prénom et nom ; ta guilde dessous
---------------------------------------------------------------------------
function ns._HomeName()
  local full = ns:PlayerFullName() or ""
  local first = UnitName and UnitName("player")
  local t = UnitPVPName and try(UnitPVPName, "player")
  if not (ns.isStr(t) and t ~= "" and ns.isStr(first) and first ~= "") then return full end
  if full ~= "" and t:find(full, 1, true) then return t end
  -- (le jeu ne met que le prénom : le nom de famille prend sa place)
  local a, b = t:find(first, 1, true)
  return a and (t:sub(1, a - 1) .. full .. t:sub(b + 1)) or full
end
local function guildName()
  local g = GetGuildInfo and try(GetGuildInfo, "player")
  return ns.isStr(g) and g ~= "" and g or nil
end

---------------------------------------------------------------------------
-- Tes caractéristiques, selon ce que tu joues (six) : lues dans le jeu. { key, label, value, tail, color, tip }
---------------------------------------------------------------------------
local function unitStat(i) local _, eff = try(UnitStat, "player", i); return ns.isNum(eff) and eff or nil end
local function sum3(fn) local a, b, c = try(fn, "player"); return ns.isNum(a) and a + (ns.isNum(b) and b or 0) + (ns.isNum(c) and c or 0) or nil end
local function pct(v) return ns.isNum(v) and HX.dec(string.format("%.1f", v)) .. FrEn(" %", "%") or nil end
local function spellMax(fn)
  local best
  for school = 2, 7 do local v = try(fn, school); if ns.isNum(v) and (not best or v > best) then best = v end end
  return best
end
local READ = {
  agi = function() return "Agilité", unitStat(2) end,
  str = function() return "Force", unitStat(1) end,
  sta = function() return "Endurance", unitStat(3) end,
  int = function() return "Intelligence", unitStat(4) end,
  spi = function() return "Esprit", unitStat(5) end,
  ap = function() return FrEn("Puissance d'attaque", "Attack power"), sum3(UnitAttackPower) end,
  rap = function() return FrEn("Puissance d'attaque", "Attack power"), sum3(UnitRangedAttackPower) end,
  crit = function() return "Critique", pct(try(GetCritChance)) end,
  rcrit = function() return "Critique", pct(try(GetRangedCritChance)) end,
  scrit = function() return "Critique", pct(spellMax(GetSpellCritChance)) end,
  sp = function() return FrEn("Puissance des sorts", "Spell power"), spellMax(GetSpellBonusDamage) end,
  heal = function() return FrEn("Bonus aux soins", "Healing power"), try(GetSpellBonusHealing) end,
  armor = function() local _, eff = try(UnitArmor, "player"); return "Armure", ns.isNum(eff) and eff or nil end,
  dodge = function() return FrEn("Esquive", "Dodge"), pct(try(GetDodgeChance)) end,
  hp = function() return FrEn("Points de vie", "Health"), try(UnitHealthMax, "player") end,
}
local AGILE = { ROGUE = true, HUNTER = true, DRUID = true }
function ns._CombatRole(p)
  p = p or (ns:GetProfile())
  if p.threat then return "tank" elseif p.hit == "spell" then return "caster" elseif p.hit == "ranged" then return "ranged" elseif p.hit == "melee" then return "melee" end
  return p.class and "healer" or "melee"
end
function ns._CombatStats()
  local out = {}
  local p = ns:GetProfile()
  local role = ns._CombatRole(p)
  local main = AGILE[p.class or ""] and "agi" or "str"
  local LIST = { ranged = { "agi", "rap", "rcrit", "hit", "sta" }, melee = { main, "ap", "crit", "hit", "sta" }, tank = { "hp", "sta", "armor", "dodge", "hit" },
    caster = { "int", "sp", "scrit", "hit", "sta" }, healer = { "int", "heal", "scrit", "spi", "sta" } }
  local prog = try(ns.Progress, ns)
  if type(prog) == "table" and ns.isNum(prog.ilvl) and prog.ilvl > 0 then
    local tip = {}
    local low, mode = (UnitLevel("player") or 60) < 60, try(ns.BisMode, ns)
    if (prog.best or 0) > 0 then
      tip[1] = { string.format("%.0f %%", prog.pct or 0) .. " " .. (low and FrEn("du meilleur équipement à ton niveau", "of the best gear at your level")
        or mode == "pvp" and FrEn("du meilleur équipement PvP", "of the best PvP gear") or mode == "raid" and FrEn("du meilleur équipement de raid", "of the best raid gear")
        or FrEn("du meilleur équipement avant raid", "of the best pre-raid gear")) }
    end
    -- (les derniers jours, gardés par l'addon : où tu en étais)
    local hist = ns.db.history and ns.db.history[ns.charKey] or {}
    for i = math.max(1, #hist - 4), #hist do
      local e = hist[i]
      local _, mo, day = tostring(e.d):match("^(%d+)-(%d+)-(%d+)$")
      if day and #hist > 1 then tip[#tip + 1] = { day .. "/" .. mo, string.format("%d %%", e.pct or 0) .. " · " .. HX.dec(string.format("%.1f", e.ilvl or 0)) } end
    end
    out[1] = { key = "ilvl", label = FrEn("Niveau d'objet", "Item level"), value = HX.dec(string.format("%.1f", prog.ilvl)), tip = tip }
  end
  for _, k in ipairs(LIST[role]) do
    if k == "hit" then
      local c = try(ns.GetCurrentHit, ns, p.hit)
      local cap = try(ns.HitCap, ns, p) or 0
      -- (GetCurrentHit rend les points puis le pourcentage ; HitBreakdown donne directement le pourcentage)
      local now = try(ns.HitBreakdown, ns, p.hit)
      if ns.isNum(now) and c ~= nil then
        out[#out + 1] = { key = "hit", label = "Toucher", value = pct(now), tail = cap > 0 and string.format(FrEn("sur %s", "of %s"), HX.dec(string.format("%g", cap))) or nil,
          color = cap > 0 and now < cap - 0.05 and GOLD or nil,
          tip = cap > 0 and { { now < cap - 0.05 and string.format(FrEn("Encore %s avant de ne plus jamais rater.", "%s more and you never miss."), pct(cap - now))
            or FrEn("Tu ne rates plus : inutile d'en prendre davantage.", "You never miss: no need for more.") } } or nil }
      end
    else
      local label, v = READ[k]()
      if ns.isNum(v) then v = ns.BigNum(math.floor(v + 0.5)) end
      if ns.isStr(v) then out[#out + 1] = { key = k, label = label, value = v } end
    end
  end
  return out
end

---------------------------------------------------------------------------
-- Ton familier (chasseur) ou ton démon (démoniste) : { name, word, color } ; nil : pas avec toi, ou une autre classe
---------------------------------------------------------------------------
local MOOD = { { "mécontent", "unhappy", BAD }, { "satisfait", "content", WARN }, { "heureux", "happy", GOOD } }
function ns._HomePet()
  local _, class = UnitClass("player")
  if (class ~= "HUNTER" and class ~= "WARLOCK") or not ns:ConfortOn("homePet") then return nil end
  if try(UnitExists, "pet") ~= true then return nil end
  local name = try(UnitName, "pet")
  local o = { class = class, name = ns.isStr(name) and name ~= "" and name or (class == "HUNTER" and FrEn("Ton familier", "Your pet") or FrEn("Ton démon", "Your demon")) }
  if class == "HUNTER" then
    local m = ns._PetHappiness and MOOD[try(ns._PetHappiness) or 0]
    if m then o.word, o.color = FrEn(m[1], m[2]), m[3] end
  else
    local fam = UnitCreatureFamily and try(UnitCreatureFamily, "pet")
    if ns.isStr(fam) and fam ~= o.name then o.word = fam end
  end
  return o
end

---------------------------------------------------------------------------
-- Le plan (« À faire maintenant ») : la pièce à aller chercher et ses étapes — celles des objectifs suivis (Buts.lua),
-- pour que « Suivre ce plan » montre à l'écran exactement la même chose. D'abord une pièce de ta liste de souhaits (celle à
-- qui il reste le moins d'étapes), sinon ta meilleure amélioration. Rien à gagner : la première chose à régler.
-- { item, over, title, quality, icon, sub, steps = { { text, cur, need, done } }, left = étapes qui restent, at, followed }
---------------------------------------------------------------------------
local function planOf(id)
  local G = ns.Goals
  if not (G and G.kinds.item) then return nil end
  local o = try(G.kinds.item, { kind = "item", id = id })
  if type(o) ~= "table" or o.done or #(o.steps or {}) == 0 then return nil end
  local p = { item = id, title = ns._HomeItemName(id) or o.title, quality = o.quality, icon = o.icon, steps = {}, left = 0, followed = G.on() and G.has("item", id) }
  local started
  for _, s in ipairs(o.steps) do
    if not s.done then
      started = true; p.left = p.left + 1
      p.at = p.at or s.at
    end
    if started and not s.done and #p.steps < 3 then p.steps[#p.steps + 1] = s end
  end
  return p.left > 0 and p or nil
end
function ns._HomePlan()
  local best
  local src = {}
  -- Ta liste de souhaits (ce personnage) : les douze premières, la plus proche d'être à toi
  if ns.PageOn("wish") then
    local ids = {}
    for id in pairs(try(ns.Wishlist, ns) or {}) do if ns.isNum(id) then ids[#ids + 1] = id end end
    table.sort(ids, function(a, b) return a > b end)
    for i = 1, math.min(12, #ids) do
      local p = planOf(ids[i])
      if p and (not best or p.left < best.left or (p.left == best.left and p.at and not best.at)) then best = p end
    end
    if best then best.over = FrEn("De ta liste de souhaits", "From your wishlist") end
  end
  local gain = {}
  if ns.PageOn("upgrades") or ns.PageOn("gear") then
    for slot, up in pairs(try(bestBySlot) or {}) do
      if ns.SLOT_NAMES[slot] and not ns:IsLocked(slot) and up.d then
        if not gain[up.d.id] then src[#src + 1] = up end
        gain[up.d.id] = math.max(gain[up.d.id] or 0, up.pct or 0)
      end
    end
  end
  if not best then
    table.sort(src, function(a, b) if a.pct ~= b.pct then return a.pct > b.pct end return a.d.id < b.d.id end)
    local first
    for i = 1, math.min(6, #src) do
      local p = planOf(src[i].d.id)
      first = first or p
      -- (la plus forte qu'on sait situer ; aucune : la plus forte)
      if p and p.at then best = p break end
    end
    best = best or first
    if best then best.over = FrEn("Ta meilleure amélioration", "Your best upgrade") end
  end
  if not best then return nil end
  local d = ns.DBItem and ns.DBItem(best.item)
  local from = d and try(ns.SourceLine, d)
  local g = gain[best.item]
  best.sub = (g and g > 0 and string.format("|cff5ce67a+%.0f %%|r", g) or "") .. (g and g > 0 and ns.isStr(from) and "  ·  " or "") .. (ns.isStr(from) and ns.Tr(from) or "")
  return best
end
-- « Suivre ce plan » : la pièce devient un objectif à l'écran (sous les quêtes du jeu) et la flèche part vers l'étape
function ns._HomeFollow(p)
  local G = ns.Goals
  if not (G and type(p) == "table" and p.item) then return end
  if not G.on() then ns:SetConfort("goals", true) end -- (c'est ce que le bouton promet)
  if not G.has("item", p.item) then
    local ok, why = G.follow("item", p.item)
    if not ok and why ~= "have" then return end
  end
  for _, g in ipairs(G.list()) do
    if g.kind == "item" and g.id == p.item then
      if G.steps(g).at then G.go(g) end
      break
    end
  end
  refresh()
end

---------------------------------------------------------------------------
-- « Tes progrès » : les grandes cartes (améliorations, rang) et les petites (trois au plus). Lues dans ns._HomeStats.
-- { key, icon, label, value, tail, color, lines = { { gauche, droite, couleur } }, foot = { gauche, droite, couleur },
--   items = { { id, name, sub, right } }, rank = { … }, page, go }
---------------------------------------------------------------------------
local function rankCard(d)
  local p = try(ns.PvPInfo, ns) or {}
  local o = { key = "pvp", icon = d.icon, label = FrEn("Rang PvP", "PvP rank"), page = "pvp", lines = {} }
  local rank = ns.isNum(p.rank) and p.rank or 0
  local sub = {}
  if rank > 0 then sub[1] = FrEn("Rang ", "Rank ") .. rank end
  local part
  if ns.isNum(p.rankCur) and ns.isNum(p.rankMax) and p.rankMax > 0 then
    part = p.rankCur / p.rankMax
    sub[#sub + 1] = string.format(FrEn("encore %s points", "%s points to go"), ns.BigNum(math.max(0, p.rankMax - p.rankCur)))
  elseif rank >= RANKS then sub[#sub + 1] = FrEn("rang maximum", "highest rank") end
  o.rank = { n = rank, horde = p.horde, name = rank > 0 and ns.isStr(p.rankName) and p.rankName or FrEn("Pas encore de rang", "No rank yet"), sub = table.concat(sub, ", "), part = part }
  local today = ns.BGToday and try(ns.BGToday)
  if type(today) == "table" and ns.isNum(today.n) and today.n > 0 then
    o.lines[#o.lines + 1] = { FrEn("Aujourd'hui", "Today"), string.format(FrEn(today.w > 1 and "%d victoires sur %d" or "%d victoire sur %d", "%d of %d won"), today.w, today.n), today.w * 2 >= today.n and GOOD or nil }
  end
  if ns.isNum(p.weekRank) and p.weekRank > 0 and rank < RANKS then
    o.lines[#o.lines + 1] = { FrEn("Cette semaine", "This week"), p.weekRank > rank and string.format(FrEn("rang %d possible", "rank %d possible"), p.weekRank) or FrEn("plafond atteint", "cap reached"), p.weekRank <= rank and WARN or nil }
  end
  if ns.isNum(p.wHK) and p.wHK > 0 then o.lines[#o.lines + 1] = { FrEn("Victoires honorables, semaine", "Honorable kills, week"), ns.BigNum(p.wHK) } end
  local c = (UnitLevel("player") or 0) >= 10 and try(ns.CallToArms, ns)
  if type(c) == "table" and ns.isStr(c.name) then o.foot = { FrEn("Appel : ", "Call: ") .. c.name, c.left and ns.SpanText(c.left) or "" } end
  return o
end
local function raidCard(d)
  local list = try(ns.OpenRaids, ns) or {}
  local o = { key = "raids", icon = d.icon, label = FrEn("Raids de la semaine", "Raids this week"), page = "saves", lines = {} }
  local done = 0
  for _, r in ipairs(list) do
    local s, unknown = ns:SaveOf(ns.charKey, r)
    local lock = not s and try(ns.RaidLock, ns, r.map) or nil
    if s then done = done + 1 end
    o.lines[#o.lines + 1] = { ns.RaidName(r) or "", s and FrEn("fait", "done") or lock and FrEn("accès à finir", "access needed") or unknown and "?" or FrEn("libre", "free"), not s and (lock and GOLD or not unknown and GOOD) or nil }
    if lock and not o.foot and ns.isNum(lock.total) and lock.total > 0 then o.foot = { ns.Tr(lock.a.name), lock.done .. " / " .. lock.total, GOLD } end
  end
  o.value = done .. " / " .. #list
  local at = try(ns.RaidReset, ns)
  if ns.isNum(at) and at > time() then o.tail = FrEn("remise à zéro : ", "reset: ") .. ns.SpanText(at - time()) end
  return o
end
local function repCard(d)
  local o = { key = "reps", icon = d.icon, label = FrEn("Réputations", "Reputations"), value = d.value, tail = FrEn("du prochain rang", "of the next rank"), page = "reps", go = d.go, lines = {} }
  for i = 1, math.min(4, #(d.close or {})) do
    local c = d.close[i]
    o.lines[i] = { c.name, string.format(FrEn("%s avant %s", "%s to %s"), ns.BigNum(c.left), ns.Tr(c.rank)) }
  end
  return o
end
local function realCard()
  if not ((UnitLevel("player") or 0) >= 60 and ns.PageOn("reals") and ns.RealDungeons) then return nil end
  local list, left = try(ns.RealDungeons, ns), 0
  if type(list) ~= "table" or #list == 0 then return nil end
  local o = { key = "reals", icon = ICON .. "INV_Misc_Coin_04", label = FrEn("Réaux du jour", "Today's Reals"), page = "reals", lines = {} }
  for _, x in ipairs(list) do
    left = left + x.n
    if x.n > 0 and #o.lines < 4 then o.lines[#o.lines + 1] = { x.name, "+" .. x.n, GOOD } end
  end
  o.value, o.tail = tostring(left), left > 0 and FrEn("encore à gagner", "still to earn") or FrEn("tout est gagné", "all earned")
  local have, max = try(ns.RealCount, ns)
  local at = try(ns.RealReset, ns)
  if ns.isNum(have) then
    o.foot = { FrEn("Ta bourse : ", "You have: ") .. have .. (max and (" / " .. max) or ""), ns.isNum(at) and at > ns.ServerNow() and (FrEn("fin dans ", "ends in ") .. ns.SpanText(at - ns.ServerNow())) or "" }
  end
  return o
end
function ns._HomeProgress(stats)
  local by = {}
  for _, d in ipairs(stats or ns._HomeStats()) do by[d.key] = d end
  local big, small = {}, {}
  local up = by["stat:upgrades"]
  if up then
    local n = up.n or 0
    local o = { key = "upgrades", icon = up.icon, page = "upgrades", label = n > 0 and ns.N(n, FrEn("emplacement à améliorer", "slot to improve"), FrEn("emplacements à améliorer", "slots to improve")) or up.label, items = {} }
    for i, r in ipairs(up.rows or {}) do o.items[i] = { id = r.id, sub = r.sub, right = r.right, go = r.onClick } end
    if n == 0 then o.text = up.sub end
    if up.first and ns.PageOn("instances") then
      local zone = up.first.zone
      o.foot = { FrEn("D'abord : ", "First: ") .. ns.Tr(ns.InstanceName(zone) or ""), ns.N(up.first.n, "objet", "objets") }
      o.footGo = function() hub.instSel, hub.instBoss = zone, false; ns:ShowHub("instances") end
    end
    big[#big + 1] = o
  end
  if by["stat:pvp"] then big[#big + 1] = rankCard(by["stat:pvp"]) end
  local function plain(d) small[#small + 1] = { key = d.key, icon = d.icon, label = d.label, value = d.value, tail = d.key ~= "stat:profs" and d.sub or nil, pct = d.pct, lines = d.key ~= "stat:level" and d.lines or {}, page = d.page, go = d.go } end
  if by["stat:level"] then plain(by["stat:level"]) end
  if by["stat:raids"] then small[#small + 1] = raidCard(by["stat:raids"]) end
  if by["stat:rep"] then small[#small + 1] = repCard(by["stat:rep"]) end
  local r = #small < 3 and realCard() or nil
  if r then small[#small + 1] = r end
  for _, k in ipairs({ "stat:profs", "stat:ench", "stat:bags" }) do if #small < 3 and by[k] then plain(by[k]) end end
  return big, small
end

---------------------------------------------------------------------------
-- Les six raccourcis du bas : tes pages épinglées, puis ce que ton personnage accumule
---------------------------------------------------------------------------
local kept = {} -- (les totaux longs à compter : gardés trente secondes)
local function slow(key, fn)
  local now = GetTime and GetTime() or 0
  local k = kept[key]
  if k and now - k.at < 30 and now >= k.at and k.who == ns.charKey then return k.a, k.b, k.c end
  local a, b, c = try(fn)
  kept[key] = { at = now, who = ns.charKey, a = a, b = b, c = c }
  return a, b, c
end
ns._HomeForget = function() kept = {} end -- (tests)
local function of(n, all) return string.format(FrEn("%s sur %s", "%s of %s"), ns.BigNum(n), ns.BigNum(all)) end
function ns._HomeShortcuts()
  local out, seen = {}, {}
  local function add(page, title, sub, icon) if #out < 6 and not seen[page] then seen[page] = true; out[#out + 1] = { page = page, title = title, sub = sub, icon = icon } end end
  for _, c in ipairs(ns._HomePins()) do add(c.page, c.title, c.value or c.hint, c.icon) end
  if ns.PageOn("achievements") and ns.AchievementTotals then
    local _, n, all = slow("ach", ns.AchievementTotals)
    add("achievements", FrEn("Hauts faits", "Achievements"), ns.isNum(all) and all > 0 and of(n, all) or "", ICON .. "Achievement_Level_60")
  end
  if ns.PageOn("heritage") and ns.HeritageTotals then
    local n, all, pts, left = nil, nil, nil, nil
    local t = slow("her", function() return { ns.HeritageTotals() } end)
    if type(t) == "table" then n, all, pts, left = t[1], t[2], t[3], t[4] end
    add("heritage", "Héritage", ns.isNum(all) and all > 0 and ((ns.isNum(pts) and (pts > 0 or (left or 0) > 0)) and (ns.N(pts, "point", "points") .. ((left or 0) > 0 and string.format(FrEn(", encore %d", ", %d left"), left) or "")) or of(n, all)) or "", ICON .. "INV_Crown_01")
  end
  if ns.PageOn("collection") and ns.CollectionList then
    local own, all = slow("coll", function()
      if not ns.CollectionKnowsOwned("m") then return nil end
      local l, n = ns.CollectionList("m"), 0
      for _, x in ipairs(l) do if x.owned then n = n + 1 end end
      return n, #l
    end)
    add("collection", "Montures, mascottes", ns.isNum(all) and all > 0 and (FrEn("montures : ", "mounts: ") .. of(own, all)) or "", ICON .. "Ability_Mount_RidingHorse")
  end
  if ns.PageOn("books") and ns.LibraryBooks then
    local list, n = try(ns.LibraryBooks)
    add("books", FrEn("Livres", "Books"), type(list) == "table" and #list > 0 and (FrEn("rapportés : ", "turned in: ") .. of(n.done, #list)) or "", ICON .. "INV_Misc_Book_11")
  end
  if ns.PageOn("bags") then
    local free
    for _, d in ipairs(ns._homeNowStats or {}) do if d.key == "stat:bags" then free = d end end
    add("bags", "Sacs et banque", free and free.value .. " " .. free.sub or "", ICON .. "INV_Misc_Bag_08")
  end
  if ns.PageOn("chars") then
    local n = 0
    for k in pairs(ns.db and ns.db.chars or {}) do if not (ns.CharHidden and ns.CharHidden(k)) then n = n + 1 end end
    add("chars", FrEn("Mes persos", "My characters"), ns.N(math.max(1, n), "personnage", "personnages"), ICON .. "INV_Misc_GroupLooking")
  end
  if #out < 6 then for _, c in ipairs(ns._HomeCards()) do add(c.page, c.title, c.value, c.icon) end end
  return out
end

---------------------------------------------------------------------------
-- Construction
---------------------------------------------------------------------------
local function fs(parent, role, justify, wrap)
  local t = ns.UIText(parent, role); t:SetJustifyH(justify or "LEFT"); t:SetWordWrap(wrap and true or false)
  return t
end
local function crop(t) t:SetTexCoord(0.08, 0.92, 0.08, 0.92) end
local function tip(self, fill)
  GameTooltip:SetOwner(self, "ANCHOR_TOP"); fill(GameTooltip); GameTooltip:Show()
end
-- Un cadre qui se clique : fond, survol
local function plate(parent, r)
  local b = CreateFrame("Button", nil, parent)
  b.hover, b.d = false, false
  b.box = box(b, "BACKGROUND", r or 8)
  function b:Paint()
    local on = self.hover and self.d and self.d.click
    self.box:SetColors(on and skin().hover or ns._Tones().well, on and accent() or skin().border)
  end
  b:SetScript("OnEnter", function(self)
    self.hover = true; self:Paint()
    if self.Tip and self.d then tip(self, function(tt) self:Tip(tt) end) end
  end)
  b:SetScript("OnLeave", function(self) self.hover = false; self:Paint(); GameTooltip:Hide() end)
  b:SetScript("OnClick", function(self) GameTooltip:Hide(); if self.d and self.d.click then self.d.click() end end)
  return b
end

-- Une chose à régler (ou une carte « Que faire maintenant ») : icône, titre, une ligne, et la flèche ou « M'y emmener »
local function newTile(v)
  local b = plate(v)
  b.icon = b:CreateTexture(nil, "ARTWORK", nil, 1); b.icon:SetSize(34, 34); b.icon:SetPoint("LEFT", 8, 0); crop(b.icon)
  b.check = b:CreateTexture(nil, "OVERLAY", nil, 2); b.check:SetTexture(CHECK); b.check:SetSize(20, 20); b.check:SetPoint("CENTER", b.icon); b.check:Hide()
  b.chev = fs(b, "section", "RIGHT"); b.chev:SetPoint("RIGHT", -12, 0); b.chev:SetText("›")
  b.go = makeButton(b, FrEn("M'y emmener", "Take me there"), 104, 28, function() GameTooltip:Hide(); if b.d and b.d.now then ns._HomeTakeMe(b.d.now) end end, "primary")
  b.go:SetPoint("RIGHT", -8, 0); b.go.tip = FrEn("Pose un repère et lance la flèche.", "Sets a pin and starts the arrow."); b.go:Hide()
  b.title = fs(b, "body"); b.title:SetPoint("TOPLEFT", b.icon, "TOPRIGHT", 10, -1)
  b.sub = fs(b, "meta"); b.sub:SetPoint("TOPLEFT", b.title, "BOTTOMLEFT", 0, -3)
  function b:Tip(tt)
    local d = self.d
    if d.over then tt:AddLine(d.over, 1, 0.82, 0) end
    ns.TrAdd(tt, d.title, 1, d.over and 1 or 0.82, d.over and 1 or 0, true)
    if d.done then ns.TrAdd(tt, FrEn("Fait aujourd'hui.", "Done today."), GOOD[1], GOOD[2], GOOD[3])
    elseif (d.sub or "") ~= "" then ns.TrAdd(tt, d.sub, 1, 1, 1, true) end
    if d.click then ns.TrAdd(tt, FrEn("Clic : y aller", "Click: go there"), 0.7, 0.72, 0.78) end
  end
  return b
end
local function fillTile(b, d, x, y, w)
  local s, t = skin(), ns._Tones()
  b.d, b.hover = d, false
  b:ClearAllPoints(); b:SetPoint("TOPLEFT", x, -y); b:SetSize(w, TILE_H)
  b.icon:SetTexture(d.icon); b.icon:SetDesaturated(d.done and true or false); b.check:SetShown(d.done and true or false)
  b.title:SetText(ns.Tr(d.title or "")); b.title:SetTextColor(rgb(d.done and t.label or s.text))
  b.sub:SetText(d.done and FrEn("Fait aujourd'hui", "Done today") or ns.Tr(d.sub or "")); b.sub:SetTextColor(rgb(d.done and GOOD or t.label))
  b.go:SetShown(d.now ~= nil); if d.now then b.go:Restyle() end
  b.chev:SetShown(d.now == nil and d.click ~= nil); b.chev:SetTextColor(rgb(accent()))
  local tw = w - 52 - (d.now and 120 or d.click and 26 or 10)
  b.title:SetWidth(tw); b.sub:SetWidth(tw)
  b:Paint(); b:Show()
end
local function rowTile(d) return { title = d.title, sub = d.sub, icon = d.icon, done = d.done, click = d.onClick } end

-- Une carte de « Tes progrès »
local LINE, ITEM = 18, 40
local function newCard(v)
  local b = plate(v)
  b.icon = b:CreateTexture(nil, "ARTWORK", nil, 1); b.icon:SetSize(20, 20); b.icon:SetPoint("TOPLEFT", PAD_IN, -11); crop(b.icon)
  b.chev = fs(b, "section", "RIGHT"); b.chev:SetPoint("TOPRIGHT", -PAD_IN, -11); b.chev:SetText("›")
  b.label = fs(b, "body"); b.label:SetPoint("LEFT", b.icon, "RIGHT", 9, 0); b.label:SetPoint("RIGHT", b.chev, "LEFT", -8, 0)
  b.value = fs(b, "title"); b.value:SetPoint("TOPLEFT", PAD_IN, -38)
  b.tail = fs(b, "meta"); b.tail:SetPoint("BOTTOMLEFT", b.value, "BOTTOMRIGHT", 9, 2); b.tail:SetPoint("RIGHT", b, "RIGHT", -PAD_IN, 0)
  b.text = fs(b, "body", "LEFT", true); b.text:SetPoint("TOPLEFT", PAD_IN, -44); b.text:SetPoint("RIGHT", -PAD_IN, 0)
  b.lines, b.items, b.segs, b.rk = {}, {}, {}, false
  b.sep = b:CreateTexture(nil, "ARTWORK", nil, 0); b.sep:SetTexture(WHITE); b.sep:SetHeight(1)
  b.sep:SetPoint("BOTTOMLEFT", PAD_IN, 33); b.sep:SetPoint("BOTTOMRIGHT", -PAD_IN, 33)
  local f = CreateFrame("Button", nil, b); b.foot = f
  f:SetHeight(30); f:SetPoint("BOTTOMLEFT", 2, 2); f:SetPoint("BOTTOMRIGHT", -2, 2)
  f.right = fs(f, "meta", "RIGHT"); f.right:SetPoint("RIGHT", 2 - PAD_IN, 0)
  f.left = fs(f, "meta"); f.left:SetPoint("LEFT", PAD_IN - 2, 0); f.left:SetPoint("RIGHT", f.right, "LEFT", -8, 0)
  f:SetScript("OnEnter", function() b:GetScript("OnEnter")(b); f.left:SetTextColor(rgb(accent())) end)
  f:SetScript("OnLeave", function() b:GetScript("OnLeave")(b); f.left:SetTextColor(rgb(skin().text)) end)
  f:SetScript("OnClick", function() GameTooltip:Hide(); local d = b.d; if d and d.footGo then d.footGo() elseif d and d.click then d.click() end end)
  b.track = b:CreateTexture(nil, "ARTWORK", nil, 0); b.track:SetTexture(WHITE); b.track:SetHeight(3); b.track:SetPoint("BOTTOMLEFT", PAD_IN, 12); b.track:SetPoint("BOTTOMRIGHT", -PAD_IN, 12)
  b.fill = b:CreateTexture(nil, "ARTWORK", nil, 1); b.fill:SetTexture(WHITE); b.fill:SetHeight(3); b.fill:SetPoint("LEFT", b.track, "LEFT")
  return b
end
local function cardLine(b, i)
  local l = b.lines[i]
  if not l then
    l = { right = fs(b, "meta", "RIGHT"), left = fs(b, "meta") }
    l.left:SetPoint("RIGHT", l.right, "LEFT", -8, 0)
    b.lines[i] = l
  end
  return l
end
local function cardItem(b, i)
  local r = b.items[i]
  if r then return r end
  r = CreateFrame("Button", nil, b); b.items[i] = r
  r:SetHeight(ITEM)
  r.icon = r:CreateTexture(nil, "ARTWORK", nil, 1); r.icon:SetSize(32, 32); r.icon:SetPoint("LEFT", 0, 0); crop(r.icon)
  r.right = fs(r, "body", "RIGHT"); r.right:SetPoint("RIGHT", 0, 0)
  r.name = fs(r, "body"); r.name:SetPoint("TOPLEFT", r.icon, "TOPRIGHT", 10, 0); r.name:SetPoint("RIGHT", r.right, "LEFT", -8, 0)
  r.sub = fs(r, "meta"); r.sub:SetPoint("TOPLEFT", r.name, "BOTTOMLEFT", 0, -2); r.sub:SetPoint("RIGHT", r.right, "LEFT", -8, 0)
  r:SetScript("OnEnter", function(self)
    b:GetScript("OnEnter")(b)
    if self.id then GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); pcall(GameTooltip.SetHyperlink, GameTooltip, "item:" .. self.id); GameTooltip:Show() end
  end)
  r:SetScript("OnLeave", function() b:GetScript("OnLeave")(b) end)
  r:SetScript("OnClick", function(self) GameTooltip:Hide(); if self.go then self.go() end end)
  return r
end
-- Le rang : l'insigne dans son anneau, le titre, et une case par rang
local function drawRank(b, d, w, y)
  local s, a, t = skin(), accent(), ns._Tones()
  local k = b.rk
  if not k then
    k = {}; b.rk = k
    k.ring = b:CreateTexture(nil, "ARTWORK", nil, 1); k.ring:SetSize(62, 62); k.ring:SetPoint("TOPLEFT", PAD_IN - 4, -36)
    k.icon = b:CreateTexture(nil, "ARTWORK", nil, 2); k.icon:SetSize(36, 36); k.icon:SetPoint("CENTER", k.ring)
    k.name = fs(b, "title"); k.name:SetPoint("TOPLEFT", k.ring, "TOPRIGHT", 10, -10); k.name:SetPoint("RIGHT", b, "RIGHT", -PAD_IN, 0)
    k.sub = fs(b, "meta"); k.sub:SetPoint("TOPLEFT", k.name, "BOTTOMLEFT", 0, -3); k.sub:SetPoint("RIGHT", b, "RIGHT", -PAD_IN, 0)
  end
  local r = d.rank
  k.ring:SetShown(r ~= nil); k.icon:SetShown(r ~= nil); k.name:SetShown(r ~= nil); k.sub:SetShown(r ~= nil)
  for i = 1, r and RANKS or #b.segs do
    local g = b.segs[i]
    if r and not g then
      g = { bg = b:CreateTexture(nil, "ARTWORK", nil, 0), on = b:CreateTexture(nil, "ARTWORK", nil, 1) }
      for _, x in pairs(g) do x:SetTexture(WHITE); x:SetHeight(5) end
      g.on:SetPoint("LEFT", g.bg, "LEFT"); b.segs[i] = g
    end
    if r then
      local sw = (w - 2 * PAD_IN - (RANKS - 1) * 4) / RANKS
      g.bg:ClearAllPoints(); g.bg:SetPoint("TOPLEFT", PAD_IN + (i - 1) * (sw + 4), -104); g.bg:SetWidth(sw); g.bg:SetVertexColor(1, 1, 1, 0.12)
      local p = i <= r.n and 1 or i == r.n + 1 and math.min(1, r.part or 0) or 0
      g.on:SetWidth(math.max(1, sw * p)); g.on:SetVertexColor(rgb(i <= r.n and GOOD or GOLD))
      g.bg:Show(); g.on:SetShown(p > 0)
    elseif g then g.bg:Hide(); g.on:Hide() end
  end
  if not r then return y end
  if not ns.PvPArt(k.ring, "RewardRing") then k.ring:Hide() end
  if r.n > 0 then ns.PvPBadge(k.icon, r.n, r.horde); k.icon:SetTexCoord(0, 1, 0, 1) else k.icon:SetTexture(d.icon) end
  k.name:SetText(r.name); k.name:SetTextColor(rgb(s.text)); k.sub:SetText(r.sub); k.sub:SetTextColor(rgb(t.label))
  return 118
end
local function fillCard(b, d, x, y, w, h)
  local s, a, t = skin(), accent(), ns._Tones()
  d.click = d.go or (d.page and open(d.page))
  b.d, b.hover = d, false
  b:ClearAllPoints(); b:SetPoint("TOPLEFT", x, -y); b:SetSize(w, h)
  b.icon:SetTexture(d.icon); b.label:SetText(d.label or ""); b.label:SetTextColor(rgb(s.text))
  b.chev:SetTextColor(rgb(t.label)); b.chev:SetShown(d.click ~= nil)
  b.value:SetShown(d.value ~= nil); b.tail:SetShown(d.value ~= nil)
  b.value:SetText(d.value or ""); b.value:SetTextColor(rgb(d.color or s.text)); b.tail:SetText(d.tail or ""); b.tail:SetTextColor(rgb(t.label))
  b.text:SetShown(d.text ~= nil); b.text:SetText(d.text or ""); b.text:SetTextColor(rgb(t.label))
  -- (carte trop basse : le pied laisse la place aux lignes)
  local foot = d.foot and h >= 128
  b.foot:SetShown(foot and true or false); b.sep:SetShown(foot and true or false)
  if foot then
    b.sep:SetVertexColor(1, 1, 1, 0.1)
    b.foot.left:SetText(d.foot[1] or ""); b.foot.left:SetTextColor(rgb(s.text)); b.foot.right:SetText(d.foot[2] or ""); b.foot.right:SetTextColor(rgb(d.foot[3] or t.label))
  end
  local bar = d.pct and not foot
  b.track:SetShown(bar and true or false); b.fill:SetShown(bar and d.pct > 0 or false)
  if bar then b.track:SetVertexColor(1, 1, 1, 0.12); b.fill:SetVertexColor(rgb(a)); ns.Motion.Width(b.fill, math.max(2, math.min(1, d.pct / 100) * (w - 2 * PAD_IN))) end
  local bottom = foot and 36 or bar and 20 or 8
  local top = drawRank(b, d, w, d.value and 66 or 38)
  -- Les pièces, puis les lignes : autant que la hauteur en tient, jamais coupées
  local n = math.min(#(d.items or {}), math.max(0, math.floor((h - top - bottom) / ITEM)))
  for i = 1, math.max(n, #b.items) do
    local e = i <= n and d.items[i] or nil
    local r = e and cardItem(b, i) or b.items[i]
    r:SetShown(e ~= nil); r.id, r.go = e and e.id or false, e and e.go or false
    if e then
      r:ClearAllPoints(); r:SetPoint("TOPLEFT", PAD_IN, -(top + (i - 1) * ITEM)); r:SetPoint("RIGHT", b, "RIGHT", -PAD_IN, 0)
      local _, q = itemName(e.id)
      r.icon:SetTexture(itemIcon(e.id)); r.name:SetText(ns._HomeItemName(e.id) or ""); r.name:SetTextColor(rgb(ns.QTEXT[q or 1] or s.text))
      r.sub:SetText(ns.Tr(e.sub or "")); r.sub:SetTextColor(rgb(t.label)); r.right:SetText(e.right or ""); r.right:SetTextColor(rgb(GOOD))
    end
  end
  local m = math.min(#(d.lines or {}), math.max(0, math.floor((h - top - bottom) / LINE)))
  for i = 1, math.max(m, #b.lines) do
    local e = i <= m and d.lines[i] or nil
    local l = e and cardLine(b, i) or b.lines[i]
    l.left:SetShown(e ~= nil); l.right:SetShown(e ~= nil)
    if e then
      local ly = -(top + 2 + (i - 1) * LINE)
      l.right:SetPoint("TOPRIGHT", -PAD_IN, ly); l.left:SetPoint("TOPLEFT", PAD_IN, ly)
      l.left:SetText(e[1] or ""); l.left:SetTextColor(rgb(t.label)); l.right:SetText(e[2] or ""); l.right:SetTextColor(rgb(e[3] or s.text))
    end
  end
  b.shownItems, b.shownLines = n, m
  b:Paint(); b:Show()
end

-- Ton personnage et ton familier : aucun décor, la page derrière
local AROUND = 1.15
local FEET, FEET_IN = 30, 0.825 -- (pieds à 30 px du bas de la zone ; ils sont à 82,5 % de la vue 3D du jeu)
local function pose(h, H, w0, pet)
  local m = h.model
  local w, mh = ns._ArmoryModelSize()
  -- (les proportions de la page Équipement : la caméra du jeu règle la taille sur la largeur, tout le corps reste visible)
  local k = math.min((H - FEET - 62) / FEET_IN / mh, w0 * 0.86 / w)
  w, mh = w * k, mh * k
  -- (une vue plus grande autour du même centre et une caméra reculée d'autant : le personnage garde sa taille, et une
  -- épaulière à cornes n'est plus coupée net au bord de la vue — captures du 01/01/2027)
  m:ClearAllPoints(); m:SetSize(w * AROUND, mh * AROUND)
  m:SetPoint("TOP", h, "TOPLEFT", w0 * (pet and 0.40 or 0.43), FEET_IN * mh - (H - FEET) + (AROUND - 1) / 2 * mh)
  m:SetHitRectInsets((AROUND - 1) / 2 * w, (AROUND - 1) / 2 * w, (AROUND - 1) / 2 * mh, (AROUND - 1) / 2 * mh) -- (le clic : comme avant)
  local function camera()
    pcall(m.SetUnit, m, "player")
    if m.RefreshCamera then pcall(m.RefreshCamera, m) end
    pcall(m.SetCamDistanceScale, m, AROUND)
    pcall(m.SetFacing, m, m.facing or 0)
  end
  local key = math.floor(w) .. "x" .. math.floor(mh)
  if ns._ModelSame(m, key) then return end
  camera()
  -- (à la première ouverture, le jeu règle la caméra avant que le cadre ait sa taille : reposée à l'image suivante)
  if m.posed ~= key then m.posed = key; C_Timer.After(0, function() if m:IsVisible() then camera() end end) end
end
local function posePet(h, pet, H, w0)
  local m = h.pet
  if not pet then if m then m:Hide(); m.has = false end return end
  if not m then
    local ok, x = pcall(CreateFrame, "PlayerModel", nil, h)
    m = ok and type(x) == "table" and x or false
    h.pet = m
    if m then
      m.has = false
      m:SetFrameLevel((h.model:GetFrameLevel() or 1) + 2); pcall(m.EnableMouse, m, false); ns.Fade3D(m)
      m:SetScript("OnModelLoaded", function(self) pcall(self.SetCamDistanceScale, self, 1.25); pcall(self.SetFacing, self, 0.5) end)
      m:HookScript("OnHide", function(self) self.has = false end)
    end
  end
  if not m then return end
  m:ClearAllPoints(); m:SetPoint("BOTTOMRIGHT", h, "TOPLEFT", w0, -(H - 8)); m:SetSize(math.floor(w0 * 0.52), math.floor(math.min(H * 0.46, 250)))
  m:Show()
  local id = tostring(UnitGUID and try(UnitGUID, "pet") or "") .. pet.name
  if m.has ~= id then
    m.has = id
    if not pcall(m.SetUnit, m, "pet") then m:Hide() end
  end
end

local function build(v)
  local h = CreateFrame("Frame", nil, v); v.hero = h
  h:SetPoint("TOPLEFT"); h.pet = false
  local m = CreateFrame("DressUpModel", nil, h); h.model = m
  ns.Fade3D(m)
  local lvl = h:GetFrameLevel() or 1
  m:SetFrameLevel(lvl + 2)
  m.facing, m.posed = 0, false
  m:EnableMouse(true)
  m:SetScript("OnModelLoaded", function(self) pcall(self.SetCamDistanceScale, self, AROUND) end)
  m:SetScript("OnMouseDown", function(self) self.dragX, self.downX = GetCursorPosition(), (GetCursorPosition()) end)
  m:SetScript("OnMouseUp", function(self)
    local x = GetCursorPosition()
    local still = self.downX and math.abs(x - self.downX) < 4
    self.dragX, self.downX = nil, nil
    if still and ns.PageOn("gear") then ns:ShowHub("gear") end
  end)
  m:SetScript("OnHide", function(self) self.dragX, self.downX = nil, nil end)
  m:SetScript("OnUpdate", function(self)
    if not self.dragX then return end
    local x = GetCursorPosition()
    self.facing = self.facing + (x - self.dragX) * 0.012; self.dragX = x
    pcall(self.SetFacing, self, self.facing)
  end)
  local top = CreateFrame("Frame", nil, h); top:SetAllPoints(); top:SetFrameLevel(lvl + 8); h.top = top
  -- Le nom et la guilde, dans la police des noms du jeu
  h.name = top:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge"); h.name:SetPoint("TOPLEFT", 8, -8); h.name:SetJustifyH("CENTER"); h.name:SetWordWrap(false)
  local g = CreateFrame("Button", nil, top); h.guild = g
  g:SetHeight(22); g:SetPoint("TOP", h.name, "BOTTOM", 0, -1)
  g.text = g:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge"); g.text:SetPoint("CENTER"); g.text:SetWordWrap(false)
  for _, t in ipairs({ h.name, g.text }) do
    local file = rawget(_G, "UNIT_NAME_FONT") or rawget(_G, "STANDARD_TEXT_FONT")
    if ns.isStr(file) then pcall(t.SetFont, t, file, t == h.name and 20 or 17, "") end
    pcall(t.SetShadowOffset, t, 1, -1); pcall(t.SetShadowColor, t, 0, 0, 0, 1); t:SetTextColor(rgb(NAMEPLATE))
  end
  g:SetScript("OnEnter", function(self)
    if not self.go then return end
    self.text:SetTextColor(rgb(skin().text)); tip(self, function(tt) ns.TrAdd(tt, FrEn("Clic : ta guilde", "Click: your guild"), 1, 0.82, 0) end)
  end)
  g:SetScript("OnLeave", function(self) self.text:SetTextColor(rgb(NAMEPLATE)); GameTooltip:Hide() end)
  g:SetScript("OnClick", function(self) GameTooltip:Hide(); if self.go then self.go() end end)
  h.stats = {}
  -- L'étiquette du familier
  local pt = CreateFrame("Button", nil, top); h.petTag = pt
  pt:SetHeight(24); pt.box = box(pt, "BACKGROUND", 12)
  pt.name = fs(pt, "body"); pt.name:SetPoint("LEFT", 12, 0)
  pt.word = fs(pt, "body"); pt.word:SetPoint("LEFT", pt.name, "RIGHT", 7, 0)
  pt:SetScript("OnEnter", function(self) if self.go then tip(self, function(tt) ns.TrAdd(tt, FrEn("Clic : tes familiers", "Click: your pets"), 1, 0.82, 0) end) end end)
  pt:SetScript("OnLeave", function() GameTooltip:Hide() end)
  pt:SetScript("OnClick", function(self) GameTooltip:Hide(); if self.go then self.go() end end)
  -- Tes statistiques de jeu, puis ton or, tes munitions et la guilde
  v.life, v.facts = {}, {}
  v.strip = CreateFrame("Frame", nil, v); v.strip.box = box(v.strip, "BACKGROUND", 8); v.strip:SetFrameLevel(lvl + 10)
  v.strip.line = v.strip:CreateTexture(nil, "ARTWORK", nil, 1); v.strip.line:SetTexture(WHITE); v.strip.line:SetHeight(1)

  -- À droite
  v.ask = fs(v, "title"); v.ask:SetText(FrEn("À faire maintenant", "To do now"))
  v.find = CreateFrame("Frame", nil, v); v.find:SetSize(300, 32) -- (la recherche de la fenêtre se pose ici : ns._PlaceSearch)
  v.all = false
  v.allButton = makeButton(v, "", 110, 32, function() v.all = not v.all; ns:ShowHub("home") end, "ghost")
  v.allButton:SetPoint("TOPRIGHT", 0, 0); v.find:SetPoint("RIGHT", v.allButton, "LEFT", -8, 0)
  -- Le plan
  local p = CreateFrame("Frame", nil, v); v.plan = p
  p.box = box(p, "BACKGROUND", 8)
  p.item = CreateFrame("Button", nil, p); p.item:SetSize(42, 42); p.item:SetPoint("TOPLEFT", PAD_IN, -11)
  p.icon = p.item:CreateTexture(nil, "ARTWORK", nil, 1); p.icon:SetAllPoints(); crop(p.icon)
  p.item:SetScript("OnEnter", function(self)
    if not self.id then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); pcall(GameTooltip.SetHyperlink, GameTooltip, "item:" .. self.id); GameTooltip:Show()
  end)
  p.item:SetScript("OnLeave", function() GameTooltip:Hide() end)
  p.item:SetScript("OnClick", function(self) if self.go then GameTooltip:Hide(); self.go() end end)
  p.button = makeButton(p, "", 150, 34, function() GameTooltip:Hide(); if p.act then p.act() end end, "primary"); p.button:SetPoint("TOPRIGHT", -PAD_IN, -15)
  p.over = fs(p, "meta"); p.over:SetPoint("TOPLEFT", p.item, "TOPRIGHT", 12, 1)
  p.title = fs(p, "section"); p.title:SetPoint("TOPLEFT", p.over, "BOTTOMLEFT", 0, -2); p.title:SetPoint("RIGHT", p.button, "LEFT", -12, 0)
  p.sub = fs(p, "meta"); p.sub:SetPoint("TOPLEFT", p.title, "BOTTOMLEFT", 0, -3); p.sub:SetPoint("RIGHT", p.button, "LEFT", -12, 0)
  p.steps = {}
  for i = 1, 3 do
    local b = CreateFrame("Frame", nil, p); p.steps[i] = b
    b.box = box(b, "BACKGROUND", 6)
    b.dot = b:CreateTexture(nil, "ARTWORK", nil, 1); b.dot:SetTexture(MEDIA .. "circle"); b.dot:SetSize(22, 22); b.dot:SetPoint("LEFT", 9, 0)
    b.n = fs(b, "meta", "CENTER"); b.n:SetPoint("CENTER", b.dot); b.n:SetText(tostring(i))
    b.text = fs(b, "meta", "LEFT", true); b.text:SetPoint("LEFT", b.dot, "RIGHT", 9, 0); b.text:SetPoint("RIGHT", -8, 0); pcall(b.text.SetMaxLines, b.text, 2)
    b:EnableMouse(true)
    b:SetScript("OnEnter", function(self) if ns.isStr(self.full) then tip(self, function(tt) tt:AddLine(self.full, 1, 1, 1, true) end) end end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
  end
  v.tiles, v.now, v.class, v.list, v.cards, v.buttons = {}, {}, {}, {}, {}, {}
  v.progress = fs(v, "section")
end

local function lifeCell(v, i)
  local b = v.life[i]
  if b then return b end
  b = CreateFrame("Button", nil, v.strip); v.life[i] = b
  b.value = fs(b, "section", "CENTER"); b.value:SetPoint("TOP", 0, -8)
  b.label = fs(b, "meta", "CENTER"); b.label:SetPoint("TOP", b.value, "BOTTOM", 0, -3)
  b.edge = b:CreateTexture(nil, "ARTWORK"); b.edge:SetTexture(WHITE); b.edge:SetWidth(1); b.edge:SetPoint("TOPRIGHT", 0, -1); b.edge:SetPoint("BOTTOMRIGHT", 0, 1)
  b:SetScript("OnEnter", function(self)
    if not self.d then return end
    self.value:SetTextColor(rgb(accent()))
    tip(self, function(tt) tt:AddLine(self.d.name or self.d.label, 1, 0.82, 0); tt:AddLine(self.d.value, 1, 1, 1); ns.TrAdd(tt, FrEn("Clic : toutes tes statistiques", "Click: all your statistics"), 0.7, 0.72, 0.78) end)
  end)
  b:SetScript("OnLeave", function(self) self.value:SetTextColor(rgb(skin().text)); GameTooltip:Hide() end)
  b:SetScript("OnClick", function() GameTooltip:Hide(); if ns.PageOn("stats") then ns:ShowHub("stats") end end)
  return b
end
local function factCell(v, i)
  local b = v.facts[i]
  if b then return b end
  b = CreateFrame("Button", nil, v.strip); v.facts[i] = b
  b.icon = b:CreateTexture(nil, "ARTWORK", nil, 1); b.icon:SetSize(18, 18); crop(b.icon)
  b.text = fs(b, "meta"); b.text:SetPoint("CENTER", 12, 0); b.icon:SetPoint("RIGHT", b.text, "LEFT", -7, 0)
  b.edge = b:CreateTexture(nil, "ARTWORK"); b.edge:SetTexture(WHITE); b.edge:SetWidth(1); b.edge:SetPoint("TOPRIGHT", 0, -1); b.edge:SetPoint("BOTTOMRIGHT", 0, 1)
  b:SetScript("OnEnter", function(self)
    local d = self.d
    if not d then return end
    self.text:SetTextColor(rgb(accent()))
    tip(self, function(tt)
      tt:AddLine(d.label, 1, 0.82, 0)
      if d.sub and d.sub ~= "" then tt:AddLine(d.sub, 1, 1, 1, true) end
      for _, l in ipairs(d.lines or {}) do tt:AddDoubleLine(l[1], l[2] or "", 0.85, 0.87, 0.92, 1, 1, 1) end
    end)
  end)
  b:SetScript("OnLeave", function(self) self.text:SetTextColor(rgb(self.d and self.d.color or skin().text)); GameTooltip:Hide() end)
  b:SetScript("OnClick", function(self) GameTooltip:Hide(); if self.d and self.d.click then self.d.click() end end)
  return b
end
-- Ton or, tes munitions (les classes qui en portent), la guilde en ligne
function ns._HomeFacts(stats)
  local out, by = {}, {}
  for _, d in ipairs(stats or ns._HomeStats()) do by[d.key] = d end
  local function add(d, text, color) out[#out + 1] = { key = d.key, icon = d.icon, label = d.label, sub = d.sub, lines = d.lines, text = text, color = color, click = d.page and open(d.page) } end
  if by["stat:gold"] then add(by["stat:gold"], by["stat:gold"].value) end
  local _, class = UnitClass("player")
  if (class == "HUNTER" or class == "WARRIOR" or class == "ROGUE") and GetInventoryItemID and try(GetInventoryItemID, "player", 0) then
    local n = try(GetInventoryItemCount, "player", 0)
    local low = class == "HUNTER" and 200 or 50 -- (les autres ne s'en servent que pour attirer un monstre)
    if ns.isNum(n) then
      local tex = try(GetInventoryItemTexture, "player", 0)
      add({ key = "fact:ammo", icon = tex or ICON .. "INV_Ammo_Arrow_02", label = FrEn("Munitions", "Ammo"), page = "bags",
        sub = n < low and FrEn("Il t'en reste peu : passe chez un marchand.", "Running low: visit a vendor.") or nil }, ns.BigNum(n) .. FrEn(" munitions", " ammo"), n < low and WARN or nil)
    end
  end
  if by["stat:guild"] then add(by["stat:guild"], by["stat:guild"].value .. " " .. FrEn("en ligne", "online")) end
  return out
end

---------------------------------------------------------------------------
-- La page
---------------------------------------------------------------------------
local function drawHero(v, w, H, stats)
  local s, t = skin(), ns._Tones()
  local h = v.hero
  -- Le bandeau du bas
  local life = ns:ConfortOn("homeLife") and ns.LifeShown() or {}
  if ns:ConfortOn("homeLife") then ns._PlayedWant() end
  local facts = ns._HomeFacts(stats)
  local lh, fh = #life > 0 and 50 or 0, #facts > 0 and 32 or 0
  local zone = H - lh - fh - (lh + fh > 0 and 6 or 0)
  v.strip:SetShown(lh + fh > 0)
  v.strip:ClearAllPoints(); v.strip:SetPoint("TOPLEFT", 0, -(H - lh - fh)); v.strip:SetSize(w, math.max(1, lh + fh))
  v.strip.box:SetColors(t.well, s.border)
  v.strip.line:SetShown(lh > 0 and fh > 0); v.strip.line:ClearAllPoints(); v.strip.line:SetPoint("TOPLEFT", 1, -lh); v.strip.line:SetPoint("TOPRIGHT", -1, -lh); v.strip.line:SetVertexColor(rgb(s.border))
  for i = 1, math.max(#life, #v.life) do
    local d = life[i]
    local b = d and lifeCell(v, i) or v.life[i]
    b:SetShown(d ~= nil); b.d = d or false
    if d then
      local cw = w / #life
      b:ClearAllPoints(); b:SetPoint("TOPLEFT", (i - 1) * cw, 0); b:SetSize(cw, lh)
      b.value:SetWidth(cw - 8); b.label:SetWidth(cw - 8)
      b.value:SetText(d.value); b.value:SetTextColor(rgb(s.text)); b.label:SetText(d.label == ns.Tr("Victoires honorables") and FrEn("Victoires PvP", "Honorable kills") or d.label); b.label:SetTextColor(rgb(t.label))
      b.edge:SetShown(i < #life); b.edge:SetVertexColor(rgb(s.border))
    end
  end
  for i = 1, math.max(#facts, #v.facts) do
    local d = facts[i]
    local b = d and factCell(v, i) or v.facts[i]
    b:SetShown(d ~= nil); b.d = d or false
    if d then
      local cw = w / #facts
      b:ClearAllPoints(); b:SetPoint("TOPLEFT", (i - 1) * cw, -lh); b:SetSize(cw, fh)
      b.icon:SetTexture(d.icon); b.text:SetText(d.text); b.text:SetTextColor(rgb(d.color or s.text))
      b.edge:SetShown(i < #facts); b.edge:SetVertexColor(rgb(s.border))
    end
  end
  -- Le personnage
  h:SetSize(w, zone)
  h.name:SetWidth(w - 16); ns.SetShownText(h.name, ns._HomeName())
  local gn = guildName()
  h.guild:SetShown(gn ~= nil); h.guild.go = gn and open("g:overview") or false
  if gn then ns.SetShownText(h.guild.text, "<" .. gn .. ">"); local tw = h.guild.text:GetStringWidth(); h.guild:SetWidth(math.min(w - 16, (ns.isNum(tw) and tw or 180) + 8)) end
  local pet = ns._HomePet()
  pose(h, zone, w, pet)
  posePet(h, pet, zone, w)
  local pt = h.petTag
  pt:SetShown(pet ~= nil)
  if pet then
    pt.box:SetColors(t.deep, nil, 0.75)
    pt.name:SetText(pet.name); pt.name:SetTextColor(rgb(s.text)); pt.word:SetText(pet.word or ""); pt.word:SetTextColor(rgb(pet.color or t.label))
    local a, b = pt.name:GetStringWidth(), pt.word:GetStringWidth()
    pt:SetWidth((ns.isNum(a) and a or 80) + (pet.word and (ns.isNum(b) and b or 60) + 7 or 0) + 24)
    pt:ClearAllPoints(); pt:SetPoint("BOTTOMRIGHT", h, "BOTTOMRIGHT", -16, 4)
    pt.go = pet.class == "HUNTER" and open("pets") or false
  end
  -- Les caractéristiques, à droite du personnage ; le familier garde sa place dessous
  local list = ns._CombatStats()
  -- (fenêtre basse : les lignes se serrent un peu plutôt que d'en perdre une)
  local avail = (pet and zone * 0.60 or zone - 20) - 58
  local step = math.min(STAT_H, math.max(33, math.floor(avail / math.max(1, #list))))
  local room = math.floor(avail / step)
  for i = 1, math.max(#list, #h.stats) do
    local d = i <= room and list[i] or nil
    local b = h.stats[i]
    if d and not b then
      b = CreateFrame("Button", nil, h.top); h.stats[i] = b
      b:SetSize(130, STAT_H)
      b.value = fs(b, "section", "RIGHT"); b.value:SetPoint("TOPRIGHT", -6, 0)
      b.label = fs(b, "meta", "RIGHT"); b.label:SetPoint("TOPRIGHT", b.value, "BOTTOMRIGHT", 0, -2)
      b:SetScript("OnEnter", function(self)
        if not self.d then return end
        self.label:SetTextColor(rgb(skin().text))
        tip(self, function(tt)
          ns.TrAdd(tt, self.d.label .. " : " .. self.d.value, 1, 0.82, 0)
          for _, l in ipairs(self.d.tip or {}) do if l[2] then tt:AddDoubleLine(l[1], l[2], 0.7, 0.72, 0.78, 1, 1, 1) else tt:AddLine(l[1], 1, 1, 1, true) end end
          if ns.PageOn("gear") then ns.TrAdd(tt, FrEn("Clic : ton équipement", "Click: your gear"), 0.7, 0.72, 0.78) end
        end)
      end)
      b:SetScript("OnLeave", function(self) self.label:SetTextColor(rgb(ns._Tones().label)); GameTooltip:Hide() end)
      b:SetScript("OnClick", function() GameTooltip:Hide(); if ns.PageOn("gear") then ns:ShowHub("gear") end end)
    end
    if b then
      b:SetShown(d ~= nil); b.d = d or false
      if d then
        b:ClearAllPoints(); b:SetPoint("TOPRIGHT", h, "TOPRIGHT", 0, -(58 + (i - 1) * step)); b:SetHeight(step)
        local c = d.color or s.text
        b.value:SetText(d.value .. (d.tail and (" |cff" .. string.format("%02x%02x%02x", math.floor(t.label[1] * 255), math.floor(t.label[2] * 255), math.floor(t.label[3] * 255)) .. d.tail .. "|r") or ""))
        b.value:SetTextColor(rgb(c)); b.label:SetText(ns.Tr(d.label)); b.label:SetTextColor(rgb(t.label))
      end
    end
  end
end
-- Le plan en haut à droite ; rend sa hauteur
local function drawPlan(v, x, y, w, rows)
  local s, t = skin(), ns._Tones()
  local p, d = v.plan, ns._HomePlan()
  local first = not d and rows[1] or nil
  p:ClearAllPoints(); p:SetPoint("TOPLEFT", x, -y)
  p.box:SetColors(t.card, (d or first) and { 0.62, 0.48, 0.2 } or s.border)
  p.d, p.act = d or false, nil
  local n = d and #d.steps or 0
  local h = n > 0 and 118 or 66
  p:SetSize(w, h); p:Show()
  p.item.id, p.item.go = d and d.item or false, d and function() ns:ShowHub("upgrades"); hub.selKey = "i" .. d.item; ns:ShowHub("upgrades") end or false
  if d then
    p.icon:SetTexture(d.icon); p.over:SetText(d.over); p.title:SetText(d.title); p.title:SetTextColor(rgb(ns.QTEXT[d.quality or 1] or s.text)); p.sub:SetText(d.sub)
    local there = d.followed and d.at
    p.act = (not d.followed or d.at) and function() ns._HomeFollow(d) end or nil
    p.button:SetLabel(there and FrEn("M'y emmener", "Take me there") or d.followed and FrEn("Suivi à l'écran", "Tracked on screen") or FrEn("Suivre ce plan", "Follow this plan"))
    p.button.tip = there and FrEn("Pose un repère et lance la flèche.", "Sets a pin and starts the arrow.") or not d.followed and FrEn("Ses étapes s'affichent sous tes quêtes, et la flèche te guide.", "Its steps show under your quests, and the arrow guides you.") or false
    p.button.style = d.followed and not d.at and "secondary" or "primary"
  elseif first then
    p.icon:SetTexture(first.icon); p.over:SetText(FrEn("Le plus pressé", "Most urgent")); p.title:SetText(ns.Tr(first.title or "")); p.title:SetTextColor(rgb(s.text)); p.sub:SetText(ns.Tr(first.sub or ""))
    p.act = first.onClick
    p.button:SetLabel(FrEn("Y aller", "Go there")); p.button.tip, p.button.style = false, "primary"
  else
    p.icon:SetTexture(CHECK); p.over:SetText(FrEn("Rien ne presse", "Nothing urgent")); p.title:SetText(FrEn("Tout est en ordre", "Everything is in order")); p.title:SetTextColor(rgb(s.text))
    p.sub:SetText(FrEn("Ton équipement, tes sacs et tes métiers n'attendent rien de toi", "Your gear, bags and professions need nothing from you"))
  end
  p.over:SetTextColor(rgb(d and GOLD or first and GOLD or GOOD)); p.sub:SetTextColor(rgb(t.label))
  p.button:SetShown(p.act ~= nil or (d and d.followed) or false); p.button:Restyle()
  local sw = n > 0 and (w - 2 * PAD_IN - (n - 1) * 8) / n or 0
  for i, b in ipairs(p.steps) do
    local e = i <= n and d.steps[i] or nil
    b:SetShown(e ~= nil); b.full = false
    if e then
      b:ClearAllPoints(); b:SetPoint("TOPLEFT", PAD_IN + (i - 1) * (sw + 8), -64); b:SetSize(sw, 44)
      b.box:SetColors(t.deep, nil)
      b.dot:SetVertexColor(rgb(i == 1 and GOLD or s.border)); b.n:SetTextColor(rgb(i == 1 and { 0.1, 0.08, 0.02 } or s.text))
      local count = ns.isNum(e.need) and e.need > 0 and ("  |cffffd133" .. ns.BigNum(e.cur or 0) .. " / " .. ns.BigNum(e.need) .. "|r") or ""
      local more = i == 3 and d.left > 3 and "  |cff8a93a6" .. string.format(FrEn("puis %d autres", "then %d more"), d.left - 3) .. "|r" or ""
      if d.left == 4 and i == 3 then more = "  |cff8a93a6" .. FrEn("puis 1 autre", "then 1 more") .. "|r" end
      b.full = e.text .. count
      b.text:SetText(e.text .. count .. more); b.text:SetTextColor(rgb(s.text))
    end
  end
  return h
end

PAGE_FUNCS.home = function()
  clearToolbar()
  hub.pageTitle:SetText("Tableau de bord"); hub.pageSub:SetText("")
  hub.scroll:Hide(); ns._HideRows()
  local v = hub.homeView
  if not v then
    v = CreateFrame("Frame", nil, hub.body); hub.homeView = v
    v:SetPoint("TOPLEFT", 0, 0); v:SetPoint("BOTTOMRIGHT", 0, 0)
    build(v)
  end
  v:Show()
  local s, t = skin(), ns._Tones()
  local H, W = v:GetHeight(), ns._HomeWidth()
  if not (ns.isNum(H) and H > 300) then H = BODY_H end
  ns._PlaceSearch(v.find)
  local stats = ns._HomeStats()
  ns._homeNowStats = stats
  -- Les raccourcis, tout en bas
  local short = ns._HomeShortcuts()
  local bh = #short > 0 and (H < 640 and 50 or 58) or 0
  for i = 1, math.max(#short, #v.buttons) do
    local d = short[i]
    local b = v.buttons[i]
    if d and not b then
      b = plate(v); v.buttons[i] = b
      b.icon = b:CreateTexture(nil, "ARTWORK", nil, 1); b.icon:SetSize(32, 32); b.icon:SetPoint("LEFT", 11, 0); crop(b.icon)
      b.title = fs(b, "body"); b.title:SetPoint("TOPLEFT", b.icon, "TOPRIGHT", 11, 0); b.title:SetPoint("RIGHT", -8, 0)
      b.sub = fs(b, "meta"); b.sub:SetPoint("TOPLEFT", b.title, "BOTTOMLEFT", 0, -3); b.sub:SetPoint("RIGHT", -8, 0)
      function b:Tip(tt) ns.TrAdd(tt, self.d.title, 1, 0.82, 0); if (self.d.sub or "") ~= "" then ns.TrAdd(tt, self.d.sub, 1, 1, 1) end end
    end
    b:SetShown(d ~= nil)
    if d then
      local bw = (W - (#short - 1) * GAP) / #short
      d.click = function() ns:ShowHub(d.page) end
      b.d, b.page, b.hover = d, d.page, false
      b:ClearAllPoints(); b:SetPoint("TOPLEFT", (i - 1) * (bw + GAP), -(H - bh)); b:SetSize(bw, bh)
      b.icon:SetTexture(d.icon); b.title:SetText(ns.Tr(d.title)); b.title:SetTextColor(rgb(s.text)); b.sub:SetText(ns.Tr(d.sub or "")); b.sub:SetTextColor(rgb(t.label))
      b:Paint()
    end
  end
  local bottom = H - bh - (bh > 0 and GAP or 0)
  -- Le personnage à gauche
  local left = math.max(400, math.min(540, math.floor(W * 0.365)))
  drawHero(v, left, bottom, stats)
  -- À droite : ce qu'il y a à faire
  local x = left + 16
  local right = W - x
  v.ask:ClearAllPoints(); v.ask:SetPoint("TOPLEFT", x, -5); v.ask:SetTextColor(rgb(s.text))
  v.allButton:SetLabel(v.all and FrEn("Tes progrès", "Your progress") or FrEn("Tout voir →", "See all →")); v.allButton:Restyle()
  v.allButton.tip = v.all and false or FrEn("Toute la liste : ce qu'il reste à faire, et ce que tu as fait aujourd'hui", "The whole list: what is left to do, and what you did today")
  local todo, done, feats = ns._HomeJourney()
  local rows = {}
  for _, d in ipairs(todo) do rows[#rows + 1] = d end
  for _, d in ipairs(feats) do rows[#rows + 1] = d end
  local y = HEAD
  y = y + drawPlan(v, x, y, right, rows) + GAP
  -- Trois choses : les plus pressées, ou « Que faire maintenant » (réglage) avec son bouton « M'y emmener »
  local tiles = {}
  local okN, now = pcall(function() return ns:ConfortOn("homeNow") and ns._HomeNow() or {} end)
  for _, d in ipairs(okN and now or {}) do if #tiles < 3 then tiles[#tiles + 1] = { key = d.key, over = d.over, title = d.title, sub = d.sub, icon = d.icon, click = d.open, now = d } end end
  local isNow = #tiles > 0
  if not isNow and not v.all then
    for i, d in ipairs(rows) do if #tiles < 3 and not (i == 1 and not v.plan.d) then tiles[#tiles + 1] = rowTile(d) end end
  end
  v.now = {}
  for i = 1, math.max(#tiles, #v.tiles) do
    local d = tiles[i]
    if d and not v.tiles[i] then v.tiles[i] = newTile(v) end
    if d then
      local tw = (right - (#tiles - 1) * GAP) / #tiles
      fillTile(v.tiles[i], d, x + (i - 1) * (tw + GAP), y, tw)
      if isNow then v.now[i] = v.tiles[i] end
    else v.tiles[i].d = false; v.tiles[i]:Hide() end
  end
  if #tiles > 0 then y = y + TILE_H + GAP end
  -- Ta classe (réglage) : ce qui n'est pas déjà à gauche (le familier, les munitions)
  local cls = {}
  if ns:ConfortOn("homeClass") and not v.all then for _, d in ipairs(ns._HomeClass()) do if d.key ~= "ammo" and not (d.key == "pet" and ns._HomePet()) then cls[#cls + 1] = d end end end
  if H < 640 then cls = {} end -- (fenêtre basse : « Tes progrès » d'abord)
  for i = 1, math.max(#cls, #v.class) do
    local d = cls[i]
    local b = v.class[i]
    if d and not b then
      b = plate(v); v.class[i] = b
      b.icon = b:CreateTexture(nil, "ARTWORK", nil, 1); b.icon:SetSize(28, 28); b.icon:SetPoint("LEFT", 9, 0); crop(b.icon)
      b.title = fs(b, "meta"); b.title:SetPoint("TOPLEFT", b.icon, "TOPRIGHT", 9, 1); b.title:SetPoint("RIGHT", -6, 0)
      b.value = fs(b, "meta"); b.value:SetPoint("TOPLEFT", b.title, "BOTTOMLEFT", 0, -3); b.value:SetPoint("RIGHT", -6, 0)
      function b:Tip(tt) ns.TrAdd(tt, self.d.title, 1, 0.82, 0); ns.TrAdd(tt, self.d.value, 1, 1, 1) end
    end
    b:SetShown(d ~= nil); b.d = d or false
    if d then
      local cw = (right - (#cls - 1) * GAP) / #cls
      d.click, b.hover = d.page and open(d.page) or nil, false
      b:ClearAllPoints(); b:SetPoint("TOPLEFT", x + (i - 1) * (cw + GAP), -y); b:SetSize(cw, CLASS_H)
      b.icon:SetTexture(d.icon); b.title:SetText(ns.Tr(d.title)); b.title:SetTextColor(rgb(t.label)); b.value:SetText(ns.Tr(d.value)); b.value:SetTextColor(rgb(d.color or s.text))
      b:Paint()
    end
  end
  if #cls > 0 then y = y + CLASS_H + GAP end
  -- « Tes progrès », ou toute la liste
  local list = {}
  if v.all then
    for _, d in ipairs(rows) do list[#list + 1] = rowTile(d) end
    for _, d in ipairs(done) do list[#list + 1] = rowTile(d) end
  end
  local big, small = {}, {}
  if not v.all then big, small = ns._HomeProgress(stats) end
  v.progress:ClearAllPoints(); v.progress:SetPoint("TOPLEFT", x + 2, -(y + 2)); v.progress:SetTextColor(rgb(s.text))
  v.progress:SetShown(v.all or #big + #small > 0)
  v.progress:SetText(v.all and (#done > 0 and string.format(FrEn("Toute la liste  ·  %d sur %d faites aujourd'hui", "The whole list  ·  %d of %d done today"), #done, #todo + #done) or FrEn("Toute la liste", "The whole list"))
    or FrEn("Tes progrès", "Your progress"))
  y = y + 26
  local fit = math.max(0, math.floor((bottom - y + 6) / (TILE_H + 6))) * 2
  for i = 1, math.max(math.min(#list, fit), #v.list) do
    local d = i <= fit and list[i] or nil
    if d and not v.list[i] then v.list[i] = newTile(v) end
    if d then
      local tw = (right - GAP) / 2
      fillTile(v.list[i], d, x + ((i - 1) % 2) * (tw + GAP), y + math.floor((i - 1) / 2) * (TILE_H + 6), tw)
    elseif v.list[i] then v.list[i].d = false; v.list[i]:Hide() end
  end
  local space = bottom - y
  local bigH = #big == 0 and 0 or #small == 0 and math.min(space, 300) or math.floor((space - GAP) * 0.57)
  local smallH = #small == 0 and 0 or #big == 0 and math.min(space, 240) or space - GAP - bigH
  local all, n = {}, 0
  for i, d in ipairs(big) do
    local w1 = #big == 2 and math.floor((right - GAP) * 0.55) or right
    all[#all + 1] = { d, i == 1 and x or x + w1 + GAP, y, i == 1 and w1 or right - GAP - w1, bigH }
  end
  for i, d in ipairs(small) do
    local w1 = (right - (#small - 1) * GAP) / #small
    all[#all + 1] = { d, x + (i - 1) * (w1 + GAP), y + (bigH > 0 and bigH + GAP or 0), w1, smallH }
  end
  n = #all
  local fresh = ns.Motion.On() and ((GetTime and GetTime() or 0) - (ns.Motion.freshAt or -9)) <= 0.3
  for i = 1, math.max(n, #v.cards) do
    local c = all[i]
    if c and not v.cards[i] then v.cards[i] = newCard(v) end
    local b = v.cards[i]
    if c then
      fillCard(b, c[1], c[2], c[3], c[4], c[5])
      -- (page qui vient de s'ouvrir : les cartes arrivent l'une après l'autre)
      if fresh then
        local delay, span = (i - 1) * 0.045, 0.3
        local total = delay + span
        ns.Motion.Run(b, total, function(q) b:SetAlpha(math.max(0, math.min(1, (q * total - delay) / span))) end, function() b:SetAlpha(1) end)
      end
    else b.d = false; b:Hide() end
  end
end

-- Ce qui change sans que la page le sache : le familier appelé ou renvoyé, son humeur, le titre, la guilde
local watch = CreateFrame("Frame")
for _, e in ipairs({ "UNIT_PET", "UNIT_HAPPINESS", "KNOWN_TITLES_UPDATE", "PLAYER_GUILD_UPDATE", "UNIT_NAME_UPDATE" }) do pcall(watch.RegisterEvent, watch, e) end
watch:SetScript("OnEvent", function(_, e, unit)
  if (e == "UNIT_PET" or e == "UNIT_NAME_UPDATE") and unit ~= "player" and unit ~= "pet" then return end
  if ns.RefreshHubSoon then ns:RefreshHubSoon("home") end
end)
end)
