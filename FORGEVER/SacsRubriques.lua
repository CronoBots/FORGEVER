local ADDON, ns = ...

-- Sacs rangés par usage (18/12/2026, demandé : « que les items soient séparés selon leur utilisation ») : une fenêtre
-- pour tous tes sacs, une rubrique par usage, dans un ordre logique (19/12/2026 : pierre de foyer à part, munitions,
-- métiers avec outils et objets à temps de recharge, marques d'honneur ; objets de quêtes finies dans Inutile ; prix
-- du marchand sur les objets inutiles, de l'HV sur l'artisanat ; roue des réglages des sacs). Réglages › Cadres › Icônes des sacs, coupé au départ : coupé, les sacs du jeu restent tels quels.
-- Les cases sont celles du jeu (modèle ContainerFrameItemButtonTemplate des fenêtres de sacs de Blizzard,
-- Blizzard_UIPanels_Game/Mainline/ContainerFrame.lua, branche forever) : clic gauche, clic droit, glisser, Maj + clic
-- pour couper une pile, vente chez le marchand… exactement comme dans les sacs du jeu, aucune action faite par l'addon.
-- Chaque case est posée sur un cadre porteur dont l'identifiant est le numéro du sac (le jeu lit le sac sur le parent :
-- rien n'est écrit dans les attributs des cases). Les rubriques se refont hors combat ; en combat, chaque case garde sa
-- place et montre ce qu'elle contient (un butin ramassé apparaît dans les places libres jusqu'à la fin du combat).

-- (12 colonnes, titres serrés : plus large et bien moins haute, 19/12/2026 : « optimise encore, plus professionnel »)
local SIZE, GAP, COLS, PAD, HEAD = 37, 4, 12, 10, 17
local SEP, INNER = 16, COLS * (SIZE + GAP) - GAP -- (écart entre deux rubriques d'une ligne, largeur utile)
-- Ordre (19/12/2026 : « consommables près de la PdF, équipement juste au-dessus des places libres et artisanat juste
-- au-dessus ») : en haut ce qui sert tout de suite, puis quêtes et JcJ, l'inutile à vendre, et en bas ce qu'on range
local ORDER = {
  { "hearth", "PdF" }, { "cons", "Consommables" }, { "prof", "Métiers" },
  { "quest", "Quêtes" }, { "marks", "JcJ" }, { "other", "Autres" }, { "junk", "Inutile" },
  { "craft", "Artisanat" }, { "equip", "Équipement lié" }, { "boe", "Lié quand équipé" }, { "free", "Places libres" },
  { "ammo", "Munitions" }, -- (tout en bas, 19/12/2026 : « les munitions doivent être tout en dessous »)
}
-- Rubriques dont chaque objet montre son prix de revente (et la rubrique le total)
local PRICED = { junk = true, craft = true, boe = true } -- (boe : 21/12/2026, « prix des liés quand équipé »)
ns.BAG_VIEW_ORDER = ORDER -- (tests)

local function bags()
  local last = NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS or 4
  local out = {}
  for b = 0, last do out[#out + 1] = b end
  return out
end
local function on() return ns.ConfortOn and ns:ConfortOn("bagView") end
local function inCombat() return InCombatLockdown and InCombatLockdown() end

-- Rubriques à ta façon (20/12/2026 : « il faut pouvoir déplacer et configurer comme on veut les groupes d'objets ») :
-- glisser un titre pour changer l'ordre, cacher une rubrique (ses objets vont dans « Autres »), lâcher un objet sur un
-- titre pour qu'il y soit toujours rangé, créer ses propres rubriques. Retenu pour chaque personnage
-- (bagSections = { order, hidden, items = { [objet] = rubrique }, custom = { [clé] = nom }, next }).
local LABEL = {}
for _, o in ipairs(ORDER) do LABEL[o[1]] = o[2] end
local function editOn() return ns.ConfortOn and ns:ConfortOn("bagSectionsEdit") end
-- Équipement par ensemble (23/12/2026, « à la banque et dans les sacs, trier les équipements en fonction du set : T0, T0.5,
-- T1… ») : une rubrique par palier, juste avant l'équipement ; origine des ensembles d'EnsemblesData.lua → rubrique
local SETS = { { "set-t0", "T0" }, { "set-t05", "T0.5" }, { "set-t1f", "T1 Forever" }, { "set-t1", "T1" }, { "set-t2", "T2" }, { "set-t3", "T3" },
  { "set-zg", "Zul'Gurub" }, { "set-aq", "Ahn'Qiraj" }, { "set-pvpr", "JcJ rare" }, { "set-pvpe", "JcJ épique" }, { "set-pvp14", "JcJ rang 14" },
  { "set-other", "Autres ensembles" } }
local SET_LABEL = {}
for _, o in ipairs(SETS) do SET_LABEL[o[1]] = o[2] end
local SUB_KEY = { ["Ensemble de donjon 1"] = "set-t0", ["Ensemble de donjon 2"] = "set-t05", ["Palier 1 de Forever"] = "set-t1f",
  ["Palier 1 · Cœur du Magma"] = "set-t1", ["Palier 2 · Repaire de l'Aile noire"] = "set-t2", ["Palier 3 · Naxxramas"] = "set-t3",
  ["Zul'Gurub"] = "set-zg", ["Ruines d'Ahn'Qiraj"] = "set-aq", ["Temple d'Ahn'Qiraj"] = "set-aq",
  ["Rangs 7 à 10 (rare)"] = "set-pvpr", ["Rangs 12 et 13 (épique)"] = "set-pvpe", ["Armes du rang 14"] = "set-pvp14" }
local function setsOn() return ns.ConfortOn and ns:ConfortOn("bagSets") end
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
-- (22/12/2026, « ne pas afficher les catégories créées si rien dedans ») Une rubrique à toi vide n'est pas montrée, sauf :
-- `carry` un objet est tenu par la souris (pour l'y lâcher), `fresh` elle vient d'être créée ou demandée (jusqu'à la fermeture
-- du sac), ou son titre sert à remettre ta tenue d'avant.
local carry, fresh, slotCat, held = false, {}, {}, nil -- slotCat : rubrique de chaque case ; held : objet pris dans un sac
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
function ns.BagCategory(info, quest)
  if type(info) ~= "table" or not info.itemID then return "free" end
  local id = info.itemID
  local kept = ns.ConfortIsKept and ns.ConfortIsKept(id)
  if HEARTH[id] then return "hearth" end
  if not kept and ((ns.ConfortIsJunk and ns.ConfortIsJunk(id)) or info.quality == 0) then return "junk" end
  -- (avant les quêtes : les marques servent aux quêtes de leur champ de bataille, celles d'Arathi y partaient)
  if MARKS[id] or named(info, "Marque d'honneur", "Mark of Honor") or named(info, "Marque d’honneur", "Mark of Honor") then return "marks" end
  if type(quest) == "table" and quest.questID then return "quest" end -- (objet qui commence une quête)
  -- Commissions d'artisan (19/12/2026 : « doivent être considérées comme objets de quête ») : 183 objets du client
  -- Forever, tous « Commission d'… » / « …'s Writ » (ItemSparse)
  if named(info, "Commission d", "'s Writ") then return "quest" end
  local classID = classOf[id]
  if classID == nil and C_Item and C_Item.GetItemInfoInstant then
    local ok, _, _, _, _, _, c = pcall(C_Item.GetItemInfoInstant, id)
    classID = ok and c or false
    classOf[id] = classID
  end
  -- Objet d'une quête finie ou abandonnée : inutile (mêmes gardes que la liste des objets de quête oubliés : objet de
  -- quête ou invendable, pas verrouillé ; un objet qui se vend peut servir à autre chose)
  if not kept and not info.isLocked and (classID == 12 or info.hasNoValue) and ns.QuestLeftover and ns.QuestLeftover(id) then return "junk", "done" end
  if type(quest) == "table" and quest.isQuestItem then return "quest" end
  if PROF[id] then return "prof" end
  local cat = CLASS[classID or -1] or "other"
  -- Équipement en deux (19/12/2026 : « les objets liés au personnage et ceux liés quand équipés, possibles de revendre ») :
  -- pas encore lié, il peut se vendre à l'HV ou s'échanger
  if cat == "equip" and info.isBound == false then return "boe" end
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
  if cat == "boe" then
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
  local boe = cat == "boe"
  if p == 0 then return v, boe and v > 0 and "vendor" or nil end
  if v >= p * (1 - ns.AHCutRate()) then return v, boe and "vendor" or nil end
  return p, boe and "ah" or nil
end
ns._BagSellPrice = sellPrice -- (tests)
ns._BagShownPrice = shownPrice -- (tests)
-- Indice du prix : la plus grande pièce seulement (« 3 » et une pièce d'or), pour tenir sur la case
local COINS = { { 10000, "Interface\\MoneyFrame\\UI-GoldIcon" }, { 100, "Interface\\MoneyFrame\\UI-SilverIcon" }, { 1, "Interface\\MoneyFrame\\UI-CopperIcon" } }
function ns.BagPriceHint(copper)
  if not ns.isNum(copper) or copper <= 0 then return "" end
  for _, c in ipairs(COINS) do
    if copper >= c[1] then return math.floor(copper / c[1]) .. "|T" .. c[2] .. ":0|t" end
  end
  return ""
end

local win, holders, pool, heads, hits = nil, {}, {}, {}, {}
local natural = {} -- (rubrique d'origine de chaque objet, lue au dernier rangement)
local priceText, priceID, doneID = {}, {}, {} -- (prix affiché, objet qu'il concerne, objet de quête finie, par case)
-- Case qui en représente plusieurs (piles identiques réunies, places libres en une case) : { id = objet ou 0, slots }
local merged = {}
ns._BankMerged = {} -- (les mêmes, pour la banque : SacsBanque.lua)
local function mergedCount(m)
  local n = 0
  for _, t in ipairs(m.slots) do
    local ok, i = pcall(C_Container.GetContainerItemInfo, t[1], t[2])
    i = ok and type(i) == "table" and i or nil
    if m.id == 0 then if not i then n = n + 1 end
    elseif i and i.itemID == m.id then n = n + (i.stackCount or 1) end
  end
  return n
end
ns._BagPriceText = priceText -- (tests)
local whereText = {} -- (« HV » ou « PNJ », par case)
ns._BagWhereText = whereText -- (tests)
local function holder(bag)
  local h = holders[bag]
  if not h then h = CreateFrame("Frame", nil, win); h:SetAllPoints(win); h:SetID(bag); holders[bag] = h end
  return h
end
-- Une case du jeu par emplacement de sac, créée une fois
local function button(bag, slot)
  pool[bag] = pool[bag] or {}
  local b = pool[bag][slot]
  if not b then
    local ok, made = pcall(CreateFrame, "ItemButton", nil, holder(bag), "ContainerFrameItemButtonTemplate")
    if not ok then return nil end
    b = made
    b:SetID(slot)
    b:SetSize(SIZE, SIZE)
    pool[bag][slot] = b
  end
  return b
end
local function each(fn)
  for bag, list in pairs(pool) do
    for slot, b in pairs(list) do if b:IsShown() then fn(b, bag, slot) end end
  end
end
-- Pour les marques et flèches des sacs (Overlays.lua, ConfortSacsIcones.lua) : aussi sur nos cases
function ns.BagViewEach(fn) if win and win:IsShown() then each(fn) end end

-- Pièce de camelote du jeu affichée sur la case (chez le marchand, coin en haut à gauche)
local function junkShown(b)
  local j = b.JunkIcon
  return type(j) == "table" and j.IsShown and j:IsShown() and true or false
end
-- Contenu d'une case, comme les sacs du jeu le dessinent (ContainerFrameMixin:UpdateItems)
-- Place vide d'un sac spécial (carquois, sac d'herbes…) : l'icône de ce sac, pâle, dans la case (19/12/2026 : « comment
-- montrer que ces places sont réservées à d'autres objets ? »)
local reserved, resTex = {}, {} -- (icône du sac spécial, par sac ; texture posée sur la case)
local function markReserved(b, bag, empty)
  local icon = empty and reserved[bag] or nil
  if icon and not resTex[b] then
    resTex[b] = b:CreateTexture(nil, "ARTWORK", nil, 1)
    resTex[b]:SetPoint("TOPLEFT", 6, -6); resTex[b]:SetPoint("BOTTOMRIGHT", -6, 6)
    pcall(resTex[b].SetDesaturated, resTex[b], true); resTex[b]:SetAlpha(0.45)
  end
  if resTex[b] then
    if icon then resTex[b]:SetTexture(icon) end
    resTex[b]:SetShown(icon and true or false)
  end
end
ns._BagReserved = function(b) return resTex[b] and resTex[b]:IsShown() and true or false end -- (tests)
-- Temps de recharge d'une case (20/12/2026 : « le tamis à sel reste bloqué sur 3 jours, il reste bien moins ») : quand
-- l'ordinateur est allumé depuis longtemps, le compteur du jeu est reparti de zéro et il donne un début de recharge dans
-- le futur ; le décompte de la case restait alors sur la durée entière. Remis en place comme ailleurs (ConfortBarre.lua)
local WRAP = 2 ^ 32 / 1000
local function fixCooldown(b, bag, slot)
  local cd = rawget(b, "Cooldown") or (b.GetName and b:GetName() and _G[b:GetName() .. "Cooldown"])
  if type(cd) ~= "table" or not (cd.SetCooldown and C_Container and C_Container.GetContainerItemCooldown and GetTime) then return end
  local ok, start, dur, enable = pcall(C_Container.GetContainerItemCooldown, bag, slot)
  if not (ok and ns.isNum(start) and ns.isNum(dur) and dur > 0) then return end
  local now = GetTime()
  if start > now and start - WRAP + dur > now and enable ~= 0 then pcall(cd.SetCooldown, cd, start - WRAP, dur) end
end
ns._BagFixCooldown = fixCooldown -- (tests)
local function paint(b, bag, slot)
  local okI, info = pcall(C_Container.GetContainerItemInfo, bag, slot)
  info = okI and type(info) == "table" and info or nil
  markReserved(b, bag, info == nil)
  local okQ, q = pcall(C_Container.GetContainerItemQuestInfo, bag, slot)
  q = okQ and type(q) == "table" and q or {}
  local tex = info and info.iconFileID
  pcall(function()
    if ClearItemButtonOverlay then ClearItemButtonOverlay(b) end
    b:SetHasItem(tex)
    b:SetItemButtonTexture(tex)
    b:SyncAppearanceWithHasItem()
    SetItemButtonQuality(b, info and info.quality, info and info.hyperlink, false, info and info.isBound)
    local m = merged[b] or ns._BankMerged[b]
    SetItemButtonCount(b, (m and ((info and info.itemID) or 0) == m.id) and mergedCount(m) or (info and info.stackCount))
    SetItemButtonDesaturated(b, (info and info.isLocked) or (info and doneID[b] == info.itemID))
    b:UpdateQuestItem(q.isQuestItem, q.questID, q.isActive)
    b:UpdateNewItem(info and info.quality)
    b:UpdateJunkItem(info and info.quality, info and info.hasNoValue)
    b:UpdateCooldown(tex)
    fixCooldown(b, bag, slot)
    b:SetReadable(info and info.isReadable)
    if b.SetMatchesSearch then b:SetMatchesSearch(not (info and info.isFiltered)) end
    if GameTooltip and GameTooltip.GetOwner then b:CheckUpdateTooltip(GameTooltip:GetOwner()) end
  end)
  -- Prix : seulement pour l'objet qu'il concerne (en combat, la case peut changer d'objet sans que les rubriques soient
  -- refaites) ; décalé quand la pièce de camelote du jeu occupe le coin (chez le marchand)
  local pt = priceText[b]
  if whereText[b] and not (info and info.itemID == priceID[b]) then whereText[b]:Hide() end
  if pt then
    if not (info and info.itemID == priceID[b]) then pt:Hide()
    else
      local junk = junkShown(b)
      pt:ClearAllPoints(); pt:SetPoint("TOPLEFT", junk and 15 or 2, -2)
    end
  end
  return info, q
end

-- Prix d'une case, et l'objet d'une quête finie (sac et banque)
local function putPrice(b, info, price, where)
  -- Prix de revente en haut à gauche de la case (le nombre de la pile reste en bas à droite)
  if price > 0 and not priceText[b] then
    priceText[b] = ns.ConfortText and ns.ConfortText(b, "bold", 10) or b:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
    priceText[b]:SetShadowOffset(1, -1)
  end
  priceID[b] = price > 0 and info and info.itemID or nil
  if priceText[b] then
    local junk = junkShown(b)
    priceText[b]:ClearAllPoints(); priceText[b]:SetPoint("TOPLEFT", junk and 15 or 2, -2)
    priceText[b]:SetText(ns.BagPriceHint(price)); priceText[b]:SetShown(price > 0)
  end
  -- Où le vendre, en toutes lettres (23/12/2026, « je ne vois pas si je vends au marchand ou à l'HV »)
  if where and not whereText[b] then
    whereText[b] = ns.ConfortText and ns.ConfortText(b, "bold", 10) or b:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
    whereText[b]:SetPoint("BOTTOMRIGHT", -2, 2); whereText[b]:SetShadowOffset(1, -1)
  end
  if whereText[b] then
    whereText[b]:SetShown(where ~= nil and price > 0)
    if where == "ah" then whereText[b]:SetText(ns.FrEn("HV", "AH")); whereText[b]:SetTextColor(0.35, 1, 0.45)
    else whereText[b]:SetText(ns.FrEn("PNJ", "NPC")); whereText[b]:SetTextColor(1, 0.82, 0) end
  end
end
local function markDone(b, info, why)
  -- Objet d'une quête finie : grisé, reconnaissable dans Inutile (et dégrisé s'il ne l'est plus)
  doneID[b] = why == "done" and info and info.itemID or nil
  pcall(SetItemButtonDesaturated, b, doneID[b] ~= nil or (info and info.isLocked) or false)
end

local function header(i)
  local h = heads[i]
  if not h then
    h = ns.ConfortText and ns.ConfortText(win, "bold", 12) or win:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    h:SetTextColor(1, 0.82, 0) -- (titres en or, comme les fenêtres du jeu)
    heads[i] = h
  end
  return h
end

-- Actions sur les rubriques (clic droit sur un titre, glisser, objet lâché)
local layout
local function keys() local out = {} for _, o in ipairs(sections()) do out[#out + 1] = o[1] end return out end
local function nameOf(key) local l = LABEL[key] or SET_LABEL[key]; return l and ns.Tr(l) or mine().custom[key] or key end
local function relayout() if win and win:IsShown() and not inCombat() then layout() end end
-- Rubrique `key` posée à la place de `target` (avant elle en remontant, après elle en descendant)
local function moveTo(key, target)
  if key == target then return end
  local list, from, to = keys(), nil, nil
  for i, k in ipairs(list) do if k == key then from = i end end
  if not from then return end
  table.remove(list, from)
  for i, k in ipairs(list) do if k == target then to = i end end
  if not to then return end
  table.insert(list, to >= from and to + 1 or to, key)
  mine().order = list
  relayout()
end
local function act(what, key, arg)
  local t = mine()
  if what == "hide" and key ~= "other" then t.hidden[key] = true
  elseif what == "show" then t.hidden[key] = nil; if t.custom[key] then fresh[key] = true end
  elseif what == "reset" then t.order = {}
  elseif what == "back" then for id, k in pairs(t.items) do if k == key then t.items[id] = nil end end
  elseif what == "new" then
    local name = type(arg) == "string" and strtrim(arg) or ""
    if name == "" then return end
    t.next = (tonumber(t.next) or 0) + 1
    local k = "c" .. t.next
    t.custom[k] = name:sub(1, 30); fresh[k] = true
    local list = keys() -- (déjà dedans, à la fin)
    if key and key ~= k then
      for i, x in ipairs(list) do if x == k then table.remove(list, i) break end end
      for i, x in ipairs(list) do if x == key then table.insert(list, i + 1, k) break end end
    end
    t.order = list
  elseif what == "ren" and t.custom[key] then
    local name = type(arg) == "string" and strtrim(arg) or ""
    if name ~= "" then t.custom[key] = name:sub(1, 30) end
  elseif what == "del" and t.custom[key] then
    t.custom[key], t.hidden[key] = nil, nil
    if ns.ForgetGearSet and ns.charKey then ns:ForgetGearSet("w:" .. key); ns:ForgetGearSet("b:" .. key) end
    for i, x in ipairs(t.order) do if x == key then table.remove(t.order, i) break end end
    for id, k in pairs(t.items) do if k == key then t.items[id] = nil end end
  end
  relayout()
end
ns._BagSectionAct = act -- (tests)
ns._BagSectionMove = moveTo -- (tests)
-- Objet tenu par la souris lâché sur un titre : rangé dans cette rubrique pour de bon (il revient à sa case)
local function file(id, key)
  local t = mine()
  t.items[id] = natural[id] ~= key and key or nil
  local link = ns.ItemLinkOrName and ns:ItemLinkOrName(id) or tostring(id)
  ns.Notice(string.format(ns.FrEn("%s : rangé dans « %s ».", "%s: filed in “%s”."), link, nameOf(key)))
  relayout()
end
local function drop(key)
  if not GetCursorInfo then return false end
  local kind, id = GetCursorInfo()
  if kind ~= "item" or not ns.isNum(id) or key == "free" then return false end
  held = nil
  ClearCursor()
  file(id, key)
  return true
end
ns._BagSectionDrop = drop -- (tests)
-- Objet du sac lâché sur un objet d'une autre rubrique : il y est rangé pour de bon, comme sur son titre (avant, il changeait
-- seulement de case et revenait à sa place). Appelé après que le jeu a pris ou posé l'objet ; rien n'est déplacé par l'addon.
local function picked(bag, slot)
  if not (win and win:IsShown() and editOn() and GetCursorInfo) then held = nil return end
  local kind, id = GetCursorInfo()
  local cat = slotCat[bag] and slotCat[bag][slot]
  if kind == "item" and ns.isNum(id) then held = cat and { id = id, cat = cat } or nil return end
  local h = held
  held = nil
  if kind or not (h and cat) or cat == "free" or cat == h.cat then return end
  file(h.id, cat)
end
ns._BagSectionPicked = picked -- (tests)
local function menu(anchor)
  local t, key = mine(), anchor.key
  local e = { { header = anchor.label } }
  if key ~= "other" then e[#e + 1] = { "hide", ns.FrEn("Cacher cette rubrique (ses objets vont dans « Autres »)", "Hide this section (its items go to “Other”)") } end
  if t.custom[key] then
    e[#e + 1] = { "ren", ns.FrEn("Renommer…", "Rename…") }
    e[#e + 1] = { "del", ns.FrEn("Supprimer (ses objets reprennent leur place)", "Delete (its items go back to their place)") }
  end
  for _, k in pairs(t.items) do
    if k == key then e[#e + 1] = { "back", ns.FrEn("Remettre à leur place les objets rangés ici", "Put the items filed here back in their place") } break end
  end
  e[#e + 1] = { "new", ns.FrEn("Nouvelle rubrique…", "New section…") }
  local hidden = {}
  for _, o in ipairs(sections()) do if t.hidden[o[1]] then hidden[#hidden + 1] = o end end
  if #hidden > 0 then
    e[#e + 1] = { header = ns.FrEn("Rubriques cachées : remontrer", "Hidden sections: show again") }
    for _, o in ipairs(hidden) do e[#e + 1] = { "show:" .. o[1], o.custom and o[2] or ns.Tr(o[2]) } end
  end
  local void = {}
  for _, o in ipairs(sections()) do if o.custom and not t.hidden[o[1]] and #((ns._BagViewGroups or {})[o[1]] or {}) == 0 and o[1] ~= key then void[#void + 1] = o end end
  if #void > 0 then
    e[#e + 1] = { header = ns.FrEn("Tes rubriques vides : montrer", "Your empty sections: show") }
    for _, o in ipairs(void) do e[#e + 1] = { "show:" .. o[1], o[2] } end
  end
  if #t.order > 0 then e[#e + 1] = { "reset", ns.FrEn("Remettre l'ordre d'origine", "Restore the original order") } end
  local open = ns._OpenChoiceMenu
  if not open then return end
  open(anchor, e, function(v)
    local what, other = v:match("^(%a+):?(.*)$")
    if what == "show" then act("show", other)
    elseif what == "new" then
      ns.Ask({ text = ns.FrEn("Nom de ta nouvelle rubrique :", "Name of your new section:"), edit = "", max = 30,
        accept = ns.FrEn("Créer", "Create"), cancel = CANCEL or "Annuler", onAccept = function(name) act("new", key, name) end })
    elseif what == "ren" then
      ns.Ask({ text = ns.FrEn("Nouveau nom de la rubrique :", "New name of the section:"), edit = t.custom[key] or "", max = 30,
        accept = OKAY or "OK", cancel = CANCEL or "Annuler", onAccept = function(name) act("ren", key, name) end })
    else act(what, key) end
  end)
end
-- Tes rubriques à toi qui contiennent de l'équipement : « Mettre » dans leur titre (tout d'un clic), puis « Remettre » (Ensembles.lua)
local function inside(key) return function(id) return mine().items[id] == key end end
local function wearText(key)
  if not (mine().custom[key] and ns.SectionGear) then return nil end
  local ok, what = pcall(ns.SectionGear, ns, key, inside(key))
  if not ok or not what then return nil end
  return what, what == "back" and ns.FrEn("Remettre", "Put back") or ns.FrEn("Mettre", "Wear")
end
function ns._BagSectionWear(key)
  if not (mine().custom[key] and ns.WearSection) then return nil end
  return ns:WearSection(key, nameOf(key), inside(key))
end
-- Trait doré à gauche de la rubrique visée pendant qu'on en glisse une
local mark
ns._BagSectionHits = hits -- (tests)
local function overHit(except)
  for _, b in ipairs(hits) do if b:IsShown() and b ~= except and b:IsMouseOver() then return b end end
end
local function hit(n)
  local b = hits[n]
  if b then return b end
  b = CreateFrame("Button", nil, win)
  b:RegisterForClicks("LeftButtonUp", "RightButtonUp"); b:RegisterForDrag("LeftButton")
  b:SetFrameLevel(win:GetFrameLevel() + 5)
  b.hl = b:CreateTexture(nil, "HIGHLIGHT"); b.hl:SetAllPoints(); b.hl:SetColorTexture(1, 0.82, 0, 0.08)
  b:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:AddLine(self.label, 1, 0.82, 0)
    if self.wear == "wear" then GameTooltip:AddLine(ns.FrEn("Clic : mettre tout l'équipement rangé ici.", "Click: wear all the gear filed here."), 0.3, 0.75, 1, true)
    elseif self.wear == "back" then GameTooltip:AddLine(ns.FrEn("Clic : remettre ce que tu portais avant.", "Click: put back what you wore before."), 0.3, 0.75, 1, true) end
    GameTooltip:AddLine(ns.FrEn("Glisse le titre pour déplacer la rubrique.", "Drag the title to move the section."), 1, 1, 1, true)
    GameTooltip:AddLine(ns.FrEn("Lâche un objet sur le titre : il sera toujours rangé ici.", "Drop an item on the title: it will always be filed here."), 1, 1, 1, true)
    GameTooltip:AddLine(ns.FrEn("Clic droit : cacher, créer ta rubrique, remettre l'ordre.", "Right-click: hide, create your own section, restore the order."), 0.7, 0.7, 0.7, true)
    GameTooltip:Show()
  end)
  b:SetScript("OnLeave", function() GameTooltip:Hide() end)
  b:SetScript("OnReceiveDrag", function(self) drop(self.key) end)
  b:SetScript("OnClick", function(self, btn)
    if drop(self.key) then return end
    if btn == "RightButton" then menu(self) elseif self.wear then ns._BagSectionWear(self.key) end
  end)
  b:SetScript("OnDragStart", function(self)
    if inCombat() then return end
    if not mark then mark = win:CreateTexture(nil, "OVERLAY"); mark:SetColorTexture(1, 0.82, 0, 0.9); mark:SetWidth(2) end
    self:SetAlpha(0.5)
    self:SetScript("OnUpdate", function()
      local o = overHit(self)
      if o then mark:ClearAllPoints(); mark:SetPoint("TOPLEFT", o, "TOPLEFT", 0, 0); mark:SetHeight(HEAD); mark:Show() else mark:Hide() end
    end)
  end)
  b:SetScript("OnDragStop", function(self)
    self:SetScript("OnUpdate", nil); self:SetAlpha(1)
    if mark then mark:Hide() end
    local o = overHit(self)
    if o and not inCombat() then moveTo(self.key, o.key) end
  end)
  hits[n] = b
  return b
end

-- Bas du sac (22/12/2026, « ne pas afficher les marques dans les sacs mais avec l'argent, pareil pour l'honneur et les
-- autres monnaies » ; « les munitions en bas à gauche, 1587/3200 ») : deux options. Un objet que tu as rangé toi-même dans
-- une rubrique y reste. Clic sur une marque ou sur les munitions : leurs cases reviennent, jusqu'à la fermeture du sac.
-- (sans les étendards, qui s'utilisent ; le nombre : le plus que tu peux en avoir, ItemSparse MaxCount du client 1.60.1.71542)
local HONOR_MARKS = { [19322] = 10, [20558] = 30, [20559] = 30, [20560] = 30, [274895] = 30 }
local HONOR_CUR = 1792 -- (« Points d'honneur », CurrencyTypes du client Forever)
local SHARD = 6265 -- (fragment d'âme : une case chacun, le sac d'âme dit combien il en tient)
local low = { ammo = {}, marks = {}, regs = {}, slots = 0, souls = 0 } -- nombre par objet ; cases des carquois et gibernes
local reveal = {} -- ammo, marks, regs : remontrés dans le sac
local function lowOn(k) return ns:ConfortOn(k == "marks" and "bagLowMoney" or "bagLowAmmo") end
-- Composants de la classe connectée (22/12/2026, « optimisé pour la classe du joueur connecté » ; liste : ConfortBarre.lua)
local function myReagents() return (ns.CLASS_REAGENTS or {})[select(2, UnitClass("player")) or ""] or {} end
local function isReagent(id)
  for _, r in ipairs(myReagents()) do if r == id then return true end end
  return false
end
local function lowKind(info, cat)
  if cat == "ammo" then return lowOn("ammo") and "ammo" or nil end
  if info and cat ~= "marks" and isReagent(info.itemID) then return lowOn("regs") and "regs" or nil end
  if cat ~= "marks" or not lowOn("marks") then return nil end
  if HONOR_MARKS[info.itemID] or named(info, "Marque d'honneur", "Mark of Honor") or named(info, "Marque d’honneur", "Mark of Honor") then return "marks" end
end
local function textW(fs)
  local tw, icons = fs.GetStringWidth and fs:GetStringWidth() or 0, 0
  local plain = (fs:GetText() or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", function() icons = icons + 1; return "" end)
  return math.ceil(math.max(ns.isNum(tw) and tw or 0, #plain * 6.5 + icons * 13))
end
-- Monnaies que tu as : { id, n, icon } ; le jeu ne liste pas une catégorie repliée, d'où les numéros déjà vus, gardés
local function currencies()
  local C, out = C_CurrencyInfo, {}
  if not (C and C.GetCurrencyInfo) then return out end
  local known = type(ns.db.bagCur) == "table" and ns.db.bagCur or {}
  ns.db.bagCur = known
  local unused = {}
  local okN, n = pcall(function() return C.GetCurrencyListSize() end)
  for i = 1, math.min(okN and ns.isNum(n) and n or 0, 200) do
    local ok, x = pcall(C.GetCurrencyListInfo, i)
    if ok and type(x) == "table" and not x.isHeader and ns.isNum(x.currencyID) then
      if x.isTypeUnused then unused[x.currencyID] = true else known[x.currencyID] = true end
    end
  end
  local first, ids = { HONOR_CUR, ns.REAL_CURRENCY }, {}
  for _, id in ipairs(first) do ids[#ids + 1] = id; first[id] = true end
  local rest = {}
  for id in pairs(known) do if not first[id] then rest[#rest + 1] = id end end
  table.sort(rest)
  for _, id in ipairs(rest) do ids[#ids + 1] = id end
  for _, id in ipairs(ids) do
    local ok, x = pcall(C.GetCurrencyInfo, id)
    if not unused[id] and ok and type(x) == "table" and ns.isNum(x.quantity) and x.quantity > 0 then out[#out + 1] = { cur = id, n = x.quantity, icon = x.iconFileID } end
  end
  return out
end
local function itemIconOf(id)
  local ok, t = pcall(function() return C_Item.GetItemIconByID(id) end)
  return ok and t or "Interface\\Icons\\INV_Misc_QuestionMark"
end
local function sorted(list)
  local out = {}
  for id, n in pairs(list) do out[#out + 1] = { id = id, n = n } end
  table.sort(out, function(a, b) if a.n ~= b.n then return a.n > b.n end return a.id < b.id end)
  return out
end
local cells, ammoCell, regCells = {}, nil, {}
local function newCell()
  local b = CreateFrame("Button", nil, win); b:SetHeight(16); b:SetFrameLevel(win:GetFrameLevel() + 5)
  b.icon = b:CreateTexture(nil, "ARTWORK"); b.icon:SetSize(14, 14); b.icon:SetPoint("LEFT"); b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  b.text = ns.ConfortText and ns.ConfortText(b, "medium", 12) or b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  b.text:SetPoint("LEFT", 18, 0)
  b.x = false
  b:SetScript("OnEnter", function(self)
    local x = self.x
    if not x then return end
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    if x.sales then ns.SalesTip(GameTooltip)
    elseif x.cur then pcall(GameTooltip.SetCurrencyByID, GameTooltip, x.cur)
    elseif x.id then pcall(GameTooltip.SetItemByID, GameTooltip, x.id)
    else
      ns.TrAdd(GameTooltip, "Munitions", 1, 0.82, 0)
      for _, a in ipairs(sorted(low.ammo)) do
        local ok, name = pcall(function() return C_Item.GetItemNameByID(a.id) end)
        GameTooltip:AddDoubleLine(ok and ns.isStr(name) and name or ns.KeptItemName(a.id) or "?", tostring(a.n), 1, 1, 1, 1, 1, 1)
      end
    end
    if x.kind then ns.TrAdd(GameTooltip, reveal[x.kind] and "Clic : les retirer des cases du sac" or "Clic : les montrer dans le sac", 0.6, 0.6, 0.6) end
    GameTooltip:Show()
  end)
  b:SetScript("OnLeave", function() GameTooltip:Hide() end)
  b:SetScript("OnClick", function(self)
    local k = self.x and self.x.kind
    if not k or inCombat() then return end
    reveal[k] = not reveal[k] or nil; GameTooltip:Hide(); layout()
  end)
  return b
end
local function fill(b, x, s)
  b.x = x; b.icon:SetTexture(x.icon); b.text:SetText(s); b.w = 18 + textW(b.text); b:SetWidth(b.w); b:Show()
end
-- Ton or, puis entre parenthèses, en gris et en po seulement, ce que tu aurais en vendant tout : ton or plus les rubriques affichées avec un prix (Inutile, Artisanat, Lié quand équipé ;
-- 23/12/2026, « ajoute (+ xxx) en prenant en compte les po des autres catégories que j'ai affichées »)
local bagWorth = 0
local function setMoney()
  if not (win.money and GetMoney) then return end
  local m, plus = GetMoney(), ""
  -- (24/12/2026 : l'argent du courrier compte aussi, celui qui arrive comme celui qui t'attend à la boîte)
  local okS, sales = pcall(function() return ns.SalesPending and ns:SalesPending() end)
  local more = bagWorth + (okS and type(sales) == "table" and (sales.coming or 0) + (sales.here or 0) or 0)
  if more > 0 and math.floor((m + more) / 10000) > math.floor(m / 10000) and ns:ConfortOn("bagMoneyPlus") then plus = " |cffa8a8a8(" .. ns.BigNum(math.floor((m + more) / 10000)) .. ")|r" end
  win.money:SetText(ns.MoneyShort(m) .. plus)
end
-- Dessine le bas du sac ; donne la hauteur en plus quand tout ne tient pas sur une ligne
local function drawLow()
  setMoney()
  local ammo, stack = sorted(low.ammo), nil
  if lowOn("ammo") and (#ammo > 0 or low.slots > 0) then
    local total = 0
    for _, a in ipairs(ammo) do total = total + a.n end
    if ammo[1] then local ok, n = pcall(function() return C_Item.GetItemMaxStackSizeByID(ammo[1].id) end); stack = ok and ns.isNum(n) and n > 1 and n or nil end
    ammoCell = ammoCell or newCell()
    ammoCell:ClearAllPoints(); ammoCell:SetPoint("BOTTOMLEFT", win, "BOTTOMLEFT", PAD, 6)
    fill(ammoCell, { kind = "ammo", icon = ammo[1] and itemIconOf(ammo[1].id) or low.icon or "Interface\\Icons\\INV_Misc_Quiver_09" }, total .. (low.slots > 0 and "/" .. low.slots * (stack or 200) or ""))
  elseif ammoCell then ammoCell:Hide() end
  -- Composants de ta classe, à la suite, dans l'ordre de la liste
  local left, at, nReg = ammoCell and ammoCell:IsShown() and ammoCell.w + 12 or 0, ammoCell and ammoCell:IsShown() and ammoCell or nil, 0
  if lowOn("regs") then
    for _, id in ipairs(myReagents()) do
      local n, holds = low.regs[id], id == SHARD and low.souls or 0
      if n or holds > 0 then
        nReg = nReg + 1
        local b = regCells[nReg] or newCell(); regCells[nReg] = b
        fill(b, { kind = "regs", id = id, icon = itemIconOf(id) }, (n or 0) .. (holds > 0 and "/" .. holds or ""))
        b:ClearAllPoints()
        if at then b:SetPoint("LEFT", at, "RIGHT", 12, 0) else b:SetPoint("BOTTOMLEFT", win, "BOTTOMLEFT", PAD, 6) end
        at, left = b, left + b.w + 12
      end
    end
  end
  for i = nReg + 1, #regCells do regCells[i]:Hide() end
  local list, rows = {}, 0
  -- Argent de l'hôtel des ventes pas encore reçu (gris), ou qui t'attend à la boîte aux lettres (vert)
  local sales = ns:ConfortOn("bagSales") and ns.SalesPending and ns:SalesPending()
  if sales then
    local wait = #sales.list > 0
    list[1] = { sales = true, wait = wait, icon = "Interface\\Icons\\INV_Letter_15",
      s = wait and (sales.coming > 0 and "+ " .. ns.MoneyShort(sales.coming) or ns.N(#sales.list, ns.FrEn("vente", "sale"), ns.FrEn("ventes", "sales"))) or sales.here > 0 and ns.MoneyShort(sales.here) or ns.FrEn("Courrier", "Mail") }
  end
  if lowOn("marks") then
    -- (de droite à gauche, en partant de l'argent)
    for _, m in ipairs(sorted(low.marks)) do list[#list + 1] = { kind = "marks", id = m.id, n = m.n, icon = itemIconOf(m.id) } end
    local cur = currencies()
    for i = #cur, 1, -1 do list[#list + 1] = cur[i] end
  end
  local room = COLS * (SIZE + GAP) - GAP
  local used, prev = textW(win.money) + 12 + left, win.money
  for i, x in ipairs(list) do
    local b = cells[i] or newCell(); cells[i] = b
    -- (marques : « 12/30 », en orange une fois au maximum : les suivantes seraient perdues)
    local top = x.kind == "marks" and (HONOR_MARKS[x.id] or 30) or nil
    fill(b, x, x.s or top and x.n .. "/" .. top or tostring(x.n))
    if x.sales then if x.wait then b.text:SetTextColor(0.66, 0.66, 0.66) else b.text:SetTextColor(0.35, 1, 0.45) end
    elseif top and x.n >= top then b.text:SetTextColor(1, 0.55, 0.2) else b.text:SetTextColor(1, 1, 1) end
    local w = b.w
    if used + w > room then rows = rows + 1; used, prev = 0, nil end
    b:ClearAllPoints()
    if prev then b:SetPoint("RIGHT", prev, "LEFT", -12, 0) else b:SetPoint("BOTTOMRIGHT", win, "BOTTOMRIGHT", -PAD, 6 + rows * 18) end
    used, prev = used + w + 12, b
  end
  for i = #list + 1, #cells do cells[i]:Hide() end
  return rows * 18
end
-- En combat, seuls les nombres changent (les cases ne peuvent pas bouger)
local function countLow()
  if not (C_Item and C_Item.GetItemCount) then return end
  for _, l in ipairs({ low.ammo, low.marks, low.regs }) do
    for id in pairs(l) do local ok, n = pcall(C_Item.GetItemCount, id); if ok and ns.isNum(n) then l[id] = n end end
  end
end
ns._BagSales = function() if win and win:IsShown() then drawLow() end end
ns._BagLow = function() return ammoCell, cells, regCells end -- (tests)

-- « Piles identiques réunies » : ce qui s'empile, par numéro ; le reste, seulement si le lien entier est le même
local stacks = {}
local function stackKey(x)
  if x.id == 0 then return 0 end
  if stacks[x.id] == nil then
    local ok, max = pcall(function() return C_Item.GetItemMaxStackSizeByID(x.id) end)
    if ok and ns.isNum(max) then stacks[x.id] = max > 1 end -- (objet pas encore connu du jeu : redemandé)
  end
  if stacks[x.id] or x.n > 1 then return x.id end
  return ns.isStr(x.link) and x.link or x.id
end
-- Rubriques refaites : chaque case va dans celle de son contenu, triée par qualité puis objet
local laidOut = false
function layout()
  if not win then return end
  local groups = {}
  local list0, edit, t = sections(), editOn(), mine()
  for _, o in ipairs(list0) do groups[o[1]] = {} end
  local free = 0
  merged = {}
  low = { ammo = {}, marks = {}, regs = {}, slots = 0, souls = 0 }
  local stackOn, freeOne = ns:ConfortOn("bagStack"), ns:ConfortOn("bagFreeOne")
  for _, bag in ipairs(bags()) do
    local ok, n = pcall(C_Container.GetContainerNumSlots, bag)
    n = ok and n or 0
    -- Sac spécial (carquois, giberne, sac d'herbes…) : ses places vides ne prennent que son genre d'objet, le jeu ne
    -- les compte pas comme libres (19/12/2026 : « 37 places libres, 35 sur mon sac ») ; montrées avec ce qu'elles
    -- prennent
    local okF, _, family = pcall(C_Container.GetContainerNumFreeSlots, bag)
    family = okF and ns.isNum(family) and family or 0
    local special = family ~= 0 and (family % 4 ~= 0 and "ammo" or family == 4 and "other" or "prof") or nil
    reserved[bag] = nil
    if special and bag > 0 and GetInventoryItemTexture and C_Container.ContainerIDToInventoryID then
      local okT, icon = pcall(function() return GetInventoryItemTexture("player", C_Container.ContainerIDToInventoryID(bag)) end)
      reserved[bag] = okT and icon or nil
    end
    if special == "ammo" then low.slots = low.slots + n; low.icon = reserved[bag] end
    if family == 4 then low.souls = low.souls + n end
    for slot = 1, n do
      local b = button(bag, slot)
      if b then
        local info, q = paint(b, bag, slot)
        local cat, why = ns.BagCategory(info, q)
        if cat == "free" and special then cat = special end
        if cat == "free" then free = free + 1 end
        local price, where = 0, nil
        if PRICED[cat] then price, where = shownPrice(info, cat) end
        local cat0 = cat
        cat = setCat(cat, info and info.itemID)
        if info and info.itemID then natural[info.itemID] = cat end
        if edit then cat = placed(cat, info and info.itemID, t) end
        -- Montré en bas du sac plutôt que dans une case
        local kind = lowKind(info, cat0)
        if kind and edit and info and t.items[info.itemID] then kind = nil end
        if kind and info then low[kind][info.itemID] = (low[kind][info.itemID] or 0) + (info.stackCount or 1) end
        local away = kind and not reveal[kind]
        if away then b:Hide() end
        local g = away and {} or groups[cat] or groups.other
        slotCat[bag] = slotCat[bag] or {}; slotCat[bag][slot] = groups[cat] and cat or "other"
        g[#g + 1] = { b = b, q = info and info.quality or -1, id = info and info.itemID or 0, bag = bag, slot = slot, price = price, done = why == "done", n = info and info.stackCount or 1, link = info and info.hyperlink }
        putPrice(b, info, price, where)
        markDone(b, info, why)
      end
    end
    -- Sac retiré ou plus petit : ses cases en trop sont cachées
    for slot, b in pairs(pool[bag] or {}) do if slot > n then b:Hide() end end
  end
  for bag, list in pairs(pool) do
    local still = false
    for _, x in ipairs(bags()) do if x == bag then still = true end end
    if not still then for _, b in pairs(list) do b:Hide() end end
  end
  local y, hi = -34, 0
  local shelfX, shelfH = 0, 0 -- (ligne de rubriques en cours : largeur prise, hauteur)
  for _, h in ipairs(heads) do h:Hide() end
  for _, b in ipairs(hits) do b:Hide() end
  local shown = 0
  bagWorth = 0
  for _, o in ipairs(list0) do
    local list = groups[o[1]]
    if #list > 0 or (o.custom and not t.hidden[o[1]] and (carry or fresh[o[1]] or wearText(o[1]) == "back")) then
      shown = shown + 1
      local i = shown
      if o[1] ~= "free" then
        table.sort(list, o[1]:find("^set%-") and bySet or function(a, c)
          if a.q ~= c.q then return a.q > c.q end
          if a.id ~= c.id then return a.id < c.id end
          if a.bag ~= c.bag then return a.bag < c.bag end
          return a.slot < c.slot
        end)
      end
      local h = header(i)
      h:ClearAllPoints(); h:SetPoint("TOPLEFT", win, "TOPLEFT", PAD, y)
      local total, slots = 0, 0
      for _, x in ipairs(list) do if x.id ~= 0 or o[1] == "free" then slots = slots + 1 end end
      for _, x in ipairs(list) do total = total + (x.price or 0) end
      bagWorth = bagWorth + total
      -- Plus compact (19/12/2026, « optimise ») : une case par objet, le nombre total dessus (14 piles de flèches : une
      -- case) ; les places libres en une seule case, leur nombre dessus (on y lâche un objet comme dans une place libre)
      if o[1] == "free" and freeOne then
        local m = { id = 0, slots = {} }
        for k, x in ipairs(list) do m.slots[#m.slots + 1] = { x.bag, x.slot }; if k > 1 then x.b:Hide() end end
        merged[list[1].b] = m; pcall(SetItemButtonCount, list[1].b, #list)
        list = { list[1] }
      elseif o[1] ~= "free" and stackOn then
        local out, by = {}, {}
        for _, x in ipairs(list) do
          -- (seulement ce qui s'empile : deux pièces du même numéro peuvent avoir un suffixe ou un enchantement différent)
          local key = stackKey(x)
          local keep = x.id ~= 0 and by[key]
          if keep then
            keep.m.slots[#keep.m.slots + 1] = { x.bag, x.slot }; keep.price = keep.price + (x.price or 0); keep.total = keep.total + x.n
            x.b:Hide()
          else
            x.m, x.total = { id = x.id, slots = { { x.bag, x.slot } } }, x.n
            out[#out + 1] = x; by[key] = x
          end
        end
        for _, x in ipairs(out) do
          if #x.m.slots > 1 then
            merged[x.b] = x.m; pcall(SetItemButtonCount, x.b, x.total)
            if priceText[x.b] and x.price > 0 then priceText[x.b]:SetText(ns.BagPriceHint(x.price)) end
          end
        end
        list = out
      end
      h:SetText((o.custom and o[2] or ns.Tr(o[2])) .. " |cff8c8c8c" .. slots .. "|r" .. (total > 0 and ("  |cffd0d0d0" .. (ns.MoneyShort and ns.MoneyShort(total) or tostring(total)) .. "|r") or "")); h:Show()
      local wear, wtext
      if edit and o.custom then wear, wtext = wearText(o[1]) end
      if wear then h:SetText(h:GetText() .. "  |cff4db8ff" .. wtext .. "|r") end
      -- Petites rubriques côte à côte sur une même ligne (19/12/2026 : « mettre sur la même ligne les petits groupes ») :
      -- chacune prend la largeur de ses cases, ou de son titre s'il est plus long
      local cols = math.min(#list, COLS)
      -- (largeur du titre : le jeu la donne parfois trop courte juste après le texte posé, les titres se superposaient,
      -- 20/12/2026 ; au moins ce que ses lettres et ses pièces prennent)
      local tw = h.GetStringWidth and h:GetStringWidth() or 0
      local plain = (h:GetText() or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
      local icons = 0
      plain = plain:gsub("|T.-|t", function() icons = icons + 1; return "" end)
      local guess = (#plain:gsub("[\128-\191]", "")) * 7.5 + icons * 14
      tw = math.max(ns.isNum(tw) and tw or 0, guess)
      local w = math.max(cols * (SIZE + GAP) - GAP, ns.isNum(tw) and math.ceil(tw) or 0, #list == 0 and SIZE or 0)
      local rows = math.max(1, math.ceil(#list / COLS))
      if shelfX > 0 and shelfX + SEP + w > INNER then y, shelfX, shelfH = y - shelfH - 5, 0, 0 end
      local x = shelfX > 0 and shelfX + SEP or 0
      h:ClearAllPoints(); h:SetPoint("TOPLEFT", win, "TOPLEFT", PAD + x, y)
      for n, it in ipairs(list) do
        local col, row = (n - 1) % COLS, math.floor((n - 1) / COLS)
        it.b:ClearAllPoints()
        it.b:SetPoint("TOPLEFT", win, "TOPLEFT", PAD + x + col * (SIZE + GAP), y - HEAD - row * (SIZE + GAP))
        it.b:Show()
      end
      -- Titre qu'on attrape (glisser, clic droit, objet lâché dessus)
      if edit then
        local hb = hit(i)
        hb.key, hb.label, hb.wear = o[1], o.custom and o[2] or ns.Tr(o[2]), wear or false
        hb:ClearAllPoints(); hb:SetPoint("TOPLEFT", win, "TOPLEFT", PAD + x - 2, y + 2); hb:SetSize(w + 4, HEAD)
        hb:Show()
      end
      shelfX, shelfH = x + w, math.max(shelfH, HEAD + rows * (SIZE + GAP))
      hi = i
    end
  end
  y = y - shelfH - 5
  local more = drawLow()
  win:SetHeight(-y + 26 + more)
  -- Trop haute pour l'écran (sacs pleins, beaucoup de rubriques) : réduite pour tenir
  local avail = UIParent and UIParent.GetHeight and UIParent:GetHeight()
  if ns.isNum(avail) and avail > 200 then win:SetScale(math.min(1, (avail - 60) / (-y + 26 + more))) end
  win.right:SetText(string.format(ns.Tr(free > 1 and "%d places libres" or "%d place libre"), free))
  laidOut = true
  ns._BagViewGroups = groups -- (tests)
  if ns.ScheduleBagIcons then ns.ScheduleBagIcons() end
  if ns.ScheduleBagArrows then ns:ScheduleBagArrows() end
end
ns._BagViewLayout = layout -- (tests)
ns._BagMerged = function(b) return merged[b] and mergedCount(merged[b]) end -- (tests)

-- En combat : contenu des cases redessiné sur place ; rubriques refaites à la fin du combat
local dirty = false
-- Pour la banque rangée comme le sac (SacsBanque.lua) et la page « Sacs et banque »
ns._BagParts = {
  paint = paint, done = markDone,
  placed = function(cat, id) cat = setCat(cat, id); return editOn() and placed(cat, id, mine()) or cat end,
  bySet = bySet,
  price = function(b, info, cat)
    local price, where = 0, nil
    if PRICED[cat] then price, where = shownPrice(info, cat) end
    putPrice(b, info, price, where)
    return price
  end,
  priceText = function(b, price) if priceText[b] and price > 0 then priceText[b]:SetText(ns.BagPriceHint(price)) end end,
}
-- Rubrique d'un objet dont on ne sait que le numéro, le nom et la qualité (banque d'un personnage, lue plus tôt)
function ns.BagSectionOf(id, name, quality)
  local cat = ns.BagCategory({ itemID = id, itemName = name, quality = quality }, nil)
  return ns._BagParts.placed(cat, id)
end
local function refresh()
  if not (win and win:IsShown()) then return end
  if inCombat() then dirty = true; each(paint); countLow(); drawLow(); return end
  layout()
end
-- Un prix de l'hôtel des ventes vient de changer (recherche, mise en vente, lecture) : les cases suivent, comme
-- l'infobulle (24/12/2026, « grosse différence entre les prix du sac et de l'HV » : la case gardait l'ancien prix)
local pricePending = false
function ns.BagPricesSoon()
  if pricePending or not (win and win:IsShown()) then return end
  pricePending = true
  C_Timer.After(0.5, function() pricePending = false; refresh() end)
end
local pending = false
local function refreshSoon()
  if pending then return end
  pending = true
  C_Timer.After(0.05, function() pending = false; refresh() end)
end

-- Fenêtres de sacs du jeu (sacs 0 à 4 et sacs réunis) : cachées tant que la nôtre les remplace ; la banque reste au jeu
local function gameBagFrames(fn)
  pcall(function()
    if ContainerFrameUtil_EnumerateContainerFrames then
      for _, f in ContainerFrameUtil_EnumerateContainerFrames() do fn(f) end
    end
  end)
  if ContainerFrameCombinedBags then fn(ContainerFrameCombinedBags) end
end
local function isMineBag(f)
  if f == ContainerFrameCombinedBags then return true end
  local ok, id = pcall(f.GetID, f)
  local last = NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS or 4
  return ok and ns.isNum(id) and id >= 0 and id <= last
end
local function hideGame() gameBagFrames(function(f) if f:IsShown() and isMineBag(f) then f:Hide() end end) end

local EVENTS = { "BAG_UPDATE_DELAYED", "ITEM_LOCK_CHANGED", "BAG_UPDATE_COOLDOWN", "QUEST_ACCEPTED", "QUEST_REMOVED",
  "MERCHANT_SHOW", "MERCHANT_CLOSED", "PLAYER_MONEY", "INVENTORY_SEARCH_UPDATE", "PLAYER_REGEN_ENABLED", "BAG_CONTAINER_UPDATE", "CURSOR_CHANGED", "CURRENCY_DISPLAY_UPDATE" }
local function create()
  win = ns.ConfortWindow("Sacs", PAD * 2 + COLS * (SIZE + GAP) - GAP, 200, -120, function() win:Hide() end,
    { "BOTTOMRIGHT", -80, 120 })
  win:SetFrameStrata("HIGH")
  ns._BagWindow = win -- (tests)
  win.title:SetText(ns.Tr("Sacs"))
  win.money = ns.ConfortText and ns.ConfortText(win, "medium", 12) or win:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  win.money:SetPoint("BOTTOMRIGHT", -10, 8); win.money:SetText("")
  -- Roue : Réglages › Sacs (19/12/2026 : « bouton option sur le sac pour directement arriver aux options des sacs »)
  local g = CreateFrame("Button", nil, win); g:SetSize(18, 18); g:SetPoint("TOPRIGHT", -30, -6)
  g.ic = g:CreateTexture(nil, "ARTWORK"); g.ic:SetAllPoints(); g.ic:SetTexture("Interface\\Icons\\INV_Misc_Gear_01"); g.ic:SetTexCoord(0.08, 0.92, 0.08, 0.92); g.ic:SetAlpha(0.75)
  g:SetScript("OnEnter", function(self) self.ic:SetAlpha(1); GameTooltip:SetOwner(self, "ANCHOR_BOTTOM"); ns.TrAdd(GameTooltip, "Réglages des sacs", 1, 0.82, 0); GameTooltip:Show() end)
  g:SetScript("OnLeave", function(self) self.ic:SetAlpha(0.75); GameTooltip:Hide() end)
  -- (22/12/2026, « je ne trouve pas le réglage des marques » : les options du sac déjà dépliées)
  g:SetScript("OnClick", function()
    if ns._ConfortPage and on() then ns._ConfortPage.opts.bagView = true end
    if ns.ShowSettings then ns:ShowSettings("sacs") end
  end)
  win.gear = g
  win.right:ClearAllPoints(); win.right:SetPoint("TOPRIGHT", -54, -8); win.right:SetJustifyH("RIGHT")
  if win.Paint then win:Paint() end
  local ev = CreateFrame("Frame", nil, win)
  ev:SetScript("OnEvent", function(_, e, a1, a2)
    if e == "CURSOR_CHANGED" then
      local has = GetCursorInfo ~= nil and GetCursorInfo() == "item"
      -- (oublié un peu après : le jeu prévient avant que la pose soit lue)
      if not has then C_Timer.After(0.1, function() if not (GetCursorInfo and GetCursorInfo() == "item") then held = nil end end) end
      if has ~= carry then carry = has; if editOn() and next(mine().custom) then refreshSoon() end end
      return
    end
    if e == "PLAYER_REGEN_ENABLED" then if dirty then dirty = false; refreshSoon() end return end
    -- Petits changements : seulement ce qui bouge (une case verrouillée, les temps de recharge, l'or)
    if e == "ITEM_LOCK_CHANGED" then
      local b = ns.isNum(a1) and ns.isNum(a2) and pool[a1] and pool[a1][a2]
      if b then if b:IsShown() then paint(b, a1, a2) end else each(paint) end
      return
    end
    if e == "BAG_UPDATE_COOLDOWN" then each(function(b, bag, slot) pcall(b.UpdateCooldown, b, true); fixCooldown(b, bag, slot) end) return end
    if e == "CURRENCY_DISPLAY_UPDATE" then if lowOn("marks") then refreshSoon() end return end
    if e == "PLAYER_MONEY" then
      -- (l'or change de largeur : les monnaies à sa gauche suivent)
      drawLow()
      return
    end
    if e == "INVENTORY_SEARCH_UPDATE" or e == "MERCHANT_SHOW" or e == "MERCHANT_CLOSED" then each(paint); return end
    refreshSoon()
  end)
  -- Événements écoutés seulement fenêtre ouverte
  win:HookScript("OnShow", function() for _, e in ipairs(EVENTS) do pcall(ev.RegisterEvent, ev, e) end; refresh() end)
  win:HookScript("OnHide", function() ev:UnregisterAllEvents(); carry, held = false, nil; wipe(fresh); wipe(reveal) end)
  if type(UISpecialFrames) == "table" then table.insert(UISpecialFrames, win:GetName()) end -- (Échap la ferme)
end

-- Ouverture : quand le jeu ouvre ses sacs (touche B, Maj + B, marchand, banque…), la nôtre s'ouvre à leur place.
-- Basculer (B) quand la nôtre est déjà ouverte la ferme.
local wasShown -- état de notre fenêtre au début d'une ouverture demandée au jeu
local function gameOpened()
  if not on() then return end
  if not win then create() end
  -- Première ouverture en plein combat : les rubriques ne peuvent pas se faire, les sacs du jeu restent ouverts
  if inCombat() and not laidOut then return end
  if wasShown == nil then wasShown = win:IsShown(); C_Timer.After(0, function() wasShown = nil end) end
  hideGame()
  win:Show()
end
local function toggled()
  if not on() then return end
  if wasShown then hideGame(); if win then win:Hide() end end
  wasShown = nil
end
local hooked = false
local function hookGame()
  if hooked then return end
  hooked = true
  gameBagFrames(function(f) if f.HookScript then f:HookScript("OnShow", function(self) if isMineBag(self) then gameOpened() end end) end end)
  if hooksecurefunc then
    if C_Container and C_Container.PickupContainerItem then hooksecurefunc(C_Container, "PickupContainerItem", function(b, s) pcall(picked, b, s) end) end
    for _, n in ipairs({ "ToggleAllBags", "ToggleBackpack", "ToggleBag" }) do
      if type(_G[n]) == "function" then hooksecurefunc(n, toggled) end
    end
    if type(CloseAllBags) == "function" then hooksecurefunc("CloseAllBags", function() if win and on() then win:Hide() end end) end
  end
end
-- Cases du jeu créées d'avance, quelques-unes par image après la connexion (19/12/2026 : « à l'ouverture du sac il y a une
-- seconde de blocage ») : la première ouverture n'a plus une centaine de cases à fabriquer d'un coup.
local warmed = false
local function prewarm()
  if warmed or not on() then return end
  warmed = true
  if not win then create() end
  local todo = {}
  for _, bag in ipairs(bags()) do
    local ok, n = pcall(C_Container.GetContainerNumSlots, bag)
    for slot = 1, (ok and n or 0) do todo[#todo + 1] = { bag, slot } end
  end
  local i = 0
  local function step()
    if inCombat() then C_Timer.After(1, step) return end
    for _ = 1, 12 do
      i = i + 1
      local t = todo[i]
      if not t then if not laidOut and not (win and win:IsShown()) then layout(); win:Hide() end return end
      if not (pool[t[1]] and pool[t[1]][t[2]]) then local b = button(t[1], t[2]); if b then b:Hide() end end
    end
    C_Timer.After(0, step)
  end
  step()
end
ns._BagViewPrewarm = prewarm -- (tests)
ns.ConfortWhen("bagView", function(active)
  if active then hookGame(); C_Timer.After(3, prewarm)
  elseif win then win:Hide() end
end)
ns.ConfortWhen({ "bagStack", "bagSets", "bagFreeOne", "bagSectionsEdit", "bagLowMoney", "bagLowAmmo" }, function() if win and win:IsShown() then refresh() end end)
function ns.BagViewShown() return win ~= nil and win:IsShown() end
function ns.BagViewOpen() gameOpened() end -- (tests)
