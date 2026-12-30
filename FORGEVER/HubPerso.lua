-- FORGEVER — Mon personnage : équipement, objets, donjons, métiers, JcJ…
-- Pages de la fenêtre principale ; elles utilisent les outils de la fenêtre (Hub.lua) par son environnement
-- partagé.
local _, ns = ...
-- Partie « Mon personnage » : exécutée au démarrage seulement si le choix d'utilisation la comprend (Modules.lua)
ns.DeferModule("perso", function()
if not ns.HubEnv then return end
if setfenv then setfenv(1, ns.HubEnv) end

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
  for i = 1, math.min(4, #ups) do t[i] = { d = ups[i].up.d, pct = ups[i].up.pct, slot = slotLabel(ups[i].slot) } end
  local sets = ns.GearSetLines and ns:GearSetLines() or {}
  local info = {
    name = "Ton équipement", nameColor = accent(), icon = "Interface\\Icons\\INV_Chest_Plate06", q = 1,
    kind = "Clic sur une pièce autour de ton personnage : son détail.",
    tags = okP and p and { { string.format("%.0f %% du meilleur possible", p.pct or 0), accent() } } or nil,
    lines = {
      { "À enchanter", ench, block = true },
      { "Tes ensembles", #sets > 0 and table.concat(sets, "\n") or "|cff9a9a9aAucun. « Ensembles », en haut : enregistre ce que tu portes pour ta spé.|r", block = true },
      { "Plus grosses améliorations", #t > 0 and "" or "|cff4dff66✓ Tu portes déjà le meilleur disponible.|r", block = true, best = #t > 0 and t or nil },
    },
    primary = { "Voir les BiS", function() hub.filterSlot = false; ns:ShowHub("upgrades") end },
    secondary = { "Équiper le meilleur", function() ns:EquipBest() end },
  }
  -- Tous les enchantements qui manquent, d'un coup dans la liste de courses (25/12/2026)
  if #miss + #better > 0 and ns.EnchantsToCraftList then
    info.third = { ns.FrEn("Enchantements : tout dans mes courses", "Enchants: all to my shopping list"), function() ns:EnchantsShop() end }
  end
  setDetail(info)
end
ns._GearSummary = gearSummary

-- Équipement : personnage en 3D et emplacements, détail de l'emplacement choisi à droite
PAGE_FUNCS.gear = function()
  hub.pageTitle:SetText("Équipement")
  hub.pageSub:SetText("Clique sur une pièce pour voir mieux, puis sur un objet de la liste pour l'essayer.")
  clearToolbar()
  -- Ensembles par spé : mettre, enregistrer, oublier (Ensembles.lua) ; équiper le meilleur : résumé à droite
  toolButton(1, "Ensembles ▾", 130, function(self) ns._GearSetMenu(self) end)
  -- Avant raid, raid ou JcJ : étoiles, gains, listes et enchantements suivent
  ns._ToolChoice(2, "Objectif", ns.GEAR_MODES, ns:BisMode(), function(v) resetScroll(); ns:PickGearMode(v) end).tip =
    "Ce que tu prépares : étoiles, gains, meilleurs objets et enchantements suivent. Gardé pour chaque spé (double spécialisation)."
  hub.scroll:Hide()
  ns._HideRows()
  if hub.armory.layout then hub.armory.layout() end
  hub.armory:Show()
  updateArmory()
  ns._PlanDraw() -- (la moitié droite : HubPlan.lua)
end

-- Choix de l'emplacement (page Améliorations) : petite liste déroulante sous le bouton
local GROUP_LABEL = { head = "Tête", neck = "Cou", shoulder = "Épaules", back = "Dos", chest = "Torse", wrist = "Poignets",
  hands = "Mains", waist = "Taille", legs = "Jambes", feet = "Pieds", finger = "Anneaux", trinket = "Bijoux",
  mh = "Main droite", oh = "Main gauche", ranged = "Distance / relique" }
local slotMenu -- (local : ne fuit plus dans les variables globales du jeu)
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
      local ac = ns.Theme.accent(); pcall(b.hl.SetColorTexture, b.hl, ac[1], ac[2], ac[3], 0.18)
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
local CLASS_ORDER = { "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID" }
-- Emplacement d'un objet, pour les sets simulés (variantes que les guides ne traitent pas)
local LOC_GROUP = { INVTYPE_HEAD = "head", INVTYPE_NECK = "neck", INVTYPE_SHOULDER = "shoulder", INVTYPE_CLOAK = "back",
  INVTYPE_CHEST = "chest", INVTYPE_ROBE = "chest", INVTYPE_WRIST = "wrist", INVTYPE_HAND = "hands", INVTYPE_WAIST = "waist",
  INVTYPE_LEGS = "legs", INVTYPE_FEET = "feet", INVTYPE_FINGER = "finger", INVTYPE_TRINKET = "trinket",
  INVTYPE_WEAPON = "mh", INVTYPE_WEAPONMAINHAND = "mh", INVTYPE_2HWEAPON = "mh", INVTYPE_WEAPONOFFHAND = "oh",
  INVTYPE_SHIELD = "oh", INVTYPE_HOLDABLE = "oh", INVTYPE_RANGED = "ranged", INVTYPE_RANGEDRIGHT = "ranged",
  INVTYPE_THROWN = "ranged", INVTYPE_RELIC = "ranged" }
local GROUP_ORDER = { "head", "neck", "shoulder", "back", "chest", "wrist", "hands", "waist", "legs", "feet", "finger", "trinket", "mh", "oh", "ranged" }
ns._Slots = { order = GROUP_ORDER, label = GROUP_LABEL, of = LOC_GROUP } -- (page Récompenses JcJ)
-- Spés d'une classe qui ont une liste (sources de confiance, ou set simulé)
local function classBisKeys(class)
  local out = {}
  for _, k in ipairs(ns.PROFILE_ORDER) do
    local p = ns.PROFILES[k]
    if p and p.class == class and ((ns.BIS_CONSENSUS and ns.BIS_CONSENSUS[k]) or (ns.BIS_SETS and ns.BIS_SETS[k])) then out[#out + 1] = k end
  end
  return out
end
ns._ClassBisKeys = classBisKeys -- (tests)
-- Liste d'une spé d'une autre classe : { { key = emplacement, label, items = { { id, rank, why } } } }, sans score (ses
-- poids et ce qu'elle porte ne sont pas les tiens) : le classement des 5 sources, sinon le set simulé
function ns:OtherClassBis(key)
  local out = {}
  -- (la liste suit ton objectif : avant raid, raid ou JcJ ; sans liste pour lui, celle d'avant raid)
  local c = ns:BisSourceRanking(key) or ns.BIS_CONSENSUS and ns.BIS_CONSENSUS[key]
  if c then
    for _, g in ipairs(GROUP_ORDER) do
      local items = {}
      for _, v in ipairs(c[g] or {}) do
        local why = (v[3] or 0) <= 1 and (v[2] > 0 and ns.FrEn("1er choix de la source", "1st choice of the source") or ns.FrEn("cité par la source", "listed by the source"))
          or v[2] > 0 and string.format(ns.FrEn("1er choix de %d sources sur %d", "1st choice of %d sources out of %d"), v[2], v[3])
          or string.format(ns.FrEn("cité par %d sources sur %d", "listed by %d sources out of %d"), v[4], v[3])
        items[#items + 1] = { id = v[1], rank = v[5], why = why }
      end
      if #items > 0 then out[#out + 1] = { key = g, label = GROUP_LABEL[g] or g, items = items } end
    end
    return out
  end
  local by = {}
  for id in pairs(ns.BIS_SETS and ns.BIS_SETS[key] or {}) do
    local d = ns.DBItem(id)
    local g = d and LOC_GROUP[d.loc or ""]
    if g then by[g] = by[g] or {}; table.insert(by[g], { id = id, rank = 1, why = ns.FrEn("set simulé par WoWSims", "set simulated by WoWSims") }) end
  end
  for _, g in ipairs(GROUP_ORDER) do
    if by[g] then
      table.sort(by[g], function(a, b) return a.id < b.id end)
      out[#out + 1] = { key = g, label = GROUP_LABEL[g] or g, items = by[g] }
    end
  end
  return out
end
-- Pour quelle classe et quelle spé (23/12/2026, « au lieu de ceci je voulais ça ») : une rangée d'icônes de classes, la tienne
-- en premier, puis les spés de la classe choisie et le nom de celle qui est affichée. Un clic au lieu d'un grand menu.
local function short(k) local n = (ns.PROFILES[k] or {}).name; n = ns.isStr(n) and n or tostring(k); return n:match("–%s*(.+)$") or n end
function ns._WhoPick(v)
  local _, mine = UnitClass("player")
  local c, k = v:match("^(%u+):(.+)$")
  hub.topClass = c ~= mine and c or false
  hub.topSpec = (c ~= mine or k ~= ns:GetProfileKey()) and k or false
end
-- Plusieurs listes pour un même arbre de talents : chacune son icône
local KEY_ICON = { WARRIOR_FURY_2H = "INV_Axe_09", PALADIN_SHOCK = "Spell_Holy_SearingLight", HUNTER_SV_WEAVE = "INV_Spear_02",
  HUNTER_SV_MELEE = "Ability_MeleeDamage", ROGUE_COMBAT = "Spell_Shadow_RitualOfSacrifice", ROGUE_COMBAT_VENOM = "Ability_Poisons",
  ROGUE_SUB = "Spell_Shadow_LifeDrain", ROGUE_HEMO_SF = "Ability_Stealth", MAGE_ARCANE_FIRE = "Spell_Fire_FlameBolt",
  MAGE_FROSTFIRE = "Ability_Mage_FrostFireBolt", MAGE_FROST_AM = "Spell_Shadow_SiphonMana", WARLOCK_SMRUIN = "Spell_Shadow_ShadowBolt",
  WARLOCK_DEMO_FIRE = "Spell_Fire_Immolation", DRUID_FERAL = "Ability_Druid_CatForm", DRUID_BEAR = "Ability_Racial_BearForm" }
function ns._KeyIcon(k)
  if KEY_ICON[k] then return "Interface\\Icons\\" .. KEY_ICON[k] end
  local class = (ns.PROFILES[k] or {}).class
  local names, tree = ns.CLASS_SPECS[class or ""], ns._TreeOfKey(k)
  return names and tree and ns.SpecIcon({ ms = names[tree] }, class) or classIcon(class)
end
-- Refaite le 23/12/2026 (« moyen de mieux faire pour les filtres de classe et spé ») : les classes toujours en couleur, celle
-- qui est choisie entourée de sa couleur et nommée ; chaque spé est un bouton avec son icône et son nom.
local ICON, GAP, PILL = 32, 6, 30
ns.WHO_H = ICON + 8 + PILL -- hauteur des deux rangées
local function classRGB(c)
  local k = RAID_CLASS_COLORS and RAID_CLASS_COLORS[c]
  if k and ns.isNum(k.r) then return { k.r, k.g, k.b } end
  return accent()
end
-- Une barre par page (Améliorations, liste BiS de la page Équipement) ; after : ce qu'il faut redessiner après un clic
function ns._WhoBar(parent, after)
  local f = CreateFrame("Frame", nil, parent)
  f:SetSize(9 * (ICON + GAP), ns.WHO_H)
  f.classes, f.specs = {}, {}
  local function wire(b)
    b.on, b.color = false, false
    b:SetScript("OnEnter", function()
      b.Look(true)
      GameTooltip:SetOwner(b, "ANCHOR_TOP"); GameTooltip:SetText(b.name, 1, 0.82, 0)
      if b.own then GameTooltip:AddLine(b.own, 0.6, 0.6, 0.6) end
      GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() b.Look(false); GameTooltip:Hide() end)
    b:SetScript("OnClick", function() if b.on then return end ns._WhoPick(b.pick); resetScroll(); after() end)
    b:Show()
    return b
  end
  local function classButton(i)
    local b = f.classes[i]
    if b then return b end
    b = CreateFrame("Button", nil, f); f.classes[i] = b
    b:SetSize(ICON, ICON); b:SetPoint("TOPLEFT", (i - 1) * (ICON + GAP), 0)
    b.edge = b:CreateTexture(nil, "BACKGROUND"); b.edge:SetAllPoints()
    b.tex = b:CreateTexture(nil, "ARTWORK"); b.tex:SetPoint("TOPLEFT", 2, -2); b.tex:SetPoint("BOTTOMRIGHT", -2, 2)
    b.tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    function b.Look(over)
      b.tex:SetAlpha((b.on or over) and 1 or 0.7)
      local c = (b.on or over) and b.color or skin().border
      b.edge:SetColorTexture(c[1], c[2], c[3], 1)
    end
    return wire(b)
  end
  local function specButton(i)
    local b = f.specs[i]
    if b then return b end
    b = CreateFrame("Button", nil, f); f.specs[i] = b
    b:SetHeight(PILL); b.box = box(b, "BACKGROUND", 6)
    b.tex = b:CreateTexture(nil, "ARTWORK"); b.tex:SetSize(PILL - 8, PILL - 8); b.tex:SetPoint("LEFT", 4, 0)
    b.tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    b.label = text(b, "GameFontHighlight", 13, "medium"); b.label:SetPoint("LEFT", PILL + 2, 0); b.label:SetWordWrap(false)
    function b.Look(over)
      local s, t, c = skin(), ns._Tones(), b.color
      b.box:SetColors((b.on or over) and s.hover or t.card, b.on and c or s.border)
      b.label:SetTextColor(rgb(b.on and c or over and s.text or s.muted))
    end
    return wire(b)
  end
  f.name = text(f, "GameFontNormal", 15, "medium"); f.name:SetJustifyH("LEFT"); f.name:SetWordWrap(false)
  function f.Fill(class, key)
    local _, mine = UnitClass("player")
    local own, color = ns:GetProfileKey(), classRGB(class)
    local order = { mine }
    for _, c in ipairs(CLASS_ORDER) do if c ~= mine then order[#order + 1] = c end end
    for i, c in ipairs(order) do
      local b = classButton(i)
      b.on, b.name, b.own = c == class, ns.Tr(className(c)), c == mine and ns.FrEn("Ta classe", "Your class") or nil
      b.pick, b.color = c .. ":" .. tostring(c == mine and own or classBisKeys(c)[1]), classRGB(c)
      b.tex:SetTexture(classIcon(c)); b.Look(false)
    end
    f.name:ClearAllPoints(); f.name:SetPoint("LEFT", f.classes[#order], "RIGHT", 12, 0)
    f.name:SetText(ns.Tr(className(class))); f.name:SetTextColor(rgb(color))
    local keys = class == mine and ns:ClassProfileKeys() or classBisKeys(class)
    -- Place de la liste ; si tous les noms n'y tiennent pas, seule la spé choisie garde le sien (les autres au survol)
    local room = tonumber((f.right or parent):GetWidth()) or 0
    local widths, total = {}, 0
    for i, k in ipairs(keys) do
      local b = specButton(i)
      b.on, b.name, b.own = k == key, ns.Tr(short(k)), k == own and ns.FrEn("Ta spé", "Your spec") or nil
      b.pick, b.color = class .. ":" .. k, color
      b.tex:SetTexture(ns._KeyIcon(k)); b.label:SetText(b.name)
      widths[i] = PILL + 14 + (tonumber(b.label:GetStringWidth()) or 0)
      total = total + widths[i] + GAP
    end
    f.tight = room > 100 and total - GAP > room
    local x = 0
    for i = 1, #keys do
      local b = f.specs[i]
      local named = b.on or not f.tight
      local w = named and widths[i] or PILL
      b:SetWidth(w); b:ClearAllPoints(); b:SetPoint("TOPLEFT", x, -(ICON + 8)); x = x + w + GAP
      b.label:SetShown(named); b.Look(false); b:Show()
    end
    for i = #keys + 1, #f.specs do f.specs[i]:Hide() end
    f:Show()
  end
  return f
end
local whoBar
local function whoTool(class, key)
  if not whoBar then
    whoBar = ns._WhoBar(hub.body, function() ns:ShowHub("upgrades") end)
    whoBar:SetPoint("TOPLEFT", hub.body, "TOPLEFT", 0, LIST_TOP)
    whoBar.right = hub.scroll -- (les spés s'arrêtent où finit la liste)
    ns._EXTRA_VIEWS = ns._EXTRA_VIEWS or {}; ns._EXTRA_VIEWS.who = whoBar; ns._WhoFrame = whoBar
  end
  whoBar.Fill(class, key)
  placeList(LIST_TOP - ns.WHO_H - 8)
end
local function otherClassBisPage(class)
  local keys = classBisKeys(class)
  local key = hub.topSpec
  local valid = false
  for _, k in ipairs(keys) do if k == key then valid = true end end
  if not valid then key = keys[1]; hub.topSpec = key end
  local prof = ns.PROFILES[key] or {}
  local specName = ns.isStr(prof.name) and (prof.name:match("–%s*(.+)$") or prof.name) or ""
  hub.pageTitle:SetText("Améliorations · BiS par emplacement")
  hub.pageSub:SetText(className(class) .. " " .. specName .. ns.FrEn(" : le choix des sources de confiance, emplacement par emplacement.", ": the picks of trusted sources, slot by slot."))
  clearToolbar()
  whoTool(class, key)
  local list = {}
  for _, g in ipairs(key and ns:OtherClassBis(key) or {}) do
    list[#list + 1] = { header = g.label }
    for _, x in ipairs(g.items) do
      local d = ns.DBItem(x.id)
      list[#list + 1] = { id = x.id, sub = (d and ns:SourceText(d) or "") .. "  ·  |cffffd100" .. x.why .. "|r",
        right = "BiS " .. x.rank, rightColor = x.rank == 1 and { 1, 0.5, 0 } or ns.QTEXT[4] }
    end
  end
  showRows(list, "Aucune liste pour cette spé.")
end
-- Niveau où une pièce s'obtient : « niv. 56 » s'il est écrit (sur la pièce, ou connu pour sa quête), « vers niv. 55 » s'il
-- est seulement estimé d'après son niveau d'objet (ns.LevelToGet)
local function levelText(d)
  local l = ns.LevelToGet(d)
  local q = ns.isStr(d.src) and d.src:match("^q:%-?%d*:(%d+)")
  local sure = l == d.req and l > 1 or q and l == (ns.QUEST_ITEM_LEVELS or {})[tonumber(q)]
  return sure and ns.FrEn("niv. ", "lvl ") .. l or ns.FrEn("vers niv. ", "around lvl ") .. l, l
end
local function bisPage()
  local _, myClass = UnitClass("player")
  if hub.topClass == myClass then hub.topClass = false end
  if type(hub.topClass) == "string" then return otherClassBisPage(hub.topClass) end
  local keys = ns:ClassProfileKeys()
  local key = hub.topSpec
  local valid = false
  for _, k in ipairs(keys) do if k == key then valid = true end end
  if not valid then key = ns:GetProfileKey(); hub.topSpec = false end
  local prof = ns.PROFILES[key] or {}
  local specName = ns.isStr(prof.name) and (prof.name:match("–%s*(.+)$") or prof.name) or ""
  hub.pageTitle:SetText("Améliorations · BiS par emplacement")
  -- Liste suivie : avant raid ou raid (demandé le 18/12/2026) ; elle vaut aussi pour les rangs des infobulles
  local mode = ns:BisMode()
  local noRaid = mode == "raid" and not ns:BisSourceRanking(key)
  local pvpList = mode == "pvp" and ns:BisSourceRanking(key)
  local myLvl = UnitLevel("player") or 60
  hub.pageSub:SetText((myLvl < 60 and ns.FrEn("Objectif du niveau 60. ", "Goal for level 60. ") or "") .. (pvpList and ("Les meilleurs objets pour te battre contre des joueurs en " .. specName .. ", d'après ForeverDB ; le grade requis est indiqué.")
    or mode == "pvp" and ("Les meilleurs objets pour te battre contre des joueurs en " .. specName .. ", rangés par tes poids de stats ; le grade requis est indiqué.")
    or noRaid and ("Pas encore de liste de raid des guides pour " .. specName .. " : les objets, butin de raid compris, sont classés par tes poids de stats.")
    or myLvl < 60 and ns.FrEn("Ce que tu peux porter maintenant : « Mes 3 meilleures ».", "What you can wear now: \"My top 3\".")
    or ("Les 5 meilleurs objets de chaque emplacement pour " .. specName .. (mode == "raid" and ", butin de raid compris" or ", sans le butin de raid") ..
    " (les choix des guides, comme dans l'onglet BiS) ; ta pièce portée dessous si elle n'en fait pas partie.")))
  clearToolbar()
  ns._ToolChoice(1, "Liste", ns.GEAR_MODES, mode, function(v) resetScroll(); ns:PickGearMode(v) end).tip = "Avant raid : donjons, artisanat, réputation, monde. Raid : avec le butin de raid. JcJ : hors raid, rangé pour te battre contre des joueurs, récompenses de grade comprises. Étoiles, gains et enchantements suivent ce choix."
  whoTool(myClass, key)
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
  toolButton(2, "Emplacement : " .. slotLabel .. " ▾", 150, function(self) openSlotMenu(self) end)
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
  -- (29/12/2026 : le même ordre que l'onglet BiS, les choix des guides d'abord)
  local ok, top, guides = pcall(ns.SlotChoices, ns, BIS_N, key)
  if not ok or type(top) ~= "table" then top, guides = {}, false end
  local function rankText(r, pair) return "BiS " .. r .. (pair and " (paire)" or "") end
  local function rankColor(r) return r == 1 and { 1, 0.5, 0 } or (r <= 3 and ns.QTEXT[4] or (r <= BIS_N and ns.QTEXT[3] or { 0.62, 0.62, 0.62 })) end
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
        local lvlTxt, lvl = "", 0
        if d and myLvl < 60 then lvlTxt, lvl = levelText(d) end
        list[#list + 1] = { id = x.id,
          sub = (lvl > myLvl and "|cff9a9a9a" .. lvlTxt .. "|r · " or "") .. (d and ns:SourceText(d) or "") .. (#tags > 0 and ("  ·  " .. table.concat(tags, " · ")) or ""),
          right = rankText(x.rank, x.pair), rightColor = rankColor(x.rank), right2 = string.format("score %.1f", x.score) }
      end
      -- Ta pièce portée hors des 5 BiS : juste dessous, avec son rang et l'écart au BiS 1
      for _, l in ipairs(wornBy[g.key] or {}) do
        local id = ns.GetItemID(l)
        if id and not shown[id] then
          local okR, r, pair, cited = pcall(ns.ChoiceRank, ns, l, key)
          if guides and not (okR and cited) then okR, r = true, false end -- (les guides ne la citent pas : pas de rang)
          local sc = ns:RankScore(l, key)
          local best = g.items[1] and g.items[1].score
          list[#list + 1] = { link = l, id = id,
            sub = "|cff40ff40ta pièce portée|r" .. ((sc and best and best > 0) and string.format("  ·  %.0f %% du BiS 1", sc / best * 100) or ""),
            right = (okR and r) and rankText(r, pair) or (guides and "hors guides" or "?"), rightColor = (okR and r) and rankColor(r) or nil,
            right2 = sc and string.format("score %.1f", sc) or "" }
        end
      end
    end
  end
  showRows(list, "Aucun objet classé pour cette spé.")
end
PAGE_FUNCS.upgrades = bisPage
-- Tes 3 meilleures améliorations de chaque emplacement, d'après ce qu'elles te rapportent (objets disponibles à ton niveau)
PAGE_FUNCS.best3 = function()
  hub.pageTitle:SetText("Mes 3 meilleures")
  hub.pageSub:SetText("Pour chaque emplacement, les trois objets qui t'améliorent le plus, disponibles maintenant à ton niveau.")
  clearToolbar()
  local ok, res = pcall(ns.BestInGame, ns, 3)
  local list = {}
  for _, r in ipairs(ok and res or {}) do
    if r.list and #r.list > 0 then
      list[#list + 1] = { header = GROUP_LABEL[r.group.key] or r.group.key, count = #r.list }
      for i = 1, math.min(3, #r.list) do
        local x = r.list[i]
        list[#list + 1] = { id = x.d.id, sub = ns:SourceText(x.d), right = string.format("%+.1f", x.gain), rightColor = { 0.12, 1, 0.2 },
          right2 = string.format("%+.0f %%", x.pct or 0) }
      end
    end
  end
  showRows(list, "Rien ne t'améliore pour l'instant : bravo !")
end
-- (24/12/2026) Ensemble complet : les pièces qui vont le mieux ensemble (EnsembleComplet.lua)
PAGE_FUNCS.fullset = function()
  hub.pageTitle:SetText("Ensemble complet")
  clearToolbar()
  -- Minimums : un seul bouton, la liste des stats avec leur valeur ; un choix ouvre la saisie (0 : plus de minimum)
  local mins = ns:GearMins() or {}
  local nMin, entries = 0, {}
  for _, st in ipairs(ns.GEAR_MIN_STATS) do
    local v = mins[st[1]]
    if v then nMin = nMin + 1 end
    entries[#entries + 1] = { st[1], ns.Tr(st[2]) .. (v and (" : " .. v) or "") }
  end
  if nMin > 0 then entries[#entries + 1] = { "none", ns.Tr("Aucun minimum") } end
  ns._ToolMenu(1, nMin > 0 and string.format(ns.Tr("Minimums (%d)"), nMin) or ns.Tr("Minimums"), entries, function(k)
    if k == "none" then
      for _, st in ipairs(ns.GEAR_MIN_STATS) do ns:SetGearMin(st[1], 0) end
      return ns:RefreshHub()
    end
    local label
    for _, st in ipairs(ns.GEAR_MIN_STATS) do if st[1] == k then label = ns.Tr(st[2]) end end
    ns.Ask({ text = string.format(ns.Tr("%s : combien au moins sur ton équipement ? (0 : pas de minimum)"), label or k), edit = tostring(mins[k] or ""), max = 4,
      accept = ns.FrEn("Valider", "OK"), onAccept = function(txt)
        ns:SetGearMin(k, tonumber((tostring(txt or ""):gsub("[^%d]", ""))) or 0); ns:RefreshHub()
      end })
  end).tip = "Une stat à garder au-dessus d'une valeur : résistance au feu, endurance… L'ensemble la respecte d'abord."
  local ok, r = pcall(ns.BestFullSet, ns)
  if not ok or type(r) ~= "table" or #r.rows == 0 then
    hub.pageSub:SetText("Les pièces qui vont le mieux ensemble pour ta spé, à ton niveau.")
    return showRows({}, "Rien à proposer pour l'instant.")
  end
  -- Résumé : le gain, le toucher face à son plafond, les bonus d'ensemble
  local parts = {}
  if r.changes == 0 then parts[#parts + 1] = ns.Tr("Tu portes déjà le meilleur ensemble.")
  else
    parts[#parts + 1] = string.format(ns.Tr("%s à changer"), ns.N(r.changes, ns.FrEn("pièce", "piece"), ns.FrEn("pièces", "pieces")))
      .. (r.pct and r.pct >= 0.5 and string.format(ns.FrEn(", +%.0f %% par rapport à ton équipement", ", +%.0f%% over your gear"), r.pct) or "")
  end
  if r.hit and r.hit.cap > 0 then
    parts[#parts + 1] = string.format(ns.FrEn("toucher %s %% sur %s %%", "hit %s%% of %s%%"),
      (string.format("%.1f", (r.hit.gear + r.hit.base) / r.hit.rpp):gsub("%.0$", "")), (string.format("%.1f", r.hit.cap / r.hit.rpp):gsub("%.0$", "")))
  end
  if r.exp and r.exp.cap > 0 and r.exp.gear + r.exp.base > 0 then
    parts[#parts + 1] = string.format(ns.FrEn("expertise %s %% sur %s %%", "expertise %s%% of %s%%"),
      (string.format("%.1f", (r.exp.gear + r.exp.base) / r.exp.rpp):gsub("%.0$", "")), (string.format("%.1f", r.exp.cap / r.exp.rpp):gsub("%.0$", "")))
  end
  for _, s in ipairs(r.sets) do
    -- (nom du jeu ; s'il ne répond pas encore : « bonus d'ensemble »)
    local nm
    if C_Item and C_Item.GetItemSetInfo then
      local okN, v = pcall(C_Item.GetItemSetInfo, s.id)
      if okN and type(v) == "string" and v ~= "" then nm = v end
    end
    parts[#parts + 1] = string.format(ns.FrEn("%s (%d pièces)", "%s (%d pieces)"), nm or ns.FrEn("bonus d'ensemble", "set bonus"), s.n)
  end
  -- Minimums : atteint en vert, manqué en rouge avec ce que l'ensemble donne au mieux
  for _, m in ipairs(r.mins or {}) do
    parts[#parts + 1] = (m.ok and "|cff40e060" or "|cffff5050") .. string.format(ns.FrEn("%s %d sur %d", "%s %d of %d"), ns.Tr(m.label), m.got, m.need) .. "|r"
  end
  hub.pageSub:SetText(ns.Tr("Les pièces qui vont le mieux ensemble pour ta spé, à ton niveau.") .. " " .. table.concat(parts, " · ") .. ".")
  if r.changes > 0 then
    toolButton(2, "Tout ajouter aux souhaits", 190, function()
      local w, n = ns:Wishlist(), 0
      for _, x in ipairs(r.rows) do if not x.worn and not w[x.id] then w[x.id] = true; n = n + 1 end end
      ns.Notice(n > 0 and string.format(ns.Tr("%s dans ta liste de souhaits."), ns.N(n, ns.FrEn("objet ajouté", "item added"), ns.FrEn("objets ajoutés", "items added")))
        or ns.Tr("Ils sont déjà tous dans ta liste de souhaits."))
      ns:RefreshHub()
    end).tip = "Les pièces de cet ensemble que tu ne portes pas encore"
  end
  local list = {}
  for _, x in ipairs(r.rows) do
    local d = ns.DBItem(x.id)
    list[#list + 1] = { id = x.id, link = (not d) and x.link or nil,
      sub = x.worn and (x.locked and ns.Tr("Déjà sur toi (emplacement verrouillé)") or ns.Tr("Déjà sur toi")) or (d and ns:SourceText(d)) or "",
      right = ns.Tr(GROUP_LABEL[x.group] or x.group), rightColor = x.worn and { 0.6, 0.6, 0.6 } or { 1, 0.82, 0.25 } }
  end
  showRows(list, "Rien à proposer pour l'instant.")
end
-- Ancien nom de page (commande, liens) : les BiS par emplacement d'Améliorations
PAGE_FUNCS.top = function() hub.page = "upgrades"; return bisPage() end

-- Budgets proposés (en pièces d'or) ; 0 = sans limite
local AH_BUDGETS = { 0, 10, 25, 50, 100, 250, 500, 1000 }
-- Filtres : emplacement et type (« » : tous)
local AH_SLOTS = { { "", "Tous" }, { "INVTYPE_HEAD", "Tête" }, { "INVTYPE_NECK", "Cou" }, { "INVTYPE_SHOULDER", "Épaules" },
  { "INVTYPE_CLOAK", "Dos" }, { "INVTYPE_CHEST", "Torse" }, { "INVTYPE_WRIST", "Poignets" }, { "INVTYPE_HAND", "Mains" },
  { "INVTYPE_WAIST", "Taille" }, { "INVTYPE_LEGS", "Jambes" }, { "INVTYPE_FEET", "Pieds" }, { "INVTYPE_FINGER", "Anneaux" },
  { "INVTYPE_TRINKET", "Bijoux" }, { "weapon", ns.FrEn("Armes", "Weapons") }, { "ranged", "Distance" } }
local AH_TYPES = { { "", "Tous" }, { "a1", "Tissu" }, { "a2", "Cuir" }, { "a3", "Mailles" }, { "a4", "Plaques" },
  { "w", ns.FrEn("Armes", "Weapons") }, { "j", "Bijoux, anneaux, cous, dos" } }
-- Camp d'un de tes personnages : lu à sa connexion, sinon d'après sa race (fiches plus anciennes) ; nil : on ne sait pas
local HORDE = { Orc = true, Scourge = true, Undead = true, Tauren = true, Troll = true, BloodElf = true, Goblin = true }
local ALLIANCE = { Human = true, Dwarf = true, NightElf = true, Gnome = true, Draenei = true, Worgen = true }
local function sideOf(rec)
  if rec.fac == "Horde" or rec.fac == "Alliance" then return rec.fac end
  return HORDE[rec.race or ""] and "Horde" or ALLIANCE[rec.race or ""] and "Alliance" or nil
end
ns._CharSide = sideOf -- (tests)
-- Tes autres personnages qui ont une fiche (équipement lu à leur dernière connexion), de ton camp (l'hôtel des ventes ne
-- passe pas d'un camp à l'autre), sauf ceux cachés de la page Personnages
local function altsWithGear()
  local me, out = ns.GuildMe and ns.GuildMe(), {}
  local mine = UnitFactionGroup and UnitFactionGroup("player")
  local realm = tostring(ns.charKey or ""):match("%-(.*)$") or ""
  for name, rec in pairs(ns:MyChars()) do
    if name ~= me and type(rec) == "table" and ns.isStr(rec.gear) and rec.gear ~= "" and rec.class
      and not ns.CharHidden(name) and not ns.CharHidden(name .. "-" .. realm) and not (mine and sideOf(rec) and sideOf(rec) ~= mine) then out[#out + 1] = name end
  end
  table.sort(out)
  return out
end
ns._AltsWithGear = altsWithGear -- (tests)
-- Clic sur une amélioration ou un souhait, hôtel des ventes ouvert : l'objet est cherché dans l'onglet FORGEVER et sa
-- ligne (cette variante-là, pour « … de l'aigle ») choisie ; l'achat reste à toi : « Acheter », puis « Confirmer », avec
-- la confirmation du jeu. Jamais d'achat sans ces clics.
local function ahBuyClick(id, suf)
  local GetInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo
  local ok, name = pcall(GetInfo or function() end, id)
  if not (ok and ns.isStr(name) and name ~= "") then
    if C_Item and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, id) end
    ns.Notice("Nom de l'objet pas encore reçu du jeu : clique à nouveau dans un instant.")
    return false
  end
  if not ns:IsAHOpen() then
    ns.Notice("Ouvre l'hôtel des ventes, puis clique à nouveau sur cet objet pour l'acheter.")
    return false
  end
  if ns.AHTabFind and ns.AHTabFind(name, { id = id, suf = suf }) then
    ns.Notice("Onglet FORGEVER de l'hôtel des ventes : clique sur « Acheter », puis confirme.")
    return true
  end
  ns.Notice("Achat impossible ici : ouvre l'onglet FORGEVER de l'hôtel des ventes.")
  return false
end
ns._AHBuyClick = ahBuyClick -- (tests)
-- Tris de la liste « Acheter » (une colonne chacun), et emplacements choisis (plusieurs à la fois)
local AH_SORTS = { { "gain", "Plus gros gain" }, { "value", "Meilleur gain pour le prix" }, { "price", "Prix" },
  { "real", ns.FrEn("Coût réel", "Real cost") }, { "level", "Niveau requis" }, { "slot", "Emplacement" }, { "name", "Nom" } }
local SLOT_ORDER = {}
for i, c in ipairs(AH_SLOTS) do SLOT_ORDER[c[1]] = i end
-- (le temps de la session, comme les autres filtres de la page) slots : emplacements choisis ; lo, hi : niveau requis
-- minPct : gain minimum, en % de ton score
local AHF = { slots = {} }
ns._AHHubFilters = AHF -- (tests)
local AH_MIN_GAINS = { 0, 2, 5, 10, 20 }
-- Coût réel d'une offre : son prix, moins ce qu'un marchand t'en redonnera le jour où tu la remplaces (un objet porté se
-- revend toujours au marchand). nil : prix de revente pas connu (ou objet que le marchand ne reprend pas).
function ns._AHRealCost(x)
  if not (x and ns.isNum(x.price) and x.price > 0) then return nil end
  local ok, sell = pcall(ns.VendorSellPrice, ns, x.id)
  if not (ok and ns.isNum(sell) and sell > 0) then return nil end
  return math.max(0, x.price - sell), sell
end
local function ahSlots() return AHF.slots end
-- Hôtel des ventes › Tendances : ce qui a baissé (à acheter), ce qui a monté (à vendre), et la moyenne par famille
local FAMILY_NAMES = { cloth = { "Tissus", "Cloth" }, metal = { "Minerais, barres et pierres", "Ore, bars and stone" }, herb = { "Herbes", "Herbs" },
  leather = { "Cuirs et peaux", "Leather and hides" }, enchant = { "Composants d'enchantement", "Enchanting materials" } }
local FAMILY_ICONS = { cloth = "Interface\\Icons\\INV_Fabric_Linen_01", metal = "Interface\\Icons\\INV_Ore_Copper_01", herb = "Interface\\Icons\\INV_Misc_Flower_02",
  leather = "Interface\\Icons\\INV_Misc_LeatherScrap_03", enchant = "Interface\\Icons\\INV_Enchant_DustStrange" }
local function pctText(p) return (p >= 0 and "+" or "−") .. string.format("%.0f %%", math.abs(p)) end
function ns._AHTrendView(scanTxt)
  local t = ns:AHTrends()
  local M = ns.MoneyText
  local GREEN, RED = { 0.35, 1, 0.45 }, { 1, 0.45, 0.4 }
  local best, worst = t.down[1], t.up[1]
  ns._Hero({ icon = "Interface\\Icons\\INV_Misc_Coin_03", over = ns.FrEn("Les prix qui bougent", "Prices on the move"),
    title = t.n > 0 and ns.FrEn(#t.down .. " en baisse, " .. #t.up .. " en hausse", #t.down .. " down, " .. #t.up .. " up") or ns.FrEn("Pas encore de tendance", "No trend yet"),
    line = t.n > 0 and ns.FrEn("Composants et consommables, comparés à leur prix habituel", "Materials and consumables, compared with their usual price")
      or ns.FrEn("Il faut des prix lus sur plusieurs jours", "Prices read over several days are needed"),
    stats = { { t.n, ns.FrEn("prix suivis", "prices followed") },
      { best and pctText(best.pct) or "—", ns.FrEn("la plus forte baisse", "biggest drop"), best and GREEN or nil },
      { worst and pctText(worst.pct) or "—", ns.FrEn("la plus forte hausse", "biggest rise"), worst and RED or nil } },
    none = ns.FrEn("Lis les prix à l'hôtel des ventes plusieurs jours de suite : les hausses et les baisses s'afficheront ici.",
      "Read the auction house prices several days in a row: rises and drops will show up here.") })
  local list = {}
  local function row(x, color)
    return { id = x.id, right = pctText(x.pct), rightColor = color, right2 = M(x.now),
      sub = ns.FrEn("D'habitude ", "Usually ") .. M(math.floor(x.usual + 0.5)) .. (x.old and ns.FrEn(" · hier ", " · yesterday ") or ns.FrEn(" · maintenant ", " · now ")) .. M(x.now),
      tipLines = { ns.FrEn("Prix habituel : celui du milieu des ", "Usual price: the middle one of the last ") .. x.days .. ns.FrEn(" derniers jours lus", " days read") } }
  end
  if #t.fam > 0 then
    list[#list + 1] = { header = ns.FrEn("Par famille", "By family"), count = #t.fam }
    for _, f in ipairs(t.fam) do
      local flat = math.abs(f.pct) < 1
      list[#list + 1] = { rawTitle = true, title = ns.FrEn(FAMILY_NAMES[f.key][1], FAMILY_NAMES[f.key][2]), icon = FAMILY_ICONS[f.key],
        sub = ns.N(f.n, ns.FrEn("prix suivi", "price followed"), ns.FrEn("prix suivis", "prices followed")),
        right = flat and ns.FrEn("stable", "steady") or pctText(f.pct), rightColor = flat and { 0.7, 0.7, 0.72 } or f.pct > 0 and RED or GREEN,
        right2 = ns.FrEn("en moyenne", "on average") }
    end
  end
  if #t.down > 0 then
    list[#list + 1] = { header = ns.FrEn("En baisse : le moment d'acheter", "Down: time to buy"), count = #t.down }
    for i, x in ipairs(t.down) do if i <= 40 then list[#list + 1] = row(x, GREEN) end end
  end
  if #t.up > 0 then
    list[#list + 1] = { header = ns.FrEn("En hausse : le moment de vendre", "Up: time to sell"), count = #t.up }
    for i, x in ipairs(t.up) do if i <= 40 then list[#list + 1] = row(x, RED) end end
  end
  hub.pageSub:SetText(scanTxt .. ns.FrEn(" · Écart avec le prix habituel des 14 derniers jours.", " · Gap with the usual price of the last 14 days."))
  showRows(list, t.n > 0 and ns.FrEn("Aucun prix ne s'écarte de son prix habituel aujourd'hui.", "No price is away from its usual price today.")
    or ns.FrEn("Pas encore assez de jours de prix : reviens lire les prix demain.", "Not enough days of prices yet: come back and read the prices tomorrow."))
end
-- Hôtel des ventes › Portefeuille (24/12/2026) : ce que tes achats t'ont rapporté une fois revendus, et ce qu'il te reste
function ns._AHPortfolioView(scanTxt)
  local p = ns:AHPortfolio(30)
  local M = ns.MoneyText
  local GREEN, RED, GREY = { 0.35, 1, 0.45 }, { 1, 0.45, 0.4 }, { 0.7, 0.7, 0.72 }
  local function signed(v) return (v >= 0 and "+" or "−") .. M(math.floor(math.abs(v) + 0.5)) end
  local soldN = 0
  for _, x in ipairs(p.rows) do if x.sold > 0 then soldN = soldN + 1 end end
  ns._Hero({ icon = "Interface\\Icons\\INV_Misc_Bag_10", over = ns.FrEn("Tes achats des 30 derniers jours", "Your purchases of the last 30 days"),
    title = p.n == 0 and ns.FrEn("Aucun achat noté", "No purchase recorded")
      or soldN > 0 and (ns.FrEn("Gain réel : ", "Real profit: ") .. signed(p.gain)) or ns.FrEn("Rien de revendu pour l'instant", "Nothing resold yet"),
    line = p.n > 0 and ns.FrEn("Ce que tu as reçu, commission retirée, moins ce que tu avais payé", "What you received, fee removed, minus what you had paid") or nil,
    stats = { { M(math.floor(p.paid + 0.5)), ns.FrEn("dépensés", "spent") },
      { M(math.floor(p.back + 0.5)), ns.FrEn("reçus à la revente", "received from resale") },
      { M(math.floor(p.tied + 0.5)), ns.FrEn("pas encore revendus", "not resold yet") } },
    none = p.n == 0 and ns.FrEn("Achète à l'hôtel des ventes : chaque achat est noté, et tu verras ici ce que la revente te rapporte vraiment.",
      "Buy at the auction house: each purchase is recorded, and you will see here what reselling really earns you.") or nil })
  local list, held = {}, {}
  local function row(x)
    local unit = M(math.floor(x.avg + 0.5))
    local r = { id = x.id, link = x.suf and x.link or nil, tipLines = { ns.FrEn("Prix d'achat moyen : ", "Average purchase price: ") .. unit,
      ns.FrEn("Seules les reventes faites après l'achat comptent.", "Only resales made after the purchase count.") } }
    if x.mixed then r.tipLines[#r.tipLines + 1] = ns.FrEn("Tu as acheté plusieurs variantes de cet objet : leurs reventes ne sont pas comptées ici.", "You bought several variants of this item: their resales are not counted here.") end
    if x.sold > 0 then
      r.sub = string.format(ns.FrEn("Acheté %d à %s · revendu %d pour %s", "Bought %d at %s · resold %d for %s"), x.bought, unit, x.sold, M(math.floor(x.back + 0.5)))
        .. (x.left > 0 and string.format(ns.FrEn(" · reste %d", " · %d left"), x.left) or "")
      r.right, r.rightColor, r.right2 = signed(x.gain), x.gain >= 0 and GREEN or RED, x.gain >= 0 and ns.FrEn("gain réel", "real gain") or ns.FrEn("perte", "loss")
    else
      r.sub = string.format(ns.FrEn("Acheté %d à %s", "Bought %d at %s"), x.bought, unit) .. (x.now and (ns.FrEn(" · aujourd'hui ", " · today ") .. M(x.now)) or "")
      if x.latent then
        r.right, r.rightColor, r.right2 = signed(x.latent), x.latent >= 0 and GREEN or RED, ns.FrEn("si tu vends aujourd'hui", "if you sell today")
        r.tipLines[#r.tipLines + 1] = ns.FrEn("Prix du jour, commission retirée, moins ton prix d'achat.", "Today's price, fee removed, minus your purchase price.")
      else
        r.right, r.rightColor, r.right2 = M(math.floor(x.paid + 0.5)), GREY, ns.FrEn("payé", "paid")
      end
    end
    return r
  end
  if soldN > 0 then
    list[#list + 1] = { header = ns.FrEn("Revendus", "Resold"), count = soldN }
    for _, x in ipairs(p.rows) do if x.sold > 0 and #list <= 60 then list[#list + 1] = row(x) end end
  end
  for _, x in ipairs(p.rows) do if x.sold == 0 then held[#held + 1] = x end end
  if #held > 0 then
    list[#list + 1] = { header = ns.FrEn("Pas encore revendus", "Not resold yet"), count = #held }
    for i, x in ipairs(held) do if i <= 60 then list[#list + 1] = row(x) end end
  end
  hub.pageSub:SetText(scanTxt .. ns.FrEn(" · Tous tes personnages de ce royaume.", " · All your characters on this realm."))
  showRows(list, ns.FrEn("Aucun achat à l'hôtel des ventes ces 30 derniers jours.", "No auction house purchase in the last 30 days."))
end
PAGE_FUNCS.ah = function()
  local alts = altsWithGear()
  if hub.ahFor and not ns:MyChars()[hub.ahFor] then hub.ahFor = false end
  -- (gros relevé : calculé un peu à chaque image, la page se refait quand la liste est prête)
  local ups, t, busy
  if hub.ahFor then ups, t, busy = ns:AHUpgradesFor(hub.ahFor, true) else ups, t, busy = ns:AHUpgrades({ maxLevel = AHF.hi, soon = true }) end
  local budget = math.floor((tonumber(ns.db.ahBudget) or 0) * 10000)
  local sortBy = ns.db.ahSort or "gain"
  local slots = ahSlots()
  local nSlots = 0
  for _ in pairs(slots) do nSlots = nSlots + 1 end
  hub.pageTitle:SetText("Hôtel des ventes")
  local scanTxt = ns:IsScanning() and (ns.ahStatus or "Lecture en cours…")
    or ((t and t > 0) and ("Prix lus le " .. date(ns.FrEn("%d/%m à %H:%M", "%m/%d at %H:%M"), t)) or "Prix pas encore lus")
  -- Prix lus par la guilde (GuildAH.lua)
  local gcount, gtime, gwho = 0, 0, nil
  if ns.AHGuildInfo then gcount, gtime, gwho = ns:AHGuildInfo() end
  if gcount > 0 and not ns:IsScanning() then
    scanTxt = scanTxt .. string.format(" · Guilde : %d prix, dernier lu par %s le %s", gcount, ns.ShortName(gwho or "?"), date(ns.FrEn("%d/%m à %H:%M", "%m/%d at %H:%M"), gtime))
  end
  if busy then scanTxt = scanTxt .. " · Calcul des améliorations en vente…" end
  hub.pageSub:SetText(scanTxt .. (ns:IsAHOpen() and (ns:IsScanning() and "" or " · Hôtel des ventes ouvert : clique sur « Lire les prix ».")
    or " · Ouvre l'hôtel des ventes pour actualiser les prix."))
  clearToolbar()
  -- Deux vues : ce qu'il faut acheter (améliorations) / ce qu'il faut vendre (tes sacs, revente)
  -- Trois vues : ce qu'il faut acheter (améliorations), ce qu'il faut vendre (tes sacs, revente), et les prix qui bougent
  -- (un seul bouton à trois choix : la ligne du titre garde quatre boutons au plus)
  -- (24/12/2026 : une quatrième vue, « Portefeuille », ce que tes achats t'ont rapporté)
  ns._ToolChoice(1, "", { { "buy", "Acheter" }, { "sell", "Vendre" }, { "trend", "Tendances" }, { "wallet", "Portefeuille" } },
    hub.ahWallet and "wallet" or hub.ahTrend and "trend" or hub.ahVendor and "sell" or "buy", function(v)
    hub.ahVendor, hub.ahTrend, hub.ahWallet = v == "sell", v == "trend", v == "wallet"
    resetScroll(); ns:ShowHub("ah")
  end)
  if hub.ahWallet then return ns._AHPortfolioView(scanTxt) end
  if hub.ahTrend then
    local scan = ns:IsScanning() or (ns.IsReagentScanning and ns:IsReagentScanning())
    toolButton(2, scan and "Lecture…" or "Lire les prix", 110, function() ns:ScanAH() end):SetUsable(ns:IsAHOpen() and not scan)
    return ns._AHTrendView(scanTxt)
  end
  local n = 1
  if not hub.ahVendor then
    -- Tri, budget et filtres dans une seule liste ; le bouton dit combien sont en place
    n = 2
    local cur = tonumber(ns.db.ahBudget) or 0
    local on = (cur > 0 and 1 or 0) + (ns.db.ahDeals and 1 or 0) + (nSlots > 0 and 1 or 0) + (hub.ahType and 1 or 0)
      + ((AHF.lo or AHF.hi) and 1 or 0) + ((AHF.minPct or 0) > 0 and 1 or 0)
    toolButton(2, (on > 0 and ("Filtres (" .. on .. ")") or "Trier et filtrer") .. " ▾", 130, function(self)
      local entries = { { header = "Trier" } }
      for _, c in ipairs(AH_SORTS) do entries[#entries + 1] = { "sort:" .. c[1], c[2], on = sortBy == c[1] } end
      entries[#entries + 1] = { "rev", "Ordre inversé", on = ns.db.ahSortRev and true or false }
      entries[#entries + 1] = { header = "Afficher" }
      entries[#entries + 1] = { "deals", "Bonnes affaires seulement", on = ns.db.ahDeals }
      entries[#entries + 1] = { "real", ns.FrEn("Le coût réel de chaque offre", "The real cost of each offer"), on = not ns.db.ahNoRealCost }
      entries[#entries + 1] = { header = "Niveau requis" }
      local top = AHF.hi or (ns:PlayerInfo() or {}).level or 60 -- (pas de maximum choisi : ton niveau)
      entries[#entries + 1] = { "lvl:", (AHF.lo or AHF.hi) and ns.FrEn(string.format("Niveaux %d à %d", AHF.lo or 1, top),
        string.format("Levels %d to %d", AHF.lo or 1, top)) or "Choisir une fourchette…", on = (AHF.lo or AHF.hi) and true or false }
      if AHF.lo or AHF.hi then entries[#entries + 1] = { "lvl:me", "Jusqu'à mon niveau" } end
      entries[#entries + 1] = { column = true }
      entries[#entries + 1] = { header = "Prix maximum" }
      local listed = false
      for _, v in ipairs(AH_BUDGETS) do
        listed = listed or v == cur
        entries[#entries + 1] = { "budget:" .. v, v > 0 and ns.MoneyText(v * 10000) or "Illimité", on = cur == v }
      end
      entries[#entries + 1] = { "budget:ask", listed and "Autre montant…" or ns.FrEn(ns.MoneyText(math.floor(cur * 10000)) .. " (changer…)", ns.MoneyText(math.floor(cur * 10000)) .. " (change…)"), on = not listed }
      entries[#entries + 1] = { header = ns.FrEn("Gain minimum", "Minimum gain") }
      for _, v in ipairs(AH_MIN_GAINS) do
        entries[#entries + 1] = { "min:" .. v, v > 0 and string.format(ns.FrEn("+%d %% ou plus", "+%d%% or more"), v) or ns.FrEn("Tous les gains", "Any gain"), on = (AHF.minPct or 0) == v }
      end
      entries[#entries + 1] = { column = true }
      entries[#entries + 1] = { header = "Emplacements" }
      for _, c in ipairs(AH_SLOTS) do
        if c[1] == "" then entries[#entries + 1] = { "slot:", c[2], on = nSlots == 0 }
        else entries[#entries + 1] = { "slot:" .. c[1], c[2], on = slots[c[1]] and true or false } end
      end
      entries[#entries + 1] = { column = true }
      entries[#entries + 1] = { header = "Type" }
      for _, c in ipairs(AH_TYPES) do entries[#entries + 1] = { "type:" .. c[1], c[2], on = (hub.ahType or "") == c[1] } end
      if on > 0 then table.insert(entries, 1, { "clear", "Effacer les filtres" }) end
      local function again() resetScroll(); ns:ShowHub("ah") end
      openChoiceMenu(self, entries, function(k)
        local what, v = k:match("^(%a+):?(.*)$")
        if what == "sort" then ns.db.ahSort = v
        elseif what == "rev" then ns.db.ahSortRev = not ns.db.ahSortRev or nil
        elseif what == "clear" then ns.db.ahDeals, ns.db.ahBudget, AHF.slots, hub.ahType, AHF.lo, AHF.hi, AHF.minPct = nil, nil, {}, false, nil, nil, nil
        elseif what == "deals" then ns.db.ahDeals = not ns.db.ahDeals
        elseif what == "real" then ns.db.ahNoRealCost = not ns.db.ahNoRealCost or nil
        elseif what == "min" then AHF.minPct = (tonumber(v) or 0) > 0 and tonumber(v) or nil
        elseif what == "budget" and v == "ask" then
          -- Prix maximum libre, en pièces d'or (« 12 », « 2.5 »)
          ns.Ask({ text = ns.Tr("Prix maximum, en pièces d'or :"), edit = cur > 0 and tostring(cur) or "", max = 8,
            onAccept = function(txt)
              local g = tonumber((tostring(txt or ""):gsub(",", ".")))
              ns.db.ahBudget = g and g > 0 and g or nil
              again()
            end })
          return
        elseif what == "budget" then ns.db.ahBudget = tonumber(v)
        elseif what == "lvl" and v == "me" then AHF.lo, AHF.hi = nil, nil
        elseif what == "lvl" then
          -- Fourchette de niveau requis : « 50-60 » (le maximum peut dépasser ton niveau, pour préparer la suite)
          local mine = (ns:PlayerInfo() or {}).level or 60
          ns.Ask({ text = ns.Tr("Niveau requis, du plus bas au plus haut (ex. 50-60) :"),
            edit = string.format("%d-%d", AHF.lo or 1, AHF.hi or mine), max = 7,
            onAccept = function(txt)
              local a, b = tostring(txt or ""):match("^%s*(%d+)%s*%-?%s*(%d*)%s*$")
              a, b = tonumber(a), tonumber(b)
              if a then
                b = b or a
                if a > b then a, b = b, a end
                AHF.lo = a > 1 and math.min(a, 60) or nil
                AHF.hi = b ~= mine and math.max(1, math.min(b, 60)) or nil
              end
              again()
            end })
          return
        elseif what == "slot" then
          if v == "" then AHF.slots = {} else slots[v] = not slots[v] or nil end
        else hub.ahType = v ~= "" and v or false end
        again()
      end)
    end)
  end
  -- Pour qui : toi, ou un de tes autres personnages
  if not hub.ahVendor and #alts > 0 then
    n = n + 1
    local who = { { false, ns.FrEn("Moi", "Me"), ns.FrEn("moi", "me") } }
    for _, a in ipairs(alts) do who[#who + 1] = { a, ns.ShortName(a) } end
    ns._ToolChoice(n, "Pour", who, hub.ahFor or false, function(v) hub.ahFor = v; resetScroll(); ns:ShowHub("ah") end).tip =
      "Les améliorations en vente pour un de tes autres personnages, d'après l'équipement lu à sa dernière connexion"
  end
  local scan = ns:IsScanning() or (ns.IsReagentScanning and ns:IsReagentScanning())
  toolButton(n + 1, scan and "Lecture…" or "Lire les prix", 110, function() ns:ScanAH() end):SetUsable(ns:IsAHOpen() and not scan)
  local M = ns.MoneyText
  local resale, cheaper, bags = ns:PriceCompareList()
  -- Chiffres clés
  local sellGain, sellN = 0, 0
  for _, c in ipairs(bags) do if c.better then sellGain = sellGain + c.better * c.count; sellN = sellN + 1 end end
  local bestUp, deals = 0, 0
  for _, x in ipairs(ups) do if (x.pct or 0) > bestUp then bestUp = x.pct end; if x.deal then deals = deals + 1 end end
  -- Des prix sont connus (lus par toi ou par ta guilde) : le conseil « lis les prix » n'a plus de sens
  local readAt = math.max(tonumber(t) or 0, gcount > 0 and tonumber(gtime) or 0)
  local nothing = readAt > 0 and string.format(ns.FrEn("Rien dans tes sacs ne se vend mieux à l'hôtel des ventes qu'au marchand, d'après les prix lus le %s.",
    "Nothing in your bags sells better at the auction house than to a vendor, going by the prices read on %s."), date(ns.FrEn("%d/%m à %H:%M", "%m/%d at %H:%M"), readAt)) or nil
  if hub.ahVendor then
    ns._Hero({ icon = "Interface\\Icons\\INV_Misc_Coin_02", over = ns.FrEn("Ce que tu as à vendre", "What you have to sell"),
      title = sellN > 0 and ns.FrEn("+ ", "+ ") .. M(math.floor(sellGain + 0.5)) or ns.FrEn("Rien de plus à gagner", "Nothing more to earn"),
      line = sellN > 0 and ns.FrEn("de plus en passant par l'hôtel des ventes", "more by going through the auction house") or ns.FrEn("Le marchand paie aussi bien", "The vendor pays just as well"),
      stats = { { sellN, ns.FrEn("à vendre à l'HV", "to sell at the AH"), sellN > 0 and { 0.35, 1, 0.45 } or nil }, { #resale, ns.FrEn("à acheter et revendre", "to buy and resell") }, { #cheaper, ns.FrEn("moins chers qu'au marchand", "cheaper than the vendor") } },
      none = sellN > 0 and ns.FrEn("Le détail est dans la liste, objet par objet.", "The details are in the list, item by item.") or nothing
        or ns.FrEn("Ouvre l'hôtel des ventes et lis les prix : ce qui rapporte s'affichera ici.", "Open the auction house and read the prices: what pays will show up here.") })
  else
    ns._Hero({ icon = "Interface\\Icons\\INV_Misc_Coin_01", over = hub.ahFor and ns.ShortName(hub.ahFor) or ns.FrEn("En vente pour toi", "On sale for you"),
      title = ns.N(#ups, ns.FrEn("amélioration en vente", "upgrade on sale"), ns.FrEn("améliorations en vente", "upgrades on sale")),
      line = gcount > 0 and gtime > (t or 0) and ns.FrEn("Derniers prix : ta guilde, le ", "Latest prices: your guild, ") .. date(ns.FrEn("%d/%m à %H:%M", "%m/%d at %H:%M"), gtime)
        or (t and t > 0) and ns.FrEn("Prix lus le ", "Prices read on ") .. date(ns.FrEn("%d/%m à %H:%M", "%m/%d at %H:%M"), t) or ns.FrEn("Prix pas encore lus", "Prices not read yet"),
      stats = { { bestUp > 0 and string.format("+%.0f %%", bestUp) or "—", ns.FrEn("le meilleur gain", "biggest upgrade"), bestUp > 0 and { 0.35, 1, 0.45 } or nil }, { deals, ns.FrEn("à bon prix", "good deals"), nil, ns.FrEn("à bon prix", "good deal") }, { sellN, ns.FrEn("objets à vendre dans tes sacs", "items to sell in your bags") } },
      none = ns.FrEn("Ouvre l'hôtel des ventes, puis clique sur « Lire les prix ».", "Open the auction house, then click \"Read prices\".") })
  end
  if hub.ahVendor then
    -- Où vendre ce que tu as dans tes sacs, puis les occasions marchand ↔ HV
    local function vrow(c, right, right2, color)
      local adv = table.concat(c.advice or {}, " ")
      return { id = c.id, sub = (c.count and (c.count .. " dans tes sacs · ") or "") .. "HV " .. (c.guess and ns.FrEn("environ ", "about ") or "") .. M(math.floor(c.ah + 0.5)) .. " l'unité"
          .. ((c.guess or c.wanted) and ns.FrEn(" · |cffc080ffrecherché par les enchanteurs|r", " · |cffc080ffwanted by enchanters|r") or "")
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
    hub.pageSub:SetText(scanTxt .. " · Prix de l'HV par unité ; gains calculés après la commission.")
    showRows(vl, nothing or "Pas encore de prix à comparer : lis les prix à l'hôtel des ventes, et passe chez des marchands (leurs prix sont notés).")
    return
  end
  local open = ns:IsAHOpen()
  local function row(x, prefix)
    local wish = ns:Wishlist()[x.id]
    local perGold = x.price and x.price > 0 and (x.gain / (x.price / 10000)) or nil
    -- Coût réel (coupé dans « Trier et filtrer ») : dit seulement quand la revente au marchand est connue
    local real, sell
    if not ns.db.ahNoRealCost then real, sell = ns._AHRealCost(x) end
    local tips = { open and "Clic : le préparer à l'achat dans l'onglet FORGEVER de l'hôtel des ventes"
      or "Hôtel des ventes ouvert, un clic le prépare à l'achat" }
    if x.guild then tips[#tips + 1] = ns.FrEn("Prix lu par ", "Price read by ") .. ns.ShortName(x.guild) end
    if real then
      tips[#tips + 1] = string.format(ns.FrEn("Coût réel : son prix, moins les %s qu'un marchand t'en redonnera quand tu le remplaceras.",
        "Real cost: its price, minus the %s a vendor will give you back when you replace it."), ns.MoneyText(sell))
    end
    return { id = x.id, link = x.link, key = x.suf and ("ah:" .. x.id .. ":" .. x.suf) or nil,
      onClick = open and function() ahBuyClick(x.id, x.suf) end or nil,
      tipLines = tips, realCost = real,
      sub = (prefix or "") .. (wish and "|cffffd100Liste de souhaits|r · " or "")
        .. (x.deal and string.format("|cff00ff00" .. ns.FrEn("Bonne affaire", "Good deal") .. " −%.0f %%|r · ", x.deal) or "") .. ns.MoneyText(x.price)
        .. (real and (" · " .. ns.FrEn("coût réel ", "real cost ") .. ns.MoneyText(real)) or "")
        .. (x.avg and (" (d'habitude " .. ns.MoneyText(x.avg) .. ")") or "")
        .. ((x.count or 1) > 1 and (" · " .. x.count .. " en vente") or "")
        .. " · vs " .. (x.where or ""),
      right = string.format("+%.1f", x.gain), rightColor = { 0.12, 1, 0.2 },
      right2 = string.format("+%.0f %%", x.pct) .. (perGold and perGold >= 0.1 and string.format(" · %.1f/po", perGold) or ""), pct = x.pct }
  end
  local list = {}
  -- Recettes de tes métiers que tu ne connais pas, en vente (pour toi seulement)
  if not hub.ahFor then
    local okR, onSale = pcall(ns.RecipesOnSale, ns)
    if okR and #onSale > 0 then
      list[#list + 1] = { header = ns.FrEn("Recettes que tu ne connais pas, en vente", "Recipes you don't know, on sale"), count = #onSale }
      for i, x in ipairs(onSale) do
        if i <= 20 then
          list[#list + 1] = { id = x.id, key = "ahrec:" .. x.id, onClick = open and function() ahBuyClick(x.id) end or nil,
            tipLines = { open and "Clic : le préparer à l'achat dans l'onglet FORGEVER de l'hôtel des ventes" or "Hôtel des ventes ouvert, un clic le prépare à l'achat" },
            sub = tostring(x.prof) .. " · " .. (x.ready and ns.FrEn("à apprendre tout de suite", "ready to learn") or ns.FrEn("à la compétence ", "at skill ") .. x.skill)
              .. (x.gain > 0 and ns.FrEn(" · |cff59ff70fabrique une amélioration pour toi|r", " · |cff59ff70crafts an upgrade for you|r") or ""),
            right = ns.MoneyText(x.price), rightColor = { 1, 0.82, 0 }, right2 = ns.FrEn("à l'HV", "at the AH") }
        end
      end
    end
  end
  -- Meilleur achat pour le budget (un objet par emplacement)
  if budget > 0 and #ups > 0 then
    local plan, used, gain = ns:AHBudgetPlan(budget, ups)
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
  -- Emplacement d'un objet, tel que la liste des emplacements le nomme
  local function slotOf(x)
    local d = ns.DBItem(x.id)
    local loc = d and d.loc or (x.link and ns.GetEquipLoc(x.link)) or ""
    if loc == "INVTYPE_ROBE" then loc = "INVTYPE_CHEST" end
    return WEAPON_LOCS[loc] and "weapon" or RANGED_LOCS[loc] and "ranged" or loc, loc, d
  end
  local function passFilters(x)
    local slot, loc, d = slotOf(x)
    if nSlots > 0 and not slots[slot] then return false end
    if AHF.lo or AHF.hi then
      local req = d and d.req or 0
      if req < (AHF.lo or 1) or req > (AHF.hi or 99) then return false end
    end
    if (AHF.minPct or 0) > 0 and (x.pct or 0) < AHF.minPct then return false end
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
  -- Les filtres cachent tout (capture du 11/12/2026 : page vide à cause de « Bonnes affaires seulement ») : tout est montré
  -- quand même, et l'en-tête le dit
  local none = #all == 0 and #ups > 0
  if none then for _, x in ipairs(ups) do all[#all + 1] = x end end
  -- Tri choisi (« Ordre inversé » le retourne) ; à égalité, le plus gros gain d'abord
  local function nameOf(x) return tostring((itemName(x.id, x.link)) or x.id):lower() end
  local KEYS = {
    gain = function(x) return -x.gain end,
    value = function(x) return -(x.gain / math.max(1, x.price or 1)) end,
    price = function(x) return x.price or math.huge end,
    -- (revente pas connue : compté à son prix, il ne passe pas devant à tort)
    real = function(x) return ns._AHRealCost(x) or x.price or math.huge end,
    level = function(x) return x.d and x.d.req or 0 end,
    slot = function(x) return SLOT_ORDER[(slotOf(x))] or 99 end,
    name = nameOf,
  }
  local keyFn, rev = KEYS[sortBy] or KEYS.gain, ns.db.ahSortRev and true or false
  local cache = {}
  for _, x in ipairs(all) do cache[x] = keyFn(x) end
  table.sort(all, function(a, c)
    local ka, kc = cache[a], cache[c]
    if ka ~= kc then if rev then return ka > kc end return ka < kc end
    return a.gain > c.gain
  end)
  list[#list + 1] = { header = none and "Rien avec tes filtres : voici toutes les améliorations en vente" or budget > 0 and ("Toutes les améliorations à " .. ns.MoneyText(budget) .. " ou moins") or #all < #ups and ns.FrEn("Avec tes filtres", "With your filters") or "Toutes les améliorations en vente", count = (not none and #all < #ups) and ns.FrEn(#all .. " sur " .. #ups, #all .. " of " .. #ups) or #all }
  for i, x in ipairs(all) do
    if i > 200 then break end
    list[#list + 1] = row(x)
  end
  showRows(list, busy and "Calcul des améliorations en vente…" or (t and t > 0) and "Aucune amélioration en vente à la dernière lecture."
    or "Ouvre l'hôtel des ventes, puis clique sur « Lire les prix ».")
end

-- Fiche de guilde d'un de tes personnages (« Prénom Nom- » → « Prénom Nom ») : classe, équipement porté, métiers
local function charRec(key)
  local name = tostring(key or ""):match("^(.-)%-[^%-]*$") or tostring(key or "")
  local r = ns.MyChars and ns:MyChars()[name]
  return type(r) == "table" and r or nil, name
end
-- Préparer pour un autre personnage : ses améliorations (BiS de sa classe), sa liste de souhaits (étoiles et clic droit
-- de la fenêtre) et l'hôtel des ventes pour lui ; key = nil : de nouveau pour toi
function ns.PlanAs(key, page)
  local c = key and ns.db.chars and ns.db.chars[key]
  if not c or key == ns.charKey then
    hub.planFor, hub.ahFor, hub.topClass, hub.topSpec = false, false, nil, nil
  else
    local rec, name = charRec(key)
    local _, mine = UnitClass("player")
    hub.planFor = key
    hub.topClass, hub.topSpec = c.class ~= mine and c.class or nil, nil
    hub.ahFor = rec and ns.isStr(rec.gear) and rec.gear ~= "" and name or false
  end
  resetScroll()
  ns:ShowHub(page or "wish")
end

-- « rang 14 · » devant le prix d'une récompense JcJ : orange tant qu'il n'est pas atteint
local function rankAsk(id)
  local need = ns.PvPNeedRank(id)
  if need == 0 then return "" end
  return (need > ns:PvPRank() and "|cffffa64d" or "|cff40ff40") .. ns.FrEn("rang ", "rank ") .. need .. "|r · "
end
PAGE_FUNCS.wish = function()
  -- Pour qui : toi, ou un de tes autres personnages (sa liste se voit et se modifie d'ici)
  local who = ns:PlanForKey()
  local rec = who and charRec(who)
  local name = who and ns.ShortName(who)
  hub.pageTitle:SetText("Liste de souhaits")
  hub.pageSub:SetText(who and string.format(ns.FrEn("La liste de %s : clic droit sur un objet, ici ou dans les autres pages, pour l'ajouter ou le retirer. Gain d'après ce qu'il portait à sa dernière connexion.",
      "%s's list: right-click an item, here or on other pages, to add or remove it. Gain from what they wore at their last login."), name)
    or "Clic droit sur un objet pour l'ajouter ou le retirer. Alerte quand tu le ramasses ; prix de l'HV après un scan.")
  clearToolbar()
  local wl = ns:Wishlist(who)
  local n = 0
  local choices = { { false, ns.FrEn("Moi", "Me"), ns.FrEn("moi", "me") } }
  local keys = {}
  for k in pairs(ns.db.chars or {}) do if k ~= ns.charKey and not ns.CharHidden(k) then keys[#keys + 1] = k end end
  table.sort(keys)
  for _, k in ipairs(keys) do choices[#choices + 1] = { k, ns.ShortName(k) } end
  if #keys > 0 then
    n = n + 1
    ns._ToolChoice(n, "Pour", choices, who or false, function(v) ns.PlanAs(v or nil, "wish") end).tip =
      "La liste de souhaits d'un de tes autres personnages, et les pages préparées pour lui"
  end
  if next(wl) then
    if not who then n = n + 1; toolButton(n, "Retirer ce qui n'améliore plus", 210, function() ns:CleanWishlist(false) end) end
    n = n + 1
    toolButton(n, "Tout vider", 100, function()
      if not who then return ns:CleanWishlist(true) end
      ns.Ask({ text = string.format(ns.FrEn("Vider toute la liste de souhaits de %s ?", "Empty %s's whole wishlist?"), name), accept = "Vider",
        onAccept = function() wipe(wl); ns.Notice(ns.FrEn("Liste de souhaits vidée.", "Wishlist emptied.")); ns:RefreshHub() end })
    end)
  end
  local list = {}
  -- Hôtel des ventes ouvert : un clic prépare l'objet à l'achat dans l'onglet FORGEVER (l'achat reste à toi)
  local open = ns:IsAHOpen()
  local pvp = {}
  for id in pairs(wl) do
    local d = ns.DBItem(id)
    local diff, pct
    if who then
      if rec then local ok, g, p = pcall(ns.MemberUpgrade, ns, rec, id); if ok then diff, pct = g, p end end
    else diff, pct = ns:UpgradeGain("wfo:" .. id) end
    local price, pt = ns:AHPriceInfo(id)
    local age = price and ns.AHAge(pt)
    local cost = ns.PvPItemCost(id, who and true or false)
    if cost then pvp[#pvp + 1] = { id = id } end
    list[#list + 1] = { id = id, onClick = open and function() ns._AHBuyClick(id) end or nil,
      tipLines = open and { "Clic : le préparer à l'achat dans l'onglet FORGEVER de l'hôtel des ventes" } or nil,
      sub = (cost and rankAsk(id) .. ns._PvPCostText(cost, who and true or false) or d and ns:SourceText(d) or "") .. (price and (" · HV " .. ns.MoneyText(price) .. (age and (" (" .. age .. ")") or "")) or ""),
      right = diff and string.format("%+.1f", diff) or "", rightColor = diff and diff > 0 and { 0.12, 1, 0.2 } or { 1, 0.3, 0.3 },
      right2 = pct and string.format("%+.0f %%", pct) or "", pct = pct, _g = diff or -1e9 }
  end
  table.sort(list, function(a, b) if a._g ~= b._g then return a._g > b._g end return a.id < b.id end)
  local total = ns.PvPCostTotal(pvp, who and true or false, 1) -- (récompenses JcJ : ce qu'il faut pour toutes)
  -- La fiche : combien, et où aller pour en prendre le plus à la fois
  if #list > 0 then
    local n, up, bought, losing, by, places = 0, 0, 0, 0, {}, {}
    for _, r in ipairs(list) do
      if r.id then
        n = n + 1
        if r._g > 0 then up = up + 1 end
        if not who and ns.OwnedCount(ns, r.id) > 0 then bought = bought + 1
        elseif r._g < 0 and r._g > -1e9 then losing = losing + 1 -- (te ferait perdre : reste dans ta liste, mais pas « où aller d'abord »)
        else
          local d = ns.DBItem(r.id)
          local shop = ns.PvPItemCost(r.id, true) and true or false
          local src = shop and ns.Tr("Récompenses JcJ") or d and tostring(ns:SourceText(d)):gsub(" · .*$", "") or ""
          local place = shop and src or src:match("%(([^()]+)%)%s*$") or src
          if place ~= "" then
            local p = by[place]
            if not p then p = { n = 0, name = place, id = r.id, shop = shop, g = r._g }; by[place] = p; places[#places + 1] = p end
            p.n = p.n + 1
            p.g = math.max(p.g, r._g)
          end
        end
      end
    end
    table.sort(places, function(a, b)
      if a.n ~= b.n then return a.n > b.n end
      if a.g ~= b.g then return a.g > b.g end -- (autant d'objets : le plus gros gain d'abord)
      return a.name < b.name
    end)
    local rows = {}
    for i = 1, math.min(3, #places) do
      local p = places[i]
      -- (nom pas encore donné par le jeu : anglais en attendant ; la page se refait une fois, un instant après)
      if p.n == 1 and not select(3, itemName(p.id)) and not hub.wishAsk and C_Timer then
        hub.wishAsk = true
        C_Timer.After(1.5, function() if hub:IsShown() and hub.page == "wish" then ns:ShowHub("wish") end; hub.wishAsk = false end)
      end
      local go = p.shop and ns._ShopOpen and function() ns._ShopOpen("goal") end or ns.SetPieceAction and (ns.SetPieceAction(p.id)) or nil
      rows[i] = { icon = itemIcon(p.id), title = p.name, sub = p.n > 1 and ns.FrEn("plusieurs de tes souhaits d'un coup", "several of your wishes at once") or itemName(p.id) or "", right = ns.N(p.n, ns.FrEn("objet", "item"), ns.FrEn("objets", "items")),
        tip = go and "Clic : voir où l'obtenir" or nil, go = go }
    end
    local two = ns._Hero({ icon = "Interface\\Icons\\INV_Misc_Note_01", over = who and name or ns.FrEn("Ce que tu vises", "What you are after"), title = ns.N(n, ns.FrEn("objet voulu", "wanted item"), ns.FrEn("objets voulus", "wanted items")),
      line = total or who and "" or bought < n and ns.FrEn("Il en reste " .. (n - bought) .. " à trouver", (n - bought) .. " left to find") or "", pct = not who and bought / n * 100 or nil,
      stats = { { up, ns.FrEn("t'améliorent", "upgrades"), up > 0 and { 0.35, 1, 0.45 } or nil }, { bought, ns.FrEn("déjà à toi", "already yours") }, { #places, ns.FrEn("endroits où aller", "places to go") } },
      head = ns.FrEn("Où aller d'abord", "Where to go first"), rows = rows, none = losing > 0 and ns.FrEn("Rien de ce qui reste ne t'améliore pour l'instant.", "Nothing left on the list is an upgrade right now.") or ns.FrEn("Tu as déjà tout ce que tu voulais.", "You already have everything you wanted.") })
    -- (le panneau de détail prend la droite : où aller passe en tête de la liste)
    if not two and #rows > 0 then
      for i = #rows, 1, -1 do
        local r = rows[i]
        table.insert(list, 1, { key = "place:" .. i, title = r.title, quality = 1, noWish = true, icon = r.icon, sub = r.sub, right = r.right, tip = r.tip, onClick = r.go })
      end
      table.insert(list, 1, { header = ns.FrEn("Où aller d'abord", "Where to go first") })
      table.insert(list, #rows + 2, { header = ns.FrEn("Ce que tu veux", "What you want"), count = n })
    end
  end
  showRows(list, who and string.format(ns.FrEn("La liste de %s est vide. Clic droit sur un objet (Améliorations, Recherche, Donjons) pour l'ajouter.",
    "%s's list is empty. Right-click an item (Upgrades, Search, Dungeons) to add it."), name)
    or "Ta liste est vide. Clic droit sur un objet (Améliorations, Recherche, Donjons) pour l'ajouter.")
end

local trainerShow = { later = false, known = false } -- (sections « Plus tard » et « Déjà appris » ouvertes)
local DEMON_NAMES = { Imp = "Diablotin", Voidwalker = "Marcheur du Vide", Succubus = "Succube", Incubus = "Incube", Felhunter = "Chasseur corrompu" }
-- Vendeurs de grimoires du démoniste de ton camp (Services.lua), ceux de ta zone d'abord : un clic pose un repère
local function tomeVendorRows(list)
  local vs = ns.DemonTomeVendors and ns:DemonTomeVendors() or {}
  if #vs == 0 then return end
  list[#list + 1] = { header = "Vendeurs de grimoires", count = #vs }
  for _, v in ipairs(vs) do
    list[#list + 1] = { key = "demon:" .. v.name, title = v.name, quality = 1, noWish = true, icon = "Interface\\Icons\\INV_Misc_Book_06",
      sub = ns.ServiceMapName(v.map) .. (v.only and (" · " .. ns.FrEn("seulement : ", "only: ") .. table.concat(v.only, ", ")) or ""),
      extraTip = "Clic : poser un repère et ouvrir la carte",
      onClick = function() ns.GoTo(v.map, v.x, v.y, v.name, true) end }
  end
end
-- Où acheter un grimoire (infobulle de sa ligne) : les trois vendeurs les plus proches de ton camp
local function tomeSellerLine(t)
  local names, vs = {}, ns.DemonTomeVendors and ns:DemonTomeVendors(t.item, t.family) or {}
  for i, v in ipairs(vs) do
    if i > 3 then names[#names + 1] = "…" break end
    names[#names + 1] = v.name .. " (" .. ns.ServiceMapName(v.map) .. ")"
  end
  return #names > 0 and ("|cffaaaaaa" .. ns.FrEn("Vendu par : ", "Sold by: ") .. table.concat(names, ", ") .. "|r") or nil
end
-- Sorts appris par une quête de classe pour une autre classe : la race de ton camp qui les apprend (la tienne d'abord)
local CAMP_RACES = { Alliance = { 1, 3, 4, 7, 95 }, Horde = { 2, 5, 6, 8, 96 } }
local function otherClassQuests(class)
  local _, _, raceID = UnitRace("player")
  local camp = {}
  for _, r in ipairs(CAMP_RACES[UnitFactionGroup and UnitFactionGroup("player") or ""] or {}) do camp[r] = true end
  local out = {}
  for id, rows in pairs((ns.TRAINER_QUESTS or {})[class] or {}) do
    local pick
    for _, row in ipairs(rows) do
      local races, lvl, _, quests = row:match("^([^|]*)|(%d+)|([^|]*)|([^|]*)$")
      local mine, ours = false, false
      for r in (races or ""):gmatch("%d+") do r = tonumber(r); mine = mine or r == raceID; ours = ours or camp[r] end
      if lvl and (mine or (ours and not pick)) then pick = { id = id, lvl = tonumber(lvl), quest = tonumber(quests:match("%d+")) } end
      if mine then break end
    end
    if pick then out[#out + 1] = pick end
  end
  table.sort(out, function(a, b) if a.lvl ~= b.lvl then return a.lvl < b.lvl end return a.id < b.id end)
  return out
end
-- Sorts d'une autre classe (pour un autre personnage) : tout ce que vend son maître, niveau par niveau, pour ton camp ;
-- et aussi ses techniques de familier, ses sorts de quête de classe, ses maîtrises d'armes et ses grimoires
local function otherClassTrainer(class)
  local _, mine = UnitClass("player")
  local fac = UnitFactionGroup and UnitFactionGroup("player")
  fac = fac == "Alliance" and "A" or (fac == "Horde" and "H" or nil)
  local list, byLvl, pets, total, n = {}, {}, {}, 0, 0
  for _, e in ipairs(ns.TrainerEntries(class)) do
    if not e.fac or not fac or e.fac == fac then
      if ns.PET_ABILITY[e.id] then pets[#pets + 1] = e
      else
        byLvl[e.lvl] = byLvl[e.lvl] or {}
        table.insert(byLvl[e.lvl], e)
        total, n = total + (e.cost or 0), n + 1
      end
    end
  end
  hub.pageTitle:SetText("Sorts à apprendre")
  hub.pageSub:SetText(string.format(ns.FrEn("%s : %d sorts chez le maître de classe, %s en tout (sans réduction).", "%s: %d spells at the class trainer, %s in all (no discount)."),
    className(class), n, ns.MoneyText(total)))
  clearToolbar()
  local choices = {}
  for _, c in ipairs(CLASS_ORDER) do choices[#choices + 1] = { c, className(c) .. (c == mine and ns.FrEn(" (ta classe)", " (your class)") or "") } end
  ns._ToolChoice(1, "Classe", choices, class, function(v) hub.trainerClass = v ~= mine and v or nil; resetScroll(); ns:ShowHub("trainer") end)
  local function spellRow(e, sub)
    local name, rank = ns:SpellLabel(e.id)
    return { key = "sort:" .. e.id, spellID = e.id, title = name .. (rank and (" (" .. rank .. ")") or ""), quality = 1,
      icon = ns:SpellIcon(e.id), noWish = true, right = e.cost and ns.MoneyText(e.cost) or nil, sub = sub }
  end
  for lvl = 1, 60 do
    local t = byLvl[lvl]
    if t then
      local sum = 0
      for _, e in ipairs(t) do sum = sum + (e.cost or 0) end
      list[#list + 1] = { header = ns.FrEn("Niveau ", "Level ") .. lvl .. " · " .. ns.MoneyText(sum), count = #t }
      for _, e in ipairs(t) do
        local need = e.talent and ns:SpellLabel(e.talent)
        list[#list + 1] = spellRow(e, (need and (ns.FrEn("talent requis : ", "talent required: ") .. need) or ns.FrEn("chez le maître de classe", "at the class trainer"))
          .. (e.race and ns.FrEn(" · selon la race", " · race only") or ""))
      end
    end
  end
  -- Techniques de familier (chasseur) : chez le dresseur de familiers, pas chez le maître de classe
  if #pets > 0 then
    list[#list + 1] = { header = "Techniques de familier", count = #pets }
    for _, e in ipairs(pets) do list[#list + 1] = spellRow(e, ns.FrEn("Niveau ", "Level ") .. e.lvl .. " · " .. ns.Tr("chez le dresseur de familiers")) end
  end
  -- Sorts appris par une quête de classe (un clic : la page des quêtes de classe de cette classe)
  local qs = otherClassQuests(class)
  if #qs > 0 then
    list[#list + 1] = { header = "Par une quête de classe", count = #qs }
    for _, q in ipairs(qs) do
      local title = q.quest and ns.QuestTitle and ns.QuestTitle(q.quest)
      local r = spellRow(q, ns.FrEn("Niveau ", "Level ") .. q.lvl .. (title and (" · " .. ns.FrEn("quête « ", "quest \"") .. title .. ns.FrEn(" »", "\"")) or ""))
      r.extraTip = "Clic : les quêtes de classe, étape par étape"
      r.onClick = function() if ns.SetClassQuestClass then ns.SetClassQuestClass(class) end; resetScroll(); ns:ShowHub("cquests") end
      list[#list + 1] = r
    end
  end
  -- Maîtrises d'armes de cette classe, avec le maître d'armes le plus proche de ton camp
  local arms = ns.WeaponsToLearn and ns:WeaponsToLearn(true, class) or {}
  if #arms > 0 then
    list[#list + 1] = { header = "Maîtrises d'armes", count = #arms }
    for _, w in ipairs(arms) do
      local m, where = w.masters[1], {}
      for _, p in ipairs(w.masters) do where[#where + 1] = p.name .. " (" .. ns.ServiceMapName(p.map) .. ")" end
      list[#list + 1] = { key = "arme:" .. w.id, spellID = w.id, title = (ns:SpellLabel(w.id)), quality = 1, icon = ns:SpellIcon(w.id), noWish = true,
        sub = (w.level > 1 and (ns.FrEn("Niveau ", "Level ") .. w.level .. " · ") or "") .. table.concat(where, ", "), right = ns.MoneyText(w.cost),
        extraTip = "Clic : poser un repère et ouvrir la carte", onClick = function() ns.GoTo(m.map, m.x, m.y, m.name, true) end }
    end
  end
  -- Grimoires du démon (démoniste) et leurs vendeurs
  if class == "WARLOCK" then
    local tomes = ns.TomeList and ns.TomeList() or {}
    list[#list + 1] = { header = "Grimoires du démon", count = #tomes }
    for _, t in ipairs(tomes) do
      list[#list + 1] = { key = t.key, id = t.item, title = itemName(t.item), quality = 1, noWish = true,
        sub = ns.FrEn("Niveau ", "Level ") .. t.lvl .. " · " .. ns.Tr(DEMON_NAMES[t.family] or t.family), right = ns.MoneyText(t.cost),
        tipLines = function() return { tomeSellerLine(t) } end }
    end
    tomeVendorRows(list)
  end
  showRows(list, "Aucun sort connu pour cette classe.")
end

PAGE_FUNCS.trainer = function()
  local _, myClass = UnitClass("player")
  if type(hub.trainerClass) == "string" and hub.trainerClass ~= myClass then return otherClassTrainer(hub.trainerClass) end
  local P = ns:TrainerPlan(6)
  local now, soon, cost = P.now, P.soon, P.cost
  local M = ns.MoneyText
  local _, class = UnitClass("player")
  hub.pageTitle:SetText("Sorts à apprendre")
  -- Réduction : 10 % à Honoré avec la ville du maître, pas de réduction JcJ sur Forever (What's Training 12.1.0, Pricing.lua)
  local disc = P.pct > 0 and string.format(" (%d %% de réduction%s, %s d'économie)", P.pct, P.from and (" : " .. P.from) or "", M(P.base - P.cost)) or ""
  hub.pageSub:SetText(#now > 0 and string.format("%d sort%s à apprendre pour %s%s.", #now, #now > 1 and "s" or "", M(cost), disc)
    or (#soon + #P.later > 0 and "Rien à apprendre pour l'instant. Les prochains sorts sont listés ci-dessous."
    or "Tu connais tous les sorts de ta classe disponibles chez le maître."))
  clearToolbar()
  toolButton(1, "Plus tard (" .. #P.later .. ")", 110, function() trainerShow.later = not trainerShow.later; ns:ShowHub("trainer") end, trainerShow.later)
  toolButton(2, "Déjà appris (" .. #P.known .. ")", 120, function() trainerShow.known = not trainerShow.known; ns:ShowHub("trainer") end, trainerShow.known)
  local classChoices = {}
  for _, c in ipairs(CLASS_ORDER) do classChoices[#classChoices + 1] = { c, className(c) .. (c == myClass and ns.FrEn(" (ta classe)", " (your class)") or "") } end
  ns._ToolChoice(3, "Classe", classChoices, myClass, function(v) hub.trainerClass = v ~= myClass and v or nil; resetScroll(); ns:ShowHub("trainer") end)
  local list = {}
  -- (sections repliables, comme dans What's Training : la clé ne garde que le début du titre, sans les prix)
  local function head(t, n) if n > 0 then list[#list + 1] = { header = t, count = n, fold = "tr:" .. strtrim(t:match("^[^·]+") or t) } end end
  -- Rang que tu connais déjà du même sort (au survol)
  local function knownRank(id)
    local name = ns:SpellLabel(id)
    local best
    for _, e in ipairs(P.known) do
      local n2, r2 = ns:SpellLabel(e.id)
      if n2 == name and (not best or e.lvl > best.lvl) then best = { lvl = e.lvl, rank = r2 } end
    end
    return best and best.rank
  end
  local function spellRow(e, sub, price, ignored)
    local name, rank = ns:SpellLabel(e.id)
    return { key = "sort:" .. e.id, spellID = e.id, title = name .. (rank and (" (" .. rank .. ")") or ""), quality = ignored and 0 or 1,
      icon = ns:SpellIcon(e.id), sub = sub, right = price and M(price) or nil, noWish = true,
      tipLines = function()
        local t, kr = {}, knownRank(e.id)
        if kr then t[#t + 1] = "|cffaaaaaaTu connais : " .. kr .. "|r" end
        -- Prix dans chaque ville (réduction à Honoré), comme What's Training
        local cities = (e.cost or 0) > 0 and ns:TrainerCityPrices(ns.PET_ABILITY[e.id] and "PET" or (hub.trainerClass or myClass), e.cost) or {}
        if #cities > 1 then
          t[#t + 1] = "Prix selon la ville :"
          for _, c in ipairs(cities) do t[#t + 1] = "  " .. c[1] .. " : " .. M(c[3]) .. (c[2] > 0 and (" |cff40ff40(-" .. c[2] .. " %)|r") or "") end
        end
        t[#t + 1] = ignored and "|cff808080Clic droit : ne plus ignorer (tous ses rangs)|r" or "|cff808080Clic droit : ignorer ce sort (tous ses rangs)|r"
        t[#t + 1] = ignored and "|cff808080Maj + clic droit : ce rang seulement|r" or "|cff808080Maj + clic droit : ignorer ce rang seulement|r"
        t[#t + 1] = "|cff808080Maj + clic : lier le sort dans la discussion|r"
        return t
      end,
      onRightClick = function() ns.TrainerToggleIgnore(e.id, IsShiftKeyDown and IsShiftKeyDown()) end }
  end
  -- Niveau, et talent requis pour les sorts à venir
  local function lvlSub(e)
    local t = e._why and e._why[1] == "talent" and ns:SpellLabel(e._why[2])
    return "Niveau " .. e.lvl .. (t and (" · talent requis : " .. t) or "") .. (ns.PET_ABILITY[e.id] and " · chez le dresseur de familiers" or "")
  end
  local priced = ns.TrainerPriced
  head("À apprendre maintenant", #now)
  for _, e in ipairs(now) do list[#list + 1] = spellRow(e, "|cff00ff00" .. lvlSub(e) .. "|r · chez ton maître de classe", priced(e.cost, P.pct)) end
  -- Bloqués : de ton niveau, mais il manque un talent ou le rang précédent
  head("Bloqués", #P.blocked)
  for _, e in ipairs(P.blocked) do
    local why, id = e._why and e._why[1], e._why and e._why[2]
    local n, r = id and ns:SpellLabel(id)
    local txt = why == "talent" and ("talent requis : " .. (n or "?"))
      or why == "skill" and ("il te faut " .. (ns:SpellLabel(ns.TRAINER_SKILL_SPELL[id] or 0) or "la compétence") .. " " .. e._why[3])
      or ("il te faut d'abord " .. (n or "le rang précédent") .. (r and (" (" .. r .. ")") or ""))
    -- (le niveau distingue les rangs d'un même sort)
    list[#list + 1] = spellRow(e, "Niveau " .. e.lvl .. " · |cffff8000" .. txt .. "|r", priced(e.cost, P.pct))
  end
  -- Sorts appris par une quête de classe
  head("Par une quête de classe", #P.quests)
  for _, q in ipairs(P.quests) do
    local area = q.areas[1] and C_Map and C_Map.GetAreaInfo and C_Map.GetAreaInfo(q.areas[1])
    local title = q.quests[1] and ns.QuestTitle and ns.QuestTitle(q.quests[1])
    list[#list + 1] = spellRow(q, "Niveau " .. q.lvl .. (title and (" · quête « " .. title .. " »") or "") .. (ns.isStr(area) and (" · commence à " .. area) or ""))
  end
  -- Techniques de familier (chasseur) : chez le dresseur de familiers
  if class == "HUNTER" then
    -- Dresseur jamais ouvert : la liste ne sait pas encore ce que tes familiers connaissent (rappel de What's Training)
    if not ns:PetTrainerSeen() and (#P.pet + #P.petLater) > 0 then
      list[#list + 1] = { key = "pettrainer", title = "Ouvre une fois la fenêtre de dressage des bêtes", quality = 1, noWish = true,
        icon = "Interface\\Icons\\Ability_Hunter_BeastTraining", titleColor = { 1, 0.82, 0 },
        sub = "Chez un dresseur de familiers : l'addon y lit les techniques déjà apprises, et cette liste devient exacte." }
    end
    head("Techniques de familier", #P.pet)
    for _, e in ipairs(P.pet) do list[#list + 1] = spellRow(e, "|cff00ff00Niveau " .. e.lvl .. "|r · chez le dresseur de familiers", priced(e.cost, P.petPct)) end
  end
  -- Grimoires du démoniste : à acheter chez le marchand de grimoires, puis à faire lire au démon
  if class == "WARLOCK" then
    local lvl = UnitLevel("player") or 1
    local ready = 0
    for _, t in ipairs(P.tomes) do if t.lvl <= lvl then ready = ready + 1 end end
    head("Grimoires du démon", #P.tomes)
    for _, t in ipairs(P.tomes) do
      local nm = itemName(t.item)
      local fam = ns.Tr(DEMON_NAMES[t.family] or t.family)
      list[#list + 1] = { key = t.key, id = t.item, title = nm, quality = 1, noWish = true,
        sub = (t.lvl <= lvl and "|cff00ff00" or "") .. "Niveau " .. t.lvl .. (t.lvl <= lvl and "|r" or "") .. " · " .. fam .. " · chez le marchand de grimoires",
        right = M(t.cost), extraTip = "Clic : déjà appris par ton démon · clic droit : ignorer",
        tipLines = function() return { tomeSellerLine(t) } end,
        onClick = function() ns.TomeToggle(t) end, onRightClick = function() ns.TrainerToggleIgnore(t.key) end }
    end
    if P.tomesKnown > 0 then list[#list + 1] = { title = ns.N(P.tomesKnown, "grimoire déjà appris", "grimoires déjà appris"), quality = 0,
      icon = "Interface\\Icons\\INV_Misc_Book_06", sub = "Vus dans le grimoire de ton démon, ou marqués par toi", noWish = true } end
    if #P.tomes > 0 then tomeVendorRows(list) end
  end
  head("Bientôt (6 prochains niveaux)", #soon)
  for _, e in ipairs(soon) do list[#list + 1] = spellRow(e, "|cffaaaaaa" .. lvlSub(e) .. "|r", priced(e.cost, P.pct)) end
  if class == "HUNTER" and #P.petLater > 0 then
    head("Techniques de familier bientôt", #P.petLater)
    for _, e in ipairs(P.petLater) do list[#list + 1] = spellRow(e, "|cffaaaaaa" .. lvlSub(e) .. "|r", priced(e.cost, P.petPct)) end
  end
  if trainerShow.later then
    head("Plus tard", #P.later)
    for _, e in ipairs(P.later) do list[#list + 1] = spellRow(e, "|cff808080" .. lvlSub(e) .. "|r", priced(e.cost, ns.PET_ABILITY[e.id] and P.petPct or P.pct)) end
  end
  -- Maîtrises d'armes que ta classe peut encore apprendre (Services.lua)
  local arms, level = ns:WeaponsToLearn(true), UnitLevel("player") or 1
  local armsTo, armsKnown, armsIgn = {}, {}, {}
  for _, w in ipairs(arms) do
    if w.known then armsKnown[#armsKnown + 1] = w elseif ns.TrainerIgnored(w.id) then armsIgn[#armsIgn + 1] = w else armsTo[#armsTo + 1] = w end
  end
  local function armRow(w, ignored)
    local m, where = w.masters[1], {}
    for _, p in ipairs(w.masters) do where[#where + 1] = p.name .. " (" .. ns.ServiceMapName(p.map) .. ")" end
    return { key = "arme:" .. w.id, spellID = w.id, title = (ns:SpellLabel(w.id)), quality = ignored and 0 or 1, icon = ns:SpellIcon(w.id), noWish = true,
      sub = (w.level > level and "Niveau " .. w.level .. " · " or "") .. table.concat(where, ", "), right = M(w.price or w.cost),
      extraTip = ignored and "Clic : repère sur la carte · clic droit : ne plus ignorer" or "Clic : poser un repère et ouvrir la carte · clic droit : ignorer",
      onClick = function() ns.GoTo(m.map, m.x, m.y, m.name, true) end, onRightClick = function() ns.TrainerToggleIgnore(w.id) end }
  end
  head("Maîtrises d'armes", #armsTo)
  for _, w in ipairs(armsTo) do list[#list + 1] = armRow(w) end
  -- Déjà appris, avec ce qu'ils t'ont coûté
  if trainerShow.known then
    head("Déjà appris · " .. M(P.spent) .. " dépensés", #P.known + #armsKnown)
    for i = #P.known, 1, -1 do local e = P.known[i]; list[#list + 1] = spellRow(e, "|cff808080" .. lvlSub(e) .. "|r", e.cost) end
    for _, w in ipairs(armsKnown) do local r = armRow(w); r.sub = "Maîtrise d'arme connue"; r.right = nil; r.onRightClick = nil; r.extraTip = nil; list[#list + 1] = r end
  end
  -- Ignorés : hors des listes, du prix, du rappel et du bouton « Tout apprendre »
  head("Ignorés", #P.ignored + #armsIgn)
  for _, e in ipairs(P.ignored) do
    if e.tome then
      list[#list + 1] = { key = e.key, id = e.item, title = (itemName(e.item)), quality = 0, noWish = true,
        sub = "Niveau " .. e.lvl .. " · ignoré", extraTip = "Clic droit : ne plus ignorer", onRightClick = function() ns.TrainerToggleIgnore(e.key) end }
    else list[#list + 1] = spellRow(e, "|cff808080Niveau " .. e.lvl .. " · ignoré|r", nil, true) end
  end
  for _, w in ipairs(armsIgn) do list[#list + 1] = armRow(w, true) end
  do
    -- La fiche : combien, à quel prix, et ce qui vient ensuite
    local total = #now + #soon + #P.later + #P.blocked + #P.known
    local gold = GetMoney and ns.isNum(GetMoney()) and GetMoney() or 0
    local rows = {}
    for _, e in ipairs(soon) do
      if #rows < 3 then
        local sn, sr = ns:SpellLabel(e.id)
        rows[#rows + 1] = { icon = ns:SpellIcon(e.id), title = sn .. (sr and (" (" .. sr .. ")") or ""), sub = M(priced(e.cost, P.pct) or 0), right = ns.FrEn("Niveau ", "Level ") .. e.lvl }
      end
    end
    ns._Hero({ icon = classIcon(myClass), over = className(myClass), title = #now > 0 and ns.N(#now, ns.FrEn("sort à apprendre", "spell to learn"), ns.FrEn("sorts à apprendre", "spells to learn")) or ns.FrEn("Rien à apprendre pour l'instant", "Nothing to learn for now"),
      pct = total > 0 and #P.known / total * 100 or nil, line = string.format(ns.FrEn("%d sorts connus sur %d", "%d spells known out of %d"), #P.known, total),
      todo = #now > 0 and (gold >= cost and ns.FrEn("tu as assez d'or", "you have enough gold") or ns.FrEn("il te manque ", "you need ") .. ns.MoneyShort(cost - gold) .. ns.FrEn("", " more")) or "",
      stats = { { #now > 0 and ns.MoneyShort(cost) or "—", ns.FrEn("à payer", "to pay") }, { #P.blocked, ns.FrEn("bloqués", "blocked") }, { #P.known, ns.FrEn("déjà appris", "already known") } },
      head = ns.FrEn("Bientôt", "Coming up"), rows = rows, none = ns.FrEn("Aucun nouveau sort dans les prochains niveaux.", "No new spell in the next levels.") })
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
-- Coûts et bénéfices : nombre de fabrications par recette, fourchette de compétence (le temps de la session)
local COST = { qty = {} }
ns._CostState = COST -- (tests)
-- Recharge d'une recette pour ce personnage (Cooldowns.lua) : texte « prêt » / « dans 1 j 4 h », ou rien. La
-- transmutation n'est suivie que pour qui sait faire l'arcanite (sa recharge n'existe pas sinon).
local function craftCooldown(spell)
  if not (spell and ns.db and ns.db.cds and ns.charKey) then return nil end
  local key = "s" .. spell
  for _, c in ipairs(ns.CD_SPELLS or {}) do for _, id in ipairs(c.spells) do if id == spell then key = c.key end end end
  local mine = ns.db.cds[ns.charKey]
  local e = type(mine) == "table" and mine[key]
  if type(e) ~= "table" then return nil end
  return (ns:CooldownText(e.e)), key
end
ns._CraftCooldown = craftCooldown -- (tests)
local function PAGE_CRAFT_COSTS(cur, left)
  local M = ns.MoneyText
  local fold = ns.Fold or string.lower
  local open = ns:IsAHOpen()
  local scanning = ns.IsReagentScanning and ns:IsReagentScanning()
  local b = toolButton(1, scanning and "Lecture…" or "Prix des composants (HV)", 150, function() ns:ScanReagentPrices() end)
  if b.SetUsable then b:SetUsable(open and not scanning) end
  local again = function() ns:ShowHub("profs") end
  -- Filtres : compétence de la recette, recettes pas encore apprises
  -- Fourchette chiffrée de compétence (« 200-250 »)
  local range = (COST.lo or COST.hi) and string.format("%d-%d", COST.lo or 1, COST.hi or 450) or nil
  local skillChoices = { { false, "Toutes", "toutes" }, { "up", "Qui te font progresser" }, { "now", "À ta compétence" },
    { "range", range and ns.FrEn("De " .. (COST.lo or 1) .. " à " .. (COST.hi or 450) .. "…", "From " .. (COST.lo or 1) .. " to " .. (COST.hi or 450) .. "…") or "Fourchette…", range } }
  ns._ToolChoice(2, "Compétence", skillChoices, hub.costSkill == "range" and "range" or hub.costSkill or false,
    function(v)
      if v ~= "range" then hub.costSkill = v; COST.lo, COST.hi = nil, nil; resetScroll(); again() return end
      ns.Ask({ text = ns.Tr("Compétence des recettes, de … à … (ex. 200-250) :"), edit = range or string.format("%d-%d", math.max(1, cur.rank - 25), cur.rank), max = 9,
        onAccept = function(t)
          local a, b = tostring(t or ""):match("^%s*(%d+)%s*%-?%s*(%d*)%s*$")
          a, b = tonumber(a), tonumber(b)
          if a then
            b = b or a
            if a > b then a, b = b, a end
            COST.lo, COST.hi, hub.costSkill = a, b, "range"
          end
          resetScroll(); again()
        end })
    end)
  toolButton(3, "Pas encore apprises", 140, function() hub.costUnknown = not hub.costUnknown; resetScroll(); again() end, hub.costUnknown == true).tip =
    "Ajoute les recettes de ce métier que personne parmi tes personnages ne connaît encore"
  local function skillOk(e)
    if not hub.costSkill or not e then return true end
    if hub.costSkill == "range" then return (e.skill or 0) >= (COST.lo or 0) and (e.skill or 0) <= (COST.hi or 9999) end
    if hub.costSkill == "now" then return (e.skill or 0) <= cur.rank end
    return (e.skill or 0) <= cur.rank and (e.gr or 0) > cur.rank
  end
  local recipes, seen = {}, {}
  local curProf = ns.DataProfName(cur) -- (nom français : celui des recettes lues, dans toutes les langues)
  for key, r in pairs(ns:CraftDB()) do
    if r.p and ns.CraftKnown(r) and (fold(r.p) == fold(curProf) or fold(r.p) == fold(cur.name)) then
      local e = type(key) == "number" and ns:RecipeBySpell(ns.RecipeSpellOfItem(key) or 0) or ns:RecipeBySpell(tonumber(tostring(key):match("^s(%d+)$")) or 0)
      seen[key] = true
      if skillOk(e) then recipes[#recipes + 1] = { key = key, r = r, e = e, cost = ns:RecipeCost(key) } end
    end
  end
  -- Pas encore apprises : leurs composants viennent des fichiers du jeu
  if hub.costUnknown then
    for _, e in ipairs(ns:RecipeBook(cur.skillLine)) do
      local key = e.item or ("s" .. e.spell)
      if not seen[key] and #e.reag > 0 and skillOk(e) then
        seen[key] = true
        local parts = {}
        for i = 1, #e.reag, 2 do parts[e.reag[i]] = (parts[e.reag[i]] or 0) + e.reag[i + 1] end
        local rec = { n = ns:RecipeTitle(e), p = curProf, m = e.made, r = parts, unknown = true }
        recipes[#recipes + 1] = { key = key, r = rec, e = e, cost = ns:RecipeCost(key, rec), unknown = true }
      end
    end
  end
  -- Sélection (clic droit) : ce qu'elle coûte et ce qu'elle rapporte, pour une fabrication de chaque
  hub.costSel = hub.costSel or {}
  -- Nombre de fabrications prévues pour une recette (1 par défaut)
  local function qtyOf(key) return COST.qty[key] or 1 end
  local sel, selN, invest, gain, selUnknown, crafts = hub.costSel, 0, 0, 0, 0, 0
  for _, x in ipairs(recipes) do
    if sel[x.key] then
      local q = qtyOf(x.key)
      selN, crafts = selN + 1, crafts + q
      if x.cost.missing == 0 then invest = invest + x.cost.total * q else selUnknown = selUnknown + 1 end
      if x.cost.margin then gain = gain + x.cost.margin * math.max(1, x.r.m or 1) * q end
    end
  end
  -- (24/12/2026) même calcul que le Lot du jour dès que tout est chiffré : matières communes comptées ensemble, palier
  -- par palier (sinon la même sélection n'affichait pas le même coût que le lot dont elle vient)
  if selN > 0 and selUnknown == 0 then
    local plan, full = {}, true
    for _, x in ipairs(recipes) do
      if sel[x.key] then
        if not x.cost.margin then full = false end
        plan[#plan + 1] = { x = x, n = qtyOf(x.key) }
      end
    end
    local okP, spendP, gainP = pcall(ns.CraftPlanCost, ns, plan)
    if okP and ns.isNum(spendP) then
      invest = spendP
      if full and ns.isNum(gainP) then gain = gainP end
    end
  end
  if selN > 0 then
    -- (« Vider la sélection » : un clic sur la ligne de la sélection ; la ligne du titre garde quatre boutons au plus)
    toolButton(4, "Ajouter à mes courses", 160, function()
      for _, x in ipairs(recipes) do if sel[x.key] and x.e then ns:CraftListAdd(x.e.spell, qtyOf(x.key)) end end
      ns:OpenCraftList()
    end).tip = "Chaque recette choisie va dans ta liste de courses, autant de fois que de fabrications prévues"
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
  if selN > 0 then
    list[#list + 1] = { key = "costsel", title = ns.FrEn("Sélection : " .. selN .. " recette" .. (selN > 1 and "s" or ""), "Selection: " .. selN .. " recipe" .. (selN > 1 and "s" or "")),
      quality = 1, icon = "Interface\\Icons\\INV_Misc_Coin_02", noWish = true, titleColor = { 1, 0.82, 0 },
      sub = (crafts == selN and ns.FrEn("Une fabrication de chaque : il faut ", "One craft of each: costs ")
          or ns.FrEn(crafts .. " fabrications : il faut ", crafts .. " crafts: costs ")) .. M(math.floor(invest + 0.5))
        .. (selUnknown > 0 and ns.FrEn(" (sans " .. selUnknown .. " sans prix)", " (" .. selUnknown .. " without price)") or ""),
      right = (gain >= 0 and "+" or "-") .. M(math.floor(math.abs(gain) + 0.5)), rightColor = gain >= 0 and { 0.3, 1, 0.4 } or { 1, 0.4, 0.4 },
      right2 = gain >= 0 and ns.FrEn("bénéfice", "profit") or ns.FrEn("perte", "loss"),
      tipLines = { ns.FrEn("Clic : vider la sélection", "Click: clear the selection") }, onClick = function() hub.costSel = {}; again() end }
  end
  -- Lot du jour (24/12/2026) : quoi fabriquer et combien avec l'or de ce personnage ; un clic le met en sélection
  local okB, batch = pcall(ns.CraftBatch, ns, recipes, ns.isNum(GetMoney and GetMoney()) and GetMoney() or nil)
  if selN == 0 and okB and batch then
    local names, tips = {}, {}
    for i, b in ipairs(batch.rows) do
      local nm = b.x.r.n or ns.CraftItemName(b.key)
      if i <= 3 then names[#names + 1] = b.n .. " × " .. nm end
      if i <= 12 then tips[#tips + 1] = b.n .. " × " .. nm .. " : +" .. M(math.floor(b.gain + 0.5)) end
    end
    if #batch.rows > 3 then names[#names + 1] = ns.FrEn("et " .. (#batch.rows - 3) .. " de plus", "and " .. (#batch.rows - 3) .. " more") end
    tips[#tips + 1] = ns.FrEn("Avec l'or que tu as sur toi. Jamais plus de la moitié de ce qui est déjà en vente, pour ne pas faire tomber le prix.",
      "With the gold you carry. Never more than half of what is already on sale, so the price holds.")
    tips[#tips + 1] = ns.FrEn("Les matières achetées en quantité sont comptées à leur vrai prix, palier par palier.", "Materials bought in bulk are counted at their real price, tier by tier.")
    tips[#tips + 1] = ns.FrEn("Clic : choisir ce lot (puis « Ajouter à mes courses »)", "Click: select this batch (then “Add to my shopping”)")
    list[#list + 1] = { key = "costbatch", title = ns.FrEn("Lot du jour : ", "Today's batch: ") .. ns.N(batch.crafts, ns.FrEn("fabrication", "craft"), ns.FrEn("fabrications", "crafts")),
      quality = 1, icon = "Interface\\Icons\\INV_Misc_Bag_10_Green", noWish = true, titleColor = { 1, 0.82, 0 },
      sub = table.concat(names, ", ") .. ns.FrEn(" · matières ", " · materials ") .. M(math.floor(batch.spend + 0.5)),
      right = "+" .. M(math.floor(batch.gain + 0.5)), rightColor = { 0.3, 1, 0.4 }, right2 = ns.FrEn("bénéfice", "profit"), tipLines = tips,
      onClick = function()
        hub.costSel = {}
        for _, b in ipairs(batch.rows) do hub.costSel[b.key] = true; COST.qty[b.key] = b.n > 1 and b.n or nil end
        again()
      end }
  end
  if #recipes > 0 then
    list[#list + 1] = { title = "Comment lire ces chiffres", quality = 1, icon = "Interface\\Icons\\INV_Misc_Note_01", noWish = true,
      sub = string.format("%d recettes au prix complet, %d avec un composant sans prix. Clic sur une recette : détail de chaque composant.", priced, unknown),
      tipLines = { "Coût de revient : somme des composants au prix le plus bas connu (marchand, hôtel des ventes, ou fabrication par un de tes personnages qui connaît la recette du composant).",
        "Bénéfice : prix de vente à l'hôtel des ventes, moins la commission, le dépôt et le coût de revient. Le jeu te rend le dépôt si l'objet se vend.",
        "Prix des marchands : notés à chaque visite. Prix de l'hôtel des ventes : les plus récents, lus par toi ou par ta guilde.",
        "Les composants que tu possèdes déjà sont signalés : les utiliser ne coûte rien de plus, mais ils ont une valeur de revente." } }
  end
  -- Image de la recette : objet créé, ou sort d'un enchantement (clé « s… »)
  local function craftIcon(key)
    if type(key) == "number" then return itemIcon(key) end
    local e = ns:RecipeByCode(key)
    return e and ns:RecipeIcon(e) or "Interface\\Icons\\Trade_Engraving"
  end
  -- Ce qui rapporte d'abord, puis le reste
  local nUp, group, least = 0, nil, ns.ProfitMin()
  for _, x in ipairs(recipes) do if (x.cost.margin or -1) >= least then nUp = nUp + 1 end end
  if #recipes > 0 then
    local top, rows = recipes[1].cost.margin, {}
    for i = 1, math.min(3, nUp) do
      local x = recipes[i]
      rows[i] = { icon = craftIcon(x.key), title = x.r.n or ns.CraftItemName(x.key), sub = ns.FrEn("coûte ", "costs ") .. M(math.floor((x.cost.unit or 0) + 0.5)), right = "+" .. ns.MoneyShort(math.floor(x.cost.margin + 0.5)), color = { 0.35, 1, 0.45 },
        tip = "Clic : détail des composants", go = function() hub.costOpen[x.key] = true; ns:ShowHub("profs") end }
    end
    ns._Hero({ left = left, icon = cur.icon or ns.RecipeLineIcon(cur.skillLine), over = cur.name .. " " .. cur.rank .. "/" .. cur.max,
      title = nUp > 0 and ns.N(nUp, ns.FrEn("recette rentable", "profitable recipe"), ns.FrEn("recettes rentables", "profitable recipes")) or ns.FrEn("Rien de rentable aujourd'hui", "Nothing profitable today"),
      line = string.format(ns.FrEn("%d recettes chiffrées sur %d", "%d recipes priced out of %d"), priced, #recipes), pct = priced / #recipes * 100,
      stats = { { top and top > 0 and "+" .. ns.MoneyShort(math.floor(top + 0.5)) or "—", ns.FrEn("le meilleur bénéfice", "the best profit"), top and top > 0 and { 0.35, 1, 0.45 } or nil }, { priced, ns.FrEn("au prix complet", "fully priced") }, { unknown, ns.FrEn("sans prix", "without a price"), unknown > 0 and { 1, 0.82, 0.3 } or nil } },
      head = ns.FrEn("À fabriquer pour revendre", "To craft and resell"), rows = rows, none = ns.FrEn("Lis les prix des composants à l'hôtel des ventes : ce qui rapporte s'affichera ici.", "Read reagent prices at the auction house: what pays will show up here.") })
  end
  for _, x in ipairs(recipes) do
    local c, r = x.cost, x.r
    local g = (c.margin or -1) >= least and "up" or "rest"
    if g ~= group then
      group = g
      list[#list + 1] = { header = g == "up" and "À fabriquer pour revendre" or "Le reste", count = g == "up" and nUp or #recipes - nUp }
    end
    local isOpen = hub.costOpen[x.key]
    local sub
    if c.missing > 0 then
      sub = string.format("|cffff8000%d composant%s sans prix|r · connu : %s", c.missing, c.missing > 1 and "s" or "", M(math.floor(c.total + 0.5)))
    else
      sub = "Coût de revient " .. M(math.floor(c.unit + 0.5)) .. ((r.m or 1) > 1 and string.format(" l'unité (%g par fabrication)", r.m) or "")
        .. (c.sale and ((c.via and " · marchand " or " · HV ") .. M(math.floor(c.sale + 0.5)) .. ((c.deposit or 0) >= c.sale * 0.01 and (c.deposit or 0) > 0 and (" · dépôt " .. M(math.floor(c.deposit + 0.5))) or "")) or " · pas vu à l'HV")
    end
    if x.unknown then sub = "|cff9d9d9d" .. ns.Tr("pas encore apprise") .. "|r · " .. sub end
    -- Compétence demandée (en rouge au-dessus de la tienne), spécialisation exigée, recharge, âge des prix
    local spell = x.e and x.e.spell
    local extra = {}
    -- (l'âge des prix d'abord : en bout de ligne, il était coupé le premier)
    local oldest
    for _, l in ipairs(c.lines) do
      if l.cost.src == "ah" then
        local _, t = ns:AHPriceInfo(l.id)
        if t and (not oldest or t < oldest) then oldest = t end
      end
    end
    if type(x.key) == "number" and c.sale and not c.via then
      local _, t = ns:AHPriceInfo(x.key)
      if t and (not oldest or t < oldest) then oldest = t end
    end
    local age = oldest and ns.AHAge(oldest)
    if age and time() - oldest > 2 * 86400 then extra[#extra + 1] = ns.FrEn("prix lus " .. age, "prices read " .. age) end
    if x.e and x.e.skill then
      extra[#extra + 1] = (x.e.skill > cur.rank and "|cffff5050" or "") .. ns.FrEn("compétence " .. x.e.skill, "skill " .. x.e.skill) .. (x.e.skill > cur.rank and "|r" or "")
    end
    local prof = cur.prof or curProf
    local need = spell and ns:RecipeSpec(spell, prof)
    if need then
      local mineSpec = ns:ProfessionSpec(prof)
      extra[#extra + 1] = (mineSpec == need and "" or "|cffff5050") .. ns.FrEn("spécialisation " .. need, need .. " specialization") .. (mineSpec == need and "" or "|r")
    end
    local cd = craftCooldown(spell)
    if cd then extra[#extra + 1] = ns.FrEn("recharge : ", "cooldown: ") .. cd end
    if qtyOf(x.key) > 1 then extra[#extra + 1] = "|cffffd100" .. ns.FrEn(qtyOf(x.key) .. " fabrications", qtyOf(x.key) .. " crafts") .. "|r" end
    if #extra > 0 then sub = sub .. " · " .. table.concat(extra, " · ") end
    local picked = sel[x.key]
    local e = { key = "craft:" .. tostring(x.key), title = (picked and "|TInterface\\RaidFrame\\ReadyCheck-Ready:0|t " or "") .. (r.n or ns.CraftItemName(x.key)), quality = itemQuality(x.key), noWish = true,
      icon = craftIcon(x.key), sub = sub, tipLines = { "Clic : détail des composants", picked and "Clic droit : retirer de la sélection" or "Clic droit : ajouter à la sélection" },
      onClick = function() hub.costOpen[x.key] = not hub.costOpen[x.key]; ns:ShowHub("profs") end,
      onRightClick = function() sel[x.key] = not sel[x.key] or nil; ns:ShowHub("profs") end }
    if type(x.key) == "number" then e.id = x.key end
    if c.margin then
      e.right = (c.margin >= 0 and "+" or "-") .. M(math.floor(math.abs(c.margin) + 0.5))
      e.rightColor = c.margin >= 0 and { 0.3, 1, 0.4 } or { 1, 0.4, 0.4 }
      -- Marge en % du coût de revient
      local pct = c.unit and c.unit > 0 and c.margin / c.unit * 100 or nil
      e.right2 = (c.unsure and ns.Tr("prix pas sûr") or c.margin >= 0 and ns.Tr("bénéfice") or ns.Tr("perte")) .. (pct and string.format(" · %+.0f %%", pct) or "")
      e.pct = pct
    end
    list[#list + 1] = e
    if isOpen then
      for _, l in ipairs(c.lines) do
        local adv = ns:ComponentAdvice(l)
        local lage
        if l.cost.src == "ah" then local _, t = ns:AHPriceInfo(l.id); lage = ns.AHAge(t) end
        list[#list + 1] = { key = "comp:" .. tostring(x.key) .. ":" .. l.id, id = l.id, quality = itemQuality(l.id), icon = itemIcon(l.id),
          title = "    " .. l.n .. " × " .. l.name, sub = adv, tipLines = { adv }, noWish = true,
          right = l.sub and M(math.floor(l.sub + 0.5)) or "?", right2 = (l.cost.src and ns.CRAFT_SRC[l.cost.src] or "sans prix") .. (lage and " · " .. lage or "") }
      end
      -- Fiche de la recette, et nombre de fabrications prévues
      if spell then
        list[#list + 1] = { key = "costrec:" .. tostring(x.key), title = "    " .. ns.Tr("Voir la fiche de la recette"), quality = 1, noWish = true,
          icon = "Interface\\Icons\\INV_Scroll_03", sub = "Composants, où apprendre, qui la connaît", onClick = function() ns:_ShowRecipe(spell) end }
      end
      local q = qtyOf(x.key)
      list[#list + 1] = { key = "costqty:" .. tostring(x.key), title = "    " .. ns.FrEn("Fabrications prévues : " .. q, "Planned crafts: " .. q), quality = 1, noWish = true,
        icon = "Interface\\Icons\\INV_Misc_Gear_01", sub = "Clic : changer le nombre (sélection et liste de courses)",
        right = c.missing == 0 and M(math.floor(c.total * q + 0.5)) or "", right2 = c.margin and q > 1 and ns.FrEn((c.margin >= 0 and "+" or "-") .. M(math.floor(math.abs(c.margin) * math.max(1, r.m or 1) * q + 0.5)) .. " en tout",
          (c.margin >= 0 and "+" or "-") .. M(math.floor(math.abs(c.margin) * math.max(1, r.m or 1) * q + 0.5)) .. " in all") or nil,
        onClick = function()
          ns.Ask({ text = ns.Tr("Combien de fabrications ?"), edit = tostring(q), max = 4, onAccept = function(t)
            local n = tonumber(tostring(t or ""):match("%d+"))
            COST.qty[x.key] = n and n > 1 and math.min(n, 1000) or nil
            ns:ShowHub("profs")
          end })
        end }
      if c.missing == 0 then
        local made = math.max(1, r.m or 1)
        local verdict
        if c.margin and c.margin > 0 then verdict = string.format(c.via and "Rentable : %s de bénéfice par objet, chez n'importe quel marchand." or "Rentable : environ %s de bénéfice par objet vendu à l'HV, commission et dépôt retirés.", M(math.floor(c.margin + 0.5)))
        elseif c.margin then verdict = "Pas rentable à la revente : à fabriquer seulement pour ton usage ou celui de la guilde."
        else verdict = "Pas de prix de vente connu à l'HV pour comparer." end
        list[#list + 1] = { title = "    Total : " .. M(math.floor(c.total + 0.5)) .. (made > 1 and string.format(" pour %g objets", made) or ""), quality = 1, noWish = true,
          icon = "Interface\\Icons\\INV_Misc_Coin_01", sub = verdict, tipLines = { verdict } }
      end
    end
  end
  showRows(list, "Aucune recette lue pour ce métier : ouvre sa fenêtre une fois (ou attends la lecture automatique à la connexion).")
end

-- Recettes de faveur : recherche par nom (le temps de la session)
local FAVOR_FIND = {}
ns._FavorFind = FAVOR_FIND -- (tests)
-- Recettes de faveur : emplacement de l'objet fabriqué
local FAVOR_SLOTS = { { "", "Tous" }, { "INVTYPE_HEAD", "Tête" }, { "INVTYPE_SHOULDER", "Épaules" }, { "INVTYPE_CLOAK", "Dos" },
  { "INVTYPE_CHEST", "Torse" }, { "INVTYPE_WRIST", "Poignets" }, { "INVTYPE_HAND", "Mains" }, { "INVTYPE_WAIST", "Taille" },
  { "INVTYPE_LEGS", "Jambes" }, { "INVTYPE_FEET", "Pieds" }, { "jewel", "Bijoux, anneaux, cous" }, { "weapon", ns.FrEn("Armes", "Weapons") },
  { "other", ns.FrEn("Autres objets", "Other items") } }

-- Maîtres et rangs d'un métier : chaque rang (niveau, prix, qui l'enseigne), puis tous les maîtres de ton camp, ceux de
-- ta carte d'abord ; clic : repère sur la carte
local RANK_NAMES = { Apprentice = "Apprenti", Journeyman = "Compagnon", Expert = "Expert", Artisan = "Artisan" }
local function PROF_TRAINERS(cur)
  local line, list = cur.skillLine, {}
  local ranks = ns._PlanRanks(line, 0, 1000)
  hub.pageSub:SetText(string.format("%s %d/%d · %s", cur.name, cur.rank, cur.max, ns.FrEn("les rangs du métier et où les apprendre.", "the profession's ranks and where to learn them.")))
  list[#list + 1] = { header = ns.FrEn("Rangs du métier", "Profession ranks"), count = #ranks }
  for _, r in ipairs(ranks) do
    local done = cur.max >= r.cap
    local who = not done and ns:RankTeacher(line, r.cap) or nil
    local tooLow = not done and (r.level or 0) > (UnitLevel("player") or 0)
    list[#list + 1] = { key = "rank:" .. r.cap, title = ns.Tr(RANK_NAMES[r.rank] or r.rank) .. "  |cff9d9d9d" .. ns.FrEn("jusqu'à " .. r.cap, "up to " .. r.cap) .. "|r",
      quality = done and 0 or 1, noWish = true, icon = "Interface\\Icons\\INV_Misc_Book_11", titleColor = done and { 0.6, 0.6, 0.6 } or nil,
      sub = done and ns.FrEn("appris", "learned") or (ns.FrEn("compétence " .. r.from, "skill " .. r.from) .. ((r.level or 0) > 0 and (" · " .. (tooLow and "|cffff6060" or "") .. ns.FrEn("niveau " .. r.level, "level " .. r.level) .. (tooLow and "|r" or "")) or "")
        .. (r.quest and (" · " .. ns.FrEn("par une quête", "from a quest")) or "")
        .. (r.book and (" · " .. ns.FrEn("livre « " .. ns.CraftItemName(r.book) .. " »", "book \"" .. ns.CraftItemName(r.book) .. "\"")) or "")
        .. (who and (" · " .. who.name .. " · " .. ns:TrainerPlace(who)) or "")),
      right = not done and (r.cost or 0) > 0 and ns.MoneyText(r.cost) or nil, right2 = who and who.x and "clic : placer un repère" or nil,
      onClick = who and who.x and function() ns.GoTo(who.map, who.x, who.y, who.name) end or nil }
  end
  local here = C_Map and C_Map.GetBestMapForUnit and select(2, pcall(C_Map.GetBestMapForUnit, "player"))
  local all, dist = {}, {}
  for _, t in ipairs(ns:ProfTrainers(ns.RecipeLineName(line))) do
    all[#all + 1] = t
    dist[t] = t.map and t.x and ns.DistanceTo and ns.DistanceTo(t.map, t.x, t.y) or false
  end
  -- Le plus près d'abord (distance réelle sur ton continent), puis ta carte, puis le rang
  table.sort(all, function(a, b)
    local da, db = dist[a], dist[b]
    if (da and true) ~= (db and true) then return da and true or false end
    if da and db and da ~= db then return da < db end
    local ha, hb = a.map == here, b.map == here
    if ha ~= hb then return ha end
    if a.cap ~= b.cap then return a.cap > b.cap end
    return (a.name or "") < (b.name or "")
  end)
  list[#list + 1] = { header = ns.FrEn("Maîtres de ton camp", "Trainers of your faction"), count = #all }
  for _, t in ipairs(all) do
    list[#list + 1] = { key = "trainer:" .. t.id, title = t.name .. "  |cff9d9d9d" .. (t.sub or "") .. "|r", quality = 1, noWish = true,
      icon = "Interface\\Icons\\INV_Misc_Map_01", sub = ns:TrainerPlace(t) .. (t.cap > 0 and (" · " .. ns.FrEn("jusqu'à " .. t.cap, "up to " .. t.cap)) or "") -- (0 : pas connu)
        .. (t.spec and (" · |cffffd100" .. t.spec .. "|r") or ""),
      right = dist[t] and ns.DistanceText(dist[t]) or nil, right2 = t.x and "clic : placer un repère" or nil, onClick = t.x and function() ns:TrainerWaypoint(t) end or nil }
  end
  -- Pour chaque métier, le maître le plus proche de toi
  local near = ns:NearestTrainers()
  list[#list + 1] = { header = ns.FrEn("Le plus proche, pour chaque métier", "Nearest, for each profession"), count = #near }
  for _, x in ipairs(near) do
    local t = x.t
    list[#list + 1] = { key = "near:" .. x.prof, title = ns.Tr(x.prof), titleColor = x.mine and { 1, 0.82, 0 } or nil, quality = 1, noWish = true,
      icon = "Interface\\Icons\\INV_Misc_Map_01", sub = t.name .. " · " .. ns:TrainerPlace(t) .. " · " .. ns.FrEn("jusqu'à " .. t.cap, "up to " .. t.cap),
      right = x.dist and ns.DistanceText(x.dist) or nil, right2 = "clic : placer un repère", onClick = function() ns:TrainerWaypoint(t) end }
  end
  showRows(list, "Aucun maître connu pour ce métier.")
end

-- Objets de campement : ceux de tes métiers d'abord ; posés près d'un feu de camp, ils donnent leur bonus à ceux qui s'y
-- reposent. Clic : la recette
local function PROF_CAMPING(cur)
  local list, n = {}, 0
  for _, g in ipairs(ns:CampingObjects()) do
    list[#list + 1] = { header = (g.prof or "?") .. (g.mine and ("  |cff9d9d9d" .. g.rank .. "|r") or ""), count = #g.rows }
    for _, o in ipairs(g.rows) do
      n = n + 1
      local can = g.rank and g.rank >= o.skill
      list[#list + 1] = { key = "camp:" .. o.item, id = o.item, title = ns.CraftItemName(o.item), quality = 1, icon = itemIcon(o.item), noWish = true,
        sub = ns.FrEn("compétence " .. o.skill, "skill " .. o.skill) .. " · " .. o.effect,
        right = o.known and ns.FrEn("connue", "known") or g.mine and not can and ns.FrEn("plus tard", "later") or nil,
        rightColor = o.known and { 0.25, 1, 0.25 } or nil, tipLines = { o.effect, " ", "Clic : voir la recette" },
        onClick = o.e and function() ns:_ShowRecipe(o.spell) end or nil }
    end
  end
  hub.pageSub:SetText(ns.FrEn("Posés près d'un feu de camp, ces objets donnent leur bonus à ceux qui s'y reposent. Ils partagent une heure de recharge.",
    "Placed near a campfire, these objects give their bonus to those resting there. They share a one-hour cooldown."))
  showRows(list, "Aucun objet de campement connu.")
end

PAGE_FUNCS.profs = function()
  local profs = ns:MyProfessions()
  clearToolbar()
  -- Recettes, favoris et liste de courses : HubMetiers.lua ; ici « À apprendre » et « Coûts de fabrication »
  local tab = hub.profTab or "book"
  if tab == "sum" then return ns._CraftHome() end -- (HubMetiersAccueil.lua)
  if tab ~= "learn" and tab ~= "cost" and tab ~= "plan" then return ns:ShowCraftBook(tab) end
  hub.pageTitle:SetText(tab == "learn" and "Recettes à apprendre" or tab == "plan" and "Monter son métier" or "Coûts et bénéfices")
  if tab == "plan" then return ns._ProfPlan(profs) end -- (HubPlanMetier.lua)
  if #profs == 0 then
    hub.pageSub:SetText("")
    local none = "Aucun métier appris (ou le client ne donne pas encore tes métiers)."
    if #(ns.NearestTrainers and ns:NearestTrainers() or {}) == 0 then showText(none) return end
    -- (la suite : les maîtres les plus proches, sur la Vue d'ensemble)
    hub.pageSub:SetText(none)
    showRows({ { key = "prof:near", title = ns.FrEn("Voir les maîtres les plus proches", "See the nearest trainers"), quality = 1, noWish = true,
      icon = "Interface\\Icons\\INV_Misc_Map_01", sub = ns.FrEn("Pour apprendre un premier métier", "To learn a first profession"),
      onClick = function() hub.profTab = "sum"; resetScroll(); ns:ShowHub("profs") end } })
    return
  end
  if not hub.profSel then hub.profSel = profs[1].skillLine end
  local cur
  for i, p in ipairs(profs) do
    if p.skillLine == hub.profSel then cur = p end
  end
  cur = cur or profs[1]
  local left = ns:CraftSideNav(cur.skillLine, function(l) hub.profSel = l; resetScroll(); ns:ShowHub("profs") end)
  -- Filtre « D'où vient la recette » pour les recettes à trouver ailleurs
  local SRC_CHOICES = { { false, "Toutes les sources", "toutes" }, { "v", "Vendeur" }, { "d", "Butin" }, { "r", "Réputation" }, { "q", "Quête" }, { "w", "Monde" },
    { "c", "Contenant" }, { "f", "Pêche" }, { "norep", "Sans réputation ni faveur" } }
  if tab == "cost" then return PAGE_CRAFT_COSTS(cur, left) end
  -- (recettes, maîtres, faveur, campement : le choix « Voir » de la page, HX.VIEWS)
  local trainersView, campView = hub.profView == "trainers", hub.profView == "camp"
  local favor = hub.profSrc == "favor"
  local plan = ns:ProfessionPlan(cur, 25)
  if not trainersView and not campView then
    if not favor then ns._ToolChoice(1, "Source", SRC_CHOICES, hub.profSrc or false, function(v) hub.profSrc = v; hub.profSlot = false; resetScroll(); ns:ShowHub("profs") end) end
    toolButton(favor and 1 or 2, "Autre camp (" .. #plan.otherSide .. ")", 110, function() hub.profOther = hub.profOther ~= true; resetScroll(); ns:ShowHub("profs") end, hub.profOther == true)
  end
  if trainersView then return PROF_TRAINERS(cur) end
  if campView then return PROF_CAMPING(cur) end
  -- Recettes de faveur : par emplacement de l'objet fabriqué
  if hub.profSrc == "favor" then
    ns._ToolChoice(2, "Emplacement", FAVOR_SLOTS, hub.profSlot or "", function(v) hub.profSlot = v ~= "" and v or false; resetScroll(); ns:ShowHub("profs") end)
    -- Recherche par nom dans les recettes de faveur (vide : toutes)
    local fq = FAVOR_FIND.q
    toolButton(3, fq and ns.FrEn("Recherche : « " .. fq .. " »", "Search: \"" .. fq .. "\"") or "Chercher une recette…", 150, function()
      ns.Ask({ text = ns.Tr("Nom de la recette (vide : toutes) :"), edit = fq or "", max = 40, onAccept = function(t)
        t = strtrim and strtrim(t or "") or tostring(t or "")
        FAVOR_FIND.q = t ~= "" and t or nil
        resetScroll(); ns:ShowHub("profs")
      end })
    end, fq ~= nil)
  end
  local spec = plan.spec
  local favTotal, favKnown -- (recettes de faveur du métier : la fiche en parle, sinon du maître)
  hub.pageSub:SetText(string.format("%s %d/%d%s · %d recettes connues sur %d. %s", cur.name, cur.rank, cur.max, spec and (" · |cffffd100" .. spec .. "|r") or "", plan.known, plan.total,
    #plan.now > 0 and string.format("À apprendre maintenant : %d pour %s.", #plan.now, ns.MoneyText(plan.costNow)) or "Rien de nouveau chez le maître pour l'instant."))
  local list = {}
  local function row(r, head)
    local gain, pct = ns:RecipeGain(r)
    local where = ns:RecipeWhere(r)
    local repText, repOk = ns:RecipeRep(r)
    local srcs = {}
    for c in r.src:gmatch(".") do srcs[#srcs + 1] = ns.PROF_SOURCE_FR[c] or c end
    -- (ni maître ni vendeur : « butin » ne disait pas où aller ; le boss, la créature ou la quête)
    local e0 = not r.rank and #where == 0 and not r.src:find("[tv]") and ns:RecipeBySpell(r.spell)
    local okS, from = pcall(function() return e0 and ns:RecipeShortSource(e0) end)
    if okS and ns.isStr(from) then srcs = { from } end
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
      sub = sub, noWish = true, onClick = r.spell and not r.rank and function() ns:_ShowRecipe(r.spell) end or nil }
    if r.spell and not r.rank then
      local ign = ns.TrainerIgnored and ns.TrainerIgnored(r.spell)
      e.tipLines = { "Clic : voir la recette", ign and "|cff808080Clic droit : ne plus ignorer|r" or "|cff808080Clic droit : ignorer cette recette|r" }
      e.onRightClick = function() ns.TrainerToggleIgnore(r.spell) end
      if ign then e.quality = 0 end
    else e.tipLines = { "Clic : voir la recette" } end
    if r.creates then e.id = r.creates end
    if gain then e.right, e.rightColor, e.right2, e.pct = string.format("+%.1f", gain), { 0.12, 1, 0.2 }, string.format("+%.0f %% pour toi", pct), pct
    elseif r.cost and r.cost > 0 then e.right = ns.MoneyText(r.cost) end
    return e
  end
  -- Clic droit sur le titre d'une section : ignorer toutes ses recettes (« Ignorées » : toutes les reprendre)
  local function section(title, rows, head)
    if #rows == 0 then return end
    local restore = rows == plan.ignored
    list[#list + 1] = { header = title, count = #rows, fold = "rec:" .. strtrim(title:match("^[^·(]+") or title),
      headTip = restore and "Clic droit : ne plus ignorer aucune de ces recettes" or "Clic droit : ignorer toutes les recettes de cette section",
      onRightClick = function()
        local ids = {}
        for _, r in ipairs(rows) do if r.spell and not r.rank then ids[#ids + 1] = r.spell end end
        ns.TrainerSetIgnored(ids, not restore)
      end }
    for _, r in ipairs(rows) do list[#list + 1] = row(r, head) end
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
      for _, r in ipairs(g.rows) do list[#list + 1] = row(r, "|cff00ff00À apprendre|r · ") end
    end
  end
  section("Rang de métier suivant", plan.ranks, "")
  section("Bientôt chez le maître (25 prochains points)", plan.soon, "|cffaaaaaaBientôt|r · ")
  -- Filtre de source : lettre des données, faveur des marchands, ou sans réputation ni faveur
  local s = hub.profSrc
  local function srcOk(r)
    if not s then return true end
    if s == "favor" then return r.favor ~= nil and ns.RecipeSlotIs(r, hub.profSlot) end
    if s == "norep" then return #(r.rep or {}) == 0 and not r.favor end
    return (r.src or ""):find(s, 1, true) ~= nil
  end
  local function only(l) if not s then return l end local o = {}; for _, r in ipairs(l) do if srcOk(r) then o[#o + 1] = r end end return o end
  local srcName = s and (ns.PROF_SOURCE_FR[s] or (s == "favor" and "faveur des marchands") or (s == "norep" and "sans réputation ni faveur")) or nil
  -- Recettes de faveur : les marchands qui les vendent (ton camp), le plus près d'abord ; clic : repère sur la carte
  if s == "favor" then
    local rows = only(plan.elsewhere)
    for _, r in ipairs(only(plan.now)) do rows[#rows + 1] = r end
    local vend = ns.RecipeVendorsOf(rows)
    if #vend > 0 then
      list[#list + 1] = { header = ns.FrEn("Marchands des recettes de faveur", "Merchant's Favor recipe vendors"), count = #vend }
      for _, n in ipairs(vend) do
        list[#list + 1] = { key = "favv:" .. n.id, title = n.name, quality = 1, noWish = true, icon = "Interface\\Icons\\INV_Misc_Coin_02", titleColor = { 1, 0.82, 0 },
          sub = (n.place or "") .. (n.x and string.format(" (%.1f, %.1f)", n.x, n.y) or "") .. " · " .. ns.FrEn(n.count .. " recettes", n.count .. " recipes"),
          right2 = n.x and "clic : placer un repère" or nil, onClick = n.x and function() ns.GoTo(n.map, n.x, n.y, n.name) end or nil }
      end
    end
  end
  if s == "favor" then
    -- Toutes les recettes de faveur du métier, connues comprises (marquées), sous le titre de leur emplacement
    local q = FAVOR_FIND.q and ns.Fold(FAVOR_FIND.q) or ""
    local groups = {}
    for _, e in ipairs(ns:FavorRecipes(cur)) do
      local r = e.r
      if ns.RecipeSlotIs(r, hub.profSlot) and (q == "" or ns.Fold(ns:RecipeName(r) or ""):find(q, 1, true)) then
        local slot = "other"
        for _, c in ipairs(FAVOR_SLOTS) do if c[1] ~= "" and c[1] ~= "other" and ns.RecipeSlotIs(r, c[1]) then slot = c[1] break end end
        groups[slot] = groups[slot] or {}
        table.insert(groups[slot], e)
      end
    end
    local any = false
    favTotal, favKnown = 0, 0
    for _, c in ipairs(FAVOR_SLOTS) do
      local g = groups[c[1]]
      if g then
        any = true
        table.sort(g, function(a, b)
          if a.known ~= b.known then return not a.known end
          if a.r.skill ~= b.r.skill then return a.r.skill < b.r.skill end
          return (a.r.spell or 0) < (b.r.spell or 0)
        end)
        local known = 0
        for _, e in ipairs(g) do if e.known then known = known + 1 end end
        favTotal, favKnown = favTotal + #g, favKnown + known
        list[#list + 1] = { header = ns.FrEn("Faveur · " .. c[2] .. (known > 0 and (" · " .. known .. " connue" .. (known > 1 and "s" or "")) or ""),
          "Favor · " .. c[2] .. (known > 0 and (" · " .. known .. " known") or "")), count = #g }
        for _, e in ipairs(g) do
          local x = row(e.r, e.known and "|cff40ff40Connue|r · " or "")
          if e.known then x.right, x.right2, x.rightColor, x.pct = "connue", nil, { 0.25, 1, 0.25 }, nil end
          list[#list + 1] = x
        end
      end
    end
    if not any then
      list[#list + 1] = { header = q ~= "" and ns.FrEn("Aucune recette de faveur ne correspond à « " .. FAVOR_FIND.q .. " »", "No Favor recipe matches \"" .. FAVOR_FIND.q .. "\"")
        or "Aucune recette de faveur pour ce métier", count = 0 }
    end
  else
    section(s and ("À trouver ailleurs · " .. srcName) or "À trouver ailleurs (vendeurs, quêtes, butin, réputation)", only(plan.elsewhere), "")
  end
  if hub.profOther == true then section("Côté de l'autre camp (hôtel des ventes ou un ami)", only(plan.otherSide), "|cff9d9d9dAutre camp|r · ") end
  section("Pas accessible pour toi (spécialisation ou réputation)", plan.locked, "|cff9d9d9dBloqué|r · ")
  section("Ignorées", plan.ignored, "|cff808080Ignorée|r · ")
  do
    -- La fiche : ce qu'il y a à prendre chez le maître, et les recettes qui t'améliorent
    local seen, best = {}, {}
    for _, d in ipairs(list) do if (d.pct or 0) > 0 and d.onClick and not seen[d.key] then seen[d.key] = true; best[#best + 1] = d end end
    table.sort(best, function(a, b) if a.pct ~= b.pct then return a.pct > b.pct end return tostring(a.key) < tostring(b.key) end)
    local nNow = #plan.now
    hub.pageSub:SetText(favTotal and ns.FrEn("Les recettes vendues contre des faveurs marchandes.", "The recipes sold for Merchant's Favors.") or "Les recettes de ton métier que tu n'as pas encore, et où les trouver.")
    if favTotal then
      ns._Hero({ left = left, icon = "Interface\\Icons\\INV_Misc_Coin_17", over = ns.FrEn("Tes faveurs marchandes", "Your Merchant's Favors"), title = ns.N(ns:FavorCount(), ns.FrEn("faveur", "favor"), ns.FrEn("faveurs", "favors")),
        line = string.format(ns.FrEn("%d recettes connues sur %d", "%d recipes known out of %d"), favKnown, favTotal), pct = favTotal > 0 and favKnown / favTotal * 100 or nil,
        stats = { { favTotal - favKnown, ns.FrEn("à apprendre", "to learn") }, { cur.rank .. " / " .. cur.max, cur.name } },
        head = ns.FrEn("Les plus utiles pour toi", "Most useful for you"), rows = ns._HeroRows(best, function() return true end),
        none = ns.FrEn("Aucune de ces recettes n'améliore ton équipement.", "None of these recipes upgrades your gear.") })
      return showRows(list, "Tu connais déjà toutes les recettes accessibles à ce niveau de compétence.")
    end
    -- (les mêmes nombres que la vue d'ensemble et le livre de recettes)
    local allN, allK = 0, 0
    if ns._CraftCountOf then allN, allK = ns._CraftCountOf(cur.skillLine) end
    if allN == 0 then allN, allK = plan.total, plan.known end
    ns._Hero({ left = left, icon = cur.icon or ns.RecipeLineIcon(cur.skillLine), over = cur.name .. " " .. cur.rank .. "/" .. cur.max .. (spec and " · " .. spec or ""),
      title = nNow > 0 and ns.N(nNow, ns.FrEn("recette à apprendre", "recipe to learn"), ns.FrEn("recettes à apprendre", "recipes to learn")) or ns.FrEn("Rien de nouveau chez le maître", "Nothing new at the trainer"),
      line = string.format(ns.FrEn("%d connues sur %d", "%d known out of %d"), allK, allN), pct = allN > 0 and allK / allN * 100 or nil,
      stats = { { nNow > 0 and ns.MoneyShort(plan.costNow) or "—", ns.FrEn("à payer", "to pay") }, { #plan.soon, ns.FrEn("bientôt", "coming up") }, { #plan.elsewhere, ns.FrEn("à trouver ailleurs", "to find elsewhere") } },
      head = ns.FrEn("Les plus utiles pour toi", "Most useful for you"), rows = ns._HeroRows(best, function() return true end),
      none = ns.FrEn("Aucune de ces recettes n'améliore ton équipement.", "None of these recipes upgrades your gear.") })
  end
  showRows(list, "Tu connais déjà toutes les recettes accessibles à ce niveau de compétence.")
end

-- Talents : « Mes talents » (tes talents appris) et « Talents conseillés » (build de ForeverDB comparé à tes talents).
-- Arbres en lecture seule : rien ne se remplit à la main, tu apprends tes talents dans la fenêtre du jeu.
-- Planificateur : toutes les classes, deux plans chacune, codes de build (TalentPlans.lua)
local function talentPlanPage()
  local _, myCls = UnitClass("player")
  if not (ns.TALENT_CLASSES and ns.TALENT_CLASSES[hub.talClass or ""]) then hub.talClass = myCls end
  local token = hub.talClass
  local trees = ns.TalentClassTrees and ns.TalentClassTrees(token)
  local g = hub.talGrid
  if not trees then hub.pageSub:SetText(""); showText("Arbres de talents de cette classe introuvables.") return end
  local classes = {}
  for _, c in ipairs(ns.TalentPlanClasses()) do classes[#classes + 1] = { c, className(c) .. (c == myCls and ns.FrEn(" (ta classe)", " (your class)") or "") } end
  ns._ToolChoice(2, "Classe", classes, token, function(v) hub.talClass = v; ns:ShowHub("talents") end)
  local slot = ns.TalentPlanSlot(token)
  local slots = {}
  for i = 1, 2 do
    local p = ns.TalentPlanOf(token, i)
    slots[i] = { i, "Plan " .. i .. (#p.order > 0 and ("   |cff8a94a6" .. #p.order .. " / 51|r") or ""), "Plan " .. i }
  end
  ns._ToolChoice(3, "", slots, slot, function(v) ns.TalentPlanSlot(token, v); ns:ShowHub("talents") end).tip = "Deux plans par classe, gardés pour tous tes personnages"
  local mine = ns.TalentMineByCode(token)
  local acts = { { "import", ns.FrEn("Importer un build…", "Import a build…") }, { "export", ns.FrEn("Copier ce plan", "Copy this plan") } }
  if mine then acts[#acts + 1] = { "mine", ns.FrEn("Reprendre mes talents", "Use my talents") } end
  -- (24/12/2026) les talents du dernier joueur inspecté, le temps de la session
  local seen = ns.InspectedTalents and ns.InspectedTalents()
  if seen then acts[#acts + 1] = { "seen", string.format(ns.FrEn("Reprendre les talents de %s", "Use %s's talents"), seen.name) } end
  acts[#acts + 1] = { "clear", ns.FrEn("Effacer ce plan", "Clear this plan") }
  -- Un plan qui a déjà des points n'est jamais remplacé sans le demander (celui de la classe du build, qui n'est pas
  -- toujours la classe affichée) ; un plan vide est rempli tout de suite
  local function replacePlan(cls, apply)
    local n = #ns.TalentPlanOf(cls).order
    if n == 0 then apply() return end
    C_Timer.After(0, function()
      ns.Ask({ text = string.format(ns.FrEn("Le plan %d (%s) a déjà %d points : le remplacer ?", "Plan %d (%s) already has %d points: replace it?"), ns.TalentPlanSlot(cls), className(cls), n),
        accept = ns.FrEn("Remplacer", "Replace"), onAccept = apply })
    end)
  end
  toolButton(4, "Build ▾", 90, function(self)
    openChoiceMenu(self, acts, function(k)
      if k == "import" then
        ns.Ask({ text = ns.FrEn("Colle ici un lien de talentsforever.com, de wowforevertalents.com ou de Wowhead, ou un texte de build (Ctrl+V).",
            "Paste a talentsforever.com, wowforevertalents.com or Wowhead link, or a build text (Ctrl+V)."), edit = "", max = 0,
          accept = ns.FrEn("Importer", "Import"), onAccept = function(t)
            local cls, ranks, order = ns.TalentParseBuild(t)
            if not cls then ns.Notice(ranks) return end
            replacePlan(cls, function()
              hub.talClass = cls
              local ok, why = ns.TalentPlanSet(cls, ranks, order)
              if not ok then ns.Notice(why) return end
              ns.Notice(string.format(ns.FrEn("Build importé dans le plan %d (%s).", "Build imported into plan %d (%s)."), ns.TalentPlanSlot(cls), className(cls)))
              ns:ShowHub("talents")
            end)
          end })
      elseif k == "export" then
        ns:ShowText(ns.FrEn("Ton plan de talents", "Your talent plan"), ns.FrEn("Ctrl+C pour copier ; il s'importe dans la page Talents.", "Ctrl+C to copy; it imports on the Talents page."), ns.TalentPlanCode(token))
      elseif k == "mine" then
        replacePlan(token, function()
          local ok, why = ns.TalentPlanSet(token, mine)
          if not ok then ns.Notice(why) end
          ns:ShowHub("talents")
        end)
      elseif k == "seen" then
        replacePlan(seen.token, function()
          hub.talClass = seen.token
          local ok, why = ns.TalentPlanSet(seen.token, seen.ranks)
          if not ok then ns.Notice(why)
          else ns.Notice(string.format(ns.FrEn("Talents de %s repris dans le plan %d (%s).", "%s's talents copied into plan %d (%s)."), seen.name, ns.TalentPlanSlot(seen.token), className(seen.token))) end
          ns:ShowHub("talents")
        end)
      elseif k == "clear" then
        ns.Ask({ text = string.format(ns.FrEn("Effacer le plan %d ?", "Clear plan %d?"), slot), accept = ns.FrEn("Effacer", "Clear"),
          onAccept = function() ns.TalentPlanClear(token); ns:ShowHub("talents") end })
      end
    end)
  end).tip = "Importer ou copier un build, reprendre tes talents, effacer le plan"
  local plan = ns.TalentPlanOf(token)
  -- (points qu'une mise à jour du jeu a rendus impossibles : retirés, dit une fois en ouvrant la page)
  local lost = ns.TalentPlanFixed(token)
  if lost then
    ns.Notice(string.format(ns.FrEn("Le jeu a changé ces talents : %d point(s) de ton plan %d ont été retirés.", "The game changed these talents: %d point(s) of your plan %d were removed."), lost, slot))
  end
  local ranks = ns.TalentPlanRanks(plan)
  local toLearn = 0
  for ti = 1, 3 do
    local n = 0
    for _, e in ipairs(trees[ti].talents) do
      e.rank = ranks[e.code] or 0
      e.learned = mine and (mine[e.code] or 0) or nil
      if e.learned and e.rank > e.learned then toLearn = toLearn + (e.rank - e.learned) end
      n = n + e.rank
    end
    trees[ti].spent = n
  end
  hub.scroll:Hide()
  ns._HideRows()
  g:Show()
  g.order, g.votes, g.planMode, g.whyClass = ns.TalentPlanLevels(token), false, true, token
  -- Ordre des points, sous les arbres : un talent par niveau, du 10 au 60
  g.orderList = {}
  for _, k in ipairs(plan.order) do local e = trees.all[k]; if e then g.orderList[#g.orderList + 1] = e end end
  g.onTalentClick = function(e, button)
    local ok, why
    if button == "RightButton" then ok, why = ns.TalentPlanRemove(token, e.code) else ok, why = ns.TalentPlanAdd(token, e.code) end
    if not ok and why then ns.Notice(why) end
    ns:ShowHub("talents")
  end
  drawTalentGrid(g, trees)
  local n = #plan.order
  hub.pageSub:SetText(string.format(ns.FrEn("%s · plan %d · %d/%d/%d · %d / 51 points%s", "%s · plan %d · %d/%d/%d · %d / 51 points%s"), className(token), slot,
    trees[1].spent, trees[2].spent, trees[3].spent, n, mine and toLearn > 0 and " · " .. ns.N(toLearn, "point à apprendre", "points à apprendre") or "")
    .. "  |cff9a9a9a" .. ns.FrEn("(clic : +1 · clic droit : −1)", "(click: +1 · right-click: −1)") .. "|r")
end

PAGE_FUNCS.talents = function()
  local trees = ns:TalentTrees()
  hub.pageTitle:SetText("Talents")
  clearToolbar()
  hub.talGrid.planMode, hub.talGrid.onTalentClick, hub.talGrid.whyClass, hub.talGrid.orderList = false, false, false, false
  local builds = #trees > 0 and ns:ClassBuilds(trees) or {}
  if hub.talTab == "plan" or #trees == 0 then
    -- (sans arbres du jeu : le planificateur, qui n'en a pas besoin)
    hub.talTab = "plan"
    local entries = { { "trees", "Mes talents" }, { "plan", ns.FrEn("Planifier", "Plan") } }
    if #builds > 0 then entries[#entries + 1] = { header = "Builds conseillés" } end
    for _, bd in ipairs(builds) do entries[#entries + 1] = { bd.key, bd.name .. "  " .. bd.split } end
    toolButton(1, ns.FrEn("Afficher : planifier ▾", "Show: plan ▾"), 200, function(self)
      openChoiceMenu(self, entries, function(v)
        hub.talTab = (v == "trees" or v == "plan") and v or "builds"
        for _, bd in ipairs(builds) do if bd.key == v then ns:ApplyBuild(bd) end end
        resetScroll(); ns:ShowHub("talents")
      end, "plan")
    end).tip = "Tes talents, un build conseillé, ou ton plan pour n'importe quelle classe"
    talentPlanPage()
    return
  end
  -- Build suivi périmé (talents changés depuis) : remis sur celui qui correspond à tes talents, sans message
  if ns.TalentPlanSync then pcall(ns.TalentPlanSync, ns, trees, true, builds) end
  if hub.talTab ~= "builds" or #builds == 0 then hub.talTab = "trees" end
  -- Build montré et suivi : celui choisi dans le menu, sinon celui qui correspond le mieux à tes talents
  local cur = #builds > 0 and (ns:FollowedBuild(builds, trees, ns:ChosenBuildKey()) or builds[1]) or nil
  local seq = cur and ns:BuildSequence(cur, trees) or {}
  -- Une seule liste : tes talents, ou un des builds conseillés (il devient le build suivi)
  do
    local entries = { { "trees", "Mes talents" }, { "plan", ns.FrEn("Planifier", "Plan") } }
    if #builds > 0 then entries[#entries + 1] = { header = "Builds conseillés" } end
    for _, bd in ipairs(builds) do entries[#entries + 1] = { bd.key, bd.name .. "  " .. bd.split } end
    local onBuild = hub.talTab == "builds"
    local tb = toolButton(1, "Afficher : " .. (onBuild and cur.name or "mes talents") .. " ▾", 240, function(self)
      openChoiceMenu(self, entries, function(v)
        hub.talTab = (v == "trees" or v == "plan") and v or "builds"
        for _, bd in ipairs(builds) do if bd.key == v then ns:ApplyBuild(bd) end end
        resetScroll(); ns:ShowHub("talents")
      end, onBuild and cur.key or "trees")
    end)
    tb.tip = onBuild and ns.BuildSourceText(cur) or "Tes talents, un build conseillé comparé aux tiens, ou ton plan pour n'importe quelle classe"
  end
  local budget = ns:TalentBudget()
  hub.scroll:Hide()
  ns._HideRows()
  hub.talGrid:Show()

  if hub.talTab == "builds" and cur then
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
    hub.talGrid.votes, hub.talGrid.voteN = cur.votes or false, cur.guides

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
  hub.talGrid.order, hub.talGrid.votes = false, false
  drawTalentGrid(hub.talGrid, trees)
  local spent, per = 0, {}
  for i, t in ipairs(trees) do spent = spent + (t.spent or 0); per[i] = t.spent or 0 end
  local free = math.max(0, budget - spent)
  local nextTxt = ""
  -- (24/12/2026) ton propre plan passe devant le build suivi ; même calcul que le mot à l'écran (ns:NextTalentAdvice)
  local adv = free > 0 and ns:NextTalentAdvice(trees, cur, seq, budget) or nil
  if adv and adv.plan then
    nextTxt = string.format(ns.Tr(" Prochain point de ton plan : %s (%s)."), adv.name, adv.tree)
  elseif adv then
    nextTxt = string.format(" Prochain point conseillé : %s (%s).", adv.name, adv.tree)
  end
  local lvl = UnitLevel("player") or 60
  if budget == 0 and spent == 0 and lvl < 10 then
    hub.pageSub:SetText(string.format(ns.FrEn("Premier point de talent au niveau 10 (dans %s).", "First talent point at level 10 (in %s)."),
      ns.N(10 - lvl, ns.FrEn("niveau", "level"), ns.FrEn("niveaux", "levels"))))
    return
  end
  hub.pageSub:SetText(string.format("Tes talents : %s · %d / %d points%s.%s", table.concat(per, "/"), spent, budget,
    free > 0 and string.format(" (%d à placer dans la fenêtre des talents du jeu)", free) or "", nextTxt))
end

-- Harmonisations et clés : chaque chaîne de quêtes étape par étape, dépliable (état lu sur le client : quêtes
-- terminées, quêtes du journal, objets possédés)

-- Infobulle d'une étape du set de donjon : où, comment, ce qu'on y gagne
local function tipOf(st)
  local t = { st.z }
  if st.how then t[#t + 1] = st.how end
  if st.give then t[#t + 1] = ns.FrEn("Tu y gagnes : ", "You get: ") .. ns.Tr(st.give) end
  return t
end
-- Lieu d'une quête d'étape (HarmonisationsData.lua) : « carte,x,y,nom », « i<donjon>,nom » (repère à l'entrée du
-- donjon), « o<objet>,nom » (elle commence avec un objet trouvé) ; « nom~nom anglais »
local function attPlace(s)
  if not ns.isStr(s) or s == "" then return nil end
  local p, who
  local z, w = s:match("^i(%d+),(.*)$")
  if z then
    local m, x, y = ns.InstanceEntrance(z)
    p, who = { map = m, x = x, y = y, inst = ns.InstanceName and ns.InstanceName(tonumber(z)) }, w
  else
    local m, x, y, w2 = s:match("^(%d+),([%d.]+),([%d.]+),(.*)$")
    if m then p, who = { map = tonumber(m), x = tonumber(x), y = tonumber(y) }, w2
    else
      local item, w3 = s:match("^o(%d+),(.*)$")
      if not item then return nil end
      p, who = { item = tonumber(item) }, w3
    end
  end
  local fr, en = (who or ""):match("^(.-)~(.*)$")
  p.who = fr and ns.FrEn(fr, en) or who
  if p.who == "" then p.who = nil end
  return p
end
-- Quête d'une étape : niveau, niveau requis, objectif, départ et rendu (s, e). Plusieurs versions (camp, classe) :
-- celle de ton journal, sinon la première connue.
function ns.AttuneQuest(st)
  local data, pick = ns.ATTUNE_QUESTS or {}, nil
  for _, id in ipairs(st.q or {}) do
    if data[id] then
      pick = pick or id
      local Q = C_QuestLog
      local ok, on = pcall(Q and Q.IsOnQuest or function() end, id)
      if ok and on == true then pick = id; break end
    end
  end
  local r = pick and data[pick]
  if not r then return nil end
  return { id = pick, lvl = r[1], req = r[2], s = attPlace(r[3]), e = attPlace(r[4]),
    obj = ns.isStr(r[5]) and r[5] ~= "" and ns.FrEn(r[5], r[6] ~= "" and r[6] or r[5]) or nil }
end
-- « Helendis Riverhorn (Steppes ardentes) », « Maréchal Windsor (dans Profondeurs de Rochenoire) »
local function attPlaceText(p)
  if not p then return nil end
  local where = p.inst and (ns.Tr("dans") .. " " .. p.inst) or (p.map and ns._MapName and ns._MapName(p.map))
  if p.item then return (p.who or "?") .. " · " .. ns.Tr("objet trouvé") .. (where and (" (" .. where .. ")") or "") end
  return (p.who or "?") .. (where and (" (" .. where .. ")") or "")
end
PAGE_FUNCS.attune = function()
  local s, acc = skin(), accent()
  hub.pageTitle:SetText("Harmonisations")
  clearToolbar()
  local rec = ns:UpdateMyRecord()
  local groups = { open = {}, soon = {} }
  local doneCount, shown, anyOpen = 0, 0, false
  local todo, started = {}, 0 -- (la fiche : l'étape suivante de chaque accès)
  local set05 = ns.DungeonSet() -- (set de donjon amélioré : à part des accès, voir SetDonjon.lua)
  for _, a in ipairs(ns.ATTUNEMENTS) do
    local st, when = ns:AttuneState(a.key)
    if groups[st] then table.insert(groups[st], { a = a, when = when }) end
  end
  local list = {}
  local function block(entries, header)
    if #entries == 0 then return end
    list[#list + 1] = { header = header, count = #entries }
    -- En cours d'abord (la plus avancée en tête), puis à commencer, et les accès que tu as déjà à la fin
    local at = {}
    for i, e in ipairs(entries) do
      local p = ns:AttuneProgress(e.a)
      local n, fini = 0, p.done
      if not e.a.set then fini = ns.AttOf(rec, e.a.key) end
      for _, x in ipairs(p.steps) do if x.state == "done" then n = n + 1 end end
      at[e] = (fini and 2000 or n == 0 and 1000 or 500 - n / math.max(1, p.total) * 100) + i / 1000
    end
    table.sort(entries, function(x, y) return at[x] < at[y] end)
    for _, e in ipairs(entries) do
      local a = e.a
      if not a.set then shown = shown + 1 end
      local p = ns:AttuneProgress(a)
      local manual = rec.attManual and rec.attManual[a.key]
      local done
      if a.set then done = p.done else done = ns.AttOf(rec, a.key) end
      if done and not a.set then doneCount = doneCount + 1 end
      local doneSteps = 0
      for _, x in ipairs(p.steps) do if x.state == "done" then doneSteps = doneSteps + 1 end end
      -- Déplié par défaut : les chaînes commencées et pas finies
      local open = hub.attOpen[a.key]
      if open == nil then open = not done and doneSteps > 0 end
      if open and p.total > 0 then anyOpen = true end
      local nx = p.next and p.steps[p.next]
      if not done and doneSteps > 0 then started = started + 1 end
      if not done and nx and not e.when then
        todo[#todo + 1] = { _k = doneSteps / math.max(1, p.total), _n = #todo, icon = attIcon(a), title = ns.Tr(ns.AttStepName(nx.step)), sub = ns.Tr(a.name), right = doneSteps .. " / " .. p.total,
          tip = "Clic : voir la chaîne", go = function() hub.attOpen[a.key] = true; ns:ShowHub("attune") end }
      end
      local sub
      if done then sub = "|cff4dff66✓ Terminé|r" .. (manual ~= nil and " · coché à la main" or "")
      elseif p.total == 0 then sub = "Clé à ramasser en jeu (pas de chaîne de quêtes)" .. (manual == false and " · décoché à la main" or "")
      elseif not nx then sub = "Toutes les étapes sont faites" .. (manual == false and " · décoché à la main" or "")
      elseif doneSteps == 0 then sub = "Pas commencé · |cffffd1001re étape :|r " .. ns.AttStepName(nx.step) .. " |cff9a9a9a(" .. nx.step.z .. ")|r"
      else
        sub = string.format("|cffffd100Étape suivante :|r %s |cff9a9a9a(%s)|r%s", ns.AttStepName(nx.step), nx.step.z, nx.state == "log" and (nx.ready and " · |cff4dff66objectif accompli, à rendre|r" or " · |cff4dff66dans ton journal|r") or "")
      end
      if a.set and doneSteps == 0 and (UnitLevel("player") or 60) < 58 then sub = "Dès le niveau 58, avec les brassards de ton set de donjon" end
      -- Pas encore le niveau de l'étape suivante (celui de sa quête, sinon celui de son donjon)
      if not done and nx and not a.set then
        local aq = ns.AttuneQuest(nx.step)
        local info = nx.step.inst and ns.INSTANCE_INFO[nx.step.inst]
        local from = aq and aq.req or info and info[1] or 0
        if from > (UnitLevel("player") or 60) then sub = "|cffff8000" .. ns.FrEn("dès le niveau ", "from level ") .. from .. "|r · " .. sub end
      end
      if e.when then sub = "|cffffd100Ouvre le " .. e.when:gsub("^(%d+)-(%d+)-(%d+)$", "%3/%2") .. "|r · " .. sub end
      list[#list + 1] = { key = "att:" .. a.key, title = a.name, quality = 1, icon = attIcon(a), sub = sub,
        titleColor = done and { 0.3, 1, 0.4 } or nil,
        right = done and "|cff4dff66Fait|r" or (p.total > 0 and (doneSteps .. " / " .. p.total) or "—"),
        right2 = p.total > 0 and (open and "|TInterface\\Buttons\\UI-MinusButton-Up:18:18|t" or "|TInterface\\Buttons\\UI-PlusButton-Up:18:18|t") or "",
        pct = done and 100 or (p.total > 0 and doneSteps / p.total * 100 or nil),
        onClick = p.total > 0 and function() hub.attOpen[a.key] = not open; ns:ShowHub("attune") end or nil,
        onRightClick = not a.set and function() ns:ToggleAttManual(a.key); ns:ShowHub("attune") end or nil,
        tipLines = a.set and { "Clic : " .. (open and "replier" or "voir") .. " la chaîne", "Tes pièces de donjon deviennent leur version améliorée : elles sont reprises en échange.",
            "Être honoré auprès de l'Aube d'argent est demandé en route." } or { "Clic : " .. (open and "replier" or "voir") .. " la chaîne · clic droit : corriger ton statut à la main",
          "(l'addon lit tes quêtes terminées, ton journal et tes objets)" } }
      if open then
        if a.set and not done then
          local need, gold, cost, all = ns:SetShopping(p)
          if #need > 0 or gold > 0 then
            local tips = { "Pour toutes les étapes qui restent.", ns.Tr("Or demandé par les quêtes : ") .. ns.MoneyText(gold),
              cost and ns.Tr(all and "Objets, aux prix de l'hôtel des ventes : " or "Objets, pour ceux dont le prix est connu : ") .. ns.MoneyText(cost) or "Ouvre l'hôtel des ventes pour connaître le prix des objets." }
            for k, l in ipairs(ns.SetShoppingLines(need)) do table.insert(tips, k, l) end
            list[#list + 1] = { key = "att:" .. a.key .. ":buy", indent = 24, title = "À préparer d'avance", quality = 1, icon = "Interface\\Icons\\INV_Misc_Bag_10",
              titleColor = acc, sub = #need > 0 and table.concat(ns.SetShoppingLines(need), " · ") or "Tu as déjà tout ce qui s'achète.", right = ns.MoneyShort(gold + (cost or 0)),
              tipLines = tips }
          end
        end
        for i, x in ipairs(p.steps) do
          local st = x.step
          local isNext = i == p.next
          local needs = a.set and x.state ~= "done" and ns.SetStepNeeds(st) or nil
          local stateTxt = x.state == "done" and "|cff4dff66✓ Faite|r" or (x.state == "log" and (x.ready and "|cff4dff66Objectif accompli : à rendre|r" or "|cffffd100Dans ton journal|r")
            or (isNext and "|cffffd100► Prochaine étape|r" or "|cff9a9a9aÀ faire|r"))
          -- Départ et rendu de la quête (repères), son niveau et son objectif (HarmonisationsData.lua, d'après QuestieDB)
          local aq = ns.AttuneQuest(st)
          local from, to = aq and aq.s, aq and aq.e
          if st.go and not (from and from.map) then from = { map = st.go[1], x = st.go[2], y = st.go[3], who = from and from.who, item = from and from.item } end
          if st.inst and not from then
            local m, x, y = ns.InstanceEntrance(st.inst)
            from = { map = m, x = x, y = y, inst = ns.InstanceName and ns.InstanceName(st.inst) }
          end
          local name = ns.Tr(ns.AttStepName(st))
          local lvl = aq and aq.lvl and aq.lvl > 0 and string.format(ns.FrEn("niv. %d", "lvl %d"), aq.lvl) or nil
          list[#list + 1] = { key = "att:" .. a.key .. ":" .. i, indent = 24, title = ns.AttStepName(st), quality = 1, icon = st.item and x.state ~= "done" and itemIcon(st.item) or STEP_ICONS[x.state],
            titleColor = x.state == "done" and s.muted or (isNext and acc or s.text),
            sub = stateTxt .. " · " .. (needs or st.z) .. (lvl and (" · |cff9a9a9a" .. lvl .. "|r") or "") .. (st.opt and " · |cff9a9a9afacultative|r" or st.par and " · |cff9a9a9adans n'importe quel ordre|r" or ""),
            right = st.give or tostring(i), rightColor = st.give and x.state ~= "done" and acc or s.muted,
            onClick = from and from.map and function() ns.GoTo(from.map, from.x, from.y, name, true) end or nil,
            onRightClick = to and to.map and function() ns.GoTo(to.map, to.x, to.y, name .. " · " .. ns.Tr("à rendre"), true) end or nil,
            tip = st.item and "Objet à obtenir" or st.rep and "Réputation à atteindre" or "Quête n° " .. table.concat(st.q, " ou ") .. (st.alt and (" — " .. st.alt) or ""),
            tipLines = function()
              local t = a.set and tipOf(st) or { st.how and ns.Tr(st.how) or nil }
              if st.rep and x.state ~= "done" then
                local _, _, cur, max = ns._FactionProgress(st.rep[1])
                local at = ns:FactionStanding(st.rep[1])
                if at and ns.REP_LABELS[at] then
                  t[#t + 1] = ns.Tr("Ta réputation :") .. " " .. ns.Tr(ns.REP_LABELS[at]) .. (cur and max and string.format(" (%d / %d)", cur, max) or "")
                end
              end
              if aq and aq.lvl and aq.lvl > 0 then
                t[#t + 1] = aq.req and aq.req > 0 and string.format(ns.FrEn("Niveau %d · dès le niveau %d", "Level %d · from level %d"), aq.lvl, aq.req)
                  or string.format(ns.FrEn("Niveau %d", "Level %d"), aq.lvl)
              end
              if aq and aq.obj then t[#t + 1] = "|cffffd100" .. ns.Tr("Objectif :") .. "|r " .. aq.obj end
              if from and not st.item then t[#t + 1] = "|cffffd100" .. ns.Tr("Départ :") .. "|r " .. attPlaceText(from) end
              if to then t[#t + 1] = "|cffffd100" .. ns.Tr("À rendre :") .. "|r " .. attPlaceText(to) end
              local click = {}
              if from and from.map then click[#click + 1] = ns.Tr(st.item and "Clic : repère à l'entrée du donjon" or "Clic : repère au départ") end
              if to and to.map then click[#click + 1] = ns.Tr("clic droit : repère où la rendre") end
              if #click > 0 then t[#t + 1] = "|cff9a9a9a" .. table.concat(click, " · ") .. "|r" end
              return t
            end }
        end
      end
    end
  end
  block(groups.open, "Disponibles maintenant")
  block(groups.soon, "Ouvrent bientôt : prépare-toi")
  block({ { a = set05 } }, "Set de donjon")
  -- Un seul bouton pour tout déplier ou tout replier, selon ce qui est ouvert
  toolButton(1, anyOpen and "Tout replier" or "Tout déplier", 100, function()
    for _, a in ipairs(ns.ATTUNEMENTS) do hub.attOpen[a.key] = not anyOpen end
    hub.attOpen[set05.key] = not anyOpen
    ns:ShowHub("attune")
  end)
  hub.pageSub:SetText("Clique sur un accès pour ses étapes, puis sur une étape pour un repère. Clic droit : corriger ton statut.")
  table.sort(todo, function(a, b) if a._k ~= b._k then return a._k > b._k end return a._n < b._n end)
  ns._Hero({ icon = "Interface\\Icons\\INV_Misc_Key_03", over = ns.FrEn("Donjons et raids ouverts", "Open dungeons and raids"),
    title = string.format(ns.FrEn("%d accès sur %d", "%d accesses out of %d"), doneCount, shown), pct = shown > 0 and doneCount / shown * 100 or nil,
    line = ns.FrEn("Clés et harmonisations", "Keys and attunements"),
    stats = { { doneCount, ns.FrEn("terminés", "done"), doneCount > 0 and { 0.35, 1, 0.45 } or nil }, { started, ns.FrEn("en cours", "in progress") }, { math.max(0, shown - doneCount - started), ns.FrEn("à commencer", "to start") } },
    rows = todo, none = ns.FrEn("Tu as tous les accès des instances ouvertes.", "You have every access for the open instances.") })
  showRows(list, "Aucune harmonisation disponible pour l'instant.")
end

-- Fiche d'un personnage, en tuiles sous les cartes : à faire, raids, métiers et recharges, état, réputations, équipement
local CHAR_REP = { "Détesté", "Hostile", "Inamical", "Neutre", "Amical", "Honoré", "Révéré", "Exalté" }
local RAID_ST = { done = { "Fait", { 1, 0.35, 0.3 } }, started = { "Commencé", { 1, 0.82, 0.3 } }, lock = { "Accès à faire", { 1, 0.82, 0.3 } }, free = { "Libre", { 0.35, 1, 0.45 } }, unknown = { "?", { 0.62, 0.62, 0.62 } } }
local function profIcon(name)
  local f = ns.Fold(name)
  for _, l in ipairs(ns.RECIPE_LINES or {}) do if ns.Fold(l[2]) == f or ns.Fold(ns.RecipeLineLabel(l[1]) or "") == f then return l[3], l[1] end end
  return "Interface\\Icons\\INV_Misc_Book_08"
end
-- Aller faire la chose : pour toi, la page qui en parle ; pour un autre, préparer son équipement (le reste se fait avec lui)
local function taskGo(v, t)
  if v.me then
    if not t.page or not ns.PageOn(t.page) then return nil end
    return function() if t.att then hub.attOpen[t.att] = true end; ns:ShowHub(t.page) end
  end
  if t.kind == "gear" and v.class and ns.PageOn("upgrades") then return function() ns.PlanAs(v.key, "upgrades") end end
end
local function charDetailRows(list, v, tasks)
  local I = "Interface\\Icons\\"
  local n = 0
  local function tile(d) n = n + 1; d.key, d.cell, d.cellH, d.draw, d.noWish, d.quality = d.key or ("ct:" .. n), 3, 50, ns._DrawTile, d.noWish ~= false, d.quality or 1; list[#list + 1] = d end
  list[#list + 1] = { header = v.me and ns.FrEn("À faire maintenant", "To do now") or string.format(ns.FrEn("À faire avec %s", "To do with %s"), v.name), count = #tasks }
  for _, t in ipairs(tasks) do
    local go = taskGo(v, t)
    tile({ key = "task:" .. t.kind, title = t.title, sub = t.sub, icon = t.icon, tileRight = t.right, tileColor = t.color, onClick = go, tipLines = { t.sub, go and (v.me and "Clic : ouvrir la page" or "Clic : planifier pour lui") or nil } })
  end
  if #v.raids > 0 then
    list[#list + 1] = { header = ns.FrEn("Raids de la semaine", "Raids this week"), count = v.raidDone .. " / " .. #v.raids }
    for _, r in ipairs(v.raids) do
      local st, sv = RAID_ST[r.st], r.save
      tile({ key = "craid:" .. r.r.map, title = ns.RaidName(r.r), icon = I .. "INV_Misc_Head_Dragon_01", tileRight = ns.Tr(st[1]), tileColor = st[2],
        sub = sv and ((sv.k or 0) > 0 and ns.N(sv.d, "boss vaincu", "boss vaincus") .. " / " .. sv.k .. " · " or "") .. ns.FrEn("libre dans ", "free in ") .. ns.SpanText(sv.at - ns.ServerNow())
          or r.lock and ns.Tr(r.lock.a.name) or r.st == "unknown" and ns.FrEn("connecte-le une fois", "log in with them once") or ns.N(r.r.size, "joueur", "joueurs"),
        onClick = ns.PageOn("saves") and function() ns:ShowHub("saves") end or nil })
    end
  end
  local profs = v.rec and type(v.rec.profs) == "table" and v.rec.profs or v.more and type(v.more.profs) == "table" and v.more.profs or {}
  if #profs + #v.cds > 0 then
    list[#list + 1] = { header = ns.FrEn("Métiers et recharges", "Professions and cooldowns") }
    for _, p in ipairs(profs) do
      if type(p) == "table" and ns.isStr(p.n) then
        local rank, max = tonumber(p.r) or 0, tonumber(p.m) or 300
        local ic, line = profIcon(p.n)
        tile({ key = "cprof:" .. p.n, title = ns.Tr(p.n), icon = ic, sub = ns.isStr(p.s) and p.s ~= "" and p.s or rank >= 300 and ns.FrEn("au maximum", "at maximum") or string.format(ns.FrEn("encore %d points", "%d points to go"), math.max(0, 300 - rank)),
          tileRight = rank .. " / " .. math.max(max, rank), tileColor = rank >= 300 and { 0.35, 1, 0.45 } or nil, part = rank / 300,
          onClick = v.me and line and ns.PageOn("profs") and function() ns._CraftOpen(line) end or nil })
      end
    end
    for _, c in ipairs(v.cds) do
      tile({ key = "ccd:" .. c.key, title = c.name, icon = I .. "INV_Misc_PocketWatch_01", sub = c.ready and ns.FrEn("recharge finie", "cooldown over") or date(ns.FrEn("prêt le %d/%m à %H:%M", "ready on %m/%d at %H:%M"), c.e),
        tileRight = c.ready and ns.FrEn("Prêt", "Ready") or ns.CooldownShortWait(c.e), tileColor = c.ready and { 0.35, 1, 0.45 } or nil })
    end
  end
  -- Son état : lieu et repos, or et ventes, sacs
  local m = v.more
  list[#list + 1] = { header = v.me and ns.FrEn("Où tu en es", "Where you stand") or ns.FrEn("Où il en est", "Where they stand") }
  if m and m.zone then
    tile({ key = "cplace", title = m.zone, icon = I .. "INV_Misc_Map_01", sub = (m.sub and (m.sub .. " · ") or "") .. (m.resting and ns.Tr("à l'auberge ou en ville") or ns.Tr("en pleine nature")) })
  end
  if v.level < 60 and m and ns.isNum(m.xpMax) and m.xpMax > 0 then
    local rested = v.me and (m.rested or 0) or ns.RestedNow(m) or 0
    tile({ key = "cxp", title = string.format(ns.FrEn("Expérience : %d / %d", "Experience: %d / %d"), m.xp or 0, m.xpMax), icon = I .. "INV_Misc_PocketWatch_01", part = (m.xp or 0) / m.xpMax,
      sub = rested > 0 and string.format(ns.FrEn("repos : %d %% d'un niveau%s", "rested: %d %% of a level%s"), math.floor(rested / m.xpMax * 100 + 0.5), v.me and "" or ns.FrEn(" (estimé)", " (estimated)")) or ns.Tr("pas de repos") })
  end
  if v.money then
    local sale = v.sales and v.sales.coming > 0 and ("+ " .. ns.MoneyShort(v.sales.coming) .. ns.FrEn(" de ventes en route", " of sales on the way")) or v.inv and v.inv.ah and #v.inv.ah > 0 and ns.N(#v.inv.ah, ns.FrEn("vente en cours", "auction running"), ns.FrEn("ventes en cours", "auctions running")) or v.me and ns.FrEn("or sur toi", "gold on you") or ns.Tr("or sur lui")
    tile({ key = "cgold", title = ns.MoneyText(v.money), icon = I .. "INV_Misc_Coin_02", sub = sale, onClick = v.me and ns.PageOn("ah") and function() ns:ShowHub("ah") end or nil })
  end
  local inv = v.inv
  if inv and ns.isNum(inv.free) and ns.isNum(inv.size) and inv.size > 0 then
    tile({ key = "cbags", title = ns.N(inv.free, ns.FrEn("place libre dans les sacs", "free bag slot"), ns.FrEn("places libres dans les sacs", "free bag slots")), icon = I .. "INV_Misc_Bag_08", titleColor = inv.free < 5 and { 1, 0.5, 0.4 } or nil,
      sub = ns.isNum(inv.bankFree) and string.format(ns.FrEn("%d à la banque", "%d in the bank"), inv.bankFree) or string.format(ns.FrEn("sur %d", "out of %d"), inv.size), part = (inv.size - inv.free) / inv.size,
      onClick = ns.PageOn("bags") and function() ns:ShowHub("bags") end or nil })
  end
  -- Temps de jeu, et ce que valent ses sacs et sa banque (Persos.lua ; coupé : Réglages › Général › Tes personnages)
  if ns:ConfortOn("charDetail") and ns:ConfortOn("charWealth") then
    local w = inv and ns.CharWealth and ns.CharWealth(v.key)
    if w and w.total > 0 then
      local first = w.top[1]
      local function itemLine(x)
        local okN, nm = pcall(ns.ItemLinkOrName, ns, x.id)
        return (okN and ns.isStr(nm) and nm or ("#" .. x.id)) .. (x.count > 1 and (" ×" .. x.count) or "")
      end
      local tips = { ns.FrEn("Au prix habituel de l'hôtel des ventes quand il est connu, sinon au prix du marchand.", "At the usual auction house price when known, otherwise at the vendor price."),
        " ", ns.FrEn("Les plus chers :", "Most valuable:") }
      for _, x in ipairs(w.top) do tips[#tips + 1] = itemLine(x) .. "  ·  " .. ns.MoneyShort(x.value) .. (x.ah and "" or ns.FrEn(" (marchand)", " (vendor)")) end
      tile({ key = "cworth", title = ns.FrEn("Sacs et banque : ", "Bags and bank: ") .. ns.MoneyShort(w.total), icon = I .. "INV_Misc_Coin_01",
        sub = first and (ns.FrEn("le plus cher : ", "most valuable: ") .. itemLine(first)) or nil, tileRight = first and ns.MoneyShort(first.value) or nil,
        tipLines = tips, onClick = ns.PageOn("bags") and function() ns:ShowHub("bags") end or nil })
    end
    local total, lvl = ns.PlayedNow(m, v.me)
    if total then
      tile({ key = "cplayed", title = ns.FrEn("Temps de jeu : ", "Time played: ") .. ns.SpanText(total), icon = I .. "INV_Misc_PocketWatch_02",
        sub = lvl and v.level < 60 and (ns.FrEn("dont ", "including ") .. ns.SpanText(lvl) .. ns.FrEn(" à ce niveau", " at this level")) or
          (not v.me and ns.FrEn("à sa dernière connexion", "at their last login") or nil) })
    end
  end
  if not m then
    tile({ key = "cmore", title = ns.FrEn("Garder aussi le lieu et l'équipement", "Also keep location and gear"), icon = I .. "INV_Misc_Spyglass_02",
      sub = ns:ConfortOn("charDetail") and ns.Tr("Le détail arrive à sa prochaine connexion.") or ns.FrEn("Clique pour l'activer", "Click to turn it on"),
      onClick = not ns:ConfortOn("charDetail") and function() ns:SetConfort("charDetail", true); if ns.SaveCharDetail then pcall(ns.SaveCharDetail, ns) end; ns:ShowHub("chars") end or nil })
    return
  end
  local reps = {}
  for _, f in ipairs(ns.REP_CATALOG or {}) do
    local st = m.reps and m.reps[f.id]
    if st and st > 4 then reps[#reps + 1] = { id = f.id, name = (ns.FactionName and ns.FactionName(f.id)) or f.en, st = st } end
  end
  table.sort(reps, function(x, y) if x.st ~= y.st then return x.st > y.st end return x.name < y.name end)
  if #reps > 0 then
    list[#list + 1] = { header = ns.Tr("Réputations"), count = #reps }
    for _, r in ipairs(reps) do
      tile({ key = "crep:" .. r.id, title = r.name, icon = ns._FactionIcon and ns._FactionIcon(r.id) or I .. "INV_Misc_Note_02", sub = ns.Tr(CHAR_REP[r.st] or "?"), subColor = r.st >= 8 and { 0.35, 1, 0.45 } or r.st >= 7 and { 1, 0.82, 0.3 } or nil,
        onClick = v.me and ns.PageOn("reps") and function() ns:ShowHub("reps") end or nil })
    end
  end
  local slots = {}
  for sl in pairs(m.gear or {}) do slots[#slots + 1] = sl end
  table.sort(slots)
  if #slots > 0 then list[#list + 1] = { header = ns.FrEn("Équipement porté", "Gear worn"), count = #slots } end
  for _, sl in ipairs(slots) do
    local l = m.gear[sl]
    local id = ns.GetItemID and ns.GetItemID(l) or nil
    local name, _, known = itemName(id)
    local d = id and ns.DBItem(id)
    local q = d and d.q or C_Item and C_Item.GetItemQualityByID and select(2, pcall(C_Item.GetItemQualityByID, id)) or 1
    local col = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[ns.isNum(q) and q or 1]
    col = col and { col.r, col.g, col.b } or nil
    tile({ key = "cgear:" .. sl, link = l, id = id, title = name or tostring(l):match("%[(.-)%]") or "?", titleColor = col, edgeColor = col, icon = itemIcon(id), sub = ns.Tr(ns.SLOT_NAMES[sl] or (sl == 4 and "Chemise") or (sl == 19 and "Tabard") or ""),
      tileRight = d and (d.ilvl or 0) > 0 and tostring(d.ilvl) or nil, noWish = false })
  end
end
local CS = {}
ns._CharsView = CS -- (tests)
local function charMenu(key, c)
  local E = ns.HubEnv
  local foci = GetMouseFoci and GetMouseFoci()
  local anchor = (type(foci) == "table" and foci[1]) or hub.content
  local hidden = ns.CharHidden(key)
  local entries = { { header = ns.ShortName(key) } }
  if c.class then entries[#entries + 1] = { "bis", ns.FrEn("Préparer son équipement (BiS de sa classe)", "Plan their gear (class BiS)") } end
  if ns:PlanForKey() == key then entries[#entries + 1] = { "planme", ns.FrEn("Ne plus planifier pour lui (de nouveau pour toi)", "Stop planning for them (back to you)") }
  else entries[#entries + 1] = { "plan", ns.FrEn("Planifier comme ce personnage", "Plan as this character") } end
  entries[#entries + 1] = { "wish", ns.FrEn("Sa liste de souhaits", "Their wishlist") }
  if hidden then entries[#entries + 1] = { "show", ns.FrEn("Le remettre dans la liste", "Put back in the list") }
  else
    entries[#entries + 1] = { "login", ns.FrEn("Cacher jusqu'à sa prochaine connexion", "Hide until they log in again") }
    entries[#entries + 1] = { "perm", ns.FrEn("Cacher pour toujours", "Hide for good") }
  end
  entries[#entries + 1] = { "forget", ns.FrEn("Oublier ce personnage (supprimé)…", "Forget this character (deleted)…") }
  openChoiceMenu(anchor, entries, function(v)
    if v == "bis" then hub.topClass = c.class; hub.topSpec = nil; ns:ShowHub("upgrades")
    elseif v == "plan" then
      ns.PlanAs(key, "upgrades")
      ns.Notice(string.format(ns.FrEn("Tu prépares pour %s : améliorations de sa classe, sa liste de souhaits (clic droit) et l'hôtel des ventes pour lui.",
        "Planning for %s: their class upgrades, their wishlist (right-click) and the auction house for them."), ns.ShortName(key)))
    elseif v == "planme" then ns.PlanAs(nil, "chars")
    elseif v == "wish" then ns.PlanAs(key, "wish")
    elseif v == "show" then ns.HideChar(key, nil); ns:ShowHub("chars")
    elseif v == "login" or v == "perm" then ns.HideChar(key, v); ns:ShowHub("chars")
    elseif v == "forget" then
      ns.Ask({ text = string.format(ns.FrEn("Oublier %s ? Ses objets, son or et ses recharges ne seront plus comptés. Il revient s'il se connecte de nouveau.",
          "Forget %s? Their items, gold and cooldowns will no longer be counted. They come back if they log in again."), ns.ShortName(key)),
        accept = ns.FrEn("Oublier", "Forget"), cancel = ns.FrEn("Annuler", "Cancel"),
        onAccept = function() ns:ForgetChar(key); ns:ShowHub("chars") end })
    end
  end)
end
-- Or de tous tes personnages, lu à leur dernière connexion
local function allGold()
  local t = 0
  for key, r in pairs(ns.db.inv or {}) do if key ~= ns.charKey and type(r) == "table" and ns.isNum(r.money) then t = t + r.money end end
  return t + (GetMoney and ns.isNum(GetMoney()) and GetMoney() or 0)
end
PAGE_FUNCS.chars = function()
  hub.pageTitle:SetText("Mes personnages")
  hub.pageSub:SetText("Où en est chacun, et quoi faire ensuite. Clic droit : préparer, cacher ou oublier un personnage.")
  clearToolbar()
  local nHidden = 0
  for key in pairs(ns.db.chars or {}) do if ns.CharHidden(key) and key ~= ns.charKey then nHidden = nHidden + 1 end end
  if nHidden == 0 then CS.hidden = false end
  if nHidden > 0 then
    ns._ToolCheck(1, ns.FrEn("Persos cachés", "Hidden characters") .. " (" .. nHidden .. ")", CS.hidden, function() CS.hidden = not CS.hidden; resetScroll(); ns:ShowHub("chars") end)
      .tip = "Montre les personnages cachés, pour en remettre un dans la liste"
  end
  -- (toi : le détail de maintenant)
  if ns:ConfortOn("charDetail") and ns.SaveCharDetail then pcall(ns.SaveCharDetail, ns) end
  local okA, cds = pcall(ns.AllCooldowns, ns)
  local planned, views = ns:PlanForKey(), {}
  for key in pairs(ns.db.chars or {}) do
    local hid = key ~= ns.charKey and ns.CharHidden(key)
    if CS.hidden and hid or not CS.hidden and not hid then
      local v = ns:CharView(key, okA and type(cds) == "table" and cds or nil)
      -- (toi : le même chiffre que l'accueil et la page Équipement, pour l'objectif choisi)
      v.pct = v.c.pct
      if v.me then local okP, p = pcall(ns.Progress, ns); if okP and type(p) == "table" and ns.isNum(p.pct) then v.pct = p.pct end end
      v.hid, v.tasks = hid, ns:CharTasks(v)
      views[#views + 1] = v
    end
  end
  -- Toi d'abord, puis les plus hauts niveaux et les mieux équipés
  table.sort(views, function(a, b)
    if a.me ~= b.me then return a.me end
    if a.level ~= b.level then return a.level > b.level end
    if (a.c.ilvl or 0) ~= (b.c.ilvl or 0) then return (a.c.ilvl or 0) > (b.c.ilvl or 0) end
    return a.key < b.key
  end)
  local sel
  for _, v in ipairs(views) do if v.key == CS.open then sel = v end end
  sel = sel or views[1]
  local function open(key) return function() CS.open = key; ns:ShowHub("chars") end end
  local cards, rows, nReady, nRaid = {}, {}, 0, 0
  for _, v in ipairs(views) do
    local col = RAID_CLASS_COLORS and RAID_CLASS_COLORS[v.class]
    local c, m = v.c, v.more
    local resting = v.me and IsResting and IsResting() or not v.me and m and m.resting
    local profs = {}
    for _, p in ipairs(v.rec and type(v.rec.profs) == "table" and v.rec.profs or m and type(m.profs) == "table" and m.profs or {}) do
      if type(p) == "table" and ns.isStr(p.n) then profs[#profs + 1] = ns.Tr(p.n) .. " " .. (tonumber(p.r) or 0) end
    end
    local ready = 0
    for _, x in ipairs(v.cds) do if x.ready then ready = ready + 1 end end
    nReady, nRaid = nReady + ready, nRaid + v.raidTodo
    local tips = {}
    if #profs > 0 then tips[#tips + 1] = table.concat(profs, ", ") end
    if resting then tips[#tips + 1] = "|cff8ab4ff" .. ns.Tr("Zzz : en repos (auberge ou ville)") .. (v.me and "" or (" · " .. ns.Tr("à sa dernière connexion"))) .. "|r" end
    for _, t in ipairs(v.tasks) do if t.kind ~= "gear" then tips[#tips + 1] = t.title .. (t.sub and (" : " .. t.sub) or "") end end
    if planned == v.key then tips[#tips + 1] = "|cffffd100" .. ns.Tr("Tu prépares pour lui (clic droit pour arrêter)") .. "|r" end
    local xp = v.level < 60 and m and ns.isNum(m.xpMax) and m.xpMax > 0 and (m.xp or 0) / m.xpMax or nil
    local first
    if v.level >= 60 then
      local known = false
      for _, r in ipairs(v.raids) do if r.st ~= "unknown" then known = true end end
      first = { ns.FrEn("Raids de la semaine", "Raids this week"), known and string.format(ns.FrEn("%d fait sur %d", "%d done of %d"), v.raidDone, #v.raids) or ns.FrEn("pas encore lus", "not read yet"), v.raidTodo > 0 and { 1, 0.82, 0.3 } or nil }
    else first = { ns.FrEn("Expérience", "Experience"), xp and (math.floor(xp * 100) .. " %") or ns.FrEn("pas encore lue", "not read yet") } end
    local spec = ns.SpecOnly(c.spec)
    local where = v.me and ns.FrEn("En jeu", "Playing now") or ns.AgoText(v.seen)
    if m and m.zone then where = m.zone .. (v.me and "" or " · " .. where) end
    cards[#cards + 1] = { key = "char:" .. v.key, title = v.name, rawTitle = true, titleColor = col and { col.r, col.g, col.b } or nil, quality = 1, noWish = true, cell = 2, cellH = 166, draw = ns._DrawChar,
      icon = v.rec and ns.SpecIcon(v.rec, v.class) or classIcon(v.class), tipLines = #tips > 0 and tips or nil, _key = v.key, resting = resting and true or false, ready = ready,
      planned = planned == v.key,
      ch = { race = v.race, sex = v.sex, sub = string.format(ns.FrEn("Niveau %s · %s", "Level %s · %s"), v.level, ns.Tr(spec or "?")),
        foot = where .. (resting and " · Zzz" or "") .. (planned == v.key and " · " .. ns.Tr("(planifié)") or "") .. (v.hid and (" · " .. (v.hid == "perm" and ns.Tr("caché pour toujours") or ns.Tr("caché jusqu'à sa connexion"))) or ""),
        footColor = planned == v.key and { 1, 0.82, 0.3 } or resting and { 0.55, 0.72, 1 } or nil,
        big = string.format("iLvl %.0f", c.ilvl or 0), small = v.level >= 60 and ns.isNum(v.pct) and string.format(ns.FrEn("équipement %.0f %%", "gear %.0f%%"), v.pct) or "",
        facts = { first, { ns.FrEn("Métiers", "Professions"), #profs > 0 and table.concat(profs, " · ") or ns.FrEn("aucun", "none"), ready > 0 and { 0.35, 1, 0.45 } or nil },
          { ns.FrEn("Or", "Gold"), v.money and ns.MoneyShort(v.money) or "?" } },
        part = xp, task = v.tasks[1] },
      onClick = open(v.key), onRightClick = not v.me and function() charMenu(v.key, c) end or nil }
  end
  -- Ce qui attend en premier, un personnage après l'autre (jamais trois lignes pour le même tant qu'un autre attend)
  for i = 1, 3 do
    for _, v in ipairs(views) do
      local t = v.tasks[i]
      if t and t.kind ~= "gear" and #rows < 3 then
        rows[#rows + 1] = { icon = t.icon, title = t.title, sub = v.name .. (t.sub and (" · " .. t.sub) or ""), right = t.right, color = t.color, tip = "Clic : sa fiche", go = open(v.key) }
      end
    end
  end
  if not CS.hidden then
    ns._Hero({ icon = classIcon(select(2, UnitClass("player"))), over = ns.FrEn("Ta famille", "Your roster"), title = ns.N(#views, ns.FrEn("personnage", "character"), ns.FrEn("personnages", "characters")),
      line = #views > 1 and ns.FrEn("Clique sur un personnage pour voir sa fiche", "Click a character to see their sheet") or ns.FrEn("Connecte tes autres personnages une fois : ils arrivent ici", "Log in with your other characters once: they show up here"),
      stats = { { ns.MoneyShort(allGold()), ns.FrEn("en tout", "in total") }, { nRaid, ns.FrEn("raids à faire", "raids to do"), nRaid > 0 and { 1, 0.82, 0.3 } or nil, ns.FrEn("raid à faire", "raid to do") },
        { nReady, ns.FrEn("recharges prêtes", "cooldowns ready"), nReady > 0 and { 0.35, 1, 0.45 } or nil, ns.FrEn("recharge prête", "cooldown ready") } },
      head = ns.FrEn("Ce qui attend tes personnages", "What is waiting for your characters"), rows = rows, none = ns.FrEn("Rien n'attend : raids faits, recharges lancées, courrier vide.", "Nothing is waiting: raids done, cooldowns used, mailbox empty.") })
  end
  local list = cards
  if sel then
    hub.selKey = "char:" .. sel.key
    charDetailRows(list, sel, sel.tasks)
  end
  showRows(list)
end

---------------------------------------------------------------------------
-- Recherche : tous les objets du jeu, d'où ils viennent et ce qu'ils te rapportent
---------------------------------------------------------------------------
-- Filtres de la page (préparer la suite : un emplacement, jusqu'à quel niveau, d'où vient l'objet)
local LOOK = { slot = false, lvl = false, src = false, kind = false, stat = false, stat2 = false }
-- Caractéristiques que l'objet doit avoir (deux au plus, il doit avoir les deux), dans le bouton du type. Résistances
-- (ItemResistData.lua, hors du score) pour l'équipement de raid ; demandé le 20/12/2026 (« Oui » au filtre par
-- statistique et résistance, relecture avant suppression de l'ancien journal des donjons)
local LOOK_STAT = { { false, "Toutes" }, { "RESFIRE", "Résistance au feu" }, { "RESSHA", "Résistance à l'ombre" },
  { "RESFROST", "Résistance au givre" }, { "RESNAT", "Résistance à la nature" }, { "RESARC", "Résistance aux arcanes" },
  { "STR", "Force" }, { "AGI", "Agilité" }, { "STA", "Endurance" }, { "INT", "Intelligence" }, { "SPI", "Esprit" },
  { "AP", "Puissance d'attaque" }, { "RAP", "Puissance d'attaque à distance" }, { "CRIT", "Critique" }, { "HIT", "Toucher" },
  { "EXP", "Compétence d'arme" }, { "SP", "Puissance des sorts" }, { "HEAL", "Soins" }, { "MP5", "Mana toutes les 5 s" },
  { "DEF", "Défense" }, { "DODGE", "Esquive" }, { "PARRY", "Parade" }, { "BLOCK", "Blocage" }, { "BLOCKVAL", "Score de blocage" } }
local STAT_NAME = {}
for _, c in ipairs(LOOK_STAT) do if c[1] then STAT_NAME[c[1]] = c[2] end end
local resist = {}
-- Valeur d'une caractéristique sur un objet (résistances lues à part, une fois par objet)
local function statOf(d, k)
  if not k then return 0 end
  if k:find("^RES") then
    local r = resist[d.id]
    if r == nil then
      r = {}
      for key, v in tostring((ns.ITEM_RESIST or {})[d.id] or ""):gmatch("(%u+)=(%d+)") do r[key] = tonumber(v) end
      resist[d.id] = r
    end
    return r[k] or 0
  end
  return (d.stats and d.stats[k]) or 0
end
ns._LookStat = statOf -- (tests)
-- Type d'armure ou d'arme (sous-classes du jeu ; noms du jeu quand il les donne)
local LOOK_KIND = { { false, "Tous" }, { "4:1", "Tissu" }, { "4:2", "Cuir" }, { "4:3", "Mailles" }, { "4:4", "Plaques" }, { "4:6", "Bouclier" },
  { "2:15", "Dague" }, { "2:13", "Arme de pugilat" }, { "2:0", "Hache à une main" }, { "2:1", "Hache à deux mains" }, { "2:4", "Masse à une main" },
  { "2:5", "Masse à deux mains" }, { "2:7", "Épée à une main" }, { "2:8", "Épée à deux mains" }, { "2:6", "Arme d'hast" }, { "2:10", "Bâton" },
  { "2:2", "Arc" }, { "2:18", "Arbalète" }, { "2:3", "Arme à feu" }, { "2:16", "Arme de jet" }, { "2:19", "Baguette" } }
ns._LookFilters = LOOK -- (tests)
HX.FILTERS.lookup = { t = LOOK, def = { slot = false, lvl = false, src = false, kind = false, stat = false, stat2 = false }, hub = { lookMine = true } }
-- Trois façons de jouer en tête du menu (23/12/2026, « ça doit être pro et intuitif ») : seul, en achetant, ou sur place.
-- « À acheter » : chez un marchand, ou vu à l'hôtel des ventes lors de tes relevés. « Dans ma zone » : le butin, les quêtes
-- et les marchands de l'endroit où tu es (zone, donjon ou raid).
local srcZones
-- Les zones de la base qui portent le nom de l'endroit où tu es, et ce nom
local function hereZones()
  local set = {}
  local okI, zid = pcall(ns.HereInstance or function() end)
  if okI and ns.isNum(zid) then set[zid] = true return set, ns.InstanceName and ns.InstanceName(zid) or nil end
  local okZ, zone = pcall(GetRealZoneText or function() end)
  if not (okZ and ns.isStr(zone) and zone ~= "") then return set end
  if not srcZones then
    srcZones = {}
    for _, raw in pairs(ns.ITEMS_DB or {}) do
      local z = type(raw) == "string" and raw:match("|[dqv]:(%d+):[^|]*$")
      if z then srcZones[tonumber(z)] = true end
    end
  end
  for z in pairs(srcZones) do if ns.RawZoneName(z) == zone then set[z] = true end end
  return set, zone
end
local function srcOk(d, src, here)
  if not src then return true end
  local cat = categoryOf(d)
  if src == "solo" then return cat ~= "dungeon" and cat ~= "raid" end
  if src == "buy" then
    if cat == "vendor" then return true end
    local ok, p = pcall(ns.AHPrice or function() end, ns, d.id)
    return ok and ns.isNum(p) and p > 0 or false
  end
  if src == "zone" then
    local t, z = ns.ParseSource(d.src)
    z = tonumber(z)
    return (t == "d" or t == "q" or t == "v") and z ~= nil and here ~= nil and here[z] == true
  end
  return cat == src
end
ns._LookSrcOk, ns._LookHere = srcOk, hereZones -- (tests)
local LOOK_SRC = { { false, "Toutes" }, { "solo", "Sans donjon ni raid" }, { "buy", "À acheter" }, { "zone", "Dans ma zone" }, { "dungeon", "Donjon" }, { "raid", "Raid" }, { "quest", "Quête" }, { "craft", "Métier" },
  { "rep", "Réputation" }, { "vendor", "Marchand" }, { "pvp", "JcJ" }, { "world", "Monde" } }
PAGE_FUNCS.lookup = function()
  hub.pageTitle:SetText("Tous les objets")
  hub.pageSub:SetText("Où les obtenir et ce qu'ils te rapportent, le plus gros gain d'abord.")
  clearToolbar()
  hub.lookMine = hub.lookMine == nil and true or hub.lookMine
  ns._ToolCheck(1, "Pour ma classe", hub.lookMine, function() hub.lookMine = not hub.lookMine; resetScroll(); ns:ShowHub("lookup") end).tip = "Seulement ce que ta classe peut porter"
  local slots = { { false, ns.FrEn("Tous", "All") } }
  for _, g in ipairs(GROUP_ORDER) do slots[#slots + 1] = { g, GROUP_LABEL[g] or g } end
  ns._ToolChoice(2, "Emplacement", slots, LOOK.slot, function(v) LOOK.slot = v; resetScroll(); ns:ShowHub("lookup") end)
  local myLvl = UnitLevel("player") or 60
  local lvls = { { false, ns.FrEn("Ton niveau", "Your level") } }
  for _, n in ipairs({ 5, 10, 20 }) do if myLvl + n < 60 then lvls[#lvls + 1] = { myLvl + n, ns.FrEn("Jusqu'au niveau ", "Up to level ") .. (myLvl + n) } end end
  if myLvl < 60 then lvls[#lvls + 1] = { 60, ns.FrEn("Jusqu'au niveau 60", "Up to level 60") } end
  if #lvls > 1 then ns._ToolChoice(3, "Niveau", lvls, LOOK.lvl, function(v) LOOK.lvl = v; resetScroll(); ns:ShowHub("lookup") end) end
  ns._ToolChoice(#lvls > 1 and 4 or 3, "Source", LOOK_SRC, LOOK.src, function(v) LOOK.src = v; resetScroll(); ns:ShowHub("lookup") end).tip =
    "Sans donjon ni raid : pour jouer seul. À acheter : chez un marchand, ou vu à l'hôtel des ventes. Dans ma zone : le butin, les quêtes et les marchands de l'endroit où tu es."
  local at = #lvls > 1 and 5 or 4
  -- Type et caractéristiques dans un seul bouton (4 boutons au plus sur la ligne du titre) : à gauche le type, à droite
  -- deux caractéristiques au plus, que l'objet doit avoir toutes les deux (un clic sur une caractéristique allumée l'enlève)
  local entries, names = { { header = ns.Tr("Type") } }, {}
  for _, c in ipairs(LOOK_KIND) do
    entries[#entries + 1] = { "k:" .. (c[1] or ""), ns.Tr(c[2]), on = LOOK.kind == c[1] }
    if c[1] and LOOK.kind == c[1] then names[#names + 1] = ns.Tr(c[2]) end
  end
  entries[#entries + 1] = { column = true }
  entries[#entries + 1] = { header = ns.Tr("Avec (deux au plus)") }
  for _, c in ipairs(LOOK_STAT) do
    local on = c[1] and (LOOK.stat == c[1] or LOOK.stat2 == c[1]) or (not c[1] and not LOOK.stat)
    entries[#entries + 1] = { "s:" .. (c[1] or ""), ns.Tr(c[2]), on = on }
  end
  if LOOK.stat then names[#names + 1] = ns.Tr(STAT_NAME[LOOK.stat]) .. (LOOK.stat2 and (" + " .. ns.Tr(STAT_NAME[LOOK.stat2])) or "") end
  ns._ToolMenu(at, #names > 0 and table.concat(names, " · ") or ns.Tr("Type et caractéristiques"), entries, function(v)
    local kind, k = v:match("^(%a):(.*)$")
    k = k ~= "" and k or false
    if kind == "k" then LOOK.kind = k
    elseif not k then LOOK.stat, LOOK.stat2 = false, false
    elseif LOOK.stat == k then LOOK.stat, LOOK.stat2 = LOOK.stat2, false
    elseif LOOK.stat2 == k then LOOK.stat2 = false
    elseif not LOOK.stat then LOOK.stat = k
    else LOOK.stat2 = k end
    resetScroll(); ns:ShowHub("lookup")
  end)
  local maxLvl = LOOK.lvl or myLvl
  local here, hereName
  if LOOK.src == "zone" then here, hereName = hereZones() end
  -- « À acheter » et « Dans ma zone » se suffisent : tous les emplacements d'un coup, sans en choisir un
  local wide = LOOK.src == "zone" or LOOK.src == "buy"
  local function keep(d)
    if LOOK.stat and statOf(d, LOOK.stat) <= 0 then return false end
    if LOOK.stat2 and statOf(d, LOOK.stat2) <= 0 then return false end
    if LOOK.slot and LOC_GROUP[d.loc or ""] ~= LOOK.slot then return false end
    if not srcOk(d, LOOK.src, here) then return false end
    if LOOK.kind and ((d.cls or 4) .. ":" .. (d.sub or 0)) ~= LOOK.kind then return false end
    if ns.LevelToGet(d) > maxLvl then return false end
    return not hub.lookMine or ns:CanWear(d, maxLvl)
  end
  local q = ns.Fold(hub.query)
  if #q < 3 and not LOOK.slot and not LOOK.kind and not LOOK.stat and not wide then
    -- Rien de choisi : tes emplacements, avec ce que tu portes ; un clic montre ce qui existe pour lui
    if q == "" then
      local INV = { head = 1, neck = 2, shoulder = 3, back = 15, chest = 5, wrist = 9, hands = 10, waist = 6, legs = 7, feet = 8, finger = 11, trinket = 13, mh = 16, oh = 17, ranged = 18 }
      local TWIN = { finger = 12, trinket = 14 }
      local okB, best = pcall(bestBySlot)
      best = okB and best or {}
      local l = { { header = "Choisis un emplacement, ou tape un nom dans la recherche" } }
      for _, g in ipairs(GROUP_ORDER) do
        -- Le plus gros gain à aller chercher pour cet emplacement (anneaux et bijoux : la moins bonne de tes deux pièces)
        local up = best[INV[g]]
        local two = TWIN[g] and best[TWIN[g]]
        if two and (not up or (two.pct or 0) > (up.pct or 0)) then up = two end
        if not (up and up.d and (up.pct or 0) > 0) then up = nil end
        local ok, id = pcall(GetInventoryItemID, "player", INV[g])
        id = ok and ns.isNum(id) and id or nil
        l[#l + 1] = { key = "slot:" .. g, title = GROUP_LABEL[g] or g, quality = 1, noWish = true, icon = id and itemIcon(id) or ns._SlotArt(INV[g]),
          sub = id and ns.FrEn("Tu portes : ", "You wear: ") .. (itemName(id) or "?") or "Rien de porté", tip = "Clic : tout ce qui existe pour cet emplacement",
          right = up and string.format("+%.0f %%", up.pct) or nil, rightColor = up and { 0.35, 1, 0.45 } or nil, right2Item = up and up.d.id or nil,
          onClick = function() LOOK.slot = g; resetScroll(); ns:ShowHub("lookup") end }
      end
      showRows(l) return
    end
    showRows({}, "Tape au moins 3 lettres dans la recherche en haut (ex. « dague »), ou choisis un emplacement.") return end
  local GetInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo
  -- Nom français : seulement s'il est déjà en cache (sinon GetItemInfo interroge le serveur pour chacun des
  -- milliers d'objets de la base, à chaque lettre tapée)
  local isCached = C_Item and C_Item.IsItemDataCachedByID
  local ids = {}
  -- Un emplacement sans recherche : les objets déjà classés pour ta classe (index du classement), pas toute la base
  if #q < 3 and LOOK.stat and (LOOK.stat:find("^RES") or not hub.lookMine) then
    -- Une caractéristique sans recherche : tous les objets qui l'ont, pas seulement ceux classés pour ta classe (les
    -- résistances d'abord dans leur liste ; sinon la ligne brute dit si la caractéristique y est, sans tout lire)
    local pat = not LOOK.stat:find("^RES") and ("[|,]" .. LOOK.stat .. "=") or nil
    for id, raw in pairs(pat and (ns.ITEMS_DB or {}) or (ns.ITEM_RESIST or {})) do
      if not pat or raw:find(pat) then
        local d = ns.DBItem(id)
        if d and keep(d) then ids[#ids + 1] = { id = id, d = d } end
      end
    end
  elseif #q < 3 then
    for loc, list in pairs(ns:RankIndex().byLoc) do
      if not LOOK.slot or LOC_GROUP[loc] == LOOK.slot then
        for _, d in ipairs(list) do if keep(d) then ids[#ids + 1] = { id = d.id, d = d } end end
      end
    end
  end
  for id, en in pairs(#q >= 3 and ns.ITEMS_NAME or {}) do
    local hit = en:lower():find(q, 1, true) -- (noms de la base : anglais, sans accent, rien à replier)
    if not hit and GetInfo and (not isCached or isCached(id)) then
      local ok, fr = pcall(GetInfo, id)
      hit = ok and ns.isStr(fr) and ns.Fold(fr):find(q, 1, true)
    end
    -- (nom français de la base : trouve aussi l'objet que le jeu n'a pas encore chargé)
    if not hit and ns.LANG ~= "en" then
      local f = ns.ItemNameFrFolded(id)
      hit = f and f:find(q, 1, true)
    end
    if hit then
      local d = ns.DBItem(id)
      if d and keep(d) then ids[#ids + 1] = { id = id, d = d } end
    end
  end
  -- Tous les résultats sont classés avant d'en garder 120 (avant : les 120 premiers trouvés, dans le désordre)
  local list = {}
  for _, x in ipairs(ids) do
    local id, d = x.id, x.d
    local diff, pct = ns:UpgradeGain("wfo:" .. id)
    local slots = ns.LOC_SLOTS[d.loc]
    local where = WEAPON_LOC_NAMES[d.loc] or (slots and ns.SLOT_NAMES[slots[1]])
    -- Caractéristiques demandées : leur valeur en tête de ligne, et le classement se fait sur elles
    local has, sv = "", 0
    for _, k in ipairs({ LOOK.stat or nil, LOOK.stat2 or nil }) do
      local v = statOf(d, k)
      sv = sv + v
      has = has .. "|cff40ff40+" .. (v == math.floor(v) and v or string.format("%.1f", v)) .. " " .. ns.Tr(STAT_NAME[k] or k):lower() .. "|r · "
    end
    -- « À acheter » : le prix vu à l'hôtel des ventes, à la suite de la source
    local ahText = ""
    if LOOK.src == "buy" then
      local okP, p = pcall(ns.AHPrice or function() end, ns, id)
      if okP and ns.isNum(p) and p > 0 then ahText = " · |cffffd100" .. ns.FrEn("hôtel des ventes : ", "auction house: ") .. ns.MoneyShort(p) .. "|r" end
    end
    list[#list + 1] = { id = id, _s = sv,
      sub = has .. (where and (where .. " · ") or "") .. "niv. " .. ns.LevelToGet(d) .. " · " .. ns:SourceText(d) .. ahText .. (ns:IsOpen(d) and "" or " · |cffff8000bientôt|r"),
      right = diff and string.format("%+.1f", diff) or "", rightColor = diff and (diff > 0 and { 0.12, 1, 0.2 } or { 1, 0.35, 0.35 }) or nil,
      right2 = pct and string.format("%+.0f %%", pct) or (ns:CanWear(d) and "" or "pas pour toi"), pct = pct, _g = diff or -1e9 }
  end
  table.sort(list, function(a, b)
    if a._s ~= b._s then return a._s > b._s end -- (caractéristique demandée : la plus forte d'abord)
    if a._g ~= b._g then return a._g > b._g end
    return a.id < b.id
  end)
  local nAll, up, best, open = #list, 0, 0, 0
  for i, x in ipairs(list) do
    if (x.pct or 0) > 0.05 then up = up + 1; best = math.max(best, x.pct) end
    if ns:IsOpen(ns.DBItem(x.id)) then open = open + 1 end
  end
  for i = #list, 121, -1 do list[i] = nil end
  if nAll > 0 then
    ns._Hero({ icon = "Interface\\Icons\\INV_Misc_Spyglass_03", over = (LOOK.src == "zone" and not LOOK.slot and #q < 3 and ns.isStr(hereName) and hereName) or LOOK.slot and ns.Tr(GROUP_LABEL[LOOK.slot] or LOOK.slot) or #q >= 3 and "« " .. hub.query .. " »" or ns.FrEn("Ta recherche", "Your search"),
      title = ns.N(nAll, ns.FrEn("objet trouvé", "item found"), ns.FrEn("objets trouvés", "items found")),
      line = nAll > 120 and ns.FrEn("les 120 meilleurs pour toi sont affichés", "the 120 best for you are shown") or ns.FrEn("Clique sur un objet pour son détail", "Click an item for details"),
      stats = { { up, ns.FrEn("t'améliorent", "upgrades"), up > 0 and { 0.35, 1, 0.45 } or nil }, { best > 0 and string.format("+%.0f %%", best) or "—", ns.FrEn("le meilleur gain", "biggest upgrade") }, { open, ns.FrEn("à obtenir dès maintenant", "available now") } },
      rows = ns._HeroRows(list, function() return true end) })
  end
  local none = "Aucun objet ne correspond à « " .. (hub.query or "") .. " »."
  if #q < 3 and LOOK.src == "zone" then none = ns.FrEn("Rien à obtenir ici pour toi avec ces choix.", "Nothing to get here for you with these choices.")
  elseif #q < 3 and LOOK.src == "buy" then none = ns.FrEn("Rien à acheter pour toi avec ces choix. L'hôtel des ventes ne compte qu'après un relevé de ses prix.", "Nothing to buy for you with these choices. The auction house only counts after its prices have been read.") end
  showRows(list, none)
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
    -- Patron, plans, formule… : clic, la recette qu'il apprend
    local sp = ns.RecipeSpellOfScroll(d.id)
    if sp and ns:RecipeBySpell(sp) then e.onClick, e.tipLines = function() ns:_ShowRecipe(sp) end, { "Clic : voir la recette" } end
    if x.wear and x.gain > 0.05 then
      e.right, e.rightColor, e.right2, e.pct = string.format("+%.1f", x.gain), { 0.12, 1, 0.2 }, string.format("+%.0f %%", x.pct), x.pct
    end
    list[#list + 1] = e
  end
end


---------------------------------------------------------------------------
-- Donjons et raids, façon journal : cartes illustrées, puis boss à gauche et butin en grille à droite.
-- Illustrations : écrans de chargement du client (identifiants de fichiers du jeu), sinon un fond uni.
-- Donjons propres à Forever : leurs propres écrans de chargement (tables Map et LoadingScreens du client, 11/12/2026).
-- Nouveaux raids : leur écran n'est pas encore lisible dans ces tables ; l'illustration du journal des donjons du jeu
-- (EJ_GetInstanceInfo, 5e valeur), sinon, en attendant, l'écran d'un donjon du même genre.
---------------------------------------------------------------------------
local INST_ART = {
  [2437] = 131862, [718] = 131882, [1581] = 131833, [209] = 131869, [719] = 131823, [717] = 131870, [721] = 131841,
  [491] = 131865, [796] = 131852, [722] = 131864, [1337] = 131876, [1176] = 131885, [2100] = 131850, [1477] = 131872,
  [1584] = 131824, [1583] = 131825, [2557] = 131835, [2017] = 131871, [2057] = 131868, [2717] = 131851, [2677] = 131827,
  [1977] = 131886, [3429] = 131818, [3428] = 131819, [3456] = 131854,
  [2159] = "Interface\\EncounterJournal\\UI-EJ-DungeonButton-Onyxia",
  [16732] = 7963777, [16544] = 7963775, [16611] = 7963782, [16919] = 7963781, [16550] = 7963741, [16554] = 7963784,
  [16620] = 7963734, [16667] = 7963783, [16842] = 7963780,
}
local STAND_IN = { [16871] = 7963784, [16597] = 131850 } -- (tanière des furbolgs, jardins de Maraudon)
-- Partie utile de chaque image (coordonnées de texture) et son format (largeur / hauteur, en pixels).
-- Écrans de chargement classiques : 4:3, sans 2 % de bord de chaque côté.
local ART_LOAD43 = { 0.02, 0.98, 0, 1, 1.28 }
-- (28/12/2026, capture : le titre du jeu au milieu du fond de page) le même écran sans son titre (en haut) ni sa barre de
-- chargement (en bas) : la bande du milieu, pour les fonds de page
local ART_LOAD43_BODY = { 0.02, 0.98, 0.36, 0.84, 2.667 }
local ART_LORE = { 0, 0.7617, 0, 0.65625, 1.16 } -- illustration du journal (390 × 336, comme le journal du jeu la montre)
local ART_FOREVER = { 0, 1, 0.161, 0.841, 2.61 } -- écrans propres à Forever : 2992 × 1684, bandes vides en haut et en bas
local ART_REGION = {
  [2159] = { 0, 0.68, 0, 0.73, 1.86 },           -- bouton du journal des donjons (174 × 93)
}
for _, z in ipairs({ 16732, 16544, 16611, 16919, 16550, 16554, 16620, 16667, 16842, 16871 }) do ART_REGION[z] = ART_FOREVER end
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
-- Recadre une image du jeu au format d'un cadre, sans la déformer (un peu au-dessus du centre : le décor plutôt que le
-- sol). g = { gauche, droite, haut, bas, largeur / hauteur } de la partie utile ; sans g : un écran de chargement classique.
local function fitArt(tex, art, g, w, h)
  tex:SetTexture(art)
  pcall(tex.SetVertexColor, tex, 1, 1, 1, 1)
  g = g or ART_LOAD43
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
end
ns._FitArt = fitArt -- (cartes de l'accueil)
local function setInstArt(tex, zid, w, h, noTitle)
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
  fitArt(tex, art, g or ART_REGION[key] or (noTitle and ART_LOAD43_BODY) or ART_LOAD43, w, h)
  return true
end
ns._SetInstArt = setInstArt -- (cartes de l'accueil)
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
local portraitFailed = {} -- PNJ sans apparence obtenue : pas redemandés avant la prochaine connexion (jamais sauvegardé)
local dungeonRedraw = false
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
  if not pcall(portraitModel.SetCreature, portraitModel, npc) then
    portraitFailed[npc] = true; portraitBusy = false; portraitModel:Hide()
    return
  end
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
        -- Fenêtre du donjon : un seul redessin pour tous les portraits trouvés en 0,3 s (comme la page ci-dessous)
        if not dungeonRedraw and WFODungeonFrame and WFODungeonFrame:IsShown() then
          dungeonRedraw = true
          C_Timer.After(0.3, function()
            dungeonRedraw = false
            if ns.RefreshDungeonWindow and WFODungeonFrame:IsShown() then pcall(ns.RefreshDungeonWindow, ns) end
          end)
        end
        if hub and hub.page == "instances" and hub:IsShown() and not hub._portraitRedraw then
          hub._portraitRedraw = true
          C_Timer.After(0.3, function()
            hub._portraitRedraw = false
            local v = hub.instView
            if hub.page == "instances" and hub:IsShown() and v and v:IsShown() and v.redraw then v.redraw() end
          end)
        end
      elseif b.t > 2.5 then
        -- Réponse trop longue (latence, chargement) : nouvel essai à la prochaine connexion
        portraitFailed[b.npc] = true
        portraitBusy = false
        portraitModel:Hide()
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
  -- (0 : échec enregistré par une ancienne version, réessayé aussi)
  if npc and not (ns.isNum(id) and id > 0) and not portraitFailed[npc] then
    local queued = false
    for _, x in ipairs(portraitQueue) do if x == npc then queued = true end end
    if not queued and not (portraitBusy and portraitBusy.npc == npc) then portraitQueue[#portraitQueue + 1] = npc end
    resolveNextPortrait()
  end
  return false
end

ns.SetBossPortrait = setBossPortrait

-- Le boss en 3D (28/12/2026, « des visuels 3D des boss ») : le modèle du jeu, par l'apparence déjà trouvée pour son
-- portrait, sinon par son numéro de PNJ. Tant que le jeu ne l'a pas chargé, son portrait rond tient la place. Avec
-- « mouse » : glisser pour le tourner, molette pour l'approcher. Un interrupteur (ns.db.boss3d) le coupe partout.
function ns.Boss3DOn() return not (ns.db and ns.db.boss3d == false) end
function ns.BossStage(parent, mouse)
  local st = CreateFrame("Frame", nil, parent)
  st.npc, st.ready, st.model, st.dist, st.turn, st.dragX, st.drag0 = false, false, false, 0.9, 0.4, 0, 0
  st.ring = st:CreateTexture(nil, "ARTWORK", nil, 1); st.ring:SetSize(84, 84); st.ring:SetPoint("CENTER"); st.ring:SetTexture(MEDIA .. "circle")
  st.pic = st:CreateTexture(nil, "ARTWORK", nil, 2); st.pic:SetSize(76, 76); st.pic:SetPoint("CENTER")
  pcall(st.pic.SetMask, st.pic, "Interface\\CharacterFrame\\TempPortraitAlphaMask")
  local function stop(m) m:SetScript("OnUpdate", nil) end
  local function make()
    local ok, m = pcall(CreateFrame, "PlayerModel", nil, st)
    if not (ok and type(m) == "table") then return false end
    m:SetAllPoints(st); ns.Fade3D(m)
    m:SetScript("OnModelLoaded", function(self)
      pcall(self.SetCamDistanceScale, self, st.dist); pcall(self.SetFacing, self, st.turn)
      st.ready = true; st.pic:Hide(); st.ring:Hide()
      -- (l'apparence que le jeu vient de donner sert aussi aux portraits)
      local okD, id = pcall(self.GetDisplayInfo, self)
      if okD and ns.isNum(id) and id > 0 and st.npc then displayCache()[st.npc] = id end
    end)
    if mouse then
      m:EnableMouse(true); m:EnableMouseWheel(true)
      m:SetScript("OnMouseDown", function(self, button)
        if button ~= "LeftButton" or not GetCursorPosition then return end
        st.dragX, st.drag0 = GetCursorPosition(), st.turn
        self:SetScript("OnUpdate", function(mm)
          local x = GetCursorPosition()
          if ns.isNum(x) then st.turn = st.drag0 + (x - st.dragX) / 80; pcall(mm.SetFacing, mm, st.turn) end
        end)
      end)
      m:SetScript("OnMouseUp", stop); m:SetScript("OnHide", stop)
      m:SetScript("OnMouseWheel", function(self, delta)
        st.dist = math.max(0.5, math.min(2.2, st.dist * (delta > 0 and 0.88 or 1.14)))
        pcall(self.SetCamDistanceScale, self, st.dist)
      end)
    else pcall(m.EnableMouse, m, false) end
    return m
  end
  -- Montre ce boss ; false (et la scène cachée) si la 3D est coupée ou si le jeu refuse le modèle
  function st:SetBoss(npc, fallback)
    npc = tonumber(npc)
    if not (npc and npc > 0 and ns.Boss3DOn()) then self.npc = false; self:Hide(); return false end
    if not self.model then self.model = make() end
    if not self.model then self.npc = false; self:Hide(); return false end
    if self.npc ~= npc then
      local m = self.model
      self.npc, self.ready, self.dist, self.turn = npc, false, 0.9, 0.4
      pcall(self.ring.SetVertexColor, self.ring, rgb(accent()))
      self.pic:Show(); self.ring:Show()
      pcall(m.ClearModel, m)
      local id = displayCache()[npc]
      local ok
      if ns.isNum(id) and id > 0 then ok = pcall(m.SetDisplayInfo, m, id) else ok = pcall(m.SetCreature, m, npc) end
      if not ok then self.npc = false; self:Hide(); return false end
    end
    if not self.ready then setBossPortrait(self.pic, npc, fallback) end
    self:Show()
    return true
  end
  return st
end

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
  h:SetTextColor(rgb(skin().muted)); h:Show()
end
-- Tout ce que les vues de la fiche se partagent, caché avant de dessiner l'une d'elles
local function clearInst(v)
  v.maxOff, v.redraw = {}, false
  for _, h in pairs(HINTS[v] or {}) do h:Hide() end
  for _, k in ipairs({ "cards", "bossRows", "loot", "questRows", "bandHeads", "lines", "chainRows" }) do for _, x in ipairs(v[k] or {}) do x:Hide() end end
  if rawget(v, "hero") then v.hero:Hide() end
  if v.pick then v.pick:Hide() end
  if v.carte then v.carte:Hide() end
  local mini = rawget(v, "miniMap")
  if mini then mini:Hide(); mini.title:Hide(); mini.open:Hide() end
  -- (28/12/2026, capture : le boss en 3D restait sur l'onglet Quêtes, qui se sert du même bandeau) le bandeau repart à neuf
  local st, t3, bn = rawget(v, "stage"), rawget(v, "toggle3d"), rawget(v, "banner")
  if st then st:Hide() end
  if t3 then t3:Hide() end
  for _, t in pairs(rawget(v, "backdrop") or {}) do t:Hide() end -- (fond et panneaux de la page d'un boss)
  if bn then
    bn.art:Show(); bn.shade:Show()
    bn.ring:Show(); bn.portrait:Show()
    bn.name:ClearAllPoints(); bn.name:SetPoint("TOPLEFT", bn.ring, "TOPRIGHT", 12, -10)
    pcall(ns.Theme.font, bn.name, "bold", 18)
    bn.sub:SetWidth(0); pcall(bn.sub.SetWordWrap, bn.sub, false)
    local d = rawget(bn, "desc"); if d then d:Hide() end
  end
  for _, k in ipairs({ "qinfo", "empty", "bossHead", "go", "journal", "rewardHead", "target", "bossDesc", "markPick", "objective", "nextHead", "prepReset" }) do if v[k] then v[k]:Hide() end end
  for _, a in ipairs(rawget(v, "abilIcons") or {}) do a:Hide() end -- (sorts du boss)
end

-- Case ou ligne arrivée sous la souris après un cran de molette : son survol et son infobulle remplacent les anciens
local function hoverInst(v)
  for _, k in ipairs({ "loot", "bossRows", "questRows", "cards", "lines" }) do
    for _, c in ipairs(v[k] or {}) do
      if c:IsShown() and c.IsMouseOver and c:IsMouseOver() then
        local f = c:GetScript("OnEnter")
        if f then f(c) end
        return
      end
    end
  end
end

local function buildInstView(f)
  local v = CreateFrame("Frame", nil, f.body)
  v:SetPoint("TOPLEFT", f.body, "TOPLEFT", 0, LIST_TOP)
  v:SetPoint("BOTTOMRIGHT", f.body, "BOTTOMRIGHT", 0, 0)
  v:EnableMouseWheel(true)
  v.cards, v.bossRows, v.loot, v.lines = {}, {}, {}, {}
  -- maxOff : jusqu'où chaque colonne défile ; redraw : redessine la vue affichée avec ce qui est déjà calculé
  -- (un cran de molette ne refait ni le titre, ni les boutons, ni les calculs de la page)
  v.maxOff, v.redraw = {}, false
  v.pick = false -- (« Par où commencer », à droite de la grande affiche)
  v.carte = false -- (le plan du donjon, DonjonCarte.lua)
  v:SetScript("OnMouseWheel", function(self, delta)
    local key = "instOff"
    if hub.instSel then
      local x = GetCursorPosition and GetCursorPosition() or 0
      local sc = self:GetEffectiveScale() or 1
      local other
      if (x / sc - (self:GetLeft() or 0)) < self.leftW then key, other = "bossOff", "lootOff" else key, other = "lootOff", "bossOff" end
      -- Colonne entière à l'écran : la molette sert à l'autre
      if (self.maxOff[key] or 0) == 0 then key = other end
    end
    local old = hub[key] or 0
    local new = math.max(0, math.min(self.maxOff[key] or 0, old - delta))
    if new == old then return end
    hub[key] = new
    if self.redraw then self.redraw() else ns:ShowHub("instances") end
    hoverInst(self)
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
  v.questRows, v.go, v.journal, v.rewardHead, v.leftW, v.bandHeads, v.target = {}, false, false, false, 262, {}, false -- (HubPreparation.lua ; leftW : colonne de gauche)
  -- Description du boss, choix du signe, objectif à rejoindre, étapes de la suite, récompenses plus loin, « Tout remettre »
  v.bossDesc, v.markPick, v.objective, v.chainRows, v.nextHead, v.prepReset = false, false, false, {}, false, false
  v.qinfo = text(v, "GameFontHighlight", 13); v.qinfo:SetJustifyV("TOP"); v.qinfo:SetJustifyH("LEFT"); pcall(v.qinfo.SetSpacing, v.qinfo, 6)
  v.empty = text(v, "GameFontHighlight", 13); v.empty:SetPoint("TOPLEFT", 274, -110)
  v:Hide()
  return v
end

-- Territoire de l'entrée (Instances.lua) : son nom dans sa couleur, comme les blasons des camps
local TERRITORY_HEX = { Alliance = "4d9eff", Horde = "ff4838" }
local function territoryText(zid)
  local t = ns.InstanceTerritory and ns.InstanceTerritory(zid)
  if not t then return nil end
  return "|cff" .. TERRITORY_HEX[t] .. ns.Tr(t == "Horde" and "Terre de la Horde" or "Terre de l'Alliance") .. "|r", t
end
ns._InstTerritoryText = territoryText
-- Une carte ou une ligne de la liste : infobulle, clics (les deux vues se partagent les mêmes)
local function instEnter(self)
  edge(self, accent(), 1)
  local x = rawget(self, "inst") or self.info -- (« inst » : la grande affiche)
  if not x then return end
  GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
  ns.TrAdd(GameTooltip, x.name, 1, 0.86, 0.45)
  ns.TrAdd(GameTooltip, string.format("%s · niveau %s · %d joueurs", x.raid and "Raid" or "Donjon", x.min == x.max and tostring(x.min) or (x.min .. "-" .. x.max), x.size), 0.85, 0.88, 0.92)
  if ns.IsForeverNew and ns.IsForeverNew(x.zid) then ns.TrAdd(GameTooltip, "Nouveau dans Forever", 0.4, 0.95, 0.5) end
  local terr = territoryText(x.zid)
  if terr then GameTooltip:AddLine(terr .. ns.Tr(" : l'autre camp y entre aussi, en terre ennemie."), 0.85, 0.88, 0.92, true) end
  ns.TrAdd(GameTooltip, string.format("%d objets · %d améliorations pour toi", x.count, x.ups), 0.85, 0.88, 0.92)
  local qn, qd = ns:InstanceQuestCount(x.zid)
  if qn > 0 then ns.TrAdd(GameTooltip, string.format("%d quêtes pour ton camp · %d rendues", qn, qd), 0.85, 0.88, 0.92) end
  if not x.open then ns.TrAdd(GameTooltip, "Ouverture : " .. ns.OpenDateText(x.date), 1, 0.6, 0.25) end
  -- Tes passages (historique des courses) : combien, en combien de temps
  local rn, avg, rec = 0, nil, nil
  if ns.RunStats then rn, avg, rec = ns.RunStats(x.zid) end
  if rn > 0 then ns.TrAdd(GameTooltip, "Tes passages : " .. rn .. " · moyenne " .. ns.RunClock(avg) .. (rec and (" · record " .. ns.RunClock(rec)) or ""), 0.85, 0.88, 0.92) end
  ns._InstKeyTip(GameTooltip, x.zid)
  local map = ns.InstanceEntrance(x.zid)
  local zone = map and ns._MapName(map)
  if zone then ns.TrAdd(GameTooltip, ns.FrEn("Entrée : ", "Entrance: ") .. zone, 0.85, 0.88, 0.92) end
  ns.TrAdd(GameTooltip, "Clic : boss, butin et quêtes", 0.6, 0.6, 0.6)
  ns.TrAdd(GameTooltip, map and "Clic droit : l'entrée sur la carte, masquer ce donjon…" or "Clic droit : masquer ce donjon…", 0.6, 0.6, 0.6)
  GameTooltip:Show()
end
local function instLeave(self) edge(self, skin().border, 1); GameTooltip:Hide() end
local function bandState(k)
  if not ns.db then return {} end
  if type(ns.db[k]) ~= "table" then ns.db[k] = {} end
  return ns.db[k]
end
-- Clic droit sur un donjon de la liste : son entrée sur la carte, le masquer, ou (tri « Mon ordre ») le déplacer
local function instMove(zid, step)
  local order = hub.instOrder or {}
  local pos = ns.db.instPos or {}
  ns.db.instPos = pos
  local at
  for i, z in ipairs(order) do pos[z] = i; if z == zid then at = i end end
  local other = at and order[at + step]
  if other then pos[zid], pos[other] = pos[other], pos[zid] end
end
local function instClick(self, button)
  if not self.zid then return end
  if button == "RightButton" then
    local zid = self.zid
    local entries = { { "map", ns.Tr("L'entrée sur la carte") }, { "hide", ns.Tr("Masquer ce donjon") } }
    if hub.instSort == "perso" then
      entries[#entries + 1] = { "up", ns.Tr("Avancer d'une place") }
      entries[#entries + 1] = { "down", ns.Tr("Reculer d'une place") }
    end
    ns._OpenChoiceMenu(self, entries, function(v)
      if v == "map" then
        local map, x, y = ns.InstanceEntrance(zid)
        if map then ns.GoTo(map, x, y, ns.InstanceName(zid), true) end
      elseif v == "hide" then bandState("instHiddenZ")[zid] = true; ns:ShowHub("instances")
      else instMove(zid, v == "up" and -1 or 1); ns:ShowHub("instances") end
    end)
    return
  end
  hub.instSel = self.zid; hub.instTab = "boss"; hub.instBoss = (rawget(self, "inst") or self.info or {}).bossHit or false; hub.instQuest = false; hub.bossOff, hub.lootOff = 0, 0
  resetScroll(); ns:ShowHub("instances")
end

local function instCard(v, i)
  local c = v.cards[i]
  if c then return c end
  c = CreateFrame("Button", nil, v)
  -- Façon journal des donjons : l'illustration sur toute la carte, le nom en grand sur un bandeau sombre,
  -- les quêtes de ton camp à droite (coche verte : toutes rendues) au-dessus de ce que tu y gagnes, le niveau en bas à gauche
  c.art = c:CreateTexture(nil, "BACKGROUND"); c.art:SetAllPoints()
  c.shade = shade(c, "ARTWORK", 0, 0.6); c.shade:SetPoint("BOTTOMLEFT"); c.shade:SetPoint("BOTTOMRIGHT"); c.shade:SetHeight(58)
  c.band = shade(c, "ARTWORK", 0.85, 0.2); c.band:SetPoint("TOPLEFT"); c.band:SetPoint("TOPRIGHT"); c.band:SetHeight(48)
  c.name = text(c, "GameFontNormalLarge", 18, "bold"); c.name:SetPoint("TOPLEFT", 14, -12); c.name:SetPoint("RIGHT", c, "RIGHT", -12, 0)
  c.name:SetJustifyH("LEFT"); pcall(c.name.SetWordWrap, c.name, false)
  -- Instance ajoutée par Forever : « Nouveau », sous son nom
  c.new = text(c, "GameFontHighlightSmall", 11, "bold"); c.new:SetPoint("TOPLEFT", c.name, "BOTTOMLEFT", 0, -3); c.new:SetTextColor(0.4, 0.95, 0.5)
  c.tag = text(c, "GameFontHighlight", 13, "medium"); c.tag:SetPoint("BOTTOMRIGHT", -14, 30); c.tag:SetJustifyH("RIGHT")
  c.crest = c:CreateTexture(nil, "OVERLAY", nil, 2); c.crest:SetSize(20, 20); c.crest:SetPoint("RIGHT", c.tag, "LEFT", -4, 0)
  c.tick = c:CreateTexture(nil, "OVERLAY", nil, 3); c.tick:SetSize(18, 18); c.tick:SetTexture(INST_ICON.questDone)
  c.lvl = text(c, "GameFontHighlight", 13, "medium"); c.lvl:SetPoint("BOTTOMLEFT", 14, 10)
  c.ups = text(c, "GameFontHighlightSmall", 12, "medium"); c.ups:SetPoint("BOTTOMRIGHT", -14, 10); c.ups:SetJustifyH("RIGHT")
  c.line = c:CreateTexture(nil, "OVERLAY", nil, 4); c.line:SetPoint("BOTTOMLEFT", 1, 1); c.line:SetPoint("BOTTOMRIGHT", -1, 1); c.line:SetHeight(2)
  -- Clé de l'instance (Instances.lua, ns:DungeonKeys) : son icône en haut à droite, grisée tant que tu ne l'as pas
  c.key = c:CreateTexture(nil, "OVERLAY", nil, 5); c.key:SetSize(22, 22); c.key:SetPoint("TOPRIGHT", -12, -13)
  pcall(c.key.SetTexCoord, c.key, 0.08, 0.92, 0.08, 0.92)
  c:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  for _, t in ipairs({ c.name, c.tag, c.lvl, c.ups, c.new }) do pcall(t.SetShadowOffset, t, 1, -1); pcall(t.SetShadowColor, t, 0, 0, 0, 1) end
  c:SetScript("OnEnter", instEnter)
  c:SetScript("OnLeave", instLeave)
  c:SetScript("OnClick", instClick)
  v.cards[i] = c
  return c
end

-- Grande affiche : le meilleur choix pour toi, sur deux colonnes et deux rangées ; pourquoi lui, et ses quatre plus
-- belles pièces pour ta spé (survol : l'objet)
local function heroCard(v)
  local c = rawget(v, "hero")
  if c then return c end
  c = CreateFrame("Button", nil, v); v.hero = c
  c.art = c:CreateTexture(nil, "BACKGROUND"); c.art:SetAllPoints()
  c.shade = shade(c, "ARTWORK", 0, 0.92); c.shade:SetPoint("BOTTOMLEFT"); c.shade:SetPoint("BOTTOMRIGHT"); c.shade:SetHeight(210)
  c.why = text(c, "GameFontNormal", 13, "bold"); c.why:SetPoint("BOTTOMLEFT", 20, 134)
  c.name = text(c, "GameFontNormalLarge", 28, "bold"); c.name:SetPoint("TOPLEFT", c.why, "BOTTOMLEFT", 0, -4); c.name:SetTextColor(1, 1, 1); c.name:SetWordWrap(false); c.name:SetJustifyH("LEFT")
  c.info = text(c, "GameFontHighlight", 13, "medium"); c.info:SetPoint("TOPLEFT", c.name, "BOTTOMLEFT", 0, -5); c.info:SetWordWrap(false); c.info:SetJustifyH("LEFT")
  for _, t in ipairs({ c.why, c.name, c.info }) do pcall(t.SetShadowOffset, t, 1, -1); pcall(t.SetShadowColor, t, 0, 0, 0, 1) end
  c.line = c:CreateTexture(nil, "OVERLAY", nil, 4); c.line:SetPoint("BOTTOMLEFT", 1, 1); c.line:SetPoint("BOTTOMRIGHT", -1, 1); c.line:SetHeight(2)
  c.loot = {}
  for i = 1, 4 do
    local b = CreateFrame("Button", nil, c); b:SetSize(38, 38); b:SetPoint("BOTTOMLEFT", 20 + (i - 1) * 106, 18)
    b.ib = b:CreateTexture(nil, "ARTWORK", nil, 1); b.ib:SetAllPoints(); b.ib:SetTexture(WHITE)
    b.ic = b:CreateTexture(nil, "ARTWORK", nil, 2); b.ic:SetPoint("TOPLEFT", 2, -2); b.ic:SetPoint("BOTTOMRIGHT", -2, 2); pcall(b.ic.SetTexCoord, b.ic, 0.08, 0.92, 0.08, 0.92)
    b.t = text(b, "GameFontHighlight", 13, "bold"); b.t:SetPoint("LEFT", b, "RIGHT", 7, 0); b.t:SetTextColor(0.35, 1, 0.45)
    b.id = false
    b:SetScript("OnEnter", function(self) GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); pcall(GameTooltip.SetHyperlink, GameTooltip, "item:" .. self.id); GameTooltip:Show() end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    b:SetScript("OnClick", function() instClick(c, "LeftButton") end)
    c.loot[i] = b
  end
  c:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  c:SetScript("OnEnter", instEnter); c:SetScript("OnLeave", instLeave); c:SetScript("OnClick", instClick)
  return c
end
-- Le meilleur choix : un donjon ouvert à ton niveau (un raid seulement s'il n'y a pas de donjon), celui qui a le plus
-- d'améliorations pour toi, sinon le plus de quêtes à rendre ; nil : aucun ne se détache
local function bestInst(list)
  local lvl, best = UnitLevel("player") or 60, nil
  for _, x in ipairs(list) do
    if x.open and lvl >= x.min - 2 then
      local qn, qd = ns:InstanceQuestCount(x.zid)
      local k = { x.raid and 0 or 1, x.ups or 0, qn - qd }
      if k[2] > 0 or k[3] > 0 then
        local b = best and best.k
        if not b or k[1] > b[1] or (k[1] == b[1] and (k[2] > b[2] or (k[2] == b[2] and k[3] > b[3]))) then best = { x = x, k = k } end
      end
    end
  end
  return best and best.x, best and best.k[3] or 0
end
ns._BestInst = bestInst -- (tests)
local function drawHero(v, x, left, w, h, y)
  local c = heroCard(v)
  c:ClearAllPoints(); c:SetSize(w, h); c:SetPoint("TOPLEFT", v, "TOPLEFT", 0, -y)
  c.zid, c.inst = x.zid, x
  setInstArt(c.art, x.zid, w, h)
  local a = accent()
  c.why:SetText("Le meilleur choix pour toi"); c.why:SetTextColor(a[1], a[2], a[3])
  c.name:SetWidth(w - 40); c.info:SetWidth(w - 40)
  ns.SetShownText(c.name, x.name)
  local t = { "|cff8cff99" .. ns.FrEn("niv. ", "lvl ") .. (x.min == x.max and tostring(x.min) or (x.min .. "-" .. x.max)) .. "|r" }
  if x.ups > 0 then t[#t + 1] = ns.N(x.ups, ns.FrEn("amélioration pour toi", "upgrade for you"), ns.FrEn("améliorations pour toi", "upgrades for you")) end
  if left > 0 then t[#t + 1] = ns.N(left, ns.FrEn("quête à faire", "quest to do"), ns.FrEn("quêtes à faire", "quests to do")) end
  ns.SetShownText(c.info, table.concat(t, "   ")); c.info:SetTextColor(0.92, 0.93, 0.96)
  local top, seen = {}, {}
  for _, g in ipairs(ns:InstanceContent(x.zid)) do
    for _, it in ipairs(g.items or {}) do
      if it.wear and (it.gain or 0) > 0.05 and not seen[it.d.id] then seen[it.d.id] = true; top[#top + 1] = it end
    end
  end
  table.sort(top, function(p, q) if p.gain ~= q.gain then return p.gain > q.gain end return p.d.id < q.d.id end)
  for i, b in ipairs(c.loot) do
    local it = top[i]
    b:SetShown(it ~= nil)
    if it then
      b.id = it.d.id
      local _, q = itemName(it.d.id)
      local qc = QCOLOR[q or it.d.q or 1] or QCOLOR[1]
      b.ib:SetVertexColor(qc[1], qc[2], qc[3], 1); b.ic:SetTexture(itemIcon(it.d.id)); b.t:SetText(string.format("+%.0f %%", it.pct or 0))
    end
  end
  pcall(c.line.SetColorTexture, c.line, a[1], a[2], a[3], 1)
  edge(c, skin().border)
  c:Show()
end

-- Vue en liste : une ligne par instance (petite illustration, nom, niveau, zone, territoire ; quêtes, clé, gains à droite)
-- (28/12/2026, « des screens plus grands… pareil pour la liste des donjons et raids ») lignes plus hautes, image plus large
local LINE_H, LINE_ART = 64, 170
local function instLine(v, i)
  local c = v.lines[i]
  if c then return c end
  c = CreateFrame("Button", nil, v)
  c.bg = c:CreateTexture(nil, "BACKGROUND"); c.bg:SetAllPoints()
  c.art = c:CreateTexture(nil, "BACKGROUND", nil, 1); c.art:SetPoint("TOPLEFT", 1, -1); c.art:SetPoint("BOTTOMLEFT", 1, 1); c.art:SetWidth(LINE_ART)
  c.name = text(c, "GameFontNormal", 15, "bold"); c.name:SetPoint("TOPLEFT", c.art, "TOPRIGHT", 14, -10)
  c.name:SetJustifyH("LEFT"); pcall(c.name.SetWordWrap, c.name, false)
  c.new = text(c, "GameFontHighlightSmall", 11, "bold"); c.new:SetPoint("LEFT", c.name, "RIGHT", 8, 0); c.new:SetTextColor(0.4, 0.95, 0.5)
  c.lvl = text(c, "GameFontHighlightSmall", 12, "medium"); c.lvl:SetPoint("BOTTOMLEFT", c.art, "BOTTOMRIGHT", 14, 10)
  c.ups = text(c, "GameFontHighlightSmall", 12, "medium"); c.ups:SetPoint("BOTTOMRIGHT", -12, 10); c.ups:SetJustifyH("RIGHT")
  c.tag = text(c, "GameFontHighlight", 13, "medium"); c.tag:SetPoint("TOPRIGHT", -44, -10); c.tag:SetJustifyH("RIGHT")
  c.crest = c:CreateTexture(nil, "OVERLAY", nil, 2); c.crest:SetSize(16, 16); c.crest:SetPoint("RIGHT", c.tag, "LEFT", -4, 0)
  c.tick = c:CreateTexture(nil, "OVERLAY", nil, 3); c.tick:SetSize(16, 16); c.tick:SetTexture(INST_ICON.questDone)
  c.key = c:CreateTexture(nil, "OVERLAY", nil, 5); c.key:SetSize(20, 20); c.key:SetPoint("TOPRIGHT", -12, -9)
  pcall(c.key.SetTexCoord, c.key, 0.08, 0.92, 0.08, 0.92)
  c.line = c:CreateTexture(nil, "OVERLAY", nil, 4); c.line:SetPoint("TOPLEFT", c.art, "TOPRIGHT", 0, 0); c.line:SetPoint("BOTTOMLEFT", c.art, "BOTTOMRIGHT", 0, 0); c.line:SetWidth(2)
  c:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  c:SetScript("OnEnter", instEnter)
  c:SetScript("OnLeave", instLeave)
  c:SetScript("OnClick", instClick)
  v.lines[i] = c
  return c
end

-- Clic droit sur un boss : écarter son butin, ou celui de tout le donjon, de tes conseils (Core.lua, ns:SetSourceBlocked)
function ns._BossAsideMenu(anchor, zid, npc)
  local bossOff, allOff = ns:BlockedSources()[ns.SourceKey(zid, npc)] == true, ns:BlockedSources()[ns.SourceKey(zid)] == true
  local entries = {
    { "boss", bossOff and ns.FrEn("Me conseiller de nouveau le butin de ce boss", "Advise this boss's loot again") or ns.FrEn("Ne plus me conseiller le butin de ce boss", "Stop advising this boss's loot"), on = bossOff },
    { "all", allOff and ns.FrEn("Me conseiller de nouveau le butin de ce donjon", "Advise this dungeon's loot again") or ns.FrEn("Ne plus me conseiller le butin de tout ce donjon", "Stop advising this whole dungeon's loot"), on = allOff },
  }
  local function pick(k)
    if k == "boss" then ns:SetSourceBlocked(zid, npc, not bossOff) else ns:SetSourceBlocked(zid, nil, not allOff) end
    local off = (k == "boss" and not bossOff) or (k == "all" and not allOff)
    ns.Notice(off and ns.FrEn("Ce butin n'est plus conseillé.", "This loot is no longer advised.") or ns.FrEn("Ce butin est de nouveau conseillé.", "This loot is advised again."))
    ns:RefreshHub()
  end
  openChoiceMenu(anchor, entries, pick)
  return entries, pick -- (tests)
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
  r.rare = r:CreateTexture(nil, "OVERLAY"); r.rare:SetSize(19, 19); r.rare:SetPoint("CENTER", r.ring, "TOPRIGHT", -6, -6); r.rare:SetAtlas(ns.RARE_ATLAS); r.rare:Hide()
  r.name = text(r, "GameFontHighlight", 13, "medium"); r.name:SetPoint("TOPLEFT", r.ring, "TOPRIGHT", 10, -3); r.name:SetPoint("RIGHT", r, "RIGHT", -8, 0)
  r.sub = text(r, "GameFontHighlightSmall", 11); r.sub:SetPoint("TOPLEFT", r.name, "BOTTOMLEFT", 0, -3)
  r:SetScript("OnEnter", function(self)
    if not self.sel then pcall(self.bg.SetColorTexture, self.bg, rgb(skin().hover)) end
    if GameTooltip and self.zid then
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
      GameTooltip:AddLine(ns.FrEn("Clic droit : écarter ce butin de tes conseils, ou le remettre", "Right-click: set this loot aside from your advice, or bring it back"), 0.75, 0.75, 0.78, true)
      GameTooltip:Show()
    end
  end)
  r:SetScript("OnLeave", function(self) if not self.sel then pcall(self.bg.SetColorTexture, self.bg, rgb(skin().row)) end; if GameTooltip then GameTooltip:Hide() end end)
  pcall(r.RegisterForClicks, r, "LeftButtonUp", "RightButtonUp")
  r:SetScript("OnClick", function(self, button)
    if button == "RightButton" and self.zid then return ns._BossAsideMenu(self, self.zid, self.npc) end
    hub.instBoss = self.npc; hub.lootOff = 0; ns:ShowHub("instances")
  end)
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
  -- Étoile : l'objet est dans ta liste de souhaits
  c.star = c:CreateTexture(nil, "OVERLAY", nil, 3); c.star:SetSize(15, 15); c.star:SetPoint("CENTER", c.qb, "TOPRIGHT", -2, -2)
  c.star:SetTexture("Interface\\TargetingFrame\\UI-RaidTargetingIcon_1"); c.star:Hide()
  c:SetScript("OnEnter", function(self)
    pcall(self.bg.SetColorTexture, self.bg, rgb(skin().hover))
    if not self.data then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    pcall(GameTooltip.SetHyperlink, GameTooltip, "item:" .. self.data.id)
    if self.data.recipe then ns.TrAdd(GameTooltip, "Clic : voir la recette", 1, 0.82, 0) end
    ns.TrAdd(GameTooltip, "Ctrl + clic : essayer · Maj + clic : lien · clic droit : liste de souhaits", 0.6, 0.6, 0.6, true)
    GameTooltip:Show()
  end)
  c:SetScript("OnLeave", function(self) pcall(self.bg.SetColorTexture, self.bg, rgb(skin().row)); GameTooltip:Hide() end)
  c:SetScript("OnClick", function(self, button) rowOnClick(self, button) end)
  v.loot[i] = c
  return c
end

-- Remplit une case du butin : image, nom, emplacement et type, niveau d'objet, ce que tu y gagnes ; npc : le boss,
-- pour la chance qu'il le donne (relevé de Wowhead Forever)
local function fillLoot(c, x, npc)
  c.data = { id = x.d.id }
  c.x, c.npc = x, npc -- (pour la reprise du nom quand le jeu a chargé l'objet : ns._InstLootRefill)
  local wish = ns.db and ns:Wishlist()[x.d.id]
  c.star:SetShown(wish and true or false)
  -- Patron, plans, formule… : clic, la recette qu'il apprend
  local sp = ns.RecipeSpellOfScroll(x.d.id)
  if sp and ns:RecipeBySpell(sp) then c.data.onClick, c.data.recipe = function() ns:_ShowRecipe(sp) end, true end
  local name, q = itemName(x.d.id)
  local qc = QCOLOR[q or x.d.q or 1] or QCOLOR[1]
  c.icon:SetTexture(itemIcon(x.d.id))
  pcall(c.qb.SetColorTexture, c.qb, qc[1], qc[2], qc[3], 0.9)
  c.name:SetText(name); c.name:SetTextColor(rgb(ns.QTEXT[q or x.d.q or 1] or qc))
  local slotTxt = x.d.loc and _G[x.d.loc] or nil
  local sub
  if C_Item and C_Item.GetItemInfoInstant then
    local ok, _, _, subType, equipLoc = pcall(C_Item.GetItemInfoInstant, x.d.id)
    if ok and x.other and ns.isStr(equipLoc) and equipLoc ~= "" then slotTxt = _G[equipLoc] end
    if ok and ns.isStr(subType) and subType ~= "" and subType ~= slotTxt then sub = subType end
  end
  local parts = {}
  if ns.isStr(slotTxt) then parts[#parts + 1] = slotTxt end
  if sub then parts[#parts + 1] = sub end
  if not x.other then parts[#parts + 1] = "iLvl " .. (x.d.ilvl or 0) end
  local subLine = table.concat(parts, ", ")
  local p, est
  if npc and ns.DropChance then local _; p, _, est = ns.DropChance(npc, x.d.id) end
  local soon
  if x.recipe then
    -- Recette que ce boss peut donner : son métier, et qui la connaît déjà dans la guilde
    local e = x.recipe
    local who = ns:RecipeKnowers(e)
    subLine = (e.prof or "Recette") .. (ns:RecipeKnown(e) and " · |cff59ff70tu la connais|r" or "")
      .. (#who > 0 and (" · connue par " .. table.concat(who, ", ", 1, math.min(3, #who)) .. (#who > 3 and "…" or "")) or " · personne dans la guilde")
  elseif x.other then subLine = subLine ~= "" and subLine or ns.Tr("Objet")
  elseif not x.wear then subLine = subLine .. " · |cff999999autre classe|r"
  elseif not ns:IsOpen(x.d) then soon = "|cffff8000" .. ns.OpenDateText(x.d) .. "|r · " end
  if p then subLine = ns.ChanceText(p) .. (est == "classic" and " (Classic)" or "") .. " · " .. subLine end -- (chance de Classic : Forever peut différer)
  if soon then subLine = soon .. subLine end -- (pas encore ouvert : la date en tête, en bout de ligne elle était coupée)
  c.sub:SetText(subLine); c.sub:SetTextColor(rgb(skin().muted))
  -- (29/12/2026) chaque pièce que tu peux porter a son chiffre : en vert ce qu'elle t'apporte, en gris ce qu'elle te
  -- ferait perdre, « porté » pour celle que tu as déjà sur toi
  if x.wear and (x.gain or 0) > 0.05 then c.gain:SetText(string.format("+%.0f %%", x.pct)); c.gain:SetTextColor(0.35, 1, 0.45); c.gain:Show()
  elseif x.worn then c.gain:SetText(ns.FrEn("porté", "worn")); c.gain:SetTextColor(rgb(skin().muted)); c.gain:Show()
  elseif x.wear and x.known then
    local n = math.max(-100, math.min(0, math.floor((x.pct or 0) + 0.5)))
    c.gain:SetText(n == 0 and "0 %" or string.format("%d %%", n)); c.gain:SetTextColor(rgb(skin().muted)); c.gain:Show()
  else c.gain:Hide() end
  pcall(c.bg.SetColorTexture, c.bg, rgb(skin().row))
  c:Show()
end

-- Vue « cartes » (une carte illustrée par instance) ou « liste » (une ligne par instance)
-- Bande d'une instance (liste par niveau) : les donjons par dizaine de niveaux, les raids par taille (10, 20, 40 joueurs)
local function bandOf(x)
  if x.raid then
    local n = x.size or 40
    return "r" .. n, ns.FrEn(string.format("Raids de %d joueurs", n), string.format("%d-player raids", n))
  end
  local b = math.min(50, math.floor((x.min or 1) / 10) * 10)
  return "b" .. b, ns.FrEn(string.format("Niveaux %d à %d", math.max(1, b), b == 50 and 60 or b + 9), string.format("Levels %d to %d", math.max(1, b), b == 50 and 60 or b + 9))
end
ns._InstBandOf = bandOf
-- Bandes repliées, bandes masquées par le joueur, vue choisie : gardées d'une session à l'autre, pour tout le compte
local function folds() return bandState("instFold") end
local function hiddenBands() return bandState("instHidden") end
ns._InstFolds, ns._InstHidden = folds, hiddenBands
local HIDDEN_ROW = "hidden" -- (ligne « tranches masquées » en bas de la liste)
-- En-tête d'une bande : clic pour la replier ou la rouvrir, clic droit pour la masquer
local function bandHead(v, i)
  v.bandHeads = v.bandHeads or {}
  local h = v.bandHeads[i]
  if h then return h end
  h = CreateFrame("Button", nil, v)
  h:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  h.fold = h:CreateTexture(nil, "ARTWORK"); h.fold:SetSize(14, 14); h.fold:SetPoint("LEFT", 4, 0)
  h.label = text(h, "GameFontNormal", 13, "bold"); h.label:SetPoint("LEFT", h.fold, "RIGHT", 8, 0)
  h.count = text(h, "GameFontHighlightSmall", 11, "medium"); h.count:SetPoint("LEFT", h.label, "RIGHT", 10, 0)
  h.rule = h:CreateTexture(nil, "ARTWORK"); h.rule:SetHeight(1); h.rule:SetPoint("LEFT", h.count, "RIGHT", 10, 0); h.rule:SetPoint("RIGHT", h, "RIGHT", -4, 0)
  h.key = false
  h:SetScript("OnClick", function(self, button)
    if not self.key then return end
    if self.key == HIDDEN_ROW then
      for k in pairs(hiddenBands()) do hiddenBands()[k] = nil end
      for k in pairs(bandState("instHiddenZ")) do bandState("instHiddenZ")[k] = nil end
    elseif button == "RightButton" and self.key ~= "rk" and self.key ~= "dk" then
      hiddenBands()[self.key] = true
      hub.instOff = 0
    else
      folds()[self.key] = not folds()[self.key] or nil
    end
    GameTooltip:Hide()
    ns:ShowHub("instances")
  end)
  h:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    if self.key == HIDDEN_ROW then ns.TrAdd(GameTooltip, "Clic : les réafficher", 0.75, 0.75, 0.75)
    else
      ns.TrAdd(GameTooltip, folds()[self.key] and "Clic : déplier" or "Clic : replier", 0.75, 0.75, 0.75)
      if self.key ~= "rk" and self.key ~= "dk" then ns.TrAdd(GameTooltip, "Clic droit : masquer cette tranche (par exemple quand tu l'as dépassée)", 0.75, 0.75, 0.75, true) end
    end
    GameTooltip:Show()
  end)
  h:SetScript("OnLeave", function() GameTooltip:Hide() end)
  v.bandHeads[i] = h
  return h
end
-- Couleur du niveau, comme celle des quêtes : rouge trop haut, orange un peu haut, vert pour toi, gris trop bas
local function levelColor(x, lvl)
  if not x.open then return 0.92, 0.92, 0.92 end
  if x.min > lvl + 2 then return 1, 0.3, 0.25 end
  if x.min > lvl then return 1, 0.6, 0.25 end
  if lvl > x.max + 4 then return 0.6, 0.6, 0.6 end
  if lvl >= x.min - 2 and lvl <= x.max + 2 then return 0.55, 1, 0.6 end
  return 0.92, 0.92, 0.92
end
-- Où en est ce personnage avec chaque instance (23/12/2026, « optimiser la page de donjon et raid ») : raid déjà fait cette
-- semaine, accès qui manque, objets de ta liste de souhaits, Réaux de Terremine encore possibles aujourd'hui. Lu une fois par affichage.
function ns._InstStates(list)
  local out, wish, reals = {}, {}, {}
  for id in pairs(ns:Wishlist()) do wish[#wish + 1] = id end
  local lvl, index = UnitLevel("player") or 60, #wish > 0 and ns:InstanceIndex() or {}
  if lvl >= 60 then for _, d in ipairs(ns:RealDungeons()) do reals[d.zid] = d.n > 0 and d.n or nil end end
  local raids, me = {}, ns.charKey and ns:MyChars()[ns.charKey]
  for _, r in ipairs(ns.RAIDS or {}) do if r.zid then raids[r.zid] = r end end
  for _, x in ipairs(list) do
    local e = { reals = reals[x.zid], wish = 0 }
    local has = {}
    for _, id in ipairs((index[x.zid] or {}).ids or {}) do has[id] = true end
    for _, id in ipairs(wish) do if has[id] then e.wish = e.wish + 1 end end
    local r = x.raid and raids[x.zid]
    if r and x.open then
      local key = ns.RaidAccessOf(r.map)
      e.save = ns:SaveOf(ns.charKey, r) or nil
      if key and me and lvl >= 55 and not ns.AttOf(me, key) then e.noAccess = key end
    end
    out[x.zid] = e
  end
  return out
end
local function stateText(e)
  local t = {}
  if e.save then t[#t + 1] = "|cffffa64d" .. ns.FrEn("Fait · libre dans ", "Done · free in ") .. ns.SpanText(e.save.at - ns.ServerNow()) .. "|r"
  elseif e.noAccess then t[#t + 1] = "|cffff7366" .. ns.FrEn("Accès à faire", "Attunement needed") .. "|r" end
  if e.wish > 0 then t[#t + 1] = "|cffffd100" .. ns.N(e.wish, ns.FrEn("souhait", "wish"), ns.FrEn("souhaits", "wishes")) .. "|r" end
  if e.reals then t[#t + 1] = "|cffd8dbe2" .. ns.N(e.reals, ns.FrEn("Réal", "Real"), ns.FrEn("Réaux", "Reals")) .. "|r" end
  return table.concat(t, "  ·  ")
end
-- « Par où commencer » : le raid de la semaine, tes souhaits, tes quêtes, l'accès qui manque, les Réaux du jour
function ns._InstPicks(list, states, star)
  local rows, lvl = {}, UnitLevel("player") or 60
  local function open(x, tab) return function() hub.instSel, hub.instTab, hub.instBoss = x.zid, tab or "boss", false; hub.bossOff, hub.lootOff = 0, 0; resetScroll(); ns:ShowHub("instances") end end
  local function top(f) local best, n = nil, 0; for _, x in ipairs(list) do local k = x.open and lvl >= x.min - 2 and f(x, states[x.zid]) or 0; if k > n then best, n = x, k end end return best, n end
  local x, n = top(function(x, e) return x.raid and not e.save and not e.noAccess and x.ups or 0 end)
  if x then rows[#rows + 1] = { icon = "Interface\\Icons\\INV_Misc_Head_Dragon_01", title = x.name, sub = ns.FrEn("Raid pas encore fait cette semaine", "Raid not done this week"), right = ns.FrEn(n .. " pour toi", n .. " for you"), color = { 0.35, 1, 0.45 }, tip = "Clic : ses boss et leur butin", go = open(x) } end
  x, n = top(function(_, e) return e.wish end)
  if x then rows[#rows + 1] = { icon = "Interface\\Icons\\INV_Misc_Note_01", title = x.name, sub = ns.FrEn("Objets de ta liste de souhaits", "Items from your wishlist"), right = tostring(n), color = { 1, 0.82, 0 }, tip = "Clic : ses boss et leur butin", go = open(x) } end
  if ns._DrawInstQuests then
    x, n = top(function(x) if x.raid or x == star then return 0 end local q, d = ns:InstanceQuestCount(x.zid); return q - d end)
    if x then rows[#rows + 1] = { icon = "Interface\\GossipFrame\\AvailableQuestIcon", title = x.name, sub = ns.FrEn("Le plus de quêtes à faire", "Most quests to do"), right = tostring(n), color = { 1, 0.82, 0 }, tip = "Clic : ses quêtes", go = open(x, "quests") } end
  end
  x, n = top(function(x, e) return e.noAccess and x.ups or 0 end)
  if x then
    local key = states[x.zid].noAccess
    rows[#rows + 1] = { icon = "Interface\\Icons\\INV_Misc_Key_03", title = x.name, sub = ns.FrEn("Il te manque l'accès", "You still need the attunement"), right = ns.FrEn(n .. " pour toi", n .. " for you"), color = { 1, 0.45, 0.4 }, tip = "Clic : les étapes de l'accès",
      go = function() hub.attOpen = type(hub.attOpen) == "table" and hub.attOpen or {}; hub.attOpen[key] = true; resetScroll(); ns:ShowHub("attune") end }
  end
  n = 0
  for _, e in pairs(states) do n = n + (e.reals or 0) end
  if n > 0 then rows[#rows + 1] = { icon = "Interface\\Icons\\INV_Misc_Coin_04", title = "Réaux de Terremine", sub = ns.FrEn("À gagner aujourd'hui sur les boss", "To earn from bosses today"), right = "+" .. n, tip = "Clic : où les gagner", go = function() resetScroll(); ns:ShowHub("reals") end } end
  return rows
end
-- Ce que montrent une carte et une ligne : clé, quêtes de ton camp, ce que tu y gagnes
local function fillInstCommon(c, x, crest)
  local keys = ns:DungeonKeys(x.zid)
  local k = keys[1]
  for _, e in ipairs(keys) do if e.need then k = e end end
  c.key:SetShown(k ~= nil)
  if k then
    local ok, ic = pcall(C_Item.GetItemIconByID, k.item)
    c.key:SetTexture(ok and ic or 134235)
    pcall(c.key.SetDesaturated, c.key, not k.have); c.key:SetAlpha(k.have and 1 or 0.75)
  end
  -- Quêtes de ton camp : « 4/6 quêtes » (rendues / total), « 3 quêtes » si aucune n'est rendue
  local qn, qd = ns:InstanceQuestCount(x.zid)
  local word = qn > 1 and "quêtes" or "quête"
  c.tag:SetText(qn > 0 and ((qd > 0 and (qd .. "/" .. qn) or tostring(qn)) .. " " .. word) or "")
  c.tag:SetTextColor(0.92, 0.92, 0.92)
  c.crest:SetShown(qn > 0 and crest ~= nil)
  if crest then c.crest:SetTexture(crest) end
  c.tick:ClearAllPoints(); c.tick:SetPoint("RIGHT", c.crest:IsShown() and c.crest or c.tag, "LEFT", -4, 0)
  c.tick:SetShown(qn > 0 and qd >= qn)
  c.new:SetText(ns.IsForeverNew and ns.IsForeverNew(x.zid) and "Nouveau" or "")
  if not x.open then c.ups:SetText((x.date == nil or x.date == ns.LATER_DATE) and "à venir" or ns.OpenDateText(x.date)); c.ups:SetTextColor(1, 0.6, 0.25)
  elseif x.bossHit then c.ups:SetText("Boss : " .. (ns.NpcName(x.bossHit) or "?")); c.ups:SetTextColor(1, 0.82, 0)
  elseif x.ups > 0 then c.ups:SetText(ns.N(x.ups, ns.FrEn("amélioration", "upgrade"), ns.FrEn("améliorations", "upgrades")) .. string.format(ns.FrEn(" · jusqu'à +%.0f %%", " · up to +%.0f%%"), x.bestPct or 0)); c.ups:SetTextColor(0.35, 1, 0.45)
  else c.ups:SetText(x.count .. (x.count > 1 and " objets" or " objet")); c.ups:SetTextColor(0.8, 0.82, 0.86) end
  return k
end
local function drawInstCards(v, list, bands, hidden, lines)
  clearInst(v); v.banner:Hide()
  local W = v:GetWidth(); if not (ns.isNum(W) and W > 100) then W = BODY_W end
  local H = v:GetHeight(); if not (ns.isNum(H) and H > 100) then H = 440 end
  H = H - 20 -- place pour l'indication de défilement
  -- Cartes : trois rangées de trois par page, assez hautes pour voir l'illustration. Liste : une ligne par instance.
  local gap, COLS, HEAD_H = 12, 3, 30
  local ch = math.max(104, math.min(190, math.floor((H + gap - (bands == "kind" and HEAD_H + gap or 0)) / 3) - gap)) -- (un titre au-dessus de la 3e rangée)
  if lines then gap, COLS, ch = 4, 1, LINE_H end
  local cw = math.floor((W - gap * (COLS - 1)) / COLS)
  local crest = factionCrest()
  local states = ns._InstStates(list)
  -- Rangées : des cartes (une ligne), ou l'en-tête d'une bande de niveau (repliable)
  local rows, fold = {}, folds()
  -- Le meilleur choix d'abord, en grande affiche ; les deux suivants empilés à sa droite (pas dans « Mon ordre »)
  local star, left0 = nil, 0
  if not lines and (not bands or bands == "kind") and #list >= 3 and hub.instFilter == "level" and hub.instSort ~= "perso" and (hub.query or "") == "" then star, left0 = bestInst(list) end
  local rest = list
  if star then
    rest = {}
    for _, x in ipairs(list) do if x ~= star then rest[#rest + 1] = x end end
    rows[1] = { hero = star, cards = {} }
  end
  if rawget(v, "hero") then v.hero:Hide() end
  if v.pick then v.pick:Hide() end
  for _, x in ipairs(rest) do
    if bands then
      local key, label = bandOf(x)
      if bands == "kind" then key, label = x.raid and "rk" or "dk", x.raid and "Raids" or ns.FrEn(star and "Les autres donjons" or "Donjons", star and "Other dungeons" or "Dungeons") end
      local head = rows.head
      if not head or head.key ~= key then head = { key = key, label = label, n = 0 }; rows.head = head; rows[#rows + 1] = { head = head } end
      head.n = head.n + 1
    end
    if not (bands and fold[rows.head.key]) then
      local last = rows[#rows]
      if not last or not last.cards or last.hero or #last.cards >= COLS then last = { cards = {} }; rows[#rows + 1] = last end
      last.cards[#last.cards + 1] = x
    end
  end
  -- Tranches masquées par le joueur : une ligne en bas pour les réafficher
  if (hidden or 0) > 0 then rows[#rows + 1] = { head = { key = HIDDEN_ROW, n = hidden,
    label = ns.FrEn(hidden > 1 and (hidden .. " tranches ou donjons masqués") or "1 tranche ou donjon masqué", hidden > 1 and (hidden .. " hidden brackets or dungeons") or "1 hidden bracket or dungeon") } } end
  local function hOf(r) return r.head and HEAD_H or r.hero and ch * 2 + gap or ch end
  -- Défilement par rangée : jamais plus loin que ce qui remplit la page
  local maxOff, left = #rows, H + gap
  while maxOff > 0 and left - (hOf(rows[maxOff]) + gap) >= 0 do left = left - (hOf(rows[maxOff]) + gap); maxOff = maxOff - 1 end
  hub.instOff = math.max(0, math.min(hub.instOff or 0, maxOff))
  v.maxOff.instOff = maxOff
  v.redraw = function() drawInstCards(v, list, bands, hidden, lines) end
  local first = 1
  for i = 1, hub.instOff do if rows[i].cards then first = first + #rows[i].cards + (rows[i].hero and 1 or 0) end end
  local lvl = UnitLevel("player") or 60
  local s = skin()
  local n, nh, y, heroN = 0, 0, 0, 0
  for ri = hub.instOff + 1, #rows do
    local r = rows[ri]
    if y + hOf(r) > H then break end
    if r.head then
      nh = nh + 1
      local h = bandHead(v, nh)
      h:ClearAllPoints(); h:SetSize(W, HEAD_H); h:SetPoint("TOPLEFT", v, "TOPLEFT", 0, -y)
      h.key = r.head.key
      if r.head.key == HIDDEN_ROW then
        h.fold:SetTexture("Interface\\Buttons\\UI-PlusButton-Up")
        h.label:SetText(r.head.label); h.label:SetTextColor(rgb(s.muted))
        h.count:SetText("clic : les réafficher")
      else
        local folded = fold[r.head.key]
        h.fold:SetTexture(folded and "Interface\\Buttons\\UI-PlusButton-Up" or "Interface\\Buttons\\UI-MinusButton-Up")
        h.label:SetText(r.head.label); h.label:SetTextColor(rgb(skin().text))
        h.count:SetText(r.head.n .. (r.head.key:sub(1, 1) == "r" and (r.head.n > 1 and " raids" or " raid") or (r.head.n > 1 and " donjons" or " donjon")) .. (folded and " · replié" or ""))
      end
      h.count:SetTextColor(rgb(s.muted))
      pcall(h.rule.SetColorTexture, h.rule, rgb(s.border))
      h:Show()
    end
    if r.hero then
      drawHero(v, r.hero, left0, cw * 2 + gap, ch * 2 + gap, y); heroN = 1
      v.pick = ns._SidePanel(v.pick or nil, v, W - cw * 2 - gap * 2, ch * 2 + gap, { head = ns.FrEn("Par où commencer", "Where to start"), rows = ns._InstPicks(list, states, star), none = ns.FrEn("Rien d'urgent : choisis un donjon plus bas.", "Nothing urgent: pick a dungeon below.") })
      v.pick:ClearAllPoints(); v.pick:SetPoint("TOPRIGHT", v, "TOPRIGHT", 0, -y)
    end
    for col, x in ipairs(r.cards or {}) do
      n = n + 1
      local c = lines and instLine(v, n) or instCard(v, n)
      c:ClearAllPoints(); c:SetSize(cw, ch); c:SetPoint("TOPLEFT", v, "TOPLEFT", (col - 1) * (cw + gap), -y)
      c.zid, c.info = x.zid, x
      local terr = territoryText(x.zid)
      local lvlText = "niv. " .. (x.min == x.max and tostring(x.min) or (x.min .. "-" .. x.max))
      if lines then
        setInstArt(c.art, x.zid, LINE_ART, ch - 2)
        pcall(c.bg.SetColorTexture, c.bg, rgb(s.row))
        c.name:SetText(x.name); c.name:SetTextColor(1, 1, 1)
        local k = fillInstCommon(c, x, crest)
        c.tag:ClearAllPoints(); c.tag:SetPoint("TOPRIGHT", k and -40 or -12, -6)
        local map = ns.InstanceEntrance(x.zid)
        local zone = map and ns._MapName(map)
        c.lvl:SetText(lvlText .. (x.raid and (" · " .. x.size .. " joueurs") or "")
          .. (zone and ("  |cff" .. string.format("%02x%02x%02x", math.floor(s.muted[1] * 255 + 0.5), math.floor(s.muted[2] * 255 + 0.5), math.floor(s.muted[3] * 255 + 0.5)) .. "· " .. zone .. "|r") or "")
          .. (terr and ("  · " .. terr) or ""))
        local st = stateText(states[x.zid])
        if st ~= "" then c.lvl:SetText((c.lvl:GetText() or "") .. "  ·  " .. st) end
        c.lvl:SetTextColor(levelColor(x, lvl))
        -- Le nom laisse la place aux quêtes et à la clé (et à « Nouveau » juste après lui)
        local tw = c.tag:GetStringWidth()
        c.name:SetWidth(math.max(80, cw - 110 - ((ns.isNum(tw) and tw or 60) + 90) - ((c.new:GetText() or "") ~= "" and 70 or 0)))
        -- (capture du 29/12/2026 : « Nouveau » se posait au bout de la place réservée au nom, sur l'icône des quêtes ;
        -- il suit maintenant la fin du nom écrit)
        local nw, room = c.name:GetStringWidth(), c.name:GetWidth()
        nw = ns.isNum(nw) and nw or 0
        c.new:ClearAllPoints(); c.new:SetPoint("LEFT", c.name, "LEFT", math.min(nw, ns.isNum(room) and room or nw) + 8, 0)
      else
        setInstArt(c.art, x.zid, cw, ch)
        c.name:SetText(x.name); c.name:SetTextColor(1, 1, 1)
        local k = fillInstCommon(c, x, crest)
        c.name:SetPoint("RIGHT", c, "RIGHT", k and -40 or -12, 0)
        -- (sous le nom : « Nouveau », et le territoire de l'entrée ; le bas de la carte garde le niveau et les gains)
        -- (GetText rend nil quand le texte est vide : jamais de concaténation sur nil, rapport du 23/12/2026)
        local isNew = (c.new:GetText() or "") ~= ""
        if terr then c.new:SetText((isNew and "Nouveau  ·  " or "") .. terr) end
        local st = stateText(states[x.zid])
        local cur = c.new:GetText() or ""
        if st ~= "" then c.new:SetText((cur ~= "" and cur .. "  ·  " or "") .. st) end
        c.lvl:SetText(lvlText .. (x.raid and (" · Raid · " .. x.size .. " joueurs") or ""))
        c.lvl:SetTextColor(levelColor(x, lvl))
      end
      local a = accent()
      pcall(c.line.SetColorTexture, c.line, a[1], a[2], a[3], 0.85)
      edge(c, s.border)
      c:Show()
    end
    y = y + hOf(r) + gap
  end
  for i = nh + 1, #(v.bandHeads or {}) do v.bandHeads[i]:Hide() end
  moreHint(v, "cards", 0, W, n + heroN, #list, first)
  if #list == 0 then v.empty:ClearAllPoints(); v.empty:SetPoint("TOPLEFT", 4, -8); v.empty:SetText("Aucune instance."); v.empty:Show() end
  v:Show()
end

-- Bouton « Cibler » du bandeau (un boss, le donneur d'une quête) : le bouton sécurisé du jeu se pose dessus au survol.
-- À sa gauche, le signe qu'il pose : un clic passe au suivant (le même réglage que dans Réglages › Donjons)
local MARK_TIPS = {
  boss = { "Cible ce boss, s'il est près de toi, et lui met ce signe : ", "Cible ce boss, s'il est près de toi. Pas en combat : le jeu l'interdit." },
  giver = { "Cible le donneur de la quête, s'il est près de toi, et lui met ce signe : ", "Cible le donneur de la quête, s'il est près de toi. Pas en combat : le jeu l'interdit." },
}
local function markTip(what)
  local m, t = ns.TargetMark(), MARK_TIPS[what]
  return m > 0 and (t[1] .. ns.MarkIcon(m, 16) .. ". Pas en combat : le jeu l'interdit.") or t[2]
end
ns._MarkTip = markTip
local function markPick(v)
  if not v.markPick then
    v.markPick = makeButton(v.banner, "", 36, 32, function()
      local m = ns.TargetMark()
      ns:SetConfort("targetMark", m == 0 and 8 or m - 1)
      if v.redraw then v.redraw() else ns:ShowHub("instances") end
    end)
    v.markPick.tip = function(tt)
      local m = ns.TargetMark()
      ns.TrAdd(tt, "Signe posé par « Cibler »", 1, 0.82, 0)
      ns.TrAdd(tt, (m > 0 and (ns.MarkIcon(m, 16) .. " ") or "") .. ns.MARK_NAMES[m], 1, 1, 1)
      ns.TrAdd(tt, "Clic : le signe suivant. Aussi dans Réglages › Donjons.", 0.6, 0.6, 0.6, true)
    end
  end
  local m = ns.TargetMark()
  v.markPick:SetLabel(m > 0 and ns.MarkIcon(m, 18) or "—")
  return v.markPick
end
local function targetButton(v)
  if not v.target then
    v.target = makeButton(v.banner, "Cibler", 90, 32, function() end)
    v.target.who = false
    v.target:HookScript("OnEnter", function(self) if self.who then ns.TargetOver(self, self.who) end end)
  end
  return v.target
end
-- Recettes qu'un boss peut donner (RecipeSourcesData.lua, « b » devant le boss) : { recette du livre de recettes }
local recipesByBoss
local function bossRecipes(npc)
  if not recipesByBoss then
    recipesByBoss = {}
    for spell, raw in pairs(ns.RECIPE_DROPS or {}) do
      for id in tostring(raw):gmatch("b(%d+)") do
        id = tonumber(id)
        local t = recipesByBoss[id]
        if not t then t = {}; recipesByBoss[id] = t end
        t[#t + 1] = spell
      end
    end
  end
  local out, spells = {}, {}
  for _, n in ipairs({ npc, unpack(ns.BOSS_TWIN and ns.BOSS_TWIN[npc] or {}) }) do
    for _, spell in ipairs(recipesByBoss[n] or {}) do if not spells[spell] then spells[spell] = true; spells[#spells + 1] = spell end end
  end
  for _, spell in ipairs(spells) do
    local e = ns:RecipeBySpell(spell)
    if e and e.r and e.r.teach then out[#out + 1] = { d = { id = e.r.teach, ilvl = 0 }, wear = false, gain = 0, recipe = e } end
  end
  return out
end
ns._BossRecipes = bossRecipes
-- Réal de Terremine (Reals.lua) : à partir du niveau 60, ce boss t'en a donné un aujourd'hui, ou peut encore t'en donner
local COIN = "|TInterface\\Icons\\INV_Misc_Coin_04:12:12:0:0:64:64:5:59:5:59|t"
local function realState(npc, zid)
  if not (ns.RealGives and (UnitLevel("player") or 0) >= 60) then return nil end
  if ns:RealGot(npc) then return "got" end
  if ns:RealGives(npc, zid) then return "left" end
end

-- Fond d'une vue de la fiche d'un donjon (28/12/2026, « l'image d'instance en background ») : l'image du donjon derrière
-- toute la vue, assombrie vers le bas. Rend ses pièces (art, veil, left/right et leurs filets, titres de section).
local function instBackdrop(v, zid, W, HF)
  local bk = rawget(v, "backdrop")
  if not bk then
    bk = {}
    bk.art = v:CreateTexture(nil, "BACKGROUND", nil, -8)
    bk.veil = v:CreateTexture(nil, "BACKGROUND", nil, -7); bk.veil:SetTexture("Interface\\Buttons\\WHITE8X8")
    for _, k in ipairs({ "left", "right" }) do bk[k] = v:CreateTexture(nil, "BACKGROUND", nil, -6) end
    for _, k in ipairs({ "lineL", "lineR" }) do bk[k] = v:CreateTexture(nil, "BACKGROUND", nil, -5) end
    for _, k in ipairs({ "hSpell", "hLoot" }) do bk[k] = text(v, "GameFontNormal", 12, "bold") end
    rawset(v, "backdrop", bk)
  end
  bk.art:ClearAllPoints(); bk.art:SetPoint("TOPLEFT", v, "TOPLEFT", 0, 0); bk.art:SetSize(W, HF)
  setInstArt(bk.art, zid, W, HF, true); bk.art:Show()
  bk.veil:ClearAllPoints(); bk.veil:SetAllPoints(bk.art)
  if not (CreateColor and pcall(bk.veil.SetGradient, bk.veil, "VERTICAL", CreateColor(0.02, 0.03, 0.07, 0.95), CreateColor(0.02, 0.03, 0.07, 0.55))) then
    pcall(bk.veil.SetColorTexture, bk.veil, 0.02, 0.03, 0.07, 0.75)
  end
  bk.veil:Show()
  return bk
end
-- Ses deux panneaux sombres : list = { { x, y, largeur } } (gauche puis droite), jusqu'au bas de la vue
local function instPanels(v, bk, list, HF)
  local a = accent()
  for i, g in ipairs(list) do
    local t, l = bk[i == 1 and "left" or "right"], bk[i == 1 and "lineL" or "lineR"]
    t:ClearAllPoints(); t:SetPoint("TOPLEFT", v, "TOPLEFT", g[1], -g[2]); t:SetSize(g[3], math.max(10, HF - g[2]))
    pcall(t.SetColorTexture, t, 0.03, 0.05, 0.1, 0.72); t:Show()
    l:ClearAllPoints(); l:SetPoint("TOPLEFT", v, "TOPLEFT", g[1], -g[2]); l:SetSize(g[3], 1)
    pcall(l.SetColorTexture, l, a[1], a[2], a[3], 0.7); l:Show()
  end
end

-- Vue « boss » : liste des boss à gauche, bandeau et butin en deux colonnes à droite
-- (again : même vue, une colonne a défilé ; rien n'est caché avant, l'affichage ne clignote pas)
local function drawInstBosses(v, zid, bosses, keep, again)
  if not again then clearInst(v) end
  v.redraw = function() drawInstBosses(v, zid, bosses, keep, true) end
  local W = v:GetWidth(); if not (ns.isNum(W) and W > 100) then W = BODY_W end
  local H = v:GetHeight(); if not (ns.isNum(H) and H > 100) then H = 440 end
  H = H - 20 -- place pour l'indication de défilement
  local LW, RX = 272, 284 -- (28/12/2026, capture : « 1 pour toi » coupé au bord du panneau)
  local s = skin()
  v.leftW = RX
  -- (28/12/2026, « l'image d'instance en background et une disposition ultra professionnelle ») l'image du donjon derrière
  -- toute la page, assombrie vers le bas ; dessus, deux panneaux (les boss, puis techniques et butin) et des titres de section
  local PAD = 12
  local CX, CW = RX + PAD, W - RX - 2 * PAD
  local bk = instBackdrop(v, zid, W, H + 20)
  local function panels(Y0) instPanels(v, bk, { { 0, Y0, LW }, { RX, Y0, W - RX } }, H + 20) end
  local function head(fs, label, x, y)
    fs:ClearAllPoints(); fs:SetPoint("TOPLEFT", v, "TOPLEFT", x, -y); fs:SetText(label); fs:SetTextColor(rgb(accent())); fs:Show()
  end
  bk.hSpell:Hide(); bk.hLoot:Hide()
  local sel
  for _, g in ipairs(bosses) do if g.npc == hub.instBoss then sel = g end end
  sel = sel or bosses[1]
  -- (28/12/2026, « la bannière sur tout le dessus et les boss en dessous ») la liste des boss commence sous le bandeau (Y0)
  local function rows(Y0)
  panels(Y0)
  v.bossHead:ClearAllPoints(); v.bossHead:SetPoint("TOPLEFT", v, "TOPLEFT", PAD, -Y0 - 10)
  v.bossHead:SetText(ns.FrEn("BOSS", "BOSSES")); v.bossHead:SetTextColor(rgb(accent())); v.bossHead:Show()
  local rh = 54
  local perPage = math.max(1, math.floor((H - Y0 - 34) / (rh + 4)))
  v.maxOff.bossOff = math.max(0, #bosses - perPage)
  hub.bossOff = math.min(hub.bossOff or 0, v.maxOff.bossOff)
  local n = 0
  for i = (hub.bossOff or 0) + 1, math.min(#bosses, (hub.bossOff or 0) + perPage) do
    local g = bosses[i]
    n = n + 1
    local r = bossRow(v, n)
    r:ClearAllPoints(); r:SetSize(LW - 12, rh); r:SetPoint("TOPLEFT", v, "TOPLEFT", 6, -Y0 - 34 - (n - 1) * (rh + 4))
    r.npc, r.sel, r.zid = g.npc, g == sel, zid
    local ups, bestX = 0, nil
    for _, x in ipairs(g.items) do
      if x.wear and x.gain > 0.05 then ups = ups + 1 end
      if not bestX or (x.wear and x.gain > (bestX.gain or 0)) or (bestX.d.ilvl or 0) < (x.d.ilvl or 0) and not (bestX.wear and bestX.gain > 0.05) then bestX = x end
    end
    setBossPortrait(r.icon, g.npc, bestX and itemIcon(bestX.d.id) or nil)
    pcall(r.ring.SetVertexColor, r.ring, rgb(r.sel and accent() or s.border))
    r.name:SetText(g.name); r.name:SetTextColor(rgb(r.sel and accent() or s.text))
    local rare = ns.IsRareBoss(g.npc)
    r.rare:SetShown(rare)
    local nr, real = #bossRecipes(g.npc), realState(g.npc, zid)
    -- Niveau, et boss d'un seul camp (rouge : l'autre camp seul l'affronte) (BossInfo.lua)
    local bi = ns.BossInfo and ns.BossInfo(g.npc)
    local head = (bi and bi.side and ((ns.BossOtherSide(g.npc) and "|cffff6060" or "|cffffb347") .. ns.BossRank(g.npc) .. "|r · ") or "")
      .. (bi and bi.level and (ns.FrEn("niv. ", "lvl ") .. bi.level .. " · ") or "")
    r.sub:SetText(head .. string.format("%s%d objet%s%s", rare and "Boss rare · " or "", #g.items, #g.items > 1 and "s" or "", ups > 0 and string.format(" · |cff59ff70%d pour toi|r", ups) or "")
      .. (ns:IsSourceBlocked(zid, g.npc) and ns.FrEn(" · |cffff9060écarté|r", " · |cffff9060set aside|r") or "")
      .. (nr > 0 and (" · " .. nr .. (nr > 1 and " recettes" or " recette")) or "") .. (real == "left" and (" · " .. COIN) or ""))
    r.sub:SetTextColor(rgb(s.muted))
    pcall(r.bg.SetColorTexture, r.bg, rgb(r.sel and s.hover or s.row))
    pcall(r.bar.SetColorTexture, r.bar, rgb(accent())); r.bar:SetShown(r.sel)
    r:Show()
  end
  for i = n + 1, #v.bossRows do v.bossRows[i]:Hide() end
  moreHint(v, "left", 0, LW, n, #bosses, (hub.bossOff or 0) + 1)
  end
  -- Bandeau : sur toute la largeur de la page
  local b = v.banner
  b:ClearAllPoints(); b:SetPoint("TOPLEFT", v, "TOPLEFT", 0, 0); b:SetSize(W, 82)
  -- (l'image est derrière toute la page : le bandeau n'a plus la sienne ni de cadre)
  b.art:Hide(); b.shade:Hide()
  edge(b, s.border, 0)
  if not sel then
    rows(0); b:Hide(); v.empty:SetText("Aucun boss connu ici."); v.empty:Show(); v:Show(); return
  end
  local items = {}
  for i, x in ipairs(keep(sel.items)) do items[i] = x end
  table.sort(items, function(a, c)
    local ga, gc = a.wear and a.gain > 0.05, c.wear and c.gain > 0.05
    if ga ~= gc then return ga end
    if ga and a.gain ~= c.gain then return a.gain > c.gain end
    if (a.wear and true or false) ~= (c.wear and true or false) then return a.wear and true or false end
    if (a.d.ilvl or 0) ~= (c.d.ilvl or 0) then return (a.d.ilvl or 0) > (c.d.ilvl or 0) end
    return a.d.id < c.d.id -- (à égalité, toujours le même ordre : sinon les objets changent de place à chaque cran)
  end)
  -- Puis les recettes qu'il peut donner (pas avec « Pour moi » : elles ne t'améliorent pas)
  local recipes = hub.instMine and {} or bossRecipes(sel.npc)
  for _, x in ipairs(recipes) do items[#items + 1] = x end
  -- Et le reste de son butin connu (chemise, cartouchière…)
  if not hub.instMine then
    for _, id in ipairs(ns.BOSS_OTHER_LOOT and ns.BOSS_OTHER_LOOT[sel.npc] or {}) do items[#items + 1] = { d = { id = id, ilvl = 0 }, wear = false, gain = 0, other = true } end
  end
  local top = items[1] or sel.items[1]
  setBossPortrait(b.portrait, sel.npc, top and itemIcon(top.d.id) or nil)
  pcall(b.ring.SetVertexColor, b.ring, rgb(accent()))
  -- (28/12/2026) le boss en 3D : bandeau plus haut, le modèle à gauche à la place du portrait rond
  local stage = rawget(v, "stage")
  if not stage then stage = ns.BossStage(b, true); rawset(v, "stage", stage) end
  local SW, BH = 200, 82
  local big = stage:SetBoss(sel.npc, top and itemIcon(top.d.id) or nil)
  rawset(v, "big3d", big)
  if big then
    -- (28/12/2026, capture : le modèle était petit dans son cadre ; fenêtre basse : bandeau moins haut, la liste garde sa place)
    BH = math.max(150, math.min(216, math.floor(H * 0.3)))
    b:SetSize(W, BH)
    stage:ClearAllPoints(); stage:SetPoint("TOPLEFT", b, "TOPLEFT", 6, -4); stage:SetSize(SW, BH - 8)
  end
  rows(BH + 10)
  b.ring:SetShown(not big); b.portrait:SetShown(not big)
  b.name:ClearAllPoints()
  if big then b.name:SetPoint("TOPLEFT", b, "TOPLEFT", SW + 18, -12) else b.name:SetPoint("TOPLEFT", b.ring, "TOPRIGHT", 12, -10) end
  local t3 = rawget(v, "toggle3d")
  if not t3 then
    t3 = makeButton(b, "3D", 36, 22, function()
      ns.db.boss3d = not ns.Boss3DOn()
      if v.redraw then v.redraw() else ns:ShowHub("instances") end
    end)
    t3.tip = function(tt)
      ns.TrAdd(tt, "Le boss en 3D", 1, 0.82, 0)
      ns.TrAdd(tt, "Glisse pour le tourner, molette pour l'approcher.", 1, 1, 1, true)
      ns.TrAdd(tt, ns.Boss3DOn() and "Clic : revenir au portrait." or "Clic : le montrer en 3D.", 0.6, 0.6, 0.6, true)
    end
    rawset(v, "toggle3d", t3)
  end
  t3:ClearAllPoints(); t3:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", -10, 8)
  t3:SetShown(sel.npc > 0); t3:SetActive(ns.Boss3DOn())
  b.name:SetText(sel.name); b.name:SetTextColor(1, 1, 1)
  pcall(ns.Theme.font, b.name, "bold", big and 24 or 18) -- (bandeau haut : le nom du boss en grand)
  local ups = 0
  for _, x in ipairs(sel.items) do if x.wear and x.gain > 0.05 then ups = ups + 1 end end
  local real = realState(sel.npc, zid)
  local info = ns.BossInfoLine and sel.npc > 0 and ns.BossInfoLine(sel.npc)
  if info and ns.BossOtherSide(sel.npc) then info = "|cffff6060" .. info .. "|r" end
  b.sub:SetText((info and (info .. "  ·  ") or "") .. string.format("%d objet%s%s", #sel.items, #sel.items > 1 and "s" or "", ups > 0 and string.format("  ·  |cff59ff70%d amélioration%s pour toi|r", ups, ups > 1 and "s" or "") or "  ·  rien pour ta spé")
    .. (#recipes > 0 and ("  ·  " .. #recipes .. (#recipes > 1 and " recettes" or " recette")) or "")
    .. (real == "left" and ("  ·  " .. COIN .. " Réal de Terremine : pas encore reçu aujourd'hui") or (real == "got" and "  ·  Réal de Terremine déjà reçu aujourd'hui" or "")))
  b.sub:SetTextColor(0.85, 0.88, 0.92)
  -- (28/12/2026, capture : la ligne passait sous le bouton « Cibler ») bandeau haut : elle va à la ligne avant les boutons
  b.sub:SetJustifyH("LEFT")
  if big then b.sub:SetWidth(math.max(120, W - SW - 18 - 160)); pcall(b.sub.SetWordWrap, b.sub, true)
  else b.sub:SetWidth(0); pcall(b.sub.SetWordWrap, b.sub, false) end
  b:Show()
  -- Cibler ce boss (et le marquer d'un crâne) quand il est près de toi
  local tb = targetButton(v)
  tb:ClearAllPoints()
  if big then tb:SetPoint("TOPRIGHT", b, "TOPRIGHT", -12, -10) else tb:SetPoint("RIGHT", b, "RIGHT", -56, 0) end
  tb.who = sel.npc > 0 and ns.NpcClientName(sel.npc) or false
  tb.tip = markTip("boss")
  tb:SetShown(tb.who ~= false); tb:SetActive(true)
  local mp = markPick(v)
  mp:ClearAllPoints(); mp:SetPoint("RIGHT", tb, "LEFT", -6, 0)
  mp:SetShown(tb.who ~= false); mp:SetActive(true)
  -- Ce qu'il faut savoir du boss (appelé, facultatif, quête…), sous le bandeau
  local bi = sel.npc > 0 and ns.BossInfo and ns.BossInfo(sel.npc)
  local top0 = BH + 20
  -- Ses sorts (numéros de ForeverDungeons, licence MIT) : icône et nom du jeu, infobulle du jeu dans ta langue ; sous le
  -- bandeau, au-dessus du butin
  local spells = sel.npc > 0 and ns.BossAbilities(sel.npc) or {}
  local tx, tw = CX, CW
  local SPW = 196
  local perRow = math.max(1, math.floor(tw / SPW))
  local spellRows = math.ceil(#spells / perRow)
  v.bossDesc = v.bossDesc or text(v, "GameFontHighlight", 12)
  local bd = rawget(b, "desc")
  if not bd then bd = text(b, "GameFontHighlight", 12); bd:SetJustifyH("LEFT"); pcall(bd.SetJustifyV, bd, "TOP"); rawset(b, "desc", bd) end
  bd:Hide()
  if big then
    -- Bandeau haut : la description dans le bandeau, à droite du modèle, coupée à la place qu'il reste
    v.bossDesc:Hide()
    if bi and bi.desc then
      local sh = b.sub:GetStringHeight(); sh = (ns.isNum(sh) and sh > 0) and sh or 14
      local dy = 48 + math.floor(sh) + 10
      bd:ClearAllPoints(); bd:SetPoint("TOPLEFT", b, "TOPLEFT", SW + 18, -dy); bd:SetWidth(W - SW - 18 - 70)
      bd:SetHeight(math.max(14, BH - dy - 10))
      bd:SetText(bi.desc); bd:SetTextColor(0.85, 0.88, 0.92); bd:Show()
    end
  elseif bi and bi.desc then
    v.bossDesc:ClearAllPoints(); v.bossDesc:SetPoint("TOPLEFT", v, "TOPLEFT", CX, -top0); v.bossDesc:SetWidth(CW)
    v.bossDesc:SetJustifyH("LEFT"); v.bossDesc:SetText(bi.desc); v.bossDesc:SetTextColor(rgb(s.muted)); v.bossDesc:Show()
    local dh = v.bossDesc:GetStringHeight(); dh = (ns.isNum(dh) and dh > 0) and dh or 14
    top0 = top0 + math.floor(dh + 10)
  else v.bossDesc:Hide() end
  local abil = rawget(v, "abilIcons") or {}
  rawset(v, "abilIcons", abil)
  if #spells > 0 then head(bk.hSpell, ns.FrEn("TECHNIQUES", "ABILITIES"), CX, top0); top0 = top0 + 24 end
  local sy = top0
  for i, id in ipairs(spells) do
    local a = abil[i]
    if not a then
      a = CreateFrame("Button", nil, v)
      a.t = a:CreateTexture(nil, "ARTWORK"); a.t:SetSize(24, 24); a.t:SetPoint("LEFT"); a.t:SetTexCoord(0.08, 0.92, 0.08, 0.92)
      a.n = text(a, "GameFontHighlightSmall", 12, "medium"); a.n:SetPoint("LEFT", a.t, "RIGHT", 6, 0); a.n:SetPoint("RIGHT", -4, 0)
      a.n:SetJustifyH("LEFT"); pcall(a.n.SetWordWrap, a.n, false)
      a:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        if not pcall(GameTooltip.SetSpellByID, GameTooltip, self.id) then GameTooltip:AddLine("#" .. tostring(self.id)) end
        GameTooltip:Show()
      end)
      a:SetScript("OnLeave", function() GameTooltip:Hide() end)
      abil[i] = a
    end
    a.id = id
    local okT, tex = pcall(C_Spell and C_Spell.GetSpellTexture or GetSpellTexture, id)
    a.t:SetTexture(okT and tex or "Interface\\Icons\\INV_Misc_QuestionMark")
    local okN, nm = pcall(C_Spell and C_Spell.GetSpellName or function() end, id)
    a.n:SetText(okN and type(nm) == "string" and nm or ""); a.n:SetTextColor(rgb(s.text))
    a:SetSize(SPW - 6, 24)
    a:ClearAllPoints(); a:SetPoint("TOPLEFT", v, "TOPLEFT", tx + ((i - 1) % perRow) * SPW, -sy - math.floor((i - 1) / perRow) * 28)
    a:Show()
  end
  for i = #spells + 1, #abil do abil[i]:Hide() end
  if #spells > 0 then top0 = top0 + spellRows * 28 + 10 end
  head(bk.hLoot, ns.FrEn("BUTIN", "LOOT"), CX, top0); top0 = top0 + 24
  -- Butin en deux colonnes
  local gap, chh = 8, 50
  local cw = math.floor((CW - gap) / 2)
  local rowsVis = math.max(1, math.floor((H - top0 + gap) / (chh + gap)))
  local perPage = rowsVis * 2
  v.maxOff.lootOff = math.max(0, math.ceil((#items - perPage) / 2))
  hub.lootOff = math.min(hub.lootOff or 0, v.maxOff.lootOff)
  local first = (hub.lootOff or 0) * 2 + 1
  n = 0
  for i = first, math.min(#items, first + perPage - 1) do
    local x = items[i]
    n = n + 1
    local c = lootCell(v, n)
    local col, row = (n - 1) % 2, math.floor((n - 1) / 2)
    c:ClearAllPoints(); c:SetSize(cw, chh); c:SetPoint("TOPLEFT", v, "TOPLEFT", CX + col * (cw + gap), -top0 - row * (chh + gap))
    fillLoot(c, x, sel.npc)
  end
  for i = n + 1, #v.loot do v.loot[i]:Hide() end
  -- (24/12/2026) nom d'un objet arrivé du jeu : les cases affichées le reprennent (avant, le nom d'attente restait
  -- jusqu'au prochain changement de boss)
  ns._InstLootRefill = function()
    if not v:IsShown() then return end
    for _, c in ipairs(v.loot) do if c:IsShown() and c.x then pcall(fillLoot, c, c.x, c.npc) end end
  end
  moreHint(v, "right", RX, W - RX, n, #items, first)
  -- (28/12/2026, capture : sous trois objets, la page restait vide) la place du boss dans le donjon, sur un petit plan,
  -- quand tout son butin tient au-dessus et que sa place est connue
  local mm = rawget(v, "miniMap")
  local used = top0 + math.ceil(n / 2) * (chh + gap)
  local room = H - used - 30
  local okMap = false
  if v.maxOff.lootOff == 0 and room >= 170 and sel.npc > 0 and ns._InstMiniMap and ns.DungeonPlan(zid) then
    if not mm then
      mm = CreateFrame("Frame", nil, v)
      mm.title = text(v, "GameFontNormal", 12, "bold")
      mm.open = makeButton(v, ns.FrEn("Toute la carte", "Whole map"), 120, 22, function()
        hub.instTab = "map"; resetScroll(); ns:ShowHub("instances")
      end)
      rawset(v, "miniMap", mm)
    end
    mm:ClearAllPoints(); mm:SetPoint("TOPLEFT", v, "TOPLEFT", CX, -used - 30); mm:SetSize(CW, room - PAD)
    okMap = ns._InstMiniMap(mm, zid, bosses, sel.npc)
    if okMap then
      mm.title:ClearAllPoints(); mm.title:SetPoint("TOPLEFT", v, "TOPLEFT", CX, -used - 8)
      mm.title:SetText(ns.FrEn("SA PLACE DANS LE DONJON", "WHERE IT IS IN THE DUNGEON")); mm.title:SetTextColor(rgb(accent())); mm.title:Show()
      mm.open:ClearAllPoints(); mm.open:SetPoint("TOPRIGHT", v, "TOPRIGHT", -PAD, -used - 4); mm.open:Show()
      mm:Show()
    end
  end
  if mm and not okMap then mm:Hide(); mm.title:Hide(); mm.open:Hide() end
  if #items == 0 then v.empty:ClearAllPoints(); v.empty:SetPoint("TOPLEFT", v, "TOPLEFT", RX + 4, -top0 - 6); v.empty:SetText(hub.instMine and "Rien chez ce boss n'améliore ta spé." or "Aucun objet connu."); v.empty:Show() end
  v:Show()
end


-- Outils de la fiche prêtés à la vue « Quêtes » (HubPreparation.lua)
ns._InstParts = { clear = clearInst, more = moreHint, art = setInstArt, back = instBackdrop, panels = instPanels, cell = lootCell, fill = fillLoot, edge = edge, target = targetButton,
  mark = markPick, markTip = markTip }

PAGE_FUNCS.instances = function()
  clearToolbar()
  if hub.instSel then
    -- Fiche d'une instance, façon journal des donjons : onglets Boss / Quêtes / Butin, boss choisi à gauche de son butin
    local zid = hub.instSel
    local info = ns.INSTANCE_INFO[zid]
    local groups = ns:InstanceContent(zid)
    local bosses, quests = {}, {}
    for _, g in ipairs(groups) do if g.kind == "boss" then bosses[#bosses + 1] = g else quests[#quests + 1] = g end end
    hub.pageTitle:SetText(ns.InstanceName(zid))
    local lvl = info and (info[1] == info[2] and tostring(info[1]) or (info[1] .. "-" .. info[2])) or "?"
    local open, when = ns:InstanceOpen(zid)
    if open == false and when then lvl = lvl .. " · " .. ns.OpenDateText(when) end
    local nq = math.max(#quests, (ns:InstanceQuestCount(zid)))
    -- Raid récent : certains boss n'ont pas encore de butin connu (les monstres de l'instance ne sont pas un boss)
    local nb = 0
    for _, g in ipairs(bosses) do if g.npc > 0 then nb = nb + 1 end end -- (-1 : butin d'un boss pas encore connu)
    local all = nb
    for _, r in ipairs(ns.RAIDS or {}) do if r.zid == zid and (r.boss or 0) > all then all = r.boss end end
    -- (à la suite : territoire de l'entrée, instance ajoutée par Forever)
    local terr = territoryText(zid)
    hub.pageSub:SetText(string.format("%s · niveau %s · %d joueurs · %s%s%s. En vert : ce qui t'améliore pour ta spé.%s",
      ns.IsRaidInstance(zid) and "Raid" or "Donjon", lvl, info and info[3] or 5, all .. ns.FrEn(" boss", all == 1 and " boss" or " bosses")
        .. (all > nb and ns.FrEn(", butin connu pour " .. nb, ", loot known for " .. nb) or ""),
      nq > 0 and " · " .. ns.N(nq, "quête", "quêtes") or "", terr and (" · " .. terr) or "",
      ns.IsForeverNew and ns.IsForeverNew(zid) and " Nouveau dans Forever." or ""))
    hub.toolFirst = true
    toolButton(1, "← Retour", 90, function() hub.instSel = false; hub.instBoss = false; resetScroll(); ns:ShowHub("instances") end)
    -- Flèches : l'instance d'avant ou d'après, dans l'ordre de la liste (celle affichée en dernier, sinon par niveau)
    local order = hub.instOrder or {}
    local at
    for i, z in ipairs(order) do if z == zid then at = i end end
    if not at then order = {}; for i, x in ipairs(ns:InstanceList()) do order[i] = x.zid; if x.zid == zid then at = i end end end
    local function go(step)
      local z = at and order[at + step]
      if not z then return end
      hub.instSel = z; hub.instBoss = false; hub.instQuest = false; hub.bossOff, hub.lootOff = 0, 0
      resetScroll(); ns:ShowHub("instances")
    end
    local prevZ, nextZ = at and order[at - 1], at and order[at + 1]
    local prevB = toolButton(2, "‹", 30, function() go(-1) end)
    prevB.tip = prevZ and ("Précédent : " .. ns.InstanceName(prevZ)) or "Premier de la liste"
    if prevB.SetUsable then prevB:SetUsable(prevZ ~= nil) end
    local nextB = toolButton(3, "›", 30, function() go(1) end)
    nextB.tip = nextZ and ("Suivant : " .. ns.InstanceName(nextZ)) or "Dernier de la liste"
    if nextB.SetUsable then nextB:SetUsable(nextZ ~= nil) end
    -- (onglet Quêtes : module FORGEVER_Quetes ; décoché, l'onglet n'est pas là)
    if hub.instTab == "quests" and not ns._DrawInstQuests then hub.instTab = "boss" end
    local tabs = { { "boss", ns.FrEn("Boss", "Bosses") .. " (" .. nb .. ")" } }
    -- (onglet Carte : seulement pour un donjon dont le plan est connu)
    local plan = ns.DungeonPlan and ns.DungeonPlan(zid)
    if plan then tabs[#tabs + 1] = { "map", ns.FrEn("Carte", "Map") } elseif hub.instTab == "map" then hub.instTab = "boss" end
    if ns._DrawInstQuests then tabs[#tabs + 1] = { "quests", "Quêtes (" .. nq .. ")" } end
    tabs[#tabs + 1] = { "loot", "Tout le butin" }
    for i, t in ipairs(tabs) do
      toolButton(i + 3, t[2], 80, function() hub.instTab = t[1]; hub.instBoss = false; hub.instQuest = false; hub.bossOff, hub.lootOff = 0, 0; resetScroll(); ns:ShowHub("instances") end, hub.instTab == t[1], "seg")
    end
    if hub.instTab == "map" then -- (rien à filtrer sur le plan)
    elseif hub.instTab ~= "quests" then
      ns._ToolCheck(#tabs + 4, "Pour moi", hub.instMine, function() hub.instMine = not hub.instMine; ns:ShowHub("instances") end).tip = "Seulement les objets qui améliorent ta spé"
    elseif ns.PrepGuide and #ns:DungeonPrep(zid).take > 0 then
      local on = ns:PrepGuiding() == zid
      ns._ToolCheck(#tabs + 4, "Me guider", on, function() ns:PrepGuide(not on and zid or false, not on); ns:ShowHub("instances") end).tip = "Pose un repère sur la carte à la quête la plus proche, puis passe seul à la suivante dès que tu l'as prise"
    end
    -- Groupe : partager les quêtes de ce donjon (même avant d'y entrer), les écrire dans la discussion du groupe, ou
    -- chercher un groupe pour ce donjon dans la recherche de groupe du jeu
    local nextTool = #tabs + 5
    local grouped = IsInGroup and IsInGroup()
    local gEntries = {}
    if hub.instTab == "quests" and grouped and ns.OpenQuestShare and not (IsInRaid and IsInRaid()) then gEntries[#gEntries + 1] = { "share", ns.Tr("Partager les quêtes") } end
    if hub.instTab == "quests" and grouped and ns.QuestsChatLine then gEntries[#gEntries + 1] = { "chat", ns.Tr("Écrire les quêtes dans la discussion") } end
    if not grouped and ns.GroupActivitiesOf and #ns.GroupActivitiesOf(zid) > 0 then gEntries[#gEntries + 1] = { "lfg", ns.Tr("Chercher un groupe") } end
    if #gEntries > 0 then
      ns._ToolMenu(nextTool, ns.Tr("Groupe"), gEntries, function(v)
        if v == "share" then ns.OpenQuestShare(zid)
        elseif v == "chat" then ns.OpenChat(ns.QuestsChatLine(zid))
        elseif v == "lfg" then ns.SearchGroupFor(zid) end
      end).tip = "Partager ou écrire les quêtes de ce donjon à ton groupe ; sans groupe, en chercher un pour ce donjon"
      nextTool = nextTool + 1
    end
    -- Quêtes des autres classes (avec celles de l'autre camp, déjà montrées à part)
    if hub.instTab == "quests" then
      ns._ToolCheck(nextTool, "Toutes les classes", ns.db.questAllClasses, function() ns.db.questAllClasses = not ns.db.questAllClasses or nil; ns:ShowHub("instances") end).tip =
        "Montre aussi les quêtes de classe des autres classes, dans « Pas pour ce personnage »"
      nextTool = nextTool + 1
    end
    -- Liens (30/12/2026, demande lue chez des joueurs : « des liens pour les objets, les donjons… ») : l'adresse du
    -- donjon, et celle du boss ou de la quête choisie, à copier. Une aile : la page de son donjon.
    toolButton(nextTool, ns.FrEn("Liens", "Links"), 64, function()
      local list = { { "zone", ns.WingParent(zid), ns.InstanceName(zid) } }
      if hub.instTab == "quests" then
        if ns.isNum(hub.instQuest) then list[#list + 1] = { "quest", hub.instQuest, ns.QuestTitle and ns.QuestTitle(hub.instQuest) or nil } end
      elseif ns.isNum(hub.instBoss) and hub.instBoss > 0 then list[#list + 1] = { "npc", hub.instBoss, ns.NpcClientName and ns.NpcClientName(hub.instBoss) or nil } end
      ns:ShowWebLinks(list, ns.InstanceName(zid))
    end).tip = "L'adresse de ce donjon sur le web, et celle du boss ou de la quête choisie, à copier"
    nextTool = nextTool + 1
    -- Clé de l'instance : survol pour savoir comment l'avoir, clic pour voir l'objet
    local keys = ns:DungeonKeys(zid)
    if #keys > 0 then
      local need = false
      for _, k in ipairs(keys) do if k.need then need = true end end
      toolButton(nextTool, need and "Clé obligatoire" or "Clé", need and 120 or 60, function(self)
        -- Clic : l'objet lui-même, sous le bouton
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        pcall(GameTooltip.SetHyperlink, GameTooltip, "item:" .. keys[1].item)
        GameTooltip:Show()
      end).tip = function(tt) ns._InstKeyTip(tt, zid) end
    end
    local function keep(items)
      if not hub.instMine or hub.instTab == "quests" then return items end
      local f = {}
      for _, x in ipairs(items) do if x.wear and x.gain > 0.05 then f[#f + 1] = x end end
      return f
    end
    local list = {}
    if hub.instTab == "quests" then
      hub.scroll:Hide()
      ns._HideRows()
      hub.instView = hub.instView or buildInstView(hub)
      local say = ns._DrawInstQuests(hub.instView, zid, keep)
      if say and open ~= false then hub.pageSub:SetText(say) end -- (pas encore ouvert : sa date reste)
      return
    elseif hub.instTab == "map" then
      hub.scroll:Hide()
      ns._HideRows()
      hub.instView = hub.instView or buildInstView(hub)
      ns._DrawInstMap(hub.instView, zid, bosses)
      return
    elseif hub.instTab == "loot" then
      -- Une ligne par objet : s'il tombe sur plusieurs boss, leur nombre (leurs noms au survol)
      local all, byId = {}, {}
      for _, g in ipairs(groups) do
        for _, x in ipairs(keep(g.items)) do
          local y = byId[x.d.id]
          if not y then
            y = { d = x.d, wear = x.wear, gain = x.gain, pct = x.pct, names = {}, boss = true }
            byId[x.d.id] = y; all[#all + 1] = y
          end
          y.names[#y.names + 1] = g.name
          y.boss = y.boss and g.kind == "boss" and ns.NpcName(g.npc) ~= nil
        end
      end
      for _, y in ipairs(all) do
        y.from = #y.names == 1 and y.names[1] or y.boss and #y.names .. " boss" or ns.FrEn(#y.names .. " sources", #y.names .. " sources")
      end
      table.sort(all, function(a, b)
        if a.wear ~= b.wear then return a.wear end
        if a.gain ~= b.gain then return a.gain > b.gain end
        if a.d.ilvl ~= b.d.ilvl then return a.d.ilvl > b.d.ilvl end
        if a.d.id ~= b.d.id then return a.d.id < b.d.id end
        return a.from < b.from
      end)
      for i, x in ipairs(all) do
        if i > 200 then break end
        itemEntries(list, { x }, 1, x.from .. " · ")
        if #x.names > 1 then
          local e = list[#list]
          e.tipLines = e.tipLines or {}
          table.insert(e.tipLines, 1, ns.FrEn("Vient de : ", "From: ") .. table.concat(x.names, ", "))
        end
      end
    else
      hub.scroll:Hide()
      ns._HideRows()
      hub.instView = hub.instView or buildInstView(hub)
      drawInstBosses(hub.instView, zid, bosses, keep)
      return
    end
    showRows(list, hub.instMine and "Rien ici n'améliore ta spé." or "Aucun objet connu ici.")
    -- (28/12/2026) « Tout le butin » : la même image du donjon derrière la liste (cachée par ns._HideViews)
    local sc = hub.scroll
    if not rawget(hub, "scrollArt") then
      rawset(hub, "scrollArt", sc:CreateTexture(nil, "BACKGROUND", nil, -8))
      rawset(hub, "scrollVeil", sc:CreateTexture(nil, "BACKGROUND", nil, -7)); hub.scrollVeil:SetAllPoints(hub.scrollArt)
    end
    local sw, sh = sc:GetWidth(), sc:GetHeight()
    if not (ns.isNum(sw) and sw > 100) then sw = BODY_W end
    if not (ns.isNum(sh) and sh > 100) then sh = 440 end
    hub.scrollArt:ClearAllPoints(); hub.scrollArt:SetPoint("TOPLEFT", sc, "TOPLEFT", 0, 0); hub.scrollArt:SetSize(sw, sh)
    setInstArt(hub.scrollArt, zid, sw, sh, true); hub.scrollArt:Show()
    pcall(hub.scrollVeil.SetColorTexture, hub.scrollVeil, 0.02, 0.03, 0.07, 0.8); hub.scrollVeil:Show()
    return
  end
  hub.pageTitle:SetText("Donjons et raids")
  hub.pageSub:SetText("Clique sur un donjon : ses boss, leur butin et les quêtes à prendre avant d'entrer.")
  local filters = { { "level", "À mon niveau", "à mon niveau" }, { "all", "Tous", "tous" }, { "d", "Donjons", "donjons" }, { "r", "Raids", "raids" }, { "soon", "À venir", "à venir" } }
  ns._ToolChoice(1, "Afficher", filters, hub.instFilter, function(v) hub.instFilter = v; hub.instOff = 0; resetScroll(); ns:ShowHub("instances") end)
  -- (sans choix de ta part : à ton niveau, le plus utile d'abord ; ailleurs, par niveau)
  local def = hub.instFilter == "level" and "best" or "level"
  local sorts = { { "best", "Le plus utile", "le plus utile d'abord" }, { "level", "Par niveau", "par niveau" }, { "high", "Plus hauts d'abord", "plus hauts d'abord" }, { "name", "Par nom", "par nom" },
    { "zone", "Par zone", "par zone" }, { "quests", "Quêtes à faire", "quêtes à faire d'abord" }, { "ups", "Améliorations", "améliorations d'abord" },
    { "perso", "Mon ordre", "dans ton ordre (clic droit sur un donjon pour le déplacer)" } }
  ns._ToolChoice(2, "Trier", sorts, hub.instSort or def, function(v) hub.instSort = v ~= def and v or false; hub.instOff = 0; resetScroll(); ns:ShowHub("instances") end)
  -- Vue : cartes illustrées ou liste compacte (gardée d'une session à l'autre)
  local layout = ns.db and ns.db.instLayout == "list" and "list" or "cards"
  ns._ToolChoice(3, "Vue", { { "cards", "Cartes", "cartes" }, { "list", "Liste", "liste" } }, layout, function(v)
    if ns.db then ns.db.instLayout = v ~= "cards" and v or nil end
    hub.instOff = 0; resetScroll(); ns:ShowHub("instances")
  end)
  local lvl = UnitLevel("player") or 60
  local list, cards = {}, {}
  local q = hub.query and ns.Fold(hub.query) or ""
  local index = q ~= "" and ns:InstanceIndex() or nil
  -- Tranches masquées par le joueur (clic droit sur leur titre) : absentes, sauf pendant une recherche
  local hiddenSet, hiddenSeen = q == "" and hiddenBands() or {}, {}
  local hiddenZ, hiddenZN = q == "" and bandState("instHiddenZ") or {}, 0 -- (donjons masqués un par un, clic droit)
  for _, x in ipairs(ns:InstanceList()) do
    local keep
    if hub.instFilter == "level" then keep = x.open and lvl >= x.min - 3 and lvl <= x.max + 3
    elseif hub.instFilter == "all" then keep = true
    elseif hub.instFilter == "d" then keep = not x.raid
    elseif hub.instFilter == "r" then keep = x.raid
    else keep = not x.open end
    x.bossHit = nil
    if keep and q ~= "" and not ns.Fold(x.name):find(q, 1, true) then
      local map = ns.InstanceEntrance(x.zid) -- (aussi par la zone de l'entrée : « tirisfal », « feralas »…)
      keep = map and ns.Fold(ns._MapName(map) or ""):find(q, 1, true) and true or false
      -- … et par le nom d'un de ses boss : la fiche s'ouvrira sur lui
      if not keep then
        local z = index and index[x.zid]
        for npc in pairs(z and z.bosses or {}) do
          local bn = npc > 0 and ns.NpcName(npc)
          if bn and ns.Fold(bn):find(q, 1, true) then x.bossHit = npc; keep = true; break end
        end
      end
    end
    local band = keep and bandOf(x)
    if band and hiddenSet[band] then keep = false; hiddenSeen[band] = true end
    if keep and hiddenZ[x.zid] then keep = false; hiddenZN = hiddenZN + 1 end
    if keep then list[#list + 1] = instanceEntry(x); cards[#cards + 1] = x end
  end
  local hiddenN = hiddenZN
  for _ in pairs(hiddenSeen) do hiddenN = hiddenN + 1 end
  -- Tri : par niveau (celui de la liste), à l'envers, par nom, par zone de l'entrée, par quêtes encore à faire pour ton
  -- camp, ou ce qui t'améliore le plus d'abord. À égalité, l'ordre par niveau.
  local sort = hub.instSort or def
  local rank = {}
  for i, x in ipairs(cards) do rank[x] = i end
  local function byLevel(a, b) return rank[a] < rank[b] end
  if sort == "high" then
    local r = {}
    for i = #cards, 1, -1 do r[#r + 1] = cards[i] end
    cards = r
  elseif sort == "name" then table.sort(cards, function(a, b) return ns.Fold(a.name) < ns.Fold(b.name) end)
  elseif sort == "zone" then
    -- Instance sans entrée connue (raid pas encore placé) : à la fin
    local zone = {}
    for _, x in ipairs(cards) do local map = ns.InstanceEntrance(x.zid); zone[x] = map and ns.Fold(ns._MapName(map) or "") or "\255" end
    table.sort(cards, function(a, b) if zone[a] ~= zone[b] then return zone[a] < zone[b] end return byLevel(a, b) end)
  elseif sort == "quests" then
    -- Quêtes de ton camp pas encore rendues ; sans aucune quête : à la fin
    local left = {}
    for _, x in ipairs(cards) do local qn, qd = ns:InstanceQuestCount(x.zid); left[x] = qn > 0 and (qn - qd) or -1 end
    table.sort(cards, function(a, b) if left[a] ~= left[b] then return left[a] > left[b] end return byLevel(a, b) end)
  elseif sort == "perso" then
    -- Ordre du joueur (clic droit : avancer, reculer) ; un donjon jamais déplacé garde sa place par niveau, après
    local pos = ns.db and ns.db.instPos or {}
    table.sort(cards, function(a, b)
      local pa, pb = pos[a.zid] or (1000 + rank[a]), pos[b.zid] or (1000 + rank[b])
      if pa ~= pb then return pa < pb end
      return byLevel(a, b)
    end)
  elseif sort == "best" then
    -- Donjons puis raids ; dans chacun : ce qui est faisable maintenant, tes souhaits, tes améliorations, tes quêtes
    local st, left = ns._InstStates(cards), {}
    for _, x in ipairs(cards) do local qn, qd = ns:InstanceQuestCount(x.zid); left[x] = qn - qd end
    local function free(x) local e = st[x.zid]; return x.open and not e.save and not e.noAccess end
    table.sort(cards, function(a, b)
      if a.raid ~= b.raid then return not a.raid end
      if free(a) ~= free(b) then return free(a) end
      if st[a.zid].wish ~= st[b.zid].wish then return st[a.zid].wish > st[b.zid].wish end
      if a.ups ~= b.ups then return a.ups > b.ups end
      if left[a] ~= left[b] then return left[a] > left[b] end
      return byLevel(a, b)
    end)
  elseif sort == "ups" then
    table.sort(cards, function(a, b)
      if a.ups ~= b.ups then return a.ups > b.ups end
      if a.best ~= b.best then return a.best > b.best end
      return a.min < b.min
    end)
  end
  -- Ordre retenu pour les flèches de la fiche (précédent, suivant)
  hub.instOrder = {}
  for i, x in ipairs(cards) do hub.instOrder[i] = x.zid end
  if #cards > 0 or hiddenN > 0 then
    hub.scroll:Hide()
    ns._HideRows()
    hub.instView = hub.instView or buildInstView(hub)
    -- Bandes de niveau repliables : liste par niveau, plusieurs bandes possibles (pas « à mon niveau »)
    drawInstCards(hub.instView, cards, (sort == "level" or sort == "high") and hub.instFilter ~= "level" and hub.instFilter ~= "soon" and q == "" or sort == "best" and q == "" and "kind", hiddenN, layout == "list")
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
  hub.pageSub:SetText(ns.FrEn("Objets que ta classe pourra porter, déjà dans les fichiers du jeu mais pas encore ouverts d'après la base WoWSims Forever ; ils peuvent changer d'ici là.",
    "Items your class will be able to wear, already in the game files but not open yet according to the WoWSims Forever database; they may change before then."))
  ns._ToolCheck(1, "Pour moi", hub.upMine, function() hub.upMine = not hub.upMine; resetScroll(); ns:ShowHub("upcoming") end).tip = "Seulement les objets qui améliorent ta spé"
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
        local e = { id = x.d.id, sub = levelText(x.d) .. " · " .. ns:SourceText(x.d) }
        if x.gain > 0.05 then
          e.right, e.rightColor, e.right2, e.pct = string.format("+%.1f", x.gain), { 0.12, 1, 0.2 }, string.format("+%.0f %%", x.pct), x.pct
        end
        list[#list + 1] = e
      end
    end
  end
  local nItems, up, best, first = 0, 0, 0, nil
  for _, x in ipairs(ns:UpcomingItems()) do
    nItems = nItems + 1
    if x.gain > 0.05 then up = up + 1; best = math.max(best, x.pct or 0) end
    if x.d.date ~= ns.LATER_DATE and (not first or x.d.date < first) then first = x.d.date end
  end
  if #list > 0 then
    ns._Hero({ icon = "Interface\\Icons\\INV_Misc_PocketWatch_02", over = ns.FrEn("Prochaine ouverture", "Next opening"), title = first and ns.OpenDateText(first) or ns.FrEn("Date pas encore annoncée", "Date not announced yet"),
      line = ns.FrEn("Garde tes marques et ton or pour ce qui t'améliore vraiment", "Save your marks and gold for real upgrades"),
      stats = { { nItems, ns.FrEn("objets à venir pour toi", "items coming for you"), nil, ns.FrEn("objet à venir pour toi", "item coming for you") }, { up, ns.FrEn("t'améliorent", "upgrades"), up > 0 and { 0.35, 1, 0.45 } or nil }, { best > 0 and string.format("+%.0f %%", best) or "—", ns.FrEn("le meilleur gain", "biggest upgrade") } },
      rows = ns._HeroRows(list, function(d) return (d.pct or 0) > 0 end) })
  end
  showRows(list, "Rien d'annoncé qui t'améliore pour l'instant.")
end

---------------------------------------------------------------------------
-- Sacs et banques de tous tes personnages ; la banque de chacun par type, case par case comme en jeu, ou en liste.
-- La page s'ouvre sur ta banque ; plus d'historique des dépôts et retraits (retiré le 09/12/2026 : peu utile).
-- Rien de cela n'est partagé : tout reste sur ton ordinateur.
---------------------------------------------------------------------------
local BANK_ICON = "Interface\\Icons\\INV_Misc_Bag_10_Blue"
local PRIVATE = "Gardée sur ton ordinateur, jamais partagée avec les autres joueurs."
local function myCharKey() return ns.charKey or ((UnitName("player") or "?") .. "-" .. (GetRealmName and GetRealmName() or "?")) end
-- Vue de la banque retenue : par type (par défaut), comme en jeu (quadrillage des onglets) ou en liste par type
local function bankView()
  local v = ns.db and ns.db.pbLayout
  return (v == "list" or v == "grid") and v or "type"
end
-- Vue de la page : la banque (par défaut) ou la liste des personnages
local function bagsView()
  local v = hub.bagView
  if v ~= "type" and v ~= "grid" and v ~= "list" and v ~= "chars" then v = bankView() end
  return v
end
-- Personnage dont la banque est montrée : le tien, ou celui choisi parmi ceux dont la banque est connue
local function bankWho()
  local me, list = myCharKey(), {}
  for who, r in pairs(ns:Inventories()) do if r.bankLayout or r.bagLayout or who == me then list[#list + 1] = who end end
  table.sort(list, function(x, y) if (x == me) ~= (y == me) then return x == me end return x < y end)
  local who = me
  for _, w in ipairs(list) do if w == hub.pbWho then who = w end end
  return who, list
end
local function notSeenText(who)
  return (who == myCharKey() and "Ta banque" or ("La banque de " .. ns.ShortName(who)))
    .. " n'est pas encore connue case par case : ouvre-la une fois chez un banquier, l'addon la garde ensuite en mémoire."
end
local BANK_SRC = { tabKey = "pbTab", noWho = true, noLog = true }

local function charsList()
  hub.pageSub:SetText("Clique sur un personnage pour ouvrir sa banque. Tape un nom d'objet dans la recherche : tu sauras qui l'a.")
  local list = {}
  local chars = {}
  for who, r in pairs(ns:Inventories()) do chars[#chars + 1] = { who = who, r = r } end
  table.sort(chars, function(a, b) return (a.r.money or 0) > (b.r.money or 0) end)
  local totalMoney = 0
  for _, c in ipairs(chars) do totalMoney = totalMoney + (c.r.money or 0) end
  list[#list + 1] = { header = "Personnages", count = #chars }
  local free, banks, tight = 0, 0, {}
  for _, c in ipairs(chars) do
    local r = c.r
    free = free + (tonumber(r.free) or 0)
    if r.bankSize then banks = banks + 1 end
    if (tonumber(r.size) or 0) > 0 and (tonumber(r.free) or 0) <= 8 then
      tight[#tight + 1] = { _f = r.free or 0, icon = classIcon(r.class), title = ns.ShortName(c.who), sub = ns.FrEn("Sacs presque pleins", "Bags almost full"), right = ns.N(r.free or 0, ns.FrEn("place", "slot"), ns.FrEn("places", "slots")), color = { 1, 0.65, 0.3 },
        tip = "Clic : ses sacs", go = r.bagLayout and function() hub.pbWho, hub.pbWhat = c.who, "bags"; hub.bagView = bankView(); resetScroll(); ns:ShowHub("bags") end or nil }
    end
  end
  table.sort(tight, function(a, b) if a._f ~= b._f then return a._f < b._f end return a.title < b.title end)
  ns._Hero({ icon = "Interface\\Icons\\INV_Misc_Coin_01", over = ns.FrEn("L'or de tous tes personnages", "The gold of all your characters"), title = ns.MoneyText(totalMoney),
    line = chars[1] and ns.FrEn("Le plus riche : ", "The richest: ") .. ns.ShortName(chars[1].who) or "",
    stats = { { #chars, ns.FrEn("personnages connus", "known characters"), nil, ns.FrEn("personnage connu", "known character") }, { free, ns.FrEn("places libres dans les sacs", "free bag slots"), nil, ns.FrEn("place libre dans les sacs", "free bag slot") }, { banks .. " / " .. #chars, ns.FrEn("banques déjà vues", "banks already seen") } },
    head = ns.FrEn("À vider bientôt", "To empty soon"), rows = tight, none = ns.FrEn("Tout le monde a de la place dans ses sacs.", "Everyone has room in their bags.") })
  for _, c in ipairs(chars) do
    local r, who = c.r, c.who
    list[#list + 1] = { key = "char:" .. who, rawTitle = true, title = ns.ShortName(who), titleColor = classColor(r.class), icon = classIcon(r.class), quality = 1,
      sub = string.format("Sacs : %d / %d libres%s", r.free or 0, r.size or 0,
        r.bankSize and string.format(" · banque : %d / %d libres (vue le %s)", r.bankFree or 0, r.bankSize, date(ns.FrEn("%d/%m", "%m/%d"), r.bankT or 0)) or " · banque : pas encore vue"),
      right = ns.MoneyText(r.money or 0), right2 = r.t and ("vu le " .. date(ns.FrEn("%d/%m %H:%M", "%m/%d %H:%M"), r.t)) or "",
      tip = (r.bankLayout and "Clic : sa banque, case par case" or "")
        .. (who ~= myCharKey() and ((r.bankLayout and "\n" or "") .. "Clic droit : l'oublier") or ""),
      onClick = r.bankLayout and function() hub.pbWho, hub.pbWhat = who, "bank"; hub.bagView = bankView(); resetScroll(); ns:ShowHub("bags") end or nil,
      onRightClick = who ~= myCharKey() and function() ns.ForgetCharacter(who) end or nil }
  end
  local q = hub.query or ""
  if q ~= "" then
    local found = ns:SearchInventories(q)
    list[#list + 1] = { header = "Objets trouvés", count = #found }
    for i, x in ipairs(found) do
      if i > 150 then break end
      local parts = {}
      for _, c in ipairs(ns:ItemCounts(x.id)) do
        parts[#parts + 1] = ns.ShortName(c.who) .. " " .. (c.bags + c.bank + c.worn + (c.ah or 0) + (c.mail or 0))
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

-- Chez le banquier, au courrier ou chez un marchand : les objets cherchés, déplacés d'un clic (Bags.lua)
local function transferButtons(i, q)
  local place = q ~= "" and ns.TransferPlace and ns.TransferPlace()
  if not place then return end
  local function button(k, label, from)
    local n = #ns:MatchingSlots(place == "merchant" and "sell" or from, q)
    local b = toolButton(k, label .. " (" .. n .. ")", 150, function() ns:MoveMatching(from, q) end)
    b.tip = "Les objets qui correspondent à la recherche, quelques-uns à la fois, comme un clic droit sur chacun."
    if n == 0 then b:SetUsable(false) end
  end
  if place == "bank" then button(i, "Déposer à la banque", "bags"); button(i + 1, "Retirer de la banque", "bank")
  elseif place == "mail" then button(i, "Joindre au courrier", "bags")
  else button(i, "Vendre", "sell") end
end

PAGE_FUNCS.bags = function()
  clearToolbar()
  hub.pageTitle:SetText("Sacs et banque")
  pcall(ns.ScanInventory, ns)
  local view = bagsView()
  local onBank = view ~= "chars"
  -- Une liste : la banque d'un personnage (la tienne d'abord), ou tous tes personnages ; une autre : le rangement
  local who, chars = bankWho()
  -- Rien choisi et banque jamais ouverte : tes sacs, que l'addon connaît déjà, plutôt qu'une page vide (25/12/2026)
  local rw0 = ns:Inventories()[who]
  local bagsOf = hub.pbWhat == "bags" or (not hub.pbWhat and rw0 ~= nil and not rw0.bankLayout and rw0.bagLayout ~= nil)
  local choices = {}
  for _, w in ipairs(chars) do
    choices[#choices + 1] = { w, "Banque de " .. ns.ShortName(w), "banque de " .. ns.ShortName(w) }
    local rw = ns:Inventories()[w]
    if rw and (rw.bagLayout or w == myCharKey()) then choices[#choices + 1] = { "bags:" .. w, "Sacs de " .. ns.ShortName(w), "sacs de " .. ns.ShortName(w) } end
  end
  choices[#choices + 1] = { "*", "Or et place de mes personnages", "or et place" }
  ns._ToolChoice(1, "Afficher", choices, onBank and ((bagsOf and "bags:" or "") .. who) or "*", function(v)
    if v == "*" then hub.bagView = "chars"
    else
      local b = v:match("^bags:(.+)$")
      hub.pbWho, hub.pbTab, hub.pbWhat = b or v, 1, b and "bags" or "bank"
      hub.bagView = onBank and view or bankView()
    end
    resetScroll(); ns:ShowHub("bags")
  end)
  -- (enchanteur : un clic par objet, ConfortDesenchant.lua)
  -- (quatre boutons au plus sur la ligne : chez le banquier avec une recherche tapée, « Déposer » et « Retirer » prennent
  -- deux places, « Désenchanter » laisse alors la sienne ; il reste dans le sac et par /wfo désenchanter. 24/12/2026)
  local twoMoves = view ~= "chars" and (hub.query or "") ~= "" and ns.Fold(hub.query) ~= "" and ns.TransferPlace and ns.TransferPlace() == "bank"
  local deButton = ns:CanDisenchant() and not twoMoves
  if deButton then toolButton(view == "chars" and 2 or 3, "Désenchanter", 130, function() ns:DisenchantToggle(true) end).tip = "Une petite fenêtre prépare chaque objet : un clic, et il part" end
  if view == "chars" then charsList() return end
  local r = ns:Inventories()[who] or {}
  local name = ns.ShortName(who)
  local q = hub.query and ns.Fold(hub.query) or ""
  ns._ToolChoice(2, "Rangement", { { "type", "Comme le sac", "comme le sac" }, { "grid", "Comme en jeu", "comme en jeu" }, { "list", "Liste", "liste" } }, view, function(v)
    hub.bagView = v
    if ns.db then ns.db.pbLayout = (v ~= "type") and v or nil end
    resetScroll(); ns:ShowHub("bags")
  end)
  transferButtons(deButton and 4 or 3, q)
  -- Sacs d'un personnage : les mêmes vues que la banque
  if bagsOf then
    if who == myCharKey() then pcall(ns.ScanInventory, ns); r = ns:Inventories()[who] or r end
    local titleB = "Sacs de " .. name
    hub.pageSub:SetText(titleB .. ", " .. (r.t and ("vus le " .. date(ns.FrEn("%d/%m à %H:%M", "%m/%d at %H:%M"), r.t)) or "pas encore vus") .. ". "
      .. ns.FrEn("Gardés sur ton ordinateur, jamais partagés avec les autres joueurs.", "Kept on your computer, never shared with other players."))
    local none = ns.FrEn("Les sacs de " .. name .. " seront connus à sa prochaine connexion.", name .. "'s bags will be known at their next login.")
    local empty = q ~= "" and "Aucun objet de ces sacs ne correspond à la recherche." or "Sacs vides."
    if not r.bagLayout then showRows({}, none) return end
    if view == "type" then ns.ShowBankByType(r.bagLayout, q, empty) return end
    if view == "grid" then
      BANK_SRC.title, BANK_SRC.notSeen = titleB, none
      BANK_SRC.refresh = function()
        local r2 = ns:Inventories()[who] or {}
        ns.ShowItemGrid({ layout = r2.bagLayout }, hub.query and ns.Fold(hub.query) or "", BANK_SRC)
      end
      ns.ShowItemGrid({ layout = r.bagLayout }, q, BANK_SRC)
      return
    end
    local list = { { title = titleB, quality = 1, icon = "Interface\\Icons\\INV_Misc_Bag_08", right = (r.size or 0) - (r.free or 0) .. "/" .. (r.size or 0) .. " cases" } }
    ns.BankTypeRows(r.bagLayout, q, list)
    showRows(list, empty)
    return
  end
  local seen = r.bankT and r.bankLayout and ("vue le " .. date(ns.FrEn("%d/%m à %H:%M", "%m/%d at %H:%M"), r.bankT)) or "pas encore vue"
  hub.pageSub:SetText("Banque de " .. name .. ", " .. seen .. ". " .. PRIVATE)
  -- Comme le sac : tous les onglets réunis, dans les rubriques du sac (HubBank.lua)
  if view == "type" then
    if not r.bankLayout then showRows({}, notSeenText(who)) return end
    ns.ShowBankByType(r.bankLayout, q, q ~= "" and "Aucun objet de cette banque ne correspond à la recherche." or "Banque vide.")
    return
  end
  if view == "grid" then
    BANK_SRC.title = "Banque de " .. name
    BANK_SRC.notSeen = notSeenText(who)
    BANK_SRC.refresh = function()
      local r2 = ns:Inventories()[who] or {}
      ns.ShowItemGrid({ layout = r2.bankLayout }, hub.query and ns.Fold(hub.query) or "", BANK_SRC)
    end
    ns.ShowItemGrid({ layout = r.bankLayout }, q, BANK_SRC)
    return
  end
  local list = {}
  if r.bankLayout then
    list[#list + 1] = { title = "Banque de " .. name, quality = 1, icon = BANK_ICON, sub = "Vue le " .. date(ns.FrEn("%d/%m à %H:%M", "%m/%d at %H:%M"), r.bankT or 0),
      tip = PRIVATE, right = r.bankSize and ((r.bankSize - (r.bankFree or 0)) .. "/" .. r.bankSize .. " cases") or nil }
    ns.BankTypeRows(r.bankLayout, q, list)
  end
  showRows(list, r.bankLayout and (q ~= "" and "Aucun objet de cette banque ne correspond à la recherche." or "Banque vide.") or notSeenText(who))
end
end)
