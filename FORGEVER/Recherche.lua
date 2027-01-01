-- FORGEVER — Recherche unique : un mot tapé dans l'en-tête trouve une page, un donjon, un boss, un objet, une recette, une
-- quête de donjon, un réglage, un membre de la guilde, un livre de bibliothèque, un familier, un talent, un maître, un
-- maître de vol, un transport ou une quête de classe. Liste sous la barre : Entrée ouvre la première ligne, ↑ et ↓
-- changent de ligne, Échap efface. Une page qui filtre son propre contenu (objets, sacs, réglages…) continue de le faire :
-- la liste ne montre alors que ce qui se trouve ailleurs.
local _, ns = ...

local MAX, PER_KIND = 8, 3
-- Mots qu'un joueur tape pour une page dont le nom ne les contient pas
local PAGE_WORDS = {
  home = "accueil résumé dashboard", gear = "stuff armure ilvl", transmog = "apparence tenue mog skin", talents = "spé build arbre", trainer = "entraîneur maître sort",
  bislist = "bis best in slot meilleur équipement liste classe spé pré-raid preraid raid jcj pvp guide", upgrades = "mes 3 meilleures meilleur stuff upgrade top gain priorité amélioration", wish = "envie favoris wishlist", upcoming = "phase contenu date sortie", lookup = "item loot chercher", bags = "inventaire coffre sac",
  ah = "hv prix enchère vente auction", instances = "loot butin boss quêtes donneur préparer avant carte trajet dungeon raid", reals = "réal réaux terremine pix xizzix baie-du-butin monnaie undermine real marchand", saves = "lockout reset id remise à zéro verrou semaine", attune = "clé accès attunement",
  pvp = "honneur champ de bataille pvp bg grade appel aux armes call to arms", recipes = "métier craft fabrication profession", learn = "patron plan formule apprendre", cost = "prix marge bénéfice", plan = "monter métier leveling compétence 300 up pas cher", shop = "composants matériaux courses", crates = "caisse détournée commission artisan faveur marchande waylaid crate writ merchant favor réputation",
  chars = "alts rerolls personnages cooldown", settings = "options langue thème couleur confort aides interface",
  fullset = "ensemble complet set bis optimiser toucher plafond", masters = "entraîneur maître rang formateur trainer", camp = "feu de camp campement camping bonus", favor = "faveur marchand merchant favor", reps = "réputation faction exalté honoré",
  ["g:events"] = "sortie inscription calendrier", ["g:avail"] = "planning horaire", ["g:att"] = "clé attunement", ["g:bank"] = "coffre dépôt retrait", ["g:crafts"] = "métier craft",
  ["g:artisans"] = "métier craft artisan", ["g:me"] = "rôle profil", ["g:showcase"] = "3d modèle vitrine",
  ["g:journal"] = "histoire guilde log évènements", ["g:report"] = "compte rendu raid présents butin", ["g:fun"] = "drôle amusant titre", ["g:manage"] = "rangs inactifs officier",
  ["g:pvp"] = "classement pvp honneur podium trophée rang victoires",
  ["g:speed"] = "classement vitesse donjon record temps chrono",
  ["g:ach"] = "hauts faits succès achievement points classement",
}

local function both(s) -- texte et sa traduction : un joueur anglais tape des mots anglais
  if ns.LANG ~= "en" then return s end
  local t = ns.Tr(s)
  return t ~= s and (s .. " " .. t) or s
end
-- 0 : exactement le nom · 1 : son début · 2 : début d'un de ses mots · 3 : dedans · 4 : tous les mots tapés, ici ou dans
-- le texte autour (more) ; nil : rien
-- Une faute de frappe pardonnée (30/12/2026) : seulement quand rien ne correspond, la recherche repasse en acceptant, pour
-- chaque mot tapé d'au moins quatre lettres, un mot du nom qui s'écrit presque pareil — une lettre changée, en trop, en
-- moins, ou deux lettres voisines inversées. Aussi sur le début d'un mot plus long (« talants » trouve « Talents »).
local fuzzy = false
local function near1(a, b)
  local la, lb = #a, #b
  if a == b then return true end
  if math.abs(la - lb) > 1 then return false end
  local i = 1
  while i <= la and i <= lb and a:byte(i) == b:byte(i) do i = i + 1 end
  if la == lb then
    if a:sub(i + 1) == b:sub(i + 1) then return true end -- (une lettre changée)
    return a:byte(i) == b:byte(i + 1) and a:byte(i + 1) == b:byte(i) and a:sub(i + 2) == b:sub(i + 2) -- (deux inversées)
  end
  if la < lb then a, b = b, a end
  return a:sub(i + 1) == b:sub(i) -- (une lettre en trop ou en moins)
end
ns._FindNear1 = near1 -- (tests)
local function nearWord(f, w)
  if #w < 4 then return false end
  for nw in f:gmatch("[%w\128-\255]+") do
    if #nw >= #w - 1 then
      if near1(nw, w) then return true end
      -- (début d'un mot plus long, avec la même faute)
      if #nw > #w and (near1(nw:sub(1, #w), w) or near1(nw:sub(1, #w + 1), w) or near1(nw:sub(1, #w - 1), w)) then return true end
    end
  end
  return false
end
local function rank(name, q, words, more)
  local f = ns.Fold(name)
  if f == q then return 0 end
  local p = f:find(q, 1, true)
  if p == 1 then return 1 end
  if p then
    while p do
      if not f:sub(p - 1, p - 1):find("%w") then return 2 end
      p = f:find(q, p + 1, true)
    end
    return 3
  end
  local name0 = f
  if more then f = f .. " " .. ns.Fold(more) end
  local all = true
  for _, w in ipairs(words) do if not f:find(w, 1, true) then all = false break end end
  if all then return 4 end
  if not fuzzy then return nil end
  -- (faute de frappe : chaque mot est dans le texte, ou presque pareil qu'un mot du nom ; un au moins dans le nom lui-même)
  local inName = false
  for _, w in ipairs(words) do
    if nearWord(name0, w) then inName = true
    elseif not (f:find(w, 1, true) or nearWord(f, w)) then return nil end
  end
  return inName and 5 or nil
end
-- Texte français, et sa traduction quand l'interface est en anglais : le meilleur des deux rangs
local function best(s, q, words, more)
  local r = rank(s, q, words, more)
  if ns.LANG ~= "en" then return r end
  local t = ns.Tr(s)
  local r2 = t ~= s and rank(t, q, words, more) or nil
  return r and r2 and math.min(r, r2) or r or r2
end
ns._FindRank = function(name, q, more, near)
  local was = fuzzy
  fuzzy = near and true or false
  local words = {}
  q = ns.Fold(q)
  for w in q:gmatch("%S+") do words[#words + 1] = w end
  local r = rank(name, q, words, more)
  fuzzy = was
  return r
end
-- Réglage ou page trouvés par leur nom, dans la langue affichée aussi
function ns.Matches(label, q) return q == "" or ns.Fold(both(label)):find(q, 1, true) ~= nil end

ns.DeferModule("any", function()
if not ns.HubEnv then return end
if setfenv then setfenv(1, ns.HubEnv) end

---------------------------------------------------------------------------
-- Ouvrir un résultat
---------------------------------------------------------------------------
local function openFiltered(page, q, sel)
  ns:ShowHub(page)
  hub.query = q
  if sel then hub.selKey = sel end
  ns:ShowHub(hub.page)
end
local function openInstance(zid, tab, what)
  ns:ShowHub("instances")
  hub.instSel, hub.instTab, hub.instBoss, hub.instQuest, hub.bossOff, hub.lootOff = zid, tab, false, false, 0, 0
  if tab == "quests" then
    hub.instQuest, hub.instReveal = what, true
  elseif what then
    hub.instBoss = what
    local i = 0
    for _, g in ipairs(ns:InstanceContent(zid)) do
      if g.kind == "boss" then i = i + 1; if g.npc == what then hub.bossOff = math.max(0, i - 4) end end
    end
  end
  resetScroll()
  ns:ShowHub("instances")
end
ns._OpenInstance = openInstance -- (portrait d'un boss dans la fenêtre du donjon)

---------------------------------------------------------------------------
-- Les sources. Chacune appelle put(rang, ligne) ; ligne : { name, sub, icon, color, tie (plus petit : avant), open }
---------------------------------------------------------------------------
local SOURCES = {}
-- Où est la page, puis ce qu'elle montre : « Équipement › Améliorations · Ce qui arrive bientôt »
local function where(key, d)
  local p = HX.pathOf(key)
  return p and (d and p .. " · " .. ns.Tr(d) or p) or d
end
SOURCES.page = { kind = "Page", run = function(q, words, put)
  local function add(key, name, short, tex)
    if key:find("^g:") or not ns.PageOn(key) then return end -- (pages de la guilde : plus bas)
    local d = ns._NAV_DESC[key]
    put(best(name, q, words, both(short .. " " .. (d or "")) .. " " .. (PAGE_WORDS[key] or "")), { name = name, sub = where(key, d), icon = tex, open = function() ns:ShowHub(key) end })
  end
  for _, n in ipairs(PAGE_FUNCS.home and NAV or {}) do
    if n.views then
      -- Les pages réunies sous un même bouton du menu, une par une
      for _, v in ipairs(n.views) do add(v[1], v[2], n[2], v[3]) end
    elseif n[1] then add(n[1], n.title or n[2], n[2], n[3]) end
  end
  -- (la liste BiS n'est plus une page : l'onglet d'Équipement)
  if PAGE_FUNCS.home and ns.PageOn("gear") then
    put(best("Liste BiS", q, words, both("Équipement") .. " " .. PAGE_WORDS.bislist), { name = "Liste BiS", sub = where("gear"), icon = "Interface\\Icons\\INV_Chest_Plate06", open = function() ns:ShowHub("bislist") end })
  end
  -- Vues de la guilde qui n'ont pas de ligne dans le menu, seulement le choix « Voir » de leur page
  local inMenu = {}
  for _, n in ipairs(GUILD_NAV or {}) do for _, v in ipairs(n.views or { n }) do if v[1] then inMenu[v[1]] = n end end end
  for host, l in pairs(PAGE_FUNCS.guild and HX.VIEWS or {}) do
    for _, v in ipairs(host:find("^g:") and l or {}) do
      if not inMenu[v[1]] and ns.PageOn(v[1]) then
        put(best(v[2], q, words, "guilde guild " .. (PAGE_WORDS[v[1]] or "")), { name = v[2], sub = where(host), icon = inMenu[host] and inMenu[host][3], kind = "Guilde", tie = 1, open = function() ns:ShowHub(v[1]) end })
      end
    end
  end
  for _, n in ipairs(PAGE_FUNCS.guild and GUILD_NAV or {}) do
    for _, v in ipairs(n.views or (n[1] and n[1] ~= "settings" and { n }) or {}) do
      local name = v.title or v[2]
      -- (éteinte, ou déjà proposée avec les tiennes : recettes, liste de courses)
      if ns.PageOn(v[1]) and (ns.GuildOnlyMode() or not HX.ALIAS[v[1]]) then put(best(name, q, words, both(n[2] .. " " .. v[2] .. " " .. (v.desc or "")) .. " guilde guild " .. (PAGE_WORDS[v[1]] or "")),
        { name = name, sub = where(v[1], v.desc), icon = v[3], kind = "Guilde", tie = 1, open = function() ns:ShowHub(v[1]) end }) end
    end
  end
end }

-- Donjons, raids, leurs boss et leurs quêtes : noms relus à chaque ouverture de la liste (ils arrivent du jeu peu à peu)
local world
local function worldIndex()
  if world then return world end
  world = { inst = {}, boss = {}, quest = {} }
  local fac = UnitFactionGroup and UnitFactionGroup("player")
  fac = fac == "Alliance" and "A" or (fac == "Horde" and "H" or nil)
  local today, seen = ns.ContentToday(), {}
  for zid, z in pairs(ns:InstanceIndex()) do
    local name, raid = ns.InstanceName(zid), ns.IsRaidInstance(zid)
    local open, when = ns:InstanceOpen(zid, today)
    local info = ns.INSTANCE_INFO[zid] or { 60, 60, 5 }
    local x = { zid = zid, name = name, raid = raid, soon = not open, sub = (raid and "Raid" or "Donjon") .. (open and " · niveau " .. (info[1] == info[2] and info[1] or info[1] .. "-" .. info[2]) or " · " .. ns.OpenDateText(when)) }
    world.inst[#world.inst + 1] = x
    for npc in pairs(z.bosses) do
      local n = ns.NpcName(npc)
      if n then world.boss[#world.boss + 1] = { npc = npc, name = n, en = (ns.ITEMS_NPC or {})[npc], at = x } end
    end
    for _, raw in ipairs(ns._InstQuestRows(zid)) do
      local id, f4, fr = raw:match("^(%d+)|[^|]*|[^|]*|([^|]*)|[^|]*|[^|]*|[^|]*|[^|]*|([^|]*)")
      id = tonumber(id)
      if id and not seen[id] and (f4 == "" or not fac or f4 == fac) and (not ns._QuestForClass or ns._QuestForClass(raw:match("|([A-Z][A-Z,]*)$"))) then
        seen[id] = true
        world.quest[#world.quest + 1] = { qid = id, name = ns.QuestTitle(id, fr ~= "" and fr or nil), at = x }
      end
    end
  end
  return world
end
SOURCES.instance = { kind = "Donjon", run = function(q, words, put)
  if not ns.PageOn("instances") then return end
  for _, x in ipairs(worldIndex().inst) do
    put(best(x.name, q, words), { name = x.name, sub = x.sub, kind = x.raid and "Raid" or "Donjon", tie = x.soon and 1 or 0,
      icon = x.raid and "Interface\\Icons\\INV_Misc_Head_Dragon_01" or "Interface\\Icons\\INV_Misc_Key_10", open = function() openInstance(x.zid, "boss") end })
  end
end }
SOURCES.boss = { kind = "Boss", run = function(q, words, put)
  if not ns.PageOn("instances") then return end
  for _, b in ipairs(worldIndex().boss) do
    local r = rank(b.name, q, words) or (b.en and rank(b.en, q, words))
    if r then put(r, { name = b.name, sub = b.at.name, icon = "Interface\\Icons\\INV_Misc_Bone_Skull_02", tie = b.at.soon and 1 or 0, open = function() openInstance(b.at.zid, "boss", b.npc) end }) end
  end
end }
SOURCES.quest = { kind = "Quête", run = function(q, words, put)
  if not ns.PageOn("instances") then return end
  for _, x in ipairs(worldIndex().quest) do
    put(rank(x.name, q, words), { name = x.name, sub = x.at.name, icon = "Interface\\GossipFrame\\AvailableQuestIcon", tie = x.at.soon and 1 or 0, open = function() openInstance(x.at.zid, "quests", x.qid) end })
  end
end }
-- Réglages du côté affiché ; un clic ouvre leur sujet, le réglage encadré
SOURCES.setting = { kind = "Réglage", run = function(q, words, put)
  if not ns._EachSetting then return end
  ns._EachSetting(function(r, c)
    if r.kind == "info" then return end
    put(best(r.label, q, words, both(r.desc or "")), { name = r.label, sub = ns.Tr(c.label) .. " · " .. ns.Tr(r.desc or ""), icon = r.icon or c.icon, open = function() ns:ShowSettings(r.key) end })
  end)
end }
SOURCES.recipe = { kind = "Recette", min = 3, run = function(q, words, put)
  if not ns.PageOn(ns.GuildOnlyMode() and "g:crafts" or "recipes") then return end
  for _, l in ipairs(ns.RECIPE_LINES or {}) do
    for _, e in ipairs(l[1] > 0 and ns:RecipeBook(l[1]) or {}) do
      local r = rank(ns:RecipeTitle(e), q, words)
      if r and ns:RecipeOpen(e.r) then
        put(r, { name = ns:RecipeTitle(e), sub = ns.RecipeLineLabel(e.line) .. (e.skill > 0 and " · " .. e.skill or ""), icon = function() return ns:RecipeIcon(e) end, tie = -e.skill,
          open = function() ns:_ShowRecipe(e.spell) end })
      end
    end
  end
end }
-- Sets et tenues que ton personnage peut porter : un clic l'essaie
SOURCES.set = { kind = "Transmo", min = 3, run = function(q, words, put)
  if not (ns.PageOn("transmog") and ns.TransmogSets) then return end
  for _, x in ipairs(ns.TransmogSets() or {}) do
    local r = rank(x.name, q, words)
    if not r and x.other then r = rank(x.other, q, words); r = r and math.max(r, 2) end -- (nom dans l'autre langue : après les noms affichés)
    if r then
      put(r, { name = x.name, sub = x.have .. " / " .. x.total .. " apparences collectées", icon = function() return x.pieces[1] and itemIcon(x.pieces[1].itemID) end, color = QCOLOR[x.quality or 1],
        tie = -x.ilvl, open = function() ns.ShowTransmogSet(x.id) end })
    end
  end
end }
SOURCES.member = { kind = "Membre", run = function(q, words, put)
  if not (ns.PageOn("g:members") and IsInGuild and IsInGuild()) then return end
  for name, g in pairs(ns:GuildRoster()) do
    put(rank(ns.ShortName(name), q, words), { name = ns.ShortName(name), sub = className(g.class) .. " · niveau " .. (g.level or "?") .. (g.online and " · en ligne" or ""),
      icon = classIcon(g.class), color = classColor(g.class), tie = g.online and 0 or 1, open = function() ns:ShowHub("g:members"); ns._GuildOpenSheet(name) end })
  end
end }
---------------------------------------------------------------------------
-- Livres de bibliothèque, familiers, talents, maîtres, vols, transports et quêtes de classe (12/12/2026, ce que la
-- recherche de OneForAll trouvait aussi ; code propre à FORGEVER). Données : LieuxData.lua, FamiliersData.lua,
-- TalentClassesData.lua, ServicesData.lua, TrainersData.lua, ClassQuestsData.lua. Index fait une fois par ouverture de
-- la liste (noms du jeu lus à ce moment) ; « more » : mots autour du nom (sans accents : la recherche les ignore).
---------------------------------------------------------------------------
local extra
local function L(fr, en)
  if en == "" then en = nil end
  if ns.LANG == "en" then return en or fr, en and fr or nil end
  return fr, en
end
local function mySide()
  local f = UnitFactionGroup and UnitFactionGroup("player")
  return f == "Alliance" and "A" or (f == "Horde" and "H" or nil)
end
local function sideOk(s, side) return not side or not ns.isStr(s) or s:find(side, 1, true) ~= nil end
local function mapName(map) return ns.UiMapName and ns.UiMapName(map) or "" end
-- Un repère sur la carte, et un mot à l'écran
local function pin(map, x, y, name)
  if ns.GoTo(map, x, y, name) then ns.Notice(string.format(ns.FrEn("Repère placé : %s.", "Pin placed: %s."), name)) end
end
local function extraIndex()
  if extra then return extra end
  extra = { book = {}, pet = {}, talent = {}, trainer = {}, flight = {}, transport = {}, cquest = {} }
  local side, LI = mySide(), ns.LIEUX or {}
  local _, mine = UnitClass("player")
  local function other(cls) return cls ~= mine and 3 or 0 end -- (une autre classe : après la tienne)
  -- Livres : la page des livres, et un repère où le trouver
  for _, b in ipairs(LI.livres or {}) do
    local name, alt = L(b[6], b[7])
    local where = L(b[8], b[9])
    extra.book[#extra.book + 1] = { name = name, alt = alt, sub = mapName(b[3]) .. (ns.isStr(where) and where ~= "" and " · " .. where or ""),
      more = "livre bibliotheque book library", icon = "Interface\\Icons\\INV_Misc_Book_09",
      open = function() if PAGE_FUNCS.books then ns:ShowHub("books") end pin(b[3], b[4], b[5], name) end }
  end
  -- Maîtres de vol de ton camp
  for _, v in ipairs(LI.vols or {}) do
    if sideOk(v[5], side) then
      local name, alt = L(v[7], v[8])
      extra.flight[#extra.flight + 1] = { name = name, alt = alt, sub = ns.Tr("Maître de vol") .. " · " .. mapName(v[2]), more = "vol maitre griffon wyverne hippogriffe flight master",
        icon = "Interface\\Icons\\Ability_Mount_Wyvern_01", open = function() pin(v[2], v[3], v[4], name) end }
    end
  end
  -- Bateaux, zeppelins et tram : un par destination
  local KIND = { zeppelin = { "Zeppelin", "Zeppelin" }, bateau = { "Bateau", "Ship" }, tram = { "Tram", "Tram" } }
  for _, d in ipairs(LI.quais or {}) do
    if sideOk(d[5], side) then
      for i = 6, #d do
        local p = type(d[i]) == "table" and LI.places and LI.places[d[i][1]]
        if p then
          local k = KIND[d[1]] or { d[1], d[1] }
          local dest = L(p[3], p[4])
          local name = ns.LANG == "en" and (k[2] .. " to " .. dest) or (k[1] .. " vers " .. dest)
          extra.transport[#extra.transport + 1] = { name = name, sub = mapName(d[2]), more = "transport bateau zeppelin tram ship boat " .. p[3] .. " " .. p[4],
            icon = d[1] == "zeppelin" and "Interface\\Icons\\INV_Misc_Bomb_04" or "Interface\\Icons\\INV_Misc_Anchor", open = function() pin(d[2], d[3], d[4], name) end }
        end
      end
    end
  end
  -- Maîtres de classe de ton camp (un par nom), et maîtres de métier
  for _, s in ipairs(ns.SERVICES and ns.SERVICES.classe or {}) do
    local map, x, y, sd, fr, en, cls = s:match("^(%d+)|([%d.]+)|([%d.]+)|(%a*)|([^|]*)|([^|]*)|(%u+)")
    if map and sideOk(sd, side) then
      local ens = {}
      for n in (en or ""):gmatch("[^,]+") do ens[#ens + 1] = strtrim(n) end
      local i = 0
      for n in fr:gmatch("[^,]+") do
        i = i + 1
        local name = ns.LANG == "en" and ens[i] or strtrim(n)
        extra.trainer[#extra.trainer + 1] = { name = name, alt = ens[i], sub = ns.Tr("Maître") .. " · " .. className(cls) .. " · " .. mapName(tonumber(map)),
          more = "maitre trainer entraineur " .. className(cls) .. " " .. cls, icon = classIcon(cls), color = classColor(cls), tie = other(cls),
          open = function() pin(map, x, y, name) end }
      end
    end
  end
  for _, s in pairs(ns.PROF_TRAINERS or {}) do
    local name, title, prof, _, _, sd, _, map, x, y = s:match("^([^|]*)|([^|]*)|([^|]*)|([^|]*)|([^|]*)|([^|]*)|([^|]*)|([^|]*)|([%d.]+),([%d.]+)")
    if name and sideOk(sd, side) and tonumber(map) then
      extra.trainer[#extra.trainer + 1] = { name = name, sub = ns.Tr(title) .. " · " .. mapName(tonumber(map)), more = "maitre trainer metier profession " .. prof,
        icon = "Interface\\Icons\\INV_Misc_Note_01", open = function() pin(map, x, y, name) end }
    end
  end
  -- Familiers : familles, techniques, bêtes rares et bêtes à apprivoiser (page Familiers, filtrée sur ce nom)
  local function petWord(w) return (ns.LANG ~= "en" and ns.PET_WORDS_FR and ns.PET_WORDS_FR[w]) or w end
  local function openPets(view, q, at)
    return function()
      if PAGE_FUNCS.pets and ns._PetsView then
        ns._PetsView.view, ns._PetsView.fam, ns._PetsView.open = view, nil, nil
        ns._PetsView.kind, ns._PetsView.pick = nil, at and at[1] or nil
        openFiltered("pets", q)
      end
      if at and at[3] > 0 and at[4] > 0 then pin(at[3], at[4], at[5], (ns.PetNpcName and ns.PetNpcName(at[1], at[7])) or at[7]) end
    end
  end
  for _, f in ipairs(ns.PET_FAMILIES or {}) do
    local fam = petWord(f[1])
    extra.pet[#extra.pet + 1] = { name = fam, alt = f[1], sub = ns.Tr("Famille de familiers"), more = "familier famille pet family chasseur hunter",
      icon = "Interface\\Icons\\" .. f[2], open = function() if PAGE_FUNCS.pets and ns._PetOpenFamily then ns._PetOpenFamily(f[1]) end end }
    for _, b in ipairs(f.t or {}) do
      local n = (ns.PetNpcName and ns.PetNpcName(b[1], b[7])) or b[7]
      extra.pet[#extra.pet + 1] = { name = n, alt = b[7], sub = fam .. " · " .. ns.FrEn("niveau ", "level ") .. tostring(b[2]), more = "familier apprivoiser tame pet " .. fam,
        icon = "Interface\\Icons\\" .. f[2], tie = 2, open = openPets("beast", n, b) }
    end
  end
  for _, a in ipairs(ns.PET_ABILITIES or {}) do
    local sid = a.r and a.r[1] and a.r[1][4]
    local ok, n = pcall((C_Spell and C_Spell.GetSpellName) or function() end, sid)
    local name = (ok and ns.isStr(n) and n ~= "") and n or petWord(a[1])
    extra.pet[#extra.pet + 1] = { name = name, alt = a[1], sub = ns.Tr("Technique de familier"), more = "technique familier ability pet",
      icon = "Interface\\Icons\\" .. a[2], tie = 1, open = openPets("abi", name) }
  end
  for _, b in ipairs(ns.PET_RARES or {}) do
    local n = (ns.PetNpcName and ns.PetNpcName(b[1], b[7])) or b[7]
    extra.pet[#extra.pet + 1] = { name = n, alt = b[7], sub = ns.Tr("Bête rare") .. " · " .. petWord(b[8]), more = "rare familier pet " .. petWord(b[8]),
      icon = "Interface\\Icons\\Ability_Hunter_BeastTaming", open = openPets("beast", n, b) }
  end
  -- Talents de toutes les classes (nom du jeu, par le sort) : la page Talents › Planifier de cette classe
  for cls, c in pairs(ns.TALENT_CLASSES or {}) do
    for _, t in ipairs(c.t or {}) do
      local ok, n = pcall((C_Spell and C_Spell.GetSpellName) or function() end, t[5])
      local name = (ok and ns.isStr(n) and n ~= "") and n or t[6]
      local tree = L((c.trees and c.trees[t[1]] or ""):match("^([^|]*)|?(.*)$"))
      extra.talent[#extra.talent + 1] = { name = name, alt = t[6], sub = className(cls) .. " · " .. (tree or "") .. " · " .. t[4] .. " " .. ns.FrEn("rang(s)", "rank(s)"),
        more = "talent " .. className(cls) .. " " .. cls, icon = classIcon(cls), color = classColor(cls), tie = other(cls),
        open = function() hub.talTab, hub.talClass = "plan", cls; ns:ShowHub("talents") end }
    end
  end
  -- Quêtes de classe (étapes de chaque classe) : la page Quêtes de classe, sur cette classe
  for cls, steps in pairs(ns.CLASS_QUESTS or {}) do
    for _, st in ipairs(steps) do
      local fr, en = tostring(st[1]):match("^([^|]*)|?(.*)$")
      local name, alt = L(fr, en ~= "" and en or nil)
      extra.cquest[#extra.cquest + 1] = { name = name, alt = alt, sub = className(cls) .. " · " .. ns.FrEn("niveau ", "level ") .. tostring(st[2]),
        more = "quete de classe class quest " .. className(cls) .. " " .. cls, icon = "Interface\\Icons\\" .. tostring(st[3]), color = classColor(cls), tie = other(cls),
        open = function()
          if not (PAGE_FUNCS.cquests and ns._ClassQuestsView) then return end
          ns._ClassQuestsView.class, ns._ClassQuestsView.open = cls, nil
          openFiltered("cquests", name)
        end }
    end
  end
  return extra
end
-- Une source par sorte : le nom affiché d'abord, l'autre langue ensuite (après les noms affichés)
local function extraSource(key, kind, gate)
  return { kind = kind, min = 3, run = function(q, words, put)
    if gate and not gate() then return end
    for _, x in ipairs(extraIndex()[key]) do
      local r = rank(x.name, q, words, x.more)
      if not r and x.alt then r = rank(x.alt, q, words); r = r and math.max(r, 2) end
      if r then put(r, x) end
    end
  end }
end
SOURCES.book = extraSource("book", function() return ns.FrEn("Livre", "Book") end)
SOURCES.flight = extraSource("flight", function() return ns.FrEn("Vol", "Flight") end)
SOURCES.transport = extraSource("transport", "Transport")
SOURCES.trainer = extraSource("trainer", function() return ns.FrEn("Maître", "Trainer") end)
SOURCES.pet = extraSource("pet", "Familier", function() return ns.PageOn("pets") end)
SOURCES.talent = extraSource("talent", "Talent", function() return ns.PageOn("talents") end)
SOURCES.cquest = extraSource("cquest", "Quête de classe", function() return ns.PageOn("cquests") end)
ns._FindExtraReset = function() extra = nil end -- (tests)
-- Sorts de ta classe chez le maître (comme la recherche de What's Training) : un résultat par sort, au rang suivant
SOURCES.spell = { kind = ns.FrEn("Sort", "Spell"), min = 3, run = function(q, words, put)
  if not (ns.PageOn("trainer") and ns.TrainerEntries and ns.SpellLabel) then return end
  local _, class = UnitClass("player")
  local seen = {}
  for _, e in ipairs(ns.TrainerEntries(class)) do
    local name = ns:SpellLabel(e.id)
    if ns.isStr(name) and not seen[name] then
      local r = rank(name, q, words)
      if r then
        seen[name] = true
        put(r, { name = name, sub = ns.FrEn("Niveau ", "Level ") .. e.lvl .. " · " .. ns.FrEn("chez ton maître de classe", "at your class trainer"),
          icon = function() return ns:SpellIcon(e.id) end, tie = -e.lvl,
          open = function() ns:ShowHub("trainer"); hub.selKey = "sort:" .. e.id; ns:ShowHub("trainer") end })
      end
    end
  end
end }

-- Objets : nom anglais de la base, et nom français de ceux que le jeu a déjà en mémoire (aucune demande au serveur)
SOURCES.item = { kind = "Objet", min = 3, run = function(q, words, put)
  if not ns.PageOn("lookup") then return end
  local GetInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo
  local cached = C_Item and C_Item.IsItemDataCachedByID
  local hits = {}
  for id, en in pairs(ns.ITEMS_NAME or {}) do
    local r
    if en:lower():find(words[1], 1, true) then
      r = rank(en, q, words)
      if r == 1 and ns.LANG ~= "en" then r = 2 end -- (nom anglais, pas celui qui s'affiche : après les noms affichés)
    end
    local game
    if GetInfo and (not cached or cached(id)) then
      local ok, fr = pcall(GetInfo, id)
      if ok and ns.isStr(fr) then
        game = true
        if fr ~= en then local r2 = rank(fr, q, words); if r2 and (not r or r2 < r) then r = r2 end end
      end
    end
    if not game and ns.LANG ~= "en" then
      -- (pas encore chargé par le jeu : son nom français de la base, celui qui s'affichera. Nom déjà en minuscules et
      -- sans accent, gardé : le classement n'est fait que s'il contient le premier mot)
      local ff = ns.ItemNameFrFolded(id)
      if ff and ff:find(words[1], 1, true) then
        local r2 = rank(ns.ItemNameFr(id), q, words); if r2 and (not r or r2 < r) then r = r2 end
      end
    end
    if r then hits[#hits + 1] = { id, r } end
  end
  table.sort(hits, function(a, b) if a[2] ~= b[2] then return a[2] < b[2] end return a[1] < b[1] end)
  local n = 0
  for i = 1, math.min(#hits, 400) do
    local id = hits[i][1]
    local d = ns.DBItem(id)
    if d then
      n = n + 1
      local wear, open = ns:CanWear(d), ns:IsOpen(d)
      put(hits[i][2], { id = id, tie = (wear and 0 or 1000) + (open and 0 or 500) - (d.ilvl or 0),
        sub = function() return ns:SourceText(d) .. (open and "" or " · |cffff8000bientôt|r") .. (wear and "" or " · |cff999999autre classe|r") end,
        open = function()
          if not wear then hub.lookMine = false end
          openFiltered("lookup", (itemName(id)), "i" .. id)
        end })
    end
  end
  return #hits > 400 and #hits or n
end }
-- (les objets toujours en dernier : « Voir les N objets » les compte à cette place)
-- Où trouver un ingrédient (OuTrouver.lua) : depuis n'importe quelle page, son nom mène à sa fiche
SOURCES.find = { kind = function() return ns.FrEn("Où trouver", "Where to find") end, min = 3, run = function(q, words, put)
  if not (ns.FindSearch and ns.PageOn("find")) then return end
  local ids = ns.FindSearch(q)
  for i = 1, math.min(#ids, 5) do
    local name = ns.FindName(ids[i])
    local r = name and rank(name, q, words)
    if r then put(r, { name = name, sub = ns.FrEn("Où le récupérer le plus facilement", "Where to get it most easily"), icon = "Interface\\Icons\\INV_Misc_Spyglass_02", tie = i,
      open = function() openFiltered("find", name) end }) end
  end
  return #ids
end }
-- Montures et mascottes (Collection.lua) : leur nom mène à leur fiche, depuis n'importe quelle page
SOURCES.collection = { kind = function() return ns.FrEn("Montures et mascottes", "Mounts and pets") end, min = 3, run = function(q, words, put)
  if not (ns.CollectionList and ns.PageOn("collection")) then return end
  local n = 0
  for _, kind in ipairs({ "m", "p" }) do
    for _, row in ipairs(ns.CollectionList(kind)) do
      local r = rank(row.name, q, words)
      if r then
        n = n + 1
        if n <= 5 then
          put(r, { name = row.name, sub = row.owned and ns.FrEn("Tu l'as déjà", "You already own it") or ns.CollectionWhere(row) or ns.FrEn("Provenance pas encore connue", "Source not known yet"),
            icon = row.icon or (kind == "m" and "Interface\\Icons\\Ability_Mount_RidingHorse" or "Interface\\Icons\\INV_Box_PetCarrier_01"), tie = n,
            open = function()
              if ns._CollectionView then ns._CollectionView.kind, ns._CollectionView.show, ns._CollectionView.open = kind, "all", kind .. row.id end
              openFiltered("collection", row.name)
            end })
        end
      end
    end
  end
  return n
end }
local ORDER = { "page", "instance", "boss", "member", "setting", "recipe", "quest", "cquest", "book", "trainer", "spell", "flight", "transport", "pet", "talent", "set", "find", "collection", "item" }

-- Sortes relues quand une faute de frappe est pardonnée : les listes courtes (pages, réglages, donjons, boss, membres…),
-- pas les milliers d'objets, de quêtes ou de sorts : la frappe reste fluide
local NEAR_OK = { page = true, instance = true, boss = true, member = true, setting = true, trainer = true, flight = true, transport = true,
  pet = true, talent = true, set = true, book = true }
-- Les meilleurs résultats, du plus proche au plus lointain. skip : sortes que la page affichée filtre déjà
function ns:FindAnything(text, skip, max)
  local q = strtrim(ns.Fold(text)):gsub("%s+", " ")
  if ns.LANG == "fr" then q = q:gsub("%f[%w]jcj%f[%W]", "pvp") end -- (le mot que l'addon disait avant)
  if #q < 2 then return {}, 0, 0 end -- (trois valeurs toujours : une lettre tapée levait une erreur, 26/12/2026)
  local words, all, counts = {}, {}, {}
  for w in q:gmatch("%S+") do words[#words + 1] = w end
  local function pass(only)
    for i, key in ipairs(ORDER) do
      local s = SOURCES[key]
      if not (skip and skip[key]) and #q >= (s.min or 2) and (not only or only[key]) then
        local ok, n = pcall(s.run, q, words, function(r, x)
          if not r then return end
          -- (nom du genre lu à l'affichage, langue du jeu connue : audit du 19/12/2026)
          x._r, x._o, x.kind = r, i, x.kind or (type(s.kind) == "function" and s.kind() or s.kind)
          all[#all + 1] = x
        end)
        if ok then counts[key] = n elseif ns.LogError then pcall(ns.LogError, ns, n) end
      end
    end
  end
  pass()
  -- Rien du tout : une deuxième passe qui pardonne une faute de frappe (réglage « findNear »)
  local near = false
  if #all == 0 and #q >= 4 and not (ns.ConfortRow and ns.ConfortRow("findNear") and not ns:ConfortOn("findNear")) then
    fuzzy = true
    local okP, err = pcall(pass, NEAR_OK)
    fuzzy = false
    if not okP and ns.LogError then pcall(ns.LogError, ns, err) end
    near = #all > 0
  end
  table.sort(all, function(a, b)
    if a._r ~= b._r then return a._r < b._r end
    if a._o ~= b._o then return a._o < b._o end
    if (a.tie or 0) ~= (b.tie or 0) then return (a.tie or 0) < (b.tie or 0) end
    return (a.name or a.id or 0) ~= (b.name or b.id or 0) and tostring(a.name or a.id) < tostring(b.name or b.id)
  end)
  -- Trois lignes d'une même sorte au plus, tant que d'autres sortes ont quelque chose à montrer
  local out, per, later = {}, {}, {}
  for _, x in ipairs(all) do
    per[x._o] = (per[x._o] or 0) + 1
    if per[x._o] <= PER_KIND then out[#out + 1] = x else later[#later + 1] = x end
  end
  max = max or MAX
  for _, x in ipairs(later) do if #out < max then out[#out + 1] = x end end
  for i = #out, max + 1, -1 do out[i] = nil end
  table.sort(out, function(a, b) if a._r ~= b._r then return a._r < b._r end if a._o ~= b._o then return a._o < b._o end return (a.tie or 0) < (b.tie or 0) end)
  return out, #all, counts.item or 0, near
end

---------------------------------------------------------------------------
-- La page affichée filtre-t-elle son contenu avec la recherche ? Les sortes qu'elle couvre, ou nil
---------------------------------------------------------------------------
-- (24/12/2026, « les recherches n'apparaissent pas dans les propositions ») « Tous les objets » propose aussi les
-- objets pendant la frappe : quelques lettres suffisent, un clic écrit le nom entier et ouvre sa fiche
local OWN = { settings = { setting = true }, lookup = {}, bags = {}, find = { find = true }, collection = {}, stats = {} } -- (find : page « Où trouver » ; collection : elle filtre par nom)
local OWN_GUILD = { bank = {}, members = { member = true }, gear = { member = true } }
function ns._FindOwn()
  if hub.page == "guild" then
    -- (les recettes ont leur propre recherche ; les artisans se cherchent dans l'en-tête)
    if hub.gtab == "crafts" then return (hub.gCraftView == "who" or hub.gRecipes) and { recipe = true } or nil end
    return OWN_GUILD[hub.gtab or ""]
  end
  if hub.page == "instances" then return not hub.instSel and { instance = true } or nil end
  return OWN[hub.page]
end

---------------------------------------------------------------------------
-- La liste sous la barre
---------------------------------------------------------------------------
local WIDTH, ROW = 430, 38
local P
local function paintRows()
  local s = skin()
  for i, r in ipairs(P.rows) do r.on:SetShown(i == P.sel and r:IsShown()); r.name:SetTextColor(rgb(r.x and r.x.color or s.text)) end
end
local function pick(x)
  P:Hide()
  hub.searchBox:ClearFocus()
  hub.find = false
  if x then x.open() end
end
local function build()
  local sb = hub.searchBox
  P = CreateFrame("Frame", nil, sb)
  P:SetFrameStrata("FULLSCREEN_DIALOG"); P:SetWidth(WIDTH); P:SetPoint("TOPLEFT", sb, "BOTTOMLEFT", 0, -6)
  P:EnableMouse(true)
  P.box = box(P, "BACKGROUND", 8)
  P.head = text(P, "GameFontHighlightSmall", 11); P.head:SetPoint("TOPLEFT", 14, -9)
  P.foot = text(P, "GameFontHighlightSmall", 11); P.foot:SetPoint("BOTTOMLEFT", 14, 9)
  P.rows, P.sel, P.moved, P.list = {}, 1, false, {}
  for i = 1, MAX + 1 do
    local r = CreateFrame("Button", nil, P)
    r:SetSize(WIDTH - 12, ROW)
    r.on = r:CreateTexture(nil, "BACKGROUND", nil, 3); r.on:SetAllPoints(); r.on:SetTexture(WHITE); r.on:Hide()
    r.icon = r:CreateTexture(nil, "ARTWORK"); r.icon:SetSize(26, 26); r.icon:SetPoint("LEFT", 8, 0)
    r.kind = text(r, "GameFontHighlightSmall", 11); r.kind:SetPoint("RIGHT", -10, 0); r.kind:SetJustifyH("RIGHT")
    r.name = text(r, "GameFontHighlight", 13, "medium"); r.name:SetPoint("TOPLEFT", 44, -5); r.name:SetPoint("RIGHT", r, "RIGHT", -84, 0); r.name:SetJustifyH("LEFT"); r.name:SetWordWrap(false)
    r.sub = text(r, "GameFontHighlightSmall", 11); r.sub:SetPoint("TOPLEFT", r.name, "BOTTOMLEFT", 0, -2); r.sub:SetPoint("RIGHT", r, "RIGHT", -84, 0); r.sub:SetJustifyH("LEFT"); r.sub:SetWordWrap(false)
    r.x = false
    r:SetScript("OnEnter", function() P.sel = i; paintRows() end)
    r:SetScript("OnClick", function(self) if self.x then pick(self.x) end end)
    P.rows[i] = r
  end
  -- Clic ailleurs : la liste se referme, la saisie s'arrête ; le clic garde son effet
  P:SetScript("OnEvent", function()
    if not (P:IsShown() and not P:IsMouseOver() and not sb:IsMouseOver()) then return end
    P:Hide(); sb:ClearFocus()
  end)
  P:SetScript("OnShow", function() pcall(P.RegisterEvent, P, "GLOBAL_MOUSE_DOWN") end)
  P:SetScript("OnHide", function() P:UnregisterAllEvents() end)
  P:Hide()
  ns._FindPanel = P
  pcall(sb.SetAltArrowKeyMode, sb, false)
  sb:SetScript("OnArrowPressed", function(_, key)
    if not P:IsShown() or #P.list == 0 then return end
    if key == "DOWN" then P.sel = P.sel % #P.list + 1 elseif key == "UP" then P.sel = (P.sel - 2) % #P.list + 1 else return end
    P.moved = true
    paintRows()
  end)
end

function ns._FindHide() if P then P:Hide() end end
-- Entrée : ouvre la ligne choisie. Sur une page qui filtre elle-même, la recherche y est déjà faite : il faut d'abord
-- choisir une ligne avec les flèches. Renvoie true si une ligne s'est ouverte.
function ns._FindEnter()
  if not (P and P:IsShown() and P.list[P.sel]) or (P.own and not P.moved) then return false end
  pick(P.list[P.sel])
  return true
end
function ns._FindShow(q)
  if #strtrim(q or "") < 2 then return ns._FindHide() end
  if not P then build() end
  if not P:IsShown() then world, extra = nil, nil end
  local own = ns._FindOwn()
  local onItems = own and hub.page == "lookup"
  local list, _, items, near = ns:FindAnything(q, own, own and (onItems and 6 or 4) or MAX)
  if own and #list == 0 then return P:Hide() end
  local n = 0
  for _, x in ipairs(list) do if x._o == #ORDER then n = n + 1 end end
  if items > n and not onItems then
    list[#list + 1] = { name = "Voir les " .. items .. " objets", sub = "Dans « Tous les objets »", icon = "Interface\\Icons\\INV_Misc_Spyglass_02", kind = "", open = function() openFiltered("lookup", q) end }
  end
  local s = skin()
  P.q, P.own, P.moved, P.sel, P.list = q, own and true or false, false, own and 0 or 1, list
  P.box:SetColors(s.panel, s.border)
  P.head:SetText(#list == 0 and "Rien trouvé pour « " .. q .. " »." or near and ns.FrEn("Rien d'exact. Tu cherchais peut-être :", "No exact match. Did you mean:") or (onItems and "Propositions" or own and "Ailleurs dans FORGEVER" or "Résultats")); P.head:SetTextColor(rgb(s.muted))
  P.foot:SetText(own and "↑ ↓ puis Entrée : ouvrir" or "Entrée : ouvrir   ·   ↑ ↓ : choisir   ·   Échap : effacer"); P.foot:SetTextColor(rgb(s.muted))
  P.foot:SetShown(#list > 0)
  local waiting = false
  for i, r in ipairs(P.rows) do
    local x = list[i]
    r.x = x or false
    if x then
      if x.id then
        local name, qual, link = itemName(x.id)
        if not link then waiting = true end
        x.name, x.color, x.icon = name, QCOLOR[qual or 1], itemIcon(x.id)
      end
      r:ClearAllPoints(); r:SetPoint("TOPLEFT", 6, -26 - (i - 1) * ROW)
      r.on:SetVertexColor(rgb(s.hover))
      r.icon:SetTexture(type(x.icon) == "function" and x.icon() or x.icon)
      r.name:SetText(x.name)
      r.sub:SetText(type(x.sub) == "function" and x.sub() or x.sub or ""); r.sub:SetTextColor(rgb(s.muted))
      r.kind:SetText(x.kind or ""); r.kind:SetTextColor(rgb(accent()))
      r:Show()
    else r:Hide() end
  end
  P:SetHeight(#list == 0 and 32 or 26 + #list * ROW + 28)
  P:Show()
  paintRows()
  -- Noms d'objets demandés au jeu : reposés une fois arrivés
  if waiting and not P.wait then
    P.wait = true
    C_Timer.After(0.6, function()
      P.wait = false
      if not P:IsShown() then return end
      for _, r in ipairs(P.rows) do if r.x and r.x.id then r.x.name, r.x.color = itemName(r.x.id); r.x.color = QCOLOR[r.x.color or 1]; r.name:SetText(r.x.name) end end
      paintRows()
    end)
  end
end
end)
