local ADDON, ns = ...
-- Partie « Mon personnage » : exécutée au démarrage seulement si le choix d'utilisation la comprend (Modules.lua)
ns.DeferModule("perso", function()

-- Repères visuels dans l'interface du jeu :
--   * flèche verte sur les améliorations dans les sacs ;
--   * sur la fiche du personnage : étoile (le meilleur) et cases d'enchantement en couleur ;
--   * meilleure récompense de quête ;
--   * alerte quand on ramasse une amélioration (et équipement automatique, si activé).

local NUM_BAGS = NUM_BAG_SLOTS or 4
local ARROW_ATLAS = "bags-greenarrow"
local ARROW_TEXTURE = "Interface\\Buttons\\UI-MicroStream-Green"

-- Atlas du client moderne s'il existe, sinon texture classique
local function setIcon(tex, atlas, file)
  local has = C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(atlas)
  if has and tex.SetAtlas then tex:SetAtlas(atlas) else tex:SetTexture(file) end
end
ns.SetGameIcon = setIcon

-- other : l'objet n'améliore pas ta spé, mais l'ensemble enregistré d'une autre (flèche bleue)
local function addArrow(button, size, link, other)
  local t = button.WFOArrow
  if not t then
    t = button:CreateTexture(nil, "OVERLAY", nil, 7)
    t:SetSize(size or 16, size or 16)
    t:SetPoint("TOPLEFT", 1, -1)
    setIcon(t, ARROW_ATLAS, ARROW_TEXTURE)
    button.WFOArrow = t
  end
  -- Réglage : jaune pour une armure plus légère que celle de ta classe
  local lighter = other and "other" or (link and ns.ConfortOn and ns:ConfortOn("arrowTiers") and ns:LighterArmor(link)) or false
  if lighter ~= (t.wfoLighter or false) then
    t.wfoLighter = lighter
    t:SetDesaturated(lighter and true or false)
    if other then t:SetVertexColor(0.35, 0.72, 1) elseif lighter then t:SetVertexColor(1, 0.82, 0) else t:SetVertexColor(1, 1, 1) end
  end
  return t
end

-- L'objet est-il une amélioration pour la spé actuelle ? (jamais pour un emplacement verrouillé)
function ns:IsUpgrade(link)
  if self:AllSlotsLocked(ns.GetEquipLoc(link)) then return false, nil end
  local diff = self:UpgradeGain(link)
  return diff ~= nil and diff > 0.05, diff
end

---------------------------------------------------------------------------
-- Sacs
---------------------------------------------------------------------------
local function bagButtons(fn)
  if ns.BagViewEach then ns.BagViewEach(fn) end -- (sacs rangés par usage, SacsRubriques.lua)
  -- Client moderne : sacs réunis ou séparés, boutons énumérables
  if ContainerFrameUtil_EnumerateContainerFrames then
    local ok = pcall(function()
      for _, frame in ContainerFrameUtil_EnumerateContainerFrames() do
        if frame:IsShown() and frame.EnumerateValidItems then
          for _, button in frame:EnumerateValidItems() do
            local bag = button.GetBagID and button:GetBagID()
            local slot = button.GetID and button:GetID()
            if bag and slot then fn(button, bag, slot) end
          end
        end
      end
    end)
    if ok then return end
  end
  -- Ancienne interface : ContainerFrameN / ContainerFrameNItemM
  for i = 1, (NUM_CONTAINER_FRAMES or 13) do
    local frame = _G["ContainerFrame" .. i]
    if frame and frame:IsShown() then
      local bag = frame:GetID()
      for j = 1, (frame.size or 36) do
        local button = _G["ContainerFrame" .. i .. "Item" .. j]
        if button then fn(button, bag, button:GetID()) end
      end
    end
  end
end

-- Marque du joueur (Réglages › Butin et marchands) : une pièce « à vendre », un cadenas « à garder »
local bagMarks = setmetatable({}, { __mode = "k" }) -- (rien n'est écrit sur les boutons du jeu)
local function bagMark(button, id)
  local mark = id and ns.ConfortIsKept and ns:ConfortOn("markSigns") and (ns.ConfortIsKept(id) and "keep" or ns.ConfortIsJunk(id) and "junk") or nil
  local t = bagMarks[button]
  if not mark then if t then t:Hide() end return end
  if not t then
    t = button:CreateTexture(nil, "OVERLAY", nil, 7)
    t:SetPoint("TOPRIGHT", -1, -1)
    bagMarks[button] = t
  end
  t:SetSize(mark == "keep" and 13 or 16, mark == "keep" and 13 or 16)
  if mark == "keep" then setIcon(t, "Padlock", "Interface\\Buttons\\LockButton-Locked-Up") else setIcon(t, "bags-junkcoin", "Interface\\MoneyFrame\\UI-GoldIcon") end
  t:Show()
end

-- À quoi sert l'objet (option « bagPurpose ») : un petit signe en bas à gauche
local purposeMarks = setmetatable({}, { __mode = "k" }) -- (rien n'est écrit sur les boutons du jeu)
local PURPOSE_ICON = { quest = "Interface\\GossipFrame\\AvailableQuestIcon", open = "Interface\\Buttons\\UI-GroupLoot-Coin-Up", none = "Interface\\Buttons\\UI-GroupLoot-Pass-Up" }
local function purposeMark(button, id, on)
  local kind, line
  if on and id and ns.ItemPurpose then
    local ok, k, l = pcall(ns.ItemPurpose, id)
    if ok then kind, line = k, l end
  end
  local t = purposeMarks[button]
  if not kind then if t then t:Hide() end return end
  if not t then
    t = button:CreateTexture(nil, "OVERLAY", nil, 7)
    t:SetSize(13, 13); t:SetPoint("BOTTOMLEFT", 1, 1)
    purposeMarks[button] = t
  end
  t:SetTexture(kind == "prof" and ns.RecipeLineIcon(line) or PURPOSE_ICON[kind])
  if t.SetTexCoord then if kind == "prof" then t:SetTexCoord(0.07, 0.93, 0.07, 0.93) else t:SetTexCoord(0, 1, 0, 1) end end
  if t.SetDesaturated then t:SetDesaturated(kind == "none") end
  t:SetAlpha(kind == "none" and 0.8 or 1)
  t.kind = kind
  t:Show()
end
ns._BagPurposeMarks = purposeMarks -- (tests)

-- Deuxième flèche, bleue, à côté de la verte : la pièce améliore ta spé ET l'ensemble d'une autre de tes spés
local bothArrows = setmetatable({}, { __mode = "k" }) -- (rien n'est écrit sur les boutons du jeu)
local function bothArrow(button, on)
  local t = bothArrows[button]
  if not on then if t then t:Hide() end return end
  if not t then
    t = button:CreateTexture(nil, "OVERLAY", nil, 7)
    t:SetSize(16, 16)
    t:SetPoint("TOPLEFT", 10, -1)
    setIcon(t, ARROW_ATLAS, ARROW_TEXTURE)
    t:SetDesaturated(true); t:SetVertexColor(0.35, 0.72, 1)
    bothArrows[button] = t
  end
  t:Show()
end
ns._BagBothArrows = bothArrows -- (tests)

function ns:UpdateBagArrows()
  local enabled, sets = self:Opt("bagArrows"), self.OtherSetGain and self:Opt("setArrows")
  local purpose = ns.ConfortOn and ns:ConfortOn("bagPurpose")
  bagButtons(function(button, bag, slot)
    local show, link, other, both = false, nil, false, false
    local mine = bag >= 0 and bag <= NUM_BAGS + 1 and C_Container and C_Container.GetContainerItemInfo(bag, slot)
    bagMark(button, mine and mine.itemID)
    purposeMark(button, mine and mine.itemID, purpose and bag <= NUM_BAGS)
    if enabled and mine and bag <= NUM_BAGS then
      link = mine.hyperlink -- (une seule lecture de la case)
      if ns.isStr(link) and ns.GetEquipLoc(link) and self:CanUseBagItem(bag, slot, link) then
        show = self:IsUpgrade(link)
        if sets and self:OtherSetGain(link) then
          if show then both = true else show, other = true, true end
        end
      end
    end
    if show then addArrow(button, nil, link, other):Show() elseif button.WFOArrow then button.WFOArrow:Hide() end
    bothArrow(button, both)
  end)
end

if ns.ConfortWhen then ns.ConfortWhen("arrowTiers", function() ns:UpdateBagArrows() end) end

local bagPending = false
function ns:ScheduleBagArrows()
  if bagPending then return end
  bagPending = true
  C_Timer.After(0.1, function()
    bagPending = false
    ns:UpdateBagArrows()
  end)
end

---------------------------------------------------------------------------
-- Fiche du personnage
---------------------------------------------------------------------------
local CHAR_SLOTS = {
  [1] = "CharacterHeadSlot", [2] = "CharacterNeckSlot", [3] = "CharacterShoulderSlot", [15] = "CharacterBackSlot",
  [5] = "CharacterChestSlot", [9] = "CharacterWristSlot", [10] = "CharacterHandsSlot", [6] = "CharacterWaistSlot",
  [7] = "CharacterLegsSlot", [8] = "CharacterFeetSlot", [11] = "CharacterFinger0Slot", [12] = "CharacterFinger1Slot",
  [13] = "CharacterTrinket0Slot", [14] = "CharacterTrinket1Slot", [16] = "CharacterMainHandSlot",
  [17] = "CharacterSecondaryHandSlot", [18] = "CharacterRangedSlot",
}
-- Côté de la fiche où est la pièce : sa case d'enchantement se place vers le personnage
local RIGHT_COLUMN = { [10] = true, [6] = true, [7] = true, [8] = true, [11] = true, [12] = true, [13] = true, [14] = true }
local BOTTOM_ROW = { [16] = true, [17] = true, [18] = true }

-- Repères d'une pièce, créés une fois : verrou, étoile (déjà le meilleur) et case d'enchantement à côté, comme sur
-- la page Équipement de FORGEVER. Plus de niveau d'objet ni de pourcentage sur l'icône (demandé le 09/12/2026 : la
-- fiche restait chargée), ni de flèche verte (elle faisait penser à une amélioration dans les sacs) ; le détail est
-- dans l'infobulle et dans FORGEVER.
-- Case d'enchantement (dessin demandé le 10/12/2026, capture à l'appui) : 18 px, en bas de la pièce, à 4 px de son
-- cadre ; fond sombre et contour fin. Enchantement posé : son image officielle (icône de son sort), contour bleu ;
-- enchantement utile manquant : « + » doré. Le détail (mieux possible, quoi poser, recette) est au survol.
local BOX, BOX_GAP = 18, 4
local EDGE_ON, EDGE_OFF = { 0.25, 0.55, 1 }, { 0.28, 0.25, 0.20 }
ns.ENCH_SHEET_EDGES = { on = EDGE_ON, off = EDGE_OFF }
-- Fiche refaite une fois, même si les 17 flèches du jeu se cachent ensemble
local soon = false
function ns._SheetSoon()
  if soon then return end
  soon = true
  C_Timer.After(0.05, function() soon = false; ns:UpdateCharacterSheet() end)
end
local function slotMarks(button, slot)
  if button.WFOLock then return end
  -- Alt + clic droit : verrouiller / libérer l'emplacement
  button:HookScript("OnClick", function(_, mouse)
    if mouse == "RightButton" and IsAltKeyDown and IsAltKeyDown() then ns:ToggleLock(slot) end
  end)
  local lock = button:CreateTexture(nil, "OVERLAY", nil, 7)
  lock:SetSize(14, 14)
  lock:SetPoint("BOTTOMRIGHT", -1, 1)
  setIcon(lock, "Padlock", "Interface\\Buttons\\LockButton-Locked-Up")
  button.WFOLock = lock
  -- Case d'enchantement : contour de couleur, fond sombre, icône de l'enchantement posé ou « + » s'il manque
  local e = CreateFrame("Button", nil, button)
  e:SetSize(BOX, BOX)
  e:SetFrameLevel((button:GetFrameLevel() or 1) + 6)
  e.edge = e:CreateTexture(nil, "BACKGROUND", nil, 0)
  e.edge:SetPoint("TOPLEFT", -1, 1); e.edge:SetPoint("BOTTOMRIGHT", 1, -1)
  e.edge:SetColorTexture(EDGE_OFF[1], EDGE_OFF[2], EDGE_OFF[3], 0.9)
  local bg = e:CreateTexture(nil, "BACKGROUND", nil, 1)
  bg:SetAllPoints(); bg:SetColorTexture(0.06, 0.07, 0.09, 1)
  e.icon = e:CreateTexture(nil, "ARTWORK")
  e.icon:SetAllPoints(); e.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  e.plus = ns.TrFS(e:CreateFontString(nil, "OVERLAY", "GameFontNormal"))
  e.plus:SetPoint("CENTER", 0, 1); e.plus:SetText("+"); e.plus:SetTextColor(0.85, 0.7, 0.35)
  if RIGHT_COLUMN[slot] then e:SetPoint("BOTTOMRIGHT", button, "BOTTOMLEFT", -BOX_GAP, 0)
  elseif BOTTOM_ROW[slot] then e:SetPoint("BOTTOM", button, "TOP", 0, BOX_GAP)
  else e:SetPoint("BOTTOMLEFT", button, "BOTTOMRIGHT", BOX_GAP, 0) end
  e:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    ns.TrAdd(GameTooltip, self.title or "", 1, 1, 1)
    if self.sub then ns.TrAdd(GameTooltip, self.sub, 0.7, 0.7, 0.7, true) end
    if ns.ShowHubSlot then ns.TrAdd(GameTooltip, "Clic : détail de l'emplacement", 0.5, 0.5, 0.5) end
    GameTooltip:Show()
  end)
  e:SetScript("OnLeave", function() GameTooltip:Hide() end)
  e:SetScript("OnClick", function() if ns.ShowHubSlot then ns:ShowHubSlot(slot) end end)
  e.star = e:CreateTexture(nil, "OVERLAY", nil, 4); e.star:SetSize(12, 12); e.star:SetPoint("CENTER", e, "TOPRIGHT", -1, -1)
  setIcon(e.star, "PetJournal-FavoritesIcon", "Interface\\Common\\FavoritesIcon")
  e.star:Hide(); e:Hide()
  button.WFOEnchBox = e
  local pop = button.popoutButton
  if type(pop) == "table" and pop.HookScript then
    pop:HookScript("OnShow", function() e:Hide() end)
    pop:HookScript("OnHide", function() ns._SheetSoon() end)
  end
  -- Étoile : meilleur objet disponible en jeu pour cet emplacement
  -- Coin supérieur droit, à cheval sur le bord, au-dessus de tout (cadre dédié)
  local holder = CreateFrame("Frame", nil, button)
  holder:SetAllPoints(); holder:SetFrameLevel((button:GetFrameLevel() or 1) + 5)
  local star = holder:CreateTexture(nil, "OVERLAY", nil, 7)
  star:SetSize(22, 22)
  star:SetPoint("CENTER", button, "TOPRIGHT", -3, -3)
  setIcon(star, "PetJournal-FavoritesIcon", "Interface\\Common\\FavoritesIcon")
  star:Hide()
  button.WFOStar = star
end

---------------------------------------------------------------------------
-- La fiche du jeu à l'allure de la page Équipement (22/12/2026, « juste la partie personnage et enchantement ») : décor de
-- ta race en couleurs et assombri, pièces au bord fin de leur qualité sans le cadre ouvragé, gain possible en bas, case
-- d'enchantement au milieu du côté. Rien n'est déplacé ni remplacé : le cadre ouvragé et le voile du jeu sont seulement
-- rendus invisibles, et reviennent quand le réglage est coupé.
---------------------------------------------------------------------------
local QUAL = { [0] = { 0.62, 0.62, 0.62 }, [1] = { 1, 1, 1 }, [2] = { 0.12, 1, 0 }, [3] = { 0, 0.44, 0.87 }, [4] = { 0.64, 0.21, 0.93 }, [5] = { 1, 0.5, 0 } }
local NIGHT, EMPTY = { 0.039, 0.048, 0.082 }, { 0.22, 0.26, 0.36 }
local plates = {} -- pièce du jeu → son bord et son gain (rien n'est écrit sur les boutons du jeu)
local dimmed -- voile posé sur le décor
local veil = 0.75 -- force du voile du jeu
local function lookOn() return ns:Opt("charSheet") and ns:ConfortOn("charSheetLook") end
local function plateOf(button)
  local p = plates[button]
  if p then return p end
  p = CreateFrame("Frame", nil, button)
  p:SetAllPoints(); p:SetFrameLevel((button:GetFrameLevel() or 1) + 4)
  p.edges = {}
  for k, a in ipairs({ { "TOPLEFT", "TOPRIGHT" }, { "BOTTOMLEFT", "BOTTOMRIGHT" }, { "TOPLEFT", "BOTTOMLEFT" }, { "TOPRIGHT", "BOTTOMRIGHT" } }) do
    local t = p:CreateTexture(nil, "OVERLAY", nil, 2)
    t:SetPoint(a[1]); t:SetPoint(a[2])
    if k <= 2 then t:SetHeight(2) else t:SetWidth(2) end
    p.edges[k] = t
  end
  p.bg = p:CreateTexture(nil, "OVERLAY", nil, 1); p.bg:SetColorTexture(0, 0, 0, 0.7)
  p.bg:SetPoint("BOTTOMLEFT", 2, 2); p.bg:SetPoint("BOTTOMRIGHT", -2, 2); p.bg:SetHeight(12)
  p.gain = ns.ConfortText(p, "bold", 10); p.gain:SetPoint("BOTTOM", 0, 3); p.gain:SetJustifyH("CENTER"); p.gain:SetTextColor(0.3, 1, 0.4)
  plates[button] = p
  return p
end
local function dressSlot(button, slot, on, pct)
  local ornate = button.BorderFrame
  if type(ornate) == "table" and ornate.SetAlpha then ornate:SetAlpha(on and 0 or 1) end
  if not on then if plates[button] then plates[button]:Hide() end return end
  local p = plateOf(button)
  local ok, q = pcall(GetInventoryItemQuality, "player", slot)
  local c = ok and ns.isNum(q) and (QUAL[q] or QUAL[1]) or EMPTY
  for _, t in ipairs(p.edges) do t:SetColorTexture(c[1], c[2], c[3], 1) end
  p.gain:SetText(ns.isNum(pct) and string.format("+%.0f%%", pct) or "")
  p.bg:SetShown(ns.isNum(pct)); p:Show()
end
-- Case des munitions : son cadre n'a pas de nom (une image du fond), plus la bordure du bouton ; tous deux cachés
local ammoArt
local function dressAmmo(on)
  local b = CharacterAmmoSlot
  if type(b) ~= "table" or not b.GetRegions or (not on and not ammoArt) then return end
  if not ammoArt then
    ammoArt = {}
    for _, t in ipairs({ b:GetRegions() }) do
      local ok, a = pcall(function() return t:GetAtlas() end)
      if ok and ns.isStr(a) and a:lower():find("gearslotsmall", 1, true) then ammoArt[#ammoArt + 1] = t end
    end
    local n = b.GetNormalTexture and b:GetNormalTexture()
    if type(n) == "table" then ammoArt[#ammoArt + 1] = n end
  end
  for _, t in ipairs(ammoArt) do t:SetAlpha(on and 0 or 1) end
  dressSlot(b, 0, on)
end
-- Case d'enchantement : au milieu du côté (allure de l'addon), en bas de la pièce sinon
local function placeEnch(e, button, slot, on)
  if e.placed == (on and 1 or 0) then return end
  e.placed = on and 1 or 0
  e:SetSize(on and 19 or BOX, on and 19 or BOX)
  e:ClearAllPoints()
  local v, gap = on and "" or "BOTTOM", on and 5 or BOX_GAP
  if RIGHT_COLUMN[slot] then e:SetPoint(v .. "RIGHT", button, v .. "LEFT", -gap, 0)
  elseif BOTTOM_ROW[slot] then e:SetPoint("BOTTOM", button, "TOP", 0, gap)
  else e:SetPoint(v .. "LEFT", button, v .. "RIGHT", gap, 0) end
end
-- Le décor : le jeu met déjà celui de ta race, en gris ; ses couleurs reviennent, sous le même voile que dans l'addon
local function dressBack()
  local m = CharacterModelScene
  if type(m) ~= "table" or not m.CreateTexture or type(m.BackgroundTopLeft) ~= "table" then return end
  local on = lookOn()
  if not on and not dimmed then return end
  for _, k in ipairs({ "BackgroundTopLeft", "BackgroundTopRight", "BackgroundBotLeft", "BackgroundBotRight" }) do
    if type(m[k]) == "table" then pcall(m[k].SetDesaturated, m[k], not on) end
  end
  if type(m.BackgroundOverlay) == "table" then
    -- (sa force dépend de la race : retenue avant de le cacher)
    local a = m.BackgroundOverlay:GetAlpha()
    if ns.isNum(a) and a > 0 then veil = a end
    m.BackgroundOverlay:SetAlpha(on and 0 or veil)
  end
  if not dimmed then
    dimmed = { m:CreateTexture(nil, "BORDER", nil, 1), m:CreateTexture(nil, "BORDER", nil, 2) }
    dimmed[1]:SetAllPoints(); dimmed[1]:SetColorTexture(0, 0, 0, 0.42)
    local f = dimmed[2]
    f:SetPoint("BOTTOMLEFT"); f:SetPoint("BOTTOMRIGHT"); f:SetHeight(170); f:SetColorTexture(1, 1, 1, 1)
    local r, g, b = NIGHT[1], NIGHT[2], NIGHT[3]
    f.ok = CreateColor and pcall(f.SetGradient, f, "VERTICAL", CreateColor(r, g, b, 1), CreateColor(r, g, b, 0)) or false
  end
  dimmed[1]:SetShown(on and true or false); dimmed[2]:SetShown(on and dimmed[2].ok and true or false)
end
-- (le jeu remet son décor gris à chaque ouverture)
if hooksecurefunc and PaperDollBgDesaturate then hooksecurefunc("PaperDollBgDesaturate", function() pcall(dressBack) end) end
ns._SheetPlates = plates -- (tests)

function ns:UpdateCharacterSheet()
  if not (CharacterFrame and CharacterFrame:IsShown()) then return end
  local enabled = self:Opt("charSheet")
  local look = lookOn()
  pcall(dressBack)
  for name, slot in pairs({ CharacterShirtSlot = 4, CharacterTabardSlot = 19 }) do if _G[name] then dressSlot(_G[name], slot, look) end end
  pcall(dressAmmo, look)
  local e = self:Equipped()
  -- Emplacements qui ont une amélioration disponible en jeu (pas d'étoile sur ceux-là)
  local upSlots = {}
  -- Emplacements que la recherche ne compare pas (main gauche d'une spé à deux mains…) : rien de proposé ne veut pas dire
  -- « rien de mieux »
  local notCompared = {}
  local computed = false
  if enabled and ns.ITEMS_DB then
    local ok, best = pcall(self.BestInGame, self, 1)
    computed = ok and type(best) == "table" and #best > 0
    local key = self:GetProfileKey()
    for _, r in ipairs(ok and best or {}) do
      local top = r.list[1]
      if r.skipped then for _, sl in ipairs(r.group.slots) do notCompared[sl] = true end end
      if top then
        for _, sl in ipairs(r.group.slots) do
          if #r.group.slots == 1 or not top.s then
            upSlots[sl] = top.pct
          else
            -- Paire (anneaux, bijoux) : l'amélioration ne vaut que pour l'objet qu'elle bat vraiment
            local cur = e.links[sl]
            local okS, cs = pcall(self.ScoreItem, self, cur, { slot = sl, profileKey = key, replacedHit = cur and self:HitOf(cur) or 0, replacedExp = cur and self:ExpOf(cur) or 0 })
            cs = (okS and ns.isNum(cs)) and cs or 0
            if not cur or top.s > cs + 0.05 then upSlots[sl] = self:GainPct(top.s - cs, cs, key) end
          end
        end
      end
    end
  end
  -- Conseils d'enchantement (mêmes cases que la page Équipement de FORGEVER)
  local advice = {}
  if enabled then
    local okA, adv = pcall(self.EnchantAdvice, self)
    for _, x in ipairs(okA and type(adv) == "table" and adv or {}) do advice[x.slot] = x end
  end
  local toEnchant = 0
  for slot, name in pairs(CHAR_SLOTS) do
    local button = _G[name]
    if button then
      slotMarks(button, slot)
      local locked = self:IsLocked(slot)
      if locked then button.WFOLock:Show() else button.WFOLock:Hide() end
      local pct = upSlots[slot]
      local link = e.links[slot]
      -- Étoile : meilleure pièce du jeu pour ta spé dans l'absolu (rang fixe 1er, comme l'infobulle), ou rien de mieux à obtenir
      local rank1 = false
      if enabled and link then local okR, rr = pcall(self.SlotRank, self, link); rank1 = okR and rr == 1 end
      local bis = computed and enabled and link and (rank1 or (not pct and not locked and not notCompared[slot])) and ns.SLOT_NAMES[slot]
      if bis then button.WFOStar:Show() else button.WFOStar:Hide() end
      button.WFOStar:SetSize(look and 16 or 22, look and 16 or 22)
      dressSlot(button, slot, look, not locked and pct and pct >= 0.5 and pct or nil)
      -- Case d'enchantement : l'image officielle de l'enchantement posé (contour bleu), ou « + » doré s'il en manque
      -- un utile ; ce qu'il faut poser, sa recette, ou ce qui serait mieux : au survol
      local box = button.WFOEnchBox
      local okB, info = false, nil
      if enabled and link then okB, info = pcall(self.EnchantBoxInfo, self, slot, link, advice[slot]) end
      if okB and info then
        local missing = info.state == "missing"
        if missing then toEnchant = toEnchant + 1 end
        -- (allure de l'addon : bord vert, or ou rouge selon l'état, et ce qu'il faudrait poser montré en gris)
        local c = look and (ns.ENCH_BOX_COLORS[info.state] or ns.ENCH_BOX_COLORS.best) or missing and EDGE_OFF or EDGE_ON
        placeEnch(box, button, slot, look)
        if info.icon and (look or not missing) then
          box.icon:SetTexture(info.icon); box.icon:SetDesaturated(missing); box.icon:SetAlpha(missing and 0.55 or 1)
          box.icon:Show(); box.plus:Hide()
        else
          box.icon:Hide(); box.plus:Show()
        end
        box.edge:SetColorTexture(c[1], c[2], c[3], 0.9)
        box.state = info.state
        box.title, box.sub = info.title, info.sub
        box.star:SetShown(info.top and true or false)
        -- (page des ensembles du jeu ouverte : sa flèche de choix est au même endroit, elle passe d'abord)
        local pop = button.popoutButton
        box:SetShown(not (type(pop) == "table" and pop:IsShown()))
      else
        box:Hide()
      end
    end
  end
  -- Niveau d'objet moyen sous le personnage
  local holder = CharacterModelScene or CharacterModelFrame or PaperDollFrame
  if holder then
    if not self.avgText then
      -- Petite police, largeur limitée au cadre du personnage (le texte débordait du cadre)
      self.avgText = ns.TrFS(holder:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"))
      self.avgText:SetPoint("BOTTOMLEFT", holder, "BOTTOMLEFT", 4, 6)
      self.avgText:SetPoint("BOTTOMRIGHT", holder, "BOTTOMRIGHT", -4, 6)
      self.avgText:SetJustifyH("CENTER")
      pcall(self.avgText.SetWordWrap, self.avgText, false)
    end
    if enabled then
      local bis = 0
      for _, n in pairs(CHAR_SLOTS) do local b = _G[n]; if b and b.WFOStar and b.WFOStar:IsShown() then bis = bis + 1 end end
      local gs = ns.GearScoreOn() and self:MyGearScore()
      self.avgText:SetText(string.format("iLvl moyen %s%s%s%s", ns._HubDec(string.format("%.1f", self:AverageItemLevel())), gs and ("  ·  " .. ns.GearScoreText(gs)) or "",
        bis > 0 and string.format("  ·  |cffffd100%d au meilleur|r", bis) or "",
        toEnchant > 0 and string.format("  ·  |cffff4040%d à enchanter|r", toEnchant) or ""))
      self.avgText:Show()
    else
      self.avgText:Hide()
    end
  end
end

---------------------------------------------------------------------------
-- Récompenses de quête
---------------------------------------------------------------------------
-- Bouton de récompense existant (jamais créé ici : QuestInfo_GetRewardButton en créerait depuis l'addon)
local function rewardButton(i)
  local rf = QuestInfoFrame and QuestInfoFrame.rewardsFrame
  local list = rf and rf.RewardButtons
  local b = type(list) == "table" and list[i]
  return b or _G["QuestInfoRewardsFrameQuestInfoItem" .. i] or _G["QuestInfoItem" .. i]
end

local function hideRewardArrows()
  for i = 1, 10 do
    local b = rewardButton(i)
    if b and b.WFOArrow then b.WFOArrow:Hide() end
  end
  for _, f in ipairs({ QuestInfoRewardsFrame or false, MapQuestInfoRewardsFrame or false }) do
    for _, b in ipairs(f and type(f.RewardButtons) == "table" and f.RewardButtons or {}) do
      if b.WFOArrow then b.WFOArrow:Hide() end
    end
  end
end

-- Récompense au choix utilisable ? (même indication que l'interface du jeu, qui teinte en rouge sinon)
local function choiceUsable(i, link)
  if GetQuestItemInfo then
    local ok, name, _, _, _, usable = pcall(GetQuestItemInfo, "choice", i)
    if ok and name ~= nil and not usable then return false end
  end
  local info = ns.ItemInfo(link)
  if info and info.db and not ns:CanWear(info.db) then return false end
  return true
end

-- Toutes les récompenses qui t'améliorent ont leur flèche : au choix ou données d'office, dans la fenêtre de la quête
-- comme dans le journal (fenêtre du jeu remplie par QuestInfo_Display : boutons RewardButtons, b.type « choice » ou
-- « reward », b:GetID() son rang). Dans le journal, le lien vient des fonctions du journal.
local advised -- lien de la récompense conseillée (la plus chère quand rien n'améliore) : sa flèche reste
local function rewardInfo(inLog, kind, i)
  local fn
  if inLog then fn = kind == "choice" and GetQuestLogChoiceInfo or GetQuestLogRewardInfo
  else fn = GetQuestItemInfo end
  if not fn then return nil end
  if inLog then return pcall(fn, i) end
  return pcall(fn, kind, i)
end
local function rewardLink(inLog, kind, i)
  local fn = inLog and GetQuestLogItemLink or GetQuestItemLink
  if not fn then return nil end
  local ok, link = pcall(fn, kind, i)
  return ok and ns.isStr(link) and link or nil
end
local function markRewards()
  local on = ns:Opt("questReward")
  -- (la fenêtre de la carte montre toujours une quête du journal ; l'autre sert aux deux, QuestInfoFrame.questLog le dit)
  local logged = QuestInfoFrame and QuestInfoFrame.questLog and true or false
  for _, f in ipairs({ QuestInfoRewardsFrame or false, MapQuestInfoRewardsFrame or false }) do
    local inLog = f == MapQuestInfoRewardsFrame or logged
    local list = f and type(f.RewardButtons) == "table" and f.RewardButtons or {}
    local shown = f and f.IsVisible and f:IsVisible()
    for _, b in ipairs(list) do
      local show, link = false, nil
      if on and shown and b:IsShown() and b.objectType == "item" and (b.type == "choice" or b.type == "reward") then
        local i = b:GetID()
        link = rewardLink(inLog, b.type, i)
        if link and ns.GetEquipLoc(link) then
          local ok, name, _, _, _, usable = rewardInfo(inLog, b.type, i)
          local info = ns.ItemInfo(link)
          local wear = not (ok and name ~= nil and not usable) and not (info and info.db and not ns:CanWear(info.db))
          show = wear and ns:IsUpgrade(link) or false
        end
        if not show and advised and link == advised and not inLog and b.type == "choice" then show = true end
      end
      if show then addArrow(b, 20, link):Show() elseif b.WFOArrow then b.WFOArrow:Hide() end
    end
  end
end
ns._MarkQuestRewards = markRewards -- (tests)
local markSoon, markHook = false, false
local function hookRewards()
  if markHook or type(QuestInfo_Display) ~= "function" or not hooksecurefunc then return end
  markHook = true
  -- Un instant après : le jeu a fini de remplir les boutons (et la quête suivante les réutilise)
  hooksecurefunc("QuestInfo_Display", function()
    if markSoon or not ns:Opt("questReward") then return end
    markSoon = true
    C_Timer.After(0.05, function() markSoon = false; markRewards() end)
  end)
end
ns._HookQuestRewards = hookRewards -- (tests)
if C_Timer then C_Timer.After(0, hookRewards) end

local arrowHook = false
local lastAdvice -- dernier conseil écrit, oublié à la fermeture : la fenêtre ouverte envoie plusieurs fois l'événement
function ns:CheckQuestRewards()
  -- Les boutons de récompense resservent pour la quête suivante : flèche cachée à la fermeture de la fenêtre
  if not arrowHook and QuestFrame and QuestFrame.HookScript then
    arrowHook = true
    QuestFrame:HookScript("OnHide", function() lastAdvice, advised = nil, nil; hideRewardArrows() end)
  end
  hookRewards()
  hideRewardArrows()
  advised = nil
  if not self:Opt("questReward") or not GetNumQuestChoices then return end
  local n = GetNumQuestChoices() or 0
  if n < 2 then return markRewards() end
  local bestI, bestGain, bestPct, priceI, bestPrice = nil, 0.05, 0, nil, -1
  local missing = false
  for i = 1, n do
    local link = GetQuestItemLink and GetQuestItemLink("choice", i)
    if ns.isStr(link) then
      local diff, pct
      if choiceUsable(i, link) and not self:AllSlotsLocked(ns.GetEquipLoc(link)) then diff, pct = self:UpgradeGain(link) end
      if diff and diff > bestGain then bestI, bestGain, bestPct = i, diff, pct end
      local GetInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo
      local ok, _, _, _, _, _, _, _, _, _, _, price = pcall(GetInfo, link)
      if ok and ns.isNum(price) and price > bestPrice then priceI, bestPrice = i, price end
    else missing = true end
  end
  local pick = bestI or priceI
  if not pick then return markRewards() end
  advised = GetQuestItemLink("choice", pick)
  local b = rewardButton(pick)
  if b then addArrow(b, 20, advised):Show() end
  markRewards()
  -- Récompense pas encore chargée : pas de « rien n'améliore » trop tôt (QUEST_ITEM_UPDATE reviendra)
  if not bestI and missing then return end
  local link = GetQuestItemLink("choice", pick)
  local advice = link .. (bestI and ":+" or ":=")
  if advice == lastAdvice then return end
  lastAdvice = advice
  if not ns:ConfortOn("questRewardSay") then return end
  if bestI then
    ns.Notice(string.format("Récompense conseillée : %s  |cff00ff00+%.1f (+%.0f %%)|r", link, bestGain, bestPct))
  else
    ns.Notice("Aucune récompense n'améliore ton équipement. La plus chère à revendre : " .. link)
  end
end

---------------------------------------------------------------------------
-- Butin : alerte et équipement automatique
---------------------------------------------------------------------------
local known -- objets déjà vus (sacs et équipement porté)

-- Lien sans le niveau du joueur ni sa spé, que le jeu y écrit aussi : ils changent au passage de niveau, pas l'objet
local function lootKey(link)
  return (link:gsub("(|Hitem:%d+:[^:|]*:[^:|]*:[^:|]*:[^:|]*:[^:|]*:[^:|]*:[^:|]*:)%d*:%d*", "%1:", 1))
end

-- Relevé brut des objets des sacs : objet -> nombre, et un emplacement avec son lien. Tous comptent, sans lire leur
-- infobulle : un objet non équipable peut être dans la liste de souhaits, un objet encore trop haut niveau ne devient
-- pas « ramassé » au passage de niveau
local function bagLinks()
  local count, where = {}, {}
  if not C_Container then return count, where end
  for bag = 0, NUM_BAGS do
    for s = 1, C_Container.GetContainerNumSlots(bag) or 0 do
      local info = C_Container.GetContainerItemInfo(bag, s)
      local link = info and info.hyperlink
      if ns.isStr(link) then
        local k = lootKey(link)
        count[k] = (count[k] or 0) + 1
        where[k] = where[k] or { bag, s, link }
      end
    end
  end
  return count, where
end

function ns:CheckNewLoot()
  -- Rien à surveiller (alerte, équipement automatique et liste de souhaits coupés ou vide) : pas de lecture des sacs ;
  -- le relevé repart de zéro, la première lecture après allumage ne fait que noter ce que tu as déjà
  local wish = self.db and self.db.wish and self.db.wish[self.charKey]
  if not (self:Opt("lootAlert") or self:Opt("autoEquip") or (wish and next(wish))) then known = nil; return end
  -- En combat (munitions, nourriture : les sacs changent sans cesse) : relu à la fin du combat
  if InCombatLockdown and InCombatLockdown() then return end
  local now, where = bagLinks()
  -- Pièces portées comptées avec : une pièce qu'on retire ou qu'on remet n'est pas « ramassée »
  for slot = 1, 19 do
    local link = GetInventoryItemLink("player", slot)
    if ns.isStr(link) then local k = lootKey(link); now[k] = (now[k] or 0) + 1 end
  end
  if known then
    local alerts, ups = 0, 0
    for k, count in pairs(now) do
      local w = where[k]
      if w and count > (known[k] or 0) then
        local link = w[3]
        local id = ns.GetItemID(link)
        if id and self.Wishlist and self:Wishlist()[id] and ns:ConfortOn("wishAlert") then
          ns.Notice("|cffffd100Liste de souhaits|r : tu as obtenu " .. link .. " !")
          if PlaySound and ns:ConfortOn("wishSound") then pcall(PlaySound, (SOUNDKIT and SOUNDKIT.UI_EPICLOOT_TOAST) or 8959) end
        end
        local up, diff = false, nil
        if ns.GetEquipLoc(link) and self:CanUseBagItem(w[1], w[2], link) then up, diff = self:IsUpgrade(link) end
        if up then
          self._autoLoot = self._autoLoot or {}
          self._autoLoot[link] = true
          ups = ups + 1 -- compté même sans alerte : l'équipement automatique n'en dépend pas
          if self:Opt("lootAlert") and alerts < 3 then
            alerts = alerts + 1
            local _, pct = self:UpgradeGain(link)
            ns.Notice(string.format("|cff00ff00Amélioration ramassée|r : %s  +%.1f (+%.0f %%)", link, diff, pct or 0))
            if self:Opt("lootSound") and PlaySound then
              pcall(PlaySound, (SOUNDKIT and SOUNDKIT.UI_EPICLOOT_TOAST) or 8959)
            end
          end
        end
      end
    end
    if not self:Opt("autoEquip") then self._autoLoot = nil end
    if ups > 0 and self:Opt("autoEquip") and not InCombatLockdown() then
      C_Timer.After(0.5, function() ns:EquipBest(true, 0, nil, ns._autoLoot) end)
    end
  end
  -- (on garde le plus grand nombre vu : un objet rangé à la banque ou envoyé par courrier puis repris ne redevient pas
  -- « obtenu »)
  if known then for k, c in pairs(known) do if (now[k] or 0) < c then now[k] = c end end end
  known = now
end
end)

-- (le signe d'usage suit son option, et les métiers lus un à un après la connexion)
if ns.ConfortWhen then ns.ConfortWhen("bagPurpose", function(on) if on and ns.ItemUsesWarm then ns.ItemUsesWarm() end; if ns.UpdateBagArrows then ns:UpdateBagArrows() end end) end
