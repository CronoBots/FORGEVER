-- Mon personnage › Transmogrification : les sets d'objets de Forever essayés sur le personnage en 3D.
-- Sur Forever, la garde-robe du jeu ne montre que ce qui est déjà collecté (interface de Blizzard,
-- Blizzard_Collections/Camelot/Blizzard_Wardrobe.lua : SetUncollectedShown(false)) : C_TransmogSets ne donnait
-- qu'un set en jeu. Les sets viennent donc de la base d'objets de l'addon (numéro d'ensemble de chaque objet,
-- fichiers du jeu via WoWSims Forever) ; nom et apparences collectées : fonctions documentées du client Forever.
--  - les sets de tous les types d'armure que ta classe peut porter, de ton camp, sans pièce d'une autre classe ;
--  - seules les pièces visibles (pas de bague, collier ni bijou) ; de la tête aux pieds, puis les armes ;
--  - regroupés par type d'armure (du plus lourd au plus léger), puis raid, donjon, JcJ… ;
--  - règle du matériau : chaque pièce dit si tu portes le même type d'armure à son emplacement (✗ sinon) ;
--  - clic : le personnage du cadre essaie le set (liens d'objets), nouvel essai si le jeu n'a pas encore l'objet ;
--  - filtres Tous / Collectés / À collecter, choix par type, recherche ;
--  - aucune lecture de C_TransmogSets.
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
local fails = 0
local function check(label, ok) print((ok and "OK     " or "ÉCHEC  ") .. label); if not ok then fails = fails + 1 end end
local function clean(s) return (tostring(s or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end

-- La garde-robe des sets du jeu ne doit plus être lue
local setsRead = 0
C_TransmogSets = setmetatable({}, { __index = function() setsRead = setsRead + 1 end })
-- Noms des sets dans la langue du jeu (C_Item.GetItemSetInfo) ; apparences collectées (PlayerHasTransmog)
local NAMES = { [186] = "Armure de traqueur des bêtes", [187] = "Les Éléments", [181] = "Atours du magistère", [184] = "Armure d'ombre-ruse" }
C_Item.GetItemSetInfo = function(id) return NAMES[id] end
local HAVE = { [16677] = true, [16675] = true, [11726] = true, [11728] = true, [11729] = true, [11730] = true, [11731] = true, [277117] = true }
C_TransmogCollection = { PlayerHasTransmog = function(id) return HAVE[id] == true end }
-- Ce que porte le personnage : rien sur la tête, tunique en tissu (1486), gants et bottes en mailles du set 186
EQUIPPED[5], EQUIPPED[10], EQUIPPED[8] = "item:1486", "item:16676", "item:16675"

-- Modèle 3D : ce qu'on lui demande
local LOG = {}
local PENDING = {}
MockFrame.SetUnit = function(self, u) LOG[#LOG + 1] = "unit:" .. u end
MockFrame.Undress = function(self) LOG[#LOG + 1] = "undress" end
MockFrame.TryOn = function(self, x)
  LOG[#LOG + 1] = "try:" .. tostring(x)
  if PENDING[x] then PENDING[x] = nil; return 3 end -- Enum.ItemTryOnReason.DataPending
  return 0
end
local function tries() local t = {} for _, l in ipairs(LOG) do if l:find("^try:") then t[#t + 1] = l:sub(5) end end return table.concat(t, ",") end
-- Dessin des emplacements vides : celui du jeu (C_PaperDollInfo.GetInventorySlotInfo, fiche du personnage de Forever)
C_PaperDollInfo = { GetInventorySlotInfo = function(name) return 1, "tex:" .. name, false end }
-- Largeur d'un texte (6 px par caractère) et ancres posées, pour la place des noms dans les listes
MockFrame.GetStringWidth = function(self) return #(self._text or "") * 6 end
MockFrame.SetTexture = function(self, t) rawset(self, "_tex", t); return true end
MockFrame.SetPoint = function(self, point, a, b, c, d)
  local pts = rawget(self, "_pts") or {}; rawset(self, "_pts", pts)
  pts[point] = { a, b, c, d }
  return self
end

ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()

-- 1) Sets proposés, vérifiés sur toute la base
local sets = ns.TransmogSets()
local byId = {}
for _, s in ipairs(sets) do byId[s.id] = s end
print("   " .. #sets .. " sets proposés au chasseur horde")
check("des dizaines de sets tirés de la base (" .. #sets .. ")", #sets >= 40)
check("Traqueur des bêtes (mailles), Éléments (mailles, sans restriction de classe), Magistère (tissu), Ombre-ruse (cuir)",
  byId[186] and byId[187] and byId[181] and byId[184] and byId[186].armor == 3 and byId[181].armor == 1 and byId[184].armor == 2)
check("écartés : Vaillance (plaques), set JcJ du mage (classe), Dal'Rend (armes seules), set du voleur (classe)",
  not byId[189] and not byId[343] and not byId[41] and not byId[221])
local okAll, bad = true, ""
local INVIS = { INVTYPE_FINGER = true, INVTYPE_NECK = true, INVTYPE_TRINKET = true, INVTYPE_RELIC = true }
for _, s in ipairs(sets) do
  if not ns.ARMOR_OK.HUNTER[s.armor] then okAll = false; bad = bad .. " armure:" .. s.id end
  for _, id in ipairs((function() local t = {} for _, p in ipairs(s.pieces) do t[#t + 1] = p.itemID end return t end)()) do
    local d = ns.LookItem(id)
    if not ns.ClassAllowed(d, "HUNTER") then okAll = false; bad = bad .. " classe:" .. id end
    if d.fac == 1 then okAll = false; bad = bad .. " alliance:" .. id end
    if INVIS[d.loc] then okAll = false; bad = bad .. " invisible:" .. id end
  end
end
check("chaque set : armure portable, pièces permises au chasseur, pas d'objet de l'Alliance, que des pièces visibles" .. bad, okAll)
local order, prev = true, nil
local KIND = { Raid = 1, Donjon = 2, JcJ = 3, ["Réputation"] = 4, Artisanat = 5, ["Quête"] = 6, Vendeur = 7, Butin = 8 }
for _, s in ipairs(sets) do
  if prev and (prev.armor < s.armor or (prev.armor == s.armor and (KIND[prev.label or ""] or 9) > (KIND[s.label or ""] or 9))) then order = false end
  prev = s
end
check("ordre : mailles, cuir, tissu ; dans un type, raid, donjon, JcJ…", order and sets[1].armor == 3 and sets[#sets].armor == 1)
local s1 = byId[186]
local seq = {}
for _, p in ipairs(s1.pieces) do seq[#seq + 1] = p.itemID end
check("pièces de la tête aux pieds (" .. table.concat(seq, ",") .. ")", table.concat(seq, ",") == "16677,16679,16674,16681,16676,16680,16678,16675")
check("apparences collectées : 2 / 8 ; nom du jeu", s1.have == 2 and s1.total == 8 and s1.name == "Armure de traqueur des bêtes")
check("set sans nom du jeu : « Set n° … »", byId[1] and byId[1].name == "Set n° 1")
check("groupe du set : Donjon", s1.label == "Donjon")
check("garde-robe des sets du jeu jamais lue", setsRead == 0)
local keys = {}
for _, k in ipairs(ns.NavPageKeys()) do keys[k] = true end
check("menu : page « Transmogrification »", keys.transmog)

-- Palier 1 : raid et artisanat donnent la même apparence (signalé le 11/12/2026 : « 0 / 10 » et des pièces en double)
do
  local t1 = byId[2101]
  local twins, both = 0, false
  for _, p in ipairs(t1 and t1.pieces or {}) do if p.all then twins = twins + 1; both = both or (#p.all == 2 and p.itemID == p.all[1].itemID and p.all[1].ilvl >= p.all[2].ilvl) end end
  check("palier 1 : 6 pièces, 4 en deux versions, la meilleure d'abord", t1 and t1.total == 6 and twins == 4 and both, t1 and t1.total)
  local dup = ""
  for _, s in ipairs(sets) do
    local seen = {}
    for _, p in ipairs(s.pieces) do if not s.look and p.order < 20 and seen[p.order] then dup = dup .. " " .. tostring(s.id) end seen[p.order] = true end
  end
  check("aucun set officiel avec deux pièces au même emplacement" .. dup, dup == "")
  HAVE[273900] = true; ns.InvalidateTransmog()
  for _, s in ipairs(ns.TransmogSets()) do if s.id == 2101 then t1 = s end end
  check("une version collectée : l'apparence est collectée", t1.have == 1)
  HAVE[273900] = nil; ns.InvalidateTransmog(); sets = ns.TransmogSets()
  for _, s in ipairs(sets) do byId[s.id] = s end
end

-- 2) Page : groupes par type, choix des types, matériau
local function scan()
  local rows, heads = {}, {}
  for _, r in ipairs(WFOHubFrame.rows) do
    if r._shown and r.isHead then heads[#heads + 1] = clean(r.data.header or r.head._text) end
    if r._shown and not r.isHead and r.data then rows[r.data.key] = r end
  end
  return rows, heads
end
ns:ShowHub("transmog")
check("page affichée", WFOHubFrame.page == "transmog" and clean(WFOHubFrame.pageTitle._text) == "Transmogrification")
local rows, heads = scan()
local hs = table.concat(heads, " | ")
check("groupes par type puis par source (" .. hs:sub(1, 120) .. "…)", heads[1] and heads[1]:find("^Mailles · ") ~= nil
  and hs:find("Mailles · Donjon", 1, true) ~= nil and hs:find("Cuir · ", 1, true) ~= nil and hs:find("Tissu · ", 1, true) ~= nil)
local tb = WFOHubFrame.toolButtons
tb[2]._scripts.OnClick(tb[2])
local kinds = {}
for _, b in ipairs(WFOChoiceMenu.items) do if b._shown then kinds[#kinds + 1] = clean(b.t._text) end end
WFOChoiceMenu:Hide()
check("choix par type : Tous les types, Mailles, Cuir, Tissu", clean(tb[2].text._text) == "Armure : tous"
  and table.concat(kinds, " | ") == "Tous les types | Mailles | Cuir | Tissu")
local row = rows["tmog:186"]
check("ligne du set : nom, « 2 / 8 »", row and clean(row.name._text) == "Armure de traqueur des bêtes" and row.data.right == "2 / 8")
check("set complet : « 6 / 6 » en vert", rows["tmog:1"] and rows["tmog:1"].data.right == "6 / 6" and rows["tmog:1"].data.rightColor ~= nil)
check("matériau du set à droite : « 2 / 8 au bon matériau » (mains et pieds en mailles)", clean(row.data.right2) == "2 / 8 au bon matériau")
-- Place du nom : jusqu'à « 2 / 8 » (largeur réelle + 26), plus 140 px fixes ; la ligne du dessous jusqu'au matériau
local nameR, subR = row.name._pts and row.name._pts.RIGHT, row.sub._pts and row.sub._pts.RIGHT
check("nom jusqu'à la valeur de droite (" .. tostring(nameR and nameR[3]) .. ") ; ligne du dessous jusqu'au matériau (" .. tostring(subR and subR[3]) .. ")",
  nameR and nameR[3] == -(5 * 6 + 26) and subR and subR[3] == -(#"|cffffb84d2 / 8 au bon matériau|r" * 6 + 26))
check("comment l'obtenir, sur la ligne : donjon, sans état répété (" .. clean(row.data.sub) .. ")", clean(row.data.sub):find("^Donjon") ~= nil
  and not clean(row.data.sub):find("collecter", 1, true))
local function tipOf(r) local t = r.data.tipLines; if type(t) == "function" then t = t() end return clean(table.concat(t or {}, "\n")) end
-- Infobulle compacte : pièces regroupées sous leur source (chaque source une fois), icônes du jeu (sa police n'a ni
-- ✓ ni ✗ : atlas de la vérification « Prêt ? », ReadyCheck.lua de l'interface de Forever)
local OK_I, NO_I = "|A:UI-LFG-ReadyMark:14:14|a", "|A:UI-LFG-DeclineMark:14:14|a"
do
  local tip = tipOf(row)
  local lines = {}
  for l in (tip .. "\n"):gmatch("(.-)\n") do lines[#lines + 1] = l end
  local seen, dup, heads = {}, false, 0
  for _, l in ipairs(lines) do
    if not l:find("^   ") and l:find("^Donjon") then heads = heads + 1; if seen[l] then dup = true end; seen[l] = true end
  end
  check("infobulle du set : sources une seule fois (" .. heads .. "), pièces dessous, « tu portes du tissu » sur le plastron, règle du matériau",
    heads >= 1 and heads <= 8 and not dup and tip:find(NO_I .. " tu portes du tissu", 1, true) ~= nil
    and tip:find(NO_I .. " rien d'équipé", 1, true) ~= nil and tip:find("   " .. OK_I .. " ", 1, true) ~= nil
    and tip:find("Il faut le même type d'armure que ta pièce portée (règle de Forever)", 1, true) ~= nil
    and not tip:find("Ensemble d'apparence", 1, true) and not tip:find("Comment l'obtenir", 1, true))
  check("infobulle du set : ni ✓ ni ✗ (carrés vides dans la police du jeu)", not tip:find("✓", 1, true) and not tip:find("✗", 1, true))
end
local view = WFOHubFrame.tmogView
check("cadre du personnage affiché", view and view._shown)
check("à l'ouverture : le premier set de la liste est choisi et essayé (" .. tostring(WFOHubFrame.tmogSel) .. ")",
  WFOHubFrame.tmogSel == sets[1].id and clean(view.title._text) == sets[1].name and WFOHubFrame.selKey == "tmog:" .. sets[1].id)
check("cases : 4 à gauche (tête, épaules, torse, poignets), 4 à droite (mains, taille, jambes, pieds)",
  view.slots[1]._pts.TOPLEFT[3] == 12 and view.slots[4]._pts.TOPLEFT[3] == 12 and view.slots[5]._pts.TOPLEFT[3] > 200
  and view.slots[8]._pts.TOPLEFT[3] == view.slots[5]._pts.TOPLEFT[3] and view.slots[2]._pts.TOPLEFT[4] < view.slots[1]._pts.TOPLEFT[4])
check("légende des marques sous le personnage", clean(view.legend._text) == "✓ apparence collectée · ✗ autre matériau que ta pièce portée")

-- 3) Essayer un set
local ALL = "item:16677,item:16679,item:16674,item:16681,item:16676,item:16680,item:16678,item:16675"
LOG = {}
row.data.onClick()
check("clic : personnage déshabillé puis les 8 pièces essayées par leur lien", LOG[1] == "unit:player" and LOG[2] == "undress" and tries() == ALL)
check("cadre : nom du set, « 2 / 8 apparences collectées », le matériau et comment l'obtenir", clean(view.title._text) == "Armure de traqueur des bêtes"
  and clean(view.sub._text):find("2 / 8 apparences collectées", 1, true) ~= nil
  and clean(view.sub._text):find("2 / 8 au bon matériau pour ce que tu portes", 1, true) ~= nil
  and clean(view.sub._text):find("Donjon", 1, true) ~= nil)
check("pièces dans leurs cases : casque en haut à gauche, bottes en bas à droite ; rien dessous", view.pieces[1].piece.itemID == 16677
  and view.slots[3].piece.itemID == 16674 and view.slots[8].piece.itemID == 16675 and not view.pieces[9]._shown
  and view.pieces[1].piece.have == true and view.pieces[2].piece.have == false)
-- (25/12/2026 : rien sur la tête, donc pas de ✗ ; la légende dit « autre matériau que ta pièce portée »)
check("plastron : ✗ sur fond sombre (tissu porté) ; casque (rien sur la tête) et bottes : pas de ✗", clean(view.pieces[3].mat._text) == "✗" and view.pieces[3].badBg._shown
  and clean(view.pieces[1].mat._text) == "" and not view.pieces[1].badBg._shown
  and clean(view.pieces[8].mat._text) == "" and not view.pieces[8].badBg._shown)
check("casque collecté : ✓ ; plastron pas encore : icône grisée", clean(view.pieces[1].check._text) == "✓" and view.pieces[1].okBg._shown
  and not view.pieces[3].okBg._shown)
-- Set de 3 pièces (Profanateurs : épaules, taille, pieds) : les autres cases montrent le dessin de l'emplacement
rows["tmog:483"].data.onClick()
check("set de 3 pièces : cases vides avec le dessin de l'emplacement du jeu", view.slots[1].piece == false and view.slots[1].empty._shown
  and view.slots[1].empty._tex == "tex:HeadSlot" and not view.slots[1].icon._shown and view.slots[2].piece ~= nil and view.slots[2].icon._shown)
do
  local T2 = {}
  local add = GameTooltip.AddLine
  GameTooltip.AddLine = function(self, t) T2[#T2 + 1] = clean(t) end
  view.slots[1]._scripts.OnEnter(view.slots[1])
  GameTooltip.AddLine = add
  check("case vide : « Tête », « Pas de pièce de ce set à cet emplacement »", table.concat(T2, "\n") == "Tête\nPas de pièce de ce set à cet emplacement")
end
row.data.onClick()
local TT = {}
GameTooltip.AddLine = function(self, t) TT[#TT + 1] = clean(t) end
view.pieces[3]._scripts.OnEnter(view.pieces[3])
local tt = table.concat(TT, "\n")
check("infobulle du plastron : « Mauvais matériau : il faut porter des mailles à cet emplacement » et « (tu portes du tissu) »",
  tt:find("Mauvais matériau : il faut porter des mailles à cet emplacement", 1, true) ~= nil and tt:find("(tu portes du tissu)", 1, true) ~= nil)
check("infobulle du plastron : « Apparence pas encore collectée » et « Comment l'obtenir : Donjon … »",
  tt:find("Apparence pas encore collectée", 1, true) ~= nil and tt:find("Comment l'obtenir : Donjon", 1, true) ~= nil)
check("infobulle du plastron : icône du jeu, ni ✓ ni ✗", tt:find(NO_I .. " Mauvais matériau", 1, true) ~= nil
  and not tt:find("✓", 1, true) and not tt:find("✗", 1, true))
TT = {}
view.pieces[8]._scripts.OnEnter(view.pieces[8])
check("infobulle des bottes : « Bon matériau : tu portes des mailles à cet emplacement »",
  table.concat(TT, "\n"):find("Bon matériau : tu portes des mailles à cet emplacement", 1, true) ~= nil)
-- Deux choix côte à côte, celui en cours encadré
check("« Set seul » encadré, « Avec mon équipement » à côté", view.alone.active and not view.gear.active
  and clean(view.alone.text._text) == "Set seul" and clean(view.gear.text._text) == "Avec mon équipement")
LOG = {}
view.gear._scripts.OnClick(view.gear)
check("« Avec mon équipement » : set essayé par-dessus, sans déshabiller", ns.db.tmogAlone == false and not table.concat(LOG, ","):find("undress", 1, true)
  and tries() == ALL and view.gear.active and not view.alone.active)
view.alone._scripts.OnClick(view.alone)
check("retour à « Set seul »", ns.db.tmogAlone == true and view.alone.active and not view.gear.active)
LOG = {}
view.reset._scripts.OnClick(view.reset)
check("vue de départ : personnage rechargé et set reposé", LOG[1] == "unit:player" and tries() == ALL
  and view.reset.tip:find("double-clic", 1, true) ~= nil)
-- Objet pas encore reçu du serveur : nouvel essai
LOG = {}; PENDING["item:16674"] = true
row.data.onClick()
check("objet en attente : essai fait", tries() == ALL)
LOG = {}
RunTimers()
check("nouvel essai après un instant", tries() == ALL)

-- 4) Équipement changé : matériaux relus ; collection changée : liste relue
EQUIPPED[1] = "item:16677"
FireEvent("PLAYER_EQUIPMENT_CHANGED", 1); RunTimers()
rows = scan()
check("casque en mailles mis : « 3 / 8 au bon matériau »", rows["tmog:186"] and clean(rows["tmog:186"].data.right2) == "3 / 8 au bon matériau")
HAVE[16679] = true
FireEvent("TRANSMOG_COLLECTION_UPDATED"); RunTimers()
rows = scan()
check("apparence collectée : « 3 / 8 »", rows["tmog:186"] and rows["tmog:186"].data.right == "3 / 8")

-- 5) Filtres, types et recherche
local function count() local n = 0 for _, r in ipairs(WFOHubFrame.rows) do if r._shown and not r.isHead and r.data and r.data.key then n = n + 1 end end return n end
WFOHubFrame.tmogFilter = "done"; ns:ShowHub("transmog")
rows = scan()
check("filtre « Collectés » : seulement le set complet", count() == 1 and rows["tmog:1"] ~= nil)
WFOHubFrame.tmogFilter = "all"; PickChoice(tb[2], "Cuir")
rows = scan()
local onlyLeather, byKey = true, {}
for _, s in ipairs(ns.TransmogSets()) do byKey["tmog:" .. tostring(s.id)] = s end
for _, r in pairs(rows) do if not byKey[r.data.key] or byKey[r.data.key].armor ~= 2 then onlyLeather = false end end
check("choix « Cuir » : seulement des sets en cuir, dont Ombre-ruse et l'ensemble corrompu en cuir", WFOHubFrame.tmogType == 2 and onlyLeather
  and rows["tmog:184"] ~= nil and rows["tmog:name:Wicked Leather:2"] ~= nil)
PickChoice(tb[2], "Tous les types")
WFOHubFrame.tmogQuery = "traqueur des bêtes"; ns:ShowHub("transmog")
check("« Tous les types » puis recherche « traqueur des bêtes » : un set", not WFOHubFrame.tmogType and count() == 1)
WFOHubFrame.tmogQuery = "corrompu"; ns:ShowHub("transmog")
rows = scan()
check("recherche « corrompu » : l'ensemble corrompu en cuir", rows["tmog:name:Wicked Leather:2"] ~= nil)
WFOHubFrame.tmogQuery = ""

-- 5 bis) Ensembles d'apparence sans numéro officiel (LooksData.lua) : mêmes règles que les sets
local wl, abj, champ
byId = {}
for _, s in ipairs(ns.TransmogSets()) do
  byId[s.id] = s
  if s.id == "name:Wicked Leather:2" then wl = s end
  if s.id == "name:Abjurer's:1" then abj = s end
  if s.id == "name:Champion's:3" then champ = s end
end
check("« Ensemble corrompu en cuir » : 8 pièces de cuir du travail du cuir, dont les bottes et épaulières de Forever",
  wl and wl.look and wl.name == "Ensemble corrompu en cuir" and wl.total == 8 and wl.armor == 2 and wl.label == "Artisanat")
check("verts « d'abjurateur » (enchantement aléatoire) : ensemble de tissu, groupe « Butin »", abj and abj.look and abj.armor == 1
  and abj.label == "Butin")
WFOHubFrame.tmogQuery = "abjurateur"; ns:ShowHub("transmog")
rows = scan()
local ar = rows["tmog:name:Abjurer's:1"]
check("ligne « Ensemble d'abjurateur » : « Butin dans le monde », infobulle « ensemble d'apparence »", ar
  and clean(ar.data.sub):find("^Butin dans le monde · objets de niveau %d+%-%d+$") ~= nil and tipOf(ar):find("Ensemble d'apparence : pas un set officiel du jeu", 1, true) ~= nil
  and tipOf(ar):find("Butin dans le monde (enchantement aléatoire)", 1, true) ~= nil)
do
  local n = 0
  for _ in tipOf(ar):gmatch("Butin dans le monde %(enchantement aléatoire%)") do n = n + 1 end
  check("infobulle « d'abjurateur » : la source une seule fois pour les " .. #abj.pieces .. " pièces (" .. n .. ")", n == 1 and #abj.pieces >= 8)
end
WFOHubFrame.tmogQuery = ""
-- JcJ de Forever : sets « Premier » officiels, un par camp (le camp vient du nom du set du jeu, LooksData.lua) ;
-- plus d'ensemble fait des anciennes pièces à grade (« Warlord's Chain Chestpiece »), plus vendues
do
  local pvpLook = false
  for _, L in ipairs(ns.LOOKS) do if L.k:find("^pvp:") then pvpLook = true end end
  check("pas d'ensemble fait des anciennes pièces JcJ à grade", not pvpLook)
end
check("chasseur horde : sets JcJ de la Horde (361 « Champion's Pursuit », 396 « Warlord's Pursuit »), pas ceux de l'Alliance (362, 395)",
  byId[361] ~= nil and byId[396] ~= nil and byId[362] == nil and byId[395] == nil)
check("pièces « Premier » bleues : camp du set (Premier Chain Breastplate : Horde ; Premier Chainmail Boots : Alliance)",
  ns.DBItem(272490).fac == 2 and ns.DBItem(272713).fac == 1 and ns.DBItem(272490).src == "p")
-- Verts « Champion's … » à enchantement aléatoire : butin dans le monde, pas JcJ (la base WoWSims les marque JcJ)
check("verts « Champion's Armor » : sans camp ni JcJ, ensemble « de champion » groupe « Butin »", ns.DBItem(7538).fac == 0
  and ns.DBItem(7538).src == "" and champ and champ.label == "Butin" and ns:SourceBrief(ns.DBItem(7538)) == nil)
-- Pièces pas encore dans le jeu : pas montrées, comptées dans l'infobulle ; un ensemble garde 3 emplacements
do
  local looks = ns.LOOKS
  ns.LOOKS = { { k = "test:plus-tard", fr = "Ensemble test", en = "Test set", r = 0, i = { 15083, 15084, 15085, 15086, 15087, 15088, 252479, 252556, 16982 } },
    { k = "test:trop-peu", fr = "Ensemble court", en = "Short set", r = 0, i = { 15083, 15084, 16982, 19149 } } }
  ns.InvalidateTransmog()
  local later, short
  for _, s in ipairs(ns.TransmogSets()) do
    if s.id == "test:plus-tard" then later = s end
    if s.id == "test:trop-peu" then short = s end
  end
  local has
  for _, p in ipairs(later and later.pieces or {}) do if p.itemID == 16982 then has = true end end
  check("pièce de la prochaine mise à jour (16982) écartée et comptée", later and later.total == 8 and not has and later.later == 1)
  check("ensemble réduit à 2 emplacements disponibles : pas proposé", short == nil)
  WFOHubFrame.tmogQuery = "ensemble test"; ns:ShowHub("transmog")
  local tr = scan()["tmog:test:plus-tard"]
  local lt = tr and tipOf(tr) or ""
  WFOHubFrame.tmogQuery = ""
  check("infobulle : « 1 autre pièce : prochaine mise à jour (date non annoncée) »",
    lt:find("1 autre pièce : prochaine mise à jour (date non annoncée)", 1, true) ~= nil)
  ns.LOOKS = looks
  ns.InvalidateTransmog()
end
-- Jour d'ouverture de contenu (raids) : liste relue
do
  local a = ns.TransmogSets()
  local ct = ns.ContentToday
  ns.ContentToday = function() return "2099-01-01" end
  local b = ns.TransmogSets()
  ns.ContentToday = ct
  check("nouveau jour de contenu : liste des sets relue", a ~= b)
  ns.InvalidateTransmog()
end
-- Avant le niveau 40 : mailles signalées
PLAYER.level = 30; ns.InvalidateTransmog(); ns:ShowHub("transmog")
local _, h30 = scan()
check("niveau 30 : « Mailles (dès le niveau 40) · … » (" .. tostring(h30[1]) .. ")", (h30[1] or ""):find("^Mailles %(dès le niveau 40%) · ") ~= nil)
PLAYER.level = 60; ns.InvalidateTransmog()
ns:ShowHub("gear")
check("autre page : cadre du personnage de la transmogrification caché", not view._shown)

-- 5 ter) Sets gris, blancs et verts que la base d'objets n'a pas (demande du 10/12/2026), filtre de qualité, recherche
do
  local L = ns.TransmogSets()
  local n, missing, noSrc = {}, 0, ""
  for _, s in ipairs(L) do
    n[s.quality] = (n[s.quality] or 0) + 1
    for _, p in ipairs(s.pieces) do if not ns.DBItem(p.itemID) then missing = missing + 1; if not ns.LookItem(p.itemID) then noSrc = noSrc .. " " .. p.itemID end end end
  end
  print(string.format("   gris %d · blancs %d · verts %d · bleus %d · violets %d ; %d pièces ajoutées", n[0] or 0, n[1] or 0, n[2] or 0, n[3] or 0, n[4] or 0, missing))
  check("des sets gris et blancs, et plus de 100 verts", (n[0] or 0) >= 12 and (n[1] or 0) >= 40 and (n[2] or 0) >= 100)
  check("chaque pièce ajoutée est connue" .. noSrc, noSrc == "")
  local bad = ""
  for id, raw in pairs(ns.LOOK_ITEMS) do
    local d = ns.LookItem(id)
    if not d or d.q > 2 or not d.loc or d.src == "" or ns.DBItem(id) and true then bad = bad .. " " .. id end
    local t = d and ns:SourceText(d)
    if not t or t == "" or t:find("Source inconnue", 1, true) then bad = bad .. " source:" .. id end
  end
  check("pièces ajoutées : grises, blanches ou vertes, absentes de la base, et on dit où les trouver" .. bad:sub(1, 200), bad == "")
  check("ces pièces ne sont ni dans les améliorations ni dans la base", ns.DBItem(next(ns.LOOK_ITEMS)) == nil)
  ns:ShowHub("transmog")
  PickChoice(tb[3], "Gris")
  rows = scan()
  local grey = true
  for _, r in pairs(rows) do if r.data.quality ~= 0 then grey = false end end
  check("« Qualité : Gris » : seulement des sets gris (" .. count() .. ")", WFOHubFrame.tmogQuality == 0 and grey and count() == n[0])
  check("le sous-titre compte les sets montrés (" .. clean(WFOHubFrame.pageSub._text) .. ")", clean(WFOHubFrame.pageSub._text):find("^" .. count() .. " sets") ~= nil)
  PickChoice(tb[3], "Toutes les qualités")
  check("« Toutes les qualités » : tout revient", WFOHubFrame.tmogQuality == false and count() == #L)
  -- Recherche de la page : champ au-dessus de la liste
  local f = WFOHubFrame.tmogView.search
  local function typed(q) f:SetText(q); f._scripts.OnTextChanged(f, true); RunTimers() end
  typed("cuir blanc vendeur")
  rows = scan()
  local ok = count() > 0
  for _, r in pairs(rows) do if r.data.quality ~= 1 or not r.data.key:find(":2$") then ok = false end end
  check("« cuir blanc vendeur » : des sets en cuir, blancs, vendus (" .. count() .. ")", ok)
  typed("cuir vert")
  ok = count() > 0
  for _, r in pairs(scan()) do if byKey[r.data.key].armor ~= 2 and not ns.Fold(byKey[r.data.key].name):find("cuir", 1, true) then ok = false end end
  check("« cuir vert » : pas les mailles du travail du cuir (" .. count() .. ")", ok)
  typed("travail du cuir mailles")
  check("« travail du cuir mailles » : les mailles de ce métier", scan()["tmog:name:Scorpid Scale:3"] ~= nil or count() > 0)
  typed("wicked leather")
  check("nom anglais trouvé en français : « wicked leather »", scan()["tmog:name:Wicked Leather:2"] ~= nil)
  check("le champ reste affiché et garde son texte", f:IsVisible() ~= false and f:GetText() == "wicked leather")
  typed("xyzxyz")
  check("rien trouvé : la page le dit", count() == 0 and clean(WFOHubFrame.free._text) == "Aucun set ne correspond à cette recherche.")
  f._scripts.OnEscapePressed(f)
  check("Échap : recherche vidée, liste entière", count() == #L and f:GetText() == "")
  -- La recherche de la bannière trouve aussi les sets, et ouvre le bon
  WFOHubFrame.tmogQuality = 0; ns:ShowHub("home")
  local hit
  for _, x in ipairs(ns:FindAnything("corrompu en cuir")) do if x.kind == "Transmo" and x.name == "Ensemble corrompu en cuir" then hit = x end end
  check("recherche de la bannière : « Ensemble corrompu en cuir »", hit ~= nil)
  if hit then hit.open(); RunTimers() end
  check("un clic : la page, le set choisi, filtres levés", WFOHubFrame.page == "transmog" and WFOHubFrame.tmogSel == "name:Wicked Leather:2" and not WFOHubFrame.tmogQuality)
end

-- 6) Le jeu ne répond pas : sets quand même, sans nom du jeu ni apparences collectées
C_Item.GetItemSetInfo, C_TransmogCollection = nil, nil
ns.InvalidateTransmog()
local bare = ns.TransmogSets()
local b186
for _, s in ipairs(bare) do if s.id == 186 then b186 = s end end
check("sans réponse du jeu : mêmes sets, « Set n° 186 », 0 / 8", #bare == #sets and b186 and b186.name == "Set n° 186" and b186.have == 0)

-- 7) Alliance : les sets JcJ de la Horde disparaissent, ceux de l'Alliance apparaissent
PLAYER.faction = "Alliance"; ns._player = nil; ns.InvalidateTransmog()
local ali, okA = ns.TransmogSets(), true
for _, s in ipairs(ali) do for _, p in ipairs(s.pieces) do if ns.LookItem(p.itemID).fac == 2 then okA = false end end end
check("Alliance : aucun objet de la Horde", okA and #ali > 0)
do
  local aById = {}
  for _, s in ipairs(ali) do aById[s.id] = s end
  check("chasseur alliance : 362 « Lieutenant Commander's Pursuit » et 395, pas 361 ni 396 ; verts « de champion » aussi",
    aById[362] ~= nil and aById[395] ~= nil and aById[361] == nil and aById[396] == nil and aById["name:Champion's:3"] ~= nil)
end
PLAYER.faction = "Horde"; ns._player = nil; ns.InvalidateTransmog()

-- 8) Anglais
EVENT_FRAMES, WFO_DB = {}, { lang = "en", langV2 = true }
local en = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
check("anglais : textes de la page", en.LANG == "en" and en.Tr("Set seul") == "Set only" and en.Tr("Avec mon équipement") == "With my gear"
  and en.Tr("À collecter") == "To collect" and en.Tr("Rechercher un set") == "Search a set"
  and en.Tr("1 / 2 apparences collectées") == "1 / 2 appearances collected" and en.Tr("Set n° 186") == "Set no. 186")
check("anglais : matériau", en.Tr("Mauvais matériau : il faut porter du cuir à cet emplacement") == "Wrong material: you must wear leather in this slot"
  and en.Tr("Bon matériau : tu portes des plaques à cet emplacement") == "Right material: you wear plate in this slot"
  and en.Tr("1 / 2 emplacements au bon matériau") == "1 / 2 slots in the right material"
  and en.Tr("Mailles (dès le niveau 40)") == "Mail (from level 40)" and en.Tr("(rien d'équipé)") == "(nothing equipped)")
check("anglais : sous-titre et messages", en.Tr("Les sets et ensembles de Forever que tu peux porter, collectés ou non. Clic : l'essayer en 3D sur ton personnage")
    == "Forever's sets and outfits you can wear, collected or not. Click: try it on your character in 3D"
  and en.Tr("3 / 8 au bon matériau") == "3 / 8 in the right material"
  and en.Tr("3 / 8 au bon matériau pour ce que tu portes") == "3 / 8 in the right material for what you wear"
  and en.Tr("Pas de pièce de ce set à cet emplacement") == "No piece of this set in this slot"
  and en.Tr("Butin dans le monde (enchantement aléatoire)") == "World drop (random enchantment)"
  and en.Tr("1 autre pièce : prochaine mise à jour (date non annoncée)") == "1 other piece: next update (date not announced)"
  and en.Tr("|cff9a9a9aIl faut le même type d'armure que ta pièce portée (règle de Forever)|r") == "|cff9a9a9aSame armor type as your worn piece needed (Forever's rule)|r"
  and en.Tr(NO_I .. " |cffff6060tu portes autre chose|r") == NO_I .. " |cffff6060you wear something else|r"
  and en.Tr("Aucun set d'un type d'armure que tu peux porter.") == "No set of an armor type you can wear."
  and en.Tr("✓ apparence collectée · ✗ autre matériau que ta pièce portée") == "✓ appearance collected · ✗ different material from your worn piece"
  and en.Tr("Ensemble d'apparence : pas un set officiel du jeu, sans bonus d'ensemble") == "Look-alike outfit: not an official game set, no set bonus")
local enWL
for _, s in ipairs(en.TransmogSets() or {}) do if s.id == "name:Wicked Leather:2" then enWL = s end end
check("anglais : nom anglais des ensembles (« Wicked Leather set »)", enWL and enWL.name == "Wicked Leather set")

if fails > 0 then print("LUA ERROR " .. fails .. " échec(s)") os.exit(1) end
print("TRANSMOGRIFICATION OK")
