-- Montures et mascottes (27/12/2026, « tout mais 100 % pro et complet ») : la liste du jeu, celles qu'on possède,
-- d'où viennent les autres, ce qu'un marchand apprend à l'addon, la page et la recherche
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 45, faction = "Horde", name = "Test" }
local fails = 0
local function check(l, ok, v) print((ok and "OK     " or "ÉCHEC  ") .. l .. ((not ok and v ~= nil) and (" · " .. tostring(v)) or "")); if not ok then fails = fails + 1 end end
InCombatLockdown = function() return false end
GetLocale = function() return "frFR" end
C_Map.GetBestMapForUnit = function() return 1454 end
C_Map.GetMapInfo = function(m) return { name = "Carte " .. m, mapType = 3, parentMapID = 0 } end
C_Map.GetPlayerMapPosition = function() return { x = 0.412, y = 0.587 } end
IsInInstance = function() return false end
local ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); FireEvent("PLAYER_ENTERING_WORLD"); RunTimers()
local SAID, WENT = {}, {}
ns.Notice = function(m) SAID[#SAID + 1] = m end
ns.GoTo = function(map, x, y, label) WENT[#WENT + 1] = { map, x, y, label } return true end
ns:ShowHub("home"); RunTimers()
local hub = WFOHubFrame
local function find(k) for _, d in ipairs(hub.list or {}) do if d.key == k then return d end end end
local function header(t) for _, d in ipairs(hub.list or {}) do if d.header == t then return d end end end
local function L(kind) ns.CollectionForget(); return ns.CollectionList(kind) end
local function show() ns.CollectionForget(); ns:ShowHub("collection"); RunTimers() end
local V = ns._CollectionView

print("== 1) Les données")
local n, bad, withSrc, sides = 0, nil, 0, {}
for _, kind in ipairs({ "m", "p" }) do
  for id in pairs(kind == "m" and ns.COLLECTION_MOUNTS or ns.COLLECTION_PETS) do
    n = n + 1
    local e = ns.CollectionEntry(kind, id)
    if not (e and e.fr ~= "" and e.en ~= "" and e.spell and e.spell > 0 and e.price >= 0) then bad = kind .. id end
    if e and e.side then sides[e.side] = true end
    if e and #e.src > 0 then withSrc = withSrc + 1 end
    for _, s in ipairs(e and e.src or {}) do
      if s.kind == "v" or s.kind == "d" then
        if not (s.npc and ns.COLLECTION_NPC[s.npc] and (s.map and s.x > 0 and s.x <= 100 and s.y > 0 and s.y <= 100 or s.inst and ns.COLLECTION_INST[s.inst])) then bad = kind .. id end
        if s.kind == "d" and not (s.chance and s.chance > 0 and s.chance <= 100) then bad = kind .. id end
      elseif s.kind == "q" then if not (s.quest and s.quest > 0) then bad = kind .. id end
      elseif s.kind == "b" then if not (ns.COLLECTION_BOX[s.box] and s.chance > 0) then bad = kind .. id end
      else bad = kind .. id end
    end
  end
end
check("plus de 200 montures et mascottes, chacune se lit, chaque provenance a son lieu", n > 200 and bad == nil and withSrc > 100, tostring(bad) .. " / " .. n .. " / " .. withSrc)
check("les deux camps sont marqués", sides.A and sides.H and not sides[""])
local kodo = ns.CollectionEntry("m", 72)
check("Kodo brun : Horde, niveau 40, 20 pièces d'or, vendu à Mulgore", kodo and kodo.side == "H" and kodo.level == 40 and kodo.price == 200000 and kodo.src[1].kind == "v" and kodo.src[1].map == 1412, kodo and kodo.price)
local baron = ns.CollectionEntry("m", 69)
check("Destrier de la mort : butin du baron, à Stratholme", baron and baron.src[1].kind == "d" and baron.src[1].inst == 329 and ns.COLLECTION_INST[329]:find("Stratholme", 1, true) ~= nil)
check("numéro inconnu, valeur fausse : rien, pas d'erreur", ns.CollectionEntry("m", 999999) == nil and ns.CollectionEntry("x", 72) == nil and ns.CollectionEntry("m", "abc") == nil and ns.CollectionEntry("p") == nil)
check("les salles des officiers ont un vrai nom", ns.COLLECTION_INST[450] and ns.COLLECTION_INST[450]:find("Orgrimmar", 1, true) ~= nil)

print("== 2) Sans le journal du jeu : tout est montré, rien n'est dit possédé")
check("le jeu ne dit rien : la page le sait", ns.CollectionKnowsOwned("m") == false and ns.CollectionKnowsOwned("p") == false)
local list = L("m")
local byId = {}
for _, r in ipairs(list) do byId[r.id] = r end
check("montures de la Horde seulement, triées par nom", byId[72] and not byId[55] and byId[72].owned == nil and ns.Fold(list[1].name) <= ns.Fold(list[2].name), #list)
local where = ns.CollectionWhere(byId[72])
check("en une phrase : « Marchand : Harb Clawhoof (Carte 1412) »", where == "Marchand : Harb Clawhoof (Carte 1412)", where)
check("butin : le taux à la française", ns.CollectionWhere(byId[69]) == "Butin : Baron Rivendare (Stratholme) · 1 %", ns.CollectionWhere(byId[69]))
show()
check("page : titre, phrase qui dit que le jeu ne sait pas", hub.pageTitle:GetText() == "Montures et mascottes" and hub.pageSub:GetText():find("ne dit pas lesquelles", 1, true) ~= nil, hub.pageSub:GetText())
check("page : « Provenance connue », puis celles sans provenance, repliées", header("Provenance connue") ~= nil and header("Provenance pas encore connue") ~= nil and find("collu") ~= nil and header("Tes montures") == nil)

print("== 3) Avec le journal du jeu")
local OWNED, HIDDEN = { [72] = true }, { [73] = true }
C_MountJournal = {
  GetMountIDs = function() return { 72, 73, 69, 55, 4242 } end,
  GetMountInfoByID = function(id)
    if id == 4242 then return "Monture toute neuve", 1, 132261, false, true, 0, false, false, nil, false, false, id end
    local e = ns.CollectionEntry("m", id)
    if not e then return nil end
    return e.fr, e.spell, 132261, false, true, 0, false, e.side ~= nil, e.side == "H" and 0 or e.side == "A" and 1 or nil, HIDDEN[id] or false, OWNED[id] or false, id
  end,
  GetMountInfoExtraByID = function(id) return id == 72 and 14348 or 0, "", id == 4242 and "Promotion|nBoutique" or "", false, 230 end,
}
C_PetJournal = {
  GetPetInfoBySpeciesID = function(id)
    local e = ns.CollectionEntry("p", id)
    if not e then return nil end
    return e.fr, 132599, 1, e.creature, "", "", false, false, true, true, true, 901
  end,
  GetNumCollectedInfo = function(id) return id == 55 and 1 or 0, 3 end,
}
check("le jeu dit ce que tu possèdes", ns.CollectionKnowsOwned("m") and ns.CollectionKnowsOwned("p"))
list = L("m"); byId = {}
for _, r in ipairs(list) do byId[r.id] = r end
check("possédée d'après le jeu ; image et portrait du jeu", byId[72] and byId[72].owned == true and byId[72].icon == 132261 and byId[72].face == 14348 and byId[69].owned == false)
check("cachée par le jeu pour ce personnage : absente ; l'autre camp aussi", byId[73] == nil and byId[55] == nil)
check("une monture que les données ne connaissent pas : montrée quand même, avec ce que dit le jeu", byId[4242] and byId[4242].name == "Monture toute neuve" and ns.CollectionWhere(byId[4242]) == "Promotion Boutique", byId[4242] and ns.CollectionWhere(byId[4242]))
HIDDEN[73], OWNED[73] = true, true
list = L("m"); byId = {}
for _, r in ipairs(list) do byId[r.id] = r end
check("cachée mais possédée : montrée", byId[73] and byId[73].owned == true)
HIDDEN[73], OWNED[73] = nil, nil
show()
local sub = hub.pageSub:GetText()
check("page : « Tu as 1 des N montures de ton camp »", sub:find("^Tu as 1 des %d+ montures de ton camp") ~= nil, sub)
check("page : « À obtenir », « Tes montures (1) »", header("À obtenir") ~= nil and header("Tes montures") and header("Tes montures").count == 1)
local row = find("coll:m72")
check("ligne possédée : « Tu l'as » en vert", row and row.right == "Tu l'as" and row.face == 14348)
row = find("coll:m69")
check("ligne à obtenir : d'où elle vient", row and row.sub == "Butin : Baron Rivendare (Stratholme) · 1 %" and row.right == nil, row and row.sub)
row = find("coll:m71")
check("ligne vendue : son prix à droite", row and row.right and row.right:find("20", 1, true) ~= nil, row and row.right)
find("coll:m71").onClick(); RunTimers()
local src = find("colls:m71:1")
check("fiche : le marchand, « Repère », d'après Classic", src and src.title:find("^Marchand : Harb Clawhoof") and src.right == "Repère" and src.sub == "D'après Classic", src and src.title)
src.onClick()
check("… un clic pose le repère chez lui", #WENT == 1 and WENT[1][1] == 1412 and WENT[1][4] == "Harb Clawhoof" and #SAID == 1 and SAID[1]:find("Repère posé", 1, true) ~= nil)
local need = find("collp:m71")
check("fiche : prix et niveau demandé, atteint au niveau 45", need and need.title:find("^Prix : 20") and need.sub == "Il te faut : niveau 40" and need.right == "Tu peux", need and (need.title .. " / " .. tostring(need.sub)))
find("coll:m71").onClick(); RunTimers()
check("… un second clic referme la fiche", find("colls:m71:1") == nil)
find("coll:m69").onClick(); RunTimers()
src = find("colls:m69:1")
check("butin en donjon : pas de repère, le taux, d'après Classic", src and src.right == nil and src.onClick == nil and src.sub == "1 % de chances · D'après Classic", src and src.sub)
need = find("collp:m69")
check("… niveau 60 demandé : « Pas encore » au niveau 45", need and need.right == "Pas encore" and need.title == "Ce qu'il te faut", need and need.title)
V.open = nil
V.show = "have"; show()
check("filtre « Les tiennes » : rien d'autre", header("À obtenir") == nil and header("Tes montures") ~= nil and find("coll:m69") == nil)
V.show = "todo"; show()
check("filtre « À obtenir » : pas les tiennes", header("Tes montures") == nil and find("coll:m72") == nil and find("coll:m69") ~= nil)
V.show = "all"

print("== 4) Celles sans provenance, et ce qu'un marchand apprend")
show()
check("repliées : pas dans la liste", find("coll:m3037") == nil)
find("collu").onClick(); RunTimers()
row = find("coll:m3037")
check("dépliées : « Provenance pas encore connue »", row and row.sub == "Provenance pas encore connue", row and row.sub)
row.onClick(); RunTimers()
check("… sa fiche dit quoi faire, et donne le prix du jeu", find("colln:m3037") ~= nil and find("collp:m3037") and find("collp:m3037").title:find("^Prix : 20") ~= nil)
V.open = nil
UnitName = function(u) if u == "npc" then return "Marchande de kodos" end return "Test" end
local GOODS = { "|cffffffff|Hitem:275993::::::::60:::::|h[Kodo blanc]|h|r", "|cffffffff|Hitem:159::::::::60:::::|h[Eau]|h|r" }
GetMerchantNumItems = function() return #GOODS end
GetMerchantItemLink = function(i) return GOODS[i] end
C_MerchantFrame = { GetItemInfo = function(i) return { price = i == 1 and 180000 or 25, stackCount = 1, numAvailable = -1 } end }
check("marchand ouvert : la monture est notée, pas l'eau", ns.CollectionScanMerchant() == 1 and ns.db.collSeen[275993] and ns.db.collSeen[159] == nil)
local seen = ns.CollectionSeenAt(275993)
check("… chez qui, où, à quel prix", seen and seen.name == "Marchande de kodos" and seen.map == 1454 and seen.x == 41.2 and seen.y == 58.7 and seen.price == 180000, seen and seen.x)
show()
row = find("coll:m3037")
check("la monture passe dans « À obtenir » : « Vu en vente », au prix vu", row and row.sub == "Vu en vente : Marchande de kodos (Carte 1454)" and row.right:find("18", 1, true) ~= nil, row and row.sub)
row.onClick(); RunTimers()
src = find("colls:m3037:1")
check("… et sa fiche mène au marchand", src and src.right == "Repère" and src.sub == "Retenu quand tu as ouvert ce marchand")
WENT = {}; src.onClick()
check("… repère posé là où tu étais", #WENT == 1 and WENT[1][1] == 1454 and WENT[1][2] == 41.2)
V.open = nil
FireEvent("MERCHANT_SHOW"); RunTimers()
check("l'ouverture d'un marchand lance le relevé toute seule, sans erreur", ns.db.collSeen[275993] ~= nil)
UnitName = function(u) if u == "npc" then return nil end return "Test" end
ns.db.collSeen = nil
check("marchand sans nom lisible : rien de noté, pas d'erreur", ns.CollectionScanMerchant() == 0 and ns.db.collSeen == nil)
GetMerchantItemLink = function() error("boum") end
UnitName = function(u) return "X" end
check("le jeu échoue : rien, pas d'erreur", ns.CollectionScanMerchant() == 0)
ns.db.collSeen = { [275993] = "abîmé", [1] = { n = 5 } }
check("sauvegarde abîmée : ignorée", ns.CollectionSeenAt(275993) == nil and ns.CollectionSeenAt(1) == nil and ns.CollectionSeenAt(nil) == nil)
ns.db.collSeen = nil

print("== 5) Mascottes, quêtes, objets qui s'ouvrent, fabrication, notes")
V.kind = "p"; show()
sub = hub.pageSub:GetText()
check("page des mascottes : « Tu as 1 des N mascottes »", sub:find("^Tu as 1 des %d+ mascottes") ~= nil and header("Tes mascottes") and header("Tes mascottes").count == 1, sub)
row = find("coll:p55")
check("la tienne : « Tu l'as », portrait du jeu", row and row.right == "Tu l'as" and row.face == 901)
local quest, box, craft
for _, r in ipairs(L("p")) do
  for _, s in ipairs(ns.CollectionSources(r)) do
    if s.kind == "q" and not quest then quest = s end
    if s.kind == "b" and not box then box = s end
    if s.kind == "c" and not craft then craft = { r, s } end
  end
end
check("une mascotte de quête : « Quête : … »", quest and quest.label == "Quête" and quest.text ~= "", quest and quest.text)
check("une mascotte dans un objet qui s'ouvre : son nom et son taux", box and box.label == "Dans" and box.text ~= "" and box.chance > 0, box and box.text)
check("une mascotte qui se fabrique : métier et compétence", craft and craft[2].label == "Se fabrique" and craft[2].text:find("%d") ~= nil, craft and craft[2].text)
local jub
for _, r in ipairs(L("p")) do if r.id == 106 then jub = r end end
check("Jubelin : la phrase écrite à la main", jub and ns.CollectionWhere(jub) and ns.CollectionWhere(jub):find("Sombrelune", 1, true) ~= nil, jub and ns.CollectionWhere(jub))
for k in pairs(ns._CollectionNotes) do
  local kind, id = k:match("^(%a)(%d+)$")
  if not ns.CollectionEntry(kind, id) then check("note " .. k .. " : elle vise une entrée qui existe", false) end
end
V.kind = "m"

print("== 6) Recherche")
hub.searchBox:SetText("kodo gris"); hub.searchBox._scripts.OnEnterPressed(hub.searchBox); RunTimers()
local nRows = 0
for _, d in ipairs(hub.list or {}) do if d.key and d.key:find("^coll:m") then nRows = nRows + 1 end end
check("sur la page, la recherche filtre par nom", hub.page == "collection" and nRows >= 1 and nRows <= 3 and find("coll:m69") == nil, nRows)
hub.searchBox:SetText("zzzz"); hub.searchBox._scripts.OnEnterPressed(hub.searchBox); RunTimers()
check("rien à ce nom : une phrase le dit", #(hub.list or {}) == 0)
hub.searchBox:SetText(""); hub.searchBox._scripts.OnEnterPressed(hub.searchBox); RunTimers()
ns:ShowHub("home"); RunTimers()
hub.searchBox:SetText("Destrier de la mort"); hub.searchBox._scripts.OnEnterPressed(hub.searchBox); RunTimers()
-- (un seul résultat dans toute l'addon : la recherche y mène tout droit ; sinon sa ligne est dans les résultats)
if hub.page ~= "collection" then
  local hit
  for _, d in ipairs(hub.list or {}) do if d.title and d.title:find("Destrier de la mort", 1, true) then hit = d end end
  check("depuis une autre page : la monture est dans les résultats", hit ~= nil)
  if hit and hit.onClick then hit.onClick(); RunTimers() end
end
check("depuis une autre page : son nom mène à sa fiche, ouverte", hub.page == "collection" and find("coll:m69") ~= nil and find("colls:m69:1") ~= nil, hub.page)
hub.searchBox:SetText(""); hub.searchBox._scripts.OnEnterPressed(hub.searchBox); RunTimers()

print("== 6 bis) La liste est gardée quelques secondes")
local l1 = L("m")
check("deux demandes de suite : la même liste, le jeu n'est pas réinterrogé", ns.CollectionList("m") == l1)
FireEvent("NEW_MOUNT_ADDED", 71); RunTimers()
check("une monture apprise : la liste se refait", ns.CollectionList("m") ~= l1)
l1 = ns.CollectionList("m")
local t0 = GetTime
GetTime = function() return (t0 and t0() or 0) + 60 end
check("au bout de quelques secondes : refaite aussi", ns.CollectionList("m") ~= l1)
GetTime = t0

print("== 7) Interrupteur, anglais, pas d'achat ni d'invocation")
check("la page a son interrupteur, allumé au départ", ns.PageOn("collection") == true)
ns.db.hiddenPages = ns.db.hiddenPages or {}; ns.db.hiddenPages.collection = true
check("éteinte : plus de page, plus de relevé au marchand", ns.PageOn("collection") == false)
ns.db.hiddenPages.collection = nil
ns.LANG = "en"
local en = ns.CollectionWhere(byId[69])
check("en anglais : nom anglais, « 1% »", en == "Loot: Baron Rivendare (Stratholme) · 1%", en)
ns.LANG = "fr"
local code = io.open("FORGEVER/Collection.lua"):read("a") .. io.open("FORGEVER/HubCollection.lua"):read("a")
check("rien n'est invoqué ni acheté à ta place", not code:find("SummonByID", 1, true) and not code:find("BuyMerchantItem", 1, true) and not code:find("SummonPetByGUID", 1, true))
-- Montures d'une seule classe (captures du 31/12/2026 : un chasseur voyait « Cheval de guerre » et « Destrier ») : elles
-- ne sont proposées qu'à leur classe ; possédée, une monture reste toujours listée
do
  local function ids() local t = {}; ns.CollectionForget(); for _, r in ipairs(ns.CollectionList("m")) do t[r.id] = r end return t end
  local h = ids()
  check("chasseur : ni les montures du paladin ni celles du démoniste", not h[41] and not h[84] and not h[17] and not h[83])
  PLAYER.class = "PALADIN"
  local p = ids()
  check("paladin : les siennes, pas celles du démoniste", p[41] and p[84] and not p[17] and not p[83])
  PLAYER.class = "WARLOCK"
  local w = ids()
  check("démoniste : les siennes, pas celles du paladin", w[17] and w[83] and not w[41] and not w[84])
  PLAYER.class = "HUNTER"
  local n = 0
  for k, cls in pairs(ns._MountClass) do n = n + 1; if not ns.CollectionEntry("m", tonumber(k:sub(2))) then n = -99 end end
  check("les montures de classe existent dans les données (paladin de la Horde compris)", n == 6, n)
  ns.CollectionForget()
end
print(fails == 0 and "MONTURES ET MASCOTTES OK" or (fails .. " ÉCHEC(S)"))
os.exit(fails == 0 and 0 or 1)
