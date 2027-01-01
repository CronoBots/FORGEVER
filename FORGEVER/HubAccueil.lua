-- FORGEVER — Mon personnage : l'accueil, ce qu'il montre (la page elle-même : HubAccueilVue.lua).
-- 01/01/2027, « optimise l'accueil avec la place récupérée et le nouveau personnage » : sans liste à gauche ; ton personnage
-- (et ton familier), ses caractéristiques et ses statistiques de jeu ; « À faire maintenant » et « Tes progrès ».
-- FORGEVER — Mon personnage : l'accueil (21/12/2026, choix « Ton héros », puis « Accueil avec raccourcis » : « tout doit
-- être facile à trouver et comprendre ») : ton personnage en 3D et sa progression à gauche ; à droite « Que veux-tu
-- faire ? », la recherche et six grandes cartes nommées par ce qu'on veut faire (seulement les modules activés) ; en
-- dessous, ce qu'il y a à faire et les plus gros gains. Un clic mène partout à l'endroit où agir.
local _, ns = ...
ns.DeferModule("perso", function()
if not ns.HubEnv then return end
if setfenv then setfenv(1, ns.HubEnv) end

-- Le nom d'un objet sur l'accueil ; celui que le jeu n'a pas encore donné est noté, pour refaire la carte à son arrivée
ns._homeWait = {}
local function homeName(id)
  local nm, _, link = itemName(id)
  if id and not link then ns._homeWait[id] = true end
  return nm
end
ns._HomeItemName = homeName

local GOLD = { 1, 0.82, 0.2 }
local ICON = "Interface\\Icons\\"
local WARN, BAD, GOOD = { 1, 0.62, 0.3 }, { 1, 0.42, 0.38 }, { 0.36, 0.9, 0.48 }

---------------------------------------------------------------------------
-- Ton plan du jour (22/12/2026) : ce qui presse et se règle vite d'abord (réparer, sacs, enchanter, sorts, recharge), puis
-- ce que tu as déjà gagné et pas encore pris (récompense JcJ, caisses, livres), et ce qui prend une soirée (raid, donjon,
-- Réaux). Huit lignes au plus ; la carte en montre autant que sa hauteur en tient.
---------------------------------------------------------------------------
-- Le donjon ouvert où le plus d'emplacements ont une amélioration, dans les trois meilleures de chacun
local function bestDungeon()
  local by, best = {}, nil
  for _, r in ipairs(ns:BestInGame(3)) do
    local seen = {}
    for i = 1, math.min(3, #(r.list or {})) do
      local x = r.list[i]
      local t, zone, boss, kind = ns.ParseSource(x.d.src)
      zone = tonumber(zone)
      if t == "d" and kind == "1" and zone then zone = ns.WingOf and ns.WingOf(zone, "d", boss) or zone end
      if t == "d" and kind == "1" and zone and not seen[zone] and ns.INSTANCE_INFO[zone] and ns:InstanceOpen(zone) ~= false and not ns.EnemyInstance(zone) then
        seen[zone] = true
        local e = by[zone]
        if not e then e = { zone = zone, n = 0, pct = 0 }; by[zone] = e end
        e.n, e.pct = e.n + 1, math.max(e.pct, x.pct or 0)
      end
    end
  end
  for _, e in pairs(by) do
    if not best or e.n > best.n or (e.n == best.n and (e.pct > best.pct or (e.pct == best.pct and e.zone < best.zone))) then best = e end
  end
  return best
end
ns._BestDungeon = bestDungeon -- (tests)
local MAX_TODO = 8
-- Ce qui attend d'être pris ou rendu, et ce que rapporte la journée ; chaque ligne mène à sa page
local function gainedRows(add)
  local function open(page) return function() ns:ShowHub(page) end end
  if ns.PageOn("pvpshop") and ns.PvPWantOf and ns._ShopOpen then
    local n, first = 0, nil
    for _, e in ipairs(ns.PvPWantOf(ns:Wishlist(), false).list) do
      if not e.have and ns._PvPEnough(e.c) and ns.PvPNeedRank(e.id) <= ns:PvPRank() then n = n + 1; first = first or e.id end
    end
    if n > 0 then
      add({ key = "todo:pvp", short = ns.FrEn("Récompense", "Reward"), n = n, title = ns.N(n, ns.FrEn("récompense PvP à prendre", "PvP reward to claim"), ns.FrEn("récompenses PvP à prendre", "PvP rewards to claim")), icon = "INV_BannerPVP_01",
        sub = homeName(first) or "", right = "Voir", rightColor = "accent", onClick = function() ns._ShopOpen("goal") end })
    end
  end
  if ns.PageOn("crates") and ns.CrateList then
    local n = 0
    for _, c in ipairs(ns:CrateList()) do n = n + (tonumber(c.have) or 0) end
    if n > 0 then
      add({ key = "todo:crates", short = ns.FrEn("Caisses", "Crates"), n = n, title = ns.N(n, ns.FrEn("caisse à rendre", "crate to turn in"), ns.FrEn("caisses à rendre", "crates to turn in")), icon = "INV_Crate_03",
        sub = ns.FrEn("Des faveurs t'attendent", "Trade favors are waiting for you"), right = "Voir", rightColor = "accent", onClick = open("crates") })
    end
  end
  if ns.PageOn("books") and ns.LibraryBooks then
    local _, b = ns.LibraryBooks()
    local n = (b.bag or 0) + (b.bank or 0)
    if n > 0 then
      add({ key = "todo:books", short = ns.FrEn("Livres", "Books"), n = n, title = ns.N(n, ns.FrEn("livre à rapporter", "book to turn in"), ns.FrEn("livres à rapporter", "books to turn in")), icon = "INV_Misc_Book_09",
        sub = (b.bag or 0) > 0 and ns.FrEn("Au bibliothécaire de ta capitale", "To the librarian in your capital") or ns.FrEn("Il attend à la banque", "Waiting in your bank"), right = "Voir", rightColor = "accent", onClick = open("books") })
    end
  end
end
local function realRow(add)
  if not ((UnitLevel("player") or 0) >= 60 and ns.PageOn("reals") and ns.RealDungeons) then return end
  local left, top = 0, nil
  for _, d in ipairs(ns:RealDungeons()) do left = left + d.n; if d.n > 0 then top = top or d end end
  if top then
    add({ key = "todo:reals", kind = ns.FrEn("Réaux du jour", "Today's Reals"), zone = top.zid, title = ns.N(left, ns.FrEn("Réal à gagner aujourd'hui", "Real to earn today"), ns.FrEn("Réaux à gagner aujourd'hui", "Reals to earn today")), icon = "INV_Misc_Coin_04",
      sub = string.format(ns.FrEn("%s en donne %d", "%s gives %d"), top.name, top.n), right = "Voir", rightColor = "accent", onClick = function() ns:ShowHub("reals") end })
  end
end
-- Pour la semaine : le champ de bataille à l'honneur, et la faction tout près du rang suivant (sept dixièmes au moins)
local function nearRows(add)
  if ns.PageOn("pvp") and ns.CallToArms and (UnitLevel("player") or 0) >= 10 then
    local c = ns:CallToArms()
    if c and ns.isStr(c.name) then
      add({ key = "todo:call", kind = ns.FrEn("Appel aux armes", "Call to arms"), bg = c.map, title = c.name, icon = ns.PVP_ICON, sub = ns.FrEn("Appel aux armes : plus d'honneur cette semaine", "Call to arms: more honor this week"),
        right = c.left and ns.SpanText(c.left) or "Voir", rightColor = "accent", onClick = function() ns:ShowHub("pvp") end })
    end
  end
  if ns.PageOn("reps") and ns.RepCatalog and ns.REP_RANKS then
    local best, r
    for _, f in ipairs(ns:RepCatalog()) do
      local st, name, cur, max = ns:RepStatus(f)
      if ns.isNum(st) and st >= 4 and st < 8 and ns.isNum(cur) and ns.isNum(max) and max > 0 and cur / max >= 0.7 and (not r or cur / max > r) then
        r, best = cur / max, { f = f, name = name, left = max - cur, rank = ns.REP_RANKS[st + 1] }
      end
    end
    if best and best.rank then
      add({ key = "todo:rep", kind = ns.FrEn("Réputation", "Reputation"), title = best.name, icon = "INV_Misc_Note_02", sub = string.format(ns.FrEn("encore %s avant %s", "%s to go to %s"), ns.BigNum(best.left), ns.Tr(best.rank)),
        right = string.format("%d %%", math.floor(r * 100)), rightColor = "accent", onClick = function() if ns._RepsView then ns._RepsView.open = best.f.id end; ns:ShowHub("reps") end })
    end
  end
end
-- Tout ce que la journée propose : les petites choses à régler (short, n) puis les grands sujets (kind, leur lieu)
local function allRows()
  local out = {}
  local function add(d) d.quality, d.col = 1, 2; d.icon = ICON .. d.icon; out[#out + 1] = d end
  local free, worst = 0, 1
  if C_Container and C_Container.GetContainerNumFreeSlots then
    for bag = 0, (NUM_BAG_SLOTS or 4) do
      -- (carquois, sac d'âmes, sac de métier : leurs places ne prennent pas le butin)
      local ok, n, family = pcall(C_Container.GetContainerNumFreeSlots, bag)
      if ok and ns.isNum(n) and (not ns.isNum(family) or family == 0) then free = free + n end
    end
  end
  if GetInventoryItemDurability then
    for slot = 1, 18 do
      local ok, cur, max = pcall(GetInventoryItemDurability, slot)
      if ok and ns.isNum(cur) and ns.isNum(max) and max > 0 then worst = math.min(worst, cur / max) end
    end
  end
  -- Ce qui attend déjà dans tes sacs : un clic l'équipe
  local okB, bags = pcall(ns.ComputeBestSet, ns)
  local nb = okB and type(bags) == "table" and #(bags.changes or {}) or 0
  if nb > 0 then
    add({ key = "todo:equip", short = ns.FrEn("Équiper", "Equip"), n = nb, title = ns.N(nb, ns.FrEn("pièce à équiper", "piece to equip"), ns.FrEn("pièces à équiper", "pieces to equip")), icon = "INV_Chest_Plate06",
      sub = ns.FrEn("Dans tes sacs : un clic les équipe", "In your bags: one click equips them"), right = "Équiper", rightColor = GOOD, onClick = function() ns:EquipBest() end })
  end
  if worst < 0.25 then
    add({ key = "todo:repair", short = ns.FrEn("Réparer", "Repair"), n = string.format("%.0f %%", worst * 100), title = "Équipement abîmé", icon = "Trade_BlackSmithing", sub = "Répare avant ton prochain donjon.",
      right = string.format("%.0f %%", worst * 100), rightColor = BAD, onClick = ns.PageOn("gear") and function() ns:ShowHub("gear") end or nil })
  end
  if C_Container and free <= 4 then
    add({ key = "todo:bags", short = ns.FrEn("Sacs", "Bags"), n = free, title = "Sacs presque pleins", icon = "INV_Misc_Bag_08", sub = "Passe chez un marchand.",
      right = ns.N(free, "place libre", "places libres"), rightColor = WARN, onClick = ns.PageOn("bags") and function() ns:ShowHub("bags") end or nil })
  end
  local missing = ns.PageOn("gear") and ns:MissingEnchants() or {}
  if #missing > 0 then
    local names = {}
    for i = 1, math.min(3, #missing) do names[i] = ns.Tr(slotLabel(missing[i])) end
    add({ key = "todo:ench", short = ns.FrEn("Enchanter", "Enchant"), n = #missing, title = ns.N(#missing, "pièce à enchanter", "pièces à enchanter"), icon = "Trade_Engraving",
      sub = table.concat(names, ", ") .. (#missing > 3 and "…" or ""), right = "Voir", rightColor = "accent", onClick = function() ns:ShowHub(ns.PageOn("enchants") and "enchants" or "gear") end })
  end
  local learn = tonumber((hub.pageCounts or {}).trainer) or 0
  if learn > 0 and ns.PageOn("trainer") then
    add({ key = "todo:learn", short = ns.FrEn("Sorts", "Spells"), n = learn, title = ns.N(learn, "sort à apprendre", "sorts à apprendre"), icon = "INV_Misc_Book_11",
      sub = "Chez ton maître de classe", right = "Voir", rightColor = "accent", onClick = function() ns:ShowHub("trainer") end })
  end
  if ns.PageOn("profs") then
    local ok, rows = pcall(function() return (ns:CooldownRows(nil, true)) end)
    local head, name, n = nil, nil, 0
    for _, r in ipairs(ok and rows or {}) do
      if r.header then head = r.header elseif r._at == 0 then n = n + 1; name = name or head end
    end
    if n > 0 then
      add({ key = "todo:cd", short = ns.FrEn("Métier", "Profession"), n = n, title = ns.N(n, "recharge de métier prête", "recharges de métier prêtes"), icon = "Trade_BlackSmithing",
        sub = name or "", right = "Voir", rightColor = "accent", onClick = function() ns:ShowHub("profs") end })
    end
  end
  pcall(gainedRows, add)
  if (UnitLevel("player") or 0) >= 60 and ns.PageOn("saves") then
    local ok, first, left = pcall(function()
      local l = ns:RaidsToDo()
      return l[1], #l
    end)
    if ok and first then
      add({ key = "todo:raid", kind = "Raid", zone = first.zid, title = ns.N(left, "raid à faire", "raids à faire"), icon = "INV_Misc_Head_Dragon_01",
        sub = ns.RaidName(first) or "", right = "Voir", rightColor = "accent", onClick = function() ns:ShowHub("saves") end })
    end
  end
  if ns.PageOn("instances") then
    local ok, d = pcall(bestDungeon)
    if ok and d then
      add({ key = "todo:dungeon", kind = ns.FrEn("Donjon conseillé", "Suggested dungeon"), zone = d.zone, title = ns.InstanceName(d.zone), icon = "INV_Misc_Key_10", sub = ns.N(d.n, "emplacement à améliorer", "emplacements à améliorer"),
        right = string.format("+%.0f %%", d.pct), rightColor = GOOD,
        onClick = function() hub.instSel, hub.instBoss = d.zone, false; ns:ShowHub("instances") end })
    end
  end
  pcall(realRow, add)
  pcall(nearRows, add)
  return out
end
ns._HomeAll = allRows
local function todoRows()
  local out = allRows()
  while #out > MAX_TODO do table.remove(out) end
  return out
end
ns._HomeTodo = todoRows -- (tests)

-- La journée : les petites choses à régler, celles vues aujourd'hui et qui n'y sont plus (faites), et les grands sujets.
-- Retenu par personnage, pour la journée seulement (ns.db.homeDay).
local function journey()
  local todo, feats = {}, {}
  for _, d in ipairs(allRows()) do
    if d.short then todo[#todo + 1] = d elseif d.kind then feats[#feats + 1] = d end
  end
  if type(ns.db.homeDay) ~= "table" then ns.db.homeDay = {} end
  local who, day = ns.charKey or "?", date("%Y-%m-%d")
  local st = ns.db.homeDay[who]
  if type(st) ~= "table" or st.d ~= day or type(st.seen) ~= "table" then st = { d = day, seen = {}, n = 0 }; ns.db.homeDay[who] = st end
  local now = {}
  for _, d in ipairs(todo) do
    now[d.key] = true
    local e = st.seen[d.key]
    if type(e) ~= "table" then st.n = (tonumber(st.n) or 0) + 1; e = { at = st.n }; st.seen[d.key] = e end
    e.t, e.i, e.s, e.done = d.title, d.icon, d.short, nil
  end
  local done = {}
  for k, e in pairs(st.seen) do
    if type(e) == "table" and not now[k] and ns.isStr(e.t) and ns.isStr(e.s) then
      e.done = tonumber(e.done) or time()
      done[#done + 1] = { key = k, title = e.t, icon = e.i, short = e.s, done = true, at = e.done }
    end
  end
  table.sort(done, function(a, b) if a.at ~= b.at then return a.at < b.at end return a.key < b.key end)
  return todo, done, feats
end
ns._HomeJourney = journey -- (tests)

-- Objets à aller chercher : partout, ou là où tu es
local function gainRows(here)
  local out, src = {}, nil
  if here then
    local ok, list = pcall(ns.ZoneUpgrades, ns, 6)
    src = ok and type(list) == "table" and list or {}
  else
    -- Le meilleur de chaque emplacement, une fois par objet (sinon la liste n'était que des arcs)
    src = {}
    local seen = {}
    for slot, up in pairs(bestBySlot()) do
      if ns.SLOT_NAMES[slot] and not ns:IsLocked(slot) and up.d and not seen[up.d.id] then seen[up.d.id] = true; src[#src + 1] = up end
    end
    table.sort(src, function(p, q) if p.pct ~= q.pct then return p.pct > q.pct end return p.d.id < q.d.id end)
  end
  for i, x in ipairs(src) do
    if i > 10 then break end -- (la carte n'en montre que ce qui tient ; à 7, il restait du vide en bas)
    local id = x.d.id
    out[i] = { col = 2, id = id, sub = ns.SourceLine(x.d), right = string.format("+%.0f %%", x.pct or 0), rightColor = GOOD,
      onClick = function() ns:ShowHub("upgrades"); hub.selKey = "i" .. id; ns:ShowHub("upgrades") end }
  end
  return out, #src
end

---------------------------------------------------------------------------
-- « Que veux-tu faire ? » : { page, titre (ce qu'on veut faire), valeur (où tu en es), ce qu'on y trouve, icône, couleur }.
-- Un sujet coupé n'a pas de carte ; la suivante de la liste prend sa place.
---------------------------------------------------------------------------
local MAX_CARDS = 6
local wantAuto
local function wantCards()
  -- Pages épinglées d'abord (Navigation.lua) : la carte habituelle si elle existe, sinon une carte à leur nom
  local auto, out, seen = wantAuto(), {}, {}
  for _, p in ipairs(HX.pins and HX.pins() or {}) do
    local c
    for _, a in ipairs(auto) do if a.page == p.key then c = a end end
    seen[p.key] = true
    out[#out + 1] = c or { page = p.key, title = p.name, value = p.where, hint = "Page épinglée", icon = p.icon }
  end
  for _, a in ipairs(auto) do if not seen[a.page] then out[#out + 1] = a end end
  for i = #out, MAX_CARDS + 1, -1 do out[i] = nil end
  return out
end
-- Sur la page : seulement les pages que le joueur a épinglées (les autres cartes : le menu du haut y mène déjà)
local function pinCards()
  local out = {}
  for _, c in ipairs(wantCards()) do
    for _, p in ipairs(HX.pins and HX.pins() or {}) do if p.key == c.page then out[#out + 1] = c; break end end
  end
  return out
end
ns._HomePins = pinCards -- (tests)
function wantAuto()
  local out = {}
  local function add(page, title, value, hint, icon, color)
    if value and ns.PageOn(page) then
      out[#out + 1] = { page = page, title = title, value = value, hint = hint, icon = ICON .. icon, color = color }
      return true
    end
  end
  local function try(fn) local ok, a, b = pcall(fn); if ok then return a, b end end
  local top60 = (UnitLevel("player") or 0) >= 60
  -- M'équiper : ce qui attend dans les sacs, sinon la part du meilleur équipement
  local n = try(function() return #ns:ComputeBestSet().changes end) or 0
  if not add("gear", "M'équiper", n > 0 and ns.N(n, "pièce à équiper", "pièces à équiper")
      or try(function() local p = ns:Progress(); return p.best > 0 and string.format(ns.Tr("%.0f %% du meilleur"), p.pct) end) or ns.FrEn("Trouver des pièces", "Find some gear"),
      "Équipement et ensembles", "INV_Chest_Plate06", n > 0 and GOOD or nil) then
    add("upgrades", "M'équiper", "Les objets qui t'améliorent", "Où les trouver, leur gain", "Spell_ChargePositive")
  end
  local raids = top60 and ns.PageOn("saves") and try(function()
    local list, locked, unread = ns:RaidsToDo()
    if #list > 0 then return ns.N(#list, "raid à faire", "raids à faire") end
    if locked == 0 and unread == 0 and #ns:OpenRaids() > 0 then return "Raids tous faits" end
  end)
  add("instances", "Faire un donjon", raids or "Lequel à ton niveau", "Boss, butin et quêtes", "INV_Misc_Key_10")
  add("pvp", "Jouer en PvP", try(function()
    local r = ns:PvPRank()
    if r > 0 then return ns.FrEn("Rang ", "Rank ") .. r end
    return "Pas encore de rang"
  end), "Rang, honneur, récompenses", ns.PVP_ICON)
  local mine, soon = 0, nil
  for _, r in ipairs(try(function() return (ns:CooldownRows(nil, true)) end) or {}) do
    if r._at == 0 then mine = mine + 1 elseif r._at and (not soon or r._at < soon) then soon = r._at end
  end
  add("profs", "Travailler mon métier", mine > 0 and ns.N(mine, "recharge prête", "recharges prêtes")
    or soon and (ns.FrEn("prêt dans ", "ready in ") .. ns.CooldownShortWait(soon)) or "Fabriquer et progresser",
    "Recettes, coûts, courses", "Trade_BlackSmithing", mine > 0 and GOOD or nil)
  add("ah", "Acheter et vendre", ns.FrEn("Prix de ton royaume", "Your realm's prices"), "Hôtel des ventes", "INV_Misc_Coin_02")
  local info = ns._GuildNavInfo and ns.GuildKey() and try(ns._GuildNavInfo) or nil
  if info then
    local ev = info["g:events"]
    add("g:overview", "Voir ma guilde", (ev and ev ~= "Rien de prévu") and (ns.Tr("Sortie") .. " " .. ev) or info["g:overview"],
      "Membres, sorties, banque", "INV_Shirt_GuildTabard_01")
  end
  -- (sans guilde, ou un module coupé : les suivantes)
  add("talents", "Choisir mes talents", "Ta spé et les plus jouées", "Talents et sorts à apprendre", "Ability_Marksmanship")
  add("bags", "Ranger mes sacs", "Sacs et banque", "Objets de tes personnages", "INV_Misc_Bag_08")
  add("chars", "Suivre mes personnages", "Niveau, or et métiers", "Rerolls et réputations", "INV_Misc_GroupLooking")
  return out
end
ns._HomeCards = wantCards -- (tests)

---------------------------------------------------------------------------
-- Ta classe (22/12/2026, « optimisé pour la classe du joueur connecté », choix « Accueil selon la classe ») : quatre cases
-- au plus. D'abord ce qui est propre à la classe (familier, munitions, poisons, fragments, composants), puis la prochaine
-- quête de classe et le prochain sort. Rien d'inventé : une valeur que le jeu ne donne pas n'a pas de case.
---------------------------------------------------------------------------
ns.ConfortDefine("classe", "Sur l'accueil", {
  { key = "homeClass", label = "Ta classe sur l'accueil", desc = "Ce qui compte pour le personnage connecté : familier, munitions, poisons, fragments d'âme ou composants, prochaine quête de classe et prochain sort.", def = false,
    changed = function() if hub and hub.page == "home" and hub.IsShown and hub:IsShown() then ns:ShowHub("home") end end },
})
local MOODS = { { "Mécontent", BAD }, { "Satisfait", WARN }, { "Heureux", GOOD } }
local WEAPON = { ROGUE = { 20, "Poisons", "Ability_Poisons" }, SHAMAN = { 10, "Enchantement d'arme", "Spell_Nature_RockBiter" } }
local MAX_CLASS = 4
local function classCells()
  local out = {}
  local _, class = UnitClass("player")
  local lvl = UnitLevel("player") or 1
  local function add(max, title, value, icon, color, page, key)
    if #out >= max or not value then return end
    out[#out + 1] = { key = key, title = title, value = value, icon = type(icon) == "string" and not icon:find("\\") and ICON .. icon or icon, color = color,
      page = page and ns.PageOn(page) and page or nil }
  end
  local function try(fn) local ok, a, b = pcall(fn); if ok then return a, b end end
  if (class == "HUNTER" and lvl >= 10) or class == "WARLOCK" then
    local has = try(function() return UnitExists("pet") end) == true
    local name = has and try(function() return (UnitName("pet")) end)
    name = ns.isStr(name) and name ~= "" and name or nil
    local mood = class == "HUNTER" and has and ns._PetHappiness and MOODS[try(ns._PetHappiness) or 0]
    local label = class == "HUNTER" and "Ton familier" or "Ton démon"
    if not has then add(MAX_CLASS, label, "Pas avec toi", class == "HUNTER" and "Ability_Hunter_BeastCall" or "Spell_Shadow_SummonImp", nil, "pets", "pet")
    else add(MAX_CLASS, mood and name or label, mood and mood[1] or name, class == "HUNTER" and "Ability_Hunter_BeastCall" or "Spell_Shadow_SummonImp", mood and mood[2], "pets", "pet") end
  end
  if (class == "HUNTER" or class == "WARRIOR" or class == "ROGUE") and GetInventoryItemID and try(function() return GetInventoryItemID("player", 0) end) then
    local n = try(function() return GetInventoryItemCount("player", 0) end)
    if ns.isNum(n) then add(MAX_CLASS, "Munitions", tostring(n), try(function() return GetInventoryItemTexture("player", 0) end) or "INV_Ammo_Arrow_02", n < (class == "HUNTER" and 200 or 50) and WARN or nil, "bags", "ammo") end
  end
  local w = WEAPON[class]
  if w and lvl >= w[1] and ns._WeaponLeft then
    local on, miss = 0, 0
    for _, slot in ipairs({ 16, 17 }) do
      local s = try(function() return ns._WeaponLeft(slot) or 0 end)
      -- (math.huge : pas d'arme, ou le jeu ne le dit pas)
      if s == 0 then miss = miss + 1 elseif s and s ~= math.huge then on = on + 1 end
    end
    if on + miss > 0 then add(MAX_CLASS, w[2], miss == 0 and "En place" or on > 0 and "Il manque une arme" or "Pas en place", w[3], miss == 0 and GOOD or WARN) end
  end
  local list = {}
  for i, id in ipairs((ns.CLASS_REAGENTS or {})[class] or {}) do
    local n = try(function() return C_Item.GetItemCount(id) end)
    if ns.isNum(n) then list[#list + 1] = { id = id, n = n, i = i } end
  end
  -- (ceux que tu as, sinon le premier de la liste une fois au niveau d'en avoir besoin)
  local some = false
  for _, r in ipairs(list) do some = some or r.n > 0 end
  for _, r in ipairs(list) do
    if r.n > 0 or (not some and lvl >= ns.ReagentLevel(r.id)) then
      local name = try(function() return C_Item.GetItemNameByID(r.id) end)
      add(2, ns.isStr(name) and name or "Composants", tostring(r.n), try(function() return C_Item.GetItemIconByID(r.id) end) or "INV_Misc_Dust_01",
        r.n < ns.ReagentLow(r.id) and WARN or nil, "bags")
      some = true -- (un seul à zéro : le premier qui te sert déjà)
    end
  end
  -- Prochaine quête de classe (page Quêtes de classe)
  if ns.ClassMilestone and ns.PageOn("cquests") then
    try(function()
      local _, _, race = UnitRace("player")
      for _, m in ipairs((ns.CLASS_QUESTS or {})[class] or {}) do
        local st = ns:ClassMilestone(m, { ns.RaceBit(race) or 1 })
        if st.next and not st.finished then
          local t = ns.QuestTitle and ns.QuestTitle(st.next.id)
          if not ns.isStr(t) or t:find("^Quête n° ") then t = st.next.name end
          add(MAX_CLASS, "Quête de classe", t, m[3], nil, "cquests")
          return
        end
      end
    end)
  end
  -- Prochain sort du maître : à apprendre maintenant, sinon le suivant avec son niveau
  if ns.PageOn("trainer") then
    try(function()
      local P = ns:TrainerPlan(6)
      local e = P.now[1] or P.soon[1] or P.later[1]
      if not e then return end
      local name = ns:SpellLabel(e.id)
      add(MAX_CLASS, #P.now > 0 and "Sort à apprendre" or ns.FrEn("Sort au niveau ", "Spell at level ") .. e.lvl, ns.isStr(name) and name or nil, ns:SpellIcon(e.id), #P.now > 0 and GOOD or nil, "trainer")
    end)
  end
  return out
end
ns._HomeClass = classCells -- (tests)

---------------------------------------------------------------------------
-- « Que faire maintenant » (30/12/2026, grand chantier, point 6 : « ajoute seulement ce qui manque ») : trois cartes au
-- plus — la quête de ton journal la plus proche, ta meilleure amélioration qu'on sait situer, un donjon à ton niveau —
-- chacune avec un gros bouton « M'y emmener » : le repère du jeu est posé et la flèche s'allume. Rien d'inventé : une
-- carte sans lieu connu n'est pas montrée. { key, over, title, sub, icon, label, map, x, y, page, open }
---------------------------------------------------------------------------
ns.ConfortDefine("carte", "Sur l'accueil", {
  { key = "homeNow", label = "Que faire maintenant", desc = "Sur l'accueil : ta quête la plus proche, ta meilleure amélioration et un donjon à ton niveau, avec un bouton « M'y emmener » qui lance la flèche.", def = false,
    changed = function() if hub and hub.page == "home" and hub.IsShown and hub:IsShown() then ns:ShowHub("home") end end },
})
local function metres(d)
  if not ns.isNum(d) then return nil end
  if d >= 1000 then return ns._HubDec(string.format("%.1f km", d / 1000)) end
  return string.format("%d m", math.floor(d / 10 + 0.5) * 10)
end
-- Où mène une amélioration : l'entrée de son donjon ou de son raid, ou celui qui donne sa quête ; nil : lieu inconnu
local function upgradePlace(d)
  local t, a, b = ns.ParseSource(d.src)
  if t == "d" then
    local zone = tonumber(a)
    if not zone then return nil end
    zone = ns.WingOf and ns.WingOf(zone, "d", b) or zone
    if not ns.INSTANCE_INFO[zone] or ns:InstanceOpen(zone) == false or ns.EnemyInstance(zone) then return nil end
    local map, x, y = ns.InstanceEntrance(zone)
    if not map and ns.WingParent then map, x, y = ns.InstanceEntrance(ns.WingParent(zone)) end
    if map then return { map = map, x = x, y = y, label = ns.InstanceName(zone), zone = zone } end
  elseif t == "q" and ns.QuestGiverAt then
    local ok, g = pcall(ns.QuestGiverAt, tonumber(b))
    if ok and type(g) == "table" and g.map and g.x then return { map = g.map, x = g.x, y = g.y, label = g.name } end
  end
end
-- Un donjon à cinq, ouvert, dont la tranche de niveaux contient le tien et dont l'entrée est connue : celui où tu as le
-- plus à gagner s'il en fait partie, sinon celui qui commence le plus près de ton niveau
local function levelDungeon()
  local level = UnitLevel("player") or 0
  local ok, top = pcall(bestDungeon)
  top = ok and type(top) == "table" and top or nil
  local best
  for zid, info in pairs(ns.INSTANCE_INFO) do
    if info[3] == 5 and (info[1] or 99) <= level and level <= (info[2] or 0) and ns:InstanceOpen(zid) ~= false and not ns.EnemyInstance(zid) then
      local map, x, y = ns.InstanceEntrance(zid)
      if map then
        local e = { zone = zid, lo = info[1], hi = info[2], map = map, x = x, y = y, n = top and top.zone == zid and top.n or 0 }
        if not best or e.n > best.n or (e.n == best.n and (e.lo > best.lo or (e.lo == best.lo and zid < best.zone))) then best = e end
      end
    end
  end
  return best
end
local function nowCards()
  local out = {}
  -- La quête la plus proche
  local okQ, q = pcall(ns.NearestQuest or function() end)
  if okQ and type(q) == "table" and q.map then
    local what = q.turnIn and (q.who and string.format(ns.FrEn("À rendre à %s", "Turn in to %s"), q.who) or ns.FrEn("À rendre", "Ready to turn in"))
      or q.text or ns.FrEn("Prochain objectif", "Next objective")
    local far = metres(q.dist)
    out[#out + 1] = { key = "quest", over = ns.FrEn("Quête la plus proche", "Nearest quest"), title = q.title or "", sub = what .. (far and (" · " .. far) or ""),
      icon = ICON .. (q.turnIn and "INV_Misc_Book_08" or "INV_Misc_Note_01"), label = q.title or ns.FrEn("Ta quête", "Your quest"), map = q.map, x = q.x, y = q.y }
  end
  -- La meilleure amélioration qu'on sait situer (le meilleur de chaque emplacement, la plus forte d'abord)
  local ups, seen = {}, {}
  for slot, up in pairs(bestBySlot()) do
    if ns.SLOT_NAMES[slot] and not ns:IsLocked(slot) and up.d and not seen[up.d.id] then seen[up.d.id] = true; ups[#ups + 1] = up end
  end
  table.sort(ups, function(p, r) if p.pct ~= r.pct then return p.pct > r.pct end return p.d.id < r.d.id end)
  for _, up in ipairs(ups) do
    local at = upgradePlace(up.d)
    if at then
      local id = up.d.id
      out[#out + 1] = { key = "upgrade", over = ns.FrEn("Meilleure amélioration", "Best upgrade"), title = homeName(id) or "", item = id,
        sub = string.format("+%.0f %% · %s", up.pct or 0, at.label or ""), icon = itemIcon(id), label = at.label or homeName(id) or "", map = at.map, x = at.x, y = at.y,
        open = function() ns:ShowHub("upgrades"); hub.selKey = "i" .. id; ns:ShowHub("upgrades") end }
      break
    end
  end
  -- Un donjon à ton niveau
  local d = levelDungeon()
  if d then
    local name = ns.InstanceName(d.zone)
    out[#out + 1] = { key = "dungeon", over = ns.FrEn("Donjon à ton niveau", "Dungeon at your level"), title = name,
      sub = string.format(ns.FrEn("Niveaux %d à %d", "Levels %d to %d"), d.lo, d.hi) .. (d.n > 0 and (" · " .. ns.N(d.n, ns.FrEn("emplacement à améliorer", "slot to upgrade"), ns.FrEn("emplacements à améliorer", "slots to upgrade"))) or ""),
      icon = ICON .. "INV_Misc_Key_10", label = name, map = d.map, x = d.x, y = d.y,
      open = ns.PageOn("instances") and function() hub.instSel, hub.instBoss = d.zone, false; ns:ShowHub("instances") end or nil }
  end
  return out
end
ns._HomeNow = nowCards -- (tests)
-- « M'y emmener » : le repère du jeu, et la flèche (allumée si elle ne l'était pas : c'est ce que le bouton promet)
local function takeMe(d)
  if not (type(d) == "table" and d.map) then return end
  if not ns:ConfortOn("arrow") then ns:SetConfort("arrow", true) end
  if not ns.GoTo(d.map, d.x, d.y, d.label) then ns.Notice(ns.FrEn("Le jeu n'a pas pu poser le repère.", "The game could not set the pin.")) return end
  local inside = IsInInstance and IsInInstance()
  ns.Notice(inside and string.format(ns.FrEn("Repère posé : %s. La flèche reprend dès ta sortie de l'instance.", "Pin placed: %s. The arrow resumes once you leave the instance."), d.label)
    or string.format(ns.FrEn("En route : %s.", "On your way: %s."), d.label))
end
ns._HomeTakeMe = takeMe -- (tests)

-- Le tableau de bord (26/12/2026, « je n'aime pas » les grandes cartes illustrées, puis « sobre, sans images » et « mon
-- tableau de bord : des chiffres clairs sur ton personnage, on voit tout d'un coup d'œil, sans conseil ») : une case par
-- sujet, son chiffre en grand, une ligne dessous, une jauge quand il y a un but. Un sujet coupé ou sans chiffre connu
-- n'a pas de case. { key, page, icon, label, value, sub, pct, color, go }
local MAX_STATS = 12
local function homeStats()
  local out = {}
  local function try(fn) local ok, a, b, c = pcall(fn); if ok then return a, b, c end end
  local function add(d) if d and d.value ~= nil and #out < MAX_STATS then d.icon = ICON .. d.icon; out[#out + 1] = d end end
  local level = UnitLevel("player") or 0
  -- Niveau (avant 60) : où en est la barre d'expérience
  if level > 0 and level < 60 and UnitXP and UnitXPMax then
    local xp, max = try(function() return UnitXP("player"), UnitXPMax("player") end)
    if ns.isNum(xp) and ns.isNum(max) and max > 0 then
      add({ key = "stat:level", page = "gear", icon = "Spell_Holy_SurgeOfLight", label = ns.FrEn("Niveau", "Level"), value = tostring(level),
        sub = string.format(ns.FrEn("%d %% vers le niveau %d", "%d%% to level %d"), math.floor(xp / max * 100), level + 1), pct = xp / max * 100 })
    end
  end
  -- Améliorations : combien d'emplacements ont mieux, et le plus gros gain
  if ns.PageOn("upgrades") then
    local rows, total = try(function() return gainRows(false) end)
    if type(rows) == "table" then
      total = ns.isNum(total) and total or #rows
      local bare, worn = level < 60, try(function() return ns:Equipped().links end) or {}
      for slot = 1, 16 do if slot ~= 4 and not worn[slot] then bare = true end end
      local lines = {}
      for i = 1, math.min(3, #rows) do
        local nm = try(function() return homeName(rows[i].id) end)
        if ns.isStr(nm) and nm ~= "" then lines[#lines + 1] = { nm, rows[i].right, GOOD } end
      end
      local okD, top = pcall(bestDungeon)
      add({ key = "stat:upgrades", n = total, rows = rows, first = okD and top or nil, lines = lines, page = "upgrades", icon = "Spell_ChargePositive", label = ns.FrEn("Améliorations", "Upgrades"), value = tostring(total),
        sub = total > 0 and (ns.FrEn(total > 1 and "emplacements à améliorer" or "emplacement à améliorer", total > 1 and "slots to improve" or "slot to improve")
            .. (rows[1] and (ns.FrEn(", jusqu'à ", ", up to ") .. rows[1].right) or ""))
          or bare and ns.FrEn("Rien de mieux connu à ton niveau", "Nothing better known at your level")
          or ns.FrEn("Tu portes le meilleur du jeu", "You wear the best in the game"),
        color = total > 0 and GOOD or nil })
    end
  end
  -- Enchantements : les pièces sans bonus
  if ns.PageOn("enchants") or ns.PageOn("gear") then
    local miss = try(function() return ns:MissingEnchants() end)
    if type(miss) == "table" then
      local lines = {}
      for i = 1, math.min(3, #miss) do
        local nm = try(function() return ns.Tr(slotLabel(miss[i])) end)
        if ns.isStr(nm) then lines[#lines + 1] = { nm, ns.FrEn("sans bonus", "no bonus"), WARN } end
      end
      add({ key = "stat:ench", lines = lines, page = ns.PageOn("enchants") and "enchants" or "gear", icon = "Trade_Engraving", label = ns.FrEn("Enchantements", "Enchants"), value = tostring(#miss),
        sub = #miss > 0 and ns.FrEn(#miss > 1 and "pièces sans bonus" or "pièce sans bonus", #miss > 1 and "pieces without a bonus" or "piece without a bonus")
          or ns.FrEn("Toutes tes pièces ont leur bonus", "Every piece has its bonus"), color = #miss > 0 and WARN or nil })
    end
  end
  -- JcJ : ton rang, les points du rang en cours, tes parties du jour
  if ns.PageOn("pvp") then
    local info = try(function() return ns:PvPProgression() end)
    local rank = try(function() return ns:PvPRank() end)
    if ns.isNum(rank) then
      local parts, pct, lines = {}, nil, {}
      if type(info) == "table" and ns.isNum(info.renownReputationEarned) and ns.isNum(info.renownLevelThreshold) and info.renownLevelThreshold > 0 then
        parts[1] = ns.BigNum(info.renownReputationEarned) .. " / " .. ns.BigNum(info.renownLevelThreshold) .. ns.FrEn(" points", " points")
        pct = info.renownReputationEarned / info.renownLevelThreshold * 100
        lines[#lines + 1] = { ns.FrEn("Points du rang", "Rank points"), ns.BigNum(info.renownReputationEarned) .. " / " .. ns.BigNum(info.renownLevelThreshold) }
        lines[#lines + 1] = { ns.FrEn("Avant le rang suivant", "To the next rank"), ns.BigNum(math.max(0, info.renownLevelThreshold - info.renownReputationEarned)) }
      end
      local today = ns.BGToday and try(function() return (ns.BGToday()) end)
      if type(today) == "table" and today.n > 0 then
        parts[#parts + 1] = string.format(ns.FrEn(today.w > 1 and "%d victoires sur %d aujourd'hui" or "%d victoire sur %d aujourd'hui", "%d of %d won today"), today.w, today.n)
        lines[#lines + 1] = { ns.FrEn("Aujourd'hui", "Today"), string.format(ns.FrEn(today.w > 1 and "%d victoires sur %d" or "%d victoire sur %d", "%d of %d won"), today.w, today.n),
          today.w * 2 >= today.n and GOOD or nil }
      end
      add({ key = "stat:pvp", lines = lines, page = "pvp", icon = ns.PVP_ICON, label = ns.FrEn("PvP", "PvP"),
        value = rank > 0 and (ns.FrEn("Rang ", "Rank ") .. rank) or ns.FrEn("Sans rang", "No rank"), sub = table.concat(parts, " · "), pct = pct })
    end
  end
  -- Raids de la semaine (niveau 60) : ceux qu'il reste à faire
  if level >= 60 and ns.PageOn("saves") then
    local list, locked, unread = try(function() return ns:RaidsToDo() end)
    local open = try(function() return #ns:OpenRaids() end) or 0
    if type(list) == "table" and open > 0 and (#list > 0 or (locked == 0 and unread == 0)) then
      local names = {}
      for i = 1, math.min(2, #list) do names[i] = try(function() return ns.ZoneName(list[i].zid or list[i].zone) end) or list[i].name end
      local left = try(function() local at = ns:RaidReset(); return at and ns.SpanText(at - time()) end)
      local lines = {}
      for i = 1, math.min(3, #list) do
        local nm = names[i] or try(function() return ns.ZoneName(list[i].zid or list[i].zone) end) or list[i].name
        if ns.isStr(nm) then lines[#lines + 1] = { nm, ns.FrEn("à faire", "to do"), WARN } end
      end
      if ns.isStr(left) and #lines < 3 then lines[#lines + 1] = { ns.FrEn("Remise à zéro", "Reset"), ns.FrEn("dans ", "in ") .. left } end
      add({ key = "stat:raids", lines = lines, page = "saves", icon = "INV_Misc_Head_Dragon_01", label = ns.FrEn("Raids à faire", "Raids to do"), value = tostring(#list),
        sub = #list > 0 and (#names > 0 and ns.isStr(names[1]) and (table.concat(names, ", ") .. (#list > 2 and "…" or "")) or "")
          or (ns.FrEn("Tous faits cette semaine", "All done this week") .. (ns.isStr(left) and (ns.FrEn(" · retour dans ", " · back in ") .. left) or "")),
        color = #list > 0 and WARN or GOOD })
    end
  end
  -- Réputation : la plus proche du rang suivant
  if ns.PageOn("reps") and ns.RepCatalog and ns.REP_RANKS then
    local best, r
    local close = {}
    for _, f in ipairs(try(function() return ns:RepCatalog() end) or {}) do
      local st, name, cur, max = ns:RepStatus(f)
      if ns.isNum(st) and st >= 4 and st < 8 and ns.isNum(cur) and ns.isNum(max) and max > 0 and cur > 0 then
        if ns.isStr(name) and ns.REP_RANKS[st + 1] then close[#close + 1] = { name = name, r = cur / max, left = max - cur, rank = ns.REP_RANKS[st + 1] } end
        if not r or cur / max > r then r, best = cur / max, { f = f, name = name, left = max - cur, rank = ns.REP_RANKS[st + 1] } end
      end
    end
    table.sort(close, function(p, q) if p.r ~= q.r then return p.r > q.r end return p.name < q.name end)
    local lines = {}
    for i = 1, math.min(3, #close) do
      lines[i] = { close[i].name, string.format(ns.FrEn("%s avant %s", "%s to %s"), ns.BigNum(close[i].left), ns.Tr(close[i].rank)) }
    end
    if best and best.rank then
      add({ key = "stat:rep", close = close, lines = lines, page = "reps", icon = "INV_Misc_Note_02", label = ns.FrEn("Réputation", "Reputation"), value = string.format("%d %%", math.floor(r * 100)),
        sub = best.name .. " · " .. string.format(ns.FrEn("encore %s avant %s", "%s to go to %s"), ns.BigNum(best.left), ns.Tr(best.rank)), pct = r * 100,
        go = function() if ns._RepsView then ns._RepsView.open = best.f.id end; ns:ShowHub("reps") end })
    end
  end
  -- Métiers : tes niveaux, et les recharges prêtes
  if ns.PageOn("profs") then
    local profs = try(function() return ns:MyProfessions() end)
    if type(profs) == "table" and #profs > 0 then
      local ranks, names, sum, max = {}, {}, 0, 0
      for i = 1, math.min(2, #profs) do
        ranks[i], names[i] = tostring(profs[i].rank), profs[i].name
        sum, max = sum + profs[i].rank, max + math.max(300, profs[i].max or 0)
      end
      local ready = 0
      for _, x in ipairs(try(function() return (ns:CooldownRows(nil, true)) end) or {}) do if x._at == 0 then ready = ready + 1 end end
      local lines = {}
      for i = 1, math.min(ready > 0 and 2 or 3, #profs) do
        if ns.isStr(profs[i].name) then lines[#lines + 1] = { profs[i].name, profs[i].rank .. " / " .. math.max(300, profs[i].max or 0), profs[i].rank >= math.max(300, profs[i].max or 0) and GOOD or nil } end
      end
      if ready > 0 then lines[#lines + 1] = { ns.FrEn(ready > 1 and "Recharges prêtes" or "Recharge prête", ready > 1 and "Cooldowns ready" or "Cooldown ready"), tostring(ready), GOOD } end
      add({ key = "stat:profs", lines = lines, page = "profs", icon = "Trade_BlackSmithing", label = ns.FrEn("Métiers", "Professions"), value = table.concat(ranks, " · "),
        sub = table.concat(names, " · ") .. (ready > 0 and (" · " .. ns.N(ready, "recharge prête", "recharges prêtes")) or ""),
        pct = max > 0 and sum / max * 100 or nil, color = ready > 0 and GOOD or nil })
    end
  end
  -- Sacs : les places libres (sacs ordinaires)
  if ns.PageOn("bags") and C_Container and C_Container.GetContainerNumFreeSlots and C_Container.GetContainerNumSlots then
    local free, size = 0, 0
    for bag = 0, (NUM_BAG_SLOTS or 4) do
      local n, f, family = try(function() local a, b = C_Container.GetContainerNumFreeSlots(bag); return C_Container.GetContainerNumSlots(bag), a, b end)
      if ns.isNum(n) and ns.isNum(f) and (family == nil or family == 0) then free, size = free + f, size + n end
    end
    if size > 0 then
      add({ key = "stat:bags", lines = { { ns.FrEn(free > 1 and "Places libres" or "Place libre", free == 1 and "Free slot" or "Free slots"), string.format(ns.FrEn("%d sur %d", "%d of %d"), free, size) } }, page = "bags", icon = "INV_Misc_Bag_08", label = ns.FrEn("Sacs", "Bags"), value = tostring(free),
        sub = string.format(ns.FrEn(free > 1 and "places libres sur %d" or "place libre sur %d", free == 1 and "free slot out of %d" or "free slots out of %d"), size),
        pct = (size - free) / size * 100, color = free <= 2 and BAD or free <= 5 and WARN or nil })
    end
  end
  -- Or : le tien, et celui de tous tes personnages
  if GetMoney then
    local mine = try(GetMoney)
    if ns.isNum(mine) then
      local all, n = mine, 1
      local others = {}
      for key, c in pairs(ns.db and ns.db.chars or {}) do
        local m = key ~= ns.charKey and type(c) == "table" and type(c.inv) == "table" and c.inv.money
        if ns.isNum(m) and not (ns.CharHidden and ns.CharHidden(key)) then
          all, n = all + m, n + 1
          if ns.isStr(key) then others[#others + 1] = { name = (key:gsub("%-.*$", "")), m = m } end
        end
      end
      table.sort(others, function(p, q) if p.m ~= q.m then return p.m > q.m end return p.name < q.name end)
      local lines = {}
      for i = 1, math.min(2, #others) do lines[i] = { others[i].name, ns.BigNum(math.floor(others[i].m / 10000)) .. ns.FrEn(" po", " g") } end
      if n > 1 then lines[#lines + 1] = { ns.FrEn("En tout", "In all"), ns.BigNum(math.floor(all / 10000)) .. ns.FrEn(" po", " g"), { 1, 0.82, 0.2 } } end
      add({ key = "stat:gold", lines = lines, page = ns.PageOn("chars") and "chars" or ns.PageOn("bags") and "bags" or nil, icon = "INV_Misc_Coin_02", label = ns.FrEn("Or", "Gold"),
        value = ns.BigNum(math.floor(mine / 10000)) .. ns.FrEn(" po", " g"),
        sub = n > 1 and string.format(ns.FrEn("%s po sur tes %d personnages", "%s g across your %d characters"), ns.BigNum(math.floor(all / 10000)), n)
          or string.format(ns.FrEn("%d pa %d pc en plus", "plus %d s %d c"), math.floor(mine / 100) % 100, mine % 100) })
    end
  end
  -- Guilde : qui est en ligne, la prochaine sortie
  if ns._GuildNavInfo and ns.GuildKey and ns.GuildKey() and ns.PageOn("g:overview") then
    local info = try(ns._GuildNavInfo)
    local on = type(info) == "table" and ns.isStr(info["g:overview"]) and info["g:overview"]:match("^(%d+)")
    if on then
      local ev = info["g:events"]
      -- (sans sortie prévue, « en ligne » sous le chiffre suffit)
      local lines = {}
      if ns.isStr(ev) and ev ~= "Rien de prévu" then lines = { { ns.FrEn("En ligne", "Online"), on, GOOD }, { ns.Tr("Sortie"), ev } } end
      add({ key = "stat:guild", lines = lines, page = "g:overview", icon = "INV_Shirt_GuildTabard_01", label = ns.FrEn("Guilde", "Guild"), value = on,
        sub = ns.FrEn("en ligne", "online") .. ((ns.isStr(ev) and ev ~= "Rien de prévu") and (" · " .. ns.Tr("Sortie") .. " " .. ev) or "") })
    end
  end
  return out
end
ns._HomeStats = homeStats -- (tests)

-- Noms d'objets arrivés du serveur (ns:RefreshHubItems) : une carte écrite avec un nom d'attente (celui de la base,
-- parfois en anglais) est refaite dès que le jeu donne le vrai. Vu en capture le 26/12 : « Gloomrunner's Ring » sur
-- l'accueil, « Anneau de tristecourse » partout ailleurs.
function ns._HomeRefill()
  if hub.page ~= "home" or not next(ns._homeWait) then return end
  local GetInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo
  if not GetInfo then return end
  for id in pairs(ns._homeWait) do
    local ok, name = pcall(GetInfo, id)
    if ok and ns.isStr(name) then
      for k in pairs(ns._homeWait) do ns._homeWait[k] = nil end
      return ns:RefreshHubSoon("home")
    end
  end
end
end)
