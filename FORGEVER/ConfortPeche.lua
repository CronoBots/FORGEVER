local _, ns = ...

-- Pêche à une touche. Canne en main, la même touche lance la ligne, puis la ramène : c'est la touche d'interaction du jeu,
-- un appui pour une action, rien ne se fait tout seul. L'addon prépare le reste : la meilleure canne et ce qui aide à pêcher,
-- l'appât quand la zone le demande, et tes armes rendues à la fin.
-- Idées de Better Fishing, Angleur et Forever Fishing (pages publiques), écrites ici pour FORGEVER.
--   * appâts, durées et niveau des eaux : guide de pêche WoW Forever d'Icy Veins et Pro Game Guides (lus le 11/12/2026) ;
--     cannes, chapeaux et appâts propres à Forever : tables du client (wago.tools) ;
--   * les réglages du jeu touchés (portée de la touche d'interaction, musique) sont rendus dès que tu ranges ta canne.

local FISHING, POLE = 356, 20 -- métier ; sous-classe d'arme « canne à pêche »
local SPELL = 7620
local BUTTON = "FORGEVERPeche"
-- Cannes, chapeaux et bottes : bonus de pêche. Le chapeau à large bord n'en donne pas : il pose un appât +25 à volonté.
local GEAR = { [19970] = 35, [19022] = 25, [6367] = 20, [6366] = 15, [6365] = 5, [12225] = 3, [6256] = 0,
  [19972] = 5, [7996] = 5, [259846] = 4, [19969] = 5 }
local SLOT = { [19972] = 1, [7996] = 1, [259846] = 1, [19969] = 8 }
-- Appâts : bonus, compétence demandée ; worn : un chapeau qu'on garde sur la tête
local LURES = { [6529] = { 25, 1 }, [268880] = { 25, 1 }, [259846] = { 25, 1, worn = true }, [6530] = { 50, 50 }, [6811] = { 50, 50 }, [291005] = { 60, 50 },
  [6532] = { 75, 100 }, [7307] = { 75, 100 }, [6533] = { 100, 100 } }
-- Compétence pour ne laisser filer aucun poisson, par carte (rien d'écrit : on ne sait pas, on ne dit rien)
local NEED = {}
for need, maps in pairs({
  [25] = { 1411, 1412, 1420, 1426, 1429, 1438, 2521 },
  [75] = { 1413, 1421, 1432, 1436, 1439, 1453, 1454, 1455, 1456, 1457, 1458 },
  [150] = { 1424, 1431, 1433, 1437, 1440, 1442 },
  [225] = { 1416, 1417, 1434, 1435, 1441, 1443, 1445 },
  [300] = { 1422, 1425, 1444, 1446, 1447, 1448, 1449, 1450 },
}) do for _, m in ipairs(maps) do NEED[m] = need end end
ns.FISH_NEED = NEED -- (guide des métiers)

local function num(v) return ns.isNum(v) and v or nil end
local function str(v) return ns.isStr(v) and v ~= "" and v or nil end
local function ask(f, ...)
  if type(f) ~= "function" then return nil end
  local ok, a, b, c, d = pcall(f, ...)
  if ok then return a, b, c, d end
end
local function now() return GetTime and GetTime() or 0 end
local function calm() return not (InCombatLockdown and InCombatLockdown()) end

ns.ConfortDefine("metiers", "Pêche", {
  { key = "peche", label = "Pêche à une touche", desc = "Canne en main, une petite fenêtre s'ouvre : la même touche lance la ligne, puis la ramène. /wfo peche sort ta canne, puis la range.", def = false,
    more = { { key = "pecheTouche", kind = "action", button = "Touche…", run = function() ns.FishKey() end } } },
  { key = "pecheAppat", parent = "peche", label = "Poser l'appât avec la même touche", desc = "Un appui de plus quand il n'y en a pas sur ta canne.", kind = "choice", def = "need",
    options = { { "need", "S'il en faut un" }, { "always", "Toujours" }, { "off", "Jamais" } } },
  { key = "pecheSon", parent = "peche", label = "Mieux entendre le flotteur", desc = "Musique et ambiance se taisent tant que tu pêches.", def = true },
})

---------------------------------------------------------------------------
-- Compétence, sacs, appâts
---------------------------------------------------------------------------
-- ta compétence, le bonus de ce que tu portes (appât compris)
local function skill()
  local t = { pcall(GetProfessions or function() end) }
  for i = 2, 7 do
    if num(t[i]) then
      local ok, _, _, rank, _, _, _, line, plus = pcall(GetProfessionInfo, t[i])
      if ok and line == FISHING then return num(rank) or 0, num(plus) or 0 end
    end
  end
end
local function bags(fn)
  local C = C_Container
  if not (C and C.GetContainerNumSlots and C.GetContainerItemID) then return end
  for bag = 0, NUM_BAG_SLOTS or 4 do
    for slot = 1, num(C.GetContainerNumSlots(bag)) or 0 do
      local id = num(C.GetContainerItemID(bag, slot))
      if id then fn(id, bag, slot) end
    end
  end
end
local function isPole(id)
  if not id then return false end
  local ok, _, _, _, _, _, class, sub = pcall(C_Item.GetItemInfoInstant, id)
  return ok and class == 2 and sub == POLE
end
local function worn(slot) return num(ask(GetInventoryItemID, "player", slot)) end
local function holding() return isPole(worn(16)) end
-- Secondes d'appât qui restent sur la canne ; rien s'il n'y en a pas
local function lureLeft()
  local ok, all = pcall(C_Item and C_Item.GetWeaponEnchantInfo or function() end, 0) -- Enum.WeaponSlot : main principale
  if not ok or type(all) ~= "table" then return nil end
  for _, x in ipairs(all) do
    if issecretvalue and issecretvalue(x.hasEnchant) then return nil end
    if x.hasEnchant and x.enchantType ~= 1 then return num(x.timeLeft) and x.timeLeft / 1000 or 0 end -- (1 : permanent, le fil de pêche)
  end
end
local ZONE = 3
local function zoneNeed()
  local id = num(ask(C_Map and C_Map.GetBestMapForUnit, "player"))
  for _ = 1, 4 do
    if not id then return nil end
    if NEED[id] then return NEED[id] end
    local i = ask(C_Map.GetMapInfo, id)
    if type(i) ~= "table" or (num(i.mapType) or ZONE) <= ZONE then return nil end
    id = num(i.parentMapID)
  end
end
-- L'appât à poser : le plus petit qui suffit dans ces eaux, sinon le meilleur. { id, bonus }, et combien il t'en reste
local function pickLure()
  local rank, plus = skill()
  if not rank then return nil end
  local have, list = {}, {}
  bags(function(id, bag, slot)
    if LURES[id] and not LURES[id].worn then
      local i = ask(C_Container.GetContainerItemInfo, bag, slot)
      have[id] = (have[id] or 0) + (type(i) == "table" and num(i.stackCount) or 1)
    end
  end)
  local hat = worn(1)
  if hat and LURES[hat] then have[hat] = 1 end
  for id, n in pairs(have) do if rank >= LURES[id][2] then list[#list + 1] = { id = id, plus = LURES[id][1], n = n, worn = LURES[id].worn } end end
  if #list == 0 then return nil end
  table.sort(list, function(a, b) if a.plus ~= b.plus then return a.plus < b.plus end if a.worn ~= b.worn then return a.worn or false end return a.id < b.id end)
  local need = zoneNeed()
  for _, l in ipairs(list) do if need and rank + plus + l.plus >= need then return l end end
  return list[#list]
end
local function wantLure()
  local how = ns:Confort("pecheAppat")
  if how == "off" then return false end
  if how == "always" then return true end
  local rank, plus = skill()
  local need = zoneNeed()
  return rank and need and rank + plus < need or false
end
ns._Fish = { lure = pickLure, want = wantLure, need = zoneNeed, skill = skill } -- (tests)

---------------------------------------------------------------------------
-- Réglages du jeu, le temps d'une ligne ou d'une partie de pêche
---------------------------------------------------------------------------
-- Tant que le flotteur est à l'eau : la touche d'interaction le trouve où qu'il tombe
local CAST = { SoftTargetInteract = "3", SoftTargetInteractArc = "2", SoftTargetInteractRange = "30" }
-- Canne en main : le flotteur s'entend, même fenêtre en arrière-plan
local SOUND = { Sound_MusicVolume = "0", Sound_AmbienceVolume = "0", Sound_EnableSoundWhenGameIsInBG = "1" }
local function setVars(name, want)
  local db = ns.db
  if not db or not calm() then return end
  db.pecheVars = type(db.pecheVars) == "table" and db.pecheVars or {}
  local old = db.pecheVars[name]
  if want and not old then
    old = {}
    for k, v in pairs(want) do
      local cur = ns.ConfortGetCVar(k)
      if cur ~= nil and tostring(cur) ~= v then old[k] = tostring(cur); ns.ConfortSetCVar(k, v) end
    end
    db.pecheVars[name] = old
  elseif not want and old then
    local mine = name == "cast" and CAST or SOUND
    -- (changé entre-temps par toi : le tien reste)
    for k, v in pairs(old) do if tostring(ns.ConfortGetCVar(k)) == mine[k] then ns.ConfortSetCVar(k, v) end end
    db.pecheVars[name] = nil
  end
end

---------------------------------------------------------------------------
-- La touche
---------------------------------------------------------------------------
local function keyOf()
  local k = str(ns.db and ns.db.pecheTouche)
  if k then return k end
  return str(ask(GetBindingKey, "INTERACTTARGET"))
end
local function keyText(k) return k and (str(ask(GetBindingText, k)) or k) end

local win, button, owner
local closed, casting, lureAt = false, false, 0 -- fenêtre fermée par toi ; ligne à l'eau ; appât en train d'être posé
local state -- ce que fera le prochain appui : « cast », « lure », « reel », « talk », « wait »
local update

-- Une personne à qui parler, tout près : la touche garde son rôle habituel
local function someone()
  if ask(UnitExists, "softinteract") ~= true or ask(UnitIsGameObject, "softinteract") == true then return false end
  return ask(CheckInteractDistance, "softinteract", 3) == true
end
local function release()
  if owner and calm() then pcall(ClearOverrideBindings, owner) end
  if button and calm() then button:Hide() end
  state = nil
end
local function bind(to)
  if not calm() then return end
  if not owner then owner = CreateFrame("Frame") end
  pcall(ClearOverrideBindings, owner)
  local key = keyOf()
  if not key then return end
  if to == "reel" or to == "talk" then pcall(SetOverrideBinding, owner, true, key, "INTERACTTARGET")
  else pcall(SetOverrideBindingClick, owner, true, key, BUTTON, "LeftButton") end
end

---------------------------------------------------------------------------
-- La petite fenêtre, à l'allure des infobulles du jeu ; le bouton sécurisé est posé dessus, jamais accroché à elle
---------------------------------------------------------------------------
local W, H = 250, 104
local function textButton(w)
  local b = CreateFrame("Button", nil, win)
  b:SetSize(w, 20)
  b.bg = b:CreateTexture(nil, "BACKGROUND"); b.bg:SetAllPoints(); b.bg:SetColorTexture(1, 0.82, 0, 0.12)
  b.hl = b:CreateTexture(nil, "HIGHLIGHT"); b.hl:SetAllPoints(); b.hl:SetColorTexture(1, 0.82, 0, 0.16)
  b.text = ns.GameText(b, "medium", 12); b.text:SetPoint("CENTER"); b.text:SetJustifyH("CENTER")
  return b
end
local function build()
  win = ns.ConfortWindow("peche", W, H, -200, function() closed = true; update() end)
  win.title:SetText("Pêche")
  win.icon = win:CreateTexture(nil, "ARTWORK"); win.icon:SetSize(34, 34); win.icon:SetPoint("TOPLEFT", 10, -32); win.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  win.line = ns.GameText(win, "medium", 13); win.line:SetPoint("TOPLEFT", 52, -33); win.line:SetPoint("RIGHT", -8, 0)
  win.lure = ns.GameText(win, "medium", 12); win.lure:SetPoint("TOPLEFT", 52, -51); win.lure:SetPoint("RIGHT", -8, 0)
  win.stow = textButton(130); win.stow:SetPoint("BOTTOMLEFT", 10, 9); win.stow.text:SetText("Ranger la canne")
  win.stow:SetScript("OnClick", function() ns:FishToggle() end)
  win.key = textButton(W - 130 - 26); win.key:SetPoint("BOTTOMRIGHT", -10, 9); win.key.text:SetText("Touche…")
  win.key:SetScript("OnClick", function() ns.FishKey() end)
  win:HookScript("OnDragStop", function() if button and button:IsShown() and calm() then update() end end)
end
local function buildButton()
  button = CreateFrame("Button", BUTTON, UIParent, "SecureActionButtonTemplate")
  button:SetFrameStrata("HIGH"); button:RegisterForClicks("LeftButtonUp")
  button:SetAttribute("useOnKeyDown", false)
  button:SetAttribute("unit", "player")
  button.hl = button:CreateTexture(nil, "HIGHLIGHT"); button.hl:SetAllPoints(); button.hl:SetColorTexture(1, 1, 1, 0.12)
  button:SetScript("PostClick", function()
    if state == "lure" then lureAt = now(); update(); C_Timer.After(7, function() update() end) end
  end)
  button:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    ns.TrAdd(GameTooltip, "Clic, ou ta touche : lancer la ligne", 1, 0.82, 0)
    local need = zoneNeed()
    if need then GameTooltip:AddLine(string.format(ns.Tr("Dans ces eaux, %d de compétence suffisent pour ne laisser filer aucun poisson."), need), 0.8, 0.8, 0.85, true) end
    GameTooltip:Show()
  end)
  button:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

local function clock(s) return s >= 60 and string.format(ns.Tr("%d min"), math.ceil(s / 60)) or string.format(ns.Tr("%d s"), math.max(0, math.floor(s))) end
local function itemName(id) return str(ask(C_Item and C_Item.GetItemNameByID, id)) or ns.CraftItemName and ns.CraftItemName(id) or "?" end
local tick
local function active() return ns:ConfortOn("peche") and holding() and not closed and calm() end
function update()
  if not active() then
    if win then win:Hide() end
    if tick then tick:Cancel(); tick = nil end
    release()
    setVars("cast", nil); setVars("sound", nil)
    return
  end
  if not win then build() end
  if not button then buildButton() end
  setVars("sound", ns:ConfortOn("pecheSon") and SOUND or nil)
  local left = lureLeft()
  local rank, plus = skill()
  local need, lure = zoneNeed(), pickLure()
  if left then lureAt = 0 end
  local putting = lureAt > 0 and now() - lureAt < 7
  local nextState = casting and "reel" or someone() and "talk" or putting and "wait" or (not left and lure and wantLure()) and "lure" or "cast"
  -- Ce que fait le bouton : un sort ou un objet, jamais les deux
  if nextState == "lure" then
    button:SetAttribute("type1", "item"); button:SetAttribute("item", "item:" .. lure.id); button:SetAttribute("target-slot", 16)
  elseif nextState == "wait" then button:SetAttribute("type1", nil)
  else
    button:SetAttribute("type1", "spell"); button:SetAttribute("target-slot", nil); button:SetAttribute("item", nil)
    button:SetAttribute("spell", str(ask(C_Spell and C_Spell.GetSpellName, SPELL)) or SPELL)
  end
  local key = keyOf()
  if state ~= nextState or win.boundTo ~= key then state, win.boundTo = nextState, key; bind(nextState) end
  win.icon:SetTexture(nextState == "lure" and ask(C_Item.GetItemIconByID, lure.id) or "Interface\\Icons\\Trade_Fishing")
  ns.SetShownText(win.right, rank and (rank .. (plus > 0 and (" |cff59d966+" .. plus .. "|r") or "")) or "")
  local k = keyText(key)
  local does = ns.Tr(nextState == "reel" and "ramener la ligne" or nextState == "lure" and "poser l'appât" or nextState == "wait" and "un instant…"
    or nextState == "talk" and "parler" or "lancer la ligne")
  ns.SetShownText(win.line, k and (nextState == "wait" and does or ("|cffffd100" .. k .. "|r : " .. does)) or ns.Tr("Choisis d'abord une touche"))
  if nextState == "reel" then win.line:SetTextColor(0.35, 1, 0.45) else win.line:SetTextColor(1, 1, 1) end
  -- Deuxième ligne : l'appât, sinon ce que demandent ces eaux
  local t, r, g, b
  if left then t, r, g, b = string.format(ns.Tr("Appât : encore %s"), clock(left)), 0.8, 0.8, 0.85
  elseif nextState == "lure" then t, r, g, b = itemName(lure.id) .. (lure.worn and "" or (" × " .. lure.n)), 0.8, 0.8, 0.85
  elseif need and rank and rank + plus < need then t, r, g, b = string.format(ns.Tr("Ici, il faut %d : des poissons t'échappent"), need), 1, 0.5, 0.25
  elseif need and rank then t, r, g, b = ns.Tr("Aucun poisson ne t'échappe ici"), 0.8, 0.8, 0.85
  else t, r, g, b = "", 1, 1, 1 end
  ns.SetShownText(win.lure, t); win.lure:SetTextColor(r, g, b)
  win:Paint(); win:Show()
  local x, y = num(win:GetLeft()), num(win:GetTop())
  if x and y then
    local s = (num(win:GetEffectiveScale()) or 1) / (num(UIParent:GetEffectiveScale()) or 1)
    button:ClearAllPoints(); button:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", (x + 6) * s, (y - 28) * s)
    button:SetSize(W - 12, 42)
  end
  button:Show()
  if not tick then tick = C_Timer.NewTicker(1, function() if calm() then update() end end) end
end

---------------------------------------------------------------------------
-- Choisir la touche : la fenêtre attend ton prochain appui (Échap : rien ne change)
---------------------------------------------------------------------------
local catcher
local MODS = { LSHIFT = true, RSHIFT = true, LCTRL = true, RCTRL = true, LALT = true, RALT = true, LMETA = true, RMETA = true, UNKNOWN = true }
function ns.FishKey()
  if not calm() then ns.Notice("En combat, cette touche ne peut pas changer.") return end
  if not catcher then
    catcher = ns.ConfortWindow("pecheTouche", 300, 62, -200, function() catcher:Hide() end, { "CENTER", 0, 120 })
    catcher.title:SetText("Touche de pêche")
    catcher.text = ns.GameText(catcher, "medium", 13); catcher.text:SetPoint("TOPLEFT", 10, -32); catcher.text:SetTextColor(1, 1, 1)
    catcher.text:SetText("Appuie sur la touche de ton choix…")
    catcher:SetFrameStrata("DIALOG")
    catcher:SetScript("OnKeyDown", function(self, key)
      if MODS[key] then return end
      self:Hide()
      if key == "ESCAPE" then return end
      local mods = (IsAltKeyDown and IsAltKeyDown() and "ALT-" or "") .. (IsControlKeyDown and IsControlKeyDown() and "CTRL-" or "") .. (IsShiftKeyDown and IsShiftKeyDown() and "SHIFT-" or "")
      ns.db.pecheTouche = mods .. key
      ns.Notice(string.format(ns.Tr("Touche de pêche : %s. Elle ne sert que canne en main."), keyText(mods .. key)))
      if win then win.boundTo = false end
      update()
    end)
    catcher:SetScript("OnHide", function(self) pcall(self.EnableKeyboard, self, false) end)
    catcher:RegisterEvent("PLAYER_REGEN_DISABLED")
    catcher:SetScript("OnEvent", function(self) self:Hide() end)
  end
  catcher:Paint(); catcher:Show()
  pcall(catcher.EnableKeyboard, catcher, true)
end

---------------------------------------------------------------------------
-- Sortir la canne, la ranger : ce que tu portais est noté, puis remis
---------------------------------------------------------------------------
local function remember()
  if holding() then return end
  local c = ns.ConfortChar()
  c.peche = c.peche or {}
  c.peche[16], c.peche[17] = str(ask(GetInventoryItemLink, "player", 16)) or false, str(ask(GetInventoryItemLink, "player", 17)) or false
end
local function equip(link, slot) if link then pcall(C_Item.EquipItemByName, link, slot) end end
function ns:FishToggle()
  if not calm() then ns.Notice("En combat, impossible de changer d'arme.") return end
  local c = ns.ConfortChar()
  if holding() then
    local p = c.peche or {}
    local main, off = p[16], p[17] -- (relues avant : l'arme remise, la note change déjà)
    equip(main, 16)
    C_Timer.After(0.6, function() if calm() then equip(off, 17) end end)
    for _, slot in ipairs({ 1, 8 }) do equip(p[slot], slot); p[slot] = nil end
    if not main then ns.Notice("Remets ton arme depuis tes sacs : elle n'a pas été notée.") end
    return
  end
  if not ns:ConfortOn("peche") then ns:SetConfort("peche", true) end
  local best, parts = nil, {}
  local rank = skill() or 0
  bags(function(id, bag, slot)
    local link = str(ask(C_Container.GetContainerItemLink, bag, slot)) or ("item:" .. id)
    if isPole(id) then
      local usable = ask(C_Item.IsUsableItem, id)
      local v = (GEAR[id] or 0) + (usable == false and -100 or 0)
      if not best or v > best.v then best = { link = link, v = v } end
    elseif SLOT[id] and rank > 0 then
      local s = SLOT[id]
      if not parts[s] or GEAR[id] > parts[s].v then parts[s] = { link = link, v = GEAR[id] } end
    end
  end)
  if not best then ns.Notice("Aucune canne à pêche dans tes sacs.") return end
  closed = false
  remember()
  equip(best.link, 16)
  for s, p in pairs(parts) do
    local on = worn(s)
    if not (on and GEAR[on] and GEAR[on] >= p.v) then
      c.peche[s] = str(ask(GetInventoryItemLink, "player", s)) or nil
      equip(p.link, s)
    end
  end
end
-- Pour la page du métier
function ns.FishHolding() return holding() end

---------------------------------------------------------------------------
local soon = false
local function later(delay)
  if soon then return end
  soon = true
  C_Timer.After(delay or 0.2, function() soon = false; if ns:ConfortOn("peche") then update() end end)
end
local function isFishing(id)
  if id == SPELL then return true end
  local a, b = ask(C_Spell and C_Spell.GetSpellName, id), ask(C_Spell and C_Spell.GetSpellName, SPELL)
  return str(a) and str(b) and a == b or false
end
ns.ConfortEvent("peche", "UNIT_SPELLCAST_CHANNEL_START", function(_, unit, _, id)
  if unit ~= "player" or closed or not holding() or not num(id) or not isFishing(id) then return end
  casting = true
  setVars("cast", CAST)
  update()
end)
ns.ConfortEvent("peche", "UNIT_SPELLCAST_CHANNEL_STOP", function(_, unit)
  if unit ~= "player" or not casting then return end
  casting = false
  setVars("cast", nil)
  update()
end)
ns.ConfortEvent("peche", "PLAYER_EQUIPMENT_CHANGED", function(_, slot)
  if slot ~= 16 and slot ~= 17 then return end
  if holding() then if not (win and win:IsShown()) then closed = false end
  else casting = false; C_Timer.After(0.5, remember) end -- (la main gauche se vide parfois avant que la canne n'arrive : on note une fois le tout posé)
  later()
end)
ns.ConfortEvent("peche", "PLAYER_REGEN_DISABLED", function()
  -- Le combat commence : la touche, la fenêtre et les réglages du jeu sont rendus tout de suite
  casting = false
  if win then win:Hide() end
  release()
  setVars("cast", nil); setVars("sound", nil)
end)
ns.ConfortEvent("peche", { "PLAYER_REGEN_ENABLED", "BAG_UPDATE_DELAYED", "SKILL_LINES_CHANGED", "ZONE_CHANGED_NEW_AREA", "UPDATE_BINDINGS", "PLAYER_SOFT_INTERACT_CHANGED" }, function()
  if holding() then later() end
end)
ns.ConfortEvent("peche", "PLAYER_LOGOUT", function() setVars("cast", nil); setVars("sound", nil) end)
-- (nom de la touche dans les options du jeu : toujours donné, même quand l'aide est coupée)
ns.ConfortAtStart(function()
  _G["BINDING_NAME_CLICK FORGEVERPecheMode:LeftButton"] = ns.FrEn("Sortir ou ranger la canne à pêche", "Take out or put away the fishing pole")
end)
ns.ConfortWhen({ "peche", "pecheAppat", "pecheSon" }, function()
  if not FORGEVERPecheMode then
    local b = CreateFrame("Button", "FORGEVERPecheMode", UIParent)
    b:SetSize(1, 1); b:SetPoint("TOPLEFT", UIParent, "TOPLEFT", -10, 10)
    b:RegisterForClicks("LeftButtonUp")
    b:SetScript("OnClick", function() ns:FishToggle() end)
  end
  update()
end)
-- Jeu fermé d'un coup pendant une partie : les réglages du jeu sont rendus à la connexion suivante
ns.ConfortAtStart(function()
  if ns.db and ns.db.pecheVars then ns.ConfortCalm("pecheVars", function() setVars("cast", nil); if not (ns:ConfortOn("peche") and holding()) then setVars("sound", nil) end end) end
  if ns:ConfortOn("peche") then remember() end
end)
ns._Fish.update = function() update() end
ns._Fish.state = function() return state, win, button end
