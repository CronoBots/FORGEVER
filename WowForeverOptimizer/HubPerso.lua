-- Forever Optimizer — Mon personnage : équipement, objets, donjons, métiers, JcJ…
-- Pages de la fenêtre principale ; elles utilisent les outils de la fenêtre (Hub.lua) par son environnement
-- partagé.
local _, ns = ...
-- Partie « Mon personnage » : exécutée au démarrage seulement si le choix d'utilisation la comprend (Modules.lua)
ns.DeferModule("perso", function()
if not ns.HubEnv then return end
if setfenv then setfenv(1, ns.HubEnv) end

PAGE_FUNCS.home = function()
  local p = ns:Progress()
  local profile = ns:GetProfile()
  local s, a = skin(), accent()
  hub.pageTitle:SetText("Tableau de bord")
  -- Spé en clair, avec d'où elle vient (talents, arme ou choix) ; « Changer de spé » ouvre le même menu que l'en-tête
  local st = ns:SpecState()
  local how = st.auto and (st.byWeapon and "détectée d'après tes talents et ton arme"
    or (st.split and ("détectée d'après tes talents (" .. st.split .. ")") or "détectée automatiquement")) or "choisie par toi"
  hub.pageSub:SetText("Spé : " .. st.short .. ", " .. how .. " · niveau " .. (UnitLevel("player") or "?") .. " · " .. (ns.ITEMS_COUNT or 0) .. " objets du jeu analysés")
  clearToolbar()
  toolButton(1, "Équiper le meilleur", 170, function() ns:EquipBest() end)
  toolButton(2, "Enregistrer l'ensemble", 130, function() ns:SaveEquipmentSet() end)
  local specB
  specB = toolButton(3, "Changer de spé", 120, function() ns:OpenSpecMenu(specB) end)
  local bags = ns:ComputeBestSet()
  local tiles = {
    { string.format("%.0f %%", p.pct), "Vers le meilleur possible", "Interface\\Icons\\Spell_ChargePositive", p.pct },
    { string.format("%.1f", p.ilvl), "Niveau d'objet moyen", "Interface\\Icons\\INV_Chest_Plate06" },
    { tostring(#bags.changes), "Améliorations en sac", "Interface\\Icons\\INV_Misc_Bag_08" },
    { tostring(#ns:MissingEnchants()), "À enchanter / renforcer", "Interface\\Icons\\INV_Enchant_EssenceMagicLarge" },
  }
  showTiles(tiles)
  placeList(LIST_TOP - 88)
  local list = {}
  local function head(label, n) list[#list + 1] = { header = label, count = n } end
  -- Rappels : sacs presque pleins, équipement abîmé
  local todo = {}
  local free = 0
  if C_Container and C_Container.GetContainerNumFreeSlots then
    for bag = 0, (NUM_BAG_SLOTS or 4) do local ok, n = pcall(C_Container.GetContainerNumFreeSlots, bag); if ok and ns.isNum(n) then free = free + n end end
  end
  local worst = 1
  if GetInventoryItemDurability then
    for slot = 1, 18 do
      local ok, cur, max = pcall(GetInventoryItemDurability, slot)
      if ok and ns.isNum(cur) and ns.isNum(max) and max > 0 then worst = math.min(worst, cur / max) end
    end
  end
  if C_Container and free <= 4 then
    todo[#todo + 1] = { title = "Sacs presque pleins (" .. free .. " place(s) libre(s))", quality = 1, icon = "Interface\\Icons\\INV_Misc_Bag_08",
      sub = "Passe chez un marchand. Objets inutiles à vendre : voir le rapport détaillé.", rightColor = { 1, 0.5, 0.2 }, right = "!" }
  end
  if worst < 0.25 then
    todo[#todo + 1] = { title = string.format("Équipement abîmé (%.0f %%)", worst * 100), quality = 1, icon = "Interface\\Icons\\Trade_BlackSmithing",
      sub = "Répare avant ton prochain donjon.", right = "!", rightColor = { 1, 0.3, 0.3 } }
  end
  if #todo > 0 then
    head("À faire maintenant", #todo)
    for _, x in ipairs(todo) do list[#list + 1] = x end
  end
  -- Pendant que tu es ici : améliorations qui s'obtiennent dans la zone actuelle
  local okz, here, zone = pcall(ns.ZoneUpgrades, ns, 3)
  if okz and type(here) == "table" and #here > 0 then
    head("Pendant que tu es ici · " .. (zone or ""), #here)
    for _, x in ipairs(here) do
      local r, rc, r2 = gainRight(x)
      list[#list + 1] = { id = x.d.id, sub = ns:SourceText(x.d), right = r, rightColor = rc, right2 = r2, pct = x.pct }
    end
  end
  if #bags.changes > 0 then
    head("Dans tes sacs", #bags.changes)
    for _, c in ipairs(bags.changes) do
      list[#list + 1] = { link = c.link, id = ns.GetItemID(c.link), sub = "Remplace " .. (ns.SLOT_NAMES[c.target] or ""),
        right = string.format("+%.1f", c.newScore - c.oldScore), rightColor = { 0.12, 1, 0.2 }, right2 = c.bound and "à équiper" or "lié quand équipé" }
    end
  end
  local ups = ns:AllUpgrades()
  if #ups > 0 then
    head("Meilleures améliorations à aller chercher", #ups)
    for i, x in ipairs(ups) do
      if i > 12 then break end
      local r, rc, r2 = gainRight(x)
      list[#list + 1] = { id = x.d.id, sub = ns:SourceText(x.d), right = r, rightColor = rc, right2 = r2, pct = x.pct }
    end
  end
  showRows(list, "Tu portes déjà le meilleur équipement disponible en jeu. Bravo !")
end

-- Sans pièce choisie : résumé de l'équipement (enchantements qui manquent, plus grosses améliorations) au lieu
-- d'un panneau vide
local function gearSummary()
  local okP, p = pcall(ns.Progress, ns)
  local okA, adv = pcall(ns.EnchantAdvice, ns)
  local miss, better = {}, {}
  for _, x in ipairs(okA and adv or {}) do
    if x.status == "missing" then miss[#miss + 1] = slotLabel(x.slot)
    elseif x.status == "better" then better[#better + 1] = slotLabel(x.slot) end
  end
  local ench = #miss > 0 and table.concat(miss, " · ") or "|cff4dff66✓ Rien ne manque|r"
  if #better > 0 then ench = ench .. "\n|cff9a9a9aMieux possible : " .. table.concat(better, " · ") .. "|r" end
  -- Une ligne par objet (les deux doigts ou bijoux visés par le même objet : une seule fois)
  local ups, seen = {}, {}
  for slot, up in pairs(bestBySlot()) do
    if ns.SLOT_NAMES[slot] and not ns:IsLocked(slot) and up.d and not seen[up.d.id] then
      seen[up.d.id] = true
      ups[#ups + 1] = { slot = slot, up = up }
    end
  end
  table.sort(ups, function(x, y) if x.up.pct ~= y.up.pct then return x.up.pct > y.up.pct end return x.slot < y.slot end)
  local t = {}
  for i = 1, math.min(4, #ups) do
    local x = ups[i]
    local nm, q = itemName(x.up.d.id)
    local qc = QCOLOR[q or 1] or QCOLOR[1]
    t[#t + 1] = string.format("|cff4dff66+%.0f %%|r  %s : |cff%02x%02x%02x%s|r", x.up.pct, slotLabel(x.slot),
      math.floor(qc[1] * 255), math.floor(qc[2] * 255), math.floor(qc[3] * 255), nm or ("objet " .. x.up.d.id))
  end
  local info = {
    name = "Ton équipement", nameColor = accent(), icon = "Interface\\Icons\\INV_Chest_Plate06", q = 1,
    kind = "Clic sur une pièce autour de ton personnage : son détail.",
    tags = okP and p and { { string.format("%.0f %% du meilleur possible", p.pct or 0), accent() } } or nil,
    lines = {
      { "À enchanter", ench, block = true },
      { "Plus grosses améliorations", #t > 0 and table.concat(t, "\n") or "|cff4dff66✓ Tu portes déjà le meilleur disponible.|r", block = true },
    },
    primary = { "Voir les BiS", function() hub.filterSlot = false; ns:ShowHub("upgrades") end },
    secondary = { "Équiper le meilleur", function() ns:EquipBest() end },
  }
  setDetail(info)
end
ns._GearSummary = gearSummary

-- Équipement : personnage en 3D et emplacements, détail de l'emplacement choisi à droite
PAGE_FUNCS.gear = function()
  hub.pageTitle:SetText("Équipement")
  hub.pageSub:SetText("Clic sur une pièce : son détail à droite. Personnage : glisser pour tourner, molette pour zoomer.")
  clearToolbar()
  -- (Équiper le meilleur : Tableau de bord ; ensembles : gestionnaire d'équipement du jeu)
  hub.scroll:Hide()
  for _, r in ipairs(hub.rows) do r:Hide() end
  if hub.armory.layout then hub.armory.layout() end
  hub.armory:Show()
  updateArmory()
  local slot = type(hub.selKey) == "string" and tonumber(hub.selKey:match("^slot:(%d+)$"))
  if slot then slotDetail(slot) else gearSummary() end
end

-- Menu déroulant : refermé par un clic ailleurs (un écran invisible juste dessous prend ce clic) et par Échap.
-- Sans cela, un menu ouvert sans choisir restait affiché, même la fenêtre fermée.
local function closeOnClickAway(menu, name)
  local catcher = CreateFrame("Button", nil, UIParent)
  catcher:SetAllPoints(UIParent); catcher:SetFrameStrata("FULLSCREEN"); catcher:Hide()
  if catcher.RegisterForClicks then catcher:RegisterForClicks("AnyUp") end
  catcher:SetScript("OnClick", function() menu:Hide(); catcher:Hide() end)
  menu:HookScript("OnShow", function() catcher:Show() end)
  menu:HookScript("OnHide", function() catcher:Hide() end)
  menu.catcher = catcher
  if name and UISpecialFrames then _G[name] = menu; tinsert(UISpecialFrames, name) end
end

-- Petite liste déroulante générique : entries = { { valeur, libellé }, … }
local choiceMenu
local function openChoiceMenu(anchor, entries, onPick)
  if not choiceMenu then
    choiceMenu = CreateFrame("Frame", nil, UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
    choiceMenu:SetFrameStrata("FULLSCREEN_DIALOG")
    pcall(choiceMenu.SetBackdrop, choiceMenu, { bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\Buttons\\WHITE8x8", edgeSize = 1 })
    pcall(choiceMenu.SetBackdropColor, choiceMenu, 0.09, 0.1, 0.11, 0.98)
    pcall(choiceMenu.SetBackdropBorderColor, choiceMenu, 0.25, 0.27, 0.3, 1)
    choiceMenu:EnableMouse(true)
    choiceMenu.items = {}
    closeOnClickAway(choiceMenu, "WFOChoiceMenu")
  end
  if choiceMenu:IsShown() and choiceMenu.anchor == anchor then choiceMenu:Hide() return end
  for _, b in ipairs(choiceMenu.items) do b:Hide() end
  -- Largeur : celle du plus long choix (« Survie (alternance mêlée / distance) » débordait du menu)
  local w = 180
  for i, e in ipairs(entries) do
    local b = choiceMenu.items[i]
    if not b then
      b = CreateFrame("Button", nil, choiceMenu)
      b:SetSize(180, 20)
      b.hl = b:CreateTexture(nil, "HIGHLIGHT"); b.hl:SetAllPoints(); pcall(b.hl.SetColorTexture, b.hl, 1, 1, 1, 0.08)
      b.t = text(b, "GameFontHighlight", 13); b.t:SetPoint("LEFT", 8, 0)
      choiceMenu.items[i] = b
    end
    b:SetPoint("TOPLEFT", 4, -4 - (i - 1) * 20)
    b.t:SetText(e[2])
    local tw = b.t:GetStringWidth()
    if ns.isNum(tw) and tw + 20 > w then w = math.ceil(tw + 20) end
    b:SetScript("OnClick", function() choiceMenu:Hide(); onPick(e[1]) end)
    b:Show()
  end
  for i = 1, #entries do choiceMenu.items[i]:SetWidth(w) end
  choiceMenu:SetSize(w + 8, 8 + #entries * 20)
  choiceMenu.anchor = anchor
  choiceMenu:ClearAllPoints(); choiceMenu:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -2)
  choiceMenu:Show()
end
ns._CloseChoiceMenu = function() if choiceMenu then choiceMenu:Hide() end end
ns._OpenChoiceMenu = openChoiceMenu -- (tri des membres de la guilde)

-- Choix de l'emplacement (page Améliorations) : petite liste déroulante sous le bouton
local GROUP_LABEL = { head = "Tête", neck = "Cou", shoulder = "Épaules", back = "Dos", chest = "Torse", wrist = "Poignets",
  hands = "Mains", waist = "Taille", legs = "Jambes", feet = "Pieds", finger = "Anneaux", trinket = "Bijoux",
  mh = "Main droite", oh = "Main gauche", ranged = "Distance / relique" }
local function openSlotMenu(anchor)
  if not slotMenu then
    slotMenu = CreateFrame("Frame", nil, UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
    slotMenu:SetFrameStrata("FULLSCREEN_DIALOG")
    pcall(slotMenu.SetBackdrop, slotMenu, { bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background-Dark",
      edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Gold-Border", tile = true, tileSize = 16, edgeSize = 16,
      insets = { left = 4, right = 4, top = 4, bottom = 4 } })
    slotMenu:EnableMouse(true)
    slotMenu.items = {}
    local entries = { { nil, "Tous" } }
    for _, g in ipairs(ns.ITEM_GROUPS) do entries[#entries + 1] = { g.slots[1], GROUP_LABEL[g.key] or g.key } end
    for i, e in ipairs(entries) do
      local b = CreateFrame("Button", nil, slotMenu)
      b:SetSize(170, 20)
      b:SetPoint("TOPLEFT", 8, -8 - (i - 1) * 20)
      b.hl = b:CreateTexture(nil, "HIGHLIGHT"); b.hl:SetAllPoints()
      pcall(b.hl.SetColorTexture, b.hl, 1, 0.82, 0, 0.18)
      b.t = text(b, "GameFontHighlight", 13); b.t:SetPoint("LEFT", 6, 0); b.t:SetText(e[2])
      b:SetScript("OnClick", function()
        hub.filterSlot = e[1]; slotMenu:Hide(); resetScroll(); ns:ShowHub("upgrades")
      end)
      slotMenu.items[i] = b
    end
    slotMenu:SetSize(186, 16 + #entries * 20)
    closeOnClickAway(slotMenu, "WFOSlotMenu")
  end
  if slotMenu:IsShown() then slotMenu:Hide() return end
  slotMenu:ClearAllPoints()
  slotMenu:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -2)
  slotMenu:Show()
end

-- Améliorations : les BiS par emplacement. Pour une spé, les 5 meilleurs objets de chaque emplacement (BiS 1 à 5,
-- même rang que l'infobulle), et ta pièce portée juste dessous si elle n'en fait pas partie, avec son rang.
local BIS_N = 5
local function bisPage()
  local keys = ns:ClassProfileKeys()
  local key = hub.topSpec
  local valid = false
  for _, k in ipairs(keys) do if k == key then valid = true end end
  if not valid then key = ns:GetProfileKey(); hub.topSpec = nil end
  local prof = ns.PROFILES[key] or {}
  local specName = ns.isStr(prof.name) and (prof.name:match("–%s*(.+)$") or prof.name) or ""
  hub.pageTitle:SetText("BiS par emplacement")
  hub.pageSub:SetText("Les 5 meilleurs objets de chaque emplacement pour " .. specName ..
    " (même rang que l'infobulle) ; ta pièce portée dessous si elle n'en fait pas partie.")
  clearToolbar()
  local entries = {}
  for _, k in ipairs(keys) do
    local pr = ns.PROFILES[k]
    entries[#entries + 1] = { k, ((pr.name:match("–%s*(.+)$")) or pr.name) .. (k == ns:GetProfileKey() and " (ta spé)" or "") }
  end
  toolButton(1, "Spé : " .. specName, math.max(150, #specName * 7 + 50), function(self)
    openChoiceMenu(self, entries, function(v) hub.topSpec = v; resetScroll(); ns:ShowHub("upgrades") end)
  end)
  -- Emplacement : tous, ou un seul (liste déroulante, ou « Voir les BiS » d'une pièce de la page Équipement)
  local want, slotLabel = nil, "tous"
  if hub.filterSlot then
    for _, g in ipairs(ns.ITEM_GROUPS) do
      for _, sl in ipairs(g.slots) do
        if sl == hub.filterSlot then
          want, slotLabel = { [g.key] = true }, GROUP_LABEL[g.key] or g.key
          if g.key == "mh" then want["2h"] = true end -- main droite : armes à une et à deux mains
        end
      end
    end
  end
  toolButton(2, "Emplacement : " .. slotLabel, 150, function(self) openSlotMenu(self) end)
  -- Pièces portées, rangées par groupe de classement (anneaux et bijoux : deux)
  local worn, wornBy = {}, {}
  for _, l in pairs(ns:Equipped().links or {}) do
    local id = ns.GetItemID(l)
    if id then
      worn[id] = true
      local okG, gk = pcall(ns.RankGroupKey, ns, l)
      if okG and gk then wornBy[gk] = wornBy[gk] or {}; table.insert(wornBy[gk], l) end
    end
  end
  local wish = ns.Wishlist and ns:Wishlist() or {}
  local list = {}
  local ok, top = pcall(ns.SlotTop, ns, BIS_N, key)
  if not ok or type(top) ~= "table" then top = {} end
  local function rankText(r, pair) return "BiS " .. r .. (pair and " (paire)" or "") end
  local function rankColor(r) return r == 1 and { 1, 0.5, 0 } or (r <= 3 and { 0.64, 0.21, 0.93 } or (r <= BIS_N and { 0, 0.44, 0.87 } or { 0.62, 0.62, 0.62 })) end
  for _, g in ipairs(top) do
    if not want or want[g.key] then
      list[#list + 1] = { header = g.label }
      local shown = {}
      for _, x in ipairs(g.items) do
        shown[x.id] = true
        local d = ns.DBItem(x.id)
        local tags = {}
        if worn[x.id] then tags[#tags + 1] = "|cff40ff40porté|r" end
        if x.bis then tags[#tags + 1] = "|cffffd100" .. (ns:BisReason(x.id, key) or "BiS") .. "|r" end
        if wish[x.id] then tags[#tags + 1] = "dans ta liste" end
        list[#list + 1] = { id = x.id,
          sub = (d and ns:SourceText(d) or "") .. (#tags > 0 and ("  ·  " .. table.concat(tags, " · ")) or ""),
          right = rankText(x.rank, x.pair), rightColor = rankColor(x.rank), right2 = string.format("score %.1f", x.score) }
      end
      -- Ta pièce portée hors des 5 BiS : juste dessous, avec son rang et l'écart au BiS 1
      for _, l in ipairs(wornBy[g.key] or {}) do
        local id = ns.GetItemID(l)
        if id and not shown[id] then
          local okR, r, _, _, _, pair = pcall(ns.SlotRank, ns, l, key)
          local sc = ns:RankScore(l, key)
          local best = g.items[1] and g.items[1].score
          list[#list + 1] = { link = l, id = id,
            sub = "|cff40ff40ta pièce portée|r" .. ((sc and best and best > 0) and string.format("  ·  %.0f %% du BiS 1", sc / best * 100) or ""),
            right = (okR and r) and rankText(r, pair) or "?", rightColor = (okR and r) and rankColor(r) or nil,
            right2 = sc and string.format("score %.1f", sc) or "" }
        end
      end
    end
  end
  showRows(list, "Aucun objet classé pour cette spé.")
end
PAGE_FUNCS.upgrades = bisPage
-- Ancien nom de page (commande, liens) : les BiS par emplacement d'Améliorations
PAGE_FUNCS.top = function() hub.page = "upgrades"; return bisPage() end

-- Budgets proposés (en pièces d'or) ; 0 = sans limite
local AH_BUDGETS = { 0, 10, 25, 50, 100, 250, 500, 1000 }
PAGE_FUNCS.ah = function()
  local ups, t = ns:AHUpgrades()
  local budget = (ns.db.ahBudget or 0) * 10000
  local byValue = ns.db.ahSort == "value"
  hub.pageTitle:SetText("Hôtel des ventes")
  local scanTxt = ns:IsScanning() and (ns.ahStatus or "Scan en cours…")
    or ((t and t > 0) and ("Dernier scan : " .. date("%d/%m à %H:%M", t)) or "Pas encore de scan")
  -- Prix lus par la guilde (GuildAH.lua)
  local gcount, gtime, gwho = 0, 0, nil
  if ns.AHGuildInfo then gcount, gtime, gwho = ns:AHGuildInfo() end
  if gcount > 0 and not ns:IsScanning() then
    scanTxt = scanTxt .. string.format(" · Guilde : %d prix, dernier lu par %s le %s", gcount, ns.ShortName(gwho or "?"), date("%d/%m à %H:%M", gtime))
  end
  hub.pageSub:SetText(scanTxt .. (ns:IsAHOpen() and (ns:IsScanning() and "" or " · HV ouvert : clique sur « Scanner » pour actualiser.")
    or " · Ouvre l'hôtel des ventes pour actualiser les prix."))
  clearToolbar()
  -- Deux vues : ce qu'il faut acheter (améliorations) / ce qu'il faut vendre (tes sacs, revente)
  toolButton(1, "Acheter : améliorations", 150, function() hub.ahVendor = false; resetScroll(); ns:ShowHub("ah") end, not hub.ahVendor)
  toolButton(2, "Vendre : mes objets", 130, function() hub.ahVendor = true; resetScroll(); ns:ShowHub("ah") end, hub.ahVendor and true or false)
  local b = toolButton(3, ns:IsScanning() and "Scan en cours…" or "Scanner", 90, function() ns:ScanAH() end)
  b:SetUsable(ns:IsAHOpen() and not ns:IsScanning())
  if not hub.ahVendor then
    toolButton(4, "Budget : " .. ((ns.db.ahBudget or 0) > 0 and ns.MoneyText(budget) or "illimité"), 140, function()
      local cur, nxt = ns.db.ahBudget or 0, 1
      for i, v in ipairs(AH_BUDGETS) do if v == cur then nxt = i % #AH_BUDGETS + 1 end end
      ns.db.ahBudget = AH_BUDGETS[nxt]; resetScroll(); ns:ShowHub("ah")
    end)
    toolButton(5, byValue and "Tri : rapport gain / prix" or "Tri : plus gros gain", 150, function()
      ns.db.ahSort = byValue and "gain" or "value"; resetScroll(); ns:ShowHub("ah")
    end)
    toolButton(6, "Bonnes affaires", 110, function() ns.db.ahDeals = not ns.db.ahDeals; resetScroll(); ns:ShowHub("ah") end, ns.db.ahDeals)
    -- Filtres : emplacement et type
    local SLOT_CHOICES = { { false, "Tous les emplacements" }, { "INVTYPE_HEAD", "Tête" }, { "INVTYPE_NECK", "Cou" }, { "INVTYPE_SHOULDER", "Épaules" },
      { "INVTYPE_CLOAK", "Dos" }, { "INVTYPE_CHEST", "Torse" }, { "INVTYPE_WRIST", "Poignets" }, { "INVTYPE_HAND", "Mains" },
      { "INVTYPE_WAIST", "Taille" }, { "INVTYPE_LEGS", "Jambes" }, { "INVTYPE_FEET", "Pieds" }, { "INVTYPE_FINGER", "Anneaux" },
      { "INVTYPE_TRINKET", "Bijoux" }, { "weapon", "Armes" }, { "ranged", "Distance" } }
    local TYPE_CHOICES = { { false, "Tous les types" }, { "a1", "Tissu" }, { "a2", "Cuir" }, { "a3", "Mailles" }, { "a4", "Plaques" },
      { "w", "Armes" }, { "j", "Bijoux, anneaux, cous, dos" } }
    local function lbl(t, v) for _, c in ipairs(t) do if c[1] == v then return c[2] end end return t[1][2] end
    toolButton(7, "Emplacement : " .. lbl(SLOT_CHOICES, hub.ahSlot or false):lower(), 150, function(self)
      openChoiceMenu(self, SLOT_CHOICES, function(v) hub.ahSlot = v; resetScroll(); ns:ShowHub("ah") end)
    end, hub.ahSlot and true or false)
    toolButton(8, "Type : " .. lbl(TYPE_CHOICES, hub.ahType or false):lower(), 120, function(self)
      openChoiceMenu(self, TYPE_CHOICES, function(v) hub.ahType = v; resetScroll(); ns:ShowHub("ah") end)
    end, hub.ahType and true or false)
  end
  local M = ns.MoneyText
  local resale, cheaper, bags = ns:PriceCompareList()
  -- Chiffres clés
  local sellGain, sellN = 0, 0
  for _, c in ipairs(bags) do if c.better then sellGain = sellGain + c.better * c.count; sellN = sellN + 1 end end
  local bestUp, deals = 0, 0
  for _, x in ipairs(ups) do if (x.pct or 0) > bestUp then bestUp = x.pct end; if x.deal then deals = deals + 1 end end
  showTiles({
    { tostring(#ups), "Améliorations en vente", "Interface\\Icons\\Spell_ChargePositive" },
    { bestUp > 0 and string.format("+%.0f %%", bestUp) or "—", "Meilleur gain en vente", "Interface\\Icons\\INV_Misc_Trophy_03" },
    { sellN > 0 and M(math.floor(sellGain + 0.5)) or "—", sellN .. " objet" .. (sellN > 1 and "s" or "") .. " à vendre à l'HV", "Interface\\Icons\\INV_Misc_Coin_02" },
    { tostring(deals), "Bonnes affaires", "Interface\\Icons\\INV_Misc_Coin_01" },
  })
  placeList(LIST_TOP - 88)
  if hub.ahVendor then
    -- Où vendre ce que tu as dans tes sacs, puis les occasions marchand ↔ HV
    local function vrow(c, right, right2, color)
      local adv = table.concat(c.advice or {}, " ")
      return { id = c.id, sub = (c.count and (c.count .. " dans tes sacs · ") or "") .. "HV " .. M(math.floor(c.ah + 0.5)) .. " l'unité"
          .. (c.sell and (" · le marchand t'en donne " .. M(c.sell)) or "") .. (c.buy and (" · prix marchand " .. M(c.buy)) or ""),
        right = right, right2 = right2, rightColor = color, tipLines = adv ~= "" and { adv } or nil }
    end
    local vl, atAH, atVendor = {}, {}, {}
    for _, c in ipairs(bags) do if c.better then atAH[#atAH + 1] = c else atVendor[#atVendor + 1] = c end end
    if #atAH > 0 then
      vl[#vl + 1] = { header = string.format("À vendre à l'HV · %s de plus qu'au marchand", M(math.floor(sellGain + 0.5))), count = #atAH }
      for i, c in ipairs(atAH) do if i <= 60 then vl[#vl + 1] = vrow(c, "+" .. M(math.floor(c.better * c.count + 0.5)), "de plus à l'HV", { 0.3, 1, 0.4 }) end end
    end
    if #atVendor > 0 then
      vl[#vl + 1] = { header = "À vendre au marchand (l'HV ne rapporte pas plus)", count = #atVendor }
      for i, c in ipairs(atVendor) do if i <= 60 then vl[#vl + 1] = vrow(c, M(c.sell * c.count), "au marchand", { 1, 0.82, 0 }) end end
    end
    if #resale > 0 then
      vl[#vl + 1] = { header = "Revente : acheter au marchand, revendre à l'HV", count = #resale }
      for i, c in ipairs(resale) do if i <= 60 then vl[#vl + 1] = vrow(c, "+" .. M(math.floor(c.resale + 0.5)), "par unité", { 0.3, 1, 0.4 }) end end
    end
    if #cheaper > 0 then
      vl[#vl + 1] = { header = "Moins cher à l'HV que chez le marchand", count = #cheaper }
      for i, c in ipairs(cheaper) do if i <= 60 then vl[#vl + 1] = vrow(c, "−" .. M(math.floor(c.save + 0.5)), "par unité", { 0.3, 1, 0.4 }) end end
    end
    hub.pageSub:SetText(scanTxt .. " · Prix de l'HV par unité ; gains calculés après la commission de 5 %.")
    showRows(vl, "Pas encore de prix à comparer : scanne l'HV, et passe chez des marchands (leurs prix sont notés).")
    return
  end
  local function row(x, prefix)
    local wish = ns:Wishlist()[x.id]
    local perGold = x.price and x.price > 0 and (x.gain / (x.price / 10000)) or nil
    return { id = x.id, link = x.link, sub = (prefix or "") .. (wish and "|cffffd100Liste de souhaits|r · " or "")
        .. (x.deal and string.format("|cff00ff00Bonne affaire −%.0f %%|r · ", x.deal) or "") .. ns.MoneyText(x.price)
        .. (x.avg and (" (moy. " .. ns.MoneyText(x.avg) .. ")") or "")
        .. ((x.count or 1) > 1 and (" · " .. x.count .. " en vente") or "")
        .. (x.guild and (" · prix lu par " .. ns.ShortName(x.guild)) or "") .. " · vs " .. (x.where or ""),
      right = string.format("+%.1f", x.gain), rightColor = { 0.12, 1, 0.2 },
      right2 = string.format("+%.0f %%", x.pct) .. (perGold and string.format(" · %.1f/po", perGold) or ""), pct = x.pct }
  end
  local list = {}
  -- Meilleur achat pour le budget (un objet par emplacement)
  if budget > 0 and #ups > 0 then
    local plan, used, gain = ns:AHBudgetPlan(budget)
    if #plan > 0 then
      list[#list + 1] = { header = string.format("Meilleur achat pour %s : +%.1f pour %s", ns.MoneyText(budget), gain, ns.MoneyText(used)), count = #plan }
      for _, x in ipairs(plan) do list[#list + 1] = row(x) end
    end
  end
  -- Toutes les offres dans le budget (prix unitaire)
  local all = {}
  local WEAPON_LOCS = { INVTYPE_WEAPON = true, INVTYPE_WEAPONMAINHAND = true, INVTYPE_WEAPONOFFHAND = true, INVTYPE_2HWEAPON = true,
    INVTYPE_SHIELD = true, INVTYPE_HOLDABLE = true }
  local RANGED_LOCS = { INVTYPE_RANGED = true, INVTYPE_RANGEDRIGHT = true, INVTYPE_THROWN = true, INVTYPE_RELIC = true }
  local JEWEL_LOCS = { INVTYPE_NECK = true, INVTYPE_FINGER = true, INVTYPE_TRINKET = true, INVTYPE_CLOAK = true }
  local function passFilters(x)
    local d = ns.DBItem(x.id)
    local loc = d and d.loc or (x.link and ns.GetEquipLoc(x.link)) or ""
    if loc == "INVTYPE_ROBE" then loc = "INVTYPE_CHEST" end
    local sl = hub.ahSlot
    if sl == "weapon" then if not WEAPON_LOCS[loc] then return false end
    elseif sl == "ranged" then if not RANGED_LOCS[loc] then return false end
    elseif sl and loc ~= sl then return false end
    local ty = hub.ahType
    if ty == "w" then return WEAPON_LOCS[loc] or RANGED_LOCS[loc] or false end
    if ty == "j" then return JEWEL_LOCS[loc] or false end
    if ty and ty:sub(1, 1) == "a" then
      return d and d.cls == 4 and d.sub == tonumber(ty:sub(2)) and not JEWEL_LOCS[loc] or false
    end
    return true
  end
  for _, x in ipairs(ups) do
    if (budget == 0 or (x.price and x.price <= budget)) and (not ns.db.ahDeals or x.deal) and passFilters(x) then all[#all + 1] = x end
  end
  if byValue then
    table.sort(all, function(a, c) return a.gain / math.max(1, a.price or 1) > c.gain / math.max(1, c.price or 1) end)
  end
  list[#list + 1] = { header = budget > 0 and ("Toutes les améliorations à " .. ns.MoneyText(budget) .. " ou moins") or "Toutes les améliorations en vente", count = #all }
  for i, x in ipairs(all) do
    if i > 200 then break end
    list[#list + 1] = row(x)
  end
  showRows(list, (t and t > 0) and "Aucune amélioration en vente au dernier scan." or "Pas encore de scan. Ouvre l'hôtel des ventes puis clique sur « Scanner ».")
end

PAGE_FUNCS.wish = function()
  hub.pageTitle:SetText("Liste de souhaits")
  hub.pageSub:SetText("Clic droit sur un objet pour l'ajouter ou le retirer. Alerte quand tu le ramasses ; prix de l'HV après un scan.")
  clearToolbar()
  local list = {}
  for id in pairs(ns:Wishlist()) do
    local d = ns.DBItem(id)
    local diff, pct = ns:UpgradeGain("wfo:" .. id)
    local price = ns:AHPrice(id)
    list[#list + 1] = { id = id, sub = (d and ns:SourceText(d) or "") .. (price and (" · HV " .. ns.MoneyText(price)) or ""),
      right = diff and string.format("%+.1f", diff) or "", rightColor = diff and diff > 0 and { 0.12, 1, 0.2 } or { 1, 0.3, 0.3 },
      right2 = pct and string.format("%+.0f %%", pct) or "", pct = pct, _g = diff or -1e9 }
  end
  table.sort(list, function(a, b) return a._g > b._g end)
  showRows(list, "Ta liste est vide. Clic droit sur un objet (Améliorations, Recherche, Donjons) pour l'ajouter.")
end

PAGE_FUNCS.progress = function()
  hub.pageTitle:SetText("Progression")
  hub.pageSub:SetText("Où tu en es par rapport au meilleur équipement possible pour ta spé, ce qui te fera le plus progresser, et ton évolution jour après jour.")
  clearToolbar()
  local p = ns:Progress()
  local missing = #(ns:MissingEnchants() or {})
  showTiles({
    { string.format("%.0f %%", p.pct), "Du meilleur possible", "Interface\\Icons\\Spell_ChargePositive", p.pct },
    { string.format("%.0f", p.score), "Score · max " .. string.format("%.0f", p.best), "Interface\\Icons\\INV_Misc_Trophy_03", p.best > 0 and p.score / p.best * 100 or 0 },
    { p.slotsBest .. " / " .. p.slotsTotal, "Pièces au meilleur", "Interface\\Icons\\INV_Chest_Plate06", p.slotsTotal > 0 and p.slotsBest / p.slotsTotal * 100 or 0 },
    { string.format("%.1f", p.ilvl), "iLvl moyen", "Interface\\Icons\\INV_Misc_Gem_Pearl_04" },
  })
  placeList(LIST_TOP - 88)
  local list = {}
  -- À faire tout de suite : ce qui manque sur ce que tu portes
  if missing > 0 then
    list[#list + 1] = { header = "À faire tout de suite" }
    list[#list + 1] = { title = missing .. " pièce" .. (missing > 1 and "s" or "") .. " sans enchantement, renfort ou lunette", quality = 1,
      icon = "Interface\\Icons\\Trade_Engraving", titleColor = { 1, 0.6, 0.3 },
      sub = "Le gain le plus facile : rien à aller chercher en donjon. Clic : voir quoi appliquer sur chaque pièce.",
      right = "Équipement", onClick = function() ns:ShowHub("gear") end }
  end
  -- Prochains objectifs : les plus gros gains, toutes sources confondues
  local all = ns:AllUpgrades()
  if #all > 0 then
    list[#list + 1] = { header = "Prochains objectifs (plus gros gains)", count = #all }
    for i = 1, math.min(8, #all) do
      local x = all[i]
      list[#list + 1] = { id = x.d.id, sub = ns:SourceText(x.d), right = string.format("+%.0f %%", x.pct or 0), rightColor = { 0.3, 1, 0.4 },
        right2 = string.format("+%.1f points", x.gain), pct = math.min(100, (x.pct or 0)), key = "up:" .. x.d.id }
    end
    if #all > 8 then
      list[#list + 1] = { title = "Voir les " .. #all .. " améliorations", quality = 1, icon = "Interface\\Icons\\Spell_ChargePositive",
        sub = "Triées par gain, par source ou par emplacement", onClick = function() ns:ShowHub("upgrades") end }
    end
  end
  -- Historique : un jour par ligne, du plus récent au plus ancien
  local h = ns.db.history and ns.db.history[ns.charKey] or {}
  if #h > 0 then
    list[#list + 1] = { header = "Évolution jour après jour", count = #h }
    for i = #h, math.max(1, #h - 29), -1 do
      local e, prev = h[i], h[i - 1]
      local delta = prev and (e.score - prev.score) or 0
      local y, mo, d = tostring(e.d):match("^(%d+)-(%d+)-(%d+)$")
      local t = y and time({ year = tonumber(y), month = tonumber(mo), day = tonumber(d), hour = 12 })
      local day = t and (ns.DAYS and ns.DAYS[(date("*t", t).wday + 5) % 7 + 1] or "") or ""
      list[#list + 1] = { title = (day ~= "" and (day .. " ") or "") .. (d and (d .. "/" .. mo) or e.d), quality = 1,
        icon = "Interface\\Icons\\INV_Misc_PocketWatch_01",
        sub = string.format("Niveau %s · iLvl %.1f · %d %% du meilleur possible", e.lvl or "?", e.ilvl or 0, e.pct or 0),
        right = "score " .. (e.score or 0),
        right2 = delta ~= 0 and string.format("|cff%s%+d|r", delta > 0 and "4dff66" or "ff6060", delta) or "|cff9a9a9a=|r",
        pct = e.pct }
    end
  end
  showRows(list, "Rien à afficher pour l'instant.")
end

PAGE_FUNCS.trainer = function()
  local now, soon, cost, petNow = ns:TrainerList(6)
  hub.pageTitle:SetText("Sorts à apprendre")
  hub.pageSub:SetText(#now > 0 and string.format("%d sort%s à apprendre pour %s (avant réduction de réputation).",
    #now, #now > 1 and "s" or "", ns.MoneyText(cost)) or (#soon > 0 and "Rien à apprendre pour l'instant. Les prochains sorts sont listés ci-dessous."
    or "Tu connais tous les sorts de ta classe disponibles chez le maître."))
  clearToolbar()
  local list = {}
  local function row(e, head)
    local name, rank = ns:SpellLabel(e.id)
    return { spellID = e.id, title = name .. (rank and (" (" .. rank .. ")") or ""), quality = 1, icon = ns:SpellIcon(e.id),
      sub = head .. "niveau " .. e.lvl .. (#e.req > 0 and " · rang précédent requis" or "") .. (e.talent and " · talent requis" or ""),
      right = ns.MoneyText(e.cost), noWish = true }
  end
  for _, e in ipairs(now) do list[#list + 1] = row(e, "|cff00ff00À apprendre|r · ") end
  for _, e in ipairs(soon) do list[#list + 1] = row(e, "|cffaaaaaaBientôt|r · ") end
  if petNow and #petNow > 0 then
    list[#list + 1] = { title = string.format("%d technique%s de familier chez le dresseur de familiers", #petNow, #petNow > 1 and "s" or ""), quality = 1,
      icon = "Interface\\Icons\\Ability_Hunter_BeastTraining", sub = "Détail dans la page Familier", noWish = true,
      onClick = function() ns:ShowHub("pet") end }
  end
  showRows(list, "Rien à apprendre chez ton maître de classe : tout est déjà appris.")
end

-- Métiers : recettes à apprendre chez le maître, rang suivant, bientôt, et ailleurs (vendeurs, quêtes, butin)
-- Qualité d'un objet (base de l'addon, sinon le jeu) : sert à colorer les noms comme dans le jeu
local function itemQuality(id)
  if not tonumber(id) then return 1 end
  local d = ns.DBItem and ns.DBItem(tonumber(id))
  if d and d.q then return d.q end
  local GetInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo
  local ok, _, _, q = pcall(GetInfo, tonumber(id))
  return (ok and ns.isNum(q)) and q or 1
end
-- Coûts de fabrication d'un métier : coût de revient de chaque recette, composant par composant
local function PAGE_CRAFT_COSTS(cur, btn)
  local M = ns.MoneyText
  local fold = ns.Fold or string.lower
  local open = ns:IsAHOpen()
  local scanning = ns.IsReagentScanning and ns:IsReagentScanning()
  local b = toolButton(btn, scanning and "Scan en cours…" or "Prix des composants (HV)", 150, function() ns:ScanReagentPrices() end)
  if b.SetUsable then b:SetUsable(open and not scanning) end
  local recipes = {}
  for key, r in pairs(ns:CraftDB()) do
    if r.p and fold(r.p) == fold(cur.name) then recipes[#recipes + 1] = { key = key, r = r, cost = ns:RecipeCost(key) } end
  end
  table.sort(recipes, function(a, b2)
    local ma, mb = a.cost.margin, b2.cost.margin
    if (ma ~= nil) ~= (mb ~= nil) then return ma ~= nil end
    if ma and mb and ma ~= mb then return ma > mb end
    return (a.r.n or "") < (b2.r.n or "")
  end)
  hub.pageSub:SetText(#recipes > 0
    and string.format("%s : %d recettes chiffrées. Composant : prix marchand, sinon hôtel des ventes ; fabrication par un de tes personnages si c'est moins cher.", cur.name, #recipes)
    or (cur.name .. " : ouvre la fenêtre du métier une fois pour lire les composants de tes recettes."))
  hub.costOpen = hub.costOpen or {}
  local list = {}
  local priced, unknown = 0, 0
  for _, x in ipairs(recipes) do if x.cost.missing == 0 then priced = priced + 1 else unknown = unknown + 1 end end
  if #recipes > 0 then
    list[#list + 1] = { title = "Comment lire ces chiffres", quality = 1, icon = "Interface\\Icons\\INV_Misc_Note_01", noWish = true,
      sub = string.format("%d recettes au prix complet, %d avec un composant sans prix. Clic sur une recette : détail de chaque composant.", priced, unknown),
      tipLines = { "Coût de revient : somme des composants au prix le plus bas connu (marchand, hôtel des ventes, ou fabrication par un de tes personnages qui connaît la recette du composant).",
        "Marge : prix le plus bas de l'objet à l'hôtel des ventes, moins la commission de 5 %, moins le coût de revient.",
        "Prix des marchands : notés à chaque visite. Prix de l'hôtel des ventes : scan de l'addon et « Prix des composants », gardés 7 jours (sinon Auctionator).",
        "Les composants que tu possèdes déjà sont signalés : les utiliser ne coûte rien de plus, mais ils ont une valeur de revente." } }
  end
  for _, x in ipairs(recipes) do
    local c, r = x.cost, x.r
    local isOpen = hub.costOpen[x.key]
    local sub
    if c.missing > 0 then
      sub = string.format("|cffff8000%d composant%s sans prix|r · connu : %s", c.missing, c.missing > 1 and "s" or "", M(math.floor(c.total + 0.5)))
    else
      sub = "Coût de revient " .. M(math.floor(c.unit + 0.5)) .. ((r.m or 1) > 1 and string.format(" l'unité (%g par fabrication)", r.m) or "")
        .. (c.sale and (" · HV " .. M(math.floor(c.sale + 0.5))) or " · pas vu à l'HV")
    end
    local e = { key = "craft:" .. tostring(x.key), title = (r.n or ns.CraftItemName(x.key)), quality = itemQuality(x.key), noWish = true,
      icon = type(x.key) == "number" and itemIcon(x.key) or "Interface\\Icons\\Trade_Engraving", sub = sub,
      onClick = function() hub.costOpen[x.key] = not hub.costOpen[x.key]; ns:ShowHub("profs") end }
    if type(x.key) == "number" then e.id = x.key end
    if c.margin then
      e.right = (c.margin >= 0 and "+" or "-") .. M(math.floor(math.abs(c.margin) + 0.5))
      e.rightColor = c.margin >= 0 and { 0.3, 1, 0.4 } or { 1, 0.4, 0.4 }
      e.right2 = isOpen and "marge" or "marge · détail"
    end
    list[#list + 1] = e
    if isOpen then
      for _, l in ipairs(c.lines) do
        local adv = ns:ComponentAdvice(l)
        list[#list + 1] = { key = "comp:" .. tostring(x.key) .. ":" .. l.id, id = l.id, quality = itemQuality(l.id), icon = itemIcon(l.id),
          title = "    " .. l.n .. " × " .. l.name, sub = adv, tipLines = { adv }, noWish = true,
          right = l.sub and M(math.floor(l.sub + 0.5)) or "?", right2 = l.cost.src and ns.CRAFT_SRC[l.cost.src] or "sans prix" }
      end
      if c.missing == 0 then
        local made = math.max(1, r.m or 1)
        local verdict
        if c.margin and c.margin > 0 then verdict = string.format("Rentable : environ %s de bénéfice par objet vendu à l'HV.", M(math.floor(c.margin + 0.5)))
        elseif c.margin then verdict = "Pas rentable à la revente : à fabriquer seulement pour ton usage ou celui de la guilde."
        else verdict = "Pas de prix de vente connu à l'HV pour comparer." end
        list[#list + 1] = { title = "    Total : " .. M(math.floor(c.total + 0.5)) .. (made > 1 and string.format(" pour %g objets", made) or ""), quality = 1, noWish = true,
          icon = "Interface\\Icons\\INV_Misc_Coin_01", sub = verdict, tipLines = { verdict } }
      end
    end
  end
  showRows(list, "Aucune recette lue pour ce métier : ouvre sa fenêtre une fois (ou attends la lecture automatique à la connexion).")
end

PAGE_FUNCS.profs = function()
  local profs = ns:MyProfessions()
  hub.pageTitle:SetText("Métiers")
  clearToolbar()
  if #profs == 0 then
    hub.pageSub:SetText("")
    showText("Aucun métier appris (ou le client ne donne pas encore tes métiers).")
    return
  end
  if not hub.profSel then hub.profSel = profs[1].skillLine end
  local cur
  for i, p in ipairs(profs) do
    if p.skillLine == hub.profSel then cur = p end
    toolButton(i, p.name .. " " .. p.rank .. "/" .. p.max, 90, function() hub.profSel = p.skillLine; resetScroll(); ns:ShowHub("profs") end, p.skillLine == hub.profSel)
  end
  cur = cur or profs[1]
  toolButton(#profs + 1, "Coûts de fabrication", 120, function() hub.profCost = not hub.profCost; hub.profCd = false; resetScroll(); ns:ShowHub("profs") end, hub.profCost and true or false)
  toolButton(#profs + 2, "Recharges (CD)", 120, function() hub.profCd = not hub.profCd; hub.profCost = false; resetScroll(); ns:ShowHub("profs") end, hub.profCd and true or false)
  -- Filtre « D'où vient la recette » pour les recettes à trouver ailleurs
  local SRC_CHOICES = { { false, "Toutes les sources" }, { "v", "Vendeur" }, { "d", "Butin" }, { "r", "Réputation" }, { "q", "Quête" }, { "w", "Monde" } }
  local srcLabel = "toutes"
  for _, c in ipairs(SRC_CHOICES) do if c[1] and c[1] == hub.profSrc then srcLabel = c[2]:lower() end end
  if not hub.profCost and not hub.profCd then
    toolButton(#profs + 3, "Source : " .. srcLabel, 130, function(self)
      openChoiceMenu(self, SRC_CHOICES, function(v) hub.profSrc = v; resetScroll(); ns:ShowHub("profs") end)
    end, hub.profSrc and true or false)
  end
  if hub.profCost then return PAGE_CRAFT_COSTS(cur, #profs + 3) end
  if hub.profCd then
    if ns.ReadCooldowns then pcall(ns.ReadCooldowns, ns) end
    local rows = ns:AllCooldowns()
    hub.pageSub:SetText("Transmutations, étoffe lunaire, tamis à sel… : par personnage, les tiens d'abord, puis la guilde (membres avec l'addon).")
    -- Regroupés par personnage : on voit tout de suite sur quel personnage est chaque recharge
    local by, order, ready = {}, {}, 0
    for _, r in ipairs(rows) do
      if not by[r.who] then by[r.who] = { mine = r.mine, rows = {} }; order[#order + 1] = r.who end
      table.insert(by[r.who].rows, r)
    end
    table.sort(order, function(a, b)
      if (by[a].mine and true or false) ~= (by[b].mine and true or false) then return by[a].mine and true or false end
      return a < b
    end)
    local list = {}
    for _, who in ipairs(order) do
      local g = by[who]
      list[#list + 1] = { header = who .. (g.mine and " · ton personnage" or " · guilde"), count = #g.rows }
      for _, r in ipairs(g.rows) do
        local txt, ok = ns:CooldownText(r.e)
        if ok then ready = ready + 1 end
        list[#list + 1] = { title = r.label, quality = 1, noWish = true, icon = "Interface\\Icons\\INV_Misc_PocketWatch_01",
          sub = who .. " · " .. (ok and "prêt maintenant" or ("prêt le " .. date("%d/%m à %H:%M", r.e))), right = txt }
      end
    end
    if #rows > 0 then hub.pageSub:SetText(string.format("%d prêt%s sur %d · par personnage, les tiens d'abord, puis la guilde (membres avec l'addon).", ready, ready > 1 and "s" or "", #rows)) end
    showRows(list, "Aucun temps de recharge connu. Fais une transmutation, de l'étoffe lunaire ou utilise ton tamis à sel une fois : l'addon le note ensuite.")
    return
  end
  local plan = ns:ProfessionPlan(cur, 25)
  local spec = plan.spec
  hub.pageSub:SetText(string.format("%s %d/%d%s · %d recettes connues sur %d. %s", cur.name, cur.rank, cur.max, spec and (" · |cffffd100" .. spec .. "|r") or "", plan.known, plan.total,
    #plan.now > 0 and string.format("À apprendre maintenant : %d pour %s.", #plan.now, ns.MoneyText(plan.costNow)) or "Rien de nouveau chez le maître pour l'instant."))
  local list = {}
  local function row(r, head)
    local gain, pct = ns:RecipeGain(r)
    local where = ns:RecipeWhere(r)
    local repText, repOk = ns:RecipeRep(r)
    local srcs = {}
    for c in r.src:gmatch(".") do srcs[#srcs + 1] = ns.PROF_SOURCE_FR[c] or c end
    local sub = head .. "compétence " .. r.skill .. (r.level and r.level > 0 and (" · niveau " .. r.level) or "")
      .. (#srcs > 0 and (" · " .. table.concat(srcs, ", ")) or "")
      .. (#where > 0 and (" · " .. table.concat(where, ", ", 1, math.min(3, #where)) .. (#where > 3 and "…" or "")) or "")
      .. (repText and (" · " .. (repOk and "" or "|cffff6060") .. repText .. (repOk and "" or "|r")) or "")
      .. (r.favor and (" · faveur " .. r.favor) or "")
      .. (r._why and (" · |cffff8040" .. r._why .. "|r") or "")
    -- Couleur du nom selon la qualité de l'objet fabriqué (comme dans le jeu)
    local q = 1
    if r.creates then
      local d = ns.DBItem and ns.DBItem(r.creates)
      if d and d.q then q = d.q
      else
        local GetInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo
        local ok, _, _, iq = pcall(GetInfo, r.creates)
        if ok and ns.isNum(iq) then q = iq end
      end
    end
    local e = { key = "rec:" .. (r.spell or 0), title = ns:RecipeName(r), quality = q, icon = r.creates and itemIcon(r.creates) or ns:SpellIcon(r.spell),
      sub = sub, noWish = true }
    if r.creates then e.id = r.creates end
    if gain then e.right, e.rightColor, e.right2, e.pct = string.format("+%.1f", gain), { 0.12, 1, 0.2 }, string.format("+%.0f %% pour toi", pct), pct
    elseif r.cost and r.cost > 0 then e.right = ns.MoneyText(r.cost) end
    return e
  end
  local function section(title, rows, head)
    if #rows == 0 then return end
    list[#list + 1] = { header = title, count = #rows }
    for i, r in ipairs(rows) do if i <= 80 then list[#list + 1] = row(r, head) end end
  end
  -- À apprendre maintenant, regroupé par maître (où et qui) ; clic sur la ligne du maître : repère sur la carte
  if #plan.now > 0 then
    local groups, order = {}, {}
    for _, r in ipairs(plan.now) do
      local t = r._teachers and r._teachers[1]
      local k = t and t.id or 0
      if not groups[k] then groups[k] = { t = t, rows = {}, sure = r._sure }; order[#order + 1] = k end
      table.insert(groups[k].rows, r)
    end
    for _, k in ipairs(order) do
      local g = groups[k]
      if g.t then
        list[#list + 1] = { header = "À apprendre chez " .. g.t.name, count = #g.rows }
        local alt = {}
        for _, r in ipairs(g.rows) do
          for i = 2, math.min(3, #(r._teachers or {})) do local o = r._teachers[i]; if not alt[o.name] then alt[o.name] = ns:TrainerPlace(o) end end
        end
        local alts = {}
        for n, pl in pairs(alt) do alts[#alts + 1] = n .. " · " .. pl end
        list[#list + 1] = { title = g.t.name .. "  |cff9d9d9d" .. (g.t.sub or "") .. "|r", quality = 1, noWish = true,
          icon = "Interface\\Icons\\INV_Misc_Map_01", titleColor = { 1, 0.82, 0 },
          sub = ns:TrainerPlace(g.t) .. (g.sure and " · |cff40ff40vu chez lui|r" or " · |cff9d9d9dd'après son rang|r") .. (#alts > 0 and (" · aussi : " .. table.concat(alts, ", ")) or ""),
          right2 = "clic : placer un repère", onClick = function() ns:TrainerWaypoint(g.t) end }
      else
        list[#list + 1] = { header = "À apprendre (maître introuvable pour ton camp)", count = #g.rows }
      end
      for i, r in ipairs(g.rows) do if i <= 80 then list[#list + 1] = row(r, "|cff00ff00À apprendre|r · ") end end
    end
  end
  section("Rang de métier suivant", plan.ranks, "")
  section("Bientôt chez le maître (25 prochains points)", plan.soon, "|cffaaaaaaBientôt|r · ")
  local elsewhere = plan.elsewhere
  if hub.profSrc then
    elsewhere = {}
    for _, r in ipairs(plan.elsewhere) do if (r.src or ""):find(hub.profSrc, 1, true) then elsewhere[#elsewhere + 1] = r end end
  end
  section(hub.profSrc and ("À trouver ailleurs · " .. (ns.PROF_SOURCE_FR[hub.profSrc] or "")) or "À trouver ailleurs (vendeurs, quêtes, butin, réputation)", elsewhere, "")
  section("Pas accessible pour toi (spécialisation ou réputation)", plan.locked, "|cff9d9d9dBloqué|r · ")
  showRows(list, "Tu connais déjà toutes les recettes accessibles à ce niveau de compétence.")
end

-- Talents : « Mes talents » (tes talents appris) et « Talents conseillés » (build de ForeverDB comparé à tes talents).
-- Arbres en lecture seule : rien ne se remplit à la main, tu apprends tes talents dans la fenêtre du jeu.
PAGE_FUNCS.talents = function()
  local trees = ns:TalentTrees()
  hub.pageTitle:SetText("Talents")
  clearToolbar()
  if #trees == 0 then hub.pageSub:SetText(""); showText("Arbres de talents pas encore reçus. Ouvre la fenêtre des talents du jeu une fois, puis reviens.") return end
  local builds = ns:ClassBuilds()
  -- Build suivi périmé (talents changés depuis) : remis sur celui qui correspond à tes talents, sans message
  if ns.TalentPlanSync then pcall(ns.TalentPlanSync, ns, trees, true) end
  if hub.talTab ~= "builds" or #builds == 0 then hub.talTab = "trees" end
  local n = 0
  n = n + 1; toolButton(n, "Mes talents", 100, function() hub.talTab = "trees"; resetScroll(); ns:ShowHub("talents") end, hub.talTab == "trees")
  if #builds > 0 then
    n = n + 1; toolButton(n, "Talents conseillés", 140, function() hub.talTab = "builds"; resetScroll(); ns:ShowHub("talents") end, hub.talTab == "builds")
  end
  -- Build montré et suivi : celui choisi dans le menu, sinon celui qui correspond le mieux à tes talents
  local cur = #builds > 0 and (ns:FollowedBuild(builds, trees, ns:ChosenBuildKey()) or builds[1]) or nil
  local seq = cur and ns:BuildSequence(cur, trees) or {}
  local budget = ns:TalentBudget()
  hub.scroll:Hide()
  for _, r in ipairs(hub.rows) do r:Hide() end
  hub.talGrid:Show()

  if hub.talTab == "builds" and cur then
    -- Plusieurs builds : menu pour en choisir un (il devient le build suivi)
    if #builds > 1 then
      n = n + 1; toolButton(n, "Build : " .. cur.name .. "  ▾", 240, function(self)
        local entries = {}
        for _, bd in ipairs(builds) do entries[#entries + 1] = { bd.key, bd.name .. "  " .. bd.split } end
        openChoiceMenu(self, entries, function(v)
          for _, bd in ipairs(builds) do if bd.key == v then ns:ApplyBuild(bd) end end
          ns:ShowHub("talents")
        end)
      end, false, "secondary")
    end
    local want, order = {}, {}
    for i, st in ipairs(seq) do
      if (want[st.e] or 0) < st.rank then want[st.e] = st.rank end
      -- Niveaux où le build prend ce talent (1er point au niveau 10)
      local o = order[st.e]
      if o then o[2] = i + 9 else order[st.e] = { i + 9, i + 9 } end
    end
    local toTake, extra = 0, 0
    for _, t in ipairs(trees) do for _, e in ipairs(t.talents) do
      local w = want[e] or 0
      if w > e.rank then toTake = toTake + (w - e.rank) elseif e.rank > w then extra = extra + (e.rank - w) end
    end end
    hub.talGrid.buildRole = cur.role
    hub.talGrid.order = order
    drawTalentGrid(hub.talGrid, trees, want)
    -- Résumé : points par arbre du build
    local parts = {}
    for ti, t in ipairs(trees) do
      local pts = hub.talGrid.treePts[ti] or 0
      if pts > 0 then parts[#parts + 1] = t.name .. " " .. pts end
    end
    hub.pageSub:SetText(string.format("%s (%s) · %.0f %% déjà en place · |cff40ff40vert : %d à prendre|r · |cffff5959rouge : %d en trop|r · toi / build",
      cur.name, cur.split, ns:BuildMatch(cur, trees), toTake, extra)
      .. "\n|cff9a9a9a" .. table.concat(parts, " · ") .. " · survol d'un talent : pourquoi il est pris, et à quel niveau.|r")
    return
  end

  -- Mes talents : tes rangs appris ; prochain point conseillé d'après le build suivi
  hub.talGrid.order = false
  drawTalentGrid(hub.talGrid, trees)
  local spent, per = 0, {}
  for i, t in ipairs(trees) do spent = spent + (t.spent or 0); per[i] = t.spent or 0 end
  local free = math.max(0, budget - spent)
  local nextTxt = ""
  if free > 0 and cur then
    for i = 1, math.min(#seq, budget) do
      local st = seq[i]
      if st.e.rank < st.rank then nextTxt = string.format(" Prochain point conseillé : %s (%s).", st.e.name, st.t.name); break end
    end
  end
  hub.pageSub:SetText(string.format("Tes talents : %s · %d / %d points%s.%s Survol d'un talent : son détail.", table.concat(per, "/"), spent, budget,
    free > 0 and string.format(" (%d à placer dans la fenêtre des talents du jeu)", free) or "", nextTxt))
end

-- Familier du chasseur
PAGE_FUNCS.pet = function()
  hub.pageTitle:SetText("Familier")
  clearToolbar()
  if not ns:IsHunter() then hub.pageSub:SetText(""); showText("Réservé aux chasseurs.") return end
  local s = ns:PetStatus()
  local d = ns:PetData()
  local list = {}
  if s then
    hub.pageSub:SetText(string.format("%s · %s niveau %s", s.name or "?", s.family or "", s.level or "?"))
    list[#list + 1] = { header = "État" }
    local stateAt = #list
    local hp, hpMax = UnitHealth and UnitHealth("pet"), UnitHealthMax and UnitHealthMax("pet")
    if ns.isNum(hp) and ns.isNum(hpMax) and hpMax > 0 then
      list[#list + 1] = { title = string.format("Vie : %d / %d", hp, hpMax), quality = 1, icon = "Interface\\Icons\\Spell_Nature_Regenerate",
        pct = hp / hpMax * 100, sub = "Ton familier hérite de 30 % de ton armure et 10 % de ta puissance d'attaque." }
    end
    -- Bonheur : seulement si le client le donne (Forever n'a plus de bonheur ni de régime)
    if s.happy then
      local foods = (s.foods and #s.foods > 0) and (" Régime : " .. table.concat(s.foods, ", ") .. ".") or ""
      list[#list + 1] = { title = "Bonheur : " .. (ns.PET_HAPPY[s.happy] or "?"), quality = 1,
        titleColor = s.happy == 3 and { 0.3, 1, 0.4 } or (s.happy == 2 and { 1, 0.82, 0 } or { 1, 0.4, 0.4 }),
        icon = "Interface\\Icons\\Ability_Hunter_BeastTraining", sub = "Il " .. (ns.PET_HAPPY_DMG[s.happy] or "") .. "." .. foods }
    end
    if s.loyalty then list[#list + 1] = { title = tostring(s.loyalty), quality = 1, icon = "Interface\\Icons\\Spell_Nature_Reincarnation",
      sub = (s.loyaltyRate and s.loyaltyRate > 0) and "La loyauté monte (familier content)" or ((s.loyaltyRate and s.loyaltyRate < 0) and "|cffff6060La loyauté baisse : nourris-le|r" or "Loyauté stable") } end
    if s.xpMax and s.xpMax > 0 then list[#list + 1] = { title = string.format("Expérience : %d / %d", s.xp or 0, s.xpMax), quality = 1,
      icon = "Interface\\Icons\\INV_Misc_Book_11", pct = (s.xp or 0) / s.xpMax * 100, sub = string.format("%.0f %% du niveau", (s.xp or 0) / s.xpMax * 100) } end
    if s.tpTotal then list[#list + 1] = { title = string.format("Points d'entraînement : %d libres", (s.tpTotal or 0) - (s.tpSpent or 0)), quality = 1,
      icon = "Interface\\Icons\\INV_Misc_Note_02", sub = string.format("%d au total, %d dépensés", s.tpTotal or 0, s.tpSpent or 0) } end
    if #list == stateAt then table.remove(list, stateAt) end
    if #s.spells > 0 then
      list[#list + 1] = { header = "Techniques connues", count = #s.spells }
      for _, sp in ipairs(s.spells) do list[#list + 1] = { spellID = sp.id, title = sp.name .. (sp.rank and (" (" .. sp.rank .. ")") or ""), quality = 1, icon = sp.icon or (sp.id and ns:SpellIcon(sp.id)) or "Interface\\Icons\\Ability_Hunter_Pet_Bear", noWish = true } end
    end
  else
    hub.pageSub:SetText("Aucun familier appelé : appelle-le pour voir son état.")
  end
  -- Techniques à apprendre chez le dresseur de familiers (données du maître de classe)
  local _, _, _, petNow, petCost = ns:TrainerList(0)
  if petNow and #petNow > 0 then
    local seen = ns:PetTrainerSeen()
    list[#list + 1] = { header = "À apprendre chez le dresseur de familiers" .. (seen and "" or " (ouvre-le une fois pour vérifier)"), count = #petNow }
    for _, e in ipairs(petNow) do
      local name, rank = ns:SpellLabel(e.id)
      list[#list + 1] = { spellID = e.id, title = name .. (rank and (" (" .. rank .. ")") or ""), quality = 1, icon = ns:SpellIcon(e.id),
        sub = "niveau " .. e.lvl, right = ns.MoneyText(e.cost), noWish = true }
    end
  end
  local avail, later = {}, {}
  for _, t in ipairs(d.training or {}) do
    if t.kind == "available" then avail[#avail + 1] = t elseif t.kind ~= "used" then later[#later + 1] = t end
  end
  if #avail + #later > 0 then
    list[#list + 1] = { header = "Dressage des bêtes" .. (d.trainingT and (" · lu le " .. date("%d/%m", d.trainingT)) or ""), count = #avail }
    for _, t in ipairs(avail) do list[#list + 1] = { title = t.name .. (t.rank and (" (" .. t.rank .. ")") or ""), quality = 1, titleColor = { 0.3, 1, 0.4 },
      icon = "Interface\\Icons\\Ability_Hunter_BeastTraining", sub = "À apprendre maintenant", right = t.tp .. " pts" } end
    for i, t in ipairs(later) do
      if i > 30 then break end
      list[#list + 1] = { title = t.name .. (t.rank and (" (" .. t.rank .. ")") or ""), quality = 1, titleColor = { 0.6, 0.6, 0.6 },
        icon = "Interface\\Icons\\Ability_Hunter_BeastTraining", sub = "Familier niveau " .. (t.level > 0 and t.level or "?") .. " · ou à apprendre en apprivoisant une bête qui la connaît", right = t.tp .. " pts" }
    end
  else
    list[#list + 1] = { title = "Ouvre « Dressage des bêtes » une fois", quality = 1, icon = "Interface\\Icons\\Ability_Hunter_BeastTraining",
      sub = "L'addon y lit les techniques que ton familier peut apprendre, leur coût et leur niveau." }
  end
  if #(d.stable or {}) > 0 then
    list[#list + 1] = { header = "Écurie" .. (d.stableT and (" · vue le " .. date("%d/%m", d.stableT)) or ""), count = #d.stable }
    for _, p in ipairs(d.stable) do list[#list + 1] = { title = p.name, quality = 1, icon = p.icon, sub = (p.family or "") .. " niveau " .. (p.level or "?") .. (ns.isStr(p.loyalty) and (" · " .. p.loyalty) or "") } end
  end
  showRows(list)
end

-- Harmonisations et clés : chaque chaîne de quêtes étape par étape, dépliable (état lu sur le client : quêtes
-- terminées, quêtes du journal, objets possédés)

PAGE_FUNCS.pvp = function()
  local p = ns:PvPInfo()
  hub.pageTitle:SetText("JcJ")
  local P = ns.PVP_RANK_POINTS
  local nextR = math.min(14, p.rank + 1)
  local function badge(r) return r > 0 and string.format("Interface\\PvPRankBadges\\PvPRank%02d", r) or "Interface\\Icons\\INV_BannerPVP_02" end
  local function int(n)
    if not ns.isNum(n) then return "—" end
    local t = tostring(math.floor(n)):reverse():gsub("(%d%d%d)", "%1 "):reverse()
    return (t:gsub("^ ", ""))
  end
  hub.pageSub:SetText("Les points de rang font monter ton rang (et débloquent des achats) ; l'honneur sert de monnaie chez les intendants.")
  clearToolbar()
  local list = {}
  local have = p.rankPoints
  local need = P[nextR]
  -- Rang maximum : celui de la saison (le jeu ne donne plus de seuil) ou le rang 14
  local top = p.rank >= 14 or (p.rankCur ~= nil and p.rankMax == 0)
  local pct
  if p.rankCur then pct = top and 100 or math.min(100, p.rankCur / p.rankMax * 100)
  elseif ns.isNum(have) and p.rank < 14 then pct = math.max(0, math.min(100, (have - (p.rank > 0 and P[p.rank] or 0)) / (need - (p.rank > 0 and P[p.rank] or 0)) * 100))
  elseif ns.isNum(p.progress) then pct = p.progress * 100 end
  showTiles({
    { p.rank > 0 and ("Rang " .. p.rank) or "Aucun", p.rank > 0 and (p.rankName or "") or "Pas encore de rang", badge(p.rank) },
    { pct and string.format("%.0f %%", pct) or "—", top and "Rang maximum" or ("Vers le rang " .. nextR), badge(top and p.rank or nextR), pct },
    { int(p.hk), "Victoires honorables", "Interface\\Icons\\Ability_Warrior_Rampage" },
    { int(p.honor), "Honneur", "Interface\\Icons\\INV_BannerPVP_0" .. (p.horde and "1" or "2") },
  })
  placeList(LIST_TOP - 88)
  if not top then
    list[#list + 1] = { header = "Prochain rang" }
    list[#list + 1] = { title = "Rang " .. nextR .. " · " .. (ns:PvPRankTitle(nextR, p.horde) or ""), quality = 1, icon = badge(nextR), noWish = true,
      titleColor = accent(), pct = pct,
      sub = "Débloque : |cffffd100" .. ns.PVP_RANK_REWARDS[nextR] .. "|r" .. (p.rankCur and string.format(" · %s / %s points de rang", int(p.rankCur), int(p.rankMax))
        or (ns.isNum(have) and string.format(" · il manque %s points de rang", int(math.max(0, need - have))) or " · points de rang pas encore lus par le jeu")),
      right = p.rankCur and (int(math.max(0, p.rankMax - p.rankCur)) .. " à faire") or "", right2 = "points de rang" }
    -- Plafond de la semaine (le jeu limite le rang atteignable chaque semaine) et rang maximum de la saison
    if p.weekRank and p.weekRank > 0 then
      local left = (p.weekPoints and p.rankPoints) and math.max(0, p.weekPoints - p.rankPoints)
      local capped = (left and left == 0) or (not left and p.rank >= p.weekRank)
      local parts = { capped and "Atteint : pas de nouveau rang avant la semaine prochaine" or "Points de rang encore possibles avant ce plafond" }
      if p.weekPoints and p.rankPoints then parts[#parts + 1] = string.format("progression totale : %s / %s", int(p.rankPoints), int(p.weekPoints)) end
      if p.weekRaise then parts[#parts + 1] = string.format("plafond relevé de %s cette semaine", int(p.weekRaise)) end
      if p.seasonMax and p.seasonMax > 0 and p.seasonMax < 14 then parts[#parts + 1] = "rang maximum de la saison : " .. p.seasonMax end
      list[#list + 1] = { title = "Plafond de la semaine : rang " .. p.weekRank, quality = 1, icon = badge(math.min(14, p.weekRank)), noWish = true,
        sub = table.concat(parts, " · "),
        right = capped and "|cffffd100Atteint|r" or int(left), right2 = not capped and "points de rang" or nil }
    end
  end
  list[#list + 1] = { header = "Monnaies" }
  if #p.currencies == 0 then
    list[#list + 1] = { title = "Honneur et marques : ouvre l'onglet Monnaies du personnage une fois", quality = 1, noWish = true,
      icon = "Interface\\Icons\\INV_Misc_Coin_01", sub = "Le jeu ne fournit la liste qu'après son premier affichage." }
  end
  for _, c in ipairs(p.currencies) do
    list[#list + 1] = { title = c.name, quality = 1, icon = c.icon or "Interface\\Icons\\INV_Misc_Coin_01", noWish = true,
      right = int(c.qty) .. ((ns.isNum(c.max) and c.max > 0) and (" / " .. int(c.max)) or ""),
      pct = (ns.isNum(c.max) and c.max > 0) and (c.qty / c.max * 100) or nil }
  end

  list[#list + 1] = { header = "Victoires honorables" }
  local function hkRow(label, hk, honor, extra)
    if not (ns.isNum(hk) or ns.isNum(honor)) then return end
    list[#list + 1] = { title = label, quality = 1, icon = "Interface\\Icons\\Ability_Warrior_Rampage", noWish = true,
      sub = (ns.isNum(honor) and honor > 0) and ("honneur gagné : " .. int(honor)) or (extra or ""), right = int(hk), right2 = "victoires" }
  end
  hkRow("À vie", p.hk)
  hkRow("Cette session", p.sessHK, p.sessHonor)
  hkRow("Hier", p.yHK, p.yHonor)
  hkRow("Cette semaine", p.wHK, p.wHonor)
  hkRow("Semaine dernière", p.lwHK, p.lwHonor)

  list[#list + 1] = { header = "Réputations des champs de bataille" }
  for _, r in ipairs(p.reps) do
    list[#list + 1] = { title = r.name, quality = 1, icon = "Interface\\Icons\\INV_BannerPVP_0" .. (p.horde and "1" or "2"), noWish = true,
      sub = (ns.FactionName and ns.FactionName(r.id)) or "", right = r.label or "inconnue" }
  end

  list[#list + 1] = { header = "Récompenses par rang", count = 14 }
  for r = 1, 14 do
    local ok = r <= p.rank
    local isNext = r == nextR and not ok
    list[#list + 1] = { title = ns.PVP_RANK_REWARDS[r], quality = 1, icon = badge(r), noWish = true,
      titleColor = ok and { 0.3, 1, 0.4 } or (isNext and accent() or { 0.65, 0.65, 0.65 }),
      sub = "Rang " .. r .. " · " .. (ns:PvPRankTitle(r, p.horde) or "") .. " · " .. int(ns:PvPRankTotal(r)) .. " points de rang au total",
      right = ok and "|cff4dff66✓ Débloqué|r" or (isNext and "|cffffd100Prochain|r" or "|cff9a9a9aVerrouillé|r"),
      offline = not ok and not isNext }
  end

  local g = ns:GuildPvP()
  if #g > 0 then
    list[#list + 1] = { header = "Guilde (membres avec l'addon)", count = #g }
    for i, m in ipairs(g) do
      if i > 30 then break end
      list[#list + 1] = { title = (m.name:match("^[^-]+") or m.name), quality = 1, icon = badge(m.rank), noWish = true,
        sub = m.rank > 0 and ("rang " .. m.rank .. " · " .. (ns:PvPRankTitle(m.rank, p.horde) or "")) or "sans rang", right = int(m.hk), right2 = "victoires" }
    end
  end
  showRows(list, "Aucune donnée JcJ : ouvre l'onglet JcJ du personnage une fois.")
end

PAGE_FUNCS.attune = function()
  local s, acc = skin(), accent()
  hub.pageTitle:SetText("Harmonisations")
  clearToolbar()
  local kinds = { { "all", "Tout" }, { "raid", "Raids" }, { "key", "Clés de donjon" } }
  for i, k in ipairs(kinds) do
    toolButton(i, k[2], 80, function() hub.attKind = k[1]; resetScroll(); ns:ShowHub("attune") end, hub.attKind == k[1])
  end
  toolButton(#kinds + 1, "Tout déplier", 100, function() for _, a in ipairs(ns.ATTUNEMENTS) do hub.attOpen[a.key] = true end; ns:ShowHub("attune") end)
  toolButton(#kinds + 2, "Tout replier", 100, function() for _, a in ipairs(ns.ATTUNEMENTS) do hub.attOpen[a.key] = false end; ns:ShowHub("attune") end)
  local rec = ns:UpdateMyRecord()
  local groups = { open = {}, soon = {} }
  local doneCount, shown = 0, 0
  for _, a in ipairs(ns.ATTUNEMENTS) do
    if hub.attKind == "all" or a.kind == hub.attKind then
      local st, when = ns:AttuneState(a.key)
      if groups[st] then table.insert(groups[st], { a = a, when = when }) end
    end
  end
  local list = {}
  local function block(entries, header)
    if #entries == 0 then return end
    list[#list + 1] = { header = header, count = #entries }
    for _, e in ipairs(entries) do
      local a = e.a
      shown = shown + 1
      local p = ns:AttuneProgress(a)
      local manual = rec.attManual and rec.attManual[a.key]
      local done = ns.AttOf(rec, a.key)
      if done then doneCount = doneCount + 1 end
      local doneSteps = 0
      for _, x in ipairs(p.steps) do if x.state == "done" then doneSteps = doneSteps + 1 end end
      -- Déplié par défaut : les chaînes commencées et pas finies
      local open = hub.attOpen[a.key]
      if open == nil then open = not done and doneSteps > 0 end
      local nx = p.next and p.steps[p.next]
      local sub
      if done then sub = "|cff4dff66✓ Terminé|r" .. (manual ~= nil and " · coché à la main" or "")
      elseif p.total == 0 then sub = "Clé à ramasser en jeu (pas de chaîne de quêtes)" .. (manual == false and " · décoché à la main" or "")
      elseif not nx then sub = "Toutes les étapes sont faites" .. (manual == false and " · décoché à la main" or "")
      elseif doneSteps == 0 then sub = "Pas commencé · |cffffd1001re étape :|r " .. nx.step.t .. " |cff9a9a9a(" .. nx.step.z .. ")|r"
      else
        sub = string.format("|cffffd100Étape suivante :|r %s |cff9a9a9a(%s)|r%s", nx.step.t, nx.step.z, nx.state == "log" and " · |cff4dff66dans ton journal|r" or "")
      end
      if e.when then sub = "|cffffd100Ouvre le " .. e.when:gsub("^(%d+)-(%d+)-(%d+)$", "%3/%2") .. "|r · " .. sub end
      list[#list + 1] = { key = "att:" .. a.key, title = a.name, quality = 1, icon = attIcon(a), sub = sub,
        titleColor = done and { 0.3, 1, 0.4 } or nil,
        right = done and "|cff4dff66Fait|r" or (p.total > 0 and (doneSteps .. " / " .. p.total) or "—"),
        right2 = p.total > 0 and (open and "|TInterface\\Buttons\\UI-MinusButton-Up:18:18|t" or "|TInterface\\Buttons\\UI-PlusButton-Up:18:18|t") or "",
        pct = done and 100 or (p.total > 0 and doneSteps / p.total * 100 or nil),
        onClick = p.total > 0 and function() hub.attOpen[a.key] = not open; ns:ShowHub("attune") end or nil,
        onRightClick = function() ns:ToggleAttManual(a.key); ns:ShowHub("attune") end,
        tipLines = { "Clic : " .. (open and "replier" or "voir") .. " la chaîne · clic droit : corriger ton statut à la main",
          "(l'addon lit tes quêtes terminées, ton journal et tes objets)" } }
      if open then
        for i, x in ipairs(p.steps) do
          local st = x.step
          local isNext = i == p.next
          local stateTxt = x.state == "done" and "|cff4dff66✓ Faite|r" or (x.state == "log" and "|cffffd100Dans ton journal|r"
            or (isNext and "|cffffd100► Prochaine étape|r" or "|cff9a9a9aÀ faire|r"))
          list[#list + 1] = { key = "att:" .. a.key .. ":" .. i, indent = 24, title = st.t, quality = 1, icon = STEP_ICONS[x.state],
            titleColor = x.state == "done" and s.muted or (isNext and acc or s.text),
            sub = stateTxt .. " · " .. st.z .. (st.par and " · |cff9a9a9adans n'importe quel ordre|r" or ""),
            right = tostring(i), rightColor = s.muted,
            tip = "Quête n° " .. table.concat(st.q, " ou ") .. (st.alt and (" — " .. st.alt) or "") }
        end
      end
    end
  end
  block(groups.open, "Disponibles maintenant")
  block(groups.soon, "Ouvrent bientôt : prépare-toi")
  hub.pageSub:SetText(string.format("%d sur %d terminées, pour les donjons et raids ouverts. Clic : les étapes · clic droit : corriger ton statut.", doneCount, shown))
  showRows(list, "Aucune harmonisation disponible dans ce filtre. Choisis « Tout ».")
end

PAGE_FUNCS.chars = function()
  hub.pageTitle:SetText("Mes personnages")
  hub.pageSub:SetText("Tous tes personnages qui ont lancé l'addon (mis à jour à chaque connexion).")
  clearToolbar()
  local list = {}
  for key, c in pairs(ns.db.chars or {}) do
    local col = RAID_CLASS_COLORS and RAID_CLASS_COLORS[c.class]
    list[#list + 1] = { title = ns.ShortName(key), quality = 1, icon = "Interface\\Icons\\INV_Misc_Head_Human_01",
      sub = string.format("Niveau %s · %s · dernière connexion %s", c.level or "?", c.spec or "?", c.t and date("%d/%m", c.t) or "?"),
      right = string.format("%.0f %%", c.pct or 0), right2 = string.format("iLvl %.1f", c.ilvl or 0), pct = c.pct,
      rightColor = col and { col.r, col.g, col.b } or nil, _k = c.ilvl or 0 }
  end
  table.sort(list, function(a, b) return a._k > b._k end)
  showRows(list)
end



---------------------------------------------------------------------------
-- Recherche : tous les objets du jeu, d'où ils viennent et ce qu'ils te rapportent
---------------------------------------------------------------------------
PAGE_FUNCS.lookup = function()
  hub.pageTitle:SetText("Tous les objets")
  hub.pageSub:SetText("Tous les objets équipables : où les obtenir et ce qu'ils te rapportent.")
  clearToolbar()
  hub.lookMine = hub.lookMine == nil and true or hub.lookMine
  toolButton(1, "Seulement pour moi", 140, function() hub.lookMine = not hub.lookMine; resetScroll(); ns:ShowHub("lookup") end, hub.lookMine)
  local q = ns.Fold(hub.query)
  if #q < 3 then showRows({}, "Tape au moins 3 lettres dans la recherche en haut (ex. « dague »).") return end
  local GetInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo
  -- Nom français : seulement s'il est déjà en cache (sinon GetItemInfo interroge le serveur pour chacun des
  -- milliers d'objets de la base, à chaque lettre tapée)
  local isCached = C_Item and C_Item.IsItemDataCachedByID
  local ids = {}
  for id, en in pairs(ns.ITEMS_NAME or {}) do
    local hit = ns.Fold(en):find(q, 1, true)
    if not hit and GetInfo and (not isCached or isCached(id)) then
      local ok, fr = pcall(GetInfo, id)
      hit = ok and ns.isStr(fr) and ns.Fold(fr):find(q, 1, true)
    end
    if hit then
      local d = ns.DBItem(id)
      if d and (not hub.lookMine or ns:CanWear(d)) then ids[#ids + 1] = { id = id, d = d } end
    end
  end
  -- Tous les résultats sont classés avant d'en garder 120 (avant : les 120 premiers trouvés, dans le désordre)
  local list = {}
  for _, x in ipairs(ids) do
    local id, d = x.id, x.d
    local diff, pct = ns:UpgradeGain("wfo:" .. id)
    local slots = ns.LOC_SLOTS[d.loc]
    local where = WEAPON_LOC_NAMES[d.loc] or (slots and ns.SLOT_NAMES[slots[1]])
    list[#list + 1] = { id = id,
      sub = (where and (where .. " · ") or "") .. "niv. " .. (d.req or 1) .. " · " .. ns:SourceText(d) .. (ns:IsOpen(d) and "" or " · |cffff8000bientôt|r"),
      right = diff and string.format("%+.1f", diff) or "", rightColor = diff and (diff > 0 and { 0.12, 1, 0.2 } or { 1, 0.35, 0.35 }) or nil,
      right2 = pct and string.format("%+.0f %%", pct) or (ns:CanWear(d) and "" or "pas pour toi"), pct = pct, _g = diff or -1e9 }
  end
  table.sort(list, function(a, b) if a._g ~= b._g then return a._g > b._g end return a.id < b.id end)
  for i = #list, 121, -1 do list[i] = nil end
  showRows(list, "Aucun objet ne correspond à « " .. (hub.query or "") .. " ».")
end

---------------------------------------------------------------------------


---------------------------------------------------------------------------
-- Donjons et raids : niveaux, ouverture, butin boss par boss, quêtes
---------------------------------------------------------------------------
local INST_ICON = { d = "Interface\\Icons\\INV_Misc_Key_10", r = "Interface\\Icons\\INV_Misc_Head_Dragon_01",
  boss = "Interface\\Icons\\INV_Misc_Bone_Skull_02", quest = "Interface\\GossipFrame\\AvailableQuestIcon",
  questDone = "Interface\\RaidFrame\\ReadyCheck-Ready", soon = "Interface\\Icons\\INV_Misc_PocketWatch_02" }

local function instanceEntry(x)
  local sub, right2, color
  if x.open then
    sub = string.format("%s · niv. %s · %d joueurs · %d objet%s", x.raid and "Raid" or "Donjon",
      x.min == x.max and tostring(x.min) or (x.min .. "-" .. x.max), x.size, x.count, x.count > 1 and "s" or "")
  else
    sub = string.format("%s · %s · %d objet%s", x.raid and "Raid" or "Donjon", ns.OpenDateText(x.date), x.count, x.count > 1 and "s" or "")
    color = { 1, 0.55, 0.2 }
  end
  local lvl = UnitLevel("player") or 60
  local forMe = x.open and lvl >= x.min - 2 and lvl <= x.max + 2
  return { key = "inst:" .. x.zid, title = x.name, quality = 1, titleColor = color or (forMe and { 0.3, 1, 0.4 } or nil),
    icon = x.open and (x.raid and INST_ICON.r or INST_ICON.d) or INST_ICON.soon, sub = sub,
    right = x.ups > 0 and (x.ups .. " amélio.") or "", rightColor = { 0.12, 1, 0.2 },
    right2 = x.ups > 0 and string.format("max +%.1f", x.best) or "",
    tip = "Clic : butin boss par boss et quêtes de l'instance",
    onClick = function() hub.instSel = x.zid; hub.instTab = "boss"; hub.instBoss = false; resetScroll(); ns:ShowHub("instances") end }
end

local function itemEntries(list, items, limit, prefix)
  for i, x in ipairs(items) do
    if i > (limit or 99) then break end
    local d = x.d
    -- Niveau requis seulement s'il compte (les récompenses de quête sont souvent « niveau 1 »)
    local sub = (prefix or "") .. (((d.req or 0) > 1) and ("niv. " .. d.req .. " · ") or "") .. "iLvl " .. (d.ilvl or 0)
    if not x.wear then sub = sub .. " · |cff999999autre classe|r"
    elseif not ns:IsOpen(d) then sub = sub .. " · |cffff8000" .. ns.OpenDateText(d) .. "|r" end
    local e = { id = d.id, sub = sub }
    if x.wear and x.gain > 0.05 then
      e.right, e.rightColor, e.right2, e.pct = string.format("+%.1f", x.gain), { 0.12, 1, 0.2 }, string.format("+%.0f %%", x.pct), x.pct
    end
    list[#list + 1] = e
  end
end


---------------------------------------------------------------------------
-- Donjons et raids, façon journal : cartes illustrées, puis boss à gauche et butin en grille à droite.
-- Illustrations : écrans de chargement du client (identifiants de fichiers du jeu), sinon un fond uni.
-- Excavations et Dalaran : écrans de chargement propres à Forever (fichiers 7963777 et 7963775 du jeu).
-- Autres donjons propres à Forever : l'illustration du journal des donjons du jeu (Forever charge celui de
-- Blizzard ; EJ_GetInstanceInfo, 5e valeur), sinon, en attendant, l'écran de chargement d'un donjon du même genre
-- (salles naines, ruines de Lordaeron, cité engloutie, forteresse ogre, prison, repaire de furbolgs, titans).
---------------------------------------------------------------------------
local INST_ART = {
  [2437] = 131862, [718] = 131882, [1581] = 131833, [209] = 131869, [719] = 131823, [717] = 131870, [721] = 131841,
  [491] = 131865, [796] = 131852, [722] = 131864, [1337] = 131876, [1176] = 131885, [2100] = 131850, [1477] = 131872,
  [1584] = 131824, [1583] = 131825, [2557] = 131835, [2017] = 131871, [2057] = 131868, [2717] = 131851, [2677] = 131827,
  [1977] = 131886, [3429] = 131818, [3428] = 131819, [3456] = 131854,
  [2159] = "Interface\\EncounterJournal\\UI-EJ-DungeonButton-Onyxia",
  [16732] = 7963777, [16544] = 7963775,
}
local STAND_IN = { [16919] = 131824, [16611] = 131871, [16550] = 131823, [16842] = 131835, [16620] = 131870, [16554] = 131850, [16667] = 131876 }
-- Partie utile de chaque image (coordonnées de texture) et son format (largeur / hauteur, en pixels).
-- Écrans de chargement classiques : 4:3, sans 2 % de bord de chaque côté.
local ART_LOAD43 = { 0.02, 0.98, 0, 1, 1.28 }
local ART_LORE = { 0, 0.7617, 0, 0.65625, 1.16 } -- illustration du journal (390 × 336, comme le journal du jeu la montre)
local ART_REGION = {
  [2159] = { 0, 0.68, 0, 0.73, 1.86 },           -- bouton du journal des donjons (174 × 93)
  [16732] = { 0, 1, 0, 1, 2.34 }, [16544] = { 0, 1, 0, 1, 2.34 },
}
-- Illustrations du journal des donjons du jeu, par nom d'instance (tier affiché, jamais changé ; lu une fois
-- trouvé, nouvel essai plus tard tant que le journal ne donne rien)
local ejLore, ejTry = nil, 0
local function journalLore(zid)
  if not ejLore and ejTry < 3 and EJ_GetInstanceByIndex and EJ_GetInstanceInfo then
    ejTry = ejTry + 1
    local found = {}
    for _, raid in ipairs({ false, true }) do
      for i = 1, 100 do
        local ok, id, name = pcall(EJ_GetInstanceByIndex, i, raid)
        if not (ok and id) then break end
        local ok2, _, _, _, _, lore = pcall(EJ_GetInstanceInfo, id)
        if ok2 and ns.isStr(name) and lore and lore ~= "" and lore ~= 0 then found[ns.Fold(name)] = lore end
      end
    end
    if next(found) then ejLore = found end
  end
  if not ejLore then return nil end
  local info = ns.INSTANCE_INFO[zid]
  return ejLore[ns.Fold(ns.InstanceName(zid))] or (info and ejLore[ns.Fold(info[4])]) or nil
end
ns._InstArt = function(zid)
  local key = ns.WingParent and ns.WingParent(zid) or zid
  return INST_ART[zid] or INST_ART[key] or journalLore(key) or STAND_IN[key]
end
-- Recadre l'image au format du cadre, sans la déformer (un peu au-dessus du centre : le décor plutôt que le sol)
local function setInstArt(tex, zid, w, h)
  local key = INST_ART[zid] and zid or (ns.WingParent and ns.WingParent(zid)) or zid
  local art, g = INST_ART[key], nil
  if not art then
    local lore = journalLore(key)
    if lore then art, g = lore, ART_LORE else art = STAND_IN[key] end
  end
  if not art then
    tex:SetTexture(nil)
    local a = accent()
    pcall(tex.SetColorTexture, tex, a[1] * 0.25, a[2] * 0.25, a[3] * 0.3, 1)
    pcall(tex.SetTexCoord, tex, 0, 1, 0, 1)
    return false
  end
  tex:SetTexture(art)
  pcall(tex.SetVertexColor, tex, 1, 1, 1, 1)
  g = g or ART_REGION[key] or ART_LOAD43
  local l, r, t, b, A = g[1], g[2], g[3], g[4], g[5]
  local R = (ns.isNum(w) and ns.isNum(h) and h > 0) and (w / h) or 3
  if R >= A then
    local vh = (b - t) * A / R
    local top = math.max(t, math.min(b - vh, t + (b - t) * 0.48 - vh / 2))
    pcall(tex.SetTexCoord, tex, l, r, top, top + vh)
  else
    local vw = (r - l) * R / A
    local left = l + ((r - l) - vw) / 2
    pcall(tex.SetTexCoord, tex, left, left + vw, t, b)
  end
  return true
end
-- Blason de ton camp devant le nombre de quêtes (premier fichier du jeu trouvé ; rien s'il n'y en a pas)
local CREST_PATHS = {
  Horde = { "Interface\\Timer\\Horde-Logo", "Interface\\PVPFrame\\PVP-Currency-Horde", "Interface\\Icons\\PVPCurrency-Honor-Horde" },
  Alliance = { "Interface\\Timer\\Alliance-Logo", "Interface\\PVPFrame\\PVP-Currency-Alliance", "Interface\\Icons\\PVPCurrency-Honor-Alliance" },
}
local crestFound = {}
local function factionCrest()
  local fac = UnitFactionGroup and UnitFactionGroup("player")
  if not (CREST_PATHS[fac] and GetFileIDFromPath) then return nil end
  if crestFound[fac] == nil then
    crestFound[fac] = false
    for _, p in ipairs(CREST_PATHS[fac]) do
      local ok, id = pcall(GetFileIDFromPath, p)
      if ok and id then crestFound[fac] = p; break end
    end
  end
  return crestFound[fac] or nil
end

local function shade(parent, layer, fromA, toA)
  local t = parent:CreateTexture(nil, layer or "ARTWORK", nil, 2)
  t:SetTexture("Interface\\Buttons\\WHITE8X8")
  local ok = CreateColor and pcall(t.SetGradient, t, "VERTICAL", CreateColor(0, 0, 0, toA), CreateColor(0, 0, 0, fromA))
  if not ok then pcall(t.SetColorTexture, t, 0, 0, 0, (fromA + toA) / 2) end
  return t
end

local EDGES = setmetatable({}, { __mode = "k" })
local function edge(f, c, a)
  local list = EDGES[f]
  if not list then list = {}; EDGES[f] = list end
  for i, pt in ipairs({ { "TOPLEFT", "TOPRIGHT", nil, 1 }, { "BOTTOMLEFT", "BOTTOMRIGHT", nil, 1 }, { "TOPLEFT", "BOTTOMLEFT", 1, nil }, { "TOPRIGHT", "BOTTOMRIGHT", 1, nil } }) do
    local t = list[i]
    if not t then
      t = f:CreateTexture(nil, "OVERLAY", nil, 6)
      t:SetPoint(pt[1]); t:SetPoint(pt[2])
      if pt[3] then t:SetWidth(pt[3]) else t:SetHeight(pt[4]) end
      list[i] = t
    end
    pcall(t.SetColorTexture, t, c[1], c[2], c[3], a or 1)
  end
end

-- Portraits des boss : le jeu donne l'apparence d'un PNJ par son numéro (modèle invisible), puis on en fait un
-- portrait rond. Les apparences trouvées sont gardées d'une session à l'autre.
local portraitQueue, portraitBusy, portraitModel, portraitTicker = {}, false, nil, nil
local function displayCache()
  if not ns.db then return {} end
  ns.db.displayIDs = ns.db.displayIDs or {}
  return ns.db.displayIDs
end
local function resolveNextPortrait()
  if portraitBusy or #portraitQueue == 0 or not CreateFrame then return end
  if InCombatLockdown and InCombatLockdown() then return end
  local npc = table.remove(portraitQueue, 1)
  if not portraitModel then
    portraitModel = CreateFrame("PlayerModel", nil, UIParent)
    portraitModel:SetSize(1, 1); portraitModel:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", -10, -10); portraitModel:SetAlpha(0)
  end
  portraitBusy = { npc = npc, t = 0 }
  pcall(portraitModel.ClearModel, portraitModel)
  portraitModel:Show()
  if not pcall(portraitModel.SetCreature, portraitModel, npc) then portraitBusy = false; return end
  if not portraitTicker then
    portraitTicker = CreateFrame("Frame")
    portraitTicker:SetScript("OnUpdate", function(self, el)
      local b = portraitBusy
      if not b then
        if #portraitQueue == 0 then self:Hide() else resolveNextPortrait() end
        return
      end
      b.t = b.t + (el or 0)
      local ok, id = pcall(portraitModel.GetDisplayInfo, portraitModel)
      if ok and ns.isNum(id) and id > 0 then
        displayCache()[b.npc] = id
        portraitBusy = false
        portraitModel:Hide()
        if ns.RefreshDungeonWindow and WFODungeonFrame and WFODungeonFrame:IsShown() then pcall(ns.RefreshDungeonWindow, ns) end
        if hub and hub.page == "instances" and hub:IsShown() and not hub._portraitRedraw then
          hub._portraitRedraw = true
          C_Timer.After(0.3, function() hub._portraitRedraw = false; if hub.page == "instances" and hub:IsShown() then ns:ShowHub("instances") end end)
        end
      elseif b.t > 2.5 then
        displayCache()[b.npc] = 0
        portraitBusy = false
      end
    end)
  end
  portraitTicker:Show()
end
-- Pose le portrait d'un boss (ou l'icône de repli en attendant)
local function setBossPortrait(tex, npc, fallback)
  local id = npc and displayCache()[npc]
  if ns.isNum(id) and id > 0 and SetPortraitTextureFromCreatureDisplayID then
    local ok = pcall(SetPortraitTextureFromCreatureDisplayID, tex, id)
    if ok then pcall(tex.SetTexCoord, tex, 0, 1, 0, 1); return true end
  end
  tex:SetTexture(fallback or "Interface\\Icons\\INV_Misc_Bone_Skull_02")
  pcall(tex.SetTexCoord, tex, 0.07, 0.93, 0.07, 0.93)
  if npc and id == nil then
    local queued = false
    for _, x in ipairs(portraitQueue) do if x == npc then queued = true end end
    if not queued and not (portraitBusy and portraitBusy.npc == npc) then portraitQueue[#portraitQueue + 1] = npc end
    resolveNextPortrait()
  end
  return false
end

ns.SetBossPortrait = setBossPortrait

-- Indication « il y en a d'autres : molette » en bas d'une colonne
local HINTS = setmetatable({}, { __mode = "k" })
local function moreHint(v, key, x, w, shown, total, first)
  HINTS[v] = HINTS[v] or {}
  local h = HINTS[v][key]
  if not h then
    h = text(v, "GameFontHighlightSmall", 11, "medium"); h:SetJustifyH("CENTER")
    HINTS[v][key] = h
  end
  h:ClearAllPoints(); h:SetPoint("BOTTOMLEFT", v, "BOTTOMLEFT", x, 2); h:SetWidth(w)
  local before, after = first - 1, total - (first - 1) - shown
  if before <= 0 and after <= 0 then h:Hide() return end
  h:SetText(string.format("%s%d–%d sur %d  ·  molette pour %s", "", first, first + shown - 1, total,
    (after > 0 and before > 0) and "défiler" or (after > 0 and "voir la suite" or "remonter")))
  h:SetTextColor(rgb(accent())); h:Show()
end
local function hideHints(v) for _, h in pairs(HINTS[v] or {}) do h:Hide() end end

local function buildInstView(f)
  local v = CreateFrame("Frame", nil, f.body)
  v:SetPoint("TOPLEFT", f.body, "TOPLEFT", 0, LIST_TOP)
  v:SetPoint("BOTTOMRIGHT", f.body, "BOTTOMRIGHT", 0, 0)
  v:EnableMouseWheel(true)
  v.cards, v.bossRows, v.loot = {}, {}, {}
  v:SetScript("OnMouseWheel", function(self, delta)
    local x = GetCursorPosition and GetCursorPosition() or 0
    local sc = self:GetEffectiveScale() or 1
    local left = self:GetLeft() or 0
    local key = "instOff"
    if hub.instSel then key = (x / sc - left) < 262 and "bossOff" or "lootOff" end
    hub[key] = math.max(0, (hub[key] or 0) - delta)
    ns:ShowHub("instances")
  end)
  -- Bandeau de la fiche : illustration, portrait, nom du boss
  v.banner = CreateFrame("Frame", nil, v)
  v.banner.art = v.banner:CreateTexture(nil, "BACKGROUND"); v.banner.art:SetAllPoints()
  v.banner.shade = shade(v.banner, "ARTWORK", 0.85, 0.35); v.banner.shade:SetAllPoints()
  v.banner.ring = v.banner:CreateTexture(nil, "OVERLAY", nil, 1); v.banner.ring:SetSize(62, 62); v.banner.ring:SetPoint("LEFT", 12, 0)
  v.banner.ring:SetTexture(MEDIA .. "circle")
  v.banner.portrait = v.banner:CreateTexture(nil, "OVERLAY", nil, 2); v.banner.portrait:SetSize(56, 56); v.banner.portrait:SetPoint("CENTER", v.banner.ring, "CENTER")
  pcall(v.banner.portrait.SetMask, v.banner.portrait, "Interface\\CharacterFrame\\TempPortraitAlphaMask")
  v.banner.name = text(v.banner, "GameFontNormalLarge", 18, "bold"); v.banner.name:SetPoint("TOPLEFT", v.banner.ring, "TOPRIGHT", 12, -10)
  v.banner.sub = text(v.banner, "GameFontHighlightSmall", 12); v.banner.sub:SetPoint("TOPLEFT", v.banner.name, "BOTTOMLEFT", 0, -6)
  edge(v.banner, skin().border)
  v.bossHead = text(v, "GameFontNormal", 14, "bold"); v.bossHead:SetPoint("TOPLEFT", 4, -2)
  v.questRows = {}
  v.qinfo = text(v, "GameFontHighlight", 12); v.qinfo:SetJustifyV("TOP"); pcall(v.qinfo.SetSpacing, v.qinfo, 3)
  v.empty = text(v, "GameFontHighlight", 13); v.empty:SetPoint("TOPLEFT", 274, -110)
  v:Hide()
  return v
end

local function instCard(v, i)
  local c = v.cards[i]
  if c then return c end
  c = CreateFrame("Button", nil, v)
  -- Façon journal des donjons : l'illustration sur toute la carte, le nom en grand sur un bandeau sombre,
  -- les quêtes de ton camp en haut à droite (coche verte : toutes rendues), le niveau en bas à gauche
  c.art = c:CreateTexture(nil, "BACKGROUND"); c.art:SetAllPoints()
  c.shade = shade(c, "ARTWORK", 0, 0.6); c.shade:SetPoint("BOTTOMLEFT"); c.shade:SetPoint("BOTTOMRIGHT"); c.shade:SetHeight(40)
  c.band = shade(c, "ARTWORK", 0.85, 0.2); c.band:SetPoint("TOPLEFT"); c.band:SetPoint("TOPRIGHT"); c.band:SetHeight(48)
  c.name = text(c, "GameFontNormalLarge", 20, "bold"); c.name:SetPoint("TOPLEFT", 14, -12); c.name:SetPoint("RIGHT", c, "RIGHT", -140, 0)
  c.name:SetJustifyH("LEFT"); pcall(c.name.SetWordWrap, c.name, false)
  c.tag = text(c, "GameFontHighlight", 13, "medium"); c.tag:SetPoint("TOPRIGHT", -14, -15); c.tag:SetJustifyH("RIGHT")
  c.crest = c:CreateTexture(nil, "OVERLAY", nil, 2); c.crest:SetSize(20, 20); c.crest:SetPoint("RIGHT", c.tag, "LEFT", -4, 0)
  c.tick = c:CreateTexture(nil, "OVERLAY", nil, 3); c.tick:SetSize(18, 18); c.tick:SetTexture(INST_ICON.questDone)
  c.lvl = text(c, "GameFontHighlight", 13, "medium"); c.lvl:SetPoint("BOTTOMLEFT", 14, 10)
  c.ups = text(c, "GameFontHighlightSmall", 12, "medium"); c.ups:SetPoint("BOTTOMRIGHT", -14, 10); c.ups:SetJustifyH("RIGHT")
  c.line = c:CreateTexture(nil, "OVERLAY", nil, 4); c.line:SetPoint("BOTTOMLEFT", 1, 1); c.line:SetPoint("BOTTOMRIGHT", -1, 1); c.line:SetHeight(2)
  for _, t in ipairs({ c.name, c.tag, c.lvl, c.ups }) do pcall(t.SetShadowOffset, t, 1, -1); pcall(t.SetShadowColor, t, 0, 0, 0, 1) end
  c:SetScript("OnEnter", function(self)
    edge(self, accent(), 1)
    if not self.info then return end
    local x = self.info
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    ns.TrAdd(GameTooltip, x.name, 1, 0.86, 0.45)
    ns.TrAdd(GameTooltip, string.format("%s · niveau %s · %d joueurs", x.raid and "Raid" or "Donjon", x.min == x.max and tostring(x.min) or (x.min .. "-" .. x.max), x.size), 0.85, 0.88, 0.92)
    ns.TrAdd(GameTooltip, string.format("%d objets · %d améliorations pour toi", x.count, x.ups), 0.85, 0.88, 0.92)
    local qn, qd = ns:InstanceQuestCount(x.zid)
    if qn > 0 then ns.TrAdd(GameTooltip, string.format("%d quêtes pour ton camp · %d rendues", qn, qd), 0.85, 0.88, 0.92) end
    if not x.open then ns.TrAdd(GameTooltip, "Ouverture : " .. ns.OpenDateText(x.date), 1, 0.6, 0.25) end
    ns.TrAdd(GameTooltip, "Clic : boss, butin et quêtes", 0.6, 0.6, 0.6)
    GameTooltip:Show()
  end)
  c:SetScript("OnLeave", function(self) edge(self, skin().border, 1); GameTooltip:Hide() end)
  c:SetScript("OnClick", function(self)
    if not self.zid then return end
    hub.instSel = self.zid; hub.instTab = "boss"; hub.instBoss = false; hub.instQuest = false; hub.bossOff, hub.lootOff = 0, 0
    resetScroll(); ns:ShowHub("instances")
  end)
  v.cards[i] = c
  return c
end

local function bossRow(v, i)
  local r = v.bossRows[i]
  if r then return r end
  r = CreateFrame("Button", nil, v)
  r.bg = r:CreateTexture(nil, "BACKGROUND"); r.bg:SetAllPoints()
  r.bar = r:CreateTexture(nil, "ARTWORK"); r.bar:SetPoint("TOPLEFT"); r.bar:SetPoint("BOTTOMLEFT"); r.bar:SetWidth(3)
  r.ring = r:CreateTexture(nil, "ARTWORK", nil, 1); r.ring:SetTexture(MEDIA .. "circle"); r.ring:SetSize(40, 40); r.ring:SetPoint("LEFT", 10, 0)
  r.icon = r:CreateTexture(nil, "ARTWORK", nil, 2); r.icon:SetSize(36, 36); r.icon:SetPoint("CENTER", r.ring, "CENTER")
  pcall(r.icon.SetMask, r.icon, "Interface\\CharacterFrame\\TempPortraitAlphaMask")
  r.name = text(r, "GameFontHighlight", 13, "medium"); r.name:SetPoint("TOPLEFT", r.ring, "TOPRIGHT", 10, -3); r.name:SetPoint("RIGHT", r, "RIGHT", -8, 0)
  r.sub = text(r, "GameFontHighlightSmall", 11); r.sub:SetPoint("TOPLEFT", r.name, "BOTTOMLEFT", 0, -3)
  r:SetScript("OnEnter", function(self) if not self.sel then pcall(self.bg.SetColorTexture, self.bg, rgb(skin().hover)) end end)
  r:SetScript("OnLeave", function(self) if not self.sel then pcall(self.bg.SetColorTexture, self.bg, rgb(skin().row)) end end)
  r:SetScript("OnClick", function(self) hub.instBoss = self.npc; hub.lootOff = 0; ns:ShowHub("instances") end)
  v.bossRows[i] = r
  return r
end

local function lootCell(v, i)
  local c = v.loot[i]
  if c then return c end
  c = CreateFrame("Button", nil, v)
  c:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  c.bg = c:CreateTexture(nil, "BACKGROUND"); c.bg:SetAllPoints()
  c.qb = c:CreateTexture(nil, "ARTWORK"); c.qb:SetSize(38, 38); c.qb:SetPoint("LEFT", 6, 0)
  c.icon = c:CreateTexture(nil, "ARTWORK", nil, 1); c.icon:SetSize(34, 34); c.icon:SetPoint("CENTER", c.qb, "CENTER")
  pcall(c.icon.SetTexCoord, c.icon, 0.07, 0.93, 0.07, 0.93)
  c.name = text(c, "GameFontHighlight", 13, "medium"); c.name:SetPoint("TOPLEFT", c.qb, "TOPRIGHT", 10, -3); c.name:SetPoint("RIGHT", c, "RIGHT", -62, 0)
  pcall(c.name.SetWordWrap, c.name, false)
  c.sub = text(c, "GameFontHighlightSmall", 11); c.sub:SetPoint("TOPLEFT", c.name, "BOTTOMLEFT", 0, -3); c.sub:SetPoint("RIGHT", c, "RIGHT", -62, 0)
  pcall(c.sub.SetWordWrap, c.sub, false)
  c.gain = text(c, "GameFontHighlight", 13, "bold"); c.gain:SetPoint("RIGHT", -10, 0); c.gain:SetJustifyH("RIGHT")
  c:SetScript("OnEnter", function(self)
    pcall(self.bg.SetColorTexture, self.bg, rgb(skin().hover))
    if not self.data then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    pcall(GameTooltip.SetHyperlink, GameTooltip, "item:" .. self.data.id)
    ns.TrAdd(GameTooltip, "Ctrl + clic : essayer · Maj + clic : lien · clic droit : liste de souhaits", 0.6, 0.6, 0.6, true)
    GameTooltip:Show()
  end)
  c:SetScript("OnLeave", function(self) pcall(self.bg.SetColorTexture, self.bg, rgb(skin().row)); GameTooltip:Hide() end)
  c:SetScript("OnClick", function(self, button) rowOnClick(self, button) end)
  v.loot[i] = c
  return c
end

-- Vue « cartes » : une carte illustrée par instance
local function drawInstCards(v, list)
  hideHints(v)
  for _, r in ipairs(v.questRows) do r:Hide() end
  v.qinfo:Hide()
  for _, c in ipairs(v.cards) do c:Hide() end
  for _, r in ipairs(v.bossRows) do r:Hide() end
  for _, c in ipairs(v.loot) do c:Hide() end
  v.banner:Hide(); v.bossHead:Hide(); v.empty:Hide()
  local W = v:GetWidth(); if not (ns.isNum(W) and W > 100) then W = BODY_W end
  local H = v:GetHeight(); if not (ns.isNum(H) and H > 100) then H = 440 end
  H = H - 20 -- place pour l'indication de défilement
  -- Trois rangées de deux cartes par page, assez hautes pour voir l'illustration
  local gap = 12
  local ch = math.max(104, math.min(168, math.floor((H + gap) / 3) - gap))
  local cw = math.floor((W - gap - 8) / 2)
  local crest = factionCrest()
  local perPage = math.max(2, math.floor((H + gap) / (ch + gap)) * 2)
  local maxOff = math.max(0, math.ceil((#list - perPage) / 2))
  hub.instOff = math.min(hub.instOff or 0, maxOff)
  local first = (hub.instOff or 0) * 2 + 1
  local lvl = UnitLevel("player") or 60
  local n = 0
  for i = first, math.min(#list, first + perPage - 1) do
    local x = list[i]
    n = n + 1
    local c = instCard(v, n)
    local col, row = (n - 1) % 2, math.floor((n - 1) / 2)
    c:ClearAllPoints(); c:SetSize(cw, ch); c:SetPoint("TOPLEFT", v, "TOPLEFT", col * (cw + gap), -row * (ch + gap))
    c.zid, c.info = x.zid, x
    setInstArt(c.art, x.zid, cw, ch)
    c.name:SetText(x.name); c.name:SetTextColor(1, 0.82, 0.3)
    -- Quêtes de ton camp : « 4/6 quêtes » (rendues / total), « 3 quêtes » si aucune n'est rendue
    local qn, qd = ns:InstanceQuestCount(x.zid)
    local word = qn > 1 and "quêtes" or "quête"
    c.tag:SetText(qn > 0 and ((qd > 0 and (qd .. "/" .. qn) or tostring(qn)) .. " " .. word) or "")
    c.tag:SetTextColor(0.92, 0.92, 0.92)
    c.crest:SetShown(qn > 0 and crest ~= nil)
    if crest then c.crest:SetTexture(crest) end
    c.tick:ClearAllPoints(); c.tick:SetPoint("RIGHT", c.crest:IsShown() and c.crest or c.tag, "LEFT", -4, 0)
    c.tick:SetShown(qn > 0 and qd >= qn)
    local forMe = x.open and lvl >= x.min - 2 and lvl <= x.max + 2
    c.lvl:SetText("niv. " .. (x.min == x.max and tostring(x.min) or (x.min .. "-" .. x.max))
      .. (x.raid and (" · Raid · " .. x.size .. " joueurs") or ""))
    c.lvl:SetTextColor(forMe and 0.55 or 0.92, forMe and 1 or 0.92, forMe and 0.6 or 0.92)
    local a = accent()
    pcall(c.line.SetColorTexture, c.line, a[1], a[2], a[3], 0.85)
    if not x.open then c.ups:SetText(ns.OpenDateText(x.date)); c.ups:SetTextColor(1, 0.6, 0.25)
    elseif x.ups > 0 then c.ups:SetText(string.format("%d amélioration%s · max +%.0f", x.ups, x.ups > 1 and "s" or "", x.best)); c.ups:SetTextColor(0.35, 1, 0.45)
    else c.ups:SetText(x.count .. (x.count > 1 and " objets" or " objet")); c.ups:SetTextColor(0.8, 0.82, 0.86) end
    edge(c, skin().border)
    c:Show()
  end
  moreHint(v, "cards", 0, W, n, #list, first)
  if #list == 0 then v.empty:ClearAllPoints(); v.empty:SetPoint("TOPLEFT", 4, -8); v.empty:SetText("Aucune instance."); v.empty:Show() end
  v:Show()
end

-- Vue « boss » : liste des boss à gauche, bandeau et butin en deux colonnes à droite
local function drawInstBosses(v, zid, bosses, keep)
  hideHints(v)
  for _, r in ipairs(v.questRows) do r:Hide() end
  v.qinfo:Hide()
  for _, c in ipairs(v.cards) do c:Hide() end
  for _, r in ipairs(v.bossRows) do r:Hide() end
  for _, c in ipairs(v.loot) do c:Hide() end
  v.empty:Hide()
  local W = v:GetWidth(); if not (ns.isNum(W) and W > 100) then W = BODY_W end
  local H = v:GetHeight(); if not (ns.isNum(H) and H > 100) then H = 440 end
  H = H - 20 -- place pour l'indication de défilement
  local LW, RX = 250, 262
  local s = skin()
  v.bossHead:SetText("Boss"); v.bossHead:SetTextColor(rgb(s.text)); v.bossHead:Show()
  local sel
  for _, g in ipairs(bosses) do if g.npc == hub.instBoss then sel = g end end
  sel = sel or bosses[1]
  local rh = 54
  local perPage = math.max(1, math.floor((H - 26) / (rh + 4)))
  hub.bossOff = math.min(hub.bossOff or 0, math.max(0, #bosses - perPage))
  local n = 0
  for i = (hub.bossOff or 0) + 1, math.min(#bosses, (hub.bossOff or 0) + perPage) do
    local g = bosses[i]
    n = n + 1
    local r = bossRow(v, n)
    r:ClearAllPoints(); r:SetSize(LW, rh); r:SetPoint("TOPLEFT", v, "TOPLEFT", 0, -26 - (n - 1) * (rh + 4))
    r.npc, r.sel = g.npc, g == sel
    local ups, bestX = 0, nil
    for _, x in ipairs(g.items) do
      if x.wear and x.gain > 0.05 then ups = ups + 1 end
      if not bestX or (x.wear and x.gain > (bestX.gain or 0)) or (bestX.d.ilvl or 0) < (x.d.ilvl or 0) and not (bestX.wear and bestX.gain > 0.05) then bestX = x end
    end
    setBossPortrait(r.icon, g.npc, bestX and itemIcon(bestX.d.id) or nil)
    pcall(r.ring.SetVertexColor, r.ring, rgb(r.sel and accent() or s.border))
    r.name:SetText(g.name); r.name:SetTextColor(rgb(r.sel and accent() or s.text))
    r.sub:SetText(string.format("%d objet%s%s", #g.items, #g.items > 1 and "s" or "", ups > 0 and string.format(" · |cff59ff70%d pour toi|r", ups) or ""))
    r.sub:SetTextColor(rgb(s.muted))
    pcall(r.bg.SetColorTexture, r.bg, rgb(r.sel and s.hover or s.row))
    pcall(r.bar.SetColorTexture, r.bar, rgb(accent())); r.bar:SetShown(r.sel)
    r:Show()
  end
  moreHint(v, "left", 0, LW, n, #bosses, (hub.bossOff or 0) + 1)
  -- Bandeau
  local b = v.banner
  b:ClearAllPoints(); b:SetPoint("TOPLEFT", v, "TOPLEFT", RX, 0); b:SetSize(W - RX, 82)
  setInstArt(b.art, zid, W - RX, 82)
  edge(b, s.border)
  if not sel then
    b:Hide(); v.empty:SetText("Aucun boss connu ici."); v.empty:Show(); v:Show(); return
  end
  local items = keep(sel.items)
  table.sort(items, function(a, c)
    local ga, gc = a.wear and a.gain > 0.05, c.wear and c.gain > 0.05
    if ga ~= gc then return ga end
    if ga and a.gain ~= c.gain then return a.gain > c.gain end
    if (a.wear and true or false) ~= (c.wear and true or false) then return a.wear and true or false end
    return (a.d.ilvl or 0) > (c.d.ilvl or 0)
  end)
  local top = items[1] or sel.items[1]
  setBossPortrait(b.portrait, sel.npc, top and itemIcon(top.d.id) or nil)
  pcall(b.ring.SetVertexColor, b.ring, rgb(accent()))
  b.name:SetText(sel.name); b.name:SetTextColor(1, 0.86, 0.45)
  local ups = 0
  for _, x in ipairs(sel.items) do if x.wear and x.gain > 0.05 then ups = ups + 1 end end
  b.sub:SetText(string.format("%d objet%s%s", #sel.items, #sel.items > 1 and "s" or "", ups > 0 and string.format("  ·  |cff59ff70%d amélioration%s pour toi|r", ups, ups > 1 and "s" or "") or "  ·  rien pour ta spé"))
  b.sub:SetTextColor(0.85, 0.88, 0.92)
  b:Show()
  -- Butin en deux colonnes
  local gap, chh = 8, 50
  local cw = math.floor((W - RX - gap) / 2)
  local rowsVis = math.max(1, math.floor((H - 94 + gap) / (chh + gap)))
  local perPage = rowsVis * 2
  hub.lootOff = math.min(hub.lootOff or 0, math.max(0, math.ceil((#items - perPage) / 2)))
  local first = (hub.lootOff or 0) * 2 + 1
  n = 0
  for i = first, math.min(#items, first + perPage - 1) do
    local x = items[i]
    n = n + 1
    local c = lootCell(v, n)
    local col, row = (n - 1) % 2, math.floor((n - 1) / 2)
    c:ClearAllPoints(); c:SetSize(cw, chh); c:SetPoint("TOPLEFT", v, "TOPLEFT", RX + col * (cw + gap), -94 - row * (chh + gap))
    c.data = { id = x.d.id }
    local name, q = itemName(x.d.id)
    local qc = QCOLOR[q or x.d.q or 1] or QCOLOR[1]
    c.icon:SetTexture(itemIcon(x.d.id))
    pcall(c.qb.SetColorTexture, c.qb, qc[1], qc[2], qc[3], 0.9)
    c.name:SetText(name); c.name:SetTextColor(qc[1], qc[2], qc[3])
    local slotTxt = x.d.loc and _G[x.d.loc] or nil
    local sub
    if C_Item and C_Item.GetItemInfoInstant then
      local ok, _, _, subType = pcall(C_Item.GetItemInfoInstant, x.d.id)
      if ok and ns.isStr(subType) and subType ~= "" and subType ~= slotTxt then sub = subType end
    end
    local parts = {}
    if ns.isStr(slotTxt) then parts[#parts + 1] = slotTxt end
    if sub then parts[#parts + 1] = sub end
    parts[#parts + 1] = "iLvl " .. (x.d.ilvl or 0)
    local subLine = table.concat(parts, ", ")
    if not x.wear then subLine = subLine .. " · |cff999999autre classe|r"
    elseif not ns:IsOpen(x.d) then subLine = subLine .. " · |cffff8000" .. ns.OpenDateText(x.d) .. "|r" end
    c.sub:SetText(subLine); c.sub:SetTextColor(rgb(s.muted))
    if x.wear and x.gain > 0.05 then c.gain:SetText(string.format("+%.0f %%", x.pct)); c.gain:SetTextColor(0.35, 1, 0.45); c.gain:Show() else c.gain:Hide() end
    pcall(c.bg.SetColorTexture, c.bg, rgb(s.row))
    c:Show()
  end
  moreHint(v, "right", RX, W - RX, n, #items, first)
  if #items == 0 then v.empty:ClearAllPoints(); v.empty:SetPoint("TOPLEFT", v, "TOPLEFT", RX + 4, -100); v.empty:SetText(hub.instMine and "Rien chez ce boss n'améliore ta spé." or "Aucun objet connu."); v.empty:Show() end
  v:Show()
end


-- Vue « quêtes » : liste à gauche (état, niveau, qui la donne), détail et récompenses à droite
local QSTATE = {
  log = { "Dans ton journal", { 1, 0.82, 0 }, "Interface\\GossipFrame\\ActiveQuestIcon" },
  ok = { "À prendre", { 0.35, 1, 0.45 }, "Interface\\GossipFrame\\AvailableQuestIcon" },
  pre = { "Quête préalable à faire", { 1, 0.6, 0.25 }, "Interface\\GossipFrame\\AvailableQuestIcon" },
  low = { "Niveau trop bas", { 1, 0.4, 0.4 }, "Interface\\GossipFrame\\AvailableQuestIcon" },
  done = { "Rendue", { 0.55, 0.58, 0.62 }, "Interface\\RaidFrame\\ReadyCheck-Ready" },
}
local function questRow(v, i)
  local r = v.questRows[i]
  if r then return r end
  r = CreateFrame("Button", nil, v)
  r.bg = r:CreateTexture(nil, "BACKGROUND"); r.bg:SetAllPoints()
  r.bar = r:CreateTexture(nil, "ARTWORK"); r.bar:SetPoint("TOPLEFT"); r.bar:SetPoint("BOTTOMLEFT"); r.bar:SetWidth(3)
  r.icon = r:CreateTexture(nil, "ARTWORK", nil, 1); r.icon:SetSize(18, 18); r.icon:SetPoint("LEFT", 10, 0)
  r.name = text(r, "GameFontHighlight", 12, "medium"); r.name:SetPoint("TOPLEFT", r.icon, "TOPRIGHT", 8, 4); r.name:SetPoint("RIGHT", r, "RIGHT", -8, 0)
  pcall(r.name.SetWordWrap, r.name, false)
  r.sub = text(r, "GameFontHighlightSmall", 11); r.sub:SetPoint("TOPLEFT", r.name, "BOTTOMLEFT", 0, -2); r.sub:SetPoint("RIGHT", r, "RIGHT", -8, 0)
  pcall(r.sub.SetWordWrap, r.sub, false)
  r:SetScript("OnEnter", function(self) if not self.sel then pcall(self.bg.SetColorTexture, self.bg, rgb(skin().hover)) end end)
  r:SetScript("OnLeave", function(self) if not self.sel then pcall(self.bg.SetColorTexture, self.bg, rgb(skin().row)) end end)
  r:SetScript("OnClick", function(self) hub.instQuest = self.qid; hub.lootOff = 0; ns:ShowHub("instances") end)
  v.questRows[i] = r
  return r
end

local function drawInstQuests(v, zid, quests, keep)
  hideHints(v)
  for _, c in ipairs(v.cards) do c:Hide() end
  for _, r in ipairs(v.bossRows) do r:Hide() end
  for _, r in ipairs(v.questRows) do r:Hide() end
  for _, c in ipairs(v.loot) do c:Hide() end
  v.empty:Hide(); v.qinfo:Hide()
  local W = v:GetWidth(); if not (ns.isNum(W) and W > 100) then W = BODY_W end
  local H = v:GetHeight(); if not (ns.isNum(H) and H > 100) then H = 440 end
  H = H - 20 -- place pour l'indication de défilement
  local LW, RX = 250, 262
  local s = skin()
  local done = 0
  for _, q in ipairs(quests) do if q.done then done = done + 1 end end
  v.bossHead:SetText(string.format("Quêtes  |cff9a9a9a%d/%d rendues|r", done, #quests)); v.bossHead:SetTextColor(rgb(s.text)); v.bossHead:Show()
  local sel
  for _, q in ipairs(quests) do if q.qid == hub.instQuest then sel = q end end
  sel = sel or quests[1]
  local rh = 40
  local perPage = math.max(1, math.floor((H - 26) / (rh + 3)))
  hub.bossOff = math.min(hub.bossOff or 0, math.max(0, #quests - perPage))
  local n = 0
  for i = (hub.bossOff or 0) + 1, math.min(#quests, (hub.bossOff or 0) + perPage) do
    local q = quests[i]
    n = n + 1
    local r = questRow(v, n)
    r:ClearAllPoints(); r:SetSize(LW, rh); r:SetPoint("TOPLEFT", v, "TOPLEFT", 0, -26 - (n - 1) * (rh + 3))
    r.qid, r.sel = q.qid, q == sel
    local st = QSTATE[q.state] or QSTATE.ok
    r.icon:SetTexture(st[3]); pcall(r.icon.SetDesaturated, r.icon, q.state == "low" or q.state == "pre")
    r.name:SetText(q.name); r.name:SetTextColor(rgb(r.sel and accent() or (q.done and s.muted or s.text)))
    local ups = 0
    for _, x in ipairs(q.items or {}) do if x.wear and x.gain > 0.05 then ups = ups + 1 end end
    r.sub:SetText(string.format("%sniv. %d|r%s%s%s", q.state == "low" and "|cffff6666" or "", q.level or 0,
      (q.chain and q.step) and string.format("  ·  étape %d/%d", q.step, #q.chain) or "",
      q.npcName and ("  ·  " .. q.npcName) or "", ups > 0 and "  ·  |cff59ff70récompense pour toi|r" or ""))
    r.sub:SetTextColor(rgb(s.muted))
    pcall(r.bg.SetColorTexture, r.bg, rgb(r.sel and s.hover or s.row))
    pcall(r.bar.SetColorTexture, r.bar, rgb(accent())); r.bar:SetShown(r.sel)
    r:Show()
  end
  moreHint(v, "left", 0, LW, n, #quests, (hub.bossOff or 0) + 1)
  local b = v.banner
  b:ClearAllPoints(); b:SetPoint("TOPLEFT", v, "TOPLEFT", RX, 0); b:SetSize(W - RX, 82)
  setInstArt(b.art, zid, W - RX, 82)
  edge(b, s.border)
  if not sel then
    b:Hide(); v.empty:ClearAllPoints(); v.empty:SetPoint("TOPLEFT", v, "TOPLEFT", 4, -30)
    v.empty:SetText("Aucune quête connue pour cette instance."); v.empty:Show(); v:Show(); return
  end
  local st = QSTATE[sel.state] or QSTATE.ok
  b.portrait:SetTexture(st[3]); pcall(b.portrait.SetTexCoord, b.portrait, 0, 1, 0, 1)
  pcall(b.ring.SetVertexColor, b.ring, rgb(st[2]))
  b.name:SetText(sel.name); b.name:SetTextColor(1, 0.86, 0.45)
  b.sub:SetText(string.format("|cff%02x%02x%02x%s|r  ·  niveau %d%s", math.floor(st[2][1] * 255), math.floor(st[2][2] * 255), math.floor(st[2][3] * 255), st[1], sel.level or 0,
    (sel.req or 0) > 0 and ("  ·  requis " .. sel.req) or ""))
  b.sub:SetTextColor(0.85, 0.88, 0.92)
  b:Show()
  -- Détail : qui la donne, préalables, objectif
  local lines = {}
  if sel.npcName then
    local z = sel.npcZone and ns.ZoneName and ns.ZoneName(sel.npcZone)
    lines[#lines + 1] = "|cff9a9a9aDonnée par|r  " .. sel.npcName .. (z and ("  (" .. z .. ")") or "")
  end
  if sel.preNames and #sel.preNames > 0 then
    local t = {}
    for _, p in ipairs(sel.preNames) do t[#t + 1] = (p.done and "|cff59ff70" or "|cffff9a40") .. p.name .. "|r" end
    lines[#lines + 1] = "|cff9a9a9aAvant|r  " .. table.concat(t, ", ")
  end
  if sel.chain and sel.step then
    local done = 0
    for _, c in ipairs(sel.chain) do if c.done then done = done + 1 end end
    local t = {}
    for _, c in ipairs(sel.chain) do
      t[#t + 1] = (c.cur and "|cffffd100► " or (c.done and "|cff59ff70✓ " or "|cff8a8f98")) .. c.name .. "|r"
    end
    lines[#lines + 1] = string.format("|cff9a9a9aSuite de quêtes|r  étape %d sur %d  ·  %d faite%s", sel.step, #sel.chain, done, done > 1 and "s" or "")
    lines[#lines + 1] = table.concat(t, "  ›  ")
  end
  if ns.isStr(sel.obj) and sel.obj ~= "" then lines[#lines + 1] = "|cff9a9a9aObjectif|r  " .. sel.obj end
  v.qinfo:ClearAllPoints(); v.qinfo:SetPoint("TOPLEFT", v, "TOPLEFT", RX + 4, -94); v.qinfo:SetWidth(W - RX - 8)
  v.qinfo:SetText(table.concat(lines, "\n")); v.qinfo:SetTextColor(rgb(s.text)); v.qinfo:Show()
  local th = v.qinfo:GetStringHeight(); th = (ns.isNum(th) and th > 0) and th or (#lines * 16)
  -- Récompenses
  local items = keep(sel.items or {})
  local y0 = 94 + th + 14
  local gap, chh = 8, 50
  local cw = math.floor((W - RX - gap) / 2)
  local rowsVis = math.max(1, math.floor((H - y0 + gap) / (chh + gap)))
  n = 0
  for i = 1, math.min(#items, rowsVis * 2) do
    local x = items[i]
    n = n + 1
    local c = lootCell(v, n)
    local col, row = (n - 1) % 2, math.floor((n - 1) / 2)
    c:ClearAllPoints(); c:SetSize(cw, chh); c:SetPoint("TOPLEFT", v, "TOPLEFT", RX + col * (cw + gap), -y0 - row * (chh + gap))
    c.data = { id = x.d.id }
    local name, q = itemName(x.d.id)
    local qc = QCOLOR[q or x.d.q or 1] or QCOLOR[1]
    c.icon:SetTexture(itemIcon(x.d.id)); pcall(c.qb.SetColorTexture, c.qb, qc[1], qc[2], qc[3], 0.9)
    c.name:SetText(name); c.name:SetTextColor(qc[1], qc[2], qc[3])
    local slotTxt = x.d.loc and _G[x.d.loc] or nil
    c.sub:SetText((ns.isStr(slotTxt) and (slotTxt .. ", ") or "") .. "iLvl " .. (x.d.ilvl or 0) .. (x.wear and "" or " · |cff999999autre classe|r"))
    c.sub:SetTextColor(rgb(s.muted))
    if x.wear and x.gain > 0.05 then c.gain:SetText(string.format("+%.0f %%", x.pct)); c.gain:SetTextColor(0.35, 1, 0.45); c.gain:Show() else c.gain:Hide() end
    pcall(c.bg.SetColorTexture, c.bg, rgb(s.row))
    c:Show()
  end
  if #items == 0 then
    v.empty:ClearAllPoints(); v.empty:SetPoint("TOPLEFT", v, "TOPLEFT", RX + 4, -y0)
    v.empty:SetText("|cff9a9a9aPas de récompense d'équipement connue.|r"); v.empty:Show()
  end
  v:Show()
end

PAGE_FUNCS.instances = function()
  clearToolbar()
  if hub.instSel then
    -- Fiche d'une instance, façon journal des donjons : onglets Boss / Quêtes / Butin, boss choisi à gauche de son butin
    local zid = hub.instSel
    local info = ns.INSTANCE_INFO[zid]
    local groups = ns:InstanceContent(zid)
    local bosses, quests = {}, {}
    for _, g in ipairs(groups) do if g.kind == "boss" then bosses[#bosses + 1] = g else quests[#quests + 1] = g end end
    -- Boss d'abord (plus gros butin en tête), monstres sans nom à la fin
    local function upCount(items) local n = 0 for _, x in ipairs(items) do if x.wear and x.gain > 0.05 then n = n + 1 end end return n end
    hub.pageTitle:SetText(ns.InstanceName(zid))
    local lvl = info and (info[1] == info[2] and tostring(info[1]) or (info[1] .. "-" .. info[2])) or "?"
    local open = true
    for _, x in ipairs(ns:InstanceList()) do if x.zid == zid then open = x.open; if not x.open then lvl = lvl .. " · " .. ns.OpenDateText(x.date) end end end
    hub.pageSub:SetText(string.format("%s · niveau %s · %d joueurs · %d boss · %d quêtes. En vert : ce qui t'améliore pour ta spé.",
      ns.IsRaidInstance(zid) and "Raid" or "Donjon", lvl, info and info[3] or 5, #bosses, math.max(#quests, (ns:InstanceQuestCount(zid)))))
    toolButton(1, "← Instances", 90, function() hub.instSel = false; hub.instBoss = false; resetScroll(); ns:ShowHub("instances") end)
    local tabs = { { "boss", "Boss (" .. #bosses .. ")" }, { "quests", "Quêtes (" .. math.max(#quests, (ns:InstanceQuestCount(zid))) .. ")" }, { "loot", "Tout le butin" } }
    for i, t in ipairs(tabs) do
      toolButton(i + 1, t[2], 80, function() hub.instTab = t[1]; hub.instBoss = false; hub.instQuest = false; hub.bossOff, hub.lootOff = 0, 0; resetScroll(); ns:ShowHub("instances") end, hub.instTab == t[1])
    end
    toolButton(#tabs + 2, "Pour moi", 70, function() hub.instMine = not hub.instMine; ns:ShowHub("instances") end, hub.instMine)
    local function keep(items)
      if not hub.instMine then return items end
      local f = {}
      for _, x in ipairs(items) do if x.wear and x.gain > 0.05 then f[#f + 1] = x end end
      return f
    end
    local list = {}
    if hub.instTab == "quests" then
      hub.scroll:Hide()
      for _, r in ipairs(hub.rows) do r:Hide() end
      hub.instView = hub.instView or buildInstView(hub)
      drawInstQuests(hub.instView, zid, ns:InstanceQuests(zid), keep)
      do return end
      for _, q in ipairs(quests) do
        local items = keep(q.items)
        if #items > 0 or not hub.instMine then
          local inLog = C_QuestLog and C_QuestLog.GetLogIndexForQuestID and C_QuestLog.GetLogIndexForQuestID(q.qid)
          list[#list + 1] = { header = q.name .. (q.done and "  ·  faite" or (inLog and "  ·  dans ton journal" or "")), count = #items }
          itemEntries(list, items, 12, "Récompense · ")
        end
      end
    elseif hub.instTab == "loot" then
      local all = {}
      for _, g in ipairs(groups) do for _, x in ipairs(keep(g.items)) do x.from = g.name; all[#all + 1] = x end end
      table.sort(all, function(a, b)
        if a.wear ~= b.wear then return a.wear end
        if a.gain ~= b.gain then return a.gain > b.gain end
        return a.d.ilvl > b.d.ilvl
      end)
      for i, x in ipairs(all) do
        if i > 200 then break end
        itemEntries(list, { x }, 1, x.from .. " · ")
      end
    elseif (hub.instTab or "boss") == "boss" then
      hub.scroll:Hide()
      for _, r in ipairs(hub.rows) do r:Hide() end
      hub.instView = hub.instView or buildInstView(hub)
      drawInstBosses(hub.instView, zid, bosses, keep)
      return
    elseif hub.instBoss then
      -- Butin d'un boss
      for _, g in ipairs(bosses) do
        if g.npc == hub.instBoss then
          list[#list + 1] = { title = "← Tous les boss", quality = 1, icon = "Interface\\Icons\\INV_Misc_Bone_Skull_02", sub = g.name,
            onClick = function() hub.instBoss = false; resetScroll(); ns:ShowHub("instances") end }
          list[#list + 1] = { header = g.name, count = #keep(g.items) }
          itemEntries(list, keep(g.items), 60)
        end
      end
    else
      -- Liste des boss : nombre d'objets, améliorations, meilleur gain
      for _, g in ipairs(bosses) do
        local ups, best = upCount(g.items), 0
        for _, x in ipairs(g.items) do if x.wear and x.gain > best then best = x.gain end end
        if ups > 0 or not hub.instMine then
          list[#list + 1] = { key = "boss:" .. g.npc, title = g.name, quality = 1, icon = "Interface\\Icons\\INV_Misc_Bone_Skull_02",
            titleColor = ups > 0 and { 0.3, 1, 0.4 } or nil,
            sub = string.format("%d objet%s · %d pour toi", #g.items, #g.items > 1 and "s" or "", ups),
            right = ups > 0 and string.format("+%.1f", best) or "", rightColor = { 0.12, 1, 0.2 },
            right2 = ups > 0 and "meilleur gain" or "",
            tip = "Clic : butin de ce boss",
            onClick = function() hub.instBoss = g.npc; resetScroll(); ns:ShowHub("instances") end }
        end
      end
    end
    showRows(list, hub.instMine and "Rien ici n'améliore ta spé." or "Aucun objet connu ici.")
    return
  end
  hub.pageTitle:SetText("Donjons et raids")
  hub.pageSub:SetText("Niveaux, ouverture et objets qui t'améliorent. Clic : butin par boss et quêtes.")
  local filters = { { "level", "À mon niveau" }, { "all", "Tous" }, { "d", "Donjons" }, { "r", "Raids" }, { "soon", "À venir" } }
  for i, f in ipairs(filters) do
    toolButton(i, f[2], 80, function() hub.instFilter = f[1]; hub.instOff = 0; resetScroll(); ns:ShowHub("instances") end, hub.instFilter == f[1])
  end
  local lvl = UnitLevel("player") or 60
  local list, cards = {}, {}
  local q = hub.query and ns.Fold(hub.query) or ""
  for _, x in ipairs(ns:InstanceList()) do
    local keep
    if hub.instFilter == "level" then keep = x.open and lvl >= x.min - 3 and lvl <= x.max + 3
    elseif hub.instFilter == "all" then keep = true
    elseif hub.instFilter == "d" then keep = not x.raid
    elseif hub.instFilter == "r" then keep = x.raid
    else keep = not x.open end
    if keep and (q == "" or ns.Fold(x.name):find(q, 1, true)) then list[#list + 1] = instanceEntry(x); cards[#cards + 1] = x end
  end
  if hub.instFilter == "r" or hub.instFilter == "soon" then
    for _, a in ipairs(ns.ANNOUNCED_RAIDS or {}) do
      list[#list + 1] = { key = "ann:" .. a.name, title = a.name, quality = 1, titleColor = { 1, 0.55, 0.2 }, icon = INST_ICON.soon,
        sub = string.format("Raid · %d joueurs · %s · %s", a.size, a.where, ns.OpenDateText(a.date)),
        right2 = "butin pas encore dans les fichiers du jeu" }
    end
  end
  -- Raids annoncés sans butin : liste classique ; sinon les cartes illustrées
  if #list == #cards and #cards > 0 then
    hub.scroll:Hide()
    for _, r in ipairs(hub.rows) do r:Hide() end
    hub.instView = hub.instView or buildInstView(hub)
    drawInstCards(hub.instView, cards)
    return
  end
  showRows(list, hub.instFilter == "level" and "Aucune instance à ton niveau." or "Aucune instance.")
end

---------------------------------------------------------------------------
-- Objets des prochaines mises à jour
---------------------------------------------------------------------------
PAGE_FUNCS.upcoming = function()
  clearToolbar()
  hub.pageTitle:SetText("Objets à venir")
  hub.pageSub:SetText("Objets des prochaines mises à jour que ta classe pourra porter, avec leur gain.")
  toolButton(1, "Seulement mes améliorations", 180, function() hub.upMine = not hub.upMine; resetScroll(); ns:ShowHub("upcoming") end, hub.upMine)
  local list = {}
  local cur, n = nil, 0
  for _, x in ipairs(ns:UpcomingItems()) do
    if not hub.upMine or x.gain > 0.05 then
      if x.d.date ~= cur then
        cur = x.d.date
        list[#list + 1] = { header = (cur == ns.LATER_DATE) and "Prochaine mise à jour (date non annoncée)" or ("Ouverture " .. ns.OpenDateText(cur)) }
        n = 0
      end
      n = n + 1
      if n <= 120 then
        local e = { id = x.d.id, sub = "niv. " .. (x.d.req or 1) .. " · " .. ns:SourceText(x.d) }
        if x.gain > 0.05 then
          e.right, e.rightColor, e.right2, e.pct = string.format("+%.1f", x.gain), { 0.12, 1, 0.2 }, string.format("+%.0f %%", x.pct), x.pct
        end
        list[#list + 1] = e
      end
    end
  end
  showRows(list, "Rien d'annoncé qui t'améliore pour l'instant.")
end

---------------------------------------------------------------------------
-- Sacs et banques de tous tes personnages ; la banque de chacun case par case, comme la banque de guilde
-- (quadrillage ou liste), avec ses dépôts et retraits. Rien de cela n'est partagé : tout reste sur ton ordinateur.
---------------------------------------------------------------------------
local BANK_ICON = "Interface\\Icons\\INV_Misc_Bag_10_Blue"
local PRIVATE = "Gardée sur ton ordinateur, jamais partagée avec les autres joueurs."
local function myCharKey() return ns.charKey or ((UnitName("player") or "?") .. "-" .. (GetRealmName and GetRealmName() or "?")) end
local function bagsView()
  local v = hub.bagView
  if v ~= "grid" and v ~= "list" and v ~= "log" then v = "chars" end
  return v
end
local function bankView() return (ns.db and ns.db.pbLayout == "list") and "list" or "grid" end
-- Personnage dont la banque est montrée : le tien, ou celui choisi parmi ceux dont la banque est connue
local function bankWho()
  local me, list = myCharKey(), {}
  for who, r in pairs(ns:Inventories()) do if r.bankLayout or who == me then list[#list + 1] = who end end
  table.sort(list, function(x, y) if (x == me) ~= (y == me) then return x == me end return x < y end)
  local who = me
  for _, w in ipairs(list) do if w == hub.pbWho then who = w end end
  return who, list
end
local function notSeenText(who)
  return (who == myCharKey() and "Ta banque" or ("La banque de " .. ns.ShortName(who)))
    .. " n'est pas encore connue case par case : ouvre-la une fois chez un banquier, l'addon la garde ensuite en mémoire. " .. PRIVATE
end
local BANK_SRC = { tabKey = "pbTab", noWho = true }

local function charsList()
  hub.pageSub:SetText("Or, place libre et objets de tes personnages (sacs et banque). Clic sur un personnage : sa banque. Les infobulles disent qui possède quoi.")
  local list = {}
  local chars = {}
  for who, r in pairs(ns:Inventories()) do chars[#chars + 1] = { who = who, r = r } end
  table.sort(chars, function(a, b) return (a.r.money or 0) > (b.r.money or 0) end)
  local totalMoney = 0
  for _, c in ipairs(chars) do totalMoney = totalMoney + (c.r.money or 0) end
  list[#list + 1] = { header = "Personnages", count = ns.MoneyText(totalMoney) }
  for _, c in ipairs(chars) do
    local r, who = c.r, c.who
    list[#list + 1] = { key = "char:" .. who, title = ns.ShortName(who), titleColor = classColor(r.class), icon = classIcon(r.class), quality = 1,
      sub = string.format("Sacs : %d / %d libres%s", r.free or 0, r.size or 0,
        r.bankSize and string.format(" · banque : %d / %d libres (vue le %s)", r.bankFree or 0, r.bankSize, date("%d/%m", r.bankT or 0)) or " · banque : pas encore vue"),
      right = ns.MoneyText(r.money or 0), right2 = r.t and ("vu le " .. date("%d/%m %H:%M", r.t)) or "",
      tip = r.bankLayout and "Clic : sa banque, case par case" or nil,
      onClick = r.bankLayout and function() hub.pbWho = who; hub.bagView = bankView(); resetScroll(); ns:ShowHub("bags") end or nil }
  end
  local q = hub.query or ""
  if q ~= "" then
    local found = ns:SearchInventories(q)
    list[#list + 1] = { header = "Objets trouvés", count = #found }
    for i, x in ipairs(found) do
      if i > 150 then break end
      local parts = {}
      for _, c in ipairs(ns:ItemCounts(x.id)) do
        parts[#parts + 1] = ns.ShortName(c.who) .. " " .. (c.bags + c.bank + c.worn)
      end
      local gb = ns.GuildBankCount and ns:GuildBankCount(x.id) or 0
      if gb > 0 then parts[#parts + 1] = "guilde " .. gb end
      list[#list + 1] = { id = x.id, sub = table.concat(parts, " · ") }
    end
  else
    list[#list + 1] = { header = "Tape un nom d'objet dans la recherche pour le retrouver sur tous tes personnages" }
  end
  showRows(list)
end

-- Dépôts ou retraits notés par l'addon, jour par jour, le plus récent en haut
local function bankLogList(who, r, part, q)
  local list = {}
  if not r.bankLayout then return list, notSeenText(who) end
  local today, yest = date("%d/%m/%Y"), date("%d/%m/%Y", time() - 86400)
  local log, lastDay, shown = r.bankLog or {}, nil, 0
  for i = #log, 1, -1 do
    local e = log[i]
    if e.kind == part and (q == "" or ns.Fold(itemName(e.item) or ""):find(q, 1, true)) then
      local day = date("%d/%m/%Y", e.t or 0)
      if day ~= lastDay then
        lastDay = day
        list[#list + 1] = { header = day == today and "Aujourd'hui" or day == yest and "Hier" or day }
      end
      local dep = part == "deposit"
      list[#list + 1] = { id = e.item, right = (dep and "+" or "-") .. "×" .. (e.qty or 1),
        rightColor = dep and { 0.3, 1, 0.4 } or { 1, 0.45, 0.45 }, right2 = "vers " .. date("%H", e.t or 0) .. " h" }
      shown = shown + 1
      if shown >= 300 then break end
    end
  end
  return list, part == "withdraw"
    and "Aucun retrait noté. L'addon note chaque changement de ta banque quand elle est ouverte, depuis sa première lecture case par case."
    or "Aucun dépôt noté. L'addon note chaque changement de ta banque quand elle est ouverte, depuis sa première lecture case par case."
end

PAGE_FUNCS.bags = function()
  clearToolbar()
  hub.pageTitle:SetText("Sacs et banque")
  pcall(ns.ScanInventory, ns)
  local view = bagsView()
  local onBank = view == "grid" or view == "list"
  toolButton(1, "Personnages", 90, function() hub.bagView = "chars"; resetScroll(); ns:ShowHub("bags") end, view == "chars")
  toolButton(2, "Banque", 70, function() hub.bagView = bankView(); resetScroll(); ns:ShowHub("bags") end, onBank)
  toolButton(3, "Historique", 80, function() hub.bagView = "log"; resetScroll(); ns:ShowHub("bags") end, view == "log")
  if view == "chars" then charsList() return end
  local who, chars = bankWho()
  local r = ns:Inventories()[who] or {}
  local name = ns.ShortName(who)
  local q = hub.query and ns.Fold(hub.query) or ""
  local part = hub.pbPart == "withdraw" and "withdraw" or "deposit"
  if onBank then
    for i, v in ipairs({ { "grid", "Quadrillage" }, { "list", "Liste" } }) do
      toolButton(3 + i, v[2], 90, function()
        hub.bagView = v[1]
        if ns.db then ns.db.pbLayout = (v[1] == "list") and "list" or nil end
        resetScroll(); ns:ShowHub("bags") end, view == v[1], "secondary")
    end
  else
    local n = { deposit = 0, withdraw = 0 }
    for _, e in ipairs(r.bankLog or {}) do if n[e.kind] then n[e.kind] = n[e.kind] + 1 end end
    for i, v in ipairs({ { "deposit", "Dépôts" }, { "withdraw", "Retraits" } }) do
      toolButton(3 + i, v[2] .. " (" .. n[v[1]] .. ")", 100, function()
        hub.pbPart = v[1]
        resetScroll(); ns:ShowHub("bags") end, part == v[1], "secondary")
    end
  end
  -- Autre personnage : au suivant dont la banque est connue
  if #chars > 1 then
    toolButton(6, "Personnage : " .. name .. " ›", 150, function()
      local i = 1
      for k, w in ipairs(chars) do if w == who then i = k end end
      hub.pbWho = chars[i % #chars + 1]
      resetScroll(); ns:ShowHub("bags") end)
  end
  local seen = r.bankT and r.bankLayout and ("vue le " .. date("%d/%m à %H:%M", r.bankT)) or "pas encore vue"
  if view == "log" then
    hub.pageSub:SetText((part == "withdraw" and "Retraits de la banque de " or "Dépôts dans la banque de ") .. name
      .. " : du plus récent au plus ancien, notés par l'addon quand elle est ouverte. " .. PRIVATE)
    local list, empty = bankLogList(who, r, part, q)
    showRows(list, empty)
    return
  end
  hub.pageSub:SetText("Banque de " .. name .. ", " .. seen .. ". " .. PRIVATE)
  if view == "grid" then
    BANK_SRC.title = "Banque de " .. name
    BANK_SRC.notSeen = notSeenText(who)
    BANK_SRC.log = r.bankLog or {}
    BANK_SRC.logEmpty = r.bankLayout and "Aucun dépôt ni retrait noté depuis la première lecture de cette banque." or ""
    BANK_SRC.onMore = function() hub.bagView = "log"; resetScroll(); ns:ShowHub("bags") end
    BANK_SRC.refresh = function()
      local r2 = ns:Inventories()[who] or {}
      showItemGrid({ layout = r2.bankLayout }, hub.query and ns.Fold(hub.query) or "", BANK_SRC)
    end
    showItemGrid({ layout = r.bankLayout }, q, BANK_SRC)
    return
  end
  local list = {}
  if r.bankLayout then
    list[#list + 1] = { title = "Banque de " .. name, quality = 1, icon = BANK_ICON, sub = "Vue le " .. date("%d/%m à %H:%M", r.bankT or 0),
      tip = PRIVATE, right = r.bankSize and ((r.bankSize - (r.bankFree or 0)) .. "/" .. r.bankSize .. " cases") or nil }
    bankTabRows(r.bankLayout, q, list)
  end
  showRows(list, r.bankLayout and (q ~= "" and "Aucun objet de cette banque ne correspond à la recherche." or "Banque vide.") or notSeenText(who))
end
end)
