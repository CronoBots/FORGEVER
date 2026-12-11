-- FORGEVER — Recherche unique : un mot tapé dans l'en-tête trouve une page, un donjon, un boss, un objet, une recette, une
-- quête de donjon, un réglage ou un membre de la guilde. Liste sous la barre : Entrée ouvre la première ligne, ↑ et ↓
-- changent de ligne, Échap efface. Une page qui filtre son propre contenu (objets, sacs, réglages…) continue de le faire :
-- la liste ne montre alors que ce qui se trouve ailleurs.
local _, ns = ...

local MAX, PER_KIND = 8, 3
-- Mots qu'un joueur tape pour une page dont le nom ne les contient pas
local PAGE_WORDS = {
  home = "accueil résumé dashboard", gear = "stuff armure ilvl", transmog = "apparence tenue mog skin", talents = "spé build arbre", trainer = "entraîneur maître sort",
  upgrades = "bis meilleur stuff upgrade", wish = "envie favoris wishlist", upcoming = "phase contenu date sortie", lookup = "item loot chercher", bags = "inventaire coffre sac",
  ah = "hv prix enchère vente auction", instances = "loot butin boss quêtes donneur préparer avant carte trajet dungeon raid", reals = "réal réaux terremine pix xizzix baie-du-butin monnaie undermine real marchand", saves = "lockout reset id remise à zéro verrou semaine", attune = "clé accès attunement",
  pvp = "honneur champ de bataille pvp bg grade appel aux armes call to arms", recipes = "métier craft fabrication profession", learn = "patron plan formule apprendre", cost = "prix marge bénéfice", plan = "monter métier leveling compétence 300 up pas cher", shop = "composants matériaux courses", crates = "caisse détournée commission artisan faveur marchande waylaid crate writ merchant favor réputation",
  chars = "alts rerolls personnages cooldown", settings = "options langue thème couleur confort aides interface",
  ["g:events"] = "sortie inscription calendrier", ["g:avail"] = "planning horaire", ["g:att"] = "clé attunement", ["g:bank"] = "coffre dépôt retrait", ["g:crafts"] = "métier craft",
  ["g:artisans"] = "métier craft artisan", ["g:me"] = "rôle profil", ["g:showcase"] = "3d modèle vitrine",
  ["g:pvp"] = "classement pvp honneur podium trophée rang victoires",
}

local function both(s) -- texte et sa traduction : un joueur anglais tape des mots anglais
  if ns.LANG ~= "en" then return s end
  local t = ns.Tr(s)
  return t ~= s and (s .. " " .. t) or s
end
-- 0 : exactement le nom · 1 : son début · 2 : début d'un de ses mots · 3 : dedans · 4 : tous les mots tapés, ici ou dans
-- le texte autour (more) ; nil : rien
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
  if more then f = f .. " " .. ns.Fold(more) end
  for _, w in ipairs(words) do if not f:find(w, 1, true) then return nil end end
  return 4
end
-- Texte français, et sa traduction quand l'interface est en anglais : le meilleur des deux rangs
local function best(s, q, words, more)
  local r = rank(s, q, words, more)
  if ns.LANG ~= "en" then return r end
  local t = ns.Tr(s)
  local r2 = t ~= s and rank(t, q, words, more) or nil
  return r and r2 and math.min(r, r2) or r or r2
end
ns._FindRank = function(name, q, more)
  local words = {}
  q = ns.Fold(q)
  for w in q:gmatch("%S+") do words[#words + 1] = w end
  return rank(name, q, words, more)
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
SOURCES.page = { kind = "Page", run = function(q, words, put)
  local function add(key, name, short, tex)
    if not (PAGE_FUNCS[key] or (ns._PERSO_VIEWS[key] and PAGE_FUNCS.profs)) then return end
    local d = ns._NAV_DESC[key]
    put(best(name, q, words, both(short .. " " .. (d or "")) .. " " .. (PAGE_WORDS[key] or "")), { name = name, sub = d, icon = tex, open = function() ns:ShowHub(key) end })
  end
  for _, n in ipairs(PAGE_FUNCS.home and NAV or {}) do
    if n.views then
      -- Les pages réunies sous un même bouton du menu, une par une
      for _, v in ipairs(n.views) do add(v[1], v[2], n[2], v[3]) end
    elseif n[1] then add(n[1], n.title or n[2], n[2], n[3]) end
  end
  for _, n in ipairs(PAGE_FUNCS.guild and GUILD_NAV or {}) do
    for _, v in ipairs(n.views or (n[1] and n[1] ~= "settings" and { n }) or {}) do
      local name = v.title or v[2]
      put(best(name, q, words, both(n[2] .. " " .. v[2] .. " " .. (v.desc or "")) .. " guilde guild " .. (PAGE_WORDS[v[1]] or "")),
        { name = name, sub = v.desc, icon = v[3], kind = "Guilde", tie = 1, open = function() ns:ShowHub(v[1]) end })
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
      if id and not seen[id] and (f4 == "" or not fac or f4 == fac) then
        seen[id] = true
        world.quest[#world.quest + 1] = { qid = id, name = ns.QuestTitle(id, fr ~= "" and fr or nil), at = x }
      end
    end
  end
  return world
end
SOURCES.instance = { kind = "Donjon", run = function(q, words, put)
  if not PAGE_FUNCS.instances then return end
  for _, x in ipairs(worldIndex().inst) do
    put(best(x.name, q, words), { name = x.name, sub = x.sub, kind = x.raid and "Raid" or "Donjon", tie = x.soon and 1 or 0,
      icon = x.raid and "Interface\\Icons\\INV_Misc_Head_Dragon_01" or "Interface\\Icons\\INV_Misc_Key_10", open = function() openInstance(x.zid, "boss") end })
  end
end }
SOURCES.boss = { kind = "Boss", run = function(q, words, put)
  if not PAGE_FUNCS.instances then return end
  for _, b in ipairs(worldIndex().boss) do
    local r = rank(b.name, q, words) or (b.en and rank(b.en, q, words))
    if r then put(r, { name = b.name, sub = b.at.name, icon = "Interface\\Icons\\INV_Misc_Bone_Skull_02", tie = b.at.soon and 1 or 0, open = function() openInstance(b.at.zid, "boss", b.npc) end }) end
  end
end }
SOURCES.quest = { kind = "Quête", run = function(q, words, put)
  if not PAGE_FUNCS.instances then return end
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
  if not (PAGE_FUNCS.transmog and ns.TransmogSets) then return end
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
  if not (PAGE_FUNCS.guild and IsInGuild and IsInGuild()) then return end
  for name, g in pairs(ns:GuildRoster()) do
    put(rank(ns.ShortName(name), q, words), { name = ns.ShortName(name), sub = className(g.class) .. " · niveau " .. (g.level or "?") .. (g.online and " · en ligne" or ""),
      icon = classIcon(g.class), color = classColor(g.class), tie = g.online and 0 or 1, open = function() ns:ShowHub("g:members"); ns._GuildOpenSheet(name) end })
  end
end }
-- Objets : nom anglais de la base, et nom français de ceux que le jeu a déjà en mémoire (aucune demande au serveur)
SOURCES.item = { kind = "Objet", min = 3, run = function(q, words, put)
  if not PAGE_FUNCS.lookup then return end
  local GetInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo
  local cached = C_Item and C_Item.IsItemDataCachedByID
  local hits = {}
  for id, en in pairs(ns.ITEMS_NAME or {}) do
    local r
    if en:lower():find(words[1], 1, true) then
      r = rank(en, q, words)
      if r == 1 and ns.LANG ~= "en" then r = 2 end -- (nom anglais, pas celui qui s'affiche : après les noms affichés)
    end
    if GetInfo and (not cached or cached(id)) then
      local ok, fr = pcall(GetInfo, id)
      if ok and ns.isStr(fr) and fr ~= en then local r2 = rank(fr, q, words); if r2 and (not r or r2 < r) then r = r2 end end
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
local ORDER = { "page", "instance", "boss", "member", "setting", "recipe", "quest", "set", "item" }

-- Les meilleurs résultats, du plus proche au plus lointain. skip : sortes que la page affichée filtre déjà
function ns:FindAnything(text, skip, max)
  local q = strtrim(ns.Fold(text)):gsub("%s+", " ")
  if #q < 2 then return {} end
  local words, all, counts = {}, {}, {}
  for w in q:gmatch("%S+") do words[#words + 1] = w end
  for i, key in ipairs(ORDER) do
    local s = SOURCES[key]
    if not (skip and skip[key]) and #q >= (s.min or 2) then
      local ok, n = pcall(s.run, q, words, function(r, x)
        if not r then return end
        x._r, x._o, x.kind = r, i, x.kind or s.kind
        all[#all + 1] = x
      end)
      if ok then counts[key] = n elseif ns.LogError then pcall(ns.LogError, ns, n) end
    end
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
  return out, #all, counts.item or 0
end

---------------------------------------------------------------------------
-- La page affichée filtre-t-elle son contenu avec la recherche ? Les sortes qu'elle couvre, ou nil
---------------------------------------------------------------------------
local OWN = { settings = { setting = true }, lookup = { item = true }, bags = {} }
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
  P:SetFrameStrata("FULLSCREEN_DIALOG"); P:SetWidth(WIDTH); P:SetPoint("TOPRIGHT", sb, "BOTTOMRIGHT", 0, -6)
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
  if not P:IsShown() then world = nil end
  local own = ns._FindOwn()
  local list, _, items = ns:FindAnything(q, own, own and 4 or MAX)
  if own and #list == 0 then return P:Hide() end
  local n = 0
  for _, x in ipairs(list) do if x._o == #ORDER then n = n + 1 end end
  if items > n then
    list[#list + 1] = { name = "Voir les " .. items .. " objets", sub = "Dans « Tous les objets »", icon = "Interface\\Icons\\INV_Misc_Spyglass_02", kind = "", open = function() openFiltered("lookup", q) end }
  end
  local s = skin()
  P.q, P.own, P.moved, P.sel, P.list = q, own and true or false, false, own and 0 or 1, list
  P.box:SetColors(s.panel, s.border)
  P.head:SetText(#list == 0 and "Rien trouvé pour « " .. q .. " »." or (own and "Ailleurs dans FORGEVER" or "Résultats")); P.head:SetTextColor(rgb(s.muted))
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
