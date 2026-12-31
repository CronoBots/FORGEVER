-- FORGEVER — Mon personnage : page « Ensembles » (Équipement › Ensembles). Tous les ensembles d'objets du jeu
-- (EnsemblesData.lua), les pièces que tu as déjà (portées, dans tes sacs ou ta banque, sur tes autres personnages) et
-- les bonus que tu portes. Noms et texte des bonus : ceux du jeu (infobulle d'une pièce, au survol de l'icône).
local _, ns = ...
-- Partie « Mon personnage » : exécutée au démarrage seulement si le choix d'utilisation la comprend (Modules.lua)
ns.DeferModule("perso", function()
if not ns.HubEnv then return end
if setfenv then setfenv(1, ns.HubEnv) end

local GROUPS = { { "raid", "Raid" }, { "dungeon", "Donjon" }, { "pvp", "JcJ" }, { "crafted", "Artisanat" }, { "world", "Monde" } }
local ARMOR = { "Tissu", "Cuir", "Mailles", "Plaques" }
local CLASS_ORDER = { "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID" }

-- Nom d'un ensemble : celui du jeu (numéro de l'ensemble que porte sa première pièce), sinon le nôtre
local names = {}
function ns.SetCatalogName(s)
  if names[s.id] then return names[s.id] end
  local n = s.name and ns.Tr(s.name)
  local C = C_Item
  if not n and C and C.GetItemSetInfo then
    local ids = { s.id }
    local d = s.i[1] and ns.DBItem and ns.DBItem(s.i[1])
    if d and d.set then table.insert(ids, 1, d.set) end
    for _, id in ipairs(ids) do
      local ok, v = pcall(C.GetItemSetInfo, id)
      if ok and type(v) == "string" and v ~= "" then n = v; break end
    end
  end
  if not n then return ns.FrEn("Ensemble n° ", "Set #") .. s.id end -- (pas gardé : le jeu peut répondre plus tard)
  if s.var then n = n .. " (" .. ns.Tr(s.var) .. ")" end
  names[s.id] = n
  return n
end

-- Où est chaque pièce : « worn » (portée), « bags » (sacs ou banque), « alt » (un autre de tes personnages) ou nil.
-- Gardé jusqu'au prochain changement (sacs, équipement : ns.gen)
local piecesCache, piecesGen = {}, nil
function ns:SetPieces(s)
  if piecesGen ~= self.gen then piecesCache, piecesGen = {}, self.gen end
  local c = piecesCache[s.id]
  if c then return c[1], c[2], c[3], c[4] end
  local worn = {}
  for _, l in pairs(self:Equipped().links or {}) do local id = ns.GetItemID(l); if id then worn[id] = true end end
  local out, have, on = {}, 0, 0
  for _, id in ipairs(s.i) do
    local st
    if worn[id] then st = "worn"
    else
      local mine, others = 0, 0
      if self.OwnedEverywhere then mine, others = self:OwnedEverywhere(id)
      elseif self.OwnedCount then mine = self:OwnedCount(id) end
      st = mine > 0 and "bags" or (others > 0 and "alt" or nil)
    end
    if st then have = have + 1 end
    if st == "worn" then on = on + 1 end
    out[#out + 1] = { id = id, st = st }
  end
  -- Bonus allumés : paliers atteints par les pièces portées (une arme du rang 14 n'a pas de bonus)
  local lit = 0
  for _, n in ipairs(s.bt or {}) do if on >= n then lit = lit + 1 end end
  piecesCache[s.id] = { out, have, on, lit }
  return out, have, on, lit
end

-- Ensembles à montrer : ta classe (ou une autre, ou toutes), ton camp, ce qui est dans Forever (ou aussi ce qui arrive)
function ns:SetCatalog(class, group, soon)
  local fac = UnitFactionGroup and UnitFactionGroup("player")
  fac = fac == "Alliance" and "A" or (fac == "Horde" and "H" or nil)
  local out = {}
  for _, s in ipairs(ns.SET_CATALOG or {}) do
    local ok = (not group or s.g == group) and (soon or s.st ~= 0) and (not s.side or not fac or s.side == fac)
    if ok and class then ok = not s.cls or s.cls == "" or (("," .. s.cls .. ","):find("," .. class .. ",", 1, true) ~= nil) end
    if ok then out[#out + 1] = s end
  end
  return out
end

-- Paliers (comme les onglets d'une armurerie) : T0 et T0.5 des donjons, T1 à T3 des raids, armures JcJ par rang
local TIERS = {
  { "t0", "T0 · Donjon 1", "Ensemble de donjon 1" }, { "t05", "T0.5 · Donjon 2", "Ensemble de donjon 2" },
  { "t1f", "T1 de Forever", "Palier 1 de Forever" }, { "t1", "T1 · Cœur du Magma", "Palier 1 · Cœur du Magma" },
  { "t2", "T2 · Repaire de l'Aile noire", "Palier 2 · Repaire de l'Aile noire" }, { "t3", "T3 · Naxxramas", "Palier 3 · Naxxramas" },
  { "pvpr", "JcJ rare (sans rang)", "Rangs 7 à 10 (rare)", en = "Rare PvP (no rank)" }, { "pvpe", "JcJ épique (rangs 9 à 13)", "Rangs 12 et 13 (épique)", en = "Epic PvP (ranks 9 to 13)" },
  { "pvp14", "Armes du rang 14", "Armes du rang 14" },
}
-- Les rangs d'EnsemblesData.lua sont ceux de Classic : sur Forever, le bleu « Premier » se prend sans rang et l'épique du
-- rang 9 (bottes) au rang 13 (ns:PvPRankRequired). Le texte du catalogue reste la clé, ici on montre le vrai (25/12/2026).
local function subText(sub)
  if sub == "Rangs 7 à 10 (rare)" then return ns.FrEn("Sans rang (rare)", "No rank needed (rare)") end
  if sub == "Rangs 12 et 13 (épique)" then return ns.FrEn("Rangs 9 à 13 (épique)", "Ranks 9 to 13 (epic)") end
  return ns.Tr(sub or "")
end
local function tierText(t) return t.en and ns.FrEn(t[2], t.en) or ns.Tr(t[2]) end
local TIER_SUB = {}
for _, t in ipairs(TIERS) do TIER_SUB[t[1]] = t[3] end

-- Où aller chercher une pièce : la page du donjon ou du raid, sur le boss qui la donne (pièce de palier : le boss qui donne
-- son jeton), ou sur sa quête ; artisanat : la page des métiers. nil : rien à montrer (marchand, JcJ, monde)
-- Au moins une pièce dont on sait d'où elle vient (la page Transmo la montre : la ligne ne dit pas le contraire)
function ns._SetSourceKnown(s)
  for _, id in ipairs(s.i) do local d = ns.LookItem(id); if d and ns.isStr(d.src) and d.src ~= "" then return true end end
  return false
end
function ns.SetPieceAction(id)
  local d = ns.DBItem and ns.DBItem(id)
  local src = d and d.src
  local token = ns.TOKEN_ITEMS and ns.TOKEN_ITEMS[id]
  local td = token and ns.DBItem and ns.DBItem(token)
  if td and type(td.src) == "string" and td.src:sub(1, 2) == "d:" then src = td.src end
  local t, a, b = ns.ParseSource(src)
  local zid = tonumber(a)
  local known = zid and ns.INSTANCES and (ns.INSTANCES[zid] or (ns.INSTANCE_INFO and ns.INSTANCE_INFO[zid]))
  if (t == "d" or t == "q") and known and ns._OpenInstance then
    local wz = ns.WingOf and ns.WingOf(zid, t, b) or zid
    local what = tonumber(b)
    if what == 0 then what = nil end -- (monstres du donjon, pas un boss : la page du donjon seulement)
    return function() ns._OpenInstance(wz, t == "d" and "boss" or "quests", what) end, t == "d" and "boss" or "quest"
  end
  -- Pièce fabriquée : sa recette (23/12/2026 : des épaulières en travail du cuir ouvraient le dépeçage, dernier métier regardé)
  local spell = t == "c" and tonumber(b)
  if spell and ns._ShowRecipe and ns.RecipeBySpell and ns:RecipeBySpell(spell) then return function() ns:_ShowRecipe(spell) end, "recipe" end
  if t == "c" then return function() resetScroll(); ns:ShowHub("profs") end, "craft" end
  return nil
end
local GO_TIP = { boss = "Clic : la page du donjon, sur le boss qui la donne", quest = "Clic : la page du donjon, sur sa quête", craft = "Clic : la page des métiers", recipe = "Clic : voir la recette" }

local STATE = { worn = { "portée", "4dff66" }, bags = { "dans tes sacs", "ffd100" }, alt = { "sur un autre perso", "66b3ff" } }
local function stateText(st) local x = STATE[st]; return x and ("|cff" .. x[2] .. ns.Tr(x[1]) .. "|r") or "|cff9a9a9a" .. ns.Tr("à obtenir") .. "|r" end

-- Choix de la page (gardés le temps de la session) : classe (false : toutes), origine, à venir, commencés, ensemble ouvert
local S = {}
ns._SetsView = S -- (tests)
HX.FILTERS.sets = { t = S, def = { class = function() return (select(2, UnitClass("player"))) end, group = false, tier = false, started = false } }
-- Menu de gauche, sous « Ensembles » : une origine par ligne (un nouveau clic les montre toutes)
local GROUP_NAV = { raid = { "De raid", "INV_Misc_Head_Dragon_01" }, dungeon = { "De donjon", "INV_Misc_Key_10" }, pvp = { "JcJ", "INV_BannerPVP_02" },
  crafted = { "Fabriqués", "Trade_BlackSmithing" }, world = { "Du monde", "INV_Misc_Map_01" } }
-- Clic sur « Ensembles » : toutes les origines
function ns._SetsHome() S.group, S.tier, S.open = nil, nil, nil; resetScroll(); ns:ShowHub("sets") end
function ns._SetGroups()
  local out = {}
  for _, g in ipairs(GROUPS) do
    local n = GROUP_NAV[g[1]]
    out[#out + 1] = { key = g[1], solo = true, name = n[1], icon = "Interface\\Icons\\" .. n[2], on = hub.page == "sets" and S.group == g[1],
      click = function() S.group, S.tier, S.open = (hub.page ~= "sets" or S.group ~= g[1]) and g[1] or nil, nil, nil; resetScroll(); ns:ShowHub("sets") end }
  end
  return out
end
PAGE_FUNCS.sets = function()
  clearToolbar()
  local _, mine = UnitClass("player")
  if S.class == nil then S.class = mine end
  hub.pageTitle:SetText("Ensembles")
  hub.pageSub:SetText("Clique sur un ensemble pour ses pièces et où les trouver ; survole l'icône pour ses bonus.")
  local classes = { { false, ns.FrEn("Toutes", "All") } }
  for _, c in ipairs(CLASS_ORDER) do classes[#classes + 1] = { c, className(c) .. (c == mine and ns.FrEn(" (ta classe)", " (your class)") or "") } end
  ns._ToolChoice(1, "Classe", classes, S.class, function(v) S.class = v; S.open = nil; resetScroll(); ns:ShowHub("sets") end)
  -- Origine et palier dans la même liste (quatre boutons au plus sur la ligne du titre) : un palier remplace l'origine
  local groups = { { false, ns.FrEn("Tous", "All") } }
  for _, g in ipairs(GROUPS) do groups[#groups + 1] = { g[1], g[2] } end
  for _, t in ipairs(TIERS) do groups[#groups + 1] = { "tier:" .. t[1], ns.FrEn("Palier · ", "Tier · ") .. tierText(t),
    (tierText(t):match("^(.-)%s*[·(]") or tierText(t)) } end -- (sur le bouton : le début, « T1 », « JcJ rare »)
  ns._ToolChoice(2, "Origine", groups, S.tier and ("tier:" .. S.tier) or S.group or false, function(v)
    local t = type(v) == "string" and v:match("^tier:(.+)$")
    S.tier, S.group = t or nil, (not t) and v or nil
    resetScroll(); ns:ShowHub("sets")
  end).tip = "Où on les trouve, ou un palier : donjons (T0, T0.5), raids (T1 à T3), JcJ"
  ns._ToolCheck(3, "Avec ceux à venir", S.soon, function() S.soon = not S.soon; resetScroll(); ns:ShowHub("sets") end)
    .tip = "Ensembles qui ne sont pas encore dans Forever"
  ns._ToolCheck(4, "Commencés", S.started, function() S.started = not S.started; resetScroll(); ns:ShowHub("sets") end)
    .tip = "Seulement les ensembles dont tu as au moins une pièce"
  local tierSub = S.tier and TIER_SUB[S.tier]
  local q = hub.query and ns.Fold(hub.query) or ""
  local list = {}
  local sum = { full = 0, on = 0, lit = 0, n = 0, rows = {}, near = {} } -- (la fiche en tête ; near : pas commencés, à ton niveau)
  local function kept(s, have, name)
    return (not S.group or S.group == s.g) and (not tierSub or s.sub == tierSub) and (not S.started or have > 0)
      and (q == "" or ns.Fold(name):find(q, 1, true) or ns.Fold(subText(s.sub)):find(q, 1, true))
  end
  -- Une origine de trois ensembles au plus : leurs pièces se voient sans clic (la page restait presque vide)
  local few = S.group and 0 or 99
  if S.group then for _, s in ipairs(ns:SetCatalog(S.class or nil, S.group, S.soon)) do local _, have = ns:SetPieces(s); if kept(s, have, ns.SetCatalogName(s)) then few = few + 1 end end end
  few = few <= 3
  S.shut = S.shut or {}
  for _, g in ipairs(GROUPS) do
    local rows, nsets = {}, 0
    -- Les tiens d'abord (le plus avancé en tête), puis ceux de ton niveau, du plus haut au plus bas ; trop hauts : à la fin
    local cat, at = ns:SetCatalog(S.class or nil, g[1], S.soon), {}
    local lvl = UnitLevel("player") or 60
    for i, s in ipairs(cat) do
      local _, have = ns:SetPieces(s)
      local d = s.i[1] and ns.DBItem and ns.DBItem(s.i[1])
      local need = d and ns.LevelToGet(d) or 60
      at[s] = (have > 0 and -1000 - have / #s.i * 100 or need <= lvl and 100 - need or 200 + need) + i / 1000
      -- (pas un ensemble dont la première pièce demande un rang JcJ que tu n'as pas)
      if have == 0 and need <= lvl and s.st ~= 0 and not (d and ns:PvPRankRequired(d) > ns:PvPRank()) and (S.group == g[1] or ns._SetSourceKnown(s)) then sum.near[#sum.near + 1] = { s = s, d = d, need = need, i = i } end
    end
    table.sort(cat, function(x, y) return at[x] < at[y] end)
    for _, s in ipairs(cat) do
      if (not S.group or S.group == g[1]) and (not tierSub or s.sub == tierSub) then
        local name = ns.SetCatalogName(s)
        local pieces, have, on, lit = ns:SetPieces(s)
        if (not S.started or have > 0) and (q == "" or ns.Fold(name):find(q, 1, true) or ns.Fold(subText(s.sub)):find(q, 1, true)) then
          local d = s.i[1] and ns.DBItem and ns.DBItem(s.i[1])
          local open = S.open == s.id or (few and not S.shut[s.id])
          nsets = nsets + 1
          sum.n, sum.lit = sum.n + 1, sum.lit + (lit or 0)
          sum.nPieces, sum.nBonus = (sum.nPieces or 0) + #s.i, (sum.nBonus or 0) + (s.bt and #s.bt or 0)
          if have > 0 and have == #s.i then sum.full = sum.full + 1
          elseif have > 0 then
            sum.on = sum.on + 1
            sum.rows[#sum.rows + 1] = { _k = have / #s.i, _id = s.id, icon = d and itemIcon(s.i[1]) or nil, title = name, sub = ns.FrEn("il manque ", "missing ") .. ns.N(#s.i - have, ns.FrEn("pièce", "piece"), ns.FrEn("pièces", "pieces")),
              right = have .. " / " .. #s.i, tip = "Clic : les pièces qui manquent et où les trouver", go = function() S.open = s.id; S.started = true; resetScroll(); ns:ShowHub("sets") end }
          end
          local bits = {}
          if s.sub then bits[#bits + 1] = subText(s.sub) end
          if s.arm then bits[#bits + 1] = ns.Tr(ARMOR[s.arm]) end
          if s.cls and s.cls ~= "" and not S.class then
            local cn = {}
            for c in s.cls:gmatch("[^,]+") do cn[#cn + 1] = className(c) end
            bits[#bits + 1] = table.concat(cn, ", ")
          end
          -- (niveau de sa première pièce, celui du tri : seulement s'il est au-dessus du tien)
          local from = d and ns.LevelToGet(d) or 0
          if from > lvl then bits[#bits + 1] = ns.FrEn("dès le niveau ", "from level ") .. from end
          if s.st == 0 then bits[#bits + 1] = "|cffff9933" .. ns.Tr("pas encore dans Forever") .. "|r"
          elseif s.st == 2 and not ns._SetSourceKnown(s) then bits[#bits + 1] = "|cffaaaaaa" .. ns.Tr("source pas encore connue") .. "|r" end
          rows[#rows + 1] = { key = "set:" .. s.id, title = (open and "▼ " or "► ") .. name, quality = d and d.q or 4,
            link = s.i[1] and ("item:" .. s.i[1]) or nil, sub = table.concat(bits, " · "),
            right = have .. " / " .. #s.i, rightColor = have == #s.i and { 0.3, 1, 0.4 } or (have > 0 and { 1, 0.82, 0.2 } or { 0.62, 0.62, 0.62 }),
            right2 = (s.bt and #s.bt > 0) and (lit > 0 and string.format(ns.FrEn("%d bonus sur %d portés", "%d of %d bonuses worn"), lit, #s.bt)
              -- (les pièces sont à toi mais pas sur toi : « prochain bonus à 2 pièces » sous un 2 / 2 ne voulait rien dire)
              or have >= s.bt[1] and string.format(ns.FrEn("porte %d pièces pour le bonus", "wear %d pieces for the bonus"), s.bt[1])
              or have > 0 and string.format(ns.FrEn("prochain bonus à %d pièces", "next bonus at %d pieces"), s.bt[1])
              or string.format(ns.FrEn("bonus à %s pièces", "bonuses at %s pieces"), table.concat(s.bt, ", "))) or nil,
            onClick = function() S.open = not open and s.id or nil; S.shut[s.id] = open or nil; ns:ShowHub("sets") end }
          if open then
            for _, p in ipairs(pieces) do
              local pd = ns.LookItem(p.id)
              -- « Afficher » : un clic mène à la source de la pièce (boss, quête, métiers)
              local go, kind = ns.SetPieceAction(p.id)
              rows[#rows + 1] = { id = p.id, indent = 24, sub = (pd and ns.SourceText and ns:SourceText(pd) or ""), right = stateText(p.st),
                right2 = go and ns.Tr("Afficher ›") or nil, onClick = go, extraTip = go and GO_TIP[kind] or nil }
            end
          end
        end
      end
    end
    if #rows > 0 then
      list[#list + 1] = { header = ns.Tr(g[2]), count = nsets }
      for _, r in ipairs(rows) do list[#list + 1] = r end
    end
  end
  ns._SetsAll = function() S.started = false; ns:ShowHub("sets") end
  table.sort(sum.rows, function(a, b) if a._k ~= b._k then return a._k > b._k end return a._id < b._id end)
  -- Rien de commencé : par où commencer, au lieu de trois zéros
  local start = sum.on + sum.full == 0
  if start then
    table.sort(sum.near, function(a, b) if a.need ~= b.need then return a.need > b.need end return a.i < b.i end)
    for i, x in ipairs(sum.near) do
      if i > 3 or not (not S.group or S.group == x.s.g) or tierSub and x.s.sub ~= tierSub then break end
      sum.rows[i] = { icon = x.d and itemIcon(x.s.i[1]) or nil, title = ns.SetCatalogName(x.s), sub = subText(x.s.sub), right = ns.N(#x.s.i, ns.FrEn("pièce", "piece"), ns.FrEn("pièces", "pieces")),
        tip = "Clic : les pièces qui manquent et où les trouver", go = function() S.open = x.s.id; resetScroll(); ns:ShowHub("sets") end }
    end
  end
  if start and not S.started then
    ns._Hero({ icon = "Interface\\Icons\\INV_Chest_Chain_15", over = S.class and className(S.class) or ns.FrEn("Toutes les classes", "All classes"),
      title = ns.N(sum.n, ns.FrEn("ensemble à réunir", "set to collect"), ns.FrEn("ensembles à réunir", "sets to collect")),
      line = ns.FrEn("Aucune pièce sur toi pour l'instant", "You own no piece yet"),
      stats = { { sum.nPieces or 0, ns.FrEn("pièces en tout", "pieces in total") }, { sum.nBonus or 0, ns.FrEn("bonus à gagner", "bonuses to earn") } },
      head = ns.FrEn("Par où commencer", "Where to start"), rows = sum.rows,
      none = ns.FrEn("Dès ta première pièce, l'ensemble s'affiche ici avec ce qu'il lui manque.", "From your first piece on, the set shows up here with what it still needs.") })
  else ns._Hero({ icon = "Interface\\Icons\\INV_Chest_Chain_15", over = S.class and className(S.class) or ns.FrEn("Toutes les classes", "All classes"),
    title = sum.full > 0 and ns.N(sum.full, ns.FrEn("ensemble complet", "complete set"), ns.FrEn("ensembles complets", "complete sets")) or ns.N(sum.on, ns.FrEn("ensemble commencé", "set started"), ns.FrEn("ensembles commencés", "sets started")),
    line = ns.N(sum.n, ns.FrEn("ensemble affiché", "set shown"), ns.FrEn("ensembles affichés", "sets shown")),
    pct = sum.rows[1] and sum.rows[1]._k * 100 or sum.full > 0 and 100 or 0, todo = sum.rows[1] and ns.FrEn("le plus avancé : ", "furthest along: ") .. sum.rows[1].right or "",
    stats = { { sum.full, ns.FrEn("complets", "complete"), sum.full > 0 and { 0.35, 1, 0.45 } or nil, ns.FrEn("complet", "complete") }, { sum.on, ns.FrEn("commencés", "started"), nil, ns.FrEn("commencé", "started") }, { sum.lit, ns.FrEn("bonus portés", "bonuses worn"), nil, ns.FrEn("bonus porté", "bonus worn") } },
    head = ns.FrEn("En cours", "In progress"), rows = sum.rows,
    none = sum.full > 0 and ns.FrEn("Aucun autre ensemble commencé ici.", "No other set started here.") or ns.FrEn("Dès ta première pièce, l'ensemble s'affiche ici avec ce qu'il lui manque.", "From your first piece on, the set shows up here with what it still needs.") }) end
  showRows(list, S.started and "Aucun ensemble commencé." or "Aucun ensemble.")
end
end)
