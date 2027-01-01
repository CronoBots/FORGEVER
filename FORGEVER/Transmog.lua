local _, ns = ...
-- Partie « Mon personnage » : exécutée au démarrage seulement si le choix d'utilisation la comprend (Modules.lua)
ns.DeferModule("perso", function()
if not ns.HubEnv then return end
if setfenv then setfenv(1, ns.HubEnv) end

---------------------------------------------------------------------------
-- Transmogrification : les sets et ensembles d'objets de WoW Forever essayés sur ton personnage en 3D.
-- Pourquoi pas la garde-robe du jeu : sur Forever, elle ne montre que ce que tu as déjà collecté (interface de
-- Blizzard, Blizzard_Collections/Camelot/Blizzard_Wardrobe.lua : « In Camelot we dont want to show uncollected
-- appearances », C_TransmogCollection.SetUncollectedShown(false) ; l'onglet Sets n'apparaît que si
-- C_TransmogSets.HasAnyValidSets()). C_TransmogSets ne donne donc que les sets commencés (un seul, relevé en jeu),
-- et la table des sets de transmogrification du client Forever (TransmogSet, wago.tools, build 1.60.1.71309) n'en
-- définit que 9, tous de la boutique.
-- Deux sortes de sets :
--  - les sets officiels (numéro d'ensemble de chaque objet, fichiers du jeu via WoWSims Forever ; nom : le jeu,
--    C_Item.GetItemSetInfo) ;
--  - les ensembles d'apparence sans numéro officiel : pièces du même type d'armure dont le nom a la même racine
--    (« Armure / Bottes / Gants corrompus en cuir »…), au moins 3 emplacements (LooksData.lua, tools/gen_looks.py), du
--    gris à l'épique : les pièces grises, blanches et vertes que la base d'objets n'a pas viennent de LooksData.lua
--    (ns.LookItem). Sur Forever, l'apparence d'un objet gris ou blanc se collecte aussi.
-- L'apparence collectée ou non vient du jeu (C_TransmogCollection.PlayerHasTransmog). Fonctions vérifiées dans la
-- documentation d'API du client Forever (Blizzard_APIDocumentationGenerated, Gethe/wow-ui-source, branche forever).
-- Règle de Forever : on ne transmogrifie qu'en gardant le type d'armure de la pièce portée à cet emplacement
-- (tissu → tissu, cuir → cuir, mailles → mailles, plaques → plaques ; method.gg, warcrafttavern.com, mobalytics.gg).
-- Sont donc proposés les sets de tous les types d'armure que ta classe peut porter (mailles et plaques : dès le
-- niveau 40), de ton camp, sans pièce réservée à une autre classe ; chaque pièce dit si tu portes le bon
-- matériau à son emplacement. Seules les pièces visibles comptent (pas les bagues, colliers ni bijoux).
-- L'essayage se fait sur un modèle 3D de la fenêtre (DressUpModel:TryOn avec le lien de l'objet), sans rien équiper ;
-- les pièces sont posées dans des cases autour du personnage, comme sur la fiche du personnage du jeu.
---------------------------------------------------------------------------
-- Pièces visibles sur le personnage, de la tête aux pieds, puis les armes (pas les bagues, colliers ni bijoux)
local SLOT_ORDER = { INVTYPE_HEAD = 1, INVTYPE_SHOULDER = 2, INVTYPE_CLOAK = 3, INVTYPE_CHEST = 4, INVTYPE_ROBE = 4, INVTYPE_BODY = 5,
  INVTYPE_TABARD = 6, INVTYPE_WRIST = 7, INVTYPE_HAND = 8, INVTYPE_WAIST = 9, INVTYPE_LEGS = 10, INVTYPE_FEET = 11,
  INVTYPE_WEAPON = 21, INVTYPE_2HWEAPON = 21, INVTYPE_WEAPONMAINHAND = 21, INVTYPE_WEAPONOFFHAND = 22, INVTYPE_SHIELD = 22,
  INVTYPE_HOLDABLE = 22, INVTYPE_RANGED = 23, INVTYPE_RANGEDRIGHT = 23, INVTYPE_THROWN = 23 }
-- Ordre des groupes d'un même type d'armure : selon la façon d'obtenir la plupart des pièces (ns:SourceBrief)
local KIND_ORDER = { Raid = 1, Donjon = 2, PvP = 3, ["Réputation"] = 4, Artisanat = 5, ["Quête"] = 6, Vendeur = 7, Butin = 8 }
-- Emplacement du personnage où le matériau porté compte (cape, chemise, tabard, armes : toute pièce convient)
local INV_SLOT = { INVTYPE_HEAD = 1, INVTYPE_SHOULDER = 3, INVTYPE_CHEST = 5, INVTYPE_ROBE = 5, INVTYPE_WAIST = 6, INVTYPE_LEGS = 7,
  INVTYPE_FEET = 8, INVTYPE_WRIST = 9, INVTYPE_HAND = 10 }
-- Types d'armure (sous-classes d'armure du jeu) : nom de groupe, et dans une phrase
local ARMOR_NAME = { "Tissu", "Cuir", "Mailles", "Plaques" }
local ARMOR_PART = { "du tissu", "du cuir", "des mailles", "des plaques" }
local VIEW_W = DETAIL_W + 40
-- Cases autour du personnage, comme la fiche du personnage du jeu : tête, épaules, torse, poignets à gauche ;
-- mains, taille, jambes, pieds à droite (les 8 emplacements des sets de Forever) ; le reste (cape, armes) dessous
local DOLL = { INVTYPE_HEAD = 1, INVTYPE_SHOULDER = 2, INVTYPE_CHEST = 3, INVTYPE_ROBE = 3, INVTYPE_WRIST = 4,
  INVTYPE_HAND = 5, INVTYPE_WAIST = 6, INVTYPE_LEGS = 7, INVTYPE_FEET = 8 }
local DOLL_SLOT = { "HeadSlot", "ShoulderSlot", "ChestSlot", "WristSlot", "HandsSlot", "WaistSlot", "LegsSlot", "FeetSlot" }
local DOLL_NAME = { "Tête", "Épaules", "Torse", "Poignets", "Mains", "Taille", "Jambes", "Pieds" }
local SLOT, MODEL_TOP, MODEL_BOTTOM = 36, 102, 60
-- Aperçu dans une autre race, ou sur l'autre sexe : scène de la cabine d'essayage du jeu (ns.SetSceneActor, Hub.lua).
-- Autre race : ton personnage dans cette race. Autre sexe : le jeu ne sait pas changer le sexe de ton personnage ;
-- l'addon prend un vrai joueur proche de cette race et de l'autre sexe (ns.LookAlike) et lui essaie le set.
local RACES = { 1, 3, 4, 7, 2, 5, 6, 8 } -- Alliance : Humain, Nain, Elfe de la nuit, Gnome · Horde : Orc, Mort-vivant, Tauren, Troll
local RACE_FILE = { "Human", "Orc", "Dwarf", "NightElf", "Scourge", "Tauren", "Gnome", "Troll", [95] = "Skyborne", [96] = "Skyborne" }
-- (noms de secours si le jeu ne les donne pas ; le jeu les donne dans sa langue, affichés tels quels)
local RACE_FR = { "Humain", "Orc", "Nain", "Elfe de la nuit", "Mort-vivant", "Tauren", "Gnome", "Troll", [95] = "Célestin", [96] = "Célestin" }
local RACE_EN = { "Human", "Orc", "Dwarf", "Night Elf", "Undead", "Tauren", "Gnome", "Troll", [95] = "Skyborne", [96] = "Skyborne" }
-- Icônes des infobulles du jeu, dont la police n'a ni ✓ ni ✗ : celles de la vérification « Prêt ? » du groupe
-- (interface de Forever, ReadyCheck.lua : READY_CHECK_READY_TEXTURE, READY_CHECK_NOT_READY_TEXTURE)
local ICON_OK, ICON_NO = "|A:UI-LFG-ReadyMark:14:14|a", "|A:UI-LFG-DeclineMark:14:14|a"

-- Type d'armure d'une pièce de la base : 1 tissu, 2 cuir, 3 mailles, 4 plaques ; nil pour une cape, une chemise,
-- un tabard, une arme…
local function armorOf(d)
  if not d or d.loc == "INVTYPE_CLOAK" then return nil end
  if d.cls == 4 and d.sub and d.sub >= 1 and d.sub <= 4 then return d.sub end
end

-- Sets de la base : numéro d'ensemble → objets (12e champ de chaque objet de ItemsData.lua, lu une seule fois sans
-- décoder tout l'objet)
local SET_FIELD = "^" .. string.rep("[^|]*|", 11) .. "(%d+)|"
local setItems
local function itemSets()
  if setItems then return setItems end
  setItems = {}
  for id, raw in pairs(ns.ITEMS_DB or {}) do
    local s = type(raw) == "string" and tonumber(raw:match(SET_FIELD))
    if s and s > 0 then
      local t = setItems[s] or {}
      setItems[s] = t
      t[#t + 1] = id
    end
  end
  return setItems
end
-- Nom du set dans la langue du jeu
local function setName(id)
  local C = C_Item
  if C and C.GetItemSetInfo then
    local ok, n = pcall(C.GetItemSetInfo, id)
    if ok and type(n) == "string" and n ~= "" then return n end
  end
  return "Set n° " .. id
end
-- Apparence de l'objet déjà collectée ?
local function hasLook(itemID)
  local TC = C_TransmogCollection
  if not (TC and TC.PlayerHasTransmog) then return false end
  local ok, v = pcall(TC.PlayerHasTransmog, itemID)
  return ok and v == true
end

-- Un set (officiel ou ensemble d'apparence) tel que ton personnage le voit ; nil s'il n'est pas pour toi.
-- Set écarté : pièce réservée à une autre classe, ou type d'armure que ta classe ne porte pas.
-- Pièce écartée : réservée à l'autre camp (sets JcJ « Premier » : un par camp, LooksData.lua) ou pas encore dans le
-- jeu (prochaine mise à jour, raid pas encore ouvert : ns:IsOpen) ; ces dernières sont comptées pour l'infobulle.
-- Un ensemble d'apparence doit garder au moins 3 emplacements.
-- same : une même pièce existe en plusieurs versions de la même apparence (palier 1 : raid et artisanat) ; une seule
-- case par emplacement, la meilleure version, et toutes ses versions dans p.all (signalé le 11/12/2026 : « 0 / 10 »).
local function makeSet(id, ids, name, me, random, look, same)
  -- Tri sur les lignes brutes : ni set d'une autre classe, ni type d'armure que tu ne portes pas
  local mine = false
  for _, iid in ipairs(ids) do
    local armor, shut = ns.RawArmor(iid, me.class)
    if shut then return nil end
    mine = mine or (armor and me.canType[armor]) or false
  end
  if not mine then return nil end
  local pieces, count, kinds, other, ilvl, later, slots, nslots = {}, {}, {}, false, 0, {}, {}, 0
  for _, iid in ipairs(ids) do
    local d = ns.LookItem(iid)
    if d then
      if not ns.ClassAllowed(d, me.class) then other = true end
      local order = SLOT_ORDER[d.loc or ""]
      if order and d.fac ~= 0 and me.fac ~= 0 and d.fac ~= me.fac then order = nil end
      if order and ns.IsOpen and not ns:IsOpen(d, me.today) then
        later[#later + 1] = d.date
        order = nil
      end
      if order then
        local sk = d.loc == "INVTYPE_ROBE" and "INVTYPE_CHEST" or d.loc
        if not slots[sk] then slots[sk] = true; nslots = nslots + 1 end
        local armor = armorOf(d)
        if armor then count[armor] = (count[armor] or 0) + 1 end
        -- (pièce sans source connue d'un ensemble à enchantement aléatoire : butin dans le monde)
        local kind = (d.src ~= "" and ns.SourceBrief and ns:SourceBrief(d)) or (random and "Butin") or nil
        if kind then kinds[kind] = (kinds[kind] or 0) + 1 end
        ilvl = math.max(ilvl, d.ilvl or 0)
        local p = { itemID = iid, loc = d.loc, order = order, quality = d.q, armor = armor, have = hasLook(iid),
          random = random or nil, ilvl = d.ilvl or 0 }
        local twin = same and type(slots[sk]) == "table" and slots[sk]
        if twin then
          twin.all = twin.all or { twin }
          twin.all[#twin.all + 1] = p
        else
          pieces[#pieces + 1] = p
          slots[sk] = p
        end
      end
    end
  end
  -- Type du set : celui de la majorité de ses pièces d'armure (les plus lourdes l'emportent à égalité)
  local armor, best = nil, 0
  for t = 4, 1, -1 do if (count[t] or 0) > best then armor, best = t, count[t] end end
  if not (armor and me.canType[armor]) or other or (look and nslots < 3) then return nil end
  -- Groupe : la façon d'obtenir la plupart de ses pièces (raid, donjon, JcJ…)
  local kind, kn = nil, 0
  for k, n in pairs(kinds) do
    if n > kn or (n == kn and (KIND_ORDER[k] or 9) < (KIND_ORDER[kind] or 9)) then kind, kn = k, n end
  end
  for i, p in ipairs(pieces) do
    if p.all then
      table.sort(p.all, function(x, y) if x.ilvl ~= y.ilvl then return x.ilvl > y.ilvl end return x.itemID < y.itemID end)
      local best, have = {}, false
      for _, x in ipairs(p.all) do have = have or x.have end
      for k, v in pairs(p.all[1]) do best[k] = v end
      best.all, best.have = p.all, have
      pieces[i] = best
    end
  end
  table.sort(pieces, function(x, y) if x.order ~= y.order then return x.order < y.order end return x.itemID < y.itemID end)
  local have, q = 0, 0
  for _, p in ipairs(pieces) do
    if p.have then have = have + 1 end
    q = math.max(q, p.quality or 1)
  end
  -- Pièces pas encore dans le jeu : combien, et la date d'ouverture la plus proche
  table.sort(later)
  return { id = id, name = name, label = kind, ilvl = ilvl, pieces = pieces, have = have, total = #pieces, armor = armor,
    quality = q, later = #later > 0 and #later or nil, laterDate = later[1] }
end

-- Sous un même numéro, le jeu range parfois plusieurs panoplies complètes et différentes (une par rôle : druide, chaman,
-- paladin, prêtre) : une par une, dans l'ordre de leurs objets. Rien à séparer : la liste telle quelle.
local function panoplies(ids)
  local list, out, seen = {}, {}, nil
  for _, id in ipairs(ids) do list[#list + 1] = id end
  table.sort(list)
  for _, id in ipairs(list) do
    local d = ns.LookItem(id)
    local k = d and armorOf(d) and SLOT_ORDER[d.loc or ""]
    if k then
      if not seen or seen[k] then seen = {}; out[#out + 1] = {} end
      seen[k] = true
      table.insert(out[#out], id)
    end
  end
  if #out < 2 then return { ids } end
  for _, t in ipairs(out) do if #t < 5 then return { ids } end end
  return out
end

-- Sets proposés à ton personnage (gardés le temps de la session ; relus quand ta collection change, et le jour où
-- du contenu ouvre : ns.ContentToday)
local cache, cacheDay
function ns.TransmogSets()
  if not (ns.ITEMS_DB and ns.DBItem) then return nil end
  local today = ns.ContentToday and ns.ContentToday() or nil
  if cache and cacheDay == today then return cache end
  local class = select(2, UnitClass("player")) or ""
  local faction = UnitFactionGroup and UnitFactionGroup("player")
  local me = { class = class, canType = ns.ARMOR_OK and ns.ARMOR_OK[class] or {}, today = today,
    fac = faction == "Alliance" and 1 or (faction == "Horde" and 2 or 0) }
  local out = {}
  for setID, ids in pairs(itemSets()) do
    local known = ns.SETS and ns.SETS[setID]
    local same = known and known.n ~= nil
    for k, list in ipairs(same and { ids } or panoplies(ids)) do
      local s = makeSet(k == 1 and setID or setID .. "-" .. k, list, nil, me, nil, nil, same)
      if s then s.name = setName(setID) .. (k > 1 and " (" .. k .. ")" or ""); out[#out + 1] = s end
    end
  end
  -- Ensembles d'apparence (sans numéro officiel) : nom dans la langue de l'addon
  for _, L in ipairs(ns.LOOKS or {}) do
    local s = makeSet(L.k, L.i or {}, (ns.LANG == "en" and L.en) or L.fr or L.k, me, L.r == 1, true)
    if s then s.look, s.other = true, ns.LANG == "en" and L.fr or L.en; out[#out + 1] = s end
  end
  -- Du type le plus lourd au plus léger, puis raid, donjon, JcJ…, puis du meilleur niveau d'objet au plus faible
  table.sort(out, function(x, y)
    if x.armor ~= y.armor then return x.armor > y.armor end
    local kx, ky = KIND_ORDER[x.label or ""] or 9, KIND_ORDER[y.label or ""] or 9
    if kx ~= ky then return kx < ky end
    if x.ilvl ~= y.ilvl then return x.ilvl > y.ilvl end
    if x.name ~= y.name then return x.name < y.name end
    return tostring(x.id) < tostring(y.id)
  end)
  cache, cacheDay = out, today
  return out
end
function ns.InvalidateTransmog() cache = nil end

-- Type d'armure d'un objet porté : la base de l'addon, sinon le jeu (C_Item.GetItemInfoInstant) ; 0 : autre chose
local function wornType(id)
  local d = ns.DBItem and ns.DBItem(id)
  if d then return armorOf(d) or 0 end
  local f = C_Item and C_Item.GetItemInfoInstant
  if f then
    local ok, _, _, _, loc, _, cls, sub = pcall(f, id)
    if ok and cls == 4 and loc ~= "INVTYPE_CLOAK" and sub and sub >= 1 and sub <= 4 then return sub end
  end
  return 0
end
-- Matériau porté à chaque emplacement : 1 à 4 (type d'armure), 0 (autre chose), false (rien d'équipé)
local function wornArmor()
  local w = {}
  for _, slot in pairs(INV_SLOT) do
    if w[slot] == nil then
      local link = GetInventoryItemLink and GetInventoryItemLink("player", slot)
      local id = link and tonumber(tostring(link):match("item:(%d+)"))
      w[slot] = id and wornType(id) or false
    end
  end
  return w
end
-- La pièce garde-t-elle le matériau que tu portes à son emplacement ? true / false, et ce que tu y portes ;
-- nil : toute pièce convient (cape, chemise, tabard, arme…)
local function matOK(p, worn)
  local slot = p.armor and INV_SLOT[p.loc or ""]
  if not slot then return nil end
  return worn[slot] == p.armor, worn[slot]
end
-- Emplacements du set au bon matériau ; « short » : texte court pour la colonne de droite de la liste
local function matText(set, worn, short)
  local n, ok, any = 0, 0, false
  for _, p in ipairs(set.pieces) do
    local m, on = matOK(p, worn)
    if m ~= nil then n = n + 1; any = any or on ~= false; if m then ok = ok + 1 end end
  end
  if n == 0 or not any then return nil end -- (rien de porté à ces emplacements : rien à comparer)
  if ok == n then return not short and "|cff4dff66Bon matériau partout pour ce que tu portes|r" or nil end -- (liste : seulement quand il en manque)
  return string.format(short and "|cffffb84d%d / %d au bon matériau|r" or "|cffffb84d%d / %d au bon matériau pour ce que tu portes|r", ok, n)
end
-- Mailles ou plaques avant le niveau 40 : pas encore portables
local function lateArmor(t)
  local late = ns.LATE_ARMOR and ns.LATE_ARMOR[select(2, UnitClass("player")) or ""]
  return late ~= nil and late == t and (UnitLevel("player") or 60) < 40
end

---------------------------------------------------------------------------
-- Comment obtenir chaque pièce : la source de la base de l'addon (donjon ou raid et son boss, quête, vendeur,
-- artisanat, réputation, JcJ : WoWSims Forever, QuestieDB)
---------------------------------------------------------------------------
-- Recette d'artisanat (source « c:métier:sort ») : compétence requise et où apprendre la recette
-- (données des métiers de Forever, RecipesData.lua)
local recipeOf = {}
local function recipeText(spell)
  spell = tonumber(spell)
  if not (spell and ns.RECIPES and ns.ProfessionRecipes) then return nil end
  if recipeOf[spell] == nil then
    recipeOf[spell] = false
    for line, rows in pairs(ns.RECIPES) do
      for _, raw in ipairs(rows) do
        if tonumber(raw:match("^(%d+)|")) == spell then
          for _, r in ipairs(ns.ProfessionRecipes(line)) do if r.spell == spell then recipeOf[spell] = r end end
          break
        end
      end
      if recipeOf[spell] then break end
    end
  end
  local r = recipeOf[spell]
  if not r then return nil end
  local how = {}
  for ch in (r.src or ""):gmatch("%a") do
    local w = ns.PROF_SOURCE_FR and ns.PROF_SOURCE_FR[ch]
    if w then how[#how + 1] = w end
  end
  local where = ns.RecipeWhere and ns:RecipeWhere(r) or {}
  local rep = ns.RecipeRep and ns:RecipeRep(r)
  return "compétence " .. (r.skill or 0) .. (#how > 0 and (" · recette : " .. table.concat(how, " ou ")) or "")
    .. (#where > 0 and (" (" .. table.concat(where, ", ", 1, math.min(#where, 2)) .. ")") or "")
    .. (rep and (" · " .. rep) or "")
end
-- Source d'une pièce : catégorie, lieu (pour le résumé du set) et, avec « full », le texte complet (réputation et
-- date d'ouverture relues à chaque fois). Pièce à enchantement aléatoire sans source connue : butin dans le monde
-- (objets verts « … de l'aigle », « … du singe » : base WoWSims Forever, randomSuffixOptions).
local function pieceSource(p, full)
  local d = p.itemID and ns.LookItem(p.itemID)
  if d and d.src ~= "" and not (p.random and d.src == "w") and ns.SourceText then
    local kind, place = ns:SourceBrief(d)
    if not full then return kind, place end
    full = ns:SourceText(d, true) -- (sans la chance : les pièces d'un même boss sont regroupées sous lui)
    local t, _, spell = ns.ParseSource(d.src)
    local rt = t == "c" and recipeText(spell)
    if rt then full = full .. ", " .. rt end
    if ns.IsOpen and not ns:IsOpen(d) and ns.OpenDateText then full = full .. " · |cffffb84d" .. ns.OpenDateText(d) .. "|r" end
    return kind, place, full
  end
  if p.random then return "Butin", nil, "Butin dans le monde (enchantement aléatoire)" end
end
-- Texte d'une source pour une infobulle du jeu : ✓ (réputation atteinte, ns:SourceText) en icône
local function tipText(s)
  return (tostring(s or "Source inconnue"):gsub("✓", ICON_OK))
end
-- Butin dans le monde : le niveau des pièces dit où chercher (un monstre donne des objets de son niveau, à peu près)
local function worldDrop(set)
  local lo, hi
  for _, p in ipairs(set.pieces) do
    local d = pieceSource(p) == "Butin" and ns.LookItem(p.itemID)
    if d and (d.ilvl or 0) > 0 then lo, hi = math.min(lo or 999, d.ilvl), math.max(hi or 0, d.ilvl) end
  end
  return "Butin dans le monde" .. (lo and " · objets de niveau " .. (lo == hi and lo or lo .. "-" .. hi) or "")
end
-- Résumé d'un set : chaque façon d'obtenir ses pièces, avec ses lieux (« Donjon : Scholomance, Stratholme · Quête ») ;
-- gardé avec le set (relu quand la liste des sets l'est)
local function howSet(set)
  if set.how then return set.how end
  local by, order = {}, {}
  for _, p in ipairs(set.pieces) do
    for _, x in ipairs(p.all or { p }) do
      local kind, place = pieceSource(x)
      if kind then
        if not by[kind] then by[kind] = { seen = {}, list = {} }; order[#order + 1] = kind end
        if place and not by[kind].seen[place] then by[kind].seen[place] = true; by[kind].list[#by[kind].list + 1] = place end
      end
    end
  end
  local parts = {}
  for _, k in ipairs(order) do
    -- (« Monastère écarlate » et « Monastère écarlate – Armurerie » : l'aile suffit)
    local l = {}
    for _, z in ipairs(by[k].list) do
      local wing = false
      for _, o in ipairs(by[k].list) do if o:sub(1, #z + 5) == z .. " – " then wing = true end end
      if not wing then l[#l + 1] = z end
    end
    if #l > 0 then
      parts[#parts + 1] = k .. " : " .. table.concat(l, ", ", 1, math.min(#l, 3)) .. (#l > 3 and "…" or "")
    else
      parts[#parts + 1] = k == "Butin" and worldDrop(set) or k
    end
  end
  set.how = #parts > 0 and table.concat(parts, " · ") or "Source inconnue"
  return set.how
end

---------------------------------------------------------------------------
-- Personnage en 3D : glisser pour tourner, molette pour zoomer, double-clic : vue de départ
---------------------------------------------------------------------------
local view
local dressToken = 0
local function selectedSet()
  for _, s in ipairs(ns.TransmogSets() or {}) do if s.id == hub.tmogSel then return s end end
end

-- Pièces du set choisi posées sur le personnage du cadre (déshabillé d'abord en « Set seul »)
local function apply(tries)
  if not view then return end
  local m, set, tok = view.actor or view.model, selectedSet(), dressToken
  if not set then return end
  if ns.db.tmogAlone ~= false then pcall(m.Undress, m) end
  local pending = false
  for _, p in ipairs(set.pieces) do
    -- (demande l'objet au jeu s'il ne l'a pas encore ; résultat 3 : données pas encore reçues, Enum.ItemTryOnReason)
    if C_Item and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, p.itemID) end
    local ok, res = pcall(m.TryOn, m, "item:" .. p.itemID)
    if ok and res == 3 then pending = true end
  end
  -- Objets pas encore reçus du serveur : nouvel essai un peu plus tard
  tries = tries or 0
  if pending and tries < 4 and C_Timer then
    C_Timer.After(0.6, function() if tok == dressToken and view:IsShown() then apply(tries + 1) end end)
  end
end

-- Personnage rechargé (vue de départ), puis le set choisi
local function dress()
  if not view then return end
  local m = view.model
  dressToken = dressToken + 1
  view.dressed = hub.tmogSel or false -- set posé sur le personnage
  -- Autre sexe : un vrai joueur proche de cette race et de l'autre sexe ; personne : on le dit, retour à ton sexe
  if view.otherSex then
    local actor, why = view.sceneActor()
    if actor then view.actor = actor; m:Hide(); apply(0); return end
    if view.noLook then view.noLook(why) end
    view.otherSex = false
    if view.refreshRaces then view.refreshRaces() end
  end
  -- Autre race : la scène de la cabine d'essayage du jeu ; si elle échoue, retour à ta race
  if view.race then
    local actor = view.sceneActor and view.sceneActor()
    if actor then view.actor = actor; m:Hide(); apply(0); return end
    if not view.raceWarned then
      view.raceWarned = true
      ns.Notice("L'aperçu dans une autre race n'a pas pu s'afficher : ton personnage reste dans sa race.")
    end
    view.race = false
    if view.refreshRaces then view.refreshRaces() end
  end
  view.actor = false
  if view.scene then view.scene:Hide() end
  if view.bg and view.bg.setRace and UnitRace then pcall(view.bg.setRace, select(2, UnitRace("player"))) end
  m:Show()
  pcall(m.SetUnit, m, "player")
  if m.RefreshCamera then pcall(m.RefreshCamera, m) end
  pcall(m.SetFacing, m, m.facing or 0)
  apply(0)
end

local function pieceTip(b)
  local p = b.piece
  GameTooltip:SetOwner(b, "ANCHOR_RIGHT")
  -- Case vide : l'emplacement, sans pièce de ce set
  if not p then
    ns.TrAdd(GameTooltip, b.slotName or "", 1, 0.82, 0)
    ns.TrAdd(GameTooltip, "Pas de pièce de ce set à cet emplacement", 0.7, 0.7, 0.7)
    GameTooltip:Show()
    return
  end
  if p.itemID then GameTooltip:SetHyperlink("item:" .. p.itemID) end
  ns.TrAdd(GameTooltip, p.have and (ICON_OK .. " |cff4dff66Apparence collectée|r") or "|cff9a9a9aApparence pas encore collectée|r", 1, 1, 1)
  local _, _, how = pieceSource(p, true)
  ns.TrAdd(GameTooltip, "|cffffd100Comment l'obtenir :|r " .. tipText(how), 1, 1, 1, true)
  for i, x in ipairs(p.all or {}) do
    if i > 1 then
      local _, _, also = pieceSource(x, true)
      ns.TrAdd(GameTooltip, "|cffffd100Même apparence :|r " .. tipText(also), 1, 1, 1, true)
    end
  end
  -- Règle du matériau : même type d'armure que la pièce portée à cet emplacement
  local m, worn = matOK(p, view and view.worn or wornArmor())
  if m ~= nil then
    local need = ARMOR_PART[p.armor]
    if m then
      ns.TrAdd(GameTooltip, ICON_OK .. " |cff4dff66Bon matériau : tu portes " .. need .. " à cet emplacement|r", 1, 1, 1)
    elseif worn == false then
      ns.TrAdd(GameTooltip, string.format(ns.FrEn("Rien d'équipé à cet emplacement : il faudra y porter %s", "Nothing equipped in this slot: you will need to wear %s there"), ns.Tr(need)), 0.7, 0.7, 0.7)
    else
      ns.TrAdd(GameTooltip, ICON_NO .. " |cffff6060Mauvais matériau : il faut porter " .. need .. " à cet emplacement|r", 1, 1, 1)
      ns.TrAdd(GameTooltip, worn and worn ~= 0 and ("(tu portes " .. ARMOR_PART[worn] .. ")")
        or "(tu portes autre chose)", 0.7, 0.7, 0.7)
    end
    if lateArmor(p.armor) then ns.TrAdd(GameTooltip, "Tu pourras porter " .. need .. " au niveau 40", 1, 0.82, 0) end
  end
  ns.TrAdd(GameTooltip, "Maj + clic : lien · Ctrl + clic : cabine d'essayage du jeu", 0.5, 0.5, 0.5)
  GameTooltip:Show()
end

-- Case d'une pièce : icône (grisée si l'apparence n'est pas collectée), liseré de sa qualité, ✓ collectée,
-- ✗ rouge sur fond sombre si ce n'est pas le matériau que tu portes ; vide : le dessin de l'emplacement du jeu
local function slotButton(parent)
  local b = CreateFrame("Button", nil, parent)
  b:SetSize(SLOT, SLOT)
  b.piece, b.emptyTex = false, false
  b.edge = b:CreateTexture(nil, "BACKGROUND"); b.edge:SetPoint("TOPLEFT", -1, 1); b.edge:SetPoint("BOTTOMRIGHT", 1, -1); b.edge:SetTexture(WHITE)
  b.empty = b:CreateTexture(nil, "BORDER"); b.empty:SetAllPoints()
  b.icon = b:CreateTexture(nil, "ARTWORK"); b.icon:SetAllPoints(); b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  b.badBg = b:CreateTexture(nil, "OVERLAY"); b.badBg:SetTexture(MEDIA .. "circle"); b.badBg:SetSize(16, 16)
  b.badBg:SetPoint("CENTER", b, "TOPLEFT", 2, -2); b.badBg:SetVertexColor(0.12, 0.02, 0.02, 0.95)
  b.mat = text(b, "GameFontHighlightSmall", 11, "bold"); b.mat:SetPoint("CENTER", b.badBg, "CENTER", 0, 0)
  b.okBg = b:CreateTexture(nil, "OVERLAY"); b.okBg:SetTexture(MEDIA .. "circle"); b.okBg:SetSize(16, 16)
  b.okBg:SetPoint("CENTER", b, "BOTTOMRIGHT", -2, 2); b.okBg:SetVertexColor(0.02, 0.1, 0.03, 0.95)
  b.check = text(b, "GameFontHighlightSmall", 11, "bold"); b.check:SetPoint("CENTER", b.okBg, "CENTER", 0, 0)
  b:SetScript("OnEnter", pieceTip)
  b:SetScript("OnLeave", function() GameTooltip:Hide() end)
  b:SetScript("OnClick", function(self)
    local p = self.piece
    if not (p and p.itemID) then return end
    local _, _, link = itemName(p.itemID)
    link = link or ("item:" .. p.itemID)
    if IsShiftKeyDown and IsShiftKeyDown() then ns.ShareItem(p.itemID) return end
    if IsControlKeyDown and IsControlKeyDown() and DressUpItemLink then pcall(DressUpItemLink, link) end
  end)
  return b
end

-- Remplit une case : la pièce p, ou rien (case vide à l'emplacement « name », dessin « emptyTex »)
local function fillSlot(b, p, worn)
  b.piece = p or false
  if p then
    b.empty:Hide()
    b.icon:SetTexture(itemIcon(p.itemID) or "Interface\\Icons\\INV_Misc_QuestionMark"); b.icon:Show()
    b.icon:SetDesaturated(not p.have)
    local qc = QCOLOR[p.quality or 1] or QCOLOR[1]
    b.edge:SetVertexColor(qc[1], qc[2], qc[3], 1)
    b.check:SetText(p.have and "|cff4dff66✓|r" or ""); b.okBg:SetShown(p.have and true or false)
    local m, on = matOK(p, worn)
    local bad = m == false and on ~= false -- (emplacement vide : pas de ✗, rien n'est porté)
    b.mat:SetText(bad and "|cffff6060✗|r" or ""); b.badBg:SetShown(bad)
  else
    b.icon:Hide()
    if b.emptyTex then b.empty:SetTexture(b.emptyTex); b.empty:SetAlpha(0.45); b.empty:Show() else b.empty:Hide() end
    b.edge:SetVertexColor(0.25, 0.25, 0.28, 0.9)
    b.check:SetText(""); b.okBg:Hide(); b.mat:SetText(""); b.badBg:Hide()
  end
end

local function buildView()
  local v = CreateFrame("Frame", nil, hub.body)
  v:SetWidth(VIEW_W)
  v.panel = v:CreateTexture(nil, "BACKGROUND", nil, -4); v.panel:SetAllPoints(); v.panel:SetTexture(WHITE)
  v.panel:SetVertexColor(PANEL_RGB[1], PANEL_RGB[2], PANEL_RGB[3], 0.97)
  local ok, bg = pcall(raceBackdrop, v, BODY_H + LIST_TOP)
  v.bg = ok and bg or nil
  local top = CreateFrame("Frame", nil, v); top:SetAllPoints(); top:SetFrameLevel((v.bg and v.bg:GetFrameLevel() or v:GetFrameLevel()) + 4)
  v.title = text(top, "GameFontNormal", 14, "medium"); v.title:SetPoint("TOPLEFT", 12, -10); v.title:SetPoint("TOPRIGHT", -12, -10)
  v.title:SetJustifyH("CENTER")
  -- (lignes espacées, 4 au plus : collectées, matériau, comment l'obtenir)
  v.sub = text(top, "GameFontHighlightSmall", 11); v.sub:SetPoint("TOP", v.title, "BOTTOM", 0, -5); v.sub:SetWidth(VIEW_W - 24)
  v.sub:SetJustifyH("CENTER")
  pcall(v.sub.SetSpacing, v.sub, 3)
  pcall(v.sub.SetMaxLines, v.sub, 4)
  local m = CreateFrame("DressUpModel", nil, v)
  ns.Fade3D(m)
  m:SetPoint("TOPLEFT", 10, -MODEL_TOP); m:SetPoint("BOTTOMRIGHT", -10, MODEL_BOTTOM)
  m:SetFrameLevel(top:GetFrameLevel())
  m:EnableMouse(true); pcall(m.EnableMouseWheel, m, true)
  m.facing, m.zoom = 0, 0
  m:SetScript("OnMouseDown", function(self) self.dragX = GetCursorPosition() end)
  m:SetScript("OnMouseUp", function(self)
    self.dragX = nil
    local t = GetTime and GetTime() or 0
    if self.lastUp and t - self.lastUp < 0.35 then self.zoom, self.facing = 0, 0; dress() end
    self.lastUp = t
  end)
  m:SetScript("OnHide", function(self) self.dragX = nil end)
  -- Le jeu charge le personnage en différé : le set est reposé une fois le modèle prêt
  pcall(m.SetScript, m, "OnModelLoaded", function() if view and view:IsShown() then apply(0) end end)
  m:SetScript("OnMouseWheel", function(self, delta)
    self.zoom = math.max(0, math.min(0.7, (self.zoom or 0) + delta * 0.1))
    if self.zoom <= 0 then dress() else pcall(self.SetPortraitZoom, self, self.zoom) end
  end)
  m:SetScript("OnUpdate", function(self)
    if not self.dragX then return end
    local x = GetCursorPosition()
    self.facing = self.facing + (x - self.dragX) * 0.012
    self.dragX = x
    pcall(self.SetFacing, self, self.facing)
  end)
  v.model = m
  -- Set déjà posé (voir dress) : la page réaffichée ne recharge pas le personnage pour rien, ce qui le faisait clignoter
  -- et perdait l'aperçu « Autre sexe » dès que le joueur servant de modèle n'était plus là. Cadre caché : à refaire.
  v.dressed = nil
  v:SetScript("OnHide", function() v.dressed = nil end)
  -- Race de l'aperçu : la tienne (le modèle ci-dessus) ou une autre race (scène de la cabine d'essayage) ;
  -- autre sexe : un vrai joueur proche (même scène)
  local myRaceID = UnitRace and select(3, UnitRace("player")) or nil
  local mySex = UnitSex and UnitSex("player") or 2
  local otherSex = mySex == 3 and 2 or 3
  -- (false plutôt que nil : état explicite du cadre)
  v.race, v.actor, v.scene, v.sceneTried, v.raceWarned = false, false, false, false, false
  v.otherSex, v.lookName = false, false
  local function raceInfo(id)
    local okI, info = false, nil
    if C_CreatureInfo and C_CreatureInfo.GetRaceInfo then okI, info = pcall(C_CreatureInfo.GetRaceInfo, id) end
    info = okI and type(info) == "table" and info or {}
    return ns.isStr(info.raceName) and info.raceName or (ns.LANG == "en" and RACE_EN or RACE_FR)[id],
      ns.isStr(info.clientFileString) and info.clientFileString or RACE_FILE[id]
  end
  -- Personnage de la scène : ton personnage dans une autre race, ou un vrai joueur proche de l'autre sexe
  -- (nil, "nolook" : personne de cette race et de l'autre sexe près de toi)
  v.sceneActor = function()
    if not v.sceneTried then
      v.sceneTried = true
      -- (la scène tourne et zoome elle-même ; double-clic : vue de départ, comme le modèle)
      v.scene = ns.NewModelScene and ns.NewModelScene(v, nil, function() dress() end) or false
      if v.scene then v.scene:SetAllPoints(m); v.scene:SetFrameLevel(m:GetFrameLevel()) end
    end
    local ms = v.scene
    if not ms then return nil end
    local raceID = v.race or myRaceID
    local file = select(2, raceInfo(raceID))
    -- Le jeu charge le personnage en différé : le set est reposé une fois le modèle prêt
    local function loaded(actor) if view and view:IsShown() and view.actor == actor then apply(0) end end
    local actor
    if v.otherSex then
      local u = ns.LookAlike and ns.LookAlike(raceID, otherSex)
      if not u then return nil, "nolook" end
      v.lookName = UnitName(u) or false
      actor = ns.SetSceneActor(ms, u, file, otherSex, nil, loaded)
    else
      actor = ns.SetSceneActor(ms, "player", file, mySex, v.race, loaded)
    end
    if not actor then return nil end
    ms:Show()
    if v.bg and v.bg.setRace and file then pcall(v.bg.setRace, file) end
    return actor
  end
  -- Personne de cette race et de l'autre sexe près de toi : on le dit (nom de la race en fin, dans la langue du jeu)
  v.noLook = function(why)
    if why ~= "nolook" then return end
    local name = raceInfo(v.race or myRaceID)
    ns.Notice((otherSex == 3 and "Aucun personnage féminin de cette race près de toi : cible-en un pour voir le set sur l'autre sexe"
      or "Aucun personnage masculin de cette race près de toi : cible-en un pour voir le set sur l'autre sexe") .. " (" .. (name or "") .. ").")
  end
  -- Rangée d'icônes au-dessus du personnage : les 8 races et les Célestins de ton camp (la tienne d'abord
  -- sélectionnée), puis l'autre sexe
  v.races = {}
  local races = { unpack(RACES) }
  races[#races + 1] = ns.RaceIDOf("Skyborne")
  local RI, RG = 20, 3
  local rowW = (#races + 1) * RI + #races * RG + 8
  local function sexName(sx) return sx == 3 and "female" or "male" end
  local function setRaceIcon(tex, file, sx)
    -- (Célestins : icône du client « raceicon-skyborne-male-c60 », UiTextureAtlasMember, wago.tools version 71346)
    local atlas = file:lower() == "skyborne" and ("raceicon-skyborne-" .. sexName(sx) .. "-c60") or (GetRaceAtlas and GetRaceAtlas(file:lower(), sexName(sx)))
    local okT = atlas and pcall(tex.SetAtlas, tex, atlas)
    if not okT then tex:SetTexture("Interface\\Icons\\INV_Misc_QuestionMark") end
  end
  for i, id in ipairs(races) do
    local b = CreateFrame("Button", nil, top)
    b:SetSize(RI, RI)
    b:SetPoint("TOPLEFT", v, "TOP", -rowW / 2 + (i - 1) * (RI + RG), -(MODEL_TOP - 2))
    b.sel = b:CreateTexture(nil, "BACKGROUND"); b.sel:SetPoint("TOPLEFT", -2, 2); b.sel:SetPoint("BOTTOMRIGHT", 2, -2)
    pcall(b.sel.SetColorTexture, b.sel, 1, 0.82, 0, 0.95)
    b.icon = b:CreateTexture(nil, "ARTWORK"); b.icon:SetAllPoints()
    local name, file = raceInfo(id)
    setRaceIcon(b.icon, file, mySex)
    b.id, b.file = id, file
    b:SetScript("OnClick", function()
      v.race = (id ~= myRaceID) and id or false
      v.refreshRaces()
      dress()
    end)
    b:SetScript("OnEnter", function(self)
      GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
      GameTooltip:AddLine(name or "", 1, 0.82, 0) -- (nom du jeu, déjà dans sa langue : pas de traduction)
      if v.otherSex then ns.TrAdd(GameTooltip, "Un joueur proche de cette race et de l'autre sexe, avec le set.", 1, 1, 1, true)
      else ns.TrAdd(GameTooltip, id == myRaceID and "Ta race" or "Ton personnage dans cette race, avec le set.", 1, 1, 1, true) end
      GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    v.races[#v.races + 1] = b
  end
  -- Autre sexe : icône de la race affichée, à l'autre sexe ; un vrai joueur proche de cette race et de l'autre sexe
  local sx = CreateFrame("Button", nil, top)
  sx:SetSize(RI, RI)
  sx:SetPoint("TOPLEFT", v, "TOP", -rowW / 2 + #races * (RI + RG) + 8, -(MODEL_TOP - 2))
  sx.sel = sx:CreateTexture(nil, "BACKGROUND"); sx.sel:SetPoint("TOPLEFT", -2, 2); sx.sel:SetPoint("BOTTOMRIGHT", 2, -2)
  pcall(sx.sel.SetColorTexture, sx.sel, 1, 0.82, 0, 0.95)
  sx.icon = sx:CreateTexture(nil, "ARTWORK"); sx.icon:SetAllPoints()
  sx:SetScript("OnClick", function()
    v.otherSex = not v.otherSex
    v.refreshRaces()
    dress()
  end)
  sx:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
    ns.TrAdd(GameTooltip, "Autre sexe", 1, 0.82, 0)
    ns.TrAdd(GameTooltip, "Le set sur un vrai joueur de cette race et de l'autre sexe, près de toi : ta cible, ton groupe ou ton raid, ou un joueur dont le nom est affiché. Son visage, sa peau et ses cheveux sont les siens.", 1, 1, 1, true)
    ns.TrAdd(GameTooltip, "Le jeu ne permet pas de changer le sexe de ton personnage : l'addon prend l'apparence d'un vrai joueur.", 0.7, 0.7, 0.7, true)
    if v.otherSex and v.actor and v.lookName then GameTooltip:AddLine(ns.Tr("Joueur affiché :") .. " " .. v.lookName, 0.55, 0.55, 0.6) end
    GameTooltip:Show()
  end)
  sx:SetScript("OnLeave", function() GameTooltip:Hide() end)
  v.sexButton = sx
  v.refreshRaces = function()
    local cur = v.race or myRaceID
    local shown = v.otherSex and otherSex or mySex
    for _, b in ipairs(v.races) do
      local on = b.id == cur
      b.sel:SetShown(on)
      b.icon:SetAlpha(on and 1 or 0.72)
      setRaceIcon(b.icon, b.file, shown)
    end
    setRaceIcon(sx.icon, select(2, raceInfo(cur)), otherSex)
    sx.sel:SetShown(v.otherSex and true or false)
    sx.icon:SetAlpha(v.otherSex and 1 or 0.72)
  end
  v.refreshRaces()
  -- Cases des 8 emplacements, de part et d'autre du personnage (au-dessus du modèle : le clic y va à la case),
  -- puis 4 cases dessous pour une pièce d'un autre emplacement (cape, arme…)
  v.slots, v.extra, v.pieces, v.search = {}, {}, {}, false
  local PD = C_PaperDollInfo
  for i = 1, 8 do
    local b = slotButton(top)
    local left, row = i <= 4, (i - 1) % 4
    b:SetPoint("TOPLEFT", v, "TOPLEFT", left and 12 or (VIEW_W - 12 - SLOT), -(MODEL_TOP + 22 + row * (SLOT + 22)))
    b.slotName = DOLL_NAME[i]
    if PD and PD.GetInventorySlotInfo then
      local okI, _, tex = pcall(PD.GetInventorySlotInfo, DOLL_SLOT[i])
      b.emptyTex = okI and tex or false
    end
    v.slots[i] = b
    v.pieces[#v.pieces + 1] = b
  end
  for i = 1, 4 do
    local b = slotButton(top)
    b:Hide()
    v.extra[i] = b
    v.pieces[#v.pieces + 1] = b
  end
  -- Légende des marques, au-dessus des boutons
  v.legend = text(top, "GameFontHighlightSmall", 10); v.legend:SetPoint("BOTTOM", v, "BOTTOM", 0, 42)
  v.legend:SetText("✓ apparence collectée · ✗ autre matériau que ta pièce portée")
  v.legend:SetTextColor(0.62, 0.62, 0.66)
  -- Au survol : d'où vient la règle du matériau (des guides, pas du jeu)
  local lh = CreateFrame("Frame", nil, top); v.legendHit = lh
  lh:SetAllPoints(v.legend); lh:EnableMouse(true)
  lh:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:SetText(ns.FrEn("Règle du matériau", "Material rule"), 1, 0.82, 0)
    GameTooltip:AddLine(ns.FrEn("Règle de Forever d'après les guides (Method, Warcraft Tavern, Mobalytics) : une pièce ne prend que l'apparence d'une pièce du même matériau.",
      "Forever's rule according to the guides (Method, Warcraft Tavern, Mobalytics): a piece only takes the look of a piece of the same material."), 1, 1, 1, true)
    ns.TrAdd(GameTooltip, ns.FrEn("Rien de porté à un emplacement : pas de ✗, à vérifier une fois équipé.", "Nothing worn in a slot: no ✗, to be checked once equipped."), 1, 1, 1, true)
    ns.TrAdd(GameTooltip, ns.FrEn("Le ✓ collecté vient du jeu.", "The collected ✓ comes from the game."), 0.7, 0.7, 0.7, true)
    GameTooltip:Show()
  end)
  lh:SetScript("OnLeave", function() GameTooltip:Hide() end)
  -- Deux choix côte à côte (celui en cours encadré), et la vue de départ
  local function mode(alone)
    ns.db.tmogAlone = alone
    view.refresh()
    dress()
  end
  v.alone = flatButton(top, "Set seul", 104, 24, function() mode(true) end)
  v.alone:SetPoint("BOTTOMLEFT", 12, 12)
  v.alone.tip = "Le set seul, sur ton personnage déshabillé"
  v.gear = flatButton(top, "Avec mon équipement", 164, 24, function() mode(false) end)
  v.gear:SetPoint("LEFT", v.alone, "RIGHT", 4, 0)
  v.gear.tip = "Le set par-dessus ce que tu portes"
  v.reset = flatButton(top, "", 28, 24, function() m.zoom, m.facing = 0, 0; dress() end)
  v.reset:SetPoint("BOTTOMRIGHT", -12, 12)
  v.reset.tip = "Vue de départ (aussi : double-clic sur le personnage)"
  v.reset.icon = v.reset:CreateTexture(nil, "ARTWORK"); v.reset.icon:SetSize(16, 16); v.reset.icon:SetPoint("CENTER")
  v.reset.icon:SetTexture("Interface\\Buttons\\UI-RefreshButton")
  -- Textes et cases du set choisi
  v.refresh = function()
    local set = selectedSet()
    local alone = ns.db.tmogAlone ~= false
    v.alone:SetActive(alone); v.gear:SetActive(not alone)
    v.worn = v.worn or wornArmor()
    local used, extras = {}, {}
    for _, p in ipairs(set and set.pieces or {}) do
      local k = DOLL[p.loc or ""]
      if k and not used[k] then used[k] = p else extras[#extras + 1] = p end
    end
    for i = 1, 8 do fillSlot(v.slots[i], used[i], v.worn) end
    local n = math.min(#extras, #v.extra)
    for i, b in ipairs(v.extra) do
      if i <= n then
        fillSlot(b, extras[i], v.worn)
        b:ClearAllPoints()
        b:SetPoint("BOTTOMLEFT", v, "BOTTOM", -(n * SLOT + (n - 1) * 8) / 2 + (i - 1) * (SLOT + 8), MODEL_BOTTOM + 4)
        b:Show()
      else
        b.piece = false; b:Hide()
      end
    end
    if not set then
      v.title:SetText("Transmogrification"); v.title:SetTextColor(rgb(skin().text))
      v.sub:SetText("Choisis un set dans la liste pour l'essayer.\nGlisser : tourner · molette : zoom")
      return
    end
    v.title:SetText(set.name)
    local qc = ns.QTEXT[set.quality or 1] or QCOLOR[1]
    v.title:SetTextColor(qc[1], qc[2], qc[3])
    local mt = matText(set, v.worn)
    v.sub:SetText((set.have == set.total and "|cff4dff66" or "") .. string.format("%d / %d apparences collectées", set.have, set.total)
      .. (set.have == set.total and "|r" or "") .. (mt and ("\n" .. mt) or "") .. "\n|cff9a9a9a" .. howSet(set) .. "|r")
  end
  -- Collection changée (nouvelle apparence) : liste relue ; équipement changé : matériaux portés relus
  local ev = CreateFrame("Frame")
  for _, e in ipairs({ "TRANSMOG_COLLECTION_UPDATED", "TRANSMOG_COLLECTION_SOURCE_ADDED",
    "PLAYER_EQUIPMENT_CHANGED", "PLAYER_ENTERING_WORLD" }) do
    pcall(ev.RegisterEvent, ev, e)
  end
  -- (une seule relecture par seconde, même si le jeu envoie plusieurs événements)
  local waiting, regear = false, false
  ev:SetScript("OnEvent", function(_, e)
    -- (écran de chargement : personnage à reposer au prochain affichage)
    if e == "PLAYER_ENTERING_WORLD" then v.dressed = nil return end
    -- (« false » : matériaux portés à relire, par la page ou par une infobulle survolée entre-temps)
    if e == "PLAYER_EQUIPMENT_CHANGED" then v.worn, regear = false, true else cache = nil end
    if hub:IsShown() and hub.page == "transmog" and C_Timer and not waiting then
      waiting = true
      C_Timer.After(1, function()
        waiting = false
        -- « Avec mon équipement » : la pièce changée se voit sous le set
        if regear and ns.db.tmogAlone == false and not v.otherSex then v.dressed = nil end
        regear = false
        if hub:IsShown() and hub.page == "transmog" then ns:ShowHub("transmog") end
      end)
    end
  end)
  hub.tmogView = v
  return v
end

---------------------------------------------------------------------------
-- Page « Transmogrification »
---------------------------------------------------------------------------
local FILTERS = { { "all", "Tous", "tous" }, { "done", "Collectés", "collectés" }, { "todo", "À collecter", "à collecter" } }
-- Qualités (celle de la meilleure pièce du set) : nom dans la liste, et mots de la recherche
local QUALITIES = { [0] = "Gris", "Blancs", "Verts", "Bleus", "Violets", "Orange" }
local QWORDS = { [0] = "gris médiocre grey poor", "blanc commun white common", "vert inhabituel green uncommon", "bleu rare blue", "violet épique purple epic", "orange légendaire legendary" }
local AWORDS = { "tissu cloth", "cuir leather", "mailles mail", "plaques plate" }
-- Un type d'armure ou une qualité se cherche dans le set lui-même : « cuir vert » ne montre pas les mailles du travail du cuir
local OWN_WORD = {}
for _, l in ipairs({ AWORDS, QWORDS }) do for _, t in pairs(l) do for w in ns.Fold(t):gmatch("%S+") do OWN_WORD[w] = true end end end
-- Tous les mots de la recherche sont dans le set, dans n'importe quel ordre (« cuir vert », « set tissu vendeur »)
local function matches(s, q)
  if not s.words then
    local tr = ns.LANG == "en" and ns.Tr or function() return "" end
    local label, how = s.label or "", howSet(s)
    s.own = ns.Fold(table.concat({ s.name, s.other or "", AWORDS[s.armor or 0] or "", QWORDS[s.quality or 1] or "" }, " "))
    s.words = s.own .. " " .. ns.Fold(table.concat({ "set ensemble outfit", label, tr(label), how, tr(how) }, " "))
  end
  for w in q:gsub("travail du cuir", "travail"):gmatch("%S+") do
    if not (OWN_WORD[w] and s.own or s.words):find(w, 1, true) then return false end
  end
  return true
end

-- Infobulle d'une ligne (calculée au survol) : comment obtenir le set, puis chaque pièce, son matériau et sa source
-- Lignes courtes (l'infobulle les coupe sinon) ; pièces regroupées par façon de les obtenir : chaque source une seule
-- fois, ses pièces dessous ; icônes du jeu à la place de ✓ / ✗ (absents de sa police)
local function setTip(s)
  local t = {}
  if s.look then t[#t + 1] = "|cff9a9a9aEnsemble d'apparence : pas un set officiel du jeu, sans bonus d'ensemble|r" end
  local groups, order = {}, {}
  for _, p in ipairs(s.pieces) do
    for _, x in ipairs(p.all or { p }) do
      local _, _, how = pieceSource(x, true)
      how = tipText(how)
      if not groups[how] then groups[how] = {}; order[#order + 1] = how end
      table.insert(groups[how], x)
    end
  end
  local bad, mine = false, view.worn or wornArmor()
  for _, how in ipairs(order) do
    t[#t + 1] = "|cffffd100" .. how .. "|r"
    for _, p in ipairs(groups[how]) do
      local nm = p.itemID and itemName(p.itemID) or nil
      local m, worn = matOK(p, mine)
      local line = "   " .. (p.have and ICON_OK or "|cff9a9a9a·|r") .. " " .. (nm or ns.KeptItemName(p.itemID) or ("objet " .. tostring(p.itemID or "?")))
      if m == false then
        bad = true
        line = line .. "  " .. ICON_NO .. " |cffff6060" .. (worn and worn ~= 0 and ("tu portes " .. ARMOR_PART[worn])
          or (worn == 0 and "tu portes autre chose" or "rien d'équipé")) .. "|r"
      end
      t[#t + 1] = line
    end
  end
  -- Pièces du set pas encore dans le jeu (pas montrées)
  if s.later then
    t[#t + 1] = "|cffffb84d" .. s.later .. (s.later > 1 and " autres pièces : " or " autre pièce : ")
      .. (ns.OpenDateText and ns.OpenDateText(s.laterDate) or "plus tard") .. "|r"
  end
  if bad then t[#t + 1] = ICON_NO .. " |cff9a9a9aIl faut le même type d'armure que ta pièce portée (règle de Forever)|r" end
  t[#t + 1] = "|cff9a9a9aClic : l'essayer sur ton personnage|r"
  return t
end

PAGE_FUNCS.transmog = function()
  hub.pageTitle:SetText("Transmogrification")
  hub.pageSub:SetText("Clique sur un set pour l'essayer sur ton personnage.")
  clearToolbar()
  hub.tmogFilter = hub.tmogFilter or "all"
  ns._ToolChoice(1, "Afficher", FILTERS, hub.tmogFilter, function(v) hub.tmogFilter = v; ns:ShowHub("transmog") end)
  local sets = ns.TransmogSets()
  if not sets or #sets == 0 then
    if view then view:Hide() end
    placeList()
    showText(sets and "Aucun set d'un type d'armure que tu peux porter." or "La base d'objets de l'addon n'est pas chargée.")
    return
  end
  view = view or buildView()
  -- Types d'armure et qualités présents : une liste pour en choisir un, s'il y en a plusieurs
  local types, seen, quals = {}, {}, {}
  for _, s in ipairs(sets) do
    if s.armor and not seen[s.armor] then seen[s.armor] = true; types[#types + 1] = s.armor end
    quals[s.quality] = (quals[s.quality] or 0) + 1
  end
  if not quals[hub.tmogQuality or -1] then hub.tmogQuality = false end
  do
    local choices = { { false, "Toutes les qualités", "toutes" } }
    for k = 0, 5 do
      local c = QCOLOR[k] or QCOLOR[1]
      if quals[k] then
        local hex = string.format("|cff%02x%02x%02x", math.floor(c[1] * 255), math.floor(c[2] * 255), math.floor(c[3] * 255))
        choices[#choices + 1] = { k, hex .. QUALITIES[k] .. "|r |cff9a9a9a(" .. quals[k] .. ")|r", hex .. QUALITIES[k] .. "|r" }
      end
    end
    ns._ToolChoice(#types > 1 and 3 or 2, "Qualité", choices, hub.tmogQuality or false, function(v) hub.tmogQuality = v; resetScroll(); ns:ShowHub("transmog") end)
  end
  if not seen[hub.tmogType or 0] then hub.tmogType = false end
  if #types > 1 then
    local choices = { { false, "Tous les types", "tous" } }
    for i, t in ipairs(types) do choices[i + 1] = { t, ARMOR_NAME[t] } end
    ns._ToolChoice(2, "Armure", choices, hub.tmogType or false, function(v) hub.tmogType = v; ns:ShowHub("transmog") end)
  end
  view.worn = wornArmor()
  if view.bg and view.bg.setH then view.bg.setH(BODY_H + LIST_TOP) end
  -- Liste à gauche, personnage à droite
  hub.scroll:ClearAllPoints()
  hub.scroll:SetPoint("TOPLEFT", hub.body, "TOPLEFT", 0, LIST_TOP - 38)
  hub.scroll:SetPoint("BOTTOMRIGHT", hub.body, "BOTTOMRIGHT", -(VIEW_W + DETAIL_GAP + 4), 0)
  -- Recherche des sets, au-dessus de la liste (celle de la bannière cherche dans tout FORGEVER)
  if not view.search then
    view.search = ns._SearchField(view, 300, "Chercher un set : nom, lieu, métier, couleur…", function() return hub.page == "transmog" and view:IsShown() end,
      function(q) hub.tmogQuery = q; resetScroll(); ns:ShowHub("transmog") end)
    view.search:SetPoint("TOPLEFT", hub.body, "TOPLEFT", 0, LIST_TOP); view.search:SetPoint("TOPRIGHT", hub.body, "TOPRIGHT", -(VIEW_W + DETAIL_GAP + 4), LIST_TOP)
  end
  view.search.Put(hub.tmogQuery or "")
  view:ClearAllPoints()
  view:SetPoint("TOPRIGHT", hub.body, "TOPRIGHT", 0, LIST_TOP); view:SetPoint("BOTTOMRIGHT", hub.body, "BOTTOMRIGHT", 0, 0)
  view:Show()
  local q = ns.Fold(hub.tmogQuery or "")
  local list, lastLabel, shown, first, selShown = {}, false, 0, nil, false
  for _, s in ipairs(sets) do
    local keep = (hub.tmogFilter == "all") or (hub.tmogFilter == "done" and s.have == s.total) or (hub.tmogFilter == "todo" and s.have < s.total)
    if keep and hub.tmogType then keep = s.armor == hub.tmogType end
    if keep and hub.tmogQuality then keep = s.quality == hub.tmogQuality end
    if keep and q ~= "" then keep = matches(s, q) end
    if keep then
      -- Groupes : type d'armure (mailles et plaques : dès le niveau 40), puis raid, donjon, JcJ…
      local label = s.armor and (ARMOR_NAME[s.armor] .. (lateArmor(s.armor) and " (dès le niveau 40)" or "")) or "Autres sets"
      if s.label and s.label ~= "" then label = label .. " · " .. s.label end
      if label ~= lastLabel then list[#list + 1] = { header = label }; lastLabel = label end
      local p1 = s.pieces[1]
      list[#list + 1] = { key = "tmog:" .. s.id, title = s.name, quality = s.quality or (p1 and p1.quality) or 1,
        late = function(d) d.icon = p1 and itemIcon(p1.itemID) or nil; d.sub = howSet(s); d.right2 = matText(s, view.worn, true) end,
        right = s.have .. " / " .. s.total, rightColor = s.have == s.total and { 0.3, 1, 0.4 } or nil,
        pct = s.total > 0 and (100 * s.have / s.total) or 0, tip = s.name, tipLines = function() return setTip(s) end, noWish = true,
        onClick = function()
          hub.tmogSel, hub.selKey = s.id, "tmog:" .. s.id
          for _, r in ipairs(hub.rows) do if r:IsShown() then paintRow(r) end end
          view.refresh(); dress()
        end }
      shown = shown + 1
      first = first or s
      if s.id == hub.tmogSel then selShown = true end
    end
  end
  -- Toujours un set sur le personnage : le premier de la liste si aucun (ou s'il n'est plus dans la liste)
  if not selShown then hub.tmogSel = first and first.id or nil end
  hub.selKey = hub.tmogSel and ("tmog:" .. hub.tmogSel) or false
  hub.pageSub:SetText(string.format("%d set%s que tu peux porter. Clique sur l'un d'eux pour l'essayer.", shown, shown > 1 and "s" or ""))
  showRows(list, q ~= "" and "Aucun set ne correspond à cette recherche." or "Aucun set ne correspond à ce filtre.")
  view.refresh()
  if view.dressed ~= (hub.tmogSel or false) then dress() end
end
-- Un set précis (recherche de la bannière) : filtres levés, le set choisi et sa ligne à l'écran
function ns.ShowTransmogSet(id)
  ns:ShowHub("transmog")
  hub.tmogFilter, hub.tmogType, hub.tmogQuality, hub.tmogQuery, hub.tmogSel = "all", false, false, "", id
  ns:ShowHub("transmog")
  local y = 0
  for i, d in ipairs(hub.list or {}) do
    if d.key == "tmog:" .. id then y = hub.list.y[i] break end
  end
  C_Timer.After(0, function()
    if hub.page ~= "transmog" then return end
    local most = hub.scroll:GetVerticalScrollRange()
    if ns.isNum(most) then hub.scroll:SetVerticalScroll(math.min(math.max(0, y - 90), math.max(0, most))) end
  end)
end
end)
