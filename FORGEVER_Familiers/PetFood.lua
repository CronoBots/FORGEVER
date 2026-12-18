local ADDON, ns = "FORGEVER", FORGEVER_NS -- (module Familiers : la table partagée de FORGEVER, Data.lua)
-- Repas du familier (chasseur) : une petite carte quand il n'est pas content. Un clic le nourrit avec la nourriture de tes
-- sacs la moins chère qui lui profite vraiment. Remplace le long message « Nourris-le (régime : …) » (« pas optimisé du
-- tout », 11/12/2026, capture à l'appui). Le clic passe par un bouton sécurisé du jeu : le sort Nourrir le familier, posé
-- sur la case du sac, comme si tu le faisais toi-même. Bouton créé, réglé, montré et caché hors combat ; la carte, une
-- simple icône, se montre en instance ou en combat dans le monde (plus bas).

local FEED = 6991 -- Nourrir le familier (numéro du jeu : Blizzard_FrameXMLUtil/ItemUtil.lua, FEED_PET_SPELL_ID)
local SEEN, AGAIN, EMPTY, LATER = 20, 300, 1800, 900 -- secondes affichée (familier satisfait), puis silence ; rien à lui donner ; clic droit
local EMPTY_MAD = 600 -- (mécontent et rien à lui donner)
local MEAL = 25 -- il mange une vingtaine de secondes : on regarde après s'il en veut encore
local FACE = { [1] = "UI-PetMad", [2] = "UI-PetNeutral" }
local MOOD = { [1] = { "Mécontent", 75, "Unhappy" }, [2] = { "Satisfait", 100, "Content" } } -- (dégâts : ceux que dit le jeu, sinon ceux d'origine)

local card, foods, sel = nil, {}, 1
local quietUntil, seen, ticking, pending, starving = 0, 0, false, false, false -- (starving : silence faute de nourriture)
local clicked -- { id, n, t } : clic en attente, la nourriture doit diminuer dans les sacs
local refresh

local function now() return GetTime and GetTime() or 0 end
local function calm() return not (InCombatLockdown and InCombatLockdown()) end
local function yes(f, ...) local ok, v = pcall(f or function() end, ...); return ok and not (issecretvalue and issecretvalue(v)) and v == true end
local function raw(t, s) if ns.SetShownText then ns.SetShownText(t, s) else t:SetText(s) end end
local function petName() local n = UnitName("pet"); return ns.isStr(n) and n ~= "" and n or ns.FrEn("Ton familier", "Your pet") end

-- Ce qu'un repas lui rapporte : plein effet jusqu'à 5 niveaux sous le sien, moitié jusqu'à 10, un quart jusqu'à 14, rien en
-- dessous (règle du jeu d'origine : Pet::GetCurrentFoodBenefitLevel, CMaNGOS). Sert seulement à ranger les plats.
local function benefit(ilvl)
  local pet = UnitLevel("pet")
  if not (ns.isNum(pet) and ns.isNum(ilvl)) then return 8 end
  local d = pet - ilvl
  return d <= 5 and 35 or d <= 10 and 17 or d <= 14 and 8 or 0
end
-- Nourriture de tes sacs qu'il mange, la meilleure affaire d'abord ; nil si le jeu ne sait pas le dire
local function findFoods()
  local eats = C_PetInfo and C_PetInfo.CanPetEatItem
  if not (eats and ns.ConfortEachBagSlot) then return nil end
  local by, out = {}, {}
  local info = (C_Item and C_Item.GetItemInfo) or GetItemInfo
  ns.ConfortEachBagSlot(function(i, bag, slot)
    local id = ns.isNum(i.itemID) and i.itemID
    if not id then return end
    local n = ns.isNum(i.stackCount) and i.stackCount or 1
    local f = by[id]
    if f == nil then
      by[id] = false
      if not yes(eats, id) then return end
      local ok, name, _, _, ilvl, _, _, _, _, _, _, _, class = pcall(info or function() end, id)
      if ok and class == 12 then return end -- (objet de quête : on n'y touche pas)
      local each = math.max(ns:VendorSellPrice(id) or 0, ns.AHValue and ns:AHValue(id, i.hyperlink) or 0)
      f = { id = id, n = 0, bag = bag, slot = slot, least = math.huge, icon = i.iconFileID, link = i.hyperlink,
        name = ok and ns.isStr(name) and name or ns.isStr(i.itemName) and i.itemName or nil, gain = benefit(ok and ilvl), each = each }
      by[id] = f; out[#out + 1] = f
    end
    if not f then return end
    f.n = f.n + n
    if n < f.least and i.isLocked ~= true then f.least, f.bag, f.slot = n, bag, slot end -- (la pile entamée d'abord)
  end)
  local function rank(f) return f.gain >= 17 and 1 or f.gain > 0 and 2 or 3 end
  table.sort(out, function(a, b)
    if rank(a) ~= rank(b) then return rank(a) < rank(b) end
    local ca, cb = a.each / math.max(1, a.gain), b.each / math.max(1, b.gain)
    if ca ~= cb then return ca < cb end
    if a.gain ~= b.gain then return a.gain > b.gain end
    return a.id < b.id
  end)
  return out
end
ns._PetFoodList = findFoods -- (tests)
-- Le plat choisi à la molette reste le premier proposé tant qu'il y en a
local function choose()
  foods, sel = findFoods(), 1
  local mine = ns.ConfortChar().petFood
  for k, f in ipairs(foods or {}) do if f.id == mine then sel = k end end
end

---------------------------------------------------------------------------
-- La carte : une icône dans le cadre des infobulles du jeu, comme la fenêtre du vol, sans texte (demandé le 13/12/2026 :
-- « plus discret ») ; son nom, son humeur et le plat sont dans l'infobulle. Montrée en instance, ou en combat dans le
-- monde, jamais au calme dehors. La carte n'est pas protégée : elle peut se montrer en combat. Le clic passe par un
-- bouton sécurisé posé sur elle hors combat seulement, jamais accroché à elle (elle deviendrait protégée à son tour).
---------------------------------------------------------------------------
local SIZE, ICON = 46, 32
local click -- le bouton sécurisé
-- fighting : du début à la fin d'un combat (au tout premier instant, le jeu ne le dit pas encore) ; dehors, elle reste encore
-- deux secondes après (monstres qui s'enchaînent)
local fighting, ended = false, -math.huge
local function inside() local ok, i = pcall(IsInInstance); return ok and i == true end
local function allowed() return inside() or fighting or not calm() or now() - ended < 2 end

local function hide()
  if card and card:IsShown() then
    if GameTooltip:IsOwned(card) or (click and GameTooltip:IsOwned(click)) then GameTooltip:Hide() end
    card:Hide()
  end
  if click and click:IsShown() and calm() then click:Hide() end
end
local function quiet(s) quietUntil, seen, starving = now() + s, 0, false; hide() end
local function tip(self)
  local f, h, dmg = foods and foods[sel], ns._PetHappiness()
  local m, name = MOOD[h], petName()
  GameTooltip:SetOwner(self, "ANCHOR_BOTTOM", 0, -4)
  if h == 1 then GameTooltip:SetText(ns.FrEn(name .. " est mécontent", name .. " is unhappy"), 1, 0.4, 0.3)
  else GameTooltip:SetText(ns.FrEn(name .. " a faim", name .. " is hungry"), 1, 0.82, 0) end
  if m then
    dmg = string.format("%d", dmg or m[2])
    GameTooltip:AddLine(ns.FrEn(m[1] .. " : il inflige " .. dmg .. " % de ses dégâts.", m[3] .. ": deals " .. dmg .. "% of its damage."), 1, 1, 1)
  end
  ns.TrAdd(GameTooltip, "Content, il en inflige 125 %.", 0.45, 0.9, 0.45)
  GameTooltip:AddLine(" ")
  if f then GameTooltip:AddDoubleLine(ns.FrEn("Son repas", "Its meal"), (f.name or "?") .. (f.n > 1 and " (" .. f.n .. ")" or ""), 0.8, 0.8, 0.8, 1, 1, 1)
  else ns.TrAdd(GameTooltip, "Rien à lui donner dans tes sacs", 1, 0.55, 0.45) end
  local diet = table.concat(ns._PetFoods(), ", ")
  if diet ~= "" then GameTooltip:AddDoubleLine(ns.Tr("Il mange"), diet, 0.8, 0.8, 0.8, 1, 1, 1) end
  GameTooltip:AddLine(" ")
  if not calm() then
    if f then GameTooltip:AddLine(ns.FrEn("Hors combat, un clic le nourrit.", "Out of combat, a click feeds it."), 0.75, 0.75, 0.75) end
  else
    if f then ns.TrAdd(GameTooltip, "Clic : le nourrir", 0.75, 0.75, 0.75) end
    if f and #foods > 1 then ns.TrAdd(GameTooltip, "Molette : changer de nourriture", 0.75, 0.75, 0.75) end
  end
  ns.TrAdd(GameTooltip, "Clic droit : pas maintenant · Glisser : déplacer", 0.75, 0.75, 0.75)
  GameTooltip:Show()
end
local arm
local function startMove() if card then card:StartMoving(); card.moving = true end end
local function stopMove()
  if not (card and card.moving) then return end
  card.moving = false
  card:StopMovingOrSizing()
  local p, _, rp, px, py = card:GetPoint()
  ns.db.confortPos = ns.db.confortPos or {}
  ns.db.confortPos.familier = { p, rp, px, py }
  arm()
end
local function wheel(d)
  if not calm() or not foods or #foods < 2 then return end
  ns.ConfortChar().petFood = foods[(sel - 1 - d) % #foods + 1].id
  card:Draw(); arm()
end
local function build()
  local c = CreateFrame("Button", "FORGEVERPetFoodCard", UIParent)
  c.moving, c.mood = false, nil
  c:SetSize(SIZE, SIZE); c:SetFrameStrata("MEDIUM"); c:SetClampedToScreen(true); c:SetMovable(true); c:Hide()
  c:RegisterForClicks("RightButtonUp"); c:RegisterForDrag("LeftButton"); c:EnableMouseWheel(true)
  local x = CreateFrame("Frame", nil, c, "TooltipBackdropTemplate")
  x:SetAllPoints(); x:EnableMouse(false)
  c.icon = x:CreateTexture(nil, "ARTWORK"); c.icon:SetSize(ICON, ICON); c.icon:SetPoint("CENTER"); c.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  c.frame = x:CreateTexture(nil, "OVERLAY"); c.frame:SetPoint("TOPLEFT", c.icon, -2, 2); c.frame:SetPoint("BOTTOMRIGHT", c.icon, 3, -3)
  c.frame:SetAtlas("UI-HUD-ActionBar-IconFrame")
  c.count = x:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall"); c.count:SetPoint("BOTTOMRIGHT", c.icon, -1, 1)
  c.face = x:CreateTexture(nil, "OVERLAY", nil, 2); c.face:SetSize(17, 16); c.face:SetPoint("CENTER", c.icon, "TOPRIGHT", -1, -1)
  c.hover = x:CreateTexture(nil, "ARTWORK", nil, 2); c.hover:SetAllPoints(c.icon); c.hover:SetColorTexture(1, 1, 1, 0.12); c.hover:Hide()
  c:SetScript("OnDragStart", startMove)
  c:SetScript("OnDragStop", stopMove)
  c:SetScript("OnEnter", tip)
  c:SetScript("OnLeave", function() GameTooltip:Hide() end)
  c:SetScript("OnMouseWheel", function(self, d) wheel(d); if GameTooltip:IsOwned(self) then tip(self) end end)
  c:SetScript("OnClick", function() quiet(LATER) end) -- (clic droit, en combat : le bouton du clic est alors caché)
  -- Son plat, son humeur. À tout moment : rien de protégé ici
  function c:Draw()
    choose()
    local f, h = foods and foods[sel], ns._PetHappiness()
    self.icon:SetTexture(f and f.icon or ns:SpellIcon(FEED) or "Interface\\Icons\\Ability_Hunter_BeastTraining")
    self.icon:SetDesaturated(not f)
    self.count:SetText(f and f.n > 1 and tostring(f.n) or "")
    self.face:SetAtlas(FACE[h] or FACE[2])
  end
  local p = ns.db.confortPos and ns.db.confortPos.familier
  if type(p) == "table" and p[1] then c:SetPoint(p[1], UIParent, p[2] or p[1], p[3] or 0, p[4] or 0) else c:SetPoint("TOP", UIParent, "TOP", 0, -140) end
  return c
end
local function buildClick()
  local b = CreateFrame("Button", "FORGEVERPetFood", UIParent, "SecureActionButtonTemplate")
  b:SetFrameStrata("HIGH"); b:Hide()
  b:RegisterForClicks("LeftButtonUp", "RightButtonUp"); b:RegisterForDrag("LeftButton"); b:EnableMouseWheel(true)
  b:SetAttribute("useOnKeyDown", false) -- (au relâchement : déplacer la carte ne nourrit rien)
  b:SetAttribute("spell", FEED)
  b:SetScript("OnDragStart", startMove)
  b:SetScript("OnDragStop", stopMove)
  b:SetScript("OnEnter", function(self) if card then card.hover:SetShown(foods and foods[sel] ~= nil) end; tip(self) end)
  b:SetScript("OnLeave", function() if card then card.hover:Hide() end; GameTooltip:Hide() end)
  b:SetScript("OnMouseWheel", function(self, d) wheel(d); tip(self) end)
  b:SetScript("PostClick", function(_, btn)
    if btn == "RightButton" then quiet(LATER) return end
    local f = foods and foods[sel]
    if f then clicked = { id = f.id, n = f.n, t = now() } end
  end)
  return b
end
-- Le clic, sur la carte : hors combat seulement. Le plat, la case du sac, la place à l'écran
function arm()
  if not calm() then return end
  if not (card and card:IsShown()) then if click then click:Hide() end return end
  local x, y = card:GetLeft(), card:GetTop()
  if not (ns.isNum(x) and ns.isNum(y)) then if click then click:Hide() end return end
  click = click or buildClick()
  local f = foods and foods[sel]
  click:SetAttribute("type1", f and "spell" or nil)
  click:SetAttribute("target-bag", f and f.bag or nil); click:SetAttribute("target-slot", f and f.slot or nil)
  click:SetScale(card:GetScale()); click:SetSize(card:GetWidth(), card:GetHeight())
  click:ClearAllPoints(); click:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x, y)
  click:Show()
end

---------------------------------------------------------------------------
-- Quand la montrer
---------------------------------------------------------------------------
local function hungry()
  if not (ns.db and ns:IsHunter() and ns:Opt("petAlert")) then return nil end
  local h = ns._PetHappiness()
  if not FACE[h] or yes(UnitIsDead, "pet") or yes(UnitIsDeadOrGhost, "player") or yes(UnitOnTaxi, "player") then return nil end
  return h
end
-- Une fois par seconde tant qu'elle est là : un familier seulement satisfait ne la garde pas à l'écran
local function tick()
  ticking = false
  if not (card and card:IsShown()) then return end
  local over = card:IsMouseOver() == true or (click and click:IsShown() and click:IsMouseOver() == true)
  if not over and not card.moving then seen = seen + 1 end
  refresh() -- (c'est elle qui redemande la seconde suivante, une seule fois)
end
function refresh()
  pending = false
  local h = hungry()
  if not h or now() < quietUntil or not allowed() then
    if not h then seen = 0 end
    hide()
    return
  end
  local changed = not (card and card:IsShown()) or card.mood ~= h
  if changed then
    card = card or build()
    card.mood = h
    card:Draw()
    card:Show()
  end
  if changed or (calm() and not (click and click:IsShown())) then arm() end
  local f = foods and foods[sel]
  if (h == 2 or not f) and seen >= SEEN then
    quiet(f and AGAIN or h == 1 and EMPTY_MAD or EMPTY)
    starving = not f
    return
  end
  if not ticking then ticking = true; C_Timer.After(1, tick) end
end
-- Plusieurs nouvelles d'un coup : un seul regard. Après un combat, deux secondes de calme d'abord (monstres qui s'enchaînent)
function ns.PetFoodCheck(event)
  if event == "PLAYER_REGEN_DISABLED" then
    fighting = true
    stopMove() -- (le bouton caché ne dira plus que la souris l'a lâché)
    if click and click:IsShown() then
      if GameTooltip:IsOwned(click) then GameTooltip:Hide() end
      click:Hide() -- (encore permis à cet instant ; la carte, elle, reste ou arrive)
    end
  elseif event == "PLAYER_REGEN_ENABLED" then
    fighting, ended = false, now()
  elseif event == "BAG_UPDATE_DELAYED" then
    local c = clicked
    if c and now() - c.t > 6 then clicked, c = nil, nil end
    if c and ns.ConfortItemCount(c.id) < c.n then clicked = nil; quiet(MEAL); C_Timer.After(MEAL + 0.5, refresh) return end -- (il mange)
    if card and card:IsShown() then card:Draw(); arm() return end
    -- Il n'y avait rien à lui donner : de la nourriture vient d'arriver dans les sacs
    if not starving then return end
    choose()
    if not (foods and foods[1]) then return end
    starving, quietUntil = false, 0
  end
  if pending or now() < quietUntil then return end
  pending = true
  C_Timer.After(event == "PLAYER_REGEN_ENABLED" and 2 or 0.5, refresh)
end
ns._PetFood = function() return card, foods, sel, click end -- (tests)
