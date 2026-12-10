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

-- Page de la guilde
local hub
ns:ShowHub("g:crafts")
hub = WFOHubFrame
local v = rawget(hub, "craftView")
local function shown(r) return r and r._shown end
local function txt(f) return f and f._text or "" end
local function rows() local t = {}; for _, r in ipairs(v.rows) do if shown(r) and r.x then t[#t + 1] = r end end return t end
check("page affichée, sans erreur", v and shown(v) and shown(v.mid) and shown(v.right), hub.free and hub.free._text)
check("par défaut : recettes connues dans la guilde (Enchantement)", #rows() == 2, #rows())
local function rowOf(spell) for _, r in ipairs(rows()) do if r.x.e and r.x.e.spell == spell then return r end end end
check("ligne : l'effet sous le nom", rowOf(BRACER) and txt(rowOf(BRACER).sub):find("+9 Agilité", 1, true) ~= nil, rowOf(BRACER) and txt(rowOf(BRACER).sub))
ns:_ShowRecipe(BRACER)
local d = v.right
check("détail : la recette choisie", d.e == e)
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
hub.query = "agilite brassard"
ns:ShowHub("guild")
check("recherche par effet et nom, sans accents", #rows() == 0 or rowOf(BRACER) ~= nil)
hub.query = "agilite"
ns:ShowHub("guild")
check("recherche « agilite »", rowOf(BRACER) ~= nil, #rows())
ns.CraftItemName = function(id) return id == e.reag[1] and "Essence du test" or ("objet n° " .. id) end
for _, x in ipairs(ns:RecipeBook(333)) do x.hay = nil end
hub.query = "essence du test"
ns:ShowHub("guild")
check("recherche par composant", rowOf(BRACER) ~= nil, #rows())
hub.query = "zzzz"
ns:ShowHub("guild")
check("rien trouvé : le texte le dit", #rows() == 0 and txt(v.none):find("zzzz", 1, true) ~= nil and not shown(v.right), txt(v.none))
hub.query = nil

-- Page « Mon personnage »
ns:ShowHub("profs")
check("page Métiers de « Mon personnage » : toutes les recettes", shown(v.mid) and #rows() == 12, #rows())
ns.db.craftBook.perso.line = 333
ns:ShowHub("profs")
local first = v.rows[1].x.e.spell
v.mid._scripts.OnMouseWheel(v.mid, -1)
check("molette : la liste descend", v.rows[1].x.e.spell ~= first)
v.mid._scripts.OnMouseWheel(v.mid, 50)
check("molette : jamais au-dessus du début", v.rows[1].x.e.spell == first)
ns.db.craftBook.perso.sort = "cat"
ns:ShowHub("profs")
check("tri par catégorie : titres de section", v.rows[1].x.header ~= nil and txt(v.rows[1].head) ~= "", txt(v.rows[1].head))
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
    if i % 7 == 1 then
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
check("liste vidée : explication affichée", shown(v.list.empty) and #ns:CraftList() == 0)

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

-- Artisans de la guilde : effet et composants sur la ligne, clic = la recette
hub.gOpenT = { ["prof:Enchantement"] = true, ["rec:Orizine-Hurlesang:Enchantement"] = true }
local line
for _, r in ipairs(ns._GuildTabList("crafts")) do if r.spellID == BRACER then line = r end end
check("artisan : effet et composants de l'enchantement", line and line.sub:find("+9 Agilité", 1, true) and line.sub:find(e.reag[2] .. " × ", 1, true), line and line.sub)
ns:ShowHub("g:crafts")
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
ns:ShowHub("profs"); ns:_ShowRecipe(BRACER)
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

if fails > 0 then print("ÉCHEC", fails) os.exit(1) end
print("PAGE MÉTIERS OK")
