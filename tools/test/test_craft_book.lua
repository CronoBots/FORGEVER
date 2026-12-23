-- Page Métiers (RecipeBook.lua, HubMetiers.lua) : recettes avec leur effet et leurs composants, qui les connaît dans
-- la guilde, favoris et liste de courses (total des composants de plusieurs fabrications). Demande de la guilde du
-- 10/12/2026 : détail des enchantements, composants demandés, liste de courses.
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
CLOCK = 1000
function GetTime() return CLOCK end
table.insert(GUILD_ROSTER, { "Orizine-Hurlesang", "Membre", 3, 60, "", "Orgrimmar", "", "", true, 0, "MAGE" })
table.insert(GUILD_ROSTER, { "Akkaross-Hurlesang", "Membre", 3, 60, "", "Tanaris", "", "", false, 0, "WARRIOR" })
ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
local fails = 0
local function check(label, ok, why) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why) and (" · " .. tostring(why)) or "")); if not ok then fails = fails + 1 end end

-- Données : Brassards (Agilité excellente), sort 1248599
local BRACER = 1248599
local e = ns:RecipeBySpell(BRACER)
check("recette retrouvée par son sort", e and e.line == 333 and e.prof == "Enchantement")
check("composants de la recette lus dans les fichiers du jeu", e and #e.reag >= 4 and e.reag[2] > 0, e and table.concat(e.reag, ","))
local s, isEffect = ns:RecipeShort(e)
check("effet en clair : +9 Agilité", isEffect and s:find("+9 Agilité", 1, true) ~= nil, s)
check("paliers de couleur : apprise < jaune < vert < gris", e.y > 0 and e.y <= e.g and e.g <= e.gr, e.skill .. " " .. e.y .. " " .. e.g .. " " .. e.gr)
check("couleur : rouge avant, orange puis gris", ns.RecipeTier(e, e.skill - 1) == "red" and ns.RecipeTier(e, e.gr) == "grey")
local n = 0
for _, l in ipairs(ns.RECIPE_LINES) do local c = #ns:RecipeBook(l[1]); n = n + c; io.write(l[2], " ", c, " · ") end
print("total", n)
check("plus de 1 800 recettes pour un camp", n > 1800, n)
local noReag = 0
for _, l in ipairs(ns.RECIPE_LINES) do for _, x in ipairs(ns:RecipeBook(l[1])) do if #x.reag == 0 then noReag = noReag + 1 end end end
print("  sans composants :", noReag)

-- Demande de la guilde (10/12/2026) : chaque enchantement dit ce qu'il fait, même si le jeu n'a pas encore répondu
do
  local n, without, proc = 0, {}, 0
  for _, x in ipairs(ns:RecipeBook(333)) do
    if not x.item then
      n = n + 1
      local t, ok = ns:RecipeShort(x)
      if not ok then without[#without + 1] = x.spell elseif not t:find("%d") then proc = proc + 1 end
    end
  end
  check("effet connu pour chaque enchantement (" .. n .. ")", n > 150 and #without == 0, table.concat(without, " "))
  check("presque tous chiffrés", proc < n * 0.2, proc)
  -- Valeurs tirées du client : les mêmes que celles déjà connues de l'addon
  local bad = {}
  for spell, t in pairs(ns.ENCHANT_EFFECTS) do
    local ench = ns.EnchantBySpell(spell)
    local ok, own = pcall(ns.EnchantStatsText, ns, ench)
    local a, b = ench and ok and tostring(own), t:match("^[^|]*")
    if a and a ~= "" then
      local x, y, s1, s2 = {}, {}, 0, 0
      for v in a:gmatch("%d+") do s1 = s1 + v end
      for v in b:gmatch("%d+") do s2 = s2 + v end
      if s1 ~= s2 then bad[#bad + 1] = spell .. " " .. a .. " / " .. b end
    end
    if not t:match("^[^|]+|[^|]+$") or t:find("$", 1, true) then bad[#bad + 1] = spell .. " " .. t end
  end
  check("effets du client et de l'addon d'accord, en deux langues", #bad == 0, table.concat(bad, " ; "))
end

-- Guilde : Orizine (en ligne) et Akkaross (hors ligne) ont l'enchantement
local function member(who, class, recipes)
  CLOCK = CLOCK + 30
  ns:OnGuildMessage("WFOG", "1~P~" .. table.concat({ who, class, "Orc", 60, "Givre", "D", "60.0", "80", "", "000000000",
    string.rep("0", 21), "", time(), "3.9.3", "Enchantement:300:300" }, "^"), "GUILD", who)
  CLOCK = CLOCK + 30
  ns:OnGuildMessage("WFOG", "1~R~" .. who .. "^Enchantement^" .. recipes, "GUILD", who)
  CLOCK = CLOCK + 30
end
member("Orizine-Hurlesang", "MAGE", "s" .. BRACER .. ",s7418")
member("Akkaross-Hurlesang", "WARRIOR", "s" .. BRACER)
check("deux membres la connaissent", #ns:RecipeKnowers(e) == 2, #ns:RecipeKnowers(e))
check("liste de la guilde gardée tant que rien ne change", ns:GuildRecipeIndex() == ns:GuildRecipeIndex())
-- Vieille liste d'un métier que le membre n'a pas (15/12/2026 : un chasseur travailleur du cuir montré enchanteur,
-- 8 artisans pour 5 enchanteurs) : il n'est pas compté ; les artisans sont toujours parmi les membres du métier
CLOCK = CLOCK + 30
ns:OnGuildMessage("WFOG", "1~P~" .. table.concat({ "Drakotan-Hurlesang", "HUNTER", "Orc", 60, "Survie", "D", "60.0", "80", "",
  "000000000", string.rep("0", 21), "", time(), "3.9.3", "Travail du cuir:300:300" }, "^"), "GUILD", "Drakotan-Hurlesang")
local gdb = ns:GuildDB()
gdb.members["Drakotan-Hurlesang"].recipes = { Enchantement = "s" .. BRACER }
local function names(list) local t = {} for _, x in ipairs(list) do t[x.name or x] = true end return t end
local function same()
  local k, w = names(ns:RecipeKnowers(e)), names(ns:ProfessionMembers().Enchantement or {})
  for n in pairs(k) do if not w[n] then return false, n end end
  return true
end
check("liste d'un métier qu'il n'a pas : pas compté parmi les artisans", #ns:RecipeKnowers(e) == 2 and not names(ns:RecipeKnowers(e))["Drakotan-Hurlesang"])
check("les artisans sont parmi les membres du métier", same())
check("ni dans la recherche « qui peut fabriquer »", (function()
  for _, r in ipairs(ns:GuildCrafters("") or {}) do for _, n in ipairs(r.who or {}) do if n == "Drakotan-Hurlesang" then return false end end end
  return true end)())
-- Métier connu par l'annuaire du jeu : alors compté (des deux côtés)
gdb.gameProfs = { ["Drakotan-Hurlesang"] = { { n = "Enchantement", r = 300 } } }
check("métier vu dans l'annuaire du jeu : compté", #ns:RecipeKnowers(e) == 3 and same())
gdb.gameProfs = nil
gdb.members["Drakotan-Hurlesang"] = nil
check("membre parti : liste refaite", #ns:RecipeKnowers(e) == 2)

-- Page de la guilde
local hub
ns:ShowHub("g:crafts")
hub = WFOHubFrame
local v = rawget(hub, "craftView")
local function shown(r) return r and r._shown end
local function txt(f) return f and f._text or "" end
local function rows() local t = {}; for _, r in ipairs(v.rows) do if shown(r) and r.x and r.x.e then t[#t + 1] = r end end return t end
check("page affichée, sans erreur", v and shown(v) and shown(v.mid) and shown(v.right), hub.free and hub.free._text)
-- Rangement du jeu : les recettes connues dans la guilde d'abord, puis un séparateur et toutes les autres
do
  local data = ns._CraftBookRows(333, "all", "cat", "", false)
  local known, div, after, bad, last, head = 0, 0, 0, {}, nil, nil
  for _, x in ipairs(data.rows) do
    if x.divider then div = div + 1; last, head = nil, nil; if x.n ~= data.total - 2 then bad[#bad + 1] = "séparateur " .. x.n end
    elseif x.header then
      local o = x.header
      head = x; last = nil
    else
      if div == 0 then known = known + 1; if x.who == 0 then bad[#bad + 1] = "inconnue avant" end else after = after + 1; if x.who > 0 then bad[#bad + 1] = "connue après" end end
      if not head or head.header ~= ns.RecipeCategory(x.e) then bad[#bad + 1] = "titre " .. x.e.spell end
      if last and last.cat == x.e.cat and last.gr > 0 and x.e.gr > 0 and last.gr < x.e.gr then bad[#bad + 1] = "ordre " .. x.e.spell end
      last = x.e
    end
  end
  check("par défaut : les 2 recettes connues, un séparateur, puis toutes les autres", known == 2 and div == 1 and after == data.total - 2 and after > 200, known .. " " .. div .. " " .. after)
  check("rangées comme dans la fenêtre de métier du jeu", #bad == 0, table.concat(bad, " ; "):sub(1, 200))
  local order, prev = true, -1
  for _, x in ipairs(data.rows) do if x.divider then prev = -1 elseif x.e then local o = ns.RecipeCategoryOrder(x.e); if o < prev then order = false end; prev = o end end
  check("catégories dans l'ordre officiel", order)
  local a, b = v.rows[1], v.rows[2]
  check("page de la guilde : titre de catégorie, puis la recette", a.x.header and txt(a.head):find(a.x.header, 1, true) and b.x.e and b.x.who > 0, txt(a.head))
  -- Replier une catégorie, la déplier
  local n = #hub.craftView.rows
  a._scripts.OnClick(a, "LeftButton")
  check("clic sur un titre : catégorie repliée", v.rows[1].x.shut and not v.rows[2].x.e, txt(v.rows[1].head))
  v.rows[1]._scripts.OnClick(v.rows[1], "LeftButton")
  check("second clic : dépliée", not v.rows[1].x.shut and v.rows[2].x.e ~= nil)
end
-- Métiers à gauche : le nombre de membres de la guilde à droite du nom
local function navOf(name) for _, b in ipairs(v.nav) do if shown(b) and txt(b.name) == name then return b end end end
check("métier : nombre de membres à droite du nom", navOf("Enchantement") and txt(navOf("Enchantement").num) == "2" and shown(navOf("Enchantement").count), navOf("Enchantement") and txt(navOf("Enchantement").num))
check("métier que personne n'a : pas de nombre", navOf("Couture") and not shown(navOf("Couture").count))
local function rowOf(spell) for _, r in ipairs(rows()) do if r.x.e and r.x.e.spell == spell then return r end end end
check("ligne : l'effet sous le nom", rowOf(BRACER) and txt(rowOf(BRACER).sub):find("+9 Agilité", 1, true) ~= nil, rowOf(BRACER) and txt(rowOf(BRACER).sub))
-- À droite de la ligne, en toutes lettres (10/12/2026 : « à quoi sert le drapeau vert ? ») : qui sait la faire
do
  local r = rowOf(BRACER)
  local col
  r.who.SetTextColor = function(_, a, b, c) col = { a, b, c } end
  ns:ShowHub("guild")
  check("ligne : « 2 artisans », en vert quand l'un est en ligne", txt(r.who) == "2 artisans" and col[2] > col[1] and col[2] > col[3], txt(r.who))
  check("infobulle : leurs noms, ceux en ligne d'abord", ns._RecipeWhoLine(r.x):find("Orizine|r, Akkaross", 1, true) ~= nil, ns._RecipeWhoLine(r.x))
  local roster = { ["Akkaross-Hurlesang"] = { online = false } }
  local t, now = ns._RecipeWhoText({ mine = false, names = { "Akkaross-Hurlesang" } }, roster)
  check("un seul artisan, hors ligne : en gris", t == "1 artisan" and not now, t)
  t, now = ns._RecipeWhoText({ mine = true, names = { ns.GuildMe(), "Akkaross-Hurlesang" } }, roster)
  check("toi et un autre : « Toi + 1 »", t == "Toi + 1" and now == true, t)
  t = ns._RecipeWhoText({ mine = false, names = {} }, roster)
  check("personne : rien", t == "" and ns._RecipeWhoLine({ mine = false, names = {} }) == nil, t)
end
ns:_ShowRecipe(BRACER)
local d = v.right
check("détail : la recette choisie", d.e == e)
do
  local t = {}
  for _, l in ipairs(d.lines) do if shown(l) then t[#t + 1] = txt(l.k or l.label) .. " " .. txt(l.v or l.text or l.value) end end
  t = table.concat(t, " ; ")
  local x300
  for _, x in ipairs(ns:RecipeBook(333)) do if x.gr > 0 and x.gr <= x.skill and ns:RecipeOpen(x.r) then x300 = x break end end
  if x300 then
    ns:_ShowRecipe(x300.spell)
    local u = {}
    for _, l in ipairs(v.right.lines) do if shown(l) then u[#u + 1] = txt(l.k or l.label) .. txt(l.v or l.text or l.value) end end
    u = table.concat(u, " ; ")
    check("recette sans point à gagner : la fiche le dit", u:find("ne fait gagner aucun point", 1, true) and not u:find("jaune à", 1, true), u)
    ns:_ShowRecipe(BRACER)
  end
  check("fiche : compétence demandée, puis progression en clair", t:find(e.skill .. " pour l'apprendre", 1, true) and t:find("jaune à " .. e.y, 1, true) and t:find("grise à " .. e.gr, 1, true), t)
end
local comp = {}
for _, r in ipairs(d.compRows) do if shown(r) then comp[#comp + 1] = r.id .. " " .. txt(r.num) end end
check("détail : un cadre par composant, « possédé / demandé »", #comp == #e.reag / 2 and comp[1]:find("/ " .. e.reag[2], 1, true) ~= nil, table.concat(comp, " ; "))
local names = {}
for _, m in ipairs(d.members) do if shown(m) then names[#names + 1] = txt(m.name) .. (shown(m.say) and " [chuchoter]" or "") end end
check("membres : en ligne seulement, avec « Chuchoter »", #names == 1 and names[1]:find("Orizine", 1, true) and names[1]:find("chuchoter", 1, true), table.concat(names, " ; "))
check("membres : « + 1 hors ligne »", txt(d.guild.note):find("1 hors ligne", 1, true) ~= nil, txt(d.guild.note))
d.guild.off._scripts.OnClick(d.guild.off)
names = {}
for _, m in ipairs(d.members) do if shown(m) then names[#names + 1] = txt(m.name) end end
check("« Afficher hors ligne » : les deux membres", #names == 2, #names)

-- Chuchoter : message préparé, jamais envoyé
local TELL, INS, SAID = nil, nil, 0
ChatFrame_SendTell = function(w) TELL = w end
ChatEdit_GetActiveWindow = function() return { Insert = function(_, t) INS = t end } end
C_ChatInfo.SendChatMessage = function() SAID = SAID + 1 end
for _, m in ipairs(d.members) do if shown(m) and shown(m.say) then m.say._scripts.OnClick(m.say) end end
check("chuchoter : fenêtre de discussion ouverte sur le bon joueur, rien d'envoyé", TELL == "Orizine" and INS and SAID == 0, tostring(TELL) .. " " .. tostring(INS))

-- Recherche : effet, composant, et tous les métiers quand rien ne correspond dans celui affiché
hub.cbQuery = "agilite brassard"
ns:ShowHub("guild")
check("recherche par effet et nom, sans accents", #rows() == 0 or rowOf(BRACER) ~= nil)
hub.cbQuery = "agilite"
ns:ShowHub("guild")
check("recherche « agilite »", rowOf(BRACER) ~= nil, #rows())
check("le titre dit combien de recettes", txt(hub.pageSub):find("recettes? pour « agilite »") ~= nil, txt(hub.pageSub))
do
  local n, sum = nil, 0
  for _, b in ipairs(v.nav) do if shown(b) and shown(b.count) then if txt(b.name) == "Tous" then n = tonumber(txt(b.num)) else sum = sum + (tonumber(txt(b.num)) or 0) end end end
  check("à gauche : le nombre de recettes trouvées par métier, la somme est juste", n and n > 1 and sum == n, tostring(n) .. " " .. sum)
  check("la recherche de l'en-tête reste vide", (hub.query or "") == "" and hub.searchBox:GetText() == "", hub.searchBox:GetText())
  navOf("Enchantement")._scripts.OnClick(navOf("Enchantement"))
  check("d'un métier à l'autre : la recherche reste", hub.cbQuery == "agilite" and rowOf(BRACER) ~= nil, tostring(hub.cbQuery))
end
ns.CraftItemName = function(id) return id == e.reag[1] and "Essence du test" or ("objet n° " .. id) end
for _, x in ipairs(ns:RecipeBook(333)) do x.hay = nil end
hub.cbQuery = "essence du test"
ns:ShowHub("guild")
check("recherche par composant", rowOf(BRACER) ~= nil, #rows())
hub.cbQuery = "zzzz"
ns:ShowHub("guild")
check("rien trouvé : le texte le dit", #rows() == 0 and txt(v.none):find("zzzz", 1, true) ~= nil and not shown(v.right), txt(v.none))
hub.cbQuery = nil

-- Page « Mon personnage » (son propre cadre : la page de la guilde est plus large)
ns:ShowHub("profs")
check("un cadre par côté de la fenêtre", hub.craftView ~= v and not shown(v))
v = hub.craftView
check("page Métiers de « Mon personnage » : toutes les recettes", shown(v.mid) and shown(v.rows[12]) and #rows() >= 6, #rows())
check("« Mon personnage » : nombre de membres aussi", navOf("Enchantement") and txt(navOf("Enchantement").num) == "2")
ns.db.craftBook.perso.line = 333
ns:ShowHub("profs")
local first = v.rows[1].x
v.mid._scripts.OnMouseWheel(v.mid, -1)
check("molette : la liste descend", v.rows[1].x ~= first)
v.mid._scripts.OnMouseWheel(v.mid, 50)
check("molette : jamais au-dessus du début", v.rows[1].x == first)
check("rangement du jeu par défaut : les catégories, sans « Pas encore apprises » quand rien n'est appris", first.divider == nil and first.header ~= nil and txt(v.rows[1].head) ~= "", txt(v.rows[1].head))
ns.db.craftBook.perso.sort = "skill"
ns:ShowHub("profs")
check("tri par niveau de compétence : sans titres", v.rows[1].x.e and v.rows[12].x.e and v.rows[1].x.e.skill <= v.rows[12].x.e.skill)
ns.db.craftBook.perso.sort = "name"
ns:ShowHub("profs")
local a, b = ns:RecipeFold(v.rows[1].x.e), ns:RecipeFold(v.rows[2].x.e)
check("tri par nom", a <= b, a .. " / " .. b)
ns.db.craftBook.perso.sort = nil
ns.db.craftBook.perso.line = 0
local t0 = os.clock()
ns:ShowHub("profs")
print(string.format("  toutes les recettes : %.1f ms", (os.clock() - t0) * 1000))
t0 = os.clock()
ns:ShowHub("profs")
print(string.format("  2e affichage : %.1f ms", (os.clock() - t0) * 1000))
hub.cbQuery = "agilite"
t0 = os.clock()
ns:ShowHub("profs")
print(string.format("  recherche partout : %.1f ms, %d lignes", (os.clock() - t0) * 1000, #rows()))
hub.cbQuery = false

-- Favoris
ns:ToggleRecipeFavorite(e)
hub.profTab = "fav"
ns:ShowHub("profs")
check("favoris : la recette ajoutée", #rows() == 1 and rowOf(BRACER) ~= nil, #rows())
ns:ToggleRecipeFavorite(e)
ns:ShowHub("profs")
check("favori retiré : liste vide, expliquée", #rows() == 0 and txt(v.none) ~= "")

-- Chaque recette de chaque métier s'affiche (détail compris) sans erreur
local errs = 0
hub.profTab = "book"
for _, l in ipairs(ns.RECIPE_LINES) do
  for i, x in ipairs(ns:RecipeBook(l[1])) do
    if i % 7 == 1 and ns:RecipeOpen(x.r) then
      local ok, er = pcall(ns._ShowRecipe, ns, x.spell)
      if not ok or v.right.e ~= x or not shown(v.right) then errs = errs + 1; if errs < 4 then print("  ", l[2], x.spell, er, txt(hub.free)) end end
    end
  end
end
check("une recette sur sept de chaque métier ouverte sans erreur", errs == 0, errs)

-- Liste de courses : total de plusieurs fabrications
local OWN = { [e.reag[1]] = 1 }
C_Item.GetItemCount = function(id) return OWN[id] or 0 end
ns.AHPrice = function(_, id) return 100 end
ns.VendorPrice = function() return nil end
ns:CraftListAdd(BRACER, 2)
ns:CraftListAdd(BRACER, 1)
ns:CraftListAdd(7418, 2)
check("liste : quantités additionnées", ns:CraftListGet(BRACER) == 3 and #ns:CraftList() == 2)
local tot = ns:CraftListTotals()
local want = {}
for _, x in ipairs({ { e, 3 }, { ns:RecipeBySpell(7418), 2 } }) do for i = 1, #x[1].reag, 2 do want[x[1].reag[i]] = (want[x[1].reag[i]] or 0) + x[1].reag[i + 1] * x[2] end end
local same, cnt, cost = true, 0, 0
for id, q in pairs(want) do cnt = cnt + 1; cost = cost + math.max(0, q - (OWN[id] or 0)) * 100 end
for _, m in ipairs(tot.mats) do if want[m.id] ~= m.need or m.miss ~= m.need - (OWN[m.id] or 0) then same = false end end
check("total des composants juste, ce que tu as déduit", same and #tot.mats == cnt, #tot.mats .. "/" .. cnt)
check("coût de ce qu'il reste à acheter", tot.cost == cost, tot.cost .. " / " .. cost)
hub.profTab = "list"
ns:ShowHub("profs")
check("page « Liste de courses » affichée", shown(v.list) and not shown(v.mid) and shown(v.list.crafts[1]) and shown(v.list.mats[1]), txt(hub.free))
v.list.crafts[1].more._scripts.OnClick(v.list.crafts[1].more)
check("bouton + : une de plus", ns:CraftListGet(BRACER) == 4)
v.list.crafts[1].less._scripts.OnClick(v.list.crafts[1].less)
v.list.crafts[2].del._scripts.OnClick(v.list.crafts[2].del)
check("bouton × : retirée", #ns:CraftList() == 1 and ns:CraftListGet(BRACER) == 3)
local msgs = ns:CraftListMessages()
local long = 0
for _, m in ipairs(msgs) do long = math.max(long, #m) end
check("messages de discussion : 255 caractères au plus", #msgs >= 2 and long <= 255, #msgs .. " " .. long)
print("  " .. table.concat(msgs, "\n  "))
check("texte à copier", ns:CraftListText():find("3 x ", 1, true) ~= nil)
local SENTTO = {}
C_ChatInfo.SendChatMessage = function(m, ch, _, who) SENTTO[#SENTTO + 1] = ch .. ":" .. tostring(who) end
check("envoi à la guilde, à la demande", ns:SendCraftList("GUILD") and #SENTTO == #msgs and SENTTO[1] == "GUILD:nil", #SENTTO)
C_ChatInfo.InChatMessagingLockdown = function() return true end
check("discussion bloquée par le jeu : rien d'envoyé", not ns:SendCraftList("GUILD") and #SENTTO == #msgs)
C_ChatInfo.InChatMessagingLockdown = nil
-- 60 fabrications : la discussion serait noyée
for i, x in ipairs(ns:RecipeBook(197)) do if i <= 80 then ns:CraftListAdd(x.spell, 1) end end
check("liste trop longue pour la discussion : refusée", not ns:SendCraftList("GUILD") and #SENTTO == #msgs, #ns:CraftListMessages())
ns:ShowHub("profs")
v.list._scripts.OnMouseWheel(v.list, -3)
check("longue liste : défile", v.list.offC == 3, v.list.offC)
ns:CraftListClear()
ns:ShowHub("profs")
check("liste vidée : explication affichée", not shown(v) and #ns:CraftList() == 0 and hub.list[2].key == "shop:book")

-- Petite fenêtre de suivi : seulement ce qui manque, refaite quand les sacs changent
check("suivi : fermé par défaut", not ns:CraftTrackerShown())
ns:CraftListAdd(BRACER, 2)
ns:ToggleCraftTracker()
local tr = WFOCraftTracker
local function trRows() local t = {}; for _, r in ipairs(tr.rows) do if shown(r) then t[#t + 1] = r.id .. "=" .. txt(r.num) end end return t end
check("suivi : ouvert, une ligne par composant manquant", ns:CraftTrackerShown() and #trRows() == #e.reag / 2, table.concat(trRows(), " "))
for i = 1, #e.reag, 2 do OWN[e.reag[i]] = 50 end
FireEvent("BAG_UPDATE_DELAYED"); RunTimers()
check("suivi : tout ramassé, il le dit", #trRows() == 0 and txt(tr.foot):find("réunis", 1, true) ~= nil, txt(tr.foot))
OWN = {}
ns:CraftListSet(BRACER, 0)
check("suivi : liste vide, fenêtre fermée", not ns:CraftTrackerShown())
ns:ShowHub("gear")
ns:OpenCraftList()
check("suivi : le titre ouvre la liste de courses", hub.page == "profs" and shown(v.list))

-- Ce que la liste compte : tout, ce personnage, ou ses sacs
do
  local mat, BANK, ALT = e.reag[1], {}, {}
  OWN = { [mat] = 1 }; BANK[mat] = 2; ALT[mat] = 4
  C_Item.GetItemCount = function(id, bank) return (OWN[id] or 0) + (bank and (BANK[id] or 0) or 0) end
  local realCounts = ns.ItemCounts
  ns.ItemCounts = function(_, id) return { { who = "Autre-Perso", bags = ALT[id] or 0, bank = 0 } } end
  ns:CraftListAdd(BRACER, 10)
  local function miss() return ns:CraftListTotals().by[mat] end
  local need = miss().need
  check("au départ : sacs, banque et autres personnages", ns:Confort("listCount") == "all" and miss().miss == math.max(0, need - 7), miss().miss)
  ns:SetConfort("listCount", "char")
  check("ce personnage seulement", miss().miss == math.max(0, need - 3) and miss().others == 0, miss().miss)
  ns:SetConfort("listCount", "bags")
  check("ses sacs seulement", miss().miss == math.max(0, need - 1), miss().miss)
  ns:SetConfort("listCount", "all")
  ns.ItemCounts = realCounts; OWN = {}
  C_Item.GetItemCount = function(id) return OWN[id] or 0 end

  -- Infobulle : ce qu'il manque encore
  local lines = {}
  local fake = { AddDoubleLine = function(_, a, b) lines[#lines + 1] = tostring(a) .. " " .. tostring(b) end, AddLine = function(_, a) lines[#lines + 1] = tostring(a) end }
  local function tipFor(id) lines = {}; for _, f in ipairs(ns.TOOLTIP_EXTRA) do pcall(f, fake, id, nil, function() end) end return table.concat(lines, " / ") end
  check("infobulle : coupée au départ", not tipFor(mat):find("Liste de courses", 1, true))
  ns:SetConfort("listTip", true); CLOCK = CLOCK + 5
  check("infobulle : encore N", tipFor(mat):find("Liste de courses|r encore " .. miss().miss, 1, true), tipFor(mat))

  -- Chaque fabrication réussie baisse la liste
  local said; ns.Notice = function(t) said = t end
  ns:CraftListSet(BRACER, 2)
  FireEvent("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", BRACER)
  check("coupé au départ : la liste ne bouge pas", ns:CraftListGet(BRACER) == 2)
  ns:SetConfort("listCraftDone", true); RunTimers()
  FireEvent("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-2", BRACER)
  check("une fabrication : une de moins", ns:CraftListGet(BRACER) == 1)
  FireEvent("UNIT_SPELLCAST_SUCCEEDED", "party1", "Cast-3", BRACER)
  check("celle d'un autre ne compte pas", ns:CraftListGet(BRACER) == 1)
  FireEvent("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-4", BRACER)
  check("la dernière : retirée, et dit à l'écran", ns:CraftListGet(BRACER) == 0 and said and said:find("c'est fait", 1, true), said)

  -- Marchand ouvert qui vend un composant : un clic l'achète
  ns:CraftListAdd(BRACER, 2)
  local BOUGHT
  MerchantFrame = CreateFrame("Frame", "MerchantFrame"); MerchantFrame:Show()
  GetMerchantNumItems = function() return 1 end
  GetMerchantItemID = function() return mat end
  GetMoney = function() return 10000000 end
  C_MerchantFrame = { GetItemInfo = function() return { name = "Composant", price = 10, stackCount = 1, numAvailable = -1, isPurchasable = true, hasExtendedCost = false } end }
  BuyMerchantItem = function(i, n) BOUGHT = { i, n } end
  hub.profTab = "list"; ns:ShowHub("profs")
  local row; for _, r in ipairs(v.list.mats) do if shown(r) and r.id == mat then row = r end end
  check("le marchand en vend : dit sur la ligne", row and txt(row.sub):find("le marchand en vend", 1, true), row and txt(row.sub))
  row._scripts.OnClick(row, "LeftButton")
  check("clic : il achète ce qui manque", BOUGHT and BOUGHT[2] == math.min(20, miss().miss), BOUGHT and BOUGHT[2])
  MerchantFrame:Hide(); RunTimers()

  -- Fenêtre du métier ouverte, composants réunis : clic droit pour fabriquer
  for i = 1, #e.reag, 2 do OWN[e.reag[i]] = 50 end
  C_TradeSkillUI = C_TradeSkillUI or {}
  C_TradeSkillUI.IsTradeSkillReady = function() return true end
  C_TradeSkillUI.GetBaseProfessionInfo = function() return { professionID = e.line } end
  local made; C_TradeSkillUI.CraftRecipe = function(s, n) made = { s, n } end
  ns:ShowHub("profs")
  local cr = v.list.crafts[1]
  check("prête : clic droit pour fabriquer", cr.canMake == 2 and txt(cr.sub):find("clic droit", 1, true), txt(cr.sub))
  cr._scripts.OnClick(cr, "RightButton")
  check("clic droit : la fabrication part, au nombre de la liste", made and made[1] == BRACER and made[2] == 2)
  C_TradeSkillUI.IsTradeSkillReady = function() return false end
  OWN = {}
  ns:CraftListClear()

  -- Ce que tu sais faire toi-même (barres à fondre) : ajouté à la liste avec ses matières
  local smelt = ns.RecipeSpellOfItem(2840)
  local user
  for _, x in ipairs(ns:RecipeBook(164)) do for i = 1, #x.reag, 2 do if x.reag[i] == 2840 and not user then user = x end end end
  local realKnown = ns.RecipeKnown
  ns.RecipeKnown = function(self2, r, ...) if r.spell == smelt then return true end return realKnown(self2, r, ...) end
  ns:CraftListAdd(user.spell, 1)
  ns:ShowHub("profs")
  local bar; for _, r in ipairs(v.list.mats) do if shown(r) and r.id == 2840 then bar = r end end
  check("barre qui manque : tu sais la faire, avec quoi", smelt and bar and txt(bar.sub):find("tu sais le faire", 1, true), bar and txt(bar.sub))
  check("bouton « + Ce que je sais faire »", shown(v.list.subs))
  v.list.subs._scripts.OnClick(v.list.subs)
  check("la fonte rejoint la liste", ns:CraftListGet(smelt) >= 1, ns:CraftListGet(smelt))
  ns.RecipeKnown = realKnown
  ns:CraftListClear()
end

-- Artisans de la guilde : effet et composants sur la ligne, clic = la recette
hub.gOpenT = { ["prof:Enchantement"] = true, ["rec:Orizine-Hurlesang:Enchantement"] = true }
local line
for _, r in ipairs(ns._GuildTabList("crafts")) do if r.spellID == BRACER then line = r end end
check("artisan : effet et composants de l'enchantement", line and line.sub:find("+9 Agilité", 1, true) and line.sub:find(e.reag[2] .. " × ", 1, true), line and line.sub)
ns:ShowHub("g:crafts"); v = hub.craftView
line.onClick()
check("artisan : clic, la recette s'ouvre", hub.page == "guild" and shown(v.mid) and v.right.e == e)

-- Les autres onglets restent affichés à droite des métiers
for _, t in ipairs({ "learn", "cost", "cd" }) do
  hub.profTab = t
  ns:ShowHub("profs")
  check("onglet « " .. t .. " » sans erreur", not txt(hub.free):find("pas pu s'afficher", 1, true) and not (shown(v) and shown(v.mid)), txt(hub.free))
end
ns:ShowHub("gear")
check("autre page : la page Métiers est cachée", not shown(v))
-- Titre de la page : le métier et son icône ; ailleurs, le titre reprend sa place
ns:ShowHub("profs"); ns:_ShowRecipe(BRACER); v = hub.craftView
check("titre : le métier et ce qui est montré, avec son icône", txt(hub.pageTitle):find("^Enchantement · ") ~= nil and shown(hub.lineIcon), txt(hub.pageTitle))
ns:ShowHub("gear"); check("autre page : plus d'icône", not shown(hub.lineIcon))
do
  local old = e.name
  for _, x in ipairs({ { "Ench. d'arme (Essai)", "Arme (Essai)" }, { "Enchantement d’arme (Essai)", "Arme (Essai)" }, { "Ench. de bottes (Essai)", "Bottes (Essai)" } }) do
    e.name = x[1]; ns:ShowHub("profs"); ns:_ShowRecipe(BRACER)
    local r = rowOf(BRACER)
    check("nom court : " .. x[1] .. " → " .. x[2], r and txt(r.name) == x[2], r and txt(r.name))
  end
  e.name = old
end

-- Comment obtenir une recette : créature, boss ou vendeur précis, avec un repère sur la carte quand on sait où
do
  local function src(spell) local t = {}; for _, l in ipairs(ns:RecipeSources(ns:RecipeBySpell(spell))) do t[#t + 1] = l[1] .. "=" .. l[2] end return table.concat(t, " | ") end
  check("source : boss nommé", src(9064):find("Boss=Jergosh l'Invocateur", 1, true) ~= nil, src(9064))
  check("source : vendeur nommé, avec sa position", src(13536):find("Vendeur=Kulwia · .+ %(45, 59%)") ~= nil, src(13536))
  check("source : contenant en français", src(26416):find("Contenant=Recettes des petites comètes", 1, true) ~= nil, src(26416))
  check("source en deux mots, pour la liste", ns:RecipeShortSource(ns:RecipeBySpell(13536)):find("^Vendeur : Kulwia") ~= nil, ns:RecipeShortSource(ns:RecipeBySpell(13536)))
  C_TradeSkillUI = C_TradeSkillUI or {}
  local old = C_TradeSkillUI.GetRecipeSourceText
  C_TradeSkillUI.GetRecipeSourceText = function() return "|cFFFFD200Vendeur :|r Essai|n|cFFFFD200Zone :|r Durotar" end
  check("source inconnue de l'addon : celle que donne le jeu", src(1217189) == "Source=Vendeur : Essai · Zone : Durotar", src(1217189))
  C_TradeSkillUI.GetRecipeSourceText = old
  check("sinon, l'addon le dit", src(1217189) == "Source=pas encore connue sur Forever", src(1217189))
  check("plan du campement : son boss", src(1263071):find("^Boss=") ~= nil, src(1263071))
  check("maître et quête sans livre", src(18629):find("^Maître=") ~= nil and src(22815):find("^Quête=") ~= nil, src(18629) .. " / " .. src(22815))
  local none, all, vague, long = 0, 0, {}, 0
  for _, l in ipairs(ns.RECIPE_LINES) do for _, x in ipairs(ns:RecipeBook(l[1])) do
    all = all + 1
    local s = ns:RecipeSources(x)
    long = math.max(long, #s)
    if s[1][1] == "Source" then none = none + 1 end
    if #s == 0 or not ns.isStr(ns:RecipeShortSource(x)) then vague[#vague + 1] = x.spell end
    for _, k in ipairs(s) do if k[2] == "monstres et boss" then vague[#vague + 1] = x.spell end end
  end end
  print("  sans source :", none, "sur", all, " vagues :", #vague)
  check("plus de 95 % des recettes disent où les trouver", none < all * 0.05 and #vague < all * 0.04, none .. " " .. #vague)
  check("jamais plus d'une douzaine de lignes", long <= 12, long)
  -- Fiche d'une recette que personne n'a : qui pourrait l'apprendre, puis comment l'obtenir
  ns:ShowHub("g:crafts"); v = hub.craftView; ns:_ShowRecipe(13536)
  local d = v.right
  check("personne ne l'a : la fiche le dit et cite qui peut l'apprendre", txt(d.guild.note):find("Personne ne la connaît encore", 1, true) and txt(d.guild.note):find("Orizine (300)", 1, true), txt(d.guild.note))
  local way
  for _, l in ipairs(d.lines) do if shown(l) and l.way then way = l end end
  local W, P = nil, C_Map.SetUserWaypoint
  C_Map.SetUserWaypoint = function(p) W = p end
  UiMapPoint = UiMapPoint or { CreateFromCoordinates = function(m, x, y) return { m, x, y } end }
  if way then way._scripts.OnClick(way) end
  C_Map.SetUserWaypoint = P
  check("clic sur le vendeur : repère sur la carte", way and W ~= nil)
  local r = rowOf(13536)
  check("ligne : où la trouver, l'icône estompée", r and txt(r.sub):find("Vendeur : Kulwia", 1, true) ~= nil, r and txt(r.sub))
end
-- Seulement ce qu'on peut obtenir aujourd'hui sur Forever
do
  local price = ns.AHPrice
  ns.AHPrice = function() return nil end
  local function listed(line)
    local t = {}
    for _, x in ipairs(ns._CraftBookRows(line, "all", "skill", "", false).rows) do t[x.e.spell] = x end
    return t
  end
  local ench, tail = listed(333), listed(197)
  check("recettes d'Ahn'Qiraj et du Cœur du Magma : cachées tant que les raids sont fermés", not ench[25084] and not tail[22759])
  -- (puissance des sorts, 18259 : tombe aussi sur les monstres d'Hyjal et des Profondeurs des Saisons, Wowhead Forever le 20/12/2026)
  check("recette du Cœur du Magma qui tombe aussi à Hyjal : montrée", ench[22749] ~= nil)
  check("réputation Zandalar : cachée avec Zul'Gurub", not ench[25129] and not listed(171)[24368])
  check("restes d'anciennes saisons : cachés", not tail[1224610] and not listed(202)[1226213] and not ench[448624])
  check("recettes des maîtres, vendeurs et du monde : gardées", ench[13898] and tail[18405] and listed(129)[18629] and ench[1306520] ~= nil)
  local open, bad = 0, {}
  for _, l in ipairs(ns.RECIPE_LINES) do for s in pairs(listed(l[1])) do
    open = open + 1
    local e = ns:RecipeBySpell(s)
    if ns:RecipeOpen(e.r) and ns:RecipeSources(e)[1][1] == "Source" then bad[#bad + 1] = s end
  end end
  print("  recettes disponibles :", open)
  check("chaque recette montrée a une source connue", open > 1900 and open < 2100 and #bad == 0, open .. " / " .. table.concat(bad, " "))
  -- Connue d'un membre : la preuve qu'elle existe
  local who = "Orizine-Hurlesang"
  local idx = ns:GuildRecipeIndex()
  idx.s25084 = { who }
  check("connue d'un membre de la guilde : montrée", listed(333)[25084] ~= nil)
  idx.s25084 = nil
  -- Le raid ouvre : ses recettes reviennent d'elles-mêmes
  ns.INSTANCE_OPEN[3428] = "2026-01-01"
  local r = ns:RecipeBySpell(25084).r
  r.openDay = nil
  check("raid ouvert : sa recette revient", listed(333)[25084] ~= nil)
  ns.INSTANCE_OPEN[3428] = nil; r.openDay = nil
  check("raid fermé : elle repart", listed(333)[25084] == nil)
  local plan = ns:ProfessionPlan({ name = "Enchantement", skillLine = 333, rank = 300, max = 300 }, 25)
  local found
  for _, k in ipairs({ "now", "soon", "elsewhere", "locked" }) do for _, x in ipairs(plan[k]) do if x.spell == 25084 or x.spell == 25129 then found = x.spell end end end
  check("« À apprendre » ne les propose pas non plus", not found and plan.total < 227, plan.total)
  local book = ns:RecipeBySpell(1250143).r.teach
  check("sans source connue : cachée", not listed(185)[1250143])
  ns.AHPrice = function(_, id) return id == book and 5000 or nil end
  check("son livre vu à l'hôtel des ventes : montrée", listed(185)[1250143] ~= nil)
  ns.AHPrice = price
end
-- Description d'un objet : le texte de son infobulle, sans le nom ni le prix
do
  local G = C_TooltipInfo.GetItemByID
  C_TooltipInfo.GetItemByID = function() return { lines = { { leftText = "Nom" }, { leftText = "Tête", rightText = "Mailles" }, { leftText = "Équipé : essai", leftColor = { r = 0, g = 1, b = 0 } } } } end
  ns:ShowHub("profs"); v = hub.craftView; ns:_ShowRecipe(25124)
  local t = txt(v.right.effect.body)
  check("description : l'infobulle du jeu, sans le nom", t:find("Tête · Mailles", 1, true) and t:find("|cff00ff00Équipé : essai|r", 1, true) and not t:find("Nom", 1, true), t)
  C_TooltipInfo.GetItemByID = G
  ns:_ShowRecipe(25124)
  check("sans réponse du jeu : pas d'erreur", shown(v.right))
end

-- Vraies images (demande du 10/12/2026) : objet créé, sinon sort de l'enchantement ; jamais l'image du métier à la place
do
  C_Spell = C_Spell or {}
  local I, S, hole = C_Item.GetItemIconByID, C_Spell.GetSpellTexture, {}
  C_Item.GetItemIconByID = function(id) if hole[id] then return 134400 end return 1000000 + id end
  C_Spell.GetSpellTexture = function(id) if hole[-id] then return nil end return 9000000 + id end
  local all, bad, ench = 0, {}, 0
  for _, l in ipairs(ns.RECIPE_LINES) do
    for _, x in ipairs(ns:RecipeBook(l[1])) do
      all, x.icon = all + 1, nil
      if not x.item then ench = ench + 1 end
      if ns:RecipeIcon(x) ~= (x.item and 1000000 + x.item or 9000000 + x.spell) then bad[#bad + 1] = x.spell end
    end
  end
  check("chaque recette a sa propre image (" .. all .. ", dont " .. ench .. " sans objet)", all > 1800 and ench > 150 and #bad == 0, table.concat(bad, " "):sub(1, 200))
  local tot, miss = ns:CheckRecipeIcons()
  check("contrôle en jeu : recettes et composants, rien ne manque", tot > all and #miss == 0, tot .. " " .. table.concat(miss, " "):sub(1, 200))
  local p = ns:RecipeBySpell(25124)
  check("recette d'un objet, pour l'essai", p and p.item ~= nil)
  hole[p.item], p.icon = true, nil
  check("image de l'objet pas encore donnée : celle du sort, pas de « ? »", ns:RecipeIcon(p) == 9000000 + p.spell and not p.icon)
  hole[-p.spell] = true
  check("ni l'une ni l'autre : celle du métier", ns:RecipeIcon(p) == ns.RecipeLineIcon(333))
  local _, miss2 = ns:CheckRecipeIcons()
  check("contrôle en jeu : celle qui manque est citée", miss2[1] == "s" .. p.spell, table.concat(miss2, " "):sub(1, 200))
  hole = {}
  check("donnée ensuite : la bonne image", ns:RecipeIcon(p) == 1000000 + p.item and p.icon ~= nil)
  ns:ShowHub("g:crafts"); v = hub.craftView
  local function spy(t) t.vu, t.alpha = nil, 1; t.SetTexture = function(o, x) o.vu = x end; t.SetAlpha = function(o, a) o.alpha = a end end
  for _, r in ipairs(v.rows) do spy(r.icon) end
  spy(v.right.icon.tex)
  ns:_ShowRecipe(BRACER)
  local r, want = rowOf(BRACER), 9000000 + BRACER
  check("liste et fiche : l'image de l'enchantement", r and r.icon.vu == want and v.right.icon.tex.vu == want, r and (tostring(r.icon.vu) .. " " .. tostring(v.right.icon.tex.vu)))
  local pale = 0
  for _, l in ipairs(v.rows) do if l.icon.alpha ~= 1 then pale = pale + 1 end end
  check("images en pleine couleur, recettes inconnues de la guilde comprises", pale == 0, pale)
  C_Item.GetItemIconByID, C_Spell.GetSpellTexture = I, S
end

-- Sources précises : niveau des monstres, boss, vendeur de l'autre camp (What's Training? v12, Method)
do
  local function short(id) local e = ns:RecipeBySpell(id) return e and ns:RecipeShortSource(e) or "absente" end
  local function has(id, want)
    for _, x in ipairs(ns:RecipeSources(ns:RecipeBySpell(id))) do if (x[1] .. " " .. x[2]):find(want, 1, true) then return true end end
  end
  check("butin du monde : le niveau des monstres", short(17563) == "Butin rare : monstres de niveau 45 à 60", short(17563))
  check("butin d'une seule zone : la zone avec", short(8240):find("^Butin rare : monstres de niveau 10 à 25 · "), short(8240))
  check("deux zones : les deux niveaux", short(2548):find("niveau 10 à 20 · .*, niveau 14 à 24 · "), short(2548))
  check("un boss la laisse : lui d'abord", short(18449):find("^Boss : Gyth"), short(18449))
  check("Profondeurs des Saisons : monstres du raid", short(1306533):find("^Butin : monstres · "), short(1306533))
  check("vendeur ajouté (Aendel Windspear)", short(1297126):find("^Vendeur : Aendel Windspear"), short(1297126))
  local side = UnitFactionGroup("player") == "Horde" and "Alliance" or "Horde"
  local other = side == "Alliance" and 6415 or 15935 -- (1292945 : Aisarra Noctepré vend aux deux camps depuis What's Training 12.1.0)
  check("vendeur de l'autre camp : dit clairement", short(other):find("^Vendeur côté " .. side .. " : "), short(other))
  check("fiche : la même chose", has(other, "Vendeur côté " .. side))
  local vague, all = 0, 0
  for _, l in ipairs(ns.RECIPE_LINES) do
    for _, x in ipairs(ns:RecipeBook(l[1])) do
      if x.r and ns:RecipeOpen(x.r) then
        all = all + 1
        if ns:RecipeShortSource(x) == "Source pas encore connue" then vague = vague + 1 end
      end
    end
  end
  check("aucune recette sans source (" .. all .. ")", all > 1800 and vague == 0, vague)
end

if fails > 0 then print("ÉCHEC", fails) os.exit(1) end
print("PAGE MÉTIERS OK")
