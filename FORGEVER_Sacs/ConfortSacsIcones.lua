local ADDON, ns = "FORGEVER", FORGEVER_NS

-- Confort, sacs du jeu (12/12/2026, pour se passer de Baganator) : niveau d'objet sur les armes et armures, camelote en
-- noir et blanc, teinte rouge sur ce que tu ne peux pas utiliser, objets sans intérêt assombris chez le PNJ ouvert (marchand : ce qui ne se vend pas ;
-- hôtel des ventes, courrier, échange : ce qui est lié), objets identiques qui clignotent avec Alt (le tri à l'ouverture
-- a été retiré le 19/12/2026 : « le tri automatique est inutile », il bloquait le jeu une seconde) ; ajoutés le même jour : cadre bleu des objets d'un ensemble, « LqE » / « LqU » sur ce qui n'est pas
-- encore lié, et les mêmes repères sur les cases de la banque. Idées tirées de la page publique de Baganator et des
-- réglages du joueur ; code propre à FORGEVER.
-- Les fenêtres du jeu ne sont pas modifiées : nos textures et textes sont posés dessus et gardés à part (table faible),
-- rien n'est écrit dans les données des boutons.

ns.ConfortDefine("sacs", "Icônes des sacs", {
  { key = "bagView", label = "Sacs rangés par usage", desc = "Une seule fenêtre pour tous tes sacs, rangée par usage : pierre de foyer, équipement, munitions, métiers, marques d'honneur, inutile… Le prix de revente s'affiche sur l'inutile, l'artisanat et les objets liés quand équipés.", def = false },
  { key = "bankView", parent = "bagView", label = "La banque rangée comme le sac", desc = "À la banque, tous tes onglets réunis avec les mêmes rubriques que ton sac. Seul l'affichage change, rien n'est déplacé.", def = true },
  { key = "bagStack", parent = "bagView", label = "Piles identiques réunies", desc = "Une seule case par objet, avec le nombre total : tes piles de flèches tiennent en une case.", def = true },
  { key = "bagGoals", parent = "bagView", label = "Ce que demandent tes objectifs, avec les quêtes", desc = "Dans le sac et à la banque : ce qu'un objectif suivi réclame rejoint « Quêtes » (un tubercule de navetille pour un arcanum, par exemple). Les tissus et minerais ordinaires restent dans l'artisanat.", def = true },
  { key = "bagSets", parent = "bagView", label = "Équipement rangé par ensemble", desc = "Dans le sac et à la banque : une rubrique par palier (T0, T0.5, T1, T2…), PvP compris, juste avant ton équipement. Les autres pièces d'ensemble vont dans « Autres ensembles ». Avec « Rubriques à ta façon », lâche une pièce sur le titre d'un palier pour l'y ranger toi-même.", def = false },
  { key = "bagSectionsEdit", parent = "bagView", label = "Rubriques à ta façon", desc = "Dans le sac et à la banque : glisse le titre d'une rubrique pour la déplacer, lâche un objet dans une rubrique du sac, ou sur un titre, pour qu'il y soit toujours rangé. Une rubrique à toi vide se montre quand tu tiens un objet. Clic droit sur un titre : cacher une rubrique ou créer la tienne. Un clic sur le titre d'une rubrique à toi met l'équipement rangé dedans, un autre remet celui d'avant. Retenu pour chaque personnage.", def = false },
  { key = "bagFreeOne", parent = "bagView", label = "Places libres en une seule case", desc = "Leur nombre est écrit dessus. Tu peux y lâcher un objet comme dans une place libre.", def = false },
  { key = "bagLowMoney", parent = "bagView", label = "Marques de champ de bataille et monnaies en bas du sac", desc = "Tes marques de champ de bataille quittent les cases du sac : leur nombre s'affiche en bas, celles du courrier comprises, avec l'honneur, les Réaux et tes autres monnaies. Un clic sur une marque les remontre dans le sac.", def = false },
  { key = "bagLowPick", parent = "bagLowMoney", kind = "action", button = "Choisir…", label = "Monnaies et marques affichées", desc = "Coche celles que tu veux voir en bas du sac. Un clic droit sur l'une d'elles, en bas du sac, la retire aussi.",
    run = function(self) if ns.BagLowMenu then ns.BagLowMenu(self) end end },
  { key = "bagSell", parent = "bagView", label = "Ce qui est à vendre, à part", desc = "L'équipement lié qui ne sert à aucune de tes spés rejoint « Vendre au marchand » ; celui qui n'est pas encore lié et ne t'améliore pas va dans « Vendre à l'HV ». Jamais tes ensembles, tes bijoux, tes armes ni ce que tu gardes.", def = true },
  { key = "bagMoneyPlus", parent = "bagView", label = "Ton or une fois tout vendu", desc = "En bas à droite, en gris entre parenthèses : ton or plus la valeur des rubriques qui montrent un prix (Vendre au marchand, Vendre à l'HV, Artisanat, Lié quand équipé), et l'argent de ton courrier.", def = true },
  { key = "bagSales", parent = "bagView", label = "Argent des ventes en route", desc = "En bas du sac : ce que tes ventes à l'hôtel des ventes vont te rapporter, en gris tant que le courrier n'est pas arrivé, en vert quand il t'attend. Survole pour le détail.", def = false }, -- (coupé pour tous le 29/12/2026 : Core.lua)
  { key = "bagLowAmmo", parent = "bagView", label = "Munitions et composants en bas à gauche", desc = "Selon ta classe : flèches et balles, fragments d'âme, runes et poudres, ankhs… Ils quittent les cases du sac et leur nombre s'affiche en bas. Un clic les remontre dans le sac.", def = false },
  { key = "bagIlvl", label = "Niveau d'objet sur les armes et armures", desc = "En bas à gauche de l'icône.", def = false },
  { key = "bagGreyJunk", label = "Camelote en noir et blanc", desc = "Les objets gris, et ceux que tu as marqués « à vendre ».", def = false },
  { key = "bagUnusable", label = "En rouge ce que tu ne peux pas utiliser", desc = "Classe, niveau, métier ou recette déjà connue, comme l'infobulle l'écrit en rouge.", def = false },
  { key = "bagFade", label = "Assombrir ce qui ne sert pas chez le PNJ", desc = "Chez un marchand : ce qui ne se vend pas. À l'hôtel des ventes, au courrier et en échange : ce qui est lié.", def = false },
  { key = "bagAltSame", label = "Alt : les objets identiques clignotent", desc = "Garde Alt enfoncé en survolant un objet de tes sacs.", def = false },
  { key = "bagSetMark", label = "Cadre bleu sur les objets de tes ensembles", desc = "Ceux du gestionnaire d'équipement et des ensembles de l'addon.", def = false },
  { key = "bagBoE", label = "« LqE » sur les objets liés quand équipés", desc = "En haut à droite, tant qu'ils ne sont pas liés : ils peuvent encore se vendre ou s'échanger.", def = false },
  { key = "bagBankToo", label = "Les mêmes repères dans la banque", desc = "Niveau d'objet, camelote, rouge, cadre bleu… aussi sur les cases de la banque.", def = true },
}, 12)

-- Liste à cocher des monnaies et marques du bas du sac ; elle reste ouverte pour en cocher plusieurs
function ns.BagLowMenu(anchor)
  local list = ns.BagLowChoices and ns.BagLowChoices() or {}
  if #list == 0 then ns.Notice(ns.FrEn("Aucune monnaie ni marque à afficher pour l'instant.", "No currency or mark to show yet.")) return end
  if not ns._OpenChoiceMenu then return end
  local entries = {}
  for _, x in ipairs(list) do
    entries[#entries + 1] = { x.key, (x.icon and ("|T" .. tostring(x.icon) .. ":14:14:0:0:64:64:5:59:5:59|t ") or "") .. x.name, on = x.on }
  end
  ns._OpenChoiceMenu(anchor, entries, function(key)
    ns.BagLowToggle(key)
    ns.BagLowMenu(anchor)
  end)
end
local marks = setmetatable({}, { __mode = "k" }) -- bouton du jeu → nos textures (rien n'est écrit sur le bouton)
local bankButtons = setmetatable({}, { __mode = "k" }) -- cases de la banque (repères seulement si « bagBankToo »)
local npc = {}   -- fenêtres de PNJ ouvertes : merchant, bank, guildbank, mail, trade, ah
-- Fenêtre vraiment ouverte (22/12/2026, « pourquoi des objets apparaissent en gris ? ») : le jeu n'annonce pas toujours la
-- fermeture, et les sacs restaient assombris ; la fenêtre du jeu est regardée en plus de l'annonce
local FRAMES = { merchant = "MerchantFrame", mail = "MailFrame", trade = "TradeFrame", ah = "AuctionHouseFrame" }
local function atNpc(k)
  if not npc[k] then return false end
  local f = _G[FRAMES[k]]
  if type(f) ~= "table" or not f.IsShown then return true end
  local ok, shown = pcall(f.IsShown, f)
  return not ok or shown == true
end
local same       -- objet survolé avec Alt
local lvlCache, redCache, bindCache = {}, {}, {}
local setIds -- objets des ensembles, relus à chaque passage
local function on(k) return ns.ConfortOn and ns:ConfortOn(k) end
local function num(v) return ns.isNum(v) and v or nil end

-- Boutons des sacs affichés : fn(bouton, sac, case) ; puis ceux de la banque ouverte (onglet affiché)
local function bankButtonsOf(fn)
  -- (banque rangée comme le sac : ses cases à elle, SacsBanque.lua)
  if ns.BankViewShown and ns.BankViewShown() then ns.BankViewEach(function(b, bag, slot) bankButtons[b] = true; fn(b, bag, slot) end) return end
  local bp = BankPanel or (BankFrame and BankFrame.BankPanel)
  if not (bp and bp.IsShown and bp:IsShown() and bp.EnumerateValidItems) then return end
  pcall(function()
    for b in bp:EnumerateValidItems() do
      local bag, slot = b.GetBankTabID and b:GetBankTabID(), b.GetContainerSlotID and b:GetContainerSlotID()
      if bag and slot then bankButtons[b] = true; fn(b, bag, slot) end
    end
  end)
end
local function buttons(fn)
  bankButtonsOf(fn)
  if ns.BagViewEach then ns.BagViewEach(fn) end -- (sacs rangés par usage, SacsRubriques.lua)
  if ContainerFrameUtil_EnumerateContainerFrames then
    local ok = pcall(function()
      for _, frame in ContainerFrameUtil_EnumerateContainerFrames() do
        if frame:IsShown() and frame.EnumerateValidItems then
          for _, b in frame:EnumerateValidItems() do
            local bag, slot = b.GetBagID and b:GetBagID(), b.GetID and b:GetID()
            if bag and slot then fn(b, bag, slot) end
          end
        end
      end
    end)
    if ok then return end
  end
  for i = 1, (NUM_CONTAINER_FRAMES or 13) do
    local frame = _G["ContainerFrame" .. i]
    if frame and frame:IsShown() then
      local bag = frame:GetID()
      for j = 1, (frame.size or 36) do
        local b = _G["ContainerFrame" .. i .. "Item" .. j]
        if b then fn(b, bag, b:GetID()) end
      end
    end
  end
end
ns._BagIconButtons = buttons -- (tests)

local function itemInfo(bag, slot)
  local ok, i = pcall(C_Container.GetContainerItemInfo, bag, slot)
  return ok and type(i) == "table" and i or nil
end

-- Armes et armures (pas les sacs, munitions, chemises ni tabards)
local NOT_GEAR = { INVTYPE_BAG = true, INVTYPE_QUIVER = true, INVTYPE_AMMO = true, INVTYPE_BODY = true, INVTYPE_TABARD = true, INVTYPE_NON_EQUIP_IGNORE = true }
local function itemLevel(link)
  local v = lvlCache[link]
  if v == nil then
    local loc = ns.GetEquipLoc and ns.GetEquipLoc(link)
    v = false
    if ns.isStr(loc) and loc ~= "" and not NOT_GEAR[loc] then
      local ok, l = pcall(C_Item.GetDetailedItemLevelInfo, link)
      v = ok and num(l) and l > 1 and l or false
    end
    lvlCache[link] = v
  end
  return v or nil
end

-- Ligne rouge dans l'infobulle : classe, niveau, métier, recette déjà connue… (gardé par objet jusqu'au prochain
-- niveau, métier ou sort appris)
local function isRed(c) return c and num(c.r) and c.r > 0.9 and c.g < 0.2 and c.b < 0.2 end
local function unusable(bag, slot, link)
  local v = redCache[link]
  -- En combat, l'infobulle peut écrire en rouge ce qui ne se fait pas à cet instant : rien de lu ni gardé (19/12/2026 :
  -- « objet rouge même après combat ? »)
  if v == nil and InCombatLockdown and InCombatLockdown() then return false end
  if v == nil then
    v = false
    local ok, data = pcall(C_TooltipInfo and C_TooltipInfo.GetBagItem or function() end, bag, slot)
    if ok and type(data) == "table" then
      for _, l in ipairs(data.lines or {}) do if isRed(l.leftColor) or isRed(l.rightColor) then v = true break end end
    end
    redCache[link] = v
  end
  return v
end

-- Lié quand équipé (2) ou quand utilisé (3), d'après le jeu
local function bindType(link)
  local v = bindCache[link]
  if v == nil then
    local ok, _, _, _, _, _, _, _, _, _, _, _, _, _, bind = pcall((C_Item and C_Item.GetItemInfo) or GetItemInfo, link)
    v = ok and ns.isNum(bind) and bind or false
    if v ~= false then bindCache[link] = v end
  end
  return v or nil
end

local function marksOf(b)
  local m = marks[b]
  if m then return m end
  local icon = b.icon or b.Icon -- (lu seulement, pour la taille)
  local function cover(t) if icon then t:SetAllPoints(icon) else t:SetAllPoints(b) end end
  -- Sur l'icône (couche BORDER) mais sous le nombre de la pile (ARTWORK) et le cadre de qualité du jeu (OVERLAY)
  m = {}
  m.red = b:CreateTexture(nil, "BORDER", nil, 3); cover(m.red); m.red:SetColorTexture(1, 0.25, 0.25, 1); m.red:SetBlendMode("MOD")
  m.fade = b:CreateTexture(nil, "BORDER", nil, 4); cover(m.fade); m.fade:SetColorTexture(0, 0, 0, 0.68)
  m.grey = b:CreateTexture(nil, "BORDER", nil, 2); cover(m.grey) -- (copie de l'icône en noir et blanc)
  m.glow = b:CreateTexture(nil, "OVERLAY", nil, 6); cover(m.glow)
  m.glow:SetTexture("Interface\\Buttons\\CheckButtonHilight"); m.glow:SetBlendMode("ADD"); m.glow:SetVertexColor(1, 0.85, 0.25)
  local ag = m.glow.CreateAnimationGroup and m.glow:CreateAnimationGroup()
  if ag then
    local a = ag:CreateAnimation("Alpha")
    if a then a:SetFromAlpha(1); a:SetToAlpha(0.2); a:SetDuration(0.45) end
    ag:SetLooping("BOUNCE"); m.anim = ag
  end
  m.lvl = ns.TrFS(b:CreateFontString(nil, "OVERLAY", "NumberFontNormal")); m.lvl:SetPoint("BOTTOMLEFT", 3, 3); m.lvl:SetJustifyH("LEFT")
  m.boe = ns.TrFS(b:CreateFontString(nil, "OVERLAY", "NumberFontNormal")); m.boe:SetPoint("TOPRIGHT", -2, -16) -- (sous la pièce « à vendre » ou le cadenas « à garder »); m.boe:SetJustifyH("RIGHT")
  m.boe:SetTextColor(0.55, 0.85, 1)
  -- Cadre des ensembles : quatre traits fins au bord de l'icône
  m.set = {}
  local box = icon or b
  for k, p in ipairs({ { "TOPLEFT", "TOPRIGHT" }, { "BOTTOMLEFT", "BOTTOMRIGHT" }, { "TOPLEFT", "BOTTOMLEFT" }, { "TOPRIGHT", "BOTTOMRIGHT" } }) do
    local t = b:CreateTexture(nil, "OVERLAY", nil, 5)
    t:SetColorTexture(0.3, 0.7, 1, 0.95)
    t:SetPoint(p[1], box, p[1]); t:SetPoint(p[2], box, p[2])
    if k <= 2 then t:SetHeight(2) else t:SetWidth(2) end
    m.set[k] = t
  end
  m.no = b:CreateTexture(nil, "OVERLAY", nil, 6); m.no:SetTexture("Interface\\RaidFrame\\ReadyCheck-NotReady"); m.no:SetSize(14, 14); m.no:SetPoint("BOTTOMRIGHT", icon or b, "BOTTOMRIGHT", 0, 0) -- (signe en plus du rouge)
  m.all = { m.red, m.fade, m.grey, m.glow, m.lvl, m.boe, m.set[1], m.set[2], m.set[3], m.set[4], m.no }
  for _, x in ipairs(m.all) do x:Hide() end
  marks[b] = m
  return m
end

local function paint(b, bag, slot)
  local i = bag >= 0 and itemInfo(bag, slot) or nil
  local link = i and ns.isStr(i.hyperlink) and i.hyperlink or nil
  local m = marks[b]
  if not link or (bankButtons[b] and not on("bagBankToo")) then
    if m then for _, x in ipairs(m.all) do x:Hide() end; if m.anim then m.anim:Stop() end end
    return
  end
  local lvl = on("bagIlvl") and itemLevel(link)
  local red = on("bagUnusable") and unusable(bag, slot, link)
  local fade = on("bagFade") and ((atNpc("merchant") and i.hasNoValue == true) or ((atNpc("ah") or atNpc("mail") or atNpc("trade")) and i.isBound == true))
  local glow = same ~= nil and i.itemID == same
  local id = i.itemID
  local grey = on("bagGreyJunk") and i.iconFileID ~= nil and not (ns.ConfortIsKept and ns.ConfortIsKept(id))
    and (i.quality == 0 or (ns.ConfortIsJunk and ns.ConfortIsJunk(id) and true or false))
  local inSet = on("bagSetMark") and setIds ~= nil and setIds[id] and true or false
  local bind = on("bagBoE") and i.isBound ~= true and bindType(link)
  local boe = (bind == 2 and "LqE") or (bind == 3 and "LqU") or nil
  if not (lvl or red or fade or glow or grey or inSet or boe or m) then return end
  m = m or marksOf(b)
  for _, t in ipairs(m.set) do t:SetShown(inSet) end
  if boe then m.boe:SetText(boe); m.boe:Show() else m.boe:Hide() end
  if grey then m.grey:SetTexture(i.iconFileID); m.grey:SetDesaturated(true); m.grey:Show() else m.grey:Hide() end
  if lvl then m.lvl:SetText(tostring(math.floor(lvl + 0.5))); m.lvl:Show() else m.lvl:Hide() end
  m.red:SetShown(red and true or false)
  m.no:SetShown(red and on("colorSigns") and true or false)
  m.fade:SetShown(fade and true or false)
  m.glow:SetShown(glow)
  if m.anim then if glow then m.anim:Play() else m.anim:Stop() end end
end

-- Toutes les marques coupées (réglage de départ) : aucun bouton parcouru, sauf une fois pour effacer ce qui était peint
-- (« aussi à la banque » ne fait qu'accompagner les autres marques : seul, il ne demande rien)
local ICON_KEYS = { "bagIlvl", "bagGreyJunk", "bagUnusable", "bagFade", "bagAltSame", "bagSetMark", "bagBoE" }
local painted = true -- (au démarrage : un passage pour partir propre)
local function anyIcon() for _, k in ipairs(ICON_KEYS) do if on(k) then return true end end return false end
function ns.UpdateBagIcons()
  local any = anyIcon() or same ~= nil
  if not any and not painted then return end
  painted = any
  setIds = nil
  if on("bagSetMark") and ns.EquipmentSetItemIDs then local ok, ids = pcall(ns.EquipmentSetItemIDs, ns); setIds = ok and ids or nil end
  buttons(paint)
end
-- Montrer un objet dans les sacs : ses cases clignotent six secondes (depuis un clic). Les sacs ne sont pas ouverts
-- par l'addon (ce serait toucher à l'interface du jeu) : ouverts dans ce délai, ils clignotent aussi.
function ns.BagShowItem(id)
  id = tonumber(id)
  if not id then return end
  same = id
  ns.UpdateBagIcons()
  C_Timer.After(6, function() if same == id then same = nil; ns.UpdateBagIcons() end end)
end
ns._BagShown = function() return same end -- (tests)
local pending = false
function ns.ScheduleBagIcons()
  if pending then return end
  pending = true
  C_Timer.After(0.1, function() pending = false; ns.UpdateBagIcons() end)
end

local function opened() ns.ScheduleBagIcons() end
ns._BagOpened = opened -- (tests)
local hooked = setmetatable({}, { __mode = "k" })
local function hook(f) if f and f.HookScript and not hooked[f] then hooked[f] = true; f:HookScript("OnShow", opened) end end
local function hookAll()
  pcall(function()
    if ContainerFrameUtil_EnumerateContainerFrames then for _, f in ContainerFrameUtil_EnumerateContainerFrames() do hook(f) end end
  end)
  for i = 1, (NUM_CONTAINER_FRAMES or 13) do hook(_G["ContainerFrame" .. i]) end
  hook(ContainerFrameCombinedBags)
  -- Banque : à l'ouverture et à chaque changement d'onglet (après le jeu, sans rien changer à ses boutons)
  local bp = BankPanel or (BankFrame and BankFrame.BankPanel)
  if bp and bp.HookScript and not hooked[bp] then
    hooked[bp] = true
    bp:HookScript("OnShow", function() ns.ScheduleBagIcons() end)
    if hooksecurefunc and bp.GenerateItemSlotsForSelectedTab then pcall(hooksecurefunc, bp, "GenerateItemSlotsForSelectedTab", function() ns.ScheduleBagIcons() end) end
  end
end

-- Fenêtres de PNJ ouvertes (assombrir, pas de tri)
local NPC = { MERCHANT_SHOW = { "merchant", true }, MERCHANT_CLOSED = { "merchant" }, BANKFRAME_OPENED = { "bank", true },
  BANKFRAME_CLOSED = { "bank" }, GUILDBANKFRAME_OPENED = { "guildbank", true }, GUILDBANKFRAME_CLOSED = { "guildbank" },
  MAIL_SHOW = { "mail", true }, MAIL_CLOSED = { "mail" }, TRADE_SHOW = { "trade", true }, TRADE_CLOSED = { "trade" },
  AUCTION_HOUSE_SHOW = { "ah", true }, AUCTION_HOUSE_CLOSED = { "ah" } }
local CLEAR = { PLAYER_LEVEL_UP = true, SKILL_LINES_CHANGED = true, SPELLS_CHANGED = true, NEW_RECIPE_LEARNED = true, PLAYER_REGEN_ENABLED = true }
local ev = CreateFrame("Frame")
for e in pairs(NPC) do pcall(ev.RegisterEvent, ev, e) end
for e in pairs(CLEAR) do pcall(ev.RegisterEvent, ev, e) end
for _, e in ipairs({ "PLAYER_LOGIN", "BAG_UPDATE_DELAYED", "MODIFIER_STATE_CHANGED", "EQUIPMENT_SETS_CHANGED", "PLAYERBANKSLOTS_CHANGED" }) do pcall(ev.RegisterEvent, ev, e) end
ev:SetScript("OnEvent", function(_, event, a1, a2)
  if event == "PLAYER_LOGIN" then hookAll() return end
  local n = NPC[event]
  if n then
    npc[n[1]] = n[2]
    -- (fermée sans annonce : les sacs sont repeints quand même)
    local f = n[2] and _G[FRAMES[n[1]] or ""]
    if type(f) == "table" and f.HookScript and not hooked[f] then hooked[f] = true; f:HookScript("OnHide", function() ns.ScheduleBagIcons() end) end
    ns.ScheduleBagIcons()
    return
  end
  -- (seuls les objets en rouge peuvent changer : un objet utilisable le reste ; audit du 19/12/2026, moins de lectures
  -- d'infobulle après chaque sort ou métier appris)
  if CLEAR[event] then for k, v in pairs(redCache) do if v then redCache[k] = nil end end; ns.ScheduleBagIcons() return end
  if event == "MODIFIER_STATE_CHANGED" then
    if a1 ~= "LALT" and a1 ~= "RALT" then return end
    local was = same
    same = nil
    if a2 == 1 and on("bagAltSame") then
      buttons(function(b, bag, slot)
        if not same and b.IsMouseOver and b:IsMouseOver() then local i = itemInfo(bag, slot); same = i and i.itemID or nil end
      end)
    end
    if same ~= was then ns.UpdateBagIcons() end
    return
  end
  ns.ScheduleBagIcons() -- BAG_UPDATE_DELAYED
end)
ns.ConfortWhen({ "bagIlvl", "bagGreyJunk", "bagUnusable", "bagFade", "bagAltSame", "bagSetMark", "bagBoE", "bagBankToo" }, function() ns.ScheduleBagIcons() end)

-- Tes réglages de Baganator, repris une seule fois (12/12/2026), comme ceux de OneForAll : seulement ses réglages
-- enregistrés, lus tant qu'il est encore chargé ; ce que tu as déjà réglé ici n'est pas touché.
local FROM_BAGANATOR = { bagUnusable = "icon_mark_unusable", bagFade = "icon_context_fading",
  bagAltSame = "icon_flash_similar_alt", bagGreyJunk = "icon_grey_junk", bagSetMark = "icon_equipment_set_border" }
local function hasCorner(p, what)
  for k, v in pairs(p) do
    if type(k) == "string" and k:find("^icon_.+_corner_array$") and type(v) == "table" then
      for _, x in ipairs(v) do if x == what then return true end end
    end
  end
  return false
end
function ns.ImportBaganator()
  local cfg = type(BAGANATOR_CONFIG) == "table" and BAGANATOR_CONFIG or nil
  local p = cfg and type(cfg.Profiles) == "table" and cfg.Profiles.DEFAULT or nil
  if type(p) ~= "table" or not ns.db then return 0 end
  local db = ns.db
  db.confortSeen = db.confortSeen or {}
  local mine, n = db.confort or {}, 0
  local function take(key, v)
    if db.confortSeen["bag:" .. key] then return end
    db.confortSeen["bag:" .. key] = true
    local r = ns.ConfortRow(key)
    if type(v) == "boolean" and r and mine[key] == nil and v ~= (r.def and true or false) then
      ns:SetConfort(key, v); n = n + 1
    end
  end
  for key, bkey in pairs(FROM_BAGANATOR) do take(key, p[bkey]) end
  take("bagIlvl", hasCorner(p, "item_level"))
  if n > 0 then ns.NoticeAuto("importSay", "Réglages des sacs repris de ton ancien addon.") end
  return n
end
ns.ConfortAtStart(function() ns.ImportBaganator() end)
