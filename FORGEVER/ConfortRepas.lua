local ADDON, ns = ...

-- Manger et boire (23/12/2026, « Oui go professionnel et qualité ») : une touche ouvre, sous la souris, la nourriture et les
-- boissons de tes sacs, les plus fortes d'abord ; un clic, ou les touches 1 à 9, et tu manges. Plus besoin de glisser la
-- nouvelle nourriture sur tes barres à chaque palier.
-- Ce que rend chaque objet est lu dans sa description (« … assis … ») : rien à tenir à jour, les objets de Forever compris.
-- Boutons du jeu (SecureActionButtonTemplate) : c'est ton clic qui mange. Hors combat seulement, comme le repas lui-même.

ns.ConfortDefine("sacs", "Manger et boire", {
  { key = "foodMenu", label = "Nourriture et boissons sous la souris", desc = "Une touche ouvre la liste de ce que tu peux manger et boire, le plus fort d'abord. Un clic ou les touches 1 à 9 pour t'en servir. La touche se choisit dans Options › Raccourcis › FORGEVER.", def = false },
})

local MAX, W, ROW = 9, 250, 26
local function secret(v) return issecretvalue ~= nil and issecretvalue(v) == true end
local function num(v) return not secret(v) and type(v) == "number" and v or nil end
local function str(v) return not secret(v) and type(v) == "string" and v ~= "" and v or nil end
local function ask(fn, ...)
  if not fn then return nil end
  local ok, a, b, c, d, e, f, g = pcall(fn, ...)
  if ok and not secret(a) then return a, b, c, d, e, f, g end
end
local function calm() return not (InCombatLockdown and InCombatLockdown()) end
local function digits(s) return tonumber((s:gsub("[^%d]", ""))) end

-- Ce que rend un repas, lu dans le texte de l'objet : points de vie, points de mana ; nil si ce n'est pas un repas assis
function ns.FoodFromText(text)
  if not str(text) then return nil end
  -- (espaces insécables des milliers, en français : « 2 148 »)
  local low = text:lower():gsub("\194\160", " "):gsub("\226\128\175", " ")
  if not (low:find("assis", 1, true) or low:find("seated", 1, true)) then return nil end
  local hp = low:match("([%d][%d%s%.,]*)%s*points? de vie") or low:match("([%d][%d%.,]*)%s*health")
  local mp = low:match("([%d][%d%s%.,]*)%s*points? de mana") or low:match("([%d][%d%.,]*)%s*mana")
  hp, mp = hp and digits(hp), mp and digits(mp)
  if not (hp or mp) then return nil end
  return hp or 0, mp or 0
end
local known = {} -- [objet] = { hp, mp } ou false
local function foodOf(id)
  local k = known[id]
  if k ~= nil then return k end
  -- Seuls les consommables se mangent : le reste des sacs n'est même pas lu
  local _, _, _, _, _, class = ask(C_Item.GetItemInfoInstant, id)
  if num(class) and class ~= 0 then known[id] = false return false end
  -- Objet que le jeu n'a pas encore chargé : sa description est incomplète. Demandé, et relu à la prochaine ouverture
  if C_Item.IsItemDataCachedByID and ask(C_Item.IsItemDataCachedByID, id) == false then
    if C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, id) end
    return nil
  end
  local data = C_TooltipInfo and ask(C_TooltipInfo.GetItemByID, id)
  if type(data) ~= "table" or type(data.lines) ~= "table" or #data.lines == 0 then return nil end -- (pas encore chargé : à relire)
  k = false
  for _, line in ipairs(data.lines) do
    local t = type(line) == "table" and line.leftText
    if not secret(t) then
      local hp, mp = ns.FoodFromText(t)
      if hp then k = { hp = hp, mp = mp } break end
    end
  end
  known[id] = k
  return k
end

ns.FoodOf = foodOf

-- Ce que tu peux manger et boire : { id, name, icon, count, hp, mp }, le plus utile d'abord.
-- Sans mana (guerrier, voleur) : la nourriture seule. Sinon, ce qui te manque le plus passe devant.
function ns.FoodList()
  local level = num(ask(UnitLevel, "player")) or 60
  local by, out = {}, {}
  ns.ConfortEachBagSlot(function(i)
    local id = num(i.itemID)
    if not id then return end
    local x = by[id]
    if x then x.count = x.count + (num(i.stackCount) or 1) return end
    local f = foodOf(id)
    if not f then return end
    local name, _, _, _, req = ask(C_Item.GetItemInfo, id)
    if num(req) and req > level then return end
    x = { id = id, name = str(name) or (ns.KeptItemName and ns.KeptItemName(id)) or ("#" .. id), icon = i.iconFileID, count = num(i.stackCount) or 1, hp = f.hp, mp = f.mp }
    by[id] = x; out[#out + 1] = x
  end)
  local mana = (num(ask(UnitPowerMax, "player", 0)) or 0) > 0 -- (un druide en ours a toujours son mana)
  if not mana then
    local only = {}
    for _, x in ipairs(out) do if x.hp > 0 then only[#only + 1] = x end end
    out = only
  end
  local hpMax, mpMax = num(ask(UnitHealthMax, "player")), num(ask(UnitPowerMax, "player", 0))
  local hpNow, mpNow = num(ask(UnitHealth, "player")), num(ask(UnitPower, "player", 0))
  local hpLack = hpMax and hpNow and hpMax > 0 and (1 - hpNow / hpMax) or 0
  local mpLack = mana and mpMax and mpNow and mpMax > 0 and (1 - mpNow / mpMax) or 0
  local drinkFirst = mana and mpLack > hpLack
  local function kind(x) -- 1 : ce qui te manque le plus, 2 : l'autre
    local drink = x.mp > 0 and x.hp == 0
    local both = x.mp > 0 and x.hp > 0
    if both then return 1 end
    return (drink == drinkFirst) and 1 or 2
  end
  table.sort(out, function(a, b)
    local ka, kb = kind(a), kind(b)
    if ka ~= kb then return ka < kb end
    local va, vb = math.max(a.hp, a.mp), math.max(b.hp, b.mp)
    if va ~= vb then return va > vb end
    return a.id < b.id
  end)
  while #out > MAX do out[#out] = nil end
  return out
end

---------------------------------------------------------------------------
-- La liste, sous la souris
---------------------------------------------------------------------------
local menu
local function close()
  if not (menu and menu:IsShown()) then return end
  if not calm() then return end -- (en combat le jeu ne laisse plus la cacher : elle part à la fin du combat)
  if ClearOverrideBindings then pcall(ClearOverrideBindings, menu) end
  menu:Hide()
end
local function over(f) return f and f.IsMouseOver and f:IsMouseOver() end
local function build()
  local f = CreateFrame("Frame", "FORGEVERRepas", UIParent, "TooltipBackdropTemplate")
  if ns.Theme and ns.Theme.panel then ns.Theme.panel(f) end
  f:SetFrameStrata("DIALOG"); f:SetClampedToScreen(true); f:EnableMouse(true)
  f.b, f.t, f.seen = {}, 0, false
  f:SetScript("OnUpdate", function(self, e)
    self.t = self.t + (num(e) or 0)
    if self.t < 0.25 then return end
    self.t = 0
    -- Fermée quand la souris la quitte, une fois qu'elle y est passée ; ou après 6 secondes sans y venir
    if over(self) then self.seen = true; self.idle = 0
    else
      self.idle = (self.idle or 0) + 0.25
      if self.seen or self.idle >= 6 then close() end
    end
  end)
  for i = 1, MAX do
    local b = CreateFrame("Button", "FORGEVERRepas" .. i, f, "SecureActionButtonTemplate")
    b:SetSize(W - 16, ROW); b:SetPoint("TOPLEFT", 8, -8 - (i - 1) * ROW)
    b:RegisterForClicks("LeftButtonUp"); b:SetAttribute("useOnKeyDown", false)
    b.key = b:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall"); b.key:SetPoint("LEFT", 2, 0); b.key:SetWidth(12); b.key:SetText(i)
    b.icon = b:CreateTexture(nil, "ARTWORK"); b.icon:SetSize(ROW - 4, ROW - 4); b.icon:SetPoint("LEFT", 16, 0); b.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    b.name = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"); b.name:SetPoint("TOPLEFT", b.icon, "TOPRIGHT", 6, 0); b.name:SetWidth(W - 100); b.name:SetJustifyH("LEFT")
    if b.name.SetWordWrap then b.name:SetWordWrap(false) end
    b.sub = b:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall"); b.sub:SetPoint("BOTTOMLEFT", b.icon, "BOTTOMRIGHT", 6, 0); b.sub:SetJustifyH("LEFT")
    b.count = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"); b.count:SetPoint("RIGHT", -4, 0)
    local hl = b:CreateTexture(nil, "HIGHLIGHT"); hl:SetAllPoints(); hl:SetColorTexture(1, 0.82, 0, 0.12)
    b:SetScript("OnEnter", function(self)
      if not (self.x and GameTooltip) then return end
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
      pcall(GameTooltip.SetHyperlink, GameTooltip, "item:" .. self.x.id)
      GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    b:HookScript("OnClick", function() if GameTooltip then GameTooltip:Hide() end; close() end) -- (après l'action du jeu)
    f.b[i] = b
  end
  f:SetScript("OnHide", function(self) if calm() and ClearOverrideBindings then pcall(ClearOverrideBindings, self) end end) -- (Échap aussi rend les touches 1 à 9)
  f:Hide()
  if UISpecialFrames then table.insert(UISpecialFrames, "FORGEVERRepas") end -- (Échap ferme)
  return f
end
local function what(x)
  local hp = x.hp > 0 and ("|cff40e060" .. x.hp .. ns.FrEn(" PV", " HP") .. "|r") or nil
  local mp = x.mp > 0 and ("|cff5fa8ff" .. x.mp .. " mana|r") or nil
  return hp and mp and (hp .. "  " .. mp) or hp or mp or ""
end
-- Ouvre ou ferme la liste. Renvoie true si elle est ouverte.
function ns.FoodMenu()
  if not ns:ConfortOn("foodMenu") then
    ns.Notice(ns.FrEn("Allume d'abord « Nourriture et boissons sous la souris » dans Réglages › Sacs.", "First turn on “Food and drink at the mouse” in Settings › Bags."))
    return false
  end
  if menu and menu:IsShown() then close() return false end
  if not calm() then ns.Notice(ns.FrEn("Pas en combat.", "Not in combat.")) return false end
  local list = ns.FoodList()
  if #list == 0 then ns.Notice(ns.FrEn("Rien à manger ni à boire dans tes sacs.", "Nothing to eat or drink in your bags.")) return false end
  menu = menu or build()
  for i, b in ipairs(menu.b) do
    local x = list[i]
    b.x = x or false
    if x then
      b:SetAttribute("type1", "item"); b:SetAttribute("item", "item:" .. x.id)
      b.icon:SetTexture(x.icon); b.name:SetText(x.name); b.sub:SetText(what(x)); b.count:SetText(x.count > 1 and ("×" .. x.count) or "")
      b:Show()
      if SetOverrideBindingClick then pcall(SetOverrideBindingClick, menu, true, tostring(i), "FORGEVERRepas" .. i, "LeftButton") end
    else
      b:SetAttribute("type1", nil); b:Hide()
    end
  end
  menu:SetSize(W, 16 + #list * ROW)
  local scale = num(ask(UIParent.GetEffectiveScale, UIParent)) or 1
  local x, y = ask(GetCursorPosition)
  menu:ClearAllPoints()
  if num(x) and num(y) and scale > 0 then menu:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x / scale - 20, y / scale + 14)
  else menu:SetPoint("CENTER", UIParent, "CENTER", 0, 0) end
  menu.t, menu.idle, menu.seen = 0, 0, false
  menu:Show()
  return true
end
ns._FoodMenuFrame = function() return menu end -- (tests)

-- Le combat commence : la liste se ferme tant que le jeu le permet encore
ns.ConfortEvent("foodMenu", "PLAYER_REGEN_DISABLED", function()
  if menu and menu:IsShown() then
    if ClearOverrideBindings then pcall(ClearOverrideBindings, menu) end
    pcall(menu.Hide, menu)
  end
end)
ns.ConfortEvent("foodMenu", "PLAYER_REGEN_ENABLED", close)
ns.ConfortWhen("foodMenu", function(on)
  _G["BINDING_NAME_FORGEVER_FOOD"] = ns.FrEn("Manger et boire (liste sous la souris)", "Eat and drink (list at the mouse)")
  if not on then ns.ConfortCalm("foodMenu", close) end
end)
_G["BINDING_NAME_FORGEVER_FOOD"] = ns.FrEn("Manger et boire (liste sous la souris)", "Eat and drink (list at the mouse)")
