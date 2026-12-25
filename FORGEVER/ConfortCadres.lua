local ADDON, ns = ...

-- Confort : sacs, couleurs des barres de vie, bouton du maître dans le grimoire, temps de fabrication restant et
-- lueur des herbes et des minerais. Comportements étudiés dans OneForAll (GPL-3), écrits ici pour FORGEVER.
-- Les fenêtres du jeu ne sont jamais remplacées : on repasse derrière elles (hooksecurefunc) et rien n'est écrit
-- dans leurs propres données, seulement des textes et des couleurs.

-- Images au choix du bouton du grimoire et de l'onglet de métier (les mêmes que What's Training)
local ICONS = { book09 = "Interface\\Icons\\INV_Misc_Book_09", book11 = "Interface\\Icons\\INV_Misc_Book_11",
  scroll = "Interface\\Icons\\INV_Scroll_03", question = "Interface\\Icons\\INV_Misc_QuestionMark",
  workshop = "Interface\\Icons\\Garrison_Building_Workshop", toolbox = "Interface\\Icons\\INV_Misc_EngGizmos_19",
  recipe = "Interface\\Icons\\INV_Misc_Note_06" }
local ICON_DEF = { spellbookTrainerIcon = "book09", profLearnTabIcon = "book11" }
function ns.ConfortIcon(key) return ICONS[ns:Confort(key) or ""] or ICONS[ICON_DEF[key]] end
ns.ConfortDefine("sacs", "Sacs", {
  -- (ici et non dans le module Sacs : le signe se pose sur les sacs du jeu, module coché ou non — Overlays.lua)
  { key = "bagPurpose", label = "À quoi sert l'objet, d'un coup d'œil", desc = "Un petit signe en bas à gauche de l'icône : une quête, ton métier, à ouvrir, ou aucun usage trouvé.", def = false },
  -- (le nombre lui-même est un réglage du jeu, Échap › Options › Interface : « Places libres dans les sacs » ; retiré
  -- d'ici le 20/12/2026, il ne reste que ce que le jeu ne fait pas)
  { key = "bagSlots", label = "Places libres en rouge quand le sac est presque plein", desc = "Le nombre des places libres sur le sac à dos (réglage du jeu) passe en rouge à 2 places ou moins.", def = false },
  { key = "quiverAmmo", label = "Toutes tes munitions sur le carquois", desc = "Compte les flèches ou les balles de tous tes sacs, pas seulement celles qu'il contient.", def = false, ofa = "quiverAmmo", ofaDef = true, hide = ns.ClassHide("HUNTER", "WARRIOR", "ROGUE") },
})
ns.ConfortDefine("cadres", "Fenêtres FORGEVER", {
  { key = "dragInstant", label = "Déplacer dès le premier pixel", desc = "La fenêtre suit la souris dès que tu appuies sur son titre, sans attendre que tu glisses un peu.", def = false },
})
ns.ConfortDefine("cadres", "Manette", {
  { key = "hubPad", label = "Fenêtre FORGEVER à la manette", desc = "Croix : choisir une ligne · A : ouvrir · X : clic droit · B : fermer · gâchettes hautes : onglet précédent ou suivant · gâchettes basses : vue précédente ou suivante.", def = false },
})
ns.ConfortDefine("combat", "Cadres de vie", {
  { key = "classColors", label = "Barres de vie à la couleur de la classe", desc = "La tienne, celles de ta cible, de sa cible, de ton focus et de ton groupe, pour les joueurs seulement.", def = false, ofa = "classColors" },
  { key = "classBright", parent = "classColors", label = "Couleurs plus vives", desc = "Une barre lisse et bien éclairée, sans l'ombrage du jeu.", def = true, ofa = "classBright", ofaDef = true },
})
ns.ConfortDefine("classe", "Maître de classe", {
  { key = "spellbookTrainer", label = "Maître de classe dans le grimoire", desc = "Un bouton à côté des onglets du grimoire : tes prochains sorts, leur prix et le maître le plus proche.", def = false, ofa = "spellbookTrainer", ofaDef = true },
  { key = "spellbookTrainerIcon", parent = "spellbookTrainer", label = "Image du bouton", desc = "Celle qui te parle le mieux.", kind = "choice", def = "book09",
    wt = function() return ({ question = "question", tome = "book11", spellbook = "book09", scroll = "scroll" })[WT_SpellbookIcon or ""] end,
    options = { { "book09", "Grimoire" }, { "book11", "Tome" }, { "scroll", "Parchemin" }, { "question", "Point d'interrogation" } } },
})
ns.ConfortDefine("metiers", "Fenêtre de métier", {
  { key = "profLearnTab", label = "Recettes à apprendre sur la fenêtre de métier", desc = "Un onglet sur le côté de la fenêtre de métier du jeu : les recettes de ce métier à apprendre, et où.", def = false,
    wt = function() if WT_HideProfessionTab ~= nil or WT_ProfessionIcon ~= nil then return WT_HideProfessionTab ~= true end end },
  { key = "profLearnTabPos", parent = "profLearnTab", label = "Place de l'onglet", desc = "Sous les onglets du jeu, au-dessus d'eux, ou en bas de la fenêtre.", kind = "choice", def = "under",
    wt = function() return ({ right = "under", top = "top", bottom = "bottom" })[WT_ProfessionTabPosition or ""] end,
    options = { { "under", "Sous les onglets du jeu" }, { "top", "Au-dessus des onglets du jeu" }, { "bottom", "En bas de la fenêtre" } } },
  { key = "profLearnTabIcon", parent = "profLearnTab", label = "Image de l'onglet", desc = "Celle qui te parle le mieux.", kind = "choice", def = "book11",
    wt = function() return ({ question = "question", toolbox = "toolbox", workshop = "workshop", recipe = "recipe" })[WT_ProfessionIcon or ""] end,
    options = { { "book11", "Tome" }, { "workshop", "Atelier" }, { "toolbox", "Boîte à outils" }, { "recipe", "Recette" }, { "question", "Point d'interrogation" } } },
  { key = "craftTimeLeft", label = "Temps restant en fabrication", desc = "Quand tu fabriques plusieurs objets à la suite : combien il en reste et dans combien de temps ce sera fini.", def = false, ofa = "craftTimeLeft", ofaDef = true },
})
ns.ConfortDefine("metiers", "Récolte", {
  { key = "nodeGlow", label = "Herbes et minerais qui scintillent", desc = "Une lueur dorée sur la plante ou le filon le plus proche, si tu as le métier. Allume la touche d'interaction du jeu ; tout redevient comme avant quand tu l'éteins.", def = false, ofa = "nodeGlow" },
})

---------------------------------------------------------------------------
-- Outils communs
---------------------------------------------------------------------------
local function num(v) return ns.isNum(v) and v or nil end
local function secret(v) return issecretvalue and issecretvalue(v) or false end
local function inCombat() return InCombatLockdown and InCombatLockdown() and true or false end
-- Appel d'une fonction du jeu qui peut manquer ou refuser : sa première réponse, ou rien
local function ask(f, ...)
  if type(f) ~= "function" then return nil end
  local ok, v = pcall(f, ...)
  if ok and not secret(v) then return v end
end
-- Pose une seule fois un suivi sur une fonction du jeu (elle peut arriver plus tard, avec sa fenêtre)
local hooked = {}
local function follow(name, owner, method, fn)
  if hooked[name] or not hooksecurefunc then return end
  if owner then
    if type(owner) ~= "table" or type(owner[method]) ~= "function" then return end
    hooked[name] = pcall(hooksecurefunc, owner, method, fn)
  elseif type(_G[method]) == "function" then
    hooked[name] = pcall(hooksecurefunc, method, fn)
  end
end

---------------------------------------------------------------------------
-- Carquois et giberne : toutes les munitions des sacs
---------------------------------------------------------------------------
local CLASS_AMMO, CLASS_QUIVER = 6, 11 -- Enum.ItemClass.Projectile et Quiver
local ARROWS, BULLETS = 2, 3           -- mêmes sous-classes pour la munition et pour son sac
local function bagButton(i) return _G["CharacterBag" .. i .. "Slot"] end
local function itemClass(id)
  local f = C_Item and C_Item.GetItemInfoInstant or GetItemInfoInstant
  if not (f and id) then return nil end
  local ok, _, _, _, _, _, class, sub = pcall(f, id)
  if ok then return num(class), num(sub) end
end
-- Sac de munitions posé sur ce bouton : flèches (2), balles (3) ou rien
local function quiverKind(btn)
  local id = btn and num(ask(GetInventoryItemID, "player", btn:GetID()))
  local class, sub = itemClass(id)
  return class == CLASS_QUIVER and (sub == ARROWS and ARROWS or BULLETS) or nil
end
local function ammoCount(kind)
  local n = 0
  if not ns.ConfortEachBagSlot then return 0 end
  ns.ConfortEachBagSlot(function(i)
    local class, sub = itemClass(num(i.itemID))
    if class == CLASS_AMMO and sub == kind then n = n + (num(i.stackCount) or 0) end
  end)
  return n
end
local function quiverText(btn, on)
  local fs = btn and btn.Count
  local kind = fs and quiverKind(btn)
  if not kind then return end
  local n = on and ammoCount(kind) or num(ask(GetInventoryItemCount, "player", btn:GetID())) or 0
  fs:SetText(n > 0 and n or "")
  if n > 0 then fs:Show() else fs:Hide() end
end
local quiverSoon
local function quiverAll()
  quiverSoon = nil
  local on = ns:ConfortOn("quiverAmmo")
  for i = 0, 3 do quiverText(bagButton(i), on) end
end
ns.ConfortWhen("quiverAmmo", function(on)
  if on then
    -- Le jeu réécrit son propre nombre à chaque mise à jour du bouton : on repasse derrière lui
    follow("quiver", nil, "PaperDollItemSlotButton_Update", function(btn)
      if not ns:ConfortOn("quiverAmmo") then return end
      for i = 0, 3 do if btn == bagButton(i) then quiverText(btn, true) end end
    end)
  end
  quiverAll()
end)
ns.ConfortEvent("quiverAmmo", "BAG_UPDATE_DELAYED", function()
  if quiverSoon then return end
  quiverSoon = true
  C_Timer.After(0.2, quiverAll)
end)
ns._ConfortAmmo = ammoCount -- (tests)

---------------------------------------------------------------------------
-- Places libres sur le sac à dos : le nombre du jeu passe au rouge à 2 places ou moins (comme dans OneForAll). Seulement
-- sa couleur : le texte reste celui du jeu, et sa couleur d'origine revient quand l'option est coupée.
---------------------------------------------------------------------------
local backpackColor -- couleur du jeu, notée avant la première retouche
local function backpackCount()
  local b = rawget(_G, "MainMenuBarBackpackButton")
  local fs = type(b) == "table" and rawget(b, "Count") or rawget(_G, "MainMenuBarBackpackButtonCount")
  return type(fs) == "table" and fs.SetTextColor and fs or nil
end
-- Places libres des sacs ordinaires (carquois et sacs de métier à part, comme le compte du jeu)
local function freeSlots()
  local f = C_Container and C_Container.GetContainerNumFreeSlots
  if not f then return nil end
  local free = 0
  for bag = 0, (NUM_BAG_SLOTS or 4) do
    local ok, n, family = pcall(f, bag)
    if ok and num(n) and (family == nil or family == 0) then free = free + n end
  end
  return free
end
local function paintBackpack()
  local fs = backpackCount()
  if not fs then return end
  if not backpackColor then
    local r, g, b = fs:GetTextColor()
    backpackColor = (num(r) and num(g) and num(b)) and { r, g, b } or { 1, 1, 1 }
  end
  local free = ns:ConfortOn("bagSlots") and freeSlots()
  if free and free <= 2 then fs:SetTextColor(1, 0.3, 0.3) else fs:SetTextColor(backpackColor[1], backpackColor[2], backpackColor[3]) end
end
local backpackSoon
ns.ConfortWhen("bagSlots", function(on)
  if on then
    -- Le jeu réécrit le nombre quand les sacs changent : la couleur suit juste après lui
    follow("backpack", rawget(_G, "MainMenuBarBackpackButton"), "UpdateFreeSlots", paintBackpack)
    follow("backpackOld", nil, "MainMenuBarBackpackButton_UpdateFreeSlots", paintBackpack)
  end
  paintBackpack()
end)
ns.ConfortEvent("bagSlots", "BAG_UPDATE_DELAYED", function()
  if backpackSoon then return end
  backpackSoon = true
  C_Timer.After(0.2, function() backpackSoon = nil; paintBackpack() end)
end)
ns._ConfortBackpack = paintBackpack -- (tests)

---------------------------------------------------------------------------
-- Barres de vie à la couleur de la classe
---------------------------------------------------------------------------
-- Les barres de Forever sont des images déjà vertes : on leur retire leur couleur, puis on les teinte. « Plus vives »
-- remplace l'image par une barre lisse et claire. Rien n'est noté sur la barre elle-même : la liste est ici.
local BRIGHT = "Interface\\TargetingFrame\\UI-StatusBar"
local painted = {} -- [barre] = { look = apparence posée, atlas = image du jeu }
local colorsOn, brightOn = false, false -- les deux options, gardées ici : le jeu passe par là à chaque image affichée
local UNIT_OK = { player = true, target = true, focus = true, targettarget = true, party1 = true, party2 = true, party3 = true, party4 = true }

-- Les cadres du jeu et leur unité
local function eachBar(fn)
  local function one(frame, unit)
    local bar = type(frame) == "table" and (rawget(frame, "healthbar") or rawget(frame, "HealthBar"))
    if type(bar) == "table" then fn(bar, unit) end
  end
  one(PlayerFrame, "player")
  one(TargetFrame, "target")
  one(FocusFrame, "focus")
  one(type(TargetFrame) == "table" and rawget(TargetFrame, "totFrame") or TargetFrameToT, "targettarget")
  for i = 1, 4 do one(type(PartyFrame) == "table" and rawget(PartyFrame, "MemberFrame" .. i) or nil, "party" .. i) end
end
local function classColor(unit)
  if ask(UnitIsPlayer, unit) ~= true then return nil end
  local ok, _, class = pcall(UnitClass, unit)
  if not (ok and ns.isStr(class)) then return nil end
  local c = (CUSTOM_CLASS_COLORS and CUSTOM_CLASS_COLORS[class]) or (RAID_CLASS_COLORS and RAID_CLASS_COLORS[class])
  if c then return c, class end
end
local function unpaint(bar)
  local st = painted[bar]
  if not st then return end
  painted[bar] = nil
  local tex = bar:GetStatusBarTexture()
  if st.bright and st.atlas then tex:SetAtlas(st.atlas) end
  tex:SetDesaturated(false)
  bar:SetStatusBarColor(1, 1, 1)
end
local function paint(bar, unit, force)
  local tex = bar.GetStatusBarTexture and bar:GetStatusBarTexture()
  if not tex then return end
  local c, class
  if colorsOn then c, class = classColor(unit) end
  if not c then unpaint(bar); return end
  local bright = brightOn
  local look = class .. (bright and "+" or "")
  local st = painted[bar]
  local atlas = ask(tex.GetAtlas, tex)
  if type(atlas) ~= "string" or atlas == "" then atlas = nil end
  -- Déjà fait, et le jeu n'a pas remis son image entre-temps : rien à refaire
  if st and st.look == look and not force and not (bright and atlas) then return end
  if st and st.bright and not bright and st.atlas then tex:SetAtlas(st.atlas); atlas = st.atlas end
  if not st then st = {}; painted[bar] = st end
  st.look, st.bright, st.atlas = look, bright, atlas or st.atlas
  if bright then tex:SetTexture(BRIGHT) end
  tex:SetDesaturated(true)
  bar:SetStatusBarColor(c.r, c.g, c.b)
end
local function paintAll(force) eachBar(function(bar, unit) paint(bar, unit, force) end) end
local paintSoon
local function paintLater()
  if paintSoon then return end
  paintSoon = true
  C_Timer.After(0.3, function() paintSoon = nil; paintAll() end)
end
local function unitOf(bar)
  local u = type(bar) == "table" and rawget(bar, "unit")
  return ns.isStr(u) and UNIT_OK[u] and u or nil
end
ns.ConfortWhen({ "classColors", "classBright" }, function()
  colorsOn, brightOn = ns:ConfortOn("classColors"), ns:ConfortOn("classBright")
  if colorsOn then
    -- Appelée par le jeu à chaque changement de joueur dans un cadre (très souvent pour la cible de la cible : le
    -- test du début est rapide et ne touche à rien si la bonne couleur est déjà posée)
    follow("vie", nil, "UnitFrameHealthBar_Update", function(bar)
      local u = colorsOn and unitOf(bar)
      if u then paint(bar, u) end
    end)
    -- Cible et focus : le jeu remet son image juste après
    for name, unit in pairs({ TargetFrame = "target", FocusFrame = "focus" }) do
      follow("visuel" .. name, _G[name], "UpdateHealthBarVisuals", function(f)
        local bar = colorsOn and type(f) == "table" and rawget(f, "healthbar")
        if bar then paint(bar, unit, true) end
      end)
    end
  end
  paintAll(true)
end)
ns.ConfortEvent("classColors", { "PLAYER_ENTERING_WORLD", "GROUP_ROSTER_UPDATE" }, paintLater)
ns.ConfortEvent("classColors", { "PLAYER_TARGET_CHANGED", "PLAYER_FOCUS_CHANGED" }, function() paintAll() end)
ns._ConfortPainted = painted -- (tests)

---------------------------------------------------------------------------
-- Grimoire : bouton du maître de classe
---------------------------------------------------------------------------
local trainerBtn
local function trainerButton()
  local book = type(PlayerSpellsFrame) == "table" and PlayerSpellsFrame.SpellBookFrame
  if type(book) ~= "table" then return end
  if not trainerBtn then
    local b = CreateFrame("Button", nil, book)
    b:SetSize(34, 30)
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetSize(26, 26); b.icon:SetPoint("CENTER")
    b.icon:SetTexture(ns.ConfortIcon("spellbookTrainerIcon")); b.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    local edge = b:CreateTexture(nil, "BACKGROUND")
    edge:SetPoint("TOPLEFT", b.icon, -1, 1); edge:SetPoint("BOTTOMRIGHT", b.icon, 1, -1)
    edge:SetColorTexture(0.85, 0.7, 0.35, 0.9)
    local hl = b:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints(b.icon); hl:SetColorTexture(1, 1, 1, 0.2)
    b:SetScript("OnEnter", function(self)
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
      ns.TrAdd(GameTooltip, "Maître de classe", 1, 1, 1)
      ns.TrAdd(GameTooltip, "Tes prochains sorts, leur prix et le maître le plus proche.", nil, nil, nil, true)
      GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    b:SetScript("OnClick", function() ns:ShowHub("trainer") end)
    trainerBtn = b
    ns._ConfortTrainerBtn = b -- (tests)
  end
  local tabs = book.CategoryTabSystem
  trainerBtn:ClearAllPoints()
  if type(tabs) == "table" then
    trainerBtn:SetPoint("LEFT", tabs, "RIGHT", 8, 0) -- à droite des onglets
    trainerBtn:SetFrameLevel((num(ask(tabs.GetFrameLevel, tabs)) or 1) + 2)
  else
    trainerBtn:SetPoint("TOPLEFT", book, "TOPLEFT", 260, -28)
  end
  trainerBtn:Show()
end
ns.ConfortWhen("spellbookTrainer", function(on)
  if on then ns.ConfortCalm("spellbookTrainer", function() if ns:ConfortOn("spellbookTrainer") then trainerButton() end end)
  elseif trainerBtn then trainerBtn:Hide() end
end)
-- Le grimoire n'est chargé par le jeu qu'à sa première ouverture
ns.ConfortEvent("spellbookTrainer", "ADDON_LOADED", function(_, name)
  if name == "Blizzard_PlayerSpells" then ns.ConfortCalm("spellbookTrainer", function() if ns:ConfortOn("spellbookTrainer") then trainerButton() end end) end
end)

---------------------------------------------------------------------------
-- Fenêtre de métier : onglet « Recettes à apprendre » (12/12/2026, ce que What's Training y ajoutait), sous les onglets
-- du jeu ; il ouvre la page de FORGEVER sur le métier affiché. Rien n'est écrit dans la fenêtre du jeu.
---------------------------------------------------------------------------
local learnTab
-- Métier affiché dans la fenêtre : son numéro, sinon son nom, parmi les tiens
local function shownLine()
  local T = C_TradeSkillUI
  local info = T and ask(T.GetBaseProfessionInfo)
  if type(info) ~= "table" then return nil end
  local id, name = num(info.professionID), info.professionName
  for _, p in ipairs(ns:MyProfessions()) do
    if p.skillLine == id or (ns.isStr(name) and p.name == name) then return p.skillLine end
  end
  return nil
end
ns._ProfShownLine = shownLine -- (tests)
-- Place (réglage, comme What's Training) : sous les onglets du jeu, au-dessus du premier, ou en bas de la fenêtre
local function placeLearnTab()
  local pf = learnTab and learnTab:GetParent()
  if not pf then return end
  local first, below = nil, pf.ProfessionsOverviewTab
  for _, t in ipairs(type(pf.rightProfessionTabs) == "table" and pf.rightProfessionTabs or {}) do
    if type(t) == "table" and ask(t.IsShown, t) then first = first or t; below = t end
  end
  if type(pf.ProfessionsOverviewTab) == "table" and ask(pf.ProfessionsOverviewTab.IsShown, pf.ProfessionsOverviewTab) then first = pf.ProfessionsOverviewTab end
  local pos = ns:Confort("profLearnTabPos") or "under"
  learnTab:ClearAllPoints()
  if pos == "bottom" then learnTab:SetPoint("BOTTOMLEFT", pf, "BOTTOMRIGHT", 0, 40)
  elseif pos == "top" and type(first) == "table" then learnTab:SetPoint("BOTTOMLEFT", first, "TOPLEFT", 0, 2)
  elseif type(below) == "table" then learnTab:SetPoint("TOPLEFT", below, "BOTTOMLEFT", 0, -2)
  else learnTab:SetPoint("TOPLEFT", pf, "TOPRIGHT", 0, -60) end
  if learnTab.icon then learnTab.icon:SetTexture(ns.ConfortIcon("profLearnTabIcon")) end
  learnTab:Show()
end
local function learnButton()
  local pf = type(ProfessionsFrame) == "table" and ProfessionsFrame or nil
  if not pf then return end
  if not learnTab then
    local b = CreateFrame("Button", nil, pf)
    local info = C_Texture and C_Texture.GetAtlasInfo and ask(C_Texture.GetAtlasInfo, "common-sidetab")
    b:SetSize(type(info) == "table" and num(info.width) or 43, type(info) == "table" and num(info.height) or 55)
    b.bg = b:CreateTexture(nil, "BACKGROUND"); b.bg:SetAllPoints()
    if not ns.GameArt(b.bg, "common-sidetab") then b.bg:SetColorTexture(0.08, 0.07, 0.06, 0.92); b.bg:Show() end
    b.icon = b:CreateTexture(nil, "ARTWORK"); b.icon:SetSize(26, 26); b.icon:SetPoint("CENTER", -2, 0)
    b.icon:SetTexture(ns.ConfortIcon("profLearnTabIcon")); b.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    local hl = b:CreateTexture(nil, "HIGHLIGHT"); hl:SetAllPoints(b.icon); hl:SetColorTexture(1, 1, 1, 0.2)
    b:SetScript("OnEnter", function(self)
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
      ns.TrAdd(GameTooltip, "Recettes à apprendre", 1, 1, 1)
      ns.TrAdd(GameTooltip, "Celles de ce métier, et où les trouver.", nil, nil, nil, true)
      GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    b:SetScript("OnClick", function()
      local line = shownLine()
      ns:ShowHub("learn")
      local h = WFOHubFrame
      if line and type(h) == "table" and h.profSel ~= line then h.profSel = line; ns:ShowHub("learn") end
    end)
    -- Les onglets du jeu changent à chaque ouverture (métiers appris) : l'onglet se replace dessous
    pf:HookScript("OnShow", function() C_Timer.After(0, function() if learnTab and ns:ConfortOn("profLearnTab") then placeLearnTab() end end) end)
    learnTab = b
    ns._ConfortLearnTab = b -- (tests)
  end
  placeLearnTab()
end
ns.ConfortWhen({ "profLearnTabPos", "profLearnTabIcon" }, function() if learnTab and learnTab:IsShown() then placeLearnTab() end end)
ns.ConfortWhen({ "spellbookTrainerIcon" }, function() if trainerBtn then trainerBtn.icon:SetTexture(ns.ConfortIcon("spellbookTrainerIcon")) end end)
ns.ConfortWhen("profLearnTab", function(on)
  if on then ns.ConfortCalm("profLearnTab", function() if ns:ConfortOn("profLearnTab") then learnButton() end end)
  elseif learnTab then learnTab:Hide() end
end)
-- La fenêtre de métier n'est chargée par le jeu qu'à sa première ouverture
ns.ConfortEvent("profLearnTab", "ADDON_LOADED", function(_, name)
  if name == "Blizzard_Professions" then ns.ConfortCalm("profLearnTab", function() if ns:ConfortOn("profLearnTab") then learnButton() end end) end
end)

---------------------------------------------------------------------------
-- Fabrication en série : temps restant au-dessus de la barre d'incantation
---------------------------------------------------------------------------
local craft
local function craftText(n, left)
  left = math.max(0, math.floor(left + 0.5))
  return string.format("%d objets restants · %d:%02d", n, math.floor(left / 60), left % 60)
end
local function craftHide() if craft then craft:Hide() end end
local function craftStart()
  local n = num(ask(C_TradeSkillUI and C_TradeSkillUI.GetRemainingRecasts)) or 0
  if n < 2 then craftHide(); return end
  local ok, _, _, _, from, to = pcall(UnitCastingInfo, "player")
  if not (ok and num(from) and num(to)) or to <= from then craftHide(); return end
  if not craft then
    craft = CreateFrame("Frame", nil, UIParent)
    craft:SetSize(220, 16); craft:SetFrameStrata("HIGH"); craft:Hide()
    craft.text = ns.TrFS(craft:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"))
    craft.text:SetPoint("CENTER")
    -- Tourne seulement tant que le texte est affiché, quatre fois par seconde
    local wait = 0
    craft:SetScript("OnUpdate", function(self, dt)
      wait = wait + dt
      if wait < 0.25 then return end
      wait = 0
      local left = self.finish - GetTime()
      if left < -0.5 then self:Hide() else self.text:SetText(craftText(self.n, left)) end
    end)
    ns._ConfortCraft = craft -- (tests)
  end
  craft.n, craft.finish = n, GetTime() + n * (to - from) / 1000
  craft:ClearAllPoints()
  local bar = PlayerCastingBarFrame
  if type(bar) == "table" then craft:SetPoint("BOTTOM", bar, "TOP", 0, 6) else craft:SetPoint("BOTTOM", UIParent, "BOTTOM", 0, 190) end
  craft.text:SetText(craftText(n, craft.finish - GetTime()))
  craft:Show()
end
ns.ConfortEvent("craftTimeLeft", { "UNIT_SPELLCAST_START", "UNIT_SPELLCAST_INTERRUPTED", "UPDATE_TRADESKILL_CAST_STOPPED" }, function(event, unit)
  if event == "UPDATE_TRADESKILL_CAST_STOPPED" then craftHide(); return end
  if secret(unit) or unit ~= "player" then return end
  if event == "UNIT_SPELLCAST_START" then craftStart() else craftHide() end
end)
ns.ConfortWhen("craftTimeLeft", function(on) if not on then craftHide() end end)

---------------------------------------------------------------------------
-- Lueur des herbes et des minerais
---------------------------------------------------------------------------
-- Idée de Lueur (Armytille, licence MIT), reprise par OneForAll. Le jeu sait désigner l'objet le plus proche avec lequel
-- agir (« softinteract », sa touche d'interaction) et peut lui donner une barre de nom : la lueur se pose dessus. La
-- barre n'est demandée que pour une herbe ou un filon, jamais pour un PNJ. Aucune récolte n'est faite par l'addon.
local SOFT = "softinteract"
-- Réglages du jeu nécessaires : gardés avant d'être changés, rendus tels quels quand l'option s'éteint
local NEED = {
  SoftTargetInteract = "3",            -- la touche d'interaction du jeu, à la souris et au clavier aussi
  SoftTargetIconGameObject = "1",      -- sans elle, le jeu ne donne pas de barre de nom aux objets
  SoftTargetInteractRange = "15",
  SoftTargetInteractArc = "2",         -- tout autour de toi
  SoftTargetInteractOnlyInRange = "0", -- dès qu'on s'approche, pas seulement à portée de main
}
-- Réglés aussi par le joueur dans les options du jeu : posés en allumant l'option, plus jamais forcés ensuite
local PLAYERS = { SoftTargetInteract = true, SoftTargetIconGameObject = true }
local GATE = "SoftTargetNameplateInteract"
local gate -- barre de nom demandée ou non (rien = à reposer)

local function setVar(name, v)
  local cur = ns.ConfortGetCVar(name)
  if cur ~= nil and tostring(cur) ~= v then ns.ConfortSetCVar(name, v) end
end
-- Avec une manette, le jeu gère lui-même cette cible : on n'y touche pas
local function gamepad()
  if tostring(ns.ConfortGetCVar("GamePadEnable") or "0") ~= "1" then return false end
  local ids = ask(C_GamePad and C_GamePad.GetAllDeviceIDs)
  return type(ids) == "table" and #ids > 0
end
-- Le jeu garde certains de ces réglages par personnage, d'autres pour le compte : chaque personnage note les siens,
-- et une valeur déjà posée par l'addon est remplacée dans sa note par celle d'avant (note du compte)
local function varsBack()
  local c = ns.ConfortChar()
  local old = c.glowVars
  if not old then return end
  for name, v in pairs(old) do
    -- (réglage changé entre-temps par le joueur : le sien reste)
    if name == GATE or tostring(ns.ConfortGetCVar(name)) == NEED[name] then setVar(name, v) end
  end
  c.glowVars, gate = nil, nil
  if ns.db then ns.db.confortGlowVars = nil end
end
local function varsSet()
  if not ns.db then return end
  local c, base = ns.ConfortChar(), ns.db.confortGlowVars
  local first = not c.glowVars
  if first then
    local old = {}
    for name, mine in pairs(NEED) do
      local v = ns.ConfortGetCVar(name)
      old[name] = base and tostring(v) == mine and base[name] or v
    end
    old[GATE] = base and base[GATE] or ns.ConfortGetCVar(GATE)
    c.glowVars = old
    ns.db.confortGlowVars = base or old
  end
  for name, v in pairs(NEED) do if first or not PLAYERS[name] then setVar(name, v) end end
end
local function setGate(open)
  if open == gate or inCombat() then return end
  gate = open
  setVar(GATE, open and "1" or "0")
end

-- Herbe ou filon ? D'après le curseur que le jeu montrerait au survol
local probe, cursors
local function nodeKind()
  if ask(UnitIsGameObject, SOFT) ~= true or type(SetUnitCursorTexture) ~= "function" then return nil end
  if not probe then
    probe = UIParent:CreateTexture(nil, "BACKGROUND")
    probe:Hide()
    cursors = {}
    for file, kind in pairs({ GatherHerbs = "herb", UnableGatherHerbs = "herb", Mine = "ore", UnableMine = "ore" }) do
      local id = num(ask(GetFileIDFromPath, "Interface\\Cursor\\" .. file))
      if id then cursors[id] = kind end
    end
  end
  if not pcall(SetUnitCursorTexture, probe, SOFT, nil, true) then return nil end
  local tex = ask(probe.GetTexture, probe)
  if type(tex) == "number" then return cursors[tex] end
  tex = type(tex) == "string" and tex:lower() or ""
  return tex:find("gatherherbs", 1, true) and "herb" or tex:find("mine", 1, true) and "ore" or nil
end
-- Le métier, reconnu à son sort de repérage (Découverte d'herbes, Découverte de gisements)
local FINDERS = { herb = { 2383, 8387 }, ore = { 2580, 8388 } }
local function canGather(kind)
  local known = C_SpellBook and C_SpellBook.IsSpellKnown
  if not known then return true end
  for _, id in ipairs(FINDERS[kind]) do if ask(known, id) == true then return true end end
  return false
end

-- La lueur : un halo doré qui respire et quatre étincelles qui s'allument tour à tour (images du jeu)
local glow
local SPARKS = { { -26, 12, 0 }, { 20, 24, 0.35 }, { 28, -14, 0.65 }, { -12, -24, 0.85 } }
local function glowBuild()
  glow = CreateFrame("Frame")
  glow:SetSize(120, 120); glow:Hide()
  glow.halo = glow:CreateTexture(nil, "BACKGROUND")
  glow.halo:SetTexture("Interface\\Cooldown\\star4")
  glow.halo:SetBlendMode("ADD"); glow.halo:SetPoint("CENTER"); glow.halo:SetSize(170, 170)
  glow.sparks = {}
  for i, s in ipairs(SPARKS) do
    local t = glow:CreateTexture(nil, "OVERLAY")
    t:SetTexture("Interface\\Cooldown\\star4")
    t:SetBlendMode("ADD"); t:SetPoint("CENTER", s[1], s[2]); t:SetVertexColor(1, 0.9, 0.6, 0)
    glow.sparks[i] = t
  end
  glow.t = 0
  -- Tourne seulement tant qu'une plante ou un filon est désigné
  glow:SetScript("OnUpdate", function(self, dt)
    self.t = self.t + math.min(dt, 0.1)
    local fade = math.min(1, self.t / 0.4)
    self.halo:SetVertexColor(1, 0.76, 0.26, fade * (0.45 + 0.15 * math.sin(self.t * 2.5)))
    for i, s in ipairs(SPARKS) do
      local shine = math.max(0, math.sin((self.t / 1.8 + s[3]) * 2 * math.pi))
      self.sparks[i]:SetVertexColor(1, 0.9, 0.6, fade * shine * 0.9)
      local size = 18 + 26 * shine
      self.sparks[i]:SetSize(size, size)
    end
  end)
  ns._ConfortGlow = glow -- (tests)
end
local function glowOff()
  if glow and glow.plate then glow.plate = nil; glow:Hide(); glow:ClearAllPoints(); glow:SetParent(UIParent) end
end
local function glowOn(plate)
  if glow and glow.plate == plate then return end
  if not glow then glowBuild() end
  glow.plate, glow.t = plate, 0
  glow:SetParent(plate)
  glow:ClearAllPoints()
  glow:SetPoint("CENTER", plate, "CENTER", 0, -45) -- la barre de nom flotte au-dessus de l'objet
  if glow.SetIgnoreParentAlpha then glow:SetIgnoreParentAlpha(true) end
  glow:Show()
end
local function nodeCheck()
  local kind = not gamepad() and nodeKind()
  if not (kind and canGather(kind)) then setGate(false); glowOff(); return end
  setGate(true)
  local plate = ask(C_NamePlate and C_NamePlate.GetNamePlateForUnit, SOFT)
  -- (la barre de nom arrive juste après : NAME_PLATE_UNIT_ADDED)
  if type(plate) == "table" then glowOn(plate) else glowOff() end
end
ns.ConfortWhen("nodeGlow", function(on)
  if not on then glowOff() end
  ns.ConfortCalm("nodeGlow", function()
    if ns:ConfortOn("nodeGlow") and not gamepad() then varsSet(); gate = nil; nodeCheck() else varsBack() end
  end)
end)
ns.ConfortEvent("nodeGlow", { "PLAYER_SOFT_INTERACT_CHANGED", "NAME_PLATE_UNIT_ADDED", "NAME_PLATE_UNIT_REMOVED", "PLAYER_REGEN_ENABLED", "PLAYER_REGEN_DISABLED" },
  function(event, unit)
    if event == "PLAYER_REGEN_DISABLED" then
      -- Les réglages du jeu ne changent pas en combat : la barre de nom des objets se ferme juste avant
      setGate(false); glowOff()
    elseif event == "NAME_PLATE_UNIT_REMOVED" then
      local plate = ask(C_NamePlate and C_NamePlate.GetNamePlateForUnit, unit)
      if glow and glow.plate and plate == glow.plate then glowOff() end
    else
      nodeCheck()
    end
  end)

-- Option éteinte depuis un autre personnage : les réglages du jeu sont rendus à la connexion
ns.ConfortAtStart(function()
  if not ns:ConfortOn("nodeGlow") and ns.ConfortChar().glowVars then ns.ConfortCalm("nodeGlow", varsBack) end
end)
