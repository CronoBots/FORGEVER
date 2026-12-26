-- 26/12/2026, « un écran d'accueil interactif beaucoup plus immersif », choix « Le parcours du jour » : à droite du
-- personnage, la journée dans l'ordre, étape par étape (ns._HomeJourney) ; une étape faite se coche et la barre avance.
-- Les six cartes « Que veux-tu faire ? » s'en vont (le menu du haut mène aux mêmes pages) : seules les pages épinglées
-- gardent un raccourci. Les plus gros gains : une rangée d'objets à survoler, en bas.
-- FORGEVER — Mon personnage : l'accueil (21/12/2026, choix « Ton héros », puis « Accueil avec raccourcis » : « tout doit
-- être facile à trouver et comprendre ») : ton personnage en 3D et sa progression à gauche ; à droite « Que veux-tu
-- faire ? », la recherche et six grandes cartes nommées par ce qu'on veut faire (seulement les modules activés) ; en
-- dessous, ce qu'il y a à faire et les plus gros gains. Un clic mène partout à l'endroit où agir.
local _, ns = ...
ns.DeferModule("perso", function()
if not ns.HubEnv then return end
if setfenv then setfenv(1, ns.HubEnv) end

local GAP = 14 -- entre deux cartes
local PADC = 16 -- marge intérieure d'une carte
local HERO_W, HEAD_H, CARD_H, COLS = 460, 48, 96, 3 -- (personnage : 320, puis 390 le 22/12/2026, 460 avec le parcours du jour du 26/12/2026)
local LINE = 48 -- hauteur d'une ligne
local CLASS_H = 54 -- hauteur d'une case « Ta classe »
local PIN_H = 40 -- hauteur d'un raccourci de page épinglée
local STEP_H, DONE_H, STEP_TOP, NODE_X = 46, 28, 58, 18 -- parcours : étape à faire, étape faite, haut de la liste, place du fil
local GAIN_H, TILE, TILE_W, TILE_GAP = 122, 44, 58, 8 -- gains : hauteur de la carte, icône, largeur d'une case, écart
local CHECK = "Interface\\RaidFrame\\ReadyCheck-Ready"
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
      if t == "d" and kind == "1" and zone and not seen[zone] and ns.INSTANCE_INFO[zone] and ns:InstanceOpen(zone) ~= false then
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
      add({ key = "todo:pvp", title = ns.N(n, ns.FrEn("récompense JcJ à prendre", "PvP reward to claim"), ns.FrEn("récompenses JcJ à prendre", "PvP rewards to claim")), icon = "INV_BannerPVP_01",
        sub = itemName(first) or "", right = "Voir", rightColor = "accent", onClick = function() ns._ShopOpen("goal") end })
    end
  end
  if ns.PageOn("crates") and ns.CrateList then
    local n = 0
    for _, c in ipairs(ns:CrateList()) do n = n + (tonumber(c.have) or 0) end
    if n > 0 then
      add({ key = "todo:crates", title = ns.N(n, ns.FrEn("caisse à rendre", "crate to turn in"), ns.FrEn("caisses à rendre", "crates to turn in")), icon = "INV_Crate_03",
        sub = ns.FrEn("Des faveurs marchandes t'attendent", "Trade favors are waiting for you"), right = "Voir", rightColor = "accent", onClick = open("crates") })
    end
  end
  if ns.PageOn("books") and ns.LibraryBooks then
    local _, b = ns.LibraryBooks()
    local n = (b.bag or 0) + (b.bank or 0)
    if n > 0 then
      add({ key = "todo:books", title = ns.N(n, ns.FrEn("livre à rapporter", "book to turn in"), ns.FrEn("livres à rapporter", "books to turn in")), icon = "INV_Misc_Book_09",
        sub = (b.bag or 0) > 0 and ns.FrEn("Au bibliothécaire de ta capitale", "To the librarian in your capital") or ns.FrEn("Il attend à la banque", "Waiting in your bank"), right = "Voir", rightColor = "accent", onClick = open("books") })
    end
  end
end
local function realRow(add)
  if not ((UnitLevel("player") or 0) >= 60 and ns.PageOn("reals") and ns.RealDungeons) then return end
  local left, top = 0, nil
  for _, d in ipairs(ns:RealDungeons()) do left = left + d.n; if d.n > 0 then top = top or d end end
  if top then
    add({ key = "todo:reals", title = ns.N(left, ns.FrEn("Réal à gagner aujourd'hui", "Real to earn today"), ns.FrEn("Réaux à gagner aujourd'hui", "Reals to earn today")), icon = "INV_Misc_Coin_04",
      sub = string.format(ns.FrEn("%s en donne %d", "%s gives %d"), top.name, top.n), right = "Voir", rightColor = "accent", onClick = function() ns:ShowHub("reals") end })
  end
end
-- Pour la semaine : le champ de bataille à l'honneur, et la faction tout près du rang suivant (sept dixièmes au moins)
local function nearRows(add)
  if ns.PageOn("pvp") and ns.CallToArms and (UnitLevel("player") or 0) >= 10 then
    local c = ns:CallToArms()
    if c and ns.isStr(c.name) then
      add({ key = "todo:call", title = c.name, icon = "INV_BannerPVP_02", sub = ns.FrEn("Appel aux armes : plus d'honneur cette semaine", "Call to arms: more honor this week"),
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
      add({ key = "todo:rep", title = best.name, icon = "INV_Misc_Note_02", sub = string.format(ns.FrEn("encore %s avant %s", "%s to go to %s"), ns.BigNum(best.left), ns.Tr(best.rank)),
        right = string.format("%d %%", math.floor(r * 100)), rightColor = "accent", onClick = function() if ns._RepsView then ns._RepsView.open = best.f.id end; ns:ShowHub("reps") end })
    end
  end
end
local function todoRows()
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
  if worst < 0.25 then
    add({ key = "todo:repair", title = "Équipement abîmé", icon = "Trade_BlackSmithing", sub = "Répare avant ton prochain donjon.",
      right = string.format("%.0f %%", worst * 100), rightColor = BAD, onClick = ns.PageOn("gear") and function() ns:ShowHub("gear") end or nil })
  end
  if C_Container and free <= 4 then
    add({ key = "todo:bags", title = "Sacs presque pleins", icon = "INV_Misc_Bag_08", sub = "Passe chez un marchand.",
      right = ns.N(free, "place libre", "places libres"), rightColor = WARN, onClick = ns.PageOn("bags") and function() ns:ShowHub("bags") end or nil })
  end
  local missing = ns.PageOn("gear") and ns:MissingEnchants() or {}
  if #missing > 0 then
    local names = {}
    for i = 1, math.min(3, #missing) do names[i] = ns.Tr(slotLabel(missing[i])) end
    add({ key = "todo:ench", title = ns.N(#missing, "pièce à enchanter", "pièces à enchanter"), icon = "Trade_Engraving",
      sub = table.concat(names, ", ") .. (#missing > 3 and "…" or ""), right = "Voir", rightColor = "accent", onClick = function() ns:ShowHub("gear") end })
  end
  local learn = tonumber((hub.pageCounts or {}).trainer) or 0
  if learn > 0 and ns.PageOn("trainer") then
    add({ key = "todo:learn", title = ns.N(learn, "sort à apprendre", "sorts à apprendre"), icon = "INV_Misc_Book_11",
      sub = "Chez ton maître de classe", right = "Voir", rightColor = "accent", onClick = function() ns:ShowHub("trainer") end })
  end
  if ns.PageOn("profs") then
    local ok, rows = pcall(function() return (ns:CooldownRows(nil, true)) end)
    local head, name, n = nil, nil, 0
    for _, r in ipairs(ok and rows or {}) do
      if r.header then head = r.header elseif r._at == 0 then n = n + 1; name = name or head end
    end
    if n > 0 then
      add({ key = "todo:cd", title = ns.N(n, "recharge de métier prête", "recharges de métier prêtes"), icon = "Trade_BlackSmithing",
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
      add({ key = "todo:raid", title = ns.N(left, "raid à faire", "raids à faire"), icon = "INV_Misc_Head_Dragon_01",
        sub = ns.RaidName(first) or "", right = "Voir", rightColor = "accent", onClick = function() ns:ShowHub("saves") end })
    end
  end
  if ns.PageOn("instances") then
    local ok, d = pcall(bestDungeon)
    if ok and d then
      add({ key = "todo:dungeon", title = ns.InstanceName(d.zone), icon = "INV_Misc_Key_10", sub = ns.N(d.n, "emplacement à améliorer", "emplacements à améliorer"),
        right = string.format("+%.0f %%", d.pct), rightColor = GOOD,
        onClick = function() hub.instSel, hub.instBoss = d.zone, false; ns:ShowHub("instances") end })
    end
  end
  pcall(realRow, add)
  pcall(nearRows, add)
  while #out > MAX_TODO do table.remove(out) end
  return out
end
ns._HomeTodo = todoRows -- (tests)

-- Le parcours du jour : les étapes à faire (todoRows, la première est « la suivante »), et celles qu'on a vues aujourd'hui
-- et qui n'y sont plus : faites. Retenu par personnage, pour la journée seulement (ns.db.homeDay).
local function journey()
  local todo = todoRows()
  if type(ns.db.homeDay) ~= "table" then ns.db.homeDay = {} end
  local who, day = ns.charKey or "?", date("%Y-%m-%d")
  local st = ns.db.homeDay[who]
  if type(st) ~= "table" or st.d ~= day or type(st.seen) ~= "table" then st = { d = day, seen = {}, n = 0 }; ns.db.homeDay[who] = st end
  local now = {}
  for i, d in ipairs(todo) do
    now[d.key] = true
    local e = st.seen[d.key]
    if type(e) ~= "table" then st.n = (tonumber(st.n) or 0) + 1; e = { at = st.n }; st.seen[d.key] = e end
    e.t, e.i, e.done = d.title, d.icon, nil
    d.next = i == 1 or nil
  end
  local done = {}
  for k, e in pairs(st.seen) do
    if type(e) == "table" and not now[k] and ns.isStr(e.t) then
      e.done = tonumber(e.done) or time()
      done[#done + 1] = { key = k, title = e.t, icon = e.i, done = true, at = e.done, col = 2 }
    end
  end
  table.sort(done, function(a, b) if a.at ~= b.at then return a.at < b.at end return a.key < b.key end)
  return todo, done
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
  add("pvp", "Jouer en JcJ", try(function()
    local r = ns:PvPRank()
    if r > 0 then return ns.FrEn("Rang ", "Rank ") .. r end
    return "Pas encore de rang"
  end), "Rang, honneur, récompenses", "INV_BannerPVP_02")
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
local LOW_REAGENT = { [6265] = 3 } -- (en dessous : en orange ; 5 pour les autres)
local WEAPON = { ROGUE = { 20, "Poisons", "Ability_Poisons" }, SHAMAN = { 10, "Enchantement d'arme", "Spell_Nature_RockBiter" } }
local MAX_CLASS = 4
local function classCells()
  local out = {}
  local _, class = UnitClass("player")
  local lvl = UnitLevel("player") or 1
  local function add(max, title, value, icon, color, page)
    if #out >= max or not value then return end
    out[#out + 1] = { title = title, value = value, icon = type(icon) == "string" and not icon:find("\\") and ICON .. icon or icon, color = color,
      page = page and ns.PageOn(page) and page or nil }
  end
  local function try(fn) local ok, a, b = pcall(fn); if ok then return a, b end end
  if (class == "HUNTER" and lvl >= 10) or class == "WARLOCK" then
    local has = try(function() return UnitExists("pet") end) == true
    local name = has and try(function() return (UnitName("pet")) end)
    name = ns.isStr(name) and name ~= "" and name or nil
    local mood = class == "HUNTER" and has and ns._PetHappiness and MOODS[try(ns._PetHappiness) or 0]
    local label = class == "HUNTER" and "Ton familier" or "Ton démon"
    if not has then add(MAX_CLASS, label, "Pas avec toi", class == "HUNTER" and "Ability_Hunter_BeastCall" or "Spell_Shadow_SummonImp", nil, "pets")
    else add(MAX_CLASS, mood and name or label, mood and mood[1] or name, class == "HUNTER" and "Ability_Hunter_BeastCall" or "Spell_Shadow_SummonImp", mood and mood[2], "pets") end
  end
  if class == "HUNTER" and GetInventoryItemID and try(function() return GetInventoryItemID("player", 0) end) then
    local n = try(function() return GetInventoryItemCount("player", 0) end)
    if ns.isNum(n) then add(MAX_CLASS, "Munitions", tostring(n), try(function() return GetInventoryItemTexture("player", 0) end) or "INV_Ammo_Arrow_02", n < 200 and WARN or nil, "bags") end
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
    if r.n > 0 or (not some and r.i == 1 and lvl >= 20) then
      local name = try(function() return C_Item.GetItemNameByID(r.id) end)
      add(2, ns.isStr(name) and name or "Composants", tostring(r.n), try(function() return C_Item.GetItemIconByID(r.id) end) or "INV_Misc_Dust_01",
        r.n < (LOW_REAGENT[r.id] or 5) and WARN or nil, "bags")
    end
  end
  -- Prochaine quête de classe (page Quêtes de classe)
  if ns.ClassMilestone and ns.PageOn("cquests") then
    try(function()
      local _, _, race = UnitRace("player")
      for _, m in ipairs((ns.CLASS_QUESTS or {})[class] or {}) do
        local st = ns:ClassMilestone(m, { tonumber(race) or 1 })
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
-- Construction (une fois)
---------------------------------------------------------------------------
local function card(v, title)
  local c = CreateFrame("Frame", nil, v)
  c.box = box(c, "BACKGROUND", 8)
  if title then
    c.title = ns.UIText(c, "section"); c.title:SetPoint("TOPLEFT", PADC, -14); c.title:SetText(title)
    c.note = ns.UIText(c, "meta"); c.note:SetPoint("TOPRIGHT", -PADC, -15); c.note:SetJustifyH("RIGHT")
    c.empty = ns.UIText(c, "body"); c.empty:SetPoint("TOPLEFT", PADC, -44); c.empty:SetPoint("RIGHT", -PADC, 0); c.empty:Hide()
  end
  c.rows = {}
  return c
end

-- Le personnage de l'accueil (23/12/2026, « je n'aime pas l'aperçu écrasé de l'accueil ») : même cadre et même caméra que la
-- page Équipement. La caméra est reposée à l'image suivante : à la première ouverture, le jeu la réglait avant que le
-- cadre ait sa taille.
local FEET, FEET_IN = 0.76, 0.825 -- (page Équipement : les pieds à 76 % du cadre, à 82,5 % de la vue 3D)
local function pose(h, H)
  local m = h.model
  local w, mh = ns._ArmoryModelSize()
  -- Le décor remplit tout le cadre, plus haut que celui de la page Équipement : le personnage grandit d'autant, sans
  -- changer de proportions, et ses pieds restent au même endroit du sol (23/12/2026, « le personnage est trop haut »)
  local k = math.min(H / (mh + 128), (HERO_W + 2 * GAP) / w)
  w, mh = w * k, mh * k
  m:ClearAllPoints(); m:SetSize(w, mh)
  m:SetPoint("TOP", h, "TOP", 0, FEET_IN * mh - FEET * H)
  local function camera()
    pcall(m.SetUnit, m, "player")
    if m.RefreshCamera then pcall(m.RefreshCamera, m) end
    pcall(m.SetFacing, m, m.facing or 0)
  end
  local key = math.floor(w) .. "x" .. math.floor(mh)
  if ns._ModelSame(m, key) then return end
  camera()
  if m.posed ~= key then m.posed = key; C_Timer.After(0, function() if m:IsVisible() then camera() end end) end
end
local function build(v)
  -- Le héros : décor de sa race, personnage, nom en haut, progression en bas
  local h = card(v); v.hero = h
  h:SetPoint("TOPLEFT"); h:SetPoint("BOTTOM"); h:SetWidth(HERO_W)
  local H = math.max(300, BODY_H)
  h.bg = raceBackdrop(h, H)
  if h.bg.fit then pcall(h.bg.fit, HERO_W) end
  local lvl = (h.bg:GetFrameLevel() or 1)
  local m = CreateFrame("DressUpModel", nil, h); h.model = m
  ns.Fade3D(m)
  -- (taille et place : pose, plus bas)
  m:SetFrameLevel(lvl + 4)
  m.facing, m.posed = 0, false
  m:EnableMouse(true)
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
  local top = CreateFrame("Frame", nil, h); top:SetAllPoints(); top:SetFrameLevel(lvl + 6); h.top = top
  h.name = ns.UIText(top, "title"); h.name:SetPoint("TOPLEFT", PADC + 2, -16); h.name:SetPoint("RIGHT", -PADC, 0); h.name:SetWordWrap(false)
  h.sub = ns.UIText(top, "meta"); h.sub:SetPoint("TOPLEFT", h.name, "BOTTOMLEFT", 0, -4); h.sub:SetPoint("RIGHT", -PADC, 0); h.sub:SetWordWrap(false)
  -- La spé se change ici (elle n'est plus dans la barre du haut) : clic sur la ligne sous ton nom
  local sp = CreateFrame("Button", nil, top); h.spec = sp
  sp:SetPoint("TOPLEFT", h.sub, "TOPLEFT", -2, 3); sp:SetSize(200, 20)
  sp.arrow = ns.UIText(sp, "meta"); ns.Theme.font(sp.arrow, "regular", 7); sp.arrow:SetPoint("RIGHT", -2, 0); sp.arrow:SetText("▼")
  sp:SetScript("OnEnter", function(self) h.sub:SetTextColor(rgb(skin().text)); if hub.specButton then hub.specButton.Tip(self, ns:SpecState()) end end)
  sp:SetScript("OnLeave", function() h.sub:SetTextColor(rgb(ns._Tones().label)); GameTooltip:Hide() end)
  sp:SetScript("OnClick", function(self) ns:OpenSpecMenu(self) end)
  -- Bas du cadre : la part du meilleur équipement, sa jauge, les derniers jours, et le geste utile
  h.act = makeButton(top, "", HERO_W - 2 * PADC, 34, nil, "secondary"); h.act:SetPoint("BOTTOMLEFT", PADC, PADC)
  h.track = top:CreateTexture(nil, "ARTWORK", nil, 0); h.track:SetTexture(WHITE); h.track:SetHeight(4)
  h.track:SetPoint("BOTTOMLEFT", PADC, 64); h.track:SetPoint("BOTTOMRIGHT", -PADC, 64)
  h.fill = top:CreateTexture(nil, "ARTWORK", nil, 1); h.fill:SetTexture(WHITE); h.fill:SetHeight(4); h.fill:SetPoint("LEFT", h.track, "LEFT")
  h.pct = ns.UIText(top, "display"); h.pct:SetPoint("BOTTOMLEFT", h.track, "TOPLEFT", 0, 22)
  h.pctSub = ns.UIText(top, "meta"); h.pctSub:SetPoint("BOTTOMLEFT", h.track, "TOPLEFT", 0, 7); h.pctSub:SetWordWrap(false)
  -- Une barre par jour (14 au plus), le détail au survol
  h.days = {}
  for i = 1, 14 do
    local d = CreateFrame("Frame", nil, top); d:SetSize(8, 38); d:SetPoint("BOTTOMRIGHT", h.track, "TOPRIGHT", -(14 - i) * 9, 26) -- (à côté du pourcentage, au-dessus de la ligne de l'iLvl)
    d.bar = d:CreateTexture(nil, "ARTWORK"); d.bar:SetTexture(WHITE); d.bar:SetPoint("BOTTOMLEFT", 1, 0); d.bar:SetPoint("BOTTOMRIGHT", -1, 0)
    d:EnableMouse(true)
    d:SetScript("OnEnter", function(self)
      local e = self.e
      if not e then return end
      GameTooltip:SetOwner(self, "ANCHOR_TOP")
      local _, mo, day = tostring(e.d):match("^(%d+)-(%d+)-(%d+)$")
      GameTooltip:SetText(day and (day .. "/" .. mo) or tostring(e.d), 1, 0.82, 0)
      ns.TrAdd(GameTooltip, string.format("%d %% du meilleur équipement", e.pct or 0), 1, 1, 1)
      ns.TrAdd(GameTooltip, string.format("Niveau %s · iLvl %.1f", e.lvl or "?", e.ilvl or 0), 0.7, 0.72, 0.78)
      GameTooltip:Show()
    end)
    d:SetScript("OnLeave", function() GameTooltip:Hide() end)
    h.days[i] = d
  end

  v.ask = ns.UIText(v, "title"); v.ask:SetPoint("TOPLEFT", HERO_W + GAP + 2, -10); v.ask:SetText(ns.FrEn("Ta journée", "Your day"))
  -- Place de la recherche de la fenêtre, sur cette page (ns._PlaceSearch)
  v.find = CreateFrame("Frame", nil, v); v.find:SetSize(400, 36); v.find:SetPoint("TOPRIGHT", 0, -2)
  -- Le parcours : sa barre d'avancement sous le titre, puis les étapes (stepRow, plus bas)
  v.todo = card(v, ns.FrEn("Ton parcours du jour", "Your path for today"))
  local c = v.todo
  c.track = c:CreateTexture(nil, "ARTWORK", nil, 0); c.track:SetTexture(WHITE); c.track:SetHeight(4)
  c.track:SetPoint("TOPLEFT", PADC, -42); c.track:SetPoint("TOPRIGHT", -PADC, -42)
  c.fill = c:CreateTexture(nil, "ARTWORK", nil, 1); c.fill:SetTexture(WHITE); c.fill:SetHeight(4); c.fill:SetPoint("LEFT", c.track, "LEFT")
  c.empty:ClearAllPoints(); c.empty:SetPoint("TOPLEFT", PADC, -62); c.empty:SetPoint("RIGHT", -PADC, 0)
  c.idea = makeButton(c, "Une idée pour FORGEVER ?", 200, 26, function() ns:ShowIdea() end, "ghost")
  c.idea:SetPoint("BOTTOMLEFT", PADC - 8, 8)
  -- Tes plus gros gains : une rangée d'objets (gainTile, plus bas)
  v.gain = card(v, "Tes plus gros gains")
  -- Partout, ou dans la zone où tu es (seulement s'il y a quelque chose à y prendre)
  v.gain.where = {}
  for i, l in ipairs({ "Partout", "Ici" }) do
    local b = makeButton(v.gain, l, 70, 24, function() hub.homeHere = i == 2; ns:ShowHub("home") end, "seg")
    b:SetPoint("TOPRIGHT", -PADC - (2 - i) * 72 - 190, -10); v.gain.where[i] = b
  end
  v.gain.where[2].tip = "Ce que tu peux trouver dans la zone où tu es."
  v.gain.all = makeButton(v.gain, "Toutes les améliorations", 180, 26, function() ns:ShowHub("upgrades") end, "ghost")
  v.gain.all:SetPoint("TOPRIGHT", -PADC + 8, -9)
  v.gain.empty:ClearAllPoints(); v.gain.empty:SetPoint("TOPLEFT", PADC, -50); v.gain.empty:SetPoint("RIGHT", -PADC, 0)

  -- Pages épinglées : un raccourci chacune, sur une rangée
  v.want = {}
  for i = 1, MAX_CARDS do
    local b = CreateFrame("Button", nil, v); b:SetHeight(PIN_H)
    b.box = box(b, "BACKGROUND", 8)
    b.icon = b:CreateTexture(nil, "ARTWORK", nil, 1); b.icon:SetSize(24, 24); b.icon:SetPoint("LEFT", 8, 0); b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    b.title = ns.UIText(b, "body"); b.title:SetPoint("LEFT", b.icon, "RIGHT", 8, 0); b.title:SetPoint("RIGHT", -6, 0); b.title:SetWordWrap(false); b.title:SetJustifyH("LEFT")
    function b:Paint() self.box:SetColors(self.hover and skin().hover or ns._Tones().well, self.hover and accent() or skin().border) end
    b:SetScript("OnEnter", function(self)
      local d = rawget(self, "d")
      if type(d) ~= "table" then return end
      self.hover = true; self:Paint()
      GameTooltip:SetOwner(self, "ANCHOR_TOP")
      ns.TrAdd(GameTooltip, d.title, 1, 0.82, 0); ns.TrAdd(GameTooltip, d.value, 1, 1, 1); ns.TrAdd(GameTooltip, d.hint, 0.7, 0.72, 0.78)
      GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function(self) self.hover = false; self:Paint(); GameTooltip:Hide() end)
    b:SetScript("OnClick", function(self) GameTooltip:Hide(); local page = rawget(self, "page"); if ns.isStr(page) then ns:ShowHub(page) end end)
    v.want[i] = b
  end
  -- Ta classe : une rangée de petites cases sous les cartes
  v.class = {}
  for i = 1, MAX_CLASS do
    local b = CreateFrame("Button", nil, v); b:SetHeight(CLASS_H)
    b.box = box(b, "BACKGROUND", 8)
    b.icon = b:CreateTexture(nil, "ARTWORK", nil, 1); b.icon:SetSize(32, 32); b.icon:SetPoint("LEFT", 12, 0); b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    b.title = ns.UIText(b, "meta"); b.title:SetPoint("TOPLEFT", b.icon, "TOPRIGHT", 10, 0); b.title:SetPoint("RIGHT", -8, 0)
    b.value = ns.UIText(b, "body"); b.value:SetPoint("TOPLEFT", b.title, "BOTTOMLEFT", 0, -4); b.value:SetPoint("RIGHT", -8, 0)
    for _, t in ipairs({ b.title, b.value }) do t:SetJustifyH("LEFT"); t:SetWordWrap(false) end
    function b:Paint()
      local on = self.hover and self.d and self.d.page
      self.box:SetColors(on and skin().hover or ns._Tones().well, on and accent() or skin().border)
    end
    b:SetScript("OnEnter", function(self)
      self.hover = true; self:Paint()
      GameTooltip:SetOwner(self, "ANCHOR_TOP")
      ns.TrAdd(GameTooltip, self.d.title, 1, 0.82, 0); ns.TrAdd(GameTooltip, self.d.value, 1, 1, 1)
      GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function(self) self.hover = false; self:Paint(); GameTooltip:Hide() end)
    b:SetScript("OnClick", function(self) GameTooltip:Hide(); if self.d and self.d.page then ns:ShowHub(self.d.page) end end)
    v.class[i] = b
  end
end

-- Une étape du parcours : le fil et son repère à gauche, l'icône, le titre et le détail, la valeur à droite ; l'étape
-- suivante a son bouton « J'y vais ». Toute la ligne se clique.
local function stepRow(c)
  local r = CreateFrame("Button", nil, c)
  r.bg = r:CreateTexture(nil, "BACKGROUND"); r.bg:SetTexture(WHITE); r.bg:SetAllPoints(); r.bg:Hide()
  r.line = r:CreateTexture(nil, "ARTWORK", nil, 0); r.line:SetTexture(WHITE); r.line:SetWidth(2)
  r.line:SetPoint("TOP", r, "TOPLEFT", NODE_X, 0); r.line:SetPoint("BOTTOM", r, "BOTTOMLEFT", NODE_X, 0)
  r.node = r:CreateTexture(nil, "ARTWORK", nil, 2); r.node:SetTexture(WHITE); r.node:SetSize(12, 12); r.node:SetPoint("CENTER", r, "LEFT", NODE_X, 0)
  r.core = r:CreateTexture(nil, "ARTWORK", nil, 3); r.core:SetTexture(WHITE); r.core:SetSize(8, 8); r.core:SetPoint("CENTER", r.node)
  r.check = r:CreateTexture(nil, "ARTWORK", nil, 4); r.check:SetTexture(CHECK); r.check:SetSize(16, 16); r.check:SetPoint("CENTER", r.node)
  r.icon = r:CreateTexture(nil, "ARTWORK", nil, 1); r.icon:SetPoint("LEFT", NODE_X + 22, 0); r.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  r.go = makeButton(r, "", 96, 28, nil, "primary"); r.go:SetPoint("RIGHT", -8, 0)
  r.right = ns.UIText(r, "body"); r.right:SetJustifyH("RIGHT"); r.right:SetWordWrap(false)
  r.name = ns.UIText(r, "section"); r.name:SetJustifyH("LEFT"); r.name:SetWordWrap(false)
  r.sub = ns.UIText(r, "meta"); r.sub:SetJustifyH("LEFT"); r.sub:SetWordWrap(false)
  r:SetScript("OnEnter", function(self)
    local d = self.data
    if not d then return end
    if d.onClick then self.bg:SetVertexColor(rgb(skin().hover)); self.bg:Show() end
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    ns.TrAdd(GameTooltip, d.title, 1, 0.82, 0)
    if d.done then ns.TrAdd(GameTooltip, ns.FrEn("Fait aujourd'hui.", "Done today."), 0.36, 0.9, 0.48)
    else
      if (d.sub or "") ~= "" then ns.TrAdd(GameTooltip, d.sub, 1, 1, 1) end
      if d.onClick then ns.TrAdd(GameTooltip, ns.FrEn("Clic : y aller", "Click: go there"), 0.7, 0.72, 0.78) end
    end
    GameTooltip:Show()
  end)
  r:SetScript("OnLeave", function(self) self.bg:Hide(); GameTooltip:Hide() end)
  r:SetScript("OnClick", function(self) GameTooltip:Hide(); local d = self.data; if d and d.onClick then d.onClick() end end)
  return r
end
local function paintStep(r, d, first, last)
  local s, a, t = skin(), accent(), ns._Tones()
  r.data = d
  r.bg:Hide()
  r.line:ClearAllPoints()
  r.line:SetPoint("TOP", r, first and "LEFT" or "TOPLEFT", NODE_X, 0); r.line:SetPoint("BOTTOM", r, last and "LEFT" or "BOTTOMLEFT", NODE_X, 0)
  r.line:SetShown(not (first and last))
  r.line:SetVertexColor(rgb(d.done and GOOD or s.border, d.done and 0.55 or 1))
  r.check:SetShown(d.done and true or false)
  r.node:SetShown(not d.done); r.core:SetShown(not d.done)
  r.node:SetVertexColor(rgb(d.next and a or s.border)); r.core:SetVertexColor(rgb(d.next and a or t.well))
  local size = d.done and 18 or 30
  r.icon:SetSize(size, size); r.icon:SetTexture(d.icon); r.icon:SetDesaturated(d.done and true or false); r.icon:SetAlpha(d.done and 0.55 or 1)
  r.name:ClearAllPoints(); r.sub:ClearAllPoints(); r.right:ClearAllPoints()
  local left = NODE_X + 22 + size + 10
  if d.done then
    r.name:SetPoint("LEFT", left, 0); r.name:SetPoint("RIGHT", -80, 0)
    r.sub:Hide(); r.go:Hide()
    r.right:SetPoint("RIGHT", -12, 0); r.right:SetText(ns.FrEn("fait", "done")); r.right:SetTextColor(rgb(GOOD)); r.right:Show()
    r.name:SetTextColor(rgb(t.label))
  else
    local go = d.next and d.onClick and true or false
    r.go:SetShown(go)
    if go then r.go:SetLabel(ns.FrEn("J'y vais", "Go")); r.go:SetScript("OnClick", function() GameTooltip:Hide(); d.onClick() end); r.go:Restyle() end
    -- (« Voir » n'apprend rien : la ligne se clique ; une vraie valeur — un pourcentage, un délai — reste affichée)
    local value = d.right ~= "Voir" and d.right or nil
    r.right:SetShown(value ~= nil); r.right:SetText(value or "")
    if value then
      r.right:SetPoint("RIGHT", go and -114 or -12, 0); r.right:SetText(value)
      r.right:SetTextColor(rgb(d.rightColor == "accent" and a or type(d.rightColor) == "table" and d.rightColor or s.text))
    end
    local pad = (go and 114 or 12) + (value and 96 or 0)
    r.name:SetPoint("TOPLEFT", left, -7); r.name:SetPoint("RIGHT", -pad, 0)
    r.sub:SetPoint("TOPLEFT", r.name, "BOTTOMLEFT", 0, -3); r.sub:SetPoint("RIGHT", -pad, 0)
    r.sub:SetText(d.sub or ""); r.sub:SetTextColor(rgb(t.label)); r.sub:Show()
    r.name:SetTextColor(rgb(s.text))
  end
  r.name:SetText(d.title or "")
  r:Show()
end
-- Les étapes dans la carte : celles à faire d'abord servies (elles comptent le plus), les faites au-dessus dans la place
-- qui reste, les plus récentes ; rend ce qui est montré
local function fillJourney(c, todo, done, h)
  local room = h - STEP_TOP - 40
  local np = math.max(0, math.min(#todo, math.floor(room / STEP_H)))
  local nd = math.max(0, math.min(#done, math.floor((room - np * STEP_H) / DONE_H)))
  local list = {}
  for i = #done - nd + 1, #done do list[#list + 1] = done[i] end
  for i = 1, np do list[#list + 1] = todo[i] end
  local y = STEP_TOP
  for i = 1, math.max(#list, #c.rows) do
    local r, d = c.rows[i], list[i]
    if d then
      if not r then r = stepRow(c); c.rows[i] = r end
      local rh = d.done and DONE_H or STEP_H
      r:ClearAllPoints(); r:SetPoint("TOPLEFT", 6, -y); r:SetPoint("RIGHT", -6, 0); r:SetHeight(rh)
      r.at = i
      paintStep(r, d, i == 1, i == #list)
      y = y + rh
    elseif r then r.data = nil; r:Hide() end
  end
  return np, nd
end

-- Un gain : l'icône de l'objet dans la couleur de sa qualité, ce qu'il t'apporte dessous ; l'infobulle du jeu au survol
local function tileIcon(b)
  local id = b.data and b.data.id
  local okI, icon = pcall(function() return C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(id) end)
  b.icon:SetTexture(okI and icon or (ICON .. "INV_Misc_QuestionMark"))
  local okQ, q = pcall(function() return C_Item and C_Item.GetItemQualityByID and C_Item.GetItemQualityByID(id) end)
  local col = okQ and ns.isNum(q) and type(ITEM_QUALITY_COLORS) == "table" and ITEM_QUALITY_COLORS[q] or nil
  if type(col) == "table" and ns.isNum(col.r) then b.edge:SetVertexColor(col.r, col.g, col.b) else b.edge:SetVertexColor(rgb(skin().border)) end
end
local function gainTile(c)
  local b = CreateFrame("Button", nil, c); b:SetSize(TILE_W, TILE + 20)
  b.edge = b:CreateTexture(nil, "ARTWORK", nil, 0); b.edge:SetTexture(WHITE); b.edge:SetSize(TILE + 2, TILE + 2); b.edge:SetPoint("TOP", 0, 0)
  b.icon = b:CreateTexture(nil, "ARTWORK", nil, 1); b.icon:SetSize(TILE, TILE); b.icon:SetPoint("CENTER", b.edge); b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  b.glow = b:CreateTexture(nil, "ARTWORK", nil, 2); b.glow:SetTexture(WHITE); b.glow:SetAllPoints(b.icon); b.glow:SetVertexColor(1, 1, 1, 0.14); b.glow:Hide()
  b.right = ns.UIText(b, "body"); b.right:SetPoint("TOP", b.edge, "BOTTOM", 0, -4)
  b.name = ns.UIText(b, "meta"); b.name:Hide() -- (le nom : dans l'infobulle)
  b:SetScript("OnEnter", function(self)
    local d = self.data
    if not d then return end
    self.glow:Show()
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    if not pcall(GameTooltip.SetHyperlink, GameTooltip, "item:" .. d.id) then GameTooltip:SetText(itemName(d.id) or "") end
    if (d.sub or "") ~= "" then ns.TrAdd(GameTooltip, d.sub, 0.7, 0.72, 0.78) end
    ns.TrAdd(GameTooltip, ns.FrEn("Clic : où l'obtenir", "Click: where to get it"), 0.7, 0.72, 0.78)
    GameTooltip:Show()
  end)
  b:SetScript("OnLeave", function(self) self.glow:Hide(); GameTooltip:Hide() end)
  b:SetScript("OnClick", function(self) GameTooltip:Hide(); if self.data and self.data.onClick then self.data.onClick() end end)
  return b
end
local function fillGains(c, list, w)
  local n = math.max(0, math.min(#list, math.floor((w - 2 * PADC + TILE_GAP) / (TILE_W + TILE_GAP))))
  for i = 1, math.max(n, #c.rows) do
    local b = c.rows[i]
    if i <= n then
      if not b then b = gainTile(c); c.rows[i] = b; b:SetPoint("TOPLEFT", PADC + (i - 1) * (TILE_W + TILE_GAP), -44) end
      b.data = list[i]
      b.name:SetText(itemName(list[i].id) or "")
      b.right:SetText(list[i].right or ""); b.right:SetTextColor(rgb(GOOD))
      tileIcon(b)
      b:Show()
    elseif b then b.data = nil; b:Hide() end
  end
  return n
end

-- Noms d'objets arrivés du serveur : les lignes affichées reprennent les leurs (ns:RefreshHubItems)
function ns._HomeRefill()
  local v = hub.homeView
  if not (v and v:IsShown()) then return end
  for _, b in ipairs(v.gain.rows) do if b:IsShown() and b.data then b.name:SetText(itemName(b.data.id) or ""); tileIcon(b) end end
end

---------------------------------------------------------------------------
-- La page
---------------------------------------------------------------------------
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
  local s, a, t = skin(), accent(), ns._Tones()
  local H = v:GetHeight()
  if not (ns.isNum(H) and H > 300) then H = BODY_H end
  if v.hero.bg.setH then v.hero.bg.setH(math.max(300, H)) end
  ns._PlaceSearch(v.find)

  -- Le héros
  local h, p, st = v.hero, ns:Progress(), ns:SpecState()
  h.box:SetColors(t.well, s.border)
  ns.SetShownText(h.name, ns:PlayerFullName() or ""); h.name:SetTextColor(rgb(s.text))
  local _, class = UnitClass("player")
  h.sub:SetText(string.format("%s %s, niveau %d", className(class), st.short, UnitLevel("player") or 0)); h.sub:SetTextColor(rgb(t.label))
  local sw = h.sub.GetUnboundedStringWidth and h.sub:GetUnboundedStringWidth()
  h.spec:SetWidth(math.min((ns.isNum(sw) and sw or 200) + 18, HERO_W - 2 * PADC)); h.spec.arrow:SetTextColor(rgb(t.label))
  -- (rien de porté et rien de connu à ce niveau : pas de part à donner, « 100 % » était faux)
  local known = (p.best or 0) > 0
  h.pct:SetText(known and string.format("%.0f %%", p.pct or 0) or "—"); h.pct:SetTextColor(rgb(s.text))
  local mode = ns:BisMode()
  -- (avant le niveau 60, le calcul compare aux objets portables à ton niveau, pas à l'équipement d'avant raid)
  h.pctSub:SetText(string.format((UnitLevel("player") or 60) < 60 and ns.FrEn("du meilleur équipement à ton niveau, iLvl %.1f", "of the best gear at your level, iLvl %.1f")
    or mode == "pvp" and "du meilleur équipement JcJ, iLvl %.1f" or mode == "raid" and "du meilleur équipement de raid, iLvl %.1f"
    or "du meilleur équipement avant raid, iLvl %.1f", p.ilvl or 0)); h.pctSub:SetTextColor(rgb(t.label))
  h.track:SetVertexColor(1, 1, 1, 0.14)
  h.fill:SetVertexColor(rgb(a)); ns.Motion.Width(h.fill, math.max(2, math.min(1, (known and p.pct or 0) / 100) * (HERO_W - 2 * PADC)))
  local hist = ns.db.history and ns.db.history[ns.charKey] or {}
  local n = math.min(#h.days, #hist)
  for i, d in ipairs(h.days) do
    local e = n >= 2 and hist[#hist - (#h.days - i)] or nil
    d.e = e
    d:SetShown(e ~= nil)
    if e then d.bar:SetHeight(math.max(2, 36 * math.min(1, (e.pct or 0) / 100))); d.bar:SetVertexColor(rgb(i == #h.days and a or t.label, i == #h.days and 1 or 0.45)) end
  end
  local bags = ns:ComputeBestSet()
  if #bags.changes > 0 then
    h.act.style = "primary"
    h.act:SetLabel(#bags.changes > 1 and (#bags.changes .. " pièces de tes sacs à équiper") or "1 pièce de tes sacs à équiper")
    h.act.tip = "Équipe les pièces de tes sacs qui t'améliorent."
    h.act:SetScript("OnClick", function() ns:EquipBest() end)
  else
    h.act.style, h.act.tip = "secondary", false
    h.act:SetLabel("Voir mon équipement")
    h.act:SetScript("OnClick", function() ns:ShowHub("gear") end)
  end
  h.act:SetShown(#bags.changes > 0 or ns.PageOn("gear"))
  h.act:Restyle()
  pose(h, math.max(300, H))

  -- À droite : les pages épinglées s'il y en a, le parcours du jour, ta classe, puis les gains en bas
  local x, right = HERO_W + GAP, BODY_W - HERO_W - GAP
  v.ask:SetTextColor(rgb(s.text))
  local y = HEAD_H
  local pins = pinCards()
  local pw = #pins > 0 and math.min(230, (right - (#pins - 1) * GAP) / #pins) or 0
  for i, b in ipairs(v.want) do
    local d = pins[i]
    b:SetShown(d ~= nil)
    if d then
      b.d, b.page, b.hover = d, d.page, false
      b:ClearAllPoints(); b:SetPoint("TOPLEFT", x + (i - 1) * (pw + GAP), -y); b:SetWidth(pw)
      b.icon:SetTexture(d.icon)
      b.title:SetText(d.title); b.title:SetTextColor(rgb(s.text))
      b:Paint()
    end
  end
  if #pins > 0 then y = y + PIN_H + GAP end
  local up = ns.PageOn("upgrades")
  local low = up and GAIN_H + GAP or 0
  -- Ta classe (pas dans une fenêtre trop basse : le parcours passe d'abord)
  local cls = ns:ConfortOn("homeClass") and H - y - low - CLASS_H - GAP >= 240 and classCells() or {}
  if #cls > 0 then low = low + CLASS_H + GAP end
  local hJ = math.max(120, H - y - low)
  local todo, done = journey()
  local c = v.todo
  c:ClearAllPoints(); c:SetPoint("TOPLEFT", x, -y); c:SetSize(right, hJ)
  c.box:SetColors(t.well, s.border); c.title:SetTextColor(rgb(s.text))
  local total = #todo + #done
  c.note:SetText(total == 0 and "" or #todo == 0 and ns.FrEn("Journée bouclée", "Day complete")
    or string.format(ns.FrEn(#done > 1 and "%d sur %d faites" or "%d sur %d faite", "%d of %d done"), #done, total))
  c.note:SetTextColor(rgb(#todo == 0 and total > 0 and GOOD or t.label))
  c.track:SetShown(total > 0); c.fill:SetShown(total > 0)
  c.track:SetVertexColor(1, 1, 1, 0.14); c.fill:SetVertexColor(rgb(#todo == 0 and GOOD or a))
  ns.Motion.Width(c.fill, math.max(2, (total > 0 and #done / total or 0) * (right - 2 * PADC)))
  fillJourney(c, todo, done, hJ); c.idea:Restyle()
  c.empty:SetShown(total == 0); c.empty:SetText("Rien d'urgent : ton équipement, tes sacs et tes sorts sont à jour."); c.empty:SetTextColor(rgb(t.label))
  y = y + hJ + GAP

  local cw = #cls > 0 and (right - (#cls - 1) * GAP) / #cls or 0
  for i, b in ipairs(v.class) do
    local d = cls[i]
    b:SetShown(d ~= nil)
    if d then
      b.d, b.hover = d, false
      b:ClearAllPoints(); b:SetPoint("TOPLEFT", x + (i - 1) * (cw + GAP), -y); b:SetWidth(cw)
      b.icon:SetTexture(d.icon)
      b.title:SetText(d.title); b.title:SetTextColor(rgb(t.label))
      b.value:SetText(d.value); b.value:SetTextColor(rgb(d.color or s.text))
      b:Paint()
    end
  end
  if #cls > 0 then y = y + CLASS_H + GAP end

  -- Tes plus gros gains : une rangée d'objets
  local here = up and gainRows(true) or {}
  local useHere = hub.homeHere and #here > 0
  local gains = useHere and here or up and gainRows(false) or {}
  c = v.gain; c:SetShown(up)
  c:ClearAllPoints(); c:SetPoint("TOPLEFT", x, -y); c:SetSize(right, GAIN_H)
  c.box:SetColors(t.well, s.border); c.title:SetTextColor(rgb(s.text)); c.note:SetText("")
  for i, b in ipairs(c.where) do b:SetShown(#here > 0); b:SetActive((i == 2) == (useHere and true or false)) end
  fillGains(c, gains, right)
  -- (« Bravo » seulement au niveau 60 et sans emplacement vide : sinon l'addon n'a simplement rien à proposer)
  local bare, worn = (UnitLevel("player") or 60) < 60, ns:Equipped().links or {}
  for slot = 1, 16 do if slot ~= 4 and not worn[slot] then bare = true end end
  c.empty:SetShown(#gains == 0); c.empty:SetText(bare and ns.FrEn("Rien de mieux connu à ton niveau pour l'instant.", "Nothing better known at your level for now.")
    or "Tu portes déjà le meilleur équipement disponible en jeu. Bravo !"); c.empty:SetTextColor(rgb(t.label))
  c.all:SetShown(#gains > 0); c.all:Restyle()
end
end)
