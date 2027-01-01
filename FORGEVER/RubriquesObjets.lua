local ADDON, ns = ...

-- Rubriques des objets (sorti de SacsRubriques.lua le 25/12/2026, quand les sacs sont devenus un module à part) : dans
-- quelle rubrique va un objet, dans quel ordre, et à quel prix il se revend. Reste dans FORGEVER lui-même : la page
-- Banque de tes personnages range avec les mêmes rubriques, module Sacs coché ou non. L'affichage des sacs et de la
-- banque du jeu est dans FORGEVER_Sacs.
-- Ordre (19/12/2026 : « consommables près de la PdF, équipement juste au-dessus des places libres et artisanat juste
-- au-dessus ») : en haut ce qui sert tout de suite, puis quêtes et JcJ, l'inutile à vendre, et en bas ce qu'on range
local ORDER = {
  { "hearth", "PdF" }, { "cons", "Consommables" }, { "prof", "Métiers" },
  { "quest", "Quêtes" }, { "marks", "PvP" }, { "other", "Autres" },
  -- (28/12/2026, « il faut des catégories à revendre PNJ, à revendre HV ») l'ancienne « Inutile » dit où vendre, et sa
  -- voisine reçoit ce qui vaut mieux à l'hôtel des ventes
  { "junk", "Vendre au marchand" }, { "sellah", "Vendre à l'HV" },
  -- (28/12/2026, « savoir quel objet de quête je peux supprimer car j'ai terminé la quête ») à part : ils ne se vendent pas
  { "trash", "À supprimer" },
  { "craft", "Artisanat" }, { "equip", "Équipement lié" }, { "boe", "Lié quand équipé" }, { "free", "Places libres" },
  { "ammo", "Munitions" }, -- (tout en bas, 19/12/2026 : « les munitions doivent être tout en dessous »)
}
-- Rubriques dont chaque objet montre son prix de revente (et la rubrique le total)
local PRICED = { junk = true, sellah = true, craft = true, boe = true } -- (boe : 21/12/2026, « prix des liés quand équipé »)
ns.BAG_VIEW_ORDER = ORDER -- (tests)
-- Rubriques à ta façon (20/12/2026 : « il faut pouvoir déplacer et configurer comme on veut les groupes d'objets ») :
-- glisser un titre pour changer l'ordre, cacher une rubrique (ses objets vont dans « Autres »), lâcher un objet sur un
-- titre pour qu'il y soit toujours rangé, créer ses propres rubriques. Retenu pour chaque personnage
-- (bagSections = { order, hidden, items = { [objet] = rubrique }, custom = { [clé] = nom }, next }).
local LABEL = {}
for _, o in ipairs(ORDER) do LABEL[o[1]] = o[2] end
-- (module Sacs décoché : ses deux réglages n'existent plus, plus d'interrupteur ; le rangement revient alors à celui de base)
local function editOn() return ns.ConfortOn and ns.ConfortRow and ns.ConfortRow("bagSectionsEdit") and ns:ConfortOn("bagSectionsEdit") end
-- Équipement par ensemble (23/12/2026, « à la banque et dans les sacs, trier les équipements en fonction du set : T0, T0.5,
-- T1… ») : une rubrique par palier, juste avant l'équipement ; origine des ensembles d'EnsemblesData.lua → rubrique
local SETS = { { "set-t0", "T0" }, { "set-t05", "T0.5" }, { "set-t1f", "T1 Forever" }, { "set-t1", "T1" }, { "set-t2", "T2" }, { "set-t3", "T3" },
  { "set-zg", "Zul'Gurub" }, { "set-aq", "Ahn'Qiraj" }, { "set-pvpr", "PvP rare" }, { "set-pvpe", "PvP épique" }, { "set-pvp14", "PvP rang 14" },
  { "set-other", "Autres ensembles" } }
local SET_LABEL = {}
for _, o in ipairs(SETS) do SET_LABEL[o[1]] = o[2] end
local SUB_KEY = { ["Ensemble de donjon 1"] = "set-t0", ["Ensemble de donjon 2"] = "set-t05", ["Palier 1 de Forever"] = "set-t1f",
  ["Palier 1 · Cœur du Magma"] = "set-t1", ["Palier 2 · Repaire de l'Aile noire"] = "set-t2", ["Palier 3 · Naxxramas"] = "set-t3",
  ["Zul'Gurub"] = "set-zg", ["Ruines d'Ahn'Qiraj"] = "set-aq", ["Temple d'Ahn'Qiraj"] = "set-aq",
  ["Rangs 7 à 10 (rare)"] = "set-pvpr", ["Rangs 12 et 13 (épique)"] = "set-pvpe", ["Armes du rang 14"] = "set-pvp14" }
local function setsOn() return ns.ConfortOn and ns.ConfortRow and ns.ConfortRow("bagSets") and ns:ConfortOn("bagSets") end
local setKey, setOf -- (rubrique et ensemble de chaque pièce, lus une fois)
local function readSets()
  setKey, setOf = {}, {}
  for _, s in ipairs(ns.SET_CATALOG or {}) do
    for _, id in ipairs(s.i) do
      if not setKey[id] then setKey[id], setOf[id] = SUB_KEY[s.sub] or "set-other", s.id end
    end
  end
  -- (un jeton va avec les pièces qu'il donne)
  for piece, token in pairs(ns.TOKEN_ITEMS or {}) do
    local k = setKey[piece]
    if k and k ~= "set-other" and not setOf[token] then setKey[token] = k end
  end
end
-- Un ensemble sans palier ne quitte pas « Lié quand équipé » : tant qu'elle n'est pas liée, la pièce est surtout à vendre
local function setCat(cat, id)
  if not id or (cat ~= "equip" and cat ~= "boe" and cat ~= "other") or not setsOn() then return cat end
  if not setKey then readSets() end
  local k = setKey[id]
  if not k or (k == "set-other" and cat ~= "equip") then return cat end
  return k
end
-- Ordre dans une rubrique : ensemble par ensemble, puis qualité, puis objet
local function bySet(a, c)
  local x, y = setOf and setsOn() and setOf[a.id] or 0, setOf and setsOn() and setOf[c.id] or 0
  if x ~= y then return x < y end
  if a.q ~= c.q then return a.q > c.q end
  if a.id ~= c.id then return a.id < c.id end
  if a.bag ~= c.bag then return a.bag < c.bag end
  return a.slot < c.slot
end
local function mine()
  local c = ns.ConfortChar()
  local t = type(c.bagSections) == "table" and c.bagSections or {}
  c.bagSections = t
  for _, k in ipairs({ "order", "hidden", "items", "custom" }) do if type(t[k]) ~= "table" then t[k] = {} end end
  return t
end
-- Rubriques dans l'ordre montré : { clé, nom, custom = true pour les tiennes }
local function sections()
  local t, edit, out, seen = mine(), editOn(), {}, {}
  local sets, own = setsOn(), {}
  if edit then for _, k in ipairs(t.order) do own[k] = true end end
  local function add(k)
    if seen[k] then return end
    -- (les ensembles juste avant l'équipement, sauf ceux que tu as déplacés)
    if k == "equip" and sets then for _, o in ipairs(SETS) do if not own[o[1]] then add(o[1]) end end end
    local fixed = LABEL[k] or (sets and SET_LABEL[k])
    local lab = fixed or (edit and t.custom[k])
    if lab then seen[k] = true; out[#out + 1] = { k, lab, custom = not fixed or nil } end
  end
  if edit then for _, k in ipairs(t.order) do add(k) end end
  for _, o in ipairs(ORDER) do add(o[1]) end
  if edit then
    local rest = {}
    for k in pairs(t.custom) do rest[#rest + 1] = k end
    table.sort(rest)
    for _, k in ipairs(rest) do add(k) end
  end
  return out
end
ns._BagSections = sections -- (tests)
-- Rubrique où va un objet : celle où tu l'as rangé, sinon la sienne ; une rubrique cachée part dans « Autres »
local function placed(cat, id, t)
  local want = id and id ~= 0 and t.items[id]
  if want and want ~= "free" and (LABEL[want] or t.custom[want] or (SET_LABEL[want] and setsOn())) and not t.hidden[want] then cat = want end
  if t.hidden[cat] and cat ~= "other" then cat = "other" end
  return cat
end

-- Usage d'un objet d'après ce que le jeu dit de lui (classe d'objet, objet de quête, qualité) et tes marques
-- « à garder » / « à vendre » (Alt + clic droit)
-- Classes d'objets du jeu : 0 consommable, 1 sac, 2 arme, 3 gemme, 4 armure, 5 composant, 6 projectile, 7 artisanat,
-- 8 amélioration, 9 recette, 11 carquois, 12 quête, 13 clé, 15 divers, 16 glyphe
local CLASS = { [0] = "cons", [6] = "ammo", [2] = "equip", [4] = "equip", [3] = "craft", [5] = "craft", [7] = "craft",
  [8] = "craft", [9] = "craft", [16] = "craft", [12] = "quest" }
-- Pierre de foyer ; marques d'honneur des champs de bataille (Goulet, Arathi, Alterac) ; outils de métier et objets à temps
-- de recharge des artisans (numéros des objets du jeu, Wowhead Forever)
local HEARTH = { [6948] = true }
-- JcJ (19/12/2026 : « JcJ doit reprendre le fanion et toutes les marques ») : marques d'honneur de tous les champs de
-- bataille (Goulet, Arathi, Alterac, îles des Sombrelances) et étendards de bataille (numéros d'ItemSparse, client Forever)
local MARKS = { [19322] = true, [20558] = true, [20559] = true, [20560] = true, [274895] = true,
  [18606] = true, [18607] = true, [19045] = true, [19046] = true, [279972] = true, [279973] = true }
local PROF = {
  [2901] = true, [7005] = true, [5956] = true, [6219] = true, [10498] = true, [4471] = true, -- pioche, couteau à dépecer, marteau de forgeron, clé plate, micro-ajusteur, silex
  [6218] = true, [6339] = true, [11130] = true, [11145] = true, [16207] = true, -- bâtonnets runiques d'enchanteur
  [6256] = true, [6365] = true, [6366] = true, [6367] = true, [12225] = true, [19022] = true, [19970] = true, -- cannes à pêche
  [9149] = true, [15846] = true, -- pierre philosophale (transmutations), salière (temps de recharge)
}
local function named(info, fr, en)
  local n = type(info.itemName) == "string" and info.itemName or nil
  return n ~= nil and (n:find(fr, 1, true) ~= nil or n:find(en, 1, true) ~= nil)
end
local classOf = {} -- (classe d'objet par numéro, lue une fois)
-- Livres de bibliothèque (29/12/2026, capture : « le livre ne va pas au bon endroit ») : le jeu les dit « composant »,
-- ils partaient dans Artisanat. Ce sont des objets de quête : chacun se rend pour sa quête (LieuxData.lua, livres).
local bookQuest
local function bookOf(id)
  if not bookQuest then
    bookQuest = {}
    for _, b in ipairs((ns.LIEUX or {}).livres or {}) do if ns.isNum(b[2]) then bookQuest[b[2]] = b[1] end end
  end
  return bookQuest[id]
end
-- À vendre (28/12/2026, « exemple : les objets liés reçus en donjon dont je n'ai pas besoin ») : l'équipement lié qui ne
-- sert à aucune de tes spés va dans « Vendre au marchand » ; l'équipement pas encore lié qui ne t'améliore pas va dans
-- « Vendre à l'HV », ou au marchand s'il y rapporte plus. Jamais : ce que tu gardes, tes ensembles d'équipement, les
-- bijoux, les armes (jugés seuls, ils se comparent mal — mêmes gardes que ns:JunkItems) et les pièces d'ensemble. Réglage « bagSell ».
-- (28/12/2026, capture : « ça veut vendre au marchand ma ceinture T0.5 ? ») une pièce d'ensemble n'est jamais à vendre :
-- celles de nos listes (paliers, JcJ, jetons), et toute pièce que le jeu dit d'un ensemble
local inSet = {}
function ns.ItemInAnySet(id)
  if not id then return false end
  if inSet[id] ~= nil then return inSet[id] end
  if not setKey then readSets() end
  local out = setKey[id] ~= nil
  if not out and C_Item and C_Item.GetItemInfo then
    local ok, name, sid = pcall(function() local n = C_Item.GetItemInfo(id); return n, (select(16, C_Item.GetItemInfo(id))) end)
    if not (ok and name) then return false end -- (objet pas encore connu du jeu : on redemandera)
    out = ns.isNum(sid) and sid > 0
  end
  inSet[id] = out
  return out
end
local function sellOn() return ns.ConfortOn and ns.ConfortRow and ns.ConfortRow("bagSell") and ns:ConfortOn("bagSell") end
local useless, boeSeen, noWear, dirty = nil, {}, {}, true
local watch = CreateFrame("Frame")
for _, ev in ipairs({ "BAG_UPDATE", "BAG_UPDATE_DELAYED", "PLAYER_EQUIPMENT_CHANGED" }) do pcall(watch.RegisterEvent, watch, ev) end
watch:SetScript("OnEvent", function() dirty = true end)
-- (calculé une fois par changement des sacs ou de l'équipement, pas à chaque case)
local function fresh()
  if useless and not dirty then return end
  useless, boeSeen, noWear, dirty = {}, {}, {}, false
  local ok, list = pcall(ns.JunkItems, ns)
  if ok and type(list) == "table" then for _, it in ipairs(list) do if it.itemID and not ns.ItemInAnySet(it.itemID) then useless[it.itemID] = true end end end
end
ns._BagSellReset = function() dirty = true end
-- Équipement lié que ta classe ne pourra jamais porter (29/12/2026, capture : une idole de druide dans les sacs d'un
-- chasseur restait dans « Équipement lié ») : d'après la base d'objets, au niveau 60 ; inconnu de la base : on ne dit rien
local function cantWear(info)
  local id = info.itemID
  if noWear[id] ~= nil then return noWear[id] end
  local out = false
  local link = type(info.hyperlink) == "string" and info.hyperlink or nil
  if link and not info.hasNoValue and ns.ItemInfo and ns.CanWear and not ns.ItemInAnySet(id) then
    local okI, i = pcall(ns.ItemInfo, link)
    if okI and type(i) == "table" and type(i.db) == "table" then
      local okW, w = pcall(ns.CanWear, ns, i.db, 60)
      out = okW and w == false
    end
  end
  noWear[id] = out
  return out
end
-- Équipement pas encore lié : "sellah", "junk" (le marchand rapporte plus) ou false (il t'améliore, ou on ne sait pas)
local function boeSell(info)
  local link = type(info.hyperlink) == "string" and info.hyperlink or nil
  if not (link and ns.UpgradeGain and ns.ClassProfileKeys and ns.SellAdvice) then return false end
  fresh()
  if boeSeen[link] ~= nil then return boeSeen[link] end
  local out = false
  local okL, _, _, _, loc = pcall(C_Item.GetItemInfoInstant, info.itemID)
  local okP, protected = pcall(ns.EquipmentSetItemIDs, ns)
  local okK, keys = pcall(ns.ClassProfileKeys, ns)
  if okL and type(loc) == "string" and loc ~= "INVTYPE_TRINKET" and not (ns.MH_LOCS[loc] or ns.OH_LOCS[loc] or ns.TWOH_LOCS[loc])
    and not (okP and type(protected) == "table" and protected[info.itemID]) and not ns.ItemInAnySet(info.itemID) and okK and type(keys) == "table" and #keys > 0 then
    local useful = false
    for _, k in ipairs(keys) do
      local okG, diff = pcall(ns.UpgradeGain, ns, link, k)
      if not okG or (diff and diff > 0.05) then useful = true; break end
    end
    if not useful then
      local okA, a = pcall(ns.SellAdvice, ns, info.itemID, link)
      if okA and type(a) == "table" and a.best == "ah" then out = "sellah"
      elseif okA and type(a) == "table" and a.best and ns.isNum(a.sell) and a.sell > 0 then out = "junk" end
    end
  end
  boeSeen[link] = out
  return out
end
-- Ce que demandent tes objectifs (01/01/2027, « j'ai dû le placer moi-même dans la partie quête du sac » : le tubercule de
-- navetille est une nourriture pour le jeu, mais l'arcanum suivi le réclame)
local function goalWants(id)
  local G = ns.Goals
  if not (G and G.wants and ns.ConfortRow and ns.ConfortRow("bagGoals") and ns:ConfortOn("bagGoals")) then return nil end
  local ok, w = pcall(G.wants, id)
  return ok and w or nil
end
function ns.BagCategory(info, quest)
  if type(info) ~= "table" or not info.itemID then return "free" end
  local id = info.itemID
  local kept = ns.ConfortIsKept and ns.ConfortIsKept(id)
  if HEARTH[id] then return "hearth" end
  local want = goalWants(id)
  if not kept and ((ns.ConfortIsJunk and ns.ConfortIsJunk(id)) or info.quality == 0 and not want) then return "junk" end
  -- (avant les quêtes : les marques servent aux quêtes de leur champ de bataille, celles d'Arathi y partaient)
  if MARKS[id] or named(info, "Marque d'honneur", "Mark of Honor") or named(info, "Marque d’honneur", "Mark of Honor") then return "marks" end
  if type(quest) == "table" and quest.questID then return "quest" end -- (objet qui commence une quête)
  -- Commissions d'artisan (19/12/2026 : « doivent être considérées comme objets de quête ») : 183 objets du client
  -- Forever, tous « Commission d'… » / « …'s Writ » (ItemSparse)
  if named(info, "Commission d", "'s Writ") then return "quest" end
  local book = bookOf(id)
  if book then
    -- (sa quête déjà rendue : ce livre en trop ne sert plus)
    local Q = C_QuestLog
    local ok, done = pcall(Q and Q.IsQuestFlaggedCompleted or function() end, book)
    if not kept and ok and done == true then return "trash", "done" end
    return "quest"
  end
  local classID = classOf[id]
  if classID == nil and C_Item and C_Item.GetItemInfoInstant then
    local ok, _, _, _, _, _, c = pcall(C_Item.GetItemInfoInstant, id)
    classID = ok and c or false
    classOf[id] = classID
  end
  -- Objet d'une quête finie ou abandonnée : inutile (mêmes gardes que la liste des objets de quête oubliés : objet de
  -- quête ou invendable, pas verrouillé ; un objet qui se vend peut servir à autre chose)
  -- (une matière ordinaire reste dans l'artisanat, sauf pour une vraie quête)
  if want == "quest" or want and (CLASS[classID or -1] or "cons") == "cons" then return "quest" end
  if not kept and not info.isLocked and (classID == 12 or info.hasNoValue) and ns.QuestLeftover and ns.QuestLeftover(id) then return "trash", "done" end
  if type(quest) == "table" and quest.isQuestItem then return "quest" end
  if PROF[id] then return "prof" end
  local cat = CLASS[classID or -1] or "other"
  -- Équipement en deux (19/12/2026 : « les objets liés au personnage et ceux liés quand équipés, possibles de revendre ») :
  -- pas encore lié, il peut se vendre à l'HV ou s'échanger
  if cat == "equip" and info.isBound == false then
    local to = not kept and sellOn() and boeSell(info)
    if to then return to, "sell" end
    return "boe"
  end
  if cat == "equip" and info.isBound == true and not kept and sellOn() then
    fresh()
    if useless[id] or cantWear(info) then return "junk", "sell" end
  end
  return cat
end

-- Prix de revente d'une case (pile entière), 0 si invendable ou pas encore connu du jeu
local function sellPrice(info)
  if not info or info.hasNoValue or not (C_Item and C_Item.GetItemInfo) then return 0 end
  local ok, p = pcall(function() return select(11, C_Item.GetItemInfo(info.itemID)) end)
  return (ok and ns.isNum(p) and p or 0) * (info.stackCount or 1)
end
-- Prix montré : l'inutile au prix du marchand ; l'artisanat et ce qui n'est pas encore lié au mieux des deux, le dernier
-- prix vu à l'HV (le même que l'infobulle) ou le marchand
local function shownPrice(info, cat)
  if cat == "junk" then return sellPrice(info) end
  if not (info and ns.AHValue) then return 0 end
  -- (équipement pas encore lié : le mieux des deux, l'HV — composants d'enchantement compris — ou le marchand)
  if cat == "boe" or cat == "sellah" then
    local okA, a = pcall(ns.SellAdvice, ns, info.itemID, info.hyperlink)
    if okA and a and a.best then return a.best == "ah" and a.ah or a.sell, a.best end
  end
  -- (24/12/2026 : le même prix que l'infobulle, le dernier vu à l'HV ; avant, le « prix habituel » plafonnait la case)
  local ok, p = pcall(ns.AHPrice, ns, info.itemID, info.hyperlink)
  p = ok and ns.isNum(p) and p > 0 and math.floor(p * (info.stackCount or 1)) or 0
  -- (24/12/2026, « pour les autres réfléchir à ce qui est le mieux » : ce qui rapporte le plus une fois la commission
  -- payée ; sans prix connu à l'HV, celui du marchand, qui est sûr. Le mot « HV » ou « Marchand » reste aux pièces
  -- d'équipement : sur une pile, le coin est pris par le nombre.)
  local v = sellPrice(info)
  local boe = cat == "boe" or cat == "sellah"
  if p == 0 then return v, boe and v > 0 and "vendor" or nil end
  if v >= p * (1 - ns.AHCutRate()) then return v, boe and "vendor" or nil end
  return p, boe and "ah" or nil
end
ns._BagSellPrice = sellPrice -- (tests)
ns._BagShownPrice = shownPrice -- (tests)

-- Rubrique finale d'un objet : son ensemble, puis l'endroit où tu l'as rangé
local function placedFor(cat, id) cat = setCat(cat, id); return editOn() and placed(cat, id, mine()) or cat end
-- Rubrique d'un objet dont on ne sait que le numéro, le nom et la qualité (banque d'un personnage, lue plus tôt)
function ns.BagSectionOf(id, name, quality)
  local cat = ns.BagCategory({ itemID = id, itemName = name, quality = quality }, nil)
  return placedFor(cat, id)
end

-- Pour l'affichage (FORGEVER_Sacs/SacsRubriques.lua)
ns.BagRules = { placedFor = placedFor, LABEL = LABEL, SET_LABEL = SET_LABEL, PRICED = PRICED, bySet = bySet, editOn = editOn, mine = mine, named = named, placed = placed, sections = sections, setCat = setCat, shownPrice = shownPrice }
