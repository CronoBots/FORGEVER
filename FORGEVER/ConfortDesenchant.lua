local _, ns = ...

-- Désenchanter à la chaîne : une petite fenêtre prépare l'objet suivant, tu cliques, un objet part. Rien ne se fait tout
-- seul : un clic lance le sort du jeu sur un seul objet, par un bouton sécurisé préparé hors combat.
-- Jamais proposés : ce que tu gardes (cadenas, ensembles, quête en cours : ns.KeptItem), ta liste de souhaits, ce qui
-- améliore une de tes spés, et, sauf réglage contraire, l'épique et ce qui se vend plus cher que ses composants.
-- Valeurs : moyennes des chances connues (ConfortCadresData.lua) aux prix de ton royaume.

local SPELL, MAX, W, ROW, BUTTON = 13262, 5, 330, 28, "FORGEVERDesenchanter"
local function str(v) return ns.isStr(v) and v ~= "" and v or nil end
local function num(v) return ns.isNum(v) and v or nil end
local function now() return GetTime and GetTime() or 0 end
local function calm() return not (InCombatLockdown and InCombatLockdown()) end
local function ask(f, ...)
  if type(f) ~= "function" then return nil end
  local ok, a, b = pcall(f, ...)
  if ok then return a, b end
end

-- Es-tu enchanteur ?
function ns:CanDisenchant()
  if ask(C_SpellBook and C_SpellBook.IsSpellKnown, SPELL) == true then return true end
  for _, p in ipairs(self:MyProfessions() or {}) do if p.skillLine == 333 and (p.rank or 0) > 0 then return true end end
  return false
end
local function notEnchanter() return not ns:CanDisenchant() end
ns.ConfortDefine("metiers", "Désenchanter", {
  { key = "disChain", kind = "action", button = "Ouvrir…", label = "Désenchanter à la chaîne", desc = "Un clic par objet, et le suivant est prêt. Jamais ceux que tu gardes, ni ceux qui t'améliorent.", hide = notEnchanter,
    run = function() ns:DisenchantToggle() end },
  { key = "disBetter", label = "Même ce qui se vend mieux", desc = "Sinon, un objet qui rapporte plus à l'hôtel des ventes ou au marchand est laissé de côté.", def = false, hide = notEnchanter },
  { key = "disEpic", label = "Les objets épiques aussi", desc = "Éteint, aucun objet épique n'est proposé.", def = false, hide = notEnchanter },
}, 40)

---------------------------------------------------------------------------
-- Ce qui peut partir
---------------------------------------------------------------------------
local refused = {} -- [numéro d'objet] : le jeu a dit non (pas désenchantable)
local tooLow = {} -- [numéro d'objet] : ton niveau d'enchantement quand le jeu l'a dit trop bas ; reproposé dès qu'il a changé
local function enchantRank()
  for _, p in ipairs(ns:MyProfessions() or {}) do if p.skillLine == 333 then return p.rank or 0 end end
  return 0
end
-- 24/12/2026, trois ajouts (idées de l'addon « Disenchantry », MIT, voir NOTICE.md ; code écrit pour FORGEVER) :
-- « plus tard » (clic droit sur une ligne : cet exemplaire attend la prochaine ouverture), le total depuis toujours
-- (par personnage), et une touche à choisir dans les raccourcis du jeu : un appui = un clic sur le bouton, un objet.
local skipped = {} -- [sac:case:lien] : passé pour cette fois
local function skipKey(x) return x.bag .. ":" .. x.slot .. ":" .. x.link end
_G["BINDING_NAME_CLICK FORGEVERDesenchanter:LeftButton"] = ns.FrEn("Désenchanter l'objet prêt (fenêtre ouverte)", "Disenchant the ready item (window open)")
-- Total depuis toujours, par personnage : { n = objets désenchantés, value = valeur des composants reçus }
local function total()
  local c = ns.ConfortChar and ns.ConfortChar()
  if type(c) ~= "table" then return nil end
  if type(c.disTotal) ~= "table" then c.disTotal = { n = 0, value = 0 } end
  local t = c.disTotal
  t.n, t.value = ns.isNum(t.n) and t.n or 0, ns.isNum(t.value) and t.value or 0
  return t
end
ns._DisenchantTotal = total -- (tests)
local function slotLink(bag, slot)
  local i = ask(C_Container and C_Container.GetContainerItemInfo, bag, slot)
  if type(i) == "table" then return str(i.hyperlink), i.isLocked == true end
end
-- Ce que l'objet rapporte autrement : hôtel des ventes (s'il n'est pas lié), ou marchand
local function otherwise(id, link, bound)
  local ah = not bound and num(ns:AHValue(id, link)) or 0
  return math.max(ah * (1 - ns.AHCutRate()), num(ns:VendorSellPrice(id)) or 0)
end
local function improves(link)
  for _, k in ipairs(ns:ClassProfileKeys()) do
    local ok, gain = pcall(ns.UpgradeGain, ns, link, k)
    if ok and num(gain) and gain > 0.05 then return true end
  end
  return false
end
-- Deux listes : ce qui part, le plus rentable d'abord ; ce qui se vend mieux
function ns:DisenchantList()
  local out, better, wish = {}, {}, self:Wishlist() or {}
  local epic, all = ns:ConfortOn("disEpic"), ns:ConfortOn("disBetter")
  local rank = next(tooLow) and enchantRank()
  ns.ConfortEachBagSlot(function(i, bag, slot)
    local link = str(i.hyperlink)
    local id = num(i.itemID) or link and tonumber(link:match("item:(%d+)"))
    local q = num(i.quality)
    if not (link and id) or refused[id] or (tooLow[id] and tooLow[id] == rank) or (q and (q < 2 or q > (epic and 4 or 3))) then return end
    if wish[id] or ns.KeptItem(id) then return end
    local value, missing = ns:DisenchantOf(link)
    if not value or improves(link) then return end
    value = value * (1 - ns.AHCutRate())
    local x = { id = id, bag = bag, slot = slot, link = link, icon = i.iconFileID, quality = q or 2, value = value, missing = missing, sale = otherwise(id, link, i.isBound == true) }
    if x.sale > value and not (missing and value < 1) and not all then better[#better + 1] = x else out[#out + 1] = x end
  end)
  local function sort(a, b)
    local ga, gb = a.value - a.sale, b.value - b.sale
    if ga ~= gb then return ga > gb end
    if a.bag ~= b.bag then return a.bag < b.bag end
    return a.slot < b.slot
  end
  table.sort(out, sort); table.sort(better, sort)
  return out, better
end

---------------------------------------------------------------------------
-- La fenêtre, et le bouton sécurisé posé dessus
---------------------------------------------------------------------------
local win, button, open, list
local busy = false -- { bag, slot, link, t } : sort parti, l'objet n'a pas encore quitté le sac
local got = { n = 0, value = 0 } -- composants obtenus depuis l'ouverture
local update
local function money(v) return ns.MoneyShort(math.floor(v + 0.5)) end
local function valueText(x)
  if x.value < 1 then return "|cff9a9a9a" .. ns.Tr("sans prix") .. "|r" end
  return (x.missing and "≥ " or "≈ ") .. money(x.value)
end
local function tip(self)
  local x = self.x
  if not x then return end
  GameTooltip:SetOwner(self, "ANCHOR_RIGHT", 6, 0)
  if not pcall(GameTooltip.SetHyperlink, GameTooltip, x.link) then GameTooltip:SetText(x.link) end
  ns.TrAdd2(GameTooltip, "Ses composants, en moyenne", valueText(x), 1, 0.82, 0, 1, 1, 1)
  if x.sale >= 1 then ns.TrAdd2(GameTooltip, "S'il est vendu", money(x.sale), 1, 0.82, 0, 1, 1, 1) end
  ns.TrAdd(GameTooltip, "Clic droit : plus tard", 0.65, 0.65, 0.68)
  GameTooltip:Show()
end
local function line(parent, size)
  local r = CreateFrame("Frame", nil, parent)
  r:SetHeight(size + 6); r:EnableMouse(true); r.x = false
  r.icon = r:CreateTexture(nil, "ARTWORK"); r.icon:SetSize(size, size); r.icon:SetPoint("LEFT", 3, 0); r.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  r.keep = CreateFrame("Button", nil, r); r.keep:SetSize(22, 22); r.keep:SetPoint("RIGHT", -2, 0)
  r.keep.t = r.keep:CreateTexture(nil, "ARTWORK"); r.keep.t:SetSize(14, 14); r.keep.t:SetPoint("CENTER")
  ns.SetGameIcon(r.keep.t, "Padlock", "Interface\\Buttons\\LockButton-Locked-Up"); r.keep.t:SetAlpha(0.55)
  r.keep:SetScript("OnEnter", function(self) self.t:SetAlpha(1); GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); ns.TrAdd(GameTooltip, "Le garder, ne plus le proposer", 1, 1, 1); GameTooltip:Show() end)
  r.keep:SetScript("OnLeave", function(self) self.t:SetAlpha(0.55); GameTooltip:Hide() end)
  r.keep:SetScript("OnClick", function() if r.x then ns.ConfortMark(r.x.id, "keep"); update() end end)
  r.right = ns.ConfortText(r, "medium", 12); r.right:SetPoint("RIGHT", r.keep, "LEFT", -4, 0); r.right:SetJustifyH("RIGHT")
  r.name = ns.ConfortText(r, "medium", size > 24 and 14 or 12); r.name:SetPoint("LEFT", r.icon, "RIGHT", 8, 0); r.name:SetPoint("RIGHT", r.right, "LEFT", -8, 0)
  r.name:SetJustifyH("LEFT"); if r.name.SetWordWrap then r.name:SetWordWrap(false) end
  if size > 24 then -- (l'objet du moment : son nom entier, la valeur dessous)
    r.name:ClearAllPoints(); r.name:SetPoint("TOPLEFT", r.icon, "TOPRIGHT", 8, 0); r.name:SetPoint("RIGHT", r.keep, "LEFT", -4, 0)
    r.right:ClearAllPoints(); r.right:SetPoint("BOTTOMLEFT", r.icon, "BOTTOMRIGHT", 8, 0); r.right:SetJustifyH("LEFT")
  end
  r:SetScript("OnEnter", tip); r:SetScript("OnLeave", function() GameTooltip:Hide() end)
  -- (clic droit : cet exemplaire attend la prochaine ouverture de la fenêtre)
  r:SetScript("OnMouseUp", function(self, b)
    if b ~= "RightButton" or not self.x or not calm() then return end
    skipped[skipKey(self.x)] = true; GameTooltip:Hide(); update()
  end)
  return r
end
local function fill(r, x)
  r.x = x or false; r:SetShown(x and true or false)
  if not x then return end
  r.icon:SetTexture(x.icon or "Interface\\Icons\\INV_Misc_QuestionMark")
  r.name:SetText((x.link:gsub("[%[%]]", ""))); r.right:SetText(valueText(x) .. (r == win.first and x.value >= 1 and " " .. ns.Tr("de composants") or ""))
end
local function build()
  win = ns.ConfortWindow("desenchanter", W, 120, 40, function() ns:DisenchantToggle(false) end)
  win.title:SetText("Désenchanter")
  win.first = line(win, 32); win.first:SetPoint("TOPLEFT", 8, -30); win.first:SetPoint("RIGHT", -8, 0)
  win.say = ns.ConfortText(win, "medium", 13); win.say:SetPoint("TOPLEFT", 12, -34); win.say:SetPoint("RIGHT", -12, 0); win.say:SetJustifyH("LEFT")
  win.next = ns.ConfortText(win, "regular", 12); win.next:SetPoint("TOPLEFT", 12, -108)
  win.rows = {}
  for i = 1, MAX do
    local r = line(win, 22); r:SetPoint("TOPLEFT", 8, -122 - (i - 1) * ROW); r:SetPoint("RIGHT", -8, 0)
    win.rows[i] = r
  end
  win.foot = ns.ConfortText(win, "regular", 12); win.foot:SetPoint("BOTTOMLEFT", 12, 10); win.foot:SetPoint("RIGHT", -12, 0); win.foot:SetJustifyH("LEFT")
  win:HookScript("OnDragStart", function() if button and calm() then button:Hide() end end)
  win:HookScript("OnDragStop", function() update() end)
end
-- L'objet préparé est-il toujours dans sa case ? Vérifié au moment même du clic.
local function still(x)
  local link, locked = slotLink(x.bag, x.slot)
  return link == x.link and not locked
end
local function disarm()
  if not (button and calm()) then return end
  button:SetAttribute("type1", nil); button:SetAttribute("target-bag", nil); button:SetAttribute("target-slot", nil)
end
local function buildButton()
  button = CreateFrame("Button", BUTTON, UIParent, "SecureActionButtonTemplate,UIPanelButtonTemplate")
  button:SetFrameStrata("HIGH"); button:RegisterForClicks("LeftButtonUp"); button:SetSize(W - 20, 26)
  button:SetAttribute("useOnKeyDown", false)
  button.x = false
  button:SetScript("PreClick", function(self) if calm() and not (self.x and not busy and still(self.x)) then disarm(); C_Timer.After(0, update) end end)
end
local function place()
  local x, y = num(win:GetLeft()), num(win:GetTop())
  if not (x and y) then return end
  local s = (num(win:GetEffectiveScale()) or 1) / (num(UIParent:GetEffectiveScale()) or 1)
  button:ClearAllPoints(); button:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", (x + 10) * s, (y - 74) * s)
end
-- Le sort est parti : on attend que l'objet quitte sa case (au plus 8 s après le départ du sort, si tu tardes à ramasser les composants)
local function waiting()
  if busy and slotLink(busy.bag, busy.slot) ~= busy.link then
    local t = total(); if t then t.n = t.n + 1 end -- (l'objet a quitté sa case : un de plus)
    busy = false
  elseif busy and now() - busy.t > 8 then busy = false end
  return busy and true or false
end
function update()
  if not open then return end
  if not calm() then if win then win:Hide() end return end
  if not win then build() end
  if not button then buildButton() end
  local better
  list, better = ns:DisenchantList()
  local wait = waiting()
  if wait then for i, x in ipairs(list) do if x.bag == busy.bag and x.slot == busy.slot then table.remove(list, i) break end end end
  local later = 0
  for i = #list, 1, -1 do if skipped[skipKey(list[i])] then table.remove(list, i); later = later + 1 end end
  local x = list[1]
  fill(win.first, x)
  ns.SetShownText(win.say, not x and ns.Tr(later > 0 and "Plus rien pour cette fois." or #better > 0 and "Plus rien à désenchanter : le reste se vend mieux." or "Plus rien à désenchanter dans tes sacs.") or "")
  for i, r in ipairs(win.rows) do fill(r, list[i + 1]) end
  local more = math.max(0, #list - 1)
  win.next:SetText(more > 0 and ns.FrEn("Ensuite", "Next") .. " · " .. more or ""); win.next:SetTextColor(0.65, 0.65, 0.68)
  local foot = {}
  if #better > 0 and x then foot[#foot + 1] = ns.N(#better, "objet laissé de côté : il se vend mieux", "objets laissés de côté : ils se vendent mieux") end
  if later > 0 then foot[#foot + 1] = ns.N(later, "objet remis à plus tard", "objets remis à plus tard") end
  local all = total()
  if all and all.n > 0 then
    foot[#foot + 1] = ns.Tr("Depuis toujours :") .. " " .. ns.N(all.n, "objet", "objets") .. (all.value >= 1 and " · +" .. money(all.value) or "")
  end
  win.foot:SetText(table.concat(foot, "\n")); win.foot:SetTextColor(0.65, 0.65, 0.68)
  win.right:SetText(got.value >= 1 and "+" .. money(got.value) or got.n > 0 and "+" .. got.n or "")
  local shown = math.min(MAX, more)
  win:SetHeight((x and (108 + (shown > 0 and 18 + shown * ROW or 0)) or 68) + (#foot > 0 and 6 + 16 * #foot or 0))
  win:Paint(); win:Show()
  button.x = x or false
  if x and not wait then
    button:SetAttribute("type1", "spell"); button:SetAttribute("spell", SPELL)
    button:SetAttribute("target-bag", x.bag); button:SetAttribute("target-slot", x.slot)
  else disarm() end
  button:SetText(ns.Tr(wait and "En cours…" or "Désenchanter"))
  if wait then button:Disable() else button:Enable() end
  place(); button:SetShown(x and true or false)
  if wait then C_Timer.After(1, function() if open and busy then update() end end) end
end
ns.ConfortWhen({ "disBetter", "disEpic" }, function() update() end) -- (fenêtre ouverte : la liste change au clic)
ns._DisenchantUpdate = function() update() end -- (tests)

---------------------------------------------------------------------------
-- Suivre le jeu, seulement fenêtre ouverte
---------------------------------------------------------------------------
local f = CreateFrame("Frame")
local EVENTS = { "BAG_UPDATE_DELAYED", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "CHAT_MSG_LOOT", "UI_ERROR_MESSAGE", "GET_ITEM_INFO_RECEIVED" }
local CASTS = { "UNIT_SPELLCAST_START", "UNIT_SPELLCAST_FAILED", "UNIT_SPELLCAST_INTERRUPTED" }
local soon = false
local function later()
  if soon then return end
  soon = true
  C_Timer.After(0.1, function() soon = false; if calm() then update() end end)
end
f:SetScript("OnEvent", function(_, ev, a, b, c)
  if ev == "PLAYER_REGEN_DISABLED" then disarm(); if button then button:Hide() end; if win then win:Hide() end
  elseif not calm() then return -- (en combat, la fenêtre est cachée et le jeu cache ces valeurs)
  elseif ev == "CHAT_MSG_LOOT" then
    local id, _, n = ns.LootMessage(a)
    if id and busy and (ns.DIS_MATS or {})[id] then
      local v = (num(ns:AHPrice(id)) or 0) * n
      got.n = got.n + n; got.value = got.value + v
      local t = total(); if t then t.value = t.value + v end
      later()
    end
  elseif ev == "UI_ERROR_MESSAGE" then
    -- (le jeu refuse cet objet : il ne revient pas, le suivant est prêt)
    local x = button and button.x
    local never, low = str(b) and b == rawget(_G, "SPELL_FAILED_CANT_BE_DISENCHANTED"), str(b) and b == rawget(_G, "SPELL_FAILED_CANT_BE_DISENCHANTED_SKILL")
    if x and (never or low) then
      if low then tooLow[x.id] = enchantRank() else refused[x.id] = true end
      busy = false; later()
    end
  elseif ev == "UNIT_SPELLCAST_START" then
    if c == SPELL and button and button.x then busy = { bag = button.x.bag, slot = button.x.slot, link = button.x.link, t = now(), guid = str(b) and b or nil }; later() end
  elseif ev == "UNIT_SPELLCAST_FAILED" or ev == "UNIT_SPELLCAST_INTERRUPTED" then
    -- (l'échec d'un second appui pendant l'incantation porte un autre identifiant : l'incantation en cours continue)
    if c == SPELL and busy and not (busy.guid and str(b) and b ~= busy.guid) then busy = false; later() end
  else later() end
end)
function ns:DisenchantToggle(on)
  if on == nil then on = not open end
  if on and not self:CanDisenchant() then ns.Notice("Il faut être enchanteur pour désenchanter.") return end
  if on and not calm() then ns.Notice("Attends la fin du combat.") return end
  open = on or false
  if not open then
    f:UnregisterAllEvents(); busy = false; disarm()
    if button and calm() then button:Hide() end
    if win then win:Hide() end
    return
  end
  got.n, got.value = 0, 0
  skipped = {}
  if not ns.DIS_MATS then
    ns.DIS_MATS = {}
    for _, g in ipairs(ns.DISENCHANT_GREEN) do ns.DIS_MATS[g[2]] = true; ns.DIS_MATS[g[5]] = true; if g[8] then ns.DIS_MATS[g[8]] = true end end
    for _, t in pairs(ns.DISENCHANT_HIGH) do for _, g in ipairs(t) do for i = 2, #g do ns.DIS_MATS[g[i][1]] = true end end end
  end
  for _, e in ipairs(EVENTS) do pcall(f.RegisterEvent, f, e) end
  for _, e in ipairs(CASTS) do pcall(f.RegisterUnitEvent, f, e, "player") end
  update()
end
