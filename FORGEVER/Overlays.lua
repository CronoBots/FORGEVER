local ADDON, ns = ...
-- Partie « Mon personnage » : exécutée au démarrage seulement si le choix d'utilisation la comprend (Modules.lua)
ns.DeferModule("perso", function()

-- Repères visuels dans l'interface du jeu :
--   * flèche verte sur les améliorations dans les sacs ;
--   * niveau d'objet et enchantement manquant sur la fiche du personnage ;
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

local function addArrow(button, size)
  local t = button.WFOArrow
  if not t then
    t = button:CreateTexture(nil, "OVERLAY", nil, 7)
    t:SetSize(size or 16, size or 16)
    t:SetPoint("TOPLEFT", 1, -1)
    setIcon(t, ARROW_ATLAS, ARROW_TEXTURE)
    button.WFOArrow = t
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

function ns:UpdateBagArrows()
  local enabled = self:Opt("bagArrows")
  bagButtons(function(button, bag, slot)
    local show = false
    if enabled and bag >= 0 and bag <= NUM_BAGS and C_Container then
      local info = C_Container.GetContainerItemInfo(bag, slot)
      local link = info and info.hyperlink
      if ns.isStr(link) and ns.GetEquipLoc(link) and self:CanUseBagItem(bag, slot, link) then
        show = self:IsUpgrade(link)
      end
    end
    if show then addArrow(button):Show() elseif button.WFOArrow then button.WFOArrow:Hide() end
  end)
end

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
local QCOLOR = { [0] = "9d9d9d", [1] = "ffffff", [2] = "1eff00", [3] = "0070dd", [4] = "a335ee", [5] = "ff8000" }

local function slotTexts(button, slot)
  if button.WFOIlvl then return button.WFOIlvl, button.WFOEnch, button.WFOLock end
  -- Alt + clic droit : verrouiller / libérer l'emplacement
  button:HookScript("OnClick", function(_, mouse)
    if mouse == "RightButton" and IsAltKeyDown and IsAltKeyDown() then ns:ToggleLock(slot) end
  end)
  local lock = button:CreateTexture(nil, "OVERLAY", nil, 7)
  lock:SetSize(14, 14)
  lock:SetPoint("BOTTOMRIGHT", -1, 1)
  setIcon(lock, "Padlock", "Interface\\Buttons\\LockButton-Locked-Up")
  button.WFOLock = lock
  local il = ns.TrFS(button:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall"))
  il:SetPoint("TOPRIGHT", -1, -2)
  local en = ns.TrFS(button:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall"))
  en:SetPoint("TOPLEFT", 1, -1)
  en:SetText("|cffff4040E|r")
  button.WFOIlvl, button.WFOEnch = il, en
  return il, en, lock
end

function ns:UpdateCharacterSheet()
  if not (CharacterFrame and CharacterFrame:IsShown()) then return end
  local enabled = self:Opt("charSheet")
  local e = self:Equipped()
  -- Emplacements qui ont une amélioration disponible en jeu (pastille verte, comme Upgrado / ForeverGear)
  local upSlots = {}
  local computed = false
  if enabled and ns.ITEMS_DB then
    local ok, best = pcall(self.BestInGame, self, 1)
    computed = ok and type(best) == "table" and #best > 0
    local key = self:GetProfileKey()
    for _, r in ipairs(ok and best or {}) do
      local top = r.list[1]
      if top then
        for _, sl in ipairs(r.group.slots) do
          if #r.group.slots == 1 or not top.s then
            upSlots[sl] = top.pct
          else
            -- Paire (anneaux, bijoux) : l'amélioration ne vaut que pour l'objet qu'elle bat vraiment
            local cur = e.links[sl]
            local okS, cs = pcall(self.ScoreItem, self, cur, { slot = sl, profileKey = key })
            cs = (okS and ns.isNum(cs)) and cs or 0
            if not cur or top.s > cs + 0.05 then upSlots[sl] = cs > 0 and ((top.s - cs) / cs * 100) or 100 end
          end
        end
      end
    end
  end
  local missing = {}
  if enabled then for _, sl in ipairs(self:MissingEnchants()) do missing[sl] = true end end
  for slot, name in pairs(CHAR_SLOTS) do
    local button = _G[name]
    if button then
      local il, en, lock = slotTexts(button, slot)
      if self:IsLocked(slot) then lock:Show() else lock:Hide() end
      if not button.WFOPip then
        local pip = ns.TrFS(button:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall"))
        pip:SetPoint("BOTTOM", 0, 2)
        button.WFOPip = pip
        -- Étoile : meilleur objet disponible en jeu pour cet emplacement
        -- Coin supérieur droit, à cheval sur le bord, au-dessus de tout (cadre dédié)
        local holder = CreateFrame("Frame", nil, button)
        holder:SetAllPoints(); holder:SetFrameLevel((button:GetFrameLevel() or 1) + 5)
        local star = holder:CreateTexture(nil, "OVERLAY", nil, 7)
        star:SetSize(22, 22)
        star:SetPoint("CENTER", button, "TOPRIGHT", -3, -3)
        setIcon(star, "PetJournal-FavoritesIcon", "Interface\\Common\\FavoritesIcon")
        button.WFOStar = star
      end
      local pct = upSlots[slot]
      if pct and not self:IsLocked(slot) then
        button.WFOPip:SetText(string.format("|cff00ff00+%d%%|r", math.floor(math.min(pct, 999) + 0.5)))
        button.WFOPip:Show()
      else
        button.WFOPip:Hide()
      end
      local link = e.links[slot]
      -- Étoile : meilleure pièce du jeu pour ta spé dans l'absolu (rang fixe 1er, comme l'infobulle), ou rien de mieux à obtenir
      local rank1 = false
      if enabled and link then local okR, rr = pcall(self.SlotRank, self, link); rank1 = okR and rr == 1 end
      local bis = computed and enabled and link and (rank1 or (not pct and not self:IsLocked(slot))) and ns.SLOT_NAMES[slot]
      if bis then button.WFOStar:Show() else button.WFOStar:Hide() end
      -- Avec l'étoile, le niveau d'objet passe en bas (le gain n'y est pas : l'objet est déjà le meilleur)
      il:ClearAllPoints()
      if bis then il:SetPoint("BOTTOMRIGHT", -1, 2) else il:SetPoint("TOPRIGHT", -1, -2) end
      if enabled and link then
        local lvl = ns.GetItemLevel(link)
        local q = GetInventoryItemQuality and GetInventoryItemQuality("player", slot)
        il:SetText(lvl and ("|cff" .. (QCOLOR[ns.isNum(q) and q or 1] or "ffffff") .. lvl .. "|r") or "")
        il:Show()
        if missing[slot] then en:Show() else en:Hide() end
      else
        il:Hide(); en:Hide()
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
      local miss = #self:MissingEnchants()
      local bis = 0
      for _, n in pairs(CHAR_SLOTS) do local b = _G[n]; if b and b.WFOStar and b.WFOStar:IsShown() then bis = bis + 1 end end
      self.avgText:SetText(string.format("iLvl moyen %.1f%s%s", self:AverageItemLevel(),
        bis > 0 and string.format("  ·  |cffffd100%d au meilleur|r", bis) or "",
        miss > 0 and string.format("  ·  |cffff4040%d à enchanter (E)|r", miss) or ""))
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

local arrowHook = false
function ns:CheckQuestRewards()
  -- Les boutons de récompense resservent pour la quête suivante : flèche cachée à la fermeture de la fenêtre
  if not arrowHook and QuestFrame and QuestFrame.HookScript then
    arrowHook = true
    QuestFrame:HookScript("OnHide", hideRewardArrows)
  end
  hideRewardArrows()
  if not self:Opt("questReward") or not GetNumQuestChoices then return end
  local n = GetNumQuestChoices() or 0
  if n < 2 then return end
  local bestI, bestGain, bestPct, priceI, bestPrice = nil, 0.05, 0, nil, -1
  for i = 1, n do
    local link = GetQuestItemLink and GetQuestItemLink("choice", i)
    if ns.isStr(link) then
      local diff, pct
      if choiceUsable(i, link) and not self:AllSlotsLocked(ns.GetEquipLoc(link)) then diff, pct = self:UpgradeGain(link) end
      if diff and diff > bestGain then bestI, bestGain, bestPct = i, diff, pct end
      local GetInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo
      local ok, _, _, _, _, _, _, _, _, _, _, price = pcall(GetInfo, link)
      if ok and ns.isNum(price) and price > bestPrice then priceI, bestPrice = i, price end
    end
  end
  local pick = bestI or priceI
  if not pick then return end
  local b = rewardButton(pick)
  if b then addArrow(b, 20):Show() end
  local link = GetQuestItemLink("choice", pick)
  if bestI then
    ns.Print(string.format("Récompense conseillée : %s  |cff00ff00+%.1f (+%.0f %%)|r", link, bestGain, bestPct))
  else
    ns.Print("Aucune récompense n'améliore ton équipement. La plus chère à revendre : " .. link)
  end
end

---------------------------------------------------------------------------
-- Butin : alerte et équipement automatique
---------------------------------------------------------------------------
local known -- liens déjà vus dans les sacs

-- Relevé brut des objets équipables des sacs (utilisables ou non) : lien -> nombre, et un emplacement
-- (un objet encore trop haut niveau compte aussi : il ne devient pas « ramassé » au passage de niveau)
local function bagLinks()
  local count, where = {}, {}
  if not C_Container then return count, where end
  for bag = 0, NUM_BAGS do
    for s = 1, C_Container.GetContainerNumSlots(bag) or 0 do
      local info = C_Container.GetContainerItemInfo(bag, s)
      local link = info and info.hyperlink
      if ns.isStr(link) and ns.GetEquipLoc(link) then
        count[link] = (count[link] or 0) + 1
        where[link] = where[link] or { bag, s }
      end
    end
  end
  return count, where
end

function ns:CheckNewLoot()
  local now, where = bagLinks()
  if known then
    local alerts, ups = 0, 0
    for link, count in pairs(now) do
      if count > (known[link] or 0) then
        local id = ns.GetItemID(link)
        if id and self.Wishlist and self:Wishlist()[id] then
          ns.Print("|cffffd100Liste de souhaits|r : tu as obtenu " .. link .. " !")
          if PlaySound then pcall(PlaySound, (SOUNDKIT and SOUNDKIT.UI_EPICLOOT_TOAST) or 8959) end
        end
        local up, diff = false, nil
        if self:CanUseBagItem(where[link][1], where[link][2], link) then up, diff = self:IsUpgrade(link) end
        if up then
          ups = ups + 1 -- compté même sans alerte : l'équipement automatique n'en dépend pas
          if self:Opt("lootAlert") and alerts < 3 then
            alerts = alerts + 1
            local _, pct = self:UpgradeGain(link)
            ns.Print(string.format("|cff00ff00Amélioration ramassée|r : %s  +%.1f (+%.0f %%)", link, diff, pct or 0))
            if self:Opt("lootSound") and PlaySound then
              pcall(PlaySound, (SOUNDKIT and SOUNDKIT.UI_EPICLOOT_TOAST) or 8959)
            end
          end
        end
      end
    end
    if ups > 0 and self:Opt("autoEquip") and not InCombatLockdown() then
      C_Timer.After(0.5, function() ns:EquipBest(true) end)
    end
  end
  known = now
end
end)
