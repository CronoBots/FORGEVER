local _, ns = ...

-- Rendre un buff : quelqu'un vient de te renforcer, une petite fenêtre te propose de lui rendre la pareille. Un clic, un
-- sort, sur cette personne. Rien ne se lance tout seul : c'est un bouton sécurisé du jeu, préparé hors combat.
-- La détection est celle de « Remercier ceux qui te renforcent » (ConfortBase.lua).

local W, STAY, AGAIN, BUTTON = 290, 25, 300, "FORGEVERRendre"
local num = function(v) return ns.isNum(v) and v or nil end
local str = function(v) return ns.isStr(v) and v ~= "" and v or nil end
local function now() return GetTime and GetTime() or 0 end
local function calm() return not (InCombatLockdown and InCombatLockdown()) end
local function ask(f, ...)
  if type(f) ~= "function" then return nil end
  local ok, v = pcall(f, ...)
  if ok then return v end
end

-- Ce que chaque classe peut offrir à quelqu'un d'autre, du plus utile au moins utile : { rang 1 du sort, sa version de
-- groupe, pour qui (nil : tout le monde) }. Les autres classes n'ont rien qui se donne hors du groupe.
local PHYS = { WARRIOR = true, ROGUE = true, HUNTER = true }
local MANA = { MAGE = true, PRIEST = true, WARLOCK = true, DRUID = true, PALADIN = true, SHAMAN = true, HUNTER = true }
local GIFTS = {
  DRUID = { { 1126, 21849 }, { 467 } },
  MAGE = { { 1459, 23028, MANA } },
  PRIEST = { { 1243, 21562 }, { 14752, 27681, MANA }, { 976, 27683 } },
  PALADIN = { { 19740, 25782, PHYS }, { 19742, 25894, MANA }, { 20217, 25898 } },
}
local function myGifts() return GIFTS[select(2, UnitClass("player")) or ""] end
function ns.CanReturnBuff() return myGifts() ~= nil end -- (l'option est dans ConfortBase.lua, avec les remerciements)

local win, button, ticker
local queue, done = {}, {} -- { guid, name, full, class, got, icon, at } ; [guid] = heure du buff rendu, ou refusé
local update

-- Cette personne a-t-elle déjà ce buff ? nil : on ne la voit pas
local function has(unit, ids)
  local get = C_UnitAuras and C_UnitAuras.GetAuraDataBySpellName
  if not (unit and get) then return nil end
  for i = 1, 2 do
    local name = ids[i] and ns.SpellNameOf(ids[i])
    if name and ask(get, unit, name, "HELPFUL") then return true end
  end
  return false
end
-- Le premier de tes buffs qui lui sert et qu'elle n'a pas : numéro, nom
local function giftFor(x)
  local unit = str(ask(UnitTokenFromGUID, x.guid))
  for _, g in ipairs(myGifts() or {}) do
    local id, name = ns.KnownSpell({ g[1] })
    if id and (not g[3] or not x.class or g[3][x.class]) and has(unit, g) ~= true then return id, name, unit end
  end
end
ns._GiftFor = giftFor -- (tests)

local function disarm()
  if not (button and calm()) then return end
  button:SetAttribute("type1", nil); button:SetAttribute("unit", nil); button:SetAttribute("macrotext", nil)
end
-- Elle est à portée de vue (cible, groupe, barre de nom) : le sort part droit sur elle. Sinon, le jeu la cible le temps du
-- sort ; si elle est déjà loin, rien n'est ciblé et rien ne part.
local function arm(x)
  local id, name, unit = giftFor(x)
  if not id then return disarm() end
  button:SetAttribute("spell", name)
  if unit then
    button:SetAttribute("macrotext", nil); button:SetAttribute("unit", unit); button:SetAttribute("type1", "spell")
  else
    button:SetAttribute("unit", nil)
    button:SetAttribute("macrotext", "/cleartarget\n/targetexact " .. x.full .. "\n/cast [@target,help,nodead] " .. name .. "\n/targetlasttarget")
    button:SetAttribute("type1", "macro")
  end
end
local function drop(x, keep)
  for i, q in ipairs(queue) do if q == x then table.remove(queue, i) break end end
  if not keep then done[x.guid] = now() end
  update()
end

local function build()
  win = ns.ConfortWindow("rendre", W, 106, 0, function() if queue[1] then drop(queue[1]) end end, { "TOP", 0, -230 })
  win.title:SetText("Rendre la pareille")
  win.icon = win:CreateTexture(nil, "ARTWORK"); win.icon:SetSize(30, 30); win.icon:SetPoint("TOPLEFT", 11, -32); win.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  win.who = ns.ConfortText(win, "medium", 14); win.who:SetPoint("TOPLEFT", win.icon, "TOPRIGHT", 9, 0); win.who:SetPoint("RIGHT", -10, 0); win.who:SetJustifyH("LEFT")
  win.got = ns.ConfortText(win, "regular", 12); win.got:SetPoint("BOTTOMLEFT", win.icon, "BOTTOMRIGHT", 9, 0); win.got:SetPoint("RIGHT", -10, 0); win.got:SetJustifyH("LEFT")
  for _, t in ipairs({ win.who, win.got }) do if t.SetWordWrap then t:SetWordWrap(false) end end
  win:HookScript("OnDragStart", function() if button and calm() then button:Hide() end end)
  win:HookScript("OnDragStop", function() update() end)
end
local function buildButton()
  button = CreateFrame("Button", BUTTON, UIParent, "SecureActionButtonTemplate,UIPanelButtonTemplate")
  button:SetFrameStrata("HIGH"); button:RegisterForClicks("LeftButtonUp"); button:SetSize(W - 20, 26)
  button:SetAttribute("useOnKeyDown", false)
  button.x = false
  -- (les barres de nom changent de main : la personne est retrouvée au moment même du clic)
  button:SetScript("PreClick", function(self)
    if not calm() then return end
    if self.x then self.x.clicked = now(); arm(self.x) else disarm() end
  end)
end
local function place()
  local x, y = num(win:GetLeft()), num(win:GetTop())
  if not (x and y) then return end
  local s = (num(win:GetEffectiveScale()) or 1) / (num(UIParent:GetEffectiveScale()) or 1)
  button:ClearAllPoints(); button:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", (x + 10) * s, (y - 70) * s)
end
function update()
  if not calm() then if win then win:Hide() end return end
  for i = #queue, 1, -1 do if now() - queue[i].at > STAY or not giftFor(queue[i]) then table.remove(queue, i) end end
  local x = queue[1]
  if not x then
    disarm()
    if button then button.x = false; button:Hide() end
    if win then win:Hide() end
    if ticker then ticker:Cancel(); ticker = nil end
    return
  end
  if not win then build() end
  if not button then buildButton() end
  win.icon:SetTexture(x.icon or "Interface\\Icons\\INV_Misc_QuestionMark")
  win.who:SetText("|cff" .. ns.ClassHex(x.class) .. x.full .. "|r")
  win.got:SetText(ns.FrEn("t'a donné : ", "gave you: ") .. x.got); win.got:SetTextColor(0.75, 0.75, 0.78)
  win.right:SetText((#queue > 1 and "+" .. (#queue - 1) .. " · " or "") .. math.max(0, math.ceil(STAY - (now() - x.at))) .. " s")
  win:Paint(); win:Show()
  button.x = x
  local _, name = giftFor(x)
  arm(x); button:SetText(name); place(); button:Show()
  if not ticker then ticker = C_Timer.NewTicker(1, function() update() end) end
end
ns._ReturnUpdate = function() update() end -- (tests)

-- Appelée par ConfortBase.lua : un joueur vient de poser sur toi un buff de plus de deux minutes
function ns.BuffReceived(guid, first, full, aura)
  if not ns:ConfortOn("returnBuff") or not myGifts() or not calm() then return end
  if IsInRaid and IsInRaid() then return end
  if done[guid] and now() - done[guid] < AGAIN then return end
  local got = str(aura.name)
  if not got then return end
  for _, q in ipairs(queue) do if q.guid == guid then q.got, q.icon, q.at = got, aura.icon, now(); return update() end end
  local ok, _, class = pcall(GetPlayerInfoByGUID or function() end, guid)
  queue[#queue + 1] = { guid = guid, name = first, full = full or first, class = ok and str(class) or nil, got = got, icon = aura.icon, at = now() }
  update()
end

ns.ConfortWhen("returnBuff", function(on) if not on then queue = {}; if calm() then update() end end end)
ns.ConfortEvent("returnBuff", "PLAYER_REGEN_DISABLED", function() queue = {}; disarm(); if button then button:Hide() end; if win then win:Hide() end end)
-- Le sort est parti juste après ton clic : c'est rendu (le même sort lancé autrement, sur toi par exemple, ne compte pas)
ns.ConfortEvent("returnBuff", "UNIT_SPELLCAST_SUCCEEDED", function(_, unit, _, spell)
  local x = button and button.x
  if unit ~= "player" or not x or not calm() or not x.clicked or now() - x.clicked > 4 then return end
  local id, name = giftFor(x)
  if num(spell) and (spell == id or (name and ns.SpellNameOf(spell) == name)) then drop(x) end
end)
