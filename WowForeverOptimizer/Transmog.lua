local _, ns = ...
-- Partie « Mon personnage » : exécutée au démarrage seulement si le choix d'utilisation la comprend (Modules.lua)
ns.DeferModule("perso", function()
if not ns.HubEnv then return end
if setfenv then setfenv(1, ns.HubEnv) end

---------------------------------------------------------------------------
-- Transmogrification : les sets d'objets de WoW Forever essayés sur ton personnage en 3D.
-- Pourquoi pas la garde-robe du jeu : sur Forever, elle ne montre que ce que tu as déjà collecté (interface de
-- Blizzard, Blizzard_Collections/Camelot/Blizzard_Wardrobe.lua : « In Camelot we dont want to show uncollected
-- appearances », C_TransmogCollection.SetUncollectedShown(false) ; l'onglet Sets n'apparaît que si
-- C_TransmogSets.HasAnyValidSets()). C_TransmogSets ne donne donc que les sets commencés (un seul, relevé en jeu).
-- Les sets viennent de la base d'objets de l'addon (fichiers du jeu via WoWSims Forever : chaque objet porte son
-- numéro d'ensemble) ; leur nom, du jeu (C_Item.GetItemSetInfo) ; l'apparence collectée ou non, du jeu
-- (C_TransmogCollection.PlayerHasTransmog). Fonctions vérifiées dans la documentation d'API du client Forever
-- (Blizzard_APIDocumentationGenerated, dépôt Gethe/wow-ui-source, branche forever).
-- Règle de Forever : on ne transmogrifie qu'en gardant le type d'armure de la pièce portée à cet emplacement
-- (tissu → tissu, cuir → cuir, mailles → mailles, plaques → plaques ; method.gg, warcrafttavern.com, mobalytics.gg).
-- Sont donc proposés les sets de tous les types d'armure que ta classe peut porter (mailles et plaques : dès le
-- niveau 40), de ton camp, sans pièce réservée à une autre classe ; chaque pièce dit si tu portes le bon
-- matériau à son emplacement. Seules les pièces visibles comptent (pas les bagues, colliers ni bijoux).
-- L'essayage se fait sur un modèle 3D de la fenêtre (DressUpModel:TryOn avec le lien de l'objet), sans rien équiper.
---------------------------------------------------------------------------
-- Pièces visibles sur le personnage, de la tête aux pieds, puis les armes (pas les bagues, colliers ni bijoux)
local SLOT_ORDER = { INVTYPE_HEAD = 1, INVTYPE_SHOULDER = 2, INVTYPE_CLOAK = 3, INVTYPE_CHEST = 4, INVTYPE_ROBE = 4, INVTYPE_BODY = 5,
  INVTYPE_TABARD = 6, INVTYPE_WRIST = 7, INVTYPE_HAND = 8, INVTYPE_WAIST = 9, INVTYPE_LEGS = 10, INVTYPE_FEET = 11,
  INVTYPE_WEAPON = 21, INVTYPE_2HWEAPON = 21, INVTYPE_WEAPONMAINHAND = 21, INVTYPE_WEAPONOFFHAND = 22, INVTYPE_SHIELD = 22,
  INVTYPE_HOLDABLE = 22, INVTYPE_RANGED = 23, INVTYPE_RANGEDRIGHT = 23, INVTYPE_THROWN = 23 }
-- Ordre des groupes d'un même type d'armure : selon la façon d'obtenir la plupart des pièces (ns:SourceBrief)
local KIND_ORDER = { Raid = 1, Donjon = 2, JcJ = 3, ["Réputation"] = 4, Artisanat = 5, ["Quête"] = 6, Vendeur = 7, Butin = 8 }
-- Emplacement du personnage où le matériau porté compte (cape, chemise, tabard, armes : toute pièce convient)
local INV_SLOT = { INVTYPE_HEAD = 1, INVTYPE_SHOULDER = 3, INVTYPE_CHEST = 5, INVTYPE_ROBE = 5, INVTYPE_WAIST = 6, INVTYPE_LEGS = 7,
  INVTYPE_FEET = 8, INVTYPE_WRIST = 9, INVTYPE_HAND = 10 }
-- Types d'armure (sous-classes d'armure du jeu) : nom de groupe, et dans une phrase
local ARMOR_NAME = { "Tissu", "Cuir", "Mailles", "Plaques" }
local ARMOR_PART = { "du tissu", "du cuir", "des mailles", "des plaques" }
local VIEW_W = DETAIL_W + 40
local PIECE = 30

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

-- Sets proposés à ton personnage (gardés le temps de la session ; relus quand ta collection change)
local cache
function ns.TransmogSets()
  if not (ns.ITEMS_DB and ns.DBItem) then return nil end
  if cache then return cache end
  local class = select(2, UnitClass("player")) or ""
  local canType = ns.ARMOR_OK and ns.ARMOR_OK[class] or {}
  local faction = UnitFactionGroup and UnitFactionGroup("player")
  local fac = faction == "Alliance" and 1 or (faction == "Horde" and 2 or 0)
  local out = {}
  for setID, ids in pairs(itemSets()) do
    local pieces, count, kinds, other, ilvl = {}, {}, {}, false, 0
    for _, id in ipairs(ids) do
      local d = ns.DBItem(id)
      if d then
        -- Pièce réservée à une autre classe ou à l'autre camp : set jamais complet pour toi
        if not ns.ClassAllowed(d, class) or (d.fac ~= 0 and fac ~= 0 and d.fac ~= fac) then other = true end
        local order = SLOT_ORDER[d.loc or ""]
        if order then
          local armor = armorOf(d)
          if armor then count[armor] = (count[armor] or 0) + 1 end
          local kind = d.src ~= "" and ns.SourceBrief and ns:SourceBrief(d)
          if kind then kinds[kind] = (kinds[kind] or 0) + 1 end
          ilvl = math.max(ilvl, d.ilvl or 0)
          pieces[#pieces + 1] = { itemID = id, loc = d.loc, order = order, quality = d.q, armor = armor, have = hasLook(id) }
        end
      end
    end
    -- Type du set : celui de la majorité de ses pièces d'armure (les plus lourdes l'emportent à égalité)
    local armor, best = nil, 0
    for t = 4, 1, -1 do if (count[t] or 0) > best then armor, best = t, count[t] end end
    if armor and canType[armor] and not other then
      -- Groupe : la façon d'obtenir la plupart de ses pièces (raid, donjon, JcJ…)
      local kind, kn = nil, 0
      for k, n in pairs(kinds) do
        if n > kn or (n == kn and (KIND_ORDER[k] or 9) < (KIND_ORDER[kind] or 9)) then kind, kn = k, n end
      end
      table.sort(pieces, function(x, y) if x.order ~= y.order then return x.order < y.order end return x.itemID < y.itemID end)
      local have = 0
      for _, p in ipairs(pieces) do if p.have then have = have + 1 end end
      out[#out + 1] = { id = setID, name = setName(setID), label = kind, ilvl = ilvl, pieces = pieces, have = have,
        total = #pieces, armor = armor }
    end
  end
  -- Du type le plus lourd au plus léger, puis raid, donjon, JcJ…, puis du meilleur niveau d'objet au plus faible
  table.sort(out, function(x, y)
    if x.armor ~= y.armor then return x.armor > y.armor end
    local kx, ky = KIND_ORDER[x.label or ""] or 9, KIND_ORDER[y.label or ""] or 9
    if kx ~= ky then return kx < ky end
    if x.ilvl ~= y.ilvl then return x.ilvl > y.ilvl end
    if x.name ~= y.name then return x.name < y.name end
    return x.id < y.id
  end)
  cache = out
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
  local n, ok = 0, 0
  for _, p in ipairs(set.pieces) do
    local m = matOK(p, worn)
    if m ~= nil then n = n + 1; if m then ok = ok + 1 end end
  end
  if n == 0 then return nil end
  if ok == n then return short and "|cff4dff66bon matériau|r" or "|cff4dff66bon matériau partout|r" end
  return string.format(short and "|cffffb84dmatériau %d / %d|r" or "|cffffb84d%d / %d emplacements au bon matériau|r", ok, n)
end
-- Mailles ou plaques avant le niveau 40 : pas encore portables
local function lateArmor(t)
  local late = ns.LATE_ARMOR and ns.LATE_ARMOR[select(2, UnitClass("player")) or ""]
  return late ~= nil and late == t and (UnitLevel("player") or 60) < 40
end

---------------------------------------------------------------------------
-- Comment obtenir chaque pièce : la source de la base de l'addon (donjon ou raid et son boss, quête, vendeur,
-- artisanat, réputation, JcJ : WoWSims Forever, QuestieDB), sinon ce qu'en dit la garde-robe du jeu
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
-- date d'ouverture relues à chaque fois)
local function pieceSource(p, full)
  local d = p.itemID and ns.DBItem and ns.DBItem(p.itemID)
  if d and d.src ~= "" and ns.SourceText then
    local kind, place = ns:SourceBrief(d)
    if not full then return kind, place end
    full = ns:SourceText(d)
    local t, _, spell = ns.ParseSource(d.src)
    local rt = t == "c" and recipeText(spell)
    if rt then full = full .. ", " .. rt end
    if ns.IsOpen and not ns:IsOpen(d) and ns.OpenDateText then full = full .. " · |cffffb84d" .. ns.OpenDateText(d) .. "|r" end
    return kind, place, full
  end
end
-- Résumé d'un set : chaque façon d'obtenir ses pièces, avec ses lieux (« Donjon : Scholomance, Stratholme · Quête ») ;
-- gardé avec le set (relu quand la liste des sets l'est)
local function howSet(set)
  if set.how then return set.how end
  local by, order = {}, {}
  for _, p in ipairs(set.pieces) do
    local kind, place = pieceSource(p)
    if kind then
      if not by[kind] then by[kind] = { seen = {}, list = {} }; order[#order + 1] = kind end
      if place and not by[kind].seen[place] then by[kind].seen[place] = true; by[kind].list[#by[kind].list + 1] = place end
    end
  end
  local parts = {}
  for _, k in ipairs(order) do
    local l = by[k].list
    parts[#parts + 1] = k .. (#l > 0 and (" : " .. table.concat(l, ", ", 1, math.min(#l, 3)) .. (#l > 3 and "…" or "")) or "")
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
  local m, set, tok = view.model, selectedSet(), dressToken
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
  pcall(m.SetUnit, m, "player")
  if m.RefreshCamera then pcall(m.RefreshCamera, m) end
  pcall(m.SetFacing, m, m.facing or 0)
  apply(0)
end

local function pieceTip(b)
  local p = b.piece
  if not p then return end
  GameTooltip:SetOwner(b, "ANCHOR_RIGHT")
  if p.itemID then GameTooltip:SetHyperlink("item:" .. p.itemID) end
  ns.TrAdd(GameTooltip, p.have and "|cff4dff66✓ Apparence collectée|r" or "|cff9a9a9aApparence pas encore collectée|r", 1, 1, 1)
  local _, _, how = pieceSource(p, true)
  ns.TrAdd(GameTooltip, "|cffffd100Comment l'obtenir :|r " .. (how or "Source inconnue"), 1, 1, 1, true)
  -- Règle du matériau : même type d'armure que la pièce portée à cet emplacement
  local m, worn = matOK(p, view and view.worn or {})
  if m ~= nil then
    local need = ARMOR_PART[p.armor]
    if m then
      ns.TrAdd(GameTooltip, "|cff4dff66✓ Bon matériau : tu portes " .. need .. " à cet emplacement|r", 1, 1, 1)
    else
      ns.TrAdd(GameTooltip, "|cffff6060✗ Mauvais matériau : il faut porter " .. need .. " à cet emplacement|r", 1, 1, 1)
      ns.TrAdd(GameTooltip, worn and worn ~= 0 and ("(tu portes " .. ARMOR_PART[worn] .. ")")
        or (worn == 0 and "(tu portes autre chose)" or "(rien d'équipé)"), 0.7, 0.7, 0.7)
    end
    if lateArmor(p.armor) then ns.TrAdd(GameTooltip, "Tu pourras porter " .. need .. " au niveau 40", 1, 0.82, 0) end
  end
  ns.TrAdd(GameTooltip, "Maj + clic : lien · Ctrl + clic : cabine d'essayage du jeu", 0.5, 0.5, 0.5)
  GameTooltip:Show()
end

local function buildView()
  local v = CreateFrame("Frame", nil, hub.body)
  v:SetWidth(VIEW_W)
  v.panel = v:CreateTexture(nil, "BACKGROUND", nil, -4); v.panel:SetAllPoints(); v.panel:SetTexture(WHITE)
  v.panel:SetVertexColor(PANEL_RGB[1], PANEL_RGB[2], PANEL_RGB[3], 0.97)
  local ok, bg = pcall(raceBackdrop, v, H - HEADER_H - FOOTER_H + LIST_TOP)
  v.bg = ok and bg or nil
  local top = CreateFrame("Frame", nil, v); top:SetAllPoints(); top:SetFrameLevel((v.bg and v.bg:GetFrameLevel() or v:GetFrameLevel()) + 4)
  v.title = text(top, "GameFontNormal", 13, "medium"); v.title:SetPoint("TOPLEFT", 12, -10); v.title:SetPoint("TOPRIGHT", -12, -10)
  v.title:SetJustifyH("CENTER")
  v.sub = text(top, "GameFontHighlightSmall", 11); v.sub:SetPoint("TOP", v.title, "BOTTOM", 0, -3); v.sub:SetWidth(VIEW_W - 24)
  v.sub:SetJustifyH("CENTER")
  local m = CreateFrame("DressUpModel", nil, v)
  m:SetPoint("TOPLEFT", 10, -86); m:SetPoint("BOTTOMRIGHT", -10, 92)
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
  -- Pièces du set, sous le personnage
  v.pieces = {}
  for i = 1, 12 do
    local b = CreateFrame("Button", nil, top)
    b:SetSize(PIECE, PIECE)
    b.icon = b:CreateTexture(nil, "ARTWORK"); b.icon:SetAllPoints(); b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    b.edge = b:CreateTexture(nil, "BACKGROUND"); b.edge:SetPoint("TOPLEFT", -1, 1); b.edge:SetPoint("BOTTOMRIGHT", 1, -1); b.edge:SetTexture(WHITE)
    b.check = text(b, "GameFontHighlightSmall", 10, "medium"); b.check:SetPoint("BOTTOMRIGHT", 2, -2)
    b.mat = text(b, "GameFontHighlightSmall", 10, "medium"); b.mat:SetPoint("TOPLEFT", -2, 2)
    b:SetScript("OnEnter", pieceTip)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    b:SetScript("OnClick", function(self)
      local p = self.piece
      if not (p and p.itemID) then return end
      local _, _, link = itemName(p.itemID)
      link = link or ("item:" .. p.itemID)
      if IsShiftKeyDown and IsShiftKeyDown() then linkInChat(link) return end
      if IsControlKeyDown and IsControlKeyDown() and DressUpItemLink then pcall(DressUpItemLink, link) end
    end)
    b:Hide()
    v.pieces[i] = b
  end
  v.alone = flatButton(top, "Set seul", 130, 24, function()
    ns.db.tmogAlone = not (ns.db.tmogAlone ~= false)
    view.refresh()
    dress()
  end)
  v.alone:SetPoint("BOTTOMLEFT", 12, 12)
  v.reset = flatButton(top, "Vue de départ", 130, 24, function() m.zoom, m.facing = 0, 0; dress() end)
  v.reset:SetPoint("BOTTOMRIGHT", -12, 12)
  -- Textes et pièces du set choisi
  v.refresh = function()
    local set = selectedSet()
    v.alone.text:SetText(ns.db.tmogAlone ~= false and "Set seul" or "Avec mon équipement")
    for _, b in ipairs(v.pieces) do b:Hide(); b.piece = nil end
    if not set then
      v.title:SetText("Transmogrification")
      v.sub:SetText("Choisis un set dans la liste pour l'essayer.\nGlisser : tourner · molette : zoom")
      return
    end
    v.title:SetText(set.name)
    v.worn = v.worn or wornArmor()
    local mt = matText(set, v.worn)
    v.sub:SetText(string.format("%d / %d apparences collectées", set.have, set.total) .. (mt and ("\n" .. mt) or "")
      .. "\n|cffffd100" .. howSet(set) .. "|r")
    local n = math.min(#set.pieces, #v.pieces)
    local gap = 4
    local perRow = math.min(n, 8)
    local rowW = perRow * PIECE + (perRow - 1) * gap
    for i = 1, n do
      local b, p = v.pieces[i], set.pieces[i]
      b.piece = p
      b.icon:SetTexture(itemIcon(p.itemID) or "Interface\\Icons\\INV_Misc_QuestionMark")
      b.icon:SetDesaturated(not p.have)
      local qc = QCOLOR[p.quality or 1] or QCOLOR[1]
      b.edge:SetVertexColor(qc[1], qc[2], qc[3], 1)
      b.check:SetText(p.have and "|cff4dff66✓|r" or "")
      b.mat:SetText(matOK(p, v.worn) == false and "|cffff6060✗|r" or "")
      local row, col = math.floor((i - 1) / 8), (i - 1) % 8
      b:ClearAllPoints()
      b:SetPoint("BOTTOMLEFT", v, "BOTTOM", -rowW / 2 + col * (PIECE + gap), 46 + (row == 0 and (n > 8 and PIECE + gap or 0) or 0))
      b:Show()
    end
  end
  -- Collection changée (nouvelle apparence) : liste relue ; équipement changé : matériaux portés relus
  local ev = CreateFrame("Frame")
  for _, e in ipairs({ "TRANSMOG_COLLECTION_UPDATED", "TRANSMOG_COLLECTION_SOURCE_ADDED",
    "PLAYER_EQUIPMENT_CHANGED" }) do
    pcall(ev.RegisterEvent, ev, e)
  end
  -- (une seule relecture par seconde, même si le jeu envoie plusieurs événements)
  local waiting = false
  ev:SetScript("OnEvent", function(_, e)
    if e ~= "PLAYER_EQUIPMENT_CHANGED" then cache = nil end
    v.worn = nil
    if hub:IsShown() and hub.page == "transmog" and C_Timer and not waiting then
      waiting = true
      C_Timer.After(1, function() waiting = false; if hub:IsShown() and hub.page == "transmog" then ns:ShowHub("transmog") end end)
    end
  end)
  hub.tmogView = v
  return v
end

---------------------------------------------------------------------------
-- Page « Transmogrification »
---------------------------------------------------------------------------
local FILTERS = { { "all", "Tous" }, { "done", "Collectés" }, { "todo", "À collecter" } }

PAGE_FUNCS.transmog = function()
  hub.pageTitle:SetText("Transmogrification")
  hub.pageSub:SetText("Les sets de Forever des armures que tu peux porter, essayés en 3D, même ceux que tu n'as pas encore. Clic : l'essayer · ✗ : mauvais matériau à cet emplacement")
  clearToolbar()
  hub.tmogFilter = hub.tmogFilter or "all"
  for i, f in ipairs(FILTERS) do
    toolButton(i, f[2], 90, function() hub.tmogFilter = f[1]; ns:ShowHub("transmog") end, hub.tmogFilter == f[1])
  end
  local sets = ns.TransmogSets()
  if not sets or #sets == 0 then
    if view then view:Hide() end
    placeList()
    showText(sets and "Aucun set d'un type d'armure que tu peux porter." or "La base d'objets de l'addon n'est pas chargée.")
    return
  end
  view = view or buildView()
  -- Types d'armure présents : un choix par type (encadré, à part des filtres) s'il y en a plusieurs
  local types, seen = {}, {}
  for _, s in ipairs(sets) do if s.armor and not seen[s.armor] then seen[s.armor] = true; types[#types + 1] = s.armor end end
  if not seen[hub.tmogType or 0] then hub.tmogType = false end
  if #types > 1 then
    toolButton(#FILTERS + 1, "Tous les types", 90, function() hub.tmogType = false; ns:ShowHub("transmog") end, not hub.tmogType, "secondary")
    for i, t in ipairs(types) do
      toolButton(#FILTERS + 1 + i, ARMOR_NAME[t], 70, function() hub.tmogType = t; ns:ShowHub("transmog") end, hub.tmogType == t, "secondary")
    end
  end
  view.worn = wornArmor()
  -- Liste à gauche, personnage à droite
  hub.scroll:ClearAllPoints()
  hub.scroll:SetPoint("TOPLEFT", hub.body, "TOPLEFT", 0, LIST_TOP)
  hub.scroll:SetPoint("BOTTOMRIGHT", hub.body, "BOTTOMRIGHT", -(VIEW_W + DETAIL_GAP + 16), 0)
  view:ClearAllPoints()
  view:SetPoint("TOPRIGHT", hub.body, "TOPRIGHT", 0, LIST_TOP); view:SetPoint("BOTTOMRIGHT", hub.body, "BOTTOMRIGHT", 0, 0)
  view:Show()
  local q = ns.Fold(hub.query)
  local list, lastLabel, shown = {}, false, 0
  for _, s in ipairs(sets) do
    local keep = (hub.tmogFilter == "all") or (hub.tmogFilter == "done" and s.have == s.total) or (hub.tmogFilter == "todo" and s.have < s.total)
    if keep and hub.tmogType then keep = s.armor == hub.tmogType end
    if keep and q ~= "" then
      keep = ns.Fold(s.name .. " " .. (s.label or "") .. " " .. (ARMOR_NAME[s.armor or 0] or "")
        .. " " .. howSet(s)):find(q, 1, true) ~= nil
    end
    if keep then
      -- Groupes : type d'armure (mailles et plaques : dès le niveau 40), puis raid, donjon, JcJ…
      local label = s.armor and (ARMOR_NAME[s.armor] .. (lateArmor(s.armor) and " (dès le niveau 40)" or "")) or "Autres sets"
      if s.label and s.label ~= "" then label = label .. " · " .. s.label end
      if label ~= lastLabel then list[#list + 1] = { header = label }; lastLabel = label end
      local first = s.pieces[1]
      local status = (s.have == s.total and "|cff4dff66collecté|r") or (s.have > 0 and "commencé") or "à collecter"
      -- Infobulle (calculée au survol) : comment obtenir le set, puis chaque pièce, son matériau et sa source
      local function tip()
        local t = { "|cffffd100Comment l'obtenir :|r " .. howSet(s) }
        for _, p in ipairs(s.pieces) do
          local nm = p.itemID and itemName(p.itemID) or nil
          local m, worn = matOK(p, view.worn)
          local _, _, how = pieceSource(p, true)
          t[#t + 1] = (p.have and "|cff4dff66✓|r " or "|cff9a9a9a·|r ") .. (nm or ("objet " .. tostring(p.itemID or "?")))
            .. (m == false and ("  |cffff6060✗ " .. (worn and worn ~= 0 and ("tu portes " .. ARMOR_PART[worn]) or (worn == 0 and "tu portes autre chose" or "rien d'équipé")) .. "|r") or "")
          t[#t + 1] = "      |cffb0b0b0" .. (how or "Source inconnue") .. "|r"
        end
        t[#t + 1] = "|cff9a9a9aClic : l'essayer sur ton personnage|r"
        return t
      end
      list[#list + 1] = { key = "tmog:" .. s.id, title = s.name, quality = first and first.quality or 1,
        icon = first and itemIcon(first.itemID) or nil,
        sub = howSet(s) .. " · " .. status,
        right = s.have .. " / " .. s.total, rightColor = s.have == s.total and { 0.3, 1, 0.4 } or nil,
        right2 = matText(s, view.worn, true),
        pct = s.total > 0 and (100 * s.have / s.total) or 0, tip = s.name, tipLines = tip, noWish = true,
        onClick = function()
          hub.tmogSel, hub.selKey = s.id, "tmog:" .. s.id
          for _, r in ipairs(hub.rows) do if r:IsShown() then paintRow(r) end end
          view.refresh(); dress()
        end }
      shown = shown + 1
    end
  end
  if hub.searchBox and hub.searchBox.count then hub.searchBox.count:SetText(q ~= "" and tostring(shown) or "") end
  hub.selKey = hub.tmogSel and ("tmog:" .. hub.tmogSel) or false
  showRows(list, "Aucun set ne correspond à ce filtre.")
  view.refresh()
  dress()
end
end)
